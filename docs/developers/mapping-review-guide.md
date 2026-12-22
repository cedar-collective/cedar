---
title: Reviewing the Mappings
parent: Developer Guide
nav_order: 9
---

# Reviewing the mappings

**Who this is for:** someone with catalog knowledge and a text editor, who needs
to find where CEDAR's mappings are wrong. No R required for most of it; the
queries are here for when you want them.

Mapping errors do not announce themselves. A wrong department produces a
plausible number, and a code with no confirmed row simply drops out of every
department's report. So the job is not "look for errors" — it is "look at the
places where a wrong answer would be invisible."

## Start here: the Admin page

**To work through decisions locally**, run
`Rscript --vanilla scripts/mapping-review.R`: it lists everything that needs a
decision as `institution/unm/<file>.csv:<line>`, which VS Code's terminal opens
at the row. Undecided rows carry `status = proposed` in `programs.csv` and
`subjects.csv`. Edit, commit on a branch, push. The Admin page's GitHub links
point at `main` and work once the files are merged there.

**Admin > Data & Usage > Mappings** is the shortest path. It has two tables,
by the kind of work:

- **Mapping decisions** — everything settled by editing a file in
  `institution/unm/`, largest first, in three tabs: **Programs** (programs
  awaiting a decision, codes the data uses that no file has, and mapped
  colleges Banner's Translated College disagrees with), **Course subjects**,
  and **College values** (college values no file names, units with no college).
  `build_mapping_worklist()` in `R/features/admin.R` sets each row's `group`.
  Columns, in order:

  | Column | What it says |
  |---|---|
  | Banner code | Banner's code: a program code, a course subject, or a college value |
  | Name | The code's own name, or nothing: a program's from `programs.csv` (for a code with no row, the name its records most often carry), a unit's from `units.csv`. A course subject has none; its tab shows *Taught in college* instead. Never the audit's working context |
  | Kind | What the row is: program major/minor/pre-major, program code with no row, college check, college name, unit college |
  | Where | The file and line, `file.csv:line`, for a local checkout |
  | Needs | What to supply, as a link to the row's line (or the file, for a new row) |
  | Reported today as | The unit the stored tables carry now. Since ADR-002 Stage 3 that comes from these files, so an unconfirmed code reads *none*; *phantom* (a department named after the code itself) appears only in tables built before Stage 3. A college check gives the mapped college and Banner's |
  | Suggested department | The unit the assistant suggests should own it, with its name |
  | Confidence | Strong (the source's own department, matching names or subject code, a pre-major's target), Plausible (clear course-taking: 5x the usual rate or more, over 100 or more enrolments), Weak (otherwise, or in a catch-all source department), with the evidence on hover. `.suggestion_confidence()` in `R/features/admin.R` |
  | Found in | College values tab and codes with no row: where the audit found the value |

  To accept a suggestion, change the row's `status` to `confirmed`; `basis`
  stays as the reason it was suggested. To choose otherwise, also change
  `unit_code` (or `college_code`) and, in `programs.csv`, set `basis` to
  `decided`. A note in `notes` saying why helps the next reader. Commit through
  a pull request; the app never edits the files, because the running container
  holds a copy of the source that the next deploy replaces.

- **Other problems in the data** — what no mapping can fix: Banner
  organisation IDs leaking into the major-code column. List them for whoever
  owns the source.

Expected differences — pre-majors reporting under the college they lead to —
are counted, not listed. A decision changes reported numbers at the next
rebuild: the deploy gate rebuilds every table built from older mapping files —
programs, degrees, sections and class lists each carry a stamp of the files
that built them. `scripts/mapping-review.R` prints the same two lists in
the terminal.

Below them, the lookup tables show what *is* mapped today.

Everything below is how to reach the same conclusions by reading files.

## First: which code are you looking at?

Three different namespaces use short uppercase strings, and **the same string can
appear in all three meaning different things.** Every screen and every table in
this guide reports `major_code` unless it says otherwise.

| Namespace | Lives in | Example | What it identifies |
|---|---|---|---|
| `major_code` | `cedar_programs`, `cedar_degrees`; `programs.csv` `program_code` | `RADS` | the program a student declared |
| `dept_code` | `units.csv` `unit_code`, attached to every loaded table | `RADS` | the academic department (unit) |
| `subject_code` | the prefix in `subject_course`; `subjects.csv` | `RADS 101` | the course subject |

A subject code is how a course is *listed*, not who owns it: `GEOG` sections
belong to Geography and Environmental Studies (`GES`), and `PHYC` and `ASTR`
both to Physics. The section reports carry no department, so `subjects.csv` is
the one mapping no data can supply. Several program codes can share a
department (`CRWR`, `ENGL`, `ENGS`, `ENGP` are all English), and a department
code is CEDAR's grouping, not a Banner field: no program is coded `GES`. A
department's display name is `units.csv`'s `unit_name`.

They often coincide, which is why the collisions are easy to miss. `FCS` is a
pre-major code for Computer Science **and** the department code for Family and
Child Studies. `FORS` is a major code, a department code, and a course subject
all at once. A `leads_to` must name a program code, never a department code —
`FFCS` once led to `FCS`, pre-Computer Science (the validator now refuses a
target in another unit).

```r
# Which namespaces does a string live in?
code <- "FCS"; f <- cedar_institution_files
c(program = code %in% f$programs$program_code,
  unit    = code %in% f$units$unit_code,
  subject = code %in% f$subjects$subject_code)
```

## Prioritise by program type, not just headcount

`program_type` decides how much an undecided code costs. A student's **Major**
determines their home unit and appears in every department report; a **Minor**
mostly does not. `scripts/mapping-review.R` and the Admin table already sort by
students; read the Kind column before the size.

## The files, and what to look at in each

All in `institution/unm/`; `README.md` there gives every column.

### `programs.csv` — the one that goes wrong most

One row per program code (optionally per college): its unit, whether it is a
pre-major, the program it `leads_to`, why (`basis`), and whether a person has
confirmed it (`status`).

- **`is_pre_major`** is stated, not inferred. **Look for** a flag that disagrees
  with Banner's own program record: main-campus pre-majors are named "Pre-" in
  the Academic Studies `Program` field ("BS Pre-Exercise Science") and award no
  degrees. Branch-campus "Pre-" programs ("AS Pre-Engineering") are associate
  degrees students are admitted to, not pre-majors — and the degrees export
  carries no associate degrees, so "no degrees" is no evidence there (ISSUES I18).
- **`leads_to`** translates a pre-major to its major and nothing else. **Look
  for** a target whose name is not the pre-major's own degree.
- **`accelerated_online`** marks a program whose students are taught in
  sections of their own. **Look for** a proposal whose evidence share
  ("N% of its students' registrations in program-only sections") is near the
  half-way line, or a code marked by rule whose share is low (UNM's XPE).
  Every row of one code must agree.
- **`basis = no_unit`** — programs no department owns, such as Non-Degree and
  Undecided. **The bar is "nothing owns this", never "nobody has worked out
  what owns this."** A no_unit row may still name a college (Undecided: UC).
- **`in_college` rows** — a code whose unit differs in one college (CRIM and
  BADM at the branch campuses).
- **`program_name`** is the name every page shows for the code (the Pathways
  Majors choices, the department scope bars), not a match key: no code reads a
  record by it. Write the program's full name where Banner truncated it at 30
  characters ("Liberal Arts & Integrative Studies", not "…Integrative Stu").

### `code_history.csv` program rows — a renamed program

A `kind = program` row says one program code replaced another (LIBA, Liberal
Arts, became LAIS, Liberal Arts & Integrative Studies, from Fall 2023). A
confirmed row with a blank `scope` makes the two codes one program wherever a
population is built: the Pathways Majors list offers one choice for both, a
population counts students under either, and a student moved from the old code
to the new one has not changed major. A row with a `scope` in words (a partial
succession) is recorded and never followed. **Look for** codes that ran side by
side and both took new students (LIBA kept taking students for five terms after
LAIS began): a rename can overlap, and its evidence says so. Two programs that
merely share a name (a B.A. and a B.S., an online X code) are not a rename and
get no row. Pre-majors need their own row only for the record: each already
joins its major through `leads_to`.

### `subjects.csv` — course subject to unit

Keyed on subject, section college and level; the most specific confirmed row
wins. **Look for** a branch-campus row for a main-campus unit without
`college_code` AD (branch sections stay in the branch college).

### `units.csv` and `colleges.csv`

The authoritative unit list, each with its home college, and every spelling a
source uses for a college (`source_names`). **Look for** a department you know
exists that is not in the file, and a renamed college whose old name is missing.

### `program_names.csv`, `program_name_aliases.csv` — text → code

Free text from Banner exports, translated to codes (read into
`major_name_to_major_code` and `program_name_aliases` by
`R/lists/mappings.R`). Text maps rot when the source system renames
something. **Look for:** names that no longer appear in current exports.

### `R/lists/data_semantics.R` — what the data means

Not a mapping, but read it alongside them: it records codes whose *meaning*
changed, which is different from codes that are mapped wrong.

## The failure signatures

Learn these and most problems become visible on sight.

**1. A code with no department.** Since ADR-002 Stage 3 an unconfirmed code has
no unit (`NA`) and appears on Admin > Mappings. Before then it got a department
named after itself, which no report could tell from a real one (ISSUES I7);
EC-14 fails if that fallback returns.

**2. A prefix assumption.** Any rule keyed on the first letter of a code is a
guess about naming, not a fact about programs: F did not mark every pre-major,
and not every "Pre-" program is one. Check `pre_major_basis`: `programs_csv`
means the file decided; `name_prefix` means the code has no row and Banner's
name was used. A concentration is never a pre-major, whatever its name
(ISSUES.md I21).

**3. A drifted name.** `FMDL` is "Medical Laboratory Science", `MEDL` is
"Medical Laboratory Sciences". Anything matching programs by name splits that
pair silently. `population_group_audit()` reports these as near misses.

**4. Many majors, few graduates.** A program carrying far more declared majors
than it graduates is usually recording intent rather than admission. Not a
mapping error, but it reads like one.

**5. A code with no row at all.** A program or subject the data uses that no
file lists. The mapping audit lists it ("A programs.csv row"); run
`scripts/propose-mappings.R --write` to add a proposed row with the evidence.

## Queries, when you want them

```r
source("scripts/cedar-repl.R")
f <- cedar_institution_files

# Undecided codes, largest first: the same list as Admin > Mappings
source("scripts/mapping-review.R")

# Pre-majors with no target in the file
f$programs |> dplyr::filter(is_pre_major == "TRUE", !nzchar(leads_to)) |>
  dplyr::select(program_code, program_name, unit_code, status)

# Rows whose pre-major flag came from Banner's name, not the file
cedar_programs |> dplyr::filter(pre_major_basis == "name_prefix") |>
  dplyr::count(major_code, program_name, sort = TRUE)

# Does a "pre-major" award degrees? If so it is not one (main campus only: I18)
cedar_degrees |>
  dplyr::filter(major_code %in% f$programs$program_code[f$programs$is_pre_major == "TRUE"]) |>
  dplyr::count(major_code, sort = TRUE)

# Rows reporting Banner's college because their code is undecided
cedar_programs |> dplyr::filter(college_basis == "banner") |> dplyr::count(major_code, college_code)
```

## Resolving one mapping, start to finish

Worked example: **Military Studies (`MLST`)**, a minor whose row sat proposed,
so its students counted toward no department. Decided 2026-10-12.

### 1. Decide what it should be

Two possible answers, and they are not the same:

- **It has an owner.** Find the real unit code in `units.csv`. The assistant
  suggested NVSC, because its students take Naval Science courses at the
  highest *rate*. But they take all three ROTC programs' courses, Army's most,
  and the minor is offered through ROTC. Someone who knew the program decided:
  ROTC, a new unit owning all three. A suggestion is a lead, not an answer.
  Check, too, what else carries the name: Banner also records a Military
  Studies *concentration* in LAIS, as a separate row with no code.
- **Nothing owns it.** Non-Degree and Undecided are the clear cases. Then its
  row gets `basis = no_unit` and no unit.

Do not guess between these. A wrong department is invisible once written.

```r
source("scripts/cedar-repl.R")
units <- cedar_institution_files$units
units[grepl("milit|naval|navy|rotc", units$unit_name, ignore.case = TRUE), ]
cedar_programs |> dplyr::filter(major_code == "MLST") |>
  dplyr::summarise(students = dplyr::n_distinct(student_id),
                   first = min(term), last = max(term))
```

### 2. Make the edit

In `institution/unm/programs.csv` (or `subjects.csv` for a course subject), on
the code's row:

| To | Change |
|---|---|
| Accept the suggestion | `status` → `confirmed`; `basis` stays |
| Choose another unit | `unit_code`, `basis` → `decided`, `status` → `confirmed` |
| Say nothing owns it | `unit_code` blank, `basis` → `no_unit`, `status` → `confirmed` |
| Mark a pre-major | `is_pre_major` → `TRUE`; `leads_to` → its own degree's program code, if it has one |
| Mark an accelerated online program | `accelerated_online` → `TRUE` on every row of the code |
| Credit a different college | `college_code` (a program's own college; a subject row's credited college) |

**Write the reason in `notes`**, with the date. An unexplained mapping is the
next person's unanswerable question. Commit on a branch, one decision per
commit, through a pull request: the app never edits the files.

### 3. Restart, after the measure tables are rebuilt

No saved table stores a unit or a college (ADR-001 step 3): the app attaches
every one when it starts, from the files as deployed
(`attach_default_units()`, `R/branches/dims.R`). A merged edit takes effect at
the next start, and the deploy restarts the app. The running app keeps what it
attached until it restarts: the morning job (`restart-cedar.sh --update`)
restarts it, a bare `update-data.sh` run does not. Admin > Data & Usage >
Mappings states what was read at startup; there is no STALE state to clear.

**The measure tables are stamped with the mapping files**, so any edit to them,
a note included, makes `cedar_attempts`, `cedar_course_terms` and
`cedar_course_flows` stale, and the app refuses to start on stale ones. The
deploy rebuilds them (`scripts/rebuild-programs-if-mappings-changed.R`, under
its historical name, which also builds `cedar_student_terms` when that is
missing or stale), in minutes, before the app starts. Locally, rebuild them
before restarting the app (`Rscript --vanilla R/data-parsers/transform-to-cedar.R
--tables measures`, or its Docker one-off over the data the local app reads), or
re-source `scripts/cedar-repl.R` for a look that needs no measure table.

### 4. Verify

```r
source("scripts/cedar-repl.R")
cedar_programs |> dplyr::filter(major_code == "MLST") |>
  dplyr::count(dept_code, college_code, college_basis)   # the decided unit, "mapped"
```

The code leaves Admin > Mappings' decisions table. Nothing else should move: a
decision changes only the rows of its own code.

### 5. Restart the app

`docker compose restart cedar-shiny`. The data is bind-mounted but the R worker
reads it at startup.

## Working through a backlog

Do not work alphabetically. Rank by students affected and stop when the tail goes
quiet — a handful of programs usually carry most of the impact, and the long tail
of one- and two-student programs can wait indefinitely without harming a report.
`scripts/mapping-review.R` lists them in that order. Rebuilding once after
several decisions is fine.
