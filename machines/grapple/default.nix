{ pkgs, lib, ... }:

let
  amac = pkgs.writeShellApplication {
    name = "amac";
    runtimeInputs = with pkgs; [ bind.host curl gawk google-chrome ];
    text = builtins.readFile ./amac.sh;
  };
in
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/canon-mf240
  ];

  networking.hostName = "grapple";

  vital.distributed-build = {
    builders = lib.mkForce [ "octavian" "malenia" ];
    sshKey = "/root/.k/nixbuilder";
  };

  boot.loader.systemd-boot.enable = false;
  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
  };

  # There is no swap configured for hibernation.
  services.logind.settings.Login.HandleLidSwitch = "suspend";

  environment.systemPackages = [ pkgs.xwayland-satellite ];

  home-manager.users.breakds.home.packages = [ amac ];
  home-manager.users.breakds.xdg.desktopEntries.amac = {
    name = "AMAC Training";
    comment = "Check AMAC servers and open the training site in a dedicated Chrome profile";
    exec = lib.getExe amac;
    icon = "google-chrome";
    categories = [ "Education" ];
  };

  # Caps Lock -> Control on the built-in AT keyboard, regardless of revision.
  # Adapted from horizon.zero (596a610), which matched revision eAB54.
  services.udev.extraHwdb = ''
    evdev:input:b0011v0001p0001e*
      KEYBOARD_KEY_3a=leftctrl
  '';

  # The shared Niri config includes this file. Keep the panel's preferred mode.
  home-manager.users.breakds.xdg.configFile."niri/local.kdl".text = ''
    output "eDP-1" {
        scale 1
    }
    layout {
        gaps 12
    }
    environment {
        QT_IM_MODULE null
    }
  '';

  # Keep the versions from the original installation, even when upgrading NixOS.
  system.stateVersion = "25.11";
  home-manager.users.breakds.home.stateVersion = "25.11";
}
