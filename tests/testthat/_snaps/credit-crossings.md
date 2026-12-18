# CC01: the page's view of it

    Code
      cat(format_graduation_crossings(r), sep = "\n")
    Output
      
      ## Reaching 160 attempted credits with no degree yet
      5 students reached 160 attempted credits between Fall 2021 and Fall 2022 with no degree yet. On average 114 of those credits were brought from elsewhere, 45 were completed here, and 5 were attempted here and not completed.
      Not placed: 1 whose record began before the class lists or whose credit from elsewhere is not on record, 1 already past it in their first term on record, 1 who already held a degree.
      
      Too few of these students can be followed yet to say what happened next.
        When                        Followed   Degree  Enrolled     Gone
        The term they reached it           5    20.0%     80.0%     0.0%
        1 semester later                   4    50.0%     25.0%    25.0%
        2 semesters later                  3    66.7%     33.3%     0.0%
    Code
      cat(format_graduation_crossings(earned), sep = "\n")
    Output
      
      ## Reaching 90 earned credits with no degree yet
      3 students reached 90 earned credits between Fall 2020 and Spring 2021 with no degree yet. On average 20 of those credits were brought from elsewhere, and 100 were completed here.
      Not placed: 1 whose record began before the class lists or whose credit from elsewhere is not on record, 4 already past it in their first term on record, 0 who already held a degree.
      
      Too few of these students can be followed yet to say what happened next.
        When                        Followed   Degree  Enrolled     Gone
        The term they reached it           3    33.3%     66.7%     0.0%
        1 semester later                   3    33.3%     66.7%     0.0%
        2 semesters later                  3    66.7%     33.3%     0.0%
        3 semesters later                  3    66.7%     33.3%     0.0%
        4 semesters later                  1   100.0%      0.0%     0.0%

