// Give CDP clients an HTTP endpoint on loopback. Each accepted connection
// gets one SSH session running the restricted Chrome relay on the laptop.
import { execFileSync, spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { once } from 'node:events';

const [laptop, ...args] = process.argv.slice(2);
const handStarted = laptop === 'claw' && args.length === 2 && args[0] === '--port' && args[1] === '9555';
if (!['claw', 'grapple'].includes(laptop) || (args.length && !handStarted)) {
  console.error('Usage: laptop-chrome claw [--port 9555] | laptop-chrome grapple');
  process.exit(2);
}
const ssh = ['-T', '-S', 'none', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=4',
  '-o', 'StrictHostKeyChecking=yes', '-o', 'ClearAllForwardings=yes',
  '-o', 'ServerAliveInterval=10', '-o', 'ServerAliveCountMax=2', laptop];

let command = 'chrome-9555';
let browserPath;
const sessions = new Set();
const server = createServer({ pauseOnConnect: true }, socket => {
  const child = spawn('ssh', [...ssh, command],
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
  if (!handStarted) {
    browserPath = execFileSync('ssh', [...ssh, 'managed-start'], {
      encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'], timeout: 45000
    }).trim();
    if (!/^\/devtools\/browser\/[A-Za-z0-9-]+$/.test(browserPath))
      throw new Error('Unexpected managed Chrome endpoint.');
    command = 'managed-connect ' + browserPath;
  }
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const address = '127.0.0.1:' + server.address().port;
  const url = 'http://' + address;
  const response = await fetch(url + '/json/version', { signal: AbortSignal.timeout(10000) });
  if (!response.ok) throw new Error('Chrome discovery returned HTTP ' + response.status);
  const version = await response.json();
  const ws = new URL(version.webSocketDebuggerUrl);
  if (!version.Browser?.startsWith('Chrome/') || ws.origin !== 'ws://' + address ||
      !/^\/devtools\/browser\/[A-Za-z0-9-]+$/.test(ws.pathname) ||
      (browserPath && ws.pathname !== browserPath))
    throw new Error('Unexpected Chrome debugging endpoint on ' + laptop + '.');
  console.log(url);
} catch (error) {
  console.error(error.message);
  stop(1);
}
