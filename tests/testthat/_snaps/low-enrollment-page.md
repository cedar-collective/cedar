# terms of both kinds give no rows, and a term type is named as one

    Code
      cat(low_enrollment_mixed_terms_note(mixed))
    Output
      These terms need two different lists. Nobody has registered for Spring 2021 yet: that gets a schedule check, each scheduled course against its own history. Registrations are in for Fall 2020 and fall terms: that gets a list of classes. Choose one kind and run again.

# a scope with nothing small lists nothing, and says so as a result

    Code
      cat(low_enrollment_empty_note(none))
    Output
      Nothing to review. No active class in these filters is at its threshold, under it, or within a quarter above it.

---

    Code
      cat(low_enrollment_empty_note(list(mode = "concerns")))
    Output
      Nothing to review. No scheduled course in these filters has averaged under its threshold, or within five students of it, and none is without same-season history.

# the cards say what each band is, in each view's own words

    Code
      as.data.frame(low_enrollment_summary_cards(summarize_low_enrollment_bands(page),
      "alerts"))
    Output
                  key value          label                   note     tone
      1      critical     0       Critical under 50% of threshold critical
      2       warning     0        Warning    50–75% of threshold  warning
      3         watch     2          Watch   75–100% of threshold     info
      4        buffer     2        Monitor         over threshold  success
      5         total     4  Total Classes           in this list     <NA>
      6      students    48 Total Students       in these classes     <NA>
      7 mean_enrolled 12.00 Avg Class Size       students a class     <NA>

---

    Code
      as.data.frame(low_enrollment_summary_cards(summarize_low_enrollment_bands(
        schedule), "concerns"))
    Output
               key value                  label                    note     tone
      1   critical     0       Historically Low  under 50% of threshold critical
      2    warning     0             Borderline     50–75% of threshold  warning
      3      watch     0                  Watch    75–100% of threshold     info
      4     buffer     0         Near Threshold    at or over threshold  success
      5 no_history     5 No Same-Season History nothing to compare with  neutral
      6      total     5          Total Courses            in this list     <NA>

# a list too long for history lines says so, and its classes show a dash

    Code
      notes[[length(notes)]]
    Output
      $lead
      [1] "This list is too long for each class's history. "
      
      $text
      [1] "A run that finds more than 2 sections leaves the Prior History column empty. Choose a college or a department to see it."
      

# counts still moving, and a schedule check, are said above the list; settled counts need no note

    Code
      low_enrollment_view_notes(moving)
    Output
      [[1]]
      [[1]]$lead
      [1] "Registration was still open when these counts were downloaded. "
      
      [[1]]$text
      [1] "Counts for Fall 2020 (pulled Aug 17, 2020) were downloaded before registration closed, so classes can still gain or lose students. Compare each class with its history before acting."
      
      

---

    Code
      low_enrollment_view_notes(schedule)
    Output
      [[1]]
      [[1]]$lead
      [1] "Schedule check: Spring 2021 has no registrations yet. "
      
      [[1]]$text
      [1] "Each scheduled course is compared with its own enrollment in its last 4 spring terms on the same campus. Courses in green are above the threshold but close to it. A course with no spring history there lists where else it has run."
      
      

# the scope bar states the view, the run's filters, the pulls, the thresholds and how many are listed

    Code
      str(describe_low_enrollment_scope(page))
    Output
      List of 5
       $ View      : chr "Classes, by registrations"
       $ Scope     : chr "All campuses · All departments"
       $ Terms     : chr "Spring 2020 (pulled Jan 13, 2020)"
       $ Thresholds: chr "Lower 12, Upper 15, Split 10, Graduate 5 · smallest section listed 0"
       $ Listed    : chr "5 classes"

---

    Code
      str(describe_low_enrollment_scope(schedule))
    Output
      List of 5
       $ View      : chr "Schedule check, by each course's history"
       $ Scope     : chr "All campuses · All departments"
       $ Terms     : chr "Spring 2021 (pulled Jan 19, 2021)"
       $ Thresholds: chr "Lower 12, Upper 12, Split 10, Graduate 5"
       $ Listed    : chr "5 courses"

---

    Code
      str(describe_low_enrollment_scope(mixed))
    Output
      List of 3
       $ View : chr "None: terms of two kinds"
       $ Scope: chr "All campuses · All departments"
       $ Terms: chr "Fall 2020 (pulled Aug 17, 2020); Spring 2021 (pulled Jan 19, 2021)"

---

    Code
      str(scope_of(list(course_campus = c("ABQ", "EA"), dept_code = "HIST", level = c(
        "upper", "grad"))))
    Output
      List of 5
       $ View      : chr "Classes, by registrations"
       $ Scope     : chr "Campus ABQ, EA · Department HIST · Level Upper, Graduate"
       $ Terms     : chr "Spring 2020 (pulled Jan 13, 2020)"
       $ Thresholds: chr "Lower 12, Upper 12, Split 10, Graduate 5 · smallest section listed 1"
       $ Listed    : chr "4 classes"

---

    Code
      str(scope_of(list(course_college = "ARTS", pt = "1", im = "ONL")))
    Output
      List of 5
       $ View      : chr "Classes, by registrations"
       $ Scope     : chr "All campuses · College ARTS · Part of term 1 · Method ONL"
       $ Terms     : chr "Spring 2020 (pulled Jan 13, 2020)"
       $ Thresholds: chr "Lower 12, Upper 12, Split 10, Graduate 5 · smallest section listed 1"
       $ Listed    : chr "1 class"

# each view's section says what it lists and how it is counted

    Code
      str(low_enrollment_section_words("alerts"))
    Output
      List of 2
       $ title   : chr "Classes at or near their threshold"
       $ sentence: chr "Each active class that is at, under or just over the threshold for its level, smallest first. A crosslisted cla"| __truncated__

---

    Code
      cat(unlist(low_enrollment_method_notes(page)), sep = "\n\n")
    Output
      We start with the class schedule: every active section in Spring 2020 and the students enrolled in it. A class is one section, or the sections crosslisted together.
      
      Class Size is the number we compare with the minimum: everyone in the class. The cards for Total Students and Avg Class Size use it, counting each class once.
      
      A crosslisted class is one row. Crosslisted Sections names each section it is listed as, with that section's own students in parentheses, including sections outside your filters. A class taught on two campuses names each section's campus. The row shows the class's primary section when your filters include it.
      
      Sects is how many sections the course has in the term, and Course Total is everyone in them. Prior History is the course's enrollment in its last 4 earlier terms.
      
      We compare each class with the minimum for its level: lower 12, upper 12, split 10, graduate 5. We list a class if it is at or under the minimum, or up to a quarter above it.
      
      The colors show how close each row is to its own minimum: red is under half of it, yellow is 50% to 75%, blue is 75% up to and including it, and green is over it.
      
      Courses on the excluded list, such as independent study.
      
      Sections with no students.
      
      Prior History is not shown when the run finds more than 500 sections.
      
      A small class may be a required course, a capstone, or a section added on purpose. We cannot tell that from the schedule.
      
      low-enrollment#sections

---

    Code
      str(low_enrollment_section_words("concerns"))
    Output
      List of 2
       $ title   : chr "Scheduled courses that have run small"
       $ sentence: chr "Each scheduled course whose earlier terms averaged at or near the threshold for its level, smallest first."

---

    Code
      cat(unlist(low_enrollment_method_notes(schedule)), sep = "\n\n")
    Output
      No one has registered for Spring 2021 yet, so we start with the class schedule: every course with an active section, on each campus. We look up how many students the course has had before.
      
      Hist Avg is the course's average enrollment over its last 4 terms of the same season, on the same campus. A crosslisted class counts all its students together.
      
      Sects is the number of sections scheduled. # Terms is how many earlier terms we used. Trend is the direction of a straight line through them, with no test of whether it is more than chance.
      
      We compare that average with the minimum for the course's level: lower 12, upper 12, split 10, graduate 5. We list a course if its average is under the minimum or within five students of it.
      
      The colors show how close each row is to its own minimum: red is under half of it, yellow is 50% to 75%, blue is 75% or more but still under, and green is at or over it.
      
      Courses on the excluded list, such as independent study.
      
      A course with no history in this season has no average. It is listed, shown in gray and counted on its own card. Prior History shows its latest offerings in other seasons, on other campuses or under other topics. We do not use those to judge it.
      
      low-enrollment#schedule-check

---

    Code
      cat(low_enrollment_split_note("alerts"))
    Output
      Classes listed under both an undergraduate and a graduate number: at least one code is 499 or lower and one is 500 or higher. Crosslisted Sections names each section the class is listed as, with its own students, and Class Size is everyone in the class.

---

    Code
      cat(low_enrollment_split_note("concerns"))
    Output
      Classes listed under both an undergraduate and a graduate number: at least one code is 499 or lower and one is 500 or higher. Split Partners names every course the class is listed under, and Hist Avg counts everyone in the class.

