# The Course Pairs page's payloads and what it draws
# (R/features/course-pairs.R, R/features/course-pairs-view.R) over
# get_course_pair_dfw(). PD02 and PG01 are in fixtures/scenario_tables.R; the
# cone's own figures are tested in test-course-pair-dfw.R.

test_that("PD02: the page lists the pairs beyond its bar, each on its side, and says which still hold", {
  opt <- list(campus = "ABQ", term_type = "fall", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L)
  p <- build_course_pairs(pd02$attempts, pd02$student_terms, pd02$applicants, c(opt, list(students = "all")))
  expect_s3_class(p, "course_pairs")
  expect_equal(p$meta$z_min, COURSE_PAIRS_Z_MIN)
  # Ten pairs are read; three are beyond three standard errors and the rest
  # (ENGL 220, PHYS 160, the lab's and MATH 162's own) are not listed.
  expect_equal(p$n_pairs_read, 10L)
  expect_equal(p$n_by_chance, stats::pnorm(-3) * 10)
  expect_identical(paste(p$pairs$course, p$pairs$other_course),
                   c("CHEM 121 MATH 162", "CHEM 121 STAT 145", "CHEM 121L STAT 145"))
  expect_identical(p$pairs$side, c("more", "less", "less"))
  expect_equal(p$summary$n_pairs, c(1L, 2L))
  expect_equal(p$summary$n_courses, c(1L, 2L))
  # 18 took both at 66.7% against 18.3%: 8.7 DFW grades beyond expected.
  expect_equal(p$pairs$n_beyond[[1]], 18 * (12 / 18 - 3.3 / 18))
  expect_identical(unique(paste(p$by_term$course, p$by_term$other_course)),
                   c("CHEM 121 MATH 162", "CHEM 121 STAT 145", "CHEM 121L STAT 145"))
  expect_equal(unlist(p$totals), c(n_courses = 6, n_graded = 174, n_read = 162, n_first_term = 57, n_continuing = 105,
                                   n_invalid = 12, n_dfw = 42, n_dfw_passed_none = 18, n_pairs_small = 2))
  expect_equal(course_pairs_passed_none_pct(p), 100 * 18 / 42)
  # No listed pair's other course has enough else to set it against (PD02's
  # usual is read in test-course-pair-dfw.R): unknown, and counted.
  expect_true(all(is.na(p$pairs$beyond_usual)))
  expect_equal(c(p$summary$n_beyond_usual, p$summary$n_usual_unknown), c(0L, 0L, 1L, 2L))

  # With first-term students beside them MATH 162 holds without M1 (9 of 15
  # against 2.7); among continuing students alone it does not (two a fall).
  expect_identical(p$pairs$holds, c(TRUE, TRUE, TRUE))
  continuing <- build_course_pairs(pd02$attempts, pd02$student_terms, pd02$applicants, c(opt, list(students = "continuing")))
  math <- filter(continuing$pairs, other_course == "MATH 162")
  expect_identical(c(math$side, as.character(math$holds)), c("more", "FALSE"))
  expect_equal(filter(continuing$summary, side == "more")$n_hold, 0L)
  # At the page's own sizes none of PD02's pairs has 30 students.
  page <- build_course_pairs(pd02$attempts, pd02$student_terms, pd02$applicants,
                             list(campus = "ABQ", term_type = "fall", data_edges = pd01_edges))
  expect_equal(c(page$n_pairs_read, nrow(page$pairs), page$summary$n_pairs), c(0, 0, 0, 0))
})

test_that("PD03: each list says which pairs go past the other course's students' usual", {
  p <- build_course_pairs(pd03$attempts, pd03$student_terms, NULL, list(
    students = "continuing", campus = "ABQ", term_type = "fall", data_edges = pd01_edges))
  # The cone's figures (test-course-pair-dfw.R), carried to the lists: on
  # each side the HIST 110 pair is past its usual and the other two are not.
  more <- course_pairs_table(p, "more")
  expect_identical(paste(more$course, more$other_course),
                   c("HIST 110 ENGL 110X", "MATH 120 ENGL 110X", "PSYC 110 ENGL 110X"))
  expect_equal(more$dfw_usual_pct, c(40, 60, 60))
  expect_equal(more$beyond_usual_pts, c(40, -20, -20))
  expect_identical(more$past_usual, c("Yes", "No", "No"))
  less <- course_pairs_table(p, "less")
  expect_equal(less$beyond_usual_pts, c(-40, 10, 10))
  expect_identical(less$past_usual, c("Yes", "No", "No"))
  expect_equal(course_pairs_findings(p)$n_both, c(1L, 1L))
  expect_equal(p$summary$n_usual_unknown, c(0L, 0L))
  bars <- prepare_course_pairs_range_plot_data(p, "more")
  expect_equal(bars$dfw_usual_pct, c(40, 60, 60))
})

test_that("PS01: the cards' second step counts the pairs that pass both checks, not either one", {
  s <- course_pairs_summary(ps01)
  expect_identical(s$side, c("more", "less"))
  expect_equal(s$n_pairs, c(4L, 1L))
  expect_equal(s$n_courses, c(4L, 1L))
  expect_equal(s$n_hold, c(3L, 1L))
  expect_equal(s$n_beyond_usual, c(2L, 1L))
  expect_equal(s$n_both, c(1L, 1L))
  expect_equal(s$n_usual_unknown, c(1L, 0L))
  # The steps narrow: no side passes both more often than it passes either.
  expect_true(all(s$n_both <= pmin(s$n_hold, s$n_beyond_usual)))
  # A side with no listed pair is still a row, of zeros.
  none <- course_pairs_summary(ps01[ps01$side == "more", ])
  expect_equal(unlist(none[none$side == "less", -1]), c(n_pairs = 0L, n_hold = 0L, n_courses = 0L, n_beyond_usual = 0L,
                                                         n_both = 0L, n_usual_unknown = 0L))
  expect_error(course_pairs_summary(ps01[, c("side", "campus", "course", "holds")]), "needs beyond_usual")
})

test_that("PD02: the page's tables and picker arrange what the payload holds", {
  p <- build_course_pairs(pd02$attempts, pd02$student_terms, pd02$applicants, list(
    students = "all", campus = "ABQ", term_type = "fall", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L))
  more <- course_pairs_table(p, "more")
  expect_identical(names(more), c("course", "other_course", "campus", "n_student_terms", "terms", "dfw_with_pct",
                                  "dfw_expected_pct", "gap_pts", "chance_pts", "n_beyond", "dfw_usual_pct", "beyond_usual_pts",
                                  "past_usual", "passed_none_pct", "gap_rest_pts", "holds"))
  expect_identical(c(more$terms, more$holds, more$past_usual), c("3 of 3", "Yes", "—"))
  expect_equal(c(more$passed_none_pct, more$gap_rest_pts), c(25, 42))
  less <- course_pairs_table(p, "less")
  expect_identical(less$other_course, c("STAT 145", "STAT 145"))
  # Fewer than expected, as a count: 12 students at 75 and at 66.7 points.
  expect_equal(less$n_beyond, c(9, 8))
  # How far chance alone could move each gap: two standard errors of the rate
  # its students would have had at the expected rate. A listed gap is larger.
  expect_equal(less$chance_pts, 200 * sqrt(less$dfw_expected_pct / 100 * (1 - less$dfw_expected_pct / 100) / less$n_student_terms))
  expect_true(all(abs(c(more$gap_pts, less$gap_pts)) > c(more$chance_pts, less$chance_pts)))

  # A list's chart: its first pairs, in its order, each with its two rates.
  bars <- prepare_course_pairs_range_plot_data(p, "less")
  expect_identical(bars$row, c("CHEM 121 with STAT 145 (ABQ)", "CHEM 121L with STAT 145 (ABQ)"))
  expect_equal(bars$dfw_with_pct, less$dfw_with_pct)
  expect_equal(bars$dfw_expected_pct, less$dfw_expected_pct)
  expect_identical(bars$gap, fmt_points(less$gap_pts))
  expect_identical(bars$holds, c(TRUE, TRUE))
  expect_identical(prepare_course_pairs_range_plot_data(p, "less", n = 1L)$row, "CHEM 121 with STAT 145 (ABQ)")
  expect_error(prepare_course_pairs_range_plot_data(p, "both"), "side is one of")
  expect_error(plot_course_pairs_ranges(bars[0, ], "less"), "needs a row")
  expect_error(plot_course_pairs_ranges(bars, "both"), "side is one of")
  expect_identical(less$terms, c("3 of 3", "3 of 3"))
  expect_error(course_pairs_table(p, "both"), "side is one of")

  choices <- course_pair_choices(p)
  expect_identical(names(choices), unname(COURSE_PAIRS_SIDES))
  expect_identical(names(choices[[1]]), "CHEM 121 with MATH 162 (ABQ)")
  expect_identical(course_pair_from_key(choices[[2]][[2]]),
                   list(campus = "ABQ", course = "CHEM 121L", other_course = "STAT 145"))
  expect_null(course_pair_from_key("CHEM 121"))
  # A side with no pair on it is not offered: first-term students alone list
  # one pair, on the higher side, and the page's own sizes list none.
  first_term <- build_course_pairs(pd02$attempts, pd02$student_terms, pd02$applicants, list(
    students = "first_term", campus = "ABQ", term_type = "fall", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L))
  expect_identical(first_term$pairs$side, "more")
  expect_identical(names(course_pair_choices(first_term)), unname(COURSE_PAIRS_SIDES[["more"]]))
  none <- build_course_pairs(pd02$attempts, pd02$student_terms, pd02$applicants,
                             list(campus = "ABQ", term_type = "fall", data_edges = pd01_edges))
  expect_length(course_pair_choices(none), 0L)
  expect_equal(course_pairs_findings(p)$n_hold, c(1L, 2L))
  expect_error(course_pairs_table(list(), "more"), "not a Course Pairs payload")
})

test_that("PG01: a student-term's group is what its declarations say, where anything is on file", {
  g <- student_term_group_tables(pg01)
  expect_identical(names(g), names(STUDENT_GROUP_DIMENSIONS))
  expect_identical(g$pell$group, c("Pell eligible", "Not Pell eligible"))
  expect_identical(c(g$first_gen$student_id, g$first_gen$group), c("PG01-S1", "Not first generation"))
  expect_identical(c(g$gender$student_id, g$gender$group), c("PG01-S1", "Female"))
  # S1's race is blank on its first row and on file on its second.
  expect_identical(g$race$group, c("Hispanic", "White"))
  expect_error(student_term_group_tables(select(pg01, -gender)), "gender")
})

test_that("PD02: a picked pair is read term by term, by group and with a third course", {
  opt <- list(course = "CHEM 121", other_course = "MATH 162", campus = "ABQ", students = "continuing",
              term_type = "fall", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L, group_min_n = 5L)
  d <- build_course_pair_detail(pd02$attempts, pd02$student_terms, pd02$applicants, list(pell = pd02$groups), opt)
  expect_s3_class(d, "course_pair_detail")
  expect_identical(d$pair$side, "more")
  expect_equal(c(d$pair$dfw_with_pct, d$pair$dfw_expected_pct), c(100 * 6 / 9, 20))

  # The groups are read however small; one under group_min_n shows nothing.
  expect_identical(d$groups$group, c("yes", "no"))
  expect_equal(d$groups$n_student_terms, c(6L, 3L))
  expect_identical(d$groups$shown, c(TRUE, FALSE))
  expect_equal(c(d$no_group$n_no_group, d$no_group$n_read), c(3L, 33L))
  by_group <- course_pair_group_table(d)
  expect_identical(by_group$dimension, rep("Pell eligibility", 2))
  expect_identical(by_group$took_both, c("6", "fewer than 5"))
  expect_equal(by_group$gap_pts, c(50, NA))
  # The group shown has its chance, two standard errors at its expected rate
  # for its 6 students; the one too small has none.
  e <- by_group$dfw_expected_pct[[1]] / 100
  expect_equal(by_group$chance_pts, c(200 * sqrt(e * (1 - e) / 6), NA))
  expect_identical(by_group$beyond, c(50 > by_group$chance_pts[[1]], NA))

  third <- course_pair_third_table(d)
  # 50% of 6 against 33.3% expected: well within the ±38.5 points chance alone could move it.
  expect_identical(third$third_course, "PHYS 160")
  expect_equal(third$chance_pts, 200 * sqrt((1 / 3) * (2 / 3) / 6))
  expect_false(third$beyond)
  expect_equal(c(third$n_student_terms, third$dfw_with_pct, third$dfw_expected_pct), c(6, 50, 100 * 2 / 6))

  lines <- prepare_course_pair_term_plot_data(d)
  expect_identical(levels(lines$line), c("With MATH 162", "Similar students without it"))
  expect_equal(lines$pct, c(rep(100 * 2 / 3, 3), rep(20, 3)))
  expect_identical(lines$everyone, rep(c(FALSE, TRUE), each = 3))
  figure <- course_pair_term_takeaway(d)
  expect_equal(c(figure$term, figure$value), c(202280, 100 * 2 / 3 - 20))
  expect_identical(course_pair_term_table(d)$in_line, rep("Yes", 3))
  # 2 of 3 against 20%: two standard errors at the expected rate.
  terms <- course_pair_term_table(d)
  expect_equal(terms$chance_pts, rep(200 * sqrt(0.2 * 0.8 / 3), 3))
  # The card's gap has its ± after it, in the unit's place.
  expect_identical(c(figure$figure, figure$unit),
                   c(fmt_points(100 * 2 / 3 - 20, unit = FALSE), sprintf("\u00b1 %.1f points", terms$chance_pts[[3]])))
  expect_null(figure$chance)
  # Under the page's own five a term, no term of PD02's three students counts.
  few <- build_course_pair_detail(pd02$attempts, pd02$student_terms, pd02$applicants, list(),
                                  utils::modifyList(opt, list(min_term_n = 5L)))
  expect_equal(nrow(prepare_course_pair_term_plot_data(few)), 0L)
  expect_null(course_pair_term_takeaway(few))
  expect_identical(course_pair_term_table(few)$in_line, rep("No: fewer than 5 took both", 3))

  expect_error(build_course_pair_detail(pd02$attempts, pd02$student_terms, pd02$applicants, list(),
                                        utils::modifyList(opt, list(other_course = "HIST 101"))), "is not read with HIST 101")
  expect_error(build_course_pair_detail(pd02$attempts, pd02$student_terms, pd02$applicants, list(),
                                        utils::modifyList(opt, list(campus = c("ABQ", "EA")))), "one teaching campus")
  expect_error(build_course_pair_detail(pd02$attempts, pd02$student_terms, pd02$applicants, list(age = pd02$groups), opt),
               "a way of grouping is one of")
})

test_that("PD02: the page's words", {
  testthat::local_edition(3)
  opt <- list(campus = "ABQ", term_type = "fall", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L)
  p <- build_course_pairs(pd02$attempts, pd02$student_terms, pd02$applicants, c(opt, list(students = "all")))
  d <- build_course_pair_detail(pd02$attempts, pd02$student_terms, pd02$applicants, list(pell = pd02$groups),
                                c(opt, list(course = "CHEM 121", other_course = "MATH 162", students = "continuing",
                                            group_min_n = 5L)))
  expect_snapshot(cat(format_course_pairs(p)))
  expect_snapshot(cat(format_course_pair_detail(d)))
  expect_snapshot(describe_course_pairs_scope(p))
  for (section in c("count", "list", "closer")) {
    expect_snapshot(writeLines(unlist(course_pairs_method_notes(p, section))))
  }
  expect_snapshot(writeLines(course_pairs_caveat()))
  expect_snapshot(writeLines(course_pairs_chart_key("more")))
  expect_snapshot(writeLines(course_pairs_chart_key("less")))
  expect_error(course_pairs_chart_key("both"), "side is one of")
  expect_snapshot(writeLines(gsub("<br>", "\n", unlist(
    prepare_course_pairs_range_plot_data(p, "more")[c("hover_with", "hover_expected")]), fixed = TRUE)))
  # With the other course's usual known, past it and within it.
  usual <- build_course_pairs(pd03$attempts, pd03$student_terms, NULL, list(
    students = "continuing", campus = "ABQ", term_type = "fall", data_edges = pd01_edges))
  expect_snapshot(cat(format_course_pairs(usual, n = 2L)))
  expect_snapshot(writeLines(gsub("<br>", "\n", unlist(
    prepare_course_pairs_range_plot_data(usual, "more", n = 2L)[c("hover_with", "hover_usual")]), fixed = TRUE)))
})
