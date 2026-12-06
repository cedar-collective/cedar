# XC01 (fixtures/scenario_tables.R) through the Graduation payload. The cone's
# counts are tested in test-exit-credits.R; here, what the page adds: the
# far-along students, their terms, colleges, departments and majors, and the
# page's words.

testthat::local_edition(3)

test_that("XC01: the far-along students are counted by term, college, department and major", {
  p <- build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                  c(xc01$opt, list(line = 90, min_list = 2L)))
  # At 90 or more: X-A (100), X-B (120), X-J (118), X-K (125); two at 120 or more.
  expect_equal(c(p$meta$n_far, p$meta$n_done, p$meta$n_not_recorded), c(4L, 2L, 1L))
  expect_equal(p$series$exit_term, c(202080L, 202110L))
  expect_equal(p$series$n_left, c(1L, 6L))
  expect_equal(p$series$n_far, c(0L, 4L))
  expect_equal(p$series$n_done, c(0L, 2L))
  expect_equal(c(p$colleges$group, p$colleges$n), c("AS", "4"))
  expect_setequal(p$majors$group, c("ANTH", "HIST"))
  expect_equal(p$majors$n, c(2L, 2L))
  expect_equal(p$majors$n_done[p$majors$group == "HIST"], 2L)
  expect_equal(p$majors$n_flagged[p$majors$group == "HIST"], 1L)
  expect_equal(p$meta$n_majors_pooled, 0L)
  # Set against who stopped holding a degree (X-D, in Anthropology): the
  # college's four who left are 4 of 5; Anthropology's two are 2 of 3, and
  # nobody finished in History.
  expect_equal(c(p$colleges$n_finished, p$colleges$left_pct), c(1, 80))
  expect_equal(p$majors$n_finished[order(p$majors$group)], c(1L, 0L))
  expect_equal(p$majors$left_pct[order(p$majors$group)], c(200 / 3, 100))
  expect_false(any(p$majors$is_pre_major))
  expect_true(p$meta$compares_finished)
  # By department, the primary major's: History and Anthropology, two each,
  # named, with the one who finished set against Anthropology's.
  expect_equal(p$departments$n[order(p$departments$group)], c(2L, 2L))
  expect_equal(p$departments$label[order(p$departments$group)], c("Anthropology", "History"))
  expect_equal(p$departments$n_finished[order(p$departments$group)], c(1L, 0L))
  expect_equal(p$departments$left_pct[order(p$departments$group)], c(200 / 3, 100))
  expect_equal(p$meta$n_departments_pooled, 0L)
  # A department is not a major: with Anthropology's majors in the History
  # department, the department is one row of four and the majors stay two.
  one_dept <- xc01$student_terms
  one_dept$primary_dept_code <- "HIST"
  one <- build_graduation_dashboard(one_dept, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                    c(xc01$opt, list(line = 90, min_list = 2L)))
  expect_equal(c(one$departments$group, one$departments$n, one$departments$n_finished, one$departments$left_pct),
               c("HIST", "4", "1", "80"))
  expect_equal(one$majors$n, c(2L, 2L))
  # Nor a college: a student with no department is counted under none, and
  # stays in the college's four. That row is not a department and has no share.
  no_dept <- xc01$student_terms
  no_dept$primary_dept_code[no_dept$primary_major_code == "ANTH"] <- NA_character_
  none <- build_graduation_dashboard(no_dept, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                     c(xc01$opt, list(line = 90, min_list = 2L)))
  expect_equal(none$departments$label[is.na(none$departments$group)], "No department on record")
  expect_equal(none$departments$left_pct[order(none$departments$group, na.last = TRUE)], c(100, NA))
  expect_equal(c(sum(none$departments$n), none$colleges$n), c(4L, 4L))
  # Under the guard a group keeps its counts and has no share (default 30).
  guarded <- build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                        list(student_level = "UG", data_edges = xc01$edges, line = 90, min_list = 2L))
  expect_equal(guarded$colleges$n_finished, 1L)
  expect_true(all(is.na(guarded$colleges$left_pct)) && all(is.na(guarded$majors$left_pct)))
  # A pre-major awards no degree: its row has no share.
  pre <- xc01$student_terms
  pre$is_pre_major[pre$primary_major_code == "HIST"] <- TRUE
  pre_p <- build_graduation_dashboard(pre, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                      c(xc01$opt, list(line = 90, min_list = 2L)))
  expect_equal(pre_p$majors$is_pre_major[order(pre_p$majors$group)], c(FALSE, TRUE))
  expect_equal(pre_p$majors$left_pct[order(pre_p$majors$group)], c(200 / 3, NA))
  # Each earned band is wholly at the line or under it.
  expect_equal(p$bands$n_far, c(0L, 0L, 0L, 1L, 1L, 2L, 0L))

  # A higher line narrows the group; a major under the listing floor is pooled.
  top <- build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                    c(xc01$opt, list(line = 120)))
  expect_equal(top$meta$n_far, 2L)
  expect_equal(nrow(top$majors), 1L)
  expect_equal(c(top$majors$n, top$meta$n_majors_pooled), c(2L, 1L))
  expect_true(is.na(top$majors$group))
  # The pooled row is set against everyone who finished in a major not listed.
  expect_equal(c(top$majors$n_finished, top$majors$left_pct), c(1, 200 / 3))
  # A department under the floor is pooled the same way, in its own row.
  expect_equal(c(top$departments$label, top$departments$n, top$meta$n_departments_pooled),
               c("All other departments (1)", "2", "1"))
  expect_equal(c(top$departments$n_finished, top$departments$left_pct), c(1, 200 / 3))
  expect_error(build_graduation_dashboard(dplyr::select(xc01$student_terms, -primary_college_code), xc01$programs,
                                          xc01$degrees, xc01$terms, test_dims, xc01$opt),
               "lacks primary_college_code")
  expect_error(build_graduation_dashboard(dplyr::select(xc01$student_terms, -primary_dept_code), xc01$programs,
                                          xc01$degrees, xc01$terms, test_dims, xc01$opt),
               "lacks primary_dept_code")
  expect_error(build_graduation_dashboard(dplyr::select(xc01$student_terms, -is_pre_major), xc01$programs,
                                          xc01$degrees, xc01$terms, test_dims, xc01$opt),
               "lacks is_pre_major")
})

test_that("XC01: the aid line counts the registrar's attempted total; a college scopes who left", {
  build <- function(...) build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms,
                                                    test_dims, c(xc01$opt, list(min_list = 1L, ...)))
  p <- build(line = 160)
  # Only X-B: 150 attempted on record and the last term's 12 added. X-B also
  # left with 120 earned, in the top earned band: a part of a band, on this line.
  expect_equal(c(p$meta$basis, p$meta$n_far, p$meta$n_done), c("attempted", "1", "1"))
  # No attempted total is held for a student who finished: nobody to be set against.
  expect_false(p$meta$compares_finished)
  expect_true(all(is.na(p$majors$n_finished)) && all(is.na(p$colleges$left_pct)))
  expect_equal(p$majors$group, "HIST")
  expect_equal(p$bands$n_far, c(0L, 0L, 0L, 0L, 0L, 1L, 0L))
  expect_equal(p$series$n_far, c(0L, 1L))
  expect_error(build(line = 160, basis = "earned"), "counts attempted credits")
  # Every student here is in AS: that college is everyone, another is no one.
  expect_equal(build(line = 90, college = "AS")$meta$n_left, build(line = 90)$meta$n_left)
  expect_equal(build(line = 90, college = "EN")$meta$n_left, 0L)
})

test_that("XC01: a department's summary is the payload for its majors", {
  opt <- graduation_page_opt(graduation_dept_scope("HIST"), xc01$opt$data_edges)
  p <- build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                  c(opt, list(min_list = 1L)), attempts = xc01$attempts)
  # History's leavers: X-B (past the aid limit) and X-K (has the credits), both in a group.
  expect_equal(c(p$meta$n_left, p$meta$n_far), c(2L, 2L))
  expect_equal(p$meta$group, GRADUATION_GROUPS$group)
  expect_equal(p$majors$group, "HIST")
  # Who reached the line is counted in the same scope.
  expect_equal(p$crossings$meta$scope$dept_code, "HIST")
  expect_equal(p$crossings$meta$scope$student_level, opt$student_level)
  # Far along begins at 90 earned credits; the majors followed are those who
  # reached the credits a degree asks for.
  expect_equal(c(p$meta$line, p$crossings$meta$line), c(90, DEGREE_CREDITS))
  expect_equal(c(p$meta$basis, p$crossings$meta$basis), c("earned", "earned"))
  # What was left is read from the majors who reached the far-along line, not
  # the line they are followed from, in the same scope, with the listing floor.
  expect_equal(c(p$left$meta$line, p$left$meta$basis), c("90", "earned"))
  expect_equal(c(p$left$meta$min_n, p$left$meta$n_starts), c(1L, 0L))
  # It is read from attempts: without them the scope cannot be built.
  expect_error(build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                          opt), "read from attempts")
  # Who left under the whole page's scope is not this scope's.
  whole <- graduation_scope_parts(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms,
                                  graduation_page_opt(graduation_page_scope("UG", line = 90), xc01$opt$data_edges))
  expect_error(build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                          opt, attempts = xc01$attempts, parts = whole), "another scope")
})

test_that("XC01: a department's summary counts its majors in any of the three groups, not a line", {
  # X-I (Anthropology, 65 earned) restamped at 165 attempted: past the aid
  # limit with under 90 earned, so in the third group and not at the line.
  programs <- xc01$programs
  programs$overall_credits_attempted[programs$student_id == "X-I"] <- 165
  programs$inst_credits_attempted[programs$student_id == "X-I"] <- 165
  opt <- graduation_page_opt(graduation_dept_scope("ANTH"), xc01$opt$data_edges)
  p <- build_graduation_dashboard(xc01$student_terms, programs, xc01$degrees, xc01$terms, test_dims,
                                  c(opt, list(min_list = 1L)), attempts = xc01$attempts)
  # Anthropology's majors in a group who left: X-A and X-J close, X-I past the limit.
  expect_equal(p$meta$n_far, 3L)
  expect_equal(sum(p$series$n_far), 3L)
  expect_equal(sum(p$majors$n), 3L)
  expect_equal(graduation_far_words(p$meta),
               paste(NEAR_DEGREE_CREDITS, "earned credits or more, or", EXIT_CREDIT_CEILING, "attempted credits or more"))
  # The term chart says whose students these are.
  fig <- plotly::plotly_build(plot_exit_series(p))
  expect_equal(fig$x$layout$yaxis$title, "Left in one of the three groups")
  # Three students: the axis steps by whole students.
  expect_equal(fig$x$layout$yaxis$dtick, 1)
  # Asked for one line instead, the same majors count two.
  line <- graduation_page_opt(graduation_page_scope("UG", line = 90, dept_code = "ANTH", crossing_line = 120,
                                                    coursework_left = TRUE), xc01$opt$data_edges)
  at_line <- build_graduation_dashboard(xc01$student_terms, programs, xc01$degrees, xc01$terms, test_dims,
                                        c(line, list(min_list = 1L)), attempts = xc01$attempts)
  expect_equal(at_line$meta$n_far, 2L)
})

test_that("XC01: a last term is not final until the terms after it had time to show a return", {
  open <- function(window) graduation_open_terms(build_graduation_dashboard(
    xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
    c(xc01$opt, list(line = 90, return_window = window))))
  # Given no time to return, both last terms are final; given two more terms,
  # only Fall 2020's absences could be read, so Spring 2021 is still open.
  expect_equal(open(0L), integer(0))
  expect_equal(open(2L), 202110L)
  # The default four terms reach past the edge for every term: none was read, none is marked.
  expect_equal(open(4L), integer(0))
})

test_that("XC01: with attempts and boards the payload counts each plan's required courses", {
  p <- build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                  c(xc01$opt, list(line = 90, min_list = 2L)), attempts = xc01$attempts,
                                  boards = xc01$boards)
  t <- graduation_required_table(p)
  expect_equal(t$plan, c("Anthropology B.A.", rep("History B.A.", 4)))
  expect_equal(t$n_tried, c(1L, 0L, 0L, 1L, NA))
  expect_equal(p$required$programs$n_not_read, c(0L, 2L))
  # X-A earned 40 of 100 here; the other three all of theirs.
  expect_equal(c(p$meta$n_far_here_known, p$meta$n_far_mostly_elsewhere), c(4L, 1L))
  expect_equal(c(p$meta$median_credits, p$meta$median_credits_here), c(119, 119))
  expect_snapshot(cat(format_graduation_dashboard(p)[-(1:25)], sep = "\n"))
})

test_that("XC01: each required course is a share of those who took it here, set against those who finished", {
  build <- function(line, min_list) build_graduation_dashboard(
    xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
    c(xc01$opt, list(line = line, min_list = min_list)), attempts = xc01$attempts, boards = xc01$boards)
  p <- build(90, 1L)
  hist <- graduation_required_shares(p, "hist-ba")
  # Most often failed and never passed first; the course no one had taken by then last.
  expect_equal(hist$subject_course, c("HIST 201L", "HIST 1101", "HIST 201", "HIST 900"))
  expect_equal(hist$n_took, c(1L, 2L, 1L, NA))
  # Of the two who took HIST 1101 here, X-K failed it and passed it later.
  expect_equal(hist$never_pct, c(100, 0, 0, NA))
  expect_equal(hist$later_pct, c(0, 50, 0, NA))
  expect_equal(hist$failed_pct, c(100, 50, 0, NA))
  # No one finished under the History plan: nothing to set against, and no share.
  expect_equal(hist$n_finished_took, c(0L, 0L, 0L, NA))
  expect_true(all(is.na(hist$finished_pct)))
  # X-D finished under the Anthropology plan, having failed ANTH 101 once and
  # passed it: failed at least once counts the pass after.
  anth <- graduation_required_shares(p, "anth-ba")
  expect_equal(c(anth$n_took, anth$n_tried, anth$n_finished_took, anth$n_finished_failed), c(1L, 1L, 1L, 1L))
  expect_equal(c(anth$never_pct, anth$finished_pct), c(100, 100))
  expect_equal(p$required$programs$n_finished, c(1L, 0L))

  # A share needs as many students who took the course here as a plan needs
  # to be listed; a course under it comes after the courses that have one.
  at_floor <- build(90, 2L)
  floor <- graduation_required_shares(at_floor, "hist-ba")
  expect_equal(floor$subject_course, c("HIST 1101", "HIST 201", "HIST 201L", "HIST 900"))
  expect_equal(floor$never_pct, c(0, NA, NA, NA))
  # The chart draws only the courses with a share; the table lists the rest.
  under <- expect_no_warning(plotly::plotly_build(plot_exit_required(at_floor, "hist-ba")))$x
  expect_equal(as.vector(under$data[[1]]$y), "HIST 1101")
  expect_equal(as.vector(under$layout$yaxis$categoryarray), "HIST 1101")

  # The chart draws the courses with a share, in the same order, with the
  # finishers' mark only where someone finished under the plan.
  # Built without a warning: an attribute plotly does not know is dropped with one.
  traces <- function(id) expect_no_warning(plotly::plotly_build(plot_exit_required(p, id)))$x$data
  drawn <- traces("hist-ba")
  expect_equal(vapply(drawn, `[[`, "", "name"), c("Left: failed it, never passed", "Left: failed it, passed later"))
  expect_equal(as.vector(drawn[[1]]$y), c("HIST 201L", "HIST 1101", "HIST 201"))
  expect_equal(as.vector(drawn[[2]]$x), c(0, 50, 0))
  marked <- traces("anth-ba")
  expect_equal(marked[[3]]$name, "Finished: failed it at least once")
  expect_equal(c(marked[[3]]$y, marked[[3]]$x), c("ANTH 101", "100"))

  # On the attempted line no one is set against the students who left.
  limit <- build(160, 1L)
  expect_false(limit$meta$compares_finished)
  expect_true(all(is.na(limit$required$courses$n_finished_took)))
  expect_true(all(is.na(limit$required$programs$n_finished)))
})

test_that("XC01: a credit line built over the scope's shared parts is the payload built alone", {
  opt <- function(line, ...) c(xc01$opt, list(line = line, min_list = 2L, ...))
  build <- function(line, parts = NULL, ...) build_graduation_dashboard(
    xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims, opt(line, ...),
    attempts = xc01$attempts, boards = xc01$boards, parts = parts)
  parts <- graduation_scope_parts(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, opt(90))
  # Who left is counted once; every line reads it.
  for (line in GRADUATION_LINES$line) expect_identical(build(line, parts), build(line))
  # The students followed are those who reached the page's own line unless
  # another is named; either way the far-along students are the line's, and
  # the parts are the same scope's.
  own <- build(90, parts)
  other <- build(90, parts, crossing_line = 160)
  expect_equal(c(own$crossings$meta$line, own$crossings$meta$basis), c("90", "earned"))
  expect_equal(c(other$crossings$meta$line, other$crossings$meta$basis), c("160", "attempted"))
  expect_identical(other[setdiff(names(other), "crossings")], own[setdiff(names(own), "crossings")])
  # What was left is read only when asked for, over the same parts, from the
  # students who reached the line the page shows.
  expect_null(own$left)
  asked <- build(90, parts, coursework_left = TRUE)
  expect_equal(c(asked$left$meta$line, asked$left$meta$basis), c("90", "earned"))
  expect_identical(asked[setdiff(names(asked), "left")], own[setdiff(names(own), "left")])
  # The payload is counted from the parts it is handed, not counted again:
  # with nobody in them, nobody was far along.
  nobody <- parts
  nobody$exit$students <- nobody$exit$students[0, ]
  expect_equal(build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                          opt(90), parts = nobody)$meta$n_far, 0L)
  # Parts counted under another scope are refused, never read as this one's.
  expect_error(build(90, parts, return_window = 0L), "another scope")
  elsewhere <- graduation_scope_parts(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms,
                                      c(opt(90), list(campus = "EA")))
  expect_error(build(90, elsewhere), "another scope")
})

test_that("the Graduation page's scope has one form, and the page opens on a scope it can ask for", {
  scope <- graduation_page_scope("UG", c("EA", "ABQ"), "120")
  expect_identical(scope, list(level = "UG", campus = c("ABQ", "EA"), college = NULL, dept_code = NULL, line = 120,
                               basis = "earned", crossing_line = 120, coursework_left = FALSE, group = NULL))
  # The line students are followed from is the page's own unless another of
  # its lines is named.
  expect_identical(graduation_page_scope("UG", line = 90, crossing_line = "120")[c("line", "crossing_line")],
                   list(line = 90, crossing_line = 120))
  expect_error(graduation_page_scope("UG", line = 90, crossing_line = 100), "not one of the page's credit lines")
  expect_error(graduation_page_scope("UG", line = 90, crossing_line = "later"), "one credit line")
  # The same campuses in another order, or named twice, are the same scope.
  expect_identical(graduation_page_scope("UG", c("ABQ", "EA", "ABQ"), 120), scope)
  # No campus picked is every campus, however the browser says it.
  expect_null(graduation_page_scope("UG", character(0))$campus)
  expect_null(graduation_page_scope("UG", NULL)$campus)
  expect_error(graduation_page_scope(c("UG", "GR")), "one student level")
  expect_error(graduation_page_scope("UG", line = "most"), "one credit line")
  expect_error(graduation_page_scope("UG", line = 100), "not one of the page's credit lines")
  # The lines are the ones the three groups begin at: 105 is not one of them.
  expect_equal(GRADUATION_LINES$line, GRADUATION_GROUPS$line)
  expect_error(graduation_page_scope("UG", line = 105), "not one of the page's credit lines")
  # A tab of the page names a group: its students are far along, whatever line
  # was passed, and they are followed from the line the group begins at.
  expect_identical(graduation_page_scope("UG", line = 90, crossing_line = 90, group = "limit")[
                     c("line", "basis", "crossing_line", "group")],
                   list(line = 160, basis = "attempted", crossing_line = 160, group = "limit"))
  expect_error(graduation_page_scope("UG", group = "far"), "not one of the page's groups")
  expect_error(graduation_page_scope("UG", group = c("close", "limit")), "not one of the page's groups")
  expect_error(graduation_page_scope("UG", group = c("close", "close", "credits", "limit")), "not one of the page's groups")
  # All three at once (a department's summary), named in any order: far along
  # from the first group's line, followed from the line asked for.
  expect_identical(graduation_page_scope("UG", line = 160, crossing_line = 120, group = rev(GRADUATION_GROUPS$group))[
                     c("line", "basis", "crossing_line", "group")],
                   list(line = 90, basis = "earned", crossing_line = 120, group = GRADUATION_GROUPS$group))
  # Colleges take one form as campuses do; the aid line counts attempted credits.
  expect_identical(graduation_page_scope("UG", "ABQ", 160, c("FA", "AS", "FA"))[c("college", "basis")],
                   list(college = c("AS", "FA"), basis = "attempted"))
  expect_null(graduation_page_scope("UG", college = character(0))$college)
  # A department's summary (Dept Trends): its undergraduates on every home
  # campus, far along in any of the three groups and followed from the
  # credits a degree asks for.
  expect_identical(graduation_dept_scope("HIST"),
                   list(level = names(CEDAR_STUDENT_LEVEL_LABELS)[[1]], campus = NULL, college = NULL,
                        dept_code = "HIST", line = GRADUATION_GROUPS$line[[1]], basis = "earned",
                        crossing_line = DEGREE_CREDITS, coursework_left = TRUE, group = GRADUATION_GROUPS$group))
  expect_error(graduation_dept_scope(c("HIST", "ANTH")), "one department code")
  expect_error(graduation_dept_scope(""), "one department code")

  # It opens on the first level, the main campuses it offers and the three groups.
  opens_on <- graduation_default_scope(c("ZZ", CEDAR_CAMPUS_MAIN))
  expect_identical(opens_on, list(level = names(CEDAR_STUDENT_LEVEL_LABELS)[[1]], campus = CEDAR_CAMPUS_MAIN,
                                  college = NULL, groups = GRADUATION_GROUPS$group))
  expect_identical(graduation_default_scope("ZZ")$campus, character(0))
  opt <- graduation_page_opt(graduation_page_scope(opens_on$level, opens_on$campus, group = opens_on$groups[[1]]),
                             xc01$opt$data_edges)
  expect_identical(opt, list(student_level = opens_on$level, campus = sort(CEDAR_CAMPUS_MAIN), college = NULL,
                             dept_code = NULL, line = GRADUATION_LINES$line[[1]], basis = "earned",
                             crossing_line = GRADUATION_LINES$line[[1]], coursework_left = FALSE,
                             group = "close", data_edges = xc01$opt$data_edges, class_pace = FALSE))
})

test_that("XC01: the page's words", {
  p <- build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                  c(xc01$opt, list(line = 90, min_list = 2L)))
  none <- build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                     c(xc01$opt, list(first_exit_term = 202310L)))
  expect_snapshot({
    cat(format_graduation_dashboard(p), sep = "\n")
    cat("\n", graduation_headline(none), "\n")
  })
  expect_equal(graduation_band_table(p)$n, c(1L, 0L, 1L, 1L, 1L, 2L, 1L))
})

test_that("XC01: a tab's payload is the students who left in its group, each student in one tab", {
  build <- function(group, ...) {
    scope <- graduation_page_scope("UG", group = group)
    build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                               c(xc01$opt, list(group = group, line = scope$line, min_list = 1L, ...)))
  }
  close <- build("close")
  credits <- build("credits")
  limit <- build("limit")
  # A (100 earned) and J (118) are close; K (125) has the credits; B has 120
  # earned and 162 attempted: past the ceiling, so in the third tab and not
  # the second. C and I (under 90) and H (no total) are in no tab.
  expect_equal(c(close$meta$n_far, credits$meta$n_far, limit$meta$n_far), c(2L, 1L, 1L))
  expect_equal(c(close$meta$group, credits$meta$group, limit$meta$group), GRADUATION_GROUPS$group)
  expect_equal(close$meta$n_far + credits$meta$n_far + limit$meta$n_far, sum(close$groups$n))
  expect_equal(close$groups, limit$groups)
  # By last term: all four stopped after Spring 2021.
  expect_equal(close$series$n_far, c(0L, 2L))
  expect_equal(limit$series$n_far, c(0L, 1L))
  expect_equal(c(sum(close$bands$n_far), sum(credits$bands$n_far), sum(limit$bands$n_far)), c(2L, 1L, 1L))
  # Each earned group is set against the students who finished in the same
  # department (D, in Anthropology); the group past the ceiling is not, as on
  # the attempted line.
  expect_equal(close$departments$label, "Anthropology")
  expect_equal(c(close$departments$n, close$departments$n_finished), c(2L, 1L))
  expect_equal(close$departments$left_pct, 200 / 3)
  expect_equal(credits$departments$label, "History")
  expect_equal(c(credits$departments$n, credits$departments$n_finished, credits$departments$left_pct), c(1, 0, 100))
  expect_true(close$meta$compares_finished && credits$meta$compares_finished)
  expect_false(limit$meta$compares_finished)
  expect_true(is.na(limit$departments$n_finished) && is.na(limit$departments$left_pct))
  # X-B (GPA 1.8, past the ceiling) is the one student under the GPA floor.
  # A tab's table shows the GPA count: everyone past the ceiling no longer
  # meets a standard, whatever their GPA, so that count cannot tell them apart.
  expect_equal(c(close$departments$n_gpa_below, credits$departments$n_gpa_below, limit$departments$n_gpa_below), c(0L, 0L, 1L))
  low_floor <- build("limit", gpa_floor = 1.5)
  expect_equal(c(low_floor$departments$n_flagged, low_floor$departments$n_gpa_below), c(1L, 0L))
  # A group is followed from the line it begins at.
  expect_equal(c(close$crossings$meta$line, credits$crossings$meta$line, limit$crossings$meta$line), c(90, 120, 160))
  expect_equal(limit$crossings$meta$basis, "attempted")
  # A group and a line that is not its own are refused, never read as either.
  expect_error(build_graduation_dashboard(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, test_dims,
                                          c(xc01$opt, list(group = "credits", line = 90))),
               "does not begin at the 90 line")
  # The page names a group's students in the group's words; a line's, as the line or more.
  expect_equal(graduation_far_words(close$meta), "90 to 119 earned credits and under 160 attempted")
  expect_equal(graduation_far_words(list(line = 90, basis = "earned")), "90 earned credits or more")
  expect_snapshot({
    cat(graduation_headline(close), "\n")
    cat(graduation_headline(limit), "\n")
  })
  fig <- plotly::plotly_build(plot_exit_series(limit))
  expect_equal(as.numeric(fig$x$data[[1]]$y), c(0, 1))
  expect_equal(fig$x$layout$yaxis$title, "Left in this group")
})

test_that("EC01: the entering classes' pace, as the page shows it", {
  pace <- get_entering_class_retention(ec01$student_terms, ec01$degrees,
                                       list(student_level = "UG", data_edges = ec01$edges, min_n = 1L, n_terms = 4L,
                                            term_type = "fall", pace = DEGREE_PACE_TERM_CREDITS))
  s <- graduation_pace_shares(pace, 2L)
  # Fall 2020: one degree, one on the four-year pace, two slower, two gone of six.
  expect_equal(s$class, c("Fall 2020", "Fall 2021"))
  expect_equal(unlist(s[1, c("degree_pct", "four_year_pct", "slower_pct", "gone_pct")], use.names = FALSE),
               100 * c(1, 1, 2, 2) / 6)
  # The shares are the whole class.
  expect_equal(rowSums(s[grepl("_pct$", names(s)) & names(s) != "here_pct"]), c(100, 100))
  # Fall 2021's fourth term is past the settled edge: one class left.
  expect_equal(graduation_pace_shares(pace, 4L)$class, "Fall 2020")
  expect_snapshot(cat(format_graduation_pace(pace), sep = "\n"))
})

test_that("EC01: a transfer class is described by what it earns here, not by a four-year pace", {
  pace <- get_entering_class_retention(ec01$student_terms, ec01$degrees,
                                       list(term_type = "fall", min_n = 1L, entry = "transfer", data_edges = ec01$edges,
                                            n_terms = 4L, arrival_credits = c(30, 60), pace = DEGREE_PACE_TERM_CREDITS),
                                       ec01$programs)
  attr(pace, "started") <- "transfer"
  attr(pace, "arrival_band") <- "30 to 59"
  expect_equal(graduation_pace_shares(pace, 2L)$slower_pct, 100)
  expect_snapshot(cat(format_graduation_pace(pace), sep = "\n"))
})
