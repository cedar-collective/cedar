# GG01: the three groups side by side: who left, who is enrolled, and a year later

    Code
      cat(format_graduation_groups(g), sep = "\n")
    Output
      THE THREE GROUPS
      Left without a degree: 7, 4 of them in one of the three groups
      Enrolled side: Fall 2022, 3 readable, 0 not readable; a year later read for Fall 2021, 4 readable, 1 not
      
        Group                 Enrolled   Degree Enrolled+     Gone     Left     Pell  GPA low
        Close to a Degree            0   100.0%      0.0%     0.0%        2   100.0%     0.0%
        Has the Credits              1    50.0%     50.0%     0.0%        1   100.0%     0.0%
        Past the Aid Limit           2     0.0%      0.0%   100.0%        1     0.0%   100.0%
        Close to a Degree: 90 to 119 earned credits and under 160 attempted
        Has the Credits: 120 earned credits or more and under 160 attempted
        Past the Aid Limit: 160 attempted credits or more, whatever they earned
    Code
      describe_graduation_groups(g)
    Output
           Left without a degree                 Last terms 
                             "7" "Fall 2020 to Spring 2021" 
      In one of the three groups Enrolled, credits readable 
                             "4"           "3 in Fall 2022" 
           A year later read for Enrollment settled through 
                     "Fall 2021"                "Fall 2022" 
                 Degrees through 
                     "Fall 2022" 

# GG01: at a level the enrolled side is not read for, the payload holds who left only

    Code
      cat(format_graduation_groups(g), sep = "\n")
    Output
      THE THREE GROUPS
      Left without a degree: 7, 4 of them in one of the three groups
      Enrolled side: not read at this level
      
        Group                 Enrolled   Degree Enrolled+     Gone     Left     Pell  GPA low
        Close to a Degree           --       --        --       --        2   100.0%     0.0%
        Has the Credits             --       --        --       --        1   100.0%     0.0%
        Past the Aid Limit          --       --        --       --        1     0.0%   100.0%
        Close to a Degree: 90 to 119 earned credits and under 160 attempted
        Has the Credits: 120 earned credits or more and under 160 attempted
        Past the Aid Limit: 160 attempted credits or more, whatever they earned

