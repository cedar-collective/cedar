# HR02: a topic's row as the page draws it: its lines, its figures, its gap, its scale and its terms

    Code
      str(held[c("figure", "reading")])
    Output
      List of 2
       $ figure : chr "37.5%"
       $ reading: chr "Had a hold that stops registering"
    Code
      as.data.frame(held$parts)
    Output
        value          label series
      1     6 of 16 students      1
    Code
      str(gap[c("figure", "unit", "reading")])
    Output
      List of 3
       $ figure : chr "−6.7"
       $ unit   : chr "points"
       $ reading: chr "Came back less often"
    Code
      as.data.frame(gap$parts)
    Output
        value                         label series
      1 80.0% A hold that stops registering      1
      2 86.7%   Students alike with no hold     NA
    Code
      str(holds_glance_takeaway(holds_leaving_hr02, "late", "spring")[c("figure",
        "unit", "reading")])
    Output
      List of 3
       $ figure : chr "+50.0"
       $ unit   : chr "points"
       $ reading: chr "Registered late more often"
    Code
      print(shown)
    Output
             term       blocking          step           none                     gap
      1 Fall 2025 2 of 4 · 50.0% 0 of 1 · 0.0% 2 of 5 · 40.0% +10.0 (could be chance)
        chance
      1   66.5
    Code
      print(holds_glance_table(holds_leaving_hr02, "back", "spring"))
    Output
               term       blocking alike                     gap chance
      1 Spring 2025 1 of 2 · 50.0% 66.7% −16.7 (could be chance)   89.2

# the text preview says what was counted, and that it is not a cause

    Code
      writeLines(format_holds_leaving(holds_leaving_hr01))
    Output
      # Holds and coming back: Undergraduate students
      Terms read: Fall 2025.
      Terms not read: Fall 2024 (the next term's records have no registration dates); Spring 2026 (the holds report was downloaded before registration opened).
      The next term's registration opened: Spring 2026 on 2025-11-03.
      Counted: 16 student-terms that could come back the next term.
      Kept out of every other number, and counted on their own below: 6 who withdrew from every course that term.
      Left out:
                1  were awarded a degree that term
                0  finished a degree the next summer, or had applied to in a summer whose degrees are not recorded yet
                1  were enrolled in a term whose next term is not complete in our records yet
                1  were enrolled in a term whose next term's records have no registration dates, so we do not know the day registration opened
                1  were enrolled in a term whose holds report was downloaded before registration opened
      Returns judged through Spring 2026, the last settled term.
      
      ## Came back the next term, by what stood in the way on the opening day
                                                    Students     Back
        A hold that stops registering                      6    83.3%
        A hold not yet decided                             2   100.0%
        Only a step everyone takes                         1   100.0%
        Only holds that do not stop registering            1     0.0%
        No hold                                            6    83.3%
      
      ## At a glance, term by term
        Fall to spring, students: 37.5%. Had a hold that stops registering (6 of 16 students)
        Term                              Stops                     Step
        Fall 2025               6 of 16 · 37.5%           1 of 16 · 6.2%
        Fall to spring, registered late: +10.0 points. Registered late more often (50.0% A hold that stops registering; 40.0% No hold). Chance alone: ±66.5 points, so this gap could be chance
        Term                              Stops                     Step                  No hold                    Gap        ±
        Fall 2025                2 of 4 · 50.0%            0 of 1 · 0.0%           2 of 5 · 40.0% +10.0 (could be chance)     66.5
        Fall to spring, came back: −6.7 points. Came back less often (80.0% A hold that stops registering; 86.7% Students alike with no hold). Chance alone: ±35.7 points, so this gap could be chance
        Term                              Stops                    Alike                    Gap        ±
        Fall 2025                4 of 5 · 80.0%                    86.7% −6.7 (could be chance)     35.7
      
      ## Among students alike in GPA and credits entering the term
        A hold that stops registering: 80.0% came back, against 86.7% for students with no hold in the same cells; 5 students in 2 cells, 1 in cells with fewer than 2 students with no hold to compare
        Only holds that do not stop registering: 0.0% came back, against 66.7% for students with no hold in the same cells; 1 student in 1 cell, 0 in cells with fewer than 2 students with no hold to compare
        Not placed in a cell: 1 whose running credits cannot be rebuilt; credits are those attempted here, without transfer credit.
      
      ## Cell by cell: came back, each held group beside no hold
        A rate needs 2 of the group's students in the cell.
                                                   No hold     Back     Stops     Back     Gap     Other     Back     Gap
        GPA below 2.5 · 30 to 59 credits                 3    66.7%         2    50.0%   -16.7         1        —       —
        GPA 3.0 to 3.49 · under 30 credits               2   100.0%         3   100.0%    +0.0         0        —       —
        No GPA yet · under 30 credits                    0        —         1        —       —         0        —       —
      
      ## Who withdrew from every course
                                                    Students     Back
        A hold that stops registering                      3    33.3%
        A hold not yet decided                             1     0.0%
        Only a step everyone takes                         1     0.0%
        Only holds that do not stop registering            0        —
        No hold                                            1     0.0%
      
      ## Of those, when the hold began against the days they withdrew
        Withdrawals dated: 5 of 6 student-terms. Shares are of the group's students with a dated withdrawal.
                                                     Before they withdrew   As they withdrew   After they withdrew   Withdrawal not dated
        A hold that stops registering                           1 · 33.3%          1 · 33.3%             1 · 33.3%                      0
        A hold not yet decided                                   0 · 0.0%         1 · 100.0%              0 · 0.0%                      0
        Only a step everyone takes                                      —                  —                     —                      1
        Only holds that do not stop registering                         —                  —                     —                      0
      
      ## Each group's trend, by term type
                                                                    Terms  Points a year                    Trend
        Fall to spring: A hold that stops registering                   1              —   Too few terms to judge
        Fall to spring: A hold not yet decided                          1              —   Too few terms to judge
        Fall to spring: Only a step everyone takes                      1              —   Too few terms to judge
        Fall to spring: Only holds that do not stop registering         1              —   Too few terms to judge
        Fall to spring: No hold                                         1              —   Too few terms to judge
      
      ## Came back, by the office that placed a hold in force on the opening day
        Bursar               A hold that stops registering              BP                 6    83.3%
        Student Health       A hold not yet decided                     CV                 2   100.0%
        Advisement           Only a step everyone takes                 AV                 1   100.0%
        Bursar               Only holds that do not stop registering    BA                 1     0.0%
        No office recorded   A hold not yet decided                     ZZ                 1   100.0%
      
      ## Came back, by each code in force on the opening day
        Code   Stops       Kind          Students     Back
        BP     yes         money                6    83.3%
        CV     undecided   health               2   100.0%
        AV     yes         step                 1   100.0%
        BA     no          money                1     0.0%
        ZZ     not in file —                    1   100.0%
      
      ## When those who came back first registered
                                                        Back     Dated  First week     Later  Last 30 days  After it began  Median days
        A hold that stops registering                      5         4           1         1             1               1           34
        A hold not yet decided                             2         2           1         0             0               0            5
        Only a step everyone takes                         1         1           0         1             0               0           11
        Only holds that do not stop registering            0         0           0         0             0               0            —
        No hold                                            5         5           3         0             1               1            2
      
      ## When the hold ended, for those with a registration date
                                                                 Stops      Step
        In registration's first week                                 2         1
        Later, over 30 days before their first class                 1         0
        In the 30 days before their first class                      0         0
        In their first two weeks of classes                          1         0
        Two weeks or more into their classes                         0         0
        Still on as last seen                                        0         0
      
      ## Once the hold ended, those who came back registered
                                                                 Stops      Step
        Registered while it was in force                             1         0
        The day it ended or the next                                 1         0
        2 to 7 days after                                            0         1
        8 to 30 days after                                           1         0
        More than 30 days after                                      1         0
        No registration date                                         1         0
      
      ## Of each registration band, registered how long after the hold ended
                 First registered                                    Students  Within a week   8 to 30 days   Over 30 days  Before it ended
        Stops    In registration's first week                               1         0 0.0%         0 0.0%         0 0.0%         1 100.0%
        Stops    Later, over 30 days before their first class               1         0 0.0%       1 100.0%         0 0.0%           0 0.0%
        Stops    In the 30 days before their first class                    1         0 0.0%         0 0.0%       1 100.0%           0 0.0%
        Stops    Once their first class had begun                           1       1 100.0%         0 0.0%         0 0.0%           0 0.0%
        Step     In registration's first week                               0            0 —            0 —            0 —              0 —
        Step     Later, over 30 days before their first class               1       1 100.0%         0 0.0%         0 0.0%           0 0.0%
        Step     In the 30 days before their first class                    0            0 —            0 —            0 —              0 —
        Step     Once their first class had begun                           0            0 —            0 —            0 —              0 —
      
      ## Registered while a code that stops registering was in force
        Code   Kind              Back  While on    Share
        BP     money                4         1    25.0%
        AV     step                 1         0     0.0%
      
      ## The term they registered for: graded courses that ended in a D, F or W
        Read through Spring 2026, the last term with grades: 11 students with a registration date; 0 more registered for a term with no grades yet; 1 in no GPA band. A rate needs 2 students.
        Every student:
                             First registered                                    Students   Courses      DFW    GPA
        No hold              In registration's first week                               3         6    33.3%   2.67
        No hold              Later, over 30 days before their first class               0         0        —      —
        No hold              In the 30 days before their first class                    1         1        —      —
        No hold              Once their first class had begun                           1         2        —   2.00
        A step only          In registration's first week                               0         0        —      —
        A step only          Later, over 30 days before their first class               1         1        —   3.00
        A step only          In the 30 days before their first class                    0         0        —      —
        A step only          Once their first class had begun                           0         0        —      —
        Stops registering    In registration's first week                               1         2        —   2.00
        Stops registering    Later, over 30 days before their first class               1         2        —   3.00
        Stops registering    In the 30 days before their first class                    1         2        —   3.00
        Stops registering    Once their first class had begun                           1         1        —   3.00
        GPA coming in below 2.5:
                             First registered                                    Students   Courses      DFW    GPA
        No hold              In registration's first week                               1         2        —   2.00
        No hold              Later, over 30 days before their first class               0         0        —      —
        No hold              In the 30 days before their first class                    0         0        —      —
        No hold              Once their first class had begun                           1         2        —   2.00
        A step only          In registration's first week                               0         0        —      —
        A step only          Later, over 30 days before their first class               0         0        —      —
        A step only          In the 30 days before their first class                    0         0        —      —
        A step only          Once their first class had begun                           0         0        —      —
        Stops registering    In registration's first week                               1         2        —   2.00
        Stops registering    Later, over 30 days before their first class               0         0        —      —
        Stops registering    In the 30 days before their first class                    0         0        —      —
        Stops registering    Once their first class had begun                           0         0        —      —
        GPA coming in 2.5 to 2.99:
                             First registered                                    Students   Courses      DFW    GPA
        No hold              In registration's first week                               0         0        —      —
        No hold              Later, over 30 days before their first class               0         0        —      —
        No hold              In the 30 days before their first class                    0         0        —      —
        No hold              Once their first class had begun                           0         0        —      —
        A step only          In registration's first week                               0         0        —      —
        A step only          Later, over 30 days before their first class               0         0        —      —
        A step only          In the 30 days before their first class                    0         0        —      —
        A step only          Once their first class had begun                           0         0        —      —
        Stops registering    In registration's first week                               0         0        —      —
        Stops registering    Later, over 30 days before their first class               0         0        —      —
        Stops registering    In the 30 days before their first class                    0         0        —      —
        Stops registering    Once their first class had begun                           0         0        —      —
        GPA coming in 3.0 to 3.49:
                             First registered                                    Students   Courses      DFW    GPA
        No hold              In registration's first week                               2         4    25.0%   3.00
        No hold              Later, over 30 days before their first class               0         0        —      —
        No hold              In the 30 days before their first class                    0         0        —      —
        No hold              Once their first class had begun                           0         0        —      —
        A step only          In registration's first week                               0         0        —      —
        A step only          Later, over 30 days before their first class               1         1        —   3.00
        A step only          In the 30 days before their first class                    0         0        —      —
        A step only          Once their first class had begun                           0         0        —      —
        Stops registering    In registration's first week                               0         0        —      —
        Stops registering    Later, over 30 days before their first class               1         2        —   3.00
        Stops registering    In the 30 days before their first class                    1         2        —   3.00
        Stops registering    Once their first class had begun                           1         1        —   3.00
        GPA coming in 3.5 or higher:
                             First registered                                    Students   Courses      DFW    GPA
        No hold              In registration's first week                               0         0        —      —
        No hold              Later, over 30 days before their first class               0         0        —      —
        No hold              In the 30 days before their first class                    0         0        —      —
        No hold              Once their first class had begun                           0         0        —      —
        A step only          In registration's first week                               0         0        —      —
        A step only          Later, over 30 days before their first class               0         0        —      —
        A step only          In the 30 days before their first class                    0         0        —      —
        A step only          Once their first class had begun                           0         0        —      —
        Stops registering    In registration's first week                               0         0        —      —
        Stops registering    Later, over 30 days before their first class               0         0        —      —
        Stops registering    In the 30 days before their first class                    0         0        —      —
        Stops registering    Once their first class had begun                           0         0        —      —
      
      Not a cause: students with a hold differ from students without one in ways GPA and credits do not capture, so these differences do not say that lifting a hold would bring a student back, and students who register late differ from those who register early in ways a GPA does not hold.

# terms not read are listed together under the reason they share

    Code
      cat(holds_terms_not_read_text(not_read), "\n")
    Output
      Fall 2024 (the next term's records have no registration dates); Spring 2026 (the holds report was downloaded before registration opened) 
    Code
      cat(holds_terms_not_read_text(shared), "\n")
    Output
      Fall 2019, Fall 2024 (the next term's records have no registration dates); Spring 2026 (the holds report was downloaded before registration opened) 

# the two tabs' words: the scope and the comparison's arithmetic

    Code
      print(describe_holds_leaving_scope(holds_leaving_hr01))
    Output
                                                                                                                                        Students 
                                                                                                                                 "Undergraduate" 
                                                                                                                                      Terms read 
                                                                                                                                     "Fall 2025" 
                                                                                                                                  Terms not read 
      "Fall 2024 (the next term's records have no registration dates); Spring 2026 (the holds report was downloaded before registration opened)" 
                                                                                                                                 Could come back 
                                                                                                                                            "16" 
                                                                                                                      Withdrew from every course 
                                                                                        "6, kept out of every number here but their own section" 
                                                                                                                                        Left out 
                                                                                                                                             "4" 
                                                                                                                                 Returns through 
                                                                                                                                   "Spring 2026" 
    Code
      cat(holds_band_finding(holds_leaving_hr01$return$bands$blocking)$arithmetic,
      "\n")
    Output
      5 students in 2 cells of GPA and credits entering the term. The rate expected of them is each cell's rate among students with no hold, weighted by how many of them are in it. 1 more was in cells with fewer than 2 students with no hold, and is not compared. 
    Code
      cat(holds_band_finding(holds_leaving_hr01$return$bands$not_blocking)$arithmetic,
      "\n")
    Output
      1 student in 1 cell of GPA and credits entering the term. The rate expected of them is each cell's rate among students with no hold, weighted by how many of them are in it. 

