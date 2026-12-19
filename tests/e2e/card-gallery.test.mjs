// Admin > Card Gallery (R/modules/card-gallery.R): every card the helpers in
// R/modules/ui-helpers.R draw, once each (docs/developers/shiny-modules.md,
// Cards; ISSUES M115).
//
// Asserts, in light and in dark: each card part is drawn alike wherever it is
// (an eyebrow, a figure, a label in a figure card and in a link card); the
// three sizes of figure are three, in order; a link card is drawn the same as
// a link and as a button, and nothing in a card is underlined; each tone sets
// its card apart; and every card's text reads against its own background.
// Screenshots: /tmp/cedar-card-gallery-light.png, -dark.png.
//
//   node tests/e2e/card-gallery.test.mjs

import { launch, connect, waitForSelector } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };
const NS = 'card_gallery-';

const { browser, page, jsErrors } = await launch({ width: 1400, height: 1000 });

// What a mode draws: each part's computed look, by where it sits.
const read = () => page.evaluate((ns) => {
  const look = (el, props) => { const s = getComputedStyle(el); return Object.fromEntries(props.map((p) => [p, s[p]])); };
  const text = ['fontSize', 'fontWeight', 'textTransform', 'letterSpacing', 'color'];
  const all = (sel) => [...document.querySelectorAll(sel)];
  const cards = all(`[id^="${ns}"] .stat-card, [id^="${ns}"] .link-card`);
  // The background a card's text is read against: its own, or its nearest
  // painted ancestor's.
  const bg = (el) => { for (let e = el; e; e = e.parentElement) { const c = getComputedStyle(e).backgroundColor; if (c && c !== 'rgba(0, 0, 0, 0)' && c !== 'transparent') return c; } return 'rgb(255, 255, 255)'; };
  return {
    eyebrows: all(`[id^="${ns}"] .card-eyebrow > span:first-child`).map((e) => look(e, text)),
    figures: {
      row: all(`#${ns}stat_cards .stat-card:not(.finding-card):not(.takeaway-card) > .stat-num`).map((e) => look(e, text)),
      link: all(`#${ns}link_cards .link-card .stat-num`).map((e) => look(e, ['fontSize', 'fontWeight'])),
      finding: all(`#${ns}finding_cards .finding-card .stat-headline .stat-num`).map((e) => look(e, ['fontSize', 'fontWeight'])),
      takeaway: all(`#${ns}takeaway_cards .takeaway-card > .stat-num`).map((e) => look(e, ['fontSize', 'fontWeight'])),
    },
    labels: {
      row: all(`#${ns}stat_cards .stat-card > .stat-lbl`).map((e) => look(e, ['fontSize', 'color'])),
      link: all(`#${ns}link_cards .link-card > .stat-lbl`).map((e) => look(e, ['fontSize', 'color'])),
    },
    asLink: (() => { const a = document.querySelector(`#${ns}link_cards a.link-card`); return a && look(a, ['backgroundColor', 'borderTopColor', 'borderTopWidth', 'paddingTop', 'paddingLeft', 'fontSize', 'color']); })(),
    asButton: (() => { const b = document.querySelector(`#${ns}link_cards button.link-card:not([aria-current])`); return b && look(b, ['backgroundColor', 'borderTopColor', 'borderTopWidth', 'paddingTop', 'paddingLeft', 'fontSize', 'color']); })(),
    underlined: cards.flatMap((c) => [c, ...c.querySelectorAll('*')])
      .filter((e) => getComputedStyle(e).textDecorationLine.includes('underline'))
      .map((e) => `${e.tagName}.${e.className}`),
    tones: Object.fromEntries(all(`#${ns}tone_cards .stat-card`).map((c) => [
      [...c.classList].find((k) => k.startsWith('stat-card--')) || 'none',
      { top: getComputedStyle(c).borderTopColor, bg: getComputedStyle(c).backgroundColor }])),
    base: (() => { const c = document.querySelector(`#${ns}stat_cards .stat-card`); return { top: getComputedStyle(c).borderTopColor, bg: getComputedStyle(c).backgroundColor }; })(),
    // Every figure, label and eyebrow, with the background it sits on.
    pairs: cards.flatMap((c) => [...c.querySelectorAll('.stat-num, .stat-lbl, .card-eyebrow > span, .link-card-title, .link-card-text, .stat-compare')]
      .map((e) => ({ what: `${e.className} in ${c.className}`, fg: getComputedStyle(e).color, bg: bg(e) }))),
    count: cards.length,
  };
}, NS);

const same = (rows, what) => {
  const keys = new Set(rows.map((r) => JSON.stringify(r)));
  ok(rows.length > 0 && keys.size === 1, `${what} are drawn alike (${rows.length} of them${keys.size > 1 ? `; ${[...keys].join(' | ')}` : ''})`);
};
const px = (v) => parseFloat(v);
const lum = (c) => {
  const [r, g, b] = (c.match(/[\d.]+/g) || []).slice(0, 3).map(Number).map((v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const contrast = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };

const check = async (mode) => {
  // A link card eases its background over 0.14s: read once every transition
  // the mode switch started has finished.
  await page.waitForFunction(() => document.getAnimations().filter((x) => x instanceof CSSTransition).length === 0,
                             { timeout: 10000 });
  const g = await read();
  console.log(`\n${mode}: ${g.count} cards`);
  ok(g.count >= 20, `the gallery draws its cards (${g.count})`);
  same(g.eyebrows, `${mode}: the eyebrows, in every kind of card,`);
  same(g.figures.row, `${mode}: a row's figures`);
  same([...g.figures.row.map((f) => ({ fontSize: f.fontSize, fontWeight: f.fontWeight })), ...g.figures.link],
       `${mode}: a figure in a row and in a link card`);
  same(g.figures.finding, `${mode}: a finding's figures`);
  same(g.figures.takeaway, `${mode}: the figures beside a chart`);
  const [row, finding, takeaway] = [g.figures.row[0], g.figures.finding[0], g.figures.takeaway[0]].map((f) => px(f?.fontSize));
  ok(row <= finding && finding < takeaway, `${mode}: three sizes of figure, in order (${row}, ${finding}, ${takeaway} px)`);
  same([...g.labels.row, ...g.labels.link], `${mode}: what a figure counts, in a row and in a link card,`);
  ok(g.asLink && JSON.stringify(g.asLink) === JSON.stringify(g.asButton),
     `${mode}: a link card is drawn the same as a link and as a button (${JSON.stringify(g.asLink)} | ${JSON.stringify(g.asButton)})`);
  ok(g.underlined.length === 0, `${mode}: nothing in a card is underlined (${g.underlined.join(', ')})`);
  for (const tone of ['critical', 'warning', 'info', 'success', 'neutral', 'reference', 'alert']) {
    const t = g.tones[`stat-card--${tone}`];
    ok(t && (t.top !== g.base.top || t.bg !== g.base.bg), `${mode}: tone ${tone} sets its card apart (${t?.top}, ${t?.bg})`);
  }
  const faint = g.pairs.filter((p) => contrast(p.fg, p.bg) < 4.5);
  ok(faint.length === 0, `${mode}: every card's text reads against its background, 4.5:1 or more (${faint.slice(0, 4).map((p) => `${p.what}: ${p.fg} on ${p.bg}, ${contrast(p.fg, p.bg).toFixed(2)}`).join('; ')})`);
  await page.screenshot({ path: `/tmp/cedar-card-gallery-${mode}.png`, fullPage: true });
};

try {
  await connect(page, { tab: 'card-gallery', expect: 'Card Gallery' });
  await page.evaluate(() => { try { localStorage.removeItem('cedar-theme'); } catch (e) {} });
  await connect(page, { tab: 'card-gallery', expect: 'Card Gallery' });
  await waitForSelector(page, `#${NS}link_cards .link-card`, { timeout: 60000 });
  await check('light');

  await page.click('.cedar-theme-toggle');
  await page.waitForFunction(() => document.documentElement.getAttribute('data-bs-theme') === 'dark', { timeout: 10000 });
  await check('dark');

  await page.click('.cedar-theme-toggle');
  await page.evaluate(() => { try { localStorage.removeItem('cedar-theme'); } catch (e) {} });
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
console.log('\nall passed; screenshots /tmp/cedar-card-gallery-light.png, /tmp/cedar-card-gallery-dark.png');
