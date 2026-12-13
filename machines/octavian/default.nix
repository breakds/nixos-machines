{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./delegator.nix
    ../../users
    ../../users/xin.nix
    ../../users/toph.nix
    ../../users/brent.nix
    ../../base/dev/breakds-dev.nix
    ../../base/build-machines-v2.nix

    # Other modules
    ./services/web-services.nix
    ./services/monitor
    ./services/hydra.nix
    ./services/immich
    ./services/media.nix
    # ./services/terraria.nix
    ./services/docker-registry.nix
    ./services/sftpgo.nix
    ./services/game-solutions.nix
    ./services/glance.nix
    ./services/rustdesk.nix
    ./services/karakeep.nix
    ./services/atuin.nix
    ./services/home-assistant
    ./services/frigate.nix
    ./services/solar-assistant.nix
    ./services/komga.nix
    ./services/stt-server.nix
    ./services/tts.nix
    ./services/toylet-notes.nix
    ./services/tiny-share.nix
    ./services/iventoy.nix
    ./services/forgejo
    ./services/kanidm.nix
    ./services/zerobyte
    ./services/gate.nix
    ./services/dccc-decree.nix
    ./services/covenblossom.nix
    ../../base/vpn.nix
    ../../base/vpn-tunnel.nix
  ];

  config = {
    vital.mainUser = "breakds";
    vital.coding-agent.enabledAgents = [ "pi" ];
    vital.development.profile = "light";

    # The post-quantum age key, made by hand once (T104). The ssh host key
    # stays until every secret has switched to post-quantum recipients.
    age.identityPaths = [
      "/etc/ssh/ssh_host_ed25519_key"
      "/var/lib/age/host-pq.key"
    ];

    # CF_DNS_API_TOKEN for the ACME DNS challenge of the LAN-only names
    # (glance, sftpgo admin). Read by systemd as root, so root may own it.
    age.secrets.cloudflare-env.file = ../../secrets/cloudflare-env.age;

    services.openssh.settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      DenyUsers = [ "brent" "lhh" ];
      # Public SSH serves Git only; shell accounts require LAN or Tailscale.
      AllowUsers = [
        "forgejo"
        "*@127.0.0.1"
        "*@::1"
        "*@10.77.1.0/24"
        "*@fd85:6432:2320:1::/64"
        "*@100.64.0.0/10"
        "*@fd7a:115c:a1e0::/48"
      ];
    };
    programs.gnupg.agent.enableSSHSupport = false;

    users.users."breakds" = {
      openssh.authorizedKeys.keyFiles = [
        ../../data/keys/breakds_malenia.pub
        ../../data/keys/homelab_malenia_pq.pub
      ];
    };

    users.users."root" = {
      openssh.authorizedKeys.keyFiles = [
        ../../data/keys/breakds_malenia.pub
        ../../data/keys/homelab_malenia_pq.pub
      ];
    };

    users.users.nixbuilder.openssh.authorizedKeys.keyFiles = [
      ../../data/keys/homelab_malenia_pq.pub
      ../../data/keys/nixbuilder_claw_pq.pub
      ../../data/keys/nixbuilder_grapple_pq.pub
      ../../data/keys/nixbuilder_lorian_pq.pub
    ];

    # Bootloader.
    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = true;

    # Octavian boots from ext4; VAULT_ROOT is an extra data pool. Do not bypass
    # ZFS import safeguards for a root pool that does not exist.
    boot.zfs.forceImportRoot = false;

    # ZFS 2.4.4 supports Linux through 7.2; use maintained LTS for this NAS.
    boot.kernelPackages = pkgs.linuxPackages_6_18;

    i18n.defaultLocale = "en_US.UTF-8";

    i18n.extraLocaleSettings = {
      LC_ADDRESS = "en_US.UTF-8";
      LC_IDENTIFICATION = "en_US.UTF-8";
      LC_MEASUREMENT = "en_US.UTF-8";
      LC_MONETARY = "en_US.UTF-8";
      LC_NAME = "en_US.UTF-8";
      LC_NUMERIC = "en_US.UTF-8";
      LC_PAPER = "en_US.UTF-8";
      LC_TELEPHONE = "en_US.UTF-8";
      LC_TIME = "en_US.UTF-8";
    };

    networking = {
      hostName = "octavian";
      hostId = "e4f0c450";
      networkmanager.enable = true;
    };

    # Blacklist the on-board Intel I225 1G NIC driver. Home VLAN runs on
    # the 10G enp4s0f0 (ixgbe); the 1G port has no cable.
    #
    # This isn't a hardware preference — it's a workaround for an
    # upstream-acknowledged bug in matter-server's CHIP backend. CHIP
    # picks the "primary Ethernet interface" by walking getifaddrs() and
    # taking the first interface whose name starts with `en`/`eth`. On
    # this host that lands on enp6s0 (igc) instead of enp4s0f0. CHIP
    # then sends all mDNS/CASE UDP via the dead NIC, sendto() fails with
    # ENETUNREACH, Matter sessions to existing devices churn every ~80s
    # with `Subscription Liveness timeout`, and after a few hours the
    # controller silently wedges — process alive but doing no work,
    # blocking new device commissioning until restart.
    #
    # Upstream has no override flag for CHIP's choice — see
    # python-matter-server issues #493, #1010, #4028 and
    # connectedhomeip #42516, all closed as wontfix/stale. The community
    # workaround is to hide the wrong NIC from CHIP entirely. We
    # blacklist the driver rather than rename via systemd.network.links
    # so the device cleanly disappears from `ip addr` instead of leaving
    # a renamed orphan interface that future-debugging would chase.
    #
    # To re-enable the 1G port (e.g. for emergency wired access), remove
    # this line and reboot.
    boot.blacklistedKernelModules = [ "igc" ];

    environment.systemPackages = with pkgs; [
      lm_sensors
      smartmontools
    ];

    # Octavian is a headless home server — no desktop, boot to multi-user (tty).
    # Keep NVIDIA enabled separately for CUDA (Immich).
    vital.graphical = {
      enable = false;
      nvidia = {
        enable = true;
        prime = {
          enable = true;
          intelBusId = "PCI:0:2:0";
          nvidiaBusId = "PCI:1:0:0";
          offload = true;
        };
      };
    };

    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };


    # +----------------+
    # | Services       |
    # +----------------+

    security.acme = {
      acceptTerms = true;
      defaults = {
        email = "bds@breakds.org";
      };
    };

    services.nginx = {
      enable = true;
      package = pkgs.nginxStable;
      recommendedOptimisation = true;
      recommendedGzipSettings = true;
      recommendedProxySettings = true;

      # TODO(breakds): Make this per virtual host.
      clientMaxBodySize = "1000m";
    };

    services.borgbackup = {
      repos.orbekk = {
        authorizedKeys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKtA1xBORJKbH5roaYL2hmNraTCj0xYU4jEtvX8P6rAd root@dragon"
        ];
        path = "/var/lib/borgbackup/orbekk";
      };
    };

    services.zfs = {
      autoScrub = {
        enable = true;
        interval = "Sun, 02:00";
      };
    };

    services.postgresql = {
      package = pkgs.postgresql_18;
    };

    nix = {
      settings = {
        max-jobs = lib.mkDefault 12;
        trusted-users = [
          "root"
        ];
      };
    };

    vital.vpn = {
      tailscale = true;

      # Octavian holds the work VPN for SSH access. That VPN only accepts
      # connections from this house's WAN address, which is why the tunnel
      # lives here rather than on the laptop.
      #
      # It is sealed in a container, so octavian's own routing table is
      # untouched and no other account on this machine can see the remote
      # network. The .ovpn profile is copied into the container by hand and is
      # deliberately not kept in this repository -- see base/vpn-tunnel.nix.
      tunnels = [{
        name = "work1";
        port = 23122;
        authorizedKeyFiles = [ ../../data/keys/cassandra_zen.pub ../../data/keys/breakds_malenia.pub ];
      }];
    };

    # The home VLAN uplink. Narrows the masquerade base/vpn-tunnel.nix sets up
    # for its containers, which would otherwise apply on any interface a
    # container's packet happened to leave by.
    networking.nat.externalInterface = "enp4s0f0";

    # This value determines the NixOS release from which the default
    # settings for stateful data, like file locations and database versions
    # on your system were taken. It‘s perfectly fine and recommended to leave
    # this value at the release version of the first install of this system.
    # Before changing this value read the documentation for this option
    # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
    system.stateVersion = "24.05"; # Did you read the comment?
    home-manager.users."breakds".home.stateVersion = "24.05";
  };
}
