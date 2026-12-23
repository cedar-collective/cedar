// Bird's Eye > DFW Rates: how lower-division DFW rates are moving and where
// to act (R/modules/dfw-rates.R over build_dfw_dashboard()).
//
// Asserts the tab opens on fall terms, built with no click: the
// latest-term and trend cards, the term bars split into the four kinds of DFW
// grade with each bar's total labelled, the concentration figure whose parts
// add to its headline, the course bars and table ranked by DFW grades or by
// DFW rate with both numbers on every bar, the rising/falling/swinging
// cards with the slope chart; how far apart sections are and where the listed
// courses' sections are heading, the term-by-term line in the first card (no
// chart of its own), the bars and a table
// ranked furthest apart first with each course's direction in words; the
// campus and college tables; every method slot filled; no instructor anywhere; a term
// type changed alone re-reads nothing, and Show DFW Rates then re-reads the page; ABQ and EA as the opening campuses, with the
// campus table still setting every campus side by side; trend cells that are
// a line with no word; no Swings column; a From term that shortens the series;
// a copied link that restores the term type, campus and term range and runs;
// and a link to one college: the heading names it, a card gives its gap from
// UNM, UNM's rate is a dotted line over its bars, the scope bar says whose
// courses are read, its departments stand where the colleges were, its
// courses alone are listed, and it links to the College page and to Course
// Formats.
//
//   node tests/e2e/dfw-rates.test.mjs

import { launch, connect, setInput, waitFor, waitForIdle, requireIds, waitForSelector,
         readReactable, runAndWait, colIndex, LEGEND_TREND_WORD } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'dfw_rates-';

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const plot = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  return { names: p.data.map((t) => t.name), n: p.data.map((t) => (t.x || []).length),
           annotations: (p.layout?.annotations || []).map((a) => a.text) };
}, `${NS}${id}`);

const cards = (id) => page.evaluate((el) => [...document.querySelectorAll(`#${el} .finding-card`)].map((c) => ({
  title: c.querySelector('.card-eyebrow span')?.textContent.trim(),
  headline: c.querySelector('.stat-headline .stat-num')?.textContent.trim(),
  parts: [...c.querySelectorAll('.segment-legend-count')].map((s) => parseInt(s.textContent.replace(/,/g, ''), 10)),
  notes: [...c.querySelectorAll('.stat-compare')].map((n) => n.textContent.trim()),
})), `${NS}${id}`);

const waitBuilt = async (termType) => {
  await waitFor(page, (t) => document.querySelector('input[name="dfw_rates-dr_term_type"]:checked')?.value === t,
                { timeout: 60000, args: [termType] });
  await waitForSelector(page, `#${NS}overall_finding .finding-card`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  await waitFor(page, () => !!document.querySelector('#dfw_rates-section_table .rt-tbody'), { timeout: 120000 });
};

try {
  await connect(page, { tab: 'dfw-rates', expect: 'DFW Rates' });
  await waitBuilt('fall');
  await requireIds(page, ['dfw_rates-dr_term_type', 'dfw_rates-dr_campus', 'dfw_rates-dr_from_term',
                          'dfw_rates-dr_to_term', 'dfw_rates-dr_button', 'dfw_rates-dr_copy_url',
                          'dfw_rates-overall_plot', 'dfw_rates-course_table', 'dfw_rates-campus_table',
                          'dfw_rates-standing_plot', 'dfw_rates-standing_latest', 'dfw_rates-struggle_groups',
                          'dfw_rates-struggle_table', 'dfw_rates-struggle_courses', 'dfw_rates-method_struggle']);
  const campuses = await page.$eval('#dfw_rates-dr_campus', (el) => [...el.selectedOptions].map((o) => o.value).sort());
  ok(campuses.join(',') === 'ABQ,EA', `the page opens on ABQ and EA (${campuses})`);

  const overall = await cards('overall_finding');
  ok(overall.map((c) => c.title).join('|') === 'Latest term|Trend', `latest-term and trend cards (${overall.map((c) => c.title)})`);
  ok(/%$/.test(overall[0]?.headline || ''), `the latest term leads with its rate (${overall[0]?.headline})`);

  const bars = await plot('overall_plot');
  ok(bars && bars.names.join('|') === 'Withdrew (W)|F|D or C-|Other nonpassing', `the term bars stack the four kinds (${bars?.names})`);
  ok(bars && bars.annotations.length === bars.n[0] && bars.n[0] >= 4, `each term's bar carries its total (${bars?.annotations.length} of ${bars?.n[0]})`);

  const [conc] = await cards('concentration');
  const total = parseInt((conc?.headline || '').replace(/,/g, ''), 10);
  ok(conc && conc.parts.length === 3 && conc.parts.reduce((a, b) => a + b, 0) === total,
     `the concentration parts add to its ${total} DFW grades (${conc?.parts})`);

  const courseBars = await plot('course_bars');
  ok(courseBars && courseBars.n.reduce((a, b) => a + b, 0) === 15, `fifteen course bars (${courseBars?.n})`);
  const courses = await readReactable(page, `${NS}course_table`, { limit: 15 });
  ok(courses.rows?.length === 15, `the course table shows its first 15 rows (${courses.rows?.length})`);
  ok(courses.rows?.[0]?.[0] === '1', `the table is ranked from the course with the most DFW grades (${courses.rows?.[0]?.[0]})`);
  ok(courses.rows?.every((r) => ['ABQ', 'EA'].includes(r[2])), `the course table holds ABQ and EA courses (${[...new Set(courses.rows?.map((r) => r[2]))]})`);
  ok(!courses.headers?.some((h) => /swings/i.test(h)), `no Swings column (${courses.headers})`);
  const trendWords = await page.evaluate(() => [...document.querySelectorAll('#dfw_rates-course_table .rt-tbody .rt-tr')]
    .map((r) => r.lastElementChild?.innerText.trim()).filter(Boolean));
  ok(trendWords.length === 0, `a trend cell is its line, with no word (${trendWords.slice(0, 3)})`);

  // Rank courses by DFW grades (as it opens) or by DFW rate: the bar is the
  // measure ranked, and every bar names both its grades and its rate.
  const barsInOrder = () => page.evaluate((id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    if (!p?.data) return null;
    const pts = p.data.flatMap((t) => [].concat(t.y).map((y, i) => ({ y, x: [].concat(t.x)[i], text: [].concat(t.text)[i] })));
    const order = [...(p.layout.yaxis.categoryarray || [])].reverse();
    return { axis: p.layout.xaxis.title?.text || '', pts: order.map((y) => pts.find((q) => q.y === y)) };
  }, `${NS}course_bars`);
  const falling = (xs) => xs.every((x, i) => i === 0 || xs[i - 1] >= x);
  const bothNumbers = /^[\d,]+ of [\d,]+ \u00b7 \d+\.\d%$/;
  const byCount = await barsInOrder();
  ok(byCount && /DFW grades/.test(byCount.axis) && falling(byCount.pts.map((q) => q.x)) && byCount.pts.every((q) => bothNumbers.test(q?.text || '')),
     `ranked by DFW grades, most first, each bar naming its grades and its rate (${byCount?.pts?.[0]?.text})`);
  await setInput(page, `${NS}course_rank`, 'rate');
  await waitFor(page, (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return /rate/i.test(p?.layout?.xaxis?.title?.text || '');
  }, { timeout: 60000, args: [`${NS}course_bars`] });
  await waitForIdle(page, { timeout: 60000 });
  const byRate = await barsInOrder();
  ok(byRate && falling(byRate.pts.map((q) => q.x)) && byRate.pts.every((q) => bothNumbers.test(q?.text || '')),
     `ranked by DFW rate, highest first, each bar still naming both (${byRate?.pts?.[0]?.text})`);
  ok(byRate && byRate.pts.map((q) => q.y).join() !== byCount.pts.map((q) => q.y).join(), 'the two rankings list different courses first');
  const rateTable = await readReactable(page, `${NS}course_table`, { limit: 15 });
  const rateCol = colIndex(rateTable.headers || [], 'DFW rate');
  const tableRates = (rateTable.rows || []).map((r) => parseFloat(r[rateCol]));
  ok(rateCol >= 0 && tableRates.length === 15 && falling(tableRates) && colIndex(rateTable.headers, 'Cumulative share') < 0,
     `the table follows, highest rate first, with no running share (${tableRates.slice(0, 3)})`);
  await setInput(page, `${NS}course_rank`, 'count');
  await waitForIdle(page, { timeout: 60000 });

  const change = await cards('change_cards');
  ok(change.map((c) => c.title).join('|') === 'Rising|Falling|Swinging', `rising, falling and swinging cards (${change.map((c) => c.title)})`);
  const slopes = await plot('slope_plot');
  ok(slopes && slopes.names.every((n) => ['Rising', 'Falling'].includes(n)), `the slope chart holds rising and falling courses (${slopes?.names})`);

  const section = await cards('section_finding');
  ok(section.map((c) => c.title).join('|') === 'How far apart|Direction', `how-far-apart and direction cards (${section.map((c) => c.title)})`);
  ok(/^\d+\.\d$/.test(section[0]?.headline || ''), `the first card leads with points apart (${section[0]?.headline})`);
  const spreading = parseInt((section[1]?.headline || '').replace(/,/g, ''), 10);
  ok(section[1]?.parts.length === 3 && section[1].parts[0] === spreading,
     `the direction card splits the listed courses three ways, led by the ${spreading} spreading (${section[1]?.parts})`);
  const listedCourses = (section[1]?.parts || []).reduce((a, b) => a + b, 0);
  // Every course pooled, each term: a small line in the first card, no chart of its own.
  const spreadLine = await page.evaluate((el) => {
    const card = document.querySelector(`#${el} .finding-card`);
    const line = card?.querySelector('svg polyline');
    return { points: line ? line.getAttribute('points').trim().split(/\s+/).length : 0,
             title: line?.closest('span[title]')?.getAttribute('title') || '' };
  }, `${NS}section_finding`);
  ok(spreadLine.points >= 4 && /^Points apart each term: /.test(spreadLine.title),
     `the how-far-apart card draws every course term by term, ${spreadLine.points} terms, with each term's points on hover`);
  ok(!(await page.$(`#${NS}spread_terms_plot`)), 'no separate term-by-term chart');
  const directions = ['Spreading', 'Consolidating', 'No clear change'];
  const spreadBars = await plot('spread_course_bars');
  const nBars = (spreadBars?.n || []).reduce((a, b) => a + b, 0);
  ok(spreadBars && spreadBars.names.every((n) => directions.includes(n)) && nBars === Math.min(15, listedCourses),
     `a bar for each of the ${Math.min(15, listedCourses)} courses furthest apart, by direction (${nBars}: ${spreadBars?.names})`);
  const sectionTable = await readReactable(page, `${NS}section_table`, { limit: 15 });
  // Headers are read as drawn, in capitals.
  const direction = (sectionTable.headers || []).findIndex((h) => /^direction$/i.test(h));
  ok(sectionTable.rows?.length > 0 && sectionTable.rows.every((r) => directions.includes(r[direction])),
     `the section table names each course's direction (${[...new Set(sectionTable.rows?.map((r) => r[direction]))]})`);
  const points = (sectionTable.rows || []).map((r) => parseFloat(r[2]));
  ok(points.length > 1 && points.every((v, i) => i === 0 || v <= points[i - 1]),
     `the section table runs from the course furthest apart (${points.slice(0, 3)})`);
  // textContent: the table is in a closed fold, where innerText reads nothing (I127).
  const sectionPages = await page.$eval('#dfw_rates-section_table .rt-page-info', (el) => el.textContent).catch(() => '');
  ok(new RegExp(`of ${listedCourses} rows`).test(sectionPages.replace(/,/g, '')),
     `the section table lists the ${listedCourses} courses the direction card counts (${sectionPages})`);

  for (const id of ['campus_table', 'college_table']) {
    const t = await readReactable(page, `${NS}${id}`, { limit: 5 });
    ok(t.rows?.length > 0 && t.rows.every((r) => r.length === 5), `${id} lists groups with a trend cell (${t.rows?.length})`);
  }
  const campusRows = await readReactable(page, `${NS}campus_table`, { limit: 20 });
  ok(campusRows.rows?.length > 2, `the campus table sets every campus side by side, not only ABQ and EA (${campusRows.rows?.length})`);

  // By Classification: a line a group beside every student's, each named with
  // its trend; the latest term's attempts and DFW grades group by group.
  const standing = await plot('standing_plot');
  ok(standing && standing.names.length >= 3 && standing.names.length <= 9,
     `the classification chart draws a few groups, not every one (${standing?.names.length} lines)`);
  ok(standing && /^Every student/.test(standing.names[standing.names.length - 1]) && /^New students/.test(standing.names[0]),
     `it runs from a first term here to every student's line (${standing?.names[0]} … ${standing?.names[standing.names.length - 1]})`);
  ok(standing && standing.names.every((n) => !LEGEND_TREND_WORD.test(n)), `each line is named for its group, with no trend word (${standing?.names.slice(0, 2)})`);
  const latest = await readReactable(page, `${NS}standing_table`, { limit: 30 });
  ok(latest.rows?.length >= standing?.names.length - 1 && latest.rows.every((r) => r.length === 6),
     `the latest term lists every group, drawn or not (${latest.rows?.length} rows)`);
  const shareOf = (col) => (latest.rows || []).map((r) => parseFloat(r[col])).filter((v) => !Number.isNaN(v)).reduce((a, b) => a + b, 0);
  ok(Math.abs(shareOf(2) - 100) < 1, `the groups' shares of the attempts add to 100% (${shareOf(2).toFixed(1)})`);
  ok(shareOf(4) > 90 && shareOf(4) < 100.5, `their shares of the DFW grades add to about 100%, small groups left blank (${shareOf(4).toFixed(1)})`);
  const latestTitle = await page.$eval(`#${NS}standing_latest`, (el) => el.textContent);
  ok(/(Fall|Spring|Summer) \d{4}, Group by Group/.test(latestTitle), 'the latest-term table is headed by its term');
  // The table is in a closed fold, which readReactable() opens while it reads
  // (I127). It lists the groups that have a trend, on one page, so there is no
  // page count to read: every group drawn has a row, less every student's line.
  const standingTrend = await readReactable(page, `${NS}standing_trend_table`, { limit: 30 });
  ok(standingTrend.rows?.length >= standing?.names.length - 1 && standingTrend.rows.every((r) => r[0]?.length > 0),
     `the fold under the chart holds a trend for each group drawn (${standingTrend.rows?.length} rows)`);

  // Who Struggles in Every Course: each group's two gaps on one line, its
  // rates behind the chart, the overlap said in a caveat, and the courses
  // whose students fail more of their others, each bar naming both rates.
  const struggle = await plot('struggle_plot');
  ok(struggle && struggle.names.join('|') === 'Beside every other student|Beside students with the same GPA'
     && struggle.n[0] >= 8 && struggle.n[1] > 0 && struggle.n[1] < struggle.n[0],
     `the group chart sets each group's gap beside its same-GPA gap, high-school GPA with one (${struggle?.names}: ${struggle?.n})`);
  const groupRows = await readReactable(page, `${NS}struggle_table`, { limit: 40 });
  const gapCol = colIndex(groupRows.headers || [], 'Gap');
  const sameCol = colIndex(groupRows.headers || [], 'Gap, same GPA');
  const gapCell = /^[+−-]\d+\.\d(\s*could be chance)?$|^—$/;
  ok(groupRows.rows?.length >= struggle?.n[0] && gapCol >= 0 && sameCol >= 0
     && groupRows.rows.every((r) => gapCell.test(r[gapCol]) && gapCell.test(r[sameCol])),
     `the table behind it gives every group both gaps as signed points (${groupRows.rows?.length} rows: ${groupRows.headers})`);
  ok(/^chance alone, ±$/i.test(groupRows.headers[gapCol + 1] || '') && /^chance alone, ±$/i.test(groupRows.headers[sameCol + 1] || '')
     && groupRows.rows.every((r) => /^\d+\.\d$|^—$/.test(r[gapCol + 1]) && /^\d+\.\d$|^—$/.test(r[sameCol + 1])),
     `each gap has how far chance alone could move it beside it (${groupRows.headers})`);
  const caveat = await page.evaluate(() => [...document.querySelectorAll('.tab-pane.active summary .cedar-info-summary-title')]
    .map((t) => t.textContent.trim()).find((t) => /overlap/i.test(t)) || '');
  ok(/groups overlap/i.test(caveat), `a caveat says the groups overlap (${caveat})`);
  const strugglingBars = await page.evaluate(() => {
    const root = document.getElementById('dfw_rates-struggle_course_plot');
    const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
    return p?.data ? { n: (p.data[0].x || []).length, text: p.data[0].text || [], x: p.data[0].x || [] } : null;
  });
  ok(strugglingBars && strugglingBars.n > 0 && strugglingBars.n <= 15
     && strugglingBars.text.every((t) => /% against .*% · [\d,]+ students$/.test(t))
     && strugglingBars.x.every((v, i, a) => v > 0 && (i === 0 || v <= a[i - 1])),
     `the struggling courses are bars, largest gap first, each with its rates and students (${strugglingBars?.n}: ${strugglingBars?.text?.[0]})`);
  const struggleCourses = await readReactable(page, `${NS}struggle_course_table`, { limit: 15 });
  ok(struggleCourses.rows?.length >= Math.min(15, strugglingBars?.n || 0) && colIndex(struggleCourses.headers || [], 'Same GPA, not in it') >= 0,
     `the table behind them lists every course, beside its same-GPA reference (${struggleCourses.rows?.length}: ${struggleCourses.headers})`);
  const struggleText = await page.evaluate(() => {
    const plot = document.getElementById('dfw_rates-struggle_plot');
    return plot?.closest('.cedar-dashboard-section, section')?.innerText || '';
  });
  ok(struggleText.length > 0 && !/at[- ]risk|deficit|underperform|weak students|bad students/i.test(struggleText),
     'the section says gaps, never a deficit word');

  const methods = await page.evaluate(() => [...document.querySelectorAll('#dfw_rates-method_overall, #dfw_rates-method_courses, #dfw_rates-method_changing, #dfw_rates-method_sections, #dfw_rates-method_groups, #dfw_rates-method_standing, #dfw_rates-method_struggle')]
    .map((m) => m.textContent.trim().length));
  ok(methods.length === 7 && methods.every((n) => n > 80), `every section's method is filled (${methods})`);
  const text = await page.evaluate(() => document.querySelector('.tab-pane.active')?.innerText || '');
  ok(!/instructor:/i.test(text) && !/\binstructor name\b/i.test(text), 'no instructor is named on the page');

  await page.screenshot({ path: '/tmp/cedar-dfw-rates.png', fullPage: true });

  const fallLatest = overall[0]?.headline;
  await setInput(page, `${NS}dr_term_type`, 'spring');
  await waitForIdle(page, { timeout: 60000 });
  const unrun = await cards('overall_finding');
  ok(unrun[0]?.headline === fallLatest, `a term type changed and not run re-reads nothing (${unrun[0]?.headline})`);
  await runAndWait(page, `${NS}dr_button`, { timeout: 300000 });
  await waitBuilt('spring');
  const spring = await cards('overall_finding');
  ok(spring[0]?.headline && spring[0].headline !== fallLatest, `spring re-reads the page (${fallLatest} -> ${spring[0]?.headline})`);

  const springTerms = (await plot('overall_plot'))?.n[0];
  const terms = await page.$eval('#dfw_rates-dr_from_term', (el) => Object.keys(el.selectize?.options || {}));
  const springs = terms.filter((t) => t.endsWith('10')).sort();
  const from = springs[springs.length - 3];
  await setInput(page, `${NS}dr_from_term`, from);
  await runAndWait(page, `${NS}dr_button`, { timeout: 300000 });
  const shorter = await waitFor(page, (n) => {
    const root = document.getElementById('dfw_rates-overall_plot');
    const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
    return p?.data && (p.data[0].x || []).length < n;
  }, { timeout: 300000, args: [springTerms] });
  ok(shorter, `a later From term (${from}) shortens the series from ${springTerms} terms`);

  await connect(page, { tab: 'dfw-rates', search: `tab=dfw-rates&autorun=true&term_type=spring&campus=EA&from_term=${from}`, expect: 'DFW Rates' });
  const restored = await waitFor(page, (f) =>
    document.querySelector('input[name="dfw_rates-dr_term_type"]:checked')?.value === 'spring' &&
    [...(document.getElementById('dfw_rates-dr_campus')?.selectedOptions || [])].map((o) => o.value).join(',') === 'EA' &&
    document.getElementById('dfw_rates-dr_from_term')?.value === f, { timeout: 60000, args: [from] });
  ok(restored, 'a link restores the term type, campus and From term');
  if (restored) {
    await waitBuilt('spring');
    const eaCourses = await readReactable(page, `${NS}course_table`, { limit: 10 });
    ok(eaCourses.rows?.length > 0 && eaCourses.rows.every((r) => r[2] === 'EA'), `the campus scope narrows the course table (${[...new Set(eaCourses.rows?.map((r) => r[2]))]})`);
    const campus = await readReactable(page, `${NS}campus_table`, { limit: 20 });
    ok(campus.rows?.length > 1, `the campus table still sets every campus side by side (${campus.rows?.map((r) => r[0])})`);
  }

  // One college: the largest on the fall page's college table, by its name in the College box.
  await connect(page, { tab: 'dfw-rates', expect: 'DFW Rates' });
  await waitBuilt('fall');
  const unmColleges = await readReactable(page, `${NS}college_table`, { limit: 5 });
  const collegeName = unmColleges.rows?.[0]?.[0] || '';
  const college = await page.$eval('#dfw_rates-dr_college', (el, n) => {
    const opts = Object.values(el.selectize?.options || {});
    return (opts.find((o) => String(o.label).startsWith(`${n} (`)) || {}).value || '';
  }, collegeName);
  ok(college !== '', `the College box offers the college the table lists first (${collegeName}: ${college})`);
  await connect(page, { tab: 'dfw-rates', search: `tab=dfw-rates&autorun=true&term_type=fall&campus=ABQ,EA&college=${college}`,
                        expect: 'DFW Rates' });
  const picked = await waitFor(page, (c) =>
    (document.getElementById('dfw_rates-dr_college')?.selectize?.getValue() || []).join(',') === c, { timeout: 60000, args: [college] });
  ok(picked, `a link restores the college (${college})`);
  await waitBuilt('fall');
  await waitFor(page, (n) => document.getElementById('dfw_rates-overall_title')?.textContent.includes(n),
                { timeout: 120000, args: [collegeName] });
  const title = await page.$eval('#dfw_rates-overall_title', (el) => el.textContent.trim());
  ok(title === `How ${collegeName} Is Doing`, `the first heading names the college (${title})`);
  const collegeCards = await cards('overall_finding');
  ok(collegeCards.map((c) => c.title).join('|') === 'Latest term|Beside UNM|Trend',
     `its cards set its gap from UNM between its rate and its trend (${collegeCards.map((c) => c.title)})`);
  ok(/^[+−-]\d+\.\d$|^—$/.test(collegeCards[1]?.headline || ''), `the gap is signed points (${collegeCards[1]?.headline})`);
  ok(collegeCards[1]?.notes?.some((n) => /^Chance alone: ±\d+\.\d points(, so this gap could be chance)?$/.test(n)),
     `and says how far chance alone could move it (${collegeCards[1]?.notes})`);
  ok(collegeCards[0]?.headline !== fallLatest, `its rate is its own, not UNM's (${collegeCards[0]?.headline} vs ${fallLatest})`);
  const collegeBars = await page.evaluate(() => {
    const root = document.getElementById('dfw_rates-overall_plot');
    const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
    const last = p?.data?.[p.data.length - 1];
    return { names: (p?.data || []).map((t) => t.name), dash: last?.line?.dash };
  });
  ok(collegeBars.names[collegeBars.names.length - 1] === 'UNM, every college' && collegeBars.dash === 'dot',
     `UNM's rate is a dotted line over its bars (${collegeBars.names})`);
  const bar = await page.$eval('#dfw_rates-scope', (el) => el.textContent);
  ok(bar.includes(`offered by ${collegeName}`), `the scope bar says whose courses are read (${bar.slice(0, 120)})`);
  const unitHead = await page.$eval('#dfw_rates-unit_panel', (el) => el.querySelector('h3, h4, h5, .cedar-dashboard-subsection-title')?.textContent.trim() || el.textContent.slice(0, 40));
  ok(/^Department/.test(unitHead), `its departments stand where the colleges were (${unitHead})`);
  const depts = await readReactable(page, `${NS}college_table`, { limit: 30 });
  ok(depts.rows?.length > 0 && /department/i.test(depts.headers?.[0] || ''), `the table lists its departments (${depts.rows?.length}: ${depts.headers?.[0]})`);
  const collegeCourses = await readReactable(page, `${NS}course_table`, { limit: 15 });
  const collegeCol = colIndex(collegeCourses.headers || [], 'College');
  ok(collegeCol >= 0 && collegeCourses.rows?.length > 0 && collegeCourses.rows.every((r) => r[collegeCol] === collegeName),
     `the course table lists the college's courses alone (${[...new Set(collegeCourses.rows?.map((r) => r[collegeCol]))]})`);
  const collegeStruggle = await readReactable(page, `${NS}struggle_course_table`, { limit: 15 });
  const struggleCollegeCol = colIndex(collegeStruggle.headers || [], 'College');
  ok(struggleCollegeCol >= 0 && collegeStruggle.rows?.length > 0 && collegeStruggle.rows.every((r) => r[struggleCollegeCol] === collegeName),
     `the struggling courses are the college's own (${[...new Set(collegeStruggle.rows?.map((r) => r[struggleCollegeCol]))]})`);
  const links = await page.evaluate(() => ({
    college: document.querySelector('#dfw_rates-college_link a')?.getAttribute('href') || '',
    formats: document.querySelector('#dfw_rates-formats_link a')?.getAttribute('href') || '',
  }));
  ok(/tab=college\b/.test(links.college) && links.college.includes(`college=${college}`), `it links to the College page, set to it (${links.college})`);
  ok(/tab=course-formats/.test(links.formats) && /level=lower/.test(links.formats), `and to Course Formats, by part of term and delivery (${links.formats})`);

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
