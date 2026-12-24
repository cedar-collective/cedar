// Courses > Drops: early drops and late withdrawals, term by term and by
// where they are (R/modules/drops.R over build_drops()).
//
// Asserts the tab opens built, with no click, on fall terms at ABQ and EA;
// the scope bar says what was read; each of At a Glance's charts draws its
// line under its own name, a term in progress as a point of its own ("so
// far") and shaded, with its figure on a card beside it and its terms in the
// fold, the term in progress first and marked so far; Where They Drop draws a
// line a group with every course dotted, a card beside each chart, and a
// table whose two measures are tinted blocks, every course first, each share
// with its trend in words; Which Courses names its term, lists the courses
// the most withdrawals first in two tinted blocks and finds a course by its
// subject, and lists the courses above their usual (the most above first) or
// says there are none; Who Drops draws a line a class standing with every
// student dotted, a card beside it and a table every student first, hides
// its early-drop chart and columns for credit load, and finds a major by its
// code; every method slot filled; the switch redraws by course level on the
// same scale, reading nothing again; a term type changed alone re-reads
// nothing and Show Drops then reads it; and a copied link restores the term
// type, campus and both groupings, and runs.
//
//   node tests/e2e/drops.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, waitForSelector, readReactable, runAndWait,
         readBands, bandsFault, outputsInError, readTakeaways, LEGEND_TREND_WORD } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'drops-';
const TREND = /^(rising|falling|no clear trend|steady|up and down|too few terms to judge)$/;

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const plot = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  return { names: p.data.map((t) => t.name), dash: p.data.map((t) => t.line?.dash || ''),
           x: p.data.map((t) => [...(t.x || [])].map(String)),
           range: (p.layout?.yaxis?.range || []).map(Number),
           shaded: (p.layout?.shapes || []).length };
}, `${NS}${id}`);
// The scope bar's text as written (its labels are capitals by CSS alone).
const scopeText = () => page.$eval(`#${NS}scope`, (el) => el.textContent.replace(/\s+/g, ' ').trim());
const card = async (cardId, plotId) => (await readTakeaways(page, `${NS}${cardId}`, `${NS}${plotId}`))[0] || {};

// A table behind a chart sits in a closed fold, which Shiny leaves undrawn and
// whose cells read as empty text: open the page's folds before reading one.
const openDataFolds = () => page.evaluate((prefix) => {
  document.querySelectorAll(`[id^="${prefix}"]`).forEach((el) => {
    const fold = el.closest('details.cedar-fold-data');
    if (fold) fold.open = true;
  });
}, NS);
const waitBuilt = async () => {
  await waitForSelector(page, `#${NS}late_card .takeaway-card .stat-num`, { timeout: 300000 });
  await waitForSelector(page, `#${NS}where_table_panel details`, { timeout: 300000 });
  await openDataFolds();
  await waitForSelector(page, `#${NS}where_table .rt-tbody .rt-tr`, { timeout: 300000 });
  await waitForSelector(page, `#${NS}early_table .rt-tbody .rt-tr`, { timeout: 300000 });
  await waitForSelector(page, `#${NS}courses_table .rt-tbody .rt-tr, #${NS}courses_panel .empty-state`, { timeout: 300000 });
  await waitForSelector(page, `#${NS}who_table_panel details`, { timeout: 300000 });
  await openDataFolds();
  await waitForSelector(page, `#${NS}who_table .rt-tbody .rt-tr`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
};
// Whether Who's early-drop chart is on the page (its panel hides it for credit load).
const whoEarlyShown = () => page.evaluate((ns) => {
  const el = document.getElementById(`${ns}who_early_chart`);
  return !!el && el.offsetParent !== null;
}, NS);
// The table's first column is named by its grouping ("Class standing",
// "Credit load"): a switch is read once the table names another one, since
// the old table's rows are still there for a moment after the server is quiet.
const whoGrouping = () => page.evaluate((ns) =>
  document.querySelector(`#${ns}who_table .rt-thead > .rt-tr-header > .rt-th`)?.textContent.trim() || '', NS);
const pickWho = async (value) => {
  const before = await whoGrouping();
  const changes = await page.evaluate((ns, v) => !document.querySelector(`input[name="${ns}dp_who"][value="${v}"]`).checked, NS, value);
  await page.evaluate((ns, v) => document.querySelector(`input[name="${ns}dp_who"][value="${v}"]`).click(), NS, value);
  await waitForIdle(page, { timeout: 60000 });
  await openDataFolds();
  await waitForSelector(page, `#${NS}who_table .rt-tbody .rt-tr`, { timeout: 60000 });
  if (changes && before) {
    await waitFor(page, (ns, was) => {
      const h = document.querySelector(`#${ns}who_table .rt-thead > .rt-tr-header > .rt-th`)?.textContent.trim() || '';
      return h !== '' && h !== was;
    }, { timeout: 60000, args: [NS, before] });
  }
};
const number = (text) => Number(String(text).replace(/[^0-9.]/g, ''));

try {
  await connect(page, { tab: 'drops', expect: 'Drops' });
  await waitBuilt();
  await requireIds(page, [`${NS}dp_campus`, `${NS}dp_from_term`, `${NS}dp_to_term`, `${NS}dp_term_type`, `${NS}dp_button`,
                          `${NS}dp_copy_url`, `${NS}dp_by`, `${NS}early_plot`, `${NS}late_plot`, `${NS}early_table`,
                          `${NS}late_table`, `${NS}where_early_plot`, `${NS}where_late_plot`, `${NS}where_table`,
                          `${NS}dp_who`, `${NS}who_early_plot`, `${NS}who_late_plot`, `${NS}who_table`]);
  const campuses = await page.$eval(`#${NS}dp_campus`, (el) => [...el.selectedOptions].map((o) => o.value).sort());
  ok(campuses.join(',') === 'ABQ,EA', `the page opens on ABQ and EA (${campuses})`);
  const termType = await page.$eval(`input[name="${NS}dp_term_type"]:checked`, (el) => el.value);
  ok(termType === 'fall', `it opens on fall terms (${termType})`);
  const opened = await scopeText();
  ok(/Terms read/.test(opened) && /fall terms/.test(opened) && /Registrations/.test(opened),
     `the scope bar says what was read (${opened.slice(0, 120)})`);
  // A term of the page's type in progress: the bar lists every term in
  // progress (a spring in registration while the page reads falls), between
  // its "In progress" and "Grades through" facts.
  const listed = (opened.match(/In progress(.*?)(Grades through|$)/) || [])[1] || '';
  const inProgress = /Fall \d{4}/.test(listed);
  let soFarTerm = null;

  for (const [measure, line] of [['early', 'Dropped early'], ['late', 'Withdrew late']]) {
    const lines = await plot(`${measure}_plot`);
    ok(lines && lines.names[0] === line && lines.names.every((n) => !LEGEND_TREND_WORD.test(n)),
       `${measure}: the line is named for what it counts, with no trend word (${lines?.names})`);
    if (inProgress) {
      const at = lines ? lines.names.findIndex((n) => / so far$/.test(n)) : -1;
      ok(at >= 0 && lines.shaded > 0, `${measure}: the term in progress is a point of its own, shaded (${lines?.names})`);
      if (at >= 0) soFarTerm = lines.x[at][0];
    }
    const c = await card(`${measure}_card`, `${measure}_plot`);
    ok(/^\d+(\.\d)?%$/.test(c.figure) && /^(Fall|Spring|Summer) \d{4}$/.test(c.term) && !c.unit,
       `${measure}: a card gives the latest complete term's share (${c.term} ${c.figure})`);
    const t = await readReactable(page, `${NS}${measure}_table`, { limit: 5 });
    ok(t.rows?.length >= 2 && (!inProgress || /so far$/.test(t.rows[0][0])),
       `${measure}: the fold lists the terms, newest first${inProgress ? ', the term in progress marked' : ''} (${t.rows?.[0]})`);
  }

  const where = await plot('where_late_plot');
  ok(where && where.names[where.names.length - 1] === 'Every course' && where.dash[where.dash.length - 1] === 'dot' &&
     where.dash.slice(0, -1).every((d) => d !== 'dot') && where.names.length >= 2,
     `Where: a line a college and every course dotted last (${where?.names})`);
  ok(where && where.names.every((n) => !LEGEND_TREND_WORD.test(n)), 'each group is named with no trend word');
  if (soFarTerm) ok(where && where.x.every((xs) => !xs.includes(soFarTerm)), `the term in progress (${soFarTerm}) is left out of Where`);
  const whereCard = await card('where_late_card', 'where_late_plot');
  ok(/^[+−-]?\d+\.\d$/.test(whereCard.figure) && /^(± \d+\.\d )?points$/.test(whereCard.unit || '') && whereCard.parts?.length === 2 &&
     whereCard.parts[1].label === 'Every course',
     `Where: the card gives a group's gap to every course, in points (${whereCard.figure} ${whereCard.unit})`);
  const bands = await readBands(page, `${NS}where_table`);
  ok(bandsFault(bands) === '' && bands?.groups.some((g) => g.name === 'Dropped early') &&
     bands?.groups.some((g) => g.name === 'Withdrew late'),
     `the table's two measures are tinted blocks (${bandsFault(bands)})`);
  const table = await readReactable(page, `${NS}where_table`, { limit: 30 });
  ok(table.rows?.[0]?.[0] === 'Every course' && table.rows.length >= 3, `every course is the table's first row (${table.rows?.[0]?.[0]})`);
  ok(table.rows?.every((r) => TREND.test(r[4]) && TREND.test(r[8])), `each share's trend is in words (${table.rows?.[0]})`);

  // Which Courses: the latest complete term, course by course.
  const lede = await page.$eval(`#${NS}courses_lede`, (el) => el.textContent.trim());
  const ledeTerm = (lede.match(/(Fall|Spring|Summer) \d{4}/) || [])[0];
  const whereTerm = await page.$eval(`#${NS}where_table_panel`, (el) => (el.textContent.match(/(Fall|Spring|Summer) \d{4}/) || [])[0]);
  ok(ledeTerm && ledeTerm === whereTerm, `Which Courses reads Where's latest complete term (${lede})`);
  const noCourse = await page.$eval(`#${NS}courses_panel`, (el) => !!el.querySelector('.empty-state'));
  if (noCourse) {
    // A term in which no course lost a student (the synthetic institution's).
    ok(true, 'Most Students Lost says when no course lost a student');
  } else {
    const courses = await readReactable(page, `${NS}courses_table`, { limit: 15 });
    const late = (courses.rows || []).map((r) => number(r[9]));
    ok(late.length >= 1 && late.every((v, i) => i === 0 || v <= late[i - 1]),
       `the courses are listed the most withdrawals first (${late.slice(0, 5)})`);
    ok(/^[A-Z]{2,4} \d{3,4}[A-Z]?$/.test(courses.rows?.[0]?.[0] || ''), `each row is a course (${courses.rows?.[0]?.slice(0, 4)})`);
    const courseBands = await readBands(page, `${NS}courses_table`);
    ok(bandsFault(courseBands) === '' && courseBands?.groups.some((g) => g.name === 'Withdrew late'),
       `its two measures are tinted blocks (${bandsFault(courseBands)})`);
    const subject = (courses.rows?.[0]?.[0] || '').split(' ')[0];
    await page.evaluate(([ns, text]) => {
      const box = document.querySelector(`#${ns}courses_table input.rt-search`);
      const set = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
      set.call(box, text);
      box.dispatchEvent(new Event('input', { bubbles: true }));
    }, [NS, subject]);
    const found = await waitFor(page, ([ns, subj]) => {
      const rows = [...document.querySelectorAll(`#${ns}courses_table .rt-tbody .rt-tr:not(.rt-tr-pad)`)];
      return rows.length > 0 && rows.every((r) => r.textContent.includes(subj));
    }, { timeout: 30000, args: [[NS, subject]] });
    ok(found, `searching for ${subject} keeps its courses alone`);
  }
  const usualRows = await page.$$eval(`#${NS}usual_table .rt-tbody .rt-tr`, (rs) => rs.length);
  const usualNone = await page.$eval(`#${NS}usual_panel`, (el) => !!el.querySelector('.empty-state'));
  if (usualRows > 0) {
    const usual = await readReactable(page, `${NS}usual_table`, { limit: 15 });
    const past = usual.rows.map((r) => number(r[8]));
    ok(usual.rows.every((r) => /^(Withdrew late|Dropped early)$/.test(r[4])) &&
       past.every((v, i) => i === 0 || v <= past[i - 1]),
       `More Than Their Usual lists the courses the most above first (${usual.rows[0]?.slice(0, 5)})`);
  } else {
    ok(usualNone, 'More Than Their Usual says when no course is above its usual');
  }

  // Who Drops: a line a class standing, beside every student. A standing is
  // drawn when the table shows its late share (at the floor) and it holds 5%
  // of every student at census; the synthetic institution may have none.
  const who = await plot('who_late_plot');
  ok(who && who.names[who.names.length - 1] === 'Every student' && who.dash[who.dash.length - 1] === 'dot' &&
     who.names.every((n) => !LEGEND_TREND_WORD.test(n)),
     `Who: every student dotted last, no trend word (${who?.names})`);
  const whoTable = await readReactable(page, `${NS}who_table`, { limit: 60 });
  ok(whoTable.rows?.[0]?.[0] === 'Every student' && whoTable.rows.length >= 3,
     `every student is the table's first row (${whoTable.rows?.[0]?.[0]})`);
  const census = number(whoTable.rows?.[0]?.[5]);
  const drawable = (whoTable.rows || []).slice(1)
    .filter((r) => r[0] !== 'Not known' && /\d/.test(r[7] || '') && number(r[5]) >= 0.05 * census);
  ok(drawable.length === 0 || who.names.length >= 2,
     `each standing large enough is drawn (${drawable.map((r) => r[0])} / ${who?.names})`);
  if (who && who.names.length >= 2) {
    const whoCard = await card('who_late_card', 'who_late_plot');
    ok(/^(± \d+\.\d )?points$/.test(whoCard.unit || '') && whoCard.parts?.[1]?.label === 'Every student',
       `Who: the card gives a group's gap to every student, in points (${whoCard.figure} ${whoCard.unit})`);
  } else {
    const said = await page.$eval(`#${NS}who_late_card`, (el) => el.textContent.trim());
    ok(said.length > 0, `with no standing drawn, the card says so (${said})`);
  }
  ok(await whoEarlyShown(), 'Who shows its early-drop chart by class standing');
  await pickWho('load');
  ok(!(await whoEarlyShown()), 'by credit load, the early-drop chart is hidden');
  const loadBands = await readBands(page, `${NS}who_table`);
  ok(bandsFault(loadBands) === '' && loadBands?.groups.length === 1 && loadBands.groups[0].name === 'Withdrew late',
     `and the table has late withdrawals only (${loadBands?.groups.map((g) => g.name)})`);
  const byLoad = await waitFor(page, (ns) => {
    const root = document.getElementById(`${ns}who_late_plot`);
    const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
    return (p?.data || []).some((t) => / credits$/.test(t.name));
  }, { timeout: 60000, args: [NS] });
  const loadLines = await plot('who_late_plot');
  ok(byLoad && loadLines.names.slice(0, -1).every((n) => / credits$/.test(n)),
     `the lines are credit-load bands, every other level not drawn (${loadLines?.names})`);
  await pickWho('major');
  ok(await whoEarlyShown(), 'by major, the early-drop chart is back');
  const majors = await readReactable(page, `${NS}who_table`, { limit: 5 });
  // The largest group may be the students with no major on record.
  const named = (majors.rows || []).slice(1).map((r) => r[0]).find((n) => /\([^()]+\)$/.test(n)) || '';
  const code = named.match(/\(([^()]*?)\)$/)?.[1]?.split(', ').pop() || '';
  ok(code.length > 0, `each major is named with its code (${named})`);
  if (code) {
    const found = await page.evaluate(async (ns, c) => {
      const box = document.querySelector(`#${ns}who_table input.rt-search`);
      if (!box) return false;
      const set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
      set.call(box, c);
      box.dispatchEvent(new Event('input', { bubbles: true }));
      await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
      const rows = [...document.querySelectorAll(`#${ns}who_table .rt-tbody .rt-tr:not(.rt-tr-pad)`)];
      return rows.length > 0 && rows.every((r) => r.textContent.includes(c));
    }, NS, code);
    ok(found, `searching for ${code} finds its major`);
  }
  await pickWho('classification');

  const methods = await page.evaluate((ns) => ['early', 'late', 'where', 'courses', 'who']
    .map((m) => document.getElementById(`${ns}method_${m}`)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every section's method is filled (${methods})`);

  await page.screenshot({ path: '/tmp/cedar-drops.png', fullPage: true });

  // The switch redraws what was read, on the same scale; it reads nothing again.
  await page.evaluate((ns) => document.querySelector(`input[name="${ns}dp_by"][value="level"]`).click(), NS);
  const redrawn = await waitFor(page, (ns) => {
    const root = document.getElementById(`${ns}where_late_plot`);
    const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
    return (p?.data || []).some((t) => t.name === 'Lower division');
  }, { timeout: 60000, args: [NS] });
  ok(redrawn, 'the switch to course level redraws Where by level');
  await waitForIdle(page, { timeout: 60000 });
  const byLevel = await plot('where_late_plot');
  ok(byLevel && where && byLevel.range.join(',') === where.range.join(','),
     `the chart keeps one scale across the switch (${where?.range} / ${byLevel?.range})`);
  ok((await scopeText()) === opened, 'and the scope read is the same');

  // A control changed alone re-reads nothing; the button reads the new scope.
  await page.evaluate((ns) => document.querySelector(`input[name="${ns}dp_term_type"][value="spring"]`).click(), NS);
  await waitForIdle(page, { timeout: 60000 });
  ok((await scopeText()) === opened, 'a term type changed and not run re-reads nothing');
  await runAndWait(page, `${NS}dp_button`, { timeout: 300000 });
  const spring = await waitFor(page, (ns) => /spring terms/.test(document.getElementById(`${ns}scope`)?.textContent || ''),
                               { timeout: 300000, args: [NS] });
  ok(spring, 'Show Drops reads spring terms');
  await waitBuilt();

  await connect(page, { tab: 'drops', search: 'tab=drops&autorun=true&term_type=spring&campus=ABQ&by=campus&who=load', expect: 'Drops' });
  const restored = await waitFor(page, (ns) =>
    document.querySelector(`input[name="${ns}dp_term_type"]:checked`)?.value === 'spring' &&
    document.querySelector(`input[name="${ns}dp_by"]:checked`)?.value === 'campus' &&
    document.querySelector(`input[name="${ns}dp_who"]:checked`)?.value === 'load' &&
    [...(document.getElementById(`${ns}dp_campus`)?.selectedOptions || [])].map((o) => o.value).join(',') === 'ABQ',
    { timeout: 60000, args: [NS] });
  ok(restored, 'a link restores the term type, campus and both groupings');
  if (restored) {
    const ran = await waitFor(page, (ns) => {
      const text = document.getElementById(`${ns}scope`)?.textContent || '';
      return /spring terms/.test(text) && /Campus\s*ABQ(?!,)/.test(text);
    }, { timeout: 300000, args: [NS] });
    ok(ran, 'and runs it');
    await waitBuilt();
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
console.log('\nall passed');
