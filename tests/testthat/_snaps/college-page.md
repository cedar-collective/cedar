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
      function(part) college_page_method_notes(page, part))
    Output
      [[1]]
      [1] "A student is counted in the college whose program holds their first major that term, as Headcount counts students (a second major, a minor or a concentration elsewhere does not move them)."
      [2] "Read in fall terms through Spring 2021, the last settled term, home campus ABQ, a line a student level."                                                                                     
      [3] "A line's trend is named when it is more than the year-to-year scatter."                                                                                                                      
      
      [[2]]
      [1] "Each line is the college's first-time students in one semester since they arrived, and the share of them who came back the next regular term, as Retention's semester lines count it. A student is in the college whose major was their first major that term; one who finished a degree is left out."
      [2] "The 1st, 3rd and 5th semesters of students who started in a fall are read in fall terms, the 2nd in spring terms, so each line compares like terms. Transfer students are not in these lines."                                                                                                        
      [3] "Read as Retention opens: undergraduate, every home campus, followed into terms through Fall 2024, the last settled term."                                                                                                                                                                             
      [4] "A term is drawn when at least 5 of the semester's students could be followed, and a line when it is read in the latest term. A line's trend is named when it is more than the year-to-year scatter."                                                                                                  
      
      [[3]]
      [1] "A student is counted at census (the 15th day of instruction) in each of the college's courses they were registered in, a late drop included: a student in two of its courses is counted twice. A course is the college's when its subject is."
      [2] "Read in fall terms through Fall 2021, the last settled term, at teaching campuses ABQ and EA, a line a course level. A crosslisted class's students are counted under the listing they registered in."                                        
      [3] "A line's trend is named when it is more than the year-to-year scatter."                                                                                                                                                                       
      
      [[4]]
      [1] "A student is counted at census (the 15th day of instruction) in each of the college's Gen Ed courses they were registered in, a late drop included. A course is the college's when its subject is, and a Gen Ed course when the institution's Gen Ed list names it; a course listed in two areas counts in the first."
      [2] "Read in spring terms through Spring 2021, the last settled term, at teaching campuses ABQ and EA, a line a Gen Ed area. The list is read as it stands now, so an earlier term counts the courses on today's list."                                                                                                    
      [3] "A line's trend is named when it is more than the year-to-year scatter."                                                                                                                                                                                                                                               
      
      [[5]]
      [1] "A course is the college's when its subject is, whoever takes it. The rate is DFW grades over graded attempts in its lower-division courses, as DFW Rates counts it."
      [2] "Read as DFW Rates opens: fall terms, every teaching campus, graded through Fall 2022."                                                                              
      [3] "A term is drawn when it has at least 30 attempts. A line's trend is named when it is more than the year-to-year scatter."                                           
      
      [[6]]
      [1] "Each line is the part of the graded attempts in the college's lower-division courses that were in sections delivered that way, as Course Formats reads a section's delivery."
      [2] "Read as Course Formats opens: fall terms, every teaching campus, graded through Fall 2022."                                                                                  
      [3] "A term is drawn when the college has at least 30 attempts. A line's trend is named when it is more than the year-to-year scatter."                                           
      

