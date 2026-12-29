// Bird's Eye > Holds: At a Glance, At Registration and Holds and Leaving first
// (R/modules/holds-leaving.R, one build_holds_leaving() payload built ahead at
// start), then Codes and Offices (R/modules/holds.R over
// build_hold_codes_page()).
//
// Asserts the tabs' order and that the page opens on At a Glance: three rows,
// each a topic's latest figures beside its term line (held when registration
// opened, registering late, coming back against students alike), the gap
// leading the two rows that compare, the figures being their lines' last
// points, the switch moving every row's lines on one scale, and the held row
// counting At Registration's students. Then At Registration: the
// bar's facts, each term's groups adding to its students, the term-type
// switch, every term read in one of the two term types; the grades chart and
// Term by Term keeping one scale when their switch moves; each group's return
// counts out of the At Registration counts; every student who could come back
// listed from the highest rate down, the groups adding to the bar's students
// and to those counted separately.
//
// Then Codes and Offices: a bar a term pulled, as many as the bar says, with
// its table in the data fold; the lead sentence and its link to edit the file,
// one table row a code with the codes not decided first, every decided code
// with its source, every row's link to its line of the file (or to the file,
// for a code it lacks), the lead's counts agreeing with the table; By Office,
// here and on neither other tab; and every method slot filled. Last, a
// college (AS where offered): the College box opens on every college, a link
// restores one, the bar names it first and counts fewer students who could
// come back, and At a Glance draws its rows. Reads institutional data: the
// synthetic institution has no holds report.
//
//   node tests/e2e/holds.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, readReactable, colIndex, outputsInError, openSubTab,
         readTakeaways, TREND_WORDS } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'holds-';
const num = (s) => Number(String(s).replace(/[^0-9.]/g, ''));
// The scope bar's facts, keyed as written (textContent: the stylesheet shows
// the keys in capitals).
const readChips = (page) => page.$$eval(`#${NS}scope .scope-chip`, (els) => Object.fromEntries(els.map((el) => [
  el.querySelector('.scope-chip-key')?.textContent.trim(), el.querySelector('.scope-chip-val')?.innerText.trim()])));
// A cell "2,000 · 11.7%" or "1,492 of 2,000 · 74.6%" as its counts; "—" as none.
const countsOf = (cell) => {
  const m = String(cell).match(/^([0-9,]+)(?: of ([0-9,]+))?/);
  return m ? { k: num(m[1]), n: m[2] ? num(m[2]) : null } : null;
};
// A table behind a chart sits in a closed fold, and a closed fold's cells read
// as empty text: open the folds of the tab before reading a table in one.
const openDataFolds = (page) => page.evaluate((prefix) => {
  document.querySelectorAll(`[id^="${prefix}"]`).forEach((el) => {
    const fold = el.closest('details.cedar-fold-data');
    if (fold) fold.open = true;
  });
}, NS);

const GROUPS = ['Stops registering', 'Not decided', 'A step only', 'Does not stop registering', 'No hold'];

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

try {
  // ── At a Glance, the tab the page opens on ──
  const L = `${NS}leaving-`;
  const TOPICS = ['held', 'late', 'back'];
  const glancePlot = (topic) => page.evaluate((id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    if (!p?.data?.length) return null;
    return { lines: p.data.map((t) => ({ name: t.name, x: t.x, y: (t.y || []).map(Number), dash: t.line?.dash })),
             range: JSON.stringify(p._fullLayout?.yaxis?.range) };
  }, `${L}glance_${topic}_plot`);
  // A row's one figure: the card beside its chart, and how tall each stands.
  const glanceCards = (topic) => readTakeaways(page, `${L}glance_${topic}_cards`, `${L}glance_${topic}_plot`);
  const glanceDrawn = (season) => waitFor(page, (prefix, topics, s) => topics.every((t) => {
    const r = document.getElementById(`${prefix}glance_${t}_plot`);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.length > 0 && p.data.every((line) => line.x.every((x) => String(x).startsWith(s)));
  }), { timeout: 120000, args: [L, TOPICS, season] });
  const last = (a) => a[a.length - 1];
  const points = (s) => Number(String(s).replace('\u2212', '-').replace(/[^0-9.+-]/g, ''));

  await connect(page, { tab: 'holds', expect: 'Holds' });
  ok(await glanceDrawn('Fa'), 'At a Glance draws its three rows, on the fall terms');
  await waitForIdle(page);
  const tabs = await page.$$eval(`#${NS}view .nav-link`, (els) => els.map((el) => ({
    label: el.textContent.trim(), active: el.classList.contains('active') })));
  ok(tabs.map((t) => t.label).join(' | ') === 'At a Glance | At Registration | Holds and Leaving | Codes and Offices',
     `the tabs: the figures to watch, the two analyses, then the holds themselves (${tabs.map((t) => t.label).join(' | ')})`);
  ok(tabs[0]?.active, 'the page opens on At a Glance');
  await openDataFolds(page);
  await requireIds(page, [`${L}glance_type`, ...TOPICS.flatMap((t) => [`${L}glance_${t}_cards`, `${L}glance_${t}_plot`,
                          `${L}glance_${t}_table`, `${L}method_glance_${t}`]), `${L}method_glance`]);
  const glanceHeadings = await page.$$eval(`#${NS}view ~ .tab-content > .tab-pane.active .cedar-dashboard-section-title`,
                                           (els) => els.map((el) => el.textContent.trim()));
  ok(glanceHeadings.join(' | ') === 'Held When Registration Opened | Registering Late | Coming Back',
     `a row a topic (${glanceHeadings.join(' | ')})`);
  const glanceBar = await readChips(page);
  ok(!!glanceBar['Could come back'] && !!glanceBar['Terms read'], `the bar gives the students the rows count (${Object.keys(glanceBar)})`);
  const collegeBox = await page.$eval(`#${NS}college`, (el) => ({
    value: el.selectize ? el.selectize.getValue() : [], options: el.selectize ? Object.values(el.selectize.options) : [] }));
  ok(collegeBox.value.length === 0 && collegeBox.options.length > 1 && !glanceBar["Their major's college"],
     `the page opens on every college, the box offering each (${collegeBox.options.length})`);

  const fall = {};
  for (const t of TOPICS) fall[t] = { plot: await glancePlot(t), cards: await glanceCards(t) };
  const named = (line, name) => line.name === name || line.name.startsWith(`${name} \u00b7 `);
  // Held: a line for each of the two groups a hold stands in front of, and one
  // figure, the first line's: a card does not repeat what the chart's hover holds.
  ok(fall.held.plot.lines.length === 2 && named(fall.held.plot.lines[0], 'A hold that stops registering') &&
     named(fall.held.plot.lines[1], 'Only a step everyone takes') && fall.held.plot.lines.every((l) => l.dash === 'solid'),
     `Held When Registration Opened draws the two groups a hold stands in front of (${fall.held.plot.lines.map((l) => l.name)})`);
  const heldCard = fall.held.cards[0];
  ok(fall.held.cards.length === 1 && heldCard.unit === null &&
       Math.abs(parseFloat(heldCard.figure) - last(fall.held.plot.lines[0].y)) <= 0.051,
     `one figure, a hold that stops registering at its latest term (${fall.held.cards.map((c) => c.figure)})`);
  ok(/^Fall \d{4}$/.test(heldCard.term) && heldCard.parts.length === 1 && /cedar-series-1/.test(heldCard.parts[0].key) &&
       /^[0-9,]+$/.test(heldCard.parts[0].value) && /^of [0-9,]+ students$/.test(heldCard.parts[0].label),
     `and under it its count, keyed to its line (${heldCard.term}; ${heldCard.parts.map((x) => `${x.value} ${x.label}`)})`);
  // Registering Late and Coming Back: the gap leads, the line it is set against is dotted.
  for (const [t, lines, against] of [['late', 3, 'No hold'], ['back', 2, 'Students alike with no hold']]) {
    const { plot, cards } = fall[t];
    const ref = last(plot.lines);
    ok(plot.lines.length === lines && ref.dash === 'dot' && named(ref, against) &&
       plot.lines.slice(0, -1).every((l) => l.dash === 'solid'),
       `${t}: the line the others are set against is dotted (${plot.lines.map((l) => `${l.name} ${l.dash}`).join('; ')})`);
    const lead = cards[0];
    const both = plot.lines[0].x.filter((x) => ref.x.includes(x));
    const at = last(both);
    const rates = [plot.lines[0].y[plot.lines[0].x.indexOf(at)], ref.y[ref.x.indexOf(at)]];
    const gap = rates[0] - rates[1];
    ok(lead && /^(± \d+\.\d )?points$/.test(lead.unit || '') && /^[+\u2212]?\d+\.\d$/.test(lead.figure) && Math.abs(points(lead.figure) - gap) <= 0.051,
       `${t}: the row's figure is the gap, the two lines' latest terms apart (${lead?.figure} ${lead?.unit}; ${gap.toFixed(2)})`);
    ok(/ (more often|less often|as often)$/.test(lead.reading) && lead.parts.length === 2 &&
       lead.parts.every((x, i) => Math.abs(parseFloat(x.value) - rates[i]) <= 0.051) &&
       lead.parts[0].label === 'A hold that stops registering' && lead.parts[1].label === against,
       `${t}: under it, the two rates it is the gap between (${lead.reading}; ${lead.parts.map((x) => `${x.value} ${x.label}`).join('; ')})`);
    ok(/cedar-series-1/.test(lead.parts[0].key) && /stat-key--reference/.test(lead.parts[1].key),
       `${t}: each rate is keyed to its line, the dotted one as dotted (${lead.parts.map((x) => x.key).join('; ')})`);
    ok(cards.length === 1, `${t}: the gap is the row's one figure; each line's own are in the chart's hover (${cards.length})`);
    ok(/^± \d+\.\d points$/.test(lead.unit || '') && !lead.chance,
       `${t}: the gap has its ± after it (${lead.figure} ${lead.unit})`);
    const behind = await readReactable(page, `${L}glance_${t}_table`, { limit: 5 });
    const gapAt = behind.headers.findIndex((h) => /^gap, in points$/i.test(h));
    ok(gapAt > 0 && !behind.headers.some((h) => /chance alone/i.test(h)) && behind.rows.some((r) => / ± \d+\.\d$/.test(r[gapAt])),
       `${t}: the table behind the chart gives each gap its ± in its own cell (${behind.headers.join(' | ')}: ${behind.rows[0]?.[gapAt]})`);
  }
  // A figure fills the space beside its chart and words no trend: the chart draws it.
  const figures = TOPICS.flatMap((t) => fall[t].cards);
  ok(figures.every((c) => Math.abs(c.height - c.beside) <= 4),
     `each figure stands as tall as the chart beside it (${figures.map((c) => `${Math.round(c.height)} / ${Math.round(c.beside)}`).join(', ')})`);
  ok(figures.every((c) => !TREND_WORDS.test(c.text)),
     `no figure words a trend (${figures.map((c) => c.text.replace(/\s+/g, ' ')).join(' | ')})`);
  ok(fall.back.plot.lines[1].name === 'Students alike with no hold', 'no trend is named for the students-alike line');

  // The held row counts At Registration's students: read here, checked there.
  const heldTable = {};
  for (const type of ['fall', 'spring']) {
    await page.click(`#${L}glance_type input[value="${type}"]`);
    const season = type === 'fall' ? 'Fa' : 'Sp';
    ok(await glanceDrawn(season), `the ${type} switch redraws every row on its own terms`);
    await waitForIdle(page);
    const t = await readReactable(page, `${L}glance_held_table`, { limit: 100 });
    const at = (h) => colIndex(t.headers, h);
    for (const r of t.rows) heldTable[r[at('Term')]] = countsOf(r[at('A hold that stops registering')]);
    if (type === 'spring') {
      for (const topic of TOPICS) {
        const spring = await glancePlot(topic);
        ok(spring.range === fall[topic].plot.range, `${topic}: the switch moves the lines, never the scale (${spring.range})`);
      }
    }
  }
  await page.click(`#${L}glance_type input[value="fall"]`);
  await glanceDrawn('Fa');
  await waitForIdle(page);
  const glanceMethods = await page.evaluate((ids) => ids.map((id) => document.getElementById(id)?.textContent.trim().length || 0),
                                            [`${L}method_glance`, ...TOPICS.map((t) => `${L}method_glance_${t}`)]);
  ok(glanceMethods.every((n) => n > 80), `At a Glance's methods are filled (${glanceMethods})`);

  // ── At Registration ──
  await openSubTab(page, 'At Registration', { timeout: 120000 });
  await waitFor(page, (id) => !!document.querySelector(`#${id} .rt-tbody .rt-tr`),
                { timeout: 120000, args: [`${L}opening_table`] });
  await waitForIdle(page);
  await openDataFolds(page);
  await requireIds(page, [`${L}opening_type`, `${L}opening_plot`, `${L}opening_table`, `${L}registered_cards`,
                          `${L}registered_table`, `${L}ended_cards`, `${L}followed_table`, `${L}late_gpa`,
                          `${L}late_plot`, `${L}late_table`, `${L}method_registration`,
                          `${L}method_opening`, `${L}method_registered`, `${L}method_ended`, `${L}method_followed`,
                          `${L}method_late`]);
  const headings = await page.$$eval(`#${NS}view ~ .tab-content > .tab-pane.active .cedar-dashboard-section-title`,
                                     (els) => els.map((el) => el.textContent.trim()));
  ok(headings[0] === 'When Registration Opens', `the first section is When Registration Opens (${headings.slice(0, 3)})`);
  ok(!(await page.$(`#${L}office_counts`)) && !(await page.$(`#${L}office_back`)),
     'By Office is on neither analysis tab');
  const bar = await readChips(page);
  ok(['Students', 'Terms read', 'Terms not read', 'Could come back', 'Withdrew from every course', 'Left out', 'Returns through']
       .every((k) => bar[k]), `the bar gives the tabs' scope (${Object.keys(bar)})`);
  const nRead = num((bar['Terms read'] || '').split(',')[0]);

  // One term type's terms; each row's groups add to its students.
  const readTerms = async (id) => {
    const t = await readReactable(page, id, { limit: 100 });
    return { t, at: (h) => colIndex(t.headers, h) };
  };
  const opening = {};
  for (const type of ['fall', 'spring']) {
    const season = type === 'fall' ? 'Fall' : 'Spring';
    await page.click(`#${L}opening_type input[value="${type}"]`);
    // Until the table holds the season's terms: an idle page read straight
    // after the click can still be the other season's table.
    await waitFor(page, (id, s) => {
      const rows = [...document.querySelectorAll(`#${id} .rt-tbody .rt-tr`)];
      return rows.length > 0 && rows.every((r) => r.querySelector('.rt-td')?.textContent.trim().startsWith(s));
    }, { timeout: 60000, args: [`${L}opening_table`, season] });
    await waitForIdle(page);
    const { t, at } = await readTerms(`${L}opening_table`);
    ok(t.rows?.length > 0 && t.rows.every((r) => r[at('Term')].startsWith(season)),
       `the ${season.toLowerCase()} switch shows ${season.toLowerCase()} terms only (${t.rows?.map((r) => r[at('Term')])})`);
    ok(GROUPS.every((g) => at(g) >= 0), `the opening table has a column a group (${t.headers})`);
    const unequal = t.rows.filter((r) => GROUPS.reduce((a, g) => a + (countsOf(r[at(g)])?.k ?? 0), 0) !== num(r[at('Could come back')]));
    ok(unequal.length === 0, `each ${season.toLowerCase()} term's groups add to its students (${unequal.map((r) => r[0])})`);
    for (const r of t.rows) opening[r[at('Term')]] = Object.fromEntries(GROUPS.map((g) => [g, countsOf(r[at(g)])?.k ?? 0]));
  }
  ok(Object.keys(opening).length === nRead, `every term read is in one term type (${Object.keys(opening).length} and ${nRead})`);
  const heldApart = Object.keys(opening).filter((term) => heldTable[term]?.k !== opening[term]['Stops registering']);
  ok(Object.keys(heldTable).length === nRead && heldApart.length === 0,
     `At a Glance's held row counts these students, term by term (${Object.keys(heldTable).length} terms; apart: ${heldApart})`);

  // When They Registered: a card a group, each part's share beside its count
  // (the cards' wholes differ, so the counts alone do not compare), and the
  // figure at its head the last two parts together.
  const readCards = (id) => page.$$eval(`#${id} .finding-card`, (cards) => cards.map((card) => ({
    title: card.querySelector('.card-eyebrow span')?.textContent.trim(),
    headline: card.querySelector('.stat-num')?.textContent.trim(),
    counts: [...card.querySelectorAll('.segment-legend-count')].map((el) => Number(el.textContent.replace(/,/g, ''))),
    shares: [...card.querySelectorAll('.segment-legend-share')].map((el) => el.textContent.trim()),
  })));
  const total = (card) => card.counts.reduce((a, b) => a + b, 0);
  const sharesMatch = (card, parts) => card.counts.length === parts && card.shares.length === parts &&
    card.shares.every((share, i) =>
      (total(card) === 0 ? share === '\u2014' : Math.abs(parseFloat(share) - 100 * card.counts[i] / total(card)) <= 0.051));
  const headIs = (card, k) =>
    (total(card) === 0 ? card.headline === '\u2014' : Math.abs(parseFloat(card.headline) - 100 * k / total(card)) <= 0.051);
  const registered = await readCards(`${L}registered_cards`);
  ok(registered.length === 3 && registered.every((c) => sharesMatch(c, 4)),
     `When They Registered has a card a group, four parts each with its share (${registered.map((c) => c.title).join(' | ')})`);
  ok(registered.every((c) => headIs(c, c.counts[2] + c.counts[3])),
     `each card leads with the share who registered in the last 30 days or after their first class began (${registered.map((c) => c.headline).join(' ')})`);
  const ended = await readCards(`${L}ended_cards`);
  ok(ended.length === 2 && ended.every((c) => sharesMatch(c, 6)),
     `When the Hold Ended has a card for a hold that stops registering and one for a step (${ended.map((c) => c.shares.join(' ')).join(' | ')})`);
  ok(ended.every((c) => headIs(c, c.counts.slice(2).reduce((a, b) => a + b, 0))),
     `each leads with the share whose hold was still on 30 days before their first class (${ended.map((c) => c.headline).join(' ')})`);
  // The same students in both rows of cards: a held group's four parts are
  // its students with a registration date and a first class.
  ok(ended.every((c, i) => total(c) === total(registered[i])),
     `a held group has the same students in both figures (${ended.map(total)} and ${registered.slice(0, 2).map(total)})`);

  // Did They Register When It Ended?: a row for each part of each held
  // group's card, its four counts adding to its students.
  const followed = await readReactable(page, `${L}followed_table`);
  const fAt = (h) => colIndex(followed.headers, h);
  const fCols = ['Within a week of the hold ending', '8 to 30 days after', 'More than 30 days after', 'Before it ended'];
  ok(followed.rows?.length === 8 && fCols.every((h) => fAt(h) >= 0), `the table has a row a part of each held group (${followed.rows?.length})`);
  const fStudents = followed.rows.map((r) => num(r[fAt('Students')]));
  ok(followed.rows.every((r, i) => fCols.reduce((a, h) => a + (countsOf(r[fAt(h)])?.k ?? 0), 0) === fStudents[i]),
     'each row\'s four counts add to its students');
  ok([0, 1].every((g) => registered[g].counts.every((k, i) => k === fStudents[4 * g + i])),
     `its rows are the cards' parts (${fStudents})`);
  const byGroup = await readReactable(page, `${L}registered_table`);
  ok(byGroup.rows?.length === 5 && colIndex(byGroup.headers, 'Median days after the opening') > 0,
     `the fold under the cards has a row a group (${byGroup.rows?.length})`);

  // Registering Late and the Term's Grades: a bar for each group and part
  // with enough students, and the same chart among students of one GPA band.
  const readBars = () => page.$eval(`#${L}late_plot`, (el) => (el.data || []).map((t) => ({ name: t.name, y: [...t.y] })));
  const yRange = (id) => page.$eval(`#${id}`, (el) => {
    const p = el.classList.contains('js-plotly-plot') ? el : el.querySelector('.js-plotly-plot');
    return (p?.layout?.yaxis?.range || []).map((v) => Math.round(v * 100) / 100).join(' to ');
  });
  await waitFor(page, (id) => (document.getElementById(id)?.data || []).length > 0, { timeout: 60000, args: [`${L}late_plot`] });
  const every = await readBars();
  ok(every.length === 3 && every.every((t) => t.y.length > 0 && t.y.every((y) => y >= 0 && y <= 100)),
     `the grades chart draws no hold, a step and a hold that stops registering (${every.map((t) => `${t.name} ${t.y.length}`).join(', ')})`);
  const lateAll = await readReactable(page, `${L}late_table`);
  const lAt = (h) => colIndex(lateAll.headers, h);
  ok(lateAll.rows?.length === 12 && lateAll.rows.every((r) => num(r[lAt('Ended in a D, F or W')]) <= num(r[lAt('Graded courses')])),
     `the fold under it has a row a bar, its D, F and W courses out of its graded courses (${lateAll.rows?.length})`);
  const band = await page.$$eval(`#${L}late_gpa input`, (els) => els.map((el) => el.value));
  ok(band.length === 5 && band[0] === 'all', `the switch offers every student and four GPA bands (${band})`);
  const lateScale = await yRange(`${L}late_plot`);
  const lateBefore = await page.$eval(`#${L}late_table`, (el) => el.innerText);
  await page.click(`#${L}late_gpa input[value="${band[1]}"]`);
  // Until the table has redrawn for the band, not only until the page is idle.
  await waitFor(page, (id, before) => document.getElementById(id)?.innerText !== before,
                { timeout: 60000, args: [`${L}late_table`, lateBefore] });
  await waitForIdle(page);
  const lateBand = await readReactable(page, `${L}late_table`);
  const bandScale = await yRange(`${L}late_plot`);
  ok(lateScale !== '' && bandScale === lateScale, `the grades chart keeps its scale when the switch moves (${lateScale} and ${bandScale})`);
  const students = (t) => t.rows.reduce((a, r) => a + num(r[lAt('Students')]), 0);
  ok(students(lateBand) > 0 && students(lateBand) < students(lateAll),
     `one GPA band reads fewer students than every student (${students(lateBand)} of ${students(lateAll)})`);
  await page.click(`#${L}late_gpa input[value="all"]`);
  await waitForIdle(page);

  // ── Holds and Leaving ──
  await openSubTab(page, 'Holds and Leaving', { timeout: 120000 });
  await requireIds(page, [`${L}alike_cards`, `${L}band_plot`, `${L}band_table`, `${L}method_bands`,
                          `${L}overall_meters`, `${L}return_type`, `${L}return_plot`, `${L}trend_table`,
                          `${L}return_table`, `${L}codes_back`, `${L}withdrew_table`,
                          `${L}method_leaving`, `${L}method_alike`, `${L}method_terms`, `${L}method_codes_back`,
                          `${L}method_withdrew`]);
  await openDataFolds(page);
  // Each card leads with the gap, in points, and draws the two rates it is
  // the difference of: the held students' and the rate expected of them.
  const alike = await page.$$eval(`#${L}alike_cards .finding-card`, (cards) => cards.map((card) => ({
    gap: card.querySelector('.stat-headline .stat-num')?.innerText.trim() || '',
    reading: card.querySelector('.stat-headline .stat-lbl')?.innerText.trim() || '',
    rates: [...card.querySelectorAll('.meter-list-figure strong')].map((s) => parseFloat(s.innerText)),
    chance: card.querySelector('.stat-compare')?.innerText.trim() || '',
  })));
  ok(alike.length === 2 && alike.every((c) => /^[+\u2212][0-9.]+ ± \d+\.\d points$/.test(c.gap)),
     `each card leads with its gap in points, its ± after it (${alike.map((c) => c.gap).join(' | ')})`);
  ok(alike.every((c) => c.rates.length === 2 &&
                        Math.abs(parseFloat(c.gap.replace('\u2212', '-')) - (c.rates[0] - c.rates[1])) < 0.11),
     `the gap is the held students' rate less the rate expected of them (${alike.map((c) => c.rates.join(' and ')).join(' | ')})`);
  ok(alike.every((c) => /^came back (less often than|more often than|as often as) students with no hold alike in GPA and credits$/.test(c.reading)),
     `each gap says what it is a gap in (${alike[0]?.reading})`);
  ok(alike.every((c) => !/chance/i.test(c.chance)), `and no line under it repeats it (${alike.map((c) => c.chance).join(' | ')})`);

  // By GPA and Credits: the cells behind the first card, a row each. Its held
  // students add to the card's (compared and not), each gap is the two rates
  // beside it, and the chart writes one gap for each row that has both.
  const bands = await readReactable(page, `${L}band_table`);
  const bandCols = bands.headers.map((h) => h.toLowerCase());
  const nthCol = (name, k) => bandCols.map((h, i) => (h === name ? i : -1)).filter((i) => i >= 0)[k];
  const [noneN, heldN] = [nthCol('students', 0), nthCol('students', 1)];
  const [noneBack, heldBack] = [nthCol('came back', 0), nthCol('came back', 1)];
  const heldGap = nthCol('gap, points', 0);
  ok(bands.rows?.length > 0 && colIndex(bands.headers, 'GPA entering the term') === 0 && heldGap > 0,
     `By GPA and Credits lists the cells (${bands.rows?.length})`);
  const cardText = await page.$eval(`#${L}alike_cards .finding-card`, (c) => c.innerText);
  const compared = num(cardText.match(/([0-9,]+) students? in [0-9,]+ cells?/)?.[1] ?? 0);
  const notCompared = num(cardText.match(/([0-9,]+) more (?:was|were) in cells/)?.[1] ?? 0);
  const heldTotal = (bands.rows || []).reduce((a, r) => a + num(r[heldN]), 0);
  ok(heldTotal === compared + notCompared,
     `the cells' held students add to the card's (${heldTotal} and ${compared} + ${notCompared})`);
  const gapRows = (bands.rows || []).filter((r) => r[heldGap] !== '\u2014');
  const gapOff = gapRows.filter((r) => Math.abs(parseFloat(r[heldGap]) - (parseFloat(r[heldBack]) - parseFloat(r[noneBack]))) > 0.11);
  ok(gapRows.length > 0 && gapOff.length === 0,
     `each cell's gap is the held students' rate less the rate with no hold (${gapRows.length} cells, ${gapOff.length} off)`);
  ok((bands.rows || []).every((r) => (r[heldGap] !== '\u2014') === (r[heldBack] !== '\u2014' && r[noneBack] !== '\u2014')),
     'a cell shows a gap only where both groups have a rate');
  const drawn = await page.$eval(`#${L}band_plot`, (el) => ({
    names: (el.data || []).map((t) => t.name).filter(Boolean),
    gaps: (el.layout?.annotations || []).map((a) => a.text).filter((t) => /^[+\u2212][0-9.]+$/.test(t)).length,
  }));
  ok(drawn.names.includes('No hold') && drawn.names.includes('Stops registering'),
     `the chart draws a mark a group (${drawn.names.join(', ')})`);
  ok(drawn.gaps === gapRows.length, `the chart writes a gap for each cell that has one (${drawn.gaps} and ${gapRows.length})`);

  // Each group's students add to the bar's; those who withdrew from every
  // course to the bar's count of them.
  const meters = await page.$eval(`#${L}overall_meters`, (el) => el.innerText);
  const backOf = [...meters.matchAll(/([0-9,]+) of ([0-9,]+) came back · ([0-9.]+)%/g)];
  ok(backOf.length === GROUPS.length, `a meter a group (${backOf.length})`);
  const meterRates = backOf.map((m) => parseFloat(m[3]));
  ok(meterRates.every((r, i) => i === 0 || r <= meterRates[i - 1]), `the groups go from the highest rate down (${meterRates})`);
  const meterTotal = backOf.reduce((a, m) => a + num(m[2]), 0);
  ok(meterTotal === num(bar['Could come back']), `the groups add to the bar's students (${meterTotal} and ${bar['Could come back']})`);
  const withdrew = await readReactable(page, `${L}withdrew_table`);
  const wCol = colIndex(withdrew.headers, 'Withdrew from every course');
  const apart = (withdrew.rows || []).reduce((a, r) => a + num(r[wCol]), 0);
  const keptOut = bar['Withdrew from every course'] || '';
  ok(apart === num(keptOut),
     `those who withdrew from every course add to the bar's count of them (${apart} and ${keptOut})`);
  ok(/kept out of every number here but their own section/.test(keptOut), 'the bar says they are kept out of every other number');
  // When the hold began: a row with a hold has its students before, as and
  // after the withdrawal, or with no dated withdrawal; the row with no hold
  // has nothing to set against one.
  const whenCols = ['Before they withdrew', 'As they withdrew', 'After they withdrew'].map((h) => colIndex(withdrew.headers, h));
  const undatedCol = colIndex(withdrew.headers, 'Withdrawal not dated');
  ok(whenCols.every((i) => i >= 0) && undatedCol >= 0, `the table says when the hold began (${withdrew.headers})`);
  const leading = (cell) => (/^[0-9]/.test(cell) ? num(String(cell).split('\u00b7')[0]) : 0);
  const heldRows = (withdrew.rows || []).filter((r) => r[undatedCol] !== '\u2014');
  const notPlaced = heldRows.filter((r) => whenCols.reduce((a, i) => a + leading(r[i]), 0) + num(r[undatedCol]) !== num(r[wCol]));
  ok(heldRows.length === GROUPS.length - 1 && notPlaced.length === 0,
     `each held group's students are placed once by when the hold began (${heldRows.length} rows, ${notPlaced.length} off)`);
  const noHold = (withdrew.rows || []).filter((r) => r[undatedCol] === '\u2014');
  ok(noHold.length === 1 && whenCols.every((i) => noHold[0][i] === '\u2014'), 'the row with no hold has no hold to set against the withdrawal');
  // Every term not read is listed with why, and a box that gives a return
  // rate says what coming back means.
  ok(bar['Terms not read'] === 'none' || /^[A-Z][a-z]+ \d{4}.*\(.+\)$/.test(bar['Terms not read']),
     `the bar gives each term not read with its reason (${bar['Terms not read']})`);
  const boxes = await page.evaluate((ids) => Object.fromEntries(ids.map((id) =>
    [id, document.getElementById(id)?.textContent.replace(/\s+/g, ' ') || ''])),
    ['method_leaving', 'method_alike', 'method_terms', 'method_codes_back', 'method_withdrew'].map((m) => `${L}${m}`));
  const noMeaning = Object.keys(boxes).filter((id) => !/A student came back if they were enrolled in the very next fall or spring/.test(boxes[id]));
  ok(noMeaning.length === 0, `every box that gives a return rate says what coming back means (${noMeaning.join(', ') || 'all five'})`);
  ok(/We keep them out of every number on this page except the last section/.test(boxes[`${L}method_leaving`]) &&
     /A hold that began after a student withdrew cannot be why they withdrew/.test(boxes[`${L}method_withdrew`]) &&
     /Withdrawals have a date for [0-9,]+ of [0-9,]+ students/.test(boxes[`${L}method_withdrew`]),
     'the boxes say what kept out means, what the order of hold and withdrawal can show, and how many withdrawals are dated');

  // Each term's return counts are out of the At Registration counts.
  const returnScales = [];
  for (const type of ['fall', 'spring']) {
    await page.click(`#${L}return_type input[value="${type}"]`);
    await waitForIdle(page);
    const { t, at } = await readTerms(`${L}return_table`);
    returnScales.push(await yRange(`${L}return_plot`));
    const off = [];
    for (const r of t.rows || []) {
      for (const g of GROUPS) {
        const c = countsOf(r[at(g)]);
        if ((c?.n ?? 0) !== (opening[r[at('Term')]]?.[g] ?? -1) || (c && c.k > c.n)) off.push(`${r[at('Term')]} ${g}`);
      }
    }
    ok(t.rows?.length > 0 && off.length === 0, `each ${type} group's return counts are out of its At Registration count (${off.slice(0, 4)})`);
    const trend = await readReactable(page, `${L}trend_table`);
    ok(trend.rows?.length === GROUPS.length && trend.rows.every((r) => r[colIndex(trend.headers, 'Trend')]),
       `a ${type} trend a group (${trend.rows?.length})`);
    // The chart names each line for its group and nothing more: a line's
    // trend is the fold's table, never a word in the legend.
    const legend = await page.$$eval(`#${L}return_plot .legendtext`, (els) => els.map((el) => el.textContent.trim()));
    ok(legend.length === GROUPS.length && legend.every((name, i) => name === GROUPS[i]),
       `each ${type} line's legend name is its group's (${legend.join(' | ')})`);
  }
  ok(returnScales[0] !== '' && returnScales[0] === returnScales[1],
     `Term by Term keeps its scale for both term types (${returnScales.join(' and ')})`);
  // Under the chart only the chart shows: both tables are in its data fold.
  const folded = await page.evaluate((ids) => ids.map((id) => !!document.getElementById(id)?.closest('details.cedar-fold-data')),
                                     [`${L}return_table`, `${L}trend_table`]);
  ok(folded.every(Boolean), `the counts and the fitted trends sit in the data fold under Term by Term (${folded})`);
  const codesBack = await readReactable(page, `${L}codes_back`, { limit: 200 });
  ok(codesBack.rows?.length > 0 && colIndex(codesBack.headers, 'Registered while it was on') >= 0,
     `By Code lists the codes with registered while on (${codesBack.rows?.length})`);

  // ── Codes and Offices ──
  await openSubTab(page, 'Codes and Offices', { timeout: 120000 });
  await waitFor(page, () => !!document.querySelector('#holds-codes_table .rt-tbody .rt-tr'), { timeout: 120000 });
  await waitForIdle(page, { timeout: 120000 });
  await openDataFolds(page);
  await requireIds(page, [`${NS}scope`, `${NS}pulls_plot`, `${NS}pulls_table`, `${NS}method_pulls`, `${NS}codes_lead`,
                          `${NS}codes_to_add`, `${NS}codes_table`, `${NS}method_codes`, `${L}office_table`,
                          `${L}method_office`]);

  // The bar: what the pulls cover, as facts.
  const chips = await readChips(page);
  ok(['Terms pulled', 'Pulled on', 'Holds', 'Students', 'Codes'].every((k) => chips[k]),
     `the bar gives the terms pulled, the day, the holds, the students and the codes (${Object.keys(chips)})`);

  const lead = await page.$eval(`#${NS}codes_lead`, (el) => el.innerText);
  ok(/hold codes in the data/.test(lead), `the lead counts the codes in the data (${lead.slice(0, 90)})`);
  const edit = await page.$eval(`#${NS}codes_lead a`, (el) => el.href);
  ok(/\/edit\/.+\/hold_codes\.csv$/.test(edit), `the lead links to the file in GitHub's editor (${edit})`);

  const table = await readReactable(page, `${NS}codes_table`, { limit: 200 });
  const col = (name) => colIndex(table.headers, name);
  ok(['Code', 'Name', 'Stops registering', 'Kind', 'Students', 'Holds', 'Started', 'Source', 'Note', 'File']
       .every((h) => col(h) >= 0), `the table's columns (${table.headers})`);
  const rows = table.rows || [];
  ok(rows.length > 0 && new Set(rows.map((r) => r[col('Code')])).size === rows.length,
     `one row a code (${rows.length})`);

  const answer = rows.map((r) => r[col('Stops registering')]);
  const open = (a) => a === 'Not decided' || a === 'Not in the file';
  ok(answer.every((a) => open(a) || a === 'Yes' || a === 'No'), `each code is Yes, No, Not decided or Not in the file (${[...new Set(answer)]})`);
  const firstDecided = answer.findIndex((a) => !open(a));
  ok(firstDecided >= 0 && answer.slice(firstDecided).every((a) => !open(a)), 'the codes not decided come first');
  const unsourced = rows.filter((r) => !open(r[col('Stops registering')]) && r[col('Source')] === '—');
  ok(unsourced.length === 0, `every decided code names its source (${unsourced.map((r) => r[col('Code')])})`);

  // Each row links to its line of the file, or to the file for a code it lacks.
  const links = await page.$$eval(`#${NS}codes_table .rt-tbody .rt-tr`, (trs) => trs.map((tr) => {
    const a = [...tr.querySelectorAll('.rt-td')].pop()?.querySelector('a');
    return { text: a?.innerText.trim(), href: a?.href || '' };
  }));
  const badLinks = links.filter((l) => !(/^Line \d+$/.test(l.text) ? /hold_codes\.csv\?plain=1#L\d+$/.test(l.href)
                                                                   : l.text === 'Add a row' && /\/edit\/.+hold_codes\.csv$/.test(l.href)));
  ok(links.length === rows.length && badLinks.length === 0, `every row links to its line or to the file (${badLinks.length} not)`);
  const missing = answer.filter((a) => a === 'Not in the file').length;
  const toAdd = await page.$eval(`#${NS}codes_to_add`, (el) => el.querySelector('pre')?.innerText.trim().split('\n').length || 0);
  ok(toAdd === missing, `a row to paste for each code the file lacks (${toAdd} and ${missing})`);

  // The lead's counts are the table's.
  const inData = rows.filter((r) => num(r[col('Students')]) > 0);
  const m = lead.match(/^([0-9,]+) of the ([0-9,]+) hold codes in the data/) || lead.match(/^All ([0-9,]+) hold codes/);
  const leadCodes = m ? num(m[2] ?? m[1]) : NaN;
  ok(leadCodes === inData.length, `the lead's codes in the data are the table's codes with students (${leadCodes} and ${inData.length})`);
  if (m && m[2]) {
    const openInData = inData.filter((r) => open(r[col('Stops registering')])).length;
    ok(num(m[1]) === openInData, `the lead's codes not decided are the table's (${m[1]} and ${openInData})`);
  }

  // The pulls: a bar a term, at the top, the table in the fold under it.
  const pulls = await readReactable(page, `${NS}pulls_table`, { limit: 200 });
  const nTerms = num((chips['Terms pulled'] || '').split(':')[0]);
  ok(pulls.rows?.length === nTerms && nTerms > 0, `a row a term pulled, as many as the bar says (${pulls.rows?.length} and ${nTerms})`);
  const pullBars = await page.$eval(`#${NS}pulls_plot`, (el) => (el.data || []).map((t) => (t.x || []).length));
  ok(pullBars.length === 1 && pullBars[0] === nTerms, `the chart draws a bar a term pulled (${pullBars})`);
  ok(await page.$eval(`#${NS}pulls_table`, (el) => !!el.closest('details.cedar-fold-data')), 'the pulls table is in the data fold');
  const order = await page.evaluate((ids) => ids.map((id) => document.getElementById(id)?.getBoundingClientRect().top ?? -1),
                                    [`${NS}pulls_plot`, `${NS}codes_table`, `${L}office_table`]);
  ok(order.every((y, i) => y >= 0 && (i === 0 || y > order[i - 1])), `the pulls first, then the codes, then the offices (${order.map(Math.round)})`);

  const method = await page.$eval(`#${NS}method_codes`, (el) => el.textContent.trim());
  ok(method.length > 100 && /We keep a separate list/.test(method), 'the method slot says where the answers come from');
  const pullsMethod = await page.$eval(`#${NS}method_pulls`, (el) => el.textContent.trim());
  ok(/It does not show how many holds were placed that term/.test(pullsMethod), 'the pulls method says a bar is a pull, not a trend');

  const offices = await readReactable(page, `${L}office_table`);
  ok(offices.rows?.length > 0 && colIndex(offices.headers, 'Office') === 0, `By Office lists the offices (${offices.rows?.length})`);
  const officeCells = (offices.rows || []).flatMap((r) => r.slice(2)).filter((c) => c !== '\u2014');
  ok(officeCells.length > 0 && officeCells.every((c) => /^[0-9,]+ of [0-9,]+ · [0-9.]+%$/.test(c)),
     `each office cell gives who came back, of how many (${officeCells.slice(0, 2)})`);
  const officeMethod = await page.$eval(`#${L}method_office`, (el) => el.textContent.replace(/\s+/g, ' '));
  ok(/A student came back if they were enrolled in the very next fall or spring/.test(officeMethod), 'By Office says what coming back means');



  const methods = await page.$$eval(`[id^="${L}method_"]`, (els) => els.map((el) => [el.id, el.textContent.trim().length]));
  const empty = methods.filter(([, len]) => len < 40).map(([id]) => id);
  ok(methods.length >= 10 && empty.length === 0, `every method slot is filled (${empty})`);

  const errored = await outputsInError(page, NS);
  ok(errored.length === 0, `no output shows an error (${errored.join('; ')})`);

  // One college: its students only, named on the bar.
  const pick = collegeBox.options.find((o) => o.value === 'AS') || collegeBox.options[0];
  const pickName = pick.label.replace(/ \([^()]*\)$/, '');
  await connect(page, { tab: 'holds', search: `tab=holds&autorun=true&college=${pick.value}`, expect: 'Holds' });
  const collegePicked = await waitFor(page, (ns, c) =>
    (document.getElementById(`${ns}college`)?.selectize?.getValue() || []).join(',') === c, { timeout: 60000, args: [NS, pick.value] });
  ok(collegePicked, `a link restores the college (${pick.value})`);
  if (collegePicked) {
    await waitFor(page, (ns) => [...document.querySelectorAll(`#${ns}scope .scope-chip-key`)]
      .some((k) => k.textContent.trim() === "Their major's college"), { timeout: 300000, args: [NS] });
    ok(await glanceDrawn('Fa'), 'At a Glance draws its three rows for the college');
    await waitForIdle(page);
    const collegeBar = await readChips(page);
    ok(Object.keys(collegeBar)[0] === "Their major's college" && collegeBar["Their major's college"] === pickName,
       `the bar names the college first (${Object.keys(collegeBar)[0]}: ${collegeBar["Their major's college"]})`);
    ok(num(collegeBar['Could come back']) > 0 && num(collegeBar['Could come back']) < num(glanceBar['Could come back']),
       `fewer students could come back than at every college (${collegeBar['Could come back']} of ${glanceBar['Could come back']})`);
    const collegeErrors = await outputsInError(page, NS);
    ok(collegeErrors.length === 0, `no output shows an error with a college picked (${collegeErrors.join('; ')})`);
  }

  // A link that names a tab opens on it, and so does Home's question.
  const openView = () => page.evaluate((ns) => document.querySelector(`#${ns}view .nav-link.active`)?.getAttribute('data-value') || '', NS);
  await connect(page, { tab: 'home' });
  const toTab = await page.evaluate(() => [...document.querySelectorAll('.cedar-home-questions-list a')]
    .map((a) => a.getAttribute('href')).find((h) => /^\?tab=holds/.test(h)) || '');
  ok(toTab === '?tab=holds&view=registration', `Home's question on registering names its tab (${toTab})`);
  await connect(page, { tab: 'holds', search: toTab, expect: 'Holds' });
  const tabDrawn = await waitFor(page, (id) => {
    const el = document.getElementById(id);
    const plot = el?.querySelector('.js-plotly-plot') || el;
    return plot?.getClientRects().length > 0 && plot.data?.length > 0;
  }, { timeout: 180000, args: [`${L}opening_plot`] });
  ok(tabDrawn && await openView() === 'registration', `that link opens on At Registration (${await openView()})`);
  // Copied from there, a link names the tab. The copy is caught, not read back
  // from the system's clipboard.
  await page.evaluate((ns) => {
    navigator.clipboard.writeText = (text) => { window.__copied = text; return Promise.resolve(); };
    document.getElementById(`${ns}copy_url`).click();
  }, NS);
  await waitFor(page, () => !!window.__copied, { timeout: 15000 });
  const copied = await page.evaluate(() => window.__copied || '');
  ok(/[?&]tab=holds(&|$)/.test(copied) && /[?&]view=registration(&|$)/.test(copied), `a copied link names the open tab (${copied})`);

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
