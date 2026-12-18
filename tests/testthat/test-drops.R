# Courses > Drops: get_drop_term_series() (cones/drop-term-series.R),
# build_drops() (features/drops.R) and what the page draws
# (features/drops-view.R), on EC-11 (test_course_terms_regstats; its counts
# are stated in designed_test_data.R) and the shared fixture.

test_that("each term's early drops are of its registrations and its late withdrawals of its students at census", {
  s <- get_drop_term_series(test_course_terms_regstats, list(term_type = "fall", data_edges = ec11_drops_edges))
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
                            list(term_type = "fall", data_edges = ec11_drops_edges, min_trend_terms = 3))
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
  opt <- list(term_type = "fall", data_edges = ec11_drops_edges)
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
  s <- get_drop_term_series(test_course_terms, list(term_type = "spring", data_edges = data_objects$cedar_edges))
  expect_equal(s$meta$schedule_only, 48L)
  expect_false(anyNA(s$terms$registrations))
  # Spring 2019 is in the schedule alone: it is no term at all, not one with no drops.
  expect_equal(s$terms$term, c(202010L, 202110L))
})

test_that("the series stops on a scope it cannot read", {
  opt <- list(term_type = "fall", data_edges = ec11_drops_edges)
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
  p <- build_drops(test_course_terms_regstats, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges))
  lengths <- p$by$length_format$terms
  fall20 <- lengths[lengths$term == 202080L, , drop = FALSE]
  expect_equal(as.character(fall20$length_format), c("Full term", "First half"))
  expect_equal(fall20$at_census, c(350, 30))
  expect_equal(names(p$by), unname(DROPS_BY))
  spring <- build_drops(test_course_terms, test_dims, CEDAR_SECTION_FORMATS,
                        list(term_type = "spring", data_edges = data_objects$cedar_edges))
  expect_true("Another calendar" %in% as.character(spring$by$length_format$terms$length_format))
})

test_that("At a Glance draws a term in progress as a point of its own and finds its figure in the last complete term", {
  p <- build_drops(test_course_terms_regstats, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges))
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
  p <- build_drops(test_course_terms_regstats, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges))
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
  judged <- drops_where_table(build_drops(test_course_terms_regstats, test_dims, CEDAR_SECTION_FORMATS,
                                          list(term_type = "fall", data_edges = ec11_drops_edges, min_trend_terms = 3)),
                              "campus")
  expect_equal(judged$rows$late_trend[[1]], unname(CEDAR_TREND_WORDS[["steady"]]))
  range <- drops_where_range(p, "late")
  expect_equal(range[[1]], 0)
  expect_gte(range[[2]], 100 * 20 / 320)
})

test_that("a group under the floor in the latest complete term is not drawn", {
  p <- build_drops(test_course_terms, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "spring", data_edges = data_objects$cedar_edges, min_term_n = 5))
  rows <- prepare_drops_where_plot_data(p, "college", "late")
  # STEM had 3 students at census in Spring 2021.
  expect_false("STEM" %in% levels(rows$line))
  expect_true(all(c("SOSC", "ARTS") %in% levels(rows$line)))
})

test_that("the page's words for a term in progress", {
  testthat::local_edition(3)
  p <- build_drops(test_course_terms_regstats, test_dims, CEDAR_SECTION_FORMATS,
                   list(term_type = "fall", data_edges = ec11_drops_edges))
  expect_snapshot(cat(format_drops(p)))
  expect_snapshot(drops_method_notes(p, "late"))
  expect_snapshot(drops_method_notes(p, "where", by = "length_format"))
})
