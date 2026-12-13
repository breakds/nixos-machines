{ config, lib, pkgs, ... }:

let
  inquiryDir = "/run/zerobyte-covenblossom";
  stageDir = "/run/zerobyte-kanidm";
  exportDir = "${stageDir}/exports";
in {
  age.secrets.zerobyte-app-secret.file = ../../../../secrets/zerobyte-app-secret.age;

  # Reach the admin UI with ssh -L 4096:127.0.0.1:4096 octavian.
  services.zerobyte = {
    enable = true;
    appSecretFile = config.age.secrets.zerobyte-app-secret.path;
    settings.WEBHOOK_ALLOWED_ORIGINS = "https://dccc.breakds.net:${toString (import ../../../../data/service-registry.nix).kener.ports.https}";
    settings.BASE_URL = "http://localhost:4096";
    extraPackages = [ pkgs.shoutrrr ];
  };

  # Only the local directory backend is needed for this job.
  systemd.services.zerobyte.serviceConfig = {
    AmbientCapabilities = lib.mkForce [ "" ];
    CapabilityBoundingSet = lib.mkForce [ "" ];
    ProtectHome = true;
    ReadOnlyPaths = [ exportDir inquiryDir ];
  };
  # Kanidm schedules its 03:00 export in Octavian's local time.
  systemd.services.zerobyte.environment.TZ = config.time.timeZone;

  # Kanidm's private database and sockets stay outside Zerobyte's permissions.
  systemd.tmpfiles.rules = [
    "d ${inquiryDir} 0750 covenblossom zerobyte -"
    "d ${stageDir} 0750 kanidm zerobyte -"
    "d ${exportDir} 0750 kanidm zerobyte -"
  ];
  systemd.services.zerobyte-kanidm-export = {
    description = "Stage the latest completed Kanidm export for Zerobyte";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-tmpfiles-setup.service" ];
    unitConfig.RequiresMountsFor = "/var/lib/kanidm/backups";
    serviceConfig = {
      Type = "oneshot";
      User = "kanidm";
      Group = "zerobyte";
      UMask = "0027";
      ProtectSystem = "strict";
      ProtectHome = true;
      NoNewPrivileges = true;
      ReadWritePaths = [ stageDir ];
      ExecStart = "${pkgs.python3}/bin/python3 ${./stage-export.py} /var/lib/kanidm/backups ${exportDir}";
    };
  };
  systemd.timers.zerobyte-kanidm-export = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 03:15:00 ${config.time.timeZone}";
      Persistent = true;
    };
  };

  systemd.services.zerobyte-covenblossom-export = {
    description = "Stage a consistent Coven Blossom inquiry database for Zerobyte";
    after = [ "systemd-tmpfiles-setup.service" "covenblossom-intake.service" ];
    serviceConfig = {
      Type = "oneshot";
      User = "covenblossom";
      Group = "zerobyte";
      UMask = "0027";
      ProtectSystem = "strict";
      ProtectHome = true;
      NoNewPrivileges = true;
      ReadWritePaths = [ inquiryDir ];
      ExecStart = let db = config.systemd.services.covenblossom-intake.environment.INQUIRY_DB;
        in "${pkgs.python3}/bin/python3 ${./stage-inquiries.py} ${db} ${inquiryDir}/inquiries.sqlite";
    };
  };
  systemd.timers.zerobyte-covenblossom-export = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5min";
      OnCalendar = "*-*-* 03:15:00 ${config.time.timeZone}";
      Persistent = true;
    };
  };
}
