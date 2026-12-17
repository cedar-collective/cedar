---
title: Methods
nav_order: 7
has_children: true
---

# Methods

These pages are for analysts who want to check how CEDAR arrives at a number. Every section of the
app has a **How this is counted** link that gives the short version in everyday words. The pages here
give the full version: the records used, who is included, the formula, the comparison or test, and
what the result cannot show. The two are meant to agree. If they do not, that is an error, and we
would like to hear about it.

1. TOC
{:toc}

## The records {#records}

CEDAR reads reports exported from the university's student system. It does not collect anything
itself, and it keeps one copy of each term: the latest one downloaded.

| What it holds | One row is | In the app's words |
|---|---|---|
| **Class lists** | one student in one course in one term, with their registration status, the date that status was set, and the final grade once posted | registration records, grades |
| **Class schedule** | one section in one term, with its campus, meeting dates, delivery, seat limit and instructor | the schedule |
| **Program records** | one student's major, minor or other program in one term, with student level, classification and how the student was admitted | program records |
| **Degree records** | one degree awarded, or applied for, with its program and term | degrees |
| **Holds** | one hold on one student's account as of the day the report was run | holds |

Names are never used to count. Each student has an internal identifier, and a student who appears in
several rows is counted once unless a page says it counts registrations or grades.

The tables built from these records, and every column in them, are described in the
[data model](../developers/data-model).

## The path from records to a number {#path}

Most pages take the same steps.

1. **Choose the students or courses.** The filters at the top of the page set the terms, campus,
   level and college. Courses are grouped by the campus that taught them. Students are grouped by
   their home campus. These are different things, and each page says which it uses.
2. **Decide who was there.** A student counts as *enrolled* in a term if they were still registered in
   at least one course at the end, or withdrew after the census date. Waitlisted students and students
   who dropped before census are not enrolled.
3. **Record what happened.** Each attempt at a course is put in one category, once, when the data is
   refreshed (see [course outcomes](#outcomes)). Each student in each term is checked for whether they
   were enrolled in the next fall or spring.
4. **Count, and divide.** A count on a page is a count of those rows. A rate is one count divided by
   another, and the page says what it is out of.
5. **Compare.** Where a page says one number is higher, rising or unusual, it uses one of the rules on
   [Comparisons and Significance](statistics).

## Course outcomes {#outcomes}

Every attempt with a grade, and every late withdrawal, is in exactly one category:

| Category | What it contains | In the DFW rate |
|---|---|---|
| Passed | A+ through C, and CR | in the denominator |
| Did not pass | C−, D grades, F, I, NC, NR, P, S and any grade the list does not recognize | numerator and denominator |
| Late withdrawal | registration status DG or DW, or a grade of W | numerator and denominator |
| Early drop | registration status DR or DD, before census | left out, counted separately |
| Audit, or no grade posted | AUD, or a blank grade on a student still registered | left out |

```
DFW rate = (did not pass + late withdrawals) / (passed + did not pass + late withdrawals)
```

Two choices here matter to an analyst. A C− does not pass by default, so the rate is the share of
attempts that ended below a C or without a grade that counts. P and S are not in the passing list, so a
course graded pass/fail shows a high DFW rate for that reason. Pages that let you count C− and D as passing have a switch that says so. The category
lists are in `R/lists/grades.R` and the rule is `classify_enrollment_outcomes()` in
`R/trunk/utils.R`.

## Which terms are shown {#terms}

A term that is still in progress looks like a loss: students who have not registered yet appear to have
left, and grades that are not in yet appear to be missing. So each kind of question has its own last
term, worked out from the data when the app starts.

| Question | Last term used |
|---|---|
| Who was enrolled, and did they come back? | the last term whose class list was downloaded after the term's registration had settled |
| What grades were earned? | the last term with grades posted |
| Who finished? | the last term with degrees posted |

A student whose next term is past the last complete one is left out of a return rate and counted
separately. They are never counted as having left. The full rules are in
[right edges](../developers/right-edge-policy).

## When the count is made {#when}

No enrollment figure in the data was frozen on a given day. We rebuild them from each registration's
final status:

| Point in the term | How it is rebuilt |
|---|---|
| First day of class | registered on or before the section's first day, plus anyone who dropped after it |
| Census | still registered, plus late withdrawals |
| End of term | still registered |

The limits of each are described in [enrollment measures](../developers/enrollment-measures).

## What these pages do not do {#limits}

- They do not show that one thing caused another. CEDAR holds no experiments. Students choose their
  courses, and the reasons are mostly not in the data.
- They do not predict what an individual student will do.
- They hold no record of financial aid, advising, work, or coursework at other institutions beyond
  the credit that was transferred in.
