# These are workflow/runner input contracts, not institutional-data fixtures.

test_that("PR checks are read-only, secret-free, and independent of deployment", {
  path <- file.path(cedar_base_dir, ".github", "workflows", "pr-checks.yml")
  workflow <- yaml::read_yaml(path)
  text <- paste(readLines(path), collapse = "\n")
  expect_setequal(names(workflow$on), c("pull_request", "workflow_dispatch"))
  expect_equal(workflow$on$pull_request$branches, "main")
  expect_null(workflow$on$pull_request$paths)
  expect_null(workflow$on$pull_request[["paths-ignore"]])
  expect_identical(workflow$permissions, list(contents = "read"))
  expect_false(grepl("secrets\\.|pull_request_target|self-hosted|ssh-action|docker-compose.yml", text))
  expect_setequal(names(workflow$jobs), c("synthetic-checks", "model-source", "deploy-cost"))

  job <- workflow$jobs[["synthetic-checks"]]
  expect_identical(job$name, "Synthetic checks")
  expect_identical(job[["runs-on"]], "ubuntu-24.04")
  expect_lte(job[["timeout-minutes"]], 35)
  checkout <- Filter(function(step) identical(step$uses, "actions/checkout@v4"), job$steps)[[1]]
  expect_identical(checkout$with[["persist-credentials"]], FALSE)
  expect_null(checkout$with$ref) # Test GitHub's proposed merge, not a different checkout.
  build <- Filter(function(step) identical(step$uses, "docker/build-push-action@v6"), job$steps)[[1]]
  expect_identical(build$with$push, FALSE)
  expect_identical(build$with$load, TRUE)
  expect_identical(build$with$tags, job$env$CEDAR_DEV_IMAGE)
  expect_identical(job$env$CEDAR_URL, "http://127.0.0.1:3838/")
})

test_that("PR checks run the full standard gate against an isolated synthetic app", {
  workflow <- yaml::read_yaml(file.path(cedar_base_dir, ".github", "workflows", "pr-checks.yml"))
  steps <- workflow$jobs[["synthetic-checks"]]$steps
  commands <- vapply(steps, function(step) step$run %||% "", character(1))
  start <- grep("up -d --no-build", commands, fixed = TRUE)
  gate <- grep("./run-tests.sh --test-image cedar:pr-test --e2e demo", commands, fixed = TRUE)
  expect_length(start, 1)
  expect_length(gate, 1)
  expect_lt(start, gate)
  expect_true(all(grepl("--env-file /dev/null -p cedar-demo -f compose.dev.yml",
                       commands[grepl("docker compose", commands)], fixed = TRUE)))
  expect_false(any(grepl("testthat::|node tests/e2e/.*test.mjs", commands)))
  cleanup <- grep(" down$", commands)
  expect_length(cleanup, 1)
  expect_identical(steps[[cleanup]][["if"]], "always()")
  expect_lt(gate, cleanup)
  upload <- Filter(function(step) identical(step$uses, "actions/upload-artifact@v4"), steps)[[1]]
  expect_identical(upload[["if"]], "always()")
  expect_equal(upload$with[["retention-days"]], 7)
})

# ISSUES M77: an edit to a file the projection model is hashed from makes the
# next deploy rebuild both bundles, and nothing said so before the merge. Three
# places now do, from one reading of the list: this script, the runner's
# change analysis, and a pull-request check that carries the answer in its name.
test_that("a shell reads the projection model-source list the deploy hashes", {
  script <- file.path(cedar_base_dir, "scripts", "projection-model-source.sh")
  expect_identical(system2("bash", shQuote(script), stdout = TRUE),
                   enrollment_projection_model_source_files())

  touched <- function(paths) {
    system2("bash", c(shQuote(script), "--touched"), input = paths, stdout = TRUE)
  }
  expect_identical(
    touched(c("R/trunk/utils.R", "R/trunk/display-format.R", "docs/developers/testing.md",
              "scripts/build-enrollment-projections.R")),
    c("R/trunk/utils.R", "scripts/build-enrollment-projections.R"))
  # A path that only begins or ends like a listed one is not on the list.
  expect_length(touched(c("R/trunk/display-format.R", "ISSUES.md", "tests/R/trunk/utils.R",
                          "R/trunk/utils.R.orig")), 0)
  expect_equal(system2("bash", c(shQuote(script), "--nope"), stdout = FALSE, stderr = FALSE), 2)
})

test_that("the change analysis says when a diff touches projection model source", {
  testthat::local_edition(3)
  # The real runner; git answers with diffs of our choosing, and the stages it
  # then selects are stand-ins. HEAD left origin/main at 1111111 and the local
  # main at 0000000, and which of the two is the later is the case's to say.
  bin <- withr::local_tempdir()
  stub <- c("#!/bin/bash",
            'case "${0##*/} $*" in',
            '  "git merge-base HEAD origin/main") echo 1111111 ;;',
            '  "git merge-base HEAD main") echo 0000000 ;;',
            '  "git rev-parse HEAD") echo "$CEDAR_FAKE_HEAD" ;;',
            '  "git diff --name-only HEAD") printf "%s\\n" $CEDAR_FAKE_IN_HAND ;;',
            '  "git merge-base --is-ancestor 1111111 0000000") [ "$CEDAR_FAKE_LATER" = main ] || exit 1 ;;',
            '  "git diff --name-only 1111111 HEAD") printf "%s\\n" $CEDAR_FAKE_SINCE_ORIGIN ;;',
            '  "git diff --name-only 0000000 HEAD") printf "%s\\n" $CEDAR_FAKE_SINCE_MAIN ;;',
            # scripts/test-reach.R, which has its own tests: both files are trunk.
            '  "Rscript --vanilla scripts/test-reach.R "*) echo "FULL R/trunk/display-format.R is shared code, read by every test" ;;',
            "esac",
            "exit 0")
  for (command in c("git", "node", "Rscript", "docker", "curl", "sleep")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                      CEDAR_MIN_FREE_GB = "0"))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  analysis <- function(since_origin, since_main = since_origin, later = "origin", head = "2222222",
                       in_hand = character(0)) {
    withr::local_envvar(c(CEDAR_FAKE_SINCE_ORIGIN = paste(since_origin, collapse = " "),
                          CEDAR_FAKE_SINCE_MAIN = paste(since_main, collapse = " "),
                          CEDAR_FAKE_LATER = later, CEDAR_FAKE_HEAD = head,
                          CEDAR_FAKE_IN_HAND = paste(in_hand, collapse = " ")))
    said <- system2("bash", c(shQuote(runner), "--changed"), stdout = TRUE, stderr = FALSE)
    expect_null(attr(said, "status"))
    from <- match("change analysis:", said)
    said[from:(from + match("", said[-seq_len(from)]) - 1L)]
  }
  helper <- "R/trunk/display-format.R"
  with_model_source <- c(helper, "R/trunk/utils.R")

  expect_snapshot(writeLines(c(
    "== A helper beside the model's files, and one of the model's files",
    analysis(with_model_source),
    "", "== The helper alone",
    analysis(helper)
  )))

  # ISSUES M78. A local main left weeks behind holds everyone's work since in
  # its diff, the model's files among it: the branch is compared with where it
  # left origin/main. And a local main that is the later of the two is the one
  # compared with.
  expect_identical(analysis(helper, since_main = with_model_source), analysis(helper))
  expect_identical(analysis(with_model_source, since_main = helper, later = "main"), analysis(helper))
  # ISSUES M110. On main itself the local main is HEAD and has no diff with
  # it: with nothing in hand, the day's commits are the diff with origin/main,
  # not no change at all. With an issue in hand, the issue is what is read:
  # the day's earlier commits, a model file among them, are not.
  expect_identical(analysis(with_model_source, since_main = character(0), later = "main", head = "0000000"),
                   analysis(with_model_source))
  expect_identical(analysis(with_model_source, since_main = helper, later = "main", head = "0000000",
                            in_hand = helper),
                   analysis(helper, in_hand = helper))
})

test_that("the pull-request checks name a merge that will rebuild the projection bundles", {
  testthat::local_edition(3)
  workflow <- yaml::read_yaml(file.path(cedar_base_dir, ".github", "workflows", "pr-checks.yml"))
  detect <- workflow$jobs[["model-source"]]
  cost <- workflow$jobs[["deploy-cost"]]

  # The diff read is the proposed merge against main: the merge commit and its
  # first parent, which a checkout of depth 2 holds.
  checkout <- detect$steps[[1]]
  expect_identical(checkout$uses, "actions/checkout@v4")
  expect_identical(checkout$with[["persist-credentials"]], FALSE)
  expect_null(checkout$with$ref)
  expect_equal(checkout$with[["fetch-depth"]], 2)
  commands <- vapply(detect$steps, function(step) step$run %||% "", character(1))
  expect_length(grep("git diff --name-only HEAD^1 HEAD | bash scripts/projection-model-source.sh --touched",
                     commands, fixed = TRUE), 1)
  expect_identical(detect$outputs$touched, "${{ steps.diff.outputs.touched }}")

  # The answer is the second job's name, where the list of checks shows it,
  # and it is a name either way: the job itself never fails a pull request.
  expect_identical(cost$needs, "model-source")
  expect_false(any(grepl("exit [1-9]", vapply(cost$steps, function(step) step$run %||% "", character(1)))))
  expect_snapshot(writeLines(cost$name))
})

# The whole R suite ran for every R edit: five and a half minutes to check a
# change two or three test files can see. --changed now asks
# scripts/test-reach.R which test files the diff reaches and runs those; shared
# code, and a question with no answer, still run them all.
#
# A change to a page selected the reports smoke run alone, and the page's own
# browser suites ran when someone remembered them (ISSUES M88). --changed asks
# scripts/suite-reach.R which suites the changed pages reach and runs those; for
# a helper most pages use it names the suites that stand in, the report tour
# run whole among them, and a question with no answer runs the report tour.
test_that("a page change runs the R tests and the browser suites it reaches, and anything else runs them all", {
  testthat::local_edition(3)
  # The real runner on stand-in commands. git answers with a diff of our
  # choosing, each reach script with an answer of our choosing (their own
  # tests are test-test-reach.R and test-suite-reach.R), and the R stage notes
  # which test files it was given.
  bin <- withr::local_tempdir()
  log <- file.path(bin, "calls")
  stub <- c("#!/bin/bash",
            'case "${0##*/} $*" in',
            '  "git merge-base HEAD "*) echo 1111111 ;;',
            '  "git diff --name-only 1111111 HEAD") printf "%s\\n" $CEDAR_FAKE_DIFF ;;',
            '  "git diff --name-only HEAD") printf "%s\\n" $CEDAR_FAKE_IN_HAND ;;',
            '  "git show 1111111:R/features/gone-since.R") exit 1 ;;',
            '  "git show 1111111:"*) echo "earlier <- function() 1" ;;',
            '  "git show HEAD:"*) echo "committed <- function() 1" ;;',
            '  "Rscript --vanilla scripts/test-reach.R --base-dir "*)',
            '    before="$4"; shift 4',
            '    echo "reach asked about: $*" >> "$CEDAR_RUNNER_LOG"',
            '    echo "with the earlier text of: $(cd "$before" && find . -type f | sort | tr "\\n" " ")" >> "$CEDAR_RUNNER_LOG"',
            '    find "$before" -type f | sort | while read -r held; do sed "s/^/  /" "$held"; done >> "$CEDAR_RUNNER_LOG"',
            '    printf "%s\\n" "$CEDAR_FAKE_REACH" ;;',
            '  "Rscript --vanilla scripts/suite-reach.R --base-dir "*)',
            '    before="$4"; shift 4',
            '    echo "suites asked about: $*" >> "$CEDAR_RUNNER_LOG"',
            '    echo "with the earlier text of: $(cd "$before" && find . -type f | sort | tr "\\n" " ")" >> "$CEDAR_RUNNER_LOG"',
            '    printf "%s\\n" "$CEDAR_FAKE_SUITES" ;;',
            '  "node tests/e2e/"*".test.mjs"*) echo "browser stage given: ${*#tests/e2e/}" >> "$CEDAR_RUNNER_LOG" ;;',
            '  "Rscript --vanilla -e "*) echo "R stage given: [$CEDAR_R_TESTS]" >> "$CEDAR_RUNNER_LOG" ;;',
            '  "docker run "*) echo "R stage in the image" >> "$CEDAR_RUNNER_LOG" ;;',
            "esac",
            "exit 0")
  for (command in c("git", "node", "Rscript", "docker", "curl", "sleep")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                      CEDAR_MIN_FREE_GB = "0", CEDAR_RUNNER_LOG = log, CEDAR_URL = NA))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  # The page's paths are a helper's (reach_example_page), and its reason says why.
  page <- reach_example_page
  feature <- page[[1]]
  module <- page[[3]]
  own_suite <- c("SUITES college", "REPORTS smoke", paste0("  ", module, ": college"),
                 "  visits many pages, not selected by reach: page-loading reports-smoke run-buttons")
  changed <- function(diff, reach, args = "--changed", in_hand = character(), suites = own_suite) {
    writeLines(character(), log)
    withr::local_envvar(c(CEDAR_FAKE_DIFF = paste(c(diff, in_hand), collapse = " "),
                          CEDAR_FAKE_IN_HAND = paste(in_hand, collapse = " "),
                          CEDAR_FAKE_REACH = paste(reach, collapse = "\n"),
                          CEDAR_FAKE_SUITES = paste(suites, collapse = "\n")))
    said <- system2("bash", c(shQuote(runner), args), stdout = TRUE, stderr = FALSE)
    expect_null(attr(said, "status"))
    from <- match("change analysis:", said)
    result <- grep("STAGES PASSED", said)
    c(said[from:(from + match("", said[-seq_len(from)]) - 1L)],
      "-- the stages that passed, and the result",
      grep("^PASS  ", said, value = TRUE), said[result:(grep("^  time by stage$", said) - 2L)],
      "-- what was asked of the stand-ins", readLines(log))
  }
  focused <- c("FOCUSED architecture college-page definitions",
               paste0("  ", feature, ": college-page"),
               "  with every focused run: architecture definitions",
               "  3 of 129 test files")

  expect_snapshot(writeLines(c(
    "== A page: its feature, a feature new since main, its module, its guide, its snapshot",
    changed(page, focused),
    "", "== Shared code among the changes",
    changed(c(page, "R/branches/dims.R"), "FULL R/branches/dims.R is shared code, read by every test"),
    "", "== The reach script fails",
    changed(feature, "Error in parse(text = lines) : unexpected symbol"),
    "", "== A helper most pages use: the suites that visit many pages stand in",
    changed(module, focused, suites = c(
      "SUITES college holds page-loading reports-smoke", "REPORTS all", paste0("  ", module, ": college"),
      paste0("  ", module, ": course-pairs dfw-rates drops graduation holds (through college_card)"),
      paste0("  shared code reaches 14 more suites: reports-smoke page-loading stand in for ",
             "course-pairs dfw-rates drops graduation"),
      "  visits many pages, not selected by reach: run-buttons")),
    "", "== The suite script fails",
    changed(module, focused, suites = "Error in parse(text = lines) : unexpected symbol"),
    "", "== The R tests run in an image",
    changed(feature, focused, args = c("--test-image", "cedar:ci", "--changed")),
    "", "== Shared code committed earlier in the day, and a page not committed yet",
    changed("R/branches/dims.R", focused, in_hand = page[c(1, 4)]),
    # The runner asks only about paths that exist, so this one is real; a test
    # that names a file is run when the file changes, and this file seldom does.
    "", "== Only text the app reads, beside a guide nothing reads",
    changed(c("docs/_data/definitions.yml", page[[4]]),
            c("FOCUSED architecture definitions waitlist",
              "  docs/_data/definitions.yml: waitlist",
              "  with every focused run: architecture definitions",
              "  3 of 129 test files"))
  )))
})

# The end-of-day run repeated every suite the day's issues had each run before
# their commits. A pass is kept with the tree it ran on, and --changed leaves
# a selected suite out when it passed today and nothing changed since reaches
# it. A pass is kept only when the app served this checkout from a process
# started after the checkout's last edit.
test_that("a suite that passed today on code it reads the same is not run again", {
  testthat::local_edition(3)
  # The real runner on stand-in commands. git answers with a diff, a tree for
  # the checkout as it stands and what changed since an earlier tree, each of
  # our choosing; the reach script answers which suites that change reaches;
  # docker says the app is the local one, and whether its process is newer
  # than the checkout's last edit.
  bin <- withr::local_tempdir()
  log <- file.path(bin, "calls")
  passes <- file.path(bin, "suite-passes.tsv")
  stub <- c("#!/bin/bash",
            'case "${0##*/} $*" in',
            '  "git merge-base HEAD "*) echo 1111111 ;;',
            '  "git diff --name-only 1111111 HEAD") printf "%s\\n" $CEDAR_FAKE_DIFF ;;',
            '  "git diff --name-only "*" $CEDAR_FAKE_TREE") printf "%s\\n" $CEDAR_FAKE_SINCE ;;',
            '  "git diff --quiet "*) asked="${!#}"; [ "$CEDAR_FAKE_SUITE_EDITED" != "${asked##*/}" ]; exit ;;',
            '  "git show "*) echo "earlier <- function() 1" ;;',
            '  "git write-tree") echo "$CEDAR_FAKE_TREE" ;;',
            '  "Rscript --vanilla scripts/suite-reach.R --every --base-dir "*)',
            '    shift 5',
            '    echo "asked which suites the change since a pass reaches: $*" >> "$CEDAR_RUNNER_LOG"',
            '    printf "%s\\n" "$CEDAR_FAKE_EVERY" ;;',
            '  "Rscript --vanilla scripts/suite-reach.R --base-dir "*) printf "SUITES college\\nREPORTS smoke\\n" ;;',
            '  "Rscript --vanilla scripts/test-reach.R "*) printf "FOCUSED architecture\\n  1 of 129 test files\\n" ;;',
            '  "docker ps --filter publish="*) echo cedar-shiny ;;',
            '  "docker ps -q "*) echo 0123456789ab ;;',
            '  "docker inspect --format "*Mounts*) for p in R www config global.R ui.R server.R; do echo "$PWD/$p"; done ;;',
            '  "docker exec cedar-shiny sh -c "*) [ -z "$CEDAR_FAKE_STALE" ]; exit ;;',
            '  "node tests/e2e/"*".test.mjs"*) echo "browser stage given: ${*#tests/e2e/}" >> "$CEDAR_RUNNER_LOG" ;;',
            "esac",
            "exit 0")
  for (command in c("git", "node", "Rscript", "docker", "curl", "sleep")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                        CEDAR_MIN_FREE_GB = "0", CEDAR_RUNNER_LOG = log, CEDAR_URL = NA,
                        CEDAR_SUITE_PASSES = passes, CEDAR_FAKE_DIFF = reach_example_page[[3]],
                        # The suites nothing has run in a week have a test of their own, below.
                        CEDAR_OVERDUE_SUITES = "0"))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  today <- format(Sys.Date(), "%Y-%m-%d")
  # One --changed run with the checkout at `tree`: what the change analysis
  # says of the browser suites, the suites run, and the passes kept after it.
  run <- function(tree, since = character(), every = "SUITES", stale = "", edited = "") {
    writeLines(character(), log)
    withr::local_envvar(c(CEDAR_FAKE_TREE = tree, CEDAR_FAKE_SINCE = paste(since, collapse = " "),
                          CEDAR_FAKE_EVERY = every, CEDAR_FAKE_STALE = stale, CEDAR_FAKE_SUITE_EDITED = edited))
    said <- system2("bash", c(shQuote(runner), "--changed"), stdout = TRUE, stderr = FALSE)
    expect_null(attr(said, "status"))
    c(grep("^  => (passed today|no browser suite|browser suites:)|^note: these passes|^      (checkout|restarts)",
           said, value = TRUE),
      readLines(log),
      "-- the passes kept", gsub(today, "<today>", readLines(passes), fixed = TRUE))
  }
  writeLines(paste("2000-01-01", "college", "-", "tree-1", sep = "\t"), passes)

  expect_snapshot(writeLines(c(
    "== The first run of the day: a pass of another day counts for nothing",
    run("tree-1"),
    "", "== Again on the same code",
    run("tree-1"),
    "", "== Another page changed since, and a guide: neither suite reads either",
    run("tree-2", since = c("R/modules/drops.R", "docs/users/college.md"), every = "SUITES drops page-loading"),
    "", "== The page changed since: its suite runs, and the smoke run is left out",
    run("tree-3", since = reach_example_page[[3]], every = "SUITES college degree-explorer"),
    "", "== A style sheet changed since: reach is not read for it, and both run",
    run("tree-4", since = "www/cedar-custom.css"),
    "", "== The suite's own file changed since",
    run("tree-5", since = "tests/e2e/college.test.mjs", edited = "college.test.mjs"),
    "", "== The app was started before the checkout's last edit: the suites run, and no pass is kept",
    run("tree-6", since = "www/cedar-custom.css", stale = "yes")
  )))
})

# Reach selects the suites of what changed, so the suite of a page nobody
# touches would never run. At the end-of-day run the suites with no pass in
# seven days join the selection, the longest-waiting first, a few a run.
test_that("the end-of-day run adds the suites nothing has run in a week", {
  testthat::local_edition(3)
  # The real runner on stand-in commands, as in the test above: the day
  # changed one feature, which selects no browser suite, and the app is the
  # local one, restarted since the last edit, so the passes of a run are kept.
  bin <- withr::local_tempdir()
  log <- file.path(bin, "calls")
  passes <- file.path(bin, "suite-passes.tsv")
  stub <- c("#!/bin/bash",
            'case "${0##*/} $*" in',
            '  "git merge-base HEAD "*) echo 1111111 ;;',
            '  "git diff --name-only 1111111 HEAD") printf "%s\\n" $CEDAR_FAKE_DIFF ;;',
            '  "git diff --name-only HEAD") printf "%s\\n" $CEDAR_FAKE_IN_HAND ;;',
            '  "git show "*) echo "earlier <- function() 1" ;;',
            '  "git write-tree") echo tree-1 ;;',
            '  "Rscript --vanilla scripts/test-reach.R "*) printf "FOCUSED architecture\\n  1 of 129 test files\\n" ;;',
            '  "docker ps --filter publish="*) echo cedar-shiny ;;',
            '  "docker ps -q "*) echo 0123456789ab ;;',
            '  "docker inspect --format "*Mounts*) for p in R www config global.R ui.R server.R; do echo "$PWD/$p"; done ;;',
            '  "node tests/e2e/"*".test.mjs"*) echo "browser stage given: ${*#tests/e2e/}" >> "$CEDAR_RUNNER_LOG" ;;',
            "esac",
            "exit 0")
  for (command in c("git", "node", "Rscript", "docker", "curl", "sleep")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                        CEDAR_MIN_FREE_GB = "0", CEDAR_RUNNER_LOG = log, CEDAR_URL = NA,
                        CEDAR_SUITE_PASSES = passes, CEDAR_FAKE_DIFF = reach_example_page[[1]],
                        CEDAR_OVERDUE_SUITES = NA))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  run <- function(overdue = NA, in_hand = "") {
    writeLines(character(), log)
    withr::local_envvar(c(CEDAR_OVERDUE_SUITES = overdue, CEDAR_FAKE_IN_HAND = in_hand))
    said <- system2("bash", c(shQuote(runner), "--changed"), stdout = TRUE, stderr = FALSE)
    expect_null(attr(said, "status"))
    c(grep("^  => not passed in seven days|^     [0-9]+ more are waiting", said, value = TRUE), readLines(log))
  }
  # Every suite passed yesterday, the report tour its smoke run only, but:
  # Holds never has; Nav last passed nine days ago and DFW Rates eight; College
  # seven days ago, which is not yet more than a week.
  listed <- grep("^suites=\\(", readLines(runner), value = TRUE)
  suites <- setdiff(strsplit(gsub("^suites=\\(|\\)$", "", listed), " ", fixed = TRUE)[[1]], c("demo", "fresh-start"))
  expect_gt(length(suites), 25L)
  ago <- function(days) format(Sys.Date() - days, "%Y-%m-%d")
  last <- stats::setNames(rep(ago(1), length(suites)), suites)
  last[c("nav", "dfw-rates", "college")] <- c(ago(9), ago(8), ago(7))
  last <- last[names(last) != "holds"]
  writeLines(paste(last, names(last), ifelse(names(last) == "reports-smoke", "smoke", "-"), "tree-0", sep = "\t"),
             passes)

  expect_snapshot(writeLines(c(
    "== With an issue in hand: the check is the issue's", run(in_hand = reach_example_page[[1]]),
    "", "== Turned off", run(overdue = "0"),
    "", "== Two a run: the two that have never passed (the report tour, whole), in the runner's order", run(overdue = "2"),
    "", "== The next run: the two that are left, the longer-waiting first", run(),
    "", "== After that, none", run()
  )))
})

# Nothing said what a run cost, so nobody saw the suite grow. Each run prints
# the time every stage took and adds it to a file on the machine, which
# --times reads. The R stage adds a row a test file to the same file; it is a
# stand-in here, so its rows are written by hand.
test_that("a run says what each stage took, keeps it, and --times reads it back", {
  testthat::local_edition(3)
  bin <- withr::local_tempdir()
  times <- file.path(bin, "times.tsv")
  # The stand-in R stage does with its time what the real one does: a row a
  # test file, written as it ends, under the run the runner names for it.
  stub <- c("#!/bin/bash",
            'if [ "${0##*/}" = node ] && [ -n "$CEDAR_RUNNER_FAIL" ] && [[ "$*" = *"$CEDAR_RUNNER_FAIL"* ]]; then exit 1; fi',
            'if [ "${0##*/}" = Rscript ]; then',
            '  printf "%s\\ttest-file\\t%s\\tpass\\n" "$CEDAR_RUN_STAMP" "test-quick.R\t0.4" "$CEDAR_RUN_STAMP" "test-slow.R\t61.0" \\',
            '    "$CEDAR_RUN_STAMP" "test-middling.R\t7.5" >> "$CEDAR_RUN_TIMES"',
            'fi',
            "exit 0")
  for (command in c("node", "Rscript", "docker", "curl", "sleep")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                      CEDAR_MIN_FREE_GB = "0", CEDAR_RUNNER_FAIL = "", CEDAR_URL = NA,
                      CEDAR_RUN_TIMES = times))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  # Times, dates and the commit are this run's; everything else is the runner's.
  steady <- function(said) {
    said <- said[!startsWith(said, "locale: ")]
    said <- gsub("[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}", "<when>          ", said)
    said <- gsub("[0-9]+:[0-9]{2}", "m:ss", said)
    said <- sub("^(  <when> +)[^ ]+ +", "\\1<commit>  ", said)
    sub(times, "<the history>", said, fixed = TRUE)
  }
  run <- function(args, fail = "") {
    withr::local_envvar(c(CEDAR_RUNNER_FAIL = fail))
    suppressWarnings(system2("bash", c(shQuote(runner), args), stdout = TRUE, stderr = FALSE))
  }
  after_result <- function(said) steady(said[seq(grep("^  time by stage$", said), length(said))])

  expect_equal(steady(run("--times")), "no run has been timed yet (<the history>)")
  passed <- run(c("--e2e", "nav"))
  failed <- run(c("--e2e", "nav"), fail = "nav.test.mjs")
  kept <- utils::read.delim(times, header = FALSE, quote = "", stringsAsFactors = FALSE,
                            col.names = c("run", "at", "commit", "what", "kind", "name", "seconds", "result"))
  expect_equal(unique(kept$what), "--e2e nav")
  expect_equal(kept$kind[kept$name == "all"], c("run", "run"))
  expect_equal(kept$result[kept$name == "all"], c("pass", "fail"))
  expect_equal(kept$result[kept$name == "e2e: nav"], c("pass", "fail"))
  expect_equal(kept$result[kept$name == "R test suite"], c("pass", "pass"))
  expect_equal(as.vector(table(kept$run)), c(11L, 11L))
  expect_equal(sum(kept$kind == "test-file"), 6L)
  expect_true(all(kept$seconds >= 0))

  expect_snapshot(writeLines(c(
    "== After a run that passed", after_result(passed),
    "", "== After a run whose browser suite failed", after_result(failed),
    "", "== --times", steady(run("--times")))))
})

test_that("the Docker R option preserves the standard runner and rejects malformed arguments", {
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  expect_equal(system2("bash", c("-n", shQuote(runner))), 0)
  text <- paste(readLines(runner), collapse = "\n")
  expect_equal(sum(gregexpr("testthat::test_dir", text, fixed = TRUE)[[1]] > 0), 1)
  expect_match(text, '--vanilla -e "$R_TEST_CODE"', fixed = TRUE)
  expect_match(text, '--entrypoint Rscript "$TEST_IMAGE"', fixed = TRUE)
  help <- system2("bash", c(shQuote(runner), "--help"), stdout = TRUE)
  expect_true(any(grepl("--test-image", help, fixed = TRUE)))
  for (args in list("--test-image", c("--test-image", "--e2e"), c("demo", "nav"))) {
    status <- system2("bash", c(shQuote(runner), args), stdout = FALSE, stderr = FALSE)
    expect_equal(status, 2)
  }
})

test_that("browser selection is narrow by default and failures are never retried", {
  # Executable doubles exercise the real runner's dispatch and exit status.
  # No R subprocess suite, Docker daemon, sleep, or browser is needed here.
  bin <- withr::local_tempdir()
  log <- file.path(bin, "calls")
  stub <- c("#!/bin/bash",
            'printf "%s %s\\n" "${0##*/}" "$*" >> "$CEDAR_RUNNER_LOG"',
            'if [ "${0##*/}" = node ] && [ -n "$CEDAR_RUNNER_FAIL" ] && [[ "$*" = *"$CEDAR_RUNNER_FAIL"* ]]; then exit 1; fi',
            "exit 0")
  for (command in c("node", "Rscript", "docker", "curl", "sleep")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  # CEDAR_URL = NA here and in the runner tests below: the runner reads it, and a
  # caller's own (a tunnel to production) would change what these runs print.
  # CEDAR_MIN_FREE_GB = 0 likewise: the disk check reads this machine's disk,
  # and has its own test below.
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                      CEDAR_MIN_FREE_GB = "0",
                      CEDAR_RUNNER_LOG = log, CEDAR_RUNNER_FAIL = "", CEDAR_URL = NA))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  run <- function(args, fail = "") {
    writeLines(character(), log)
    withr::local_envvar(c(CEDAR_RUNNER_FAIL = fail))
    status <- system2("bash", c(shQuote(runner), args), stdout = FALSE, stderr = FALSE)
    list(status = status, calls = readLines(log))
  }
  browser_calls <- function(result) grep("^node .*test.mjs", result$calls, value = TRUE)

  smoke <- run("--e2e")
  expect_equal(smoke$status, 0)
  expect_equal(browser_calls(smoke), "node tests/e2e/reports-smoke.test.mjs smoke")
  expect_equal(browser_calls(run(c("--all", "smoke"))), browser_calls(smoke))
  expect_equal(browser_calls(run(c("--e2e", "headcount"))),
               "node tests/e2e/reports-smoke.test.mjs headcount")
  expect_equal(browser_calls(run(c("--e2e", "reports"))),
               "node tests/e2e/reports-smoke.test.mjs all")
  release <- run("--all")
  expect_equal(release$status, 0)
  expect_true("node tests/e2e/reports-smoke.test.mjs all" %in% browser_calls(release))
  expect_true("node tests/e2e/credit-timeline.test.mjs" %in% browser_calls(release))
  expect_false(any(grepl("demo.test.mjs", browser_calls(release), fixed = TRUE)))

  failed <- run("--all", fail = "reports-smoke.test.mjs")
  expect_equal(failed$status, 1)
  expect_equal(sum(grepl("reports-smoke.test.mjs", browser_calls(failed), fixed = TRUE)), 1)
  expect_false(any(grepl("nav.test.mjs", browser_calls(failed), fixed = TRUE)))
  for (args in list("nav", c("--e2e", "unknown-suite"))) {
    invalid <- run(args)
    expect_equal(invalid$status, 2)
    expect_length(invalid$calls, 0)
  }
})

test_that("the runner refuses a suite aimed at the wrong data surface", {
  # Both stacks serve 3838, so only the served page says which one is up.
  # Institutional assertions against synthetic records fail in ways that look
  # like broken features, so the runner must catch it before any browser starts.
  bin <- withr::local_tempdir()
  log <- file.path(bin, "calls")
  page <- file.path(bin, "page.html")
  stub <- c("#!/bin/bash",
            'printf "%s %s\\n" "${0##*/}" "$*" >> "$CEDAR_RUNNER_LOG"',
            # -I is the liveness probe; a bodied GET is the identity probe.
            'if [ "${0##*/}" = curl ] && [[ "$*" != *-sfI* ]]; then cat "$CEDAR_FAKE_PAGE"; fi',
            "exit 0")
  for (command in c("node", "Rscript", "docker", "curl", "sleep")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  run <- function(args) {
    writeLines(character(), log)
    status <- system2("bash", c(shQuote(runner), args), stdout = FALSE, stderr = FALSE)
    list(status = status, calls = readLines(log))
  }
  browser_calls <- function(result) grep("^node .*test.mjs", result$calls, value = TRUE)
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                      CEDAR_MIN_FREE_GB = "0",
                        CEDAR_RUNNER_LOG = log, CEDAR_RUNNER_FAIL = "",
                        CEDAR_FAKE_PAGE = page, CEDAR_URL = NA))

  # Pad past the pipe buffer. A short page cannot express the failure this
  # guards: matching by piping into `grep -q` dies of SIGPIPE under pipefail
  # once the body is big enough that the writer is still going when grep exits,
  # so a real 488KB app page reported "unknown" while a two-line stub passed.
  filler <- paste(rep("<span>cedar</span>", 20000), collapse = "")
  write_page <- function(...) writeLines(c(..., filler), page)

  # The synthetic app is up; an institutional suite must not run against it.
  write_page('<link href="cedar-custom.css">',
             '<div id="cedar_demo_banner">Synthetic data</div>')
  mismatch <- run(c("--e2e", "nav"))
  expect_equal(mismatch$status, 1)
  expect_length(browser_calls(mismatch), 0)

  # demo is exactly what that app is for.
  expect_equal(browser_calls(run(c("--e2e", "demo"))), "node tests/e2e/demo.test.mjs")

  # Institutional app up: the pairing reverses.
  write_page('<link href="cedar-custom.css"><div>CEDAR</div>')
  expect_equal(browser_calls(run(c("--e2e", "nav"))), "node tests/e2e/nav.test.mjs")
  expect_equal(browser_calls(run(c("--e2e", "demo"))), character(0))

  # A page without the app's own marker is a not-yet-booted worker, not an
  # institutional app. Guessing "institutional" there made the runner refuse the
  # demo suite while the demo app was starting up.
  write_page("<html>starting</html>")
  expect_equal(browser_calls(run(c("--e2e", "nav"))), "node tests/e2e/nav.test.mjs")
})

test_that("a fresh run restarts the app, waits for its build-ahead and times its first sessions first", {
  # Executable doubles, as above. docker answers the two questions the runner
  # asks of it: which container publishes the app's port, and what its log
  # says. Every other browser run meets a process already in use, which is how
  # a test driver that raced a new one went unseen (ISSUES I85).
  bin <- withr::local_tempdir()
  log <- file.path(bin, "calls")
  app_log <- file.path(bin, "app.log")
  stub <- c("#!/bin/bash",
            'printf "%s %s\\n" "${0##*/}" "$*" >> "$CEDAR_RUNNER_LOG"',
            'if [ "${0##*/}" = docker ] && [ "$1" = ps ]; then echo "$CEDAR_FAKE_CONTAINER"; fi',
            'if [ "${0##*/}" = docker ] && [ "$1" = logs ]; then cat "$CEDAR_FAKE_APP_LOG"; fi',
            "exit 0")
  for (command in c("node", "Rscript", "docker", "curl", "sleep")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                      CEDAR_MIN_FREE_GB = "0",
                        CEDAR_RUNNER_LOG = log, CEDAR_FAKE_APP_LOG = app_log,
                        CEDAR_FAKE_CONTAINER = "cedar-test-app", CEDAR_URL = NA,
                        CEDAR_BUILD_AHEAD_TIMEOUT = "1"))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  run <- function(args) {
    writeLines(character(), log)
    status <- system2("bash", c(shQuote(runner), args), stdout = FALSE, stderr = FALSE)
    list(status = status, calls = readLines(log))
  }
  browser_calls <- function(result) grep("^node .*test.mjs", result$calls, value = TRUE)
  first_sessions <- "node tests/e2e/fresh-start.test.mjs"
  built <- c("[global.R] Downstream built ahead for: no course",
             "[preload] 1 of 5: graduation_dashboard, ABQ: built (15.6s)",
             "2026-11-25T21:55:40Z [preload] 5 of 5: dfw_dashboard, ABQ, EA: built (16.2s)")

  writeLines(built, app_log)
  fresh <- run(c("--e2e", "--fresh"))
  expect_equal(fresh$status, 0)
  expect_equal(browser_calls(fresh), first_sessions)
  expect_true("docker restart cedar-test-app" %in% fresh$calls)
  expect_lt(match("docker restart cedar-test-app", fresh$calls), match(first_sessions, fresh$calls))
  expect_false("node tests/e2e/warmup.mjs" %in% fresh$calls)

  # A suite named with it runs after the first sessions, never before.
  expect_equal(browser_calls(run(c("--e2e", "--fresh", "nav"))),
               c(first_sessions, "node tests/e2e/nav.test.mjs"))

  # A rebuilt container is already a new process: no restart on top of it.
  rebuilt <- run(c("--all", "--fresh"))
  expect_equal(browser_calls(rebuilt), first_sessions)
  expect_false("docker restart cedar-test-app" %in% rebuilt$calls)

  # It is no part of a tour, and means nothing on a process already in use.
  expect_false(first_sessions %in% browser_calls(run("--all")))
  unasked <- run(c("--e2e", "fresh-start"))
  expect_equal(unasked$status, 2)
  expect_length(unasked$calls, 0)

  # The build-ahead has not logged its last job: a session opened now would
  # wait behind the job running, so nothing is timed.
  writeLines(built[1:2], app_log)
  building <- run(c("--e2e", "--fresh"))
  expect_equal(building$status, 1)
  expect_length(browser_calls(building), 0)

  # A machine that builds no page ahead says so in one line: nothing to wait for.
  writeLines(c(built[[1]], "[preload] off: 50 pages build when first opened"), app_log)
  none_ahead <- run(c("--e2e", "--fresh"))
  expect_equal(none_ahead$status, 0)
  expect_equal(browser_calls(none_ahead), first_sessions)

  # No container publishes the app's port: nothing to restart, and it says so
  # before any browser starts.
  writeLines(built, app_log)
  withr::local_envvar(c(CEDAR_FAKE_CONTAINER = ""))
  absent <- run(c("--e2e", "--fresh"))
  expect_equal(absent$status, 1)
  expect_false(any(grepl("^docker restart", absent$calls)))
  expect_length(browser_calls(absent), 0)
})

test_that("after a failed browser stage the runner says what the app's container shows", {
  # Executable doubles, as above. A suite that fails names the step that was
  # running, and the cause is often elsewhere: the app's R process killed for
  # memory and another started, the container restarted or gone, the disk
  # full (docs/developers/e2e-testing.md). docker, df and curl answer here
  # what they would in each case; the failing suite is what changes the app.
  testthat::local_edition(3)
  bin <- withr::local_tempdir()
  log <- file.path(bin, "calls")
  state <- file.path(bin, "state")
  stub <- c("#!/bin/bash",
            'printf "%s %s\\n" "${0##*/}" "$*" >> "$CEDAR_RUNNER_LOG"',
            'did="$(cat "$CEDAR_FAKE_STATE" 2>/dev/null)"',
            'if [ "${0##*/}" = node ] && [ -n "$CEDAR_RUNNER_FAIL" ] && [[ "$*" = *"$CEDAR_RUNNER_FAIL"* ]]; then',
            '  printf "%s" "$CEDAR_FAKE_HAPPENS" > "$CEDAR_FAKE_STATE"; exit 1',
            "fi",
            'case "${0##*/} $*" in',
            '  "docker ps"*) [ "$did" = gone ] || echo cedar-test-app ;;',
            # shiny-server's R process is the one running its SockJSAdapter.R.
            '  "docker exec"*"pgrep -f SockJSAdapter"*) case "$did" in killed) echo 3120 ;; dead) ;; *) echo 275 ;; esac ;;',
            '  "docker inspect"*OOMKilled*) if [ "$did" = killed ]; then echo true; else echo false; fi ;;',
            '  "docker inspect"*StartedAt*) if [ "$did" = restarted ]; then echo 2026-11-25T10:20:00Z; else echo 2026-11-25T10:00:00Z; fi ;;',
            '  "docker stats --no-stream --format {{.Name}}  {{.MemUsage}} "*) echo "cedar-test-app  3.41GiB / 3.83GiB" ;;',
            '  "df "*) printf "Filesystem 1024-blocks Used Available Capacity Mounted\\n/dev/disk 9 9 %s 50%% /\\n" "$CEDAR_FAKE_FREE_KB" ;;',
            '  curl*http_code*) printf "%s" "$CEDAR_FAKE_HTTP" ;;',
            "esac",
            "exit 0")
  for (command in c("node", "Rscript", "docker", "curl", "sleep", "df")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                      CEDAR_MIN_FREE_GB = "0",
                        CEDAR_RUNNER_LOG = log, CEDAR_FAKE_STATE = state, CEDAR_URL = NA))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  # What the runner printed about the container: from its heading to the next
  # empty line.
  run <- function(fail = "nav.test.mjs", happens = "", free_kb = "10485760", http = "200") {
    unlink(state)
    withr::local_envvar(c(CEDAR_RUNNER_FAIL = fail, CEDAR_FAKE_HAPPENS = happens,
                          CEDAR_FAKE_FREE_KB = free_kb, CEDAR_FAKE_HTTP = http))
    printed <- suppressWarnings(system2("bash", c(shQuote(runner), "--e2e", "nav"), stdout = TRUE, stderr = FALSE))
    from <- grep("^What the app's container says", printed)
    said <- if (length(from) == 0L) character(0) else {
      rest <- printed[from[1]:length(printed)]
      rest[seq_len(match("", rest, nomatch = length(rest) + 1L) - 1L)]
    }
    list(status = attr(printed, "status") %||% 0L, said = said)
  }

  killed <- run(happens = "killed")
  dead <- run(happens = "dead")
  restarted <- run(happens = "restarted")
  nothing <- run()
  gone <- run(happens = "gone")
  full <- run(free_kb = "204800", http = "500")
  # Explaining a failure never changes it.
  expect_equal(c(killed$status, dead$status, restarted$status, nothing$status, gone$status, full$status),
               rep(1L, 6))

  expect_snapshot(writeLines(c(
    "== The R process was killed for memory and another has started", killed$said,
    "", "== The R process is gone and none has started yet", dead$said,
    "", "== The container restarted", restarted$said,
    "", "== Nothing happened to the container", nothing$said,
    "", "== The container stopped", gone$said,
    "", "== The disk is nearly full and the app answers 500", full$said
  )))

  # A run that passes says nothing about the container.
  passed <- run(fail = "")
  expect_equal(passed$status, 0L)
  expect_length(passed$said, 0L)
})

test_that("the runner stops before any stage when the disk is short", {
  # Executable doubles, as above; df answers how much is free. On a full disk
  # Docker hangs and a run stops halfway without saying why
  # (docs/developers/testing.md), so the check comes before the first stage.
  testthat::local_edition(3)
  bin <- withr::local_tempdir()
  log <- file.path(bin, "calls")
  stub <- c("#!/bin/bash",
            'printf "%s %s\\n" "${0##*/}" "$*" >> "$CEDAR_RUNNER_LOG"',
            'if [ "${0##*/}" = df ]; then printf "Filesystem 1024-blocks Used Available Capacity Mounted\\n/dev/disk 9 9 %s 50%% /\\n" "$CEDAR_FAKE_FREE_KB"; fi',
            "exit 0")
  for (command in c("node", "Rscript", "docker", "curl", "sleep", "df")) {
    path <- file.path(bin, command)
    writeLines(stub, path)
    Sys.chmod(path, "0755")
  }
  withr::local_envvar(c(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep),
                        CEDAR_RUNNER_LOG = log, CEDAR_URL = NA))
  runner <- file.path(cedar_base_dir, "run-tests.sh")
  run <- function(free_kb, minimum) {
    writeLines(character(), log)
    withr::local_envvar(c(CEDAR_FAKE_FREE_KB = free_kb, CEDAR_MIN_FREE_GB = minimum))
    printed <- suppressWarnings(system2("bash", shQuote(runner), stdout = TRUE, stderr = TRUE))
    list(status = attr(printed, "status") %||% 0L,
         said = grep("^\\[disk\\]", printed, value = TRUE),
         ran = grep("^(node|Rscript) ", readLines(log), value = TRUE))
  }

  short <- run(free_kb = "1048576", minimum = "2")
  expect_equal(short$status, 3L)
  expect_length(short$ran, 0L)
  expect_snapshot(writeLines(short$said))

  roomy <- run(free_kb = "3145728", minimum = "2")
  expect_equal(roomy$status, 0L)
  expect_true(length(roomy$ran) > 0L)

  # 0 skips the check.
  anyway <- run(free_kb = "1048576", minimum = "0")
  expect_equal(anyway$status, 0L)
  expect_true(length(anyway$ran) > 0L)
})

test_that("the instructor and admin passwords are handed from .env to the Shiny worker", {
  # ISSUES.md I55: .env and .Renviron are kept out of the image, and
  # shiny-server starts its R worker with a clean environment. A password
  # reaches the app only if Compose passes it to the container and the
  # entrypoint writes it where the worker's R reads it.
  # Read as text: yaml::read_yaml() warns on the build context's bare ".".
  compose <- readLines(file.path(cedar_base_dir, "docker-compose.yml"))
  ignored <- readLines(file.path(cedar_base_dir, ".dockerignore"))
  expect_true(all(c(".env", ".Renviron") %in% ignored))
  entrypoint <- readLines(file.path(cedar_base_dir, "entrypoint.sh"))
  starts <- grep("^exec /usr/bin/shiny-server", entrypoint)
  expect_true(any(grepl('worker_renviron="$HOME/.Renviron"', entrypoint, fixed = TRUE)))
  expect_length(grep('printf "%s=\'%s\'\\n" "$name" "$value" >> "$worker_renviron"', entrypoint, fixed = TRUE), 1L)
  for (name in c("CEDAR_DFW_PASSWORD", "CEDAR_ADMIN_PASSWORD")) {
    expect_length(grep(paste0("^      ", name, ": \\$\\{", name, ":-\\}$"), compose), 1L)
    hands <- grep(paste0("^hand_password ", name, " "), entrypoint)
    expect_length(hands, 1L)
    expect_lt(hands, starts)
  }
})

test_that("the count of courses built ahead is handed from the environment to the Shiny worker", {
  # As the password above: a variable Compose passes to the container reaches
  # global.R only if the entrypoint writes it where the worker's R reads it.
  # Without that the app builds ten ahead whatever the environment says.
  compose <- readLines(file.path(cedar_base_dir, "docker-compose.yml"))
  expect_length(grep("^      CEDAR_PRELOAD_COURSES: \\$\\{CEDAR_PRELOAD_COURSES:-10\\}$", compose), 1L)
  entrypoint <- readLines(file.path(cedar_base_dir, "entrypoint.sh"))
  writes <- grep('printf "CEDAR_PRELOAD_COURSES=%s\\n"', entrypoint, fixed = TRUE)
  starts <- grep("^exec /usr/bin/shiny-server", entrypoint)
  expect_length(writes, 1L)
  expect_lt(writes, starts)
  global <- readLines(file.path(cedar_base_dir, "global.R"))
  expect_length(grep('Sys.getenv("CEDAR_PRELOAD_COURSES", "10")', global, fixed = TRUE), 1L)
})

test_that("whether each college's Retention is built ahead is handed from the environment to the Shiny worker", {
  # As the count of courses: Compose turns it on, and the entrypoint writes it
  # where the worker's R reads it. Unset in R is off, so an image older than
  # the setting (the local app's) builds no college ahead.
  compose <- readLines(file.path(cedar_base_dir, "docker-compose.yml"))
  expect_length(grep("^      CEDAR_PRELOAD_COLLEGES: \\$\\{CEDAR_PRELOAD_COLLEGES:-1\\}$", compose), 1L)
  entrypoint <- readLines(file.path(cedar_base_dir, "entrypoint.sh"))
  writes <- grep('printf "CEDAR_PRELOAD_COLLEGES=%s\\n"', entrypoint, fixed = TRUE)
  expect_length(writes, 1L)
  expect_lt(writes, grep("^exec /usr/bin/shiny-server", entrypoint))
  global <- readLines(file.path(cedar_base_dir, "global.R"))
  expect_length(grep('Sys.getenv("CEDAR_PRELOAD_COLLEGES", "0")', global, fixed = TRUE), 1L)
})

test_that("the shared cache's limit is handed from the environment to the Shiny worker", {
  # As the colleges: Compose sets it (500 on a server, 200 for the local
  # app), the entrypoint writes it where the worker's R reads it, and unset in
  # R is Shiny's own 200 MB. global.R makes the cache Shiny hands every session.
  compose <- readLines(file.path(cedar_base_dir, "docker-compose.yml"))
  expect_length(grep("^      CEDAR_SHARED_CACHE_MB: \\$\\{CEDAR_SHARED_CACHE_MB:-500\\}$", compose), 1L)
  local_app <- readLines(file.path(cedar_base_dir, "compose.local.yml"))
  expect_length(grep("^      CEDAR_SHARED_CACHE_MB: \\$\\{CEDAR_SHARED_CACHE_MB:-200\\}$", local_app), 1L)
  entrypoint <- readLines(file.path(cedar_base_dir, "entrypoint.sh"))
  writes <- grep('printf "CEDAR_SHARED_CACHE_MB=%s\\n"', entrypoint, fixed = TRUE)
  expect_length(writes, 1L)
  expect_lt(writes, grep("^exec /usr/bin/shiny-server", entrypoint))
  global <- readLines(file.path(cedar_base_dir, "global.R"))
  expect_length(grep('Sys.getenv("CEDAR_SHARED_CACHE_MB", "200")', global, fixed = TRUE), 1L)
  made <- grep("shiny::shinyOptions(cache = cachem::cache_mem(max_size = ", global, fixed = TRUE)
  expect_length(made, 1L)
  # Made before the build-ahead is asked for, which reads the app's cache.
  expect_lt(made, min(grep("^cedar_preload_shared_results\\(", global)))
})

# ISSUES I81, M70. The R suite cannot start the app, so both ends of the
# hand-over are read: Shiny runs the value of server.R's last line.
test_that("global.R compiles the server function and server.R's last line hands it to Shiny", {
  server_file <- parse(file.path(cedar_base_dir, "server.R"))
  expect_identical(deparse(server_file[[length(server_file)]]),
                   'cedar_server_to_run(server, cedar_compiled_server, "server.R")')

  global <- readLines(file.path(cedar_base_dir, "global.R"), warn = FALSE)
  nothing_yet <- which(global == "cedar_compiled_server <- NULL")
  read <- which(global == 'source("server.R")')
  compiled <- which(global == 'cedar_compiled_server <- cedar_compile_server(server, "server.R")')
  expect_length(nothing_yet, 1L)
  expect_length(read, 1L)
  expect_length(compiled, 1L)
  expect_lt(nothing_yet, read)
  expect_lt(read, compiled)
})

test_that("the sample-data app mounts every config file the app reads as it starts", {
  # compose.dev.yml's image holds no source: it mounts the files in config/
  # one by one, so a file the app reads that is not in the list stops the
  # sample-data app at its start (CI's image copies the tree and does not see it).
  sources <- c(list.files(file.path(cedar_base_dir, "R"), pattern = "\\.R$", recursive = TRUE, full.names = TRUE),
               file.path(cedar_base_dir, c("global.R", "ui.R", "server.R")))
  lines <- unlist(lapply(sources, readLines, warn = FALSE))
  calls <- regmatches(lines, regexpr('file\\.path\\(cedar_base_dir, "config", "[^"]+"', lines))
  read <- unique(sub('.*"config", "([^"]+)"$', "\\1", calls))
  expect_true("changelog.yml" %in% read)
  compose <- readLines(file.path(cedar_base_dir, "compose.dev.yml"), warn = FALSE)
  mounted <- vapply(read, function(f) {
    any(grepl(paste0("./config/", f, ":/srv/shiny-server/cedar/config/", f, ":ro"), compose, fixed = TRUE))
  }, logical(1))
  expect_identical(read[!mounted], character(0))
})
