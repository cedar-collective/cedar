# get_dfw_other_course_gaps(): whose students get DFW grades in more of their
# other courses than students with the same GPA who did not take the course.
# WS01's values are worked out in designed_test_data.R.

test_that("WS01: a course's students in their other courses, beside students with the same GPA", {
  opt <- list(term_type = "fall", data_edges = df01_edges, min_n = 3L, min_term_n = 3L)
  o <- get_dfw_other_course_gaps(ws_attempts, ws_student_terms, ws_applicants, opt)
  # MATH 1220: every student with a band takes it, so it has no one to compare with.
  expect_identical(paste(o$courses$campus, o$courses$course), c("ABQ ENGL 1110X", "ABQ PSYC 1110"))
  engl <- o$courses[1, ]
  expect_identical(engl$college, "UC")
  expect_equal(c(engl$n_students, engl$n_other, engl$n_other_fail), c(12, 12, 9))
  expect_equal(c(engl$other_pct, engl$expected_pct, engl$gap_pts, engl$excess), c(75, 25, 50, 6))
  expect_equal(engl$z, 4)
  expect_equal(c(engl$n_terms, engl$n_terms_read, engl$n_terms_worse), c(3, 3, 3))
  expect_true(engl$more)
  expect_false(engl$less)
  # PSYC 1110 is read only where F5 and F6 share a cell with F1-F4: no gap,
  # and two students a fall read no term.
  psyc <- o$courses[2, ]
  expect_equal(c(psyc$n_students, psyc$other_pct, psyc$expected_pct, psyc$gap_pts), c(6, 50, 50, 0))
  expect_equal(psyc$n_terms_read, 0)
  expect_false(psyc$more || psyc$less)
  engl_terms <- o$by_term[o$by_term$course == "ENGL 1110X", ]
  expect_equal(engl_terms$gap_pts, rep(50, 3))
  expect_true(all(engl_terms$read))
  expect_equal(c(o$meta$n_student_terms, o$meta$n_no_band, o$meta$n_alone), c(75, 3, 0))
})

test_that("WS01: a course is held only beyond chance and in most terms", {
  opt <- list(term_type = "fall", data_edges = df01_edges, min_n = 3L, min_term_n = 3L)
  stricter <- get_dfw_other_course_gaps(ws_attempts, ws_student_terms, ws_applicants, utils::modifyList(opt, list(z_min = 4.5)))
  expect_false(stricter$courses$more[stricter$courses$course == "ENGL 1110X"])
  # Four students a fall: with five needed, no term is read and none holds.
  unread <- get_dfw_other_course_gaps(ws_attempts, ws_student_terms, ws_applicants, utils::modifyList(opt, list(min_term_n = 5L)))
  expect_equal(unread$courses$n_terms_read[unread$courses$course == "ENGL 1110X"], 0)
  expect_false(unread$courses$more[unread$courses$course == "ENGL 1110X"])
})

test_that("WS01: a college lists its own courses, its students' other courses every college's", {
  opt <- list(term_type = "fall", data_edges = df01_edges, min_n = 3L, min_term_n = 3L)
  uc <- get_dfw_other_course_gaps(ws_attempts, ws_student_terms, ws_applicants, c(opt, list(college = "UC")))
  expect_identical(uc$courses$course, "ENGL 1110X")
  # Its students' other course is Arts and Sciences' MATH 1220, still read.
  expect_equal(uc$courses$other_pct, 75)
  as <- get_dfw_other_course_gaps(ws_attempts, ws_student_terms, ws_applicants, c(opt, list(college = "AS")))
  expect_identical(as$courses$course, "PSYC 1110")
})
