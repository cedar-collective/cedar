// Bird's Eye > Holds > Hold Codes: every hold code in the data or in the
// institution's hold_codes.csv (R/modules/holds.R over build_hold_codes_page()).
//
// Asserts the tab counts with no click: the scope bar's facts, the lead
// sentence and its link to edit the file, one table row a code with the codes
// not decided first, every decided code with its source, every row's link to
// its line of the file (or to the file, for a code it lacks), the lead's
// counts agreeing with the table, the terms pulled agreeing with the bar, and
// the method slot filled. Reads institutional data: the synthetic institution
// has no holds report.
//
//   node tests/e2e/holds.test.mjs

import { launch, connect, waitFor, waitForIdle, requireIds, readReactable, colIndex, outputsInError } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'holds-';
const num = (s) => Number(String(s).replace(/[^0-9.]/g, ''));

const { browser, page, jsErrors } = await launch({ width: 1500, height: 1100 });

try {
  await connect(page, { tab: 'holds', expect: 'Holds' });
  await waitFor(page, () => !!document.querySelector('#holds-codes_table .rt-tbody .rt-tr'), { timeout: 120000 });
  await waitForIdle(page, { timeout: 120000 });
  await requireIds(page, [`${NS}scope`, `${NS}codes_lead`, `${NS}codes_to_add`, `${NS}codes_table`,
                          `${NS}pulls_table`, `${NS}method_codes`]);

  // The bar: what the pulls cover, as facts. The keys are read as written
  // (textContent): the stylesheet shows them in capitals.
  const chips = await page.$$eval(`#${NS}scope .scope-chip`, (els) => Object.fromEntries(els.map((el) => [
    el.querySelector('.scope-chip-key')?.textContent.trim(), el.querySelector('.scope-chip-val')?.innerText.trim()])));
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

  const pulls = await readReactable(page, `${NS}pulls_table`, { limit: 200 });
  const nTerms = num((chips['Terms pulled'] || '').split(':')[0]);
  ok(pulls.rows?.length === nTerms && nTerms > 0, `a row a term pulled, as many as the bar says (${pulls.rows?.length} and ${nTerms})`);

  const method = await page.$eval(`#${NS}method_codes`, (el) => el.textContent.trim());
  ok(method.length > 100 && /hold-code file/.test(method), 'the method slot says where the answers come from');

  const errored = await outputsInError(page, NS);
  ok(errored.length === 0, `no output shows an error (${errored.join('; ')})`);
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
