{ writeShellScriptBin, nodejs-slim, openssh }:

writeShellScriptBin "laptop-chrome" ''
  export PATH=${openssh}/bin:$PATH
  exec ${nodejs-slim}/bin/node ${./client.mjs} "$@"
''
