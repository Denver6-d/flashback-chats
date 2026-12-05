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

// How many frames are drawn says little: it depends on how fast the machine
// parses, and Chrome sometimes skips frames under load while the page's
// code is not even running. Long tasks are the direct signal that the page's
// thread was busy.
//
// Parse job: the share of the window in which the page's thread was busy
// (long-task time inside the window, divided by the window's length). A
// fixed limit in milliseconds cannot work on every machine: CI parses the
// whole chat in about 0.35 s, less than a normal long task on a slow laptop.
// A share does not depend on the machine's speed: if the parse runs in the
// worker, the page is busy for only a small part of the window; if it runs
// on the page's thread, the page is busy for most of it.
//
// Measured, Dec 2026 (share of the parse window the page was busy):
// - parse in the worker (as shipped): CI 0 (no long task at all); a Windows
//   laptop, 20 runs: usually 0.06-0.11, 0.20 in one run where the whole
//   machine was slow (the parse took 5.1 s instead of about 1.8 s).
// - parse forced onto the page's thread as well (a temporary change, never
//   shipped): CI 0.68, the laptop 0.87-0.89.
// The limit, 0.33, is half of CI's 0.68: a parse on the page fails on CI
// with twice the margin, and on the laptop with more. The laptop's usual
// runs stay a third of the way to it; its slowest one reached 0.20.
const MAX_PARSE_BLOCKED = 0.33;
// And no single task may block the page for long during the parse, whatever
// the share: a safety net for a freeze in a long window.
const MAX_PARSE_LONG_TASK_MS = 1_200;
// Stats job: the longest long task. Measured on the laptop, 40 runs: 2 to 5
// long tasks (the analysing screen is built just as the job starts), the
// longest usually 120-180 ms, at worst 573 ms. The limit is 1,200 ms, 2.1
// times the worst.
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
 * times). [longestTask] counts a task's whole duration, also when it began
 * before the window or ended after it. [blocked] is the share of the window
 * itself that long tasks covered (0 to 1).
 */
async function longTasks(page, from, to) {
  return page.evaluate(([a, b]) => {
    const tasks = window.__longTasks.filter((t) => t.start < b && t.start + t.duration > a);
    let busy = 0;
    for (const t of tasks) busy += Math.min(b, t.start + t.duration) - Math.max(a, t.start);
    return {
      ms: Math.round(b - a),
      longTasks: tasks.length,
      longestTask: Math.round(Math.max(0, ...tasks.map((t) => t.duration))),
      blockedMs: Math.round(busy),
      blocked: Math.round((busy / (b - a)) * 1000) / 1000,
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

    // While the worker parses and computes, the page's thread stays mostly
    // free: the parse and the stats did not run there.
    expect(parseJob.blocked).toBeLessThan(MAX_PARSE_BLOCKED);
    expect(parseJob.longestTask).toBeLessThan(MAX_PARSE_LONG_TASK_MS);
    expect(statsJob.longestTask).toBeLessThan(MAX_STATS_LONG_TASK_MS);
    // The recorder itself works: the PNG export below is always a long task.
    expect(reveal.longestTask).toBeGreaterThan(0);

    // "Frozen" is also what a user sees: no new frame. At least one frame
    // per 100 ms while the file is prepared, for a machine that parses
    // slowly.
    expect(parse.frames).toBeGreaterThanOrEqual(Math.floor(report.parseMs / 100));
    expect(parsing.longestFrameGap).toBeLessThan(400);
    // Including the setup screen's first frame. CI is the reference for this
    // limit (about 130 ms there). A slow machine can go over it now and
    // then: on a Windows laptop, 2 runs in 40 had a 611 and a 630 ms gap.
    // Both were slow runs, with a long task of 507 and 620 ms on the page.
    expect(parse.longestFrameGap).toBeLessThan(600);
    // Same on the analysing screen, which shows for at least 3 seconds.
    // CI is the reference for this limit (100-167 ms there). A slow machine
    // can go over it now and then: on a Windows laptop, 2 runs in 40 had a
    // 621 and a 688 ms gap, each one task on the page after the stats result
    // was back, while the card is being prepared.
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
