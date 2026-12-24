{ ... }:

{
  # Where dccc lives (modules/dccc-host).
  vital.dccc = {
    enable = true;
    domain = "dccc.breakds.net";
  };

  # Every box asks the router, not what malenia had when the box started:
  # none, if before its network was up (T77, 2026-11-29).
  services.dccc.boxNameservers = [ "10.77.1.1" ];
}
