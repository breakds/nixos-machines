// Give CDP clients an HTTP endpoint on loopback. Each accepted connection
// gets one SSH session running the fixed Chrome relay on claw.
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { once } from 'node:events';

const args = process.argv.slice(2);
if (args.length !== 3 || args[0] !== 'claw' || args[1] !== '--port' || args[2] !== '9555') {
  console.error('The personal box has a 9555-only grant. Ask Break to start Chrome on claw on port 9555, then run laptop-chrome claw --port 9555.');
  process.exit(2);
}
const ssh = ['-T', '-S', 'none', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=4',
  '-o', 'StrictHostKeyChecking=yes', '-o', 'ClearAllForwardings=yes',
  '-o', 'ServerAliveInterval=10', '-o', 'ServerAliveCountMax=2', 'claw'];

const sessions = new Set();
const server = createServer({ pauseOnConnect: true }, socket => {
  const child = spawn('ssh', [...ssh, 'chrome-9555'],
    { stdio: [socket, socket, 'inherit'] });
  // ssh owns the connection now. Drop our copy so EOF reaches the client.
  socket.destroy();
  sessions.add(child);
  child.on('close', () => sessions.delete(child));
  child.on('error', error => console.error(error.message));
});

function stop(code) {
  server.close();
  for (const child of sessions) child.kill();
  process.exit(code);
}
process.on('SIGINT', () => stop(130));
process.on('SIGTERM', () => stop(143));
process.on('SIGHUP', () => stop(129));

try {
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const address = '127.0.0.1:' + server.address().port;
  const url = 'http://' + address;
  const response = await fetch(url + '/json/version', { signal: AbortSignal.timeout(10000) });
  if (!response.ok) throw new Error('Chrome discovery returned HTTP ' + response.status);
  const version = await response.json();
  const ws = new URL(version.webSocketDebuggerUrl);
  if (!version.Browser?.startsWith('Chrome/') || ws.origin !== 'ws://' + address ||
      !/^\/devtools\/browser\/[A-Za-z0-9-]+$/.test(ws.pathname))
    throw new Error('Unexpected Chrome endpoint on claw port 9555.');
  console.log(url);
} catch (error) {
  console.error(error.message);
  stop(1);
}
