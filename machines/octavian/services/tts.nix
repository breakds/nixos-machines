{ pkgs, lib, ... }:

let
  server = pkgs.callPackage ../../../pkgs/zonos3 {};
  model = pkgs.callPackage ../../../pkgs/zonos3/models.nix {};
  inherit ((import ../../../data/service-registry.nix).tts) port;
  backend = "http://127.0.0.1:${toString port}";
in {
  systemd.services.zonos3 = {
    description = "Home text-to-speech server";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    environment = {
      LD_LIBRARY_PATH = "/run/opengl-driver/lib";
      VK_DRIVER_FILES = "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json";
      XDG_CACHE_HOME = "/var/cache/zonos3";
      HOME = "/var/lib/zonos3";
      OMP_NUM_THREADS = "3";
    };
    serviceConfig = {
      DynamicUser = true;
      SupplementaryGroups = [ "video" "render" ];
      CacheDirectory = "zonos3";
      StateDirectory = "zonos3";
      WorkingDirectory = "/var/lib/zonos3";
      # One generation and one waveform decoder share the T4 with Frigate and Immich.
      ExecStart = lib.concatStringsSep " " [
        "${server}/bin/zonos3-server ${model}/backbone-ptq.gguf"
        "--host 127.0.0.1 --port ${toString port} --gpu --zac-gpu"
        "--batch 1 --zac-threads 1 --tts-default-voices-dir ${model}/voices"
      ];
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  # Publish the speech API on the home interface. Keep the studio's management routes local.
  services.nginx.virtualHosts."octavian-tts" = {
    listen = [{ addr = "10.77.1.131"; inherit port; }];
    locations."= /v1/audio/speech" = {
      proxyPass = backend;
      extraConfig = ''
        proxy_buffering off;
        proxy_read_timeout 180s;
      '';
    };
    locations."= /v2/speakers" = {
      proxyPass = backend;
      extraConfig = "limit_except GET { deny all; }";
    };
    locations."= /v2/health".proxyPass = backend;
    locations."= /v1/models".proxyPass = backend;
    locations."/".return = "404";
  };
  networking.firewall.interfaces.enp4s0f0.allowedTCPPorts = [ port ];
}
