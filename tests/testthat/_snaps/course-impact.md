# the second-try view names its groups and says what became of the first tries

    Code
      cat(course_sequence_headline(second)[[1]], sep = "\n")
    Output
      Students who passed SEQ 101 before SEQ 201 did not pass SEQ 201 100.0% of the time (2 of 2); students taking SEQ 201 a second time after a first try that did not pass, with no pass in SEQ 101 before, did not pass that second try 33.3% (1 of 3): a higher rate, by 66.7 points.
    Code
      cat(format_course_sequence_retakes(second), sep = "\n")
    Output
      7 first tries at SEQ 201 did not pass, with no pass in SEQ 101 before: 3 took SEQ 201 again; 1 passed SEQ 101, then took SEQ 201 again; 2 did not take SEQ 201 again; 1 had no term left in the records to take it again.
      66.7% of those with a term left took SEQ 201 again (4 of 6).

# a group too small to compare is a condition of its own, said in a sentence

    Code
      cat(text(both), sep = "\n")
    Output
      Only 2 passed SEQ 101 before taking SEQ 201 and 3 took SEQ 201 a second time after a first try that did not pass, with no pass in SEQ 101 before: fewer than the 4 students each group needs to be compared.
      Lower Min students per group in Settings to read a smaller group, or choose another later course.
    Code
      cat(text(windowed), sep = "\n")
    Output
      Inside the windows in Settings, only 0 passed SEQ 101 before taking SEQ 201 and 0 took SEQ 201 a second time after a first try that did not pass, with no pass in SEQ 101 before: fewer than the 1 students each group needs to be compared.
      Lower Min students per group in Settings to read a smaller group, or choose another later course.
    Code
      cat(text(both, "no_prior_pass")[[1]], sep = "\n")
    Output
      Only 2 passed SEQ 101 before taking SEQ 201 and 3 took SEQ 201 without a prior pass in SEQ 101: fewer than the 4 students each group needs to be compared.

# outcomes are compared inside HS GPA bands and matched step by step

    Code
      cat(course_sequence_closeness_verdict(aid))
    Output
      Matched on high-school GPA, credits already taken, and Pell and first-generation status, 2 of the 2 who passed SEQ 101 first have like students on the other path: the closest match that keeps at least half of them. There the groups were still apart on ACT score. Matching on ACT score too keeps 1: ACT is on file for 1 of the 2.

---

    Code
      cat(course_sequence_headline(result), sep = "\n")
    Output
      Students who passed SEQ 101 before SEQ 201 did not pass SEQ 201 100.0% of the time (2 of 2); students who took SEQ 201 without a prior pass in SEQ 101, 25.0% (1 of 4): a higher rate, by 75.0 points.
      The groups were far apart beforehand on 1 of the 2 things measured, most on ACT score (20.00 against 19.00), so the gap describes who took each path before it describes SEQ 101.

# how close the comparison gets as the groups are matched on more

    Code
      cat(format_course_sequence_closeness(result), sep = "\n")
    Output
      As they are: 5 of 5 matched; DFW 40.0% against 14.3%, gap +25.7 (chance alone ±51.2, could be chance); still apart on total credits entering, Pell eligibility and high-school GPA
      Same high-school GPA: 5 of 5 matched; DFW 40.0% against 13.3%, gap +26.7 (chance alone ±42.3, could be chance); still apart on total credits entering and Pell eligibility
      + same credits already taken: 4 of 5 matched; DFW 25.0% against 25.0%, gap +0.0 (chance alone ±50.0, could be chance); still apart on Pell eligibility
      + same Pell and first-generation status (closest): 3 of 5 matched; DFW 33.3% against 33.3%, gap +0.0 (chance alone ±0.0, could be chance); still apart on nothing measured
      Matched on high-school GPA, credits already taken, and Pell and first-generation status, 3 of the 5 who passed SEQ 101 first have like students on the other path: the closest match that keeps at least half of them. There the groups were close on everything measured.

---

    Code
      cat(course_sequence_closeness_verdict(first))
    Output
      Matching on high-school GPA alone keeps 2 of the 5 who passed SEQ 101 first, under half of them, so no matched reading speaks for them; as they are, the groups were still apart on total credits entering, Pell eligibility and high-school GPA.

---

    Code
      cat(course_sequence_closeness_verdict(none))
    Output
      No reading, even with the groups as they are, keeps half of those who passed SEQ 101 first.

# several later-course codes are one course: each student once, at the earliest attempt

    Code
      cat(course_sequence_headline(family)[1], sep = "\n")
    Output
      Students who passed SEQ 101 before SEQ 201 or SEQ 201X did not pass SEQ 201 or SEQ 201X 66.7% of the time (2 of 3); students who took SEQ 201 or SEQ 201X without a prior pass in SEQ 101, 25.0% (1 of 4): a higher rate, by 41.7 points.

# course_sequence_headline says the two rates, their counts and the balance verdict

    Code
      cat(headline, sep = "\n")
    Output
      Students who passed SPAN 101 before SPAN 201 did not pass SPAN 201 33.3% of the time (1 of 3); students who took SPAN 201 without a prior pass in SPAN 101, 0.0% (0 of 1): a higher rate, by 33.3 points.
      The groups were far apart beforehand on 2 of the 2 things measured, most on Pell eligibility (33.3% against 100.0%), so the gap describes who took each path before it describes SPAN 101.

