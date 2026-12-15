// College: one college at a glance, its students apart from its courses
// (R/modules/college.R over build_college_page()).
//
// Asserts the page is on the navigation bar beside the Departments menu,
// which holds Dept Dashboard and Dept Trends; it reads nothing until a
// college is picked, and Show College waits for one; the loading notice gives
// a cached and a fresh estimate and names a part only while it is built; once
// run, each topic is a row of its own, and each (majors, coming back,
// students at census, Gen Ed, DFW grades, delivery) has its latest figures or
// says why it has none: a card a line beside the chart, keyed in the line's
// colour and saying where the line started and its trend; a chart of the
// college's own lines only, each named with its trend, and a table with a
// tinted column group a line; every link goes to the page its figures come
// from, Coming Back's also to Graduation set to the college; every method
// slot is filled; and a copied link restores the college and runs, naming no
// part, since each is built.
//
//   node tests/e2e/college.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, waitForSelector, runAndWait,
         readBands, bandsFault, outputsInError } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'college-';
const LINES = ['majors', 'returning', 'enrollment', 'gen_ed', 'dfw', 'online'];
const LINKS = { majors: 'headcount', returning: 'retention', enrollment: 'enrollment',
                gen_ed: 'gen-ed', dfw: 'dfw-rates', online: 'course-formats' };
const LABEL = 'college-load-loading-label';
const PROGRESS = /^Reading .+ \(\d of \d\)…/;

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const plot = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  return { names: p.data.map((t) => t.name), dash: p.data.map((t) => t.line?.dash || ''),
           colors: p.data.map((t) => t.line?.color || t.marker?.color || ''),
           hovers: p.data.map((t) => (t.hovertext || t.text || []).map(String)) };
}, `${NS}${id}`);
const href = (id) => page.$eval(`#${NS}${id} a`, (a) => a.getAttribute('href')).catch(() => '');
const text = (id) => page.$eval(`#${NS}${id}`, (el) => el.innerText.replace(/\s+/g, ' ').trim()).catch(() => '');
const waitShown = async () => {
  await waitForSelector(page, `#${NS}online_latest .stat-card, #${NS}online_latest .text-note`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
};
// Every label the loading notice shows from now on.
const recordLabels = () => page.evaluate((id) => {
  window.__collegeLabels = [];
  const el = document.getElementById(id);
  window.__collegeObserver?.disconnect();
  window.__collegeObserver = new MutationObserver(() => window.__collegeLabels.push(el.textContent));
  window.__collegeObserver.observe(el, { childList: true, characterData: true, subtree: true });
}, LABEL);
const labels = () => page.evaluate(() => [...new Set(window.__collegeLabels || [])]);
// A computed rgb() as the #RRGGBB a plotly trace is given.
const hex = (rgb) => '#' + (rgb.match(/\d+/g) || []).slice(0, 3).map((n) => Number(n).toString(16).padStart(2, '0'))
  .join('').toUpperCase();

try {
  await connect(page, { tab: 'college', expect: 'College' });
  await requireIds(page, [`${NS}cp_college`, `${NS}cp_button`, `${NS}cp_copy_url`, `${NS}majors_plot`,
                          `${NS}majors_table`, `${NS}majors_latest`, `${NS}returning_plot`, `${NS}returning_table`,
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
  await recordLabels();
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  await waitShown();
  const first = await labels();
  ok(first.length > 0 && first.every((l) => /cached .+; fresh /.test(l)),
     `the loading notice gives a cached and a fresh estimate (${first[0]?.slice(0, 90)})`);
  const parts = first.filter((l) => !/^Reading the college's students and courses/.test(l));
  ok(parts.every((l) => PROGRESS.test(l)), `a part is named as it is built (${parts.map((l) => l.split(' (cached')[0])})`);
  console.log(`     ${parts.length} part(s) built on this run`);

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

    // Each card is keyed to its line: the key is the line's colour on the
    // chart, and the card says where the line started and which way it goes.
    const cards = await page.$$eval(`#${NS}${part}_latest .stat-card`, (els) => els.map((el) => ({
      label: el.querySelector('.stat-lbl')?.innerText.trim(),
      key: el.querySelector('.stat-key') ? getComputedStyle(el.querySelector('.stat-key')).backgroundColor : '',
      notes: [...el.querySelectorAll('.stat-compare')].map((n) => n.innerText.trim()) })));
    const colour = Object.fromEntries(lines.names.map((n, i) => [n.split(' · ')[0], String(lines.colors[i]).toUpperCase()]));
    ok(cards.every((c) => c.key && hex(c.key) === colour[c.label]),
       `${part}: each card's key is its line's colour (${cards.map((c) => `${c.label} ${c.key && hex(c.key)}/${colour[c.label]}`)})`);
    ok(cards.every((c) => c.notes.some((n) => /^(from .+ in (Fall|Spring|Summer) \d{4}|its only term drawn), /.test(n))),
       `${part}: each card says where its line started, and its trend (${cards[0]?.notes.join(' | ')})`);

    // The cards stand beside the chart, the topic the full width.
    // A DOMRect's fields are getters, which do not cross back from the page:
    // copy the numbers out.
    const place = await page.evaluate((ns, pt) => {
      const box = (el) => { const b = el.getBoundingClientRect(); return { left: b.left, right: b.right, top: b.top, width: b.width }; };
      const plotEl = document.getElementById(`${ns}${pt}_plot`);
      // The cards' output takes no box of its own: the grid lays out the cards' block.
      return { cards: box(document.querySelector(`#${ns}${pt}_latest .college-glance-latest`)), plot: box(plotEl),
               tile: box(plotEl.closest('.college-glance-tile')), glance: box(plotEl.closest('.college-glance')) };
    }, NS, part);
    ok(place.cards.right <= place.plot.left + 1 && Math.abs(place.cards.top - place.plot.top) < 40,
       `${part}: its cards stand beside its chart (cards end at ${Math.round(place.cards.right)}, chart starts at ${Math.round(place.plot.left)})`);
    ok(place.tile.width >= place.glance.width - 2,
       `${part}: the topic is the full width (${Math.round(place.tile.width)} of ${Math.round(place.glance.width)})`);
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

  for (const [part, slug] of Object.entries(LINKS)) {
    const link = await href(`${part}_link`);
    ok(new RegExp(`tab=${slug}(&|$)`).test(link), `${part} links to its page (${link.slice(0, 70)})`);
  }
  const returning = await page.$$eval(`#${NS}returning_link a`, (els) => els.map((a) => a.getAttribute('href')));
  ok(returning.some((h) => /tab=graduation(&|$)/.test(h) && new RegExp(`college=${college}`).test(h)),
     `coming back also links to Graduation set to the college (${returning.length} links)`);
  ok(new RegExp(`college=${college}`).test(await href('gen_ed_link')), 'the Gen Ed courses link to Gen Ed set to the college');

  const methods = await page.evaluate((ns) => ['majors', 'returning', 'enrollment', 'gen_ed', 'dfw', 'online']
    .map((m) => document.getElementById(`${ns}method_${m}`)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every part's method is filled (${methods})`);

  await page.screenshot({ path: '/tmp/cedar-college.png', fullPage: true });

  await connect(page, { tab: 'college', search: `tab=college&autorun=true&college=${college}`, expect: 'College' });
  await recordLabels();
  const restored = await waitFor(page, (id, v) => document.getElementById(id)?.value === v,
                                 { timeout: 60000, args: [`${NS}cp_college`, college] });
  ok(restored, 'a link restores the college');
  if (restored) {
    await waitShown();
    ok(!!(await page.$(`#${NS}majors_latest .stat-card, #${NS}majors_latest .text-note`)), 'and runs it');
    const again = (await labels()).filter((l) => PROGRESS.test(l));
    ok(again.length === 0, `a college already built names no part (${again.map((l) => l.split(' (cached')[0])})`);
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
