// Courses > Course Pairs: which courses students fail more often, or less
// often, when they take them in the same term (R/modules/course-pairs.R over
// build_course_pairs() and build_course_pair_detail()).
//
// Asserts the tab opens built, with no click, on every student, fall terms,
// ABQ and EA; a card a side whose count is its list's length, with how many
// stay listed without the students who failed every course and how many go past
// what their other courses predict, and a line to DFW Rates set to the same
// term type and campuses; each list leads with a chart of its first pairs (a
// row a pair, two dots, a tick at the usual and the gap), its full table
// folded under it; each list's gaps run its own way, a pair past its usual is
// past it on its own side, and its grouped columns are tinted; every method
// slot is filled; a picked
// pair is read term by term (two lines, a figure beside them, the table
// folded under), by group of students (the four ways of grouping) and with a
// third course; a control changed alone re-reads nothing and Show Course
// Pairs then re-reads the page and empties the picker; and a copied link
// restores the students, term type and campus, and runs.
//
//   node tests/e2e/course-pairs.test.mjs

import { launch, connect, setInput, waitFor, waitForIdle, requireIds, waitForSelector,
         readReactable, colIndex, runAndWait, readBands, bandsFault, outputsInError, readTakeaways,
         LEGEND_TREND_WORD, TREND_WORDS } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'course_pairs-';

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const plot = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  return { names: p.data.map((t) => t.name), modes: p.data.map((t) => t.mode),
           x: p.data.map((t) => [...(t.x || [])].map(String)), text: p.data.map((t) => [...(t.text || [])].map(String)),
           rows: [...(p.layout?.yaxis?.categoryarray || [])] };
}, `${NS}${id}`);
const scopeText = () => page.$eval(`#${NS}scope`, (el) => el.innerText.replace(/\s+/g, ' ').trim());
const num = (cell) => parseFloat(String(cell).replace(/,/g, '').replace('−', '-'));
// How many rows a table holds, over every page of it.
const rowCount = (id) => page.evaluate((el) => {
  // textContent: the table is in a closed fold, where innerText reads empty.
  const info = document.querySelector(`#${el} .rt-page-info`)?.textContent || '';
  const of = info.match(/of ([\d,]+)/);
  if (of) return parseInt(of[1].replace(/,/g, ''), 10);
  return [...document.querySelectorAll(`#${el} .rt-tbody .rt-tr:not(.rt-tr-pad)`)]
    .filter((tr) => tr.textContent.trim() !== '').length;
}, `${NS}${id}`);
const waitBuilt = async () => {
  await waitForSelector(page, `#${NS}findings .finding-card`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
};
const pairOptions = () => page.evaluate((ns) => {
  const s = document.getElementById(`${ns}cp_pair`)?.selectize;
  return s ? Object.keys(s.options).filter((k) => k !== '') : [];
}, NS);

try {
  await connect(page, { tab: 'course-pairs', expect: 'Course Pairs' });
  await waitBuilt();
  await requireIds(page, [`${NS}cp_students`, `${NS}cp_campus`, `${NS}cp_term_type`, `${NS}cp_button`, `${NS}cp_copy_url`,
                          `${NS}findings`, `${NS}more_chart`, `${NS}less_chart`, `${NS}more_table`, `${NS}less_table`,
                          `${NS}struggle_link`, `${NS}cp_pair`]);
  const campuses = await page.$eval(`#${NS}cp_campus`, (el) => [...el.selectedOptions].map((o) => o.value).sort());
  ok(campuses.join(',') === 'ABQ,EA', `the page opens on ABQ and EA (${campuses})`);
  const students = await page.$eval(`#${NS}cp_students`, (el) => el.value);
  const termType = await page.$eval(`input[name="${NS}cp_term_type"]:checked`, (el) => el.value);
  ok(students === 'all' && termType === 'fall', `it opens on every student, in fall terms (${students}, ${termType})`);
  const opened = await scopeText();
  ok(/Pairs read/i.test(opened) && /Grades through/i.test(opened), `the scope bar says what was read (${opened.slice(0, 110)})`);

  // A card a side; its count is the length of its list.
  const cards = await page.$$eval(`#${NS}findings .finding-card`, (els) => els.map((el) => ({
    title: el.querySelector('.card-eyebrow')?.innerText.trim(),
    headline: el.querySelector('.stat-headline .stat-num')?.innerText.trim() || '',
    text: el.innerText.replace(/\s+/g, ' '),
    steps: [...el.querySelectorAll('.compare-bars .meter-list-figure')].map((f) => f.innerText.trim()) })));
  ok(cards.length === 2 && /more together/i.test(cards[0]?.title) && /less together/i.test(cards[1]?.title),
     `a card a side, failed more first (${cards.map((c) => c.title)})`);
  ok(cards.every((c) => /than their other courses predict/.test(c.text) && /Still listed without students who failed every course/.test(c.text) &&
                        /Chance alone would put about/.test(c.text)),
     'each says how many go past what their other courses predict, how many stay listed without students who failed every course, and what chance would list');
  // Two steps, each a part of the one above: still listed without them, and
  // of those, past what their other courses predict.
  const steps = cards.map((c) => c.steps.map((t) => t.match(/^([\d,]+) of ([\d,]+)$/)).map((m) => m && [num(m[1]), num(m[2])]));
  ok(steps.every((st, i) => st.length === 2 && st.every((m) => m && m[1] === num(cards[i].headline)) && st[1][0] <= st[0][0]),
     `each card's two steps are out of its count and the second is never more than the first (${cards.map((c) => c.steps.join(' > '))})`);
  const link = await page.$eval(`#${NS}struggle_link a`, (a) => ({ href: a.getAttribute('href'), text: a.innerText }));
  ok(/dfw-rates/.test(link.href) && /term_type=fall/.test(link.href) && /ABQ/.test(link.href) && /DFW Rates/.test(link.text),
     `a line leads to DFW Rates, set to the same term type and campuses (${link.href})`);
  const moreRows = await rowCount('more_table');
  const lessRows = await rowCount('less_table');
  ok(num(cards[0]?.headline) === moreRows && num(cards[1]?.headline) === lessRows,
     `each card's count is its list's length (${cards.map((c) => c.headline)} against ${moreRows}, ${lessRows})`);

  // Each list leads with its first pairs drawn: a row a pair, similar students'
  // rate and the rate of those who took both, the gap written beside.
  for (const [side, rows, sign] of [['more', moreRows, /^\+/], ['less', lessRows, /^\u2212/]]) {
    const chart = await plot(`${side}_plot`);
    const drawn = Math.min(rows, 12);
    ok(chart && chart.rows.length === drawn && chart.rows.every((r) => / with /.test(r)),
       `failed ${side} together: the list's first ${drawn} pairs are drawn, a row a pair (${chart?.rows.length})`);
    const marks = chart ? chart.names.slice(2).filter(Boolean) : [];
    ok(chart && /^Similar students/.test(chart.names[1]) && /^Expected from their other courses$/.test(marks[0]) &&
       marks.slice(1).every((n) => /^Took both/.test(n)),
       `its marks are similar students, what their other courses predict and the students who took both (${marks})`);
    const gaps = chart ? chart.text[chart.text.length - 1].map((t) => t.trim()) : [];
    ok(gaps.length === drawn && gaps.every((g) => sign.test(g) && / points$/.test(g)), `each row ends with its gap, signed (${gaps.slice(0, 3)})`);
    const folded = await page.$eval(`#${NS}${side}_table`, (el) => { const d = el.closest('details'); return !!d && !d.open; });
    ok(folded, `and the full list is folded under the chart`);
  }
  const reading = await page.$$eval('.tab-pane.active details.cedar-fold-info summary', (els) => els.map((el) => el.innerText.trim()));
  ok(!reading.some((t) => /How to read the chart/.test(t)), 'no fold under a chart says how to read it: the key is over it');
  // Over each chart, what it may suggest with a link to the guide; over the first, the
  // caveat, open, in one line.
  const keys = await page.evaluate((ns) => ['more', 'less'].map((side) => {
    const chart = document.getElementById(`${ns}${side}_chart`);
    const key = chart?.previousElementSibling;
    return { text: key?.innerText || '', href: key?.querySelector('a')?.getAttribute('href') || '',
             caveat: key?.previousElementSibling?.classList.contains('alert-box--warning')
               ? key.previousElementSibling.innerText : '' };
  }), NS);
  ok(keys.every((k) => /^A (red|green) dot well .* blue tick may suggest/.test(k.text) && /course-pairs#reading-the-chart/.test(k.href)),
     `each chart has what it may suggest over it, linked to the guide (${keys.map((k) => k.text.slice(0, 40))})`);
  ok(/a place to look/.test(keys[0].caveat) && keys[1].caveat === '',
     `the caveat is open over the first list, once (${keys[0].caveat.slice(0, 60)})`);

  const more = await readReactable(page, `${NS}more_table`, { limit: 15 });
  ok(more.rows?.length >= 3 && more.rows.every((r) => r.length === 15), `failed more together lists pairs with fifteen columns (${more.rows?.length} shown)`);
  ok(more.rows?.every((r) => /^\+/.test(r[7]) && num(r[5]) > num(r[6])), 'every gap on it is above similar students\' rate, signed');
  ok(more.rows?.every((r) => /^\d+ of \d+$/.test(r[4])), `terms read as "5 of 6" (${more.rows?.[0]?.[4]})`);
  ok(more.rows?.every((r) => r[14] === 'Yes' || r[14] === 'No'), 'each row says whether it is still listed without them');
  // Each gap has its ± in its own cell, with no column for it; a listed gap is larger than it.
  const pm = (cell) => num(String(cell).split('±')[1]);
  ok(!more.headers?.some((h) => /chance alone/i.test(h)) &&
     more.rows?.every((r) => /^\+\d+\.\d ± \d+\.\d$/.test(r[7]) && pm(r[7]) > 0 && Math.abs(num(r[7])) > pm(r[7])),
     `each gap has its ± in its own cell, and a listed gap is larger than it (${more.rows?.[0]?.[7]})`);
  // Against the other course's students' usual: the rate past it is the rate
  // with it less the usual, and a pair past it beyond chance is above it.
  const usualFault = (rows, above) => (rows || []).filter((r) => r[11] !== '—').find((r) =>
    Math.abs(num(r[5]) - num(r[9]) - num(r[10])) > 0.15 || !['Yes', 'No'].includes(r[11]) ||
    (r[11] === 'Yes' && (above ? num(r[10]) <= 0 : num(r[10]) >= 0)));
  ok(!usualFault(more.rows, true) && more.rows?.some((r) => r[11] !== '—'),
     `each pair's rate past the usual is its rate less the usual, and past it means above (${usualFault(more.rows, true)})`);
  const beyond = (more.rows || []).map((r) => num(r[8]));
  ok(beyond.every((v, i) => i === 0 || v <= beyond[i - 1]), `largest count of DFW grades first (${beyond.slice(0, 4)})`);
  const moreBands = await readBands(page, `${NS}more_table`);
  ok(bandsFault(moreBands) === '', `its grouped columns are tinted (${bandsFault(moreBands)})`);
  ok(moreBands?.groups.some((g) => /DFW rate/.test(g.name)) && moreBands?.groups.some((g) => /other courses/.test(g.name)) &&
     moreBands?.groups.some((g) => /failed every course/.test(g.name)),
     `under the rate, what their other courses predict and the students who failed every course (${moreBands?.groups.map((g) => g.name)})`);
  ok(colIndex(more.headers || [], 'More DFW grades than similar students') === 8, 'it counts the DFW grades more than similar students');

  const less = await readReactable(page, `${NS}less_table`, { limit: 15 });
  ok(less.rows?.length >= 3 && less.rows.every((r) => num(r[7]) < 0 && num(r[5]) < num(r[6])),
     `failed less together lists the pairs that run the other way (${less.rows?.length} shown)`);
  ok(colIndex(less.headers || [], 'Fewer DFW grades than similar students') === 8 && less.rows?.every((r) => num(r[8]) >= 0),
     'and counts the DFW grades fewer than similar students');
  ok(!usualFault(less.rows, false), `on it, past the usual means below (${usualFault(less.rows, false)})`);
  const lessBands = await readBands(page, `${NS}less_table`);
  ok(bandsFault(lessBands) === '', `its grouped columns are tinted too (${bandsFault(lessBands)})`);

  const methods = await page.evaluate((ns) => ['count', 'more', 'less', 'closer']
    .map((m) => document.getElementById(`${ns}method_${m}`)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every section's method is filled (${methods})`);

  // One pair, closer: a prompt until a pair is picked.
  const prompt = await page.$eval(`#${NS}detail`, (el) => el.innerText.trim());
  ok(/Pick a pair/.test(prompt), `before a pair is picked the section shows its prompt (${prompt.slice(0, 50)})`);
  const options = await pairOptions();
  ok(options.length === moreRows + lessRows, `the picker offers every listed pair (${options.length})`);
  await page.evaluate((ns, v) => document.getElementById(`${ns}cp_pair`).selectize.setValue(v), NS, options[0]);
  await waitForSelector(page, `#${NS}group_table .rt-tbody .rt-tr`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  const lines = await plot('term_plot');
  ok(lines && lines.names.length === 2 && /^With /.test(lines.names[0]) && /without/.test(lines.names[1]),
     `term by term: the course with the other, beside similar students without it (${lines?.names})`);
  ok(lines && lines.names.every((n) => !LEGEND_TREND_WORD.test(n)), 'each line named for what it is, with no trend word');
  const figure = await readTakeaways(page, `${NS}term_figure`, `${NS}term_plot`);
  ok(figure.length === 1 && /points/.test(`${figure[0]?.unit} ${figure[0]?.text}`) && !TREND_WORDS.test(figure[0]?.reading || ''),
     `one figure beside the chart: the latest term's gap (${figure[0]?.term}, ${figure[0]?.figure})`);
  const termRows = await readReactable(page, `${NS}term_table`, { limit: 30 });
  ok(termRows.rows?.length >= 3 && /^(Fall|Spring|Summer) \d{4}$/.test(termRows.rows[0][0]),
     `the terms behind the chart are folded under it (${termRows.rows?.length} terms)`);
  const termGap = (termRows.headers || []).findIndex((h) => /^gap, points$/i.test(h));
  ok(termGap > 0 && !termRows.headers.some((h) => /chance alone/i.test(h)) && termRows.rows.some((r) => / ± \d+\.\d$/.test(r[termGap])),
     `each term's gap has its ± in its own cell (${termRows.headers?.join(' | ')}: ${termRows.rows?.[0]?.[termGap]})`);
  ok(/^± \d+\.\d points$/.test(figure[0]?.unit || '') && !figure[0]?.chance,
     `the latest term's gap has its ± after it, and no line under it repeats it (${figure[0]?.figure} ${figure[0]?.unit})`);
  const groups = await readReactable(page, `${NS}group_table`, { limit: 40 });
  const ways = [...new Set((groups.rows || []).map((r) => r[0]))];
  ok(['Pell eligibility', 'First generation', 'Gender', 'Race and ethnicity'].every((w) => ways.includes(w)),
     `by group of students: the four ways of grouping (${ways})`);
  ok(groups.rows?.every((r) => /^fewer than \d+$/.test(r[2]) ? r[3] === '—' : num(r[2]) >= 20),
     'a group with few students who took both shows no rate');
  const thirds = await readReactable(page, `${NS}third_table`, { limit: 15 });
  ok(colIndex(thirds.headers || [], 'Third course') === 0 && thirds.headers.length === 5, `with a third course is a table a third course a row (${thirds.rows?.length} rows)`);

  await page.screenshot({ path: '/tmp/cedar-course-pairs.png', fullPage: true });

  // A control changed alone re-reads nothing; the button reads the new scope.
  await setInput(page, `${NS}cp_students`, 'continuing');
  await waitForIdle(page, { timeout: 60000 });
  ok((await scopeText()) === opened, 'a group of students changed and not run re-reads nothing');
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  const continuing = await waitFor(page, (ns) => /continuing/i.test(document.getElementById(`${ns}scope`)?.innerText || ''),
                                   { timeout: 300000, args: [NS] });
  ok(continuing, 'Show Course Pairs reads continuing students');
  await waitBuilt();
  const emptied = await waitFor(page, (ns) => /Pick a pair/.test(document.getElementById(`${ns}detail`)?.innerText || ''),
                                { timeout: 60000, args: [NS] });
  ok(emptied, 'and the pair picked in the scope before is put away');

  await connect(page, { tab: 'course-pairs', search: 'tab=course-pairs&autorun=true&students=first_term&term_type=spring&campus=ABQ',
                        expect: 'Course Pairs' });
  const restored = await waitFor(page, (ns) =>
    document.getElementById(`${ns}cp_students`)?.value === 'first_term' &&
    document.querySelector(`input[name="${ns}cp_term_type"]:checked`)?.value === 'spring' &&
    [...(document.getElementById(`${ns}cp_campus`)?.selectedOptions || [])].map((o) => o.value).join(',') === 'ABQ',
    { timeout: 60000, args: [NS] });
  ok(restored, 'a link restores the students, term type and campus');
  if (restored) {
    const ran = await waitFor(page, (ns) => {
      const text = document.getElementById(`${ns}scope`)?.innerText || '';
      return /first-term/i.test(text) && /spring/i.test(text);
    }, { timeout: 300000, args: [NS] });
    ok(ran, 'and runs it');
    await waitBuilt();
    // A scope may list no pair on a side: the picker offers what is listed.
    const linked = await pairOptions();
    const listed = (await rowCount('more_table')) + (await rowCount('less_table'));
    ok(linked.length === listed, `and its picker offers that scope's pairs (${linked.length} of ${listed})`);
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
