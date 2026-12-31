{ config, pkgs, lib, home-manager, skillful, nixos-home, ... }:

# A dccc box for psynk.ai workbenches: development and operations of opera,
# coda, psynk-it, and the rest. Its first project directory is the psynk
# mecha (github.com/break-yang/psynk-mecha), with the repos beside it in
# ~/projects. It reaches the LAN and the internet as malenia does: coda's
# operations log in to provider portals from here. dccc still keeps it out of
# malenia, but for its API, and out of other boxes.

let
  name = "lets-psynk";
  user = config.services.dccc.user;
  pgTmp = "/var/lib/pg-tmp";

  # Its root and the workspaces of its workbenches live on the 4 TB NVMe,
  # which also holds Rust targets of 400 GB and more (Break, 2026-11-28).
  drive = "/home/breakds/dataset";
  data = "${drive}/boxes/${name}";

in {
  services.dccc.boxes.${name} = {
    hostAddress = "10.56.2.1";
    localAddress = "10.56.2.2";
    # Its workspaces hold PHI: files 600, directories 700 (psynk data.md;
    # Break, 2026-12-05, T103).
    umask = "077";
  };

  # The two directories the mounts below bind, made once the drive is there.
  systemd.services."${name}-box-dirs" = {
    unitConfig.RequiresMountsFor = [ drive ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      install -d -m 0755 -o root -g root ${data} ${data}/root
      install -d -m 0755 -o ${user} -g ${config.users.users.${user}.group} ${data}/workspaces
    '';
  };

  # container@NAME requires both mounts, so without the drive the box does
  # not start, rather than fill malenia's root.
  fileSystems."/var/lib/nixos-containers/${name}" = {
    device = "${data}/root";
    fsType = "none";
    options = [ "bind" "nofail" "x-systemd.requires=${name}-box-dirs.service" ];
    depends = [ drive ];
  };
  fileSystems."/var/lib/dccc/boxes/${name}" = {
    device = "${data}/workspaces";
    fsType = "none";
    options = [ "bind" "nofail" "x-systemd.requires=${name}-box-dirs.service" ];
    depends = [ drive ];
  };

  # All of malenia's cores; 72 GB of its 93 (Break, 2026-11-28).
  systemd.services."container@${name}".serviceConfig.MemoryMax = "72G";

  containers.${name} = {
    # Coda's test databases use about 800,000 inodes per full run (T173).
    tmpfs = [ "/tmp:mode=1777,nosuid,nodev,size=32G,nr_inodes=4M" ];

    # Break's inputs, the work loop's items, artifacts, and screenshots, at
    # the same path as on the host (Break, 2026-11-28).
    bindMounts."/home/${user}/syncthing/workspace" = {
      hostPath = "/home/${user}/syncthing/workspace";
      isReadOnly = false;
    };

    config = {
      imports = [
        ../../../../base/ssh-host-keys.nix
        home-manager.nixosModules.home-manager
        skillful.nixosModules.default
        ../../../../modules/coding-agent
        ../pi-basalt.nix
      ];
      nixpkgs.pkgs = pkgs;

      nix.settings.experimental-features = [ "nix-command" "flakes" ];
      programs.direnv.enable = true;

      # Claude, Codex, pi, and Antigravity, with Break's global AGENTS.md.
      # Break logs in to Claude, Codex, and agy once inside the box (T218).
      vital.coding-agent.enabledAgents = [ "pi" "codex" "claude" "antigravity" ];
      vital.coding-agent.shepherd.enable = false;
      # Break reads a PR through pr-anatomy before he approves it.
      programs.skillful.skills = [ "pr-anatomy" ];

      # A local stack or simulator a bench starts runs as a user unit, which
      # outlives the SSH session of a turn only with lingering.
      users.users.${user}.linger = true;

      # Benches run their stacks on ports they claim from this range
      # (mecha docs/local-stack.md). Only malenia reaches the box, so Break
      # views a stack through it: ssh -L PORT:10.56.2.2:PORT malenia.
      networking.firewall.allowedTCPPortRanges = [{ from = 20000; to = 29999; }];

      # Break's ssh aliases for the fleet, and the forge keys, from nixos-home.
      # The box holds only ~/.k/github_psynk: psynk-ai and break-yang repos
      # work over SSH, other GitHub repos do not (T102).
      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true;
        users.${user} = {
          imports = [
            "${nixos-home}/by-user/breakds/ssh.nix"
            "${nixos-home}/by-user/breakds/forges.nix"
          ];
          home.stateVersion = "26.05";
          # `share put`, as on the host (nixos-machines modules/part.nix).
          xdg.configFile."tiny-share/config.toml".text = ''
            remote = "tinyshare@share.breakds.org"
            base_url = "https://share.breakds.org"
          '';
        };
      };

      programs.git = {
        enable = true;
        config = {
          user.name = "Break Yang";
          user.email = "breakds@psynk.ai";
          pull.rebase = true;
        };
      };

      # One PostgreSQL for every bench, as post-box was; it starts empty and
      # benches create and drop their databases (Break, 2026-11-28).
      services.postgresql = {
        enable = true;
        package = pkgs.postgresql_18;
        ensureUsers = [{
          name = user;
          ensureClauses.superuser = true;
        }];
        authentication = lib.mkOverride 10 ''
          local all all              peer
          host  all all 127.0.0.1/32 trust
          host  all all ::1/128      trust
        '';
      };

      # pg_tmp reads SYSTMP, ignoring TMPDIR. Keep test clusters on the
      # box's NVMe so overlapping runs cannot fill the shared /tmp (T232).
      environment.sessionVariables.SYSTMP = pgTmp;
      systemd.tmpfiles.rules = [
        "d ${pgTmp} 0700 ${user} ${config.users.users.${user}.group} -"
      ];

      systemd.timers.ephemeralpg-cleanup = {
        description = "Check for abandoned pg_tmp clusters";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "5min";
          OnUnitInactiveSec = "30min";
        };
      };
      systemd.services.ephemeralpg-cleanup = {
        description = "Remove abandoned pg_tmp clusters";
        path = [ pkgs.findutils pkgs.coreutils ];
        environment.SYSTMP = pgTmp;
        serviceConfig = {
          Type = "oneshot";
          User = user;
        };
        script = builtins.readFile ./ephemeralpg-cleanup.sh;
      };

      # The box's own secret broker, on psynk-pass (coda-pass's store,
      # renamed). The host reviews its requests in Secret grants. Forgejo's ssh
      # answers only on the LAN, so git.breakds.org goes to octavian there.
      services.dccc.secrets = {
        enable = true;
        store = "ssh://forgejo@git.breakds.org/breakds/psynk-pass.git";
      };
      programs.ssh.extraConfig = ''
        Host git.breakds.org
          HostName 10.77.1.131
          User forgejo
      '';
      programs.ssh.knownHosts."git.breakds.org" = {
        hostNames = [ "git.breakds.org" "10.77.1.131" ];
        publicKeyFile = ../../../../data/keys/octavian_host_ed25519.pub;
      };

      environment.systemPackages = with pkgs; [
        git
        gh
        jq
        ripgrep
        fd
        tmux
        xh
        curl
        postgresql_18
        chromium
        muxwarden
        awscli2
        azure-cli
        poppler-utils
        tiny-share
        mailpit
        bat
        btop
      ];
    };
  };
}
