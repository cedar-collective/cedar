# the College page's words

    Code
      format_college_page(page)
    Output
       [1] "College: College of Arts and Sciences (AS)"                                                   
       [2] "Students in its majors"                                                                       
       [3] " Coming back the next term"                                                                   
       [4] "  Fall 2023: College of Arts and Sciences 85.0% (34 of 40); The university 81.7% (49 of 60)"  
       [5] "  Trend: College of Arts and Sciences steady; The university steady"                          
       [6] " Leaving without a degree"                                                                    
       [7] "  Close to a Degree: College of Arts and Sciences 2 (28.6%); The university 2 (28.6%)"        
       [8] "  Has the Credits: College of Arts and Sciences 1 (14.3%); The university 1 (14.3%)"          
       [9] "  Past the Aid Limit: College of Arts and Sciences 1 (14.3%); The university 1 (14.3%)"       
      [10] "Courses it teaches"                                                                           
      [11] " DFW grades in lower-division courses"                                                        
      [12] "  Fall 2022: College of Arts and Sciences 42.0% (42 of 100); The university 32.1% (45 of 140)"
      [13] "  Trend: College of Arts and Sciences steady; The university steady"                          

---

    Code
      lapply(c("returning", "leaving", "dfw"), function(part)
        college_page_method_notes(page, part))
    Output
      [[1]]
      [1] "The students counted are the college's: a student is in the college whose major was their first major that term. The rate is the share of them who came back the next regular term (a fall's next term is the spring), with students who finished a degree left out, as Retention counts it."
      [2] "Read as Retention opens: fall terms, undergraduate, every home campus, followed into terms through Fall 2024, the last settled term."                                                                                                                                                        
      [3] "A term is drawn for the college when at least 5 of its students could be followed. A line's trend is named when it is more than the year-to-year scatter."                                                                                                                                   
      
      [[2]]
      [1] "The students counted are the college's: a student who left is in the college of the major they last had. They left without a degree between Fall 2020 and Spring 2021, and each is placed in a group by the credits they had when they left."
      [2] "The share is of the students who left: the college's share of its own students who left, the university's of everyone who left. The groups are Graduation's, read as it opens; a share stays blank under 1 students."                        
      
      [[3]]
      [1] "The courses counted are the college's: a course is in the college its subject is taught by, whoever takes it. The rate is DFW grades over graded attempts in lower-division courses, as DFW Rates counts it."
      [2] "Read as DFW Rates opens: fall terms, every teaching campus, graded through Fall 2022."                                                                                                                       
      [3] "A term is drawn when it has at least 30 attempts. A line's trend is named when it is more than the year-to-year scatter."                                                                                    
      

