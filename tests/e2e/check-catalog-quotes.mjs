// Live check: every quote on Pathways > Catalog Issues is on the catalog page
// its link opens.
//
//   node tests/e2e/check-catalog-quotes.mjs [path/to/degree_reading_quotes.csv]
//
// WHY THIS EXISTS
//
// A reader who follows a quote's link and cannot find its words stops
// trusting every other quote on the page (ISSUES I120). Three kinds of quote
// failed that way: a concentration's words, linked to its program's page where
// the concentration is closed; a record field quoted as CEDAR stores it
// ("concentrationRequiredYes") rather than as the page prints it; and a
// degree total quoted in CEDAR's own words ("Degree Hours field: 120; Grand
// Total Credits: 122-127"). The compile now writes each quote with the page
// it is on (degree_reading_quote_rows(), catalog_total_conflict_quotes()), and
// this check holds every one of them to the live catalog. Run it after a
// compile that changes degree_reading_quotes.csv, before the change merges.
//
// HOW IT LOOKS
//
// Each page is loaded fresh in its own tab, as a reader arrives from CEDAR's
// link: a concentration's address opens that concentration only on a fresh
// load (a hash change inside an open page keeps the previous one open). It
// waits for the program's title and for the text to stop growing, collapses
// whitespace, and looks for each quote by its `quote_kind`:
//   passage  the quote, exactly as written (case and punctuation kept)
//   field    the heading (the end of `section`) followed by the value; for an
//            empty value, no such heading on the page
// A miss is confirmed on a second fresh load before it counts. Each miss is
// listed with its program, section, quote and page, and the check exits 1.
//
// It reads the live catalog, so it needs the network, and a catalog edition
// changed since the capture fails here first.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { launch, waitFor } from './lib.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, '../..');
const file = process.argv[2] ||
  path.join(repo, 'institution', process.env.CEDAR_INSTITUTION || 'unm', 'degree_drafts', 'degree_reading_quotes.csv');

// R's write.csv: every field quoted, a quote inside doubled, newlines kept.
function readCsv(text) {
  const rows = []; let row = []; let field = ''; let quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c === '"' && text[i + 1] === '"') { field += '"'; i++; }
      else if (c === '"') quoted = false;
      else field += c;
    } else if (c === '"') quoted = true;
    else if (c === ',') { row.push(field); field = ''; }
    else if (c === '\n') { row.push(field); rows.push(row); row = []; field = ''; }
    else if (c !== '\r') field += c;
  }
  if (field || row.length) { row.push(field); rows.push(row); }
  const [head, ...body] = rows;
  return body.map(r => Object.fromEntries(head.map((h, j) => [h, r[j]])));
}

const quotes = readCsv(fs.readFileSync(file, 'utf8'));
for (const col of ['program_id', 'section', 'quote', 'quote_kind', 'catalog_url']) {
  if (!(col in (quotes[0] || {}))) throw new Error(`${file} has no ${col} column: recompile the drafts`);
}
const norm = s => s.replace(/\s+/g, ' ').trim();
const heading = q => q.section.split(' · ').pop();
const found = (q, text) => {
  if (q.quote_kind === 'passage') return text.includes(norm(q.quote));
  if (q.quote_kind !== 'field') throw new Error(`Unknown quote_kind ${q.quote_kind} for ${q.program_id}`);
  return q.quote === '' ? !text.includes(heading(q)) : text.includes(`${heading(q)} ${norm(q.quote)}`);
};

const { browser, page: first } = await launch();
await first.close();
async function pageText(url) {
  const page = await browser.newPage();
  try {
    await page.goto(url, { waitUntil: 'networkidle2', timeout: 90000 });
    // The catalog renders the program's title as its h2 once its record loads.
    await page.waitForFunction(() => document.querySelector('h2') && document.body.innerText.length > 2000, { timeout: 60000 });
    // Then for the text to stop growing: the same length on two polls in a row.
    const settled = await waitFor(page, () => {
      const n = document.body.innerText.length;
      const settled = window.cedarQuoteCheckLength === n;
      window.cedarQuoteCheckLength = n;
      return settled;
    }, { timeout: 30000, interval: 500 });
    if (!settled) throw new Error(`${url}: the page's text was still changing after 30 s`);
    return norm(await page.evaluate(() => document.body.innerText));
  } finally {
    await page.close();
  }
}

const pages = [...new Set(quotes.map(q => q.catalog_url))];
const misses = [];
let next = 0;
async function worker() {
  while (next < pages.length) {
    const url = pages[next++];
    const own = quotes.filter(q => q.catalog_url === url);
    let missing = own;
    for (let attempt = 0; attempt < 2 && missing.length; attempt++) {
      const text = await pageText(url);
      missing = missing.filter(q => !found(q, text));
    }
    misses.push(...missing);
    process.stderr.write(`${url}: ${own.length - missing.length} of ${own.length}\n`);
  }
}
try {
  await Promise.all([worker(), worker(), worker(), worker()]);
} finally {
  await browser.close();
}

console.log(`${quotes.length} quotes on ${pages.length} catalog pages: ${quotes.length - misses.length} found.`);
for (const q of misses) {
  const what = q.quote_kind === 'field' && q.quote === '' ? `has a "${heading(q)}" heading` : `lacks "${q.quote.slice(0, 120)}"`;
  console.log(`  MISSING ${q.program_id} · ${q.section}: the page ${what}\n          ${q.catalog_url}`);
}
process.exit(misses.length ? 1 : 0);
