---
title: Course Dynamics
parent: Methods
nav_order: 18
---

# Course Dynamics: Methods

How each comparison on Courses > Course Dynamics is defined, counted and tested. The DFW tab uses the
definitions on [DFW Rates](dfw-rates). The shared rules are on
[Comparisons and Significance](statistics).

1. TOC
{:toc}

## Who took the course {#who-took-it}

Two different groups of students are used on this page, and their counts do not match.

| Tab | Who is counted | Grouped by |
|---|---|---|
| Coming Back, Next Courses | students in the course's sections, through the last complete term | the campus that taught the course |
| Against Non-Takers | enrolled students of the chosen classifications. A student *took* the course if they have a grade or a late withdrawal in it that term, on any campus | the student's home campus |

In both, an early drop is not taking the course. "The next semester" is the next fall or spring. Summer
is skipped: the semester after a spring or a summer is the fall.

## Coming back {#coming-back}

**Question.** Were the course's students at the university one, two, or more falls and springs later?

A student in the course in term `t` *came back* at step `k` if, in the `k`-th fall or spring after `t`,
they were enrolled anywhere at the university, or had been awarded a degree by then. This is the
definition on [Retention](retention#coming-back), with graduates counted as back.

```
came back at step k = students back at step k ÷ students whose step k is complete in our records
```

Each step has its own denominator. A student from a recent term is in the first steps and not the later
ones, so the rates at two steps are not from the same students.

**Passed against did not pass.** The same rate for the students who passed and for those who did not
([DFW](dfw-rates#rate)). The difference is shown in points. At a Glance gives, under the first step's two
bars, how far chance alone could move it: two standard errors for [two rates](statistics#two-rates), from
the two groups' counts added over the terms. The tab's own tables do not yet; an analyst can use the same
test with the counts in them.

**Group by group.** The same two rates within each group of students. A rate needs 10 students, and a
difference needs both rates. With many small groups some differences will be large by chance, and the
page does not adjust for that.

**The summary over several terms** weights each term's rate by its number of students.

**Against the department, the college and the university.** Each line is the same rate over every
course of the same level in the unit, including this one. The lines share students and terms, so they
are not independent, and no test is made.

**What it does not show.** Students who pass differ from students who do not in many ways that also
bear on coming back. The difference is not what passing the course does.

## Against similar students {#similar-students}

**Question.** Did students who took the course do better that term and afterwards than similar
students who did not?

**Cells.** A student who took the course is compared with students who did not and who are the same in
all of these:

- the term, and the home campus
- high-school GPA, in ranges, with "not on file" as its own range
- full time or part time that term
- Pell eligibility, and first-generation status, that term
- credits already earned here: none, 1 to 14, or 15 or more

A value that is not on record is its own category. ACT is not used, because only some students have a
score. Age is not used, because the records hold a student's age only as of the download.

**Outcomes.** Each is compared over the students for whom it can be seen:

| Outcome | Unit | Notes |
|---|---|---|
| Enrolled the next semester | students | a graduate who left counts as not enrolled, for both groups |
| Enrolled two and three semesters later | students | enrolled in that semester, whether or not in between |
| DFW rate in their other courses that term | attempts | the course itself is left out of its own students' rate |
| GPA the next semester | students who returned and have one | conditional on returning, so read it with the first row |

**Method.** [Direct standardization](statistics#matching). In cell `c`, `n_c` students took the course
and the others had a rate `r_c`. A cell needs 5 students who did not take it.

```
expected = Σ n_c r_c ÷ Σ n_c        actual = the same students' own rate        gap = actual − expected

SE(gap)  = √( Σ n_c r_c (1 − r_c) ) ÷ Σ n_c          for a rate
SE(gap)  = √( Σ n_c s_c² ) ÷ Σ n_c                   for a GPA, s_c² its variance in the cell
```

The page says *better* or *worse* when `|gap| > 2 · SE(gap)`, and *about the same* otherwise. This is
a test at about the 5% level for one outcome. Five are shown. For a course that made no difference, the
chance that at least one is marked would be about 23% if the five were independent. They are not, so it
is lower than that.

**Limits of the standard error.** It is the sampling error the expected rates imply for the students
who took the course. It leaves out the error in `r_c` itself, and treats a student's several courses as
independent. Both make it too small, the first mostly when a cell has few students who did not take
the course. A gap just past two standard errors should be read as uncertain.

**A check the matching cannot fake.** The cells make the two groups alike on what is in them. ACT is
not in them, so the same comparison is made on the ACT scores of those who have one, and shown in
standard deviations ([how alike](statistics#alike)). A difference there existed before college, and
whatever caused it is in the other gaps too.

**Over time.** The comparison is repeated for each fall (or each spring, whichever most students take).
A term needs 10 students who can be compared. A straight line is fitted to the gaps, and the verdict
follows the rule for [trends](statistics#trends): at least 3 terms, and a slope beyond two standard
errors, where the standard error is the larger of chance and the scatter around the line.

**By instructor.** The same comparison for each instructor with 30 students who can be compared. The
spread of the gaps (their standard deviation) is shown beside the average standard error, which is
about the spread that chance alone would give. The page counts the instructors whose gap is more than
two standard errors from the average. About one in twenty would be by chance.

**What it does not show.** Placement, advising, major and motivation are not in the records. A course
that students are placed into will show the placement.

## Against other courses {#other-courses}

A gap of zero is not the right yardstick, because students who take and pass almost any course come
back more often than students who do not. So the page shows where the course's gap falls among the gaps
of other courses. There are two versions.

**With matching.** The comparison above is repeated for every course these students took that has 30
students who can be compared. The page shows the median, the middle half of the courses (the first to
third quartile), and the share of courses with a smaller gap. Each course counts once, whatever its
size. The course itself is not among the others.

**Before matching.** Students are divided into those who passed the course, those who took it and did
not pass, and those who never took it. The gap is the return rate of the first minus the third. The
same gap is worked out for the college's courses, or for the 25 Gen Ed courses these students take
most. A course needs 10 students in each of the two groups. Nothing is matched here. It is shown so the
reader can see how much of the raw gap the matching removes.

The position among other courses is a description. It is not a test, and it has no standard error.

## The later course {#later-course}

**Question.** Of the students who took course X, how many took course Y afterwards, and how did they
do?

| | Definition |
|---|---|
| Who | each student's first time in X, registered at the end or withdrawn late |
| Window | the next 3 falls and springs, unless changed. A summer course counts toward the fall after it |
| Could have | the whole window is complete in our records, and the student had not already passed Y before X |
| Took Y | registered in Y, or withdrew late from it, inside the window, on any campus |
| Result in Y | the first time they took Y in the window |

```
took Y rate = took Y ÷ could have
pass rate   = passed Y ÷ (passed Y + DFW in Y)
```

A student whose window is not complete is left out of both. Counting them as not continuing would make
recent terms look worse. A student in Y with no grade yet is in the first rate and not the second.

When several later courses are chosen as one, the student's earliest counts, and no one is left out for
having passed one of them before.

**By the grade in X, by how soon they took Y, and by instructor.** The same two rates within each
group. Students chose when to take Y, and an instructor who passes fewer students sends on a stronger
group, so a difference between rows is not the effect of waiting or of teaching. The last columns of
the instructor table compare students with the same grade in X, which removes part of that. No test is
made.

## Passing it first {#passed-first}

**Question.** In course Y, did students who had passed course X first do better than students who had
not?

| Group | Who | Counted at |
|---|---|---|
| Passed X first | passed X in an earlier term than their first try at Y | their first try at Y |
| Did not | no pass in X before their first try at Y | their first try at Y |
| Second try (optional) | did not pass Y the first time, and had not passed X before the second | their second try at Y |

A try counts if it has a grade or a late withdrawal. Each student counts once. The result is each
group's DFW rate in Y, and the difference in points. A group needs 15 students.

**Chance alone.** Under the two rates the card says how far chance alone could move the difference: two
standard errors for [two rates](statistics#two-rates), from the two groups' counts, with "could be chance"
when the difference is no larger. A difference larger than chance is still not an effect, because the
larger question is whether the groups were alike beforehand. The page shows three things about that:

1. **How alike the groups were.** The [standardized difference](statistics#alike) on high-school GPA,
   ACT, Pell and first-generation status, credits, and GPA entering the term. For students who passed X
   first this is measured as they entered X. For the others it is as they entered Y.
2. **The difference within rows of similar students**, by high-school GPA, and by high-school GPA and
   credits.
3. **How close the two groups can be made.** Students are matched on one more thing at each step: high-school
   GPA; then credits; then Pell and first-generation status; then ACT, for those with a score. Each step
   is the [standardized gap](statistics#matching) over the cells with enough students in the other
   group, with how many of the first group remain and what the groups still differ on. The closest match
   is the last step that keeps at least half of the first group. Each step's chance alone is two of its
   standardized gap's standard errors, over the same cells.

**Reading the steps.** If the gap shrinks as the match gets closer, part of the raw gap was the students
and not the course. If it does not, the things matched on do not explain it, and something that was not
recorded still may.

## Topics {#topics}

Sections of a topics course are grouped by title. Titles that differ only in a label, capital letters
or punctuation are one topic, and a short reviewed list joins a few more. Each topic's measures are:

| Measure | Definition |
|---|---|
| Students | at census: still registered, plus late withdrawals |
| Fill | students at census ÷ seats. Blank when a class is also listed under another code |
| DFW | as on [DFW Rates](dfw-rates#rate) |
| Return | enrolled the next fall or spring. A graduate who left is not counted as enrolled |

Side by Side adds the chosen term types together over complete terms. A rate needs the number of
students set on the page. Topics are compared side by side on one campus, with no test. Many topics run
once, so most differences between them are one class in one term.

## Courses taken alongside {#alongside}

For the course's last three terms of one type on a campus, we take the students registered in it and
list the other courses each was registered in that same term on that campus.

```
share = students in the group who took the other course ÷ students in the group
```

The five largest majors with at least 20 students have a list each, and everyone else is in *All other
majors*. A student who took the course in two terms counts twice. The course's own lab is shown once
and left out of the lists, because almost everyone takes it. These are counts with no comparison or
test. A student's major is their first major that term.

## Before and after {#before-and-after}

The diagram uses pairs of courses in consecutive semesters: the student was registered in the first in
one term and in the second in the next fall or spring, on the same campus. The width is the average
number of such students a term, over the terms of one type. A student who took four courses next
appears in four bands, so the widths on one side add to more than the number of students. The left and
the right side are counted separately and do not follow the same students through.
