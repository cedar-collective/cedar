---
title: Comparisons and Significance
parent: Methods
nav_order: 2
---

# Comparisons and Significance

This page describes the statistical rules that several CEDAR pages share. Each page under
[Methods](./) says which of them it uses and gives the details that are its own.

1. TOC
{:toc}

## What these rules are for {#purpose}

Most CEDAR pages are descriptive. They count all the students or grades in a defined group, so
there is no sampling error in the usual sense: if 1,802 of 2,000 students came back, the rate is
90.1% and nothing is being estimated.

We use standard errors for a different reason. We want to know whether a difference is larger
than the differences that would turn up if every student had the same underlying chance and the
outcomes simply fell where they fell. That matters because small groups swing a lot from term to
term, and readers tend to see meaning in those swings. A standard error, read this way, is a
screen that keeps ordinary variation off a list. Passing it does not make a difference important,
and it does not show what caused it.

Three things follow, and they hold on every page:

- **Nothing here is causal.** No comparison comes from an experiment. Where we match students, we
  match on what the records hold, and the records hold little about motivation, advising, work or
  health.
- **Screens are usually not adjusted for the number of comparisons.** Where a page checks hundreds
  of courses, it says how many it checked and how many chance alone would be expected to flag.
  The exceptions, which do adjust, are named below.
- **Sizes are shown beside every verdict.** A page that calls something a difference also shows
  the rates, the counts and, where there is one, the standard error.

## Rates and minimum group sizes {#rates}

A rate is a count divided by a count, with no weighting or smoothing:

```
rate = 100 × k / n
```

Each page has a minimum `n`. Below it the count is shown and the rate is left blank. The minimums
differ by page because the questions do, and each is given in that page's section. They limit how
much one person can move a number. With 30 students one person is 3.3 percentage points; with 10
it is 10 points. They are not chosen from a power calculation.

A student or grade whose outcome is unknown is left out of both `k` and `n` and counted
separately. It is never treated as a failure or as a student who left.

## The difference between two rates {#two-rates}

For two separate groups with rates `p₁` and `p₂` (as proportions) over `n₁` and `n₂`
observations, the unpooled standard error of the difference is

```
SE(p₁ − p₂) = √( p₁(1 − p₁)/n₁ + p₂(1 − p₂)/n₂ )
```

A difference is called larger than chance when it is more than about two standard errors from
zero. Pages use `z = 2` or `z = 1.96` as noted; under a normal approximation those are two-sided
levels of 4.6% and 5%.

**How a page shows it.** A gap between two rates is written with its ± after it, **+5.2 ± 3.1
points**, the ± being two standard errors of the difference: on its card, in the gap's own cell in
its table, and in a chart's hover. The page does not name it; each section's "How this is counted"
says what it is, in the same words everywhere (`cedar_plus_minus_note()`): how far the gap could
move just from which students happened to be counted, and that a gap smaller than its ± could be
chance. A gap is not marked when it is smaller; the reader compares the two numbers. The figures
come from `rate_gap_chance()` (`R/branches/comparison.R`) and are written by `fmt_points()`
(`R/trunk/display-format.R`). A gap between two separate groups takes its standard error from the
two rates' counts, as above. A gap among students alike (matched or standardized) takes the gap's
own standard error (`standardized_gap_by()`). A college set against UNM shares its students with
UNM's line, so the two are not separate and the ± is a little wider than it needs to be.

Where a page asks one yes-or-no question of a two-by-two table, it uses Pearson's chi-squared test
with Yates' continuity correction (R's `chisq.test()` default). The correction makes the test
slightly conservative.

These formulas treat observations as independent. Grades are not quite independent: the same
student contributes several grades in a term, and students in one section share an instructor.
Where a unit is a grade and not a student, the true uncertainty can be larger than the formula
gives.

## Trends over terms {#trends}

A page that calls a line rising, falling or steady uses one rule
(`compute_rate_trend()` in `R/trunk/utils.R`).

**What is fitted.** One least-squares line through the term rates of a group, unweighted, with the
calendar year as `x`. Fall and spring terms are never mixed, because they differ in who is
enrolled, so each group has at most one point a year. The slope is in percentage points a year.

**Two standard errors, and we use the larger.** With `xᵢ` the year, `pᵢ` the rate, `nᵢ` the
denominator, `P` the pooled rate over all the terms, and `Sxx = Σ(xᵢ − x̄)²`:

```
chance:   SE₁ = √( Σ (xᵢ − x̄)² · P(100 − P)/nᵢ ) / Sxx
scatter:  SE₂ = √( [ Σ residualᵢ² / (m − 2) ] / Sxx )       m = number of terms
SE(slope) = max(SE₁, SE₂)
```

`SE₁` is what binomial variation alone would produce. `SE₂` is the ordinary regression standard
error, which reflects how far the terms actually fall from the line.

**The verdict.** Rising if the slope is above `+2 × SE`, falling if it is below `−2 × SE`, steady
otherwise. A group needs at least 3 terms (4 on the DFW pages).

**Why the larger of the two.** With thousands of students a term, `SE₁` is tiny and would call
almost any movement a trend. `SE₂` guards against that. With three or four terms, `SE₂` can be
close to zero by luck. `SE₁` guards against that.

**What a reader should know about this rule**

- The multiplier is a flat 2. It is not a t quantile, which for 3 to 6 terms would be between
  12.7 and 2.8. When the scatter term is the larger one and there are few terms, the rule is
  therefore more willing to call a trend than a 5% t test would be. Read a verdict from three or
  four terms as provisional.
- "Steady" means no trend was detected. It does not show that nothing changed.
- Terms are treated as independent, although some of the same students appear in neighbouring
  years.
- A page may judge several lines at once, and the rule does not adjust for that.

Counts (headcount, for example) use the same rule with `√count` as each term's standard error,
which is the Poisson assumption.

## Screening many courses {#screening}

Several pages check every course and list those that pass a threshold. When `m` courses are
tested at a one-sided level `α`, about `m × α` would pass even if no course differed from any
other. Pages that screen this way state that expected number beside the list:

| Page and list | Rule for one course | Expected by chance among `m` |
|---|---|---|
| Retention: Courses Where a DFW Costs the Most | chi-squared, p < 0.05, gap in one direction | `0.025 m` |
| Retention: Courses Harder on Students with Lower GPAs | z ≥ 2 | `0.023 m` on each list |
| Course Pairs | z ≥ 3 | `0.0013 m` on each side |
| Course Dynamics: Against Similar Students, by instructor | more than 2 standard errors from the average | `0.046 m` |

Two pages list courses without a test, and say so in their dialogs:

- **Regstats** compares each course with its own earlier terms and lists it when it is more than a
  set number of students and standard deviations away. The rule is a screen. It has no stated
  false-alarm rate ([Unusual Enrollment](regstats#not-a-test)).
- **Pathways: Roadblocks** sorts courses by the size of a difference of two gaps, with no test of
  that difference ([Pathways](pathways#roadblocks)).

## Comparing similar students {#matching}

Several pages ask how one group of students did compared with *similar* students who differ in one
thing: they had no hold, did not take the course, or had not passed another course first. They use
direct standardization (`standardize_rate()` in `R/branches/comparison.R`).

1. Every student is put in a cell by the things matched on, for example a range of GPA and a range
   of credits entering the term. A missing value is its own cell. It is never filled in.
2. In each cell `c`, the comparison group has a rate `r_c` over `m_c` students. A cell is used
   only when `m_c` reaches the page's minimum.
3. The expected rate weights those rates by the first group's own mix, with `n_c` its students in
   cell `c`:

```
expected = Σ n_c · r_c ÷ Σ n_c          over the cells used
actual   = the first group's rate over the same cells
gap      = actual − expected
```

Students of the first group in a cell that is not used are left out of both `actual` and
`expected`, and the dialog counts them.

**What the gap estimates.** The average difference for the students in the first group, if the
cells captured everything that separates the two groups. They do not. The gap is a description of
two groups that are alike on the listed things, and is not an estimate of an effect.

**Uncertainty.** The pages differ, and each page's section says what it does:

| Page | Standard error of the gap |
|---|---|
| Course Dynamics: Against Non-Takers | `√(Σ n_c · r_c(1 − r_c)) ÷ Σ n_c` |
| Course Pairs, Harder Together | `√(e(1 − e) ÷ n)`, with `e` the expected rate |
| Course Formats: Same Course | binomial errors of both groups, cell by cell |
| Holds | none is given for the gap. The rows by GPA and credits show a range for each rate |

The first two treat the comparison group's rate as known. They leave out its own sampling error, so
they are too small when the comparison group is not much larger than the first group.

**Matching on more, step by step.** Course Dynamics shows the same comparison with one more thing
matched at each step (`comparison_closeness()`). Each step has smaller cells and keeps fewer
students. The closest match is the last step that keeps at least half of the first group. Below
that, the match describes a different group of students from the one the page is about.

## How alike two groups are {#alike}

The standardized mean difference (SMD) compares two groups on one measure, in units of its spread,
so that a GPA, a credit count and a share can be read on one scale (`compute_balance()`):

```
a number:       (mean₁ − mean₂) ÷ √( (variance₁ + variance₂) ÷ 2 )
a yes or no:    (p₁ − p₂) ÷ √( p̄(1 − p̄) )          p̄ = (p₁ + p₂) ÷ 2
```

| Size | What the page says |
|---|---|
| under 0.10 | alike |
| 0.10 to 0.25 | △ a difference worth checking |
| over 0.25 | ⚠ a large difference |

These are the conventional cut-offs from the matching literature. They are not tests: an SMD does
not depend on the number of students, so it does not say whether a difference is larger than
chance. Two groups that are alike on every measure listed can still differ on things that are not
in the records.

A measure missing for a student is left out of that measure only. The current UNM GPA is shown as a
description. It is never matched on, because it is measured after the outcome.

## The range around one rate {#chance-range}

Where a chart draws a pale band around a rate, the band is Wilson's 95% interval for a proportion
(`rate_chance_range()`). With `p = k/n` and `z = 1.96`:

```
( p + z²/2n ± z · √( p(1 − p)/n + z²/4n² ) ) ÷ ( 1 + z²/n )
```

It stays between 0 and 100% and keeps a width when the rate is 0 or 100%. Two bands that do not
touch mean a difference larger than chance would explain. Two bands that overlap a little may still
differ: comparing bands is stricter than testing the difference.
