# Courses > Drops: get_drop_term_series() (cones/drop-term-series.R),
# build_drops() (features/drops.R) and what the page draws
# (features/drops-view.R), on EC-11 (test_course_terms_regstats; its counts
# are stated in designed_test_data.R) and the shared fixture.

test_that("each term's early drops are of its registrations and its late withdrawals of its students at census", {
  s <- get_drop_term_series(test_course_terms_regstats, list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds))
  t <- s$terms
  expect_equal(t$term, c(201880L, 201980L, 202080L, 202180L))
  # EC-11: registered, early and late added over every fall course-term.
  expect_equal(t$registrations, c(161, 200, 398, 120))
  expect_equal(t$early_drops, c(2, 6, 18, 0))
  expect_equal(t$at_census, c(159, 194, 380, 120))
  expect_equal(t$late_withdrawals, c(4, 8, 20, 0))
  expect_equal(t$early_pct, 100 * c(2, 6, 18, 0) / c(161, 200, 398, 120))
  expect_equal(t$late_pct, 100 * c(4, 8, 20, 0) / c(159, 194, 380, 120))
})

test_that("a term with no grades yet is in progress: counted so far, out of the trend", {
  s <- get_drop_term_series(test_course_terms_regstats,
                            list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds, min_trend_terms = 3))
  expect_equal(s$terms$in_progress, c(FALSE, FALSE, FALSE, TRUE))
  expect_equal(s$terms$in_trend, c(TRUE, TRUE, TRUE, FALSE))
  expect_equal(s$trend$early$n_terms, 3L)
  expect_equal(s$trend$late$last_term, 202080L)
  expect_equal(s$meta$complete_edge, 202080L)
  # Through the edges the app had before Fall 2021 registered, it is not read.
  s <- get_drop_term_series(test_course_terms_regstats, list(term_type = "fall", data_edges = rp01_edges))
  expect_equal(max(s$terms$term), 202080L)  # MAX-TERM-OK: the series' own last term, under test
})

test_that("a scope reads its campuses and groups by teaching campus and section length", {
  opt <- list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds)
  abq <- get_drop_term_series(test_course_terms_regstats, c(opt, list(campus = "ABQ")))$terms
  expect_equal(abq$at_census[abq$term == 202080L], 320)
  by_campus <- get_drop_term_series(test_course_terms_regstats, opt, group_cols = "campus")$terms
  fall20 <- by_campus[by_campus$term == 202080L, , drop = FALSE]
  expect_equal(fall20$campus, c("ABQ", "EA"))
  expect_equal(fall20$late_withdrawals, c(20, 0))
  expect_equal(fall20$at_census, c(320, 60))
  # EA's first two falls have 5 and 10 students at census, under the floor of 30.
  ea <- by_campus[by_campus$campus == "EA", , drop = FALSE]
  expect_equal(ea$shown, c(FALSE, FALSE, TRUE))
})

test_that("a course-term the schedule lists with no class list is counted apart, never as no drops", {
  s <- get_drop_term_series(test_course_terms, list(term_type = "spring", data_edges = data_objects$cedar_edges, thresholds = regstats_history_opt()$thresholds))
  expect_equal(s$meta$schedule_only, 48L)
  expect_false(anyNA(s$terms$registrations))
  # Spring 2019 is in the schedule alone: it is no term at all, not one with no drops.
  expect_equal(s$terms$term, c(202010L, 202110L))
})

test_that("the series stops on a scope it cannot read", {
  opt <- list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds)
  expect_error(get_drop_term_series(test_course_terms_regstats, list(data_edges = ec11_drops_edges)), "one term type")
  expect_error(get_drop_term_series(test_course_terms_regstats, list(term_type = c("fall", "spring"),
                                                                     data_edges = ec11_drops_edges)), "one term type")
  expect_error(get_drop_term_series(test_course_terms_regstats, list(term_type = "fall",
                                                                     data_edges = list(last_enrolled = 202180L))),
               "last_graded")
  expect_error(get_drop_term_series(test_course_terms_regstats, opt, group_cols = "subject_course"), "group_cols")
  expect_error(get_drop_term_series(test_course_terms_regstats, opt, group_cols = "length_format"), "length_format")
  expect_error(get_drop_term_series(test_course_terms_regstats, list(term_type = "summer", data_edges = ec11_drops_edges)),
               "no summer")
})

test_that("a code's format is named from the file, and a code with no row is not classified", {
  named <- section_format_name("length", c("1", " 1H ", "2H", "INT", "NF", "", NA, "ZZ"), CEDAR_SECTION_FORMATS)
  expect_s3_class(named, "factor")
  expect_equal(as.character(named), c("Full term", "First half", "Second half", "Intersession", "Another calendar",
                                      "Another calendar", "Not classified", "Not classified"))
  expect_error(section_format_name("room", "1", CEDAR_SECTION_FORMATS), "axis")
})

test_that("the payload reads each section length, a course-term with none recorded as blank", {
  p <- build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds))
  lengths <- p$by$length_format$terms
  fall20 <- lengths[lengths$term == 202080L, , drop = FALSE]
  expect_equal(as.character(fall20$length_format), c("Full term", "First half"))
  expect_equal(fall20$at_census, c(350, 30))
  expect_equal(names(p$by), unname(DROPS_BY))
  spring <- build_drops(test_course_terms, test_attempts, test_student_terms, test_dims, CEDAR_SECTION_FORMATS,
                        list(term_type = "spring", data_edges = data_objects$cedar_edges, thresholds = regstats_history_opt()$thresholds))
  expect_true("Another calendar" %in% as.character(spring$by$length_format$terms$length_format))
})

test_that("At a Glance draws a term in progress as a point of its own and finds its figure in the last complete term", {
  p <- build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds))
  rows <- prepare_drops_glance_plot_data(p, "late")
  expect_equal(levels(rows$line), c("Withdrew late", "Fall 2021 so far"))
  expect_equal(rows$term[rows$line == "Fall 2021 so far"], 202180L)
  expect_equal(drops_in_progress_labels(p), "Fa 21")
  found <- drops_glance_takeaway(p, "late")
  expect_equal(found$term, 202080L)
  expect_equal(found$figure, "5.3%")
  expect_equal(found$parts$value, "20")
  expect_equal(found$parts$label, "of 380 students at census")
  table <- drops_glance_table(p, "early")
  expect_equal(table$term[[1]], "Fall 2021, so far")
  expect_equal(table$k, c(0, 18, 6, 2))
  expect_equal(table$share[[2]], 18 / 398)
})

test_that("Where sets the group with the highest rate against every course, in complete terms only", {
  p <- build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds))
  rows <- prepare_drops_where_plot_data(p, "campus", "late")
  expect_equal(levels(rows$line), c("ABQ", "EA", DROPS_EVERY_COURSE))
  expect_false(202180L %in% rows$term)
  expect_equal(rows$term[rows$line == "EA"], 202080L)
  found <- drops_where_takeaway(p, "campus", "late")
  expect_equal(found$term, 202080L)
  expect_equal(found$parts$label, c("ABQ", DROPS_EVERY_COURSE))
  expect_equal(found$value, 100 * 20 / 320 - 100 * 20 / 380)
  table <- drops_where_table(p, "campus")
  expect_equal(table$term, 202080L)
  expect_equal(table$rows$group, c(DROPS_EVERY_COURSE, "ABQ", "EA"))
  expect_equal(table$rows$at_census, c(380, 320, 60))
  expect_equal(table$rows$late_share, c(20 / 380, 20 / 320, 0))
  # Three complete falls are too few to judge under the page's four; EA's
  # line has one term at the floor.
  expect_equal(table$rows$late_trend, rep(unname(CEDAR_TREND_WORDS[["too_few_terms"]]), 3))
  judged <- drops_where_table(build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                                          list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds, min_trend_terms = 3)),
                              "campus")
  expect_equal(judged$rows$late_trend[[1]], unname(CEDAR_TREND_WORDS[["steady"]]))
  range <- drops_where_range(p, "late")
  expect_equal(range[[1]], 0)
  expect_gte(range[[2]], 100 * 20 / 320)
})

test_that("a group under the floor in the latest complete term is not drawn", {
  p <- build_drops(test_course_terms, test_attempts, test_student_terms, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "spring", data_edges = data_objects$cedar_edges, thresholds = regstats_history_opt()$thresholds, min_term_n = 5))
  rows <- prepare_drops_where_plot_data(p, "college", "late")
  # STEM had 3 students at census in Spring 2021.
  expect_false("STEM" %in% levels(rows$line))
  expect_true(all(c("SOSC", "ARTS") %in% levels(rows$line)))
})

test_that("a course above its usual is the one Regstats raises, read one way", {
  opt <- list(term = 202080L, data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds)
  r <- get_drop_courses(test_course_terms_regstats, opt)
  soci <- r$courses[r$courses$subject_course == "SOCI 100" & r$courses$campus == "ABQ" &
                      r$courses$part_term == "1", , drop = FALSE]
  # EC-11: early drops 2, 6 then 18, late withdrawals 4, 8 then 20; usual 4
  # and 6, each SD 2, so each is 18 - 4 - 2 = 12 and 20 - 6 - 2 = 12 past.
  expect_equal(soci$earlier_terms, 2L)
  expect_equal(c(soci$early_usual, soci$late_usual), c(4, 6))
  expect_equal(c(soci$early_past, soci$late_past), c(12, 12))
  expect_equal(soci$early_usual_share, mean(c(2 / 46, 6 / 70)))
  expect_equal(soci$late_usual_share, mean(c(4 / 44, 8 / 64)))
  regstats <- get_reg_stats(test_students_regstats, test_sections_regstats, regstats_history_opt(),
                            course_terms = test_course_terms_regstats)
  raised <- function(df) sort(paste(df$campus, df$subject_course, df$part_term)[df$sd_deviation > 0])
  above <- function(flag) sort(paste(r$courses$campus, r$courses$subject_course, r$courses$part_term)[flag])
  expect_equal(above(r$courses$early_above), raised(regstats$early_drops))
  expect_equal(above(r$courses$late_above), raised(regstats$late_drops))
  # SOCI 102 never varied, 103 has one earlier fall, 104 none: no usual range.
  expect_equal(r$meta$unscreened, c(early = 6L, late = 6L))
  expect_true(all(is.na(r$courses$early_usual[r$courses$subject_course == "SOCI 104"])))
  expect_error(get_drop_courses(test_course_terms_regstats, modifyList(opt, list(term = 202180L))), "last graded")
  no_floor <- opt
  no_floor$thresholds <- list(pct_sd = 1)
  expect_error(get_drop_courses(test_course_terms_regstats, no_floor), "min_impacted")
})

test_that("a course on the excluded list is in every total and in no list of courses", {
  ct <- test_course_terms_regstats
  # SOCI 104 stands in for a course on the institution's excluded list.
  ct$subject_course[ct$subject_course == "SOCI 104"] <- excluded_courses[[1]]
  opt <- list(term = 202080L, data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds)
  listed <- get_drop_courses(ct, opt)$courses
  expect_false(excluded_courses[[1]] %in% listed$subject_course)
  expect_equal(nrow(listed), 6L)
  series <- get_drop_term_series(ct, list(term_type = "fall", data_edges = ec11_drops_edges))
  expect_equal(series$terms$registrations[series$terms$term == 202080L], 398)
})

test_that("Which Courses lists every course that lost a student, the most first, and those above their usual", {
  p <- build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds))
  expect_equal(p$courses$meta$term, 202080L)
  listed <- drops_courses_table(p)
  # Only SOCI 100 at ABQ, full term, lost anyone in Fall 2020.
  expect_equal(listed$rows$course, "SOCI 100")
  expect_equal(listed$rows$length, "Full term")
  expect_equal(listed$rows$late_share, 20 / 100)
  expect_equal(listed$rows$early_usual_share, mean(c(2 / 46, 6 / 70)))
  usual <- drops_usual_table(p)
  expect_equal(usual$rows$what, c("Withdrew late", "Dropped early"))
  expect_equal(usual$rows$count, c(20, 18))
  expect_equal(usual$rows$past, c(12, 12))
  # Under the page's floor of students at census a course keeps its counts and shows no share.
  small <- build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                       list(term_type = "fall", data_edges = ec11_drops_edges, min_term_n = 101,
                            thresholds = regstats_history_opt()$thresholds))
  expect_true(is.na(drops_courses_table(small)$rows$late_share))
  expect_equal(drops_courses_table(small)$rows$late_withdrawals, 20)
  # No term complete: no course list. (compute_rate_trend() warns over no
  # term at all; the trends are empty either way.)
  open <- suppressWarnings(build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                      list(term_type = "fall", from_term = 202180L, data_edges = ec11_drops_edges,
                           thresholds = regstats_history_opt()$thresholds)))
  expect_null(open$courses)
  expect_null(drops_courses_table(open))
  expect_null(drops_method_notes(open, "courses"))
})

test_that("who drops is counted off each registration, in the group its student was in that term", {
  counts <- drop_counts_by_student(dw01$attempts, dw01$student_terms)
  sums <- function(rows, col) {
    out <- rows %>% dplyr::group_by(.data[[col]]) %>%
      dplyr::summarize(n = sum(cl_total), early = sum(dr_early), census = sum(census_enrl), late = sum(dr_late),
                       .groups = "drop")
    stats::setNames(lapply(c("n", "early", "census", "late"), function(k) stats::setNames(out[[k]], as.character(out[[col]]))),
                    c("n", "early", "census", "late"))
  }
  # DW01: every registration counted once, early drops of them all, the
  # students at census those not dropped early.
  by_term <- sums(counts, "term")
  expect_equal(unname(by_term$n), c(9, 23))
  expect_equal(unname(by_term$early), c(0, 4))
  expect_equal(unname(by_term$census), c(9, 19))
  expect_equal(unname(by_term$late), c(1, 2))
  fall <- counts[counts$term == 202080L, , drop = FALSE]
  load <- sums(fall, "load")
  bands <- drop_load_labels()
  expect_equal(bands, c("Under 12 credits", "12 to 14 credits", "15 to 17 credits", "18 or more credits"))
  expect_equal(load$n[c(bands, DROP_LOAD_OTHER_LEVELS)], stats::setNames(c(3, 5, 6, 6, 3), c(bands, DROP_LOAD_OTHER_LEVELS)))
  expect_equal(load$late[c(bands, DROP_LOAD_OTHER_LEVELS)], stats::setNames(c(1, 0, 0, 1, 0), c(bands, DROP_LOAD_OTHER_LEVELS)))
  first <- sums(fall, "first_term")
  expect_equal(first$n[["Continuing students"]], 12)
  expect_equal(first$late[["Continuing students"]], 2)
  expect_equal(first$n[["New first-time students"]], 5)
  expect_equal(first$early[["New first-time students"]], 2)
  expect_equal(first$n[["New transfer students"]], 6)
  standing <- sums(fall, "classification")
  expect_equal(standing$n[["Juniors"]], 6)
  expect_equal(standing$n[["Seniors"]], 3)
  expect_equal(standing$n[[CLASSIFICATION_FIRST_TERM]], 11)
  major <- sums(fall, "major")
  expect_equal(major$n[["PSY"]], 12)
  expect_equal(major$early[["PSY"]], 2)
  expect_equal(major$n[[DROP_NO_MAJOR]], 3)
  # A student in Fall 2019 is in that term's group: DW01-1 was in their
  # first term, then continuing.
  fall19 <- counts[counts$term == 201980L, , drop = FALSE]
  expect_equal(sums(fall19, "first_term")$n[["New first-time students"]], 5)
  # A load on a band's edge is in the band it begins: 15 and 12 credits.
  expect_equal(sums(fall19, "load")$n[c("15 to 17 credits", "12 to 14 credits")],
               c(`15 to 17 credits` = 5, `12 to 14 credits` = 4))
  # The scope is the teaching campus and the term type.
  abq <- drop_counts_by_student(dw01$attempts, dw01$student_terms, list(campus = "ABQ", term_type = "fall"))
  expect_equal(unname(sums(abq[abq$term == 202080L, ], "term")$n), 20)
  expect_equal(unname(sums(abq[abq$term == 202080L, ], "term")$late), 1)
  expect_equal(nrow(drop_counts_by_student(dw01$attempts, dw01$student_terms, list(term_type = "spring"))), 0L)
  # Another level's load is not banded.
  expect_equal(nrow(drop_counts_by_student(dw01$attempts, dw01$student_terms, list(main_level = "GR")) %>%
                      dplyr::filter(load != DROP_LOAD_OTHER_LEVELS, term == 202080L)), 1L)
})

test_that("who drops stops on a registration it cannot place", {
  waitlisted <- dw01$attempts
  waitlisted$registration_status_code[[1]] <- STATUS_WAITLIST[[1]]
  expect_error(drop_counts_by_student(waitlisted, dw01$student_terms), "no registration, early drop or late drop")
  expect_error(drop_counts_by_student(dw01$attempts, dw01$student_terms[-1, ]), "have no row on cedar_student_terms")
  expect_error(drop_counts_by_student(dw01$attempts, dw01$student_terms[setdiff(names(dw01$student_terms), "primary_major_code")]),
               "student_terms lacks: primary_major_code")
  expect_error(drop_counts_by_student(dw01$attempts[setdiff(names(dw01$attempts), "part_term")], dw01$student_terms),
               "attempts lacks: part_term")
})

test_that("Who Drops sets each group against every student, and reads credit load for late withdrawals only", {
  p <- build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds,
                        min_term_n = 1))
  # The students' own totals, over the terms with grades.
  expect_equal(p$who$overall$terms$term, c(201980L, 202080L))
  expect_equal(p$who$overall$terms$registrations, c(9, 23))
  expect_true(all(DROPS_WHO %in% names(p$who$by)))
  rows <- prepare_drops_where_plot_data(p, "load", "late")
  expect_equal(tail(levels(rows$line), 1), DROPS_EVERY_STUDENT)
  expect_false(DROP_LOAD_OTHER_LEVELS %in% levels(rows$line))
  expect_equal(rows$pct[rows$line == "18 or more credits"], 100 * 1 / 5)
  expect_equal(nrow(prepare_drops_where_plot_data(p, "load", "early")), 0L)
  expect_null(drops_where_takeaway(p, "load", "early"))
  expect_false(drops_by_reads("load", "early"))
  expect_true(drops_by_reads("major", "early"))
  table <- drops_where_table(p, "load")
  expect_equal(names(table$rows), c("group", "at_census", "late_withdrawals", "late_share", "late_trend"))
  expect_equal(table$term, 202080L)
  expect_equal(table$rows$group[[1]], DROPS_EVERY_STUDENT)
  expect_equal(table$rows$at_census[[1]], 19)
  expect_true(DROP_LOAD_OTHER_LEVELS %in% table$rows$group)
  # The figure: the group drawn with the highest share, against every student.
  found <- drops_where_takeaway(p, "first_term", "late")
  expect_equal(found$parts$label, c("Continuing students", DROPS_EVERY_STUDENT))
  expect_equal(found$value, 100 * 2 / 11 - 100 * 2 / 19)
  # A major is named with its code, a pre-major said to be one; a code the
  # mapping file has no row for is its code.
  majors <- drops_where_table(p, "major")$rows$group
  expect_setequal(majors, c(DROPS_EVERY_STUDENT, "Psychology (PSY)", "Anthropology (pre-major, FANT)", "XYZ",
                            DROP_NO_MAJOR))
  # Every major the chart draws is among the largest, whatever its share:
  # with two more students, one each in ANTH and PSY (DW01-1's first row
  # restated), ANTH holds 1 of 21 at census, under 5%, and is drawn.
  more <- dw01
  extra <- dw01$attempts[c(1, 1), ]
  extra$student_id <- c("DW01-6", "DW01-7")
  more$attempts <- dplyr::bind_rows(dw01$attempts, extra)
  extra_terms <- dw01$student_terms[c(1, 1), ]
  extra_terms$student_id <- c("DW01-6", "DW01-7")
  extra_terms$primary_major_code <- c("ANTH", "PSY")
  more$student_terms <- dplyr::bind_rows(dw01$student_terms, extra_terms)
  wider <- build_drops(test_course_terms_regstats, more$attempts, more$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                       list(term_type = "fall", data_edges = ec11_drops_edges,
                            thresholds = regstats_history_opt()$thresholds, min_term_n = 1))
  expect_equal(wider$who$overall$terms$at_census[[2]], 21)
  expect_true("Anthropology (ANTH)" %in% levels(prepare_drops_where_plot_data(wider, "major", "late")$line))
  expect_equal(drops_where_range(p, "late", DROPS_WHO)[[1]], 0)
  # A scope with no term graded places no student.
  open <- suppressWarnings(build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims,
                                       CEDAR_SECTION_FORMATS, list(term_type = "fall", data_edges = ec11_drops_edges,
                                                                   thresholds = regstats_history_opt()$thresholds,
                                                                   from_term = 202180L)))
  expect_null(open$who)
  expect_null(drops_method_notes(open, "who", "load"))
  expect_null(drops_where_table(open, "load"))
  expect_error(prepare_drops_where_plot_data(open, "load", "late"), "no term in this scope is complete")
})

test_that("the page's words for a term in progress", {
  testthat::local_edition(3)
  p <- build_drops(test_course_terms_regstats, dw01$attempts, dw01$student_terms, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges, thresholds = regstats_history_opt()$thresholds))
  expect_snapshot(cat(format_drops(p)))
  expect_snapshot(drops_method_notes(p, "late"))
  expect_snapshot(drops_method_notes(p, "where", by = "length_format"))
  expect_snapshot(drops_method_notes(p, "courses"))
  for (by in DROPS_WHO) expect_snapshot(drops_method_notes(p, "who", by))
})
