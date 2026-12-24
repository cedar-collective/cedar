---
title: Holds
parent: Methods
nav_order: 12
---

# Holds: Methods

How each number on Bird's Eye > Holds is defined, counted and compared. The rules shared with other
pages are on [Comparisons and Significance](statistics).

1. TOC
{:toc}

## The holds report {#the-report}

**Data.** The university's holds report, downloaded once a term. Each download lists every hold its
students had in the ten years before the day of the download, including holds that have ended. One
row is a student, a hold code, a start date and an end date.

**One record per student.** A student's holds are read from the latest download they are in. A hold
that was in an earlier download and is no longer listed is left out and counted.

**What a hold stops** is not in the report. `hold_codes.csv` records, for each code, whether it
stops registration, what kind of hold it is, and where the answer came from. A code with no answer
is *undecided*. It has its own group and is never treated as harmless.

In code: `R/branches/holds.R`, `R/lists/hold_codes.R`.

## Who is counted {#who-is-counted}

**The students** are student-terms: a student at the chosen level enrolled in a fall or spring `t`,
with no degree that term, whose next regular term `t+1` is complete in the data, and for which the
day registration opened is known. A student with several terms is counted once in each.

**The day registration opened** for `t+1` is the first day on which at least half as many students
registered for the first time as on that term's busiest day before classes began. The date of a
registration is the earliest status date on the courses a student is still registered in. Banner
keeps only the latest status date, so a student who drops and adds a course again appears to have
registered later than they did.

**The holds in force** are those that had started by that day and had not ended before it.

**One group for each student-term,** the first that applies:

1. a hold that stops registration
2. an undecided hold
3. a step, such as advising or orientation
4. only holds that do not stop registration
5. no hold

**Came back** means enrolled in `t+1` on any campus
([the definition](retention#who-is-counted)).

**Left out:** students who withdrew from every course in `t`. They have
[their own section](#withdrew-from-everything). The dialog lists every other reason, each student
counted under the first that applies.

In code: `holds_next_term_population()` in `R/branches/holds.R`.

## When they registered {#registering-late}

This reads only the student-terms that came back, because a student who did not return has no
registration date.

| Part | The student's first registration was |
|---|---|
| First week | by the 7th day after registration opened, including priority registration |
| Later | after that, and more than 30 days before their first class |
| Last 30 days | in the 30 days before their first class |
| After it began | on or after the day of their first class |

The first class is the earliest start date among the sections the student is registered in, so a
student with only second-half courses has a later one. *Registered late* is the last two parts
together.

**When the hold ended** uses the last of the student's holds of that kind to end. **Within a week of
it** counts days from that date to the first registration.

**The ± after a gap.** At a Glance's *Registered late* gap, students with a hold that stops registration
against students with no hold, has after it how far chance alone could move it: two standard errors for
[two rates](statistics#two-rates), from the two groups' counts that term. A gap smaller than its ± could
be chance.

**Limits.** These are shares of students who came back. They leave out anyone a hold kept from
registering at all. A gap larger than chance does not show that the hold made a student late.

In code: `R/branches/registration-dates.R`, `R/cones/holds-clearing.R`.

## Registering late and the term's grades {#late-grades}

**Data.** The students above whose new term has grades, and every course they were graded in that
term on any campus.

```
DFW rate = 100 × attempts ending in a D, an F, another grade that does not pass, or a late withdrawal
               ÷ all graded or late-withdrawn attempts
```

The unit is an attempt, not a student. A bar needs 20 students.

**Similar GPA** shows the same rates within one range of GPA entering the term: below 2.5, 2.5 to
2.99, 3.0 to 3.49, 3.5 or higher. The GPA is computed from grades before the term.

No test is applied. The courses of one student are not independent, and the students were not
assigned to register early or late.

In code: `get_holds_late_outcomes()` in `R/cones/holds-late-outcomes.R`.

## Similar students {#alike}

The comparison asks how often students with a hold came back, compared with students with no hold who
had a similar GPA and a similar number of credits. The method is
[direct standardization](statistics#matching).

| | |
|---|---|
| First group | students with a hold that stops registration |
| Comparison group | students with no hold |
| Cells | GPA entering the term (four ranges, and "no GPA yet") × credits entering the term (under 30, 30 to 59, 60 to 89, 90 or more) |
| Weight | the students with a hold in each cell |

The comparison over all terms pools them. The comparison on At a Glance is made within each term, so
its cells are smaller and more students are left out.

**The second comparison group.** Students whose only holds do not stop registration are compared with
students with no hold in the same way. Most of these holds are for money owed. If their gap is about
the same size, the gap goes with owing money, and not only with being stopped from registering.

**Uncertainty.** Each card's gap has after it, as its ±, how far chance alone could move it: two of the
standardized gap's standard errors over the cells used (the [matching](statistics#matching) error). A gap
smaller than its ± could be chance. At a Glance gives the same for each term's gap. The rows
below the cards show each cell's rates with a [95% range](statistics#chance-range).

**Limits.** Credits entering the term are credits attempted here, not counting courses a student
withdrew from, plus transfer credit. Students whose earlier terms are not in the data are left out.
Nothing about money, work or family is in the records. The gap is not an estimate of how many
students would return if holds were lifted.

In code: `get_holds_return()` in `R/cones/holds-return.R`.

## By code and by office {#by-code-and-office}

The same students and the same definition of coming back, grouped by each hold in force. A student
with two codes is counted under both, so the rows add to more than the number of students. Within an
office, a student is counted once, by the most restrictive hold the office placed.

**Registered while it was on** is the share of returning students whose first registration date is
before the hold's end date. Registration dates can be later than the true ones, so the share is a
lower bound.

Rates are not adjusted and not tested. Codes with few students vary a great deal by chance.

## Term by term {#trends}

Each group's rate in each term, with the [shared trend rule](statistics#trends). Fall and spring
terms are fitted separately. *Steady* and *up and down* are separated by the spread of the terms
around the fitted line: under 5 points is steady. That needs four terms.

## Students who withdrew from everything {#withdrew-from-everything}

Student-terms enrolled in `t` that withdrew from every course after the census date. A student who
dropped every course before census was never enrolled.

**Which came first.** The earliest hold of the student's group is compared with the first and last
dates of their withdrawals: before the first, between them, or after the last. Percentages are out
of the students whose withdrawals have dates.

They are kept out of every other number because some holds follow from withdrawing, such as money to
be returned. Including them would mix a possible cause of leaving with a result of it.
