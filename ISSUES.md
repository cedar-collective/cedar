# CEDAR Issues

What is wrong or needs improving in CEDAR **as it exists today**: code, data,
tests, docs and interface. **This file holds open entries only.** New features
are in `ROADMAP.md`.

**Which file?** If someone could write "done when…" for it today, against code
that already exists, it is an issue. If it needs design, or a decision about
something new, it is roadmap.

- **[Defects](#defects)** (`I` numbers): CEDAR gives a wrong number or breaks.
  Each carries its evidence and a reproduction, so it is never diagnosed twice.
  Post one the moment it is found, even if it will be fixed in the same
  sitting. A *suspected* defect is posted with how to check it.
- **[Improvements](#improvements)** (`M` numbers): debt, inconsistency, missing
  tests and interface standards. What, where, and done when. Short by design.

**Numbers are permanent and never start over**, because code and docs cite
them. The next free ones are **I160** and **M125**. A number not in this file is
in an archive.

**When an entry is resolved,** give it its date and how it was fixed, take its
line out of the table below, and move it whole to the current year's archive:
[2026](docs/archive/issues-2026.md). On the first working day of a year, open
that year's archive and read this list through: close what the code has already
fixed, and join entries that are one problem. Last read through 2026-12-31. An
entry's status lives in its entry and nowhere else.

## Open defects

**A number or a source is wrong**

| ID | What is wrong |
|---|---|
| [I145](#i145--a-renumbered-course-with-no-rename-on-record-is-two-courses) | Renumbered courses with no confirmed rename count as two courses. 63 confirmed 2026-12-31; three wait on the 2018-2019 catalog, and the screen that proposes them has three gaps. |
| [I61](#i61--summer-2025-holds-nr-grades-where-summer-2024-held-none-and-reads-as-a-dfw-spike) | Summer 2025 reads 22.5% DFW against about 13% for other summers: 1,479 grades "not reported". A new download should settle it (with M32). |
| [I140](#i140--a-section-with-no-part-of-term-does-not-join-its-class-list-in-eleven-terms) | In eleven terms a section with no part of term does not join its class list, so about 100 course-terms a term show seats and students apart. |
| [I92](#i92--a-terms-classification-counts-its-own-credits-once-its-grades-post-a-term-pulled-before-them-places-students-a-step-lower) | A term's classification depends on when it was pulled. Fixed for every reader but three. |
| [I20](#i20--cedar_programs-holds-almost-no-branch-campus-students) | Academic Studies holds almost no branch-campus students, so branch program counts are far too low. Needs the report's owner. |
| [I18](#i18--cedar_degrees-holds-no-associate-degrees-so-branch-campus-completions-read-zero) | The degrees report holds no associate degrees, so branch completions read zero. Needs the report's owner. |
| [I4](#i4--pre-change-course-ratios-are-confounded-by-career-stage) | Major Changes compares courses across career stages. Deferred on purpose; the entry says when to return to it. |

**Privacy**

| ID | What is wrong |
|---|---|
| [I23](#i23--student-ids-are-hashed-with-the-built-in-default-salt) | Student IDs are hashed with the default salt in the public code. Needs a secret salt and one complete rebuild. |

**A page shows or says something wrong**

| ID | What is wrong |
|---|---|
| [I94](#i94--retention-reads-no-graduate-start-so-it-says-graduate-students-have-none-on-record) | Retention says graduate students have no start on record, though many do. |
| [I147](#i147--course-dynamics-run-for-a-course-not-taught-on-the-chosen-campus-shows-empty-sections) | Course Dynamics shows empty sections for a course not taught on the chosen campus. |
| [I134](#i134--a-sections-capacity-is-its-rooms-size-not-its-enrollment-limit) | A section's capacity is its room's size. Cancellations shows it as Cap. |
| [I139](#i139--four-readers-do-not-yet-read-a-crosslisted-classs-listings-on-their-own-seats) | Two pages, one screen and the projections do not yet read a crosslisted class's seats listing by listing. |

**Refresh, deploy and offline tools**

| ID | What is wrong |
|---|---|
| [I136](#i136--a-transform-that-stops-part-way-leaves-tables-the-app-will-not-start-on) | A transform stopped part-way leaves tables the app will not start on (the 2026-12-12 outage). |
| [I112](#i112--a-refresh-run-in-the-evening-finds-no-file-from-today-and-stops-after-the-fetch) | A refresh run by hand in the evening finds no file "from today" and stops after the download. |
| [I110](#i110--the-pull-requests-synthetic-checks-rebuild-their-image-from-nothing-once-the-build-cache-is-full) | A pull request's check can rebuild its image from nothing and run out of time. |
| [I104](#i104--a-catalog-scan-on-the-mac-stops-at-its-first-request-r-cannot-verify-catalogunmedus-certificate) | A catalog scan on the Mac cannot verify catalog.unm.edu's certificate. Worked around. |

**Degree Explorer's compiled boards (one sitting)**

| ID | What is wrong |
|---|---|
| [I68](#i68--the-compiled-computer-science-board-plans-composition-i-twice) | Boards that list Composition I as a choice plan it twice. |
| [I67](#i67--a-compiled-business-board-plans-its-writing-choice-before-composition-ii) | A choice tile can be planned before a prerequisite all its options share. |
| [I124](#i124--a-compiled-card-shows-3-credits-for-a-requirement-whose-title-says-4) | Three cards show 3 credits under a title that asks for 4. |
| [I119](#i119--a-compiled-board-plans-past-eight-semesters-when-a-chain-of-upper-division-courses-starts-in-semester-5) | A long chain of upper-division courses runs past eight semesters. Needs a decision. |
| [I118](#i118--a-completion-programs-credit-from-elsewhere-is-drawn-as-elective-tiles-across-eight-semesters) | Credit a student brings is drawn as elective tiles. Needs a decision. |

**Tests and the local app (no reader affected)**

| ID | What is wrong |
|---|---|
| [I128](#i128--the-local-apps-r-process-is-killed-for-memory-in-a-long-browser-run) | The local app is killed for memory in a long browser run. |
| [I96](#i96--browser-suites-act-on-a-page-before-the-server-has-redrawn-it) | Browser suites act on a page before the server has redrawn it. |
| [I156](#i156--pages-not-built-ahead-outlast-the-browser-suites-limits-on-the-local-app) | Pages not built ahead outlast the suites' limits on the local app. |
| [I158](#i158--a-loading-overlay-stayed-up-once-over-a-repeated-courses-page-that-had-finished) | An overlay stayed up once on Repeated Courses. Not reproduced. |
| [I152](#i152--the-runners-timing-snapshot-fails-when-a-stub-stage-takes-ten-minutes) | A timing snapshot fails when a stub stage takes ten minutes. |

Improvements (87 open) are sorted [by the kind of fix](#open-improvements-by-the-kind-of-fix).

---

# Defects

## I145 — A renumbered course with no rename on record is two courses

**Status:** open; the 41 drafted rows and 22 of the 37 below were confirmed
2026-12-31. It also holds what was left of I37: 37 title matches,
of which three are still `proposed` in `course_code_history.csv`.
**Found:** 2026-12-15, looking at Graduation > What They Took on the
institutional data: a core business course read as named in no student's
degree plan.
**Severity:** medium. Wrong for the courses affected wherever a course is
followed across the renumbering; no page stops.
**Affects:** every reader of `course_id` across Fall 2025 to Fall 2026 for the
courses below (enrollment history, DFW by term, course flows, the
projections' course histories), and every reader that matches a degree plan's
course numbers to what students took (Graduation > What They Took, Dept
Trends > Courses Taken, Pathways > Course paths).

### What is wrong

`course_code_history.csv` held 338 confirmed course renames, proposed by
`scripts/propose-code-history.R` and confirmed in bulk by rule on 2026-11-07.
The rule did not reach every renumbering. A degree plan is read from the
current catalog, so it names a course by its present number; the students of
an earlier fall took it by the old one; and with no row joining the two,
`course_id` keeps them apart.

Of the 377 course numbers the degree plans name
(`degree_roadmap_courses.csv`, `degree_roadmap_options.csv`), 26 first appear
in `cedar_sections` after Fall 2025. A confirmed rename covers 8. The other
18, as first recorded and as corrected on a second look the same day:

| Plan names | First taught | The number it replaced |
|---|---|---|
| `BUSA 3001` Operations Management | Fall 2026 | `MGMT 300`, last taught Summer 2026 (`MGMT 720` shares the title) |
| `BUSA 3060` Org Behavior & Diversity | Fall 2026 | `MGMT 306`, last taught Summer 2026 (`MGMT 706` shares the title) |
| `BUSA 4988` Strategic Management | Fall 2026 | `MGMT 498`, last taught Summer 2026 (`MGMT 798` shares the title) |
| `BUSA 3980` Strategic Career Planning | Fall 2026 | `MGMT 398`, last taught Summer 2026. First recorded here as "none by title": the title changed some terms before the number did |
| `NURS 2224` Applc Growth & Dev Health Care | Fall 2026 | `NURS 224`, last taught Summer 2026 |
| `POPH 1110`, `1120`, `2010`, `2210`, `2330`, `2400`, `2410` | Fall 2026 | `PH 101`, `102`, `201`, `221`, `230`, `240`, `241`, each with the same title. First recorded here as "none by title": every `PH` number is still on the Fall 2026 schedule as cancelled sections holding no students, so it did not read as retired |
| `CSCI 1210`, `1230`, `1260`, `2260`, `2293`, `2310` | Spring 2026 | none found. No `CS` course shares a title, and the `CS` numbers nearest them (`CS 105L`, `152L`, `251L`, `261`) were still taught through Fall 2026. Not a renumbering by this evidence |

Graduation > What They Took reads every board, the ones compiled from catalog
readings included, and resolves confirmed renames: it counts 609 plan course
numbers, 26 of them never taught under that number through Fall 2025.

**The whole schedule, 2026-12-15.** 261 course numbers are first taught in
Spring 2026 or later and are named by no row of `course_code_history.csv`. Read
against the numbers that stopped before them, 41 are a renumbering by the
schedule's evidence: 16 `MGMT` to `BUSA` (the first three digits kept, the
title the same on 13, a generic title on two and a topics course on one), 21
`PH` to `POPH`, and `NURS 224`, `HHHA 101`, `HHHA 105` and `MLT 111`. The
other 220 were not matched: a renumbering whose title also changed cannot be
told from a new course by the schedule.

The proposing screen (`detect_course_renamings()`) passed these over for three
reasons, each a gap in the screen:

- **A title two retired codes share** (`MGMT 300` and the graduate `MGMT
  720`) is left out as many to one, though the levels differ.
- **The title is the code's most common one over its whole history**, so a
  course retitled a few terms before it was renumbered (`MGMT 398`, `362`,
  `410`, `484`, `HHHA 101`, `105`) matches nothing.
- **A code counts as retired by its last row**, so a number whose cancelled
  sections stay on the schedule in the data's last term (`PH`) never retires.

**The 41 are confirmed (the maintainer, 2026-12-31)** and in the file. Over the
rebuilt measure tables every one reads as one course under its new number, its
registered students the sum of the two numbers' before, and no other course
changed.

**The 37 that were still proposed (from I37), decided 2026-12-31** on the
schedule (title, credits, instructors, campuses, terms) and UNM's catalogs from
2023-2024 on (`unm.kuali.co/api/v1/catalog`):

- **22 confirmed**, each row's note saying on what.
- **12 deleted; they stay separate courses.** The proposing screen will find
  them again, so read this before confirming one. `NURS 525`, `536`, `537`,
  `542`, `546`, `588`, `589` and the 700-level course of the same title are
  listed side by side in every catalog since 2023-2024, described differently.
  `TRST 101` and `FYEX 1120` share a title and little else. `BIOL 404` is a
  topics number still taught beside `BIOL 440`. `ECE 131` stopped six years
  before `CSCI 1210` began. `DMA 125` and `FDMA 1550` differ in campus and
  credits and are both in Taos' 2023-2024 catalog. `DANC 562` is a graduate
  number that ran once.
- **3 still proposed:** `MAS 263`, `NURS 219` and `APMS 118`. Compare the
  descriptions in the 2018-2019 catalog with `HHHA 263`, `NMNC 2445` and
  `MUSC 1513`. On 2026-12-31 catalog.unm.edu refused connections and the
  Internet Archive limited requests.

### Reproduce

For each `subject_course` in `degree_roadmap_courses.csv` and
`degree_roadmap_options.csv`, take its first term in the saved
`cedar_sections` (the registrar's code): keep those after 202580 that are not
a `to_code` of a confirmed `kind = course` row in `course_code_history.csv`. For an
earlier number, match the title among codes whose last term is before the
plan number's first.

### Fix (proposed)

A person decides the last three. Then close the screen's three gaps:
compare a title within a level, read the title a code carried last, and take a
code as retired from its last term with students. And have the transform's
mapping audit list a code that begins the term another with its title ends.

Until then Graduation > What They Took counts a course's students as majors
in its own department first, so a renumbered course in a student's own
department is not read as outside their plan, and its method note gives the
number of plan course numbers not yet taught by the term it reads
(`get_credit_standing()`'s `n_plan_codes_new`).

## I61 — Summer 2025 holds NR grades where Summer 2024 held none, and reads as a DFW spike

**Status:** open. Recorded on the DFW dashboard (Bird's Eye > DFW), which names
a term whose NR grades are 1% or more of its attempts; nothing is corrected.
**Found:** 2026-11-15, while sizing the DFW dashboard on the 2026-11-15 tables.
**Severity:** moderate. Summer 2025's DFW rate, every level, reads 22.5%
against 12.4–15.5% for every other summer, and any summer series, course DFW
rate or GPA that reads that term carries it. Fall and Spring are barely
touched (31 to 223 NR a term since Fall 2024).
**Affects:** every grade reader over Summer 2025 (`cedar_attempts` classifies
NR as DFW under the default policy, as it should for a grade that was never
posted).
**Cause (suspected):** the Summer 2025 class list was pulled before its
grades were rolled. It holds 1,479 NR ("not reported") grades in 336 of its
1,291 sections (265 of those sections are NR for every student), where
Summer 2024 held none; and only 86 PR (thesis in progress) grades, where
every other summer held 182–249, as if NR stood in for grades yet to post.
NR first appears in Fall 2024 (31), and every term since has some. A re-pull
of Summer 2025's class list would settle it.

**One download settles two entries:** Summer 2025 is also one of the three
terms whose class lists carry no status dates
([M32](#improvements)). Pulling Fall 2024, Spring 2025 and Summer 2025 again
closes M32 and shows whether these NR grades have posted.

### Reproduction

On the loaded tables: `cedar_attempts %>% dplyr::filter(final_grade %in%
c("NR", "PR")) %>% dplyr::count(term, final_grade)` shows NR 1,479 and PR 86
in 202560, NR absent and PR 243 in 202460. The DFW rate by term,
`summarize_attempt_outcomes(attempt_outcome_flags(cedar_attempts), "term")`,
reads 22.50% for 202560 and 12.97% for 202460.

## I140 — A section with no part of term does not join its class list in eleven terms

**Status:** open.
**Found:** 2026-12-12, comparing the two builds of `cedar_course_terms` for
[I138](docs/archive/issues-2026.md#i138--a-crosslisted-classs-seats-under-its-partner-listings-are-in-no-seat-count).
**Severity:** moderate where it applies: about 100 course-terms a term, in
eleven of the twenty-two terms loaded.
**Affects:** `cedar_course_terms` (`part_term` is in its key), and its
readers of both sides: Regstats' full-course screen (the course counts as
unmatched), the planning history ("No class-list match") and the offering
pattern (fill unknown).

### What is wrong

A section with no part of term has `part_term` `NA` in some pulls and a
blank in others, and the two sources do not always agree. In Summer 2021 to
Summer 2024 and in Summer 2025 the schedule's is `NA` and the class list's
is a blank, so the full join on the key leaves the course-term's seats on
one row and its students on another. In the other terms both are `NA` or
both are blank, and they join.

### Evidence and reproduction

`cedar_course_terms` rows with no part of term (`NA` or blank), the local
copy of the tables, build 5:

| Terms | Rows with both sides, a term | Class-list side only | Schedule side only |
|---|---|---|---|
| Fall 2019 to Spring 2021, Fall 2024, Spring 2025, Fall 2025 on | 74 to 124 | 0 to 6 | 1 to 12 |
| Summer 2021 to Summer 2024, Summer 2025 | 0 | 91 to 113 | 76 to 119 |

Over every term: 1,082 rows with both sides, 1,129 with the class list's
only, 1,198 with the schedule's only. To reproduce: count the table's rows
with `is.na(part_term) | !nzchar(part_term)` by term and by which of
`registered` and `sections` is `NA`; and compare `part_term` on
`cedar_sections` with the class list's by term and CRN.

### Fix (proposed)

Give a missing part of term one value on both tables where the transform
reads it (`PT` on the schedule, `Sub-Academic Period Code` on the class
list). It changes a stored value, so both entries in
`CEDAR_FACT_SCHEMA_VERSIONS` move, and `COURSE_TERMS_BUILD_VERSION` with
them. Which value (`NA` or a blank) and whether a reader depends on either
has not been checked.

## I92 — A term's classification counts its own credits once its grades post: a term pulled before them places students a step lower

**Status:** fixed 2026-12-08 for every reader of the table's column (#517,
`cedar_student_terms` build 6); open for the three readers named below.
`student_classification` is where the
student stood when the term began, the end of their previous term at the level
from a report pulled after that term's grades; `classification_source` says
where it came from, and the report's value is `classification_as_pulled`.
Three readers stay on the value as pulled until each moves on its own: the
projections' incoming first-semester signal and cohort composition (a model
change), the saved return snapshots (a schema change: their files are compared
year on year and carry no schema in their names), and the classification
covariate of `compute_balance()` (`R/branches/comparison.R`), which reads a
declarations row rather than the table. Diagnosis corrected 2026-12-08: this
entry first read the step as a change of rule from Summer 2025. The rule did
not change; the step is when each term's rows were pulled.
**Found:** 2026-11-26, drawing the Retention page's return rate at each
classification (branch `retention/stage-headline`, held for it).
**Affects:** every comparison by `student_classification` across terms:
Pathways Course Timing (classification is its default axis), Regstats' fall
sophomore courses (`classification = "Sophomore, 2nd Yr"`), the entering-class
reading by classification, the course demographics by classification, and the
projections' cohort composition. About two dozen files read the column.
Retention no longer does: its By Classification table came off with the
semester lines.

### What was seen

`cedar_student_terms` takes classification from academic studies where it
has a row and from the class list otherwise (`.prefer_programs()`,
`R/branches/student-terms.R`). For every undergraduate student-term present
in both, the two agree on 99.3% to 100% of rows in every term from Fall 2019
to Fall 2026, except two:

| Term | Agree | Academic studies a step lower |
|---|---|---|
| Spring 2025 | 100.0% | 0.0% |
| Summer 2025 | 90.3% | 9.7% |
| Fall 2025 | 76.0% | 23.9% |
| Spring 2026 | 100.0% | 0.0% |
| Fall 2026 | 99.6% | 0.0% |

### What it is

Both reports print the classification the registrar's system computes from
the hours a student has earned through that term: sophomore from about 30,
junior from about 60, senior from about 90. A term's own credits count once
its grades post, and a later term's never do: Fall 2023's rows, pulled in
August 2026, still place students where they stood at the end of Fall 2023.
So a term pulled after its grades says where each student stood at the
**end** of the term, and a term pulled before its grades, or while it runs,
where they stood at its **start**. The pulls behind the rows
(`as_of_date`; academic studies as production holds them, the class list on
the 2026-11-04 tables):

| Term | Academic studies | Class list |
|---|---|---|
| Fall 2024 | 2025-05-27, after its grades | 2025-04-11, after |
| Spring 2025 | 2025-06-05, after | 2025-06-05, after |
| Summer 2025 | 2025-05-31, **before the term began** | 2025-08-04, after |
| Fall 2025 | 2025-11-06, **mid-term** | 2026-03-07, after |
| Spring 2026 | 2026-08-06, after | 2026-08-13, after |
| Fall 2026 | 2026-12-08, **in progress** | in progress |

The two disagreements are the two academic-studies pulls taken before their
grades, set against a class list pulled after. Spring 2026 and Fall 2026
agree because each term's two pulls fell on the same side of its grades.

Measured on the 2026-11-04 tables, on undergraduates whose record is whole
(`timeline_valid`, I126) and who brought no credit, with earned hours counted
from the class list:

- On every row pulled after its grades, the class at 30/60/90 hours earned
  through the end of the term matches 87% to 97% of rows; at the hours earned
  before the term, 52% to 89%.
- On a row pulled before its grades, the hours before the term match best:
  82% of Summer 2025's academic-studies rows, 92% of Fall 2025's, 89% of
  Fall 2026's.
- The hours are earned, not registered: among students who earned at least
  4 credits fewer than they registered for, the earned count matches 91% to
  97% of rows pulled after their grades, the registered count 76% to 89%.
- A student who starts a fall with 54 to 56 earned credits is a junior on
  78% of Fall 2024's rows and 90% of Fall 2025's class list, and a sophomore
  on 95% of Fall 2025's academic-studies rows.

The rows say which side of its grades a term was pulled: almost every row of
a term pulled after them carries `sem_credits_earned`. None of Summer 2025's
academic-studies rows does, nor 99% of Fall 2026's, nor 80% of Fall 2025's
(the rest are courses that ended early in the term). A class list pulled
months after its term (I47) is the same thing seen from the other side.

What it does to a reading: every past term but Summer and Fall 2025 places
students at the end of the term; those two, and the term in progress, at its
start. On Retention, first-semester freshmen came back next term at 77.8% in
Fall 2024 and 87.6% in Fall 2025, and second-semester freshmen at 90.1% and
85.6%: each pair counts different students, not the same students coming
back at different rates. On most past terms Pathways Course Timing places a
student a step ahead of where they stood when they took the course: a
first-year student who passed 15 credits in the fall reads as a sophomore in
their first spring.

### Reproduction

```r
source("scripts/cedar-repl.R")
cl <- qs2::qs_read(file.path(cedar_data_dir, "cedar_registrations.qs"))
ugc <- c("Freshman, 1st Yr, 1st Sem", "Freshman, 1st Yr, 2nd Sem", "Sophomore, 2nd Yr",
         "Junior, 3rd Yr", "Senior, 4th Yr")
a <- dplyr::distinct(cedar_programs, student_id, term, as_cls = student_classification)
b <- dplyr::distinct(cl, student_id, term, cl_cls = student_classification)
dplyr::inner_join(a, b, by = c("student_id", "term")) |>
  dplyr::filter(as_cls %in% ugc, cl_cls %in% ugc) |>
  dplyr::mutate(d = match(as_cls, ugc) - match(cl_cls, ugc)) |>
  dplyr::group_by(term) |>
  dplyr::summarize(agree = mean(d == 0), as_lower = mean(d < 0))
```

The pull dates of the terms around the step:

```r
dplyr::distinct(cedar_programs, term, as_of_date) |> dplyr::filter(term >= 202480)
dplyr::group_by(cedar_programs, term) |>
  dplyr::summarize(no_term_credits = mean(is.na(sem_credits_earned)))
```

### Done when

In CEDAR a classification means where the student stood when the term
began (decided 2026-12-08: the reports CEDAR serves read a student's standing
as they started). `cedar_student_terms$student_classification` holds that: the
student's classification at the end of their previous term at the same level,
read from a report pulled after that term's grades (most rows of a term pulled
before them carry no `sem_credits_earned`, nor final grades). A student's first
term at the level has none, and is marked as a first term (first-time or
transfer) or as having no earlier term on record (decided 2026-12-08, against
reading it from the credit brought, right for three in four, or from the value
as pulled after the term, right for three in five first-time students). The
value as pulled stays beside it, never rewritten. Which side of its grades each term was pulled is recorded in
`CEDAR_DATA_SEMANTICS` (`R/lists/data_semantics.R`), and every reading by
classification reads the table's column, never a report row's.
Retention reads each semester since arrival instead
(`student_term_semesters()`). Done 2026-12-08 for every reader of the table's
column: a page shows a first term as First term here and an unknown start as
Not known (`shown_classification()`), Pathways Course Timing gives a first
term a column of its own and starts from first-time or transfer students, Gen
Ed's graduates are split by how the record says they arrived, and an entering
class, always in its first term, refuses a classification. The three readers
under Status remain.

## I20 — cedar_programs holds almost no branch-campus students

**Status:** open, parked 2026-10-15. The fix is a change to the report's
population, which needs whoever owns the MyReports Academic Study report; no
CEDAR or mrgather change can recover the students. Until then, branch-campus
program counts are not usable.
**Found:** 2026-10-12, reviewing the Taos subject HHHA: class lists show 99
students declared in its certificate, and `cedar_programs` has one of their 226
student-terms.
**Severity:** high for anything about branch-campus students, none for
Albuquerque. Every count is far too low and reads as real: a branch program
shows 2 students where class lists show 99.
**Affects:** `cedar_programs`, and everything reading it for branch students:
Headcount and Dept Trends headcounts for branch units, Pathways populations,
program counts on Admin > Mappings, demographics, and each student's major
college for branch students.

### What is wrong

Class lists cover every campus. Academic Studies, which builds `cedar_programs`,
covers the main campus only. Share of class-list student-terms (Fall 2018 –
Fall 2026, by home campus) with any `cedar_programs` row:

| Home campus | Student-terms | In `cedar_programs` |
|---|---:|---:|
| ABQ | 391,357 | 95.1% |
| Gallup | 28,038 | 1.2% |
| Valencia | 23,492 | 2.1% |
| Taos | 14,692 | 0.7% |
| Los Alamos | 8,264 | 2.9% |

Taos sits under 1% in every year, so this is not a recent change.

The download itself lacks them. Neither mrgather nor CEDAR filters on campus:
`getASs()` sets the term, all fields and Excel output, and the form has all
campuses selected; parsing removes only empty rows, rows with a blank Academic
Year and exact duplicates; the transform drops only empty program slots. The
parsed file is already 99.7% Albuquerque. (Checked 2026-10-14.)

Whether a student is in it depends on where they took courses that term, not
their home campus. Share of class-list student-terms (Fall 2019 – Fall 2026)
with any program record:

| Took courses at | Albuquerque home | Branch home |
|---|---:|---:|
| Some ABQ | 97.9% | 63.2% |
| Online (EA) only | 93.6% | 74.6% |
| EA plus branch | 92.1% | 73.4% |
| Branch campuses only | **4.7%** (8,384) | **0.0%** (72,841) |

So the report's population behaves like "registered for a main-campus or
online course", whatever its campus selector says. The Degrees report, with no
associate degrees (I18), likely shares it.

Confirmed against a raw download (Fall 2026, pulled 2026-10-14 with all
campuses selected: one sheet, 24,229 rows, 59 of them branch-campus), matched
to the class lists through the same two hashes CEDAR applies:

| Fall 2026 class-list students | Count | In the raw report |
|---|---:|---:|
| Took an ABQ or EA course | 24,821 | 24,209 (97.5%) |
| Took only branch courses | 5,089 | 7 (0.1%) |

Every one of its 59 branch-campus students also took an ABQ or EA course. Not
all the missing students belong in a program report: about half of the
branch-only students are concurrent-enrollment (dual-credit) or non-degree.
But 2,873 of them had a degree major in the class lists that term, 1,452 in
programs the mapping files place in branch units (General Studies, Liberal
Arts, Welding Technology, ...), and the report has none of them.

### Reproduce

```r
source("scripts/cedar-repl.R")
cl <- dplyr::distinct(cedar_registrations, student_id, term, student_campus)
pr <- dplyr::distinct(cedar_programs, student_id, term) |> dplyr::mutate(found = TRUE)
dplyr::left_join(cl, pr, by = c("student_id", "term")) |>
  dplyr::group_by(student_campus) |>
  dplyr::summarise(n = dplyr::n(), pct = 100 * mean(!is.na(found)))
```

### What a fix requires

Find what the report's population is: whether the campus selector's "All"
includes Gallup, Los Alamos, Taos and Valencia; whether a branch campus picked
explicitly returns its branch-only students (a term such as Fall 2025 should
show hundreds of Taos rows, not dozens); or, failing both, ask the report's
owner. Then change the pull (or request a report that covers the branches),
re-pull the history, and rebuild.
Until then, branch-campus program counts are not usable, including the counts
the mapping review shows for branch codes.

## I18 — cedar_degrees holds no associate degrees, so branch-campus completions read zero

**Status:** open
**Found:** 2026-10-10, checking whether branch pre-programs (ASPE, PBA, PRSC) award degrees
**Severity:** medium for any completions view of the branch campuses — every
associate degree and branch certificate is missing, and the count is zero, not
blank. Main-campus degrees are unaffected.
**Affects:** `cedar_degrees`, and anything reading it for branch programs:
degree counts, Pathways' `graduated` outcome for branch students, and the
evidence the mapping review uses ("no degrees awarded" is meaningless for a
branch code).

### What is wrong

The degrees export CEDAR receives has no associate degrees at all: no row whose
`degree` begins "Associate", and no program code ending in a branch campus
(`-LA`, `-VA`, `-TA`, `-GA`) other than the Master of Landscape Architecture,
whose codes happen to end `-LA`. Branch associate programs appear in Academic
Studies (AS Pre-Engineering at Los Alamos and Valencia, AA Pre-Business
Administration, AS General Science...) but never graduate.

This nearly misled a mapping decision: five branch "Pre-" programs looked like
pre-majors partly because none had awarded a degree. They had no chance to.

### Reproduce

```r
source("scripts/cedar-repl.R")
sum(grepl("^Associate", cedar_degrees$degree))                       # 0
cedar_degrees |> dplyr::filter(grepl("-(LA|VA|TA|GA)$", program_code)) |>
  dplyr::count(degree)                                                 # Master of Landscape Architect only
```

### What a fix requires

Find out whether the degrees report is scoped to the main campus by design.
If so, request the branch campuses' awards and add them; if not, find where
they are dropped. Until then, say on any degree count that it excludes the
branch campuses.

Academic Studies is missing the same students (I20): a raw download with all
campuses selected holds only students registered for a main-campus or online
course that term, and no code filters them. Check a raw Degrees download the
same way (match it to the class lists); the two likely share a cause.

## I4 — Pre-change course ratios are confounded by career stage

**Status:** open, deliberately deferred 2026-08-12 (see "Why not now")
**Found:** 2026-08-12
**Severity:** moderate — the number is not wrong, but it invites a wrong reading
**Affects:** `get_pre_change_courses()` in `R/cones/major-changes.R`; surfaced as
the **Times as likely** column in Pathways → Major Changes → Courses in the Term
Before Students Left

### What is wrong

The ratio compares a course's share in the term before a switch against its
share in a typical term for the population. The baseline averages over students
at *every* career stage, but switches are not evenly distributed across a
career — they cluster early. So any lower-division course is over-represented
before a switch for a reason that has nothing to do with switching, and the
ratio reads that as concentration.

### Evidence

History population, 2026-08-12, `min_n = 5`. Every course clearing the threshold
is 1000-level; not one upper-division course appears:

| course | last term | typical | ratio |
|---|---|---|---|
| ENGL 1110 Composition I | 11.4% | 2.1% | 5.5× |
| SOCI 1110 Intro Sociology | 5.7% | 1.1% | 5.1× |
| MATH 1130 Survey of Mathematics | 6.8% | 1.4% | 4.9× |
| MATH 1350 Intro Statistics | 6.8% | 1.8% | 3.9× |
| SPAN 1110 Spanish I | 9.1% | 2.4% | 3.8× |
| HIST 1110 United States History I | 11.4% | 3.2% | 3.5× |
| ENGL 1120 Composition II | 8.0% | 3.6% | 2.2× |
| HIST 1150 Western Civilization I | 5.7% | 2.9% | 2.0× |

Read literally this says Composition I makes people leave History. What it
actually says is that these students were freshmen.

### Why not now

The all-1000-level result is self-evident. A reader looking at that list can see
what is happening without being told, and the section already carries an
interpretive caveat naming career stage specifically.

**Revisit when that stops being true.** The deferral rests on the confound being
visible, so the case to watch for is a population that returns a *mixed* list —
some upper-division courses among the lower-division ones. There the confound is
invisible, the surviving upper-division rows look like the real signal, and
nothing on the page tells the reader which is which. If someone reports a
surprising course from this table, check its level first.

### Possible fix

Compare each switch against baseline terms at a similar career position rather
than against all terms — match on term index (student's nth term) or on the
credit band from `build_credit_timeline()`, and compute the ratio within strata.
Costs statistical power, since each switch then draws on a slice of the baseline
rather than all 26,540-odd student-terms, and small populations may end up with
no usable comparison at all. An alternative that keeps the power is to leave the
ratio as it is and add a course-level column, so the reader can see at a glance
that the top of the list is entirely lower-division.

Whichever way it goes, `R/modules/pathways.R` (section caveat) and Methodology
Step 6 both describe the current unadjusted comparison and would need updating.

## I23 — Student IDs are hashed with the built-in default salt

**Status:** open
**Found:** 2026-10-15, answering whether a salt change would split old and new
terms
**Severity:** medium for privacy; no number is wrong. The salt is meant to make
CEDAR's student IDs impossible to link back to Banner IDs without a secret.
With the default, anyone with the code and a Banner ID can compute the
student's CEDAR ID.
**Affects:** `encrypt_if_needed()` in `R/data-parsers/transform-to-cedar.R`,
every table it builds with a `student_id`, and `docker-compose.yml`.

### What is wrong

IDs are hashed twice. Parsing stores the MD5 of the Banner ID, unsalted, in
the exports (`class_lists.qs`, `academic_studies.qs`, ...). The transform then
stores SHA-256 of that MD5 plus `CEDAR_STUDENT_SALT`, and falls back silently
to the built-in `"cedar_default_salt_change_me"` when the variable is unset.

It is unset everywhere CEDAR runs. Locally it is in neither `.env` nor
`.Renviron` nor the shell; every R step runs `Rscript --vanilla`, which skips
`.Renviron` anyway; and `docker-compose.yml` passes no environment to
`cedar-shiny` or `cedar-projections`, so the containers never see it
(confirmed in the local app container). Production uses the same compose file.

The parse-stage MD5 is weak on its own: a 9-digit Banner ID can be recovered
from its unsalted MD5 by trying every ID, so the stored exports are not
pseudonymous whatever the salt.

### Reproduce

```bash
docker exec cedar-shiny sh -c '[ -n "$CEDAR_STUDENT_SALT" ] && echo set || echo not set'
Rscript --vanilla -e 'cat(nzchar(Sys.getenv("CEDAR_STUDENT_SALT")))'   # FALSE
```

### What a fix requires

Set a secret salt in production's `.env`, pass it to both services
(`environment: CEDAR_STUDENT_SALT: ${CEDAR_STUDENT_SALT}`), and make the
transform stop when it is unset rather than use a default (the demo sets its
own). A new salt changes every student ID, consistently across terms within a
rebuilt table, since the transform rehashes every term from the stored MD5s.
But tables built under different salts no longer join, so the change must be
one complete rebuild of every table holding student IDs (`cedar_programs`,
`cedar_degrees`, `cedar_registrations`, `cedar_student_terms`,
`cedar_applicants`, `cedar_holds`; the course-flow and enrollment caches hold none; `cedar_student_term_credits`
and `cedar_next_term` are retired), checked afterwards in the rebuild's own
log (the transform's **Student IDs** section; holds, with no term, by hand). Salting the parse stage too means a one-time migration of the
stored exports' MD5s, not a re-pull.

## I94 — Retention reads no graduate start, so it says graduate students have none on record

**Status:** open.
**Found:** 2026-11-26, rewording Retention's scope bar (I93): at the
graduate level every student came out "start not on record".
**Severity:** medium. No number is wrong, but the graduate view loses its
semester lines and says something untrue about the record.
**Affects:** `student_term_entry_type()` (`R/branches/population.R`) and so
`student_term_semesters()`, Retention's semester lines and scope bar at a
graduate or professional level; its other callers
(`get_entering_class_retention()`, `get_major_tenure()`,
`retention-context.R`'s summer arrivals) read no graduate arrival either.

### What is wrong

`student_term_entry_type()` calls a declaration first-time when its
`student_population` matches `First Time.*Fresh|Beg[a-z]* Fresh`, and a
transfer on `New Transfer`. Graduate and professional declarations carry
their own codes, `Frst Time Grad/Prf Deg not UNM` and `First Time Grad/Prof
w/UNM Deg`: about a quarter of the graduate declarations in Fall 2025, and of
Law's. Neither matches, so no graduate student has an arrival. Retention then
draws one line for every graduate student and says "No first-time students at
this level have a start on record", which the record contradicts.

### Reproduce

On the fixtures, RS01's W-H (`Frst Time Grad/Prf Deg not UNM`, Fall 2022):
`retention_scope_facts(rs01$student_terms, rs01$programs, list(student_level
= "GR", campus = "ABQ"), 202280L)$arrivals` gives no first-time student.

### Done when

The graduate codes are read as an arrival (whether "with a UNM degree" is
first-time or its own kind is a decision for the page's words), each caller's
answer at a graduate level is checked, and the graduate view draws semester
lines.

## I147 — Course Dynamics run for a course not taught on the chosen campus shows empty sections

**Status:** open.
**Found:** 2026-12-15, checking the course box's scope strip with a link for
a branch-campus course and `campus=ABQ`.
**Severity:** low. No number is wrong; the page looks broken where it should
say there is nothing to show.
**Affects:** Course Dynamics (`server.R`, `create_course_base_data()` in
`R/features/course-report.R`).

### What is wrong

Run for a course with no registered student on the campuses chosen, the page
opens its tabs and draws every heading of Course Overview over nothing: the
scope line reads "campuses shown separately: ." with no campus, the snapshot
and the history are blank, and the class-list table is an output in error
(`Error in filter: In argument: campus %in% campus_vals`,
`output$cr_enrollment_table`: the empty table has no `campus` column). The
log has `[course_report.R] WARNING: No students found after filtering for
course …`, written and then ignored. The page rule is a prompt where the
results go, never sections standing empty.

### Reproduce

Open `?tab=course-dynamics&course=HLSC 1510&campus=ABQ&autorun=true` on the
institutional data (`HLSC 1510` is taught at the branches), or pick any course
and a campus it has never been taught on, and press Analyze Course.

### Fix (proposed)

`create_course_base_data()` stops with a message a reader can act on ("HLSC
1510 has no students on ABQ; it is taught at …") when the scoped class list
is empty, and the run observer shows it in place of the tabs
(`empty_state()`), as a run for an unknown course does.

## I134 — A section's capacity is its room's size, not its enrollment limit

**Status:** open.
**Found:** 2026-12-12, checking [I132](docs/archive/issues-2026.md#i132--open-seats-adds-up-seats-a-student-may-not-be-able-to-take).
**Severity:** low today: one page shows it. Any new reader of `capacity`
would take a room's size for a limit.
**Affects:** `cedar_sections$capacity`; Explore > Cancellations' Cap column;
`docs/developers/data-model.md`, which documents the column as the maximum
enrollment.

### What is wrong

`transform_sections()` sets `capacity` from `SECT_CAP` when the export has
that column and from `ROOM_CAP` when it does not
(`R/data-parsers/transform-to-cedar.R`). The export has no `SECT_CAP`, so
every section's `capacity` is its room's size. The section's limit is
`MAX_ENROLLED`, which the transform does not carry; it is `enrolled +
available` on every row.

### Evidence and reproduction

Fall 2026, as pulled 2026-10-08: ARCH 2315's seven studio sections each
carry `capacity` 265 (their lecture hall) with limits of 0 and 80. One
crosslisted group's five listings each carry `capacity` 17, the room, with a
limit of 6 each and 23 students among them. Compare `capacity` with
`enrolled + available` on any term.

### Not affected

Seat counts and fill: `cedar_course_terms$seats` is `enrolled + available`
(`get_enrl()`), and Open Seats reads `available`.

### Fix (proposed)

Set `capacity` from `MAX_ENROLLED`, keep the room's size under its own name
if a page wants it, bump the sections entry in `CEDAR_FACT_SCHEMA_VERSIONS`,
and correct the data model page. Cancellations' Cap then shows the limit.

## I139 — Four readers do not yet read a crosslisted class's listings on their own seats

**Status:** open.
**Found:** 2026-12-12, fixing [I138](docs/archive/issues-2026.md#i138--a-crosslisted-classs-seats-under-its-partner-listings-are-in-no-seat-count).
**Severity:** low for the two pages (a fill left blank where it could be
shown) and for Regstats (about 12 to 15 courses a term it could list); not
measured for the projections.
**Affects:** Enrollment > Courses (`R/features/enrollment.R`), Course Topics
(`R/features/course-topics.R`), the full-course screen on
College and the Dept Dashboard (`R/features/regstats.R`; the Regstats page
itself is gone), the projections' capacity comparison
(`R/branches/enrollment-projection-inputs.R`), and a comment in
`R/branches/enrl.R`.

### What is wrong

Each listing of a crosslisted class has an enrollment limit and students of
its own (the user's account of the schedule, 2026-12-12; I138 put that into
`cedar_course_terms`). Three readers count seats from `cedar_sections`
themselves and still rest on the older reading, that the listings share one
set of seats, and one reads the table and leaves a partner code out:

- **Enrollment > Courses** leaves a crosslisted section's first-day fill
  blank (`first_day_fill` needs `!crosslisted`; `test-enrollment.R`, "A
  crosslisted section shares its seats with the partner listing: no fill").
  The section's own students against its own seats is a fill it could show.
- **Course Topics** leaves a topic's fill blank when any of its sections is
  crosslisted (`crosslisted_sections == 0L` in `.course_topics_rates()`).
- **The projections' history** reads scheduled seats through
  `get_enrl(crosslist = "home")`, so a course that is a class's partner
  listing has demand in the class list and no scheduled seats beside it.
  Whether any projected course is a partner listing, and what its capacity
  comparison then shows, has not been checked.
- **Regstats' full-course screen** does not screen a course that is only
  another class's partner code that term (`sections` 0 in the table), as
  before build 6. The table now has its seats, and screening it would be
  right for the code and misleading for the class: on the local tables, 163
  such rows in Fall 2026 and 124 in Spring 2026; 15 and 12 of them have 10 or
  more students and are at 90% or more of their own limit at census, and for
  11 of the 15 and 11 of the 12 the class has open seats under another code.
  Regstats' table does not name a course's partner codes, as Open Seats
  does.

`R/branches/enrl.R` (the Course Report's crosslist payload) also says in a
comment that the table carries a crosslisted section's seats once, under the
home listing; since build 6 it carries each listing's own.

### Fix (proposed)

For the two pages, drop the crosslist condition and show each listing's own
fill, with the test rewritten. For Regstats, screen a partner code once its
row names the class's other codes and their open seats
(`seatfinder_shared_listings()` is Open Seats' reader). For the projections, decide first whether a
partner course's seats belong in its capacity comparison: the files are
model source, so the change rebuilds both bundles and takes a
`model_version`. The comment in `enrl.R` is model source too, and waits for
that change.

## I136 — A transform that stops part-way leaves tables the app will not start on

**Status:** open.
**Found:** 2026-12-12, from [I133](docs/archive/issues-2026.md#i133--a-timed-restart-cut-the-daily-refresh-and-the-app-would-not-start).
**Severity:** high when it happens (the site is down until someone repairs
it), rare: it needs the transform to stop between two of its stages.
**Affects:** production's daily refresh, and any transform run by hand.

### What is wrong

`transform-to-cedar.R` saves each table as its stage finishes: sections, the
class list, programs and degrees first, then student terms, then the measure
tables. The app refuses to start when a measure table is older than the class
list it was counted from (`cedar_load_measure_table()`), which is the rule
working as designed. So a transform that stops after the class list is saved
and before the measures stage ends (a restart of its container, a kill for
memory, a reboot, an error in a later stage) leaves a set of files no start
accepts. The app that is running is unaffected, since it holds its tables in
memory; the next restart of any kind takes the site down. A deploy repairs it
(its gate rebuilds the measure tables); a plain restart or a reboot does not.

### Reproduce

Run the transform for every table and stop it after "cedar_registrations"
is saved; restart the app. It stops at start with "cedar_attempts is older
than the class list".

### Fix (proposed)

Publish a run's tables together: each stage writes beside the live files
under a run's own name, and the last step renames them all into place, so an
interrupted run leaves yesterday's whole set. The repair until then is the
one in I133: `--tables student_terms,measures,holds`, then a restart.

## I112 — A refresh run in the evening finds no file from today and stops after the fetch

**Status:** open.
**Found:** 2026-12-03 03:41 UTC (2026-12-02 20:41 Mountain), re-downloading
the Fall 2019 to Spring 2021 class lists on production.
**Severity:** low while refreshes run only at 10:05 UTC, when both dates
agree. A refresh run by hand in the evening spends its whole fetch and
changes nothing, and reports the fetch as failed when it did not fail.
**Affects:** `scripts/update-data.sh` (`TODAY`, `report_file_glob()`,
`has_todays_file()`, and the check after the fetch that a requested report
has a file from today).

### What was seen

`update-data.sh -s 201980 -e 202110 cl`, started 03:24 UTC. mrgather
finished in 984 seconds: "REQUESTED: 5 report and term pair(s), all fetched",
"Failed: 0", each file verified. The refresh then said:

```
✗ Fetch failed: no file from today for: cl
⚠ Skipping parse: no requested report has a file from today.
⚠ Skipping transform because an earlier step failed; existing CEDAR tables were not republished.
```

The five exports were in the data folder, written 03:29 to 03:40 UTC and
named `S_Class_List_Guided_Adhoc_20261202_08....xlsx`.

### Cause

MyReports puts its own date in an export's name, and its clock is Mountain
time: 20261202 until 07:00 UTC. The refresh builds the name it looks for from
`TODAY=$(date +%Y%m%d)` on the server, whose clock is UTC: 20261203 from
00:00 UTC. For those seven hours the two disagree, and both checks that read
`TODAY` miss: the one before the fetch (are today's files already here?) and
the one after it (did each requested report arrive?).

The first check failing the other way round matters too: in those hours a
file fetched earlier the same Mountain day is not seen, so a second run
fetches again instead of reusing it.

### A second limit of the same check (from I33)

One Academic Study file satisfies it. A run that gets the first of that
report's two files and loses the second passes, unless mrgather itself says
so, which it has since 2026-11-29 (it exits 1 on a report that did not
arrive).

### Reproduce

On a host whose clock is UTC, between 00:00 and 07:00 UTC:
`scripts/update-data.sh -s <term> cl`. The fetch completes and the run ends
"Finished with Errors" with no parse.

### Worked around

The same command with the date read in Mountain time finds the files and
goes on to parse and transform, with no second fetch:
`TZ=America/Denver scripts/update-data.sh -s 201980 -e 202110 cl`.

### Fix

Judge arrival by what the fetch wrote, not by a date in a name: a report
arrived when a file with its signature is newer than the start of the fetch
(a marker file and `find -newer`). For the check before the fetch, either the
same test against the start of the source's day, with the source's timezone a
setting beside the report registry, or drop the date from the glob and read
the file's own modification day. `test-data-update-pipeline.R` holds the
script's checks and should gain a case with the two dates apart.

## I110 — The pull request's Synthetic checks rebuild their image from nothing once the build cache is full

**Status:** open.
**Found:** 2026-12-01, waiting on the check for #471 on a morning of three
deploys.
**Severity:** medium. Nothing wrong reaches production (the deploy runs the R
gate in its own image), but a pull request has no finished check, and the
demo browser suite on the synthetic institution, which only that check runs,
is skipped unless someone runs it by hand.
**Affects:** `.github/workflows/pr-checks.yml` ("Build test image"),
`.github/workflows/deploy.yml` ("Build image").

### Evidence

- Run 46668665829 (#471): "Build test image" started 14:33:23 UTC and was
  still building when the run was cancelled at 15:01:44, 28 minutes later.
  The job's limit is 35 minutes. The two runs before it finished the whole
  check in 9 and 11 minutes (12:45 to 12:54, 13:52 to 14:03 UTC).
- `gh api repos/cedar-collective/cedar/actions/cache/usage` that hour:
  10,739,848,922 bytes in 841 entries. The limit is 10 GB, past which GitHub
  removes the entries used longest ago.
- Both workflows write the whole build to that cache (`mode=max`): the pull
  request's under `scope=cedar-pr`, the deploy's under the default scope. A
  deploy had written its layers at 14:08, so the entries used longest ago were
  the pull-request scope's.
- The deploys themselves were not slowed (11 to 13 minutes each).

Not verified: that the removed entries were the pull-request scope's layers
(the listing shows the newest only), and whether a cold build fits in 35
minutes at all. If it does not, no run can write the cache back and every
later check is cold too.

### Reproduce

After a deploy on a day with several, open a pull request and watch "Build
test image" (`gh run view <id> --json jobs`); read the cache's size with the
command above.

### What was done instead

The same gate, run by hand from the branch on the synthetic stack
(`docs/developers/testing.md`, "The synthetic stack without a build"):
`./run-tests.sh --e2e demo`, about seven minutes. #471 and #472 were merged
on it, and their descriptions say so.

### Done when

A pull request's check after a deploy builds in its usual time: the two
workflows share their layers (one scope, or the pull request's build reading
the deploy's scope as well), or what they write fits the limit together.

## I104 — A catalog scan on the Mac stops at its first request: R cannot verify catalog.unm.edu's certificate

**Status:** open; worked around 2026-11-28 by running the scan in the app
image.
**Found:** 2026-11-28, capturing the 2026–2027 catalog with minors.
**Severity:** low. The scan stops loudly before saving anything, and
`--resume` continues it.

`scripts/scan-degree-catalog.R scan`, run on the Mac as
`catalog-scanning.md` shows, stopped at the landing page ("SSL certificate
problem: unable to get local issuer certificate [catalog.unm.edu]"). It left
an incomplete capture holding no request. On the same Mac:

- the system's `curl` verifies `https://catalog.unm.edu/` (200, verify
  result 0);
- R's curl (OpenSSL 3.3.2) reaches the Kuali API (`unm.kuali.co`) but not
  `catalog.unm.edu`. `CURL_CA_BUNDLE=/etc/ssl/cert.pem` and
  `CURL_SSL_BACKEND=SecureTransport` change nothing;
- R in the app image (`cedar-cedar-shiny`, Debian's CA store) fetches it
  (200).

The site sends its certificate and the "SSL.com TLS Issuing RSA CA R1"
intermediate. R's OpenSSL evidently does not trust the root above it. The
October capture ran before this certificate, or elsewhere. The capture always
fetches the landing page, even with `--catalog-id`, so pinning the edition
does not avoid it.

**Workaround:** run the scan in the `cedar-projections` tool service, with the
source mounted and the output under `data/` (its `CEDAR_DATA_DIR` mount):

```bash
docker compose run --rm --no-deps -T -v "$PWD:/srv/shiny-server/cedar:ro" \
  cedar-projections scripts/scan-degree-catalog.R scan --institution unm \
  --output data/catalog-scans/unm/<new folder> </dev/null
```

**Reproduction:** `Rscript --vanilla -e
'curl::curl_fetch_memory("https://catalog.unm.edu/")'` on the Mac.

**Done when:** `catalog-scanning.md` names where a scan runs, and the command
it shows works there. Never by turning off certificate verification.

## I68 — The compiled Computer Science board plans Composition I twice

**Status:** open.
**Found:** 2026-11-19, rewriting the Degree Explorer browser suite (I65).
**Severity:** moderate, Degree Explorer only: the CS plan carries 3 credits of
Composition I it does not need, and a student reading it sees two first-year
composition courses.
**Cause:** every board gets the English route's tiles (`engl1` ENGL 1110,
`engl2` ENGL 1120) from the student's starting point; the compiled CS reading
also lists Composition I as a program requirement, "Composition I: ENGL1110Y,
ENGL1110Z or ENGL1110", which `assemble_compiled_degree_board()` places as its
own choice tile (`composition_one_1`, semester 2). Nothing recognises that the
route already holds it. The same happens on every board whose reading lists
Composition I as a choice: Construction Management, and since I114 Dental
Hygiene's Track I and EMS's Option 1. Dental Hygiene's board reached 129 of
its 128 credits until its Gen Ed pools were named.
**Reproduction:** Degree Explorer, Computer Science B.S., any starting point:
`engl1` in semester 1 and `composition_one_1` in semester 2
(`institution/unm/degree_drafts/degree_roadmap_nodes.csv`, `cs-bs-2026`).
**Also on:** every compiled board whose reading lists Composition I as a choice
of ENGL 1110 and its stretch versions: Construction Management
(`composition_1`), Secondary Education B.A.Ed. and B.S.Ed. (`req_5_1`), and,
since 2026-12-05, Physical Education B.S.Ed. (`composition_1`, semester 4).
Dental Hygiene and Emergency Medical Services list the same courses inside
their track or option choices (I114).
**Fix:** a compiled choice whose options are all English-route courses is the
route's tile, not another one.

## I67 — A compiled Business board plans its writing choice before Composition II

**Status:** open.
**Found:** 2026-11-19, rewriting the Degree Explorer browser suite (I65); the
hand board it replaced held this course after Composition II.
**Severity:** moderate, Degree Explorer only: with stretch English (ENGL
1110X, 1110Y, then 1120 in semester 3) the plan puts ENGL 2120 or 2210 in
semester 2, a term before its prerequisite.
**Cause:** the compiled tile `writing_1` ("3 credits: ENGL2120 or ENGL2210")
is a choice; the compiler links a named course to its prerequisites but gives
a choice none, even when every option has the same one (ENGL 1120). No
`degree_roadmap_links.csv` row reaches `writing_1`.
**Reproduction:** `?tab=degree-explorer&catalog_id=business-bba-2026&math_start=algebra&english_start=stretch`:
`engl2` in semester 3, `writing_1` in semester 2.
**Fix:** link a choice tile to a prerequisite all its options share.

## I124 — A compiled card shows 3 credits for a requirement whose title says 4

**Status:** open.
**Found:** 2026-12-06, checking every Degree Explorer board for cards whose
credits disagree with their own words (the check behind I123).
**Severity:** minor, Degree Explorer's compiled boards only. The degree total
is still planned to the reading's total, so the missing credit lands on an
elective card; but the card contradicts itself, and the plan is one credit
short on the requirement it names.
**Affects:** the compiler's sizing of a credit pool and of an unlisted
condition (`R/branches/degree-compiler.R`, `degree-compiler-board.R`).

### What is wrong

| Board | Card title | Card credits |
|---|---|---|
| Secondary Education B.A.Ed. and B.S.Ed. | At least 4 credits from EDUC464 | 3 |
| Special Education B.S.Ed. (dual license) | One additional Physical and Natural Sciences course with a lab (4 credits) | 3 |

- **EDUC 464** (Student Teaching Seminar) is a 1–3 credit course that the
  catalog asks for at least 4 credits of, so a student takes it more than
  once. The compiler draws a one-course pool as one choice card of the
  course's largest credits (3), whatever the pool's minimum.
- **The lab science** is a `condition` node in the reading
  (`special-education-dual-license.v1.json`), with its 4 credits only in the
  label. A condition carries no minimum, so the compiler draws it as one
  elective card of the usual 3 credits.

### Reproduce

Build each board as Degree Explorer does and compare a card's title with its
credits: in `institution/unm/degree_drafts/degree_roadmap_nodes.csv` the
`req_20_1` rows of both Secondary Education boards and the `science_1` row of
Special Education have `credits` 3 beside a title asking for 4. In the app,
open Degree Explorer > Secondary Education B.S.Ed.: the card reads "At least 4
credits from EDUC464" and "3 cr".

### Fix (proposed)

- The compiler draws a one-course pool whose minimum exceeds the course's
  largest credits as the pool's credits (EDUC 464: one card of 4 credits,
  noting it is taken more than once), and stops on a pool it cannot draw.
- A v2 Special Education reading states the lab course as a 4-credit pool
  from the Physical and Natural Sciences list, which the compiler can size.
  The packet is already in the store, so no catalog sync is needed for it.

## I119 — A compiled board plans past eight semesters when a chain of upper-division courses starts in semester 5

**Status:** open.
**Found:** 2026-12-05, compiling the Nutrition and Dietetics B.S. reading
(I115).
**Severity:** low, Degree Explorer only. The plan is longer than the degree:
Nutrition and Dietetics B.S. is planned over 9 semesters from every math start,
with NUTR 428 alone in the ninth.
**Affects:** the compiled boards' `upper_level_from_semester` (5, every
compiled plan in `institution/unm/degree_drafts/degree_roadmap_plans.csv`) and
the placement that follows requisites from it.

### What is wrong

A compiled board starts no 300-level course before semester 5 (400-level, 6:
I64). Nutrition's requisites chain five upper-division courses: CHEM 301 →
NUTR 344 → NUTR 305 → NUTR 427 → NUTR 428 (`degree_roadmap_links.csv`), so
CHEM 301 waits for semester 5 though its own requisite, CHEM 1225, is done in
semester 2, and the chain ends in semester 9. Organic Chemistry is usually a
second-year course; the 300 in its number is not a placement rule.

Other compiled boards plan 9 semesters or more too: Elementary Education,
Special Education dual license (both starts); Chemical Engineering and Nuclear
Engineering (9 from calculus); Civil Engineering, Computer Engineering, Dental
Hygiene and Secondary Education B.S.Ed. from the intermediate algebra start,
where the math route adds semesters. Their causes are not traced.

### Reproduce

`Rscript --vanilla scripts/compile-degree-interpretations.R --root
"$CEDAR_DATA_DIR"/catalog-normalizations/unm --analysis <analysis>`: the
Nutrition and Dietetics preview reads "Semesters: 9 draft", with CHEM 301 in 5
and NUTR 428 in 9.

### Fix

Needs a decision: let a course whose requisites are all met start before the
upper-level boundary (the boundary then applies only to elective slots and
courses with no requisite), or keep the boundary and accept a ninth semester
where a program's own chain is that long.

## I118 — A completion program's credit from elsewhere is drawn as elective tiles across eight semesters

**Status:** open.
**Found:** 2026-12-05, compiling the Nursing R.N. to B.S.N. reading (branch
`degree-maps/nuap-hmhv`).
**Severity:** moderate, Degree Explorer only. The totals are right (120), but
the plan a reader sees is not the program. A licensed nurse completes the
R.N. to B.S.N. in about a year. The board shows eight semesters, most of
them elective tiles standing for an associate degree already earned.
**Affects:** `compile_degree_interpretation()` and
`assemble_compiled_degree_board()` (`R/branches/degree-compiler*.R`). The
compiler has no idea of credit a student arrives with.

### What is wrong

The record grants 55 credits for the associate degree and RN license. The
reading reads it as a credit pool, and the compiler draws an unlisted pool
inside the tree as elective tiles (18 of them), planned from semester 1. Until
I114, EMS's Option 2 (47 credits of paramedic transfer work) was another
case. It is no longer drawn.

### Reproduce

Run `scripts/compile-degree-interpretations.R` with `--analysis` and read
the "Board tiles" of `nursing-rn-bsn-2026`: 18 elective tiles for the 55
credits. Open the board in Degree Explorer, which plans eight semesters.

### Fix

Needs a decision on how a board shows credit a student brings:
- completed at the start, the way a hand-built board's "completed credits" work;
- or one labelled tile, outside the semesters.

The reading would mark such a pool, as `gen_ed_pools` marks a Gen Ed pool.

## I128 — The local app's R process is killed for memory in a long browser run

**Status:** open; cause not established, worked around. Holds M10 since
2026-12-31 (the full report tour has not passed on a machine with memory to
spare).
**Found:** 2026-12-08, running ten browser suites against one app process.
**Severity:** moderate for testing on this Mac, none for readers: production's
container has 7.75 GiB and held 3.37 of it on 2026-12-20.
**Affects:** the local `cedar-shiny` container (3.83 GiB) and any long run of
suites against one process. The suite in hand fails with "Execution context
was destroyed", "detached Frame" or "the CEDAR app reloaded itself", which
reads like a broken page.

### What was seen

`docker inspect` gave `OOMKilled=true` each time, and the suite that failed
passed on a fresh process each time.

| Date | Where it was killed |
|---|---|
| 2026-12-08 | `dfw-rates`, the sixth suite of ten |
| 2026-12-10 | `reports-smoke` (retention scope), in its Downstream step |
| 2026-12-16 | `dfw-rates`, seventh, twice; both at the run for spring after the page opened on fall |
| 2026-12-17 | `reports-smoke` (all), at Dept Trends and at Coming Back |
| 2026-12-18 | `reports-smoke` (all), at Course Dynamics Retention |
| 2026-12-20 | `downstream-glance`, alone on a process just started |
| 2026-12-26 | `reports-smoke` (all), twice: at Pathways' population audit and at Course Dynamics Retention, the second on a fresh process |
| 2026-12-29 | `course-cohort`, sixth in `./run-tests.sh --changed`, twice |

On 2026-12-30 Docker itself stopped answering during such a run, with 1.6 GB
of disk free. Whether memory or disk stopped it is not known.

### What is known

- A start leaves the app at 2.8 to 3.4 GiB with pages built ahead and at about
  2.2 GiB with none. Two starts of the same code differ by up to 0.5 GiB, so
  one reading does not show what a change costs.
- Course Dynamics' retention scope needs about 1.3 GiB above a start (2.21 to
  3.48 GiB, 2026-12-26). A similar-students comparison takes 0.7 to 0.9 GB at
  its peak whatever classifications it reads.
- The whole report tour (`all`) has not passed on one process here since
  2026-12-26. Its last two steps run only in that scope, so a change checked in
  parts on this Mac does not run them.

### Worked around

Restart the app between suites once its container is over 80% of its limit
(`docker stats`): on 2026-12-29 and 2026-12-30 the suites run that way had no
kill. `./run-tests.sh` does not do this itself.

### Reproduce

Start the local app and run the suites above one after another with
`node tests/e2e/<suite>.test.mjs`, sampling `docker stats`.

### Done when

The runner restarts the app at a stated share of its memory, with a time limit
on each `docker` call, and the whole tour passes here in parts that leave no
step out. The cause, if wanted: read the R process's memory at each
`[preload]` line over three starts, and across DFW Rates' run for spring.

## I96 — Browser suites act on a page before the server has redrawn it

**Status:** open. One fault in four places; since 2026-12-31 this entry holds
I105, M42 and M79 as well. The evidence for each is in
[the 2026 archive](docs/archive/issues-2026.md#earlier-wording-of-entries-still-open).
**Found:** 2026-11-26, in the demo suite's Dept Trends step.
**Severity:** low for readers: the pages work. A suite that fails at random
costs a rerun each time, and a habit of rerunning hides a real failure.
**Affects:** `tests/e2e/lib.mjs`, `reports-smoke`, `later-course`,
`course-cohort`, `course-impact-covariates`, `downstream-glance`.

### What is wrong

`waitForIdle()` returns after 600 ms with nothing busy. It cannot tell a
server that has finished from one that has not started, so a step that sets a
control and then reads can read the old page.

| Where | What fails | State |
|---|---|---|
| `reports-smoke`, Dept Trends, "Taught by" | the course list read before it is filtered | waits for the list since 2026-12-02 |
| `reports-smoke`, Dept Trends, the tab clicked after a department change | the click does not take | open |
| `later-course`, every term type ticked (I105) | the term table read before it redraws: `setInput()`, `waitForIdle()`, `readReactable()` | open |
| suites that set `cr_course` by `setInput()` (M42) | on a first session after a restart the box's own start-up can clear the value | open: five suites still do |
| `clickSubTabIn()` on the pull-request check (M79) | a sub-tab clicked once and never checked to have opened; the step's screenshot is not uploaded | open |

One candidate would be a page defect and is not ruled out: Dept Trends' "Taught
by" buttons are drawn in a `renderUI()`, and a redraw could reset a reader's
choice to "all". The step's timeout message tells the two apart.

### Done when

- `clickSubTabIn()` waits for the tab it clicked to be the active one.
- `lib.mjs` has one helper that loads a Course Dynamics course and waits for
  the box to hold it, and every suite uses it.
- `later-course` waits for a row of another term type before it reads, and
  passes five runs in a row.
- `pr-checks.yml` uploads `/tmp/cedar-smoke-*.png` from a failed step.

## I156 — Pages not built ahead outlast the browser suites' limits on the local app

**Status:** open. Holds I157 since 2026-12-31.
**Found:** 2026-12-26 (DFW Rates, Course Pairs), 2026-12-28 (College,
Retention).
**Severity:** low. Production builds these pages ahead, and both suites pass
there or with `cedar_preload_pages <- TRUE`.
**Affects:** `page-loading` and `run-buttons` on an app that builds nothing
ahead, as this Mac's has since 2026-12-24.

### What was seen

- **DFW Rates:** the two Who Struggles charts stand empty for about a second
  with no overlay over them. This half is the page's: a `renderUI()` places
  both charts, and the overlay waits at most five seconds for such a chart
  once the server is quiet (read from the code, not confirmed).
- **College:** Arts & Sciences takes 111 to 145 seconds to build, and
  `connect()` and `waitForIdle()` give up at 120. Cause not found: swapping
  (the container held 3.4 of 3.8 GiB) or the size of the college.
- **Course Pairs and Retention** each passed 120 seconds once. Which page
  fails changes from run to run, so one failure at 120 seconds here says
  nothing about the change under test: run the suite alone on a restarted
  app, then on the commit before.

### Reproduce

Set `cedar_preload_pages <- FALSE`, `./rebuild-and-test.sh`, then
`node tests/e2e/page-loading.test.mjs` and `run-buttons.test.mjs`.

### Done when

Both suites pass on an app that builds nothing ahead, or say at their start
that they need one with its pages built ahead and stop.

## I158 — A loading overlay stayed up once over a Repeated Courses page that had finished

Open; found 2026-12-28 on the local app. Seen once, not reproduced, cause not
found. Not known on production. The symptom is
[I149](docs/archive/issues-2026.md#i149--a-loading-overlay-could-stay-up-over-a-page-that-had-finished)'s,
and that fix is in the code that ran.

In `repeated-courses`, run by `./run-tests.sh --changed` after three other
suites, Show Repeats was pressed for Mathematics, not built before. The server
logged the result in 5.4 seconds (17:44:58 UTC, `data/report_timing.csv`). The
suite gave up at 180 seconds with `shiny-busy=false, pending: none, overlay
up: repeated_courses-load-loading-overlay`. `data/client_render_timing.csv`
has no row for that run, so the browser never reached the close
(`finalizeMeasurement()` in `R/modules/ui-helpers.R`), rather than closing and
reopening. The container held 3.35 of its 3.8 GiB.

It did not come back in four more runs of the suite, which read the saved
result, nor in eleven departments built for the first time, eight of them with
the ranking changed first. One path not ruled out: the close is asked for
through two `requestAnimationFrame()` calls and has no timer behind them, so a
browser that stops painting would leave the overlay up. That is a guess; no
stalled frame was recorded.

If it returns, record the shiny:busy and shiny:idle events, the overlay's
messages and the frames asked for and run, before changing the shared code.

## I152 — The runner's timing snapshot fails when a stub stage takes ten minutes

**Status:** open.
**Found:** 2026-12-22, `./run-tests.sh --changed` on local main (the Course
Formats program-only change): `test-ci.R:298` failed with "Snapshot of code
has changed", the lines `app responds at http://localhost:3838/` and `in all`
one space narrower than the snapshot. `testthat::test_file("tests/testthat/test-ci.R")`
alone passed straight after (147 passed).
**Severity:** low. A test fails for no fault; no number in the app is touched.
**Cause:** `steady()` (`tests/testthat/test-ci.R`) rewrites each duration
`[0-9]+:[0-9]{2}` to `m:ss` but leaves the spaces the runner pads it with, and
the runner right-aligns its times: `   0:05` and `  10:05` both become `m:ss`
with a different number of spaces in front.
**Reproduce:** run the test while the machine is busy enough that the stub
run's "app responds" stage passes ten minutes, or put a ten-minute stage in
its history by hand.
**Done when:** `steady()` masks the padding with the duration (for example
`" *[0-9]+:[0-9]{2}"` to a fixed-width `m:ss`) and the snapshot is accepted
once.

---

# Improvements

### Open improvements, by the kind of fix

Sorted 2026-12-31. A new entry is added to its row here.

| Kind of fix | Entries |
|---|---|
| A decision or a source, no code | M21, M32, M50, M84, M89, M92 |
| One count or rule written more than once | M1, M2, M3, M30, M34, M39, M41, M53, M54, M60, M61, M65, M76, M85, M91, M97, M100, M101, M112, M113, M116, M118 |
| What a page shows or says | M4, M5, M6, M17, M18, M19, M24, M29, M43, M45, M46, M47, M51, M58, M80, M87, M90, M93, M95, M96, M98, M99, M103, M106, M108, M117, M121, M122 |
| Where code lives | M11, M13, M14, M15, M16, M22, M70, M123 |
| Loading and starting | M59, M75, M77, M86, M107 |
| Fixtures and tests | M7, M8, M20, M38, M40, M57, M102, M109, M111, M119, M120 |
| Data model | M23, M37, M105 |
| Projections (one model version serves them all) | M31, M36 |
| Degree Explorer (with the defects above) | M81, M82 |

### Counting and definitions

**M1 — Grade-distribution buckets live outside the grade constants.** The
A/B/C/D/F/W buckets are inline in `R/branches/course-attempts.R`
(`get_grade_distribution()`). *Done when:* they are named constants in
`R/lists/grades.R` beside the DFW sets.

**M2 — Census and term type derived by hand.** `registered + dr_late` in
`R/branches/enrollment-projections.R`; `substr(term, 5, 6)` in
`R/branches/enrl.R` (2) and `R/branches/relative-terms.R`. *Done when:* they use
`add_census_enrl()` and `add_term_type_col()`. On 2026-11-26 three are left:
the census sum in `R/branches/enrollment-projection-inputs.R` (projection
model source, so it changes with a model version), and the term's last two
digits read by hand in `R/branches/relative-terms.R` and
`R/cones/course-adjacency.R`.

**M3 — `max(term)` uses to review against the right-edge policy.** Many are a
legitimate per-student latest term; none is marked yet. *Done when:* each line
is replaced by an edge or carries `MAX-TERM-OK:` and its reason, and the
allowances in `test-architecture.R` are empty. On 2026-12-31 they allow 52
lines in 23 files.

**M4 — Duplicated metric explanations.** *Done when:* each reconciled analysis's
explanation lives in the shared definition records (`docs/_data/definitions.yml`),
with only run-specific scope notes local.

**M5 — Missing scope notes where same-looking numbers differ.** Term scope,
campus scope, crosslists, census/final enrollment, current-term exclusion, the
grade edge. *Done when:* each such place has a visible note.

**M6 — The usage overview is not yet glanceable.** *Done when:* Admin → Data &
Usage → Usage Overview leads with key counts, unique users, departments, active
tabs, and trend, with detail behind it.

**M34 — Low Enrollment's schedule view rounds the history average before
judging it.** `get_enrollment_concerns()` (`R/branches/enrl.R`) stores
`avg_enrl` rounded to one decimal, and the severity rule in `server.R`
(`enrl_val < .threshold`, concerns mode) compares that rounded value: a course
averaging 11.96 against a threshold of 12 rounds to 12.0 and lands in "near
threshold" instead of "watch". The severity `case_when` is also business logic
in the server. Its alerts-mode summary also puts seven cards on a six-column
grid, so "Avg Enrollment" wraps onto a row of its own (unseen until 2026-10-23,
when a CSS rule that kept the cards from ever rendering was removed). *Done
when:* the cone returns the unrounded average, the table rounds for display
only, the severity rule moves into a tested branch helper, and the cards fit one
row.

**M41 — Retention cohorts include concurrent-enrollment students without saying
so.** `get_retention_comparison()`, `get_retention_trend()` and
`get_course_persistence()` take every registered student in the course, so a
branch-campus first-year course filled by dual-credit high-school students
reports their return pattern as the course's: Gallup's Fall 2023 FYEX 1110
cohort (35 students, all `Concurrent Enrollment`) returned at 37% the next
spring and 97% the next fall, a shape no college cohort has. Found 2026-11-10
verifying the FYEX questions. The pages and the `course-retention` definition
now say the cohort is everyone registered (version 2.1.0), which is the
disclosure, not the fix. Course Dynamics > Takers vs Non-Takers (2026-11-10)
takes that scope through its classification control; the Retention tab and
the hidden Explore retention module still do not. *Done when:* each retention
view takes a classification scope through
`cedar_student_terms$student_classification` (the Explore page's cohort
builder and Course Dynamics' campus control are the places), and a cohort's
concurrent-enrollment share is shown beside its rate.

**M53 — Two readers still classify the class list instead of reading
`cedar_attempts`.** The Course Report's next-term persistence
(`next_term_persistence()`, `R/cones/course-outcomes.R`, from
`get_course_persistence()` in `server.R`) runs `classify_enrollment_outcomes()`
over `cedar_registrations` and rebuilds pass / fail / late drop / early drop by
hand, which `outcome_category` already stores. Stop-out (`get_stopout()`,
`get_dfw_rates()`, `R/cones/stopout.R`) keeps a class-list path
(`classify_outcomes()`) that only tests reach, since Pathways always passes
`attempts`, and scopes its attempts with its own filters
(`.stopout_attempt_outcomes()`) instead of `prepare_course_attempts()`.
`classify_grades()` (`R/trunk/utils.R`) has no caller but a test. Found
2026-11-15 surveying DFW code for consolidation. Two more callers of
`classify_enrollment_outcomes()` are harder and can wait:
`build_student_terms()` runs before `build_attempts()` in the transform, and
`prepare_projection_student_inputs()` is a projection model-source file
(editing it rebuilds both bundles at deploy). *Done when:* persistence and
stop-out read `cedar_attempts` through `prepare_course_attempts()` and
`attempt_outcome_flags()`, the class-list path and `classify_grades()` are
gone, their tests run on `test_attempts`, and the two remaining callers are
the only ones, each with a comment saying why. *Held since 2026-11-26* by
`tests/testthat/test-architecture.R` ("readers that classify the class list
themselves do not grow"): the four files above are allowed their one call of
`classify_enrollment_outcomes()` each, and no other file any.

**M54 — A DFW rate is computed by hand in about eight places, each with its
own floor and rounding.** `100 * n_dfw / n` with a small-cell guard is
written out in `R/cones/course-sequence-effect.R` (3),
`course-cohort-effect.R` (`rate_or_na()`), `course-similar-students.R`
(`ratio()`), `R/features/course-topics.R` (2), `R/cones/stopout.R`
(`round(n_dfw / n_graded, 3)`, a 0-1 rate rounded in the calculation) and
the two `safe_pct()` copies in `R/branches/course-attempts.R`
(`get_course_dfw_demographics()` rounds to one decimal);
`get_course_outcome_rates()` rounds its rates to two decimals because the
pages that read it (`server.R`'s Course Report tables, Seatfinder, Gen Ed,
Bottleneck, Population Course Pressure) display them as they come. Reading
`outcome == "dfw"` off the stored table is right; the arithmetic around it
drifts. Found 2026-11-15. *Done when:* one trunk helper (a rate with a
floor, NA under it, never rounded) computes every one of them, each display
rounds for itself, and `get_course_outcome_rates()` returns
`summarize_attempt_outcomes()`' rates unrounded. *Held since 2026-11-26* by
`tests/testthat/test-architecture.R` ("a DFW count divided by hand does not
grow"): a line that divides a name holding `dfw` counts (turning a percent
into a share, `/ 100`, does not), 26 lines in 14 files then and 23 in 13 on
2026-12-31, each file's count an allowance that may only go down. That is more places than the eight above:
`R/cones/dfw-section-spread.R` (4), `dfw-course-board.R`,
`downstream-outcomes.R`, `R/features/gen-ed.R`, `dfw-dashboard-view.R`,
`course-report.R` and two projection branches write one too. The pattern is
blunt both ways. Six of the 26 are a share or a statistic built on a rate
(said beside their allowances), and the local helpers (`rate_or_na()`,
`ratio()`, `safe_pct()`) are not seen. It stops the next
`100 * n_dfw / n`; the helper is still this entry's fix, and a rate over
counts that are not attempts rows has nowhere shared to go until it exists.

**M118 — Course Pairs counts a retake like a first attempt.** Open; found
2026-12-20 when the user asked what a green dot well left of the blue tick
may suggest. `get_course_pair_dfw()` reads every graded attempt, so a
student retaking a course is in its cells like one taking it the first time,
on both sides of every comparison. Where the students who take course A
without course B are mostly retaking A (a lecture taken without its lab,
which was passed the first time), they fail A more: the gray dot moves right,
the blue tick is read from the same cells and moves with it, and the gap
reads larger than anything the pairing does. The same can run the other way
on the failed-more list. Test it by reading first attempts only, on both
sides (a student's earlier attempt at the same course id, `cedar_attempts`),
and compare the lists: a lecture-and-lab pair that falls off is this
distortion. If it changes the lists, the page reads first attempts and says
so in How this is counted; the methods page lists it as a limit until then
(docs/methods/course-pairs.md). Waits on the College controls (ROADMAP).

**M117 — "How to read" folds under charts whose reading is not obvious.**
Open; found 2026-12-20. The rule is now one hedged sentence over such a
chart, `cedar_chart_hint()` ([below a chart](docs/developers/shiny-modules.md#below-a-chart)),
with what each mark is on the legend. Pages written before it explain their
marks in a closed blue fold under the chart: College and Regstats ("How to
read these charts"), Retention's bands ("How to read the two tables", a
table, so it stays), and any other `info_panel()` under a dumbbell, a tick,
a hollow mark or a range. For each: move what a mark is onto the legend or
the axis labels, write the one sentence of what a reading may suggest over
the chart, give the user guide a section to link to, and remove the fold.
Page by page, each with its browser suite.

**M116 — Two ways to read a course's students in their other courses.** Found
2026-12-19 building DFW Rates' Who Struggles in Every Course.
`get_course_similar_students()` (Downstream, Course Dynamics) sets a course's
takers' DFW in their other courses beside non-takers of the same term, home
campus, high-school GPA band and time status, over a population chosen by
classification, reading the course wherever it was taught.
`get_dfw_other_course_gaps()` (DFW Rates) sets the same measure beside
students of the same term and GPA band (entering GPA for a continuing
student, attach_gpa_band()), over the page's attempts by teaching campus. On
every fall student the first ranks introductory courses first (ENGL 1120,
PSYC 1110, SPAN 1110: their non-takers are further along, which its cells
cannot see) and the second placement and support courses (ENGL 1110X, FYEX
1030, FYEX 1010). Either an entering-GPA cell and a teaching-campus grain go
into the similar-students cone and DFW Rates reads it, or the two stay apart
with their questions named; and `.course_pair_screen()` (Course Pairs) is a
third indirect standardization of the same shape. Since 2026-12-19 Course
Pairs also reads each course's students' usual in their other courses, from
its own pair cells (`.course_pair_usual()`): against similar students in the
same courses, course by course, which DFW Rates' reading (against every
attempt of the band, whatever the course) is not. A course whose students take
courses that many fail looks worse on DFW Rates' list than on Course Pairs'.
If the two are made one, the course-by-course reference is the one to keep.

**M113 — Each page shapes its own lines for `plot_rate_lines()`.** Open;
found 2026-12-18, adding Courses > Drops. A line per group beside a dotted
line for everyone is built the same way, under each page's own column names,
in `dfw_group_line_rows()` (DFW Rates, Course Formats), `prepare_drops_where_plot_data()`
(Drops), `prepare_holds_glance_plot_data()` (Holds) and the College page's
`college_line_*` readers: keep a group's terms over its floor, name the lines,
order them, add the reference line, set `everyone` and `term_label`. Drops
wrote its own because `dfw_group_line_rows()` reads `dfw_pct`, `n_dfw` and
`n_attempts` by name, so extending it would change its callers' columns.
*Done when:* one builder takes a series, the group column, the rate and its
`k` and `n` columns and the reference series, and each page calls it.

**M112 — Two "similar students" comparisons give a standard error that
leaves out the comparison group's own error.** Open; found 2026-12-17, writing
the statistics pages under `docs/methods`. Course Pairs and Harder Together
(`R/cones/course-pair-dfw.R`, `.course_pair_verdict()`) test a pair's gap
with `se = sqrt(e (1 - e) / n)`, where `e` is the expected DFW rate built from
the students who took the first course without the second. That treats `e` as
known. A cell is used when one such student exists (`filter(n_without > 0L)`),
so `e` can rest on a handful of students and the z of 3 the list needs is
reached more easily than the page's chance count assumes. Course Dynamics >
Against Non-Takers (`get_course_similar_students()`) has the same form, with a
floor of 5 non-takers a cell. Both are stated as lower bounds in
[statistics.md](docs/methods/statistics.md#matching). Reproduce: in
`.course_pair_verdict()`, compare `se` with the two-sample form
`sqrt(e (1 - e) / n + Σ n_c² r_c (1 - r_c) / m_c / n²)` for a listed pair with
small comparison cells. *Done when:* both use a standard error that counts
the comparison group's error (or a cell floor that makes it negligible), the
lists and their chance counts are rechecked on real data, and the methods page
says which.

### Testing and pipeline safety

**M123 — `build_high_waitlist_review()` has no caller.** Open; found
2026-12-26. The Dept Dashboard's High Waitlists section was its only reader
(`get_dashboard_enrollment_flags()`), and the page's waitlists are now This
Term's card, read off Regstats' list. The function is in `R/branches/enrl.R`,
a projection model-source file: an edit there rebuilds both bundles on deploy,
so it was left in place. Reproduce: `grep -rn build_high_waitlist_review R
server.R ui.R` finds its definition alone. *Done when:* it is removed in a
change that rebuilds the bundles anyway.

**M122 — A course's part of term, its term and its college are still shown
as codes in some lists.** Open; found 2026-12-26, mounting the College page's
term section on the Dept Dashboard. Fixed that day for the lists under the
cards and Worth a Look's ranked lists on the College page and the Dept
Dashboard (`registration_place_coldefs()`, `R/modules/registration-screens.R`):
the term is not a column (it heads the section), the college is a column only
under All colleges and is named, and the part of term reads Second half as
the Part of term box does. What is left:
- **The cards' course labels** carry the part-of-term code: "FYEX 1110 (EA,
  2H)" (`regstats_tab_highlights()`, `R/features/regstats.R`, which also tests
  the code `"1"` as a literal). So do the hovers on Worth a Look's charts.
- **Every other page's part-of-term column** is headed "PoT" and gives the
  code (`cedar_pot_coldef()`, `R/modules/ui-helpers.R`): Waitlists, Open
  Seats, Cancellations, Enrollment and Degree Explorer.
- **Term columns** give the code on Waitlists (from M44, 2026-12-31); the
  reconciliation suite matches those cells, so it changes with them.
Reproduce: Waitlists, any department, run; the column headed PoT.
*Done when:* `cedar_pot_coldef()` names the part of term from
`section_formats.csv` on every page that calls it, the cards and hovers do
the same, and every term column goes through `fmt_term()`.

**M121 — The changelog notice is switched off and still wired.** Open; found
2026-12-24 adding the navigation bar's What's new link. `server.R` holds a
modal that showed the changelog once a version (`CHANGELOG_MODAL_ENABLED <-
FALSE`, about forty lines), and `ui.R` still sends every session's
`cedar_last_seen_version` for it and registers `cedar_mark_changelog_version`.
The What's new link does that job without interrupting a reader, under its
own key (`cedar-changelog-seen`).
*Done when:* the modal, its input and its message handler are removed, or it
is switched back on by a decision.

**M120 — The report tour's steps for a page do not run with a change to that
page when it has another suite.** Open; found 2026-12-24 building the browser
selection (M88). `tests/e2e/reports-smoke.test.mjs` is one suite of 22 steps
over 15 pages, and for ten of them it holds most of what is checked (Dept
Trends' deferred charts, Enrollment, Regstats, Pathways' population, Course
Dynamics' Retention tab). `scripts/suite-reach.R` does not select a suite
that visits more than four pages, since a change to any page would run it,
and runs the tour whole only for a page no other suite reads (Headcount, Low
Enrollment, Open Seats, Cancellations) or when a helper reaches more than
twelve suites. So a change to `dept-trends.R` runs `gen-ed-grads`, which
reads one section of that page, and the tour's smoke scope, which has no Dept
Trends step. The whole tour takes about twelve minutes; its four focused
scopes (`dept-trends`, `roadblocks`, `retention`, `headcount`) are named by
hand in each step and are not page ids.
*Done when:* the tour is split into a suite a page (the steps are already
separate, sharing only their set-up), so that reach selects each like any
other suite; or each step names the page it reads and the runner runs the
steps of the changed pages.

**M119 — This Mac's R library is not the one `renv.lock` pins.** Open; found
2026-12-23 at the end-of-day gate. `Rscript --vanilla scripts/r-environment.R
check` stops with "R environment differs from renv.lock": fifteen packages,
each newer here than the lock except RcppParallel (bit, cli, cpp11, diffobj,
evaluate, jsonlite 2.0.0 against 1.9.0, pkgbuild, pkgload, ps, reactable 0.4.5
against 0.4.4, rlang, rprojroot, testthat 3.3.2 against 3.2.3, waldo). The lock
last changed on 2026-09-05. So the R suite run on the host, by every
`--changed` and every end-of-day gate, runs on other versions of testthat and
reactable than production's image has; the deploy's R gate runs in the
production image and is the one that holds the pinned set. `--changed` asks
for this check only when a toolchain file is in the diff (that day
`docker-compose.yml`, for one environment line), so the drift went unseen.
*Done when:* the host library is restored to the lock (the restore command of
`scripts/r-environment.R`, which reinstalls the fifteen), or the lock is moved
to the versions in use through a pull request whose checks build the image;
and the end-of-day gate runs the check every day, so the next drift is seen
the day it happens.

**M109 — The synthetic app can fail without a check saying so.** Open; found
2026-12-16 ([I137](docs/archive/issues-2026.md#i137--the-synthetic-app-cannot-build-at-a-glances-comparison-by-classification),
[I149](docs/archive/issues-2026.md#i149--a-loading-overlay-could-stay-up-over-a-page-that-had-finished)).
Two gaps. A start-up job that fails is written to the container's log
(`[preload] … failed: …`) and nothing reads it: the synthetic browser suite
passed with two failed jobs from 2026-12-12. And the daily deploy's step 4,
the synthetic suite, needs an image (`cedar-demo-runtime`) that had been
deleted to free disk: the step was skipped on 2026-12-14, the day the change
behind I149 was pushed, and the suite was not run again until 2026-12-16.
Where: `run-tests.sh` (the stage before
the browser suites), `scripts/dev.sh`,
[release-runbook.md](docs/developers/release-runbook.md#the-daily-deploy).
Done when a failed start-up job fails the run on either stack, and the
synthetic suite runs from the app's own image when its own is missing
(`CEDAR_DEV_IMAGE=cedar-cedar-shiny:latest bash scripts/dev.sh up` starts it
with no build, as the pull-request check does).

**M89 — Did Passing It First Help? measures its two groups at different
points.** Open; found 2026-12-02 listing what the two groups differed on for
At a Glance. `get_course_sequence_effect()` reads the first group's credits
and GPA entering the term they took the first course and the comparison
group's entering the term they took the later one (`covariate_terms`,
`R/cones/course-sequence-effect.R`). For a course taken in the first
semester, students who passed it first enter with almost no credits and the
rest with a semester's or more, so credits entering is the largest difference
between the groups by construction, and the gap matched on credits sets each
student who passed the first course beside students who took the later one
that early. The page and the card say where each group is read; neither says
the difference follows from it.
*Reproduce:* Course Dynamics, a first-semester course, Downstream > At a
Glance: the last card's first row under "Differed beforehand".
*Done when:* it is decided whether both groups are read entering the later
course, the term whose result is compared, and the cone, its matching and the
page follow the decision.

**M90 — A first letter is capitalised by hand in nine files.** Open; found
2026-12-02. `paste0(toupper(substr(x, 1, 1)), substring(x, 2))` is written in
`population-course-pressure.R`, `dfw-dashboard-view.R`,
`course-section-spread.R`, `holds-leaving-view.R`,
`enrollment-projection-plan.R`, `enrollment-projection-view.R`,
`retention-dashboard.R`, `degree-compiler-board.R` and `ui-helpers.R` (`cedar_balance_measure_label()`).
*Done when:* one helper in trunk does it (not in `R/trunk/utils.R`, which is
projection model source, unless a rebuild is planned; the two projection
files are model source too and change with one).

**M96 — A page's terms are chosen four ways.** Open; found 2026-12-09 moving
Against Non-Takers' terms onto one control (branch
`downstream/non-takers-settings`). The four: `cedar_section_scope_inputs()`'s
Term, a multi-select of `fall`, `spring`, `summer` and term codes shown as
raw values, on the six section pages; `cedar_rate_scope_inputs()`'s From
term, To term and Term type, one type at a time, on DFW Rates, Retention
(the Term type) and Gen Ed (the two terms); a Term types checkbox group
written by hand, which picks the term types a result shows, in
`later-course.R`, `course-topics.R`, `dept-trends.R` and `gen-ed.R`; and
`cedar_terms_input()`, the first one's values under a reader's labels
("Every Fall term", "Fall 2025"), on Against Non-Takers. The term types
themselves are typed as `c("fall", "spring", "summer")` in
`branches/dfw-scope.R`, `features/later-course.R`,
`features/course-topics.R`, `features/course-cohort-context.R`,
`features/gen-ed.R`, three modules (`gen-ed.R`, `concurrent-by-major.R`,
`dfw-rates.R`) and `trunk/filter.R`.
*Done when:* the section bar's Term takes its choices and labels from
`cedar_term_choices()`, the hand-written Term types groups come from one
builder, and the term types are one constant in `R/lists/`.

**M97 — A course level's label is typed by hand in eight files.** Open;
found 2026-12-09 labelling Against Non-Takers' course levels.
`c("Lower" = "lower", "Upper" = "upper", "Graduate" = "grad")` and its
variants ("Lower div", "Lower division", "lower-division") are written in
`dept-trends.R`, `observed-course-paths.R`, `pathways.R`,
`low-enrollment.R`, `features/low-enrollment.R`, `features/course-report.R`,
`features/dfw-dashboard-view.R` and `features/college-page.R`
(`COLLEGE_PAGE_COURSE_LEVELS`, 2026-12-13), most of them more than once; the section
bar's Level and Against Non-Takers show the values themselves.
*Done when:* one labelled constant beside `CEDAR_COURSE_LEVELS`
(`R/lists/institution_files.R`) serves each.

**M108 — Trends are still read for lines no page words.** Open. Until
2026-12-16 a chart's legend ended each line's name in its trend verdict
(`trend_legend_name()`, removed). The verdicts are still computed and carried
to the charts' rows, where nothing reads them: `direction` on the rows of
`plot_rate_lines()`'s callers (College's six topics, Retention's two sign
charts, Graduation's three groups, Holds > At a Glance, where the payload's
`glance$trend` exists for it alone), `later_course_trend()` and
`course_sequence_trend()` (each now read by its text preview and its tests
only), the same-course format gap's `trend`, the section-spread lines'
`direction`, Past 120 Credits' band `direction`, and the similar-students
panels' verdict (its fitted line is still drawn). The tables that give a
verdict (Holds > Term by Term, DFW Rates and Course Formats under their
line charts) and Retention's fitted line with its slope are unchanged. Left
in place so that restoring the legend words is one revert; decide once the
plain legends have been looked at. *Done when:* each of those trends is
either shown in the table behind its chart or no longer computed, and no
plot row carries a `direction` nothing reads.

**M107 — Any edit to `course_code_history.csv` makes every measure table stale.**
Open; found 2026-12-15 drafting the renumberings of I145. The measure tables
are stamped with `cedar_dims_fingerprint()`, a hash of the dimension tables,
and `build_cedar_dims()` holds each mapping file whole (`files[CEDAR_DIM_TABLES]`,
`course_code_history` among them). So a `proposed` row, which assigns nothing, or a
word changed in a `notes` or `evidence` cell changes the fingerprint: the app
refuses its saved measure tables at the next start and the deploy rebuilds all
three. Only confirmed rows decide a course id (`resolve_course_codes()`), and
the tables already check their course codes on their own
(`course_code_renames()`, each `*_is_current()`). The same holds for the
free-text columns of the other mapping files. It is why I145's draft rows
stayed out of the file until they were confirmed.
*Done when:* the fingerprint covers what decides a unit or an id (confirmed
rows, the deciding columns) and a proposed row or a note can be added without
a rebuild, with a test that a change to a deciding cell still changes it.

**M106 — A signed gap in points is formatted by hand in 22 files.**
Open; found 2026-12-15 adding Which Programs' "Against every program" column.
`sprintf("%+.1f", x)`, with or without " points" and with or without the
hyphen turned into a minus sign (`sub("^-", "−", ...)`), is written in
`features/holds-leaving-view.R` (`.holds_gap_figure()`),
`features/course-format-comparison-view.R`, `features/dept-courses-not-passed.R`,
`features/course-similar-students.R`, `features/downstream-glance.R`,
`features/course-report.R`, `features/retention-dashboard.R`,
`features/dfw-dashboard.R`, `features/later-course.R`,
`features/credits-past-degree.R`, `features/holds-leaving.R` and
`modules/graduation-group-now.R`, among others (`grep -rl 'sprintf("%+.1f' R`
lists them). Some show a hyphen for a
negative gap and some a minus sign, so the same kind of figure reads two ways
across pages. AGENTS.md says a signed number is formatted in R and passed as
text; it does not say by which function.
The formatter exists since 2026-12-15: `fmt_points()`
(`R/trunk/display-format.R`), which the one-figure cards
(`gap_takeaway()`) and Holds (`.holds_gap_figure()`) read. The other files
still write their own.
*Done when:* `fmt_points()` serves each, and the pages agree.

**M105 — Graduation matches a degree plan's course codes to courses without
resolving renames.** Open; found 2026-12-15 adding What They Took's degree-plan
bars. Two readers set what students took against the courses their degree plan
names, by the plan's own code: `graduation_standing_job()`
(`R/modules/graduation.R`), which passes
`degree_program_plan_courses(tables$boards)` to `get_credit_standing()` with
no `course_codes`, and `get_exit_requirement_progress()`
(`R/cones/exit-requirements.R`). On the loaded tables `subject_course` is the
course id, so a plan that still names the old side of a confirmed rename in
`course_code_history.csv` would match no attempt, and the course would read as not
named or not taken. Nothing is wrong today: of the 381 course codes the plans
name, none is the old side of a confirmed rename (58 are the new side, which
is the course id). It becomes wrong the day a plan-named course is renumbered
and the plan is not re-read. `degree_program_plan_courses()` already takes
`course_codes` and resolves through `course_code_ids()`, as
`degree_plan_course_marks()` does for Dept Trends and Pathways; the Graduation
page's tables (`GRADUATION_TABLES`) hold no course-code table to give it.
*Done when:* the Graduation page passes `cedar_course_codes` to both readers
(a `global.R` change, so the synthetic demo suite runs with it), and a fixture
plan naming a renamed course's old code is matched.

**M103 — Charts behind a switch elsewhere may still change scale with it.**
Open; found 2026-12-14 giving Holds' grades and Term by Term charts one scale
(the rule: [one scale across a switch](docs/developers/shiny-modules.md#one-scale-across-a-switch)).
These pages redraw a chart from a radio switch without a rerun, and none
passes a shared range: Retention's stage headline (`stage_entry`,
`stage_started`), summer pace (`pace_started`, `pace_step`,
`pace_summer_year`) and bands (`band_by`); Retention's entering classes
(`entry`); Coming Back group by group (`by`); Course Formats' rate chart
(`cf_axis`); Concurrent Courses by Major and the instructor gap
(`term_type`); Pathways' tenure chart (`mc_tenure_arrival`). Each needs
looking at: a switch between two measures (Graduation's count or share) is
two charts and is exempt, and a table behind a switch has no scale.
*Done when:* each chart above takes its range from every choice's values
(`shared_axis_range()`), or its line here says why it is exempt.

**M102 — Some test declarations spell a student's level the way the class
list codes it.** Open; found 2026-12-13 running the College page on the
demo, whose Majors chart drew "UG" beside "Undergraduate". Academic Studies
names a level ("Undergraduate", "Graduate/GASM") and the class list codes it
("UG", "GR"); every declaration in `cedar_programs` carries the name. Two
scenario blocks of program rows in `designed_test_data.R` (the SPAN and BS
rows that set `student_level = "UG"`) and the demo's "Undeclared" rows
(`dev/demo-data.R`, which copy the class list's `student_level` into a
declaration) carry the code, so on the demo Headcount and the College page
count one level as two. Production cannot show it.
*Done when:* every fixture and demo declaration names its level as Academic
Studies does, the pinned counts are updated with it, and `test-demo-data.R`
fails on a declaration whose level is a class-list code.

**M101 — Open Seats names delivery codes itself, and calls hybrid
face-to-face.** Open; found 2026-12-12 building Bird's Eye > Course Formats.
`normalize_inst_method()` (`R/cones/seatfinder.R`) writes its own grouping of
`cedar_sections$delivery_method`: `ENH`, `HYB` and `"0"` become `f2f`, every
other code is kept as written. The codes are institution codes in platform
code, a hybrid section is counted with the in-person ones, and a section with
no method recorded is left blank where Course Formats reads it as in person.
A section's format now has one home: `attach_section_format()`
(`R/branches/section-formats.R`) over the institution's `section_formats.csv`.
`compress_aop_pairs()` (`R/branches/enrl.R`) also tests
`delivery_method == "MOPS"` by name.
*Done when:* Open Seats groups delivery through `attach_section_format()`, or
its page says why its grouping differs; and the managed-online test reads a
name from the institution's files.

**M100 — Two sections of Retention disagree on whether the first entering
class can be read.** Open; found 2026-12-12 checking Summer and Staying on
Pace (I141). Still Here, and Moving Forward? reads the class that entered in
the class lists' first term: the record calls those students first-time that
term, so their running total is taken as whole (`trusted`,
`R/cones/entering-class-retention.R`). Summer and Staying on Pace reads the
same class through `timeline_valid` alone (`get_summer_after_spring()`),
which is FALSE for it, so that class has no bar and its students are counted
as not readable.
*Done when:* the spring's students carry the same exception into
`get_summer_after_spring()`, or the page says why the two differ.

**M99 — A status word in a table is drawn as a pill four ways.** Open; found
2026-12-11 fixing Regstats' pills for dark mode (M58). `cedar_tone_pill()`
(`R/modules/ui-helpers.R`, `.tone-pill`) draws Regstats' Tier, Status and
late-drop marks from the alert tokens. Three others draw their own:
`priority_badge()` in `server.R` (the Low Enrollment review's Priority) and
Open Seats' Likely (`R/modules/seatfinder.R`), each an inline style built
from the same tokens; and Projections' `.projection-axis--*` and
`.projection-flag--warn` in `www/cedar-custom.css`, whose colours are hex
values in the rule, so they keep a light surface in the dark.
*Done when:* each is `cedar_tone_pill()`, or a class that reads the same
tokens where its shape differs.

**M91 — The minor declaration types are written by hand beside their
constant.** Open; found 2026-12-02 reading minors for what a major still has
to pass. `HEADCOUNT_MINOR_TYPES` (`R/branches/headcount.R`) names the two
declaration types that are a minor, and `get_coursework_to_degree()` reads
it. `c("First Minor", "Second Minor")` is also typed out in
`R/features/dept-dashboard.R`, `R/trunk/utils.R` (projection model source) and
the transform.
*Done when:* each reads the constant, which moves to `R/lists/` since a
feature and a cone read it as well as its branch.

**M92 — Degree Explorer's Liberal Arts map leaves out the students
Pathways counts with it.** Open; found 2026-12-05, when the Liberal Arts and
Integrative Studies reading's question about it left Catalog Issues (it is
CEDAR's question, not the catalog's). `program_code_history.csv` confirms LIBA →
LAIS (and FLIB → FLAI) as one renamed program, so Pathways lists the two as
one, but the compiled board's catalog row (`degree_reading_catalogs.csv`)
carries only `BA-LAIS-US|BA-FLAI-US`, and its note says students declared
under LIBA are not on the map.
*Done when:* it is decided whether students still declared under LIBA or
FLIB are planned on the 2026–2027 Liberal Arts and Integrative Studies map or
on the catalog they entered under, and the catalog row (or a second board)
follows the decision.

**M57 — The fixture's major codes carry the degree.** The shared fixture's
program and degree rows put a made-up, degree-specific code in `major_code`
(`HIST-BA`, `HIST-MA`, `MATH-BS`). Real data keeps the two apart (see
[major code and program code](docs/developers/data-model.md#major-code-and-program-code-what-a-program-is)):
`major_code` is the field, one code across degrees (`HIST` for the B.A., M.A.
and Ph.D.), and the degree program is `program_code` (`BA-HIST-AS`,
`MA-HIST`). A pre-major has its own major code (History's is `FHIS`); the
fixture gives History's pre-majors the major's (`HIST-BA`, `is_pre_major =
TRUE`). Because the tests read UNM's `programs.csv`, keyed on major codes, no
fixture code has a row there: a Dept Trends build on the fixture finds no
degrees, and Pathways and Headcount label the fixture's codes "[no
programs.csv row] (HIST-BA)". Tests that rest on the made-up codes: "two
programs sharing a name are two populations" (`test-population.R`) and the
Headcount test of the same name (44 `HIST-BA` / 2 `HIST-MA`, really one
program at two degrees), the dept-report degree counts by `HIST-BA`, and
`HIST_CODES` / `HC_HISTORY_CODES`.

*Plan:* move the fixture's `major_code` to UNM's major codes (`HIST`, `FHIS`
for History's pre-majors, `MATH`, `ANTH`, `BADM`, `PSY`; a concentration has
none, as in the export) and put the degree program in `program_code`
(`BA-HIST-AS`, `MA-HIST`); re-pin each B.A./M.A. count that changes, checking
each one; move the same-name-programs tests to a pair UNM really has (PSY and
XPSY, or ARCH and ARCT); keep the rename tests on a scenario
`program_successions` table. Update the header's pinned counts in the same
change. **Deferred (user, 2026-11-16)** until #311–#313 are merged and
checked in the browser. *Done when:* the fixture's programs and degrees use
codes `programs.csv` has, every test reads them through it, and a Dept Trends
degree count is pinned on it.

**M7 — Untested analytical code.** No direct tests for
`R/branches/credit-hours.R`; thin coverage for `R/cones/course-neighbors.R` and
`R/branches/degrees.R`; no render-path test for Course Dynamics wiring.
*Done when:* each has focused tests on the designed fixture.

**M8 — Pipeline failures that could break production updates.** *Done when:*
class-list key type drift, waitlist preservation, and parse-step failures each
have a regression test.

**M40 — The scenario program fixtures cannot build a student-term table with
their programs.** `cedar_programs_mc` (MC02) and `cedar_programs_hp2` (HP02)
lack `source_college_code`, `source_college` and `sem_gpa`, which
`build_student_terms()` requires of a programs table, so `setup.R` builds
`test_student_terms_mc` with `programs = NULL` (its majors come from the class
list's `major_code`) and HP02 has no student-term table at all. A cone that
joins `cedar_student_terms` to a class list by major (`get_major_course_units()`,
2026-11-10) tests on ST01, RW01 and MC02 instead; HP02's pre-nursing
population, the richer out-of-unit scenario, is unreachable. *Done when:* the
two fixtures carry the builder's required columns and `setup.R` builds
`test_student_terms_hp2` and `test_student_terms_mc` over them, with the
fixture header's expected values checked.

**M84 — Production needs a cleanup.** Open; found 2026-11-30, looked at again
2026-12-31. The disk is 84% used (4.0 GB of 25 GB free), and below 2 GB free a
deploy prunes every image no container is using, mrgather's included. Still on
the server:
- `/root/mrgather.pre-checkout-20261129` (50 MB): the hand-copied mrgather,
  with its own copy of mrgather's `.env`. Nothing needs it.
- Three empty Docker volumes no container uses: `mrgather_shared-data`,
  `mrgather_puppeteer_cache` and `shiny_shared-data`.
- 1.6 GB of Docker build cache, about 0.4 GB of it reclaimable.
- `/root/.warp` (2.3 GB) and `/root/.vscode-server` (317 MB), tool caches; with
  `/root/shiny` and `/root/shiny.backup` (99 MB), whose use is not recorded.
- `/root` is itself a git work tree, so `git` in any folder under it that is
  not a checkout answers for that repository.
- 485 refresh logs in `/var/log` since 2026-03-09, never rotated.
Done since: the crontab is one line (2026-12-12, I133).
*Done when:* each item is removed, rotated, or kept with its reason written in
`droplet-installation.md`.

### Architecture rules (`AGENTS.md`)

**M11 — Silent fallbacks.** `test-architecture.R` counts every
`error = function(e)` handler that hands back a value without showing,
re-raising, warning, logging or propagating the error. None is left in the
cones, branches, features or data pipeline (2026-10-16). On 2026-12-31 the
allowances total 24 in 7 files, 33 when the count began. *Done when:* the
allowance list is empty; only the sanctioned kinds remain (a module error shown
with `showNotification()` or `handle_error()`; a degenerate statistic returning
`NA`; a logged failure in the logging layer itself).

**M30 — Regstats restates its default thresholds.** `R/features/regstats.R`
writes the default threshold list twice (`get_dashboard_regstats_thresholds()`
and the run path), and when `cedar_regstats_thresholds` is missing it prints a
WARNING and runs on that copy instead of stopping. Only the chronic fill rate
reads a shared value (`CEDAR_NEAR_FULL_FILL`). The projection model had the
same pattern (47 `opt$x %||% literal` sites); it now reads every default from
`enrollment_projection_defaults()` through `projection_option()`. *Done when:*
Regstats' defaults live once and a missing configuration stops loudly.

**M13 — Business logic in modules.** Lines with `group_by()` or `summarize()`
on 2026-12-31: `R/modules/pathways.R` 33, `R/modules/cancellations.R` 10,
`R/modules/gen-ed.R` 2. *Done when:* each calculation lives in the cone or
branch that owns the question.

**M14 — Inline surfaces in `server.R`.** 5,590 lines on 2026-12-31. The pages
still written in it are Course Dynamics (`cr_`), the Dept Dashboard
(`dashboard_`), Enrollment (`enrl_`) and Admin's mappings (`mapping_`). *Done
when:* each is a module (templates: `R/modules/headcount.R`,
`R/modules/dept-trends.R`), with logic in branches, cones and features.

**M15 — `ggplot` charts.** Three remain: `R/cones/pathway.R`,
`R/cones/population-trend.R` and `R/modules/cancellations.R`. *Done when:* each
is native `plot_ly()`.

**M16 — Oversized files.** Cones over the 500-line budget on 2026-12-31 include
`pathway.R` 951, `major-course-units.R` 693, `course-demographics.R` 692 and
`stopout.R` 563. The longest files: `server.R` 5,590 (M14),
`R/modules/pathways.R` 3,965, `R/branches/enrl.R` 3,226 (projection model
source) and `R/features/enrollment-projection-view.R` 2,987, which is off the
model-source list, as any file split from it must be. *Done when:* each is
split by sub-question or its repeated code extracted, alongside other work on
the file.

### Interface consistency

**M17 — Inline styles.** `test-architecture.R` counts `style =` given a fixed
string: 55 in 7 files on 2026-12-31, 102 in 10 on 2026-11-26. A style built
from a value (a bar's width) is not counted. *Done when:* each is a shared
helper or a CSS class, one tab at a time.

**M18 — Bare headings.** `test-architecture.R` allows 17 `h3()`–`h6()` in 7
files on 2026-12-31, 37 on 2026-11-26. *Done when:* each is `subtab_header()`,
`dashboard_section()`, `dashboard_subsection()` or `section_heading()` with its
one-sentence description.

**M19 — Pathways heatmap legibility.** Long course labels and dense
course-to-major views. *Done when:* labels are readable at the default size.

**M29 — Count and rate columns are formatted per tab.** The rule is whole
counts with separators, rates at one decimal and an em dash for unknown
(AGENTS.md, Numeric precision). `cedar_count_coldef()` and
`cedar_percent_coldef()` (`R/modules/ui-helpers.R`) now carry it, and Degree
Explorer and the projections percent columns use them. Projections' count
columns, Regstats' fill bar (whole percents, hard-coded hex colors and inline
styles in `fill_bar()`) and the other tabs' tables still format their own. The
projections browser suite parses some count cells with `parseFloat`, which
breaks on a thousands separator. Seen 2026-11-14: Open Seats prints DFW % at
two decimals (31.76), and the Dept Dashboard's credit-hour shifts print
`-12%` beside `-18.3%`. *Done when:* every count and rate column uses
the shared definitions, and the browser checks read the number, not the text.

**M43 — Method text leads the page instead of the finding.** The pattern is
settled ([explaining a section](docs/developers/shiny-modules.md#explaining-a-section))
and most pages follow it. What is left is held by the open-blue-box count in
`test-architecture.R`: 13 boxes in 5 files on 2026-12-31, 38 in 10 on
2026-11-14. *Done when:* the count is zero: every section is title, one plain
sentence, the method behind its link, then the result, and an open box appears
only for a caveat that changes the reading.

**M45 — Per-term charts do not all use the Term types control.** The
pattern (PRs #273–#289): a "Term types" checkbox group, Fall and Spring ticked
by default and Summer opt-in, under the section's heading and sentence, above
the chart it governs. Gen Ed, Course Cohort, Topics, Later Course, Dept
Trends > Courses Taken and Course Dynamics > Passing use it; Gen Ed places it in
the top filter stripe instead of in the section. The exceptions: Course
Dynamics > Overview has an All / Fall / Spring / Summer radio; Rollcall draws
Fall and Spring side by side; Dept Trends' Headcount, Credit Hours and
Enrollment have no control and put every term, summers included, on one
axis, so the bars saw-tooth and a summer reads as a collapse (Credit Hours'
College Comparison index falls from about 100 to near 0 every summer). Dept
Trends' charts are stored in its cache, so that change bumps
`cedar_dept_cache_version`. *Done when:* every per-term chart uses the Term
types control, defaulting to Fall and Spring, placed in its section.

**M46 — Raw column names reach the reader.** Dept Trends' headcount charts
label their axes `term` and `student_count` (`R/branches/headcount.R`, every
`plot_ly(x = ~term, y = ~student_count)` without axis titles; fixed
2026-11-14), Credit Hours' charts `term`, "Academic Period" and lowercase
level legends (`grad`, `lower`, `upper`); Explore > Enrollment's Group by
shows `subject_course` and `term`. *Done when:* every
axis title and choice label is a word a dean would use.

**M47 — Filter bars disagree.** Most are fixed: one builder makes the section
pages' bars (`cedar_section_scope_inputs()`), and Headcount's "Select Campus"
labels are gone. Left: Pathways spells the campus as `cedar_programs` does
("Albuquerque/Main") where the rest say ABQ (M23); empty states do not follow
one pattern; and at 1,024 pixels wide the section pages' bar does not wrap, so
the page scrolls sideways (measured 2026-11-26). *Done when:* campus values and
empty states follow one pattern, and the bar wraps on a narrow window.

**M50 — Two branch units are named for something they do not teach.** In
`units.csv`, MAS is "Medical Administrative Specialist" and STIN "STEM
Integration", but every MAS section in the data (from Fall 2018) is massage therapy at
UNM-Taos (Massage Therapy I, Deep Tissue Techniques, Cranial Sacral) and every
STIN section structural integration, the courses MASS and SHIN renumbered in
Fall 2026. The names were proposed from the codes on 2026-10-04. A page that
names the unit (Dept Trends, Courses Taken's teaching units) shows the wrong
discipline. *Done when:* each AD unit's name is checked against the titles it
taught, MAS and STIN first.

**M51 — A course at 90% census fill is badged "Full now".** The badges **Full
now** and **Chronically full** are given at the near-full rate
(`CEDAR_NEAR_FULL_FILL`, 90%), so a course at 91% shows the same badge as one
turning students away. CEDAR calls 90% near full; full is `CEDAR_FULL_FILL`,
98% of seats on the first day. The Regstats page this was found on is gone;
the badges are now on College and the Dept Dashboard
(`R/modules/registration-screens.R`), whose guide already says near full.
*Done when:* the badges say near full, and a full badge, if kept, is judged at
`CEDAR_FULL_FILL` on the first day.

**M58 — Colours written into R code do not follow dark mode.** Dark mode
(2026-11-19) changes the CSS tokens, the table theme and each plotly figure's
background, text and grid; a colour an R function writes itself stays as it
was drawn for a white page. The nine inline `style =` colours first listed
here (Regstats' bar track and label, Dept Trends' degree table text, Pathways'
warning line) are gone. Trace colours chosen for a white page (a near-black
line or label) and the sparkline strokes in `R/modules/ui-helpers.R` are not
checked.
*Reproduce:* switch to dark mode and open a page whose file is still counted
below. *Done when:* each is a CSS class reading a token, and a dark
screenshot of each page shows no light-mode colour. *Held since 2026-11-26*
by `tests/testthat/test-architecture.R` ("colours written into R code do not
grow"): every hex value written outside `R/trunk/utils.R`, where the palette
is, counts, and each file's count is an allowance that may only go down. 89
in 17 files on 2026-12-11 and 75 in 17 on 2026-12-31; `pathways.R`, the
`cancellations.R` module and `retention.R` hold the most.
*Regstats done 2026-12-11* (29 values, the largest count): the Tier pills,
Saturation's Status pills and the shading of an SDs cell were light-page
colours, and in the dark the shaded cell kept the table's light text on a
light surface, so its number could not be read. Each pill is now
`cedar_tone_pill()` (`.tone-pill`, an alert surface under its readable text),
the shading is an alert surface token, and the fill bars read the brand
tokens they already matched. Found looking at the page in the dark, and
fixed with it: the rise or fall beside a sparkline was a red at 3.2:1 on a
dark row and is a text token (`.trend-chip`); and the rows-per-page list
under every table was white under light text, reactable's own colour for a
select, which `cedar_tbl_theme` now sets (`selectStyle`).

**M59 — Each cache-warming script copies global.R's load sequence.**
`scripts/warm-dept-dashboard-cache.R`, `warm-dept-trends-cache.R` and
`warm-cas-dept-profiles.R` each repeat global.R's steps by hand: read the
tables, trim to `cedar_min_term`, `thin_class_list()`,
`attach_default_units()`, `build_cedar_courses()` / `attach_course_ids()`,
`cedar_report_edges()`. A step added to global.R and not to a script makes
the script save caches the app never asks for, or stop (I69, where the
measure tables were the missing step; I69's fix shares only the measure
tables and the cache hashes). *Done when:* one function loads the tables as
the app holds them, global.R and every warm script call it, and
`scripts/cedar-repl.R` does too where its trimming allows.

**M60 — Two cones standardize a group to its comparison's rates by hand.**
`get_course_similar_students()` (cells of term, home campus, high-school GPA
band and time status) and `.sequence_band_comparison()` in
`course-sequence-effect.R` (high-school GPA bands) each compute "the rate the
first group would have had at the second group's rate in each cell", with
their own guards and their own standard errors. Prepared for It therefore
matches on one thing where Against Non-Takers matches on four, and has no
check of its matching (the ACT comparison Against Non-Takers runs). *Done
when:* one branch function standardizes a group to another over named cells
and returns the covered count, the expected value and its error; both cones
call it; and Prepared for It reads the same cells and the same alike check.
*Progress (2026-12-04):* Prepared for It reads `standardize_rate()` through
`comparison_closeness()` (`branches/comparison.R`), matched step by step on
high-school GPA, credits already taken, Pell and first-generation status and
ACT, with how far apart each measure still is at each step; Against
Non-Takers still standardizes by hand, with its own errors.

**M61 — Three readers of `student_population` each match its labels.**
`student_term_entry_type()` and `classify_origin()` (`population.R`),
`.recode_population()` (`population-trend.R`) and the Pathways module
(`pathways.R`, a `grepl("transfer", ...)`) each carry their own patterns for
Banner's labels. *Done when:* one branch function recodes the label, the
labels it reads are an institution file, and the others call it.

**M65 — The list of MyReports reports is kept in three places.** Until
2026-11-22 a report's code, file signature or stage was typed in about a
dozen: `report_specs` inside `parse-data.R`, five spots in
`update-data.sh` (the argument pattern, the default, the file globs, the
stage map and a literal `5` for "every report"), `restart-cedar.sh` (which
had never accepted `aa`), three help texts and two lists in mrgather. Adding
the Student Holds report reduced that to three: `R/data-parsers/report-specs.R`
for the parser, `scripts/report-registry.sh` for the shell scripts, and
`REPORT_HANDLERS` in mrgather. The first two are held to each other by
`test-data-update-pipeline.R`; mrgather is a separate repository
(`cedar-collective/mrgather`), and nothing checks its list but its own
refusal of a code it does not have. *Done when:* one file is the list and the
others are generated from it or read it, mrgather's included (ROADMAP:
production's mrgather as a checkout of its repository).

**M85 — The degree report's name for a bachelor's degree is written in
three places.** Open; found 2026-11-30 writing `get_degree_credits()`. (M84 is
production's cleanup, in pull request #460.)
`"Baccalaureate Degree"` is the default of `screen_program_award_ratio()`
(`R/branches/data-anomalies.R`), `get_gen_ed_grad_profile()` matches
`"Baccalaureate|Associate"` by pattern (`R/cones/gen-ed-grads.R`), and the new
cone names it `DEGREE_CREDITS_AWARD_CATEGORY`. It is the source report's
vocabulary, as a student level's source spelling is, and the levels have a
file (`institution/<id>/student_levels.csv`) where the award categories have
none. The fixture spells it two ways as well: the designed degree rows say
`"Baccalaureate"` and GG01's say `"Baccalaureate Degree"`
(`designed_test_data.R`), so a reader that matches the report's label exactly
counts only part of the synthetic institution's graduates, and Graduation >
Past 120 Credits shows few or none there. *Done when:* the award categories
and the level each belongs to are read from one institution file, the three
readers name a level, not a string, and the fixture's rows carry the report's
label.

**M82 — The compiled Liberal Arts and Integrative Studies board has no
shared-rules profile, so it shows no Gen Ed cards.** Open; found 2026-11-27
giving the compiled boards profiles (I97). A profile names exactly one college
rule set matching the program's college (`read_shared_requirement_bundle()`),
and the 2026–2027 rules have none for University College, which awards the
B.A. in LAIS (`BA-LAIS-US`). So its 60 open credits read as electives, and its
reading may name no Gen Ed pools. *Done when:* the edition's rules hold a
University College set (its requirements, or a captured page saying it has
none), and the board has a profile.

**M81 — A choice whose every option is in one Gen Ed area still leaves that
area's card.** Open; found 2026-11-27 checking the compiled Civil Engineering
board (I97). Its choice of ECON 2110 or ECON 2120 meets Area IV whichever the
student takes, but an open choice never counts toward an area
(`degree_shared_coverage()`), so the board also plans a Social and Behavioral
Sciences card. Its 6 open credits then cannot hold all four remaining areas
(IV, Humanities, Second Language, Arts and Design), and the page says 6 Gen Ed
credits could not fit. The same holds for the hand-built Business board's
PSYC/SOCI choice. *Done when:* a choice whose options all belong to one area,
each with the area's credits, counts toward it once, and a choice with any
option outside the area still only says it may meet it.

**M80 — Retention follows an entering class in two sections that each choose
their own students.** Open; found 2026-11-26 folding the First Year page into
Retention (branch `retention/fold-first-year`). "Each Entering Class, Semester
by Semester" (`R/modules/retention-entering-classes.R`) and "Still Here, and
Moving Forward?" (`R/modules/retention-dashboard.R`) both read
`get_entering_class_retention()`, and now sit one after the other. The first
has **Entering students** (first-time; first-time, full-time; new transfer;
everyone new), reads fall or spring classes by the page's term type, and
follows four semesters. The second has **Students who started as**
(first-time; transfer by credits brought), reads fall classes only, and
follows eight. For a first-time fall class the 3rd and 5th semesters of the
first are the start of the second and third years of the second: the same
share, drawn twice (the browser suite holds that the two agree). *Not merged
in the fold* because one control cannot serve both as they stand: the pace
split has no meaning for "everyone new", needs the credits a transfer student
brought, and is built for fall classes. *Done when:* one choice of who a class
holds drives both, with the pace section saying plainly which choices it
cannot split by pace, or the first section's lines become the totals of the
second's bars in one figure.

**M77 — Nothing says a change touches projection model source until the
deploy takes an hour.** Open; the first half of *Done when* is done
(2026-11-26, branch `test/model-source-warning`):
`scripts/projection-model-source.sh` reads the list from the function's own
text (`test-ci.R` holds that the two are one list), `./run-tests.sh --changed`
marks a listed file and says what the deploy will do, and the pull-request
checks carry it as the name of a check, `Deploy: rebuilds both projection
bundles (about 45 minutes)` or `Deploy: no projection rebuild`, which never
fails. What is left is the second half: `utils.R` is still on the list whole.
`enrollment_projection_model_source_files()`
(`R/features/enrollment-projections.R`) lists 22 files, and an edit to any of
them, a comment included, makes the next deploy rebuild both projection
bundles, about 20 minutes each, inside a deploy step that is stopped at 60
(I6 is what a rebuild stopped there leaves behind). `R/trunk/utils.R` is on
the list, and it is also where a general helper goes by habit. On 2026-11-25,
#405 added `cedar_compile_server()` and `cedar_server_to_run()` there. No
projection reads either, nothing in the pull request or its checks said what
the file was, and the deploy of #404 to #407 spent 45 minutes in "Deploy
over SSH", 43 of them rebuilding the two bundles ("model source changed:
R/trunk/utils.R"), where a deploy that rebuilds nothing takes about six. M62 had met the
same thing on 2026-11-22 and put `fmt_count()` in `display-format.R` for that
reason: the lesson was written in that entry and stood in nobody's way.
Moving the two functions out now would be one more edit to the file and one
more rebuild, so they stay. *Done when:* `./run-tests.sh --changed` and the
pull-request check say when a diff touches a file on the list and what the
deploy will then do, reading the list from the function itself; and what
projections read of `utils.R` is a file of its own, or the list is of
functions and not of files, so that a helper beside them costs nothing.

**M76 — A page's student scope (level that term, home campus) is written out
in five more places.** `scope_student_terms()` (`R/branches/student-terms.R`,
added 2026-11-25 for M67) is the enrolled student-terms of a level and a home
campus, and the Retention page's two course sections read through it. The
same filters are still written inline, each with its own handling of
`enrolled`, of a missing level and of the order they apply in:
`get_credit_ceiling_crossings()` (`R/cones/credit-ceiling.R`),
`get_course_cohort_effect()` (`R/cones/course-cohort-effect.R`, home campus
with a classification), `course_cohort_gen_ed_candidates()` and
`course_cohort_context_defaults()` (`R/features/course-cohort-context.R`),
`entering_students()` (`R/branches/retention-context.R`, the level on the
enrolled rows and the campus on the entering term) and
`retention_scope_facts()` (`R/features/retention-dashboard.R`, which also
counts the rows at another level). M67 was one such copy missing. Found
2026-11-25 looking for a helper before writing one; none was changed. *Done
when:* each reads through `scope_student_terms()`, or its header says why its
scope differs. On 2026-11-26 the count taken for a ratchet found the same two
filters in four more cones: `R/cones/exit-credits.R` (4 lines, in
`.exit_later_return()` and `get_exit_credits()`), `return-rates.R` (2),
`summer-finishers.R` (2) and `course-similar-students.R` (1). *Held since
2026-11-26* by `tests/testthat/test-architecture.R` ("a student scope written
by hand does not grow"): a line in a branch, a cone or a feature that tests
`student_level` or `student_campus` against an option counts, 24 lines in 12
files, each file's count an allowance that may only go down. Six of the 24,
in `R/branches/population.R`, `headcount.R` and `major-change-detection.R`,
scope declarations (`cedar_programs`, which carries the same two columns) and
stay, said beside their allowances. *Progress 2026-11-30* (branch
`graduation/crossings`): the Graduation page's three cones read through it,
`get_credit_crossings()` (`R/cones/credit-crossings.R`, the generalised
ceiling cone), `get_exit_credits()` and `get_summer_finishers()`, with the
college scope `scope_student_terms()` gained for that page's College box. 14
lines in 9 files remained; 11 in 8 on 2026-12-31.

**M87 — A line with no trend reads the same whether it holds steady or
swings, on every page but Holds.** Open. `compute_rate_trend()` gives one
direction, "steady", to every line whose slope is within its error: a line
whose terms stay within a point of it, and one whose terms sit fifteen points
from it. Charts word it "no clear trend" (`CEDAR_TREND_WORDS`), which claims
neither. DFW Rates and, until 2026-12-01, the trend table on Holds > Holds and
Leaving > Term by Term worded it "Steady" (`DFW_DIRECTION_LABELS`), and a
reader took the Holds one for a flat line while the chart beside it moved 30
points between terms. `trend_verdict()` (`R/lists/trend_words.R`) now splits
the direction by `resid_sd`, how far the terms typically sit from the fitted
line: "steady" within `CEDAR_TREND_SWING_POINTS` (5), "up and down" beyond.
Holds reads it, in its trend table. Since 2026-12-16 no chart words a trend
(legend names and panel titles are the line's name alone), so what is left
is the tables and sentences: Retention's sparkline titles and its sentence
over How Often Students Come Back ("no clear trend"), and DFW Rates' and
Course Formats' direction label ("Steady"; its `swings` is another test, a
course against courses in general). The split sits beside the helper and not in it because
`R/trunk/utils.R` is projection model source: an edit there rebuilds both
bundles at deploy.
*Done when:* every page that names a trend reads `trend_verdict()`, or
`compute_rate_trend()` returns the split itself in a change that already
rebuilds the bundles; no page says "Steady" for a line whose scatter it has
not read; and a three-term line's scatter is read (`resid_sd` is NA under four
terms, so such a line stays "no clear trend").

**M86 — Staging the readings at start holds every page for up to half a
minute.** Open, and smaller since 2026-12-01: the staging is the last job of
the start-up queue (`catalog_review_preload_jobs()`,
`catalog_normalization_staging_job()`). Since 2026-12-05 no page waits for
it: Draft interpretations, the tab it was built for, was retired. It stays
because production's store gets its staged readings only from it
(`scripts/sync-catalog-store.sh` copies packets and captured pages, not
proposals), and a map's draft or reviewed label is read from the store. What
is left: the job is one piece, so a click made while it runs waits for it,
as for any long job in the queue. Most of it is `load_catalog_normalization_program()`
(`R/features/catalog-normalization.R`) writing each of the store's packets
back out as JSON to hash it: 20 of the 28 seconds for 21 packets, and it
grows with every program read. The manifest already holds a hash of the
packet's file (`packet_sha256`), which the same function checks first.
*Done when:* staging after a restart does not hold another session for more
than a few seconds: one packet a job, so a click is answered between two, or
a packet whose file matches its manifest is not serialised again to be
believed.

**M75 — The first session of a process starts about 2 seconds slower than
later ones, and it is not compilation.** The shared result it traced to is
built ahead since 2026-11-26; open for the slow later session. On fresh starts of the
development container (2026-11-25, `tests/e2e/fresh-start.test.mjs`, home
page, from opening the page to the end of the session's first busy-to-idle
cycle), the first session took 6.1 and 6.5 seconds with the server function
compiled at start, and 6.1 to 7.6 before; sessions three to six took 4.2 to
5.0, apart from the one below. Its server begins 0.2 to 0.4 seconds after the
connection, like any other, so the time is inside the session's own start.
Compiling every function in the global environment at start (33 seconds
against 6.3) left it at 5.9, so it is not R compiling CEDAR's functions. Not
traced: what a process does once on its first session (Shiny's own first
read of `server.R`, files read on first use, the first render of the home
page) is where to look, by profiling the server function on a new process
(`Rprof()` started before it and stopped in `session$onFlushed()`), first
session against second. Seen beside it and also not traced:
about one later session in four takes 1.2 to 1.6 seconds longer than its
neighbours (5.6 to 6.2 against 4.2 to 4.5), most often the fourth. It is not
garbage collection either: with `gcinfo(TRUE)` on, no full collection fell
inside any of seven sessions' starts (the first at 6.7 seconds, the fourth at
5.7), and each start saw one level-1 collection at most. Production's morning restart
is followed by a request that fetches the page and opens no session, so the
first reader of the day is this first session. **Traced 2026-11-25**, by the
profile this entry asked for
([a session's start](docs/developers/performance-monitoring.md#a-sessions-start)):
three sessions in turn on a new process of the development container, the
build-ahead finished. The lines the first session had and the others had not
were the Headcount module's set-up (`R/modules/headcount.R`) reading its
filter choices through `cedar_shared_result()`, which the first session of a
process built and every later one read. The reading written here that day
was wrong in two ways. It gave 0.7 seconds to "the first render of
Headcount's download control" and 0.4 to program labels as costs of their
own: the profile names a file by its base name, two files are `headcount.R`,
and line 195 is in `R/branches/headcount.R`, inside
`headcount_filter_choices()`; the labels (`population.R:1297` to `1323`) are
under it too, so all of it was the one build. And its 4.3 seconds against
2.0 came from a process that had also built ten courses ahead, which no
later run here did.

**The shared result, fixed 2026-11-26** (branch
`headcount/choices-built-ahead`): the choices are the first job of the
build-ahead (`headcount_choices_job()`, `headcount_preload_jobs()`,
`R/modules/headcount.R`), and the module's server reads the same job, so the
key built ahead is the key asked for. Like for like (the development
container, no course built ahead, the profile recipe, three sessions on each
of three new processes before and three after): the first session sampled
3.36, 3.30 and 3.34 seconds before, 1.04, 1.00 and 0.92 of it building the
choices, and 3.12, 2.94 and 2.90 after, none of it. The build's second is
gone from the first session, and the session is shorter by about a third of
one: the rest of it took a little longer in many places, none of them one
line. Later sessions sampled 1.9 to 2.7 either way, but for the two below.
In a browser (`./run-tests.sh --e2e --fresh headcount`, which holds none of
it) six starts took 5.5 4.8 4.9 5.8 4.7 4.8 seconds on the branch against
5.6 4.1 4.3 5.6 3.6 3.7 the day before on other code: one start differs from
the next by more than the fix moves the first. So this entry's two seconds
were never there to save. What the fix settles is the rule: a result every
session reads as it starts is built ahead.

**What is left of the first session is R compiling functions on their first
call.** In all six first sessions profiled, before the fix and after, 0.60
to 0.72 seconds of the samples have `compiler:::tryCmpfun` on the stack; the
second session has 0.04 to 0.12 and the third none. The largest are the Gen
Ed module's server function (0.26, `R/modules/gen-ed.R:1211`) and the
projections module's (0.06 to 0.16). `cedar_compile_server()` compiles
`server` at start; the module functions it calls are compiled when a session
first calls them. "It is not compilation", in this entry's title, was true
of the build and is not true of the rest. It stays: compiling the module
functions at start adds to every start to save the day's first reader about
half a second, and `cedar_compile_server()` is in `R/trunk/utils.R`,
projection model source (M77), so the change costs a rebuild of both
bundles. It belongs with the next model version if anywhere.

**The slow later session: two profiled, not traced.** Two of the twelve
later sessions sampled 3.12 and 3.90 seconds where their neighbours sampled
1.9 to 2.7. In each the extra sat in one place, and not the same place. In
one, 1.5 seconds were in `paste0()` under Shiny's hashing of the names of
the calls on the stack (`saveCallStackDigest()`, `getCallNames()`, Shiny
1.10.0), which it does whenever a condition is raised: here the `req()` of
`output$gen_ed-instructor_dfw_plot` (`R/modules/gen-ed.R:913`), failing as
it should with nothing asked for. Every profiled session has such digests,
0.02 to 0.34 seconds of them in all. In the other, 1.1 seconds were inside
the creation of one observer (`cedar_copy_url_observer()`, `observeEvent()`),
which takes 0.02 in the session before it. Two unrelated lines each stalling
for over a second is what a garbage collection looks like in a profile that
does not record collections, as these do not (`gc.profiling` off): the time
is given to whatever was running. The `gcinfo(TRUE)` check above found no
full collection inside seven starts, none of them one of these. *Done when:*
a slow later session is profiled with `Rprof(gc.profiling = TRUE)` and the
stall is a collection or is not, and the unprofiled one-in-four (5.6 to 6.2
seconds against 4.2 to 4.5) is shown to be the same thing or another.

**M70 — Shiny reads `ui.R` and `server.R` itself; `global.R` reads them too
and `app.R` was never used.** With a `server.R` in the directory Shiny ignores
an `app.R`: it sources `ui.R` on the first request and `server.R` on the first
session, each into its own environment, and uses what those reads return. So
the UI is built twice at start (the "Navigation containers" warning appears
twice in every log), and the server function Shiny runs is not the one
`global.R` made. Partly resolved 2026-11-25 (branch `perf/first-sessions`):
`server.R`'s last line now returns the function `global.R` compiled, which is
what I81 needed, and `docs/developers/index.md` and `AGENTS.md` say which file
does what. What remains costs the start and no reader: the UI is still built
twice, 2.1 seconds each in the development container, once in `global.R` and
once at the first request (the restart's own warm-up request); and `server.R`
is still read twice. `app.R`, which nothing read, was deleted on 2026-11-25
with its mount in `compose.dev.yml`. `global.R`'s read of
`ui.R` is also what puts `cedar_sections`, `cedar_registrations`,
`cedar_programs` and `cedar_degrees` in the global environment, where
`server.R` reads them as bare names (on 42 lines), so that read cannot simply go.
*Done when:* the UI is built once (`ui.R` returning what `global.R` built, the
way `server.R` now does) and `server.R` no longer depends on names `ui.R`
defines.

**M93 — "How this is counted" holds how to read a chart on many pages.** Open;
found 2026-12-06 on Course Dynamics > Downstream > Against Non-Takers, whose
Over Time and Against Other Courses method boxes said only what the dots,
bars and lines are (fixed there: the counting stayed, the reading moved to a
blue "How to read this chart" fold under the chart, AGENTS.md "Under a
chart"). Method slots elsewhere that open "Each dot is", "Each line is" or
"Each bar" are the likely others. *Done when:* every method slot states only
scope, denominator, exclusions, thresholds and edges, and each chart that
needs a reading guide has its blue fold.

**M95 — Coming Back's Over Time lines set a course against students at other class standings.**
Open; found 2026-12-09 from a reader's question, then measured on the local
tables. `get_dept_retention_trend()` narrows the department, college and UNM
lines to the course's level band (`course_levels.csv`: lower, upper, grad) and
campus. The band is the course's number, not the students' standing: the
lower-division line counts every junior and senior registered in a
lower-division course, and the non-degree and concurrent-enrollment students,
while a first-year course is mostly first-term students and freshmen. Coming
back the next semester differs by standing within one band, so part of each gap
on the chart is the difference in who is counted. On the courses measured it
ran both ways: the gap of a course whose students are earlier in the degree
than its lines' was understated, and the gap of one whose students are further
along was overstated; and one gap for every student covered gaps of opposite
sign at different standings. To see it: for a course, group its students and
each line's by `student_term_group(by = "classification")`, term by term;
weight the line's rate at each standing by the course's students at that
standing, and set the result beside the line as charted. *Done when:* the page
sets the course against students at the same standings (lines made up of the
course's own mix, or a Classification control over all four lines), and says
which students each line counts.

**M98 — At a Glance's Coming Back card can leave out students its By Classification table counts.**
Open; found 2026-12-10 adding By Classification. The card reads
`cr_persistence_reactive()` (`server.R`), which runs
`get_course_persistence()` with `min_n = 5`: a result (pass, fail, late
withdrawal) with fewer than 5 students on a campus at a semester is dropped,
so its students are in neither bar. By Classification and Coming Back > Group
by Group read the run with `min_n = 1` and guard their rates in the view, so
they count every student. For a course with, say, three late withdrawals on a
campus, the card's "Did not pass" is out of three fewer students than the
table's groups add to. To see it: a course with a result under 5 students on
its main campus; add up the table's Students column and the card's two "of N".
*Done when:* the card counts every student and withholds a rate, never a
count, under its minimum, as the two tables do.

### Documentation and naming

**M20 — Function reference can go stale.** It has: `docs/developers/functions.md`
was last regenerated 2026-11-18, and regenerating it on 2026-12-07 rewrote
about 1,600 lines (one retired function's entry was removed by hand then).
*Done when:* CI regenerates it or fails on stale output.

**M21 — Install docs unverified.** *Done when:* a fresh install has been done
from the docs alone, and the docs corrected.

**M111 — The module inventory leaves out module files.** Open; found
2026-12-17. The table under "Module inventory" in
[shiny-modules.md](docs/developers/shiny-modules.md#module-inventory) is where a
module's UI and server pair and its place in the app are looked up, and nothing
checks it against `R/modules/`. On 2026-12-31 the page names none of 16 files:
nine `graduation-*.R`, `coming-back-groups.R`, `course-instructor-gap.R`,
`enrollment-projections.R`, `observed-course-paths.R`,
`registration-screens.R`, `registration-watch.R`, `repeated-courses.R` and
`retention-after-drops.R`. *Done when:* each has its row, and a test fails on a
module file with none.

**M22 — Misleading internal names.** `course-report.R` for Course Dynamics,
`seatfinder` for Open Seats, department-profile naming. *Done when:* renamed in
focused, tested patches.

### Data model

**M23 — Campus vocabularies differ by table.** The same field name can hold codes
in one table and labels in another: `student_campus` is a name in
`cedar_programs` ("Albuquerque/Main", "Taos") and a code in `cedar_registrations`
("ABQ", "TA"), and no file maps one to the other, so headcounts filter on names
and course figures on codes. `institution/unm/campuses.csv` gives no expansion for EW, EF,
ELA and TAQ, and the data uses codes it does not define (05, EG, ET, TAP
locally, a few sections each). Admin > Data & Usage > Mappings shows both
(Counting rules; Campuses). The campus list moved to `institution/<id>/campuses.csv`
on 2026-10-16. *Done when:* each campus field holds one vocabulary and every
code in the data is defined or reported as a source error.

**M24 — Enrollment lifecycle labels differ by tab.** The same class-list counts
carry different names: `census_enrl` is "Census Estimate" (Enrollment),
"Census enrollment" (Course Dynamics), "Census Enrollment" (`server.R` export),
and "Enrolled" (Regstats); `first_day_proxy` (`registered + dr_all`) is "Ever
Registered Proxy" in Enrollment but described as a first-day roster in
Projections. No day-1 snapshot exists, so "first day" overclaims. A dated
reconstruction now exists — `first_day_enrl` (`calc_first_day_enrl()`, definition
`first-day-enrollment`), shown on Course Dynamics — which makes the proxy's name
actively misleading beside it: rename `first_day_proxy` to an ever-registered
name. *Done when:* each lifecycle column has one label, from
`docs/_data/definitions.yml`, used everywhere it is shown.

**M31 — Projection `recent_history` saves a join collision.** In
`attach_projection_movement_signals()` (`R/branches/enrollment-projection-history.R`),
`market_prior` renames `market_students` but not `market_incoming_first_sem`, so
saved bundles carry `market_incoming_first_sem.x` (the source term) and `.y`
(the prior term). Nothing reads either, and the validator does not reject
extra columns. *Done when:* the prior column is named
`prior_market_incoming_first_sem` or dropped, and the validator rejects
`.x`/`.y` suffixes in saved tables.

**M32 — One class-list term per season carries no status dates.** The same
download is the check [I61](#i61--summer-2025-holds-nr-grades-where-summer-2024-held-none-and-reads-as-a-dfw-spike) asks for. For one
Fall and one Spring term in the projection window (and a Summer between them,
which projections do not read) every class-list row lacks a Registration
Status Date, so `calc_first_day_enrl()` returns `NA` for every course and the
projection cannot judge saturation, capacity reached, or the floor for the
aftcast that reads them: one of the four history terms in each season. Admin >
Data & Usage and `class_list_status_date_coverage()` list which; prose does not
name them, because re-pulling a term's class list fills its dates in (the
projections scope bar names them from the loaded bundle for the same reason).
2026-11-09: the coverage report shows the undated terms are Fall 2024, Spring
2025 and Summer 2025, whose class lists were pulled on 2025-04-11, 2025-06-05
and 2025-08-04, before the Class List report carried the Registration Status
Date column; every term from Fall 2025 on is complete. They hold 40 of the 215
Spring 2027 and 60 of the 242 Fall 2027 past forecasts, 19% and 28% of the
error, as "seats or first-day data missing". *Done when:* the three terms are
re-pulled from MyReports with the current report definition, parsed and
transformed, the coverage report shows dates for every term from
`projection_history_start_term` on, and the projection bundles are rebuilt.

**M36 — Pooling ABQ and EA hides a full online campus.** The
`abq_ea_course_market` treats online seats as a substitute for in-person ones.
In Spring 2026, 33 scope courses were taught on both campuses. In 11 of them EA
was full on the first day (98% or more) while ABQ had 10% or more room, and 10
of those read under 90% full pooled. In Fall 2026 it was 4 of 40, CLST 1110
among them with 68 students waiting for EA and 217 open ABQ seats. A pooled
"capacity appears sufficient" or a draft-schedule "covers" is then wrong for
the students who want the online section. *Done when:* each published row and
each draft-schedule row flags a campus that was full on the first day while
the other had room, without splitting the forecast itself.
*Status, 2026-10-24 (model 0.25.0):* published rows done; draft-schedule rows
remain, with the Draft tab redesign. The bundle saves `recent_campus_history`:
each campus's own sections, seats and first day for the recent same-season
terms. `delivery_components` could not serve, since it holds only the campuses
in the target draft. The summary flags "EA full last term, ABQ had room".
On the 2026-10-24 bundles (Oct 23 pull) it flags 9 of the 34 Spring 2027 rows
taught on both campuses in Spring 2026, all EA full with ABQ under 90%. That
is not the hand audit's 11 of 33: ECON 2110 and RELG 2110 EA read 97.8% and
97.5%, just under full, and the difference was not traced. Fall 2027 flags 2:
FYEX 1030 (EA full) and NATV 1150 (ABQ full, EA at 86%). CLST 1110 is not a
published Fall 2027 row, so its flag cannot show. The flag reads only complete
campus first days: on the Oct 8 class list it found 1 Fall course, because 16
campus rows had a second-half session not yet begun.

**M37 — Pathways cannot tell a field's B.A. from its B.S.** A population is
chosen by program name or major code, and both are shared: `BA-PSY-AS` and
`BS-PSY-AS` are both "Psychology", major code `PSY` (11,596 and 3,913 program
rows). Chemistry, Biochemistry, Biology, Anthropology and Film and Digital
Arts (B.A. and B.F.A.) are the same. Banner's full program code
(`cedar_programs$program_code`) does separate them, and since 2026-10-26 each
Degree Explorer map names its own (`degree_catalogs.csv`, `program_codes`).
*Done when:* a Pathways population can be restricted to one degree's program
codes, and a page that pools them says so.

**M38 — The designed class-list fixture carries student level as a name,
production as a code.** `cedar_registrations$student_level` is `UG` / `GR` in
production (Banner's `Student Level Code`), and `Undergraduate` / `Graduate`
on academic studies; the fixture's `cedar_registrations` says `Undergraduate` on
both tables, so a test written against it cannot see the vocabulary split
ADR-001 §2 describes, and a filter that works on the fixture
(`student_level == "Undergraduate"`) matches nothing in production — which is
how the first return-snapshot probe, written against the fixture, read zero
undergraduates on real data. ST01
uses production vocabulary on purpose. *Done when:* the base fixture's class
list carries the codes and every test that filtered on the name is moved to
the code (or to `cedar_student_terms`, which stores the code).

**M39 — The excluded-course list is matched by code outside the keyed readers.**
`excluded_courses` (`institution/<id>/excluded_courses.csv`) names codes. A
table keyed on `course_id` (ADR-001 step 4) carries the course's current
code in `subject_course`, so a list matched against that column by code
misses every course the list names by an older code: UNM's list names CCS
495, 597, 599, 697 and 699, the class list and schedule key them as CCST,
and matched that way Regstats let 13 thesis and dissertation section groups
into its Fall 2026 saturation screen (measured 2026-11-06, caught before
merge). Since reader PR 3 the trunk `uel` filters drop a keyed table's rows
by course (`drop_excluded_courses()`, `excluded_course_ids()` in
`R/trunk/filter.R`: every row of a course the list names under any code it
carries there), and `get_reg_stats()` drops the excluded courses from both
whole tables once, so its class-list recount under a student-level filter
excludes them too, which it never did. Tables read by code still match by
code, so SOC 699 sections stay in where the list names only SOCI 699, and a
keyed table filtered to a few terms first can only find the codes those
terms carry. *Done when:* the list is resolved through the course dimension
once at load (`resolve_course_codes()`), and every exclusion compares ids
with ids.
