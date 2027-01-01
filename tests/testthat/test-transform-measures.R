context("The measure tables are built by the transform (ADR-001 step 6)")

# load_transform_helpers() is in helper-transform.R.
#
# The principle: the transform runs once a day and may take as long as it
# needs; a restart is a load. So cedar_attempts, cedar_course_terms and
# cedar_course_flows are built by transform_measures() over the class list as
# global.R loads it, stamped so the loader can refuse a table built from other
# mapping files or over another first term, and global.R builds nothing.

test_that("transform_measures() builds the three tables the app loads, as the app would have built them", {
  env <- load_transform_helpers()
  dir <- withr::local_tempdir()
  write_saved_fixtures(dir)
  min_term <- min(test_students$term)
  edges <- fixture_edges

  # Without an edge it fails closed on these fixtures, as the refresh would.
  expect_error(suppressMessages(env$transform_measures(dir, ".qs", min_term = min_term, dims = test_dims)),
               "settled edge cannot be determined")
  result <- suppressMessages(env$transform_measures(dir, ".qs", min_term = min_term, dims = test_dims,
                                                    edges = edges))
  expect_setequal(names(result$saved), c("attempts", "course_terms", "course_flows"))
  for (name in CEDAR_MEASURE_TABLES) expect_true(file.exists(file.path(dir, paste0(name, ".qs"))))

  # Each passes the check the loader applies, against the fixtures as loaded.
  attempts <- qs2::qs_read(file.path(dir, "cedar_attempts.qs"))
  course_terms <- qs2::qs_read(file.path(dir, "cedar_course_terms.qs"))
  flows <- qs2::qs_read(file.path(dir, "cedar_course_flows.qs"))
  expect_true(attempts_is_current(attempts, test_students, edges))
  expect_true(course_terms_is_current(course_terms, test_students, graded_edge = edges$last_graded))
  expect_true(course_flows_is_current(flows, test_students, edges))

  # The same rows the app used to build at start, over the tables as loaded
  # (the schedule trimmed to the first term as well: the fixtures offer
  # ANTH 2190C a term before the class list begins).
  loaded <- suppressMessages(loaded_fixtures(test_students, dplyr::filter(test_sections, term >= min_term)))
  expect_equal(nrow(attempts), nrow(attempts_for(loaded$cedar_registrations, edges)))
  expect_equal(nrow(course_terms),
               nrow(course_terms_for(loaded$cedar_registrations, loaded$cedar_sections, edges)))
  expect_equal(nrow(flows), nrow(build_course_flows(loaded$cedar_registrations, edges)))

  # Stamped with the mapping files and the first term, for the loader's refusal.
  for (tbl in list(attempts, course_terms, flows)) {
    expect_identical(attr(tbl, "cedar_dims_fingerprint"), cedar_dims_fingerprint(test_dims))
    expect_identical(attr(tbl, "cedar_min_term"), as.integer(min_term))
  }

  # Trimmed as the app trims: a later first term drops the earlier rows, and
  # each table is what the builder gives over the class list trimmed the same
  # way (the fixtures have no same-campus next-term pair after Fall 2020, so
  # the flows are legitimately empty on this window).
  later <- 202080L
  window <- suppressMessages(loaded_fixtures(dplyr::filter(test_students, term >= later),
                                             dplyr::filter(test_sections, term >= later)))
  trim_edges <- modifyList(edges, list(last_enrolled_complete = max(test_students$term)))
  suppressMessages(env$transform_measures(dir, ".qs", min_term = later, dims = test_dims, edges = trim_edges))
  trimmed <- qs2::qs_read(file.path(dir, "cedar_attempts.qs"))
  expect_true(all(trimmed$term >= later))
  expect_lt(nrow(trimmed), nrow(attempts))
  expect_gt(nrow(trimmed), 0L)
  expect_equal(nrow(trimmed), nrow(attempts_for(window$cedar_registrations, trim_edges)))
  expect_identical(attr(trimmed, "cedar_min_term"), as.integer(later))
  expect_equal(nrow(qs2::qs_read(file.path(dir, "cedar_course_terms.qs"))),
               nrow(course_terms_for(window$cedar_registrations, window$cedar_sections, trim_edges)))
  expect_equal(nrow(qs2::qs_read(file.path(dir, "cedar_course_flows.qs"))),
               nrow(build_course_flows(window$cedar_registrations, trim_edges)))

  # The first term is required, not defaulted.
  expect_error(env$transform_measures(dir, ".qs", min_term = NULL, dims = test_dims, edges = edges), "min_term")
  expect_error(env$transform_measures(dir, ".qs", min_term = NA, dims = test_dims, edges = edges), "min_term")
})

test_that("transform_to_cedar() adds the measures stage whenever the class list is transformed, and needs the first term", {
  env <- load_transform_helpers()
  # The stage list is resolved before any file is read; an unknown-only
  # request leaves nothing to run, so the resolution is observed through the
  # messages and the error for a missing first term.
  dir <- withr::local_tempdir()
  expect_error(
    suppressMessages(env$transform_to_cedar(data_dir = dir, use_qs = TRUE, tables = "measures")),
    "min_term")
  expect_message(
    tryCatch(env$transform_to_cedar(data_dir = dir, use_qs = TRUE, tables = "students"),
             error = function(e) NULL),
    "Adding measures")
  expect_no_message(
    tryCatch(env$transform_to_cedar(data_dir = dir, use_qs = TRUE, tables = "students",
                                    include_student_terms = FALSE),
             error = function(e) NULL),
    message = "Adding measures")
})

# The deploy gate's question, answered from the saved files alone.
test_that("the measure tables are stale when missing, older than the class list, from another build, policy, column set, mapping files or first term", {
  env <- load_transform_helpers()
  dir <- withr::local_tempdir()
  min_term <- 201980L
  fingerprint <- cedar_dims_fingerprint(test_dims)
  t0 <- Sys.time() - 3600
  write_at <- function(name, when, data = tibble::tibble(x = 1)) {
    path <- file.path(dir, paste0(name, ".qs"))
    qs2::qs_save(data, path)
    Sys.setFileTime(path, when)
    path
  }
  one_row <- function(columns) {
    tibble::as_tibble(stats::setNames(as.list(rep(1, length(columns))), columns))
  }
  stamped <- function(tbl, version_attr, version, policy = NULL, dims = fingerprint, first = min_term) {
    attr(tbl, version_attr) <- version
    if (!is.null(policy)) attr(tbl, "cedar_outcome_policy_version") <- policy
    attr(tbl, "cedar_dims_fingerprint") <- dims
    attr(tbl, "cedar_min_term") <- first
    tbl
  }
  attempts <- stamped(one_row(ATTEMPTS_COLUMNS), "attempts_build_version", ATTEMPTS_BUILD_VERSION,
                      policy = CEDAR_OUTCOME_POLICY_VERSION)
  course_terms <- stamped(one_row(COURSE_TERMS_COLUMNS), "course_terms_build_version",
                          COURSE_TERMS_BUILD_VERSION)
  flows <- stamped(one_row(names(empty_next_course_pairs())), "course_flows_build_version",
                   COURSE_FLOWS_BUILD_VERSION)
  write_all <- function(when = t0 + 60) {
    write_at("cedar_attempts", when, attempts)
    write_at("cedar_course_terms", when, course_terms)
    write_at("cedar_course_flows", when, flows)
  }
  stale <- function() env$cedar_measures_staleness(dir, dims = test_dims, min_term = min_term)

  expect_match(stale(), "^cedar_registrations has not been built$")
  write_at("cedar_registrations", t0)
  expect_match(stale(), "^cedar_attempts has not been built$")
  write_all()
  expect_null(stale())

  # The class list rebuilt since: every measure is stale.
  write_at("cedar_registrations", t0 + 120)
  expect_match(stale(), "^cedar_registrations newer than cedar_attempts$")
  write_at("cedar_registrations", t0)

  # The sections rebuilt since: the course-term table counts its schedule side
  # from them (the gate rebuilds sections alone on a schema bump).
  write_at("cedar_sections", t0 + 120)
  expect_match(stale(), "^cedar_sections newer than cedar_course_terms$")
  write_at("cedar_sections", t0)

  # Another build of one table.
  older <- course_terms; attr(older, "course_terms_build_version") <- COURSE_TERMS_BUILD_VERSION - 1L
  write_at("cedar_course_terms", t0 + 60, older)
  expect_match(stale(), "^saved cedar_course_terms was built under build version ")
  write_all()

  # Another outcome policy on the attempts.
  other_policy <- attempts; attr(other_policy, "cedar_outcome_policy_version") <- CEDAR_OUTCOME_POLICY_VERSION + 1L
  write_at("cedar_attempts", t0 + 60, other_policy)
  expect_match(stale(), "^saved cedar_attempts was classified under outcome policy ")
  write_all()

  # A column the builder gained since.
  short <- stamped(one_row(ATTEMPTS_COLUMNS[-length(ATTEMPTS_COLUMNS)]), "attempts_build_version",
                   ATTEMPTS_BUILD_VERSION, policy = CEDAR_OUTCOME_POLICY_VERSION)
  write_at("cedar_attempts", t0 + 60, short)
  expect_match(stale(), "^saved cedar_attempts lacks column\\(s\\) the builder now writes: outcome$")
  write_all()

  # Other mapping files: the units on the measures would be another file's.
  write_at("cedar_course_flows", t0 + 60,
           stamped(one_row(names(empty_next_course_pairs())), "course_flows_build_version",
                   COURSE_FLOWS_BUILD_VERSION, dims = "000000000000"))
  expect_match(stale(), "^saved cedar_course_flows was built from other mapping files$")
  write_all()

  # Another first term: the renames stamped would be another window's.
  write_at("cedar_attempts", t0 + 60,
           stamped(one_row(ATTEMPTS_COLUMNS), "attempts_build_version", ATTEMPTS_BUILD_VERSION,
                   policy = CEDAR_OUTCOME_POLICY_VERSION, first = 201880L))
  expect_match(stale(), "^saved cedar_attempts starts at term 201880; the app starts at 201980$")
  unstamped <- attempts; attr(unstamped, "cedar_min_term") <- NULL
  write_at("cedar_attempts", t0 + 60, unstamped)
  expect_match(stale(), "starts at term unknown \\(unstamped\\)")
  write_all()
  expect_null(stale())

  expect_error(env$cedar_measures_staleness(dir, dims = test_dims), "min_term")
})

# The loader's side: cedar_load_measure_table() refuses every disagreement and
# never builds.
test_that("the app refuses a measure table that is missing, older than the class list, from other mapping files, another first term or another build", {
  dir <- withr::local_tempdir()
  edges <- fixture_edges
  attempts <- attempts_for(test_students, edges)
  attr(attempts, "cedar_dims_fingerprint") <- cedar_dims_fingerprint(test_dims)
  attr(attempts, "cedar_min_term") <- 201980L
  class_list <- file.path(dir, "cedar_registrations.qs")
  qs2::qs_save(test_students, class_list)
  Sys.setFileTime(class_list, Sys.time() - 3600)
  path <- file.path(dir, "cedar_attempts.qs")
  write_measure <- function(tbl, when = Sys.time()) {
    qs2::qs_save(tbl, path)
    Sys.setFileTime(path, when)
  }
  check <- function(tbl) attempts_is_current(tbl, test_students, edges)
  load <- function(..., fingerprint = cedar_dims_fingerprint(test_dims), min_term = 201980L) {
    cedar_load_measure_table("cedar_attempts", dir, class_list, check, fingerprint, min_term, ext = ".qs")
  }

  expect_error(load(), "has not been built")
  write_measure(attempts, when = Sys.time() - 7200)
  expect_error(load(), "older than the class list")
  write_measure(attempts)
  expect_equal(nrow(load()), nrow(attempts))
  expect_error(load(fingerprint = "000000000000"), "other mapping files")
  expect_error(load(min_term = 201880L), "built over terms from 201980; this app starts at 201880")
  other_edge <- attempts; attr(other_edge, "graded_edge") <- 190080L
  write_measure(other_edge)
  expect_error(load(), "another build, outcome policy, edge or set of course codes")
  # Every refusal names the command that builds the tables.
  expect_error(load(), "--tables measures")
  expect_error(cedar_load_measure_table("cedar_sections", dir, class_list, check, "x", 1L), "not a measure table")
})

test_that("every loader reads the measure tables through load_measure_tables(), refused when stale", {
  # global.R and the cache-warming scripts share it, so a script reads the
  # tables the app reads (the dashboard warm read none, and failed
  # every department nightly).
  env <- load_transform_helpers()
  dir <- withr::local_tempdir()
  write_saved_fixtures(dir)
  min_term <- min(test_students$term)
  edges <- fixture_edges
  fingerprint <- cedar_dims_fingerprint(test_dims)
  suppressMessages(env$transform_measures(dir, ".qs", min_term = min_term, dims = test_dims, edges = edges))
  loaded <- suppressMessages(load_measure_tables(test_students, dir, edges, fingerprint, min_term, ext = ".qs"))
  expect_setequal(names(loaded), CEDAR_MEASURE_TABLES)
  for (name in CEDAR_MEASURE_TABLES) {
    expect_equal(nrow(loaded[[name]]), nrow(qs2::qs_read(file.path(dir, paste0(name, ".qs")))))
  }

  # A class list saved after the tables were counted is refused, with the
  # rebuild command; so is a load with no class list.
  Sys.setFileTime(file.path(dir, "cedar_registrations.qs"), Sys.time() + 3600)
  expect_error(suppressMessages(load_measure_tables(test_students, dir, edges, fingerprint, min_term, ext = ".qs")),
               "older than the class list")
  expect_error(load_measure_tables(NULL, dir, edges, fingerprint, min_term, ext = ".qs"),
               "the class list is not loaded")
})

# A transform cut between its stages used to leave a class list newer than the
# measure tables counted from it, and the app would not start.
test_that("a run that stops part-way leaves every live table as it was, and a whole run puts its tables live together", {
  env <- load_transform_helpers()
  dir <- withr::local_tempdir()
  write_saved_fixtures(dir)
  qs2::qs_save(test_students, file.path(dir, "class_lists.qs"))
  # The run does not build the students' descriptions, so the audit reads the live ones.
  qs2::qs_save(build_class_list_descriptions(cedar_registrations_st),
               file.path(dir, "cedar_class_list_descriptions.qs"))
  live <- function() tools::md5sum(list.files(dir, all.files = TRUE, no.. = TRUE, full.names = TRUE))
  before <- live()
  run <- function() suppressMessages(env$transform_to_cedar(
    data_dir = dir, use_qs = TRUE, tables = c("students", "measures"),
    include_student_terms = FALSE, min_term = min(test_students$term)))
  # The class-list stage is the saved fixture less one term; the measure stage
  # is the real one, with a stated edge, and stops where the test says.
  kept <- dplyr::filter(dplyr::mutate(test_students, source_college = college), term > min(term))
  env$transform_students <- function(class_lists, data_dir, ext, maps, out_dir) {
    list(saved = list(students = env$save_cedar_file(kept, "registrations", out_dir, ext)))
  }
  measures <- env$transform_measures
  env$transform_measures <- function(..., min_term) {
    measures(..., min_term = min_term, dims = test_dims, edges = fixture_edges)
    stop("cut here")
  }
  expect_error(run(), "cut here")
  expect_identical(live(), before)

  env$transform_measures <- function(..., min_term) {
    measures(..., min_term = min_term, dims = test_dims, edges = fixture_edges)
  }
  saved <- run()
  path <- function(name) file.path(dir, paste0(name, ".qs"))
  expect_equal(nrow(qs2::qs_read(path("cedar_registrations"))), nrow(kept))
  # The measures were counted from this run's class list, not the live one.
  expect_equal(min(qs2::qs_read(path("cedar_attempts"))$term), min(kept$term))
  expect_true(all(file.mtime(path(CEDAR_MEASURE_TABLES)) >= file.mtime(path("cedar_registrations"))))
  expect_setequal(vapply(saved, `[[`, character(1), "filepath"),
                  path(c("cedar_registrations", CEDAR_MEASURE_TABLES)))
  expect_length(list.files(dir, pattern = "^\\.cedar-transform", all.files = TRUE), 0L)
})

test_that("a table a stage saved outside the run's directory stops the publishing of all of them", {
  env <- load_transform_helpers()
  dir <- withr::local_tempdir()
  run_dir <- env$create_run_dir(dir)
  saved <- suppressMessages(list(
    sections = env$save_cedar_file(test_sections, "sections", run_dir, ".qs"),
    degrees = env$save_cedar_file(test_degrees, "degrees", dir, ".qs")))
  expect_error(env$publish_cedar_files(saved, run_dir, dir), "nothing was published: cedar_degrees.qs")
  expect_false(file.exists(file.path(dir, "cedar_sections.qs")))
})

test_that("a run removes what a killed run left, and never one that may still be going", {
  env <- load_transform_helpers()
  dir <- withr::local_tempdir()
  killed <- env$create_run_dir(dir)
  going <- env$create_run_dir(dir)
  Sys.setFileTime(killed, Sys.time() - 25 * 3600)
  expect_message(env$create_run_dir(dir), "Removing what an interrupted run left")
  expect_false(dir.exists(killed))
  expect_true(dir.exists(going))
})
