# the section's words: the finding and what a dot says

    Code
      f <- section_spread_findings(p, "fall")
      cat(f$label, f$direction, sep = "\n")
    Output
      Fall terms
      spreading, the fitted line from 0.0 to 39.9
    Code
      strip <- section_strip_data(p, "fall")
      cat(gsub("<br>", "\n", strip$course_terms$hover[1]), "\n")
    Output
      Fall 2022
      The course: 16 DFW of 30 (53.3%) in 3 sections 
    Code
      cat(gsub("<br>", "\n", strip$sections$hover[1]), "\n")
    Output
      Fall 2019
      A section of 10: 2 DFW (20.0%)
      Chance allows 0 to 45% for a section this size 
    Code
      named <- section_strip_data(p, "fall", with_instructor = TRUE)
      cat(gsub("<br>", "\n", named$sections$hover[1]), "\n")
    Output
      Fall 2019
      Taught by Abbott, Ada
      A section of 10: 2 DFW (20.0%)
      Chance allows 0 to 45% for a section this size 

