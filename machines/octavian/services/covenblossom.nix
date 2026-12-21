{ config, covenblossom, ... }:

let
  inherit ((import ../../../data/service-registry.nix).covenblossom) domain apexDomain adminDomain port;
  database = "/var/lib/covenblossom/inquiries.sqlite";
  socket = "/run/covenblossom/inbox.sock";
  service = {
    User = "covenblossom";
    Group = "covenblossom";
    StateDirectory = "covenblossom";
    StateDirectoryMode = "0700";
    Restart = "on-failure";
    NoNewPrivileges = true;
    PrivateTmp = true;
    ProtectSystem = "strict";
    ProtectHome = true;
  };
  # nginx's recommended proxy headers overwrite Host and X-Real-IP.
  proxy = limit: ''
    access_log off;
    client_max_body_size ${limit};
    client_body_buffer_size ${limit};
    proxy_cache off;
  '';
  inboxLocation = limit: {
    proxyPass = "http://unix:${socket}";
    recommendedProxySettings = true;
    extraConfig = proxy limit + ''
      if ($ssl_server_name != $host) { return 421; }
      # Hairpin NAT can make a guest appear to be the home gateway.
      deny 10.77.1.1;
      allow 10.77.1.0/24;
      deny all;
    '';
  };
in {
  users.groups.covenblossom = {};
  users.users.covenblossom = {
    isSystemUser = true;
    group = "covenblossom";
  };
  # nginx can connect to the inbox socket but cannot enter the state directory.
  users.users.${config.services.nginx.user}.extraGroups = [ "covenblossom" ];

  systemd.services.covenblossom-intake = {
    wantedBy = [ "multi-user.target" ];
    environment = {
      INQUIRY_DB = database;
      SITE_ORIGIN = "https://${domain}";
      PORT = toString port;
    };
    serviceConfig = service // {
      ExecStart = "${covenblossom}/bin/covenblossom intake";
      RestrictAddressFamilies = [ "AF_INET" ];
    };
  };

  systemd.services.covenblossom-inbox = {
    wantedBy = [ "multi-user.target" ];
    after = [ "covenblossom-intake.service" ];
    wants = [ "covenblossom-intake.service" ];
    environment = {
      INQUIRY_DB = database;
      INBOX_SOCKET = socket;
    };
    serviceConfig = service // {
      ExecStart = "${covenblossom}/bin/covenblossom inbox";
      RuntimeDirectory = "covenblossom";
      RuntimeDirectoryMode = "0750";
      RestrictAddressFamilies = [ "AF_UNIX" ];
    };
  };

  age.secrets.covenblossom-discord.file = ../../../secrets/covenblossom-discord.age;
  systemd.services.covenblossom-notify = {
    description = "Send Discord alerts for new Coven Blossom inquiries";
    wantedBy = [ "multi-user.target" ];
    after = [ "covenblossom-intake.service" "network-online.target" ];
    wants = [ "covenblossom-intake.service" "network-online.target" ];
    environment.INQUIRY_DB = database;
    serviceConfig = service // {
      ExecStart = "${covenblossom}/bin/covenblossom-notify";
      LoadCredential = [ "discord-webhook:${config.age.secrets.covenblossom-discord.path}" ];
      # Only the delivery checkpoint needs write access.
      StateDirectory = "covenblossom-notify";
      ReadOnlyPaths = [ "/var/lib/covenblossom" ];
      RestartSec = "30s";
      RestrictAddressFamilies = [ "AF_UNIX" "AF_INET" "AF_INET6" ];
      UMask = "0077";
    };
  };

  security.acme.certs.${adminDomain} = {
    dnsProvider = "cloudflare";
    group = config.services.nginx.group;
    environmentFile = config.age.secrets.cloudflare-env.path;
  };

  services.nginx = {
    appendHttpConfig = ''
      limit_req_zone $binary_remote_addr zone=flower_requests:1m rate=10r/m;
      limit_conn_zone $binary_remote_addr zone=flower_connections:1m;
      # One shared counter limit, independent of inquiry submissions.
      limit_req_zone $server_name zone=flower_counts:1m rate=10r/s;
    '';
    virtualHosts.${apexDomain} = {
      enableACME = true;
      # Send both protocols straight to www, leaving the ACME challenge location intact.
      addSSL = true;
      locations."/".return = "301 https://${domain}$request_uri";
    };
    virtualHosts.${domain} = {
      enableACME = true;
      forceSSL = true;
      root = "${covenblossom}/public";
      locations."= /api/count" = {
        proxyPass = "http://127.0.0.1:${toString port}";
        # The recommended headers would reintroduce the visitor IP.
        recommendedProxySettings = false;
        extraConfig = ''
          access_log off;
          client_max_body_size 256;
          limit_except POST { deny all; }
          limit_req zone=flower_counts burst=30 nodelay;
          limit_req_status 429;
          proxy_pass_request_headers off;
          proxy_set_header Origin $http_origin;
          proxy_set_header Content-Type $http_content_type;
        '';
      };
      locations."= /api/inquiry" = {
        proxyPass = "http://127.0.0.1:${toString port}";
        recommendedProxySettings = true;
        extraConfig = proxy "64k" + ''
          limit_except POST { deny all; }
          limit_conn flower_connections 4;
          limit_req zone=flower_requests burst=5 nodelay;
          limit_req_status 429;
        '';
      };
    };
    virtualHosts.${adminDomain} = {
      useACMEHost = adminDomain;
      forceSSL = true;
      locations."/" = inboxLocation "64k";
      locations."= /api/inquiries/manual" = inboxLocation "4m";
    };
  };
}
