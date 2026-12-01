# CS01 (fixtures/scenario_tables.R): enrolled students with no degree, by credits earned.

test_that("CS01: each fall's students by credits earned entering it, and where they were a year later", {
  r <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, cs01$opt)
  s <- r$students
  at <- function(id, term) s[s$student_id == id & s$term == term, ]
  expect_equal(nrow(s), 11L)
  expect_equal(c(at("C-A", 202080L)$earned, at("C-A", 202180L)$earned, at("C-B", 202180L)$earned,
                 at("C-B", 202280L)$earned, at("C-K", 202280L)$earned), c(60, 90, 120, 165, 100))
  expect_equal(as.character(c(at("C-A", 202080L)$band, at("C-B", 202180L)$band, at("C-E", 202180L)$band)),
               c("60 to 89", "120 to 134", "150 or more"))
  # Where the credits came from: brought and earned here sum to the total.
  expect_equal(s$elsewhere + s$earned_here, s$earned)
  expect_equal(c(at("C-A", 202180L)$elsewhere, at("C-A", 202180L)$earned_here), c(60, 30))
  # 160 attempted entering the fall: C-E arrived with 170, C-B had attempted 180 by Fall 2022,
  # and C-K arrived with 165 attempted of which 100 were earned.
  expect_setequal(paste(s$student_id, s$term)[s$past_ceiling], c("C-E 202180", "C-B 202280", "C-K 202280"))
  expect_equal(at("C-K", 202280L)$earned, 100)
  # A year later. Fall 2022's next fall is past the edge: no outcome, never "gone".
  expect_equal(s$outcome[order(s$term, s$student_id)],
               c("enrolled", "enrolled", "degree", "gone", "degree", "enrolled", "degree", "gone", NA, NA, NA))
  f21 <- r$by_term[r$by_term$term == 202180L & r$by_term$n > 0L, ]
  expect_equal(as.character(f21$band), c("90 to 104", "120 to 134", "150 or more"))
  expect_equal(f21$n, c(1L, 1L, 2L))
  expect_equal(c(f21$n_degree, f21$n_enrolled, f21$n_gone), c(1L, 0L, 1L, 0L, 1L, 0L, 0L, 0L, 1L))
  expect_equal(r$by_term$n_followed[r$by_term$term == 202280L], rep(0L, 8L))
  # Counted, not placed: C-G holds a degree by Fall 2021 and C-F's record is not whole.
  expect_equal(r$terms$n_enrolled, c(4L, 6L, 3L))
  expect_equal(r$terms$n_prior_degree, c(0L, 1L, 0L))
  expect_equal(r$terms$n_not_readable, c(0L, 1L, 0L))
  expect_equal(r$terms$n_placed, c(4L, 4L, 3L))
  expect_equal(r$terms$followed, c(TRUE, TRUE, FALSE))
})

test_that("CS01: what the students past the line took, by course and campus, beside those near it", {
  r <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, cs01$opt)
  expect_equal(c(r$meta$course_term, r$meta$n_course_students), c(202280, 2))
  # C-B's early drop is not a course taken; C-K is near the line, not past it.
  expect_equal(r$courses$subject_course, c("HIST 301", "HIST 499", "MATH 101"))
  expect_equal(r$courses$campus, c("ABQ", "EA", "ABQ"))
  expect_equal(r$courses$n_students, c(2L, 1L, 1L))
  expect_equal(r$courses$n_own_dept, c(2L, 1L, 0L))
  expect_equal(r$courses$share_pct, c(100, 50, 50))
  expect_equal(r$course_mix$group, c("past", "near"))
  expect_equal(r$course_mix$n_students, c(2L, 1L))
  expect_equal(r$course_mix$n_courses, c(4L, 2L))
  expect_equal(r$course_mix$n_own_dept, c(3L, 1L))
  expect_equal(r$course_mix$n_upper, c(3L, 1L))
  expect_equal(get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts,
                                   utils::modifyList(cs01$opt, list(min_n = 2L)))$courses$subject_course, "HIST 301")
})

test_that("CS01: a fall is read only when every term before it has its grades", {
  # Grades through Fall 2021: Spring 2022 is the first term without them, so
  # Fall 2022's entering credits are not whole and it is not an anchor.
  opt <- cs01$opt
  opt$data_edges$last_graded <- 202180L
  r <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, opt)
  expect_equal(r$terms$term, c(202080L, 202180L))
  expect_equal(r$meta$last_anchor, 202210L)
  # Courses are read in Fall 2021, where the scenario holds no attempts: the
  # groups are still counted, with no course.
  expect_equal(r$meta$course_term, 202180L)
  expect_equal(nrow(r$courses), 0L)
  expect_equal(r$course_mix$n_students, c(3L, 1L))
  expect_equal(r$course_mix$n_courses, c(0L, 0L))
})

test_that("CS01: scope and what the cone refuses", {
  run <- function(...) get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts,
                                           utils::modifyList(cs01$opt, list(...)))
  # The department is the anchor term's: C-B's Fall 2020 is filed under ANTH.
  expect_equal(paste(run(dept_code = "ANTH")$students$student_id, run(dept_code = "ANTH")$students$term), "C-B 202080")
  expect_equal(run(student_level = "GR")$students$student_id, "C-H")
  expect_equal(nrow(run(college = "EN")$students), 0L)
  expect_error(get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, list()),
               "settled, graded and degree edges")
  expect_error(get_credit_standing(dplyr::select(cs01$student_terms, -primary_dept_code), cs01$programs,
                                   cs01$degrees, cs01$attempts, cs01$opt), "lacks primary_dept_code")
  expect_error(get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees,
                                   dplyr::select(cs01$attempts, -department), cs01$opt), "attempts lacks department")
})
