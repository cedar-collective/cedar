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

