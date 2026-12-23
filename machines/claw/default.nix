{ pkgs, ... }:

{
  imports = [
    ../../pkgs/laptop-chrome/relay.nix
    ./hardware-configuration.nix
    ../../modules/canon-mf240
    ./workaround.nix
  ];

  networking.hostName = "claw";
  networking.hostId = "8d3da45b";

  vital.distributed-build.sshKey = "/root/.k/nixbuilder";

  users.users.breakds.openssh.authorizedKeys.keyFiles = [ ../../data/keys/homelab_malenia_pq.pub ];

  hardware.graphics.enable32Bit = false;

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
