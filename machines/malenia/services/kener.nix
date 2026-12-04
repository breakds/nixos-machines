{ config, lib, ... }:

let
  port = (import ../../../data/service-registry.nix).kener.port;
  socket = "/run/kener/http.sock";
in {
  age.secrets.kener-env.file = ../../../secrets/kener-env.age;
  services.kener = {
    enable = true;
    environmentFile = config.age.secrets.kener-env.path;
    settings = {
      # Kener 4.1.10 passes PORT directly to Express and ignores HOST.
      PORT = socket;
      PROTOCOL_HEADER = "x-forwarded-proto";
      HOST_HEADER = "x-forwarded-host";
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

  networking.firewall.interfaces.eno1.allowedTCPPorts = [ port ];
  services.nginx.virtualHosts."malenia.local" = {
    listen = [ { addr = "0.0.0.0"; inherit port; } ];
    serverAliases = [ "10.77.1.185" "localhost" ];
    extraConfig = ''
      allow 127.0.0.1;
      allow 10.77.1.0/24;
      deny all;
    '';
    locations."/" = {
      proxyPass = "http://unix:${socket}:";
      extraConfig = ''
        proxy_set_header X-Forwarded-Host $http_host;
        proxy_set_header X-Forwarded-Proto $scheme;
      '';
    };
    # Manage over SSH to localhost:7460. The LAN gets the status pages.
    locations."~ ^/(account|manage|api|ext)(/|$)" = {
      proxyPass = "http://unix:${socket}:";
      extraConfig = ''
        allow 127.0.0.1;
        deny all;
        proxy_set_header X-Forwarded-Host $http_host;
        proxy_set_header X-Forwarded-Proto $scheme;
      '';
    };
  };
}
