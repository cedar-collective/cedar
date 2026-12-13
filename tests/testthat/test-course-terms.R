# cedar_course_terms (R/branches/course-terms.R): the course-term measure table
# the count and fill readers filter instead of recounting the class list and
# the schedule (ADR-001 step 7, group 3). EC-11 and EC-11b are its fixtures:
# a designed class list and schedule with sessions, campuses, an unmatched
# section, a cancelled offering and an unknown capacity.

test_that("the table carries the class list's counts and the schedule's offerings at one grain", {
  tbl <- test_course_terms_regstats
  expect_identical(names(tbl), COURSE_TERMS_COLUMNS)
  expect_identical(attr(tbl, "course_terms_build_version"), COURSE_TERMS_BUILD_VERSION)
  expect_false(dplyr::is_grouped_df(tbl))
  expect_equal(anyDuplicated(tbl[course_term_key]), 0L)
  # EC-11: every offering has both a class list and a section, so every row is
  # matched on both sides.
  expect_false(anyNA(tbl$registered))
  expect_false(anyNA(tbl$sections))
  expect_true(all(tbl$sections_matched == tbl$sections))
  expect_true(all(tbl$seats_known))
  full <- tbl %>% filter(campus == "ABQ", subject_course == "SOCI 100", term == 202080L, part_term == "1")
  expect_equal(full$registered, 80L)
  expect_equal(full$dr_early, 18L)
  expect_equal(full$dr_late, 20L)
  expect_equal(full$census_enrl, 100)
  expect_equal(full$first_day_enrl, 107L)
  expect_equal(full$first_day_basis, "complete")
  expect_equal(full$sections, 1L)
  expect_equal(full$seats, 100)
  expect_equal(full$desr_enrl, 80L)
  expect_equal(full$subject_code, "SOCI")
  # The schedule's seats are get_enrl()'s (enrolled + available) and the first
  # day is calc_first_day_enrl()'s, read off the same tables.
  direct_seats <- get_enrl(test_sections_regstats, list(status = "A", uel = FALSE, group_cols = course_term_key)) %>%
    ungroup() %>% transmute(across(all_of(course_term_key)), direct = enrolled + avail)
  with_seats <- tbl %>% inner_join(direct_seats, by = course_term_key)
  expect_equal(nrow(with_seats), nrow(tbl))
  expect_equal(with_seats$seats, with_seats$direct)
  first_day <- calc_first_day_enrl(test_students_regstats, test_sections_regstats, by_part_term = TRUE)
  joined <- tbl %>% select(all_of(course_term_key), first_day_enrl) %>%
    inner_join(first_day, by = course_term_key, suffix = c("", ".direct"))
  expect_equal(nrow(joined), nrow(tbl))
  expect_equal(joined$first_day_enrl, joined$first_day_enrl.direct)
})

test_that("a side with no row is NA: unknown, never zero (EC-11b)", {
  tbl <- course_terms_for(test_students_course_history, test_sections_course_history)
  # SOCI 104's Fall 2020 section has no class-list row: the schedule offers it
  # and the class list says nothing, so its counts are unknown and no section
  # is matched.
  offered_only <- tbl %>% filter(subject_course == "SOCI 104", term == 202080L)
  expect_equal(nrow(offered_only), 1L)
  expect_equal(offered_only$sections, 1L)
  expect_equal(offered_only$sections_matched, 0L)
  expect_true(is.na(offered_only$registered))
  expect_true(is.na(offered_only$census_enrl))
  expect_true(is.na(offered_only$first_day_enrl))
  expect_true(is.na(offered_only$attempts))
  expect_equal(offered_only$seats, 100)
  expect_equal(offered_only$subject_code, "SOCI")   # the schedule's, no class list to read
  # SOCI 102's Fall 2020 section is cancelled: students registered and dropped,
  # the schedule offers nothing.
  cancelled <- tbl %>% filter(subject_course == "SOCI 102", term == 202080L)
  expect_equal(nrow(cancelled), 1L)
  expect_true(is.na(cancelled$sections))
  expect_true(is.na(cancelled$seats))
  expect_true(is.na(cancelled$seats_known))
  expect_equal(cancelled$registered, 60L)
  # SOCI 101's Fall 2020 has a second active section no student is listed in:
  # one of two matched, so a reader must not take its first day as the course's.
  partial <- tbl %>% filter(subject_course == "SOCI 101", term == 202080L)
  expect_equal(partial$sections, 2L)
  expect_equal(partial$sections_matched, 1L)
  expect_equal(partial$seats, 200)
  # SOCI 103's Fall 2020 capacity is unknown: the seats are not.
  unknown <- tbl %>% filter(subject_course == "SOCI 103", term == 202080L)
  expect_false(unknown$seats_known)
  # Regstats reads them as the schedule's side, never as class-list counts.
  opt <- list(term = 202080L, bypass_cache = TRUE,
              thresholds = list(min_impacted = 1, pct_sd = 1, chronic_fill_rate = .60,
                                min_sat_terms = 1, min_wait = 1, section_proximity = .3))
  result <- get_reg_stats(test_students_course_history, test_sections_course_history, opt, course_terms = tbl)
  coverage <- result$baseline_info$saturation_coverage
  expect_equal(coverage$unmatched, 1L)        # SOCI 104
  expect_gte(coverage$invalid_capacity, 1L)   # SOCI 103
  expect_false(any(result$dips$subject_course == "SOCI 104"))
})

test_that("a crosslisted class is one section under its home listing, and each listing has its own seats (XL04, I138)", {
  # Spring 2020: HIST 490 has a section of its own (S10003, 20 seats) and is
  # the partner listing of XL04 (XL0402, a limit of 20), whose home is ANTH
  # 490 (XL0401, a limit of 20). The class is one section, counted under ANTH
  # 490. Each listing has its own limit, so HIST 490 lists two sections and
  # 40 seats, and the class's seats are in the table once under each code.
  xl <- test_course_terms %>%
    filter(subject_course %in% c("HIST 490", "ANTH 490"), term == 202010L, campus == "ABQ",
           !is.na(listed_sections))
  hist <- xl %>% filter(subject_course == "HIST 490")
  anth <- xl %>% filter(subject_course == "ANTH 490")
  expect_equal(c(sum(hist$sections), sum(hist$listed_sections), sum(hist$seats)), c(1, 2, 40))
  expect_equal(c(sum(anth$sections), sum(anth$listed_sections), sum(anth$seats)), c(1, 1, 20))
  # A course that is only another class's partner listing that term offers no
  # section of its own and holds its own seats and headcount: ANTH 480 (XL01,
  # nobody enrolled, 20 open) and HIST 584 (XL02, 3 enrolled, 12 open).
  only_partner <- test_course_terms %>%
    filter(subject_course %in% c("ANTH 480", "HIST 584"), term == 202010L, campus == "ABQ") %>%
    arrange(subject_course)
  expect_equal(only_partner$sections, c(0L, 0L))
  expect_equal(only_partner$listed_sections, c(1L, 1L))
  expect_equal(only_partner$seats, c(20, 15))
  expect_equal(only_partner$desr_enrl, c(0L, 3L))
  # Sections added up over the term count each class once; seats count every
  # listing's. Spring 2020 at ABQ: the offered sections less the 6 partner
  # listings, and the seats of all of them.
  spring <- test_course_terms %>% filter(term == 202010L, campus == "ABQ", !is.na(listed_sections))
  offered <- test_sections %>% keep_offered_sections() %>% filter(term == 202010L, campus == "ABQ")
  expect_equal(nrow(keep_partner_sections(offered)), 6L)
  expect_equal(sum(spring$listed_sections) - sum(spring$sections), 6L)
  expect_equal(sum(spring$seats), sum(offered$enrolled + offered$available))
  # The partner's students stay under the partner's code (the fixture's
  # class-list rows carry no part of term, so the sides do not join here;
  # partner_listing_course_terms joins them).
  expect_equal(sum(test_course_terms$registered[test_course_terms$subject_course == "HIST 490" &
                                                  test_course_terms$term == 202010L], na.rm = TRUE), 2L)
  expect_error(build_course_terms(test_students_regstats, attempts_for(test_students_regstats),
                                  select(test_sections_regstats, -crosslist_role)),
               "crosslist_role")
})

test_that("a partner listing has its own matched section, first day and fill (I138)", {
  # SOCI 103 (home) and SOCI 104 (partner) are one class in Fall 2020, each
  # with 60 students, a limit of 100 and 58 students on the first day.
  pair <- partner_listing_course_terms %>%
    filter(subject_course %in% c("SOCI 103", "SOCI 104"), term == 202080L, campus == "ABQ") %>%
    arrange(subject_course)
  expect_equal(pair$sections, c(1L, 0L))
  expect_equal(pair$listed_sections, c(1L, 1L))
  expect_equal(pair$sections_matched, c(1L, 1L))
  expect_equal(pair$seats, c(100, 100))
  expect_true(all(pair$seats_known))
  expect_equal(pair$desr_enrl, c(60L, 60L))
  expect_equal(pair$registered, c(60L, 60L))
  expect_equal(pair$first_day_enrl, c(58L, 58L))
  expect_equal(pair$first_day_basis, c("complete", "complete"))
  # Nothing else in the table moves: every other row is the regstats
  # fixture's, column for column.
  others <- function(tbl) {
    tbl %>% filter(!(subject_course == "SOCI 104" & term == 202080L)) %>% as.data.frame()
  }
  expect_equal(others(partner_listing_course_terms), others(test_course_terms_regstats))
})

test_that("a course with its own class and a partner listing has the seats and students of both (I138)", {
  # Fall 2020: SOCI 103's own class (EC11-20) and its partner listing of SOCI
  # 102's class (EC11-21), each 60 students, a limit of 100 and 58 students
  # on the first day. One class of its own, two sections listed.
  row <- own_and_partner_course_terms %>%
    filter(subject_course == "SOCI 103", term == 202080L, campus == "ABQ")
  expect_equal(nrow(row), 1L)
  expect_equal(c(row$sections, row$listed_sections, row$sections_matched), c(1L, 2L, 2L))
  expect_equal(c(row$seats, row$desr_enrl, row$registered, row$census_enrl, row$first_day_enrl),
               c(200, 120, 120, 120, 116))
  expect_true(row$seats_known)
  expect_equal(row$first_day_basis, "complete")
  # The class it is a partner of is one section under its home listing, with
  # the home listing's own seats.
  home <- own_and_partner_course_terms %>%
    filter(subject_course == "SOCI 102", term == 202080L, campus == "ABQ")
  expect_equal(c(home$sections, home$listed_sections, home$seats), c(1, 1, 100))
})

test_that("a combined course's other rows stay with its home listing (XL06)", {
  # Fall 2020: ANTH 2190C's three rows are one group, one marked home and two
  # partner. The home rule counts a combined course by its group's total (47
  # students), which already holds the other rows' students, so they add no
  # seats or headcount of their own.
  combined <- test_course_terms %>%
    filter(subject_course == "ANTH 2190C", term == 202080L, campus == "ABQ", !is.na(listed_sections))
  expect_equal(c(combined$sections, combined$listed_sections), c(1L, 1L))
  expect_equal(combined$desr_enrl, 47L)
  expect_equal(combined$seats, 48)
})

test_that("every section is a home listing or a partner listing, never both", {
  home <- keep_home_sections(test_sections)
  partner <- keep_partner_sections(test_sections)
  expect_equal(nrow(home) + nrow(partner), nrow(test_sections))
  expect_length(intersect(home$section_id, partner$section_id), 0L)
  expect_true(all(partner$crosslist_role == "partner"))
  expect_error(keep_partner_sections(select(test_sections, -crosslist_role)), "crosslist_role")
})

test_that("the builder refuses a class list or schedule missing what it counts", {
  expect_error(build_course_terms(select(test_students_regstats, -as_of_date),
                                  attempts_for(test_students_regstats), test_sections_regstats),
               "as_of_date")
  expect_error(build_course_terms(test_students_regstats, attempts_for(test_students_regstats),
                                  select(test_sections_regstats, -start_date)),
               "start_date")
  expect_error(build_course_terms(test_students_regstats, attempts_for(test_students_regstats),
                                  select(test_sections_regstats, -course_id)),
               "course_id")
})

test_that("a reader scopes the table with the class list's option names and refuses the rest", {
  tbl <- test_course_terms_regstats
  ea <- filter_course_terms(tbl, list(course_campus = "EA", course = "SOCI 100"))
  expect_true(all(ea$campus == "EA" & ea$subject_course == "SOCI 100"))
  expect_gt(nrow(ea), 0L)
  half <- filter_course_terms(tbl, list(pt = "1H", term = 202080L))
  expect_equal(half$part_term, "1H")
  expect_equal(half$term, 202080L)
  expect_equal(nrow(filter_course_terms(tbl, list(subj = "SOCI"))), nrow(tbl))
  expect_equal(nrow(filter_course_terms(tbl, list(level = "lower", dept_code = "SOCI"))), nrow(tbl))
  for (bad in list(list(inst = "X"), list(crn = "EC11-1"), list(im = "ONL"), list(classification = "Freshman"),
                   list(crosslist = "home"))) {
    expect_error(filter_course_terms(tbl, bad), "does not carry", info = names(bad))
  }
  # The empty string a Shiny input sends for "no choice" is not a scope.
  expect_equal(nrow(filter_course_terms(tbl, list(inst = ""))), nrow(tbl))
  # The table's offerings are the active sections: that status is its own
  # scope, any other is a question it cannot answer.
  expect_equal(nrow(filter_course_terms(tbl, list(status = "A"))), nrow(tbl))
  expect_error(filter_course_terms(tbl, list(status = "C")), "active sections")
})

test_that("the build check is the measure's, the currency check the class list's", {
  tbl <- test_course_terms_regstats
  expect_invisible(require_course_terms_build(tbl, "a_reader"))
  older <- tbl
  attr(older, "course_terms_build_version") <- COURSE_TERMS_BUILD_VERSION - 1L
  expect_error(require_course_terms_build(older, "a_reader"), "build_course_terms")
  expect_error(require_course_terms_build(select(tbl, -seats), "a_reader"), "build_course_terms")
  expect_error(require_course_terms_build(calc_cl_enrls(test_students_regstats, by_part_term = TRUE), "a_reader"),
               "build_course_terms")
  # Current for the class list it was counted over, not for another's codes.
  expect_true(course_terms_is_current(tbl, test_students_regstats))
  expect_false(course_terms_is_current(tbl, rn01_course_tables$cedar_registrations))
})
