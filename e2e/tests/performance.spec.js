// A 100,000-message synthetic chat analysed in the browser. The work runs in
// the Web Worker; the page keeps drawing frames (docs/plan.md, 9.1-9.2).
//
// Measured on the page's own clock:
// - parse: while the pick button shows "Preparing the file…", the worker
//   reads and parses the file;
// - analyse: the analysing screen (word pass in the worker, at least 3 s);
// - export: the 1080x1920 PNG rendered once after the card's reveal, on the
//   page's thread (docs/plan.md 9.2: the one expected main-thread job).
// Headless Chrome draws without a GPU here, so frames are slower than on a
// phone; the limits below are about "never frozen", not smoothness.
import { test, expect } from '@playwright/test';
import { startServer } from '../server.mjs';
import { syntheticChat, writeChat } from '../support/chats.mjs';
import {
  button, fillSetupAndGo, instrument, mainThreadStats, openApp, pageNow,
  pickChat,
} from '../support/app.mjs';

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

/** Polls until [locator] is visible (or [hidden]: gone); returns page time. */
async function when(page, locator, { hidden = false, timeout = 120_000 } = {}) {
  await expect(locator).toBeVisible({ visible: !hidden, timeout });
  return pageNow(page);
}

test('100k messages: parsed in the worker, the page keeps drawing', async ({ page }, info) => {
  const path = writeChat(syntheticChat({ messages: 100_000, perDay: 100 }));
  await instrument(page);
  await openApp(page, site.origin);

  await pickChat(page, path);
  const preparing = page.getByText(/Preparing the file…/).first();
  const parseStart = await when(page, preparing);
  const parseEnd = await when(page, preparing, { hidden: true });
  const parse = await mainThreadStats(page, parseStart, parseEnd);
  // The same window without its last 400 ms, when the setup screen is
  // built: only the worker is busy then, and the page just repaints the
  // progress in the button.
  const parsing = await mainThreadStats(page, parseStart, parseEnd - 400);

  await fillSetupAndGo(page, { word: 'morning', period: 'Whole chat' });
  const analysing = page.getByText('Analysing your chat…');
  const analyseStart = await when(page, analysing);
  const analyseEnd = await when(page, analysing, { hidden: true });
  const analyse = await mainThreadStats(page, analyseStart, analyseEnd);

  const share = button(page, 'Share to story');
  await expect(share).toBeVisible({ timeout: 60_000 });
  await expect(share).not.toHaveAttribute('aria-disabled', 'true', { timeout: 60_000 });
  const shareReady = await pageNow(page);
  // The card's first frame, its 2.5 s reveal and the PNG export.
  const reveal = await mainThreadStats(page, analyseEnd, shareReady);

  const report = {
    messages: 100_000,
    parseMs: Math.round(parseEnd - parseStart),
    analyseScreenMs: Math.round(analyseEnd - analyseStart),
    cardToShareReadyMs: Math.round(shareReady - analyseEnd),
    parse,
    parsingOnly: parsing,
    analyse,
    revealAndExport: reveal,
  };
  console.log('100k browser timing', JSON.stringify(report));
  await info.attach('timing.json', {
    body: JSON.stringify(report, null, 2),
    contentType: 'application/json',
  });

  // The card counts all 100,000 messages.
  await expect(button(page, /100,000/)).toBeVisible();

  // While the worker parses, the page keeps drawing frames: no task blocks
  // it for long (a parse on the page's thread would block it for seconds).
  // "Frozen" is what a user sees: no new frame. Long tasks are reported but
  // not asserted, because the browser counts Playwright's own file upload
  // into the page as one.
  // At least one frame per 100 ms of parsing (a fast machine parses in half
  // a second, a slow one in several).
  expect(parse.frames).toBeGreaterThanOrEqual(Math.max(3, Math.floor(report.parseMs / 100)));
  expect(parsing.longestFrameGap).toBeLessThan(400);
  // Including the setup screen's first frame.
  expect(parse.longestFrameGap).toBeLessThan(600);
  // Same on the analysing screen, which shows for at least 3 seconds.
  expect(analyse.frames).toBeGreaterThan(20);
  expect(analyse.longestFrameGap).toBeLessThan(500);
  // docs/plan.md 9.1: 5 s on iPhone Safari; a desktop browser is well inside.
  expect(report.parseMs).toBeLessThan(10_000);
  // The PNG export is the one job on the page's thread; it runs once, after
  // the reveal, before Share is enabled. Reported, and bounded.
  expect(reveal.longestTask).toBeLessThan(3_000);
});
