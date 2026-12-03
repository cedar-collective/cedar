# downstream_glance() (R/features/downstream-glance.R): Course Dynamics >
# Downstream > At a Glance, five steps read off the payloads the other views
# already compute. Each step is checked against the payload it reads, on the
# fixture that payload's own tests use:
#
#   in_course     HIST 1110 on the designed data (get_course_outcome_rates)
#   coming_back   RP01, HIST 499 on ABQ: passed 6 anchors / 4 returned, failed 1 / 1
#   non_takers    HIST 101 against similar students: return 60% against 10%
#   next_courses  DS01, STAT 145 into STAT 245 on ABQ
#   prepared      MC02, SPAN 101 into SPAN 201 on ABQ: DFW 1 of 3 against 0 of 1
#
# A ready step is a figure with no sentence: what the bars measure, the bars,
# a verdict, and what the two compared groups differed on beforehand.

test_that("every step waits for its payload, and a course without admissions records says so", {
  rows <- downstream_glance()
  expect_equal(vapply(rows, `[[`, "", "step"), names(DOWNSTREAM_GLANCE_STEPS))
  expect_true(all(vapply(rows, `[[`, "", "status") == "pending"))
  # A step that is not ready says why and draws nothing.
  expect_false(anyNA(vapply(rows, `[[`, "", "note")))
  expect_true(all(vapply(rows, function(r) is.null(r$bars) && is.null(r$before), logical(1))))
  no_app <- downstream_glance(similar_available = FALSE)
  expect_equal(no_app[[3]]$status, "none")
})

test_that("the course's own step reads its DFW rate on the campus with the most attempts", {
  rates <- get_course_outcome_rates(keyed_attempts(test_students),
                                    list(course = "HIST 1110", data_edges = data_objects$cedar_edges),
                                    group_cols = c("campus", "college", "term", "subject_course"), min_n = 1L)
  row <- downstream_glance(dfw_by_term = rates)[[1]]
  expect_equal(row$status, "ready")
  expect_true(is.na(row$note))
  by_campus <- rates %>% dplyr::count(campus, wt = n_attempts, sort = TRUE)
  expect_equal(row$scope, by_campus$campus[[1]])
  scoped <- rates[rates$campus == row$scope, ]
  # One campus's rate, never a blend of campuses.
  expect_equal(row$bars$share, sum(scoped$n_dfw) / sum(scoped$n_attempts))
  testthat::local_edition(3)
  expect_snapshot(cat(row$measure, row$bars$text, row$verdict, sep = "\n"))
})

test_that("coming back sets the passers' return beside the non-passers'", {
  persistence <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp, opt = list(course = "HIST 499", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_rp))
  row <- downstream_glance(persistence = persistence)[[2]]
  expect_equal(row$status, "ready")
  expect_equal(row$scope, "ABQ")
  expect_equal(row$bars$label, c("Passed", "Did not pass"))
  # The early drop is neither group.
  not_passed <- persistence[!persistence$outcome %in% c("pass", "early drop"), ]
  expect_equal(row$bars$share, c(4 / 6, sum(not_passed$n_returned) / sum(not_passed$n_students)))
})

test_that("against non-takers reads the return finding and its verdict", {
  similar <- build_course_similar_students(ss_student_terms2, ss_attempts2, ss_app,
                                           ss_opt(course = "HIST 101", min_term_n = 1L))
  row <- downstream_glance(similar = similar)[[3]]
  finding <- course_similar_students_findings(similar)
  finding <- finding[finding$outcome == "return", ]
  expect_equal(row$status, "ready")
  expect_equal(row$bars$share, c(finding$taker, finding$similar) / 100)
  expect_equal(row$tone, "better")
  # ss_app holds no ACT score, so there is no check to show.
  expect_null(row$before)
  testthat::local_edition(3)
  expect_snapshot(cat(row$measure, paste(row$bars$label, row$bars$text), row$verdict, sep = "\n"))
})

test_that("next courses reads the headline of the campus with the most students who could have", {
  later <- ds_later_course()
  row <- downstream_glance(later = later)[[4]]
  heads <- later_course_headline(later)
  main <- heads[[which.max(vapply(heads, function(h) as.numeric(h$n_eligible), numeric(1)))]]
  expect_equal(row$status, "ready")
  expect_equal(row$scope, main$campus)
  expect_equal(row$bars$share[[1]], main$pct_took_y / 100)
  testthat::local_edition(3)
  expect_snapshot(cat(row$measure, paste(row$bars$label, row$bars$text), sep = "\n"))
})

test_that("prepared for it reads the two DFW rates and lists what the groups differed on", {
  testthat::local_edition(3)
  sequence <- suppressMessages(get_course_sequence_effect(
    test_students_mc, .impact_attempts, test_programs_mc, NULL,
    opt = list(course_x = "SPAN 101", course_y = "SPAN 201", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_mc, data_edges = .impact_edges))
  row <- downstream_glance(sequence = sequence)[[5]]
  expect_equal(row$status, "ready")
  expect_equal(row$bars$share, c(1 / 3, 0))
  expect_equal(row$verdict, "+33.3 points DFW")
  expect_equal(row$tone, "worse")
  # The groups are named as the bars name them, and each difference is the
  # balance table's row: Pell 1 of 3 against 1 of 1, first generation next.
  expect_equal(row$before$groups, row$bars$label)
  differed <- course_sequence_differences(sequence)$rows
  expect_equal(row$before$rows$measure, differed$label)
  expect_equal(row$before$rows$first, differed$treatment)
  expect_equal(row$before$rows$second, differed$control)
  expect_snapshot({
    cat(row$measure, "\n")
    as.data.frame(row$before$rows)
    cat(row$before$note, "\n")
  })

  # More differences than a card lists: the largest are kept, in order, and
  # the note says how many there were. Here the limit is one of the two.
  smd <- sequence$balance$smd_table
  expect_equal(sum(smd$balance_band %in% c("review", "substantial")), 2L)
  capped <- downstream_glance(sequence = sequence, max_differences = 1L)[[5]]
  expect_equal(capped$before$rows$measure, differed$label[[1]])
  expect_snapshot(cat(capped$before$note, "\n"))
})

test_that("groups that did not differ, or that nothing was measured about, say so and list nothing", {
  sequence <- suppressMessages(get_course_sequence_effect(
    test_students_mc, .impact_attempts, test_programs_mc, NULL,
    opt = list(course_x = "SPAN 101", course_y = "SPAN 201", campus = "ABQ", min_n = 1L),
    student_terms = test_student_terms_mc, data_edges = .impact_edges))
  # The same result with every difference banded small, then with no band.
  banded <- function(band) {
    sequence$balance$smd_table$balance_band <- band
    downstream_glance(sequence = sequence)[[5]]$before
  }
  testthat::local_edition(3)
  expect_equal(nrow(banded("small")$rows), 0L)
  expect_equal(nrow(banded("unavailable")$rows), 0L)
  expect_snapshot(cat(banded("small")$note, banded("unavailable")$note, sep = "\n"))
})

test_that("a gap between groups that were not alike is shown with what differed and takes no colour", {
  # ss_app_act: HIST 101's takers average 5 ACT points under their matches;
  # ss_app_act_alike: the same score on both sides.
  build <- function(app) build_course_similar_students(ss_student_terms2, ss_attempts2, app,
                                                       ss_opt(course = "HIST 101", term = 202010L))
  alike <- downstream_glance(similar = build(ss_app_act_alike))[[3]]
  expect_equal(alike$tone, "better")
  expect_equal(nrow(alike$before$rows), 0L)
  unlike <- downstream_glance(similar = build(ss_app_act))[[3]]
  expect_true(is.na(unlike$tone))
  # The verdict is the gap's, whichever way the groups differed: the card
  # shows the difference and does not withhold the comparison.
  expect_equal(unlike$verdict, alike$verdict)
  expect_equal(unlike$before$groups, unlike$bars$label)
  # Takers average 19, their matches 24.
  expect_equal(as.list(unlike$before$rows), list(measure = "ACT score", first = "19.0", second = "24.0"))
  testthat::local_edition(3)
  expect_snapshot(cat(unlike$verdict, unlike$before$note, alike$before$note, sep = "\n"))
})
