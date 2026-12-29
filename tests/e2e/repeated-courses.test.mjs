// Bird's Eye > Repeated Courses (R/modules/repeated-courses.R): the page opens
// with its result, one line and one figure, then the courses ranked two ways
// with their pass rates; a department reads its own courses; and a copied link
// restores and runs.
//
//   node tests/e2e/repeated-courses.test.mjs

import { launch, connect, setInput, waitFor, waitForIdle, requireIds, readReactable, runAndWait, outputsInError,
         readBands, bandsFault } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'repeated_courses-';
const { browser, page, jsErrors } = await launch({ width: 1440, height: 1100 });
const num = (s) => Number(String(s).replace(/[^0-9.]/g, ''));
const chart = (id) => page.evaluate((el) => {
  const r = document.getElementById(el);
  const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
  return p?.data?.length ? p.data.map((t) => ({ name: t.name, x: [].concat(t.x || []), y: [].concat(t.y || []) })) : null;
}, `${NS}${id}`);
const drawn = (id) => waitFor(page, (el) => !!document.getElementById(el)?.data?.length, { timeout: 180000, args: [`${NS}${id}`] });
const chip = (key) => page.evaluate((ns, k) => [...document.querySelectorAll(`#${ns}scope .scope-chip`)]
  .find((c) => c.querySelector('.scope-chip-key')?.textContent.trim() === k)
  ?.querySelector('.scope-chip-val')?.textContent.trim() || '', NS, key);

try {
  await connect(page, { tab: 'repeated-courses', expect: 'Repeated Courses' });
  await requireIds(page, [`${NS}rc_button`, `${NS}rc_dept`, `${NS}rank`]);
  ok(await drawn('share_plot') && await drawn('courses_plot') && await drawn('pass_plot') && await drawn('followup_plot') && await drawn('endings_plot'), 'the page opens with its five charts');
  await waitForIdle(page, { timeout: 180000 });
  const attempts = num(await chip('Attempts')), repeats = num(await chip('Repeats'));
  ok(repeats > 0 && repeats < attempts, `the scope gives repeats among attempts (${repeats} of ${attempts})`);
  const figure = await page.evaluate((ns) => document.getElementById(`${ns}share_card`)?.innerText || '', NS);
  ok(/%/.test(figure) && /were repeats/.test(figure), `the card gives the latest term's share (${figure.replace(/\s+/g, ' ')})`);

  const byCount = (await chart('courses_plot'))[0];
  ok(byCount.x.every((v, i) => i === 0 || v <= byCount.x[i - 1]), 'the courses come most repeats first');
  const passTrace = async (name) => (await chart('pass_plot')).find((t) => t.name === name);
  const low = await passTrace('Repeats');
  ok(low && low.x.length > 1 && low.x.every((v, i) => i === 0 || v >= low.x[i - 1]) &&
     (await passTrace('First attempts'))?.x.length === low.x.length,
     'each course has both pass rates, the lowest among repeats first');
  const range = () => page.evaluate((el) => JSON.stringify(document.getElementById(el)?._fullLayout?.xaxis?.range), `${NS}pass_plot`);
  const before = await range();
  await page.evaluate((ns) => document.querySelector(`input[name="${ns}pass_order"][value="gap"]`).click(), NS);
  // One course can lead both orders, so the whole order is compared.
  const reordered = await waitFor(page, (el, was) => {
    const t = document.getElementById(el)?.data?.find((d) => d.name === 'Repeats');
    return !!t && t.y.join() !== was;
  }, { timeout: 60000, args: [`${NS}pass_plot`, low.y.join()] });
  ok(reordered, 'Widest gap puts the courses in another order');
  await waitForIdle(page, { timeout: 60000 });
  const wideR = await passTrace('Repeats'), wideF = await passTrace('First attempts');
  const gaps = wideR.x.map((v, i) => v - wideF.x[i]);
  ok(gaps.every((g, i) => i === 0 || g >= gaps[i - 1] - 1e-9) && await range() === before,
     'by gap, the furthest behind first attempts comes first, on the same scale');
  const table = await readReactable(page, `${NS}course_table`, { limit: 5 });
  ok(byCount.y[0].startsWith(table.rows[0][0]), `the table is in the chart's order (${table.rows[0][0]})`);
  const bands = bandsFault(await readBands(page, `${NS}course_table`));
  ok(!bands, `the pass rates' columns are tinted together (${bands || 'ok'})`);

  await page.evaluate((ns) => document.querySelector(`input[name="${ns}rank"][value="rate"]`).click(), NS);
  const ranked = await waitFor(page, (el) => /share/i.test(document.getElementById(el)?.layout?.xaxis?.title?.text || ''),
                               { timeout: 60000, args: [`${NS}courses_plot`] });
  const byRate = (await chart('courses_plot'))[0];
  ok(ranked && byRate.x.every((v, i) => i === 0 || v <= byRate.x[i - 1]), 'ranked by share, the largest comes first');

  for (const id of ['method_share', 'method_courses', 'method_followup', 'method_endings']) {
    const filled = await page.evaluate((el) => (document.getElementById(el)?.textContent || '').length, `${NS}${id}`);
    ok(filled > 200, `${id} says how its section is counted`);
  }

  const year = await chart('followup_plot');
  ok(year.length === 3 && year[0].y[0] === 'Every student' &&
     year[0].x.every((v, i) => Math.abs(v + year[1].x[i] + year[2].x[i] - 100) < 0.01),
     `each group's year after is three parts of a whole (${year[0].y.length} groups)`);
  const yearBands = bandsFault(await readBands(page, `${NS}followup_table`));
  ok(!yearBands, `the three parts' columns are tinted together (${yearBands || 'ok'})`);

  const ends = await chart('endings_plot');
  ok(ends.length === 4 && ends[0].y.length === 2 &&
     ends[0].x.every((_, i) => Math.abs(ends.reduce((s, t) => s + t.x[i], 0) - 100) < 0.01),
     `students who finished and who left are each four parts of a whole (${ends[0].y.join('; ')})`);
  const endBands = bandsFault(await readBands(page, `${NS}endings_table`));
  ok(!endBands, `the endings table's columns are tinted together (${endBands || 'ok'})`);

  // A department reads the courses it offers, on Show Repeats only.
  const dept = await page.evaluate((ns) => {
    const box = document.getElementById(`${ns}rc_dept`);
    const known = Object.keys(box?.selectize?.options || {});
    return known.includes('MATH') ? 'MATH' : known[0];
  }, NS);
  await setInput(page, `${NS}rc_dept`, [dept]);
  await waitForIdle(page, { timeout: 60000 });
  ok(num(await chip('Attempts')) === attempts, 'a department picked and not run re-reads nothing');
  await runAndWait(page, `${NS}rc_button`, { timeout: 180000 });
  const own = await waitFor(page, (ns, all) => {
    const c = [...document.querySelectorAll(`#${ns}scope .scope-chip`)];
    const val = (k) => c.find((x) => x.querySelector('.scope-chip-key')?.textContent.trim() === k)?.querySelector('.scope-chip-val')?.textContent || '';
    return val('Department') !== '' && Number(val('Attempts').replace(/[^0-9]/g, '')) < all;
  }, { timeout: 120000, args: [NS, attempts] });
  ok(own, `a department reads its own courses (${await chip('Department')}: ${await chip('Attempts')} attempts)`);

  await connect(page, { tab: 'repeated-courses', search: `tab=repeated-courses&autorun=true&term_type=spring&campus=ABQ&dept=${dept}`,
                        expect: 'Repeated Courses' });
  const restored = await waitFor(page, (ns) => /Spring/.test(document.getElementById(`${ns}scope`)?.textContent || '') &&
    /Department/.test(document.getElementById(`${ns}scope`)?.textContent || ''), { timeout: 180000, args: [NS] });
  ok(restored, 'a link restores the term type and department, and runs them');
  await waitForIdle(page, { timeout: 120000 });

  // A department with no undergraduate course (Law, where the data has it) is
  // one line, no sections.
  if (await page.evaluate((ns) => !!document.getElementById(`${ns}rc_dept`)?.selectize?.options?.LAW, NS)) {
    await setInput(page, `${NS}rc_dept`, ['LAW']);
    await runAndWait(page, `${NS}rc_button`, { timeout: 180000 });
    const none = await waitFor(page, (ns) => document.getElementById(`${ns}share_plot`)?.getClientRects().length === 0 &&
      [...document.querySelectorAll('.empty-state')].some((e) => e.getClientRects().length && /No undergraduate course matches/.test(e.innerText)),
      { timeout: 60000, args: [NS] });
    const said = await page.evaluate(() => document.querySelectorAll('.shiny-notification-error').length);
    ok(none && said === 0, 'a department with no undergraduate course has one line, no empty sections and no error');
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
if (fail.length) { console.log(`\n${fail.length} failed`); process.exit(1); }
console.log('\nall passed');
