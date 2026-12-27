// Shared helpers for driving the running CEDAR app with a headless browser.
//
// Import these instead of re-deriving the connect/setInput/click/read boilerplate
// in every script. See README.md → "Driving inputs and reading output back" for a
// copy-paste recipe. All helpers run against the dockerized app at
// http://localhost:3838/ (override with CEDAR_URL).
//
//   import { launch, connect, setInput, click, clickNavTab, clickSubTab,
//            waitForSelector, readReactable, colIndex, sleep } from './lib.mjs';
import puppeteer from 'puppeteer-core';
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));

// The app's data directory (CEDAR_DATA_DIR), which holds the catalog store and
// archive (ISSUES I101): from the environment, else from ./.env.
export function cedarDataDir() {
  let dir = process.env.CEDAR_DATA_DIR;
  if (!dir && fs.existsSync('.env')) {
    const line = fs.readFileSync('.env', 'utf8').split('\n').filter(l => l.startsWith('CEDAR_DATA_DIR=')).pop();
    if (line) dir = line.slice('CEDAR_DATA_DIR='.length).trim().replace(/^["']|["']$/g, '');
  }
  if (!dir) throw new Error("Set CEDAR_DATA_DIR to the app's data directory, or run from the checkout that holds .env");
  return dir.replace(/^~(?=\/|$)/, process.env.HOME);
}

export const CHROME = process.env.CHROME_PATH ||
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
export const BASE = process.env.CEDAR_URL || 'http://localhost:3838/';

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Poll an in-page predicate until it returns truthy or we time out.
// `args` are forwarded to the predicate inside the page, the same way
// page.evaluate() forwards them — the predicate runs in the browser and cannot
// close over anything from this file.
export async function waitFor(page, fn, { timeout = 15000, interval = 250, args = [] } = {}) {
  const start = Date.now();
  while (Date.now() - start < timeout) {
    try { if (await page.evaluate(fn, ...args)) return true; } catch {}
    await sleep(interval);
  }
  return false;
}

// Reloads the APP performed on itself, not ones a test asked for.
//
// www/cedar-disconnect.js is a production feature: when the Shiny session drops
// it shows "CEDAR is restarting" and calls location.reload() every 10s until it
// reconnects. Good for users, ruinous for a test — the reload destroys the
// execution context under whatever page.evaluate() is in flight, and puppeteer
// reports "Execution context was destroyed, most likely because of a
// navigation" against the innocent step that happened to be running. Steps
// after it then fail as timeouts, because the reloaded page has none of the
// state they depend on.
//
// That is the whole of the long-standing "Headcount failure" and
// "Roadblocks/Retention timeouts": the R worker was OOM-killed part way through
// the tour. Every one of those suites passes on its own. So count app-initiated
// reloads and let callers turn a misleading error into the real one.
const RELOADS = new WeakMap();

// Reload count the app caused by itself (test navigations are not included).
export function appReloads(page) {
  const state = RELOADS.get(page);
  return state ? state.navigations - state.expected : 0;
}

// Tests call this before each deliberate navigation (connect() already does).
export function expectNavigation(page) {
  const state = RELOADS.get(page);
  if (state) state.expected += 1;
}

// Rewrite an error raised while the app was reloading itself. Returns the
// original error when no reload happened, so ordinary failures are untouched.
export function explainAppReload(page, error) {
  const reloads = appReloads(page);
  if (reloads <= 0) return error;
  return new Error(
    `the CEDAR app reloaded itself ${reloads}x mid-test — the Shiny session ` +
    `dropped and www/cedar-disconnect.js reloaded the page. This step is ` +
    `probably not at fault. Usual cause is the R worker being OOM-killed: ` +
    `check "docker inspect <container> --format '{{.State.OOMKilled}}'" and ` +
    `"docker stats". A full report tour grows the worker by ~1.3GB, so a ` +
    `small Docker VM (or a second CEDAR container running alongside) tips it ` +
    `over. Original error: ${error && error.message}`);
}

// Launch headless system Chrome and return { browser, page, jsErrors }.
// jsErrors accumulates any uncaught page errors — assert it's empty at the end.
export async function launch({ width = 1440, height = 1000 } = {}) {
  if (!fs.existsSync(CHROME)) {
    throw new Error(
      `E2E browser setup failed: Chrome was not found at ${CHROME}. ` +
      `Set CHROME_PATH to a Chrome or Chromium executable and retry.`);
  }

  let browser;
  try {
    browser = await puppeteer.launch({
      executablePath: CHROME, headless: true,
      args: ['--no-sandbox', '--disable-dev-shm-usage'],
    });
  } catch (e) {
    throw new Error(
      `E2E browser setup failed: could not launch Chrome at ${CHROME}. ` +
      `If this is running in a managed sandbox, allow GUI/browser launch and retry. ` +
      `The app was not exercised by this e2e suite. Original error: ${e.message}`);
  }
  const page = await browser.newPage();
  await page.setViewport({ width, height });
  const jsErrors = [];
  page.on('pageerror', (e) => jsErrors.push(String(e)));
  // Count main-frame document loads. connect() declares the ones a test
  // performs, so anything left over is the app reloading itself — see
  // explainAppReload(). Not 'framenavigated': it also fires for the
  // history.pushState the app uses on every tab switch, which is no reload.
  const state = { navigations: 0, expected: 0 };
  RELOADS.set(page, state);
  page.on('domcontentloaded', () => { state.navigations += 1; });
  return { browser, page, jsErrors };
}

// Navigate to ?tab=<tab> and wait for Shiny to actually connect. The FIRST
// connection runs global.R (heavy data load), so the default timeout is generous.
// We wait on Shiny.shinyapp.isConnected() — NOT on `tab=` in the URL: navigating
// straight to ?tab=<tab> puts the param there before Shiny connects, so the URL
// is a false signal here (it's only a real signal from the bare URL, which
// ui.R stamps with ?tab=home after connecting). After this returns, the active
// tab's outputs still need a beat to render — see the recipe.
// Pages that already carry the session-start watcher below (an init script
// runs again on every navigation, so one registration a page is enough).
const startWatched = new WeakSet();

export async function connect(page, opts = {}) {
  // Reject a URL string loudly. This signature destructures, so passing
  // `connect(page, 'http://localhost:3838/?tab=gen-ed')` used to leave `tab`
  // at its 'home' default — a string has no `.tab` — and every assertion
  // afterwards described the Home page while looking like a routing bug.
  if (typeof opts === 'string') {
    throw new Error(
      `connect() takes options, not a URL. Use connect(page, { tab: '<slug>' }). ` +
      `Received: ${opts}`);
  }
  const {
    tab = 'home', timeout = 180000, expect = null, settle = 2500,
    search = null,
  } = opts;

  const query = search == null ? `tab=${encodeURIComponent(tab)}` : String(search).replace(/^\?/, '');
  // Count the session's busy-to-idle cycles from the first moment of the
  // document, so "the server has run this session's start" can be waited for.
  if (!startWatched.has(page)) {
    startWatched.add(page);
    await page.evaluateOnNewDocument(() => {
      window.__cedarStartCycles = 0;
      // Every busy state begun, so runAndWait() can tell the server has
      // started on a click (ISSUES I106).
      window.__cedarBusyStarts = 0;
      // Milliseconds from the navigation: the websocket open, the server's
      // first sign of work, and the end of the first cycle.
      window.__cedarStart = { connected: null, busy: null, started: null };
      const connecting = setInterval(() => {
        const app = window.Shiny && window.Shiny.shinyapp;
        if (app && app.isConnected && app.isConnected()) {
          window.__cedarStart.connected = performance.now();
          clearInterval(connecting);
        }
      }, 10);
      const watch = () => {
        const root = document.documentElement;
        let busy = root.classList.contains('shiny-busy');
        new MutationObserver(() => {
          const now = root.classList.contains('shiny-busy');
          const at = window.__cedarStart;
          if (!busy && now) window.__cedarBusyStarts += 1;
          if (!busy && now && at.busy === null) at.busy = performance.now();
          if (busy && !now) {
            window.__cedarStartCycles += 1;
            if (at.started === null) at.started = performance.now();
          }
          busy = now;
        }).observe(root, { attributes: true, attributeFilter: ['class'] });
      };
      if (document.documentElement) watch();
      else new MutationObserver((_, self) => {
        if (document.documentElement) { self.disconnect(); watch(); }
      }).observe(document, { childList: true });
    });
  }
  expectNavigation(page); // Declared, so it is not counted as an app self-reload.
  await page.goto(`${BASE}?${query}`, { waitUntil: 'domcontentloaded', timeout: 60000 });
  const ok = await waitFor(page,
    () => !!(window.Shiny && Shiny.shinyapp &&
             typeof Shiny.shinyapp.isConnected === 'function' && Shiny.shinyapp.isConnected()),
    { timeout, interval: 500 });
  if (!ok) throw new Error('Shiny did not connect within timeout');

  // Settle properly, not on a timer. isConnected() goes true well before the
  // landing tab has finished its first reactive flush, and inputs set during
  // that window are overwritten when the app's own initialisation lands — the
  // symptom is a selectize that still reads "Type to search..." after setInput,
  // and a page stuck on its empty state while the toast says the analysis ran.
  //
  // A quiet page is not a started session. A process compiles the server
  // function as its second session starts, and the page shows no busy state
  // until that is done: measured 2026-11-25, the session after the warm-up
  // connected at 0.5 s, went busy at 3.7 s and had its course picker's choices
  // at 5.7 s, so "connected, then quiet for 600 ms" passed at 3.6 s and the
  // picker's set-up emptied a course the test had already set (ISSUES I85).
  // Wait for the first busy-to-idle cycle, which is the server running the
  // session's start; then the floor, because Shiny reports idle between flushes.
  const started = await waitFor(page, () => window.__cedarStartCycles > 0, { timeout, interval: 100 });
  if (!started) {
    throw new Error(
      `connect({ tab: '${tab}' }): Shiny connected but the session never finished ` +
      `starting within ${timeout}ms (no busy-to-idle cycle seen).`);
  }
  await sleep(settle);
  await waitForIdle(page, { timeout: 120000 }).catch(() => {});

  // Verify the tab actually activated. Without this a bad slug, a routing
  // regression, or a too-short settle all present as "everything is on Home"
  // and the caller happily asserts against the wrong page.
  const active = await activeTab(page);
  if (tab !== 'home' && active === 'Home') {
    throw new Error(
      `connect({ tab: '${tab}' }) landed on Home. Either the slug is wrong ` +
      `(see CEDAR_TAB_SLUGS in R/trunk/url-state.R) or the tab needs a longer ` +
      `settle: connect(page, { tab: '${tab}', settle: 6000 }).`);
  }
  if (expect && active !== expect) {
    throw new Error(`expected to land on "${expect}" but active tab is "${active}"`);
  }
  return active;
}

// The label of the currently active top-level nav tab, or '(none)'.
// How the session's start went, as connect() watched it, in seconds from the
// navigation: `connected` (the websocket is open), `busy` (the server's first
// sign of work) and `started` (the end of the first busy-to-idle cycle, which
// is what a reader waits for before anything they do can be answered). The
// stretch from connected to busy is the server not yet running the session at
// all: on a process still compiling its server function it was 3 seconds
// against a tenth of one.
export function sessionStart(page) {
  return page.evaluate(() => {
    const at = window.__cedarStart;
    const s = (ms) => (ms === null ? null : ms / 1000);
    return { connected: s(at.connected), busy: s(at.busy), started: s(at.started) };
  });
}

// ── What a start took last time ──────────────────────────────────────────────
// fresh-start prints each session's whole start and holds none of it: sessions
// of one process differ by a second and a half among themselves. What it can
// do is put the numbers beside the last run on other code, so a start that got
// slower is on the screen while the change is still in hand, and not first
// seen by a reader after a deploy (ISSUES I81).
//
// A record is one run: { at, code, started: [...], began: [...] }, seconds per
// session. `code` is the checkout's commit, with "+changes" when the tree had
// uncommitted edits. The app runs the checkout's code only when its image was
// rebuilt from it or the checkout is mounted, which a record cannot know: it
// says what was checked out.

// One history for every worktree of a checkout, beside the main checkout's
// suites; CEDAR_START_HISTORY names another file.
export function startHistoryFile() {
  if (process.env.CEDAR_START_HISTORY) return process.env.CEDAR_START_HISTORY;
  const common = execFileSync('git', ['rev-parse', '--path-format=absolute', '--git-common-dir'],
    { cwd: HERE, encoding: 'utf8' }).trim();
  return path.join(path.dirname(common), 'tests', 'e2e', '.fresh-start-history.jsonl');
}

export function checkedOutCode() {
  const git = (...args) => execFileSync('git', args, { cwd: HERE, encoding: 'utf8' }).trim();
  return git('rev-parse', '--short', 'HEAD') + (git('status', '--porcelain') ? '+changes' : '');
}

export function readStartHistory(file) {
  if (!fs.existsSync(file)) return [];
  return fs.readFileSync(file, 'utf8').split('\n').filter((line) => line.trim()).map((line, i) => {
    let record = null;
    try { record = JSON.parse(line); } catch { /* said below */ }
    if (!record || typeof record.code !== 'string' || typeof record.at !== 'string' ||
        !Array.isArray(record.started)) {
      throw new Error(`${file} line ${i + 1} is not a record of a run: delete the line, or the file`);
    }
    return record;
  });
}

export function recordStarts(file, record) {
  fs.appendFileSync(file, JSON.stringify(record) + '\n');
}

// The latest run on code other than `code` that timed as many sessions; null
// when there is none.
export function lastRunOnOtherCode(history, code, sessions) {
  const others = history.filter((r) => r.code !== code && r.started.length === sessions);
  return others.length ? others[others.length - 1] : null;
}

// The lines fresh-start prints under its sessions. `before` is a record or null.
export function compareStarts(now, before) {
  const secs = (xs) => xs.map((x) => x.toFixed(1)).join(' ');
  const median = (xs) => {
    const s = [...xs].sort((a, b) => a - b);
    return (s[Math.floor((s.length - 1) / 2)] + s[Math.ceil((s.length - 1) / 2)]) / 2;
  };
  const signed = (x) => `${x >= 0 ? '+' : '-'}${Math.abs(x).toFixed(1)} s`;
  const lines = [`whole start, sessions 1 to ${now.started.length}: ${secs(now.started)} s  (${now.code})`];
  if (!before) return [...lines, 'no run on other code is recorded yet, so there is nothing to put beside it'];
  lines.push(`the last run on other code:   ${secs(before.started)} s  (${before.code}, ${before.at.slice(0, 10)})`);
  lines.push(`since then: first session ${signed(now.started[0] - before.started[0])}, ` +
    `second ${signed(now.started[1] - before.started[1])}, ` +
    `the later ones ${signed(median(now.started.slice(2)) - median(before.started.slice(2)))} at the median`);
  lines.push('printed, not held: sessions of one process differ by a second and a half among themselves');
  return lines;
}

export function activeTab(page) {
  return page.evaluate(() => {
    const a = [...document.querySelectorAll('.navbar a')]
      .find((x) => x.getAttribute('aria-selected') === 'true');
    return a ? a.textContent.trim() : '(none)';
  });
}

// ── One definition of "visible" ──────────────────────────────────────────────
//
// `el.offsetParent !== null` is the classic test and it is WRONG here: it also
// returns null for anything inside a position:fixed or sticky ancestor, which in
// bslib includes the sub-tab bars. Using it silently filtered out every sub-tab
// on Course Dynamics, so clickSubTab() reported "Visible sub-tabs: (none)" on a
// page that plainly showed seven of them — and that is why several tests grew
// their own hand-rolled tab clickers instead of calling the helper.
//
// Element.checkVisibility() is the real answer (Chrome 105+); the rect check is
// the fallback. This string is injected into page.evaluate bodies because those
// run in the browser and cannot close over anything in this file.
const VIS = `const __vis = (el) => el && (el.checkVisibility
  ? el.checkVisibility({ checkOpacity: true, checkVisibilityCSS: true })
  : !!(el.offsetWidth || el.offsetHeight || el.getClientRects().length));`;

// Every tab's markup is in the DOM at once, including tabs you are not on.
// These scope a query to the ACTIVE tab pane so a hidden tab's element cannot
// masquerade as the one you are looking at — the reason clicking the first
// button labelled "Run" hits whichever tab happened to define one first.
export function activeText(page) {
  return page.evaluate(new Function(`${VIS}
    const pane = [...document.querySelectorAll('.tab-pane.active')].find(__vis);
    return (pane || document.body).innerText;`));
}

export function queryActive(page, sel) {
  return page.evaluate(new Function('s', `${VIS}
    const pane = [...document.querySelectorAll('.tab-pane.active')].find(__vis) || document.body;
    return [...pane.querySelectorAll(s)].filter(__vis).map((n) => n.textContent.trim());`), sel);
}

// Set a Shiny input. `id` is the FULL input id including any module namespace,
// e.g. 'enrl_dept' (top level) or 'pathways-population-dept_code' (nested module).
// priority:'event' forces the input to fire even if the value is unchanged.
export function setInput(page, id, value, { priority = 'event' } = {}) {
  return page.evaluate((i, v, p) => window.Shiny.setInputValue(i, v, { priority: p }),
    id, value, priority);
}

// Click any element by DOM id — typically an actionButton (e.g. 'enrl_button',
// 'pathways-population-build_btn').
// A run button waits for its inputs (cedar_requires()) and is enabled a moment
// after they are set, so a click waits for the element to be enabled, as a
// reader has to. One that never enables is an error, never a silent no-op.
// Returns how many busy states the page had begun at the moment of the click
// (read in the same step as the click, so none can fall between), or
// undefined on a page connect() did not open.
export async function click(page, id) {
  const deadline = Date.now() + 15000;
  for (;;) {
    const state = await page.evaluate((i) => {
      const el = document.getElementById(i);
      if (!el) return 'missing';
      if (el.disabled) return 'disabled';
      const starts = window.__cedarBusyStarts;
      el.click();
      return { starts };
    }, id);
    if (state && typeof state === 'object') return state.starts;
    if (state === 'missing') throw new Error(`no element #${id}`);
    if (Date.now() > deadline) throw new Error(`#${id} stayed disabled: its inputs were never filled`);
    await new Promise((r) => setTimeout(r, 100));
  }
}

// Click a TOP-LEVEL nav tab by its page_navbar value (e.g. 'Pathways', 'Open Seats').
export function clickNavTab(page, name) {
  return page.evaluate((n) => {
    const el = document.querySelector(`.navbar [data-value="${n}"]`);
    if (!el) throw new Error(`no top-nav link for ${n}`);
    el.click();
  }, name);
}

// Click a SUB-TAB (a navset_tab/tabsetPanel inside a module) by its visible text,
// e.g. 'Major Changes', 'Course Timing'. Sub-tab outputs are suspendWhenHidden by
// default, so they don't compute until you switch to them — that's what makes an
// auto-running tab actually run.
export function clickSubTab(page, text) {
  return page.evaluate(new Function('t', `${VIS}
    // Restrict to visible links: hidden tabs keep their sub-tab markup in the
    // DOM, so an unfiltered search can click a sub-tab on a tab you are not on.
    const links = [...document.querySelectorAll('a.nav-link, .nav-tabs a, .nav-pills a')]
      .filter(__vis)
      .filter((a) => !a.closest('.navbar'));   // top-level nav is not a sub-tab
    const link = links.find((a) => a.textContent.trim() === t);
    if (!link) {
      const avail = links.map((a) => a.textContent.trim()).filter(Boolean).join(', ');
      throw new Error('no VISIBLE sub-tab "' + t + '". Visible sub-tabs: ' + (avail || '(none)'));
    }
    link.click();`), text);
}

// ── Waiting for Shiny, properly ──────────────────────────────────────────────
//
// Read this before adding another sleep().
//
// Shiny tells you when it is working: <html> carries `shiny-busy` while a
// reactive flush is in flight, and each output carries `recalculating` while its
// own value is being recomputed. Polling those is the only reliable "is it done"
// signal. Everything else we tried is a guess:
//
//   sleep(N)                  races the app; N is tuned to one machine.
//   wait for non-empty text   passes INSTANTLY on the previous run's output,
//                             which is how a stale scope bar read "629 students
//                             analyzed" for a run that produced 401.
//
// ONE TRAP, and it is the reason this needs a helper rather than a one-liner:
// outputs on hidden tabs are suspended, and a suspended output keeps its
// `recalculating` class indefinitely. Counting every .recalculating in the DOM
// therefore never reaches zero on any page with an unopened sub-tab. Only
// VISIBLE recalculating outputs count.

// Wait until Shiny has been idle for `quiet` ms and no loading overlay still
// covers the page. Use after any click/setInput that triggers work, instead of
// guessing a sleep. An overlay closes a moment after the server is quiet
// (shiny-modules.md, "How a page loads"); one that has finished lets clicks
// through as it fades, so only one still blocking is waited for.
export async function waitForIdle(page, { timeout = 180000, quiet = 600 } = {}) {
  const start = Date.now();
  let quietSince = null;
  let last = null;

  while (Date.now() - start < timeout) {
    last = await page.evaluate(new Function(`${VIS}
      return {
        busy: document.documentElement.classList.contains('shiny-busy'),
        // Visible only — a suspended output on a hidden tab recalculates forever.
        pending: [...document.querySelectorAll('.recalculating')]
          .filter(__vis).map((el) => el.id || el.className).slice(0, 5),
        covering: [...document.querySelectorAll('.dash-loader-overlay')]
          .filter((o) => o.style.display !== 'none' && o.style.pointerEvents !== 'none' && __vis(o))
          .map((o) => o.id).slice(0, 3),
      };`));

    if (!last.busy && last.pending.length === 0 && last.covering.length === 0) {
      if (quietSince === null) quietSince = Date.now();
      if (Date.now() - quietSince >= quiet) return true;
    } else {
      quietSince = null;
    }
    await sleep(200);
  }

  throw new Error(
    `Shiny still busy after ${timeout}ms ` +
    `(shiny-busy=${last && last.busy}, pending: ${(last && last.pending.join(', ')) || 'none'}, ` +
    `overlay up: ${(last && last.covering.join(', ')) || 'none'})`);
}

// Click a button and wait for the work it starts to finish. This is the
// standard way to run an analysis in a test.
//
// A quiet page is not an answered click. R answers one request at a time, so
// a click made while it works for another session, or on a result the app
// builds ahead after a start (cedar_preload_shared_results()), is not begun
// until that work ends: up to 23 seconds measured on this app, with the page
// quiet all along. Waiting a beat and then for idle returned before the server
// had read the click, and the test read the page as it was before: no report
// tabs, a subtab not yet switched (ISSUES I106). So this waits for a busy
// state begun after the click, then for idle. Every button here runs an
// observer on the server, and one that never makes the page busy is an error.
export async function runAndWait(page, buttonId, opts = {}) {
  const before = await click(page, buttonId);
  if (typeof before !== 'number') {
    throw new Error(`runAndWait('${buttonId}') needs a page opened with connect(), ` +
      'which counts the busy states it waits for.');
  }
  const timeout = opts.timeout ?? 180000;
  const answered = await waitFor(page, (n) => window.__cedarBusyStarts > n,
    { timeout, interval: 100, args: [before] });
  if (!answered) {
    throw new Error(`#${buttonId} was clicked but the server never started on it ` +
      `within ${timeout}ms (no busy state after the click).`);
  }
  await waitForIdle(page, opts);
}

// Open a sub-tab and wait until its pane is actually visible AND its outputs
// have finished. clickSubTab() alone only fires the click: the pane is still
// display:none for a moment, its outputs are still suspended, and innerText on a
// hidden element returns '' — which reads exactly like "the tab rendered nothing".
export async function openSubTab(page, text, opts = {}) {
  await clickSubTab(page, text);

  const shown = await waitFor(page, new Function('t', `${VIS}
    // Visible links only, as clickSubTab() chose: two pages can name a
    // sub-tab the same, and the hidden page's link may come first in the DOM.
    const links = [...document.querySelectorAll('a.nav-link, .nav-tabs a, .nav-pills a')]
      .filter(__vis)
      .filter((a) => !a.closest('.navbar'));
    const link = links.find((a) => a.textContent.trim() === t);
    if (!link) return false;
    const sel = link.getAttribute('data-bs-target') || link.getAttribute('href');
    if (!sel || !sel.startsWith('#')) return __vis(link);
    return __vis(document.querySelector(sel));`),
    { timeout: opts.timeout ?? 60000, args: [text] });

  if (!shown) throw new Error(`sub-tab "${text}" never became visible`);
  await waitForIdle(page, opts);
}

// Assert that every id exists in the DOM, naming near-misses when one does not.
// A test that drives a renamed id otherwise fails as a timeout, which reads like
// a broken feature rather than a stale selector.
export async function requireIds(page, ids) {
  const missing = await page.evaluate((wanted) => {
    const all = [...document.querySelectorAll('[id]')].map((e) => e.id);
    return wanted
      .filter((id) => !document.getElementById(id))
      .map((id) => {
        const stem = id.split('-').pop().split('_').slice(0, 2).join('_');
        const near = all.filter((a) => a.includes(stem)).slice(0, 4);
        return { id, near };
      });
  }, ids);

  if (missing.length > 0) {
    throw new Error('missing element id(s):\n' + missing
      .map((m) => `  #${m.id}${m.near.length ? `  — did you mean: ${m.near.join(', ')}` : ''}`)
      .join('\n'));
  }
}

// Wait for a CSS selector to appear (and, by default, be non-empty).
export function waitForSelector(page, sel, { timeout = 60000, nonEmpty = true } = {}) {
  return waitFor(page, (s, ne) => {
    const el = document.querySelector(s);
    if (!el) return false;
    return ne ? el.innerText.trim().length > 0 : true;
  }, { timeout, args: [sel, nonEmpty] }).then((ok) => {
    if (!ok) throw new Error(`selector "${sel}" did not appear within ${timeout}ms`);
  });
}

// Read a reactable's header labels and the first `limit` data rows from #<outputId>.
// Returns { headers: string[], rows: string[][] }. NOTE: header text often comes
// back UPPERCASED by CSS (innerText reflects text-transform) — match columns with
// colIndex() below, which is case-insensitive. A label set on two lines
// ("Seats" over "(day 1)") reads as one: "Seats (day 1)".
export function readReactable(page, outputId, { limit = 30 } = {}) {
  return page.evaluate((id, lim) => {
    const root = document.getElementById(id);
    if (!root) return { error: `no #${id}` };
    // A table under a chart sits in a closed fold, where innerText reads
    // every cell as empty though the rows are there (I127). Open each closed
    // fold around it while reading, and close it again, so the page is left
    // as the reader would find it.
    const opened = [];
    for (let d = root.closest('details'); d; d = d.parentElement?.closest('details')) {
      if (!d.open) { d.open = true; opened.push(d); }
    }
    try {
      // Column headers only: a heading over a group of columns is not a column,
      // and counting it would shift every index (see COLUMN_HEADER below).
      const headers = [...root.querySelectorAll('.rt-th:not(.rt-th-group):not(.rt-th-group-none)')]
        .map((h) => h.innerText.replace(/\s+/g, ' ').trim()).filter(Boolean);
      const rows = [...root.querySelectorAll('.rt-tbody .rt-tr')].slice(0, lim)
        .map((tr) => [...tr.querySelectorAll('.rt-td')].map((td) => td.innerText.trim()));
      return { headers, rows };
    } finally {
      opened.forEach((d) => { d.open = false; });
    }
  }, outputId, limit);
}

// Every Shiny output under a module's namespace that is showing an error, as
// "id: message". An output that errors draws nothing and says so only in its
// own box, which a check reading the chart beside it never sees: every page
// suite ends by asserting this list is empty.
// The tint of a table's grouped columns (www/cedar-table-bands.js), as the
// browser computed it: each group heading's background, and for every column
// the group heading over it (-1 for none) with the background of its header
// and of its first row's cell. Colours, never classes: a rule with no colour
// behind it would show nothing. A background of none is 'rgba(0, 0, 0, 0)'.
export const NO_TINT = 'rgba(0, 0, 0, 0)';
export function readBands(page, outputId) {
  return page.evaluate((id) => {
    const root = document.getElementById(id);
    const groupRow = root ? [...root.querySelectorAll('.rt-thead > .rt-tr-group-header > .rt-th')] : [];
    if (!groupRow.length) return null;
    // In a closed fold a heading's innerText reads empty (I127): open each
    // closed fold around the table while reading, as readReactable() does.
    const opened = [];
    for (let d = root.closest('details'); d; d = d.parentElement?.closest('details')) {
      if (!d.open) { d.open = true; opened.push(d); }
    }
    try {
      const tint = (el) => getComputedStyle(el).backgroundColor;
      const part = [];
      const groups = [];
      groupRow.forEach((g) => {
        const grouped = g.classList.contains('rt-th-group');
        if (grouped) groups.push({ name: g.innerText.replace(/\s+/g, ' ').trim(), tint: tint(g) });
        const span = parseInt(g.getAttribute('aria-colspan') || '1', 10) || 1;
        for (let k = 0; k < span; k++) part.push(grouped ? groups.length - 1 : -1);
      });
      const headers = [...root.querySelectorAll('.rt-thead > .rt-tr-header > .rt-th')].map(tint);
      const row = root.querySelector('.rt-tbody .rt-tr');
      const cells = row ? [...row.querySelectorAll(':scope > .rt-td')].map(tint) : [];
      return { groups, columns: part.map((g, i) => ({ group: g, header: headers[i] ?? null, cell: cells[i] ?? null })) };
    } finally {
      opened.forEach((d) => { d.open = false; });
    }
  }, outputId);
}

// What a reader sees of readBands(): every grouped column tinted from its
// heading to its row, a group's columns alike, a column outside every group
// plain, and two groups side by side in two strengths. Returns the first thing
// that is not so, or '' when it all holds.
export function bandsFault(bands) {
  if (!bands || !bands.groups.length) return 'the table has no group heading';
  const cols = bands.columns;
  if (cols.some((c) => c.header === null || c.cell === null)) return 'a column has no header or no cell';
  const plain = cols.filter((c) => c.group < 0);
  const plainHeader = plain.length ? plain[0].header : null;
  if (plain.some((c) => c.cell !== NO_TINT)) return 'a column outside every group is tinted';
  if (plain.some((c) => c.header !== plainHeader)) return 'the columns outside every group differ in their headers';
  for (let g = 0; g < bands.groups.length; g++) {
    const mine = cols.filter((c) => c.group === g);
    const name = bands.groups[g].name;
    if (bands.groups[g].tint === NO_TINT) return `the heading "${name}" is not tinted`;
    if (mine.some((c) => c.cell === NO_TINT)) return `a cell under "${name}" is not tinted`;
    if (mine.some((c) => c.cell !== mine[0].cell || c.header !== mine[0].header)) return `the columns under "${name}" are not one block`;
    if (plainHeader !== null && mine[0].header === plainHeader) return `the column headers under "${name}" are not set apart`;
  }
  for (let i = 1; i < cols.length; i++) {
    const a = cols[i - 1], b = cols[i];
    if (a.group >= 0 && b.group >= 0 && a.group !== b.group && (a.cell === b.cell || a.header === b.header)) {
      return `"${bands.groups[a.group].name}" and "${bands.groups[b.group].name}" sit side by side in one tint`;
    }
  }
  return '';
}

export function outputsInError(page, ns) {
  return page.evaluate((prefix) => [...document.querySelectorAll(`[id^="${prefix}"].shiny-output-error`)]
    .filter((el) => !el.classList.contains('shiny-output-error-shiny.silent.error'))
    .map((el) => `${el.id.slice(prefix.length)}: ${el.innerText.trim().slice(0, 100)}`), ns);
}

// A reactable's column header cells, leaving out the headings over groups of
// columns, so a header's position is its cells' position in a row.
// A chart's one figure: the card beside it (cedar_takeaway_card()), as it
// reads, where it stands and how tall, with the chart's own box to set it
// against. `parts` are what the figure is made of: each value, its label, and
// its key's class and colour (the line it is read from).
export function readTakeaways(page, cardsId, plotId) {
  return page.evaluate((cid, pid) => {
    const plot = document.getElementById(pid)?.getBoundingClientRect();
    return [...document.querySelectorAll(`#${cid} .takeaway-card`)].map((c) => {
      const box = c.getBoundingClientRect();
      return {
        term: c.querySelector('.card-eyebrow')?.textContent.trim(),
        figure: c.querySelector('.stat-num')?.firstChild?.textContent.trim(),
        unit: c.querySelector('.stat-unit')?.textContent.trim() || null,
        reading: c.querySelector(':scope > .stat-lbl')?.textContent.trim(),
        // How far chance alone could move a gap (rate_gap_chance_words()), or null.
        chance: c.querySelector(':scope > .stat-compare')?.textContent.trim() || null,
        parts: [...c.querySelectorAll('.takeaway-part-value')].map((v) => ({
          value: v.textContent.trim(), label: v.nextElementSibling?.textContent.trim(),
          key: v.previousElementSibling?.className || '',
          color: v.previousElementSibling ? getComputedStyle(v.previousElementSibling).backgroundColor : '' })),
        text: c.innerText, height: box.height, right: box.right, top: box.top,
        beside: plot?.height, plotLeft: plot?.left, plotTop: plot?.top };
    });
  }, cardsId, plotId);
}
// What a card must never word: the chart beside it draws the trend.
// A legend name that ends in a trend verdict, as every line's did until
// 2026-12-16: a chart names its lines and nothing more.
export const LEGEND_TREND_WORD = / \u00b7 (rising|falling|steady|up and down|no clear trend|too few terms to judge)$/;
export const TREND_WORDS = /rising|falling|steady|up and down|widening|narrowing|no clear trend|too few terms|from /i;

export const COLUMN_HEADER = '.rt-thead .rt-th:not(.rt-th-group):not(.rt-th-group-none)';

// Case-insensitive column lookup for the headers returned by readReactable().
export function colIndex(headers, name) {
  return headers.map((h) => h.toLowerCase()).indexOf(name.toLowerCase());
}
