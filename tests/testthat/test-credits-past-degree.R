# PC01 (fixtures/scenario_tables.R): the payload for the past-120 sections of Graduation > Has the Credits.

testthat::local_edition(3)

test_that("PC01: this fall's students with the credits, and where their credits came from", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  m <- p$meta
  expect_equal(c(m$latest_term, m$followed_term, m$course_term), c(202280, 202180, 202280))
  # Fall 2022: C-I (150) has the credits. C-B (165 earned) and C-K (100) are
  # past 160 attempted: the page's third group, not counted here. D-K cannot
  # be read; D-C holds a degree from the spring and is left out.
  expect_equal(c(m$n_placed, m$n_past, m$n_not_readable, m$n_prior_degree), c(3L, 1L, 1L, 1L))
  expect_equal(p$enrolled$bands$band, c("120 to 134", "135 to 149", "150 or more"))
  expect_equal(p$enrolled$bands$n, c(0L, 0L, 1L))
  # C-I brought 150.
  expect_equal(as.character(p$enrolled$brought$band), PAST_DEGREE_BROUGHT_LABELS)
  expect_equal(p$enrolled$brought$n, c(0L, 0L, 0L, 1L))
  expect_equal(c(m$mean_brought, m$mean_here), c(150, 0))
  expect_equal(past_degree_enrolled_parts(p)$n, c(0L, 0L, 1L))
  expect_equal(past_degree_brought_parts(p)$label,
               c("brought none", "brought 1 to 29", "brought 30 to 59", "brought 60 or more"))
  # The scope's credit standing built ahead gives the same payload; one built
  # under another scope is refused, never read as this one's.
  scope <- pc01$opt[intersect(names(pc01$opt), c("data_edges", "student_level", "campus", "college", "dept_code"))]
  standing <- get_credit_standing(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts,
                                  c(scope, list(min_n = p$meta$min_n)))
  expect_identical(build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                             opt = pc01$opt, standing = standing), p)
  expect_error(build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                         opt = utils::modifyList(pc01$opt, list(college = "EN")), standing = standing),
               "another scope")
})

test_that("PC01: the plans on file give each major what its degree asks for", {
  totals <- degree_credit_totals(pc01$boards)
  expect_equal(totals$major_code, c("ANTH", "ARTS", "FHIS", "HIST"))
  # Anthropology's B.A. asks for 120 and its B.S. for 128: both ends, neither chosen.
  expect_equal(totals$credits_min, c(120, 120, 122, 122))
  expect_equal(totals$credits_max, c(128, 120, 122, 122))
  # History's plan is keyed on HIST in two colleges and is one plan; its pre-major reads it too.
  expect_equal(totals$n_plans, c(2L, 2L, 1L, 1L))
  # A draft is a plan compiled from a reading not yet reviewed: the B.S., and Art Studio's B.F.A.
  expect_equal(totals$n_draft, c(1L, 1L, 0L, 0L))
  no_total <- pc01$boards
  no_total$roadmaps$plans$degree_credit_target[[1]] <- NA
  expect_error(degree_credit_totals(no_total), "one degree credit total")
  no_status <- pc01$boards
  no_status$status <- NULL
  expect_error(degree_credit_totals(no_status), "status lack")
})

test_that("PC01: programs side by side: graduates' credits first, beside what the degree asks for", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                 degree_totals = degree_credit_totals(pc01$boards), opt = pc01$opt)
  t <- past_degree_program_table(p)
  # The program whose middle graduate finished with the most credits comes first:
  # Anthropology's two (140, 150), then History's six (118, 124, 125, 140, 150, 162).
  expect_equal(t$code, c("ANTH", "HIST"))
  expect_equal(t$n_graduates, c(2L, 6L))
  expect_equal(t$median_credits, c(145, 132.5))
  expect_equal(t$past_30_share, c(1 / 2, 2 / 6))
  # History's degree asks for 122, so its middle graduate is 10.5 past it. Anthropology's two
  # degrees ask for different totals: both are shown and no difference is taken.
  expect_equal(t$asks_for, c("120 to 128", "122"))
  expect_equal(t$beyond, c(NA, 10.5))
  expect_equal(c(p$meta$n_with_total, p$meta$n_two_totals, p$meta$n_total_draft), c(2L, 1L, 1L))
  # History: C-I has the credits; C-B and C-K are past 160 attempted and are
  # neither among its students with the credits nor among those they are a share of.
  expect_equal(t$n_past[[2]], 1L)
  expect_equal(t$past_share[[2]], 1)
  expect_false("n_ceiling" %in% names(t))
  # Fall 2021's History students with the credits: C-B enrolled, C-C a degree
  # (C-E, past 160 attempted and gone, is not one of them).
  expect_equal(c(t$n_then[[2]], t$degree_share[[2]], t$enrolled_share[[2]], t$gone_share[[2]]), c(2, 1 / 2, 1 / 2, 0))
  # Anthropology is listed for its graduates, with no one enrolled past the line.
  expect_equal(c(t$n_past[[1]], t$n_then[[1]]), c(0L, NA))
  # With no plans given, the order is the same and no program has a total.
  bare <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                    opt = pc01$opt)
  b <- past_degree_program_table(bare)
  expect_equal(b$code, c("ANTH", "HIST"))
  expect_true(all(is.na(b$asks_for)) && all(is.na(b$beyond)))
  expect_equal(bare$meta$n_with_total, 0L)
  expect_error(build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                         degree_totals = tibble::tibble(major_code = "HIST"), opt = pc01$opt),
               "degree_totals lacks")
  # Under the guards a rate is withheld, and a small program is not listed.
  guarded <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                       opt = utils::modifyList(pc01$opt, list(min_list = 3L, min_n = 4L)))
  g <- past_degree_program_table(guarded)
  expect_equal(g$code, "HIST")
  expect_true(is.na(g$past_share) && is.na(g$degree_share))
  expect_equal(c(guarded$meta$n_majors_unlisted, guarded$meta$n_past_unlisted), c(0L, 0L))
  # History itself falls under a higher bar: its student with the credits is counted, not listed.
  none <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                    opt = utils::modifyList(pc01$opt, list(min_list = 7L)))
  expect_equal(nrow(past_degree_program_table(none)), 0L)
  expect_equal(c(none$meta$n_majors_unlisted, none$meta$n_past_unlisted), c(1L, 1L))
})

test_that("PC01: each spring's graduates by band, and the page's text", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                 degree_totals = degree_credit_totals(pc01$boards), opt = pc01$opt)
  s <- p$grad_series
  # Spring 2021: D-H (118). Spring 2022: D-A 124, D-B 140, C-A and D-D 150.
  expect_equal(unique(s$term), c(202110L, 202210L))
  expect_equal(s$k, c(1L, 0L, 0L, 0L, 0L, 1L, 1L, 2L))
  expect_equal(unique(s$direction), "too_few_terms")
  fig <- plotly::plotly_build(plot_degree_credits(p))
  expect_equal(as.numeric(fig$x$data[[4]]$y), c(0, 2))
  expect_snapshot(cat(format_credits_past_degree(p), sep = "\n"))
  # The view is read at one level; another level's scope holds no one past a bachelor's line by design of the page.
  expect_equal(credits_past_degree_level(), names(CEDAR_STUDENT_LEVEL_LABELS)[[1]])
})
