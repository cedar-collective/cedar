# CEDAR Development Reference

Open-source Shiny analytics platform for higher-ed curriculum, enrollment and student experience at UNM. Data comes from Banner/MyReports extracts. The primary audience is IR staff and deans using the app; the secondary audience is analysts calling cones in RStudio.

**This file carries the rules.** They are hard-won decisions, not suggestions. The evidence, measurements, history and per-function detail live in `docs/developers/` and are **linked, not imported**: read a page when the work needs it. Defects and cleanup are in `ISSUES.md`; new functionality, enhancements and strategy are in `ROADMAP.md`. When in doubt about data structure, the authoritative source is `R/data-parsers/transform-to-cedar.R`.

**One home per fact.** A rule lives here, its reasoning and measurements on the linked page, a defect's status in `ISSUES.md`, a plan in `ROADMAP.md`, and what a PR changed in git. Do not restate one in another; link to it. Code cites an open issue only, as `ISSUES D12`; the comment gives the reason in its own words, and the citation goes when the entry does.

| Topic | Page |
|---|---|
| Table schemas; how each loaded table is built and gets its units and course ids | [data-model.md](docs/developers/data-model.md), [data-transformation-myreports.md](docs/developers/data-transformation-myreports.md) |
| Where the data model is heading and why (the domain model) | [ADR-001](docs/developers/architecture-decisions.md#adr-001-move-cedars-tables-from-report-shaped-to-domain-shaped) |
| The mapping files that decide every unit | [ADR-002](docs/developers/architecture-decisions.md#adr-002-explicit-mapping-files-replace-runtime-department-inference), [mapping-review-guide.md](docs/developers/mapping-review-guide.md) |
| `cedar_student_terms`: one definition of enrolled and returned | [student-terms.md](docs/developers/student-terms.md) |
| Which `academic_studies` fields may describe a past term | [field-reliability.md](docs/developers/field-reliability.md) |
| DESR vs class-list enrollment; the term calendar; Regstats baselines | [enrollment-measures.md](docs/developers/enrollment-measures.md) |
| The four right edges and the failures behind them | [right-edge-policy.md](docs/developers/right-edge-policy.md) |
| Why every course metric is grouped by campus | [campus-policy.md](docs/developers/campus-policy.md) |
| What is CEDAR and what is UNM | [audits/institution-boundary-audit.md](docs/developers/audits/institution-boundary-audit.md) |
| Recording what the data means; anomaly screens | [data-anomalies.md](docs/developers/data-anomalies.md) |
| What each branch, cone, feature and trunk file is for | [layer-inventory.md](docs/developers/layer-inventory.md) |
| Cache keys and the incidents behind the cardinal rules | [caching.md](docs/developers/caching.md) |
| Module tables, plots, CSS, URL state, page structure | [shiny-modules.md](docs/developers/shiny-modules.md) |
| Enrollment projections: the contract | [enrollment-projections.md](docs/developers/enrollment-projections.md), [forecasting-lessons.md](docs/developers/forecasting-lessons.md) |
| Degree Explorer and the catalog tooling | [degree-explorer-rules.md](docs/developers/degree-explorer-rules.md), [degree-requirements.md](docs/developers/degree-requirements.md), [catalog-scanning.md](docs/developers/catalog-scanning.md), [catalog-normalization.md](docs/developers/catalog-normalization.md) |
| Running tests, fixtures, environments | [testing.md](docs/developers/testing.md), [e2e-testing.md](docs/developers/e2e-testing.md) |
| Where a slow page's time goes; profiling a session or a cone; which times a test holds | [performance-monitoring.md](docs/developers/performance-monitoring.md) |
| The synthetic institution | [synthetic-institution.md](docs/developers/synthetic-institution.md) |

---

## Architecture Layers

```
global.R       — runs once at start: data loading, library loading, load_funcs()
ui.R           — page_navbar() structure; mounts module UIs
server.R       — module wiring + legacy inline handlers; its last line hands
                 Shiny the function global.R compiled
R/lists/       — static constants and the readers of the institution files
R/trunk/       — pure infrastructure (filter, utils, cache, logging, data I/O)
R/branches/    — reusable CEDAR domain computations
R/cones/       — single-question analyses
R/features/    — app-facing orchestrators and payload builders
R/modules/     — Shiny UI/server pairs
tests/testthat — unit tests
```

**Load order (`R/trunk/load-funcs.R`):** lists → trunk → branches → cones → features → modules.

| Layer | Calls | Never calls | Test |
|---|---|---|---|
| lists | nothing | — | Is it a static constant or lookup? |
| trunk | lists | branches, cones, features, modules | Would it work for a different analytics project? |
| branches | trunk, lists | cones, features, modules | Is it reused by several cones/features/modules? |
| cones | trunk, branches | other cones, features, modules | Does it answer exactly one analytical question? |
| features | trunk, branches, cones | modules | Does it assemble several analyses into a payload? |
| modules | trunk, branches, cones, features | — | Is it a Shiny UI/server pair? |

Hard rules, no exceptions:

- **Cones never call other cones.** A function that needs several belongs in `features/` or `modules/`.
- **Cones and branches never touch global state.** No `exists("cedar_sections")`, no reading `data_objects`: every table is a parameter, optional enrichment an optional parameter (`get_course_persistence()`'s `student_terms`). `tests/testthat/test-architecture.R` fails on a global read.
- **Modules contain zero business logic.** No `group_by`/`summarize` pipelines in a module server: collect inputs into `opt`, call a cone or branch, render.

**Platform vs institution.** Every file in `R/lists/` opens with `# CEDAR-PLATFORM:` or `# CEDAR-INSTITUTION:`. Institution data lives in plain CSVs under `institution/<id>/` (chosen by `CEDAR_INSTITUTION`, default `unm`): the subject → department → college hierarchy, programs, campuses, student levels, classification stages, course-level bands, Gen Ed areas, excluded courses, population groups, projection scopes, text maps, `course_code_history.csv` and `program_code_history.csv` (which code replaced which). Each is validated at startup by `R/lists/institution_files.R` through `CEDAR_CONFIG_FILE_SPECS`. An adopter replaces exactly those files. **Platform code may read an institution constant through a name; it may never contain one.** `test-architecture.R` fails on institution codes as literals outside `R/lists/`; mark a deliberate exception `INSTITUTION-OK:` with a reason. The same test ratchets silent `tryCatch` fallbacks per file (ISSUES U23): each file's allowance may only go down.

---

## CEDAR Data Tables

Lowercase snake_case columns; legacy uppercase names are deprecated. How each table is built, every column, and how rows get their units and course ids: [data-model.md](docs/developers/data-model.md).

| Table | Grain | What it is |
|---|---|---|
| `cedar_sections` | DESR section row | `term`, `crn`, `subject_course`, `campus`, `department`, `enrolled`, `total_enrl`, `is_combined`, `is_topics` |
| `cedar_registrations` | student × course × campus × term | the class list (was `cedar_students`; its file is `cedar_registrations.qs` since 2026-11-09, read through `cedar_table_file()`): `student_id`, `registration_status_code`, `final_grade`, `level`, `part_term`. **Saved and loaded without the student's description** (`thin_class_list()`; the transform saves it once per student-term as `cedar_class_list_descriptions`, which builds `cedar_student_terms`): a reader attaches classification, major, home campus or level from `cedar_student_terms` (`attach_student_descriptions()`) |
| `cedar_programs` | student × term × program | declarations: `program_code`, `dept_code`, `college_code`, demographics. Its `*_credits_*` columns are pull-stamped (field reliability) |
| `cedar_degrees` | awarded degree | `degree`, `program_name`, `dept_code` |
| `cedar_student_terms` | student × term | **CEDAR's one definition of an enrolled student-term** (`enrolled`) and of return (`returned_next_regular_term`, `return_observable`); running credits and grade points (`cumulative_*`, `timeline_valid`; `build_gpa_timeline()` divides them); primary major and classification. Built in the transform; the app stops without it ([student-terms.md](docs/developers/student-terms.md)) |
| `cedar_terms` | term | the term dimension: the right edges as flags (`is_settled`, `is_graded`, `in_progress`, …), season, next/previous regular term, first day, census date, the day registration opened |
| `cedar_dims` | — | the mapping files as dimension tables (`colleges`, `units`, `subjects`, `programs`, `settings`); names through `unit_names()`, `college_code_names()`, `subject_units()`, `name_program_codes()` |
| `cedar_courses` / `cedar_course_codes` | course / code | the course dimension: one `course_id` per chain of confirmed renames in `course_code_history.csv` |
| `cedar_attempts` | student × course × campus × term | the attempt measure table: every graded attempt classified once (`outcome_category`; `outcome` pass / dfw / NA), to `last_graded`, with the section's instructor; **what every grade-reading analysis reads** ([attempts.R](R/branches/attempts.R)) |
| `cedar_course_terms` | course × term × campus × part of term | the course-term measure table, the class list's side and the schedule's side full-joined: class-list counts (`registered`, `dr_*`, `wl_all`, `cl_total`, `census_enrl`, `first_day_enrl` with `first_day_basis`), outcome counts (`attempts`, `passed`, `dfw`, `withdrawn`; NA past `last_graded`) and the active offerings (`sections`, `listed_sections`, `sections_matched`, `seats`, `seats_known`, `desr_enrl`; a crosslisted class is one section, under its home listing, and **each listing has its own seats**: seats, headcount and first day are over the sections listed under the row's code (`listed_sections`), so a partner listing's row has 0 `sections` and its own seats, a class's seats are its listings' rows added together, and a per-course reader tests `listed_sections`); **NA on a side means that source has no row**, never zero, and a reader says which side is missing instead of filling one from the other; no cross-term means; **what every count and fill analysis reads**, scoped by `filter_course_terms()`. The two deliberate class-list counts left are section-scoped (the Enrollment page's Courses table, by section) or a crosslist family deduplicated across its listings (the Course Report), each marked where it counts ([course-terms.R](R/branches/course-terms.R)) |
| `cedar_course_flows` | campus × source course × term × destination course × next term | the flow measure table: every next-regular-term course pair with `n_students`, registered students on the same campus both terms, to `cedar_longitudinal_edge()`; summer is not a step (a Spring's next regular term is Fall, a Summer's is Fall, nothing's is Summer); **what every term-after and term-before analysis reads** (`get_course_destinations()`, `get_course_feeders()`); a same-term pair is not a flow and is counted from the class list ([course-flows.R](R/branches/course-flows.R)) |

The dimensions and `cedar_courses` are built at startup and held in `data_objects`; neither is saved. **The measure tables (`cedar_attempts`, `cedar_course_terms`, `cedar_course_flows`) are built by the transform** (`transform_measures()`, ADR-001 step 6) over the class list as the app loads it, stamped with the mapping files and `cedar_min_term`, and **the app only loads them**: a stale or missing one stops startup with the rebuild command (`cedar_load_measure_table()`); the deploy gate rebuilds them in its own process. No loader builds a measure table (`test-architecture.R`).

**Every unit and every course id is attached at load, in one place.** No saved table stores a unit or a college. Every loader (`global.R`, the cache-warming scripts, `scripts/cedar-repl.R`) calls `attach_default_units()` and `attach_course_ids()`:

- **Units:** `attach_unit(rows, dims, hierarchy)` (`R/branches/dims.R`) is the only code that resolves a unit; `test-architecture.R` ratchets every other site. The default columns (`department`, `college`, `dept_code`, …) mean the subject's unit (sections, class lists) or the program's unit (declarations, degrees, student-terms). A reader that wants another hierarchy calls `attach_unit()` with its own `cols`, never into those names.
- **Course ids:** on the loaded `cedar_sections` and `cedar_registrations`, `subject_course` **is the course** (`course_id`), and `listed_code` is the code the registrar used that term. A reader that filters, groups or joins on `subject_course` follows a renamed course with nothing to remember; one that names the term's code reads `listed_code`. A picked code resolves through `course_id_of()` / `course_ids_of()` or the shared `course` filter. The saved files keep the registrar's code: annotate, never mutate.
- **A cache over the loaded tables records `course_code_renames()`** in its key or on its payload.

**The mapping files decide every unit.** A program's unit comes from `programs.csv`, a course's from `subjects.csv` (by subject, section college and level). **A code with no confirmed row has no unit (`NA`)** and is listed on Admin > Mappings and in the transform's mapping audit, never given a department named after itself. Programs no department owns are `basis = no_unit`. A code not yet decided reports Banner's college, labelled `college_basis = "banner"`. A decision is an edit to the file, through a PR, taking effect at the next start. **The self-named fallback must not return** (EC-14 in `test-transform-status.R` guards it). A department's rows are those whose own `dept_code` it is (`filter_programs_to_dept()`), never rows matched by program name. A pre-major's flag and target are the file's (`is_pre_major`, `leads_to`), never inferred from an F prefix.

**`dept_code` ≠ subject prefix.** Geography is `GES` but its courses are `GEOG`. Go through `subject_units(dims)`; never filter `subject_course` by `dept_code`. A student-term's major is `cedar_student_terms$primary_major_code`, named through `name_program_codes()`; never introduce an ad hoc program → department map.

**Course suffixes.** `C` (`BIOL 2110C`) is combined lecture+lab, `is_combined = TRUE`: count offerings with `n_distinct(subject_course)`, never `n_distinct(crn)`. `L` (`PHYS 151L`) is a standalone lab with no flag.

**Data semantics are recorded as data, not coded as exceptions.** When a code changes meaning or joins only by a non-obvious key, write it into `CEDAR_DATA_SEMANTICS` (`R/lists/data_semantics.R`). **Annotate, never mutate:** an entry explains a value and must never rewrite rows. A mapping error is corrected in the mapping files. Anomaly screens (`R/branches/data-anomalies.R`) produce candidates, never verdicts ([data-anomalies.md](docs/developers/data-anomalies.md)).

**Term codes** are `YYYYSS`: 10 spring, 60 summer, 80 fall; numeric sort is chronological. A term code is an identifier: six digits, no separator or decimal (`202580`). Prefer `Fall 2025` on reader-facing surfaces.

### Field reliability — what may be claimed about a past term

**A hard rule.** MyReports' Academic Studies returns cumulative figures as of the pull, stamped onto every historical row. A field may be used in a claim about a past term only if it is **pull-independent** and **varies within a student's history**.

| Field (`academic_studies`) | Verdict |
|---|---|
| Semester credits attempted/earned, total credits, semester GPA | safe |
| Student classification, level, academic standing | safe |
| Major / program (after normalising `Pre-`) | safe |
| Institution credits, overall credits | **banned** for per-term claims |
| Institution GPA | **banned** for per-term claims and for matching |

Forbidden: any "how far into their degree" claim from a banned field. The sanctioned replacements: `build_credit_timeline()` (running totals from `cedar_student_terms`), `build_gpa_timeline()` (`gpa_entering` excludes the term's own grades), and `student_classification`. **Filter on `timeline_valid`** (fail closed on NA) and say how many rows were dropped. A frozen field may be displayed as a labelled current-state description, never matched on; never add one to `continuous_cols`. **Two exceptions**, each with its conditions on the page: for a student observed to have left, the stamped totals on their last term's row are what they left with (`get_exit_credits()`); and a bachelor's graduate's total on the degree record is what they finished with, when they did not enroll at that level again (`get_degree_credits()`). **Guard small cells on any progress axis**, the band and the cell separately (`get_gen_ed_grad_profile()`'s `min_band_n` / `min_n`). Add a field only after running it through both tests: [field-reliability.md](docs/developers/field-reliability.md).

---

## Registration Status Codes

Defined in `R/lists/status_codes.R`; never inline the strings.

| Constant | Values | Meaning |
|---|---|---|
| `STATUS_REGISTERED` | `RE`, `RS`, `RR` | currently registered |
| `STATUS_WAITLIST` | `WL` | waitlisted |
| `STATUS_DROP_EARLY` | `DR`, `DD` | early drop: no grade consequence, never DFW |
| `STATUS_DROP_LATE` | `DG`, `DW` | late drop: a withdrawal |
| `STATUS_DROP_ALL` | all four drops | |

**Waitlist demand is class-list true demand:** distinct WL students after removing anyone registered in the same course title, term, delivery campus, college and part-of-term group, through `R/branches/waitlist-demand.R`. Never sum `cedar_sections$waitlist_count` or `calc_cl_enrls()$wl_all` for it; the DESR count is a labelled fallback only. A past term's small count does not show earlier demand was small.

## Enrollment Measures

DESR `enrolled` (`cedar_sections`) is the section headcount at the file pull: near peak for the current term, post-drop for past terms. Class-list `registered` counts students still registered at the pull. **Neither is a census freeze**, and comparing them, or one across terms pulled at different points, biases any demand or capacity analysis.

Reconstruct a lifecycle point from status codes: **census** = `registered + dr_late` (`add_census_enrl()`), **final** = `registered`, **ever registered** = `registered + dr_all`. **First day** is `calc_first_day_enrl()`, from status dates against each section's start. Census is the 15th day of instruction, three weeks after the first day, not "a week later"; read `start_date` and `census1` per section and never hardcode the interval ([enrollment-measures.md](docs/developers/enrollment-measures.md) has the calendar). Baselines: `calc_census_enrl_baselines()`, `prior_only = TRUE` for Regstats.

**Fill.** Derive it from class-list counts at one explicit lifecycle point, never from the DESR snapshot. A course is *near full* at `CEDAR_NEAR_FULL_FILL` (90%) and *full* at `CEDAR_FULL_FILL` (98% of seats on the first day), both in `R/lists/seat_fill.R`; never write either as a literal and never call a 90% course full. A term with no status dates has no first-day count and is not judged, never filled in from census.

## Grades and the DFW policy

Use the constants in `R/lists/grades.R` (`GRADES_DFW`, `GRADES_PASS`, `GRADES_PASS_SUB_C_OPT_IN`, `passing_grades`); never hardcode grade strings.

**Only A+ through C and CR pass by default. Every other recorded, non-audit grade, plus late drops, is DFW. Early drops are never DFW.** Not negotiable per cone:

- C-, D grades, F, W, I, NC, NR, P, S, retake variants and unfamiliar codes are DFW. AUD is excluded regardless of status. A blank grade is excluded unless late-drop status supplies the withdrawal.
- A visible page control may opt in to `GRADES_PASS_SUB_C_OPT_IN` (C- and D pass); it must never activate silently, and a page without the control says it uses the default.
- Most withdrawals post as DG/DW status, not W grades: a grade-only DFW undercounts W. Track early drops separately (`dr_early`), never in DFW.

The classifier is **`classify_enrollment_outcomes()`** (`R/trunk/utils.R`); `classify_grades()` for grade-only frames. Course-level rates go through `get_course_outcome_rates()` over `cedar_attempts`; a reader that wants every attempt's outcome reads `cedar_attempts`, classified once by the transform, and never reclassifies the class list. Bump `CEDAR_OUTCOME_POLICY_VERSION` when classification changes: a saved `cedar_attempts` under another version is refused by the app and rebuilt by the transform (at deploy, by the gate). The transform keeps one class-list row per student, course, campus and term, the row `STATUS_PRECEDENCE` ranks first (`dedup_class_list_rows()`). Docker mounts `CEDAR_DATA_DIR` from `.env`, which need not be the repository's `data/`.

**A change to what a fact table stores bumps its entry in `CEDAR_FACT_SCHEMA_VERSIONS`** (`transform-to-cedar.R`) in the same change: a column added, renamed or removed on sections, the class list, programs or degrees, or a stored value that changes meaning. The deploy gate rebuilds a table saved under another number before the app starts (about 10 minutes for all four, with the derived tables); without the bump the app starts on yesterday's files.

## Right edges

**Never bound an analysis with `max(term)`, a hardcoded term, or arithmetic on `cedar_current_term`.** Use the edges `cedar_report_edges()` computes once at startup (`R/branches/data-edges.R`), also on `cedar_terms` as flags:

| Edge | Use it for |
|---|---|
| `last_graded` | anything that reads a grade |
| `last_enrolled_complete` | settled enrollment reporting; the hard edge for every longitudinal analysis |
| `last_enrolled` | descriptive current-registration charts only, with every term after `last_graded` labelled in progress (`mark_plotly_terms()`) |
| `last_degree` | completions |

- **Current enrollment is never hidden** from descriptive charts; it is labelled. SCH is attempted hours at census (`filter_sch_rows()`).
- A term counts as settled by pull date against its start, never by comparing row counts to prior years. An edge that cannot be determined is `NULL` and fails closed; startup stops without the settled and graded edges. Say which edge you used (`cedar_edge_note()`).
- **A student's or a group's own latest term is not an edge:** mark the line `MAX-TERM-OK:` with the reason. `test-architecture.R` counts every `max(term)` and `slice_max(term)` without one (ISSUES U5).
- **Longitudinal follow-up** (retention, persistence, flows, sequences) stops at `last_enrolled_complete`, or `cedar_longitudinal_edge(edges, grade_dependent = TRUE)` when it reads a grade. Never let a partial term into a cohort, denominator or cache key.
- **A row with no posted grade is unknown, never a failure.** Filter to `last_graded` before classifying; no catch-all `TRUE ~ "failed"`.
- **An A→B analysis needs an opportunity edge:** drop A rows whose follow-up term is past `last_enrolled_complete`, report how many, and keep that separate from B's outcome edge.
- Distinguish strictly earlier (`term_y < term_x`) from same-term completion; never call a concurrent course "before".
- `cedar_current_term` and `cedar_default_term` (`config/shiny_config.R`) are settings, not edges. A page that follows registration opens on `cedar_default_reg_term`, which moves to the next term on its own once students register for it (`cedar_registration_term()`).

Details and the failures behind each: [right-edge-policy.md](docs/developers/right-edge-policy.md).

## Campus

**Any analytic grouped by course is also grouped by campus.** Wherever `subject_course` is in a `group_cols`, `group_by()`, `count()` or join key, `campus` is beside it. A campus-blind aggregate is not an error; it is a plausible number wrong by 25–35%.

- Group, don't just filter; a campus filter is the user's scope choice, never a substitute for the key.
- Carry campus through every join and into plot keys.
- Keep headline totals independent of the display grain; sibling tables on one page share a grain.
- `campus` is the campus that taught the section; `student_campus` is the student's home campus. They disagree on 28% of rows. Course analytics scope on `campus`, through `cedar_filter_campus()` / `CEDAR_CAMPUS_DEFAULT`, never a bare `c("ABQ", "EA")`.
- Scoping the cohort is not scoping the outcome: retention's outcome is UNM-wide.
- A deliberate campus-neutral operation carries a `CAMPUS_ROLLUP:` comment with the reason; `test-architecture.R` enforces it. The existing ones: `get_course_pairs()`, `get_course_timing(opt$group_campus = FALSE)`, the projections' `abq_ea_course_market`, Course Formats' main and online campuses read together by delivery (`.course_format_campuses()`), and the home-campus grain of `get_course_cohort_effect()` / `build_course_cohort_context()`.

Reasoning and the inventory: [campus-policy.md](docs/developers/campus-policy.md).

---

## Writing a cone

Each cone is one file in `R/cones/` answering one question. It takes CEDAR tables plus `opt = list()` and returns a tibble or named list: no Shiny, no side effects, no other cones. **Before writing anything, check [layer-inventory.md](docs/developers/layer-inventory.md) and `grep` the source**: an existing function may already answer it.

- **A new cone is a filter and a join over the measure tables** (`cedar_attempts`, `cedar_course_terms`, `cedar_course_flows`, `cedar_student_terms`). It reads `cedar_registrations` only for a fact no measure holds (a same-term pair, a cohort defined by registration), and it never recounts what a table holds. `R/cones/major-course-units.R` is the worked example: two tables in, one join, one count.
- Validate required columns up front and stop loudly.
- The edges reach a cone as `opt$data_edges` (`cedar_data_edges()` output, `data_objects$cedar_edges` in the app); bound with `cedar_longitudinal_edge()` and record the edge on the result.
- Source the file from the cone list in `R/trunk/load-funcs.R` (files are listed, not globbed; the test suite loads the same list) and add its row to the inventory.
- Reuse `filter_DESRs()` / `filter_class_list()`, and `ungroup()` immediately after `filter_DESRs()`.
- Define an explicit output contract; no trailing `everything()` unless documented.
- `cedar_debug()` for key counts (guard with `exists("cedar_log_level")` if sourced standalone); `%||%` for `opt` defaults.
- Never silently recover from missing schema, malformed input, or an impossible empty join.
- Tests use the committed fixtures, never inline tibbles.

**Grades in cones:** the outcome hub (`R/branches/course-attempts.R`) reads `cedar_attempts`, never the class list: `get_course_outcome_rates(attempts, opt)` (DFW, W, D/F, below-C, early drop), `get_grade_distribution()`, `get_course_dfw_demographics()`, `get_course_dfw_context()`, and `prepare_course_attempts()` for the scoped rows, all counting `attempt_outcome_flags()` over the stored `outcome_category`. The scope options are the class list's (`filter_attempts()`); the edge is the table's. `dfw_pct = (failed + late_dropped) / (passed + failed + late_dropped) * 100`.

**Plots** may live in the domain file they draw, in marked calculation / plot-prep / plotting sections. They take prepared results and never re-filter raw tables, read globals or recompute. `prepare_*_plot_data()` shapes, `plot_*()` builds; `term_axis_factor()` for term axes; colours from `build_color_map()` / `CEDAR_PALETTE` / `CEDAR_SEMANTIC_COLORS`. **Native `plot_ly()` only**; convert a `ggplotly()` when you touch it. No `brewer.pal()` outside `utils.R`, no tab-local palettes. **A chart a switch redraws keeps one scale across the switch's choices**: its axis range comes from every choice's values (`shared_axis_range()`), so the switch moves the marks, never the scale.

**Populations.** A population is a tibble of `student_id`s built by `build_population()` (`R/branches/population.R`) and passed to population-aware cones as `population` (never `cohort`). **It selects major codes, never names** (`resolve_focal_programs()`; a program in CEDAR is a major code, its degree a separate attribute: [major code and program code](docs/developers/data-model.md#major-code-and-program-code-what-a-program-is)): a renamed program is one program through its confirmed rows in `program_code_history.csv` (`program_successions`), a pre-major joins through `leads_to`, and two programs that share a Banner name stay two. Read the CONCEPTS block at the top of `population.R` before working there. Never re-derive entry terms from a student's whole program history: `population$first_unit_term` is scoped to the focal programs. New population types are `build_X_population()` helpers wired into `build_population()`. Observational comparisons use `build_comparison()` / `compute_balance()` (`branches/comparison.R`).

**Trunk helpers first** (`R/trunk/utils.R`, `filter.R`): `add_next_term_col()`, `add_term_type_col()`, `term_diff()`, `fmt_term()`, `keep_home_sections()`, `validate_population()`, `compute_trend()` / `compute_windowed_trend()`. Gotchas:

- `filter_DESRs()` may return grouped data: `ungroup()` before `count()`, `summarize()` or a join.
- Never scalar `&&` / `||` inside `filter()` with row-vector logic; branch outside the pipeline.
- A summary with a different filter scope is its own named output, documented on the page.
- Set the status option explicitly for each filter pass.
- `compute_windowed_trend()` with `group_modify` over course pairs hangs; use vectorized `group_by + summarize`.
- `$` partial-matches on a list: `edges$last_enrolled` silently returns `last_enrolled_complete` when `last_enrolled` is absent. Read an edge or an option that is a prefix of another with `[[`.

**Opt lists:** `opt = list()` is the last argument, resolved with `%||%`. Common keys: `term`, `campus`, `dept_code`, `college`, `level`, `min_n`, `subject_code`, `include_summer`. Option objects use `dept_code`; the table column is `department`; `department_code` is not used.

**Data-flow notes.** Dept Trends passes unfiltered `cedar_registrations` to `get_credit_hours_for_dept_trends()` and filtered students to `credit_hours_by_major()`; every SCH function also takes `cedar_sections`. `credit_hours_data$level` includes `"total"`: filter to it to avoid double counting. `get_stopout()` calls `add_next_term_col()` internally.

## Caching

Infrastructure is in `R/trunk/cache.R` (Regstats keeps its own). A miss returns `NULL` and the caller recomputes; write atomically (`.tmp` then rename).

- **Cardinal rule 1: the key encodes every input that changes the result.** Add a new option to the key in the same change, and check the key string changes. Cover data freshness and a manual version counter; prefer hashing the whole option set.
- **Cardinal rule 2: never persist configuration in a payload.** Palettes, thresholds, flags are read live; if a payload must record its config, put it in the key.
- `DEPT_CACHE_TABLES` declares each Dept tab's sources. `cache_dept_tab()` strips `data_objects_filt` and the palette. Dept Trends fingerprints the palette in its key; the Dashboard does not, so a palette change there bumps `cedar_dept_dashboard_cache_version`.

The incidents behind the rules: [caching.md](docs/developers/caching.md).

## Shiny modules

Every new tab is a module (`R/modules/pathways.R` is the full pattern, `headcount.R` the extraction template). Don't refactor inline `server.R` tabs unless you are touching them anyway. Details: [shiny-modules.md](docs/developers/shiny-modules.md).

- **Data lives in `data_objects`, not bare globals**; pass tables to the module server explicitly.
- One file per module, sourced after cones; UI in `ui.R`, server in `server.R`.
- Errors caught with `tryCatch` + `showNotification()`; slow work behind `cedar_loading_overlay()`, opened by its run button or by `cedar_with_loading()` (never `withProgress()`); large choice lists with `updateSelectizeInput(server = TRUE)`; a box that picks from every course is `course_picker_input()`, filled with `course_picker_choices()`.
- An Explore tool modeled on Open Seats copies the whole run pattern: overlay, report timer, `*_load_complete` message, URL copy, autorun.
- **Every page loads one way** ([how a page loads](docs/developers/shiny-modules.md#how-a-page-loads)): a page that opens with results is grayed from its first frame (`open_on_show = TRUE`); one that waits for a choice shows its prompt where the results go (`empty_state()`, `cedar_until_run()`), never its sections standing empty; a run button opens its overlay at the press (`run_button =` its full id), and the overlay lifts only once the server is quiet. An exception is listed on that page with its reason.
- **A run button waits for what it needs:** disabled, with a hint, until its inputs hold a value (`cedar_requires()`); one that waits on server state, such as a defined population, is set with `updateActionButton(disabled =)`. The server's own check stays as the last guard.
- **A College control shares the session's college**: the filter-bar builders wrap it in `cedar_carried_input()`, and a hand-written one does the same. The college is put into the next page and runs it, its button pressed for the reader, so what a page shows always matches its controls; a page reads the control only on its run, and a picker whose choices a college rewrites is marked `role = "narrower"` ([the session's college](docs/developers/shiny-modules.md#the-sessions-college)).
- **A result shared across sessions is read through `cedar_shared_result()`** inside a plain reactive, after its `req()`; never `bindCache(..., cache = "app")`, which keeps a failed `req()` for every session until a restart (`test-architecture.R` fails on one).
- **A page everyone opens on the same view, with a slow first build, is built ahead**: its module makes each shared result as a job (a key and a build) in one function, read by its reactive and by `cedar_preload_shared_results()` (called from `global.R`), so the result built ahead is the one the page asks for. Course Dynamics > Downstream is built ahead the same way for the courses analysed most: a key, a build or what a control opens on changes in the job function, never beside it. Nothing is saved to disk ([built ahead](docs/developers/shiny-modules.md#results-shared-by-every-session-and-built-ahead)).
- **Input values match data values**: level is `"lower"`/`"upper"`/`"grad"`; map labels to values in the server.
- **Tables are interfaces**: pick an explicit display-column order in the module.
- **Columns under a group heading are tinted, on every page, by the page itself** (`www/cedar-table-bands.js`, the `--table-band*` tokens): a table declares `columnGroups` and nothing else, never a class or a background on a group or its columns ([shared visuals](docs/developers/shiny-modules.md#standardize-counts-and-shared-visuals--always-prefer-a-helper)).
- Shared UI helpers and CSS classes only; no inline `style =` or one-off classes. **Every card comes from its helper** in `ui-helpers.R`: a figure card in three sizes (`cedar_stat_card()`, `cedar_finding_card()`, `cedar_takeaway_card()`) or a link card (`cedar_link_card()`). Read [the card list](docs/developers/shiny-modules.md#cards) before drawing one; a new look is a variant added to the helper, never a page's own class or style (`test-architecture.R` fails on either).
- **Every colour is a token with a light and a dark value** (`www/cedar-custom.css`; dark mode is `html[data-bs-theme="dark"]`, set by `www/cedar-theme.js`). No hex in a rule or an R style; tables read `cedar_tbl_theme`'s tokens, and plotly figures get their surface colours from `cedar-theme.js` ([dark mode](docs/developers/shiny-modules.md#light-and-dark-mode)).
- **Every section is a heading, one plain sentence saying what it answers with a very brief summary of how it is counted (who is counted, grouped by what), and the full counting behind the "How this is counted" link** (`subtab_header()` → `dashboard_section()` → `dashboard_subsection()`, each with `method =`): denominator detail, exclusions and tuning thresholds go in the method slot, never an open blue box; a definition every number reads by (what a warning sign is) is stated on the page ([explaining a section](docs/developers/shiny-modules.md#explaining-a-section)). Never a bare `h3()`–`h6()`. Two sections showing the same numbers, or the same sentence twice, is a bug. Shared metric text comes from `docs/_data/definitions.yml` via `cedar_definition_note()`; a section's plain account of what it shows is its paragraph in `docs/_data/concepts.yml` (`concept =`), written before the section.
- **Under a chart only the chart shows.** What sits below it is folded, closed, by what it holds: the table behind it in a brown data fold (`cedar_data_panel()`, "Data behind the chart", full width), a column guide or other explanation in a blue one (`info_panel()`), never in "How this is counted", which holds the counting only, a caveat in a yellow one (`tone = "warning"`) whose title is the caveat. **A chart whose reading is not obvious** (dumbbells, reference ticks, hollow marks; not plain bars or lines) **has one hedged sentence over it** saying what a mark's position may suggest, with a link to the user guide (`cedar_chart_hint()`); what each mark is goes on the legend, never in prose. Prose that restates a table is removed, no computed sentence reads a chart, and no trend word (rising, steady, up and down) is put on one, in a legend name, a title or the card beside it: the line shows which way it is going, and a verdict that is given is a column of the table behind it. A table that is the page's answer stays open ([below a chart](docs/developers/shiny-modules.md#below-a-chart)).
- **A page names the term, never "this term".** Every reader has a term of their own in mind (the one in session, the one being registered for, the one they last ran): a heading, sentence, label, column or note says `Spring 2027` (`fmt_term()`), or "the term chosen above" where the reader picks it and the text is fixed. A section that reads one term is headed by that term. `test-architecture.R` allows no "this term", "this fall" or "this semester" in R.
- **Page text is in a chair's words.** No "covariate", "SMD", "treatment" / "control", "anchor term", "focal", "cohort effect" or "course X" / "course Y" in a heading, sentence, label, table or method note: say "things measured beforehand", "passed it first" / "did not", the course's own code. A statistical term a reader needs (standard error) comes after the plain statement, in parentheses. The technical account lives in `docs/developers/` and the file headers.
- **A data scope bar holds facts, not explanation**: short labelled values (unit and codes, campus, terms in progress, grades through, counts in and out). What a fact means goes behind the bar's disclosure, how a number is counted in a method slot; a page's time scope is `cedar_scope_time_facts()`. `test-architecture.R` fails on a "Method:" or "Note:" row in a bar ([data scope bars](docs/developers/shiny-modules.md#data-scope-bars)).

**URL state.** One registry, `CEDAR_SHARE_SPECS` (`R/trunk/url-state.R`), drives copy and restore. Copy with `cedar_copy_url_observer()`; `cedar_link_server()` parses the single `cedar_link_bootstrap` string (never read `clientData$url_search` yourself); `cedar_schedule_link_restore()` restores fields in registry order and does not autorun a different scope; the run observer consumes `cedar_run_trigger()`. Server-side selectizes stay module-owned (`cedar_linked_server_selectize()`, `type = "select_server"`), and so does a tab inside a page (`cedar_linked_tab()`, `type = "tab"`). Headcount is deliberately not deep-linkable.

---

## Coding standards

**No silent fallbacks.** A missing column, an impossible empty join or malformed input raises an error; never substitute a default, return an empty result or skip.

```r
result <- tryCatch(get_something(df), error = function(e) tibble())   # wrong
dept   <- df$dept_code %||% df$department                             # wrong
if (!"dept_code" %in% names(df)) stop("dept_code column required")    # right
```

`tryCatch` is allowed only in a module server that shows the error via `showNotification()`, and around a genuinely fallible statistic where `NA` is the right answer. `tryCatch(..., error = function(e) NULL)` around a data pipeline is always a bug.

**Reuse before writing, on every request.** A request names an outcome, not the code to write. Before writing any function, helper or pipeline, search for code that already computes the same thing or nearly does: [layer-inventory.md](docs/developers/layer-inventory.md), then `grep` the source for the columns and verbs involved (`n_dfw`, `dfw_pct`, `summarize(`), through `R/trunk/utils.R` and `filter.R`, `R/lists/`, `R/branches/`, then the cones.

- **Extend before adding.** A missing column, option or grouping goes into the existing function. A sibling is allowed only when extending would change its callers' answers, and the new file's header says why.
- **Say what you reused** when reporting the work: what was extended, and what was new and why.
- **Report duplication the search turns up** beyond the request as an upkeep (`U`) entry in `ISSUES.md`, and mention it; don't fold it into the change unasked.

There is one canonical way to count each thing: census `add_census_enrl()`; DFW counts and rates `summarize_attempt_outcomes()` over `attempt_outcome_flags()` (`get_course_outcome_rates()` for a course page), with `classify_enrollment_outcomes()` only where no `cedar_attempts` exists (ISSUES U8); term type `add_term_type_col()`; a section's format (its length and its delivery) `attach_section_format()` over the institution's `section_formats.csv`, never a registrar code written in a reader; enrollment history `summarize_term_enrl_series()` / `format_term_history()`; a rate's trend across terms `compute_rate_trend()`. Shared visuals (sparklines, fill bars, badges) live in `R/modules/ui-helpers.R`. Duplicated logic is consolidated up a layer, never copied sideways.

**A backlog is held by a ratchet.** Where the code does not yet meet a rule everywhere (inline styles, bare headings, hex colours in R, an unmarked `max(term)`, a DFW count divided by hand, a student scope written by hand, a reader classifying the class list, silent fallbacks), `test-architecture.R` holds each file's count, which may only go down. Write the new one the way the rule says; lower the number when you remove one; never raise it ([ratchets](docs/developers/testing.md#a-backlog-held-by-a-ratchet)).

**Numbers.** Round for display only, once, in the display adapter. Counts whole, percentages one decimal, GPA and means two, SMDs three; more when the default would collapse a reported difference. A gap between two rates is points to one decimal, signed, in a hover as anywhere: plotly prints every digit of a signed template format (`%{y:+.1f}`), so a signed number is formatted in R and passed as text (`test-architecture.R`). Missing values show as an em dash. Identifiers (terms, CRNs, IDs, course numbers) get no separators or decimals. Don't apply one formatter to different kinds of column.

**Style.** Bare function names for attached packages; a namespace only to disambiguate or flag an unusual dependency. Cone functions under ~150 lines, cone files under ~500, module servers under ~300. **No new dependencies without explicit approval.**

**Every change ships with** regression coverage for changed analytical behavior, in the existing suite, on the committed fixtures; and updated docs where its rule or table changed (here only for a rule; the inventory for a new file). Prose, CSS spacing and rearrangement need no assertions.

**A change a reader would notice adds its item to `config/changelog.yml` in the same PR**, in a chair's words, saying what the reader gains: something new, an analysis that accounts for more, a page that explains more, or one that is easier to use. Internal work gets no item of its own; its detail is in the PR. Versions, kinds and fields: [release-runbook.md](docs/developers/release-runbook.md#the-changelog).

---

## Working and deploying

- **Work on `main` in the main checkout, one issue at a time.** An issue is committed on local `main` once its checks pass. No worktrees; a branch only for a project that cannot be shipped at the end of a day, or when the user asks for one ([when to branch](docs/developers/release-runbook.md#when-to-use-a-branch)).
- **An issue is one change a reader could name, on one page.** A request that holds several is answered with a numbered list, one line each, and only the first is started; an idea that arrives during an issue goes on the list (`ROADMAP.md` Inbox), not into the work in hand. Say an issue's size before starting it (pages, files, browser suites) and split one larger than a page or about ten files. **A rule for every page is built on one page and looked at there before it is swept**, and a change that reaches many files is two commits: a tidy-up that changes nothing a reader sees, then the change in one place. Each commit is reported in a line: what changed and where to look ([keeping an issue small](docs/developers/release-runbook.md#keeping-an-issue-small)).
- **The local app is always up** at `localhost:3838`, on the institutional data, serving the checkout (`compose.local.yml`). `./rebuild-and-test.sh` restarts it after a change and waits until it is ready; look there before calling work done. Anything that takes the port (the synthetic stack) puts it back.
- **Production is deployed once a day, at the end**: the day's commits are pushed to `main` after the end-of-day gate, and the deploy is checked on production before the next morning's data refresh. Only a major bug goes out on its own. The routine: [the daily deploy](docs/developers/release-runbook.md#the-daily-deploy).

---

## Tests

All test data is in `tests/testthat/fixtures/`. `designed_test_data.R` **is** the test database; `setup.R` exposes `test_sections`, `test_students`, `test_programs`, `test_degrees`, `test_dims`, `data_objects`. Its header pins expected counts: update it and the affected tests in the same change as any fixture edit. New rows follow EC-xx / XLxx / SVARxx.

- Expected values are committed after running against fixtures; if one changes, investigate before updating it.
- Domain rows belong in the shared fixture; one function's intermediate frames are fixed objects in `fixtures/scenario_tables.R`, with documented expectations.
- **A fixture too simple to express the bug gives a test that passes forever.** Reintroduce the bug and confirm the test fails before trusting it (`scripts/check-test-catches.R` breaks a copy of the tree, never the checkout, and says which test failed); mandatory for any guard on a join key, grouping grain or dedup.
- **One layer per fact.** A calculation is tested at its branch or cone on the fixtures; a view builder for its own transformations only; the page's words with `expect_snapshot()` (the file under `tests/testthat/_snaps/` is committed, and a wording change is accepted with `testthat::snapshot_accept()` and reviewed as a diff); wiring and visibility in the browser. Never pin a sentence with `expect_match()` or a pasted string, and never assert a function exists when the next line calls it.
- **A test file holds `test_that()` blocks only, and every table a test reads is a fixed object, never a function.** Rows that enter the system are in `designed_test_data.R`; a table one test file reads (a frame typed by hand as one function's input, or a population or attempts table derived from the fixtures) is an object in `tests/testthat/fixtures/scenario_tables.R`, built once by `setup.R`. `tests/testthat/helper-*.R` holds what a test does (run the function under test, stamp a stated series on a fixed row, write a temporary file) and never types a table; a test that needs a table different states the change in its own body. Scenario edges are in `helper-scenario-edges.R` and packages in `helper-load-functions.R`. `test-architecture.R` enforces each ([testing.md](docs/developers/testing.md#where-test-code-lives)).
- **Never write custom testing scripts** (scratch runners, probes, ad-hoc smoke tests). The entry points are the gates below, `testthat::test_file()` / `test_dir()` on committed files, `scripts/check-test-catches.R`, and `tests/e2e/`. Exploratory diagnostics stay in the session scratchpad.

| Change | Required checks |
|---|---|
| Calculation or data contract | focused R tests while editing; `./run-tests.sh --changed` when finished |
| UI, routing, module wiring | `./run-tests.sh --changed`, which runs the browser suites the changed pages reach; look at layout changes |
| `global.R`, or a validator that can stop startup | also `bash scripts/dev.sh up && ./run-tests.sh --e2e demo` |
| What the app or a session does as it starts (`global.R`, `entrypoint.sh`, the last line of `server.R`, `connect()`) | also `./run-tests.sh --all --fresh`: every other browser run meets a process already in use |
| A grouping grain or join key | also a real-data check (`scripts/cedar-repl.R`): fixtures are often single-valued on the axis you changed |
| Release candidate or major pipeline change | `./run-tests.sh --all` |
| Documentation or presentation only | check links or appearance |

`./run-tests.sh --changed` is the check for one issue, run before the issue is committed: it picks stages from the diff and, for a cone, a feature, a page or a test, runs only the R test files that what is not yet committed reaches (`scripts/test-reach.R`); a change to shared code runs them all. It selects, it never certifies: **the whole R suite is `./run-tests.sh`, at the end-of-day gate and in the deploy.** A test file that lists files is named in the script's lists ([the R tests a change reaches](docs/developers/testing.md#the-r-tests-a-change-reaches)). When reporting, name the exact command, pass/fail counts, skips, whether Chrome and the app came up, and whether the image was rebuilt.

**Running them.** R tests run as `Rscript --vanilla` from the repository root: CEDAR is not a package, and **module code is not loaded by the R suite** (`load_funcs(..., modules = FALSE)`), so a module change is parsed, rendered and looked at. A browser suite runs through `./run-tests.sh --e2e <suite>` against an app serving the source under test: the local app mounts the checkout, so restart it (`./rebuild-and-test.sh`) after a change; **an image bakes source with `COPY`**, so any other container needs a rebuild or a mount. One CEDAR app, one port (3838). One heavy job at a time on a development machine.

Never: `source("global.R")`; `source("setup.R")` from outside `tests/testthat`; hand-source a module; call renv directly (`scripts/r-environment.R`) or `renv::deactivate()`; `sleep()` in a test (`waitForIdle()` / `runAndWait()` in a browser suite, a bounded poll in R); touch a page before `connect()` returns; edit a file a run is reading.

A failure that does not name its cause is in [traps, by symptom](docs/developers/testing.md#traps-by-symptom). Full reference: [testing.md](docs/developers/testing.md), [e2e-testing.md](docs/developers/e2e-testing.md).

**Text-first previews.** A computation-heavy feature gets a committed text formatter over its payload before its Shiny surface. Tests and UI consume the typed payload, never the text. It is computational evidence, not UI evidence.

---

## Enrollment projections

The full contract and the one summary of its rules: [enrollment-projections.md](docs/developers/enrollment-projections.md#the-rules-in-brief). Read the summary before any projection change. The rules most often at risk:

- The target is **unique total class-list demand**, not DESR final enrollment or census.
- **Capacity is a planning comparison, never a predictor.** Capacity reached is first-day fill of 98% or more; an unknown first day is unknown.
- **Selection is rolling and published accuracy is out of sample.** A challenger replaces the prior same-season spine only by beating it on earlier aftcasts.
- **The pressure bump and feeder adjustment change the plan, never the forecast or its accuracy.**
- **Shiny never fits a model:** it reads validated bundles (`load_enrollment_projection_bundle()`), one per season.
- `model_version` changes for calculation; `schema_version` for shape. **Editing any model-source file rebuilds both bundles on deploy** (`./run-tests.sh --changed` and the pull-request check named `Deploy: …` say when a diff does; `R/trunk/utils.R` is one, so a helper no projection reads goes in another file); page text belongs in `R/features/enrollment-projection-view.R`.
- Named populations come from `CEDAR_POPULATION_GROUPS`; run `population_group_audit()` when adding one.

## Degree Explorer and the catalog tooling

Before changing Degree Explorer, read [degree-explorer-rules.md](docs/developers/degree-explorer-rules.md). Its catalog excerpts, roadmap templates and shared requirements live under `institution/<id>/`; they are illustrative plans, **not student audits or forecast inputs**. Catalog acquisition runs offline (`scripts/scan-degree-catalog.R`), never in Shiny, and never edits reviewed degree files. Extracted rules stay unreviewed until a person signs off a complete unit; no AI API calls or automatic approvals occur. Where each piece lives: [degree-requirements.md](docs/developers/degree-requirements.md), [catalog-scanning.md](docs/developers/catalog-scanning.md), [catalog-normalization.md](docs/developers/catalog-normalization.md).

**A catalog reading ships with its files.** Its source packet and the catalog pages it cites live in the data directory (`CEDAR_DATA_DIR`: `catalog-normalizations/`, `catalog-scans/`), never in Git. Copy them to production with `scripts/sync-catalog-store.sh` before merging the reading: the deploy stops on a reading without them (`scripts/check-catalog-store.R`).

## Sample data

`bash scripts/dev.sh up` starts the synthetic institution (`compose.dev.yml`) on port 3838, with source mounted read-only and no institutional data; `restart` after edits. `dev/demo-data.R` adapts the fixture scenarios into a multi-year institution with provenance columns; extend `test-demo-data.R` when its answers change. **Do not weaken analytical rules or small-cell guards to populate a demo.** [synthetic-institution.md](docs/developers/synthetic-institution.md), `docs/developers/first-hour.md`.
