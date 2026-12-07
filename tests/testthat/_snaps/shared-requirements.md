# a program that asks for more of an area gets those Gen Ed cards, which also fill the flexible choices (I97)

    Code
      view$coverage_note
    Output
      [1] "Gen Ed: 13 of 23 minimum credits represented by courses already shown or explicitly completed; 10 credits earmarked in open space. The program's extra credits in its Gen Ed areas also count as the flexible Gen Ed choices. Other boxes do not have to be Gen Ed. Flexible-area coverage is provisional because catalog wording needs clarification. This is illustrative coverage, not a degree audit."

# elective cards the college's upper-level minimum needs say upper level, latest first (I123)

    Code
      unique(marked$title)
    Output
      [1] "Upper level · toward the 26 required"
    Code
      unique(marked$category)
    Output
      [1] "Upper-level degree credit"
    Code
      marked$detail[1]
    Output
      [1] "3 of the 9 upper-level credits this plan still needs: the college asks for 26 and the courses shown give 17. Choose an upper-level course here, from a minor or any subject whose entry conditions you meet."
    Code
      degree_upper_level_note(view$shared$upper, view$allowances)
    Output
      [1] "Standard college upper-level minimum: 26 credits; 17 in the courses shown; the other 9 on the elective cards marked Upper level."
    Code
      degree_upper_level_note(short$shared$upper, short$allowances)
    Output
      [1] "Standard college upper-level minimum: 70 credits; 17 in the courses shown; the other 43 on the elective cards marked Upper level. The plan has no open space from the upper-level stage for the last 10: they must come from the program's own choices taken at the upper level."
    Code
      degree_upper_level_note(met$shared$upper, met$allowances)
    Output
      [1] "Standard college upper-level minimum: 12 credits; 17 in the courses shown."

