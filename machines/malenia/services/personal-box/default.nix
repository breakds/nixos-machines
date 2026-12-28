{ config, pkgs, lib, ... }:

# A dccc box for personal workbenches: errands, finance, family, pet, smart
# home. It sees nothing of malenia unless bound in. Out of it go the internet,
# DNS, and the home services listed below; the rest of the LAN is dropped.

let
  name = "personal";
  user = config.services.dccc.user;
  group = config.users.users.${user}.group;
  home = "/home/${user}";
  link = "ve-${name}";

  # Both reservations belong to claw. OpenSSH tries the addresses for this name.
  clawAddresses = [ "10.77.1.47" "10.77.1.187" ];

  grappleAddress = "10.77.1.28";

  # Home services the box may reach on the LAN, as address and port. Home
  # Assistant, immich, and files.breakds.org are on octavian under public
  # names, so the box reaches them as it reaches the internet.
  lan = [
    { address = "10.77.1.1"; proto = "udp"; port = 53; }    # DNS
    { address = "10.77.1.1"; proto = "tcp"; port = 53; }
    { address = "10.77.1.128"; proto = "tcp"; port = 11081; } # basalt on lorian
    { address = "10.77.1.131"; proto = "tcp"; port = 22; }    # Forgejo ssh on octavian
  ] ++ map (address: { inherit address; proto = "tcp"; port = 22; }) (clawAddresses ++ [ grappleAddress ]);
  private = [ "10.0.0.0/8" "172.16.0.0/12" "192.168.0.0/16" "100.64.0.0/10" "169.254.0.0/16" ];

  # pi skills, one directory each under ./skills, linked into the box.
  skills = builtins.attrNames (builtins.readDir ./skills);

  cdp = pkgs.writeShellScriptBin "cdp" ''
    exec ${pkgs.nodejs-slim}/bin/node ${./cdp.mjs} "$@"
  '';

  # The command of the kagi-search skill. Break puts the key in the box by
  # hand at ~/.config/kagi/api-key.
  kagiSearch = pkgs.writeShellApplication {
    name = "kagi-search";
    runtimeInputs = [ pkgs.curl pkgs.jq ];
    text = builtins.readFile ./skills/kagi-search/kagi-search.sh;
  };

in {
  services.dccc.boxes.${name} = {
    hostAddress = "10.56.1.1";
    localAddress = "10.56.1.2";
  };

  # The box's data lives on the boxes drive: its root, and the workspaces
  # of its workbenches. container@NAME requires both mounts, so without the
  # drive the box does not start, rather than fill malenia's root.
  fileSystems."/var/lib/nixos-containers/${name}" = {
    device = "/srv/boxes/${name}/root";
    fsType = "none";
    options = [ "bind" "nofail" ];
    depends = [ "/srv/boxes" ];
  };
  fileSystems."/var/lib/dccc/boxes/${name}" = {
    device = "/srv/boxes/${name}/workspaces";
    fsType = "none";
    options = [ "bind" "nofail" ];
    depends = [ "/srv/boxes" ];
  };

  systemd.services."container@${name}" = {
    serviceConfig = {
      MemoryMax = "16G";
      CPUQuota = "800%";
    };
  };

  containers.${name}.config = {
    imports = [ ../../../../base/ssh-host-keys.nix ../pi-basalt.nix ];
    nixpkgs.pkgs = pkgs;

    nix.settings.experimental-features = [ "nix-command" "flakes" ];
    programs.direnv.enable = true;

    # The box's own secret broker: personal secrets in personal-pass, kept
    # apart from malenia's dccc-pass; approved commands run here. The host
    # reviews its requests in Secret grants (dccc docs/plans/secret-broker.md).
    # git.breakds.org goes to octavian on the LAN, by the ssh config below.
    services.dccc.secrets = {
      enable = true;
      store = "ssh://forgejo@git.breakds.org/breakds/personal-pass.git";
    };

    networking.hosts = lib.genAttrs clawAddresses (_: [ "claw" ]) // {
      "${grappleAddress}" = [ "grapple" ];
    };

    # The kirkwoods repo on git.breakds.org, through a deploy key made in the
    # box (~/.ssh/kirkwoods). Forgejo's ssh does not answer at the public
    # address, so git goes to octavian on the LAN.
    programs.ssh.extraConfig = ''
      Host claw grapple
        User breakds
        IdentityFile ~/.k/%n_chrome_pq
        IdentitiesOnly yes
        IdentityAgent none
        ForwardAgent no
      Host git.breakds.org
        HostName 10.77.1.131
        User forgejo
        IdentityFile ~/.ssh/kirkwoods
        IdentitiesOnly yes
    '';
    programs.ssh.knownHosts."git.breakds.org" = {
      hostNames = [ "git.breakds.org" "10.77.1.131" ];
      publicKeyFile = ../../../../data/keys/octavian_host_ed25519.pub;
    };
    programs.ssh.knownHosts.claw = {
      hostNames = [ "claw" ] ++ clawAddresses;
      publicKeyFile = ../../../../data/keys/claw_host_ed25519.pub;
    };
    programs.ssh.knownHosts.grapple = {
      hostNames = [ "grapple" grappleAddress ];
      publicKeyFile = ../../../../data/keys/grapple_host_ed25519.pub;
    };
    programs.git = {
      enable = true;
      config = {
        user.name = "Break Yang";
        user.email = "bds@breakds.org";
        # Benches share one checkout of main.
        pull.rebase = true;
      };
    };

    environment.systemPackages = with pkgs; [
      pi-coding-agent
      # Break logs in to agy and codex once inside the box (T218, T222).
      antigravity-cli
      codex
      git
      gh
      forgejo-cli
      jq
      curl
      kagiSearch
      cdp
      (callPackage ../../../../pkgs/laptop-chrome { })
      w3m
      poppler-utils
      # For a shell over ssh.
      tmux
      xh
      bat
      fd
      btop
    ];

    systemd.tmpfiles.rules = [
      "d ${home}/.pi/agent/skills 0755 ${user} ${group} -"
      "d ${home}/.config 0755 ${user} ${group} -"
      "d ${home}/.config/kagi 0700 ${user} ${group} -"
    ] ++ map (skill: "L+ ${home}/.pi/agent/skills/${skill} - - - - ${./skills + "/${skill}"}") skills;
  };

  # What leaves the box for the LAN: only the list above. dccc already closes
  # malenia itself to the box, but for its API.
  networking.firewall.extraCommands = ''
    iptables -N ${name}-box-out 2>/dev/null || iptables -F ${name}-box-out
    ${lib.concatMapStrings (s: ''
      iptables -A ${name}-box-out -d ${s.address} -p ${s.proto} --dport ${toString s.port} -j RETURN
    '') lan}
    ${lib.concatMapStrings (range: ''
      iptables -A ${name}-box-out -d ${range} -j DROP
    '') private}
    iptables -D FORWARD -i ${link} -j ${name}-box-out 2>/dev/null || true
    iptables -I FORWARD -i ${link} -j ${name}-box-out
    # The box has no IPv6.
    ip6tables -D FORWARD -i ${link} -j DROP 2>/dev/null || true
    ip6tables -I FORWARD -i ${link} -j DROP
  '';
  networking.firewall.extraStopCommands = ''
    iptables -D FORWARD -i ${link} -j ${name}-box-out 2>/dev/null || true
    ip6tables -D FORWARD -i ${link} -j DROP 2>/dev/null || true
  '';
}
