# Repeats among students who finished and students who left:
# get_repeat_endings() (R/cones/repeat-endings.R), on RE01.

test_that("each student whose time here ended is in one part, once", {
  e <- get_repeat_endings(re_attempts, re_student_terms, re_programs, re_degrees,
                          list(data_edges = df01_degree_edges, years = 1L))
  n <- function(ending) stats::setNames(e$endings$n[e$endings$ending == ending], e$endings$part[e$endings$ending == ending])
  expect_equal(n("finished"), c(none = 1L, repeated = 1L, later = 0L, last = 0L))
  # E9 (a D, F or W only after a pass), E5, E3 and E4. E3's application to
  # graduate is not a degree.
  expect_equal(n("left"), c(none = 1L, repeated = 1L, later = 1L, last = 1L))
  expect_equal(e$meta$class_terms, c(202080L, 202180L))
  # E8 is a transfer; E6 and E7 have neither finished nor been gone two regular terms.
  expect_equal(c(e$meta$n_entering, e$meta$n_here, e$meta$n_no_attempt), c(8L, 2L, 0L))
})

test_that("a class needs its years behind it, and only the latest are read", {
  opt <- list(data_edges = df01_degree_edges, years = 2L)
  expect_equal(get_repeat_endings(re_attempts, re_student_terms, re_programs, re_degrees, opt)$meta$class_terms, 202080L)
  one <- list(data_edges = df01_degree_edges, years = 1L, n_classes = 1L)
  expect_equal(get_repeat_endings(re_attempts, re_student_terms, re_programs, re_degrees, one)$meta$class_terms, 202180L)
  none <- get_repeat_endings(re_attempts, re_student_terms, re_programs, re_degrees, list(data_edges = df01_degree_edges))
  expect_equal(none$endings$n, rep(0L, 8))
  expect_length(none$meta$class_terms, 0L)
})

test_that("a department's courses are read for the students who took one", {
  e <- get_repeat_endings(re_attempts, re_student_terms, re_programs, re_degrees,
                          list(data_edges = df01_degree_edges, years = 1L, dept_code = "HIST"))
  # HIST: E1 and E2 finished, E3 and E9 without a D, F or W; E4's F in the last term. E5 took none.
  expect_equal(e$endings$n[e$endings$ending == "finished"], c(2L, 0L, 0L, 0L))
  expect_equal(e$endings$n[e$endings$ending == "left"], c(2L, 0L, 0L, 1L))
  expect_equal(e$meta$n_no_attempt, 1L)
  expect_error(get_repeat_endings(re_attempts, re_student_terms, re_programs, re_degrees, list(data_edges = df01_edges)),
               "degree edges")
})
