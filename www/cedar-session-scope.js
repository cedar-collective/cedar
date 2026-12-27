// The session's college (cedar_carried_input() in R/modules/ui-helpers.R).
//
// The College a reader picks on one page is put into the next page they open
// that has a College control, and that page runs with it:
//   - It is set when a page is shown, never on a hidden one, so no page does
//     work for a reader who has not opened it.
//   - Put in, it runs the page: its run button is pressed for the reader, so
//     what the page shows always matches its controls (user, 2026-12-21: a
//     College box holding a college over a page of every college's data was
//     the bug). A button still waiting for another choice is left alone, and
//     a line under the controls says where the college came from and what to
//     press.
//   - A control the reader set themselves is theirs and is never changed, nor
//     is a page the reader ran with a carried college. A page run for them
//     takes the next college carried to it, and runs again.
//   - A department picked in the same filter bar is the narrower scope: the
//     carried college is taken out, and it is not put into a bar that already
//     holds a department.
//   - A control with a value of its own for no college (the College page's
//     "All colleges", data-cedar-carry-none) holds that value when the
//     session has none, and that value is never carried to another page.
// It lasts as long as the page does: one session, this browser tab.
(() => {
  // How long after a page is shown the choice is put in. Shiny sends the
  // page's own messages (which tab is open, which outputs are on show) on the
  // next tick, and the server answers each message before reading the next. A
  // choice sent after them reaches the server after a page built ahead has
  // opened on its ready result (cedar_shown_scope()), which the run then
  // replaces.
  const AFTER_SHOWN_MS = 200;
  // How long after the choice is put in its page's button is pressed: the
  // control's new value goes to the server first, and a button that waits for
  // its inputs (cedar_requires()) has been enabled.
  const RUN_AFTER_MS = 60;
  const chosen = {};            // what -> { values, labels, from }
  const own = new Set();        // ids of controls the reader set, or ran with
  const carried = new Set();    // ids of controls holding a carried choice not yet run
  const ran = new Map();        // id -> the carried choice its page was run with for the reader, as a key
  let autoRun = false;          // a run this script pressed, not the reader
  const seen = new Map();       // id -> the value last seen there, as a key
  let applying = false;

  const key = (values) => [...values].sort().join('\u0001');
  const valuesOf = (select) => {
    const v = select.selectize ? select.selectize.getValue() : [...select.selectedOptions].map((o) => o.value);
    return (Array.isArray(v) ? v : [v]).filter((x) => x !== null && x !== undefined && x !== '');
  };
  // A control's own value for no choice, '' when it has none.
  const noneOf = (select) => select.closest('[data-cedar-carry]').getAttribute('data-cedar-carry-none') || '';
  // What a control holds of the shared choice: its values, less its value for none.
  const chosenIn = (select) => { const none = noneOf(select); return valuesOf(select).filter((v) => v !== none); };
  const labelOf = (select, value) => {
    const option = select.selectize && select.selectize.options[value];
    const field = select.selectize ? select.selectize.settings.labelField : 'label';
    return (option && option[field]) || value;
  };
  // The page a control is on: the outermost tab pane's name.
  const pageOf = (el) => {
    let pane = null;
    for (let p = el.closest('.tab-pane'); p; p = p.parentElement && p.parentElement.closest('.tab-pane')) pane = p;
    return pane ? (pane.getAttribute('data-value') || '') : '';
  };
  // A control that holds its own values for the shared codes says which is
  // which (Headcount: a college's name for its code).
  const localFor = (select) => {
    const raw = select.closest('[data-cedar-carry]').getAttribute('data-cedar-carry-values');
    if (!raw) return null;
    try { return JSON.parse(raw); } catch (e) { return {}; }
  };
  const toShared = (select, values) => {
    const local = localFor(select);
    if (!local) return values;
    const codes = Object.keys(local);
    return values.map((v) => codes.find((c) => local[c] === v)).filter((c) => c !== undefined);
  };
  const toLocal = (select, codes) => {
    const local = localFor(select);
    return local ? codes.map((c) => local[c]).filter((v) => v !== undefined) : codes;
  };
  const barOf = (el) => el.closest('.filters-compact');
  const runButton = (bar) => bar && bar.querySelector('.filter-actions .btn-primary');
  const visible = (el) => el.offsetParent !== null;

  const removeNote = (select) => {
    document.querySelectorAll('.cedar-carry-note').forEach((note) => {
      if (note.getAttribute('data-for') === select.id) note.remove();
    });
  };
  // "College chosen on Open Seats: AS. Press Find Seats to use it here."
  const writeNote = (select, choice, values) => {
    removeNote(select);
    const bar = barOf(select);
    if (!bar) return;
    const button = runButton(bar);
    // textContent: the words as written, whatever case the page's CSS shows them in.
    const press = button ? button.textContent.trim() : '';
    const name = (select.closest('[data-cedar-carry]').querySelector('label') || {}).textContent || '';
    const note = document.createElement('p');
    note.className = 'cedar-carry-note';
    note.setAttribute('data-for', select.id);
    note.textContent = name.trim() + ' chosen' + (choice.from ? ' on ' + choice.from : '') + ': ' +
      values.map((v) => labelOf(select, v)).join(', ') + '. ' +
      (press ? 'Press ' + press + ' to use it here.' : 'Not used here yet.');
    // Under the row that holds the page's button, or the control's own row.
    const row = (button && button.closest('.row')) || select.closest('.row');
    if (row && bar.contains(row)) row.insertAdjacentElement('afterend', note); else bar.appendChild(note);
  };
  const set = (select, values) => {
    applying = true;
    try { select.selectize.setValue(values); } finally { applying = false; }
    seen.set(select.id, key(valuesOf(select)));
  };
  const narrowerHolds = (select, what) => {
    const bar = barOf(select);
    return !!bar && [...bar.querySelectorAll('[data-cedar-carry-narrower="' + what + '"] select')]
      .some((s) => valuesOf(s).length > 0);
  };

  // Run the page a carried choice was put into, as the reader would: press its
  // button. The click below makes the choice the page's own and takes the line
  // away; a button that is disabled, or a bar with none, keeps the line.
  const run = (select) => setTimeout(() => {
    const button = runButton(barOf(select));
    if (!button || button.disabled || !visible(button) || !carried.has(select.id)) return;
    autoRun = true;
    try { button.click(); } finally { autoRun = false; }
  }, RUN_AFTER_MS);

  // Put the session's choice into the controls now on show, and run each page
  // not already showing it.
  const apply = () => {
    document.querySelectorAll('[data-cedar-carry] select').forEach((select) => {
      const holder = select.closest('[data-cedar-carry]');
      const choice = chosen[holder.getAttribute('data-cedar-carry')];
      if (!choice || !select.selectize || !visible(holder) || own.has(select.id)) return;
      if (narrowerHolds(select, holder.getAttribute('data-cedar-carry'))) return;
      const offered = toLocal(select, choice.values)
        .filter((v) => Object.prototype.hasOwnProperty.call(select.selectize.options, v));
      const now = key(offered);
      // With no college carried, a control with a value for none holds it.
      const none = noneOf(select);
      const holds = offered.length > 0 || !none ? offered : [none];
      if (key(holds) !== key(valuesOf(select))) set(select, holds);
      // Run unless the page already shows this choice: run with it for the
      // reader, or (a cleared choice) never run with one.
      if (ran.get(select.id) === now || (now === '' && !ran.has(select.id))) {
        carried.delete(select.id);
        removeNote(select);
        return;
      }
      carried.add(select.id);
      if (offered.length > 0) writeNote(select, choice, offered); else removeNote(select);
      run(select);
    });
  };

  // A reader's choice (or a link's) becomes the session's. Selectize reports a
  // change on the select itself, through jQuery.
  $(document).on('change', '[data-cedar-carry] select', function () {
    const now = valuesOf(this);
    if (applying) { seen.set(this.id, key(now)); return; }
    if ((seen.get(this.id) || '') === key(now)) return;   // its choices were rewritten; nothing was chosen
    seen.set(this.id, key(now));
    own.add(this.id);
    carried.delete(this.id);
    removeNote(this);
    const what = this.closest('[data-cedar-carry]').getAttribute('data-cedar-carry');
    chosen[what] = { values: toShared(this, chosenIn(this)), from: pageOf(this) };
  });

  // A department picked beside a carried college replaces it.
  $(document).on('change', '[data-cedar-carry-narrower] select', function () {
    if (applying || valuesOf(this).length === 0) return;
    const what = this.closest('[data-cedar-carry-narrower]').getAttribute('data-cedar-carry-narrower');
    const bar = barOf(this);
    if (!bar) return;
    bar.querySelectorAll('[data-cedar-carry="' + what + '"] select').forEach((select) => {
      if (!carried.has(select.id) || !select.selectize) return;
      set(select, []);
      carried.delete(select.id);
      removeNote(select);
    });
  });

  // A run takes the line away. The reader's own run with a carried choice
  // makes it that page's own; a run pressed for them notes what it ran with.
  document.addEventListener('click', (event) => {
    const button = event.target.closest && event.target.closest('.filter-actions .btn-primary');
    const bar = button && barOf(button);
    if (!bar) return;
    bar.querySelectorAll('[data-cedar-carry] select').forEach((select) => {
      if (!carried.has(select.id)) return;
      carried.delete(select.id);
      if (autoRun) ran.set(select.id, key(chosenIn(select))); else own.add(select.id);
      removeNote(select);
    });
  });

  document.addEventListener('shown.bs.tab', () => setTimeout(apply, AFTER_SHOWN_MS));
})();
