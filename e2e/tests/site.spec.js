// The site can be added to the home screen, without a service worker. It is
// Arabic for everyone until the visitor switches.
import { test, expect } from '@playwright/test';
import { startServer } from '../server.mjs';
import { syntheticChat, writeChat } from '../support/chats.mjs';
import { button, instrument, openApp, tap } from '../support/app.mjs';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

test('installable: a complete web manifest, icons, no service worker', async ({ page }) => {
  await instrument(page);
  await openApp(page, site.origin);

  const manifestUrl = await page.evaluate(() =>
    new URL(document.querySelector('link[rel=manifest]').getAttribute('href'), document.baseURI).href);
  const manifest = await (await page.request.get(manifestUrl)).json();
  expect(manifest.name).toBe('فلاش باك');
  expect(manifest.display).toBe('standalone');
  expect(manifest.start_url).toBe('./');
  expect(manifest.scope).toBe('./');
  expect(manifest.background_color).toBe('#0D0B1A');
  expect(manifest.theme_color).toBe('#0D0B1A');
  const sizes = manifest.icons.map((i) => `${i.sizes}${i.purpose ? ` ${i.purpose}` : ''}`);
  expect(sizes).toEqual(expect.arrayContaining(['192x192', '512x512', '192x192 maskable', '512x512 maskable']));
  for (const icon of manifest.icons) {
    const response = await page.request.get(new URL(icon.src, manifestUrl).href);
    expect(response.status(), icon.src).toBe(200);
    expect(response.headers()['content-type']).toBe('image/png');
  }
  expect(await page.evaluate(() =>
    document.querySelector('link[rel=apple-touch-icon]')?.getAttribute('href'))).toBe('icons/Icon-192.png');

  // Chrome's own check. Playwright pages are incognito-like, which is the
  // only objection expected.
  const cdp = await page.context().newCDPSession(page);
  const { installabilityErrors } = await cdp.send('Page.getInstallabilityErrors');
  expect(installabilityErrors.map((e) => e.errorId).filter((id) => id !== 'in-incognito')).toEqual([]);

  // No service worker: nothing is cached on the device by one.
  expect(await page.evaluate(async () =>
    (await navigator.serviceWorker.getRegistrations()).length)).toBe(0);
});

/** What the page says about its language, outside the app's canvas. */
const shell = (page) => page.evaluate(() => ({
  title: document.title,
  manifest: document.querySelector('link[rel=manifest]').getAttribute('href'),
  appTitle: document.querySelector('meta[name=apple-mobile-web-app-title]').getAttribute('content'),
  lang: document.documentElement.lang,
  // A direction on the page would misplace the accessibility buttons.
  dir: document.documentElement.dir,
}));
const arabicShell = {
  title: 'فلاش باك', manifest: 'manifest-ar.json', appTitle: 'فلاش باك', lang: 'ar', dir: '',
};
const englishShell = {
  title: 'Flashback Chats', manifest: 'manifest.json', appTitle: 'Flashback Chats', lang: 'en', dir: '',
};

async function semantics(page) {
  await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
}

for (const locale of ['ar-SA', 'en-US', 'en-GB', 'fr-FR', 'ku-IQ']) {
  test(`a browser in ${locale} gets the site in Arabic`, async ({ browser }) => {
    const context = await browser.newContext({ locale });
    const page = await context.newPage();
    await page.goto(`${site.origin}/`);
    await semantics(page);
    // The app itself starts in Arabic: Instagram first, then WhatsApp.
    // (The first button with the word: its sample chip has it too.)
    await expect(button(page, /واتساب/)).toBeVisible();
    expect(await shell(page)).toEqual(arabicShell);
    const manifest = await (await page.request.get(`${site.origin}/manifest-ar.json`)).json();
    expect(manifest.name).toBe('فلاش باك');
    expect(manifest.dir).toBe('rtl');
    // Nothing is stored before the visitor chooses.
    expect(await page.evaluate(() => localStorage.length)).toBe(0);
    await context.close();
  });
}

test('both home cards say which files they take', async ({ page }) => {
  await instrument(page);
  await openApp(page, site.origin);
  const plain = (s) => s.replace(/[\u200e\u200f]/g, '');
  expect(plain(await button(page, /واتساب/).innerText()))
    .toContain('ملف .zip أو .txt من «تصدير الدردشة»');
  expect(plain(await button(page, /إنستغرام/).innerText()))
    .toContain('ملف .zip من «تصدير معلوماتك»');
});

test('a visitor who switches to English stays in English, and can switch back', async ({ page }) => {
  const rec = await instrument(page);
  await openApp(page, site.origin);
  await tap(page, 'English');
  await expect(button(page, /The \.zip or \.txt from “Export chat”/)).toBeVisible();
  expect(await page.evaluate(() => ({ ...localStorage }))).toEqual({ 'flashback.language': 'en' });

  // The next visit.
  await page.reload();
  await semantics(page);
  await expect(button(page, /WhatsApp/)).toBeVisible();
  expect(await shell(page)).toEqual(englishShell);

  // The whole flow in English.
  await tap(page, /WhatsApp/);
  const chooser = page.waitForEvent('filechooser');
  await tap(page, 'Pick the file');
  await (await chooser).setFiles(writeChat(syntheticChat({ messages: 2000 })));
  await expect(page.getByText('Before we start')).toBeVisible({ timeout: 60_000 });
  await tap(page, 'He', 0);
  await tap(page, 'She', 1);
  await tap(page, 'Whole chat');
  await tap(page, 'Make my Flashback');
  await expect(button(page, 'Share to story')).toBeVisible({ timeout: 60_000 });
  await expect(button(page, /2,000 messages/)).toBeVisible();
  await expect(button(page, /Laughs/)).toBeVisible();

  // And back: the choice is replaced, and is still all that is stored.
  await page.reload();
  await semantics(page);
  await tap(page, 'العربية');
  await expect(button(page, /واتساب/)).toBeVisible();
  expect(await page.evaluate(() => ({ ...localStorage }))).toEqual({ 'flashback.language': 'ar' });
  await page.reload();
  await semantics(page);
  await expect(button(page, /واتساب/)).toBeVisible();
  expect(await shell(page)).toEqual(arabicShell);
  expect(rec.consoleErrors).toEqual([]);
  expect(await page.evaluate(() => window.__csp)).toEqual([]);
});

test('a browser that stores nothing still works, in Arabic', async ({ page }) => {
  await page.addInitScript(() => {
    Object.defineProperty(window, 'localStorage', {
      get() { throw new DOMException('blocked', 'SecurityError'); },
    });
  });
  const rec = await instrument(page);
  await openApp(page, site.origin);
  await tap(page, 'English');
  await expect(button(page, /WhatsApp/)).toBeVisible();
  expect(rec.consoleErrors).toEqual([]);
});
