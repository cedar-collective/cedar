# RR01: At a Glance's first line is every student together, its one figure the latest term's rate

    Code
      writeLines(gsub("<br>", "\n  ", rows$hover[rows$term == 202380L], fixed = TRUE))
    Output
      Fall 2023
        81.7% came back: 49 of 60
        11 did not come back
    Code
      str(took[c("figure", "unit", "reading")])
    Output
      List of 3
       $ figure : chr "81.7%"
       $ unit   : NULL
       $ reading: chr "Came back the next term"
    Code
      as.data.frame(took$parts)
    Output
        value          label series
      1    49 of 60 students      1

# RR01: each signs chart has one figure, the gap between two of its lines

    Code
      str(counted[c("figure", "unit", "reading")])
    Output
      List of 3
       $ figure : chr "−89.6"
       $ unit   : chr "± 8.8 points"
       $ reading: chr "Came back less often"
    Code
      as.data.frame(counted$parts)
    Output
        value         label series
      1  0.0% Three or more      4
      2 89.6%       No sign      1
    Code
      str(one[c("figure", "unit", "reading")])
    Output
      List of 3
       $ figure : chr "−65.4"
       $ unit   : chr "± 31.7 points"
       $ reading: chr "Came back less often"
    Code
      as.data.frame(one$parts)
    Output
        value         label series
      1 25.0% With the sign      1
      2 90.4%    Without it      2

# RR01: the share with a sign among those who left, beside the same share among those who came back

    Code
      str(card[c("figure", "unit", "reading")])
    Output
      List of 3
       $ figure : chr "+53.0"
       $ unit   : chr "± 28.2 points"
       $ reading: chr "Those who left had at least one sign more often than those who came back"
    Code
      as.data.frame(card$parts)
    Output
        value             label series
      1 61.5% Did not come back      1
      2  8.5%         Came back      2
    Code
      retention_sign_definition()
    Output
      [1] "A warning sign is any one of these five, known by the end of the term: a late withdrawal; a D, an F or another grade that does not count as passing; no courses passed at all; fewer than 12 credits; or a GPA under 2.0 coming into the term."

# RR01: with a college chosen, the page reads its students beside UNM's line, its departments as groups

    Code
      writeLines(gsub("<br>", "\n  ", rows$hover[rows$term == 202380L], fixed = TRUE))
    Output
      College of Arts and Sciences, Fall 2023
        85.0% came back: 34 of 40
        6 did not come back
      UNM, every college, Fall 2023
        81.7% came back: 49 of 60
        11 did not come back
    Code
      str(took[c("figure", "unit", "reading")])
    Output
      List of 3
       $ figure : chr "+3.3"
       $ unit   : chr "± 15.1 points"
       $ reading: chr "Came back more often"
    Code
      as.data.frame(took$parts)
    Output
        value                        label series
      1 85.0% College of Arts and Sciences      1
      2 81.7%           UNM, every college     NA

# RT01: the dashboard as text carries each semester's line and who has none

    Code
      cat(lines[grepl("semester|no start", lines)], sep = "\n")
    Output
      Started first-time, 1st semester, Fall 2022, returned by signs: no sign 78.0% (156 of 200); one sign — (0 of 0); two signs — (0 of 0); three or more — (0 of 0).
      Started first-time, 3rd semester, Fall 2022, returned by signs: no sign 85.0% (85 of 100); one sign — (0 of 0); two signs — (0 of 0); three or more — (0 of 0).
      Started first-time, 5th semester, Fall 2022, returned by signs: no sign 80.0% (80 of 100); one sign — (0 of 0); two signs — (0 of 0); three or more — (0 of 0).
      Started first-time, 8th semester (spring start), Fall 2022, returned by signs: no sign 83.3% (5 of 6); one sign — (0 of 0); two signs — (0 of 0); three or more — (0 of 0).
      Started as a transfer, 1st semester, Fall 2022, returned by signs: no sign 75.0% (30 of 40); one sign — (0 of 0); two signs — (0 of 0); three or more — (0 of 0).
      Started first-time, 1st semester: 82.0% in Fall 2023; rising.
      Started first-time, 3rd semester: 85.0% in Fall 2023; steady.
      Started first-time, 5th semester: 74.0% in Fall 2023; falling.
      Started first-time, 8th semester (spring start): 83.3% in Fall 2023; steady.
      Started as a transfer, 1st semester: 75.0% in Fall 2023; steady.
      In no semester's line: 16 with no start on record, 24 after their 8th semester, 0 in a semester reaching back before the arrival records (Spring 2016).
      Started first-time, semesters not read in the latest term, left out: 1.

# RT05: a semester's chart is its own students' lines, with one figure and no trend word

    Code
      writeLines(gsub("<br>", "\n  ", first$hover[first$term == 202280L], fixed = TRUE))
    Output
      No sign, first-time students in their 1st semester, Fall 2022
        100.0% came back: 150 of 150
        0 did not come back: 0.0% of those who did not
      One sign, first-time students in their 1st semester, Fall 2022
        20.0% came back: 6 of 30
        24 did not come back: 54.5% of those who did not
      Two signs, first-time students in their 1st semester, Fall 2022
        0.0% came back: 0 of 14
        14 did not come back: 31.8% of those who did not
      Three or more, first-time students in their 1st semester, Fall 2022
        0.0% came back: 0 of 6
        6 did not come back: 13.6% of those who did not
    Code
      writeLines(gsub("<br>", "\n  ", transfer$hover[transfer$term == 202280L &
        transfer$line == "Two signs"], fixed = TRUE))
    Output
      Two signs, transfer students in their 1st semester, Fall 2022
        0.0% came back: 0 of 5
        5 did not come back: 50.0% of those who did not
    Code
      str(gap[c("figure", "unit", "reading")])
    Output
      List of 3
       $ figure : chr "−100.0"
       $ unit   : chr "± 0.0 points"
       $ reading: chr "Came back less often"
    Code
      cat(grep("returned by signs", format_retention_dashboard(p), value = TRUE),
      sep = "\n")
    Output
      Started first-time, 1st semester, Fall 2022, returned by signs: no sign 100.0% (150 of 150); one sign 20.0% (6 of 30); two signs 0.0% (0 of 14); three or more 0.0% (0 of 6).
      Started first-time, 3rd semester, Fall 2022, returned by signs: no sign 94.4% (85 of 90); one sign 0.0% (0 of 10); two signs — (0 of 0); three or more — (0 of 0).
      Started first-time, 5th semester, Fall 2022, returned by signs: no sign 80.0% (80 of 100); one sign — (0 of 0); two signs — (0 of 0); three or more — (0 of 0).
      Started first-time, 8th semester (spring start), Fall 2022, returned by signs: no sign 83.3% (5 of 6); one sign — (0 of 0); two signs — (0 of 0); three or more — (0 of 0).
      Started as a transfer, 1st semester, Fall 2022, returned by signs: no sign 85.7% (30 of 35); one sign — (0 of 0); two signs 0.0% (0 of 5); three or more — (0 of 0).

# RS01: the page says who it counts: the level's students by how they started, other levels left out

    Code
      describe_retention_scope(who)
    Output
                                                Counted, Fall 2022 
                       "7 Undergraduate students, home campus ABQ" 
                                                  New in Fall 2022 
                               "2 first-time students, 1 transfer" 
                                          Started before Fall 2022 
                                "1 first-time student, 1 transfer" 
                                               Start not on record 
                                                      "2 students" 
                                                       Not counted 
      "students at another level: Graduate 2; no level recorded 1" 
    Code
      describe_retention_scope(everywhere)
    Output
                                                Counted, Fall 2022 
                     "8 Undergraduate students, every home campus" 
                                                  New in Fall 2022 
                              "2 first-time students, 2 transfers" 
                                          Started before Fall 2022 
                                "1 first-time student, 1 transfer" 
                                               Start not on record 
                                                      "2 students" 
                                                       Not counted 
      "students at another level: Graduate 2; no level recorded 1" 
    Code
      describe_retention_scope(every_level)
    Output
                                 Counted, Fall 2022 
      "10 students at every level, home campus ABQ" 
                                   New in Fall 2022 
                "2 first-time students, 1 transfer" 
                           Started before Fall 2022 
                 "1 first-time student, 1 transfer" 
                                Start not on record 
                                       "5 students" 
    Code
      describe_retention_scope(graduate)
    Output
                                                     Counted, Fall 2022 
                                 "2 Graduate students, home campus ABQ" 
                                                    Start not on record 
                                                           "2 students" 
                                                            Not counted 
      "students at another level: Undergraduate 7; no level recorded 1" 
    Code
      cat(retention_who_note(who))
    Output
      Transfer students are counted from their first term here, like everyone else. Students at another level are not counted. To see them, choose that level above. In Fall 2022 we counted 7 students. 3 were new that term (2 first-time students and 1 transfer, including any who started the summer before), and 2 had started earlier (1 first-time student and 1 transfer). For the other 2, our records do not show when they started. Most of these were readmitted, moved from another campus or level, or were here before our records begin. If a student started more than once, we use the latest start.
    Code
      cat(retention_who_note(graduate))
    Output
      Transfer students are counted from their first term here, like everyone else. Students at another level are not counted. To see them, choose that level above. We cannot tell which of the 2 students in Fall 2022 were new, because the registrar's records never call any of them first-time or a new transfer at this level.
    Code
      cat(retention_who_note(NULL))
    Output
      Transfer students are counted from their first term here, like everyone else. Students at another level are not counted. To see them, choose that level above.

# RR01: the dashboard as text

    Code
      cat(format_retention_dashboard(rr01$dashboard), sep = "\n")
    Output
      Came back the next fall or spring, fall terms, level UG; settled through Fall 2024, grades through Fall 2022.
      Left out: 8 awarded a degree that term or before the next fall or spring (0 in between, 0 applied for one not yet posted). Not shown yet: 10 in Fall 2024, whose next term, Spring 2025, is not complete.
      Overall: 71.7% for Fall 2020, 81.7% for Fall 2023; over 4 terms the line changes by +3.3 points a year. Chance and ordinary ups and downs could account for a change of about 4.9, so we call it steady.
        Fall 2020: 43 of 60 returned, 71.7%.
        Fall 2021: 45 of 60 returned, 75.0%.
        Fall 2022: 47 of 60 returned, 78.3%.
        Fall 2023: 49 of 60 returned, 81.7%.
      A late withdrawal, Fall 2023: 6 students, 0.0% returned against 90.7% without; 54.5% of those who did not return.
      A DFW grade, Fall 2022: 7 students, 28.6% returned against 86.5% without; 41.7% of those who did not return.
      Passed none of their courses, Fall 2022: 5 students, 0.0% returned against 85.5% without; 38.5% of those who did not return.
      Fewer than 12 credits, Fall 2023: 8 students, 25.0% returned against 90.4% without; 54.5% of those who did not return.
      GPA under 2.0 coming in, Fall 2023: 6 students, 66.7% returned against 82.7% without; 18.2% of those who did not return.
      No sign, Fall 2022: 43 of 48 returned, 89.6%; 5 did not, 38.5% of those who did not return.
      One sign, Fall 2022: 2 of 2 returned, —; 0 did not, 0.0% of those who did not return.
      Two signs, Fall 2022: 2 of 4 returned, —; 2 did not, 15.4% of those who did not return.
      Three or more, Fall 2022: 0 of 6 returned, 0.0%; 6 did not, 46.2% of those who did not return.
      At least one sign, Fall 2022: 8 of the 13 who did not return, 61.5%; 4 of the 47 who returned, 8.5%.
      Two or more signs, Fall 2022: 8 of the 13 who did not return, 61.5%; 2 of the 47 who returned, 4.3%.
      College AS: 85.0% in Fall 2023; steady.
      College EN: 75.0% in Fall 2023; steady.
      Entered Fall 2021 (62): 0.0% 2nd semester (spring); 0.0% 3rd semester (fall); 0.0% 4th semester (spring); 0.0% 5th semester (fall).
      Entered Fall 2022 (62): 0.0% 2nd semester (spring); 0.0% 3rd semester (fall); 0.0% 4th semester (spring); 0.0% 5th semester (fall).
      Entered Fall 2023 (62): 0.0% 2nd semester (spring); 0.0% 3rd semester (fall); — 4th semester (spring); — 5th semester (fall).
      Entered Fall 2024 (10): — 2nd semester (spring); — 3rd semester (fall); — 4th semester (spring); — 5th semester (fall).
      Course MATH 101 (ABQ): 21 with a DFW, 9.5% back against 91.7% after passing; 17.2 beyond the passers' rate.

# RR01: the method note gives the arithmetic behind the trend's verdict

    Code
      cat(retention_trend_arithmetic(t), sep = "\n")
    Output
      over 4 terms the line changes by +3.3 points a year. Chance and ordinary ups and downs could account for a change of about 4.9, so we call it steady.

