{ inputs, ... }:

{
  imports = [
    ./extra-mounts/part.nix
  ];

  flake.nixosModules = {
    vital-base = import ./vital-base;
    vllm = import ./vllm;
    dccc-host = import ./dccc-host;

    base-overlays = { config, lib, ... }: {
      config.nixpkgs.overlays = [
        inputs.muxwarden.overlays.default
        (final: prev: rec {
          unstable = import inputs.nixpkgs-unstable {
            inherit (final.stdenv.hostPlatform) system;
            config = {
              allowUnfree = true;
              cudaSupport = true;
              cudaForwardcompat = true;
              cudaCapabilities = [ "7.5" "8.6" "8.9" "12.0" ];
            };
            overlays = [
              inputs.ml-pkgs.overlays.gen-ai
              inputs.stt-server.overlays.default
            ] ++ lib.optionals (config.vital.coding-agent.shepherd.enable or true) [
              inputs.shepherd.overlays.default
              (final: prev: {
                # The 26.11 Rust toolchain links rusqlite against system SQLite.
                shepherd = prev.shepherd.overrideAttrs (old: {
                  buildInputs = old.buildInputs ++ [ final.sqlite ];
                });
              })
            ] ++ [
              (import ../pkgs/cuda-13-overlay.nix)
            ];
          };
          inherit (unstable)
            pi-coding-agent
            stt-server niri shepherd;
          # The flake's agenix, on the same age as the hosts' agenix module.
          # ragenix cannot encrypt to post-quantum (age1pq1) recipients (T104).
          agenix = inputs.agenix.packages.${final.stdenv.hostPlatform.system}.default;
          # Packaged here to follow upstream releases faster than nixpkgs.
          claude-code-bin = unstable.callPackage ../nix/pkgs/claude-code-bin/package.nix { };
          codex = unstable.callPackage ../nix/pkgs/codex/package.nix { };
          antigravity-cli = unstable.callPackage ../nix/pkgs/antigravity-cli/package.nix { };
          # nix-serve imports Nix::Config and Nix::Manifest, removed in Nix 2.35.
          nix-serve = prev.nix-serve.override { nix = final.nixVersions.nix_2_34; };
          home-assistant-custom-components = unstable.home-assistant-custom-components // {
            bambu_lab = final.home-assistant.python3Packages.callPackage
              ../nix/pkgs/bambu_lab/package.nix { };
          };
          shuriken = final.callPackage ../pkgs/shuriken { };
          pass-fuzzel = final.callPackage ../pkgs/pass-fuzzel { };
          hunk = final.callPackage ../pkgs/hunk { };
          zellij-unwrapped = final.callPackage ../nix/pkgs/zellij/package.nix {
            inherit (prev) zellij-unwrapped;
          };
        })
      ];
    };

    graphical = import ./graphical;
    iphone-connect = import ./iphone-connect.nix;
    machine-learning = import ./machine-learning.nix;
    niri = import ./niri.nix;
    laptop = import ./laptop.nix;
    maker = import ./maker.nix;

    # Client side of tiny-share: makes `share` available on PATH and drops
    # the per-user config so `share put …` knows where to ssh. Server side
    # lives in machines/octavian/services/tiny-share.nix.
    tiny-share-client = { config, lib, pkgs, ... }: {
      nixpkgs.overlays = [ inputs.tiny-share.overlays.default ];

      environment.systemPackages = [ pkgs.tiny-share ];

      home-manager.users.${config.vital.mainUser}.xdg.configFile."tiny-share/config.toml".text =
        ''
          remote = "tinyshare@share.breakds.org"
          base_url = "https://share.breakds.org"
        '';
    };

    builder-cache-valley = { config, lib, pkgs, ... }: {
      imports = [ ../base/build-machines-v2.nix ];
      config = {
        vital.distributed-build = {
          # Note that although "radahn" is not in the list by default, it is
          # always possible to manually specify it by
          #
          # --extra-substituters "http://10.77.1.35:17777"
          caches = [ "octavian" ];
          builders = lib.optionals (config.networking.hostName != "malenia")
            [ "octavian" ];
        };
      };
    };

    coding-agent = { config, lib, pkgs, ... }: {
      imports = [ ./coding-agent inputs.skillful.nixosModules.default ];
    };

    syncthing = import ./syncthing.nix;
    glance = import ./glance;
    prometheus-exporters = import ./prometheus/exporters.nix;
    localsend = import ./localsend.nix;
    qmk = import ./qmk.nix;
    sunshine = import ./sunshine.nix;
    arduino = import ./arduino.nix;
    printing = import ./priting.nix;
  };
}
