# get_dfw_group_gaps(): which groups of students get DFW grades in more of
# their courses, raw and against students with the same GPA. WS01's values
# are worked out in designed_test_data.R.

test_that("WS01: each group's DFW gap, raw and against students with the same GPA", {
  opt <- list(term_type = "fall", data_edges = df01_edges, min_term_n = 4L, min_n = 12L,
              focal = list(pell = "Pell eligible", first_gen = "First generation"))
  g <- get_dfw_group_gaps(ws_attempts, ws_student_terms, ws_applicants, student_term_group_tables(ws_programs), opt)
  w <- g$window
  row <- function(grouping, group) w[w$grouping == grouping & w$group == group, ]

  # Pell: gathered in the low band, so most of its gap is the GPA it came with.
  pell <- row("pell", "Pell eligible")
  expect_identical(w$group[w$grouping == "pell"], "Pell eligible")
  expect_equal(c(pell$n_attempts, pell$n_dfw, pell$others_attempts, pell$others_dfw), c(78, 27, 72, 9))
  expect_equal(pell$gap_pts, 100 * 9 / 26 - 12.5)
  # X1 has no band: 72 of its 78 attempts are read for the same GPA.
  expect_equal(c(pell$n_banded, pell$banded_dfw), c(72, 21))
  expect_equal(pell$expected_dfw, 3 * (3 + 1 / 3 + 2))
  expect_equal(pell$gap_same_gpa_pts, 100 * (21 - 16) / 72)
  expect_equal(pell$gap_se, sqrt(pell$dfw_pct * (100 - pell$dfw_pct) / 78 + 12.5 * 87.5 / 72))
  by_term <- g$by_term[g$by_term$grouping == "pell", ]
  expect_equal(by_term$term, c(202080L, 202180L, 202280L))
  expect_equal(by_term$gap_pts, rep(100 * 9 / 26 - 12.5, 3))
  expect_equal(by_term$gap_same_gpa_pts, rep(100 * (7 - 16 / 3) / 24, 3))

  fg <- row("first_gen", "First generation")
  expect_equal(fg$gap_pts, 50 - 100 * 8 / 42)
  expect_equal(fg$gap_same_gpa_pts, 25)

  # Every group of a grouping with no focal list is read, each against the rest.
  expect_setequal(w$group[w$grouping == "race"], c("Hispanic", "White", "Asian"))
  expect_equal(row("race", "Hispanic")$gap_pts, 100 * 9 / 32 - 100 * 3 / 18)
  expect_true(is.na(row("race", "Hispanic")$gap_same_gpa_pts))
  expect_equal(row("race", "White")$gap_pts, 18.75 - 100 * 9 / 34)
  expect_equal(row("race", "White")$gap_same_gpa_pts, 100 / 14)
  # Too few attempts on either measure: no gap.
  expect_true(is.na(row("race", "Asian")$gap_pts))
  expect_true(is.na(row("race", "Asian")$gap_same_gpa_pts))

  # The high-school GPA bands are first terms against first terms, and have
  # no same-GPA gap: the groups are the bands.
  expect_equal(row("hs_gpa", "2.76 to 3.25")$gap_pts, 100 * 5 / 12)
  expect_equal(row("hs_gpa", "above 3.75")$gap_pts, -100 * 5 / 12)
  expect_true(all(is.na(w$gap_same_gpa_pts[w$grouping == "hs_gpa"])))

  counts <- g$meta$counts
  expect_equal(counts$n_on_file[counts$grouping == "pell"], 150)
  expect_equal(counts$n_no_band[counts$grouping == "pell"], 6)
  expect_equal(counts$n_no_reference[counts$grouping == "pell"], 0)
  expect_equal(counts$n_no_reference[counts$grouping == "race"], 96)
  expect_true(is.na(counts$n_no_reference[counts$grouping == "hs_gpa"]))
  expect_equal(g$meta$window_terms, c(202080L, 202180L, 202280L))
  expect_equal(g$meta$n_attempts, 150)

  # What is left out is counted over the window, the terms the gaps are read over.
  two <- get_dfw_group_gaps(ws_attempts, ws_student_terms, ws_applicants, student_term_group_tables(ws_programs),
                            utils::modifyList(opt, list(n_window = 2L)))
  expect_equal(two$meta$window_terms, c(202180L, 202280L))
  two_counts <- two$meta$counts
  expect_equal(c(two_counts$n_on_file[two_counts$grouping == "pell"], two_counts$n_no_band[two_counts$grouping == "pell"]),
               c(100, 4))
  expect_equal(two_counts$n_no_reference[two_counts$grouping == "race"], 64)
})

test_that("WS01: a college's groups are read in its courses alone", {
  opt <- list(term_type = "fall", data_edges = df01_edges, min_term_n = 4L, min_n = 12L, college = "UC",
              focal = list(pell = "Pell eligible"))
  g <- get_dfw_group_gaps(ws_attempts, ws_student_terms, ws_applicants,
                          student_term_group_tables(ws_programs)["pell"], opt)
  pell <- g$window[g$window$grouping == "pell", ]
  # ENGL 1110X alone: F1-F4, every one Pell eligible, so no one to set them beside.
  expect_equal(c(pell$n_attempts, pell$n_dfw, pell$others_attempts), c(12, 3, 0))
  expect_true(is.na(pell$gap_pts))
})

test_that("the group gaps refuse groupings they cannot read", {
  opt <- list(term_type = "fall", data_edges = df01_edges)
  groups <- student_term_group_tables(ws_programs)
  expect_error(get_dfw_group_gaps(ws_attempts, ws_student_terms, ws_applicants, groups$pell, opt), "named list")
  expect_error(get_dfw_group_gaps(ws_attempts, ws_student_terms, ws_applicants, list(hs_gpa = groups$pell), opt),
               "own grouping")
  expect_error(get_dfw_group_gaps(ws_attempts, ws_student_terms, ws_applicants,
                                  list(pell = rbind(groups$pell, groups$pell[1, ])), opt), "more than one group")
  expect_error(get_dfw_group_gaps(ws_attempts, ws_student_terms, ws_applicants, groups["pell"],
                                  c(opt, list(focal = list(race = "White")))), "not given: race")
})

test_that("with no admission records every first term's high-school GPA is not on file, and the rest still reads", {
  opt <- list(term_type = "fall", data_edges = df01_edges, min_term_n = 4L, min_n = 12L,
              focal = list(pell = "Pell eligible"))
  g <- get_dfw_group_gaps(ws_attempts, ws_student_terms, ws_applicants[0, ],
                          student_term_group_tables(ws_programs)["pell"], opt)
  hs <- g$window[g$window$grouping == "hs_gpa", ]
  expect_identical(hs$group, "not on file")
  # One band, no one beside it.
  expect_true(is.na(hs$gap_pts))
  # Pell's continuing students keep their same-GPA comparison.
  expect_false(is.na(g$window$gap_same_gpa_pts[g$window$grouping == "pell"]))
  o <- get_dfw_other_course_gaps(ws_attempts, ws_student_terms, ws_applicants[0, ],
                                 list(term_type = "fall", data_edges = df01_edges, min_n = 3L, min_term_n = 3L))
  expect_true(nrow(o$courses) > 0)
})

test_that("a grouping with no attempts in scope, and no student with a GPA band, read as no gap", {
  opt <- list(term_type = "fall", data_edges = df01_edges, min_term_n = 4L, min_n = 12L,
              focal = list(pell = "Pell eligible"))
  # No timeline is valid and no admission record is on file: no band at all.
  no_band <- dplyr::mutate(ws_student_terms, timeline_valid = FALSE)
  # Pell is on file only for students who took nothing in scope.
  elsewhere <- list(pell = dplyr::mutate(student_term_group_tables(ws_programs)$pell, term = 201880L))
  g <- get_dfw_group_gaps(ws_attempts, no_band, ws_applicants[0, ], elsewhere, opt)
  expect_equal(nrow(g$by_term), 0)
  expect_equal(nrow(g$window), 0)
  expect_equal(g$meta$counts$n_on_file, c(0, 0))
  # Pell's students on file but with no band: a raw gap and no same-GPA one.
  g2 <- get_dfw_group_gaps(ws_attempts, no_band, ws_applicants[0, ], student_term_group_tables(ws_programs)["pell"], opt)
  pell <- g2$window[g2$window$grouping == "pell", ]
  expect_equal(pell$gap_pts, 100 * 9 / 26 - 12.5)
  expect_true(is.na(pell$gap_same_gpa_pts))
  expect_equal(pell$n_banded, 0)
  # The courses: no band, nothing to compare; an empty list, not an error.
  o <- get_dfw_other_course_gaps(ws_attempts, no_band, ws_applicants[0, ],
                                 list(term_type = "fall", data_edges = df01_edges, min_n = 3L, min_term_n = 3L))
  expect_equal(nrow(o$courses), 0)
  expect_equal(o$meta$n_no_band, 75)
})
