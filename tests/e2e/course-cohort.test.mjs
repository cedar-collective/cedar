// Course Dynamics > Downstream > Against Non-Takers: the analysed course's takers against
// the students of its classification who never took it, read against the
// college's other courses (R/modules/course-cohort.R over
// build_course_cohort_context()).
//
// Asserts the subtab runs on its own when opened, on data-read defaults; an
// Update Results run renders the sections in Downstream's order and the
// tables; and the definition record reaches the page.
//
//   node tests/e2e/course-cohort.test.mjs

import { launch, connect, setInput, runAndWait, openSubTab,
         waitForIdle, requireIds, waitForSelector, waitFor } from './lib.mjs';

const COURSE = process.env.CEDAR_COURSE_X || 'HIST 1110';
const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

try {
  await connect(page, { tab: 'course-dynamics' });

  await requireIds(page, ['cr_campus', 'cr_course', 'cr_generate_button']);
  await setInput(page, 'cr_campus', ['ABQ', 'EA']);
  await setInput(page, 'cr_course', COURSE);
  await runAndWait(page, 'cr_generate_button');
  console.log(`course loaded: ${COURSE}`);

  // The comparison with non-takers is Downstream's second subtab. It runs on
  // its own when opened: the results arrive without a click.
  await openSubTab(page, 'Downstream', { timeout: 300000 });
  await openSubTab(page, 'Against Non-Takers', { timeout: 300000 });
  await waitForSelector(page, '#cr_cohort-benchmark_table .rt-table', { timeout: 300000 });
  ok(true, 'the comparison ran when its subtab opened');
  await requireIds(page, ['cr_cohort-classification', 'cr_cohort-college', 'cr_cohort-terms',
                          'cr_cohort-min_n', 'cr_cohort-comparison', 'cr_cohort-run']);

  // The controls open filled from the data, never empty.
  const defaults = await page.evaluate(() => ({
    classification: $('#cr_cohort-classification')[0].selectize.getValue(),
    college: $('#cr_cohort-college')[0].selectize.getValue(),
    terms: $('#cr_cohort-terms')[0].selectize.getValue(),
    termOptions: Object.keys($('#cr_cohort-terms')[0].selectize.options),
  }));
  ok(defaults.classification.length > 0, `classification defaults to the takers' (${defaults.classification})`);
  ok(defaults.college.length > 0, `benchmark college defaults to the course's (${defaults.college})`);
  // Terms offers every term of a type above the terms themselves, and opens
  // on the course's main term type as one choice, not on a chip a term.
  const TERM_TYPES = ['fall', 'spring', 'summer'];
  ok(defaults.terms.length === 1 && TERM_TYPES.includes(defaults.terms[0]),
     `terms open on every term of the course's main term type (${defaults.terms.join(', ')})`);
  ok(defaults.termOptions.includes(defaults.terms[0]) && defaults.termOptions.some((v) => /^\d{6}$/.test(v)),
     `terms offers term types and single terms (${defaults.termOptions.length} choices)`);

  // The settings say what each group of them changes.
  const settings = await page.evaluate(() =>
    document.getElementById('cr_cohort-terms').closest('details').textContent);
  ok(/Changes every section below/.test(settings) && /Changes Before Matching only/.test(settings) &&
     /Changes Against Similar Students, Over Time/.test(settings),
     'each group of settings names the sections it changes');

  const definition = await page.evaluate(() => {
    const note = document.querySelector('[data-definition-id="course-cohort-effect"]');
    return note ? note.getAttribute('data-definition-version') : null;
  });
  ok(definition === '2.2.0', `the tab carries the current course-cohort-effect definition (${definition})`);

  // The synthetic institution is small: a guard of one lets every group show.
  await setInput(page, 'cr_cohort-min_n', 1);
  await runAndWait(page, 'cr_cohort-run', { timeout: 300000 });
  await waitForSelector(page, '#cr_cohort-benchmark_table .rt-table', { timeout: 60000 });
  // The population and per-course tables sit in collapsed panels, and Shiny
  // renders an output inside one only once it is opened.
  await page.evaluate(() => {
    document.querySelectorAll('#cr_cohort-results details.cedar-info-panel').forEach((d) => { d.open = true; });
  });
  await waitForSelector(page, '#cr_cohort-population_table .rt-table', { timeout: 60000 });
  await waitForIdle(page);

  // textContent, not innerText: the "Who is being counted" panel is a collapsed
  // <details>, and innerText leaves collapsed content out.
  const body = await page.evaluate(() => document.getElementById('cr_cohort-results').textContent);
  ok(/shows who takes the course and how they do\. It does not show what the course causes/.test(body),
     'the page says the gaps are descriptive');
  for (const id of ['cr_cohort-population_table',
                    'cr_cohort-benchmark_table', 'cr_cohort-courses_table']) {
    const rendered = await page.evaluate((i) => !!document.querySelector(`#${i} .rt-table`), id);
    ok(rendered, `${id} rendered`);
  }

  // The similar-students sections come from the same run.
  ok(/Against Similar Students/.test(body) && /Against Other Courses/.test(body),
     'the similar-students sections are on the page');
  // Every Downstream view in the same order: the answer, over time, by
  // instructor, against other courses, then How Far to Trust It.
  // Read off the headings: a method note may name a later section.
  const headings = await page.evaluate(() =>
    [...document.querySelectorAll('#cr_cohort-results h1, #cr_cohort-results h2, #cr_cohort-results h3, #cr_cohort-results h4, #cr_cohort-results h5, #cr_cohort-results h6')]
      .map((h) => h.textContent.trim()));
  const order = ['Against Similar Students', 'Against Other Courses', 'Before Matching', 'How Far to Trust It']
    .map((h) => headings.findIndex((t) => t.startsWith(h)));
  ok(order.every((i) => i >= 0) && order.every((i, k) => k === 0 || i > order[k - 1]),
     `the sections run in Downstream's order (${order.join(', ')})`);
  await page.evaluate(() => {
    document.querySelectorAll('#cr_cohort-results details.cedar-info-panel').forEach((d) => { d.open = true; });
  });
  await waitForSelector(page, '#cr_cohort-similar_courses_table .rt-table', { timeout: 60000 });
  ok(await page.evaluate(() => !!document.querySelector('#cr_cohort-similar_courses_table .rt-table')),
     'cr_cohort-similar_courses_table rendered');
  ok(await page.evaluate(() => /Return trend/.test(
       document.querySelector('#cr_cohort-similar_courses_table .rt-thead')?.textContent || '')),
     'every course carries its return-gap trend');

  // Narrowing Terms to one term reads that term alone; the term type is then
  // put back for the runs below.
  const typeEnd = { fall: '80', spring: '10', summer: '60' }[defaults.terms[0]];
  const oneTerm = defaults.termOptions.filter((v) => /^\d{6}$/.test(v) && v.endsWith(typeEnd)).sort()[0];
  await setInput(page, 'cr_cohort-terms', [oneTerm]);
  await runAndWait(page, 'cr_cohort-run', { timeout: 300000 });
  await page.evaluate(() => {
    document.querySelectorAll('#cr_cohort-results details.cedar-info-panel').forEach((d) => { d.open = true; });
  });
  await waitForSelector(page, '#cr_cohort-population_table .rt-tbody .rt-tr', { timeout: 60000 });
  await waitForIdle(page);
  const populationTerms = await page.evaluate(() => [...new Set(
    [...document.querySelectorAll('#cr_cohort-population_table .rt-tbody .rt-tr')]
      .map((row) => row.querySelector('.rt-td')?.textContent.trim()))]);
  ok(populationTerms.length === 1, `one term chosen in Terms is the one term read (${populationTerms.join(', ')})`);
  await setInput(page, 'cr_cohort-terms', defaults.terms);

  // Comparing with similar students in Gen Ed courses: the run says so.
  ok(!/took a Gen Ed course instead/.test(body), 'the default compares with everyone else');
  await page.evaluate(() => $('#cr_cohort-comparison')[0].selectize.setValue('gen_ed'));
  await runAndWait(page, 'cr_cohort-run', { timeout: 300000 });
  await waitForIdle(page);
  const genEd = await page.evaluate(() => document.getElementById('cr_cohort-results').textContent);
  ok(/took a Gen Ed course instead/.test(genEd), 'the Gen Ed comparison names whom it compared');

  // The Gen Ed benchmark: the courses these students take most stand in for
  // the college's, the college controls step aside, and the page names it.
  ok(await page.evaluate(() => /Against the College's Courses/.test(document.getElementById('cr_cohort-results').textContent)),
     'the default benchmark is the college\'s courses');
  // Settings is a collapsed panel: open it, so the choice is made as a reader makes it.
  await page.evaluate(() => {
    document.getElementById('cr_cohort-benchmark').closest('details').open = true;
  });
  ok(await page.evaluate(() => document.getElementById('cr_cohort-college').closest('.shiny-input-container').checkVisibility()),
     'the benchmark college shows while the benchmark is a college\'s');
  await page.click('input[name="cr_cohort-benchmark"][value="gen_ed"]');
  await waitFor(page, () => Shiny.shinyapp.$inputValues['cr_cohort-benchmark'] === 'gen_ed' &&
    !document.getElementById('cr_cohort-college').closest('.shiny-input-container').checkVisibility());
  ok(await page.evaluate(() => !document.getElementById('cr_cohort-college').closest('.shiny-input-container').checkVisibility()),
     'choosing the Gen Ed benchmark hides the benchmark college and levels');
  await runAndWait(page, 'cr_cohort-run', { timeout: 300000 });
  await waitForSelector(page, '#cr_cohort-benchmark_table .rt-table', { timeout: 60000 });
  await waitForIdle(page);
  const genEdBenchmark = await page.evaluate(() => document.getElementById('cr_cohort-results').textContent);
  ok(/Against the Gen Ed Courses They Take Most/.test(genEdBenchmark) &&
     /other Gen Ed courses these students take most/.test(genEdBenchmark),
     'the Gen Ed benchmark names its courses in the heading and the sentence');

  // Instructor names sit behind the gate: a session that has not unlocked it
  // sees the prompt, never the by-instructor table.
  ok(await page.evaluate(() => !document.querySelector('#cr_cohort-similar_instructors_table')),
     'the by-instructor table is not rendered without the instructor password');

  const shot = '/tmp/cedar-course-cohort.png';
  await page.screenshot({ path: shot, fullPage: true });
  console.log(`screenshot: ${shot}`);

  ok(jsErrors.length === 0, `no uncaught JS errors (${jsErrors.join(' ; ') || 'none'})`);
} finally {
  await browser.close();
}

console.log(fail.length ? `\n${fail.length} FAILED` : '\nall passed');
process.exit(fail.length ? 1 : 0);
