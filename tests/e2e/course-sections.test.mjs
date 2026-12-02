// Course Dynamics > Overview > Grading Across Sections: one course's sections
// against the course's own DFW rate, a row a term
// (R/modules/course-section-spread.R over build_course_section_spread()).
//
// Asserts that a course with many sections draws a row a term with a dot a
// section and the course's mark; that the table behind the chart has the
// chart's rows and its counts of sections outside chance are the coloured
// dots; that the Term type control narrows it; that with the instructor gate
// closed no dot names who taught it and the panel for it holds the password
// prompt and no table (and no CRN is written at all); and that a course of
// one section a term says there is nothing to set side by side. With
// CEDAR_E2E_INSTRUCTOR_PASSWORD set it also opens the gate: every dot then
// says who taught it and the panel lists the sections drawn. Reads
// institutional data.
//
//   node tests/e2e/course-sections.test.mjs
//   CEDAR_SECTIONS_COURSE=... CEDAR_ONE_SECTION_COURSE=... node tests/e2e/course-sections.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, waitForSelector, readReactable, colIndex,
         outputsInError, setInput, click } from './lib.mjs';

const COURSE = process.env.CEDAR_SECTIONS_COURSE || 'ENGL 1110';
const ONE_SECTION_COURSE = process.env.CEDAR_ONE_SECTION_COURSE || 'MATH 321';
const NS = 'cr_sections-';
const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const num = (s) => Number(String(s).replace(/[^0-9.]/g, ''));

// Load a course through a deep link, so the app's own restore fills the picker
// and runs the report (see later-course.test.mjs for why not set cr_course).
async function loadCourse(page, course) {
  await connect(page, {
    tab: 'course-dynamics',
    search: ['tab=course-dynamics', 'autorun=true', 'campus=ABQ,EA',
             `course=${encodeURIComponent(course)}`].join('&'),
  });
  const restored = await waitFor(page, (c) =>
    document.getElementById('cr_course')?.selectize?.getValue() === c,
  { timeout: 60000, args: [course] });
  if (!restored) throw new Error(`the deep link did not restore ${course} into the course picker`);
  await waitForSelector(page, '#cr_overview_metrics .cedar-snapshot-table', { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  console.log(`course loaded: ${course}`);
}

// The chart as drawn: its rows, the dots of each legend entry, the course's marks.
const readStrip = (page) => page.evaluate((id) => {
  const el = document.getElementById(id);
  if (!el || !el.data) return null;
  const marks = el.data.find((t) => t.name === "The course's rate that term");
  const dots = el.data.filter((t) => t !== marks);
  return {
    rows: el.layout.yaxis.categoryarray || [],
    marks: (marks?.y || []).length,
    dots: Object.fromEntries(dots.map((t) => [t.name, (t.y || []).length])),
    dotRows: [...new Set(dots.flatMap((t) => [...(t.y || [])]))],
    hover: [marks, ...dots].flatMap((t) => [...(t?.hovertext || [])]).join(' | '),
    dotHover: dots.flatMap((t) => [...(t.hovertext || [])]),
  };
}, `${NS}strip`);

const setTermType = async (page, type) => {
  await page.click(`#cr_overview_term_type input[value="${type}"]`);
  await waitForIdle(page, { timeout: 120000 });
};

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

try {
  await loadCourse(page, COURSE);
  await waitForSelector(page, `#${NS}body`, { timeout: 120000 });
  await requireIds(page, [`${NS}body`, `${NS}method`]);
  await setTermType(page, 'fall');
  ok(await waitFor(page, (id) => !!document.querySelector(`#${id} svg.main-svg`), { timeout: 120000, args: [`${NS}strip`] }),
     `the sections chart rendered for ${COURSE}`);
  await requireIds(page, [`${NS}strip`, `${NS}terms`]);

  const fall = await readStrip(page);
  ok(fall && fall.rows.length > 0 && fall.rows.every((r) => /^Fall \d{4}/.test(r)),
     `Fall draws a row a fall term (${fall?.rows.length}: ${fall?.rows.slice(-2).join(', ')})`);
  ok(fall.marks === fall.rows.length, `each row has the course's mark (${fall.marks} and ${fall.rows.length})`);
  ok(fall.dotRows.length === fall.rows.length, `each row has sections (${fall.dotRows.length})`);
  const nDots = Object.values(fall.dots).reduce((a, b) => a + b, 0);
  ok(nDots >= 3 * fall.rows.length, `a row has three sections or more (${nDots} dots in ${fall.rows.length} rows)`);
  ok(!/CRN/.test(fall.hover), 'no CRN is written');
  ok(!/Taught by|No instructor recorded/.test(fall.hover), 'no dot says who taught it while the instructor gate is closed');
  // Who taught each section: a folded panel holding the gate, and no table.
  await page.evaluate((id) => { const d = document.getElementById(id)?.closest('details'); if (d) d.open = true; }, `${NS}taught`);
  const gated = await waitFor(page, (ns) => !!document.querySelector(`#${ns}taught #${ns}instructor_gate-gate .alert`),
    { timeout: 60000, args: [NS] });
  ok(gated, 'the panel for who taught each section holds the instructor gate');
  const gate = gated ? await page.$eval(`#${NS}instructor_gate-gate`, (el) => el.innerText.replace(/\s+/g, ' ')) : '';
  ok(/instructors who taught these sections/.test(gate), `the gate says what it holds back (${gate.slice(0, 80)})`);
  ok(!(await page.$(`#${NS}taught_table .rt-tbody .rt-tr`)), 'and no section is listed with an instructor');

  // The table behind the chart: the chart's rows, and its counts of sections
  // outside chance are the coloured dots.
  await page.evaluate((id) => { const d = document.getElementById(id)?.closest('details'); if (d) d.open = true; }, `${NS}terms`);
  const table = await readReactable(page, `${NS}terms`, { limit: 60 });
  const at = (name) => colIndex(table.headers, name);
  ok(table.rows?.length === fall.rows.length, `the table lists the chart's terms (${table.rows?.length})`);
  const sum = (name) => (table.rows || []).reduce((a, r) => a + num(r[at(name)]), 0);
  ok(sum('Sections drawn') === nDots, `its sections are the dots drawn (${sum('Sections drawn')} and ${nDots})`);
  ok(sum('Higher than chance allows') === (fall.dots['Higher than chance allows'] || 0) &&
     sum('Lower than chance allows') === (fall.dots['Lower than chance allows'] || 0),
     `its sections outside chance are the coloured dots (${sum('Higher than chance allows')} higher, ${sum('Lower than chance allows')} lower)`);
  const rateOff = (table.rows || []).filter((r) => {
    const [lo, mid, hi] = [num(r[at('Lowest section')]), num(r[at("The course's DFW rate")]), num(r[at('Highest section')])];
    return !(lo <= mid && mid <= hi);
  });
  ok(rateOff.length === 0, `the course's rate sits between its lowest and highest section (${rateOff.length} off)`);

  // The finding leads with the figure, in points, for the term type shown.
  const cards = await page.$$eval(`#${NS}body .finding-card`, (cs) => cs.map((c) => ({
    title: c.querySelector('.finding-card-title')?.textContent.trim() || '',
    figure: c.querySelector('.finding-card-headline .stat-num')?.textContent.trim() || '',
    notes: [...c.querySelectorAll('.stat-compare')].map((n) => n.textContent.replace(/\s+/g, ' ').trim()).join(' | '),
  })));
  ok(cards.length >= 1 && cards.every((c) => /^[0-9]+\.[0-9]$/.test(c.figure)),
     `a finding gives how far apart the sections sit, in points (${cards.map((c) => `${c.title}: ${c.figure}`).join(' | ')})`);
  ok(cards.every((c) => /^fall terms/i.test(c.title)), 'under Fall, the findings are the fall terms\'');
  ok(cards.every((c) => /over \d+ terms?\./.test(c.notes) &&
                        /(spreading|consolidating|no clear change|too few terms for a direction)/.test(c.notes)),
     `each says over how many terms and what the spread is doing (${cards[0]?.notes})`);

  // Every term type together draws more rows, and a spring row among them.
  await setTermType(page, 'all');
  const all = await readStrip(page);
  ok(all.rows.length > fall.rows.length && all.rows.some((r) => /^Spring/.test(r)),
     `All draws every term type (${all.rows.length} rows)`);

  const method = await page.$eval(`#${NS}method`, (el) => el.textContent.replace(/\s+/g, ' '));
  ok(/terms are drawn/.test(method) && /95% range/.test(method) && /A dot names no one/.test(method) &&
     /behind the instructor password/.test(method),
     'the method note says which terms are drawn, what the colour means and that a name needs the instructor password');
  const errors = await outputsInError(page, NS);
  ok(errors.length === 0, `no output is in error (${errors.join('; ')})`);

  // Opt-in: CEDAR_E2E_INSTRUCTOR_PASSWORD opens the gate, so the names
  // themselves are exercised. No name is printed.
  if (process.env.CEDAR_E2E_INSTRUCTOR_PASSWORD) {
    await page.evaluate((id) => { const d = document.getElementById(id)?.closest('details'); if (d) d.open = true; }, `${NS}taught`);
    await setInput(page, `${NS}instructor_gate-password`, process.env.CEDAR_E2E_INSTRUCTOR_PASSWORD);
    await click(page, `${NS}instructor_gate-submit`);
    const listed = await waitFor(page, (ns) => !!document.querySelector(`#${ns}taught_table .rt-tbody .rt-tr`),
      { timeout: 60000, args: [NS] });
    ok(listed, 'with the gate open, the panel lists the sections in place of the prompt');
    await waitForIdle(page, { timeout: 120000 });
    const named = await readStrip(page);
    ok(named.dotHover.length > 0 && named.dotHover.every((h) => /<br>(Taught by [^<]+|No instructor recorded)<br>/.test(h)),
       `every dot says who taught it, or that no instructor is recorded (${named.dotHover.length} dots)`);
    ok(named.dotHover.some((h) => /<br>Taught by /.test(h)), 'and at least one names an instructor');
    ok(!/CRN/.test(named.hover), 'still no CRN is written');
    const taught = await page.evaluate((id) => {
      const state = window.Reactable?.getState?.(id);
      return { rows: (state?.data || []).length, columns: Object.keys((state?.data || [])[0] || {}) };
    }, `${NS}taught_table`);
    ok(taught.rows === named.dotHover.length && taught.columns.includes('instructor') && !taught.columns.includes('crn'),
       `the panel lists the sections drawn, each with its instructor and no CRN (${taught.rows} rows)`);
  }

  // A course with one section a term has nothing to set side by side, and says so.
  await loadCourse(page, ONE_SECTION_COURSE);
  await waitForSelector(page, `#${NS}body`, { timeout: 120000 });
  await waitForIdle(page, { timeout: 120000 });
  const empty = await page.$eval(`#${NS}body`, (el) => el.innerText.replace(/\s+/g, ' '));
  ok(/No term shown here had 3 sections of 10 or more graded students/.test(empty),
     `${ONE_SECTION_COURSE} says it has no sections to set side by side`);
  ok(!(await page.$(`#${NS}strip svg.main-svg`)), 'and draws no chart');

  ok(jsErrors.length === 0, `no uncaught JS errors (${jsErrors.join(' ; ') || 'none'})`);
} finally {
  await browser.close();
}

console.log(fail.length ? `\n${fail.length} FAILED` : '\nall passed');
process.exit(fail.length ? 1 : 0);
