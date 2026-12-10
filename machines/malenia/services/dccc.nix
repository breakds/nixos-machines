{ config, dccc, pkgs, ... }:

let ports = (import ../../../data/service-registry.nix).dccc.ports;

in {
  # Enabled for breakds by inputs.dccc.nixosModules.malenia.
  config.services.dccc = {
    # Reachable from the home network. dccc has no login.
    listenAddress = "0.0.0.0";
    openFirewall = true;
    appPort = ports.app;
    pagesPort = ports.pages;
    webhookPort = ports.webhook;
    runtimePort = ports.runtime;
    gatewayPort = ports.gateway;
    channelsPort = ports.channels;
    # HTTPS, for the microphone: https://dccc.breakds.net/.
    useACMEHost = "dccc.breakds.net";

    # Every box asks the router, not what malenia had when the box started:
    # none, if before its network was up (T77, 2026-11-29).
    boxNameservers = [ "10.77.1.1" ];

    secrets = {
      enable = true;
      origin = "https://dccc.breakds.net";
      # Read with the broker's read-only deploy key; `dccc secret sync` pulls it.
      store = "ssh://forgejo@${(import ../../../data/service-registry.nix).forgejo.domain}/breakds/dccc-pass.git";
      kanidm = {
        issuer = "https://${(import ../../../data/service-registry.nix).kanidm.domain}/oauth2/openid/dccc-secret";
        clientId = "dccc-secret";
      };
    };

    # Read a reply aloud with octavian's speech server (T117, T118):
    # Imogen for English, Meilin for Chinese.
    speech = {
      url = "http://10.77.1.131:${toString (import ../../../data/service-registry.nix).tts.port}/v1/audio/speech";
      voices = {
        en = { model = "zonos3"; voice = "default_dc4148e7c1ab4e3a"; };
        zh = { model = "zonos3"; voice = "default_1e20a46a5fa8032f"; language = "cmn"; };
      };
    };

    # dccc-channels. Its keys: ring-webhook, the Index 01 ring's webhook
    # secret, as entered in the Pebble app; the channel ring names it. The
    # ring's recordings come through decree.breakds.org on octavian.
    # psynk-gmail, the Gmail key of breakds@psynk.ai; the channel psynk-mail
    # names it. personal-gmail, the same for breakds@gmail.com and the
    # channel personal-mail. psynk-chat, the Google Chat key of
    # breakds@psynk.ai; the channel psynk-chat names it.
    channels = {
      enable = true;
      keys.ring-webhook = config.age.secrets.dccc-decree-secret.path;
      keys.ha-voice = config.age.secrets.dccc-ha-voice.path;
      keys.psynk-gmail = config.age.secrets.dccc-psynk-gmail.path;
      keys.personal-gmail = config.age.secrets.dccc-personal-gmail.path;
      keys.psynk-chat = config.age.secrets.dccc-psynk-chat.path;
    };
  };

  # To the app: http://dccc.breakds.net/, and old bookmarks on 7400, both
  # http:// and https://. Drop 7400 once nothing uses it.
  config.services.nginx.virtualHosts.dccc-redirect = {
    listen = [
      { addr = "0.0.0.0"; port = 80; }
      { addr = "0.0.0.0"; port = 7400; ssl = true; }
    ];
    addSSL = true;
    useACMEHost = "dccc.breakds.net";
    extraConfig = ''
      # Plain HTTP on 7400: 301, not nginx's 400.
      error_page 497 =301 https://dccc.breakds.net$request_uri;
    '';
    locations."/".return = "301 https://dccc.breakds.net$request_uri";
  };

  config.networking.firewall.allowedTCPPorts = [ 80 7400 ];

  # Read by systemd as root (LoadCredential), so root may own it.
  config.age.secrets.dccc-decree-secret.file = ../../../secrets/dccc-decree-secret.age;
  config.age.secrets.dccc-ha-voice.file = ../../../secrets/dccc-ha-voice.age;
  config.age.secrets.dccc-psynk-gmail.file = ../../../secrets/dccc-psynk-gmail.age;
  config.age.secrets.dccc-personal-gmail.file = ../../../secrets/dccc-personal-gmail.age;
  config.age.secrets.dccc-psynk-chat.file = ../../../secrets/dccc-psynk-chat.age;

  # As home.breakds.net on octavian: a Cloudflare DNS challenge, for a name
  # that points at malenia's LAN address (DNS only, not proxied).
  config.security.acme = {
    acceptTerms = true;
    defaults.email = "bds@breakds.org";
    certs."dccc.breakds.net" = {
      dnsProvider = "cloudflare";
      group = config.services.nginx.group;
      environmentFile = config.age.secrets.cloudflare-env.path;
    };
  };

  config.age.secrets.cloudflare-env.file = ../../../secrets/cloudflare-env.age;
}
