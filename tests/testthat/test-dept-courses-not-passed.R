# DN01 (fixtures/scenario_tables.R): a department's courses its majors in the
# three groups have not passed (R/features/dept-courses-not-passed.R).

context("Dept courses not passed")

test_that("the majors in the groups now, by group, and how many carry a department course not passed", {
  p <- build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts, dn01$opt)
  expect_equal(p$meta$now_term, 202280L)
  expect_equal(p$now$group, GRADUATION_GROUPS$group)
  expect_equal(p$now$n, c(0L, 1L, 2L))
  # C-I carries HIST 301 and C-B carries HIST 310; C-I's ANTH 101 is another
  # department's, and C-B passed HIST 301 after failing it.
  expect_equal(p$now$n_carrying, c(0L, 1L, 1L))
  expect_equal(p$meta$n_now_carrying, 2L)
})

test_that("a year later, the majors carrying one are set against those carrying none", {
  p <- build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts, dn01$opt)
  y <- p$year_later
  expect_equal(p$meta$followed_term, 202180L)
  expect_equal(y$carrying, c(TRUE, FALSE))
  # C-E and C-B carried one into Fall 2021; C-B had passed it by Fall 2022.
  expect_equal(y$n_followed, c(2L, 2L))
  expect_equal(y$n_gone, c(1L, 0L))
  expect_equal(y$n_degree, c(0L, 2L))
  expect_equal(y$n_enrolled, c(1L, 0L))
  # Under the floor no share is given.
  expect_true(all(is.na(y$gone_pct)))
  low <- build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts, c(dn01$opt, list(min_n = 1L)))
  expect_equal(low$year_later$gone_pct, c(50, 0))
})

test_that("the last term of the majors who left, by group, beside the followed fall's own term", {
  p <- build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts, c(dn01$opt, list(min_n = 1L)))
  lt <- p$last_term
  expect_equal(lt$group, GRADUATION_GROUPS$group)
  expect_equal(lt$n_left, c(2L, 1L, 1L))
  expect_equal(lt$n_passed_some, c(0L, 1L, 0L))
  expect_equal(lt$n_passed_none, c(1L, 0L, 1L))
  # X-A's last term holds a course with no grade: unknown, in no share.
  expect_equal(lt$n_unknown, c(1L, 0L, 0L))
  expect_equal(lt$passed_none_pct, c(100, 0, 100))
  ft <- p$followed_term_result
  expect_equal(c(ft$n_students, ft$n_passed_some, ft$n_passed_none, ft$n_none_tried), c(4L, 1L, 1L, 2L))
  expect_equal(ft$passed_none_pct, 50)
})

test_that("the course list is keyed on course and campus and lists what min_list majors carry", {
  p <- build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts,
                                     c(dn01$opt, list(min_list = 1L, min_n = 1L)))
  courses <- p$courses
  # HIST 301 on ABQ was taken by two majors now and passed by both, and HIST
  # 340 by C-B, carried into Fall 2021 and passed by Fall 2022: not listed.
  expect_equal(courses$subject_course, c("HIST 301", "HIST 310", "HIST 201L", "HIST 1101"))
  expect_equal(courses$campus, c("EA", "ABQ", "ABQ", "ABQ"))
  expect_equal(courses$n_now, c(1L, 1L, 0L, 0L))
  expect_equal(courses$n_tried_now, c(1L, 1L, 0L, 0L))
  expect_equal(courses$not_passed_pct, c(100, 100, NA, NA))
  # X-B and X-A carried HIST 201L into their last term; X-J failed it in theirs.
  expect_equal(courses$n_left, c(0L, 0L, 2L, 1L))
  expect_equal(p$meta$n_courses_now, 2L)
  standard <- build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts, dn01$opt)
  expect_equal(nrow(standard$courses), 0L)
})

test_that("the cards' numbers: shares of whole counts, the gap, and a group's row only past the floor", {
  p <- build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts, c(dn01$opt, list(min_n = 1L)))
  f <- dept_courses_not_passed_findings(p)
  expect_equal(c(f$now$n, f$now$n_carrying), c(3L, 2L))
  expect_equal(f$now$meters$label, GRADUATION_GROUPS$label[2:3])
  expect_equal(f$now$meters$share, c(1, 0.5))
  expect_true(f$year_later$compared)
  expect_equal(f$year_later$meters$share, c(0.5, 0))
  # 1 of 2 against 0 of 2: the gap leads with its ± after it, two standard errors.
  expect_identical(f$year_later$gap_figure, fmt_points(50, chance = 200 * sqrt(0.25 / 2)))
  expect_equal(c(f$last_term$n_judged, f$last_term$n_passed_none), c(3L, 2L))
  expect_equal(f$last_term$meters$share, c(1, 0, 1, 0.5))
  expect_false(dept_courses_not_passed_findings(
    build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts, dn01$opt))$year_later$compared)
})

test_that("the text preview", {
  testthat::local_edition(3)
  p <- build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts,
                                     c(dn01$opt, list(min_list = 1L, min_n = 1L)))
  expect_snapshot(writeLines(format_dept_courses_not_passed(p)))
})

test_that("a department with no major in the groups has nothing to list", {
  standing <- dn01$standing
  standing$students$group <- NA_character_
  exit <- dn01$exit
  exit$students$group <- NA_character_
  p <- build_dept_courses_not_passed(standing, exit, dn01$attempts, dn01$opt)
  expect_equal(p$now$n, c(0L, 0L, 0L))
  expect_equal(p$year_later$n_followed, c(0L, 0L))
  expect_equal(p$last_term$n_left, c(0L, 0L, 0L))
  expect_equal(nrow(p$courses), 0L)
})

test_that("one department, and both sides' students, are required", {
  expect_error(build_dept_courses_not_passed(dn01$standing, dn01$exit, dn01$attempts, list(data_edges = dn01$opt$data_edges)),
               "one department")
  expect_error(build_dept_courses_not_passed(list(), dn01$exit, dn01$attempts, dn01$opt), "standing")
  expect_error(build_dept_courses_not_passed(dn01$standing, list(), dn01$attempts, dn01$opt), "exit")
})
