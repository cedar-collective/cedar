# D2: the observational machinery.
#
#   R/branches/comparison.R  — build_comparison(), compute_balance()
#   R/cones/course-sequence-effect.R    — get_course_sequence_effect()
#
# These feed Course Dynamics > Downstream > Course Sequence. Their failure
# mode is a plausible-looking number, not an error, so these tests pin
# arithmetic, denominators, and who ends up in which group — not output shape.
# Downstream > Later Course, and the instructor balance check that also reads
# build_comparison(), are tested in test-later-course.R.
#
# NOTE: get_course_retention(), .compute_retention(), and .advance_n_terms()
# were removed from the former course-impact.R on 2026-08-01 — no callers, a name collision
# with cones/course-retention.R, and a duplicate of add_next_term_col().
# Course Dynamics > Retention is served by get_retention_trend() in that file,
# which has its own tests.

context("Course impact — observational machinery")

# ── build_comparison ─────────────────────────────────────────────────────────

# Covariates and ids come from MC02 (cedar_programs_mc / cedar_registrations_mc):
# six students, two campuses, varying GPA/Pell/first-gen, and a second program
# record for MC_A1 at 202110 so covariate-term selection has something to pick
# between.

test_that("groups are labelled from the id vectors, not from the data", {
  r <- suppressMessages(build_comparison(
    c("MC_A1", "MC_A2"), c("MC_A3", "MC_A4"), test_programs_mc, student_terms = test_student_terms_mc))
  expect_equal(r$n_treatment, 2)
  expect_equal(r$n_control, 2)
  expect_setequal(r$groups$student_id[r$groups$group == "treatment"], c("MC_A1", "MC_A2"))
  expect_setequal(r$groups$student_id[r$groups$group == "control"],   c("MC_A3", "MC_A4"))
})

test_that("a student with no program record is dropped from the comparison", {
  # Documents real behaviour: covariates come from an inner join on
  # cedar_programs, so a student with no record at or before their covariate
  # term leaves the comparison entirely. n_treatment therefore reports students
  # actually compared, which can be fewer than the ids passed in — any caller
  # displaying its own sample size alongside this can disagree with it.
  r <- suppressMessages(build_comparison(
    c("MC_A1", "ghost"), c("MC_A3", "MC_A4"), test_programs_mc, student_terms = test_student_terms_mc))
  expect_equal(r$n_treatment, 1)
  expect_false("ghost" %in% r$groups$student_id)
})

test_that("a student in both groups is counted once, as treatment", {
  # pool_ids is documented as needing to exclude treatment_ids; nothing enforces
  # it, so pin the fallback rather than leave it undefined.
  r <- suppressMessages(build_comparison(
    c("MC_A1"), c("MC_A1", "MC_A3"), test_programs_mc, student_terms = test_student_terms_mc))
  expect_equal(nrow(r$groups), 2)
  expect_equal(r$n_treatment, 1)
  expect_equal(r$n_control, 1)
  expect_equal(r$groups$group[r$groups$student_id == "MC_A1"], "treatment")
})

test_that("empty treatment or control is an explicit error, not a silent empty result", {
  expect_error(suppressMessages(build_comparison(
    character(0), c("MC_A3"), test_programs_mc, student_terms = test_student_terms_mc)))
  expect_error(suppressMessages(build_comparison(
    c("MC_A1"), character(0), test_programs_mc, student_terms = test_student_terms_mc)))
})

test_that("covariates are taken at or before the covariate term, most recent first", {
  # MC_A1 has two program records in MC02: 202010 (standing "Good") and 202110
  # ("Probation"). Neither branch may simply take the latest row.
  r <- suppressMessages(build_comparison(
    c("MC_A1"), c("MC_A3"), test_programs_mc, student_terms = test_student_terms_mc))
  # Default is the entry term (202010), so the later Probation row must not win.
  expect_equal(r$groups$academic_standing[r$groups$student_id == "MC_A1"], "Good")

  # Asking for a term at or after the later record does pick it up.
  r2 <- suppressMessages(build_comparison(
    c("MC_A1"), c("MC_A3"), test_programs_mc, student_terms = test_student_terms_mc,
    covariate_terms = tibble::tibble(student_id = "MC_A1", covariate_term = 202110L)))
  expect_equal(r2$groups$academic_standing[r2$groups$student_id == "MC_A1"], "Probation")
})

test_that("the frozen cumulative fields never reach the comparison groups", {
  # This is the regression guard for the whole change. inst_gpa, inst_credits_*
  # and overall_credits_* are stamped as of the data pull and repeat a student's
  # final totals on every historical row, so matching on them means matching on
  # the outcome. They are present in the fixture and must be dropped anyway.
  r <- suppressMessages(build_comparison(
    c("MC_A1"), c("MC_A3"), test_programs_mc, student_terms = test_student_terms_mc))

  banned <- c("inst_gpa", "inst_credits_attempted", "inst_credits_earned",
              "overall_credits_attempted", "overall_credits_earned")
  expect_equal(intersect(banned, names(r$groups)), character(0))
  expect_equal(intersect(banned, r$balance$smd_table$covariate), character(0))
})

test_that("current_unm_gpa is carried for description but never balanced on", {
  # Institution GPA is measured at the data pull — after the treatment and after
  # the outcome — so it cannot certify that the groups were comparable at the
  # point of comparison. It is still the best-covered summary of overall academic
  # strength (populated for ~4x as many students as the reconstruction), so it
  # rides along in `groups` for the profile table and is excluded from the SMDs.
  r <- suppressMessages(build_comparison(
    c("MC_A1"), c("MC_A3"), test_programs_mc, student_terms = test_student_terms_mc))

  expect_true("current_unm_gpa" %in% names(r$groups))
  expect_false("current_unm_gpa" %in% r$balance$smd_table$covariate)
})


# ── compute_balance ──────────────────────────────────────────────────────────

test_that("binary SMD matches the documented formula", {
  groups <- tibble::tibble(
    student_id = c("a", "b", "c", "d"),
    group      = c("treatment", "treatment", "control", "control"),
    first_gen  = c(TRUE, TRUE, FALSE, FALSE)
  )
  b <- compute_balance(groups)
  row <- dplyr::filter(b$smd_table, covariate == "first_gen")

  p_t <- 1; p_c <- 0; p_bar <- 0.5
  expect_equal(row$smd, (p_t - p_c) / sqrt(p_bar * (1 - p_bar)))
  expect_equal(row$value_treatment, 100)
  expect_equal(row$value_control, 0)
  expect_identical(row$balance_band, "substantial")
  expect_true(row$flagged)                    # Legacy alias for substantial only.
})

test_that("continuous SMD matches the documented formula", {
  groups <- tibble::tibble(
    student_id = c("a", "b", "c", "d"),
    group      = c("treatment", "treatment", "control", "control"),
    cum_gpa_entering = c(3.0, 3.4, 2.6, 3.0)
  )
  b <- compute_balance(groups)
  row <- dplyr::filter(b$smd_table, covariate == "cum_gpa_entering")

  mu_t <- mean(c(3.0, 3.4)); mu_c <- mean(c(2.6, 3.0))
  v_t  <- var(c(3.0, 3.4));  v_c  <- var(c(2.6, 3.0))
  expect_equal(row$smd, (mu_t - mu_c) / sqrt((v_t + v_c) / 2))
})

test_that("identical groups are perfectly balanced and unflagged", {
  groups <- tibble::tibble(
    student_id = c("a", "b", "c", "d"),
    group      = c("treatment", "treatment", "control", "control"),
    cum_gpa_entering = c(3.0, 3.4, 3.0, 3.4),
    first_gen  = c(TRUE, FALSE, TRUE, FALSE)
  )
  b <- compute_balance(groups)
  expect_true(all(b$smd_table$smd == 0))
  expect_true(all(b$smd_table$balance_band == "small"))
  expect_identical(b$overall_balance, "small")
  expect_false(any(b$smd_table$flagged))
})

test_that("zero variance yields NA rather than a divide-by-zero", {
  groups <- tibble::tibble(
    student_id = c("a", "b", "c", "d"),
    group      = c("treatment", "treatment", "control", "control"),
    cum_gpa_entering = c(3.0, 3.0, 3.0, 3.0)
  )
  b <- compute_balance(groups)
  row <- dplyr::filter(b$smd_table, covariate == "cum_gpa_entering")
  expect_true(is.na(row$smd))
  expect_identical(row$balance_band, "unavailable")
  expect_identical(b$overall_balance, "unavailable")
  expect_false(row$flagged)
})

test_that("SMD bands preserve both threshold boundaries", {
  smd <- c(NA_real_, 0, 0.0999, 0.10, -0.10, 0.25, -0.25, 0.2501, -0.2501)
  expect_identical(
    classify_smd_balance(smd),
    c("unavailable", "small", "small", "review", "review", "review",
      "review", "substantial", "substantial")
  )
  expect_identical(summarize_smd_balance(c("small", "review")), "review")
  expect_identical(summarize_smd_balance(c("small", "substantial")), "substantial")
  expect_identical(summarize_smd_balance(c("unavailable", "unavailable")), "unavailable")
})

test_that("the Course Sequence definition documents the measured-difference bands", {
  definition <- cedar_definition("course-sequence")
  copy <- paste(
    definition$summary,
    definition$limitations,
    collapse = " "
  )

  expect_identical(definition$version, "3.1.0")
  expect_match(copy, "a second time, after a first try that did not pass", fixed = TRUE)
  expect_match(copy, "below 0.10", fixed = TRUE)
  expect_match(copy, "0.10 through 0.25", fixed = TRUE)
  expect_match(copy, "above 0.25", fixed = TRUE)
  expect_match(copy, "do not", ignore.case = TRUE)
})

test_that("categorical covariates are returned as distributions, not SMDs", {
  groups <- tibble::tibble(
    student_id = letters[1:4],
    group      = c("treatment", "treatment", "control", "control"),
    gender     = c("F", "M", "F", "F")
  )
  b <- compute_balance(groups)
  expect_false("gender" %in% b$smd_table$covariate)
  expect_true("gender" %in% names(b$categorical))
  expect_setequal(unique(b$categorical$gender$group), c("treatment", "control"))
  # Percentages are within-group, so each group sums to 100.
  sums <- tapply(b$categorical$gender$pct, b$categorical$gender$group, sum)
  expect_true(all(abs(sums - 100) < 0.5))
})

test_that("sequence comparison states its limits once, collapsed in its header", {
  src <- readLines("../../server.R", warn = FALSE)
  start <- grep("output\\$cr_impact_sequence_ui <- renderUI", src)
  end <- grep("^  # Runs when Prepared for It \\(or At a Glance\\) is open", src)
  expect_length(end, 1L)
  expect_gt(end, start)
  block <- paste(src[start:(end - 1L)], collapse = "\n")

  calls <- regmatches(block, gregexpr("cedar_definition_plain\\(\"course-sequence\"\\)", block))[[1]]
  expect_length(calls, 1L)
  expect_match(block, "caution = ", fixed = TRUE)
  # The one collapsed panel besides the method slot holds the settings.
  panels <- regmatches(block, gregexpr("info_panel\\(\\s*\"[^\"]+\"", block))[[1]]
  expect_equal(gsub("info_panel\\(\\s*", "", panels), "\"Settings\"")
  # Both views run on the one shared picker: this view has none of its own.
  expect_false(grepl("cr_impact_seq_course_y", block, fixed = TRUE))
  expect_false(grepl("cr_impact_seq_run", block, fixed = TRUE))
})

test_that("Course Dynamics puts every after-the-course view under one Downstream tab", {
  ui_src <- paste(readLines("../../ui.R", warn = FALSE), collapse = "\n")
  expect_false(grepl('nav_panel\\(\\s*"Retention"', ui_src, perl = TRUE))
  expect_false(grepl('nav_panel\\(\\s*"Sequence Effect"', ui_src, perl = TRUE))
  expect_false(grepl('nav_panel\\(\\s*"Downstream Success"', ui_src, perl = TRUE))

  start <- regexpr('nav_panel\\(\\s*"Downstream"', ui_src, perl = TRUE)
  expect_gt(start, 0L)
  tab <- substr(ui_src, start, regexpr("\\) # end navset_tab", ui_src))
  # At a Glance, then one view a subtab, in story order: coming back, against
  # non-takers, the next courses; the comparison of the later course's
  # students is a section of Next Courses, under the module's own.
  ids <- c('id = "cr_downstream_view"', '"At a Glance", value = "glance"', 'uiOutput("cr_downstream_glance_ui")',
           '"Coming Back", value = "coming_back"', 'uiOutput("cr_impact_retention_ui")',
           '"Against Non-Takers", value = "non_takers"', 'courseCohortUI("cr_cohort")',
           '"Next Courses", value = "next_courses"', 'laterCourseUI("cr_later")',
           'uiOutput("cr_impact_sequence_ui")')
  expect_false(grepl('value = "prepared"', tab, fixed = TRUE))
  at <- vapply(ids, function(x) regexpr(x, tab, fixed = TRUE)[[1]], integer(1))
  expect_true(all(at > 0L))
  expect_false(is.unsorted(at))
})

test_that("each Downstream view runs on its own subtab's value", {
  # A view runs when cr_downstream_active() names its subtab: a value that no
  # longer matches ui.R leaves the view empty, with no error anywhere.
  ui_src <- paste(readLines("../../ui.R", warn = FALSE), collapse = "\n")
  tab <- substr(ui_src, regexpr('nav_panel\\(\\s*"Downstream"', ui_src, perl = TRUE), nchar(ui_src))
  values <- regmatches(tab, gregexpr('value = "[a-z_]+"', tab))[[1]]
  values <- gsub('value = "|"', "", values)
  server <- paste(readLines("../../server.R", warn = FALSE), collapse = "\n")
  cohort <- paste(readLines("../../R/modules/course-cohort.R", warn = FALSE), collapse = "\n")
  later <- paste(readLines("../../R/modules/later-course.R", warn = FALSE), collapse = "\n")
  runs <- c(
    glance = grepl('uiOutput("cr_downstream_glance_ui")', tab, fixed = TRUE),
    coming_back = grepl('cr_downstream_active() %in% "coming_back"', server, fixed = TRUE),
    non_takers = grepl('view() %in% c("glance", "non_takers")', cohort, fixed = TRUE),
    next_courses = grepl('LATER_COURSE_RUN_VIEWS <- c("glance", "next_courses")', later, fixed = TRUE),
    # The later-course comparison is a section of Next Courses and runs on it.
    next_courses = grepl('cr_downstream_active() %in% c("glance", "next_courses")', server, fixed = TRUE)
  )
  expect_true(all(runs))
  expect_true(all(names(runs) %in% values))
  expect_true(grepl('LATER_COURSE_LIST_VIEWS <- c("glance", "next_courses")', later, fixed = TRUE))
})

test_that("sequence effect uses one canonical Y outcome and scopes both courses", {
  fixture <- .sequence_audit_fixture
  result <- suppressMessages(get_course_sequence_effect(
    fixture$students,
    keyed_attempts(fixture$students, .impact_edges),
    fixture$programs,
    opt = list(
      course_x = "SEQ 101", course_y = "SEQ 201", campus = "ABQ", min_n = 1L
    ),
    data_edges = .impact_edges
  ))

  expect_equal(result$n_treatment, 2L)
  expect_equal(result$n_control, 3L)
  expect_equal(result$n_took_x_before_y, 2L)
  expect_equal(result$n_took_y_without_x, 3L)
  expect_equal(sum(result$outcomes$n), 5L)

  treatment_dfw <- result$outcomes %>%
    dplyr::filter(group == "treatment", outcome == "dfw") %>%
    dplyr::pull(n)
  expect_equal(treatment_dfw, 2L)
  expect_false(any(result$outcomes$group == "treatment" &
                     result$outcomes$outcome == "pass"))
  expect_match(result$y_attempt_rule, "earliest classifiable")
})

test_that("a student with a choice of attempts is read by the first pass of the earlier course and the DFW of a split term", {
  # `.sequence_repeat_fixture`, both campuses: SEQ_R1 passed SEQ 101 before
  # SEQ 201 and again after it (treatment, by the first pass); SEQ_D1 has an A
  # and an F in SEQ 201 in one term (one outcome, the DFW).
  fixture <- .sequence_repeat_fixture
  result <- suppressMessages(get_course_sequence_effect(
    fixture$students,
    keyed_attempts(fixture$students, .impact_edges),
    fixture$programs,
    opt = list(course_x = "SEQ 101", course_y = "SEQ 201", campus = c("ABQ", "EA"), min_n = 1L),
    data_edges = .impact_edges
  ))
  outcomes <- result$outcomes
  expect_equal(result$n_treatment, 3L)
  expect_equal(result$n_control, 4L)
  expect_equal(sum(outcomes$n), 7L)
  expect_equal(outcomes$n[outcomes$group == "treatment" & outcomes$outcome == "pass"], 1L)
  expect_equal(outcomes$n[outcomes$group == "control" & outcomes$outcome == "dfw"], 1L)
})

test_that("an active HS GPA band excludes and reports missing GPAs", {
  fixture <- .sequence_audit_fixture
  applicants <- tibble::tibble(
    student_id = fixture$ids,
    high_school_cum_gpa = c(3.0, NA, 3.2, 2.8, NA)
  )

  result <- suppressMessages(get_course_sequence_effect(
    fixture$students,
    keyed_attempts(fixture$students, .impact_edges),
    fixture$programs,
    applicants = applicants,
    opt = list(
      course_x = "SEQ 101", course_y = "SEQ 201", campus = "ABQ", min_n = 1L,
      hs_gpa_min = 2.5, hs_gpa_max = 3.5
    ),
    data_edges = .impact_edges
  ))

  expect_equal(result$n_missing_hs_gpa_excluded, 2L)
  expect_equal(result$n_treatment, 1L)
  expect_equal(result$n_control, 2L)
  expect_equal(sum(result$outcomes$n), 3L)
})

test_that("the control group splits into attempted-not-passed and never-sat X", {
  result <- .run_sequence_bands(.sequence_band_fixture, course_y = "SEQ 201")
  expect_equal(result$n_treatment, 2L)
  expect_equal(result$n_control, 4L)
  # Every Y attempt is in Fall 2020: one term, both groups, rates over min_n = 1.
  expect_equal(result$by_term$term, c(202080L, 202080L))
  expect_equal(result$by_term$group, c("treatment", "control"))
  expect_equal(result$by_term$n, c(2L, 4L))
  expect_equal(result$by_term$dfw_pct, c(100, 25))
  split <- result$control_split
  expect_equal(split$prior_x, c("attempted_not_passed", "no_prior_attempt"))
  expect_equal(split$n, c(1L, 3L))
  expect_equal(split$n_dfw, c(1L, 0L))
  expect_equal(split$dfw_pct, c(100, 0))
})

test_that("a second try is read at the second attempt, described as the student set off", {
  # `.sequence_retake_fixture`: SEQ_T1 and SEQ_T2 passed SEQ 101 first (2
  # DFW in 2); SEQ_RT1, SEQ_RT2 and SEQ_RS are on a second try (1 DFW in 3).
  result <- .run_sequence_bands(.sequence_retake_fixture, course_y = "SEQ 201", compare_with = "second_try")
  expect_equal(result$compare_with, "second_try")
  expect_equal(c(result$n_treatment, result$n_control), c(2L, 3L))
  outcomes <- result$outcomes
  expect_equal(outcomes$n[outcomes$group == "control" & outcomes$outcome == "dfw"], 1L)
  expect_equal(outcomes$n[outcomes$group == "control" & outcomes$outcome == "pass"], 2L)
  # Each by the term of the attempt read: SEQ_RT2's second try (Fall 2020, a
  # DFW), never its third (Spring 2021, an A); SEQ_RT1's second, Spring 2021.
  expect_equal(result$by_term$term, c(202080L, 202080L, 202110L))
  expect_equal(result$by_term$group, c("treatment", "control", "control"))
  expect_equal(result$by_term$n, c(2L, 2L, 1L))
  expect_equal(result$by_term$n_dfw, c(2L, 1L, 0L))
  # Described entering the first try (Spring 2020, not Pell), never the second
  # (Fall 2020 or later, Pell).
  profile <- result$group_profile
  expect_equal(profile$pct_pell[profile$group == "control"], 0)
  # What became of the seven first tries that did not pass.
  expect_equal(result$retakes, list(n_failed_first = 7L, n_no_time = 1L, n_retook = 4L,
                                    n_x_between = 1L, n_second_try = 3L))
  expect_equal(sum(course_sequence_retake_parts(result)$n), result$retakes$n_failed_first)

  # The default comparison is the one the page opens on, and reads no retakes.
  first <- .run_sequence_bands(.sequence_retake_fixture, course_y = "SEQ 201")
  expect_equal(first$compare_with, "no_prior_pass")
  expect_null(first$retakes)
  expect_equal(first$n_control, 10L)
  expect_error(.run_sequence_bands(.sequence_retake_fixture, course_y = "SEQ 201", compare_with = "retake"),
               "compare_with")
})

test_that("the second-try view names its groups and says what became of the first tries", {
  testthat::local_edition(3)
  second <- .run_sequence_bands(.sequence_retake_fixture, course_y = "SEQ 201", compare_with = "second_try")
  first <- .run_sequence_bands(.sequence_retake_fixture, course_y = "SEQ 201")
  expect_equal(course_sequence_group_labels(second), c("Passed SEQ 101 first", "Second try at SEQ 201"))
  expect_equal(course_sequence_group_labels(first), c("Passed SEQ 101 first", "No prior pass"))
  expect_equal(course_sequence_control_entry(second), "their first try at SEQ 201")
  expect_equal(course_sequence_control_entry(first), "SEQ 201")
  expect_equal(course_sequence_retake_parts(second)$n, c(3L, 1L, 2L, 1L))
  expect_error(course_sequence_retake_parts(first), "second-try")
  expect_snapshot({
    cat(course_sequence_headline(second)[[1]], sep = "\n")
    cat(format_course_sequence_retakes(second), sep = "\n")
  })
})

test_that("a group too small to compare is a condition of its own, said in a sentence", {
  testthat::local_edition(3)
  fixture <- .sequence_retake_fixture
  short <- function(...) tryCatch(suppressMessages(get_course_sequence_effect(
    fixture$students, keyed_attempts(fixture$students, .impact_edges), fixture$programs,
    applicants = fixture$applicants,
    opt = c(list(course_x = "SEQ 101", course_y = "SEQ 201", campus = "ABQ", compare_with = "second_try"), list(...)),
    data_edges = .impact_edges)), sequence_too_few = function(e) e)
  # Two passed SEQ 101 first and three are on a second try: both under four.
  both <- short(min_n = 4L)
  expect_s3_class(both, "sequence_too_few")
  expect_equal(both[c("n_treatment", "n_control", "min_n", "after_windows")],
               list(n_treatment = 2L, n_control = 3L, min_n = 4L, after_windows = FALSE))
  # A high-school GPA window from 3.1 leaves no one who passed SEQ 101 first.
  windowed <- short(min_n = 1L, hs_gpa_min = 3.1)
  expect_s3_class(windowed, "sequence_too_few")
  expect_equal(c(windowed$n_treatment, windowed$after_windows), c(0, 1))
  text <- function(e, compare_with = "second_try") course_sequence_too_few_text(c(
    list(course_x = "SEQ 101", course_y = "SEQ 201", compare_with = compare_with),
    e[c("n_treatment", "n_control", "min_n", "after_windows")]))
  expect_snapshot({
    cat(text(both), sep = "\n")
    cat(text(windowed), sep = "\n")
    cat(text(both, "no_prior_pass")[[1]], sep = "\n")
  })
})

test_that("the sequence over time is one row per term, never per calendar year", {
  # SEQ_C2's SEQ 201 attempt moves from Fall 2020 to Spring 2020: the same
  # calendar year as everyone else's, another term type. By year the control
  # group would be 4 students at 25%; by term it is 1 in Spring (passed) and
  # 3 in Fall (SEQ_C1 and SEQ_XC passed, SEQ_F1 did not: 33.3%).
  fixture <- .sequence_band_fixture
  moved <- fixture$students$student_id == "SEQ_C2" & fixture$students$subject_course == "SEQ 201"
  expect_equal(sum(moved), 1L)
  fixture$students$term[moved] <- 202010L
  result <- .run_sequence_bands(fixture, course_y = "SEQ 201")
  by_term <- result$by_term
  expect_equal(by_term$term, c(202010L, 202080L, 202080L))
  expect_equal(by_term$term_type, c("spring", "fall", "fall"))
  expect_equal(by_term$group, c("control", "treatment", "control"))
  expect_equal(by_term$n, c(1L, 2L, 3L))
  expect_equal(round(by_term$dfw_pct, 1), c(0, 100, 33.3))
  expect_equal(result$main_term_type, "fall")
  expect_equal(result$n_min_term, 1L)
})

test_that("outcomes are compared inside HS GPA bands and matched step by step", {
  fixture <- .sequence_band_fixture
  result <- .run_sequence_bands(fixture, course_y = "SEQ 201", min_band_n = 1L)
  bands <- result$by_hs_gpa_band
  expect_equal(as.character(bands$band), c("2.76 to 3.25", "2.76 to 3.25", "not on file", "not on file"))
  expect_equal(bands$group, c("treatment", "control", "treatment", "control"))
  expect_equal(bands$n, c(1L, 3L, 1L, 1L))
  expect_equal(bands$n_dfw, c(1L, 1L, 1L, 0L))
  # No cedar_student_terms here, so no one's credits are on record: matched on
  # credits too, every cell is "not on record" and the reading is the GPA band's.
  ladder <- result$closeness$ladder
  expect_equal(ladder$step, c("as_is", "hs_gpa", "credits", "aid", "act"))
  # The first step is the two groups as they are: the page's two rates.
  expect_equal(c(ladder$actual_pct[[1]], ladder$expected_pct[[1]]), course_sequence_rates(result)$pct)
  expect_equal(ladder$n_covered[2:3], c(2L, 2L))
  expect_equal(ladder$actual_pct[2:3], c(100, 100))
  # (1 x 1/3 + 1 x 0/1) / 2
  expect_equal(ladder$expected_pct[2:3], c(100 / 6, 100 / 6))
  expect_equal(as.character(unique(result$by_hs_gpa_credit_band$credit_band)), "not on record")
  # ACT is matched on only among students with a score: SEQ_T1 (20) beside
  # SEQ_F1 (19, did not pass); SEQ_T2 has none and is not kept at that step,
  # though every earlier step kept them.
  expect_equal(ladder$n_covered[[5]], 1L)
  expect_equal(ladder$n_focal[[5]], 2L)
  expect_equal(ladder$n_reference_used[[5]], 1L)
  expect_equal(ladder$expected_pct[[5]], 100)
  # One of two is half: the ACT step is still the closest.
  expect_equal(result$closeness$closest, "act")
  # Say the match on Pell were the closest: the verdict says what matching on
  # ACT too would keep, and how many have a score.
  aid <- modifyList(result, list(closeness = modifyList(result$closeness, list(closest = "aid"))))
  testthat::local_edition(3)
  expect_snapshot(cat(course_sequence_closeness_verdict(aid)))
  act <- dplyr::filter(result$closeness$balance, step == "as_is", measure == "unm_act_combined_score")
  expect_equal(c(act$n_focal_with, act$n_reference_with), c(1L, 3L))

  # A cell whose comparison students are under the guard supplies no rate,
  # and its students who passed first leave both sides: SEQ_T2 at two.
  guarded <- .run_sequence_bands(fixture, course_y = "SEQ 201", min_band_n = 2L)$closeness$ladder
  expect_equal(guarded$n_covered[2:3], c(1L, 1L))
  expect_equal(guarded$expected_pct[2:3], c(100 / 3, 100 / 3))

  # No applicants table: no bands and no matched reading.
  no_app <- fixture; no_app["applicants"] <- list(NULL)
  bare <- .run_sequence_bands(no_app, course_y = "SEQ 201")
  expect_null(bare$by_hs_gpa_band)
  expect_null(bare$by_hs_gpa_credit_band)
  expect_null(bare$closeness)
  expect_null(course_sequence_closeness(bare))
  expect_identical(format_course_sequence_closeness(bare), character(0))

  testthat::local_edition(3)
  expect_snapshot(cat(course_sequence_headline(result), sep = "\n"))
})

test_that("how close the comparison gets as the groups are matched on more", {
  # The fixed frame's treatment students had taken fewer credits than the
  # control students of their GPA band (scenario_tables.R).
  close <- .sequence_closeness(.sequence_cell_groups, .sequence_cell_outcomes, 1L)
  ladder <- close$ladder
  # No ACT column: the ACT step is not taken.
  expect_equal(ladder$step, c("as_is", "hs_gpa", "credits", "aid"))
  expect_equal(ladder$n_focal, rep(5L, 4L))
  # SC_T4 has no one with its GPA band and credits; SC_T5 no one with its Pell status too.
  expect_equal(ladder$n_covered, c(5L, 5L, 4L, 3L))
  expect_equal(ladder$actual_pct, c(40, 40, 25, 100 / 3))
  # As they are, 1 of 7; on the GPA band, (4 x 1/6 + 1 x 0) / 5; on credits
  # too, (2 x 1/2 + 1 x 0/3 + 1 x 0/1) / 4; on Pell too, (1 x 1 + 1 x 0 + 1 x 0) / 3.
  expect_equal(ladder$expected_pct, c(100 / 7, 100 * (4 * 1 / 6) / 5, 25, 100 / 3))
  expect_equal(ladder$gap, ladder$actual_pct - ladder$expected_pct)
  expect_equal(ladder$n_reference_used, c(7L, 7L, 6L, 3L))
  # The last step that keeps half the first group: three of five.
  expect_equal(close$closest, "aid")

  b <- close$balance
  at <- function(step, measure) b[b$step == step & b$measure == measure, ]
  # As they are, a measure's difference is the balance table's.
  smd <- compute_balance(.sequence_cell_groups)$smd_table
  expect_equal(at("as_is", "high_school_cum_gpa")$difference, smd$smd[smd$covariate == "high_school_cum_gpa"])
  expect_equal(at("as_is", "pell_eligible")$difference, smd$smd[smd$covariate == "pell_eligible"])
  # On credits, the comparison students count for their cell's students who
  # passed first: Pell 1 + 0 + (1 + 0 + 0) / 3 + 1 over 4, against 2 of 4.
  pell <- at("credits", "pell_eligible")
  expect_equal(c(pell$focal_value, pell$reference_value), c(0.5, (2 + 1 / 3) / 4))
  # Read on Pell's spread across both groups as they are (2 of 4 and 4 of 7),
  # so every step is on one scale.
  p_bar <- (2 / 4 + 4 / 7) / 2
  expect_equal(pell$difference, (0.5 - (2 + 1 / 3) / 4) / sqrt(p_bar * (1 - p_bar)))
  expect_equal(pell$band, "review")
  # Matched on Pell, the two agree; no one is first-generation, so that measure has no spread.
  expect_equal(c(at("aid", "pell_eligible")$difference, at("aid", "pell_eligible")$band), c("0", "small"))
  expect_equal(unique(b$band[b$measure == "first_gen"]), "unavailable")
  # A value not on record is left out of its measure only: SC_T4's Pell.
  expect_equal(at("as_is", "pell_eligible")$n_focal_with, 4L)

  # The guard is the comparison students in each cell: at two, SC_T4 leaves
  # on the GPA band (one at 3.5), SC_T5 on credits (one not on record), and
  # matched on Pell no cell has two.
  guarded <- .sequence_closeness(.sequence_cell_groups, .sequence_cell_outcomes, 2L)
  expect_equal(guarded$ladder$n_covered, c(5L, 4L, 3L, 0L))
  expect_true(is.na(guarded$ladder$gap[[4]]))
  # A step with no gap has no standard error either.
  expect_true(is.na(guarded$ladder$se[[4]]))
  expect_equal(guarded$closest, "credits")

  # The closest step is the last that keeps the share asked for: at 70%,
  # matching on Pell (three of five) keeps too few, and credits (four) is closest.
  rows <- dplyr::left_join(.sequence_cell_groups, .sequence_cell_outcomes, by = "student_id") %>%
    dplyr::mutate(event = y_outcome == "dfw", gpa = as.character(hs_gpa_band(high_school_cum_gpa)),
                  credits = as.character(entering_credit_band(total_credits_entering)),
                  pell = dplyr::coalesce(as.character(pell_eligible), "not on record"))
  steps <- list(as_is = character(0), gpa = "gpa", credits = c("gpa", "credits"), pell = c("gpa", "credits", "pell"))
  expect_equal(comparison_closeness(rows, steps, c(pell_eligible = "share"), 1L)$closest, "pell")
  expect_equal(comparison_closeness(rows, steps, c(pell_eligible = "share"), 1L, min_covered = 0.7)$closest, "credits")
  # Each step's gap carries its standard error over the cells it kept. As
  # they are, one cell, that is the two rates' own (statistics.md#two-rates).
  ladder <- comparison_closeness(rows, steps, c(pell_eligible = "share"), 1L)$ladder
  p_f <- mean(rows$event[rows$group == "treatment"])
  p_r <- mean(rows$event[rows$group == "control"])
  expect_equal(ladder$se[[1]], 100 * sqrt(p_f * (1 - p_f) / sum(rows$group == "treatment") +
                                            p_r * (1 - p_r) / sum(rows$group == "control")))
  # A step can match only the students a column marks: on credits among
  # SC_T1, SC_T2, SC_C1 and SC_C2, two of the five are kept, the rest not.
  rows$marked <- rows$student_id %in% c("SC_T1", "SC_T2", "SC_C1", "SC_C2")
  marked <- comparison_closeness(rows, steps, c(pell_eligible = "share"), 1L, among = list(credits = "marked"))$ladder
  expect_equal(marked$n_covered, c(5L, 5L, 2L, 3L))
  expect_equal(marked$n_reference_used[[3]], 2L)
  expect_equal(c(marked$actual_pct[[3]], marked$expected_pct[[3]]), c(50, 50))
  expect_error(comparison_closeness(rows, steps, c(pell_eligible = "share"), 1L, among = list(nope = "marked")), "among")

  expect_error(.sequence_closeness(dplyr::select(.sequence_cell_groups, -pell_eligible), .sequence_cell_outcomes, 1L),
               "pell_eligible")
  expect_error(.sequence_band_comparison(dplyr::select(.sequence_cell_groups, -total_credits_entering),
                                         .sequence_cell_outcomes), "total_credits_entering")
  rows <- dplyr::mutate(.sequence_cell_groups, event = TRUE, band = NA_character_)
  expect_error(comparison_closeness(rows, list(as_is = character(0), gpa = "band"), c(first_gen = "share"), 1L),
               "never NA")
  expect_error(comparison_closeness(dplyr::mutate(rows, band = "x"), list(character(0)), c(first_gen = "share"), 1L),
               "needs a name")

  # The cells behind it, by GPA band and credits.
  cells <- .sequence_band_comparison(.sequence_cell_groups, .sequence_cell_outcomes)
  ug <- dplyr::filter(cells$by_cell, band == "2.76 to 3.25", credit_band == "Under 30")
  expect_equal(ug$group, c("treatment", "control"))
  expect_equal(ug$n, c(2L, 2L))
  expect_equal(ug$dfw_pct, c(50, 50))

  # The page's reading of it: each step, then the verdict.
  result <- list(course_x = "SEQ 101", closeness = close)
  view <- course_sequence_closeness(result)
  expect_equal(view$closest$step, "aid")
  expect_equal(view$steps$apart[[3]], "Pell eligibility")
  expect_length(view$steps$apart[[4]], 0L)
  # Each step's gap with how far chance alone could move it, two of its
  # standard errors, and whether it is larger.
  expect_equal(view$steps$chance, 2 * close$ladder$se)
  expect_identical(view$steps$beyond, abs(close$ladder$gap) > 2 * close$ladder$se)
  testthat::local_edition(3)
  expect_snapshot(cat(format_course_sequence_closeness(result), sep = "\n"))
  # The verdict when matching on GPA alone keeps under half (say it kept two
  # of the five), and when nothing does.
  narrow <- close
  narrow$ladder$n_covered[[2]] <- 2L
  narrow$closest <- "as_is"
  first <- modifyList(result, list(closeness = narrow))
  expect_snapshot(cat(course_sequence_closeness_verdict(first)))
  none <- modifyList(result, list(closeness = modifyList(close, list(closest = NA_character_))))
  expect_null(course_sequence_closeness(none)$closest)
  expect_snapshot(cat(course_sequence_closeness_verdict(none)))
})

test_that("a large group's expected rate is computed, never lost to integer overflow (I143)", {
  rate <- standardize_rate(standardize_large_cells, "cell", "focal", "reference", 10L)
  expect_identical(rate$n_focal_covered, 60000L)
  expect_equal(c(rate$actual_pct, rate$expected_pct), c(10, 20))
})

test_that("a gap term by term reads only the cells with enough of the second group", {
  g <- standardized_gap_by(gap_by_cells, "term", 5L)
  expect_identical(g$term, c(202180L, 202280L))
  expect_identical(g$n_covered, c(10L, 4L))
  expect_equal(g$gap, c(0, -25))
  expect_equal(g$se, 100 * sqrt(c(0.0375, 0.071875)))
  loose <- standardized_gap_by(gap_by_cells, "term", 1L)
  expect_equal(c(loose$actual_pct[[1]], loose$expected_pct[[1]]), c(65, 37.5))
  expect_identical(nrow(standardized_gap_by(gap_by_cells, "term", 50L)), 0L)
  expect_error(standardized_gap_by(gap_by_cells[-3], "term", 5L), "n_f")
})

test_that("an ACT window keeps both groups inside it and reports the students with no score", {
  result <- .run_sequence_bands(.sequence_band_fixture, course_y = "SEQ 201", act_min = 18)
  expect_equal(result$n_missing_act_excluded, 2L)
  expect_equal(result$n_treatment, 1L)
  expect_equal(result$n_control, 2L)
  no_app <- .sequence_band_fixture; no_app["applicants"] <- list(NULL)
  expect_error(.run_sequence_bands(no_app, course_y = "SEQ 201", act_min = 18), "ACT window")
})

test_that("several later-course codes are one course: each student once, at the earliest attempt", {
  fixture <- .sequence_band_fixture
  family <- .run_sequence_bands(fixture, course_y = c("SEQ 201", "SEQ 201X"))
  expect_equal(family$course_y, c("SEQ 201", "SEQ 201X"))
  expect_equal(family$n_treatment, 3L)
  expect_equal(family$n_control, 4L)
  treated <- family$outcomes %>% dplyr::filter(group == "treatment")
  expect_equal(treated$outcome, c("dfw", "pass"))
  expect_equal(treated$n, c(2L, 1L))
  testthat::local_edition(3)
  expect_snapshot(cat(course_sequence_headline(family)[1], sep = "\n"))
})

test_that("every table that names an instructor beside outcomes waits for the instructor gate", {
  server <- paste(readLines("../../server.R", warn = FALSE), collapse = "\n")
  # Retention: the breakout is honoured only behind the gate.
  expect_true(grepl("isTRUE(input$cr_ret_by_instructor) && isTRUE(dfw_authenticated())", server, fixed = TRUE))
  # The modules that name instructors, show the rates of a topic one
  # instructor taught (Topics), or write a section's CRN beside its rate
  # (Overview's Grading Across Sections), or draw an instructor's rate as a
  # dot (DFW's Instructors Term by Term), are handed the shared flag.
  expect_equal(lengths(regmatches(server, gregexpr("instructor_access = dfw_authenticated", server, fixed = TRUE))), 6L)
  # Grading Across Sections names a section's instructor only while the gate
  # is open: in a dot's hover text, and in the table that sits where the gate
  # was.
  sections <- paste(readLines("../../R/modules/course-section-spread.R", warn = FALSE), collapse = "\n")
  expect_true(grepl("section_strip_data(p, shown_type(), with_instructor = isTRUE(instructor_access()))", sections, fixed = TRUE))
  expect_true(grepl("if (isTRUE(instructor_access())) reactable::reactableOutput(session$ns(\"taught_table\"))\n      else instructorGateUI(session$ns(\"instructor_gate\"))",
                    sections, fixed = TRUE))
  expect_true(grepl("output$taught_table <- reactable::renderReactable({\n      req(isTRUE(instructor_access()))", sections, fixed = TRUE))
  expect_identical(lengths(regmatches(sections, gregexpr("section_instructor_table(", sections, fixed = TRUE))), 1L)
  # Instructors Term by Term: a dot is one instructor's rate, named the same
  # way, only while the gate is open.
  gap <- paste(readLines("../../R/modules/course-instructor-gap.R", warn = FALSE), collapse = "\n")
  expect_true(grepl("section_strip_data(p, shown_type(), with_instructor = isTRUE(instructor_access()))", gap, fixed = TRUE))
  expect_true(grepl("if (isTRUE(instructor_access())) reactable::reactableOutput(session$ns(\"taught_table\"))\n      else instructorGateUI(session$ns(\"instructor_gate\"))",
                    gap, fixed = TRUE))
  expect_true(grepl("output$taught_table <- reactable::renderReactable({\n      req(isTRUE(instructor_access()))", gap, fixed = TRUE))
  expect_identical(lengths(regmatches(gap, gregexpr("section_instructor_table(", gap, fixed = TRUE))), 1L)
  # Later Course: the breakdown and its balance check render only while open.
  later <- paste(readLines("../../R/modules/later-course.R", warn = FALSE), collapse = "\n")
  expect_true(grepl("if (access) .later_course_instructor_reactable(later_course_instructor_table(r), r)\n      else instructorGateUI(ns(\"instructor_gate\"))",
                    later, fixed = TRUE))
  expect_true(grepl("if (access) .later_course_balance_section(r)", later, fixed = TRUE))
  expect_true(grepl("later_course_view(r, ns, isTRUE(instructor_access()))", later, fixed = TRUE))
  cohort <- paste(readLines("../../R/modules/course-cohort.R", warn = FALSE), collapse = "\n")
  expect_true(grepl("req(s, nrow(s$instructors) > 0L, isTRUE(instructor_access()))", cohort, fixed = TRUE))
  pathways <- paste(readLines("../../R/modules/pathways.R", warn = FALSE), collapse = "\n")
  expect_true(grepl("output$ge_instructor_table <- reactable::renderReactable({\n      req(isTRUE(instructor_access()))",
                    pathways, fixed = TRUE))
})

test_that("cross-department follow-ons are not treated as invalid sequences", {
  # The later-course picker and its caveat live in later-course.R since the
  # two In a Later Course views share it.
  src <- paste(c(readLines("../../server.R", warn = FALSE),
                 readLines("../../R/modules/later-course.R", warn = FALSE)), collapse = "\n")

  expect_false(grepl("probably reflects who enrols", src, fixed = TRUE))
  expect_false(grepl("cr_impact_seq_pair_note", src, fixed = TRUE))
  expect_false(grepl("cr_impact_inst_pair_note", src, fixed = TRUE))
})

test_that("balance values preserve meaningful continuous precision", {
  ui_helpers <- new.env(parent = globalenv())
  sys.source("../../R/modules/ui-helpers.R", envir = ui_helpers)
  values <- ui_helpers$cedar_format_balance_value(
    c(3.234, 3, 57.04, NA_real_),
    c("continuous", "continuous", "binary", "continuous")
  )

  expect_equal(values, c("3.23", "3.00", "57.0", "—"))
})

# ── course_sequence_headline ────────────────────────────────────────────────
#
# The page's first sentence over the cone's payload (R/features/course-report.R).
# MC02, SPAN 101 -> SPAN 201 on ABQ: MC_A1, MC_A2 and MC_A4 passed SPAN 101 in
# 202010 and took SPAN 201 in 202080 (MC_A1 F, the others pass); MC_G1 passed
# SPAN 101 on GA, out of the ABQ scope, so their ABQ SPAN 201 (A) is control.
# Treatment DFW 1 of 3; control 0 of 1.

test_that("course_sequence_headline says the two rates, their counts and the balance verdict", {
  testthat::local_edition(3)
  result <- suppressMessages(get_course_sequence_effect(
    test_students_mc, .impact_attempts, test_programs_mc, NULL,
    opt = list(course_x = "SPAN 101", course_y = "SPAN 201", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_mc, data_edges = .impact_edges
  ))
  expect_equal(result$n_treatment, 3L)
  expect_equal(result$n_control, 1L)
  headline <- course_sequence_headline(result)
  expect_length(headline, 2L)
  expect_snapshot(cat(headline, sep = "\n"))

  # The verdict names the most imbalanced covariate and counts the flagged ones.
  smd <- result$balance$smd_table
  n_flagged <- sum(smd$balance_band %in% "substantial")
  if (n_flagged > 0) expect_match(headline[2], paste0("on ", n_flagged, " of "))
  else expect_match(headline[2], "did not differ substantially")

  # Rounding is the display's: the sentence is built from the counts.
  expect_match(headline[1], "33.3% of the time (1 of 3)", fixed = TRUE)
  expect_match(headline[1], "0.0% (0 of 1)", fixed = TRUE)
  expect_match(headline[1], "a higher rate, by 33.3 points", fixed = TRUE)
})

test_that("the differences are the balance table's flagged rows, largest first, as a page shows them", {
  result <- suppressMessages(get_course_sequence_effect(
    test_students_mc, .impact_attempts, test_programs_mc, NULL,
    opt = list(course_x = "SPAN 101", course_y = "SPAN 201", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_mc, data_edges = .impact_edges
  ))
  smd <- result$balance$smd_table
  differed <- course_sequence_differences(result)
  expect_equal(differed$measured, sum(smd$balance_band != "unavailable"))
  flagged <- smd[smd$balance_band %in% c("review", "substantial"), ]
  flagged <- flagged[order(-abs(flagged$smd)), ]
  expect_equal(differed$rows$covariate, flagged$covariate)
  expect_equal(differed$rows$band, flagged$balance_band)
  # Pell: 1 of the 3 who passed SPAN 101 first, the 1 who had not.
  pell <- differed$rows[differed$rows$covariate == "pell_eligible", ]
  expect_equal(c(pell$label, pell$treatment, pell$control), c("Pell eligibility", "33.3%", "100.0%"))

  # The order is the function's, whatever order the balance table arrives in.
  reversed <- result
  reversed$balance$smd_table <- smd[rev(seq_len(nrow(smd))), ]
  expect_equal(course_sequence_differences(reversed)$rows$covariate, flagged$covariate)
  expect_gt(abs(flagged$smd[[1]]), abs(flagged$smd[[2]]))

  # A characteristic banded small is measured and is not a difference.
  small <- result
  small$balance$smd_table$balance_band[small$balance$smd_table$covariate == "pell_eligible"] <- "small"
  expect_false("pell_eligible" %in% course_sequence_differences(small)$rows$covariate)
  expect_equal(course_sequence_differences(small)$measured, differed$measured)

  # One to review is a difference, listed after the substantial one; the
  # headline counts only the substantial, so it reads as if that row were small.
  band_first_gen <- function(band) {
    out <- result
    out$balance$smd_table$balance_band[out$balance$smd_table$covariate == "first_gen"] <- band
    out
  }
  expect_equal(course_sequence_differences(band_first_gen("review"))$rows$band, c("substantial", "review"))
  expect_equal(course_sequence_headline(band_first_gen("review")), course_sequence_headline(band_first_gen("small")))
  # No balance table is nothing measured, not an error.
  none <- result
  none$balance <- list(smd_table = NULL)
  expect_equal(course_sequence_differences(none)$measured, 0L)
  expect_equal(nrow(course_sequence_differences(none)$rows), 0L)
  broken <- result
  broken$balance$smd_table$smd <- NULL
  expect_error(course_sequence_differences(broken), "lacks smd")
})

test_that("course_sequence_headline stops on a payload without its tables", {
  expect_error(course_sequence_headline(list(course_x = "A", course_y = "B")), "lacks")
})

# ── The shared balance table and the sequence view's over-time reading ──────
#
# Every Downstream comparison reads its balance through cedar_balance_rows()
# (R/modules/ui-helpers.R) and the sequence view reads its two rates and
# their trend through course_sequence_rates() / course_sequence_trend()
# (R/features/course-report.R). MC02 again: SPAN 101 -> SPAN 201 on ABQ.

test_that("the balance table has a row per measured characteristic, then the described ones", {
  result <- suppressMessages(get_course_sequence_effect(
    test_students_mc, .impact_attempts, test_programs_mc, NULL,
    opt = list(course_x = "SPAN 101", course_y = "SPAN 201", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_mc, data_edges = .impact_edges
  ))
  smd <- result$balance$smd_table
  described <- tibble::tibble(measure = "Current UNM GPA", value_treatment = "3.10",
                              value_control = "2.90", note = "Description, not as evidence")
  rows <- cedar_balance_rows(result$balance, c("Passed first", "No prior pass"), described)

  expect_equal(names(rows), c("Measure", "Passed first", "No prior pass", "With a value", "Difference", "Reading"))
  expect_equal(nrow(rows), nrow(smd) + 1L)
  # The measured rows keep the cone's order (largest difference first), each
  # read through its band; the described row has no difference.
  measured <- rows[seq_len(nrow(smd)), ]
  expect_equal(measured$Reading, unname(CEDAR_BALANCE_READING[smd$balance_band]))
  expect_equal(grepl("⚠", measured$Difference), smd$balance_band == "substantial")
  expect_equal(measured$`With a value`, paste0(smd$n_treatment, " / ", smd$n_control))
  binary <- smd$type == "binary" & !is.na(smd$value_treatment)
  expect_true(all(grepl("%$", measured$`Passed first`[binary])))
  expect_false(any(grepl("%$", measured$`Passed first`[smd$type == "continuous"])))
  expect_equal(unlist(rows[nrow(rows), ], use.names = FALSE),
               c("Current UNM GPA", "3.10", "2.90", "—", "—", "Description, not as evidence"))
})

test_that("the balance verdict follows the table's most serious band", {
  for (band in c("small", "review", "substantial", "unavailable")) {
    expect_type(cedar_balance_verdict(list(overall_balance = band)), "character")
  }
  expect_false(identical(cedar_balance_verdict(list(overall_balance = "small")),
                         cedar_balance_verdict(list(overall_balance = "substantial"))))
  expect_error(cedar_balance_rows(list(smd_table = tibble::tibble(covariate = "x")), c("A", "B")), "lacks")
})

test_that("the sequence view's rates, chart and trend verdicts read the cone's by_term", {
  testthat::local_edition(3)
  result <- suppressMessages(get_course_sequence_effect(
    test_students_mc, .impact_attempts, test_programs_mc, NULL,
    opt = list(course_x = "SPAN 101", course_y = "SPAN 201", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_mc, data_edges = .impact_edges
  ))
  rates <- course_sequence_rates(result)
  expect_equal(rates$group, c("treatment", "control"))
  expect_equal(rates$dfw, c(1L, 0L))
  expect_equal(rates$total, c(3L, 1L))

  trend <- course_sequence_trend(result)
  # One verdict per term type and group with a rate, the passed-first group first.
  with_rate <- result$by_term[!is.na(result$by_term$dfw_pct), ]
  expect_equal(nrow(trend), nrow(dplyr::distinct(with_rate, term_type, group)))
  expect_equal(trend$group, c("treatment", "control"))
  # MC02 has one Fall a group: too few terms to judge.
  expect_equal(unique(trend$direction), "too_few_terms")
  # A line is named for its group and nothing more.
  built <- plotly::plotly_build(plot_course_sequence_trend(result))
  expect_equal(vapply(built$x$data, function(d) d$name, character(1)), c("Passed SPAN 101 first", "No prior pass"))
  # A term type with no rate draws nothing.
  expect_null(plot_course_sequence_trend(result, "summer"))
})
