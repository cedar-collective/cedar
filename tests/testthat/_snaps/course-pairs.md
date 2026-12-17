# PD02: the page's words

    Code
      cat(format_course_pairs(p))
    Output
      Course Pairs: Students: everyone; Campus: ABQ; Terms read: Fall 2020 to Fall 2022 (3 fall terms); Courses: 6; Pairs read: 10; Grades through: Fall 2022
      Pairs read: 10. By chance alone about 0 would be listed on each side.
      DFW grades read: 42; from students who passed nothing that term: 18 (42.9%).
      Failed more together: 1 pair over 1 course; 1 still listed with students who passed nothing set aside.
        CHEM 121 with MATH 162 (ABQ): 66.7% against 18.3% expected, +48.3 points; 18 took both; higher in 3 of 3 terms; 25.0% of its DFW grades from students who passed nothing; without them +42.0 points (still listed)
      Failed less together: 2 pairs over 2 courses; 2 still listed with students who passed nothing set aside.
        CHEM 121 with STAT 145 (ABQ): 0.0% against 75.0% expected, −75.0 points; 12 took both; lower in 3 of 3 terms; — of its DFW grades from students who passed nothing; without them −66.7 points (still listed)
        CHEM 121L with STAT 145 (ABQ): 0.0% against 66.7% expected, −66.7 points; 12 took both; lower in 3 of 3 terms; — of its DFW grades from students who passed nothing; without them −50.0 points (still listed)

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
      writeLines(course_pairs_method_notes(p, section))
    Output
      A pair is a course and another course that 5 or more of its students took in the same term on the same teaching campus. Each pair is read twice, once from each course's side: a course's grades with the other course alongside, not the other way round.
      A pair is listed when the gap is beyond what chance gives (3 standard errors or more), runs the same way in at least 3 terms that each have 3 or more students who took both, and in most such terms.
      With 10 pairs read, chance alone would list about 0 on each side.
      A student who passed nothing is one with two or more graded courses that term, on any campus, and no passing grade in any. Across every course read, 42.9% of DFW grades are theirs. With them set aside, on both sides of the comparison, a pair is still listed only if it meets the same three tests again.
      Left out: a course's own lab or other half (codes that differ only in a final letter); 12 of 174 graded course attempts by students whose earlier grades are not on record, so they have no GPA to be matched on; early drops and courses with no grade yet.

---

    Code
      writeLines(course_pairs_method_notes(p, section))
    Output
      The rate expected is the course's DFW rate among like students who took it without the other course that term, weighted to the students who took both. Like students: a continuing student with the course's other continuing students of the same term and the same band of GPA coming into the term (below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher); a first-term student with the course's other first-term students of the same term and the same band of high-school GPA (2.75 or lower, 2.76 to 3.25, 3.26 to 3.75, above 3.75, not on file). A first-term student is one with no GPA from earlier terms here.
      A pair is listed when the gap is beyond what chance gives (3 standard errors or more), runs the same way in at least 3 terms that each have 3 or more students who took both, and in most such terms.
      DFW grades beyond expected (or fewer than expected) is the count the gap comes to: the students who took both, times the gap. The list is in that order, largest first.
      A student who passed nothing is one with two or more graded courses that term, on any campus, and no passing grade in any. Across every course read, 42.9% of DFW grades are theirs. With them set aside, on both sides of the comparison, a pair is still listed only if it meets the same three tests again.

---

    Code
      writeLines(course_pairs_method_notes(p, section))
    Output
      A course is shown when it is the course taken alongside in 2 or more listed pairs on one teaching campus.
      Each listed pair counts once, on the side it is listed on.

---

    Code
      writeLines(course_pairs_method_notes(p, section))
    Output
      The rate expected is the course's DFW rate among like students who took it without the other course that term, weighted to the students who took both. Like students: a continuing student with the course's other continuing students of the same term and the same band of GPA coming into the term (below 2.5, 2.5 to 2.99, 3.0 to 3.49, 3.5 or higher); a first-term student with the course's other first-term students of the same term and the same band of high-school GPA (2.75 or lower, 2.76 to 3.25, 3.26 to 3.75, above 3.75, not on file). A first-term student is one with no GPA from earlier terms here.
      By group: a group's students who took both are compared with like students of the same group who took the course without the other. A group with fewer than 20 students who took both shows no rate.
      With a third course: the course's students who took both other courses, compared with like students of the course who did not take both. A third course is listed when 5 or more took all three.

---

    Code
      writeLines(course_pairs_caveat())
    Output
      A pair on this list is a place to look, not a finding that one course makes the other harder or easier. The students are matched on GPA only. A course taken alongside can mark who the student is: a support or stretch course marks a lower placement, a course usually taken earlier marks a student out of sequence, and a lecture taken with its lab marks one on the usual path.

---

    Code
      writeLines(course_pairs_recurring_reading())
    Output
      A course that sits alongside many different courses on one list more likely marks who takes it than what taking it does to any one of them. A first-year seminar, a support course or a stretch course is taken by students placed into it, and placement is not something this page can match on.

---

    Code
      writeLines(course_pairs_chart_reading())
    Output
      Each row is a pair, the course whose grades are read first. One dot is that course's DFW rate among like students who took it without the other course; the other dot is its rate among the students who took both, and the number at the end of the row is the gap between them. A hollow dot marks a pair that is no longer listed once the students who passed nothing that term are set aside. Each chart draws the first 12 pairs of its list, those whose gap comes to the most DFW grades; the table under it holds every pair.

---

    Code
      writeLines(gsub("<br>", "\n", unlist(prepare_course_pairs_range_plot_data(p,
        "more")[c("hover_with", "hover_expected")]), fixed = TRUE))
    Output
      CHEM 121 with MATH 162
      18 took both: 66.7% got a D, F or withdrawal
      +48.3 points against like students without it
      With students who passed nothing set aside: +42.0 points, still listed
      Like students who took CHEM 121 without MATH 162: 18.3% got a D, F or withdrawal

