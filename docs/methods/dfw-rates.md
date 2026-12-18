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
classification at the end of the previous term, or *First term here*. A term's own classification is
not used, because it changes when that term's grades are posted.

The rate and the trend rule are the same as above. A group is drawn when it has at least 1% of the
latest term's attempts, for up to eight groups. A group with fewer than 30 attempts in a term has no
rate for that term.

Groups take different courses. The rates are not adjusted for that.
