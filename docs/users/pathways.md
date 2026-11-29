---
title: Pathways
parent: User Guide
nav_order: 5
---

# Pathways
{: .fs-9 }

**Student-population views of course taking and major movement**
{: .fs-6 .fw-300 }

---

Open **Pathways > Student Pathways**. It lets you define a student population, then look at how that group appears in courses, sequences, roadblocks, and major-change records. It is meant to make program-level patterns easier to inspect, not to turn those patterns into automatic judgments about courses, instructors, or students.

Most Pathways views are descriptive. They can show where a pattern is worth asking about, but they do not by themselves explain why the pattern exists.

---

## Build a population

Use the filter stripe at the top of the tab, then click **Define Population**. Pathways studies undergraduates: the Majors and Department lists hold only the programs undergraduates declared, every population is built from undergraduate records, and the population's description ends "undergraduate".

{% include definition-summary.html id="pathways-population" %}

| Control | What it does |
|---|---|
| **Select population by** | Choose majors, a department, a preset major group, or demographic criteria. |
| **Majors / Department / Major Group / Demographics** | Defines the starting population. Each major is one major code (History is `HIST` at every degree), shown with its catalog name and code; a program that was renamed is one choice listing both codes (Liberal Arts & Integrative Studies: LAIS, LIBA). Two programs that share a name, such as a B.A. and a B.S. or an online version, are separate choices. To tell them apart, each choice also lists the degrees its students declared, their home campuses and the years it was declared. A department means the programs it owns. |
| **Population scope** | For major, department, and preset populations, choose declared majors only, declared + pre-major, or pre-major only. |
| **Campus** | Limits the population by student campus. |

The scope stripe below the filters shows how many students matched, the span of program records used, every program code counted with its name and how many students hold it, any rename that joined two codes (from the institution's code history), the pre-majors counted with the program each leads to, and the analysis-through term. Students are matched by program code, never by name. For Major Changes, it also shows how many selected-unit students are excluded from timing cards because their first observed UNM course history begins too late to estimate credits reliably.

---

## Subtabs

### Population

Shows the population definition, entry-status composition, and college comparisons where available. Use this as a quick check that the population you built is the one you intended.

### Roadblocks

{% include definition-summary.html id="roadblocks" %}

The courses may lie outside the focal department if selected students take them.

Roadblocks uses the **first eligible observed outcome** for each student in each
course and delivery campus. A student who first receives a DFW and later passes
remains in the DFW comparison; the repeat can still demonstrate next-term return.
A student who held two sections of one course in a term (switched sections, or a
lecture and its lab) has one outcome there: the section of record, a registered
section before a late withdrawal, and a posted grade before none. The scope note
reports omitted later records and invalid records across the selected scope
before minimum-size thresholds are applied.

Read the columns together:

- **Pop DFW / Pop pass:** mutually exclusive student counts, based on the selected first outcomes.
- **DFW stop-out / Pass stop-out:** the percentage of each group without next-regular-term return, after excluding degree-term completions from the stop-out numerator.
- **Pop gap / Baseline gap:** DFW stop-out minus pass stop-out, in percentage points, for the selected population and other students respectively.
- **Excess gap:** population gap minus baseline gap, also in percentage points.
- **Impact:** the positive excess gap as a proportion, multiplied by the population DFW count. For example, a 10-point excess gap and 30 DFW students give an impact score of 3. This is a prioritization score, not evidence that the course caused three departures.
- **Pop DFW rate / Baseline DFW rate:** DFW students divided by DFW plus passing students in these same first-outcome comparisons. These are not all-attempt course DFW rates.

All calculations retain full precision until display. A missing comparison stays
missing rather than becoming zero. Counts and percentages describe associations;
differences in student preparation, course timing, and other circumstances can
explain them. The within-group chi-square p-values available to R analysts do not
test the excess gap and are not adjusted for scanning many courses.

### Course Timing

{% include definition-summary.html id="course-timing" %}
{% include definition-summary.html id="credit-position" %}

Each axis has a run-specific note beneath its chart. Credit positions entering
a term exclude that term's own work. The displayed credit axes use attempted
credits; they do not represent historical Banner earned-credit totals.

### Course Pairs

Shows common ordered course pairs: courses students often take before or after one another. These are observed course-taking sequences, not catalog requirements.

Course A records are counted only when CEDAR has the full follow-up window needed by the selected max term gap. This prevents newer terms from making follow-on rates look artificially low simply because the data ends.

### Course to Major

Connects course-taking to later selected-unit entry. The **Course + Instructor Signals** table shows course, title, instructor, and later declaration patterns. Course titles are matched at the course-title and instructor level so topics courses with the same number but different titles are not collapsed together.

The **Courses Before Major Entry** heatmaps are limited to the selected population and show courses taken before students first appear in the selected unit. They are intended to make visible which courses are commonly in students' records before entry, not to imply that any course caused the later declaration.

This subtab has two scopes. The Course + Instructor table uses the population only to resolve the focal department/subject prefixes, then scans all eligible students in those focal-subject courses. The heatmaps use only the selected population.

### Major Changes

Shows movement into, within, and out of the selected majors. The page separates pre-major and full-major patterns where that distinction is visible in the program records.

The page opens with **Semester by Semester After Entering**: of the students who entered the selected majors, one bar for each semester after, split into still in it, enrolled in another major, awarded a degree, and not enrolled that semester. Pick Undecided as the major to see how long students stay Undecided and how many are no longer enrolled without having declared. Each bar counts only the students whose semester that far on is complete in the data, so recent entrants are in the early bars only; students already in the major when the data begin are left out and counted in the sentence above the chart. "Not enrolled that semester" includes students who came back later. **Students who entered as** reads one group alone: new first-time students, new transfer students, or students already at UNM when they entered the major (continuing, readmitted or changing level), from what the record says in the term they entered. The groups stay enrolled at different rates, so all students together is a blend.

The movement cards below it focus on four timing questions:

- When do students first appear in the selected majors as pre-majors?
- When do students first appear as full majors without a pre-major record first?
- When do pre-majors convert to full majors?
- When do students leave for another program?

A population with no pre-major (Undecided, or a major without one) shows two cards, **Entered** and **Left for another major**.

Each timing view separates Always UNM and Transfer students where the data allow it. Transfer origin is assigned from the student's earliest available Academic Studies **Student Population** label; it is not inferred from credits. Credit figures in these cards come from class-list-derived UNM credit histories. A separate entry-card eligibility rule excludes students at the data-start boundary or whose first selected-unit record occurs after more than 30 class-list-derived attempted UNM credits. That 30-credit rule does not label a student as Transfer.

**Courses in the Term Before Students Left** lists what departing students were taking in the last term on the old major. A switch reaches Banner the term after the student actually moves, so this is the term whose coursework was in progress while they were deciding, not the term the change appeared.

Every course is shown twice: how often it turned up in those final terms, and how often it turns up in a normal term for this group. If the two numbers are close, the course is just part of what everyone here takes. A course only stands out when the first is well above the second.

> **Example.** A course taken by 15% of departing students in their final term, against 10% in a typical term, is 1.5× — common, but not concentrated. One at 4% against 0.5% is 8×: rarer overall, yet eight times more likely right before a switch. The biggest numbers are usually just the required courses; the interesting rows are often further down the list.

The two percentages are not out of the same thing, which matters if you are checking the arithmetic:

- **In their last term** is out of departing students — specifically the ones with coursework on record for that term, which the line above the table reports.
- **In a typical term** is out of *terms*, not students. It counts every enrolled term belonging to anyone in the population, those who left and those who stayed, minus the terms around a switch. A student enrolled eight terms contributes eight of them.

This section is descriptive and uncontrolled. A high ratio does not mean the course caused anyone to leave. Students already leaning toward another field enroll differently, so the decision can be producing the schedule rather than the reverse, and switches cluster early in a career without the comparison adjusting for that — which pushes lower-division courses above 1.0 for reasons unrelated to switching. Small departure counts move the ratio a long way on one or two students.

The tables near the bottom provide reference detail:

- **Movement Detail** is student-level timing context for the displayed movement categories.
- **Change Events** is the underlying event table: each row is a term-to-term program change.
- **Common Pathways** aggregates from-major to to-major switches. Median completed and attempted UNM credits are derived from class-list credit histories through the term before the change posted.

## Methodology

The docs site holds the full reference; there is no separate in-app Methodology
tab. The blue explanation boxes and the records embedded in this guide use the
same versioned source. Read [Definition Records](definitions) for populations,
units, numerators, denominators, time windows, exclusions, and known issues.
Run-specific coverage and scope notes remain in the app beside the results.

## Technical traceability

These are the main code paths:

| Pathways concept | Primary code |
|---|---|
| Population definition, outcomes, entry status, and `relevant_until` | `R/branches/population.R`: `build_population()` |
| Shared population-window filters | `R/branches/pathways.R`: `apply_pathways_population_window()`, `filter_pathways_analysis_population()` |
| Roadblocks | `R/cones/stopout.R`: `get_stopout()`, `classify_outcomes()`, `compute_stopout_for_group()` |
| Course Timing | `R/cones/pathway.R`: `get_course_timing()` |
| Course Pairs | `R/cones/course-pairs.R`: `get_course_pairs()` |
| Course to Major table | `R/cones/gen-ed-conversion.R`: `get_course_major_associations()` |
| Courses Before Major Entry heatmaps | `R/cones/entry-heatmap.R`: `get_entry_heatmap()` |
| Semester by Semester After Entering | `R/cones/major-tenure.R`: `get_major_tenure()` |
| Major Changes | `R/branches/major-change-detection.R`: `detect_major_changes()` plus display assembly in `R/modules/pathways.R` |
| Courses in the Term Before Students Left | `R/cones/major-changes.R`: `get_pre_change_courses()` |
| Credit positions used in timing/change cards | `R/branches/credit-timeline.R`: `build_credit_timeline()`; the running credit totals on `cedar_student_terms`, built from class-list history |

Two rules explain many surprising Pathways numbers:

- **Population membership is not lifetime enrollment.** For non-ongoing students, `relevant_until` prevents courses after a student leaves the selected unit from being attributed back to that unit.
- **Credit positions avoid frozen Banner cumulative fields.** Pathways uses class-list-derived credit histories where possible and reports/excludes students whose earlier UNM record is not visible enough to support a timing claim.

---

## Interpreting Major Changes

Program records are term snapshots. CEDAR compares a student's primary program from one term to the next. Moving from a pre-major to the full major in the same program is treated as staying in that program for switch counts; switching to a different pre-major or major is counted as movement.

Timing is based on observed terms:

- **Terms** count regular academic terms between two observed records. Summer is generally skipped unless a specific analysis says otherwise.
- **Always UNM** means the earliest available Academic Studies `student_population` label used by this analysis does not contain “transfer.”
- **Transfer** means that earliest available `student_population` label contains “transfer.” No credit threshold is used for this origin label.
- **Completed UNM credits** are derived from class-list rows with credit-earning outcomes.
- **Attempted UNM credits** are derived from registered class-list rows and accumulated term by term on `cedar_student_terms`. They are not the pull-stamped Academic Studies `Institution Credits Attempted` value.

Because CEDAR does not always have a formal Banner matriculation term in the student-course data, students already present at the left edge of the available data can have uncertain starts. Those students remain visible in reference tables where appropriate, but they are excluded from timing cards that would otherwise imply a precision the data do not support.

---

## Related Analyses

- [Dept Dashboard](dept-dashboard) — current-term course activity for a department
- [Course Dynamics](course-reports) — course-level enrollment history, flows, outcomes, and retention
- [Dept Trends](department-reports) — multi-year program and instructional trends
