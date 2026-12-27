let
  breakdsMalenia = builtins.readFile ../data/keys/breakds_malenia.pub;
  octavian = builtins.readFile ../data/keys/octavian_host_ed25519.pub;
  malenia = builtins.readFile ../data/keys/malenia_host_ed25519.pub;
  # Post-quantum (ML-KEM hybrid) age keys. age will not mix them with the
  # ssh keys above in one file, so each file switches whole (T104).
  breakdsPq = builtins.readFile ../data/keys/agenix_breakds_malenia.pub;
  octavianPq = builtins.readFile ../data/keys/octavian_host_age_pq.pub;
  maleniaPq = builtins.readFile ../data/keys/malenia_host_age_pq.pub;
  clawPq = builtins.readFile ../data/keys/claw_host_age_pq.pub;
in {
  "covenblossom-discord.age".publicKeys = [ breakdsPq octavianPq ];
  "frigate-camera-passwords.age".publicKeys = [ breakdsMalenia octavian ];
  "kanidm-oauth-grafana.age".publicKeys = [ breakdsPq octavianPq ];
  "kanidm-oauth-sftpgo.age".publicKeys = [ breakdsPq octavianPq ];
  "kanidm-oauth-forgejo.age".publicKeys = [ breakdsPq octavianPq ];
  "kanidm-oauth-immich.age".publicKeys = [ breakdsPq octavianPq ];
  "kanidm-oauth-gate.age".publicKeys = [ breakdsPq octavianPq ];
  "kener-r2-proxy.age".publicKeys = [ breakdsPq maleniaPq ];
  "kener-env.age".publicKeys = [ breakdsPq maleniaPq ];
  "zerobyte-app-secret.age".publicKeys = [ breakdsPq octavianPq ];
  "gate-cookie-secret.age".publicKeys = [ breakdsPq octavianPq ];
  "grafana-secret-key.age".publicKeys = [ breakdsMalenia octavian ];
  # CF_DNS_API_TOKEN=..., for ACME DNS challenges: a token with DNS edit and
  # zone read on breakds.net only.
  "cloudflare-env.age".publicKeys = [ breakdsPq octavianPq maleniaPq clawPq ];
  # The Index 01 ring's webhook signing secret, as entered in the Pebble app.
  "dccc-decree-secret.age".publicKeys = [ breakdsPq maleniaPq clawPq ];
  # Native API key shared by the Voice board and the dccc channel.
  "dccc-ha-voice.age".publicKeys = [ breakdsPq maleniaPq clawPq ];
  # psynk-mail's Gmail key: Google's authorized_user JSON (OAuth client
  # dccc-channels in project dccc-channels) for breakds@psynk.ai.
  "dccc-psynk-gmail.age".publicKeys = [ breakdsPq maleniaPq clawPq ];
  # personal-mail's Gmail key: Google's authorized_user JSON (OAuth client
  # dccc-channels in breakds@gmail.com's project dccc-channels-516917).
  "dccc-personal-gmail.age".publicKeys = [ breakdsPq maleniaPq clawPq ];
  # psynk-chat's Google Chat key: Google's authorized_user JSON (OAuth client
  # dccc-chat in project dccc-channels) for breakds@psynk.ai, with the scopes
  # chat.messages, chat.spaces.readonly, and chat.spaces.create; no Cloud scope,
  # which psynk.ai makes reauthenticate every 16 h (T138).
  "dccc-psynk-chat.age".publicKeys = [ breakdsPq maleniaPq clawPq ];
  # dccc-phone's keys as an EnvironmentFile: LIVEKIT_URL, LIVEKIT_API_KEY,
  # LIVEKIT_API_SECRET, SONIOX_API_KEY, OPENAI_API_KEY (homelab T220).
  "dccc-phone.age".publicKeys = [ breakdsPq maleniaPq clawPq ];
}
