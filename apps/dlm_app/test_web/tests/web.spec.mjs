import fs from 'node:fs';
import crypto from 'node:crypto';
import { test, expect, openApp, see, hasText, click, fill, labels, openManage, torrentBytes, startFixture } from './support.mjs';

/** Errors the page itself reports (not the engine's own font-fetch chatter, which the first test makes sure never happens). */
const pageErrors = page => { const errors = []; page.on('pageerror', e => errors.push(String(e))); return errors; };

test('opens straight in on this machine, talking only to the daemon that served it', async ({ page, daemon }) => {
  const outside = [];
  page.on('request', r => { if (!r.url().startsWith(daemon.url)) outside.push(r.url()); });
  const errors = pageErrors(page);
  const html = await fetch(daemon.url + '/');
  // The page is served with a policy that keeps it to its own origin, and cannot be framed.
  expect(html.headers.get('content-security-policy')).toContain("default-src 'self'");
  expect(html.headers.get('x-frame-options')).toBe('DENY');

  await openApp(page, daemon.url + '/');
  await see(page, 'All Downloads');
  await see(page, 'Main');
  expect(outside, 'requests to anything but the daemon').toEqual([]);
  expect(errors).toEqual([]);
  // The manifest and icons are what makes it installable.
  const manifest = await (await fetch(daemon.url + '/manifest.json')).json();
  expect(manifest.display).toBe('standalone');
  expect(manifest.icons.map(i => i.purpose)).toEqual(expect.arrayContaining(['any', 'maskable']));
});

test('a download shows up live, completes and says so with a notification', async ({ page, daemon }) => {
  // Slow enough that the page, already open, sees it start and then finish.
  const site = await startFixture(4 << 20, 60);
  await page.addInitScript(() => {
    window.__notes = [];
    const Fake = function (title, opts) { window.__notes.push([title, opts?.body]); this.close = () => {}; };
    Fake.permission = 'granted';
    Fake.requestPermission = async () => 'granted';
    window.Notification = Fake;
  });
  await openApp(page, daemon.url + '/');
  await see(page, 'All Downloads');
  const r = await daemon.api('/v1/tasks', { method: 'POST', body: JSON.stringify({ url: site.url('live.bin') }) });
  expect(r.status).toBe(201);
  // The page learns of it through the event stream, with no reload.
  await see(page, 'live.bin');
  await expect.poll(async () => (await labels(page)).some(l => l.includes('live.bin') && l.includes('Completed')), { timeout: 40_000 }).toBe(true);
  await expect.poll(() => page.evaluate(() => window.__notes)).toEqual([['Download finished', 'live.bin']]);
  await site.stop();
});

test('a finished file is saved by the browser, byte for byte', async ({ page, daemon, site }) => {
  const r = await daemon.api('/v1/tasks', { method: 'POST', body: JSON.stringify({ url: site.url('movie.bin') }) });
  expect(r.status).toBe(201);
  await openApp(page, daemon.url + '/');
  await expect.poll(async () => (await labels(page)).some(l => l.includes('movie.bin') && l.includes('Completed')), { timeout: 40_000 }).toBe(true);
  await click(page, 'movie.bin', 'button');
  await see(page, 'Download to this computer');
  const [download] = await Promise.all([page.waitForEvent('download'), click(page, 'Download to this computer')]);
  expect(download.suggestedFilename()).toBe('movie.bin');
  const file = await download.path();
  const got = crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
  expect(fs.statSync(file).size).toBe(site.size);
  expect(got).toBe(site.sha);
});

test('a .torrent file dropped on the page opens the add dialog with it', async ({ page, daemon }) => {
  await openApp(page, daemon.url + '/');
  await see(page, 'All Downloads');
  const bytes = [...torrentBytes()];
  await page.evaluate(({ bytes }) => {
    const dt = new DataTransfer();
    dt.items.add(new File([new Uint8Array(bytes)], 'sample.torrent', { type: 'application/x-bittorrent' }));
    for (const type of ['dragenter', 'dragover', 'drop']) document.dispatchEvent(new DragEvent(type, { dataTransfer: dt, bubbles: true, cancelable: true }));
  }, { bytes });
  await see(page, 'sample.torrent');
  expect(await hasText(page, 'Remove sample.torrent')).toBe(true);
});

test('the web password: set in the page, asked of a fresh browser, and signed out', async ({ page, browser, daemon }) => {
  const password = 'a long web password 42';
  await openApp(page, daemon.url + '/');
  await openManage(page, 'Access');
  await see(page, 'Web access');
  await see(page, 'Not set');
  // With no password there is nothing to sign out of.
  expect(await hasText(page, 'Signed-in browsers')).toBe(false);

  await click(page, 'Set password');
  await fill(page, 'New password', password);
  await fill(page, 'Repeat the new password', 'something else 99');
  await click(page, 'Save');
  await see(page, 'The two passwords are different');
  await fill(page, 'Repeat the new password', password);
  await click(page, 'Save');
  await see(page, 'Set: other machines');

  // A browser that has no session is asked to sign in, and told when it is wrong.
  const fresh = await browser.newContext();
  const other = await fresh.newPage();
  await openApp(other, daemon.url + '/');
  await see(other, 'Sign in to 127.0.0.1');
  await fill(other, 'Username', 'admin');
  await fill(other, 'Password', 'not the password');
  await click(other, 'Sign in', 'button');
  await see(other, 'The username or password is wrong');
  await fill(other, 'Password', password);
  await click(other, 'Sign in', 'button');
  await see(other, 'All Downloads');

  // Signed in, it can see itself in the list and sign out.
  await openManage(other, 'Access');
  await see(other, 'This browser');
  await click(other, 'Sign out', 'button');
  await see(other, 'Sign in to 127.0.0.1');
  await fresh.close();
});

test('another machine gets no UI until a password is set, and a token always works', async ({ daemon }) => {
  // A request that says it came through a proxy is not "this machine".
  const remote = { 'X-Forwarded-For': '203.0.113.9' };
  const page = await fetch(daemon.url + '/', { headers: remote });
  expect(page.status).toBe(403);
  expect(await page.text()).toContain('dlm web password set');
  // The API with a token is untouched, with or without a password.
  expect((await daemon.api('/v1/auth/whoami', { headers: remote })).status).toBe(200);
  expect((await fetch(daemon.url + '/v1/auth/whoami', { headers: remote })).status).toBe(401);

  const set = await daemon.api('/v1/auth/password', { method: 'PUT', body: JSON.stringify({ username: 'admin', newPassword: 'a long web password 42' }) });
  expect(set.status).toBe(200);
  expect((await fetch(daemon.url + '/', { headers: remote })).status).toBe(200);
  expect((await daemon.api('/v1/auth/whoami', { headers: remote })).status).toBe(200);
});
