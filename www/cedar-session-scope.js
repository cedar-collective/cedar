// The session's college (cedar_carried_input() in R/modules/ui-helpers.R).
//
// The College a reader picks on one page is preselected on the next page they
// open that has a College control. It is a default and behaves like one:
//   - It is set when a page is shown, never on a hidden one, so no page does
//     work for a reader who has not opened it.
//   - Preselected only. Nothing runs until the reader presses the page's
//     button; until then a line under the controls says where it came from.
//   - A control the reader set themselves is theirs and is never changed, and
//     a page they ran with a carried college keeps it.
//   - A department picked in the same filter bar is the narrower scope: the
//     carried college is taken out, and it is not put into a bar that already
//     holds a department.
// It lasts as long as the page does: one session, this browser tab.
(() => {
  // How long after a page is shown the choice is put in. Shiny sends the
  // page's own messages (which tab is open, which outputs are on show) on the
  // next tick, and the server answers each message before reading the next. A
  // choice sent after them reaches the server after a page built ahead has
  // opened on its ready result (cedar_shown_scope()), so it is a preselection
  // there too and never what the page opens on.
  const AFTER_SHOWN_MS = 200;
  const chosen = {};            // what -> { values, labels, from }
  const own = new Set();        // ids of controls the reader set, or ran with
  const carried = new Set();    // ids of controls holding a carried, unused choice
  const seen = new Map();       // id -> the value last seen there, as a key
  let applying = false;

  const key = (values) => [...values].sort().join('\u0001');
  const valuesOf = (select) => {
    const v = select.selectize ? select.selectize.getValue() : [...select.selectedOptions].map((o) => o.value);
    return (Array.isArray(v) ? v : [v]).filter((x) => x !== null && x !== undefined && x !== '');
  };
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

  // Put the session's choice into the controls now on show.
  const apply = () => {
    document.querySelectorAll('[data-cedar-carry] select').forEach((select) => {
      const holder = select.closest('[data-cedar-carry]');
      const choice = chosen[holder.getAttribute('data-cedar-carry')];
      if (!choice || !select.selectize || !visible(holder) || own.has(select.id)) return;
      if (narrowerHolds(select, holder.getAttribute('data-cedar-carry'))) return;
      const offered = toLocal(select, choice.values)
        .filter((v) => Object.prototype.hasOwnProperty.call(select.selectize.options, v));
      if (key(offered) !== key(valuesOf(select))) set(select, offered);
      if (offered.length > 0) { carried.add(select.id); writeNote(select, choice, offered); }
      else { carried.delete(select.id); removeNote(select); }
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
    chosen[what] = { values: toShared(this, now), from: pageOf(this) };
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

  // Running a page with a carried choice makes it that page's own.
  document.addEventListener('click', (event) => {
    const button = event.target.closest && event.target.closest('.filter-actions .btn-primary');
    const bar = button && barOf(button);
    if (!bar) return;
    bar.querySelectorAll('[data-cedar-carry] select').forEach((select) => {
      if (!carried.has(select.id)) return;
      carried.delete(select.id);
      own.add(select.id);
      removeNote(select);
    });
  });

  document.addEventListener('shown.bs.tab', () => setTimeout(apply, AFTER_SHOWN_MS));
})();
