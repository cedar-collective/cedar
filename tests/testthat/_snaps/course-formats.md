# the page's words when a program's own sections are left out

    Code
      describe_course_formats_scope(p)
    Output
                                                          Courses 
                                                 "lower division" 
                                                           Campus 
                                                   "every campus" 
                                                       Terms read 
                          "Fall 2019 to Fall 2022 (4 fall terms)" 
                                                         Attempts 
                                                            "440" 
                                                   Grades through 
                                                      "Fall 2022" 
                                                         Left out 
      "120 attempts in 3 sections of accelerated online programs" 

---

    Code
      writeLines(course_format_method_notes(p, "share")$start)
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We leave out the sections kept for the students of accelerated online programs: 120 attempts in 3 sections. Their program decides what kind of section they take, so these sections show no choice between kinds. The same course's other sections are kept.

---

    Code
      writeLines(codes$note[codes$code == "HYB"])
    Output
      Left out of this page: these sections are kept for accelerated online programs' students.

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
          New students                    50.0%  50.0%
          Sophomore                       50.0%  50.0%
        Which majors take each, Fall 2022 (share of the kind's attempts, then of full term attempts)
          Second half, 40 attempts
            Psychology (PSY)                                65.0%   11.1%
            Anthropology (pre-major, FANT)                  25.0%    0.0%
            All other majors                                10.0%   66.7%
            No major on record                               0.0%   22.2%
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
          New students                    50.0%  50.0%  50.0%
          Sophomore                       50.0%  50.0%  50.0%
        Which majors take each, Fall 2022 (share of the kind's attempts, then of in person attempts)
          Online, 50 attempts
            Psychology (PSY)                                52.0%    0.0%
            Anthropology (ANTH)                             20.0%    0.0%
            Anthropology (pre-major, FANT)                  20.0%    0.0%
            All other majors                                 8.0%  100.0%
        Where each is taught, Fall 2022 (share of the college's attempts): In person | Online | Not classified
          College of Arts and Sciences    30.0%  30.0%  40.0%
          University College              50.0%  50.0%   0.0%
      Length and delivery together, Fall 2022 (DFW rate; attempts): In person | Online | Not classified
          Full term           36.0% (50)     — (0)   40.0% (40)
          First half            — (0)     — (10)     — (0)
          Second half           — (0)   25.0% (40)     — (0)
      The formats hold different courses and different students. A gap between two formats may come from either, and it does not show what the format does. We do not know whether students who choose an online or late-starting section are like the students who choose the other kind.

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
      writeLines(unlist(course_format_method_notes(p, section)))
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We put each attempt in a format using the class schedule. Length comes from the part of the term the section is listed in, and delivery from its delivery code. The list of codes is at the bottom of the page. A code that is not on the list is counted as Not classified.
      Each format's share is its attempts divided by all the attempts that term.
      We count students and not sections, so one large lecture counts for more than several small seminars.
      course-formats#share

---

    Code
      writeLines(unlist(course_format_method_notes(p, section)))
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We put each attempt in a format using the class schedule. Length comes from the part of the term the section is listed in, and delivery from its delivery code. The list of codes is at the bottom of the page. A code that is not on the list is counted as Not classified.
      For each format we work out the DFW rate: the share of attempts that ended in a DFW.
      A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.
      The dotted line is all the formats together.
      The table shows each format's share of the latest term's attempts next to its share of the DFW grades.
      To decide whether a format's rate is rising or falling, we fit a straight line through its terms. We call it rising or falling only when the yearly change is larger than both chance and the line's usual ups and downs would explain (more than two standard errors). This takes at least 4 terms.
      A term with fewer than 30 attempts is left out of a format's line. A format needs two terms to be drawn.
      In the latest term's table, formats with fewer than 30 attempts are added together, and we show no rate for them.
      The formats hold different courses and different students, so a higher rate does not mean the format caused it. The next section compares like with like.
      These figures are for Fall 2022, the latest term with grades.
      course-formats#rate

---

    Code
      writeLines(unlist(course_format_method_notes(p, section)))
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We put each attempt in a format using the class schedule. Length comes from the part of the term the section is listed in, and delivery from its delivery code. The list of codes is at the bottom of the page. A code that is not on the list is counted as Not classified.
      Each cell is one combination of length and delivery, with its DFW rate.
      A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.
      A combination with fewer than 30 attempts shows its attempts and no rate.
      These figures are for Fall 2022, the latest term with grades.
      course-formats#rate

---

    Code
      writeLines(unlist(course_format_method_notes(p, section)))
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We put each attempt in a format using the class schedule. Length comes from the part of the term the section is listed in, and delivery from its delivery code. The list of codes is at the bottom of the page. A code that is not on the list is counted as Not classified.
      Each column is one format and adds to 100%. It shows what share of the format's attempts came from each group of students. The first column is all sections together.
      The group is where the student stood when the term began: the registrar's classification at the end of their previous term, which goes by credits earned and includes transfer credit. New students are in their first term at their level, whether they came straight from high school or transferred. Not known means we have no record of the previous term.
      A format with fewer than 30 attempts that term has no column.
      Groups with less than 1% of the term's attempts are added together in one row.
      These figures are for Fall 2022, the latest term with grades.
      course-formats#share

---

    Code
      writeLines(unlist(course_format_method_notes(p, section)))
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We put each attempt in a format using the class schedule. Length comes from the part of the term the section is listed in, and delivery from its delivery code. The list of codes is at the bottom of the page. A code that is not on the list is counted as Not classified.
      A student's major is the primary major on their record for that term. A pre-major is its own group, apart from the major it leads to. A student with no major on record is counted as No major on record.
      Each kind of section is set beside the usual kind: full-term sections when the page reads how long a section runs, and in-person sections when it reads how it is delivered.
      Each major's two shares are its attempts in each kind, divided by all the attempts in that kind that term.
      The chart shows the 10 majors with the most attempts. The table behind it lists every major, and each of its two share columns adds to 100%.
      A major with fewer than 10 attempts in a kind of section is counted in All other majors there.
      A kind of section with fewer than 30 attempts that term, or with no major of 10 or more attempts, is not shown.
      Sections whose code is not on our list are left out here. The list at the bottom of the page counts them.
      The major is the student's own: a student in another department's course is counted under their own major.
      These figures are for Fall 2022, the latest term with grades.
      course-formats#majors

---

    Code
      writeLines(unlist(course_format_method_notes(p, section)))
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We put each attempt in a format using the class schedule. Length comes from the part of the term the section is listed in, and delivery from its delivery code. The list of codes is at the bottom of the page. A code that is not on the list is counted as Not classified.
      Each row is the college that offers the courses, and adds to 100%. It shows what share of the college's attempts are in each format.
      The college is the one that teaches the course, which may not be the student's own.
      These figures are for Fall 2022, the latest term with grades.
      course-formats#share

---

    Code
      writeLines(unlist(course_format_method_notes(p, "compare", cmp)))
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We keep only courses taught both ways in the same term, so each format is compared with in-person sections of the same course.
      A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.
      For each course we take the DFW rate of its in-person sections. We average those rates, giving each course the weight it has in the other format. That is the rate we would expect if the format made no difference. The gap is the actual rate minus the expected one.
      Then we make the two groups of students more alike, one step at a time. First we compare students who were at the same point when the term began (first term here, sophomore and so on). Then we also match them on the GPA they came in with. Then we also match on the section's length.
      Each step leaves out students who have no one like them in the other format, and says how many are left. The card shows the last step that still keeps at least half of the format's attempts. If no step does, it shows the comparison by course and term only, and says so.
      Term by Term compares the same courses but does not match the students.
      By Standing and GPA Coming In compares the same courses among one group of students at a time. First it takes students who were at the same point when the term began. Then, separately, it takes students who came in with a GPA in the same range. A first-term student has no GPA yet and is in a group of their own.
      Course by Course adds together the terms when a course was taught both ways.
      The ± after a gap is how far the gap could move just from which students happened to be counted (two standard errors of the difference). A gap smaller than its ± could be chance. We check every course this way, so about one in twenty courses with no real difference will look larger by chance alone.
      A group of similar students needs at least 10 attempts from in-person sections. A term needs at least 30 attempts in courses taught both ways to be in the line.
      A group of students with fewer than 30 attempts in courses taught both ways shows its count and no rate.
      A course with fewer than 20 attempts in either format shows its counts and no rate.
      Online courses here are taught by a separate online campus. To compare the same course online and in person, we put the two campuses together (ABQ + EA). Every other campus is kept apart.
      Students choose their sections, often for reasons we cannot see. A gap that remains after matching is a difference between similar students. It does not show what the format does.
      course-formats#same-course

---

    Code
      writeLines(format_course_format_comparison(cmp))
    Output
        The same course, taught two ways (against In person)
          Online: −5.3 ± 13.0 points a lower DFW rate than in-person sections in the same course and term, among students who stood in the same place when the term began and brought the same GPA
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
        By standing and GPA coming in: 3 groups; shown with a rate: 3
          Online       Standing       New students                     95   28.4% against  33.7%  gap −5.3 ± 13.0
          Online       Standing       Sophomore                        95   24.2% against  26.3%  gap −2.1 ± 11.8
          Online       GPA coming in  no GPA entering the term         95   28.4% against  33.7%  gap −5.3 ± 13.0
        Courses taught both ways: 2; with a gap larger than its ±: 0
          Online       MATH 1220  ABQ + EA       40 of    120 against     43 of    120  gap −2.5 ± 12.3
          Online       ENGL 1110  ABQ + EA       10 of     70 against     17 of     80  gap −7.0 ± 12.4

---

    Code
      writeLines(unlist(course_format_method_notes(p, "compare", cmp)))
    Output
      We start with the grades and late withdrawals in lower division courses taught at every campus, Fall 2019 to Fall 2022 (4 fall terms). Each one is an attempt: one student in one course in one term.
      We keep only courses taught both ways in the same term, so each format is compared with full-term sections of the same course.
      A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.
      For each course we take the DFW rate of its full-term sections. We average those rates, giving each course the weight it has in the other format. That is the rate we would expect if the format made no difference. The gap is the actual rate minus the expected one.
      Then we make the two groups of students more alike, one step at a time. First we compare students who were at the same point when the term began (first term here, sophomore and so on). Then we also match them on the GPA they came in with. Then we also match on how the section is delivered.
      Each step leaves out students who have no one like them in the other format, and says how many are left. The card shows the last step that still keeps at least half of the format's attempts. If no step does, it shows the comparison by course and term only, and says so.
      Term by Term compares the same courses but does not match the students.
      By Standing and GPA Coming In compares the same courses among one group of students at a time. First it takes students who were at the same point when the term began. Then, separately, it takes students who came in with a GPA in the same range. A first-term student has no GPA yet and is in a group of their own.
      Course by Course adds together the terms when a course was taught both ways.
      The ± after a gap is how far the gap could move just from which students happened to be counted (two standard errors of the difference). A gap smaller than its ± could be chance. We check every course this way, so about one in twenty courses with no real difference will look larger by chance alone.
      A group of similar students needs at least 10 attempts from full-term sections. A term needs at least 30 attempts in courses taught both ways to be in the line.
      A group of students with fewer than 30 attempts in courses taught both ways shows its count and no rate.
      A course with fewer than 20 attempts in either format shows its counts and no rate.
      Students choose their sections, often for reasons we cannot see. A gap that remains after matching is a difference between similar students. It does not show what the format does.
      course-formats#same-course

---

    Code
      writeLines(format_course_format_comparison(cmp))
    Output
        The same course, taught two ways (against Full term)
          First half: −2.5 ± 23.5 points a lower DFW rate than full-term sections in the same course and term, among students who stood in the same place when the term began and brought the same GPA
            20 of its 40 attempts have students alike in full-term sections: the closest match that keeps at least half of them. As they are, every course together, the gap is −10.3 points.
            As they are                                    40 of 40   17.5% against  27.8%  gap −10.3  GPA 2.60 / 2.64  first term 50.0% / 50.0%
            Same course, same term                         40 of 40   17.5% against  21.2%  gap −3.8  GPA 2.60 / 2.60  first term 50.0% / 50.0%
            + same standing when the term began            40 of 40   17.5% against  21.2%  gap −3.8  GPA 2.60 / 2.60  first term 50.0% / 50.0%
            + same GPA coming in (closest)                 20 of 40   25.0% against  27.5%  gap −2.5  GPA — / —  first term 100.0% / 100.0%
            + same delivery                                 0 of 40     — against    —  gap   —  GPA — / —  first term — / —
          Second half: −6.2 ± 14.0 points a lower DFW rate than full-term sections in the same course and term
            Only 40 of its 160 attempts are in a course also taught in full-term sections that term, under half: this speaks for those courses only. As they are, every course together, the gap is +1.0 points.
            As they are (closest)                        160 of 160   28.8% against  27.8%  gap  +1.0  GPA 2.65 / 2.64  first term 50.0% / 50.0%
            Same course, same term                        40 of 160   15.0% against  21.2%  gap −6.2  GPA 2.60 / 2.60  first term 50.0% / 50.0%
            + same standing when the term began           40 of 160   15.0% against  21.2%  gap −6.2  GPA 2.60 / 2.60  first term 50.0% / 50.0%
            + same GPA coming in                          20 of 160   20.0% against  27.5%  gap −7.5  GPA — / —  first term 100.0% / 100.0%
            + same delivery                                0 of 160     — against    —  gap   —  GPA — / —  first term — / —
        By standing and GPA coming in: 6 groups; shown with a rate: 0
          First half   Standing       New students                     20     — against    —  gap —
          First half   Standing       Sophomore                        20     — against    —  gap —
          First half   GPA coming in  no GPA entering the term         20     — against    —  gap —
          Second half  Standing       New students                     20     — against    —  gap —
          Second half  Standing       Sophomore                        20     — against    —  gap —
          Second half  GPA coming in  no GPA entering the term         20     — against    —  gap —
        Courses taught both ways: 2; with a gap larger than its ±: 0
          First half   ENGL 1110  ABQ             7 of     40 against     17 of     80  gap −3.8 ± 15.1
          Second half  ENGL 1110  ABQ             6 of     40 against     17 of     80  gap −6.2 ± 14.5

