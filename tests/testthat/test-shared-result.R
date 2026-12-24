# cedar_shared_result() (R/modules/ui-helpers.R): a result shared by every
# session stores a built value and nothing else (ISSUES I75).
# cedar_preload_shared_results(): the same results built ahead of their first
# reader, one job at a time, after the app has started.

testthat::local_edition(3)

test_that("a shared result is built once, and a failed build is not kept", {
  cache <- cachem::cache_mem()
  builds <- 0L
  build <- function(value) function() { builds <<- builds + 1L; value }
  expect_equal(cedar_shared_result(list("page", "UG"), build(1), cache), 1)
  # The same key reads the stored value; the build does not run again.
  expect_equal(cedar_shared_result(list("page", "UG"), build(2), cache), 1)
  expect_equal(builds, 1L)
  # Another key builds its own.
  expect_equal(cedar_shared_result(list("page", "GR"), build(3), cache), 3)
  # A build that fails (NULL) is handed back and not kept: the next read builds.
  expect_null(cedar_shared_result(list("page", "LAW"), build(NULL), cache))
  expect_equal(cedar_shared_result(list("page", "LAW"), build(4), cache), 4)
  # A condition raised by the build (a failed req() among them) stores nothing.
  expect_error(cedar_shared_result(list("page", "MED"), function() stop("not ready"), cache), "not ready")
  expect_equal(cedar_shared_result(list("page", "MED"), build(5), cache), 5)
  expect_error(cedar_shared_result(list("page"), build(1), cache = NULL), "needs the app's cache")
})

test_that("a page's shared result read behind its overlay closes the overlay either way", {
  cache <- cachem::cache_mem()
  sent <- list()
  session <- list(sendCustomMessage = function(type, message) sent[[length(sent) + 1L]] <<- list(type = type, msg = message))
  builds <- 0L
  build <- function(value) function() { builds <<- builds + 1L; value }
  types <- function() vapply(sent, `[[`, "", "type")

  # Built: behind the overlay, opened and closed by cedar_with_loading().
  expect_equal(cedar_shared_result_loading(session, "p-load", list("page", "UG"), build(1), cache = cache), 1)
  expect_equal(types(), c("p-load_load_start", "p-load_load_complete"))
  expect_false(isTRUE(sent[[2]]$msg$cached))

  # Already built: nothing opens, and the overlay a copied link opened before
  # Shiny connected is told it is done.
  sent <- list()
  expect_equal(cedar_shared_result_loading(session, "p-load", list("page", "UG"), build(2), cache = cache), 1)
  expect_equal(builds, 1L)
  expect_equal(types(), "p-load_load_complete")
  expect_true(sent[[1]]$msg$cached)
  expect_false(sent[[1]]$msg$error)

  # A caught error closes it as an error, and the next read builds again.
  sent <- list()
  expect_null(cedar_shared_result_loading(session, "p-load", list("page", "GR"), build(NULL), cache = cache))
  expect_equal(types(), c("p-load_load_start", "p-load_load_complete"))
  expect_true(sent[[2]]$msg$error)
  expect_equal(cedar_shared_result_loading(session, "p-load", list("page", "GR"), build(3), cache = cache), 3)
})

test_that("a built result its caller declines to keep is handed back and built again", {
  cache <- cachem::cache_mem()
  builds <- 0L
  build <- function(value) function() { builds <<- builds + 1L; value }
  # A result that lost a part: this reader gets it, the next reader builds.
  expect_equal(cedar_shared_result(list("page", "UG"), build("in part"), cache, keep = function(value) FALSE), "in part")
  expect_equal(cedar_shared_result(list("page", "UG"), build("whole"), cache, keep = function(value) TRUE), "whole")
  expect_equal(cedar_shared_result(list("page", "UG"), build("again"), cache, keep = function(value) FALSE), "whole")
  expect_equal(builds, 2L)
  # `keep` sees the built value.
  expect_equal(cedar_shared_result(list("page", "GR"), build(list(whole = FALSE)), cache,
                                   keep = function(value) value$whole), list(whole = FALSE))
  expect_equal(cedar_shared_result(list("page", "GR"), build(list(whole = TRUE)), cache,
                                   keep = function(value) value$whole), list(whole = TRUE))
  expect_equal(builds, 4L)
})

test_that("a preload builds each job once, in order, and a job that fails stops nothing", {
  cache <- cachem::cache_mem()
  waits <- numeric(0)
  # A scheduler that runs its callback at once and records the wait asked for.
  at_once <- function(callback, delay) { waits <<- c(waits, delay); callback() }
  ran <- character(0)
  job <- function(name, value) list(key = list("page", name), build = function() { ran <<- c(ran, name); value })
  jobs <- list(job("first", 1), list(key = list("page", "broken"), build = function() stop("no such table")),
               job("empty", NULL), job("last", 4))
  log <- testthat::capture_messages(
    expect_equal(cedar_preload_shared_results(jobs, start_after = 10, gap = 1, schedule = at_once,
                                              cache = function() cache), 4L))
  expect_equal(ran, c("first", "empty", "last"))
  # What the cache holds as the preload ends: the two results kept.
  held <- cedar_cache_held(cache)
  expect_equal(held$n, 2L)
  expect_equal(held$mb, sum(vapply(list(1, 4), function(v) as.numeric(utils::object.size(v)), numeric(1))) / 1024^2)
  # The loop's start, the wait before the first job, then a gap before each later one.
  expect_equal(waits, c(0, 10, 1, 1, 1))
  # A page that asks afterwards reads what was built: its own build does not run.
  expect_equal(cedar_shared_result(list("page", "first"), function() stop("built twice"), cache), 1)
  expect_equal(cedar_shared_result(list("page", "last"), function() stop("built twice"), cache), 4)
  # The job that failed and the one that returned nothing stored nothing: the
  # page builds them when asked, and the failure is in the log.
  expect_equal(cedar_shared_result(list("page", "broken"), function() 2, cache), 2)
  expect_equal(cedar_shared_result(list("page", "empty"), function() 3, cache), 3)
  # One line a job, then one for what the cache holds.
  expect_equal(grepl("no such table", log, fixed = TRUE), c(FALSE, TRUE, FALSE, FALSE, FALSE))

  # A result someone already built is left as it is.
  ran <- character(0)
  testthat::capture_messages(cedar_preload_shared_results(list(job("first", 9)), schedule = at_once,
                                                          cache = function() cache))
  expect_equal(ran, character(0))
  expect_equal(cedar_shared_result(list("page", "first"), function() 0, cache), 1)

  expect_equal(cedar_preload_shared_results(list(), schedule = function(...) stop("nothing to schedule")), 0L)
  # A machine that builds nothing ahead: no job is scheduled or built, and one
  # line says so, the line the restart script and the fresh-start check read.
  off <- testthat::capture_messages(expect_equal(
    cedar_preload_shared_results(list(job("first", 9), job("second", 9)), ahead = FALSE,
                                 schedule = function(...) stop("nothing to schedule"), cache = function() cache), 0L))
  expect_identical(off, "[preload] off: 2 pages build when first opened\n")
  expect_equal(cedar_shared_result(list("page", "second"), function() 0, cache), 0)
  expect_error(cedar_preload_shared_results(list(job("first", 9)), ahead = NA), "TRUE or FALSE")
  expect_error(cedar_preload_shared_results(list(list(key = "page", build = function() 1)), schedule = at_once),
               "jobs of list(key, build)", fixed = TRUE)
})

test_that("a preload makes a job when its turn comes, and stores what the job says to keep", {
  cache <- cachem::cache_mem()
  at_once <- function(callback, delay) callback()
  made <- character(0)
  job <- function(name, value, keep = NULL) {
    c(list(key = list("page", name), build = function() value), if (!is.null(keep)) list(keep = keep))
  }
  jobs <- list(
    job("list", c("B", "A")),
    # Made after the job before it: its key is read off that job's result.
    function() {
      first <- cedar_shared_result(list("page", "list"), function() stop("built twice"), cache)[[1]]
      made <<- c(made, first)
      job(first, "later")
    },
    function() NULL,
    function() stop("no such course"),
    function() "not a job",
    job("in part", "lost a part", keep = function(value) FALSE),
    job("whole", "all of it", keep = function(value) TRUE)
  )
  log <- testthat::capture_messages(
    expect_equal(cedar_preload_shared_results(jobs, schedule = at_once, cache = function() cache), 7L))
  expect_equal(made, "B")
  expect_equal(cedar_shared_result(list("page", "B"), function() stop("built twice"), cache), "later")
  expect_equal(grepl("nothing to build", log, fixed = TRUE), c(FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE))
  expect_equal(grepl("failed: no such course", log, fixed = TRUE), c(FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE))
  expect_equal(grepl("failed: the job made is not list(key, build)", log, fixed = TRUE),
               c(FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE))
  # A job that declines to keep its result stores nothing, and the log says so:
  # the page builds it.
  expect_equal(grepl("built without a part; not kept", log, fixed = TRUE),
               c(FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE))
  expect_match(log[[7]], "[preload] 7 of 7: page, whole: built (", fixed = TRUE)
  expect_equal(cedar_shared_result(list("page", "in part"), function() "built by the page", cache), "built by the page")
  expect_equal(cedar_shared_result(list("page", "whole"), function() stop("built twice"), cache), "all of it")
  # Anything else in the list is refused before a job runs.
  expect_error(cedar_preload_shared_results(list("not a job"), schedule = at_once, cache = function() cache),
               "takes jobs of list\\(key, build\\)")
})
