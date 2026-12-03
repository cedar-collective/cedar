# CC01 (fixtures/scenario_tables.R): students reaching a credit line with no degree.

testthat::local_edition(3)

test_that("CC01: who passes 160 attempted credits, where their credits came from and what happens next", {
  r <- get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, cc01$opt)
  expect_equal(c(r$meta$line, r$meta$basis), c("160", "attempted"))
  expect_setequal(r$students$student_id, c("C-A", "C-B", "C-C", "C-D", "C-I"))
  expect_equal(r$by_term$term, c(202180L, 202210L, 202280L))
  expect_equal(r$by_term$n, c(3L, 1L, 1L))
  # Counted, not placed: a record older than the lists, already past, a second degree.
  expect_equal(c(r$meta$n_not_readable, r$meta$n_already_past, r$meta$n_prior_degree), c(1L, 1L, 1L))
  a <- r$students[r$students$student_id == "C-A", ]
  expect_equal(c(a$total, a$elsewhere, a$completed_here, a$not_completed_here), c(165, 120, 36, 9))
  expect_equal(r$students$elsewhere + r$students$completed_here + r$students$not_completed_here, r$students$total)
  # Step 0: C-C's degree that term. Step 1: A and C have degrees, B is enrolled,
  # D is gone, I is past the edge. Step 2: D is past the edge too. Step 3: no one.
  expect_equal(r$outcomes$n_observed, c(5L, 4L, 3L, 0L, 0L))
  expect_equal(r$outcomes$n_degree, c(1L, 2L, 2L, 0L, 0L))
  expect_equal(r$outcomes$n_enrolled, c(4L, 1L, 1L, 0L, 0L))
  expect_equal(r$outcomes$n_gone, c(0L, 1L, 0L, 0L, 0L))

  # The graduate student passes at their own level.
  gr <- get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees,
                             utils::modifyList(cc01$opt, list(student_level = "GR")))
  expect_equal(gr$students$student_id, "C-H")
  expect_error(get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, list()),
               "settled, graded and degree edges")
  expect_error(get_credit_crossings(dplyr::select(cc01$student_terms, -student_level), cc01$programs,
                                    cc01$degrees, cc01$opt), "lacks student_level")
})

test_that("CC01: a line of earned credits reads the earned timeline and the credit earned elsewhere", {
  r <- get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees,
                            c(cc01$opt, list(line = 90, basis = "earned")))
  # C-A brought 120 attempted but 60 earned: on the earned line they reach 90
  # in Spring 2021 (60 + 30), not already past it.
  expect_setequal(r$students$student_id, c("C-A", "C-B", "C-G"))
  expect_equal(r$by_term$term, c(202080L, 202110L))
  expect_equal(c(r$meta$n_not_readable, r$meta$n_already_past, r$meta$n_prior_degree), c(1L, 4L, 0L))
  a <- r$students[r$students$student_id == "C-A", ]
  expect_equal(c(a$term, a$total, a$elsewhere, a$completed_here), c(202110, 90, 60, 30))
  # An earned total is what came from elsewhere and what was completed here.
  expect_equal(r$students$elsewhere + r$students$completed_here, r$students$total)
  expect_true(all(is.na(r$students$not_completed_here)))
  # C-G's degree came the term they reached it; C-A's two terms on; C-B is
  # still enrolled. Only C-G can be followed four terms.
  expect_equal(r$outcomes$n_observed, c(3L, 3L, 3L, 3L, 1L))
  expect_equal(r$outcomes$n_degree, c(1L, 1L, 2L, 2L, 1L))
  expect_equal(r$outcomes$n_enrolled, c(2L, 2L, 1L, 1L, 0L))
  expect_equal(r$outcomes$n_gone, c(0L, 0L, 0L, 0L, 0L))

  expect_error(get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees,
                                    c(cc01$opt, list(basis = "completed"))), "opt\\$basis is one of")
  expect_error(get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees,
                                    c(cc01$opt, list(line = c(90, 120)))), "one positive number")
})

test_that("CC01: a college scope reads the college of the term the line was reached", {
  as <- get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, c(cc01$opt, list(college = "AS")))
  # C-D reached it in an EN major.
  expect_setequal(as$students$student_id, c("C-A", "C-B", "C-C", "C-I"))
  expect_equal(unique(as$students$college), "AS")
  en <- get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, c(cc01$opt, list(college = "EN")))
  expect_equal(en$students$student_id, "C-D")
  expect_error(get_credit_crossings(dplyr::select(cc01$student_terms, -primary_college_code), cc01$programs,
                                    cc01$degrees, cc01$opt), "lacks primary_college_code")
})

test_that("CC01: a department scope reads the department of the term the line was reached", {
  run <- function(dept, ...) get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees,
                                                  c(cc01$opt, list(dept_code = dept, ...)))
  # C-B's first term is filed under ANTH, but it reached 160 in a HIST term.
  expect_setequal(run("HIST")$students$student_id, c("C-A", "C-B", "C-C", "C-I"))
  expect_equal(nrow(run("ANTH")$students), 0L)
  expect_equal(run("ME")$students$student_id, "C-D")
  # At 90 earned: C-G in Fall 2020, C-A and C-B in Spring 2021, all in HIST.
  expect_setequal(run("HIST", line = 90, basis = "earned")$students$student_id, c("C-A", "C-B", "C-G"))
  expect_error(get_credit_crossings(dplyr::select(cc01$student_terms, -primary_dept_code), cc01$programs,
                                    cc01$degrees, c(cc01$opt, list(dept_code = "HIST"))), "lacks primary_dept_code")
})

test_that("CC01: the page's view of it", {
  r <- get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, cc01$opt)
  p <- graduation_crossing_parts(r)
  expect_equal(p$credits, c(114, 45, 4.8))
  expect_equal(sum(p$share_pct), 100)
  # Under the floor a step is not drawn.
  expect_equal(graduation_crossing_outcomes(r, min_n = 4L)$step, c(0L, 1L))
  # An earned line has two parts: attempted and not completed is not part of it.
  earned <- get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees,
                                 c(cc01$opt, list(line = 90, basis = "earned")))
  expect_equal(graduation_crossing_parts(earned)$part, c("elsewhere", "completed_here"))
  expect_equal(graduation_crossing_parts(earned)$credits, c(20, 100))
  expect_snapshot({
    cat(format_graduation_crossings(r), sep = "\n")
    cat(format_graduation_crossings(earned), sep = "\n")
  })
})

test_that("CC01: no record of credit brought is not a readable total; a degree on hold is not a degree", {
  base <- get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, cc01$opt)
  # C-B's totals are not on record: counted as not readable, not placed with none brought.
  programs <- cc01$programs %>%
    dplyr::mutate(overall_credits_attempted = dplyr::if_else(student_id == "C-B", NA_real_, overall_credits_attempted))
  r <- get_credit_crossings(cc01$student_terms, programs, cc01$degrees, cc01$opt)
  expect_false("C-B" %in% r$students$student_id)
  expect_equal(r$meta$n_not_readable, base$meta$n_not_readable + 1L)

  # C-A's Spring 2022 degree on hold: enrolled or gone at the later steps, never "degree".
  held <- cc01$degrees %>% dplyr::mutate(graduation_status = dplyr::if_else(student_id == "C-A", "Hold Pending", "Awarded"))
  h <- get_credit_crossings(cc01$student_terms, cc01$programs, held, cc01$opt)
  expect_equal(h$outcomes$n_degree[2], base$outcomes$n_degree[2] - 1L)
  expect_equal(h$outcomes$n_observed, base$outcomes$n_observed)
})

test_that("CC01: running totals built once serve every line on their basis, and no other", {
  earned <- c(cc01$opt, list(basis = "earned"))
  timeline <- credit_crossing_timeline(cc01$student_terms, cc01$programs, earned)
  for (line in c(90, 120)) {
    opt <- c(earned, list(line = line))
    expect_identical(get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, opt, timeline = timeline),
                     get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, opt))
  }
  # Totals of earned credits are not totals of attempted credits, and totals
  # read to one settled edge are not totals read to another.
  expect_error(get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, cc01$opt, timeline = timeline),
               "another basis or settled edge")
  earlier <- utils::modifyList(earned, list(data_edges = utils::modifyList(
    cc01$opt$data_edges, list(last_enrolled_complete = 202110L))))
  expect_error(get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, earlier, timeline = timeline),
               "another basis or settled edge")
  # A table that does not say what it was built under is refused too.
  unmarked <- timeline
  attr(unmarked, "basis") <- NULL
  expect_error(get_credit_crossings(cc01$student_terms, cc01$programs, cc01$degrees, earned, timeline = unmarked),
               "another basis or settled edge")
})
