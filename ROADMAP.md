# CEDAR Roadmap

What CEDAR should do next: strategy, new functionality and significant
upgrades. Defects, enhancements and upkeep of what exists are in
[`ISSUES.md`](ISSUES.md): if someone could write "done when…" against existing
code today, it is an issue; if it needs design or a decision about something
new, it is here. An item gets an E or F entry there when work on it starts.

One item is a checkbox, a short name, and a sentence or two: what a reader
gains, what has been decided, what it waits on. **A shipped item is deleted**,
and a part-shipped one keeps only what is left; what was built is in the code,
the changelog and git. New ideas go in the [Inbox](#inbox).

---

## Strategy

CEDAR's promise is not that every number is simple; it is that every number
is explainable. It should keep moving toward:

- **Trustworthy numbers:** scope, counting rules and caveats beside the table
  or plot, the arithmetic one click away.
- **Attention over reporting:** answer "where should I look?", not only what a
  reader already knew to ask.
- **Reusable analysis:** measure tables a new cone filters and joins.
- **Installable structure:** an adopter edits `institution/<id>/`, never code.
- **Focused surfaces:** the Shiny app is the product; RStudio analysis uses the
  same tables and functions.

Supported surfaces: College; Dept Dashboard, Dept Trends (Departments); Course
Dynamics, Course Pairs, Drops, Open Seats, Waitlists, Projections, Low
Enrollment, Cancellations (Courses); Student Pathways, Degree Explorer
(Pathways); Enrollment, Headcount, Gen Ed, DFW Rates, Repeated Courses, Course
Formats, Retention, Graduation, Holds (Bird's Eye); Data & Usage, Catalog
Issues, Changelog (Admin). Retention across courses is built but hidden.

---

## Now

1. **Projection adjustments:** the open items under [Section-needs
   projections](#section-needs-projections), the pilot first.
2. **Degree maps:** the open items under [Degree Explorer](#degree-explorer-and-curriculum-informed-demand).

**Decisions waiting on a person**

- [ ] **Three renumberings** still proposed in
  `institution/unm/course_code_history.csv`: MAS 263, NURS 219, APMS 118. They
  wait on the 2018-2019 catalog ([D1](ISSUES.md)).
- [ ] **Programs and subjects still proposed,** largest first (Admin > Data &
  Usage > Mappings, `scripts/mapping-review.R`).
- [ ] **FYEX 1110 topics** (`topic_titles.csv`): is *Starts Here* the same
  seminar as *Success Starts Here*, and are *Fndmntl / Found. / Foundatnl Math
  Transition* one seminar?
- [ ] **Pre-major names** in `programs.csv` that read oddly where a pre-major is
  shown (FFDA is "FDMA", FFDM is "IFDM"). No count depends on them.

---

## Section-needs projections

Contract: [enrollment-projections.md](docs/developers/enrollment-projections.md);
what was tried and rejected: [forecasting-lessons.md](docs/developers/forecasting-lessons.md).
A new candidate enters only as a challenger scored rolling against the spine.
Waitlists are not an input until two years of them are retained.

- [ ] **Pilot with chairs and associate deans:** the table and its explanations.
- [ ] **Structural Fall model.** Split continuing students from the incoming
  class. Waits on admissions, acceptance and orientation snapshots CEDAR does
  not archive.
- [ ] **Scenario extensions:** several populations at once, a rate for each,
  and a population's share of a course over time.
- [ ] **December revision.** Re-read the Fall deltas with posted grades, for
  add and cancel decisions.
- [ ] **Revise Spring by pace:** registrations against the same week a year
  earlier. Waits on a year of registration snapshots.
- [ ] **Project against the submitted draft:** "with these seats, expect this",
  since most aftcast error moves with the seats. Needs the submission date
  marked in the snapshots.
- [ ] **Review `projection_sequences.csv` yearly** against each bundle's
  `adjusted_feeder_lifts`: a listed predecessor should be its successor's top
  feeder, and a high-lift feeder with a stable carry-through is a candidate.
- [ ] **Record policy changes** (placement cutoffs, redesigned sequences) under
  `institution/<id>/` as labelled adjustments, scored afterwards.
- [ ] **Carry a waitlist forward and measure the pressure bump.** Waits on two
  years of retained waitlists.
- [ ] **One course-history spine** shared by projections and low-enrollment
  alerts.

## Attention dashboards

Each opens with a few ranked signals and links to the evidence, for its
audience: chairs, what needs attention now; associate deans, what is changing
unusually; the provost, patterns across colleges.

- [ ] **UNM overview** (College page, All colleges). The colleges side by side
  in one chart, each against its own usual; near full by college exists.
  Decided: figures only, no written points of interest for now, and no row of
  stat cards. One college's own page sets no college beside another.
- [ ] **College page: three more lines,** each read from its own page's
  counting: Holds (students), no open seats and sections running small
  (courses). Decided: the term section stays on the main and online campuses,
  with no Campus box for now; Downstream Concerns is not brought back, since
  Projections answers its question.
- [ ] **Worth a Look on Home,** for the provost: each item a sentence and a
  link. The ranked list exists on College and the Dept Dashboard. Later: a
  roll-up by department, and the return watch as another screen.
- [ ] **DFW Rates: a course row opens Course Dynamics.** Decided: graduate rates
  wait on how PR (thesis in progress) is read; upper division stays on the
  department pages.
- [ ] **Gen Ed's DFW table from the DFW course board**
  (`get_dfw_course_board()` with a Gen Ed scope), so a course does not read two
  DFW rates on two pages; it also gains trends and swings.
- [ ] **A trend verdict on Course Dynamics' passing by term,** one term type at
  a time with `compute_rate_trend()`, as a column of the table behind the chart.
- [ ] **Choose which other pages get a dashboard:** likely Enrollment Trends,
  Headcount Trends and Gen Ed.

## Retention signals while there is time to act

The measure is pace against the same day a year earlier, always aggregate.
Settled on first-year courses: the return gap every course shows is mostly who
takes it, not a lift the course adds; the question worth a page is who does not
pass, which is the return watch.

- [ ] **Return watch** on the Dept Dashboard and at the top of Retention:
  continuing students not yet registered, by classification, standing and
  warning sign. The `return-*` snapshots are being kept; exact from Fall 2027.
- [ ] **Probation as a warning sign,** once `academic_standing`'s Banner values
  are mapped to a standing group in an institution file.
- [ ] **Roadblocks on the Dept Dashboard,** ranked by Impact (`get_stopout()`).
- [ ] **Unhide Retention across courses** once it sets each course against its
  department and college.
- [ ] **Coming Back: the classification scope Against Non-Takers has,** so its
  cohorts can leave concurrent-enrollment students out ([E6](ISSUES.md)).
- [ ] **Near-completers and stalled pre-majors** as outreach counts.
- [ ] **Holds: settle the codes.** Take the codes whose students registered with
  the hold in force to their offices, and fill the blanks in `hold_codes.csv`
  ([data-model.md](docs/developers/data-model.md#6-cedar_holds-student-holds)).
- [ ] **Holds: Spring 2024 and Fall 2024.** They have no opening day until the
  Fall 2024 and Spring 2025 class lists are pulled again with status dates
  ([E1](ISSUES.md)).
- [ ] **Holds: a view of now.** Students not yet registered for the next term,
  by what stands in their way today, from the daily pull.
- [ ] **Holds: who has them.** Each group's share with a hold that stops
  registering on the opening day, and its return rate with and without one:
  first term or later, full or part time, Pell, first generation, race and
  ethnicity. Read each difference with its comparison group.
- [ ] **Holds: the same students again.** Of those held on one opening day who
  came back, how many were held again on the next.
- [ ] **Holds: those who left with a hold still on.** How many came back later
  and how many still have it, by credits earned and office, for re-enrollment
  outreach. Counts only, never a list of students.

## Degree Explorer and curriculum-informed demand

Rules: [degree-explorer-rules.md](docs/developers/degree-explorer-rules.md);
contracts: [degree-requirements.md](docs/developers/degree-requirements.md),
[catalog-scanning.md](docs/developers/catalog-scanning.md),
[catalog-normalization.md](docs/developers/catalog-normalization.md).

- [ ] **Course pressure on the board:** the shared courses' first-day fill, DFW
  gap and retake timing on their tiles, from
  `scripts/population-course-pressure.R`, with a compact card.
- [ ] **Electives at the bottom right** (user). Every elective card goes below
  the program's required courses, so those sit together. Revises the four-band
  rule in degree-explorer-rules.md.
- [ ] **Two-part sequences in consecutive semesters** (user), starting in fall
  where they can, on one row. The sequence is authored beside `row_group`,
  never inferred from numbers; an audit lists number-adjacent pairs to confirm.
- [ ] **Humanities Gen Ed before STEM Gen Ed** (user), unless a program needs it
  sooner: a default order a program can override. Math and writing stay in the
  first year; one science Gen Ed is placed by the end of the second.
- [ ] **Minors:** a picker on the map, minors in the top band, with authored
  overlap rules. Pilot: English, Spanish, History and others. The Chemistry
  minor's reading is on file.
- [ ] **What a major's students take for a Gen Ed card** (user): the card lists
  the area's courses its majors most often take, with a small-cell minimum,
  saying that transfer and AP credit are not seen and that common is not the
  same as right. Then the English routes: ENGL 1120 a University requirement,
  ENGL 1110 preparation ([D16](ISSUES.md)).
- [ ] **Elective guidance:** reviewed suggestions for a major, kept apart from
  catalog rules.
- [ ] **Sign-off on Catalog Issues.** Decided: it means the reading matches the
  catalog as written, and statuses are set by editing the status file, not in
  the app. Until it is built every compiled map is a draft. A sign-off should
  show without a restart.
- [ ] **Readings for the hand-made boards.** English has no board and waits on
  which path it follows.
- [ ] **More programs** with different entry rules, electives and
  concentrations; reconcile source conflicts and equivalences.
- [ ] **AI automation** behind the same proposal and review boundary, evaluated
  on the four-program pilot first.
- [ ] **Routes and constraints:** selectable elective and science routes, all
  course restrictions, admission milestones, when courses are offered.
- [ ] **Advising-reviewed audit:** alternatives, transfer, grades, minor,
  residence and college constraints, without silently adding credits or
  certifying completion.
- [ ] **Catalog year and transfer evidence** before evaluating a major switch.
- [ ] **Observed term portfolios,** without inventing an order among courses
  taken together.
- [ ] **A requirement-informed demand challenger,** scored through the
  projections' rolling contract.
- [ ] **Cards for a map's key figures in place of prose** (user). Open: which
  figures lead, and what prose stays.
- [ ] **Make the credit-level need clear** (user): say where the reader plans
  those semesters that a degree needs upper-division or 400-level credits. Some
  elective cards say Upper level now. Open: which needs, and where.
- [ ] **Five-year and six-year maps** (user; later). Generating a slower
  schedule from the same requirements avoids keeping more maps by hand.

## Finding your way

- [ ] **Every course code and department opens its page:** Course Dynamics for a
  course, Dept Trends for a department, from any table. Few tables do now.
- [ ] **Three more Home questions,** to fill four rows: Dept Dashboard, College
  and Course Formats (`config/home_questions.yml`).

## Platform

- [ ] **mrgather reads CEDAR's report list** instead of keeping its own
  ([U12](ISSUES.md)).
- [ ] **Code history by unit.** On Mappings, each unit's program codes and
  subjects with when each was in use. Dept Trends' program filter follows a
  confirmed program rename (LIBA to LAIS), as Pathways does, naming the earlier
  codes it added.
- [ ] **Courses Taken for any major, Undecided included,** on Pathways for the
  majors its picker offers, with no picker of its own. The cone reads any major
  code already.
- [ ] **The mapping assistant proposes ADCW for a branch-only code.** Decided:
  the branch unit that teaches it (for a new subject, the unit of the subject it
  renumbers) where one exists, otherwise ADCW; rows stay `proposed`. Review
  after each term's first pull, largest first, stopping under about 50
  student-terms a term.
- [ ] **A realistic demo population** in `dev/`, never in the test fixtures:
  every declared person has a course history and graduates finish one
  ([synthetic-institution.md](docs/developers/synthetic-institution.md#what-is-adapted)).
- [ ] **Operational monitoring:** Shiny errors, usage, refresh outcomes and
  cold-cache time after release.
- [ ] **Standard CSV export** across reader-facing tables, one shared helper.
- [ ] **A topic filter for all of Course Dynamics.** Needs a section or topic
  grain on `cedar_course_terms` and `cedar_attempts`.
- [ ] **One test for a topics course.** Move Low Enrollment, the Dept Dashboard
  and planning history from the title label (`is_topics_course()`) to the
  data's (`course_has_topics()`).
- [ ] **ADR-001's open questions:** full extracts or a changes-only log for the
  pulls, and which `cedar_student_terms` measures need a home-campus variant
  ([open questions](docs/developers/architecture-decisions.md#open-questions)).

## Later

- [ ] **Demographics** by race, ethnicity and gender on chair-facing pages, with
  small-cell suppression.
- [ ] **Named-instructor DFW,** if policy supports showing it. Give the gated
  views (Course Dynamics, Gen Ed) one shared test against chance.
- [ ] **Faculty counts,** if HR data returns: a table built fresh from the new
  report.
- [ ] **Low-enrollment exception workflow** for dean and chair decisions.

### Established analytical methods

Possibilities to evaluate, not claims CEDAR implements them. Each would show
its population, assumptions, uncertainty and limits.

- [ ] **Growth vs worsening outcomes:** proportion charts for drop and DFW rates
  that account for the denominator ([NIST](https://www.itl.nist.gov/div898/handbook/pmc/section3/pmc332.htm)).
- [ ] **Gateway and sequence comparisons:** eligibility and outcome windows
  defined first; balance is not causality ([WWC](https://ies.ed.gov/ncee/wwc/Docs/ReferenceResources/WWC-Baseline-Brief-v6_508.pdf)).
- [ ] **Departure, switching, graduation and return** as competing risks,
  censored at the observation edge ([survival](https://cran.r-project.org/web/packages/survival/vignettes/compete.pdf)).
- [ ] **Structural curricular bottlenecks** from a versioned prerequisite graph
  and observed course-taking ([Curricular Analytics](https://arxiv.org/abs/1811.09676)).
- [ ] **Section-planning decisions** judged on seats short and in excess as well
  as forecast error ([FPP3](https://otexts.com/fpp3/tscv.html)).
- [ ] **Early momentum indicators:** credits, completion ratios and first-year
  gateway completion ([PDP](https://studentclearinghouse.org/academy/courses/postsecondary-data-partnership-an-introduction/lessons/the-postsecondary-data-partnership-metrics/)).
- [ ] **Interpretation safeguards:** exploratory flags apart from confirmed
  findings, multiple comparisons, and course-based retention distinct from
  [IPEDS](https://nces.ed.gov/statprog/2002/std5_1.asp) cohorts ([AIR principles](https://www.airweb.org/resources/publications/statement-of-ethical-principles/principles)).

---

## Inbox

Ideas with no theme or order yet. Triage moves an item into a theme above, into
`ISSUES.md` if it fixes something that exists, or deletes it.

**Retention and return**

- [ ] **Show who is behind, not the middle student.** The share of each entering
  class below the four-year credit line before each term, or the lower quarter
  beside the middle: the median sits on 15 credits a term for every class.
- [ ] **A course's entering students, years on.** Return a year later,
  second-year GPA and graduation in four years, against similar students of the
  same class. Against Non-Takers reads one semester ahead, so it cannot say
  whether a course raises graduation.
- [ ] **More entering populations:** transfer students by standing at entry, and
  a table per class of who is counted and who is not.
- [ ] **Return rate by how students started** (first-time, transfer, not on
  record). Open: show each on Retention's overall section, or leave it to the
  entering-class sections.
- [ ] **Academic recovery.** Among students who entered a term below a 2.0,
  which courses go with being back above it a term later, against similar
  students who did not take them.
- [ ] **Retained early, then slower.** Open on the pace section: the first
  class has no readable credits, credit from elsewhere is not counted, and
  completed against attempted credits.
- [ ] **A summer page?** Open: what it would answer that Graduation, Retention
  and DFW Rates do not, and for whom.

**Graduation**

- [ ] **What a student at 120 credits has not yet taken,** for those whose whole
  record is here. Few students and about half of programs can be read,
  and whether a course counts is the degree audit's to say,
  which CEDAR does not hold.
- [ ] **What a leaver's credits could still be good for:** another credential,
  such as an associate degree. Needs that credential's rules and transfer
  coursework, which the data does not hold.
- [ ] **What a far-along student's major still required:** choices and elective
  space. Decided: "tried here, never passed" leads, since "no attempt" cannot be
  read as "still required".
- [ ] **Requirement files for every major, approved in rounds** (scan, extract,
  review, sign off), pilot samples first, and what the page shows for a program
  not signed off.
- [ ] **Past 160 attempted credits:** students' majors and colleges, and placing
  those whose record began before the class lists.
- [ ] **A year later, fall by fall.** Not drawn yet: early falls hold mostly
  recent arrivals, so a line would improve as records fill in. Waits on three
  falls in a row that place nearly all far-along students, or each term's
  credit totals as of that term.
- [ ] **Transfer students as their own population:** the split by credits
  brought on the leavers views, spring classes, and degrees within two, three
  and four years. What is missing for them needs articulation records, a data
  request.

**Courses and departments**

- [ ] **Placement scores in the admissions table** (data requested). Without
  them a placed course cannot be compared like for like; with them, compare
  students just either side of the cut.
- [ ] **Prepared for It matched as Against Non-Takers is:** the same cells and
  the same check of the matching ([U10](ISSUES.md)).
- [ ] **More intended sequels** in `course_sequels.csv`, then read by
  projections and degree maps, with rules for when to ignore them. It stays
  apart from `projection_sequences.csv` so an edit rebuilds no bundle.
- [ ] **Repeated Courses:** perhaps a switch to a department's own majors.
- [ ] **Low Enrollment: a list of its own for courses that are small by design**
  (user). Internships, practica, clinical courses and capstones that meet as a
  class are listed today; 107 such codes were found on 2027-01-01 (title words,
  a median class of five or fewer). Open: leave them out or mark them, and a
  screen that proposes newly arranged codes for `excluded_courses.csv`.
  A code that shares its classes with a listed one is a candidate: BIOL 502
  beside BIOL 402 is 12 of the classes listed for Spring 2027.
- [ ] **Dept Dashboard: retention and graduation more prominent** (user). Open:
  which figures, and where they sit beside enrollment and credit hours.

**Data**

- [ ] **A student's arrival, stored on the student-term table,** so students who
  arrived before `cedar_min_term` keep their group in Coming Back.
- [ ] **The term in session, read from the calendar** (`cedar_terms$start_date`)
  instead of edited by hand each term, with the refresh's term range; the
  setting stays as an override. Many readers, so its own change.
- [ ] **Reassess field reliability.** State each field's verdict with its
  measurement, measure again on two current pulls, and test the
  departed-student exception on a second pull
  ([field-reliability.md](docs/developers/field-reliability.md)).
