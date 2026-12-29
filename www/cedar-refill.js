// A picker whose list the server rewrites keeps what the reader picked
// (cedar_refilled_input() in R/modules/ui-helpers.R; ISSUES I154).
//
// Shiny's own refill (updateSelectizeInput(server = TRUE)) empties the box,
// loads the new list, then puts back the choice the server knew when it sent
// the refill. A choice made since then is lost, and the server is told the box
// is empty in between. Here the box keeps its list and its choice until the new
// list has arrived; then the list is swapped in one step, and what the box holds
// at that moment stays if the new list offers it. So the refill's own `selected`
// is not read: a picker the server gives a choice to is not marked.
(() => {
  const turns = new WeakMap();   // select -> its newest refill
  const ask = (select, url, query) => {
    const settings = select.selectize.settings;
    // What Shiny's own request sends (selectizeJSON() reads it).
    return $.ajax({ url, type: 'GET', data: {
      query, field: JSON.stringify([settings.searchField]), value: settings.valueField,
      conju: settings.searchConjunction, maxop: settings.maxOptions,
    } });
  };

  $(document).on('shiny:updateinput', '[data-cedar-refill="keep"] select', function (event) {
    const select = this;
    const message = event.message || {};
    if (!select.selectize || !message.url) return;
    event.preventDefault();
    const turn = {};
    turns.set(select, turn);
    ask(select, message.url, '').done((rows) => {
      if (turns.get(select) !== turn) return;   // a newer refill is on its way
      const box = select.selectize;
      const before = box.items.slice();
      box.clear(true);
      box.clearOptions(true);
      box.addOption(rows);
      box.settings.load = (query, callback) => {
        ask(select, message.url, query).done(callback).fail(() => callback());
      };
      const kept = before.filter((v) => Object.prototype.hasOwnProperty.call(box.options, v));
      box.setValue(kept, true);
      box.refreshOptions(box.isOpen);
      if (kept.length !== before.length) $(select).trigger('change');
    });
  });
})();
