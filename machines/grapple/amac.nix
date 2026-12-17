{ pkgs, lib, ... }:

let
  # Keep access to logins in the original separate profile.
  amac = pkgs.writeShellApplication {
    name = "amac";
    runtimeInputs = [ pkgs.google-chrome ];
    text = ''
      umask 077
      exec google-chrome --user-data-dir="''${XDG_DATA_HOME:-$HOME/.local/share}/amac-chrome" \
        --no-first-run --no-default-browser-check --disable-background-mode \
        --new-window "https://peixun.amac.org.cn/"
    '';
  };
in
{
  home-manager.users.breakds = {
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
