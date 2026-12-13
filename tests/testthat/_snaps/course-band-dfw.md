# BD02: the page's lists, their count by chance and the sentence

    Code
      cat(retention_band_sentence(r), retention_band_sentence(two),
      retention_band_sentence(hs), sep = "\n")
    Output
      Of the 2 courses read, 1 was harder on continuing students who entered the term with a GPA below 2.5 than the rest of their own term was, by more than for the course's other students, and 1 easier. Chance alone would put fewer than 1 on each list, so a course here is a place to look, not a finding.
      No course had 30 graded attempts by continuing students who entered the term with a GPA below 2.5 and 30 by its other students over these terms.
      Of the 2 courses read, 0 were harder on first-term students with a high-school GPA of 2.75 or lower than the rest of their own term was, by more than for the course's other students, and 0 easier. Chance alone would put fewer than 1 on each list, so a course here is a place to look, not a finding.

---

    Code
      cat(retention_band_guide(r), sep = "\n")
    Output
      DFW here is the share of the group's graded attempts at this course that ended in a D, F or W. DFW in their other courses is the same share over the other courses those students took that term.
      More here is the first less the second, in points: how much harder this course was for the group than the rest of their own term.
      Gap is More here for students with a GPA below 2.5 less More here for the course's other students. Above zero, the course is a bigger step up for them than for everyone else; a course that is hard on everyone has no gap. Each table opens with the widest gap first.
      Chance alone, up to: a gap no wider than this could be chance (two standard errors). Every gap listed is wider.
      DFW grades the gap stands for is the gap times the attempts by students with a GPA below 2.5: about how many more D, F and W grades they got here than they would have at the other students' step up. Click that heading to put the courses that stand for the most grades first.
      For example, GATE 101 (ABQ): students with a GPA below 2.5 got a D, F or W in 60.0% of 30 attempts here and in 20.0% of their other courses (+40.0 points). The course's other students: 20.0% here and 10.0% (+10.0 points). The gap is +40.0 less +10.0: +30.0 points, which over those 30 attempts is about 9 more DFW grades.

