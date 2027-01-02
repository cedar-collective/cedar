# UNM mapping files

CEDAR reads these files to decide which unit (department) every course and
program belongs to. Edit them here; no code changes are needed. They are validated at startup,
and a malformed file stops the app with every problem listed.
See `docs/developers/architecture-decisions.md, ADR-002`.

University, Gen Ed and college references are separate from unit mappings and
degree-specific rules. Start with [shared_requirements/README.md](shared_requirements/README.md)
and the generated [2026–2027 rules](shared_requirements/2026-2027/RULES.md).

| File | One row per | Columns |
|---|---|---|
| `colleges.csv` | college | `college_code`, `college_name`, `source_names` |
| `units.csv` | unit (department) | `unit_code`, `unit_name`, `college_code`, `kind`, `notes` |
| `subjects.csv` | course subject, optionally within a section college or level | `subject_code`, `in_college`, `in_level`, `unit_code`, `college_code`, `status`, `evidence`, `notes` |
| `programs.csv` | program code (optionally within a college) | `program_code`, `in_college`, `program_name`, `unit_code`, `college_code`, `is_pre_major`, `leads_to`, `accelerated_online`, `basis`, `status`, `evidence`, `notes` |
| `course_code_history.csv` | a course or subject code that replaced another | `kind`, `from_code`, `to_code`, `effective_term`, `scope`, `basis`, `status`, `evidence`, `notes` |
| `program_code_history.csv` | a degree program code that replaced another | `kind`, `from_code`, `to_code`, `effective_term`, `scope`, `basis`, `status`, `evidence`, `notes` |
| `source_departments.csv` | department name as Banner exports it | `source_name`, `unit_code`, `kind`, `notes` |
| `settings.csv` | institution setting | `setting`, `value` |
| `campuses.csv` | campus code | `campus_code`, `campus_name`, `kind`, `default_scope` |
| `course_levels.csv` | leading digit of a course number | `leading_digit`, `level` |
| `student_classifications.csv` | student classification as `cedar_student_terms` carries it | `classification`, `stage`, `stage_label` |
| `gen_ed_courses.csv` | Gen Ed area membership of a course | `area`, `area_name`, `subject_course` |
| `excluded_courses.csv` | course left out of course lists | `subject_course`, `notes` |
| `population_groups.csv` | program name in a named population group | `group`, `description`, `default_for`, `program_name` |
| `projection_groups.csv` | enrollment-projection monitoring scope | `group_id`, `label`, `description`, `market_id`, `campuses`, `include_gen_ed` |
| `projection_courses.csv` | course named in a projection scope | `group_id`, `subject_course`, `always_monitored`, `history_start_term`, `retention_min_terms` |
| `projection_sequences.csv` | a course taken the term before another, whose change carries into it | `from_course`, `to_course`, `notes` |
| `course_sequels.csv` | a course's intended next course | `from_course`, `to_course`, `notes` |
| `program_names.csv` | program name as an export writes it | `program_name`, `program_code` |
| `program_name_aliases.csv` | variant program name | `source_name`, `program_name` |
| `topic_titles.csv` | section title merged into another topic of its course | `subject_course`, `title`, `topic`, `notes` |
| `hold_codes.csv` | hold code of the Student Holds report | `hold_code`, `hold`, `blocks_registration`, `kind`, `source`, `note` |
| `section_formats.csv` | part-of-term code or delivery code of a section | `axis`, `code`, `format`, `program_only`, `note` |

**Every row is one line.** No blank lines and no line breaks inside a field:
Admin > Mappings links to rows by line number, and the loader refuses a file
where row and line disagree.

`settings.csv` holds `mapping_files_url`, the GitHub location of this directory
(a `blob` URL). Admin > Data & Usage > Mappings uses it to link each program
awaiting a decision to its line here; a fork points it at its own repository.
`source_files_url` is the repository root, for links to platform files.
Optional `source_values_without_college` lists source
college values that deliberately name no college (`Non-Degree Status`), so the
mapping audit does not report them as unknown. Optional
`projection_history_start_term` (`202210`, Spring 2022) is the first term
enrollment projections read history from, so pandemic-era terms cannot shape
accuracy or method selection; without it the projection builder stops and the
app still loads. Optional `intersession_parts_of_term` (`INT`) names the parts
of term that run after a term's regular sessions, `|`-separated; enrollment
projections leave them out. Optional `topics_title_labels` (`T:|ST:|Sel T:|Adv T:`) names the
labels a section title opens with when its course number is a topics slot,
taught under a different title each time ("T:", "ST:" for special
topics, "Sel T:" for selected and "Adv T:" for advanced topics); each ends in a colon. Sections whose title opens with one are stored
as `is_topics`, and readers holding only a title call `is_topics_course()`.

## Colleges are mapped, not read

A program's college is its unit's home college (`units.csv`), unless its own
row sets `college_code` (Biochemistry: taught by Medicine, its majors in Arts &
Sciences), and a pre-major reports under the college of the program it leads
to. Graduate students report under their academic unit's college, not Banner's
Graduate Programs. `colleges.csv` `source_names` lists every other spelling and
former code a source uses (`College of Education|ED` for EH). See ADR-002,
"Colleges are mapped, not read". Unit colleges and the six program colleges were
proposed on 2026-10-04 by `scripts/unit-mapping-baseline.R colleges`, from
where each unit's sections sit since Spring 2024 and Banner's Translated
College; each row's `notes` gives the evidence.

The transform reports these colleges (ADR-002 Stage 3b, decided 2026-10-10):

- **A student counts under their primary major's college** that term, on every
  row they have (`college_code`, `student_college`); each row also carries its
  own program's college (`program_college`).
- **A course counts under its subject row's `college_code`, else its unit's
  home college.** Branch-campus rows (`in_college` AD) for main-campus units set
  `college_code` AD, so branch sections stay in the branch college.
- **A program nothing owns may still name a college**: Undecided is UC's.
- **A code not yet decided reports Banner's college**, translated through
  `source_names` and labelled `college_basis = banner`, until its row is
  confirmed; Admin > Mappings says so on its row.
- Banner's own values stay beside them as `source_college` (and
  `source_college_code` on programs), for the audit.

Admin > Data & Usage > Mappings lists every value the data uses that these files
do not cover, and every program whose mapped college differs from Banner's
Translated College, with a link to the file that fixes it.

The transform reads these files (ADR-002 Stage 3): every stored unit —
`dept_code` on programs and degrees, `department` on sections and class lists —
comes from a confirmed row here, and a code with no confirmed row has none.
A decision reaches the app when the deploy gate rebuilds the tables built
from the old files: programs and degrees for `programs.csv`, sections and
class lists for `subjects.csv`, all four for `units.csv` or `colleges.csv`.

## programs.csv

- **Only `confirmed` rows assign a unit.** A `proposed` row is the mapping
  assistant's suggestion, with the evidence it saw; it assigns nothing until
  someone changes `status` to `confirmed`. **To accept the suggested unit,
  change `status` to `confirmed`** -- `basis` stays as the reason it was
  suggested. To choose a different unit, also change `unit_code` and set
  `basis` to `decided`. Either way, a note in `notes` saying why helps.
- **A blank `in_college` applies in every college.** A row with one wins over
  it there: `CRIM` is Sociology, but `CRIM` in college `AD` (branch campuses)
  is Criminal Justice. `college_code` is different: the program's own college,
  when it is not its unit's.
- **`basis` says why the row names its unit:** `source_department` (Banner's
  Department, through `source_departments.csv`), `subject_code` (the code is
  also a course subject), `inherited` (a pre-major takes its target's unit),
  `name_match`, `course_taking`, `decided` (a person chose), `override` (a
  college-specific row), `no_unit` (nothing owns the program: Non-Degree,
  Undecided), `unresolved` (no evidence settled it; always `proposed`).
- **`is_pre_major` and `leads_to` translate a pre-major to its major, and
  nothing else.**
  - `is_pre_major` says *whether* the code is a pre-major (`TRUE` / `FALSE`),
    stated rather than inferred from an F prefix.
  - `leads_to` says *which program* a pre-major leads to: the `program_code` of
    the degree its own Banner record names. `FFCS` is "BS Pre Family & Child
    Studies", so it leads to `FCST`, Family & Child Studies. It is blank on
    every row that is not a pre-major (the loader refuses it), and blank on a
    pre-major whose degree has no code in the data: `FING` is the pre-major
    for the Bachelor of Integrative Studies, which has none.
  - **Always a program code, never a department code.** The two share strings:
    `FCS` is Family & Child Studies' department and pre-Computer Science's
    program code, so `FFCS` → `FCS` named the wrong degree. Check the target's
    row: the same unit and a matching name.
  - **Not history.** A code that replaced another (BIS by BISI, course subject
    `ALB` by `ALBS`) is lineage: a `course_code_history.csv` row. Never point
    `leads_to` at a successor to stand in for a degree with no code.
  - What reads it: a pre-major's college, when its target sets its own
    `college_code`; the mapping assistant, which gives a pre-major its target's
    unit (`basis = inherited`); and the named population groups in Pathways and projections, which count a
    program's pre-majors through it.
- **`accelerated_online` marks a program whose students are taught in
  sections of their own** (`TRUE` / `FALSE`), on a calendar of their own: an
  accelerated online program. Every row of one code says the same. Stated, not
  read from the code's letters: at UNM it is every X code (decided
  2026-12-22), each row's `notes` giving the share of its students'
  registrations in MOPS sections. A page that compares students who chose a
  kind of section with those who did not leaves these students out, since
  their program chose for them (`accelerated_online_codes()`). The mapping
  assistant proposes it from that share (`TRUE` at half or more).
- **A code with no row gets no unit.** It is never reported under a department
  named after itself.
- Concentrations have no rows: they take the unit of the student's primary
  major.

New codes: run `Rscript --vanilla scripts/propose-mappings.R --data-dir <shared data dir>`
to see proposals, and add `--write` to append them as `proposed` rows. Point
`--data-dir` at the exports the transform reads; the repository's `data/` can
hold an older copy that is missing recent programs.

## source_departments.csv

What each Banner `Department` means, so the assistant can propose from it. The
transform never reads it. `kind` is one of:

- `department` — one unit owns its programs.
- `split` — a Banner department CEDAR reports as several units (Theatre & Dance
  is THEA and DANC). `unit_code` lists the candidates, `|`-separated; each
  program is placed among them by its subject code, name, or course-taking.
- `bucket` — a holding name that owns nothing (`*Interdisciplinary: A.S.`,
  `Provost Branch Campuses`); programs in it need their own evidence.
- `non_degree` — its programs belong to no unit (Non-Degree, Undecided).

Banner renames departments: a new spelling needs its own row (`Cinematic Arts`
beside `Film and Digital Arts`).

## subjects.csv

- **Which rows apply:** `in_college` (the source's section college) and
  `in_level` (`lower`, `upper`, `grad`) narrow a row; blank means any. The most
  specific confirmed row wins: subject + college + level, then subject +
  college, then subject + level, then subject alone. A section's college is
  first translated through `colleges.csv`, so a former code (`ED` for `EH`)
  matches its college's rows.
- **Which college is credited:** `college_code`, when it is not the unit's home
  college. Global & National Security is one unit, so its director sees both
  levels, but its undergraduate courses are credited to University College and
  its graduate courses to Graduate Studies:

      GLNS,,grad,GLNS,,confirmed,...
      GLNS,,,GLNS,UC,confirmed,...

- **Courses a college owns directly** belong to a unit of `kind = college`,
  coded as the college code plus `CW`: `ARSC` → `ASCW`, "Arts & Sciences
  (college-wide)". A college-wide unit is never named with the bare college
  code, which already means the college (as `ME` means the School of Medicine,
  not the Mechanical Engineering unit).

## course_code_history.csv and program_code_history.csv

One row per succession: which code replaced which, and from when. The two
files have the same columns; each refuses a row of the other's kind.

- **`kind`:** `subject` when every course of the subject kept its number
  (`SOC 371` became `SOCI 371`), `course` when one course was renumbered
  (`MGMT 340` became `ACCT 3401`); in the program file, always `program`. A chain may
  mix kinds: `SOC 250` takes the subject's rename to `SOCI 250`, then that
  course's renumbering to `SOCI 2315`, and reads as one course throughout.
- **`effective_term`:** the first term the new code was in use, a six-digit
  term code. **`scope`:** blank for a whole succession. A `program` row may
  describe a partial one in words (undergraduate `PHRD` to `FPHS`); a
  `subject` or `course` row may not, because the course dimension follows
  whole successions only.
- **`basis`:** `section_crn` (the same section carries the old code on the
  schedule and the new one on the class list, as Banner back-applies a subject
  rename: the strongest evidence), `title_match` (the old code's title
  reappears under the new code after the old one retired everywhere),
  `catalog`, or `decided` with the reason in `notes`.
- **`status`:** only `confirmed` subject and course rows reach the course
  dimension (`course_id` on every section and class-list row, ADR-001 step 4).
  A `proposed` row is a candidate from the screen, assigns nothing, and waits
  for a person: confirm it, correct it, or delete it. New candidates come from
  `scripts/propose-code-history.R --write`, which appends proposed rows with
  their evidence and never touches an existing row. A subject whose courses
  were renumbered one by one arrives as course rows; one subject row may
  replace them.
- **An annotation, never a rewrite.** `subject_course` on every saved row stays
  as the source wrote it; the dimension adds `course_id` beside it at load.
  A code with two successors (a split) cannot be recorded: one code cannot
  have two ids, and the validator refuses it. A confirmed program row with a
  blank `scope` makes two programs one (`program_successions`). Admin >
  Mappings lists both files.

## Working through decisions

Everything that needs a decision is a row with `status = proposed`, in
`programs.csv` or `subjects.csv`, with the evidence the mapping assistant saw.
Filter on that column, or run

    Rscript --vanilla scripts/mapping-review.R

which lists every item as `institution/unm/<file>.csv:<line>` (click it in VS
Code's terminal), plus what no row can show: program codes with no row,
college values no row names, and programs whose mapped college differs from
Banner's. To accept a suggestion, change `status` to `confirmed`; to choose
otherwise, also change `unit_code` (or `college_code`) and, in `programs.csv`,
set `basis` to `decided`. Commit on a branch. Admin >
Data & Usage > Mappings shows the same list, each row with its `file:line`. New
codes in the data get proposed rows from `scripts/propose-mappings.R --write`.

**Row order.** `programs.csv`, `units.csv`, `colleges.csv` and
`source_departments.csv` are sorted by their first column; keep them so.
**`subjects.csv` is not, and must not be sorted yet:** the transform takes the
most specific row, but the runtime lookups built from `subj_dept_map` still
take the first row for a subject code regardless of college, until ADR-002
Stage 4. For a subject listed under two colleges (`HLED`, `PH`, `SUST`) the
order decides which unit those lookups use. Only confirmed rows are looked up.
New rows go at the end.

**A subject can appear under two colleges with different units.** Branch
campuses reuse subject codes (for example `HLED`, `PH`, `SUST`) for units that
differ from the main campus's.

## campuses.csv

One row per campus code as the class lists and DESR code it. `kind` is `main`
(exactly one), `online` (at most one) or `branch`; `default_scope` is `TRUE`
for the campuses a filter bar selects by default (ABQ and EA). `campus_name`
is the documented expansion; it may be blank for a code the data uses without
one (EW, EF, ELA, TAQ), which then displays as the bare code rather than a
guessed name. Codes the data uses that are not listed here appear on
Admin > Data & Usage > Mappings under "Not in campuses.csv" (ISSUES.md M23).

## course_levels.csv

One row for each leading digit 0–9 of a course number, with the level it
means: `lower`, `upper` or `grad`. UNM numbers courses with three digits
(HIST 301) and, since the statewide renumbering, four (HIST 1110); both share
the same leading-digit bands, which is why the rule is keyed on one digit and
not on the number's value (ISSUES.md I5).

## gen_ed_courses.csv

One row per (area, course): the state Gen Ed area number, its name (the same
on every row of the area; shown as "1: Communication"), and the course. Areas
1 to 7 are listed. A course listed under two areas counts under the first
listed. Areas 1 to 5 and 7 were last reviewed against the catalog 2024-08-27;
area 6 (second language) was added from the catalog 2026-11-12 (ISSUES.md
I54). Many area 3 courses have associated labs that are not listed. The transform stamps `cedar_sections$gen_ed_area` from this
file, so a change here takes effect at the next rebuild; Bird's Eye > Gen Ed and
Dept Trends > Gen Ed read it live.

## excluded_courses.csv

Courses left out wherever a computation applies the excluded list
(`opt$uel = TRUE`): thesis, dissertation, honors-credit, independent-study and
similar special enrollments, whose counts are real (they stay in headcount
and credit-hour totals) but whose rows would otherwise dominate a list of
courses. `notes` is free text for why a course is here. Converted from
`R/lists/excluded_courses.R` on 2026-10-16 with three duplicate rows removed.

A code belongs here when its sections are arranged a student or a supervisor
at a time. The 229 rows added on 2027-01-01 (`notes` gives each one's title)
were found two ways over the active sections since Spring 2025: by title
(dissertation, thesis, independent or directed study, problems, research
hours) with a median class of three students or fewer; or by how the code
runs, five or more sections a term with nine in ten holding three students or
fewer (applied music lessons, a section for each supervisor). Internships,
practica, clinical courses and capstones that meet as a class were left in.

A code added here leaves every page that applies the list, not only Low
Enrollment: Dept Trends' enrollment charts, the Dept Dashboard's reviews, Open
Seats, Waitlists, Cancellations, Drops and the projections' section history.
Course Dynamics does not apply it: a course asked for by name is shown, with
every listing of its classes.

## population_groups.csv

Named population groups, shared by Pathways (the Major Group selector) and the
projections growth scenario, so "health professions" means one thing across
CEDAR. One row per (group, program name); `description` is the same on every
row of a group and is the option label. `default_for` names the surfaces the
group is preselected on (`pathways`, `scenario`, `|`-separated), each surface
on at most one group; a surface no group claims preselects the first group in
the file.

Groups declare program **names**, resolved to Banner codes against
`cedar_programs` when used, so a pre-major carrying its major's name (FRAD and
RADS are both "Radiologic Sciences") resolves with it. Where a pre-major's name
has drifted from its major's, list both spellings ("Medical Laboratory
Science" beside "Medical Laboratory Sciences"); `population_group_audit()`
reports near misses so drift is found rather than silently dropped
(ISSUES.md I7). Converted from `R/lists/population-presets.R` on 2026-10-16
with no change to any group.

## projection_groups.csv and projection_courses.csv

A projection group is a monitoring scope for `scripts/build-enrollment-projections.R`
(`--group critical_courses`). `projection_groups.csv` names each group, the
planning market it projects (`market_id`, saved on every row; the campus
policy's documented exception), the campuses in that market (`|`-separated,
from `campuses.csv`; branch campuses never enter it), whether every
`gen_ed_courses.csv` course belongs (`include_gen_ed`) and which Gen Ed areas
are left out all the same (`exclude_gen_ed_areas`, `|`-separated area numbers,
blank for none). UNM leaves out area 6: second-language courses are limited by
instructors, so only the two named in `projection_courses.csv` (SPAN 1110 and
SPAN 1210) are projected. `projection_courses.csv`
names the courses a group monitors beyond Gen Ed; `always_monitored` TRUE
skips the pressure screen and is aftcast on every build. `history_start_term`
and `retention_min_terms` are per-course overrides of the model window and the
census-retention minimum (MATH 1215 starts at Fall 2025 with a one-term
minimum, because it was renumbered); blank means the model default, and a
course's override must agree across groups. Course membership is by exact
`subject_course`; suffix variants are never included by prefix. Converted from
`R/lists/enrollment_projection_groups.R` on 2026-10-16 with no change to any
scope.

## course_sequels.csv

The course the curriculum means a student to take next (`from_course`, then
`to_course`), one per course, by the code the catalog lists. Course Dynamics >
Downstream > Next Courses opens on it; without a row the page opens on the
most-taken later course, which for a course that serves other departments (a
first-year seminar, a developmental course) is rarely its sequel. It changes
no forecast: `projection_sequences.csv` is the list the projections read, and
a pair belongs there only on measured carry-through. A row here is a statement
of intent, and a reader may ignore it where the data says few students follow
it. Add a row by PR.

## projection_sequences.csv

A sequence is a course taken the term before another (`from_course` before
`to_course`): Composition I before II, Calculus I before II. Its enrollment
change carries into the next course at that pair's own carry-through rate, and
the plan follows it every time, up or down; the course's other feeder courses
count only when together they moved 5% or more. Its students leave the pooled
feeders, so none is counted twice. A pair belongs here only when most of the
earlier course's students take the later one the next term and the earlier
course's year-over-year changes have shown up in the later one: ENGL 1110 to
ENGL 1120 (68% go on, and they are 71% of its Spring students), MATH 1512 to
MATH 1522 (59%; 67%), MATH 1250 to MATH 1512 (55%; 28%), measured Fall 2022 to
Spring 2026 in the ABQ and EA market. Left off: MATH 1215 to MATH 1220 (30% go
on, 18% of its students) and MATH 1118 to MATH 2118 (37% go on, and its Fall
moves of +25 and -21 were followed by -4 and +2). Courses that share students
without one leading to the other (cohort blocks, lecture and lab, a first-year
seminar beside composition) are not sequences either. `notes` records the
evidence. Added 2026-10-24 (model 0.26.0).

## topic_titles.csv

One course number can carry many courses, each section titled with its own
topic: FYEX 1110's seminars, a special-topics slot. Course Dynamics > Topics
reads each section's title as its topic, wording-blind: a leading section
label (`Sem:`, `T:`, `Perf Conc:`, up to 12 characters before a colon) is
dropped, and case, punctuation, spacing and `&` against `and` are ignored
(`topic_title_key()`, `R/lists/topic_titles.R`). A row here merges what that
cannot: a misspelling, an abbreviation, a title cut short at the schedule's
length limit. `subject_course` is the code the sections are listed under,
`title` a title as the schedule printed it, `topic` the title its sections
are counted with; both are matched wording-blind. The loader refuses a row
that merges nothing (its title already reads as its topic), a title merged
twice, and a topic that is itself merged (name the final one). A title no row
merges stays a topic of its own; the tab's last table lists every title and
how it was counted, which is where a missing merge shows. Started 2026-11-13
with FYEX 1110's five variants on the 2026-10-08 pull; Fndmntl / Found. /
Foundatnl Math Transition and Starts Here / Success Starts Here are left
unmerged until someone who knows the seminars confirms them.

## hold_codes.csv

Whether each hold code stops a student registering, which the Student Holds
report does not say (Banner records it per code). `blocks_registration` is
`TRUE`, `FALSE`, or blank while nobody has said; a blank is shown and counted
as not decided, never as stopping nothing. `kind` is what the hold is for
(`step`, `money`, `conduct`, `admissions`, `records`, `health`): a step is
placed on a whole group as something each must do. `source` says where an
answer came from and is required once the answer is given. Bird's Eye > Holds
> Hold Codes lists every code in the data against this file, with a link to
each line and rows ready to paste for codes the file lacks
([user guide](../../docs/users/holds.md#deciding-a-code)).

Started 2026-11-29 with the 33 codes in the pulls of Fall 2019 to Fall 2026
and one the Registrar lists that no pull has (CR). The rows citing
https://registrar.unm.edu/Registration/holds.html were read from that page on
2026-11-29: it names 14 codes and whether each restricts registration,
transcripts or both. The other 20 are blank until an office says; each note
records what is known. `kind` was read from each code's name and the office
that places it.

## section_formats.csv

What kind of section each registrar code is, for Bird's Eye > Course Formats.
`axis` is `length` (the code is a part of term) or `delivery` (a delivery
method), and `format` is one of the platform's formats for that axis: `full`,
`first_half`, `second_half`, `intersession` or `other` for a length;
`in_person`, `online`, `hybrid` or `other` for a delivery. A row with a blank
`code` says how to read a section with nothing recorded on that axis. A code
in the data with no row here is counted and shown as Not classified, never
folded into another format; the page's last table lists each one with its
attempts. Every code `settings.csv` names as an intersession part of term
must be `intersession` here, and the app stops at start if one is not.
`program_only` (`TRUE` / `FALSE`) marks a code whose sections are kept for one
program's own students: at UNM, `MOPS`, the managed online programs' sections
(the accelerated online programs in `programs.csv`), for a page that compares
kinds of section to leave out (`attach_section_format()` gives each row
`program_only`).

Started 2026-12-12 from the codes in the schedules of Fall 2019 to Fall 2026.
`1`, `1H`, `2H`, `INT`, `ONL`, `HYB` and `MOPS` are read from their names and
each section's dates. The rest were read from who uses a code and where, and
each such `note` says it is not confirmed with the Registrar: `ENH` and the
blank delivery code as in person (neither is ever used at the online campus),
`OL` as online, `NF` / `N1H` / `N2H` as Nursing's own calendar, `SSP`, and
`ITVP` / `ITVPE` as interactive television. `CBR` and `SL` (two sections
each) are left out until someone says what they are.

## The text maps: program_names.csv, program_name_aliases.csv

Free text from exports, translated to codes. `program_names.csv` maps a
program name (without any "Pre-" prefix) to the program code the transform
fills in when an export has a name column but no code column (older formats,
some graduate data); the code need not be in `programs.csv`, since older
exports use codes since retired. `program_name_aliases.csv` maps a variant or
historical name to the canonical `program_name` stored in `cedar_programs`
(Banner rename artifacts, X-prefix variants whose text differs). A third,
`source_organizations.csv` (HR organisation names), was retired with the
faculty table on 2026-11-18. Text maps rot when a source renames something:
look for names that no longer appear in current exports. Converted from
`R/lists/mappings.R` on 2026-10-16 with no change to any entry.

## Provenance

Derived from UNM's schedule key (https://xmlschedule.unm.edu/docs/schedule-key.html),
with deliberate overrides for interdisciplinary and special programs, recorded
in the `notes` column. Converted from `R/lists/subj_dept_map.R` on 2026-10-03
with no change to any mapping.

`source_departments.csv` was seeded on 2026-10-03 from which unit each Banner
department's primary majors were reported under at Stage 0 (exports pulled
2026-09-07); each row's `notes` gives those shares. A department is a `split`
when two or more units each hold at least 3% of its majors and have it as
their main home.

`programs.csv` was generated on 2026-10-03 by the assistant and reconciled
against Stage 0 (`scripts/unit-mapping-baseline.R reconcile`). Proposals that
matched the unit CEDAR reported were confirmed. Decisions taken for whole
classes of disagreement, recorded in each row's `notes`:

- Where the unit came from a hand decision in `program_code_maps.R`, it was
  kept (30 programs).
- Where a code was a pre-major on only some rows, its F code decides: F and XF
  codes are pre-majors, overruling `pre_major_exempt_codes` (ISSUES I9).
- Programs whose unit was a self-named phantom, or that had none, were left
  `proposed` for someone who knows them.

## Context carried over from the original file

- `GP` is the college code for students in interdisciplinary graduate programs.
  Their courses are typically listed under their home department's college.
- Branch-campus subject codes map to the campus-level organisation.
