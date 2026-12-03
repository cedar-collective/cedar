# Holds and coming back: the opening day, the population, the two cones and
# the text preview, on the HR01 scenario (fixtures/scenario_tables.R).

test_that("a term opens on the first day half as busy as its busiest before classes begin", {
  o <- registration_open_days(registrations_hr01, dplyr::select(terms_hr01, term, start_date))
  fall <- o[o$term == 202680L, ]
  # The priority day (one student) is not the opening; the first day of
  # classes' six are not read; the early drop and the later row are not
  # registrations.
  expect_equal(fall$registration_opens, as.Date("2026-04-06"))
  expect_equal(c(fall$opening_day_students, fall$busiest_day_students, fall$dated_students), c(4L, 4L, 8L))
  expect_equal(o$registration_opens[o$term == 202610L], as.Date("2025-11-03"))
  # Spring 2025 has no dated row, and a term with no start date is not read.
  expect_false(202510L %in% o$term)
  no_start <- dplyr::mutate(terms_hr01, start_date = dplyr::if_else(term == 202680L, as.Date(NA), start_date))
  expect_false(202680L %in% registration_open_days(registrations_hr01, no_start)$term)
})

test_that("a student's first registration day is their earliest registered row", {
  f <- first_registration_dates(registrations_hr01, terms = 202610L)
  day <- function(id) f$first_registered_on[f$student_id == id]
  expect_equal(day("HR-01"), as.Date("2025-11-21"))
  # HR-04's earlier early drop is not a registration; HR-19 has only a late one.
  expect_equal(day("HR-04"), as.Date("2025-11-03"))
  expect_length(day("HR-19"), 0L)
  expect_setequal(unique(f$term), 202610L)
  expect_error(first_registration_dates(dplyr::select(registrations_hr01, -registration_date)),
               "registration_date")
})

test_that("the term dimension carries each term's opening day once its pull has seen the first day", {
  d <- build_cedar_terms(test_students, sections = test_sections, degrees = test_degrees)
  expect_s3_class(d$registration_opens, "Date")
  seen <- !is.na(d$newest_pull) & !is.na(d$start_date) & d$newest_pull >= d$start_date
  expect_true(all(is.na(d$registration_opens[!seen])))
  expect_true(all(d$registration_opens[!is.na(d$registration_opens)] < d$start_date[!is.na(d$registration_opens)]))
})

test_that("each student who could come back gets one group, the first that applies", {
  p <- holds_next_term_population(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01,
                                  list(level = "UG"))
  group <- setNames(as.character(p$rows$group), p$rows$student_id)
  expect_equal(unname(group[c("HR-01", "HR-02", "HR-13", "HR-15", "HR-16", "HR-19")]), rep("blocking", 6))
  # HR-15's hold ends on the opening day itself: in force that morning. HR-13
  # has an undecided hold too, and the blocking one ranks first.
  expect_equal(group[["HR-15"]], "blocking")
  expect_equal(unname(group[c("HR-06", "HR-14")]), c("undecided", "undecided"))
  expect_equal(group[["HR-03"]], "step")
  expect_equal(group[["HR-05"]], "not_blocking")
  # HR-04's hold ended before the day, HR-07's began after it, HR-17's is no
  # longer in the latest pull.
  expect_equal(unname(group[c("HR-04", "HR-07", "HR-08", "HR-17", "HR-23", "HR-24")]), rep("none", 6))
  expect_equal(p$rows$student_id[p$rows$withdrew_all], c("HR-12", paste0("HR-", 26:30)))
  # A graduate, a Summer term and a student not enrolled are not at issue.
  expect_false(any(c("HR-10", "HR-22", "HR-25") %in% p$rows$student_id))
  expect_equal(setNames(p$left_out$n, p$left_out$reason),
               c(degree = 1L, not_observable = 1L, no_opening = 1L, not_pulled = 1L))
  # Fall 2024's next term has no opening day, and Spring 2026's pull came
  # before its next term opened: neither term is read. Fall 2025 is read, so
  # its students left out one by one leave no term behind.
  expect_equal(p$terms_not_read, tibble::tibble(term = c(202480L, 202610L), reason = c("no_opening", "not_pulled")))
  expect_equal(p$opens$next_term, 202610L)
  expect_equal(p$opens$opens, as.Date("2025-11-03"))
  expect_error(holds_next_term_population(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01),
               "opt\\$level")
  expect_error(holds_next_term_population(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01),
                                          dplyr::select(terms_hr01, -registration_opens), list(level = "UG")),
               "registration_opens")
})

test_that("the return rates of each group, apart from those who withdrew from everything", {
  r <- get_holds_return(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01,
                        opt = list(level = "UG", min_band_n = 2L))
  o <- r$overall
  expect_equal(as.character(o$group), CEDAR_HOLD_GROUPS)
  expect_equal(o$students, c(6L, 2L, 1L, 1L, 6L))
  expect_equal(o$returned, c(5L, 2L, 1L, 0L, 5L))
  expect_equal(r$withdrew_all$students, c(3L, 1L, 1L, 0L, 1L))
  expect_equal(r$withdrew_all$returned, c(1L, 0L, 0L, 0L, 0L))
  expect_equal(c(r$population$n_counted, r$population$n_withdrew_all), c(16L, 6L))
  # Without the days they withdrew, nothing is set against a hold.
  expect_null(r$withdrew_timing)
  expect_null(r$withdrew_dated)
  expect_equal(nrow(r$by_term), 5L)
  code <- function(x) r$by_code[r$by_code$hold_code == x, ]
  expect_equal(c(code("BP")$students, code("BP")$returned), c(6L, 5L))
  expect_equal(code("ZZ")$status, "not_in_file")
  expect_false(r$transfer_credit)
})

test_that("the days a student withdrew are their withdrawn rows' first and last, when every one is dated", {
  w <- withdrawal_dates(registrations_hr01, terms = 202580L)
  expect_identical(w$student_id, c("HR-12", paste0("HR-", 26:30)))
  # HR-12's early drop on 2025-09-01 is not a withdrawal. One of HR-28's two
  # withdrawn rows has no date, so neither of its days is known.
  expect_identical(w$withdrawals, c(2L, 2L, 2L, 2L, 1L, 2L))
  expect_equal(w$first_withdrew_on,
               as.Date(c("2025-10-25", "2025-10-15", "2025-10-15", NA, "2025-10-10", "2025-10-10")))
  expect_equal(w$last_withdrew_on,
               as.Date(c("2025-10-27", "2025-10-24", "2025-10-15", NA, "2025-10-10", "2025-10-20")))
  # Every term: HR-19's late withdrawal is Spring 2026's.
  every <- withdrawal_dates(registrations_hr01)
  expect_identical(every$student_id[every$term == 202610L], "HR-19")
  expect_error(withdrawal_dates(dplyr::select(registrations_hr01, -registration_date)), "registration_date")
})

test_that("for those who withdrew from every course, their group's first hold is set against the withdrawal", {
  r <- holds_leaving_hr01$return
  timing <- function(g) {
    rows <- r$withdrew_timing[r$withdrew_timing$group == g, ]
    setNames(rows$students, as.character(rows$when))
  }
  # HR-12 before (hold 10-11, first withdrawal 10-25), HR-26 on the first day
  # of two, HR-27 after: its step, there since September, is not the hold
  # that stops registering.
  expect_identical(timing("blocking"), c(before = 1L, during = 1L, after = 1L, undated = 0L))
  # HR-30's first hold began on the last day it withdrew; the one placed
  # after that is not the one read.
  expect_identical(timing("undecided"), c(before = 0L, during = 1L, after = 0L, undated = 0L))
  expect_identical(timing("step"), c(before = 0L, during = 0L, after = 0L, undated = 1L))
  expect_identical(timing("not_blocking"), c(before = 0L, during = 0L, after = 0L, undated = 0L))
  # HR-29 has no hold: nothing to set against the withdrawal, and its
  # withdrawal is still one of the five dated.
  expect_false("none" %in% r$withdrew_timing$group)
  expect_equal(r$withdrew_dated, tibble::tibble(term = 202580L, students = 6L, dated = 5L))

  # The page's rows: students and their share of the group's dated students.
  rows <- holds_withdrew_rows(holds_leaving_hr01)
  expect_identical(as.character(rows$group), CEDAR_HOLD_GROUPS)
  expect_identical(c(rows$students, rows$returned), c(3L, 1L, 1L, 0L, 1L, 1L, 0L, 0L, 0L, 0L))
  expect_identical(rows$before, c("1 · 33.3%", "0 · 0.0%", "—", "—", "—"))
  expect_identical(rows$during, c("1 · 33.3%", "1 · 100.0%", "—", "—", "—"))
  expect_identical(rows$after, c("1 · 33.3%", "0 · 0.0%", "—", "—", "—"))
  expect_identical(rows$undated, c(0L, 0L, 1L, 0L, NA))

  # The change: the class list given lacks HR-29's withdrawn row, so it is
  # not the one the student-terms were built on.
  days <- withdrawal_dates(registrations_hr01)
  args <- list(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01,
               opt = list(level = "UG", min_band_n = 2L))
  expect_error(do.call(get_holds_return, c(args, list(withdrew_on = days[days$student_id != "HR-29", ]))),
               "no withdrawn row")
  expect_error(do.call(get_holds_return, c(args, list(withdrew_on = dplyr::select(days, student_id, term)))),
               "first_withdrew_on")
  no_timing <- holds_leaving_hr01
  no_timing$return$withdrew_timing <- NULL
  expect_error(holds_withdrew_rows(no_timing), "no withdrew_timing")
})

test_that("within GPA and credit cells, held students are read against students with no hold", {
  r <- get_holds_return(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01,
                        opt = list(level = "UG", min_band_n = 2L))
  b <- r$bands$blocking
  # Cells A (3 of 3 back against 2 of 2) and B (1 of 2 against 2 of 3);
  # HR-19's cell has no one without a hold to compare.
  expect_equal(c(b$n_focal_covered, b$n_focal_left_out), c(5L, 1L))
  expect_equal(b$bands_used, c("below 2.5 · 30 to 59", "3.0 to 3.49 · Under 30"))
  expect_equal(b$actual_pct, 80)
  expect_equal(b$expected_pct, 100 * (3 + 2 * 2 / 3) / 5)
  nb <- r$bands$not_blocking
  expect_equal(c(nb$n_focal_covered, nb$actual_pct, nb$expected_pct), c(1, 0, 200 / 3))
  # HR-17's running totals cannot be rebuilt.
  expect_equal(r$bands$n_left_out, 1L)
  expect_true(HOLDS_NO_GPA_BAND %in% as.character(r$bands$cells$gpa_band))
})

test_that("once a hold ends, how soon returning students register", {
  cl <- get_hold_clearing(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01,
                          first_registration_dates(registrations_hr01), opt = list(level = "UG"))
  n <- function(g, b) cl$timing$students[cl$timing$group == g & cl$timing$band == b]
  expect_equal(vapply(names(CEDAR_HOLD_CLEARING_BANDS), function(b) n("blocking", b), integer(1)),
               c(while_in_force = 1L, same_or_next = 1L, within_week = 0L, within_month = 1L, later = 1L,
                 no_date = 1L))
  expect_equal(n("step", "within_week"), 1L)
  expect_equal(sum(cl$timing$students[cl$timing$group == "step"]), 1L)
  bp <- cl$by_code[cl$by_code$hold_code == "BP", ]
  expect_equal(c(bp$students, bp$while_in_force), c(4L, 1L))
  expect_equal(cl$by_code$hold_code, c("BP", "AV"))
  med <- setNames(cl$from_opening$median_days, as.character(cl$from_opening$group))
  expect_equal(med[c("blocking", "undecided", "step", "none")], c(blocking = 20, undecided = 5, step = 11, none = 1))
  expect_true(is.na(med[["not_blocking"]]))
  expect_error(get_hold_clearing(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01,
                                 dplyr::select(registrations_hr01, student_id, term), opt = list(level = "UG")),
               "first_registered_on")
})

test_that("the text preview says what was counted, and that it is not a cause", {
  testthat::local_edition(3)
  p <- build_holds_leaving(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01, registrations_hr01,
                           opt = list(level = "UG", min_band_n = 2L))
  expect_snapshot(writeLines(format_holds_leaving(p)))
  expect_error(build_holds_leaving(student_terms_hr01, NULL, validate_hold_codes(hold_codes_hr01), terms_hr01, registrations_hr01),
               "has not been loaded")
})

test_that("each office's holds count a student once, under the first group they meet", {
  bo <- holds_leaving_hr01$return$by_office
  expect_identical(bo$origin_office, c("Bursar", "Student Health", "Advisement", "Bursar", NA))
  expect_identical(as.character(bo$group), c("blocking", "undecided", "step", "not_blocking", "undecided"))
  expect_identical(bo$codes, c("BP", "CV", "AV", "BA", "ZZ"))
  expect_identical(c(bo$students, bo$returned), c(6L, 2L, 1L, 1L, 1L, 5L, 2L, 1L, 0L, 1L))
  # HR-13 had BP and CV in force: under Bursar as blocking and Student Health as undecided.
  expect_identical(hold_group_each(c(TRUE, TRUE, NA, FALSE, NA), c("money", "step", "money", "money", NA),
                                   c("decided", "decided", "undecided", "decided", "not_in_file")),
                   c("blocking", "step", "undecided", "not_blocking", "undecided"))
})

test_that("each term carries its term type, and each group its trend within it", {
  r <- holds_leaving_hr01$return
  expect_identical(unique(r$by_term$term_type), "fall")
  expect_identical(holds_leaving_term_types(holds_leaving_hr01), c(`Fall to spring` = "fall"))
  tr <- holds_trend_rows(holds_leaving_hr01, "fall")
  expect_identical(as.character(tr$group), CEDAR_HOLD_GROUPS)
  expect_identical(unique(tr$direction), "too_few_terms")
  expect_identical(unique(tr$verdict), "too_few_terms")
  expect_identical(unique(tr$trend), "Too few terms to judge")
  expect_identical(nrow(holds_trend_rows(holds_leaving_hr01, "spring")), 0L)
})

test_that("a line with no trend is steady or up and down by how far its terms sit from it", {
  # The four directions compute_rate_trend() gives, each with terms 1 point and
  # 12 points from the fitted line, and a line of three terms (no scatter read).
  direction <- c("steady", "steady", "steady", "rising", "falling", "too_few_terms", NA)
  resid_sd <- c(1, 12, NA, 12, 12, NA, NA)
  expect_identical(trend_verdict(direction, resid_sd),
                   c("flat", "swinging", "steady", "rising", "falling", "too_few_terms", NA))
  # At the cut itself a line is still steady; the cut is the caller's to move.
  expect_identical(trend_verdict("steady", CEDAR_TREND_SWING_POINTS), "flat")
  expect_identical(trend_verdict("steady", 4, swing_points = 3), "swinging")
  expect_identical(holds_trend_words(c("flat", "swinging", "steady")),
                   c("Steady", "Up and down", "No clear trend"))
  expect_identical(unname(trend_legend_name("A line", c("flat", "swinging"))),
                   c("A line · steady", "A line · up and down"))
  expect_error(trend_verdict("sideways", 1), "not a compute_rate_trend\\(\\) direction")
  expect_error(trend_verdict(c("steady", "rising"), 1), "same length")
})

test_that("a term's groups as shares of its students, and as how many came back", {
  rows <- holds_term_rows(holds_leaving_hr01, "fall")
  expect_identical(unique(rows$total), 16L)
  expect_identical(unique(rows$opens), as.Date("2025-11-03"))
  expect_equal(rows$share_pct, c(37.5, 12.5, 6.25, 6.25, 37.5))
  shares <- holds_term_table(rows, "share")
  expect_identical(unname(unlist(shares[1, c("term", "opens", "blocking", "none")])),
                   c("Fall 2025", "2025-11-03", "6 · 37.5%", "6 · 37.5%"))
  back <- holds_term_table(rows, "return")
  expect_identical(c(back$blocking, back$not_blocking), c("5 of 6 · 83.3%", "0 of 1 · 0.0%"))
  expect_identical(nrow(holds_term_rows(holds_leaving_hr01, "spring")), 0L)
})

test_that("offices are listed by their students with a hold that stops registering", {
  counts <- holds_office_table(holds_leaving_hr01, "students")
  expect_identical(counts$office, c("Bursar", "Student Health", "Advisement", "No office recorded"))
  expect_identical(counts$held, c(6L, 0L, 0L, 0L))
  expect_identical(counts$codes[[1]], "BA, BP")
  expect_identical(unname(unlist(counts[1, c("blocking", "undecided", "step", "not_blocking")])),
                   c("6", "—", "—", "1"))
  back <- holds_office_table(holds_leaving_hr01, "return")
  expect_identical(c(back$blocking[[1]], back$not_blocking[[1]]), c("5 of 6 · 83.3%", "0 of 1 · 0.0%"))
})

test_that("each code in force, with its name and how many registered while it was on", {
  codes <- holds_code_rows(holds_leaving_hr01)
  expect_identical(codes$hold_code, c("BP", "CV", "AV", "BA", "ZZ"))
  expect_identical(codes$stops, c("Yes", "Not decided", "Yes", "No", "Not in the file"))
  expect_identical(codes$hold[c(1, 5)], c("Bursar, Past Due Amt", NA))
  expect_identical(codes$registered, c(4L, NA, 1L, NA, NA))
  expect_equal(codes$while_in_force_pct, c(25, NA, 0, NA, NA))
})

test_that("the comparison within cells, the clearing bands and the days from the opening", {
  f <- holds_band_finding(holds_leaving_hr01$return$bands$blocking)
  expect_identical(c(f$actual, f$expected, f$gap), c("80.0%", "86.7%", "-6.7 points"))
  # The card leads with the gap and draws the two rates it is the difference of.
  expect_identical(c(f$gap_figure, f$reading), c("\u22126.7 points", "came back less often than"))
  expect_equal(round(100 * f$meters$share, 1), c(80.0, 86.7))
  # A gap that shows as nothing is read as none, and one above as more often.
  level <- holds_leaving_hr01$return$bands$blocking
  level$actual_pct <- level$expected_pct + 0.04
  expect_identical(holds_band_finding(level)$reading, "came back as often as")
  level$actual_pct <- level$expected_pct + 2
  expect_identical(c(holds_band_finding(level)$gap_figure, holds_band_finding(level)$reading),
                   c("+2.0 points", "came back more often than"))
  # No cell with enough students with no hold: nothing is compared.
  none <- holds_leaving_hr01$return$bands$blocking
  none$n_focal_covered <- 0L
  expect_false(holds_band_finding(none)$compared)
  expect_null(holds_band_finding(none)$meters)
  blocking <- holds_clearing_parts(holds_leaving_hr01, "blocking")
  expect_identical(blocking$parts$n, c(1L, 1L, 0L, 1L, 1L))
  expect_identical(c(blocking$n_dated, blocking$n_no_date), c(4L, 1L))
  expect_identical(holds_clearing_parts(holds_leaving_hr01, "step")$parts$n, c(0L, 0L, 1L, 0L, 0L))
  delay <- holds_opening_delay_rows(holds_leaving_hr01)
  expect_identical(c(delay$students, delay$dated), c(5L, 2L, 1L, 0L, 5L, 4L, 2L, 1L, 0L, 5L))
  expect_equal(delay$median_days, c(20, 5, 11, NA, 1))
})

test_that("each GPA and credit cell gives every group's rate, how far chance could move it, and the gap", {
  b <- holds_band_rows(holds_leaving_hr01)
  expect_identical(b$cell, c("GPA below 2.5 \u00b7 30 to 59 credits", "GPA 3.0 to 3.49 \u00b7 under 30 credits",
                             "No GPA yet \u00b7 under 30 credits"))
  expect_identical(attr(b, "min_n"), 2L)
  # The first cell: 2 of 3 with no hold came back and 1 of 2 with a hold that
  # stops registering. Its one student with other holds is under the floor
  # of 2: counted, with no rate and no gap.
  expect_identical(c(b$none_n[1], b$blocking_n[1], b$not_blocking_n[1]), c(3L, 2L, 1L))
  expect_equal(c(b$none_pct[1], b$blocking_pct[1], b$blocking_gap[1]), c(200 / 3, 50, 50 - 200 / 3))
  expect_true(is.na(b$not_blocking_pct[1]) && is.na(b$not_blocking_gap[1]))
  # The second: 2 of 2 and 3 of 3. A group with no student there is a count
  # of 0, not a missing value.
  expect_equal(c(b$blocking_gap[2], b$not_blocking_n[2]), c(0, 0))
  # HR-19's cell holds one held student and nobody without a hold: listed,
  # and nothing to draw.
  expect_identical(b$drawn, c(TRUE, TRUE, FALSE))
  expect_identical(c(b$none_n[3], b$blocking_n[3]), c(0L, 1L))
  # The range is chance's at that count, checked against R's own score interval.
  score <- function(x, n) 100 * as.numeric(suppressWarnings(stats::prop.test(x, n, correct = FALSE))$conf.int)
  expect_equal(c(b$blocking_lo[1], b$blocking_hi[1]), score(1, 2))
  expect_equal(c(b$blocking_lo[2], b$blocking_hi[2]), score(3, 3))
  expect_equal(c(b$none_lo[1], b$none_hi[1]), score(2, 3))
  # The groups the comparison does not read have no column.
  expect_false(any(grepl("undecided|step", names(b))))

  # The change: a floor of 3 students. Each group keeps a rate only where it
  # has three, and no cell has both rates, so no gap is left.
  strict <- holds_leaving_hr01
  strict$return$bands$blocking$min_band_n <- 3L
  s <- holds_band_rows(strict)
  expect_equal(s$none_pct, c(200 / 3, NA, NA))
  expect_equal(s$blocking_pct, c(NA, 100, NA))
  expect_true(all(is.na(s$blocking_gap)))
  expect_identical(s$none_n, b$none_n)

  expect_identical(rate_chance_range(0L, 0L), list(lo = NA_real_, hi = NA_real_))
  expect_error(rate_chance_range(3L, 2L), "between 0 and the students counted")
  expect_error(rate_chance_range(1:2, 1L), "one count of events for each")
})

test_that("the charts draw one series per group present, in its colour", {
  rows <- holds_term_rows(holds_leaving_hr01, "fall")
  opening <- plotly::plotly_build(plot_holds_opening(rows))$x$data
  expect_identical(vapply(opening, `[[`, character(1), "name"), unname(CEDAR_HOLD_GROUP_SHORT))
  expect_identical(vapply(opening, function(d) d$marker$color, character(1)), unname(HOLDS_GROUP_COLORS))
  # not_blocking's one student did not come back: drawn at 0, never dropped.
  trend <- holds_trend_rows(holds_leaving_hr01, "fall")
  back <- plotly::plotly_build(plot_holds_return(rows, trend))$x$data
  expect_identical(length(back), 5L)
  # Each line's legend name carries its verdict (one term each on the fixture).
  expect_identical(vapply(back, `[[`, character(1), "name"),
                   unname(trend_legend_name(unname(CEDAR_HOLD_GROUP_SHORT),
                                            rep("too_few_terms", length(CEDAR_HOLD_GROUP_SHORT)))))
  expect_error(plot_holds_return(rows, trend[c("group", "trend")]), "trend lacks verdict")
  # Band by band: the joining line, then a mark for no hold and one for a
  # hold that stops registering. One gap a joined row, under the column's
  # heading. The change: a floor of 1 student, so the one student with other
  # holds has a rate; that group is in the table and is still not drawn.
  loose <- holds_leaving_hr01
  loose$return$bands$blocking$min_band_n <- 1L
  cells <- holds_band_rows(loose)
  expect_equal(cells$not_blocking_pct[1], 0)
  expect_identical(cells$drawn, c(TRUE, TRUE, TRUE))
  bands <- plotly::plotly_build(plot_holds_bands(cells))$x
  expect_identical(vapply(bands$data, function(d) d$mode, character(1)), c("lines", "markers", "markers"))
  expect_identical(vapply(bands$data[-1], `[[`, character(1), "name"),
                   unname(CEDAR_HOLD_GROUP_SHORT[c("none", "blocking")]))
  expect_identical(vapply(bands$layout$annotations, `[[`, character(1), "text"),
                   c("Gap, points", "\u221216.7", "+0.0"))
  expect_error(plot_holds_bands(cells[setdiff(names(cells), "blocking_lo")]), "rows lack blocking_lo")
})

test_that("terms not read are listed together under the reason they share", {
  testthat::local_edition(3)
  not_read <- holds_leaving_hr01$return$population$terms_not_read
  # As the fixture has them, Fall 2024 and Spring 2026 each have a reason of
  # their own. The change: Fall 2019 is not read either, for Fall 2024's
  # reason. The two are listed together, oldest first, the reason given once.
  shared <- dplyr::add_row(not_read, term = 201980L, reason = "no_opening")
  expect_identical(lengths(strsplit(holds_terms_not_read_text(not_read), "; ", fixed = TRUE)), 2L)
  expect_identical(lengths(strsplit(holds_terms_not_read_text(shared), "; ", fixed = TRUE)), 2L)
  expect_snapshot({
    cat(holds_terms_not_read_text(not_read), "\n")
    cat(holds_terms_not_read_text(shared), "\n")
  })
  # Every reason a student-term is left out for has its words for a term.
  expect_identical(names(CEDAR_HOLDS_TERM_NOT_READ), names(CEDAR_HOLDS_LEFT_OUT))
  expect_error(holds_terms_not_read_text(dplyr::mutate(not_read, reason = "other")), "no words for reason")
})

test_that("the two tabs' words: the scope and the comparison's arithmetic", {
  testthat::local_edition(3)
  expect_snapshot({
    print(describe_holds_leaving_scope(holds_leaving_hr01))
    cat(holds_band_finding(holds_leaving_hr01$return$bands$blocking)$arithmetic, "\n")
    cat(holds_band_finding(holds_leaving_hr01$return$bands$not_blocking)$arithmetic, "\n")
  })
})
