# coming back sets the passers' return beside the non-passers', one, two and three semesters on

    Code
      for (p in row$panels) cat(p$heading, paste(p$bars$label, p$bars$text), p$
      verdict, sep = "\n")
    Output
      The next semester
      Passed 66.7% (4 of 6)
      Did not pass 100.0% (1 of 1)
      -33.3 points for passing
      2 semesters later
      Passed 40.0% (2 of 5)
      Did not pass 0.0% (0 of 1)
      +40.0 points for passing
      3 semesters later
      
      Too few students to compare yet

# against non-takers reads each semester's return finding and its verdict

    Code
      cat(row$measure, "\n")
    Output
      Came back (a graduate who left does not count) 
    Code
      for (p in row$panels) cat(p$heading, paste(p$bars$label, p$bars$text), p$
      verdict, sep = "\n")
    Output
      The next semester
      Took it 60.0% of 5
      Similar students 10.0%
      Better than similar students
      2 semesters later
      Took it 0.0% of 2
      Similar students 25.0%
      About the same as similar students
      3 semesters later
      
      Not yet known

# against non-takers names the students its run covers (M94)

    Code
      cat(scope(build()), "\n")
    Output
      Freshman · every home campus · every term 
    Code
      cat(scope(build(term = 202010L, campus = "ABQ")), "\n")
    Output
      Freshman · home campus ABQ · Spring 2020 
    Code
      cat(scope(build(term = c(202010L, 202110L))), "\n")
    Output
      Freshman · every home campus · 2 Spring terms 
    Code
      cat(scope(build(term = c(202010L, 202080L))), "\n")
    Output
      Freshman · every home campus · 2 terms 

# next courses shows each later course taken most, on the campus with the most who could have

    Code
      cat(row$measure, row$panels[[1]]$heading, paste(row$panels[[1]]$bars$label, row$
        panels[[1]]$bars$text), sep = "\n")
    Output
      The 2 later courses taken by the most students, within 3 semesters
      STAT 245
      Took it 75.0% (9 of 12 who could have)

# prepared for it reads the two DFW rates and lists what the groups differed on

    Code
      cat(row$measure, "\n")
    Output
      DFW rate in SPAN 201 
    Code
      as.data.frame(row$before$rows)
    Output
                       measure first second
      1       Pell eligibility 33.3% 100.0%
      2 first-generation share 66.7% 100.0%
    Code
      cat(row$before$note, "\n")
    Output
      2 of the 2 things measured beforehand differed. Read entering SPAN 101 for those who passed it first, and entering SPAN 201 for the rest. 

---

    Code
      cat(capped$before$note, "\n")
    Output
      2 of the 2 things measured beforehand differed; the largest is shown. Read entering SPAN 101 for those who passed it first, and entering SPAN 201 for the rest. 

# groups that did not differ, or that nothing was measured about, say so and list nothing

    Code
      cat(banded("small")$note, banded("unavailable")$note, sep = "\n")
    Output
      Not far apart on the 5 things measured beforehand. Read entering SPAN 101 for those who passed it first, and entering SPAN 201 for the rest.
      Nothing measured beforehand could be compared.

# a gap between groups whose ACT scores differed lists the scores and keeps its verdict and colour

    Code
      cat(unlike$panels[[1]]$verdict, unlike$before$note, alike$before$note, sep = "\n")
    Output
      Better than similar students
      Among the 2 takers with a score on file; the matching does not use ACT.
      Looked alike beforehand on ACT score (24.0 against 24.0), among the 2 takers with a score on file.

# CB01: by classification sets each group against similar students who did not take the course

    Code
      cat(view$similar$scope, "\n")
    Output
      every home campus · every term 
    Code
      cat(view$similar$matched_on, "\n")
    Output
      term, home campus, range of high-school GPA and full- or part-time status 
    Code
      print(view$rows$similar_verdict)
    Output
      [1] NA                 "Too few to judge" NA                 "Too few to judge"
    Code
      for (verdict in c("better", "worse", "same")) cat(judged(verdict)$
        similar_verdict[[2]], "\n")
    Output
      Better 
      Worse 
      About the same 

# CB01: by classification reads one campus, and says so when it has nothing to read

    Code
      cat(downstream_glance_by_classification(rows, "GA")$note, none$note, sep = "\n")
    Output
      No student on GA has a next semester that is complete in our records yet.
      Too few graded students to read who came back.

