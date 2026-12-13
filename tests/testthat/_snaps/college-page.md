# the College page's words

    Code
      format_college_page(page)
    Output
       [1] "College: College of Arts and Sciences (AS)"                             
       [2] "Students in its majors"                                                 
       [3] " Majors"                                                                
       [4] "  Undergraduate: Fall 2020 7; too few terms to judge (1 term)"          
       [5] " Coming back the next term"                                             
       [6] "  Came back: Fall 2023 85.0% (34 of 40); no clear trend (4 terms)"      
       [7] " Leaving without a degree"                                              
       [8] "  Close to a Degree: 2"                                                 
       [9] "  Has the Credits: 1"                                                   
      [10] "  Past the Aid Limit: 1"                                                
      [11] "  Fewer credits: 3"                                                     
      [12] "Courses it teaches"                                                     
      [13] " Students at census"                                                    
      [14] "  Lower division: Fall 2021 120; no clear trend (4 terms)"              
      [15] " DFW grades in lower-division courses"                                  
      [16] "  DFW rate: Fall 2022 42.0% (42 of 100); no clear trend (4 terms)"      
      [17] " How its lower-division sections are delivered"                         
      [18] "  In person: Fall 2022 30.0% (30 of 100); no clear trend (4 terms)"     
      [19] "  Online: Fall 2022 30.0% (30 of 100); no clear trend (4 terms)"        
      [20] "  Hybrid: Fall 2022 0.0% (0 of 100); no clear trend (4 terms)"          
      [21] "  Not classified: Fall 2022 40.0% (40 of 100); no clear trend (4 terms)"

---

    Code
      lapply(c("majors", "returning", "leaving", "enrollment", "dfw", "online"),
      function(part) college_page_method_notes(page, part))
    Output
      [[1]]
      [1] "A student is counted in the college whose program holds their first major that term, as Headcount counts students (a second major, a minor or a concentration elsewhere does not move them)."
      [2] "Read in fall terms through Spring 2021, the last settled term, home campus ABQ, a line a student level."                                                                                     
      [3] "A line's trend is named when it is more than the year-to-year scatter."                                                                                                                      
      
      [[2]]
      [1] "A student is in the college whose major was their first major that term. The rate is the share of them who came back the next regular term (a fall's next term is the spring), with students who finished a degree left out, as Retention counts it."
      [2] "Read as Retention opens: fall terms, undergraduate, every home campus, followed into terms through Fall 2024, the last settled term."                                                                                                                
      [3] "A term is drawn when at least 5 of its students could be followed. A line's trend is named when it is more than the year-to-year scatter."                                                                                                           
      
      [[3]]
      [1] "The students who left without a degree between Fall 2020 and Spring 2021, whose last major was in the college, placed by the credits they had when they left, as Graduation reads them."                        
      [2] "Graduation reads them as one span of terms, not term by term: the credits of a student whose record began before the class lists cannot be read, so an early term's count would hold only part of its students."
      
      [[4]]
      [1] "A student is counted at census (the 15th day of instruction) in each of the college's courses they were registered in, a late drop included: a student in two of its courses is counted twice. A course is the college's when its subject is."
      [2] "Read in fall terms through Fall 2021, the last settled term, at teaching campuses ABQ and EA, a line a course level. A crosslisted class's students are counted under the listing they registered in."                                        
      [3] "A line's trend is named when it is more than the year-to-year scatter."                                                                                                                                                                       
      
      [[5]]
      [1] "A course is the college's when its subject is, whoever takes it. The rate is DFW grades over graded attempts in its lower-division courses, as DFW Rates counts it."
      [2] "Read as DFW Rates opens: fall terms, every teaching campus, graded through Fall 2022."                                                                              
      [3] "A term is drawn when it has at least 30 attempts. A line's trend is named when it is more than the year-to-year scatter."                                           
      
      [[6]]
      [1] "Each line is the part of the graded attempts in the college's lower-division courses that were in sections delivered that way, as Course Formats reads a section's delivery."
      [2] "Read as Course Formats opens: fall terms, every teaching campus, graded through Fall 2022."                                                                                  
      [3] "A term is drawn when the college has at least 30 attempts. A line's trend is named when it is more than the year-to-year scatter."                                           
      

