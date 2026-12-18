---
title: Enrollment and Credit Hours
parent: Methods
nav_order: 20
---

# Enrollment and Credit Hours: Methods

How students, majors and credit hours are counted on the Enrollment page, the Department Dashboard,
Dept Trends and the Enrollment tab of Course Dynamics.

1. TOC
{:toc}

## Three counts of the same class {#three-counts}

The university's class lists hold one final status for each registration, with the date it was set. They
hold no list that was frozen on a given day. We rebuild three counts from them:

| Count | Formula | What can go wrong |
|---|---|---|
| First day | registered on or before the section's first class day, and not dropped by then | needs the date on every registration. A term downloaded without dates has no first-day count |
| Census (15th day of class) | still registered + late withdrawals | a student who added after census is included. A student dropped for another reason is not |
| Final | still registered | for a term in progress, this is the number so far |

```
census − final       = late withdrawals
first day − census   = early drops after class began − students who added after class began
```

Waitlisted students are in none of them. The number on the class schedule is a fourth count, taken on
the day of the download. It is close to *final* for a past term, and is not mixed with the others.

**Classes listed under several codes.** Each code has its own seat limit. A class's students and seats
are the sum over its codes, and it counts as one section, under the department that owns it.

**Fill** is the first-day count divided by the seats. *Near full* is 90% and *full* is 98%. At 98%, a
course with many sections is still full when a few scattered seats are open. A term with no first-day
count is not judged.

## Majors {#majors}

The count is students with one of the department's programs as their first or second major that term,
from the program records. Each student counts once. Comparisons use the same term one, three and six
years earlier, so that fall is compared with fall.

These are counts of everyone, so there is no sampling error, and no test is made. Small departments
change by a large percentage when a few students come or go. The university's official headcount is
taken on a set day and will differ.

## Credit hours {#credit-hours}

```
credit hours = Σ over students at census of the credits of the section they were in
```

A student who withdrew after census is included, because the hours were taught and counted. Hours
belong to the department that teaches the course, whatever the student's major.

**This term against the usual.** For each course level, this term is compared with the mean of the last
three terms of the same season. A level is listed when the difference is at least 25 credit hours and at
least 10% of that mean. These two limits were chosen so that the list is short. They are not a
statistical test, and with three earlier terms there is too little to estimate one.

**Against the college.** Each line is divided by its own first term and multiplied by 100, so both start
at 100. The lines compare growth, not size.

## Growing or shrinking {#growing-or-shrinking}

Three pages answer this in different ways. None is a test.

| Where | Rule |
|---|---|
| Enrollment, Trend Explorer | a least-squares line through the course's last six terms in the filters. Listed when the slope is more than one student a term |
| Dept Trends, Course Trajectories | the mean of the latest two terms minus the mean of the first two in the report. A course needs four terms. The ten largest each way are listed |
| Dept Trends, lines over all terms | no rule. The reader judges |

The slope counts terms offered, not calendar time, so a course offered every other year has its terms
treated as neighbors. If fall and spring are both in the filters, a seasonal course will have a noisier
line. With only a few terms, one unusual term can decide either rule. Each title of a topics course has
its own line.

For a rate, such as a DFW rate, the pages use a [tested trend](statistics#trends) instead.

## Where a department's majors take their courses {#majors-courses}

We take the students whose first major that term is the department's, and every course they were in, on
each campus that taught them.

```
share = those majors' registrations in a unit's courses ÷ all of those majors' registrations that term and campus
```

A course belongs to the department its subject is assigned to. A subject nobody has assigned has a row
of its own. A unit that taught fewer students than the page's minimum is added to the others like it,
and a term and campus with fewer majors than that has no point. Majors are required to take courses
elsewhere, so a low share says nothing about the department by itself.
