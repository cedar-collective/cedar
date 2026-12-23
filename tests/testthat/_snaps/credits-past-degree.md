# PC01: each spring's graduates by band, and the page's text

    Code
      cat(format_credits_past_degree(p), sep = "\n")
    Output
      PAST 120 CREDITS
      Enrolled in Fall 2022 with no degree: 3 readable, 2 not readable, 1 with an earlier degree left out
      Past 120 earned and under 160 attempted: 1 (120 to 134: 0; 135 to 149: 0; 150 or more: 1)
      
      WHERE THEIR CREDITS CAME FROM, a group at a time
        90 to 119 earned credits and under 160 attempted, 0: None: 0; 1 to 29: 0; 30 to 59: 0; 60 or more: 0; mean brought --, earned here --, attempted and not earned -- (0 with attempted on record); at the line on credits from here alone: 0
          a year after Fall 2021, brought 60 or more       1 followed: degree 100.0%, not enrolled 0.0%
        120 earned credits or more and under 160 attempted, 1: None: 0; 1 to 29: 0; 30 to 59: 0; 60 or more: 1; mean brought 150.0, earned here 0.0, attempted and not earned 0.0 (1 with attempted on record); at the line on credits from here alone: 0
          a year after Fall 2021, brought None             1 followed: degree 0.0%, not enrolled 0.0%
          a year after Fall 2021, brought 60 or more       1 followed: degree 100.0%, not enrolled 0.0%
        160 attempted credits or more, whatever they earned, 2: None: 1; 1 to 29: 0; 30 to 59: 0; 60 or more: 1; mean brought 50.0, earned here 82.5, attempted and not earned 40.0 (2 with attempted on record); at the line on credits from here alone: 1
          a year after Fall 2021, brought 60 or more       1 followed: degree 0.0%, not enrolled 100.0%
      
      WHICH PROGRAMS, a group at a time (a program's students in the group, of its students in the three)
        90 to 119 earned credits and under 160 attempted: 0 students, 0.0% of those in the three groups; 0 programs listed, 0 more with 0 students
        120 earned credits or more and under 160 attempted: 1 students, 33.3% of those in the three groups; 1 programs listed, 0 more with 0 students
          History                        HIST       1 of     3    33.3%   +0.0 pts ±77.0 could be chance  a year later:     2 followed, degree 50.0%, gone 0.0%
        160 attempted credits or more, whatever they earned: 2 students, 66.7% of those in the three groups; 1 programs listed, 0 more with 0 students
          History                        HIST       2 of     3    66.7%   +0.0 pts ±77.0 could be chance  a year later:     1 followed, degree 0.0%, gone 100.0%
      
      PROGRAMS' GRADUATES (2 listed, 2 with a degree total on file)
        Program                            Code    Grads  Median  Brought   Asks for  Beyond    150+
        Anthropology                       ANTH        2     145       -- 120 to 128      --   50.0%
        History                            HIST        6     132      105        122      10   33.3%
      
      WHERE GRADUATES' CREDITS PAST THE TOTAL COME FROM (1 marked degree completion; 0 with a middle for those who brought nothing; 2 with where they started)
        Program                            Code   Completion  Brought  Beyond None: mid None: bey  Elsewhere  Most often from
        Anthropology                       ANTH                    --      --        --        --      50.0%  History (100.0%)
        History                            HIST   yes             105      10        --        --       0.0%  --
      
      WHAT TOOK THEM PAST IT (0 recent graduates read of 7; left out: 2 record not whole, 2 brought 30 or more, 3 nothing on record of credit brought; 0 programs too small)
      
      CREDITS AT GRADUATION (7 graduates; left out: 2 enrolled again, 1 no total, 1 no term on record; 1 under 120)
        Spring 2021  Under 120           1 of      1  100.0%
        Spring 2021  120 to 134          0 of      1  0.0%
        Spring 2021  135 to 149          0 of      1  0.0%
        Spring 2021  150 or more         0 of      1  0.0%
        Spring 2022  Under 120           0 of      4  0.0%
        Spring 2022  120 to 134          1 of      4  25.0%
        Spring 2022  135 to 149          1 of      4  25.0%
        Spring 2022  150 or more         2 of      4  50.0%
        Recent graduates by the credit they brought (finished at 135 or more):
          brought 60 or more        2 graduates,      2 at 135 or more (100.0%), middle 156
      
      WHAT THEY TOOK (Fall 2022), a group at a time; the plans name 3 courses, 0 never taught under that number through that term
        credits  students      1  courses      2  own department 100.0%  300 or above 100.0%
        limit    students      2  courses      4  own department 50.0%  300 or above 50.0%
        credits  with a plan on file      1: of their 2 courses, their plan names 50.0%, toward the major 100.0%; 0 of 1 who took a course took none toward it
        limit    with a plan on file      1: of their 2 courses, their plan names 100.0%, toward the major 100.0%; 0 of 1 who took a course took none toward it
        credits  HIST 301     ABQ       1  100.0%  own dept 1  other majors whose plan names it 0 of 0
        credits  HIST 499     EA        1  100.0%  own dept 1  other majors whose plan names it 0 of 0
        limit    HIST 301     ABQ       2  100.0%  own dept 2  other majors whose plan names it 0 of 0
        limit    MATH 101     ABQ       2  100.0%  own dept 0  other majors whose plan names it 1 of 1

