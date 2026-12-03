// The website's WhatsApp flow with synthetic files: zip and text input,
// errors from the worker, and the "open in Safari or Chrome" screen.
import { test, expect } from '@playwright/test';
import { writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { startServer } from '../server.mjs';
import { groupChat, storedZip, syntheticChat, writeChat } from '../support/chats.mjs';
import {
  button, fillSetupAndGo, instrument, openApp, pickChat, tap, waitForCard,
} from '../support/app.mjs';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

function writeBytes(name, bytes) {
  const path = join(mkdtempSync(join(tmpdir(), 'flashback-e2e-')), name);
  writeFileSync(path, bytes);
  return path;
}

test('a WhatsApp .zip export with a media file goes all the way to the card', async ({ page }) => {
  const zip = storedZip([
    // A large "photo" first: the worker reads the zip's index and the chat
    // entry only.
    { name: 'IMG-20260301-WA0001.jpg', data: Buffer.alloc(4 * 1024 * 1024, 7) },
    { name: 'WhatsApp Chat with Omar Test.txt', data: Buffer.from(syntheticChat({ messages: 3000 }), 'utf8') },
  ]);
  const rec = await instrument(page);
  await openApp(page, site.origin);
  await pickChat(page, writeBytes('WhatsApp Chat with Omar Test.zip', zip));
  await fillSetupAndGo(page, { period: 'Whole chat' });
  await waitForCard(page);
  await expect(button(page, /3,000/)).toBeVisible();
  expect(rec.consoleErrors).toEqual([]);
  expect(await page.evaluate(() => window.__csp), 'CSP violations').toEqual([]);
});

test('a group chat is rejected with its own screen, the error comes from the worker', async ({ page }) => {
  await instrument(page);
  await openApp(page, site.origin);
  await pickChat(page, writeChat(groupChat()));
  await expect(page.getByText('This is a group chat')).toBeVisible({ timeout: 60_000 });
  await tap(page, 'Pick another chat');
  await expect(button(page, 'Pick the file')).toBeVisible();
});

test('a file that is not a chat', async ({ page }) => {
  await instrument(page);
  await openApp(page, site.origin);
  await pickChat(page, writeBytes('notes.txt', Buffer.from('shopping list\nmilk\nbread\n')));
  await expect(page.getByText('This file is not a chat')).toBeVisible({ timeout: 60_000 });
});

test('closing the file chooser without a file stays on the guide', async ({ page }) => {
  await instrument(page);
  await openApp(page, site.origin);
  await tap(page, /WhatsApp/);
  const chooser = page.waitForEvent('filechooser');
  await tap(page, 'Pick the file');
  await (await chooser).setFiles([]);
  await page.waitForTimeout(500);
  await expect(button(page, 'Pick the file')).toBeVisible();
});

test.describe('a browser that cannot run the analysis worker', () => {
  test('the worker script cannot load: "open in Safari or Chrome"', async ({ page }) => {
    await page.route('**/flashback_worker.js', (route) => route.abort());
    await instrument(page);
    await page.goto(site.origin + '/');
    await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
    await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
    await expect(page.getByText('Open the site in Safari or Chrome')).toBeVisible({ timeout: 15_000 });
    await expect(button(page, 'Copy the link')).toBeVisible();
  });

  test('the worker never says it is ready: the screen appears after 5 seconds', async ({ page }) => {
    await page.route('**/flashback_worker.js', (route) => route.fulfill({
      contentType: 'text/javascript',
      body: '// a worker that never answers\n',
    }));
    await instrument(page);
    const start = Date.now();
    await page.goto(site.origin + '/');
    await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
    await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
    // The home screen first, while the app waits for the worker.
    await expect(button(page, /WhatsApp/)).toBeVisible();
    const home = Date.now();
    await expect(page.getByText('Open the site in Safari or Chrome')).toBeVisible({ timeout: 30_000 });
    expect(Date.now() - home).toBeGreaterThan(2_000);
    // The app waits the full 5 seconds for the worker before giving up.
    expect(Date.now() - start).toBeGreaterThan(5_000);
  });
});
