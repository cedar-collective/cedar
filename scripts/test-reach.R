#!/usr/bin/env Rscript
# test-reach.R — which R test files can a change reach?
#
#   Rscript --vanilla scripts/test-reach.R [--root <dir>] [--base-dir <dir>] <changed path>...
#
# `./run-tests.sh --changed` asks this, with every path the diff holds, so
# that a change to one page runs the tests that can see it and not every test
# file. The first line is the answer and the lines after it the reasons:
#
#   FOCUSED architecture college-page definitions
#     R/features/college-page.R: college-page
#     with every focused run: architecture definitions
#     3 of 129 test files
#
#   FULL R/trunk/utils.R is shared code, read by every test
#
# A focused set is what a change is checked with while it is made. It is a
# selection, never a pass: the whole suite runs at the end-of-day gate
# (`./run-tests.sh`) and in the deploy workflow.
#
# WHAT IS FOCUSED
#
# A change is focused when every path in it is one whose reach can be read:
#
#   R/cones/*.R, R/features/*.R       by name (below), and by file name
#   R/modules/*.R, ui.R, server.R,    by file name: the R suite does not load
#   www/*, config/changelog.yml,      these, and what reads one names it. A
#   docs/_data/*                      module the suite does load (the tests'
#                                     set-up sources it) is read by name.
#   tests/testthat/test-*.R           itself
#   tests/testthat/_snaps/*           the test file it belongs to
#   other docs/*, *.md, tests/e2e/*   nothing: the runner's other stages
#
# Any other path (lists, trunk, branches, the parsers, fixtures, helpers,
# set-up, the institution's files, a script, a workflow) is shared, and so is
# a file read by name that was deleted: the answer is FULL.
#
# HOW REACH IS READ
#
# 1. By name. Every top-level statement of the code is read with R's parser:
#    the name it assigns, and the names it uses, which are every name in its
#    code, a default argument's too, and every word in its strings (a function passed by name), not its
#    comments, and not the names it binds itself: an argument, or a variable a
#    function in it assigns, is its own, unless the statement also calls that
#    name. A changed file reaches the names it defines, now and in its earlier
#    text when --base-dir holds it (a function taken out still reaches the
#    tests that call it), then the name of every statement that uses one of
#    them, and so on: the feature that calls the cone, the fixture built by
#    calling it, the helper that reads the fixture. Names are carried on by
#    the code every test has loaded (lists, trunk, branches, cones, features,
#    the files the set-up sources, and the set-up, helpers and fixtures
#    themselves). A test file is reached when its text holds a reached name,
#    in a comment or not.
# 2. By file name. A test file that names a changed file ("server.R",
#    "changelog.yml") reads it. Code that names a changed file which is not R
#    reads it, and is reached as if it had changed, with the names it assigns
#    (the loader reads docs/_data/concepts.yml into CEDAR_SECTION_CONCEPTS
#    with assign(), and that name is reached). A helper or a test that sources
#    an R file is reached with that file: when it changed, and when it is a
#    module or a script that uses a reached name.
# 3. A test file that reads the whole source tree runs with every focused set
#    (READS_THE_SOURCE_TREE).
#
# Each rule errs toward more tests. What none can see is a test file that
# lists files: whether it lists the source tree or files of its own making is
# said in the two lists below, and a file on neither makes the answer FULL
# until someone says which.
#
# Depends on: base R only. It loads no CEDAR code and runs no test.

# Test and helper files that read the source tree. A test file here, or one
# that uses a helper here, runs with every focused set.
READS_THE_SOURCE_TREE <- c("test-architecture.R", "test-definitions.R", "helper-architecture.R")

# Test and helper files that list only files of their own making (a temporary
# tree, a cache or data directory) or the institution's files, which are
# never focused.
LISTS_ITS_OWN_FILES <- c("test-cache.R", "test-degree-explorer.R", "test-logging.R", "test-projection-refresh.R",
                         "test-registration-snapshots.R", "test-shared-requirements.R", "test-test-reach.R",
                         "test-this-term-signals.R", "test-transform-measures.R",
                         "helper-check-test-catches.R", "helper-test-reach.R")

REACH_LISTING_CALL <- "(^|[^A-Za-z0-9_.])(list[.]files|list[.]dirs|Sys[.]glob)[(]"
REACH_NAME <- "[A-Za-z.][A-Za-z0-9_.]*"
REACH_R_FILE <- "[A-Za-z0-9_.-]+[.][Rr](?![A-Za-z0-9_])"
REACH_OTHER_FILE <- "[A-Za-z0-9_.-]+[.](yml|yaml|json|csv|css|js|html|txt)(?![A-Za-z0-9_])"
# The folders load_funcs() loads for the suite; modules are left out there.
REACH_LOADED <- "^R/(lists|trunk|branches|cones|features)/"

# What a path is, in the order asked: the first pattern that matches.
REACH_KINDS <- c(
  snap    = "^tests/testthat/_snaps/",
  names   = "^R/(cones|features)/[^/]+[.][Rr]$",
  file    = "^R/modules/[^/]+[.][Rr]$|^(ui|server)[.]R$|^www/|^config/changelog[.]yml$|^docs/_data/[^/]+$",
  test    = "^tests/testthat/test-[^/]+[.][Rr]$",
  none    = "^docs/|[.]md$|^tests/e2e/"
)

reach_stop <- function(...) stop("[test-reach.R] ", ..., call. = FALSE)

reach_kind <- function(path) {
  for (kind in names(REACH_KINDS)) if (grepl(REACH_KINDS[[kind]], path)) return(kind)
  "shared"
}

# Every name-like word in some text, and each without the full stop a
# sentence ended it with.
reach_tokens <- function(text) {
  found <- unique(as.character(unlist(regmatches(text, gregexpr(REACH_NAME, text, useBytes = TRUE)))))
  found <- unique(c(found, sub("[.]+$", "", found)))
  found[nzchar(found)]
}

# The files some text names, as "file:<name>": every file that is not R, and
# the R files too when the text sources them (`sourcing`).
reach_files <- function(text, sourcing) {
  named <- function(pattern) {
    basename(as.character(unlist(regmatches(text, gregexpr(pattern, text, perl = TRUE, useBytes = TRUE)))))
  }
  found <- c(named(REACH_OTHER_FILE), if (sourcing) named(REACH_R_FILE))
  if (length(found) == 0L) character() else unique(paste0("file:", found))
}

# The name a top-level statement assigns: `x <- `, `x$y <- `, `x[[i]] <<- `
# and `names(x) <- ` all assign x, and `a <- b <- 1` assigns both.
reach_defined <- function(statement) {
  if (!is.call(statement) || length(statement) != 3L || !is.symbol(statement[[1]]) ||
      !(as.character(statement[[1]]) %in% c("<-", "<<-", "="))) {
    return(character())
  }
  c(reach_target(statement[[2]]), reach_defined(statement[[3]]))
}

reach_target <- function(target) {
  while (is.call(target) && length(target) >= 2L) target <- target[[2]]
  if (is.symbol(target) || is.character(target)) as.character(target) else character()
}

# One walk of a statement: every name in it (`symbols`; all.names() does not
# read a function's default arguments, and `opt = DEFAULTS` is a use), the
# names it calls, its strings, and the names it binds itself (every function's
# arguments, every `<-` and `=` target, every loop variable). An
# assign("NAME", ...) in it is read apart, as a statement of its own that
# assigns NAME: the loader reads each data file into a global that way, and a
# change to one file is not a change to the loader or to the other globals.
# The strings inside such a call are its own, and are no use of a name by the
# statement around it.
reach_parts <- function(statement) {
  symbols <- character()
  called <- character()
  strings <- character()
  inner <- character()
  bound <- character()
  assigns <- list()
  within <- 0L
  walk <- function(e) {
    if (missing(e)) return(invisible())
    if (is.symbol(e)) {
      symbols[[length(symbols) + 1L]] <<- as.character(e)
    } else if (is.character(e)) {
      if (within > 0L) inner[[length(inner) + 1L]] <<- paste(e, collapse = " ")
      else strings[[length(strings) + 1L]] <<- paste(e, collapse = " ")
    } else if (is.call(e) || is.pairlist(e)) {
      by_name <- FALSE
      if (is.call(e) && is.symbol(e[[1]])) {
        head <- as.character(e[[1]])
        called[[length(called) + 1L]] <<- head
        if (head == "function") {
          bound <<- c(bound, names(e[[2]]))
        } else if ((head == "<-" || head == "=") && length(e) == 3L) {
          bound <<- c(bound, reach_target(e[[2]]))
        } else if (head == "for" && is.symbol(e[[2]])) {
          bound <<- c(bound, as.character(e[[2]]))
        }
        by_name <- head == "assign" && length(e) >= 2L && is.character(e[[2]])
      }
      held <- c(length(inner), length(symbols))
      within <<- within + by_name
      for (part in as.list(e)) walk(part)
      within <<- within - by_name
      if (by_name) {
        mine <- inner[seq_len(length(inner) - held[[1]]) + held[[1]]]
        assigns[[length(assigns) + 1L]] <<- list(
          defines = e[[2]],
          uses = unique(c(symbols[seq_len(length(symbols) - held[[2]]) + held[[2]]], reach_tokens(mine),
                          reach_files(mine, sourcing = FALSE))))
      }
    }
  }
  walk(statement)
  list(symbols = unique(symbols), called = unique(called), strings = unique(strings), bound = unique(bound),
       assigns = assigns)
}

#' The top-level statements of some R code
#'
#' @param code A named list: a file's path, its lines.
#' @param carried Whether each file's names are carried on: its code is loaded
#'   for every test. A file that is not (a module, a script) is reached as a
#'   file and its names stop there.
#' @param sourcing Whether the R files a statement sources are read: so for
#'   the tests' set-up, helpers and fixtures, where sourcing a file is how a
#'   test comes to run it, and not for the code, whose loader names them all.
#' @return A list, one entry a statement, and one more for each
#'   assign("NAME", ...) inside it: `file`, `carried`, `defines` (the names it
#'   assigns), `uses` (the names in its code and the words in its strings that
#'   it does not bind itself, every name it calls, and "file:<name>" for a
#'   file it reads or sources) and `sources` (whether it sources an R file).
reach_statements <- function(code, carried = TRUE, sourcing = FALSE) {
  carried <- rep_len(carried, length(code))
  out <- list()
  for (k in seq_along(code)) {
    parsed <- tryCatch(parse(text = code[[k]], keep.source = FALSE),
                       error = function(e) reach_stop(names(code)[[k]], " does not parse: ", conditionMessage(e)))
    for (statement in as.list(parsed)) {
      parts <- reach_parts(statement)
      sources <- sourcing && any(c("source", "sys.source") %in% parts$called)
      found <- c(
        list(list(defines = reach_defined(statement),
                  uses = unique(c(setdiff(c(parts$symbols, reach_tokens(parts$strings)), parts$bound),
                                  parts$called, reach_files(parts$strings, sourcing = sources))))),
        parts$assigns)
      out <- c(out, lapply(found, function(one) {
        list(file = names(code)[[k]], carried = carried[[k]], sources = sources, defines = one$defines, uses = one$uses)
      }))
    }
  }
  out
}

#' Every name a set of names reaches
#'
#' @param statements `reach_statements()` output.
#' @param seeds The names to start from ("file:<name>" for a file).
#' @return The seeds, every name assigned by a carried statement that uses a
#'   reached name, and "file:<name>" for every file that is not carried and
#'   holds a statement that uses one, to a fixed point.
reach_closure <- function(statements, seeds) {
  users <- new.env(parent = emptyenv())
  for (i in seq_along(statements)) {
    for (name in statements[[i]]$uses) users[[name]] <- c(users[[name]], i)
  }
  reached <- new.env(parent = emptyenv())
  touched <- logical(length(statements))
  queue <- unique(seeds[nzchar(seeds)])
  for (name in queue) reached[[name]] <- TRUE
  while (length(queue) > 0L) {
    name <- queue[[1L]]
    queue <- queue[-1L]
    for (i in users[[name]]) {
      if (touched[[i]]) next
      touched[[i]] <- TRUE
      found <- if (statements[[i]]$carried) statements[[i]]$defines else paste0("file:", basename(statements[[i]]$file))
      for (new in found) {
        if (is.null(reached[[new]])) {
          reached[[new]] <- TRUE
          queue <- c(queue, new)
        }
      }
    }
  }
  ls(reached, all.names = TRUE)
}

reach_read <- function(root, paths) stats::setNames(lapply(file.path(root, paths), readLines, warn = FALSE), paths)
reach_r_files <- function(root, dir) {
  found <- list.files(file.path(root, dir), "[.][Rr]$", recursive = TRUE)
  if (length(found) == 0L) character() else sort(file.path(dir, found))
}
reach_test_name <- function(file) sub("[.][Rr]$", "", sub("^test-", "", basename(file)))

#' The test files a change reaches
#'
#' @param root The checkout.
#' @param changed Every changed path, as the diff gives them (relative to
#'   `root`; one that is gone was deleted).
#' @param base_dir Optional directory holding the earlier text of changed
#'   files, at the same relative paths.
#' @return A list: `full` (TRUE when the whole suite has to run) and `why`
#'   (reasons, a line each); when not `full`, also `tests` (as testthat's
#'   filter reads them: no "test-", no ".R").
test_reach <- function(root, changed, base_dir = NULL) {
  tests_dir <- file.path("tests", "testthat")
  test_files <- sort(file.path(tests_dir, list.files(file.path(root, tests_dir), "^test-.*[.][Rr]$")))
  if (length(test_files) == 0L) reach_stop("no test file under ", file.path(root, tests_dir))
  support <- c(file.path(tests_dir, "setup.R"),
               sort(file.path(tests_dir, list.files(file.path(root, tests_dir), "^helper-.*[.][Rr]$"))),
               reach_r_files(root, file.path(tests_dir, "fixtures")))
  support <- reach_read(root, support[file.exists(file.path(root, support))])
  code <- c(reach_r_files(root, "R"), reach_r_files(root, "dev"), reach_r_files(root, "scripts"),
            Filter(function(path) file.exists(file.path(root, path)), c("server.R", "ui.R")))
  statements <- reach_statements(support, sourcing = TRUE)
  # Loaded for every test: the layers load_funcs() loads, and the files a
  # set-up or helper file sources as it is read (in a statement that assigns
  # nothing; one that does is a helper, reached by its own name).
  sourced <- unlist(lapply(Filter(function(s) s$sources && length(s$defines) == 0L, statements), `[[`, "uses"))
  loaded <- grepl(REACH_LOADED, code) | paste0("file:", basename(code)) %in% sourced

  kinds <- vapply(changed, reach_kind, character(1))
  kinds[kinds == "file" & changed %in% code[loaded]] <- "names"
  gone <- !file.exists(file.path(root, changed))
  shared <- changed[kinds == "shared" | (kinds == "names" & gone)]
  if (length(shared) > 0L) {
    return(list(full = TRUE, why = paste0(
      shared[[1]], if (shared[[1]] %in% changed[gone]) " was deleted" else " is shared code, read by every test",
      if (length(shared) > 1L) sprintf(" (and %d more)", length(shared) - 1L))))
  }

  # A file that lists files and is on neither list: nobody has said what it reads.
  tests <- reach_read(root, test_files)
  lists <- basename(names(which(vapply(c(tests, support), function(lines) any(grepl(REACH_LISTING_CALL, lines)),
                                       logical(1)))))
  unsaid <- setdiff(lists, c(READS_THE_SOURCE_TREE, LISTS_ITS_OWN_FILES))
  if (length(unsaid) > 0L) {
    return(list(full = TRUE, why = paste0(
      paste(unsaid, collapse = ", "), if (length(unsaid) == 1L) " lists" else " list",
      " files, and scripts/test-reach.R does not say whose (READS_THE_SOURCE_TREE or LISTS_ITS_OWN_FILES)")))
  }

  statements <- c(reach_statements(reach_read(root, code), carried = loaded), statements)
  # A test file's names are every word of its text. The files it reads or
  # sources are its code's: a source() call quoted in a string sources nothing.
  named <- list()
  for (found in reach_statements(tests, sourcing = TRUE)) {
    named[[found$file]] <- c(named[[found$file]], grep("^file:", found$uses, value = TRUE))
  }
  tokens <- lapply(stats::setNames(nm = names(tests)), function(path) c(reach_tokens(tests[[path]]), named[[path]]))
  reached_by <- function(seeds) {
    if (length(seeds) == 0L) return(character())
    names_reached <- reach_closure(statements, seeds)
    reach_test_name(names(which(vapply(tokens, function(found) any(found %in% names_reached), logical(1)))))
  }
  defined_in <- function(found) unlist(lapply(found, `[[`, "defines"), use.names = FALSE)

  tree_helpers <- names(support)[basename(names(support)) %in% READS_THE_SOURCE_TREE]
  always <- union(reach_test_name(intersect(READS_THE_SOURCE_TREE, basename(test_files))),
                  reached_by(defined_in(Filter(function(s) s$file %in% tree_helpers, statements))))

  reached <- list()
  for (path in changed[kinds != "none"]) {
    kind <- kinds[[path]]
    if (kind == "test") {
      hit <- reach_test_name(path)
    } else if (kind == "snap") {
      # _snaps/<test>.md, or _snaps/<test>/<file> for a test that snapshots files.
      hit <- sub("[.]md$", "", strsplit(sub("^tests/testthat/_snaps/", "", path), "/", fixed = TRUE)[[1]][[1]])
    } else {
      seeds <- paste0("file:", basename(path))
      if (kind == "names") {
        texts <- reach_read(root, path)
        before <- if (is.null(base_dir)) "" else file.path(base_dir, path)
        if (nzchar(before) && file.exists(before)) texts$before <- readLines(before, warn = FALSE)
        seeds <- c(seeds, defined_in(reach_statements(texts)))
      }
      reads_it <- vapply(tests, function(lines) any(grepl(basename(path), lines, fixed = TRUE)), logical(1))
      hit <- union(reached_by(seeds), reach_test_name(names(which(reads_it))))
    }
    reached[[path]] <- sort(setdiff(intersect(hit, reach_test_name(test_files)), always))
  }
  reached <- reached[lengths(reached) > 0L]
  selected <- sort(unique(c(unlist(reached, use.names = FALSE), always)))
  list(full = FALSE, tests = selected,
       why = c(vapply(names(reached), function(path) paste0(path, ": ", paste(reached[[path]], collapse = " ")),
                      character(1), USE.NAMES = FALSE),
               paste0("with every focused run: ", paste(sort(always), collapse = " ")),
               sprintf("%d of %d test files", length(selected), length(test_files))))
}

reach_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  root <- "."
  base_dir <- NULL
  changed <- character()
  i <- 1L
  while (i <= length(args)) {
    if (args[[i]] %in% c("--root", "--base-dir")) {
      if (i == length(args)) reach_stop(args[[i]], " takes a directory")
      if (args[[i]] == "--root") root <- args[[i + 1L]] else base_dir <- args[[i + 1L]]
      i <- i + 2L
    } else if (startsWith(args[[i]], "--")) {
      reach_stop("unknown option ", args[[i]])
    } else {
      changed <- c(changed, args[[i]])
      i <- i + 1L
    }
  }
  changed <- unique(changed)
  if (length(changed) == 0L) reach_stop("give the changed paths")
  answer <- test_reach(root, changed, base_dir)
  if (answer$full) {
    cat("FULL ", answer$why[[1]], "\n", sep = "")
  } else {
    cat("FOCUSED ", paste(answer$tests, collapse = " "), "\n", sep = "")
    cat(paste0("  ", answer$why, "\n"), sep = "")
  }
}

if (sys.nframe() == 0L) reach_main()
