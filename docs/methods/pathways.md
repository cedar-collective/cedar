---
title: Pathways and Gen Ed
parent: Methods
nav_order: 19
---

# Pathways and Gen Ed: Methods

How the numbers on Pathways and Courses > Gen Ed are defined and counted. Nearly everything here is a
description of one group of students. Where two groups are compared, the section says so.

1. TOC
{:toc}

## The group of students {#population}

A group is chosen by major code. A student is in it if any of those codes was ever one of their
programs. Two programs with the same name but different codes are different programs. A program whose
code was changed is followed under both codes, and a pre-major belongs with the major it leads to.

**What became of them.** Each student gets the first of these that fits:

| Order | Outcome | Definition |
|---|---|---|
| 1 | Still in it | has one of the majors (or a pre-major for it) in the newest term |
| 2 | Graduated | awarded a degree in it within about a year of their last term in it |
| 3 | Switched | had declared it, then declared another program or stayed enrolled without it |
| 4 | Chose another major | was only ever a pre-major, and later declared something else |
| 5 | Never declared | was only ever a pre-major, and never declared any program |
| 6 | Left | had declared it, and none of the above fits |

*Left* is what remains. It includes degrees that were not recorded and students who transferred away, so
it is an upper bound.

**The edges of the records.** The records begin in a given term, so some students were already here, and
we cannot see what they did earlier. Others are still enrolled and have no outcome yet. The page gives
both numbers, and each view below says whether it leaves them out. Courses a student took after they left
the program are not attributed to it.

## Courses by term {#courses-by-term}

Each cell is a course and a step, usually a term here or a classification.

```
share = students in the group who took the course at that step ÷ students in the group who reached that step
```

Taking a course means being registered in it at the end, or withdrawing from it late. A student who takes
it twice counts in each step where they took it. The denominator falls from left to right as students
leave or graduate, or have not had the time yet. So a higher share in a later column can come from who is
left. A column needs 20 students and a cell needs 10.

## When they take each course {#course-timing}

A similar share, with the courses in order of when they are taken. Here a student must still be registered
at the end. One who withdrew did not take the course. The step can be measured four ways:

| Step | How it is worked out | Who is left out |
|---|---|---|
| Classification | first term here, then the registrar's classification at the end of the previous term | terms with no earlier report on file |
| Credits attempted, all | credits attempted here before the term, plus transfer credit | students whose credits we cannot add up from the start |
| Credits attempted, here | the same without transfer credit | the same |
| Term | 1 is the first term we see the student enrolled. A term away does not count, and summer belongs to the spring before it | no one, but students who were here before the records begin look newer than they are |

Credits are added up from the class lists term by term. The registrar's own totals are not used, because
they are stamped with the value on the day of the download onto every earlier term
([field reliability](../developers/field-reliability)).

## Roadblocks {#roadblocks}

**Question.** In which courses does a [DFW](dfw-rates#rate) go with leaving more often for these students
than for other students?

Each student counts once for each course and campus, at their first try in our records. *Gone* means not
enrolled anywhere at the university in the next fall or spring, and no degree that term. A try whose next
semester is not complete is left out.

```
gap (these students)  = % gone after a DFW − % gone after passing
gap (other students)  = the same, for everyone else in the course
excess gap            = gap (these students) − gap (other students)
impact                = excess gap · number of these students with a DFW     (only when positive)
```

A course needs 10 of these students and 5 with a DFW, unless changed. The table is sorted by impact.

**Significance.** For each group of students the cone also runs a chi-squared test (with Yates's
correction) of gone after a DFW against gone after passing, when each outcome has at least 5 students.
The page does not show it, and it is not a test of the excess gap, which is a difference of two
differences. The excess gap has no test on the page. Its standard error, for an analyst who wants one,
is

```
SE = √( p₁(1−p₁)/n₁ + p₂(1−p₂)/n₂ + p₃(1−p₃)/n₃ + p₄(1−p₄)/n₄ )
```

over the four groups: DFW and pass, for these students and for others. With 5 students in a group the
first term alone can be more than 20 points. Many courses are compared at once, so some will have a large
excess gap by chance.

**What it does not show.** A student who is about to leave often fails their courses on the way out. The
gap includes that.

## Changes of major {#major-changes}

**Entering.** A student enters in the first term their record has one of the chosen majors. Students who
already had more than 30 attempted credits here when first seen in the major are left out of the cards
about entering.

**Semester by semester after entering.** For each step `k`, the students whose `k`-th fall or spring
after entering is complete in our records are put in one place: still in the major, enrolled in another
major, enrolled with no major on record, awarded a degree, or not enrolled.

```
share at step k = students in that place ÷ students whose step k is complete
```

The places add to 100% at each step. The students differ from step to step, because recent entrants are
only in the first ones. *Not enrolled* is that semester only, and some of these students come back.

**What it does not show.** This is not a survival curve: a student can leave the major and return to it.
No test is made between the groups.

## Gen Ed {#gen-ed}

**Graduates' Gen Ed.** A graduate is counted if their whole time here can be seen: their first
enrollment is after the records begin and before their degree, and the degree was awarded. This is every
such graduate and not a sample, so there is no sampling error. The limit is who is left out. Graduates
who took longer are more likely to have started before the records begin, so the early years hold mostly
students who finished quickly.

```
% of graduates = graduates who took the course at least once ÷ graduates counted
```

Only courses taken here are counted. A graduate who brought Gen Ed credit shows fewer courses. We do not
see which requirement a course was used for.

**When they took them.** Each graduate is placed once for each course, at the point they took it. Each
cell is out of all the graduates counted, so a row adds up to the course's share. A column needs 10
graduates who reached that point, and a cell needs 3.

**From a Gen Ed course to the major.** A student is *eligible* if, when they took the course, they had
never been a major or pre-major in the department. They *entered* if they became one in a later term.

```
Entry % = entered ÷ eligible
```

The last term used is one regular term before the last complete one, so that everyone has had at least
one semester to enter. A student from an earlier term has had longer, so a course offered mostly in
early terms has an advantage. Students who already meant to major may choose the course for that reason.
The rate describes where majors come from. It does not show that a course recruits them.
