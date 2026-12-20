# Only the two laptops that grant Chrome access import this module.
{ config, pkgs, lib, ... }:

let
  laptop = config.networking.hostName;
  relay = pkgs.writeShellApplication {
    name = "${laptop}-chrome-relay";
    runtimeInputs = with pkgs; [ coreutils gawk iproute2 nodejs-slim systemd ];
    text = builtins.readFile ./relay.sh;
  };
  key = builtins.readFile (../../data/keys + "/personal_${laptop}_chrome.pub");
in {
  users.users.breakds.openssh.authorizedKeys.keys = [
    ''restrict,command="${lib.getExe relay} ${laptop}" ${lib.trim key}''
  ];
}
