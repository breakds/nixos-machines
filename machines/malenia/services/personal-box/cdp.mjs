// One browser connection per command. A tab is always addressed by its target ID.
import { writeFileSync } from 'node:fs';

const usage = `cdp URL open
cdp URL TAB nav URL | eval JS | click CSS | type TEXT | shot FILE | front | close
URL is Chrome's HTTP debugging endpoint or browser WebSocket URL.
open prints the new tab ID. type inserts text into the focused field.`;

const [endpoint, tab, action, ...args] = process.argv.slice(2);
const opening = tab === 'open' && action === undefined;
const arity = { nav: 1, eval: 1, click: 1, type: 1, shot: 1, front: 0, close: 0 };
if (!endpoint || endpoint === '--help') {
  console.log(usage);
  process.exit(endpoint ? 0 : 1);
}
if (!opening && (!tab || !Object.hasOwn(arity, action) || args.length !== arity[action])) {
  console.error(usage);
  process.exit(1);
}

let ws;
const timeout = setTimeout(() => {
  console.error('cdp: timed out waiting for Chrome');
  process.exit(1);
}, 30000);

try {
  let url = new URL(endpoint);
  if (['http:', 'https:'].includes(url.protocol)) {
    const version = await fetch(new URL('/json/version', url));
    if (!version.ok) throw new Error(`Chrome discovery returned HTTP ${version.status}`);
    url = new URL((await version.json()).webSocketDebuggerUrl);
  }
  ws = new WebSocket(url);
  await new Promise((resolve, reject) => {
    ws.onopen = resolve;
    ws.onerror = () => reject(new Error('Cannot connect to the browser WebSocket'));
  });
  let id = 0;
  let sessionId;
  function send(method, params = {}) {
    return new Promise((resolve, reject) => {
      ws.onclose = () => reject(new Error(`Chrome disconnected during ${method}`));
      ws.onmessage = ({ data }) => {
        const reply = JSON.parse(data);
        if (reply.id !== id) return;
        if (reply.error) reject(new Error(`${method}: ${reply.error.message}`));
        else resolve(reply.result);
      };
      ws.send(JSON.stringify({ id: ++id, method, params, sessionId }));
    });
  }

  async function evaluate(expression) {
    const { result, exceptionDetails } = await send('Runtime.evaluate', {
      expression, returnByValue: true, awaitPromise: true,
    });
    if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
    return result.value;
  }

  if (opening) {
    console.log((await send('Target.createTarget', { url: 'about:blank' })).targetId);
  } else if (action === 'front') {
    await send('Target.activateTarget', { targetId: tab });
  } else if (action === 'close') {
    await send('Target.closeTarget', { targetId: tab });
  } else {
    ({ sessionId } = await send('Target.attachToTarget', { targetId: tab, flatten: true }));
    const [arg] = args;
    switch (action) {
      case 'nav': {
        const { errorText } = await send('Page.navigate', { url: arg });
        if (errorText) throw new Error(errorText);
        break;
      }
      case 'eval': {
        const value = await evaluate(arg);
        console.log(typeof value === 'string' ? value : JSON.stringify(value));
        break;
      }
      case 'click': {
        const point = await evaluate(`(() => {
          const el = document.querySelector(${JSON.stringify(arg)});
          if (!el) throw new Error('No matching element');
          el.scrollIntoView({block: 'center', inline: 'center', behavior: 'instant'});
          const r = el.getBoundingClientRect();
          const x = (Math.max(0, r.left) + Math.min(innerWidth, r.right)) / 2;
          const y = (Math.max(0, r.top) + Math.min(innerHeight, r.bottom)) / 2;
          if (!el.contains(document.elementFromPoint(x, y))) throw new Error('Element is covered or hidden');
          return {x, y};
        })()`);
        for (const type of ['mousePressed', 'mouseReleased']) {
          await send('Input.dispatchMouseEvent', { type, ...point, button: 'left', clickCount: 1 });
        }
        break;
      }
      case 'type':
        await send('Input.insertText', { text: arg });
        break;
      case 'shot': {
        const { data } = await send('Page.captureScreenshot', { format: 'png' });
        writeFileSync(arg, Buffer.from(data, 'base64'), { mode: 0o600 });
        break;
      }
    }
  }
} catch (e) {
  console.error(`cdp: ${e.message ?? 'connection failed'}`);
  process.exitCode = 1;
} finally {
  clearTimeout(timeout);
  ws?.close();
}
