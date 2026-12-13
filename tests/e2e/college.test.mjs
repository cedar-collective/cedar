// College: one college beside the university, its students apart from its
// courses (R/modules/college.R over build_college_page()).
//
// Asserts the page is on the navigation bar beside the Departments menu,
// which holds Dept Dashboard and Dept Trends; it reads nothing until a
// college is picked, and Show College waits for one; once run, each line
// (coming back, DFW grades) has a card leading with the gap, a chart of the
// college's line beside the university's dotted one, each named with its
// trend, and a table whose two sides are tinted; the students who left are
// the three groups, the college beside the university; every link goes to
// the page its figures come from, Graduation set to the college; every
// method slot is filled; and a copied link restores the college and runs.
//
//   node tests/e2e/college.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, waitForSelector, readReactable, runAndWait,
         readBands, bandsFault, outputsInError } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'college-';

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const plot = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  return { names: p.data.map((t) => t.name), dash: p.data.map((t) => t.line?.dash || ''),
           x: p.data.map((t) => [...(t.x || [])].map(String)) };
}, `${NS}${id}`);
const href = (id) => page.$eval(`#${NS}${id} a`, (a) => a.getAttribute('href')).catch(() => '');
const waitShown = async () => {
  await waitForSelector(page, `#${NS}returning_card .finding-card`, { timeout: 300000 });
  await waitForSelector(page, `#${NS}leaving_table .rt-tbody .rt-tr`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
};

try {
  await connect(page, { tab: 'college', expect: 'College' });
  await requireIds(page, [`${NS}cp_college`, `${NS}cp_button`, `${NS}cp_copy_url`, `${NS}returning_plot`,
                          `${NS}returning_table`, `${NS}leaving_table`, `${NS}dfw_plot`, `${NS}dfw_table`]);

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
  ok(!(await page.$(`#${NS}returning_card .finding-card`)), 'the page reads nothing before a college is picked');

  // A selectize keeps its choices in its own list; the <select> holds only the chosen one.
  const choices = await page.$eval(`#${NS}cp_college`, (el) => Object.keys(el.selectize?.options || {}).filter(Boolean));
  const college = choices.includes('AS') ? 'AS' : choices[0];
  ok(choices.length >= 3, `the colleges are offered (${choices.length})`);
  await page.evaluate((id, v) => document.getElementById(id).selectize.setValue(v), `${NS}cp_college`, college);
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  await waitShown();

  const scope = await page.$eval(`#${NS}scope`, (el) => el.innerText.replace(/\s+/g, ' '));
  ok(new RegExp(`\\(${college}\\)`).test(scope), `the scope bar names the college (${scope.slice(0, 80)})`);

  for (const part of ['returning', 'dfw']) {
    const card = await page.$eval(`#${NS}${part}_card`, (el) => el.innerText.replace(/\s+/g, ' ').trim());
    ok(/points|No gap|no line|no rate/.test(card), `${part}: the card leads with the gap, or says why there is none (${card.slice(0, 70)})`);
    const lines = await plot(`${part}_plot`);
    ok(lines && /^The university/.test(lines.names[lines.names.length - 1]) && lines.dash[lines.dash.length - 1] === 'dot',
       `${part}: the university's line is last and dotted (${lines?.names})`);
    ok(lines && lines.names.every((n) => / · /.test(n)), `${part}: each line is named with its trend`);
    // The table is in the data fold under the chart: open it to read.
    await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${NS}${part}_table`);
    await waitForSelector(page, `#${NS}${part}_table .rt-tbody .rt-tr`, { timeout: 60000 });
    const bands = await readBands(page, `${NS}${part}_table`);
    ok(bandsFault(bands) === '' && bands?.groups.some((g) => g.name === 'The university'),
       `${part}: the college's and the university's columns are each one tinted block (${bands?.groups.map((g) => g.name)})`);
  }

  const leaving = await readReactable(page, `${NS}leaving_table`, { limit: 10 });
  ok(leaving.rows?.length === 3, `the students who left are the three groups (${leaving.rows?.map((r) => r[0])})`);
  ok(bandsFault(await readBands(page, `${NS}leaving_table`)) === '', 'their two sides are tinted');

  const links = { returning: await href('returning_link'), leaving: await href('leaving_link'), dfw: await href('dfw_link') };
  ok(/tab=retention/.test(links.returning), `coming back links to Retention (${links.returning})`);
  ok(/tab=graduation/.test(links.leaving) && new RegExp(`college=${college}`).test(links.leaving),
     `the students who left link to Graduation set to the college (${links.leaving})`);
  ok(/tab=dfw-rates/.test(links.dfw), `DFW grades link to DFW Rates (${links.dfw})`);

  const methods = await page.evaluate((ns) => ['returning', 'leaving', 'dfw']
    .map((m) => document.getElementById(`${ns}method_${m}`)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every part's method is filled (${methods})`);

  await page.screenshot({ path: '/tmp/cedar-college.png', fullPage: true });

  await connect(page, { tab: 'college', search: `tab=college&autorun=true&college=${college}`, expect: 'College' });
  const restored = await waitFor(page, (id, v) => document.getElementById(id)?.value === v,
                                 { timeout: 60000, args: [`${NS}cp_college`, college] });
  ok(restored, 'a link restores the college');
  if (restored) {
    await waitShown();
    ok(!!(await page.$(`#${NS}returning_card .finding-card`)), 'and runs it');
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
