# outcomes are compared inside HS GPA bands and standardized to the treatment mix

    Code
      cat(course_sequence_headline(result), sep = "\n")
    Output
      Students who passed SEQ 101 before SEQ 201 did not pass SEQ 201 100.0% of the time (2 of 2); students who took SEQ 201 without a prior pass in SEQ 101, 25.0% (1 of 4): a higher rate, by 75.0 points.
      The groups were far apart beforehand on 1 of the 2 things measured, most on ACT score (20.00 against 19.00), so the gap describes who took each path before it describes SEQ 101.
      Matched on high-school GPA and on credits already taken, students without the prior pass did not pass 16.7% of the time against 100.0% for the 2 who passed SEQ 101 first: a gap of 83.3 points, where matching on high-school GPA alone gives a gap of 83.3 points.
      2 had no credits on record and are compared with others whose credits are not on record.

# passing X first is compared within the same GPA band and the same credits taken

    Code
      cat(course_sequence_headline(result)[-(1:2)], sep = "\n")
    Output
      Matched on high-school GPA and on credits already taken, students without the prior pass did not pass 25.0% of the time against 25.0% for the 4 who passed SEQ 101 first: no gap, where matching on high-school GPA alone gives a gap of 26.7 points.
      1 who passed SEQ 101 first had fewer than 1 students with the same GPA band and credits on the other path, and is left out; 1 had no credits on record and is compared with others whose credits are not on record.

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

# the sequence view's rates, chart and trend sentences read the cone's by_term

    Code
      cat(sentences, sep = "\n")
    Output
      Fall terms of SPAN 201, students who passed SPAN 101 first: the DFW rate has a value in 1 term; a trend is read from 3 or more.
      Fall terms of SPAN 201, students without a prior pass: the DFW rate has a value in 1 term; a trend is read from 3 or more.

