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
  expect_equal(day("HR-01"), as.Date("2026-01-27"))
  # HR-04's earlier early drop is not a registration; HR-19 has only a late one.
  expect_equal(day("HR-04"), as.Date("2025-11-03"))
  expect_length(day("HR-19"), 0L)
  expect_setequal(unique(f$term), 202610L)
  expect_false("first_class_on" %in% names(f))
  expect_error(first_registration_dates(dplyr::select(registrations_hr01, -registration_date)),
               "registration_date")
})

test_that("a student's first class is the earliest start among the sections they registered in", {
  f <- first_registration_dates(registrations_hr01, terms = 202610L, section_starts = section_starts_hr01)
  class_day <- function(id) f$first_class_on[f$student_id == id]
  # S1 is listed twice, a week apart: it begins on the earlier day.
  expect_equal(class_day("HR-24"), as.Date("2026-01-19"))
  # HR-17 is in a second-half section only; HR-14's section has no start date.
  expect_equal(class_day("HR-17"), as.Date("2026-03-16"))
  expect_true(is.na(class_day("HR-14")))
  # The registration days are the ones read without the sections.
  expect_identical(f[c("student_id", "term", "first_registered_on")],
                   first_registration_dates(registrations_hr01, terms = 202610L))
  expect_error(first_registration_dates(registrations_hr01, section_starts = section_starts_hr01["term"]),
               "term, crn and start_date")
  expect_error(first_registration_dates(dplyr::select(registrations_hr01, -crn), section_starts = section_starts_hr01),
               "crn")
})

test_that("a first registration is read against the opening day and the student's first class", {
  band <- function(registered, first_class = "2026-01-19") {
    as.character(registration_timing_band(as.Date(registered), as.Date("2025-11-03"), as.Date(first_class)))
  }
  # Priority registration, the opening day and the seventh day after it.
  expect_identical(band(c("2025-10-27", "2025-11-03", "2025-11-10")), rep("first_week", 3))
  expect_identical(band(c("2025-11-11", "2025-12-19")), rep("before_month", 2))
  # Thirty days before the first class, and the day before it.
  expect_identical(band(c("2025-12-20", "2026-01-18")), rep("last_month", 2))
  expect_identical(band(c("2026-01-19", "2026-02-20")), rep("after_start", 2))
  # The same late day, for a class that begins in March.
  expect_identical(band("2026-02-20", "2026-03-16"), "last_month")
  expect_identical(band(c(NA, "2025-11-04"), c("2026-01-19", NA)), rep("no_date", 2))
  expect_identical(levels(registration_timing_band(as.Date("2025-11-03"), as.Date("2025-11-03"), as.Date("2026-01-19"))),
                   names(CEDAR_REGISTRATION_TIMING))
  expect_error(registration_timing_band(as.Date("2025-11-03"), as.Date(NA), as.Date("2026-01-19")), "no opening day")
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
                                  degrees_hr01, list(level = "UG", data_edges = hr01_edges))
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
               c(degree = 1L, finished = 0L, not_observable = 1L, no_opening = 1L, not_pulled = 1L))
  # HR-09 was awarded a degree that term; no one here finished between terms.
  # Fall 2024's next term has no opening day, and Spring 2026's pull came
  # before its next term opened: neither term is read. Fall 2025 is read, so
  # its students left out one by one leave no term behind.
  expect_equal(p$terms_not_read, tibble::tibble(term = c(202480L, 202610L), reason = c("no_opening", "not_pulled")))
  expect_equal(p$opens$next_term, 202610L)
  expect_equal(p$opens$opens, as.Date("2025-11-03"))
  expect_error(holds_next_term_population(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01,
                                          degrees_hr01),
               "opt\\$level")
  expect_error(holds_next_term_population(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01),
                                          dplyr::select(terms_hr01, -registration_opens), degrees_hr01,
                                          list(level = "UG", data_edges = hr01_edges)),
               "registration_opens")
})

test_that("a college's students are read alone, every count and reason left out among them", {
  codes <- validate_hold_codes(hold_codes_hr01)
  p <- holds_next_term_population(student_terms_hr01, cedar_holds_hr01, codes, terms_hr01, degrees_hr01,
                                  list(level = "UG", college = "EN", data_edges = hr01_edges))
  group <- setNames(as.character(p$rows$group), p$rows$student_id)
  expect_setequal(names(group), c("HR-04", "HR-07", "HR-12", "HR-13", "HR-15", "HR-16"))
  expect_equal(unname(group[c("HR-13", "HR-15", "HR-16")]), rep("blocking", 3))
  expect_equal(p$rows$student_id[p$rows$withdrew_all], "HR-12")
  expect_equal(setNames(p$left_out$n, p$left_out$reason),
               c(degree = 1L, finished = 0L, not_observable = 0L, no_opening = 0L, not_pulled = 0L))
  # No EN student is in Fall 2024 or Spring 2026: a term none of the
  # college's students is in is not a term not read.
  expect_equal(nrow(p$terms_not_read), 0L)
  # Both colleges together are every student.
  both <- holds_next_term_population(student_terms_hr01, cedar_holds_hr01, codes, terms_hr01, degrees_hr01,
                                     list(level = "UG", college = c("AS", "EN"), data_edges = hr01_edges))
  every <- holds_next_term_population(student_terms_hr01, cedar_holds_hr01, codes, terms_hr01, degrees_hr01,
                                      list(level = "UG", data_edges = hr01_edges))
  expect_equal(both$rows, every$rows)
  expect_error(holds_next_term_population(dplyr::select(student_terms_hr01, -primary_college_code), cedar_holds_hr01,
                                          codes, terms_hr01, degrees_hr01,
                                          list(level = "UG", college = "EN", data_edges = hr01_edges)),
               "primary_college_code")
  # The payload reads the college's students throughout, and says which.
  en <- build_holds_leaving(student_terms_hr01, cedar_holds_hr01, codes, terms_hr01, degrees_hr01, registrations_hr01,
                            sections = section_starts_hr01, attempts = attempts_hr01,
                            opt = list(level = "UG", college = "EN", min_band_n = 2L, min_n = 2L, data_edges = hr01_edges))
  expect_equal(en$college, "EN")
  expect_null(holds_leaving_hr01$college)
  o <- en$return$overall
  expect_equal(o$students, c(3L, 0L, 0L, 0L, 2L))
  expect_equal(o$returned, c(3L, 0L, 0L, 0L, 2L))
  expect_equal(c(en$return$population$n_counted, en$return$population$n_withdrew_all), c(5L, 1L))
  # The scope bar names the college first, and needs its name.
  names <- college_code_names(test_dims)
  facts <- describe_holds_leaving_scope(en, names)
  expect_equal(names(facts)[[1]], "Their major's college")
  expect_equal(unname(facts[[1]]), unname(names[["EN"]]))
  expect_error(describe_holds_leaving_scope(en), "must name each college")
  expect_equal(describe_holds_leaving_scope(holds_leaving_hr01, names), describe_holds_leaving_scope(holds_leaving_hr01))
})

test_that("a spring student who finished a degree in the summer is left out, never counted as leaving", {
  # HR-08 (no hold, did not come back) made a Spring 2025 student whose
  # degree came in Summer 2025, with a pull of Spring 2025's holds dated
  # after Fall 2025's registration opened, so Spring 2025 can be read.
  st <- dplyr::mutate(student_terms_hr01,
                      term = dplyr::if_else(student_id == "HR-08", 202510L, term),
                      next_regular_term = dplyr::if_else(student_id == "HR-08", 202580L, next_regular_term))
  holds <- cedar_holds_hr01
  attr(holds, "pulls") <- dplyr::add_row(attr(cedar_holds_hr01, "pulls"), pull_term = 202510L,
                                         as_of_date = as.Date("2025-05-01"), students = 0L, rows = 0L)
  codes <- validate_hold_codes(hold_codes_hr01)
  pop <- function(degrees, edges = hr01_edges) {
    holds_next_term_population(st, holds, codes, terms_hr01, degrees, list(level = "UG", data_edges = edges))
  }
  # Without the summer degree HR-08 is read in Spring 2025 as not coming back.
  before <- pop(degrees_hr01)
  expect_equal(before$rows$returned[before$rows$student_id == "HR-08"], FALSE)
  expect_true(202510L %in% before$opens$term)
  summer <- dplyr::add_row(degrees_hr01, student_id = "HR-08", term = 202560L, graduation_status = "Awarded")
  after <- pop(summer)
  expect_false("HR-08" %in% after$rows$student_id)
  expect_equal(after$left_out$n[after$left_out$reason == "finished"], 1L)
  # Spring 2025 had no one else: it is a term not read, and says why.
  expect_equal(after$terms_not_read$reason[after$terms_not_read$term == 202510L], "finished")
  # Past the degree edge an application stands in for the degree.
  applied <- dplyr::add_row(degrees_hr01, student_id = "HR-08", term = 202560L, graduation_status = "Pending")
  expect_false("HR-08" %in% pop(applied, utils::modifyList(hr01_edges, list(last_degree = 202510L)))$rows$student_id)
  expect_error(pop(degrees_hr01, hr01_edges[c("last_enrolled", "last_enrolled_complete", "last_graded")]),
               "did not leave")
  expect_error(pop(NULL), "did not leave")
})

test_that("the return rates of each group, apart from those who withdrew from everything", {
  r <- get_holds_return(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01, degrees_hr01,
                        opt = list(level = "UG", min_band_n = 2L, data_edges = hr01_edges))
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
  args <- list(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01, degrees_hr01,
               opt = list(level = "UG", min_band_n = 2L, data_edges = hr01_edges))
  expect_error(do.call(get_holds_return, c(args, list(withdrew_on = days[days$student_id != "HR-29", ]))),
               "no withdrawn row")
  expect_error(do.call(get_holds_return, c(args, list(withdrew_on = dplyr::select(days, student_id, term)))),
               "first_withdrew_on")
  no_timing <- holds_leaving_hr01
  no_timing$return$withdrew_timing <- NULL
  expect_error(holds_withdrew_rows(no_timing), "no withdrew_timing")
})

test_that("within GPA and credit cells, held students are read against students with no hold", {
  r <- get_holds_return(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01, degrees_hr01,
                        opt = list(level = "UG", min_band_n = 2L, data_edges = hr01_edges))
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

test_that("when returning students first registered, when the hold ended, and how soon after it they registered", {
  registered_on <- first_registration_dates(registrations_hr01, section_starts = section_starts_hr01)
  cl <- get_hold_clearing(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01, degrees_hr01,
                          registered_on, opt = list(level = "UG", data_edges = hr01_edges))
  timing_bands <- names(CEDAR_REGISTRATION_TIMING)
  registered <- function(g) {
    setNames(cl$registered$students[cl$registered$group == g], as.character(cl$registered$timing[cl$registered$group == g]))
  }
  expect_identical(as.character(cl$registered$timing[cl$registered$group == "none"]), timing_bands)
  expect_equal(registered("blocking"), c(first_week = 1L, before_month = 1L, last_month = 1L, after_start = 1L, no_date = 1L))
  # HR-24 registered the day after its first class; HR-17 a month into the
  # term, for a class that had not begun.
  expect_equal(registered("none"), c(first_week = 3L, before_month = 0L, last_month = 1L, after_start = 1L, no_date = 0L))
  # HR-14's section has no start date: no first class to read it against.
  expect_equal(registered("undecided"), c(first_week = 1L, before_month = 0L, last_month = 0L, after_start = 0L, no_date = 1L))
  expect_equal(registered("step"), c(first_week = 0L, before_month = 1L, last_month = 0L, after_start = 0L, no_date = 0L))
  expect_equal(sum(registered("not_blocking")), 0L)

  ended <- function(g) setNames(cl$ended$students[cl$ended$group == g], as.character(cl$ended$ended[cl$ended$group == g]))
  expect_equal(ended("blocking"), c(first_week = 2L, before_month = 1L, last_month = 0L, first_weeks = 1L, later = 0L,
                                    still_on = 0L))
  expect_equal(ended("step"), c(first_week = 1L, before_month = 0L, last_month = 0L, first_weeks = 0L, later = 0L,
                                still_on = 0L))

  n <- function(g, b) sum(cl$timing$students[cl$timing$group == g & cl$timing$band == b])
  expect_equal(vapply(names(CEDAR_HOLD_CLEARING_BANDS), function(b) n("blocking", b), integer(1)),
               c(while_in_force = 1L, same_or_next = 1L, within_week = 0L, within_month = 1L, later = 1L,
                 no_date = 1L))
  expect_equal(n("step", "within_week"), 1L)
  expect_equal(sum(cl$timing$students[cl$timing$group == "step"]), 1L)
  # Registering against the hold's end, within each band of when they
  # registered: HR-01 late the day after it ended, HR-15 late 47 days after.
  cell <- function(r, b) cl$timing$students[cl$timing$group == "blocking" & cl$timing$registered == r & cl$timing$band == b]
  expect_equal(c(cell("after_start", "same_or_next"), cell("last_month", "later"), cell("before_month", "within_month"),
                 cell("first_week", "while_in_force"), cell("no_date", "no_date")), rep(1L, 5))
  expect_equal(nrow(cl$timing), 2L * length(timing_bands) * length(CEDAR_HOLD_CLEARING_BANDS))

  bp <- cl$by_code[cl$by_code$hold_code == "BP", ]
  expect_equal(c(bp$students, bp$while_in_force), c(4L, 1L))
  expect_equal(cl$by_code$hold_code, c("BP", "AV"))
  med <- setNames(cl$from_opening$median_days, as.character(cl$from_opening$group))
  expect_equal(med[c("blocking", "undecided", "step", "none")], c(blocking = 34.5, undecided = 5, step = 11, none = 2))
  expect_true(is.na(med[["not_blocking"]]))
  expect_error(get_hold_clearing(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01, degrees_hr01,
                                 first_registration_dates(registrations_hr01), opt = list(level = "UG", data_edges = hr01_edges)),
               "first_class_on")
})

test_that("the term's D, F and W share by when students registered and their hold", {
  registered_on <- first_registration_dates(registrations_hr01, section_starts = section_starts_hr01)
  late <- function(opt) {
    get_late_registration_outcomes(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01), terms_hr01, degrees_hr01,
                                   registered_on, attempts_hr01, opt = c(list(level = "UG"), opt))
  }
  r <- late(list(data_edges = hr01_edges, min_n = 1L))
  expect_equal(c(r$n_students, r$n_not_graded, r$n_no_gpa, r$edge, r$terms), c(11L, 0L, 1L, 202610L, 202610L))
  at <- function(rates, gpa, g, t) rates[rates$gpa_band == gpa & rates$group == g & rates$timing == t, ]
  cell <- function(gpa, g, t) {
    x <- at(r$rates, gpa, g, t)
    c(x$students, x$attempts, x$n_dfw)
  }
  # HR-04's Fall 2025 F is another term's; HR-23's late drop is a W.
  expect_equal(cell("all", "none", "first_week"), c(3L, 6L, 2L))
  expect_equal(at(r$rates, "all", "none", "first_week")$dfw_pct, 100 * 2 / 6)
  expect_equal(at(r$rates, "all", "none", "first_week")$gpa_mean, 8 / 3)
  expect_equal(cell("3.0 to 3.49", "none", "first_week"), c(2L, 4L, 1L))
  expect_equal(cell("below 2.5", "none", "first_week"), c(1L, 2L, 1L))
  expect_equal(cell("all", "none", "after_start"), c(1L, 2L, 2L))
  # HR-17 has no GPA to place: read with every student, in no band.
  expect_equal(cell("all", "none", "last_month"), c(1L, 1L, 0L))
  expect_true(is.na(at(r$rates, "all", "none", "last_month")$gpa_mean))
  expect_equal(sum(r$rates$students[r$rates$gpa_band != "all" & r$rates$group == "none" & r$rates$timing == "last_month"]), 0L)
  # HR-01's early drop is no attempt; HR-13's C- is not a pass.
  expect_equal(cell("all", "blocking", "after_start"), c(1L, 1L, 1L))
  expect_equal(cell("all", "blocking", "first_week"), c(1L, 2L, 1L))
  expect_equal(cell("all", "blocking", "last_month"), c(1L, 2L, 2L))
  expect_equal(cell("all", "blocking", "before_month"), c(1L, 2L, 0L))
  # HR-14 has a grade and no first class: not read.
  expect_equal(cell("all", "undecided", "first_week"), c(1L, 1L, 0L))
  expect_equal(sum(r$rates$students[r$rates$gpa_band == "all"]), 11L)
  expect_equal(sum(r$rates$students[r$rates$gpa_band != "all"]), 10L)
  expect_identical(levels(r$rates$timing), setdiff(names(CEDAR_REGISTRATION_TIMING), "no_date"))
  expect_equal(nrow(r$rates), (1L + length(CEDAR_ENTERING_GPA_BANDS)) * length(CEDAR_HOLD_GROUPS) * 4L)

  # A rate needs min_n students in the cell; the counts stay.
  guarded <- holds_leaving_hr01$late
  expect_equal(guarded$min_n, 2L)
  expect_equal(at(guarded$rates, "all", "none", "first_week")$dfw_pct, 100 * 2 / 6)
  expect_true(is.na(at(guarded$rates, "all", "none", "after_start")$dfw_pct))
  expect_equal(at(guarded$rates, "all", "none", "after_start")$n_dfw, 2L)
  expect_equal(sum(!is.na(guarded$rates$dfw_pct)), 2L)

  # Spring 2026 not yet graded: nobody is read, and the page says how many.
  waiting <- late(list(data_edges = utils::modifyList(hr01_edges, list(last_graded = 202580L))))
  expect_equal(c(waiting$n_students, waiting$n_not_graded, sum(waiting$rates$students)), c(0L, 11L, 0L))
  expect_true(all(is.na(waiting$rates$dfw_pct)))
  expect_error(late(list()), "data_edges")
  expect_error(get_late_registration_outcomes(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01),
                                              terms_hr01, degrees_hr01, registered_on, attempts_hr01["student_id"],
                                              opt = list(level = "UG", data_edges = hr01_edges)), "outcome_category")
})

test_that("HR02: within each term's cells, held students are read against that term's students with no hold", {
  b <- holds_leaving_hr02$return$bands$by_term
  expect_identical(names(b), c("term", "group", "students", "left_out", "returned", "return_pct", "expected_pct", "se",
                               "gap", "term_type"))
  blocking <- b[b$group == "blocking", ]
  expect_equal(blocking$term, c(202510L, 202580L))
  expect_identical(blocking$term_type, c("spring", "fall"))
  # Spring 2025: 1 of 2 back against the 2 of 3 of that spring's students with
  # no hold. Fall 2025 is HR01's: 4 of 5 against 86.7%, HR-19 in a cell with
  # no one to compare.
  expect_equal(blocking$students, c(2L, 5L))
  expect_equal(blocking$returned, c(1L, 4L))
  expect_equal(blocking$left_out, c(0L, 1L))
  expect_equal(blocking$return_pct, c(50, 80))
  expect_equal(blocking$expected_pct, c(200 / 3, 100 * (3 + 2 * 2 / 3) / 5))
  expect_equal(blocking$gap, blocking$return_pct - blocking$expected_pct)
  # No student in the spring had only holds that stop nothing: no rate, never a zero.
  other <- b[b$group == "not_blocking", ]
  expect_equal(other$students, c(0L, 1L))
  expect_true(is.na(other$return_pct[[1]]) && is.na(other$gap[[1]]))
  # Every term together mixes the two terms' students in a cell: 5 of 7
  # against 76.2%, which is neither term's.
  pooled <- holds_leaving_hr02$return$bands$blocking
  expect_equal(c(pooled$n_focal_covered, pooled$n_focal_events), c(7L, 5L))
  expect_equal(pooled$expected_pct, 100 * (5 * 0.8 + 2 * 2 / 3) / 7)
})

test_that("HR02: how many of each group's returning students registered late, term by term", {
  r <- holds_leaving_hr02$clearing$registered_by_term
  expect_equal(nrow(r), 2L * length(CEDAR_HOLD_GROUPS))
  of <- function(term, g) unlist(r[r$term == term & r$group == g, c("dated", "late")], use.names = FALSE)
  # Spring 2025: HS-01 in the last 30 days; of HS-03 and HS-05, HS-05 after her first class began.
  expect_equal(of(202510L, "blocking"), c(1L, 1L))
  expect_equal(of(202510L, "none"), c(2L, 1L))
  expect_equal(of(202510L, "step"), c(1L, 0L))
  # Fall 2025, HR01's: HR-15 and HR-01 of the four dated; HR-17 and HR-24 of the five with no hold.
  expect_equal(of(202580L, "blocking"), c(4L, 2L))
  expect_equal(of(202580L, "none"), c(5L, 2L))
  expect_identical(r$term_type[r$term == 202510L][[1]], "spring")
  # A group with no dated student that term has no rate.
  expect_true(is.na(r$late_pct[r$term == 202510L & r$group == "undecided"]))
  # The terms together are the page's pooled parts.
  both <- holds_registered_parts(holds_leaving_hr02, "blocking")
  expect_equal(c(both$n_dated, both$n_late), c(5L, 3L))
})

test_that("HR02: At a Glance's lines, their gaps and their trends, a term type at a time", {
  g <- holds_leaving_hr02$glance
  line <- function(topic, l, term) {
    unlist(g$lines[g$lines$topic == topic & g$lines$line == l & g$lines$term == term, c("k", "n")], use.names = FALSE)
  }
  expect_identical(unique(g$lines$topic), HOLDS_GLANCE_TOPICS)
  expect_equal(line("held", "blocking", 202510L), c(2L, 6L))
  expect_equal(line("held", "blocking", 202580L), c(6L, 16L))
  expect_equal(line("held", "step", 202580L), c(1L, 16L))
  expect_equal(line("late", "blocking", 202580L), c(2L, 4L))
  expect_equal(line("late", "none", 202510L), c(1L, 2L))
  expect_equal(line("back", "blocking", 202510L), c(1L, 2L))
  # The students-alike line is a weighted rate: no count, and the line the first is set against.
  alike <- g$lines[g$lines$topic == "back" & g$lines$line == "alike", ]
  expect_true(all(alike$reference) && all(is.na(alike$k)) && all(is.na(alike$n)))
  expect_equal(alike$pct[order(alike$term)], c(200 / 3, 100 * (3 + 2 * 2 / 3) / 5))
  expect_identical(unique(g$lines$line[g$lines$reference]), c("none", "alike"))
  gap <- function(topic) g$gaps$gap[g$gaps$topic == topic][order(g$gaps$term[g$gaps$topic == topic])]
  expect_equal(gap("late"), c(50, 10))
  expect_equal(gap("back"), c(50 - 200 / 3, 80 - 100 * (3 + 2 * 2 / 3) / 5))
  expect_identical(names(g$gaps), c("topic", "term_type", "term", "pct", "reference_pct", "gap", "chance", "beyond"))
  # How far chance alone could move each gap: Registering Late's from the two
  # lines' counts; Coming Back's from the gap's own error among students alike.
  late <- g$lines[g$lines$topic == "late", ]
  late <- late[order(late$term), ]
  held_late <- late[late$line == "blocking", ]
  none_late <- late[late$line == "none", ]
  late_gaps <- g$gaps[g$gaps$topic == "late", ]
  late_gaps <- late_gaps[order(late_gaps$term), ]
  expect_equal(late_gaps$chance, rate_gap_chance(held_late$k, held_late$n, none_late$k, none_late$n)$chance)
  expect_identical(g$gaps$beyond, abs(g$gaps$gap) > g$gaps$chance)
  # A trend for every line that counts students, within its term type: none
  # for the students-alike line, a weighted rate, and none for a gap, which
  # the page words no trend for.
  expect_equal(nrow(g$trend), 12L)
  expect_false(any(c("alike", "gap") %in% g$trend$line))
  expect_identical(unique(g$trend$verdict), "too_few_terms")
})

test_that("HR02: a topic's row as the page draws it: its lines, its figures, its gap, its scale and its terms", {
  testthat::local_edition(3)
  rows <- prepare_holds_glance_plot_data(holds_leaving_hr02, "back", "fall")
  expect_identical(as.character(rows$line), unname(HOLDS_GLANCE_LINES$back))
  expect_identical(rows$everyone, c(FALSE, TRUE))
  expect_identical(rows$direction, c("too_few_terms", NA))
  expect_s3_class(plot_rate_lines(rows, "Came back"), "plotly")
  # One figure a row. Where no line is set against another it is the first
  # line's latest term, keyed to that line: Fall 2025, 6 of 16 held by a hold
  # that stops registering (the step line's 1 of 16 is in the chart, not a figure).
  held <- holds_glance_takeaway(holds_leaving_hr02, "held", "fall")
  expect_equal(c(held$term, held$value), c(202580, 100 * 6 / 16))
  expect_null(held$unit)
  expect_equal(held$parts$series, 1L)
  expect_null(holds_glance_takeaway(holds_leaving_hr01, "held", "spring"))
  # Where a line is set against another, the figure is the gap, and its parts
  # are the two rates: the first line's, keyed to its colour, then the dotted
  # line's it is set against.
  gap <- holds_glance_takeaway(holds_leaving_hr02, "back", "fall")
  expect_equal(c(gap$term, gap$value), c(202580, 80 - 100 * (3 + 2 * 2 / 3) / 5))
  expect_identical(gap$parts$label, unname(HOLDS_GLANCE_LINES$back))
  expect_identical(gap$parts$series, c(1L, NA_integer_))
  late <- holds_glance_takeaway(holds_leaving_hr02, "late", "fall")
  expect_identical(late$parts$label, unname(HOLDS_GLANCE_LINES$late)[c(1L, 3L)])
  # The figure is the latest term's. HR02 has one fall, so an earlier fall's
  # gap is put before it here: the figure stays Fall 2025's.
  earlier <- holds_leaving_hr02
  first_fall <- earlier$glance$gaps[earlier$glance$gaps$topic == "late" & earlier$glance$gaps$term_type == "fall", ]
  first_fall$term <- 202480L
  first_fall$gap <- first_fall$gap + 30
  earlier$glance$gaps <- rbind(first_fall, earlier$glance$gaps)
  expect_equal(holds_glance_takeaway(earlier, "late", "fall")[c("term", "value")], late[c("term", "value")])
  expect_null(holds_glance_takeaway(holds_leaving_hr01, "back", "spring"))
  expect_error(holds_glance_takeaway(holds_leaving_hr02, "office", "fall"), "not a topic")
  expect_error(prepare_holds_glance_plot_data(holds_leaving_hr02, "office", "fall"), "not a topic")
  # One scale for both term types: the spring's 100% sets Registering Late's.
  expect_equal(holds_glance_range(holds_leaving_hr02, "late"), c(0, 100))
  expect_equal(holds_glance_range(holds_leaving_hr02, "held"), c(0, 37.5 * 1.1))
  shown <- holds_glance_table(holds_leaving_hr02, "late", "fall")
  expect_identical(names(shown), c("term", "blocking", "step", "none", "gap"))
  expect_identical(names(holds_glance_table(holds_leaving_hr02, "held", "spring")), c("term", "blocking", "step"))
  expect_snapshot({
    str(held[c("figure", "reading")])
    as.data.frame(held$parts)
    str(gap[c("figure", "unit", "reading")])
    as.data.frame(gap$parts)
    str(holds_glance_takeaway(holds_leaving_hr02, "late", "spring")[c("figure", "unit", "reading")])
    print(shown)
    print(holds_glance_table(holds_leaving_hr02, "back", "spring"))
  })
})

test_that("the text preview says what was counted, and that it is not a cause", {
  testthat::local_edition(3)
  expect_snapshot(writeLines(format_holds_leaving(holds_leaving_hr01)))
  expect_error(build_holds_leaving(student_terms_hr01, NULL, validate_hold_codes(hold_codes_hr01), terms_hr01, degrees_hr01, registrations_hr01,
                                   sections = section_starts_hr01, attempts = attempts_hr01),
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

test_that("offices are listed by their students with a hold that stops registering, and who came back", {
  offices <- holds_office_table(holds_leaving_hr01)
  expect_identical(offices$office, c("Bursar", "Student Health", "Advisement", "No office recorded"))
  expect_identical(offices$held, c(6L, 0L, 0L, 0L))
  expect_identical(offices$codes[[1]], "BA, BP")
  # One cell gives a group's students and how many came back.
  expect_identical(unname(unlist(offices[1, c("blocking", "undecided", "step", "not_blocking")])),
                   c("5 of 6 · 83.3%", "—", "—", "0 of 1 · 0.0%"))
  expect_identical(offices$undecided[[4]], "1 of 1 · 100.0%")
})

test_that("every student who could come back: the groups by their rate, highest first", {
  m <- holds_overall_meters(holds_leaving_hr01)
  # 2 of 2 and 1 of 1 tie at 100%, 5 of 6 twice at 83.3%: a tie keeps the
  # groups' own order.
  expect_identical(m$label, unname(CEDAR_HOLD_GROUP_LABELS[c("undecided", "step", "blocking", "none", "not_blocking")]))
  expect_equal(m$share, c(1, 1, 5 / 6, 5 / 6, 0))
  expect_identical(m$text[[5]], "0 of 1 came back · 0.0%")
})

test_that("each code in force, with its name and how many registered while it was on", {
  codes <- holds_code_rows(holds_leaving_hr01)
  expect_identical(codes$hold_code, c("BP", "CV", "AV", "BA", "ZZ"))
  expect_identical(codes$stops, c("Yes", "Not decided", "Yes", "No", "Not in the file"))
  expect_identical(codes$hold[c(1, 5)], c("Bursar, Past Due Amt", NA))
  expect_identical(codes$registered, c(4L, NA, 1L, NA, NA))
  expect_equal(codes$while_in_force_pct, c(25, NA, 0, NA, NA))
})

test_that("the comparison within cells", {
  f <- holds_band_finding(holds_leaving_hr01$return$bands$blocking)
  expect_identical(c(f$actual, f$expected, f$gap), c("80.0%", "86.7%", "-6.7 points"))
  # The card leads with the gap and draws the two rates it is the difference of.
  expect_identical(c(f$gap_figure, f$reading), c("\u22126.7 \u00b1 35.7 points", "came back less often than"))
  expect_equal(round(100 * f$meters$share, 1), c(80.0, 86.7))
  # Under the gap, how far chance alone could move it: two of its standard
  # errors over the cells compared.
  band <- holds_leaving_hr01$return$bands$blocking
  expect_true(band$se > 0)
  expect_identical(f$gap_figure, fmt_points(band$actual_pct - band$expected_pct, chance = 2 * band$se))
  # A gap that shows as nothing is read as none, and one above as more often.
  level <- holds_leaving_hr01$return$bands$blocking
  level$actual_pct <- level$expected_pct + 0.04
  expect_identical(holds_band_finding(level)$reading, "came back as often as")
  level$actual_pct <- level$expected_pct + 2
  expect_identical(c(holds_band_finding(level)$gap_figure, holds_band_finding(level)$reading),
                   c("+2.0 \u00b1 35.7 points", "came back more often than"))
  # No cell with enough students with no hold: nothing is compared.
  none <- holds_leaving_hr01$return$bands$blocking
  none$n_focal_covered <- 0L
  expect_false(holds_band_finding(none)$compared)
  expect_null(holds_band_finding(none)$meters)
  expect_true(is.na(holds_band_finding(none)$gap_figure))
})

test_that("the registration figures: when each group registered, when the hold ended, and the two together", {
  blocking <- holds_registered_parts(holds_leaving_hr01, "blocking")
  expect_identical(blocking$parts$n, c(1L, 1L, 1L, 1L))
  expect_identical(blocking$parts$label, unname(CEDAR_REGISTRATION_TIMING[1:4]))
  expect_identical(c(blocking$n_dated, blocking$n_no_date, blocking$n_late), c(4L, 1L, 2L))
  expect_equal(blocking$late_pct, 50)
  none <- holds_registered_parts(holds_leaving_hr01, "none")
  expect_identical(c(none$parts$n, none$n_late), c(3L, 0L, 1L, 1L, 2L))
  expect_equal(none$late_pct, 40)
  # Nobody back: no share, and nothing to draw.
  empty <- holds_registered_parts(holds_leaving_hr01, "not_blocking")
  expect_identical(c(empty$n_dated, empty$n_late), c(0L, 0L))
  expect_true(is.na(empty$late_pct))

  ended <- holds_ended_parts(holds_leaving_hr01, "blocking")
  expect_identical(ended$parts$n, c(2L, 1L, 0L, 1L, 0L, 0L))
  expect_identical(ended$parts$label, unname(CEDAR_HOLD_END_BANDS))
  # Still on 30 days before the first class: HR-01's alone.
  expect_identical(c(ended$n, ended$n_still), c(4L, 1L))
  expect_equal(ended$still_pct, 25)
  expect_identical(holds_ended_parts(holds_leaving_hr01, "step")$parts$n, c(1L, 0L, 0L, 0L, 0L, 0L))

  f <- holds_followed_rows(holds_leaving_hr01)
  expect_identical(as.character(f$group), rep(c("blocking", "step"), each = 4L))
  expect_identical(f$registered, rep(names(CEDAR_REGISTRATION_TIMING)[1:4], 2L))
  b <- f[f$group == "blocking", ]
  expect_identical(b$students, c(1L, 1L, 1L, 1L))
  expect_identical(c(b$while_on, b$month, b$later, b$soon), c(1L, 0L, 0L, 0L,  0L, 1L, 0L, 0L,  0L, 0L, 1L, 0L,  0L, 0L, 0L, 1L))
  expect_equal(b$soon_pct, c(0, 0, 0, 100))
  step <- f[f$group == "step", ]
  expect_identical(c(step$students, step$soon), c(0L, 1L, 0L, 0L, 0L, 1L, 0L, 0L))
  expect_equal(step$soon_pct, c(NA, 100, NA, NA))

  rows <- holds_registered_rows(holds_leaving_hr01)
  expect_identical(as.character(rows$group), CEDAR_HOLD_GROUPS)
  expect_identical(c(rows$students, rows$dated), c(5L, 2L, 1L, 0L, 5L, 4L, 2L, 1L, 0L, 5L))
  expect_identical(c(rows$first_week, rows$after_start), c(1L, 1L, 0L, 0L, 3L, 1L, 0L, 0L, 0L, 1L))
  expect_equal(rows$median_days, c(34.5, 5, 11, NA, 2))
})

test_that("the grades chart's rows are one GPA band's, no hold first", {
  rows <- holds_late_rows(holds_leaving_hr01)
  expect_identical(unique(as.character(rows$group)), HOLDS_LATE_GROUPS)
  expect_identical(rows$when, rep(unname(CEDAR_REGISTRATION_TIMING[1:4]), 3L))
  expect_equal(rows$dfw_pct[1], 100 * 2 / 6)
  banded <- holds_late_rows(holds_leaving_hr01, "3.0 to 3.49")
  expect_equal(banded$dfw_pct[1], 25)
  expect_identical(banded$students[1:4], c(2L, 0L, 0L, 0L))
  expect_identical(unname(holds_late_gpa_choices()), c(HOLDS_LATE_ALL_GPA, CEDAR_ENTERING_GPA_BANDS))
  expect_error(holds_late_rows(holds_leaving_hr01, "4.0"), "no GPA band")
  # One scale for every GPA band: room above the highest rate any band
  # draws (33.3%, every student with no hold), not the band shown.
  range <- holds_late_range(holds_leaving_hr01)
  expect_equal(range, c(0, 100 * 2 / 6 * 1.08))
  # A bar for each cell with a rate, and none for a cell under min_n.
  built <- plotly::plotly_build(plot_holds_late(rows, range))$x
  drawn <- built$data
  expect_equal(built$layout$yaxis$range, range)
  expect_equal(plotly::plotly_build(plot_holds_late(banded, range))$x$layout$yaxis$range, range)
  expect_identical(vapply(drawn, function(t) t$name, character(1)), unname(CEDAR_HOLD_GROUP_SHORT[["none"]]))
  expect_equal(as.numeric(drawn[[1]]$y), 100 * 2 / 6)
  expect_error(plot_holds_late(dplyr::select(rows, -when), range), "rows lack")
  expect_error(plot_holds_late(rows, NULL), "two ends of the shared scale")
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
  # One scale for both term types: the fixture's lowest rate is 0%, so the
  # axis runs 0 to 100. The change: without that group the lowest is 83.3%,
  # and the axis starts 15% of the way to 100 below it.
  range <- holds_return_range(holds_leaving_hr01)
  expect_equal(range, c(0, 100))
  higher <- holds_leaving_hr01
  higher$return$by_term <- higher$return$by_term[higher$return$by_term$group != "not_blocking", ]
  expect_equal(holds_return_range(higher), c(250 / 3 - 0.15 * (100 - 250 / 3), 100))
  built <- plotly::plotly_build(plot_holds_return(rows, range))$x
  expect_equal(built$layout$yaxis$range, range)
  back <- built$data
  expect_identical(length(back), 5L)
  # Each line is named for its group and nothing more: the trend is the
  # fold's table (holds_trend_rows()), never a word on the chart.
  expect_identical(vapply(back, `[[`, character(1), "name"), unname(CEDAR_HOLD_GROUP_SHORT))
  expect_error(plot_holds_return(rows, range[[1]]), "two ends of the shared scale")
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
