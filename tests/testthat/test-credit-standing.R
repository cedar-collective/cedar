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
  # Of that, attempted here: all of C-B's, none of C-K's.
  expect_equal(c(at("C-B", 202280L)$attempted_here, at("C-K", 202280L)$attempted_here), c(180, 0))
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

test_that("CS01: what each group's students took, by course and campus", {
  # As the scenario stands, C-I has the credits in Fall 2022 and C-B and C-K
  # are past the ceiling; no one is close.
  r <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, cs01$opt)
  expect_equal(r$meta$course_term, 202280)
  expect_equal(paste(r$courses$group, r$courses$subject_course),
               c("credits HIST 301", "credits HIST 499", "limit HIST 301", "limit MATH 101"))
  expect_equal(r$courses$n_students, c(1L, 1L, 2L, 2L))
  expect_equal(r$course_mix$group, c("credits", "limit"))
  expect_equal(r$course_mix$n_students, c(1L, 2L))
  expect_equal(r$course_mix$n_courses, c(2L, 4L))
  # With no plans given no plan is read, and no plan figure is a zero.
  expect_false(r$meta$plans_read)
  expect_true(all(is.na(r$course_mix$n_plan_students)) && all(is.na(r$courses$n_other_named)))
  expect_true(is.na(r$meta$n_plan_codes) && is.na(r$meta$n_plan_codes_new))
  # With the ceiling out of reach no one is past it, so the groups are read
  # on earned credits alone: C-K is close, C-B and C-I have the credits.
  high <- utils::modifyList(cs01$opt, list(ceiling = 200))
  r <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, high)
  expect_equal(r$course_mix$group, c("close", "credits"))
  # C-B's early drop is not a course taken.
  credits <- r$courses[r$courses$group == "credits", ]
  expect_equal(credits$subject_course, c("HIST 301", "HIST 499", "MATH 101"))
  expect_equal(credits$campus, c("ABQ", "EA", "ABQ"))
  expect_equal(credits$n_students, c(2L, 1L, 1L))
  expect_equal(credits$n_own_dept, c(2L, 1L, 0L))
  expect_equal(credits$share_pct, c(100, 50, 50))
  # C-K withdrew late from MATH 101: still a course taken.
  expect_equal(r$courses$subject_course[r$courses$group == "close"], c("HIST 301", "MATH 101"))
  expect_equal(r$course_mix$n_students, c(1L, 2L))
  expect_equal(r$course_mix$n_courses, c(2L, 4L))
  expect_equal(r$course_mix$n_own_dept, c(1L, 3L))
  expect_equal(r$course_mix$n_upper, c(1L, 3L))
  # A course is listed at min_n of its group's students.
  two <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts,
                             utils::modifyList(high, list(min_n = 2L)))$courses
  expect_equal(paste(two$group, two$subject_course), "credits HIST 301")
})

test_that("CS01: what they took, against their own degree plan", {
  # C-B and C-I are declared in History's B.A., whose plan names HIST 301 and
  # MATH 101; C-K's program has no plan on file. With the ceiling out of
  # reach C-K is close and C-B and C-I have the credits.
  high <- utils::modifyList(cs01$opt, list(ceiling = 200))
  r <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, high,
                           plan_courses = cs01$plan_courses)
  expect_true(r$meta$plans_read)
  mix <- r$course_mix
  expect_equal(mix$group, c("close", "credits"))
  # C-K, with no plan on file, is in the courses and in no plan figure.
  expect_equal(mix$n_courses, c(2L, 4L))
  expect_equal(mix$n_plan_students, c(0L, 2L))
  expect_equal(mix$n_plan_took, c(0L, 2L))
  expect_equal(mix$n_plan_courses, c(0L, 4L))
  # The plan names C-B's two courses and C-I's HIST 301. HIST 499 is not
  # named and is in C-I's own department: all four are toward the major.
  expect_equal(mix$n_in_plan, c(0L, 3L))
  expect_equal(mix$n_toward, c(0L, 4L))
  expect_equal(mix$n_none_toward, c(0L, 0L))
  credits <- r$courses[r$courses$group == "credits", ]
  expect_equal(credits$subject_course, c("HIST 301", "HIST 499", "MATH 101"))
  # A course's students in parts that do not overlap. History's two courses
  # are in their takers' own department, so no other major is read against a
  # plan; MATH 101 is not in C-B's, whose plan names it.
  expect_equal(credits$n_own_dept, c(2L, 1L, 0L))
  expect_equal(credits$n_other_with_plan, c(0L, 0L, 1L))
  expect_equal(credits$n_other_named, c(0L, 0L, 1L))
  expect_equal(r$courses$n_other_with_plan[r$courses$group == "close"], c(0L, 0L))
  # Every course the plans name was taught that term. A plan that names a
  # course by a number it was never taught under (HIST 301 renumbered since,
  # the renumbering not on record) has one no student could have taken.
  expect_equal(c(r$meta$n_plan_codes, r$meta$n_plan_codes_new), c(3L, 0L))
  renumbered <- rbind(cs01$plan_courses, data.frame(program_code = "BA-HIST-AS", subject_course = "HIST 3010"))
  since <- get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, high,
                               plan_courses = renumbered)
  expect_equal(c(since$meta$n_plan_codes, since$meta$n_plan_codes_new), c(4L, 1L))
  expect_equal(since$courses, r$courses)
  # Here C-I is filed under Anthropology and declared in its B.A., whose plan
  # names ANTH 101 alone: neither of C-I's History courses is named or their
  # own department's, so C-I took nothing toward the major.
  st <- cs01$student_terms
  st$primary_dept_code[st$student_id == "C-I" & st$term == 202280L] <- "ANTH"
  programs <- cs01$programs
  programs$program_code[programs$student_id == "C-I"] <- "BA-ANTH-AS"
  moved <- get_credit_standing(st, programs, cs01$degrees, cs01$attempts, high,
                               plan_courses = cs01$plan_courses)$course_mix
  expect_equal(moved$n_own_dept, c(1L, 1L))
  expect_equal(moved$n_in_plan, c(0L, 2L))
  expect_equal(moved$n_toward, c(0L, 2L))
  expect_equal(moved$n_none_toward, c(0L, 1L))
  # A plan is found through the declarations of the term the courses were
  # taken in: here they are filed under the fall before, and none is read.
  earlier <- cs01$programs
  earlier$term <- 202180L
  expect_equal(get_credit_standing(cs01$student_terms, earlier, cs01$degrees, cs01$attempts, high,
                                   plan_courses = cs01$plan_courses)$course_mix$n_plan_students, c(0L, 0L))
  expect_error(get_credit_standing(cs01$student_terms, dplyr::select(cs01$programs, -program_code), cs01$degrees,
                                   cs01$attempts, high, plan_courses = cs01$plan_courses),
               "programs lacks program_code")
  expect_error(get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, high,
                                   plan_courses = tibble::tibble(program_code = "BA-HIST-AS")),
               "plan_courses lacks subject_course")
})

test_that("CS01: what each group's students took, major by major", {
  # With the ceiling out of reach C-K is close and C-B and C-I have the
  # credits, all History majors as the scenario stands. Here C-I is filed
  # under Anthropology in Fall 2022, so each major has one student with the
  # credits.
  st <- cs01$student_terms
  st$primary_major_code[st$student_id == "C-I" & st$term == 202280L] <- "ANTH"
  opt <- utils::modifyList(cs01$opt, list(ceiling = 200, min_major_n = 1L))
  r <- get_credit_standing(st, cs01$programs, cs01$degrees, cs01$attempts, opt)
  # The pooled list is the same as before: C-K's two, then HIST 301 twice.
  expect_equal(r$courses$n_students, c(1L, 1L, 2L, 1L, 1L))
  by <- r$courses_by_major
  expect_equal(paste(by$primary_major_code, by$group),
               c("ANTH credits", "ANTH credits", "HIST close", "HIST close", "HIST credits", "HIST credits"))
  expect_equal(by$subject_course, c("HIST 301", "HIST 499", "HIST 301", "MATH 101", "HIST 301", "MATH 101"))
  expect_equal(by$campus, c("ABQ", "EA", "ABQ", "ABQ", "ABQ", "ABQ"))
  expect_equal(by$n_students, rep(1L, 6L))
  # A share is of the major's own students in the group.
  expect_equal(by$share_pct, rep(100, 6L))
  mix <- r$course_mix_by_major
  expect_equal(paste(mix$primary_major_code, mix$group), c("ANTH credits", "HIST close", "HIST credits"))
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
  # C-A is close, C-B and C-C have the credits, and C-E is past the ceiling.
  expect_equal(r$course_mix$group, c("close", "credits", "limit"))
  expect_equal(r$course_mix$n_students, c(1L, 2L, 1L))
  expect_equal(r$course_mix$n_courses, c(0L, 0L, 0L))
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
