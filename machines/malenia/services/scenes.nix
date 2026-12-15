{ config, ... }:

let
  inherit ((import ../../../data/service-registry.nix).scenes) domain;
  library = "/srv/vision-pro-scenes";
  group = config.services.nginx.group;
in {
  # Keep scene files independent of workbenches and system generations.
  systemd.tmpfiles.rules = [
    "d ${library} 2750 breakds ${group} -"
    "d ${library}/public 2750 breakds ${group} -"
  ];

  security.acme.certs.${domain} = {
    dnsProvider = "cloudflare";
    inherit group;
    environmentFile = config.age.secrets.cloudflare-env.path;
  };

  services.nginx.virtualHosts.${domain} = {
    listenAddresses = [ "0.0.0.0" ];
    forceSSL = true;
    useACMEHost = domain;
    root = "${library}/public";
    locations."/".extraConfig = ''
      # Pyrechomper also translates traffic from remote subnet clients.
      deny 10.77.1.1;
      allow 10.77.1.0/24;
      deny all;
      limit_except GET { deny all; }
      disable_symlinks on;
      add_header Cache-Control "no-cache";
      add_header X-Content-Type-Options nosniff;
    '';
  };
}
