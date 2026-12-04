# NP01 (fixtures/scenario_tables.R): courses tried and not passed entering a
# term, and whether the term itself passed any (R/cones/courses-not-passed.R).

context("Courses not passed")

test_that("a course tried and not passed is carried into a later term, under its latest attempt's campus", {
  r <- get_courses_not_passed(np01$attempts, np01$students, np01$opt)
  carried <- r$courses %>% dplyr::filter(!passed) %>% dplyr::arrange(student_id, term, subject_course)
  expect_equal(carried$student_id, c("N-A", "N-A", "N-A", "N-A", "N-E"))
  expect_equal(carried$term, c(202210L, 202210L, 202280L, 202280L, 202310L))
  expect_equal(carried$subject_course, c("HIST 301", "HIST 302", "HIST 301", "HIST 303", "HIST 301"))
  # N-A last tried HIST 301 on EA, by a withdrawal after the deadline.
  expect_equal(carried$campus, c("ABQ", "ABQ", "EA", "ABQ", "ABQ"))
  expect_equal(carried$n_tries, c(1L, 1L, 2L, 1L, 1L))
  expect_equal(carried$last_tried, c(202180L, 202180L, 202210L, 202210L, 202280L))
})

test_that("a pass in an earlier term on any campus is the course passed; the term's own courses are not before it", {
  r <- get_courses_not_passed(np01$attempts, np01$students, np01$opt)
  passed <- r$courses %>% dplyr::filter(passed) %>% dplyr::arrange(student_id)
  expect_equal(passed$student_id, c("N-A", "N-B"))
  expect_equal(passed$term, c(202280L, 202280L))
  expect_equal(passed$subject_course, c("HIST 302", "HIST 301"))
  # N-B passed HIST 301 on EA and failed it later on ABQ: one row, passed.
  expect_equal(passed$campus, c("ABQ", "ABQ"))
  expect_equal(nrow(dplyr::filter(r$courses, student_id == "N-B")), 1L)
  # N-A's Spring 2022 pass of HIST 302 is not before Spring 2022.
  expect_false(any(r$courses$passed[r$courses$student_id == "N-A" & r$courses$term == 202210L]))
  expect_false(any(r$courses$subject_course %in% c("HIST 304", "HIST 305", "HIST 306")))
})

test_that("each student's term reads every course: passed some, passed none, unknown, none tried", {
  r <- get_courses_not_passed(np01$attempts, np01$students, np01$opt)
  st <- r$students %>% dplyr::arrange(student_id, term)
  expect_equal(st$student_id, c("N-A", "N-A", "N-B", "N-C", "N-D", "N-E"))
  expect_equal(st$group, c("close", "close", "credits", "close", "limit", "credits"))
  expect_equal(st$n_tried, c(2L, 3L, 1L, 0L, 0L, 1L))
  expect_equal(st$n_not_passed, c(2L, 2L, 0L, 0L, 0L, 1L))
  # A withdrawal after the deadline is tried and a DFW; an early drop is
  # neither; a course with no grade is unknown, never a DFW.
  expect_equal(st$n_term_tried, c(4L, 2L, 2L, 1L, 0L, 0L))
  expect_equal(st$n_term_passed, c(1L, 1L, 0L, 0L, 0L, 0L))
  expect_equal(st$n_term_dfw, c(3L, 1L, 2L, 1L, 0L, 0L))
  expect_equal(st$n_term_no_grade, c(0L, 0L, 0L, 1L, 0L, 0L))
  expect_equal(st$term_result, c("passed_some", "passed_some", "passed_none", "unknown", "none_tried", NA))
})

test_that("a student is read only when every term before theirs is graded", {
  r <- get_courses_not_passed(np01$attempts, np01$students, np01$opt)
  expect_equal(r$meta$read_to, 202310L)
  expect_equal(r$meta$n_students, 7L)
  expect_equal(r$meta$n_past_graded, 1L)
  expect_false("N-F" %in% r$students$student_id)
})

test_that("with no department named, every course is read", {
  r <- get_courses_not_passed(np01$attempts, np01$students, list(data_edges = np01$opt$data_edges))
  na_fall <- r$students %>% dplyr::filter(student_id == "N-A", term == 202280L)
  expect_equal(na_fall$n_tried, 4L)
  expect_equal(na_fall$n_not_passed, 3L)
  expect_true("MATH 101" %in% r$courses$subject_course)
  expect_false("ANTH 101" %in% r$courses$subject_course)
})

test_that("a missing column, a repeated student-term or no graded edge stops it", {
  expect_error(get_courses_not_passed(dplyr::select(np01$attempts, -department), np01$students, np01$opt),
               "attempts lacks department")
  expect_error(get_courses_not_passed(np01$attempts, dplyr::bind_rows(np01$students, np01$students[1, ]), np01$opt),
               "one row per student and term")
  expect_error(get_courses_not_passed(np01$attempts, np01$students, list(course_dept_code = "HIST")),
               "last_graded")
})
