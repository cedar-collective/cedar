# CEDAR Issues

What is wrong or could be better in CEDAR **as it exists today**, open entries
only. Ideas that still need design or a decision are in
[`ROADMAP.md`](ROADMAP.md); one gets an E or F entry here when work on it
starts.

| Letter | Kind | Test | Open | Next |
|---|---|---|---|---|
| **D** | [Defect](#defects) | CEDAR gives a wrong number or breaks | 30 | D34 |
| **E** | [Enhancement](#enhancements) | something that exists gets better for a reader | 34 | E36 |
| **F** | [Feature](#features) | a reader can do something they cannot do today | 1 | F2 |
| **U** | [Upkeep](#upkeep) | code, tests, docs or tooling; no reader would notice | 49 | U51 |

**Writing one.** A defect is posted the moment it is found, even if it is fixed
in the same sitting: severity, what it affects, what is wrong with the evidence,
how to reproduce it, the cause if known, the fix. A suspected one says how to
check it. The other kinds are a few sentences: what, where, and *done when*.
Keep the figures that identify the problem; leave out how it was found.

**Resolving one.** Delete it, in the commit that fixes it: that commit is the
record. A number is never used twice; take the next free one from the table and
move it on.

**Citing one.** Code and docs cite only an open entry, as `ISSUES D12`, and the
citation goes when the entry does. A comment gives the reason in its own words,
so it still reads once the entry is gone.

Numbering started again on 2026-12-31. The I and M numbers before it, with the
new number of each entry then open, are in the
[2026 archive](docs/archive/issue-numbers-2026.md).

---

# Defects

**A number or a source is wrong**

| ID | What is wrong |
|---|---|
| [D1](#d1--a-renumbered-course-with-no-rename-on-record-counts-as-two-courses) | Renumbered courses with no confirmed rename count as two; three wait on a catalog, and the screen has three gaps. |
| [D2](#d2--summer-2025-holds-nr-grades-and-reads-as-a-dfw-spike) | Summer 2025 reads 22.5% DFW against about 13% for other summers: 1,479 grades "not reported". Needs a new download. |
| [D3](#d3--a-section-with-no-part-of-term-does-not-join-its-class-list-in-eleven-terms) | In eleven terms, sections with no part of term do not join their class list: about 100 course-terms a term. |
| [D4](#d4--three-readers-still-use-a-classification-that-depends-on-when-the-term-was-pulled) | A term's classification depends on when it was pulled. Fixed for every reader but three. |
| [D5](#d5--cedar_programs-holds-almost-no-branch-campus-students) | Academic Studies holds almost no branch-campus students, so branch program counts are far too low. Needs its owner. |
| [D6](#d6--cedar_degrees-holds-no-associate-degrees-so-branch-campus-completions-read-zero) | The degrees report holds no associate degrees, so branch completions read zero. Needs the report's owner. |
| [D7](#d7--pre-change-course-ratios-are-confounded-by-career-stage) | Major Changes compares courses across career stages, which favors first-year courses. Deferred on purpose. |
| [D32](#d32--a-class-taught-on-two-campuses-at-once-is-two-classes-each-the-size-of-both) | A class crosslisted across two campuses is two classes to the transform, each carrying the whole class's size. |

**Privacy**

| ID | What is wrong |
|---|---|
| [D8](#d8--student-ids-are-hashed-with-the-built-in-default-salt) | Student IDs are hashed with the default salt in the public code. Needs a secret salt and one complete rebuild. |

**A page shows or says something wrong**

| ID | What is wrong |
|---|---|
| [D9](#d9--retention-says-graduate-students-have-no-start-on-record-though-many-do) | Retention says graduate students have no start on record, though many do. |
| [D10](#d10--a-sections-capacity-is-its-rooms-size-not-its-enrollment-limit) | A section's capacity is its room's size. Cancellations shows it as Cap. |
| [D11](#d11--four-readers-do-not-read-a-crosslisted-classs-listings-on-their-own-seats) | Two pages, one screen and the projections do not read a crosslisted class's seats listing by listing. |
| [D28](#d28--the-dept-dashboards-low-enrollment-review-lists-one-crosslisted-class-on-several-rows) | The Dept Dashboard's Low Enrollment Review lists a class crosslisted within its department once per section. |
| [D29](#d29--low-enrollment-hides-a-small-class-whose-home-listing-has-no-students) | Low Enrollment leaves out a small crosslisted class when the listing it reads has no students of its own. |
| [D30](#d30--low-enrollments-prior-history-shows-later-terms) | For a past term, Low Enrollment's Prior History lists terms that came after it. |
| [D31](#d31--low-enrollments-cutoff-is-not-what-the-page-says) | Low Enrollment lists some classes over its stated cutoff. |
| [D33](#d33--course-dynamics-shows-no-students-for-a-course-on-the-excluded-list) | Course Dynamics shows no students for a course on the excluded list, such as a dissertation or a lab listed there. |

**Refresh, deploy and offline tools**

| ID | What is wrong |
|---|---|
| [D13](#d13--a-refresh-run-in-the-evening-finds-no-file-from-today-and-stops-after-the-fetch) | A refresh run by hand in the evening finds no file "from today" and stops after the download. |
| [D14](#d14--the-pull-requests-synthetic-checks-rebuild-their-image-from-nothing-once-the-build-cache-is-full) | A pull request's check can rebuild its image from nothing and run out of time. |
| [D15](#d15--a-catalog-scan-on-the-mac-cannot-verify-catalogunmedus-certificate) | A catalog scan on the Mac cannot verify catalog.unm.edu's certificate. Worked around. |

**Degree Explorer's compiled boards**

| ID | What is wrong |
|---|---|
| [D16](#d16--compiled-boards-that-list-composition-i-as-a-choice-plan-it-twice) | Boards that list Composition I as a choice plan it twice. |
| [D17](#d17--a-compiled-business-board-plans-its-writing-choice-before-composition-ii) | A choice tile can be planned before a prerequisite all its options share. |
| [D18](#d18--a-compiled-card-shows-3-credits-for-a-requirement-whose-title-says-4) | Three cards show 3 credits under a title that asks for 4. |
| [D19](#d19--a-compiled-board-plans-past-eight-semesters-when-a-chain-of-upper-division-courses-starts-in-semester-5) | A long chain of upper-division courses runs past eight semesters. Needs a decision. |
| [D20](#d20--a-completion-programs-credit-from-elsewhere-is-drawn-as-elective-tiles-across-eight-semesters) | Credit a student brings is drawn as elective tiles, not as one block. |

**Tests and the local app (no reader affected)**

| ID | What is wrong |
|---|---|
| [D21](#d21--the-local-apps-r-process-is-killed-for-memory-in-a-long-browser-run) | The local app is killed for memory in a long browser run. |
| [D22](#d22--browser-suites-act-on-a-page-before-the-server-has-redrawn-it) | Browser suites act on a page before the server has redrawn it. |
| [D23](#d23--pages-not-built-ahead-outlast-the-browser-suites-limits-on-the-local-app) | Pages not built ahead outlast the suites' limits on the local app. |
| [D24](#d24--a-loading-overlay-stayed-up-once-over-a-repeated-courses-page-that-had-finished) | An overlay stayed up once on Repeated Courses. Not reproduced. |
| [D25](#d25--the-runners-timing-snapshot-fails-when-a-stub-stage-takes-ten-minutes) | A timing snapshot fails when a stub stage takes ten minutes. |

---

## D1 — A renumbered course with no rename on record counts as two courses
**Severity:** medium. **Found:** 2026-12-15. **Affects:** every reader of
`course_id` across a renumbering not on file (enrollment history, DFW by term,
course flows, projections), and every reader that matches a degree plan's
numbers to courses taken (Graduation > What They Took, Dept Trends > Courses
Taken, Pathways > Course paths).
**What is wrong:** With no confirmed row in `course_code_history.csv`,
`course_id` keeps the old and new numbers apart. Three rows are still
`proposed`: `MAS 263` → `HHHA 263`, `NURS 219` → `NMNC 2445`, `APMS 118` →
`MUSC 1513`. Of 261 numbers first taught in Spring 2026 or later with no row
on file, 41 were matched and are confirmed; the other 220 were not matched,
and a renumbering whose title also changed cannot be told from a new course by
the schedule.
**Reproduce:** Take each `subject_course` in `degree_roadmap_courses.csv` and
`degree_roadmap_options.csv` whose first term in the saved `cedar_sections` is
after 202580 and which is not the `to_code` of a confirmed `kind = course`
row. Match its title among codes whose last term is earlier.
**Cause:** `detect_course_renamings()` (`R/branches/courses.R`) misses a
renumbering when:
- two retired codes share the title, even at different levels (`MGMT 300` and the graduate `MGMT 720`);
- the course was retitled a few terms before it was renumbered, because the screen reads a code's most common title (`MGMT 398`, `HHHA 101`);
- the old number still has cancelled sections in the data's last term, so it never reads as retired (`PH`).

**Already decided, do not confirm if the screen proposes them again**
(2026-12-31, separate courses): `NURS 525`, `536`, `537`, `542`, `546`, `588`,
`589` (each listed beside the 700-level course of the same title in every
catalog since 2023-2024), `TRST 101`/`FYEX 1120`, `BIOL 404`/`BIOL 440`, `ECE
131`/`CSCI 1210`, `DMA 125`/`FDMA 1550`, `DANC 562`. `CSCI 1210`, `1230`,
`1260`, `2260`, `2293` and `2310` replaced no number that could be found.
**Workaround in force:** What They Took counts a student's courses as majors
in their own department first, and its method note gives the number of plan
courses not yet taught (`n_plan_codes_new`).
**Fix:** A person decides the three rows by comparing descriptions in the
2018-2019 catalog (on 2026-12-31 catalog.unm.edu refused connections and the
Internet Archive limited requests). Then the screen compares titles within a
level, reads the title a code carried last, and retires a code at its last
term with students. The transform's mapping audit lists a code that begins the
term another with its title ends.

## D2 — Summer 2025 holds NR grades and reads as a DFW spike
**Severity:** moderate. **Found:** 2026-11-15. **Affects:** every grade reader
over Summer 2025: DFW rates, summer series, GPA.
**What is wrong:** Summer 2025's DFW rate at every level reads 22.5%, against
12.4–15.5% for every other summer. Its class list holds 1,479 NR ("not
reported") grades in 336 of 1,291 sections (265 of them NR for every student);
Summer 2024 held none. It holds 86 PR grades, where other summers held
182–249. Fall and Spring are barely touched (31 to 223 NR a term since Fall
2024). Counting NR as DFW is the policy and is not the defect.
**Reproduce:** `cedar_attempts %>% dplyr::filter(final_grade %in% c("NR",
"PR")) %>% dplyr::count(term, final_grade)`, and
`summarize_attempt_outcomes(attempt_outcome_flags(cedar_attempts), "term")`:
22.50% for 202560, 12.97% for 202460.
**Cause (suspected):** the class list was pulled before the term's grades were
rolled.
**Workaround in force:** Bird's Eye > DFW Rates names a term whose NR grades
are 1% or more of its attempts. Nothing is corrected.
**Fix:** Pull Summer 2025's class list again and see whether the grades have
posted. Pulling Fall 2024, Spring 2025 and Summer 2025 together also closes E1
(missing status dates).

## D3 — A section with no part of term does not join its class list in eleven terms
**Severity:** moderate where it applies. **Found:** 2026-12-12. **Affects:**
`cedar_course_terms` (`part_term` is in its key) and readers of both its
sides: the full-course screen (`R/features/regstats.R`; the course reads as
unmatched), the planning history ("No class-list match") and the offering
pattern (fill unknown).
**What is wrong:** In Summer 2021 to Summer 2024 and in Summer 2025, a missing
part of term is `NA` on the schedule and a blank on the class list. The full
join then puts a course-term's seats on one row and its students on another.
In the other eleven terms both sides hold the same value and join. Rows of
`cedar_course_terms` with no part of term, per term:

| Terms | Both sides | Class list only | Schedule only |
|---|---|---|---|
| The eleven affected | 0 | 91 to 113 | 76 to 119 |
| The other eleven | 74 to 124 | 0 to 6 | 1 to 12 |

**Reproduce:** Count the table's rows with `is.na(part_term) |
!nzchar(part_term)` by term and by which of `registered` and `sections` is
`NA`.
**Fix:** Give a missing part of term one value on both tables where the
transform reads it (`PT` on the schedule, `Sub-Academic Period Code` on the
class list, in `transform-to-cedar.R`). Bump both tables' entries in
`CEDAR_FACT_SCHEMA_VERSIONS`, and `COURSE_TERMS_BUILD_VERSION`. Not checked:
which value to use, and whether a reader depends on either.

## D4 — Three readers still use a classification that depends on when the term was pulled
**Severity:** not rated. **Found:** 2026-11-26. **Affects:** three readers of
the classification as pulled:
- the projections' first-semester signal and cohort composition (`R/branches/enrollment-projection-inputs.R`);
- the saved return snapshots (`R/branches/return-snapshots.R`);
- the classification covariate of `compute_balance()` (`R/branches/comparison.R`), which reads a declarations row.

**What is wrong:** The reports print the class reached by hours earned through
the term, so a term pulled after its grades shows where a student stood at the
term's end, and one pulled before them where they stood at its start, often a
step lower. Academic Studies for Summer 2025 and Fall 2025 were pulled before
their grades: in those terms it sits a step below the class list on 9.7% and
23.9% of undergraduate rows, against about 0% in the other terms.
**Reproduce:** In `scripts/cedar-repl.R`, join `cedar_programs` to the saved
`cedar_registrations.qs` on `student_id` and `term`, and compare
`student_classification` by term. `mean(is.na(sem_credits_earned))` by term in
`cedar_programs` shows which pulls came before their grades.
**Decided (2026-12-08):** a classification means where the student stood when
the term began. `cedar_student_terms$student_classification` holds that and
every other reader uses it; the report's value stays beside it as
`classification_as_pulled`. A student's first term has no classification, and
is not to be filled from credit brought (right for three in four) or from the
value as pulled (right for three in five).
**Fix:** Move each of the three to the table's column. The projections need a
model change. The snapshots need a schema change, because their files are
compared year on year and carry no schema in their names.

## D5 — cedar_programs holds almost no branch-campus students
**Severity:** high for branch campuses, none for Albuquerque. **Found:**
2026-10-12. **Affects:** `cedar_programs` and every reader of it for branch
students: Headcount, Dept Trends, Pathways populations, Admin > Mappings
counts, demographics, major college.
**What is wrong:** Counts are far too low and read as real: a Taos certificate
shows 2 students where class lists show 99. Share of class-list student-terms
(Fall 2018 – Fall 2026) with a program record, by home campus: ABQ 95.1%, Los
Alamos 2.9%, Valencia 2.1%, Gallup 1.2%, Taos 0.7%. **Until fixed,
branch-campus program counts are not usable**, including those the mapping
review shows.
**Reproduce:**
```r
source("scripts/cedar-repl.R")
cl <- dplyr::distinct(cedar_registrations, student_id, term, student_campus)
pr <- dplyr::distinct(cedar_programs, student_id, term) |> dplyr::mutate(found = TRUE)
dplyr::left_join(cl, pr, by = c("student_id", "term")) |>
  dplyr::group_by(student_campus) |>
  dplyr::summarise(n = dplyr::n(), pct = 100 * mean(!is.na(found)))
```
**Cause:** The report's population behaves like "registered for a main-campus
or online course", whatever its campus selector says. A raw Fall 2026 download
with all campuses selected holds 97.5% of students who took an ABQ or EA
course and 7 of the 5,089 who took only branch courses. About half of those
5,089 are dual-credit or non-degree, but 2,873 had a degree major. Ruled out:
mrgather, the parser and the transform do not filter on campus.
**Fix:** Parked 2026-10-15; no CEDAR or mrgather change can recover the
students. It waits on whoever owns the MyReports Academic Study report: does
"All" include the branches, and does picking a branch explicitly return its
branch-only students (hundreds of Taos rows for Fall 2025, not dozens)? Then
change the pull, re-pull the history and rebuild. Likely the same cause as D6.

## D6 — cedar_degrees holds no associate degrees, so branch-campus completions read zero
**Severity:** medium for branch campuses; main-campus degrees are unaffected.
**Found:** 2026-10-10. **Affects:** `cedar_degrees` and its readers for branch
programs: degree counts, Pathways' `graduated` outcome, and the mapping
review's evidence ("no degrees awarded" means nothing for a branch code).
**What is wrong:** The degrees export has no row whose `degree` begins
"Associate", and no program code ending `-LA`, `-VA`, `-TA` or `-GA` except
the Master of Landscape Architecture's. Branch associate programs appear in
Academic Studies but never graduate, and the count reads zero, not blank.
**Reproduce:**
```r
source("scripts/cedar-repl.R")
sum(grepl("^Associate", cedar_degrees$degree))   # 0
cedar_degrees |> dplyr::filter(grepl("-(LA|VA|TA|GA)$", program_code)) |>
  dplyr::count(degree)                            # Master of Landscape Architect only
```
**Cause:** not known; likely the same limit on the report's population as D5.
**Fix:** Match a raw Degrees download to the class lists, as was done for D5,
and ask the report's owner whether it is scoped to the main campus. If it is,
request the branch awards and add them; if not, find where they are dropped.
Until then, say on any degree count that it excludes the branch campuses.

## D7 — Pre-change course ratios are confounded by career stage
**Severity:** moderate; the number is not wrong but invites a wrong reading.
**Found:** 2026-08-12. **Affects:** `get_pre_change_courses()`
(`R/cones/major-changes.R`); the **Times as likely** column in Pathways >
Major Changes > Courses in the Term Before Students Left.
**What is wrong:** The ratio compares a course's share in the term before a
switch with its share in a typical term over every career stage. Switches
cluster early, so any lower-division course reads as concentrated before one.
**Reproduce:** History population, `min_n = 5`: every course over the
threshold is 1000-level. ENGL 1110 is 11.4% against 2.1% (5.5×), SOCI 1110
5.7% against 1.1% (5.1×), HIST 1110 11.4% against 3.2% (3.5×).
**Deferred by decision (2026-08-12):** an all-1000-level list shows its own
confound, and the section's caveat names it. **Return to it when a population
gives a mixed list**, with upper-division courses among the lower: there the
confound is invisible. If someone reports a surprising course from this table,
check its level first.
**Fix:** Either compare each switch with baseline terms at a similar career
position (term index, or the credit band from `build_credit_timeline()`),
which costs power and may leave small populations with no comparison; or keep
the ratio and add a course-level column. Either way, update the section's
caveat in `R/modules/pathways.R` and `docs/users/pathways.md`.

## D8 — Student IDs are hashed with the built-in default salt
**Severity:** medium for privacy; no number is wrong. **Found:** 2026-10-15.
**Affects:** `encrypt_if_needed()` (`R/data-parsers/transform-to-cedar.R`),
every table with a `student_id`, `docker-compose.yml`.
**What is wrong:** Anyone with the code and a Banner ID can compute the
student's CEDAR ID. The transform stores SHA-256 of the parsed ID plus
`CEDAR_STUDENT_SALT`, and falls back silently to
`"cedar_default_salt_change_me"`. The variable is unset everywhere CEDAR runs:
`docker-compose.yml` does not pass it to `cedar-shiny` or `cedar-projections`,
and `Rscript --vanilla` skips `.Renviron`. Separately, the parsed exports
(`class_lists.qs`, `academic_studies.qs`, …) store an unsalted MD5 of a
9-digit ID, which can be reversed by trying every ID, whatever the salt.
**Reproduce:** `docker exec cedar-shiny sh -c '[ -n "$CEDAR_STUDENT_SALT" ] &&
echo set || echo not set'`
**Fix:**
- Set a secret salt in production's `.env`, pass it to both services, and make the transform stop when it is unset (the demo sets its own).
- A new salt changes every ID, and tables under different salts no longer join. Rebuild every table holding student IDs at once: `cedar_programs`, `cedar_degrees`, `cedar_registrations`, `cedar_student_terms`, `cedar_applicants`, `cedar_holds`. Check the **Student IDs** section of the rebuild's log, and holds by hand.
- Salting the parse stage too is a one-time migration of the stored MD5s, not a re-pull.

## D9 — Retention says graduate students have no start on record, though many do
**Severity:** medium; no number is wrong. **Found:** 2026-11-26. **Affects:**
`student_term_entry_type()` (`R/branches/population.R`), and through it
`student_term_semesters()` and Retention's semester lines and scope bar at a
graduate or professional level. Its other callers
(`get_entering_class_retention()`, `get_major_tenure()`, the summer arrivals
in `retention-context.R`) read no graduate arrival either.
**What is wrong:** Retention draws one line for every graduate student and
says "No first-time students at this level have a start on record", which the
record contradicts.
**Reproduce:** On the fixtures, RS01's W-H (`Frst Time Grad/Prf Deg not UNM`,
Fall 2022): `retention_scope_facts(rs01$student_terms, rs01$programs,
list(student_level = "GR", campus = "ABQ"), 202280L)$arrivals` gives no
first-time student.
**Cause:** The function matches `student_population` on `First
Time.*Fresh|Beg[a-z]* Fresh` and `New Transfer`. Graduate and professional
starts are coded `Frst Time Grad/Prf Deg not UNM` and `First Time Grad/Prof
w/UNM Deg` (about a quarter of graduate declarations in Fall 2025, and of
Law's).
**Fix:** Read the graduate codes as an arrival. It needs a decision: whether
"with a UNM degree" is first-time or its own kind. Done when each caller's
answer at a graduate level is checked and the graduate view draws semester
lines.

## D10 — A section's capacity is its room's size, not its enrollment limit
**Severity:** low; one page shows it, but a new reader would take a room's
size for a limit. **Found:** 2026-12-12. **Affects:**
`cedar_sections$capacity`; the Cap column on Cancellations. Not affected:
seats and fill (`cedar_course_terms$seats` is `enrolled + available`) and Open
Seats (`available`).
**What is wrong:** Fall 2026, as pulled 2026-10-08: ARCH 2315's seven studio
sections each carry `capacity` 265, their lecture hall, with limits of 0 and
80. A crosslisted group's five listings each carry 17, the room, with a limit
of 6 each.
**Reproduce:** Compare `capacity` with `enrolled + available` in
`cedar_sections` for any term.
**Cause:** `transform_sections()` reads `SECT_CAP` when the export has it and
`ROOM_CAP` otherwise. The export has no `SECT_CAP`. The limit is
`MAX_ENROLLED`, which the transform does not carry; it equals `enrolled +
available` on every row.
**Fix:** Set `capacity` from `MAX_ENROLLED`, keep the room's size under its
own name if a page wants it, bump the sections entry in
`CEDAR_FACT_SCHEMA_VERSIONS`, and update the column's row in
`docs/developers/data-model.md`, which now describes the room's size.

## D11 — Four readers do not read a crosslisted class's listings on their own seats
**Severity:** low for the pages and the screen; not measured for the
projections. **Found:** 2026-12-12. **Affects:** Enrollment > Courses, Course
Topics, the full-course screen on College and the Dept Dashboard, and the
projections' capacity comparison.
**What is wrong:** Each listing of a crosslisted class has its own limit and
students (the maintainer's account, 2026-12-12), and `cedar_course_terms`
counts them so. Four readers do not:
- **Enrollment > Courses** (`R/features/enrollment.R`) leaves a crosslisted section's `first_day_fill` blank (`!crosslisted`).
- **Course Topics** (`R/features/course-topics.R`) leaves a topic's fill blank when any section is crosslisted (`crosslisted_sections == 0L`).
- **The full-course screen** (`R/features/regstats.R`, `sections > 0`) skips a course that is only a partner code that term: 163 rows in Fall 2026, 124 in Spring 2026. Of these, 15 and 12 have 10 or more students and are at 90% or more of their limit at census, but for 11 and 11 the class has open seats under another code, which the table cannot yet say.
- **The projections** (`R/branches/enrollment-projection-inputs.R`) read seats through `get_enrl(crosslist = "home")`, so a partner course has demand and no seats. Not checked: whether any projected course is one.

**Reproduce:** Open Enrollment > Courses on a crosslisted section: its
first-day fill is blank.
**Fix:** On the two pages, drop the condition and show each listing's own
fill; rewrite the test in `test-enrollment.R` that expects none ("A
crosslisted section shares its seats with the partner listing"). Screen a
partner code once its row names the class's other codes and their open seats
(`seatfinder_shared_listings()` does this for Open Seats). For the
projections, decide first whether a partner's seats belong in the comparison:
it is model source, so it takes a `model_version` and rebuilds both bundles.
An outdated comment in `R/branches/enrl.R` (seats "once, under the home
listing") is model source too and waits for that change.

## D13 — A refresh run in the evening finds no file from today and stops after the fetch
**Severity:** low; the scheduled 10:05 UTC refresh is not affected. **Found:**
2026-12-03. **Affects:** `scripts/update-data.sh` (`TODAY`,
`report_file_glob()`, `has_todays_file()`).
**What is wrong:** Between 00:00 and 07:00 UTC a refresh downloads every file,
then says "Fetch failed: no file from today for: cl" and skips the parse and
transform. The check before the fetch misses too, so a second run downloads
again.
**Reproduce:** On a host whose clock is UTC, in those hours:
`scripts/update-data.sh -s <term> cl`.
**Cause:** MyReports puts its own Mountain-time date in the export's name. The
script looks for the server's UTC date.
**Workaround:** The same command with `TZ=America/Denver` in front finds the
files and goes on, with no second fetch.
**Fix:** Judge arrival by a file with the report's signature newer than the
start of the fetch (a marker file and `find -newer`), not by a date in a name.
For the check before the fetch, use the source's day, its timezone a setting
beside the report registry, or the file's modification day. Add a case with
the two dates apart to `test-data-update-pipeline.R`. A second limit of the
same check: one Academic Study file satisfies it though that report has two,
so a lost second file is caught only by mrgather's own exit code.

## D14 — The pull request's Synthetic checks rebuild their image from nothing once the build cache is full
**Severity:** medium. Nothing wrong reaches production, but the pull request
has no finished check, and the demo browser suite runs nowhere else.
**Found:** 2026-12-01. **Affects:** `.github/workflows/pr-checks.yml` ("Build
test image"), `.github/workflows/deploy.yml` ("Build image").
**What is wrong:** After several deploys in a day, "Build test image" was
still building at 28 minutes (run 46668665829) when it was cancelled; the
job's limit is 35. The two checks before it finished whole in 9 and 11
minutes. The deploys were not slowed.
**Reproduce:** After a deploy on a day with several, open a pull request and
watch the step (`gh run view <id> --json jobs`). Read the cache with `gh api
repos/cedar-collective/cedar/actions/cache/usage`: it held 10.74 GB in 841
entries that hour.
**Cause (suspected):** GitHub's cache limit is 10 GB, and past it the entries
used longest ago are removed. Both workflows write their whole build
(`mode=max`), the pull request's under `scope=cedar-pr` and the deploy's under
the default scope. Not verified: that the removed entries were the pull
request's, and whether a cold build fits in 35 minutes at all. If it does not,
every later check is cold too.
**Workaround:** Run the gate by hand on the synthetic stack
(`docs/developers/testing.md`, "The synthetic stack without a build"):
`./run-tests.sh --e2e demo`, about seven minutes.
**Fix:** Done when a check after a deploy builds in its usual time: the two
workflows share layers (one scope, or the pull request's build also reads the
deploy's), or what they write fits the limit together.

## D15 — A catalog scan on the Mac cannot verify catalog.unm.edu's certificate
**Severity:** low; the scan stops loudly before saving anything, and
`--resume` continues it. **Found:** 2026-11-28. **Affects:**
`scripts/scan-degree-catalog.R scan`, and the commands in
`docs/developers/catalog-scanning.md`.
**What is wrong:** The scan stops at the landing page: "SSL certificate
problem: unable to get local issuer certificate". Pinning the edition with
`--catalog-id` does not avoid it, because the landing page is always fetched.
**Reproduce:** On the Mac, `Rscript --vanilla -e
'curl::curl_fetch_memory("https://catalog.unm.edu/")'`.
**Cause (suspected):** R's OpenSSL (3.3.2) does not trust the root above the
site's "SSL.com TLS Issuing RSA CA R1" intermediate. The system `curl` and R
in the app image both verify it. `CURL_CA_BUNDLE=/etc/ssl/cert.pem` and
`CURL_SSL_BACKEND=SecureTransport` change nothing.
**Workaround:**
```bash
docker compose run --rm --no-deps -T -v "$PWD:/srv/shiny-server/cedar:ro" \
  cedar-projections scripts/scan-degree-catalog.R scan --institution unm \
  --output data/catalog-scans/unm/<new folder> </dev/null
```
**Fix:** Done when `catalog-scanning.md` says where a scan runs and the
command it shows works there. Never by turning off certificate verification.

## D16 — Compiled boards that list Composition I as a choice plan it twice
**Severity:** moderate, Degree Explorer only. **Found:** 2026-11-19.
**Affects:** `assemble_compiled_degree_board()`
(`R/branches/degree-compiler-board.R`) and these boards:
- Computer Science B.S. (`composition_one_1`);
- Construction Management and Physical Education B.S.Ed. (`composition_1`);
- Secondary Education B.A.Ed. and B.S.Ed. (`req_5_1`);
- inside a track or option choice, Dental Hygiene (`t1_composition_1`) and Emergency Medical Services (`o1_composition_1`).

**What is wrong:** The plan carries 3 credits of Composition I it does not
need, and a reader sees two first-year composition courses.
**Reproduce:** Degree Explorer, Computer Science B.S., any starting point:
`engl1` in semester 1 and `composition_one_1` in semester 2.
**Cause:** Every board gets the English route's tiles (`engl1` ENGL 1110,
`engl2` ENGL 1120) from the student's starting point. The reading also lists
Composition I as a requirement (ENGL 1110 or its stretch versions), which is
placed as its own choice tile. Nothing recognises that the route already holds
it.
**Fix:** A compiled choice whose options are all English-route courses is the
route's tile, not another one.

## D17 — A compiled Business board plans its writing choice before Composition II
**Severity:** moderate, Degree Explorer only. **Found:** 2026-11-19.
**Affects:** the compiler (`R/branches/degree-compiler*.R`); seen on
`business-bba-2026`, tile `writing_1`.
**What is wrong:** With stretch English (ENGL 1110X, 1110Y, then 1120 in
semester 3), the plan puts ENGL 2120 or 2210 in semester 2, a term before its
prerequisite.
**Reproduce:**
`?tab=degree-explorer&catalog_id=business-bba-2026&math_start=algebra&english_start=stretch`:
`engl2` in semester 3, `writing_1` in semester 2.
**Cause:** The compiler links a named course to its prerequisites but gives a
choice tile none, even when every option has the same one (ENGL 1120). No row
of `degree_roadmap_links.csv` reaches `writing_1`.
**Fix:** Link a choice tile to a prerequisite all its options share.

## D18 — A compiled card shows 3 credits for a requirement whose title says 4
**Severity:** minor, Degree Explorer only. The degree total is right (the
missing credit lands on an elective card), but the card contradicts itself.
**Found:** 2026-12-06. **Affects:** how the compiler sizes a credit pool and
an unlisted condition (`R/branches/degree-compiler.R`,
`degree-compiler-board.R`).
**What is wrong:** Three cards in
`institution/unm/degree_drafts/degree_roadmap_nodes.csv` have `credits` 3:
- "At least 4 credits from EDUC464" (`req_20_1`), on Secondary Education B.A.Ed. and B.S.Ed.;
- "One additional Physical and Natural Sciences course with a lab (4 credits)" (`science_1`), on Special Education B.S.Ed. (dual license).

**Reproduce:** Degree Explorer > Secondary Education B.S.Ed.: the card reads
"At least 4 credits from EDUC464" and "3 cr".
**Cause:** EDUC 464 is a 1–3 credit course taken more than once; the compiler
draws a one-course pool at the course's largest credits, whatever the pool's
minimum. The lab science is a `condition` node in
`special-education-dual-license.v1.json` with its 4 credits only in the label,
so it is drawn at the usual 3.
**Fix:** Draw a one-course pool whose minimum exceeds the course's largest
credits at the pool's credits, noting it is taken more than once, and stop on
a pool that cannot be drawn. Write a v2 Special Education reading that states
the lab course as a 4-credit pool from the Physical and Natural Sciences list;
its packet is already in the store.

## D19 — A compiled board plans past eight semesters when a chain of upper-division courses starts in semester 5
**Severity:** low, Degree Explorer only. **Found:** 2026-12-05. **Affects:**
`upper_level_from_semester` (5 on every plan in
`institution/unm/degree_drafts/degree_roadmap_plans.csv`) and the placement
that follows from it.
**What is wrong:** Nutrition and Dietetics B.S. is planned over 9 semesters
from every math start, with NUTR 428 alone in the ninth. Other boards reach 9
or more, causes not traced: Elementary Education and Special Education dual
license (both starts); Chemical and Nuclear Engineering (from calculus); Civil
Engineering, Computer Engineering, Dental Hygiene and Secondary Education
B.S.Ed. (from intermediate algebra, where the math route adds semesters).
**Reproduce:** `Rscript --vanilla scripts/compile-degree-interpretations.R
--root "$CEDAR_DATA_DIR"/catalog-normalizations/unm --analysis <analysis>`:
the Nutrition and Dietetics preview reads "Semesters: 9 draft", with CHEM 301
in 5 and NUTR 428 in 9.
**Cause:** No 300-level course starts before semester 5 (400-level, 6).
Nutrition's chain is CHEM 301 → NUTR 344 → NUTR 305 → NUTR 427 → NUTR 428, so
CHEM 301 waits for semester 5 though its requisite, CHEM 1225, is done in
semester 2.
**Fix:** Needs a decision. Either a course whose requisites are all met may
start before the boundary, which then applies only to elective slots and
courses with no requisite; or the boundary stays and a program whose own chain
is that long shows a ninth semester.

## D20 — A completion program's credit from elsewhere is drawn as elective tiles across eight semesters
**Severity:** moderate, Degree Explorer only; the total (120) is right.
**Found:** 2026-12-05. **Affects:** `compile_degree_interpretation()` and
`assemble_compiled_degree_board()` (`R/branches/degree-compiler*.R`); the
board `nursing-rn-bsn-2026`.
**What is wrong:** A licensed nurse completes the R.N. to B.S.N. in about a
year. The board shows eight semesters, with 18 elective tiles standing for the
55 credits granted for the associate degree and license already earned.
**Reproduce:** Open the R.N. to B.S.N. board in Degree Explorer, or run
`scripts/compile-degree-interpretations.R` with `--analysis` and read its
"Board tiles".
**Cause:** The compiler has no idea of credit a student arrives with. It draws
the 55-credit pool as unlisted electives, planned from semester 1.
**Fix:** Decided (the maintainer, 2026-12-05): one "credit brought in" block
outside the semesters. The reading would mark such a pool, as `gen_ed_pools`
marks a Gen Ed pool.

## D21 — The local app's R process is killed for memory in a long browser run
**Severity:** moderate for testing on this Mac, none for readers (production's
container has 7.75 GiB and held 3.37 on 2026-12-20). **Found:** 2026-12-08.
**Affects:** the local `cedar-shiny` container (3.83 GiB) and any long run of
suites against one process.
**What is wrong:** The suite in hand fails with "Execution context was
destroyed", "detached Frame" or "the CEDAR app reloaded itself", which reads
like a broken page. `docker inspect` gives `OOMKilled=true`, and the suite
passes on a fresh process. Killed so far: `dfw-rates` (sixth or seventh in a
run, at the run for spring), `reports-smoke` (at Downstream, Dept Trends,
Coming Back, Pathways' population audit, Course Dynamics Retention),
`course-cohort` (sixth), and `downstream-glance` alone on a new process. Short
of a kill, the app stops answering: `course-picker` timed out at 3.31 GiB
(2026-12-31) and passed after a restart. The whole report tour
(`reports-smoke`, `all`) has not passed on one process here since 2026-12-26;
its last two steps run only in that scope.
**Reproduce:** Start the local app and run those suites one after another with
`node tests/e2e/<suite>.test.mjs`, sampling `docker stats`.
**Cause:** not established. A start holds 2.8 to 3.4 GiB with pages built
ahead and about 2.2 without; two starts of the same code differ by up to 0.5
GiB, so one reading shows nothing about a change. Course Dynamics' retention
scope adds about 1.3 GiB, and a similar-students comparison 0.7 to 0.9 GB.
**Workaround:** Restart the app between suites once its container is over 80%
of its limit (`docker stats`). `./run-tests.sh` does not do this itself.
**Fix:** Done when the runner restarts the app at a stated share of its
memory, with a time limit on each `docker` call, and the whole tour passes
here in parts that leave no step out. To find the cause: read the process's
memory at each `[preload]` line over three starts, and across DFW Rates' run
for spring.

## D22 — Browser suites act on a page before the server has redrawn it
**Severity:** low for readers; random failures cost reruns and hide real ones.
**Found:** 2026-11-26. **Affects:** `tests/e2e/lib.mjs`, `reports-smoke`,
`later-course`, `course-cohort`, `course-impact-covariates`,
`downstream-glance`, `fresh-start`.
**What is wrong:** `waitForIdle()` returns after 600 ms with nothing busy. It
cannot tell a server that has finished from one that has not started, so a
step that sets a control and then reads can read the old page. Open cases:
- `reports-smoke`, Dept Trends: a tab clicked just after a department change does not take. `clickSubTabIn()` clicks once and never checks that the tab opened.
- `later-course`: with every term type ticked, the term table is read before it redraws (`setInput()`, `waitForIdle()`, `readReactable()`).
- The five suites that set `cr_course` by `setInput()`: on a first session after a restart, the box's own start-up can clear the value.

**Reproduce:** Intermittent; no exact steps.
**Not ruled out, and a page defect if so:** Dept Trends' "Taught by" buttons
are drawn in a `renderUI()`, and a redraw could reset a reader's choice to
"all". That step now waits for the list, and its timeout message tells the two
apart.
**Fix:** Done when:
- `clickSubTabIn()` waits for the tab it clicked to be the active one;
- `lib.mjs` has one helper that loads a Course Dynamics course and waits for the box to hold it, and every suite uses it;
- `later-course` waits for a row of another term type before it reads, and passes five runs in a row;
- `pr-checks.yml` uploads `/tmp/cedar-smoke-*.png` from a failed step.

## D23 — Pages not built ahead outlast the browser suites' limits on the local app
**Severity:** low; production builds these pages ahead, and both suites pass
there or with `cedar_preload_pages <- TRUE`. **Found:** 2026-12-26.
**Affects:** `page-loading` and `run-buttons` on an app that builds nothing
ahead, as this Mac's does by the maintainer's choice.
**What is wrong:**
- **DFW Rates:** the two Who Struggles charts stand empty for about a second with no overlay over them. This half is the page's.
- **College:** Arts & Sciences takes 111 to 145 seconds to build, and the suites give up at 120.
- **Course Pairs and Retention** each passed 120 seconds once, and Dept Trends its 90 on a heavily loaded machine. Which page fails changes from run to run, so one failure at 120 seconds says nothing about the change under test: run the suite alone on a restarted app, then on the commit before.

**Reproduce:** Set `cedar_preload_pages <- FALSE` in `config/shiny_config.R`,
`./rebuild-and-test.sh`, then `node tests/e2e/page-loading.test.mjs` and
`run-buttons.test.mjs`.
**Cause:** For DFW Rates (suspected, read from the code): a `renderUI()`
places both charts, and the overlay waits at most five seconds for such a
chart once the server is quiet (`PENDING_CAP_MS`, `R/modules/ui-helpers.R`).
For College, not found: swapping (the container held 3.4 of 3.8 GiB) or the
size of the college.
**Fix:** Done when both suites pass on an app that builds nothing ahead, or
say at their start that they need one with its pages built ahead and stop.

## D24 — A loading overlay stayed up once over a Repeated Courses page that had finished
**Severity:** not rated; seen once, not known on production. **Found:**
2026-12-28. **Affects:** the loading overlay's shared code
(`R/modules/ui-helpers.R`); seen on Repeated Courses, local app.
**What is wrong:** In the `repeated-courses` suite, after three other suites,
Show Repeats was pressed for Mathematics, not built before. The server logged
the result in 5.4 seconds. The suite gave up at 180 with `shiny-busy=false,
pending: none, overlay up: repeated_courses-load-loading-overlay`.
`data/client_render_timing.csv` has no row for the run, so the browser never
reached `finalizeMeasurement()`, rather than closing and reopening. The
container held 3.35 of 3.8 GiB. An earlier overlay that stayed up had the same
symptom, and its fix was in the code that ran.
**Reproduce:** Not reproduced: four more runs of the suite (reading the saved
result) and eleven departments built for the first time, eight with the
ranking changed first, did not show it.
**Cause:** Not found. A guess, not ruled out: the close is asked for through
two `requestAnimationFrame()` calls with no timer behind them, so a browser
that stops painting would leave the overlay up.
**Fix:** If it returns, record the shiny:busy and shiny:idle events, the
overlay's messages, and the frames asked for and run, before changing the
shared code.

## D25 — The runner's timing snapshot fails when a stub stage takes ten minutes
**Severity:** low; a test fails for no fault. **Found:** 2026-12-22.
**Affects:** `tests/testthat/test-ci.R`.
**What is wrong:** On a busy machine the test fails with "Snapshot of code has
changed": the lines `app responds at http://localhost:3838/` and `in all` are
one space narrower than the snapshot. The file run alone passes.
**Reproduce:** Put a ten-minute stage in the stub run's history by hand, or
run the test while the machine is busy enough that "app responds" passes ten
minutes.
**Cause:** `steady()` rewrites each duration `[0-9]+:[0-9]{2}` to `m:ss` but
leaves the runner's padding, so `   0:05` and `  10:05` come out with
different numbers of spaces in front.
**Fix:** Done when `steady()` masks the padding with the duration (for example
`" *[0-9]+:[0-9]{2}"` to a fixed-width `m:ss`) and the snapshot is accepted
once.

---

## D28 — The Dept Dashboard's Low Enrollment Review lists one crosslisted class on several rows
**Severity:** low. **Found:** 2027-01-01. **Affects:** Dept Dashboard > Low
Enrollment Review. Courses > Low Enrollment lists a class once.
**What is wrong:** `build_low_enrollment_review()` (`R/branches/enrl.R`,
projection model source) returns a row for each section of a class crosslisted
within one subject, each carrying the class's size. Spring 2027, Albuquerque
and online, pulled 2026-12-26: Electrical and Computer Engineering's review
holds 27 rows for 19 classes, Anthropology's 11 for 8.
**Reproduce:** `get_dashboard_enrollment_flags()` for ECE; count its rows by
term and `crosslist_group`.
**Fix:** Show a class once as the page does (`.low_enrollment_classes()` in
`R/features/low-enrollment.R`), from a helper both read.

## D29 — Low Enrollment hides a small class whose home listing has no students
**Severity:** medium; a small class is missing with no sign of it. **Found:**
2027-01-01. **Affects:** Low Enrollment at its standard settings.
**What is wrong:** "Smallest section listed" is meant to drop sections nobody
is in. `build_low_enrollment_alerts()` (`R/branches/enrl.R`, projection model
source) tests `enrolled`, the listing's own students, not the class. In Spring
2027 (Albuquerque and online, pulled 2026-12-26) that hides 15 listings whose
class has students.
**Reproduce:** Run with Smallest section listed at 0 and keep the rows with
`enrolled == 0` and `total_enrl > 0`.
**Fix:** Test the class (`.alert_enrl`).

## D30 — Low Enrollment's Prior History shows later terms
**Severity:** medium for a past term; the latest term is right. **Found:**
2027-01-01. **Affects:** Prior History on Low Enrollment.
**What is wrong:** `build_low_enrollment_alerts()` leaves out only the latest
chosen term and caps history at `cedar_current_term`, not at the row's own
term. Fall 2024 HIST 491 shows Sp25, Fa25, Sp26 and Fa26 as prior. With two
terms chosen, the earlier one's row lists itself.
**Reproduce:** Run Fall 2024 for HIST.
**Fix:** Keep only terms before each row's own term.

## D31 — Low Enrollment's cutoff is not what the page says
**Severity:** low. **Found:** 2027-01-01. **Affects:** Low Enrollment.
**What is wrong:** The page lists a class up to a quarter above its minimum,
but the limit is rounded up: 7 against 5 (140%) and 13 against 10 are listed,
53 of 1,196 classes in Spring 2027 (Albuquerque and online, pulled
2026-12-26).
**Reproduce:** Keep the run's rows with `total_enrl > 1.25 * .threshold`.
**Fix:** Compare with the unrounded limit (`R/branches/enrl.R`, projection
model source).

## D32 — A class taught on two campuses at once is two classes, each the size of both
**Severity:** not measured; it matters where class sizes are added across
campuses. **Found:** 2027-01-01. **Affects:** every reader of
`crosslist_primary`, `crosslist_role` or `total_enrl` over more than one
campus. Checked only on Low Enrollment, which names a class by term and group
(`CROSSLIST_CLASS_KEY`).
**What is wrong:** The registrar's crosslist code is one class within a term.
The transform groups by term, campus and code, so a class with a main-campus
section and an online one has a primary section on each campus, and each
carries `total_enrl` for the whole class. Spring 2027, pulled 2026-12-26: 23
of 751 active codes are on both ABQ and EA, each with a course code in common
across the two, and in 22 the total on every row is the sum over both
campuses. A reader that adds home sections' `total_enrl` over the two counts
those classes twice.
**Reproduce:** Active Spring 2027 sections with a `crosslist_group`, grouped
by the code alone: count the campuses.
**Fix:** Decide what such a class is to CEDAR: one class with one home, or a
class a campus with its own students. `test-architecture.R` holds the
transform's key to campus, so the present grouping is a decision, not a slip.

## D33 — Course Dynamics shows no students for a course on the excluded list
**Severity:** medium; a course a reader can pick comes up empty. **Found:**
2027-01-01. **Affects:** Course Dynamics, for the 446 codes in
`excluded_courses.csv`.
**What is wrong:** `get_course_data()` (`R/features/course-report.R`) sets
`uel = TRUE`, which drops the picked course's own rows with the list's, and
the course box offers every course. Pulled 2026-12-26:
`get_course_crosslist_classlist_enrl()` returns no row for BIOL 1110L, which
has 220 registered students in Fall 2026, nor for ECE 699 or MUSC 1511. On
the page, ECE 699's Overview sections stand empty and nothing says why.
**Reproduce:** Pick ECE 699 on Course Dynamics.
**Fix:** Decide: show a picked course whatever the list says and keep the list
for the other courses the page names, or leave listed courses out of the box.
The first reaches `get_course_section_history()` and
`get_course_crosslist_family_sections()` (`R/branches/enrl.R`, projection
model source), which apply the list too.

# Enhancements

### Enhancements: a decision or a source

**E1 — Three terms' class lists carry no status dates.** Fall 2024, Spring
2025 and Summer 2025 were pulled before the Class List report carried
Registration Status Date, so `calc_first_day_enrl()` returns `NA` and
projections cannot judge saturation or capacity reached for them. They hold 40
of the 215 Spring 2027 past forecasts and 60 of the 242 Fall 2027 ones (19%
and 28% of the error). `class_list_status_date_coverage()` lists the terms.
The same download is the check D2 asks for. *Done when:* the three terms are
re-pulled from MyReports with the current report definition, parsed and
transformed, coverage is complete from `projection_history_start_term` on, and
both projection bundles are rebuilt.

**E2 — Two branch units are named for something they do not teach.** In
`units.csv`, MAS is "Medical Administrative Specialist" and STIN "STEM
Integration"; every MAS section in the data is massage therapy at UNM-Taos and
every STIN section structural integration (the courses MASS and SHIN
renumbered in Fall 2026). The names were proposed from the codes, so any page
that names the unit (Dept Trends, Courses Taken) shows the wrong discipline.
*Done when:* each AD unit's name is checked against the titles it taught, MAS
and STIN first.

**E3 — Did Passing It First Help? measures its two groups at different
points.** `get_course_sequence_effect()` (`covariate_terms`,
`R/cones/course-sequence-effect.R`) reads credits and GPA entering the first
course for one group and entering the later course for the other. For a
first-semester course, credits entering is therefore the largest difference by
construction, and matching on credits pairs unlike students. The page says
where each group is read, not that the difference follows from it. *Done
when:* it is decided whether both groups are read entering the later course,
and the cone, its matching and the page follow the decision.

**E4 — Degree Explorer's Liberal Arts map leaves out students Pathways counts
with it.** `program_code_history.csv` confirms LIBA → LAIS and FLIB → FLAI as
one renamed program, so Pathways lists them as one. The compiled board's row
in `degree_reading_catalogs.csv` carries only `BA-LAIS-US|BA-FLAI-US`, and its
note says LIBA students are not on the map. *Done when:* it is decided whether
students still declared under LIBA or FLIB are planned on the 2026–2027 map or
on the catalog they entered under, and the catalog row (or a second board)
follows.

### Enhancements: one count or rule written more than once

**E5 — Low Enrollment's schedule view judges a rounded average.**
`get_enrollment_concerns()` (`R/branches/enrl.R`, projection model source)
returns `avg_enrl` rounded to one decimal, and `.low_enrollment_row_bands()`
(`R/features/low-enrollment.R`) compares it with the threshold. A course
averaging 11.96 against 12 becomes 12.0 and lands in the at-or-over band
instead of "watch". *Done when:* the function returns the unrounded average
and the table rounds for display only.

**E6 — Retention cohorts include concurrent-enrollment students.**
`get_retention_comparison()`, `get_retention_trend()` and
`get_course_persistence()` take every registered student, so a branch course
filled by dual-credit high-school students reports their return pattern as the
course's (Gallup's Fall 2023 FYEX 1110: 35 students, all concurrent
enrollment, back at 37% in spring and 97% the next fall). The pages say the
cohort is everyone registered; that is disclosure, not the fix. Course
Dynamics' Retention tab and the hidden Explore retention module have no
classification control. *Done when:* each retention view takes a
classification scope through `cedar_student_terms$student_classification`, and
a cohort's concurrent-enrollment share is shown beside its rate.

**E7 — Two sections of Retention disagree on whether the first entering class
can be read.** Still Here, and Moving Forward? treats the class entering in
the class lists' first term as readable (`trusted`,
`R/cones/entering-class-retention.R`), since the record calls those students
first-time. Summer and Staying on Pace (`get_summer_after_spring()`) reads
`timeline_valid` alone, FALSE for that class, so it has no bar and its
students count as not readable. *Done when:* `get_summer_after_spring()`
carries the same exception, or the page says why the two differ.

**E8 — Open Seats groups delivery codes itself and calls hybrid
face-to-face.** `normalize_inst_method()` (`R/cones/seatfinder.R`) turns
`ENH`, `HYB` and `"0"` into `f2f`: institution codes in platform code, hybrid
counted as in person, and a blank method left blank where Course Formats reads
it as in person. The shared home is `attach_section_format()`
(`R/branches/section-formats.R`) over `section_formats.csv`.
`compress_aop_pairs()` (`R/branches/enrl.R`) also tests `"MOPS"` by name.
*Done when:* Open Seats groups through `attach_section_format()`, or its page
says why it differs, and the managed-online test reads a name from the
institution's files.

**E9 — Two "similar students" comparisons leave out the comparison group's own
error.** `.course_pair_verdict()` (`R/cones/course-pair-dfw.R`; Course Pairs,
Harder Together) uses `se = sqrt(e (1 - e) / n)` with the expected rate `e`
treated as known, though a cell counts with one comparison student (`n_without
> 0L`). The z of 3 is therefore reached more easily than the chance count
assumes. `get_course_similar_students()` has the same form with a floor of 5 a
cell. `docs/methods/statistics.md` states both as lower bounds. Two-sample
form: `sqrt(e (1 - e) / n + Σ n_c² r_c (1 - r_c) / m_c / n²)`. *Done when:*
both count that error (or use a cell floor that makes it negligible), the
lists and chance counts are rechecked on real data, and the methods page says
which.

**E10 — Two ways to read a course's students in their other courses.**
`get_course_similar_students()` (Course Dynamics) compares takers with
non-takers by term, home campus, high-school GPA band and time status;
`get_dfw_other_course_gaps()` (DFW Rates) by term and GPA band, on teaching
campus. They rank differently: the first puts introductory courses on top
(ENGL 1120, PSYC 1110), the second placement and support courses (ENGL 1110X,
FYEX 1030). Course Pairs has a third, `.course_pair_usual()`, course by
course; if they are made one, that reference is the one to keep. *Done when:*
DFW Rates reads the similar-students cone with an entering-GPA cell and a
teaching-campus grain, or the two stay apart with their questions named.

**E11 — Course Pairs counts a retake like a first attempt.**
`get_course_pair_dfw()` reads every graded attempt. Where students taking A
without B are mostly retaking A (a lecture whose lab they already passed),
they fail more, and the gap reads larger than anything the pairing does; the
same can run the other way. `docs/methods/course-pairs.md` lists it as a
limit. Waits on the College controls (ROADMAP). *Done when:* the lists are
compared using first attempts only on both sides (from `cedar_attempts`) and,
if they change, the page reads first attempts and says so in How this is
counted.

### Enhancements: what a page shows or says

**E12 — Scope notes are missing where same-looking numbers differ.** Term
scope, campus scope, crosslists, census or final enrollment, current-term
exclusion, and the grade edge. *Done when:* each such place has a visible
note.

**E13 — The usage overview is not yet glanceable.** Admin > Data & Usage's
usage overview (`output$usage_overview_ui`, `server.R`) should lead with key
counts, unique users, departments, active tabs and trend. It now opens with a
row of cards for sessions, reports, tab views, errors, downloads, top
department and top course; CEDAR logs browser sessions, not users. *Done
when:* the overview leads with key counts, unique users, departments, active
tabs and trend, with detail behind it.

**E14 — Bare headings.** `test-architecture.R` allows 17 `h3()`–`h6()` in 7
files, and the count may only go down. *Done when:* each is `subtab_header()`,
`dashboard_section()`, `dashboard_subsection()` or `section_heading()` with
its one-sentence description.

**E15 — Pathways' heatmaps are hard to read.** Long course labels and dense
course-to-major views. *Done when:* labels are readable at the default size.

**E16 — Enrollment lifecycle labels differ by tab.** The same class-list count
has different names: `census_enrl` is "Census" or "Census Enrollment" in
`server.R`, "Enrolled" on Waitlists and "Students" on the Regstats screens.
`first_day_proxy` (`registered + dr_all`, `R/branches/enrl.R`) counts everyone
ever registered, so its name misleads beside the dated `first_day_enrl`
(`calc_first_day_enrl()`). *Done when:* each lifecycle column has one label,
from `docs/_data/definitions.yml`, everywhere it is shown, and
`first_day_proxy` has an ever-registered name.

**E17 — Count and rate columns are formatted per tab.** The rule is whole
counts with separators, rates at one decimal and an em dash for unknown;
`cedar_count_coldef()` and `cedar_percent_coldef()` (`R/modules/ui-helpers.R`)
carry it. Projections' count columns and other tabs' tables still format their
own: Open Seats prints DFW % at two decimals, and the Dept Dashboard's
credit-hour shifts print `-12%` beside `-18.3%`. The projections browser suite
reads some count cells with `parseFloat`, which breaks on a separator. *Done
when:* every count and rate column uses the shared definitions, and the
browser checks read the number, not the text.

**E18 — Method text leads the page instead of the finding.** The pattern is
settled (shiny-modules.md, "Explaining a section") and most pages follow it.
What is left is the open blue boxes counted in `test-architecture.R`: 13 in 5
files. *Done when:* the count is zero: every section is title, one plain
sentence, the method behind its link, then the result, and an open box appears
only for a caveat that changes the reading.

**E19 — Per-term charts do not all use the Term types control.** The pattern
is a checkbox group in the section, Fall and Spring ticked, Summer opt-in.
Exceptions: Gen Ed puts it in the top filter stripe; Course Dynamics >
Overview has an All / Fall / Spring / Summer radio; Rollcall draws Fall and
Spring side by side; Dept Trends' Headcount, Credit Hours and Enrollment have
none, so summers read as collapses (Credit Hours' College Comparison index
falls from about 100 to near 0). Dept Trends' charts are cached: bump
`cedar_dept_cache_version`. *Done when:* every per-term chart uses the
control, defaulting to Fall and Spring, placed in its section.

**E20 — Filter bars disagree.** Pathways spells campus as `cedar_programs`
does ("Albuquerque/Main") where other pages say ABQ (U46); empty states do not
follow one pattern; and at 1,024 pixels wide the section pages' bar
(`cedar_section_scope_inputs()`) does not wrap, so the page scrolls sideways.
*Done when:* campus values and empty states follow one pattern, and the bar
wraps on a narrow window.

**E21 — Colours written into R code do not follow dark mode.** A hex value in
an R function stays as drawn for a white page. `test-architecture.R` allows 75
in 17 files, a count that may only go down; `pathways.R`, the
`cancellations.R` module and `retention.R` hold the most. Trace colours
(near-black lines and labels) and the sparkline strokes in
`R/modules/ui-helpers.R` are not checked in the dark. *Done when:* each is a
CSS class reading a token, and a dark screenshot of each page shows no
light-mode colour.

**E22 — Retention follows an entering class in two sections that each choose
their own students.** "Each Entering Class, Semester by Semester" and "Still
Here, and Moving Forward?" both read `get_entering_class_retention()` and sit
one after the other with different student choices, so a first-time fall
class's 3rd and 5th semester shares are drawn twice. One control cannot serve
both as they stand: the pace split has no meaning for "everyone new", needs a
transfer student's credits, and is built for fall classes. *Done when:* one
choice of who a class holds drives both, with the pace section saying which
choices it cannot split, or the first section's lines become the totals of the
second's bars.

**E23 — A line with no trend reads the same whether it holds steady or
swings.** `compute_rate_trend()` says "steady" for any slope within its error,
however far the terms scatter. `trend_verdict()` (`R/lists/trend_words.R`)
splits that into steady and up and down at `CEDAR_TREND_SWING_POINTS` (5), and
only Holds reads it. Left: Retention's sparkline titles and its How Often
Students Come Back sentence, and the direction label ("Steady") on DFW Rates
and Course Formats. The split sits outside `R/trunk/utils.R` because that file
is projection model source. *Done when:* every page that names a trend reads
the split, no page says "Steady" for a line whose scatter it has not read, and
a three-term line's scatter is read (`resid_sd` is NA under four terms).

**E25 — Coming Back's Over Time lines compare a course with students at other
class standings.** `get_dept_retention_trend()` narrows the department,
college and UNM lines to the course's level band and campus, not to its
students' standing: the lower-division line counts juniors, seniors,
non-degree and concurrent students, while a first-year course is mostly
freshmen. Return differs by standing, so part of each gap is who is counted;
measured, it understated some courses' gaps and overstated others'. Check with
`student_term_group(by = "classification")`, weighting each line to the
course's mix. *Done when:* the page compares students at the same standings
(lines weighted to the course's mix, or a Classification control over all four
lines) and says whom each line counts.

**E26 — A page's terms are chosen four ways.** The Term multi-select in
`cedar_section_scope_inputs()` shows raw values and codes;
`cedar_rate_scope_inputs()` has From, To and one Term type; Term types
checkbox groups are written by hand in `later-course.R`, `course-topics.R`,
`dept-trends.R` and `gen-ed.R`; `cedar_terms_input()` (Against Non-Takers) has
a reader's labels. `c("fall", "spring", "summer")` is typed in many files.
*Done when:* the section bar takes its choices and labels from
`cedar_term_choices()`, the checkbox groups come from one builder, and the
term types are one constant in `R/lists/`.

**E27 — At a Glance's Coming Back card can leave out students its table
counts.** The card reads `cr_persistence_reactive()` (`server.R`), which runs
`get_course_persistence()` with `min_n = 5`, so a result with fewer than 5
students on a campus is dropped from its counts. By Classification and Group
by Group run with `min_n = 1` and guard their rates in the view. For a course
with such a result, the card's two "of N" do not add to the table's Students
column. *Done when:* the card counts every student and withholds a rate, never
a count, under its minimum.

**E28 — A status word in a table is drawn as a pill four ways.**
`cedar_tone_pill()` (`R/modules/ui-helpers.R`) is the shared one.
`priority_badge()` in `server.R` and Open Seats' Likely
(`R/modules/seatfinder.R`) build inline styles from the same tokens;
Projections' `.projection-axis--*` and `.projection-flag--warn`
(`www/cedar-custom.css`) use hex values, so they stay light in dark mode.
*Done when:* each is `cedar_tone_pill()`, or a class that reads the same
tokens where its shape differs.

**E29 — Charts behind a switch may still change scale with it.** These redraw
from a radio without a shared range: Retention's stage headline
(`stage_entry`, `stage_started`), summer pace (`pace_started`, `pace_step`,
`pace_summer_year`), bands (`band_by`) and entering classes (`entry`); Coming
Back group by group (`by`); Course Formats' rate chart (`cf_axis`); Concurrent
Courses by Major and the instructor gap (`term_type`); Pathways' tenure chart
(`mc_tenure_arrival`). A switch between two measures is two charts and exempt.
*Done when:* each takes its range from every choice's values
(`shared_axis_range()`), or says why it is exempt.

**E30 — A signed gap in points is formatted by hand in many files.**
`sprintf("%+.1f", x)` is written in 22 files (`grep -rl 'sprintf("%+.1f' R`),
some showing a hyphen for a negative gap and some a minus sign. `fmt_points()`
(`R/trunk/display-format.R`) is the formatter; `gap_takeaway()` and
`.holds_gap_figure()` already read it. *Done when:* `fmt_points()` serves
each, and the pages agree.

**E31 — How to read a chart is in the wrong place on many pages.** The rule is
one hedged sentence over the chart (`cedar_chart_hint()`), with what each mark
is on the legend. It is still in a fold under the chart on College, Regstats
("How to read these charts") and Against Non-Takers, as may be any other
`info_panel()` under a dumbbell, tick, hollow mark or range, and in "How this
is counted" slots that open "Each dot is", "Each line is" or "Each bar".
Retention's bands fold explains tables, so it stays. Go page by page, each
with its browser suite. *Done when:* on each such chart the marks are named on
the legend or axis, one sentence over it says what a reading may suggest and
links to a user-guide section, the fold is gone, and every method slot states
only scope, denominator, exclusions, thresholds and edges.

**E32 — Part of term and term are still shown as codes in some lists.** The
College page and the Dept Dashboard are done. Left: the cards' course labels
("FYEX 1110 (EA, 2H)", `regstats_tab_highlights()`, which also tests `"1"` as
a literal) and the hovers on Worth a Look's charts; the "PoT" column
(`cedar_pot_coldef()`) on Waitlists, Open Seats, Cancellations, Enrollment and
Degree Explorer; and Waitlists' term column, whose cells the reconciliation
suite matches. *Done when:* `cedar_pot_coldef()` names the part of term from
`section_formats.csv`, the cards and hovers do the same, and every term column
goes through `fmt_term()`.

### Enhancements: projections

**E33 — Pooling ABQ and EA hides a full online campus in the draft schedule.**
The `abq_ea_course_market` treats online seats as a substitute for in-person
ones, so a draft-schedule "covers" can be wrong for students who want the
online section: in Spring 2026, 11 of 33 courses taught on both had EA full on
the first day while ABQ had 10% or more room. Published rows carry a flag,
from the bundle's `recent_campus_history`; draft-schedule rows do not. Waits
on the Draft tab redesign. *Done when:* each draft-schedule row flags a campus
that was full on the first day while the other had room, without splitting the
forecast.

### Enhancements: Degree Explorer

**E34 — A choice whose every option is in one Gen Ed area still leaves that
area's card.** An open choice never counts toward an area
(`degree_shared_coverage()`, `R/branches/shared-requirements.R`). Civil
Engineering's ECON 2110 or 2120 meets Area IV either way, yet the board also
plans a Social and Behavioral Sciences card and says 6 Gen Ed credits could
not fit. The hand-built Business board's PSYC/SOCI choice does the same. *Done
when:* a choice whose options all belong to one area, each with the area's
credits, counts toward it once, and a choice with any option outside it still
only says it may meet it.

**E35 — The Liberal Arts and Integrative Studies board shows no Gen Ed
cards.** A shared-rules profile names one college rule set
(`read_shared_requirement_bundle()`), and the 2026–2027 rules have none for
University College, which awards `BA-LAIS-US`. Its 60 open credits read as
electives, and its reading may name no Gen Ed pools. *Done when:* the
edition's rules hold a University College set (its requirements, or a captured
page saying it has none), and the board has a profile.

---

# Features

**F1 — Pathways cannot tell a field's B.A. from its B.S.** A population is
chosen by program name or major code, and both are shared: `BA-PSY-AS` and
`BS-PSY-AS` are both "Psychology", `PSY` (11,596 and 3,913 program rows).
Chemistry, Biochemistry, Biology, Anthropology and Film and Digital Arts are
the same. `cedar_programs$program_code` separates them, and each Degree
Explorer map already names its own codes. *Done when:* a Pathways population
can be restricted to one degree's program codes, and a page that pools them
says so.

---

# Upkeep

### Upkeep: a decision or a source

**U1 — Install docs are unverified.** No one has installed CEDAR from the docs
alone. *Done when:* a fresh install has been done from the docs alone, and the
docs corrected.

**U2 — Production needs a cleanup.** The disk is 84% used (4.0 of 25 GB free);
below 2 GB a deploy prunes every image no container is using, mrgather's
included. To clear: `/root/mrgather.pre-checkout-20261129` (50 MB, holds a
copy of mrgather's `.env`; nothing needs it); empty volumes
`mrgather_shared-data`, `mrgather_puppeteer_cache`, `shiny_shared-data`; 1.6
GB of build cache (0.4 GB reclaimable); `/root/.warp` (2.3 GB),
`/root/.vscode-server` (317 MB); `/root/shiny` and `/root/shiny.backup` (99
MB, use unrecorded); 485 unrotated refresh logs in `/var/log`. `/root` is
itself a git work tree, so `git` in a non-checkout folder under it answers for
that repository. *Done when:* each item is removed, rotated, or kept with its
reason in `droplet-installation.md`.

### Upkeep: one count or rule written more than once

**U3 — Grade-distribution buckets live outside the grade constants.** The
A/B/C/D/F/W buckets are inline in `get_grade_distribution()`
(`R/branches/course-attempts.R`). *Done when:* they are named constants in
`R/lists/grades.R` beside the DFW sets.

**U4 — Census and term type derived by hand.** Three are left: the census sum
in `R/branches/enrollment-projection-inputs.R` (projection model source, so it
changes with a model version), and the term's last two digits read by hand in
`R/branches/relative-terms.R` and `R/cones/course-adjacency.R`. *Done when:*
they use `add_census_enrl()` and `add_term_type_col()`.

**U50 — A crosslisted class's sections are looked up three ways.**
`crosslist_class_listings()` (`R/branches/crosslist-classes.R`) returns every
active section of a class, for Low Enrollment. `seatfinder_shared_listings()`
(`R/cones/seatfinder.R`) and the `listings` frame inside
`attach_enrollment_section_counts()` (`R/features/enrollment.R`) each read the
schedule for the same sections their own way, by campus. *Done when:* both
read the branch helper, or say why a class on their page is one campus's
(D32).

**U5 — `max(term)` uses to review against the right-edge policy.** Many are a
legitimate per-student latest term, but are not marked. `test-architecture.R`
allows 52 lines in 23 files. *Done when:* each line is replaced by an edge or
carries `MAX-TERM-OK:` and its reason, and the allowances are empty.

**U6 — Regstats restates its default thresholds.** `R/features/regstats.R`
writes the default list twice (`get_dashboard_regstats_thresholds()` and the
run path), and when `cedar_regstats_thresholds` is missing it prints a WARNING
and runs on that copy instead of stopping. Only the chronic fill rate reads a
shared value (`CEDAR_NEAR_FULL_FILL`). *Done when:* the defaults live once and
a missing configuration stops loudly.

**U7 — The excluded-course list is matched by code outside the keyed
readers.** `excluded_courses.csv` names codes. Tables keyed on `course_id` go
through `drop_excluded_courses()` / `excluded_course_ids()`
(`R/trunk/filter.R`); tables read by code still match by code, so SOC 699
stays in where the list names only SOCI 699, and a keyed table filtered to a
few terms first finds only the codes those terms carry. *Done when:* the list
is resolved through the course dimension once at load
(`resolve_course_codes()`), and every exclusion compares ids with ids.

**U8 — Two readers still classify the class list instead of reading
`cedar_attempts`.** `next_term_persistence()` (`R/cones/course-outcomes.R`)
rebuilds outcomes that `outcome_category` stores. `R/cones/stopout.R` keeps a
class-list path (`classify_outcomes()`) only tests reach, and filters attempts
itself (`.stopout_attempt_outcomes()`). `classify_grades()` has no caller but
a test. `build_student_terms()` (runs before `build_attempts()`) and
`prepare_projection_student_inputs()` (model source) stay.
`test-architecture.R` allows the four files one call each. *Done when:* both
read `cedar_attempts` through `prepare_course_attempts()` and
`attempt_outcome_flags()`, the class-list path and `classify_grades()` are
gone, their tests run on `test_attempts`, and the two remaining callers each
say why.

**U9 — A DFW rate is computed by hand, each with its own floor and rounding.**
`100 * n_dfw / n` with a small-cell guard is written out across cones,
branches and features; `test-architecture.R` allows 23 lines in 13 files, six
or so of them a share or a statistic built on a rate, and does not see the
local helpers `rate_or_na()`, `ratio()` and `safe_pct()`.
`get_course_outcome_rates()` rounds to two decimals because its pages display
the rates as they come. *Done when:* one trunk helper (a rate with a floor, NA
under it, never rounded) computes each, every display rounds for itself, and
`get_course_outcome_rates()` returns `summarize_attempt_outcomes()`' rates
unrounded.

**U10 — Against Non-Takers standardizes to its comparison's rates by hand.**
`get_course_similar_students()` computes the rate its takers would have at the
non-takers' rate in each cell (term, home campus, high-school GPA band, time
status) with its own guards and standard errors. Prepared for It uses
`standardize_rate()` through `comparison_closeness()`
(`R/branches/comparison.R`), on different measures. *Done when:* both cones
call one branch function that returns the covered count, the expected value
and its error, and Prepared for It reads the same cells and the same alike
check.

**U11 — Readers of `student_population` each match its labels.**
`student_term_entry_type()` and `classify_origin()`
(`R/branches/population.R`), `.recode_population()`
(`R/cones/population-trend.R`) and `R/modules/pathways.R` (`grepl("transfer",
...)`) each carry their own patterns for Banner's labels. *Done when:* one
branch function recodes the label, the labels it reads are an institution
file, and the others call it.

**U12 — The list of MyReports reports is kept in three places.**
`R/data-parsers/report-specs.R` (parser), `scripts/report-registry.sh` (shell
scripts) and `REPORT_HANDLERS` in mrgather, a separate repository.
`test-data-update-pipeline.R` holds the first two to each other; nothing
checks mrgather's but its own refusal of an unknown code. *Done when:* one
file is the list and the others are generated from it or read it, mrgather's
included.

**U13 — A page's student scope (level, home campus) is written by hand.**
`scope_student_terms()` (`R/branches/student-terms.R`) is the shared one. Left
outside it, each with its own handling of `enrolled` and a missing level:
`entering_students()`, `get_course_cohort_effect()`,
`get_course_similar_students()`, `course_cohort_gen_ed_candidates()`,
`course_cohort_context_defaults()` and `retention_scope_facts()`.
`test-architecture.R` allows 11 lines in 8 files; those in `population.R`,
`headcount.R` and `major-change-detection.R` scope declarations and stay.
*Done when:* each reads through `scope_student_terms()`, or its header says
why its scope differs.

**U14 — The degree report's name for a bachelor's degree is written in three
places.** `"Baccalaureate Degree"` is a default in
`R/branches/data-anomalies.R` and `DEGREE_CREDITS_AWARD_CATEGORY` in
`R/cones/degree-credits.R`; `get_gen_ed_grad_profile()` matches
`"Baccalaureate|Associate"`. The fixture says both `"Baccalaureate"` and
`"Baccalaureate Degree"`, so Graduation > Past 120 Credits shows few or no
graduates on the synthetic institution. *Done when:* award categories and the
level each belongs to are read from one institution file, the three readers
name a level, and the fixture's rows carry the report's label.

**U15 — The minor declaration types are written by hand beside their
constant.** `HEADCOUNT_MINOR_TYPES` (`R/branches/headcount.R`) names them;
`c("First Minor", "Second Minor")` is also typed in
`R/features/dept-dashboard.R`, `R/trunk/utils.R` (projection model source) and
the transform. *Done when:* each reads the constant, moved to `R/lists/`.

**U16 — A course level's label is typed by hand in many files.** "Lower",
"Lower div", "Lower division" and variants are written in `dept-trends.R`,
`observed-course-paths.R`, `pathways.R`, `low-enrollment.R` (module and
feature), `course-report.R`, `dfw-dashboard-view.R` and `college-page.R`, and
in `THIS_TERM_LEVELS` and `COURSE_FORMAT_LEVELS`; the section bar's Level and
Against Non-Takers show the raw values. `CEDAR_COURSE_LEVEL_LABELS`
(`R/lists/institution_files.R`) exists, read only by
`R/branches/credit-hours.R`. *Done when:* that one constant serves each.

**U17 — Each page shapes its own lines for `plot_rate_lines()`.** A line per
group beside a dotted line for everyone is built separately in
`dfw_group_line_rows()` (DFW Rates, Course Formats),
`prepare_drops_where_plot_data()`, `prepare_holds_glance_plot_data()` and the
College page's `college_line_*` readers. `dfw_group_line_rows()` reads
`dfw_pct`, `n_dfw` and `n_attempts` by name, so it cannot be extended without
changing its callers' columns. *Done when:* one builder takes a series, the
group column, the rate with its `k` and `n` columns, and the reference series,
and each page calls it.

### Upkeep: what a page shows or says

**U18 — Metric explanations are duplicated.** The same explanation is written
in more than one place instead of the shared records. *Done when:* each
reconciled analysis's explanation lives in `docs/_data/definitions.yml`, with
only run-specific scope notes local.

**U19 — Inline styles.** `test-architecture.R` counts `style =` given a fixed
string: 55 in 7 files, and the count may only go down. A style built from a
value (a bar's width) is not counted. *Done when:* each is a shared helper or
a CSS class, one tab at a time.

**U20 — A first letter is capitalised by hand in nine files.**
`paste0(toupper(substr(x, 1, 1)), substring(x, 2))` is in
`population-course-pressure.R`, `dfw-dashboard-view.R`,
`course-section-spread.R`, `holds-leaving-view.R`,
`enrollment-projection-plan.R`, `enrollment-projection-view.R`,
`retention-dashboard.R`, `degree-compiler-board.R` and `ui-helpers.R`. *Done
when:* one trunk helper does it, not in `R/trunk/utils.R` unless a projection
rebuild is planned; a projection file that is model source changes with one.

**U21 — Trends are still computed for lines no page words.** Chart legends no
longer give a trend verdict, but the `direction` is still carried on the rows
of `plot_rate_lines()`'s callers (College, Retention's two sign charts,
Graduation's three groups, Holds > At a Glance) and in `later_course_trend()`,
`course_sequence_trend()`, the format gap's `trend`, the section-spread and
Past 120 Credits lines, and the similar-students panels' verdict. Kept so that
restoring the legend words is one revert; decide once the plain legends have
been looked at. *Done when:* each trend is shown in the table behind its chart
or no longer computed, and no plot row carries a `direction` nothing reads.

**U22 — The changelog notice is switched off and still wired.** `server.R`
holds a once-a-version modal (`CHANGELOG_MODAL_ENABLED <- FALSE`, about forty
lines), and `ui.R` still sends `cedar_last_seen_version` and registers
`cedar_mark_changelog_version`. The What's new link does the job under its own
key (`cedar-changelog-seen`). *Done when:* the modal, its input and its
message handler are removed, or it is switched back on by a decision.

### Upkeep: where code lives

**U23 — Silent fallbacks.** `test-architecture.R` counts every `error =
function(e)` handler that hands back a value without showing, logging or
re-raising the error: 24 allowed in 7 files, none in cones, branches, features
or the data pipeline. *Done when:* the allowance list is empty and only the
sanctioned kinds remain (a module error shown with `showNotification()` or
`handle_error()`, a degenerate statistic returning `NA`, a logged failure in
the logging layer).

**U24 — Business logic in modules.** Lines with `group_by()` or `summarize()`:
`R/modules/pathways.R` 33, `R/modules/cancellations.R` 10,
`R/modules/gen-ed.R` 2. *Done when:* each calculation lives in the cone or
branch that owns the question.

**U25 — Pages still written inline in `server.R`.** About 5,600 lines. Still
in it: Course Dynamics (`cr_`), the Dept Dashboard (`dashboard_`), Enrollment
(`enrl_`) and Admin's mappings (`mapping_`). Templates:
`R/modules/headcount.R`, `R/modules/dept-trends.R`. *Done when:* each is a
module, with logic in branches, cones and features.

**U26 — `ggplot` charts.** Three remain: `R/cones/pathway.R`,
`R/cones/population-trend.R` and `R/modules/cancellations.R`. *Done when:*
each is native `plot_ly()`.

**U27 — Oversized files.** Cones over the 500-line budget include `pathway.R`
(951), `major-course-units.R` (693), `course-demographics.R` (692) and
`stopout.R` (563). The longest files are `server.R` (U25),
`R/modules/pathways.R` (3,965), `R/branches/enrl.R` (3,226, projection model
source) and `R/features/enrollment-projection-view.R` (2,987), which is off
the model-source list, as any file split from it must be. *Done when:* each is
split by sub-question or its repeated code extracted, alongside other work on
the file.

**U28 — Misleading internal names.** `course-report.R` for Course Dynamics,
`seatfinder` for Open Seats, and department-profile naming. *Done when:* they
are renamed in focused, tested patches.

**U29 — The UI is built twice at start and `server.R` is read twice.** Shiny
sources `ui.R` on the first request and `server.R` on the first session;
`global.R` reads both too. The second UI build costs 2.1 seconds at start and
no reader. `global.R`'s read of `ui.R` also puts `cedar_sections`,
`cedar_registrations`, `cedar_programs` and `cedar_degrees` in the global
environment, where `server.R` reads them as bare names (42 lines), so it
cannot simply go. *Done when:* `ui.R` returns what `global.R` built, as
`server.R` does, and `server.R` no longer depends on names `ui.R` defines.

**U30 — `build_high_waitlist_review()` has no caller.** Its only reader, the
Dept Dashboard's High Waitlists section, is gone. It is in
`R/branches/enrl.R`, projection model source, where an edit rebuilds both
bundles on deploy, so it was left in place. *Done when:* it is removed in a
change that rebuilds the bundles anyway.

### Upkeep: loading and starting

**U31 — Each cache-warming script copies `global.R`'s load sequence.**
`scripts/warm-dept-dashboard-cache.R`, `warm-dept-trends-cache.R` and
`warm-cas-dept-profiles.R` repeat by hand the table reads, the trim to
`cedar_min_term`, `thin_class_list()`, `attach_default_units()`, the course
ids and `cedar_report_edges()`. A step added to `global.R` alone makes a
script stop, or save caches the app never asks for. *Done when:* one function
loads the tables as the app holds them, `global.R` and every warm script call
it, and `scripts/cedar-repl.R` does too where its trimming allows.

**U32 — About one later session in four starts over a second slower than its
neighbours.** 5.6 to 6.2 seconds against 4.2 to 4.5. Two were profiled: the
extra sat in one unrelated line each, which looks like garbage collection, but
collections were not recorded. The first session's remaining extra, 0.6 to 0.7
seconds, is R compiling module functions on first call; it stays, since
compiling them at start slows every start and edits `R/trunk/utils.R` (U33).
*Done when:* a slow later session is profiled with `Rprof(gc.profiling =
TRUE)`, the stall is shown to be a collection or not, and the unprofiled
one-in-four is shown to be the same thing or another.

**U33 — An edit to `R/trunk/utils.R` rebuilds both projection bundles.**
`enrollment_projection_model_source_files()`
(`R/features/enrollment-projections.R`) lists 22 files, and any edit to one, a
comment included, adds about 45 minutes to the deploy, inside a step stopped
at 60. `utils.R` is on the list whole, and it is where a general helper goes
by habit. `./run-tests.sh --changed` and the pull-request check now warn.
Until fixed, put a helper no projection reads in another file (`fmt_count()`
is in `display-format.R` for this reason). *Done when:* what projections read
of `utils.R` is a file of its own, or the list is of functions and not files,
so a helper beside them costs nothing.

**U34 — Staging the catalog readings at start can hold every page for up to
half a minute.** The last start-up job (`catalog_normalization_staging_job()`)
is one piece, so a click made while it runs waits. Most of it is
`load_catalog_normalization_program()` writing each packet back out as JSON to
hash it: 20 of 28 seconds for 21 packets, growing with each program, though
the manifest already holds `packet_sha256`. The job must stay: production's
store gets its staged readings only from it, and a map's draft or reviewed
label is read from the store. *Done when:* staging holds another session no
more than a few seconds: one packet a job, or no re-serialising of a packet
whose file matches its manifest.

**U35 — Any edit to `course_code_history.csv` makes every measure table
stale.** `cedar_dims_fingerprint()` (`R/branches/dims.R`) hashes each mapping
file whole, so a `proposed` row or a changed `notes` cell makes the app refuse
its saved measure tables and the deploy rebuild all three. Only confirmed rows
decide a course id. The free-text columns of the other mapping files do the
same. Until fixed, keep draft rows out of the file (D1). *Done when:* the
fingerprint covers only what decides a unit or an id, a proposed row or note
needs no rebuild, and a test shows a change to a deciding cell still changes
it.

### Upkeep: fixtures and tests

**U36 — Untested analytical code.** Thin coverage for
`R/branches/credit-hours.R` (its level, outside-time and indexed-growth
builders have no direct test), `R/cones/course-neighbors.R` and
`R/branches/degrees.R`; no render-path test for Course Dynamics wiring. *Done
when:* each has focused tests on the designed fixture.

**U37 — Pipeline failures that could break production updates lack regression
tests.** Class-list key type drift, waitlist preservation and parse-step
failures. *Done when:* each has a regression test.

**U38 — The test data spells a student's level both ways.** In production the
class list carries a code (`UG` / `GR`) and Academic Studies a name
("Undergraduate"). The base fixture's class list says `Undergraduate`, so a
filter that works on the fixture matches nothing in production; ST01 uses the
codes on purpose. The other way round, two blocks of declarations in
`designed_test_data.R` (the SPAN and BS rows) and the demo's "Undeclared" rows
(`dev/demo-data.R`) carry `UG`, so on the demo Headcount and the College page
count one level as two. *Done when:* every fixture and demo class list carries
the code and every declaration the name, tests that filtered on the wrong one
and the pinned counts are updated, and `test-demo-data.R` fails on a
declaration with a class-list code.

**U39 — Two scenario fixtures cannot build a student-term table with their
programs.** `cedar_programs_mc` (MC02) and `cedar_programs_hp2` (HP02) lack
`source_college_code`, `source_college` and `sem_gpa`, which
`build_student_terms()` requires. `setup.R` builds `test_student_terms_mc`
with `programs = NULL`, and HP02's pre-nursing population, the richer
out-of-unit scenario, has no student-term table. *Done when:* both carry the
columns, `setup.R` builds `test_student_terms_hp2` and `test_student_terms_mc`
over them, and the header's expected values are checked.

**U40 — The fixture's major codes carry the degree.** The fixture puts made-up
codes in `major_code` (`HIST-BA`, `MATH-BS`), where real data has the field
there (`HIST`; pre-majors `FHIS`) and the degree in `program_code`
(`BA-HIST-AS`). No fixture code has a `programs.csv` row, so a Dept Trends
build finds no degrees. Plan: move to UNM's codes, re-pin and check each
B.A./M.A. count, move the same-name tests to a real pair (PSY and XPSY, or
ARCH and ARCT), and keep the rename tests on a scenario `program_successions`
table. *Done when:* programs and degrees use codes `programs.csv` has, every
test reads them through it, the header's counts are updated, and a Dept Trends
degree count is pinned.

**U42 — The synthetic app can fail without a check saying so.** A failed
start-up job is only written to the container's log (`[preload] … failed: …`),
so the synthetic browser suite passed with two failed jobs. And the daily
deploy's synthetic suite needs the `cedar-demo-runtime` image; when it had
been deleted, the step was skipped. `CEDAR_DEV_IMAGE=cedar-cedar-shiny:latest
bash scripts/dev.sh up` starts it with no build. Where: `run-tests.sh`,
`scripts/dev.sh`, release-runbook.md. *Done when:* a failed start-up job fails
the run on either stack, and the synthetic suite runs from the app's own image
when its own is missing.

**U43 — The module inventory leaves out module files.** The "Module inventory"
table in `docs/developers/shiny-modules.md` is not checked against
`R/modules/`. The page names none of 16 files: nine `graduation-*.R`,
`coming-back-groups.R`, `course-instructor-gap.R`, `enrollment-projections.R`,
`observed-course-paths.R`, `registration-screens.R`, `registration-watch.R`,
`repeated-courses.R` and `retention-after-drops.R`. *Done when:* each has its
row, and a test fails on a module file with none.

**U44 — This Mac's R library is not the one `renv.lock` pins.** `Rscript
--vanilla scripts/r-environment.R check` reports fifteen packages that differ,
nearly all newer here (testthat 3.3.2 against 3.2.3, reactable 0.4.5 against
0.4.4), so every host R run uses other versions than production; the deploy's
R gate runs on the pinned set. `--changed` asks for the check only when a
toolchain file is in the diff. *Done when:* the host library is restored to
the lock, or the lock moves to the versions in use through a pull request
whose checks build the image; and the end-of-day gate runs the check every
day.

**U45 — The report tour's steps for a page do not run with a change to that
page.** `tests/e2e/reports-smoke.test.mjs` is one suite of 22 steps over 15
pages (about twelve minutes), and for ten of them it holds most of what is
checked. `scripts/suite-reach.R` does not select a suite that visits more than
four pages, so a change to `dept-trends.R` runs only `gen-ed-grads` and a
smoke scope with no Dept Trends step. *Done when:* the tour is split into a
suite a page, or each step names the page it reads and the runner runs the
changed pages' steps.

**U49 — The "more than usual" screen has no test of its own.**
`screen_against_history()` (`R/branches/history-screen.R`) decides what
College, the Dept Dashboard and Drops call unusual, and is tested only through
them. *Done when:* a test on fixed rows holds each direction, both thresholds
at their edge, and a course with no earlier offerings.

### Upkeep: data model

**U46 — Campus vocabularies differ by table.** `student_campus` is a name in
`cedar_programs` ("Albuquerque/Main") and a code in `cedar_registrations`
("ABQ"), and no file maps one to the other, so headcounts filter on names and
course figures on codes. `campuses.csv` gives no expansion for EW, EF, ELA and
TAQ, and the data uses codes it does not define (05, EG, ET, TAP). Admin >
Data & Usage > Mappings shows both. *Done when:* each campus field holds one
vocabulary, and every code in the data is defined or reported as a source
error.

**U47 — Graduation matches a degree plan's course codes without resolving
renames.** `graduation_standing_job()` (`R/modules/graduation.R`) calls
`degree_program_plan_courses()` with no `course_codes`, and
`get_exit_requirement_progress()` (`R/cones/exit-requirements.R`) also matches
by the plan's own code. Nothing is wrong today: none of the 381 codes the
plans name is the old side of a confirmed rename. It breaks when a plan-named
course is renumbered and the plan is not re-read. `GRADUATION_TABLES` holds no
course-code table. *Done when:* the page passes `cedar_course_codes` to both
readers (a `global.R` change, so run the synthetic demo suite), and a fixture
plan naming a renamed course's old code is matched.

### Upkeep: projections

**U48 — Projection `recent_history` saves a join collision.** In
`attach_projection_movement_signals()`
(`R/branches/enrollment-projection-history.R`), `market_prior` does not rename
`market_incoming_first_sem`, so saved bundles carry it as `.x` (the source
term) and `.y` (the prior term). Nothing reads either, and the validator does
not reject extra columns. *Done when:* the prior column is named
`prior_market_incoming_first_sem` or dropped, and the validator rejects
`.x`/`.y` suffixes in saved tables.
