// Every page loads the same way (docs/developers/shiny-modules.md, "How a page
// loads"; cedar_loading_overlay() in R/modules/ui-helpers.R).
//
// Asserts, page by page on the navigation bar, from the moment it is opened
// until it settles: no chart frame is ever on screen empty unless the page's
// overlay covers it, so a page is either grayed while it draws or shows what
// it has (a page waiting for a choice shows its prompt, not its sections
// standing empty); a page that opens with results is grayed the moment it is
// shown; no overlay is left open once the server is quiet; every overlay's run
// button is on the page; and pressing the run button of a page that opens
// with results grays it at once, even when its result was built ahead, until
// what it redraws is drawn.
//
//   node tests/e2e/page-loading.test.mjs

import { launch, connect, waitFor, waitForIdle } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

// Opened with results: the overlay is up from the first frame the page shows.
// Each with its run button, where it has one.
const OPENS_WITH_RESULTS = {
  'DFW Rates': 'dfw_rates-dr_button',
  'Repeated Courses': 'repeated_courses-rc_button',
  'Course Formats': 'course_formats-cf_button',
  'Course Pairs': 'course_pairs-cp_button',
  'Drops': 'drops-dp_button',
  'Retention': 'retention_dashboard-button',
  'Graduation': 'graduation-button',
  'Holds': null,
  'Projections': null,
};

const { browser, page, jsErrors } = await launch({ width: 1440, height: 1000 });

// Open a page from the navigation bar and watch it frame by frame until it
// has settled: the server idle, no overlay up, nothing still drawing.
const watchOpen = (name, run = null) => page.evaluate(async (name, run, limitMs) => {
  const vis = (e) => !!e && e.getClientRects().length > 0;
  const pane = () => [...document.querySelectorAll('.tab-pane')]
    .find((p) => p.getAttribute('data-value') === name && !p.parentElement.closest('.tab-pane'));
  const overlays = (p) => [...p.querySelectorAll('.dash-loader-overlay')].filter((o) => o.style.display !== 'none' && vis(o));
  const covered = (p, el) => overlays(p).some((o) => o.closest('.loader-anchor').contains(el));
  const emptyCharts = (p) => [...p.querySelectorAll('.html-widget-output.plotly')]
    .filter((el) => vis(el) && !(el.data && el.data.length));
  let busy = document.documentElement.classList.contains('shiny-busy');
  const onBusy = () => { busy = true; }, onIdle = () => { busy = false; };
  $(document).on('shiny:busy', onBusy); $(document).on('shiny:idle', onIdle);

  const uncovered = [];
  let firstFrame = null, quietSince = null;
  if (run) {
    document.getElementById(run).click();
  } else {
    const link = document.querySelector(`#main_navbar [data-value="${name}"]`);
    if (!link) return { missing: true };
    link.click();
  }
  // The frame the press or the click itself leaves, before any paint.
  const p0 = pane();
  const atPress = p0 && vis(p0) ? overlays(p0).length > 0 : null;
  const t0 = performance.now();
  while (performance.now() - t0 < limitMs) {
    await new Promise((r) => requestAnimationFrame(r));
    const p = pane();
    if (!p || !vis(p)) continue;
    const now = Math.round(performance.now() - t0);
    const up = overlays(p).length > 0;
    if (firstFrame === null) firstFrame = { at: now, overlay: up };
    const bare = emptyCharts(p).filter((el) => !covered(p, el)).map((el) => el.id);
    if (bare.length) uncovered.push({ at: now, ids: bare.slice(0, 3) });
    // Settled: idle, no overlay, nothing uncovered, for a second.
    if (!busy && !up && !bare.length) {
      if (quietSince === null) quietSince = now;
      if (now - quietSince > 1000) break;
    } else {
      quietSince = null;
    }
  }
  $(document).off('shiny:busy', onBusy); $(document).off('shiny:idle', onIdle);
  const p = pane();
  return {
    atPress, firstFrame, uncovered: uncovered.slice(0, 3), nUncovered: uncovered.length,
    settledMs: Math.round(performance.now() - t0),
    stillUp: p ? overlays(p).map((o) => o.id) : [],
    charts: p ? [...p.querySelectorAll('.html-widget-output.plotly')].filter(vis).length : 0,
  };
}, name, run, 120000);

try {
  await connect(page, { tab: 'home' });

  const pages = await page.evaluate(() => [...document.querySelectorAll('#main_navbar a.nav-link[data-value], #main_navbar .dropdown-item[data-value]')]
    .map((a) => a.dataset.value)
    .filter((v) => [...document.querySelectorAll('.tab-pane')].some((p) => p.getAttribute('data-value') === v)));
  ok(pages.length >= 20, `the navigation bar's pages are found (${pages.length})`);
  for (const name of Object.keys(OPENS_WITH_RESULTS)) ok(pages.includes(name), `${name} is on the navigation bar`);

  // Every overlay names a run button that is on the page, or none.
  const buttons = await page.evaluate(() => [...document.querySelectorAll('.dash-loader-overlay[data-run-button]')]
    .map((o) => ({ overlay: o.id, button: o.dataset.runButton, found: !!document.getElementById(o.dataset.runButton) })));
  // Course Dynamics' subtabs draw their own Update button with their results.
  const drawnLater = ['cr_cohort-run'];
  const lost = buttons.filter((b) => !b.found && !drawnLater.includes(b.button));
  ok(buttons.length >= 10 && lost.length === 0,
     `every overlay's run button is on the page (${buttons.length}; missing: ${JSON.stringify(lost)})`);

  for (const name of pages) {
    if (name === 'Home') continue;
    const r = await watchOpen(name);
    if (r.missing) { ok(false, `${name}: no link on the navigation bar`); continue; }
    ok(r.nUncovered === 0,
       `${name}: no chart frame stands empty without the overlay over it (${r.nUncovered} frames; ${JSON.stringify(r.uncovered)})`);
    ok(r.stillUp.length === 0, `${name}: no overlay is left open (${r.stillUp.join(',') || 'none'}; settled in ${r.settledMs} ms)`);
    if (name in OPENS_WITH_RESULTS) {
      ok(r.firstFrame?.overlay === true, `${name}: grayed from the first frame it shows (${JSON.stringify(r.firstFrame)})`);
    }
  }

  // A press of the run button grays the page at once, a result built ahead
  // or not, and the page is drawn when it lifts.
  for (const [name, button] of Object.entries(OPENS_WITH_RESULTS)) {
    if (!button) continue;
    await page.evaluate((n) => document.querySelector(`#main_navbar [data-value="${n}"]`).click(), name);
    await waitForIdle(page, { timeout: 120000 });
    const r = await watchOpen(name, button);
    ok(r.atPress === true, `${name}: pressing its run button grays it at once`);
    ok(r.nUncovered === 0 && r.stillUp.length === 0,
       `${name}: after the press, drawn when the overlay lifts (${r.nUncovered} bare frames; up: ${r.stillUp.join(',') || 'none'})`);
  }

  ok(jsErrors.length === 0, `no JavaScript errors (${jsErrors.slice(0, 2).join(' | ')})`);
} catch (e) {
  fail.push(String(e));
  console.log(`FAIL ${e}`);
} finally {
  await browser.close();
}

if (fail.length) {
  console.log(`\n${fail.length} failed`);
  process.exit(1);
}
