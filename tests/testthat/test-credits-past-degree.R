# PC01 (fixtures/scenario_tables.R): the payload for the past-120 sections of Graduation > Has the Credits.

testthat::local_edition(3)

test_that("PC01: this fall's students with the credits, and where their credits came from", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  m <- p$meta
  expect_equal(c(m$latest_term, m$followed_term, m$course_term), c(202280, 202180, 202280))
  # Fall 2022: C-I (150) has the credits. C-B (165 earned) and C-K (100) are
  # past 160 attempted: the page's third group, not counted here. D-K cannot
  # be read, nor can C-L (new that fall, nothing on record of credit from
  # elsewhere); D-C holds a degree from the spring and is left out.
  expect_equal(c(m$n_placed, m$n_past, m$n_not_readable, m$n_prior_degree), c(3L, 1L, 2L, 1L))
  expect_equal(p$enrolled$bands$band, c("120 to 134", "135 to 149", "150 or more"))
  expect_equal(p$enrolled$bands$n, c(0L, 0L, 1L))
  # C-I brought 150, earned none here and attempted nothing more.
  expect_equal(past_degree_enrolled_parts(p)$n, c(0L, 0L, 1L))
  expect_equal(past_degree_brought_parts(p)$label,
               c("brought none", "brought 1 to 29", "brought 30 to 59", "brought 60 or more"))
  expect_equal(past_degree_brought_parts(p)$n, c(0L, 0L, 0L, 1L))
  credits <- past_degree_sources(p, "credits")
  expect_equal(c(credits$n, credits$mean_brought, credits$mean_here, credits$mean_not_earned), c(1, 150, 0, 0))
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

test_that("PC01: where this fall's students past the aid limit got their credits", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  # Fall 2022, past 160 attempted: C-B earned all 165 here of 180 attempted;
  # C-K brought 100 and earned none here, of 165 attempted (all elsewhere).
  limit <- past_degree_sources(p, "limit")
  expect_equal(c(limit$n, limit$n_attempted), c(2L, 2L))
  expect_equal(c(limit$mean_brought, limit$mean_here, limit$mean_not_earned), c(50, 82.5, 40))
  # The three parts add up to the attempted credits the aid limit reads.
  expect_equal(limit$mean_brought + limit$mean_here + limit$mean_not_earned, (180 + 165) / 2)
  expect_equal(past_degree_brought_parts(p, "limit")$n, c(1L, 0L, 0L, 1L))
  # A group with no student this fall is a row with no averages.
  close <- past_degree_sources(p, "close")
  expect_equal(close$n, 0L)
  expect_true(is.na(close$mean_brought) && is.na(close$mean_not_earned))
  expect_error(past_degree_sources(p, "gone"), "no such group")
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
  # Credit brought from elsewhere, for the graduates with it on record:
  # History's C-A (60) and C-C (150); DC01's graduates have none on record,
  # so Anthropology shows none.
  expect_equal(p$programs$n_brought, c(0L, 2L))
  expect_equal(t$median_brought, c(NA, 105))
  expect_equal(p$meta$n_with_brought, 1L)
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
  # History's middle graduate brought 105, half a degree or more: marked
  # degree completion. Anthropology has no credit brought on record.
  expect_equal(t$completion, c(FALSE, TRUE))
  expect_equal(p$meta$n_completion, 1L)
  # Where they started: Anthropology's D-D came from History and D-B started
  # in History, their department at the degree. History's graduates who can
  # be read all started in History.
  expect_equal(t$started_elsewhere_share, c(1 / 2, 0))
  expect_equal(t$top_origin, c("History", NA))
  expect_equal(t$top_origin_share, c(1, NA))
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
  expect_true(is.na(g$past_share) && is.na(g$degree_share) && is.na(g$median_brought))
  # History's graduates who can be read number four or more, none started
  # elsewhere: a share, and no department to name.
  expect_equal(g$started_elsewhere_share, 0)
  expect_true(is.na(g$top_origin))
  expect_equal(c(guarded$meta$n_majors_unlisted, guarded$meta$n_past_unlisted), c(0L, 0L))
  # History itself falls under a higher bar: its student with the credits is counted, not listed.
  none <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                    opt = utils::modifyList(pc01$opt, list(min_list = 7L)))
  expect_equal(nrow(past_degree_program_table(none)), 0L)
  expect_equal(c(none$meta$n_majors_unlisted, none$meta$n_past_unlisted), c(1L, 1L))
})

test_that("PC01: a program's credit brought from elsewhere is its own graduates'", {
  # Give D-D, an Anthropology graduate (Spring 2022), a program record: 30
  # credits brought. History's two with one on record stay at 105.
  programs <- dplyr::bind_rows(pc01$programs, tibble::tibble(
    student_id = "D-D", student_level = "Undergraduate", inst_credits_attempted = 150, overall_credits_attempted = 190,
    inst_credits_earned = 150, overall_credits_earned = 180))
  p <- build_credits_past_degree(pc01$student_terms, programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  t <- past_degree_program_table(p)
  expect_equal(t$code, c("ANTH", "HIST"))
  expect_equal(p$programs$n_brought, c(1L, 2L))
  # The earned pair: 30 brought and earned, not the 40 attempted.
  expect_equal(t$median_brought, c(30, 105))
})

test_that("PC01: the middle of the graduates who brought nothing, and the degree completion mark", {
  nothing <- function(ids, credits) tibble::tibble(
    student_id = ids, student_level = "Undergraduate", inst_credits_attempted = credits,
    overall_credits_attempted = credits, inst_credits_earned = credits, overall_credits_earned = credits)
  run <- function(programs, ...) {
    past_degree_program_table(build_credits_past_degree(
      pc01$student_terms, programs, pc01$degrees, pc01$attempts, test_dims,
      degree_totals = degree_credit_totals(pc01$boards), opt = utils::modifyList(pc01$opt, list(...))))
  }
  # D-A (124) brought nothing: History's credit brought is 0, 60 and 150. The
  # middle, 60, is half a degree, so History is still marked; D-A finished 2
  # past the 122 its degree asks for.
  one <- run(dplyr::bind_rows(pc01$programs, nothing("D-A", 124)))
  expect_equal(c(one$median_brought[[2]], one$median_credits_none[[2]], one$beyond_none[[2]]), c(60, 124, 2))
  expect_equal(one$completion, c(FALSE, TRUE))
  # D-B (140, History and Anthropology) and D-H (118) too: History's middle
  # brought is 0, and its three who brought nothing finished at 118, 124 and
  # 140. Anthropology's one, D-B, finished at 140, and with two totals no
  # difference is taken.
  three <- run(dplyr::bind_rows(pc01$programs, nothing(c("D-A", "D-B", "D-H"), c(124, 140, 118))))
  expect_equal(three$completion, c(FALSE, FALSE))
  expect_equal(three$median_credits_none, c(140, 124))
  expect_equal(three$beyond_none, c(NA, 2))
  # Under the guard the middle is withheld.
  expect_equal(run(dplyr::bind_rows(pc01$programs, nothing(c("D-A", "D-B", "D-H"), c(124, 140, 118))),
                   min_n = 4L)$median_credits_none, c(NA_real_, NA_real_))
})

test_that("PC01: What They Took for every program, or narrowed to one", {
  # C-I is the one History major past the line in Fall 2022: History is the
  # one program to choose, and a course needs three of its students to list.
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  progs <- past_degree_course_programs(p, test_dims)
  expect_equal(c(progs$code, progs$label), c("HIST", "History"))
  expect_equal(progs$n_students, 1L)
  every <- past_degree_course_view(p)
  expect_equal(every$courses$subject_course, c("HIST 301", "HIST 499"))
  expect_null(every$major)
  hist <- past_degree_course_view(p, "HIST")
  expect_equal(c(hist$n_students, hist$min_n), c(1L, 3L))
  expect_equal(nrow(hist$courses), 0L)
  expect_equal(hist$mix$n_courses, 2L)
  expect_identical(past_degree_course_view(p, ""), every)
  expect_error(past_degree_course_view(p, "ANTH"), "no student past the line")
  # A program needs min_list students past the line to be offered.
  expect_equal(nrow(past_degree_course_programs(
    build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                              opt = utils::modifyList(pc01$opt, list(min_list = 2L))), test_dims)), 0L)
})

test_that("PC01: What Took Them Past It reads the recent graduates with their credit brought", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  m <- p$past_total$meta
  # The same recent graduates as By Program; none of the seven has a whole
  # record and fewer than 30 credits brought on record.
  expect_equal(m$terms, p$graduates$meta$recent_terms)
  expect_equal(c(m$n_graduates, m$n_not_readable, m$n_brought_more, m$n_brought_unknown, m$n_read),
               c(7L, 2L, 2L, 3L, 0L))
  expect_equal(nrow(past_total_programs(p, test_dims)), 0L)
})

test_that("PT01: What Took Them Past It, a program at a time", {
  p <- list(past_total = get_past_total_courses(pt01$graduates, pt01$attempts, pt01$student_terms, pt01$opt))
  progs <- past_total_programs(p, test_dims)
  expect_equal(c(progs$code, progs$n_read), c("HIST", "9"))
  v <- past_total_view(p, "HIST")
  expect_equal(v$courses$subject_course, c("CHEM 1215", "UHON 301"))
  expect_equal(v$courses$top_share, c(1, 1))
  expect_equal(v$courses$rest_share, c(1 / 6, 0.5))
  expect_equal(v$program$n_top_two_majors, 1L)
  expect_error(past_total_view(p, "ANTH"), "no program read for major ANTH")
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
