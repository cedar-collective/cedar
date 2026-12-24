# scripts/suite-reach.R: which browser suites a change can reach, so that
# `./run-tests.sh --changed` runs a changed page's own suites and, for a
# helper, the suites of the pages that use it. The small app and what it
# stands for are in helper-test-reach.R.

test_that("a page's change reaches its own suite, and a comment reaches none", {
  testthat::local_edition(3)
  # With no earlier text the whole file changed. The demo and first-sessions
  # suites press the Report page's button too, and are the runner's to ask for.
  whole <- suite_reach_on_tree(suite_tree, "R/modules/report.R")
  expect_equal(whole$suites, "report")
  expect_equal(whole$reports, "smoke")
  expect_snapshot(writeLines(whole$why))
  # A helper of the page's own, and a line that is no code.
  expect_equal(suite_reach_on_tree(suite_tree, "R/modules/report.R",
                                   before = suite_earlier("R/modules/report.R", "\"50%\"", "\"40%\""))$suites,
               "report")
  commented <- suite_reach_on_tree(
    suite_tree, "R/modules/report.R",
    before = list("R/modules/report.R" = c("# a comment since removed", suite_tree[["R/modules/report.R"]])))
  expect_equal(commented$suites, character())
  expect_equal(commented$why[[1]], "R/modules/report.R: no statement's code changed")
  # A module mounted inside a page is reached as the page: the Seats page's
  # table, its notes (mounted under an id built as the page is drawn) and the
  # Report page's note (which has no server).
  expect_equal(suite_reach_on_tree(suite_tree, "R/modules/seat-rows.R")$suites, "seats")
  expect_equal(suite_reach_on_tree(suite_tree, "R/modules/seat-notes.R")$suites, "seats")
  expect_equal(suite_reach_on_tree(suite_tree, "R/modules/report-note.R")$suites, "report")
  expect_equal(suite_reach_on_tree(suite_tree, c("R/modules/report.R", "R/modules/seat-rows.R"))$suites,
               c("report", "seats"))
  # A guide and a style sheet are not code it reads.
  expect_equal(suite_reach_on_tree(suite_tree, c("docs/users/report.md", "www/site.css"))$suites, character())
})

test_that("a helper reaches the suites of the pages that use it, and no others", {
  testthat::local_edition(3)
  helpers <- "R/modules/ui-helpers.R"
  note <- suite_reach_on_tree(suite_tree, helpers, before = suite_earlier(helpers, "tags$p(text)", "tags$span(text)"))
  card <- suite_reach_on_tree(suite_tree, helpers, before = suite_earlier(helpers, "tags$div(value)", "tags$b(value)"))
  expect_equal(note$suites, "seats")
  expect_equal(card$suites, "report")
  expect_snapshot(writeLines(note$why))
  # With no earlier text every helper changed, and every page with a suite
  # of its own is reached.
  expect_equal(suite_reach_on_tree(suite_tree, helpers, wide = 4L)$suites, c("grades", "report", "rooms", "seats"))
  # A calculation reaches the page that shows it, through the reactive that
  # calls it and the output that draws the reactive.
  expect_equal(suite_reach_on_tree(suite_tree, "R/cones/grades.R")$suites, "grades")
})

test_that("a statement of server.R and a page of ui.R reach the suites that drive them", {
  # Grades has no module: its suite names the ids "grade_term" and "grade_plot".
  expect_equal(suite_reach_on_tree(suite_tree, "server.R",
                                   before = suite_earlier("server.R", "plot(grade_rows())", "plot(1)"))$suites,
               "grades")
  expect_equal(suite_reach_on_tree(suite_tree, "ui.R",
                                   before = suite_earlier("ui.R", "\"Term\"", "\"Semester\""))$suites,
               "grades")
  # A page handed other arguments where it is mounted is a changed page.
  expect_equal(suite_reach_on_tree(suite_tree, "server.R",
                                   before = suite_earlier("server.R", "reportServer(\"report\")",
                                                          "reportServer(\"report\", 1)"))$suites,
               "report")
  # Only the report tour reads the Home page: it is the page's test, and
  # runs whole.
  home <- suite_reach_on_tree(suite_tree, "server.R", before = suite_earlier("server.R", "welcome", "hello"))
  expect_equal(home$suites, "reports-smoke")
  expect_equal(home$reports, "all")
  expect_equal(home$why[[1]], "server.R: reports-smoke (no suite of its own reads it)")
  # No suite reads the footer, and none the frame the pages sit in: the
  # runner's reports smoke run is all there is for them.
  footer <- suite_reach_on_tree(suite_tree, "server.R",
                                before = suite_earlier("server.R", "a footer no suite reads", "an earlier footer"))
  frame <- suite_reach_on_tree(suite_tree, "ui.R", before = suite_earlier("ui.R", "\"App\"", "\"An app\""))
  expect_equal(c(footer$suites, frame$suites), character())
  expect_equal(c(footer$why[[1]], frame$why[[1]]),
               c("server.R: no suite drives what it reaches", "ui.R: no suite drives what it reaches"))
})

test_that("past a few suites, the suites that visit many pages stand in for the pages they visit", {
  testthat::local_edition(3)
  helpers <- "R/modules/ui-helpers.R"
  frame <- suite_earlier(helpers, "tagList(...)", "tags$main(...)")
  # Every page with a suite is drawn in page_frame(): four suites, where two
  # are few. The report tour opens Report, Seats and Grades, and is run
  # whole in place of their suites; every-page opens no page the tour does
  # not, and is left out. Neither opens Rooms, whose suite still runs.
  wide <- suite_reach_on_tree(suite_tree, helpers, before = frame)
  expect_equal(wide$suites, c("reports-smoke", "rooms"))
  expect_equal(wide$reports, "all")
  expect_snapshot(writeLines(wide$why))
  # A page the diff itself changed is not counted among the few, and its
  # suite runs whatever stands in for the others.
  beside <- c(helpers, "R/modules/seat-rows.R")
  both <- suite_reach_on_tree(suite_tree, beside, before = frame)
  expect_equal(both$suites, c("reports-smoke", "rooms", "seats"))
  expect_equal(both$reports, "all")
  # Where three more suites are few, each runs by name and the tour is the
  # smoke run it always was.
  few <- suite_reach_on_tree(suite_tree, beside, before = frame, wide = 3L)
  expect_equal(few$suites, c("grades", "report", "rooms", "seats"))
  expect_equal(few$reports, "smoke")
})

test_that("a suite that visits many pages is selected only when it is allowed that many", {
  # every-page.test.mjs reads three pages and the report tour four: a change
  # to any of them would run both.
  expect_equal(suite_reach_on_tree(suite_tree, "R/modules/report.R", tour_pages = 2L)$suites, "report")
  expect_equal(suite_reach_on_tree(suite_tree, "R/modules/report.R", tour_pages = 3L)$suites,
               c("every-page", "report"))
})

test_that("on this checkout a helper's change reaches a suite of the page that shows it", {
  # The one run of the script itself, as the runner calls it.
  said <- suite_said(suite_example_helper$file, suite_example_helper$fn)
  expect_match(said[[1]], "^SUITES ")
  selected <- strsplit(sub("^SUITES ", "", said[[1]]), " ", fixed = TRUE)[[1]]
  expect_true(suite_example_helper$suite %in% selected)
  expect_lt(length(selected), 13L)
  expect_true(all(file.exists(file.path(cedar_base_dir, "tests", "e2e", paste0(selected, ".test.mjs")))))
  expect_equal(said[[2]], "REPORTS smoke")
})
