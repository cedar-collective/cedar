# PC01: each spring's graduates by band, and the page's text

    Code
      cat(format_credits_past_degree(p), sep = "\n")
    Output
      PAST 120 CREDITS
      Enrolled in Fall 2022 with no degree: 3 readable, 1 not readable, 1 with an earlier degree left out
      Past 120 earned: 2 (120 to 134: 0; 135 to 149: 0; 150 or more: 2)
      Past 160 attempted: 2, 1 of them also past 120 earned
      Credits brought (past 120): None: 1; 1 to 29: 0; 30 to 59: 0; 60 or more: 1; mean brought 75.0, mean earned here 82.5
      
      A YEAR LATER (Fall 2021)
        Credits entering the fall  Students    Degree  Enrolled  Not enr.
        Under 30 earned                  0        --        --        --
        30 to 59 earned                  0        --        --        --
        60 to 89 earned                  0        --        --        --
        90 to 104 earned                 1    100.0%      0.0%      0.0%
        105 to 119 earned                0        --        --        --
        120 to 134 earned                1      0.0%    100.0%      0.0%
        135 to 149 earned                0        --        --        --
        150 or more earned               2     50.0%      0.0%     50.0%
        160 attempted or more            1      0.0%      0.0%    100.0%
      
      PROGRAMS (2 listed, 2 with a degree total on file; 0 more with 0 students past the line)
        Program                            Code    Grads  Median   Asks for  Beyond    150+   Past  Of 90+   160+  Degree    Enr.    Gone
        Anthropology                       ANTH        2     145 120 to 128      --   50.0%      0      --      0      --      --      --
        History                            HIST        6     132        122      10   33.3%      2   66.7%      1   33.3%   33.3%   33.3%
      
      CREDITS AT GRADUATION (7 graduates; left out: 2 enrolled again, 1 no total, 1 no term on record; 1 under 120)
        Spring 2021  Under 120           1 of      1  100.0%
        Spring 2021  120 to 134          0 of      1  0.0%
        Spring 2021  135 to 149          0 of      1  0.0%
        Spring 2021  150 or more         0 of      1  0.0%
        Spring 2022  Under 120           0 of      4  0.0%
        Spring 2022  120 to 134          1 of      4  25.0%
        Spring 2022  135 to 149          1 of      4  25.0%
        Spring 2022  150 or more         2 of      4  50.0%
      
      WHAT THEY TOOK (Fall 2022; 2 students past the line)
        past   students      2  courses      4  own department 75.0%  300 or above 75.0%
        near   students      1  courses      2  own department 50.0%  300 or above 50.0%
        HIST 301     ABQ       2  100.0%  own dept 2
        HIST 499     EA        1   50.0%  own dept 1
        MATH 101     ABQ       1   50.0%  own dept 0

---

    Code
      describe_credits_past_degree(p)
    Output
        Enrolled, no degree  Credits not readable A year later read for 
           "3 in Fall 2022"      "1 more student"           "Fall 2021" 
                  Graduates        Grades through 
      "7 through Fall 2022"           "Fall 2022" 

