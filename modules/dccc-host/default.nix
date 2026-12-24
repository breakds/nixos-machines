# dccc on a host of the homelab. dccc lives on malenia; `dccc teleport` may
# move it to another host that turns this on, such as claw while malenia is
# down, and back (homelab T209). Each host gives its own name; the rest is
# shared. Boxes stay with the host that declares them.
{ config, lib, ... }:

let
  cfg = config.vital.dccc;
  registry = import ../../data/service-registry.nix;
  ports = registry.dccc.ports;
  secret = name: ../../secrets + "/${name}.age";

in {
  options.vital.dccc = {
    enable = lib.mkEnableOption "dccc on this host";

    domain = lib.mkOption {
      type = lib.types.str;
      example = "dccc.breakds.net";
      description = ''
        The app's name: a DNS-only Cloudflare record to this host's LAN
        address, with a certificate by DNS challenge.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.dccc = {
      enable = true;
      user = "breakds";

      # Where dccc lives, and the hosts it may be teleported between, as
      # breakds reaches them over SSH.
      host = "malenia";
      teleport.hosts = {
        malenia = "10.77.1.185";
        claw = "10.77.1.47";
      };

      # Reachable from the home network. dccc has no login.
      listenAddress = "0.0.0.0";
      openFirewall = true;
      appPort = ports.app;
      pagesPort = ports.pages;
      webhookPort = ports.webhook;
      runtimePort = ports.runtime;
      gatewayPort = ports.gateway;
      channelsPort = ports.channels;
      # HTTPS, for the microphone.
      useACMEHost = cfg.domain;

      secrets = {
        enable = true;
        origin = "https://${cfg.domain}";
        # Read with the broker's read-only deploy key; `dccc secret sync` pulls it.
        store = "ssh://forgejo@${registry.forgejo.domain}/breakds/dccc-pass.git";
        kanidm = {
          issuer = "https://${registry.kanidm.domain}/oauth2/openid/dccc-secret";
          clientId = "dccc-secret";
        };
        # Each host's /var/lib/dccc-teleport/key.pub; a host accepts the
        # others', only to receive the broker's state.
        teleportKeys = lib.attrValues (
          builtins.removeAttrs {
            malenia = builtins.readFile ../../data/keys/dccc_teleport_malenia.pub;
            claw = builtins.readFile ../../data/keys/dccc_teleport_claw.pub;
          } [ config.networking.hostName ]
        );
      };

      # Read a reply aloud with octavian's speech server (T117, T118):
      # Imogen for English, Meilin for Chinese.
      speech = {
        url = "http://10.77.1.131:${toString registry.tts.port}/v1/audio/speech";
        voices = {
          en = { model = "zonos3"; voice = "default_dc4148e7c1ab4e3a"; };
          zh = { model = "zonos3"; voice = "default_1e20a46a5fa8032f"; language = "cmn"; };
        };
      };

      # dccc-channels. Its keys: ring-webhook, the Index 01 ring's webhook
      # secret, as entered in the Pebble app; the channel ring names it. The
      # ring's recordings come through decree.breakds.org on octavian, which
      # reaches malenia only. psynk-gmail, the Gmail key of breakds@psynk.ai;
      # the channel psynk-mail names it. personal-gmail, the same for
      # breakds@gmail.com and the channel personal-mail. psynk-chat, the
      # Google Chat key of breakds@psynk.ai; the channel psynk-chat names it.
      channels = {
        enable = true;
        keys.ring-webhook = config.age.secrets.dccc-decree-secret.path;
        keys.ha-voice = config.age.secrets.dccc-ha-voice.path;
        keys.psynk-gmail = config.age.secrets.dccc-psynk-gmail.path;
        keys.personal-gmail = config.age.secrets.dccc-personal-gmail.path;
        keys.psynk-chat = config.age.secrets.dccc-psynk-chat.path;
      };
    };

    # To the app: http://<domain>/, and old bookmarks on 7400, both http://
    # and https://. Drop 7400 once nothing uses it.
    services.nginx.virtualHosts.dccc-redirect = {
      listen = [
        { addr = "0.0.0.0"; port = 80; }
        { addr = "0.0.0.0"; port = 7400; ssl = true; }
      ];
      addSSL = true;
      useACMEHost = cfg.domain;
      extraConfig = ''
        # Plain HTTP on 7400: 301, not nginx's 400.
        error_page 497 =301 https://${cfg.domain}$request_uri;
      '';
      locations."/".return = "301 https://${cfg.domain}$request_uri";
    };

    networking.firewall.allowedTCPPorts = [ 80 7400 ];

    # Read by systemd as root (LoadCredential), so root may own them.
    age.secrets = lib.genAttrs [
      "dccc-decree-secret"
      "dccc-ha-voice"
      "dccc-psynk-gmail"
      "dccc-personal-gmail"
      "dccc-psynk-chat"
      "cloudflare-env"
    ] (name: { file = secret name; });

    # A Cloudflare DNS challenge, for a name that points at a LAN address
    # (DNS only, not proxied).
    security.acme = {
      acceptTerms = true;
      defaults.email = "bds@breakds.org";
      certs.${cfg.domain} = {
        dnsProvider = "cloudflare";
        group = config.services.nginx.group;
        environmentFile = config.age.secrets.cloudflare-env.path;
      };
    };
  };
}
