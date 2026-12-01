# PC01 (fixtures/scenario_tables.R): the Past 120 Credits payload.

testthat::local_edition(3)

test_that("PC01: this fall's students past the line, where their credits came from, and the 160 line", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, pc01$opt)
  m <- p$meta
  expect_equal(c(m$latest_term, m$followed_term, m$course_term), c(202280, 202180, 202280))
  # Fall 2022: C-B (165) and C-I (150) are past 120, C-K (100) is not. D-K
  # cannot be read; D-C holds a degree from the spring and is left out.
  expect_equal(c(m$n_placed, m$n_past, m$n_not_readable, m$n_prior_degree), c(3L, 2L, 1L, 1L))
  expect_equal(p$enrolled$bands$band, c("120 to 134", "135 to 149", "150 or more"))
  expect_equal(p$enrolled$bands$n, c(0L, 0L, 2L))
  # C-B brought none, C-I brought 150.
  expect_equal(as.character(p$enrolled$brought$band), PAST_DEGREE_BROUGHT_LABELS)
  expect_equal(p$enrolled$brought$n, c(1L, 0L, 0L, 1L))
  expect_equal(c(m$mean_brought, m$mean_here), c(75, 82.5))
  # C-B is past 160 attempted and past 120 earned; C-K is past 160 attempted with 100 earned.
  expect_equal(c(m$n_past_ceiling, m$n_past_both), c(2L, 1L))
  expect_equal(past_degree_enrolled_parts(p)$n, c(0L, 0L, 2L))
  expect_equal(past_degree_brought_parts(p)$label,
               c("brought none", "brought 1 to 29", "brought 30 to 59", "brought 60 or more"))
})

test_that("PC01: each band a year later, with the students past 160 attempted as their own row", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, pc01$opt)
  o <- past_degree_outcome_rows(p)
  expect_equal(o$group[c(1L, 8L, 9L)], c("Under 30 earned", "150 or more earned", "160 attempted or more"))
  # Fall 2021: C-A (90) a degree; C-B (120) enrolled; C-C a degree and C-E gone (150 or more); C-E is the 160 row.
  expect_equal(o$n_followed, c(0L, 0L, 0L, 1L, 0L, 1L, 0L, 2L, 1L))
  expect_equal(o$n_degree, c(0L, 0L, 0L, 1L, 0L, 0L, 0L, 1L, 0L))
  expect_equal(o$n_gone, c(0L, 0L, 0L, 0L, 0L, 0L, 0L, 1L, 1L))
  expect_equal(o$gone_pct[8:9], c(50, 100))
  # A band no one was followed in has no share.
  expect_true(all(is.na(o$degree_pct[o$n_followed == 0L])))
  fig <- plotly::plotly_build(plot_past_degree_outcomes(p))
  expect_equal(vapply(fig$x$data, function(d) d$name, character(1)), unname(PAST_DEGREE_OUTCOMES))
  # Only the groups with students followed are drawn; the share view runs to 100.
  expect_equal(as.character(fig$x$data[[1]]$y),
               c("90 to 104 earned", "120 to 134 earned", "150 or more earned", "160 attempted or more"))
  share <- plotly::plotly_build(plot_past_degree_outcomes(p, "share"))
  expect_equal(as.numeric(share$x$data[[3]]$x), c(0, 0, 50, 100))
  expect_error(plot_past_degree_outcomes(p, "rate"), "count or share")
})

test_that("PC01: programs side by side: enrolled past the line, a year later, and graduates' credits", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, pc01$opt)
  t <- past_degree_program_table(p)
  expect_equal(t$code, c("HIST", "ANTH"))
  # History: two of its three students past 90 are past 120, one of them past 160 attempted.
  expect_equal(c(t$n_past[[1]], t$n_ceiling[[1]]), c(2L, 1L))
  expect_equal(t$past_share[[1]], 2 / 3)
  # Fall 2021's History students past 120: C-B enrolled, C-C a degree, C-E gone.
  expect_equal(c(t$n_then[[1]], t$degree_share[[1]], t$enrolled_share[[1]], t$gone_share[[1]]), c(3, 1 / 3, 1 / 3, 1 / 3))
  # Graduates: History's six (118, 124, 125, 140, 150, 162); Anthropology's two (140, 150), listed with no one enrolled past the line.
  expect_equal(t$n_graduates, c(6L, 2L))
  expect_equal(t$median_credits, c(132.5, 145))
  expect_equal(t$past_30_share, c(2 / 6, 1 / 2))
  expect_equal(c(t$n_past[[2]], t$n_then[[2]]), c(0L, NA))
  # Under the guards a rate is withheld, and a small program is not listed.
  guarded <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                       utils::modifyList(pc01$opt, list(min_list = 3L, min_n = 4L)))
  g <- past_degree_program_table(guarded)
  expect_equal(g$code, "HIST")
  expect_true(is.na(g$past_share) && is.na(g$degree_share))
  expect_equal(c(guarded$meta$n_majors_unlisted, guarded$meta$n_past_unlisted), c(0L, 0L))
  # History itself falls under a higher bar: its two students past the line are counted, not listed.
  none <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                    utils::modifyList(pc01$opt, list(min_list = 7L)))
  expect_equal(nrow(past_degree_program_table(none)), 0L)
  expect_equal(c(none$meta$n_majors_unlisted, none$meta$n_past_unlisted), c(1L, 2L))
})

test_that("PC01: each spring's graduates by band, and the page's text", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, pc01$opt)
  s <- p$grad_series
  # Spring 2021: D-H (118). Spring 2022: D-A 124, D-B 140, C-A and D-D 150.
  expect_equal(unique(s$term), c(202110L, 202210L))
  expect_equal(s$k, c(1L, 0L, 0L, 0L, 0L, 1L, 1L, 2L))
  expect_equal(unique(s$direction), "too_few_terms")
  fig <- plotly::plotly_build(plot_degree_credits(p))
  expect_equal(as.numeric(fig$x$data[[4]]$y), c(0, 2))
  expect_snapshot(cat(format_credits_past_degree(p), sep = "\n"))
  expect_snapshot(describe_credits_past_degree(p))
  # The view is read at one level; another level's scope holds no one past a bachelor's line by design of the page.
  expect_equal(credits_past_degree_level(), names(CEDAR_STUDENT_LEVEL_LABELS)[[1]])
})
