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

# the instructors' gap as text

    Code
      cat(format_course_section_spread(p, "fall"), sep = "\n")
    Output
      HIST 3110, fall terms, by instructor (3 or more of 10 or more graded students a term)
      Attempts with no instructor recorded, left out: 40
      Fall terms: beyond chance 11.3 points, chance alone 7.2 (Most of the difference is more than chance); 4 terms, consolidating, the fitted line from 18.1 to 0.0
        Fall 2019: 3 instructors, 120 students, beyond chance 18.6, chance alone 7.2, outside chance 1 above and 1 below
        Fall 2020: 3 instructors, 120 students, beyond chance 13.1, chance alone 7.2, outside chance 1 above and 1 below
        Fall 2021: 3 instructors, 120 students, beyond chance 6.9, chance alone 7.2, outside chance 0 above and 0 below
        Fall 2022: 3 instructors, 120 students, beyond chance 0.0, chance alone 7.2, outside chance 0 above and 0 below

