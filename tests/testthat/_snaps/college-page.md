# the College page's words

    Code
      format_college_page(page)
    Output
       [1] "College: College of Arts and Sciences (AS)"                                                             
       [2] "Students in its majors"                                                                                 
       [3] " Majors"                                                                                                
       [4] "  Card: Fall 2020 7, Students with a major in it"                                                       
       [5] "  Undergraduate: Fall 2020 7; too few terms to judge (1 term)"                                          
       [6] " Coming back the next term, first-time students"                                                        
       [7] "  Card: Fall 2023 82.0%, Came back after their 1st semester (164 of 200 students who could be followed)"
       [8] "  1st semester: Fall 2023 82.0% (164 of 200), from 70.0% in Fall 2020; rising (4 terms)"                
       [9] "  2nd semester: Spring 2023 84.0% (42 of 50), from 76.0% in Spring 2021; no clear trend (3 terms)"      
      [10] "  3rd semester: Fall 2023 85.0% (85 of 100), from 85.0% in Fall 2020; no clear trend (4 terms)"         
      [11] "Courses it teaches"                                                                                     
      [12] " Students at census"                                                                                    
      [13] "  Card: Fall 2021 120, Registrations at census"                                                         
      [14] "  Lower division: Fall 2021 120, from 159 in Fall 2018; no clear trend (4 terms)"                       
      [15] " Students at census in its Gen Ed courses"                                                              
      [16] "  Card: Spring 2021 21, Gen Ed registrations at census"                                                 
      [17] "  4: Soc/Behav Sci: Spring 2021 21, from 64 in Spring 2020; too few terms to judge (2 terms)"           
      [18] " DFW grades in lower-division courses"                                                                  
      [19] "  Card: Fall 2022 42.0%, Ended in a D, F or W (42 of 100 attempts)"                                     
      [20] "  DFW rate: Fall 2022 42.0% (42 of 100), from 20.0% in Fall 2019; no clear trend (4 terms)"             
      [21] " How its lower-division sections are delivered"                                                         
      [22] "  Card: Fall 2022 30.0%, In person (30 of 100 lower-division attempts)"                                 
      [23] "  In person: Fall 2022 30.0% (30 of 100), from 30.0% in Fall 2019; no clear trend (4 terms)"            
      [24] "  Online: Fall 2022 30.0% (30 of 100), from 30.0% in Fall 2019; no clear trend (4 terms)"               
      [25] "  Hybrid: Fall 2022 0.0% (0 of 100), from 40.0% in Fall 2019; no clear trend (4 terms)"                 
      [26] "  Not classified: Fall 2022 40.0% (40 of 100), from 0.0% in Fall 2019; no clear trend (4 terms)"        

---

    Code
      lapply(c("majors", "returning", "enrollment", "gen_ed", "dfw", "online"),
      function(part) unlist(college_page_method_notes(page, part)))
    Output
      [[1]]
                                                                                                                                                                                                                                          start 
                                                                                                                                                                      "We start with the students enrolled in each fall term, home campus ABQ." 
                                                                                                                                                                                                                                          count 
      "We count a student in this college if their first major that term belongs to it. A second major, minor or concentration in another college does not move them. There is one line for each student level. Headcount counts the same way." 
                                                                                                                                                                                                                                        current 
                                                                                                                                                       "The latest term shown is Spring 2021, the last one with complete registration records." 
                                                                                                                                                                                                                                     statistics 
                                                                                                                                                                                                                             "college#students" 
      
      [[2]]
                                                                                                                                                                                       start 
                                                                      "We start with first-time students whose first major was in this college that term: undergraduate, every home campus." 
                                                                                                                                                                                      count1 
                 "Each line is one semester, counted from when the student started here. We work out the share who were enrolled in the next fall or spring. Retention counts the same way." 
                                                                                                                                                                                      count2 
      "Students who started in a fall are in their 1st, 3rd and 5th semesters in later falls, and their 2nd in a spring. So the 2nd semester is shown for springs and the others for falls." 
                                                                                                                                                                                   left_out1 
                                                                                                                          "Transfer students, and students who finished a degree that term." 
                                                                                                                                                                                   left_out2 
                                                                             "A term needs at least 5 students to have a point. A line is drawn only if it has a point for the latest term." 
                                                                                                                                                                                     current 
                                                                                                      "The latest term shown is Fall 2024, the last one with complete registration records." 
                                                                                                                                                                                  statistics 
                                                                                                                                                                     "retention#coming-back" 
      
      [[3]]
                                                                                                                                                                                            start 
      "We start with the registrations in this college's courses each fall term, at teaching campuses ABQ and EA. A course belongs to the college that its subject belongs to, whoever takes it." 
                                                                                                                                                                                           count1 
                                     "We count each student at census, the 15th day of class. That includes students who withdrew later. A student in two of the college's courses counts twice." 
                                                                                                                                                                                           count2 
                                               "There is one line for each course level. In a class listed under more than one code, each student is counted under the code they registered for." 
                                                                                                                                                                                          current 
                                                                                                           "The latest term shown is Fall 2021, the last one with complete registration records." 
                                                                                                                                                                                       statistics 
                                                                                                                                                                                "college#courses" 
      
      [[4]]
                                                                                                                                                                                                   start 
      "We start with the registrations in this college's General Education courses each spring term, at teaching campuses ABQ and EA. A course counts if it is on the university's current Gen Ed list." 
                                                                                                                                                                                                  count1 
                                            "We count each student at census, the 15th day of class. That includes students who withdrew later. A student in two of the college's courses counts twice." 
                                                                                                                                                                                                  count2 
                                                                                                             "There is one line for each Gen Ed area. A course listed in two areas counts in the first." 
                                                                                                                                                                                                 caution 
                                                                                       "We use today's Gen Ed list for every term, so a course that was added or removed since is counted as it is now." 
                                                                                                                                                                                                 current 
                                                                                                                "The latest term shown is Spring 2021, the last one with complete registration records." 
                                                                                                                                                                                              statistics 
                                                                                                                                                                                       "college#courses" 
      
      [[5]]
                                                                                                                                                                                                                                           start 
                                                                      "We start with the grades and late withdrawals in the college's lower-division courses each fall term, every teaching campus, whoever takes them. Each one is an attempt." 
                                                                                                                                                                                                                                          count1 
                                                                                                                                            "The DFW rate is the share of attempts that ended in a DFW. The DFW Rates page counts the same way." 
                                                                                                                                                                                                                                          count2 
      "A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted." 
                                                                                                                                                                                                                                        left_out 
                                                                                                                                                                                            "A term needs at least 30 attempts to have a point." 
                                                                                                                                                                                                                                         current 
                                                                                                                                                                                                              "Grades are in through Fall 2022." 
                                                                                                                                                                                                                                      statistics 
                                                                                                                                                                                                                                "dfw-rates#rate" 
      
      [[6]]
                                                                                                                                                                                                              start 
                                                             "We start with the grades and late withdrawals in the college's lower-division courses each fall term, every teaching campus. Each one is an attempt." 
                                                                                                                                                                                                              count 
      "We divide the attempts by how the section was delivered, using the class schedule. Each line is one way of teaching, as a share of all the attempts that term. The Course Formats page counts the same way." 
                                                                                                                                                                                                           left_out 
                                                                                                                                                               "A term needs at least 30 attempts to have a point." 
                                                                                                                                                                                                            current 
                                                                                                                                                                                 "Grades are in through Fall 2022." 
                                                                                                                                                                                                         statistics 
                                                                                                                                                                                             "course-formats#share" 
      

