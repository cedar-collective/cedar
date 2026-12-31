// Course Dynamics deep-link regression.
// Verifies the browser -> ordered restore -> shared server run-trigger path.
import {
  launch, connect, waitFor, waitForIdle, waitForSelector,
} from './lib.mjs';

const COURSE = process.env.CEDAR_SMOKE_COURSE || 'CHEM 1215L';
// Taught at branch campuses only; not checked when another data set's course is named.
const BRANCH_COURSE = process.env.CEDAR_SMOKE_COURSE ? null : 'HLSC 1510';
const SEARCH = [
  'tab=course-dynamics',
  'autorun=true',
  'campus=ABQ,EA',
  `course=${encodeURIComponent(COURSE)}`,
].join('&');

(async () => {
  const { browser, page, jsErrors } = await launch();

  try {
    await connect(page, { tab: 'course-dynamics', search: SEARCH });

    const restored = await waitFor(page, (expectedCourse) => {
      const course = document.getElementById('cr_course');
      const campus = document.getElementById('cr_campus');
      if (!course?.selectize || !campus?.selectize) return false;
      const rawCampuses = campus.selectize.getValue();
      const campuses = Array.isArray(rawCampuses) ? rawCampuses : [rawCampuses];
      return course.selectize.getValue() === expectedCourse &&
        campuses.length === 2 &&
        campuses.includes('ABQ') && campuses.includes('EA');
    }, { timeout: 30000, interval: 250, args: [COURSE] });
    if (!restored) {
      const actual = await page.evaluate(() => {
        const course = document.getElementById('cr_course');
        const campus = document.getElementById('cr_campus');
        return {
          course: course?.selectize?.getValue() ?? null,
          campus: campus?.selectize?.getValue() ?? null,
          linkBootstrap: Shiny?.shinyapp?.$inputValues?.cedar_link_bootstrap ?? null,
          url: window.location.href,
        };
      });
      throw new Error(`deep-link filters were not restored: ${JSON.stringify(actual)}`);
    }

    const linkBootstrapped = await waitFor(page, () =>
      !!Shiny?.shinyapp?.$inputValues?.cedar_link_bootstrap?.search,
    { timeout: 30000, interval: 250 });
    if (!linkBootstrapped) throw new Error('browser link controller never bootstrapped');

    await waitForSelector(page, '#cr_overview_metrics .cedar-snapshot-table', { timeout: 120000 });
    await waitForSelector(page,
      '#cr_overview_enrollment_plot.js-plotly-plot, #cr_overview_enrollment_plot .js-plotly-plot',
      { timeout: 120000 });
    await waitForSelector(page,
      '#cr_overview_sections_plot.js-plotly-plot, #cr_overview_sections_plot .js-plotly-plot',
      { timeout: 120000 });
    await waitForSelector(page,
      '#cr_overview_avg_size_plot.js-plotly-plot, #cr_overview_avg_size_plot .js-plotly-plot',
      { timeout: 120000 });

    const overlayCleared = await waitFor(page, () => {
      const overlay = document.getElementById('cr-loading-overlay');
      return !!overlay && getComputedStyle(overlay).display === 'none';
    }, { timeout: 30000, interval: 250 });
    if (!overlayCleared) throw new Error('Course Dynamics loading overlay did not clear');
    if (jsErrors.length > 0) throw new Error(`uncaught page errors: ${jsErrors.join(' | ')}`);

    console.log(`PASS  Course Dynamics deep link autoruns: ${COURSE}`);

    // The Passing tab: every section renders, none stops with an error. The DFW
    // by Term table read the class list without the graded edge and showed
    // Shiny's error from 2026-10-16 to 2026-11-13 (ISSUES I59).
    const dfwTab = await page.evaluate(() => {
      const link = [...document.querySelectorAll('a.nav-link, a[data-toggle="tab"], a[data-bs-toggle="tab"]')]
        .find((a) => a.textContent.trim() === 'Passing');
      if (link) link.click();
      return !!link;
    });
    if (!dfwTab) throw new Error('Course Dynamics has no Passing tab');
    // The table's rows, or a section's error, whichever comes first.
    await waitFor(page, () => !!document.querySelector('#cr_outcomes_dfw_trend .rt-tbody .rt-tr') ||
      !!document.querySelector('#cr_dfw_tab_content .shiny-output-error'), { timeout: 120000, interval: 250 });
    const dfwErrors = await page.$$eval('#cr_dfw_tab_content .shiny-output-error',
      (els) => els.map((el) => `${el.id || '(no id)'}: ${el.innerText.trim().slice(0, 160)}`));
    if (dfwErrors.length > 0) throw new Error(`Passing tab sections failed: ${dfwErrors.join(' | ')}`);
    await waitForSelector(page,
      '#dfw_by_term_plot.js-plotly-plot, #dfw_by_term_plot .js-plotly-plot', { timeout: 120000 });
    // The DFW by Term table is in the folded "Data behind the chart" panel
    // under the term chart since 2026-11-30, and a folded row is not shown:
    // open the fold (ISSUES I111). The tab is drawn again while it settles,
    // which closes the fold, so it is opened until a row shows.
    const tableShown = await waitFor(page, () => {
      const fold = document.getElementById('cr_dfw_trend_ui')?.closest('details');
      if (fold && !fold.open) fold.open = true;
      return !!document.querySelector('#cr_outcomes_dfw_trend .rt-tbody .rt-tr')?.checkVisibility();
    }, { timeout: 120000, interval: 250 });
    if (!tableShown) throw new Error('the DFW by Term table did not show once its fold was opened');
    console.log(`PASS  Course Dynamics Passing tab renders every section: ${COURSE}`);

    // Passed leads, and with the two ways not to pass it is every attempt.
    const parts = await page.evaluate(() => {
      const gd = document.querySelector('#dfw_by_term_plot.js-plotly-plot, #dfw_by_term_plot .js-plotly-plot');
      const named = (re) => gd.data.find((trace) => re.test(trace.name));
      const passed = gd.data[0];
      const camp = passed.name.replace(/Passed %$/, '');
      const rest = [named(new RegExp(`^${camp}D, F or other`)), named(new RegExp(`^${camp}Withdrew late`))];
      return { first: passed.name, sums: passed.x.map((x, i) =>
        passed.y[i] + rest.reduce((sum, trace) => sum + trace.y[trace.x.indexOf(x)], 0)) };
    });
    if (!/Passed %$/.test(parts.first) || !parts.sums.length || parts.sums.some((s) => Math.abs(s - 100) > 0.21)) {
      throw new Error(`the Passing chart's three parts are not 100% led by Passed: ${JSON.stringify(parts)}`);
    }
    console.log(`PASS  Course Dynamics Passing chart leads with Passed, its three parts 100%: ${COURSE}`);

    // Term types under the term chart: Fall and Spring to begin with, so the
    // chart has no summer term; ticking Summer adds them. The DFW by Term
    // table reads the same terms.
    const ticked = await page.$$eval('#cr_dfw_term_type input:checked', (els) => els.map((el) => el.value));
    if (ticked.join(',') !== 'fall,spring') {
      throw new Error(`DFW term types open as "${ticked.join(',')}", not fall,spring`);
    }
    const termLabels = () => page.evaluate(() => {
      const gd = document.querySelector('#dfw_by_term_plot.js-plotly-plot, #dfw_by_term_plot .js-plotly-plot');
      return (gd?.data || []).flatMap((trace) => (trace.x || []).map(String));
    });
    const tableTerms = () => page.$$eval('#cr_outcomes_dfw_trend .rt-tbody .rt-tr',
      (rows) => rows.map((row) => row.innerText).join(' ').match(/\b20\d\d(10|60|80)\b/g) || []);
    if ((await termLabels()).some((x) => x.startsWith('Su'))) {
      throw new Error('DFW term chart draws a summer term with Summer unticked');
    }
    if ((await tableTerms()).some((t) => t.endsWith('60'))) {
      throw new Error('DFW by Term table lists a summer term with Summer unticked');
    }
    // The Passing tab's overlay stays until every chart on it is drawn: a person
    // waits for it to lift, and so does the click.
    await waitForIdle(page);
    await page.click('#cr_dfw_term_type input[value="summer"]');
    const summerDrawn = await waitFor(page, () => {
      const gd = document.querySelector('#dfw_by_term_plot.js-plotly-plot, #dfw_by_term_plot .js-plotly-plot');
      return (gd?.data || []).some((trace) => (trace.x || []).some((x) => String(x).startsWith('Su')));
    }, { timeout: 60000, interval: 250 });
    if (!summerDrawn) throw new Error('ticking Summer drew no summer term on the DFW term chart');
    console.log(`PASS  Course Dynamics DFW term types choose the chart's terms: ${COURSE}`);

    // A course with no student on the campus chosen gets a sentence naming the
    // campuses it does have, never tabs of headings over nothing (ISSUES I147).
    if (BRANCH_COURSE) {
      await connect(page, { tab: 'course-dynamics',
        search: `tab=course-dynamics&autorun=true&campus=ABQ&course=${encodeURIComponent(BRANCH_COURSE)}` });
      await waitForSelector(page, '#cr_nothing_here .empty-state', { timeout: 60000 });
      const nothing = await page.evaluate(() => ({
        text: document.getElementById('cr_nothing_here').innerText,
        tabs: !!document.getElementById('cr_tabs')?.checkVisibility(),
      }));
      if (!nothing.text.includes(BRANCH_COURSE) || !/It has students at: \S/.test(nothing.text) || nothing.tabs) {
        throw new Error(`a course not taught on the campus chosen: ${JSON.stringify(nothing)}`);
      }
      console.log(`PASS  Course Dynamics says where a course is taught when the campus chosen has none: ${BRANCH_COURSE}`);
    }
  } catch (error) {
    await page.screenshot({ path: '/tmp/cedar-course-dynamics-deeplink-failure.png' })
      .catch(() => {});
    throw error;
  } finally {
    await browser.close();
  }
})().catch((error) => {
  console.error('COURSE DYNAMICS DEEP-LINK ERROR:', error);
  process.exit(1);
});
