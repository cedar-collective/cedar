---
title: Drops
parent: Methods
nav_order: 15.5
---

# Drops: Methods

How each number on Courses > Drops is defined, counted and compared. The trend rule is on
[Comparisons and Significance](statistics).

1. TOC
{:toc}

## The records

Every number is read off the course-term table (`cedar_course_terms`), which counts the class list
once for each course, term, teaching campus and part of term. The class list keeps one row for each
student, course, campus and term: a registration if there is one, then a late withdrawal, then a
waitlist row, then an early drop (`dedup_class_list_rows()`). A student who moved from one section
of a course to another is a registration, not a drop.

| Count | Column | Statuses |
|---|---|---|
| Registrations (ever registered) | `cl_total` | every status but the waitlist |
| Early drops | `dr_early` | DR, DD |
| Students at census | `census_enrl` | still registered, plus late withdrawals |
| Late withdrawals | `dr_late` | DG, DW |

A course-term the schedule lists with no class-list row has no registration known for it. It is
counted apart (`meta$schedule_only`) and left out, never read as having no drops.

One term type at a time: a fall's students are not a spring's.

## Early drops {#early-drops}

`early share = early drops ÷ registrations`, the early drops included in the denominator.

## Late withdrawals {#late-withdrawals}

`late share = late withdrawals ÷ students at census`. A late withdrawal is a DFW under the DFW policy
and its credits count as attempted.

**A term is complete once it is graded** (`last_graded`), not once its registration has settled
(`last_enrolled_complete`, two weeks after it begins). Late withdrawals come in until a term ends,
and a second-half or intersession section's early drops weeks after the term began: in Fall 2025's
class list, DW rows are dated November and December, and DR rows October and December. A term after
`last_graded` and through `last_enrolled` is in progress (`cedar_term_in_progress()`): drawn as its
own point, "so far", and kept out of the trend.

**Trend.** `compute_rate_trend()` over the complete terms with at least 30 students at census
(`min_term_n`), with at least 4 terms (`min_trend_terms`), its words from `trend_verdict()`. No chart
or card names a trend; the verdicts are the Trend columns of the table under Where They Drop, every
course in its first row.

## Where {#where}

The same two shares, grouped by the course's college (its unit's, from the mapping files), its
level, its section length (the part of term through `section_formats.csv`; a course-term with no
part of term recorded is read as blank, as `attach_section_format()` reads the class list) or its
teaching campus. A group-term with fewer than 30 students at census is not drawn, and the table
shows no share for it.

A group is drawn when it holds at least 5% of the latest complete term's denominator, up to the
six largest; the table holds every group. The figure beside each chart is the drawn group with the
highest share in that term, less every course's share, in points. No test is made: the gap
describes where a share is higher, and the groups hold different courses and students.

## Which courses {#courses}

`get_drop_courses()` reads each course in the latest complete term of the series, one row per
course, teaching campus and part of term (the grain Regstats screens), from `cedar_course_terms`.
The institution's excluded-course list applies (`uel`): thesis, independent study and like
enrollments, whose rows would crowd a list of courses. They stay in every total above.

A course's **usual** is the mean of its strictly earlier offerings of the same season, campus,
college and part of term: every one the data holds, not only the terms the page reads
(`prior_history_at()`, the statistics `add_prior_history_stats()` gives that term). The usual share
is the mean of those offerings' shares, shown when there are at least two.

**More than usual** is Regstats' screen (`screen_against_history()`, shared), read one way. Let `x`
be this term's count (early drops, or late withdrawals), and `m` and `s` the mean and population
standard deviation of the earlier offerings. A course is listed when

`x − m − k·s > d`

with `k` (`pct_sd`) and `d` (`min_impacted`) Regstats' standard thresholds. The left side is the
number of students above the usual range, and the list is sorted by it. A course with fewer than two
earlier offerings, or offerings that never differed (`s = 0`), has no usual range and is not judged;
how many is in the method note. Regstats lists either direction; Drops lists only courses above
their usual. No test is made: with many courses, some will be above their usual range by chance.
