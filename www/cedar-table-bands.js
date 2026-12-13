// Column groups are banded, on every table.
//
// A reactable with column groups (a heading over several columns, such as
// "Of those who left") says which columns a heading covers only by the
// heading's width. This file tints each group from its heading to its last
// row, so the columns under a heading read as one block and stand apart from
// the columns under none. Two groups side by side take two strengths of the
// tint, so each is its own block.
//
// Nothing is asked of the table's author: the script reads each table's own
// heading row (reactable marks a group's heading `rt-th-group`, a gap between
// groups `rt-th-group-none`, each with the number of columns it spans) and
// writes a rule for those columns into one stylesheet. A rule, not a class on
// the cells: rows drawn later (another page, another sort) are tinted with no
// further work. The colours are the stylesheet's tokens (--table-band-*), so
// they follow light and dark mode.
(function () {
  var STYLE_ID = 'cedar-table-bands';
  var ATTR = 'data-cedar-bands';
  var TONES = ['a', 'b'];
  var seen = {};        // table key -> the rule text written for it
  var nextKey = 1;
  var pending = false;

  // The groups of one table: [{ header: n, from: i, to: j, tone: 'a' | 'b' }],
  // positions counted from 1 as :nth-child() counts them.
  function groupsOf(headerRow) {
    var groups = [];
    var column = 1;
    var previousWasGroup = false;
    var tone = 0;
    Array.prototype.forEach.call(headerRow.children, function (cell, index) {
      var span = parseInt(cell.getAttribute('aria-colspan') || '1', 10) || 1;
      if (cell.classList.contains('rt-th-group')) {
        // A group beside another group takes the other strength.
        tone = previousWasGroup ? 1 - tone : 0;
        groups.push({ header: index + 1, from: column, to: column + span - 1, tone: TONES[tone] });
        previousWasGroup = true;
      } else {
        previousWasGroup = false;
      }
      column += span;
    });
    return groups;
  }

  function rulesFor(key, groups) {
    var root = '[' + ATTR + '="' + key + '"] > .Reactable > .rt-table';
    return groups.map(function (g) {
      var columns = ':nth-child(n+' + g.from + '):nth-child(-n+' + g.to + ')';
      var suffix = g.tone === 'b' ? '-strong' : '';
      return [
        root + ' > .rt-thead > .rt-tr-group-header > .rt-th:nth-child(' + g.header + ')' +
          ' { background-color: var(--table-band-group' + suffix + '); }',
        root + ' > .rt-thead > .rt-tr-header > .rt-th' + columns +
          ' { background-color: var(--table-band-header' + suffix + '); }',
        // :where() gives the cells' rule no weight, so a cell that is shaded
        // for what it says (a class of its own, an inline style) keeps its
        // shade over the band.
        ':where(' + root + ' > .rt-tbody > .rt-tr-group > .rt-tr > .rt-td' + columns + ',' +
          root + ' > .rt-tfoot > .rt-tr > .rt-td' + columns + ')' +
          ' { background-color: var(--table-band' + suffix + '); }'
      ].join('\n');
    }).join('\n');
  }

  function scan() {
    pending = false;
    var changed = false;
    var live = {};
    document.querySelectorAll('.Reactable > .rt-table > .rt-thead > .rt-tr-group-header').forEach(function (headerRow) {
      var holder = headerRow.closest('.Reactable').parentElement;
      if (!holder) return;
      var key = holder.getAttribute(ATTR);
      if (!key) { key = String(nextKey++); holder.setAttribute(ATTR, key); }
      var rules = rulesFor(key, groupsOf(headerRow));
      live[key] = rules;
      if (seen[key] !== rules) changed = true;
    });
    Object.keys(seen).forEach(function (key) { if (!(key in live)) changed = true; });
    if (!changed) return;
    seen = live;
    var style = document.getElementById(STYLE_ID);
    if (!style) {
      style = document.createElement('style');
      style.id = STYLE_ID;
      document.head.appendChild(style);
    }
    style.textContent = Object.keys(live).map(function (key) { return live[key]; }).join('\n');
  }

  function schedule() {
    if (pending) return;
    pending = true;
    window.requestAnimationFrame(scan);
  }

  // A table is drawn, redrawn with other columns, or removed: read again. The
  // observer is told of every change to the page, and a reading costs one
  // query, so it is asked for at most once a frame.
  function start() {
    new MutationObserver(schedule).observe(document.body, { childList: true, subtree: true });
    schedule();
  }
  if (document.body) start(); else document.addEventListener('DOMContentLoaded', start);
})();
