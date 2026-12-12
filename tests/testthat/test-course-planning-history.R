# EC-11 and EC-11b provide raw institutional boundary rows. Edges and metadata
# below are explicit analytical parameters, not institutional fixture tables.
# The history reads the course-term measure table (ADR-001 step 7), counted
# here over each fixture's class list and schedule as the transform counts it.

test_that("Gen Ed suggestions retain season, campus and session and suppress small first-day cells", {
  h <- course_history(c("SOCI 100", "SOCI 101", "SOCI 104"))
  x <- get_gen_ed_planning_options(test_sections_regstats, h, planning_gen_ed, "fall", 3)
  social <- x[x$subject_course == "SOCI 100", ]
  expect_equal(nrow(social), 3L)
  expect_equal(social$first_day_enrl[social$campus == "ABQ" & social$part_term == "1"], 107)
  expect_equal(social$first_day_enrl[social$campus == "ABQ" & social$part_term == "1H"], 28)
  expect_equal(social$first_day_enrl[social$campus == "EA"], 58)
  expect_true(all(social$capacity == 100))
  expect_true(all(x$term <= history_edges$last_enrolled_complete))
  expect_true(all(x$term %% 100 == 80))
  expect_false(anyDuplicated(x[c("campus", "subject_course", "college", "part_term")]) > 0L)
  spring <- get_gen_ed_planning_options(test_sections_regstats, h, planning_gen_ed, "spring", 3)
  expect_setequal(spring$term, 202010L)
  expect_true(all(spring$season_frequency == "1 of 1"))
  # An earlier source edge makes EA's small 2018 offering the latest one.
  early <- get_course_planning_history(test_sections_regstats, test_course_terms_regstats, "SOCI 100",
    list(last_enrolled_complete = 201880L))
  small <- get_gen_ed_planning_options(test_sections_regstats, early, planning_gen_ed, "fall", 3)
  expect_true(is.na(small$first_day_enrl[small$campus == "EA"]))
  expect_equal(small$pressure_status[small$campus == "EA"], "Suppressed (<10)")
  expect_error(get_gen_ed_planning_options(select(test_sections_regstats, -credits_min), h,
    planning_gen_ed, "fall", 3), "missing: credits_min")
})

test_that("course pressure retains campus, college and session and uses first-day capacity", {
  h <- course_history()
  full <- h$pressure %>% filter(campus == "ABQ", part_term == "1", term == 202080L)
  half <- h$pressure %>% filter(campus == "ABQ", part_term == "1H", term == 202080L)
  online <- h$pressure %>% filter(campus == "EA", term == 202080L)
  expect_equal(full$first_day_enrl, 107)
  expect_equal(full$capacity, 100)
  expect_equal(full$first_day_fill, 1.07)
  expect_true(full$near_full)
  expect_equal(half$first_day_enrl, 28)
  expect_equal(half$first_day_fill, .28)
  expect_equal(online$first_day_enrl, 58)
  expect_equal(online$first_day_fill, .58)
  # The table's first day is calc_first_day_enrl()'s over the same rows.
  first_day <- calc_first_day_enrl(test_students_regstats, test_sections_regstats, by_part_term = TRUE)
  at <- first_day %>% filter(campus == "ABQ", subject_course == "SOCI 100", term == 202080L)
  expect_equal(at$first_day_enrl[at$part_term == "1"], 107L)
  expect_equal(at$first_day_enrl[at$part_term == "1H"], 28L)
  tbl <- test_course_terms_regstats %>% filter(campus == "ABQ", subject_course == "SOCI 100", term == 202080L)
  expect_equal(tbl$first_day_enrl[tbl$part_term == "1"], 107L)
  expect_equal(tbl$first_day_enrl[tbl$part_term == "1H"], 28L)
  expect_false(any(h$pressure$term > history_edges$last_enrolled_complete))
  term <- h$terms %>% filter(campus == "ABQ", term == 202080L)
  expect_equal(term$capacity, 200)
  expect_true(term$near_full) # A constrained full-term session cannot be diluted.
  expect_equal(nrow(h$pressure), 10L)
})

test_that("a crosslisted class's partner listing has its own seats and first-day fill (I138)", {
  # Fall 2020: SOCI 104 as the partner listing of SOCI 103's class, with its
  # own 100 seats and 58 students on the first day. It reads as it does when
  # it is a class of its own.
  paired <- course_history("SOCI 104", sections = partner_listing_sections,
                           course_terms = partner_listing_course_terms)
  row <- paired$pressure %>% filter(term == 202080L)
  expect_equal(nrow(row), 1L)
  expect_true(row$source_matched)
  expect_equal(c(row$capacity, row$first_day_enrl, row$first_day_fill), c(100, 58, .58))
  expect_equal(paired$pressure, course_history("SOCI 104")$pressure)
  # The home listing's row is its own students against its own seats.
  home <- course_history("SOCI 103", sections = partner_listing_sections,
                         course_terms = partner_listing_course_terms)$pressure %>%
    filter(term == 202080L)
  expect_equal(c(home$capacity, home$first_day_enrl, home$first_day_fill), c(100, 58, .58))
})

# The base class list was exported without status dates; EC-11 carries them on
# every row, and EC-11b leaves one 201980 row undated.
test_that("status-date coverage names undated terms from the data", {
  expect_true(all(class_list_status_date_coverage(test_students)$coverage == "none"))
  expect_true(all(class_list_status_date_coverage(test_students_regstats)$coverage == "complete"))
  partial <- class_list_status_date_coverage(test_students_course_history)
  expect_equal(partial$coverage[partial$term == 201980L], "partial")
  expect_equal(partial$n_rows[partial$term == 201980L] - partial$n_dated[partial$term == 201980L], 1L)
  expect_true(all(partial$coverage[partial$term != 201980L] == "complete"))
  # Waitlist rows never need a date: an undated waitlist row leaves a term complete.
  waiting <- test_students_regstats
  waiting$registration_status_code[1] <- STATUS_WAITLIST
  waiting$registration_date[1] <- NA
  expect_true(all(class_list_status_date_coverage(waiting)$coverage == "complete"))
  expect_error(class_list_status_date_coverage(select(test_students, -registration_date)), "registration_date")
})

# EC-11c (ISSUES.md I28): every row is dated, but the 2H session began after the
# pull. Its first day is pending, not undated, and the begun session's count is
# kept as a lower bound rather than reported as the course's first day.
test_that("a session not yet begun leaves the first day pending, with the begun count kept", {
  course <- calc_first_day_enrl(test_students_pending_session, test_sections_pending_session)
  expect_equal(nrow(course), 1L)
  expect_true(is.na(course$first_day_enrl))
  expect_equal(course$first_day_basis, "sessions_pending")
  expect_equal(course$first_day_started_enrl, 8L)
  by_session <- calc_first_day_enrl(test_students_pending_session, test_sections_pending_session,
    by_part_term = TRUE)
  begun <- by_session %>% filter(part_term == "1")
  later <- by_session %>% filter(part_term == "2H")
  expect_equal(begun$first_day_enrl, 8L)
  expect_equal(begun$first_day_basis, "complete")
  expect_true(is.na(later$first_day_enrl))
  expect_equal(later$first_day_basis, "sessions_pending")
  expect_equal(later$first_day_started_enrl, 0L)
  # The table carries the same verdicts per session.
  tbl <- pending_session_terms %>% arrange(part_term)
  expect_equal(tbl$part_term, c("1", "2H"))
  expect_equal(tbl$first_day_basis, c("complete", "sessions_pending"))
  expect_equal(tbl$first_day_enrl, c(8L, NA_integer_))
  expect_equal(tbl$first_day_started_enrl, c(8L, 0L))
  # One undated row is a different failure: no lower bound, and no session to wait for.
  undated <- calc_first_day_enrl(test_students_course_history, test_sections_course_history) %>%
    filter(subject_course == "SOCI 101", term == 201980L)
  expect_true(is.na(undated$first_day_enrl))
  expect_equal(undated$first_day_basis, "undated")
  expect_true(is.na(undated$first_day_started_enrl))
  # Course history names the reason per session.
  h <- get_course_planning_history(test_sections_pending_session, pending_session_terms,
    "SOCI 100", list(last_enrolled_complete = 202180L))
  expect_equal(h$pressure$pressure_status[h$pressure$part_term == "2H"], "Session not yet begun")
  expect_false(h$pressure$pressure_status[h$pressure$part_term == "1"] == "Session not yet begun")
})

# ISSUES.md I28: a section the schedule gives no start date was filed with the
# rows that have no status dates, and its reason said so. EC-11c's rows all
# carry status dates; here its 2H section loses its start date, then its
# schedule row.
test_that("a section with no start date is not reported as missing status dates", {
  no_start <- test_sections_pending_session %>%
    mutate(start_date = if_else(part_term == "2H", as.Date(NA), start_date))
  expect_equal(sum(is.na(no_start$start_date)), 1L)
  course <- calc_first_day_enrl(test_students_pending_session, no_start)
  expect_true(is.na(course$first_day_enrl))
  expect_equal(course$first_day_basis, "no_start_date")
  # No lower bound either: a section with no start has no begun-or-not.
  expect_true(is.na(course$first_day_started_enrl))
  by_session <- calc_first_day_enrl(test_students_pending_session, no_start, by_part_term = TRUE)
  expect_equal(by_session$first_day_basis[by_session$part_term == "1"], "complete")
  expect_equal(by_session$first_day_enrl[by_session$part_term == "1"], 8L)
  expect_equal(by_session$first_day_basis[by_session$part_term == "2H"], "no_start_date")
  # A class-list section with no schedule row has no start date to read.
  unscheduled <- calc_first_day_enrl(
    test_students_pending_session, filter(test_sections_pending_session, part_term != "2H"))
  expect_equal(unscheduled$first_day_basis, "no_start_date")
  # A missing status date still decides it: that is the class list's gap.
  one_undated <- test_students_pending_session
  one_undated$registration_date[one_undated$registration_status_code %in% STATUS_REGISTERED][1] <- NA
  expect_equal(calc_first_day_enrl(one_undated, no_start)$first_day_basis, "undated")
  # Course history names the reason on the session it belongs to.
  terms <- pending_session_terms %>%
    mutate(first_day_basis = if_else(part_term == "2H", "no_start_date", first_day_basis))
  h <- get_course_planning_history(no_start, terms, "SOCI 100",
    list(last_enrolled_complete = 202180L))
  expect_equal(h$pressure$pressure_status[h$pressure$part_term == "2H"], "Section start date missing")
})

test_that("frequency includes observed source terms when a course was absent", {
  h <- course_history("SOCI 104")
  fall <- h$frequency %>% filter(campus == "ABQ", term_type == "fall")
  spring <- h$frequency %>% filter(campus == "ABQ", term_type == "spring")
  summer <- h$frequency %>% filter(campus == "ABQ", term_type == "summer")
  expect_equal(fall$offered_terms, 1L)
  expect_equal(fall$eligible_terms, 3L)
  expect_equal(spring$offered_terms, 0L)
  expect_equal(spring$eligible_terms, 1L)
  expect_equal(summer$eligible_terms, 0L) # Not inferred to be a non-offering.
  h <- course_history()
  fall <- h$frequency %>% filter(campus == "ABQ", term_type == "fall")
  expect_equal(fall$typical_seats, 200)
  expect_equal(fall$near_full_terms, 1L)
  expect_equal(fall$scored_terms, 2L) # The oldest half-term first-day cell is small.
  pair <- course_history(c("SOCI 100", "SOCI 101"))
  expect_false(any(pair$frequency$subject_course == "SOCI 101" & pair$frequency$campus == "EA"))
  expect_equal(nrow(distinct(pair$frequency, subject_course, campus)), 3L)
})

test_that("unmatched, implausible, small and missing capacity histories fail closed", {
  h <- course_history(c("SOCI 100", "SOCI 101", "SOCI 102", "SOCI 103", "SOCI 104"),
    test_sections_course_history, course_history_terms)
  p <- h$pressure
  expect_false(any(p$subject_course == "SOCI 102" & p$term == 202080L))
  expect_true(is.na(p$capacity[p$subject_course == "SOCI 103" & p$term == 202080L]))
  no_match <- p %>% filter(subject_course == "SOCI 104")
  expect_false(no_match$source_matched)
  expect_true(is.na(no_match$first_day_fill))
  partial <- p %>% filter(subject_course == "SOCI 101", term == 202080L)
  expect_false(partial$source_matched)
  expect_false(partial$pressure_known)
  expect_equal(partial$capacity, 200)
  expect_true(is.na(partial$near_full))
  small <- p %>% filter(subject_course == "SOCI 100", campus == "EA", term == 201880L)
  expect_true(small$small_cell)
  expect_true(is.na(small$first_day_enrl) && is.na(small$first_day_fill) && is.na(small$near_full))
  expect_true(is.na(small$capacity_constrained))
  spring <- h$frequency %>% filter(subject_course == "SOCI 100", campus == "ABQ", term_type == "spring")
  expect_equal(spring$offered_terms, 1L)
  expect_equal(spring$scored_terms, 0L)
  undated <- p %>% filter(subject_course == "SOCI 101", term == 201980L)
  expect_false(undated$first_day_known)
  expect_false(undated$pressure_known)
  expect_true(is.na(undated$first_day_enrl))
  expect_equal(undated$pressure_status, "First-day dates unavailable")
  expect_true(is.na(partial$first_day_enrl)) # A partial match never exposes a partial count.
  expect_equal(get_course_planning_history(test_sections, test_course_terms, "none", list())$state, "unavailable")
  expect_equal(course_history("CSCI 1260")$state, "empty")
  expect_error(course_history(sections = select(test_sections_regstats, -available)), "missing: available")
  # The table is the measure's, not a recount's.
  expect_error(course_history(course_terms = calc_cl_enrls(test_students_regstats, by_part_term = TRUE)),
    "build_course_terms")
})

# Missing rows and source windows are fixture-backed; they are not zeros in a chart.
test_that("the single history table distinguishes non-offerings and missing source coverage", {
  h <- course_history("SOCI 104")
  spring <- h$offerings %>% filter(campus == "ABQ", term == 202010L)
  expect_equal(spring$pressure_status, "Not offered")
  expect_equal(spring$capacity, 0)
  expect_true(is.na(spring$first_day_enrl))
  summer <- h$offerings %>% filter(campus == "ABQ", term == 202060L)
  expect_equal(summer$pressure_status, "Source unavailable")
  expect_true(is.na(summer$capacity))
  pair <- course_history(c("SOCI 100", "SOCI 101"))
  expect_false(any(pair$offerings$subject_course == "SOCI 101" & pair$offerings$campus == "EA"))
  # The first-day count needs dated statuses; the builder, not the reader, says so.
  expect_error(build_course_terms(select(test_students_regstats, -registration_date),
    attempts_for(test_students_regstats), test_sections_regstats), "registration_date")
})
