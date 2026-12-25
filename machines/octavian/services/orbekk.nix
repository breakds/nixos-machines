{ config, pkgs, lib, ... }:
let
  address = "2001:470:8e2e:1000::2008";
  dragon = "msfXBbmViSmxLKD3R0WrcQSRTyMrcoM67FoD7VevEn0=";
  peerUnit = "wireguard-wg-kj-peer-dragon.service";
  # The Borg module supplies the forced command and repository restriction.
  sshConfig = pkgs.writeText "sshd-orbekk.conf" ''
    AddressFamily inet6
    ListenAddress [${address}]:22
    HostKey /etc/ssh/ssh_host_ed25519_key
    PidFile none
    UsePAM yes
    AllowUsers borg
    AuthenticationMethods publickey
    PubkeyAcceptedAlgorithms ssh-mldsa44-ed25519
    AuthorizedKeysFile /etc/ssh/authorized_keys.d/borg
    PasswordAuthentication no
    KbdInteractiveAuthentication no
    DisableForwarding yes
    PermitTTY no
    PermitUserRC no
  '';
in
{
  services.borgbackup.repos.orbekk = {
    path = "/var/lib/borgbackup/orbekk";
    authorizedKeys = [ (lib.removeSuffix "\n" (builtins.readFile ../../../data/keys/dragon.pub)) ];
  };

  # Only the encrypted UDP socket stays on the host. WireGuard moves into
  # orbekk before it gets an address or any routes. There is no veth pair.
  networking.wireguard.interfaces.wg-kj = {
    preSetup = "ip netns add orbekk";
    interfaceNamespace = "orbekk";
    postSetup = "ip netns exec orbekk wg show wg-kj public-key";
    postShutdown = "ip netns del orbekk";
    ips = [ "${address}/128" ];
    privateKeyFile = "/var/lib/wireguard/wg-kj.key";
    generatePrivateKeyFile = true;
    peers = [{
      name = "dragon";
      publicKey = dragon;
      # Narrow to the backup machine's /128 once KJ confirms the source.
      allowedIPs = [ "2001:470:8e2e::/48" ];
    }];
  };

  # The isolated namespace has no DNS route. Resolve the outer IPv4 endpoint
  # on the host. A failed lookup leaves the last working endpoint in place.
  systemd.services.orbekk-endpoint = {
    after = [ peerUnit ];
    requisite = [ peerUnit ];
    wantedBy = [ peerUnit ];
    path = [ pkgs.glibc.bin pkgs.iproute2 pkgs.wireguard-tools pkgs.gawk ];
    serviceConfig.Type = "oneshot";
    script = ''
      address=$(getent ahostsv4 vpn.orbekk.com | awk 'NR == 1 {print $1}')
      test -n "$address"
      ip netns exec orbekk wg set wg-kj peer '${dragon}' endpoint "$address:40422" persistent-keepalive 25
      ip netns exec orbekk wg show wg-kj latest-handshakes
    '';
  };
  systemd.timers.orbekk-endpoint = {
    wantedBy = [ "timers.target" ];
    timerConfig.OnBootSec = "5min";
    timerConfig.OnUnitActiveSec = "5min";
  };

  systemd.services.orbekk-sshd = {
    after = [ "wireguard-wg-kj.service" "sshd.service" ];
    bindsTo = [ "wireguard-wg-kj.service" ];
    wantedBy = [ "wireguard-wg-kj.service" ];
    unitConfig.RequiresMountsFor = "/var/lib/borgbackup/orbekk";
    serviceConfig = {
      NetworkNamespacePath = "/run/netns/orbekk";
      ExecStart = "${config.services.openssh.package}/bin/sshd -D -e -f ${sshConfig}";
      Restart = "on-failure";
    };
  };
}
