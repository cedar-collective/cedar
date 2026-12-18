// Course Dynamics > Downstream > Prepared for It (Course Sequence in code):
// reconstructed matching covariates, and How Close Can We Get: the groups
// matched step by step, each step's kept students and rates; then the same
// comparison set against students on a second try at the later course.
//
// build_comparison() used to match treatment and control on `inst_gpa` and the
// `*_credits_earned/attempted` columns. Those are stamped as of the data pull
// and repeat a student's final totals on every historical row — identical across
// a student's whole history for 67.8% of students with 5+ terms — so matching on
// them means matching on where each student ended up, which for an outcome
// measured after the covariate term is partly the outcome itself.
//
// They are now rebuilt at each student's covariate term. This asserts the new
// covariates reach the page and the banned ones do not.
//
//   node tests/e2e/course-impact-covariates.test.mjs

// These are asserted ABSENT from the page, so they are not selectors:
// check-ids-ignore: inst_gpa, overall_credits_earned, inst_credits_attempted
// The sequence view's own picker and the later-course run button, gone since
// the shared choice; asserted absent:
// check-ids-ignore: cr_impact_seq_course_y, cr_later-run

// The pickers' ids are built per slot (paste0("course_y_", slot), later-course.R):
// check-ids-ignore: cr_later-course_y_next, cr_later-course_y_seq

import { launch, connect, setInput, runAndWait, openSubTab,
         waitFor, waitForIdle, requireIds, waitForSelector, LEGEND_TREND_WORD } from './lib.mjs';

const COURSE_X = process.env.CEDAR_COURSE_X || 'HIST 1110';
const COURSE_Y = process.env.CEDAR_COURSE_Y || 'HIST 1120';
const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

try {
  await connect(page, { tab: 'course-dynamics' });

  await requireIds(page, ['cr_campus', 'cr_course', 'cr_generate_button']);
  await setInput(page, 'cr_campus', ['ABQ', 'EA']);
  await setInput(page, 'cr_course', COURSE_X);
  await runAndWait(page, 'cr_generate_button');
  console.log(`course loaded: ${COURSE_X}`);

  // ── Downstream > Prepared for It ─────────────────────────────────────────
  // openSubTab waits for the pane to be visible and for its outputs to settle:
  // innerText on a still-hidden pane returns '' — indistinguishable from a
  // tab that rendered nothing. The later-course choice is the one Next
  // Courses shares; the subtab runs on it when opened.
  await openSubTab(page, 'Downstream', { timeout: 300000 });
  await openSubTab(page, 'Next Courses', { timeout: 300000 });
  await waitForSelector(page, '#cr_later-picker_next .selectize-control', { timeout: 120000, nonEmpty: false });
  await requireIds(page, ['cr_later-course_y_next', 'cr_impact_seq_update', 'cr_impact_seq_min_n']);
  ok(!(await page.evaluate(() => [...document.querySelectorAll('.nav-link')].some((a) => a.textContent.trim() === 'Prepared for It'))),
     'the comparison is a section of Next Courses, not a subtab of its own');
  ok(!(await page.evaluate(() => !!document.getElementById('cr_later-course_y_seq'))),
     'and the tab has one later-course picker');
  ok(!(await page.evaluate(() => !!document.getElementById('cr_impact_seq_course_y'))),
     'the comparison has no picker of its own');
  ok(!(await page.evaluate(() => !!document.getElementById('cr_later-run'))),
     'and no Show Results button: it runs when the subtab opens');

  await setInput(page, 'cr_later-course_y_next', [COURSE_Y]);
  await waitForSelector(page, '#cr_impact_sequence_results .compare-bars', { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });

  // textContent, not innerText: the counting notes and the per-term table
  // sit in collapsed panels, and innerText leaves collapsed content out.
  const body = await page.evaluate(() =>
    document.getElementById('cr_impact_sequence_ui').textContent);

  const definition = await page.evaluate(() => {
    const note = document.querySelector(
      '#cr_impact_sequence_ui [data-definition-id="course-sequence"]'
    );
    return note ? {
      version: note.getAttribute('data-definition-version'),
      text: note.innerText
    } : null;
  });

  ok(definition?.version === '3.1.0',
     `Course Sequence uses definition 3.1.0 (${definition?.version})`);
  // The answer is drawn: both groups' DFW rates as bars, each with its rate
  // and its counts. The sentence that used to say the two rates went on
  // 2026-11-30 (no sentence reads a chart; ISSUES I111); the one under the
  // bars says how alike the groups were beforehand.
  // The lead section's bars: How Close Can We Get draws a pair of its own.
  const LEAD = '#cr_impact_sequence_results .cedar-dashboard-subsection';
  ok(await page.evaluate((sel) => document.querySelector(sel).querySelectorAll('.compare-bars .meter-bar').length === 2, LEAD),
     'the two rates are drawn as a pair of bars');
  const figures = await page.evaluate((sel) => [...document.querySelector(sel).querySelectorAll('.compare-bars .meter-list-figure')]
    .map((el) => el.textContent.trim()), LEAD);
  ok(figures.length === 2 && figures.every((t) => /^\d+\.\d% \(\d[\d,]* of \d[\d,]*\)$/.test(t)),
     `each bar gives its group's rate and its counts (${figures.length} figures)`);
  ok(/things measured|measured beforehand|known about the students beforehand/i.test(body),
     'the sentence under the bars carries the balance verdict');
  // Downstream's order: the answer, Over Time, the breakdowns, How Far to Trust It.
  const order = ['First, Against Not', 'How Close Can We Get', 'Over Time', 'Who Is in the Comparison Group',
                 'How Far to Trust It']
    .map((h) => body.indexOf(h));
  ok(order.every((i) => i >= 0) && order.every((i, k) => k === 0 || i > order[k - 1]),
     `the sections run in Downstream's order (${order.join(', ')})`);
  // How Close Can We Get: the groups matched step by step, the first step
  // the two groups as they are (the bars' rates), each step keeping no more
  // of the first group than the one before, and each measure at each step
  // behind a fold.
  const ladder = await page.evaluate(() => {
    const sec = [...document.querySelectorAll('#cr_impact_sequence_results .cedar-dashboard-subsection')]
      .find((el) => /How Close Can We Get/.test(el.querySelector('h1,h2,h3,h4,h5,h6')?.textContent || ''));
    if (!sec) return null;
    const table = sec.querySelector('.reactable');
    const rows = [...table.querySelectorAll('.rt-tbody .rt-tr')].map((r) => [...r.querySelectorAll('.rt-td')].map((c) => c.innerText.trim()));
    return { rows, folds: [...sec.querySelectorAll('details.cedar-info-panel summary')].map((d) => d.innerText.trim()),
             card: !!sec.querySelector('.finding-card'), note: sec.querySelector('.text-note')?.innerText || '' };
  });
  ok(ladder && ladder.rows.length >= 4 && ladder.rows[0][0].startsWith('As they are') &&
     /^Same high-school GPA/.test(ladder.rows[1][0]),
     `How Close Can We Get lists the steps of matching, as they are first (${ladder?.rows.map((r) => r[0]).join(' | ')})`);
  const kept = (ladder?.rows || []).map((r) => (r[1].match(/^([\d,]+) of ([\d,]+)$/) || []).slice(1).map((v) => Number(v.replace(/,/g, ''))));
  ok(kept.length > 0 && kept.every((k) => k.length === 2 && k[0] <= k[1]) &&
     kept.every((k, i) => i === 0 || k[0] <= kept[i - 1][0]) && kept[0][0] === kept[0][1],
     `each step keeps no more of the first group than the one before, all of it as they are (${kept.map((k) => k.join('/')).join(', ')})`);
  ok(ladder && ladder.rows[0][2] === figures[0].split(' ')[0] && ladder.rows[0][3] === figures[1].split(' ')[0],
     `the first step's two rates are the bars' (${ladder?.rows[0].slice(2, 4)}; ${figures.map((f) => f.split(' ')[0])})`);
  ok(ladder && ladder.rows.filter((r) => /\(closest\)$/.test(r[0])).length <= 1 &&
     /closest match|no matched reading|No reading/.test(ladder.note),
     `one step at most is the closest, and the section says which (${ladder?.note.slice(0, 100)})`);
  ok(ladder && ladder.folds.some((f) => /Each measure at each step/.test(f)),
     'each measure at each step is behind a fold');
  ok(/By High-School GPA and Credits/.test(body) && /Credits entering/.test(body),
     'the cells are shown by high-school GPA band and credits entering');

  // Over Time is one row per term, of the ticked term types: never a calendar
  // year, which mixes a Fall's students with a Spring's. The table is in a
  // collapsed panel: Shiny renders it once the panel opens.
  await page.evaluate(() => {
    document.querySelectorAll('#cr_impact_sequence_results details.cedar-info-panel').forEach((d) => { d.open = true; });
  });
  await waitForSelector(page, '#cr_impact_sequence_over_time .rt-table', { timeout: 60000 });
  const overTime = await page.evaluate(() => ({
    ticked: [...document.querySelectorAll('#cr_impact_seq_term_type input:checked')].map((i) => i.value),
    terms: [...document.querySelectorAll('#cr_impact_sequence_over_time .rt-tbody .rt-tr')]
      .map((r) => r.querySelector('.rt-td')?.innerText.trim()),
  }));
  ok(overTime.ticked.length === 1, `Over Time opens on one term type (${overTime.ticked.join(', ')})`);
  ok(overTime.terms.length > 0 &&
     overTime.terms.every((t) => t.toLowerCase().startsWith(overTime.ticked[0])),
     `every Over Time row is a ${overTime.ticked[0]} term (${overTime.terms.join(', ')})`);
  ok(await page.evaluate(() => !!document.querySelector('#cr_impact_sequence_trend_plot .main-svg')),
     'Over Time draws the two rates');
  const legend = await page.evaluate(() => {
    const r = document.getElementById('cr_impact_sequence_trend_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return (p?.data || []).map((d) => d.name);
  });
  ok(legend.length > 0 && legend.every((n) => !LEGEND_TREND_WORD.test(n)),
     `each line is named for its group, with no trend word, and no sentence reads the chart (${legend.join(' | ')})`);

  // One balance table: a row per measured characteristic, the bands defined.
  ok(/under 0\.10 is a small difference/i.test(body) && /from 0\.10 to 0\.25 is worth checking/i.test(body) &&
     /above 0\.25 is large/i.test(body),
     'the page defines the three observed-difference bands');
  ok(!/Groups appear well-balanced/i.test(body),
     'the old all-values-at-or-below-0.25 success claim is absent');
  ok(!/Group Profile/.test(body), 'the group profile is part of the balance table, not a second table');

  // ── The new covariates are present ────────────────────────────────────────
  ok(/GPA entering/i.test(body), 'the balance table lists the reconstructed GPA entering');
  ok(/credits entering/i.test(body), 'the balance table lists a reconstructed credit covariate');

  // ── Institution GPA: shown, but only as description ───────────────────────
  // It is the best-covered summary of overall academic strength, so it belongs
  // in the table. It is measured at the data pull — after the outcome — so it
  // is a described row with no difference, never a balanced covariate.
  ok(/Current UNM GPA/i.test(body),
     'the balance table shows the registrar current UNM GPA alongside the rebuilt one');
  ok(/so for information only/i.test(body),
     'the page says plainly that the current GPA is description, not balance evidence');

  // ── The raw frozen field names are gone ───────────────────────────────────
  // These are the exact strings the old build put on the page.
  for (const banned of ['inst_gpa', 'overall_credits_earned',
                        'inst_credits_attempted']) {
    ok(!body.includes(banned), `"${banned}" no longer appears on the page`);
  }

  // The disclosure has to say the figures are reconstructed and why — otherwise a
  // reader assumes the registrar's own cumulative fields are behind them.
  ok(/entering/i.test(body) && /up to the term before the course that put them in their group/i.test(body),
     'the page explains that the matched covariates are rebuilt from the class list');
  ok(/Measured after both courses/i.test(body),
     'and dates the registrar figure to the pull, not to the comparison term');

  // ── Set against a second try ──────────────────────────────────────────────
  // The switch reruns the comparison with the later course's students on a
  // second try after one that did not pass. Few take a course again, so a
  // pair may have too few to compare: then the page says which group fell
  // short and what to change, never that no later course was chosen.
  await requireIds(page, ['cr_impact_seq_compare']);
  const RESULTS = '#cr_impact_sequence_results';
  // The radio clicked itself, as lib.mjs's click() does: a click at its place
  // on the screen lands on the sticky header when the radio is scrolled to the
  // top of the window.
  const pick = (value) => page.evaluate((v) => {
    document.querySelector(`#cr_impact_seq_compare input[value="${v}"]`).click();
  }, value);
  const barLabels = () => page.evaluate((sel) => [...(document.querySelector(sel)?.querySelectorAll('.compare-bars dt') || [])]
    .map((el) => el.textContent.trim()), LEAD);
  const secondTry = async () => {
    await pick('second_try');
    ok(await waitFor(page, (sel) => {
      const root = document.querySelector(sel);
      return !!root && (!!root.querySelector('.segment-bar') || /a second time after a first try/.test(root.textContent));
    }, { timeout: 300000, args: [RESULTS] }), 'the second-try comparison answers');
    await waitForIdle(page, { timeout: 300000 });
    return page.evaluate((sel) => {
      const root = document.querySelector(sel);
      const section = [...root.querySelectorAll('.cedar-dashboard-subsection')]
        .find((el) => /Who Took It Again/.test(el.querySelector('h1,h2,h3,h4,h5,h6')?.textContent || ''));
      return {
        drawn: !!root.querySelector('.segment-bar'),
        // textContent: innerText carries the headings' text-transform.
        text: root.textContent,
        parts: section ? [...section.querySelectorAll('.segment-legend li')].map((li) => li.innerText.replace(/\s+/g, ' ').trim()) : [],
      };
    }, RESULTS);
  };
  const short = await secondTry();
  if (!short.drawn) {
    ok(/fewer than the \d+ students each group needs/.test(short.text) && /Min students per group/.test(short.text) &&
       !/Choose a later course/.test(short.text),
       `too few on a second try at ${COURSE_Y} is said on the page, with what to change`);
  }
  await pick('no_prior_pass');
  ok(await waitFor(page, (sel) => /Who Is in the Comparison Group/.test(document.querySelector(sel)?.textContent || ''),
                   { timeout: 300000, args: [RESULTS] }),
     'switching back reads the comparison the page opened on');
  await waitForIdle(page, { timeout: 300000 });
  ok((await barLabels())[1] === 'No prior pass', 'and its bars name the group with no prior pass');

  // The pair the second try was built for: FYEX 1010 before MATH 1215,
  // against MATH 1215 taken again.
  const RETAKE_X = process.env.CEDAR_RETAKE_X || 'FYEX 1010';
  const RETAKE_Y = process.env.CEDAR_RETAKE_Y || 'MATH 1215';
  await setInput(page, 'cr_course', RETAKE_X);
  await runAndWait(page, 'cr_generate_button');
  await openSubTab(page, 'Downstream', { timeout: 300000 });
  await openSubTab(page, 'Next Courses', { timeout: 300000 });
  await setInput(page, 'cr_later-course_y_next', [RETAKE_Y]);
  await waitForSelector(page, `${RESULTS} .compare-bars`, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  const second = await secondTry();
  ok(second.drawn, `${RETAKE_X} against a second try at ${RETAKE_Y} has a result`);
  const labels = await barLabels();
  ok(labels.length === 2 && labels[0] === `Passed ${RETAKE_X} first` && labels[1] === `Second try at ${RETAKE_Y}`,
     `the bars set those who passed it first against a second try (${labels.join(' | ')})`);
  ok(/First, Against a Second Try/.test(second.text) && !/Who Is in the Comparison Group/.test(second.text),
     'the lead names the second try, and Who Took It Again replaces the comparison group\'s split');
  ok(second.parts.length === 4 && /took .* again/.test(second.parts[0]) && /no term left/.test(second.parts[3]),
     `what became of the first tries is drawn in four parts (${second.parts.join(' | ')})`);
  ok(/How Close Can We Get/.test(second.text),
     'the second try is matched step by step too');

  const shot = '/tmp/cedar-course-impact-covariates.png';
  await page.screenshot({ path: shot, fullPage: false });
  console.log(`screenshot: ${shot}`);

  ok(jsErrors.length === 0, `no uncaught JS errors (${jsErrors.join(' ; ') || 'none'})`);
} finally {
  await browser.close();
}

console.log(fail.length ? `\n${fail.length} FAILED` : '\nall passed');
process.exit(fail.length ? 1 : 0);
