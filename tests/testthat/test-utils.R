# Tests for utility functions

# NOTE: the former `update_codes()` utility was removed; legacy dept-code remapping
# (CCS->CCST, PSY->PSYC, SOC->SOCI, ...) is now data-driven via R/lists/subj_dept_map.R,
# applied during transform-to-cedar.R, and covered by the catalog/transform tests.

test_that("academic year calculation works for fall/spring/summer", {
  df <- data.frame(term = c("202380", "202310", "202360"), stringsAsFactors = FALSE)
  out <- add_acad_year(df, term)
  expect_equal(out$acad_year, c("2023-2024", "2022-2023", "2022-2023"))
})

test_that("prev/next term helpers compute correctly (with and without summer)", {
  df <- data.frame(term = c("202380", "202310", "202360"), stringsAsFactors = FALSE)
  prev_no_summer <- add_prev_term_col(df, term, summer = FALSE)
  expect_equal(prev_no_summer$prev_term, c(202310, 202280, 202310))

  prev_with_summer <- add_prev_term_col(df, term, summer = TRUE)
  expect_equal(prev_with_summer$prev_term, c(202360, 202280, 202310))

  next_no_summer <- add_next_term_col(df, term, summer = FALSE)
  expect_equal(next_no_summer$next_term, c(202410, 202380, 202380))

  next_with_summer <- add_next_term_col(df, term, summer = TRUE)
  expect_equal(next_with_summer$next_term, c(202410, 202360, 202380))
})

test_that("single term arithmetic functions behave", {
  expect_equal(subtract_term("202380", summer = FALSE), 202310)
  expect_equal(subtract_term("202360", summer = FALSE), 202310)
  expect_equal(subtract_term("202310", summer = FALSE), 202280)

  expect_equal(subtract_term("202380", summer = TRUE), 202360)
  expect_equal(add_term("202380", summer = FALSE), 202410)
  expect_equal(add_term("202310", summer = FALSE), 202380)
  expect_equal(add_term("202360", summer = TRUE), 202380)
})

test_that("resolve_default_term_choice prefers configured defaults with sane fallbacks", {
  choices <- c("Spring 2026" = 202610, "Summer 2026" = 202660, "Fall 2026" = 202680)

  expect_equal(resolve_default_term_choice(choices, default_term = 202680, fallback_term = 202660), 202680)
  expect_equal(resolve_default_term_choice(choices, default_term = 202710, fallback_term = 202660), 202660)
  expect_equal(resolve_default_term_choice(choices, default_term = NULL, fallback_term = NULL), 202680)
  expect_equal(resolve_default_term_choice(c("fall", "spring", choices), default_term = "202680"), 202680)
})

test_that("term type helpers label fall/spring/summer", {
  df <- data.frame(term = c(202380, 202310, 202360))
  typed <- add_term_type_col(df, term)
  expect_equal(typed$term_type, c("fall", "spring", "summer"))

  expect_equal(get_term_type(202380), "fall")
  expect_equal(get_term_type(202310), "spring")
  expect_equal(get_term_type(202360), "summer")
})

test_that("term bins and term-to-string mapping work", {
  df <- data.frame(term = c("202310", "202380"), stringsAsFactors = FALSE)
  binned <- add_term_bins(df, "term")
  # Spring 2023 = 1, Summer 2023 = 2 (skipped in data), Fall 2023 = 3
  expect_equal(binned$term_bin, c(1L, 3L))
  expect_equal(term_code_to_str(202310), "Spring 2023")
  expect_equal(term_code_to_axis_label(c(202310, 202360, 202380)), c("Sp 23", "Su 23", "Fa 23"))
  expect_equal(term_axis_levels(c(202380, 202310, 202360)), c("Sp 23", "Su 23", "Fa 23"))
})

test_that("term_code_to_date returns correct date", {
  expect_equal(term_code_to_date("202380"), as_date("2023-09-10"))
  expect_equal(term_code_to_date("202310"), as_date("2023-02-10"))
  expect_equal(term_code_to_date("202360"), as_date("2023-06-10"))
})

test_that("department lookup from course code works", {
  old_map <- if (exists("subj_to_dept", inherits = TRUE)) get("subj_to_dept", inherits = TRUE) else NULL
  subj_to_dept <<- list(ENGL = "ENGL", ANTH = "ANTH")
  withr::defer({
    if (is.null(old_map)) rm(subj_to_dept, inherits = TRUE) else subj_to_dept <<- old_map
  })

  expect_equal(get_dept_from_course("ENGL 1110"), "ENGL")
  expect_equal(get_dept_from_course("ANTH 1155"), "ANTH")
})

test_that("is_docker returns a single logical value", {
  res <- is_docker()
  expect_true(is.logical(res) && length(res) == 1)
})

test_that("cedar_brewer_palette handles one- and two-color Brewer requests quietly", {
  expect_silent(one_color <- cedar_brewer_palette(1, "Set2"))
  expect_silent(two_colors <- cedar_brewer_palette(2, "Set2"))
  expect_length(one_color, 1)
  expect_length(two_colors, 2)
  expect_named(cedar_plotly_palette(c("Major", "Minor"), "Set2"), c("Major", "Minor"))
})

test_that("shared categorical color helpers default to the CEDAR palette", {
  color_map <- build_color_map(c("First", "Second", "Other"))
  expect_equal(unname(color_map["First"]), CEDAR_PALETTE[[1]])
  expect_equal(unname(color_map["Second"]), CEDAR_PALETTE[[2]])
  expect_equal(unname(color_map["Other"]), unname(CEDAR_SEMANTIC_COLORS["other"]))

  plotly_map <- cedar_plotly_palette(c("First", "Second"))
  expect_named(plotly_map, c("First", "Second"))
  expect_equal(unname(plotly_map), CEDAR_PALETTE[1:2])
  expect_true(all(grepl("^#[0-9A-Fa-f]{6}$", unname(plotly_map))))
})

test_that("course deduplication preserves delivery campus by default", {
  rows <- tibble::tibble(
    student_id = c("S1", "S1"),
    term = c(202610L, 202610L),
    campus = c("ABQ", "EA"),
    subject_course = c("HIST 1110", "HIST 1110"),
    final_grade = c("A", "A")
  )

  expect_equal(nrow(dedup_enrollment(rows, level = "course")), 2L)
  expect_equal(
    nrow(dedup_enrollment(rows, level = "course", group_campus = FALSE)),
    1L
  )
})


# =============================================================================
# validate_population()
# =============================================================================

test_that("validate_population passes silently for a well-formed population", {
  pop <- tibble::tibble(student_id = "S001", population_label = "cohort")
  expect_invisible(validate_population(pop, "test_caller"))
})

test_that("validate_population stops when student_id is missing", {
  pop <- tibble::tibble(population_label = "cohort")
  expect_error(validate_population(pop, "test_caller"),
               regexp = "test_caller.*student_id")
})

test_that("validate_population stops when population_label is missing", {
  pop <- tibble::tibble(student_id = "S001")
  expect_error(validate_population(pop, "test_caller"),
               regexp = "test_caller.*population_label")
})

test_that("validate_population error message names the calling function", {
  pop <- tibble::tibble(student_id = "S001")
  expect_error(validate_population(pop, "get_stopout"),
               regexp = "get_stopout")
})

test_that("validate_population error mentions build_population()", {
  pop <- tibble::tibble(student_id = "S001")
  expect_error(validate_population(pop, "x"),
               regexp = "build_population")
})


# ---------------------------------------------------------------------------
# compute_trend() — canonical slope/direction helper
# ---------------------------------------------------------------------------

test_that("compute_trend classifies direction and returns the OLS slope", {
  up <- compute_trend(c(10, 20, 30))
  expect_equal(unname(up$slope), 10)          # exact OLS slope of a linear series
  expect_equal(up$direction, "up")
  expect_true(nchar(up$arrow) > 0)

  down <- compute_trend(c(80, 72, 65, 58, 50))
  expect_lt(down$slope, 0)
  expect_equal(down$direction, "down")

  # A perfectly flat series has slope ~0, but floating-point noise means it needs a
  # small threshold to classify as "stable" rather than a spurious up/down.
  flat <- compute_trend(c(50, 50, 50, 50, 50), threshold = 0.01)
  expect_equal(unname(flat$slope), 0)
  expect_equal(flat$direction, "stable")
})

test_that("compute_trend drops NAs before fitting", {
  t <- compute_trend(c(40, NA, 50, NA, 60))   # collapses to c(40, 50, 60)
  expect_equal(unname(t$slope), 10)
  expect_equal(t$direction, "up")
})

test_that("compute_trend returns 'unknown' below the min_n point count", {
  one <- compute_trend(42)
  expect_true(is.na(one$slope))
  expect_equal(one$direction, "unknown")

  # min_n is configurable — ui-helpers trend_slope() requires 3 points.
  expect_equal(compute_trend(c(10, 20), min_n = 3)$direction, "unknown")
})

test_that("compute_trend threshold suppresses weak trends", {
  t <- compute_trend(c(50, 51, 50, 51, 50), threshold = 2)
  expect_equal(t$direction, "stable")
})


# ISSUES.md I5: course level comes from the leading digit, for 3- and 4-digit
# numbers alike. A value-based rule sent every 4-digit number to "lower", so
# NMNC 3110, BUSA 3001 and ACCT 4430 were counted as lower division.
test_that("course_level_from_number reads the leading digit at any length", {
  expect_equal(
    course_level_from_number(c("HIST 101", "HIST 1110", "HIST 2110",
                               "HIST 301", "NMNC 3110", "BUSA 4999",
                               "HIST 501", "NURS 702", "PHYS 151L", "BIOL 2110C")),
    c("lower", "lower", "lower", "upper", "upper", "upper",
      "grad", "grad", "lower", "lower")
  )
})

test_that("course_level_from_number returns NA when there is no course number", {
  expect_equal(course_level_from_number(c("HIST ABC", NA)), c(NA_character_, NA_character_))
})

test_that("shared_axis_range() gives every choice of a switch one scale", {
  # Bars from 0, room above the largest value any choice draws.
  expect_equal(shared_axis_range(c(12, NA, 40), pad = 0.1), c(0, 44))
  # Rates against a fixed top: the bottom sits below the lowest, within 0 to 100.
  expect_equal(shared_axis_range(c(70, 90), low = NULL, high = 100, pad = 0.1), c(67, 100))
  expect_equal(shared_axis_range(c(2, 90), low = NULL, high = 100, pad = 0.5, limits = c(0, 100)), c(0, 100))
  # One value still has a span.
  expect_equal(shared_axis_range(5, pad = 0.2), c(0, 6))
  expect_error(shared_axis_range(c(NA_real_, NA_real_)), "no value to scale")
  expect_error(shared_axis_range("40"), "takes numbers")
})

test_that("fmt_count() writes a whole number with separators, an em dash for NA, and no padding", {
  expect_equal(fmt_count(c(5, 1234, 1234567.6, NA)), c("5", "1,234", "1,234,568", "\u2014"))
  expect_equal(fmt_count(integer(0)), character(0))
  expect_error(fmt_count("12"), "numbers")
})

test_that("fmt_points() writes a gap signed, to one decimal, with a minus sign and an em dash for NA", {
  expect_equal(fmt_points(c(18.34, -18.06, 0, NA)), c("+18.3 points", "\u221218.1 points", "+0.0 points", "\u2014"))
  expect_equal(fmt_points(-4, unit = FALSE), "\u22124.0")
  # With how far chance could move each gap, its ± follows it; none where that is not known.
  expect_equal(fmt_points(c(5.24, -2, NA), chance = c(3.06, NA, 1)),
               c("+5.2 \u00b1 3.1 points", "\u22122.0 points", "\u2014"))
  expect_equal(fmt_points(5.24, unit = FALSE, chance = 3.06), "+5.2 \u00b1 3.1")
  expect_error(fmt_points(c(1, 2), chance = 3), "one chance for each gap")
  expect_equal(fmt_points(numeric(0)), character(0))
  expect_error(fmt_points("4"), "numbers")
})

# ISSUES I81, M70: Shiny runs the function its own read of server.R returns,
# so that read has to return the one compiled at start.
test_that("Shiny is handed the server function compiled at start, and an edited file's own", {
  path <- withr::local_tempfile(fileext = ".R")
  writeLines("function(input, output, session) NULL", path)
  read_at_start <- function(input, output, session) "as read at start"
  read_again <- function(input, output, session) "as read again"
  is_compiled <- function(f) any(grepl("<bytecode", utils::capture.output(print(f)), fixed = TRUE))

  # global.R's own read of the file: nothing is compiled yet.
  expect_identical(cedar_server_to_run(read_at_start, NULL, path), read_at_start)

  compiled <- cedar_compile_server(read_at_start, path)
  expect_false(is_compiled(read_at_start))
  expect_true(is_compiled(compiled$fn))

  # Shiny's read for a session: the compiled function, not the copy just made.
  to_run <- cedar_server_to_run(read_again, compiled, path)
  expect_true(is_compiled(to_run))
  expect_identical(to_run(NULL, NULL, NULL), "as read at start")

  # The file was edited after the start: what it now says is what runs.
  Sys.setFileTime(path, compiled$file_time + 60)
  expect_identical(cedar_server_to_run(read_again, compiled, path), read_again)

  expect_error(cedar_server_to_run(NULL, compiled, path), "is not a function")
  expect_error(cedar_server_to_run(read_again, list(fn = read_at_start), path),
               "not what cedar_compile_server")
  expect_error(cedar_compile_server(read_at_start, paste0(path, ".absent")), "no file at")
})
