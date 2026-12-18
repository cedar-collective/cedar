# no, single-term, and flat histories do not generate SD flags

    Code
      cat(result$baseline_info$coverage_note)
    Output
      Some courses have no usual range, because they ran in fewer than two earlier terms or had the same number every time. We could not judge them: 3 for enrollment, 6 for early drops, 6 for late drops, and 3 for full classes. For full classes we matched 7 courses to their seats on the schedule.

# Regstats follows a course across its codes (ADR-001 step 4)

    Code
      cat(result$course_key_info$note, fall$course_key_info$note, sep = "\n")
    Output
      When a course has changed its number, we count its terms under the old number too. 2 listed courses have an earlier number, shown in the Course column.
      When a course has changed its number, we count its terms under the old number too. No course listed here has changed its number.

# the page names a count by where it sat against census (I121)

    Code
      str(regstats_count_wording(watch_regstats$course_context$at_census))
    Output
      List of 6
       $ point : chr "census"
       $ column: chr "Census"
       $ usual : chr "Usual"
       $ across: chr "Census enrollment against its usual (log scale)"
       $ up    : chr "Seats filled at census"
       $ row   : chr [1:4] "at census" "at census" "at census" "at census"
    Code
      str(regstats_count_wording(FALSE))
    Output
      List of 6
       $ point : chr "so_far"
       $ column: chr "Registered so far"
       $ usual : chr "Usual at census"
       $ across: chr "Registered so far against its usual census (log scale)"
       $ up    : chr "Seats filled so far"
       $ row   : chr "so far"
    Code
      str(regstats_count_wording(c(TRUE, FALSE, NA)))
    Output
      List of 6
       $ point : chr "mixed"
       $ column: chr "Registered"
       $ usual : chr "Usual at census"
       $ across: chr "Registered against its usual census (log scale)"
       $ up    : chr "Seats filled"
       $ row   : chr [1:3] "at census" "so far" "undated"
    Code
      cat(regstats_count_point_fact(watch_regstats$count_point), "\n")
    Output
      at census 
    Code
      cat(regstats_count_point_fact(pending_session_count_point), "\n")
    Output
      at census, except registered so far in part 2H (begins Mar 01, 2022) 
    Code
      cat(regstats_count_point_fact(pending_session_count_point[2, ]), "\n")
    Output
      registered so far: part 2H (begins Mar 01, 2022) 
    Code
      cat(regstats_count_point_fact(mixed), "\n")
    Output
      at census, except registered so far in Fall 2021 part 2H (begins Mar 01, 2022) 
    Code
      cat(regstats_count_point_fact(dplyr::mutate(mixed, census_date = replace(
        census_date, 2, NA), at_census = replace(at_census, 2, NA))), "\n")
    Output
      at census, except registered so far in Fall 2021 part 2H (begins Mar 01, 2022); no census date known for Fall 2021 full term 

