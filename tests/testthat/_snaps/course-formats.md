# the page's words

    Code
      cat(format_course_formats(p))
    Output
      Course Formats
        Courses: lower division
        Campus: every campus
        Terms read: Fall 2019 to Fall 2022 (4 fall terms)
        Attempts: 560
        Grades through: Fall 2022
      By how long the section runs
        Fall 2022: share of attempts, DFW rate (DFW grades of attempts)
          Full term               64.3%   37.8%  (34 of 90)
          Second half             28.6%   25.0%  (10 of 40)
          First half               7.1%     —  (— of 10)
        Term by term (first term -> last, trend)
          Full term               17.8% ->  37.8%  Steady
          Second half             32.5% ->  25.0%  Steady
        Who takes each, Fall 2022 (share of the format's attempts): Full term | Second half
          First term here                 50.0%  50.0%
          Sophomore                       50.0%  50.0%
        Where each is taught, Fall 2022 (share of the college's attempts): Full term | First half | Second half
          College of Arts and Sciences    70.0%   0.0%  30.0%
          University College              50.0%  25.0%  25.0%
      By how it is delivered
        Fall 2022: share of attempts, DFW rate (DFW grades of attempts)
          In person               35.7%   36.0%  (18 of 50)
          Online                  35.7%   22.0%  (11 of 50)
          Not classified          28.6%   40.0%  (16 of 40)
        Term by term (first term -> last, trend)
          In person               24.0% ->  36.0%  Steady
          Online                  32.5% ->  22.0%  Steady
          Hybrid                  10.0% ->  10.0%  Too few terms
          Not classified          40.0% ->  40.0%  Too few terms
        Who takes each, Fall 2022 (share of the format's attempts): In person | Online | Not classified
          First term here                 50.0%  50.0%  50.0%
          Sophomore                       50.0%  50.0%  50.0%
        Where each is taught, Fall 2022 (share of the college's attempts): In person | Online | Not classified
          College of Arts and Sciences    30.0%  30.0%  40.0%
          University College              50.0%  50.0%   0.0%
      Length and delivery together, Fall 2022 (DFW rate; attempts): In person | Online | Not classified
          Full term           36.0% (50)     — (0)   40.0% (40)
          First half            — (0)     — (10)     — (0)
          Second half           — (0)   25.0% (40)     — (0)
      A gap between two formats is the difference between the students and courses in each, not what the format does. The formats hold different courses, and who signs up for an online or a late-starting section is not known to be like who signs up for the other kind. This page describes; it does not explain.

---

    Code
      describe_course_formats_scope(p)
    Output
                                      Courses                                  Campus 
                             "lower division"                          "every campus" 
                                   Terms read                                Attempts 
      "Fall 2019 to Fall 2022 (4 fall terms)"                                   "560" 
                               Grades through 
                                  "Fall 2022" 

---

    Code
      writeLines(course_format_method_notes(p, section))
    Output
      Scope: lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). One course level and one term type at a time: a level's courses, and a term type's students, differ too much for one rate to cover two.
      An attempt is one student in one course in one term with a grade or a late withdrawal; an early drop is not an attempt. A student in two courses is two attempts.
      A section's length is its part of term and its delivery is the schedule's delivery method, each read through the institution's list of codes (under Which Codes Are Which Format). A code the list does not hold is Not classified, counted and shown.
      A format's share is its attempts out of every attempt in scope that term.

---

    Code
      writeLines(course_format_method_notes(p, section))
    Output
      Scope: lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). One course level and one term type at a time: a level's courses, and a term type's students, differ too much for one rate to cover two.
      An attempt is one student in one course in one term with a grade or a late withdrawal; an early drop is not an attempt. A student in two courses is two attempts.
      A section's length is its part of term and its delivery is the schedule's delivery method, each read through the institution's list of codes (under Which Codes Are Which Format). A code the list does not hold is Not classified, counted and shown.
      A format's term with fewer than 30 attempts is left out of its line. A format is drawn when two or more of its terms are left, and its line needs 4 to have a trend. The dotted line is every student's in scope.
      The latest term is Fall 2022, the last graded term in scope. In its table the formats with fewer than 30 attempts that term are one row together: their attempts, and no DFW figure.
      Share of attempts and share of DFW grades are of the latest term's in scope.

---

    Code
      writeLines(course_format_method_notes(p, section))
    Output
      Scope: lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). One course level and one term type at a time: a level's courses, and a term type's students, differ too much for one rate to cover two.
      An attempt is one student in one course in one term with a grade or a late withdrawal; an early drop is not an attempt. A student in two courses is two attempts.
      A section's length is its part of term and its delivery is the schedule's delivery method, each read through the institution's list of codes (under Which Codes Are Which Format). A code the list does not hold is Not classified, counted and shown.
      The latest term is Fall 2022, the last graded term in scope.
      A cell with fewer than 30 attempts shows its attempts and no rate.

---

    Code
      writeLines(course_format_method_notes(p, section))
    Output
      Scope: lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). One course level and one term type at a time: a level's courses, and a term type's students, differ too much for one rate to cover two.
      An attempt is one student in one course in one term with a grade or a late withdrawal; an early drop is not an attempt. A student in two courses is two attempts.
      A section's length is its part of term and its delivery is the schedule's delivery method, each read through the institution's list of codes (under Which Codes Are Which Format). A code the list does not hold is Not classified, counted and shown.
      The latest term is Fall 2022, the last graded term in scope.
      Each column adds to 100%: a group's share of that format's attempts. All sections is the group's share of every attempt in scope.
      A format with fewer than 30 attempts that term has no column. The groups with under 1% of the term's attempts are one row together.

---

    Code
      writeLines(course_format_method_notes(p, section))
    Output
      Scope: lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). One course level and one term type at a time: a level's courses, and a term type's students, differ too much for one rate to cover two.
      An attempt is one student in one course in one term with a grade or a late withdrawal; an early drop is not an attempt. A student in two courses is two attempts.
      A section's length is its part of term and its delivery is the schedule's delivery method, each read through the institution's list of codes (under Which Codes Are Which Format). A code the list does not hold is Not classified, counted and shown.
      The latest term is Fall 2022, the last graded term in scope.
      College is the college that offers the course, not the student's. Each row adds to 100%: a format's share of the college's attempts in scope.

---

    Code
      writeLines(course_format_method_notes(p, "compare", cmp))
    Output
      Scope: lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). One course level and one term type at a time: a level's courses, and a term type's students, differ too much for one rate to cover two.
      An attempt is one student in one course in one term with a grade or a late withdrawal; an early drop is not an attempt. A student in two courses is two attempts.
      A section's length is its part of term and its delivery is the schedule's delivery method, each read through the institution's list of codes (under Which Codes Are Which Format). A code the list does not hold is Not classified, counted and shown.
      Each format is set against in-person sections of the same course in the same term. The rate expected of its students is each course's rate in in-person sections, weighted by how many of the format's attempts are in it.
      Step by step the students are matched on more: where each stood when the term began (in their first term here, or their classification), then the GPA they brought into the term (in bands, with one for no GPA yet), then the section's length. A group of the format's attempts with fewer than 10 like attempts in in-person sections is left out, and each step says how many it keeps. A card reads the closest match: the last step that keeps at least half the format's attempts. When none does, it reads the same course and term for the attempts that step keeps, and says it speaks for those courses only.
      A course's sections on the online campus are read with its main campus's (ABQ + EA): a course taught online here is taught by the online campus, so the same course online and in person is on two campuses. Every other campus is its own.
      Term by Term is the same-course gap, not matched on the students. A term with fewer than 30 attempts in courses taught both ways is left out of the line, and the line's name says whether it is rising, falling or steady.
      Course by Course is over the terms a course was taught both ways. A course with fewer than 20 attempts on either side shows its counts and no rate. Beyond chance means a gap that large would come by chance alone less than one time in twenty (a two-proportion test): among many courses, a few pass by chance alone.

---

    Code
      writeLines(format_course_format_comparison(cmp))
    Output
        The same course, taught two ways (against In person)
          Online: −5.3 points a lower DFW rate than in-person sections in the same course and term, among students who stood in the same place when the term began and brought the same GPA
            95 of its 190 attempts have students alike in in-person sections: the closest match that keeps at least half of them. As they are, every course together, the gap is −3.7 points.
            As they are                                  190 of 190   26.3% against  30.0%  gap −3.7  GPA 2.64 / 2.60  first term 50.0% / 50.0%
            Same course, same term                       190 of 190   26.3% against  30.0%  gap −3.7  GPA 2.64 / 2.60  first term 50.0% / 50.0%
            + same standing when the term began          190 of 190   26.3% against  30.0%  gap −3.7  GPA 2.64 / 2.60  first term 50.0% / 50.0%
            + same GPA coming in (closest)                95 of 190   28.4% against  33.7%  gap −5.3  GPA — / —  first term 100.0% / 100.0%
            + same length of section                       0 of 190     — against    —  gap   —  GPA — / —  first term — / —
            Term by term: Falling
          Hybrid: not compared
            None of its 120 attempts is in a course that had 10 or more attempts in in-person sections that term, so there is nothing like it to compare.
            As they are (closest)                        120 of 120   20.0% against  30.0%  gap −10.0  GPA 2.70 / 2.60  first term 50.0% / 50.0%
            Same course, same term                         0 of 120     — against    —  gap   —  GPA — / —  first term — / —
            + same standing when the term began            0 of 120     — against    —  gap   —  GPA — / —  first term — / —
            + same GPA coming in                           0 of 120     — against    —  gap   —  GPA — / —  first term — / —
            + same length of section                       0 of 120     — against    —  gap   —  GPA — / —  first term — / —
        Courses taught both ways: 2; beyond chance: 0
          Online       MATH 1220  ABQ + EA       40 of    120 against     43 of    120  gap −2.5 No
          Online       ENGL 1110  ABQ + EA       10 of     70 against     17 of     80  gap −7.0 No

---

    Code
      writeLines(course_format_method_notes(p, "compare", cmp))
    Output
      Scope: lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). One course level and one term type at a time: a level's courses, and a term type's students, differ too much for one rate to cover two.
      An attempt is one student in one course in one term with a grade or a late withdrawal; an early drop is not an attempt. A student in two courses is two attempts.
      A section's length is its part of term and its delivery is the schedule's delivery method, each read through the institution's list of codes (under Which Codes Are Which Format). A code the list does not hold is Not classified, counted and shown.
      Each format is set against full-term sections of the same course in the same term. The rate expected of its students is each course's rate in full-term sections, weighted by how many of the format's attempts are in it.
      Step by step the students are matched on more: where each stood when the term began (in their first term here, or their classification), then the GPA they brought into the term (in bands, with one for no GPA yet), then the section's delivery. A group of the format's attempts with fewer than 10 like attempts in full-term sections is left out, and each step says how many it keeps. A card reads the closest match: the last step that keeps at least half the format's attempts. When none does, it reads the same course and term for the attempts that step keeps, and says it speaks for those courses only.
      Term by Term is the same-course gap, not matched on the students. A term with fewer than 30 attempts in courses taught both ways is left out of the line, and the line's name says whether it is rising, falling or steady.
      Course by Course is over the terms a course was taught both ways. A course with fewer than 20 attempts on either side shows its counts and no rate. Beyond chance means a gap that large would come by chance alone less than one time in twenty (a two-proportion test): among many courses, a few pass by chance alone.

---

    Code
      writeLines(format_course_format_comparison(cmp))
    Output
        The same course, taught two ways (against Full term)
          First half: −2.5 points a lower DFW rate than full-term sections in the same course and term, among students who stood in the same place when the term began and brought the same GPA
            20 of its 40 attempts have students alike in full-term sections: the closest match that keeps at least half of them. As they are, every course together, the gap is −10.3 points.
            As they are                                    40 of 40   17.5% against  27.8%  gap −10.3  GPA 2.60 / 2.64  first term 50.0% / 50.0%
            Same course, same term                         40 of 40   17.5% against  21.2%  gap −3.8  GPA 2.60 / 2.60  first term 50.0% / 50.0%
            + same standing when the term began            40 of 40   17.5% against  21.2%  gap −3.8  GPA 2.60 / 2.60  first term 50.0% / 50.0%
            + same GPA coming in (closest)                 20 of 40   25.0% against  27.5%  gap −2.5  GPA — / —  first term 100.0% / 100.0%
            + same delivery                                 0 of 40     — against    —  gap   —  GPA — / —  first term — / —
          Second half: −6.2 points a lower DFW rate than full-term sections in the same course and term
            Only 40 of its 160 attempts are in a course also taught in full-term sections that term, under half: this speaks for those courses only. As they are, every course together, the gap is +1.0 points.
            As they are (closest)                        160 of 160   28.8% against  27.8%  gap  +1.0  GPA 2.65 / 2.64  first term 50.0% / 50.0%
            Same course, same term                        40 of 160   15.0% against  21.2%  gap −6.2  GPA 2.60 / 2.60  first term 50.0% / 50.0%
            + same standing when the term began           40 of 160   15.0% against  21.2%  gap −6.2  GPA 2.60 / 2.60  first term 50.0% / 50.0%
            + same GPA coming in                          20 of 160   20.0% against  27.5%  gap −7.5  GPA — / —  first term 100.0% / 100.0%
            + same delivery                                0 of 160     — against    —  gap   —  GPA — / —  first term — / —
        Courses taught both ways: 2; beyond chance: 0
          First half   ENGL 1110  ABQ             7 of     40 against     17 of     80  gap −3.8 No
          Second half  ENGL 1110  ABQ             6 of     40 against     17 of     80  gap −6.2 No

