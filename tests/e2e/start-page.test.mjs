// A saved start page (cedar_link_menu() in R/modules/ui-helpers.R, the
// start-page block in www/cedar-navigation.js) and the controls' colours.
//
// Asserts Home features its questions above the page cards, each a link that
// opens the page it names, with one in a wide box that changes each visit and
// is not repeated in the cards, and lists a card for Holds. Then that Home
// explains the start page and says none is set; the Dept
// Dashboard's link menu offers Copy link and Make this my start page; making
// it the start page keeps that link in this browser, names it on Home with a
// link and a Clear button, and opening CEDAR with nothing in the address goes
// there, while ?tab=home still opens Home; Clear returns CEDAR to Home. Also
// that a disabled run button is grey, not green, and the CEDAR title is gold.
// And the navigation bar's What's new link: shown to a browser that has not
// opened the Changelog, gone once it has, back when the changelog changes.
// And the announcement strip: shown when it holds an announcement, closed by
// its button and kept closed in this browser, shown again for a new one, and
// never past its last day.
//
//   node tests/e2e/start-page.test.mjs

import { launch, connect, waitFor, waitForIdle, BASE, expectNavigation } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

const { browser, page, jsErrors } = await launch({ width: 1400, height: 1000 });
const status = () => page.evaluate(() => document.getElementById('cedar_start_page_status')?.textContent.trim() || '');
const clearShown = () => page.evaluate(() => { const b = document.getElementById('cedar_start_page_clear'); return !!b && !b.hidden; });
const tabOf = () => page.evaluate(() => new URLSearchParams(window.location.search).get('tab'));

try {
  await connect(page, { tab: 'home' });
  await page.evaluate(() => { try { localStorage.removeItem('cedar-start-page'); } catch (e) {} });
  await connect(page, { tab: 'home' });
  const note = await page.evaluate(() => document.querySelector('.cedar-home-startpage')?.innerText || '');
  ok(/Make this my start page/.test(note), 'Home explains how to choose a start page');
  ok(/No start page is set/.test(await status()) && !(await clearShown()), `Home says none is set (${await status()})`);

  // The questions Home features (config/home_questions.yml): above the page
  // cards, each a question, the page that answers it and where on that page.
  // Those in the cards: the one in the wide box is hidden among them.
  const CARDS = '.cedar-home-questions-list > li:not(.is-hidden) .link-card';
  const questions = await page.$$eval(CARDS, (links) => links.map((a) => ({
    href: a.getAttribute('href') || '',
    text: a.querySelector('.link-card-title')?.innerText.trim() || '',
    topic: a.querySelector('.card-eyebrow')?.innerText.trim() || '',
  })));
  ok(questions.length >= 3 && questions.every((q) => /^\?tab=[a-z0-9-]+(&view=[a-z0-9-]+)?$/.test(q.href) && q.text.endsWith('?') && q.topic.length > 0),
     `Home features ${questions.length} questions, each under its topic and with its page`);
  ok(await page.evaluate(() => {
    const strip = document.querySelector('.cedar-home-questions');
    const intro = document.querySelector('.cedar-home-intro');
    const card = document.querySelector('.cedar-home-grid .link-card');
    const before = (a, b) => !!a && !!b && (a.compareDocumentPosition(b) & Node.DOCUMENT_POSITION_FOLLOWING) !== 0;
    return before(intro, strip) && before(strip, card);
  }), 'the questions sit between the introduction and the page cards');
  ok(await page.evaluate(() => !!document.querySelector('.cedar-home-grid .link-card[href="?tab=holds"]')), 'Home has a card for Holds');
  // The wide box: one question with its description, left out of the cards, and
  // another one on the next visit.
  const featured = () => page.evaluate(() => {
    const words = (sel) => [...document.querySelectorAll(sel)].filter((e) => e.offsetParent).map((e) => e.innerText.trim());
    return {
      titles: words('.cedar-home-feature .link-card-title'),
      text: words('.cedar-home-feature .link-card-text').join(' '),
      cards: words('.cedar-home-questions-list .link-card-title'),
      inBox: document.querySelectorAll('.cedar-home-feature').length,
    };
  });
  const box = await featured();
  ok(box.titles.length === 1 && box.titles[0].endsWith('?') && box.text.length > 60, `one question is featured, described (${box.titles})`);
  ok(!box.cards.includes(box.titles[0]), 'the featured question is not repeated in the cards');
  const visits = [box.titles[0]];
  for (let i = 1; i < box.inBox; i++) {
    await connect(page, { tab: 'home' });
    visits.push((await featured()).titles[0]);
  }
  ok(box.inBox >= 2 && new Set(visits).size === box.inBox, `each visit features another until all ${box.inBox} have been shown`);
  if (questions.length) {
    // The box names the page it opens, so its link is the one followed.
    const BOX = '.cedar-home-feature:not(.is-hidden)';
    const first = await page.$eval(BOX, (a) => ({
      href: a.getAttribute('href'), page: a.querySelector('.link-card-meta').innerText.trim().replace(/^Opens /, ''),
    }));
    expectNavigation(page);
    await Promise.all([
      page.waitForNavigation({ waitUntil: 'domcontentloaded', timeout: 60000 }),
      page.click(BOX),
    ]);
    await waitFor(page, () => !!(window.Shiny && Shiny.shinyapp && Shiny.shinyapp.isConnected && Shiny.shinyapp.isConnected()), { timeout: 180000, interval: 500 });
    await waitForIdle(page).catch(() => {});
    // The page itself, not the menu it sits in: a menu's own link is active too.
    const opened = await page.evaluate(() => (document.querySelector('#main_navbar .dropdown-item.active') ||
      document.querySelector('#main_navbar .nav-link.active:not(.dropdown-toggle)'))?.textContent.trim() || '');
    ok(`?tab=${await tabOf()}` === first.href.split('&')[0] && opened.length > 0 && first.page === opened,
       `the featured question opens the page it names (${first.page}; opened ${opened})`);
    await connect(page, { tab: 'home' });
  }

  const rgb = (sel) => page.evaluate((s) => { const el = document.querySelector(s); return el ? getComputedStyle(el).color : null; }, sel);
  ok((await rgb('.navbar .cedar-brand-home')) === 'rgb(199, 169, 107)', `the CEDAR title is lichen gold (${await rgb('.navbar .cedar-brand-home')})`);

  await connect(page, { tab: 'dept-dashboard' });
  const menu = await page.$('#dashboard_copy_url_menu');
  ok(!!menu, 'the Dept Dashboard has a link menu');
  await page.click('#dashboard_copy_url_menu');
  await waitFor(page, () => !!document.querySelector('.cedar-link-menu .dropdown-menu.show'));
  const items = await page.evaluate(() => [...document.querySelectorAll('.cedar-link-menu .dropdown-menu.show .dropdown-item')].map((a) => a.innerText.trim()));
  ok(items.join('|') === 'Copy link|Make this my start page', `the menu offers both (${items})`);
  await page.click('#dashboard_copy_url_home');
  const saved = await waitFor(page, () => { try { return !!localStorage.getItem('cedar-start-page'); } catch (e) { return false; } });
  const kept = saved ? JSON.parse(await page.evaluate(() => localStorage.getItem('cedar-start-page'))) : null;
  ok(kept && /^tab=dept-dashboard/.test(kept.query) && /^Dept Dashboard/.test(kept.label), `the link is kept, named (${kept?.label})`);

  // Opening CEDAR with nothing in the address goes to the start page.
  expectNavigation(page);
  await page.goto(BASE, { waitUntil: 'domcontentloaded', timeout: 60000 });
  await waitFor(page, () => !!(window.Shiny && Shiny.shinyapp && Shiny.shinyapp.isConnected && Shiny.shinyapp.isConnected()), { timeout: 180000, interval: 500 });
  await waitForIdle(page).catch(() => {});
  ok((await tabOf()) === 'dept-dashboard', `a bare address opens the start page (${await tabOf()})`);

  await connect(page, { tab: 'home' });
  ok((await tabOf()) === 'home', 'an address naming Home still opens Home');
  ok(/This browser opens CEDAR on Dept Dashboard/.test(await status()) && (await clearShown()),
     `Home names the start page and offers Clear (${await status()})`);
  await page.click('#cedar_start_page_clear');
  ok(/No start page is set/.test(await status()) && !(await clearShown()), 'Clear forgets it');
  expectNavigation(page);
  await page.goto(BASE, { waitUntil: 'domcontentloaded', timeout: 60000 });
  await waitFor(page, () => !!(window.Shiny && Shiny.shinyapp && Shiny.shinyapp.isConnected && Shiny.shinyapp.isConnected()), { timeout: 180000, interval: 500 });
  await waitForIdle(page).catch(() => {});
  ok(!(await tabOf()) || (await tabOf()) === 'home', `with none set, a bare address opens Home (${await tabOf()})`);

  // A run button that cannot be pressed is grey.
  await connect(page, { tab: 'course-dynamics' });
  const disabled = await page.evaluate(() => {
    const b = document.querySelector('button.btn-primary:disabled, button.btn-primary.disabled');
    if (!b) return null;
    const m = getComputedStyle(b).backgroundColor.match(/\d+/g).map(Number);
    return m;
  });
  ok(disabled && Math.max(...disabled.slice(0, 3)) - Math.min(...disabled.slice(0, 3)) < 16,
     `a disabled run button is grey (${disabled})`);

  // What's new, in the navigation bar: shown until this browser opens the
  // Changelog, and again once the changelog has changed.
  const whatsNew = () => page.evaluate(() => {
    const a = document.getElementById('cedar_whats_new');
    return a ? { shown: !a.hidden && a.checkVisibility(), stamp: a.dataset.stamp, text: a.textContent.trim() } : null;
  });
  await page.evaluate(() => { try { localStorage.removeItem('cedar-changelog-seen'); } catch (e) {} });
  await connect(page, { tab: 'home' });
  const unseen = await whatsNew();
  ok(unseen && unseen.shown && unseen.text === "What's new" && /^v\d+\.\d+\.\d+\/\d+$/.test(unseen.stamp),
     `the navigation bar says What's new to a browser that has not opened the Changelog (${JSON.stringify(unseen)})`);
  await connect(page, { tab: 'changelog' });
  const opened = await whatsNew();
  const seenStamp = await page.evaluate(() => localStorage.getItem('cedar-changelog-seen'));
  ok(opened && !opened.shown && seenStamp === unseen.stamp,
     `opening the Changelog takes it away and keeps what was seen (${seenStamp})`);
  await connect(page, { tab: 'home' });
  ok((await whatsNew())?.shown === false, 'it stays away on the next page');
  await page.evaluate(() => localStorage.setItem('cedar-changelog-seen', 'v0.0.0/1'));
  await connect(page, { tab: 'home' });
  ok((await whatsNew())?.shown === true, 'and comes back when the changelog has changed since');

  // The announcement strip, across the top of every page. The page's own
  // strip is given an announcement here (the shipped file usually has none),
  // and the page's script is asked what to do with it.
  const strip = () => page.evaluate(() => {
    const s = document.getElementById('cedar_announcement');
    return s ? { shown: !s.hidden && s.checkVisibility(), id: s.dataset.id } : null;
  });
  const announce = (id, until = '') => page.evaluate((i, u) => {
    const s = document.getElementById('cedar_announcement');
    s.dataset.id = i;
    s.dataset.until = u;
    s.querySelector('.cedar-announcement-text').textContent = 'The data refresh is late today.';
    window.cedarShowAnnouncement();
  }, id, until);
  await page.evaluate(() => { try { localStorage.removeItem('cedar-announcements-closed'); } catch (e) {} });
  await connect(page, { tab: 'home' });
  const asShipped = await strip();
  ok(asShipped && asShipped.shown === !!asShipped.id,
     `the strip is in the page, shown only when an announcement is set (${JSON.stringify(asShipped)})`);
  await announce('e2e-one');
  ok((await strip()).shown, 'an announcement shows across the top of the page');
  await page.click('#cedar_announcement .cedar-announcement-close');
  ok(!(await strip()).shown, 'its button closes it');
  await connect(page, { tab: 'dfw-rates' });
  await announce('e2e-one');
  ok(!(await strip()).shown, 'and it stays closed in this browser, on another page');
  await announce('e2e-two');
  ok((await strip()).shown, 'a new announcement shows to a browser that closed the last one');
  await announce('e2e-three', '2000-01-01');
  ok(!(await strip()).shown, 'one past its last day does not show');
  await announce('e2e-four', '2999-12-31');
  ok((await strip()).shown, 'one whose last day is ahead does');

  ok(jsErrors.length === 0, `no page errors (${jsErrors.join('; ')})`);
} catch (e) {
  fail.push(String(e));
  console.log(`FAIL ${e}`);
} finally {
  await page.evaluate(() => {
    try { ['cedar-start-page', 'cedar-changelog-seen', 'cedar-announcements-closed'].forEach((k) => localStorage.removeItem(k)); }
    catch (e) {}
  }).catch(() => {});
  await browser.close();
}

if (fail.length) {
  console.log(`\n${fail.length} failed`);
  process.exit(1);
}
console.log('\nall passed');
