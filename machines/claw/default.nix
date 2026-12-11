{ pkgs, lib, ... }:

let
  chromeRelay = pkgs.writeShellApplication {
    name = "claw-chrome-relay";
    runtimeInputs = with pkgs; [ gawk iproute2 nodejs-slim ];
    text = builtins.readFile ../../pkgs/laptop-chrome/relay.sh;
  };
in
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/canon-mf240
    ./workaround.nix
  ];

  networking.hostName = "claw";
  networking.hostId = "8d3da45b";

  vital.distributed-build.sshKey = "/root/.k/nixbuilder";

  users.users.breakds.openssh.authorizedKeys.keyFiles = [ ../../data/keys/homelab_malenia_pq.pub ];

  users.users.breakds.openssh.authorizedKeys.keys = [
    ''restrict,command="${lib.getExe chromeRelay}" ${lib.trim (builtins.readFile ../../data/keys/personal_claw_chrome.pub)}''
  ];

  hardware.graphics.enable32Bit = false;

  boot.loader.systemd-boot.enable = false;
  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
  };

  # HiDPI console font for the Framework 13's high-res display.
  # Include the font in initrd for the disk unlock prompt.
  console = {
    earlySetup = true;
    packages = [ pkgs.terminus_font ];
    font = "ter-132n";
  };
  home-manager.users.breakds.xresources.properties."Xft.dpi" = 144;

  # Keep the versions from the original installation.
  system.stateVersion = "25.11";
  home-manager.users.breakds.home.stateVersion = "25.11";
}
