# downstream_glance() (R/features/downstream-glance.R): Course Dynamics >
# Downstream > At a Glance, four steps about the semesters after a course,
# read off the payloads the other views already compute. Each step is checked
# against the payload it reads, on the fixture that payload's own tests use:
#
#   coming_back   RP01, HIST 499 on ABQ. Next semester: passed 6 anchors / 4
#                 returned. Two on: passed 5 (Spring 2020 only) / 2 returned,
#                 failed 0 of 1. Three on is past the edge.
#   non_takers    HIST 101 against similar students: return 60% against 10%
#   next_courses  DS01, STAT 145 into STAT 245 on ABQ
#   prepared      MC02, SPAN 101 into SPAN 201 on ABQ: DFW 1 of 3 against 0 of 1
#
# A ready step is a figure with no sentence: what the bars measure, a panel of
# bars and a verdict for each semester or course, and what the two compared
# groups differed on beforehand.
#
# By Classification, under the steps, reads CB01 (RP01's HIST 499 students
# with a stated start of term), next semester on ABQ:
#
#   group            students  share  passed / back  did not pass / back
#   New students      2      2/7       2 / 1            0
#   Juniors              3      3/7       2 / 1            1 / 1
#   Seniors              1      1/7       1 / 1            0
#   Not known            1      1/7       1 / 1            0   (its early drop is in neither)
#
# Its comparison with similar students who did not take the course is read
# beside a course the fixtures have non-takers of, HIST 101 (every enrolled
# student took HIST 499), so the two halves of a row are two courses here:
# the view joins by the group's name, which is what is checked.
#
#   group      takers  with similar students  came back  similar students
#   Juniors       2             1               1 of 1       0%
#   Not known     3             2               0 of 2       0%

test_that("every step waits for its payload, and a course without admissions records says so", {
  rows <- downstream_glance()
  expect_equal(vapply(rows, `[[`, "", "step"), names(DOWNSTREAM_GLANCE_STEPS))
  expect_equal(names(DOWNSTREAM_GLANCE_STEPS), c("coming_back", "non_takers", "next_courses", "prepared"))
  expect_true(all(vapply(rows, `[[`, "", "status") == "pending"))
  # A step that is not ready says why and draws nothing.
  expect_false(anyNA(vapply(rows, `[[`, "", "note")))
  expect_true(all(vapply(rows, function(r) length(r$panels) == 0L && is.null(r$before), logical(1))))
  no_app <- downstream_glance(similar_available = FALSE)
  expect_equal(no_app[[2]]$status, "none")
  expect_equal(downstream_glance(later_courses = list())[[3]]$status, "none")
})

test_that("coming back sets the passers' return beside the non-passers', one, two and three semesters on", {
  persistence <- suppressMessages(get_course_persistence(
    test_students_rp, test_degrees_rp,
    opt = list(course = "HIST 499", campus = "ABQ", min_n = 1L, semesters = COURSE_PERSISTENCE_SEMESTERS),
    student_terms = cohort_student_terms_rp))
  row <- downstream_glance(persistence = persistence)[[1]]
  expect_equal(row$status, "ready")
  expect_equal(row$scope, "ABQ")
  expect_equal(vapply(row$panels, `[[`, "", "heading"), c("The next semester", "2 semesters later", "3 semesters later"))
  first <- row$panels[[1]]
  expect_equal(first$bars$label, c("Passed", "Did not pass"))
  # The early drop is neither group.
  not_passed <- persistence[persistence$semesters_later == 1L & !persistence$outcome %in% c("pass", "early drop"), ]
  expect_equal(first$bars$share, c(4 / 6, sum(not_passed$n_returned) / sum(not_passed$n_students)))
  # Under the bars, the gap with its ± after it, from the two counts.
  chance <- rate_gap_chance(4L, 6L, sum(not_passed$n_returned), sum(not_passed$n_students))
  expect_identical(first$gap, paste("Gap:", fmt_points(chance$gap, chance = chance$chance)))
  expect_true(is.na(row$panels[[3]]$gap))
  # Two on reads only the anchors whose second term has settled.
  expect_equal(row$panels[[2]]$bars$share[[1]], 2 / 5)
  # Three on reaches past the edge for every anchor: no bars.
  expect_null(row$panels[[3]]$bars)
  testthat::local_edition(3)
  expect_snapshot(for (p in row$panels) cat(p$heading, paste(p$bars$label, p$bars$text), p$verdict, sep = "\n"))
})

test_that("against non-takers reads each semester's return finding and its verdict", {
  similar <- build_course_similar_students(ss_student_terms2, ss_attempts2, ss_app,
                                           ss_opt(course = "HIST 101", min_term_n = 1L))
  row <- downstream_glance(similar = similar)[[2]]
  finding <- course_similar_students_findings(similar)
  next_term <- finding[finding$outcome == "return", ]
  expect_equal(row$status, "ready")
  expect_equal(row$panels[[1]]$bars$share, c(next_term$taker, next_term$similar) / 100)
  expect_equal(row$panels[[1]]$tone, "better")
  # The ± as the finding gives it: two of the gap's standard errors.
  expect_identical(row$panels[[1]]$gap, paste("Gap:", fmt_points(next_term$gap, chance = next_term$chance)))
  two_on <- finding[finding$outcome == "return_2", ]
  expect_equal(row$panels[[2]]$bars$share, c(two_on$taker, two_on$similar) / 100)
  # Three on is past the edge: not yet known.
  expect_null(row$panels[[3]]$bars)
  # ss_app holds no ACT score, so there is no check to show.
  expect_null(row$before)
  testthat::local_edition(3)
  expect_snapshot({
    cat(row$measure, "\n")
    for (p in row$panels) cat(p$heading, paste(p$bars$label, p$bars$text), p$verdict, sep = "\n")
  })
})

test_that("against non-takers names the students its run covers (M94)", {
  build <- function(...) build_course_similar_students(ss_student_terms2, ss_attempts2, ss_app,
                                                       ss_opt(course = "HIST 101", min_term_n = 1L, ...))
  scope <- function(similar) downstream_glance(similar = similar)[[2]]$scope
  testthat::local_edition(3)
  expect_snapshot({
    # No campus and no term chosen: every home campus, every term.
    cat(scope(build()), "\n")
    # One term, and one home campus.
    cat(scope(build(term = 202010L, campus = "ABQ")), "\n")
    # Terms of one type, and of two.
    cat(scope(build(term = c(202010L, 202110L))), "\n")
    cat(scope(build(term = c(202010L, 202080L))), "\n")
  })
})

test_that("next courses shows each later course taken most, on the campus with the most who could have", {
  later <- ds_later_course()
  row <- downstream_glance(later_courses = list(later, later))[[3]]
  heads <- later_course_headline(later)
  main <- heads[[which.max(vapply(heads, function(h) as.numeric(h$n_eligible), numeric(1)))]]
  expect_equal(row$status, "ready")
  expect_equal(row$scope, main$campus)
  expect_length(row$panels, 2L)
  expect_equal(row$panels[[1]]$heading, later$course_y_label)
  expect_equal(row$panels[[1]]$bars$share[[1]], main$pct_took_y / 100)
  testthat::local_edition(3)
  expect_snapshot(cat(row$measure, row$panels[[1]]$heading, paste(row$panels[[1]]$bars$label, row$panels[[1]]$bars$text),
                      sep = "\n"))
})

test_that("prepared for it reads the two DFW rates and lists what the groups differed on", {
  testthat::local_edition(3)
  sequence <- suppressMessages(get_course_sequence_effect(
    test_students_mc, .impact_attempts, test_programs_mc, NULL,
    opt = list(course_x = "SPAN 101", course_y = "SPAN 201", campus = "ABQ", min_n = 1L),
    student_terms = cohort_student_terms_mc, data_edges = .impact_edges))
  row <- downstream_glance(sequence = sequence)[[4]]
  panel <- row$panels[[1]]
  expect_equal(row$status, "ready")
  expect_equal(panel$bars$share, c(1 / 3, 0))
  expect_equal(panel$verdict, "+33.3 points DFW")
  expect_equal(panel$tone, "worse")
  # From 1 of 3 against 0 of 1.
  expect_identical(panel$gap, paste("Gap:", fmt_points(100 / 3, chance = 200 * sqrt((1 / 3) * (2 / 3) / 3))))
  # The groups are named as the bars name them, and each difference is the
  # balance table's row: Pell 1 of 3 against 1 of 1, first generation next.
  expect_equal(row$before$groups, panel$bars$label)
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
  capped <- downstream_glance(sequence = sequence, max_differences = 1L)[[4]]
  expect_equal(capped$before$rows$measure, differed$label[[1]])
  expect_snapshot(cat(capped$before$note, "\n"))
})

test_that("groups that did not differ, or that nothing was measured about, say so and list nothing", {
  sequence <- suppressMessages(get_course_sequence_effect(
    test_students_mc, .impact_attempts, test_programs_mc, NULL,
    opt = list(course_x = "SPAN 101", course_y = "SPAN 201", campus = "ABQ", min_n = 1L),
    student_terms = cohort_student_terms_mc, data_edges = .impact_edges))
  # The same result with every difference banded small, then with no band.
  banded <- function(band) {
    sequence$balance$smd_table$balance_band <- band
    downstream_glance(sequence = sequence)[[4]]$before
  }
  testthat::local_edition(3)
  expect_equal(nrow(banded("small")$rows), 0L)
  expect_equal(nrow(banded("unavailable")$rows), 0L)
  expect_snapshot(cat(banded("small")$note, banded("unavailable")$note, sep = "\n"))
})

test_that("a gap between groups whose ACT scores differed lists the scores and keeps its verdict and colour", {
  # ss_app_act: HIST 101's takers average 5 ACT points under their matches;
  # ss_app_act_alike: the same score on both sides.
  build <- function(app) build_course_similar_students(ss_student_terms2, ss_attempts2, app,
                                                       ss_opt(course = "HIST 101", term = 202010L))
  alike <- downstream_glance(similar = build(ss_app_act_alike))[[2]]
  expect_equal(alike$panels[[1]]$tone, "better")
  expect_equal(nrow(alike$before$rows), 0L)
  unlike <- downstream_glance(similar = build(ss_app_act))[[2]]
  # The card reports the ACT gap beside the return gap and draws no
  # conclusion from it: the verdict and its colour are the return gap's.
  expect_equal(unlike$panels[[1]]$verdict, alike$panels[[1]]$verdict)
  expect_equal(unlike$panels[[1]]$tone, "better")
  expect_equal(unlike$before$groups, unlike$panels[[1]]$bars$label)
  # Takers average 19, their matches 24.
  expect_equal(as.list(unlike$before$rows), list(measure = "ACT score", first = "19.0", second = "24.0"))
  testthat::local_edition(3)
  expect_snapshot(cat(unlike$panels[[1]]$verdict, unlike$before$note, alike$before$note, sep = "\n"))
})

test_that("CB01: by classification sets each group's share of the course beside who came back", {
  rows <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, cb01$opt,
                                                  student_terms = cb01$student_terms))
  campus <- downstream_glance_campus(rows)
  # The campus is the one the Coming Back step names.
  expect_equal(campus, "ABQ")
  expect_equal(downstream_glance(persistence = rows)[[1]]$scope, campus)
  view <- downstream_glance_by_classification(rows, campus, min_n = 1L)
  expect_equal(view$status, "ready")
  expect_equal(view$rows$group, c("New students", "Juniors", "Seniors", "Not known"))
  expect_false(any(view$rows$combined))
  # A group's students are those who passed or did not pass: Not known's
  # early drop is in neither, so the group is one student and not two.
  expect_equal(view$rows$n_students, c(2L, 3L, 1L, 1L))
  expect_equal(view$n_students, 7L)
  expect_equal(view$rows$share, c(2, 3, 1, 1) / 7)
  expect_equal(view$rows$n_passed, c(2L, 2L, 1L, 1L))
  expect_equal(view$rows$passed_rate, c(0.5, 0.5, 1, 1))
  expect_equal(view$rows$n_not_passed, c(0L, 1L, 0L, 0L))
  expect_equal(view$rows$not_passed_rate, c(NA, 1, NA, NA))
  expect_equal(view$rows$gap_pts, c(NA, -50, NA, NA))
  # The gap's ± is two standard errors from the two counts: Juniors' 1 of 2
  # who passed against 1 of 1 who did not. A group with one side has none.
  expect_equal(view$rows$gap_chance, c(NA, 200 * sqrt(0.5 * 0.5 / 2), NA, NA))
  # With 2 students needed, Seniors and Not known (one student each) are no
  # rows of their own: they are one last row together, with students and a
  # share and no rate, and the shares still add to the whole.
  guarded <- downstream_glance_by_classification(rows, campus, min_n = 2L)
  expect_equal(guarded$rows$group, c("New students", "Juniors", "2 smaller groups"))
  expect_equal(guarded$rows$combined, c(FALSE, FALSE, TRUE))
  expect_equal(guarded$rows$n_students, c(2L, 3L, 2L))
  expect_equal(guarded$n_students, view$n_students)
  expect_equal(sum(guarded$rows$share), 1)
  expect_equal(guarded$rows$passed_rate, c(0.5, 0.5, NA))
  expect_true(all(is.na(guarded$rows$not_passed_rate)))
  expect_true(is.na(guarded$rows$n_passed[[3]]) && is.na(guarded$rows$n_not_passed[[3]]))
  # One group under the guard is named in the singular.
  expect_equal(downstream_glance_by_classification(rows[rows$group != "Not known", ], campus, min_n = 2L)$rows$group[[3]],
               "1 smaller group")
})

test_that("CB01: by classification sets each group against similar students who did not take the course", {
  rows <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, cb01$opt,
                                                  student_terms = cb01$student_terms))
  st <- cb01$student_terms
  groups <- classification_groups(shown_classification(st$student_classification, st$classification_source),
                                  cb01$stages)$members
  opt <- list(course = "HIST 101", min_n = 1L, min_cell_n = 1L, data_edges = rp01_edges)
  similar <- suppressMessages(course_similar_students_by_group(st, ss_attempts2, ss_app, groups, opt))
  # The run the comparison follows: its home campuses, terms and cells.
  meta <- suppressMessages(build_course_similar_students(
    st, ss_attempts2, ss_app, c(opt, list(classification = "Junior", min_term_n = 1L))))$meta
  plain <- downstream_glance_by_classification(rows, "ABQ", min_n = 1L)
  view <- downstream_glance_by_classification(rows, "ABQ", min_n = 1L, similar_groups = similar, similar_meta = meta)
  # The rest of the table is as it was without the comparison.
  expect_null(plain$similar)
  expect_equal(view$rows[names(plain$rows)], plain$rows)
  expect_equal(view$rows$group, c("New students", "Juniors", "Seniors", "Not known"))
  # Juniors and Not known were compared; the other two groups have no taker.
  expect_equal(view$rows$similar_n, c(NA, 1L, NA, 2L))
  expect_equal(view$rows$similar_taker_rate, c(NA, 1, NA, 0))
  expect_equal(view$rows$similar_rate, c(NA, 0, NA, 0))
  expect_equal(view$rows$similar_gap_pts, c(NA, 100, NA, 0))
  # Each compared group's ± is the comparison's own (two of the matched gap's
  # standard errors), on the group's row.
  expect_equal(view$rows$similar_chance, similar$chance[match(c("New students", "Juniors", "Seniors", "Not known"), similar$group)])
  expect_false(anyNA(view$rows$similar_chance[c(2, 4)]))
  expect_true(all(is.na(view$rows$similar_tone)))
  # A group with takers and too few of them for a rate shows the takers who
  # had similar students, and no rate.
  under <- suppressMessages(course_similar_students_by_group(st, ss_attempts2, ss_app, groups,
                                                             utils::modifyList(opt, list(min_n = 2L))))
  guarded <- downstream_glance_by_classification(rows, "ABQ", min_n = 1L, similar_groups = under, similar_meta = meta)
  expect_equal(guarded$rows$similar_n, c(NA, 1L, NA, 2L))
  expect_equal(guarded$rows$similar_taker_rate, c(NA, NA, NA, 0))
  # The smaller groups together are no group's name: they have no comparison.
  combined <- downstream_glance_by_classification(rows, "ABQ", min_n = 2L, similar_groups = similar, similar_meta = meta)
  expect_equal(combined$rows$group, c("New students", "Juniors", "2 smaller groups"))
  expect_equal(combined$rows$similar_n, c(NA, 1L, NA))
  # Stated here: the Juniors' gap judged beyond chance, each way.
  judged <- function(verdict) {
    downstream_glance_by_classification(
      rows, "ABQ", min_n = 1L, similar_meta = meta,
      similar_groups = dplyr::mutate(similar, verdict = ifelse(group == "Juniors", .env$verdict, verdict)))$rows
  }
  expect_equal(judged("better")$similar_tone, c(NA, "better", NA, NA))
  expect_equal(judged("worse")$similar_tone, c(NA, "worse", NA, NA))
  expect_equal(judged("same")$similar_tone, rep(NA_character_, 4))
  testthat::local_edition(3)
  expect_snapshot({
    # Whose students the comparison reads, and what made two students similar.
    cat(view$similar$scope, "\n")
    cat(view$similar$matched_on, "\n")
    # A gap in a cell's words: none judged here, then each verdict.
    print(view$rows$similar_verdict)
    for (verdict in c("better", "worse", "same")) cat(judged(verdict)$similar_verdict[[2]], "\n")
  })
  expect_error(downstream_glance_by_classification(rows, "ABQ", similar_groups = similar), "similar_meta")
  expect_error(downstream_glance_by_classification(rows, "ABQ", similar_groups = dplyr::select(similar, -verdict),
                                                   similar_meta = meta), "verdict")
})

test_that("CB01: by classification reads one campus, and says so when it has nothing to read", {
  rows <- suppressMessages(get_course_persistence(test_students_rp, test_degrees_rp, cb01$opt,
                                                  student_terms = cb01$student_terms))
  view <- downstream_glance_by_classification(rows, "ABQ", min_n = 1L)
  # The same course taught on a second campus to fewer students: the campus
  # read stays ABQ, and its shares are of ABQ's students alone.
  second <- dplyr::mutate(rows[rows$group == "Seniors", ], campus = "EA")
  both <- dplyr::bind_rows(rows, second)
  expect_equal(downstream_glance_campus(both), "ABQ")
  expect_equal(downstream_glance_by_classification(both, "ABQ", min_n = 1L)$rows, view$rows)
  ea <- downstream_glance_by_classification(both, "EA", min_n = 1L)
  expect_equal(ea$rows$group, "Seniors")
  expect_equal(ea$rows$share, 1)
  # A group whose students all dropped early is in no row.
  dropped <- dplyr::mutate(rows, outcome = ifelse(group == "Seniors", "early drop", outcome))
  expect_false("Seniors" %in% downstream_glance_by_classification(dropped, "ABQ", min_n = 1L)$rows$group)
  # Nothing to read: a campus the course has no student on, a course whose
  # students all dropped early (no campus), and rows with no split.
  expect_equal(downstream_glance_by_classification(rows, "GA")$status, "none")
  all_dropped <- dplyr::mutate(rows, outcome = "early drop")
  expect_true(is.na(downstream_glance_campus(all_dropped)))
  none <- downstream_glance_by_classification(all_dropped, downstream_glance_campus(all_dropped))
  expect_equal(none$status, "none")
  expect_null(none$rows)
  expect_error(downstream_glance_by_classification(dplyr::select(rows, -group), "ABQ"),
               "run get_course_persistence\\(\\) with opt\\$split")
  expect_error(downstream_glance_by_classification(rows, c("ABQ", "EA")), "one campus code")
  testthat::local_edition(3)
  expect_snapshot(cat(downstream_glance_by_classification(rows, "GA")$note, none$note, sep = "\n"))
})
