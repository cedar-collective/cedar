# one course's sections can draw together on one campus and apart on another

    Code
      cat(.dfw_dash_spread(p$sections, 15L), sep = "\n")
    Output
        How far apart, in points beyond what chance gives sections of their sizes (Fall 2019 to Fall 2022; a direction is read from 4 or more terms):
          Every course and term: 17.3 over 12 course-terms in 3 courses (lowest section 16.7%, highest 45.8% on average).
          Every course, by term: 17.0, 16.3, 17.0, 19.0 (3, 3, 3, 3 courses): no clear change, the fitted line from 16.3 to 18.3.
          MATH 1220 (ABQ)    24.9 over 4 terms (3.0 sections a term; lowest 17.5%, highest 57.5% on average): spreading, the fitted line from 0.0 to 39.9.
          MATH 1220 (GA)     24.9 over 4 terms (3.0 sections a term; lowest 17.5%, highest 57.5% on average): consolidating, the fitted line from 39.9 to 0.0.
          ENGL 1110 (ABQ)    0.0 over 4 terms (4.0 sections a term; lowest 15.0%, highest 22.5% on average): no clear change, the fitted line from 0.0 to 0.0.

# a short history has an average and no direction, and an unreadable term is left out

    Code
      cat(.dfw_dash_spread(three_falls, 15L), sep = "\n")
    Output
        How far apart, in points beyond what chance gives sections of their sizes (Fall 2020 to Fall 2022; a direction is read from 4 or more terms):
          Every course and term: 17.1 over 6 course-terms in 2 courses (lowest section 13.3%, highest 45.0% on average).
          Every course, by term: 0.0, 22.1, 23.8 (2, 2, 2 courses): too few terms for a direction.
          Not listed: 2 courses read in fewer than 4 terms.

---

    Code
      cat(.dfw_dash_spread(ea, 15L), sep = "\n")
    Output
        How far apart: no course-term in scope has a spread between sections to read.

---

    Code
      cat(.dfw_dash_spread(s, 15L), sep = "\n")
    Output
        How far apart, in points beyond what chance gives sections of their sizes (Fall 2019 to Fall 2022; a direction is read from 4 or more terms):
          Every course and term: 14.5 over 7 course-terms in 2 courses (lowest section 18.6%, highest 44.3% on average).
          Every course, by term: 0.0, 0.0, 22.1, 38.5 (2, 2, 2, 1 courses): spreading, the fitted line from 0.0 to 35.4.
          MATH 1220 (ABQ)    24.9 over 4 terms (3.0 sections a term; lowest 17.5%, highest 57.5% on average): spreading, the fitted line from 0.0 to 39.9.
          Not listed: 1 course read in fewer than 4 terms.
          Left out: 1 course-term in which no student, or every student, got a DFW grade.

# the dashboard names colleges and carries the course board's window

    Code
      describe_dfw_rates_scope(p)
    Output
                                      Courses                                  Campus 
                             "lower division"                          "every campus" 
                                   Terms read                                Attempts 
      "Fall 2019 to Fall 2022 (4 fall terms)"                                   "560" 
                               Grades through 
                                  "Fall 2022" 
    Code
      describe_dfw_rates_scope(build_dfw_dashboard(df_attempts, test_dims, modifyList(
        df01_fall_opt, list(campus = "EA"))))
    Output
                                      Courses                                  Campus 
                             "lower division"                                    "EA" 
                                   Terms read                                Attempts 
      "Fall 2019 to Fall 2022 (4 fall terms)"                                   "120" 
                               Grades through 
                                  "Fall 2022" 

# a college's text preview and scope bar name its courses

    Code
      describe_dfw_rates_scope(as)
    Output
                                                        Courses 
      "lower division, offered by College of Arts and Sciences" 
                                                         Campus 
                                                 "every campus" 
                                                     Terms read 
                        "Fall 2019 to Fall 2022 (4 fall terms)" 
                                                       Attempts 
                                                          "400" 
                                                 Grades through 
                                                    "Fall 2022" 
    Code
      cat(format_dfw_dashboard(as))
    Output
      DFW: lower-division courses offered by College of Arts and Sciences, fall terms, every campus, graded through Fall 2022. DFW is every grade but A+ to C and CR, plus late withdrawals; early drops are left out.
      
      1. How College of Arts and Sciences is doing
        Fall 2019     20.0%  20 of 100 DFW  (W 7, F 9, D or C- 4, other 0)
        Fall 2020     35.0%  35 of 100 DFW  (W 11, F 13, D or C- 11, other 0)
        Fall 2021     26.0%  26 of 100 DFW  (W 8, F 11, D or C- 7, other 0)
        Fall 2022     42.0%  42 of 100 DFW  (W 13, F 17, D or C- 12, other 0)
        Trend: 20.0% for Fall 2019, 42.0% for Fall 2022. Across the 4 terms the fitted line moves +5.7 points a year, where chance and the terms' own scatter give about 6.9: steady.
        Beside UNM's own rate:
        Fall 2019     20.0%  UNM  22.9%  -2.9 points
        Fall 2020     35.0%  UNM  31.4%  +3.6 points
        Fall 2021     26.0%  UNM  22.9%  +3.1 points
        Fall 2022     42.0%  UNM  32.1%  +9.9 points
      
      2. Where the DFW grades are (Fall 2020, Fall 2021, Fall 2022)
        103 DFW grades in 300 attempts (34.3%) over 3 campus-courses. The top 1 hold a quarter of them; the top 2 hold half.
          #  course             college                          tries    DFW   rate  share    cum  trend
          1  MATH 1220 (ABQ)    College of Arts and Sciences        90     37  41.1%  35.9%  35.9%  rising (worse)
          2  PSYC 1110 (ABQ)    College of Arts and Sciences       120     36  30.0%  35.0%  70.9%  steady, swings
          3  MATH 1220 (EA)     College of Arts and Sciences        90     30  33.3%  29.1% 100.0%  steady
      
      3. What is changing (every fall term with 30 or more attempts; the courses listed in 2)
        Rising: 1 listed course, most DFW grades first:
          MATH 1220 (ABQ)     20.0% ->  53.3% (Fall 2019 to Fall 2022), +11.0 points a year
        Falling: 0 listed courses.
        Swinging more than courses usually do (a typical course moves 0.0 points a term beyond chance; 3 courses tested at once): 1, most DFW grades first:
          PSYC 1110 (ABQ)    19.0 points a term around its line
      
      4. Sections that disagree
        How far apart, in points beyond what chance gives sections of their sizes (Fall 2019 to Fall 2022; a direction is read from 4 or more terms):
          Every course and term: 24.9 over 4 course-terms in 1 course (lowest section 17.5%, highest 57.5% on average).
          Every course, by term: 0.0, 0.0, 36.9, 38.5 (1, 1, 1, 1 courses): spreading, the fitted line from 0.0 to 39.9.
          MATH 1220 (ABQ)    24.9 over 4 terms (3.0 sections a term; lowest 17.5%, highest 57.5% on average): spreading, the fitted line from 0.0 to 39.9.
      
      5. By campus, every campus (first term -> last, trend)
        ABQ                                   14.3% ->  45.7%  steady
        EA                                    33.3% ->  33.3%  steady
      
      6. By department (first term -> last, trend)
        Mathematics and Statistics            26.7% ->  43.3%  rising (worse)
        Psychology                            10.0% ->  40.0%  steady

# the DFW dashboard's text preview

    Code
      cat(format_dfw_dashboard(p))
    Output
      DFW: lower-division courses, fall terms, every campus, graded through Fall 2022. DFW is every grade but A+ to C and CR, plus late withdrawals; early drops are left out.
      
      1. How UNM is doing
        Fall 2019     22.9%  32 of 140 DFW  (W 11, F 13, D or C- 8, other 0)
        Fall 2020     31.4%  44 of 140 DFW  (W 15, F 17, D or C- 12, other 0)
        Fall 2021     22.9%  32 of 140 DFW  (W 10, F 15, D or C- 7, other 0)
        Fall 2022     32.1%  45 of 140 DFW  (W 13, F 19, D or C- 12, other 1)
        Trend: 22.9% for Fall 2019, 32.1% for Fall 2022. Across the 4 terms the fitted line moves +1.9 points a year, where chance and the terms' own scatter give about 5.0: steady.
      
      2. Where the DFW grades are (Fall 2020, Fall 2021, Fall 2022)
        121 DFW grades in 420 attempts (28.8%) over 4 campus-courses. The top 1 hold a quarter of them; the top 2 hold half.
          #  course             college                          tries    DFW   rate  share    cum  trend
          1  MATH 1220 (ABQ)    College of Arts and Sciences        90     37  41.1%  30.6%  30.6%  rising (worse)
          2  PSYC 1110 (ABQ)    College of Arts and Sciences       120     36  30.0%  29.8%  60.3%  steady, swings
          3  MATH 1220 (EA)     College of Arts and Sciences        90     30  33.3%  24.8%  85.1%  steady
          4  ENGL 1110 (ABQ)    University College                 120     18  15.0%  14.9% 100.0%  falling (better)
      
      3. What is changing (every fall term with 30 or more attempts; the courses listed in 2)
        Rising: 1 listed course, most DFW grades first:
          MATH 1220 (ABQ)     20.0% ->  53.3% (Fall 2019 to Fall 2022), +11.0 points a year
        Falling: 1 listed course, most DFW grades first:
          ENGL 1110 (ABQ)     30.0% ->   7.5% (Fall 2019 to Fall 2022), -7.5 points a year
        Swinging more than courses usually do (a typical course moves 0.0 points a term beyond chance; 4 courses tested at once): 1, most DFW grades first:
          PSYC 1110 (ABQ)    19.0 points a term around its line
      
      4. Sections that disagree
        How far apart, in points beyond what chance gives sections of their sizes (Fall 2019 to Fall 2022; a direction is read from 4 or more terms):
          Every course and term: 13.1 over 8 course-terms in 2 courses (lowest section 16.2%, highest 40.0% on average).
          Every course, by term: 0.0, 0.0, 22.1, 23.8 (2, 2, 2, 2 courses): spreading, the fitted line from 0.0 to 24.8.
          MATH 1220 (ABQ)    24.9 over 4 terms (3.0 sections a term; lowest 17.5%, highest 57.5% on average): spreading, the fitted line from 0.0 to 39.9.
          ENGL 1110 (ABQ)    0.0 over 4 terms (4.0 sections a term; lowest 15.0%, highest 22.5% on average): no clear change, the fitted line from 0.0 to 0.0.
      
      5. By campus, every campus (first term -> last, trend)
        ABQ                                   20.0% ->  31.8%  steady
        EA                                    33.3% ->  33.3%  steady
      
      6. By college (first term -> last, trend)
        College of Arts and Sciences          20.0% ->  42.0%  steady
        University College                    30.0% ->   7.5%  falling (better)
      
      7. By classification, where each student stood when the term began (first term -> last, trend)
        New students                          25.7% ->  34.3%  steady
        Sophomore                             20.0% ->  30.0%  steady
        Fall 2022: share of attempts -> share of DFW grades
          New students                       50.0% of attempts (70), 53.3% of DFW grades (24)
          Sophomore                          50.0% of attempts (70), 46.7% of DFW grades (21)

# who struggles in every course: the groups and courses on the page, and its text preview

    Code
      cat(.dfw_dash_struggle(p, 15L), sep = "\n")
    Output
      8. Who struggles in every course (Fall 2020, Fall 2021, Fall 2022)
        Each group's DFW rate beside everyone else's, and beside students with the same GPA (points):
          Pell eligibility                 Pell eligible           34.6% of     78 attempts, others  12.5%:  +22.1; same GPA   +6.9
          First generation                 First generation        50.0% of     24 attempts, others  19.0%:  +31.0; same GPA  +25.0
          Race and ethnicity               Hispanic                28.1% of     96 attempts, others  16.7%:  +11.5; same GPA    —
          Race and ethnicity               White                   18.8% of     48 attempts, others  26.5%:   -7.7; same GPA   +7.1
          Race and ethnicity               Asian                    0.0% of      6 attempts, others  25.0%:    —; same GPA    —
          High-school GPA (new students)   2.76 to 3.25            41.7% of     36 attempts, others   0.0%:  +41.7; same GPA    —
          High-school GPA (new students)   above 3.75               0.0% of     12 attempts, others  41.7%:  -41.7; same GPA    —
        Left out of the same-GPA gap: 6 of 150 attempts in these terms, with no GPA history we can rebuild.
        Courses whose students get DFW grades in more of their other courses than students with the same GPA (1 of 2 read; beyond chance in 3 or more terms):
          ENGL 1110X (ABQ)    75.0% in their other courses against  25.0% expected  +50.0  (12 students)

# with no student to compare by GPA the section lists no course and draws no group, and says so in its text

    Code
      cat(.dfw_dash_struggle(p, 15L), sep = "\n")
    Output
      8. Who struggles in every course (Fall 2020, Fall 2021, Fall 2022)
        Each group's DFW rate beside everyone else's, and beside students with the same GPA (points):
        Left out of the same-GPA gap: 0 of 0 attempts in these terms, with no GPA history we can rebuild.
        Courses whose students get DFW grades in more of their other courses than students with the same GPA (0 of 0 read; beyond chance in 3 or more terms):
          none

