{ inputs, ... }:

{
  flake.nixosConfigurations.fortress = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ./fortress.nix
    ];
  };

  flake.nixosModules = {
    post-box = import ./post-box.nix;
  };
}
