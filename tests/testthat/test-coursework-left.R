# Tests for the view of what was left at the far-along line
# (R/features/coursework-left.R) over get_coursework_to_degree() on fixture
# CD01, with the line the Graduation payload stamps on it.

test_that("CD01: the figures' parts are the cone's counts, the two kinds of other course as one", {
  left <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                   cd01$opt)
  left$meta <- c(left$meta, list(line = 90, basis = "earned", n_not_readable = 3L))
  expect_true(coursework_left_ready(left))
  expect_null(coursework_left_status(left))

  kinds <- coursework_left_kind_parts(left)
  expect_equal(kinds$part, COURSEWORK_LEFT_PARTS$part)
  # 8 upper and 1 lower in the major, 2 in a second field, 1 on the Gen Ed
  # list, and 4 upper with 1 lower of anything else.
  expect_equal(kinds$n, c(8L, 1L, 2L, 1L, 5L))
  expect_equal(sum(kinds$n), left$meta$n_courses)
  expect_equal(kinds$mean_courses, c(8, 1, 2, 1, 5) / 5)

  # D-F had nothing after the start and D-H one term: one or none. D-G two;
  # D-A and D-B three.
  expect_equal(coursework_left_term_parts(left)$n, c(2L, 1L, 2L, 0L))
  # Given four terms to finish nobody has more than four still to go, and the
  # last part says four. Given six (read to later edges, so the window is
  # behind them), it says four or more.
  testthat::local_edition(3)
  expect_snapshot(writeLines(coursework_left_term_parts(left)$label))
  longer <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                     utils::modifyList(cd01$opt, list(follow_terms = 6L, data_edges = list(
                                       last_enrolled_complete = 202480L, last_graded = 202480L,
                                       last_degree = 202480L))))
  expect_snapshot(writeLines(paste(coursework_left_term_parts(longer)$n, coursework_left_term_parts(longer)$label)))
  # D-A, D-B and D-G declared a minor or a second major; their two courses in
  # its department are two thirds of a course each.
  field <- coursework_left_field_parts(left)
  expect_equal(field$n, c(3L, 2L))
  facts <- coursework_left_facts(left)
  expect_equal(c(facts$median_courses, facts$median_terms, facts$median_credits), c(3, 2, 15))
  expect_equal(c(facts$field_pct, facts$mean_field_courses), c(60, 2 / 3))
  # The courses come most common first, and no more than asked for.
  expect_equal(coursework_left_course_rows(left, top = 2L)$subject_course, c("HIST 300", "ANTH 310"))
  # A course that was every one of its students' own major's has no count of
  # second fields (HIST 491, HIST 492); HIST 300 was not D-G's major's, so
  # its zero is a count, and ANTH 310 was D-A's minor's.
  expect_equal(coursework_left_course_rows(left)$n_for_field, c(0L, 1L, NA, NA))
})

test_that("CD01: a reading with too few students says why and draws nothing", {
  build <- function(starts, opt = cd01$opt) {
    left <- get_coursework_to_degree(starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts, opt)
    left$meta <- c(left$meta, list(line = 90, basis = "earned", n_not_readable = 0L))
    left
  }
  expect_false(coursework_left_ready(NULL))
  # Five finished: under a floor of ten.
  few <- build(cd01$starts, utils::modifyList(cd01$opt, list(min_n = 10L)))
  expect_false(coursework_left_ready(few))
  testthat::local_edition(3)
  expect_snapshot(writeLines(c(
    coursework_left_status(NULL),
    coursework_left_status(few),
    # Only D-E, whose window runs past the edge.
    coursework_left_status(build(cd01$starts[cd01$starts$student_id == "D-E", ])),
    coursework_left_status(build(cd01$starts[0, ])))))
  expect_snapshot(writeLines(format_coursework_left(few)))
})

test_that("CD01: the reading as text", {
  left <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                   cd01$opt)
  left$meta <- c(left$meta, list(line = 90, basis = "earned", n_not_readable = 3L))
  testthat::local_edition(3)
  expect_snapshot(writeLines(format_coursework_left(left)))
})
