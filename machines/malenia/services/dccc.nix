{ config, ... }:

{
  # Where dccc lives (modules/dccc-host).
  vital.dccc = {
    enable = true;
    domain = "dccc.breakds.net";
  };

  # Every box asks the router, not what malenia had when the box started:
  # none, if before its network was up (T77, 2026-11-29).
  services.dccc.boxNameservers = [ "10.77.1.1" ];

  # dccc-phone makes phone calls for workbenches (homelab T220): LiveKit
  # Cloud with an outbound SIP trunk to Twilio's +1 414 786 6326.
  # Read by systemd as root (EnvironmentFile), so root may own it.
  age.secrets.dccc-phone.file = ../../../secrets/dccc-phone.age;
  services.dccc.phone = {
    enable = true;
    environmentFile = config.age.secrets.dccc-phone.path;
    sipTrunk = "ST_mQKo45N2HDVG";
  };
}
