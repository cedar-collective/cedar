---
title: Course Pairs
parent: Methods
nav_order: 15
---

# Course Pairs: Methods

How each number on Courses > Course Pairs is defined, counted and compared. The same comparison is
used for one course on Course Dynamics > Other Courses, with a lower bar. The shared rules are on
[Comparisons and Significance](statistics).

1. TOC
{:toc}

## The comparison {#the-comparison}

**Question.** For a course A and another course B: did the students who took both in the same term
have a higher or lower [DFW rate](dfw-rates#rate) in A than similar students who took A without B?

**Data.** Every graded or late-withdrawn attempt, on one campus, through the last term with grades. Each
pair is looked at twice, once for the rate in A and once for the rate in B. A course and its own lab
or second half (codes that differ only in the last letter) are not a pair.

**Cells.** A cell is a course, a campus, a term and one range of GPA:

| Students | Range of |
|---|---|
| with a GPA from earlier terms here | that GPA: below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher |
| with none yet (nearly all in their first term) | high-school GPA, with "none on file" as its own range |

The two kinds of student are never compared with each other. A student whose earlier grades are not
all in the data is left out.

**Method.** [Direct standardization](statistics#matching). In cell `c`, `n_c` students took both, and
`r_c` is the DFW rate in A of those who did not take B:

```
expected = Σ n_c r_c ÷ N            N = Σ n_c, over cells with at least one student without B
actual   = the DFW rate in A of the N students who took both
gap      = actual − expected
z        = gap ÷ √( expected · (1 − expected) ÷ N )
```

**A pair is checked** when `N` is at least 30. **It is listed** when all three hold:

1. `|z|` is at least 3.
2. The gap goes that way in at least three terms. A term counts when 5 or more students took both.
3. It goes that way in more than half of the terms that count.

**Expected by chance.** With `m` pairs checked, condition 1 alone would pass about `0.00135 m` on each
side if no pair differed. The page shows that number. Conditions 2 and 3 lower it by an amount that is
not computed.

**The order** is `N × gap`, the number of DFW grades the gap adds up to.

**Without students who passed nothing.** Some students had two or more graded courses in a term, on any
campus, and passed none. The same comparison is made without them, in both groups, and the same three
conditions are applied again.

**Limits**

- The standard error treats the expected rate as known. Where few students took A without B, the
  expected rate is itself uncertain, and `z` is too large. There is no minimum for the number of
  students without B in a cell.
- Attempts are treated as independent. Students who take the same two courses together may also share
  a section, a program or an instructor.
- Conditions 2 and 3 use the sign of each term's gap and not its size.
- Four ranges of GPA leave differences within a range.
- Two courses taken together can mark a program, a placement or a heavy schedule. The gap does not
  show that one course makes the other harder.

In code: `R/cones/course-pair-dfw.R`, `R/features/course-pairs.R`.

## One pair in detail {#one-pair}

| View | First group | Compared with |
|---|---|---|
| By group | the group's students who took both | the same group's students who took A without B, in the same cells |
| With a third course | students who took A, B and C | A's students who did not take both B and C |

A group needs 20 students who took both, and a third course 30 who took all three. These views divide the same students more finely and no
condition is applied to them, so more of what they show is chance.
