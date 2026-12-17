# systemd passes one local Chrome connection on stdin and stdout.
umask 077
IFS=' ' read -r -t 5 -n 512 verb address _ || exit 0
case "$verb $address" in
  "CONNECT $site:443") path=/ ;;
  "CONNECT $scripts:443") path=/client/js/player/assets/plugin/aliplayer-min.js ;;
  "CONNECT $images:443") path=/t0/favicon/e3/7e/d1/c6/eb/60/1a/8d/ba/a0/e37ed1c6eb601a8dbaa07157bff20e70.ico ;;
  *) printf 'HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n'; exit 0 ;;
esac
domain=${address%:443}
for ((i=0; i<64; i++)); do
  IFS= read -r -t 3 -n 4096 line || exit 0
  [[ $line == $'\r' ]] && break
done
[[ $line == $'\r' ]] || exit 0

probe() {
  local ip status
  ip=$(host -W 1 -R 1 -t A "$domain" "$@" | awk '/has address/ {print $NF; exit}') || return 0
  [[ $ip =~ ^[0-9]+(\.[0-9]+){3}$ ]] || return 0
  status=$(curl -q -s --noproxy '*' --compressed --max-time 3 --max-filesize 524288 \
    --resolve "$domain:443:$ip" -o /dev/null -w '%{http_code}' "https://$domain$path") || return 0
  if [[ $status == 200 ]]; then
    printf '%s\n' "$ip"
  fi
}

# Chrome opens several connections at once. Share one race per host for two minutes.
cache=$XDG_RUNTIME_DIR/amac-$domain
exec 9>"$cache.lock"
flock 9
if ! { [[ -s $cache ]] && read -r expires ip < "$cache" && (( EPOCHSECONDS < expires )); }; then
  if read -r ip < <(
    probe &
    if [[ $domain != "$site" ]]; then
      for dns in 1.1.1.1 8.8.8.8 9.9.9.9; do probe "$dns" & done
    fi
    wait
  ); then
    printf '%s %s\n' "$((EPOCHSECONDS + 120))" "$ip" > "$cache"
  else
    ip=$domain
    printf '%s %s\n' "$((EPOCHSECONDS + 5))" "$ip" > "$cache"
  fi
fi
flock -u 9

# Only Chrome speaks TLS on this connection. Pass the encrypted stream unchanged.
printf 'HTTP/1.1 200 Connection Established\r\n\r\n'
exec nc -N -w 90 "$ip" 443
