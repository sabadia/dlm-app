// Helpers of the web end-to-end tests: a daemon per test, a fixture website, and a way to drive Flutter's canvas through its
// accessibility tree (the page has no DOM of its own, only the semantics Flutter publishes once it is switched on).
import { test as base, expect } from '@playwright/test';
import { spawn } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
export { expect };

const freePort = () => new Promise((res, rej) => {
  const s = net.createServer().listen(0, '127.0.0.1', () => { const { port } = s.address(); s.close(() => res(port)); });
  s.on('error', rej);
});

/** Starts `dlm serve` on a free port with a fresh home. Returns {url, token, home, stop, cli}. */
async function startDaemon() {
  const dlm = process.env.DLM || 'dlm';
  const webDir = path.resolve(process.env.WEB_DIR || path.join(here, '..', '..', 'build', 'web'));
  if (!fs.existsSync(path.join(webDir, 'index.html'))) throw new Error(`no web build in ${webDir} (flutter build web -t lib/main_web.dart)`);
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'dlm-web-e2e-'));
  const port = await freePort();
  // Downloads must never reach the real Downloads folder: the daemon takes it from the home directory (macOS, Windows) or
  // XDG_DOWNLOAD_DIR (Linux), so all of them point inside this test's own directory.
  const user = path.join(home, 'user');
  fs.mkdirSync(path.join(user, 'Downloads'), { recursive: true });
  const env = {
    ...process.env, DLM_HOME: home, DLM_SERVER_WEB_DIR: webDir, DLM_LOG_LEVEL: 'warn',
    HOME: user, USERPROFILE: user, XDG_DOWNLOAD_DIR: path.join(user, 'Downloads'),
  };
  const child = spawn(dlm, ['serve', '--address', `127.0.0.1:${port}`], { env, stdio: ['ignore', 'pipe', 'pipe'] });
  let out = '';
  child.stdout.on('data', d => { out += d; }); child.stderr.on('data', d => { out += d; });
  const url = `http://127.0.0.1:${port}`;
  for (let i = 0; i < 100; i++) {
    try { if ((await fetch(url + '/v1/health')).ok) break; } catch { /* not up yet */ }
    if (child.exitCode !== null) throw new Error(`dlm exited: ${out}`);
    await new Promise(r => setTimeout(r, 150));
  }
  const token = fs.readFileSync(path.join(home, 'config', 'token'), 'utf8').trim();
  const api = (p, init = {}) => fetch(url + p, { ...init, headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json', ...(init.headers || {}) } });
  return {
    url, token, home, api,
    stop: async () => { child.kill(); await new Promise(r => child.once('exit', r)); fs.rmSync(home, { recursive: true, force: true }); },
  };
}

/** A website with /<name>.bin (random bytes, `size` long, Range supported). `delayMs` pauses between 256 KiB chunks, so a
 * download stays running long enough for a page that is already open to watch it. */
export function startFixture(size = 4 << 20, delayMs = 0) {
  const bytes = crypto.randomBytes(size);
  const sha = crypto.createHash('sha256').update(bytes).digest('hex');
  return new Promise(resolve => {
    const server = http.createServer((req, rsp) => {
      if (!/\.bin$/.test(req.url.split('?')[0])) { rsp.writeHead(404); rsp.end(); return; }
      const m = /bytes=(\d+)-(\d*)/.exec(req.headers.range || '');
      const start = m ? Number(m[1]) : 0, end = m && m[2] ? Number(m[2]) : size - 1;
      rsp.writeHead(m ? 206 : 200, { 'Content-Type': 'application/octet-stream', 'Accept-Ranges': 'bytes', 'Content-Length': end - start + 1, ...(m ? { 'Content-Range': `bytes ${start}-${end}/${size}` } : {}) });
      let pos = start;
      const send = () => {
        if (pos > end) { rsp.end(); return; }
        const n = Math.min(256 << 10, end - pos + 1);
        rsp.write(bytes.subarray(pos, pos + n));
        pos += n;
        delayMs ? setTimeout(send, delayMs) : setImmediate(send);
      };
      send();
    }).listen(0, '127.0.0.1', () => resolve({
      url: name => `http://127.0.0.1:${server.address().port}/${name}`, sha, size,
      stop: () => new Promise(r => server.close(r)),
    }));
  });
}

export const test = base.extend({
  daemon: async ({}, use) => { const d = await startDaemon(); try { await use(d); } finally { await d.stop(); } },
  site: async ({}, use) => { const s = await startFixture(); try { await use(s); } finally { await s.stop(); } },
});

// ---- driving the page ------------------------------------------------------------------------------------------------

/** Opens the app and switches Flutter's accessibility tree on. */
export async function openApp(page, url) {
  await page.goto(url, { waitUntil: 'load' });
  await page.waitForFunction(() => document.querySelector('flt-semantics-placeholder') || document.querySelector('flt-semantics'), null, { timeout: 30_000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await page.waitForFunction(() => document.querySelectorAll('flt-semantics').length > 0, null, { timeout: 15_000 });
}

const nodes = page => page.evaluate(() => [...document.querySelectorAll('flt-semantics')].map(n => {
  const r = n.getBoundingClientRect();
  return { role: n.getAttribute('role') || '', label: (n.getAttribute('aria-label') || n.textContent || '').trim(), x: r.x, y: r.y, w: r.width, h: r.height };
}).filter(n => n.label && n.w > 0 && n.h > 0));

export const labels = async page => (await nodes(page)).map(n => n.label);

/** Waits until some element's label contains `text`. */
export const see = (page, text, timeout = 20_000) =>
  expect.poll(async () => (await labels(page)).some(l => l.includes(text)), { timeout, message: `waiting to see "${text}"` }).toBe(true);

export const hasText = async (page, text) => (await labels(page)).some(l => l.includes(text));

/** Clicks the element labelled `text`: exact label first, then "starts with", then "contains"; the smallest of equals, so a
 * container that merely holds the text is never the one clicked. */
export async function click(page, text, role) {
  await see(page, text);
  const target = await page.evaluate(({ text, role }) => {
    const els = [...document.querySelectorAll('flt-semantics')].map(n => ({ label: (n.getAttribute('aria-label') || n.textContent || '').trim(), role: n.getAttribute('role') || '', r: n.getBoundingClientRect() }))
      .filter(e => e.label && e.r.width > 0 && e.r.height > 0 && (!role || e.role === role));
    for (const test of [e => e.label === text, e => e.label.startsWith(text), e => e.label.includes(text)]) {
      const m = els.filter(test).sort((a, b) => a.r.width * a.r.height - b.r.width * b.r.height)[0];
      if (m) return { x: m.r.x + m.r.width / 2, y: m.r.y + m.r.height / 2 };
    }
    return null;
  }, { text, role });
  if (!target) throw new Error(`nothing labelled "${text}"`);
  await page.mouse.click(target.x, target.y);
}

/** Types into the input under the form row labelled `label` (a label is not focusable, the field below it is). */
export async function fill(page, label, text) {
  await see(page, label);
  const t = await page.evaluate(label => {
    const m = [...document.querySelectorAll('flt-semantics')].map(n => ({ label: (n.getAttribute('aria-label') || n.textContent || '').trim(), r: n.getBoundingClientRect() }))
      .filter(e => e.label === label && e.r.width > 0).sort((a, b) => a.r.width * a.r.height - b.r.width * b.r.height)[0];
    return m ? { x: m.r.x + 120, y: m.r.y + m.r.height / 2 + 30 } : null;
  }, label);
  if (!t) throw new Error(`no field "${label}"`);
  await page.mouse.click(t.x, t.y);
  await page.waitForTimeout(250);
  await page.keyboard.press(process.platform === 'darwin' ? 'Meta+A' : 'Control+A');
  await page.keyboard.type(text, { delay: 12 });
}

/** The gear menu -> Manage -> the given page of the management window. */
export async function openManage(page, pageName) {
  await click(page, 'Tools, manage and settings');
  await click(page, 'Manage');
  await click(page, pageName, 'button');
}

/** A minimal valid single-file torrent (bencoded). */
export function torrentBytes(name = 'dropped-file.bin', length = 50_000) {
  const enc = v => Buffer.isBuffer(v) ? Buffer.concat([Buffer.from(`${v.length}:`), v])
    : typeof v === 'string' ? enc(Buffer.from(v)) : typeof v === 'number' ? Buffer.from(`i${v}e`)
    : Array.isArray(v) ? Buffer.concat([Buffer.from('l'), ...v.map(enc), Buffer.from('e')])
    : Buffer.concat([Buffer.from('d'), ...Object.keys(v).sort().flatMap(k => [enc(k), enc(v[k])]), Buffer.from('e')]);
  const plen = 16384;
  const pieces = Buffer.concat(Array.from({ length: Math.ceil(length / plen) }, () => crypto.randomBytes(20)));
  return enc({ announce: 'http://127.0.0.1:1/announce', info: { name, length, 'piece length': plen, pieces } });
}
