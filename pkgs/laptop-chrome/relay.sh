# The forced command supplies the laptop name. Treat the requested SSH
# command as data; the peer can never select a TCP destination.
laptop=$1
unit='laptop-chrome.service'
endpoint="$HOME/.local/share/laptop-chrome/DevToolsActivePort"
die() { echo "$*" >&2; exit 1; }

managed_endpoint() {
  local -a lines
  [[ -r $endpoint ]] || return 1
  mapfile -t lines < "$endpoint"
  port=${lines[0]:-}
  path=${lines[1]:-}
  [[ $port =~ ^[1-9][0-9]{0,4}$ && $path =~ ^/devtools/browser/[a-zA-Z0-9-]+$ ]] || return 1
  (( port <= 65535 )) && [[ $laptop != claw || $port == 19227 ]] || return 1
  pid=$(systemctl --user show "$unit" --property=MainPID --value) || return 1
  [[ $pid =~ ^[1-9][0-9]*$ ]] && chrome_listener
}

chrome_listener() {
  ss -H -ltnp "sport = :$port" | awk -v port="$port" -v pid="$pid" '
    /users:\(\("chrome",/ && (!pid || index($0, "pid="pid",")) {
      if ($4 == "127.0.0.1:"port) { found=1; next }
      if ($4 == "[::1]:"port) next
    }
    { bad=1 } END { exit !(found && !bad) }
  '
}

case "${SSH_ORIGINAL_COMMAND:-}" in
  chrome-9555)
    [[ $laptop == claw ]] || die 'The hand-started Chrome grant belongs to claw.'
    port=9555
    pid=
    chrome_listener || die 'Ask Break to start Chrome on claw on loopback port 9555.'
    ;;
  managed-start)
    systemctl --user is-active --quiet graphical-session.target || die 'Log in to the laptop desktop first.'
    systemctl --user start "$unit"
    for ((i=0; i<60; i++)); do
      if managed_endpoint; then printf '%s\n' "$path"; exit 0; fi
      systemctl --user is-active --quiet "$unit" || break
      sleep 0.25
    done
    die 'The managed Chrome did not publish its loopback debugging endpoint.'
    ;;
  managed-connect\ *)
    managed_endpoint && [[ $SSH_ORIGINAL_COMMAND == "managed-connect $path" ]] ||
      die 'Managed Chrome endpoint changed. Run laptop-chrome again.'
    ;;
  *) die 'This key only connects to the laptop Chrome.' ;;
esac

exec node -e '
  const socket = require("node:net").connect(Number(process.argv[1]), "127.0.0.1");
  process.stdin.pipe(socket).pipe(process.stdout);
  socket.on("close", () => process.stdin.destroy());
  socket.on("error", error => { console.error(error.message); process.exitCode = 1; });
' "$port"
