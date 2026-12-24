{ inputs, ... }:

let self = inputs.self;

in {
  flake.nixosConfigurations.claw = inputs.nixpkgs.lib.nixosSystem {
    specialArgs = { inherit (inputs) nixpkgs-unstable; };
    modules = [
      ./.
      ../../base/breakds-laptop.nix
      self.nixosModules.vital-base
      inputs.nixos-home.nixosModules.breakds-home
      inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series
      inputs.lanzaboote.nixosModules.lanzaboote

      self.nixosModules.base-overlays
      self.nixosModules.laptop
      self.nixosModules.printing      
      self.nixosModules.graphical
      self.nixosModules.iphone-connect
      self.nixosModules.niri
      self.nixosModules.localsend
      self.nixosModules.tiny-share-client
      self.nixosModules.builder-cache-valley
      self.nixosModules.qmk
      self.nixosModules.sunshine
      self.nixosModules.arduino
      self.nixosModules.maker      
      inputs.dccc.nixosModules.laptop
      inputs.dccc.nixosModules.default
      inputs.agenix.nixosModules.default
      self.nixosModules.dccc-host

      # Development Assistants
      self.nixosModules.coding-agent
    ];
  };
}
