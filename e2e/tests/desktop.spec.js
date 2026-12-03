// On a desktop window the app is a column of phone width in the middle, with
// nothing cut off; on a phone it fills the screen as before.
import { test, expect } from '@playwright/test';
import { startServer } from '../server.mjs';
import { syntheticChat, writeChat } from '../support/chats.mjs';
import { twoParts } from '../support/instagram.mjs';
import {
  button, fillSetupAndGo, instrument, openApp, pickChat, tap, waitForCard,
} from '../support/app.mjs';

const COLUMN = 480;
const BACKDROP = '#05040c';
const PAGE = '#0d0b1a';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

/**
 * Looks at the picture of the page itself:
 * - outside: the colours found beside the column;
 * - card: the box around everything inside the column that is not the
 *   backdrop, above [cardBottom] and below [cardTop].
 */
async function look(page, { left, right, cardTop = 0, cardBottom = 0 }) {
  const shot = (await page.screenshot()).toString('base64');
  return page.evaluate(async ([b64, l, r, top, bottom]) => {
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
    const back = at(l + 2, top + 2);
    const card = { left: width, top: height, right: 0, bottom: 0 };
    for (let y = top; y < bottom; y++) {
      for (let x = l; x < r; x++) {
        if (at(x, y) === back) continue;
        card.left = Math.min(card.left, x);
        card.right = Math.max(card.right, x + 1);
        card.top = Math.min(card.top, y);
        card.bottom = Math.max(card.bottom, y + 1);
      }
    }
    return {
      size: [width, height],
      outside: [...outside],
      edges: [at(l, height >> 1), at(r - 1, height >> 1)],
      back,
      card,
    };
  }, [shot, left, right, Math.round(cardTop), Math.round(cardBottom)]);
}

/** Every button is inside the column; none sticks out of the page. */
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
}

for (const [width, height] of [[1366, 768], [1920, 1080]]) {
  test(`${width}x${height}: a centred column, nothing cut off`, async ({ browser }, info) => {
    const context = await browser.newContext({
      viewport: { width, height }, deviceScaleFactor: 1, serviceWorkers: 'block',
    });
    const page = await context.newPage();
    const rec = await instrument(page);
    const column = { left: (width - COLUMN) / 2, right: (width + COLUMN) / 2 };
    const shot = async (name) => info.attach(`${name}.png`, {
      body: await page.screenshot(), contentType: 'image/png',
    });

    await openApp(page, site.origin);
    await expectInside(page, column, 'home');
    await shot('home');
    const home = await look(page, column);
    expect(home.size).toEqual([width, height]);
    expect(home.outside, 'a neutral colour beside the column').toEqual([BACKDROP]);
    expect(home.edges, 'the column reaches its edges').toEqual([PAGE, PAGE]);
    // Both sources and the language switch are there without scrolling.
    for (const name of [/إنستغرام/, /واتساب/, 'English']) {
      await expectWhole(page, button(page, name), `${name}`);
    }
    await expectWhole(page, page.getByText(/لا شيء يُرفع إلى أي مكان/).first(), 'privacy line');

    await tap(page, /إنستغرام/);
    await expect(button(page, 'وصلني الملف، اختره')).toBeVisible();
    await expectInside(page, column, 'instagram guide');
    await shot('instagram-guide');
    const chooser = page.waitForEvent('filechooser');
    await tap(page, 'وصلني الملف، اختره');
    await (await chooser).setFiles(twoParts().paths);
    await expect(page.getByText('اختر المحادثة')).toBeVisible({ timeout: 60_000 });
    await expectInside(page, column, 'conversations');
    await shot('conversations');
    await tap(page, 'رجوع');
    await tap(page, 'رجوع');

    await tap(page, /واتساب/);
    await expect(button(page, 'اختر الملف')).toBeVisible();
    await expectInside(page, column, 'whatsapp guide');
    await shot('whatsapp-guide');
    await tap(page, 'رجوع');

    await pickChat(page, writeChat(syntheticChat({ messages: 2000 })));
    await expect(page.getByText('قبل أن نبدأ')).toBeVisible({ timeout: 60_000 });
    await expectInside(page, column, 'setup');
    await shot('setup');
    await fillSetupAndGo(page, { period: 'كل المحادثة', word: 'morning' });
    const share = await waitForCard(page);
    await expectInside(page, column, 'card');
    await shot('card');

    // Every tile and the button, whole.
    const names = [/2,000/, /وسائط أرسلتموها لبعض/, /أطول سلسلة/, /ضحكات/, /أكثر يوم/,
      /(يبدأ|تبدأ) أكثر|من يبدأ أكثر/, /أيام الانقطاع/, /morning/, /الأسرع ردًا/];
    for (const name of names) {
      await expectWhole(page, button(page, name), `${name}`);
    }
    await expectWhole(page, share, 'share');

    // The card itself, in the picture: between the hint line and the button.
    const hint = await page.getByText('اضغط على أي خانة لترى تفاصيلها').first().boundingBox();
    const shareTop = (await share.boundingBox()).y;
    const seen = await look(page, {
      ...column, cardTop: hint.y + hint.height + 3, cardBottom: shareTop - 1,
    });
    expect(seen.outside).toEqual([BACKDROP]);
    expect(seen.back).toBe(BACKDROP);
    const { card } = seen;
    expect(card.left, 'the card is inside the column').toBeGreaterThan(column.left);
    expect(card.right).toBeLessThan(column.right);
    expect(card.top, 'the card is below the hint').toBeGreaterThan(hint.y + hint.height + 3);
    expect(card.bottom, 'the card ends above the button').toBeLessThan(shareTop - 1);
    expect(Math.abs((card.right - card.left) / (card.bottom - card.top) - 9 / 16)).toBeLessThan(0.006);
    expect(Math.abs((card.left + card.right) / 2 - width / 2)).toBeLessThanOrEqual(1);

    // A sheet opens inside the column too.
    await tap(page, /2,000/);
    await expect(button(page, 'إغلاق')).toBeVisible();
    await expectInside(page, column, 'sheet');
    await shot('sheet');
    expect(rec.consoleErrors).toEqual([]);
    await context.close();
  });
}

for (const width of [390, COLUMN]) {
  test(`${width} px wide: the app fills the window`, async ({ browser }) => {
    const context = await browser.newContext({
      viewport: { width, height: 844 }, deviceScaleFactor: 1, serviceWorkers: 'block',
    });
    const page = await context.newPage();
    await instrument(page);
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
