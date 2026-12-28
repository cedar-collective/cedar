# What students did in the year after a DFW grade: get_repeat_followup()
# (R/cones/repeat-followup.R), on RC01 (graded through Fall 2022, so a fall is
# judged through Fall 2021).

test_that("a year after a DFW grade is taken again, enrolled or gone", {
  f <- get_repeat_followup(rc_attempts, rc_student_terms, rc_groups, df01_fall_opt)
  all <- f$groups[f$groups$grouping == "all", ]
  # S4 (Fall 2020, again exactly a year later), S1, S6 (at the other campus) and
  # S8 (a W) took it again; S9 came back for another course.
  expect_equal(c(all$n_dfw, all$n_again, all$n_enrolled, all$n_gone), c(5L, 4L, 1L, 0L))
  expect_equal(f$meta$window_terms, c(202080L, 202180L))
  # Fall 2022's F grades (S2, S7) have no year after them yet.
  expect_equal(f$meta$n_too_recent, 2L)
  expect_equal(f$by_term$n_dfw[f$by_term$grouping == "all"], c(1L, 4L))
  # S2's spring F: back after more than a year is not within it.
  spring <- get_repeat_followup(rc_attempts, rc_student_terms, rc_groups, utils::modifyList(df01_fall_opt, list(term_type = "spring")))
  expect_equal(spring$groups$n_gone[spring$groups$grouping == "all"], 1L)
})

test_that("each group is beside the rest of its grouping, standing in its own order", {
  g <- get_repeat_followup(rc_attempts, rc_student_terms, rc_groups, df01_fall_opt)$groups
  pell <- g[g$grouping == "pell" & g$group == "Pell eligible", ]
  expect_equal(c(pell$n_dfw, pell$n_again, pell$others_dfw, pell$others_again), c(2L, 2L, 3L, 2L))
  standing <- g[g$grouping == "standing", ]
  expect_equal(standing$group[[1]], CLASSIFICATION_FIRST_TERM)
  expect_equal(standing$n_dfw, c(1L, 4L))
  expect_equal(unique(g$grouping)[1:2], c("all", "standing"))
})

test_that("a degree that term, or an earlier pass, is left out and counted", {
  # The changes: S8 finishes a degree in the term of the W, and S1 passed in
  # Fall 2020.
  st <- rc_student_terms
  st$degree_awarded[st$student_id == "RC01-S8" & st$term == 202180L] <- TRUE
  passed <- rc_attempts[rc_attempts$student_id == "RC01-S3" & rc_attempts$term == 202180L, ]
  passed$student_id <- "RC01-S1"; passed$term <- 202080L
  attempts <- rbind(rc_attempts, passed)
  attributes(attempts)[setdiff(names(attributes(rc_attempts)), c("names", "row.names", "class"))] <-
    attributes(rc_attempts)[setdiff(names(attributes(rc_attempts)), c("names", "row.names", "class"))]
  f <- get_repeat_followup(attempts, st, rc_groups, df01_fall_opt)
  expect_equal(c(f$meta$n_degree, f$meta$n_passed_before), c(1L, 1L))
  expect_equal(f$groups$n_dfw[f$groups$grouping == "all"], 3L)
})

test_that("no judged attempt is no rows, and a bad input stops", {
  none <- get_repeat_followup(rc_attempts, rc_student_terms, rc_groups,
                              utils::modifyList(df01_fall_opt, list(dept_code = "HIST", term_type = "spring")))
  expect_equal(nrow(none$groups), 0L)
  expect_error(get_repeat_followup(rc_attempts, rc_student_terms, list(all = rc_groups$pell), df01_fall_opt), "none named")
  expect_error(get_repeat_followup(rc_attempts, rc_student_terms, list(pell = rbind(rc_groups$pell, rc_groups$pell[1, ])), df01_fall_opt),
               "more than one group")
})
