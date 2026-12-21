{ lib, ... }:

let
  authorizedKeyFiles = [
    ../../../data/keys/breakds_malenia.pub
  ];

  readKey = path: lib.removeSuffix "\n" (builtins.readFile path);

in {
  services.share = {
    enable = true;
    domain = "share.breakds.org";
    authorizedKeys = map readKey authorizedKeyFiles;
  };

  # A switch clears failed units. Run the oneshot again so a broken sweep
  # shows up during deployment instead of waiting until midnight.
  systemd.services.share-sweep.wantedBy = [ "multi-user.target" ];
}
