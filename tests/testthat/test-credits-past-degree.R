# PC01 (fixtures/scenario_tables.R): the payload for Graduation's sections on the students enrolled in
# each group this fall, and for the past-120 sections of Has the Credits.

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

test_that("PC01: who would be in the group on the credits from here alone", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  # Has the credits: C-I brought all 150 and has earned none here, so is past
  # 120 only with the credit brought. Past the aid limit, read on attempted
  # credits: C-B attempted 180 here and is past 160 alone; C-K attempted
  # nothing here before the fall. No one is close.
  expect_equal(p$sources$groups$group, c("close", "credits", "limit"))
  expect_equal(p$sources$groups$n_here_alone, c(0L, 0L, 1L))
  expect_equal(past_degree_sources(p, "limit")$n_here_alone, 1L)
  # The aid limit reads attempted credits, so here alone does too. With the
  # ceiling at 170, C-B (180 attempted here, 165 of them earned) is past it
  # on the credits from here alone; C-K (165 attempted, all elsewhere) is
  # under it and close to a degree, on credit brought.
  scope <- pc01$opt[intersect(names(pc01$opt), c("data_edges", "student_level", "campus", "college", "dept_code"))]
  standing <- get_credit_standing(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts,
                                  c(scope, list(min_n = p$meta$min_n, ceiling = 170)))
  high <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                    opt = pc01$opt, standing = standing)
  expect_equal(high$sources$groups$n, c(1L, 1L, 1L))
  expect_equal(high$sources$groups$n_here_alone, c(0L, 0L, 1L))
})

test_that("PC01: last fall's students in each group a year later, by the credit they brought", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  # Fall 2021. Close: C-A (brought 60) had a degree by the next fall. Has the
  # credits: C-B (brought none) was enrolled, C-C (brought 150) had a degree.
  # Past the limit: C-E (brought 170) was gone.
  expect_equal(p$meta$followed_term, 202180)
  close <- past_degree_followed_rows(p, "close")
  expect_equal(c(close$band, close$n_followed, close$n_degree, close$n_gone), c("60 or more", "1", "1", "0"))
  credits <- past_degree_followed_rows(p, "credits")
  expect_equal(credits$band, c("None", "60 or more"))
  expect_equal(credits$n_followed, c(1L, 1L))
  expect_equal(credits$n_enrolled, c(1L, 0L))
  expect_equal(credits$degree_share, c(0, 1))
  expect_equal(credits$gone_share, c(0, 0))
  limit <- past_degree_followed_rows(p, "limit")
  expect_equal(c(limit$band, limit$gone_share, limit$degree_share), c("60 or more", "1", "0"))
  # Every band is a row for every group in the payload; the view keeps those with a student.
  expect_equal(nrow(p$sources$followed), 12L)
  # Under the guard a band is listed with its count and no share.
  guarded <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                       opt = utils::modifyList(pc01$opt, list(min_n = 2L)))
  g <- past_degree_followed_rows(guarded, "credits")
  expect_equal(g$n_followed, c(1L, 1L))
  expect_true(all(is.na(g$gone_share)) && all(is.na(g$degree_share)))
  expect_error(past_degree_followed_rows(p, "gone"), "no such group")
})

test_that("PC01: the three groups set against each other, a row a group, each figure its tab's own", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  g <- past_degree_group_glance(p)
  expect_equal(g$group, GRADUATION_GROUPS$group)
  expect_equal(g$label, GRADUATION_GROUPS$label)
  # Fall 2022's students: no one close, C-I with the credits (all 150 brought),
  # C-B and C-K past the aid limit, one of them there on credits from here alone.
  expect_equal(g$n, c(0L, 1L, 2L))
  expect_equal(g$mean_brought, c(NA, 150, 50))
  expect_equal(g$n_here_alone, c(0L, 0L, 1L))
  expect_equal(g$here_alone_share, c(NA, 0, 0.5))
  # The courses they took that fall: a group with no student took none and has no share.
  expect_equal(g$n_course_students, c(0L, 1L, 2L))
  expect_equal(g$n_courses, c(0L, 2L, 4L))
  expect_equal(g$n_own_dept, c(0L, 2L, 2L))
  expect_equal(g$own_dept_share, c(NA, 1, 0.5))
  # Fall 2021's students a year later, every band of credit brought together.
  expect_equal(g$n_followed, c(1L, 2L, 1L))
  expect_equal(g$n_gone, c(0L, 0L, 1L))
  expect_equal(g$n_degree, c(1L, 1L, 0L))
  expect_equal(g$gone_share, c(0, 0, 1))
  expect_equal(g$degree_share, c(1, 0.5, 0))

  # Each figure is the one the group's own tab shows.
  for (group in GRADUATION_GROUPS$group) {
    row <- g[g$group == group, ]
    expect_equal(c(row$n, row$n_here_alone), unlist(past_degree_sources(p, group)[c("n", "n_here_alone")], use.names = FALSE))
    later <- past_degree_followed_rows(p, group)
    expect_equal(c(row$n_followed, row$n_gone, row$n_degree), c(sum(later$n_followed), sum(later$n_gone), sum(later$n_degree)))
    mix <- past_degree_course_view(p, NULL, group)$mix
    expect_equal(c(row$n_courses, row$n_own_dept), c(sum(mix$n_courses), sum(mix$n_own_dept)))
  }

  # A share needs min_n of the students it is a share of: at 2, the one
  # student with the credits has none, nor does one student followed.
  guarded <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                       opt = modifyList(pc01$opt, list(min_n = 2L)))
  gg <- past_degree_group_glance(guarded)
  expect_equal(gg$here_alone_share, c(NA, NA, 0.5))
  expect_equal(gg$own_dept_share, c(NA, NA, 0.5))
  expect_equal(gg$gone_share, c(NA, 0, NA))
  expect_equal(gg$degree_share, c(NA, 0.5, NA))
  expect_equal(gg$n_gone, g$n_gone)

  broken <- p
  broken$meta$min_n <- NULL
  expect_error(past_degree_group_glance(broken), "lacks min_n")
  broken <- p
  broken$standing$course_mix$n_own_dept <- NULL
  expect_error(past_degree_group_glance(broken), "course_mix lacks n_own_dept")
  broken <- p
  broken$sources$groups <- broken$sources$groups[2:1, ]
  expect_error(past_degree_group_glance(broken), "not a row a group")
})

test_that("PC01: which programs each group's students are in, against the program's students in the three groups", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  # Fall 2022: C-I has the credits, C-B and C-K are past the limit, all three
  # History majors. One of History's three is in the middle group and two
  # past the limit, which is every program's share too: no gap.
  all <- p$group_programs$groups
  expect_equal(all$group, c("close", "credits", "limit"))
  expect_equal(all$n_group, c(0L, 1L, 2L))
  expect_equal(all$share, c(0, 1 / 3, 2 / 3))
  credits <- past_degree_group_program_table(p, "credits")
  expect_equal(c(credits$code, credits$label), c("HIST", "History"))
  expect_equal(c(credits$n_group, credits$n_far), c(1L, 3L))
  expect_equal(c(credits$share, credits$all_share, credits$gap_pts), c(1 / 3, 1 / 3, 0))
  # How far chance alone could move the gap: 1 of 3 against every program's 1 of 3.
  expect_equal(credits$chance_pts, 200 * sqrt(2 * (1 / 3) * (2 / 3) / 3))
  expect_false(credits$beyond)
  # Fall 2021's History students with the credits: C-B enrolled, C-C a degree
  # (C-E, past 160 attempted and gone, is the limit group's).
  expect_equal(c(credits$n_then, credits$degree_share, credits$enrolled_share, credits$gone_share), c(2, 1 / 2, 1 / 2, 0))
  limit <- past_degree_group_program_table(p, "limit")
  expect_equal(c(limit$n_group, limit$n_far, limit$n_then, limit$gone_share), c(2, 3, 1, 1))
  expect_equal(nrow(past_degree_group_program_table(p, "close")), 0L)
  # Here C-I is filed under Anthropology that fall. Anthropology's one
  # far-along student has the credits (all of it, where a third of everyone
  # does); History's two are both past the limit (all, against two thirds).
  st <- pc01$student_terms
  st$primary_major_code[st$student_id == "C-I" & st$term == 202280L] <- "ANTH"
  moved <- build_credits_past_degree(st, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  anth <- past_degree_group_program_table(moved, "credits")
  expect_equal(c(anth$code, anth$n_group, anth$n_far), c("ANTH", "1", "1"))
  expect_equal(c(anth$share, anth$gap_pts), c(1, 100 * 2 / 3))
  # No Anthropology student was in the group the fall before: nothing a year later.
  expect_true(is.na(anth$n_then) && is.na(anth$gone_share))
  hist <- past_degree_group_program_table(moved, "limit")
  expect_equal(c(hist$code, hist$n_group, hist$n_far), c("HIST", "2", "2"))
  expect_equal(c(hist$share, hist$gap_pts), c(1, 100 / 3))
  # A share needs min_n of the program's students in the three groups, and a
  # year later min_n followed: Anthropology's one is counted with no share.
  guarded <- build_credits_past_degree(st, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                       opt = utils::modifyList(pc01$opt, list(min_n = 2L)))
  g <- past_degree_group_program_table(guarded, "credits")
  expect_equal(g$n_group, 1L)
  expect_true(is.na(g$share) && is.na(g$gap_pts))
  expect_equal(past_degree_group_program_table(guarded, "limit")$share, 1)
  # A program is listed for a group at min_list of its students in it: under
  # that it is counted, not listed.
  small <- build_credits_past_degree(st, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                     opt = utils::modifyList(pc01$opt, list(min_list = 2L)))
  expect_equal(nrow(past_degree_group_program_table(small, "credits")), 0L)
  expect_equal(past_degree_group_program_table(small, "limit")$code, "HIST")
  expect_equal(small$group_programs$groups$n_majors_unlisted, c(0L, 1L, 0L))
  expect_equal(small$group_programs$groups$n_students_unlisted, c(0L, 1L, 0L))
  expect_error(past_degree_group_program_table(p, "gone"), "no such group")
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
  # A program is listed for its graduates alone: its students enrolled in a
  # group now are Which Programs' (past_degree_group_program_table()).
  # Anthropology, with no one enrolled past the line, is listed.
  expect_false(any(c("n_past", "past_share", "n_then", "gone_share") %in% names(t)))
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
  expect_true(is.na(g$median_brought))
  # History's graduates who can be read number four or more, none started
  # elsewhere: a share, and no department to name.
  expect_equal(g$started_elsewhere_share, 0)
  expect_true(is.na(g$top_origin))
  # History itself falls under a higher bar: its six graduates are not listed.
  none <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                    opt = utils::modifyList(pc01$opt, list(min_list = 7L)))
  expect_equal(nrow(past_degree_program_table(none)), 0L)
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

test_that("PC01: What They Took, a group at a time, for every program or narrowed to one", {
  # C-I is the one History major with the credits in Fall 2022: History is the
  # one program to choose, and a course needs three of its students to list.
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  progs <- past_degree_course_programs(p, test_dims)
  expect_equal(c(progs$code, progs$label), c("HIST", "History"))
  expect_equal(progs$n_students, 1L)
  every <- past_degree_course_view(p)
  expect_equal(every$courses$subject_course, c("HIST 301", "HIST 499"))
  expect_equal(c(every$group, every$n_students), c("credits", "1"))
  expect_null(every$major)
  # The other group with students that fall is set beside it.
  expect_equal(c(every$mix$group, every$others$group), c("credits", "limit"))
  hist <- past_degree_course_view(p, "HIST")
  expect_equal(c(hist$n_students, hist$min_n), c(1L, 3L))
  expect_equal(nrow(hist$courses), 0L)
  expect_equal(hist$mix$n_courses, 2L)
  expect_identical(past_degree_course_view(p, ""), every)
  expect_error(past_degree_course_view(p, "ANTH"), "no student in the group in major ANTH")
  # Past the aid limit: C-B and C-K, both History majors, each took HIST 301 and MATH 101.
  limit <- past_degree_course_view(p, group = "limit")
  expect_equal(limit$courses$subject_course, c("HIST 301", "MATH 101"))
  expect_equal(limit$courses$n_students, c(2L, 2L))
  expect_equal(c(limit$n_students, limit$mix$n_courses, limit$mix$n_own_dept), c(2L, 4L, 2L))
  expect_equal(past_degree_course_programs(p, test_dims, "limit")$n_students, 2L)
  # No one is close that fall: a view with no row, and no program to choose.
  close <- past_degree_course_view(p, group = "close")
  expect_equal(c(close$n_students, nrow(close$mix), nrow(close$courses)), c(0L, 0L, 0L))
  expect_equal(nrow(past_degree_course_programs(p, test_dims, "close")), 0L)
  expect_error(past_degree_course_view(p, group = "gone"), "no such group")
  # A program needs min_list students in the group to be offered.
  expect_equal(nrow(past_degree_course_programs(
    build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                              opt = utils::modifyList(pc01$opt, list(min_list = 2L))), test_dims)), 0L)
})

test_that("PC01: What They Took against the students' own degree plans", {
  bare <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  expect_false(bare$meta$plans_read)
  expect_true(is.na(past_degree_course_view(bare)$mix$n_toward))
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt,
                                 plan_courses = pc01$plan_courses)
  expect_true(p$meta$plans_read)
  # C-I, in History's B.A.: the plan names HIST 301 and not HIST 499, which
  # is in their own department. Both are toward the major.
  credits <- past_degree_course_view(p)
  # Both are in C-I's own department, so no other major is read against a plan.
  expect_equal(credits$courses$n_own_dept, c(1L, 1L))
  expect_equal(credits$courses$n_other_with_plan, c(0L, 0L))
  expect_equal(c(p$meta$n_plan_codes, p$meta$n_plan_codes_new), c(3L, 0L))
  expect_equal(c(credits$mix$n_plan_students, credits$mix$n_plan_courses, credits$mix$n_in_plan,
                 credits$mix$n_toward, credits$mix$n_none_toward), c(1L, 2L, 1L, 2L, 0L))
  # Past the limit: C-B has a plan, which names both courses; C-K has none on file.
  limit <- past_degree_course_view(p, group = "limit")
  expect_equal(c(limit$mix$n_students, limit$mix$n_plan_students, limit$mix$n_plan_courses, limit$mix$n_in_plan),
               c(2L, 1L, 2L, 2L))
  # MATH 101 is in neither student's department: of the two, C-B has a plan,
  # and it names the course.
  expect_equal(limit$courses$n_own_dept, c(2L, 0L))
  expect_equal(limit$courses$n_other_with_plan, c(0L, 1L))
  expect_equal(limit$courses$n_other_named, c(0L, 1L))
  # The scope's standing built ahead with the plans gives the same payload.
  scope <- pc01$opt[intersect(names(pc01$opt), c("data_edges", "student_level", "campus", "college", "dept_code"))]
  standing <- get_credit_standing(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts,
                                  c(scope, list(min_n = p$meta$min_n)), plan_courses = pc01$plan_courses)
  expect_identical(build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims,
                                             opt = pc01$opt, standing = standing), p)
})

test_that("PC01: the recent graduates by the credit they brought", {
  p <- build_credits_past_degree(pc01$student_terms, pc01$programs, pc01$degrees, pc01$attempts, test_dims, opt = pc01$opt)
  # Past the second band's edge, 135: of the graduates with credit brought on
  # record, C-A (150, brought 60) and C-C (162, brought 150) both are.
  expect_equal(p$meta$graduates_past, 135)
  b <- past_degree_graduates_brought(p)
  expect_equal(c(b$band, b$n, b$n_past, b$median, b$past_share), c("60 or more", "2", "2", "156", "1"))
  expect_equal(p$graduates_brought$band, c("None", "1 to 29", "30 to 59", "60 or more"))
  # Here D-A (124), D-B (140, two majors: once) and D-H (118) have a record
  # that says they brought nothing: one of the three finished at 135 or more.
  nothing <- tibble::tibble(student_id = c("D-A", "D-B", "D-H"), student_level = "Undergraduate",
                            inst_credits_attempted = c(124, 140, 118), overall_credits_attempted = c(124, 140, 118),
                            inst_credits_earned = c(124, 140, 118), overall_credits_earned = c(124, 140, 118))
  more <- build_credits_past_degree(pc01$student_terms, dplyr::bind_rows(pc01$programs, nothing), pc01$degrees,
                                    pc01$attempts, test_dims, opt = pc01$opt)
  m <- past_degree_graduates_brought(more)
  expect_equal(m$band, c("None", "60 or more"))
  expect_equal(m$n, c(3L, 2L))
  expect_equal(m$n_past, c(1L, 2L))
  expect_equal(m$median, c(124, 156))
  expect_equal(m$past_share, c(1 / 3, 1))
  # Under the guard a band keeps its count and has no share.
  guarded <- build_credits_past_degree(pc01$student_terms, dplyr::bind_rows(pc01$programs, nothing), pc01$degrees,
                                       pc01$attempts, test_dims, opt = utils::modifyList(pc01$opt, list(min_n = 3L)))
  expect_equal(past_degree_graduates_brought(guarded)$past_share, c(1 / 3, NA))

  # The same graduates as two wholes, each divided by the credit brought: the
  # three who finished at 135 or more (D-B, who brought none; C-A and C-C, 60
  # or more) and the two who finished with fewer (D-A and D-H, none). A side's
  # parts add to it and the sides to the graduates; a band with nobody is a
  # part of zero, so both sides list the same four.
  split <- past_degree_graduates_brought_split(more)
  expect_equal(c(split$n, split$past$n, split$fewer$n), c(5L, 3L, 2L))
  expect_equal(split$past$parts$n, c(1L, 0L, 0L, 2L))
  expect_equal(split$fewer$parts$n, c(2L, 0L, 0L, 0L))
  expect_equal(split$past$parts$n + split$fewer$parts$n, more$graduates_brought$n)
  expect_equal(split$past$parts$n, more$graduates_brought$n_past)
  # A band looks the same here as where this fall's students are divided by it.
  expect_equal(split$past$parts[c("tone", "label")], past_degree_brought_parts(more, "credits")[c("tone", "label")])
  expect_equal(split$fewer$parts$label, c("brought none", "brought 1 to 29", "brought 30 to 59", "brought 60 or more"))
  # Under the guard a side keeps its count and is not divided.
  held <- past_degree_graduates_brought_split(guarded)
  expect_equal(held$past$parts$n, c(1L, 0L, 0L, 2L))
  expect_equal(held$fewer$n, 2L)
  expect_null(held$fewer$parts)
  # Nobody on record: no side is divided. (Each payload below is `more` with
  # its graduates_brought table replaced whole.)
  nobody <- more
  nobody$graduates_brought <- dplyr::mutate(more$graduates_brought, n = 0L, n_past = 0L)
  none <- past_degree_graduates_brought_split(nobody)
  expect_equal(none$n, 0L)
  expect_null(none$past$parts)
  no_counts <- more
  no_counts$graduates_brought <- more$graduates_brought["band"]
  expect_error(past_degree_graduates_brought_split(no_counts), "graduates_brought needs")
  band_missing <- more
  band_missing$graduates_brought <- more$graduates_brought[c(1, 2, 4), ]
  expect_error(past_degree_graduates_brought_split(band_missing), "not a row each")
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
                                 degree_totals = degree_credit_totals(pc01$boards), opt = pc01$opt,
                                 plan_courses = pc01$plan_courses)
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
