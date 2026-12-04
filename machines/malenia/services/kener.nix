{ config, lib, ... }:

let
  ports = (import ../../../data/service-registry.nix).kener.ports;
  socket = "/run/kener/http.sock";
  proxy = "http://unix:${socket}:";
  lanOnly = ''
    allow 127.0.0.1;
    allow 10.77.1.0/24;
    deny all;
  '';
in {
  age.secrets.kener-env.file = ../../../secrets/kener-env.age;
  age.secrets.kener-r2-proxy = {
    file = ../../../secrets/kener-r2-proxy.age;
    owner = config.services.nginx.user;
  };
  services.kener = {
    enable = true;
    environmentFile = config.age.secrets.kener-env.path;
    settings = {
      # Kener 4.1.10 passes PORT directly to Express and ignores HOST.
      PORT = socket;
      # Login and management forms are available through the SSH forward.
      ORIGIN = "http://localhost:${toString ports.http}";
      NODE_EXTRA_CA_CERTS = config.security.pki.caBundle;
    };
  };

  users.groups.kener-web = {};
  users.users.nginx.extraGroups = [ "kener-web" ];
  systemd.services.kener.serviceConfig = {
    Group = "kener-web";
    StateDirectoryMode = lib.mkForce "0700";
    RuntimeDirectory = "kener";
    RuntimeDirectoryMode = "0750";
    # Node creates the socket with 0777 minus this mask; nginx needs write.
    UMask = lib.mkForce "0007";
  };

  networking.firewall.interfaces.eno1.allowedTCPPorts = [ ports.http ports.https ];
  services.nginx.virtualHosts.kener = {
    listen = [ { addr = "0.0.0.0"; port = ports.http; } ];
    serverAliases = [ "10.77.1.185" "localhost" ];
    extraConfig = lanOnly;
    locations."/".proxyPass = proxy;
    # Manage over SSH to localhost:7460. The LAN gets the status pages.
    locations."~ ^/(account|manage|api|ext)(/|$)" = {
      proxyPass = proxy;
      extraConfig = ''
        allow 127.0.0.1;
        deny all;
      '';
    };
  };

  # Reuse Malenia's LAN DNS record and certificate on a dedicated port.
  # This public view never passes dccc cookies to Kener or sets site cookies.
  services.nginx.virtualHosts.kener-status = {
    serverName = "dccc.breakds.net";
    listen = [ { addr = "0.0.0.0"; port = ports.https; ssl = true; } ];
    onlySSL = true;
    useACMEHost = "dccc.breakds.net";
    extraConfig = lanOnly;
    # Only Octavian can report a completed copy. Keep the Kener key on Malenia.
    locations."= /hooks/kanidm-r2".extraConfig = ''
      allow 10.77.1.131;
      deny all;
      limit_except POST { deny all; }
      access_log off;
      error_log /dev/null;
      proxy_pass_request_headers off;
      proxy_pass_request_body off;
      proxy_set_header Content-Length "";
      include ${config.age.secrets.kener-r2-proxy.path};
    '';
    locations."~ ^/(account|manage|api|ext)(/|$)".return = "403";
    locations."/" = {
      proxyPass = proxy;
      extraConfig = ''
        limit_except GET { deny all; }
        proxy_set_header Cookie "";
        proxy_hide_header Set-Cookie;
      '';
    };
  };
}
