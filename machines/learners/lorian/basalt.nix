{ config, pkgs, ... }:

let
  basalt = pkgs.unstable.callPackage ../../../pkgs/basalt { };
  model = "/var/lib/basalt/models/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-IQ4NL.basalt";
  settings = pkgs.writeText "basalt-config.json" (builtins.toJSON {
    version = 2;
    models = [{
      inherit model;
      alias = "DeepSeek-V4.1-Flash-1214 UD-IQ2_XXS";
      gpu = "0,1";
      gpu-mode = "peer";
      max-context = 524288;
      kv = "fp8";
      max-running = 2;
      kv-pool = "full";
      vision = "off";
    }];
    engine.spec = 8;
    engine.ram-reserve-mib = 16384;
    server = {
      host = "0.0.0.0";
      port = 11081;
      totals-file = "/var/lib/basalt/totals.json";
    };
  });
in {
  environment.systemPackages = [ basalt ];
  networking.firewall.allowedTCPPorts = [ 11081 ];

  systemd.services.basalt-main = {
    description = "Basalt DeepSeek inference server";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" "lorian-nvidia-power-limit.service" ];
    conflicts = [ "vllm-main.service" ];
    path = [ config.hardware.nvidia.package.bin ];
    environment = {
      HOME = "%S/basalt";
      XDG_CACHE_HOME = "%S/basalt/cache";
      CUDA_CACHE_PATH = "%S/basalt/cache/cuda";
      LD_LIBRARY_PATH = "/run/opengl-driver/lib";
    };
    serviceConfig = {
      Type = "exec";
      DynamicUser = true;
      StateDirectory = [ "basalt" "basalt/models" "basalt/cache/cuda" ];
      StateDirectoryMode = "0750";
      WorkingDirectory = "%S/basalt";
      # ExecCondition runs after directory setup; an absent pack skips startup.
      ExecCondition = "${pkgs.coreutils}/bin/test -r ${model}";
      ExecStart = "${basalt}/bin/basalt serve --config ${settings}";
      Restart = "on-failure";
      RestartSec = 10;
      TimeoutStopSec = 120;
      LimitMEMLOCK = "infinity";
      SupplementaryGroups = [ "render" "video" ];
    };
  };
}
