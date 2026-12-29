---
title: Dept Dashboard
parent: User Guide
nav_order: 1
---

# Dept Dashboard
{: .fs-9 }

**A current-term snapshot of department course activity**
{: .fs-6 .fw-300 }

---

The Dept Dashboard gives a quick read on current-term course activity. Select a department and term, then click **Gather Data**. The goal is to make visible what is different in the term you pick, with enough historical context to decide what deserves a closer look.

{: .note }
The dashboard is about **one term's course activity** — who is in your sections, how enrollment compares to prior years, and what's changed. For multi-year program trends — declared majors, degrees awarded, credit hour history, DFW rates — use [Dept Trends](department-reports).

---

## Getting started

Select **Campus**, **Department**, and **Term**, then click **Gather Data**. A progress bar with an estimated load time appears while data is assembling.

---

## Headcount

{% include definition-summary.html id="dashboard-headcount" %}

Under the cards, a strip says what they count in the same words the [Headcount](headcount) tab uses: majors and second majors in the selected term, every campus (the campus control does not apply), assigned by the program's own department, and how many pre-majors are included. Where the two disagree for a department, the strips show why.

After Gather Data, the strip under the filters lists the codes behind the department, each program with its name: course subject codes, program codes, and pre-major codes. They are the rows the institution mapping files assign it, the same block Dept Trends and Headcount show.

The cards show undergraduate and graduate program counts with the comparison
terms labeled on the display. Use the course activity sections below for the
students taking departmental courses.

---

## Enrollment Signals

The department's courses that look unusual in the term chosen above, each course set against its own earlier terms of the same season. It is the section the [College](college#the-term-section) page opens on, read here for one department, on the campus and in the term picked on the dashboard.

**The cards** are six lists: more students than usual (**Enrollment Bumps**), fewer (**Enrollment Dips**), students still waiting for a seat (**High Waitlists**), full classes (**Saturation**), and more early drops or late drops than usual (**Early Drops**, **Late Drops**). Each card gives the number of courses on its list and the three with the most students behind it. Press a card and its list opens under the cards; press it again to close the list. A list has no Term or College column, since every row is the term and the department picked above; **Part of term** reads Full term, First half, Second half or Intersession.

**Worth a Look** takes every course on any list once and places it on one of four charts (short of seats, demand moving, more drops than usual, fuller than usual): left to right, its students against its usual number; bottom to top, how much of its seats are taken. The list behind each chart is folded under it. A fifth chart, **Saturation, Term After Term**, shows the courses near full in at least two earlier terms of the same season, whether or not they are on another chart ([how to read it](college#saturation-term-after-term)).

The dashboard lists smaller departures than the College page does, because a department has fewer courses to look through. A course is on **High Waitlists** once three students are waiting for a seat; each count links to the [Waitlists](waitlists) page, which lists every course with anyone waiting. The thresholds in use are stated in the section's **How this is counted**.

An early drop comes before the drop deadline and leaves no grade. A late drop comes after it and is a withdrawal. Before census, a course's count is the students registered so far, and the section says so.

A course on a list is unusual for itself. The list does not say why.

---

## New courses and missing courses

**New Courses** — courses whose number has never appeared in the department's section history, or that are returning after a long absence. For topics courses (T: prefix), each distinct title counts as new even if the course number has run before. Topics rows also show a *slot average* — the average enrollment across all prior offerings under that course number — so you can judge whether the topic is drawing normally.

**Missing vs. two years ago** — courses that ran in the same season two years ago but are not scheduled in the term you picked. Each row shows the course's recent enrollment history (last 1–3 prior offerings with counts). Missing courses may be worth checking when they are part of a regular sequence or expected rotation.

Recent enrollment history is shown as counts first, then terms: `28, 31, 25 (Fa23, Sp24, Fa24)`.

---

## Recurring topics courses

Topics courses (T: prefix) running in the term you picked that have been offered at least twice before under the same course number. Shows current enrollment alongside recent prior offerings. Useful for identifying which rotating topics draw consistently and might warrant a permanent course number.

---

## Where your majors also study / Who minors here

Two side-by-side donuts:

**Where your majors also study** — minors declared by currently enrolled students whose home major is in this department. Shows where your students are investing time outside your courses — useful for identifying cross-listing opportunities, interdisciplinary partnerships, or advising coordination with high-overlap departments.

**Who minors here** — home majors of students who have declared a minor in this department. Surfaces which programs send students here as a secondary interest, useful for identifying curricular partners and advising outreach targets.

Both reflect the current term's declared programs.

---

## Credit hours by level

A multi-year trendline of student credit hours (SCH) generated by the department's sections, broken out by course level (lower division, upper division, graduate). The shared definition below states which credits count; for detailed analysis, see Credit Hours in [Dept Trends](department-reports).

{% include definition-summary.html id="credit-hours" %}

---

## Student composition

Donut charts and data tables showing the major and class-standing breakdown for students currently enrolled in the department's lower- and upper-division sections. Answers: what fraction of the students in your courses are your own majors, and what year are they? This can provide context for curriculum design, prerequisite policy, and advising conversations.

---

## Where to go next

The dashboard is a current-term snapshot. For historical analysis, there are dedicated tools for each of these questions:

| Question | Where to look |
|---|---|
| How many declared majors do we have? How has that changed over five years? | [Dept Trends](department-reports) → Headcount |
| What is our credit hour production history? Who are our students by major? | [Dept Trends](department-reports) → Credit Hours |
| How have degrees awarded changed over time? | [Dept Trends](department-reports) → Degrees |
| How has the mix of new entrants (freshman, transfer, continuing) shifted? | [Dept Trends](department-reports) → Demographics |
| Which of our courses do students take again after a D, F or W? | [Repeated Courses](repeated-courses), linked under Course Activity and set to the department |
| How do DFW rates compare across instructors? | [Dept Trends](department-reports) → DFW (password required) |
| How has enrollment trended for a specific course over many years? | [Course Dynamics](course-reports) |
