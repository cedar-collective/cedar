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
  # Attempted entering the fall, here and elsewhere: what the ceiling reads.
  # C-B had attempted 180 here and earned 165; C-K attempted 165 elsewhere and earned 100.
  expect_equal(c(at("C-B", 202280L)$attempted, at("C-K", 202280L)$attempted, at("C-E", 202180L)$attempted),
               c(180, 165, 170))
  expect_equal(c(at("C-B", 202280L)$attempted - at("C-B", 202280L)$earned,
                 at("C-K", 202280L)$attempted - at("C-K", 202280L)$earned), c(15, 65))
  expect_true(all(s$attempted >= s$earned))
  # The one of the three groups each student's credits put them in: under 90
  # earned is none; past the ceiling is the third whatever was earned (C-K, at
  # 100 earned, is not close to a degree; C-B and C-E are not counted as
  # having the credits).
  expect_equal(s$group[order(s$term, s$student_id)],
               c(NA, NA, NA, NA, "close", "credits", "credits", "limit", "limit", "credits", "limit"))
  # Each fall's students in each group, every group a row in every fall.
  g <- r$by_group
  expect_equal(g$term, rep(c(202080L, 202180L, 202280L), each = 3L))
  expect_equal(g$group, rep(c("close", "credits", "limit"), times = 3L))
  expect_equal(g$n, c(0L, 0L, 0L, 1L, 2L, 1L, 0L, 1L, 2L))
  expect_equal(g$n_followed, c(0L, 0L, 0L, 1L, 2L, 1L, 0L, 0L, 0L))
  expect_equal(g$n_degree, c(0L, 0L, 0L, 1L, 1L, 0L, 0L, 0L, 0L))
  expect_equal(g$n_enrolled, c(0L, 0L, 0L, 0L, 1L, 0L, 0L, 0L, 0L))
  expect_equal(g$n_gone, c(0L, 0L, 0L, 0L, 0L, 1L, 0L, 0L, 0L))
  # A year later. Fall 2022's next fall is past the edge: no outcome, never "gone".
  expect_equal(s$outcome[order(s$term, s$student_id)],
               c("enrolled", "enrolled", "degree", "gone", "degree", "enrolled", "degree", "gone", NA, NA, NA))
  f21 <- r$by_term[r$by_term$term == 202180L & r$by_term$n > 0L, ]
  expect_equal(as.character(f21$band), c("90 to 104", "120 to 134", "150 or more"))
  expect_equal(f21$n, c(1L, 1L, 2L))
  expect_equal(c(f21$n_degree, f21$n_enrolled, f21$n_gone), c(1L, 0L, 1L, 0L, 1L, 0L, 0L, 0L, 1L))
  expect_equal(r$by_term$n_followed[r$by_term$term == 202280L], rep(0L, 8L))
  # Counted, not placed: C-G holds a degree by Fall 2021, C-F's and C-M's
  # records are not whole, and C-L, new in Fall 2022, has nothing on record of
  # credit from elsewhere.
  expect_equal(r$terms$n_enrolled, c(4L, 7L, 4L))
  expect_equal(r$terms$n_prior_degree, c(0L, 1L, 0L))
  expect_equal(r$terms$n_not_readable, c(0L, 2L, 1L))
  # C-F's and C-M's records began before the class lists: counted apart from
  # C-L. Of the two, C-M already has 100 earned credits on record (in a group
  # for certain); C-F has none on record entering the fall.
  expect_equal(r$terms$n_before_records, c(0L, 2L, 0L))
  expect_equal(r$terms$n_before_records_far, c(0L, 1L, 0L))
  expect_equal(r$meta$records_begin, 202080L)
  expect_equal(r$terms$n_placed, c(4L, 4L, 3L))
  expect_equal(r$terms$followed, c(TRUE, TRUE, FALSE))
})

test_that("CS01: what the students with the credits took, by course and campus, beside those close to a degree", {
  # As the scenario stands, C-B and C-K are past the ceiling in Fall 2022 and
  # are in neither set: C-I alone has the credits, and no one is close.
  r <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, cs01$opt)
  expect_equal(c(r$meta$course_term, r$meta$n_course_students), c(202280, 1))
  expect_equal(r$courses$subject_course, c("HIST 301", "HIST 499"))
  expect_equal(r$courses$n_students, c(1L, 1L))
  expect_equal(r$course_mix$group, "past")
  expect_equal(c(r$course_mix$n_students, r$course_mix$n_courses), c(1L, 2L))
  # With the ceiling out of reach no one is past it, so the two sets are read
  # on earned credits alone: C-B and C-I have the credits, C-K is close.
  high <- utils::modifyList(cs01$opt, list(ceiling = 200))
  r <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, high)
  expect_equal(c(r$meta$course_term, r$meta$n_course_students), c(202280, 2))
  # C-B's early drop is not a course taken; C-K is close, not past the line.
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
                                   utils::modifyList(high, list(min_n = 2L)))$courses$subject_course, "HIST 301")
})

test_that("CS01: what the students with the credits took, major by major", {
  # With the ceiling out of reach C-B and C-I have the credits and C-K is
  # close, all History majors as the scenario stands. Here C-I is filed under
  # Anthropology in Fall 2022, so each major has one student past the line.
  st <- cs01$student_terms
  st$primary_major_code[st$student_id == "C-I" & st$term == 202280L] <- "ANTH"
  opt <- utils::modifyList(cs01$opt, list(ceiling = 200, min_major_n = 1L))
  r <- get_credit_standing(st, cs01$programs, cs01$degrees, cs01$attempts, opt)
  # The pooled list is the same as before: two students, HIST 301 twice.
  expect_equal(r$courses$n_students, c(2L, 1L, 1L))
  by <- r$courses_by_major
  expect_equal(by$primary_major_code, c("ANTH", "ANTH", "HIST", "HIST"))
  expect_equal(by$subject_course, c("HIST 301", "HIST 499", "HIST 301", "MATH 101"))
  expect_equal(by$campus, c("ABQ", "EA", "ABQ", "ABQ"))
  expect_equal(by$n_students, c(1L, 1L, 1L, 1L))
  # A share is of the major's own students past the line.
  expect_equal(by$share_pct, c(100, 100, 100, 100))
  mix <- r$course_mix_by_major
  expect_equal(paste(mix$primary_major_code, mix$group), c("ANTH past", "HIST past", "HIST near"))
  expect_equal(mix$n_students, c(1L, 1L, 1L))
  # C-B's early drop is not a course taken; C-K (close) took two.
  expect_equal(mix$n_courses, c(2L, 2L, 2L))
  expect_equal(r$meta$min_major_n, 1L)
  # A course is listed under a major at min_major_n of its students: none at two.
  two <- get_credit_standing(st, cs01$programs, cs01$degrees, cs01$attempts, utils::modifyList(opt, list(min_major_n = 2L)))
  expect_equal(nrow(two$courses_by_major), 0L)
  expect_equal(nrow(two$course_mix_by_major), 3L)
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
  # C-B and C-C have the credits and C-A is close; C-E, past the ceiling, is in neither.
  expect_equal(r$course_mix$n_students, c(2L, 1L))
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
