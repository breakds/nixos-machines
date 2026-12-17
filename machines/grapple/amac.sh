# Use AMAC's public files to check each CDN address before opening Chrome.
umask 077
profile="${XDG_DATA_HOME:-$HOME/.local/share}/amac-chrome"
site=peixun.amac.org.cn
scripts=s-amac.ataschool.cn
images=o-file.ataschool.cn

probe() {
  local name=$1 path=$2 ip status
  shift 2
  ip=$(host -W 1 -R 1 -t A "$name" "$@" | awk '/has address/ {print $NF; exit}') || return 0
  [[ $ip =~ ^[0-9]+(\.[0-9]+){3}$ ]] || return 0
  status=$(curl -q -s --compressed --max-time 3 --max-filesize 524288 \
    --resolve "$name:443:$ip" -o /dev/null -w '%{http_code}' "https://$name$path") || return 0
  if [[ $status == 200 ]]; then
    printf '%s %s\n' "$name" "$ip"
  fi
}

# Keep the first HTTPS success for each hostname. Unmapped hosts use Chrome's DNS.
declare -A selected=()
rules=
while read -r name ip; do
  [[ -z ${selected[$name]:-} ]] || continue
  selected[$name]=$ip
  rules+="${rules:+, }MAP $name $ip"
  if (( ${#selected[@]} == 3 )); then break; fi
done < <(
  probe "$site" / &
  for dns in '' 1.1.1.1 8.8.8.8 9.9.9.9; do
    probe "$scripts" /client/js/player/assets/plugin/aliplayer-min.js ${dns:+"$dns"} &
    probe "$images" /t0/favicon/e3/7e/d1/c6/eb/60/1a/8d/ba/a0/e37ed1c6eb601a8dbaa07157bff20e70.ico ${dns:+"$dns"} &
  done
  wait
)

exec google-chrome --user-data-dir="$profile" --no-first-run --no-default-browser-check \
  --disable-background-mode ${rules:+"--host-resolver-rules=$rules"} --new-window "https://$site/"
