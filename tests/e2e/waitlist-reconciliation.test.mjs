// Cross-tab waitlist reconciliation.
//
// Selects a real row of the College page's High Waitlists list, follows its
// Waiting link,
// and proves that Waitlists restores the row's visible scope and count. The
// course is chosen from the running data so this checks the deployed dataset
// rather than a fixture-specific example.
import {
  launch, connect, setInput, runAndWait, waitFor, waitForIdle,
  waitForSelector, readReactable, colIndex,
} from './lib.mjs';

const TERM = process.env.CEDAR_RECON_TERM || null;
const MIN_WAIT = Number(process.env.CEDAR_RECON_MIN_WAIT || 5);

function requiredColumn(table, name) {
  const index = colIndex(table.headers || [], name);
  if (index < 0) {
    throw new Error(`missing ${name} column; headers: ${(table.headers || []).join(' | ')}`);
  }
  return index;
}

function countValue(value) {
  const parsed = Number(String(value).replace(/[^0-9.-]/g, ''));
  if (!Number.isFinite(parsed)) throw new Error(`could not parse count: ${value}`);
  return parsed;
}

// The page builds these ids from its list and threshold keys.
const NS = 'college-';

function termName(code) {
  return `${{ 10: 'Spring', 60: 'Summer', 80: 'Fall' }[code.slice(4)]} ${code.slice(0, 4)}`;
}

function inputPartTerm(displayValue) {
  if (displayValue === 'Full') return '1';
  if (displayValue === '—') return '';
  return displayValue;
}

(async () => {
  const { browser, page, jsErrors } = await launch();

  try {
    await connect(page, { tab: 'college', expect: 'College' });
    // It opens on every college; that read is let finish before the run below.
    await waitForSelector(page, '#college-this_term-tt_cards .link-card', { timeout: 180000 });
    await waitForIdle(page, { timeout: 180000 });

    // Seed conflicting Waitlists state before the jump. The link must replace
    // it with the College page's scope, not silently combine the new row with
    // filters left behind by an earlier Waitlists visit.
    await setInput(page, 'waitlist-wl_dept', ['STALE']);
    await setInput(page, 'waitlist-wl_level', ['graduate']);

    // Match the Waitlists display floor and keep the page's own
    // campuses and level. An optional term override supports installations whose
    // configured registration term is not the active waitlist term.
    await setInput(page, `${NS}cp_min_wait`, MIN_WAIT);
    if (TERM) await setInput(page, 'college-cp_term', TERM);
    await runAndWait(page, 'college-cp_button', { timeout: 180000 });
    await waitForIdle(page, { timeout: 180000 });

    const LIST = `${NS}this_term-tt_list_waits`;
    await page.evaluate(() => document.querySelector(
      '#college-this_term-tt_cards .link-card[data-cedar-tab="High Waitlists"]').click());
    await waitForSelector(page, `#${LIST} .rt-tbody .rt-tr a`, { timeout: 120000 });

    const source = await readReactable(page, LIST, { limit: 10 });
    if (source.error) throw new Error(source.error);
    if (!source.rows?.length) {
      throw new Error(`College lists no waitlist at Min Waiting ${MIN_WAIT}` + (TERM ? ` for term ${TERM}` : ''));
    }
    const sourceCols = {
      campus: requiredColumn(source, 'Campus'), course: requiredColumn(source, 'Course'),
      title: requiredColumn(source, 'Title'), waiting: requiredColumn(source, 'Waiting'),
    };
    const seen = Object.fromEntries(Object.entries(sourceCols).map(([name, index]) => [name, source.rows[0][index]]));
    // The list names the college and the part of term; its link carries their
    // codes, which are what Waitlists' controls and table hold.
    const link = await page.evaluate((id) => {
      const a = document.querySelector(`#${id} .rt-tbody .rt-tr-group:first-child a`);
      if (!a) return null;
      const send = window.Shiny.setInputValue;
      let sent = null;
      window.Shiny.setInputValue = function (name, value, ...rest) {
        if (name === 'waitlist-wl_navigate') sent = JSON.parse(JSON.stringify(value));
        return send.call(this, name, value, ...rest);
      };
      try { a.click(); } finally { window.Shiny.setInputValue = send; }
      return sent;
    }, LIST);
    if (!link) throw new Error('the first waitlist row had no link to Waitlists');
    const one = (v) => String([].concat(v ?? '')[0] ?? '');
    for (const [name, value] of [['campus', link.campus], ['course', link.course], ['title', link.course_title]]) {
      if (one(value) !== seen[name]) throw new Error(`the link carries ${name} ${one(value)}; its row shows ${seen[name]}`);
    }
    const expected = { ...seen, term: one(link.term), college: one(link.college), pt: one(link.pt),
                       waiting: countValue(seen.waiting) };
    const list = (v) => [].concat(v ?? []).map(String).filter(Boolean).sort();
    const sourceFilters = { dept: list(link.dept), level: list(link.level) };

    const restored = await waitFor(page, (scope) => {
      const active = [...document.querySelectorAll('.navbar [data-value]')]
        .find((el) => el.getAttribute('aria-selected') === 'true');
      if (active?.getAttribute('data-value') !== 'Waitlists') return false;

      const valueOf = (id) => {
        const el = document.getElementById(id);
        const raw = el?.selectize ? el.selectize.getValue() : el?.value;
        return (Array.isArray(raw) ? raw : [raw])
          .map((value) => String(value ?? ''))
          .filter(Boolean)
          .sort();
      };
      const same = (actual, expectedValues) =>
        JSON.stringify(actual) === JSON.stringify(expectedValues);
      return valueOf('waitlist-wl_course').includes(scope.course) &&
        valueOf('waitlist-wl_term').includes(scope.term) &&
        valueOf('waitlist-wl_campus').includes(scope.campus) &&
        valueOf('waitlist-wl_college').includes(scope.college) &&
        valueOf('waitlist-wl_pt').includes(scope.pt) &&
        same(valueOf('waitlist-wl_dept'), scope.dept) &&
        same(valueOf('waitlist-wl_level'), scope.level);
    }, {
      timeout: 120000,
      interval: 300,
      args: [{
        ...expected,
        dept: sourceFilters.dept,
        level: sourceFilters.level,
      }],
    });
    if (!restored) {
      const actual = await page.evaluate(() => {
        const read = (id) => {
          const el = document.getElementById(id);
          return el?.selectize ? el.selectize.getValue() : el?.value ?? null;
        };
        return {
          course: read('waitlist-wl_course'), term: read('waitlist-wl_term'),
          campus: read('waitlist-wl_campus'), college: read('waitlist-wl_college'),
          pt: read('waitlist-wl_pt'), dept: read('waitlist-wl_dept'),
          level: read('waitlist-wl_level'), url: location.href,
        };
      });
      throw new Error(`Waitlists did not restore source scope: ${JSON.stringify(actual)}`);
    }

    await waitForSelector(page, '#waitlist-wl_count .rt-tbody .rt-tr', {
      timeout: 120000,
    });
    const destination = await readReactable(page, 'waitlist-wl_count', { limit: 30 });
    if (destination.error) throw new Error(destination.error);
    const destCols = {
      term: requiredColumn(destination, 'Term'),
      campus: requiredColumn(destination, 'Campus'),
      college: requiredColumn(destination, 'College'),
      course: requiredColumn(destination, 'Course'),
      title: requiredColumn(destination, 'Title'),
      pt: requiredColumn(destination, 'PoT'),
      waiting: requiredColumn(destination, 'Waitlisted'),
    };

    const matching = destination.rows.filter((row) =>
      [expected.term, termName(expected.term)].includes(row[destCols.term]) &&
      row[destCols.campus] === expected.campus &&
      row[destCols.college] === expected.college &&
      row[destCols.course] === expected.course &&
      row[destCols.title] === expected.title &&
      inputPartTerm(row[destCols.pt]) === expected.pt
    );
    if (matching.length !== 1) {
      throw new Error(
        `expected one matching Waitlists row, found ${matching.length}; ` +
        `source=${JSON.stringify(expected)} destination=${JSON.stringify(destination.rows)}`
      );
    }

    const actualCount = countValue(matching[0][destCols.waiting]);
    if (actualCount !== expected.waiting) {
      throw new Error(
        `waitlist count mismatch for ${expected.course}: ` +
        `College=${expected.waiting}, Waitlists=${actualCount}`
      );
    }
    if (jsErrors.length > 0) throw new Error(`uncaught page errors: ${jsErrors.join(' | ')}`);

    console.log(
      `PASS  College → Waitlists reconciles ${expected.course} ${expected.term} ` +
      `${expected.campus}/${expected.college}/${expected.pt}: ${actualCount}`
    );
  } catch (error) {
    await page.screenshot({ path: '/tmp/cedar-waitlist-reconciliation-failure.png', fullPage: true })
      .catch(() => {});
    throw error;
  } finally {
    await browser.close();
  }
})().catch((error) => {
  console.error('WAITLIST RECONCILIATION ERROR:', error);
  process.exit(1);
});
