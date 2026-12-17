# get_course_pair_dfw() (R/cones/course-pair-dfw.R): is a course failed more,
# or less, by students who take another course the same term? PD01 and PD02
# are in fixtures/scenario_tables.R.

test_that("PD01: a pair is read within term and entering-GPA band, continuing students only", {
  r <- get_course_pair_dfw(pd01$attempts, pd01$student_terms, list(
    course = "CHEM 121", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L))
  counts <- r$meta$counts
  expect_equal(c(counts$n_graded, counts$n_first_term, counts$n_invalid, counts$n_continuing),
               c(42L, 3L, 3L, 36L))
  # The lab is CHEM 121's own family and is never a pair.
  expect_setequal(r$pairs$other_course, c("MATH 162", "ENGL 220"))

  # MATH 162: 6 of 9 DFW against 3 x (3 x 1/5) = 1.8 expected, worse every fall.
  math <- filter(r$pairs, other_course == "MATH 162")
  expect_equal(c(math$n_student_terms, math$n_terms, math$n_terms_read, math$n_terms_worse), c(9L, 3L, 3L, 3L))
  expect_equal(math$dfw_with_pct, 100 * 6 / 9)
  expect_equal(math$dfw_expected_pct, 20)
  expect_equal(math$z, (6 / 9 - 0.2) / sqrt(0.2 * 0.8 / 9))
  expect_true(math$harder_together)

  # ENGL 220's takers DFW at 50%, as do the rest of their low band: no gap,
  # though they DFW more than CHEM 121's students overall.
  engl <- filter(r$pairs, other_course == "ENGL 220")
  expect_equal(c(engl$dfw_with_pct, engl$dfw_expected_pct, engl$gap_pts), c(50, 50, 0))
  expect_false(engl$harder_together)
  expect_identical(r$pairs$other_course, c("MATH 162", "ENGL 220"))
})

test_that("PD01: a candidate needs its terms, its size and the term type asked for", {
  run <- function(...) get_course_pair_dfw(pd01$attempts, pd01$student_terms, list(
    course = "CHEM 121", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L, ...))$pairs
  # Three falls are not four.
  expect_false(filter(run(min_terms = 4L), other_course == "MATH 162")$harder_together)
  # A pair under min_n is not read, and is counted.
  small <- get_course_pair_dfw(pd01$attempts, pd01$student_terms, list(
    course = "CHEM 121", data_edges = pd01_edges, min_n = 10L, min_term_n = 3L))
  expect_equal(nrow(small$pairs), 0L)
  expect_equal(small$meta$counts$n_pairs_small, 2L)
  # Spring holds none of PD01; the graded edge bounds the terms.
  expect_equal(nrow(run(term_type = "spring")), 0L)
  early <- get_course_pair_dfw(pd01$attempts, pd01$student_terms, list(
    course = "CHEM 121", data_edges = list(last_graded = 202180L), min_n = 5L, min_term_n = 3L))
  expect_equal(early$meta$terms, c(202080L, 202180L))
  expect_error(get_course_pair_dfw(pd01$attempts, pd01$student_terms, list(course = "CHEM 121")),
               "last_graded")
  expect_error(get_course_pair_dfw(select(pd01$attempts, -outcome), pd01$student_terms,
                                   list(course = "CHEM 121", data_edges = pd01_edges)), "outcome")
})

test_that("PD02: a pair is read on both sides, and says how much of it is students who passed nothing", {
  r <- get_course_pair_dfw(pd02$attempts, pd02$student_terms, list(
    course = "CHEM 121", campus = "ABQ", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L))
  counts <- r$meta$counts
  expect_equal(c(counts$n_graded, counts$n_first_term, counts$n_invalid, counts$n_continuing, counts$n_read),
               c(66L, 24L, 6L, 36L, 36L))
  # M9 and X1 have no valid timeline. X1 has no entering GPA either: an
  # incomplete record, not one of the 24 in a first term (ISSUES I148).
  # CHEM 121's own DFWs among the 36: L1, L3, M1, M2, M4 a fall; L3 and M1
  # passed nothing.
  expect_equal(c(counts$n_dfw, counts$n_dfw_passed_none), c(15L, 6L))
  # Failed more first, then by gap down to the pair failed least.
  expect_identical(r$pairs$other_course, c("MATH 162", "ENGL 220", "PHYS 160", "STAT 145"))
  expect_identical(r$pairs$harder_together, c(TRUE, FALSE, FALSE, FALSE))
  expect_identical(r$pairs$easier_together, c(FALSE, FALSE, FALSE, TRUE))
  # A term counts toward a pair only with min_term_n students who took both:
  # ENGL 220's two a fall are read in no term, the others in all three.
  expect_identical(r$pairs$n_terms_read, c(3L, 0L, 3L, 3L))
  expect_identical(r$pairs$n_terms_worse, c(3L, 0L, 0L, 0L))
  expect_identical(r$pairs$n_terms_better, c(0L, 0L, 3L, 3L))
  expect_identical(filter(r$by_term, other_course == "ENGL 220")$read, rep(FALSE, 3))

  # MATH 162: 6 of 9 against 1.8; three of the six DFWs are M1's, who passed
  # nothing. M2 failed its ABQ courses and passed one on EA; M4's one failed
  # course is not "none of two or more" and stays in the comparison.
  math <- filter(r$pairs, other_course == "MATH 162")
  expect_equal(c(math$n_dfw, math$n_dfw_passed_none, math$passed_none_pct), c(6, 3, 50))
  expect_equal(c(math$n_student_terms_rest, math$dfw_with_rest_pct, math$dfw_expected_rest_pct, math$gap_rest_pts),
               c(6, 50, 20, 30))
  expect_equal(math$z_rest, 0.3 / sqrt(0.2 * 0.8 / 6))
  # Two co-takers a fall are under min_term_n: no longer a candidate.
  expect_false(math$harder_together_rest)

  # ENGL 220: no gap for everyone; with L3 set aside the students it is
  # compared with are L4 alone, who passed.
  engl <- filter(r$pairs, other_course == "ENGL 220")
  expect_equal(c(engl$gap_pts, engl$passed_none_pct, engl$dfw_with_rest_pct, engl$dfw_expected_rest_pct), c(0, 0, 50, 0))
  expect_true(is.na(engl$z_rest))

  # STAT 145: 0 of 12 against 9 expected, lower every fall, and still so
  # with M1 set aside (against 8).
  stat <- filter(r$pairs, other_course == "STAT 145")
  expect_equal(c(stat$dfw_with_pct, stat$dfw_expected_pct, stat$n_terms_better, stat$n_terms_worse), c(0, 75, 3, 0))
  expect_equal(stat$z, -0.75 / sqrt(0.75 * 0.25 / 12))
  expect_true(is.na(stat$passed_none_pct))
  expect_equal(c(stat$dfw_expected_rest_pct, stat$n_student_terms_rest), c(100 * 8 / 12, 12))
  expect_true(stat$easier_together_rest)
  # PHYS 160 is lower each fall (1 of 3 against 1.2) and within chance.
  phys <- filter(r$pairs, other_course == "PHYS 160")
  expect_equal(c(phys$n_terms_better, phys$passed_none_pct), c(3, 100))
  expect_false(phys$easier_together)

  terms <- filter(r$by_term, other_course == "MATH 162")
  expect_equal(terms$term, c(202080L, 202180L, 202280L))
  expect_equal(terms$n_student_terms, c(3L, 3L, 3L))
  expect_equal(terms$dfw_with_pct, rep(100 * 2 / 3, 3))
  expect_equal(terms$dfw_expected_pct, rep(20, 3))
})

test_that("PD02: first-term students are read by high-school GPA, beside continuing students or alone", {
  run <- function(students) get_course_pair_dfw(pd02$attempts, pd02$student_terms, list(
    course = "CHEM 121", campus = "ABQ", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L,
    students = students), applicants = pd02$applicants)
  first <- run("first_term")
  expect_equal(first$meta$counts$n_read, 24L)
  # F7 and F8, with no high-school GPA on file, are a band of their own.
  expect_identical(first$pairs$other_course, "MATH 162")
  expect_equal(c(first$pairs$n_student_terms, first$pairs$n_dfw), c(9, 6))
  expect_equal(first$pairs$dfw_expected_pct, 100 * 1.5 / 9)
  expect_true(first$pairs$harder_together)

  all <- run("all")
  expect_equal(all$meta$counts$n_read, 60L)
  math <- filter(all$pairs, other_course == "MATH 162")
  expect_equal(c(math$n_student_terms, math$dfw_with_pct, math$dfw_expected_pct), c(18, 100 * 12 / 18, 100 * 3.3 / 18))
  # The other pairs have no first-term co-taker and read as they did.
  continuing <- run("continuing")
  expect_equal(filter(all$pairs, other_course != "MATH 162"), filter(continuing$pairs, other_course != "MATH 162"))

  expect_error(get_course_pair_dfw(pd02$attempts, pd02$student_terms, list(
    course = "CHEM 121", data_edges = pd01_edges, students = "all")), "applicants is required")
  expect_error(get_course_pair_dfw(pd02$attempts, pd02$student_terms, list(
    course = "CHEM 121", data_edges = pd01_edges, students = "everyone")), "opt\\$students is one of")
})

test_that("PD02: every course is read in one pass as each is read alone", {
  opt <- list(campus = "ABQ", data_edges = pd01_edges, min_n = 5L, min_term_n = 3L)
  every <- get_course_pair_dfw(pd02$attempts, pd02$student_terms, c(opt, list(every_course = TRUE)))
  one <- get_course_pair_dfw(pd02$attempts, pd02$student_terms, c(opt, list(course = "CHEM 121")))
  expect_equal(filter(every$pairs, course == "CHEM 121"), one$pairs)
  expect_equal(filter(every$by_term, course == "CHEM 121"), one$by_term)
  # HIST 101 was taught on EA, outside the campus asked for.
  expect_setequal(every$meta$counts$course,
                  c("CHEM 121", "CHEM 121L", "ENGL 220", "MATH 162", "PHYS 160", "STAT 145"))
  # The lab's own outcome: M1 and M2 of its three MATH 162 takers DFW it,
  # none of M5-M8.
  lab <- filter(every$pairs, course == "CHEM 121L", other_course == "MATH 162")
  expect_equal(c(lab$n_student_terms, lab$dfw_with_pct, lab$dfw_expected_pct), c(9, 100 * 6 / 9, 0))
  # Every MATH 162 student took CHEM 121 and its lab: no one to compare
  # with, no pair. Its one pair is PHYS 160: M1 and M3 (1 DFW) against M2 (DFW).
  math <- filter(every$pairs, course == "MATH 162")
  expect_identical(math$other_course, "PHYS 160")
  expect_equal(c(math$n_student_terms, math$dfw_with_pct, math$dfw_expected_pct), c(6, 50, 100))

  expect_error(get_course_pair_dfw(pd02$attempts, pd02$student_terms, c(opt, list(every_course = TRUE, course = "CHEM 121"))),
               "not both")
  expect_error(get_course_pair_dfw(pd02$attempts, pd02$student_terms, c(opt, list(every_course = TRUE, alongside = "MATH 162"))),
               "read one course")
})

test_that("PD02: a pair is read within a group of students, and with a second course alongside", {
  opt <- list(course = "CHEM 121", campus = "ABQ", data_edges = pd01_edges, min_n = 3L, min_term_n = 1L)
  by_group <- get_course_pair_dfw(pd02$attempts, pd02$student_terms, c(opt, list(groups = pd02$groups)))
  # L4 has no group on file: left out and counted.
  expect_equal(c(by_group$meta$counts$n_no_group, by_group$meta$counts$n_read), c(3L, 33L))
  math <- filter(by_group$pairs, other_course == "MATH 162") %>% arrange(desc(group))
  expect_identical(math$group, c("yes", "no"))
  # A group's co-takers against the same group's students without it.
  expect_equal(math$n_student_terms, c(6L, 3L))
  expect_equal(math$dfw_with_pct, c(100, 0))
  expect_equal(math$dfw_expected_pct, c(50, 0))
  # L2 has no one of its group to be compared with once L4 is out.
  expect_identical(filter(by_group$pairs, other_course == "ENGL 220")$group, "yes")
  expect_error(get_course_pair_dfw(pd02$attempts, pd02$student_terms,
                                   c(opt, list(groups = bind_rows(pd02$groups, pd02$groups)))), "twice")

  # With MATH 162 and PHYS 160 both: M1 and M3 (1 DFW) against the mid
  # band's other six (2 DFW), each fall.
  three <- get_course_pair_dfw(pd02$attempts, pd02$student_terms, c(opt, list(alongside = "MATH 162")))
  expect_identical(three$pairs$other_course, "PHYS 160")
  expect_equal(c(three$pairs$n_student_terms, three$pairs$dfw_with_pct, three$pairs$dfw_expected_pct),
               c(6, 50, 100 * 2 / 6))
  expect_identical(three$meta$alongside, "MATH 162")
})
