{
  services.nginx.virtualHosts."extorage.breakds.org" = {
    enableACME = true;
    forceSSL = true;
    locations."/".root = "/var/lib/extorage";
  };

  networking.firewall.allowedTCPPorts = [ 80 443 ];
}
