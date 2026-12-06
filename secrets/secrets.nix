let
  breakdsMalenia = builtins.readFile ../data/keys/breakds_malenia.pub;
  octavian = builtins.readFile ../data/keys/octavian_host_ed25519.pub;
  malenia = builtins.readFile ../data/keys/malenia_host_ed25519.pub;
  # Post-quantum (ML-KEM hybrid) age keys. age will not mix them with the
  # ssh keys above in one file, so each file switches whole (T104).
  breakdsPq = builtins.readFile ../data/keys/agenix_breakds_malenia.pub;
  octavianPq = builtins.readFile ../data/keys/octavian_host_age_pq.pub;
  maleniaPq = builtins.readFile ../data/keys/malenia_host_age_pq.pub;
in {
  "frigate-camera-passwords.age".publicKeys = [ breakdsMalenia octavian ];
  "kanidm-oauth-grafana.age".publicKeys = [ breakdsMalenia octavian ];
  "kanidm-oauth-sftpgo.age".publicKeys = [ breakdsMalenia octavian ];
  "kanidm-oauth-forgejo.age".publicKeys = [ breakdsMalenia octavian ];
  "kanidm-oauth-immich.age".publicKeys = [ breakdsMalenia octavian ];
  "kanidm-oauth-gate.age".publicKeys = [ breakdsMalenia octavian ];
  "kener-r2-proxy.age".publicKeys = [ breakdsMalenia malenia ];
  "kener-env.age".publicKeys = [ breakdsMalenia malenia ];
  "zerobyte-app-secret.age".publicKeys = [ breakdsMalenia octavian ];
  "gate-cookie-secret.age".publicKeys = [ breakdsMalenia octavian ];
  "grafana-secret-key.age".publicKeys = [ breakdsMalenia octavian ];
  # CF_DNS_API_TOKEN=..., for ACME DNS challenges: a token with DNS edit and
  # zone read on breakds.net only.
  "cloudflare-env.age".publicKeys = [ breakdsPq octavianPq maleniaPq ];
  # The Index 01 ring's webhook signing secret, as entered in the Pebble app.
  "dccc-decree-secret.age".publicKeys = [ breakdsMalenia malenia ];
  # psynk-mail's Gmail key: Google's authorized_user JSON (OAuth client
  # dccc-channels in project dccc-channels) for breakds@psynk.ai.
  "dccc-psynk-gmail.age".publicKeys = [ breakdsPq maleniaPq ];
  # personal-mail's Gmail key: Google's authorized_user JSON (OAuth client
  # dccc-channels in breakds@gmail.com's project dccc-channels-516917).
  "dccc-personal-gmail.age".publicKeys = [ breakdsPq maleniaPq ];
}
