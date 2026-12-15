rec {
  covenblossom = {
    apexDomain = "covenblossom.com";
    domain = "www.covenblossom.com";
    adminDomain = "floral.breakds.net";
    port = 8714;
  };

  hydra = {
    domain = "hydra.breakds.org";
    port = 5855;
  };

  docker-registry = {
    domain = "docker.breakds.org";
    port = 5050;
  };

  iventoy = {
    # Upstream defaults. Changing these reservations also requires updating
    # iVentoy's saved settings; its launcher does not configure listening ports.
    ports = {
      ui = 26000;
      http = 16000;
      nbd = 10809;
      iscsi = 3260;
      nfs = 12049;
      smb = 10445;
      tftp = 69; # UDP; all other ports above use TCP.
    };
  };

  scenes.domain = "scenes.breakds.net";

  kener.ports = {
    http = 7460; # LAN IPv4 and SSH-forwarded management.
    https = 7461; # Read-only LAN dashboard.
  };

  grafana = {
    domain = "grafana.breakds.org";
    port = 5810;
  };

  # Kanidm IdP (OIDC). The port is loopback-only; nginx proxies to it over
  # https because kanidm terminates its own TLS.
  kanidm = {
    domain = "being.breakds.org";
    port = 5830;
  };

  # oauth2-proxy forward-auth gate: services with no authentication of their
  # own are exposed behind nginx auth_request against this (see gate.nix).
  gate = {
    domain = "gate.breakds.org";
    port = 5840;
  };

  solar-assistant = {
    domain = "solar.breakds.org";
  };

  prometheus = {
    port = 5820;
    exporters = {
      node.port = 5821;
      zfs.port = 5822;      
      nginx.port = 5823;
      nvidia-gpu.port = 5824;
      unbound.port = 5825;
      dnsmasq.port = 5826;
    };
  };

  # Deprecated
  traintrack = {
    agents = {
      lorian = { port = 5975; };
      malenia = { port = 5975; };
      octavian = { port = 5975; };
    };
    central = {
      octavian = { port = 5976; };
    };
  };

  sftpgo = {
    domain = "files.breakds.org";
    adminDomain = "files-admin.breakds.net";
    ports = {
      client = 18082; # Served through nginx.
      admin = 18083; # Served through nginx on the home LAN.
      webdav = 18084; # Served through nginx at /dav/.
    };
  };

  immich = {
    domain = "pic.breakds.org";
    port = 2283;
  };

  sharing = {
    port = 7478;
  };

  syncthing = {
    # syncthing also reserves 22000 and 21027.
    gui = {
      port = 8384;
    };
  };

  nix-serve = {
    port = 17777;
  };

  kiseki = {
    domain = "kiseki.breakds.org";
    port = 28603;
  };

  localsend = {
    port = 53317;
  };

  rustdesk-server = {
    ports = [21115 21116 21117 21118 21119];
  };

  temporal = {
    domain = "temporal.breakds.net";
    ports = {
      api = 7233;
      ui = 8233;

      # Inter-service ports
      pprof = 7236;
      frontendMembership = 7237;
      frontendHttp = 7238;
      matching = 7239;
      matchingMembership = 7240;
      history = 7241;
      historyMembership = 7242;
      worker = 7243;
    };
    uid = 823;
    gid = 823;
  };

  glance = {
    domain = "home.breakds.net";
    port = 7010;
  };

  meilisearch = {
    port = 7700;
  };

  karakeep = {
    domain = "karakeep.breakds.org";
    ports = {
      ui = 7020;
      browser = 7021;
    };
  };

  atuin = {
    domain = "atuin.breakds.org";
    port = 7077;
  };

  home-assistant = {
    domain = "hast.breakds.org";
    port = 7123;
  };

  go2rtc = {
    ports = {
      api = 1984;
      rtsp = 8554;
    };
  };

  frigate = {
    domain = "frigate.breakds.org";
    ports = {
      # Fixed internal ports reserved by the upstream NixOS module.
      internal = 5000;
      api = 5001;
      mqttWebsocket = 5002;
      jsmpeg = 8082;
      rtmp = 1935;
    };
  };

  wyoming = {
    piper.port = 10200;
    faster-whisper.port = 10300;
    openwakeword.port = 10400;
  };

  matter-server = {
    port = 5580;
  };

  komga = {
    port = 25600;
  };

  tts.port = 1919;

  stt-server = {
    port = 15751;
  };

  toylet-notes = {
    domain = "toylet.breakds.org";
    port = 7030;
  };

  # `app` is the one to open in a browser. `runtime`, `gateway`, and
  # `channels` are loopback-only. `webhook` serves only the channels' pushes:
  # POST /decree, for the Index 01 ring; octavian passes it on from
  # `decreeDomain`.
  dccc = {
    decreeDomain = "decree.breakds.org";
    ports = {
      app = 443;
      pages = 7401;
      webhook = 7402;
      runtime = 7410;
      gateway = 7411;
      channels = 7412;
    };
  };

  shepherd = {
    port = 10201;
  };

  vllm = {
    port = 11080;
  };

  forgejo = {
    domain = "git.breakds.org";
    port = 5970;
  };
}
