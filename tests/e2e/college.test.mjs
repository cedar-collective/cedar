// College: one college at a glance, its students apart from its courses
// (R/modules/college.R over build_college_page()), under This Term
// (build_this_term_signals()).
//
// This Term comes first: six cards, Regstats' screens in its order, three a
// row, each in its own colour, with its count and at most three courses; no
// list is open until a card is pressed, a card opens its own screen's list
// under the cards and is marked open, and a second press closes it;
// Worth a Look's four groups, each its count and, where it has courses, its
// chart, every mark in one of the cards' colours, and its list in the closed
// data fold under it; its method filled; the scope bar naming the term and the
// thresholds. Every college at once shows This Term alone, with at least as
// many courses on each card as one college, and asks for one college for the
// rest. A changed threshold is named on the settings' closed line and in the
// scope bar, and carried by a copied link. The Term box offers the terms on
// file by name, newest first, and opens on the term the scope bar names;
// another term picked is the one This Term reads, and a copied link keeps it.
// The Part of term box offers the term's parts by name; a part picked is
// named on the scope bar and in How this is counted, and the cards hold no
// more courses than every part's.
//
// Asserts the page is on the navigation bar beside the Departments menu,
// which holds Dept Dashboard and Dept Trends; it reads nothing until a
// college is picked, and Show College waits for one; the loading notice gives
// a cached and a fresh estimate and names a part only while it is built; once
// run, each topic is a row of its own, and each (majors, coming back,
// students at census, Gen Ed, DFW grades, delivery) has its one figure or
// says why it has none: one card filling the space beside the chart (a count
// topic's lines added together, a rate topic's first line with the count
// behind it, keyed in that line's colour), wording no trend; a chart of the
// college's own lines only, each named with its trend, and a table with a
// tinted column group a line; every link goes to the page its figures come
// from, Coming Back's also to Graduation set to the college; every method
// slot is filled; and a copied link restores the college and runs, naming no
// part, since each is built.
//
//   node tests/e2e/college.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, waitForSelector, runAndWait,
         readBands, bandsFault, outputsInError, readTakeaways, TREND_WORDS, LEGEND_TREND_WORD } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'college-';
// This Term is a section of its own inside the page (thisTermSignalsUI()).
const TT = `${NS}this_term-`;
const LINES = ['majors', 'returning', 'enrollment', 'gen_ed', 'dfw', 'online'];
// A part of the term as a list names it (CEDAR_SECTION_LENGTH_LABELS, and a
// code the institution's file does not hold).
const PART_NAMES = ['Full term', 'First half', 'Second half', 'Intersession', 'Another calendar', 'Not classified'];
// The topics whose lines are rates: their figure is the first line's.
const RATES = ['returning', 'dfw', 'online'];
const LINKS = { majors: 'headcount', returning: 'retention', enrollment: 'enrollment',
                gen_ed: 'gen-ed', dfw: 'dfw-rates', online: 'course-formats' };
const SCREENS = ['Enrollment Bumps', 'Enrollment Dips', 'High Waitlists', 'Saturation', 'Early Drops', 'Late Drops'];
const FAMILIES = ['short', 'moving', 'drops', 'full'];
const LABEL = 'college-load-loading-label';
const PROGRESS = /^Reading .+ \(\d of \d\)…/;

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

const plot = (id) => page.evaluate((el) => {
  const root = document.getElementById(el);
  const p = root?.classList.contains('js-plotly-plot') ? root : root?.querySelector('.js-plotly-plot');
  if (!p || !p.data) return null;
  // A one-point line can carry its values as one value, not a list.
  const list = (v) => [].concat(v == null ? [] : v);
  return { names: p.data.map((t) => t.name), dash: p.data.map((t) => t.line?.dash || ''),
           colors: p.data.map((t) => t.line?.color || t.marker?.color || ''),
           x: p.data.map((t) => list(t.x).map(String)), y: p.data.map((t) => list(t.y).map((v) => (v == null ? null : Number(v)))),
           order: list(p.layout?.xaxis?.categoryarray).map(String),
           hovers: p.data.map((t) => list(t.hovertext || t.text).map(String)) };
}, `${NS}${id}`);
const href = (id) => page.$eval(`#${NS}${id} a`, (a) => a.getAttribute('href')).catch(() => '');
const text = (id) => page.$eval(`#${NS}${id}`, (el) => el.innerText.replace(/\s+/g, ' ').trim()).catch(() => '');
const waitShown = async () => {
  await waitForSelector(page, `#${NS}online_latest .stat-card, #${NS}online_latest .text-note`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
};
// This Term's cards, as drawn.
const readCards = (sel = `#${TT}tt_cards .link-card`) => page.$$eval(sel, (els) => els.map((a) => ({
  tag: a.tagName, opens: a.dataset.cedarTab || '', current: a.getAttribute('aria-current') === 'true',
  box: (({ top, left }) => ({ top: Math.round(top), left: Math.round(left) }))(a.getBoundingClientRect()),
  stripe: getComputedStyle(a).borderLeftColor,
  // How it is drawn: a card's look (no underline, its title greyer than its
  // figure), as Regstats' button cards are.
  look: { underline: getComputedStyle(a).textDecorationLine,
          title: getComputedStyle(a.querySelector('.card-eyebrow')).color,
          figure: getComputedStyle(a.querySelector('.stat-num')).color },
  title: a.querySelector('.card-eyebrow')?.textContent.trim(),
  courses: Number((a.querySelector('.stat-num')?.firstChild?.textContent || '').replace(/,/g, '')),
  top: [...a.querySelectorAll('.stat-list-label')].map((x) => x.textContent.trim()) })));
const waitCards = async () => {
  await waitForSelector(page, `#${TT}tt_cards .link-card`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
};
const setNumber = (id, value) => page.evaluate((el, v) => {
  const input = document.getElementById(el);
  input.value = v;
  window.jQuery(input).trigger('change');
}, id, String(value));
// Every label the loading notice shows from now on.
const recordLabels = () => page.evaluate((id) => {
  window.__collegeLabels = [];
  const el = document.getElementById(id);
  window.__collegeObserver?.disconnect();
  window.__collegeObserver = new MutationObserver(() => window.__collegeLabels.push(el.textContent));
  window.__collegeObserver.observe(el, { childList: true, characterData: true, subtree: true });
}, LABEL);
const labels = () => page.evaluate(() => [...new Set(window.__collegeLabels || [])]);
// A computed rgb() as the #RRGGBB a plotly trace is given.
const hex = (rgb) => '#' + (rgb.match(/\d+/g) || []).slice(0, 3).map((n) => Number(n).toString(16).padStart(2, '0'))
  .join('').toUpperCase();

try {
  await connect(page, { tab: 'college', expect: 'College' });
  await requireIds(page, [`${NS}cp_college`, `${NS}cp_term`, `${NS}cp_part`, `${NS}cp_button`, `${NS}cp_copy_url`, `${NS}cp_level`,
                          `${NS}cp_min_wait`, `${NS}cp_threshold_state`, `${TT}tt_title`, `${TT}tt_cards`, `${TT}tt_guide`,
                          `${TT}tt_short`, `${TT}tt_moving`, `${TT}tt_drops`, `${TT}tt_full`, `${TT}tt_saturation`, `${TT}method_this_term`,
                          `${NS}majors_plot`,
                          `${NS}majors_table`, `${NS}majors_latest`, `${NS}returning_plot`, `${NS}returning_table`,
                          `${NS}enrollment_plot`, `${NS}enrollment_table`, `${NS}gen_ed_plot`, `${NS}gen_ed_table`,
                          `${NS}dfw_plot`, `${NS}dfw_table`,
                          `${NS}online_plot`, `${NS}online_table`]);

  const menu = await page.evaluate(() => {
    const toggle = [...document.querySelectorAll('#main_navbar .dropdown-toggle')].find((el) => /Departments/.test(el.textContent));
    const items = [...(toggle?.parentElement?.querySelectorAll('.dropdown-item') || [])].map((el) => el.dataset.value);
    const top = [...document.querySelectorAll('#main_navbar > li > a.nav-link, #main_navbar .nav-item > a.nav-link')]
      .map((el) => el.dataset.value || el.textContent.trim());
    return { items, top };
  });
  ok(menu.items.join(',') === 'Dept Dashboard,Dept Trends', `the Departments menu holds the two department pages (${menu.items})`);
  ok(menu.top.includes('College'), 'College is on the navigation bar');

  // It opens on every college at once, with nothing pressed: This Term alone.
  await waitForSelector(page, `#${TT}tt_cards .link-card`, { timeout: 300000 });
  await waitFor(page, (id) => /All colleges/.test(document.getElementById(id)?.textContent || ''),
                { timeout: 300000, args: [`${NS}scope`] });
  await waitForIdle(page, { timeout: 300000 });
  const opening = await page.evaluate((ns) => ({
    box: document.getElementById(`${ns}cp_college`).value,
    disabled: document.getElementById(`${ns}cp_button`).disabled,
    tilesHidden: document.getElementById(`${ns}majors_plot`).offsetParent === null,
    prompt: [...document.querySelectorAll('.empty-state')].some((el) => el.offsetParent !== null && /Pick one college/.test(el.textContent)) }), NS);
  ok(opening.box === 'all' && /^College All colleges/i.test(await text('scope')),
     `the page opens on every college, its box holding All colleges (${opening.box})`);
  ok(!opening.disabled, 'Show College is ready to press as the page opens');
  ok(opening.tilesHidden && opening.prompt, `and asks for one college for the rest (${JSON.stringify(opening)})`);

  // A selectize keeps its choices in its own list; the <select> holds only the chosen one.
  const choices = await page.$eval(`#${NS}cp_college`, (el) => Object.keys(el.selectize?.options || {}).filter(Boolean));
  const college = choices.includes('AS') ? 'AS' : choices[0];
  ok(choices.length >= 3, `the colleges are offered (${choices.length})`);
  await page.evaluate((id, v) => document.getElementById(id).selectize.setValue(v), `${NS}cp_college`, college);
  await recordLabels();
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  await waitShown();
  const first = await labels();
  ok(first.length > 0 && first.every((l) => /cached .+; fresh /.test(l)),
     `the loading notice gives a cached and a fresh estimate (${first[0]?.slice(0, 90)})`);
  const parts = first.filter((l) => !/^Reading the college's students and courses/.test(l));
  ok(parts.every((l) => PROGRESS.test(l)), `a part is named as it is built (${parts.map((l) => l.split(' (cached')[0])})`);
  console.log(`     ${parts.length} part(s) built on this run`);

  const scope = await text('scope');
  ok(new RegExp(`\\(${college}\\)`).test(scope), `the scope bar names the college (${scope.slice(0, 80)})`);
  // The scope bar's labels are drawn in capitals.
  ok(/\bTerm (Fall|Spring|Summer) \d{4}/i.test(scope) && /standard thresholds/.test(scope),
     `the scope bar names the term and its thresholds (${(scope.match(/\bTerm (Fall|Spring|Summer).*?thresholds/i) || [''])[0]})`);
  // No reader's "this term" is the page's: the page names the term.
  ok(!/this term/i.test(scope), 'and never says "this term"');

  // The Term box: the terms on file by name, newest first, opening on the
  // term This Term reads.
  const terms = await page.$eval(`#${NS}cp_term`, (el) => ({
    value: el.value,
    options: Object.values(el.selectize?.options || {}).sort((a, b) => a.$order - b.$order)
      .map((o) => ({ value: String(o.value), label: String(o.label) })) }));
  const opened = terms.options.find((o) => o.value === terms.value);
  const codes = terms.options.map((o) => Number(o.value));
  ok(codes.length >= 2 && terms.options.every((o) => /^\d{6}$/.test(o.value) && /^(Fall|Spring|Summer) \d{4}$/.test(o.label)) &&
     codes.every((c, i) => i === 0 || c < codes[i - 1]),
     `the Term box offers the terms on file by name, newest first (${codes.length}: ${terms.options.slice(0, 3).map((o) => o.label)}…)`);
  ok(!!opened && new RegExp(`\\bTerm ${opened.label}`, 'i').test(scope),
     `and opens on the term the section reads (${opened?.label})`);
  // The section is headed by its term.
  const heading = () => page.evaluate((id) => {
    const el = document.getElementById(id);
    return { text: (el?.textContent || '').trim(), tag: el?.closest('h2') ? 'h2' : null };
  }, `${TT}tt_title`);
  const headed = await heading();
  ok(headed.tag === 'h2' && headed.text === opened?.label, `the section's heading is its term (${headed.text})`);
  const other = terms.options.find((o) => o.value !== terms.value);

  // ── This Term ──
  const cards = await readCards();
  ok(cards.map((c) => c.title).join(',') === SCREENS.join(','), `This Term has a card a screen, in Regstats' order (${cards.map((c) => c.title)})`);
  ok(cards.every((c) => c.top.length <= 3 && (c.courses === 0) === (c.top.length === 0)),
     `each card names at most three courses, and none when it has none (${cards.map((c) => `${c.courses}/${c.top.length}`)})`);
  ok(cards.every((c) => c.tag === 'BUTTON' && c.opens === c.title), 'each card is a button that opens its screen\'s list, none a link to Regstats');
  ok(cards.every((c) => c.look.underline === 'none' && c.look.title !== c.look.figure),
     `the cards are drawn as cards, not underlined links (${JSON.stringify(cards[0]?.look)})`);
  const rows = [...new Set(cards.map((c) => c.box.top))];
  ok(rows.length === 2 && rows.every((t) => cards.filter((c) => c.box.top === t).length === 3),
     `six cards, three a row (${cards.map((c) => `${c.box.top}/${c.box.left}`)})`);
  ok(new Set(cards.map((c) => c.stripe)).size === 6, `each card keeps a colour of its own (${cards.map((c) => c.stripe)})`);
  // The lists: none open at first; a card opens its own, the open card is
  // marked, and a second click closes it.
  // The open list's column headings, and the values under College and Part of term.
  const listColumns = () => page.evaluate((ns) => {
    const list = [...document.querySelectorAll(`#${ns}tt_lists .screen-list`)].find((el) => el.offsetParent !== null);
    const heads = [...list.querySelectorAll('.rt-thead .rt-th')].map((h) => h.textContent.trim());
    const under = (name) => {
      const at = heads.indexOf(name);
      return at < 0 ? [] : [...new Set([...list.querySelectorAll('.rt-tbody .rt-tr:not(.rt-tr-pad)')]
        .map((r) => r.querySelectorAll('.rt-td')[at]?.textContent.trim()))];
    };
    return { heads, colleges: under('College'), parts: under('Part of term') };
  }, TT);
  const openList = () => page.evaluate((ns) => {
    const shown = [...document.querySelectorAll(`#${ns}tt_lists .screen-list`)].filter((el) => el.offsetParent !== null);
    return shown.map((el) => ({ title: el.querySelector('.cedar-dashboard-subsection-title')?.textContent.trim() || '',
                                info: el.querySelector('.rt-page-info')?.textContent || '',
                                rows: el.querySelectorAll('.rt-tbody .rt-tr:not(.rt-tr-pad)').length }));
  }, TT);
  ok((await openList()).length === 0 && cards.every((c) => !c.current), 'no list is open until a card is pressed');
  const listed = cards.find((c) => c.courses > 0);
  if (listed) {
    const press = (title) => page.evaluate((ns, t) => [...document.querySelectorAll(`#${ns}tt_cards .link-card`)]
      .find((a) => a.querySelector('.card-eyebrow')?.textContent.trim() === t).click(), TT, title);
    await press(listed.title);
    await waitFor(page, (ns) => [...document.querySelectorAll(`#${ns}tt_lists .screen-list .rt-tbody .rt-tr`)]
      .some((tr) => tr.offsetParent !== null), { timeout: 60000, args: [TT] });
    const shown = await openList();
    const of = Number(((shown[0]?.info || '').match(/of ([\d,]+)/) || [0, String(shown[0]?.rows || 0)])[1].replace(/,/g, ''));
    ok(shown.length === 1 && shown[0].title.includes(listed.title) && of >= listed.courses,
       `${listed.title}'s card opens its list, a row a course or more (${shown[0]?.title}: ${of} rows for ${listed.courses} courses)`);
    ok((await readCards()).filter((c) => c.current).map((c) => c.title).join() === listed.title, 'and its card is marked open');
    // The list names where a row sits and repeats nothing the page has said:
    // the term is the section's heading and the college is the one picked.
    const one = await listColumns();
    ok(!one.heads.includes('Term') && !one.heads.includes('College') && !one.heads.includes('PoT'),
       `under one college the list repeats neither the term nor the college (${one.heads.join(' | ')})`);
    ok(one.heads.includes('Part of term') && one.parts.length > 0 && one.parts.every((p) => PART_NAMES.includes(p)),
       `and names each row's part of term (${one.parts.join(', ')})`);
    await press(listed.title);
    await waitFor(page, (ns) => ![...document.querySelectorAll(`#${ns}tt_lists .screen-list`)].some((el) => el.offsetParent !== null),
                  { timeout: 15000, args: [TT] });
    ok((await openList()).length === 0 && (await readCards()).every((c) => !c.current), 'a second press closes it');
  }
  const order = await page.evaluate((ns, tt) => {
    const top = (id) => document.getElementById(id).getBoundingClientRect().top;
    return top(`${tt}tt_cards`) < top(`${ns}majors_plot`);
  }, NS, TT);
  ok(order, 'This Term comes before the college\'s students and courses');
  // Each card's colour, as its stripe is drawn.
  const cardColors = await page.evaluate((ns) => [...document.querySelectorAll(`#${ns}tt_cards [data-screen]`)]
    .map((c) => getComputedStyle(c).getPropertyValue('--card-stripe').trim().toUpperCase()), TT);
  ok(cardColors.length === 6 && cardColors.every((c) => /^#[0-9A-F]{6}$/.test(c)), `each card has its colour (${cardColors})`);
  // One college has nothing to set beside itself; every college at once does.
  const isAll = (await page.$eval(`#${NS}cp_college`, (el) => el.value)) === 'all';
  const beside = await page.evaluate((id) => document.getElementById(id)?.innerText.trim() || '', `${TT}tt_colleges`);
  ok(isAll === /college by college/i.test(beside), `the colleges side by side show under every college alone (${isAll}: ${beside.slice(0, 80)})`);
  const standing = await text('this_term-tt_saturation');
  const nStanding = Number(((standing.match(/([\d,]+) courses? near full/) || [])[1] || 'NaN').replace(/,/g, ''));
  ok(Number.isFinite(nStanding), `Saturation says how many courses it holds (${standing.slice(0, 90)})`);
  if (nStanding > 0) {
    await waitFor(page, (id) => !!document.querySelector(`#${id} .main-svg`), { timeout: 60000, args: [`${TT}tt_plot_saturation`] });
    const marks = await page.evaluate((id) => {
      const el = document.getElementById(id);
      const gd = el.classList.contains('js-plotly-plot') ? el : el.querySelector('.js-plotly-plot');
      return gd.data.reduce((n, t) => n + [].concat(t.x).length, 0);
    }, `${TT}tt_plot_saturation`);
    ok(marks === nStanding, `and draws each of them (${marks} marks, ${nStanding} courses)`);
  }
  for (const f of FAMILIES) {
    const said = await text(`this_term-tt_${f}`);
    const n = Number(((said.match(/([\d,]+) courses? /) || [])[1] || 'NaN').replace(/,/g, ''));
    ok(Number.isFinite(n), `Worth a Look's ${f} group says how many courses it holds (${said.slice(0, 80)})`);
    if (n > 0) {
      await waitFor(page, (id) => {
        const el = document.getElementById(id);
        return !!el && (el.classList.contains('js-plotly-plot') || !!el.querySelector('.js-plotly-plot') ||
                        /No course in this group/.test(el.textContent || ''));
      }, { timeout: 60000, args: [`${TT}tt_plot_${f}`] });
      const drawn = await page.evaluate((id) => {
        const el = document.getElementById(id);
        const gd = el?.classList.contains('js-plotly-plot') ? el : el?.querySelector('.js-plotly-plot');
        return { plot: !!gd, why: /No course in this group/.test(el?.textContent || ''),
                 colors: gd ? gd.data.map((t) => String(t.marker?.color || '').toUpperCase()) : [] };
      }, `${TT}tt_plot_${f}`);
      ok(drawn.plot || drawn.why, `Worth a Look's ${f} group draws its chart, or says why not`);
      if (drawn.plot) {
        ok(drawn.colors.length > 0 && drawn.colors.every((c) => cardColors.includes(c)),
           `Worth a Look's ${f} marks are in the cards' colours (${drawn.colors})`);
      }
      const fold = await page.evaluate((id) => {
        const d = document.getElementById(id).closest('details');
        return d ? { open: d.open, data: d.classList.contains('cedar-fold-data') } : null;
      }, `${TT}tt_table_${f}`);
      ok(fold?.data && !fold.open, `Worth a Look's ${f} list is in the closed data fold under its chart`);
      await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${TT}tt_table_${f}`);
      await waitForSelector(page, `#${TT}tt_table_${f} .rt-tbody .rt-tr`, { timeout: 60000 });
    }
  }
  // The guide is in a closed fold, so its words are read, not its drawn text.
  ok((await page.evaluate((id) => document.getElementById(id)?.textContent.trim().length || 0, `${TT}tt_guide`)) > 200,
     'how to read the charts is written');
  ok((await page.evaluate((id) => document.getElementById(id)?.textContent.trim().length || 0, `${TT}method_this_term`)) > 400,
     'This Term\'s method is filled');
  const fold = await page.evaluate((id) => {
    const d = document.getElementById(id).closest('details');
    return { open: d.open, state: document.getElementById(id).textContent.trim() };
  }, `${NS}cp_threshold_state`);
  ok(!fold.open && fold.state === 'standard values', `the levels and thresholds are closed, on the standard values (${fold.state})`);

  let drawn = 0;
  for (const part of LINES) {
    const cards = await readTakeaways(page, `${NS}${part}_latest`, `${NS}${part}_plot`);
    const why = await text(`${part}_latest`);
    ok(cards.length === 1 || (cards.length === 0 && /no line|no figure|No student|no student|No term|None of/.test(why)),
       `${part}: its one figure, or why it has none (${why.slice(0, 70)})`);
    if (cards.length === 0) continue;
    drawn += 1;
    const lines = await plot(`${part}_plot`);
    ok(lines && lines.names.length >= 1, `${part}: its lines are drawn (${lines?.names})`);
    ok(lines && lines.names.every((n) => !LEGEND_TREND_WORD.test(n)), `${part}: each line is named, with no trend word (${lines?.names})`);
    ok(lines && !lines.dash.includes('dot') && !lines.names.some((n) => /university/i.test(n)),
       `${part}: the college's own lines only, no other set beside them`);
    // The table is in the data fold under the chart: open it to read.
    await page.evaluate((id) => { document.getElementById(id).closest('details').open = true; }, `${NS}${part}_table`);
    await waitForSelector(page, `#${NS}${part}_table .rt-tbody .rt-tr`, { timeout: 60000 });
    const bands = await readBands(page, `${NS}${part}_table`);
    ok(bandsFault(bands) === '' && bands?.groups.length === lines.names.length,
       `${part}: a tinted column group a line (${bands?.groups.map((g) => g.name)})`);

    // The one figure. A rate topic's is its first line's latest term, with
    // the count behind it keyed in that line's colour; a count topic's is its
    // lines added together in the latest term any of them has.
    const card = cards[0];
    const known = (ys) => ys.filter((v) => v != null);
    if (RATES.includes(part)) {
      const last = known(lines.y[0]).pop();
      ok(/%$/.test(card.figure) && Math.abs(parseFloat(card.figure) - last) <= 0.051,
         `${part}: the figure is its first line's latest rate (${card.figure}, ${card.reading}; the line ends at ${last?.toFixed(2)})`);
      ok(card.parts.length === 1 && /^of [\d,]+ \S/.test(card.parts[0].label) &&
         hex(card.parts[0].color) === String(lines.colors[0]).toUpperCase(),
         `${part}: with the count behind it, keyed in that line's colour (${card.parts.map((x) => `${x.value} ${x.label} ${hex(x.color)}`)})`);
    } else {
      const at = Math.max(...lines.x.map((xs) => lines.order.indexOf(xs[xs.length - 1])));
      const inTerm = lines.x.map((xs, i) => lines.y[i][xs.indexOf(lines.order[at])]).filter((v) => v != null);
      const total = inTerm.reduce((a, b) => a + b, 0);
      ok(Number(card.figure.replace(/,/g, '')) === total,
         `${part}: the figure is its lines added together in their latest term (${card.figure}, ${card.reading}; ${inTerm})`);
      ok(card.parts.length === 0 || card.parts.length === inTerm.length,
         `${part}: its parts are its lines, where they are few (${card.parts.map((x) => `${x.value} ${x.label}`)})`);
    }
    ok(/^(Fall|Spring|Summer) \d{4}$/.test(card.term) && !TREND_WORDS.test(card.text),
       `${part}: the card names its term and words no trend (${card.text.replace(/\s+/g, ' ')})`);
    ok(Math.abs(card.height - card.beside) <= 4,
       `${part}: the card fills the space beside its chart (${Math.round(card.height)} / ${Math.round(card.beside)})`);

    // The card stands beside the chart, the topic the full width.
    // A DOMRect's fields are getters, which do not cross back from the page:
    // copy the numbers out.
    const place = await page.evaluate((ns, pt) => {
      const box = (el) => { const b = el.getBoundingClientRect(); return { left: b.left, right: b.right, top: b.top, width: b.width }; };
      const plotEl = document.getElementById(`${ns}${pt}_plot`);
      return { tile: box(plotEl.closest('.college-glance-tile')), glance: box(plotEl.closest('.college-glance')) };
    }, NS, part);
    ok(card.right <= card.plotLeft + 1 && Math.abs(card.top - card.plotTop) < 40,
       `${part}: its card stands beside its chart (card ends at ${Math.round(card.right)}, chart starts at ${Math.round(card.plotLeft)})`);
    ok(place.tile.width >= place.glance.width - 2,
       `${part}: the topic is the full width (${Math.round(place.tile.width)} of ${Math.round(place.glance.width)})`);
  }
  ok(drawn >= 3, `most parts are drawn for ${college} (${drawn} of ${LINES.length})`);

  // Coming back is a line a semester, the 2nd read in the springs and the
  // others in the falls.
  const semesters = await plot('returning_plot');
  if (semesters) {
    const named = semesters.names;
    ok(named.every((n) => /^(1st|2nd|3rd|5th) semester$/.test(n)), `coming back is a line a semester (${named})`);
    const seasons = semesters.hovers.map((h) => [...new Set(h.map((x) => (x.match(/(Fall|Spring|Summer) \d{4}/) || [])[1]))]);
    ok(named.every((n, i) => seasons[i].length === 1 && seasons[i][0] === (n === '2nd semester' ? 'Spring' : 'Fall')),
       `the 2nd semester is read in the springs and the others in the falls (${seasons.map((x) => x.join('/'))})`);
  }

  for (const [part, slug] of Object.entries(LINKS)) {
    const link = await href(`${part}_link`);
    ok(new RegExp(`tab=${slug}(&|$)`).test(link), `${part} links to its page (${link.slice(0, 70)})`);
  }
  const returning = await page.$$eval(`#${NS}returning_link a`, (els) => els.map((a) => a.getAttribute('href')));
  ok(returning.some((h) => /tab=graduation(&|$)/.test(h) && new RegExp(`college=${college}`).test(h)),
     `coming back also links to Graduation set to the college (${returning.length} links)`);
  ok(returning.some((h) => /tab=retention(&|$)/.test(h) && new RegExp(`college=${college}`).test(h)),
     'coming back links to Retention set to the college');
  ok(new RegExp(`college=${college}`).test(await href('gen_ed_link')), 'the Gen Ed courses link to Gen Ed set to the college');
  ok(new RegExp(`college=${college}`).test(await href('dfw_link')), 'the DFW rate links to DFW Rates set to the college');
  ok(new RegExp(`college=${college}`).test(await href('online_link')), 'the formats link to Course Formats set to the college');

  const methods = await page.evaluate((ns) => ['majors', 'returning', 'enrollment', 'gen_ed', 'dfw', 'online']
    .map((m) => document.getElementById(`${ns}method_${m}`)?.textContent.trim().length || 0), NS);
  ok(methods.every((n) => n > 80), `every part's method is filled (${methods})`);

  await page.screenshot({ path: '/tmp/cedar-college.png', fullPage: true });

  // ── Every college at once: This Term alone ──
  await page.evaluate((id, v) => document.getElementById(id).selectize.setValue(v), `${NS}cp_college`, 'all');
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  await waitForSelector(page, `#${TT}tt_cards .link-card`, { timeout: 300000 });
  await waitFor(page, (id) => /All colleges/.test(document.getElementById(id)?.textContent || ''),
                { timeout: 300000, args: [`${NS}scope`] });
  await waitForIdle(page, { timeout: 300000 });
  const every = await readCards();
  const across = every.find((c) => c.courses > 0);
  if (across) {
    await page.evaluate((ns, t) => [...document.querySelectorAll(`#${ns}tt_cards .link-card`)]
      .find((a) => a.querySelector('.card-eyebrow')?.textContent.trim() === t).click(), TT, across.title);
    await waitFor(page, (ns) => [...document.querySelectorAll(`#${ns}tt_lists .screen-list .rt-tbody .rt-tr`)]
      .some((tr) => tr.offsetParent !== null), { timeout: 60000, args: [TT] });
    // A list drawn for the last scope is redrawn once it is shown: read it
    // when the server is quiet, not the moment its old rows appear.
    await waitForIdle(page, { timeout: 60000 });
    const all = await listColumns();
    ok(!all.heads.includes('Term') && all.heads.includes('College'),
       `across every college the list has a College column and no Term column (${all.heads.join(' | ')})`);
    ok(all.colleges.length > 0 && all.colleges.every((c) => !/^[A-Z]{2,3}$/.test(c)),
       `and names each row's college, never its code (${all.colleges.slice(0, 4).join(', ')})`);
    await page.evaluate((ns, t) => [...document.querySelectorAll(`#${ns}tt_cards .link-card`)]
      .find((a) => a.querySelector('.card-eyebrow')?.textContent.trim() === t).click(), TT, across.title);
    await waitFor(page, (ns) => ![...document.querySelectorAll(`#${ns}tt_lists .screen-list`)].some((el) => el.offsetParent !== null),
                  { timeout: 15000, args: [TT] });
  }
  ok(every.length === cards.length && every.every((c, i) => c.courses >= cards[i].courses),
     `every college's cards hold at least the college's courses (${every.map((c) => c.courses)} against ${cards.map((c) => c.courses)})`);
  const alone = await page.evaluate((ns) => ({
    hidden: document.getElementById(`${ns}majors_plot`).offsetParent === null,
    prompt: [...document.querySelectorAll('.empty-state')].some((el) => el.offsetParent !== null && /Pick one college/.test(el.textContent)) }), NS);
  ok(alone.hidden && alone.prompt, `every college shows This Term alone, and asks for one college for the rest (${JSON.stringify(alone)})`);
  ok(/^College All colleges/i.test(await text('scope')), 'the scope bar says every college');

  // ── Another term ──
  const termShown = (label) => waitFor(page, (id, l) => new RegExp(`\\bTerm ${l}`, 'i')
    .test((document.getElementById(id)?.innerText || '').replace(/\s+/g, ' ')), { timeout: 300000, args: [`${NS}scope`, label] });
  await page.evaluate((id, v) => document.getElementById(id).selectize.setValue(v), `${NS}cp_term`, other.value);
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  ok(await termShown(other.label), `another term picked is the term the section reads (${other.label})`);
  await waitForIdle(page, { timeout: 300000 });
  ok((await heading()).text === other.label, `and the section is headed by it (${(await heading()).text})`);
  ok((await readCards()).map((c) => c.title).join(',') === SCREENS.join(','), 'and its cards are drawn for it');
  // Back to the term it opens on, for the runs below.
  await page.evaluate((id, v) => document.getElementById(id).selectize.setValue(v), `${NS}cp_term`, terms.value);

  // ── A part of the term ──
  const termParts = await page.$eval(`#${NS}cp_part`, (el) => Object.values(el.selectize?.options || {})
    .sort((a, b) => a.$order - b.$order).map((o) => ({ value: o.value, label: o.label })));
  ok(termParts.length > 0 && termParts.every((o) => !/^[0-9A-Z]{1,4}$/.test(o.label)) && termParts[0].value === 'full',
     `Part of term offers the term's parts by name, the full term first (${termParts.map((o) => o.label).join(', ')})`);
  ok(!/ only,/.test(await text('scope')), 'with no part picked the scope bar names none');
  const half = termParts.find((o) => o.value === 'second_half') || termParts[termParts.length - 1];
  await page.evaluate((id, v) => document.getElementById(id).selectize.setValue([v]), `${NS}cp_part`, half.value);
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  const partShown = await waitFor(page, (id, l) => (document.getElementById(id)?.innerText || '').replace(/\s+/g, ' ')
    .toLowerCase().includes(`${l} only`), { timeout: 300000, args: [`${NS}scope`, half.label.toLowerCase()] });
  ok(partShown, `a part picked is named on the scope bar (${half.label.toLowerCase()} only)`);
  await waitForIdle(page, { timeout: 300000 });
  const kept = await readCards();
  const sum = (list) => list.reduce((n, c) => n + c.courses, 0);
  ok(kept.map((c) => c.title).join(',') === SCREENS.join(',') && sum(kept) <= sum(every),
     `and its cards hold that part's courses alone (${kept.map((c) => c.courses)} against ${every.map((c) => c.courses)})`);
  const partNote = await page.$eval(`#${TT}method_this_term`, (el) => el.textContent.replace(/\s+/g, ' ')).catch(() => '');
  ok(partNote.toLowerCase().includes(`(${half.label.toLowerCase()} only)`), 'and How this is counted says which part was read');
  // Every part again, for the runs below.
  await page.evaluate((id) => document.getElementById(id).selectize.setValue([]), `${NS}cp_part`);

  // ── A changed threshold ──
  const waitsBefore = every.find((c) => c.title === 'High Waitlists').courses;
  await setNumber(`${NS}cp_min_wait`, 1);
  const changed = await waitFor(page, (id) => /changed: Min Waiting 1 \(standard \d+\)/.test(document.getElementById(id)?.textContent || ''),
                                { timeout: 15000, args: [`${NS}cp_threshold_state`] });
  ok(changed, 'a changed threshold is named on the settings\' closed line');
  await runAndWait(page, `${NS}cp_button`, { timeout: 300000 });
  await waitFor(page, (id) => /changed thresholds/.test(document.getElementById(id)?.textContent || ''),
                { timeout: 300000, args: [`${NS}scope`] });
  await waitForIdle(page, { timeout: 300000 });
  const lowered = await readCards();
  ok(lowered.find((c) => c.title === 'High Waitlists').courses >= waitsBefore,
     `with fewer waiting needed, as many courses or more are on High Waitlists (${waitsBefore} -> ${lowered.find((c) => c.title === 'High Waitlists').courses})`);

  await connect(page, { tab: 'college', search: `tab=college&autorun=true&college=${college}`, expect: 'College' });
  await recordLabels();
  const restored = await waitFor(page, (id, v) => document.getElementById(id)?.value === v,
                                 { timeout: 60000, args: [`${NS}cp_college`, college] });
  ok(restored, 'a link restores the college');
  if (restored) {
    await waitShown();
    ok(!!(await page.$(`#${NS}majors_latest .stat-card, #${NS}majors_latest .text-note`)), 'and runs it');
    const again = (await labels()).filter((l) => PROGRESS.test(l));
    ok(again.length === 0, `a college already built names no part (${again.map((l) => l.split(' (cached')[0])})`);
  }

  // A copied link carries a changed threshold and the term.
  await connect(page, { tab: 'college', search: `tab=college&autorun=true&college=${college}&term=${other.value}&min_wait=1`,
                        expect: 'College' });
  const carried = await waitFor(page, (id) => /changed thresholds/.test(document.getElementById(id)?.textContent || ''),
                                { timeout: 300000, args: [`${NS}scope`] });
  ok(carried, 'a link with a changed threshold restores and runs it');
  await waitForIdle(page, { timeout: 300000 });
  const linkedTerm = await page.$eval(`#${NS}cp_term`, (el) => el.value);
  ok(linkedTerm === other.value && new RegExp(`\\bTerm ${other.label}`, 'i').test(await text('scope')),
     `and with a term restores it and reads it (${other.label}; the box holds ${linkedTerm})`);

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
