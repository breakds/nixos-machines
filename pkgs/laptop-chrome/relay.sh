# The personal box key can only reach Break's running Chrome on port 9555.
[[ ${SSH_ORIGINAL_COMMAND:-} == chrome-9555 ]] || {
  echo 'This key only connects to Chrome on port 9555.' >&2
  exit 1
}
if ! ss -H -ltnp 'sport = :9555' | awk '
  $4 == "127.0.0.1:9555" && /users:\(\("chrome",/ { found=1; next }
  $4 == "[::1]:9555" && /users:\(\("chrome",/ { next }
  { bad=1 } END { exit !(found && !bad) }
'; then
  echo 'Ask Break to start Chrome on claw with a loopback debugging port of 9555.' >&2
  exit 1
fi

exec node -e '
  const socket = require("node:net").connect(9555, "127.0.0.1");
  process.stdin.pipe(socket).pipe(process.stdout);
  socket.on("close", () => process.stdin.destroy());
  socket.on("error", error => { console.error(error.message); process.exitCode = 1; });
'
