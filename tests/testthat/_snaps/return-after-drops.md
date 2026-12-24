# a scope with no student says so and is not an error

    Code
      cat(return_after_drops_none_words(none), "\n")
    Output
      No student in these choices was enrolled in a fall term, so there is nothing to read here. 

# each later class's two lines, its card and its tables

    Code
      str(card[c("figure", "unit", "reading")])
    Output
      List of 3
       $ figure : chr "+50.0"
       $ unit   : chr "± 70.7 points"
       $ reading: chr "Those who took one came back more often than students like them who did not"

# the section's words

    Code
      writeLines(format_return_after_drops(run_return_after_drops("fall")))
    Output
      After dropping a class, fall terms to Fall 2022
        left out: 1 in programs left out, 2 dropped more than two, 1 kept no class; undated (no second-half line): 202080
      
      A Second-Half Class — Dropped early
        202180   took      4 back  75.0%  did not      2 back  50.0%  gap  +25.0  alike  50.0% vs   0.0% gap  +50.0
        step As they are                                              kept 4 of 4       gap  +25.0
        step The same term, and as many classes dropped               kept 2 of 4       gap   +0.0
        step Also the same standing as the term began                 kept 2 of 4       gap   +0.0
        step Also the same GPA coming in                              kept 2 of 4       gap   +0.0
        step Also as many credits still taken in full-term classes    kept 2 of 4       gap  +50.0  closest
      
      A Second-Half Class — Withdrew late
        202180   took      1 back 100.0%  did not      3 back  66.7%  gap  +33.3  alike 100.0% vs  50.0% gap  +50.0
        step As they are                                              kept 1 of 1       gap  +33.3
        step The same term, and as many classes dropped               kept 1 of 1       gap  +50.0
        step Also the same standing as the term began                 kept 1 of 1       gap  +50.0
        step Also the same GPA coming in                              kept 1 of 1       gap  +50.0
        step Also as many credits still taken in full-term classes    kept 1 of 1       gap  +50.0  closest
      
      An Intersession Class — Dropped early
        202180   took      0 back    —  did not      6 back  66.7%  gap    —  alike    — vs    — gap    —
        202080   took      1 back 100.0%  did not      1 back   0.0%  gap +100.0  alike    — vs    — gap    —
        step As they are                                              kept 1 of 1       gap  +42.9
        step The same term, and as many classes dropped               kept 1 of 1       gap +100.0
        step Also the same standing as the term began                 kept 1 of 1       gap +100.0
        step Also the same GPA coming in                              kept 1 of 1       gap +100.0  closest
        step Also as many credits still taken in full-term classes    kept 0 of 1       gap    —
      
      An Intersession Class — Withdrew late
        202180   took      1 back 100.0%  did not      3 back  66.7%  gap  +33.3  alike 100.0% vs  50.0% gap  +50.0
        step As they are                                              kept 1 of 1       gap  +33.3
        step The same term, and as many classes dropped               kept 1 of 1       gap  +50.0
        step Also the same standing as the term began                 kept 1 of 1       gap  +50.0
        step Also the same GPA coming in                              kept 1 of 1       gap  +50.0
        step Also as many credits still taken in full-term classes    kept 1 of 1       gap  +50.0  closest

---

    Code
      str(return_after_drops_method_notes(run_return_after_drops("spring")),
      nchar.max = 1000)
    Output
      List of 7
       $ start     : chr "We start with the students at the chosen home campuses who were enrolled in a spring term, leaving out the students of the accelerated online programs, whose program decides what kind of class they take. Of them we keep the students who dropped one or two full-term classes that term and still had at least one class. A class dropped early (in the first weeks, with no grade) and a class withdrawn from late (with a W) are read apart; a student who did one of each is read in both."
       $ count     : chr [1:3] "A second-half class counts when the student signed up for it on or after the day of their first drop of that kind, and was still in it at the end of the term." "Summer classes count when the student took any class here the summer after the spring." "For each group we work out the share who were enrolled the next fall or spring, at UNM on any campus."
       $ compare   : chr [1:3] "Students who take another class differ from those who do not. We match them step by step: the same term and as many classes dropped, then the same standing as the term began, then the same GPA coming in, then as many credits still taken in full-term classes. A group of students who did not take one needs at least 1 in a step to be used." "The chart and the card read the last step that keeps at least half of those who took one; the steps table shows every step and what each one keeps." "The ± after a gap is how far the gap could move just from which students happened to be counted (two standard errors of the difference). A gap smaller than its ± could be chance."
       $ left_out  : chr [1:3] "We leave out 0 student-terms in the accelerated online programs, 0 in which the student dropped more than two full-term classes, and 0 with no class left after the drops." "A student awarded a degree that term, or before the next fall or spring, finished rather than left and is not counted." "A term is drawn when at least 1 of the students who took one have students like them; the table behind the chart gives everyone's rate for a group of 1 or more."
       $ caution   : chr [1:2] "Students who sign up for another class have usually already decided to stay. Matching on what we know does not remove that, so the gap says how differently the two groups came back, not that the class brought anyone back." "The class list keeps only the date of each class's latest change, so a second-half class counts as after the drop by the day it was last changed."
       $ current   : chr "A term appears once its next fall or spring is settled. Enrollment is settled through Fall 2022."
       $ statistics: chr "retention#after-a-drop"

