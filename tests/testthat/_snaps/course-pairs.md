# PD02: the page's words

    Code
      cat(format_course_pairs(p))
    Output
      Course Pairs: Students: everyone; Campus: ABQ; Terms read: Fall 2020 to Fall 2022 (3 fall terms); Courses: 6; Pairs read: 10; Grades through: Fall 2022
      Pairs read: 10. By chance alone about 0 would be listed on each side.
      DFW grades read: 42; from students who passed nothing that term: 18 (42.9%).
      Failed more together: 1 pair over 1 course; 1 still listed with students who passed nothing set aside; 0 past the other course's students' usual (1 with no usual).
        CHEM 121 with MATH 162 (ABQ): 66.7% against 18.3% expected, +48.3 points; 18 took both; higher in 3 of 3 terms; 25.0% of its DFW grades from students who passed nothing; without them +42.0 points (still listed); MATH 162's students' usual unknown
      Failed less together: 2 pairs over 2 courses; 2 still listed with students who passed nothing set aside; 0 past the other course's students' usual (2 with no usual).
        CHEM 121 with STAT 145 (ABQ): 0.0% against 75.0% expected, −75.0 points; 12 took both; lower in 3 of 3 terms; — of its DFW grades from students who passed nothing; without them −66.7 points (still listed); STAT 145's students' usual unknown
        CHEM 121L with STAT 145 (ABQ): 0.0% against 66.7% expected, −66.7 points; 12 took both; lower in 3 of 3 terms; — of its DFW grades from students who passed nothing; without them −50.0 points (still listed); STAT 145's students' usual unknown

---

    Code
      cat(format_course_pair_detail(d))
    Output
      CHEM 121 with MATH 162 (ABQ): Failed more together.
        66.7% against 20.0% expected, +46.7 points; 9 took both.
      Term by term:
        Fall 2020: 66.7% against 20.0% expected; 3 took both
        Fall 2021: 66.7% against 20.0% expected; 3 took both
        Fall 2022: 66.7% against 20.0% expected; 3 took both
      Pell eligibility (nothing on file for 3 of 36 of the course's students):
        yes: 100.0% against 50.0% expected, +50.0 points; 6 took both
        no: fewer than 5 took both
      With a third course:
        and PHYS 160: 50.0% against 33.3% expected, +16.7 points; 6 took all three

---

    Code
      describe_course_pairs_scope(p)
    Output
                                     Students                                  Campus 
                                   "everyone"                                   "ABQ" 
                                   Terms read                                 Courses 
      "Fall 2020 to Fall 2022 (3 fall terms)"                                     "6" 
                                   Pairs read                          Grades through 
                                         "10"                             "Fall 2022" 

---

    Code
      writeLines(unlist(course_pairs_method_notes(p, section)))
    Output
      We start with the courses each student was graded in, or withdrew from late, in the same term on the same campus. Two courses are a pair when at least one student took both.
      We look at a pair only when at least 5 students took both. We look at it twice, once for each course: the grades in the first course when the second is taken with it, and the other way round.
      A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.
      Some students passed nothing at all that term. They had two or more graded courses, on any campus, and passed none. They account for 42.9% of the DFW grades here. They would have failed this course whatever they took with it, so we also make each comparison without them. A pair is still listed then only if it passes the same tests again.
      For each pair we compare two groups of the course's students: those who took the other course in the same term, and similar students who did not. Similar students are in the same course and the same term. They are continuing students who came into the term with a similar GPA (in these ranges: below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher), or first-term students with a similar high-school GPA (2.75 or lower, 2.76 to 3.25, 3.26 to 3.75, above 3.75, not on file). A first-term student is one with no GPA from earlier terms here.
      We take the DFW rate of the students who did not take the other course, and adjust it to the same mix of GPAs as those who did. That is the rate we would expect. The gap is the actual rate minus the expected one.
      We list a pair when the gap is larger than we would expect from chance alone (3 or more standard errors). It must also go the same way in at least 3 terms with 3 or more students who took both, and in most such terms.
      We made 10 of these comparisons. With that many, chance alone would put about 0 past the first test on each side.
      Some courses' students get more D, F and withdrawal grades in all their courses than similar students do, so the course turns up beside many others on the first list. For each pair we also work out how the second course's students usually do: how much more, or less, often they got a D, F or withdrawal than similar students in their other courses that term, leaving out the first course and its lab. Carried over to the first course, that gives the rate at their usual. We carry it over in proportion to the odds, not point for point, so a course where few students fail is not expected to show the gap of one where many do.
      A pair is past their usual when its rate is further from that rate than chance gives (3 or more standard errors), on the side of its list. When fewer than 5 of their attempts in other courses can be compared, or the comparison holds no failing grade on one side, we cannot tell their usual and the table shows a dash.
      A course and its own lab or other half, when their numbers differ only in the last letter.
      12 of 174 attempts, because the student's earlier grades are not on record and we cannot tell what GPA they came in with.
      Courses dropped early, and courses with no grade yet.
      Students who take two courses together may differ from those who do not in ways a GPA does not show. A gap does not show that one course makes the other harder.
      course-pairs#the-comparison

---

    Code
      writeLines(unlist(course_pairs_method_notes(p, section)))
    Output
      We take every pair that passed the tests described in the first section.
      A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.
      The pairs are listed by how many DFW grades the gap adds up to: the number of students who took both, times the gap. The largest comes first.
      Some students passed nothing at all that term. They had two or more graded courses, on any campus, and passed none. They account for 42.9% of the DFW grades here. They would have failed this course whatever they took with it, so we also make each comparison without them. A pair is still listed then only if it passes the same tests again.
      For each pair we compare two groups of the course's students: those who took the other course in the same term, and similar students who did not. Similar students are in the same course and the same term. They are continuing students who came into the term with a similar GPA (in these ranges: below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher), or first-term students with a similar high-school GPA (2.75 or lower, 2.76 to 3.25, 3.26 to 3.75, above 3.75, not on file). A first-term student is one with no GPA from earlier terms here.
      We take the DFW rate of the students who did not take the other course, and adjust it to the same mix of GPAs as those who did. That is the rate we would expect. The gap is the actual rate minus the expected one.
      We list a pair when the gap is larger than we would expect from chance alone (3 or more standard errors). It must also go the same way in at least 3 terms with 3 or more students who took both, and in most such terms.
      We made 10 of these comparisons. With that many, chance alone would put about 0 past the first test on each side.
      Some courses' students get more D, F and withdrawal grades in all their courses than similar students do, so the course turns up beside many others on the first list. For each pair we also work out how the second course's students usually do: how much more, or less, often they got a D, F or withdrawal than similar students in their other courses that term, leaving out the first course and its lab. Carried over to the first course, that gives the rate at their usual. We carry it over in proportion to the odds, not point for point, so a course where few students fail is not expected to show the gap of one where many do.
      A pair is past their usual when its rate is further from that rate than chance gives (3 or more standard errors), on the side of its list. When fewer than 5 of their attempts in other courses can be compared, or the comparison holds no failing grade on one side, we cannot tell their usual and the table shows a dash.
      Students who take two courses together may differ from those who do not in ways a GPA does not show. A gap does not show that one course makes the other harder.
      course-pairs#the-comparison

---

    Code
      writeLines(unlist(course_pairs_method_notes(p, section)))
    Output
      We take one pair and repeat the comparison in three ways.
      A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.
      For each pair we compare two groups of the course's students: those who took the other course in the same term, and similar students who did not. Similar students are in the same course and the same term. They are continuing students who came into the term with a similar GPA (in these ranges: below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher), or first-term students with a similar high-school GPA (2.75 or lower, 2.76 to 3.25, 3.26 to 3.75, above 3.75, not on file). A first-term student is one with no GPA from earlier terms here.
      We take the DFW rate of the students who did not take the other course, and adjust it to the same mix of GPAs as those who did. That is the rate we would expect. The gap is the actual rate minus the expected one.
      By group: we compare a group's students who took both courses with similar students from the same group who did not.
      With a third course: we compare the students who took both of the other courses with similar students who did not take both.
      A group with fewer than 20 students who took both shows no rate.
      A third course is listed when at least 5 students took all three.
      Each way divides the students into smaller groups, so more of the differences will be chance.
      Students who take two courses together may differ from those who do not in ways a GPA does not show. A gap does not show that one course makes the other harder.
      course-pairs#one-pair

---

    Code
      writeLines(course_pairs_caveat())
    Output
      A pair on this list is a place to look more closely. It does not show that one course makes the other harder or easier. We compare students by GPA only, and students who take the second course may differ in other ways. Support and stretch courses are for students with a lower placement. A course most students take earlier may be taken late by students who are off the usual path. A lecture and its lab are usually taken together by students who are on it.

---

    Code
      writeLines(course_pairs_chart_reading())
    Output
      Each row is a pair. The course named first is the one whose grades we look at. One dot is its DFW rate among similar students who took it without the other course. The other dot is its rate among the students who took both. The number at the end of the row is the gap between them. The blue tick is where the rate would be if the other course's students did as much worse, or better, than similar students here as they usually do in their other courses. A dot well past the tick is a pair worth a closer look; a dot near it, or short of it, is mostly about who takes the other course. A hollow dot means the pair drops off the list when we leave out the students who passed nothing that term. The chart shows the first 12 pairs, the ones whose gaps add up to the most DFW grades. The table under it has every pair.

---

    Code
      writeLines(gsub("<br>", "\n", unlist(prepare_course_pairs_range_plot_data(p,
        "more")[c("hover_with", "hover_expected")]), fixed = TRUE))
    Output
      CHEM 121 with MATH 162
      18 took both: 66.7% got a D, F or withdrawal
      +48.3 points against like students without it
      MATH 162's students' usual: too few to tell
      With students who passed nothing set aside: +42.0 points, still listed
      Like students who took CHEM 121 without MATH 162: 18.3% got a D, F or withdrawal

---

    Code
      cat(format_course_pairs(usual, n = 2L))
    Output
      Course Pairs: Students: continuing students; Campus: ABQ; Terms read: Fall 2020 to Fall 2022 (3 fall terms); Courses: 5; Pairs read: 6; Grades through: Fall 2022
      Pairs read: 6. By chance alone about 0 would be listed on each side.
      DFW grades read: 132; from students who passed nothing that term: 0 (0.0%).
      Failed more together: 3 pairs over 3 courses; 3 still listed with students who passed nothing set aside; 1 past the other course's students' usual.
        HIST 110 with ENGL 110X (ABQ): 80.0% against 20.0% expected, +60.0 points; 60 took both; higher in 3 of 3 terms; 0.0% of its DFW grades from students who passed nothing; without them +60.0 points (still listed); 40.0% at ENGL 110X's students' usual, +40.0 points (past it)
        MATH 120 with ENGL 110X (ABQ): 40.0% against 20.0% expected, +20.0 points; 60 took both; higher in 3 of 3 terms; 0.0% of its DFW grades from students who passed nothing; without them +20.0 points (still listed); 60.0% at ENGL 110X's students' usual, −20.0 points (not past it)
        … and 1 more.
      Failed less together: 3 pairs over 3 courses; 3 still listed with students who passed nothing set aside; 1 past the other course's students' usual.
        HIST 110 with COMM 110 (ABQ): 20.0% against 80.0% expected, −60.0 points; 60 took both; lower in 3 of 3 terms; 0.0% of its DFW grades from students who passed nothing; without them −60.0 points (still listed); 60.0% at COMM 110's students' usual, −40.0 points (past it)
        MATH 120 with COMM 110 (ABQ): 20.0% against 40.0% expected, −20.0 points; 60 took both; lower in 3 of 3 terms; 0.0% of its DFW grades from students who passed nothing; without them −20.0 points (still listed); 10.0% at COMM 110's students' usual, +10.0 points (not past it)
        … and 1 more.

---

    Code
      writeLines(gsub("<br>", "\n", unlist(prepare_course_pairs_range_plot_data(usual,
        "more", n = 2L)[c("hover_with", "hover_usual")]), fixed = TRUE))
    Output
      HIST 110 with ENGL 110X
      60 took both: 80.0% got a D, F or withdrawal
      +60.0 points against like students without it
      +40.0 points against ENGL 110X's students' usual, past it
      With students who passed nothing set aside: +60.0 points, still listed
      MATH 120 with ENGL 110X
      60 took both: 40.0% got a D, F or withdrawal
      +20.0 points against like students without it
      −20.0 points against ENGL 110X's students' usual, not past it
      With students who passed nothing set aside: +20.0 points, still listed
      If ENGL 110X's students did here as they usually do in their other courses: 40.0% would get a D, F or withdrawal in HIST 110
      If ENGL 110X's students did here as they usually do in their other courses: 60.0% would get a D, F or withdrawal in MATH 120

