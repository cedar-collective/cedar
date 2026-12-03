# GG01 (fixtures/scenario_tables.R): the Graduation page's three groups side by side.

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

test_that("GG01: the three groups side by side: who left, who is enrolled, and a year later", {
  g <- build_graduation_groups(gg01$exit, gg01$standing)
  t <- g$groups
  expect_equal(t$group, GRADUATION_GROUPS$group)
  # Left: X-A and X-J close, X-K with the credits, X-B past the limit; three of the seven are in no group.
  expect_equal(t$n_left, c(2L, 1L, 1L))
  expect_equal(c(g$meta$n_left, g$meta$n_left_in_groups), c(7L, 4L))
  expect_equal(t$pell_pct, c(100, 100, 0))
  # Enrolled in Fall 2022: C-I has the credits; C-B and C-K are past the limit.
  expect_equal(c(g$meta$latest_term, g$meta$followed_term), c(202280, 202180))
  # How many of each of the two falls' students could be placed is said beside the figures.
  placed <- function(term) unlist(gg01$standing$terms[gg01$standing$terms$term == term, c("n_placed", "n_not_readable")], use.names = FALSE)
  expect_equal(c(g$meta$n_placed, g$meta$n_not_readable), placed(202280))
  expect_equal(c(g$meta$n_followed_placed, g$meta$n_followed_not_readable), placed(202180))
  expect_false(identical(placed(202280), placed(202180)))
  expect_equal(t$n_enrolled, c(0L, 1L, 2L))
  # Fall 2021's students a year later: C-A a degree; C-B enrolled and C-C a degree; C-E not enrolled.
  expect_equal(t$n_followed, c(1L, 2L, 1L))
  expect_equal(t$n_degree, c(1L, 1L, 0L))
  expect_equal(t$n_still, c(0L, 1L, 0L))
  expect_equal(t$n_gone, c(0L, 0L, 1L))
  shown <- graduation_groups_table(g)
  expect_equal(shown$degree_pct, c(100, 50, 0))
  expect_equal(shown$enrolled_pct, c(0, 50, 0))
  expect_equal(shown$gone_pct, c(0, 0, 100))
  expect_equal(names(shown), c("group", "label", "who", "n_enrolled", "degree_pct", "enrolled_pct", "gone_pct",
                               "n_left", "pell_pct", "gpa_below_pct"))
  # Under the guard a group with too few students followed has no share, and keeps its counts.
  guarded <- build_graduation_groups(gg01$exit, gg01$standing, list(min_n = 2L))
  expect_equal(graduation_groups_table(guarded)$degree_pct, c(NA, 50, NA))
  expect_equal(graduation_group_outcome_rows(guarded)$n_followed, c(1L, 2L, 1L))
  expect_snapshot({
    cat(format_graduation_groups(g), sep = "\n")
    describe_graduation_groups(g)
  })
})

test_that("GG01: each group a year later, drawn by count and by share", {
  g <- build_graduation_groups(gg01$exit, gg01$standing)
  fig <- plotly::plotly_build(plot_group_outcomes(g))
  expect_equal(vapply(fig$x$data, function(d) d$name, character(1)), unname(GRADUATION_OUTCOMES))
  expect_equal(as.character(fig$x$data[[1]]$y), GRADUATION_GROUPS$label)
  expect_equal(as.numeric(fig$x$data[[1]]$x), c(1, 1, 0))
  share <- plotly::plotly_build(plot_group_outcomes(g, "share"))
  expect_equal(as.numeric(share$x$data[[3]]$x), c(0, 0, 100))
  expect_error(plot_group_outcomes(g, "rate"), "count or share")
  # Under the guard only the group with enough students followed is drawn.
  guarded <- build_graduation_groups(gg01$exit, gg01$standing, list(min_n = 2L))
  expect_equal(as.character(plotly::plotly_build(plot_group_outcomes(guarded))$x$data[[1]]$y), "Has the Credits")
})

test_that("GG01: at a level the enrolled side is not read for, the payload holds who left only", {
  g <- build_graduation_groups(gg01$exit)
  expect_false(g$meta$has_enrolled)
  expect_equal(g$groups$n_left, c(2L, 1L, 1L))
  expect_true(all(is.na(g$groups$n_enrolled)) && all(is.na(g$groups$n_followed)))
  expect_equal(nrow(graduation_group_outcome_rows(g)), 0L)
  expect_true(all(is.na(graduation_groups_table(g)$gone_pct)))
  expect_error(plot_group_outcomes(g), "too few students followed")
  expect_snapshot(cat(format_graduation_groups(g), sep = "\n"))
  # A cone result from before the groups is refused, never read as empty.
  expect_error(build_graduation_groups(list(groups = NULL)), "lacks its groups")
  expect_error(build_graduation_groups(gg01$exit, list(by_group = NULL)), "lacks by_group")
})
