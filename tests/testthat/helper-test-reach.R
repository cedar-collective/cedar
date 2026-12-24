# What the tests in test-test-reach.R and test-suite-reach.R share: a small
# checkout, written to a temporary directory, and scripts/test-reach.R (which
# R test files a change reaches) or scripts/suite-reach.R (which browser
# suites) asked about changes to it.

# Path -> lines. Like the repository in the ways the script reads: a list, a
# loader that reads two data files, each into a global it assigns by name, a branch, a
# cone and two features, one calling the other; a module, and one
# the tests' set-up loads for every test; a fixture built by calling a
# feature; a helper that sources a module; a test file that reads the source
# tree through a helper the script knows does (helper-architecture.R) and one
# that lists files of its own making (test-cache.R), as the script's two lists
# name them.
reach_tree <- list(
  "R/lists/grades.R" = "PASSING <- c(\"A\", \"B\")",
  "R/trunk/load.R" = c(
    "load_all <- function(base) {",
    "  assign(\"PAGE_NOTES\", readLines(file.path(base, \"docs\", \"_data\", \"notes.yml\")), envir = .GlobalEnv)",
    "  assign(\"PAGE_TERMS\", readLines(file.path(base, \"docs\", \"_data\", \"terms.yml\")), envir = .GlobalEnv)",
    "}",
    "page_note <- function(id, notes = PAGE_NOTES) notes[[id]]",
    "page_term <- function(id) PAGE_TERMS[[id]]"),
  "R/branches/counts.R" = "count_rows <- function(rows) nrow(rows)",
  "R/cones/pass-rate.R" = c(
    "pass_rate <- function(rows) mean(rows$grade %in% PASSING)",
    "pass_rate_note <- function() \"share of A and B\""),
  "R/features/report.R" = c(
    "# pass_rate() is named here in a comment only, and seat_page is too.",
    "build_report <- function(rows) list(rate = pass_rate(rows), n = count_rows(rows))",
    "REPORT_PARTS <- c(rate = \"pass_rate\")"),
  "R/features/seats.R" = c(
    "# A variable of its own named build_report: a name it binds, not the function.",
    "seat_page <- function(rows, pass_rate = NULL) {",
    "  build_report <- nrow(rows)",
    "  build_report + length(pass_rate)",
    "}",
    "seat_notes <- function() readLines(\"www/site.css\")"),
  "R/modules/report.R" = "reportServer <- function(id) build_report(id)",
  "R/modules/seats.R" = "seatsServer <- function(id) seat_page(id)",
  "R/modules/shared-ui.R" = "stat_card <- function(value) paste(\"card\", value)",
  "www/site.css" = "body { margin: 0 }",
  "docs/_data/notes.yml" = "report: what a report shows",
  "docs/_data/terms.yml" = "seat: a place in a section",
  "server.R" = "server <- function(input, output, session) reportServer(pass_rate_note())",
  "tests/testthat/setup.R" = c(
    "source(\"fixtures/scenario_tables.R\")",
    "for (.extra in c(\"R/modules/shared-ui.R\")) source(file.path(\"../..\", .extra))"),
  "tests/testthat/fixtures/scenario_tables.R" = "report_rows <- build_report(data.frame(grade = \"A\"))",
  "tests/testthat/helper-seats.R" = c(
    "seats_module <- function(env) {",
    "  sys.source(file.path(\"../..\", \"R\", \"modules\", \"seats.R\"), envir = env)",
    "  env",
    "}"),
  "tests/testthat/helper-architecture.R" = "source_files <- function(dir) list.files(dir)",
  "tests/testthat/test-pass-rate.R" = "test_that(\"a rate\", expect_equal(pass_rate(data.frame(grade = \"A\")), 1))",
  "tests/testthat/test-report.R" = "test_that(\"a report\", expect_named(build_report(data.frame(grade = \"A\"))))",
  "tests/testthat/test-report-parts.R" = "test_that(\"the parts\", expect_length(REPORT_PARTS, 1))",
  "tests/testthat/test-fixture.R" = "test_that(\"the fixture\", expect_equal(report_rows$n, 1))",
  "tests/testthat/test-seats.R" = c(
    "test_that(\"seats\", expect_equal(seat_page(data.frame(x = 1)), 1))",
    "test_that(\"notes\", expect_length(seat_notes(), 1))"),
  "tests/testthat/test-seats-module.R" = "test_that(\"the module\", expect_true(is.environment(seats_module(new.env()))))",
  "tests/testthat/test-cards.R" = "test_that(\"a card\", expect_match(stat_card(1), \"card\"))",
  "tests/testthat/test-wiring.R" = c(
    "test_that(\"the page is wired\", expect_true(any(grepl(\"report\", readLines(\"../../server.R\")))))",
    "test_that(\"the app is started from its file\", expect_match(\"source('server.R')\", \"source(\", fixed = TRUE))"),
  "tests/testthat/test-notes.R" = "test_that(\"a note\", expect_type(page_note(1), \"character\"))",
  "tests/testthat/test-terms.R" = "test_that(\"a term\", expect_type(page_term(1), \"character\"))",
  "tests/testthat/test-loader.R" = "test_that(\"the loader runs\", expect_no_error(load_all(\"../..\")))",
  "tests/testthat/test-counts.R" = "test_that(\"rows\", expect_equal(count_rows(data.frame(x = 1)), 1))",
  "tests/testthat/test-layers.R" = "test_that(\"layers\", expect_gt(length(source_files(\"../../R\")), 0))",
  "tests/testthat/test-cache.R" = "test_that(\"a cache\", expect_length(list.files(tempdir(), \"nothing-here\"), 0))"
)

# One page's change, as a diff lists it, for the tests of the runner and of
# the script on this checkout: a feature, a feature new since main, its
# module, its guide and its snapshot. It is here and not in those tests
# because the script reads a test file that names a source file as one that
# reads it: with these names in test-ci.R, every change to the College page
# would run the runner's tests.
reach_example_page <- c("R/features/college-page.R", "R/features/gone-since.R", "R/modules/college.R",
                        "docs/users/college.md", "tests/testthat/_snaps/college-page.md")

# test_reach() on `tree` written to a temporary directory: which test files
# the `changed` paths reach. `before` holds the earlier text of changed files
# (path -> lines), and `gone` names paths to leave out of the tree, as a
# deleted file is.
reach_on_tree <- function(tree, changed, before = NULL, gone = character()) {
  root <- reach_write_tree(tree[setdiff(names(tree), gone)], withr::local_tempdir())
  base_dir <- if (!is.null(before)) reach_write_tree(before, withr::local_tempdir())
  script <- new.env()
  sys.source(file.path(cedar_base_dir, "scripts", "test-reach.R"), envir = script)
  script$test_reach(root, changed, base_dir)
}

# `files` (path -> lines) written under `root`.
reach_write_tree <- function(files, root) {
  for (path in names(files)) {
    dir.create(dirname(file.path(root, path)), recursive = TRUE, showWarnings = FALSE)
    writeLines(files[[path]], file.path(root, path))
  }
  root
}

# scripts/test-reach.R as the runner calls it, on this checkout: what it prints.
reach_said <- function(changed) {
  withr::local_dir(cedar_base_dir)
  system2(file.path(R.home("bin"), "Rscript"), c("--vanilla", "scripts/test-reach.R", shQuote(changed)),
          stdout = TRUE, stderr = TRUE)
}

# A small app, for scripts/suite-reach.R. Five pages of the navigation bar:
# Report (a module, with a helper of its own, and a note that is a second
# module file with no server, mounted inside it), Seats (a module whose table
# is a second module file, mounted inside it, and whose notes are a third,
# mounted under an id built as the page is drawn), Rooms (a module), and
# Grades and Home (written into ui.R and server.R, with no module). Three
# helpers: one each for Report and Seats, and one every module's page uses.
# A suite each for Report, Seats, Rooms and Grades; two that visit many
# pages, the report tour (Report, Seats, Grades and Home) and every-page
# (Report, Seats and Grades), neither of which opens Rooms; and the two
# suites the runner asks for by its own rules.
suite_tree <- list(
  "global.R" = "grade_terms <- c(\"Fall\", \"Spring\")",
  "R/cones/grades.R" = "grade_counts <- function(term) nchar(term)",
  "R/modules/ui-helpers.R" = c(
    "# Helpers every page may use.",
    "stat_card <- function(value) tags$div(value)",
    "note_block <- function(text) tags$p(text)",
    "page_frame <- function(...) tagList(...)"),
  "R/modules/report.R" = c(
    "reportUI <- function(id) {",
    "  ns <- NS(id)",
    "  page_frame(stat_card(1), actionButton(ns(\"run\"), \"Run\"), reportNoteUI(ns(\"note\")))",
    "}",
    "report_rate <- function() \"50%\"",
    "reportServer <- function(id) {",
    "  moduleServer(id, function(input, output, session) output$rate <- renderText(report_rate()))",
    "}"),
  "R/modules/report-note.R" = "reportNoteUI <- function(id) tags$p(id = NS(id)(\"text\"), \"how it is counted\")",
  "R/modules/seats.R" = c(
    "seatsUI <- function(id) {",
    "  ns <- NS(id)",
    "  page_frame(note_block(\"seats\"), seatRowsUI(ns(\"rows\")), seatNotesUI(ns(paste0(\"notes_\", 1))))",
    "}",
    "seatsServer <- function(id) moduleServer(id, function(input, output, session) seatRowsServer(\"rows\"))"),
  "R/modules/seat-notes.R" = "seatNotesUI <- function(id) tags$p(id = NS(id)(\"text\"), \"a note\")",
  "R/modules/rooms.R" = c(
    "roomsUI <- function(id) page_frame(tableOutput(NS(id)(\"table\")))",
    "roomsServer <- function(id) moduleServer(id, function(input, output, session) NULL)"),
  "R/modules/seat-rows.R" = c(
    "seatRowsUI <- function(id) tableOutput(NS(id)(\"table\"))",
    "seat_rows <- function() data.frame(seat = 1)",
    "seatRowsServer <- function(id) {",
    "  moduleServer(id, function(input, output, session) output$table <- renderTable(seat_rows()))",
    "}"),
  "ui.R" = c(
    "ui <- page_navbar(",
    "  title = \"App\",",
    "  nav_panel(\"Report\", reportUI(\"report\")),",
    "  nav_panel(\"Seats\", seatsUI(\"seats\")),",
    "  nav_panel(\"Rooms\", roomsUI(\"rooms\")),",
    "  nav_panel(\"Grades\", page_frame(selectInput(\"grade_term\", \"Term\", grade_terms), plotOutput(\"grade_plot\"))),",
    "  nav_panel(\"Home\", textOutput(\"home_note\"))",
    ")"),
  "server.R" = c(
    "server <- function(input, output, session) {",
    "  reportServer(\"report\")",
    "  seatsServer(\"seats\")",
    "  roomsServer(\"rooms\")",
    "  output$home_note <- renderText(\"welcome\")",
    "  grade_rows <- reactive(grade_counts(input$grade_term))",
    "  output$grade_plot <- renderPlot(plot(grade_rows()))",
    "  output$footer <- renderText(\"a footer no suite reads\")",
    "}"),
  "tests/e2e/report.test.mjs" = "await page.click('#report-run'); await page.waitForSelector('#report-note-text');",
  "tests/e2e/seats.test.mjs" = "await page.waitForSelector('#seats-rows-table');",
  "tests/e2e/grades.test.mjs" = "await page.select('#grade_term', 'Fall'); await page.waitForSelector('#grade_plot');",
  "tests/e2e/every-page.test.mjs" = "for (const id of ['#report-run', '#seats-rows-table', '#grade_plot']) await page.waitForSelector(id);",
  "tests/e2e/rooms.test.mjs" = "await page.waitForSelector('#rooms-table');",
  "tests/e2e/reports-smoke.test.mjs" = "for (const id of ['#home_note', '#report-run', '#seats-rows-table', '#grade_plot']) await page.waitForSelector(id);",
  "tests/e2e/demo.test.mjs" = "await page.click('#report-run');",
  "tests/e2e/fresh-start.test.mjs" = "await page.click('#report-run');"
)

# suite_reach() on `tree` written to a temporary directory: which browser
# suites the `changed` paths reach. `before` holds the earlier text of changed
# files (path -> lines). The tree has five pages, so a suite that visits many
# is one that drives more than two of them, and reach is wide past two suites.
suite_reach_on_tree <- function(tree, changed, before = NULL, wide = 2L, tour_pages = 2L) {
  root <- reach_write_tree(tree, withr::local_tempdir())
  base_dir <- if (!is.null(before)) reach_write_tree(before, withr::local_tempdir())
  script <- new.env()
  sys.source(file.path(cedar_base_dir, "scripts", "test-reach.R"), envir = script)
  sys.source(file.path(cedar_base_dir, "scripts", "suite-reach.R"), envir = script)
  script$suite_reach(root, changed, base_dir, wide = wide, tour_pages = tour_pages)
}

# The earlier text of one file of the small app, as `before`: `was` where
# `now` stands today.
suite_earlier <- function(path, now, was) {
  lines <- suite_tree[[path]]
  stopifnot(sum(grepl(now, lines, fixed = TRUE)) == 1L)
  stats::setNames(list(sub(now, was, lines, fixed = TRUE)), path)
}

# One helper's change on this checkout, for the one run of scripts/suite-reach.R
# itself: the file, the function whose code differs from its earlier text, and
# a suite of the page that shows it. Here and not in the test, for the reason
# reach_example_page gives.
suite_example_helper <- list(file = "R/modules/ui-helpers.R", fn = "cedar_closeness_block",
                             suite = "course-impact-covariates")

# scripts/suite-reach.R as the runner calls it, on this checkout: what it
# prints when `fn` in `file` has changed since its earlier text.
suite_said <- function(file, fn) {
  now <- readLines(file.path(cedar_base_dir, file))
  defined <- grep(paste0("^", fn, " <- function\\("), now)
  stopifnot(length(defined) == 1L)
  earlier <- now
  earlier[[defined]] <- sub("function\\(", "function(earlier = TRUE, ", now[[defined]])
  base_dir <- reach_write_tree(stats::setNames(list(earlier), file), withr::local_tempdir())
  withr::local_dir(cedar_base_dir)
  system2(file.path(R.home("bin"), "Rscript"),
          c("--vanilla", "scripts/suite-reach.R", "--base-dir", shQuote(base_dir), shQuote(file)),
          stdout = TRUE, stderr = TRUE)
}
