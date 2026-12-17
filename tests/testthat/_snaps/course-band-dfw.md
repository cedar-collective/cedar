# BD02: the page's lists, their count by chance and the sentence

    Code
      cat(retention_band_sentence(r), retention_band_sentence(two),
      retention_band_sentence(hs), sep = "\n")
    Output
      We checked 2 courses for continuing students who entered the term with a GPA below 2.5. 1 was harder on them than on the course's other students, and 1 was easier. Chance alone would put fewer than 1 on each list.
      No course had at least 30 grades from continuing students who entered the term with a GPA below 2.5 and 30 from its other students over these terms.
      We checked 2 courses for first-term students with a high-school GPA of 2.75 or lower. 0 were harder on them than on the course's other students, and 0 were easier. Chance alone would put fewer than 1 on each list.

---

    Code
      cat(retention_band_guide(r), sep = "\n")
    Output
      DFW here: of the grades this group got in this course, the share that were a D, an F or a withdrawal.
      DFW in their other courses: the same share, for all the other courses those students took that term.
      More here: the first minus the second, in percentage points. It shows how much harder this course was for the group than the rest of their own term.
      Gap: More here for students with a GPA below 2.5, minus More here for the course's other students. Above zero, the course is a bigger step up for them than for everyone else. A course that is equally hard for everyone has a Gap of zero. Each table starts with the widest Gap.
      Chance alone, up to: a Gap this size or smaller could easily be chance (two standard errors). Every course listed has a wider one.
      DFW grades the gap stands for: the Gap times the number of grades earned by students with a GPA below 2.5. It estimates how many more D, F and W grades they got here than they would have with the other students' step up. Click the heading to sort by it.
      An example, GATE 101 (ABQ). Students with a GPA below 2.5 got a D, F or W in 60.0% of their 30 grades here, and in 20.0% of their other courses. The difference is +40.0 points. For the course's other students the two rates are 20.0% and 10.0%, a difference of +10.0 points. The Gap is +40.0 minus +10.0, or +30.0 points. Over those 30 grades, that is about 9 more D, F and W grades.

