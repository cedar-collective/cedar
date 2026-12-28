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
  small$subject_course <- "MATH 1350"; small$n_attempts <- 4L; small$n_repeat <- 2L; small$repeat_pct <- 50
  r$courses <- dplyr::bind_rows(r$courses, small)
  expect_equal(repeat_course_table(r, "count")$subject_course, c("MATH 1220", "MATH 1350"))
  expect_equal(repeat_course_table(r, "rate")$subject_course, c("MATH 1350", "MATH 1220"))
  expect_equal(repeat_course_table(r)$repeat_pass[[1]], 0.8)
  passes <- prepare_repeat_pass_plot_data(r)
  expect_equal(passes$pct[passes$label == "MATH 1220 (ABQ)"], c(50, 80))
  # A course with too few repeats for a pass rate has no bars there.
  r$courses$repeat_pass_pct[r$courses$subject_course == "MATH 1350"] <- NA
  expect_false("MATH 1350 (ABQ)" %in% prepare_repeat_pass_plot_data(r)$label)
  expect_error(repeat_course_table(r, "name"), "by must be")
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
