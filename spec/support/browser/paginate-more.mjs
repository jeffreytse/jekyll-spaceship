// Drives headless Chrome through the DevTools protocol over a built site
// with the `more` styles of {% pagination %}, and prints what it saw as
// JSON (spec/e2e/paginate_more_browser_spec.rb checks it).
//
//   node paginate-more.mjs <site dir> <chrome> [screenshot dir]
//
// No dependencies: Node 22+ (for WebSocket) and a recent Chrome.
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { extname, join, normalize } from 'node:path';

const [site, chromePath, shots] = process.argv.slice(2);

const TYPES = { '.html': 'text/html; charset=utf-8', '.json': 'application/json', '.css': 'text/css' };

// The site, as a static server would serve it. Under /broken/, pages
// fetched by a script fail, as if the server were down.
const server = createServer((request, response) => {
  const path = decodeURIComponent(new URL(request.url, 'http://x').pathname);
  if (path.startsWith('/broken/page/') && request.headers['sec-fetch-mode'] !== 'navigate') {
    response.writeHead(500).end('down');
    return;
  }
  let file = join(site, normalize(path));
  try {
    if (statSync(file).isDirectory()) file = join(file, 'index.html');
    const body = readFileSync(file);
    response.writeHead(200, { 'Content-Type': TYPES[extname(file)] || 'application/octet-stream' }).end(body);
  } catch {
    response.writeHead(404).end('not found');
  }
});
await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
const origin = `http://127.0.0.1:${server.address().port}`;

const profile = mkdtempSync(join(tmpdir(), 'spaceship-chrome-'));
const chrome = spawn(chromePath, [
  '--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run',
  '--no-default-browser-check', '--disable-gpu', '--hide-scrollbars',
  // CI runners (Ubuntu 24.04) allow no sandbox to a Chrome outside /opt
  ...(process.env.CI ? ['--no-sandbox'] : []), 'about:blank'
], { stdio: ['ignore', 'ignore', 'pipe'] });
const endpoint = await new Promise((resolve, reject) => {
  let text = '';
  chrome.stderr.on('data', (chunk) => {
    text += chunk;
    const found = text.match(/DevTools listening on (ws:\/\/\S+)/);
    if (found) resolve(found[1]);
  });
  chrome.on('exit', () => reject(new Error(`Chrome exited: ${text}`)));
});

// A minimal DevTools protocol client, with flat sessions
const socket = new WebSocket(endpoint);
await new Promise((resolve, reject) => { socket.onopen = resolve; socket.onerror = reject; });
let lastId = 0;
const pending = new Map();
const listeners = new Set();
socket.onmessage = ({ data }) => {
  const message = JSON.parse(data);
  if (message.id) {
    const { resolve, reject } = pending.get(message.id);
    pending.delete(message.id);
    if (message.error) reject(new Error(message.error.message));
    else resolve(message.result);
  } else {
    listeners.forEach((listener) => listener(message));
  }
};
const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
  const id = ++lastId;
  pending.set(id, { resolve, reject });
  socket.send(JSON.stringify({ id, method, params, sessionId }));
});
const event = (method, sessionId) => new Promise((resolve) => {
  const listener = (message) => {
    if (message.method === method && message.sessionId === sessionId) {
      listeners.delete(listener);
      resolve(message.params);
    }
  };
  listeners.add(listener);
});
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

const newPage = async ({ width = 800, height = 600, scheme = 'light', script = true } = {}) => {
  const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
  const call = (method, params) => send(method, params, sessionId);
  await call('Page.enable');
  await call('Runtime.enable');
  await call('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
  await call('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: scheme }] });
  if (!script) await call('Emulation.setScriptExecutionDisabled', { value: true });
  const evaluate = async (expression) => {
    const { result, exceptionDetails } = await call('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
    if (exceptionDetails) throw new Error(exceptionDetails.exception?.description || exceptionDetails.text);
    return result.value;
  };
  return {
    evaluate,
    goto: async (path) => {
      const loaded = event('Page.loadEventFired', sessionId);
      await call('Page.navigate', { url: origin + path });
      await loaded;
    },
    until: async (expression, timeout = 5000) => {
      for (const start = Date.now(); Date.now() - start < timeout; await sleep(50)) {
        if (await evaluate(expression).catch(() => false)) return true;
      }
      throw new Error(`timed out waiting for ${expression}`);
    },
    // a key press, as a keyboard user would
    press: async (key, code, keyCode) => {
      const base = { key, code, windowsVirtualKeyCode: keyCode, nativeVirtualKeyCode: keyCode };
      await call('Input.dispatchKeyEvent', { type: 'keyDown', ...base, text: key === 'Enter' ? '\r' : '' });
      await call('Input.dispatchKeyEvent', { type: 'keyUp', ...base });
    },
    screenshot: async (name) => {
      if (!shots) return;
      const { data } = await call('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true });
      writeFileSync(join(shots, `${name}.png`), Buffer.from(data, 'base64'));
    },
    close: () => send('Target.closeTarget', { targetId })
  };
};

const STATE = `(() => {
  const list = document.querySelector('[data-paginate-items]');
  const nav = document.querySelector('nav[data-paginate-style]');
  const button = document.querySelector('.pagination-more-button');
  const status = document.querySelector('.pagination-status');
  const active = document.activeElement;
  const style = (node) => getComputedStyle(node);
  const box = (node) => node.getBoundingClientRect();
  return {
    items: Array.from(list.children, (item) => item.textContent.trim()),
    busy: list.getAttribute('aria-busy'),
    button: button && { tag: button.tagName, type: button.type, text: button.textContent,
      height: box(button).height, width: box(button).width,
      color: style(button).color, background: style(button).backgroundColor },
    status: status && { role: status.getAttribute('role'), text: status.textContent, color: style(status).color },
    links: nav && { hidden: nav.querySelector(':scope > ul').hidden,
      next: (nav.querySelector('a[rel~="next"]') || {}).href || null },
    backgrounds: [nav && style(nav).backgroundColor, style(document.body).backgroundColor,
      style(document.documentElement).backgroundColor],
    path: location.pathname,
    history: history.length,
    focus: { tag: active.tagName, text: active.textContent.trim().slice(0, 20), tabindex: active.getAttribute('tabindex') }
  };
})()`;

const results = {};
try {
  // "Load more", from the keyboard
  let page = await newPage();
  await page.goto('/');
  results.before = await page.evaluate(STATE);
  await page.screenshot('more-light-before');
  await page.evaluate("document.querySelector('.pagination-more-button').focus()");
  await page.press('Enter', 'Enter', 13);
  await page.until("document.querySelectorAll('[data-paginate-items] > *').length === 4 && !document.querySelector('[aria-busy]')");
  results.after = await page.evaluate(STATE);
  await page.screenshot('more-light-after');
  await page.evaluate("document.querySelector('.pagination-more-button').focus()");
  await page.press('Enter', 'Enter', 13);
  await page.until("document.querySelectorAll('[data-paginate-items] > *').length === 5 && !document.querySelector('[aria-busy]')");
  results.last = await page.evaluate(STATE);
  await page.close();

  // the dark style, as the system prefers
  page = await newPage({ scheme: 'dark' });
  await page.goto('/');
  results.dark = await page.evaluate(STATE);
  await page.screenshot('more-dark-before');
  await page.evaluate("document.querySelector('.pagination-more-button').click()");
  await page.until("document.querySelectorAll('[data-paginate-items] > *').length === 4");
  results.darkAfter = await page.evaluate(STATE);
  await page.screenshot('more-dark-after');
  await page.close();

  // infinite, loading once (loads: 1) as the button is in view
  page = await newPage();
  await page.goto('/infinite/');
  await page.until("document.querySelectorAll('[data-paginate-items] > *').length === 4 && !document.querySelector('[aria-busy]')");
  await sleep(500);
  results.infinite = await page.evaluate(STATE);
  await page.close();

  // a page that fails to load: the link is followed
  page = await newPage();
  await page.goto('/broken/');
  await page.evaluate("document.querySelector('.pagination-more-button').click()");
  await page.until("location.pathname === '/broken/page/2/' && document.readyState === 'complete'");
  results.broken = await page.evaluate(STATE);
  await page.close();

  // a next link to another site is never fetched
  page = await newPage();
  await page.goto('/cross/');
  results.cross = await page.evaluate(STATE);
  await page.close();

  // without JavaScript
  page = await newPage({ script: false });
  await page.goto('/');
  results.noscript = await page.evaluate(STATE).catch(() => null);
  await page.close();
} catch (error) {
  results.error = String(error.stack || error);
} finally {
  socket.close();
  chrome.kill();
  server.close();
  await sleep(200);
  rmSync(profile, { recursive: true, force: true });
}

process.stdout.write(JSON.stringify(results));
