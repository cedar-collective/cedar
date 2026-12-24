// Bird's Eye > Course Formats: how students do in each kind of section, who
// takes each and which colleges teach it (R/modules/course-formats.R over
// build_course_formats()).
//
// Asserts the tab opens built, with no click, on lower division, ABQ and EA
// and a section's length; each term's bar is the formats' shares adding to
// 100%; the rate chart draws a line a format and every student's last, each
// named with its trend; the latest term's table sets attempts beside DFW
// grades; the same course taught two ways fills in after the page, a card a
// format, its gap line named with its trend and a course table whose two
// sides are tinted; which majors take each kind of section, one kind at a
// time by its own switch (never the full term), a pair of bars a major beside
// the full term, its table's two sides tinted, another kind drawn on the same
// scale and the delivery switch offering online; length and delivery
// together, who takes each and where
// each is taught are tables whose grouped columns are tinted and whose shares
// add up;
// the list of the schedule's codes; every method slot filled; the switch to
// delivery redraws without re-reading, shows the note on the pandemic terms
// and reads online against in person with the main and online campuses
// together; a level changed alone re-reads nothing and Show Course Formats then
// re-reads the page; a copied link restores the level, term type, campus
// and the way of reading, and runs; and a link to one college (AS where
// offered) restores it, names it on the bar, and lists its departments where
// each is taught, each row adding to 100%.
//
//   node tests/e2e/course-formats.test.mjs

import { launch, connect, setInput, waitFor, waitForIdle, requireIds, waitForSelector,
         readReactable, runAndWait, readBands, bandsFault, outputsInError, LEGEND_TREND_WORD } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'course_formats-';

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const plot = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  return { names: p.data.map((t) => t.name), types: p.data.map((t) => t.type), dash: p.data.map((t) => t.line?.dash || ''),
           x: p.data.map((t) => [...(t.x || [])].map(String)), y: p.data.map((t) => [...(t.y || [])].map(Number)) };
}, `${NS}${id}`);
const scopeText = () => page.$eval(`#${NS}scope`, (el) => el.innerText.replace(/\s+/g, ' ').trim());
const percents = (cells) => cells.map((c) => parseFloat(c)).filter((v) => !Number.isNaN(v));
const sum = (xs) => xs.reduce((a, b) => a + b, 0);

const waitBuilt = async () => {
  await waitForSelector(page, `#${NS}latest_table .rt-tbody .rt-tr`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
};
// Each term's bar: the formats' shares of that term.
const barTotals = (bars) => {
  const totals = {};
  bars.x.forEach((xs, t) => xs.forEach((x, i) => { totals[x] = (totals[x] || 0) + bars.y[t][i]; }));
  return Object.values(totals);
};

try {
  await connect(page, { tab: 'course-formats', expect: 'Course Formats' });
  await waitBuilt();
  await requireIds(page, [`${NS}cf_level`, `${NS}cf_campus`, `${NS}cf_college`, `${NS}cf_from_term`, `${NS}cf_to_term`, `${NS}cf_term_type`,
                          `${NS}cf_button`, `${NS}cf_copy_url`, `${NS}cf_axis`, `${NS}share_plot`, `${NS}rate_plot`,
                          `${NS}latest_table`, `${NS}crossed_table`, `${NS}who_table`, `${NS}where_table`, `${NS}code_table`,
                          `${NS}majors_switch`, `${NS}majors_plot_ui`, `${NS}majors_table`]);
  const campuses = await page.$eval(`#${NS}cf_campus`, (el) => [...el.selectedOptions].map((o) => o.value).sort());
  ok(campuses.join(',') === 'ABQ,EA', `the page opens on ABQ and EA (${campuses})`);
  const level = await page.$eval(`#${NS}cf_level`, (el) => el.value);
  const axis = await page.$eval(`input[name="${NS}cf_axis"]:checked`, (el) => el.value);
  ok(level === 'lower' && axis === 'length', `it opens on lower division, read by length (${level}, ${axis})`);
  const opened = await scopeText();
  ok(/lower division/i.test(opened) && /Attempts/i.test(opened), `the scope bar says what was read (${opened.slice(0, 90)})`);
  // The sections kept for accelerated online programs' students are left out,
  // and the bar counts them (the opening scope has some on the online campus).
  const leftOut = opened.match(/Left out\s*([\d,]+ attempts in [\d,]+ sections[^A-Z]*)/i);
  ok(leftOut !== null, `the bar counts the program sections left out (${leftOut ? leftOut[1].trim() : opened.slice(-120)})`);

  const bars = await plot('share_plot');
  ok(bars && bars.types.every((t) => t === 'bar') && bars.names[0] === 'Full term' && bars.names.length >= 3,
     `a bar a term, split by length, full term first (${bars?.names})`);
  const totals = bars ? barTotals(bars) : [];
  ok(totals.length >= 4 && totals.every((t) => Math.abs(t - 100) < 0.01), `each term's formats add to 100% (${totals.length} terms)`);

  const lines = await plot('rate_plot');
  ok(lines && lines.names.length >= 3 && /^Every student/.test(lines.names[lines.names.length - 1]),
     `a line a format and every student's last (${lines?.names})`);
  ok(lines && lines.names.every((n) => !LEGEND_TREND_WORD.test(n)), `each line is named for its format, with no trend word (${lines?.names})`);
  ok(lines && lines.dash[lines.dash.length - 1] === 'dot' && lines.dash.slice(0, -1).every((d) => d !== 'dot'),
     'only every student\'s line is dotted');

  const latestTitle = await page.$eval(`#${NS}latest`, (el) => el.textContent);
  ok(/(Fall|Spring|Summer) \d{4}, Format by Format/.test(latestTitle), 'the latest-term table is headed by its term');
  const latest = await readReactable(page, `${NS}latest_table`, { limit: 30 });
  ok(latest.rows?.length >= 3 && latest.rows.every((r) => r.length === 6), `the latest term lists each format with six columns (${latest.rows?.length} rows)`);
  const attemptShares = sum(percents((latest.rows || []).map((r) => r[2])));
  ok(Math.abs(attemptShares - 100) < 1, `the formats' shares of the attempts add to 100% (${attemptShares.toFixed(1)})`);

  const crossedBands = await readBands(page, `${NS}crossed_table`);
  ok(bandsFault(crossedBands) === '', `length and delivery together: each delivery's two columns are one tinted block (${bandsFault(crossedBands)})`);
  ok(crossedBands?.groups.some((g) => g.name === 'In person') && crossedBands?.groups.some((g) => g.name === 'Online'),
     `its groups are the deliveries (${crossedBands?.groups.map((g) => g.name)})`);
  const crossed = await readReactable(page, `${NS}crossed_table`, { limit: 30 });
  ok(crossed.rows?.[0]?.[0] === 'Full term', `its rows are the lengths (${crossed.rows?.map((r) => r[0])})`);

  const whoBands = await readBands(page, `${NS}who_table`);
  ok(bandsFault(whoBands) === '', `who takes each: the formats' columns are one tinted block (${bandsFault(whoBands)})`);
  const who = await readReactable(page, `${NS}who_table`, { limit: 40 });
  const whoCols = (who.rows?.[0]?.length || 0) - 1;
  const whoSums = [...Array(Math.max(whoCols, 0)).keys()].map((k) => sum(percents((who.rows || []).map((r) => r[k + 1]))));
  ok(whoCols >= 3 && whoSums.every((s) => Math.abs(s - 100) < 1.5), `each format's column adds to 100% (${whoSums.map((s) => s.toFixed(1))})`);
  ok(who.rows?.some((r) => /New students/.test(r[0])), 'students are set in the group they began the term in');

  const whereBands = await readBands(page, `${NS}where_table`);
  ok(bandsFault(whereBands) === '', `where each is taught: the formats' columns are one tinted block (${bandsFault(whereBands)})`);
  const where = await readReactable(page, `${NS}where_table`, { limit: 40 });
  const whereSums = (where.rows || []).map((r) => sum(percents(r.slice(2))));
  ok(where.rows?.length >= 3 && whereSums.every((s) => Math.abs(s - 100) < 1.5), `each college's row adds to 100% (${where.rows?.length} colleges)`);

  const codes = await readReactable(page, `${NS}code_table`, { limit: 40 });
  const parts = [...new Set((codes.rows || []).map((r) => r[0]))];
  ok(parts.includes('Length') && parts.includes('Delivery') && codes.rows.some((r) => r[2] === 'Full term'),
     `the schedule's codes are listed with the format each is read as (${codes.rows?.length} rows)`);

  // The same course taught two ways: read after the page, then filled in.
  await waitForSelector(page, `#${NS}compare_cards .finding-card`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  const cards = await page.$$eval(`#${NS}compare_cards .finding-card`, (els) => els.map((el) => ({
    title: el.querySelector('.card-eyebrow')?.innerText.trim(),
    headline: el.querySelector('.stat-headline .stat-num')?.innerText.trim() || '' })));
  ok(cards.length >= 2 && cards.every((c) => c.title !== 'FULL TERM' && c.title !== 'Full term'),
     `a card each format but the full term (${cards.map((c) => c.title)})`);
  ok(cards.some((c) => /points|No gap/.test(c.headline)), `a card leads with its gap (${cards.map((c) => c.headline)})`);
  const chances = await page.$$eval(`#${NS}compare_cards .finding-card`, (els) => els.map((el) =>
    [...el.querySelectorAll('.stat-compare')].map((n) => n.textContent.trim()).find((t) => /^Chance alone/.test(t)) || ''));
  ok(cards.some((c) => / ± \d+\.\d points$/.test(c.headline)) && chances.every((t) => t === ''),
     `a compared card's gap has its ± after it, and no line under it repeats it (${cards.map((c) => c.headline)})`);
  const gaps = await plot('compare_plot');
  ok(gaps && /^No gap/.test(gaps.names[0]) && gaps.dash[0] === 'dot' && gaps.names.length > 1 && gaps.names.slice(1).every((n) => !LEGEND_TREND_WORD.test(n)),
     `the gap line a format, each under its format's name, beside no gap (${gaps?.names})`);
  // The same gap among one group of students at a time.
  const groups = await readReactable(page, `${NS}compare_band_table`, { limit: 25 });
  const kindsOfGroup = [...new Set(groups.rows.map((r) => r[1]))];
  ok(groups.headers.join('|').toLowerCase() ===
       'length|students grouped by|group|attempts in courses taught both ways|dfw rate|full term in the same courses|gap, points' &&
     kindsOfGroup.join('|') === 'Standing|GPA coming in',
     `by standing and GPA coming in: a row a group, by standing and then by GPA (${groups.headers}; ${kindsOfGroup})`);
  ok(groups.rows.length >= 4 && groups.rows.every((r) => /^(—|[+−]?\d+\.\d ± \d+\.\d)$/.test(r[6])) &&
     groups.rows.some((r) => / ± /.test(r[6])),
     `each group's gap has its ± in the same cell, and a small group shows none (${groups.rows.slice(0, 4).map((r) => `${r[2]}: ${r[6]}`)})`);
  const compareBands = await readBands(page, `${NS}compare_course_table`);
  ok(bandsFault(compareBands) === '' && compareBands?.groups.some((g) => g.name === 'Full term'),
     `course by course: each side's columns are one tinted block (${compareBands?.groups.map((g) => g.name)})`);

  // Which majors take each: one kind of section at a time, beside the full term.
  await waitForSelector(page, `#${NS}majors_plot.js-plotly-plot`, { timeout: 120000 });
  const kinds = await page.$$eval(`input[name="${NS}cf_major_format"]`, (els) => els.map((el) => el.value));
  ok(kinds.length >= 1 && !kinds.includes('Full term'), `the majors switch offers each kind but the full term (${kinds})`);
  const majorsPlot = () => page.evaluate((el) => {
    const p = document.querySelector(`#${el}.js-plotly-plot`);
    return p?.data ? { names: p.data.map((t) => t.name), types: p.data.map((t) => t.type), majors: [...(p.data[0].y || [])].length,
                       range: (p.layout?.xaxis?.range || []).map(Number) } : null;
  }, `${NS}majors_plot`);
  const firstKind = await majorsPlot();
  ok(firstKind?.names.join('|') === `Full term sections|${kinds[0]} sections` && firstKind.types.every((t) => t === 'bar') &&
     firstKind.majors >= 1 && firstKind.majors <= 10,
     `a pair of bars a major, at most ten, the kind beside the full term (${firstKind?.names}; ${firstKind?.majors} majors)`);
  const majorsBands = await readBands(page, `${NS}majors_table`);
  ok(bandsFault(majorsBands) === '' && majorsBands?.groups.map((g) => g.name).join('|') === `${kinds[0]} sections|Full term sections`,
     `its table's two sides are each one tinted block (${majorsBands?.groups.map((g) => g.name)})`);
  const majorsRows = await readReactable(page, `${NS}majors_table`, { limit: 15 });
  ok(/^major$/i.test(majorsRows.headers?.[0] || '') && majorsRows.rows?.length >= 1, `the table lists the majors (${majorsRows.rows?.length} rows)`);
  if (kinds.length >= 2) {
    await page.evaluate((ns, v) => document.querySelector(`input[name="${ns}cf_major_format"][value="${v}"]`).click(), NS, kinds[1]);
    const switched = await waitFor(page, (ns, v) => document.querySelector(`#${ns}majors_plot.js-plotly-plot`)?.data?.[1]?.name === `${v} sections`,
                                   { timeout: 60000, args: [NS, kinds[1]] });
    ok(switched, `another kind redraws the chart (${kinds[1]})`);
    await waitForIdle(page, { timeout: 60000 });
    const secondKind = await majorsPlot();
    ok(firstKind.range.length === 2 && firstKind.range.join() === secondKind?.range.join(),
       `and keeps its scale (${firstKind.range} / ${secondKind?.range})`);
  }

  const methods = await page.evaluate((ns) => ['share', 'rate', 'crossed', 'who', 'majors', 'where', 'codes', 'compare']
    .map((m) => document.getElementById(`${ns}method_${m}`)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every section's method is filled (${methods})`);
  ok(!(await page.$(`#${NS}delivery_note details`)), 'read by length, the page carries no note on delivery codes');

  await page.screenshot({ path: '/tmp/cedar-course-formats.png', fullPage: true });

  // The switch redraws what was read; it reads nothing again.
  await page.evaluate((ns) => document.querySelector(`input[name="${ns}cf_axis"][value="delivery"]`).click(), NS);
  const redrawn = await waitFor(page, (ns) => {
    const root = document.getElementById(`${ns}share_plot`);
    const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
    return p?.data?.[0]?.name === 'In person';
  }, { timeout: 60000, args: [NS] });
  ok(redrawn, 'the switch to delivery redraws the bars by delivery');
  await waitForIdle(page, { timeout: 60000 });
  ok((await scopeText()) === opened, 'and the scope read is the same');
  const deliveryLines = await plot('rate_plot');
  ok(deliveryLines?.names.some((n) => /^Online/.test(n)) && /^Every student/.test(deliveryLines.names[deliveryLines.names.length - 1]),
     `the rate chart draws the deliveries (${deliveryLines?.names})`);
  const online = await waitFor(page, (ns) => [...document.querySelectorAll(`#${ns}compare_cards .card-eyebrow`)]
    .some((el) => /online/i.test(el.innerText)), { timeout: 300000, args: [NS] });
  ok(online, 'read by delivery, online is set against in person');
  const onlineMajors = await waitFor(page, (ns) => [...document.querySelectorAll(`input[name="${ns}cf_major_format"]`)]
    .some((el) => el.value === 'Online') && ![...document.querySelectorAll(`input[name="${ns}cf_major_format"]`)].some((el) => el.value === 'In person'),
    { timeout: 60000, args: [NS] });
  ok(onlineMajors, 'and the majors switch offers online, never in person');
  // A line leads to Retention's After Dropping a Class, set to the term type.
  const toRetention = await page.$eval(`#${NS}retention_link a`, (a) => a.getAttribute('href')).catch(() => '');
  ok(/tab=retention\b/.test(toRetention) && /term_type=fall\b/.test(toRetention), `a line leads to Retention set to falls (${toRetention})`);
  await waitForIdle(page, { timeout: 300000 });
  const byDelivery = await readReactable(page, `${NS}compare_course_table`, { limit: 15 });
  ok(byDelivery.rows?.some((r) => r[2] === 'ABQ + EA'), `the main and online campuses are read together (${byDelivery.rows?.[0]?.slice(0, 3)})`);
  const gapAt = (byDelivery.headers || []).findIndex((h) => /^gap, points$/i.test(h));
  ok(gapAt > 0 && !byDelivery.headers.some((h) => /chance alone/i.test(h))
     && byDelivery.rows.some((r) => / ± \d+\.\d$/.test(r[gapAt])),
     `each course's gap has its ± in its own cell (${byDelivery.headers}: ${byDelivery.rows[0]?.[gapAt]})`);
  const termsRead = await page.$eval(`#${NS}cf_from_term`, (el) => el.value);
  if (parseInt(termsRead, 10) <= 202110) {
    const note = await page.$eval(`#${NS}delivery_note`, (el) => el.querySelector('details.cedar-fold-warning summary')?.innerText || '');
    ok(/how a section was listed/.test(note), `read by delivery across 2020 and 2021, a folded caveat says the code is the listing (${note.slice(0, 60)})`);
  }

  // A control changed alone re-reads nothing; the button reads the new scope.
  await setInput(page, `${NS}cf_level`, 'upper');
  await waitForIdle(page, { timeout: 60000 });
  ok((await scopeText()) === opened, 'a level changed and not run re-reads nothing');
  await runAndWait(page, `${NS}cf_button`, { timeout: 300000 });
  const upper = await waitFor(page, (ns) => /upper division/i.test(document.getElementById(`${ns}scope`)?.innerText || ''),
                              { timeout: 300000, args: [NS] });
  ok(upper, 'Show Course Formats reads upper division');
  await waitBuilt();

  await connect(page, { tab: 'course-formats', search: 'tab=course-formats&autorun=true&level=upper&term_type=spring&campus=EA&axis=delivery',
                        expect: 'Course Formats' });
  const restored = await waitFor(page, (ns) =>
    document.getElementById(`${ns}cf_level`)?.value === 'upper' &&
    document.querySelector(`input[name="${ns}cf_term_type"]:checked`)?.value === 'spring' &&
    document.querySelector(`input[name="${ns}cf_axis"]:checked`)?.value === 'delivery' &&
    [...(document.getElementById(`${ns}cf_campus`)?.selectedOptions || [])].map((o) => o.value).join(',') === 'EA',
    { timeout: 60000, args: [NS] });
  ok(restored, 'a link restores the level, term type, campus and the way of reading');
  if (restored) {
    const ran = await waitFor(page, (ns) => {
      const text = document.getElementById(`${ns}scope`)?.innerText || '';
      return /upper division/i.test(text) && /spring/i.test(text);
    }, { timeout: 300000, args: [NS] });
    ok(ran, 'and runs it');
    await waitBuilt();
    const eaBars = await plot('share_plot');
    ok(eaBars?.names[0] === 'Online' || eaBars?.names.includes('Online'), `the restored view is read by delivery (${eaBars?.names})`);
  }

  // One college: the courses it offers, its departments where each is taught.
  const collegeOptions = await page.$eval(`#${NS}cf_college`, (el) => (el.selectize ? Object.values(el.selectize.options) : []));
  const pick = collegeOptions.find((o) => o.value === 'AS') || collegeOptions[0];
  const pickName = pick.label.replace(/ \([^()]*\)$/, '');
  await connect(page, { tab: 'course-formats', search: `tab=course-formats&autorun=true&level=lower&term_type=fall&campus=ABQ,EA&college=${pick.value}`,
                        expect: 'Course Formats' });
  const collegePicked = await waitFor(page, (ns, c) =>
    (document.getElementById(`${ns}cf_college`)?.selectize?.getValue() || []).join(',') === c, { timeout: 60000, args: [NS, pick.value] });
  ok(collegePicked, `a link restores the college (${pick.value})`);
  if (collegePicked) {
    await waitFor(page, (ns, n) => (document.getElementById(`${ns}scope`)?.innerText || '').includes(n),
                  { timeout: 300000, args: [NS, pickName] });
    await waitBuilt();
    ok((await scopeText()).includes(`offered by ${pickName}`), `the bar says whose courses are read (${(await scopeText()).slice(0, 140)})`);
    const depts = await readReactable(page, `${NS}where_table`, { limit: 40 });
    const deptSums = (depts.rows || []).map((r) => sum(percents(r.slice(2))));
    ok(/^department$/i.test(depts.headers?.[0] || '') && depts.rows?.length >= 2 &&
       !depts.rows.some((r) => collegeOptions.some((o) => o.label.replace(/ \([^()]*\)$/, '') === r[0])) &&
       deptSums.every((x) => Math.abs(x - 100) < 1.5),
       `where each is taught lists its departments, each adding to 100% (${depts.headers?.[0]}: ${depts.rows?.slice(0, 3).map((r) => r[0])})`);
    const question = await page.$eval(`#${NS}where_question`, (el) => el.textContent.trim());
    ok(/each department's teaching/.test(question), `its question names departments (${question})`);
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
