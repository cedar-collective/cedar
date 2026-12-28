# Courses taken again after a DFW grade: flag_repeat_attempts()
# (R/branches/repeat-attempts.R) and get_repeat_courses()
# (R/cones/repeat-courses.R), on RC01.

test_that("a repeat follows a DFW grade in the course with no pass since", {
  marked <- flag_repeat_attempts(rc_attempts, rc_attempts) %>%
    dplyr::filter(!is.na(outcome), subject_course == "MATH 1220")
  kind <- function(seat, term, campus = "ABQ") {
    marked$attempt_kind[marked$student_id == paste0("RC01-", seat) & marked$term == term & marked$campus == campus]
  }
  expect_equal(kind("S1", 202280L), "repeat")
  # A spring's F makes the fall's attempt a repeat.
  expect_equal(kind("S2", 202280L), "repeat")
  expect_equal(kind("S3", 202280L), "after_pass")
  expect_equal(c(kind("S4", 202080L), kind("S4", 202180L), kind("S4", 202280L)), c("first", "repeat", "after_pass"))
  # An early drop is not a try; an F in another course is not this one's.
  expect_equal(c(kind("S5", 202280L), kind("S9", 202280L)), c("first", "first"))
  # On another campus it is a repeat; in the same term it is not.
  expect_equal(kind("S6", 202280L), "repeat")
  expect_equal(c(kind("S7", 202280L), kind("S7", 202280L, "EA")), c("first", "first"))
  expect_equal(kind("S8", 202280L), "repeat")
  expect_equal(nrow(flag_repeat_attempts(rc_attempts, rc_attempts)), nrow(rc_attempts))
})

test_that("courses are ranked by repeats, each campus its own row", {
  r <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(min_kind_n = 1L, min_window_n = 15L)))
  expect_equal(paste(r$courses$subject_course, r$courses$campus), c("MATH 1220 ABQ", "MATH 1220 EA", "HIST 1110 ABQ"))
  math <- r$courses[1, ]
  expect_equal(c(math$n_attempts, math$n_repeat, math$n_first, math$n_after_pass), c(15L, 5L, 8L, 2L))
  expect_equal(math$repeat_pct, 100 * 5 / 15)
  expect_equal(c(math$repeat_pass_pct, math$first_pass_pct), c(80, 50))
  expect_equal(r$courses$listed, c(TRUE, FALSE, FALSE))
  expect_equal(c(r$totals$n_attempts, r$totals$n_repeat), c(18L, 5L))
  # The series reads every fall, each course on its own campus.
  abq <- r$course_terms[r$course_terms$campus == "ABQ" & r$course_terms$subject_course == "MATH 1220", ]
  expect_equal(abq$term, c(202080L, 202180L, 202280L))
  expect_equal(abq$n_repeat, c(0L, 1L, 4L))
  expect_equal(sum(r$terms$n_repeat), 5L)
  expect_equal(r$meta$history_from, 202080L)
})

test_that("a scope narrows what is listed, never the history it is read against", {
  # One fall: the earlier terms still make its attempts repeats.
  one <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(n_window = 1L, min_kind_n = 1L)))
  expect_equal(one$courses$n_repeat[one$courses$campus == "ABQ"], 4L)
  # One campus: S6's F was at the other, and the attempt is still a repeat.
  abq <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(campus = "ABQ", min_kind_n = 1L)))
  expect_equal(abq$courses$n_repeat[abq$courses$subject_course == "MATH 1220"], 5L)
  # A department reads the courses it offers.
  hist <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(dept_code = "HIST")))
  expect_equal(hist$courses$subject_course, "HIST 1110")
  unstamped <- rc_attempts
  attr(unstamped, "attempts_build_version") <- NULL
  expect_error(flag_repeat_attempts(rc_attempts, unstamped), "flag_repeat_attempts")
})

test_that("a pass rate over too few attempts is not given", {
  math <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(min_kind_n = 6L)))$courses[1, ]
  expect_true(is.na(math$repeat_pass_pct))
  expect_equal(math$first_pass_pct, 50)
})
