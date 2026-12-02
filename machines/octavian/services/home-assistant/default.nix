{ config, pkgs, lib, ... }:

# See README.md for solar hardware, power readings, and Wallbox verification.
let
  registry = (import ../../../../data/service-registry.nix).home-assistant;
  haPkgs = config.services.home-assistant.package.python3Packages;

  mkAcThermostat = { name, entity, coolAbove, coolTo, stopBelow
    , debounce ? { minutes = 1; }, }: [
      {
        alias = "Cool ${name}";
        mode = "single";
        triggers = [{
          trigger = "numeric_state";
          entity_id = entity;
          attribute = "current_temperature";
          above = coolAbove;
          for = debounce;
        }];
        conditions = [{
          condition = "state";
          entity_id = entity;
          state = "off";
        }];
        actions = [
          {
            action = "climate.set_hvac_mode";
            target.entity_id = entity;
            data.hvac_mode = "cool";
          }
          {
            action = "climate.set_temperature";
            target.entity_id = entity;
            data.temperature = coolTo;
          }
        ];
      }
      {
        alias = "Stop Cooling ${name}";
        mode = "single";
        triggers = [{
          trigger = "numeric_state";
          entity_id = entity;
          attribute = "current_temperature";
          below = stopBelow;
          for = debounce;
        }];
        conditions = [{
          condition = "state";
          entity_id = entity;
          state = "cool";
        }];
        actions = [{
          action = "climate.set_hvac_mode";
          target.entity_id = entity;
          data.hvac_mode = "off";
        }];
      }
    ];

in {
  networking.firewall.allowedTCPPorts = [ registry.port ];

  # NOTE: When starting a fresh instance, you will need to click "CREATE MY
  # SMART HOME" and set up your username and password.
  services.home-assistant = {
    enable = true;

    config = {
      default_config = { };

      http = {
        server_host = "0.0.0.0";
        server_port = registry.port;
        use_x_forwarded_for = true;
        trusted_proxies = [ "0.0.0.0" "127.0.0.1" "::1" ];
      };

      # Basic configuration
      homeassistant = {
        name = "BYCQ";
        longitude = -122.11206;
        latitude = 37.38086;
        unit_system = "metric";
        temperature_unit = "C";
        time_zone = "America/Los_Angeles";
        # external_url ensures HA issues links and cookies matching your public
        # domain so the Companion app’s login flow callbacks hit the right address.
        external_url = "https://${registry.domain}";
      };

      "automation ui" = "!include automations.yaml";

      "automation declared" = mkAcThermostat {
        name = "Garage";
        entity = "climate.gree_ac_garage";
        coolAbove = 30;
        coolTo = 25;
        stopBelow = 21;
      };

      script.office_ac_toggle = {
        alias = "Toggle Office AC";
        description = "Heat to 19°C when off; otherwise turn off.";
        icon = "mdi:air-conditioner";
        mode = "single";
        sequence = [
          {
            variables.response.message = "Office AC is unavailable.";
          }
          {
            choose = [
              {
                conditions = [{
                  condition = "state";
                  entity_id = "climate.gree_ac_office";
                  state = "off";
                }];
                sequence = [
                  {
                    action = "climate.set_hvac_mode";
                    target.entity_id = "climate.gree_ac_office";
                    data.hvac_mode = "heat";
                  }
                  {
                    action = "climate.set_temperature";
                    target.entity_id = "climate.gree_ac_office";
                    data.temperature = 19;
                  }
                  {
                    variables.response.message =
                      "Office AC is on, heating to 19 degrees.";
                  }
                ];
              }
              {
                conditions = [{
                  condition = "template";
                  value_template = "{{ has_value('climate.gree_ac_office') }}";
                }];
                sequence = [
                  {
                    action = "climate.set_hvac_mode";
                    target.entity_id = "climate.gree_ac_office";
                    data.hvac_mode = "off";
                  }
                  { variables.response.message = "Office AC is off."; }
                ];
              }
            ];
          }
          {
            stop = "Return the result to the caller.";
            response_variable = "response";
          }
        ];
      };

      ffmpeg = { };
    };

    extraComponents = [
      "mqtt"
      "esphome"
      "xiaomi"
      "xiaomi_aqara"
      "nest"
      "tuya"
      "yi"
      "bthome"
      "ecovacs"
      "whisper"
      "elevenlabs"
      "piper"
      "go2rtc"
      "matter"
      "thread"
      "wallbox"
    ];

    customComponents = with pkgs.home-assistant-custom-components;
      [ localtuya xiaomi_gateway3 bambu_lab ] ++ [
        (haPkgs.callPackage ../../../../pkgs/cync_lights/package.nix { })
        (haPkgs.callPackage ../../../../pkgs/gree_ac/package.nix { })
      ];

    extraPackages = python-pkgs:
      with python-pkgs; [
        psycopg2 # PostgreSQL support
        gtts # Google's TTS
        aiousbwatcher # USB
        radios
        pymetno
        pychromecast
        xiaomi-ble
        pyxiaomigateway
        python-miio
        miauth
        androidtvremote2
        spotifyaio
        rachiopy
        yeelight
        ibeacon-ble
        pyipp
        grpcio # For Nest
        grpcio-tools # For Nest
        grpcio-status # For Nest
        pyatv
        zigpy
        tinytuya
        elevenlabs
        aiohomekit
        ha-ffmpeg
        python-otbr-api

        # Weather
        accuweather
        pyopenweathermap

        # Calendar
        gcal-sync
        oauth2client
      ];
  };

  services.nginx.virtualHosts."${registry.domain}" = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://localhost:${toString registry.port}";
      proxyWebsockets = true;
    };
  };

  services.matter-server =
    let reg = (import ../../../../data/service-registry.nix).matter-server;
    in {
      enable = true;
      package = pkgs.python-matter-server.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./skip-unparseable-paa.patch ];
      });
      port = reg.port;
      # Pins python-matter-server's link-local interface. CHIP's C++ layer
      # has its own primary-interface auto-detect that this flag does NOT
      # influence — the actual fix for that is the igc kernel module
      # blacklist in machines/octavian/default.nix, which removes the
      # wrong NIC from CHIP's view entirely. This flag is defense-in-depth
      # for the python layer.
      extraArgs.primary-interface = "enp4s0f0";
    };
}
