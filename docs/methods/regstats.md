---
title: Unusual Enrollment
parent: Methods
nav_order: 21
---

# Unusual Enrollment: Methods

How Regstats decides that a course's enrollment, drops, waitlist or seats are unusual. The limits can be
changed on the page. The values used in a run are in its dialog.

1. TOC
{:toc}

## Compared with its own past {#unusual-terms}

Each course is compared only with itself: the same campus, college and part of term, in earlier terms of
the same season. A later term is never used, so a past term is judged as it would have been then.

Let `x` be this term's count, and `m` and `s` the mean and standard deviation of the earlier terms. `s`
divides by the number of terms `n`, because these are all the earlier terms and not a sample of them.

| List | `x` | Listed when |
|---|---|---|
| Bumps | students at census | `x − m − k·s > d` |
| Dips | students at census | `m − x − k·s > d` |
| Early drops, late drops | drops of that kind | `\|x − m\| − k·s > d` (either direction) |
| Waitlists | students still waiting and not registered in the course | `x ≥ w` |
| Near full now | students at census ÷ seats | at or above the fill limit |
| Usually near full | the same, in earlier terms | at or above the limit in at least `q` of them, whether or not it is near full now |
| Running hot | the same | above its own mean by at least `k·s` |

`k` is the number of standard deviations and `d` the number of students. The left side,
`|x − m| − k·s`, is how many students are outside the course's usual range, and it is the number the
lists are sorted by. Using both limits matters. `k·s` alone would list tiny courses that moved by two
students, and `d` alone would list large courses that move by that much every year.

A course needs two earlier terms, and needs them to differ. Otherwise it has no usual range, is not
judged on these lists, and is counted in the dialog.

**Before census.** For a term that has not reached census, `x` is the students registered so far, and it
is still compared with past census counts. Early in registration most courses will look low. The page
says which of the two each course uses.

## Why this is a screen and not a test {#not-a-test}

With `k = 1`, a course whose counts varied randomly would be outside the range `m ± s` in about a third
of terms if `m` and `s` were known exactly, and more often when they come from a few terms. The limit on
students removes most of these. No false-alarm rate is claimed, and no adjustment is made for the number
of courses checked. A course on a list deserves a look. It has not been shown to have changed.

`m` is a mean of past terms, not a forecast. A course that grows every year will often be listed as a
bump, and that growth is expected. For an estimate of what a course will need, see
[Projections](projections).

## Worth a look {#worth-a-look}

A course can be on several lists. It is shown once for each campus, under the first pattern that fits,
in a fixed order: fewer students with full sections, students waiting, more students with full sections,
and so on down to courses that are usually full. Nothing new is calculated.

## Next term's demand {#next-term}

For each course on the Bumps list, we take the courses its students were in the following fall or
spring, in the two most recent terms that have one, and average the number of students. The thirty
courses with the most are listed. Courses with many more drops than usual are listed too, because some
of those students will take the course again. These are past counts. They are not a forecast.
