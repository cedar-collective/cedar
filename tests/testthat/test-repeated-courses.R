# Bird's Eye > Repeated Courses: what the page draws and says
# (R/features/repeated-courses.R), on RC01.

test_that("the line leaves out the first year of the data", {
  r <- get_repeat_courses(rc_attempts, repeated_courses_opt(repeated_courses_page_scope("fall"), df01_edges))
  line <- prepare_repeat_share_plot_data(r)
  # The data begins in Fall 2020, so Fall 2021 is the first with a year behind it.
  expect_equal(line$term, c(202180L, 202280L))
  expect_equal(line$k, c(1L, 4L))
})

test_that("courses are ranked by repeats or by share, from the listed ones", {
  r <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(min_window_n = 1L, min_kind_n = 1L)))
  # The change: a small course where half the attempts are repeats.
  small <- r$courses[1, ]
  small$subject_course <- "MATH 1350"; small$n_attempts <- 4L; small$n_repeat <- 2L; small$n_repeat_pass <- 1L; small$repeat_pct <- 50
  r$courses <- dplyr::bind_rows(r$courses, small)
  expect_equal(repeat_course_table(r, "count")$subject_course, c("MATH 1220", "MATH 1350"))
  expect_equal(repeat_course_table(r, "rate")$subject_course, c("MATH 1350", "MATH 1220"))
  expect_equal(repeat_course_table(r)$repeat_pass[[1]], 0.8)
  # Repeats 4 of 5, first attempts 4 of 8: 30 points, in favour of repeats.
  expect_equal(repeat_course_table(r)$gap_pts[[1]], 30)
  expect_error(repeat_course_table(r, "name"), "by must be")
})

test_that("pass rates come lowest first or widest gap first, from courses with enough repeats", {
  r <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(min_window_n = 1L, min_kind_n = 1L)))
  # The change: four courses in place of MATH 1220. A passes least; B is
  # furthest behind; D has one repeat too few to be drawn and would lead both.
  one <- function(course, repeats, k_repeat, k_first) {
    dplyr::mutate(r$courses[1, ], subject_course = course, n_attempts = 200L, n_repeat = repeats, n_first = 100L,
                  n_repeat_pass = k_repeat, n_first_pass = k_first,
                  repeat_pass_pct = 100 * k_repeat / repeats, first_pass_pct = k_first)
  }
  r$courses <- dplyr::bind_rows(one("A 1", 20L, 4L, 40L), one("B 1", 40L, 16L, 90L), one("C 1", 50L, 40L, 85L),
                                one("D 1", 19L, 0L, 99L))
  low <- prepare_repeat_pass_plot_data(r, "lowest")
  expect_equal(low$row, c("A 1 (ABQ) \u00b7 20 repeats", "B 1 (ABQ) \u00b7 40 repeats", "C 1 (ABQ) \u00b7 50 repeats"))
  expect_equal(low$repeat_pct, c(20, 40, 80))
  wide <- prepare_repeat_pass_plot_data(r, "gap")
  expect_equal(wide$gap, c(-50, -20, -5))
  expect_match(wide$row[[1]], "^B 1")
  expect_equal(nrow(prepare_repeat_pass_plot_data(r, "gap", n = 2L)), 2L)
  expect_error(prepare_repeat_pass_plot_data(r, "count"), "order must be")
})

test_that("a scope is one scope whatever order it was picked in", {
  expect_identical(repeated_courses_page_scope("fall", c("EA", "ABQ"), character(0), NULL),
                   repeated_courses_page_scope("fall", c("ABQ", "EA")))
  expect_error(repeated_courses_page_scope(c("fall", "spring")), "one term type")
})

test_that("the page's words", {
  testthat::local_edition(3)
  r <- get_repeat_courses(rc_attempts, repeated_courses_opt(
    repeated_courses_page_scope("fall", "ABQ", dept = "MATH"), df01_edges))
  expect_snapshot({
    describe_repeated_courses_scope(r, test_dims)
    repeated_courses_method_notes(r, "share")
    repeated_courses_method_notes(r, "courses")
  })
})
