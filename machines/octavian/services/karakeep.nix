{ pkgs, ... }:

let
  registry = (import ../../../data/service-registry.nix).karakeep;
  meili = (import ../../../data/service-registry.nix).meilisearch;

in {
  config = {
    services.meilisearch = {
      enable = true;
      # Select the current package on this host's older stateVersion.
      package = pkgs.meilisearch;
      listenPort = meili.port;
      listenAddress = "127.0.0.1";
    };
    
    services.karakeep = {
      enable = true;
      meilisearch.enable = true;
      browser.enable = true;
      browser.port = registry.ports.browser;
      extraEnvironment = {
        PORT = "${toString registry.ports.ui}";
        DISABLE_SIGNUPS = "true";
        DISABLE_NEW_RELEASE_CHECK = "true";
      };
    };

    services.nginx.virtualHosts."${registry.domain}" = {
      enableACME = true;
      forceSSL = true;
      locations."/".proxyPass = "http://localhost:${toString registry.ports.ui}";
    };
  };
}
