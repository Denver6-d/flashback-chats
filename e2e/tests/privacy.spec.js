// Privacy proof for the website (docs/plan.md, section 10), on the built site
// served with the same headers as Cloudflare Pages (app/web/_headers):
//
// 1. every request of the whole session goes to the site itself;
// 2. after the file is picked, there is no request at all: the chat is
//    analysed, shown, explored and shared without the network;
// 3. the same flow works with the network switched off after the page
//    loaded;
// 4. strict security headers on every response, no CSP violation, nothing
//    stored in the browser.
//
// The chat is synthetic and emoji-heavy: the emoji fonts are self-hosted and
// must be in place before the pick (no font request after it).
import { test, expect } from '@playwright/test';
import { startServer } from '../server.mjs';
import { groupChat, syntheticChat, writeChat } from '../support/chats.mjs';
import {
  button, fillSetupAndGo, instrument, openApp, pickChat, tap, waitForCard,
} from '../support/app.mjs';

const CANARY = 'canary-7f3a9c';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

function emojiChat() {
  // A unique word in every message: no request may ever carry it.
  return syntheticChat({ messages: 4000, emoji: true })
    .replace(/: (.*)$/gm, `: $1 ${CANARY}`);
}

/** Opens the card's bottom sheets one after another. */
async function openSomeSheets(page) {
  let opened = 0;
  for (const name of [/رسالة/, /ضحكات/, /أطول سلسلة/, /الأسرع ردًا/]) {
    const tile = button(page, name);
    if (!(await tile.isVisible())) continue;
    await tile.click();
    await expect(button(page, 'إغلاق')).toBeVisible();
    await tap(page, 'إغلاق');
    await expect(button(page, 'إغلاق')).toBeHidden();
    opened++;
  }
  expect(opened).toBe(4);
}

test('the whole session talks only to the site, and to nobody after the pick', async ({ page }) => {
  await page.addInitScript(() => {
    // Sharing as on iPhone Safari, recorded instead of opening a sheet.
    window.__shared = 0;
    navigator.canShare = (data) => Array.isArray(data?.files);
    navigator.share = async () => { window.__shared++; };
  });
  const sockets = [];
  page.on('websocket', (ws) => sockets.push(ws.url()));
  const rec = await instrument(page);

  await openApp(page, site.origin);
  const pickedAt = await pickChat(page, writeChat(emojiChat()));
  await fillSetupAndGo(page, { period: 'كل المحادثة', word: 'ههههه 😂' });
  const share = await waitForCard(page);
  await openSomeSheets(page);
  await share.click();
  await expect.poll(() => page.evaluate(() => window.__shared)).toBe(1);
  await page.waitForTimeout(1500);

  const all = rec.requests.map((r) => r.url);
  const elsewhere = all.filter((url) => new URL(url).origin !== site.origin);
  expect(elsewhere, 'requests to another origin').toEqual([]);
  expect(sockets).toEqual([]);

  const afterPick = rec.requests.filter((r) => r.at >= pickedAt).map((r) => r.url);
  expect(afterPick, 'requests after the file was picked').toEqual([]);

  expect(all.filter((url) => url.includes(CANARY))).toEqual([]);
  expect(rec.failures, 'failed requests').toEqual([]);

  // The emoji were drawn with the site's own fonts, loaded before the pick.
  const emojiFonts = rec.requests
    .filter((r) => r.url.startsWith(`${site.origin}/fonts/fallback/notocoloremoji/`));
  expect(emojiFonts.length).toBe(10);
  expect(emojiFonts.every((r) => r.at < pickedAt)).toBe(true);

  expect(await page.evaluate(() => window.__csp), 'CSP violations').toEqual([]);
  expect(rec.consoleErrors).toEqual([]);

  // Nothing is stored on the device.
  const stored = await page.evaluate(async () => ({
    local: localStorage.length,
    session: sessionStorage.length,
    cookies: document.cookie,
    databases: (await indexedDB.databases()).length,
    caches: (await caches.keys()).length,
    serviceWorkers: (await navigator.serviceWorker.getRegistrations()).length,
  }));
  expect(stored).toEqual({
    local: 0, session: 0, cookies: '', databases: 0, caches: 0, serviceWorkers: 0,
  });
});

test('one worker for the whole visit: chat after chat, then a sample, and no request after the first pick but the sample file', async ({ browser }) => {
  test.setTimeout(300_000);
  // The desktop layout has "another chat" on the result.
  const context = await browser.newContext({
    viewport: { width: 1366, height: 768 }, deviceScaleFactor: 1, serviceWorkers: 'block',
  });
  const page = await context.newPage();
  const rec = await instrument(page);
  const save = () => button(page, 'احفظ الصورة');
  const choose = async (path) => {
    const chooser = page.waitForEvent('filechooser');
    await tap(page, 'اختر الملف');
    await (await chooser).setFiles(path);
  };

  await openApp(page, site.origin);
  // 1. A first chat, all the way to the card.
  const pickedAt = await pickChat(page, writeChat(syntheticChat({ messages: 2000 })));
  await fillSetupAndGo(page, { period: 'كل المحادثة' });
  await expect(save()).toBeVisible({ timeout: 120_000 });
  await expect(button(page, /2,000/)).toBeVisible();

  // 2. Another file, which the worker refuses (a group): back to the guide.
  await tap(page, 'محادثة أخرى');
  await pickChat(page, writeChat(groupChat()));
  await expect(page.getByText('هذه محادثة جماعية')).toBeVisible({ timeout: 60_000 });
  await tap(page, 'اختر محادثة أخرى');

  // 3. A third chat from the guide, to the card: its own numbers only.
  await choose(writeChat(syntheticChat({ messages: 2500 })));
  await fillSetupAndGo(page, { period: 'كل المحادثة' });
  await expect(save()).toBeVisible({ timeout: 120_000 });
  await expect(button(page, /2,500/)).toBeVisible();

  // 4. A sample.
  await tap(page, 'محادثة أخرى');
  await tap(page, 'مثال إنستغرام');
  await expect(save()).toBeVisible({ timeout: 120_000 });
  await expect(save()).not.toHaveAttribute('aria-disabled', 'true', { timeout: 30_000 });
  await expect(button(page, /3,693/)).toBeVisible();
  await page.waitForTimeout(1500);

  const paths = (list) => list.map((r) => new URL(r.url).pathname);
  // After the first pick: the sample's own file, documented, and nothing else.
  expect(paths(rec.requests.filter((r) => r.at >= pickedAt)), 'requests after the first pick')
    .toEqual(['/assets/assets/demo/instagram_demo.zip']);
  // The worker's script was loaded once in the whole visit, before the pick.
  const worker = rec.requests.filter((r) => new URL(r.url).pathname === '/flashback_worker.js');
  expect(worker.length).toBe(1);
  expect(worker[0].at).toBeLessThan(pickedAt);

  expect(rec.requests.filter((r) => new URL(r.url).origin !== site.origin)).toEqual([]);
  expect(rec.failures, 'failed requests').toEqual([]);
  expect(rec.consoleErrors).toEqual([]);
  expect(await page.evaluate(() => window.__csp), 'CSP violations').toEqual([]);
  await context.close();
});

test('with the network switched off after the page loaded, the flow still works', async ({ page, context }) => {
  const rec = await instrument(page);
  await openApp(page, site.origin);
  await tap(page, /واتساب/);
  // The engine loads every font before it draws the first screen.
  await expect(button(page, 'اختر الملف')).not.toHaveAttribute('aria-disabled', 'true');
  await tap(page, 'رجوع');
  await context.setOffline(true);

  await pickChat(page, writeChat(emojiChat()));
  await fillSetupAndGo(page, { period: 'كل المحادثة' });
  await waitForCard(page);
  await expect(button(page, /4,000/)).toBeVisible();
  expect(rec.failures).toEqual([]);
  expect(await page.evaluate(() => window.__csp)).toEqual([]);
});

test('every response carries the strict security headers', async ({ page }) => {
  const responses = [];
  page.on('response', (r) => responses.push(r));
  await instrument(page);
  await openApp(page, site.origin);
  await tap(page, /واتساب/);
  await expect(button(page, 'اختر الملف')).not.toHaveAttribute('aria-disabled', 'true');

  expect(responses.length).toBeGreaterThan(10);
  for (const response of responses) {
    const headers = await response.allHeaders();
    const csp = headers['content-security-policy'] ?? '';
    expect(csp, response.url()).toContain("default-src 'self'");
    expect(csp).toContain("connect-src 'self'");
    expect(csp).toContain("frame-ancestors 'none'");
    expect(csp).not.toMatch(/https?:/);
    expect(headers['referrer-policy']).toBe('no-referrer');
    expect(headers['permissions-policy']).toContain('camera=()');
    expect(headers['permissions-policy']).toContain('microphone=()');
    expect(headers['permissions-policy']).toContain('geolocation=()');
    expect(headers['x-content-type-options']).toBe('nosniff');
    expect(headers['cross-origin-opener-policy']).toBe('same-origin');
    expect(headers['cross-origin-resource-policy']).toBe('same-origin');
    for (const name of ['report-to', 'nel', 'reporting-endpoints']) {
      expect(headers, response.url()).not.toHaveProperty(name);
    }
  }
});
