---
title: DFW Rates
parent: Methods
nav_order: 13
---

# DFW Rates: Methods

How each number on Bird's Eye > DFW Rates is defined, counted and compared. The trend rule and the
rules for checking many courses are on [Comparisons and Significance](statistics).

1. TOC
{:toc}

## The rate {#rate}

**The unit is an attempt:** one student in one course on one campus in one term. A student with two
records for a course in a term (dropped, then added again) has one attempt, taken from the record
that says most about the outcome.

```
DFW rate = 100 × (attempts that did not pass + late withdrawals) ÷ all graded or late-withdrawn attempts
```

| Grade or status | Counted as |
|---|---|
| A+ to C, CR | pass |
| C-, D+, D, D-, F, NC, NR, I, W, P, S and any other recorded grade | DFW |
| withdrawn after the drop deadline (status DG or DW) | DFW |
| dropped early (DR or DD), audit, no grade posted yet | not counted |

The page has no switch to count C- and D as passing. Some other pages do, and say so.

**Scope.** Lower-division courses at the campuses chosen.

**Terms.** Every term with grades. Fall, spring and summer are shown one at a time.

**Trends** use the [shared rule](statistics#trends) on terms with at least 30 attempts, and need four
such terms. A row under By Campus and College is judged in the same way.

**A college beside UNM.** With a college picked, the card gives its latest rate less UNM's, and how far
chance alone could move that gap: two standard errors from the two rates' attempts
([statistics](statistics.md#two-rates)). UNM's attempts include the college's, so the two are not
separate and the range is a little wider than it needs to be.

**Limits.** A grade of NR counts as not passing. Summer 2025 has 1,479 of them where the summer before had
none, which raises its rate. The likely reason is that its class list was downloaded early (I61 in
`ISSUES.md`).

In code: `classify_enrollment_outcomes()` in `R/trunk/utils.R`, `summarize_attempt_outcomes()` in
`R/branches/course-attempts.R`, `R/cones/dfw-term-series.R`.

## Courses with the most DFW grades {#courses}

The last three terms of the chosen type are added together. A row is a course on one campus, and is
listed when it has at least 20 attempts in those terms. Totals and shares count every course,
listed or not.

```
share            = the course's DFW grades ÷ all DFW grades in those terms
cumulative share = the running sum of share, with the courses in order of DFW grades
```

The order is a count or a rate. It is not a test. Rates of courses with 20 to 50 attempts have
standard errors of 5 to 10 points, so courses near the top of the rate list are partly there by
chance.

In code: `R/cones/dfw-course-board.R`.

## What is changing {#changing}

**Rising and falling** is the [shared trend rule](statistics#trends), applied to each listed course.
Courses are judged one at a time and the rule is not adjusted for the number of courses, so some
are listed by chance.

**Swinging** asks whether a course's terms scatter around their own line by more than is usual. For
a course with `T` terms:

```
resid_sd²   = Σ (rate_t − fitted_t)² ÷ (T − 2)
chance_var  = the average of  rate_t(1 − rate_t) ÷ n_t
extra       = max(resid_sd² − chance_var, 0)
typical     = the median of extra over all courses with a trend
X           = (T − 2) · resid_sd² ÷ (chance_var + typical)
```

`X` is compared with a chi-squared distribution with `T − 2` degrees of freedom. The course swings
when its p-value is below `0.05 ÷ m`, with `m` the number of courses tested (a Bonferroni
correction). If every course were typical, there would be about a 5% chance that one or more was
listed.

The comparison is with the typical course and not with chance alone. Nearly every course moves by
more than chance from term to term, so a test against chance would list most of them.

**Limits.** The statistic assumes that the extra movement is roughly normal and about the same size
in every course that does not swing. With four to eight terms it finds only large swings.

## How far apart sections are {#sections}

**Data.** A course in a term is used when it has at least three sections with at least 10 attempts
each. Smaller sections are left out.

**Measure.** Let section `i` have `n_i` attempts and DFW rate `p_i`, and let `p` be the rate of all of
them together, with `N = Σ n_i` and `k` sections:

```
Q        = Σ n_i (p_i − p)² ÷ ( p(1 − p) )                   the chi-squared for equal rates
variance = (Q − (k − 1)) · p(1 − p) ÷ ( N − Σ n_i² ÷ N )      between sections, chance removed
points   = √ max(variance, 0)
```

This is the method-of-moments estimate of the variance between sections, as in a random-effects
meta-analysis (DerSimonian and Laird). It does not grow with the number of sections or with how
small they are. The distance between the lowest and highest section does both, which is why
courses are not sorted by it.

**Pooling.** A course's figure is the weighted mean of its terms' variances, before any is set to
zero, with the weight `N − Σ n_i² ÷ N`. The square root is taken last.

**Standard error** of one term's variance, from chance alone:

```
√( 2 · (k − 1 + 2 · max(Q − (k − 1), 0)) ) · p(1 − p) ÷ ( N − Σ n_i² ÷ N )
```

**Trend.** The [shared rule](statistics#trends) on the variances, weighing each term's standard error
against the scatter of the terms, with at least four terms. A course with fewer is not listed.

**Not used:** a term in which every section had a rate of 0 or 100%, where `p(1 − p)` is zero.

**Limits.** The chi-squared is approximate when a section expects only a few DFW grades. Students
choose their sections, so a difference between sections is not a measure of teaching.

In code: `R/cones/dfw-section-spread.R`.

## By student group {#by-group}

Each attempt goes to the group its student was in when the term began: the registrar's
classification at the end of the previous term, or *New students*. A term's own classification is
not used, because it changes when that term's grades are posted.

The rate and the trend rule are the same as above. A group is drawn when it has at least 1% of the
latest term's attempts, for up to eight groups. A group with fewer than 30 attempts in a term has no
rate for that term.

Groups take different courses. The rates are not adjusted for that.

## Who struggles in every course {#struggle}

**Groups known when they register.** Each attempt goes to its student's groups that term: Pell
eligibility and first generation from the term's declaration record, race and ethnicity from the same
record, and, for a student's first term here, their high-school GPA from the admission record (in four
bands, with *not on file* its own band). Over the last three terms of the type, each group's DFW rate
is set beside the rate of every other student with a value on file: Pell eligible beside not, each race
and ethnicity beside every other, each high-school band beside the other first-term students. The
difference is the **gap**, in points. A group needs 90 attempts over the three terms, and 30 in a term
for that term's point on its line.

**The same-GPA gap.** Students are placed in cells by term and the GPA they brought into it: for a
continuing student, their cumulative GPA entering the term (`build_gpa_timeline()`'s `gpa_entering`,
which leaves the term's own grades out), in four bands; for a first-term student, their high-school
band, and first-term students are compared only with each other. In each cell, the group's attempts
are given the DFW rate of the cell's other students; added up, that is the DFW the group would have
had at its own GPA mix. The same-GPA gap is the group's rate less that one: how much of the gap the
GPA students arrived with does not account for. An attempt whose student has no GPA history we can
rebuild (`timeline_valid` false: they studied here before the class lists begin) is left out of it and
counted; so is one in a cell with no other student. High-school GPA has no same-GPA gap: it is the GPA.

**Chance.** A gap's standard error is that of two independent proportions over the attempts, which
treats a student's attempts as independent and so understates it; the page gives twice it as how far
chance alone could move a gap, a floor and not a test. It stands in a *Chance alone, ±* column beside
each gap, the same-GPA gap's from the group's own binomial error, and a gap no larger is marked *could
be chance* ([statistics](statistics.md#two-rates)). The courses listed below were held to three
standard errors, so each is larger than the two its column shows.

**Courses whose students fail more of their others.** For each course on each campus and each term,
its students' other attempts that term (within the courses the page reads, every college's) are set
beside what students in the same term and GPA cell who did not take the course got in all of theirs:
the reference leaves out every attempt of the course's own students. A student with no other attempt
that term is not read. A course is read with 100 students who had another course, and a term with 20.
Its gap is the pooled difference; its standard error is binomial at the pooled expected rate p over
its students' n other attempts, √(p(100−p)/n) points. It is listed when the gap is more than three
standard errors and it is worse in at least three of the terms read and in most of them. Pooling over the scope's whole range of terms,
not the three-term window, is deliberate: a course that gathers students who struggle does so
because of who is placed in it, which changes slowly.

**What it is not.** The groups overlap, so their gaps are not added. A gap is where more support is
needed, not why a group's grades differ: neither gap holds anything else equal, and the same-GPA gap
holds only the GPA. A course on the list gathers students who struggle in their other courses, often
because they are placed into it; it is not a measure of the course. Course Pairs
(`get_course_pair_dfw()`) sets one pair of courses beside the same reference; the two readings of a
course's students, this one and Course Dynamics' (`get_course_similar_students()`), are ISSUES M116.

In code: `R/cones/dfw-group-gaps.R`, `R/cones/dfw-other-courses.R`.
