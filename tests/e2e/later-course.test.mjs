// Course Dynamics > Downstream > Next Courses (Later Course in code): of the analysed course's
// students, how many took a later course within the window, when, and how they
// did in it (R/modules/later-course.R over build_later_course()).
//
// Asserts the subtab opens on a later course already chosen and runs on its
// own, the picker offers the later course with its share, a run renders
// the two rates with the counts behind them, the per-term chart, sentences and
// table read one term type at a time, and nothing that names an instructor is
// on the page while the instructor gate is closed.
//
//   node tests/e2e/later-course.test.mjs

// The pickers' ids are built per slot (paste0("course_y_", slot), later-course.R):
// check-ids-ignore: cr_later-course_y_next

import { launch, connect, setInput, runAndWait, openSubTab, waitFor,
         waitForIdle, requireIds, waitForSelector, readReactable, LEGEND_TREND_WORD } from './lib.mjs';

const COURSE_X = process.env.CEDAR_COURSE_X || 'HIST 1110';
const COURSE_Y = process.env.CEDAR_COURSE_Y || 'HIST 1120';
const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

try {
  // Load the course through a deep link, so the app's own restore fills the
  // course picker and runs the report. Setting cr_course directly loses the
  // value on the first session after a restart: the picker's server-side
  // initialisation lands afterwards and clears it, and Downstream, which reads
  // the picker, then shows its empty state.
  await connect(page, {
    tab: 'course-dynamics',
    search: ['tab=course-dynamics', 'autorun=true', 'campus=ABQ,EA',
             `course=${encodeURIComponent(COURSE_X)}`].join('&'),
  });
  const restored = await waitFor(page, (course) =>
    document.getElementById('cr_course')?.selectize?.getValue() === course,
  { timeout: 60000, args: [COURSE_X] });
  if (!restored) throw new Error(`the deep link did not restore ${COURSE_X} into the course picker`);
  await waitForSelector(page, '#cr_overview_metrics .cedar-snapshot-table', { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  console.log(`course loaded: ${COURSE_X}`);

  // Next Courses opens on a later course already chosen, and runs on it with
  // no click: neither of the subtabs that read the choice opens empty.
  await openSubTab(page, 'Downstream', { timeout: 300000 });
  await openSubTab(page, 'Next Courses', { timeout: 300000 });
  await waitForSelector(page, '#cr_later-picker_next .selectize-control', { timeout: 120000, nonEmpty: false });
  await requireIds(page, ['cr_later-course_y_next', 'cr_later-window_terms', 'cr_later-min_n',
                          'cr_later-update', 'cr_later-results']);

  const definition = await page.evaluate(() => {
    const note = document.querySelector('[data-definition-id="downstream-outcomes"]');
    return note ? note.getAttribute('data-definition-version') : null;
  });
  ok(definition === '1.1.0', 'the tab carries the current downstream-outcomes definition');

  const opening = await waitFor(page, () =>
    ($('#cr_later-course_y_next')[0]?.selectize?.getValue() || []).length > 0,
  { timeout: 120000 });
  ok(opening, 'the picker opens on a later course');
  await waitForSelector(page, '#cr_later-results .stat-row', { timeout: 300000 });
  ok(true, 'the view ran on it without a click');

  // The picker lists each later course with how many students took it and the
  // share that is of those who could have.
  const offered = await page.evaluate(() => {
    const s = $('#cr_later-course_y_next')[0].selectize;
    return Object.values(s.options).map((o) => ({ value: o.value, label: o.label }));
  });
  const choice = offered.find((o) => o.value === COURSE_Y);
  ok(offered.length > 0, `the picker offers later courses (${offered.length})`);
  ok(!!choice, `the picker offers ${COURSE_Y}`);
  ok(!!choice && /— [\d,]+ students \(\d+\.\d%\)$/.test(choice.label),
     `its label carries the count and the share (${choice ? choice.label : 'not offered'})`);

  await setInput(page, 'cr_later-course_y_next', [COURSE_Y]);
  await setInput(page, 'cr_later-min_n', 5);
  await runAndWait(page, 'cr_later-update', { timeout: 300000 });
  // The per-term table sits in a collapsed "Each term" panel, and Shiny
  // renders an output inside one only once it is opened.
  await page.evaluate(() => {
    document.querySelectorAll('#cr_later-results details.cedar-info-panel').forEach((d) => { d.open = true; });
  });
  await waitForSelector(page, '#cr_later-term_table .rt-table', { timeout: 120000 });
  await waitForIdle(page);

  const body = await page.evaluate(() => document.getElementById('cr_later-results').innerText);
  const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const X = esc(COURSE_X);
  const Y = esc(COURSE_Y);

  // The number up front, and its arithmetic open right below it.
  ok(new RegExp(`took ${Y} within 3 regular terms`, 'i').test(body),
     'the result opens with the share who took the later course within the window');
  ok(new RegExp(`of them passed ${Y}`, 'i').test(body),
     'and the pass rate among those who took it');
  ok(/[\d,]+ of [\d,]+ who could have/.test(body) && /[\d,]+ of [\d,]+ with a grade/.test(body),
     'each rate is shown with its count and denominator');
  const steps = await page.evaluate(() =>
    [...document.querySelectorAll('#cr_later-results .stat-row table tr')].map((tr) => tr.innerText.trim()));
  ok(steps.length >= 4, `the counts behind the rates are open under them (${steps.length} rows)`);
  ok(!(await page.evaluate(() => !!document.querySelector('#cr_later-results details .stat-row'))),
     'the rates and their counts are never collapsed');

  for (const heading of ['Over Time', `Results in ${COURSE_Y} by Grade in ${COURSE_X}`,
                         `When They Took ${COURSE_Y}`, `By Instructor in ${COURSE_X}`,
                         'How Far to Trust It', 'Course Order']) {
    ok(new RegExp(esc(heading), 'i').test(body), `section "${heading}" is on the page`);
  }

  // When They Took gives each step's pass rate with its denominator: "x% of n"
  // for a step with enough graded students, a dash for one without.
  const timing = await page.evaluate((title) => {
    const section = [...document.querySelectorAll('.cedar-dashboard-subsection')]
      .find((s) => s.querySelector('.cedar-dashboard-subsection-title')?.textContent.trim() === title);
    if (!section) return null;
    const heads = [...section.querySelectorAll('.rt-th')].map((h) => h.innerText.trim());
    const col = heads.findIndex((h) => /^Passed /i.test(h));
    const cells = [...section.querySelectorAll('.rt-tbody .rt-tr')]
      .map((tr) => tr.querySelectorAll('.rt-td')[col]?.innerText.trim() || '');
    return { heads, col, cells };
  }, `When They Took ${COURSE_Y}`);
  ok(timing && timing.col >= 0 && timing.cells.length > 0 &&
     timing.cells.every((c) => /^\d+(\.\d)?% of [\d,]+$/.test(c) || c === '\u2014') &&
     timing.cells.some((c) => c !== '\u2014'),
     `When They Took gives each step's pass rate of its graded students (${timing ? timing.cells.join(' | ') : 'no section'})`);

  // Over Time reads one term type at a time: one box ticked, and every row of
  // the table and every sentence under the chart is of that term type.
  const ticked = await page.evaluate(() =>
    [...document.querySelectorAll('#cr_later-term_type input:checked')].map((i) => i.value));
  ok(ticked.length === 1, `Over Time opens on one term type (${ticked.join(', ')})`);
  const terms = await readReactable(page, 'cr_later-term_table', { limit: 200 });
  const termCol = terms.headers.findIndex((h) => new RegExp(`^Term of ${X}$`, 'i').test(h));
  ok(termCol >= 0, `the per-term table has a "Term of ${COURSE_X}" column (${terms.headers.join(' | ')})`);
  ok(terms.rows.length > 0 &&
     terms.rows.every((r) => r[termCol].toLowerCase().startsWith(ticked[0])),
     `every row is a ${ticked[0]} term (${terms.rows.length} rows)`);
  ok(await page.evaluate(() => !!document.querySelector(
       '#cr_later-trend_plot.js-plotly-plot svg.main-svg, #cr_later-trend_plot .js-plotly-plot svg.main-svg')),
     'the per-term chart rendered');
  // The chart names its lines and words no trend: no legend name ends in a
  // verdict, and no sentence sits under it.
  const legend = await page.evaluate(() => {
    const r = document.getElementById('cr_later-trend_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return (p?.data || []).map((d) => d.name);
  });
  ok(legend.length > 0 && legend.every((n) => !LEGEND_TREND_WORD.test(n)),
     `each line is named for what it draws, with no trend word (${legend.join(' | ')})`);
  const under = await page.$eval('#cr_later-trend_status', (el) => el.innerText.trim());
  ok(under === '', `no sentence under the chart (${under.slice(0, 60)})`);

  // Ticking every term type adds the other terms' rows.
  const types = await page.evaluate(() =>
    [...document.querySelectorAll('#cr_later-term_type input')].map((i) => i.value));
  if (types.length > 1) {
    await setInput(page, 'cr_later-term_type', types);
    await waitForIdle(page);
    const all = await readReactable(page, 'cr_later-term_table', { limit: 200 });
    const seen = new Set(all.rows.map((r) => r[termCol].split(' ')[0].toLowerCase()));
    ok(seen.size > 1, `with every term type ticked the table holds ${[...seen].join(', ')} terms`);
  } else {
    console.log(`skip the course has one term type (${types.join(', ')})`);
  }

  // Instructor names sit behind the gate: a session that has not unlocked it
  // sees the prompt where the table would be, and no instructor column.
  await requireIds(page, ['cr_later-instructor_gate-gate']);
  const gate = await page.evaluate(() =>
    document.getElementById('cr_later-instructor_gate-gate').innerText);
  ok(/Access (Restricted|Unavailable)/.test(gate), 'the instructor section shows the gate');
  const headers = await page.evaluate(() =>
    [...document.querySelectorAll('#cr_later-results .rt-th')].map((h) => h.innerText.trim()));
  ok(!headers.some((h) => /^Instructor in/i.test(h)),
     'no table has an instructor column without the instructor password');
  ok(!/Did the Two Largest Instructor Groups Start Alike/i.test(body),
     'the instructor balance check is not rendered either');

  const shot = '/tmp/cedar-later-course.png';
  await page.screenshot({ path: shot, fullPage: true });
  console.log(`screenshot: ${shot}`);

  ok(jsErrors.length === 0, `no uncaught JS errors (${jsErrors.join(' ; ') || 'none'})`);
} finally {
  await browser.close();
}

console.log(fail.length ? `\n${fail.length} FAILED` : '\nall passed');
process.exit(fail.length ? 1 : 0);
