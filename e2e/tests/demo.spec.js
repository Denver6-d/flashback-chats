// "Try a sample" on the built website: both chips and both `?demo=` links
// reach a result card with the badge, the sample is the site's own file
// (one same-origin request), and nothing ever talks to another host.
//
// The samples are invented (tool/gen_demo.dart). They go through the same
// Web Worker as a picked file; the numbers below are what it finds.
import { test, expect } from '@playwright/test';
import { startServer } from '../server.mjs';
import { button, instrument, tap, waitForCard } from '../support/app.mjs';

const BADGE = 'محادثة تجريبية';
const SAMPLES = {
  instagram: {
    chip: 'مثال إنستغرام',
    asset: '/assets/assets/demo/instagram_demo.zip',
    // Messages, reels, the streak, the word.
    tiles: [/3,693/, /212/, /26/, /235/],
    source: 'إنستغرام',
  },
  whatsapp: {
    chip: 'مثال واتساب',
    asset: '/assets/assets/demo/whatsapp_demo.zip',
    // Messages, media, the streak, the word.
    tiles: [/4,444/, /253/, /30/, /273/],
    source: 'واتساب',
  },
};
const BADGE_COLOR = [0xb9, 0xa6, 0xff];

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

/** Opens [path] and switches Flutter's semantics on. */
async function open(page, path = '/') {
  await page.goto(site.origin + path);
  await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
}

async function desktopPage(browser, options = {}) {
  const context = await browser.newContext({
    viewport: { width: 1366, height: 768 }, deviceScaleFactor: 1, serviceWorkers: 'block',
    ...options,
  });
  const page = await context.newPage();
  return { context, page, rec: await instrument(page) };
}

/** The card is there, on a phone or on a desktop page, and its image is ready. */
async function waitForSampleCard(page, { desktop = false } = {}) {
  if (!desktop) return waitForCard(page);
  const save = button(page, 'احفظ الصورة');
  await expect(save).toBeVisible({ timeout: 120_000 });
  await expect(save).not.toHaveAttribute('aria-disabled', 'true', { timeout: 30_000 });
  return save;
}

async function expectSampleCard(page, sample) {
  await expect(page.getByText(BADGE).first()).toBeVisible();
  await expect(page.getByText(/المستخدم 1/).first()).toBeVisible();
  await expect(page.getByText(/المستخدم 2/).first()).toBeVisible();
  for (const tile of sample.tiles) await expect(button(page, tile)).toBeVisible();
}

/** Every request went to the site itself, and nothing went wrong. */
async function expectOnlyTheSite(page, rec) {
  expect(rec.requests.length).toBeGreaterThan(0);
  for (const r of rec.requests) {
    expect(new URL(r.url).origin, r.url).toBe(site.origin);
  }
  expect(rec.failures, 'failed requests').toEqual([]);
  expect(rec.consoleErrors, 'console errors').toEqual([]);
  expect(await page.evaluate(() => window.__csp), 'CSP violations').toEqual([]);
}

const paths = (requests) => requests.map((r) => new URL(r.url).pathname);

for (const [name, sample] of Object.entries(SAMPLES)) {
  test(`the ${name} chip: analysing, then the card with the badge; one request, to the site`, async ({ page }) => {
    const sockets = [];
    page.on('websocket', (ws) => sockets.push(ws.url()));
    const rec = await instrument(page);
    await open(page);
    // Under the two sources, Instagram's sample first.
    await expect(button(page, 'مثال واتساب')).toBeVisible();
    const chips = await page.getByRole('button', { name: /^مثال / }).evaluateAll(
      (els) => els.map((e) => e.getAttribute('aria-label') ?? e.textContent.trim()),
    );
    expect(chips).toEqual(['مثال إنستغرام', 'مثال واتساب']);
    await expect(page.getByText('ما عندك ملف؟ جرّب مثالًا')).toBeVisible();

    // Let the start-up requests end, then count from the tap.
    await page.waitForLoadState('networkidle');
    const before = rec.requests.length;
    const tappedAt = Date.now();
    await tap(page, sample.chip);

    // Straight to the analysing screen: no guide, no list, no setup.
    await expect(page.getByText('نحلل محادثتكم…')).toBeVisible();
    await expect(button(page, 'اختر الملف')).toBeHidden();
    await expect(page.getByText('قبل أن نبدأ')).toBeHidden();

    await waitForCard(page);
    // The analysing screen keeps its minimum time for a sample too.
    expect(Date.now() - tappedAt).toBeGreaterThan(3_000);
    await expectSampleCard(page, sample);

    // The sample is one file of the site; nothing else is requested, and a
    // tile's details need nothing either.
    await button(page, sample.tiles[0]).click();
    await expect(button(page, 'إغلاق')).toBeVisible();
    await tap(page, 'إغلاق');
    await page.waitForTimeout(500);
    expect(paths(rec.requests.slice(before))).toEqual([sample.asset]);
    expect(sockets).toEqual([]);
    await expectOnlyTheSite(page, rec);
    // The address was never touched.
    expect(new URL(page.url()).search).toBe('');
  });

  test(`?demo=${name} opens that sample at once; "another chat" gives a clean home`, async ({ browser }) => {
    const { context, page, rec } = await desktopPage(browser);
    await open(page, `/?demo=${name}`);
    await waitForSampleCard(page, { desktop: true });
    await expectSampleCard(page, sample);
    expect(paths(rec.requests).filter((p) => p.endsWith('.zip'))).toEqual([sample.asset]);
    // The address names the sample while it is shown.
    expect(new URL(page.url()).search).toBe(`?demo=${name}`);

    await page.evaluate(() => { window.__sameVisit = true; });
    const before = rec.requests.length;
    await tap(page, 'محادثة أخرى');
    await expect(button(page, sample.chip)).toBeVisible();
    await expect(page.getByText('من أين جاءت المحادثة؟')).toBeVisible();
    await expect(page.getByText(BADGE)).toBeHidden();
    // The query is gone, and the page was not loaded again. (When an address
    // changes, the browser itself may read the site's icon once more.)
    expect(page.url()).toBe(site.origin + '/');
    expect(await page.evaluate(() => window.__sameVisit)).toBe(true);
    expect(paths(rec.requests.slice(before)).filter((p) => !p.startsWith('/favicon'))).toEqual([]);

    // A reload is the plain home: no sample starts.
    await page.reload();
    await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
    await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
    await expect(button(page, sample.chip)).toBeVisible();
    await page.waitForTimeout(2_000);
    await expect(page.getByText('نحلل محادثتكم…')).toBeHidden();
    expect(paths(rec.requests.slice(before)).filter((p) => p.endsWith('.zip'))).toEqual([]);
    expect(new URL(page.url()).search).toBe('');

    await expectOnlyTheSite(page, rec);
    await context.close();
  });
}

test('?demo= on a phone: the card with the badge and "share to story"', async ({ page }) => {
  const rec = await instrument(page);
  await open(page, '/?demo=whatsapp');
  await waitForCard(page);
  await expectSampleCard(page, SAMPLES.whatsapp);
  await expectOnlyTheSite(page, rec);
});

for (const query of ['?demo=tiktok', '?demo=', '?demo=INSTAGRAM', '?demo=instagram%20', '?sample=instagram']) {
  test(`an unknown link (${query}) is the plain home`, async ({ page }) => {
    const rec = await instrument(page);
    await open(page, `/${query}`);
    await expect(button(page, 'مثال إنستغرام')).toBeVisible();
    await page.waitForTimeout(4_000);
    await expect(button(page, 'مثال إنستغرام')).toBeVisible();
    await expect(page.getByText('نحلل محادثتكم…')).toBeHidden();
    expect(paths(rec.requests).filter((p) => p.endsWith('.zip'))).toEqual([]);
    expect(new URL(page.url()).search).toBe(query);
    await expectOnlyTheSite(page, rec);
  });
}

test('in English: "Sample chat", User 1 and User 2', async ({ page }) => {
  const rec = await instrument(page);
  await open(page);
  await tap(page, 'English');
  await expect(page.getByText('No file? Try a sample')).toBeVisible();
  await expect(button(page, 'WhatsApp sample')).toBeVisible();
  await tap(page, 'Instagram sample');
  const share = button(page, 'Share to story');
  await expect(share).toBeVisible({ timeout: 120_000 });
  await expect(page.getByText('Sample chat').first()).toBeVisible();
  await expect(page.getByText(/User 1/).first()).toBeVisible();
  await expect(page.getByText(/User 2/).first()).toBeVisible();
  // No Arabic name is left anywhere on the page.
  await expect(page.getByText(/المستخدم/)).toHaveCount(0);
  await expect(button(page, /3,693/)).toBeVisible();
  await expectOnlyTheSite(page, rec);
});

test('the shared image carries the badge', async ({ page }) => {
  await page.addInitScript(() => {
    window.__shared = [];
    Navigator.prototype.canShare = (data) => data?.files?.length === 1 && data.files[0] instanceof File;
    Navigator.prototype.share = async (data) => { window.__shared.push(data.files[0]); };
  });
  const rec = await instrument(page);
  await open(page);
  await tap(page, SAMPLES.instagram.chip);
  const share = await waitForCard(page);
  await share.click();
  await expect.poll(() => page.evaluate(() => window.__shared.length)).toBe(1);

  // The image itself: 1080 x 1920, with the badge's colour in the header.
  const image = await page.evaluate(async ([r, g, b]) => {
    const bitmap = await createImageBitmap(window.__shared[0]);
    const { width, height } = bitmap;
    const ctx = new OffscreenCanvas(width, height).getContext('2d');
    ctx.drawImage(bitmap, 0, 0);
    const top = Math.round(height * 0.12);
    const { data } = ctx.getImageData(0, 0, width, top);
    let badge = 0;
    for (let i = 0; i < data.length; i += 4) {
      if (data[i] === r && data[i + 1] === g && data[i + 2] === b) badge++;
    }
    return { width, height, badge };
  }, BADGE_COLOR);
  expect([image.width, image.height]).toEqual([1080, 1920]);
  expect(image.badge).toBeGreaterThan(3_000);
  await expectOnlyTheSite(page, rec);
});

test('the Instagram sample shows the same card in other time zones', async ({ browser }) => {
  const cards = [];
  for (const timezoneId of ['America/Los_Angeles', 'Asia/Baghdad', 'Australia/Sydney']) {
    const { context, page, rec } = await desktopPage(browser, { timezoneId });
    await open(page, '/?demo=instagram');
    await waitForSampleCard(page, { desktop: true });
    await expectSampleCard(page, SAMPLES.instagram);
    cards.push(await page.getByRole('button').evaluateAll(
      (els) => els.map((e) => e.getAttribute('aria-label') ?? e.textContent.trim()),
    ));
    await expectOnlyTheSite(page, rec);
    await context.close();
  }
  expect(cards[0].length).toBeGreaterThan(8);
  expect(cards[1]).toEqual(cards[0]);
  expect(cards[2]).toEqual(cards[0]);
});
