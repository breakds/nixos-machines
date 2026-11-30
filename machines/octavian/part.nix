{ inputs, ... }:

let self = inputs.self;

in {
  flake.nixosModules.first-party-software = {
    nixpkgs.overlays = [
      (final: prev: {
        www-breakds-org =
          inputs.www-breakds-org.defaultPackage."${final.stdenv.hostPlatform.system}".overrideAttrs {
            env.SSL_CERT_FILE = "${final.cacert}/etc/ssl/certs/ca-bundle.crt";
          };
      })
      inputs.game-solutions.overlays.kiseki
    ];
  };

  flake.nixosConfigurations.octavian = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = { inherit (inputs) nixpkgs-unstable stt-server; };
    modules = [
      ./.
      self.nixosModules.vital-base
      inputs.nixos-home.nixosModules.breakds-home
      inputs.agenix.nixosModules.default

      self.nixosModules.base-overlays
      self.nixosModules.graphical
      self.nixosModules.machine-learning
      self.nixosModules.coding-agent
      self.nixosModules.first-party-software

      self.nixosModules.glance
      self.nixosModules.prometheus-exporters

      inputs.toylet-notes.nixosModules.default
      inputs.stt-server.nixosModules.default
      inputs.tiny-share.nixosModules.tiny-share
    ];
  };
}
