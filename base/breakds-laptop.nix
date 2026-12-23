{ config, pkgs, lib, ... }:

{
  imports = [
    ./i3-session-breakds.nix
    ./dev/breakds-dev.nix
    ../modules/syncthing.nix
    ./vpn.nix
    ../modules/clamav.nix
  ];

  config = {
    vital.mainUser = "breakds";

    users.users."breakds" = {
      openssh.authorizedKeys.keyFiles = [ ../data/keys/breakds_malenia.pub ];
      shell = pkgs.zsh;
    };

    # Bootloader
    boot.loader.systemd-boot.configurationLimit = 10;
    boot.loader.efi.canTouchEfiVariables = true;

    # Firmware updates
    # sudo fwupdmgr update
    services.fwupd.enable = true;

    # Internationalisation
    i18n.defaultLocale = "en_US.UTF-8";
    i18n.inputMethod.fcitx5.waylandFrontend = true;

    # Enable sound with pipewire.
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
    };

    networking.useDHCP = lib.mkDefault true;

    vital.programs.arduino.enable = true;

    # +----------+
    # | Desktop  |
    # +----------+

    vital.graphical = { enable = true; };

    environment.systemPackages = with pkgs; [
      zoom-us
      thunderbird
      trezor-suite
      unetbootin
      pavucontrol
      parsec-bin # For game streaming
      xeyes
      freecad
      obs-studio
      moonlight-qt
      yt-dlp
      immich-cli
      mediainfo
    ];

    xdg.mime = {
      enable = true;
      addedAssociations = { "application/pdf" = "sioyek.desktop"; };
    };

    # NIXOS_OZONE_WL: Electron/Chromium apps use Wayland instead of X11.
    # Keep Fcitx support for Qt and X11 applications; GTK uses Wayland input.
    environment.sessionVariables = {
      NIX_PROFILES = "${lib.concatStringsSep " "
        (lib.reverseList config.environment.profiles)}";
      QT_IM_MODULE = "fcitx";
      XMODIFIERS = "@im=fcitx";
      NIXOS_OZONE_WL = "1";
    };

    # This follows olmokramer's solution from this post:
    # https://discourse.nixos.org/t/configuring-caps-lock-as-control-on-console/9356/2
    services.udev.extraHwdb = ''
      evdev:input:b0011v0001p0001eAB83*
        KEYBOARD_KEY_3A=leftctrl    # CAPSLOCK -> CTRL
    '';

    # Lets Break by voice, and agents in text, use this laptop through dccc
    # (homelab T203). It clicks only while Break has switched that on, on its bar.
    services.dccc-laptop = {
      enable = true;
      user = "breakds";
      url = "https://dccc.breakds.net";
      # Qwen4 on malenia. The pictures of the screen go there and nowhere else.
      model.url = "http://10.77.1.185:11081/v1/chat/completions";
      model.name = "qwen4-35b-a3b-ud-iq4_xs";
    };

    # Trezor cryptocurrency hardware wallet
    services.trezord.enable = true;

    # Enroll fingerprints on each laptop with fprintd-enroll.
    services.fprintd.enable = true;

    home-manager.users."breakds" = {
      home.bds.laptopXsession = true;
      home.bds.location = "valley";
      systemd.user.services.laptop-chrome = {
        Unit = {
          Description = "Chrome for shared laptop tasks";
          Requisite = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
        };
        Service = let
          # T187. Port zero sets navigator.webdriver. Keep grapple unchanged.
          port = if config.networking.hostName == "claw" then 19227 else 0;
        in {
          Type = "exec";
          UMask = "0077";
          ExecStartPre = "${pkgs.coreutils}/bin/rm -f %h/.local/share/laptop-chrome/DevToolsActivePort";
          ExecStart = lib.concatStringsSep " " [
            "${pkgs.google-chrome}/bin/google-chrome-stable"
            "--user-data-dir=%h/.local/share/laptop-chrome"
            "--remote-debugging-address=127.0.0.1"
            "--remote-debugging-port=${toString port}"
            "--no-first-run"
            "--no-default-browser-check"
          ];
          # Chrome writes DevToolsActivePort itself only for port 0.
          ExecStartPost = lib.mkIf (port != 0) (toString (pkgs.writeShellScript "publish-laptop-cdp" ''
            set -eu
            export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.iproute2 pkgs.gnugrep pkgs.curl pkgs.jq ]}
            cd "$HOME/.local/share/laptop-chrome"
            addr=127.0.0.1:${toString port}
            for ((i=0; i<60; i++)); do
              if ss -H -ltnp "src $addr" | grep -Fq "pid=$MAINPID," &&
                 version=$(curl --noproxy '*' -fsS --max-time 1 "http://$addr/json/version"); then
                path=$(jq -er --arg prefix "ws://$addr" '
                  .webSocketDebuggerUrl | select(startswith($prefix)) | ltrimstr($prefix)
                ' <<<"$version")
                [[ $path =~ ^/devtools/browser/[a-zA-Z0-9-]+$ ]] || exit 1
                printf '%s\n%s\n' '${toString port}' "$path" > DevToolsActivePort.tmp
                mv -f DevToolsActivePort.tmp DevToolsActivePort
                exit 0
              fi
              sleep 0.2
            done
            echo "No Chrome CDP listener owned by PID $MAINPID at $addr" >&2
            exit 1
          ''));
        };
      };
      programs.texlive = {
        enable = true;
        extraPackages = tpkgs: { inherit (tpkgs) scheme-full; };
      };
    };

    programs.skillful.skills = [
      "pr-anatomy"
      "cdp-test-companion"
    ];

    # +--------------------+
    # | VPN                |
    # +--------------------+

    vital.vpn = { tailscale = true; };

    # +--------------------+
    # | Distributed Build  |
    # +--------------------+

    vital.distributed-build = {
      caches = [ "octavian" ];
      builders = [ "octavian" "malenia" ];
    };

  };
}
