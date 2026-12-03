// Bird's Eye > Graduation: where students leave without a degree, and how far
// along they were (R/modules/graduation.R over build_graduation_dashboard()).
//
// Asserts the tab opens on undergraduates, the main home campus, every college
// and the 90 earned credit line, built with no click: one bar a credit band
// with the students at the line coloured, the bar chart by last term, the
// standing table (one row a band, its aid-standard column group), the college
// and major tables with names, the students who reached the line and what
// happened next, and every method slot filled; a credit line changed alone
// re-reads nothing, and Show Graduation then re-reads the page; the 160
// attempted line; a college; the home card's link; and a copied link that
// restores and runs, its overlay closing on a scope already built. Then the
// second tab, Past 120 Credits (R/modules/graduation-past.R): its three
// figures, the scope bar restating what that tab counted, the program table,
// each band a year later by count and by share, the courses, each spring's
// graduates by credits, and every method slot filled.
//
//   node tests/e2e/graduation.test.mjs

import { launch, connect, setInput, waitFor, waitForIdle, requireIds, readReactable, waitForSelector, outputsInError,
         runAndWait, clickSubTab, colIndex } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'graduation-';

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const bars = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  return { x: p.data[0].x || [], y: p.data[0].y || [], text: p.data[0].text || [], title: p.layout?.yaxis?.title?.text || '',
           hatched: [].concat(p.data[0].marker?.pattern?.shape || []).filter((v) => v === '/').length,
           marks: (p.layout?.annotations || []).filter((a) => a.text === 'Not final').length };
}, `${NS}${id}`);

// A stacked bar chart: each bar's total, the coloured part (the first trace)
// and the count labels above the bars.
const stacked = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data?.length) return null;
  const x = p.data[0].x || [];
  const total = x.map((_, i) => p.data.reduce((a, t) => a + (Number((t.y || [])[i]) || 0), 0));
  return { x, total, far: (p.data[0].y || []).map(Number), names: p.data.map((t) => t.name),
           labels: (p.layout?.annotations || []).map((a) => a.text) };
}, `${NS}${id}`);

const waitBuilt = async () => {
  await waitFor(page, () => {
    const r = document.getElementById('graduation-bands_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!(p && p.data && p.data.length);
  }, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  await waitFor(page, () => !!document.querySelector('#graduation-major_table .rt-tbody'), { timeout: 300000 });
};

try {
  await connect(page, { tab: 'graduation', expect: 'Graduation' });
  await waitBuilt();
  await requireIds(page, [`${NS}level`, `${NS}campus`, `${NS}college`, `${NS}line`, `${NS}bands_status`, `${NS}bands_plot`,
                          `${NS}series_plot`, `${NS}standing_table`, `${NS}college_table`, `${NS}major_table`]);
  const level = await page.$eval(`#${NS}level`, (el) => el.value);
  ok(level === 'UG', `the page opens on undergraduates (${level})`);
  const lineAt = await page.$eval(`#${NS}line`, (el) => el.value);
  ok(lineAt === '90', `far along opens at 90 earned credits (${lineAt})`);
  // A selectize keeps only the chosen <option>; its choices are on .selectize.
  const lines = await page.$eval(`#${NS}line`, (el) => Object.values(el.selectize.options)
    .sort((a, b) => a.$order - b.$order).map((o) => `${o.value}:${o.label}`));
  ok(lines.join() === '90:90 earned credits or more,105:105 earned credits or more,120:120 earned credits or more,160:160 attempted credits or more',
     `far along can mean 90, 105 or 120 earned credits, or 160 attempted (${lines})`);
  const collegeAt = await page.evaluate((ns) => window.Shiny.shinyapp.$inputValues[`${ns}college`] ?? null, NS);
  ok(collegeAt === null || collegeAt.length === 0, `the page opens on every college (${collegeAt})`);

  // The chart is the section's answer: no sentence over it.
  const overBands = await page.$eval(`#${NS}bands_status`, (el) => el.innerText.trim());
  ok(overBands === '', `no sentence over the credit bands (${overBands.slice(0, 70)})`);

  const bands = await stacked('bands_plot');
  ok(bands && bands.x.length >= 6 && bands.x[0] === 'Under 30' && bands.x.includes('120 or more'),
     `one bar a credit band (${bands?.x})`);
  ok(bands?.x.includes('90 to 104') && bands?.x.includes('105 to 119'), 'the bands break at each line');
  ok(bands?.labels.length === bands?.x.length, 'each bar is labelled with its count');
  ok(bands?.names[0] === '90 earned credits or more', `the students at the line are the coloured part (${bands?.names})`);
  // On an earned line each band is wholly at the line or under it.
  const atLine = ['90 to 104', '105 to 119', '120 or more'];
  ok(bands?.x.every((x, i) => bands.far[i] === (atLine.includes(x) ? bands.total[i] : 0)),
     'the bands from 90 up are coloured whole, the rest not at all');
  const series = await bars('series_plot');
  ok(series && series.x.length >= 2 && /90 earned credits or more/.test(series.title), `a bar for each last term (${series?.x.length}; ${series?.title})`);
  ok(series?.hatched === series?.marks && series.hatched < series.x.length,
     `the last terms still open to a return are hatched and marked not final (${series?.hatched} of ${series?.x.length})`);

  // The page's numbers agree with each other: the scope bar, the bars and the table are one count.
  const num = (s) => Number(String(s).replace(/[^0-9.]/g, ''));
  await waitForSelector(page, `#${NS}scope .scope-chip`, { timeout: 120000 });
  const leftInScope = num(await page.evaluate((ns) => [...document.querySelectorAll(`#${ns}scope .scope-chip`)]
    .find((c) => c.querySelector('.scope-chip-key')?.textContent.trim() === 'Left without a degree')
    ?.querySelector('.scope-chip-val')?.textContent.trim() || '', NS));
  const leftInBars = (bands?.total || []).reduce((a, b) => a + b, 0);
  ok(leftInScope > 0 && leftInScope === leftInBars, `the bars add to the students the scope bar says left (${leftInBars} and ${leftInScope})`);
  // The far-along students are the coloured parts, each counted once by its last term.
  const farInBands = (bands?.far || []).reduce((a, b) => a + b, 0);
  const farInSeries = (series?.y || []).reduce((a, b) => a + b, 0);
  ok(farInBands > 0 && farInBands === farInSeries, `the term-by-term bars add to the bands from 90 credits up (${farInSeries} and ${farInBands})`);
  const standing = await readReactable(page, `${NS}standing_table`, { limit: 10 });
  ok(JSON.stringify(standing.rows?.slice(0, -1).map((r) => num(r[1]))) === JSON.stringify(bands?.total),
     'the standing table counts each band as its bar does');
  ok(standing.rows?.length === bands?.x.length + 1 && standing.rows.every((r) => r.length === 5),
     `the standing table has a row a band, one more for 160 attempted, and five columns (${standing.rows?.length})`);
  // The attempted-credit ceiling is a row of students, not a column beside
  // each band: they are in the bands above as well.
  const ceilingRow = standing.rows?.[standing.rows.length - 1] || [];
  const leftInBands = (bands?.total || []).reduce((a, b) => a + b, 0);
  ok(/^160 or more attempted/.test(ceilingRow[0] || '') && num(ceilingRow[1]) > 0 && num(ceilingRow[1]) < leftInBands,
     `the last row is the students with 160 attempted credits or more (${ceilingRow.slice(0, 2)})`);
  ok(standing.headers.length === 5 && /^GPA under/i.test(standing.headers[4]) && !standing.headers.some((h) => /either|attempted/i.test(h)),
     `the columns keep the GPA and drop the 160 column and Either (${standing.headers})`);

  const colleges = await readReactable(page, `${NS}college_table`, { limit: 5 });
  ok(colleges.rows?.length > 0 && colleges.rows.every((r) => r[0].length > 3), `colleges are named, not coded (${colleges.rows?.map((r) => r[0]).slice(0, 3)})`);
  const departments = await readReactable(page, `${NS}department_table`, { limit: 15 });
  ok(departments.rows?.length > 1 && colIndex(departments.headers, 'Department') === 0 &&
     departments.rows.every((r) => r[0].length > 3 && r[0] !== r[0].toUpperCase()),
     `departments are named, not coded, between the colleges and the majors (${departments.rows?.map((r) => r[0]).slice(0, 3)})`);
  const majors = await readReactable(page, `${NS}major_table`, { limit: 15 });
  ok(majors.rows?.length > 0 && majors.rows.every((r) => r.length === 8), `the major table lists majors with their codes (${majors.rows?.length})`);
  // A count of who left lists the largest programs. Each college, department
  // and major is set against its students who stopped holding a degree: the
  // share who left of the two, widest first, with each count's share of those
  // who left.
  for (const [what, t] of [['college', colleges], ['department', departments], ['major', majors]]) {
    const at = (h) => colIndex(t.headers, h);
    const shares = (t.rows || []).map((r) => ({ left: num(r[at('Left')]), finished: num(r[at('Finished with a degree')]),
                                                 share: r[at('Share who left')] }));
    const off = shares.filter((x) => x.share !== '\u2014' &&
      Math.abs(parseFloat(x.share) - 100 * x.left / (x.left + x.finished)) > 0.051);
    ok(at('Finished with a degree') > 0 && shares.some((x) => x.share !== '\u2014') && off.length === 0,
       `each ${what}'s share who left is its leavers of leavers and finishers (${shares.slice(0, 3).map((x) => x.share)})`);
    const shown = shares.map((x) => (x.share === '\u2014' ? null : parseFloat(x.share)));
    const firstNone = shown.indexOf(null);
    ok(shown.filter((v) => v !== null).every((v, i, a) => i === 0 || v <= a[i - 1]) &&
       (firstNone === -1 || shown.slice(firstNone).every((v) => v === null)),
       `the ${what} table opens with the largest share who left first, a group with no share last`);
    const done = (t.rows || []).map((r) => r[at('120 credits or more')] || '');
    ok(done.every((c) => /^[\d,]+ \u00b7 [\d.]+%$/.test(c)), `each count of the ${what}'s leavers has its share beside it (${done.slice(0, 2)})`);
  }

  const plans = await page.$$eval(`#${NS}plan option`, (os) => os.map((o) => o.textContent));
  ok(plans.length > 0 && plans.every((t) => /\(\d[\d,]* students\)$/.test(t)), `degree plans are listed with their students (${plans.length})`);
  const requiredTraces = () => {
    const r = document.getElementById('graduation-required_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.length === 3 ? p.data.map((t) => t.name) : null;
  };
  await waitFor(page, requiredTraces, { timeout: 300000 });
  const required = await page.evaluate(requiredTraces);
  ok(required?.[0] === 'Tried here, never passed', `the chart leads with tried and never passed (${required})`);
  const courses = await readReactable(page, `${NS}required_table`, { limit: 5 });
  ok(courses.rows?.length > 0 && courses.rows.every((r) => r.length === 5), `the plan's courses are listed (${courses.rows?.length})`);

  const plotTraces = (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.data?.length ? p.data.map((t) => t.name) : null;
  };
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${NS}crossing_outcomes_plot`] });
  const crossingParts = await page.evaluate(plotTraces, `${NS}crossing_parts_plot`);
  ok(crossingParts?.join() === 'Brought from elsewhere,Completed here',
     `earned credits on reaching 90 are drawn in two parts (${crossingParts})`);
  const crossingNext = await page.evaluate(plotTraces, `${NS}crossing_outcomes_plot`);
  ok(crossingNext?.[0] === 'Awarded a degree' && crossingNext.length === 3, `what happened next has three outcomes (${crossingNext?.length})`);

  // Spring students who finish in the summer: a bar a summer, split by credits, and their courses.
  await waitFor(page, () => {
    const r = document.getElementById('graduation-summer_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!(p && p.data && p.data.length);
  }, { timeout: 300000 });
  const summer = await page.evaluate(() => {
    const r = document.getElementById('graduation-summer_plot');
    const p = r.classList.contains('js-plotly-plot') ? r : r.querySelector('.js-plotly-plot');
    return { bands: p.data.map((d) => d.name), x: p.data[0].x };
  });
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

  const methods = await page.evaluate((ns) => ['method_bands', 'method_series', 'method_standing', 'method_groups', 'method_required', 'method_crossing', 'method_summer']
    .map((id) => document.getElementById(ns + id)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every section's method is filled (${methods})`);

  await page.screenshot({ path: '/tmp/cedar-graduation.png', fullPage: true });

  const seriesTitle = () => page.evaluate(() => {
    const r = document.getElementById('graduation-series_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return p?.layout?.yaxis?.title?.text || '';
  });
  const title90 = await seriesTitle();
  await setInput(page, `${NS}line`, '120');
  await waitForIdle(page, { timeout: 60000 });
  ok((await seriesTitle()) === title90, 'a credit line changed and not run re-reads nothing');
  await runAndWait(page, `${NS}button`, { timeout: 300000 });
  const reread = await waitFor(page, () => {
    const r = document.getElementById('graduation-series_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return /120 earned credits or more/.test(p?.layout?.yaxis?.title?.text || '');
  }, { timeout: 300000 });
  ok(reread, 'the 120 line re-reads the page');
  await waitBuilt();

  // The aid line: attempted credits on the registrar's total, which falls
  // anywhere in the earned bands; the students who reached it in three parts.
  await setInput(page, `${NS}line`, '160');
  await runAndWait(page, `${NS}button`, { timeout: 300000 });
  const at160 = await waitFor(page, () => {
    const r = document.getElementById('graduation-series_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return /160 attempted credits or more/.test(p?.layout?.yaxis?.title?.text || '');
  }, { timeout: 300000 });
  ok(at160, 'the 160 attempted line re-reads the page');
  await waitBuilt();
  const bands160 = await stacked('bands_plot');
  ok(bands160?.names[0] === '160 attempted credits or more' && bands160.far.every((f, i) => f <= bands160.total[i]),
     `at 160 attempted the coloured part is a part of each band (${bands160?.names})`);
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${NS}crossing_parts_plot`] });
  const parts160 = await page.evaluate(plotTraces, `${NS}crossing_parts_plot`);
  ok(parts160?.length === 3 && parts160[2] === 'Attempted here, not completed',
     `attempted credits on reaching 160 are drawn in three parts (${parts160})`);

  // A college: the students who left in it, and no other college in its table.
  const allLeft = num(await page.evaluate((ns) => [...document.querySelectorAll(`#${ns}scope .scope-chip`)]
    .find((c) => c.querySelector('.scope-chip-key')?.textContent.trim() === 'Left without a degree')
    ?.querySelector('.scope-chip-val')?.textContent.trim() || '', NS));
  const firstCollege = await page.evaluate((ns) => Object.keys(document.getElementById(`${ns}college`)?.selectize?.options || {})[0] || null, NS);
  ok(!!firstCollege, `colleges are offered (${firstCollege})`);
  if (firstCollege) {
    await setInput(page, `${NS}college`, [firstCollege]);
    await runAndWait(page, `${NS}button`, { timeout: 300000 });
    await waitBuilt();
    await waitForSelector(page, `#${NS}scope .scope-chip`, { timeout: 120000 });
    const collegeLeft = num(await page.evaluate((ns) => [...document.querySelectorAll(`#${ns}scope .scope-chip`)]
      .find((c) => c.querySelector('.scope-chip-key')?.textContent.trim() === 'Left without a degree')
      ?.querySelector('.scope-chip-val')?.textContent.trim() || '', NS));
    const collegeRows = await readReactable(page, `${NS}college_table`, { limit: 5 });
    ok(collegeLeft < allLeft && (collegeRows.rows?.length ?? 0) <= 1,
       `one college reads its own students (${collegeLeft} of ${allLeft} left; ${collegeRows.rows?.length} college row)`);
  }

  // What the page counted, as facts under the controls.
  await waitForSelector(page, `#${NS}scope .scope-chip`, { timeout: 120000 });
  const scopeKeys = await page.$$eval(`#${NS}scope .scope-chip-key`, (els) => els.map((el) => el.textContent.trim()));
  ok(['Left without a degree', 'Too recent to judge', 'Enrollment settled through', 'Degrees through'].every((k) => scopeKeys.includes(k)),
     `the scope bar names who left, who is too recent to judge and both edges (${scopeKeys})`);

  const inError = await outputsInError(page, NS);
  ok(inError.length === 0, `no output in error (${inError.join('; ')})`);

  await connect(page, { tab: 'home' });
  const card = await page.evaluate(() => [...document.querySelectorAll('a[href]')].some((a) => a.getAttribute('href') === '?tab=graduation'));
  ok(card, 'the home page links to Graduation');

  // A copied link to a scope already built: the overlay it opened before
  // Shiny connected closes on the page.
  await connect(page, { tab: 'graduation', search: `tab=graduation&autorun=true&campus=ABQ&level=UG&line=${lineAt}`, expect: 'Graduation' });
  // The bands chart is drawn: its status line is empty by design (no sentence
  // over a chart), so waiting for text in it would never end.
  await waitBuilt();
  const overlayShut = await waitFor(page, (ns) => getComputedStyle(document.getElementById(`${ns}load-loading-overlay`)).display === 'none',
                                    { timeout: 30000, args: [NS] });
  ok(overlayShut, 'a link to a scope already built leaves no overlay open');

  // A copied link restores the controls and runs them.
  await connect(page, { tab: 'graduation', search: 'tab=graduation&autorun=true&campus=ABQ&level=UG&line=105', expect: 'Graduation' });
  const restored = await waitFor(page, (ns) =>
    document.getElementById(`${ns}line`)?.value === '105' &&
    document.getElementById(`${ns}level`)?.value === 'UG', { timeout: 60000, args: [NS] });
  ok(restored, 'a link restores far along at 105 earned credits');
  if (restored) {
    await waitBuilt();
    const title105 = await seriesTitle();
    ok(/105 earned credits or more/.test(title105), `the restored page reads at 105 earned credits (${title105})`);
  }

  // The second tab: students past the credits a bachelor's degree asks for.
  const P = `${NS}past-`;
  await clickSubTab(page, 'Past 120 Credits');
  await waitFor(page, (p) => document.querySelectorAll(`#${p}enrolled_cards .finding-card`).length === 3,
                { timeout: 300000, args: [P] });
  await waitForIdle(page, { timeout: 300000 });
  const figures = await page.$$eval(`#${P}enrolled_cards .finding-card-headline .stat-num`,
                                    (els) => els.map((el) => el.textContent.trim()));
  ok(figures.length === 3 && figures.every((t) => /^\d[\d,]*$/.test(t)),
     `three figures: past 120 earned, credits brought, past 160 attempted (${figures})`);
  const legend = await page.$$eval(`#${P}enrolled_cards .finding-card:first-child .segment-legend-count`,
                                   (els) => els.map((el) => Number(el.textContent.replace(/,/g, ''))));
  ok(legend.length === 3 && legend.reduce((a, b) => a + b, 0) === num(figures[0]),
     `the bands past 120 add to the figure over them (${legend} and ${figures[0]})`);
  const bandShares = await page.$$eval(`#${P}enrolled_cards .finding-card:first-child .segment-legend-share`,
                                       (els) => els.map((el) => parseFloat(el.textContent)));
  ok(bandShares.length === 3 && bandShares.every((share, i) => Math.abs(share - 100 * legend[i] / num(figures[0])) <= 0.051),
     `each band gives its share of the students past 120 beside its count (${bandShares})`);
  const pastKeys = await page.$$eval(`#${NS}scope .scope-chip-key`, (els) => els.map((el) => el.textContent.trim()));
  ok(['Enrolled, no degree', 'Credits not readable', 'Graduates'].every((k) => pastKeys.includes(k)),
     `the scope bar states what the open tab counted (${pastKeys})`);
  // By Program leads with the graduates: the program whose middle graduate
  // finished with the most credits first, beside what its degree asks for.
  const programs = await readReactable(page, `${P}program_table`, { limit: 15 });
  const col = (name) => colIndex(programs.headers, name);
  const [middleAt, asksAt, pastAt] = [col("Middle graduate's credits"), col('The degree asks for'), col('Credits past that')];
  ok(programs.rows?.length > 0 && programs.rows[0].length === 14 && col('Graduates') === 2 && middleAt === 3 &&
     asksAt === 4 && pastAt === 5,
     `programs are listed graduates first, then students past 120 and a year later (${programs.headers?.length} columns)`);
  const middles = programs.rows.map((r) => num(r[middleAt])).filter((v) => !Number.isNaN(v));
  ok(middles.length > 1 && middles.every((v, i) => i === 0 || v <= middles[i - 1]),
     `the table opens with the most credits at graduation first (${middles.slice(0, 5)})`);
  const withTotal = programs.rows.filter((r) => /^\d+$/.test(r[asksAt]));
  ok(withTotal.length > 0 && withTotal.every((r) => Math.abs(num(r[middleAt]) - num(r[asksAt]) - num(r[pastAt])) <= 1),
     `a program with a degree plan shows what the degree asks for and the credits past it (${withTotal.length} of ${programs.rows.length} on the first page)`);
  ok(programs.rows.filter((r) => !/\d/.test(r[asksAt])).every((r) => !/\d/.test(r[pastAt])),
     'a program with no one total shows no difference');
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${P}later_plot`] });
  const later = await page.evaluate(plotTraces, `${P}later_plot`);
  ok(later?.length === 3 && later[0] === 'Awarded a degree' && later[2] === 'Not enrolled, no degree',
     `a year later is drawn in three parts (${later})`);
  const laterAxis = () => page.evaluate((id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return { title: p?.layout?.xaxis?.title?.text || '', ends: (p?.layout?.annotations || []).map((a) => a.text) };
  }, `${P}later_plot`);
  const byCount = await laterAxis();
  ok(byCount.title === 'Students' && byCount.ends.length > 0 && byCount.ends.every((t) => /not enrolled/.test(t)),
     `each bar names the students not enrolled (${byCount.ends.length} bars)`);
  await setInput(page, `${P}measure`, 'share');
  const byShare = await waitFor(page, (id) => {
    const r = document.getElementById(id);
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return /Share/.test(p?.layout?.xaxis?.title?.text || '');
  }, { timeout: 60000, args: [`${P}later_plot`] });
  ok(byShare, 'the switch redraws the chart as shares of each group');
  const taken = await readReactable(page, `${P}course_table`, { limit: 5 });
  ok(taken.rows?.length > 0 && taken.rows[0].length === 6, `the courses they took are listed, with titles (${taken.rows?.length})`);
  const meters = await page.$$eval(`#${P}course_mix .meter-list dt`, (els) => els.map((el) => el.textContent.trim()));
  ok(meters.length === 2, `two bars say how much was in their own department and upper-division (${meters})`);
  await waitFor(page, plotTraces, { timeout: 300000, args: [`${P}graduates_plot`] });
  const gradParts = await page.evaluate(plotTraces, `${P}graduates_plot`);
  ok(gradParts?.length === 4 && /^150 or more credits/.test(gradParts[3]),
     `each spring's graduates are drawn by credits at the degree (${gradParts})`);
  const pastMethods = await page.evaluate((p) => ['method', 'method_enrolled', 'method_programs', 'method_later', 'method_courses', 'method_graduates']
    .map((id) => document.getElementById(p + id)?.textContent.trim().length || 0), P);
  ok(pastMethods.every((n) => n > 80), `every section of the tab has its method filled (${pastMethods})`);
  const pastInError = await outputsInError(page, P);
  ok(pastInError.length === 0, `no output of the tab in error (${pastInError.join('; ')})`);
  await page.screenshot({ path: '/tmp/cedar-graduation-past.png', fullPage: true });

  // A college run with this tab open reads this tab; the first tab is read
  // for it when it is opened again, with its plan list.
  if (firstCollege) {
    const allPast = num(figures[0]);
    await setInput(page, `${NS}college`, [firstCollege]);
    await runAndWait(page, `${NS}button`, { timeout: 300000 });
    await waitForIdle(page, { timeout: 300000 });
    const scopedPast = await waitFor(page, (p, all) => {
      const el = document.querySelector(`#${p}enrolled_cards .finding-card-headline .stat-num`);
      const status = document.getElementById(`${p}status`)?.innerText.trim() || '';
      const n = el ? Number(el.textContent.replace(/,/g, '')) : null;
      return (n !== null && n < all) || status.length > 0;
    }, { timeout: 300000, args: [P, allPast] });
    ok(scopedPast, `one college reads its own students past 120 (fewer than ${allPast}, or none)`);
    await clickSubTab(page, 'Leaving Without a Degree');
    // The scope bar is the first tab's again once its result for the college
    // is built: wait for that, not for a chart the tab still holds from before.
    const leftChip = (ns) => Number(([...document.querySelectorAll(`#${ns}scope .scope-chip`)]
      .find((c) => c.querySelector('.scope-chip-key')?.textContent.trim() === 'Left without a degree')
      ?.querySelector('.scope-chip-val')?.textContent || '').replace(/[^0-9.]/g, ''));
    const rebuilt = await waitFor(page, new Function('ns', 'all', `const n = (${leftChip})(ns); return n > 0 && n < all;`),
                                  { timeout: 300000, args: [NS, allLeft] });
    await waitBuilt();
    const backLeft = await page.evaluate(leftChip, NS);
    ok(rebuilt, `the first tab, opened again, reads that college (${backLeft} of ${allLeft} left)`);
    const backError = await outputsInError(page, NS);
    ok(backError.length === 0, `and nothing on it is in error (${backError.join('; ')})`);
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
