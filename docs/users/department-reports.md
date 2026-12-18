---
title: Dept Trends
parent: User Guide
nav_order: 2
---

# Dept Trends
{: .fs-9 }

**Multi-year historical analysis of a department's programs, students, and instructional output**
{: .fs-6 .fw-300 }

---

Dept Trends is the longer-term department report. Unlike the [Dept Dashboard](dept-dashboard) — which auto-loads and focuses on current-term course activity — Dept Trends assembles historical views from versioned tab caches. Standard department and campus scopes are prepared after production data refreshes; an uncommon scope computes once on demand and is then cached. The cache stores ready-to-render charts, and a change to the app's visual palette creates a distinct cache entry for that styling.

Select a department (and optionally a campus) and the report assembles automatically. The strip under the filters lists the codes behind the department, each program with its name: course subject codes, program codes, accelerated online (X-prefix) codes, and pre-major codes. A code that applies only in one college or at one course level says so. They are the rows the institution mapping files assign it; Admin > Data & Usage > Mappings explains each, and the same block appears on the Dept Dashboard and Headcount.

---

## Headcount

{% include definition-summary.html id="program-headcount" %}

Trend charts showing how many students have been enrolled in the department's programs over time, drawn from declared program records rather than course enrollment. Broken out by:

- Undergraduate majors
- Undergraduate minors
- Graduate majors
- Graduate minors

{: .note }
These are counts for each observed program term, not just counts of new entrants.
For course registrations, see [Enrollment](enrollment-tab); the dashboard's
headline headcounts also use program records.

---

## Course Demand

Section-level enrollment analysis across all terms in the data:

- **Highest total enrollment** — courses ranked by total students enrolled over time
- **Highest mean enrollment** — courses ranked by average section size
- **Mean enrollment distribution** — histogram of typical section sizes across the department's offerings

Useful for understanding which courses carry the most instructional load and where section sizes cluster.

---

## Demographics

How the mix of new entrants has shifted over time for declared majors and pre-majors in this department. Students are counted once — at their first term in the program. Categories include First-Time Freshman, Transfer, Continuing, and others drawn from Banner classification codes.

Useful for seeing whether the mix of students entering a program is changing — more transfer students, fewer freshmen entering pre-major, and so on.

---

## Graduation

Degrees awarded by programs in the department over time:

- **By major** — trend lines for each degree program
- **By program stacked** — combined view showing the relative contribution of each program to total degree output

Degree production often lags behind enrollment changes by several years, so this view is best read alongside headcount, entry mix, and curriculum context.

### Far along with no degree

Under the degree charts, the department's undergraduate majors who are far
along and have no degree, in the three groups
[Graduation](graduation) follows: **Close to a Degree** (90 to 119 earned
credits), **Has the Credits** (120 earned credits or more) and **Past the Aid
Limit** (160 attempted credits or more, whatever they earned). A student
counts under their primary major in the term counted, on every home campus;
the Campus box does not apply here.

- **The Three Groups.** How many of the department's majors were enrolled in
  each group, term by term, a line a group, with each line's latest count
  beside the chart and a dotted line for the majors who are in one of the
  groups and cannot be placed in one (their record began before the class
  lists and already holds 90 earned credits). Term type switches between
  falls and springs. A small department has few students in a group, so a
  line may move by a handful of students.
- **Courses Not Yet Passed.** The department's own courses its majors in the
  groups have tried and not passed.
- **Leaving Without a Degree.** The majors in the three groups who left, term
  by term and by major, set against the majors who finished. Its counts add up
  to the table above. It also shows what majors who reached 90 credits and
  went on to a degree still passed here, and what happened to every major who
  reached 120 credits with no degree.
- **The Courses Their Programs Require.** Choose one of the department's
  degree plans to see each course it names. One bar per course: of the majors
  who left and took it here, the share who failed it and never passed (darker)
  and who failed it and passed later. Under it, a bar for the program's majors
  who finished: of those who took it here, the share who failed it at least
  once on the way. A course both often fail is hard for everyone; one the
  majors who left failed far more often stands apart. Every bar shows its
  share and its number of students, and the courses most often failed and
  never passed come first. Majors with no attempt here are left out of the
  bars and counted in the table under the chart: the course may have been met
  by transfer or test credit, or before the class lists begin in 2019. The
  plan is the current catalog's, and its choices, elective space, general
  education and the math and English starting courses are not read. A plan
  with fewer than 10 such majors is not listed, and a course fewer than 10 of
  them took here has no share and is not drawn.

---

## Credit Hours

{% include definition-summary.html id="credit-hours" %}

The credit-hour tab includes:

- **At census and end of term**: the department's SCH at census (solid line) and still registered at the end of term (dashed). The gap between the lines is the credits of students who withdrew after census. Every other chart on the tab counts at census.
- **By level and subject code** — SCH per term split by course level (lower 100–299, upper 300–499, graduate 500+) and by subject code prefix. Departments that teach under multiple subject codes (e.g., BIOL and BIOC) appear in separate facets.
- **By subject code combined** — same data collapsed across levels, showing total SCH per subject code as a stacked bar over time.
- **By major (home vs. outside)** — whose students are taking these courses? Home majors are students whose Banner major code matches the department's programs; outside majors are everyone else — other programs, pre-majors, undeclared students. Shown separately for lower and upper division.

The methodology note at the top of the tab explains exactly what is and isn't counted.

---

## Courses Taken

The inverse of the Credit Hours tab's Students Served charts. Those ask whose
majors fill this department's seats; this tab asks which units teach the
courses this department's majors sit in.

A member is a student enrolled in a term, counted once that term, whose
primary major belongs to the department, pre-majors included. Each member's class-list registrations that
term (registered at the pull, or withdrawn late, which held a seat past
census) are split by the unit that taught the course, as the mapping files
decide it. Shares are within the term and teaching campus, over every member
registration there. A subject no mapping row has decided appears as its own
"No unit decided" row rather than being given a unit.

The tab reads from the top:

- **Own-unit share over time** — a line per teaching campus: of the majors'
  registrations each term, the share in the department's own courses. The
  table under the chart gives the students and registrations behind each
  point. A shaded term is in progress.
- **Teaching units, latest term** — one bar chart per teaching campus, headed
  by that campus's majors and registrations: the department's own courses
  first, then the eight outside units that taught the most of the majors'
  registrations, then every other unit as one grey bar. The table under the
  charts lists every unit, with students, registrations and share.
- **Teaching colleges over time** — one stacked bar per term, split by the
  college of the teaching unit, one chart per teaching campus.
- **Top outside courses over time** — the courses outside the department
  that the most of its majors sit in, term by term: a grid of the fifteen
  most taken per teaching campus, and a table of every outside course with
  ten or more of the majors in a term.
- **Every course these majors take** — the full list, the department's own
  courses included, with each course's title, the department that teaches
  it, its level, its Gen Ed area, and the degree plan that names it as
  required, where a plan has been compiled for these majors (a draft until
  reviewed). A column per term gives the majors in
  the course; Share is those majors over the campus's majors in the terms
  shown. Three controls narrow the list: who teaches the course, its level,
  and Gen Ed or not.

A teaching unit or college that taught fewer than ten of the majors in a term
is not shown on its own: it is pooled with the others like it, as one table
row or one grey segment. Most colleges teach a department's majors a course
or two, and listing each would hide the few that carry the load. A campus
with fewer than ten of the majors in a term has no point on the line that
term and no chart; its counts are in the tables.

**Term types** chooses the terms the two over-time charts and the table under
the first one show. It opens on Fall and Spring. Summer is a tick away, and
off to begin with: few majors enrol in summer and they take a different mix
of courses, so a summer point between a spring and a fall reads as a change
when nothing about the department changed.

Where a department has more than one program, a Program picker narrows the
majors to one of them.

The tab computes when you open it and is not cached; it follows the page's
campus scope.

---

## DFW

Nonpassing course outcomes under CEDAR's shared DFW definition, with instructor-level comparison. This section is **password protected** — contact your CEDAR administrator for access.

DFW data is intentionally not public within the app because it involves identifiable information about specific instructors. The data is intended to help departments understand patterns at the course and program level and to support instructors — not to evaluate individuals punitively.

---

## Common questions

**Why is my department missing from the list?**
The dropdown shows departments with course data in CEDAR. If your department is missing, it may use a different Banner code than expected, or may not have section data in the current dataset.

**Why don't the credit hour numbers match what IR reports?**
They should. CEDAR counts attempted credit hours at census, as UNM's official enrollment report does: every enrollment still registered, plus every student who withdrew after census, whatever grade they receive. For Chemistry, Fall 2022–2026, the two agree to within 0.2%. Remaining differences come from scope: the official report covers every location of the Albuquerque campus, so compare it with Albuquerque and online (EA) together. A figure that counts only earned credits, or only students still enrolled at the end of term, will be lower. The end-of-term count is the dashed line on the first Credit Hours chart. The Credit Hours tab explains the exact methodology.

**Why does the newest term look different on the charts?**
A term that has not finished is shown as soon as it has registrations, shaded and labeled *In progress*. The data scope bar under the filters names each such term with the date of its data pull, and the last term with grades posted; open it for what that means. Its enrollment, headcount, and credit hours are current registration and will change until the term closes. DFW and other grade-based measures stop at the last term with grades posted.

**Can I compare two departments side by side?**
Not currently — generate profiles separately for each department. Cross-department comparison is on the roadmap.
