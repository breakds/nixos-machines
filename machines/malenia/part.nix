{ inputs, ... }:

let self = inputs.self;

in {
  flake.nixosConfigurations.malenia = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = { inherit (inputs) nixpkgs-unstable dccc home-manager skillful nixos-home; };
    modules = [
      ./.
      inputs.agenix.nixosModules.default
      self.nixosModules.vital-base
      inputs.nixos-home.nixosModules.breakds-home

      self.nixosModules.base-overlays
      self.nixosModules.graphical
      self.nixosModules.builder-cache-valley
      self.nixosModules.iphone-connect
      self.nixosModules.machine-learning
      self.nixosModules.flatpak
      self.nixosModules.prometheus-exporters
      self.nixosModules.tiny-share-client
      self.nixosModules.post-box

      # Development Assistants
      self.nixosModules.coding-agent
      inputs.shepherd.nixosModules.malenia-fleet
      inputs.dccc.nixosModules.malenia
      inputs.glovebox.nixosModules.deploy-malenia
    ];
  };
}
