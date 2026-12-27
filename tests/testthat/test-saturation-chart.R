# R/features/saturation-chart.R: the courses near full term after term, over
# saturation_flagged (scenario_tables.R, the courses written above it).

test_that("the chart holds every course near full in enough earlier terms, and no other", {
  s <- prepare_saturation_plot_data(saturation_flagged)
  # SPAN 1110 on EA and ARTH 1120 are full in the named term alone: not here.
  # FDMA 1520 has room in the named term and is.
  expect_setequal(paste(s$points$subject_course, s$points$campus),
                  c("SPAN 1110 ABQ", "BIOL 2210 ABQ", "ENGL 1120 ABQ", "FDMA 1520 ABQ", "BIOL 2305 ABQ"))
  expect_equal(nrow(s$courses), nrow(s$points))
  expect_equal(s$points$y[s$points$subject_course == "FDMA 1520"], 60)
  expect_equal(s$near_full_pct, 90)
  expect_equal(s$min_terms, 3L)
})

test_that("a course stays in the column of its own number of terms", {
  p <- prepare_saturation_plot_data(saturation_flagged)$points
  expect_equal(p$terms_full[match(c("FDMA 1520", "BIOL 2210", "SPAN 1110", "ENGL 1120"), p$subject_course)],
               c(3L, 4L, 5L, 7L))
  expect_equal(round(p$x), as.numeric(p$terms_full))
  # Two courses at 5 terms, both filled 95 to 100%, are drawn apart.
  five <- p[p$terms_full == 5L, ]
  expect_equal(sort(five$x), c(4.975, 5.025))
  # The largest course in each column is named.
  expect_setequal(p$subject_course[p$label], c("FDMA 1520", "BIOL 2210", "SPAN 1110", "ENGL 1120"))
})

test_that("the chart draws in Saturation's colour, and says each course's own numbers", {
  testthat::local_edition(3)
  s <- prepare_saturation_plot_data(saturation_flagged)
  b <- plotly::plotly_build(plot_saturation(s))
  expect_equal(length(b$x$data[[1]]$x), 5L)
  expect_equal(b$x$layout$xaxis$ticktext, c("3", "4", "5", "6", "7"))
  expect_equal(b$x$layout$yaxis$range, c(50, 110))
  expect_snapshot(cat(s$points$hover, sep = "\n"))
})

test_that("a scope with no such course has no points, and a table without the earlier terms stops", {
  none <- saturation_flagged
  none$sat$is_chronic_hist <- FALSE
  s <- prepare_saturation_plot_data(none)
  expect_equal(nrow(s$courses), 0L)
  expect_error(plot_saturation(s), "no course to draw")
  expect_error(prepare_saturation_plot_data(watch_flagged), "lacks n_chronic_terms")
})

test_that("a college's share is over every course judged, flagged or not, in the reported term", {
  # EC-11 at Fall 2020: the denominator is the saturation pass's own rows, so
  # it holds courses no list does, and no other term's.
  judged <- watch_regstats$near_full_by_college
  expect_equal(unique(judged$term), 202080L)
  sat <- watch_regstats$sat
  expect_gte(sum(judged$courses), nrow(sat))
  expect_gte(sum(judged$near_full), sum(sat$is_full_now))
  # Counted from the rows: at the limit is near full, just under is not.
  rows <- regstats_near_full_by_college(college_fill_rows, 0.9)
  expect_equal(as.data.frame(rows), data.frame(
    term = 202680L, college = c("AS", "EN", "FA"), courses = c(6L, 5L, 1L), near_full = c(3L, 5L, 1L)))
})

test_that("colleges are drawn highest share first, and one with too few courses is named instead", {
  flagged <- list(near_full_by_college = regstats_near_full_by_college(college_fill_rows, 0.9),
                  thresholds = list(chronic_fill_rate = 0.9))
  s <- prepare_college_near_full(flagged, c(AS = "Arts", FA = "Fine Arts"))
  # EN has no name in this list and shows its code.
  expect_equal(s$rows$name, c("EN", "Arts"))
  expect_equal(s$rows$pct, c(100, 50))
  expect_equal(s$too_few, "Fine Arts")
  # Every college's line counts the one left off.
  expect_equal(s$all, list(courses = 12L, near_full = 9L, pct = 75))
  b <- plotly::plotly_build(plot_college_near_full(s))
  expect_equal(as.character(b$x$data[[1]]$text), c("100.0% (5 of 5)", "50.0% (3 of 6)"))
  none <- flagged
  none$near_full_by_college <- none$near_full_by_college[0, ]
  expect_equal(nrow(prepare_college_near_full(none, c(AS = "Arts"))$rows), 0L)
  expect_error(prepare_college_near_full(list(), c(AS = "Arts")), "near_full_by_college")
})
