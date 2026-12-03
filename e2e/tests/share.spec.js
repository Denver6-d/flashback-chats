// "Share to story" on the website: the same 1080x1920 PNG as on Android,
// the card only. With the Web Share API for files (Safari on iPhone) it goes
// to the share sheet; otherwise it is downloaded.
import { test, expect } from '@playwright/test';
import { readFileSync } from 'node:fs';
import { startServer } from '../server.mjs';
import { syntheticChat, writeChat } from '../support/chats.mjs';
import {
  fillSetupAndGo, instrument, openApp, pickChat, waitForCard,
} from '../support/app.mjs';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

/** Size and corner colours of a PNG, decoded by the browser itself. */
async function inspectPng(page, base64) {
  return page.evaluate(async (b64) => {
    const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
    const bitmap = await createImageBitmap(new Blob([bytes], { type: 'image/png' }));
    const canvas = new OffscreenCanvas(bitmap.width, bitmap.height);
    const ctx = canvas.getContext('2d');
    ctx.drawImage(bitmap, 0, 0);
    const at = (x, y) => {
      const [r, g, b, a] = ctx.getImageData(x, y, 1, 1).data;
      return `#${[r, g, b].map((v) => v.toString(16).padStart(2, '0')).join('')}/${a}`;
    };
    const w = bitmap.width;
    const h = bitmap.height;
    return {
      width: w,
      height: h,
      corners: [at(0, 0), at(w - 1, 0), at(0, h - 1), at(w - 1, h - 1)],
      // Where the hint line and the share button would be if the image were
      // the screen: the card's own background must be there instead.
      top: at(w >> 1, 4),
      bottom: at(w >> 1, h - 4),
    };
  }, base64);
}

/** The card's background (#0D0B1A), opaque, in all four corners: the
 * image is full-bleed card, not the screen around it (#05040C). */
function expectCardOnly(png) {
  expect([png.width, png.height]).toEqual([1080, 1920]);
  expect(png.corners).toEqual(Array(4).fill('#0d0b1a/255'));
  expect(png.top).toBe('#0d0b1a/255');
  expect(png.bottom).toBe('#0d0b1a/255');
}

async function openCard(page) {
  await instrument(page);
  await openApp(page, site.origin);
  await pickChat(page, writeChat(syntheticChat({ messages: 2000 })));
  await fillSetupAndGo(page, { period: 'كل المحادثة' });
  return waitForCard(page);
}

test('with the Web Share API for files: one PNG of the card goes to the share sheet', async ({ page }) => {
  await page.addInitScript(() => {
    window.__shared = [];
    navigator.canShare = (data) => Array.isArray(data?.files) && data.files.length > 0;
    navigator.share = async (data) => {
      for (const file of data.files) {
        const buffer = await file.arrayBuffer();
        let binary = '';
        const bytes = new Uint8Array(buffer);
        for (let i = 0; i < bytes.length; i += 0x8000) {
          binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
        }
        window.__shared.push({ name: file.name, type: file.type, base64: btoa(binary) });
      }
    };
  });
  const share = await openCard(page);
  await share.click();
  await expect.poll(() => page.evaluate(() => window.__shared.length)).toBe(1);
  const [file] = await page.evaluate(() => window.__shared);
  expect(file.name).toBe('flashback.png');
  expect(file.type).toBe('image/png');
  expectCardOnly(await inspectPng(page, file.base64));
  expect(await page.evaluate(() => window.__csp), 'CSP violations').toEqual([]);
});

test('without it: the PNG is downloaded', async ({ page }) => {
  await page.addInitScript(() => {
    delete Navigator.prototype.canShare;
    delete Navigator.prototype.share;
  });
  const share = await openCard(page);
  const download = page.waitForEvent('download');
  await share.click();
  const file = await download;
  expect(file.suggestedFilename()).toBe('flashback.png');
  const bytes = readFileSync(await file.path());
  expectCardOnly(await inspectPng(page, bytes.toString('base64')));
  expect(await page.evaluate(() => window.__csp), 'CSP violations').toEqual([]);
});
