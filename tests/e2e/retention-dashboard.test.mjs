// Bird's Eye > Retention: are students coming back, and who is not
// (R/modules/retention-dashboard.R over build_retention_dashboard()).
//
// Asserts the tab opens on fall terms and undergraduates, built with no
// click: At a Glance first, its two headline figures each beside its line
// (every student who came back, and of those who did not the share who had
// shown a warning sign); the data scope bar saying who is counted (the level's students
// in the latest term, first-time, transfer and start-not-on-record students
// adding to them, and the levels left out); the return rate a line a semester
// since arrival for first-time students, every student together dotted
// behind, each point its hover's counts and no number on any, a semester whose
// students started in a spring marked, the lead sentence naming the semester
// lowest over the terms (no cards), transfer students on the control, and a
// level with no start on record drawn as one line that says so;
// the warning-sign table (a late withdrawal and a DFW grade, each with and
// without), the college table with a trend line and no word, the course
// table, every method slot filled; a student level changed alone re-reads
// nothing, and Show Retention then re-reads the page (as it does for spring
// terms), the courses-by-GPA section with
// the rest of the page (ISSUES M67); and the home card's link.
//
// The two entering-class sections (R/modules/retention-entering-classes.R, the
// First Year page until 2026-11): a line for each of four semesters with a
// point a class, its lead sentence and its "How this is counted" dialog; the
// summer after the first spring; a re-read when who a class holds changes;
// their place on the page (the classes before the year-by-year pace section,
// each summer section beside the other); and the old ?tab=first-year link
// opening this page, with no First Year page or card left.
//
// A college (AS where offered): the College box opens empty; a link restores
// a college, the scope bar names it, Coming Back draws its students beside
// UNM's dotted line with the gap in points on the card, the fold carries UNM's
// rate and the gap, By College becomes By Department, and a line leads to the
// College page set to it.
//
//   node tests/e2e/retention-dashboard.test.mjs

import { launch, connect, setInput, waitFor, waitForIdle, requireIds, waitForSelector,
         readReactable, outputsInError, runAndWait, readTakeaways, colIndex, TREND_WORDS, LEGEND_TREND_WORD } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'retention_dashboard-';
const CL = `${NS}classes-`;  // the entering-class sections, a module inside the page

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const line = () => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  const ann = (p.layout.annotations || []).map((a) => a.text);
  return { n: (p.data[0].x || []).length, x: p.data[0].x || [], y: p.data[0].y || [], text: p.data[0].text || [],
           trend: p.data.find((d) => d.name === 'Trend') || null, label: ann.join(' | ') };
}, `${NS}overall_plot`);

const waitBuilt = async () => {
  await waitFor(page, () => {
    const r = document.getElementById('retention_dashboard-overall_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!(p && p.data && p.data.length);
  }, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  await waitFor(page, () => !!document.querySelector('#retention_dashboard-courses_table .rt-tbody'), { timeout: 300000 });
};

try {
  await connect(page, { tab: 'retention', expect: 'Retention' });
  await waitBuilt();
  await requireIds(page, [`${NS}term_type`, `${NS}level`, `${NS}campus`, `${NS}college`, `${NS}stage_entry`, `${NS}stage_started`, `${NS}return_plot`, `${NS}return_latest`, `${NS}overall_plot`, `${NS}sign_count_plot`, `${NS}sign_entry`, `${NS}sign_stage`, `${NS}sign_stage_plot`, `${NS}sign_stage_latest`, `${NS}sign_reach_plot`, `${NS}sign_reach_latest`, `${NS}sign_reach_table`, `${NS}sign_plot`, `${NS}sign`, `${NS}signs_table`,
                          `${NS}college_table`, `${NS}courses_table`]);
  const termType = await page.$eval(`input[name="${NS}term_type"]:checked`, (el) => el.value);
  ok(termType === 'fall', `the page opens on fall terms (${termType})`);
  const level = await page.$eval(`#${NS}level`, (el) => el.value);
  ok(level === 'UG', `the page opens on undergraduates (${level})`);
  const campus = await page.$eval(`#${NS}campus`, (el) => (el.selectize ? el.selectize.getValue() : [...el.selectedOptions].map((o) => o.value)));
  ok(JSON.stringify(campus) === '["ABQ"]', `the page opens on the main home campus (${campus})`);
  const collegeBox = await page.$eval(`#${NS}college`, (el) => ({
    value: el.selectize ? el.selectize.getValue() : [], options: el.selectize ? Object.values(el.selectize.options) : [] }));
  ok(collegeBox.value.length === 0 && collegeBox.options.length > 1,
     `the page opens on every college, the box offering each (${collegeBox.options.length})`);

  // Who is counted, as facts under the controls.
  const readScope = () => page.evaluate((ns) => [...document.querySelectorAll(`#${ns}scope .scope-chip`)].map((c) => ({
    key: c.querySelector('.scope-chip-key')?.textContent.trim(), val: c.querySelector('.scope-chip-val')?.textContent.trim() })), NS);
  const num = (text) => parseInt(String(text || '').replace(/,/g, ''), 10);
  await waitForSelector(page, `#${NS}scope .scope-chip`, { timeout: 120000 });
  const scope = await readScope();
  const keys = scope.map((c) => c.key);
  ok(/^Counted, Fall \d{4}$/.test(keys[0] || '') && /^New in Fall \d{4}$/.test(keys[1] || '') &&
     /^Started before Fall \d{4}$/.test(keys[2] || '') && keys[3] === 'Start not on record',
     `the scope bar says who is counted, who is new that term and who started before it (${keys})`);
  const nums = (text) => (String(text || '').match(/\d[\d,]*/g) || []).map(num);
  const [newFirst, newTransfer] = nums(scope[1]?.val);
  const [beforeFirst, beforeTransfer] = nums(scope[2]?.val);
  const started = [newFirst, newTransfer, beforeFirst, beforeTransfer, ...nums(scope[3]?.val)];
  ok(started.length === 5 && started.every((n) => n >= 0) && started.reduce((a, b) => a + b, 0) === num(scope[0]?.val),
     `new, earlier and start-not-on-record students add to those counted (${started} of ${num(scope[0]?.val)})`);
  ok(newFirst > 0 && newTransfer + beforeTransfer > 0,
     `the term has new first-time students, and transfer students are among those counted (${newFirst}; ${newTransfer + beforeTransfer})`);
  const leftOut0 = scope.find((c) => c.key === 'Not counted');
  ok(leftOut0 && /^students at another level: \D+ [\d,]+/.test(leftOut0.val), `the levels left out are named with their counts (${leftOut0?.val.slice(0, 80)})`);

  // The chart is the answer: no sentence or card over it (shiny-modules.md#below-a-chart).
  const overChart = await page.$eval(`#${NS}overall_status`, (el) => el.innerText.trim());
  ok(overChart === '', `no sentence over the chart (${overChart.slice(0, 80)})`);
  const ln = await line();
  // One line a stage, every student together dotted first; each point is its
  // own counts: came back over students read, as the hover states them.
  const stages = await page.evaluate((el) => {
    const r = document.getElementById(el);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return (p?.data || []).map((d) => ({
      name: d.name, dash: d.line?.dash || null, mode: d.mode, n: (d.y || []).filter((v) => v !== null).length,
      total: (d.y || []).length,
      last: (d.y || [])[(d.y || []).length - 1],
      // A term not read between a line's first and last breaks it: no point there.
      gaps: (d.hovertext || []).map((h, i) => {
        if (d.y[i] === null) return 'gap';
        const m = String(h).replace(/,/g, '').match(/([0-9]+) of ([0-9]+) came back/);
        return m ? Math.abs(100 * Number(m[1]) / Number(m[2]) - d.y[i]) : null;
      }) }));
  }, `${NS}overall_plot`);
  ok(/^Every student together/.test(stages[0]?.name || '') && stages[0]?.dash === 'dot',
     `every student together is the dotted line (${stages[0]?.name})`);
  // Each line's legend name is the line's, with no trend word after it.
  ok(stages.every((t) => !LEGEND_TREND_WORD.test(t.name)), `no line's name ends in a trend word (${stages.map((t) => t.name).join(' | ')})`);
  const semesterName = /^\d+(st|nd|rd|th) semester( \(spring start\))?$/;
  ok(stages.length >= 3 && stages.length <= 5 && stages.slice(1).every((t) => semesterName.test(t.name) && t.dash === null),
     `a solid line a semester of the students who started in a fall, four at most (${stages.slice(1).map((t) => t.name).join(' | ')})`);
  // One starting season at a time. In a fall, the odd semesters started in a
  // fall; the even ones started in a spring, say so, and are the other switch.
  ok(stages.slice(1).every((t) => !/spring start/.test(t.name) && parseInt(t.name, 10) % 2 === 1),
     'it opens on the students who started in a fall: the odd semesters, none marked');
  const stageNames = (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return (p?.data || []).map((d) => d.name);
  };
  await setInput(page, `${NS}stage_started`, 'spring');
  await waitFor(page, (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    const names = (p?.data || []).map((d) => d.name);
    return names.length > 1 && names.slice(1).every((n) => /spring start/.test(n));
  }, { timeout: 120000, args: [`${NS}overall_plot`] }).catch(() => null);
  const springStarts = await page.evaluate(stageNames, `${NS}overall_plot`);
  ok(springStarts.length > 1 && /^Every student together/.test(springStarts[0]) &&
     springStarts.slice(1).every((n) => /spring start/.test(n) && parseInt(n, 10) % 2 === 0),
     `the other switch draws the students who started in a spring: the even semesters (${springStarts.join(' | ')})`);
  await setInput(page, `${NS}stage_started`, 'fall');
  await waitFor(page, (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return (p?.data || []).length > 1 && (p.data.slice(1)).every((d) => !/spring start/.test(d.name));
  }, { timeout: 120000, args: [`${NS}overall_plot`] });
  const reading = await page.evaluate((id) => document.getElementById(id).closest('.cedar-dashboard-section')?.innerText || '', `${NS}overall_plot`);
  ok(/not one class followed over time/.test(reading), 'the section says how to read the chart: a line is not one class followed over time');
  ok(stages.every((t) => t.n >= 1 && t.gaps.length === t.total && t.gaps.every((g) => g === 'gap' || (g !== null && g < 0.05))),
     `every point is its hover's counts divided (${stages.map((t) => `${t.n}${t.total > t.n ? ` and ${t.total - t.n} gap` : ''}`).join(', ')} terms)`);
  ok(stages.every((t) => !/text/.test(t.mode)), 'no number on any point');
  const lasts = stages.slice(1).map((t) => t.last);
  ok(Math.max(...lasts) - Math.min(...lasts) > 1,
     `the semesters differ where the overall rate does not show it (${lasts.map((v) => v.toFixed(1)).join(', ')})`);
  const stageMethod = await page.$eval(`#${NS}method_overall`, (el) => el.textContent);
  ok(/whose start here is not in the records/.test(stageMethod) && /past their 8th semester/.test(stageMethod) &&
     /records of new students begin, in (Fall|Spring) \d{4}/.test(stageMethod),
     'the method note counts the students in no line');

  // Transfer students: their own semesters, the dotted line as it was.
  const traces = () => page.evaluate((el) => {
    const r = document.getElementById(el);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return (p?.data || []).map((d) => ({ name: d.name, y: JSON.stringify(d.y) }));
  }, `${NS}overall_plot`);
  const firstLines = await traces();
  const linesNow = (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return JSON.stringify((p?.data || []).map((d) => [d.name, d.y]));
  };
  const firstJson = await page.evaluate(linesNow, `${NS}overall_plot`);
  await setInput(page, `${NS}stage_entry`, 'transfer');
  const transferLines = await waitFor(page, (id, before) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    const now = JSON.stringify((p?.data || []).map((d) => [d.name, d.y]));
    return now !== '[]' && now !== before;
  }, { timeout: 120000, args: [`${NS}overall_plot`, firstJson] });
  await waitForIdle(page, { timeout: 120000 });
  ok(transferLines, 'transfer students get their own lines');
  const tLines = await traces();
  ok(tLines[0]?.name === firstLines[0]?.name && tLines[0]?.y === firstLines[0]?.y && tLines.length >= 5 &&
     JSON.stringify(tLines.slice(1)) !== JSON.stringify(firstLines.slice(1)),
     `transfer students' own semesters, every student together unchanged (${tLines.length - 1} lines)`);
  ok((await outputsInError(page, NS)).length === 0, `no output in error for transfer students (${(await outputsInError(page, NS)).join('; ')})`);
  await setInput(page, `${NS}stage_entry`, 'first_time');
  await waitFor(page, (id, before) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return JSON.stringify((p?.data || []).map((d) => [d.name, d.y])) === before;
  }, { timeout: 120000, args: [`${NS}overall_plot`, firstJson] });
  await waitForIdle(page, { timeout: 120000 });
  ok(JSON.stringify(await traces()) === JSON.stringify(firstLines), 'back on first-time students, the same lines');

  // Who Isn't Coming Back: a line a count of warning signs, the more signs
  // the fewer back, and one figure on a card beside the chart.
  const lineYs = (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.length ? p.data.map((t) => ({ name: t.name, y: t.y })) : null;
  };
  await waitFor(page, lineYs, { timeout: 300000, args: [`${NS}sign_count_plot`] });
  const signLines = await page.evaluate(lineYs, `${NS}sign_count_plot`);
  ok(signLines.map((t) => t.name).join('|') === 'No sign|One sign|Two signs|Three or more',
     `a line for none, one, two and three or more signs (${signLines.map((t) => t.name)})`);
  const lastOf = signLines.map((t) => t.y[t.y.length - 1]);
  ok(lastOf.every((v, i) => i === 0 || v < lastOf[i - 1]), `the more signs, the fewer came back (${lastOf.map((v) => v.toFixed(1))})`);
  // One figure beside the chart: how much less often the students with three
  // or more signs came back than the students with none, and the two rates
  // it is the gap between, each keyed to its line.
  const gapCard = async (cardsId, plotId, lines, of, against, keys) => {
    const cards = await readTakeaways(page, cardsId, plotId);
    const card = cards[0];
    const rates = [lines[of].y, lines[against].y].map((y) => y[y.length - 1]);
    ok(cards.length === 1 && /^(± \d+\.\d )?points$/.test(card.unit || '') && /^[+\u2212]\d/.test(card.figure) &&
       Math.abs(parseFloat(card.figure.replace('\u2212', '-')) - (rates[0] - rates[1])) <= 0.051,
       `${cardsId}: one figure, the gap between two of the lines (${card?.figure} ${card?.unit}; ${rates.map((r) => r.toFixed(1))})`);
    ok(card.reading === 'Came back less often' && card.parts.length === 2 &&
       card.parts.every((x, i) => Math.abs(parseFloat(x.value) - rates[i]) <= 0.051 && new RegExp(`cedar-series-${keys[i]}\\b`).test(x.key)),
       `${cardsId}: under it the two rates, each keyed to its line (${card.reading}; ${card.parts.map((x) => `${x.value} ${x.label}`).join('; ')})`);
    ok(!TREND_WORDS.test(card.text) && Math.abs(card.height - card.beside) <= 4,
       `${cardsId}: it words no trend and fills the space beside the chart (${Math.round(card.height)} / ${Math.round(card.beside)})`);
    return card;
  };
  const countCard = await gapCard(`${NS}sign_count_latest`, `${NS}sign_count_plot`, signLines, 3, 0, [4, 1]);
  ok(countCard.parts.map((x) => x.label).join('|') === 'Three or more|No sign', `three or more signs against none (${countCard.parts.map((x) => x.label)})`);

  // By Semester Here: the same lines for the students in one semester since
  // they arrived. The box offers the semesters the scope reads, the 1st first
  // and chosen; the chart's lines are the chart above's, of fewer students;
  // its figure is the same gap; and transfer students refill the box.
  const semesterBox = () => page.$eval(`#${NS}sign_stage`, (el) => {
    const z = el.selectize;
    const options = z ? Object.values(z.options).sort((a, b) => a.$order - b.$order).map((o) => o.label)
                      : [...el.options].map((o) => o.textContent.trim());
    return { options, value: z ? z.getValue() : el.value };
  });
  const stagePoints = (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.length ? p.data.map((t) => ({ name: t.name, hover: (t.hovertext || [])[t.hovertext.length - 1] || '' })) : null;
  };
  const readOf = (hover) => Number(((hover.match(/: [\d,]+ of ([\d,]+)/) || [])[1] || '').replace(/,/g, ''));
  await waitFor(page, (id) => { const el = document.getElementById(id); return el && (el.selectize ? Object.keys(el.selectize.options).length : el.options.length) > 0; },
                { timeout: 120000, args: [`${NS}sign_stage`] });
  const firstBox = await semesterBox();
  ok(firstBox.options.length >= 2 && firstBox.options[0] === '1st semester' && firstBox.value === '1' &&
     firstBox.options.every((t) => /^\d+(st|nd|rd|th) semester( \(spring start\))?$/.test(t)),
     `the semester box lists the semesters read and opens on the 1st (${firstBox.options.join(', ')}; ${firstBox.value})`);
  await waitFor(page, lineYs, { timeout: 120000, args: [`${NS}sign_stage_plot`] });
  const stageLines = await page.evaluate(lineYs, `${NS}sign_stage_plot`);
  ok(stageLines.map((t) => t.name).join('|') === 'No sign|One sign|Two signs|Three or more',
     `a semester's chart draws the same four lines, named with no trend word (${stageLines.map((t) => t.name)})`);
  const stageHover = await page.evaluate(stagePoints, `${NS}sign_stage_plot`);
  const everyHover = await page.evaluate(stagePoints, `${NS}sign_count_plot`);
  ok(/, first-time students in their 1st semester, /.test(stageHover[0].hover) &&
     readOf(stageHover[0].hover) > 0 && readOf(stageHover[0].hover) < readOf(everyHover[0].hover),
     `its points are the semester's own students, fewer than every student (${readOf(stageHover[0].hover)} of ${readOf(everyHover[0].hover)} with no sign)`);
  await gapCard(`${NS}sign_stage_latest`, `${NS}sign_stage_plot`, stageLines, 3, 0, [4, 1]);
  await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${NS}sign_stage_table`);
  await waitForSelector(page, `#${NS}sign_stage_table .rt-tbody .rt-tr`, { timeout: 60000 });
  const stageTable = await readReactable(page, `${NS}sign_stage_table`, { limit: 4 });
  ok(stageTable.rows?.length === 4 && colIndex(stageTable.headers || [], "Of the semester's students who did not come back") === 6 &&
     stageTable.rows.map((r) => r[1]).join('|') === 'No sign|One sign|Two signs|Three or more',
     `the fold lists the semester's latest term, a row a count (${stageTable.rows?.map((r) => r[1])}; ${stageTable.headers?.[6]})`);
  await setInput(page, `${NS}sign_entry`, 'transfer');
  await waitFor(page, (id) => { const r = document.getElementById(id); const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
                                return /, transfer students in their /.test(p?.data?.[0]?.hovertext?.[0] || ''); },
                { timeout: 120000, args: [`${NS}sign_stage_plot`] });
  const transferBox = await semesterBox();
  const transferStage = await page.evaluate((id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return { lines: p.data.map((t) => t.name), range: p.layout.yaxis.range };
  }, `${NS}sign_stage_plot`);
  ok(transferBox.options.length >= 1 && transferBox.options[0] === '1st semester' && transferBox.value === '1' &&
     transferBox.options.every((t) => /^\d+(st|nd|rd|th) semester( \(spring start\))?$/.test(t)) && transferStage.lines.length === 4,
     `transfer students refill the box and redraw the chart (${transferBox.options.join(', ')}; chosen ${transferBox.value})`);
  ok(transferStage.range[0] === 0 && transferStage.range[1] === 100, `the chart keeps its 0 to 100 scale across the choice (${transferStage.range})`);
  await setInput(page, `${NS}sign_entry`, 'first_time');
  await waitForIdle(page, { timeout: 120000 });

  // After Dropping a Class: in a fall, a second-half class and an
  // intersession class, each two lines (took one, did not) with the gap among
  // students alike on a card; the switch to late withdrawals moves the lines,
  // never the scale.
  const AD = `${NS}after_drops-`;
  const laterHeadings = await page.evaluate((ns) => [1, 2].map((i) => document.getElementById(`${ns}heading_${i}`)?.textContent.trim()), AD);
  ok(laterHeadings.join('|') === 'A Second-Half Class|An Intersession Class', `a fall offers a second-half and an intersession class (${laterHeadings})`);
  await waitFor(page, lineYs, { timeout: 300000, args: [`${AD}plot_1`] });
  const dropScale = (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p ? { names: p.data.map((t) => t.name), y: p.data.map((t) => t.y), range: p.layout.yaxis.range } : null;
  };
  const early = await page.evaluate(dropScale, `${AD}plot_1`);
  ok(early.names.join('|') === 'Took one|Students like them who did not' && early.y.every((y) => y.length >= 3),
     `two lines, took one and students like them who did not, over several falls (${early.names}; ${early.y.map((y) => y.length)})`);
  const dropCards = await readTakeaways(page, `${AD}card_1`, `${AD}plot_1`);
  const dropCard = dropCards[0];
  ok(dropCards.length === 1 && /^(± \d+\.\d )?points$/.test(dropCard.unit || '') && /^Those who took one came back (more|less|as) often (than|as) students like them who did not$/.test(dropCard.reading) &&
     dropCard.parts.length === 2 && /cedar-series-1\b/.test(dropCard.parts[0].key) && /cedar-series-2\b/.test(dropCard.parts[1].key),
     `the card is the gap among students alike, its two rates keyed to the lines (${dropCard?.figure} ${dropCard?.unit}: ${dropCard?.reading})`);
  ok(!TREND_WORDS.test(dropCard.text), 'the card words no trend');
  ok(/^± \d+\.\d points$/.test(dropCard.unit || '') && !dropCard.chance,
     `the gap among students alike has its ± after it (${dropCard.figure} ${dropCard.unit})`);
  // The card's two rates are the lines' latest points: it reads the chart beside it.
  const latest = early.y.map((y) => y.filter((v) => v !== null && v !== undefined).at(-1));
  ok(dropCard.parts.every((x, i) => Math.abs(parseFloat(x.value) - latest[i]) <= 0.051),
     `the card's rates are the lines' latest points (${dropCard.parts.map((x) => x.value)}; ${latest.map((v) => v?.toFixed(1))})`);
  await setInput(page, `${AD}kind`, 'late');
  await waitFor(page, (id, before) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.length === 2 && JSON.stringify(p.data.map((t) => t.y)) !== before;
  }, { timeout: 120000, args: [`${AD}plot_1`, JSON.stringify(early.y)] });
  const late = await page.evaluate(dropScale, `${AD}plot_1`);
  ok(JSON.stringify(late.range) === JSON.stringify(early.range), `late withdrawals redraw the lines on the same scale (${late.range} / ${early.range})`);
  await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${AD}terms_1`);
  await waitForSelector(page, `#${AD}terms_1 .rt-tbody .rt-tr`, { timeout: 60000 });
  const dropTables = await page.evaluate((ids) => ids.map((id) => document.querySelectorAll(`#${id} .rt-tbody .rt-tr`).length),
                                         [`${AD}terms_1`, `${AD}counts_1`, `${AD}steps_1`]);
  ok(dropTables.every((n) => n > 0) && dropTables[2] === 5, `the fold holds the terms, the counts and the five steps (${dropTables})`);
  const dropMethod = await page.$eval(`#${AD}method`, (el) => el.textContent);
  ok(/accelerated online programs/.test(dropMethod) && /more than two full-term classes/.test(dropMethod),
     'its method says who is left out');
  await setInput(page, `${AD}kind`, 'early');
  await waitForIdle(page, { timeout: 120000 });

  // At a Glance: the page's first section holds its two headline figures,
  // each beside its line. Coming Back is every student together: one line on
  // a 0 to 100 scale, the latest term's rate on the card with its counts, and
  // the terms in the fold.
  const glance = await page.evaluate((ns) => {
    const plot = document.getElementById(ns + 'return_plot');
    const section = plot.closest('.cedar-dashboard-section');
    const sections = [...document.querySelectorAll('.tab-pane.active .cedar-dashboard-section')];
    const title = (el) => el?.querySelector('.cedar-dashboard-section-title')?.textContent.trim();
    return { first: title(sections[0]), own: title(section), holdsReach: !!section?.querySelector('#' + ns + 'sign_reach_plot'),
             aboveStages: !!(plot.compareDocumentPosition(document.getElementById(ns + 'overall_plot')) & Node.DOCUMENT_POSITION_FOLLOWING),
             range: (plot.classList.contains('js-plotly-plot') ? plot : plot.querySelector('.js-plotly-plot'))?.layout?.yaxis?.range };
  }, NS);
  ok(glance.first === 'At a Glance' && glance.own === 'At a Glance' && glance.holdsReach && glance.aboveStages,
     `the page opens on At a Glance, holding Coming Back and Warning Signs Among Those Who Left (${glance.first}; ${glance.own})`);
  const backLines = await page.evaluate(lineYs, `${NS}return_plot`);
  ok(backLines.length === 1 && backLines[0].name === 'Every student together' && backLines[0].y.length >= 3 &&
     glance.range[0] === 0 && glance.range[1] === 100,
     `Coming Back is one line, every student together, from 0 to 100% (${backLines.map((t) => `${t.name}: ${t.y.length} terms`)}; ${glance.range})`);
  const backCards = await readTakeaways(page, `${NS}return_latest`, `${NS}return_plot`);
  const backCard = backCards[0];
  const backLast = backLines[0].y[backLines[0].y.length - 1];
  ok(backCards.length === 1 && /%$/.test(backCard.figure) && Math.abs(parseFloat(backCard.figure) - backLast) <= 0.051 &&
     backCard.reading === 'Came back the next term',
     `its one figure is the latest term's rate (${backCard?.figure}, ${backCard?.reading})`);
  const backOf = (backCard.parts[0]?.label.match(/^of ([\d,]+) students$/) || [])[1];
  ok(backCard.parts.length === 1 && backOf && /cedar-series-1\b/.test(backCard.parts[0].key) &&
     Math.abs(100 * Number(backCard.parts[0].value.replace(/,/g, '')) / Number(backOf.replace(/,/g, '')) - parseFloat(backCard.figure)) <= 0.051,
     `with the count behind it, keyed to its line (${backCard.parts.map((x) => `${x.value} ${x.label}`)})`);
  ok(!TREND_WORDS.test(backCard.text) && Math.abs(backCard.height - backCard.beside) <= 4,
     `it words no trend and fills the space beside the chart (${Math.round(backCard.height)} / ${Math.round(backCard.beside)})`);
  await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${NS}return_table`);
  await waitForSelector(page, `#${NS}return_table .rt-tbody .rt-tr`, { timeout: 60000 });
  const backTable = await readReactable(page, `${NS}return_table`, { limit: 12 });
  ok(backTable.rows?.length === backLines[0].y.length && colIndex(backTable.headers || [], 'Did not come back') === 4,
     `the fold lists each term's students, those who came back and those who did not (${backTable.rows?.[0]})`);

  // Warning Signs Among Those Who Left: what a sign is, open under the
  // question; the share with a sign among those who did not come back beside
  // the same share among those who did; the gap on the card; a switch to two
  // or more signs that moves the lines on the same scale.
  const signDefined = await page.evaluate((id) => {
    const sub = document.getElementById(id).closest('.cedar-dashboard-subsection') || document.getElementById(id).parentElement.parentElement;
    return [...sub.querySelectorAll('p.cedar-body')].map((x) => x.textContent).join(' ');
  }, `${NS}sign_reach_plot`);
  ok(/^A warning sign is any one of these five/.test(signDefined.trim()) && /fewer than 12 credits/.test(signDefined) && /GPA under 2\.0/.test(signDefined),
     `what a sign is, with its cutoffs, is on the page (${signDefined.slice(0, 80)}…)`);
  await waitFor(page, lineYs, { timeout: 120000, args: [`${NS}sign_reach_plot`] });
  const reach = await page.evaluate(lineYs, `${NS}sign_reach_plot`);
  ok(reach.map((t) => t.name).join('|') === 'Did not come back|Came back',
     `a line for those who did not come back and one for those who did (${reach.map((t) => t.name)})`);
  const reachCards = await readTakeaways(page, `${NS}sign_reach_latest`, `${NS}sign_reach_plot`);
  const reachCard = reachCards[0];
  const reachLatest = reach.map((t) => t.y.filter((v) => v !== null && v !== undefined).at(-1));
  ok(reachCards.length === 1 && /^(± \d+\.\d )?points$/.test(reachCard.unit || '') && /^Those who left had at least one sign (more|less|as) often (than|as) those who came back$/.test(reachCard.reading) &&
     Math.abs(parseFloat(reachCard.figure) - (reachLatest[0] - reachLatest[1])) <= 0.051,
     `its one figure is the latest gap between the two lines (${reachCard?.figure} ${reachCard?.unit}: ${reachCard?.reading})`);
  ok(reachCard.parts.length === 2 && /cedar-series-1\b/.test(reachCard.parts[0].key) && /cedar-series-2\b/.test(reachCard.parts[1].key) &&
     reachCard.parts.every((x, i) => Math.abs(parseFloat(x.value) - reachLatest[i]) <= 0.051),
     `with both shares under it, keyed to their lines (${reachCard.parts.map((x) => `${x.value} ${x.label}`)})`);
  ok(/^± \d+\.\d points$/.test(reachCard.unit || '') && !reachCard.chance,
     `the gap has its ± after it (${reachCard.figure} ${reachCard.unit})`);
  ok(!TREND_WORDS.test(reachCard.text) && Math.abs(reachCard.height - reachCard.beside) <= 4,
     `it words no trend and fills the space beside the chart (${Math.round(reachCard.height)} / ${Math.round(reachCard.beside)})`);
  // The fold: both sides' students, those with a sign, the shares and the gap.
  await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${NS}sign_reach_table`);
  await waitForSelector(page, `#${NS}sign_reach_table .rt-tbody .rt-tr`, { timeout: 60000 });
  const reachTable = await readReactable(page, `${NS}sign_reach_table`, { limit: 3 });
  ok(reachTable.rows?.length > 0 && reachTable.rows[0].length === 8 && /^[+−-]\d+\.\d ± \d+\.\d$/.test(reachTable.rows[0][7]),
     `the fold lists each term's students on both sides, those with a sign, the shares, and the gap with its ± (${reachTable.rows?.[0]})`);
  const leftOf = Object.fromEntries(backTable.rows.map((r) => [r[0], r[4]]));
  ok(reachTable.rows.every((r) => leftOf[r[0]] === r[1]),
     `the students who left are the ones Coming Back counts as not back, term for term (${reachTable.rows[0][0]}: ${reachTable.rows[0][1]} / ${leftOf[reachTable.rows[0][0]]})`);
  const reachRange = await page.evaluate((id) => {
    const r = document.getElementById(id);
    return (r.classList.contains('js-plotly-plot') ? r : r.querySelector('.js-plotly-plot')).layout.yaxis.range;
  }, `${NS}sign_reach_plot`);
  await setInput(page, `${NS}sign_reach_from`, 'two');
  const reachMoved = await waitFor(page, (id, before) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.length === 2 && JSON.stringify(p.data.map((t) => t.y)) !== before;
  }, { timeout: 60000, args: [`${NS}sign_reach_plot`, JSON.stringify(reach.map((t) => t.y))] });
  const reachTwo = reachMoved ? await page.evaluate((id) => {
    const r = document.getElementById(id);
    const p = r.classList.contains('js-plotly-plot') ? r : r.querySelector('.js-plotly-plot');
    return { y: p.data.map((t) => t.y), range: p.layout.yaxis.range };
  }, `${NS}sign_reach_plot`) : null;
  ok(reachTwo && JSON.stringify(reachTwo.range) === JSON.stringify(reachRange) &&
     reachTwo.y.every((ys, i) => ys.every((v, j) => v === null || v <= reach[i].y[j] + 1e-9)),
     `two or more signs redraws both lines, never above at least one, on the same scale (${reachTwo?.range})`);
  await setInput(page, `${NS}sign_reach_from`, 'one');
  await waitForIdle(page, { timeout: 60000 });

  // Each Sign on Its Own: one chart, three lines, redrawn by the Sign control
  // on one scale.
  await waitFor(page, lineYs, { timeout: 120000, args: [`${NS}sign_plot`] });
  const signAxis = () => {
    const r = document.getElementById('retention_dashboard-sign_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return JSON.stringify(p?._fullLayout?.yaxis?.range);
  };
  const firstSign = await page.evaluate(lineYs, `${NS}sign_plot`);
  ok(firstSign.length === 3 && firstSign[0].y[firstSign[0].y.length - 1] < firstSign[1].y[firstSign[1].y.length - 1],
     `a sign's students come back less often than students without it (${firstSign.map((t) => t.name)})`);
  const axisBefore = await page.evaluate(signAxis);
  const signChoices = await page.$$eval(`input[name="${NS}sign"]`, (els) => els.map((el) => el.value));
  ok(signChoices.join('|') === 'late_withdrawal|dfw|passed_none|light_load|low_gpa', `five signs to choose from (${signChoices})`);
  const firstSignJson = JSON.stringify(firstSign);
  await setInput(page, `${NS}sign`, 'passed_none');
  await waitFor(page, (id, before) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!p?.data?.length && JSON.stringify(p.data.map((t) => ({ name: t.name, y: t.y }))) !== before;
  }, { timeout: 120000, args: [`${NS}sign_plot`, firstSignJson] });
  await waitForIdle(page, { timeout: 120000 });
  ok(await page.evaluate(signAxis) === axisBefore, `the Sign control moves the lines, never the scale (${axisBefore})`);
  const noneLines = await page.evaluate(lineYs, `${NS}sign_plot`);
  const noneCard = await gapCard(`${NS}sign_latest`, `${NS}sign_plot`, noneLines, 0, 1, [1, 2]);
  ok(noneCard.parts.map((x) => x.label).join('|') === 'With the sign|Without it',
     `passing no course: ${noneCard.parts[0].value} came back against ${noneCard.parts[1].value} without it`);
  await setInput(page, `${NS}sign`, 'late_withdrawal');
  await waitForIdle(page, { timeout: 120000 });

  for (const id of ['college_table']) {
    const t = await readReactable(page, `${NS}${id}`, { limit: 5 });
    ok(t.rows?.length > 0 && t.rows.every((r) => r.length === 5), `${id} lists groups with a trend cell (${t.rows?.length})`);
    const words = await page.evaluate((el) => [...document.querySelectorAll(`#${el} .rt-tbody .rt-tr`)]
      .map((r) => r.lastElementChild?.innerText.trim()).filter(Boolean), `${NS}${id}`);
    ok(words.length === 0, `${id}: a trend cell is its line, with no word (${words.slice(0, 3)})`);
  }
  const colleges = await readReactable(page, `${NS}college_table`, { limit: 5 });
  ok(colleges.rows?.every((r) => r[0].length > 3), `colleges are named, not coded (${colleges.rows?.map((r) => r[0]).slice(0, 3)})`);

  const courses = await readReactable(page, `${NS}courses_table`, { limit: 10 });
  ok(courses.rows?.length > 0, `the course table lists courses (${courses.rows?.length})`);
  ok(courses.rows?.every((r) => parseFloat(r[4]) < parseFloat(r[5])), 'each listed course: back less often after a DFW than after passing');
  const gaps = courses.rows?.map((r) => parseFloat(r[6])) || [];
  ok(gaps.length > 0 && gaps.every((v, i) => i === 0 || v <= gaps[i - 1]), `it opens with the widest gap first (${gaps.slice(0, 5)})`);

  // Courses by GPA band: the sentence counts what was read and what chance
  // would list, and each list sets the lowest band beside the other students.
  await waitFor(page, () => !!document.querySelector(`#${NS}bands_harder .rt-tbody`), { timeout: 240000 });
  const bandLead = await page.$eval(`#${NS}bands_finding`, (el) => el.innerText);
  ok(/We checked \d[\d,]* courses? for/.test(bandLead) && /Chance alone would put/.test(bandLead),
     `the by-band sentence counts the courses read and chance (${bandLead.slice(0, 60)})`);
  const harder = await readReactable(page, `${NS}bands_harder`, { limit: 15 });
  ok(harder.rows?.every((r) => r.length === 11 && / ± \d+\.\d$/.test(r[9])),
     `the harder list has its eleven columns, each gap with its ± (${harder.rows?.length} rows: ${harder.rows?.[0]?.[9]})`);
  // The list is sorted by the column it is about, and the heading says so:
  // the gap is each group's "more here" set against the other's.
  const points = (cell) => parseFloat(String(cell).replace('\u2212', '-'));
  const harderGaps = harder.rows.map((r) => points(r[9]));
  ok(harderGaps.length > 0 && harderGaps.every((g, i) => g > 0 && (i === 0 || g <= harderGaps[i - 1])),
     `the harder list opens with the widest gap first (${harderGaps.slice(0, 5)})`);
  ok(harder.rows.every((r) => Math.abs(points(r[5]) - points(r[8]) - points(r[9])) <= 0.11),
     `each gap is the lower-GPA students' "more here" less the other students' (${harder.rows[0].slice(5, 10).join(' | ')})`);
  const gapSorted = await page.$$eval(`#${NS}bands_harder .rt-th[aria-sort]`,
                                      (els) => els.filter((e) => e.getAttribute('aria-sort') !== 'none').map((e) => e.innerText.replace(/\s+/g, ' ').trim().toLowerCase() + ': ' + e.getAttribute('aria-sort')));
  ok(gapSorted.length === 1 && /^gap/.test(gapSorted[0]) && /descending/.test(gapSorted[0]), `the Gap heading shows the sort (${gapSorted})`);
  const easier = await readReactable(page, `${NS}bands_easier`, { limit: 15 });
  const easierGaps = easier.rows.map((r) => points(r[9]));
  ok(easierGaps.every((g, i) => g < 0 && (i === 0 || g >= easierGaps[i - 1])),
     `where they hold their own opens with the widest gap in their favour (${easierGaps.slice(0, 5)})`);
  const guide = await page.$eval(`#${NS}bands_guide`, (el) => [...el.querySelectorAll('li')].map((li) => li.textContent.trim()));
  ok(guide.length === 7 && guide[3].startsWith('Gap: ') && guide[6].includes(harder.rows[0][0]),
     `the guide explains each column and works the first course through (${guide.length} lines; ${guide[6]?.slice(0, 40)})`);

  const methods = await page.evaluate((ns) => ['method_glance', 'method_sign_reach', 'method_overall', 'method_signs', 'method_sign_stage', 'method_sign', 'method_groups', 'method_courses']
    .map((id) => document.getElementById(ns + id)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every section's method is filled (${methods})`);
  const who = await page.$eval(`#${NS}method_overall`, (el) => el.textContent);
  ok(/transfer students are counted/i.test(who) && /another level are not counted/i.test(who),
     'the first method note says transfer students are counted and other levels are not');

  await page.screenshot({ path: '/tmp/cedar-retention.png', fullPage: true });

  const plotX = () => {
    const r = document.getElementById('retention_dashboard-overall_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.[0] ? JSON.stringify([p.data[0].x, p.data[0].y]) : '';
  };
  // Each fall's classes, year by year, and their pace.
  const plotTraces = (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.length ? p.data.map((t) => t.name) : null;
  };
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${NS}pace_plot`] });
  const paceParts = await page.evaluate(plotTraces, `${NS}pace_plot`);
  ok(paceParts?.length === 6 && paceParts[1] === 'Enrolled, on pace for four years', `each class is split into six parts (${paceParts?.length})`);
  ok(await page.evaluate((id) => !document.getElementById(id), `${NS}accumulation_plot`),
     'the middle student\'s credits, term by term, are off the page (a median no one can act on)');
  const paceStep = await page.$eval(`input[name="${NS}pace_step"]:checked`, (el) => el.value);
  ok(paceStep === '4', `the pace chart opens on the third year (${paceStep})`);
  const overPace = await page.$eval(`#${NS}pace_status`, (el) => el.innerText.trim());
  ok(overPace === '', `no sentence over the pace chart (${overPace.slice(0, 60)})`);

  await setInput(page, `${NS}pace_started`, 'transfer:60 or more');
  const transferRead = await waitFor(page, (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return /transfer students who brought 60 or more credits/.test(p?.layout?.xaxis?.title?.text || '');
  }, { timeout: 300000, args: [`${NS}pace_plot`] });
  ok(transferRead, 'transfer students are read as their own classes, by credits brought');
  const transferParts = await page.evaluate(plotTraces, `${NS}pace_plot`);
  ok(/earning 15 or more credits a term here/.test(transferParts?.[1] || ''), `a transfer class is split by credits earned here (${transferParts?.[1]})`);
  await setInput(page, `${NS}pace_started`, 'first_time');
  // Wait for the first-time classes to be back: the check further down reads
  // this chart, changes its year and waits for the next redraw, and on a busy
  // process this redraw is the one it would catch.
  await waitFor(page, (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    const title = p?.layout?.xaxis?.title?.text || '';
    return title !== '' && !/transfer students who brought/.test(title);
  }, { timeout: 300000, args: [`${NS}pace_plot`] });

  const paceMethod = await page.$eval(`#${NS}method_pace`, (el) => el.textContent.trim().length);
  ok(paceMethod > 80, 'the pace section says how it is counted');
  // Students behind on credits each spring, and what the summer did.
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${NS}pace_summer_plot`] });
  const catchUp = await page.evaluate(plotTraces, `${NS}pace_summer_plot`);
  ok(catchUp?.length === 3 && catchUp[2] === 'Summer course, caught up', `the students behind are drawn in three parts (${catchUp})`);
  const overCatchUp = await page.$eval(`#${NS}pace_summer_status`, (el) => el.innerText.trim());
  ok(overCatchUp === '', `no sentence over the summer and pace chart (${overCatchUp.slice(0, 50)})`);
  await waitForSelector(page, `#${NS}pace_summer_courses .rt-tbody`);
  const behindCourses = await readReactable(page, `${NS}pace_summer_courses`, { limit: 5 });
  ok(behindCourses.rows.length > 0 && behindCourses.rows[0].length === 5, `their summer courses are listed with titles (${behindCourses.rows.length})`);
  const catchUpMethod = await page.$eval(`#${NS}method_pace_summer`, (el) => el.textContent.trim().length);
  ok(catchUpMethod > 80, 'the summer and pace section says how it is counted');
  // A bar is one entering class at the spring that ends one year of its time
  // here (I141): under it, the students behind of those read; in the fold, a
  // row a bar whose three parts add up to the students behind.
  const catchUpBars = () => page.evaluate((id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    if (!p?.data?.length || !p.layout?.xaxis?.ticktext) return null;
    const total = p.data[0].y.map((_, i) => p.data.reduce((sum, d) => sum + Number(d.y[i]), 0));
    return { springs: p.data[0].x.map(String), under: p.layout.xaxis.ticktext.map(String), total };
  }, `${NS}pace_summer_plot`);
  const yearChoices = await page.$$eval(`#${NS}pace_summer_year input[type="radio"]`,
                                        (els) => els.map((e) => ({ value: e.value, checked: e.checked })));
  ok(yearChoices.length === 4 && yearChoices[0].checked, `one year here is read at a time, the first as the page opens (${yearChoices.map((c) => c.value)})`);
  const firstYear = await catchUpBars();
  const underOf = (text) => { const m = /<br>([\d,]+) of ([\d,]+) \(([\d.]+)%\)$/.exec(text); return m && m.slice(1, 3).map((v) => Number(v.replace(/,/g, ''))); };
  const firstUnder = firstYear.under.map(underOf);
  ok(firstUnder.every((u, i) => u && u[0] === firstYear.total[i] && u[1] >= u[0]),
     `under each bar: its students behind, of the class's students read (${firstYear.under[0]})`);
  // The table is in a closed fold: its rows are there, and readReactable() opens the fold to read them.
  await waitFor(page, (id) => document.querySelectorAll(`#${id} .rt-tbody .rt-tr`).length > 0,
                { timeout: 60000, args: [`${NS}pace_summer_table`] });
  const catchUpTable = await readReactable(page, `${NS}pace_summer_table`, { limit: 12 });
  ok(catchUpTable.rows.length === firstYear.springs.length && catchUpTable.rows[0][0] === firstYear.springs[0],
     `the table behind the chart has a row a bar (${catchUpTable.rows.length} rows, ${firstYear.springs.length} bars)`);
  const leading = (cell) => Number(String(cell).split(' · ')[0].replace(/,/g, ''));
  ok(catchUpTable.rows.every((r) => leading(r[2]) === leading(r[3]) + leading(r[4]) + leading(r[5])),
     `in every row the three parts add up to the students behind (${catchUpTable.rows[0].slice(2).join(' | ')})`);
  // Set, not clicked: a click scrolls the page to the control, and the checks
  // below click links the fixed bar would then cover.
  await setInput(page, `${NS}pace_summer_year`, '4th year');
  await waitFor(page, (id, was) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!p?.layout?.xaxis?.ticktext && String(p.layout.xaxis.ticktext[0]) !== was;
  }, { timeout: 120000, args: [`${NS}pace_summer_plot`, firstYear.under[0]] });
  const fourthYear = await catchUpBars();
  ok(fourthYear.springs.length < firstYear.springs.length && fourthYear.springs[0] !== firstYear.springs[0],
     `the fourth year's first spring is later than the first year's: a bar is one class (${firstYear.springs[0]} and ${fourthYear.springs[0]})`);
  await setInput(page, `${NS}pace_summer_year`, '1st year');
  await waitFor(page, (id, was) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!p?.layout?.xaxis?.ticktext && String(p.layout.xaxis.ticktext[0]) === was;
  }, { timeout: 120000, args: [`${NS}pace_summer_plot`, firstYear.under[0]] });

  // Each entering class, semester by semester (was the First Year page).
  const classLines = () => page.evaluate((el) => {
    const root = document.getElementById(el);
    const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
    if (!p || !p.data || !p.data.length) return null;
    return { names: p.data.map((d) => d.name), x: p.data[0].x || [], y: JSON.stringify(p.data.map((d) => d.y)) };
  }, `${CL}milestones_plot`);
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${CL}milestones_plot`] });
  await requireIds(page, [`${CL}entry`, `${CL}milestones_plot`, `${CL}summer_plot`, `${CL}summer_courses`]);
  const entry = await page.$eval(`input[name="${CL}entry"]:checked`, (el) => el.value);
  ok(entry === 'first_time', `the entering classes open on first-time students (${entry})`);
  const entryWords = await page.evaluate((cl) => ({
    choices: [...document.querySelectorAll(`input[name="${cl}entry"]`)].map((el) => el.parentElement.textContent.trim()),
    fullTime: document.getElementById(`${cl}full_time`)?.closest('.checkbox')?.textContent.trim(),
    ticked: document.getElementById(`${cl}full_time`)?.checked,
  }), CL);
  ok(entryWords.choices.join('|') === 'New first-time students|New transfer students|Every new student at this level' &&
     entryWords.fullTime === 'Full-time in their first term only' && entryWords.ticked === false,
     `the classes are named in the shared words, full-time a box of its own, not ticked (${entryWords.choices.join('|')}; ${entryWords.fullTime})`);
  const firstClasses = await classLines();
  ok(firstClasses && firstClasses.names.length === 4 && /2nd semester/.test(firstClasses.names[0]),
     `a line for each of four semesters (${firstClasses?.names.join(', ')})`);
  ok(firstClasses?.x.length >= 2 && firstClasses.x.every((x) => /^Fall /.test(x)),
     `a point for each fall entering class (${firstClasses?.x.length})`);
  // Each point is its own counts: still here over the class, as the hover states them.
  const classPoints = await page.evaluate((el) => {
    const r = document.getElementById(el);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return (p?.data || []).flatMap((d) => (d.hovertext || []).map((h, i) => {
      const m = String(h).replace(/,/g, '').match(/: ([0-9]+) of ([0-9]+) \(/);
      return m ? Math.abs(100 * Number(m[1]) / Number(m[2]) - d.y[i]) : null;
    }));
  }, `${CL}milestones_plot`);
  ok(classPoints.length >= 4 && classPoints.every((gap) => gap !== null && gap < 0.05),
     `every class point is its hover's counts divided (${classPoints.length} points)`);
  const overClasses = await page.$eval(`#${CL}milestones_status`, (el) => el.innerText.trim());
  ok(overClasses === '', `no sentence over the entering classes (${overClasses.slice(0, 60)})`);
  // The third semester of a first-time fall class and the start of its second
  // year are one moment, read by one function: the two sections agree on it.
  const thirdYear = await page.evaluate(linesNow, `${NS}pace_plot`);
  await setInput(page, `${NS}pace_step`, '2');
  await waitFor(page, (id, before) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    const now = JSON.stringify((p?.data || []).map((d) => [d.name, d.y]));
    return now !== '[]' && now !== before;
  }, { timeout: 120000, args: [`${NS}pace_plot`, thirdYear] });
  const sameMoment = await page.evaluate((classesId, paceId) => {
    const plot = (id) => { const r = document.getElementById(id); return r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot'); };
    const third = plot(classesId)?.data?.find((d) => /^3rd semester/.test(d.name));
    const bars = plot(paceId)?.data || [];
    if (!third || !bars.length) return null;
    // Still enrolled or with a degree: every part of a bar but the last ("Not enrolled").
    return bars[0].x.map((cls, i) => {
      const here = bars.slice(0, -1).reduce((sum, part) => sum + part.y[i], 0);
      const at = third.x.indexOf(cls);
      return at < 0 ? null : Math.abs(here - third.y[at]);
    }).filter((gap) => gap !== null);
  }, `${CL}milestones_plot`, `${NS}pace_plot`);
  ok(sameMoment && sameMoment.length >= 2 && sameMoment.every((gap) => gap < 0.05),
     `a class's 3rd semester is its second year's bar less those not enrolled (${sameMoment?.length} classes)`);
  await setInput(page, `${NS}pace_step`, '4');
  // How this is counted is a link after the section's sentence that opens a dialog: the idea first, then this view's counts.
  const classMethod = await page.$eval(`#${CL}method_milestones`, (el) => el.textContent.trim().length);
  ok(classMethod > 80, 'the entering-class section says how it is counted');
  const panel = `details.cedar-method-panel:has(#${CL}method_milestones)`;
  const shown = () => page.$eval(panel, (el) => {
    const body = el.querySelector('.panel-body');
    const box = body.getBoundingClientRect();
    return { open: el.open, visible: body.checkVisibility(), fixed: getComputedStyle(body).position === 'fixed',
             centred: Math.abs((box.left + box.right) / 2 - window.innerWidth / 2) < 4,
             idea: el.querySelector('.cedar-method-idea')?.innerText || '', link: el.querySelector('summary').innerText.trim(),
             size: parseFloat(getComputedStyle(body).fontSize) };
  });
  const closed = await shown();
  ok(!closed.open && !closed.visible && closed.link === 'How this is counted', 'how it is counted is a closed link beside the sentence');
  // The 4th year's summer chart above is read when first asked for, behind the
  // page's overlay, which lifts once the page is quiet: a person waits for it
  // before pressing a link, and so does this click.
  await waitForIdle(page, { timeout: 300000 });
  await page.click(`${panel} > summary`);
  const didOpen = await waitFor(page, (sel) => document.querySelector(sel).open, { args: [panel] });
  ok(didOpen, 'a click on the link opens it');
  const opened = await shown();
  ok(opened.visible && opened.fixed && opened.centred && opened.size >= 16, `the link opens a centred dialog in readable type (${opened.size}px)`);
  ok(/follow them as one class/.test(opened.idea), 'the dialog opens on the section\'s idea in plain words');
  await page.keyboard.press('Escape');
  await waitFor(page, (sel) => !document.querySelector(sel).open, { args: [panel] });
  ok(!(await shown()).visible, 'Escape closes it');

  // The summer after the first spring: back in the fall, by taking a summer course or not.
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${CL}summer_plot`] });
  const summerLines = await page.evaluate(plotTraces, `${CL}summer_plot`);
  ok(JSON.stringify(summerLines) === '["Took a summer course","Did not"]', `the first-summer chart has a line for each group (${summerLines})`);
  const overSummer = await page.$eval(`#${CL}summer_status`, (el) => el.innerText.trim());
  ok(overSummer === '', `no sentence over the first-summer chart (${overSummer.slice(0, 50)})`);
  // Its warning is a yellow fold under the chart, the warning its title.
  const summerWarning = await page.evaluate(() => [...document.querySelectorAll('details.cedar-fold-warning > summary')]
    .map((s) => s.innerText.trim()).find((t) => /does not show the course is why/.test(t)) || '');
  ok(summerWarning !== '', `the first-summer warning stays in view, folded (${summerWarning.slice(0, 60)})`);
  await waitForSelector(page, `#${CL}summer_courses .rt-tbody`);
  const summerCourses = await readReactable(page, `${CL}summer_courses`, { limit: 5 });
  ok(summerCourses.rows.length > 0 && summerCourses.rows[0].length === 5, `the first-summer courses are listed with titles (${summerCourses.rows.length})`);
  const summerMethod = await page.$eval(`#${CL}method_summer`, (el) => el.textContent.trim().length);
  ok(summerMethod > 80, 'the first-summer section says how it is counted');

  // Where the sections sit: the classes semester by semester, then year by
  // year; the two summer sections together; every heading once.
  // This page's own pane: another page's open sub-tab is an active pane too.
  const headings = await page.evaluate((id) => [...document.getElementById(id).closest('.tab-pane')
    .querySelectorAll('.cedar-dashboard-section-title')].map((h) => h.innerText.trim()), `${NS}overall_plot`);
  const at = (title) => headings.indexOf(title);
  ok(at('At a Glance') === 0 && at('How Often Students Come Back') === 1 && at('Each Entering Class, Semester by Semester') === 2 &&
     at('By College') === 3 && at("Who Isn't Coming Back") === 4,
     `At a Glance first, then each class followed over time right under the chart that is not one, then the colleges (${headings.join(' | ')})`);
  ok(at('Summer and Staying on Pace') === at('The Summer After the First Spring') + 1, 'the two summer sections sit together');
  ok(at('After Dropping a Class') === at("Who Isn't Coming Back") + 1, 'After Dropping a Class follows the warning signs');
  ok(new Set(headings).size === headings.length && headings.length === 11, `eleven sections, each heading once (${headings.length})`);

  await setInput(page, `${CL}entry`, 'transfer');
  const classesReread = await waitFor(page, (id, before) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!p?.data?.length && JSON.stringify(p.data.map((d) => d.y)) !== before;
  }, { timeout: 300000, args: [`${CL}milestones_plot`, firstClasses?.y] });
  ok(classesReread, 'new transfer students re-read the entering classes');
  await waitForIdle(page, { timeout: 300000 });
  const overallAfter = await line();
  ok(JSON.stringify(overallAfter?.y) === JSON.stringify(ln?.y), 'who a class holds changes the entering classes only: the return line is as it was');
  ok((await outputsInError(page, NS)).length === 0, `no output in error for transfer classes (${(await outputsInError(page, NS)).join('; ')})`);
  await setInput(page, `${CL}entry`, 'first_time');
  await waitForIdle(page, { timeout: 300000 });
  const firstTimeAgain = await classLines();
  await setInput(page, `${CL}full_time`, true);
  const fullTimeRead = await waitFor(page, (id, before) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!p?.data?.length && JSON.stringify(p.data.map((d) => d.y)) !== before;
  }, { timeout: 300000, args: [`${CL}milestones_plot`, firstTimeAgain?.y] });
  await waitForIdle(page, { timeout: 300000 });
  ok(fullTimeRead && (await outputsInError(page, NS)).length === 0,
     'ticking full-time narrows the first-time classes, with no output in error');
  await setInput(page, `${CL}full_time`, false);
  await waitForIdle(page, { timeout: 300000 });
  ok((await outputsInError(page, NS)).length === 0, `no output in error on fall terms (${(await outputsInError(page, NS)).join('; ')})`);
  await setInput(page, `${NS}term_type`, 'spring');
  await runAndWait(page, `${NS}button`, { timeout: 300000 });
  const reread = await waitFor(page, () => {
    const r = document.getElementById('retention_dashboard-overall_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return (p?.data?.[0]?.x || []).every((x) => /Spring/.test(x)) && (p?.data?.[0]?.x || []).length > 0;
  }, { timeout: 300000 });
  ok(reread, 'spring re-reads the page on spring terms');
  await waitBuilt();
  // The entering classes read the page's term type: spring classes now.
  const springClasses = await waitFor(page, (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    const x = p?.data?.[0]?.x || [];
    return x.length > 0 && x.every((cls) => /^Spring /.test(cls));
  }, { timeout: 300000, args: [`${CL}milestones_plot`] });
  ok(springClasses, 'spring re-reads the entering classes as spring classes');

  const leftOut = await page.$eval(`#${NS}method_overall`, (el) => el.textContent);
  ok(/in the summer after it/.test(leftOut), 'the method note counts summer finishers as finished');
  ok((await outputsInError(page, NS)).length === 0, `no output in error on spring terms (${(await outputsInError(page, NS)).join('; ')})`);

  const undergrad = await page.evaluate(plotX);
  // The courses-by-GPA sentence for undergraduates, to set beside the next level's.
  const bandText = () => document.getElementById('retention_dashboard-bands_finding')?.innerText.trim() || '';
  await waitFor(page, bandText, { timeout: 240000 });
  const undergradBands = await page.evaluate(bandText);
  // The second level in student_levels.csv (graduate at UNM). A home campus
  // changes little at the undergraduate level: nearly all are ABQ students.
  const second = await page.$eval(`#${NS}level`, (el) => Object.values(el.selectize?.options || {})
    .sort((a, b) => a.$order - b.$order).map((o) => o.value)[1]);
  await setInput(page, `${NS}level`, second);
  await waitForIdle(page, { timeout: 60000 });
  ok((await page.evaluate(plotX)) === undergrad, `a level changed and not run re-reads nothing (${second})`);
  await runAndWait(page, `${NS}button`, { timeout: 300000 });
  const narrowed = await waitFor(page, (f) => {
    const r = document.getElementById('retention_dashboard-overall_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    const now = p?.data?.[0] ? JSON.stringify([p.data[0].x, p.data[0].y]) : '';
    return now && now !== f;
  }, { timeout: 300000, args: [undergrad] });
  ok(narrowed, `another student level (${second}) re-reads the page`);
  // No student at that level has a start on record: one line, and it says so.
  const oneLine = await waitFor(page, (ns) => /No first-time students at this level have a start on record/
    .test(document.getElementById(`${ns}overall_status`)?.innerText || ''), { timeout: 120000, args: [NS] });
  ok(oneLine, `a level with no start on record is drawn together and says so (${second})`);
  await waitFor(page, (ns, before) => {
    const val = document.querySelector(`#${ns}scope .scope-chip-val`);
    return !!val && val.textContent.trim() !== before;
  }, { timeout: 120000, args: [NS, scope[0]?.val] });
  const [counted] = await readScope();
  ok(/^Counted, Spring \d{4}$/.test(counted?.key || '') && counted.val !== scope[0]?.val,
     `the scope bar re-reads with the level and term type (${counted?.key}: ${counted?.val})`);
  // The section reads the page's students: another level is another reading.
  const bandsReread = await waitFor(page, (before) => {
    const now = document.getElementById('retention_dashboard-bands_finding')?.innerText.trim() || '';
    return !!now && now !== before;
  }, { timeout: 240000, args: [undergradBands] });
  ok(bandsReread, `the courses-by-GPA section re-reads with the student level (was: ${undergradBands.slice(0, 40)})`);

  await connect(page, { tab: 'home' });
  const card = await page.evaluate(() => [...document.querySelectorAll('a[href]')].some((a) => a.getAttribute('href') === '?tab=retention'));
  ok(card, 'the home page links to Retention');
  // First Year is no longer a page: no card, no menu item, and its link opens Retention.
  const gone = await page.evaluate(() => ({
    card: [...document.querySelectorAll('a[href]')].some((a) => a.getAttribute('href') === '?tab=first-year'),
    menu: !!document.querySelector('.navbar [data-value="First Year"]') }));
  ok(!gone.card && !gone.menu, 'no First Year card or menu item');
  await connect(page, { tab: 'first-year', expect: 'Retention' });
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${CL}milestones_plot`] });
  ok(true, 'the old First Year link opens Retention, with the entering classes on it');

  // A link restores the controls, and restoring them is the run.
  await connect(page, { tab: 'retention', search: 'tab=retention&autorun=true&campus=ABQ&level=UG&term_type=spring', expect: 'Retention' });
  const restored = await waitFor(page, (ns) =>
    document.querySelector(`input[name="${ns}term_type"]:checked`)?.value === 'spring' &&
    document.getElementById(`${ns}level`)?.value === 'UG', { timeout: 60000, args: [NS] });
  ok(restored, 'a link restores spring terms');
  if (restored) {
    await waitBuilt();
    const springX = await page.evaluate((id) => {
      const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
      return (p?.data?.[0]?.x || []).map(String);
    }, `${NS}overall_plot`);
    ok(springX.length > 0 && springX.every((x) => /^Spring \d{4}$/.test(x)), `the restored page reads spring terms (${springX.slice(0, 3)})`);
  }

  // One college: its students beside UNM's, its departments where the colleges were.
  const pick = collegeBox.options.find((o) => o.value === 'AS') || collegeBox.options[0];
  // The box offers "Name (CODE)"; the page names the college alone.
  const pickName = pick.label.replace(/ \([^()]*\)$/, '');
  await connect(page, { tab: 'retention', search: `tab=retention&autorun=true&campus=ABQ&college=${pick.value}&level=UG&term_type=fall`,
                        expect: 'Retention' });
  const collegePicked = await waitFor(page, (ns, c) =>
    (document.getElementById(`${ns}college`)?.selectize?.getValue() || []).join(',') === c, { timeout: 60000, args: [NS, pick.value] });
  ok(collegePicked, `a link restores the college (${pick.value})`);
  if (collegePicked) {
    await waitBuilt();
    await waitFor(page, (ns) => document.getElementById(`${ns}groups_title`)?.textContent.trim() === 'By Department',
                  { timeout: 120000, args: [NS] });
    const collegeScope = await readScope();
    ok(collegeScope[0]?.key === "Their major's college" && collegeScope[0]?.val === pickName,
       `the scope bar names the college first (${collegeScope[0]?.key}: ${collegeScope[0]?.val})`);
    const twoLines = await page.evaluate((id) => {
      const r = document.getElementById(id);
      const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
      return (p?.data || []).map((t) => ({ name: t.name, dash: t.line?.dash || 'solid', n: (t.y || []).length }));
    }, `${NS}return_plot`);
    ok(twoLines.length === 2 && twoLines[0].name === pickName && twoLines[1].name === 'UNM, every college' &&
       twoLines[1].dash === 'dot' && twoLines[0].dash !== 'dot',
       `Coming Back draws the college beside UNM's dotted line (${twoLines.map((t) => `${t.name} ${t.dash}`)})`);
    const gapCards = await readTakeaways(page, `${NS}return_latest`, `${NS}return_plot`);
    const gapCard = gapCards[0];
    const partPcts = (gapCard?.parts || []).map((x) => parseFloat(x.value));
    ok(gapCards.length === 1 && /^[+−-]\d+\.\d$|^0\.0$/.test(gapCard.figure || '') && /^(± \d+\.\d )?points$/.test(gapCard.unit || '') && partPcts.length === 2 &&
       Math.abs(Math.abs(partPcts[0] - partPcts[1]) - Math.abs(parseFloat((gapCard.figure || '').replace('−', '-')))) <= 0.11,
       `its card is the gap from UNM in points, the two rates under it (${gapCard?.figure} ${gapCard?.unit}: ${gapCard?.parts?.map((x) => x.value)})`);
    await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${NS}return_table`);
    await waitForSelector(page, `#${NS}return_table .rt-tbody .rt-tr`, { timeout: 60000 });
    const gapTable = await readReactable(page, `${NS}return_table`, { limit: 3 });
    ok(colIndex(gapTable.headers || [], 'UNM, every college') === 5 && colIndex(gapTable.headers || [], 'Gap from UNM, points') === 6,
       `the fold carries UNM's rate and the gap (${gapTable.headers})`);
    const depts = await readReactable(page, `${NS}college_table`, { limit: 40 });
    ok(depts.rows?.length > 1 && depts.rows.every((r) => r[0] && !collegeBox.options.some((o) => o.label.replace(/ \([^()]*\)$/, '') === r[0])),
       `its departments stand where the colleges were (${depts.rows?.length}: ${depts.rows?.slice(0, 3).map((r) => r[0])})`);
    const toCollege = await page.$eval(`#${NS}college_link a`, (a) => a.getAttribute('href')).catch(() => '');
    ok(/tab=college\b/.test(toCollege) && toCollege.includes(`college=${pick.value}`),
       `a line leads to the College page set to it (${toCollege})`);
    ok((await outputsInError(page, NS)).length === 0, `no section is in error with a college picked (${await outputsInError(page, NS)})`);
  }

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
