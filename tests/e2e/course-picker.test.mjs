// The course box (M104). Course Dynamics, Enrollment and Waitlists ask for a
// course with one box, course_picker_input() filled by course_picker_choices():
// each course listed by its code and title, found by its code with or without
// the space and by its title (the server searches every course at each
// keystroke), a line over the list saying how to search it, "Loading
// courses…" until the server first fills it and "Searching…" while a search
// waits, what was typed meanwhile searched once it is filled, and the code as
// the value.
//
// Run against an app serving the source under test:
//   node tests/e2e/course-picker.test.mjs
import { launch, connect, waitFor, requireIds } from './lib.mjs';

const fail = [];
const ok = (cond, msg) => { if (!cond) fail.push(msg); console.log(`${cond ? 'ok  ' : 'FAIL'} ${msg}`); };

const BOXES = [
  { tab: 'course-dynamics', id: 'cr_course', multiple: false },
  { tab: 'enrollment', id: 'enrl_course', multiple: true },
  { tab: 'waitlists', id: 'waitlist-wl_course', multiple: true },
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
    const titled = listed.filter((o) => o.detail && !/^now /.test(o.detail));
    ok(titled.length > 0 && titled.every((o) => o.label === `${o.value} · ${o.detail}`),
       `${tag} a course is named by its code and title (${titled.slice(0, 2).map((o) => o.label)})`);
    for (const o of listed.filter((x) => /^now /.test(x.detail || ''))) {
      const course = o.detail.replace(/^now /, '');
      const before = listed.find((x) => x.order === o.order - 1);
      ok(before && (before.value === course || /^now /.test(before.detail || '')),
         `${tag} ${o.value} is listed after the course it became (${course})`);
    }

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
