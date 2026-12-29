# the page's words

    Code
      describe_repeated_courses_scope(r, test_dims)
    Output
      $Campus
      [1] "ABQ"
      
      $Department
      [1] "Mathematics and Statistics"
      
      $Courses
      [1] "undergraduate"
      
      $`Courses ranked over`
      [1] "Fall 2020, Fall 2021, Fall 2022"
      
      $Attempts
      [1] "15"
      
      $Repeats
      [1] "5"
      
      $`Grades through`
      [1] "Fall 2022"
      
    Code
      repeated_courses_method_notes(r, "share")
    Output
      $start
      [1] "We start with every graded attempt and late withdrawal in undergraduate courses, fall terms only, at the campuses and for the colleges or departments picked. An attempt is one student in one course in one term."
      
      $count
      [1] "An attempt is a repeat when the student got a D, F or W in the same course in an earlier term and had not passed it since. The earlier attempt can be in any term and on any campus. A C- counts as not passing, as on DFW Rates."
      [2] "The share is a term's repeats divided by all its attempts."                                                                                                                                                                       
      
      $left_out
      [1] "A course dropped before the drop deadline is not an attempt, and does not make the next one a repeat."                                                                                                                                                                                                                                                                   
      [2] "A student who passed a course and takes it again is in the attempts and is not a repeat."                                                                                                                                                                                                                                                                                
      [3] "The data begins in Fall 2020. A student who did not pass a course before then, or at another institution, looks like a first-time student here. The terms in the first year of the data are left off the line, because most of their repeats cannot be seen. The next few terms still read a little low: a student who came back after more than a year is missed there."
      
      $current
      [1] "Grades are complete through Fall 2022."
      
    Code
      repeated_courses_method_notes(r, "courses")
    Output
      $start
      [1] "We start with every graded attempt and late withdrawal in undergraduate courses, fall terms only, at the campuses and for the colleges or departments picked. An attempt is one student in one course in one term."
      [2] "The courses are read over Fall 2020, Fall 2021, Fall 2022 together. A course taught on two campuses is two rows."                                                                                                  
      
      $count
      [1] "An attempt is a repeat when the student got a D, F or W in the same course in an earlier term and had not passed it since. The earlier attempt can be in any term and on any campus. A C- counts as not passing, as on DFW Rates."
      [2] "The share is a course's repeats divided by all its attempts."                                                                                                                                                                     
      [3] "Passed is the share of attempts that ended in a C or better, or CR. It is given for a course's repeats and for its first attempts: students with no earlier attempt in it."                                                       
      
      $left_out
      [1] "A course dropped before the drop deadline is not an attempt, and does not make the next one a repeat."                                                                                                                                             
      [2] "A student who passed a course and takes it again is in the attempts and is not a repeat."                                                                                                                                                          
      [3] "A course with fewer than 20 attempts is not listed, and a pass rate over fewer than 10 attempts is not given. The Do They Pass? chart draws courses with 20 repeats or more: in a smaller course one student moves the rate by more than 5 points."
      [4] "The data begins in Fall 2020. A student who did not pass a course before then, or at another institution, looks like a first-time student here."                                                                                                   
      
      $compare
      [1] "The gap is the repeats' pass rate minus the first attempts', in points. The ± after it is how far it could move just from which students happened to take the course (two standard errors)."
      
      $caution
      [1] "Students repeating a course have already not passed it once, so the gap between the two pass rates does not show what repeating a course does."
      
      $current
      [1] "Grades are complete through Fall 2022."
      
    Code
      repeated_courses_method_notes(r, "followup")
    Output
      $start
      [1] "We start with every D, F and W in undergraduate courses at the campuses and for the colleges or departments picked, over Fall 2020, Fall 2021. A student with two is counted twice. A C- counts as not passing, as on DFW Rates."
      
      $count
      [1] "We look at the year after each one: the next three terms, summer included."                                                                                                                                                                                                                      
      [2] "Took the course again: a grade or late withdrawal in the same course, on any campus. Enrolled, did not take it again: enrolled at UNM in at least one of those terms. Did not enroll again: in none of them."                                                                                    
      [3] "Class standing is the student's when the term began. New students were in their first term here; the freshmen are continuing students whose credits still placed them in a freshman semester. Pell eligibility, first generation, gender, and race and ethnicity are what was on file that term."
      
      $left_out
      [1] "A grade whose year is not over is not judged: 2 of them, after Fall 2021."                                                                                                          
      [2] "Left out: 0 by students who had already passed the course, and 0 in the term the student finished a degree."                                                                        
      [3] "A group with fewer than 30 D, F and W grades is not listed, and the chart leaves out groups with under 1% of them. A student with nothing on file is in no group for that question."
      
      $compare
      [1] "The gap is a group's share who took the course again minus everyone else's, in points. The ± after it is how far it could move just from which students happened to be counted (two standard errors)."
      
      $caution
      [1] "Not taking a course again is not always a setback: a student may have changed majors, taken another course in its place, or not needed it. The groups also take different courses, and they overlap."
      
      $current
      [1] "Grades are complete through Fall 2022."
      
    Code
      repeated_courses_method_notes(r, "endings")
    Output
      $start
      [1] "We start with first-time students who entered in Fall 2020 and Fall 2021: the latest fall classes with 1 years behind them, up to three. Each student is counted once, over every term since they entered, whichever term type is picked. Only undergraduate courses at the campuses and for the colleges or departments picked are read."
      
      $count
      [1] "Finished a degree: a degree or certificate awarded here since they entered. Left without one: no degree, and not enrolled in the two regular terms after their last one."                                                                                                                                               
      [2] "Repeated a course: took at least one course again after a D, F or W in it. Enrolled again, repeated none: came back for a later term after a D, F or W and took none of those courses again. Only in their last term: every D, F and W came in the last term they enrolled, so no term followed in which to repeat one."
      [3] "A C- counts as not passing, as on DFW Rates."                                                                                                                                                                                                                                                                           
      
      $left_out
      [1] "2 students of these classes have neither finished nor left, and 0 more took none of the courses read. Neither is counted."
      [2] "Transfer students are left out, because their courses elsewhere are not seen."                                            
      [3] "With fewer than 30 students a bar is not drawn."                                                                          
      
      $caution
      [1] "This does not show that repeating a course helps a student finish. Students who finished were here longer and took more courses, so they had more chances both to get a D, F or W and to repeat a course."
      
      $current
      [1] "Grades are complete through Fall 2022."
      

