# Tests for course-outcomes.R functions
# Tests R/cones/course-outcomes.R: next_term_persistence, get_course_persistence,
# get_course_outcomes
#
# Uses test_students (from fixtures/designed_test_data.R).
#
# Reference values (from designed_test_data.R fixtures):
#   HIST 1110 (all terms): 23 pass, 4 fail, 9 late drop
#   next_term_persistence(HIST 1110, min_n=1):
#     pass: 21 anchors, 0 returned (23 passes less two in 202110, whose next
#           term is beyond the data; no later-term enrollment in fixture)
#     fail:  4 students, 0 returned
#     late drop: 9 students, 0 returned
#   get_course_persistence(HIST 1110, min_n=1): 3 rows (pass/fail/late drop)
#   RP01 (HIST 499): pass 6 anchors / 4 returned; fail 1/1; early drop 1/1;
#     agrees with get_retention_trend() ret_1 (see designed_test_data.R)
#   get_course_outcomes(HIST 1110, min_n=1):
#     dfw_trend: 4 rows (grades assigned across all 4 terms in fixture)
#     instructor_dfw: 1 row

context("Course Outcomes")


# =============================================================================
# next_term_persistence() tests
# =============================================================================

test_that("next_term_persistence returns correct structure", {
  filtered <- test_students %>%
    filter(subject_course == "HIST 1110",
           registration_status_code %in% c("RE", "RS", "RR", "DR", "DG", "DW")) %>%
    dedup_enrollment(level = "course")

  result <- next_term_persistence(filtered, test_students, test_degrees, opt = list(min_n = 1),
                                  student_terms = test_student_terms)

  expect_s3_class(result, "data.frame")
  expect_true("subject_course" %in% names(result))
  expect_true("outcome"        %in% names(result))
  expect_true("n_students"     %in% names(result))
  expect_true("n_returned"     %in% names(result))
  expect_true("pct_returned"   %in% names(result))
})

test_that("next_term_persistence classifies pass, fail, and late drop outcomes for HIST 1110", {
  # Fixture has W grades, which are kept distinct from non-W failing grades.
  filtered <- test_students %>%
    filter(subject_course == "HIST 1110",
           registration_status_code %in% c("RE", "RS", "RR", "DR", "DG", "DW")) %>%
    dedup_enrollment(level = "course")

  result <- next_term_persistence(filtered, test_students, test_degrees, opt = list(min_n = 1),
                                  student_terms = test_student_terms)

  expect_setequal(result$outcome, c("pass", "fail", "late drop"))
})

test_that("next_term_persistence student counts match fixture for HIST 1110", {
  filtered <- test_students %>%
    filter(subject_course == "HIST 1110",
           registration_status_code %in% c("RE", "RS", "RR", "DR", "DG", "DW")) %>%
    dedup_enrollment(level = "course")

  result <- next_term_persistence(filtered, test_students, test_degrees, opt = list(min_n = 1),
                                  student_terms = test_student_terms)

  pass_row <- result[result$outcome == "pass", ]
  fail_row  <- result[result$outcome == "fail",  ]
  late_row  <- result[result$outcome == "late drop",  ]

  # 23 passes, less H11-SP11-001/002: they passed in 202110, the last fixture
  # term, so their next regular term is unobservable -- excluded, not "gone".
  expect_equal(pass_row$n_students, 21)
  expect_equal(fail_row$n_students,   4)
  expect_equal(late_row$n_students,   9)
})

test_that("next_term_persistence pass group has zero returns in fixture", {
  # Fixture has no later-term enrollment for HIST 1110 pass students
  filtered <- test_students %>%
    filter(subject_course == "HIST 1110",
           registration_status_code %in% c("RE", "RS", "RR", "DR")) %>%
    dedup_enrollment(level = "course")

  result <- next_term_persistence(filtered, test_students, test_degrees, opt = list(min_n = 1),
                                  student_terms = test_student_terms)

  pass_row <- result[result$outcome == "pass", ]
  expect_equal(pass_row$n_returned, 0L)
})

test_that("next_term_persistence respects min_n filter", {
  filtered <- test_students %>%
    filter(subject_course == "HIST 1110",
           registration_status_code %in% c("RE", "RS", "RR", "DR")) %>%
    dedup_enrollment(level = "course")

  # min_n=10 should exclude the drop group (6 students) and reduce rows
  result_high <- next_term_persistence(filtered, test_students, test_degrees, opt = list(min_n = 10),
                                       student_terms = test_student_terms)
  result_low  <- next_term_persistence(filtered, test_students, test_degrees, opt = list(min_n = 1),
                                  student_terms = test_student_terms)

  expect_lte(nrow(result_high), nrow(result_low))
  expect_true(all(result_high$n_students >= 10))
})

test_that("next_term_persistence returns empty tibble when all final_grades are NA", {
  # Replace all grades with NA and use non-DR status: no outcome can be classified
  no_grades <- test_students %>%
    filter(subject_course == "HIST 1110") %>%
    mutate(final_grade = NA_character_,
           registration_status_code = "RE") %>%
    dedup_enrollment(level = "course")

  result <- next_term_persistence(no_grades, test_students, test_degrees, opt = list(min_n = 1),
                                  student_terms = test_student_terms)
  expect_equal(nrow(result), 0)
})

test_that("persistence excludes cohorts whose next term is not complete", {
  filtered <- tibble::tibble(
    student_id = c("OLD", "RECENT"),
    term = c(202580L, 202610L),
    subject_course = "HIST 1110",
    registration_status_code = STATUS_REGISTERED[[1]],
    final_grade = "A",
    campus = "ABQ"
  )
  all_students <- dplyr::bind_rows(
    filtered,
    tibble::tibble(
      student_id = "ADVANCE", term = 202680L, subject_course = "OTHER 100",
      registration_status_code = STATUS_REGISTERED[[1]], final_grade = NA_character_,
      campus = "ABQ"
    )
  )
  edges <- list(
    last_enrolled = 202680L,
    last_enrolled_complete = 202660L,
    last_graded = 202610L
  )

  result <- suppressMessages(next_term_persistence(
    filtered, all_students, test_degrees, opt = list(min_n = 1L, data_edges = edges),
    student_terms = tibble::tibble(
      student_id = c("OLD", "RECENT", "ADVANCE"),
      term = c(202580L, 202610L, 202680L), enrolled = TRUE
    )
  ))

  expect_equal(result$n_students, 1L)
  expect_equal(result$n_returned, 0L)
})

test_that("persistence excludes anchors beyond the graded longitudinal edge", {
  filtered <- tibble::tibble(
    student_id = c("GRADED", "PARTIAL"),
    term = c(202580L, 202610L),
    subject_course = "HIST 1110",
    registration_status_code = STATUS_REGISTERED[[1]],
    final_grade = "A",
    campus = "ABQ"
  )
  all_students <- dplyr::bind_rows(
    filtered,
    tibble::tibble(
      student_id = "PARTIAL", term = 202660L, subject_course = "OTHER 100",
      registration_status_code = STATUS_REGISTERED[[1]], final_grade = NA_character_,
      campus = "ABQ"
    )
  )
  edges <- list(
    last_enrolled = 202680L,
    last_enrolled_complete = 202660L,
    last_graded = 202580L
  )

  result <- suppressMessages(next_term_persistence(
    filtered, all_students, test_degrees, opt = list(min_n = 1L, data_edges = edges),
    student_terms = tibble::tibble(
      student_id = c("GRADED", "PARTIAL", "PARTIAL"),
      term = c(202580L, 202610L, 202660L), enrolled = TRUE
    )
  ))

  expect_equal(result$n_students, 1L)
  expect_equal(result$n_returned, 0L)
})


# =============================================================================
# RP01 — "returned next term" means registered or graduated (ISSUES.md I17)
# =============================================================================

test_that("persistence counts graduates as returned and a next-term early drop as not", {
  result <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp,
    opt = list(course = "HIST 499", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_rp
  ))
  pass <- result[result$outcome == "pass", ]

  # RP_GRAD (graduated) returned; RP_DROP (only a DR row next term) did not;
  # RP_REP counts once per term taken, in numerator and denominator alike.
  expect_equal(pass$n_students, 6L)
  expect_equal(pass$n_returned, 4L)
  expect_equal(pass$pct_returned, 4 / 6)
  expect_equal(result$n_returned[result$outcome == "fail"], 1L)
  expect_equal(result$n_returned[result$outcome == "early drop"], 1L)
  expect_true(all(result$n_returned <= result$n_students))
})

test_that("persistence reads two and three terms on from the anchors whose later term has settled", {
  result <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp,
    opt = list(course = "HIST 499", campus = "ABQ", min_n = 1L, semesters = 1:3),
    student_terms = test_student_terms_rp
  ))
  one <- result[result$semesters_later == 1L, ]
  two <- result[result$semesters_later == 2L, ]
  # The next term is unchanged by asking for more.
  expect_equal(one$n_returned[one$outcome == "pass"], 4L)
  # Two on is Spring 2021, reached only from Spring 2020: 5 passers, of whom
  # RP_GRAD (graduated) and RP_REP (enrolled) count; the failure and the early
  # drop did not come back.
  expect_equal(two$n_students[two$outcome == "pass"], 5L)
  expect_equal(two$n_returned[two$outcome == "pass"], 2L)
  expect_equal(two$n_students[two$outcome != "pass"], c(1L, 1L))
  expect_equal(two$n_returned[two$outcome != "pass"], c(0L, 0L))
  # Three on is past the settled edge for every anchor: no row, never a zero.
  expect_false(3L %in% result$semesters_later)
  expect_error(get_course_persistence(test_students_rp, test_degrees_rp,
                                      opt = list(course = "HIST 499", semesters = 0L),
                                      student_terms = test_student_terms_rp), "semesters")
})

test_that("CB01: persistence by classification counts each course term in the group its student began it in", {
  result <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, cb01$opt,
                                                    student_terms = cb01$student_terms))
  # The groups in the order a page lists them: a first term, the stages in the
  # file's order, an unknown start last.
  expect_equal(levels(result$group), c("New students", "Juniors", "Seniors", "Not known"))
  expect_equal(paste(result$group, result$outcome),
               c("New students pass", "Juniors fail", "Juniors pass", "Seniors pass", "Not known early drop",
                 "Not known pass"))
  expect_equal(result$n_students, c(2L, 1L, 2L, 1L, 1L, 1L))
  expect_equal(result$n_returned, c(1L, 1L, 1L, 1L, 1L, 1L))
  # The groups add to the course's own counts: 6 passing course terms, 4 back.
  whole <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, cb01$opt[c("course", "campus", "min_n")], student_terms = cb01$student_terms))
  expect_equal(c(sum(result$n_students[result$outcome == "pass"]), sum(result$n_returned[result$outcome == "pass"])),
               c(whole$n_students[whole$outcome == "pass"], whole$n_returned[whole$outcome == "pass"]))
  expect_equal(c(whole$n_students[whole$outcome == "pass"], whole$n_returned[whole$outcome == "pass"]), c(6L, 4L))
  expect_false("group" %in% names(whole))
  # The guard is each group's outcome's: with 2, only the two groups with two passers stay.
  guarded <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp,
                                                     utils::modifyList(cb01$opt, list(min_n = 2L)),
                                                     student_terms = cb01$student_terms))
  expect_equal(paste(guarded$group, guarded$outcome), c("New students pass", "Juniors pass"))
})

test_that("CB01: a classification in no stage keeps its own name, after the stages", {
  # With Senior taken out of the stages file, it is listed under its own name.
  opt <- cb01$opt
  opt$stages <- cb01$stages[cb01$stages$classification != "Senior", ]
  result <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, opt,
                                                    student_terms = cb01$student_terms))
  expect_equal(levels(result$group), c("New students", "Juniors", "Senior", "Not known"))
  expect_equal(result$n_students[result$group == "Senior"], 1L)
  # A split needs the student-term table, names a split CEDAR has, and stops
  # on a course term with no student-term.
  expect_error(suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, cb01$opt,
    context = build_retention_context(test_students_rp, test_degrees_rp, list(),
                                      student_terms = cb01$student_terms))),
    "reads cedar_student_terms")
  expect_error(suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, utils::modifyList(cb01$opt, list(split = "shoe_size")),
    student_terms = cb01$student_terms)), "`by` is one of")
  expect_error(suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, cb01$opt,
    context = build_retention_context(test_students_rp, test_degrees_rp, list(),
                                      student_terms = cb01$student_terms),
    student_terms = cb01$student_terms[cb01$student_terms$student_id != "RP_GONE", ])),
    "have no row on cedar_student_terms")
})

test_that("CB01: a first term here or a later one, apart by how a first term's student arrived", {
  result <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, utils::modifyList(cb01$opt, list(split = "first_term")),
    student_terms = cb01$student_terms))
  expect_equal(levels(result$group),
               c("New first-time students", "New transfer students", "Continuing students", "Start not on record"))
  # RP_EDROP's previous term has no graded report: it is an earlier term all
  # the same, so the student is continuing. RP_BACK has none and no arrival.
  expect_equal(paste(result$group, result$outcome),
               c("New first-time students pass", "New transfer students pass", "Continuing students early drop",
                 "Continuing students fail", "Continuing students pass", "Start not on record pass"))
  expect_equal(result$n_students, c(1L, 1L, 1L, 1L, 3L, 1L))
  expect_equal(result$n_returned, c(0L, 1L, 1L, 1L, 2L, 1L))
  # A source the table does not define has no group, and stops the call.
  odd <- cb01$student_terms
  odd$classification_source[odd$student_id == "RP_GRAD" & odd$term == 202010L] <- "guessed"
  expect_error(suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, utils::modifyList(cb01$opt, list(split = "first_term")), student_terms = odd)),
    "classification_source holds guessed")
})

test_that("CB01: how a student arrived is carried to every later term of theirs at the level", {
  opt <- utils::modifyList(cb01$opt, list(split = "arrival"))
  result <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, opt,
                                                    student_terms = cb01$student_terms))
  expect_equal(levels(result$group), c("Started first-time", "Started as a transfer", "Start not on record"))
  # RP_REP's Fall 2020 term is a continuing term of a student who arrived as
  # a transfer: both of their course terms are in that group.
  expect_equal(paste(result$group, result$outcome),
               c("Started first-time pass", "Started as a transfer pass", "Start not on record early drop",
                 "Start not on record fail", "Start not on record pass"))
  expect_equal(result$n_students, c(1L, 2L, 1L, 1L, 3L))
  expect_equal(result$n_returned, c(0L, 2L, 1L, 1L, 2L))
  # The arrival is the one at the term's own level. Give RP_GONE an earlier
  # term at another level: their first term as an undergraduate is still the
  # one they arrived first-time in.
  earlier <- cb01$student_terms[cb01$student_terms$student_id == "RP_GONE" & cb01$student_terms$term == 202010L, ]
  earlier$term <- 201980L
  earlier$student_level <- "GR"
  earlier$classification_source <- "no_earlier_term"
  two_levels <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, opt, student_terms = dplyr::bind_rows(cb01$student_terms, earlier)))
  expect_equal(two_levels, result)
})

test_that("persistence and the retention trend agree on who returned", {
  persistence <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp,
    opt = list(course = "HIST 499", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_rp
  ))
  trend <- suppressMessages(get_retention_trend(
    test_students_rp,
    opt = list(course = "HIST 499", campus = "ABQ", n_terms = 1L, min_n = 1L),
    degrees = test_degrees_rp, student_terms = test_student_terms_rp
  ))

  # The trend's cohort is registered anchors: the graded outcomes, not early drops.
  graded <- persistence[persistence$outcome != "early drop", ]
  expect_equal(sum(graded$n_students), sum(trend$n))
  expect_equal(sum(graded$n_returned), sum(trend$n * trend$ret_1))
})

test_that("persistence refuses to run without degrees", {
  expect_error(
    get_course_persistence(test_students_rp, NULL,
                           opt = list(course = "HIST 499", min_n = 1L),
                           student_terms = test_student_terms_rp),
    "degrees are required"
  )
})


# =============================================================================
# get_course_outcomes() tests
# =============================================================================

# The outcome analyses read cedar_attempts (ADR-001 step 7): test_attempts is
# test_students' attempt table, gen_ed_assoc_attempts the Gen Ed fixture's.
test_that("get_course_outcomes returns correct list structure", {
  result <- get_course_outcomes(test_attempts, opt = list(course = "HIST 1110", min_n = 1, data_edges = data_objects$cedar_edges))

  expect_type(result, "list")
  expect_false("persistence"   %in% names(result))  # get_course_persistence() owns it
  expect_true("dfw_trend"      %in% names(result))
  expect_true("instructor_dfw" %in% names(result))
  expect_true("courses"        %in% names(result))
})

test_that("get_course_persistence has pass/fail/late drop rows for HIST 1110", {
  result <- get_course_persistence(test_students, test_degrees,
                                   opt = list(course = "HIST 1110", min_n = 1, data_edges = data_objects$cedar_edges),
                                   student_terms = test_student_terms)

  expect_equal(nrow(result), 3)
  expect_setequal(result$outcome, c("pass", "fail", "late drop"))
})

test_that("get_course_outcomes dfw_trend has 4 rows for HIST 1110 (grades in all 4 terms)", {
  # Designed fixture assigns grades to HIST 1110 across all 4 terms
  result <- get_course_outcomes(test_attempts, opt = list(course = "HIST 1110", data_edges = data_objects$cedar_edges))

  expect_equal(nrow(result$dfw_trend), 4)
  expect_true("dfw_pct" %in% names(result$dfw_trend))
})

test_that("get_course_outcomes instructor_dfw has required columns", {
  result <- get_course_outcomes(gen_ed_assoc_attempts, opt = list(course = "HIST 1110", data_edges = data_objects$cedar_edges))

  expect_gt(nrow(result$instructor_dfw), 0)
  expect_true("instructor_name" %in% names(result$instructor_dfw))
  expect_true("dfw_pct"        %in% names(result$instructor_dfw))
  expect_true("course_avg_dfw" %in% names(result$instructor_dfw))
  expect_true("dfw_diff"       %in% names(result$instructor_dfw))
  expect_setequal(result$instructor_dfw$instructor_name, c("Adams, Erin", "Baker, Lee"))
  expect_false("instructor_last_name" %in% names(result$instructor_dfw))
})

test_that("get_course_outcomes dfw_diff equals instructor_dfw_pct minus course_avg", {
  result <- get_course_outcomes(test_attempts, opt = list(course = "HIST 1110", data_edges = data_objects$cedar_edges))

  if (nrow(result$instructor_dfw) > 0) {
    expected_diff <- round(result$instructor_dfw$dfw_pct - result$instructor_dfw$course_avg_dfw, 3)
    expect_equal(result$instructor_dfw$dfw_diff, expected_diff)
  }
})

test_that("get_course_outcomes requires opt$course", {
  expect_error(get_course_outcomes(test_attempts),
               regexp = "opt\\$course is required")
})

test_that("get_course_outcomes returns empty tibbles for nonexistent course", {
  result <- get_course_outcomes(test_attempts, opt = list(course = "NONEXISTENT 9999", data_edges = data_objects$cedar_edges))

  expect_equal(nrow(result$dfw_trend),      0)
  expect_equal(nrow(result$instructor_dfw), 0)
})

test_that("get_course_persistence only contains the requested course", {
  result <- get_course_persistence(test_students, test_degrees,
                                   opt = list(course = "HIST 1110", min_n = 1, data_edges = data_objects$cedar_edges),
                                   student_terms = test_student_terms)

  expect_true(all(result$subject_course == "HIST 1110"))
})

test_that("get_course_outcomes reads its DFW trend and instructor DFW from the attempt table alone", {
  result <- get_course_outcomes(test_attempts, opt = list(course = "HIST 1110", data_edges = data_objects$cedar_edges))
  expect_equal(nrow(result$dfw_trend),      4)
  expect_equal(nrow(result$instructor_dfw), 1)
})

test_that("course persistence keeps the same course separate by campus", {
  result <- suppressMessages(get_course_persistence(
    gen_ed_assoc_students, test_degrees,
    opt = list(course = "HIST 1110", min_n = 1L),
    student_terms = test_student_terms_gen_ed_assoc
  ))

  expect_true("campus" %in% names(result))
  expect_setequal(result$campus, c("ABQ", "EA"))
  expect_true(all(result$n_students <= 3L))
})
