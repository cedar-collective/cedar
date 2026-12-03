# Tests for get_coursework_to_degree(): what the students who went on to a
# degree still passed here after a starting term. Fixture CD01
# (fixtures/scenario_tables.R).

test_that("CD01: only a start with time to finish is followed, and only a degree inside the window finishes", {
  r <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                cd01$opt)
  m <- r$meta
  # Eight starts. D-E's window runs past the degree edge: too recent, though a
  # degree came. D-C's degree came a term past the window and D-D has none.
  expect_equal(c(m$n_starts, m$n_too_recent, m$n_followed, m$n_finished, m$n_not_finished), c(8L, 1L, 7L, 5L, 2L))
  expect_equal(r$students$student_id, c("D-A", "D-B", "D-F", "D-G", "D-H"))
  expect_equal(c(m$first_start, m$last_start, m$edge, m$follow_terms), c(202080L, 202110L, 202310L, 4L))
  # D-F was awarded a degree in the starting term: finished, with nothing after.
  expect_equal(m$n_same_term, 1L)
  f <- r$students[r$students$student_id == "D-F", ]
  expect_equal(c(f$n_terms, f$n_courses, f$credits), c(0, 0, 0))

  # A shorter window finishes fewer: D-A's and D-B's degrees came three
  # regular terms on, outside a window of two.
  two <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                  c(cd01$opt, list(follow_terms = 2L)))
  expect_equal(c(two$meta$n_too_recent, two$meta$n_followed), c(1L, 7L))
  expect_equal(two$students$student_id, c("D-F", "D-G", "D-H"))
  # A window of one regular term reaches D-E: Spring 2023 is at the edge, and
  # the degree came that term.
  one <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                  c(cd01$opt, list(follow_terms = 1L)))
  expect_equal(c(one$meta$n_too_recent, one$meta$n_followed), c(0L, 8L))
  expect_equal(one$students$student_id, c("D-E", "D-F", "D-H"))
})

test_that("CD01: a course counts once, after the starting term, to the degree, when it was passed", {
  r <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                cd01$opt)
  s <- r$students
  # D-A: nine courses. HIST 201 in the starting term is behind them, the DFW
  # in HIST 400 is not a pass, and HIST 400 passed on two campuses in one term
  # is one course. D-B's HIST 499 came after the degree.
  expect_equal(s$n_courses, c(9L, 4L, 0L, 3L, 1L))
  # Regular terms enrolled after the start (D-A's summer is not one) and the
  # credits completed here in every term after it.
  expect_equal(s$n_terms, c(3L, 3L, 0L, 2L, 1L))
  expect_equal(s$credits, c(36, 30, 0, 15, 15))
  expect_equal(r$meta$n_courses, 17L)
})

test_that("CD01: each course is one kind, the major first, then a second field, then the Gen Ed list", {
  r <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                cd01$opt)
  k <- r$kinds
  expect_equal(k$kind, COURSEWORK_KINDS)
  # HIST 1110 is on the Gen Ed list and in the major: the major's. D-G is an
  # Anthropology major, so HIST 300 is another department's for them and ANTH
  # 499 is their major's. MSST 407's subject has no unit: another department's.
  expect_equal(k$n_courses, c(8L, 1L, 2L, 1L, 4L, 1L))
  expect_equal(k$n_students, c(3L, 1L, 2L, 1L, 3L, 1L))
  # Means over every student who finished, so the kinds add to all courses.
  expect_equal(k$mean_courses, c(8, 1, 2, 1, 4, 1) / 5)
  expect_equal(sum(k$n_courses), r$meta$n_courses)

  # A second field is a minor or a second major declared between the start and
  # the degree: D-A's minor, D-B's second major. D-H's minor was declared only
  # before the start, so ANTH 310 is not theirs; D-G's minor has no unit and
  # cannot be recognised, and is counted.
  expect_equal(r$students$has_field, c(TRUE, TRUE, FALSE, TRUE, FALSE))
  expect_equal(c(r$meta$n_with_field, r$meta$n_field_no_unit), c(3L, 1L))
})

test_that("CD01: the courses passed by enough of them are listed, with whose department each was", {
  r <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                cd01$opt)
  expect_equal(r$courses$subject_course, c("HIST 300", "ANTH 310", "HIST 491", "HIST 492"))
  expect_equal(r$courses$n_students, c(3L, 2L, 2L, 2L))
  # A share of the students who finished, whether or not they took anything.
  expect_equal(r$courses$share_pct, c(60, 40, 40, 40))
  # HIST 300 was the major's for two of its three students; ANTH 310 was the
  # minor's for one of its two.
  expect_equal(r$courses$n_major, c(2L, 0L, 2L, 2L))
  expect_equal(r$courses$n_second_field, c(0L, 1L, 0L, 0L))
  # The listing floor: at three students only HIST 300 stays.
  three <- get_coursework_to_degree(cd01$starts, cd01$student_terms, cd01$programs, cd01$degrees, cd01$attempts,
                                    utils::modifyList(cd01$opt, list(min_n = 3L)))
  expect_equal(three$courses$subject_course, "HIST 300")
})

test_that("CD01: nobody followed is an empty reading, and a broken input stops", {
  none <- get_coursework_to_degree(cd01$starts[0, ], cd01$student_terms, cd01$programs, cd01$degrees,
                                   cd01$attempts, cd01$opt)
  expect_equal(c(none$meta$n_starts, none$meta$n_finished, nrow(none$students), nrow(none$courses)),
               c(0L, 0L, 0L, 0L))
  expect_equal(none$kinds$n_courses, rep(0L, length(COURSEWORK_KINDS)))
  expect_true(all(is.na(none$kinds$mean_courses)))
  expect_true(is.na(none$meta$first_start))

  run <- function(starts = cd01$starts, student_terms = cd01$student_terms, programs = cd01$programs,
                  attempts = cd01$attempts, opt = cd01$opt) {
    get_coursework_to_degree(starts, student_terms, programs, cd01$degrees, attempts, opt)
  }
  expect_error(run(starts = dplyr::bind_rows(cd01$starts, cd01$starts[1, ])), "one row per student")
  expect_error(run(student_terms = dplyr::select(cd01$student_terms, -primary_dept_code)), "lacks primary_dept_code")
  expect_error(run(programs = dplyr::select(cd01$programs, -dept_code)), "programs lacks dept_code")
  expect_error(run(attempts = dplyr::select(cd01$attempts, -level)), "attempts lacks level")
  expect_error(run(opt = list()), "graded and degree edges")
  expect_error(run(opt = c(cd01$opt, list(follow_terms = 0L))), "follow_terms")
  # A start is an enrolled term: one that student_terms does not hold stops.
  expect_error(run(student_terms = cd01$student_terms[!(cd01$student_terms$student_id == "D-H" &
                                                          cd01$student_terms$term == 202080L), ]),
               "not on student_terms")
})
