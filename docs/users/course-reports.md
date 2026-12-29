---
title: Course Dynamics
parent: User Guide
nav_order: 15
---

# Course Dynamics
{: .fs-9 }

**Enrollment patterns, student flows, and grade distributions for a specific course**
{: .fs-6 .fw-300 }

---

Course Dynamics is a one-course workspace: enrollment history, who takes the course, where students come from, grade outcomes, and what later enrollment looks like. It lives under **Course Dynamics** in the top navigation.

Select a course using the search box (type a subject code or course number to filter), choose your campus, and click **Analyze Course**.

---

## Overview

The first tab: how many students the course draws each term, how many it loses to drops, and how many sections it runs. The **Term type** control at the top applies to every chart and to the data behind them.

{% include definition-summary.html id="first-day-enrollment" %}
{% include definition-summary.html id="census-enrollment" %}
{% include definition-summary.html id="registered" %}

- **Latest-Term Snapshot** — one compact table per campus: the latest available term in the selected term type beside the same term in the three years before it, so each measure reads across as its own history. Rows are grouped as *Enrollment* (first day, census, final), *Churn* (early drops, late drops, waitlisted), and *Sections* (active sections, average size). The latest term is bold on a tinted column; a term still in progress says so, and the measures that keep moving until it ends read *so far*. A dash marks a value that cannot be shown, such as a first day before status dates were recorded.
  - For a crosslisted term, the latest column splits into **All** and each code's own count (for example, All 11 · MATH 375 6 · CS 375 7 early drops), selected code first. Hover an earlier year to see its split. Section rows are not split, because a shared section is one room.
  - A student who switches codes has a row under each — a drop under one, an enrollment under the other — so the code columns can add up to more than All. A note under the table names those students (for example, *2 moved from CS 375 to MATH 375 and 1 dropped both*).
- **Enrollment History** — three points in each term, one line each with campuses kept separate: **first day** (dotted), **census** (solid), and **final** (dashed). Crosslisted offerings combine the full course family once rather than showing only the selected department's listing; hovering a point gives the selected code's own count.
  - *First day* is reconstructed from the date on each class-list row: students still enrolled who registered by the first class day, plus anyone who dropped after it. It is blank for terms whose class list was exported without status dates, rather than shown as a partial count; re-pulling those terms' class lists fills it in.
  - *Final* is enrollment when the term ended. A shaded term is still in progress, so its final point is current registration.
  - First day minus census is mostly early drops after classes began, offset by late adds; census minus final is the late withdrawals.
- **Early and Late Drops** — early drops (no grade, never DFW) and late drops (withdrawals) each term, from the same crosslist-family series.
- **Active Sections** and **Average Section Size** — home sections each term, a crosslist family counted once, and students per section.
- **Grading Across Sections** — a row a term, a dot a section, placed at the section's DFW rate, with an upright mark at the course's rate that term. A dot is coloured only when it sits further from the course's rate than chance alone would put a section of its size; a larger dot is a larger section. The figure above the chart is how far a section's rate sits from the course's on average, beyond chance, for each term type, and whether the sections are spreading or consolidating. A term is drawn when the course ran three or more sections of ten or more graded students on a campus. Sections differ for reasons grades do not record (the time of day, how it was taught, which students chose it). A dot names no one. Who taught each section is behind the instructor password, the same one as the Passing tab's instructor results: enter it in the **Each section and who taught it** panel under the chart, and pointing at a dot names the instructor, while the panel lists every section drawn with its instructor. Its own table is folded under it.
- **Data behind the charts** — a brown bar under the enrollment charts; open it for the counts behind them, term by term: first day, census, final, drops and each term type's average, from class-list records. A dash marks a term whose first day cannot be reconstructed.

Useful for seeing whether course registrations are growing, declining, or stable. Every enrollment surface in Course Dynamics uses one shared crosslist-aware payload: registrations under active partner codes are combined and deduplicated per campus and term, one home section represents each crosslist group, and standalone sections of the selected course are added normally. A student who drops one listing and registers under its partner — common when students switch codes inside a shared section — counts once, as enrolled. Because standalone sections belong only to their own code, a course and its partner can show different totals: the partner's report counts only the sections the two share. Per-code counts appear only as explicitly labeled comparisons on Overview cards and in the history hover.

The report tabs appear once **Analyze Course** has finished; changing the course or campus hides them until the next run.

---

## Topics

Some course numbers carry many courses: FYEX 1110's seminars, a department's special-topics slot. Each section's title names its topic, and the **Topics** tab counts each topic separately so they can be compared within that one course number. The tab appears only for a course that offered two or more topics in the same term on a campus picked.

- **Topics by Term** — one line per topic and campus for the measure chosen: students at census, sections, fill, DFW or return the next fall or spring. On a rate, a grey line shows every topic together. Choose the term types and which topics to draw; the five with the most students are drawn first.
- **Topics Side by Side** — each topic pooled over its complete terms beside every topic together, one table per campus.
- **Topic by Term** — the topics drawn, term by term, with each term's total.
- **Titles Behind Each Topic** — every title the schedule printed and the topic it was counted under.

How the tab reads a title:

- A leading section label such as *Sem:* or *T:* is dropped, and case, punctuation and *&* against *and* are ignored, so *Sem: Success Starts Here* and *Success Starts Here* are one topic.
- A misspelling or a title cut short at the schedule's length limit is merged only when someone has reviewed it into the institution's topic-titles file; until then it is a topic of its own, and the last table shows it.
- Only students registered under this course number count. Students registered under a crosslisted partner code belong to that code's report, and fill is left blank for a crosslisted section, whose seats are shared.
- A term still in progress is shaded and counts current registration; DFW is read through the last graded term, and return once the next fall or spring is complete. A rate is shown only when enough students stand behind it (the minimum is a control on the page).

{: .warning }
A topic taught by one instructor in a term is that instructor's course, so its DFW and return rates are withheld without the instructor password, the same password as the Passing tab's instructor results. So is the next smallest topic in a term where exactly one topic was withheld, since the term's total would otherwise give the withheld rate back. Pooled rates then cover only the terms shown, and the table says so. Student, section and seat counts are never withheld, nor are the rates for every topic together.

---

## Section Plan

The published plan for this course in each term CEDAR has projected, read from
the same saved projection as **Courses → Projections → Plan**. One block per
projected term (a Fall and a Spring are both current) shows the sections to
schedule, the registrations they are sized for, each step that built the number
from last year's class list, the recent same-season evidence, and how close
past forecasts for the course came.

- Projections are made for **ABQ and EA together as one market**, so the campus
  filter at the top of the page does not apply to this tab, and branch campuses
  are never projected.
- Only monitored courses are projected. A course outside the monitored groups
  says so; a monitored course the pressure screen left out of a term shows the
  saved reason (for example, how many recent same-season terms reached 90% of
  scheduled capacity).
- Nothing is computed when the tab opens: every number is the saved
  projection's, built by the morning refresh. See
  [Enrollment Projections](enrollment-projections) for how to read the plan.

---

## Other Courses
{: #other-courses}

What do students take alongside this course, where do they come from before it,
and where do they go after? (This tab was called Course Flows.)

### Courses Taken Alongside
{: #courses-taken-alongside}

What else this course's students take the same term: all of them together,
then by major.

**All students.** A treemap of the 20 courses taken by the most students
alongside this one, each block grouped under the college that taught it, beside
the ten largest as bars. Read the treemap for the overall shape: which one or
two courses dominate, and whether they come from one college or many. Each
block is labelled with its share of students; its area understates that share,
because every student takes several courses, so the areas add up to more
students than there are. The bars give the exact shares, with the count and
the average a term.

**By major.** A course's students differ by major: pre-nursing students take
BIOL 2210 beside CHEM 1215, engineering students MATH 1512. So each of the five
largest majors gets a card of its own, and every other student is in **All
other majors**.

- Choose **Fall**, **Spring** or **Summer**: the view reads the course's last
  three terms of that type on each campus, up to the last term whose
  enrollment is complete.
- Each card names the major (a pre-major is its own card, as in *Nursing
  (pre-major)* beside *Nursing*), the program codes behind it, and how many
  students it holds, counted once a term. A student who took the course in two
  terms counts twice. A major needs 20 for its own card.
- Each bar is the share of that card's students who were registered in
  the course the same term on the same campus. Up to five courses are listed,
  each taken by at least five of the group. Every bar is on the same 0–100%
  scale, so cards can be compared side by side.
- The course's own lab (CHEM 1215L for CHEM 1215) is shown once, above the
  cards, and left out of the treemap and the cards: most students take it
  whatever their major.
- Waitlists, drops and courses on another campus are not counted. On a campus
  whose students take their other courses elsewhere, a card can list nothing.

### Harder Together
{: #harder-together}

Which courses taken the same term go with failing this one more often. For
each course taken alongside it, the section sets this course's DFW rate among
the students who took both against the rate expected from this course's
students of the same term and entering GPA who did not take the other one.
The comparison is within GPA bands, so a course that strong or struggling
students take does not look harder or easier for that reason alone.

- Only **continuing students** are read: a student needs a GPA from earlier
  terms. First-term students have none, and courses placed by test scores
  would top the list for who takes them rather than for the pairing.
- It reads every graded term of the chosen term type, not only the last
  three, because a pattern has to repeat: a course is listed as a
  **candidate** only when the gap is beyond chance, holds in at least three
  terms, and holds in most of the terms it can be read in. A course needs 30
  students taking both to be read at all.
- The course's own lab and the other half of a stretch course are left out.
- A candidate says the two go together, not that one causes the other. A heavy
  term, a program's sequence or a schedule can produce the same pattern. The
  **All students** bars mark each candidate "harder together".
- **Every course read** lists all the pairs, largest gap first, including the
  ones that are not candidates.
- Every course's pairs at once, on both sides and with first-term students
  read too, are **Courses > Course Pairs** ([guide](course-pairs)).

### Before and After

The flow diagrams show the most frequent ordered pairs —
courses students took in the term immediately before or after the selected
course.

Configurable settings:
- **Minimum students per term** — filters out low-frequency connections (default: 2)
- **Maximum courses to display** — limits the diagram to the most common connections for readability (default: 6)

Click **Update Flow Diagrams** after adjusting these settings.

{: .note }
Course flows work best for courses embedded in sequences. Isolated electives or highly variable topics courses may not show strong directional patterns.

**Reading flow diagrams:**
The diagram shows courses students took before (left) and after (right). The width of each connection represents how many students took that path. A strong flow from MATH 1215 into PHYS 1310, for instance, tells you something different about the de facto prerequisite structure than the catalog does.

Only registered class-list rows (RE/RS/RR) are used for both same-term and
before/after views; waitlists and drops are excluded. Every course result keeps
campus in its grouping, so a Main-campus schedule is not silently combined with
Online or branch-campus schedules.

---

## Rollcall

Who's taking this course? Rollcall shows the composition of students by classification (freshman, sophomore, junior, senior, graduate) and by declared major, broken out by term type (fall and spring shown separately) and across time.

- **By Student Classification** — fall and spring bar charts showing class-year distribution
- **By Major** — which programs send students to this course, and in what proportions
- **Classification Trends Over Time** — how the class-year mix has shifted, one term type at a time: it opens on the term type most of the course's students take it in, and **All terms** puts every term on one line
- **Major Trends Over Time** — how the program-of-origin mix has shifted, with the same choice of term type
- **Data Tables** — the underlying numbers for the above charts

Knowing that many students in an upper-division elective come from outside the home department can change how the course's curricular role is interpreted, especially for course design, prerequisites, and advising.

---

## Passing

How many of the course's students pass, term by term. The heavy line is the share who passed: a C or better, or a CR, unless you choose under **Which grades count as passing?** to count C− and the D grades too. The two lines under it are the rest of the term's students: those with a D, an F or another grade that does not pass, and those who withdrew late. The three add up to 100%, so the pass rate is 100% less the DFW rate on [DFW Rates](dfw-rates). The dashed line is students who dropped early; they get no grade and are not counted in the other three. The table behind the chart has the counts, the pass rate and the DFW rate.

The sections under it are about the students who did not pass.

{% include definition-summary.html id="dfw" %}

{: .warning }
Course-level results remain visible. Instructor-level results require a configured password due to their sensitivity; when the administrator has not configured one, those results remain disabled.

The Passing tab is intended to support conversations about course design and student support — not to evaluate individual instructors. Read a rate alongside section size, student composition, and course context.

### Instructors Term by Term

How far apart the course's instructors sit on its DFW rate, term by term, and whether that gap is more than chance. Use it to set and follow a goal of closing the gap.

- **The card** gives the gap beyond chance for the term type shown: about how far an instructor's DFW rate sits from the course's, once the difference chance alone gives classes of their sizes is taken out. Beneath it, on the same scale, is how far apart chance alone would put them. The card says whether most of the difference is more than chance, about half of it, or mostly chance.
- **The line chart** draws both term by term. The solid line is the gap beyond chance; the dashed line is chance alone. Where the solid line runs above the dashed one, the instructors differ by more than their class sizes explain, and closing the gap means bringing the solid line down. The two do not add point for point (chance and the real difference combine as squares), so the gap as measured is not the solid line plus the dashed one.
- **The dot chart** shows each term's instructors: a dot an instructor, at their students' DFW rate, larger for more students, coloured when it sits further from the course's rate than chance would put a class its size. About one instructor in twenty lands outside by chance.

An instructor's rate is every section of theirs that term together. A term is drawn when the course had three or more instructors with ten or more graded students each on a campus; students whose section has no instructor recorded are left out and counted. The tab's grade rule applies. Only one term type is shown at a time, opening on the one most of the course's students take it in. Grades are read through the last graded term.

A dot names no one. The names are behind the instructor password, in the **Each instructor drawn** panel under the charts: once it is entered, pointing at a dot names the instructor, and the panel lists every instructor's rate each term. Instructors differ for reasons the grades do not record (the times and formats they teach, which students chose them), so the gap is a question to look into, not a verdict on anyone.

---

## Downstream

The Downstream tab follows the course's students afterwards, one question a subtab, in the order a reader asks them: do they come back, do they do better than students who skipped the course, where do they go next, and did the course prepare them for it.

| Subtab | Asks | Compares |
|---|---|---|
| **Coming Back** | Did the students who passed the course come back more often than those who did not? | this course's students, by their result here |
| **Against Non-Takers** | Do students who take it come back and do well more often than similar students who don't? | takers against students who did not take it |
| **Next Courses** | How many went on to a later course, how did they do in it by their grade here, and did passing this course first help? | this course's students by their grade here; then the later course's students who passed this one first against those who had not |

The first two read the university as a whole (return, grades in other courses, GPA); the last two read one later course. The **What counts as failing?** choice in Coming Back's Settings applies there only; every other view counts pass and DFW by the standard rule.

Each subtab runs when you open it, on the defaults its **Settings** box describes. Change a setting there and click **Update Results**.

### At a Glance

Downstream opens on **At a Glance**: four cards about the semesters after the course, read top to bottom. The course's own DFW rate is on the Passing tab.

1. **Coming Back**: how often students who passed were enrolled one, two and three semesters later, against those who did not.
2. **Against Non-Takers**: how often its students were enrolled one, two and three semesters later against similar students who did not take it, and whether that is better, worse or about the same once chance is allowed for. Where the two groups' ACT scores differed by 0.10 standard deviations or more, the card lists each group's average; ACT is held out of the matching because only some students have a score on file. It needs admissions records; without them the card says so.
3. **Next Courses**: the three later courses taken by the most of this course's students, by count, each with how many of the students who could have taken it did within the window, and how many of them passed it.
4. **Did Passing It First Help?** (a section of Next Courses): the later course's DFW rate for students who passed this course first against those who did not, and what the two groups differed on before it (up to three things, the largest difference first, each group's value in its own column). It reads the later course Next Courses opens on.

Each card is a small figure with a caption saying what its bars measure, names the campus it reads (the one with the most students, so a number is never a blend of campuses), and opens the subtab behind it, where the same number comes with its change over time, its breakdowns and how far to trust it. Against Non-Takers covers the students its own page is set to, so its card names them instead: the classification, the home campus and the terms. Opening At a Glance runs the views it reads on their defaults, so its cards fill in one by one.

Under the cards, **By Classification** sets the course's students side by side by where each stood when their term in the course began: in a first term here, or a freshman, sophomore, junior or senior by credits earned. Each row says how many of the course's students the group is, with a bar for its share, then how often its students who passed came back the next semester, how often those who did not pass did, and the difference in points. It reads the same campus as the Coming Back card and counts students as that card does: those who passed or did not pass, in terms whose next semester is complete in our records. A group needs 10 students to be a row, and a rate needs 10; smaller groups are counted together in the last row. Coming Back > Group by Group has the same groups as a chart, two and three semesters on, and two other ways to group.

Once the Against Non-Takers card has its answer, the table gains three columns that make that card's comparison for every group at once: how often the group's students who took the course came back the next semester (**Took it**, out of how many), how often **similar students** of the same group who did not take it came back, and the difference in points, marked Better, Worse or About the same against what chance alone would produce. These columns have their own students, and the heading over them says which: students by home campus, in the terms Against Non-Takers is set to, everyone graded in the course or withdrawn late, less anyone with too few similar students to compare with. So the count beside Took it is not the row's Students. A group needs 30 such students for a rate; a group with fewer, or with none in those terms, shows dashes. Change Against Non-Takers' campus, terms or comparison and the columns follow. The card's own figures are the row of the classification it names, where that classification is a row by itself (the nursing levels, say, are one row together).

Every view is laid out in the same order, so a reader who has learned one can read the others:

1. **The answer**: the question, a lead sentence with the number, and its figure.
2. **Over Time**: the same rates term by term, one term type at a time, with a sentence saying whether each line is rising, falling or steady.
3. **The breakdowns**: by grade, by campus, by who is in each group, and by instructor behind the instructor-data password.
4. **Against Other Courses**, where the view has a benchmark.
5. **How Far to Trust It**: who was counted (collapsed), and how alike the compared groups were, in one table with a row per measured characteristic.

### Coming Back
{: #retention}

{% include definition-summary.html id="course-retention" %}

Summer terms are skipped when counting forward.

**Passed Against Did Not Pass** shows how often the course's students were enrolled one, two and three semesters later, by their result in the course; **Came back** chooses which. Each is enrollment in that fall or spring semester, whether or not in the ones between. Two and three semesters on read only the students whose later semester is complete in our records, so they cover fewer, earlier terms.

**Over Time, Against the Department, College and UNM** sets the course's line beside three others: every student registered in a course at the same level (lower-division, upper-division or graduate), on the same campus, in the course's department, in its college, and anywhere at UNM. Each of those lines includes the course's own students. The department is the unit CEDAR's mapping files credit the course to (its subject's unit, or where the files say so the unit of the section's college and level), the one most of the course's rows carry; the college is that unit's college. A line of facts under the heading names all three. A course a college teaches directly is credited to a college-wide unit rather than a department, and a yellow fold under the chart says so; one does too when the course's students are half or more of its department line's, because that line is then mostly the course itself.

Under Settings you can choose what counts as failing, how many semesters to track and the fewest students a row needs, and, behind the instructor-data password, break the results out by instructor.

### Against Non-Takers
{: #takers-vs-non-takers}

{% include definition-summary.html id="course-cohort-effect" %}

Coming Back follows the students who took the course. This view adds the
students who did not: for every enrolled student of a classification in a
term (first-semester freshmen, say), by home campus, it sets the course's
takers beside the students who never took it that term, on return the next
fall or spring, the DFW share of their next-term attempts and next-term GPA.
The split of the course's own students by grade is Coming Back's, and is
not repeated here.

The page opens on the course's takers whose home campus is among the
campuses chosen at the top of the page (every home campus when none of them
is): every term of the term type most of them took it in (every Fall, for a
course taken mostly in Fall), the classification most of them held, and the
course's own college and level. So a main-campus page asks about
main-campus students, even for a course most of whose takers are dual-credit
students on a branch campus.

**Settings** says what the page does and holds its settings in three groups,
each naming the sections it changes:

- **Which students** changes every section: the classification, the home
  campus and the terms. **Terms** offers every term of one type (Every Fall
  term) above the single terms, and opens on the type most of the course's
  students took it in. A fall's students and a spring's are different students,
  so read one term type at a time; choose single terms to read fewer.
- **Which non-takers count as similar** changes the sections that compare
  with similar students: every student who did not take the course, or only
  those in a Gen Ed course that term.
- **Which other courses it is set beside** changes Before Matching only: a
  college's courses at the levels ticked, or the Gen Ed courses these
  students take most, and the students a group needs to show a rate.

Change any of them and click **Update Results**.

Read the gap against the benchmark, not on its own. Passing any course goes
with returning, so the view runs the same comparison for every other course of
the chosen college (and level) the same students took, and reports the median
and quartiles of their gaps with the share of courses whose gap is below this
course's. A course whose gap sits at the college's median is an average
course; one far below it is where the question starts. A benchmark course
needs the minimum in both its passed and its never-took groups, and the
"Every Course in the Benchmark" table lists them.

**Benchmark courses** under Settings can choose a different set: **The Gen
Ed courses these students take most** benchmarks the course against the 25
Gen Ed courses the same students took most often in the selected terms (each
taken by at least the minimum). For a first-year course such as FYEX 1110,
whose students take courses all over the catalog, that is the fairer
comparison: the courses its students take the same semester.

Before Matching reads the gap with no matching at all. How Far to Trust It,
at the bottom, compares takers with never-takers on the characteristics
recorded for both (Pell eligibility, first-generation status and the rest)
at each student's first selected term. Its last row, dimmed, is ACT scores
in the comparison with similar students (below).

**Against Similar Students** narrows the comparison to students like the
takers: the same term, home campus, high-school GPA band and full- or
part-time status. It pools the selected terms and reports return the next
semester, enrollment two and three semesters later, the DFW rate in their
other courses that semester (the share of their attempts in other courses
that were DFW) and next-term GPA, each beside the rate the takers would have
had at their similar peers' rates. A student who graduated and left counts
as not enrolled. Each
outcome is a card: the two figures as bars, and whether the course's students
did better, worse or about the same once chance is allowed for. A dot chart
then places the course's return gap among every other course these students
take, since taking almost any course goes with coming back. The table below
the cards holds every figure. **Similar students compared** chooses those
peers:

- **Everyone else**: every similar student who did not take the course.
- **In a Gen Ed course**: only similar students who took a Gen Ed course that
  term (the institution's Gen Ed list) and not this one. For a course outside
  Gen Ed, such as a first-year seminar, this asks whether its students did
  better than students like them in Gen Ed courses. The page says what share
  of the population that is; most first-semester freshmen take a Gen Ed
  course, so the two choices usually differ little.

Either way the cells remove what they name and nothing else: placement,
advising and motivation are not in them. ACT scores are held out of the
matching, because only some students have one on file. Where the takers with
a score and the similar students differ by 0.10 standard deviations or more,
a yellow caution under the cards gives both averages.

**Over Time** shows the three gaps one term at a time, each with the band
chance alone gives, so a gap that is shrinking or growing shows as a series
rather than hiding in the pooled average. A dashed line is fitted from fall
to fall (or spring to spring, whichever has more takers), and each panel's
title says whether its gap is rising, falling or showing no trend beyond
chance. How to read the chart is in a fold under it. A
line needs at least three terms, and its slope must be larger than both
chance and the terms' own ups and downs before it counts as a trend.
**Against Other Courses** places the course's return gap among every other
course these students take, and its table shows the same return-gap line for
every course, with its slope a year, so a set of courses can be read for
their trends side by side.

### Next Courses

The subtab reads one later course, chosen in the picker at its top, from two sides: its own sections, then **Did Passing It First Help?** under them (a subtab of its own, Prepared for It, until November 2026). It opens on the first course the list offers, the later course of this course's own department that most of its students took (or the most-taken one when the department has none), so neither opens empty. The list shows, beside each course, how many of this course's students took it within the window (three semesters, falls and springs, unless you change it under Next Courses' Settings). Choose several codes to read them as one course.

They start from different students:

| | **The first sections** | **Did Passing It First Help?** |
|---|---|---|
| Starts from | everyone who took this course | everyone in the later course |
| Asks | how many went on to the later course, and how they did in it | did students who passed this course first do better there than those who did not? |
| Compares | this course's students with each other: by term, by the grade they earned, by instructor | two groups of later-course students: passed this course first, or not |
| Time limit | a window of semesters, falls and springs (three unless you change it) | any earlier term |

Use the first for where a course's students go and how its grades carry forward; use the second for whether this course prepares students for the later one as well as the other routes into it do.

### Next Courses
{: #later-course}

{% include definition-summary.html id="downstream-outcomes" %}

The view gives, for each campus that taught the course:

- **The two rates, with the counts behind them.** The share who took the later
  course and the share of those who passed it, each over all terms. Directly
  underneath is the arithmetic: everyone who took the course, minus the
  students too recent to have had the whole window, minus those who had
  already passed the later course, equals the students who could have taken
  it; then how many did, and what became of them (passed, DFW, withdrew, not
  yet graded).
- **Over Time.** The same two rates by the term students took the course, as a
  chart and a table. Read one term type at a time with **Term types**: a fall's
  students and a spring's are different students.
- **By grade in the course.** The grade a student earned separates their later
  results more than anything else on the page. Read every other comparison
  with that in mind.
- **When they took it**, in semesters (falls and springs) after the course, and how many of
  each group passed it. Students chose when to take it, so a group that waited
  may have differed beforehand (a lower grade, a heavier load, a change of
  major); a gap between the rows describes who took it when, not what waiting
  does.
- **By instructor in the course**, behind the instructor-data password. Each
  instructor's row gives their students' grades in this course first, then the
  later results, then the later pass rate among students with the same letter
  grade. An instructor who passes fewer students sends a stronger group on, so
  a higher later pass rate does not show better preparation. The table is not
  a measure of teaching and not a basis for evaluating anyone. A balance check
  under it says whether the two largest instructor groups started alike; it
  changes no number above it.
- **How Far to Trust It.** Course Order: how many students had already passed
  the later course before this one, or in the same term, by academic year, and
  so left the count. Behind the password, the instructor balance check.

A student who took the later course in a term whose grades are not posted yet
counts as having taken it, and is listed as not yet graded, never as failing.

### Did Passing It First Help?
{: #course-sequence}

{% include definition-summary.html id="course-sequence" %}

The optional HS GPA window under **Settings** restricts both groups to a
selected range; it is a sensitivity check, not an adjustment for unobserved differences.

**Set those who passed it first against** chooses the other group. It opens
on the students with no prior pass. The second choice is the students taking
the later course a second time, after a first try that did not pass, with no
pass of this course before the second try. It asks whether taking this course
first does better than simply taking the later course again: each group
reaches the later course with a term behind them. Those who passed this
course first are read at their first try, the second group at their second,
and each group is described as it set off: entering this course, or entering
its first try at the later course. **Who Took It Again** then replaces **Who Is
in the Comparison Group**. It draws every first try that did not pass, split
into those who took the course again, those who passed this course in between
(on neither path), those who did not take it again, and those whose first try
was in the last term the records reach. Only the first part is compared, and
students who try again are not a random share of those who failed.

The result opens with both groups' DFW rates in the later course, as a
sentence and a pair of bars, then charts them term by term under **Over
Time**. **Who Is in the Comparison Group** splits the students without a
prior pass into those who tried this course and did not pass and those who
never sat it, and **By High-School GPA and Credits** reads the
same outcome among students with similar preparation who were equally far
along: the same high-school GPA band and the same band of total credits
taken (under 30, 30 to 59, 60 to 89, 90 or more). Students on the two paths
can be at different points in their careers, and matching on GPA alone does
not see that. The lead gives the gap matched both ways, so you can see how
much the credits change it.

How Far to Trust It holds one balance table. It uses the absolute standardized
mean difference (SMD) for measured continuous and binary covariates, each
group's record entering the term that put it in its group. The registrar's
current UNM GPA, measured at the data pull and so after the outcome, is a
described row at the bottom with no difference: it is shown, never matched or
balanced on. CEDAR labels values below 0.10 as a
small observed difference, values from 0.10 through 0.25 as requiring review,
and values above 0.25 as a substantial observed difference. These labels do not
adjust the comparison or establish that the groups are comparable on unmeasured
factors. Categorical distributions must be reviewed directly, and an
unavailable SMD is not evidence of a small difference.

Useful for checking whether a prerequisite or recommended sequence is associated with the outcome difference that motivates it. The comparison is descriptive and should be read with the balance table and local curriculum context.

---

## Common questions

**Why is my course not in the list?**

The dropdown shows courses with enrollment data in CEDAR. If a course is missing, it may not have been offered recently enough to appear, or it may use a different subject code than expected.

**Why are the course flows empty?**

Flows require multiple terms of data and students who take other courses before and after this one. New courses, highly isolated electives, or courses with very small enrollments may not generate meaningful flow data.

**How far back does the data go?**

This depends on what your institution has loaded into CEDAR. Check with your CEDAR administrator for the data range.

**Do students who take a first-year course (FYEX 1010, FYEX 1110) do better later, or come back more?**

Two views answer two halves of this, and neither answers the whole of it.

- **Downstream → Next Courses → Did Passing It First Help?** compares grades in one later course you
  name (ENGL 1120, say) between students who passed the first-year course
  first and students who took the later course without it. The first sentence
  of the result gives both rates with their counts and says how alike the
  groups were. For a first-year course they are never alike on what CEDAR can
  see: students who passed it first are, by construction, in their first
  semester, while the other group includes transfer students and everyone who
  placed past it. On the 2026-11-04 pull, students who passed FYEX 1010 before
  ENGL 1120 did not pass ENGL 1120 14.2% of the time against 12.9%, and
  entered with 5 credits against 28. That gap describes who takes FYEX 1010.
  To ask whether a student unready for the later course does better taking
  FYEX 1010 first or simply taking the later course again, set those who
  passed it first against the students on a second try.
- **Downstream → Coming Back** shows, of the students who took the course, how many came
  back the next fall or spring, split by how they did in it. For FYEX 1010 on
  main campus, 92% of those who passed returned against 49% of those who
  failed. That is a strong signal about the students who fail a first-year
  seminar, not a measure of the seminar.

What neither view does is compare takers with students who did not take the
course at all, holding classification constant. **Downstream → Against
Non-Takers** does: for one classification, by home
campus and term, return and next-term DFW share for the course's passers
against students who never took it, with a balance table. The groups differ
substantially on ACT, high-school GPA, Pell eligibility and first-generation
share, so the gap describes who is placed into the course as much as the
course.

Is that gap unusual? The same view runs the comparison for every Arts &
Sciences lower-division course those freshmen took and places the first-year
course among them. For the same students, passing any such course went with
returning at a median 96%, a gap of 19 points over those who never took it;
FYEX 1010's 16 points sat in the bottom quarter of courses and FYEX 1110's 18
at the median. On next-term grades, FYEX 1110 was again an average course,
while FYEX 1010 was the one course whose passers failed more the next term
than its never-takers did. Passing a course in the first semester goes with
coming back; neither seminar shows a lift beyond that, and the students
placed into FYEX 1010 carry their risk into the next term.

---

## Related analyses

- [Dept Dashboard](dept-dashboard) — current-term view across all courses in a department
- [Dept Trends](department-reports) — multi-year historical analysis including DFW trends and credit hours
- [Pathways](pathways) — population-level analysis of course timing, roadblocks, sequences, and major movement
