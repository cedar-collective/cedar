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
      
      By college, Fall 2020:
        ARTS                               20 late (5.3% of 380 at census), 18 early drops
      
      By course level, Fall 2020:
        Lower division                     20 late (5.3% of 380 at census), 18 early drops
      
      By section length, Fall 2020:
        Full term                          20 late (5.7% of 350 at census), 18 early drops
        First half                          0 late (0.0% of 30 at census), 0 early drops
      
      By campus, Fall 2020:
        ABQ                                20 late (6.2% of 320 at census), 18 early drops
        EA                                  0 late (0.0% of 60 at census), 0 early drops
      
      By class standing, Fall 2020:
        Juniors                             1 late (20.0% of 5 at census), 1 early drops
        Seniors                             1 late (33.3% of 3 at census), 0 early drops
        New students                        0 late (0.0% of 8 at census), 3 early drops
        Graduate, First Masters             0 late (0.0% of 3 at census), 0 early drops
      
      By new or continuing, Fall 2020:
        Continuing students                 2 late (18.2% of 11 at census), 1 early drops
        New first-time students             0 late (0.0% of 3 at census), 2 early drops
        New transfer students               0 late (0.0% of 5 at census), 1 early drops
      
      By credit load, Fall 2020:
        Under 12 credits                    1 late (33.3% of 3 at census)
        18 or more credits                  1 late (20.0% of 5 at census)
        12 to 14 credits                    0 late (0.0% of 3 at census)
        15 to 17 credits                    0 late (0.0% of 5 at census)
        Every other level                   0 late (0.0% of 3 at census)
      
      By major, Fall 2020, the ten with the most late withdrawals:
        No major on record                  1 late (33.3% of 3 at census), 0 early drops
        Psychology (PSY)                    1 late (10.0% of 10 at census), 2 early drops
        Anthropology (pre-major, FANT)        0 late (0.0% of 3 at census), 2 early drops
        XYZ                                 0 late (0.0% of 3 at census), 0 early drops
      
      Courses, Fall 2020: the most late withdrawals
        SOCI 100 ABQ (Full term)            20 of   100 at census, usual 6.0
      
      Early drops above the usual range (more than 1 students past it): 1
        SOCI 100 ABQ (Full term)            18, usual 4.0 over 2 earlier terms, 12.0 past
      
      Late withdrawals above the usual range (more than 1 students past it): 1
        SOCI 100 ABQ (Full term)            20, usual 6.0 over 2 earlier terms, 12.0 past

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
      

---

    Code
      drops_method_notes(p, "courses")
    Output
      $start
      [1] "We take each course taught at every campus in Fall 2020, the latest fall term with grades, from the class list. A course is listed once for each campus that taught it and each part of the term its sections ran in, so a course's second-half sections are a row of their own."
      [2] "Thesis, dissertation, independent study and like courses are left out of these lists, as they are of every list of courses: their counts are real, but their many small rows would crowd it."                                                                                    
      
      $count
      [1] "An early drop is a course dropped before the drop deadline. It leaves no grade on the record. The share is a term's early drops divided by all its registrations, the early drops included."                                                                                    
      [2] "A late withdrawal is a course withdrawn from after the drop deadline. It leaves a W, counts as a DFW, and its credits count as attempted. The share is a term's late withdrawals divided by its students at census."                                                            
      [3] "A course's usual is the average of its earlier fall terms on the same campus and in the same part of the term, every one this data holds, not only those the page reads. The usual share is the average of those terms' shares, given when the course has at least two of them."
      
      $compare
      [1] "More Than Their Usual lists a course when its drops, or its withdrawals, are more than 1 student above its usual range. The usual range is its usual, give or take the size of its usual ups and downs (one standard deviation). These are the limits the College page's lists use."
      [2] "Most Students Lost is sorted by late withdrawals, then early drops; More Than Their Usual by how many students are above the usual range."                                                                                                                                          
      
      $left_out
      [1] "A course with fewer than two earlier terms, or whose earlier terms never differed, has no usual range and is not judged: 6 courses for withdrawals and 6 for early drops in Fall 2020."
      [2] "A course with fewer than 30 students at census is listed with its counts, and no share."                                                                                               
      [3] "A course with no drop and no withdrawal in Fall 2020 is not listed."                                                                                                                   
      
      $caution
      [1] "The class list records that a student dropped a course, not why they did. A course on the list is unusual for itself; with many courses, some will be above their usual range by chance."
      
      $current
      [1] "Drops and withdrawals are complete through Fall 2020, the latest term with grades, since a term with grades has ended."
      
      $statistics
      [1] "drops#courses"
      

---

    Code
      drops_method_notes(p, "who", by)
    Output
      $start
      [1] "We start with the class list for every course taught at every campus, Fall 2018 to Fall 2021, fall terms only. A registration is one student in one course in one term. A student who changed sections of a course is counted once, in the section they kept, so changing sections is not a drop. Students who were only on a waitlist are not counted."
      [2] "The students at census are those still in a course on the 15th day of class: everyone still registered, plus everyone who withdrew after the drop deadline."                                                                                                                                                                                            
      [3] "Only the terms with grades are read here: each student is placed by their record for the term, and a term still under way is left out. Audits are not counted, so a total can differ by a few from the sections above."                                                                                                                                 
      
      $count
      [1] "An early drop is a course dropped before the drop deadline. It leaves no grade on the record. The share is a term's early drops divided by all its registrations, the early drops included."                                                                                   
      [2] "A late withdrawal is a course withdrawn from after the drop deadline. It leaves a W, counts as a DFW, and its credits count as attempted. The share is a term's late withdrawals divided by its students at census."                                                           
      [3] "A student's class standing is where they stood when the term began, from their record the term before. A student in their first term here is a group of their own. One whose standing is not on record is under Not known, as is one whose record before that term is missing."
      [4] "Each line is one class standing, and the dotted line is every student together. A class standing is drawn when it holds at least 5% of the latest term's registrations or students at census, up to the 6 largest. The table has every one, in the latest complete term."      
      
      $compare
      [1] "The figure beside each chart is the class standing drawn with the highest share in the latest complete term, set against every student, in points."                                                                                                                                          
      [2] "To decide whether a share is rising or falling, we fit a straight line through its terms. We call it rising or falling only when the yearly change is larger than both chance and the line's usual ups and downs would explain (more than two standard errors). This takes at least 4 terms."
      [3] "The table gives each share's trend over the complete terms."                                                                                                                                                                                                                                 
      
      $left_out
      [1] "A term with fewer than 30 students at census is left out of a class standing's line, and the table shows no share for it."
      
      $caution
      [1] "The class list records that a student dropped a course, not why they did. A group that drops more is where drops are, not why: its students differ from others in more ways than the one the switch names."
      
      $current
      [1] "Drops and withdrawals are complete through Fall 2020, the latest term with grades, since a term with grades has ended."
      
      $statistics
      [1] "drops#who"
      

---

    Code
      drops_method_notes(p, "who", by)
    Output
      $start
      [1] "We start with the class list for every course taught at every campus, Fall 2018 to Fall 2021, fall terms only. A registration is one student in one course in one term. A student who changed sections of a course is counted once, in the section they kept, so changing sections is not a drop. Students who were only on a waitlist are not counted."
      [2] "The students at census are those still in a course on the 15th day of class: everyone still registered, plus everyone who withdrew after the drop deadline."                                                                                                                                                                                            
      [3] "Only the terms with grades are read here: each student is placed by their record for the term, and a term still under way is left out. Audits are not counted, so a total can differ by a few from the sections above."                                                                                                                                 
      
      $count
      [1] "An early drop is a course dropped before the drop deadline. It leaves no grade on the record. The share is a term's early drops divided by all its registrations, the early drops included."                                                                                                                    
      [2] "A late withdrawal is a course withdrawn from after the drop deadline. It leaves a W, counts as a DFW, and its credits count as attempted. The share is a term's late withdrawals divided by its students at census."                                                                                            
      [3] "A student's first term here is their first term at their level on the record: apart for those who arrived first-time and those who arrived as a transfer. A continuing student had an earlier term at the level. Not known is a student with no earlier term on record whose record shows no arrival that term."
      [4] "Each line is one group, and the dotted line is every student together. A group is drawn when it holds at least 5% of the latest term's registrations or students at census, up to the 6 largest. The table has every one, in the latest complete term."                                                         
      
      $compare
      [1] "The figure beside each chart is the group drawn with the highest share in the latest complete term, set against every student, in points."                                                                                                                                                   
      [2] "To decide whether a share is rising or falling, we fit a straight line through its terms. We call it rising or falling only when the yearly change is larger than both chance and the line's usual ups and downs would explain (more than two standard errors). This takes at least 4 terms."
      [3] "The table gives each share's trend over the complete terms."                                                                                                                                                                                                                                 
      
      $left_out
      [1] "A term with fewer than 30 students at census is left out of a group's line, and the table shows no share for it."
      
      $caution
      [1] "The class list records that a student dropped a course, not why they did. A group that drops more is where drops are, not why: its students differ from others in more ways than the one the switch names."
      
      $current
      [1] "Drops and withdrawals are complete through Fall 2020, the latest term with grades, since a term with grades has ended."
      
      $statistics
      [1] "drops#who"
      

---

    Code
      drops_method_notes(p, "who", by)
    Output
      $start
      [1] "We start with the class list for every course taught at every campus, Fall 2018 to Fall 2021, fall terms only. A registration is one student in one course in one term. A student who changed sections of a course is counted once, in the section they kept, so changing sections is not a drop. Students who were only on a waitlist are not counted."
      [2] "The students at census are those still in a course on the 15th day of class: everyone still registered, plus everyone who withdrew after the drop deadline."                                                                                                                                                                                            
      [3] "Only the terms with grades are read here: each student is placed by their record for the term, and a term still under way is left out. Audits are not counted, so a total can differ by a few from the sections above."                                                                                                                                 
      
      $count
      [1] "A late withdrawal is a course withdrawn from after the drop deadline. It leaves a W, counts as a DFW, and its credits count as attempted. The share is a term's late withdrawals divided by its students at census."                                                                                                                                                                                       
      [2] "A student's credit load is every UNM credit they carried at census, in every course on every campus: the courses they were still in when the term ended and those they withdrew from late. Transfer credit is not part of it. The bands are Under 12 credits, 12 to 14 credits, 15 to 17 credits, 18 or more credits: under 12 is part-time for most aid, and 15 a term reaches 120 credits in four years."
      [3] "The bands are for undergraduate students. Every other level's students are one group, Every other level, in the table and not drawn: a graduate or professional load is not the same kind."                                                                                                                                                                                                                
      [4] "Each line is one credit load, and the dotted line is every student together. A credit load is drawn when it holds at least 5% of the latest term's registrations or students at census, up to the 6 largest. The table has every one, in the latest complete term."                                                                                                                                        
      
      $compare
      [1] "The figure beside each chart is the credit load drawn with the highest share in the latest complete term, set against every student, in points."                                                                                                                                             
      [2] "To decide whether a share is rising or falling, we fit a straight line through its terms. We call it rising or falling only when the yearly change is larger than both chance and the line's usual ups and downs would explain (more than two standard errors). This takes at least 4 terms."
      [3] "The table gives each share's trend over the complete terms."                                                                                                                                                                                                                                 
      
      $left_out
      [1] "A term with fewer than 30 students at census is left out of a credit load's line, and the table shows no share for it."                                                  
      [2] "Early drops are not read by credit load. The load is counted after any early drop, so a student who dropped from 13 credits to 10 would be under 12 because of the drop."
      
      $caution
      [1] "The class list records that a student dropped a course, not why they did. A group that drops more is where drops are, not why: its students differ from others in more ways than the one the switch names."
      
      $current
      [1] "Drops and withdrawals are complete through Fall 2020, the latest term with grades, since a term with grades has ended."
      
      $statistics
      [1] "drops#who"
      

---

    Code
      drops_method_notes(p, "who", by)
    Output
      $start
      [1] "We start with the class list for every course taught at every campus, Fall 2018 to Fall 2021, fall terms only. A registration is one student in one course in one term. A student who changed sections of a course is counted once, in the section they kept, so changing sections is not a drop. Students who were only on a waitlist are not counted."
      [2] "The students at census are those still in a course on the 15th day of class: everyone still registered, plus everyone who withdrew after the drop deadline."                                                                                                                                                                                            
      [3] "Only the terms with grades are read here: each student is placed by their record for the term, and a term still under way is left out. Audits are not counted, so a total can differ by a few from the sections above."                                                                                                                                 
      
      $count
      [1] "An early drop is a course dropped before the drop deadline. It leaves no grade on the record. The share is a term's early drops divided by all its registrations, the early drops included."                                                                                                                                                                                          
      [2] "A late withdrawal is a course withdrawn from after the drop deadline. It leaves a W, counts as a DFW, and its credits count as attempted. The share is a term's late withdrawals divided by its students at census."                                                                                                                                                                  
      [3] "A student's major is their primary major that term, as their declarations record it, named with its code. A student with none on record is under No major on record. Each line is one major, and the dotted line is every student together. The chart draws the 6 largest majors in the latest term, whatever their share; the table has every one, and its search box finds a major."
      
      $compare
      [1] "The figure beside each chart is the major drawn with the highest share in the latest complete term, set against every student, in points."                                                                                                                                                   
      [2] "To decide whether a share is rising or falling, we fit a straight line through its terms. We call it rising or falling only when the yearly change is larger than both chance and the line's usual ups and downs would explain (more than two standard errors). This takes at least 4 terms."
      [3] "The table gives each share's trend over the complete terms."                                                                                                                                                                                                                                 
      
      $left_out
      [1] "A term with fewer than 30 students at census is left out of a major's line, and the table shows no share for it."
      
      $caution
      [1] "The class list records that a student dropped a course, not why they did. A group that drops more is where drops are, not why: its students differ from others in more ways than the one the switch names."
      
      $current
      [1] "Drops and withdrawals are complete through Fall 2020, the latest term with grades, since a term with grades has ended."
      
      $statistics
      [1] "drops#who"
      

