{ pkgs, lib, ... }:

let
  address = "127.0.0.1:17880";
  site = "peixun.amac.org.cn";
  scripts = "s-amac.ataschool.cn";
  images = "o-file.ataschool.cn";
  pac = ''
    function FindProxyForURL(url, host) {
      if (url.indexOf("https://" + host + "/") === 0 &&
          (host === "${site}" || host === "${scripts}" || host === "${images}")) {
        return "PROXY ${address}; DIRECT";
      }
      return "DIRECT";
    }
  '';

  connect = pkgs.writeShellApplication {
    name = "amac-connect";
    runtimeInputs = with pkgs; [ bind.host curl gawk util-linux netcat ];
    runtimeEnv = { inherit site scripts images; };
    text = builtins.readFile ./amac.sh;
  };

  # Keep access to logins in the original separate profile.
  amac = pkgs.writeShellApplication {
    name = "amac";
    runtimeInputs = [ pkgs.google-chrome ];
    text = ''
      umask 077
      exec google-chrome --user-data-dir="''${XDG_DATA_HOME:-$HOME/.local/share}/amac-chrome" \
        --no-first-run --no-default-browser-check --disable-background-mode \
        --new-window "https://${site}/"
    '';
  };
in
{
  nixpkgs.overlays = [
    (_: prev: {
      google-chrome = prev.google-chrome.override {
        commandLineArgs = lib.escapeShellArg "--proxy-pac-url=data:application/x-ns-proxy-autoconfig,${lib.escapeURL pac}";
      };
    })
  ];

  home-manager.users.breakds = {
    systemd.user.sockets.amac = {
      Unit.Description = "AMAC HTTPS connections from Chrome";
      Socket = {
        ListenStream = address;
        Accept = true;
        MaxConnections = 48;
      };
      Install.WantedBy = [ "sockets.target" ];
    };

    systemd.user.services."amac@" = {
      Unit.Description = "Choose a reachable AMAC server";
      Service = {
        ExecStart = lib.getExe connect;
        StandardInput = "socket";
        StandardOutput = "socket";
        StandardError = "journal";
        NoNewPrivileges = true;
      };
    };

    home.packages = [ amac ];
    xdg.desktopEntries.amac = {
      name = "AMAC Training";
      comment = "Open the training site in the separate AMAC Chrome profile";
      exec = lib.getExe amac;
      icon = "google-chrome";
      categories = [ "Education" ];
    };
  };
}
