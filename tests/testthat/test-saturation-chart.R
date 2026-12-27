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
