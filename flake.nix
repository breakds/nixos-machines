{
  description = "Collection of my NixOS machines";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    lanzaboote.url = "github:nix-community/lanzaboote";
    lanzaboote.inputs.nixpkgs.follows = "nixpkgs";

    agenix.url = "github:ryantm/agenix";
    agenix.inputs.nixpkgs.follows = "nixpkgs";

    # Use nixos-home, with the same nixpkgs
    nixos-home.url = "github:breakds/nixos-home/upgrade/nixos-26.11";
    nixos-home.inputs.nixpkgs.follows = "nixpkgs";
    nixos-home.inputs.home-manager.follows = "home-manager";

    # The pinned Abridge templates build with the site's own Zola 0.22.1.
    www-breakds-org.url = "github:breakds/www.breakds.org";

    ml-pkgs.url = "github:nixvital/ml-pkgs";
    ml-pkgs.inputs.nixpkgs.follows = "nixpkgs-unstable";

    game-solutions.url = "git+ssh://git@github.com/breakds/game-solutions";
    game-solutions.inputs.nixpkgs.follows = "nixpkgs";

    muxwarden.url = "github:breakds/muxwarden";
    muxwarden.inputs.nixpkgs.follows = "nixpkgs-unstable";

    stt-server.url = "github:breakds/stt-server";
    stt-server.inputs.nixpkgs.follows = "nixpkgs-unstable";
    stt-server.inputs.ml-pkgs.follows = "ml-pkgs";

    toylet-notes.url = "github:breakds/toylet-notes";
    toylet-notes.inputs.nixpkgs.follows = "nixpkgs-unstable";
    toylet-notes.inputs.flake-parts.follows = "flake-parts";

    glovebox.url = "git+ssh://git@github.com/breakds/glovebox";
    glovebox.inputs.nixpkgs.follows = "nixpkgs-unstable";
    glovebox.inputs.flake-parts.follows = "flake-parts";

    tiny-share.url = "github:breakds/tiny-share";
    tiny-share.inputs.nixpkgs.follows = "nixpkgs-unstable";
    tiny-share.inputs.flake-parts.follows = "flake-parts";

    skillful.url = "github:breakds/skillful";
    skillful.inputs.nixpkgs.follows = "nixpkgs-unstable";
    skillful.inputs.flake-parts.follows = "flake-parts";

    shepherd.url = "git+ssh://git@github.com/breakds/shepherd";
    shepherd.inputs.nixpkgs.follows = "nixpkgs-unstable";
    shepherd.inputs.flake-parts.follows = "flake-parts";
    shepherd.inputs.tiny-share.follows = "tiny-share";

    dccc.url = "git+ssh://git@github.com/breakds/dccc";
    dccc.inputs.nixpkgs.follows = "nixpkgs-unstable";
    dccc.inputs.flake-parts.follows = "flake-parts";
  };

  outputs = { self, flake-parts, ... }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      # Uncomment the following line to enable debug, e.g. in nix repl.
      # See https://flake.parts/debug

      # debug = true;

      systems = [ "x86_64-linux" "aarch64-linux" ];

      perSystem = { config, pkgs, lib, ... }: {
        # This enables running `nix fmt` over all the nix files.
        formatter = pkgs.nixfmt-classic;
        packages = {
          shuriken = pkgs.callPackage ./pkgs/shuriken { };
        } // lib.optionalAttrs pkgs.stdenv.hostPlatform.isx86_64 {
          iventoy = pkgs.callPackage ./pkgs/iventoy { };
        };
      };

      imports = [
        ./modules/part.nix
        ./machines/malenia/part.nix
        ./machines/octavian/part.nix
        ./machines/learners/part.nix
        # hand is archived for now
        # ./machines/hand/part.nix
        ./machines/claw/part.nix
        ./machines/grapple/part.nix
        ./machines/ghostberry/part.nix
        ./machines/brock/part.nix
        ./machines/pi/part.nix
        ./machines/livecd/part.nix
        ./containers/part.nix
      ];

      # System agnostic attributes such as nixosModules and overlays.
      flake.overlays.base = final: prev: {
        shriken = final.callPackage ./pkgs/shuriken { };
      };

      flake.hydraJobs = {
        liveCD = self.nixosConfigurations.liveCD.config.system.build.isoImage;
        octavian =
          self.nixosConfigurations.octavian.config.system.build.toplevel;
        malenia = self.nixosConfigurations.malenia.config.system.build.toplevel;
        # hand is archived for now
        # hand = self.nixosConfigurations.hand.config.system.build.toplevel;
      };
    };
}
