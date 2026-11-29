# the text preview says what was counted, and that it is not a cause

    Code
      writeLines(format_holds_leaving(p))
    Output
      # Holds and coming back: Undergraduate students
      Terms read: Fall 2025.
      The next term's registration opened: Spring 2026 on 2025-11-03.
      Counted: 16 student-terms that could come back the next term.
      Read apart: 1 who withdrew from every course that term.
      Left out:
                1  Awarded a degree that term
                1  Next term not yet settled, or has no class list
                1  No registration opening day for the next term: its class list has no status dates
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
      
      ## Who withdrew from every course
                                                    Students     Back
        A hold that stops registering                      1     0.0%
        A hold not yet decided                             0        —
        Only a step everyone takes                         0        —
        Only holds that do not stop registering            0        —
        No hold                                            0        —
      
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

