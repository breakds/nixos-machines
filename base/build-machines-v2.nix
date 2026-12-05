{ config, pkgs, lib, ... }:

let cfg = config.vital.distributed-build;

    builder-registry = import ../data/builder-registry.nix;
    cache-registry = import ../data/cache-registry-v2.nix;

    selectedCaches = builtins.map (name: cache-registry.${name}) cfg.caches;
    selectedBuilders = builtins.map (name: builder-registry.${name}) cfg.builders;
    homelabBuilders = lib.filter (b: b.location == "homelab" && (b.sshUser or "nixbuilder") == "nixbuilder" && !(b ? sshKey)) selectedBuilders;

in {
  options.vital.distributed-build = with lib; {
    caches = mkOption {
      type = types.listOf (types.enum (builtins.attrNames cache-registry));
      default = [];
      description = ''
        Specifies the list of binary caches to use.
      '';
    };

    builders = mkOption {
      type = types.listOf (types.enum (builtins.attrNames builder-registry));
      default = [];
      description = ''
        Specifies the list of remote builders.
      '';
    };

    sshKeyDir = mkOption {
      type = types.str;
      default = "/root/.ssh";
      description = ''
        Directory containing private SSH keys used by the Nix daemon to connect
        to remote builders.
      '';
    };

    sshKey = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Dedicated identity path for this submitter's homelab builders.";
    };
  };

  config = lib.mkMerge [
    ({
      nix.settings = {
        substituters = builtins.map (x: x.url) selectedCaches ++ [
          "https://cache.nixos.org"
          # Community CUDA cache — covers cudaSupport=true builds (onnxruntime,
          # pytorch, etc.) that cache.nixos.org doesn't build. Safe to include
          # on non-CUDA hosts: misses fall through to the next substituter.
          "https://cache.nixos-cuda.org"
        ];

        # Here, we add all the keys instead of only the selected caches, so that
        # in case we want to manually add a substituter in the command line, we
        # can do that.
        trusted-public-keys = lib.attrsets.mapAttrsToList (
          host: properties: properties.publicKey) cache-registry ++ [
          "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
        ];

        trusted-users = [ "root" "breakds" ];
      };
    })

    (lib.mkIf ((builtins.length selectedBuilders) > 0) {
      nix = {
        distributedBuilds = true;
        buildMachines = builtins.map (x: {
          inherit (x) hostName maxJobs speedFactor;
          systems = [ "x86_64-linux" "aarch64-linux" ];
          supportedFeatures = [ "kvm" "nixos-test" "big-parallel" "benchmark" ];
          sshUser = if builtins.hasAttr "sshUser" x then x.sshUser else "nixbuilder";
          sshKey = if cfg.sshKey != null && builtins.elem x homelabBuilders then cfg.sshKey
                   else "${cfg.sshKeyDir}/${x.sshKey or "nixbuilder_malenia"}";
          publicHostKey = if builtins.hasAttr "publicHostKey" x then x.publicHostKey else null;
        }) selectedBuilders;
        extraOptions = ''
          builders-use-substitutes = true
        '';
      };
    })

    (lib.mkIf (cfg.sshKey != null && homelabBuilders != []) {
      # Nix supplies -i and the host pin. Root's interactive config can add
      # personal IdentityFiles, which would let a failed rotation go unnoticed.
      systemd.services.nix-daemon.environment.NIX_SSHOPTS = "-F /etc/nix/builder-ssh.conf";
      environment.etc."nix/builder-ssh.conf".text = ''
        Match user nixbuilder host ${lib.concatStringsSep "," (lib.unique (map (b: b.hostName) homelabBuilders))}
          Tag homelab-builder
          ControlPath none
          IdentitiesOnly yes
          IdentityAgent none
          IdentityFile none
          BatchMode yes
          StrictHostKeyChecking yes
        Match !tagged homelab-builder
          Include /root/.ssh/config
        Host *
          Include /etc/ssh/ssh_config
      '';
    })

    # If the machine is a builder (the hostname is in the builder reigstry),
    # prepare it as a builder by tuning some of the nix settings.
    (lib.mkIf (builtins.hasAttr config.networking.hostName builder-registry) {
      users = {
        groups.nixbuilder = {};
        users.nixbuilder = {
          createHome = false;
          isSystemUser = true;
          openssh.authorizedKeys.keyFiles = [ ../data/keys/breakds_malenia.pub ]
            ++ lib.optional (builder-registry.${config.networking.hostName}.location == "office")
              ../data/keys/nixbuilder_malenia.pub;
          useDefaultShell = true;
          group = "nixbuilder";
        };
      };

      nix.settings = {
        trusted-users = [ "nixbuilder" "breakds" "root" ];
        keep-outputs = true;
        keep-derivations = true;
        auto-optimise-store = true;
      };
    })
  ];
}
