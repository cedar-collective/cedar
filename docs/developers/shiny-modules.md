---
title: Shiny Module Detail
parent: Developer Guide
nav_order: 26
---

# Shiny Module Detail

`R/modules/degree-explorer.R` mounts `degreeExplorerUI/Server(id, catalog, roadmaps)`
at Pathways > Degree Explorer. It displays one adaptive semester board
(`degree_semester_board()`, in the same file) with `www/cedar-roadmap.css` and
`www/cedar-roadmap.js`. Math and English starting points redraw immediately;
URL state restores them and the copy button shares them. A tile click opens the
standard `cedar_info_modal()`, rendered by the server from
`degree_roadmap_tile_detail()`; the script handles hover previews and connectors
only, reading every chain from the board's JSON payload.
`observedCoursePathsUI(id, campuses)` and
`observedCoursePathsServer(id, students, population, population_opt, description, edges, programs, dims, courses, course_codes, boards)`
are mounted under Pathways > Course paths. `population`, `population_opt` and
`description` are reactives from the shared population selector. `pathwaysUI()`
also receives `course_campus_choices`; `pathwaysServer()` receives `edges`.
Course counts retain delivery campus and enrolled term; every section reads one
arrival (first-time or transfer) at a time.

The long-form companion to the Shiny Module Pattern section of `AGENTS.md`: table and plot gotchas, selectize/CSS traps, the shareable-URL registry, and the page-structure heading contract.

## Module UI Gotchas From Cancellations

**Tables are user interfaces, not raw cone dumps.**
- Keep the cone return contract broad enough for analysis, but make each Shiny table choose an explicit display-column order.
- Put workflow/context columns first: campus, college, term, course, title, CRN/section, then metrics/dates.
- If users ask to hide fields, hide them in the module display `select()`, not by removing them from the cone output.
- If one `make_reactable()` helper serves multiple table shapes, either pass table-specific `columns =` or filter the column definitions before calling `reactable()`:
```r
columns <- columns[names(columns) %in% names(df)]
```
Reactable errors if `columns` includes names not present in `data`.
- For narrow inspection tables, use `fullWidth = FALSE` so striped rows do not stretch across the whole viewport. Keep wide raw-data tables full width.
- Sort inspection tables in the order users scan them. For trend backing tables, prefer chronological term, then descending count, then label.
- **A Course column keyed on `course_id` uses `course_code_cell(code, former_codes, onclick = NULL)`** (`ui-helpers.R`): the code in the table's weight, a drill link when `onclick` is given, and the course's former codes with their terms beneath it (`also SOC 371 (Spring 2020)`), from the `former_codes` column the cone returns (`course_former_code_spans()`); hide that column with `colDef(show = FALSE)`. Regstats and Waitlists use it.
- **A balance table is `cedar_alike_block()`** (`ui-helpers.R`): one table for every observational comparison (Course Dynamics > Downstream's comparisons and the instructor check), a row per measured characteristic from `compute_balance()` with each group's value, the standardized difference and its band, and the verdict sentence above it (`cedar_balance_verdict()`). A characteristic measured after the outcome joins it as a `described` row with no difference, never as a second table. It sits in the view's last section, `downstream_trust_section()` ("How Far to Trust It").
- **Part-of-Term columns use the shared `cedar_pot_coldef()` helper** (`ui-helpers.R`), never a hand-rolled colDef. It renders `1` → "Full", blank/`NA` → "—", and half/nonstandard terms (`1H`, `2H`, `INT`, …) in semibold, so the label and cell treatment stay identical across tabs (regstats, seatfinder, cancellations, …). Any new table with a `part_term` column should call it.
- **`cedar_tbl_theme` uppercases every header** (`textTransform: uppercase`). A header that must keep mixed case — e.g. "PoT" rather than "POT" — has to override it with `headerStyle = list(textTransform = "none")` on its colDef. `cedar_pot_coldef()` already does this; hand-rolled colDefs that set `name = "PoT"` will silently render "POT".

**Plotly is preferred when hover detail matters.**
- CEDAR already loads `plotly`; use `plotlyOutput()` / `renderPlotly()` for charts where users need tooltips or dense drill-down detail.
- Keep chart labels quiet. Use `hovertext = ~...` plus `hoverinfo = "text"` for tooltip-only content. Do not use `text = ~...` unless you actually want labels printed on the plot; Plotly may render it visibly on bars.
- For stacked plots with many departments/units, show the top N units and collapse the rest to `"Other"` for color readability. Put the `"Other"` breakdown in hover text and expose the plotted data in a table underneath.
- Strip names from vectors before sending them to Plotly or Shiny JSON when they are intended as arrays:
```r
term_levels <- pull(df, term_label) |> unname()
colors <- as.list(unname(palette[seq_along(unit_levels)]))
names(colors) <- unit_levels
```
Named atomic vectors can trigger jsonlite warnings such as `Input to asJSON(keep_vec_names=TRUE) is a named vector`.
- Use lists, not named atomic vectors, for UI choice objects or JSON payloads when they need object semantics. Example: `choices = as.list(dept_choices)`.

**Selectize and CSS need special care.**
- Prefer shared UI helpers and existing CSS classes (`filter_bar`,
  `filter_scope_stripe`, `scope-bar`, `section_block`, `cedar_tbl_theme`,
  etc.) over tab-local styling. Do not fix layout glitches with inline
  `style =` attributes or one-off CSS classes unless there is no reusable
  pattern; if a new visual pattern is genuinely needed, add/extend a shared
  helper or generic CSS rule and migrate the caller to it.
- Shiny/selectize copies Bootstrap classes onto generated wrappers and dropdowns. A selectize dropdown can have both `.selectize-dropdown` and `.form-control`.
- Do not style all `.filters-compact input[type=text]`; Selectize's tiny internal search input is also a text input and will become a stray bordered one-line box.
- Filter-bar form-control rules should exclude both Selectize wrappers and Selectize dropdowns:
```css
.filters-compact .form-control:not(.selectize-control):not(.selectize-dropdown) { ... }
```
- Reset Selectize internals separately:
```css
.selectize-control.form-control { border: none; padding: 0; background: transparent; }
.selectize-dropdown.form-control { height: auto; padding: 0; }
.selectize-input > input { border: none; padding: 0; box-shadow: none; }
```
- When CSS differs across tabs, inspect the live generated DOM. The same Shiny input type can render with different copied classes depending on `selectInput()` vs `selectizeInput()` and module/server-side setup.
- **Never hide an empty output with `display: none`** (`#x:empty { display: none; }`). Shiny suspends an output it sees as hidden and never renders it, so it stays empty and hidden for good. That rule kept Low Enrollment's summary cards and banner from ever appearing until 2026-10-23. Collapse it to zero height instead (no margin, padding or min-height).

**Loading and empty states.**

### How a page loads

Every page loads the same way, so a reader never has to learn a page's
waiting. A page is one of three kinds, and each kind has one behaviour:

| Kind | Pages | Before results | While results load |
|---|---|---|---|
| **Opens with results**: it reads a scope as it opens, its own default or a carried one | College (on every college at once), DFW Rates, Course Formats, Course Pairs, Retention, Graduation, Holds, Projections; Course Dynamics' Topics, Other Courses and Downstream subtabs | grayed from the first frame it shows (`open_on_show = TRUE`) | grayed |
| **Waits for a choice**: it reads nothing until the reader picks and runs | Gen Ed, Headcount, Open Seats, Waitlists, Low Enrollment, Cancellations, Dept Dashboard, Dept Trends, Enrollment, Course Dynamics, Pathways | its prompt where the results go (`empty_state()`; `cedar_until_run()` where the sections are static), never its sections standing empty | grayed, from the press |
| **Computes nothing slow**: no overlay | Home, Degree Explorer, Catalog Issues, Data & Usage, Changelog | what it shows | (none) |

"Grayed" is the page's `cedar_loading_overlay()`: the spinner, its estimate
and a running count, over the results area. It opens on a press of the run
button (named by its full id, `ns("cf_button")`), on a change of a
`trigger_input`, when a page that opens with results is first shown, and
whenever the server starts work (`cedar_with_loading()`, a shared result
built in `cedar_shared_result_loading()`). It closes only when the server is
idle and stays idle for a moment: after the server's completion when it
announced work, and otherwise after the server has answered once since the
overlay opened (a result built ahead, a press that changed nothing). So
outputs still on their way stay covered, a result built ahead is drawn behind
the overlay like one built now, and no overlay waits for a completion nobody
sends. Work a run starts after its first results (Course Formats'
comparison) is read behind the same overlay, with its own label. A chart or
table placed in the page during a run (inside a `renderUI()`, which asks for
its value a cycle later) is waited for, at most five seconds once the server
is quiet; after a run, a chart drawn by a switch or a subtab never reopens
the overlay. As it fades, the overlay lets clicks through to the page.
`waitForIdle()` in the browser suites waits for no overlay over the page, so
a suite never clicks a page a person could not.

A switch that only redraws (a radio over what is drawn) opens nothing; the
chart redraws in place on one scale ([one scale across a
switch](#one-scale-across-a-switch)). The rules are held by
`tests/testthat/test-architecture.R` (a run button by its full id; a page that
reads an opening scope is `open_on_show` or `cedar_until_run()`) and by
`tests/e2e/page-loading.test.mjs`, which opens every page on the navigation
bar and fails on any frame that shows an empty chart without the overlay over
it, on an overlay left open, and on a press that does not gray the page.

A new page picks its kind and says so in its overlay call. An exception (a
page that shows results without the overlay, or a kind not above) is listed
in this table with its reason.

- Center loading overlays with a fixed-position overlay selector for the module ID.
- Nested modules must pass `session$ns(NULL)` to `signal_load_complete()` so
  its custom-message channel matches the full ID passed to the UI overlay.
  Custom messages do not inherit Shiny's input/output namespaces. Verify that
  the overlay actually closes after success and validation failure (I31).
- **A wait is shown where the reader is.** An overlay inside a hidden subtab is
  not on screen. A view that another view runs for it (Downstream's At a
  Glance runs Against Non-Takers and Next Courses) opens the page's overlay
  for that run, with its own label, and its own overlay only on its own subtab
  (`page_overlay =`; I82). Runs may follow one another behind one overlay: a
  run that starts as the one before ends keeps it open.
- An overlay that is already on screen when the page arrives (an autorun
  link's, or `open_on_show`) says what one opened by a button says: the
  estimate embedded at start, then how long it has been working (I83).
- **Nothing table-sized runs when a session starts.** R answers one request at
  a time, so what a module's server does as a session opens is waited for on
  every page, and a deep link's run starts only after it. Choices that are the
  same for every session are built once (`global.R`, or
  `cedar_shared_result()`); work that reads a whole table waits for its own
  page (I80).
- Always show a clear blue info callout when a run succeeds but returns no rows for the selected criteria. If a secondary tab intentionally ignores one filter (e.g., Trends ignoring exact term codes), do not hide useful secondary results just because the primary table is empty.

**User-facing polish review.**
Before marking a release-polish item complete, check the rendered app, not just
the code. The review pass should confirm:

- chart legends, labels, hover text, and dense plots are readable with no obvious
  overlap;
- scope notes or blue explanation panels are visible near non-obvious
  calculations, filters, denominators, and exclusions;
- empty states say what is missing and what the user can change;
- each tab or subtab opens with a clear first answer before optional detail;
- modals use shared title, close, confirmation, and error wording patterns;
- under a chart only the chart shows: its table, guides and caveats are in
  folds ([below a chart](#below-a-chart));
- users do not have to read the docs to understand a basic calculation
  difference visible on the page.

**Prose width uses character measures, not viewport percentages.** CEDAR's app
canvas is fluid, so `70%` or `80%` becomes too wide on a large monitor and too
narrow inside a smaller panel. Use the shared tokens and semantic classes in
`www/cedar-custom.css`:

- `--prose-measure-brief` (`105ch`) for short subtab introductions and hints;
- `--prose-measure-standard` (`90ch`) for ordinary dashboard explanations;
- `--prose-measure-long` (`80ch`) for sustained methodology/help reading.

Apply a measure to the text, never to a wrapper that also contains tables,
plots, filter strips, or cards. Those data/layout containers normally use the
full available width. Prefer `.cedar-lead`, `.cedar-body`, `.text-hint`, or the
explicit `.cedar-prose-*` utilities over a new `max-width` literal.

**Input values must match actual data values.** Always check the data parser (`R/data-parsers/transform-to-cedar.R`) or existing filter usage before hardcoding `choices =` in a `selectInput`. Display labels and data values often differ — e.g., the Level field stores `"lower"`, `"upper"`, `"grad"` in the data, not `"undergrad"`. If a UI label like "Undergrad" maps to multiple data values, do the mapping in the server (`opt$level <- c("lower", "upper")`), not in the `choices` vector.

**Refactoring strategy for existing tabs:**
- Do not refactor the remaining inline server.R tabs unless touching them for a separate reason. The `enrl_data` reactive feeds 8+ output handlers and has non-obvious shared state.
- Headcount has been extracted to `R/modules/headcount.R` — use it (with pathways.R) as the extraction template. See `ROADMAP.md` for the recommended extraction order of the remaining inline surfaces.

## Results shared by every session, and built ahead

The app is one R process, and R answers one request at a time: while one
session builds a page, every other session waits. A result that is the same for
everyone (the tables are fixed for the life of the process) is therefore built
once and shared: `cedar_shared_result(key, build)` (`R/modules/ui-helpers.R`),
called inside a plain reactive after its `req()`. `key` is a list of every
input that changes the result, with the result's name first. Only a built
value is stored; a build that fails stores nothing and is tried again
(ISSUES I75 is what `bindCache(cache = "app")` did instead).

**A development machine builds nothing ahead.** `cedar_preload_pages <- FALSE`
in its `config/shiny_config.R` (the file is each machine's own; the template
documents the setting) hands `ahead = FALSE` to
`cedar_preload_shared_results()`: the app is ready once the data is loaded,
about two minutes on a laptop where the fifty jobs made it ten, and each page
builds when first opened. Production leaves it unset and builds ahead. To
check a change to a job or its key locally, set it to TRUE for that restart.

A result that depends on what the reader picked is shared the same way, with
the pick in the key. Course Dynamics > Downstream keeps each course's three
comparisons (`course_cohort`, `later_course`, `course_sequence`: the course,
the campuses and every setting are the key) and what they start from (the
later-course list, the settings Against Non-Takers opens on), so the first
session to open a course builds them behind the overlay and every later
session reads them with no wait (ISSUES M72). A page whose result is assembled from parts, each caught
on its own, passes `keep =`: a result that lost a part to an error is shown to
the session that built it and is not stored, so the next reader builds it
whole. The caught error itself goes through `cedar_notify_caught()`, which
tells the reader and writes the log: a notice closes by itself, and a page
left empty by a caught error otherwise leaves nothing to find (ISSUES I85).

Sharing leaves one wait: the first person to open the page after each restart
(every morning's refresh, every deploy) pays for the build, and so does
everyone else using the app at that moment. Where the page opens on the same
view for everyone, that build is done ahead instead:
`cedar_preload_shared_results(jobs)`, called at the end of `global.R`, builds a
list of jobs in the background once the app is running. A job is
`list(key, build)`, with `keep` where the page passes one.

Graduation is the pattern (`R/modules/graduation.R`):

- `graduation_payload_job()`, `graduation_groups_job()` and their siblings make
  a result's key and build for a scope. The server's reactives call them, and so does
  `graduation_preload_jobs()` for the opening scope. **One function makes the
  job for both**, so the result built ahead is the one the page asks for; a
  key written twice drifts, and the preload then builds something nobody reads.
- The page opens on that scope with no click: `cedar_shown_scope()` reads the
  controls once as the tab first opens, then only on its run button.
- The opening scope is `graduation_default_scope()`, which the UI's `selected =`
  values also read. The scope is put in one form before it becomes a key
  (`graduation_page_scope()`: campuses sorted, the line a number), so the same
  campuses picked in another order share one result.
- What several results read is its own shared result. Who left and who passed
  the credit ceiling are 85% of a tab's build and do not depend on the tab's
  group, so they are built once for a level and its campuses
  (`graduation_scope_parts()`), and each group's tab and the three-group view
  are built over them (`build_graduation_dashboard(parts =)`, which refuses
  parts counted under another scope). The students enrolled each fall are
  shared the same way (`graduation_standing_job()`), by the three-group view
  and the middle tab's past-120 sections.
- A tab builds its result when it is the open one (its `active` reactive), so
  a scope run on one tab does not build the others for no reader.

How the runner behaves, and why:

- The jobs run one at a time with a gap between them, and the first waits ten
  seconds from the start of the event loop, so the request that started the
  process is answered first and a click made meanwhile is answered between
  two jobs.
- A job that fails is written to the log (`[preload] ...: failed: ...`) and
  stores nothing; the page builds it when opened and shows the error there. The
  error is caught because one that escapes a scheduled callback stops the app.
- Nothing is saved to disk. A saved payload would need a key over the data and
  over every source file that shapes it, and a deploy that forgot one would
  show yesterday's numbers; a result held in the process cannot be stale.
- The log line for each job (its place in the run, `built`, `already built`,
  `built without a part; not kept`, its seconds) is the evidence that the
  preload ran, and the last job's line (`12 of 12`) that it finished. A line
  after it says what the cache holds (`the cache holds 50 results, 138 MB; it
  keeps 200 MB`, `cedar_cache_held()`). Shiny's cache (`cachem::cache_mem()`)
  counts each result by `object.size()` and makes room by dropping the one read
  longest ago, so a build-ahead larger than its limit pushes out the pages it
  built first. The limit is `CEDAR_SHARED_CACHE_MB` (megabytes; `global.R`
  makes the cache): `docker-compose.yml` sets 500 and `compose.local.yml` 200
  for the local app, `entrypoint.sh` hands it to the worker (`test-ci.R`), and
  unset in R is Shiny's own 200. A page build that still appears in
  `report_timing.csv` under the opening scope means the key drifted.
- **A job whose key waits on an earlier job's result is given as a function
  that returns the job**, and is made when its turn comes. A function that
  returns `NULL` has nothing to build; one that fails is a job that failed.

Before adding a page: the preload occupies the process right after every
start, so add what is slow and opened on a fixed view, and say what it costs.
Measured 2026-11-22: Graduation's build averaged 25 seconds on production
(the longest wait of any page) and about 5 on a development machine;
Retention's averaged 11 on production and is the next candidate.

Holds is built ahead for every tab, early in the queue because it is short
(`holds_preload_jobs()`: the Hold Codes payload, `holds_codes_job()`, and the
one At Registration and Holds and Leaving share). The queue runs one job at a
time, so a page late in it is slow for a reader who opens it in the first
minutes after a start: on production Holds was the 23rd of 73 jobs, five
minutes in. Put a short page before a long one.

The College page's This Term is built ahead right after Holds
(`college_this_term_preload_jobs()`, `college_this_term_job()`, in
`R/modules/college.R`): every college at once, then each college, at the
settings the page opens on (the term being registered for, lower division,
the standard thresholds). Seventeen jobs of about two seconds each on a
development machine, four for every college at once; measured in R on one,
each run takes about 420 MB above what the tables hold, freed after it.
Another level or other thresholds build behind the overlay, once for every
session. It writes no Regstats day file (`opt$disk_cache = FALSE`).

The catalog readings are staged into the catalog store as the queue's last
job (`catalog_review_preload_jobs()`, `catalog_normalization_staging_job()`,
about 40 s in one piece). No page waits for it since Draft interpretations was
retired; it is how production's store gets them (ISSUES M86).

Retention is built ahead after Graduation (`retention_preload_jobs()`): its
seven results for the view it opens on, then for springs, each a job in
`R/modules/retention-dashboard.R` or `retention_entering_jobs()`. A view not
built ahead builds each part behind the page's overlay (ISSUES I95).

DFW Rates is built ahead too, after Graduation (`dfw_rates_payload_job()`,
`dfw_rates_preload_jobs()`, with its scope in `dfw_rates_default_scope()` and
`dfw_rates_page_scope()`). Until 2026-11-23 each session built its own copy.
Its one timed build on production took 12 seconds; on a development machine
it takes 7 to 16.

Course Formats is built ahead after DFW Rates, for the scope it opens on
(`course_formats_payload_job()`, `course_formats_preload_jobs()`,
`course_formats_default_scope()`): eight grouped series over the attempts in
scope, about 13 seconds on a development machine and 22 in its container.
Another level or term type builds behind the overlay, once for every session.

Course Pairs is built ahead after them, for the scope it opens on
(`course_pairs_payload_job()`, `course_pairs_preload_jobs()`,
`course_pairs_default_scope()`): one reading of every course beside every
course taken with it, about half a minute on a development machine, with the
groups a picked pair is read within (`course_pairs_groups_job()`, a second).
Another group of students or term type builds behind the overlay, once for
every session, and so does each pair a reader picks.

Headcount's program choices with nothing picked are the first job of all
(`headcount_choices_job()`, `headcount_preload_jobs()`,
`R/modules/headcount.R`), and for another reason. No page opens on them:
every session asks for them as it starts, on whatever page it opened, because
the module's set-up fills its Major, Minor and Concentration pickers. They
were shared already, so the first session of a process counted them for the
rest, inside its own start (ISSUES M75). **A result every session reads as it
starts is built ahead however small**: what it costs is paid once either way,
and the build-ahead pays it where nobody is waiting.

### Downstream, for the courses analysed most

Course Dynamics > Downstream is opened for a course the reader picks, so no
one view can be built ahead for everyone. The courses analysed most are
(`downstream_preload_jobs()`, `R/modules/later-course.R`), after Graduation
and DFW Rates:

- **Which courses.** The ten analysed most in the timing log's last 30 days
  (`downstream_courses_ahead()`, over `most_run_report_values()` in
  `R/trunk/logging.R`: the `course` of each `course_report` run that did not
  fail, ties by name). `global.R` writes the list to the log at start. On
  production, in the 30 days to 2026-11-25, ten courses were 40% of 156 course
  analyses over 83 courses.
- **What is built**, nine jobs a course, each a turn of its own: the
  later-course list, Next Courses for the later course the page opens on and
  for each of the three later courses the most students took (At a Glance's),
  the settings Against Non-Takers opens on, that comparison, the same
  comparison within each classification group (At a Glance > By
  Classification; only with the admissions records), and the sequence
  comparison for the later course the page opens on. The later course and the
  settings are read off the results built a turn before, which is why these
  jobs are made in turn. A course with no later course has nothing to build
  there.
- **One function makes the job for both**, as for Graduation:
  `downstream_course_options_job()`, `later_course_job()`,
  `course_sequence_job()` (`later-course.R`), `course_cohort_defaults_job()`,
  `course_cohort_job()` and `course_similar_groups_job()` (`course-cohort.R`)
  give the page and the preload the same key and the same build. The
  comparison by classification follows a run of Against Non-Takers: its key is
  that run's home campuses, terms and comparison, taken off the run's payload
  on the page and off the opening settings in the preload, so the two agree. The page wraps the build in its overlay and
  its notice; the preload logs it. What a control opens on is a constant its
  job's default also reads (`LATER_COURSE_MIN_N`, `COURSE_COHORT_MIN_N`,
  `COURSE_COHORT_COMPARISON`, `COURSE_SEQUENCE_MIN_N`,
  `DOWNSTREAM_DEFAULT_WINDOW`), and the campuses are
  `cedar_course_dynamics_campuses` (`global.R`), which `ui.R` selects.
- **How many** is `CEDAR_PRELOAD_COURSES` (ten when unset, 0 for none).
  shiny-server starts its R process with a clean environment, so the value
  reaches `global.R` only through `entrypoint.sh`, which writes it to the
  worker's `.Renviron` as it does the instructor password
  (`test-ci.R` holds both ends).

What it costs, measured 2026-11-25. On production, the first start with it
built ten courses in 366 seconds (37 a course: the comparisons with non-takers
226 seconds between them, the sequence comparisons 68, Next Courses 51), and
the whole run, Graduation and DFW Rates included, ended 7.4 minutes after its
first job. The jobs run one at a time: a click made meanwhile waits for the
job running, 34 seconds at the longest (one comparison with non-takers). All
55 jobs built and none failed; the R process stood at 2.7 GB on a host with
4.7 GB still available. In the development container (emulated), eight
courses took 197 seconds, 25 a course. The ten courses' results are about 11
MB of the app's 200 MB cache.

The comparison within each classification group joined the jobs on
2026-12-10. In the development container it took 6.7 seconds for a course
built ahead and 8.7 on the page for one that was not, beside 20 to 23 for the
comparison with non-takers it follows. It is one pass over the comparison
with the group as a matching cell (`opt$strata`); run once a group, as it was
first written, it took 14.7. Production's figure is in the start-up log, one
`course_similar_groups` line a course.

What it gives, in the same container with two courses built ahead: both
opened Downstream in 10 to 11 seconds with one wait shown (the course's own
outcomes) and no build in `report_timing.csv`; a course not built ahead took
44.5 seconds behind its three labels. A course outside the list, another
campus or a changed setting is built when first asked for, as before.

### Retention, for each college

A reader who picks one college on Retention waited about a minute while its
sections were built. With `CEDAR_PRELOAD_COLLEGES=1`, the build-ahead ends with
each college Retention offers (`graduation_college_choices()`), falls only (the
user, 2026-12-23), every section as the page opens with that college picked
(`retention_college_preload_jobs()`, which builds the jobs the page reads
through `.retention_scope_jobs()`, as `retention_preload_jobs()` does).

- `docker-compose.yml` sets it to 1 unless `.env` says 0, and `entrypoint.sh`
  hands it to the worker (`test-ci.R`). Unset in R is 0: the local app runs an
  image older than the setting, whose entrypoint does not hand it on, and
  builds no college ahead.
- Measured 2026-12-23 on local data, contended: the 16 colleges' 128 jobs took
  553 seconds (35 a college). They are small: the cache held 50 results in 138
  MB without them and 172 in 142 MB with them, so they push nothing out of
  Shiny's 200 MB. The R process stood at 3.4 GB of the container's 3.8.
- Measured 2026-12-24 on production, the first start with the colleges and
  the ten courses together: 268 jobs in 29 minutes, the cache holding 255
  results in 172 MB of 200, the R process at 3.4 GB of the container's 7.75.
  With 28 MB to spare, the views readers opened next pushed built pages out,
  so the limit became a setting and a server keeps 500 MB.

## URL deep links & shareable state

One registry, `CEDAR_SHARE_SPECS` in `R/trunk/url-state.R`, drives BOTH directions of the shareable-URL round-trip so they cannot drift. Each entry is keyed by the exact navbar tab title and declares `slug` (the `?tab=` value), `prefix`/`sep` (how a namespaced input id is built), ordered `fields` (the only URL keys accepted, with dependency order such as campus before department), `run` (the ordinary run button), optional per-key `types`, optional `aliases`, and an optional early-loading `overlay`.

- **Copy (build a link):** a module wires `cedar_copy_url_observer(input, session, copy_id, values_fn, spec_title = "…")`. On click it builds `?tab=<slug>&autorun=true&k=v…` via `cedar_share_query()` and copies it (the `copy_cedar_url` handler in `ui.R`).
- **Bootstrap (one source of timing):** after all link-related browser handlers are registered, `ui.R` sends `cedar_link_bootstrap` with the original query string. `cedar_link_server()` parses that exact string once and stores the session's shared link state. Do not read `clientData$url_search` independently in a tab or module.
- **Restore (ordered and fail-closed):** `cedar_restore_from_query()` accepts only the spec's declared fields. `cedar_schedule_link_restore()` applies them one at a time in registry order and waits until each value has round-tripped to the server before moving on. If a value cannot be restored, autorun does not run with a different scope.
- **Run (same path as a person):** after every declared value matches, the controller publishes one server-side run event. The report's ordinary observer consumes `cedar_run_trigger(input, session, input_id, spec_title)`, which merges that event with manual button presses. There is one report entry point and no synthetic browser click or tab-specific autorun observer.
- **Tabs and history:** `CEDAR_TAB_SLUGS` is serialized to the browser for initial activation, URL updates, and Back/Forward. Never add a hand-maintained JavaScript slug map.

**Server-side selectize (`server = TRUE`) remains module-owned.** The module owns the potentially large choices, while shared link infrastructure owns the selected URL value. Initialize it through `cedar_linked_server_selectize()` after `cedar_link_server()` has been installed:

```r
cedar_linked_server_selectize(
  session = session,
  root_session = parent_session,
  input_id = "wl_course",
  choices = course_picker_choices(students, courses),
  spec_title = "Waitlists",
  key = "course"
)
```

- Declare the key as `type = "select_server"` in the share spec. The module restores it through `cedar_linked_server_selectize()`; the controller only waits for its real server input value. Never add a second controller-side write, which can make a transient value look ready before module initialization settles.
- The `selectize_set_value` handler must include selectize's `label` field; adding only `value`/`text` renders the chip as the literal string `undefined`.

**A picker whose list the server rewrites is wrapped in `cedar_refilled_input()`** (`ui-helpers.R`; Headcount's Department, Major, Minor and Concentration, and Enrollment's Subject). Shiny's own refill empties the box and puts back the choice the server knew when it sent the refill, so a choice made since is lost (I154). `www/cedar-refill.js` swaps the list in one step and keeps what the box holds then, if the new list offers it. The refill's `selected` is not read, so a picker the server gives a choice to (a link's, a default) is not wrapped.

**A box that picks courses is the course box.** Every page that asks for a course out of every course asks with `course_picker_input(input_id, label, multiple)` (`R/modules/ui-helpers.R`), filled with `course_picker_choices(tbl, courses)` (`R/branches/courses.R`, the course dimension's `courses` for the titles) through `cedar_linked_server_selectize()` or `updateSelectizeInput(server = TRUE)`. Before it (M104) Course Dynamics, Enrollment and Waitlists each had their own: bare codes, matched as typed, retired codes interleaved, nothing said while the app was busy, and a reader took the twenty listed for the catalog. The box:

- lists each course once, by the number it carries now and its title, the courses by code. A number a course carried before is not listed (2026-12-15: everyone uses the current number), and the page run for the course names the earlier numbers counted with it in its scope bar: `course_earlier_numbers_chip(course_ids, ...tables)`, a chip reading `Includes earlier numbers` over `course_earlier_numbers()` (`R/branches/courses.R`);
- finds a course by its code with or without the space (`chem1215`), by part of its title or by a number it carried before (`soc371` lists SOCI 371), through each row's `search` text, which the server searches at each keystroke (Shiny's `selectizeJSON()`: every typed word in it) and the browser filters again;
- lists the first 20 that match, and says so in a line over the list;
- says when it waits on the app, once it has waited 0.4 s: "Loading courses…" until the server first fills it (a session starting on a busy app can take seconds, and a box with no search yet takes no keystroke), "Searching…" while a search waits (selectize's `loading` class); what was typed before it was filled is searched once it is, which Shiny's first load (an empty search) passes over;
- holds course ids (the current code) as its values. A link copied before 2026-12-15 may name a former code: the page passes `resolve =` to `cedar_linked_server_selectize()` (`course_ids_of()` over the box's table), so the link picks the course that code became, and `course_ids_of()` and the shared `course` filter still read a former code as its course. A box holding several courses shows each as its code, its title on hover.

A short list a page builds for one course (Course Dynamics' Other Courses, its Topics) is sent whole with the page and is not this box.

**A tab inside a page is module-owned too.** A link can name the tab it was copied from: declare a key as `type = "tab"` (`view` on Graduation, Holds and Course Dynamics, whose values also name the tabs inside Downstream: `COURSE_DYNAMICS_VIEWS`), send the tabset's value from the module's `values_fn`, and open it with `cedar_linked_tab(session, spec_title, key, tabs, open)`, which hands the module the tab's name once, when the link state arrives and before the link's run. The controller neither writes nor waits for a `tab` field: a tabset drawn with a page's result does not exist while the other fields are restored, and an item waited for would hold the run forever. `open` calls `nav_select()` where the tabset is always there, or sets what the tabset is drawn from. Where a tab builds its own result when it is open, the server reads the linked tab as the open one until the browser reports it (Graduation's `linked_view`), so the first tab is not built on the way. `tabs` is the page's own tab values: a link naming one the page no longer has opens its first tab and says so. A question on Home opens its page on a tab with `view` (`config/home_questions.yml`).

**Headcount is deliberately not deep-linkable in 1.0.** Its six server-side selectizes cascade (college → department → major/minor/concentration). It has no `CEDAR_SHARE_SPECS` entry and no copy button. Adding it requires declaring the full field order and verifying every cascade in the running app; partial restoration is not acceptable.

**Headcount program intersections are per student and term.**
`filter_programs_by_opt()` intersects `(student_id, term)` pairs for active
major/minor/concentration filters: AND across filters, OR within each selection.
Never intersect student IDs across history to claim simultaneous membership.
Institutional filters apply first; department remains a program-row filter, so
cross-department combinations leave it unselected. The returned rows follow the
primary filter (major > minor > concentration). See the versioned
`program-headcount` record and the EC-10 fixture.

**A page's own scripts are addressed by their contents.** A browser runs the
copy of a script it cached, so a deploy that changes `www/<file>.js` would
leave readers on the old one (ISSUES I122). Load a script in `www/` with
`cedar_script("<file>.js")`, which adds a fingerprint of the file to its
address, and a page's own stylesheet and script with
`cedar_asset_dependency()`, whose version Shiny puts in the address;
`test-architecture.R` fails on a `tags$script(src = …)` or an `htmlDependency()`
served from the site root.

**A card that opens a tab** carries `data-cedar-tabset` (the tabset's
namespaced id) and `data-cedar-tab` (the tab's value); `www/cedar-navigation.js`
opens the tab on a click and marks the open tab's card `aria-current`, so a
tab change never waits on the server to redraw the cards (the College page's cards).

**Primary navigation targets.** `www/cedar-navigation.js` runs before URL navigation at DOM-ready.
bslib's independently random four-digit nav-menu prefixes can collide: an Admin
link once opened the Gen Ed panel because both had `tab-7367-3`. The shared
helper assigns unique primary link/panel targets while preserving Shiny's
`data-value` bindings and nested subtab IDs. The actual DOM target check and
forced-collision scenario in `nav.test.mjs` guard this.


## Page structure — every section is a heading plus a description

**Shared definitions:** `docs/_data/definitions.yml` is the authored source for
the migrated metric explanations. `R/trunk/definitions.R` validates and selects
records; `load_funcs()` loads them once as static metadata. Use
`cedar_definition_note()` / `cedar_definition_panel()` from `ui-helpers.R` in a
section's method slot; `cedar_definition_links()` gives the definition and
user-guide links alone, to end a panel that already explains the measure in its
own words. A definition's `summary` is written for that panel and the user
guide, so it is not a section's visible sentence. Jekyll uses the same records
in its user guides and versioned reference page. Full methodology lives on the
docs site; do not add static Methodology tabs. Preserve published record
versions and append a new version when meaning or wording changes. See
`docs/developers/definitions.md` for the contract and release order.

**A tab body is a stack of `dashboard_section()`s. Every section says, in one
plain sentence under its heading, what question it answers; how it is counted
is one click away in its method slot.**

The hierarchy, all from `R/modules/ui-helpers.R`:

| level | helper | renders |
|---|---|---|
| tab title + subtitle | `filter_bar(title, subtitle, …)` | the green band at the top of every tab |
| **subtab title** | **`subtab_header(title, description, …, method =)`** | **near-black h2 + copy, no fill** |
| major group | `dashboard_section(title, description, …, method =)` | filled green heading bar + copy |
| block inside a group | `dashboard_subsection(title, description, …, method =, concept =)` | uppercase green heading + copy |
| minor in-flow heading | `section_heading(title, level = "h5"/"h6")` | plain text heading, no description slot |

### Explaining a section

CEDAR's promise is that every number is explainable, not that every
explanation is on screen. Transparency arrived in layers (subtitles, scope
strips, open blue boxes, open definition notes, caveat lines), and by November
2026 most pages opened with how a number was counted instead of what it showed
(ISSUES M43). Every section now has four parts, in this order:

1. **Title.**
2. **One plain sentence: the question the section answers**, in words a chair
   would use, **with a very brief summary of how it is counted**: who is
   counted and how they are grouped ("students grouped by their main major's
   department, coming back anywhere at UNM"; "credit hours in this
   department's courses, whoever takes them"). The user, 2026-12-23, after
   asking whether Retention's By Department counted majors or students in
   classes: "we always need very brief summaries from the how this is counted
   box on the main page text under the title." A definition every number reads
   by goes open on the page too, in one line (Retention's warning signs and
   their cutoffs). The sentence never carries procedure: no DESR, class list,
   Academic Studies, census proxy, SD, crosslist handling, tuning thresholds
   or helper names.
3. **The method slot, behind a link** (`method =` on the three section
   helpers, rendered by `cedar_method_panel()`): a small "How this is counted"
   link after the sentence that opens a dialog in reading-size type
   (`www/cedar-method-dialog.js`). With `concept = "<page>.<section>"` the
   dialog opens on the section's paragraph from `docs/_data/concepts.yml`
   (what the picture is, how to read it, what it cannot tell you), with the
   view's own notes under "In this view". Write the paragraph first: it is
   also the statement the section's code is held to. `test-definitions.R`
   fails on a concept no page uses or a page naming one that does not exist.
   Scope, denominator, exclusions,
   thresholds, the edge used (`cedar_edge_note()`), small-cell guards, what a
   shaded or blank cell means, and the definition links. A run-specific count
   (rows dropped, codes in scope) goes here too, through a `uiOutput()` inside
   the slot.
4. **The result**: chart, table or cards, with no sentence reading it. A
   chart is there to be seen at once, so a computed sentence that restates it
   ("History majors are down 10% from Fall 2025") is not written; what the eye
   cannot judge goes on the chart (below).

Rules:

- **Blue is for method, and method is behind its link.** An open box is for a caveat
  that changes the reading of the numbers below it (a term in progress, a data
  window cut short), stated in one line. `test-architecture.R` ratchets open
  `alert alert-info` / `alert-box--info` boxes per file (M43); fold one into a
  method slot and lower the allowance.
- **One explanation, once.** The visible sentence gives the method panel's
  gist in a few words and never its detail; the panel never repeats the
  sentence, and a page-level panel does not restate a section's. Two
  sections showing the same numbers is a bug; so is the same sentence twice.
- **Tuning inputs are method too.** Thresholds and minimums a dean does not
  change (the College page's thresholds, flow minimums) sit behind a disclosure,
  with their current values stated in the method slot.
- **A long list shows its top rows** and keeps the rest one click away
  ("Show N more"), never dropped and never listed in full.
- **Course Dynamics → Overview is the reference**, with the Dept Dashboard and
  Dept Trends (Headcount, Credit Hours, Courses Taken) after the 2026-11-14
  pilot.

#### The words in a method dialog

A "How this is counted" dialog is written for a chair who has never seen the data, and checked by an
analyst who has. Both have to be satisfied by it, so it has two layers: the dialog in everyday words,
and a section of [Methods](../methods/) with the formula, the test and its limits. Each dialog links to
its section.

**Build it with `cedar_method_notes()`** (`R/modules/ui-helpers.R`). It gives every dialog the same
parts in the same order, and leaves out a part that has nothing in it:

| Argument | Label | Says |
|---|---|---|
| `start` | The records | which records we take, and whose |
| `count` | What we count | each step from the records to the number, and what a rate is out of |
| `compare` | How we compare | what makes a difference large enough to list or name |
| `left_out` | What is left out | who or what is not counted, with this view's counts, and why |
| `caution` | Keep in mind | what the numbers cannot show |
| `current` | How current this is | the terms the data runs through |
| `statistics` | (a link) | `"<page>#<anchor>"` under `docs/methods` |

**How to write it**

- Say what we do: "We take every student who...", "We count...", "We leave out...". One idea to a
  sentence.
- Start from what the data is (registration records, grades, degrees, the schedule). Name the thing,
  and leave out the table.
- Explain a term where it is first used: DFW is "a D, an F or a withdrawal".
- Give the plain statement first and the statistical term after it: "larger than we would expect from
  chance alone (more than two standard errors)".
- When a page checks many courses, say how many, and how many chance alone would list.
- Leave out the words we use among ourselves: settled, edge, anchor, cohort, band, floor, proxy,
  snapshot, scope, "read" for counted, "carry" for have.
- Leave out slogans ("a place to look, not a finding"). Say the limit itself.

**The methods section** gives the unit of analysis, who is included, the formula, the comparison with its
standard error or test, the minimums, whether anything adjusts for the number of comparisons, what the
method assumes that is not quite true, and the function that does it. A change to a calculation changes
its methods section in the same commit. A rule several pages share is on
[Comparisons and Significance](../methods/statistics) and is linked, never repeated.
`test-definitions.R` fails on a `statistics =` link whose section does not exist.

### Below a chart

Readers look at the chart and almost never at what is under it, so under a
chart only the chart shows. Everything else under it is folded, closed, in a
fold whose colour says what it holds (`info_panel(tone =)`):

| Holds | Tone | Helper | Closed, it reads |
|---|---|---|---|
| the table of numbers behind the chart | brown, `data` | `cedar_data_panel(table, description =)` | "Data behind the chart", and what one row is |
| a column guide, any other explanation | blue, `info` | `info_panel(title, …)` | the guide's title |
| a caveat | yellow, `warning` | `info_panel(title, …, tone = "warning")` | the caveat itself, in one line |

- **Closed, a blue fold and a brown one are the same band, two lines tall**:
  the title in bold, and under it, on a line of its own, what the fold holds
  (`description =`: "Dots, bars and the dashed line.", "Each term's gaps.").
  Every fold under a chart gets the line.
- **The data fold is a header, not a box.** Closed, it is a full-width bar in
  the table header's colours. Open, the table hangs from it at the page's full
  width with no inset, and the bar reads as the table's title. A table behind
  several charts says so (`title = "Data behind the charts"`).
- **A warning fold's title is the warning.** "Fall 2026 is still enrolling",
  not "Note": a closed fold still has to warn. A caveat that changes how every
  number on the page reads stays open, in one line (above).
- **Prose that restates a table goes.** A paragraph walking through numbers the
  data fold already holds is removed, not folded. What a table cannot say (why
  a value is blank, what a cell's colour means) belongs in its column guide.
- **A table that is the page's answer stays open.** Low Enrollment's sections,
  Open Seats' sections and the Course Report's lists are the result, not detail
  behind a chart.
- Method stays behind its link (above); folds are for what sits under a result.
- **A chart whose reading is not obvious has one sentence over it** (the
  user's rule, 2026-12-20). Plain bars and lines need none. A dumbbell, a
  reference tick, a hollow mark or a range does: `cedar_chart_hint(hint,
  guide)` sets one sentence between the section's sentence (and any open
  caveat) and the chart, saying what a mark's position may suggest, hedged
  ("may suggest that … goes with"), and links to the user guide's section on
  reading it. What each mark is goes on the legend and the axis labels, never
  in the sentence: a clear chart says what it shows, and the sentence adds
  only what a reading may mean. It reads no number off the chart, so it is
  not the computed sentence the next rule forbids. Course Pairs is the worked
  example (`course_pairs_chart_key()`); pages whose blue "How to read" fold
  sits under such a chart move it over, page by page (ISSUES M117).
- **No sentence reads the chart, and no trend word is put on it.** A computed
  sentence over or under a chart says what the chart already shows, so it
  goes. A line's trend verdict (rising, falling, steady, up and down) is not
  written on the chart either, in a legend name, a panel's title or the card
  beside it: the line shows which way it is going (2026-12-16; legends ended
  in the verdict until then). Where a verdict is given it is a Trend column
  in the table behind the chart, with the figures it was read from
  (`CEDAR_TREND_WORDS`, `trend_verdict()`, `R/lists/trend_words.R`; ISSUES
  M87, M108). A count a reader needs beside the chart is a figure
  (`cedar_takeaway_card()`, `cedar_finding_card()`). A sentence still
  appears where there is no chart to read: why it is empty, in its place
  (`empty_state()`). The words a chart replaced may stay in the page's text
  preview, which has no chart.

### One scale across a switch

A chart that a switch redraws (radio buttons choosing a term type, a GPA band,
a group) is read by moving the switch and comparing what moves. If each choice
sets its own axis, two choices are drawn on two scales: a bar that halved can
look the same height, and a reader compares the axis labels instead of the
bars. So the axis range comes from every choice's values, computed once from
the payload, and the plot function takes it as an argument:

```r
range <- holds_late_range(payload)          # shared_axis_range() over every GPA band
plot_holds_late(holds_late_rows(payload, input$late_gpa), range)
```

`shared_axis_range(values, low, high, pad, limits)` (`R/trunk/display-format.R`)
takes every value any choice draws, with error bars' ends where they are
drawn: `low = 0` for bars, `low = NULL` to start below the lowest value, a
fixed `high` (100) for a share. A plot function behind a switch requires the
range and stops without one, so a new choice cannot quietly bring its own
axis back. A switch between different measures (a count and a share) is two
charts and keeps two scales. A control that reruns the analysis (a filter
bar's Term type) is a new result, not a switch.

### Data scope bars

The light strip under a filter bar says **what the numbers cover**, as facts a
reader can check: the unit and its codes, the campus, the terms still in
progress and as of which pull, the last graded term, and counts in and out of
the scope. It is not where a page explains itself.

- **Visible line: facts only**, one labelled chip or count each
  (`scope_chip()`). A page's time scope comes from
  `cedar_scope_time_facts(in_progress, edges)`: `In progress` (each term, its
  pull date, whether registration is still filling) and `Grades through`.
- **What a fact means goes behind the disclosure.** `unit_codes_scope(rows,
  time_facts, time_meaning)` puts `cedar_in_progress_meaning()` in the
  collapsed part with the codes. Dept Trends is the reference.
- **Who is counted is a fact too.** Retention's bar gives the students counted
  in the latest term read, how many of them started first-time, transferred
  in or have no start on record, and the students at another level, left out
  (`retention_scope_facts()` → `describe_retention_scope()` →
  `headcount_scope_bar()`). The rule behind the counts (a transfer student is
  counted like any other) is in the first section's method.
- **How a number is counted goes in the section's method slot**, never a
  "Method:" row in the bar. Cancellations moved its row into each tab's method
  (2026-11-15); `test-architecture.R` fails on a bar row labelled Method, Note,
  How, Why or About.
- **No page-level paragraph** restating the time scope above the tabs: the
  charts mark in-progress terms (`mark_plotly_terms()`) and the bar names them.

### One order for a filter bar

Every Bird's Eye page asks its questions in one order: campus, then college
and department, then student level, then the terms (From, To, then term
type), then the page's own controls, then the actions (a run button, the
copy-link menu). Every one has a run button, so a reader sets every control
and pays for one rebuild. Each shows what it counted as facts under its
controls (`filter_scope_stripe()`).

- **A page built ahead opens on its result** (DFW Rates, Retention,
  Graduation): `cedar_shown_scope(input, run, active, fields)` holds the scope
  the page shows. It takes the controls' values when the tab first opens (the
  result built at start) and again on each press of the run button or a
  copied link's run (`cedar_run_trigger()`), and the page's results read it,
  never the controls. A control changed and not yet run changes nothing. A
  section's own control (Retention's "Students who started as") still acts at
  once. The copy-link menu copies the controls as they stand.

- **The questions about students and terms come from
  `cedar_rate_scope_inputs(ns, prefix, fields, choices, selected, campus,
  widths)`** (`ui-helpers.R`): Campus, College, Student level, From term, To
  term and Term type, each with one label, width and opening rule, always in
  the order above whatever order a page names them. `campus = "home"` asks for
  the student's home campus ("Home campus") instead of the campus that taught
  the course; none picked reads every campus either way, and the placeholder
  says so. College, on a page about students, is their primary major's
  college that term; none picked reads every college. Term codes are named with `fmt_term()`; Student level offers
  `student_levels.csv`'s levels. DFW Rates, Retention, Graduation and Gen Ed
  (its From and To) use it; a page writes its own controls (Graduation's
  credit line, Gen Ed's area) after them. Never hand-write one of the five.
- A page that also asks the section questions (Gen Ed) puts
  `cedar_section_scope_inputs()` first, then these.
- **A page that reads a set of terms it lists itself asks with
  `cedar_terms_input(id, terms, selected)`** (`ui-helpers.R`): one
  multi-select that offers every term of a type ("Every Fall term") above the
  terms, so it opens on one choice and not on a chip a term. Its values are
  the ones `filter_by_term()` reads (`fall`, `spring`, `summer`, term codes);
  `resolve_term_selection(selection, terms)` (`R/trunk/filter.R`) gives the
  term codes they name. Against Non-Takers' Settings uses it. Never pair a
  Terms list with a Term types control that rewrites it.
- **A Settings fold with more than one kind of setting groups them by what
  they change**: a plain account of what the page does, then a
  `section_block(level = "h6")` per group whose line names the sections the
  group changes ("Changes every section below."), then the Update Results
  button (Against Non-Takers).

### A section page's filter bar

Open Seats, Waitlists, Low Enrollment, Cancellations and Enrollment
ask the same questions of `cedar_sections`: campus, college, term, part of
term, department, method, level.

- **The inputs come from `cedar_section_scope_inputs(ns, prefix, sections,
  dept_choices, default_term)`** (`ui-helpers.R`): one label, order, width and
  default for each, with ids `<prefix>_<field>` matching the page's
  `CEDAR_SHARE_SPECS` fields. A page states only where it differs (`fields`,
  `widths`, `labels`, `level_selected`) and writes its own extra inputs beside
  them. Never hand-write one of the seven.
- **Thresholds a reader may adjust are folded** under one line
  (`cedar_threshold_fold()`), which the server fills with
  `cedar_threshold_state()`: "standard values", or each value changed. They
  are read at Run, carried by the page's link, and stated in the scope bar.
  The College page and Low Enrollment are the two users.
- Gen Ed asks three of the seven (campus, college, department) of the same
  table, through the same function.
- Low Enrollment (`R/modules/low-enrollment.R`) is the shortest whole example:
  bar, run button that waits for a term, overlay, scope bar of facts, one
  section with its method, link copy and restore.

### The session's college

The College a reader picks on one page is put into the next page they open
that has a College control, and that page runs with it, for as long as the
page stays loaded. It is browser-side only (`www/cedar-session-scope.js`); the
server never sets it.

- **A College control is wrapped in `cedar_carried_input(input, "college")`**
  (`ui-helpers.R`). The two filter-bar builders do it
  (`cedar_section_scope_inputs()`, `cedar_rate_scope_inputs()`); Headcount
  wraps its own. The choice is shared as college codes from the mapping files.
  A control that holds something else says which of its values is which code
  (`values =`: Headcount holds college names and passes
  `college_code_names(dims)`). A college a page does not offer is left out.
  A control with a value of its own for no college says so (`none =`: the
  College page's box holds `All colleges`, never nothing): it holds that
  value when the session has no college, and that value is never carried.
- **Put in, it runs the page.** It is put in when the page is shown, a moment
  after (`AFTER_SHOWN_MS`), and the page's run button is pressed for the
  reader a moment later (`RUN_AFTER_MS`), so a page never shows one scope
  under controls that say another (user, 2026-12-21: a College box holding a
  college over a page of every college's data was the bug this replaced, when
  the carried college was only preselected). A page built ahead opens on its
  ready result first and the run replaces it. A button still waiting for
  another choice (`cedar_requires()`) is not pressed: a line under the
  controls then says where the college came from and which button uses it.
  A page already run with the college carried to it is not run again; a
  cleared college reruns a page that was run with one.
- **A page's own choice wins.** A control the reader set, a page they ran
  themselves with a carried college, and a college a link restored are that
  page's own and are not changed. A page run for the reader is not its own:
  it takes the next college carried to it, and runs again. The latest of them is what the next page opens with;
  clearing it clears it.
- **A narrower choice on the page wins too.** A picker wrapped with
  `role = "narrower"` (the builders' Department; Enrollment's Subject and
  Course; Headcount's Department, Major, Minor and Concentration) replaces a
  carried college when the reader picks in it, and a bar that already holds
  one is not given a college. Mark any picker whose choices a college
  rewrites: an unmarked one can lose what the reader chose.
- **A page reads its College control only on its run** (a run observer, or
  the scope `cedar_shown_scope()` holds). A reactive that reads the control
  directly would run before the button and outside its overlay, and a scope
  bar that reads it would state a college the result does not have: Headcount's "Selected"
  fact is stored with the run for that reason.
- Not carried: Degree Explorer's college (it narrows a list of degrees) and
  the "Their college" option on a course's entering-students comparison (an
  option of that analysis, with its own computed default).
- Checked in the browser by `tests/e2e/run-buttons.test.mjs`; the marks
  themselves in `test-scope-bar.R`.

### Headings

- **A subtab opens with `subtab_header()`, never with a section bar.** The
  subtab's own title must not look like a divider inside itself. `subtab_header`
  is larger than a section bar (1.35 vs 1.2rem) but carries no fill, so the page
  reads *subtab by size, section by fill*. Every `nav_panel()` / `tabPanel()`
  that holds content gets one.
- **Section bars are for dividing a subtab that has more than one section.** A
  subtab with a single section does not need both — the `subtab_header()` alone
  is the heading and carries the method slot, and its `dashboard_subsection()`s
  sit directly beneath.
- **Use `dashboard_section()` / `dashboard_subsection()` for anything a user
  reads as a section of the page.** Reach for `section_heading()` only for a
  minor label inside an already-described block.
- **Never use a bare `h3()`–`h6()`.** An unclassed heading renders at browser
  default and will not match anything around it. `test-architecture.R` holds
  each file's count of them, of `style =` given a fixed string and of hex
  colours written in R (M18, M17, M58): a count may only go down
  ([ratchets](testing.md#a-backlog-held-by-a-ratchet)).
- **`description` is not optional in spirit.** If a section genuinely needs no
  sentence, that is a signal the section may not need to exist.

## Light and dark mode

The navbar's toggle sets `html[data-bs-theme]` to `light` or `dark`
(`www/cedar-theme.js`, loaded first in `<head>` so the page paints in its
mode). Until the reader chooses, the page is light, whatever the system
setting; a choice is kept in the browser's `localStorage` (`cedar-theme`).
CEDAR has no sign-in, so the choice belongs to the browser, not the person.

- **Colours are tokens.** `:root` in `www/cedar-custom.css` gives each its
  light value; the `[data-bs-theme="dark"]` block at the end of the file gives
  the dark one. Write a new colour as a token with both values, never as a hex
  in a rule.
- **Text roles are separate from the brand colours.** The evergreen is the
  navbar's and section headers' background in both modes, but text that used
  it lightens in the dark: text reads `--text-heading`, `--text-green`,
  `--link-color`, `--text-warning` or `--text-critical`, never
  `--cedar-green-dark` and the like. A light chip that sits on a dark band in
  both modes (the home page's Core Values) keeps the brand colour.
- **Tables** read `cedar_tbl_theme` (`R/modules/ui-helpers.R`), whose colours
  are the `--table-*` tokens, so a rendered table follows the mode without
  re-rendering. A status word in a cell is `cedar_tone_pill(label, tone)`
  (tones `critical`, `warning`, `warning-soft`, `success`, `info`, `neutral`),
  and a shaded cell's `style` returns an alert surface token
  (`var(--alert-critical-bg)`, `var(--alert-warning-bg)`), never a hex value: a
  cell given a light background keeps the table's light text in the dark, and
  its number cannot be read.
- **Plotly figures** carry their colours in their layout. `cedar-theme.js`
  re-colours each figure when it draws and when the mode changes: a clear
  background, `--chart-text`, `--chart-grid` and `--chart-line`, and an
  annotation coloured dark for a white page gets the light text (one given a
  deliberate light or brand colour keeps it). It keeps the figure's own
  values the first time, so light mode restores exactly what the server drew.
  Trace colours are not changed: pick palette colours that read on both.
- Degree Explorer's board names its roles in `www/cedar-roadmap.css` and
  overrides its inks for the dark on `.cedar-roadmap`.
- The restart screens follow the mode too: the in-app one
  (`www/cedar-disconnect.js`) reads the tokens, its backdrop
  `--disconnect-veil`; nginx's static pages (`deploy/nginx/cedar-restarting.html`,
  `cedar-maintenance.html`), served from the same site while the app is down,
  read the same `cedar-theme` key and carry their own dark values.
- `tests/e2e/theme.test.mjs` covers the toggle, the remembered choice, a
  table and a figure in both modes. Colours still written into R code are
  ISSUES M58.

## Module inventory

| File | UI / server pairs | Mounted at |
|------|-------------------|------------|
| `pathways.R` | `pathwaysUI/Server`, `populationSelectorUI/Server` | Pathways > Student Pathways |
| `headcount.R` | `headcountUI/Server` | Bird's Eye > Headcount |
| `seatfinder.R` | `seatfinderUI/Server` | Courses > Open Seats |
| `cancellations.R` | `cancellationsUI/Server` | Courses > Cancellations |
| `low-enrollment.R` | `lowEnrollmentUI(id, sections, default_term, dept_choices)`, `lowEnrollmentServer(id, sections, current_term, min_days_after_start, error_handler)` | Courses > Low Enrollment: the seven shared scope inputs, thresholds folded under "Adjust thresholds" (`cedar_threshold_fold()`) and read at Run, then `build_low_enrollment_page()`'s payload drawn as notes, cards and one table a level. Deep-linkable (`?tab=low-enrollment`) |
| `dfw-rates.R` | `dfwRatesUI(id, campuses)`, `dfwRatesServer(id, attempts, dims, edges, active)` | Bird's Eye > DFW Rates: lower-division DFW one term type at a time (Campus, From, To and Term type, deep-linkable; Show DFW Rates runs it, and it opens on the scope built at start; its facts bar from `describe_dfw_rates_scope()`); builds only while the tab is open, once per term type and campus a session asks for; every number from `build_dfw_dashboard()` through `features/dfw-dashboard-view.R` |
| `course-formats.R` | `courseFormatsUI(id, campuses, terms)`, `courseFormatsServer(id, attempts, sections, student_terms, dims, edges, formats, active)`, `course_formats_payload_job()`, `course_formats_preload_jobs()` | Bird's Eye > Course Formats: how students do in each kind of section, who takes each and which colleges teach it, one course level and term type at a time (Course level, Campus, From, To and Term type, deep-linkable; Show Course Formats runs it, and it opens on the scope built at start). A switch reads a section's format by length or by delivery and redraws from the payload, which holds both. Tables and the rate chart are DFW Rates' helpers. |
| `course-pairs.R` | `coursePairsUI(id, campuses)`, `coursePairsServer(id, attempts, student_terms, applicants, programs, edges, active)`, `course_pairs_payload_job()`, `course_pairs_groups_job()`, `course_pairs_detail_job()`, `course_pairs_preload_jobs()` | Courses > Course Pairs: the pairs of courses failed more, or less, when taken in the same term, one group of students and term type at a time (Students, Campus and Term type, deep-linkable; Show Course Pairs runs it, and it opens on the scope built at start). A pair picked from either list is read closer behind the page's overlay and kept for every session; the picker is emptied when the scope changes. Tables and the rate chart are DFW Rates' helpers. |
| `drops.R` | `dropsUI(id, campuses, terms)`, `dropsServer(id, course_terms, attempts, student_terms, dims, edges, formats, thresholds, active)`, `drops_payload_job()`, `drops_preload_jobs()` | Courses > Drops: early drops of every registration and late withdrawals of the students at census, term by term (Campus, From, To and Term type, deep-linkable with both Read by switches; Show Drops runs it, and it opens on the scope built at start), then the same two by college, level, section length or campus, then course by course in the latest graded term, with the courses above their usual (Regstats' screen, its standard thresholds), then by class standing, first term, credit load (late withdrawals only: the early chart is hidden) or major. A term not yet graded is its own "so far" point; a chart with nothing at the floor gives way to a sentence saying so. Tables are DFW Rates' helpers. |
| `retention-dashboard.R` | `retentionDashboardUI(id, campuses)`, `retention_page_scope()`, `retention_default_scope(campuses)`, `retention_payload_job()`, `retention_courses_job()`, `retention_bands_job()`, `retention_class_pace_job()`, `retention_pace_summer_job()`, `retention_preload_jobs(tables, campuses)`, `retentionDashboardServer(id, student_terms, attempts, degrees, programs, applicants, dims, edges, active, course_dim, course_codes)` | Bird's Eye > Retention: Home campus, Student level and Term type, deep-linkable; Show Retention runs it, and it opens on the opening scope; each section's result is built once per scope a process is asked for (`cedar_shared_result()`), only while the tab is open. It places and feeds the module below |
| `retention-entering-classes.R` | `retention_entering_jobs(tables, scope, entry)`, `retentionEnteringClassesUI(id)` (a list of two sections, `classes` and `summer`, for the page to place), `retentionEnteringClassesServer(id, student_terms, degrees, programs, attempts, courses, course_codes, edges, scope)` | Two sections of Retention, a module inside it: each entering class semester by semester, and the summer after its first spring. It owns one control (Entering students) and reads the page's term type, level and campus through `scope`, a reactive that waits while the page is closed. It was the First Year page until 2026-11; `?tab=first-year` opens Retention |
| `holds-leaving.R` | `holdsRegistrationTab(id)`, `holdsLeavingTab(id)`, `holdsLeavingServer(id, tables, active)`, `holds_leaving_job(tables, level)`, `holds_leaving_preload_jobs(tables)` | Bird's Eye > Holds > At Registration and Holds and Leaving, mounted by `holds.R`: one `build_holds_leaving()` payload for both tabs, read through `cedar_shared_result()` and built ahead at start (`cedar_holds_leaving_tables` in `global.R` feeds the preload and the page); every row and figure from `holds-leaving-view.R`; an empty state when the report was never pulled |
| `holds.R` | `holdsUI(id)`, `holdsServer(id, holds, codes, dims, active, leaving_tables)`, `holds_codes_job(holds, codes)`, `holds_preload_jobs(holds, codes, leaving_tables)` | Bird's Eye > Holds: Hold Codes, every hold code in the data or in `hold_codes.csv` with what the file says it stops, its source and a link to its line, the codes not decided first and rows to paste for codes the file lacks, then the terms pulled; no controls and no run button, counted once a process when the tab first opens (`cedar_shared_result()`); every number from `build_hold_codes_page()`. Mounts At Registration and Holds and Leaving (`holds-leaving.R`) after it, inside the loading overlay, and its scope bar shows the open tab's facts |
| `waitlist.R` | `waitlistUI/Server` | Courses > Waitlists |
| `gen-ed.R` | `genEdExploreUI/Server`, `deptProfileGenEdUI/Server` | Bird's Eye > Gen Ed; Dept Trends Gen Ed panel (`deptProfileGenEd*` is the legacy internal function name) |
| `retention.R` | `retentionUI/Server` | **Hidden** — UI commented out in ui.R pending cross-course comparison (`retentionServer` is still wired in server.R); course-level retention lives in Course Dynamics |
| `dept-trends.R` | `deptTrendsUI/Server` | Dept Trends: Headcount, Enrollment, Credit Hours, Courses Taken (where the unit's majors take their courses; computed on open from `compute_dept_course_units_tab()`, never cached), Gen Ed, Degrees, Demographics; the four main tabs preload through `DEPT_CACHE_TABLES` |
| `course-cohort.R` | `courseCohortUI/Server` | Course Dynamics > Downstream > Against Non-Takers: the analysed course's passers and never-takers by home campus, against the college's other courses and against similar students; controls (under Settings, in three groups by the sections each changes; Terms is `cedar_terms_input()`) open on `course_cohort_context_defaults()`, every number from `build_course_cohort_context()`; takes `course`, `campus` and `view` reactives from the page, runs when `view()` is its subtab or At a Glance, and returns `list(result, similar)` |
| `later-course.R` | `laterCoursePickerUI`, `laterCourseUI/Server` | Course Dynamics > Downstream > Next Courses, and the later-course picker it shares with Prepared for It (`laterCoursePickerUI(id, slot)`, one per subtab, both on one `chosen` value that opens on the list's first course); runs when `view()` is Next Courses or At a Glance; the server returns `list(course_y, result, options)`, and server.R's sequence comparison (Prepared for It) runs on `course_y`, so the two views never read different later courses |
| `course-topics.R` | `courseTopicsUI/Server` | Course Dynamics > Topics: one course number's topics by term and side by side, with the titles behind each; shown only for a course that offers topics in the campuses picked (the server returns `has_topics`, and `server.R` shows or hides the tab); rates of one-instructor topics behind the instructor gate (`dfw_authenticated`); every number from `build_course_topics()` |
| `course-section-spread.R` | `courseSectionSpreadUI/Server` | Course Dynamics > Overview > Grading Across Sections: the course's sections against its own DFW rate, a row a term, under Overview's Term type control; one `build_course_section_spread()` payload a course and campus set, every term type, built while Overview is open; findings, strip chart and the table behind it from `features/course-section-spread.R`; the dots are open and name no one, and a section's CRN is never shown; who taught a section is behind the shared instructor gate, mounted in a second data fold under the chart: while it is open the hover text names the instructor and the fold lists each section with its instructor (`section_instructor_table()`) |
| `concurrent-by-major.R` | `concurrentByMajorUI/Server` | Course Dynamics > Other Courses > Courses Taken Alongside: per campus, every student's courses as a treemap grouped by college (`plot_concurrent_courses_treemap()`) beside an All students card of the ten largest, then one card per major (the five largest, then All other majors), each course a bar of the group's share, the course's own lab once above the cards; a Term type control under the heading; counts only while Other Courses is open, for the course the report was run for; every number from `get_concurrent_courses_by_major()` |
| `admin.R` | `dataStatusUI` (static HTML, no server), `changelogUI/Server`, `cacheUI(id)`, `cacheServer(id, password)` | Admin freshness, changelog, and cache management (on Admin > Data & Usage > Usage & Cache, under the usage tables); the buttons that clear a cache or reset the timing history (`CACHE_ADMIN_BUTTONS`) are disabled until `CEDAR_ADMIN_PASSWORD` is typed, and each handler checks again |
| `card-gallery.R` | `cardGalleryUI(id)` (static, no server) | Admin > Card Gallery: every card variant the helpers draw, once each, with example figures ([cards](#cards)); `tests/e2e/card-gallery.test.mjs` checks each kind draws its parts alike, in light and dark |
| `instructor-gate.R` | `passwordGateUI(id)`, `passwordGateServer(id, access, password, locked, unavailable)`, `instructorGateUI/Server(id, access, password, what)` | The password gates: a session flag set by the right password, never opened with none configured. `instructorGate*` is the one in front of every table that names an instructor (`CEDAR_DFW_PASSWORD`); the cache module mounts the admin one |
| `catalog-review.R` | `catalogReviewUI(id, drafts, boards)`, `catalogReviewServer(id, drafts, boards)`, `catalog_review_issues(drafts, boards)`, `catalog_review_store(root)`, `catalog_review_preload_jobs(root, review_root)`, `catalog_normalization_staging_job(root, capture_root, draft_dir)` | Admin > Catalog Issues: one list, the Issues module (its Draft interpretations and Visualization rules tabs were retired on 2026-12-05) |
| `catalog-issues.R` | `catalogIssuesUI(id, drafts, issues)`, `catalogIssuesServer(id, drafts, issues, boards)` | The list: a card per problem in the catalog with where it stands for CEDAR and in the catalog, filtered by kind, status, program and words, the flags found to be no issue in a fold under it, and a download |
| `ui-helpers.R` | shared UI primitives, not a module: `filter_bar`, `filter_scope_stripe`, `scope_chip`, `headcount_scope_bar`, `info_panel`, `empty_state`, `section_block`, `dept_selector_bar`, …; plus shared table pieces `cedar_tbl_theme` (the reactable theme every table uses) and `cedar_pot_coldef()` (standardized Part-of-Term column) | used across modules and ui.R |

Degree Explorer's **Rules behind this plan** dialog renders
`build_degree_plan_rules()` with `degree_plan_rules_table()` and downloads the
same rows as CSV.

**Layout pattern:**
```r
pathwaysUI uses layout_sidebar():
  sidebar (width=320, always open) — cohort builder
  main content — navset_tab with analysis panels
```

**Wiring in ui.R / server.R:**

## Coding standards — full text

Moved from `AGENTS.md`, which keeps the condensed rules.

## Numeric precision, rounding, and identifier display

**Round for display only, and preserve enough visible precision to explain every derived statistic shown beside it.** Calculations use unrounded values; round once in the final display adapter (`mutate()` for a display tibble, a shared formatter, or a table/plot column definition). Never round an input or intermediate value before computing a rate, difference, average, trend, SMD, or other statistic.

- **Do not apply one generic numeric formatter to semantically different columns.** Counts, percentages, continuous means, statistical diagnostics, and numeric-looking identifiers require separate column definitions or a row-aware shared formatter. A mixed table must not let a count formatter erase decimals from means.
- **Counts** display as whole numbers and may use thousands separators (`1,234`). **Percentages/rates** normally display one decimal unless the analytical context requires more. **GPA and continuous means** normally display two decimals. **SMDs and similar diagnostics** normally display three decimals.
- Display precision must make adjacent values reconcilable. If two group means feed a reported difference or SMD, do not render both as `3` when the underlying values are `3.26` and `2.98`; show the decimals needed to make the diagnostic plausible. Increase precision when ordinary defaults would still collapse meaningfully different values.
- Missing numeric values display as an em dash, not `0`, unless zero is the actual measured value.
- **Identifiers are not quantities.** Term codes, CRNs, student IDs, course numbers, and similar codes never receive thousands separators, decimal suffixes, or magnitude-based abbreviation. In particular, Banner term codes render as six ungrouped digits (`202580`), never `202,580`.
- Prefer or extend shared formatters in `R/modules/ui-helpers.R` when the same convention appears on multiple surfaces. Keep raw cone/branch outputs numeric and analysis-ready; formatting belongs in the UI/display layer.

## No fallback behavior

**Never write silent fallbacks.** If a required column is missing, a join produces no rows, or an input is malformed, raise an explicit error. Do not substitute defaults, return empty results, or silently skip.

```r
# Wrong — hides the real problem
result <- tryCatch(get_something(df), error = function(e) tibble())

# Wrong — silent coalesce when column should always exist
dept <- df$dept_code %||% df$department

# Right — fail loudly
if (!"dept_code" %in% names(df)) stop("dept_code column required but not found in input")
```

This applies everywhere: cones, branches, trunk, data pipeline scripts, and test helpers. Only two `tryCatch` uses are allowed: (a) in Shiny module servers, where a caught error is immediately shown to the user via `showNotification()`; and (b) around a genuinely fallible *statistic* (e.g. `chisq.test` on a degenerate table) where `NA` is the correct mathematical answer — never around data access. `tryCatch(..., error = function(e) NULL)` around a data pipeline is always a bug.

## Standardize counts and shared visuals — always prefer a helper

**Before writing a count, a rate, or a visualization inline, look for an existing helper — and if one doesn't exist but the pattern shows up in more than one place, add one and route all callers through it.** Divergent local implementations of "the same thing" are how two tabs end up disagreeing about a course's enrollment or drawing subtly different sparklines.

- **Ways of counting** — enrollment, drops, DFW, fill, headcount: there is (or should be) exactly one canonical definition. Census enrollment is `add_census_enrl()` / `calc_census_enrl_baselines()` (`R/branches/enrl.R`); DFW is `classify_enrollment_outcomes()` (`R/trunk/utils.R`); term type is `add_term_type_col()` / `get_term_type()`. Call these, don't re-derive `registered + dr_late` (or a grade filter, or a `substr(term, 5, 6)`) by hand. If you find the same formula written twice, that's a bug waiting to happen — extract it.
- **Enrollment history** — per-term active-enrollment series and its display: `summarize_term_enrl_series()` builds the term→(`has_active`, `term_enrl`) series (single course or keyed by course group); `format_term_history()` is the canonical text formatter and renders values first, with terms after: `"12, C, 10 (Fa22, Sp23, Fa23)"`; `drop_shell_sections()` removes active/zero-enrollment/unstaffed placeholders first (instructor sentinels in `NO_INSTRUCTOR_NAMES`, `R/lists/status_codes.R`). All in `R/branches/enrl.R`; used by both `get_course_enrollment_history()` and `get_enrollment_concerns()`. Dashboard helpers such as `compact_enrl_history_str()` and `.recent_history_str()` may choose which terms to show, but must call `format_term_history()` for display. Don't re-hand-roll either the `group_by(term) %>% summarize(sum(total_enrl[status=="A"]))` slice or the history string.
- **Enrollment Trend Signals tab** — momentum and plot-prep helpers live in `R/branches/enrl.R`. Campus is part of the course key; multi-campus selections must produce separate course-campus series.
- **Shared visualizations** — sparklines, fill bars, tier/status badges, trend cells, reactable column defs: live in `R/modules/ui-helpers.R` (`make_sparkline()`, `trend_cell_html()`, `cedar_pot_coldef()`, …). A new tab that needs a sparkline uses the shared one so every sparkline reads the same; it does not hand-roll SVG.
- **A finding of counts is drawn, not written as a sentence**: `cedar_finding_card()` holds the one count to act on, `cedar_segment_figure(parts)` the whole split into its parts (a thin bar and the parts listed with a swatch each; tones `critical`, `warning`, `success`, `info`, `neutral`, `muted`; `shares = TRUE` lists each part's share of the whole beside its count, which a figure set beside another group's needs, since their wholes differ), `cedar_meter_list(meters)` amounts set against what each is for, and `cedar_difference_table(differences, group_labels, note)` what two compared groups differed on beforehand, a characteristic a row and a group a column under the bars that compare them (a card shows the difference; it never calls a comparison unfair). The feature computes every count and label and keeps the sentence as the figure's accessible text; the module only maps a part to its tone, the one its rows carry in the table beneath (Projections: `projection_draft_finding()`, `projection_miss_finding()`).
- **A chart of lines has one figure beside it, never a card a line.** The figure is the row's takeaway: a `cedar_takeaway_card()` in a `trend-row trend-row--takeaway`, as tall as the chart, with the term, the figure large, a few words for what it counts and, under a rule, what it is made of, each part keyed to its line (`series`, the line's place in the chart's colours: the `--series-*` tokens, `CEDAR_PALETTE`'s core, held together by `test-architecture.R`; the dotted key for the line the others are set against). It words no trend and repeats no line's terms: the chart draws the one and its hover holds the other. No sentence goes on the card, and a figure is never shown without its chart. `rate_lines_takeaway()` (`R/features/dfw-dashboard-view.R`) picks the figure from the chart's own rows, one of three kinds: the gap between two lines in points, with the two rates as its parts (Holds > At a Glance, Retention's warning signs); the lines' counts added together, a part a line where they are few (Graduation's The Three Groups, the College page's counts); or one line's latest rate with the count behind it (the College page's rates). A feature names the kind and the lines in a small function of its own (`retention_sign_count_takeaway()`), and the module draws it with `cedar_takeaway()`. A glance page gives each topic a row of its own, the full width: its figure beside its chart, its data and links under both (the College page).
- **Columns under a group heading are tinted, on every table, by the page.** `www/cedar-table-bands.js` finds each reactable with `columnGroups` and writes a rule for every group's columns from the `--table-band*` tokens (`www/cedar-custom.css`, a light and a dark value each), so a group reads as one block from its heading to its last row. Two groups side by side take two strengths, and a column outside every group stays plain. A module declares `columnGroups` and nothing else: no class and no background on a group or its columns. The cells' tint is translucent and carries no weight in the cascade, so row striping and hover show through it and a cell shaded for what it says (a class or a style of its own) keeps its shade. A browser suite reads the result with `readBands()` / `bandsFault()` (`tests/e2e/lib.mjs`).
- **Current-term snapshots** use `cedar_snapshot_table(spec)`: grouped measure rows, the current term as a bold tinted anchor column (optionally split into sub-columns, such as All plus each crosslisted code), and earlier comparison terms beside it, with an optional footnote. A feature-layer `prepare_*` adapter builds the spec with values already formatted (see `prepare_course_snapshot_tables()`); prefer it over a row of stat cards when each measure carries its own history.
- When a computation or component is currently inline and you touch nearby code, that's the moment to promote it to a helper and migrate the other callers — leave the codebase more standardized than you found it.

### Cards

**Every card is one of two kinds, drawn by its helper in `R/modules/ui-helpers.R` and nowhere else.** Read this list before drawing one; Admin > Card Gallery (`?tab=card-gallery`) draws every variant in the app's own stylesheet, in light and dark. A page that needs a look none of them has adds a variant to the helper (its CSS in the Cards block of `www/cedar-custom.css`, the helper's argument, the gallery, and the class list in `test-architecture.R`), in one change: never a class, a style or a wrapper of its own. In December 2026 the cards were drawn eleven ways, with four eyebrows and figures from 23 to 48 pixels, and a College card drawn as a link was underlined (ISSUES M115).

| Kind | Helper | Where it sits |
|---|---|---|
| Figure card, small | `cedar_stat_card(value, label, note, ..., eyebrow, scope, tone)` | one of a row of a few (`cedar_card_row(compact = TRUE)`), or a labelled row (`cedar_stat_row(label, ..., code, reference, below)`, `below` holding what belongs to its cards alone, such as the counts behind them) |
| Figure card, a finding | `cedar_finding_card(title, ..., scope, headline, caption, warn, tone)` | a finding: its count, then the bar, list or table it splits into; two to a row (`cedar_card_row()`) |
| Figure card, large | `cedar_takeaway_card(term, figure, reading, unit, parts)` | beside a chart, as tall as it ([below a chart](#below-a-chart); `cedar_takeaway()` draws it from a feature's figure) |
| Link card | `cedar_link_card(..., href \| button, current, icon, arrow, compact, stripe, empty, feature, hook, attrs)` | somewhere to go: a link (`href`) or a button a page's script reads (`button`, its `data-*`), drawn the same; `icon` and `arrow` for a page's card (Home), `compact` for one holding a figure (This Term's screens), `stripe` to set a group apart, `feature` for the one card a page leads with, as wide as the page (Home's featured question) |

A card's parts are the same in every kind, each from its own helper:

- **Eyebrow** `cedar_card_eyebrow(text, scope)`: the small capitals over a card, what it counts or opens, with its scope beside it in plain case.
- **Figure** `cedar_card_figure(value, label, unit)`: a figure with what it counts on one line (a finding's headline, a link card's count); `unit` follows the figure inside it, so a browser test reads the figure's first text node.
- **Label** `cedar_card_label()`: what a figure counts, on its own line.
- **Note** `cedar_card_note(..., tone, inline)`: a line under the figure; tone `better` / `worse` for a comparison with a direction, `caution` for a caveat, `link` for where to read more.
- **List** `cedar_card_list(labels, values)`: a short ranked list, a label and its value a row.
- **Bars** `cedar_compare_bars(bars)`: a few values on one scale, a label and its bar a row (`reference` greys a bar something is set against); a bar whose label alone would not say what it counts carries a `note`, a few plain words under the label (Course Pairs' cards).
- **Link card's words** `cedar_link_card_title()`, `cedar_link_card_text()`, `cedar_link_card_meta()`: a title (a span, never a heading: the group's heading names the cards), a sentence, and where it leads.

**Tones** (`CEDAR_CARD_TONES`, refused if unknown): `critical`, `warning`, `info`, `success`, `neutral` take a band's tint, for a card that counts one band; `reference` is the card the others are read against (a level's total, Gen Ed's all-unit row); `alert` (a finding's `warn = TRUE`) asks for action; `part` is a part under its total, quieter. A tone says what the card is to the page, never a colour chosen for looks.

`test-architecture.R` holds this: a card class written outside `ui-helpers.R` fails, a card class the stylesheet styles that no helper draws fails, and a colour set by a style pasted from a value (`style = paste0("color: ", …)`) is ratcheted per file, beside the fixed-string ratchet.

## Reuse before writing

Search these locations, in order, before implementing anything:

1. `R/trunk/utils.R` and `R/trunk/filter.R` — term math, `filter_class_list()`, `filter_DESRs()`, `add_next_term_col()`, `validate_population()`, etc.
2. `R/lists/` — `STATUS_REGISTERED`, `STATUS_WAITLIST`, `GRADES_DFW`, `GRADES_PASS`. Never inline `c("RE","RS","RR")` or grade strings.
3. `R/branches/` — `build_population()`, `build_comparison()`, `get_course_outcome_rates()`, `get_enrl()`, `get_course_section_counts()`.
4. The cone/branch tables above — an existing cone may already answer your question.

A concrete check: `grep -rn "your_concept" R/trunk R/branches R/lists` before writing a helper. Duplicated logic found later gets consolidated *up* a layer, never copied sideways.

## Readable package calls

Prefer bare function names for packages already loaded by the app/test harness (`filter()`, `mutate()`, `select()`, `bind_rows()`, etc.). Avoid `package::function()` prefixes when they only add visual noise. Use an explicit namespace only when it prevents ambiguity, calls a package that is not normally attached, or makes an uncommon dependency clearer.

## Complexity budget

- New cone functions: aim for < 150 lines per function. If a cone file passes ~500 lines, split by sub-question or extract branch helpers.
- New modules: UI and server for one tab, one file. If a module server passes ~300 lines, business logic has leaked in — extract it.
- No new dependencies (packages) without explicit user approval. Prefer what `renv.lock` already pins.
- Plotting: **native `plot_ly()` only.** No new `ggplot()` + `ggplotly()`. When you touch a function that still uses ggplot, convert it.

## Every change ships with

- A test in `tests/testthat/` filtering from the committed fixtures (never inline tibbles), run with `Rscript --vanilla -e "testthat::test_file('tests/testthat/test-<name>.R')"` from the repo root.
- An updated [layer-inventory.md](layer-inventory.md) row if you added or renamed a cone, branch, feature or module.
- No custom testing scripts. Use the committed test harnesses and gates below; do not create ad hoc shell, R, Node, Python, or browser-driver scripts to "just check" behavior unless the user explicitly asks for a new permanent test tool.

---
