# `cedar_student_terms`: the contract

ADR-001 step 2. One row per student per term, built once in the transform,
holding every fact about a student in a term that CEDAR today re-derives from
raw class-list rows or reads off a repeated column. Written before the code;
the code is wrong where it departs from this page.

- **Status:** contract agreed 2026-11-03; **built the same day** (`R/branches/student-terms.R`, saved by the transform as `cedar_student_terms`). **Loaded by the app since 2026-11-04**, which does not start without it; the first three readers below have moved (I44 closed), and `cedar_next_term` and `cedar_student_term_credits` are both gone: every credit position reads this table's running totals through `build_credit_timeline()`.
- **Closes:** ISSUES.md I44 (two definitions of "returned next term").
- **Depends on:** nothing new. ADR-001 step 1 (`cedar_terms`) would supply the
  next regular term and the settled edge; until it exists this table computes
  them the way the app does today (`add_next_term_col()`, `cedar_data_edges()`).
- **Replaces:** `cedar_student_term_credits` and `cedar_next_term`, which the
  transform built fifty lines apart with two different definitions of an
  enrolled term. Both retired 2026-11-04.

---

## The one question it answers

*What was true of this student in this term, and did they come back?*

Everything on the row is either read from a source row for that student and
term, or counted from that student's class-list rows for that term, or looked
up in the next regular term. Nothing on it is a cumulative figure stamped at
pull time: the [field reliability contract](field-reliability.md) applies to
the table as a whole, and the banned fields (`inst_credits_*`,
`overall_credits_*`, `inst_gpa`) **never appear on it**. They move to the
per-student table in ADR-001 (`cedar_people`), labelled with their pull date.

## Grain and population

One row per `(student_id, term)` for every student who has **any class-list
row or any program declaration** in that term. So the table includes:

- students who only waitlisted or only dropped early (`enrolled = FALSE`,
  `class_list_rows > 0`), because the return watch needs to see them;
- students declared in a program with no class-list row that term
  (`enrolled = FALSE`, `class_list_rows = 0`, `declared = TRUE`), because a
  declared student who did not register is itself a signal.

It excludes nothing by level or campus. Readers filter.

Measured on the 2026-10-27 pull: 465,836 student-terms with a class-list row,
426,222 with a declaration; the union is the row count. At ~25 columns that is
roughly 60–80 MB, against the 53 MB of the eight student columns it lets
`cedar_registrations` drop later.

## Columns

Every column has one source and one definition. "Class list" means that
student's rows for that term in `cedar_registrations`; "programs" means their rows
in `cedar_programs`; "degrees" means `cedar_degrees`.

### Keys and provenance

| column | type | definition |
|---|---|---|
| `student_id` | chr | — |
| `term` | int | — |
| `classlist_as_of` | date | newest `as_of_date` among the class-list rows; `NA` when none |
| `programs_as_of` | date | newest `as_of_date` among the program rows; `NA` when none |
| `description_source` | chr | which source supplied the description columns: `"programs"`, `"class_list"`, or `"both_agree"` (see precedence) |
| `description_conflict` | lgl | the two sources both had the column and disagreed on at least one of level, classification or home campus |

### Description: who the student was that term

| column | type | source | definition |
|---|---|---|---|
| `student_level` | chr | programs, else class list | code vocabulary (`UG`, `GR`, …). The class list carries the code; academic studies carries a name (`Undergraduate`, `Graduate/GASM`), translated through `institution/<id>/student_levels.csv`. A name the file does not list is `NA` and the build reports it |
| `student_classification` | chr | the previous term | **where the student stood when the term began**: the classification at the end of their previous term at the same level, from a report pulled after that term's grades, academic studies first and the class list where academic studies was pulled before them. `NA` on a first term at the level, or where the previous term has no graded pull; `classification_source` says which ([ISSUES I92](../../ISSUES.md#i92--a-terms-classification-counts-its-own-credits-once-its-grades-post-a-term-pulled-before-them-places-students-a-step-lower)) |
| `classification_source` | chr | — | where `student_classification` comes from: `previous_term`; `previous_term_ungraded` (no report of the previous term pulled after its grades carries one); `first_term_first_time` or `first_term_transfer` (the first term at the level, which the registrar's record calls the student's arrival, `student_term_entry_type()`); `no_earlier_term` (a record that begins with CEDAR's, a readmission, a level change) |
| `classification_as_pulled` | chr | programs, else class list | the report's value, as Banner printed it. It counts the term's own credits once its grades post, so a term pulled after its grades reads a step ahead of one pulled before: never read it as the term's. The projections and the saved return snapshots read it until each moves |
| `student_campus` | chr | programs, else class list | home campus code |
| `academic_standing` | chr | programs | as recorded; `NA` when no programs row |
| `residency` | chr | programs, else class list | |
| `time_status` | chr | programs | |
| `primary_major_code` | chr | programs, else class list | the **first `Major` row by `major_code`**, the rule the transform uses for a student's unit and college. Where the student-term has no academic studies row at all, the major Banner stamped on the roster: a fifth of student-terms (92,653 on the 2026-11-04 pull, branch-campus associate and non-degree students mostly) have no programs row and every one has a class-list major. A programs row with no `Major` row is never filled from the class list. Two majors in one class-list pull name none, and the build reports the count |
| `primary_source_college_code` | chr | programs, else class list | the college key the primary major resolves under: the programs row's `source_college_code` (Banner's Actual College as a code), or the roster's Student College Code for a class-list major. Stored so the loader can resolve the unit; reports never read it |
| `primary_source_college` | chr | programs, else class list | the programs row's `source_college` (Banner's Translated College, a name), preferred for the `banner` label; the roster's Student College Code for a class-list major, since the roster carries no name. Two vocabularies by source, told apart by `description_source`; the loader translates either through `colleges.csv`. Stored for the loader; reports never read it |
| `primary_dept_code`, `primary_college_code`, `primary_college_basis` | chr | **attached at load**, never stored (ADR-001 step 3) | `attach_student_term_units()` (`R/branches/dims.R`) resolves `primary_major_code` under the keys above through `programs.csv`, exactly as `cedar_programs$dept_code` and `college_code` are resolved for the same row: the unit of the confirmed row (`NA` when the code has none), the file's college where the code is decided, else the source's college translated through `colleges.csv` and labelled `banner`. `STUDENT_TERMS_ATTACHED_COLUMNS` names them; a saved file that carries them (built before step 3) is loaded the same way, its copy dropped first |
| `is_pre_major` | lgl | programs, else class list | the primary row's flag, from the file |
| `n_declarations` | int | programs | program rows that term (majors, minors, concentrations) |
| `declared` | lgl | programs | `n_declarations > 0` |

**Classification at the start of the term** (build 6, [ISSUES I92](../../ISSUES.md#i92--a-terms-classification-counts-its-own-credits-once-its-grades-post-a-term-pulled-before-them-places-students-a-step-lower)). A pull counts as after
its term's grades when most of its rows for the term carry them: academic studies' term credits
earned, the class list's final grades on registered rows. It is judged per pull, since one term can
be pulled on two dates. The previous term is the one just before at the level, never an older one
whose end is known: an older end misses a term's credits. A reader that groups or filters by
classification shows a first term as **New students** and an unknown start as **Not known**
(`shown_classification()`, `with_shown_classification()`; `attach_student_descriptions()` does it
for every page that attaches the column), so no group is dropped and none is blank: a previous
term pulled with a blank classification is Not known too (ISSUES I130).

**Splitting an analysis into groups of students.** `student_term_group(rows, student_terms, by)`
sets each row's student in one group for the row's term, a factor in the order a page lists the
groups. A reader that wants a classification group's students, to run an analysis once a group,
asks `classification_groups()` for the classifications in it: the same statement read the other
way. `by` is one of `STUDENT_TERM_SPLITS`:

- `"classification"`: New students, then the stages of
  `institution/<id>/student_classifications.csv` in its order under its names (an institution with
  six freshman-to-senior codes, or a program classified by its own levels, says there which codes
  are one stage), then a classification in no stage under its own name, then Not known.
- `"first_term"`: a first term here, apart as New first-time students and New transfer students;
  Continuing students where an earlier term at the level is on record, graded or not; Start not on
  record where none is and the record shows no arrival that term.
- `"arrival"`: how the record says the student arrived at the level, carried to every later term
  of theirs there: Started first-time, Started as a transfer, or Start not on record. It is read from the student's first term at the level **on the table passed
  in**, so a student whose first term there shows no arrival (a record that begins before the
  table does, a readmission, a change of level) has none on record. The app trims the table to
  `cedar_min_term`, so a student who arrived before it is in that group.

A row with no student-term stops the call, and so does a `classification_source` the table does
not define. A new split is a new value of `by` here, so every reader that splits by it lists the
same groups; the first reader is Course Dynamics > Coming Back (`get_course_persistence()`'s
`opt$split`, `COURSE_PERSISTENCE_SPLITS`).

**Precedence when both sources carry a column.** The programs row wins. It is
the student-level report, and every measured disagreement (111 student-terms
on the class list, 116 across the two tables, all adjacent classifications)
came from rows pulled on different dates. When the two disagree the row says
so (`description_conflict = TRUE`) and the build logs the count; the Admin
data page shows it. A class list value fills in only where there is no
programs row. **No column is ever coalesced silently.**

### Enrollment: what they did that term

| column | type | definition |
|---|---|---|
| `class_list_rows` | int | all class-list rows, any status |
| `enrolled` | lgl | at least one row in `STATUS_REGISTERED` **or** `STATUS_DROP_LATE`: the student was enrolled at census. **This is CEDAR's one definition of an enrolled student-term.** Waitlists and early drops are not enrollment. |
| `registered_courses` | int | distinct `subject_course` with a `STATUS_REGISTERED` row (CAMPUS_ROLLUP: a curriculum count, one per course however delivered) |
| `late_withdrawals` | int | distinct `subject_course` whose only rows are `STATUS_DROP_LATE` |
| `early_drops` | int | distinct `subject_course` whose only rows are `STATUS_DROP_EARLY` |
| `waitlisted_only` | lgl | not `enrolled` and at least one `STATUS_WAITLIST` row |
| `attempted_unm_credits` | num | credits carried at census: `credits` over registered rows with a credit value (the definition the retired `cedar_student_term_credits` used), plus `withdrawn_unm_credits` (build version 7, ISSUES I151) |
| `withdrawn_unm_credits` | num | the courses counted in `late_withdrawals`, each at `filter_sch_rows()`'s census credits: Banner zeroes a late drop's credits, so its section's fixed value, and the class list's value in a variable-credit section. Attempted less withdrawn is what the student finished the term carrying (Retention's light-load and passed-none signs) |
| `completed_unm_credits` | num | the same over rows whose `final_grade` is in `passing_grades` |
| `dfw_grades` | int | registered rows (not late drops) whose `classify_enrollment_outcomes()` outcome is `dfw`; late drops are counted in `late_withdrawals`, never here |
| `graded_rows` | int | registered rows with a posted grade; `dfw_grades` is unknown, not zero, when this is 0 and `enrolled` is TRUE |
| `quality_points` | num | grade points × credits over the same de-duplicated registered rows as the credits, for the letter grades that carry points (`CEDAR_GRADE_POINTS`, `R/lists/grades.R`) with a positive credit value. CR/NC, W, I, PR, AUD and the retake variants add nothing (ADR-001 step 7 group 4) |
| `graded_hours` | num | the credits of those rows: the GPA denominator. A grade with no points adds to neither sum, or the student reads low. 0 with `graded_rows` 0 is unknown, as `dfw_grades` is |
| `sem_gpa` | num | programs `sem_gpa` (a per-term field; passes both reliability tests). The one description academic studies repeats with two values in one pull — a program row duplicated with a 0.00 beside the real figure, 381 student-terms (0.09%) on the 2026-10-27 pull — so it is kept only where the rows agree, `NA` and counted where they do not |

### Position: where they were in their degree

Carried over from `build_credit_timeline()`, which reads them from this
table (since 2026-11-04) instead of deriving them from
`cedar_student_term_credits`.

| column | type | definition |
|---|---|---|
| `cumulative_attempted_unm_credits` | num | running sum of `attempted_unm_credits` over the student's terms in the data (a declared-only term adds 0 and carries the total) |
| `cumulative_completed_unm_credits` | num | the same running sum of `completed_unm_credits`: the basis of Pathways' `unm_credit_band` axis and the Major Changes credit medians |
| `unm_credits_entering` | num | the running attempted sum before this term |
| `cumulative_quality_points`, `cumulative_graded_hours` | num | the running sums of `quality_points` and `graded_hours`: `build_gpa_timeline()` divides them (`gpa_after`), and less the term's own (`gpa_entering`), the covariate `build_comparison()` matches on. Posted grades only: a reader claiming a GPA *at* a term bounds its terms at `last_graded` |
| `timeline_valid` | lgl | the student's first term in the data (any row, enrolled or declared) is after the data's first term, so the running sum started at zero for a reason, **and** the registrar's UNM credit earned on their undergraduate academic-studies pulls is no more than `STUDENT_TERMS_UNRECORDED_CREDIT_TOLERANCE` (18, one term's load) above what the class lists hold at that level: a student who studied here before the class lists begin and came back first appears inside the window (build 5, ISSUES I126). **Set here, over the whole data, so a slice of the table keeps the right answer; readers read it, never re-derive it.** Readers placing students on a credit axis or a GPA filter on it and say how many they dropped. |

Transfer credits stay in `build_credit_timeline()`'s per-student block, since
they are recovered from two banned fields and are per-student, not per-term.
`build_gpa_timeline()` reads the grade-point columns and the flag off this
table since 2026-11-08 (ADR-001 step 7 group 4); the class-list series and
its own `credit_timeline_validity()` call are gone, and the function with
them (2026-12-07).

### Return: did they come back

| column | type | definition |
|---|---|---|
| `next_regular_term` | int | `add_next_term_col(term, summer = FALSE)`: Spring→Fall, Fall→Spring, Summer→Fall |
| `returned_next_regular_term` | lgl | the student has an `enrolled = TRUE` row for `next_regular_term`. `NA` when `return_observable` is FALSE. |
| `return_observable` | lgl | `next_regular_term <= last_enrolled_complete` at build time (`cedar_data_edges()`) **and** `next_regular_term` has a class list. A term past the settled edge has registration still arriving, and a Fall or Spring with no pull inside the data's run has nobody in it to find, so in both cases the return is unknown, never FALSE. The build names any such gap term; `cedar_terms` carries it as a row with zero enrollment. |
| `degree_awarded` | lgl | a `cedar_degrees` row with `graduation_status == "Awarded"` for this student and term |

A graduate who does not return is not a non-returner. The table does not
decide that; it gives readers `degree_awarded` beside
`returned_next_regular_term` so each denominator can say what it did.

## Right edges

- Rows exist for every term in the data, including terms past the settled
  and graded edges: current registration is never hidden (AGENTS.md,
  right-edge policy).
- `return_observable` is the only edge the table applies itself. Grade-based
  columns (`dfw_grades`, `completed_unm_credits`, `sem_gpa`) are reported as
  the data has them; a reader comparing them across terms bounds at
  `last_graded`, as today.
- The build fails if `cedar_data_edges()` cannot determine
  `last_enrolled_complete`. No guess.

## Not on this table

- Delivery `campus`. A student's courses can span campuses in one term; the
  attempt is where delivery campus lives. Home campus is here.
- Anything from `cedar_sections`, except a late withdrawal's credits, which
  the builder reads from the section because Banner zeroes them on the class
  list (`withdrawn_unm_credits`, ISSUES I151).
- The pull-stamped fields. Any pull request adding `inst_*` or `overall_*`
  to this table is wrong by definition.
- Demographics constant per student (`gender`, `ipeds_race`, `first_gen`,
  `pell_eligible`): per-student, so `cedar_people`. Until that exists, readers
  keep taking them from `cedar_programs`.

## Readers it replaces, and the order to move them

Each move is one PR, with the page's numbers compared before and after and
any change stated in the PR body.

| reader | today | after |
|---|---|---|
| ~~`build_next_term_lookup()` (`R/cones/stopout.R`) and the saved `cedar_next_term`~~ **moved 2026-11-04** | own lookup, registered or late drop | `get_stopout(..., student_terms)` reads `returned_next_regular_term` and omits (and counts) the rows whose return is unobservable; both deleted. Numbers unchanged. |
| ~~`.build_registered_lookup()` (`R/branches/retention-context.R`)~~ **moved 2026-11-04** | registered only | `.build_enrolled_lookup(student_terms)` reads `enrolled`; `build_retention_context()` requires the table. **Retention moved by about one point** (284 students, Fall 2025→Spring 2026); `definitions.yml` course-retention 2.0.0 says so on the page. Closed I44. |
| ~~`build_credit_timeline()` input, and every reader of `cedar_student_term_credits`~~ **moved 2026-11-04** | `cedar_student_term_credits`, one row per registered term, its own running total and `timeline_valid` re-derived per call | `build_credit_timeline(student_terms, ...)` reads `unm_credits_entering`, `cumulative_attempted_unm_credits` and `timeline_valid` off this table; `get_course_timing()`'s `unm_credit_band` and the Pathways credit medians read `cumulative_completed_unm_credits`. The parameter is `student_terms` throughout. `cedar_student_term_credits` is no longer written or loaded. The difference on real data is measured below |
| ~~`build_return_snapshot()` anchor population and warning signs~~ **moved 2026-11-04** | own group-by over class-list rows, descriptions from the class list, standing from programs | `build_return_snapshot(student_terms, opt)` filters `enrolled`, reads `late_withdrawals` / `registered_courses`, `dfw_grades` / `graded_rows`, the description columns and the pull dates; `cedar_registrations` and `cedar_programs` are no longer read. The refresh's gate rebuilds the table before the snapshot script runs. Measured difference below |
| ~~`population.R` enrollment-based switch detection and the UNM-wide bookends~~ **moved 2026-11-04** | any `cedar_registrations` row counted as a term at UNM | `build_population(programs, degrees, student_terms, opt)` reads `enrolled`: a stopped-out candidate is switched out when enrolled after the last focal term, and `first_unm_term` / `last_record_term` are the first and last enrolled term. A waitlist-only or early-drop-only term no longer counts. Measured difference below |
| `course-flows.R`, `gen-ed-conversion.R`, `major-changes.R`, `downstream-cohort.R` (was `course-instructor-effect.R`) | each filters status codes itself | **not readers of this table.** Each filter is on course attempts (which courses a student took, with what status and grade), which is a `cedar_registrations` question; a student-term `enrolled` flag cannot say which course. Reviewed 2026-11-04 and left as they are |
| ~~`get_course_major_mix()` (`R/cones/course-demographics.R`), the Gen Ed major mix~~ **moved 2026-11-04** | its own same-term rule: a `Major` programs row with a name, else the roster's `major_code` | `get_course_major_mix(students, student_terms, dims, opt)` reads `primary_major_code` and `is_pre_major` off this table and names the code through `name_program_codes(codes, dims)` (programs.csv's name; until 2026-11-06 the class-list lookup, then `programs`); `get_gen_ed_profile()` and both Gen Ed module servers pass the table. Compared on the full Gen Ed scope (below): no seat changed code (0 of 368,330), and 9,302 seats (2.5%) changed label, because every seat of a code now carries the one name and pre-major flag programs records for it, where a seat with no same-term programs row used to carry the class list's raw name and no flag (`Pre Science` beside `Science`, `Pre-Engineering` beside `Engineering`, `Pre Biology` beside `Biology (pre-major)`): 320 labels became 253 |
| ~~`get_course_timing()`'s classification axis and `start_classification` filter (`R/cones/pathway.R`); `get_gen_ed_grad_cohort()`'s entry standing (`R/cones/gen-ed-grads.R`)~~ **moved 2026-11-04** | `student_classification` read off the course row, and the first registered term's row of the un-windowed class list | `get_course_timing(..., student_terms)` attaches `student_classification` through `attach_student_term()` and reads the first `enrolled` term off the table; `get_gen_ed_grad_cohort(students, degrees, student_terms, opt)` attaches it at each kept graduate's `first_unm_term`. Both refuse a row the table lacks. Compared on real data: on the History population (727 students, 4,288 enrolled student-terms) the course row's classification and the table's differ on 35 student-terms, every one a flagged `description_conflict` (programs and class list pulled on different dates, 27 of them Fall 2025), so the axis moved a handful of seats one band; the Freshman start filter kept 103 students instead of 101, 8 students' first term moved to an earlier term that held only a late drop (the one definition of enrolled), and 8 changed classification in the same first term. The Gen Ed graduate cohorts of HIST, BIOL and PSYC are the same size, with one BIOL graduate and two PSYC graduates moving one entry band |
| ~~`credit_hours_by_major()` (`R/branches/credit-hours.R`), Dept Trends' SCH by major~~ **moved 2026-11-04** | the roster's `major_code`, `major_name` and `student_college` on every course row | `credit_hours_by_major(..., student_terms, major_names)` attaches `primary_major_code` and `primary_college_code` through `attach_student_term()` and refuses a row the table lacks; names come from `name_program_codes()`, the one naming rule shared with the Gen Ed major mix; `DEPT_CACHE_TABLES$ch` lists the table and `cedar_dept_cache_version` is 11. Compared on HIST, BIOL and PSYC, Spring 2020 to Fall 2026, lower and upper: the home/outside split is identical on four of six level slices and moves 3 hours on the other two; of about 1,200 outside-program rows, 78 move hours (261 hours in all) where the roster's major and the programs primary disagree; the top-outside lists are the same programs in the same order but one swap; and the names change on most rows, since a pre-major reads `Psychology (pre-major)` instead of `Pre Psychology` and a code Banner spelt two ways is one row |
| ~~`summarize_student_demographics()` (`R/branches/demographics.R`): Course Dynamics' rollcall by classification and by major, and the Waitlists tab's majors and classifications splits (`inspect_waitlist()`)~~ **moved 2026-11-04** | the roster's `student_classification` and `major_code` on every course row | `summarize_student_demographics(filtered_students, student_terms, opt)` and `inspect_waitlist(..., student_terms)` attach `student_classification` and `primary_major_code` (as `major_code`) through `attach_student_descriptions()`, drop the class-list copies first and refuse a row the table lacks. Regstats' sophomore screen groups by nothing that describes the student (the classification filter does the selecting) and reads no table. Measured on five courses' registered rollcall (MATH 1215, ENGL 1120, BIOL 2110C, PSYC 1110, HIST 1105; 201980 on): seat totals and the by-major split identical to within 6 seats per course; the by-classification split moves 1.3–2.3% of seats on the three large courses, **almost all in Fall 2025** (ENGL 1120: 303 of 334 moved seats), whose class list was pulled on 2026-03-07, mid Spring 2026, and stamps 35% of its registered student-terms with a classification one step ahead of the one academic studies recorded for Fall 2025 (`description_conflict`, programs' value kept). Fall 2026 waiting students (3,865 seats, the term in registration): 4.8% move major category and 2.4% move classification on the same conflict rows; course counts identical. The class list's `student_classification` is therefore **pull-stamped when a term is pulled late** (ISSUES.md I47); the table's is per term. |
| ~~`cedar_registrations` readers of the eight student columns~~ **moved 2026-11-07** | repeated column | join on `(student_id, term)` through `attach_student_descriptions()` (which refuses a row the table lacks); neither the saved nor the loaded `cedar_registrations` carries the columns (ADR-001 step 5): the transform saves them once per student-term and pull as `cedar_class_list_descriptions`, which this table's build reads (`build_student_terms(..., class_list_descriptions =)`). Measured 2026-11-04 (below): level, home campus, residency and classification agree with the table on 99% or more of student-terms, and since rule version 2 the table names a primary major wherever the roster does, so a `major_code` reader loses nothing. `student_college` is different: the class list carries Banner's raw college (`GP` for graduate programs, `UC` for a pre-nursing student, `ED` for a renamed college) and the table the mapped one, disagreeing on 95,442 of 358,663; each of its readers moves with its numbers compared |

## Designed fixture: ST01

One scenario in `designed_test_data.R`, exposed as `test_students_st`,
`test_programs_st`, `test_degrees_st`, over the stable terms
202010 / 202060 / 202080 / 202110, with pinned counts in the file header.
Each student exists to make exactly one rule fail if it is broken:

| student | rows | the rule it guards |
|---|---|---|
| ST_A | registered 202010; only a `DW` row in 202080 | `enrolled` TRUE in 202080; `returned_next_regular_term` TRUE for 202010. **The I44 case.** Reintroducing registered-only makes it FALSE. |
| ST_B | registered 202010; only a `DR` row in 202080 | `enrolled` FALSE in 202080, row still present; returned FALSE |
| ST_C | registered 202010; only `WL` in 202080 | `waitlisted_only` TRUE; returned FALSE |
| ST_D | registered 202010 and 202060 only | Summer skipped: `next_regular_term` of 202010 is 202080; returned FALSE despite the summer row |
| ST_E | registered 202010; declaration in 202080, no class list | row for 202080 with `declared` TRUE, `enrolled` FALSE, `class_list_rows` 0 |
| ST_F | two class-list rows in 202010 pulled on two dates with different classifications (the older pull is ignored); programs row disagrees with the newer | `description_source = "programs"`, `description_conflict` TRUE; precedence picks the programs value |
| ST_G | registered 202010 with a `Major` row and a `Minor` row; two majors with codes `BB` and `AA` | `primary_major_code = "AA"` (first by code), `n_declarations` 3 |
| ST_H | registered 202010 with grades `A`, `C-`, and one `DW` row | `dfw_grades` 1 (the C-), `late_withdrawals` 1, `graded_rows` 2; counting the DW as a DFW grade makes it 2. `attempted_unm_credits` 9 with `withdrawn_unm_credits` 3; leaving the withdrawal out makes it 6 (I151) |
| ST_I | registered in 202110 only (the last term) | `return_observable` FALSE, `returned_next_regular_term` NA |
| ST_J | registered 202010 with an Awarded degree in 202010; nothing after | `degree_awarded` TRUE, returned FALSE |
| ST_K | registered 202010 and 202080, no programs rows | description from the class list, `description_source = "class_list"`, `declared` FALSE |

ST02 (`cedar_registrations_st02`, `cedar_programs_st02`) guards the classification at the start of
the term, one rule per student:

| student | rows | asserts |
|---|---|---|
| ST2_A | first-time in 202010; 202080, 202110, 202160 | 202080 reads academic studies' graded 202010 pull over the class list's; 202110 reads the class list's graded 202080 pull, academic studies' being before its grades; 202160 is `previous_term_ungraded`, never an older term's end |
| ST2_B | new transfer in 202080; 202110 | `first_term_transfer`, then the previous term's end |
| ST2_C | class list only, 202080 and 202110 | `no_earlier_term`, then the previous term's end |
| ST2_D | 202010 an undergraduate senior, 202080 a graduate student | a level change starts the level over: `no_earlier_term` both |
| ST2_E | 202010 pulled before its grades, beside the graded pull of the others | `previous_term_ungraded`: a pull is judged on its own |

The test file `test-student-terms.R` pins every column for every student,
and the mutation check in its header records that each of these breaks the
named assertion: registered-only enrollment (ST_A), DW counted as a DFW grade
(ST_H), every Major row counted (ST_G), class list winning precedence (ST_F),
summer as a return term (ST_D), and returned FALSE past the edge (ST_I).

## Measured on the first build (2026-10-27 pull)

518,889 student-terms: 452,021 enrolled, 53,053 declared without a class list, 92,667 described by the class list alone (no programs row), 373,169 by both, 5,442 of those disagreeing — 4,210 in Fall 2025, whose programs were pulled 2025-11-06 and whose class list 2026-03-07. 126 MB in memory, 126 s to build. Every one of the 443,458 `cedar_student_term_credits` rows matches on attempted and cumulative credits; every one of the 422,847 observable `cedar_next_term` rows agrees on the return. I44 reproduced from the table: Fall 2025 → Spring 2026 returned 82.72%, Spring → Fall 2025 71.92%. Home campus `student_campus` is one of the five campuses.csv codes on every row but one (a class-list `NA`); level resolves on every row but one (class-list code `00`).

**The credit-timeline move, measured (2026-11-04 pull, 518,894 rows).** `build_credit_timeline()` on this table against the same function on the retired `cedar_student_term_credits`: every one of the 443,519 rows the two share agrees on credits entering, after, total entering and the completed-credit band source. The table adds 75,375 rows the old series lacked (53,052 declared without a class list, 13,845 waitlist- or early-drop-only, 8,478 enrolled by a late drop alone), on which a position now exists where readers joining on that term saw `NA`; 14,266 of them carry a valid flag. `timeline_valid` changed for 2,651 students, all from valid to invalid and none the other way: 2,363 were declared before the class lists begin (Fall 2018 to Summer 2019), 288 had a class-list row in the first class-list term without a registered credit — history the running total cannot see. The builder judges the window against the **first class-list term** (`min(students$term)`), not the table's first row: academic studies reaches a year further back, and judged against that, 12,935 students first registered in the first class-list term read as valid (test "the credit window opens with the class lists").

**The return-snapshot move, measured (2026-11-04 pull).** No term was in registration on the pull, so the pair is Fall 2026 from Spring 2026, both functions on the same data: the same 26,909 students, the same 19,347 registered. Three definitions moved, each to the table's: 150 students whose Spring grades were partly posted read `none posted` before (the old count was `NA` whenever any row was ungraded) and now report their posted DFW count; 5 students with a late drop in a course they also held a registered row for read `some` and now `none` (`late_withdrawals` counts a course only when every row is a late drop); 7 students enrolled in Fall by a late drop alone and also waiting on a list moved from `waitlisted_only` to `dropped_only` (`waitlisted_only` on the table is not-enrolled). 32 of 3,282 groups changed size; no home campus, level, classification or standing value moved, since on this pair the class list and academic studies agree.

**The class-list primary major, measured (2026-11-04 pull, rule version 2).** Rebuilt beside the version-1 table: the same 518,894 rows, and no column but the four primary-major columns changed on any row. 92,652 student-terms gained a primary major, all of them described by the class list alone (43,226 at the associate level, 29,168 non-degree, 14,569 undergraduate), none lost or changed one, and one roster carries two majors in its pull and names none. 43,363 of the new majors resolve to a unit through `programs.csv` and 57,437 to a college: Non-Degree (33,022) is a confirmed no-unit code by design, and the rest with no unit are branch-campus associate programs the file has no confirmed row for yet (SCI 3,864, GSCI 2,817, PRSC 1,839, BUAD 981, INGV 824), codes that appear on class lists only, so the mapping audit, which reads programs and degrees, has not listed them. The same agreement check found the class list's level, home campus and residency matching the table on all but 48, 1 and 8 of 465,842 student-terms, and its classification on all but 5,202 (the pull-date disagreements the precedence rule resolves), so those readers can move without a number moving.

**The population move, measured (2026-11-04 pull).** `build_population()` on this table against the same function on `cedar_registrations`, three populations, every student the same in each. In the default Pathways group (12,349 undergraduates), 229 students read `switched_out` before and `stopped_out` now: every one had class-list rows after their last focal term and was enrolled in none of them, 220 having only early drops and 10 only waitlists. The same for 12 of 606 History undergraduates, all early drops. Graduated, ongoing and `relevant_until` did not move for anyone. The bookends moved the same way: `first_unm_term` is later for 161 of the group (their first class-list term was a waitlist or an early drop), `last_record_term` earlier for 355 and newly `NA` for 17 whose class-list rows were never an enrolled term; for the 33,714 Pell-eligible undergraduates, 419, 1,175 and 81. Across the table, 13,845 student-terms have class-list rows and are not enrolled: 13,505 only early drops, 340 only waitlists. The old reading had called each a term at UNM.

## Done when

- `transform_to_cedar()` writes `cedar_student_terms.qs`, with the
  validator `validate_student_terms()` rejecting a duplicate key, an
  `enrolled` row with `class_list_rows = 0`, a `returned_next_regular_term`
  that is not `NA` where `return_observable` is FALSE, and any banned column.
- `global.R` loads it (done 2026-11-04; the app stops without it); `cedar_next_term`
  and `cedar_student_term_credits` are no longer written or loaded (done
  2026-11-04), and the deploy gate rebuilds the table when the saved file lacks
  a column the builder now writes or carries an older
  `cedar_student_terms_build_version` stamp than `STUDENT_TERMS_BUILD_VERSION`
  (bumped when a rule moves values without adding a column: 2, the class-list
  primary major).
- The first three readers in the table above have moved and the Retention
  change is stated on the page and in `definitions.yml` (done 2026-11-04).
- ST01 is in the fixture with its mutation checks recorded; `./run-tests.sh`
  passes.
- `data-model.md` documents the table; AGENTS.md's table list names it and
  this page; `layer-inventory.md` names `attach_student_term()`.
- A real-data check in the PR body: row count, the `description_conflict`
  count, and the I44 figures reproduced from the new column.
