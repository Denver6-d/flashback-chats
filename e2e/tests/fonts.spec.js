// Every Arabic-script letter used in Iraq (Arabic, Persian and Kurdish
// letters) is drawn with the site's own fonts: no empty boxes, and nothing
// requested from another site or after the file is picked.
import { test, expect } from '@playwright/test';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { root, startServer } from '../server.mjs';
import { syntheticChat, writeChat } from '../support/chats.mjs';
import { coverage } from '../support/fonts.mjs';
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
  await fillSetupAndGo(page, { period: 'Whole chat', word: sample });
  await waitForCard(page);
  // Both names and the word are on the card.
  await expect(button(page, /2,000/)).toBeVisible();
  await tap(page, new RegExp(sample));
  await expect(button(page, 'Close')).toBeVisible();
  await info.attach('sheet.png', { body: await page.screenshot(), contentType: 'image/png' });
  await tap(page, 'Close');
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
  await fillSetupAndGo(page, { period: 'Whole chat', word: uncovered });
  await waitForCard(page);
  expect(await missingGlyphs(page)).toEqual([uncovered]);
});
