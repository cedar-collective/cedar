---
title: College
parent: Methods
nav_order: 16
---

# College: Methods

The College page shows one college's line from each of several other pages. Nothing is counted here
that is not counted there. The two parts of the page count different students, and the numbers of one
cannot be compared with the numbers of the other.

1. TOC
{:toc}

## The students whose major is in the college {#students}

| Chart | What a point is | Counted as on |
|---|---|---|
| How many there are | students enrolled that term whose first major belongs to the college, by student level and home campus | [Enrollment: majors](enrollment#majors) |
| How many came back | first-time students in their 1st, 2nd, 3rd or 5th semester: the share enrolled the next fall or spring | [Retention](retention#coming-back) |

A major's college comes from `programs.csv`, the list that gives each program one department and
each department one college. A pre-major belongs to the college of the major it leads to. Second
majors, minors and concentrations are not used.

## The college's courses {#courses}

| Chart | What a point is | Counted as on |
|---|---|---|
| Students in its courses | registrations at census, by course level | [Enrollment](enrollment#three-counts) |
| Students in its Gen Ed courses | registrations at census, by Gen Ed area | [Enrollment](enrollment#three-counts) |
| DFW in its lower-division courses | the DFW rate of the attempts in them | [DFW Rates](dfw-rates#rate) |
| How they are taught | attempts by delivery | [Course Formats](course-formats#share) |

A course's college is the college of its subject, from `subjects.csv`, whoever takes it. Registrations
are not students: one student in two of the college's courses is counted twice.

**Gen Ed** uses the current list for every term. A course listed in two areas is counted in the first.

**Trends** use the [shared rule](statistics#trends). For a count `N`, one term's standard error is
`√N`, which is the Poisson assumption. Enrollments vary more than that, so the rule mostly depends on
how far the terms are from the fitted line.

In code: `R/features/college-page.R`, `R/cones/census-enrollment.R`.
