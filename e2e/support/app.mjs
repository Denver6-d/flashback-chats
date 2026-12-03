// Drives the built Flutter website through its accessibility tree: the app
// draws on a canvas, and Flutter mirrors every button and text as DOM nodes
// once semantics are switched on. The site is Arabic for everyone, so the
// helpers look for the Arabic words (the browser here asks for English).
import { expect } from '@playwright/test';

/**
 * Records, from the very first request: every request (with the time it was
 * made), Content-Security-Policy violations, main-thread long tasks and the
 * gaps between animation frames.
 */
export async function instrument(page) {
  const requests = [];
  page.on('request', (r) => requests.push({ url: r.url(), at: Date.now() }));
  const failures = [];
  page.on('response', (r) => {
    if (r.status() >= 400) failures.push(`${r.status()} ${r.url()}`);
  });
  const consoleErrors = [];
  page.on('console', (m) => {
    if (m.type() === 'error') consoleErrors.push(m.text());
  });
  page.on('pageerror', (e) => consoleErrors.push(`pageerror: ${e.message}`));
  await page.addInitScript(() => {
    window.__csp = [];
    document.addEventListener('securitypolicyviolation', (e) =>
      window.__csp.push(`${e.violatedDirective} ${e.blockedURI}`));
    window.__longTasks = [];
    try {
      new PerformanceObserver((list) => {
        for (const entry of list.getEntries()) {
          window.__longTasks.push({ start: entry.startTime, duration: entry.duration });
        }
      }).observe({ type: 'longtask', buffered: true });
    } catch { /* not supported */ }
    window.__frames = [];
    const tick = (t) => { window.__frames.push(t); requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  });
  return { requests, failures, consoleErrors };
}

/** Opens the site and switches Flutter's semantics on. */
export async function openApp(page, origin) {
  await page.goto(origin + '/');
  // The placeholder appears once the engine runs; clicking it turns the
  // accessibility tree on.
  await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60_000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
  await expect(button(page, /واتساب/)).toBeVisible();
}

/** A button by its accessible name: a plain string matches exactly (so
 * «هو» is not a part of another word), a RegExp matches as written. */
export function button(page, name, nth = 0) {
  const exact = typeof name === 'string';
  return page.getByRole('button', { name, exact }).nth(nth);
}

/** Taps a button once it has stopped moving: screens slide in, and a tap
 * during the transition would land beside the button. */
export async function tap(page, name, nth = 0) {
  const target = button(page, name, nth);
  await expect(target).toBeVisible();
  let last = null;
  for (let i = 0; i < 50; i++) {
    const box = await target.boundingBox();
    if (box && last && Math.abs(box.x - last.x) < 0.5 && Math.abs(box.y - last.y) < 0.5) break;
    last = box;
    await page.waitForTimeout(100);
  }
  await target.click();
}

/** Opens the WhatsApp guide and picks [path] in the browser's file chooser. */
export async function pickChat(page, path) {
  await tap(page, /واتساب/);
  await expect(button(page, 'اختر الملف')).toBeVisible();
  const chooser = page.waitForEvent('filechooser');
  await tap(page, 'اختر الملف');
  const fileChooser = await chooser;
  expect(fileChooser.isMultiple()).toBe(false);
  const pickedAt = Date.now();
  await fileChooser.setFiles(path);
  return pickedAt;
}

/** Setup: he for the first person, she for the second, optionally a
 * period and a word, then go. */
export async function fillSetupAndGo(page, { word, period } = {}) {
  await expect(page.getByText('قبل أن نبدأ')).toBeVisible({ timeout: 120_000 });
  await tap(page, 'هو', 0);
  await tap(page, 'هي', 1);
  if (period) await tap(page, period);
  if (word) {
    // Typed like a person: fill() sets the text in the same instant as the
    // focus, before Flutter has attached to the field, and it can be lost.
    const field = page.getByRole('textbox').last();
    await field.click();
    await expect(field).toBeFocused();
    await page.keyboard.type(word);
    await expect(field).toHaveValue(word);
  }
  await tap(page, 'اصنع فلاش باك');
}

/** Waits for the result card and for the share button to be enabled. */
export async function waitForCard(page) {
  const share = button(page, 'شارك في الستوري');
  await expect(share).toBeVisible({ timeout: 120_000 });
  await expect(share).not.toHaveAttribute('aria-disabled', 'true', { timeout: 30_000 });
  return share;
}

/** Main-thread long tasks and frame gaps between two page times (ms). */
export async function mainThreadStats(page, from = 0, to = Infinity) {
  return page.evaluate(([a, b]) => {
    const tasks = window.__longTasks.filter((t) => t.start >= a && t.start <= b);
    const frames = window.__frames.filter((t) => t >= a && t <= b);
    let maxGap = 0;
    for (let i = 1; i < frames.length; i++) maxGap = Math.max(maxGap, frames[i] - frames[i - 1]);
    return {
      longTasks: tasks.length,
      longestTask: Math.round(Math.max(0, ...tasks.map((t) => t.duration))),
      frames: frames.length,
      longestFrameGap: Math.round(maxGap),
    };
  }, [from, to === Infinity ? Number.MAX_VALUE : to]);
}

export const pageNow = (page) => page.evaluate(() => performance.now());
