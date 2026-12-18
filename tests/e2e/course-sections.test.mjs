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
// Then Course Dynamics > DFW > Instructors Term by Term
// (R/modules/course-instructor-gap.R), the same payload with an instructor as
// the unit: it opens on one term type, the one with the most students; its
// line chart draws the gap beyond chance and what chance alone gives for that
// type's terms, the same terms as its dots and its table; the card gives the
// gap in points, both figures drawn under it and a verdict; the term type
// switches the lines; the tab's grade rule redraws it without losing the term
// type; no dot names anyone with the gate closed; and the one-section course
// has no instructors to set side by side.
//
//   node tests/e2e/course-sections.test.mjs
//   CEDAR_SECTIONS_COURSE=... CEDAR_ONE_SECTION_COURSE=... node tests/e2e/course-sections.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, waitForSelector, readReactable, colIndex,
         outputsInError, setInput, click } from './lib.mjs';

const COURSE = process.env.CEDAR_SECTIONS_COURSE || 'ENGL 1110';
const ONE_SECTION_COURSE = process.env.CEDAR_ONE_SECTION_COURSE || 'MATH 321';
const NS = 'cr_sections-';
const GAP = 'cr_instructor_gap-';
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
const readStrip = (page, stripId = `${NS}strip`) => page.evaluate((id) => {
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
}, stripId);

// A radio is clicked as an element: a page click on one scrolled to the top
// lands on the sticky header.
const clickRadio = async (page, selector) => {
  await page.$eval(selector, (el) => el.click());
  await waitForIdle(page, { timeout: 120000 });
};
const checkedType = (page) => page.evaluate((id) =>
  document.querySelector(`#${id} input:checked`)?.value || '', `${GAP}term_type`);

// Course Dynamics' DFW tab, opened as a reader does.
async function openDfwTab(page) {
  const found = await page.evaluate(() => {
    const link = [...document.querySelectorAll('a.nav-link, a[data-toggle="tab"], a[data-bs-toggle="tab"]')]
      .find((a) => a.textContent.trim() === 'DFW');
    if (link) link.click();
    return !!link;
  });
  if (!found) throw new Error('Course Dynamics has no DFW tab');
  await waitForSelector(page, `#${GAP}body`, { timeout: 120000 });
  await waitForIdle(page, { timeout: 300000 });
}

// The instructors' gap lines as drawn.
const readLines = (page) => page.evaluate((id) => {
  const data = document.getElementById(id)?.data || [];
  const pick = (re) => data.filter((d) => re.test(d.name)).map((t) => ({ name: t.name, x: [...t.x] }));
  return { names: data.map((d) => d.name), gap: pick(/^Gap beyond chance/), chance: pick(/^What chance alone gives/) };
}, `${GAP}lines`);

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
  ok(/The chart draws \d+ of the course's \d+ terms/.test(method) && /95% range/.test(method) && /No dot is named/.test(method) &&
     /With the instructor password/.test(method),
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

  // ── DFW > Instructors Term by Term ──────────────────────────────────────
  await openDfwTab(page);
  ok(await waitFor(page, (id) => !!document.querySelector(`#${id} svg.main-svg`), { timeout: 120000, args: [`${GAP}lines`] }),
     `the instructors' gap chart rendered for ${COURSE}`);
  await requireIds(page, [`${GAP}controls`, `${GAP}body`, `${GAP}lines`, `${GAP}strip`, `${GAP}terms`, `${GAP}method`]);
  const opened = await checkedType(page);
  ok(['fall', 'spring', 'summer'].includes(opened), `it opens on one term type (${opened})`);
  const typeWord = opened.charAt(0).toUpperCase() + opened.slice(1);
  // A pair of lines a campus drawn (the deep link asks for ABQ and EA).
  const lines = await readLines(page);
  const points = lines.gap.reduce((a, t) => a + t.x.length, 0);
  ok(lines.gap.length > 0 && lines.gap.length === lines.chance.length,
     `it draws the gap beyond chance and what chance alone gives, a pair a campus (${lines.names.join(' | ')})`);
  ok(lines.gap.every((t) => /^Gap beyond chance( \([^)]+\))?$/.test(t.name)),
     `each gap line is named for what it draws, with no trend word (${lines.gap.map((t) => t.name).join(' | ')})`);
  ok(points > 0 && lines.gap.every((t, i) => t.x.every((x) => x.startsWith(typeWord)) &&
                                     JSON.stringify(t.x) === JSON.stringify(lines.chance[i].x)),
     `each pair is the same ${opened} terms (${points} points)`);
  const gapStrip = await readStrip(page, `${GAP}strip`);
  ok(gapStrip.rows.length === points && gapStrip.rows.every((r) => r.startsWith(typeWord)),
     `the dots are drawn for the lines' terms (${gapStrip.rows.length} rows)`);
  // The gate is the session's: open here only when the Overview part opened it.
  const gateOpen = !!process.env.CEDAR_E2E_INSTRUCTOR_PASSWORD;
  if (gateOpen) {
    ok(gapStrip.dotHover.length > 0 && gapStrip.dotHover.every((h) => /<br>Taught by [^<]+<br>/.test(h)),
       'with the gate open, every dot names its instructor');
  } else {
    ok(!/Taught by|No instructor recorded/.test(gapStrip.hover), 'no dot names anyone while the gate is closed');
  }
  ok(!/CRN/.test(gapStrip.hover), 'no CRN is written');
  ok(gapStrip.dotHover.every((h) => /<br>Their [0-9,]+ students/.test(h)), 'a dot is an instructor\'s students');

  const gapCards = await page.$$eval(`#${GAP}body .finding-card`, (cs) => cs.map((c) => ({
    figure: c.querySelector('.finding-card-headline .stat-num')?.textContent.trim() || '',
    bars: c.querySelectorAll('.compare-bars dt').length,
    notes: [...c.querySelectorAll('.stat-compare')].map((n) => n.textContent.replace(/\s+/g, ' ').trim()).join(' | '),
  })));
  ok(gapCards.length >= 1 && gapCards.every((c) => /^[0-9]+\.[0-9]$/.test(c.figure) && c.bars === 2),
     `a card gives the gap in points with both figures drawn under it (${gapCards.map((c) => c.figure).join(', ')})`);
  ok(gapCards.every((c) => /(Most of the difference is more than chance|About half of the difference is more than chance|Most of the difference is chance|no more than chance)/.test(c.notes)),
     `and says how much of it is chance (${gapCards[0]?.notes})`);

  await page.evaluate((id) => { const d = document.getElementById(id)?.closest('details'); if (d) d.open = true; }, `${GAP}terms`);
  const gapTable = await readReactable(page, `${GAP}terms`, { limit: 60 });
  const gat = (name) => colIndex(gapTable.headers, name);
  ok(gapTable.rows?.length === points, `the table lists the lines' terms (${gapTable.rows?.length})`);
  const gsum = (name) => (gapTable.rows || []).reduce((a, r) => a + num(r[gat(name)]), 0);
  const gapDots = Object.values(gapStrip.dots).reduce((a, b) => a + b, 0);
  ok(gsum('Instructors drawn') === gapDots, `its instructors are the dots drawn (${gsum('Instructors drawn')} and ${gapDots})`);
  ok(gsum('Higher than chance allows') === (gapStrip.dots['Higher than chance allows'] || 0),
     'its instructors above chance are the dots coloured so');
  const rateBefore = (gapTable.rows || []).map((r) => r[gat("The course's DFW rate")]).join();

  await page.evaluate((id) => { const d = document.getElementById(id)?.closest('details'); if (d) d.open = true; }, `${GAP}taught`);
  if (gateOpen) {
    ok(await waitFor(page, (ns) => !!document.querySelector(`#${ns}taught_table .rt-tbody .rt-tr`),
      { timeout: 60000, args: [GAP] }), 'with the gate open, the panel lists the instructors');
  } else {
    ok(await waitFor(page, (ns) => !!document.querySelector(`#${ns}taught #${ns}instructor_gate-gate .alert`),
      { timeout: 60000, args: [GAP] }), 'the panel for the instructors\' names holds the instructor gate');
    ok(!(await page.$(`#${GAP}taught_table .rt-tbody .rt-tr`)), 'and no instructor is listed');
  }

  const gapMethod = await page.$eval(`#${GAP}method`, (el) => el.textContent.replace(/\s+/g, ' '));
  ok(/combine as squares/.test(gapMethod) && /The choice at the top of this tab sets which grades count as passing/.test(gapMethod) &&
     /behind the instructor password/.test(gapMethod),
     'the method note says how the two figures combine, that the grade rule applies, and where the names are');

  // Another term type moves both lines; the grade rule keeps it.
  const other = (await page.$$eval(`#${GAP}term_type input`, (els) => els.map((el) => el.value))).find((v) => v !== opened);
  if (other) {
    await clickRadio(page, `#${GAP}term_type input[value="${other}"]`);
    const otherWord = other.charAt(0).toUpperCase() + other.slice(1);
    ok(await waitFor(page, ([id, w]) => {
      const ts = (document.getElementById(id)?.data || []).filter((d) => /^Gap beyond chance/.test(d.name));
      return ts.length > 0 && ts.every((t) => t.x.length > 0 && [...t.x].every((x) => x.startsWith(w)));
    }, { timeout: 120000, args: [[`${GAP}lines`, otherWord]] }), `${otherWord} draws the ${other} terms`);
    await clickRadio(page, '#cr_dfw_threshold input[value="f_only"]');
    await waitForIdle(page, { timeout: 120000 });
    ok(await waitFor(page, (id) => !!document.querySelector(`#${id} svg.main-svg`), { timeout: 120000, args: [`${GAP}lines`] }),
       'the opt-in grade rule redraws the section');
    ok((await checkedType(page)) === other, `and keeps the term type (${await checkedType(page)})`);
    await clickRadio(page, `#${GAP}term_type input[value="${opened}"]`);
    await waitForIdle(page, { timeout: 120000 });
    await page.evaluate((id) => { const d = document.getElementById(id)?.closest('details'); if (d) d.open = true; }, `${GAP}terms`);
    const optIn = await readReactable(page, `${GAP}terms`, { limit: 60 });
    const rateAfter = (optIn.rows || []).map((r) => r[colIndex(optIn.headers, "The course's DFW rate")]).join();
    ok(rateAfter && rateAfter !== rateBefore, 'under the opt-in rule the course\'s DFW rates differ');
    await clickRadio(page, '#cr_dfw_threshold input[value="below_c"]');
    await waitForIdle(page, { timeout: 120000 });
  }
  const gapErrors = await outputsInError(page, GAP);
  ok(gapErrors.length === 0, `no output of the instructors' gap is in error (${gapErrors.join('; ')})`);

  // A course with one section a term has nothing to set side by side, and says so.
  await loadCourse(page, ONE_SECTION_COURSE);
  await waitForSelector(page, `#${NS}body`, { timeout: 120000 });
  await waitForIdle(page, { timeout: 120000 });
  const empty = await page.$eval(`#${NS}body`, (el) => el.innerText.replace(/\s+/g, ' '));
  ok(/No term shown here had 3 sections of 10 or more graded students/.test(empty),
     `${ONE_SECTION_COURSE} says it has no sections to set side by side`);
  ok(!(await page.$(`#${NS}strip svg.main-svg`)), 'and draws no chart');
  await openDfwTab(page);
  ok(await waitFor(page, (id) => /No term had 3 instructors with 10 or more graded students each/.test(
    document.getElementById(id)?.textContent || ''), { timeout: 120000, args: [`${GAP}body`] }),
     `${ONE_SECTION_COURSE} has no instructors to set side by side`);
  ok(!(await page.$(`#${GAP}lines svg.main-svg`)), 'and draws no line');

  ok(jsErrors.length === 0, `no uncaught JS errors (${jsErrors.join(' ; ') || 'none'})`);
} finally {
  await browser.close();
}

console.log(fail.length ? `\n${fail.length} FAILED` : '\nall passed');
process.exit(fail.length ? 1 : 0);
