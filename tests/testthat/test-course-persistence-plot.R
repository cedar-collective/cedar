# Course Dynamics > Retention persistence plot rendering contract.

context("Course Dynamics persistence plot")

test_that("persistence plot uses full horizontal bars and semantic CEDAR colors", {
  persistence <- tibble::tibble(
    campus = rep(c("ABQ", "EA"), each = 4),
    outcome = rep(c("early drop", "late drop", "fail", "pass"), 2),
    semesters_later = 1L,
    n_students = c(20L, 18L, 25L, 80L, 12L, 10L, 15L, 40L),
    n_returned = c(12L, 9L, 10L, 64L, 6L, 4L, 9L, 30L),
    pct_returned = c(0.6, 0.5, 0.4, 0.8, 0.5, 0.4, 0.6, 0.75)
  )

  plot <- build_course_persistence_plot(persistence)
  built <- plotly::plotly_build(plot)
  trace <- built$x$data[[1]]

  expect_s3_class(plot, "plotly")
  expect_identical(trace$type, "bar")
  expect_identical(trace$orientation, "h")
  expect_length(unique(as.character(trace$y)), nrow(persistence))
  expect_setequal(
    unname(unlist(trace$marker$color)),
    unname(CEDAR_COLORS[c("blue", "amber", "red", "green")])
  )
  expect_identical(built$x$layout$plot_bgcolor, "#FFFFFF")
})

test_that("single-campus persistence labels do not repeat the campus", {
  persistence <- tibble::tibble(
    campus = "ABQ",
    outcome = c("fail", "pass"),
    semesters_later = 1L,
    n_students = c(20L, 80L),
    n_returned = c(8L, 64L),
    pct_returned = c(0.4, 0.8)
  )

  trace <- build_course_persistence_plot(persistence) %>%
    plotly::plotly_build() %>%
    purrr::pluck("x", "data", 1)

  expect_setequal(as.character(trace$y), c("Fail", "Pass"))
})

test_that("persistence plot fails closed for incomplete data", {
  expect_null(build_course_persistence_plot(NULL))
  expect_null(build_course_persistence_plot(tibble::tibble()))
  expect_null(build_course_persistence_plot(tibble::tibble(outcome = "pass")))
})

test_that("CB01: groups side by side, passed against did not pass, each rate under its own guard", {
  rows <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, cb01$opt,
                                                  student_terms = cb01$student_terms))
  t <- course_persistence_by_group(rows, semesters_later = 1L, min_n = 1L)
  expect_equal(as.character(t$group), c("First term here", "Juniors", "Seniors", "Not known"))
  expect_equal(t$n_passed, c(2L, 2L, 1L, 1L))
  expect_equal(t$passed_back, c(1L, 1L, 1L, 1L))
  expect_equal(t$n_not_passed, c(0L, 1L, 0L, 0L))
  expect_equal(t$not_passed_back, c(NA, 1L, NA, NA))
  expect_equal(t$n_early_drop, c(0L, 0L, 0L, 1L))
  expect_equal(t$passed_rate, c(0.5, 0.5, 1, 1))
  expect_equal(t$not_passed_rate, c(NA, 1, NA, NA))
  # Juniors alone have both rates: passers came back 50 points less often.
  expect_equal(t$gap_pts, c(NA, -50, NA, NA))
  # With 2 needed, the groups with one passer and Juniors' one student who
  # did not pass have no rate, and no group has a difference.
  guarded <- course_persistence_by_group(rows, semesters_later = 1L, min_n = 2L)
  expect_equal(guarded$passed_rate, c(0.5, 0.5, NA, NA))
  expect_true(all(is.na(guarded$not_passed_rate)) && all(is.na(guarded$gap_pts)))
  # Under the guard a group keeps its students and not how many came back.
  expect_equal(guarded$n_passed, t$n_passed)
  expect_equal(guarded$n_not_passed, t$n_not_passed)
  expect_equal(guarded$passed_back, c(1L, 1L, NA, NA))
  expect_true(all(is.na(guarded$not_passed_back)))
  # No group reaches three semesters on; rows without a split are refused.
  expect_equal(nrow(course_persistence_by_group(rows, semesters_later = 3L, min_n = 1L)), 0L)
  expect_error(course_persistence_by_group(dplyr::select(rows, -group)), "run get_course_persistence\\(\\) with opt\\$split")
})

test_that("the page's splits are splits CEDAR has, each with a name and a column heading", {
  expect_setequal(names(COURSE_PERSISTENCE_SPLITS), STUDENT_TERM_SPLITS)
  expect_true(all(vapply(COURSE_PERSISTENCE_SPLITS, function(x) nzchar(x$label) && nzchar(x$column), logical(1))))
  # Each lays out through the same view: the arrival split's groups, in its order.
  rows <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, utils::modifyList(cb01$opt, list(split = "arrival")),
    student_terms = cb01$student_terms))
  t <- course_persistence_by_group(rows, semesters_later = 1L, min_n = 1L)
  expect_equal(as.character(t$group), c("Arrived first-time", "Arrived as a transfer", "Arrival not on record"))
  expect_equal(t$passed_rate, c(0, 1, 2 / 3))
  expect_equal(t$gap_pts, c(NA, NA, 100 * (2 / 3 - 1)))
})

test_that("CB01: the chart draws a pair of bars a group, only where a rate shows", {
  rows <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, cb01$opt,
                                                  student_terms = cb01$student_terms))
  t <- course_persistence_by_group(rows, semesters_later = 1L, min_n = 1L)
  built <- plotly::plotly_build(build_course_persistence_group_plot(t, 1L))
  names <- vapply(built$x$data, function(tr) tr$name, character(1))
  expect_equal(names, c("Did not pass", "Passed"))
  not_passed <- built$x$data[[1]]
  passed <- built$x$data[[2]]
  expect_equal(as.character(not_passed$y), "Juniors")
  expect_equal(as.character(passed$y), c("First term here", "Juniors", "Seniors", "Not known"))
  expect_identical(c(not_passed$marker$color, passed$marker$color), unname(CEDAR_COLORS[c("red", "green")]))
  # Each bar names its rate, to one decimal, and the students it is out of.
  expect_equal(as.character(not_passed$text), "100.0% of 1")
  expect_equal(as.character(passed$text), c("50.0% of 2", "50.0% of 2", "100.0% of 1", "100.0% of 1"))
  # Under a guard of 2 the one-passer groups are not drawn; nothing to draw is NULL.
  guarded <- plotly::plotly_build(build_course_persistence_group_plot(
    course_persistence_by_group(rows, 1L, min_n = 2L), 1L))
  expect_equal(as.character(guarded$x$data[[1]]$y), c("First term here", "Juniors"))
  expect_null(build_course_persistence_group_plot(course_persistence_by_group(rows, 1L, min_n = 50L), 1L))
})

test_that("CB01: a second campus is a second panel on the same list of groups", {
  rows <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, cb01$opt,
                                                  student_terms = cb01$student_terms))
  t <- course_persistence_by_group(rows, semesters_later = 1L, min_n = 1L)
  # The same course's groups taught again on a second campus, where only the
  # Seniors have a rate.
  second <- dplyr::mutate(t[t$group == "Seniors", ], campus = "EA")
  two <- dplyr::bind_rows(t, second)
  built <- plotly::plotly_build(build_course_persistence_group_plot(two, 1L))
  traces <- built$x$data
  # One campus draws both bars, the other only Passed: three traces, each
  # name in the legend once.
  expect_equal(vapply(traces, function(tr) tr$name, character(1)), c("Did not pass", "Passed", "Passed"))
  expect_equal(vapply(traces, function(tr) isTRUE(tr$showlegend), logical(1)), c(TRUE, TRUE, FALSE))
  expect_equal(vapply(traces, function(tr) tr$xaxis, character(1)), c("x", "x", "x2"))
  expect_equal(as.character(traces[[3]]$y), "Seniors")
  # Both panels list the groups in the page's order, top to bottom.
  expect_equal(unlist(built$x$layout$yaxis$categoryarray), c("Not known", "Seniors", "Juniors", "First term here"))
  expect_equal(vapply(built$x$layout$annotations, function(a) a$text, character(1)), c("<b>ABQ</b>", "<b>EA</b>"))
  # A line a group, whatever the campuses in a row; a second row of panels
  # is as tall again.
  expect_equal(course_persistence_group_plot_height(t), 95L + 46L * 4L)
  expect_equal(course_persistence_group_plot_height(two), course_persistence_group_plot_height(t))
  four <- dplyr::bind_rows(t, dplyr::mutate(second, campus = "GA"), dplyr::mutate(second, campus = "LA"), second)
  expect_equal(course_persistence_group_plot_height(four), 2L * (95L + 46L * 4L))
})
