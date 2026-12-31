# CEDAR — Claude Code instructions

The complete development reference is maintained in a single canonical file and
imported here:

@AGENTS.md

Follow it: architecture layers, data tables, coding standards (no silent
fallbacks), module patterns and test infrastructure. Do not add project
documentation to this file. `AGENTS.md` holds rules only and is loaded into
every session, so keep it short: reasoning, measurements and history go on the
`docs/developers/` page it links, and a PR's details go in git.

`ISSUES.md` holds what is open in CEDAR as it exists, lettered by kind:
**D** defect (a wrong number or breakage), **E** enhancement, **F** feature,
**U** upkeep (code, tests, docs). Read it before trusting a surprising number,
and add a defect the moment you discover one, with the evidence and a
reproduction, so it never has to be diagnosed twice. A resolved entry is
deleted in the commit that resolves it, with every citation of its number.
`ROADMAP.md` holds strategy and ideas that still need design or a decision,
with an Inbox for untriaged ones; an item gets an E or F entry when work on it
starts.
