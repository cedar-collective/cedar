# scripts/test-reach.R: which R test files a change can reach, so that
# `./run-tests.sh --changed` runs those and not every test file. The tree and
# what it stands for are in helper-test-reach.R.

test_that("a cone reaches its own tests, its callers' and the fixtures built from them", {
  testthat::local_edition(3)
  # pass_rate() is tested directly, called by build_report(), named as a
  # string in REPORT_PARTS, and behind the fixture report_rows. reportServer()
  # calls build_report(), and no test sources that module. seat_page() only
  # has an argument named pass_rate; count_rows() is another branch's.
  # server.R calls pass_rate_note(), and test-wiring.R reads server.R's text
  # and quotes a source() call: it sources nothing, and the text it reads has
  # not changed.
  cone <- reach_on_tree(reach_tree, "R/cones/pass-rate.R")
  expect_false(cone$full)
  expect_equal(cone$tests, c("fixture", "layers", "pass-rate", "report", "report-parts"))
  expect_snapshot(writeLines(cone$why))
})

test_that("a name a function binds itself, and a name in a comment, do not carry reach", {
  # seats.R holds a variable named build_report and report.R's comment names
  # seat_page: neither is a use. Without the rule nearly every function
  # reaches every other through `rows`, `data` and `out`.
  expect_equal(reach_on_tree(reach_tree, "R/features/report.R")$tests,
               c("fixture", "layers", "report", "report-parts"))
  # seats_module() sources the module that calls seat_page().
  expect_equal(reach_on_tree(reach_tree, "R/features/seats.R")$tests,
               c("layers", "seats", "seats-module"))
})

test_that("a function taken out still reaches the tests that call it", {
  after <- reach_tree
  after[["R/cones/pass-rate.R"]] <- "pass_rate_note <- function() \"share of A and B\""
  expect_equal(reach_on_tree(after, "R/cones/pass-rate.R")$tests, "layers")
  expect_equal(reach_on_tree(after, "R/cones/pass-rate.R",
                             before = reach_tree["R/cones/pass-rate.R"])$tests,
               c("fixture", "layers", "pass-rate", "report", "report-parts"))
})

test_that("a page is reached by its file name, and by name when every test has it loaded", {
  # No test reads report.R the module; a helper sources seats.R; server.R is
  # read as text; shared-ui.R is sourced by the set-up, so its functions are
  # every test's; the style sheet is read by seat_notes(), which one test calls.
  expect_equal(reach_on_tree(reach_tree, "R/modules/report.R")$tests, "layers")
  expect_equal(reach_on_tree(reach_tree, "R/modules/seats.R")$tests, c("layers", "seats-module"))
  expect_equal(reach_on_tree(reach_tree, "server.R")$tests, c("layers", "wiring"))
  expect_equal(reach_on_tree(reach_tree, "R/modules/shared-ui.R")$tests, c("cards", "layers"))
  expect_equal(reach_on_tree(reach_tree, "www/site.css")$tests, c("layers", "seats"))
  # The loader reads the notes into PAGE_NOTES with assign(); page_note()
  # reads that as a default argument, and one test calls it. The loader reads the terms the same
  # way, and neither its own test nor the terms' is reached by the notes.
  # Any other file under docs/ reaches none.
  expect_equal(reach_on_tree(reach_tree, "docs/_data/notes.yml")$tests, c("layers", "notes"))
  expect_equal(reach_on_tree(reach_tree, "docs/users/report.md")$tests, "layers")
})

test_that("a test file and a snapshot reach that test, and documentation reaches none", {
  testthat::local_edition(3)
  several <- reach_on_tree(reach_tree, c("tests/testthat/test-counts.R", "tests/testthat/_snaps/report.md",
                                         "docs/users/report.md", "README.md", "tests/e2e/report.test.mjs"))
  expect_equal(several$tests, c("counts", "layers", "report"))
  expect_snapshot(writeLines(several$why))
})

test_that("shared code, a deleted file and an unread listing each run the whole suite", {
  testthat::local_edition(3)
  shared <- reach_on_tree(reach_tree, c("R/features/report.R", "R/branches/counts.R", "R/lists/grades.R"))
  fixture <- reach_on_tree(reach_tree, "tests/testthat/fixtures/scenario_tables.R")
  deleted <- reach_on_tree(reach_tree, "R/features/seats.R", gone = "R/features/seats.R")
  # A test file that lists files and is on neither of the script's lists:
  # nobody has said whether it reads the source tree.
  unread <- reach_tree
  unread[["tests/testthat/test-scan.R"]] <- "test_that(\"a scan\", expect_gt(length(list.files(\"../../R\")), 0))"
  unread <- reach_on_tree(unread, "R/features/report.R")
  expect_true(all(c(shared$full, fixture$full, deleted$full, unread$full)))
  expect_snapshot(writeLines(c(shared$why, fixture$why, deleted$why, unread$why)))
})

test_that("on this checkout a feature's change is focused, and the runner can read the answer", {
  # The one run of the script itself. It fails here, with the reason, when a
  # test file starts listing files and scripts/test-reach.R has not been told
  # what it lists: every --changed run would otherwise run everything.
  said <- reach_said(reach_example_page[c(1, 4)])
  expect_match(said[[1]], "^FOCUSED ")
  focused <- strsplit(sub("^FOCUSED ", "", said[[1]]), " ", fixed = TRUE)[[1]]
  expect_true(all(c("architecture", "college-page", "definitions") %in% focused))
  expect_lt(length(focused), 30L)
  expect_true(all(file.exists(file.path(cedar_base_dir, "tests", "testthat", paste0("test-", focused, ".R")))))
  expect_match(said[[length(said)]], "^  [0-9]+ of [0-9]+ test files$")
  expect_equal(reach_said("R/trunk/filter.R"), "FULL R/trunk/filter.R is shared code, read by every test")
})
