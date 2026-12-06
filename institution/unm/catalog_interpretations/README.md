# Reading UNM's catalog

Each file here is one reading of one program's catalog record: what its
requirements are, every rule citing the catalog's exact words. Files sit under
their edition (`2026-2027/`) as `<program>.v<n>.json`. A reading is an AI
proposal, a draft until a person signs off the whole unit in Pathways > Catalog Issues.
It is never an approval, a student audit or a forecast input.

This page records **how UNM's catalog says things, and how the readings here
have read them**, so the next reading starts from these decisions instead of
rediscovering them. Every convention below is taken from the readings in this
folder; when a reading settles a new pattern, add it here in the same change.

- How to write a reading, step by step: the `catalog-reading` skill
  (`.claude/skills/catalog-reading/SKILL.md`).
- The schema, the checks, staging, review and the compiler:
  [catalog-normalization.md](../../../docs/developers/catalog-normalization.md).
- What a node may mean is set by `config/catalog-normalization-prompt.txt` and
  `config/catalog-normalization.schema.json`. Don't put UNM conventions there:
  the prompt is part of every packet's identity, so editing it means preparing
  every program's packet again.

## The record

UNM's catalog runs on Kuali. A program is one record, and every passage in a
packet carries the record field it came from. The field names are Kuali's,
and two are misleading:

| Field | What it holds | How a reading covers it |
|---|---|---|
| `degreeRequirements` | the program's requirement tree, one line per passage ([below](#the-requirement-tree)) | requirements; a heading or note that requires nothing is information |
| `concentrationRequirements` | each concentration's tree, on its own entity (`specializations:<id>`) | requirements, on the concentration's entity |
| `minorRequirements` | a minor's requirement tree, in the same fixed phrases as a degree's ([Minors](#minors)) | requirements |
| `graduateGraduationRequirements` | **the undergraduate program's graduation requirements**, despite the name: residency, GPA, the college's rules | sentence by sentence: requirements, or information when a sentence requires nothing |
| `graduateAdmissionsRequirements` | **admission to the program**, despite the name | `phase: admission` ([below](#admission)) |
| `description` | prose, which sometimes restates the tree and sometimes contradicts it | information, unless it states a requirement the tree lacks; a contradiction is an `unresolved` rule and a question |
| `degreeHours` | the degree total as text: `"120"`, or `"A minimum of 128 hours"` (Secondary Education B.S.) | requirements: the degree-total rule cites it ([below](#the-degree-total)) |
| `concentrationRequired`, `minimumMajorHours` | a flag, a number | requirements when they state one; a flag the prose contradicts is unresolved (Business: the flag requires a concentration, the prose allows a General Management route) |
| `title`, `code`, `degreeType`, `ugGrDegree`, `dateStart`, `catalogActivationDate`, `groupFilter1`, `groupFilter2`, `dualDegree`, `emphasisRequired`, `inheritedFrom`, `isThisProgramAlsoOfferedOnline`, `__passedCatalogQuery` | record metadata | information |

## The requirement tree

Kuali renders the tree as fixed phrases. The readings read them this way:

| Catalog line | Reading |
|---|---|
| `Complete all of the following` | `all` |
| `Complete at least 1 of the following:` | `choose_n`, `unit: courses`, `minimum` 1; a lecture and its lab offered together are an `all` inside it |
| `Earn at least 15 credits from the following types of courses:` | `credits`, `minimum` 15, its listed courses as children |
| `Earned at least 18 credits from HIST 300 - 499` | `credits` with `minimum_course_number: 300`, the subject and range in `value` |
| `Earned at least 3 credits from 400 - 499` (no subject) | the same, and a question asking whether any subject counts (Computer Engineering) |
| `Earn at least this many additional elective credits: 3` | `credits`, an unlisted pool |
| `CE160L - Civil Engineering Design (3)` | `course`, one registry ref; the code is printed without a space, and the credits come from the course's own unit, not this line |
| A section heading over `55 Total Credits` (R.N. to B.S.N.'s "Lower Division Courses") | an `all` group citing both, with the section's courses or credit pool inside it, so a pool in it is inside the tree |
| `Grand Total Credits: 120` | the total of the tree it closes: `degree-total` at the top, `<concentration>-total` in a concentration |
| `Grand Total Credits: 55 - 56` | `minimum` 55 and `maximum` 56 |
| `Earned a minimum grade of C in each of the following:`; "with a grade of C or higher in each course" | `minimum_grade` on the group it scopes |
| A listed line the catalog prints as `Course Not Found` | an `unresolved` rule in its group, settled by the catalog (Dental Hygiene) |

A record that holds two complete programs, chosen by the student's
background (Dental Hygiene's Track I and Track II, Emergency Medical
Services' Option 1 and Option 2), is a top-level `choose_n` of 1 over one
`all` group per track. Where each track states its own total and they agree
(EMS's two "123 Total Credits"), `degree-total` cites them with the degree
hours. A "Grand Total Credits" line that adds both tracks
together (EMS's 246; Dental Hygiene's "43 - 127") is an `unresolved` rule
against the degree hours, not the degree total. The compiler draws the
first track, in the catalog's order, as the board (ISSUES I114), so list the
track most students take first, as the catalog does. The catalog row's
degree label names the drawn track ("Dental Hygiene B.S. · Track I"), and its
note says where the other is. A drawn track's Gen Ed pools are named in
`gen_ed_pools`; an undrawn track's are not, since they draw no tiles.

Credit a degree-completion program counts from an earlier credential is a
`credits` pool in the catalog's words: EMS Option 2's 47 transfer credits
"awarded to active National Registry Paramedics", R.N. to B.S.N.'s "55
credits from ... Associate Degree in Nursing and previous transferable
coursework". The record's population ("for students that currently hold an
RN license via an associate degree") is an admission `restriction`. Unless
the record says the credits are awarded, whether they come as a block is a
question for the catalog. The compiler draws such a pool as elective tiles
in the plan, as if taken here.

A lecture choice and a laboratory choice listed one after the other (Health,
Medicine and Human Values: PHYS 1230 or 1310, then PHYS 1230L or 1310L) are
read as one `choose_n` of lecture-and-laboratory `all` groups, with a
question for the catalog.

Graduation requirements that restate the tree (Health, Medicine and Human
Values' "Joint Requirements" and each option's table) are cited by the
tree's own nodes: a course by its course node, a subtotal by its group. What
they add, such as each option's breakdown, is read on the program's entity
as an alternative of the option choice; a concentration's own record keeps
its rules on its entity.

## Course numbers

- UNM's lower-division courses have four-digit numbers (`ENGL 1120`, `MATH 2531`)
  and its upper-division courses three (`CE 302`, `HIST 491`). 500-level
  courses are graduate courses.
- `minimum_course_number` is the number as written: 2000 for "ARTH 2000 -
  2999", 300 for "300 - 499". The compiler reads 1000–2999 as lower division
  and 300–499 as upper.
- A three-digit lower-division range ("ARTH 200 - 299", "200-level or above")
  is ambiguous under the four-digit numbering. Record it as written and ask the
  catalog (Art Studio B.F.A., Elementary Education).
- A 500-level course listed for undergraduates stays as listed, with a question
  (Chemical Engineering's concentrations).

## The degree total

- `degree-total` is the reading's one top-level `credits` rule for the degree.
  It cites the `degreeHours` passage and the tree's closing "Grand Total
  Credits" line, and the graduation requirements' sentence when there is one.
  The compiler plans the board to it; where `degreeHours` is a bare number, the
  two must agree (ISSUES I99).
- Totals that disagree stay disagreeing. A count that doesn't add up (Business:
  "31 core credits" over eleven 3-credit courses) or two totals (Business's 44
  and 41) is an `unresolved` rule with a question for the catalog; never pick
  the convenient one. The compile also adds a question for the catalog for
  every program whose record gives its total two ways, read or not. A
  description's hours that disagree with the list (Physical Education's 57
  and 76 against 120) are the same.
- A record whose totals disagree at every level, with no one total for the
  degree, is read in full with `degree-total` as an `unresolved` rule citing
  every total, and a question naming each and where it appears. It gets no
  row in `degree_reading_catalogs.csv`, so no board; its questions still
  reach Catalog questions (Health, Medicine and Human Values: degree hours
  120-124, the list 124-140, its options 123-137+, 124-138 and 140-143).
- Other top-level totals keep their own ids: `gened-total`, `residency`,
  `admit-credits`, `upper-division`.

## General Education

- The 2026–2027 areas: I Communication, II Mathematics and Statistics, III
  Physical and Natural Sciences, IV Social and Behavioral Sciences, VA
  Humanities, VB Second Language, VI Arts and Design, VII Flexible Student
  Choice (`shared_requirements/2026-2027/general-education.json`).
- **An area pool** ("Humanities: 3 credit hours chosen from the General
  Education curriculum list.") is a `credits` rule inside the tree, named in
  `gen_ed_pools` with its area: `{"rule": "humanities", "area": "VA"}` (Business).
- **A remainder pool** ("Additional course work to meet remaining University
  requirements", "At least 26 elective credits in any field", "N more credits
  toward the concentration, General Education and electives") is named with
  `area: ""`.
- **A top-level pool** "toward General Education and other degree
  requirements" (History's 84, Philosophy's 90) is not named: the compiler
  lists an unlisted credit rule at the top of the tree for a reviewer, never as
  tiles, and `gen_ed_pools` names only pools inside the tree.
- A reading can name pools only when its board has a profile in
  `shared_requirements/2026-2027/bundle.json`. Liberal Arts and Integrative
  Studies (University College) has none (ISSUES M82).

## Admission

- Admission text is `phase: admission`, kept apart from the degree.
- Credits for admission come in two figures: "A minimum of 26 credit hours; 23
  credit hours must be in courses acceptable toward graduation" is two rules,
  `admit-attempted` and `admit-applicable`.
- A GPA per population is one `gpa` rule each, the population in `value`:
  continuing UNM students' institutional GPA, transfer students' transfer GPA.
- Admission to the program as a condition of candidacy is `program_admission`
  naming the program's own registry ref (Chemical Engineering).
- School of Engineering admission, whose criteria these records don't state,
  is a question for CEDAR's copy of the catalog (Computer Science, Chemical
  Engineering, Civil Engineering).
- Automatic admission needs its sentence. Business's "Completion of all Phase
  I courses (21 credits) automatically moves Pre-BBA to BBA status" is a
  `restriction` citing it, never inferred from the Phase I list.

## GPA, residency and conditions

- `gpa` rules say their scope in `value`, in the catalog's words: "All work",
  "UNM grade point average", "Grade point in the major", "All credit hours
  attempted while enrolled in the College of Fine Arts".
- Residency ("Completion of a minimum of 24 credit hours in residence") is a
  top-level `credits` rule with where in `value`.
- What a student must do that is not a course or a count is a `restriction`
  with the whole sentence in `value`: a portfolio review, a graduation
  application, an advisor meeting, the FE exam, a limit on physical education
  credit, "No C/NC" rules, "No minor is required".
- A chair's, advisor's or department's approval is a `permission`.

## Concentrations

- Each concentration is its own entity; its rules bind only its students. Its
  closing "Grand Total Credits" is `<concentration>-total`, and an
  upper-division share within it (Secondary Education's "at least 12 credit
  hours at the 300-level or above") is `<concentration>-upper`.
- When the program's narrative describes the concentrations differently from
  their own records (Chemical Engineering's "6 credit hours of technical
  electives" against a 9-credit Semiconductor concentration), keep both and
  ask the catalog.

## Minors

A minor is its own record, with no `degreeType` and no `degreeHours`; the
capture keeps it from 2026-11-28 on. The first reading is the Chemistry minor
(`chemistry-minor.v1.json`).

- Its tree is `minorRequirements`, read as a degree's tree is. Its closing
  "Grand Total Credits: 20" is `minor-total`, a top-level `credits` rule.
- "Any deviation from the requirements prescribed above must be approved in
  writing." is a top-level `permission` with the sentence in `value`. The
  record names no approver, so it is a question for the catalog.
- `scope` says "The minor only."
- A minor has no board: its reading stops at the check and triage, and the
  compile lists it and puts its open items on Catalog questions.

## The kind of each issue

Each open item (an `unresolved` rule, an uncovered passage, a question) gets a
`triage` entry, and each issue a kind (`problem`). Across the latest readings
on 2026-12-05: 29 wording, 18 numbers, 14 courses and 15 elsewhere, besides
the scan's degree totals. What makes an issue each kind at UNM:

| `problem` | UNM examples |
|---|---|
| `numbers` | two totals, or a total its courses don't add to; LAIS's 51 upper-division credits without a concentration, against 45 with one |
| `courses` | "three of the following four areas" over a list of six; Chemical Engineering's admission "Footnote 1", which marks no courses on the live page; a pool that doesn't say which requirement it counts toward |
| `wording` | a requirement "pending a curricular update"; a record copied from another (the B.A.Ed. naming the "BSED"); Computer Science's four science courses, described two ways |
| `elsewhere` | another program's or school's admission criteria (the School of Engineering's); an empty admission or graduation field; college graduation requirements the B.F.A.'s page leaves out |

A headline says what the live page shows. Where CEDAR's capture seemed to lack
something, check the live page first: the empty admission fields are empty
there too, and Chemical Engineering's footnote is on the page but names no
courses. Whether students declared under LIBA belong to the LAIS map is
CEDAR's question, not the catalog's: it is ISSUES.md M92, and the reading's
question is marked not an issue in `catalog_issue_status.csv`.

## Where each issue stands

`catalog_issue_status.csv`, beside the editions, holds one row per issue whose
status was decided: resolved for CEDAR, not an issue, or clarified in the
catalog. The codes, the checks and how to settle an issue:
[Where each issue stands](../../../docs/developers/catalog-normalization.md#where-each-issue-stands).

## The file

- `producer` names the model and the session, and says no API call was made:
  `"Claude (Opus 5.5); source interpretation in the CEDAR development session, 2026-11-26; no API call."`
- `scope`: the program and its embedded concentrations only; linked course
  units are not interpreted; a draft with no human academic approval.
- A new version is a new file (`history.v2.json`); the earlier one stays. A
  reading written from an earlier prompt's packet (History v1, Philosophy v1
  and v2) keeps its packet, which stays in the store.
- `triage` and `gen_ed_pools` sit beside `proposal`, so editing them changes
  no packet, staged key or sign-off.

## A program with no hand-built board

Its board is written only when `institution/unm/degree_reading_catalogs.csv`
gives its catalog row: names, the degree code and the Banner program codes of
its students, pipe-separated and including the pre-major code, decided against
`programs.csv`: `BSCPE-CPE-EN|BSCPE-FCP-EN`. A Banner code carries the degree
(`BA-PSY-AS` and `BS-PSY-AS` are two programs), so a B.A. and a B.S. of one
subject are two rows. No reading supplies these.
