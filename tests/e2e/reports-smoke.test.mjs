// Report checks for the running CEDAR Shiny app.
//
//   ./run-tests.sh --e2e [smoke|reports|dept-trends|roadblocks|retention|headcount]
//
// These checks do not assert analytical values. They drive active report
// surfaces with known filters. The default smoke scope runs Enrollment and
// Course Dynamics; all retains the full institutional report tour.
import {
  launch,
  connect,
  setInput as setShinyInput,
  click,
  clickNavTab,
  waitForIdle,
  waitFor as waitForCondition,
  explainAppReload,
} from './lib.mjs';
import assert from 'node:assert/strict';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

// One report walkthrough serves institutional smoke checks and synthetic
// acceptance. The synthetic profile selects the fixture scenario for each job.
export async function runReportChecks({ scope = 'smoke', synthetic = false } = {}) {
  const SCOPE = scope;
  if (!['smoke', 'all', 'dept-trends', 'roadblocks', 'retention', 'headcount', 'regstats'].includes(SCOPE)) {
    throw new Error(`Unknown report scope: ${SCOPE}`);
  }

  const DEPT = synthetic ? 'HIST' : process.env.CEDAR_SMOKE_DEPT || 'HIST';
  // The synthetic institution's graduates are the graduates fixture's, in
  // Linguistics: its History majors graduate nobody (dev/demo-data.R).
  const DEGREES_DEPT = synthetic ? 'LING' : DEPT;
  const COURSE = synthetic ? 'HIST 1110' : process.env.CEDAR_SMOKE_COURSE || 'HIST 1110';
  const TERM = synthetic ? '202080' : process.env.CEDAR_SMOKE_TERM || '202680';
  const CAMPUSES = (synthetic ? 'ABQ,EA' : process.env.CEDAR_SMOKE_CAMPUSES || 'ABQ,EA')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const STEP_TIMEOUT = Number(process.env.CEDAR_SMOKE_TIMEOUT_MS || 90000);
  const DEFAULT_DEPT_CAMPUSES = ['ABQ', 'EA'];

  const results = [];
  let failed = 0;

  function logResult(name, ok, detail = '') {
    results.push({ name, ok: !!ok });
    if (!ok) failed++;
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? `  - ${detail}` : ''}`);
  }

  function sanitize(name) {
    return name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
  }

  function sameValues(a, b) {
    return a.length === b.length && [...a].sort().every((v, i) => v === [...b].sort()[i]);
  }

  async function withStep(page, scopes, name, fn) {
    if (SCOPE !== 'all' && !scopes.includes(SCOPE)) return;
    const start = Date.now();
    try {
      await fn();
      logResult(name, true, `${((Date.now() - start) / 1000).toFixed(1)}s`);
    } catch (e) {
      // A self-reloading app destroys the execution context under any step;
      // blaming this one sent people hunting a Headcount bug that never
      // existed. Name the real cause before reporting.
      const err = explainAppReload(page, e);
      const path = `/tmp/cedar-smoke-${sanitize(name)}.png`;
      let shot = `screenshot ${path}`;
      try {
        await page.screenshot({ path, fullPage: true });
      } catch {
        // The same reload that killed the step kills the screenshot, leaving a
        // stale image from an earlier run to be read as current evidence.
        shot = 'screenshot unavailable (page was navigating)';
      }
      logResult(name, false, `${err.message}; ${shot}`);
      throw err; // Stop before dependent steps; do not repeat the whole report tour.
    }
  }

  async function openReport(page, navName, slug) {
    await clickNavTab(page, navName);
    try {
      // Match the tab PARAM, not the whole query string. Earlier steps leave real
      // app state behind (autorun, campus, dept, term), so a strict equality here
      // fails on a tab that opened perfectly well — the reported symptom was
      // "expected ?tab=gen-ed, got ?tab=waitlists&autorun=true&campus=...".
      await page.waitForFunction(
        (expected) => new URLSearchParams(location.search).get('tab') === expected,
        { timeout: 20000, polling: 250 },
        slug,
      );
    } catch {
      const search = await page.evaluate(() => location.search);
      throw new Error(`expected ?tab=${slug}, got ${search}`);
    }
    // Wait for the tab's first render instead of guessing. The fixed sleep that
    // used to be here let the next step set inputs while the module was still
    // wiring up, which surfaces as an empty population rather than as a timeout.
    await waitForIdle(page, { timeout: 120000 }).catch(() => {});
  }

  function clickSubTabIn(page, tabsetId, label) {
    return page.evaluate((id, text) => {
      const root = document.getElementById(id);
      if (!root) throw new Error(`no tabset #${id}`);
      const link = [...root.querySelectorAll('a.nav-link, a[data-toggle="tab"], a')]
        .find((a) => a.textContent.trim() === text);
      if (!link) throw new Error(`no sub-tab "${text}" in #${id}`);
      link.click();
    }, tabsetId, label);
  }

  async function waitForOutput(page, label, checks, { timeout = STEP_TIMEOUT, all = false } = {}) {
    try {
      await page.waitForFunction(
        (items, requireAll) => {
          const hasText = (id, disallowed = []) => {
            const el = document.getElementById(id);
            if (!el) return false;
            const text = el.innerText.trim();
            return text.length > 0 && !disallowed.some((needle) => text.includes(needle));
          };
          const hasReactableRows = (id) => {
            const el = document.getElementById(id);
            return !!el && el.querySelectorAll('.rt-tbody .rt-tr').length > 0;
          };
          const hasDTRows = (id) => {
            const el = document.getElementById(id);
            return !!el && el.querySelectorAll('table.dataTable tbody tr').length > 0;
          };
          const hasPlotly = (id) => {
            const el = document.getElementById(id);
            return !!el && !!el.querySelector('.js-plotly-plot svg.main-svg, .plotly svg.main-svg');
          };
          const hasImgPlot = (id) => {
            const el = document.getElementById(id);
            return !!el && !!el.querySelector('img');
          };

          const hasItem = (item) => {
            if (item.type === 'text') return hasText(item.id, item.disallowed || []);
            if (item.type === 'reactable') return hasReactableRows(item.id);
            if (item.type === 'dt') return hasDTRows(item.id);
            if (item.type === 'plotly') return hasPlotly(item.id);
            if (item.type === 'plot') return hasImgPlot(item.id);
            return false;
          };

          return requireAll ? items.every(hasItem) : items.some(hasItem);
        },
        { timeout, polling: 500 },
        checks,
        all,
      );
    } catch {
      throw new Error(`timed out waiting for ${label}`);
    }
  }

  async function waitForDownloadLinks(page, label, ids, { timeout = STEP_TIMEOUT } = {}) {
    try {
      await page.waitForFunction(
        (downloadIds) => downloadIds.every((id) => {
          const el = document.getElementById(id);
          return !!el &&
            el.tagName === 'A' &&
            el.classList.contains('shiny-download-link') &&
            el.getAttribute('href');
        }),
        { timeout, polling: 500 },
        ids,
      );
    } catch {
      throw new Error(`timed out waiting for ${label} download links`);
    }
  }

  async function setIfPresent(page, id, value) {
    const exists = await page.evaluate((inputId) => !!document.getElementById(inputId), id);
    if (exists) await setInput(page, id, value);
  }

  // A server-side selectize (updateSelectizeInput(server = TRUE), rendered with
  // choices = NULL) holds NO options until a search asks the server for them —
  // cr_course is one, and it caps at maxOptions = 20. Checking picker.options
  // before searching therefore reports "has no option HIST 1110" for a course
  // that exists. Drive it the way a person does: type the query, wait for the
  // server to answer, then select.
  async function loadSelectizeOption(page, id, value) {
    const present = await page.evaluate((inputId, val) => {
      const picker = document.getElementById(inputId)?.selectize;
      return !picker || !!picker.options[val];
    }, id, value);
    if (present) return;
    await page.evaluate((inputId, query) => {
      const picker = document.getElementById(inputId)?.selectize;
      if (picker?.onSearchChange) picker.onSearchChange(String(query));
    }, id, value);
    // loadThrottle debounces the request, so poll rather than sleeping.
    await page.waitForFunction(
      (inputId, val) => !!document.getElementById(inputId)?.selectize?.options[val],
      { timeout: 20000, polling: 200 },
      id,
      value,
    ).catch(() => {}); // Fall through to the explicit error below.
  }

  async function setInput(page, id, value) {
    const values = Array.isArray(value) ? value : [value];
    for (const single of values) await loadSelectizeOption(page, id, single);
    // Keep selectize's visible state in sync with Shiny. Sending only a server
    // value lets later cascading choices erase a selection the UI never held.
    const selected = await page.evaluate((inputId, next) => {
      const picker = document.getElementById(inputId)?.selectize;
      if (!picker) return false;
      const vals = Array.isArray(next) ? next : [next];
      for (const value of vals) {
        if (!picker.options[value]) throw new Error(`${inputId} has no option ${value}`);
      }
      picker.setValue(next);
      return true;
    }, id, value);
    if (!selected) await setShinyInput(page, id, value);
  }

  const { browser, page, jsErrors } = await launch();
  try {
    console.log(`Report scope=${SCOPE}: dept=${DEPT}, course=${COURSE}, term=${TERM}, campuses=${CAMPUSES.join(',')}`);
    await connect(page, { tab: 'home' });
    if (synthetic) {
      assert.ok(await page.$('#cedar_demo_banner'), 'Synthetic acceptance requires the isolated demo app');
      await withStep(page, [], 'Synthetic notice and source freshness', async () => {
        assert.ok(await page.$eval('#cedar_demo_banner', el =>
          el.checkVisibility() && /Synthetic data/.test(el.innerText) && /Fall 2025/.test(el.innerText)));
        await openReport(page, 'Data & Usage', 'data-usage');
        assert.ok(await page.evaluate(() => {
          const rows = [...document.querySelectorAll('#data_status_table tbody tr')];
          // Sections, students, programs, degrees: every one loaded.
          return rows.length === 4 && rows.every(row => !row.innerText.includes('Not loaded'));
        }));
      });
    }

    // Graduation and Retention share one built result across every session.
    // This session began on the home page, as the warm-up's did, so on a fresh
    // process their first read happened with the tab closed. A page that kept
    // that "not ready" for everyone stays blank here (ISSUES I75).
    await withStep(page, ['smoke'], 'Pages that share results build after a start on another page', async () => {
      for (const [nav, slug, ns, outputs] of [
        ['Graduation', 'graduation', 'graduation-', ['groups-plot', 'groups-latest']],
        ['Retention', 'retention', 'retention_dashboard-', ['overall_status', 'overall_plot']],
      ]) {
        await openReport(page, nav, slug);
        const built = await waitForCondition(page, (prefix, ids) => ids.some((id) => {
          const el = document.getElementById(prefix + id);
          return !!el && (el.innerText.trim().length > 0 || !!el.querySelector('.plot-container'));
        }), { timeout: STEP_TIMEOUT, args: [ns, outputs] });
        assert.ok(built, `${nav} drew nothing after the session began on another page`);
      }
    });

    await withStep(page, ['headcount'], 'Dept Dashboard runs', async () => {
      await openReport(page, 'Dept Dashboard', 'dept-dashboard');
      if (!sameValues(CAMPUSES, DEFAULT_DEPT_CAMPUSES)) {
        await setInput(page, 'dashboard_campus', CAMPUSES);
        await waitForIdle(page, { timeout: 30000 }).catch(() => {});
      }
      await setInput(page, 'dashboard_dept', DEPT);
      await click(page, 'dashboard_button');
      await waitForOutput(page, 'Dept Dashboard output', [
        { type: 'text', id: 'dashboard_headcount_cards', disallowed: ['Gather Data'] },
        { type: 'plot', id: 'dashboard_headcount_sparkline' },
      ]);
      // The Students section's collapsed method panel says what the cards
      // count, in the Headcount tab's words (shiny-modules.md#explaining-a-section).
      // Open it as a reader would: closed, its text has no innerText.
      await page.evaluate(() => {
        const panel = document.getElementById('dashboard_headcount_scope')?.closest('details');
        if (panel) panel.open = true;
      });
      await waitForOutput(page, 'Dept Dashboard headcount scope', [
        { type: 'text', id: 'dashboard_headcount_scope' },
      ]);
      const scope = await page.$eval('#dashboard_headcount_scope', (el) => el.textContent);
      if (!scope.includes('ignores the campus control') ||
          !scope.includes("the program's owning department")) {
        throw new Error(`Dashboard headcount scope missing from the Students method panel: ${scope}`);
      }
      // The filter strip names the codes behind the department, from the files.
      const codes = await page.$eval('#dashboard_program_info', (el) => el.textContent);
      for (const part of ['Data scope for', 'Program codes:', 'Course subject codes:']) {
        if (!codes.includes(part)) throw new Error(`Dashboard code scope lacks "${part}": ${codes}`);
      }
      // This Term, for the department: the section the College page mounts
      // (thisTermSignalsUI()), drawn over the run of the screens the
      // dashboard holds. Six cards, a screen each; a card with courses opens
      // its list under the cards; the method notes name the department.
      const TT = 'dashboard_this_term-';
      await page.waitForSelector(`#${TT}tt_cards .link-card`, { timeout: STEP_TIMEOUT });
      await waitForIdle(page, { timeout: STEP_TIMEOUT });
      const cards = await page.$$eval(`#${TT}tt_cards .link-card`, (els) => els.map((a) => ({
        title: a.querySelector('.card-eyebrow')?.textContent.trim() || '',
        courses: Number((a.querySelector('.stat-num')?.firstChild?.textContent || '').replace(/,/g, '')),
      })));
      assert.deepEqual(cards.map((c) => c.title),
        ['Enrollment Bumps', 'Enrollment Dips', 'High Waitlists', 'Saturation', 'Early Drops', 'Late Drops'],
        'the dashboard\'s Enrollment Signals has the six screens\' cards');
      // The dashboard's term is in its own controls, so the section keeps a
      // name of its own, and it is not "This Term".
      const signalsTitle = await page.$eval(`#${TT}tt_cards`, (el) =>
        el.closest('.cedar-dashboard-section')?.querySelector('.cedar-dashboard-section-title')?.textContent.trim() || '');
      assert.equal(signalsTitle, 'Enrollment Signals', 'the section is headed Enrollment Signals');
      assert.ok(cards.every((c) => Number.isInteger(c.courses)), `each card counts courses: ${JSON.stringify(cards)}`);
      const counted = await page.$eval(`#${TT}method_this_term`, (el) => el.textContent.replace(/\s+/g, ' '));
      assert.ok(counted.includes('course the department teaches'),
        `This Term's method notes name the department: ${counted.slice(0, 200)}`);
      const listed = cards.find((c) => c.courses > 0);
      if (listed) {
        await page.evaluate((tt, title) => [...document.querySelectorAll(`#${tt}tt_cards .link-card`)]
          .find((a) => a.querySelector('.card-eyebrow')?.textContent.trim() === title).click(), TT, listed.title);
        await waitForCondition(page, (tt) => [...document.querySelectorAll(`#${tt}tt_lists .screen-list .rt-tbody .rt-tr`)]
          .some((tr) => tr.offsetParent !== null), { timeout: STEP_TIMEOUT, args: [TT] });
        // One department in one term: the list repeats neither down a
        // column, and names the part of term.
        const heads = await page.evaluate((tt) => {
          const list = [...document.querySelectorAll(`#${tt}tt_lists .screen-list`)].find((el) => el.offsetParent !== null);
          return [...list.querySelectorAll('.rt-thead .rt-th')].map((h) => h.textContent.trim());
        }, TT);
        assert.ok(!heads.includes('Term') && !heads.includes('College') && heads.includes('Part of term'),
          `the dashboard's list names the part of term and repeats neither the term nor the college: ${heads.join(' | ')}`);
      }
      // Every output of the section drew, the lists folded under the charts
      // among them: a hidden column's cell is still run (2026-12-26).
      await waitForIdle(page, { timeout: STEP_TIMEOUT });
      const broken = await page.$$eval(`[id^="${TT}"].shiny-output-error`, (els) => els.map((el) => el.id));
      assert.deepEqual(broken, [], 'no output of the dashboard\'s Enrollment Signals is in error');
      // The lists This Term replaced are gone from the page (named here to
      // assert they are absent, so the selector check is told they are not ids).
      // check-ids-ignore: dashboard_above_avg_courses, dashboard_below_avg_courses, dashboard_early_drop_watch, dashboard_late_drop_watch, dashboard_high_waitlist_table
      const old = await page.evaluate(() => ['dashboard_above_avg_courses', 'dashboard_below_avg_courses',
        'dashboard_early_drop_watch', 'dashboard_late_drop_watch', 'dashboard_high_waitlist_table']
        .filter((id) => document.getElementById(id)));
      assert.deepEqual(old, [], 'the lists This Term replaced are no longer drawn');
    });

    await withStep(page, ['dept-trends'], 'Dept Trends defers hidden charts and renders opened tabs', async () => {
      await openReport(page, 'Dept Trends', 'dept-trends');
      if (!sameValues(CAMPUSES, DEFAULT_DEPT_CAMPUSES)) {
        await setInput(page, 'dept_trends-campus', CAMPUSES);
        await waitForIdle(page, { timeout: 30000 }).catch(() => {});
      }
      await setInput(page, 'dept_trends-dept', DEPT);
      await waitForOutput(page, 'Dept Trends headcount', [
        { type: 'plotly', id: 'dept_trends-hc_progs_under_long_majors_plot' },
      ]);
      await waitForIdle(page, { timeout: STEP_TIMEOUT });
      const codes = await page.$eval('#dept_trends-program_info', (el) => el.textContent);
      if (!codes.includes('Program codes:') || !codes.includes('Course subject codes:')) {
        throw new Error(`Dept Trends code scope missing: ${codes}`);
      }
      const hiddenChartsRendered = await page.evaluate(() => [
        'dept_trends-degree_summary_faceted_by_major_plot',
        'dept_trends-pt_plot',
      ].some((id) => document.getElementById(id)?.querySelector('svg.main-svg, img')));
      if (hiddenChartsRendered) throw new Error('Hidden Department Trends charts rendered before opening their tabs');

      // The Graduation tab, built with Headcount: under the degree charts, the
      // department's majors in the three groups
      // (R/modules/graduation-three-groups.R), those who left without a degree
      // (R/modules/graduation-summary.R) and each program's required courses
      // (R/modules/graduation-required.R), drawn, or a line saying why not.
      await clickSubTabIn(page, 'dept_trends-tabs', 'Graduation');
      await waitForOutput(page, 'Dept Trends The Three Groups', [
        { type: 'plotly', id: 'dept_trends-graduation-groups-plot' },
        { type: 'text', id: 'dept_trends-graduation-groups-status' },
      ]);
      await waitForOutput(page, 'Dept Trends Leaving Without a Degree', [
        { type: 'plotly', id: 'dept_trends-graduation-series_plot' },
        { type: 'text', id: 'dept_trends-graduation-status' },
      ]);
      const leaving = await page.evaluate(() => {
        const plot = (id) => document.getElementById(id)?.querySelector('.js-plotly-plot') || document.getElementById(id);
        const sum = (xs) => (xs || []).reduce((a, b) => a + (Number(b) || 0), 0);
        const count = (td) => td?.innerText.replace(/,/g, '');
        const series = plot('dept_trends-graduation-series_plot');
        const majors = document.getElementById('dept_trends-graduation-major_table');
        const rows = [...(majors?.querySelectorAll('.rt-tbody .rt-tr') || [])];
        return {
          drawn: !!series?.data?.length,
          // The three groups term by term: a line a group and the majors who
          // cannot be placed, or a line saying why none is drawn.
          groupLines: plot('dept_trends-graduation-groups-plot')?.data?.length ?? 0,
          groupCards: document.querySelectorAll('#dept_trends-graduation-groups-latest .stat-card').length,
          groupStatus: document.getElementById('dept_trends-graduation-groups-status')?.innerText.trim() ?? '',
          seriesFar: sum(series?.data?.flatMap((t) => t.y || [])),
          majorsFar: sum(rows.map((r) => count(r.querySelectorAll('.rt-td')[2]))),
          crossing: !!plot('dept_trends-graduation-crossing_plot')?.data?.length ||
            (document.getElementById('dept_trends-graduation-crossing_status')?.innerText.trim().length ?? 0) > 0,
          // The heading of the section the crossing chart sits in.
          crossingHeading: document.getElementById('dept_trends-graduation-crossing_plot')
            ?.closest('.cedar-dashboard-subsection')?.querySelector('.cedar-dashboard-subsection-title')
            ?.innerText.trim() ?? null,
          // What was left at the far-along line: each card's parts added up,
          // or the line saying why there are none.
          leftCards: [...(document.getElementById('dept_trends-graduation-left_cards')
            ?.querySelectorAll('.finding-card') || [])].map((card) =>
            sum([...card.querySelectorAll('.segment-legend-count')].map((c) => c.innerText.replace(/,/g, '')))),
          leftStatus: document.getElementById('dept_trends-graduation-left_status')?.innerText.trim() ?? '',
        };
      });
      // The majors followed are those who reached the credits a degree asks
      // for, not the far-along line the charts above colour.
      if (!/120 earned credits/i.test(leaving.crossingHeading || '')) {
        throw new Error(`Leaving Without a Degree follows majors from "${leaving.crossingHeading}", not 120 earned credits`);
      }
      // The three groups are four lines, each with its card, whatever the
      // department holds; a scope with no term to place says so instead.
      const groupsDrawn = leaving.groupLines === 4 && leaving.groupCards === 1;
      if (groupsDrawn === leaving.groupStatus.length > 0 || (!groupsDrawn && leaving.groupLines > 0)) {
        throw new Error(`The Three Groups: ${leaving.groupLines} lines, ${leaving.groupCards} cards, status "${leaving.groupStatus}"`);
      }
      if (leaving.drawn) {
        // The term bars and the major table count the same students who
        // left. A department may have none (the synthetic institution's
        // History majors all leave under 90 credits), and then the term
        // chart is not drawn.
        if (!(leaving.seriesFar > 0 && leaving.seriesFar === leaving.majorsFar)) {
          throw new Error(`Leaving Without a Degree counts disagree: ${JSON.stringify(leaving)}`);
        }
        if (!leaving.crossing) throw new Error('Leaving Without a Degree: no chart or line after reaching the line');
        // What was left: three cards over the same majors (the second and
        // third split those who finished two ways, so their parts add to one
        // number), or a line saying why nothing is described, never both.
        const [, byTerms, byField] = leaving.leftCards;
        const described = leaving.leftCards.length === 3 && byTerms > 0 && byTerms === byField;
        if (described === leaving.leftStatus.length > 0 || (!described && leaving.leftCards.length > 0)) {
          throw new Error(`Leaving Without a Degree: what was left is not coherent: ${JSON.stringify(leaving)}`);
        }
      }
      // Between them, the department's own courses those majors have not
      // passed (R/features/dept-courses-not-passed.R): two cards over the
      // course table, or a line saying why not, never both; and under
      // Leaving, the last term's card or its line.
      await waitForOutput(page, 'Dept Trends Courses Not Yet Passed', [
        { type: 'reactable', id: 'dept_trends-graduation-courses_table' },
        { type: 'text', id: 'dept_trends-graduation-courses_status' },
      ]);
      const notPassed = await page.evaluate(() => ({
        cards: document.getElementById('dept_trends-graduation-courses_cards')?.querySelectorAll('.finding-card').length ?? 0,
        status: document.getElementById('dept_trends-graduation-courses_status')?.innerText.trim() ?? '',
        lastTerm: document.getElementById('dept_trends-graduation-last_term_card')?.innerText.trim() ?? '',
      }));
      if ((notPassed.cards === 2) === (notPassed.status.length > 0)) {
        throw new Error(`Courses Not Yet Passed: two cards or a line saying why not: ${JSON.stringify(notPassed)}`);
      }
      if (notPassed.cards === 2 && notPassed.lastTerm.length === 0) {
        throw new Error('Their Last Term: neither a card nor a line saying why not');
      }
      // Each of the department's degree plans: the majors who left who failed
      // each required course, as shares of those who took it here, beside the
      // majors who finished; or a line saying why there is no plan to show.
      await waitForOutput(page, 'Dept Trends The Courses Their Programs Require', [
        { type: 'plotly', id: 'dept_trends-graduation-required-plot' },
        { type: 'text', id: 'dept_trends-graduation-required-status' },
      ]);
      await page.evaluate(() => {
        const d = document.getElementById('dept_trends-graduation-required-table')?.closest('details');
        if (d) d.open = true;
      });
      await waitForIdle(page, { timeout: STEP_TIMEOUT });
      const required = await page.evaluate(() => {
        const el = document.getElementById('dept_trends-graduation-required-plot');
        const p = el?.querySelector('.js-plotly-plot') || el;
        const table = document.getElementById('dept_trends-graduation-required-table');
        return {
          traces: (p?.data || []).map((t) => t.name),
          plans: [...document.querySelectorAll('#dept_trends-graduation-required-plan option')].map((o) => o.textContent),
          status: document.getElementById('dept_trends-graduation-required-status')?.innerText.trim() ?? '',
          rows: [...(table?.querySelectorAll('.rt-tbody .rt-tr') || [])]
            .map((tr) => [...tr.querySelectorAll('.rt-td')].map((td) => td.innerText.trim())),
        };
      });
      if ((required.traces.length > 0) === (required.status.length > 0)) {
        throw new Error(`The Courses Their Programs Require: a chart or a line saying why not: ${JSON.stringify(required).slice(0, 300)}`);
      }
      if (required.traces.length > 0) {
        // The finishers' bar is drawn where enough of them took a course here;
        // a small program's may have none.
        if (required.traces[0] !== 'Left: failed it, never passed' || required.traces[1] !== 'Left: failed it, passed later' ||
            required.traces.length > 3 || (required.traces.length === 3 && required.traces[2] !== 'Finished: failed it at least once')) {
          throw new Error(`The Courses Their Programs Require draws ${required.traces}, not the leavers beside the finishers`);
        }
        if (!required.plans.length || !required.plans.every((t) => /\(\d[\d,]* students\)$/.test(t))) {
          throw new Error(`The Courses Their Programs Require lists plans without their students: ${required.plans}`);
        }
        // Each never-passed share is of the majors who left and took it here.
        const num = (c) => Number(String(c).replace(/[^0-9.]/g, ''));
        const shares = required.rows.filter((r) => r[4] !== '\u2014');
        const off = shares.filter((r) => Math.abs(parseFloat(r[4]) - 100 * num(r[3]) / num(r[2])) > 0.051);
        if (!required.rows.every((r) => r.length === 11) || shares.length === 0 || off.length > 0 ||
            shares.some((r) => !Number.isFinite(parseFloat(r[4])))) {
          throw new Error(`The Courses Their Programs Require: shares off their counts: ${JSON.stringify(required.rows.slice(0, 3))}`);
        }
      }

      await clickSubTabIn(page, 'dept_trends-tabs', 'Course Demand');
      await waitForOutput(page, 'Dept Trends Course Demand tab', [
        { type: 'plotly', id: 'dept_trends-highest_total_enrl_plot' },
        { type: 'plotly', id: 'dept_trends-enrl_college_dept_dual_plot' },
      ], { all: true });

      if (DEGREES_DEPT !== DEPT) {
        await setInput(page, 'dept_trends-dept', DEGREES_DEPT);
        await waitForIdle(page, { timeout: STEP_TIMEOUT });
      }
      await clickSubTabIn(page, 'dept_trends-tabs', 'Graduation');
      await waitForOutput(page, `Dept Trends Graduation tab (${DEGREES_DEPT})`, [
        { type: 'plotly', id: 'dept_trends-degree_summary_faceted_by_major_plot' },
      ]);
      if (DEGREES_DEPT !== DEPT) {
        await setInput(page, 'dept_trends-dept', DEPT);
        await waitForIdle(page, { timeout: STEP_TIMEOUT });
      }

      await clickSubTabIn(page, 'dept_trends-tabs', 'Credit Hours');
      await waitForOutput(page, 'Dept Trends Credit Hours tab', [
        { type: 'plotly', id: 'dept_trends-sch_census_final_plot' },
        { type: 'plotly', id: 'dept_trends-chd_by_year_facet_subj_plot' },
        { type: 'reactable', id: 'dept_trends-sch_outside_full_table' },
      ], { all: true });
      await waitForDownloadLinks(page, 'Dept Trends Credit Hours', [
        'dept_trends-download_ch_period',
        'dept_trends-download_ch_outside',
      ]);

      // Courses Taken computes on open (R/features/dept-trends.R,
      // compute_dept_course_units_tab()). It leads with the own-unit share
      // line, then one bar chart of the latest term's teaching units per
      // campus; the tables sit under their charts. A chart is drawn only for
      // a campus with enough majors to read (the small-cell guard), and the
      // page says so where it draws none, as it may in the synthetic
      // institution.
      await clickSubTabIn(page, 'dept_trends-tabs', 'Courses Taken');
      await waitForOutput(page, 'Dept Trends Courses Taken tab', [
        { type: 'reactable', id: 'dept_trends-mcu_own_share_table' },
        { type: 'reactable', id: 'dept_trends-mcu_units_table' },
      ], { all: true });
      // The over-time charts open on Fall and Spring; Summer is a tick away.
      const termTypes = await page.$$eval('#dept_trends-mcu_term_type input:checked', (els) => els.map((el) => el.value));
      if (termTypes.join(',') !== 'fall,spring') {
        throw new Error(`Courses Taken term types open as "${termTypes.join(',')}", not fall,spring`);
      }
      const coursesTaken = await page.$eval('#dept_trends-mcu_body', (el) => ({
        text: el.innerText,
        ownShareChart: !!el.querySelector('#dept_trends-mcu_own_share_plot'),
        topUnitCharts: el.querySelectorAll('[id^="dept_trends-mcu_top_units_"]').length,
        collegeCharts: el.querySelectorAll('[id^="dept_trends-mcu_college_share_"]').length,
      }));
      const guarded = /No teaching campus has \d+ or more of these majors/.test(coursesTaken.text);
      const charted = coursesTaken.ownShareChart && coursesTaken.topUnitCharts > 0
        && coursesTaken.collegeCharts > 0;
      if (!charted && !guarded) {
        throw new Error(`Courses Taken has neither its charts nor the reason: ${JSON.stringify(coursesTaken).slice(0, 300)}`);
      }
      if (coursesTaken.ownShareChart) {
        await waitForOutput(page, 'Dept Trends Courses Taken own-share chart', [
          { type: 'plotly', id: 'dept_trends-mcu_own_share_plot' },
        ]);
      }
      // The full course list: the department's own courses are in it, and
      // "Other departments" takes them out.
      if (await page.$('#dept_trends-mcu_all_courses_table')) {
        await waitForOutput(page, 'Courses Taken full course list', [
          { type: 'reactable', id: 'dept_trends-mcu_all_courses_table' },
        ]);
        const ownRows = () => page.$eval('#dept_trends-mcu_all_courses_table', (el) => {
          const state = window.Reactable?.getState?.(el.id);
          return (state?.data || []).filter((row) => / \(this department\)$/.test(row.taught_by)).length;
        });
        const before = await ownRows();
        if (!(before > 0)) throw new Error('The full course list holds none of the department\'s own courses');
        await setShinyInput(page, 'dept_trends-mcu_list_taught_by', 'outside');
        // Wait for the list itself, not for an idle page: an idle page cannot
        // tell a server that has finished from one that has not started
        // (ISSUES I96). On a timeout, say what the list holds and what the
        // control shows: a control back on "all" is the page resetting the
        // choice, a control still on "outside" a server that never answered.
        const emptied = await waitForCondition(page, (id) => {
          const state = window.Reactable?.getState?.(id);
          return !(state?.data || []).some((row) => / \(this department\)$/.test(row.taught_by));
        }, { timeout: 30000, args: ['dept_trends-mcu_all_courses_table'] });
        if (!emptied) {
          const after = await ownRows();
          const control = await page.evaluate(() => ({
            sent: window.Shiny?.shinyapp?.$inputValues?.['dept_trends-mcu_list_taught_by'],
            checked: document.querySelector('#dept_trends-mcu_list_taught_by input:checked')?.value,
          }));
          throw new Error(`"Other departments" still lists ${after} of the department's own courses after 30 s ` +
            `(the value the page last sent: ${control.sent}; the control shows: ${control.checked})`);
        }
        await setShinyInput(page, 'dept_trends-mcu_list_taught_by', 'all');
      } else if (!/No course has \d+ or more of these majors in any term/.test(coursesTaken.text)) {
        throw new Error('Courses Taken has neither its full course list nor the reason');
      }
      // The latest term's numbers are in the charts, not in a paragraph.
      if (/were in the unit's own courses/.test(coursesTaken.text)) {
        throw new Error('Courses Taken still opens with the latest-term paragraph');
      }
      // The outside courses are read term by term, not for the latest term
      // alone: the section carries its grids and table, or the reason it has
      // neither (no outside course clears the small-cell guard in any term).
      // Section headings are set in capitals by CSS, which innerText reflects.
      const outside = await page.$eval('#dept_trends-mcu_body', (el) => ({
        heading: /Top Outside Courses Over Time/i.test(el.innerText),
        charts: !!el.querySelector('#dept_trends-mcu_outside_charts'),
        table: !!el.querySelector('#dept_trends-mcu_outside_table'),
        none: /No outside course has \d+ or more of these majors in any term/.test(el.innerText),
      }));
      if (!guarded && !(outside.heading && ((outside.charts && outside.table) || outside.none))) {
        throw new Error(`Courses Taken has no outside courses over time: ${JSON.stringify(outside)}`);
      }
      if (outside.charts) {
        // The grids are drawn per campus once the payload is in: a grid, or
        // the sentence saying no course reached the guard in a ticked term.
        await waitForOutput(page, 'Dept Trends Courses Taken outside courses', [
          { type: 'reactable', id: 'dept_trends-mcu_outside_table' },
          { type: 'text', id: 'dept_trends-mcu_outside_charts' },
        ], { all: true });
        const grids = await page.$$eval('#dept_trends-mcu_outside_charts [id^="dept_trends-mcu_outside_"]',
          (els) => els.map((el) => el.id));
        if (grids.length > 0) {
          await waitForOutput(page, 'Dept Trends Courses Taken outside-course grid', [
            { type: 'plotly', id: grids[0] },
          ]);
        } else if (!/No outside course has \d+ or more/.test(
          await page.$eval('#dept_trends-mcu_outside_charts', (el) => el.innerText))) {
          throw new Error('Courses Taken draws no outside-course grid and does not say why');
        }
      }

      await clickSubTabIn(page, 'dept_trends-tabs', 'Demographics');
      await waitForOutput(page, 'Dept Trends Demographics tab', [
        { type: 'plot', id: 'dept_trends-pt_plot' },
      ]);
      if (SCOPE === 'dept-trends') {
        await page.screenshot({ path: '/tmp/cedar-dept-trends.png', fullPage: true });
      }
    });

    await withStep(page, ['smoke'], 'Enrollment runs', async () => {
      await openReport(page, 'Enrollment', 'enrollment');
      if (synthetic) {
        assert.deepEqual(await page.$eval('#enrl_term', el =>
          [...el.selectedOptions].map(option => option.value)), ['202080']);
      }
      await setInput(page, 'enrl_campus', CAMPUSES);
      await setInput(page, 'enrl_term', [TERM]);
      await setInput(page, 'enrl_dept', [DEPT]);
      await setInput(page, 'enrl_agg_by', ['campus', 'subject_course', 'term']);
      await click(page, 'enrl_button');
      await waitForOutput(page, 'Enrollment rows', [
        { type: 'reactable', id: 'enrl_summary' },
      ]);
      // One table: each course with its title and the class-list counts
      // through the term (the DESR count is in the download only), Min/Max
      // read on census, and the definitions in the method slot.
      await page.waitForFunction(() => {
        const scope = document.getElementById('enrl_filter_summary')?.innerText || '';
        const minLabel = document.querySelector('label[for="enrl_min"]')?.innerText || '';
        const table = document.getElementById('enrl_summary')?.innerText || '';
        return scope.includes('Home:') && scope.includes('census') &&
          minLabel.toUpperCase().includes('CENSUS MIN') &&
          ['TITLE', 'FIRST DAY', 'CENSUS', 'FINAL', 'SEATS'].every(h => table.includes(h)) &&
          !table.includes('DESR ENRL') && !table.includes('WITH REGISTRATIONS') &&
          ['first-day-enrollment', 'census-enrollment', 'desr-enrollment']
            .every(id => !!document.querySelector(`[data-definition-id="${id}"]`));
      }, { timeout: STEP_TIMEOUT, polling: 500 });
      assert.equal(await page.evaluate(() =>
        [...document.querySelectorAll('#enrl_output_tabs a[data-bs-toggle="tab"], #enrl_output_tabs a[data-toggle="tab"]')]
          .some(a => a.textContent.trim() === 'Classlist')), false,
        'the Classlist subtab is folded into Courses');
      assert.equal(await page.evaluate(() =>
        [...document.querySelectorAll('#enrl_output_tabs a[data-bs-toggle="tab"], #enrl_output_tabs a[data-toggle="tab"]')]
          .some(a => a.textContent.trim() === 'Low Enrollment')), false,
        'Low Enrollment is its own page under Courses');
    });

    await withStep(page, [], 'Low Enrollment runs', async () => {
      await openReport(page, 'Low Enrollment', 'low-enrollment');
      // The thresholds are folded under "Adjust thresholds" and part of the
      // run; the closed line says the standard values are in force.
      await page.waitForFunction(() =>
        document.getElementById('low_enrollment-le_threshold_state')?.innerText === 'standard values',
        { timeout: STEP_TIMEOUT, polling: 250 });
      assert.equal(await page.evaluate(() =>
        document.getElementById('low_enrollment-le_threshold_state').closest('details').open), false,
        'Adjust thresholds should start closed');
      await setInput(page, 'low_enrollment-le_campus', CAMPUSES);
      await setInput(page, 'low_enrollment-le_term', [TERM]);
      await setIfPresent(page, 'low_enrollment-le_dept', [DEPT]);
      await click(page, 'low_enrollment-le_button');
      await waitForOutput(page, 'Low Enrollment output', [
        { type: 'text', id: 'low_enrollment-le_output', disallowed: ['click Find Low Enrollment'] },
      ]);
      // TERM has registrations, so the page lists its sections, never the
      // schedule check meant for a term nobody has joined; the scope bar says
      // which list ran and under which thresholds.
      const lowEnrl = await page.evaluate(() => ({
        output: document.getElementById('low_enrollment-le_output')?.innerText || '',
        scope: document.getElementById('low_enrollment-le_filter_summary')?.innerText || '',
      }));
      assert.match(lowEnrl.output, /Total Sections|Nothing to review/i);
      assert.doesNotMatch(lowEnrl.output, /Schedule check/);
      assert.match(lowEnrl.scope, /Sections, by registrations/i);
      assert.match(lowEnrl.scope, /Lower 12, Upper 12, Split 10, Graduate 5/i);
    });

    await withStep(page, ['regstats'], 'Regstats runs', async () => {
      await openReport(page, 'Regstats', 'registration');
      // The thresholds are folded under "Adjust thresholds" (ISSUES M43); the
      // closed line says whether the standard values are in force, and names
      // a changed one.
      const thresholdLine = () => page.evaluate(() => {
        const d = document.querySelector('#regstats-rs_threshold_state')?.closest('details');
        return { open: d?.open, text: document.getElementById('regstats-rs_threshold_state')?.innerText };
      });
      await page.waitForFunction(() =>
        document.getElementById('regstats-rs_threshold_state')?.innerText === 'standard values',
        { timeout: STEP_TIMEOUT, polling: 250 });
      assert.equal((await thresholdLine()).open, false, 'Adjust thresholds should start closed');
      const standardWait = await page.$eval('#regstats-rs_min_wait', (el) => Number(el.value));
      await setInput(page, 'regstats-rs_min_wait', standardWait + 7);
      await page.waitForFunction((v) =>
        document.getElementById('regstats-rs_threshold_state')?.innerText.includes(`Min Waiting ${v}`),
        { timeout: STEP_TIMEOUT, polling: 250 }, standardWait + 7);
      await setInput(page, 'regstats-rs_min_wait', standardWait);
      await page.waitForFunction(() =>
        document.getElementById('regstats-rs_threshold_state')?.innerText === 'standard values',
        { timeout: STEP_TIMEOUT, polling: 250 });
      await setInput(page, 'regstats-rs_campus', CAMPUSES);
      await setInput(page, 'regstats-rs_term', [TERM]);
      await setInput(page, 'regstats-rs_dept', [synthetic ? 'SOCI' : DEPT]);
      await setInput(page, 'regstats-rs_level', ['lower']);
      await click(page, 'regstats-rs_dashboard_button');
      await waitForOutput(page, 'Regstats dashboard', [
        { type: 'text', id: 'regstats-rs_dashboard', disallowed: ['click Get Stats'] },
      ]);
      // The baseline and coverage lines are in the stripe's collapsed method
      // panel; open it as a reader would before reading its text.
      await page.waitForFunction(() =>
        !!document.querySelector('#regstats-rs_filter_summary details.cedar-method-panel'),
        { timeout: STEP_TIMEOUT, polling: 500 });
      await page.evaluate(() => {
        document.querySelector('#regstats-rs_filter_summary details.cedar-method-panel').open = true;
      });
      await page.waitForFunction(() => {
        const note = document.querySelector('[data-definition-id="regstats"][data-definition-version="5.0.0"]');
        const text = document.body.innerText;
        return !!note && text.includes('We compare each course with its own earlier terms of the same season') &&
          text.includes('When a course has changed its number') &&
          text.includes('For full classes we matched') &&
          text.includes('The earlier terms used:') &&
          text.includes('plus everyone who withdrew after the drop deadline');
      }, { timeout: STEP_TIMEOUT, polling: 500 });
      // The summary bar says where the counts sat against census (ISSUES I121).
      assert.match(await page.$eval('#regstats-rs_filter_summary', el => el.innerText),
        /COUNTS:\s*(at census|registered so far)/i);
      // Worth a Look opens first: the screens read together, a chart for each
      // group of patterns and its ranked list in the data fold under it
      // (features/registration-watch.R).
      await page.waitForFunction(() => {
        const drawn = ['short', 'moving', 'drops', 'full']
          .some((f) => document.querySelector(`#regstats-rs_watch_plot_${f} .main-svg`));
        const empty = document.body.innerText.includes('No course in this scope was flagged by a Regstats screen.');
        return drawn || empty;
      }, { timeout: STEP_TIMEOUT, polling: 500 });
      // A card for each screen tab sits above the tabs.
      await page.waitForFunction(() =>
        document.querySelectorAll('#regstats-rs_tab_highlights .link-card').length === 6,
        { timeout: STEP_TIMEOUT, polling: 500 });
      if (synthetic) {
        // The lists are folded closed: open them to read.
        await page.evaluate(() => document.querySelectorAll('[id^="regstats-rs_watch_table_"]')
          .forEach((el) => { const d = el.closest('details'); if (d) d.open = true; }));
        await page.waitForFunction(() =>
          [...document.querySelectorAll('[id^="regstats-rs_watch_table_"]')]
            .some((el) => /SOCI 100/.test(el.innerText)),
          { timeout: STEP_TIMEOUT, polling: 500 });
        // A card opens its tab and is marked, in the browser (www/cedar-navigation.js).
        // Regstats' own cards: the Dept Dashboard and College carry cards of the
        // same names for their own lists, and the dashboard's are in the page
        // once its step has run.
        await page.evaluate(() => {
          document.querySelector('#regstats-rs_tab_highlights .link-card[data-cedar-tab="Enrollment Bumps"]').click();
        });
        await page.waitForFunction(() =>
          document.querySelector('#regstats-rs_tab_highlights .link-card[data-cedar-tab="Enrollment Bumps"]')?.getAttribute('aria-current') === 'true' &&
          window.Shiny?.shinyapp?.$inputValues?.['regstats-rs_tabs'] === 'Enrollment Bumps',
          { timeout: STEP_TIMEOUT, polling: 250 });
        assert.match(await page.$eval('#regstats-rs_tab_highlights .link-card[data-cedar-tab="Enrollment Bumps"]',
          el => el.innerText), /SOCI 100/);
        await waitForOutput(page, 'fixture enrollment bump', [
          { type: 'reactable', id: 'regstats-rs_bumps_table' },
        ]);
        assert.match(await page.$eval('#regstats-rs_bumps_table', el => el.innerText), /SOCI 100/);
        await clickSubTabIn(page, 'regstats-rs_tabs', 'Enrollment Dips');
        // A tab opened by its own link moves the mark too.
        await page.waitForFunction(() =>
          document.querySelector('#regstats-rs_tab_highlights .link-card[data-cedar-tab="Enrollment Dips"]')?.getAttribute('aria-current') === 'true' &&
          !document.querySelector('#regstats-rs_tab_highlights .link-card[data-cedar-tab="Enrollment Bumps"]')?.hasAttribute('aria-current'),
          { timeout: STEP_TIMEOUT, polling: 250 });
        await waitForOutput(page, 'fixture enrollment dip', [
          { type: 'reactable', id: 'regstats-rs_dips_table' },
        ]);
        assert.match(await page.$eval('#regstats-rs_dips_table', el => el.innerText), /SOCI 101/);
        // In the dark nothing in the table keeps a light surface: a Tier pill
        // and a shaded SDs cell read the mode's tokens, where a colour written
        // in R stayed light under the table's light text (ISSUES M58). The
        // mode is set on this page only, and put back.
        const modeWas = await page.evaluate(() => {
          const was = document.documentElement.getAttribute('data-bs-theme');
          document.documentElement.setAttribute('data-bs-theme', 'dark');
          return was;
        });
        const inTheDark = await page.evaluate(() => {
          const light = (el) => {
            const c = getComputedStyle(el).backgroundColor.match(/[\d.]+/g).map(Number);
            if (c.length === 4 && c[3] === 0) return false;   // clear: the row's surface shows through
            return (0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]) / 255 > 0.5;
          };
          const table = document.getElementById('regstats-rs_dips_table');
          return {
            pills: table.querySelectorAll('.tone-pill').length,
            shaded: [...table.querySelectorAll('.rt-td')].filter((td) => td.style.background).length,
            light: [...table.querySelectorAll('.rt-td, .tone-pill, .rt-page-size-select')]
              .filter(light).map((el) => el.innerText.trim()),
          };
        });
        await page.evaluate((was) => document.documentElement.setAttribute('data-bs-theme', was || 'light'), modeWas);
        assert.ok(inTheDark.pills > 0 && inTheDark.shaded > 0,
          `the dip's row has a Tier pill and a shaded cell (${JSON.stringify(inTheDark)})`);
        assert.deepEqual(inTheDark.light, [], 'in the dark no cell or pill of the table keeps a light surface');
      }
      // Downstream concerns read the start-up course flows (cedar_course_flows),
      // passed to the module: loading them must neither error nor recount the
      // class list, and the page names the edge the flows stop at.
      await clickSubTabIn(page, 'regstats-rs_tabs', 'Downstream Concerns');
      await click(page, 'regstats-rs_load_signals');
      await page.waitForFunction(() => {
        const text = document.body.innerText;
        return text.includes('This uses terms through') ||
          text.includes('No course in these filters points to a change in another course next term.');
      }, { timeout: STEP_TIMEOUT, polling: 500 });
      const notices = await page.$$eval('.shiny-notification', els => els.map(el => el.innerText).join(' | '));
      assert.doesNotMatch(notices, /error|build_course_flows/i);
      // A copied link names the tab it was copied from and opens on it. The
      // tabs are drawn with the run's result, so the tab reaches the page
      // before the link's run (cedar_linked_tab()).
      await clickSubTabIn(page, 'regstats-rs_tabs', 'Enrollment Dips');
      await page.waitForFunction(() =>
        window.Shiny?.shinyapp?.$inputValues?.['regstats-rs_tabs'] === 'Enrollment Dips',
        { timeout: STEP_TIMEOUT, polling: 250 });
      await page.evaluate(() => {
        window.cedarCopiedLink = null;
        navigator.clipboard.writeText = (text) => { window.cedarCopiedLink = text; return Promise.resolve(); };
      });
      await page.click('#regstats-rs_copy_url_menu');
      await page.waitForSelector('#regstats-rs_copy_url', { visible: true });
      await page.click('#regstats-rs_copy_url');
      await page.waitForFunction(() => !!window.cedarCopiedLink, { timeout: STEP_TIMEOUT, polling: 250 });
      const copied = new URL(await page.evaluate(() => window.cedarCopiedLink));
      assert.equal(copied.searchParams.get('subtab'), 'Enrollment Dips', `the link names its tab (${copied.search})`);
      await connect(page, { tab: 'registration', search: copied.search });
      await page.waitForFunction(() =>
        window.Shiny?.shinyapp?.$inputValues?.['regstats-rs_tabs'] === 'Enrollment Dips' &&
        document.querySelector('#regstats-rs_tabs a.active')?.getAttribute('data-value') === 'Enrollment Dips' &&
        document.querySelector('#regstats-rs_tab_highlights .link-card[data-cedar-tab="Enrollment Dips"]')?.getAttribute('aria-current') === 'true',
        { timeout: STEP_TIMEOUT, polling: 250 });
    });

    await withStep(page, ['roadblocks'], 'Pathways population builds', async () => {
      await openReport(page, 'Student Pathways', 'pathways');
      // No population-campus here. That control filters cedar_programs$student_campus
      // (home campus, "Albuquerque/Main"), not the ABQ/EA section-campus codes in
      // CAMPUSES — see the two campus fields in AGENTS.md. Passing section codes
      // matched nothing and built an EMPTY population, which still renders both
      // outputs below, so this step passed while testing nothing.
      await setInput(page, 'pathways-population-population_type', 'dept');
      await setInput(page, 'pathways-population-dept_code', DEPT);
      await setInput(page, 'pathways-population-population_scope', 'all');
      await click(page, 'pathways-population-build_btn');
      await waitForOutput(page, 'Pathways population status', [
        { type: 'text', id: 'pathways-population_status', disallowed: ['Define your student population first'] },
        { type: 'text', id: 'pathways-pop_audit_ui', disallowed: ['Define your student population first'] },
      ]);
      // Both outputs render for an EMPTY population too, so the step above cannot
      // tell "built 1,400 students" from "built nothing". Assert the audit filled
      // with real counts. Read pop_audit_ui rather than population_status — the
      // latter sits on a hidden sub-tab and keeps its stale placeholder — and wait
      // for the numbers, since the "non-empty text" wait above is satisfied
      // mid-render before any count has been written.
      try {
        await page.waitForFunction(() => {
          const t = (document.getElementById('pathways-pop_audit_ui') || {}).innerText || '';
          return (t.match(/[\d,]{2,}/g) || []).length >= 4;
        }, { timeout: STEP_TIMEOUT, polling: 500 });
      } catch {
        throw new Error('population audit never filled with counts — likely an empty population');
      }
    });

    await withStep(page, ['roadblocks'], 'Pathways Roadblocks reads the attempt table', async () => {
      // Building a population never reads cedar_attempts. Exercise its consumer
      // too, so a table the module cannot read fails here, not for a dean.
      await clickSubTabIn(page, 'pathways-analysis_tabs', 'Roadblocks');
      await click(page, 'pathways-so_run');
      await waitForOutput(page, 'Roadblocks attempt outcomes', [
        { type: 'reactable', id: 'pathways-so_table' },
      ]);
      await page.waitForFunction(() => {
        const note = document.querySelector('[data-definition-id="roadblocks"][data-definition-version="2.2.0"]');
        const scope = document.getElementById('pathways-so_meta')?.innerText || '';
        const table = document.getElementById('pathways-so_table')?.innerText || '';
        return !!note && scope.includes('first tries at a course on a campus') &&
          scope.includes('two different results in one term') && /excess gap \(points\)/i.test(table) &&
          /\d+\.\d%/.test(table);
      }, { timeout: STEP_TIMEOUT, polling: 500 });
    });

    // Runs last in the Pathways block so it cannot disturb the population the
    // steps above built. Radiologic Sciences is named deliberately: its major
    // code recorded intent rather than admission before Fall 2026, so the
    // registry annotates it and the audit must say so above the outcome cards.
    // If that entry is ever retired, this step should be pointed at whichever
    // program still carries an annotation rather than deleted.
    await withStep(page, ['roadblocks'], 'population audit surfaces data semantics', async () => {
      if (synthetic) return;
      await setInput(page, 'pathways-population-population_type', 'major');
      // The Majors choice is valued by program code (RADS), never by name.
      await setInput(page, 'pathways-population-program_codes', ['RADS']);
      await setInput(page, 'pathways-population-population_scope', 'all');
      await click(page, 'pathways-population-build_btn');
      // The previous step left Roadblocks showing. innerText of a hidden bslib
      // pane is empty, so reading the audit without opening its sub-tab waits
      // for text that can never appear -- and the harness reports it as the
      // app reloading, which sends you looking at memory instead.
      await clickSubTabIn(page, 'pathways-analysis_tabs', 'Population');
      await page.waitForFunction(() => {
        const audit = document.getElementById('pathways-pop_audit_ui');
        if (!audit) return false;
        const text = audit.innerText || '';
        // The caveat has to precede the outcome cards, because it changes what
        // they mean. Position, not just presence.
        const notesAt = text.indexOf('About this data');
        const outcomesAt = text.indexOf('Major-Status Outcomes');
        return notesAt >= 0 && outcomesAt > notesAt && /intent/i.test(text);
      }, { timeout: STEP_TIMEOUT, polling: 500 });
    });

    await withStep(page, [], 'Open Seats runs', async () => {
      await openReport(page, 'Open Seats', 'open-seats');
      await setInput(page, 'seatfinder-sf_campus', CAMPUSES);
      await setInput(page, 'seatfinder-sf_term', [synthetic ? '202580' : TERM]);
      await setIfPresent(page, 'seatfinder-sf_dept', [DEPT]);
      // The synthetic run expects HIST 3010, an upper-division 4-digit course.
      // It classified as 'lower' until ISSUES.md I5 was fixed.
      await setInput(page, 'seatfinder-sf_level', ['upper']);
      await click(page, 'seatfinder-sf_button');
      await waitForOutput(page, 'Open Seats output', [
        { type: 'reactable', id: 'seatfinder-type_summary' },
        { type: 'text', id: 'seatfinder-sf_output', disallowed: ['click Find Seats'] },
      ]);
      if (synthetic) {
        // sf_output draws its column guide and tabs before the Courses table
        // fills in, so the check above can pass on the empty shell. Wait for the
        // row itself rather than reading the output once.
        await page.waitForFunction(
          () => /HIST 3010/.test(document.getElementById('seatfinder-type_summary')?.innerText || ''),
          { timeout: STEP_TIMEOUT, polling: 500 },
        );
      }
      // No Seats: the courses the other tabs leave out. Its table, or the line
      // saying every course in the scope has a seat.
      await page.evaluate(() => {
        [...document.querySelectorAll('#seatfinder-sf_output .nav-tabs a')]
          .find((a) => a.textContent.trim() === 'No Seats').click();
      });
      await page.waitForFunction(() => {
        // The output's own element has no box to test (display: contents).
        const ui = document.getElementById('seatfinder-no_seats_ui');
        const row = ui?.querySelector('#seatfinder-no_seats .rt-tbody .rt-tr');
        const none = ui?.querySelector('.empty-state');
        return !!row?.checkVisibility() || (!!none?.checkVisibility() &&
          /Every course in this scope has at least one open seat/.test(none.innerText));
      }, { timeout: STEP_TIMEOUT, polling: 500 });
    });

    await withStep(page, [], 'Cancellations runs', async () => {
      await openReport(page, 'Cancellations', 'cancellations');
      await setInput(page, 'cancellations-cn_campus', CAMPUSES);
      await setInput(page, 'cancellations-cn_term', [TERM]);
      await setIfPresent(page, 'cancellations-cn_dept', [synthetic ? 'PSYC' : DEPT]);
      // PSYC 3200 is upper-division; it classified as 'lower' until ISSUES.md
      // I5 was fixed.
      await setInput(page, 'cancellations-cn_level', ['upper']);
      await click(page, 'cancellations-cn_button');
      await waitForOutput(page, 'Cancellations output', [
        { type: 'reactable', id: 'cancellations-cn_cancelled_sections' },
        { type: 'text', id: 'cancellations-cn_output', disallowed: ['click Find Cancellations'] },
      ]);
      if (synthetic) {
        await waitForOutput(page, 'fixture cancellation rows', [
          { type: 'reactable', id: 'cancellations-cn_cancelled_sections' },
        ]);
        assert.match(await page.$eval('#cancellations-cn_cancelled_sections', el => el.innerText), /PSYC 3200/);
      }
      // By Department: one horizontal bar chart on a shared axis, or an empty
      // state when the scope has no cancelled sections.
      await page.evaluate(() => [...document.querySelectorAll('#cancellations-cn_output .nav-link')]
        .find(a => a.textContent.trim() === 'By Department').click());
      await page.waitForFunction(() => {
        const plot = document.getElementById('cancellations-cn_dept_term_plot');
        return (plot?.data?.length > 0) || !!document.querySelector('#cancellations-cn_dept_term_ui .empty-state');
      }, { timeout: STEP_TIMEOUT, polling: 500 });
      const deptBars = await page.evaluate(() => {
        const plot = document.getElementById('cancellations-cn_dept_term_plot');
        return plot?.data ? { n: plot.data.length, horizontal: plot.data.every(t => t.orientation === 'h'),
                              y: [...new Set(plot.data.flatMap(t => t.y))] } : null;
      });
      if (synthetic) assert.ok(deptBars?.horizontal && deptBars.y.includes('PSYC'), 'PSYC drawn as a horizontal department bar');
      else if (deptBars) assert.ok(deptBars.horizontal, 'department bars are horizontal on one axis');
    });

    await withStep(page, [], 'Waitlists runs', async () => {
      await openReport(page, 'Waitlists', 'waitlists');
      await setInput(page, 'waitlist-wl_campus', CAMPUSES);
      await setInput(page, 'waitlist-wl_term', [TERM]);
      await setIfPresent(page, 'waitlist-wl_dept', [synthetic ? 'NURS' : DEPT]);
      await setInput(page, 'waitlist-wl_level', ['lower']);
      await click(page, 'waitlist-wl_button');
      await waitForOutput(page, 'Waitlists output', [
        { type: 'reactable', id: 'waitlist-wl_count' },
        { type: 'text', id: 'waitlist-wl_output', disallowed: ['click Inspect Waitlists'] },
      ]);
      if (synthetic) {
        await waitForOutput(page, 'fixture waitlist demand', [
          { type: 'reactable', id: 'waitlist-wl_count' },
        ]);
        const row = await page.$eval('#waitlist-wl_count', el => el.innerText);
        assert.match(row, /NURS 2010/);
        assert.match(row, /\b140\b/, '28 distinct waiting students in each of five cohorts');
      }
    });

    await withStep(page, [], 'Gen Ed runs', async () => {
      await openReport(page, 'Gen Ed', 'gen-ed');
      await setInput(page, 'gen_ed-ge_campus', CAMPUSES);
      await setIfPresent(page, 'gen_ed-ge_dept', [DEPT]);
      await click(page, 'gen_ed-ge_button');
      await waitForOutput(page, 'Gen Ed output', [
        { type: 'plotly', id: 'gen_ed-enrl_modality' },
        { type: 'reactable', id: 'gen_ed-dept_table' },
        { type: 'text', id: 'gen_ed-summary_cards' },
      ]);
    });

    await withStep(page, ['headcount'], 'Headcount runs', async () => {
      await openReport(page, 'Headcount', 'headcount');
      // It opens on the main home campus alone (the declarations name it, so
      // the value is Banner's name for the campus, not its code).
      const campus = await (await page.waitForFunction(() => {
        const s = document.getElementById('headcount-campus')?.selectize;
        const v = s ? s.getValue() : [];
        return v.length ? v : null;
      }, { timeout: 30000, polling: 250 })).jsonValue();
      if (campus.length !== 1 || !/ABQ|Albuquerque/.test(campus[0])) {
        throw new Error(`Headcount should open on the main home campus alone: ${JSON.stringify(campus)}`);
      }
      await setInput(page, 'headcount-dept', [DEPT]);
      await click(page, 'headcount-button');
      await waitForOutput(page, 'Headcount output', [
        { type: 'plotly', id: 'headcount-undergrad_plot' },
        { type: 'plotly', id: 'headcount-grad_plot' },
      ]);
      // The strip says what was counted, read off the run, and that a
      // department is its programs' own department (ISSUES I15, fixed).
      const scope = await page.$eval('#headcount-scope_summary', (el) => el.textContent);
      // ...and names the codes behind the department, as Dept Trends does.
      for (const part of ['Counting', 'Campus', 'Terms', 'Department', "the program's owning department",
                          'Data scope for', 'Program codes:']) {
        if (!scope.includes(part)) throw new Error(`Headcount scope strip lacks "${part}": ${scope}`);
      }
    });

    await withStep(page, ['headcount'], 'Headcount combined filters render the current definition', async () => {
      // Cross-department selections must not retain the department row filter.
      await setInput(page, 'headcount-dept', []);
      await waitForIdle(page);
      await setInput(page, 'headcount-major', ['HIST']);
      await waitForIdle(page);
      await setInput(page, 'headcount-minor', ['ENGL']);
      await waitForIdle(page);
      await click(page, 'headcount-button');
      await waitForIdle(page);
      await waitForOutput(page, 'Combined Headcount output', [
        { type: 'plotly', id: 'headcount-undergrad_plot' },
      ]);
      await waitForDownloadLinks(page, 'Combined Headcount', ['headcount-download_headcount']);
      const scope = await page.$eval('#headcount-scope_summary', (el) => el.textContent);
      if (!scope.includes('History') || !scope.includes('English')) {
        throw new Error(`combined filters did not reach the scope stripe: ${scope}`);
      }
      const definition = await page.$eval(
        '#headcount-output [data-definition-id="program-headcount"]',
        (el) => ({ version: el.dataset.definitionVersion, text: el.textContent }),
      );
      if (definition.version !== '2.0.0' || !definition.text.includes('in the same term')) {
        throw new Error('combined Headcount did not render definition 2.0.0');
      }
    });

    await withStep(page, ['smoke', 'retention'], 'Course Dynamics runs', async () => {
      await openReport(page, 'Course Dynamics', 'course-dynamics');
      await setInput(page, 'cr_campus', CAMPUSES);
      await setInput(page, 'cr_course', COURSE);
      // Choosing a course must not reveal the report tabs. They wait for
      // Analyze Course, so empty headers and plots never read as a load.
      await waitForIdle(page, { timeout: 30000 });
      const tabsBeforeRun = await page.evaluate(() =>
        document.getElementById('cr_tabs')?.checkVisibility() ?? false);
      assert.equal(tabsBeforeRun, false, 'Course Dynamics tabs showed before Analyze Course');
      await click(page, 'cr_generate_button');
      await waitForOutput(page, 'Course Dynamics overview', [
        { type: 'text', id: 'cr_overview_metrics' },
        { type: 'plotly', id: 'cr_overview_enrollment_plot' },
        { type: 'plotly', id: 'cr_overview_sections_plot' },
        { type: 'plotly', id: 'cr_overview_avg_size_plot' },
      ], { all: true });
      if (synthetic) {
        // One snapshot table per campus, which is the campus policy working:
        // ABQ's 25 and EA's 15 fixture registrations stay visible as
        // themselves and are never merged into a single 40.
        const tables = await page.$$eval('#cr_overview_metrics .cedar-snapshot-table', (els) =>
          els.map((t) => ({
            caption: t.querySelector('caption')?.innerText ?? '',
            term: t.querySelector('thead th.snap-current')?.innerText ?? '',
            enrollment: [...t.querySelectorAll('tbody tr')]
              .filter((r) => /^(First day|Census|Final)/.test(r.querySelector('th')?.innerText ?? ''))
              .map((r) => r.querySelector('td.snap-current')?.innerText ?? ''),
          })));
        const byCampus = Object.fromEntries(
          tables.map((t) => [t.caption.split('\u00b7').pop().trim(), t]));
        assert.deepEqual(Object.keys(byCampus).sort(), ['ABQ', 'EA']);
        assert.match(byCampus.ABQ.term, /Fall 2020/);
        assert.ok(byCampus.ABQ.enrollment.includes('25'), `ABQ enrollment: ${byCampus.ABQ.enrollment}`);
        assert.ok(byCampus.EA.enrollment.includes('15'), `EA enrollment: ${byCampus.EA.enrollment}`);
        for (const t of tables) {
          assert.ok(!t.enrollment.includes('40'), `campus tables must not be summed: ${t.caption}`);
        }
      }

      // The drops chart and the class-list table moved to Overview (M49).
      await clickSubTabIn(page, 'cr_tabs', 'Overview');
      await waitForOutput(page, 'Course Dynamics drops and term table', [
        { type: 'plotly', id: 'cr_enrollment_drop_plot' },
        { type: 'reactable', id: 'cr_enrollment_table' },
      ], { all: true });
      const removedSubtab = await page.evaluate(() =>
        [...document.querySelectorAll('#cr_tabs a.nav-link')].some((a) => a.textContent.trim() === 'Enrollment'));
      if (removedSubtab) throw new Error('Course Dynamics still has an Enrollment subtab');

      // Section Plan reads the saved bundles. With bundles mounted, every
      // published term gets a "<term> plan" block whether the course was
      // projected, screened out or outside the monitored groups; without
      // bundles the tab says so instead of staying blank.
      await clickSubTabIn(page, 'cr_tabs', 'Section Plan');
      await waitForOutput(page, 'Course Dynamics projections', [
        { type: 'text', id: 'cr_projections_ui' },
      ]);
      const projectionsText = await page.$eval('#cr_projections_ui', (el) => el.innerText);
      assert.match(
        projectionsText,
        // Case-insensitive: the block title is upper-cased by CSS and
        // innerText reports it that way.
        /\b(Fall|Spring) \d{4} plan\b|No validated enrollment projection bundle/i,
        `Course Dynamics projections rendered neither a term plan nor the empty state: ${projectionsText.slice(0, 200)}`,
      );
      // A projected term shows its recent same-season evidence as a table
      // with rows, bound per term; a heading over an empty table is a bug.
      if (/How this plan was built/.test(projectionsText)) {
        await page.waitForFunction(
          () => document.querySelectorAll('#cr_projections_ui .rt-tbody .rt-tr').length > 0,
          { timeout: 60000, polling: 500 },
        ).catch(() => {
          throw new Error('Course Dynamics projections: a projected term rendered no evidence rows');
        });
      }
    });

    await withStep(page, ['retention'], 'Course Dynamics Retention runs with benchmarks', async () => {
      await clickSubTabIn(page, 'cr_tabs', 'Downstream');
      await waitForIdle(page, { timeout: 120000 }).catch(() => {});
      // Downstream opens on At a Glance; the retention view is Coming Back.
      await clickSubTabIn(page, 'cr_downstream_view', 'Coming Back');
      await waitForIdle(page, { timeout: 180000 }).catch(() => {});
      // The outcome-split persistence table shares the trend's definition of
      // "returned" (ISSUES.md I17); it renders before the trend is run.
      await waitForOutput(page, 'Course Dynamics persistence by outcome', [
        { type: 'plotly', id: 'cr_persistence_plot' },
        { type: 'reactable', id: 'cr_outcomes_persistence' },
      ], { all: true });
      // Group by Group: a pair of bars a group in a panel a campus, or the reason no group has
      // enough students; the counts behind it never have more back than began.
      await page.waitForFunction(
        () => document.querySelector('#cr_ret_groups-body .js-plotly-plot .main-svg, #cr_ret_groups-body .empty-state'),
        { timeout: 120000, polling: 500 },
      ).catch(() => { throw new Error('Coming Back, Group by Group: neither a chart nor a reason rendered'); });
      const groups = await page.evaluate(() => {
        const plot = document.querySelector('#cr_ret_groups-plot');
        return {
          traces: plot?.data ? plot.data.map((t) => t.name) : null,
          bars: plot?.data ? plot.data.reduce((n, t) => n + (t.y?.length || 0), 0) : 0,
          labelled: plot?.data ? plot.data.every((t) => [].concat(t.text || []).every((x) => /^\d+\.\d% of \d[\d,]*$/.test(x))) : null,
          reason: document.querySelector('#cr_ret_groups-body .empty-state')?.textContent.trim() || null,
          errors: [...document.querySelectorAll('[id^="cr_ret_groups-"].shiny-output-error')].map((el) => el.id),
        };
      });
      assert.deepEqual(groups.errors, [], `Group by Group outputs in error: ${groups.errors}`);
      if (groups.traces) {
        // A panel a campus: each draws one or both of the two bars.
        assert.ok(groups.traces.length > 0 && groups.traces.every((n) => ['Did not pass', 'Passed'].includes(n)),
          `Group by Group draws passed and did not pass (${groups.traces})`);
        assert.ok(groups.bars > 0 && groups.labelled, `each Group by Group bar names its rate and its students (${groups.bars} bars)`);
      } else {
        assert.match(groups.reason || '', /No group has/, `Group by Group says why it draws nothing (${groups.reason})`);
      }
      // Compare by: each choice redraws the section with that split's groups,
      // or says why it draws nothing.
      for (const [by, known] of [
        ['first_term', ['New first-time students', 'New transfer students', 'Continuing students', 'Start not on record']],
        ['arrival', ['Started first-time', 'Started as a transfer', 'Start not on record']],
      ]) {
        await setInput(page, 'cr_ret_groups-by', by);
        await waitForIdle(page, { timeout: 120000 }).catch(() => {});
        await page.waitForFunction(
          (groupNames) => {
            const plot = document.querySelector('#cr_ret_groups-plot');
            const drawn = plot?.data ? plot.data.flatMap((t) => [].concat(t.y || [])) : [];
            return document.querySelector('#cr_ret_groups-body .empty-state') ||
              (drawn.length > 0 && drawn.every((g) => groupNames.includes(g)));
          },
          { timeout: 120000, polling: 500 }, known,
        ).catch(() => { throw new Error(`Coming Back, Group by Group: comparing by ${by} drew neither its groups nor a reason`); });
      }
      await setInput(page, 'cr_ret_groups-by', 'classification');
      await waitForIdle(page, { timeout: 120000 }).catch(() => {});
      await setInput(page, 'cr_ret_campus', CAMPUSES);
      await setInput(page, 'cr_ret_min_n', 1);
      await click(page, 'cr_ret_run');
      await waitForIdle(page, { timeout: 180000 }).catch(() => {});
      await waitForOutput(page, 'Course Dynamics Retention benchmarks', [
        { type: 'reactable', id: 'cr_retention_table' },
        { type: 'plotly', id: 'cr_retention_benchmark_diff_plot' },
        { type: 'reactable', id: 'cr_retention_dept_table' },
        { type: 'reactable', id: 'cr_retention_college_table' },
        { type: 'reactable', id: 'cr_retention_unm_table' },
      ], { all: true });
    });

    await withStep(page, ['retention'], 'Course Dynamics Retention instructor breakout waits for the gate', async () => {
      // Instructor names sit behind the instructor-data password. A locked
      // session has the prompt, no checkbox, and a forged input changes nothing.
      const locked = await page.evaluate(() => ({
        gate: !!document.querySelector('#cr_ret_instructor_gate-gate .alert'),
        box: !!document.getElementById('cr_ret_by_instructor'),
      }));
      if (!locked.gate || locked.box) {
        throw new Error(`instructor breakout is not gated: ${JSON.stringify(locked)}`);
      }
      await setInput(page, 'cr_ret_by_instructor', true);
      await click(page, 'cr_ret_run');
      await waitForIdle(page, { timeout: 180000 }).catch(() => {});
      const leaked = await page.evaluate(() =>
        !!document.querySelector('#cr_retention_instructor_top_table .rt-table'));
      if (leaked) throw new Error('a locked session rendered the instructor retention tables');
    });

    // Opt-in: CEDAR_E2E_INSTRUCTOR_PASSWORD unlocks the gate so the breakout itself is exercised.
    if (process.env.CEDAR_E2E_INSTRUCTOR_PASSWORD) await withStep(page, ['retention'], 'Course Dynamics Retention instructor breakout runs', async () => {
      await setInput(page, 'cr_ret_instructor_gate-password', process.env.CEDAR_E2E_INSTRUCTOR_PASSWORD);
      await click(page, 'cr_ret_instructor_gate-submit');
      await waitForIdle(page, { timeout: 60000 }).catch(() => {});
      await page.waitForSelector('#cr_ret_by_instructor', { timeout: 30000 });
      await setInput(page, 'cr_ret_by_instructor', true);
      await setInput(page, 'cr_ret_min_n', 1);
      // Ticking the box must not re-render the course-only result as an
      // instructor split before Run (ISSUES.md I49).
      await waitForIdle(page, { timeout: 60000 }).catch(() => {});
      const earlyErrors = await page.evaluate(() =>
        [...document.querySelectorAll('#cr_retention_results.shiny-output-error, #cr_retention_results .shiny-output-error')]
          .map(el => el.innerText));
      if (earlyErrors.length > 0) {
        throw new Error(`retention results errored before Run: ${earlyErrors.join(' ; ')}`);
      }
      await click(page, 'cr_ret_run');
      await waitForIdle(page, { timeout: 180000 }).catch(() => {});
      await waitForOutput(page, 'Course Dynamics Retention instructor breakout', [
        { type: 'reactable', id: 'cr_retention_table' },
        { type: 'reactable', id: 'cr_retention_instructor_top_table' },
        { type: 'reactable', id: 'cr_retention_instructor_bottom_table' },
      ], { all: true });
    });

    if (synthetic) {
      await withStep(page, [], 'Fixture course shows a multi-year enrollment history', async () => {
        await setInput(page, 'cr_campus', ['ABQ']);
        await setInput(page, 'cr_course', 'SOCI 100');
        await click(page, 'cr_generate_button');
        await clickSubTabIn(page, 'cr_tabs', 'Overview');
        await waitForOutput(page, 'multi-year fixture history', [
          { type: 'plotly', id: 'cr_overview_enrollment_plot' },
        ]);
        // term_code_to_axis_label() abbreviates to a two-digit year ("Fa 18"),
        // so the fixture's four fall terms 201880-202180 read Fa 18..Fa 21.
        // Asserting "2018" here never matched and only ever timed out.
        await page.waitForFunction(() => {
          const labels = [...document.querySelectorAll('#cr_overview_enrollment_plot .xtick text')]
            .map(el => el.textContent).join(' ');
          return ['Fa 18', 'Fa 19', 'Fa 20', 'Fa 21'].every(term => labels.includes(term));
        }, { timeout: STEP_TIMEOUT, polling: 500 });
        await page.screenshot({ path: '/tmp/cedar-synthetic-demo.png', fullPage: true });
      });
    }

    await withStep(page, [], 'Usage renders', async () => {
      await openReport(page, 'Data & Usage', 'data-usage');
      await clickSubTabIn(page, 'data_usage_tabs', 'Usage & Cache');
      await waitForIdle(page, { timeout: 120000 }).catch(() => {});
      await click(page, 'refresh_usage_overview');
      await waitForIdle(page, { timeout: 120000 }).catch(() => {});
      await waitForOutput(page, 'Usage dashboard', [
        {
          type: 'text',
          id: 'usage_overview_ui',
          disallowed: ['Error loading usage data', 'Unique sessions'],
        },
        { type: 'reactable', id: 'report_type_usage_table' },
      ], { all: true });

      const overviewText = await page.evaluate(() => {
        const el = document.getElementById('usage_overview_ui');
        return el ? el.innerText : '';
      });
      if (!overviewText.includes('Active sessions')) {
        throw new Error('usage overview did not label sessions as active sessions');
      }
    });

    logResult(
      'no uncaught JS page errors',
      jsErrors.length === 0,
      jsErrors.slice(0, 3).join(' | '),
    );
    const passed = results.filter((r) => r.ok).length;
    console.log(`\n${passed}/${results.length} checks passed`);
    if (failed) throw new Error(`${failed} report checks failed`);
  } finally {
    await browser.close();
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.argv.length > 3) throw new Error('Expected one report scope');
  await runReportChecks({ scope: process.argv[2] || 'smoke' }).catch(error => {
    console.error('REPORT CHECK FAILED:', error);
    process.exitCode = 1;
  });
}
