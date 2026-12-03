# the text preview says what was counted, and that it is not a cause

    Code
      writeLines(format_holds_leaving(p))
    Output
      # Holds and coming back: Undergraduate students
      Terms read: Fall 2025.
      Terms not read: Fall 2024 (the term after has no registration dates); Spring 2026 (no holds pull on or after the opening day).
      The next term's registration opened: Spring 2026 on 2025-11-03.
      Counted: 16 student-terms that could come back the next term.
      Kept out of every other number, and counted on their own below: 6 who withdrew from every course that term.
      Left out:
                1  Awarded a degree that term
                1  Next term not yet settled, or has no class list
                1  The day the next term's registration opened is unknown: its class list has no registration dates
                1  No holds pull for the term dated on or after that opening day
      
      ## Came back the next term, by what stood in the way on the opening day
                                                    Students     Back
        A hold that stops registering                      6    83.3%
        A hold not yet decided                             2   100.0%
        Only a step everyone takes                         1   100.0%
        Only holds that do not stop registering            1     0.0%
        No hold                                            6    83.3%
      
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
      
      ## Once the hold ended, those who came back registered
                                               Stops      Step
        Registered while it was in force           1         0
        The day it ended or the next               1         0
        2 to 7 days after                          0         1
        8 to 30 days after                         1         0
        More than 30 days after                    1         0
        No registration date                       1         0
      
      ## Registered while a code that stops registering was in force
        Code   Kind              Back  While on    Share
        BP     money                4         1    25.0%
        AV     step                 1         0     0.0%
      
      ## Days from the opening day to registering, for those who came back (median)
        A hold that stops registering                     20
        A hold not yet decided                             5
        Only a step everyone takes                        11
        Only holds that do not stop registering            —
        No hold                                            1
      
      Not a cause: students with a hold differ from students without one in ways GPA and credits do not capture, so these differences do not say that lifting a hold would bring a student back.

# terms not read are listed together under the reason they share

    Code
      cat(holds_terms_not_read_text(not_read), "\n")
    Output
      Fall 2024 (the term after has no registration dates); Spring 2026 (no holds pull on or after the opening day) 
    Code
      cat(holds_terms_not_read_text(shared), "\n")
    Output
      Fall 2019, Fall 2024 (the term after has no registration dates); Spring 2026 (no holds pull on or after the opening day) 

# the two tabs' words: the scope and the comparison's arithmetic

    Code
      print(describe_holds_leaving_scope(holds_leaving_hr01))
    Output
                                                                                                             Students 
                                                                                                      "Undergraduate" 
                                                                                                           Terms read 
                                                                                                          "Fall 2025" 
                                                                                                       Terms not read 
      "Fall 2024 (the term after has no registration dates); Spring 2026 (no holds pull on or after the opening day)" 
                                                                                                      Could come back 
                                                                                                                 "16" 
                                                                                           Withdrew from every course 
                                                             "6, kept out of every number here but their own section" 
                                                                                                             Left out 
                                                                                                                  "4" 
                                                                                                      Returns through 
                                                                                                                  "—" 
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

