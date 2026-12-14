# Bird's Eye > Holds > Hold Codes: the hold-code file, each code's count, and
# what the pulls cover. HC01 (fixtures/scenario_tables.R) is the file and the
# table; R/lists/hold_codes.R, R/branches/holds.R, R/features/holds-page.R.

test_that("the hold-code file reads blank as not decided, never as stopping nothing", {
  codes <- validate_hold_codes(hold_codes_hc01)
  expect_identical(codes$blocks_registration, c(TRUE, NA, FALSE, TRUE))
  expect_identical(codes$kind, c("step", NA, "money", "conduct"))
  expect_identical(codes$line, 2:5)
})

test_that("the hold-code file refuses what it cannot read, listing every problem", {
  twice <- hold_codes_hc01
  twice$hold_code[2] <- "AV"
  expect_error(validate_hold_codes(twice), "more than one row for AV")

  worded <- hold_codes_hc01
  worded$blocks_registration[1] <- "yes"
  expect_error(validate_hold_codes(worded), "must be TRUE, FALSE or blank, got yes")

  unknown_kind <- hold_codes_hc01
  unknown_kind$kind[3] <- "fees"
  expect_error(validate_hold_codes(unknown_kind), "kind must be one of .* got fees")

  # An answer with nowhere it came from cannot be checked.
  unsourced <- hold_codes_hc01
  unsourced$source[3] <- ""
  expect_error(validate_hold_codes(unsourced), "needs its source .*: BA")

  both <- hold_codes_hc01
  both$hold_code[4] <- ""
  both$kind[1] <- "fees"
  err <- tryCatch(validate_hold_codes(both), error = conditionMessage)
  expect_match(err, "blank hold_code")
  expect_match(err, "got fees")
})

test_that("every institution's hold-code file loads", {
  # UNM's is CEDAR_HOLD_CODES, read at load; the demo has no holds report.
  expect_gt(nrow(CEDAR_HOLD_CODES), 0L)
  expect_true(all(!is.na(CEDAR_HOLD_CODES$source[!is.na(CEDAR_HOLD_CODES$blocks_registration)])))
  demo <- validate_hold_codes(read_institution_file("hold_codes", cedar_institution_dir(cedar_base_dir, "demo")))
  expect_identical(nrow(demo), 0L)
})

test_that("each code is counted as the students' latest pulls list it, beside what the file says", {
  s <- hold_code_summary(cedar_holds_hc01, validate_hold_codes(hold_codes_hc01))
  # Not decided first (BP blank in the file, RG not in it), then by students.
  expect_identical(s$hold_code, c("BP", "RG", "AV", "BA", "CR"))
  expect_identical(s$status, c("undecided", "not_in_file", "decided", "decided", "decided"))
  # AV's hold listed twice counts twice; BA's only hold is no longer listed.
  expect_identical(s$n_holds, c(2L, 1L, 4L, 0L, 0L))
  expect_identical(s$n_students, c(2L, 1L, 2L, 0L, 0L))
  expect_identical(s$blocks_registration, c(NA, NA, TRUE, FALSE, TRUE))
  # The file's name, else the report's.
  expect_identical(s$hold[s$hold_code == "RG"], "Registrar")
  expect_identical(s$line, c(3L, NA, 2L, 4L, 5L))
  # AV's hold dated after its pull is counted but is not a year it started.
  expect_identical(s$last_year[s$hold_code == "AV"], 2025L)

  # Without a holds report nothing is counted: unknown, not zero.
  none <- hold_code_summary(NULL, validate_hold_codes(hold_codes_hc01))
  expect_identical(none$hold_code, c("BP", "AV", "BA", "CR"))
  expect_true(all(is.na(none$n_students)))
})

test_that("the pulls' coverage counts the holds as last seen", {
  cv <- holds_coverage(cedar_holds_hc01)
  expect_identical(c(cv$n_terms, cv$first_term, cv$last_term), c(2L, 202580L, 202610L))
  expect_identical(c(cv$n_holds, cv$n_students, cv$n_not_latest, cv$n_after_pull), c(7L, 3L, 1L, 1L))
  expect_identical(cv$earliest_start, as.Date("2025-01-10"))

  no_pulls <- cedar_holds_hc01
  attr(no_pulls, "pulls") <- NULL
  expect_error(holds_coverage(no_pulls), "pulls attribute")
})

test_that("the app keeps holds without staff's reasons or names", {
  saved <- cedar_holds_hc01
  saved$hold_explanation <- "Payment Due"
  saved$created_by <- "a3f9"
  kept <- thin_cedar_holds(saved)
  expect_identical(names(kept), CEDAR_HOLD_APP_COLUMNS)
  expect_identical(attr(kept, "pulls"), attr(cedar_holds_hc01, "pulls"))
  expect_error(thin_cedar_holds(saved[, setdiff(names(saved), "in_latest_pull")]), "in_latest_pull")
})

test_that("the Hold Codes page counts what waits on a decision", {
  page <- build_hold_codes_page(cedar_holds_hc01, validate_hold_codes(hold_codes_hc01))
  t <- page$totals
  expect_identical(c(t$n_codes, t$n_blocking, t$n_not_blocking, t$n_undecided, t$n_not_in_file, t$n_file_only),
                   c(3L, 1L, 0L, 1L, 1L, 2L))
  expect_identical(c(t$n_holds, t$n_holds_open, t$n_students_open), c(7L, 3L, 2L))
  expect_identical(hold_code_rows_to_add(page), "RG,Registrar,,,,")
})

test_that("the pulls chart draws a bar a pull, oldest first, its holds listed", {
  page <- build_hold_codes_page(cedar_holds_hc01, validate_hold_codes(hold_codes_hc01))
  drawn <- plotly::plotly_build(plot_holds_pulls(page))$x$data
  expect_length(drawn, 1L)
  expect_identical(as.character(drawn[[1]]$x), c("Fall 2025", "Spring 2026"))
  expect_equal(as.numeric(drawn[[1]]$y), c(3, 5))
  expect_error(plot_holds_pulls(build_hold_codes_page(NULL, validate_hold_codes(hold_codes_hc01))),
               "no Student Holds report")
})

test_that("a file that lists every code in the data has no row to add", {
  # HC01's file with the one code it lacks, RG, added undecided.
  codes <- rbind(hold_codes_hc01, data.frame(hold_code = "RG", hold = "Registrar", blocks_registration = "",
                                             kind = "", source = "", note = "", stringsAsFactors = FALSE))
  page <- build_hold_codes_page(cedar_holds_hc01, validate_hold_codes(codes))
  expect_identical(page$totals$n_not_in_file, 0L)
  expect_identical(hold_code_rows_to_add(page), character(0))
})

test_that("the Hold Codes page's words", {
  testthat::local_edition(3)
  codes <- validate_hold_codes(hold_codes_hc01)
  page <- build_hold_codes_page(cedar_holds_hc01, codes)
  expect_snapshot({
    cat(hold_codes_lead(page), "\n")
    print(describe_holds_scope(page))
  })
  decided <- codes
  decided$blocks_registration[2] <- FALSE
  decided$source[2] <- "Bursar, 2026-11-30"
  decided <- rbind(decided, transform(decided[1, ], hold_code = "RG", hold = "Registrar", line = 6L))
  expect_snapshot(cat(hold_codes_lead(build_hold_codes_page(cedar_holds_hc01, decided)), "\n"))
  expect_snapshot({
    none <- build_hold_codes_page(NULL, codes)
    cat(hold_codes_lead(none), "\n")
    print(describe_holds_scope(none))
  })
})
