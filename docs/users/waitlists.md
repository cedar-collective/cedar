---
title: Waitlists
parent: User Guide
nav_order: 12
---

# Waitlists
{: .fs-9 }

**Students waiting for seats in full courses**
{: .fs-6 .fw-300 }

---

Waitlists inspects students on course waitlists by course, declared program, and student classification. It lives under **Courses → Waitlists** and can also be opened from the High Waitlists list on College and the Dept Dashboard.

The tab is best for checking where demand is visible in Banner waitlist records. It should not be read as total unmet demand: students who wanted a course but never joined or remained on a waitlist are not visible here.

---

## Filters

Set the filter stripe, then click **Inspect Waitlists**.

| Filter | What it controls |
|---|---|
| **Campus / College / Department** | Limits courses included in the inspection. |
| **Level** | Limits by course level. |
| **Term** | Accepts exact term codes or term-type values. |
| **PoT** | Limits by part of term. |
| **Course** | Limits to one or more subject-course values. |

You must select at least a course or a term before running the inspection.

---

## Views

| View | What it shows |
|---|---|
| **Course Overview** | Unique waitlisted students per course. |
| **By Program** | Declared program codes for students waiting for each course. |
| **By Classification** | Academic classification of students waiting for each course. |

Course links can be used to re-run the Waitlists view for that specific course and term.
Those links also restore the source row's delivery campus, college, and
part of term, retain its course title, and replace any older Department or Level
selection with the source report's scope. The Course Overview should therefore
reproduce the linked count.

---

## Methodology Notes

{% include definition-summary.html id="waitlist" %}

Program and classification values come from student enrollment records. They are useful for context, but they may not fully explain why a student needs the course.

A course is counted across the codes it has carried. When the institution's code history records that one code succeeded another, students waiting under either code in a term are one course's waitlist, a student waiting under one code while registered under the other already holds a seat and is not counted, and the enrollment history includes the earlier code's terms. The Course column names the other code beneath the current one ("also SOC 371 (Spring 2020)"), and picking either code shows the course.

---

## Related Analyses

- [College](college) — courses with high waitlists, and the other lists of one term
- [Open Seats](open-seats) — courses with remaining capacity
- [Enrollment](enrollment-tab) — section-level enrollment and class-list detail
