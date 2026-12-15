// Light and dark mode (www/cedar-theme.js, the tokens in www/cedar-custom.css).
//
// Asserts the page opens light until the reader chooses, whatever the system
// setting; the navbar toggle switches the mode and the choice survives a
// reload; in the dark a table's header, its grouped columns and a plotly
// figure read the dark tokens (the figure's background clear, its text light); and back in
// light mode the figure gets exactly the colours the server drew.
//
//   node tests/e2e/theme.test.mjs

import { launch, connect, waitFor, waitForIdle, waitForSelector, readBands, bandsFault } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

const { browser, page, jsErrors } = await launch({ width: 1400, height: 1000 });
const mode = () => page.evaluate(() => document.documentElement.getAttribute('data-bs-theme'));
const figure = () => page.evaluate(() => {
  const gd = (() => { const r = document.getElementById('retention_dashboard-overall_plot'); return r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot'); })();
  return gd && gd._fullLayout ? { paper: gd._fullLayout.paper_bgcolor, font: gd._fullLayout.font.color } : null;
});
const header = () => page.evaluate(() => {
  const h = document.querySelector('#retention_dashboard-college_table .rt-th');
  return h ? getComputedStyle(h).backgroundColor : null;
});

try {
  await page.emulateMediaFeatures([{ name: 'prefers-color-scheme', value: 'dark' }]);
  await connect(page, { tab: 'home' });
  await page.evaluate(() => { try { localStorage.removeItem('cedar-theme'); } catch (e) {} });
  await connect(page, { tab: 'home' });
  ok(await mode() === 'light', 'with no choice made, the page opens light, even on a dark system setting');

  await page.click('.cedar-theme-toggle');
  ok(await mode() === 'dark', 'the navbar toggle switches to dark');
  const label = await page.$eval('.cedar-theme-toggle', (b) => b.getAttribute('aria-label'));
  ok(label === 'Switch to light mode', `the toggle names what it will do (${label})`);
  await page.emulateMediaFeatures([{ name: 'prefers-color-scheme', value: 'light' }]);

  await connect(page, { tab: 'retention', expect: 'Retention' });
  ok(await mode() === 'dark', 'the choice survives a reload');
  await waitFor(page, () => {
    const r = document.getElementById('retention_dashboard-overall_plot');
    const p = r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot');
    return !!(p && p.data && p.data.length);
  }, { timeout: 300000 });
  await waitForIdle(page, { timeout: 300000 });
  await waitFor(page, () => !!document.querySelector('#retention_dashboard-college_table .rt-th'), { timeout: 120000 });
  const darkFig = await waitFor(page, () => {
    const gd = (() => { const r = document.getElementById('retention_dashboard-overall_plot'); return r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot'); })();
    return gd && gd._fullLayout && gd._fullLayout.paper_bgcolor === 'rgba(0, 0, 0, 0)';
  }, { timeout: 30000 });
  const fig = await figure();
  ok(darkFig, `a chart drawn in the dark has a clear background (${fig?.paper})`);
  ok(fig && fig.font !== '#444', `and light text (${fig?.font})`);
  const darkHead = await header();
  ok(darkHead === 'rgb(59, 55, 47)', `a table header reads the dark header token (${darkHead})`);
  // A table's grouped columns are tinted by a token with a dark value too.
  await waitFor(page, () => !!document.querySelector('#retention_dashboard-bands_harder .rt-tbody .rt-tr'), { timeout: 300000 });
  const darkBands = await readBands(page, 'retention_dashboard-bands_harder');
  const darkCell = darkBands?.columns.find((c) => c.group === 0)?.cell;
  ok(bandsFault(darkBands) === '' && darkCell === 'rgba(170, 160, 135, 0.09)',
     `a table's grouped columns read the dark band token (${bandsFault(darkBands) || darkCell})`);
  const bodyBg = await page.evaluate(() => getComputedStyle(document.body).backgroundColor);
  ok(bodyBg === 'rgb(22, 26, 24)', `the page is dark (${bodyBg})`);

  await page.click('.cedar-theme-toggle');
  ok(await mode() === 'light', 'the toggle switches back to light');
  const lightFig = await waitFor(page, () => {
    const gd = (() => { const r = document.getElementById('retention_dashboard-overall_plot'); return r?.classList.contains('js-plotly-plot') ? r : r?.querySelector('.js-plotly-plot'); })();
    return gd && gd._fullLayout && gd._fullLayout.paper_bgcolor === '#fff';
  }, { timeout: 10000 });
  ok(lightFig, `the chart gets back the colours the server drew (${(await figure())?.paper})`);
  ok(await header() === 'rgb(112, 104, 88)', 'the table header is the light header again');
  const lightBands = await readBands(page, 'retention_dashboard-bands_harder');
  const lightCell = lightBands?.columns.find((c) => c.group === 0)?.cell;
  ok(bandsFault(lightBands) === '' && lightCell === 'rgba(112, 104, 88, 0.1)',
     `and its grouped columns the light band token (${bandsFault(lightBands) || lightCell})`);
  ok(await page.evaluate(() => localStorage.getItem('cedar-theme')) === 'light', 'light is remembered as a choice too');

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
