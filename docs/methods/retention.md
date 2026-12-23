---
title: Retention
parent: Methods
nav_order: 10
---

# Retention: Methods

How each number on Bird's Eye > Retention is defined, counted and compared. The rules shared with
other pages (rates, standard errors, trends) are on
[Comparisons and Significance](statistics).

1. TOC
{:toc}

## Who is counted {#who-is-counted}

**Data.** One row per student per term, in the table `cedar_student_terms`. It is built from the
class lists and the program records when the data is refreshed
([how it is built](../developers/student-terms)).

**Enrolled** means the student had at least one course that term in which they were still
registered (status RE, RS or RR) or from which they withdrew after the census date (DG or DW). A
student who only waitlisted, or who dropped everything before census, was not enrolled.

**The page's students** are the enrolled student-terms that match the term type (fall or spring),
the student's level, and the student's home campus chosen in the filter bar. Home campus is the
campus the student belongs to. It is not always the campus that taught their courses.

**Came back** is true when the student was enrolled, in the sense above, in the next regular
term, at UNM on any campus and at any level. The next regular term after a spring is the fall.
Summer is skipped.

**Left out of every rate**

- Students awarded a degree that term. For a spring term this includes a degree awarded in the
  following summer. Where that summer's degrees have not been posted, an application to graduate
  stands in for the degree.
- Student-terms whose next regular term is not yet complete in the data. "Complete" is judged from
  the date the class list was downloaded, compared with the start of the term
  ([the rule](../developers/right-edge-policy)).

```
return rate = 100 × students who came back
                  / (students enrolled − finished a degree − next term not complete)
```

In code: `get_return_rates()` in `R/cones/return-rates.R`.

## Coming back {#coming-back}

At a Glance draws one rate per term for all the page's students together. How Often Students Come
Back draws one rate per term for each semester since the student arrived.

**Semester since arrival.** The registrar's program records mark a student as first-time or as a
new transfer in the term they arrive. The term of the latest such mark, at or before the term in
question and at the same student level, is semester 1. A summer arrival's semester 1 is the fall
that follows. Each later fall and spring adds one, whether or not the student enrolled, so a
student who takes a year off returns in a higher semester. Semesters are drawn through the 8th.

Students with no such mark (readmitted students, students who changed level, students here before
the records begin) are in the all-students line only. So is any semester of a term that would
include students who arrived before the arrival records begin, because that group would be
incomplete. The dialog on the page gives these counts.

**Minimum.** 30 students for a rate.

**Trend.** The [shared trend rule](statistics#trends), fitted to each line separately and not
adjusted for the number of lines.

**Limits.** This is not the official first-time, full-time retention rate. It includes part-time
students and students at every point of their studies, and it asks about one term ahead, not one
year. Each Entering Class is closer to the official figure.

In code: `student_term_semesters()` in `R/branches/population.R`, `retention_stage_series()` in
`R/features/retention-dashboard.R`.

## Entering classes {#entering-classes}

**Who is in a class.** By default, students recorded as first-time in a term and enrolled in it,
plus first-time students who started the summer before and enrolled that fall. Other choices on
the page are full-time first-time students, new transfers, and all students whose first enrolled
term at the level is that term.

**What is drawn.** For `k` = 1 to 4 regular terms after the entering term:

```
still here at k = 100 × students enrolled k terms later, or with a degree by then
                      / students in the class
```

The denominator is the whole class at every `k`. The measure is not cumulative: a student absent at
`k = 1` and present at `k = 2` is out of the first and in the second, so a line for a later
semester can sit above an earlier one.

For terms whose degrees have not been posted, an application to graduate counts as a degree from
the following term.

**Minimum.** 30 students in the class. No test is applied.

In code: `get_entering_class_retention()` in `R/cones/entering-class-retention.R`.

## By college {#by-college}

The rate above, for students grouped by the college of their primary major that term. A
student with two majors is in the college of the first. A college needs 30 students in a term.
The word in the trend column's tooltip comes from the [shared trend rule](statistics#trends). The
table is sorted by the latest rate. There is no test of one college against another, and no
adjustment for who each college admits.

## Warning signs {#warning-signs}

Every gap on this page's cards and in its tables (the gap between those who left and those who came back, between
students with the most signs and those with none, between a college and UNM) is shown with how far chance alone could
move it: two standard errors of the difference from the two rates' counts
([statistics](statistics.md#two-rates)).


Each sign is true, false or unknown for each student-term.

| Sign | True when | Unknown when |
|---|---|---|
| Late withdrawal | one or more courses with status DG or DW | never |
| DFW grade | one or more posted grades that do not count as passing; late withdrawals are not included here | the term is not graded yet, or the student has no posted grade |
| Passed none | no credits completed in the term | the term is not graded, or a course the student is still registered in has no grade |
| Fewer than 12 credits | credits in courses still registered at the end of the term add to under 12 | never |
| GPA under 2.0 coming in | grade points over graded hours, from this student's earlier terms here, is under 2.0 | no earlier graded term, or the student's record began before the class lists do |

**The count** is the number of signs that are true. Unknown counts as not true, so a count is a
lower bound. Counts are grouped as 0, 1, 2, and 3 or more. Only terms with posted grades are used.

**What is drawn.** The return rate for each group, with a minimum of 30 students. By Semester Here
repeats it for one semester since arrival. Each Sign on Its Own compares students with a sign with
students known not to have it.

**Warning Signs Among Those Who Left** turns the count around, for each side of the return, with
*m* = 1 (at least one sign) or 2 (two or more, the section's switch):

```
left share = 100 × non-returning students with m or more signs / non-returning students
back share = 100 × returning students with m or more signs / returning students
gap        = left share − back share, in points
```

The back share is the base rate: how common the signs are among students who stay. The left share
alone cannot be read without it. Each share needs 30 students on its side. The card is the gap in
the latest term both shares have.

**How to read it.** The signs overlap by construction. A late withdrawal lowers the credits a
student finishes with, and a student who passes nothing usually has a failing grade. The groups
are therefore ordered by how much went wrong, and they are not five separate risks added up.
The gaps between groups are raw differences with no adjustment and no test. The page does not
report how well the signs predict leaving: many students with a sign do come back, and the chart
shows how many.

In code: `retention_sign_counts()` in `R/features/retention-dashboard.R`; the signs are defined at
the top of `R/cones/return-rates.R`.

## After a drop {#after-a-drop}

The gap among students alike is shown with two of its own standard errors (`standardized_gap_by()`); the gap between
everyone as they are, with two standard errors from the two rates' counts ([statistics](statistics.md#two-rates)).


After Dropping a Class asks whether students who dropped a class and then took another kind of
class came back more often than those who did not.

**Who is read.** The page's students (level, home campus, college) enrolled in a term of the chosen
type who dropped one or two full-term classes that term, both kinds of drop together, and still had
a class other than an intersession class. A drop is early (status DR or DD: in the first weeks, no
grade) or late (DG or DW: a withdrawal); each kind is read on its own, and a student with one of
each is read in both. Left out, and counted in "How this is counted": students whose primary major
that term is an accelerated online program (`accelerated_online` in `programs.csv`; their program
decides the kind of section), students with three or more full-term drops, and students with no
class left. The drops are read off `cedar_attempts`, so a student who moved to another section of
the same course did not drop it.

**The later class.**

| Term | Later class | Counted when |
|---|---|---|
| Fall or spring | A second-half class | still registered at the end, with a status date on or after the student's first drop of that kind |
| Fall | An intersession class | still registered at the end of the intersession, which is held under the fall term |
| Spring | Summer classes | credits attempted here in the summer after |

Banner keeps only the date of a row's current status, so a second-half class is "after the drop" by
the day it was last changed. A term whose class list is not dated on every row has no second-half
line and is named.

**Back** is Retention's own (Coming back, above): enrolled the next fall or spring at UNM on any
campus, read where that term is settled; a student awarded a degree that term, or between it and the
next regular term, is left out of the rate.

**Students alike.** The two groups are matched step by step, as on Course Formats' The Same Course,
with `comparison_closeness()`:

| Step | Cells |
|---|---|
| As they are | one cell |
| The same term, and as many classes dropped | term × drops (1 or 2) |
| The same standing | + standing as the term began (a first term here its own group) |
| The same GPA coming in | + GPA band entering the term (no GPA yet, and a record that cannot be rebuilt, each a cell) |
| As many full-term credits kept | + credits still taken in full-term classes: under 6, 6 to 8, 9 to 11, 12 or more |

A cell supplies a rate only with at least 10 students who did not take the later class. The
expected rate for those who took one is the rate of the students alike in their cells, weighted to
their own mix of cells (direct standardization). The closest step is the last that keeps at least
half of those who took one; each term's gap is read there, with its standard error, and drawn when
at least 30 are kept. The chart's two lines are those two rates term by term: the students who took
one and have students alike, and the rate expected of them. A term not drawn breaks both lines. The
plain rates of everyone, as they are, are in the table behind the chart:

```
gap = 100 × (came back, of those kept) / kept − expected
se² = Σ n_f p_f (1 − p_f) / (Σ n_f)² + Σ (n_f / Σ n_f)² p_r (1 − p_r) / n_r
```

**How to read it.** A student who signs up for a later class has usually already decided to stay,
and that choice is the largest difference between the groups; nothing measured beforehand removes
it. The gap says how differently the two groups came back once standing, GPA and credits kept are
alike, not that the class brought anyone back. A summer class after a spring and an intersession
class in January are taken by students who are, by then, still here.

In code: `get_return_after_drops()` in `R/cones/return-after-drops.R`; the page's words in
`R/features/return-after-drops-view.R`.

## Pace {#pace}

For each fall's first-time class, at the start of years 2, 3, 4 and 5, each student is placed in
exactly one part: has a degree; enrolled and on a four-year pace; enrolled and on a six-year pace;
enrolled and slower; enrolled with credits we cannot total; or not enrolled.

```
on pace at step k:  credits completed at UNM before the term  ≥  r × k
                    r = 15 (four years) or 10 (six years);  k = regular terms since entering
```

Summer credits count in the total, and summers do not count in `k`. Credit by exam, dual credit
and transfer credit are left out, so the measure understates progress for students who arrived
with credit. Transfer students are grouped by credits brought, and the same thresholds are shown
for them as a rate of earning credit, not as time to degree.

A student's credits cannot be totalled when their record starts in the first term of the class
lists and the registrar does not mark them as new that term.

Transfer credit is often posted after a student's first term. Students who left early are less
likely to have it, so grouping by credits brought would keep mostly those who stayed. If it is
missing for more than 2% of a class, that class is not shown by group.

In code: `.entering_class_pace()` in `R/cones/entering-class-retention.R`.

## First summer and summer pace {#first-summer}

**First Spring, Then Summer.** Students of an entering class who were enrolled in its first spring
are split by whether they had a graded course in the summer that followed. For each half, the share
enrolled in the fall or with a degree by then. Minimum 30. Students choose whether to take
summer courses, and that choice is closely tied to the intention to return, so the gap should not
be read as the effect of summer study.

### Summer pace {#summer-pace}

**Summer and Staying on Pace.** First-time students who entered in a fall, read at the spring that
ends year `y`. A student is behind when credits completed at UNM are below `15 × 2y`. After the
summer each is in one of three groups: took no summer course; took one and is still behind;
caught up. One year of study is shown at a time, because adding years together would change the mix
of entering classes from spring to spring.

## Courses and leaving {#courses-and-leaving}

*Courses Where a DFW Costs the Most.*

**Unit.** One row per student, course and campus: the student's first graded attempt within the
latest three graded terms of the chosen type. Later attempts in the window are dropped.

**Comparison.** Within each course, students with a DFW against students who passed:

```
gap = (share of DFW students not enrolled the next regular term)
    − (share of passing students not enrolled the next regular term)
```

A degree awarded in the same term counts as having returned. A degree awarded in the summer after
a spring does not, which differs from the rest of the page and slightly raises the not-enrolled
share for spring terms in courses with many seniors.

**Test.** Pearson chi-squared with Yates' correction on the 2 × 2 table (outcome by return), when
each outcome has at least 5 students. Listed when p < 0.05 and the gap is positive. Not adjusted
for the number of courses. The dialog states how many courses were tested and `0.025 ×` that number,
the count chance alone would list.

**Minimums.** 100 students with a graded attempt and 20 with a DFW.

**Ranking.** `DFW students × gap`, the number of additional students who did not return compared
with the passing students' rate. The top 25 are kept and then sorted by gap.

**Limits.** Students who fail a course differ from those who pass in preparation, finances and
load, and nothing here adjusts for that. The gap describes an association.

In code: `get_stopout()` in `R/cones/stopout.R`, `retention_dashboard_course_list()`.

## Courses by GPA {#courses-by-gpa}

*Courses Harder on Students with Lower GPAs.* This is a difference in differences in DFW rates.

**Unit.** Graded attempts in the latest five graded terms of the chosen type.

**Groups.** The page offers two ways to group students, one at a time. *Students already here* are
grouped by their UNM GPA entering the term, computed from grades in earlier terms. *Students in their
first graded term* are grouped by high-school GPA from the admission record. `L` is the lowest group
(the dialog names its cutoff) and `R` is every other group together. Students with no GPA to group
them by are left out and counted.

**Measure.** For course `c` and group `g`, let `p(g,c)` be the group's DFW rate in the course, and
`q(g,c)` the DFW rate of the same student-terms in all their other courses that term.

```
excess(g) = p(g,c) − q(g,c)
Gap       = excess(L) − excess(R)
SE        = √( p_L(1−p_L)/n_L + q_L(1−q_L)/m_L + p_R(1−p_R)/n_R + q_R(1−q_R)/m_R )
z         = Gap / SE
```

`n` is attempts in the course and `m` is attempts in the other courses. Subtracting `q` removes
how the students were doing in general that term. Subtracting `excess(R)` removes how hard the
course is for everyone.

**Rule.** Harder when `z ≥ 2`, easier when `z ≤ −2`. Each group needs 30 attempts in the course.
The page states the number of courses checked and how many chance alone would put on each list
(`0.023 ×` that number).

**Limits of the standard error.** It treats the four rates as independent. Two things are ignored,
and they pull in opposite directions. A student who does badly in the course tends to do badly in
the others, which makes `p − q` less variable than the formula says. The other courses are several
grades from each student, which makes `q` more variable than the formula says. We have not
estimated the net effect, so `z` should be used to sort and screen, not as an exact test.

**Other limits.** The comparison courses are whatever each student chose to take. A course usually
taken beside easier ones will show a larger Gap.

In code: `get_course_band_dfw()` in `R/cones/course-band-dfw.R`.
