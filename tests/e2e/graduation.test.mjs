// Bird's Eye > Graduation: of the students who are far along with no degree,
// who finishes and who leaves (R/modules/graduation.R).
//
// The page follows three groups, each student in one of them: close to a
// degree, has the credits, past the aid limit. Asserts it opens on
// undergraduates, the main home campus and every college, built with no
// click: the three groups term by term (a line a group and the students who
// cannot be placed, the three groups' students added together on one card, falls or springs on
// one scale); then the three groups set against each other on what each tab
// finds (R/modules/graduation-glance.R: a card a finding, a bar a group, each
// the tab's own figure); then a tab a group with
// the same sections (R/modules/graduation-group.R): who left term by term, the college, department and major tables, the
// students who reached the credits the group begins at, and the courses their
// program requires, with every method slot filled. A student who left is in
// one tab only, so the three tabs add to the overview. Every tab then has the
// same three sections on the students enrolled in the group this fall
// (R/modules/graduation-group-now.R): where their credits came from (the
// students the overview counts), what they took, for every program and
// narrowed to one, and which programs they are in. The middle tab adds
// the past-120 sections (R/modules/graduation-past.R): its figure, the
// program table with its graduates' credit from elsewhere, what a program's
// graduates furthest past its total took more often (graduation-past-total.R),
// and each spring's graduates by credits. Then the
// summer finishers' tab; a college, run on one tab and read again on another;
// the home card's link; a link that names a tab, opened on it; and a copied link that restores and runs, its overlay
// closing on a scope already built.
//
//   node tests/e2e/graduation.test.mjs

import { launch, connect, setInput, waitFor, waitForIdle, requireIds, readReactable, waitForSelector, outputsInError,
         runAndWait, clickSubTab, colIndex, readBands, bandsFault, readTakeaways, TREND_WORDS } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'graduation-';
const GROUPS = [['close', 'Close to a Degree'], ['credits', 'Has the Credits'], ['limit', 'Past the Aid Limit']];

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const num = (s) => Number(String(s).replace(/[^0-9.]/g, ''));
const plot = (id) => {
  const r = document.getElementById(id);
  return r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
};
// Injected with each page function that reads a chart.
const withPlot = (fn) => new Function('...args', `const plot = ${plot}; return (${fn})(...args);`);
const plotTraces = withPlot((id) => { const p = plot(id); return p?.data?.length ? p.data.map((t) => t.name) : null; });
const bars = (id) => page.evaluate(withPlot((el) => {
  const p = plot(el);
  if (!p || !p.data) return null;
  return { x: p.data[0].x || [], y: (p.data[0].y || []).map(Number), title: p.layout?.yaxis?.title?.text || '',
           hatched: [].concat(p.data[0].marker?.pattern?.shape || []).filter((v) => v === '/').length,
           marks: (p.layout?.annotations || []).filter((a) => a.text === 'Not final').length };
}), id);
const chip = (key) => page.evaluate((ns, k) => [...document.querySelectorAll(`#${ns}scope .scope-chip`)]
  .find((c) => c.querySelector('.scope-chip-key')?.textContent.trim() === k)
  ?.querySelector('.scope-chip-val')?.textContent.trim() || '', NS, key);

// The three groups term by term, then the open tab's own result.
const waitOverview = async () => {
  await waitFor(page, withPlot((id) => plot(id)?.data?.length === 4), { timeout: 300000, args: [`${NS}groups-plot`] });
  await waitForSelector(page, `#${NS}scope .scope-chip`, { timeout: 120000 });
};
const waitTab = async (group) => {
  await waitFor(page, withPlot((id) => !!plot(id)?.data?.length), { timeout: 300000, args: [`${NS}${group}-series_plot`] });
  await waitForIdle(page, { timeout: 300000 });
  await waitFor(page, (id) => !!document.querySelector(`#${id} .rt-tbody`), { timeout: 300000, args: [`${NS}${group}-major_table`] });
};
// The chart's lines (name, terms, counts, hovers, axis) and the one figure beside it.
const overviewLines = () => page.evaluate(withPlot((id) => {
  const p = plot(id);
  return { lines: (p?.data || []).map((t) => ({ name: t.name, x: t.x, y: (t.y || []).map(Number), dash: t.line?.dash,
                                               hover: (t.hovertext || []).map(String) })),
           range: JSON.stringify(p?._fullLayout?.yaxis?.range), title: p?.layout?.yaxis?.title?.text || '' };
}), `${NS}groups-plot`);
const overviewCards = () => readTakeaways(page, `${NS}groups-latest`, `${NS}groups-plot`);
// A card's parts, the three groups' students, as numbers.
const enrolledParts = (card) => (card?.parts || []).map((x) => num(x.value));

try {
  await connect(page, { tab: 'graduation', expect: 'Graduation' });
  await waitOverview();
  await waitTab('close');
  await requireIds(page, [`${NS}level`, `${NS}campus`, `${NS}college`, `${NS}groups-plot`, `${NS}groups-latest`, `${NS}differ-cards`,
                          `${NS}groups-term_type`, `${NS}groups-table`,
                          ...GROUPS.flatMap(([g]) => [`${NS}${g}-series_plot`, `${NS}${g}-college_table`,
                                                      `${NS}${g}-department_table`, `${NS}${g}-major_table`])]);
  const level = await page.$eval(`#${NS}level`, (el) => el.value);
  ok(level === 'UG', `the page opens on undergraduates (${level})`);
  ok(!(await page.$(`#${NS}line`)), 'no credit line to choose: the page reads its three groups');
  const collegeAt = await page.evaluate((ns) => window.Shiny.shinyapp.$inputValues[`${ns}college`] ?? null, NS);
  ok(collegeAt === null || collegeAt.length === 0, `the page opens on every college (${collegeAt})`);
  const tabs = await page.$$eval(`#${NS}view .nav-link`, (els) => els.map((el) => el.textContent.trim()));
  ok(tabs.join() === [...GROUPS.map(([, label]) => label), 'Finishing in the Summer'].join(),
     `a tab a group, in order, then the summer finishers (${tabs})`);

  // The three groups term by term: a line a group, and the students no group can hold.
  const overview = await overviewLines();
  ok(overview.lines.map((l) => l.name).join() === [...GROUPS.map(([, label]) => label), 'Cannot Be Placed'].join(),
     `a line a group, then the students who cannot be placed, none named with a trend (${overview.lines.map((l) => l.name)})`);
  ok(overview.lines.slice(0, 3).every((l) => l.dash === 'solid') && overview.lines[3].dash === 'dot',
     `the students who cannot be placed are the dotted line (${overview.lines.map((l) => l.dash)})`);
  ok(overview.lines.every((l) => l.x.length >= 1 && l.x.every((t) => /^Fa /.test(t))) && overview.title === 'Students enrolled, no degree',
     `it opens on the falls, as counts (${overview.lines[0].x}; ${overview.title})`);
  // One figure beside the chart: the three groups' students in the latest
  // fall, added together, each group its part keyed to its line. The students
  // who cannot be placed are the dotted line and no part of it.
  const cards = await overviewCards();
  const figure = cards[0];
  const enrolled = overview.lines.slice(0, 3).map((l) => l.y[l.y.length - 1]);
  ok(cards.length === 1 && enrolled.every((n) => n > 0) && num(figure?.figure) === enrolled.reduce((a, b) => a + b, 0),
     `one figure beside the chart: the three groups' students added together (${figure?.figure}, ${figure?.reading})`);
  ok(enrolledParts(figure).join() === enrolled.join() && figure.parts.every((x, i) => x.label === GROUPS[i][1] &&
       new RegExp(`cedar-series-${i + 1}\\b`).test(x.key)),
     `each group is a part of it, its line's last point, keyed to its line (${figure?.parts.map((x) => `${x.value} ${x.label}`)})`);
  ok(/^Fall \d{4}$/.test(figure.term) && !TREND_WORDS.test(figure.text),
     `the card names its term and no trend (${figure.text.replace(/\s+/g, ' ')})`);
  ok(Math.abs(figure.height - figure.beside) <= 4,
     `the card fills the space beside the chart (${Math.round(figure.height)} / ${Math.round(figure.beside)})`);
  const who = overview.lines.map((l) => l.hover[l.hover.length - 1].split('<br>').pop());
  ok(/^90 to 119 earned/.test(who[0]) && /^120 earned credits or more and under 160 attempted/.test(who[1]) &&
     /^160 attempted credits or more/.test(who[2]) && /before the class lists/.test(who[3]),
     `a point's hover says who is on its line (${who.map((w) => w.slice(0, 22))})`);
  const inGroups = num(await chip('In one of the three groups'));
  const allLeft = num(await chip('Left without a degree'));
  ok(inGroups > 0 && inGroups < allLeft, `the scope bar counts who left, and how many of them in a group (${inGroups} of ${allLeft})`);
  const scopeKeys = await page.$$eval(`#${NS}scope .scope-chip-key`, (els) => els.map((el) => el.textContent.trim()));
  ok(['Left without a degree', 'Enrolled, credits readable', 'Lines begin', 'Enrollment settled through', 'Degrees through']
       .every((k) => scopeKeys.includes(k)), `the scope bar names who left, who is enrolled and the edges (${scopeKeys})`);

  // Term type redraws the chart for the springs, on the falls' scale.
  await setInput(page, `${NS}groups-term_type`, 'spring');
  const springs = await waitFor(page, withPlot((id) => (plot(id)?.data?.[0]?.x || []).every((t) => /^Sp /.test(t)) &&
                                                        (plot(id)?.data?.length === 4)),
                                { timeout: 60000, args: [`${NS}groups-plot`] });
  await waitForIdle(page, { timeout: 60000 });
  const spring = await overviewLines();
  ok(springs && spring.range === overview.range, `the switch draws the springs and moves the lines, never the scale (${spring.range})`);
  const springCards = await overviewCards();
  ok(springCards.length === 1 && /^Spring \d{4}$/.test(springCards[0].term), `and the card reads the latest spring (${springCards[0]?.term})`);
  await setInput(page, `${NS}groups-term_type`, 'fall');
  await waitFor(page, withPlot((id) => (plot(id)?.data?.[0]?.x || []).every((t) => /^Fa /.test(t))), { timeout: 60000, args: [`${NS}groups-plot`] });
  await waitForIdle(page, { timeout: 60000 });
  const folds = await page.evaluate((ns) => {
    const section = document.getElementById(`${ns}groups-plot`).closest('.cedar-dashboard-section');
    return [...section.querySelectorAll('details.cedar-fold-data, details.cedar-fold-warning')]
      .map((d) => ({ open: d.open, cls: d.className }));
  }, NS);
  ok(folds.length === 2 && folds.every((f) => !f.open) && /cedar-fold-data/.test(folds[0].cls) && /cedar-fold-warning/.test(folds[1].cls),
     `under the chart, its data and its caveat are folded closed (${folds.map((f) => f.cls.replace('cedar-info-panel ', ''))})`);
  const overviewMethods = await page.evaluate((ns) => ['groups-method']
    .map((id) => document.getElementById(ns + id)?.textContent.trim().length || 0), NS);
  ok(overviewMethods.every((n) => n > 80), `the overview's method is filled (${overviewMethods})`);

  // How the Three Groups Differ: above the tabs, a card a finding and a bar a
  // group, each bar its counts divided, the first card's students the ones
  // the chart counts in the latest fall.
  await waitFor(page, (id) => document.querySelectorAll(`#${id} .finding-card`).length === 3,
                { timeout: 300000, args: [`${NS}differ-cards`] });
  const differ = await page.evaluate((ns) => {
    const box = document.getElementById(`${ns}differ-cards`);
    const section = box.closest('.cedar-dashboard-section');
    const after = (id) => !!(document.getElementById(id).compareDocumentPosition(box) & Node.DOCUMENT_POSITION_FOLLOWING);
    return {
      title: section.querySelector('.cedar-dashboard-section-title')?.textContent.trim(),
      placed: after(`${ns}groups-plot`) && !after(`${ns}view`),
      charts: box.querySelectorAll('.js-plotly-plot').length,
      cards: [...box.querySelectorAll('.finding-card')].map((c) => ({
        title: c.querySelector('.card-eyebrow span')?.textContent.trim() || '',
        scope: c.querySelector('.card-eyebrow .card-scope')?.textContent.trim() || '',
        bars: [...c.querySelectorAll('.meter-list dt')].map((dt) => ({
          group: dt.textContent.trim(),
          share: dt.nextElementSibling.querySelector('strong')?.textContent.trim() || '',
          text: dt.nextElementSibling.querySelector('.text-note')?.textContent.trim() || '' })) })) };
  }, NS);
  ok(differ.title === 'How the Three Groups Differ' && differ.placed && differ.charts === 0,
     `under the chart and above the tabs, the three groups are set against each other, with no line drawn (${differ.title})`);
  const [hereAlone, ownDept, yearLater] = differ.cards;
  ok(/credits from here alone/i.test(hereAlone.title) && /own major's department/i.test(ownDept.title) && /a year later/i.test(yearLater.title) &&
     differ.cards.every((c) => /(Fall|Spring) \d{4}$/.test(c.scope)),
     `a card a finding, each naming the fall it reads (${differ.cards.map((c) => `${c.title}: ${c.scope}`).join(' | ')})`);
  ok(differ.cards.every((c) => c.bars.map((b) => b.group).join('|') === GROUPS.map((g) => g[1]).join('|')),
     `each card has a bar a group, in the page's order (${hereAlone.bars.map((b) => b.group)})`);
  const divided = (b) => { const m = b.text.match(/^([\d,]+) of ([\d,]+) /); return m ? 100 * num(m[1]) / num(m[2]) : NaN; };
  ok(differ.cards.every((c) => c.bars.every((b) => Math.abs(divided(b) - parseFloat(b.share)) <= 0.051)),
     `every bar is its counts divided (${differ.cards.map((c) => c.bars.map((b) => b.share).join(' ')).join(' | ')})`);
  const differStudents = hereAlone.bars.map((b) => num((b.text.match(/ of ([\d,]+) students/) || [])[1]));
  ok(differStudents.every((n, i) => n === enrolled[i]) && hereAlone.bars.every((b) => /brought \d+ credits on average$/.test(b.text)),
     `the first card's students are the chart's in the latest fall, with the credit each group brought (${differStudents} / ${enrolled})`);
  ok(yearLater.bars.every((b) => /[\d.]+% had a degree$/.test(b.text)), `a year later says how many had a degree (${yearLater.bars[0].text})`);
  const differMethod = await page.$eval(`#${NS}differ-method`, (el) => el.textContent.trim().length);
  ok(differMethod > 80, `its method is filled (${differMethod})`);
  const differAlone = hereAlone.bars.map((b) => num((b.text.match(/^([\d,]+) of /) || [])[1]));

  // Each group's tab: the same sections, on that group's students.
  const leftByTab = [];
  for (const [i, [group, label]] of GROUPS.entries()) {
    const G = `${NS}${group}-`;
    if (i > 0) await clickSubTab(page, label);
    await waitTab(group);
    const overTab = await page.$eval(`#${G}status`, (el) => el.innerText.trim());
    ok(overTab === '', `${label}: no sentence over the tab (${overTab.slice(0, 60)})`);

    const series = await bars(`${G}series_plot`);
    ok(series && series.x.length >= 2 && series.title === 'Left in this group', `${label}: a bar for each last term (${series?.x.length}; ${series?.title})`);
    ok(series?.hatched === series?.marks && series.hatched < series.x.length,
       `${label}: the last terms still open to a return are hatched and marked not final (${series?.hatched} of ${series?.x.length})`);
    const leftHere = (series?.y || []).reduce((a, b) => a + b, 0);
    leftByTab.push(leftHere);
    ok(leftHere > 0, `${label}: the term-by-term bars count the students who left in this group (${leftHere})`);

    const colleges = await readReactable(page, `${G}college_table`, { limit: 5 });
    ok(colleges.rows?.length > 0 && colleges.rows.every((r) => r[0].length > 3), `${label}: colleges are named, not coded (${colleges.rows?.map((r) => r[0]).slice(0, 3)})`);
    // The columns under "Of those who left" are tinted from the heading to
    // the rows, and the columns outside it are not: the page's own script
    // does it for every table with a group heading.
    const collegeBands = await readBands(page, `${G}college_table`);
    const collegeFault = bandsFault(collegeBands);
    ok(collegeFault === '' && collegeBands.groups.length === 1 && collegeBands.groups[0].name === 'Of those who left' &&
       collegeBands.columns.some((c) => c.group < 0),
       `${label}: the columns under "Of those who left" are tinted, the others plain (${collegeFault || collegeBands.groups[0].tint})`);
    const departments = await readReactable(page, `${G}department_table`, { limit: 15 });
    ok(departments.rows?.length > 1 && colIndex(departments.headers, 'Department') === 0 &&
       departments.rows.every((r) => r[0].length > 3 && r[0] !== r[0].toUpperCase()),
       `${label}: departments are named, not coded (${departments.rows?.map((r) => r[0]).slice(0, 3)})`);
    const majors = await readReactable(page, `${G}major_table`, { limit: 15 });
    ok(majors.rows?.length > 0 && colIndex(majors.headers, 'Code') === 1, `${label}: the major table lists majors with their codes (${majors.rows?.length})`);
    for (const [what, t] of [['college', colleges], ['department', departments], ['major', majors]]) {
      const at = (h) => colIndex(t.headers, h);
      // A tab's students are all on one side of 160 attempted credits, so the
      // column is the GPA alone: past the limit, "no longer met a standard"
      // would be every student.
      const lowGpa = (t.rows || []).map((r) => r[at('GPA under 2.0')] || '');
      ok(at('No longer met a standard') < 0 && lowGpa.every((c) => /^[\d,]+ · [\d.]+%$/.test(c)) &&
         lowGpa.some((c) => !/ 100\.0%$/.test(c)),
         `${label}: each count of the ${what}'s leavers under a 2.0 GPA has its share beside it (${lowGpa.slice(0, 2)})`);
      if (group === 'limit') {
        // No attempted total is held for a student who finished: the group
        // past the limit is counted, largest first, and not set against them.
        const counts = (t.rows || []).map((r) => num(r[at('Left')]));
        ok(at('Finished with a degree') < 0 && at('Share who left') < 0 && at('120 earned credits or more') > 0,
           `${label}: the ${what} table sets no one against the students who finished (${t.headers})`);
        ok(counts.every((v, k) => k === 0 || v <= counts[k - 1]) || /^All other/.test(t.rows[t.rows.length - 1][0]) ||
           what === 'college', `${label}: the ${what} table opens with the most students first`);
        continue;
      }
      // A count of who left lists the largest programs. Each is set against
      // its students who stopped holding a degree: the share who left of the
      // two, widest first.
      const shares = (t.rows || []).map((r) => ({ left: num(r[at('Left')]), finished: num(r[at('Finished with a degree')]),
                                                   share: r[at('Share who left')] }));
      const off = shares.filter((x) => x.share !== '—' &&
        Math.abs(parseFloat(x.share) - 100 * x.left / (x.left + x.finished)) > 0.051);
      ok(at('Finished with a degree') > 0 && shares.some((x) => x.share !== '—') && off.length === 0,
         `${label}: each ${what}'s share who left is its leavers of leavers and finishers (${shares.slice(0, 3).map((x) => x.share)})`);
      const shown = shares.map((x) => (x.share === '—' ? null : parseFloat(x.share)));
      const firstNone = shown.indexOf(null);
      ok(shown.filter((v) => v !== null).every((v, k, a) => k === 0 || v <= a[k - 1]) &&
         (firstNone === -1 || shown.slice(firstNone).every((v) => v === null)),
         `${label}: the ${what} table opens with the largest share who left first, a group with no share last`);
      // Everyone in the group is on one side of 120 earned: no column for it.
      ok(at('120 earned credits or more') < 0, `${label}: the ${what} table has no column for 120 earned credits`);
    }

    await waitFor(page, plotTraces, { timeout: 300000, args: [`${G}crossing_outcomes_plot`] });
    const crossingParts = await page.evaluate(plotTraces, `${G}crossing_parts_plot`);
    ok(group === 'limit'
         ? crossingParts?.length === 3 && crossingParts[2] === 'Attempted here, not completed'
         : crossingParts?.join() === 'Brought from elsewhere,Completed here',
       `${label}: the credits on reaching the line it begins at are drawn in ${group === 'limit' ? 'three' : 'two'} parts (${crossingParts})`);
    const crossingNext = await page.evaluate(plotTraces, `${G}crossing_outcomes_plot`);
    ok(crossingNext?.[0] === 'Awarded a degree' && crossingNext.length === 3, `${label}: what happened next has three outcomes (${crossingNext?.length})`);

    // Each program's required courses are read for a department, on Dept
    // Trends > Graduation (reports-smoke.test.mjs), not on a group's tab.
    ok(!(await page.$(`#${G}required-plot, #${G}required_plot, #${G}plan`)),
       `${label}: the group's tab has no per-plan section`);

    const methods = await page.evaluate((g) => ['method', 'method_series', 'method_groups', 'method_crossing']
      .map((id) => document.getElementById(g + id)?.textContent.trim().length || 0), G);
    ok(methods.every((n) => n > 80), `${label}: every section's method is filled (${methods})`);
    const inError = await outputsInError(page, G);
    ok(inError.length === 0, `${label}: no output in error (${inError.join('; ')})`);
    await page.screenshot({ path: `/tmp/cedar-graduation-${group}.png`, fullPage: true });

    // The same three sections on this fall's students in the group
    // (graduation-group-now.R): where their credits came from, what they
    // took, and which programs they are in.
    const W = `${NS}${group}_now-`;
    await waitFor(page, (w) => document.querySelectorAll(`#${w}sources .finding-card`).length >= 2,
                  { timeout: 300000, args: [W] });
    await waitForIdle(page, { timeout: 300000 });
    const sourceCards = await page.evaluate((w) => [...document.querySelectorAll(`#${w}sources .finding-card`)].map((c) => ({
      title: c.querySelector('.card-eyebrow span')?.textContent.trim() || '',
      headline: c.querySelector('.stat-headline .stat-num')?.textContent.trim() || '',
      text: c.innerText.replace(/\s+/g, ' '),
      legend: [...c.querySelectorAll('.segment-legend-count')].map((el) => Number(el.textContent.replace(/,/g, ''))),
      meters: c.querySelectorAll('.meter-list dt').length })), W);
    const [from, alone, later] = sourceCards;
    const scoped = num((from.text.match(/the ([\d,]+) students (with|past) /) || [])[1]);
    ok(/^\d+$/.test(from.headline) && /earned here and \d+ attempted and not earned/.test(from.text),
       `${label}: brought, earned here and attempted and not earned (${from.headline}; ${from.text.slice(0, 120)})`);
    ok(from.legend.length === 4 && from.legend.reduce((x, y) => x + y, 0) === scoped && scoped === enrolled[i],
       `${label}: the students by credit brought add to the group's enrolled count (${from.legend}, ${scoped}, ${enrolled[i]})`);
    ok(alone.title === 'On the credits from here alone' && alone.legend.length === 2 &&
       alone.legend[0] === num(alone.headline) && alone.legend[0] + alone.legend[1] === scoped,
       `${label}: those at the line on credits from here alone, and the rest, are the group (${alone.legend} of ${scoped})`);
    ok(num(alone.headline) === differAlone[i],
       `${label}: How the Three Groups Differ shows the tab's own count (${differAlone[i]} / ${alone.headline})`);
    ok(!later || (/a year later/i.test(later.title) && later.meters >= 1),
       `${label}: a bar for each amount of credit brought says who was gone a year later (${later?.meters})`);
    const taken = await readReactable(page, `${W}course_table`, { limit: 5 });
    const takenAt = (name) => colIndex(taken.headers, name);
    ok(taken.rows?.length > 0 && takenAt('Course') === 0 && takenAt('Title') === 1 && takenAt('Students') > 1,
       `${label}: the courses they took are listed, with titles (${taken.headers})`);
    const meters = await page.$$eval(`#${W}course_mix .meter-list dt`, (els) => els.map((el) => el.textContent.trim()));
    const planRead = takenAt('Other majors whose degree plan names it') > 0;
    ok(meters.length === (planRead ? 4 : 2) && /own major's department/.test(meters[0]) && /300 or above/.test(meters[1]),
       `${label}: bars for their own department and courses at 300 or above${planRead ? ', and two against their degree plan' : ''} (${meters})`);
    if (planRead) {
      // A course's students in parts that do not overlap: the majors in its
      // department, then the other majors with a plan on file.
      const at = { n: takenAt('Students'), own: takenAt("Of them, majors in the course's department"),
                   named: takenAt('Other majors whose degree plan names it') };
      const parts = taken.rows.map((r) => {
        const m = /^([0-9,]+) of ([0-9,]+)$/.exec(r[at.named]);
        return { n: num(r[at.n]), own: num(r[at.own]), named: m ? num(m[1]) : 0, others: m ? num(m[2]) : 0, cell: r[at.named] };
      });
      ok(at.own > 0 && parts.every((x) => (x.cell === '\u2014' || /^[0-9,]+ of [0-9,]+$/.test(x.cell)) &&
           x.named <= x.others && x.own + x.others <= x.n),
         `${label}: a course's majors in its department and its other majors with a plan do not overlap (${parts.map((x) => `${x.n}: ${x.own} + ${x.cell}`).join('; ')})`);
    }
    const beside = await page.$eval(`#${W}course_mix`, (el) => el.innerText.replace(/\s+/g, ' '));
    const others = GROUPS.filter(([g]) => g !== group).map(([, l]) => l);
    ok(others.some((l) => beside.includes(l)), `${label}: the other groups' figures sit beside each bar (${others})`);
    // What They Took narrows to one program, and back.
    const offered = await page.evaluate((w) => {
      const sel = document.getElementById(`${w}course_program`);
      if (sel?.selectize) return Object.values(sel.selectize.options).sort((x, y) => x.$order - y.$order).map((o) => o.value);
      return [...(sel?.options || [])].map((o) => o.value);
    }, W);
    const choosable = offered.filter((v) => v !== 'all');
    ok(offered[0] === 'all' && choosable.length > 0,
       `${label}: What They Took offers every program and each program with enough students (${choosable.length}; ${offered.slice(0, 3)})`);
    if (choosable.length > 0) {
      // textContent: the headers are set in capitals by the stylesheet.
      await setInput(page, `${W}course_program`, choosable[0]);
      const narrowed = await waitFor(page, (w) => [...document.querySelectorAll(`#${w}course_table .rt-th`)]
        .some((el) => /program's students/.test(el.textContent)), { timeout: 120000, args: [W] });
      await waitForIdle(page, { timeout: 120000 });
      ok(narrowed, `${label}: choosing ${choosable[0]} lists that program's courses`);
      const one = await outputsInError(page, W);
      ok(one.length === 0, `${label}: no output in error with a program chosen (${one.join('; ')})`);
      await setInput(page, `${W}course_program`, 'all');
      const back = await waitFor(page, (w) => [...document.querySelectorAll(`#${w}course_table .rt-th`)]
        .some((el) => /this group's students/.test(el.textContent)), { timeout: 120000, args: [W] });
      ok(back, `${label}: every program again lists the whole group`);
    }
    // Which Programs: a program's students in the group, of its students in
    // the three, the largest share first, beside every program's share.
    const which = await readReactable(page, `${W}program_table`, { limit: 15 });
    const wAt = (name) => colIndex(which.headers, name);
    const [inAt, farAt, shareAt, gapAt] = [wAt('In this group'), wAt('In any of the three groups'),
                                           wAt('Share in this group'), wAt('Against every program')];
    ok(which.rows?.length > 0 && [inAt, farAt, shareAt, gapAt].every((k) => k > 0) && wAt('Not enrolled') > gapAt,
       `${label}: Which Programs sets each program's students in the group against its students in the three (${which.headers?.length} columns)`);
    const shared = which.rows.filter((r) => /%$/.test(r[shareAt]));
    ok(shared.length > 0 && shared.every((r) => Math.abs(parseFloat(r[shareAt]) - 100 * num(r[inAt]) / num(r[farAt])) <= 0.051),
       `${label}: a program's share is its students in the group of its students in the three (${shared.slice(0, 3).map((r) => r[shareAt])})`);
    const shares = which.rows.map((r) => (/%$/.test(r[shareAt]) ? parseFloat(r[shareAt]) : null));
    const firstNone = shares.indexOf(null);
    ok(shares.filter((v) => v !== null).every((v, k, arr) => k === 0 || v <= arr[k - 1]) &&
       (firstNone === -1 || shares.slice(firstNone).every((v) => v === null)),
       `${label}: Which Programs opens with the largest share first (${shares.slice(0, 5)})`);
    // The gap is signed points against one share for every program.
    // A gap is its figure with its ± after it, in one cell.
    const gapFigure = (r) => r[gapAt].split('\n')[0].trim();
    const gaps = shared.map((r) => parseFloat(r[shareAt]) - parseFloat(gapFigure(r).replace('−', '-')));
    ok(!which.headers.some((h) => /chance alone/i.test(h)) && shared.some((r) => / ± [\d.]+ points$/.test(gapFigure(r))),
       `${label}: each gap has its ± in its own cell (${gapFigure(shared[0] || [])})`);
    ok(shared.every((r) => /^[+−][\d.]+( ± [\d.]+)? points$/.test(gapFigure(r))) &&
       gaps.every((v) => Math.abs(v - gaps[0]) <= 0.11),
       `${label}: each gap is the program's share less every program's (${shared.slice(0, 3).map((r) => r[gapAt])})`);
    const nowMethods = await page.evaluate((w) => ['method_sources', 'method_courses', 'method_programs']
      .map((id) => document.getElementById(w + id)?.textContent.trim().length || 0), W);
    ok(nowMethods.every((v) => v > 80), `${label}: the three sections on this fall's students have their methods filled (${nowMethods})`);
    const nowInError = await outputsInError(page, W);
    ok(nowInError.length === 0, `${label}: no output in error on this fall's students (${nowInError.join('; ')})`);
    if (group !== 'credits') continue;
    // The middle tab's own sections: students past the credits a degree asks for.
    const P = `${NS}past-`;
    await waitFor(page, (p) => document.querySelectorAll(`#${p}enrolled_cards .finding-card`).length === 1,
                  { timeout: 300000, args: [P] });
    await waitForIdle(page, { timeout: 300000 });
    const figures = await page.$$eval(`#${P}enrolled_cards .stat-headline .stat-num`,
                                      (els) => els.map((el) => el.textContent.trim()));
    ok(figures.length === 1 && /^\d[\d,]*$/.test(figures[0]), `one figure: the students past 120 earned (${figures})`);
    ok(num(figures[0]) === enrolled[i], `the students past 120 are the group's enrolled count in the overview (${figures[0]} and ${enrolled[i]})`);
    const legend = await page.$$eval(`#${P}enrolled_cards .finding-card:first-child .segment-legend-count`,
                                     (els) => els.map((el) => Number(el.textContent.replace(/,/g, ''))));
    ok(legend.length === 3 && legend.reduce((a, b) => a + b, 0) === num(figures[0]),
       `the bands past 120 add to the figure over them (${legend} and ${figures[0]})`);
    // By Program leads with the graduates: the program whose middle graduate
    // finished with the most credits first, beside what its degree asks for.
    const programs = await readReactable(page, `${P}program_table`, { limit: 15 });
    const col = (name) => colIndex(programs.headers, name);
    const [middleAt, broughtAt, asksAt, pastAt] = [col("Middle graduate's credits"), col('Brought from elsewhere'),
                                                   col('The degree asks for'), col('Credits past that')];
    ok(programs.rows?.length > 0 && programs.rows[0].length === 11 && col('Graduates') === 2 && middleAt === 3 &&
       broughtAt === 4 && asksAt === 5 && pastAt === 6 && col('Not enrolled') < 0,
       `programs are listed for their graduates alone (${programs.headers?.length} columns)`);
    // Beside them, the graduates who brought nothing (their middle is the
    // second column of that name), then where the graduates started.
    const noneAt = programs.headers.map((h) => h.toLowerCase()).lastIndexOf("middle graduate's credits");
    const [nonePastAt, startedAt] = [col('Credits past the total'), col('Started in another department')];
    ok(noneAt === 8 && nonePastAt === 9 && startedAt === 10,
       `the graduates who brought nothing and where they started follow the graduates (${programs.headers.slice(8, 11)})`);
    const noneWithTotal = programs.rows.filter((r) => /^\d+$/.test(r[asksAt]) && /^\d+$/.test(r[noneAt]));
    ok(noneWithTotal.length > 0 &&
       noneWithTotal.every((r) => Math.abs(num(r[noneAt]) - num(r[asksAt]) - num(r[nonePastAt])) <= 1),
       `those who brought nothing are set against the same total (${noneWithTotal.length} of ${programs.rows.length})`);
    // The share who started in another department, out of the graduates it
    // is read for; under it, where there are enough, the department most left.
    const started = programs.rows.map((r) => r[startedAt]);
    const share = /^\d+\.\d% of \d[\d,]*(\nmost from .+, \d+\.\d%)?$/;
    ok(started.some((v) => share.test(v)) && started.every((v) => v === '\u2014' || share.test(v)),
       `the share who started in another department shows the graduates it is out of (${started.slice(0, 3).map((v) => v.replace(/\n/, ' / '))})`);
    ok(started.some((v) => /\nmost from /.test(v)),
       `the department most of them left is named with its share of them (${started.filter((v) => /\n/.test(v)).length} on the first page)`);
    // Degree completion marks exactly the programs whose middle graduate brought 60 or more.
    const marked = programs.rows.filter((r) => /\nDegree completion$/.test(r[0]));
    ok(programs.rows.every((r) => /\nDegree completion$/.test(r[0]) === (/^\d+$/.test(r[broughtAt]) && num(r[broughtAt]) >= 60)),
       `degree completion marks the programs whose graduates brought half a degree (${marked.length} on the first page)`);
    const brought = programs.rows.filter((r) => /^\d+$/.test(r[broughtAt]));
    ok(brought.length > 0 && brought.every((r) => num(r[broughtAt]) <= num(r[middleAt])),
       `the middle graduate's credit brought from elsewhere sits beside their credits, never above them (${brought.length} of ${programs.rows.length})`);
    const middles = programs.rows.map((r) => num(r[middleAt])).filter((v) => !Number.isNaN(v));
    ok(middles.length > 1 && middles.every((v, k) => k === 0 || v <= middles[k - 1]),
       `the table opens with the most credits at graduation first (${middles.slice(0, 5)})`);
    const withTotal = programs.rows.filter((r) => /^\d+$/.test(r[asksAt]));
    ok(withTotal.length > 0 && withTotal.every((r) => Math.abs(num(r[middleAt]) - num(r[asksAt]) - num(r[pastAt])) <= 1),
       `a program with a degree plan shows what the degree asks for and the credits past it (${withTotal.length} of ${programs.rows.length} on the first page)`);
    // What Took Them Past It: a program at a time, the courses the quarter of
    // its graduates who finished with the most took more often than its others.
    const T = `${P}past_total-`;
    const ptOffered = await page.evaluate((p) => {
      const sel = document.getElementById(`${p}program`);
      if (sel?.selectize) return Object.values(sel.selectize.options).sort((x, y) => x.$order - y.$order).map((o) => o.value);
      return [...(sel?.options || [])].map((o) => o.value);
    }, T);
    if (ptOffered.length === 0) {
      const why = await page.$eval(`#${T}status`, (el) => el.textContent.trim());
      ok(/No program in this scope/.test(why), `What Took Them Past It says why no program is read (${why})`);
    } else {
      await waitFor(page, (p) => document.querySelectorAll(`#${p}cards .finding-card`).length === 2,
                    { timeout: 120000, args: [T] });
      const ptCards = await page.$$eval(`#${T}cards .stat-headline .stat-num`, (els) => els.map((el) => el.textContent.trim()));
      ok(ptCards.length === 2 && ptCards.every((t) => /^\d[\d,]*$/.test(t)),
         `two cards for ${ptOffered[0]}: credits more at graduation, a second major (${ptCards})`);
      const pt = await readReactable(page, `${T}table`, { limit: 10 });
      const at = (name) => colIndex(pt.headers, name);
      const [tookAt, topAt, restAt, gapAt, beforeAt] = [at('Took it'), at('Of those who finished with the most'),
                                                         at('Of its other graduates'), at('Difference (points)'),
                                                         at('Of them, before the program')];
      ok(pt.rows?.length > 0 && pt.rows[0].length === 9 && [tookAt, topAt, restAt, gapAt, beforeAt].every((k) => k > 2) &&
         !pt.headers.some((h) => /chance alone/i.test(h)) && pt.rows.some((r) => / ± \d+\.\d$/.test(r[gapAt])),
         `${ptOffered[0]}'s courses are listed with both shares (${pt.headers?.join('|').slice(0, 120)})`);
      // The difference's cell holds its ± after it: read the difference alone.
      const gapOf = (r) => num(String(r[gapAt]).split('±')[0]);
      ok(pt.rows.every((r) => Math.abs(num(r[topAt]) - num(r[restAt]) - gapOf(r)) <= 0.15 && gapOf(r) > 0),
         `the difference is the two shares apart, and every course listed was taken more often (${pt.rows.length} rows)`);
      const gaps = pt.rows.map(gapOf);
      ok(gaps.every((v, k) => k === 0 || v <= gaps[k - 1]), `the largest difference comes first (${gaps.slice(0, 5)})`);
      ok(pt.rows.every((r) => num(r[beforeAt]) <= num(r[tookAt])),
         'those who took a course before the program are some of those who took it');
      if (ptOffered.length > 1) {
        const first = pt.rows.map((r) => r[0]).join('|');
        await setInput(page, `${T}program`, ptOffered[1]);
        const moved = await waitFor(page, (p, was) => {
          const rows = [...document.querySelectorAll(`#${p}table .rt-tbody .rt-tr`)].map((r) => r.querySelector('.rt-td')?.textContent.trim());
          return rows.length > 0 && rows.join('|') !== was;
        }, { timeout: 120000, args: [T, first] });
        ok(moved, `choosing ${ptOffered[1]} lists that program's courses`);
        const ptErr = await outputsInError(page, T);
        ok(ptErr.length === 0, `no What Took Them Past It output in error with another program chosen (${ptErr.join('; ')})`);
      }
    }
    await waitFor(page, plotTraces, { timeout: 300000, args: [`${P}graduates_plot`] });
    const gradParts = await page.evaluate(plotTraces, `${P}graduates_plot`);
    ok(gradParts?.length === 4 && /^150 or more credits/.test(gradParts[3]),
       `each spring's graduates are drawn by credits at the degree (${gradParts})`);
    // By the credit they brought: two wholes, the graduates who finished at
    // 135 or more and those who finished with fewer, each divided by the
    // credit brought, so a side's parts add to it and its shares to 100%.
    const byBrought = await page.$$eval(`#${P}graduates_brought .finding-card`, (cards) => cards.map((c) => ({
      title: c.querySelector('.card-eyebrow span')?.textContent.trim() || '',
      scope: c.querySelector('.card-eyebrow .card-scope')?.textContent.trim() || '',
      labels: [...c.querySelectorAll('.segment-legend-label')].map((el) => el.textContent.trim()),
      counts: [...c.querySelectorAll('.segment-legend-count')].map((el) => Number(el.textContent.replace(/,/g, ''))),
      shares: [...c.querySelectorAll('.segment-legend-share')].map((el) => parseFloat(el.textContent)),
      bars: c.querySelectorAll('.meter-list dt').length })));
    const sideOf = (c) => (c.scope.match(/^([\d,]+) of the ([\d,]+) recent graduates$/) || []).slice(1).map(num);
    const addUp = (xs) => xs.reduce((x, y) => x + y, 0);
    ok(byBrought.length === 2 && /^Finished with \d+ credits or more$/.test(byBrought[0].title) &&
       /^Finished with fewer than \d+$/.test(byBrought[1].title) && byBrought.every((c) => c.bars === 0),
       `the recent graduates are two wholes, each side of the line (${byBrought.map((c) => `${c.title}: ${c.scope}`).join(' | ')})`);
    ok(byBrought.every((c) => c.labels.length === 4 && c.labels[0] === 'brought none' && /60 or more/.test(c.labels[3])),
       `each side is divided by the credit brought, those who brought none first (${byBrought[0].labels})`);
    ok(byBrought.every((c) => addUp(c.counts) === sideOf(c)[0] && Math.abs(addUp(c.shares) - 100) <= 0.21),
       `a side's parts add to it, and its shares to 100% (${byBrought.map((c) => `${c.counts} = ${sideOf(c)[0]}; ${c.shares} = ${addUp(c.shares).toFixed(1)}`).join(' | ')})`);
    ok(sideOf(byBrought[0])[0] + sideOf(byBrought[1])[0] === sideOf(byBrought[0])[1],
       `and the two sides are the recent graduates (${sideOf(byBrought[0])[0]} + ${sideOf(byBrought[1])[0]} = ${sideOf(byBrought[0])[1]})`);
    await page.$eval(`#${P}graduates_brought_table`, (el) => { el.closest('details').open = true; });
    await waitFor(page, (id) => document.querySelectorAll(`#${id} .rt-tbody .rt-tr`).length > 0,
                  { timeout: 60000, args: [`${P}graduates_brought_table`] });
    const broughtRows = await readReactable(page, `${P}graduates_brought_table`, { limit: 6 });
    const bAt = (name) => colIndex(broughtRows.headers, name);
    const broughtCol = (name) => broughtRows.rows.map((r) => num(r[bAt(name)]));
    ok(bAt('Graduates') === 1 && bAt('Share of the row') > 1 && bAt("Middle graduate's credits") > 1 &&
       broughtCol('Finished with 135 or more').every((k, i) => k === byBrought[0].counts[i]) &&
       broughtCol('Finished with fewer than 135').every((k, i) => k === byBrought[1].counts[i]) &&
       addUp(broughtCol('Graduates')) === sideOf(byBrought[0])[1],
       `the table folded under them reads the same graduates a row an amount (${broughtRows.headers}; ${broughtCol('Graduates')})`);
    const pastMethods = await page.evaluate((p) => ['method_enrolled', 'method_programs', 'past_total-method', 'method_graduates']
      .map((id) => document.getElementById(p + id)?.textContent.trim().length || 0), P);
    ok(pastMethods.every((n) => n > 80), `every past-120 section has its method filled (${pastMethods})`);
    const pastInError = await outputsInError(page, P);
    ok(pastInError.length === 0, `no past-120 output in error (${pastInError.join('; ')})`);
  }
  ok(leftByTab.reduce((a, b) => a + b, 0) === inGroups,
     `a student who left is in one tab: the three tabs add to the students in a group (${leftByTab} and ${inGroups})`);

  // Spring students who finish in the summer: a bar a summer, split by credits, and their courses.
  await clickSubTab(page, 'Finishing in the Summer');
  await waitFor(page, withPlot((id) => !!plot(id)?.data?.length), { timeout: 300000, args: [`${NS}summer_plot`] });
  const summer = await page.evaluate(withPlot((id) => { const p = plot(id); return { bands: p.data.map((d) => d.name), x: p.data[0].x }; }),
                                     `${NS}summer_plot`);
  ok(summer.bands.length === 4 && summer.x.length > 0 && summer.x.every((x) => /Summer/.test(x)),
     `a bar a summer, four credit bands (${summer.bands.join(', ')}; ${summer.x.length} summers)`);
  await waitForSelector(page, `#${NS}summer_courses .rt-tbody`);
  const summerCourses = await readReactable(page, `${NS}summer_courses`);
  await waitForSelector(page, `#${NS}summer_majors .rt-tbody`);
  const summerMajors = await readReactable(page, `${NS}summer_majors`, { limit: 5 });
  ok(summerMajors.rows.length > 0 && summerMajors.rows[0].length === 5, `summer finishers are listed by major (${summerMajors.rows.length})`);
  const overSummer = await page.$eval(`#${NS}summer_status`, (el) => el.innerText.trim());
  ok(overSummer === '', `no sentence over the summer chart (${overSummer.slice(0, 50)})`);
  ok(summerCourses.rows.length > 0 && summerCourses.rows[0].length === 5, `the summer courses table has rows, with titles (${summerCourses.rows.length})`);
  const summerMethod = await page.$eval(`#${NS}method_summer`, (el) => el.textContent.trim().length);
  ok(summerMethod > 80, `the summer tab's method is filled (${summerMethod})`);

  // A college, run with the summer tab open: the overview reads it at once,
  // and a group's tab reads it when it is opened again, with its plan list.
  const firstCollege = await page.evaluate((ns) => Object.keys(document.getElementById(`${ns}college`)?.selectize?.options || {})[0] || null, NS);
  ok(!!firstCollege, `colleges are offered (${firstCollege})`);
  if (firstCollege) {
    await setInput(page, `${NS}college`, [firstCollege]);
    await runAndWait(page, `${NS}button`, { timeout: 300000 });
    const scoped = await waitFor(page, new Function('ns', 'all', `const c = [...document.querySelectorAll('#' + ns + 'scope .scope-chip')]
      .find((el) => el.querySelector('.scope-chip-key')?.textContent.trim() === 'Left without a degree');
      const n = Number((c?.querySelector('.scope-chip-val')?.textContent || '').replace(/[^0-9.]/g, '')); return n > 0 && n < all;`),
      { timeout: 300000, args: [NS, allLeft] });
    await waitOverview();
    const collegeLeft = num(await chip('Left without a degree'));
    ok(scoped, `one college reads its own students (${collegeLeft} of ${allLeft} left)`);
    const collegeEnrolled = enrolledParts((await overviewCards())[0]);
    ok(collegeEnrolled.every((n, i) => n <= enrolled[i]) && collegeEnrolled.some((n, i) => n < enrolled[i]),
       `the lines read that college's students (${collegeEnrolled} of ${enrolled})`);
    await clickSubTab(page, GROUPS[0][1]);
    const rebuilt = await waitFor(page, withPlot((id, all) => {
      const y = plot(id)?.data?.[0]?.y; return !!y && y.map(Number).reduce((a, b) => a + b, 0) < all;
    }), { timeout: 300000, args: [`${NS}close-series_plot`, leftByTab[0]] });
    ok(rebuilt, `the first tab, opened again, reads that college (fewer than the ${leftByTab[0]} who left in its group on every college)`);
    await waitTab('close');
    const collegeRows = await readReactable(page, `${NS}close-college_table`, { limit: 5 });
    ok((collegeRows.rows?.length ?? 0) <= 1, `and its college table holds no other college (${collegeRows.rows?.length} row)`);
    const backError = await outputsInError(page, NS);
    ok(backError.length === 0, `and nothing on the page is in error (${backError.join('; ')})`);
  }

  await connect(page, { tab: 'home' });
  const card = await page.evaluate(() => [...document.querySelectorAll('a[href]')].some((a) => a.getAttribute('href') === '?tab=graduation'));
  ok(card, 'the home page links to Graduation');

  // A copied link to a scope already built: the overlay it opened before
  // Shiny connected closes on the page. A link from before the three groups
  // still carries a credit line, which is no longer read.
  await connect(page, { tab: 'graduation', search: 'tab=graduation&autorun=true&campus=ABQ&level=UG&line=105', expect: 'Graduation' });
  await waitOverview();
  await waitTab('close');
  const overlayShut = await waitFor(page, (ns) => getComputedStyle(document.getElementById(`${ns}load-loading-overlay`)).display === 'none',
                                    { timeout: 30000, args: [NS] });
  ok(overlayShut, 'a link to a scope already built leaves no overlay open, an old credit line in it ignored');

  // A link that names a tab opens on it, with the first tab never built; a
  // copied link names the tab open; a tab the page lacks is said to be so.
  const openView = () => page.evaluate((ns) => document.querySelector(`#${ns}view .nav-link.active`)?.getAttribute('data-value') || '', NS);
  await connect(page, { tab: 'home' });
  const toTab = await page.evaluate(() => [...document.querySelectorAll('.cedar-home-questions-list a')]
    .map((a) => a.getAttribute('href')).find((h) => /^\?tab=graduation&view=/.test(h)) || '');
  ok(toTab === '?tab=graduation&view=credits', `a Home question links to a tab of Graduation (${toTab})`);
  await connect(page, { tab: 'graduation', search: toTab, expect: 'Graduation' });
  await waitOverview();
  await waitTab('credits');
  ok(await openView() === 'credits', `that link opens on Has the Credits (${await openView()})`);
  const firstBuilt = await page.evaluate(withPlot((id) => !!plot(id)?.data?.length), `${NS}close-series_plot`);
  ok(!firstBuilt, 'and the first tab was not built on the way');
  await clickSubTab(page, GROUPS[0][1]);
  await waitTab('close');
  ok(await openView() === 'close', 'another tab opens and reads as usual afterwards');
  // The message stays up for 8 seconds, less than a page's start can take, so
  // every message is recorded from the document's first moment.
  await page.evaluateOnNewDocument(() => {
    window.__cedarMessages = [];
    new MutationObserver(() => document.querySelectorAll('.shiny-notification')
      .forEach((n) => window.__cedarMessages.push(n.innerText))).observe(document, { childList: true, subtree: true });
  });
  await connect(page, { tab: 'graduation', search: 'tab=graduation&view=gone', expect: 'Graduation' });
  const said = await waitFor(page, () => window.__cedarMessages.some((t) => /names a tab that Graduation does not have/.test(t)),
                             { timeout: 60000 });
  ok(said && await openView() === 'close', 'a tab the page does not have opens the first one and says so');

  // A copied link restores the controls and runs them.
  if (firstCollege) {
    await connect(page, { tab: 'graduation', search: `tab=graduation&autorun=true&campus=ABQ&level=UG&college=${firstCollege}`, expect: 'Graduation' });
    const restored = await waitFor(page, (ns, want) => {
      const got = window.Shiny?.shinyapp?.$inputValues?.[`${ns}college`];
      return document.getElementById(`${ns}level`)?.value === 'UG' && [].concat(got || []).join() === want;
    }, { timeout: 60000, args: [NS, firstCollege] });
    ok(restored, `a link restores the college (${firstCollege})`);
    if (restored) {
      await waitOverview();
      const linked = num(await chip('Left without a degree'));
      ok(linked > 0 && linked < allLeft, `and the restored page reads that college (${linked} of ${allLeft} left)`);
    }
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
