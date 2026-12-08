{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../base/dev/breakds-dev.nix
    ../../modules/syncthing.nix
    ../../modules/localsend.nix
    ./services/shepherd-fleet.nix
    ./services/dccc.nix
    ./services/kener.nix
    ./services/personal-box
    ./services/lets-psynk-box
  ];

  config = {
    vital.mainUser = "breakds";

    # The MF240 drops raw PDF jobs and fails CUPS' IPP Everywhere discovery.
    services.printing.drivers = [
      (pkgs.writeTextFile {
        name = "canon-mf240";
        destination = "/share/cups/drv/mf240.drv";
        text = builtins.readFile ./mf240.drv;
      })
    ];
    hardware.printers = {
      ensureDefaultPrinter = "mf240";
      ensurePrinters = map (name: {
        inherit name;
        deviceUri = "ipp://Canon9627a8.local:631/ipp/print";
        model = "drv:///mf240.drv/mf240.ppd";
        location = "Office";
      }) [ "mf240" "Canon_MF240_Series" ];
    };

    users.users."breakds" = {
      openssh.authorizedKeys.keyFiles = [
        ../../data/keys/breakds_malenia.pub
        ../../data/keys/homelab_malenia_pq.pub
        ../../data/keys/one_time_20260910.pub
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
    ];

    # The post-quantum age key, made by hand once (T104). The ssh host key
    # stays until every secret has switched to post-quantum recipients.
    age.identityPaths = [
      "/etc/ssh/ssh_host_ed25519_key"
      "/var/lib/age/host-pq.key"
    ];

    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = true;
    boot.loader.efi.efiSysMountPoint = "/boot/efi";

    # Enable sound with pipewire.
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
    };

    networking = {
      hostName = "malenia";
      # Generated via `head -c 8 /etc/machine-id`
      hostId = "9cfcdd52";

      # Temporary: expose the development server to the local network.
      firewall.allowedTCPPorts = [ 5173 52959 ];
    };

    vital.graphical = {
      enable = true;
      remote-desktop.enable = false;
      nvidia.enable = true;
    };

    home-manager.users."breakds" = {
      programs.texlive = {
        enable = true;
        extraPackages = tpkgs: { inherit (tpkgs) scheme-full; };
      };
    };

    environment.systemPackages = with pkgs; [
      gimp
      darktable
      go-ethereum
      filezilla
      axel
      audacious
      audacity
      zoom-us
      thunderbird
      unetbootin
      trezor-suite
      inkscape
      parsec-bin  # For game streaming
      # python3Packages.archer
      openconnect
      anki
      flacon     # audiofile encoder
      pavucontrol
      mediainfo
    ];

    # Agents run as breakds here. A cached passphrase would let any agent
    # decrypt Break's pass store, so ask for it on every use.
    programs.gnupg.agent.settings = {
      default-cache-ttl = 0;
      max-cache-ttl = 0;
    };

    # malenia hosts dccc and every agent: a build that outgrows its share is
    # slowed, then killed, instead of the whole host running out of memory.
    systemd.services.nix-daemon.serviceConfig = {
      MemoryHigh = "64G";
      MemoryMax = "72G";
    };

    services.prometheus.exporters.node.enable = true;

    programs.skillful.skills = [
      "cdp-test-companion"
    ];

    # This value determines the NixOS release from which the default
    # settings for stateful data, like file locations and database versions
    # on your system were taken. It‘s perfectly fine and recommended to leave
    # this value at the release version of the first install of this system.
    # Before changing this value read the documentation for this option
    # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
    system.stateVersion = "22.05";
    home-manager.users."breakds".home.stateVersion = "22.05";
  };
}
