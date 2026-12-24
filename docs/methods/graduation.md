---
title: Graduation
parent: Methods
nav_order: 11
---

# Graduation: Methods

How each number on Bird's Eye > Graduation, and in the Graduation section of Dept Trends, is
defined, counted and compared. The rules shared with other pages (rates, standard errors, trends)
are on [Comparisons and Significance](statistics).

1. TOC
{:toc}

## Two credit totals {#two-totals}

The page uses two different credit totals. Every number says which one it uses, and no rate mixes
them.

| Total | Where it comes from | Used for |
|---|---|---|
| **Added up term by term** | Credits from the class lists, summed over the student's terms here, plus the credit they brought from other institutions | Students who are enrolled, and students followed after they reached a number of credits |
| **The registrar's total** | The cumulative figures on the student's program record, as of the day it was downloaded | Students who have left, at their last term, and graduates, on the degree record |

The registrar's cumulative total cannot be used for an earlier term, because it is the figure on
the day of the download, copied onto every row of the student's history. For a student who has
stopped enrolling, the total no longer changes, so it is the number they left with
([the evidence](../developers/field-reliability)).

**Added up term by term.**

```
earned entering a term    = credits passed here in earlier terms + credits earned elsewhere
attempted entering a term = credits registered for here in earlier terms, courses withdrawn from included
                            + credits attempted elsewhere
```

A course withdrawn from after the drop deadline counts as attempted, as the registrar counts it. The
class list sets its credits to zero, so it counts at its section's credits. Where a section's credits
vary (lessons, independent study), the student's choice is gone once they withdraw, and the course
counts at what the class list kept, almost always zero.

A course passed for credit includes C- to D-. These earn credit even though they count as DFW in
CEDAR's course rates. "Elsewhere" is the student's overall total minus their total here, both from
the program record. It is treated as present from the student's first term.

A student's total is used only when their whole record is in the data. Students who first enrolled
before the class lists begin, and students with no record yet of credit from elsewhere, have no
total. The dialogs count them.

In code: `build_credit_timeline()` in `R/branches/credit-timeline.R`.

## The three groups {#three-groups}

| Group | Rule |
|---|---|
| Close to a Degree | 90 to 119 earned credits, and fewer than 160 attempted |
| Has the Credits | 120 or more earned credits, and fewer than 160 attempted |
| Past the Aid Limit | 160 or more attempted credits, whatever was earned |

The groups do not overlap. The third rule is applied first. A student with no attempted total on
record is placed by earned credits.

160 attempted credits is a general line, set in `EXIT_CREDIT_CEILING`. An aid program or a university
may use another. CEDAR has no aid records. The group describes credits, and is not a count of
students who lost aid.

**Enrolled students.** Students enrolled in a fall or spring with no awarded degree before it,
placed by credits entering the term. The lines begin five years after the class lists do, because
in earlier terms too few students have a whole record in the data. Students who cannot be placed,
and whose visible credits already come to 90 earned, are drawn as Cannot Be Placed. Each group's
count is therefore a lower bound.

**Students who left.** Defined [below](#leaving), and placed by the registrar's total.

**No trend is tested on the counts of enrolled students.** More students can be placed in each
successive year, so the counts would rise for that reason alone.

In code: `GRADUATION_GROUPS` in `R/lists/aid_progress.R`, `get_credit_standing()` in
`R/cones/credit-standing.R`, `build_graduation_groups()` in `R/features/graduation-groups.R`.

## Leaving without a degree {#leaving}

A student **left** after term `t` when all of these are true:

- `t` is the last term they were enrolled, at any level.
- The next two regular terms after `t` are complete in the data, and the student was enrolled in
  neither. Summer does not count as one of the two.
- They hold no awarded degree of any kind. A pending application or a degree on hold is not an
  award.

Their level, campus, college and department are those of term `t`.

**Credits** are the registrar's total on the record of term `t`. If that record was downloaded
before the grades of term `t` were posted (within seven days after the term ended, or earlier), the
credits completed that term are added.

**Later returns.** Some students come back after two terms away. The dialog gives the share of
past two-term absences that ended in a return within four more regular terms. The newest bars are
marked not final for this reason.

**Limits.** A degree from another institution is not in the records. Such a student counts as
having left.

In code: `get_exit_credits()` in `R/cones/exit-credits.R`.

## The share who left {#share-who-left}

For a college, a department or a major, over the same range of last terms:

```
share who left = 100 × left in the group ÷ (left in the group + finished)
```

"Finished" is every student whose last term at the level was in that college, department or major
and who holds an awarded degree. The major is the primary major of the last term.

The share is not a graduation rate. It does not follow a class of students from entry. It compares
two kinds of ending, so it leaves out students who left with fewer than 90 credits and students who
are still enrolled.

**Minimum.** 30 students (left plus finished) for a share. Departments and majors with fewer than
10 students who left are pooled. Pre-majors have no share, because they award no degree. No test is
applied between departments.

The share is not given for Past the Aid Limit, because the records have no attempted total for
graduates.

**Pell** is any term on record with Pell eligibility. **GPA** is the registrar's cumulative GPA at
the last term. A missing GPA is not counted as under 2.0.

In code: `build_graduation_dashboard()` in `R/features/graduation-dashboard.R`.

## What happens after reaching the credits {#reaching-the-line}

**Who.** Students who reached the group's credits (90 earned, 120 earned or 160 attempted) with no
awarded degree. The term they reached it is the first enrolled term they finished at or above the
number, having begun it below. Level, campus and college are those of that term.

**Left out and counted:** students already above the number in their first term on record, students
whose total cannot be added up, and students who already held a degree.

**What is drawn.** For the term they reached it and each regular term after:

```
share in state s at k = 100 × students in state s, k terms later
                        ÷ students whose term k is complete in the data
```

The states are: awarded a degree by then, enrolled, not enrolled. A degree takes precedence over
enrollment. The denominator shrinks as `k` grows, because recent students have fewer later terms
to look at. A bar with a denominator under 30 is not drawn.

**The average student's credits** are means over the students who reached the number. The parts add
to the mean total.

No test is applied. The number reaching the line each term is not drawn as a trend, because the
share of students with a whole record in the data grows every year.

In code: `get_credit_crossings()` in `R/cones/credit-crossings.R`.

## Where the credits came from, and a year later {#credit-sources}

**The snapshot** is the latest complete fall. Each student in the group is divided into credits
earned elsewhere, credits earned here, and credits attempted and not earned. The bars are means.

**On the credits from here alone** counts the students whose credits from this university, on the
group's own basis (earned or attempted), already reach the group's number.

**Courses in their own major's department** counts enrollments in the latest graded fall, not
students. Both sides of the share are course enrollments with a grade or a late withdrawal. The
department is the one CEDAR's mapping files give the course's subject and the student's primary
major.

**A year later** takes the group's students at the start of the latest fall with a complete
following fall and posted degrees:

```
gone a year later = 100 × (not enrolled the next fall and no degree by then) ÷ students in the group
```

Students are split by credits brought: none, 1 to 29, 30 to 59, 60 or more. A bar needs 10
students. The differences between bars are not tested and not adjusted. Students who bring more
credit also differ in age, in load and in how long they have been here.

In code: `get_credit_standing()` in `R/cones/credit-standing.R`,
`build_credits_past_degree()` in `R/features/credits-past-degree.R`.

## What they took {#what-they-took}

**Data.** The courses of the group's students in the latest graded fall, one row per student,
course and campus, with a posted grade or a late withdrawal.

**Named in a plan** means the course is one the student's degree plan requires, or lists among the
choices for a requirement. Plans are those in Degree Explorer. They are matched on the program code
and the degree, and some are drafts from the current catalog.

Each course's students are divided, in this order, into majors of the department that teaches it;
other majors whose plan names it; other majors whose plan does not; other majors with no plan on
file. The four add to all the students.

This is not a degree audit. General education and free electives are not named by a plan.

In code: `degree_plan_course_marks()` in `R/branches/degree-requirements.R`.

## By program {#programs}

```
share in this group = students of the program in this group ÷ students of the program in all three
gap                 = program's share − the share over all programs, in points
```

Programs are Banner major codes, so a pre-major or an online version has its own row. A program is
listed with 10 students in the group, and a share needs 10. The share over all programs includes the
program itself. After each gap, as its ±, is how far chance alone could move it: two standard errors for
[two rates](statistics#two-rates), from the program's count and every program's. A gap smaller than its ±
could be chance. Because the program is one of every program, the range is a little wider
than it needs to be.

## Credits at graduation {#credits-at-graduation}

**Data.** Each student's latest awarded bachelor's degree, with the total credits on the degree
record. Graduates who enrolled again as undergraduates afterwards are left out, because their total
includes the later credit.

**Programs.** The median total credits and the median credit from elsewhere, over the latest nine
terms with degrees. A program is listed with 10 graduates. The medians are separate, so they do not subtract. Credits past the total is the
median minus the total in the current catalog.

**Degree completion** marks a program whose median graduate brought 60 credits or more.

**Finished well past 120** is drawn for spring graduates. Each part's direction comes from the
[shared trend rule](statistics#trends), fitted to each part separately.

**By the credit they brought** splits the graduates of the latest terms into those who finished well
past 120 and those who did not, and divides each half by credit brought. Each half adds to 100%.
The table behind it gives the other conditional share: of the graduates who brought a given amount,
how many finished well past 120.

In code: `get_degree_credits()` in `R/cones/degree-credits.R`.

## What took them past the total {#past-total-courses}

**Who.** Graduates of the latest terms whose whole undergraduate record is in the data and who
brought fewer than 30 credits. Within each program, the top quarter by total credits is compared
with the program's other graduates.

**What is compared.** For each course, the share of the top quarter who took it minus the share of
the others. A course is listed when at least 10 of the top quarter took it and the difference is
positive. The list is in order of the difference.

**This is a description.** After each difference, as its ±, is how far chance alone could move it: two
standard errors for [two rates](statistics#two-rates), from the two groups' counts. A difference smaller
than its ± could be chance. Many courses are compared, so about one in twenty with no real difference
would still show one larger than chance. The two groups are defined by their total credits, so almost
any course will be a little more common among those with more credits.

In code: `get_past_total_courses()` in `R/cones/past-total-courses.R`.

## Required courses {#required-courses}

**Who.** Students who left in the group, matched to the degree plan of their last term's program. A
pre-major uses the plan it leads to. A student with two majors counts under both.

**Outcomes for each course the plan names,** over all the student's attempts here through their last
term:

- *Passed*: any attempt with a passing grade.
- *Never passed*: at least one attempt, and none passed.
- *Failed at least once*: at least one attempt that did not pass, whatever came later.
- *No attempt here*: not in any share.

```
share who failed = 100 × failed at least once ÷ students who took the course here
```

The same share is given for students of the same program who finished. A plan needs 10 students who
left, and a share needs 10 who took the course. The two shares are not tested against each other.

**Limits.** The comparison starts from how students ended and looks back, so it cannot say how
likely a student who fails the course is to leave. Plans are from the current catalog.

In code: `get_exit_requirement_progress()` in `R/cones/exit-requirements.R`.

## Department courses not yet passed {#courses-not-passed}

**Who.** The department's undergraduate majors (primary major) in the three groups at the start of
the latest fall, and their attempts at the department's own courses before that fall.

**Not yet passed** means at least one attempt with a grade or a late withdrawal and no passing
attempt anywhere. The share is out of the majors in the groups who attempted the course.

**A year later** compares the majors in the groups in an earlier fall who had a course not yet
passed with those who had none, on the share gone a year later. Each side needs 10 majors. A course is
listed with 3. The card's difference has after it, as its ±, how far chance alone could move it: two standard errors for
[two rates](statistics#two-rates), from the two sides' counts. A department's numbers are small, so the
range is often wide.

**Their last term.** For majors who left, the attempts of their last term. A student with a missing
grade and no pass is unknown, and is not counted in the share.

In code: `get_courses_not_passed()` in `R/cones/courses-not-passed.R`,
`build_dept_courses_not_passed()` in `R/features/dept-courses-not-passed.R`.

## The department's section {#department-view}

The same definitions for one department's majors, on every home campus.

**What was left** describes majors who finished. It takes those who reached the credits with enough
time to have had four more regular terms, keeps those awarded a degree in that time, and counts the
courses they passed in between. The middle student is the median. Each course is put in the first
kind that fits: the major's department, the department of a minor or second major, the Gen Ed list,
any other. The order matters: a Gen Ed course taught by the major's department counts as the major.

It does not describe students who took longer or left.

In code: `get_coursework_to_degree()` in `R/cones/coursework-to-degree.R`.

## Summer finishers {#summer-finishers}

**Who.** Students enrolled in a spring and awarded a degree in the following summer. For a summer
whose degrees are not posted, applications to graduate are shown and marked.

**What they took.** Credits attempted here that summer, and the courses, over the summers with
posted grades (the latest three). A share is out of all the summer finishers in those summers. A
course or a major with fewer than 10 of these students is not listed.

In code: `get_summer_finishers()` in `R/cones/summer-finishers.R`.
