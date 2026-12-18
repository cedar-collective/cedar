# XC01: with attempts and boards the payload counts each plan's required courses

    Code
      cat(format_graduation_dashboard(p)[-(1:25)], sep = "\n")
    Output
      
      ## By department
                                                   Left Finished  Left %     120+  Standards   Pell
        Anthropology                                  2        1   66.7%        0          0      2
        History                                       2        0  100.0%        2          1      1
      
      ## By major
                                                   Left Finished  Left %     120+  Standards   Pell
        Anthropology                                  2        1   66.7%        0          0      2
        History                                       2        0  100.0%        2          1      1
      
      ## The courses their plan names, and how often the students who took them here failed them
      Half of these students left with 119 earned credits or more. Half had earned 119 or fewer of their credits here. 1 of 4 earned most of their credits somewhere else.
      Of the 4 students who left without a degree with 90 earned credits or more, 4 were in a program we have a degree plan for, and 0 were not. Plans with fewer than 2 such students are not listed: 0 (0 students).
      Took: a grade or a late withdrawal here. Never passed: failed it, and no pass by the last term. Passed later: failed it, then passed.
      None: no attempt here, left out of the shares. Finished: the program's students who finished and took it here; Failed once: of them, failed it at least once.
      A share needs 2 students who took the course here. -- : under that, or no one had taken a course under this code by then.
      
      ### Anthropology B.A.
      2 students in this program left without a degree with 90 earned credits or more, 1 of them pre-majors. The plan also has 0 choices and elective places, which we do not look at.
        Course         Took   Never passed   Passed later   None | Finished    Failed once
        ANTH 101          1      1      --      0      --      1 |        1      1      --
      
      ### History B.A.
      2 students in this program left without a degree with 90 earned credits or more, 0 of them pre-majors. The plan also has 2 choices and elective places, which we do not look at, and 1 course no one had yet taken under its current number.
        Course         Took   Never passed   Passed later   None | Finished    Failed once
        HIST 1101         2      0    0.0%      1   50.0%      0 |        0      0      --
        HIST 201          1      0      --      0      --      1 |        0      0      --
        HIST 201L         1      1      --      0      --      1 |        0      0      --
        HIST 900         --     --      --     --      --     -- |       --     --      --
      
      ## Each fall's first-time students: still here, and at what pace
      
      No entering class of first-time students can be read at the start of its second year yet.
      
      No entering class of first-time students can be read at the start of its third year yet.
      
      No entering class of first-time students can be read at the start of its fourth year yet.
      
      No entering class of first-time students can be read at the start of its fifth year yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        No class has credits on record.
      
      ## Each fall's new transfer students who brought under 30 credits: still here, and at what pace
      
      No entering class of new transfer students who brought under 30 credits can be read at the start of its second year here yet.
      
      No entering class of new transfer students who brought under 30 credits can be read at the start of its third year here yet.
      
      No entering class of new transfer students who brought under 30 credits can be read at the start of its fourth year here yet.
      
      No entering class of new transfer students who brought under 30 credits can be read at the start of its fifth year here yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        No class has credits on record.
      
      ## Each fall's new transfer students who brought 30 to 59 credits: still here, and at what pace
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its second year here yet.
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its third year here yet.
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its fourth year here yet.
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its fifth year here yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        No class has credits on record.
      
      ## Each fall's new transfer students who brought 60 or more credits: still here, and at what pace
      
      No entering class of new transfer students who brought 60 or more credits can be read at the start of its second year here yet.
      
      No entering class of new transfer students who brought 60 or more credits can be read at the start of its third year here yet.
      
      No entering class of new transfer students who brought 60 or more credits can be read at the start of its fourth year here yet.
      
      No entering class of new transfer students who brought 60 or more credits can be read at the start of its fifth year here yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        No class has credits on record.
      
      ## Reaching 90 earned credits with no degree yet
      We have no record of a student here reaching 90 earned credits without a degree.
      Not placed: 0 whose record began before the class lists or whose credit from elsewhere is not on record, 0 already past it in their first term on record, 0 who already held a degree.

# XC01: the page's words

    Code
      cat(format_graduation_dashboard(p), sep = "\n")
    Output
      # Graduation: students who left without a degree
      Enrollment settled through Fall 2022; degrees posted through Fall 2022. 2 last terms are too recent to judge (everyone still enrolled is among them).
      
      Of the 8 students whose last term was between Fall 2020 and Spring 2021, 1 holds a degree and 7 left without one. 4 of those who left had 90 earned credits or more, 2 of them 120 or more.
      
      ## By credits earned when they stopped
        Credits           Left At line   Share    Pell     GPA <2  160+ att.   Either
        Under 30             1       0   14.3%      --       0.0%       0.0%     0.0%
        30 to 59             0       0    0.0%      --         --         --       --
        60 to 89             1       0   14.3%    0.0%       0.0%       0.0%     0.0%
        90 to 104            1       1   14.3%  100.0%       0.0%       0.0%     0.0%
        105 to 119           1       1   14.3%  100.0%         --       0.0%       --
        120 or more          2       2   28.6%   50.0%      50.0%      50.0%    50.0%
        Not recorded         1       0   14.3%      --         --         --       --
        At line: 90 earned credits or more.
        1 total includes the last term's own credits, added because the record was pulled before that term's grades were in it.
      
      ## Left with 90 earned credits or more, by last term
        Term         At line     120+      All
        Fall 2020         0        0        1
        Spring 2021       4        2        6
      
      ## By college
                                                   Left Finished  Left %     120+  Standards   Pell
        College of Arts and Sciences                  4        1   80.0%        2          1      3
      
      ## By department
                                                   Left Finished  Left %     120+  Standards   Pell
        Anthropology                                  2        1   66.7%        0          0      2
        History                                       2        0  100.0%        2          1      1
      
      ## By major
                                                   Left Finished  Left %     120+  Standards   Pell
        Anthropology                                  2        1   66.7%        0          0      2
        History                                       2        0  100.0%        2          1      1
      
      ## Each fall's first-time students: still here, and at what pace
      
      No entering class of first-time students can be read at the start of its second year yet.
      
      No entering class of first-time students can be read at the start of its third year yet.
      
      No entering class of first-time students can be read at the start of its fourth year yet.
      
      No entering class of first-time students can be read at the start of its fifth year yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        No class has credits on record.
      
      ## Each fall's new transfer students who brought under 30 credits: still here, and at what pace
      
      No entering class of new transfer students who brought under 30 credits can be read at the start of its second year here yet.
      
      No entering class of new transfer students who brought under 30 credits can be read at the start of its third year here yet.
      
      No entering class of new transfer students who brought under 30 credits can be read at the start of its fourth year here yet.
      
      No entering class of new transfer students who brought under 30 credits can be read at the start of its fifth year here yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        No class has credits on record.
      
      ## Each fall's new transfer students who brought 30 to 59 credits: still here, and at what pace
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its second year here yet.
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its third year here yet.
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its fourth year here yet.
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its fifth year here yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        No class has credits on record.
      
      ## Each fall's new transfer students who brought 60 or more credits: still here, and at what pace
      
      No entering class of new transfer students who brought 60 or more credits can be read at the start of its second year here yet.
      
      No entering class of new transfer students who brought 60 or more credits can be read at the start of its third year here yet.
      
      No entering class of new transfer students who brought 60 or more credits can be read at the start of its fourth year here yet.
      
      No entering class of new transfer students who brought 60 or more credits can be read at the start of its fifth year here yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        No class has credits on record.
      
      ## Reaching 90 earned credits with no degree yet
      We have no record of a student here reaching 90 earned credits without a degree.
      Not placed: 0 whose record began before the class lists or whose credit from elsewhere is not on record, 0 already past it in their first term on record, 0 who already held a degree.
    Code
      cat("\n", graduation_headline(none), "\n")
    Output
      
       No student in this scope has a last term that can be judged yet. 

# XC01: a tab's payload is the students who left in its group, each student in one tab

    Code
      cat(graduation_headline(close), "\n")
    Output
      Of the 8 students whose last term was between Fall 2020 and Spring 2021, 1 holds a degree and 7 left without one. 2 of those who left had 90 to 119 earned credits and under 160 attempted. 
    Code
      cat(graduation_headline(limit), "\n")
    Output
      Of the 8 students whose last term was between Fall 2020 and Spring 2021, 1 holds a degree and 7 left without one. 1 of those who left had 160 attempted credits or more, whatever they earned. 

# EC01: the entering classes' pace, as the page shows it

    Code
      cat(format_graduation_pace(pace), sep = "\n")
    Output
      
      ## Each fall's first-time students: still here, and at what pace
      
      At the start of their second year, 66.7% of the Fall 2020 class were still enrolled or had a degree, and 16.7% were enrolled on pace for four years. For the Fall 2021 class it was 33.3% and 0.0%.
        Class       Entered   Degree   4-year   6-year   Slower  Unknown     Gone
        Fall 2020         6    16.7%    16.7%     0.0%    33.3%     0.0%    33.3%
        Fall 2021         3     0.0%     0.0%     0.0%    33.3%     0.0%    66.7%
      
      At the start of their third year, 33.3% of the Fall 2020 class were still enrolled or had a degree, and 16.7% were enrolled on pace for four years.
        Class       Entered   Degree   4-year   6-year   Slower  Unknown     Gone
        Fall 2020         6    16.7%    16.7%     0.0%     0.0%     0.0%    66.7%
      
      No entering class of first-time students can be read at the start of its fourth year yet.
      
      No entering class of first-time students can be read at the start of its fifth year yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        Fall 2020    15  18  45  60
        Fall 2021    14  15

# EC01: a transfer class is described by what it earns here, not by a four-year pace

    Code
      cat(format_graduation_pace(pace), sep = "\n")
    Output
      
      ## Each fall's new transfer students who brought 30 to 59 credits: still here, and at what pace
      
      At the start of their second year here, 100.0% of the Fall 2020 class were still enrolled or had a degree, and 0.0% were enrolled and earning 15 or more credits a term here.
        Class       Entered   Degree      15+    10-14   Slower  Unknown     Gone
        Fall 2020         1     0.0%     0.0%     0.0%   100.0%     0.0%     0.0%
      
      At the start of their third year here, 0.0% of the Fall 2020 class were still enrolled or had a degree, and 0.0% were enrolled and earning 15 or more credits a term here.
        Class       Entered   Degree      15+    10-14   Slower  Unknown     Gone
        Fall 2020         1     0.0%     0.0%     0.0%     0.0%     0.0%   100.0%
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its fourth year here yet.
      
      No entering class of new transfer students who brought 30 to 59 credits can be read at the start of its fifth year here yet.
      
      ### Credits earned here by the middle enrolled student, before each regular term since entering
        Fall 2020    15

