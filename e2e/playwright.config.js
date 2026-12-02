import { defineConfig } from '@playwright/test';

// The built site (app/build/web) is served by ./server.mjs with the same
// headers as Cloudflare Pages. Build it first: dart run tool/build_web.dart
export default defineConfig({
  testDir: './tests',
  timeout: 180_000,
  expect: { timeout: 30_000 },
  fullyParallel: false,
  workers: 1,
  retries: 0,
  reporter: process.env.CI ? [['list'], ['html', { open: 'never' }]] : 'list',
  outputDir: './test-results',
  use: {
    // CI uses Playwright's Chromium; locally the installed Chrome, so no
    // browser download is needed.
    channel: process.env.CI ? undefined : 'chrome',
    headless: true,
    locale: 'en-US',
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 2,
    acceptDownloads: true,
    serviceWorkers: 'block',
  },
});
