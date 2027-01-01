---
title: Low Enrollment
parent: Methods
nav_order: 17
---

# Low Enrollment: Methods

How the two lists on the Low Enrollment page are made. Nothing on this page is a statistical test. A
class or course is listed by comparing one number with a minimum you can change.

1. TOC
{:toc}

## Classes at or near the minimum {#sections}

**Data.** The class schedule: every active section in the chosen term, except courses on the excluded
list (`excluded_courses.csv`, such as independent study).

**The number compared.** The size of the class: the section's own enrollment or, for a crosslisted
class, the total over all the codes it is listed under. Enrollment is the count on the latest schedule
download, so it falls as students drop.

**One row a class.** A crosslisted class is listed once, on its primary section when the filters
include that section and otherwise on the first of the sections they do include. The row names every
active section of the class with that section's own enrollment. The sections are read from the whole
schedule, so one in another department or at another level is named whatever the filters. A class is
the registrar's crosslist code within a term: a class with sections on two campuses is one class, and
each section is named with its campus. The cards count classes, and a class's students once.

**The minimum** depends on the level of the course: lower division, upper division, a class listed as
both undergraduate and graduate, or graduate.

A class is listed when it is at most 1.25 times its minimum:

| Class size, as a share of the minimum | Color |
|---|---|
| under 50% | red |
| 50% to under 75% | yellow |
| 75% to 100% | blue |
| over 100%, up to 125% | green |

**Earlier terms** are the course's last four terms on the same campus. They are shown for context and do
not affect the list.

In code: `get_low_enrollment_courses()` in `R/branches/enrl.R`, `crosslist_class_listings()` in
`R/branches/crosslist-classes.R`, `R/features/low-enrollment.R`.

## Before registration opens {#schedule-check}

When a term has a schedule and no registrations, the list is based on history. For each scheduled
course on each campus, the page averages its enrollment in up to four earlier terms of the same
season. A course is listed when the average is less than its minimum plus 5 students, or when it has no
history in that season.

| Average, as a share of the minimum | Color |
|---|---|
| under 50% | red |
| 50% to under 75% | yellow |
| 75% to under 100% | blue |
| 100% or more | green |
| no history | gray |

**Trend** is the direction of a least-squares line through those terms. With at most four terms it is a
description, and it is not tested against chance.

**Limits.** An average of one or two earlier terms is weak evidence. *# Terms* gives the number used. A
renumbered course keeps its history only when the change is on record in `course_code_history.csv`.

In code: `get_enrollment_concerns()` in `R/branches/enrl.R`.
