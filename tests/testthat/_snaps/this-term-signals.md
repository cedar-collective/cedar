# This Term's words: its text preview and how it is counted

    Code
      cat(format_this_term_signals(payload))
    Output
      Fall 2020; every college; ABQ, EA; lower; standard thresholds
      Counts: at census
      
      Each screen:
        Enrollment Bumps: 3 courses (SOCI 100 (EA) 50; SOCI 100 (ABQ) 36; SOCI 100 (ABQ, 1H) 10)
        Enrollment Dips: 1 course (SOCI 101 50)
        High Waitlists: 0 courses
        Saturation: 4 courses (SOCI 100 (ABQ) 100.0%; SOCI 100 (EA) 60.0%; SOCI 100 (ABQ, 1H) 30.0%)
        Early Drops: 1 course (SOCI 100 12)
        Late Drops: 1 course (SOCI 100 12)
      
      Registration watch: Fall 2020 · ABQ, EA
      4 courses on at least one list; 0 usually near full and not listed.
      Near full means at least 60% of seats filled at census.
      
      Growth near capacity (2): more students than usual, and its sections are now near full.
        SOCI 100 (EA · ARTS): 60 enrolled against a usual 8; 100 seats, 60.0% filled at census; 3 screens.
        SOCI 100 (ABQ · ARTS): 100 enrolled against a usual 54; 100 seats, 100.0% filled at census; 24 drops beyond the usual range; 6 screens.
      
      Falling demand (1): fewer students than usual, with seats to spare.
        SOCI 101 (ABQ · ARTS): 10 enrolled against a usual 70; 100 seats, 10.0% filled at census; 2 screens.
      
      Rising demand (1): more students than usual, with seats to spare.
        SOCI 100 (ABQ · ARTS · part 1H): 30 enrolled against a usual 15; 100 seats, 30.0% filled at census; 2 screens.
      
      By college:
        ARTS: growth near capacity 2, falling demand 1, rising demand 1

---

    Code
      cat(unlist(this_term_method_notes(payload)), sep = "\n")
    Output
      We take every lower-division course taught at ABQ and EA in Fall 2020, and count its students and its drops from the class lists.
      Each card is one list: courses with more students than usual, courses with fewer, courses with students still waiting for a seat, full courses, and courses with more early drops or more late withdrawals than usual. A card gives how many courses are on its list and the three with the most students behind it.
      Worth a look takes every course on any list and shows it once, for each campus, by the first of these that fits:
      Seats cut: fewer students than usual, and its sections are near full.
      Students waiting: students are still waiting for a seat.
      Growth near capacity: more students than usual, and its sections are now near full.
      Growth with churn: more students than usual, and more of them dropping.
      Falling demand: fewer students than usual, with seats to spare.
      Rising demand: more students than usual, with seats to spare.
      Drop spike: more drops than usual.
      Fuller than usual: fuller than its usual pattern.
      Usually near full: near full in most earlier terms, and nothing else unusual.
      Saturation, Term After Term takes every course that was near full in at least 1 earlier term of the same season, whether or not it is on another chart.
      Near Full, College by College takes every course with seats and students enough to judge, unusual or not, once for each campus and part of the term. A college's share is its courses that are near full, divided by all of its courses counted this way.
      The number of students is the count at census, or the number registered so far if census has not come. The usual number is the average at census in earlier terms of the same season.
      We compare each course with its own earlier terms of the same season and the same part of term.
      Enrollment and drops: we list a course when it is more than 1 student outside its usual range. The usual range is its average in earlier terms, give or take the size of its usual ups and downs (one standard deviation).
      Waitlists: at least 1 student is still waiting, not counting anyone already registered in the course.
      Full classes: at least 60% of the seats are taken. A course is always full when that was true in at least 1 earlier term of the same season. It also needs at least 1 student at census.
      Near full means at least 60% of the seats are taken.
      The earlier terms used: 2 earlier terms, only terms before the one shown, from the same season and part of term.
      Some courses have no usual range, because they ran in fewer than two earlier terms or had the same number every time. We could not judge them: 3 for enrollment, 6 for early drops, 6 for late drops, and 3 for full classes. For full classes we matched 7 courses to their seats on the schedule.
      When a course has changed its number, we count its terms under the old number too. No course listed here has changed its number.
      0 courses are near full most terms, with nothing else unusual. We leave them out of Worth a Look's four charts and draw them on Saturation.
      2 courses are more than 4 times or less than 1/4 of its usual, drawn at the chart's edge. The list has every course.
      A course on a list is unusual for itself. The list does not say why, and it is not a statistical test. With many courses, some will be outside their usual range by chance.
      regstats#unusual-terms

---

    Code
      cat(this_term_method_notes(dept)$start)
    Output
      We take every course the department teaches at ABQ and EA in Fall 2020, and count its students and its drops from the class lists.

---

    Code
      cat(this_term_method_notes(every_campus)$start)
    Output
      We take every course the department teaches on every campus in Fall 2020, and count its students and its drops from the class lists.

---

    Code
      cat(this_term_method_notes(halves)$start)
    Output
      We take every lower-division course taught at ABQ and EA in Fall 2020 (first half and second half only), and count its students and its drops from the class lists.

---

    Code
      cat(strsplit(format_this_term_signals(halves), "\n")[[1]][1])
    Output
      Fall 2020; every college; ABQ, EA; lower; first half and second half only; standard thresholds

