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

  vital.coding-agent.enabledAgents = [ "pi" "codex" "claude" "antigravity" ];

  vital.distributed-build.sshKey = "/root/.k/nixbuilder";

  users.users.breakds.openssh.authorizedKeys.keyFiles = [ ../../data/keys/homelab_malenia_pq.pub ];

  # dccc while malenia is down: true for a trip, then false again; the trip
  # itself is `dccc teleport` (modules/dccc-host, homelab T209).
  vital.dccc = {
    enable = false;
    domain = "dccc.claw.breakds.net";
  };
  # Made by hand once (T209), for the secrets dccc reads.
  age.identityPaths = [ "/var/lib/age/host-pq.key" ];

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
