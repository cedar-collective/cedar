// The course box (M104). Course Dynamics, Enrollment and Waitlists ask for a
// course with one box, course_picker_input() filled by course_picker_choices():
// each course listed once, by the number it carries now and its title, found
// by its code with or without the space, by its title and by a number it
// carried before, which is not itself listed (the server searches every
// course at each keystroke), a line over the list saying how to search it,
// "Loading courses…" until the server first fills it and "Searching…" while a
// search waits, what was typed meanwhile searched once it is filled, and the
// code as the value. A page run for a course that carried an earlier number
// names it in its scope bar.
//
// Run against an app serving the source under test:
//   node tests/e2e/course-picker.test.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { launch, connect, waitFor, runAndWait, requireIds } from './lib.mjs';

// The earlier numbers of the renumberings the institution's file confirms, the
// latest first: an old number is in the terms the app loads only if it was
// replaced inside them. No field before `status` holds a comma. Among one
// term's, those found by a title that moved from one number to another come
// first: the schedule and the class list both carry them, where a subject
// Banner renamed on the class list alone (CCST for CCS) is on no schedule.
const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const renumbered = fs.readFileSync(
  path.join(repo, 'institution', process.env.CEDAR_INSTITUTION || 'unm', 'course_code_history.csv'), 'utf8')
  .split('\n').slice(1).map((line) => line.split(','))
  .filter((f) => f[0] === 'course' && f[6] === 'confirmed')
  .sort((a, b) => Number(b[3]) - Number(a[3]) || Number(b[5] === 'title_match') - Number(a[5] === 'title_match'))
  .map((f) => f[1]);

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

// Each box, its page's run button and where the page says what it counted.
const BOXES = [
  { tab: 'course-dynamics', id: 'cr_course', multiple: false, run: 'cr_generate_button', scope: 'cr_scope' },
  { tab: 'enrollment', id: 'enrl_course', multiple: true, run: 'enrl_button', scope: 'enrl_filter_summary' },
  { tab: 'waitlists', id: 'waitlist-wl_course', multiple: true, run: 'waitlist-wl_button', scope: 'waitlist-wl_earlier_numbers' },
];

const { browser, page, jsErrors } = await launch({ width: 1400, height: 1000 });

// Ask the server, as typing does: drop what the box holds, search, and wait
// for the server's answer to list `value`.
const search = async (id, query, value) => {
  await page.evaluate((i, q) => {
    const picker = document.getElementById(i).selectize;
    picker.clearOptions();
    picker.onSearchChange(q);
  }, id, query);
  return waitFor(page, (i, v) => !!document.getElementById(i)?.selectize?.options[v],
                 { timeout: 60000, interval: 200, args: [id, value] });
};

try {
  for (const box of BOXES) {
    await connect(page, { tab: box.tab });
    // Every page's controls are drawn with the app: the three boxes are always there.
    await requireIds(page, ['cr_course', 'enrl_course', 'waitlist-wl_course']);
    const tag = `${box.tab}:`;

    const setup = await page.evaluate((i) => {
      const picker = document.getElementById(i).selectize;
      return {
        picker: !!document.getElementById(i).closest('.cedar-course-picker'),
        searchField: picker.settings.searchField,
        maxOptions: picker.settings.maxOptions,
      };
    }, box.id);
    ok(setup.picker && [].concat(setup.searchField).join(',') === 'search',
       `${tag} the box is the course box (${JSON.stringify(setup)})`);

    // The list the box opens with: courses by code and title.
    const filled = await waitFor(page, (i) => Object.keys(document.getElementById(i)?.selectize?.options || {}).length > 0,
                                 { timeout: 60000, interval: 250, args: [box.id] });
    ok(filled, `${tag} the box lists courses as it opens`);
    const listed = await page.evaluate((i) => Object.values(document.getElementById(i).selectize.options)
      .map((o) => ({ value: o.value, label: o.label, detail: o.detail, order: o.order })), box.id);
    ok(listed.length <= setup.maxOptions, `${tag} it lists at most ${setup.maxOptions} (${listed.length})`);
    const titled = listed.filter((o) => o.detail);
    ok(titled.length > 0 && titled.every((o) => o.label === `${o.value} · ${o.detail}`),
       `${tag} a course is named by its code and title (${titled.slice(0, 2).map((o) => o.label)})`);
    ok(!listed.some((o) => /^now /.test(o.detail || '')),
       `${tag} no earlier number is listed beside the course it became`);

    // An earlier number finds its course, listed under the number it carries
    // now. The schedule and the class list each carry their own earlier
    // codes, so the first of the file's that this box's table holds is read.
    let earlier = null;
    for (const from of renumbered.slice(0, 25)) {
      const bare = from.replace(/\s+/g, '').toLowerCase();
      await page.evaluate((i, q) => {
        const picker = document.getElementById(i).selectize;
        picker.clearOptions();
        picker.onSearchChange(q);
      }, box.id, bare);
      const hit = await waitFor(page, (i, q) => Object.values(document.getElementById(i)?.selectize?.options || {})
        .some((o) => (o.search || '').split(' ').includes(q)), { timeout: 5000, interval: 200, args: [box.id, bare] });
      if (!hit) continue;
      earlier = await page.evaluate((i, q, code) => {
        const options = Object.values(document.getElementById(i).selectize.options);
        const course = options.find((o) => (o.search || '').split(' ').includes(q));
        return { from: code, course: course.value, listedItself: options.some((o) => o.value === code) };
      }, box.id, bare, from);
      break;
    }
    ok(earlier && earlier.course !== earlier.from && !earlier.listedItself,
       `${tag} an earlier number finds its course and is not listed itself (${JSON.stringify(earlier)})`);
    box.earlier = earlier;
    await page.evaluate((i) => document.getElementById(i).selectize.clearOptions(), box.id);

    // The longest title among them, so few courses share it.
    const course = titled.sort((a, b) => b.detail.length - a.detail.length)[0];
    if (!course) continue;
    const bare = course.value.replace(/\s+/g, '').toLowerCase();
    ok(await search(box.id, bare, course.value), `${tag} "${bare}" finds ${course.value}`);
    ok(await search(box.id, course.detail.toLowerCase(), course.value),
       `${tag} its title, "${course.detail}", finds ${course.value}`);

    // Drawn in the list by its code and then its title, under the line that
    // says how to search.
    const drawn = await page.evaluate((i, v) => {
      const picker = document.getElementById(i).selectize;
      picker.open();
      picker.refreshOptions(true);
      const root = picker.$dropdown[0];
      const option = [...root.querySelectorAll('.option')].find((el) => el.dataset.value === v);
      const header = root.querySelector('.selectize-dropdown-header')?.innerText || '';
      const text = {
        code: option?.querySelector('.cedar-course-code')?.innerText || '',
        detail: option?.querySelector('.cedar-course-detail')?.innerText || '',
        header,
      };
      picker.close();
      return text;
    }, box.id, course.value);
    ok(drawn.code === course.value && drawn.detail === course.detail,
       `${tag} the list draws the code and then the title (${drawn.code} | ${drawn.detail})`);
    ok(/with or without its space/.test(drawn.header) && /first \d+ that match/.test(drawn.header),
       `${tag} a line over the list says how to search it (${drawn.header})`);

    // Picked, the value is the code; a box of one course shows its title too.
    await page.evaluate((i, v, m) => document.getElementById(i).selectize.setValue(m ? [v] : v),
                        box.id, course.value, box.multiple);
    const picked = await waitFor(page, (i, v) => {
      const value = window.Shiny?.shinyapp?.$inputValues?.[i];
      return Array.isArray(value) ? value.includes(v) : value === v;
    }, { timeout: 15000, interval: 200, args: [box.id, course.value] });
    ok(picked, `${tag} the box sends the code (${course.value})`);
    const item = await page.evaluate((i) => {
      const el = document.getElementById(i).selectize.$control[0].querySelector('.item');
      return { text: el?.innerText.trim() || '', title: el?.getAttribute('title') || '' };
    }, box.id);
    const expected = box.multiple ? course.value : course.label;
    ok(item.text === expected && item.title === course.label,
       `${tag} the picked course shows as ${box.multiple ? 'its code, the title on hover' : 'its code and title'} (${item.text})`);
    await page.evaluate((i) => document.getElementById(i).selectize.clear(), box.id);

    // Waiting on the app, the box says so, after a moment: until the server
    // first fills it, and while a search waits.
    ok(!(await page.evaluate((i) => document.getElementById(i).selectize.$wrapper[0]
                                       .classList.contains('cedar-course-picker-waiting'), box.id)),
       `${tag} once filled, the box no longer says it is loading`);
    const said = await page.evaluate(async (i) => {
      const control = document.getElementById(i).selectize.$wrapper[0];
      const read = async (cls) => {
        control.classList.add(cls);
        await new Promise((r) => setTimeout(r, 700));
        // A computed style is live: read it before the class comes off.
        const after = getComputedStyle(control, '::after');
        const text = `${after.content} ${after.opacity}`;
        control.classList.remove(cls);
        return text;
      };
      return { waiting: await read('cedar-course-picker-waiting'), loading: await read('loading') };
    }, box.id);
    ok(/Loading courses/.test(said.waiting) && / 1$/.test(said.waiting) && /Searching/.test(said.loading) && / 1$/.test(said.loading),
       `${tag} it says when it waits on the app (${said.waiting}; ${said.loading})`);

    // What was typed while the box waited is searched once it is filled.
    await page.evaluate((i, q) => {
      const picker = document.getElementById(i).selectize;
      picker.clearOptions();
      picker.$wrapper.addClass('cedar-course-picker-waiting');
      picker.$control_input.val(q);
      picker.trigger('load', []);
    }, box.id, bare);
    const caught = await waitFor(page, (i, v) => !!document.getElementById(i)?.selectize?.options[v],
                                 { timeout: 60000, interval: 200, args: [box.id, course.value] });
    ok(caught, `${tag} "${bare}", typed while the box waited, is searched once it is filled`);
    await page.evaluate((i) => {
      const picker = document.getElementById(i).selectize;
      picker.$control_input.val('');
      picker.close();
    }, box.id);

    // Run for the course an earlier number found: the page's scope bar names
    // that number as counted with it. textContent: the chip's key is drawn in
    // capitals by its style.
    if (!box.earlier) continue;
    const renamed = box.earlier.course;
    ok(await search(box.id, renamed.replace(/\s+/g, '').toLowerCase(), renamed), `${tag} ${renamed} is listed`);
    await page.evaluate((i, v, m) => document.getElementById(i).selectize.setValue(m ? [v] : v),
                        box.id, renamed, box.multiple);
    await waitFor(page, (i, v) => [].concat(window.Shiny?.shinyapp?.$inputValues?.[i] || []).includes(v),
                  { timeout: 15000, interval: 200, args: [box.id, renamed] });
    await runAndWait(page, box.run);
    const chip = await page.evaluate((i) => [...document.querySelectorAll(`#${i} .scope-chip`)]
      .map((el) => ({ key: el.querySelector('.scope-chip-key')?.textContent || '',
                      val: el.querySelector('.scope-chip-val')?.textContent || '' }))
      .find((c) => c.key === 'Includes earlier numbers'), box.scope);
    ok(chip && chip.val.includes(`${box.earlier.from} (`),
       `${tag} run for ${renamed}, the scope bar says it includes ${box.earlier.from} (${JSON.stringify(chip)})`);

    // A link copied before the box listed current numbers only names the
    // earlier one. It opens on the course that number became and runs, with
    // no other field in the link (Enrollment lost such a course: I146).
    await connect(page, { tab: box.tab, search: `tab=${box.tab}&course=${encodeURIComponent(box.earlier.from)}&autorun=true` });
    const linked = await waitFor(page, (i, v, sc) => {
      const held = [].concat(window.Shiny?.shinyapp?.$inputValues?.[i] || []).includes(v);
      const ran = [...document.querySelectorAll(`#${sc} .scope-chip-key`)]
        .some((el) => el.textContent === 'Includes earlier numbers');
      return held && ran;
    }, { timeout: 120000, interval: 500, args: [box.id, renamed, box.scope] });
    ok(linked, `${tag} a link naming ${box.earlier.from} opens on ${renamed} and runs`);
  }
  ok(jsErrors.length === 0, `no page errors (${jsErrors.join('; ')})`);
} catch (e) {
  fail.push(String(e));
  console.log(`FAIL ${e}`);
} finally {
  await browser.close();
}

if (fail.length) {
  console.log(`\n${fail.length} check(s) failed`);
  process.exit(1);
}
console.log('\nall course-box checks passed');
