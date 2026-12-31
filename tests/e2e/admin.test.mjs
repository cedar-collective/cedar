// Freshness must be in the initial document, independent of Shiny responses.
import assert from 'node:assert/strict';
import { launch, connect, clickNavTab, openSubTab, waitForIdle, readReactable, colIndex, BASE } from './lib.mjs';

const { browser, page, jsErrors } = await launch();
let passed = 0;
const check = (name, value) => {
  assert.ok(value, name);
  passed++;
  console.log(`PASS  ${name}`);
};
try {
  // With scripts disabled there can be no websocket, output binding, or widget.
  await page.setJavaScriptEnabled(false);
  await page.goto(`${BASE}?tab=data-usage`, { waitUntil: 'domcontentloaded', timeout: 180000 });
  const initial = await page.evaluate(() => {
    const table = document.getElementById('data_status_table');
    return { rows: table?.querySelectorAll('tbody tr').length,
      text: table?.textContent, tag: table?.tagName,
      output: table?.className.includes('shiny') };
  });
  check('initial HTML already contains all four freshness rows', initial.rows === 4);
  check('freshness is a plain table, not a Shiny output', initial.tag === 'TABLE' && !initial.output);
  check('initial HTML includes source dates or explicit missing states',
    /\d{4}-\d{2}-\d{2}|Not available/.test(initial.text));

  await page.setJavaScriptEnabled(true);
  await connect(page, { tab: 'home', expect: 'Home' });
  await page.setOfflineMode(true);
  const revealMs = await page.evaluate(async () => {
    const start = performance.now();
    document.querySelector('.navbar [data-value="Data & Usage"]').click();
    await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
    const table = document.getElementById('data_status_table');
    if (!table.checkVisibility()) {
      const ancestors = [];
      for (let el = table; el; el = el.parentElement) {
        const css = getComputedStyle(el);
        if (el.classList.contains('tab-pane') || css.display === 'none') {
          ancestors.push({ id: el.id, class: el.className, display: css.display, visibility: css.visibility });
        }
      }
      throw new Error(`Freshness table is hidden after Admin navigation: ${JSON.stringify({ ancestors,
        selected: [...document.querySelectorAll('[role="tab"][aria-selected="true"]')].map(el => el.textContent.trim()) })}`);
    }
    return performance.now() - start;
  });
  check(`freshness reveals without network/server response (${Math.round(revealMs)} ms)`, revealMs < 1000);
  await page.setOfflineMode(false);
  await page.screenshot({ path: '/tmp/cedar-admin-freshness.png', fullPage: true });

  await connect(page, { tab: 'data-usage', expect: 'Data & Usage' });
  // One Usage & Cache tab: the dashboard, its tables and the event log under
  // one date range, all from one read of the log, then the caches.
  await openSubTab(page, 'Usage & Cache');
  await page.waitForFunction(() => {
    const table = document.getElementById('feature_usage_table');
    return table && table.innerText.trim().length > 0 && !table.classList.contains('recalculating');
  });
  await waitForIdle(page);
  const details = await page.evaluate(() => document.getElementById('feature_usage_table').innerText);
  check('on-demand event preview renders without a read error', !details.includes('Error loading data'));
  const overview = await page.evaluate(() => document.getElementById('usage_overview_ui').innerText);
  check('on-demand usage summary renders', overview.includes('Active sessions') || overview.includes('No usage data'));
  const usage = await page.evaluate(() => ({
    dates: document.getElementById('usage_overview_ui').closest('.tab-pane').querySelectorAll('.shiny-date-input input').length,
    tabs: [...document.querySelectorAll('#data_usage_tabs a')].map((a) => a.textContent.trim()),
    sameTab: document.getElementById('usage_overview_ui').closest('.tab-pane') === document.getElementById('feature_usage_table').closest('.tab-pane'),
    cacheHere: document.getElementById('usage_overview_ui').closest('.tab-pane') === document.getElementById('cache-cache_stats_table')?.closest('.tab-pane'),
  }));
  check(`the dashboard, the event log and the caches share one tab (${usage.tabs.join(', ')})`,
        usage.sameTab && usage.cacheHere && usage.tabs.includes('Usage & Cache') &&
        !usage.tabs.includes('Usage') && !usage.tabs.includes('Cache') &&
        !usage.tabs.includes('Feature Details') && !usage.tabs.includes('Usage Overview') &&
        // Join Integrity was retired: the transform checks the IDs at every run.
        !usage.tabs.includes('Join Integrity') &&
        // Catalog Review moved to Pathways > Catalog Readings (2026-11), now Catalog Issues.
        !usage.tabs.includes('Catalog Review'));
  // Clearing a cache and resetting the timing history wait for the admin
  // password; this session has not typed it, so the gate shows and each
  // button is disabled whether or not the app has a password configured.
  await page.waitForFunction(() => document.getElementById('cache-admin_gate-gate')?.innerText.includes('Access'));
  const locks = await page.evaluate(() => ({
    gate: document.getElementById('cache-admin_gate-gate').innerText,
    buttons: ['clear_all_cache', 'clear_dept_cache', 'clear_dept_dashboard_cache',
              'clear_population_benchmark_cache', 'reset_report_timings']
      .map((id) => document.getElementById(`cache-${id}`)?.disabled),
    refresh: document.getElementById('cache-refresh_cache_stats')?.disabled,
  }));
  check(`the clear and reset buttons are locked behind the admin password (${locks.buttons.join(', ')})`,
        locks.buttons.every((d) => d === true) && locks.refresh === false &&
        /Access (Unavailable|Restricted)/.test(locks.gate));
  check(`one date range filters both (${usage.dates} date inputs)`, usage.dates === 2);
  // This session's own visit is in today's log: the dashboard counts it and
  // the event log lists it, so the two read the same range.
  check('the dashboard and the event log read the same range',
        overview.includes('No usage data') === details.includes('No log data found'));

  // Mapping decisions link what to supply to the line (or file) that takes it;
  // the decision is an edit there, never in the running app. Programs, course
  // subjects and college values are separate tabs; other problems no mapping
  // can fix are a separate table.
  await openSubTab(page, 'Mappings');
  const readyAll = ids => page.waitForFunction((ids) => ids.every(id => {
    const el = document.getElementById(id);
    return el && el.innerText.trim().length > 0 && !el.classList.contains('recalculating');
  }), { timeout: 180000 }, ids);
  await readyAll(['mapping_decisions_programs_table', 'mapping_other_summary']);
  const linksIn = id => page.evaluate((id) =>
    [...document.querySelectorAll(`#${id} a`)].map(a => a.href), id);
  const linkOk = href => /\/edit\/.+\.csv$/.test(href) || /\.csv\?plain=1#L\d+$/.test(href);
  const work = await page.evaluate(() => ({
    summary: document.getElementById('mapping_decisions_summary').innerText,
    other: document.getElementById('mapping_other_summary').innerText,
  }));
  const programLinks = await linksIn('mapping_decisions_programs_table');
  check('mapping decisions summarise what is waiting', /mapping decision\(s\)|No mapping decisions/.test(work.summary));
  check('each program decision links to the line or file that takes it',
    programLinks.length > 0 && programLinks.every(linkOk));
  await openSubTab(page, 'Course subjects');
  await readyAll(['mapping_decisions_subjects_table']);
  // Headers display in capitals, and innerText reports what is displayed.
  const subjects = await page.evaluate(() =>
    document.getElementById('mapping_decisions_subjects_table').innerText);
  const subjectLinks = await linksIn('mapping_decisions_subjects_table');
  check('course subjects have their own table, by teaching college',
    /taught in college/i.test(subjects) || subjects.includes('No course subject decisions'));
  check('each subject decision links to the line or file that takes it', subjectLinks.every(linkOk));
  check('other problems are listed separately', /other problem\(s\)/.test(work.other));
  // Code history: every succession on file, proposed first, each linked to
  // its line, with when the schedule lists each code.
  await readyAll(['code_history_summary', 'code_history_table']);
  const history = await page.evaluate(() => ({
    summary: document.getElementById('code_history_summary').innerText,
    table: document.getElementById('code_history_table').innerText,
  }));
  const historyLinks = await linksIn('code_history_table');
  check('code history summarises confirmed and proposed rows',
    /\d+ successions: \d+ confirmed, \d+ proposed/.test(history.summary));
  check('code history shows when each code was offered',
    /old code offered/i.test(history.table) && /new code offered/i.test(history.table));
  check('each code history row links to its line',
    historyLinks.length > 0 && historyLinks.every(href => /(course|program)_code_history\.csv\?plain=1#L\d+$/.test(href)));
  await openSubTab(page, 'Program to Dept');
  await readyAll(['program_dept_mapping_table']);
  const programRef = await page.evaluate(() =>
    document.getElementById('program_dept_mapping_table').innerText);
  check('program mappings show program and department names',
    /program name/i.test(programRef) && /dept name/i.test(programRef));
  // The rules that place rows without a mapping-file row, with their counts,
  // and the campus codes with where each is counted.
  await readyAll(['counting_rules_table']);
  const rules = await page.evaluate(() => document.getElementById('counting_rules_table').innerText);
  check('counting rules list each rule with what it touches',
    ['Concentrations', 'Cross-listed courses', 'Students with no program record', 'Home campus']
      .every(rule => rules.includes(rule)) && /affects now/i.test(rules));
  await openSubTab(page, 'Campuses');
  await readyAll(['campus_mapping_table']);
  const campusRef = await page.evaluate(() => document.getElementById('campus_mapping_table').innerText);
  check('campus codes show their group and default scope',
    campusRef.includes('ABQ') && /in default scope/i.test(campusRef));
  await page.screenshot({ path: '/tmp/cedar-admin-mappings.png', fullPage: true });

  // Catalog Issues is an Admin page, after Data & Usage, since 2026-12-21: the
  // work list for whoever maintains the degree maps, beside Mappings. It was a
  // Pathways page before (Catalog Readings until 2026-12; Admin > Data & Usage
  // > Catalog Review until 2026-11); the names it had still open it. It is one
  // list since 2026-12-05: Draft interpretations and Visualization rules were
  // retired, and a map's rules are in Degree Explorer.
  const menus = await page.evaluate(() => Object.fromEntries(
    [...document.querySelectorAll('.navbar .nav-item.dropdown')].map((d) => [
      d.querySelector('.dropdown-toggle')?.textContent.trim(),
      [...d.querySelectorAll('.dropdown-menu a[data-value]')].map((a) => a.getAttribute('data-value'))])));
  const adminItems = menus.Admin || [];
  check(`the Admin menu lists Catalog Issues after Data & Usage, and Pathways does not (${adminItems.join(', ')} | ${(menus.Pathways || []).join(', ')})`,
    adminItems.indexOf('Catalog Issues') === adminItems.indexOf('Data & Usage') + 1 && adminItems.includes('Data & Usage') &&
    !(menus.Pathways || []).includes('Catalog Issues') && (menus.Pathways || []).includes('Degree Explorer'));
  for (const slug of ['catalog-issues', 'catalog-review']) {
    await connect(page, { tab: slug, expect: 'Catalog Issues' });
    check(`?tab=${slug} opens Catalog Issues`,
      await page.evaluate(() => !!document.querySelector('.tab-pane.active[data-value="Catalog Issues"]')));
  }
  await connect(page, { tab: 'catalog-readings', expect: 'Catalog Issues' });
  check('Catalog Issues is one list, with no Draft interpretations or Visualization rules tab',
    !await page.$('#catalog_review-mode') && !await page.$('#catalog_review-normalization-program') &&
    !await page.$('#catalog_review-rules-table'));

  // One card per problem in the catalog, each with where it stands for CEDAR,
  // opening on the catalog's words and its two statuses. An institution with
  // no compiled readings shows the empty state instead.
  if (await page.$('#catalog_review-issues-list')) {
    const cards = (sel = '#catalog_review-issues-list') => page.$$eval(`${sel} details.catalog-issue`, els => els.map(el => ({
      kind: el.querySelector('.catalog-issue-kind')?.innerText.trim(),
      headline: el.querySelector('.catalog-issue-headline')?.innerText.trim(),
      status: el.querySelector('.catalog-issue-statuses .catalog-issue-status')?.innerText.trim(),
      standing: [...el.querySelectorAll('.catalog-issue-facts dt')].map(dt => dt.textContent.trim()),
      quotes: el.querySelectorAll('.catalog-issue-quote').length })));
    await page.waitForFunction(() => document.querySelectorAll('#catalog_review-issues-list details.catalog-issue').length > 0);
    const all = await cards();
    check(`every issue is a card with its kind, a headline, its status for CEDAR, both statuses inside and the catalog's words (${all.length})`,
      all.length > 0 && all.every(c => c.kind && c.headline && c.status && c.quotes > 0 &&
        c.standing.includes('For CEDAR') && c.standing.includes('In the catalog')));
    check('no card asks who can answer, or carries a question to copy',
      !await page.$('#catalog_review-issues-list .catalog-issue-ask, #catalog_review-issues-list [data-cedar-copy]') &&
      all.every(c => !c.standing.includes('Who can answer')));
    const count = async (picker, value) => Number(await page.$eval(`#catalog_review-issues-${picker} input[value="${value}"] + span .catalog-issue-count`, el => el.innerText));
    check('"Every kind" and "Any status" count every card', await count('problem', '') === all.length && await count('cedar', '') === all.length);
    const numbers = await count('problem', 'numbers');
    await page.click('#catalog_review-issues-problem input[value="numbers"] + span');
    await page.waitForFunction(n => document.querySelectorAll('#catalog_review-issues-list details.catalog-issue').length === n, {}, numbers);
    check(`a kind keeps only its issues (${numbers} numbers that disagree)`,
      (await cards()).every(c => c.kind === 'Numbers that disagree'));
    // A degree total the catalog states two ways is one of them: found by the
    // catalog scan for programs CEDAR has not read, or joined to a reading's own issue.
    // Every word must be somewhere in the issue: its headline, its notes,
    // the catalog's words (in a closed card too) or its program's name.
    await page.type('#catalog_review-issues-search', 'two totals');
    await page.waitForFunction(before => {
      const shown = [...document.querySelectorAll('#catalog_review-issues-list details.catalog-issue')];
      const text = card => (card.textContent + ' ' + card.closest('.catalog-issues-program').querySelector('.catalog-issues-program-title').textContent).toLowerCase();
      return shown.length > 0 && shown.length < before && shown.every(card => text(card).includes('two') && text(card).includes('totals'));
    }, { timeout: 15000 }, numbers);
    const totals = await page.$$eval('#catalog_review-issues-list .catalog-issues-program', groups => groups.map(g => g.querySelector('.catalog-issue-map')?.innerText));
    check('a degree total the catalog states two ways, for a program CEDAR has not read, says so',
      totals.length > 0 && totals.includes('Not read by CEDAR yet'));
    await page.$eval('#catalog_review-issues-search', el => { el.value = ''; el.dispatchEvent(new Event('input', { bubbles: true })); el.dispatchEvent(new Event('change', { bubbles: true })); });
    await page.click('#catalog_review-issues-problem input[value=""] + span');
    await page.waitForFunction(n => document.querySelectorAll('#catalog_review-issues-list details.catalog-issue').length === n, {}, all.length);
    check('clearing the kind and the words shows every issue again', true);
    // A status keeps only the issues that stand that way: CEDAR's guess, where
    // the map reads the catalog one way and nobody has confirmed it.
    const guesses = await count('cedar', 'provisional');
    await page.click('#catalog_review-issues-cedar input[value="provisional"] + span');
    await page.waitForFunction(n => document.querySelectorAll('#catalog_review-issues-list details.catalog-issue').length === n, {}, guesses);
    check(`a status keeps only its issues (${guesses} CEDAR's guesses)`,
      (await cards()).every(c => c.status === "CEDAR's guess"));
    await page.click('#catalog_review-issues-cedar input[value=""] + span');
    await page.waitForFunction(n => document.querySelectorAll('#catalog_review-issues-list details.catalog-issue').length === n, {}, all.length);
    // A flag found to be no issue leaves the list and is kept, with its reason, in a fold under it.
    const cleared = await page.$$eval('#catalog_review-issues-cleared li', lis => lis.map(li => li.textContent));
    check(`flags found to be no issue are kept apart, off the list (${cleared.length})`,
      cleared.every(text => !all.some(c => text.includes(c.headline))));
    const boardList = await readReactable(page, 'catalog_review-issues-boards');
    check('each map compiled from a reading is listed with what it leaves out',
      boardList.rows.length > 0 && colIndex(boardList.headers, 'What the map leaves out') >= 0);
    await page.screenshot({ path: '/tmp/cedar-admin-catalog-issues.png', fullPage: true });
  } else {
    check('Catalog Issues says when no readings are compiled',
      await page.evaluate(() => document.body.innerText.includes('No catalog readings are compiled for this institution.')));
  }
  await clickNavTab(page, 'Projections');
  await waitForIdle(page);
  const projection = await page.evaluate(() => {
    const scope = document.getElementById('enrollment_projections-scope');
    const status = document.getElementById('enrollment_projections-bundle_status');
    return (scope?.innerText || '') + (status?.innerText || '');
  });
  // The scope line a loaded bundle writes ("Spring 2027 projections | Data
  // window: ..."), or the empty state when no bundle validates.
  check('deferred projections initialize when opened',
    projection.includes('projections | Data window') || projection.includes('No validated enrollment projection bundle'));
  check('no browser JavaScript errors', jsErrors.length === 0);
  console.log(`${passed} passed; screenshot /tmp/cedar-admin-freshness.png`);
} catch (error) {
  if (!page.isClosed()) await page.screenshot({ path: '/tmp/cedar-admin-failure.png', fullPage: true });
  throw error;
} finally {
  await browser.close();
}
