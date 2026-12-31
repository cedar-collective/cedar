# Old issue numbers (before 2026-12-31)

Until 2026-12-31 defects were numbered I and improvements M. Entries open that
day have new numbers in [`ISSUES.md`](../../ISSUES.md); every other I or M number
is closed, and its entry is in [issues-2026.md](issues-2026.md). The projections'
model-source files still cite old numbers, because an edit to one rebuilds both
bundles at deploy, and so do the notes in the
`institution/` files, because an edit to a mapping file rebuilds tables.

| Old | New | Entry |
|---|---|---|
| I4 | D7 | Pre-change course ratios are confounded by career stage |
| I18 | D6 | cedar_degrees holds no associate degrees, so branch-campus completions read zero |
| I20 | D5 | cedar_programs holds almost no branch-campus students |
| I23 | D8 | Student IDs are hashed with the built-in default salt |
| I61 | D2 | Summer 2025 holds NR grades and reads as a DFW spike |
| I67 | D17 | A compiled Business board plans its writing choice before Composition II |
| I68 | D16 | Compiled boards that list Composition I as a choice plan it twice |
| I92 | D4 | Three readers still use a classification that depends on when the term was pulled |
| I94 | D9 | Retention says graduate students have no start on record, though many do |
| I96 | D22 | Browser suites act on a page before the server has redrawn it |
| I104 | D15 | A catalog scan on the Mac cannot verify catalog.unm.edu's certificate |
| I110 | D14 | The pull request's Synthetic checks rebuild their image from nothing once the build cache is full |
| I112 | D13 | A refresh run in the evening finds no file from today and stops after the fetch |
| I118 | D20 | A completion program's credit from elsewhere is drawn as elective tiles across eight semesters |
| I119 | D19 | A compiled board plans past eight semesters when a chain of upper-division courses starts in semester 5 |
| I124 | D18 | A compiled card shows 3 credits for a requirement whose title says 4 |
| I128 | D21 | The local app's R process is killed for memory in a long browser run |
| I134 | D10 | A section's capacity is its room's size, not its enrollment limit |
| I136 | D12 | A transform that stops part-way leaves tables the app will not start on |
| I139 | D11 | Four readers do not read a crosslisted class's listings on their own seats |
| I140 | D3 | A section with no part of term does not join its class list in eleven terms |
| I145 | D1 | A renumbered course with no rename on record counts as two courses |
| I152 | D25 | The runner's timing snapshot fails when a stub stage takes ten minutes |
| I156 | D23 | Pages not built ahead outlast the browser suites' limits on the local app |
| I158 | D24 | A loading overlay stayed up once over a Repeated Courses page that had finished |
| M1 | U3 | Grade-distribution buckets live outside the grade constants. |
| M2 | U4 | Census and term type derived by hand. |
| M3 | U5 | `max(term)` uses to review against the right-edge policy. |
| M4 | U18 | Metric explanations are duplicated. |
| M5 | E12 | Scope notes are missing where same-looking numbers differ. |
| M6 | E13 | The usage overview is not yet glanceable. |
| M7 | U36 | Untested analytical code. |
| M8 | U37 | Pipeline failures that could break production updates lack regression tests. |
| M11 | U23 | Silent fallbacks. |
| M13 | U24 | Business logic in modules. |
| M14 | U25 | Pages still written inline in `server.R`. |
| M15 | U26 | `ggplot` charts. |
| M16 | U27 | Oversized files. |
| M17 | U19 | Inline styles. |
| M18 | E14 | Bare headings. |
| M19 | E15 | Pathways' heatmaps are hard to read. |
| M21 | U1 | Install docs are unverified. |
| M22 | U28 | Misleading internal names. |
| M23 | U46 | Campus vocabularies differ by table. |
| M24 | E16 | Enrollment lifecycle labels differ by tab. |
| M29 | E17 | Count and rate columns are formatted per tab. |
| M30 | U6 | Regstats restates its default thresholds. |
| M31 | U48 | Projection `recent_history` saves a join collision. |
| M32 | E1 | Three terms' class lists carry no status dates. |
| M34 | E5 | Low Enrollment's schedule view judges a rounded average. |
| M36 | E33 | Pooling ABQ and EA hides a full online campus in the draft schedule. |
| M37 | F1 | Pathways cannot tell a field's B.A. from its B.S. |
| M38 | U38 | The class-list fixture carries student level as a name, production as a code. |
| M39 | U7 | The excluded-course list is matched by code outside the keyed readers. |
| M40 | U39 | Two scenario fixtures cannot build a student-term table with their programs. |
| M41 | E6 | Retention cohorts include concurrent-enrollment students. |
| M43 | E18 | Method text leads the page instead of the finding. |
| M45 | E19 | Per-term charts do not all use the Term types control. |
| M47 | E20 | Filter bars disagree. |
| M50 | E2 | Two branch units are named for something they do not teach. |
| M53 | U8 | Two readers still classify the class list instead of reading `cedar_attempts`. |
| M54 | U9 | A DFW rate is computed by hand, each with its own floor and rounding. |
| M57 | U40 | The fixture's major codes carry the degree. |
| M58 | E21 | Colours written into R code do not follow dark mode. |
| M59 | U31 | Each cache-warming script copies `global.R`'s load sequence. |
| M60 | U10 | Against Non-Takers standardizes to its comparison's rates by hand. |
| M61 | U11 | Readers of `student_population` each match its labels. |
| M65 | U12 | The list of MyReports reports is kept in three places. |
| M70 | U29 | The UI is built twice at start and `server.R` is read twice. |
| M75 | U32 | About one later session in four starts over a second slower than its neighbours. |
| M76 | U13 | A page's student scope (level, home campus) is written by hand. |
| M77 | U33 | An edit to `R/trunk/utils.R` rebuilds both projection bundles. |
| M80 | E22 | Retention follows an entering class in two sections that each choose their own students. |
| M81 | E34 | A choice whose every option is in one Gen Ed area still leaves that area's card. |
| M82 | E35 | The Liberal Arts and Integrative Studies board shows no Gen Ed cards. |
| M84 | U2 | Production needs a cleanup. |
| M85 | U14 | The degree report's name for a bachelor's degree is written in three places. |
| M86 | U34 | Staging the catalog readings at start can hold every page for up to half a minute. |
| M87 | E23 | A line with no trend reads the same whether it holds steady or swings. |
| M89 | E3 | Did Passing It First Help? measures its two groups at different points. |
| M90 | U20 | A first letter is capitalised by hand in nine files. |
| M91 | U15 | The minor declaration types are written by hand beside their constant. |
| M92 | E4 | Degree Explorer's Liberal Arts map leaves out students Pathways counts with it. |
| M93 | E24 | "How this is counted" holds how to read a chart on many pages. |
| M95 | E25 | Coming Back's Over Time lines compare a course with students at other class standings. |
| M96 | E26 | A page's terms are chosen four ways. |
| M97 | U16 | A course level's label is typed by hand in many files. |
| M98 | E27 | At a Glance's Coming Back card can leave out students its table counts. |
| M99 | E28 | A status word in a table is drawn as a pill four ways. |
| M100 | E7 | Two sections of Retention disagree on whether the first entering class can be read. |
| M101 | E8 | Open Seats groups delivery codes itself and calls hybrid face-to-face. |
| M102 | U41 | Some test declarations spell a student's level the way the class list codes it. |
| M103 | E29 | Charts behind a switch may still change scale with it. |
| M105 | U47 | Graduation matches a degree plan's course codes without resolving renames. |
| M106 | E30 | A signed gap in points is formatted by hand in many files. |
| M107 | U35 | Any edit to `course_code_history.csv` makes every measure table stale. |
| M108 | U21 | Trends are still computed for lines no page words. |
| M109 | U42 | The synthetic app can fail without a check saying so. |
| M111 | U43 | The module inventory leaves out module files. |
| M112 | E9 | Two "similar students" comparisons leave out the comparison group's own error. |
| M113 | U17 | Each page shapes its own lines for `plot_rate_lines()`. |
| M116 | E10 | Two ways to read a course's students in their other courses. |
| M117 | E31 | "How to read" folds sit under charts whose reading is not obvious. |
| M118 | E11 | Course Pairs counts a retake like a first attempt. |
| M119 | U44 | This Mac's R library is not the one `renv.lock` pins. |
| M120 | U45 | The report tour's steps for a page do not run with a change to that page. |
| M121 | U22 | The changelog notice is switched off and still wired. |
| M122 | E32 | Part of term and term are still shown as codes in some lists. |
| M123 | U30 | `build_high_waitlist_review()` has no caller. |
