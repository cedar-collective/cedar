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

**Chance alone.** Beside each gap the page gives how far chance alone could move it: two of its
standard errors, `2 √( expected · (1 − expected) ÷ N )`, in points, with the expected rate taken as
known ([the page's convention](statistics#two-rates)). A listed pair is past three, so its gap is always
larger.

**Without students who passed nothing.** Some students had two or more graded courses in a term, on any
campus, and passed none. The same comparison is made without them, in both groups, and the same three
conditions are applied again.

**Against the other course's usual.** Students who get more D, F and withdrawal grades in all their
courses make the course they share sit beside many others on the list, each pair about as far above
similar students as those students usually are. So each pair is also set against how B's students do in
their other courses: one [Mantel–Haenszel](https://doi.org/10.1093/jnci/22.4.719) odds ratio over the
cells of B's other pairs (every other course they took that term on the campus, read as the course whose
rate is looked at), leaving out A and its lab or other half. In each such cell `i`, `a` took B and got a
DFW in the course, `b` took B and passed, `c` did not take B and got a DFW, `d` did not and passed, and
`n = a + b + c + d`:

```
OR_usual = Σ (a·d ÷ n) ÷ Σ (b·c ÷ n)
p_c      = logit⁻¹( logit(r_c) + ln OR_usual )      in each cell c of the pair
usual    = Σ n_c p_c ÷ N
past     = actual − usual
z        = (D − Σ n_c p_c) ÷ √( W + W² · V )        W = Σ n_c p_c (1 − p_c)
```

`D` is the DFW grades in A of the `N` who took both, and `V` the Robins–Breslow–Greenland variance of
`ln OR_usual`. Its sums, like the odds ratio's, add across cells, so leaving A's family out is a
subtraction. A pair is **past its usual** when `z` is 3 or more on the side of its list. The usual is
unknown when fewer than 30 of B's students' other attempts are in cells that hold a comparison, or when
either sum of the odds ratio is zero. The odds scale keeps every rate under 100%: a group twice as likely
to fail is more points above similar students in a course many fail than in one few do.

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
- A pair's usual is read from the same students' other courses. It leaves A out, but `z` treats the
  pair and the usual as independent.
- The usual assumes B's students are the same multiple of similar students' odds in every course. A
  group that does worse only in hard courses is past its usual in them, and short of it elsewhere.
- One pair in detail reads one course at a time and shows no usual.
- A retake counts like a first attempt, on both sides. Where students who take A without B are
  mostly retaking A (a lecture taken without its lab), they fail it more, the expected rate and the
  usual rise with them, and the gap reads larger than the pairing.

In code: `R/cones/course-pair-dfw.R`, `R/features/course-pairs.R`.

## One pair in detail {#one-pair}

| View | First group | Compared with |
|---|---|---|
| By group | the group's students who took both | the same group's students who took A without B, in the same cells |
| With a third course | students who took A, B and C | A's students who did not take both B and C |

A group needs 20 students who took both, and a third course 30 who took all three. These views divide the same students more finely and no
condition is applied to them, so more of what they show is chance. Each gap, term by term, by group and
with a third course, has its chance alone beside it, the same two standard errors over its own students,
with "could be chance" where the gap is no larger. Until 2026-12-23 the table with a third course said
*Beyond chance*: Higher, Lower or No, by the three conditions above.
