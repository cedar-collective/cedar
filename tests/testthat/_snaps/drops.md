# the page's words for a term in progress

    Code
      cat(format_drops(p))
    Output
      Drops, fall terms, Fall 2018 to Fall 2021; campus: every campus
      Complete through Fall 2020; course-terms in the schedule with no class list: 0
      
      Term             Regs    Early  Early%   Census     Late   Late%
      Fall 2018         161        2    1.2%      159        4    2.5%
      Fall 2019         200        6    3.0%      194        8    4.1%
      Fall 2020         398       18    4.5%      380       20    5.3%
      Fall 2021         120        0    0.0%      120        0    0.0%  in progress
      
      Early drops: too_few_terms
      Late withdrawals: too_few_terms
      
      By College, Fall 2020:
        ARTS                               20 late (5.3% of 380 at census), 18 early drops
      
      By Course level, Fall 2020:
        Lower division                     20 late (5.3% of 380 at census), 18 early drops
      
      By Section length, Fall 2020:
        Full term                          20 late (5.7% of 350 at census), 18 early drops
        First half                          0 late (0.0% of 30 at census), 0 early drops
      
      By Campus, Fall 2020:
        ABQ                                20 late (6.2% of 320 at census), 18 early drops
        EA                                  0 late (0.0% of 60 at census), 0 early drops

---

    Code
      drops_method_notes(p, "late")
    Output
      $start
      [1] "We start with the class list for every course taught at every campus, Fall 2018 to Fall 2021, fall terms only. A registration is one student in one course in one term. A student who changed sections of a course is counted once, in the section they kept, so changing sections is not a drop. Students who were only on a waitlist are not counted."
      [2] "The students at census are those still in a course on the 15th day of class: everyone still registered, plus everyone who withdrew after the drop deadline."                                                                                                                                                                                            
      
      $count
      [1] "A late withdrawal is a course withdrawn from after the drop deadline. It leaves a W, counts as a DFW, and its credits count as attempted. The share is a term's late withdrawals divided by its students at census."
      
      $compare
      [1] "Whether the share is rising or falling over the complete terms is in the Every course row of the table under Where They Drop."
      
      $left_out
      [1] "Fall 2021 has not ended, so its drops are counted so far, from the latest class list. Students drop and withdraw until a term ends, so it is drawn on its own and left out of the trend."
      
      $caution
      [1] "The class list records that a student dropped a course, not why they did."
      
      $current
      [1] "Drops and withdrawals are complete through Fall 2020, the latest term with grades, since a term with grades has ended."
      
      $statistics
      [1] "drops#late-withdrawals"
      

---

    Code
      drops_method_notes(p, "where", by = "length_format")
    Output
      $start
      [1] "We start with the class list for every course taught at every campus, Fall 2018 to Fall 2021, fall terms only. A registration is one student in one course in one term. A student who changed sections of a course is counted once, in the section they kept, so changing sections is not a drop. Students who were only on a waitlist are not counted."
      [2] "The students at census are those still in a course on the 15th day of class: everyone still registered, plus everyone who withdrew after the drop deadline."                                                                                                                                                                                            
      
      $count
      [1] "An early drop is a course dropped before the drop deadline. It leaves no grade on the record. The share is a term's early drops divided by all its registrations, the early drops included."                                                                            
      [2] "A late withdrawal is a course withdrawn from after the drop deadline. It leaves a W, counts as a DFW, and its credits count as attempted. The share is a term's late withdrawals divided by its students at census."                                                    
      [3] "A course's section length comes from the part of the term its sections are listed in: the whole term, its first or second half, the winter intersession, or a calendar of its own, such as a professional school's."                                                    
      [4] "Each line is one section length, and the dotted line is every course together. A section length is drawn when it holds at least 5% of the latest term's registrations or students at census, up to the 6 largest. The table has every one, in the latest complete term."
      
      $compare
      [1] "The figure beside each chart is the section length drawn with the highest share in the latest complete term, set against every course, in points."                                                                                                                                           
      [2] "To decide whether a share is rising or falling, we fit a straight line through its terms. We call it rising or falling only when the yearly change is larger than both chance and the line's usual ups and downs would explain (more than two standard errors). This takes at least 4 terms."
      [3] "The table gives each share's trend over the complete terms."                                                                                                                                                                                                                                 
      
      $left_out
      [1] "A term with fewer than 30 students at census is left out of a section length's line, and the table shows no share for it."
      [2] "Fall 2021 has not ended, so it is left out here."                                                                         
      
      $caution
      [1] "The class list records that a student dropped a course, not why they did."
      
      $current
      [1] "Drops and withdrawals are complete through Fall 2020, the latest term with grades, since a term with grades has ended."
      
      $statistics
      [1] "drops#where"
      

