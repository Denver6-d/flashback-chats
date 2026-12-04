// A 100,000-message synthetic chat analysed in the browser. The work runs in
// the Web Worker; the page's own thread is never blocked by it, and the page
// keeps drawing frames (docs/plan.md, 9.1-9.2).
//
// Measured on the page's own clock:
// - the worker's two jobs, by the messages the page and the worker exchange:
//   "parse", from the moment the browser hands the picked file to the page
//   until the worker's answer ("inspected") is back, and "stats", from the
//   page's request ("analyze") until the answer ("result") is back. In these
//   two windows the test looks at long tasks (the browser's Long Tasks API:
//   any stretch of 50 ms or more in which the page's thread was busy);
// - parse screen: while the pick button shows "Preparing the file…";
// - analyse screen: the analysing screen (word pass in the worker, at least
//   3 s);
// - export: the 1080x1920 PNG rendered once after the card's reveal, on the
//   page's thread (docs/plan.md 9.2: the one expected main-thread job).
// Headless Chrome draws without a GPU here, so frames are slower than on a
// phone; the frame limits below are about "never frozen", not smoothness.
import { test, expect } from '@playwright/test';
import { rmSync } from 'node:fs';
import { dirname } from 'node:path';
import { startServer } from '../server.mjs';
import { syntheticChat, writeChat } from '../support/chats.mjs';
import {
  button, fillSetupAndGo, instrument, mainThreadStats, openApp, pageNow,
  pickChat,
} from '../support/app.mjs';

// The longest the page's thread may stay busy in one go while the worker
// parses the chat or computes the stats.
//
// How many frames are drawn in that time says little: it depends on how fast
// the machine parses, and Chrome sometimes skips frames under load while the
// page's code is not even running. A long task is the direct signal: if the
// chat were parsed on the page's thread, the whole parse would be one long
// task.
//
// Measured on a Windows laptop (headless Chrome), 40 runs, Dec 2026:
// - parse job: 1 to 3 long tasks (the page reacting to the pick), the
//   longest usually 65-95 ms, at worst 267 ms. The limit is 600 ms, 2.2
//   times the worst.
// - stats job: 2 to 5 long tasks (the analysing screen is built just as the
//   job starts), the longest usually 120-180 ms, at worst 573 ms. The limit
//   is 1,200 ms, 2.1 times the worst.
// With the parse forced onto the page's thread as well, the same laptop
// showed one long task of 1.4 s in the parse job (two runs, 1,372 and
// 1,463 ms), 2.3 times the parse limit. CI parses about four times faster:
// there such a task would be roughly 0.35 s, under the limit, so this check
// catches a parse on the page's thread on a machine like the laptop, not on
// CI's fastest machines.
const MAX_PARSE_LONG_TASK_MS = 600;
const MAX_STATS_LONG_TASK_MS = 1_200;

let site;
test.beforeAll(async () => { site = await startServer(); });
test.afterAll(async () => { site.server.close(); });

/** Polls until [locator] is visible (or [hidden]: gone); returns page time. */
async function when(page, locator, { hidden = false, timeout = 120_000 } = {}) {
  await expect(locator).toBeVisible({ visible: !hidden, timeout });
  return pageNow(page);
}

/**
 * Records, on the page's clock, when a picked file reaches the page and when
 * the page and the worker send each other a message. Only each message's
 * type is kept, never its content.
 */
async function recordWorkerJobs(page) {
  await page.addInitScript(() => {
    window.__picked = [];
    document.addEventListener('change', (e) => {
      if (e.target instanceof HTMLInputElement && e.target.type === 'file') {
        window.__picked.push(performance.now());
      }
    }, true);
    window.__jobs = [];
    const typeOf = (m) => {
      try {
        return typeof m === 'string' ? JSON.parse(m).t : m && m.t;
      } catch { return undefined; }
    };
    const Base = window.Worker;
    window.Worker = class extends Base {
      constructor(...args) {
        super(...args);
        // Added before the app sets onmessage, so it runs first: the time
        // is when the answer reaches the page, before the app handles it.
        this.addEventListener('message', (e) => {
          window.__jobs.push({ at: performance.now(), from: 'worker', t: typeOf(e.data) });
        });
      }
      postMessage(message, ...rest) {
        window.__jobs.push({ at: performance.now(), from: 'page', t: typeOf(message) });
        return super.postMessage(message, ...rest);
      }
    };
  });
}

/** The first [type] message from [from] at or after page time [after]. */
async function job(page, from, type, after) {
  const found = await page.evaluate(([f, t, a]) =>
    window.__jobs.find((j) => j.from === f && j.t === t && j.at >= a), [from, type, after]);
  expect(found, `no "${type}" message from the ${from}`).toBeTruthy();
  return found.at;
}

/**
 * The page's long tasks that overlap the window from [from] to [to] (page
 * times): also one that began before the window or ended after it, counted
 * with its whole duration.
 */
async function longTasks(page, from, to) {
  return page.evaluate(([a, b]) => {
    const tasks = window.__longTasks.filter((t) => t.start < b && t.start + t.duration > a);
    return {
      ms: Math.round(b - a),
      longTasks: tasks.length,
      longestTask: Math.round(Math.max(0, ...tasks.map((t) => t.duration))),
    };
  }, [from, to]);
}

test('100k messages: parsed in the worker, the page is never blocked', async ({ page }, info) => {
  // Made here, in a temporary folder that is deleted at the end.
  const path = writeChat(syntheticChat({ messages: 100_000, perDay: 100 }));
  try {
    await recordWorkerJobs(page);
    await instrument(page);
    await openApp(page, site.origin);

    await pickChat(page, path);
    const preparing = page.getByText(/نجهّز الملف…/).first();
    const parseStart = await when(page, preparing);
    const parseEnd = await when(page, preparing, { hidden: true });
    const parse = await mainThreadStats(page, parseStart, parseEnd);
    // The same window without its last 400 ms, when the setup screen is
    // built: only the worker is busy then, and the page just repaints the
    // progress in the button.
    const parsing = await mainThreadStats(page, parseStart, parseEnd - 400);

    // The worker's parse job: from the file reaching the page to the answer.
    const picked = await page.evaluate(() => window.__picked);
    expect(picked, 'the file reached the page once').toHaveLength(1);
    const parseJobEnd = await job(page, 'worker', 'inspected', picked[0]);
    // The page did ask the worker for it.
    expect(await job(page, 'page', 'inspect', picked[0])).toBeLessThan(parseJobEnd);
    const parseJob = await longTasks(page, picked[0], parseJobEnd);

    await fillSetupAndGo(page, { word: 'morning', period: 'كل المحادثة' });
    const analysing = page.getByText('نحلل محادثتكم…');
    const analyseStart = await when(page, analysing);
    const analyseEnd = await when(page, analysing, { hidden: true });
    const analyse = await mainThreadStats(page, analyseStart, analyseEnd);

    // The worker's stats job: from the page's request to the answer.
    const statsJobStart = await job(page, 'page', 'analyze', parseJobEnd);
    const statsJobEnd = await job(page, 'worker', 'result', statsJobStart);
    const statsJob = await longTasks(page, statsJobStart, statsJobEnd);

    const share = button(page, 'شارك في الستوري');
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
      parseJob,
      statsJob,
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

    // While the worker parses and computes, nothing keeps the page's thread
    // busy for long: the parse and the stats did not run there.
    expect(parseJob.longestTask).toBeLessThan(MAX_PARSE_LONG_TASK_MS);
    expect(statsJob.longestTask).toBeLessThan(MAX_STATS_LONG_TASK_MS);
    // The recorder itself works: the PNG export below is always a long task.
    expect(reveal.longestTask).toBeGreaterThan(0);

    // "Frozen" is also what a user sees: no new frame. At least one frame
    // per 100 ms while the file is prepared, for a machine that parses
    // slowly.
    expect(parse.frames).toBeGreaterThanOrEqual(Math.floor(report.parseMs / 100));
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
  } finally {
    rmSync(dirname(path), { recursive: true, force: true });
  }
});
