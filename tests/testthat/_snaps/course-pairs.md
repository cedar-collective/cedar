# PD02: the page's words

    Code
      cat(format_course_pairs(p))
    Output
      Course Pairs: Students: everyone; Campus: ABQ; Terms read: Fall 2020 to Fall 2022 (3 fall terms); Courses: 6; Pairs read: 10; Grades through: Fall 2022
      Pairs read: 10. By chance alone about 0 would be listed on each side.
      DFW grades read: 42; from students who failed every course that term: 18 (42.9%).
      Failed more together: 1 pair over 1 course; 1 still listed without students who failed every course, 0 of them also past what their other courses predict; 0 past it in all (1 with too few to tell).
        CHEM 121 with MATH 162 (ABQ): 66.7% against 18.3% for similar students, +48.3 points; 18 took both; higher in 3 of 3 terms; 25.0% of its DFW grades from students who failed every course; without them +42.0 points (still listed); too few to tell what their other courses predict
      Failed less together: 2 pairs over 2 courses; 2 still listed without students who failed every course, 0 of them also past what their other courses predict; 0 past it in all (2 with too few to tell).
        CHEM 121 with STAT 145 (ABQ): 0.0% against 75.0% for similar students, −75.0 points; 12 took both; lower in 3 of 3 terms; — of its DFW grades from students who failed every course; without them −66.7 points (still listed); too few to tell what their other courses predict
        CHEM 121L with STAT 145 (ABQ): 0.0% against 66.7% for similar students, −66.7 points; 12 took both; lower in 3 of 3 terms; — of its DFW grades from students who failed every course; without them −50.0 points (still listed); too few to tell what their other courses predict

---

    Code
      cat(format_course_pair_detail(d))
    Output
      CHEM 121 with MATH 162 (ABQ): Failed more together.
        66.7% against 20.0% for similar students, +46.7 points; 9 took both.
      Term by term:
        Fall 2020: 66.7% against 20.0% expected; 3 took both
        Fall 2021: 66.7% against 20.0% expected; 3 took both
        Fall 2022: 66.7% against 20.0% expected; 3 took both
      Pell eligibility (nothing on file for 3 of 36 of the course's students):
        yes: 100.0% against 50.0% for similar students, +50.0 points; 6 took both
        no: fewer than 5 took both
      With a third course:
        and PHYS 160: 50.0% against 33.3% for similar students, +16.7 points; 6 took all three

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
      Some students failed every course that term: they had two or more graded courses, on any campus, and a D, F or withdrawal in each. They account for 42.9% of the DFW grades here. They would have failed this course whatever they took with it, so we also make each comparison without them. A pair is still listed then only if it passes the same tests again.
      For each pair we compare two groups of the course's students: those who took the other course in the same term, and similar students who did not. Similar students are in the same course and the same term. They are continuing students who came into the term with a similar GPA (in these ranges: below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher), or first-term students with a similar high-school GPA (2.75 or lower, 2.76 to 3.25, 3.26 to 3.75, above 3.75, not on file). A first-term student is one with no GPA from earlier terms here.
      We take the DFW rate of the students who did not take the other course, and adjust it to the same mix of GPAs as those who did. That is the rate of similar students. The gap is the rate of the students who took both minus it.
      We list a pair when the gap is larger than we would expect from chance alone (3 or more standard errors). It must also go the same way in at least 3 terms with 3 or more students who took both, and in most such terms.
      We made 10 of these comparisons. With that many, chance alone would put about 0 past the first test on each side.
      Some students get more D, F and withdrawal grades in all their courses than similar students do, so a course they take turns up beside many others on the first list. So for each pair we also work out what to expect of the students who took both: how much more, or less, often they got a D, F or withdrawal than similar students in their other courses that term, leaving out the first course and its lab, carried over to the first course. We carry it over in proportion to the odds, not point for point, so a course few students fail is not expected to show the gap of one many fail.
      A pair goes past what their other courses predict when its rate is further from that than chance explains (3 or more standard errors), in the list's direction. When fewer than 5 of their attempts in other courses can be compared, or none of them failed on one side, there is nothing to expect and the table shows a dash.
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
      Some students failed every course that term: they had two or more graded courses, on any campus, and a D, F or withdrawal in each. They account for 42.9% of the DFW grades here. They would have failed this course whatever they took with it, so we also make each comparison without them. A pair is still listed then only if it passes the same tests again.
      For each pair we compare two groups of the course's students: those who took the other course in the same term, and similar students who did not. Similar students are in the same course and the same term. They are continuing students who came into the term with a similar GPA (in these ranges: below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher), or first-term students with a similar high-school GPA (2.75 or lower, 2.76 to 3.25, 3.26 to 3.75, above 3.75, not on file). A first-term student is one with no GPA from earlier terms here.
      We take the DFW rate of the students who did not take the other course, and adjust it to the same mix of GPAs as those who did. That is the rate of similar students. The gap is the rate of the students who took both minus it.
      We list a pair when the gap is larger than we would expect from chance alone (3 or more standard errors). It must also go the same way in at least 3 terms with 3 or more students who took both, and in most such terms.
      We made 10 of these comparisons. With that many, chance alone would put about 0 past the first test on each side.
      Some students get more D, F and withdrawal grades in all their courses than similar students do, so a course they take turns up beside many others on the first list. So for each pair we also work out what to expect of the students who took both: how much more, or less, often they got a D, F or withdrawal than similar students in their other courses that term, leaving out the first course and its lab, carried over to the first course. We carry it over in proportion to the odds, not point for point, so a course few students fail is not expected to show the gap of one many fail.
      A pair goes past what their other courses predict when its rate is further from that than chance explains (3 or more standard errors), in the list's direction. When fewer than 5 of their attempts in other courses can be compared, or none of them failed on one side, there is nothing to expect and the table shows a dash.
      Chance alone is how far a gap could move just from which students happened to be counted (two standard errors of the difference). A gap no larger than that is marked as one that could be chance.
      Students who take two courses together may differ from those who do not in ways a GPA does not show. A gap does not show that one course makes the other harder.
      course-pairs#the-comparison

---

    Code
      writeLines(unlist(course_pairs_method_notes(p, section)))
    Output
      We take one pair and repeat the comparison in three ways.
      A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.
      For each pair we compare two groups of the course's students: those who took the other course in the same term, and similar students who did not. Similar students are in the same course and the same term. They are continuing students who came into the term with a similar GPA (in these ranges: below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher), or first-term students with a similar high-school GPA (2.75 or lower, 2.76 to 3.25, 3.26 to 3.75, above 3.75, not on file). A first-term student is one with no GPA from earlier terms here.
      We take the DFW rate of the students who did not take the other course, and adjust it to the same mix of GPAs as those who did. That is the rate of similar students. The gap is the rate of the students who took both minus it.
      By group: we compare a group's students who took both courses with similar students from the same group who did not.
      With a third course: we compare the students who took both of the other courses with similar students who did not take both.
      Chance alone is how far a gap could move just from which students happened to be counted (two standard errors of the difference). A gap no larger than that is marked as one that could be chance.
      A group with fewer than 20 students who took both shows no rate.
      A third course is listed when at least 5 students took all three.
      Each way divides the students into smaller groups, so more of the differences will be chance.
      Students who take two courses together may differ from those who do not in ways a GPA does not show. A gap does not show that one course makes the other harder.
      course-pairs#one-pair

---

    Code
      writeLines(course_pairs_caveat())
    Output
      A pair on these lists is a place to look, not proof that taking one course makes the other harder or easier: students who take both may differ in ways their GPA does not show.

---

    Code
      writeLines(course_pairs_chart_key("more"))
    Output
      A red dot well past the blue tick may suggest that taking the two courses together goes with more D, F and withdrawal grades in the first than these students' other courses explain; one near the tick, or short of it, is mostly about who takes the second course.

---

    Code
      writeLines(course_pairs_chart_key("less"))
    Output
      A green dot well to the left of the blue tick may suggest that taking the two courses together goes with fewer D, F and withdrawal grades in the first than these students' other courses explain; one near the tick is mostly about who takes the second course.

---

    Code
      writeLines(gsub("<br>", "\n", unlist(prepare_course_pairs_range_plot_data(p,
        "more")[c("hover_with", "hover_expected")]), fixed = TRUE))
    Output
      CHEM 121 with MATH 162
      18 took both: 66.7% got a D, F or withdrawal
      +48.3 points against similar students without it (chance alone: ±18.2 points)
      Too few to tell what their other courses predict
      Without students who failed every course that term: +42.0 points, still listed
      Similar students who took CHEM 121 without MATH 162: 18.3% got a D, F or withdrawal

---

    Code
      cat(format_course_pairs(usual, n = 2L))
    Output
      Course Pairs: Students: continuing students; Campus: ABQ; Terms read: Fall 2020 to Fall 2022 (3 fall terms); Courses: 5; Pairs read: 6; Grades through: Fall 2022
      Pairs read: 6. By chance alone about 0 would be listed on each side.
      DFW grades read: 132; from students who failed every course that term: 0 (0.0%).
      Failed more together: 3 pairs over 3 courses; 3 still listed without students who failed every course, 1 of them also past what their other courses predict; 1 past it in all.
        HIST 110 with ENGL 110X (ABQ): 80.0% against 20.0% for similar students, +60.0 points; 60 took both; higher in 3 of 3 terms; 0.0% of its DFW grades from students who failed every course; without them +60.0 points (still listed); 40.0% expected from their other courses, +40.0 points (beyond chance)
        MATH 120 with ENGL 110X (ABQ): 40.0% against 20.0% for similar students, +20.0 points; 60 took both; higher in 3 of 3 terms; 0.0% of its DFW grades from students who failed every course; without them +20.0 points (still listed); 60.0% expected from their other courses, −20.0 points (within chance)
        … and 1 more.
      Failed less together: 3 pairs over 3 courses; 3 still listed without students who failed every course, 1 of them also past what their other courses predict; 1 past it in all.
        HIST 110 with COMM 110 (ABQ): 20.0% against 80.0% for similar students, −60.0 points; 60 took both; lower in 3 of 3 terms; 0.0% of its DFW grades from students who failed every course; without them −60.0 points (still listed); 60.0% expected from their other courses, −40.0 points (beyond chance)
        MATH 120 with COMM 110 (ABQ): 20.0% against 40.0% for similar students, −20.0 points; 60 took both; lower in 3 of 3 terms; 0.0% of its DFW grades from students who failed every course; without them −20.0 points (still listed); 10.0% expected from their other courses, +10.0 points (within chance)
        … and 1 more.

---

    Code
      writeLines(gsub("<br>", "\n", unlist(prepare_course_pairs_range_plot_data(usual,
        "more", n = 2L)[c("hover_with", "hover_usual")]), fixed = TRUE))
    Output
      HIST 110 with ENGL 110X
      60 took both: 80.0% got a D, F or withdrawal
      +60.0 points against similar students without it (chance alone: ±10.3 points)
      +40.0 points against what their other courses predict, beyond chance
      Without students who failed every course that term: +60.0 points, still listed
      MATH 120 with ENGL 110X
      60 took both: 40.0% got a D, F or withdrawal
      +20.0 points against similar students without it (chance alone: ±10.3 points)
      −20.0 points against what their other courses predict, within chance
      Without students who failed every course that term: +20.0 points, still listed
      Expected from how the students who took both do in their other courses: 40.0% would get a D, F or withdrawal in HIST 110
      Expected from how the students who took both do in their other courses: 60.0% would get a D, F or withdrawal in MATH 120

