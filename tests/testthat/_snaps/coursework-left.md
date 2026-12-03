# CD01: the figures' parts are the cone's counts, the two kinds of other course as one

    Code
      writeLines(coursework_left_term_parts(left)$label)
    Output
      one more regular term, or none
      two more regular terms
      three more regular terms
      four more regular terms

---

    Code
      writeLines(paste(coursework_left_term_parts(longer)$n,
      coursework_left_term_parts(longer)$label))
    Output
      3 one more regular term, or none
      1 two more regular terms
      2 three more regular terms
      0 four or more regular terms

# CD01: a reading with too few students says why and draws nothing

    Code
      writeLines(c(coursework_left_status(NULL), coursework_left_status(few),
      coursework_left_status(build(cd01$starts[cd01$starts$student_id == "D-E", ])),
      coursework_left_status(build(cd01$starts[0, ]))))
    Output
      What was left is not read for this scope.
      Too few to describe: 5 of the 7 majors who reached 90 earned credits and had 4 regular terms to finish were awarded a degree in that time.
      The majors who reached 90 earned credits did so too recently to have had 4 regular terms to finish.
      No major here reached 90 earned credits where it can be seen.

---

    Code
      writeLines(format_coursework_left(few))
    Output
      What was left at 90 earned credits
        reached it and can be read: 8 (0 cannot); too recent to follow: 1; followed: 7
        awarded a degree within 4 regular terms: 5 (1 in the term they reached it); not in that time: 2
        Too few to describe: 5 of the 7 majors who reached 90 earned credits and had 4 regular terms to finish were awarded a degree in that time.

# CD01: the reading as text

    Code
      writeLines(format_coursework_left(left))
    Output
      What was left at 90 earned credits
        reached it and can be read: 8 (3 cannot); too recent to follow: 1; followed: 7
        awarded a degree within 4 regular terms: 5 (1 in the term they reached it); not in that time: 2
        started between Fall 2020 and Spring 2021; grades and degrees read through Spring 2023
        the middle student still passed 3 courses here, over 2 regular terms, for 15 credits
        the 17 courses they passed, by kind (courses, share, a student):
          upper-division in the major                               8  47.1%   1.60
          lower-division in the major                               1   5.9%   0.20
          in the department of their minor or second major          2  11.8%   0.40
          on the Gen Ed list                                        1   5.9%   0.20
          anything else                                             5  29.4%   1.00
          other upper-division courses among anything else: 4
        regular terms still to go: one more regular term, or none 2; two more regular terms 1; three more regular terms 2; four more regular terms 0
        a minor or a second major: 3 of 5 (60.0%); 0.67 courses in its department a student; 1 whose minor has no unit on file
        courses 2 or more of them still passed (students, share, of them for a minor or second major):
          HIST 300         3  60.0%     0
          ANTH 310         2  40.0%     1
          HIST 491         2  40.0%     0
          HIST 492         2  40.0%     0

