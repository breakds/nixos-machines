{ config, lib, pkgs, ... }:

let
  port = (import ../../../data/service-registry.nix).kener.port;
  socket = "/run/kener/http.sock";
  name = "homelab-status.local";
in {
  age.secrets.kener-env.file = ../../../secrets/kener-env.age;
  services.kener = {
    enable = true;
    environmentFile = config.age.secrets.kener-env.path;
    settings = {
      # Kener 4.1.10 passes PORT directly to Express and ignores HOST.
      PORT = socket;
      # Login and management forms are available through the SSH forward.
      ORIGIN = "http://localhost:${toString port}";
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
  environment.etc."avahi/hosts".text = "10.77.1.185 ${name}\n";
  systemd.services.avahi-daemon = {
    reloadTriggers = [ config.environment.etc."avahi/hosts".source ];
    serviceConfig.ExecReload = "${pkgs.coreutils}/bin/kill -HUP $MAINPID";
  };
  services.nginx.virtualHosts."${name}" = {
    listen = [ { addr = "0.0.0.0"; inherit port; } ];
    serverAliases = [ "10.77.1.185" "localhost" ];
    extraConfig = ''
      allow 127.0.0.1;
      allow 10.77.1.0/24;
      deny all;
    '';
    locations."/" = {
      proxyPass = "http://unix:${socket}:";
    };
    # Manage over SSH to localhost:7460. The LAN gets the status pages.
    locations."~ ^/(account|manage|api|ext)(/|$)" = {
      proxyPass = "http://unix:${socket}:";
      extraConfig = ''
        allow 127.0.0.1;
        deny all;
      '';
    };
  };
}
