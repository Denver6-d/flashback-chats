// The website by the width of the window: a phone, the phone layout in the
// middle of a wider page (481 to 1023), and the desktop layout (1024 and up)
// with nothing cut off.
import { test, expect } from '@playwright/test';
import { readFileSync } from 'node:fs';
import { startServer } from '../server.mjs';
import { syntheticChat, writeChat } from '../support/chats.mjs';
import { twoParts } from '../support/instagram.mjs';
import {
  button, fillSetupAndGo, instrument, openApp, pickChat, tap, waitForCard,
} from '../support/app.mjs';

const COLUMN = 480;
const PAGE = '#0d0b1a';
const DESKTOPS = [[1366, 768], [1920, 1080]];

/** Every tile of the synthetic WhatsApp chat's card. */
const TILES = [/2,000/, /وسائط أرسلتموها لبعض/, /أطول سلسلة/, /ضحكات/, /أكثر يوم/,
  /(يبدأ|تبدأ) أكثر|من يبدأ أكثر/, /أيام الانقطاع/, /morning/, /الأسرع ردًا/];

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

async function newPage(browser, width, height, { canShare } = {}) {
  const context = await browser.newContext({
    viewport: { width, height }, deviceScaleFactor: 1, serviceWorkers: 'block',
    acceptDownloads: true,
  });
  const page = await context.newPage();
  // Whether headless browsers can share files depends on the system.
  if (canShare !== undefined) {
    await page.addInitScript((can) => {
      window.__shared = [];
      Navigator.prototype.canShare = (data) => can && data?.files?.length === 1 && data.files[0] instanceof File;
      Navigator.prototype.share = async (data) => {
        const bytes = new Uint8Array(await data.files[0].arrayBuffer());
        let binary = '';
        for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
        window.__shared.push({ name: data.files[0].name, base64: btoa(binary) });
      };
    }, canShare);
  }
  return { context, page, rec: await instrument(page) };
}

/**
 * Looks at the picture of the page itself:
 * - outside: the colours found left of [left] and right of [right];
 * - edges: the colours just inside them;
 * - box: what is around everything in the area [left, right] x [top, bottom]
 *   that has not the colour of its corner.
 */
async function look(page, { left, right, top = 0, bottom = 0 }) {
  const shot = (await page.screenshot()).toString('base64');
  return page.evaluate(async ([b64, l, r, t, b]) => {
    const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
    const bitmap = await createImageBitmap(new Blob([bytes], { type: 'image/png' }));
    const { width, height } = bitmap;
    const ctx = new OffscreenCanvas(width, height).getContext('2d');
    ctx.drawImage(bitmap, 0, 0);
    const { data } = ctx.getImageData(0, 0, width, height);
    const at = (x, y) => {
      const i = (y * width + x) * 4;
      return '#' + [data[i], data[i + 1], data[i + 2]].map((v) => v.toString(16).padStart(2, '0')).join('');
    };
    const outside = new Set();
    for (let y = 0; y < height; y++) {
      for (let x = 0; x < l; x++) outside.add(at(x, y));
      for (let x = r; x < width; x++) outside.add(at(x, y));
    }
    const back = at(l + 2, t + 2);
    const box = { left: width, top: height, right: 0, bottom: 0 };
    for (let y = t; y < b; y++) {
      for (let x = l; x < r; x++) {
        if (at(x, y) === back) continue;
        box.left = Math.min(box.left, x);
        box.right = Math.max(box.right, x + 1);
        box.top = Math.min(box.top, y);
        box.bottom = Math.max(box.bottom, y + 1);
      }
    }
    return {
      size: [width, height],
      outside: [...outside],
      edges: [at(l, height >> 1), at(r - 1, height >> 1)],
      back,
      box,
    };
  }, [shot, Math.round(left), Math.round(right), Math.round(top), Math.round(bottom)]);
}

/** Every button is between [left] and [right]; nothing sticks out of the page. */
async function expectInside(page, { left, right }, name) {
  await page.waitForTimeout(700); // the screen has finished sliding in
  // The engine also keeps an empty <input type=submit> of no size.
  const boxes = await page.locator('flt-semantics[role=button]').evaluateAll((all) => all.map((e) => {
    const b = e.getBoundingClientRect();
    return { name: e.getAttribute('aria-label') ?? e.textContent, left: b.left, right: b.right };
  }));
  expect(boxes.length, name).toBeGreaterThan(0);
  for (const box of boxes) {
    expect(box.left, `${name}: ${box.name}`).toBeGreaterThanOrEqual(left - 0.5);
    expect(box.right, `${name}: ${box.name}`).toBeLessThanOrEqual(right + 0.5);
  }
  const scroll = await page.evaluate(() => {
    const { scrollWidth, clientWidth, scrollHeight, clientHeight } = document.scrollingElement;
    window.scrollTo(50, 50);
    return { scrollWidth, clientWidth, scrollHeight, clientHeight, x: window.scrollX, y: window.scrollY };
  });
  expect(scroll.scrollWidth, `${name}: no horizontal scroll`).toBeLessThanOrEqual(scroll.clientWidth);
  expect([scroll.x, scroll.y], name).toEqual([0, 0]);
}

/** All of [locator] can be seen without scrolling (to half a pixel). */
async function expectWhole(page, locator, name) {
  await expect(locator, name).toBeVisible();
  const box = await locator.boundingBox();
  const { width, height } = page.viewportSize();
  expect(Math.min(box.x, box.y, width - box.x - box.width, height - box.y - box.height), name)
    .toBeGreaterThanOrEqual(-0.5);
  expect(Math.min(box.width, box.height), name).toBeGreaterThan(10);
  return box;
}

/** From the home screen to the result of a synthetic WhatsApp chat. */
async function openCard(page, { check } = {}) {
  const pickedAt = await pickChat(page, writeChat(syntheticChat({ messages: 2000 })));
  await expect(page.getByText('قبل أن نبدأ')).toBeVisible({ timeout: 60_000 });
  if (check) await check('setup');
  await fillSetupAndGo(page, { period: 'كل المحادثة', word: 'morning' });
  if (page.viewportSize().width < 1024) {
    await waitForCard(page);
  } else {
    const save = button(page, 'احفظ الصورة');
    await expect(save).toBeVisible({ timeout: 120_000 });
    await expect(save).not.toHaveAttribute('aria-disabled', 'true', { timeout: 30_000 });
  }
  return { pickedAt };
}

/** The pixels of a PNG, as a hash, with its size and corners. */
async function pixels(page, base64) {
  return page.evaluate(async (b64) => {
    const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
    const bitmap = await createImageBitmap(new Blob([bytes], { type: 'image/png' }));
    const { width, height } = bitmap;
    const ctx = new OffscreenCanvas(width, height).getContext('2d');
    ctx.drawImage(bitmap, 0, 0);
    const { data } = ctx.getImageData(0, 0, width, height);
    let hash = 2166136261;
    for (let i = 0; i < data.length; i++) hash = Math.imul(hash ^ data[i], 16777619) >>> 0;
    const corner = (x, y) => [...data.slice((y * width + x) * 4, (y * width + x) * 4 + 4)].join(',');
    return {
      width, height, hash,
      corners: [corner(0, 0), corner(width - 1, 0), corner(0, height - 1), corner(width - 1, height - 1)],
    };
  }, base64);
}

async function download(page, name) {
  const waiting = page.waitForEvent('download');
  await tap(page, name);
  const file = await waiting;
  expect(file.suggestedFilename()).toBe('flashback.png');
  return pixels(page, readFileSync(await file.path()).toString('base64'));
}

for (const [width, height] of DESKTOPS) {
  test(`${width}x${height}: the desktop layout, nothing cut off`, async ({ browser }, info) => {
    const { context, page, rec } = await newPage(browser, width, height, { canShare: true });
    const whole = { left: 0, right: width };
    const shot = async (name) => info.attach(`${name}.png`, {
      body: await page.screenshot(), contentType: 'image/png',
    });
    const check = async (name) => { await expectInside(page, whole, name); await shot(name); };

    // Home: two columns. Arabic reads from the right: what the app is there,
    // the sources on the left, the language switch in the top left corner.
    await openApp(page, site.origin);
    await check('home');
    const home = await look(page, { left: 24, right: width - 24 });
    expect(home.size).toEqual([width, height]);
    expect(home.outside, 'one colour to the edges of the window').toEqual([PAGE]);
    const instagram = await expectWhole(page, button(page, /إنستغرام/), 'instagram');
    const whatsapp = await expectWhole(page, button(page, /واتساب/), 'whatsapp');
    const english = await expectWhole(page, button(page, 'English'), 'language');
    for (const text of ['حكاية محادثتكم… بالأرقام', /من يكتب أكثر، ومن يرد أسرع/, 'كيف يعمل؟',
      'صدّر المحادثة من إنستغرام أو واتساب', 'اختر الملف هنا', 'شاهد حكايتكم بالأرقام',
      /لا شيء يُرفع إلى أي مكان/]) {
      const box = await expectWhole(page, page.getByText(text).first(), `${text}`);
      expect(box.x, `${text}: beside the sources`).toBeGreaterThan(instagram.x + instagram.width);
    }
    expect(instagram.y + instagram.height).toBeLessThan(whatsapp.y);
    expect([instagram.x, instagram.width]).toEqual([whatsapp.x, whatsapp.width]);
    expect(instagram.height).toBeGreaterThanOrEqual(176);
    expect(english.x).toBeLessThan(60);
    expect([english.y, english.height]).toEqual([20, 44]);

    // The guides, and the list of conversations.
    await tap(page, /إنستغرام/);
    await expect(button(page, 'وصلني الملف، اختره')).toBeVisible();
    await check('instagram-guide');
    const chooser = page.waitForEvent('filechooser');
    await tap(page, 'وصلني الملف، اختره');
    const files = await chooser;
    const exportAt = Date.now();
    await files.setFiles(twoParts().paths);
    await expect(page.getByText('اختر المحادثة')).toBeVisible({ timeout: 60_000 });
    await check('conversations');
    const rows = page.locator('flt-semantics[role=button]').filter({ hasNotText: 'رجوع' });
    const row = await rows.filter({ hasText: /سارة/ }).first().boundingBox();
    expect(row.width).toBeCloseTo(760, 0);
    expect(row.x + row.width / 2).toBeCloseTo(width / 2, 0);
    expect(row.height).toBeGreaterThanOrEqual(84);
    // A group still cannot be used.
    const group = button(page, /مجموعة/);
    await expect(group).toHaveAttribute('aria-disabled', 'true');
    await group.click({ force: true });
    await expect(page.getByText('هذه محادثة جماعية')).toBeVisible();
    await check('group');
    await tap(page, 'اختر محادثة أخرى');
    await expect(page.getByText('اختر المحادثة')).toBeVisible();
    expect(rec.requests.filter((r) => r.at >= exportAt).map((r) => r.url),
      'requests after the export was picked').toEqual([]);

    // A new visit: the next chat of the same one would start its own worker.
    await openApp(page, site.origin);
    await tap(page, /واتساب/);
    await expect(button(page, 'اختر الملف')).toBeVisible();
    await check('whatsapp-guide');
    await tap(page, 'رجوع');

    // The result: the whole card, and the pane beside it.
    const { pickedAt } = await openCard(page, { check });
    await check('card');
    for (const name of TILES) await expectWhole(page, button(page, name), `${name}`);
    const actions = [
      await expectWhole(page, button(page, 'احفظ الصورة'), 'save'),
      await expectWhole(page, button(page, 'شارك'), 'share'),
      await expectWhole(page, button(page, 'محادثة أخرى'), 'another chat'),
    ];
    const hint = await expectWhole(
      // The node itself: the text inside it is the engine's stretched copy.
      page, page.locator('flt-semantics', { hasText: 'اضغط على أي خانة في البطاقة لترى تفاصيلها هنا' }).last(), 'hint');
    for (const box of actions) expect(box.y + box.height).toBeLessThanOrEqual(hint.y + 0.5);

    // In the picture: the card is on the right of the pane, and whole.
    const paneRight = actions[0].x + actions[0].width + 20;
    const seen = await look(page, { left: paneRight + 2, right: width, top: 0, bottom: height });
    expect(seen.back).toBe(PAGE);
    const { box: card } = seen;
    expect(card.left - paneRight).toBeGreaterThan(30);
    expect(card.right).toBeLessThan(width - 20);
    expect(card.top).toBeGreaterThan(20);
    expect(card.bottom).toBeLessThan(height - 20);
    expect(Math.abs(card.bottom - card.top - Math.min(820, height - 64))).toBeLessThanOrEqual(2);
    expect(Math.abs((card.right - card.left) / (card.bottom - card.top) - 9 / 16)).toBeLessThan(0.006);
    // The card and the pane together are in the middle.
    const paneLeft = paneRight - 440;
    expect(Math.abs((paneLeft + card.right) / 2 - width / 2)).toBeLessThanOrEqual(1);

    // Every tile fills the pane; there is no bottom sheet.
    let before = '';
    for (const name of TILES) {
      await tap(page, name);
      await expect(page.locator('flt-semantics').getByText('اضغط على أي خانة في البطاقة لترى تفاصيلها هنا')).toHaveCount(0);
      // The texts under the header, on the pane's side of the card.
      const inPane = () => page.locator('flt-semantics:not([role=button])').evaluateAll((all, under) => all
        .filter((e) => !e.querySelector('flt-semantics'))
        .map((e) => ({ b: e.getBoundingClientRect(), text: e.getAttribute('aria-label') ?? e.textContent }))
        .filter(({ b, text }) => text && b.width > 0 && b.right <= under.right + 1 && b.top >= under.top)
        .map(({ b, text }) => ({ text, left: b.left, bottom: b.bottom })),
      { right: paneRight, top: actions[1].y + actions[1].height });
      await expect.poll(async () => JSON.stringify((await inPane()).map((b) => b.text)), { message: `${name}` })
        .not.toBe(before);
      const boxes = await inPane();
      expect(boxes.length, `${name}: a title, a number and more`).toBeGreaterThanOrEqual(2);
      for (const box of boxes) {
        expect(box.left, `${name}: ${box.text}`).toBeGreaterThanOrEqual(paneLeft);
      }
      before = JSON.stringify(boxes.map((b) => b.text));
      await expect(button(page, 'إغلاق'), 'no bottom sheet').toHaveCount(0);
      for (const tile of TILES) await expectWhole(page, button(page, tile), `${name}, ${tile}`);
    }
    await expectInside(page, whole, 'tile selected');
    await shot('tile-selected');

    // Nothing was asked of anybody since the file was picked.
    expect(rec.requests.filter((r) => r.at >= pickedAt).map((r) => r.url)).toEqual([]);
    expect(rec.requests.filter((r) => !r.url.startsWith(site.origin) && !r.url.startsWith('blob:'))
      .map((r) => r.url)).toEqual([]);
    expect(await page.evaluate(() => window.__csp), 'CSP violations').toEqual([]);

    // Another chat: back to the start.
    await tap(page, 'محادثة أخرى');
    await expect(page.getByText('كيف يعمل؟')).toBeVisible();
    expect(rec.consoleErrors).toEqual([]);
    await context.close();
  });

  test(`${width}x${height}: in English everything is mirrored`, async ({ browser }) => {
    const { context, page, rec } = await newPage(browser, width, height);
    await openApp(page, site.origin);
    await tap(page, 'English');
    await expect(page.getByText('How it works')).toBeVisible();
    await expectInside(page, { left: 0, right: width }, 'home');
    const instagram = await expectWhole(page, button(page, /Instagram/), 'instagram');
    const arabic = await expectWhole(page, button(page, 'العربية'), 'language');
    for (const text of ['The story of your chat… in numbers', /who writes more, and who replies faster/,
      'Export the chat from Instagram or WhatsApp', 'Pick the file here', 'See your story in numbers',
      /Nothing is uploaded anywhere/]) {
      const box = await expectWhole(page, page.getByText(text).first(), `${text}`);
      expect(box.x + box.width, `${text}`).toBeLessThan(instagram.x);
    }
    expect(width - arabic.x - arabic.width).toBeLessThan(60);
    expect(rec.consoleErrors).toEqual([]);
    await context.close();
  });
}

test('the saved and the shared image are the same on a desktop as on a phone', async ({ browser }) => {
  const images = {};
  for (const [name, width, height] of [
    ['phone', 390, 844], ['column', 800, 900], ['desktop', 1366, 768], ['large', 1920, 1080],
  ]) {
    const desktop = width >= 1024;
    const { context, page } = await newPage(browser, width, height, { canShare: desktop });
    await openApp(page, site.origin);
    await openCard(page);
    if (desktop) {
      // With a tile selected, and the pointer still on it.
      await tap(page, /ضحكات/);
      images[`${name} saved`] = await download(page, 'احفظ الصورة');
      await tap(page, 'شارك');
      await expect.poll(() => page.evaluate(() => window.__shared.length)).toBe(1);
      const [file] = await page.evaluate(() => window.__shared);
      expect(file.name).toBe('flashback.png');
      images[`${name} shared`] = await pixels(page, file.base64);
    } else {
      images[`${name} shared`] = await download(page, 'شارك في الستوري');
    }
    await context.close();
  }
  const first = images['phone shared'];
  expect([first.width, first.height]).toEqual([1080, 1920]);
  expect(first.corners).toEqual(Array(4).fill('13,11,26,255'));
  for (const [name, image] of Object.entries(images)) expect(image, name).toEqual(first);
});

for (const canShare of [true, false]) {
  test(`1366x768: the pane's buttons when the browser ${canShare ? 'can' : 'cannot'} share files`, async ({ browser }) => {
    const { context, page, rec } = await newPage(browser, 1366, 768, { canShare });
    await openApp(page, site.origin);
    await openCard(page);
    const save = await expectWhole(page, button(page, 'احفظ الصورة'), 'save');
    const again = await expectWhole(page, button(page, 'محادثة أخرى'), 'another chat');
    expect(save.y + save.height).toBeLessThanOrEqual(again.y);
    await expect(button(page, 'شارك في الستوري')).toHaveCount(0);
    await expect(button(page, 'شارك')).toHaveCount(canShare ? 1 : 0);
    // Saving downloads, also where sharing is possible.
    await download(page, 'احفظ الصورة');
    expect(await page.evaluate(() => window.__shared.length)).toBe(0);
    expect(rec.consoleErrors).toEqual([]);
    await context.close();
  });
}

test('pointer and keyboard: a hand, a change under the pointer, a ring on Tab', async ({ browser }) => {
  const { context, page } = await newPage(browser, 1366, 768);
  // Without the accessibility tree: what a visitor with a mouse gets.
  await openApp(page, site.origin);
  const places = [];
  for (const name of [/إنستغرام/, /واتساب/, 'English']) {
    const b = await button(page, name).boundingBox();
    places.push({ name, x: b.x + b.width / 2, y: b.y + b.height - 8, box: b });
  }
  await page.reload();
  await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
  await page.waitForTimeout(1500);
  const cursorAt = (x, y) => page.evaluate(([px, py]) =>
    getComputedStyle(document.elementFromPoint(px, py)).cursor, [x, y]);
  const color = async (x, y) => (await look(page, { left: x - 2, right: x + 4, top: y - 2, bottom: y })).back;

  await page.mouse.move(683, 40);
  await page.waitForTimeout(300);
  expect(await cursorAt(683, 40)).not.toBe('pointer');
  for (const { name, x, y } of places) {
    const px = Math.round(x - 12);
    const plain = await color(px, Math.round(y));
    await page.mouse.move(x, y);
    await expect.poll(() => cursorAt(x, y), { message: `${name}` }).toBe('pointer');
    await expect.poll(() => color(px, Math.round(y)), { message: `${name}` }).not.toBe(plain);
    await page.mouse.move(683, 40);
    await expect.poll(() => color(px, Math.round(y)), { message: `${name}: as before` }).toBe(plain);
  }

  // Tab: a ring around one thing after another, then Enter opens it.
  const ring = async ({ box }) => {
    const seen = await look(page, {
      left: box.x - 12, right: box.x, top: box.y + box.height / 2 - 4, bottom: box.y + box.height / 2 + 4,
    });
    return seen.box.right > seen.box.left;
  };
  for (const place of places) expect(await ring(place), `${place.name}: no ring yet`).toBe(false);
  for (const [i, name] of ['English', /إنستغرام/, /واتساب/].entries()) {
    await page.keyboard.press('Tab');
    const place = places.find((p) => `${p.name}` === `${name}`);
    await expect.poll(() => ring(place), { message: `Tab ${i + 1}` }).toBe(true);
    for (const other of places) {
      if (other !== place) expect(await ring(other), `Tab ${i + 1}: only one ring`).toBe(false);
    }
  }
  await page.keyboard.press('Enter');
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
  await expect(page.getByText('من واتساب', { exact: true })).toBeVisible();
  await context.close();
});

for (const [width, height] of [[482, 844], [540, 900], [599, 844], [600, 844], [1023, 844]]) {
  test(`${width} px wide: the phone layout on one colour, no column edges`, async ({ browser }) => {
    const { context, page, rec } = await newPage(browser, width, height);
    const column = { left: (width - COLUMN) / 2, right: (width + COLUMN) / 2 };
    const l = Math.floor(column.left);
    const r = Math.ceil(column.right);
    const onePage = async (name, color = PAGE) => {
      await expectInside(page, column, name);
      const seen = await look(page, { left: l, right: r });
      expect(seen.outside, `${name}: beside the column`).toEqual([color]);
      expect(seen.edges, `${name}: the column's own edges`).toEqual([color, color]);
    };
    await openApp(page, site.origin);
    await onePage('home');
    for (const name of [/إنستغرام/, /واتساب/]) {
      const box = await button(page, name).boundingBox();
      expect([box.x, box.x + box.width]).toEqual([column.left + 24, column.right - 24]);
    }
    await expect(page.getByText('كيف يعمل؟'), 'not the desktop home').toHaveCount(0);
    await tap(page, /واتساب/);
    await onePage('guide');
    await tap(page, 'رجوع');
    await openCard(page);
    await onePage('card');
    for (const name of TILES) await expectWhole(page, button(page, name), `${name}`);
    // A bottom sheet, in the column; what dims the page covers all of it.
    await tap(page, /2,000/);
    await expect(button(page, 'إغلاق')).toBeVisible();
    await page.waitForTimeout(700);
    const close = await button(page, 'إغلاق').boundingBox();
    expect(close.x).toBeGreaterThanOrEqual(column.left);
    expect(close.x + close.width).toBeLessThanOrEqual(column.right);
    const dimmed = await look(page, { left: l, right: r, top: 0, bottom: 10 });
    // Dimming rounds some pixels one step up, all over the page.
    const channels = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
    const steps = (a, b) => Math.max(...channels(a).map((v, i) => Math.abs(v - channels(b)[i])));
    expect(steps(dimmed.back, PAGE), 'the page is dimmed').toBeGreaterThan(3);
    for (const color of [...dimmed.outside, ...dimmed.edges]) {
      expect(steps(color, dimmed.back), 'the same beside the column as in it').toBeLessThanOrEqual(1);
    }
    expect(rec.consoleErrors).toEqual([]);
    await context.close();
  });
}

test('the window grows from a phone to a desktop and back: the result stays', async ({ browser }) => {
  const { context, page, rec } = await newPage(browser, 599, 844);
  await openApp(page, site.origin);
  const seen = await look(page, { left: 59, right: 540 });
  expect(seen.outside).toEqual([PAGE]);
  await openCard(page);
  await tap(page, /2,000/);
  await expect(button(page, 'إغلاق')).toBeVisible();
  await page.setViewportSize({ width: 1366, height: 768 });
  await expect(button(page, 'إغلاق')).toHaveCount(0);
  await expect(button(page, 'احفظ الصورة')).toBeVisible();
  await expectInside(page, { left: 0, right: 1366 }, 'desktop');
  for (const name of TILES) await expectWhole(page, button(page, name), `${name}`);
  await page.setViewportSize({ width: 390, height: 844 });
  await expect(button(page, 'احفظ الصورة')).toHaveCount(0);
  await expectInside(page, { left: 0, right: 390 }, 'phone');
  await tap(page, /ضحكات/);
  await expect(button(page, 'إغلاق')).toBeVisible();
  expect(rec.consoleErrors).toEqual([]);
  await context.close();
});

for (const width of [390, COLUMN]) {
  test(`${width} px wide: the app fills the window`, async ({ browser }) => {
    const { context, page } = await newPage(browser, width, 844);
    await openApp(page, site.origin);
    await expectInside(page, { left: 0, right: width }, 'home');
    const seen = await look(page, { left: 0, right: width });
    expect(seen.edges).toEqual([PAGE, PAGE]);
    // The cards keep the 24 px margin of the designs.
    for (const name of [/إنستغرام/, /واتساب/]) {
      const box = await button(page, name).boundingBox();
      expect([box.x, box.x + box.width]).toEqual([24, width - 24]);
    }
    await context.close();
  });
}
