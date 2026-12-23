# PT01 (fixtures/scenario_tables.R): what a program's graduates furthest past
# its total took that its other graduates did not.

test_that("PT01: the quarter with the most credits is furthest past, with its second majors counted", {
  r <- get_past_total_courses(pt01$graduates, pt01$attempts, pt01$student_terms, pt01$opt)
  m <- r$majors
  expect_equal(m$major_code, "HIST")
  expect_equal(c(m$n_read, m$credits_from, m$n_top, m$n_top_two_majors, m$n_rest, m$n_rest_two_majors),
               c(9, 150, 3, 1, 6, 0))
  expect_equal(c(m$n_top_one, m$n_rest_one, m$median_top_one, m$median_rest_one), c(2, 6, 155, 125))
  # Anthropology's one graduate is a double major: no group to compare.
  expect_equal(r$meta$n_majors_small, 1L)
  # Who is left out: one record not whole, one who brought a year, one with
  # nothing on record of credit brought; a degree outside the terms is not seen.
  expect_equal(c(r$meta$n_graduates, r$meta$n_not_readable, r$meta$n_brought_more, r$meta$n_brought_unknown,
                 r$meta$n_read), c(12L, 1L, 1L, 1L, 9L))
})

test_that("PT01: a course is listed by campus when more of the group furthest past took it", {
  r <- get_past_total_courses(pt01$graduates, pt01$attempts, pt01$student_terms, pt01$opt)
  cr <- r$courses
  # CHEM 1215 first (2 of 2 against 1 of 6: P-R2's early drop is not taking
  # it), then UHON 301 (2 of 2 against 3 of 6). HIST 300 everyone took; PSYC 1110 has one taker at each campus;
  # MATH 1512 came after the degree; ANTH 1115 is the second major's.
  expect_equal(cr$subject_course, c("CHEM 1215", "UHON 301"))
  expect_equal(cr$campus, c("ABQ", "ABQ"))
  expect_equal(cr$n_top, c(2L, 2L))
  expect_equal(cr$pct_top, c(100, 100))
  expect_equal(cr$pct_rest, c(100 / 6, 50))
  expect_equal(cr$gap_pts, c(100 - 100 / 6, 50))
  # Chance alone, from the two groups' counts: 2 of 2 has no spread, so it is
  # the others' 1 of 6 and 3 of 6 alone, and both gaps are larger.
  expect_equal(cr$chance_pts, 200 * sqrt(c((1 / 6) * (5 / 6), 0.25) / 6))
  expect_identical(cr$beyond, c(TRUE, TRUE))
  expect_equal(cr$own_dept, c(FALSE, FALSE))
  # P-T2 took CHEM 1215 in Psychology, before History; P-T1 took it first in
  # the term they took the pre-major FHIS, which leads to History.
  expect_equal(cr$n_before, c(1L, 0L))
})

test_that("PT01: a course's own department, and a threshold that lists the rest", {
  r <- get_past_total_courses(pt01$graduates, pt01$attempts, pt01$student_terms,
                              utils::modifyList(pt01$opt, list(min_n = 1L)))
  cr <- r$courses
  # With one taker enough, PSYC 1110 is listed once at each campus; HIST 300,
  # History's own, is still taken no more often by the group furthest past.
  expect_equal(sort(paste(cr$subject_course, cr$campus)),
               c("CHEM 1215 ABQ", "PSYC 1110 ABQ", "PSYC 1110 EA", "UHON 301 ABQ"))
  expect_false("HIST 300" %in% cr$subject_course)
  # With a lower ceiling on credit brought, P-BR (45) is still left out and
  # nobody else moves.
  expect_equal(get_past_total_courses(pt01$graduates, pt01$attempts, pt01$student_terms,
                                      utils::modifyList(pt01$opt, list(max_brought = 1)))$meta$n_read, 9L)
})

test_that("PT01: missing columns and options stop loudly", {
  expect_error(get_past_total_courses(dplyr::select(pt01$graduates, -readable), pt01$attempts, pt01$student_terms,
                                      pt01$opt), "graduates lacks readable")
  expect_error(get_past_total_courses(pt01$graduates, dplyr::select(pt01$attempts, -campus), pt01$student_terms,
                                      pt01$opt), "attempts lacks campus")
  expect_error(get_past_total_courses(pt01$graduates, pt01$attempts, pt01$student_terms,
                                      utils::modifyList(pt01$opt, list(terms = NULL))), "opt\\$terms")
})
