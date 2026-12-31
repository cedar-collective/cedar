---
title: Data Model
nav_order: 3
parent: Developer Guide
---

# CEDAR Data Model

**Version:** 1.0
**Last Updated:** January 2026

## Overview

CEDAR uses a normalized data model designed for enrollment analytics in higher education. This model is **institution-agnostic** - while Cedar was built using MyReports data from UNM, any institution can map their data sources to these tables.

### Why a Standardized Model?

Instead of working directly with vendor-specific report formats (MyReports, Banner, Canvas, etc.), CEDAR defines its own data schema with only the columns needed for analytics. This approach:

- ✅ **Reduces memory usage** by 60-70% (loads only needed columns)
- ✅ **Speeds up startup** from 10-15 seconds to 3-5 seconds
- ✅ **Simplifies code** - all analytics reference consistent column names
- ✅ **Enables portability** - institutions can map their data without changing CEDAR code
- ✅ **Improves maintainability** - vendor changes don't break your analytics

---

## Core Tables

CEDAR requires 4 core tables. Each table is described below with:
- **Purpose**: What this table represents
- **Key columns**: Required fields
- **Optional columns**: Helpful but not required
- **Relationships**: How it connects to other tables

---

## Colleges: reported and source (ADR-002 Stage 3b)

Every college a report reads comes from the institution mapping files; the
value Banner recorded stays beside it for audit. Since ADR-001 step 3 only
Banner's values are in the saved files: the reported columns below, the
`department` / `dept_code` beside them, `college_basis`, and the crosslist
columns that follow a department, are attached when a loader starts
(`attach_default_units()`, `R/branches/dims.R`) from the keys each table
stores, so a mapping edit changes the next start and rebuilds nothing.

| Table | Reported college | Banner's value | Rule |
|---|---|---|---|
| `cedar_programs` | `college_code`, `student_college` (name) | `source_college_code` (Actual College), `source_college` (Translated College) | The student's college that term: their primary major's `program_college`, on every row they have |
| `cedar_programs` | `program_college` | — | Each row's own program: program → unit → college; a concentration takes its primary major's |
| `cedar_sections`, `cedar_registrations` | `college` | `source_college` | The subject row's `college_code`, else the unit's home college |
| `cedar_degrees` | `college_code`, `college`, `student_college` | `source_college` (Translated), `source_student_college` (Actual) | The degree program's college |

`college_basis` on each says where the reported value came from: `mapped` (the
files), `banner` (the code is not yet decided, so Banner's value, translated
through `colleges.csv`), or `NA` (nothing names one, as for Non-Degree). Read
the reported columns; only the mapping audit reads the source ones.

## 0. `cedar_terms` (The Term Dimension)

**Purpose:** One row per term in the loaded data, built at startup by `build_cedar_terms()` (`R/branches/cedar-terms.R`) and held as `data_objects[["cedar_terms"]]`; never saved, because it describes whatever is loaded. ADR-001 step 1: everything about a term that readers otherwise recompute, in one place.

| Column | Type | Description | Example |
|--------|------|-------------|---------|
| `term` | integer | Term code | 202580 |
| `label` | string | Readable label | "Fall 2025" |
| `season` | string | `fall` / `spring` / `summer` | "fall" |
| `acad_year` | string | Academic year | "2025-2026" |
| `is_regular` | boolean | Fall or Spring | TRUE |
| `prev_term`, `next_term` | integer | Calendar neighbours, Summer included | 202560, 202610 |
| `prev_regular_term`, `next_regular_term` | integer | Neighbours skipping Summer; Summer's next is the Fall | 202510, 202610 |
| `start_date`, `census_date` | date | Most common `start_date` / `census1` among the term's sections; NA without sections | 2025-08-18, 2025-09-05 |
| `end_date` | date | Most common section `end_date`: the last day of classes, before grades post; NA without sections | 2025-12-13 |
| `registration_opens` | date | The day the term's registration opened, read off the class list's status dates (`registration_open_days()`, `R/branches/registration-dates.R`); NA for a term with no dated rows, no start date, or a newest pull before its first day | 2025-04-07 |
| `enrollment_rows` | integer | Class-list rows; 0 for a term with sections only | 129043 |
| `graded_share` | numeric | Share of class-list rows with a posted grade; NA when none | 0.91 |
| `newest_pull` | date | Newest class-list `as_of_date` | 2026-03-07 |
| `section_rows` | integer | Sections scheduled | 12048 |
| `degrees_awarded` | integer | Degrees with `graduation_status == "Awarded"` | 2150 |
| `is_enrolled` | boolean | `enrollment_rows > 0` | TRUE |
| `is_settled` | boolean | Enrolled and at or before `last_enrolled_complete` | TRUE |
| `is_graded` | boolean | Enrolled and at or before `last_graded` | TRUE |
| `in_progress` | boolean | Enrolled, after `last_graded` | FALSE |
| `has_degrees` | boolean | At or before `last_degree` | TRUE |
| `is_upcoming` | boolean | Sections but no class list, after `last_enrolled` | FALSE |

The flags are the startup edges from `cedar_data_edges()` passed in, never recomputed here; an edge the data cannot determine is NA on every row, never FALSE. Every Fall and Spring between the first and last term with a class list is a row, with a class list or without one: a gap term has zero enrollment (`is_enrolled` FALSE, so never settled or graded), is named in a message at build time, and `next_regular_term` always names a row. A gap means a pull is missing; the synthetic institution has several by design, and production has had none. A schedule-only term outside that run is an old DESR or an upcoming term, not a gap. `validate_cedar_terms()` rejects a repeated term, a code that is not YYYYSS, and a dimension with no row for a Fall or Spring inside the enrolled run.

**The opening day.** The class list keeps one date per row, its latest status's, so a student's earliest row still registered is the day they first registered for the term. Counted day by day before the first day of classes, a term shows a few students on its priority days, then the opening rush: the opening day is the first day with at least half as many first registrations as the busiest (`CEDAR_REGISTRATION_OPENING_SHARE`). A fixed share of the term's students does not work: on UNM's data a 1% floor picked Fall 2026's priority Monday. Half the busiest day picks the Monday of the rush in every term with dates, a week after priority registration, 19 weeks before a Fall and 10 or 11 before a Spring. A pull exported without status dates (Fall 2019 to Spring 2021, Fall 2024 and Spring 2025 at UNM) gives its term no opening day, never one filled in from the pattern. It is read only once the pull has seen the first day: before then the rush may not have come.

---

## 1. `cedar_sections` (Course Offerings)

**Purpose:** One row per course section per term (e.g., MATH 1350-001 in Fall 2025)

### Required Columns
**These columns are used throughout Cedar code - features will break without them**

| Column | Type | Description | Example | Usage Count |
|--------|------|-------------|---------|-------------|
| `term` | integer | Academic term code | 202580 | Core filter |
| `crn` | string | Course Reference Number | "12345" | Section identifier |
| `subject` | string | Subject code | "MATH" | Subject filter |
| `course_number` | string | Course number | "1350" | Course identifier |
| `subject_course` | string | Combined subject + course | "MATH 1350" | 239 references! |
| `section` | string | Section number | "001" | Section filter |
| `course_title` | string | Course title | "Calculus I" | Display |
| `campus` | string | Campus code | "Main", "ABQ", "Online" | Filter (34 uses) |
| `college` | string | College code | "AS" (Arts & Sciences) | Filter (30 uses) |
| `department` | string | Department code | "MATH" | Filter (58 uses) |
| `instructor_id` | string | Primary instructor ID, md5-hashed as on `cedar_registrations` (`hash_instructor_id()`, ISSUES I52; a file transformed before 2026-11-07 carries the employee ID). A section carries no faculty attribute | "07c10c7c…" | Joins the class list |
| `instructor_name` | string | Instructor full name | "Smith, John" | Instructor filter |
| `enrolled` | integer | Current enrollment | 28 | Analytics (11 uses) |
| `capacity` | integer | The room's size (`ROOM_CAP`), not the section's enrollment limit: the export has no `SECT_CAP` ([ISSUES I134](../../ISSUES.md#i134--a-sections-capacity-is-its-rooms-size-not-its-enrollment-limit)). The limit is `enrolled + available` | 30 | Cancellations' Cap |
| `status` | string | Section status | "A" (Active), "C" (Cancelled) | Active filter |
| `delivery_method` | string | The registrar's delivery code as listed on the schedule; blank or NA when none is recorded. A reader names it through `attach_section_format()` and the institution's `section_formats.csv`, never by the code. From Spring 2020 through Spring 2021 it is the listing, not how the class met (`CEDAR_DATA_SEMANTICS`, `delivery-code-pandemic-terms`) | "ENH", "ONL", "HYB", "MOPS" | Method filter; Course Formats |
| `level` | string | Course level | "lower", "upper", "grad" | Level filter (75 uses!) |
| `term_type` | string | Term type | "fall", "spring", "summer" | Term-season grouping |
| `part_term` | string | The registrar's part-of-term code (whole term `1`, the halves, an intersession, a program's own calendar); a reader names it through `attach_section_format()` and `section_formats.csv` | "1", "1H", "2H", "INT" | Seatfinder analysis; Course Formats |
| `gen_ed_area` | integer | Gen Ed category code | 1, 2, 3, 4, 5, 7 | Gen Ed filter (19 uses) |
| `is_lab` | boolean | Lab section flag | TRUE/FALSE | Lab identification |
| `as_of_date` | date | When data was extracted | "2025-01-10" | Data freshness |

**Important Notes:**
- `subject_course` is created by combining `subject` + `course_number` (used 239 times!)
- `level`, `term_type`, `gen_ed_area`, `is_lab` are derived during parsing but heavily used
- `instructor_name` can be derived from first/last name fields if you have those

### Optional Columns
**Nice to have but not required for core functionality**

| Column | Type | Description | Example |
|--------|------|-------------|---------|
| `waitlist_count` | integer | Students on waitlist | 5 |
| `waitlist_capacity` | integer | Max waitlist size | 10 |
| `start_date` | date | Section start date | "2025-08-20" |
| `end_date` | date | Section end date | "2025-12-15" |
| `credits_min` | numeric | Minimum credits | 3.0 |
| `credits_max` | numeric | Maximum credits | 3.0 |
| `crosslist_primary` | boolean | Is primary crosslist section | TRUE/FALSE |
| `crosslist_group` | string | Crosslist group ID | "XL-12345" |
| `room` | string | Room number | "MESA 101" |
| `building` | string | Building code | "MESA" |
| `days` | string | Meeting days | "MWF" |
| `times` | string | Meeting times | "10:00AM-10:50AM" |

### Computed Columns (for reference)
**These are derived in parsers from other columns. Document how to compute them.**

| Column | How Computed | From |
|--------|--------------|------|
| `level` | Based on course_number | <300="lower", 300-499="upper", 500-699="grad", ≥1000="lower" |
| `is_lab` | Check for letter suffix | `grepl("[A-Z]$", course_number)` |
| `term_type` | From term code last 2 digits | 10="spring", 60="summer", 80="fall" |
| `gen_ed_area` | Map course to category | Check if subject_course in gen_ed lists |
| `instructor_name` | Combine name fields | `paste(last_name, first_name, sep=", ")` |

---

## 2. `cedar_registrations` (Student Registrations)

**Purpose:** One row per student per course section (class lists)

**Name and file.** The table was `cedar_students` until 2026-11-07 (ADR-001
step 5), and its file kept that name until 2026-11-09, when the transform
began saving `cedar_registrations.qs` and the deploy gate renamed a data
directory's old file once (`migrate_class_list_file()`, `R/trunk/data.R`).
Loaders ask for the table and read the file `CEDAR_TABLE_FILES` names
(`cedar_table_file()`), a registry now empty.

### Required Columns
**These columns are used throughout Cedar code - features will break without them**

| Column | Type | Description | Example | Usage Count |
|--------|------|-------------|---------|-------------|
| `enrollment_id` | string | Unique identifier | Auto-increment or hash | - |
| `crn` | string | Course reference number | "12345" | Join with `term` to sections when needed |
| `student_id` | string | **Encrypted** student ID | Hash of real ID | 19 uses |
| `term` | integer | Academic term code | 202580 | 113 uses! |
| `subject_course` | string | Course (denormalized) | "MATH 1350" | Pathway analysis |
| `course_title` | string | Course title | "Topics in History" | Display, distinguish same-number courses |
| `campus` | string | Course campus | "Main", "ABQ" | 72 uses! |
| `college` | string | Course college | "AS" | 45 uses! |
| `department` | string | Course department | "MATH" | Filtering |
| `registration_status` | string | Enrollment status | "Registered", "Dropped" | 3 uses |
| `registration_status_code` | string | Status code | "RE", "RS", "DR", "W" | 14 uses |
| `final_grade` | string | Final grade (if term complete) | "A", "B+", "W", "I" | 40 uses! |
| `student_level`, `student_classification`, `major_code`, `major_name`, `student_college`, `student_campus`, `residency`, `dual_credit` | string | The student's description as the roster printed it. **Neither saved nor loaded** (ADR-001 step 5): the transform saves them once per student-term and pull as `cedar_class_list_descriptions` (below) and builds `cedar_student_terms` from that; readers attach the table's values (`attach_student_descriptions()`). A file saved before 2026-11-07 still carries them; `thin_class_list()` drops them at load | "UG", "Sophomore, 2nd Yr" | transform only |
| `term_type` | string | Term type (denormalized) | "fall", "spring" | Rollcall analysis |
| `as_of_date` | date | When data was extracted | "2025-01-10" | Data freshness |

**Important Notes:**
- `student_id` **must be encrypted/hashed** - never store plaintext student IDs!
- `term` is most-used column (113 references) - absolutely critical. In `cedar_registrations`,
  it is derived from the Class Lists `Academic Period Code` field.
- `campus` (72 uses) and `college` (45 uses) are heavily filtered
- Some columns like `subject_course`, `campus`, `college`, `term_type` are denormalized from sections for query performance
- Analyses sometimes use `min(cedar_registrations$term)` as a student's **first observed
  class-list enrollment**. This is not a formal Banner matriculation/start-term field;
  it is only the first term CEDAR sees that student in a class-list enrollment row.

### Optional Columns
**Enhance functionality but not strictly required**

| Column | Type | Description | Example |
|--------|------|-------------|---------|
| `credits` | numeric | Credits student is taking | 3.0 |
| `registration_date` | date | When student registered | "2025-04-15" |
| `drop_date` | date | When student dropped | "2025-09-01" |
| `residency` | string | In-state/out-of-state | "Resident" |
| `dual_credit` | boolean | Dual credit student | TRUE/FALSE |

### Important Notes

- **Privacy:** `student_id` must be encrypted/hashed to protect student privacy
- **Relationship:** Links to `cedar_sections` via `term` + `crn`. The denormalized course, campus, and department fields avoid this join in most analyses.
- **Size:** This is typically the largest table (millions of rows)

---

## 2a. `cedar_student_term_credits` (retired)

Retired 2026-11-04. Its columns — per-term and running attempted and completed UNM credits, counted from registered class-list rows with a credit value and de-duplicated the same way — are columns of `cedar_student_terms` (2b), which `build_credit_timeline()` and the Pathways credit cards now read. The transform no longer writes the file, and the app no longer loads it; a copy left in a data directory is ignored.

---

## 2b. `cedar_student_terms` (One Row per Student-Term)

**Purpose:** Every fact about a student in a term, stored once (ADR-001 step 2). Built in the transform by `build_student_terms()` (`R/branches/student-terms.R`) from the saved students, programs and degrees, whenever any of them is rebuilt. The full contract, column by column, is [student-terms.md](student-terms.md); the rules that matter most:

- One row per `(student_id, term)` for every student with any class-list row **or** any declaration that term, so waitlist-only, early-drop-only and declared-but-not-registered students are rows with `enrolled = FALSE`.
- `enrolled` is registered **or** late-dropped (enrolled at census): CEDAR's one definition of an enrolled student-term. `returned_next_regular_term` reads it in the next Fall or Spring; it is `NA` where `return_observable` is FALSE (the next regular term is past the settled edge, or has no class list at all), never FALSE.
- `student_classification` is where the student stood when the term began, read from the end of their previous term at the level (`classification_source` says where it came from; a first term has none; ISSUES I92). The description columns (`student_level`, `classification_as_pulled`, `student_campus`, `residency`) take the academic-studies value where there is one and the class list's otherwise; `description_source` says which, and `description_conflict` flags the two disagreeing. Level and home campus are stored as codes; academic studies' names are translated through `institution/<id>/student_levels.csv` and `campuses.csv` `source_names`, and an unlisted name is `NA` and reported.
- The pull-stamped fields (`inst_*`, `overall_*`, `inst_gpa`) are banned from the table; `validate_student_terms()` rejects them.
- `attempted_unm_credits`, `completed_unm_credits` and their running totals `cumulative_attempted_unm_credits` / `cumulative_completed_unm_credits` keep the definition the retired `cedar_student_term_credits` used, with `unm_credits_entering` and `timeline_valid` beside them, except that completed credits count every grade that earns credit (`GRADES_EARN_CREDIT`: C- to D- included, unlike the outcome rates' passing grades; build version 4, ISSUES I107), and attempted credits count a course withdrawn from late at its section's credits, held apart as `withdrawn_unm_credits` (build version 7, ISSUES I151; the builder reads `cedar_sections` for them); `build_credit_timeline()` and the Pathways credit medians read them from here.

On the 2026-10-27 pull: 518,889 rows (452,021 enrolled; 53,053 declared without a class list), 126 MB in memory, 5,442 student-terms where the two sources disagree (4,210 of them in Fall 2025, whose programs were pulled in November 2025 and whose class list in March 2026).

---

## 3. `cedar_programs` (Student Academic Programs)

**Purpose:** Student major, minor, concentration enrollment by term

### Required Columns

| Column | Type | Description | Example |
|--------|------|-------------|---------|
| `student_id` | string | **Encrypted** student ID | Hash |
| `term` | integer | Academic term | 202580 |
| `program_type` | string | Type of program | "Major", "Minor", "Concentration" |
| `program_name` | string | Program full name | "Mathematics BS" |
| `college` | string | College offering program | "AS" |
| `department` | string | Department name from MyReports | "AS Anthropology", "Physics Astronomy" |
| `student_level` | string | Student academic level | "UG", "GR" |
| `student_college` | string | Student's home college | "AS" |
| `student_campus` | string | Student's campus | "Main" |
| `as_of_date` | date | When data was extracted | "2025-01-10" |

### Optional Columns

| Column | Type | Description | Example |
|--------|------|-------------|---------|
| `degree` | string | Degree type | "BS", "BA", "MS", "PhD" |
| `classification` | string | Program classification | "Undergraduate", "Graduate" |
| `catalog_year` | integer | Catalog student follows | 202580 |
| `program_status` | string | Active, graduated, etc. | "Active" |
| `declared_date` | date | When program was declared | "2023-09-01" |
| `pell_eligible` | logical | Pell grant eligible this term | TRUE |
| `first_gen` | logical | First-generation college student | FALSE |
| `ipeds_race` | string | IPEDS race/ethnicity category | "Hispanic" |
| `gender` | string | Gender from Banner | "Female" |
| `time_status` | string | Full/half/less-than-half time | "FT", "HT", "LT" |
| `residency` | string | In-state / out-of-state / international | "Resident", "Non-Resident", "International" |
| `academic_standing` | string | Academic standing at term end | "Good Standing", "Academic Probation" |
| `inst_gpa` | numeric | Cumulative institution GPA | 3.42 |
| `inst_credits_attempted` | numeric | Cumulative UNM-only credits attempted | 90 |
| `overall_credits_attempted` | numeric | Cumulative credits attempted, UNM + transfer | 105 |
| `overall_credits_earned` | numeric | Cumulative credits earned, UNM + transfer | 96 |

> **Credit-hour notes:** All three are cumulative totals as reported on the Banner Academic Studies record. `inst_*` is UNM-only; `overall_*` includes transfer hours. These fields are useful for transfer-inclusive context and program-row metadata, but they should not be assumed to be a term-accurate UNM credit timeline. Use the credit columns of `cedar_student_terms` (through `build_credit_timeline()`) when an observed UNM credit progression is needed.

### Source-field notes for Pathways / Major Changes

Major Changes is intentionally explicit about CEDAR-to-Banner derivations:

| CEDAR field | Upstream MyReports/Banner field | Notes |
|-------------|----------------------------------|-------|
| `cedar_programs$term` | Academic Studies `Academic Period` | Converted to CEDAR `YYYYSS` term code via `academic_period_to_term()`. |
| `program_name` | Academic Studies `Major`, `Second Major`, minor/concentration name columns | `transform_programs()` expands wide program columns into one row per student-program-term. |
| `program_type` | Derived from which Academic Studies program column supplied the row | Examples: `Major`, `Second Major`, `First Minor`. |
| `major_code` | Academic Studies `Major Code`, `Second Major Code`, etc. | **The program's identity in CEDAR** (see below): the field, one code across degrees (`HIST`). |
| `program_code` | Academic Studies `Program Code` | Banner's degree program, `<degree>-<major>[-<college>]` (`BA-HIST-AS`, `MA-HIST`). Major rows only; a Second Major row has NA. |
| `is_pre_major` | CEDAR-computed | Derived from program naming/code patterns; not used as a separate major-change trigger when the program itself is unchanged. |
| `student_population` | Academic Studies `Student Population` | Used to label Native UNM vs Transfer in Pathways movement cards. |
| `inst_credits_attempted` | Academic Studies `Institution Credits Attempted` | Cumulative attempted UNM-only hours as recorded on the program row; not used for movement-card UNM medians. |
| `overall_credits_attempted` | Academic Studies `Overall Credits Attempted` | Cumulative attempted hours including transfer; used as transfer-inclusive context. |

When Pathways needs an enrollment anchor, it uses `min(cedar_registrations$term)`, derived
from Class Lists `Academic Period Code`. Treat that as first observed class-list
enrollment, not as a Banner start date. To avoid overstating entry timing, the
Major Changes headline entry cards exclude records already present at the data-start
term and records first observed with substantial prior UNM attempted credits; those
records remain available in the movement detail table. This entry-card eligibility
rule is separate from transfer classification: Transfer vs Always UNM comes from
the earliest available `cedar_programs$student_population` label, never from a
credit threshold. The attempted-UNM value used by the eligibility rule is
`cedar_student_terms$cumulative_attempted_unm_credits`, reconstructed from
Class Lists, not the frozen Academic Studies `inst_credits_attempted` field.

---

## 4. `cedar_degrees` (Graduates)

**Purpose:** Awarded degrees and pending graduates

### Required Columns

| Column | Type | Description | Example |
|--------|------|-------------|---------|
| `degree_id` | string | Unique identifier | Auto-increment |
| `student_id` | string | **Encrypted** student ID | Hash |
| `term` | integer | Graduation term | 202510 |
| `degree` | string | Degree awarded | "BS", "BA", "MS", "PhD" |
| `program_name` | string | Program name | "Mathematics BS" |
| `college` | string | College | "AS" |
| `department` | string | Department | "MATH" |
| `graduation_status` | string | Status | "Conferred", "Pending", "Applied" |
| `as_of_date` | date | When data was extracted | "2025-01-10" |

### Optional Columns

| Column | Type | Description | Example |
|--------|------|-------------|---------|
| `campus` | string | Campus | "Main" |
| `major` | string | Major name | "Mathematics" |
| `second_major` | string | Second major (if applicable) | "Physics" |
| `minor` | string | Minor | "Computer Science" |
| `cumulative_gpa` | numeric | Final GPA | 3.67 |
| `cumulative_credits` | numeric | Total credits earned | 128 |
| `honors` | string | Graduation honors | "Summa Cum Laude", "Cum Laude" |
| `admitted_term` | integer | When student first enrolled | 202180 |

---

## 5. `cedar_faculty` (retired)

Retired on 2026-11-18. It was built from an HR appointments report that the
project no longer receives, and no page read it. Git history keeps its
transform and the analyses that used it.

---

## 6. `cedar_holds` (Student Holds)

**Purpose:** every hold placed on a student's record (advisement, bursar,
admissions, registrar and the rest), with the dates it ran from and to. Built
by the transform's `holds` stage (`transform_holds()`) from the Student Holds
report. The app loads it when the file exists, without `hold_explanation` and
`created_by` (`thin_cedar_holds()`, `R/branches/holds.R`), for Bird's Eye >
Holds; without the file the page says the report has not been pulled. It is
there for the question of whether holds go with stopping out, with not
returning, and with registering late.

**Grain:** one row per hold, as the most recent pull that listed it saw it.
The report has no hold id. Two rows of different pulls are the same hold when
they share the student, the hold code, the start date, the explanation and
the originating office; the end date is left out because ending a hold
changes it. One pull can list the same hold twice with two end dates (2,393
times in the Fall 2026 pull, mostly advisement holds), and both rows are kept.

| Column | Type | Description |
|--------|------|-------------|
| `student_id` | string | Hashed as in every other table (`encrypt_if_needed()`); joins `cedar_student_terms` |
| `hold_code`, `hold` | string | The hold type and its name (`AV` Advisement, `BP` Bursar, Past Due Amt, `OR` Orientation, …; 31 codes in Fall 2026) |
| `hold_explanation` | string | The reason typed or stamped on the hold. About 80 stock phrases cover nine rows in ten ("Mandatory Freshman Advisement", "Payment Due"); the rest is free text typed by staff and can name people. Group on it; never show it on a page. `NA` when blank |
| `origin_office_code`, `origin_office` | string | The office that placed it. `NA` when blank |
| `created_by` | string | The username that placed it, hashed (md5). Five accounts place 94% of holds: they are batch jobs |
| `hold_from_date`, `hold_to_date` | date | When the hold ran from and to |
| `open_ended` | logical | The end date is Banner's 2099-12-31: nobody has ended the hold |
| `pull_term` | integer | The term whose pull this row came from |
| `as_of_date` | date | The day that pull was made |
| `in_latest_pull` | logical | FALSE for a hold the student's own most recent pull no longer lists |

Its `pulls` attribute (`attr(cedar_holds, "pulls")`) lists the terms pulled:
`pull_term`, `as_of_date`, and the students and rows each pull held.

### Holds and coming back

`holds_next_term_population()` (`R/branches/holds.R`) reads the table for the question of whether a hold that stops registering goes with not coming back: the student-terms at a level that could come back the next regular term, the holds in force for each on the day that term's registration opened (`cedar_terms$registration_opens`), and one group each. Its three readers are `get_holds_return()`, `get_hold_clearing()` and `get_late_registration_outcomes()` (`R/cones/holds-return.R`, `R/cones/holds-clearing.R`, `R/cones/holds-late-outcomes.R`), assembled with a text preview by `build_holds_leaving()` (`R/features/holds-leaving.R`). The file headers carry the rules: who is left out and why, what counts as in force, why a student who withdrew from every course is read apart, and why the comparison within GPA × credit cells is not a cause.

### Reading it

- **The report's title says "Active". It is not.** A pull lists every hold a
  student has had, ended or not: of 251,795 rows in the Fall 2026 pull,
  235,955 had ended and 15,577 had no end date. A hold in force on a day is
  `hold_from_date <= day & hold_to_date >= day`.
- **A term picks students, not holds.** Pulling a term returns the students
  registered in it, each with their whole hold history, so the raw file
  (`student_holds`) repeats a hold once for every pulled term the student was
  registered in. `pull_term` says which pull a row came from; it does not say
  the hold belongs to that term.
- **A hold's dates are known only up to its `as_of_date`.** A hold still open
  then may have ended since. For a student still being pulled the next pull
  says so; for a student who left, nothing does. Before reading "the hold was
  never lifted" into an open hold on a student who stopped out, compare
  `as_of_date` with the date in question.
- **No row means no hold only for a pulled student.** 94% of Fall 2026's
  enrolled students appear in its pull; the rest had no hold in the window.
  A student none of whose terms is in `pulls` was never asked about.
- **The window is ten years.** The report keeps holds that began on or after
  a date the form requires, and the form allows ten years back from the day
  of the pull. A hold that began earlier is not listed.
- **`in_latest_pull = FALSE`** means the hold was listed for the student once
  and is not now: removed from Banner, changed in a field that identifies it,
  or begun before the latest pull's window. Filter to `TRUE` for the
  student's record as last seen.
- **Which holds stop a student registering is not in the report.** Banner
  records it per hold code; the institution says it in
  `institution/<id>/hold_codes.csv` (`R/lists/hold_codes.R`), where a blank is
  not decided, never "stops nothing". Bird's Eye > Holds > Hold Codes lists
  every code with what the file says and a link to its line
  ([user guide](../users/holds.md#deciding-a-code)).
- The student's major, college and population on the report are not carried:
  `cedar_student_terms` describes the student.

---

## Relationships Between Tables

```
cedar_sections
    ├─► cedar_registrations (via term + crn)
    │       └─► cedar_programs (via student_id)
    │       └─► cedar_degrees (via student_id)
```

### Key Foreign Key Relationships

1. **sections → enrollments:** `cedar_sections.term + crn` = `cedar_registrations.term + crn`
2. **enrollments → programs:** `cedar_registrations.student_id` = `cedar_programs.student_id`
3. **enrollments → degrees:** `cedar_registrations.student_id` = `cedar_degrees.student_id`

---

## Data Size Expectations

Typical data volumes for a mid-sized university (~25,000 students):

| Table | Rows per Term | Total (5 years) | Memory (approx) |
|-------|--------------|-----------------|-----------------|
| `cedar_sections` | 5,000 - 8,000 | 40,000 - 60,000 | 5-10 MB |
| `cedar_registrations` | 100,000 - 150,000 | 750,000 - 1M | 60-100 MB |
| `cedar_programs` | 30,000 - 40,000 | 200,000 - 300,000 | 15-25 MB |
| `cedar_degrees` | 5,000 - 8,000 | 40,000 - 60,000 | 3-5 MB |
| **Total** | | | **~100 MB** |

Compare to current MyReports format: ~300MB for same data!

---

## Common Queries

### Get enrollment by department
```r
cedar_sections %>%
  filter(term == 202580, status == "A") %>%
  group_by(department) %>%
  summarize(total_enrollment = sum(enrolled))
```

### Get student's course history
```r
cedar_registrations %>%
  filter(student_id == "hashed_id") %>%
  select(term, subject_course, course_title, final_grade)
```

### Count majors by program
```r
cedar_programs %>%
  filter(term == 202580, program_type == "Major") %>%
  group_by(program_name) %>%
  summarize(headcount = n_distinct(student_id))
```

### DFW rates by course

Every attempt is classified once at load into `cedar_attempts` (one row per
student, course, campus and term, to the graded edge). Read its `outcome`:
`pass`, `dfw`, or NA for an early drop or a row with no posted grade. AUD is
excluded even under DG/DW late-drop status. Check the data location too:
Docker mounts `CEDAR_DATA_DIR`, which may differ from the repository's
`data/` copy used by RStudio.

```r
cedar_attempts %>%
  filter(term >= 202080, !is.na(outcome)) %>%
  group_by(subject_course, campus) %>%
  summarize(
    dfw_count = sum(outcome == "dfw"),
    total_count = n(),
    .groups = "drop"
  ) %>%
  mutate(dfw_rate = dfw_count / total_count)
```

---

## Column Naming Conventions

CEDAR uses **snake_case** for all column names to ensure consistency:

- ✅ `student_id`, `course_title`, `enrollment_date`
- ❌ `StudentID`, `CourseTitle`, `Enrollment Date` (avoid)

### Standard Abbreviations

| Abbreviation | Meaning |
|--------------|---------|
| `id` | Identifier (primary key or foreign key) |
| `crn` | Course Reference Number |
| `term` | Academic term code (YYYYCC format) |
| `dept` | Department |
| `pct` | Percentage |
| `enrl` / `enrolled` | Enrollment |
| `max` | Maximum |
| `min` | Minimum |
| `avg` | Average |

---

## Data Types

Follow these conventions for consistency across institutions:

| Type | R type | Description | Example |
|------|--------|-------------|---------|
| **Identifiers** | `character` | Always string, even if numeric | "12345", not 12345 |
| **Term codes** | `integer` | 6-digit term code | 202580 (Fall 2025) |
| **Counts** | `integer` | Whole numbers | 28, 150 |
| **Percentages** | `numeric` | Decimals 0-1 | 0.93 (not 93) |
| **Dates** | `Date` | Standard date type | "2025-08-20" |
| **Flags** | `logical` | TRUE/FALSE | TRUE, not "Y" |

---

## Privacy & Security

### Student ID Encryption

**CRITICAL:** Never store plaintext student IDs. Always encrypt/hash before saving to CEDAR tables.

```r
# Example encryption (use stronger method in production)
library(digest)
encrypt_student_id <- function(id) {
  digest(paste0(id, Sys.getenv("CEDAR_SALT")), algo = "sha256")
}

# In transformation
cedar_registrations <- class_lists %>%
  mutate(student_id = encrypt_student_id(`Student ID`))
```

### Sensitive Columns

Mark these as optional or exclude entirely based on your institution's policies:
- Email addresses
- Student addresses
- Social Security Numbers (NEVER include)
- Detailed demographic data beyond aggregated reporting needs

---

## Next Steps

1. **Read the transformation guide:** See `data-transformation-myreports.md` for how to map MyReports → CEDAR
2. **Review sample data:** Check `data/samples/` for example CEDAR tables
3. **Run validation:** Use `validate_cedar_data()` function to check your tables
4. **Start using:** Load CEDAR tables instead of raw vendor data in your analytics

---

## Questions?

- **How do I map my data?** See the institution transformation guide, [data-transformation-myreports.md](data-transformation-myreports.md) (UNM's MyReports exports), and the mapping files described in [ADR-002](https://github.com/cedar-collective/cedar/blob/main/docs/developers/architecture-decisions.md#adr-002-explicit-mapping-files-replace-runtime-department-inference)
- **What if I don't have a column?** Many columns are optional - provide what you have
- **Can I add custom columns?** Yes! Add institution-specific columns as needed
- **How do I validate?** Run `source("R/data-validation.R"); validate_cedar_tables()`

## Loaded tables, units and course ids

How each loaded table is built, and how every row gets its unit and its course at load. Moved from `AGENTS.md` on 2026-11-07, which keeps the rules.

| Table | Rows | What it is / most-used columns |
|-------|------|-------------------------------|
| `cedar_sections` | ~50k | One row per DESR section row. `term`, `crn`, `subject_course`, `campus`, `department`, `enrolled`, `total_enrl`, `is_combined`, `is_topics` |
| `cedar_registrations` | ~1.9M | One row per student-course-term. `student_id`, `term`, `subject_course`, `campus`, `level`, `final_grade`, `registration_status_code`. Saved and loaded without the student-description columns (`thin_class_list()`) |
| `cedar_class_list_descriptions` | ~470k | Saved by the transform; the app reads it at start only to summarise the roster's majors, then lets it go. One row per `student_id`, `term`, `as_of_date` and distinct roster description (`student_level`, `student_classification`, `major_code`, `major_name`, `student_college`, `student_campus`, `residency`, `dual_credit`), with `rows`, the class-list rows that carried it (`build_class_list_descriptions()`). `build_student_terms()` reads it; the summary (`summarize_class_list_majors()`, `data_objects$cedar_class_list_majors`) lets Admin > Mappings name an unmapped roster major. About 7 MB saved against 8 MB of columns on the class list file, and 56 MB in memory against 122 MB |
| `cedar_programs` | ~200k | One row per student-term program declaration. `program_name`, `program_code`, `dept_code`, `college_code`, `student_campus`, `pell_eligible`, `first_gen`, `ipeds_race`, `gender`, `time_status`. Its `*_credits_*` columns are pull-stamped — see the field reliability contract |
| `cedar_degrees` | ~20k | Awarded degrees. `degree`, `program_name`, `dept_code`, `cumulative_gpa`, `cumulative_credits` |
| `cedar_student_terms` | ~520k | One row per student-term with any class-list row or declaration. Built by `build_student_terms()` in the transform from students, programs and degrees (ADR-001 step 2; contract [student-terms.md](student-terms.md)). `enrolled` (registered or late-dropped: **CEDAR's one definition of an enrolled student-term**), `returned_next_regular_term` / `return_observable`, description columns in code vocabulary with the source and any conflict flagged, per-term and running (`cumulative_*`) attempted and completed UNM credits with `unm_credits_entering` and `timeline_valid`, grade points and graded hours per term and running (`quality_points`, `graded_hours`, `cumulative_*`; build 3, ADR-001 step 7 group 4: what `build_gpa_timeline()` divides, so the comparison's GPA covariate reads the table), `dfw_grades`, `degree_awarded`. Loaded by the app, which stops without it. Roadblocks reads its return, Course Dynamics retention its `enrolled` (I44 closed), every credit position its running totals through `build_credit_timeline()` (`cedar_student_term_credits` is retired) and the Gen Ed major mix its `primary_major_code`, Pathways' classification axis and the Gen Ed graduate cohort its `student_classification`, Dept Trends' SCH by major its `primary_major_code` (named through `name_program_codes()`), Course Dynamics' rollcall and the Waitlists splits its `student_classification` and `primary_major_code` (`attach_student_descriptions()`), and since 2026-11-07 every other reader of a student's description: the Course Report's DFW by classification and major, the Dept Dashboard's donuts and composition shifts, Admin's home-campus counts, Regstats' sophomore screen and the enrollment projections (0.29.0). The loaded class list carries none |
| `cedar_courses` / `cedar_course_codes` | ~7.5k / ~7.6k | **The course dimension** (ADR-001 step 4), built at startup by `build_cedar_courses()` (`R/branches/courses.R`) from the sections, the class lists and `course_code_history.csv`; never saved. `cedar_courses` is one row per `course_id`: the last code of a confirmed succession chain (`SOC 371` → `SOCI 371`; `SOC 250` → `SOCI 250` → `SOCI 2315`) or the code itself, with the current `subject` and `course_number`, `level`, latest `course_title`, `first_term` / `last_term` over every code, `n_codes` and `former_codes`. `cedar_course_codes` is one row per code in the data with its `course_id`, where it appears (`in_sections`, `in_class_lists`) and `steps`. **Every loader keys the tables on the course** (decided 2026-11-07): `attach_course_ids()` sets `subject_course` on the loaded `cedar_sections` and `cedar_registrations` to the `course_id`, keeps the code the registrar used that term as `listed_code`, and writes `course_id` beside them (one shared vector). **So `subject_course` on a loaded table is the course**: a reader that filters, groups or joins on it follows a renamed or renumbered course across its codes with nothing to remember, and a reader that names the term's code (a section listing; "also listed as SOC 371") reads `listed_code`. The saved files keep the registrar's code. A picked code, current or former, resolves through `course_id_of()` / `course_ids_of()` or the shared `course` filter (`filter_DESRs()`, `filter_class_list()`), and the course box lists the current code only, finding a course by a former one (`course_picker_choices()`). Readers name a course's former codes from `course_former_code_spans()` (Regstats, Waitlists, the Dashboard), from `course_earlier_numbers()` in the scope bar of a page run for picked courses (Course Dynamics, Enrollment, Waitlists) and Low Enrollment's history text (`"2 (Sp20); also as SOC 250"`). A cache over the loaded tables records `course_code_renames()` in its key or on its payload (Regstats v6, `cedar_course_terms`, the course flows, the neighbors cache). The enrollment projections read by course from model 0.28.0. The code-level functions alone read the registrar's code (`build_cedar_courses()`, `detect_course_renamings()`). `cedar_attempts` and `cedar_course_terms` are the measure tables (rows below) (ISSUES I37, I45) |
| `cedar_course_terms` | ~61k | **The course-term measure table** (ADR-001 step 4), counted by `build_course_terms()` (`R/branches/course-terms.R`) from the keyed class list and held at `data_objects[["cedar_course_terms"]]`. **Built by the transform** (`transform_measures()`, step 6), never by the app: the loader (`cedar_load_measure_table()`) refuses, and the start stops, unless `course_terms_is_current()` finds its build version (`COURSE_TERMS_BUILD_VERSION`), its columns and the class list's renames, and the stamps of the mapping files (`cedar_dims_fingerprint`) and the first term (`cedar_min_term`) match the app's. One row per `campus`, `college`, `term`, `subject_course` (the course) and `part_term`, with `level`, `department` and the class-list counts: `registered` (final), `dr_early`, `dr_late`, `dr_all`, `wl_all` (waitlist rows, not true demand), `cl_total` (ever registered) and `census_enrl`. A student is in one part of term of a course-term-campus, so the part-of-term rows sum exactly to course × term × campus. It holds no mean or baseline across terms: that is the reader's question. A reader takes it as a parameter and refuses one not current for its class list (`require_current_course_terms()`), or, holding no class list, one not of this build (`require_course_terms_build()`). Build 2 adds the outcome counts from `cedar_attempts`: `attempts` (the DFW denominator, `passed + dfw`), `passed`, `dfw` and `withdrawn` (late withdrawals, part of `dfw`), zero for a graded course-term with no attempt and **NA after `last_graded`**, where nothing has posted; it is stamped with the `graded_edge` it was counted to, and the loader refuses a copy counted to another. **Build 3 (ADR-001 step 7 group 3, 2026-11-08) makes it the full join of two sides.** The class list's side adds `first_day_enrl`, `first_day_basis` and `first_day_started_enrl` (`calc_first_day_enrl()` over the rows in active sections). The schedule's side is the active offerings (status A with seats or students) counted by `get_enrl()` at the same grain: `sections`, `seats` (enrolled + available), `seats_known` (every section's seats finite and positive), `desr_enrl`, and `sections_matched` (active sections the class list has a row in). **NA on a side means that source has no row** (EC-11b): a cancelled offering students registered in has NA `sections`; an offering nobody is listed in has NA `registered`, census and first day, and `sections_matched` 0. A reader compares the sides and says which is missing, never fills one from the other, and takes a first day as the course's only when every section is matched. **Build 4 (group 3b, the same day) counts a crosslisted section once, under its home listing** (`keep_home_sections()`, the rule the Department Dashboard and the registration snapshots already applied): a partner listing's row holds students and no section, the seats are the family's, and a fill read against them needs the family (the Course Report's crosslist payload), not one listing. Regstats (its lifecycle history and saturation seats), the Department Dashboard's Regstats flags, Waitlists' census history, the Course Planning History (Degree Explorer's tiles), the registration snapshots (their registrations, drops, sections and seats; the waitlist count is still class-list true demand) and the demographic shares' denominator (`summarize_student_demographics()`) read it; `filter_course_terms()` scopes it by the class list's option names and refuses a section or student option it cannot answer. Two readers still count the class list on purpose, each marked where it counts: the Enrollment page's Courses table counts the sections the page's filters selected, by CRN (`attach_enrollment_section_counts()`), which the table cannot answer, and the Course Report's crosslist family counts each student once across the listings they registered under |
| `cedar_course_flows` | ~1.6M (111 MB) | **Every next-term course pair**, counted by `build_course_flows()` (`R/branches/course-flows.R`) from the keyed class list and held at `data_objects[["cedar_course_flows"]]`. Built by the transform (step 6), never by the app; the loader refuses it unless `course_flows_is_current()` finds its build version, columns, enrollment edge and the class list's renames, and its mapping-file and first-term stamps match. One row per `campus`, `source_course`, `term`, `dest_course` and `next_term` (regular terms, registered students on the same campus both terms) with `n_students`, and the source and destination college and term type. Pairs stop at `cedar_longitudinal_edge()`: a destination term past `last_enrolled_complete` is still registering and is not a follow-up. Summer is not a step: a Spring's next regular term is Fall, a Summer's is Fall, nothing's is Summer. Regstats' downstream signals read it, and since 2026-11-08 (ADR-001 step 7 group 4) the Course Report's term-after courses (`get_course_destinations()`, by source) and term-before courses (`get_course_feeders()`, the same pairs by destination: a Fall's feeders include its Summer's courses, a Summer has none). Same-term co-enrollment is not in it and is counted from the class list |
| `cedar_attempts` | ~1.4M | **The attempt measure table** (ADR-001 step 4), built by `build_attempts()` (`R/branches/attempts.R`) from the keyed class list and the graded edge, held at `data_objects[["cedar_attempts"]]`. Built by the transform (step 6), never by the app; the loader refuses it unless `attempts_is_current()` finds its build version (`ATTEMPTS_BUILD_VERSION`), `cedar_outcome_policy_version`, columns, `graded_edge` and the class list's renames, and its mapping-file and first-term stamps match. One row per `student_id`, `term`, `campus` and `subject_course` (the course; `listed_code` the term's code), with `college`, `part_term`, `subject_code`, `level`, `department`, `crn`, the section's `instructor_id` and `instructor_name`, `registration_status_code`, `final_grade` as the classifier read it (an early drop is `Drop`, a late drop with no grade `W`), `outcome_category` (pass, c_minus, d, f, other_nonpassing, w_late_withdrawal, early_drop, missing) and `outcome` under the default policy: `pass`, `dfw`, or NA for an early drop or a registered row with no grade. The rows: registered, early-drop and late-drop rows, audits excluded, terms up to `last_graded`; a duplicate student-course-campus-term stops the build. No description of the student: a reader groups by classification or major through `attach_student_descriptions()`. **Every grade-reading analysis reads it** (ADR-001 step 7, 2026-11-08): the outcome hub (`R/branches/course-attempts.R`) scopes it with the class list's options (`filter_attempts()`) and counts `attempt_outcome_flags()` off `outcome_category`; Roadblocks reads `outcome`. It replaced saved `cedar_grades` (classified before the dedup, by CRN; retired 2026-11-07) |

### Measure tables: the columns

The column lists are the constants the builders and loaders check (`ATTEMPTS_COLUMNS`, `COURSE_TERMS_COLUMNS`, `empty_next_course_pairs()`, `STUDENT_TERMS_COLUMNS`); a saved table with another set is refused. A cone takes a table as a parameter and reads these names. `cedar_student_terms` is on its own page ([student-terms.md](student-terms.md)).

**`cedar_attempts`** — one row per `student_id`, `term`, `campus`, `subject_course`.

| Columns | Meaning |
|---|---|
| `student_id`, `term`, `campus`, `subject_course` | the key; `subject_course` is the course (`course_id`), `listed_code` the term's registrar code |
| `college`, `part_term`, `subject_code`, `level`, `department`, `crn` | the section's college, part of term, subject, level, unit and CRN |
| `instructor_id`, `instructor_name` | the section's instructor |
| `registration_status_code`, `final_grade` | as the classifier read them: an early drop is `Drop`, a late drop with no grade `W` |
| `outcome_category` | `pass`, `c_minus`, `d`, `f`, `other_nonpassing`, `w_late_withdrawal`, `early_drop`, `missing` |
| `outcome` | the default policy: `pass`, `dfw`, or NA for an early drop or a registered row with no grade |

**`cedar_course_terms`** — one row per `campus`, `college`, `term`, `subject_course`, `part_term`. NA on a side means that source has no row for the course-term.

| Columns | Side | Meaning |
|---|---|---|
| `campus`, `college`, `term`, `subject_course`, `part_term` | key | with `term_type`, `subject_code`, `level`, `department` |
| `registered`, `dr_early`, `dr_late`, `dr_all`, `wl_all`, `cl_total`, `census_enrl` | class list | final, early drops, late drops, all drops, waitlist rows (not true demand), ever registered (`registered + dr_all`), census (`registered + dr_late`) |
| `first_day_enrl`, `first_day_basis`, `first_day_started_enrl` | class list | the first-day count from status dates; NA with the basis saying why; the begun sessions' count as a lower bound |
| `sections` | schedule | active offerings: a crosslisted class is one section, under its home listing. 0, not NA, on a row that is only another class's partner listing. Add this up to count classes |
| `listed_sections` | schedule | the sections listed under the row's code: `sections` plus the partner listings (a crosslisted class's listing under another code). What a per-course reader tests: a row is on the schedule when this is not NA |
| `sections_matched`, `seats`, `seats_known`, `desr_enrl` | schedule | over the listed sections: those with a class-list row, scheduled seats (`enrolled + available`), whether every section's seats are known, the DESR headcount. **Each listing of a crosslisted class has an enrollment limit and students of its own** (ISSUES I138), so a partner listing's row holds its own seats and a class's seats are its listings' rows added together. A combined (lecture and lab) course is counted by its group's total under the home rule, so its other rows add nothing |
| `attempts`, `passed`, `dfw`, `withdrawn` | attempts | outcome counts from `cedar_attempts`; NA after `last_graded` |

**`cedar_course_flows`** — one row per `campus`, `source_course`, `term`, `dest_course`, `next_term`.

| Columns | Meaning |
|---|---|
| `campus`, `source_course`, `term`, `dest_course`, `next_term` | the key: registered on the same campus both terms; `next_term` is the term's next regular term, never Summer |
| `source_college`, `source_term_type`, `dest_college`, `dest_term_type` | each side's college and term type |
| `n_students` | distinct students in the pair |
| `cedar_dims` | — | The mapping files as dimension tables (`colleges`, `units`, `subjects`, `programs`, `settings`), built once at startup by `build_cedar_dims()` (`R/branches/dims.R`) and held at `data_objects[["cedar_dims"]]`. Never saved. A cone that needs a dimension by name takes it as `dims`; `attach_unit()` reads it (ADR-001 step 3). Every lookup the retired `cedar_lookups.qs` used to carry is read off it: `unit_names(dims)`, `college_code_names(dims)`, `subject_units(dims)`, and `name_program_codes(codes, dims)` for a program code's display name (programs.csv's, which names every code the data carries, the class-list-only ones as proposed rows; a code with no row is shown as itself and listed by the mapping audit). A department's programs are its own rows (`filter_programs_to_dept()`), never names |

**Every unit is attached at load, by one function (ADR-001 step 3, 2026-11-06).** No saved table stores a unit or a college. `cedar_sections` and `cedar_registrations` carry the subject and Banner's section college (`source_college`); `cedar_programs` and `cedar_degrees` carry the program code and Banner's two college values (`source_college` and `source_college_code` / `source_student_college`); `cedar_student_terms` carries its primary major's code and the source's college for it (`primary_source_college_code`, `primary_source_college`). The in-memory `department` / `college` / `college_basis` on sections and class-list rows, `dept_code` / `program_college` / `college_code` / `college_basis` / `student_college` on programs and degrees, `primary_dept_code` / `primary_college_code` / `primary_college_basis` on student-terms, and the `crosslist_external` / `crosslist_partners` that follow a department, are written by `attach_default_units()` in `R/branches/dims.R` at every start (`global.R`, the cache-warming scripts, `cedar-repl.R`) through `attach_unit(rows, dims, hierarchy)`: the only code that resolves a unit, wrapping the two rules in `R/lists/institution_files.R`. `tests/testthat/test-architecture.R` ratchets every other resolution site, the transform included. A file stamped by an older transform loads the same way: the loader drops its copy first. The default columns always mean the subject's unit (sections, class lists) or the program's unit (declarations, degrees, student-terms); a reader that wants another hierarchy calls `attach_unit()` with its own `cols`, never into those names. Measured on the 2026-10-08 pull: every value the transform used to stamp is reproduced on all five tables.

**Every course code gets its id at load the same way (ADR-001 step 4, 2026-11-06).** `build_cedar_courses(sections, students, dims)` in `R/branches/courses.R` gives every `subject_course` in either table one `course_id`, following the confirmed rows of `institution/<id>/course_code_history.csv` step by step (a subject row renames every number under it; a course row renumbers one course; a chain may mix the two), and `attach_course_ids()` keys `cedar_sections` and `cedar_registrations` on it at every loader beside the units. A proposed row assigns nothing: it is `detect_course_renamings()`'s candidate, written by `scripts/propose-code-history.R --write` with its evidence, and the dimension keeps the two codes as two courses until someone confirms it, exactly as a proposed unit mapping assigns no unit. The saved files are never rewritten (annotate, never mutate): in memory `subject_course` is the course and `listed_code` the term's code. Measured on the 2026-10-08 pull: 7,450 courses from 7,641 codes, the two confirmed subject renames (PSY, SOC) and the 61 CCST → CCS course rows (CCST is the lower-division prefix, CCS still the upper-division one) joining 216 codes; SOCI 371's history now begins Fall 2018 instead of Fall 2021. Build 8 s, attach under a second. A course that splits into two codes has no row by design: the validator refuses a confirmed code with two successors, because one code cannot have two ids.

**The mapping files decide every unit (ADR-002 Stage 3).** A program's unit is the one its row in `institution/<id>/programs.csv` names: the confirmed row for (code, college), else the code's every-college row. Concentrations take the unit of the student's primary major that term. A course's unit comes the same way from `subjects.csv`, keyed on subject, section college (translated through `colleges.csv`, so a renamed college still matches) and level. **A code with no confirmed row has no unit (`NA`)** and is listed on Admin > Data & Usage > Mappings and in the end-of-transform mapping audit: the designed state for a code awaiting a decision, never a department named after itself. Programs no department owns (Non-Degree, Undecided) are `basis = no_unit`. A decision is an edit to the file, through a pull request; it takes effect at the next start, and the deploy restarts the app. Nothing is rebuilt for it. The deploy gate (`scripts/rebuild-programs-if-mappings-changed.R`, also run by every refresh; the name is historical) now builds only `cedar_student_terms`: when it is missing, older than the students, programs or degrees file it reads (by file time), short a column the builder now writes, or stamped with an older rule version than `STUDENT_TERMS_BUILD_VERSION` (bump it when the builder's rules change the values it writes), it is built in its own R process (`--tables student_terms`), so the app never starts without it. The transform keeps every stage's heap until it exits, and one process carrying four tables into the student-term stage was killed for memory on an 8.6 GB host.

**Colleges come from the files too (Stage 3b).** A student counts under their primary major's college that term, on all their rows (`college_code`, `student_college`; each row's own is `program_college`); a course under its subject row's `college_code`, else its unit's home college; a degree under its program's. A code not yet decided reports Banner's college, labelled `college_basis = "banner"`. Banner's values stay beside as `source_college` (and `source_college_code`): the mapping audit reads those, reports never should.

### Major code and program code: what "a program" is

Banner gives each declaration two codes, and CEDAR uses them for different
things:

| | History B.A. | History M.A. | History Ph.D. | History pre-major |
|---|---|---|---|---|
| `major_code` (the field) | `HIST` | `HIST` | `HIST` | `FHIS` |
| `degree` | Bachelor of Arts | Master of Arts | Doctor of Philosophy | Bachelor of Arts |
| `program_code` (Banner's degree program) | `BA-HIST-AS` | `MA-HIST` | `PHD-HIST` | `BA-FHIS-AS` |

**A program in CEDAR is a major code.** `programs.csv` is keyed on it (its
`program_code` column holds major codes, not Banner program codes), and so are
a program's unit, its pre-major `leads_to`, its renames in `program_code_history.csv`,
the population groups, and every program a page lets you pick (Pathways,
Headcount): one choice per major code, renames joined, its degrees together.
The degree is a separate attribute, in `degree` and Banner's `program_code`;
`cedar_degrees` carries both too. A B.A. and an M.A. in History are one
program at two degrees, and a B.A. and a B.S. in Psychology (`BA-PSY-AS`,
`BS-PSY-AS`) one program at two (ISSUES M37: no population can yet be
restricted to one degree). A pre-major has its own major code and joins its
program through `leads_to`. Two programs that share a Banner name are two
major codes and stay two (`ARCH`, `ARCT`). The degree-specific code is read
where a degree matters: each Degree Explorer map names its own
`program_codes` (`degree_catalogs.csv`).

**The self-named fallback is gone and must not return.** The old chain ended at `major_code` itself, giving an unmapped program a department named after its own code that no report could tell from a real one — which is how Radiologic Sciences reported 35 students at department level when it had 229 (ISSUES.md I7). EC-14 in `tests/testthat/test-transform-status.R` fails if it comes back. `program_map.qs` and `R/lists/program_code_maps.R` were retired at Stage 4: the runtime lookups in `catalog_lookups.R` come from the files too, and a pre-major's flag and target are the file's (`is_pre_major`, `leads_to`), never inferred from an F prefix. A department's rows are the rows whose own `dept_code` it is — `filter_programs_to_dept()` in `R/branches/headcount.R`, shared by Headcount, Dept Trends and the Dept Dashboard — never rows matched by program name (ISSUES.md I15).
