# the page says what each of the three groups is

    Code
      graduation_groups_definition()
    Output
      $rule
      [1] "None of these students has a degree yet, and each is in one group only:"
      
      $groups
                                          Close to a Degree 
                                 "90 to 119 earned credits" 
                                            Has the Credits 
                               "120 earned credits or more" 
                                         Past the Aid Limit 
      "160 attempted credits or more, whatever they earned" 
      

# GG01: the three groups term by term: who is enrolled each term, who cannot be placed, and who left

    Code
      cat(format_graduation_groups(g), sep = "\n")
    Output
      THE THREE GROUPS
      Left without a degree: 7, 4 of them in one of the three groups
      Enrolled side: Fall 2022, 3 readable, 1 not readable; lines begin 1 year after Fall 2020
      
        Group                 Enrolled     Left     Pell  GPA low
        Close to a Degree            0        2   100.0%     0.0%
        Has the Credits              1        1   100.0%     0.0%
        Past the Aid Limit           2        1     0.0%   100.0%
        Close to a Degree: 90 to 119 earned credits and under 160 attempted
        Has the Credits: 120 earned credits or more and under 160 attempted
        Past the Aid Limit: 160 attempted credits or more, whatever they earned
      
      FALL TERMS (Fall 2021 to Fall 2022)
        Term              close    credits      limit   unplaced      under  no credit has degree
        Fall 2022             0          1          2          0          0          1          0
        Fall 2021             1          2          1          1          1          0          1
      
      SPRING TERMS (Spring 2022)
        Term              close    credits      limit   unplaced      under  no credit has degree
        Spring 2022           0          1          2          0          0          0          0
    Code
      describe_graduation_groups(g)
    Output
           Left without a degree                 Last terms 
                             "7" "Fall 2020 to Spring 2021" 
      In one of the three groups Enrolled, credits readable 
                             "4"           "3 in Fall 2022" 
                     Lines begin Enrollment settled through 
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
      
        Group                 Enrolled     Left     Pell  GPA low
        Close to a Degree           --        2   100.0%     0.0%
        Has the Credits             --        1   100.0%     0.0%
        Past the Aid Limit          --        1     0.0%   100.0%
        Close to a Degree: 90 to 119 earned credits and under 160 attempted
        Has the Credits: 120 earned credits or more and under 160 attempted
        Past the Aid Limit: 160 attempted credits or more, whatever they earned

