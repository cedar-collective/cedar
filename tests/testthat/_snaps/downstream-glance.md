# the course's own step reads its DFW rate on the campus with the most attempts

    Code
      cat(row$measure, row$bars$text, row$verdict, sep = "\n")
    Output
      DFW rate across 4 terms
      36.1% (13 of 36 graded attempts)
      Too few spring terms to read a trend

# against non-takers reads the return finding and its verdict

    Code
      cat(row$measure, paste(row$bars$label, row$bars$text), row$verdict, sep = "\n")
    Output
      Came back the next semester
      Took it 60.0% of 5
      Similar students 10.0%
      Better than similar students

# next courses reads the headline of the campus with the most students who could have

    Code
      cat(row$measure, paste(row$bars$label, row$bars$text), sep = "\n")
    Output
      STAT 245 within 3 regular terms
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

# a gap between groups that were not alike is shown with what differed and takes no colour

    Code
      cat(unlike$verdict, unlike$before$note, alike$before$note, sep = "\n")
    Output
      Better than similar students
      Among the 2 takers with a score on file; the matching does not use ACT.
      Looked alike beforehand on ACT score (24.0 against 24.0), among the 2 takers with a score on file.

