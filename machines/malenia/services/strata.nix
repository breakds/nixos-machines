{ config, lib, pkgs, ... }:

let
  strata = pkgs.callPackage ../../../pkgs/strata {};
  weights = pkgs.callPackage ../../../pkgs/strata/qwen4.nix { inherit strata; };
  draft = pkgs.callPackage ../../../pkgs/strata/draft.nix { inherit strata; };
  model = "qwen4-35b-a3b-ud-iq4_xs";
  context = 400000;
  port = 11081;
  backend = 11082;
  personal = config.services.dccc.boxes.personal;
  piExtension = host: pkgs.writeText "pi-strata.ts" ''
    import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
    export default function (pi: ExtensionAPI) {
      pi.registerProvider("strata@malenia", {
        name: "Strata on malenia",
        baseUrl: "http://${host}:${toString port}/v1",
        api: "openai-completions",
        apiKey: "strata",
        models: [{
          id: "${model}",
          name: "Qwen4 35B A3B (malenia)",
          reasoning: true,
          input: ["text"],
          cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
          contextWindow: ${toString context},
          maxTokens: 16384,
          compat: { supportsDeveloperRole: false, supportsStore: false, maxTokensField: "max_tokens", thinkingFormat: "openai" },
          thinkingLevelMap: { off: "none", minimal: "low", medium: "high", max: "xhigh" },
        }],
      });
    }
  '';
  settings = pkgs.writeText "strata-qwen4.json" (builtins.toJSON {
    model_name = model;
    arch = "qwen4exp_q4_lite";
    exe = "${strata}/bin/strata";
    cwd = "/var/lib/strata";
    log = "/var/lib/strata/engine.log";
    tokenizer = "${weights}/pack/tokenizer";
    args = [
      "--pack" "${weights}/pack"
      "--native" "${weights}/trunk.gguf"
      "--native-dense-gguf" "${weights}/trunk.gguf"
      "--ple-gguf" "${weights}/ple.gguf"
      "--expert-profile" "${weights}/profile.bin"
      "--expert-cache" "auto" "--prefill" "4096" "--vram-reserve-mib" "512"
      "--kv" "int8" "--kv-resident" "32768" "--max-context" (toString context)
      "--spec" "2"
    ];
    # The picture reader starts with the first picture and stops when idle;
    # meanwhile the expert cache lends it GPU memory.
    vram_elastic = true;
    vision = {
      exe = "${strata}/bin/strata-vision";
      mmproj = "${weights}/mmproj.gguf";
      model = "${weights}/trunk.gguf";
      gpu = true;
      elastic = true;
    };
    qwen4_mtp = toString draft;
    qwen4_mtp_mode = "on";
    qwen4_mtp_spec = 3;
    effort = "off";
    thinking = "off";
    drafting = "off";
  });
in {
  systemd.services.strata-qwen4 = {
    description = "Strata Qwen4 inference on malenia";
    wantedBy = [ "multi-user.target" ];
    path = [ config.hardware.nvidia.package.bin ];
    serviceConfig = {
      ExecStart = "${strata}/bin/strata-server --config ${settings} --host 127.0.0.1 --port ${toString backend} --parallel 1 --offline";
      DynamicUser = true;
      SupplementaryGroups = [ "video" "render" ];
      StateDirectory = "strata";
      WorkingDirectory = "/var/lib/strata";
      Environment = [ "HOME=/var/lib/strata" "PYTHONUNBUFFERED=1" ];
      MemoryMax = "32G";
      MemorySwapMax = 0;
      LimitMEMLOCK = "infinity";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  # Keep model management on loopback. Allow LAN clients to stream inference.
  services.nginx.virtualHosts.strata = {
    listen = [ { addr = "0.0.0.0"; inherit port; } ];
    extraConfig = ''
      allow 127.0.0.1;
      allow 10.77.1.0/24;
      allow ${personal.localAddress};
      deny all;
      client_max_body_size 32m;
    '';
    locations."~ ^/v1/(models|chat/completions)$" = {
      proxyPass = "http://127.0.0.1:${toString backend}";
      extraConfig = ''
        proxy_buffering off;
        proxy_read_timeout 1800s;
      '';
    };
    locations."/".return = "404";
  };
  networking.firewall.allowedTCPPorts = [ port ];
  # Insert after dccc sets up its box rules, ahead of its catch-all input refusal.
  networking.firewall.extraCommands = lib.mkAfter ''
    iptables -I nixos-fw -i ve-personal -s ${personal.localAddress} -d ${personal.hostAddress} \
      -p tcp --dport ${toString port} -m conntrack --ctstate NEW -j nixos-fw-accept
  '';

  home-manager.users.breakds.home.file.".pi/agent/extensions/strata.ts".source =
    piExtension "127.0.0.1";

  containers.personal.config = { config, ... }:
    let
      user = config.services.dccc.user;
      group = config.users.users.${user}.group;
      extensions = "/home/${user}/.pi/agent/extensions";
    in {
      systemd.tmpfiles.rules = [
        "d ${extensions} 0755 ${user} ${group} -"
        "L+ ${extensions}/strata.ts - - - - ${piExtension personal.hostAddress}"
      ];
    };
}
