# build_course_cohort_context() and format_course_cohort_context()
# (R/features/course-cohort-context.R): a course's takers-vs-non-takers gap
# read against every course of a college the same population took.
#
# The cone's numbers are tested in test-course-cohort-effect.R; here only the
# feature's own transformations: the wide course rows, which courses enter the
# benchmark, the benchmark summaries, and the words.
#
# MC02 (Freshman; every course is ARTS lower-division) at a settled and graded
# edge of 202110:
#   Spring 2020 ABQ: SPAN 101L is the one course with both a passed and a
#     never-took group (A1, A2 passed; A3, A4 never): gap 0 points on return,
#     +50 on next-term DFW. SPAN 101 itself: everyone passed, no gap.
#   Fall 2020 ABQ: PHIL 105 (A3 passed, did not return; 4 never, 1 returned:
#     -25) and SPAN 201 (A1, A2, G1 passed, none returned; A4 DFW'd and
#     returned; A3 never, did not return: 0) are the benchmark: median -12.5.
# RW01 (Sophomore, ARTS lower-division) with the settled edge moved to 202110
#   so Fall 2020 returns are observable: HIST 1110 and ENGL 1110 each have two
#   passers of whom one returned and never-takers of whom none did: +50 each,
#   so the focal course's gap is above 0% of a one-course benchmark.

test_that("MC02: one wide row per course, term and campus; the benchmark is the courses with both groups", {
  p <- mc02_context()
  expect_s3_class(p, "course_cohort_context")
  expect_equal(p$meta$n_benchmark_candidates, 4L)
  expect_equal(sort(unique(p$courses$course)), c("PHIL 105", "SPAN 101", "SPAN 101L", "SPAN 201"))

  lab <- p$courses %>% filter(course == "SPAN 101L", term == 202010L, student_campus == "ABQ")
  expect_true(lab$in_benchmark)
  expect_equal(lab$passed_n_students, 2L)
  expect_equal(lab$none_n_students, 2L)
  expect_equal(lab$lift_return, 0)
  expect_equal(lab$lift_next_dfw, 50)
  # The focal course never benchmarks itself, even with both groups present.
  expect_false(any(p$courses$in_benchmark[p$courses$course == "SPAN 101"]))
  # A course nobody in the population took that term is a row of never-takers.
  phil <- p$courses %>% filter(course == "PHIL 105", term == 202010L, student_campus == "ABQ")
  expect_equal(phil$passed_n_students, 0L)
  expect_equal(phil$none_n_students, 4L)
  expect_false(phil$in_benchmark)

  b <- p$benchmark
  expect_equal(b$term, c(202010L, 202080L))
  expect_equal(b$n_courses, c(1L, 2L))
  expect_equal(b$lift_return_median, c(0, -12.5))
  expect_equal(b$lift_next_dfw_median, c(50, NA))
  # SPAN 101 has no never-took group, so it has no gap to place.
  expect_true(all(is.na(b$share_below_return)))

  f <- p$focal
  expect_equal(f$term, c(202010L, 202010L, 202080L, 202110L))
  expect_equal(f$passed_n_students, c(4L, 2L, 0L, 0L))
  expect_true(all(is.na(f$lift_return)))
  expect_equal(nrow(p$left_out), 0L)
})

test_that("MC02: campus and level scope the benchmark and the population alike", {
  p <- mc02_context(campus = "GA")
  expect_equal(unique(p$courses$student_campus), "GA")
  expect_equal(nrow(p$benchmark), 0L)
  expect_equal(p$population$population, 2L)

  upper <- mc02_context(level = "upper")
  expect_equal(upper$meta$n_benchmark_candidates, 0L)
  expect_equal(unique(upper$courses$course), "SPAN 101")

  # A group under min_n keeps its count and loses its rate, and the course
  # leaves the benchmark: SPAN 201's one DFW and one never-taker against two.
  two <- mc02_context(min_n = 2L)
  s201 <- two$courses %>% filter(course == "SPAN 201", term == 202080L, student_campus == "ABQ")
  expect_equal(c(s201$passed_n_students, s201$dfw_n_students, s201$none_n_students), c(3L, 1L, 1L))
  expect_equal(s201$passed_return_pct, 0)
  expect_true(is.na(s201$dfw_return_pct) && is.na(s201$none_return_pct))
  expect_false(s201$in_benchmark)
  expect_equal(two$benchmark$term, 202010L)
})

test_that("RW01: a focal gap is placed among the benchmark's gaps", {
  st <- suppressMessages(build_student_terms(cedar_registrations_rw, cedar_programs_rw, edges = rw01_settled_edges))
  att <- keyed_attempts(test_students_rw, rw01_settled_edges)
  p <- build_course_cohort_context(st, att, list(
    course = "HIST 1110", classification = "Sophomore", college = "ARTS", level = "lower",
    min_n = 1L, data_edges = rw01_settled_edges, college_label = "Arts"
  ))
  f <- p$focal %>% filter(term == 202080L)
  expect_equal(f$lift_return, 50)
  b <- p$benchmark
  expect_equal(b$term, 202080L)
  expect_equal(b$n_courses, 1L)
  expect_equal(b$lift_return_median, 50)
  expect_equal(b$share_below_return, 0)
  expect_true(is.na(b$share_below_next_dfw))
  expect_equal(p$left_out$n_unclassified, 1L)

  testthat::local_edition(3)
  expect_snapshot(cat(format_course_cohort_context(p), sep = "\n"))
})

test_that("RW01: the Gen Ed benchmark is the Gen Ed courses the population itself took most", {
  st <- suppressMessages(build_student_terms(cedar_registrations_rw, cedar_programs_rw, edges = rw01_settled_edges))
  att <- keyed_attempts(test_students_rw, rw01_settled_edges)
  gen_ed <- function(course, classification, ...) build_course_cohort_context(st, att, list(
    course = course, classification = classification, benchmark = "gen_ed",
    min_n = 1L, data_edges = rw01_settled_edges, ...))
  # The fixture's Gen Ed courses are HIST 1110 and MATH 1240. MATH 1240's one
  # taker (RW_E) is a Junior, so a Sophomore benchmark is HIST 1110 alone, and
  # no college is asked for.
  p <- gen_ed("ENGL 1110", "Sophomore")
  expect_equal(p$meta$benchmark, "gen_ed")
  expect_null(p$meta$college_label)
  expect_equal(p$meta$n_benchmark_candidates, 1L)
  expect_equal(sort(unique(p$courses$course)), c("ENGL 1110", "HIST 1110"))
  expect_equal(p$benchmark$term, 202080L)
  expect_equal(p$benchmark$lift_return_median, 50)
  # The Juniors' benchmark is the course they took; a Gen Ed focal course is
  # never its own benchmark; benchmark_n caps the list.
  expect_true("MATH 1240" %in% gen_ed("ENGL 1110", "Junior")$courses$course)
  expect_equal(gen_ed("HIST 1110", "Sophomore")$meta$n_benchmark_candidates, 0L)
  expect_equal(gen_ed("ENGL 1110", "Sophomore", benchmark_n = 0L)$meta$n_benchmark_candidates, 0L)
  expect_error(build_course_cohort_context(st, att, list(course = "ENGL 1110", classification = "Sophomore",
                                                        benchmark = "catalog", data_edges = rw01_settled_edges)),
               "college\" or \"gen_ed")

  testthat::local_edition(3)
  expect_snapshot(cat(format_course_cohort_context(p), sep = "\n"))
})

test_that("the MC02 words", {
  testthat::local_edition(3)
  expect_snapshot(cat(format_course_cohort_context(mc02_context()), sep = "\n"))
})

test_that("build_course_cohort_context() stops without a focal course, a college, an edge or the columns", {
  att <- keyed_attempts(test_students_mc, mc02_edges)
  expect_error(build_course_cohort_context(test_student_terms_mc, att,
    list(classification = "Freshman", college = "ARTS", data_edges = mc02_edges)), "opt\\$course")
  expect_error(build_course_cohort_context(test_student_terms_mc, att,
    list(course = c("SPAN 101", "PHIL 105"), classification = "Freshman", college = "ARTS",
         data_edges = mc02_edges)), "one focal course")
  expect_error(build_course_cohort_context(test_student_terms_mc, att,
    list(course = "SPAN 101", classification = "Freshman", data_edges = mc02_edges)), "college")
  expect_error(build_course_cohort_context(test_student_terms_mc, att,
    list(course = "SPAN 101", classification = "Freshman", college = "ARTS")), "edge")
  expect_error(build_course_cohort_context(test_student_terms_mc, att %>% select(-level),
    list(course = "SPAN 101", classification = "Freshman", college = "ARTS", data_edges = mc02_edges)), "level")
  expect_error(format_course_cohort_context(list()), "build_course_cohort_context")
})

test_that("the page's defaults are read off the data: classification, college, level, terms, campus", {
  d <- course_cohort_context_defaults("SPAN 101", test_student_terms_mc,
                                      keyed_attempts(test_students_mc, mc02_edges), mc02_edges,
                                      list(campus = c("ABQ", "EA")))
  expect_equal(d$classification, "Freshman")
  # The college of the takers' other lower-division courses (all ARTS here).
  expect_equal(d$college, "ARTS")
  expect_equal(d$level, "lower")
  # SPAN 101 is taken in Spring 2020 only: the page opens on every Spring to
  # the settled edge, and offers every term.
  expect_equal(d$term_type, "spring")
  expect_equal(d$terms, c(202010L, 202110L))
  expect_equal(d$choices$terms, c(202010L, 202080L, 202110L))
  expect_equal(d$choices$term_types, c("fall", "spring"))
  both <- course_cohort_context_defaults("SPAN 101", test_student_terms_mc,
                                         keyed_attempts(test_students_mc, mc02_edges), mc02_edges,
                                         list(term_type = c("fall", "spring")))
  expect_equal(both$terms, c(202010L, 202080L, 202110L))
  expect_error(course_cohort_context_defaults("SPAN 101", test_student_terms_mc,
                                              keyed_attempts(test_students_mc, mc02_edges), mc02_edges,
                                              list(term_type = "summer")),
               "names no term in the data: summer")
  # Only the home campuses the page's selection names.
  expect_equal(d$campus, "ABQ")
  expect_equal(d$choices$campuses, stats::setNames(c("ABQ", "GA"), CEDAR_CAMPUS_LABELS[c("ABQ", "GA")]))
  expect_equal(d$choices$classifications$student_classification, "Freshman")
  expect_null(course_cohort_context_defaults("SPAN 101", test_student_terms_mc,
                                             keyed_attempts(test_students_mc, mc02_edges), mc02_edges)$campus)
  expect_error(course_cohort_context_defaults("NOPE 101", test_student_terms_mc,
                                              keyed_attempts(test_students_mc, mc02_edges), mc02_edges),
               "no graded attempt")
})

test_that("the opening classification is read off the takers in the home campuses the page opens on (I60)", {
  # SPAN 101's two GA takers (MC_G1, MC_G2) are stated here as
  # concurrent-enrollment students; its four ABQ takers stay Freshman, the
  # commonest classification of the course's takers on every campus.
  st <- test_student_terms_mc %>%
    mutate(student_classification = if_else(student_campus %in% "GA",
                                            "Concurrent Enrollment", student_classification))
  att <- keyed_attempts(test_students_mc, mc02_edges)

  # A GA page opens on GA's takers: read off every taker it opened on
  # Freshman, a GA population none of the takers is in.
  ga <- course_cohort_context_defaults("SPAN 101", st, att, mc02_edges, list(campus = "GA"))
  expect_equal(ga$campus, "GA")
  expect_equal(ga$classification, "Concurrent Enrollment")
  expect_equal(ga$term_type, "spring")
  expect_equal(ga$level, "lower")

  abq <- course_cohort_context_defaults("SPAN 101", st, att, mc02_edges, list(campus = c("ABQ", "EA")))
  expect_equal(abq$campus, "ABQ")
  expect_equal(abq$classification, "Freshman")

  every <- course_cohort_context_defaults("SPAN 101", st, att, mc02_edges)
  expect_null(every$campus)
  expect_equal(every$classification, "Freshman")

  # GA is a home campus but, without MC_G1 and MC_G2's attempts, no taker's:
  # the page opens on every home campus and its takers.
  no_ga_takers <- course_cohort_context_defaults(
    "SPAN 101", st, att %>% filter(!student_id %in% c("MC_G1", "MC_G2")), mc02_edges,
    list(campus = "GA"))
  expect_null(no_ga_takers$campus)
  expect_equal(no_ga_takers$classification, "Freshman")
})

test_that("with programs the payload carries the focal course's balance table", {
  p <- build_course_cohort_context(
    test_student_terms_mc, keyed_attempts(test_students_mc, mc02_edges),
    list(course = "SPAN 101L", classification = "Freshman", college = "ARTS", level = "lower",
         min_n = 1L, data_edges = mc02_edges),
    programs = test_programs_mc
  )
  expect_true(is.data.frame(p$balance$smd_table))
  expect_null(mc02_context()$balance)
})
