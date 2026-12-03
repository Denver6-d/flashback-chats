// The Instagram flow on the built site, with invented exports: the privacy
// proof, a 600 MB part, an 80,000-message chat, and the files it cannot use.
import { test, expect } from '@playwright/test';
import { startServer } from '../server.mjs';
import {
  inbox, longChat, omar, otherChats, otherFiles, sara, threadFiles, twoParts,
  withMetaAi, writeText, writeZip,
} from '../support/instagram.mjs';
import {
  button, fillSetupAndGo, instrument, mainThreadStats, openApp, pageNow, tap, waitForCard,
} from '../support/app.mjs';

const CANARY = 'canary-5d1e8b';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

/** Opens the Instagram guide and picks [paths] together. */
async function pickExport(page, paths) {
  await tap(page, /إنستغرام/);
  await expect(button(page, 'وصلني الملف، اختره')).toBeVisible();
  const chooser = page.waitForEvent('filechooser');
  await tap(page, 'وصلني الملف، اختره');
  const fileChooser = await chooser;
  expect(fileChooser.isMultiple(), 'several parts at once').toBe(true);
  const pickedAt = Date.now();
  await fileChooser.setFiles(paths);
  return pickedAt;
}

const listTitle = (page) => page.getByText('اختر المحادثة');

test('two parts, from the pick to the shared card: nothing leaves the page', async ({ page }, info) => {
  await page.addInitScript(() => {
    window.__shared = 0;
    navigator.canShare = (data) => Array.isArray(data?.files);
    navigator.share = async () => { window.__shared++; };
  });
  const sockets = [];
  page.on('websocket', (ws) => sockets.push(ws.url()));
  const rec = await instrument(page);
  await openApp(page, site.origin);

  const { paths, expected } = twoParts(CANARY);
  const pickedAt = await pickExport(page, paths);
  await expect(listTitle(page)).toBeVisible({ timeout: 60_000 });
  await expect(page.getByText(/وجدنا 4 محادثات/)).toBeVisible();
  await info.attach('list.png', { body: await page.screenshot(), contentType: 'image/png' });

  // Search, then the long chat.
  const search = page.getByRole('textbox').last();
  await search.click();
  await expect(search).toBeFocused();
  await page.keyboard.type('khalid');
  await expect(button(page, /Khalid Example/)).toBeVisible();
  await expect(button(page, new RegExp(sara))).toBeHidden();
  for (let i = 0; i < 6; i++) await page.keyboard.press('Backspace');
  await tap(page, new RegExp(sara));

  await fillSetupAndGo(page, { period: 'كل المحادثة', word: 'حبيبي' });
  const share = await waitForCard(page);
  await expect(button(page, new RegExp(expected.total.toLocaleString('en')))).toBeVisible();
  await expect(button(page, new RegExp(`ريلز أرسلتموها لبعض.*${expected.reels}`))).toBeVisible();
  await info.attach('card.png', { body: await page.screenshot(), contentType: 'image/png' });

  let opened = 0;
  for (const name of [/رسالة/, /ريلز أرسلتموها لبعض/, /ضحكات/, /صوتيات/, /الأسرع ردًا/]) {
    const tile = button(page, name);
    if (!(await tile.isVisible())) continue;
    await tile.click();
    await expect(button(page, 'إغلاق')).toBeVisible();
    await tap(page, 'إغلاق');
    await expect(button(page, 'إغلاق')).toBeHidden();
    opened++;
  }
  expect(opened).toBe(5);
  await share.click();
  await expect.poll(() => page.evaluate(() => window.__shared)).toBe(1);
  await page.waitForTimeout(1500);

  const all = rec.requests.map((r) => r.url);
  expect(all.filter((url) => new URL(url).origin !== site.origin), 'other origins').toEqual([]);
  expect(sockets).toEqual([]);
  expect(rec.requests.filter((r) => r.at >= pickedAt).map((r) => r.url),
    'requests after the pick').toEqual([]);
  expect(all.filter((url) => url.includes(CANARY))).toEqual([]);
  expect(rec.failures).toEqual([]);
  expect(await page.evaluate(() => window.__csp), 'CSP violations').toEqual([]);
  expect(rec.consoleErrors).toEqual([]);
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

test('a 600 MB part is read in slices only', async ({ page }) => {
  const { messages, expected } = longChat(2000);
  const path = writeZip('instagram-big.zip', [
    ...otherFiles(),
    { name: 'media/videos/huge.mp4', hole: 600 * 1024 * 1024 },
    ...threadFiles([sara, omar], messages).map((data, i) => ({
      name: `${inbox}/sara_1/message_${i + 1}.json`, data,
    })),
    ...otherChats(),
  ]);
  await instrument(page);
  await openApp(page, site.origin);
  // The worker that will take the file already runs: count what it reads.
  await expect.poll(() => page.workers().length).toBe(1);
  const worker = page.workers()[0];
  await worker.evaluate(() => {
    self.__read = 0;
    self.__largest = 0;
    const original = Blob.prototype.arrayBuffer;
    Blob.prototype.arrayBuffer = function () {
      self.__read += this.size;
      self.__largest = Math.max(self.__largest, this.size);
      return original.call(this);
    };
  });

  await pickExport(page, [path]);
  await expect(listTitle(page)).toBeVisible({ timeout: 60_000 });
  const listRead = await worker.evaluate(() => self.__read);
  await tap(page, new RegExp(sara));
  await fillSetupAndGo(page, { period: 'كل المحادثة' });
  await waitForCard(page);
  await expect(button(page, new RegExp(expected.total.toLocaleString('en')))).toBeVisible();

  const read = await worker.evaluate(() => ({ total: self.__read, largest: self.__largest }));
  console.log('600 MB part: bytes read', JSON.stringify({ list: listRead, ...read }));
  expect(listRead).toBeGreaterThan(0);
  expect(listRead, 'for the list').toBeLessThan(300_000);
  expect(read.total, 'until the card').toBeLessThan(2_000_000);
});

test('80,000 messages over 8 files: parsed in the worker, the page keeps drawing', async ({ page }, info) => {
  const { messages, expected } = longChat(80_000);
  const files = threadFiles([sara, omar], messages);
  expect(files.length).toBe(8);
  const path = writeZip('instagram-long.zip', [
    ...files.map((data, i) => ({ name: `${inbox}/sara_1/message_${i + 1}.json`, data })),
    ...otherChats(),
  ]);
  await instrument(page);
  await openApp(page, site.origin);
  const t0 = await pageNow(page);
  await pickExport(page, [path]);
  await expect(listTitle(page)).toBeVisible({ timeout: 60_000 });
  const t1 = await pageNow(page);

  const row = button(page, new RegExp(sara));
  await expect(row).toBeVisible();
  await page.waitForTimeout(800); // the screen has finished sliding in
  const start = await pageNow(page);
  await row.click();
  await expect(page.getByText('قبل أن نبدأ')).toBeVisible({ timeout: 120_000 });
  const end = await pageNow(page);
  const parse = await mainThreadStats(page, start, end);

  await fillSetupAndGo(page, { period: 'كل المحادثة', word: 'حبيبي' });
  const analysing = page.getByText('نحلل محادثتكم…');
  await expect(analysing).toBeVisible();
  const analyseStart = await pageNow(page);
  await expect(analysing).toBeHidden({ timeout: 120_000 });
  const analyseEnd = await pageNow(page);
  // The screen shows for at least 3 s; its end is the card's first frame.
  const analyse = await mainThreadStats(page, analyseStart, analyseStart + 2500);
  await waitForCard(page);
  await expect(button(page, new RegExp(expected.total.toLocaleString('en')))).toBeVisible();
  await expect(button(page, new RegExp(`ريلز أرسلتموها لبعض.*${expected.reels.toLocaleString('en')}`))).toBeVisible();

  const report = {
    messages: 80_000,
    jsonMB: +(files.reduce((n, f) => n + f.length, 0) / 1048576).toFixed(1),
    pickToListMs: Math.round(t1 - t0),
    tapToSetupMs: Math.round(end - start),
    analyseScreenMs: Math.round(analyseEnd - analyseStart),
    parse,
    analyse,
  };
  console.log('instagram 80k browser timing', JSON.stringify(report));
  await info.attach('timing.json', { body: JSON.stringify(report, null, 2), contentType: 'application/json' });
  // No task on the page blocks it while the worker is busy.
  expect(parse.frames).toBeGreaterThan(5);
  // The limits of the WhatsApp test: the first includes the setup screen's
  // first frame.
  expect(parse.longestFrameGap).toBeLessThan(600);
  expect(analyse.frames).toBeGreaterThan(20);
  expect(analyse.longestFrameGap).toBeLessThan(500);
});

test('a group opens its error; the list stays and another chat opens', async ({ page }) => {
  const rec = await instrument(page);
  await openApp(page, site.origin);
  await pickExport(page, twoParts().paths);
  await expect(listTitle(page)).toBeVisible({ timeout: 60_000 });
  const group = button(page, /شلة الجامعة/);
  await expect(group).toHaveAttribute('aria-disabled', 'true');
  await group.click({ force: true });
  await expect(page.getByText('هذه محادثة جماعية')).toBeVisible();
  await tap(page, 'اختر محادثة أخرى');
  await expect(listTitle(page)).toBeVisible();
  await tap(page, /Instagram User/);
  await expect(page.getByText('قبل أن نبدأ')).toBeVisible({ timeout: 60_000 });
  expect(rec.consoleErrors).toEqual([]);
});

test('Meta AI inside a chat is not a third person, and is not counted', async ({ page }) => {
  const { messages, expected } = longChat(1500);
  // Listed as a participant in one chat, not in the other.
  const chat = (people) => threadFiles(people, withMetaAi(messages), 600);
  const listed = 'Zainab Example';
  const renamed = withMetaAi(messages).map((m) =>
    (m.sender_name === messages[0].sender_name ? { ...m, sender_name: listed } : m));
  const path = writeZip('instagram-meta-ai.zip', [
    ...otherFiles(),
    ...chat([sara, omar]).map((data, i) => ({ name: `${inbox}/sara_1/message_${i + 1}.json`, data })),
    ...threadFiles([listed, omar, 'Meta AI'], renamed, 600)
      .map((data, i) => ({ name: `${inbox}/zainab_5/message_${i + 1}.json`, data })),
    ...otherChats(),
  ]);
  const rec = await instrument(page);
  await openApp(page, site.origin);
  await pickExport(page, [path]);
  await expect(listTitle(page)).toBeVisible({ timeout: 60_000 });
  // The real group is still one.
  await expect(button(page, /شلة الجامعة/)).toHaveAttribute('aria-disabled', 'true');
  for (const name of [sara, listed]) {
    const row = button(page, new RegExp(name));
    await expect(row).not.toHaveAttribute('aria-disabled', 'true');
    await tap(page, new RegExp(name));
    await fillSetupAndGo(page, { period: 'كل المحادثة' });
    await waitForCard(page);
    await expect(button(page, new RegExp(expected.total.toLocaleString('en')))).toBeVisible();
    await expect(button(page, new RegExp(`ريلز أرسلتموها لبعض.*${expected.reels}`))).toBeVisible();
    if (name === sara) {
      await page.reload();
      await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
      await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
      await expect(button(page, /واتساب/)).toBeVisible();
      await pickExport(page, [path]);
      await expect(listTitle(page)).toBeVisible({ timeout: 60_000 });
    }
  }
  expect(rec.consoleErrors).toEqual([]);
});

test('files it cannot use: HTML, a missing part, not a chat', async ({ page }) => {
  await instrument(page);
  await openApp(page, site.origin);
  await pickExport(page, [writeZip('html.zip', [
    { name: `${inbox}/sara_1/message_1.html`, data: Buffer.from('<html></html>') },
  ])]);
  await expect(page.getByText('اخترت ملف HTML')).toBeVisible({ timeout: 60_000 });
  await tap(page, 'افتح دليل إنستغرام');
  await expect(button(page, 'وصلني الملف، اختره')).toBeVisible();

  const pick = async (paths) => {
    const chooser = page.waitForEvent('filechooser');
    await tap(page, 'وصلني الملف، اختره');
    await (await chooser).setFiles(paths);
  };
  // Part 1 of 2: the long chat misses its middle file.
  const { paths } = twoParts();
  await pick([paths[0]]);
  await expect(listTitle(page)).toBeVisible({ timeout: 60_000 });
  await button(page, new RegExp(sara)).click({ force: true });
  await expect(page.getByText('يبدو أن جزءًا ناقصًا')).toBeVisible();
  // "Pick all the parts" opens the picker again, for both.
  const chooser = page.waitForEvent('filechooser');
  await tap(page, 'اختر كل الأجزاء');
  await (await chooser).setFiles(paths);
  await expect(page.getByText(/وجدنا 4 محادثات/)).toBeVisible({ timeout: 60_000 });
  await tap(page, 'رجوع');
  await expect(button(page, 'وصلني الملف، اختره')).toBeVisible();

  await pick([writeText('notes.zip', 'this is not a zip')]);
  await expect(page.getByText('هذا الملف ليس محادثة')).toBeVisible({ timeout: 60_000 });
});

test('the export page opens in a new tab', async ({ page, context }) => {
  await instrument(page);
  await openApp(page, site.origin);
  // Nothing is really fetched from Meta: the new tab gets an empty page.
  const asked = [];
  await context.route(/instagram\.com/, (route) => {
    asked.push(route.request().url());
    return route.fulfill({ contentType: 'text/html', body: '<title>x</title>' });
  });
  await tap(page, /إنستغرام/);
  await expect(button(page, 'افتح صفحة التصدير')).toBeVisible();
  const popup = context.waitForEvent('page');
  await tap(page, 'افتح صفحة التصدير');
  const tab = await popup;
  await expect.poll(() => asked).toEqual(['https://accountscenter.instagram.com/info_and_permissions/dyi/']);
  expect(await tab.evaluate(() => window.opener)).toBe(null);
  // Our own page is still there, untouched.
  await expect(button(page, 'وصلني الملف، اختره')).toBeVisible();
});
