// Run buttons wait for what they need (cedar_requires() in
// R/modules/ui-helpers.R, the run-button block in www/cedar-navigation.js),
// the Dept Dashboard reads in dark mode, and the College chosen on one page
// is preselected on the next (cedar_carried_input(), www/cedar-session-scope.js).
//
// Asserts the Dept Dashboard's Gather Data is disabled, with its hint, until a
// department is chosen in the picker; Open Seats' Find Seats is disabled with
// no term; Pathways' Define Population follows "Select population by" (a
// preset needs nothing, a department needs one); the Pathways subtabs' Run
// waits for a population. In dark mode the dashboard's Students cards take the
// dark card surface, its trend is a native plotly chart with the dark grid,
// and no table cell keeps a light background.
//
// The session's college: a College picked on Open Seats is preselected on
// Waitlists, with a line saying where it came from, and nothing runs; a page
// the reader set keeps its own; a department picked beside a carried college
// replaces it, and a bar that already holds a department is left alone;
// Graduation and Headcount take it too, and a page run with it keeps it;
// clearing it clears it for the next page opened.
//
//   node tests/e2e/run-buttons.test.mjs

import { launch, connect, waitFor, waitForIdle, clickNavTab } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

const { browser, page, jsErrors } = await launch({ width: 1400, height: 1000 });
const state = (id) => page.evaluate((i) => { const b = document.getElementById(i); return b ? { disabled: b.disabled, title: b.title } : null; }, id);
// Choose in the picker itself, as a reader does.
const pick = (id, value) => page.evaluate((i, v) => { const s = document.getElementById(i).selectize; s.setValue(v); }, id, value);

try {
  await connect(page, { tab: 'home' });
  await page.evaluate(() => localStorage.setItem('cedar-theme', 'dark'));

  await connect(page, { tab: 'dept-dashboard' });
  let gather = await state('dashboard_button');
  ok(gather?.disabled && /department/i.test(gather.title), `Gather Data waits for a department (${JSON.stringify(gather)})`);
  const dept = await page.evaluate(() => Object.keys(document.getElementById('dashboard_dept').selectize.options).filter((k) => k)[0]);
  await pick('dashboard_dept', dept);
  await waitFor(page, () => !document.getElementById('dashboard_button').disabled, { timeout: 10000 });
  gather = await state('dashboard_button');
  ok(gather && !gather.disabled && gather.title === '', `choosing one enables it (${JSON.stringify(gather)})`);
  await pick('dashboard_dept', '');
  await waitFor(page, () => document.getElementById('dashboard_button').disabled, { timeout: 10000 });
  ok((await state('dashboard_button')).disabled, 'clearing it disables it again');

  // Dark mode on a built dashboard.
  await pick('dashboard_dept', dept);
  await waitFor(page, () => !document.getElementById('dashboard_button').disabled, { timeout: 10000 });
  await page.click('#dashboard_button');
  await waitFor(page, () => !!document.querySelector('#dashboard_headcount_cards .stat-card'), { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  const look = await page.evaluate(() => {
    const card = document.querySelector('#dashboard_headcount_cards .stat-card');
    const r = document.getElementById('dashboard_headcount_sparkline');
    const gd = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    const light = (c) => { const m = (c || '').match(/\d+(\.\d+)?/g); if (!m) return false; const [r1, g, b, a] = m.map(Number); return (a === undefined || a > 0.3) && (r1 + g + b) / 3 > 200; };
    const cells = [...document.querySelectorAll('.rt-td, .rt-th, td, th')].filter((c) => c.checkVisibility()).map((c) => getComputedStyle(c).backgroundColor);
    return { card: getComputedStyle(card).backgroundColor, plotly: !!(gd && gd._fullLayout),
             grid: gd?._fullLayout?.yaxis?.gridcolor || null, lightCells: cells.filter(light).length, cells: cells.length };
  });
  ok(look.card === 'rgb(34, 38, 36)', `the Students cards take the dark card surface (${look.card})`);
  ok(look.plotly && /rgba\(255, 255, 255, 0\.1/.test(look.grid || ''), `the trend is plotly with the dark grid (${look.grid})`);
  ok(look.lightCells === 0, `no table cell keeps a light background (${look.lightCells} of ${look.cells})`);

  await connect(page, { tab: 'open-seats' });
  await page.evaluate(() => document.getElementById('seatfinder-sf_term').selectize.clear());
  await waitFor(page, () => document.getElementById('seatfinder-sf_button').disabled, { timeout: 10000 });
  ok((await state('seatfinder-sf_button')).disabled, 'Find Seats waits for a term');

  await connect(page, { tab: 'pathways' });
  const build = async (type) => {
    await page.evaluate((t) => { const el = document.getElementById('pathways-population-population_type'); if (el.selectize) el.selectize.setValue(t); else { el.value = t; el.dispatchEvent(new Event('change', { bubbles: true })); } }, type);
    await new Promise((r) => setTimeout(r, 300));
    return state('pathways-population-build_btn');
  };
  const preset = await build('preset');
  ok(preset && !preset.disabled, 'Define Population needs nothing for a preset');
  await build('dept');
  // A single-choice picker opens on its first option; cleared, nothing is chosen.
  await page.evaluate(() => document.getElementById('pathways-population-dept_code').selectize.clear());
  await waitFor(page, () => document.getElementById('pathways-population-build_btn').disabled, { timeout: 10000 });
  const byDept = await state('pathways-population-build_btn');
  ok(byDept?.disabled && /who to include/.test(byDept.title), `by department it waits for one (${JSON.stringify(byDept)})`);
  const run = await state('pathways-so_run');
  ok(run?.disabled, 'a subtab Run waits for a population');

  // ── The session's college ──────────────────────────────────────────────
  const valueOf = (id) => page.evaluate((i) => [].concat(document.getElementById(i).selectize.getValue()).filter(Boolean), id);
  const optionsOf = (id) => page.evaluate((i) => Object.keys(document.getElementById(i).selectize.options).filter(Boolean), id);
  const noteFor = (id) => page.evaluate((i) => [...document.querySelectorAll('.cedar-carry-note')]
    .filter((n) => n.getAttribute('data-for') === i && n.offsetParent !== null).map((n) => n.innerText.trim())[0] || null, id);
  const holds = (id, values) => waitFor(page, (i, v) => {
    const s = document.getElementById(i)?.selectize;
    return !!s && [].concat(s.getValue()).filter(Boolean).sort().join(',') === v;
  }, { timeout: 10000, args: [id, [...values].sort().join(',')] });
  const open = async (name) => { await clickNavTab(page, name); await waitForIdle(page, { timeout: 120000 }); };
  const tables = () => page.evaluate(() => [...document.querySelectorAll('.tab-pane.active .rt-table, .tab-pane.active .js-plotly-plot')]
    .filter((t) => t.offsetParent !== null).length);

  // What Graduation opens on with no college carried: the result built at start.
  const scopeFacts = () => page.evaluate(() => document.getElementById('graduation-scope').innerText.replace(/\s+/g, ' ').trim());
  await connect(page, { tab: 'graduation' });
  await waitForIdle(page, { timeout: 300000 });
  const opensOn = await scopeFacts();

  await connect(page, { tab: 'registration' });
  const narrower = await page.evaluate(() => [...document.querySelectorAll('[data-cedar-carry-narrower] select')].map((s) => s.id));
  const expected = ['regstats-rs_dept', 'enrl_dept', 'enrl_subj', 'enrl_course', 'headcount-dept', 'headcount-major',
                    'headcount-minor', 'headcount-concentration'];
  ok(expected.every((id) => narrower.includes(id)),
     `the narrower pickers are marked: departments, Enrollment's subject and course, Headcount's programs (${expected.filter((id) => !narrower.includes(id)).join(', ') || 'all'})`);
  // A department chosen before any college: that bar is scoped already.
  await pick('regstats-rs_dept', [(await optionsOf('regstats-rs_dept'))[0]]);

  await open('Open Seats');
  // Headcount's control holds college names; it says which name is which code.
  const headcountName = await page.evaluate(() => JSON.parse(
    document.querySelector('[data-cedar-carry] #headcount-college').closest('[data-cedar-carry]').getAttribute('data-cedar-carry-values')));
  const headcountOffers = await optionsOf('headcount-college');
  let colleges = (await optionsOf('seatfinder-sf_college')).filter((c) => headcountOffers.includes(headcountName[c]));
  for (const id of ['waitlist-wl_college', 'low_enrollment-le_college', 'graduation-college']) {
    const there = await optionsOf(id);
    colleges = colleges.filter((c) => there.includes(c));
  }
  ok(colleges.length >= 2, `two colleges are offered on every page read here (${colleges.slice(0, 4).join(', ')})`);
  const [first, second] = colleges;
  await pick('seatfinder-sf_college', [first]);
  ok((await noteFor('seatfinder-sf_college')) === null, 'the page a college is chosen on says nothing about it');

  await open('Waitlists');
  ok(await holds('waitlist-wl_college', [first]), `Waitlists opens with the college chosen on Open Seats (${first})`);
  let note = await noteFor('waitlist-wl_college');
  ok(/chosen on Open Seats/.test(note || '') && /Press Inspect Waitlists/.test(note || ''), `a line says where it came from and what applies it (${note})`);
  ok((await tables()) === 0, 'and nothing ran: the page holds no table or chart');

  await pick('waitlist-wl_college', [second]);
  ok((await noteFor('waitlist-wl_college')) === null, 'a college the reader picks there is theirs: the line goes');
  await open('Open Seats');
  ok(await holds('seatfinder-sf_college', [first]), 'Open Seats keeps the college chosen on it');

  await open('Low Enrollment');
  ok(await holds('low_enrollment-le_college', [second]), `a page not opened before takes the latest choice (${second})`);
  ok(/chosen on Waitlists/.test((await noteFor('low_enrollment-le_college')) || ''), 'named after the page it was last chosen on');
  await pick('low_enrollment-le_dept', [(await optionsOf('low_enrollment-le_dept'))[0]]);
  ok(await holds('low_enrollment-le_college', []), 'a department picked beside a carried college replaces it');
  ok((await noteFor('low_enrollment-le_college')) === null, 'and its line goes');

  await open('Regstats');
  ok(await holds('regstats-rs_college', []), 'a bar that already holds a department is left alone');

  await open('Graduation');
  ok(await holds('graduation-college', [second]), 'Graduation takes it');
  note = await noteFor('graduation-college');
  ok(/Press Show Graduation/.test(note || ''), `its line names Graduation's button (${note})`);
  // A page built ahead still opens on its ready result: the college is a
  // preselection there too.
  await waitForIdle(page, { timeout: 300000 });
  ok((await scopeFacts()) === opensOn, 'and Graduation opened on the result it always opens on, not on the college');
  await page.click('#graduation-button');
  await waitForIdle(page, { timeout: 300000 });
  ok((await scopeFacts()) !== opensOn, 'pressed, its facts change to the college');
  ok((await noteFor('graduation-college')) === null && (await valueOf('graduation-college')).join() === second,
     'run with it, the page keeps the college and the line goes');

  await open('Headcount');
  ok(await holds('headcount-college', [headcountName[second]]), `Headcount takes it, under its own name for the college (${headcountName[second]})`);
  ok(/Press Update Headcount/.test((await noteFor('headcount-college')) || ''), "its line names Headcount's button");

  // Cleared where it was last chosen, it is cleared for the next page opened.
  await open('Waitlists');
  await pick('waitlist-wl_college', []);
  await open('Gen Ed');
  ok(await holds('gen_ed-ge_college', []) && (await noteFor('gen_ed-ge_college')) === null, 'cleared, the next page opens with no college');
  await open('Graduation');
  ok(await holds('graduation-college', [second]), 'and the page that was run with one still has it');

  ok(jsErrors.length === 0, `no page errors (${jsErrors.join('; ')})`);
} catch (e) {
  fail.push(String(e));
  console.log(`FAIL ${e}`);
} finally {
  await page.evaluate(() => { try { localStorage.removeItem('cedar-theme'); } catch (e) {} }).catch(() => {});
  await browser.close();
}

if (fail.length) {
  console.log(`\n${fail.length} failed`);
  process.exit(1);
}
console.log('\nall passed');
