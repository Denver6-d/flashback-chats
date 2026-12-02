// The site can be added to the home screen, without a service worker.
import { test, expect } from '@playwright/test';
import { startServer } from '../server.mjs';
import { instrument, openApp } from '../support/app.mjs';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

test('installable: a complete web manifest, icons, no service worker', async ({ page }) => {
  await instrument(page);
  await openApp(page, site.origin);

  const manifestUrl = await page.evaluate(() =>
    new URL(document.querySelector('link[rel=manifest]').getAttribute('href'), document.baseURI).href);
  const manifest = await (await page.request.get(manifestUrl)).json();
  expect(manifest.name).toBe('Flashback Chats');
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

test('an Arabic browser gets the Arabic manifest and title', async ({ browser }) => {
  const context = await browser.newContext({ locale: 'ar-SA' });
  const page = await context.newPage();
  await page.goto(`${site.origin}/`);
  await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
  // The app itself starts in Arabic: Instagram first, then WhatsApp.
  await expect(page.getByRole('button', { name: /واتساب/ })).toBeVisible();
  expect(await page.evaluate(() => document.querySelector('link[rel=manifest]').getAttribute('href')))
    .toBe('manifest-ar.json');
  expect(await page.title()).toBe('فلاش باك');
  const manifest = await (await page.request.get(`${site.origin}/manifest-ar.json`)).json();
  expect(manifest.name).toBe('فلاش باك');
  expect(manifest.dir).toBe('rtl');
  await context.close();
});
