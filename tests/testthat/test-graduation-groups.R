# GG01 (fixtures/scenario_tables.R): the Graduation page's three groups, term by term.

testthat::local_edition(3)

test_that("a student's credits put them in one of the three groups, or in none", {
  # On earned credits: under 90 is none, 90 to 119 is close, 120 or more has the credits.
  expect_equal(graduation_group(c(89, 90, 119, 120, 200, NA), rep(FALSE, 6L)),
               c(NA, "close", "close", "credits", "credits", NA))
  # Past the ceiling is the third group whatever was earned, and takes a
  # student out of the first two.
  expect_equal(graduation_group(c(50, 100, 130, NA), rep(TRUE, 4L)), rep("limit", 4L))
  # Attempted credits not on record: placed by the credits earned.
  expect_equal(graduation_group(c(100, 130), c(NA, NA)), c("close", "credits"))
  expect_equal(graduation_group(c(100, 130), c(FALSE, FALSE), near = 110, line = 140), c(NA, "close"))
  expect_error(graduation_group(c(100, 130), TRUE), "differ in length")
  # The groups begin at the three lines, in order.
  expect_equal(GRADUATION_GROUPS$line, c(NEAR_DEGREE_CREDITS, DEGREE_CREDITS, EXIT_CREDIT_CEILING))
  expect_equal(GRADUATION_GROUPS$basis, c("earned", "earned", "attempted"))
  expect_error(graduation_group_words("far"), "not a Graduation group")
})

test_that("the page says what each of the three groups is", {
  expect_snapshot(cat(graduation_groups_definition(), "\n"))
})

test_that("GG01: the three groups term by term: who is enrolled each term, who cannot be placed, and who left", {
  g <- build_graduation_groups(gg01$exit, gg01$standing, list(series_years = 1L), other_terms = gg01$springs)
  t <- g$groups
  expect_equal(t$group, GRADUATION_GROUPS$group)
  # Left: X-A and X-J close, X-K with the credits, X-B past the limit; three of the seven are in no group.
  expect_equal(t$n_left, c(2L, 1L, 1L))
  expect_equal(c(g$meta$n_left, g$meta$n_left_in_groups), c(7L, 4L))
  expect_equal(t$pell_pct, c(100, 100, 0))
  # Enrolled in Fall 2022, the latest fall: C-I has the credits; C-B and C-K are past the limit.
  expect_equal(t$n_enrolled, c(0L, 1L, 2L))
  placed <- unlist(gg01$standing$terms[gg01$standing$terms$term == 202280L, c("n_placed", "n_not_readable")], use.names = FALSE)
  expect_equal(c(g$meta$latest_term, g$meta$n_placed, g$meta$n_not_readable), c(202280L, placed))
  # The lines begin a year after the records do (Fall 2020), so Fall 2020 and
  # Spring 2021 are not drawn: a term type's terms are its own.
  expect_equal(c(g$meta$records_begin, g$meta$series_years), c(202080L, 1L))
  expect_equal(unique(g$series$term[g$series$term_type == "fall"]), c(202180L, 202280L))
  expect_equal(unique(g$series$term[g$series$term_type == "spring"]), 202210L)
  expect_equal(levels(g$series$line), c(GRADUATION_GROUPS$label, GRADUATION_UNPLACED_LABEL))
  count <- function(type, term) g$series$n[g$series$term_type == type & g$series$term == term]
  # Fall 2021: C-A close; C-B and C-C have the credits; C-E past the limit. C-M's record began before the
  # lists and already shows 100 earned credits: in a group, and in no line of one. C-F's began before them
  # too, with under 90 on record: not on the dotted line.
  expect_equal(count("fall", 202180L), c(1L, 2L, 1L, 1L))
  expect_equal(count("fall", 202280L), c(0L, 1L, 2L, 0L))
  # Spring 2022: C-D has the credits; C-A (96 earned, 165 attempted) and C-B are past the limit.
  expect_equal(count("spring", 202210L), c(0L, 1L, 2L, 0L))
  expect_equal(g$series$placed, rep(c(TRUE, TRUE, TRUE, FALSE), 3L))
  # Beside the lines, each term's students no group could hold, by why.
  fall21 <- g$series_terms[g$series_terms$term == 202180L, ]
  expect_equal(unlist(fall21[c("n_placed", "n_unplaced_far", "n_unplaced_under", "n_credit_unknown", "n_prior_degree")],
                      use.names = FALSE), c(4L, 1L, 1L, 0L, 1L))
  # Fall 2022: C-L, new that fall, has nothing on record of credit from elsewhere.
  expect_equal(g$series_terms$n_credit_unknown[g$series_terms$term == 202280L], 1L)
  expect_equal(unname(graduation_group_series_types(g)), c("fall", "spring"))
  shown <- graduation_group_series_table(g, "fall")
  expect_equal(names(shown), c("term", GRADUATION_GROUPS$group, "n_unplaced_far", "n_unplaced_under", "n_credit_unknown",
                               "n_prior_degree"))
  expect_equal(shown$term, c(202280L, 202180L))
  expect_equal(shown$credits, c(1L, 2L))
  expect_snapshot({
    cat(format_graduation_groups(g), sep = "\n")
    describe_graduation_groups(g)
  })
})

test_that("GG01: a term nearer the start of the records than the lines allow is not drawn, but the latest always is", {
  # At the default distance no term of the scenario is far enough from Fall
  # 2020: each term type shows where the groups stand in its latest term alone.
  g <- build_graduation_groups(gg01$exit, gg01$standing, other_terms = gg01$springs)
  expect_equal(g$meta$series_years, GRADUATION_SERIES_YEARS)
  expect_equal(g$series_terms$term, c(202280L, 202210L))
  expect_equal(g$groups$n_enrolled, c(0L, 1L, 2L))
  # Falls alone when no other term type is read.
  falls <- build_graduation_groups(gg01$exit, gg01$standing, list(series_years = 0L))
  expect_equal(unname(graduation_group_series_types(falls)), "fall")
  expect_equal(falls$series_terms$term, c(202080L, 202180L, 202280L))
  expect_error(prepare_group_series_plot_data(falls, "spring"), "no term to draw")
  # A standing that does not say when the records begin is refused, never drawn from its first term.
  undated <- gg01$standing
  undated$meta$records_begin <- NULL
  expect_error(build_graduation_groups(gg01$exit, undated), "when the records begin")
  # Two readings of one term type are one line drawn twice.
  expect_error(build_graduation_groups(gg01$exit, gg01$standing, other_terms = gg01$standing), "no two the same")
  expect_error(build_graduation_groups(gg01$exit, other_terms = gg01$springs), "never without it")
})

test_that("GG01: the lines are counts on one scale, a group a line and the unplaced set against them", {
  g <- build_graduation_groups(gg01$exit, gg01$standing, list(series_years = 1L), other_terms = gg01$springs)
  rows <- prepare_group_series_plot_data(g, "fall")
  expect_equal(levels(rows$line), c(GRADUATION_GROUPS$label, GRADUATION_UNPLACED_LABEL))
  expect_equal(rows$n[rows$line == "Has the Credits"], c(2L, 1L))
  # No trend is read from a line that rises as records fill in.
  expect_true(all(is.na(rows$direction)))
  expect_equal(unique(as.character(rows$line[rows$everyone])), GRADUATION_UNPLACED_LABEL)
  # A point's hover says who is on its line.
  expect_true(endsWith(rows$hover[rows$line == "Close to a Degree"][[1]], graduation_group_words("close")))
  expect_true(endsWith(rows$hover[rows$everyone][[1]], GRADUATION_UNPLACED_WORDS))
  fig <- plotly::plotly_build(plot_rate_lines(rows, "Students", y = "n", percent = FALSE))
  expect_equal(vapply(fig$x$data, function(d) d$name, character(1)), levels(rows$line))
  expect_equal(as.numeric(fig$x$data[[2]]$y), c(2, 1))
  # Each line's latest count, and where it started, for the card beside the chart.
  latest <- rate_lines_latest(rows, "n")
  expect_equal(latest$value, c(0L, 1L, 2L, 0L))
  expect_equal(latest$first_value, c(1L, 2L, 1L, 1L))
  expect_equal(latest$series, c(1L, 2L, 3L, NA))
  # The one figure beside the chart: the three groups' students in the latest
  # fall, added together, a part a group. The dotted line is no part of it.
  card <- graduation_group_series_takeaway(g, "fall")
  expect_equal(c(card$term, card$value), c(max(rows$term), 3))
  expect_identical(card$figure, "3")
  expect_null(card$unit)
  expect_identical(card$parts$label, GRADUATION_GROUPS$label)
  expect_identical(card$parts$value, c("0", "1", "2"))
  expect_identical(card$parts$series, 1:3)
  # One scale for both term types: from every count either draws.
  expect_equal(graduation_group_series_range(g), shared_axis_range(c(0, 2)))
  spring <- prepare_group_series_plot_data(g, "spring")
  expect_equal(spring$n, c(0L, 1L, 2L, 0L))
})

test_that("GG01: at a level the enrolled side is not read for, the payload holds who left only", {
  g <- build_graduation_groups(gg01$exit)
  expect_false(g$meta$has_enrolled)
  expect_equal(g$groups$n_left, c(2L, 1L, 1L))
  expect_true(all(is.na(g$groups$n_enrolled)))
  expect_equal(c(nrow(g$series), nrow(g$series_terms)), c(0L, 0L))
  expect_equal(length(graduation_group_series_types(g)), 0L)
  expect_error(prepare_group_series_plot_data(g, "fall"), "no term to draw")
  expect_snapshot(cat(format_graduation_groups(g), sep = "\n"))
  # A cone result from before the groups is refused, never read as empty.
  expect_error(build_graduation_groups(list(groups = NULL)), "lacks its groups")
  expect_error(build_graduation_groups(gg01$exit, list(by_group = NULL)), "lacks by_group")
})
