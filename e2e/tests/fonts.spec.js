// Every Arabic-script letter used in Iraq (Arabic, Persian and Kurdish
// letters) is drawn with the site's own fonts: no empty boxes, and nothing
// requested from another site or after the file is picked.
import { test, expect } from '@playwright/test';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { root, startServer } from '../server.mjs';
import { syntheticChat, writeChat } from '../support/chats.mjs';
import { arabicOnlyIn, arabicRangesDart, coverage } from '../support/fonts.mjs';
import {
  button, fillSetupAndGo, instrument, openApp, pickChat, tap, waitForCard,
} from '../support/app.mjs';

const letters = 'پچژگڤکیەڕڵێۆھ';
const digits = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹';
const sample = 'گچپ ژڤ ڕڵێۆ';

/** A character no bundled font has (Ethiopic), to prove the check works. */
const uncovered = 'ሀ';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

/** The fonts of the built site, by family, as the engine loads them. */
function builtFonts() {
  const manifest = JSON.parse(readFileSync(join(root, 'assets', 'FontManifest.json'), 'utf8'));
  return manifest.map(({ family, fonts }) => ({
    family,
    files: fonts.map((f) => join(root, 'assets', decodeURIComponent(f.asset))),
  }));
}

test('the cmaps of Rubik and the fallback fonts cover every letter and digit', () => {
  const fonts = builtFonts().filter((f) => f.family === 'Rubik' || f.family.startsWith('FlashbackFallback'));
  const all = new Set();
  for (const font of fonts) {
    for (const file of font.files) for (const c of coverage(file)) all.add(c);
  }
  const missing = [...letters, ...digits].filter((c) => !all.has(c.codePointAt(0)));
  expect(missing, 'characters no bundled font has').toEqual([]);
  expect(all.has(uncovered.codePointAt(0)), 'the control character').toBe(false);

  // The cmap reader itself: Rubik has Arabic and Latin, but not these six.
  const rubik = new Set(fonts.find((f) => f.family === 'Rubik').files.flatMap((f) => [...coverage(f)]));
  expect([...'ابتABC٣'].every((c) => rubik.has(c.codePointAt(0)))).toBe(true);
  expect([...letters].filter((c) => !rubik.has(c.codePointAt(0)))).toEqual([...'ەڕڵێۆھ']);
});

test('the app knows exactly which Arabic-script letters only the fallback has', () => {
  const fonts = builtFonts();
  const rubik = coverage(fonts.find((f) => f.family === 'Rubik').files[0]);
  const noto = coverage(arabicFont(fonts).files[0]);
  const ranges = arabicOnlyIn(noto, rubik);
  const inRanges = (c) => ranges.some(([a, b]) => c >= a && c <= b);
  expect([...letters].filter((c) => inRanges(c.codePointAt(0)))).toEqual([...'ەڕڵێۆھ']);
  const file = join(root, '..', '..', 'lib', 'platform', 'arabic_fallback_ranges.dart');
  expect(readFileSync(file, 'utf8').replaceAll('\r\n', '\n'), 'run: node gen_arabic_ranges.mjs')
    .toBe(arabicRangesDart(ranges));
  // A whole name can be drawn in that font: it has the plain letters too.
  const plain = [...'ابتثجحخدذرزسشصضطظعغفقكلمنهويةىءآأؤإئپچژگڤکی ABCabc0123456789٠١٢٣'];
  expect(plain.filter((c) => !noto.has(c.codePointAt(0)))).toEqual([]);
});

/** Noto Sans Arabic among the built fonts. */
function arabicFont(fonts) {
  return fonts.find((f) => f.files[0].includes('notosansarabic'));
}

/**
 * Records every piece of text the app's text engine lays out, with the font
 * family it asks for first and the width of its paragraph.
 */
async function recordText(page) {
  await page.addInitScript(() => {
    window.__pieces = [];
    let kit;
    Object.defineProperty(window, 'flutterCanvasKit', {
      configurable: true,
      get: () => kit,
      set: (value) => {
        kit = value;
        const builder = value?.ParagraphBuilder?.prototype;
        if (!builder || builder.__recorded) return;
        builder.__recorded = true;
        const wrap = (proto, name, after) => {
          const original = proto[name];
          proto[name] = function (...args) {
            const result = original.apply(this, args);
            after.call(this, args, result);
            return result;
          };
        };
        for (const push of ['pushStyle', 'pushPaintStyle']) {
          wrap(builder, push, function ([style]) {
            (this.__styles ??= []).push({ family: style.fontFamilies?.[0], size: style.fontSize });
          });
        }
        wrap(builder, 'pop', function () { this.__styles?.pop(); });
        wrap(builder, 'addText', function ([text]) {
          (this.__texts ??= []).push({ text, ...(this.__styles?.at(-1) ?? {}) });
        });
        wrap(builder, 'build', function (args, paragraph) {
          paragraph.__texts = this.__texts ?? [];
        });
        wrap(value.Paragraph.prototype, 'layout', function () {
          const texts = this.__texts ?? [];
          for (const piece of texts) {
            window.__pieces.push({
              ...piece, alone: texts.length === 1, width: this.getMaxIntrinsicWidth(),
            });
          }
        });
      },
    });
  });
}

/**
 * Records the characters the app's own text engine could not draw: Flutter
 * asks every paragraph it lays out for its unresolved code points.
 */
async function recordMissingGlyphs(page) {
  await page.addInitScript(() => {
    window.__missing = new Set();
    window.__paragraphs = 0;
    let kit;
    Object.defineProperty(window, 'flutterCanvasKit', {
      configurable: true,
      get: () => kit,
      set: (value) => {
        kit = value;
        const proto = value?.Paragraph?.prototype;
        if (!proto || proto.__recorded) return;
        proto.__recorded = true;
        const original = proto.unresolvedCodepoints;
        proto.unresolvedCodepoints = function (...args) {
          const list = original.apply(this, args);
          window.__paragraphs++;
          for (const c of list) window.__missing.add(String.fromCodePoint(c));
          return list;
        };
      },
    });
  });
}

const missingGlyphs = (page) => page.evaluate(() => [...window.__missing]);

test(`«${sample}» is drawn with no missing glyph and no extra request`, async ({ page }, info) => {
  await recordMissingGlyphs(page);
  const rec = await instrument(page);
  await openApp(page, site.origin);
  const chat = syntheticChat({ messages: 2000 })
    .replaceAll('Sara Test', 'گچپ ژڤ')
    .replaceAll('Omar Test', 'ڕڵێۆ ھە');
  const pickedAt = await pickChat(page, writeChat(chat));
  await fillSetupAndGo(page, { period: 'كل المحادثة', word: sample });
  await waitForCard(page);
  // Both names and the word are on the card.
  await expect(button(page, /2,000/)).toBeVisible();
  await tap(page, new RegExp(sample));
  await expect(button(page, 'إغلاق')).toBeVisible();
  await info.attach('sheet.png', { body: await page.screenshot(), contentType: 'image/png' });
  await tap(page, 'إغلاق');
  await info.attach('card.png', { body: await page.screenshot(), contentType: 'image/png' });

  expect(await page.evaluate(() => window.__paragraphs), 'the recorder is in place')
    .toBeGreaterThan(20);
  expect(await missingGlyphs(page), 'characters drawn as empty boxes').toEqual([]);

  const all = rec.requests.map((r) => r.url);
  expect(all.filter((url) => new URL(url).origin !== site.origin)).toEqual([]);
  expect(rec.requests.filter((r) => r.at >= pickedAt).map((r) => r.url)).toEqual([]);
  expect(rec.failures).toEqual([]);
  // Noto Sans Arabic came with the other fonts, once, before the pick.
  const arabic = rec.requests.filter((r) => r.url.includes('/fonts/fallback/notosansarabic/'));
  expect(arabic.length).toBe(1);
  expect(arabic[0].at).toBeLessThan(pickedAt);
});

test('the missing-glyph check is real: an uncovered character is reported', async ({ page }) => {
  await recordMissingGlyphs(page);
  await instrument(page);
  await openApp(page, site.origin);
  await pickChat(page, writeChat(syntheticChat({ messages: 2000 })));
  await fillSetupAndGo(page, { period: 'كل المحادثة', word: uncovered });
  await waitForCard(page);
  expect(await missingGlyphs(page)).toEqual([uncovered]);
});

test('a Kurdish name is drawn in one font, so its letters join', async ({ page }) => {
  const name = 'ڕێبوار';
  const other = 'سارة';
  const word = 'گچپ ڕڵێۆ';
  await recordText(page);
  const rec = await instrument(page);
  await openApp(page, site.origin);
  const chat = syntheticChat({ messages: 2000 })
    .replaceAll('Sara Test', name)
    .replaceAll('Omar Test', other);
  const pickedAt = await pickChat(page, writeChat(chat));
  await fillSetupAndGo(page, { period: 'كل المحادثة', word });
  await waitForCard(page);
  await tap(page, /الأسرع ردًا/);
  await expect(button(page, 'إغلاق')).toBeVisible();
  await tap(page, 'إغلاق');

  const family = arabicFont(builtFonts()).family;
  const pieces = await page.evaluate(() => window.__pieces);
  const familiesOf = (part) => new Set(pieces.filter((p) => p.text.includes(part)).map((p) => p.family));
  // Setup field, card and sheet: never in Rubik, which would split the word.
  expect(pieces.filter((p) => p.text.includes(name)).length).toBeGreaterThan(3);
  expect([...familiesOf(name)]).toEqual([family]);
  expect([...familiesOf(word)]).toEqual([family]);
  expect([...familiesOf(other)], 'other names keep the app font').toEqual(['Rubik']);

  expect(rec.requests.filter((r) => r.at >= pickedAt).map((r) => r.url)).toEqual([]);
  expect(rec.failures).toEqual([]);

  // Joined: where the name stands alone, the engine's width is the one the
  // browser gets when it shapes the name itself in that same font. (The
  // joined width differs clearly from the letters set apart.)
  const alone = pieces.filter((p) => p.text === name && p.alone);
  expect(alone.length).toBeGreaterThan(0);
  const url = rec.requests.find((r) => r.url.includes('/notosansarabic/')).url;
  const widths = await page.evaluate(async ([fontUrl, text, sizes]) => {
    const face = new FontFace('ShapingCheck', `url(${fontUrl})`);
    document.fonts.add(await face.load());
    const ctx = new OffscreenCanvas(10, 10).getContext('2d');
    return sizes.map((size) => {
      ctx.font = `${size}px ShapingCheck`;
      return {
        joined: ctx.measureText(text).width,
        apart: [...text].reduce((sum, c) => sum + ctx.measureText(c).width, 0),
      };
    });
  }, [url, name, alone.map((p) => p.size)]);
  alone.forEach((piece, i) => {
    expect(Math.abs(widths[i].apart - widths[i].joined) / widths[i].joined).toBeGreaterThan(0.1);
    expect(Math.abs(piece.width - widths[i].joined) / widths[i].joined,
      `${piece.width} vs ${JSON.stringify(widths[i])}`).toBeLessThan(0.04);
  });
});
