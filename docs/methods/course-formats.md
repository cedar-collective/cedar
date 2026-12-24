---
title: Course Formats
parent: Methods
nav_order: 14
---

# Course Formats: Methods

How each number on Courses > Course Formats is defined, counted and compared. The trend rule and
direct standardization are on [Comparisons and Significance](statistics).

1. TOC
{:toc}

## Formats and shares {#share}

**The unit is an attempt:** one student in one course on one campus in one term, with a grade or a
late withdrawal. One level of course and one type of term at a time.

**A format has two parts,** both from the class schedule:

| Part | Source | Values |
|---|---|---|
| Length | the part of term the section is listed in | full term, half term, intersession and so on |
| Delivery | the section's delivery code | in person, online, hybrid |

`section_formats.csv` gives the meaning of each code. A code that is not in it is *Not classified*,
and is counted and shown.

**Sections left out.** Some sections are kept for the students of an accelerated online program,
who take their courses in their program's own sections, on its own calendar. Their program, not
the student, picks the kind of section, so every number on the page leaves these sections out
(`section_formats.csv` marks their code `program_only`: at UNM, the delivery code `MOPS`). The same
course's sections open to everyone stay, and so does a student of such a program who takes one of
them. The scope bar gives how many attempts and sections were left out.

`share = the format's attempts ÷ all attempts that term`. The table of students by format is
read down (each format adds to 100%), and the table of colleges across (each college adds to 100%).

**Limits.** The delivery code says how a section was scheduled, which may not be how it met.

In code: `R/branches/section-formats.R`, `R/features/course-formats.R`.

## Majors by format {#majors}

**The unit is an attempt,** as above, in the latest term read. Each attempt is set under the student's
primary major for that term (`cedar_student_terms$primary_major_code`); a pre-major is a group of its
own, and a student with none on record is *No major on record*.

For each kind of section other than the usual one (full term; in person):

```
share           = the major's attempts in the kind ÷ all attempts in the kind
usual share     = the major's attempts in the usual kind ÷ all attempts in the usual kind
difference      = share − usual share, in points
```

A major with fewer than 10 attempts in the kind is counted in *All other majors* there, on both
sides, so each share column adds to 100%. A kind with fewer than 30 attempts that term, or with no
major of 10 attempts, is not shown, and nor are sections whose code is *Not classified*. The chart
draws the ten majors with the most attempts.

**Limits.** The major is the student's, not the course's. A difference in shares says who is in a
kind of section, not why they chose it.

In code: `R/features/course-formats-view.R` (`course_format_major_table()`).

## Rate by format {#rate}

The [DFW rate](dfw-rates#rate) of each format's attempts, with the [shared trend rule](statistics#trends).
A term needs 30 attempts in the format to count, and a trend needs four such terms.

These rates are not adjusted. The formats hold different courses and different students.

## The same course, taught two ways {#same-course}

**Question.** Among students in the same course and term, and alike in the things matched, is the DFW
rate in one format different from the rate in the usual one? The usual formats are the full term and in
person.

**Data.** Courses taught both ways in the same term. By length, a course is compared within the
campus that taught it. By delivery, the online campus and the main campus are put together, because
online sections are taught by a campus of their own.

**Method.** [Direct standardization](statistics#matching), with the usual format as the comparison
group. A cell needs 10 attempts in the usual format.

| Step | Matched on |
|---|---|
| 1 | nothing: the two rates as they are |
| 2 | the course and the term |
| 3 | and where the student stood when the term began (classification, with a first term here as its own group) |
| 4 | and the GPA the student came in with (four ranges, "none yet" and "not on record") |
| 5 | and the other part of the format |

The card shows the last step that keeps at least half of the format's attempts. If no step from 2 on
does, it shows step 2 and says so.

### Term by term

The gap at step 2, for each term. Cell `c` is a course in that term, with `n` attempts in the format and
`m` in the usual one:

```
gap = Σ n_c p_c ÷ N − Σ n_c r_c ÷ N                        N = Σ n_c
SE  = √( Σ n_c p_c(1 − p_c) ÷ N²  +  Σ (n_c ÷ N)² · r_c(1 − r_c) ÷ m_c )
```

The standard error includes the chance error of both groups. The trend uses this error with the
[shared rule](statistics#trends), on terms with at least 30 attempts. The table gives twice it as
the ± after each term's gap, a gap smaller than its ± being one that could be chance
([statistics](statistics.md#two-rates)); so do the steps of matching, each over the cells it keeps, and
the card, at the step it reads.

### By standing and GPA coming in

The gap at step 2 again, with a group of students in the term's place. A cell is a course in a term
among one group, and the usual format's rate in the cell is that group's own. The groups are read one
kind at a time: where the student stood when the term began (classification, with a first term here as
its own group), then, separately, the GPA the student came in with (four ranges, "none yet" and "not
on record"). The standing rows hold the same cells as step 3 and add up to its attempts; the GPA rows
are matched on the course and the GPA range only, not on standing as step 4 is. The ± is twice the
standard error above. A group with fewer than 30 attempts in courses taught both ways shows its count
and no rate. Each group is tested on its own with no correction, so about one group in twenty with no
difference would show a gap larger than its ±.

### Course by course

For each course, the terms when it was taught both ways are added together. The ± after its gap is two
standard errors of the difference between the two rates, as on every page
([statistics](statistics.md#two-rates)):

```
SE = √( p₁(1 − p₁) ÷ n₁  +  p₂(1 − p₂) ÷ n₂ )        ± = 2 · SE; could be chance when |gap| ≤ ±
```

Until 2026-12-23 this table used a pooled error at 1.96 and said *Beyond chance*: Yes or No.

Each format needs 20 attempts. The students are not matched here, and the terms are not weighted, so a
course that moved from one format to the other over the years may show a change over time as a gap
between formats. The test is made once per course with no correction, so about 5% of courses with no
difference would pass.

**Limits.** Attempts are treated as independent, although a student has several and the students in one
section share an instructor. The true errors are larger than the ones given, most of all for a course
with one section in a format. Students choose a format, and the reasons are not in the records. The
gap is a difference between similar students and not an effect of the format.

In code: `R/cones/course-format-comparison.R`.
