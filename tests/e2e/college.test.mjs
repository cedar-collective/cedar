// College: one college at a glance, its students apart from its courses
// (R/modules/college.R over build_college_page()).
//
// Asserts the page is on the navigation bar beside the Departments menu,
// which holds Dept Dashboard and Dept Trends; it reads nothing until a
// college is picked, and Show College waits for one; once run, each line tile
// (majors, coming back, students at census, DFW grades, delivery) has its
// latest figures or says why it has none, a chart of the college's own lines
// only, each named with its trend, and a table with a tinted column group a
// line; the students who left are the three groups and the rest; every link
// goes to the page its figures come from, Graduation set to the college;
// every method slot is filled; and a copied link restores the college and
// runs.
//
//   node tests/e2e/college.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, waitForSelector, runAndWait,
         readBands, bandsFault, outputsInError } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'college-';
const LINES = ['majors', 'returning', 'enrollment', 'gen_ed', 'dfw', 'online'];
const LINKS = { majors: 'headcount', returning: 'retention', leaving: 'graduation', enrollment: 'enrollment',
                gen_ed: 'gen-ed', dfw: 'dfw-rates', online: 'course-formats' };

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const plot = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  return { names: p.data.map((t) => t.name), dash: p.data.map((t) => t.line?.dash || ''),
           hovers: p.data.map((t) => (t.hovertext || t.text || []).map(String)) };
}, `${NS}${id}`);
const href = (id) => page.$eval(`#${NS}${id} a`, (a) => a.getAttribute('href')).catch(() => '');
const text = (id) => page.$eval(`#${NS}${id}`, (el) => el.innerText.replace(/\s+/g, ' ').trim()).catch(() => '');
const waitShown = async () => {
  await waitForSelector(page, `#${NS}online_latest .stat-card, #${NS}online_latest .text-note`, { timeout: 300000 });
  await waitForSelector(page, `#${NS}leaving_figure .finding-card`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
};

try {
  await connect(page, { tab: 'college', expect: 'College' });
  await requireIds(page, [`${NS}cp_college`, `${NS}cp_button`, `${NS}cp_copy_url`, `${NS}majors_plot`,
                          `${NS}majors_table`, `${NS}returning_plot`, `${NS}returning_table`, `${NS}leaving_figure`,
                          `${NS}enrollment_plot`, `${NS}enrollment_table`, `${NS}gen_ed_plot`, `${NS}gen_ed_table`,
                          `${NS}dfw_plot`, `${NS}dfw_table`,
                          `${NS}online_plot`, `${NS}online_table`]);

  const menu = await page.evaluate(() => {
    const toggle = [...document.querySelectorAll('#main_navbar .dropdown-toggle')].find((el) => /Departments/.test(el.textContent));
    const items = [...(toggle?.parentElement?.querySelectorAll('.dropdown-item') || [])].map((el) => el.dataset.value);
    const top = [...document.querySelectorAll('#main_navbar > li > a.nav-link, #main_navbar .nav-item > a.nav-link')]
      .map((el) => el.dataset.value || el.textContent.trim());
    return { items, top };
  });
  ok(menu.items.join(',') === 'Dept Dashboard,Dept Trends', `the Departments menu holds the two department pages (${menu.items})`);
  ok(menu.top.includes('College'), 'College is on the navigation bar');

  const disabled = await page.$eval(`#${NS}cp_button`, (el) => el.disabled);
  ok(disabled, 'Show College waits for a college');
  ok(!(await page.$(`#${NS}majors_latest .stat-card`)), 'the page reads nothing before a college is picked');

  // A selectize keeps its choices in its own list; the <select> holds only the chosen one.
  const choices = await page.$eval(`#${NS}cp_college`, (el) => Object.keys(el.selectize?.options || {}).filter(Boolean));
  const college = choices.includes('AS') ? 'AS' : choices[0];
  ok(choices.length >= 3, `the colleges are offered (${choices.length})`);
  await page.evaluate((id, v) => document.getElementById(id).selectize.setValue(v), `${NS}cp_college`, college);
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  await waitShown();

  const scope = await text('scope');
  ok(new RegExp(`\\(${college}\\)`).test(scope), `the scope bar names the college (${scope.slice(0, 80)})`);

  let drawn = 0;
  for (const part of LINES) {
    const latest = await page.$$eval(`#${NS}${part}_latest .stat-card`, (els) => els.length);
    const why = await text(`${part}_latest`);
    ok(latest > 0 || /no line|no figure|No student|no student|No term|None of/.test(why),
       `${part}: its latest figures, or why it has none (${why.slice(0, 70)})`);
    if (latest === 0) continue;
    drawn += 1;
    const lines = await plot(`${part}_plot`);
    ok(lines && lines.names.length === latest, `${part}: a line a figure (${lines?.names})`);
    ok(lines && lines.names.every((n) => / · /.test(n)), `${part}: each line is named with its trend`);
    ok(lines && !lines.dash.includes('dot') && !lines.names.some((n) => /university/i.test(n)),
       `${part}: the college's own lines only, no other set beside them`);
    // The table is in the data fold under the chart: open it to read.
    await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${NS}${part}_table`);
    await waitForSelector(page, `#${NS}${part}_table .rt-tbody .rt-tr`, { timeout: 60000 });
    const bands = await readBands(page, `${NS}${part}_table`);
    ok(bandsFault(bands) === '' && bands?.groups.length === latest,
       `${part}: a tinted column group a line (${bands?.groups.map((g) => g.name)})`);
  }
  ok(drawn >= 3, `most parts are drawn for ${college} (${drawn} of ${LINES.length})`);

  // Coming back is a line a semester, the 2nd read in the springs and the
  // others in the falls.
  const semesters = await plot('returning_plot');
  if (semesters) {
    const named = semesters.names.map((n) => n.split(' · ')[0]);
    ok(named.every((n) => /^(1st|2nd|3rd|5th) semester$/.test(n)), `coming back is a line a semester (${named})`);
    const seasons = semesters.hovers.map((h) => [...new Set(h.map((x) => (x.match(/(Fall|Spring|Summer) \d{4}/) || [])[1]))]);
    ok(named.every((n, i) => seasons[i].length === 1 && seasons[i][0] === (n === '2nd semester' ? 'Spring' : 'Fall')),
       `the 2nd semester is read in the springs and the others in the falls (${seasons.map((x) => x.join('/'))})`);
  }

  const leaving = await page.$$eval(`#${NS}leaving_figure .segment-legend li`,
                                    (els) => els.map((el) => el.innerText.replace(/\s+/g, ' ').trim()));
  ok(leaving.length === 4 && /Fewer credits/.test(leaving[leaving.length - 1]),
     `the students who left are the three groups and the rest (${leaving.map((l) => l.slice(0, 24))})`);

  for (const [part, slug] of Object.entries(LINKS)) {
    const link = await href(`${part}_link`);
    ok(new RegExp(`tab=${slug}(&|$)`).test(link), `${part} links to its page (${link.slice(0, 70)})`);
  }
  ok(new RegExp(`college=${college}`).test(await href('leaving_link')), 'the students who left link to Graduation set to the college');
  ok(new RegExp(`college=${college}`).test(await href('gen_ed_link')), 'the Gen Ed courses link to Gen Ed set to the college');

  const methods = await page.evaluate((ns) => ['majors', 'returning', 'leaving', 'enrollment', 'gen_ed', 'dfw', 'online']
    .map((m) => document.getElementById(`${ns}method_${m}`)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every part's method is filled (${methods})`);

  await page.screenshot({ path: '/tmp/cedar-college.png', fullPage: true });

  await connect(page, { tab: 'college', search: `tab=college&autorun=true&college=${college}`, expect: 'College' });
  const restored = await waitFor(page, (id, v) => document.getElementById(id)?.value === v,
                                 { timeout: 60000, args: [`${NS}cp_college`, college] });
  ok(restored, 'a link restores the college');
  if (restored) {
    await waitShown();
    ok(!!(await page.$(`#${NS}leaving_figure .finding-card`)), 'and runs it');
  }

  const inError = await outputsInError(page, NS);
  ok(inError.length === 0, `no output is in error (${inError.join('; ')})`);
  ok(jsErrors.length === 0, `no page errors (${jsErrors.join('; ')})`);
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
