{ config, pkgs, lib, ... }:

let registry = (import ../../../data/service-registry.nix).toylet-notes;

in {
  # The locked Reading Desk frontend uses pnpm 10 only for its offline,
  # sandboxed build; pnpm is absent at runtime. Remove after it moves to 11.
  vital.insecurePackages = [ "pnpm-10.34.0" ];

  # Keep the pinned frontend and lockfile while using the 26.11 pnpm fetcher.
  nixpkgs.overlays = lib.mkAfter [
    (_: prev: {
      reading-desk-frontend = prev.reading-desk-frontend.overrideAttrs (old: {
        pnpmDeps = old.pnpmDeps.override {
          fetcherVersion = 5;
          hash = "sha256-skpT20MqomEewGadSq5iJoYulCDY1ejqmuJRruLAMhY=";
        };
      });
    })
  ];

  services.toylet-notes = {
    enable = true;
    port = registry.port;
    domainName = registry.domain;
  };
}
