#!/usr/bin/env Rscript
# suite-reach.R — which browser suites can a change reach?
#
#   Rscript --vanilla scripts/suite-reach.R [--root <dir>] [--base-dir <dir>] [--every] <changed path>...
#
# `./run-tests.sh --changed` asks this, with every path the diff holds, so
# that a change to a page runs that page's browser suite, and a change to a
# helper runs the suites of the pages that use it. The first two lines are the
# answer and the lines after them the reasons:
#
#   SUITES course-impact-covariates dfw-rates
#   REPORTS smoke
#     R/modules/dfw-rates.R: dfw-rates
#     R/modules/ui-helpers.R: course-impact-covariates (through cedar_closeness_block)
#     visits many pages, not selected by reach: page-loading reports-smoke run-buttons
#
# `REPORTS all` says the report tour (reports-smoke) is among the suites and
# is to be run whole: it is the only test of some pages, and it stands in
# below.
#
# A helper most pages use reaches most suites. Past SUITE_REACH_WIDE suites
# beyond the changed pages' own, the suites that visit many pages stand in
# for the suites of the pages they visit, and a reached suite with a page
# none of them visits still runs: every page a change reaches is opened by a
# suite.
#
# With --every the answer is every suite the change reaches, the many-page
# suites among them and nothing standing in: what the runner asks to learn
# whether a suite that passed earlier in the day reads the same code still.
#
# It selects, it never certifies (docs/developers/testing.md).
#
# WHY IT IS NOT A MODE OF scripts/test-reach.R
#
# It reads the same parse (it sources that script for the walk of a
# statement), but asks another question of it, and three of test-reach.R's
# rules would give the wrong answer here:
#
#   - test-reach.R reads a changed file whole. ui-helpers.R holds every shared
#     helper, and server.R every page not yet a module: read whole, either
#     reaches every page. Here a change is the statements whose code differs
#     from the earlier text (--base-dir), so a comment or a blank line changes
#     nothing.
#   - test-reach.R stops at a module, which no R test loads. Here the modules
#     are where the reach ends up.
#   - test-reach.R counts a word in a string as a use, for a function passed
#     by name. Here that would carry reach through every label and message.
#
# HOW REACH IS READ
#
# 1. Units. Every top-level statement of R/, global.R, ui.R and server.R is a
#    unit, with two files read one level down: each statement of server.R's
#    `server` function, and each page (`nav_panel()`) of ui.R's `ui`.
# 2. What changed. A unit of a changed file whose code is not in the file's
#    earlier text, and a unit of the earlier text that is gone. With no
#    earlier text the whole file changed.
# 3. Names. A changed unit reaches the names it assigns, then every unit that
#    uses one of them, and the names those assign, to a fixed point. A module
#    function (one that calls moduleServer() or NS()) is where reach ends: the
#    statement that mounts it is not the page.
# 4. Pages. A reached unit in a module file reaches that file's pages: the
#    ids its module functions are mounted with in ui.R and server.R
#    ("dfw_rates" in dfwRatesUI("dfw_rates")). A module mounted inside another
#    module is reached as the module that mounts it: a suite that reads it
#    names the page's id first ("#retention_dashboard-after_drops-run"), and
#    its own id may be built as the page is drawn (ns(paste0(group, "_now"))).
#    A reached statement of `server`, or page of `ui`, reaches the input and
#    output ids it names and the modules it mounts.
# 5. Suites. A suite drives a page when its text names the page's id before a
#    hyphen ("dfw_rates-"), and a statement when it names one of its ids. A
#    suite that drives more than SUITE_TOUR_PAGES pages of the navigation bar
#    is a tour of the app and is not selected by reach: a change to any page
#    would run it. The exception is a changed page that no suite of its own
#    reads: the tour that reads it is its test, and runs. A page built from several module files (a tab a file) is
#    one page: a module file's page is the page of `ui` that mounts it, or
#    that mounts the module that mounts it.
#
# What it cannot see: an input or output id built at run time, a style sheet
# or a script under www/, and the text files a page reads. The runner keeps
# its own rules for those.
#
# Depends on: base R only, and scripts/test-reach.R (beside it, or sourced first).

SUITE_REACH_WIDE <- 12L
SUITE_TOUR_PAGES <- 4L
# Suites the runner asks for by rules of its own: demo reads the synthetic
# institution, and fresh-start a process that has just started.
SUITE_NOT_BY_REACH <- c("demo", "fresh-start")
SUITE_PAGE_CALLS <- c("nav_panel", "nav_panel_hidden", "tabPanel")
SUITE_SESSION_NAMES <- c("input", "output", "session")

# The walk of a statement is scripts/test-reach.R's. Run as a script this
# reads that file from beside itself; code that sources this file (the tests)
# sources that one first, into the same environment.
if (!exists("reach_parts", mode = "function")) {
  .suite_reach_file <- sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE))
  if (length(.suite_reach_file) != 1L) {
    stop("[suite-reach.R] source scripts/test-reach.R before this file", call. = FALSE)
  }
  sys.source(file.path(dirname(normalizePath(.suite_reach_file)), "test-reach.R"), envir = environment())
}

suite_stop <- function(...) stop("[suite-reach.R] ", ..., call. = FALSE)

# The input and output ids a statement reads or sets: input$x, output[["x"]].
suite_accessors <- function(statement) {
  ids <- character()
  walk <- function(e) {
    if (is.call(e)) {
      if (length(e) == 3L && is.symbol(e[[1]]) && as.character(e[[1]]) %in% c("$", "[[") &&
          is.symbol(e[[2]]) && as.character(e[[2]]) %in% c("input", "output")) {
        key <- e[[3]]
        if (is.symbol(key) || (is.character(key) && length(key) == 1L)) ids[[length(ids) + 1L]] <<- as.character(key)
      }
      for (i in seq_along(e)) if (is.call(e[[i]]) || is.pairlist(e[[i]])) walk(e[[i]])
    } else if (is.pairlist(e)) {
      for (i in seq_along(e)) if (is.call(e[[i]])) walk(e[[i]])
    }
  }
  walk(statement)
  unique(ids)
}

# Every call whose first argument is an id written out, f("x"). A row a call:
# the function and the id.
suite_calls_with_id <- function(statement) {
  fn <- character()
  id <- character()
  written <- function(arg) if (is.character(arg) && length(arg) == 1L) arg else NA_character_
  walk <- function(e) {
    if (is.call(e)) {
      if (is.symbol(e[[1]]) && length(e) >= 2L) {
        found <- written(e[[2]])
        if (!is.na(found)) {
          fn[[length(fn) + 1L]] <<- as.character(e[[1]])
          id[[length(id) + 1L]] <<- found
        }
      }
      for (i in seq_along(e)) if (is.call(e[[i]]) || is.pairlist(e[[i]])) walk(e[[i]])
    } else if (is.pairlist(e)) {
      for (i in seq_along(e)) if (is.call(e[[i]])) walk(e[[i]])
    }
  }
  walk(statement)
  data.frame(fn = fn, id = id, stringsAsFactors = FALSE)
}

# `ui`'s pages, and `ui` with each page taken out: what is left is the frame
# every page sits in.
suite_split_pages <- function(statement) {
  pages <- list()
  walk <- function(e) {
    if (is.symbol(e[[1]]) && as.character(e[[1]]) %in% SUITE_PAGE_CALLS) {
      pages[[length(pages) + 1L]] <<- e
      return(quote(.page))
    }
    for (i in seq_along(e)) if (is.call(e[[i]])) e[[i]] <- walk(e[[i]])
    e
  }
  frame <- if (is.call(statement)) walk(statement) else statement
  list(frame = frame, pages = pages)
}

suite_unit <- function(file, kind, statement, label = NULL) {
  parts <- reach_parts(statement)
  defines <- reach_defined(statement)
  uses <- unique(c(setdiff(parts$symbols, parts$bound), parts$called))
  if (kind %in% c("server", "page")) {
    defines <- setdiff(defines, SUITE_SESSION_NAMES)
    uses <- setdiff(uses, SUITE_SESSION_NAMES)
  }
  if (kind == "page") defines <- character()
  is_function <- is.call(statement) && length(statement) == 3L && is.call(statement[[3]]) &&
    identical(statement[[3]][[1]], as.name("function"))
  list(file = file, kind = kind, defines = defines, uses = uses, strings = parts$strings,
       text = paste(deparse(statement), collapse = "\n"),
       label = label %||% c(defines, parts$called, "a statement")[[1]],
       accessors = if (kind == "server") suite_accessors(statement) else character(),
       mounts = suite_calls_with_id(statement),
       module_fn = kind == "code" && is_function && any(c("moduleServer", "NS") %in% parts$called))
}
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L) b else a

#' The units of one file's code
#'
#' @param path The file's path in the checkout.
#' @param lines Its lines.
#' @return A list of units (suite_unit()): a top-level statement each, except
#'   server.R's `server`, read a statement of its body each, and ui.R's `ui`,
#'   read a page each and once more with the pages taken out.
suite_units <- function(path, lines) {
  parsed <- tryCatch(parse(text = lines, keep.source = FALSE),
                     error = function(e) suite_stop(path, " does not parse: ", conditionMessage(e)))
  out <- list()
  for (statement in as.list(parsed)) {
    defined <- reach_defined(statement)
    body <- if (is.call(statement) && length(statement) == 3L && is.call(statement[[3]]) &&
                identical(statement[[3]][[1]], as.name("function"))) statement[[3]][[3]]
    if (basename(path) == "server.R" && "server" %in% defined && is.call(body) && identical(body[[1]], as.name("{"))) {
      out <- c(out, lapply(as.list(body)[-1], function(inner) suite_unit(path, "server", inner)))
    } else if (basename(path) == "ui.R" && "ui" %in% defined) {
      split <- suite_split_pages(statement)
      out <- c(out, list(suite_unit(path, "code", split$frame, label = "ui")),
               lapply(split$pages, function(page) {
                 title <- if (length(page) >= 2L && is.character(page[[2]])) page[[2]] else "a page"
                 suite_unit(path, "page", page, label = title)
               }))
    } else {
      out <- c(out, list(suite_unit(path, "code", statement)))
    }
  }
  out
}

# The units that use a reached name, to a fixed point: their indices. A
# module function's own name is not carried on.
suite_touched <- function(units, seeds) {
  users <- new.env(parent = emptyenv())
  for (i in seq_along(units)) for (name in units[[i]]$uses) users[[name]] <- c(users[[name]], i)
  reached <- new.env(parent = emptyenv())
  touched <- logical(length(units))
  queue <- unique(seeds[nzchar(seeds)])
  for (name in queue) reached[[name]] <- TRUE
  while (length(queue) > 0L) {
    name <- queue[[1L]]
    queue <- queue[-1L]
    for (i in users[[name]]) {
      if (touched[[i]]) next
      touched[[i]] <- TRUE
      if (units[[i]]$module_fn) next
      for (new in units[[i]]$defines) {
        if (is.null(reached[[new]])) {
          reached[[new]] <- TRUE
          queue <- c(queue, new)
        }
      }
    }
  }
  which(touched)
}

suite_name <- function(file) sub("[.]test[.]mjs$", "", basename(file))

#' The browser suites a change reaches
#'
#' @param root The checkout.
#' @param changed Every changed path, as the diff gives them.
#' @param base_dir Optional directory holding the earlier text of changed
#'   files, at the same relative paths. A changed file with no earlier text
#'   there changed whole.
#' @param wide The most suites shared code may reach, beyond the changed
#'   pages' own, before the suites that visit many pages stand in for them.
#' @param tour_pages The most pages of the navigation bar a suite may drive
#'   and still be selected by reach.
#' @return A list: `suites` (the suites to run), `reports` ("all" when the
#'   report tour is one of the suites standing in, and is run whole, else
#'   "smoke") and `why` (reasons, a line each).
suite_reach <- function(root, changed, base_dir = NULL, wide = SUITE_REACH_WIDE, tour_pages = SUITE_TOUR_PAGES) {
  suite_files <- sort(list.files(file.path(root, "tests", "e2e"), "[.]test[.]mjs$"))
  if (length(suite_files) == 0L) suite_stop("no suite under ", file.path(root, "tests", "e2e"))
  suite_text <- lapply(stats::setNames(file.path(root, "tests", "e2e", suite_files), suite_name(suite_files)),
                       function(file) paste(readLines(file, warn = FALSE), collapse = "\n"))
  suite_words <- lapply(suite_text, reach_tokens)

  code <- c(reach_r_files(root, "R"),
            Filter(function(path) file.exists(file.path(root, path)), c("global.R", "server.R", "ui.R")))
  texts <- reach_read(root, code)
  units <- unlist(lapply(names(texts), function(path) suite_units(path, texts[[path]])), recursive = FALSE)
  unit_file <- vapply(units, `[[`, character(1), "file")
  is_module_file <- grepl("^R/modules/", unit_file)

  # Where each module function lives, and the ids each file's are mounted with.
  module_fns <- unlist(lapply(Filter(function(u) u$module_fn, units), function(u) {
    stats::setNames(rep(u$file, length(u$defines)), u$defines)
  }))
  mounted <- do.call(rbind, lapply(which(!is_module_file), function(i) {
    found <- units[[i]]$mounts
    found <- found[found$fn %in% names(module_fns), , drop = FALSE]
    if (nrow(found) == 0L) return(NULL)
    data.frame(unit = i, file = unname(module_fns[found$fn]), id = found$id, stringsAsFactors = FALSE)
  }))
  if (is.null(mounted)) mounted <- data.frame(unit = integer(), file = character(), id = character())
  # A module file's ids: those it is mounted with in ui.R and server.R, and
  # for a module mounted inside another the ids of the module that mounts it.
  module_files <- unique(unname(module_fns))
  mounting_units <- lapply(stats::setNames(nm = module_files), function(file) {
    fns <- names(module_fns)[module_fns == file]
    which(vapply(units, function(u) u$file != file && any(fns %in% u$uses), logical(1)))
  })
  written_ids <- lapply(split(mounted$id, mounted$file), unique)
  ids_of <- function(file, seen = character()) {
    above <- setdiff(unique(unit_file[mounting_units[[file]]]), c(file, seen))
    above <- above[grepl("^R/modules/", above)]
    unique(c(written_ids[[file]], unlist(lapply(above, ids_of, seen = c(seen, file)), use.names = FALSE)))
  }
  page_ids <- lapply(stats::setNames(nm = module_files), ids_of)
  page_ids <- page_ids[lengths(page_ids) > 0L]

  # The ids `server` reads or sets: what a string in a page of `ui` is
  # checked against, so that a label or a column name is no id.
  known_ids <- unique(unlist(lapply(units[unit_file == "server.R"], `[[`, "accessors")))
  unit_ids <- function(u) {
    if (u$kind == "server") union(u$accessors, intersect(u$strings, known_ids))
    else if (u$kind == "page") intersect(u$strings, known_ids)
    else character()
  }

  # Which suites drive each mounted id, and each id of `server`: read once.
  suite_names <- names(suite_text)
  mount_suites <- lapply(stats::setNames(nm = unique(mounted$id)), function(id) {
    suite_names[vapply(suite_text, function(text) {
      grepl(paste0("(^|[^A-Za-z0-9_])", id, "-"), text, perl = TRUE)
    }, logical(1))]
  })
  id_suites <- new.env(parent = emptyenv())
  for (suite in suite_names) {
    for (id in intersect(suite_words[[suite]], known_ids)) id_suites[[id]] <- c(id_suites[[id]], suite)
  }
  # The suites of some units: of the pages their module files are, of the
  # modules they mount (a page handed other arguments is a changed page), and
  # of the ids they name.
  suites_of <- function(found) {
    files <- unique(vapply(found[vapply(found, function(u) grepl("^R/modules/", u$file), logical(1))],
                           `[[`, character(1), "file"))
    mounts <- unlist(lapply(found[!vapply(found, function(u) grepl("^R/modules/", u$file), logical(1))], function(u) {
      u$mounts$id[u$mounts$fn %in% names(module_fns)]
    }), use.names = FALSE)
    ids <- unique(unlist(lapply(found, unit_ids)))
    sort(unique(c(unlist(mount_suites[union(unlist(page_ids[files], use.names = FALSE), mounts)], use.names = FALSE),
                  unlist(lapply(ids, function(id) id_suites[[id]]), use.names = FALSE))))
  }

  # The page of the navigation bar each module file is on: the page of `ui`
  # that mounts it, or that mounts a module file that does.
  is_page <- vapply(units, function(u) u$kind == "page", logical(1))
  page_of <- function(file, seen = character()) {
    if (file %in% seen) return(character())
    by <- mounting_units[[file]]
    direct <- by[is_page[by]]
    above <- unique(unit_file[by[!is_page[by]]])
    above <- above[grepl("^R/modules/", above)]
    unique(c(vapply(units[direct], `[[`, character(1), "label"),
             unlist(lapply(above, page_of, seen = c(seen, file)), use.names = FALSE)))
  }
  file_pages <- lapply(stats::setNames(nm = names(page_ids)), page_of)

  # A tour: a suite that drives more pages of the navigation bar than
  # SUITE_TOUR_PAGES.
  pages_driven <- lapply(stats::setNames(nm = suite_names), function(suite) {
    by_module <- names(page_ids)[vapply(page_ids, function(ids) {
      any(vapply(mount_suites[ids], function(found) suite %in% found, logical(1)))
    }, logical(1))]
    by_page <- vapply(units[is_page], function(u) any(unit_ids(u) %in% suite_words[[suite]]), logical(1))
    unique(c(unlist(file_pages[by_module], use.names = FALSE),
             vapply(units[is_page][by_page], `[[`, character(1), "label")))
  })
  tours <- suite_names[lengths(pages_driven) > tour_pages]
  left_out <- c(tours, SUITE_NOT_BY_REACH)

  why <- character()
  direct <- character()
  through <- character()
  toured <- character()
  for (path in changed) {
    in_code <- path %in% code
    before_file <- if (!is.null(base_dir)) file.path(base_dir, path)
    had <- !is.null(before_file) && file.exists(before_file)
    if (!in_code && !had) next
    now <- units[unit_file == path]
    before <- if (had) suite_units(path, readLines(before_file, warn = FALSE))
    now_text <- vapply(now, `[[`, character(1), "text")
    before_text <- vapply(before %||% list(), `[[`, character(1), "text")
    changed_now <- if (had) now[!now_text %in% before_text] else now
    gone <- (before %||% list())[!before_text %in% now_text]
    if (length(changed_now) + length(gone) == 0L) {
      why <- c(why, paste0(path, ": no statement's code changed"))
      next
    }
    own <- suites_of(c(changed_now, gone))
    # A page no suite of its own reads, and a many-page suite does: that
    # suite is the page's test (the report tour is the only test of
    # Headcount), so it runs, the one that visits most pages.
    only_toured <- intersect(setdiff(own, SUITE_NOT_BY_REACH), tours)
    own <- setdiff(own, left_out)
    if (length(own) == 0L && length(only_toured) > 0L) {
      own <- only_toured[order(-lengths(pages_driven[only_toured]), only_toured)][[1]]
      toured <- union(toured, own)
      why <- c(why, paste0(path, ": ", own, " (no suite of its own reads it)"))
      direct <- union(direct, own)
      own_said <- TRUE
    } else {
      own_said <- FALSE
    }
    seeds <- unlist(lapply(c(changed_now, gone), function(u) if (u$module_fn) character() else u$defines))
    touched <- units[suite_touched(units, seeds)]
    carried <- setdiff(suites_of(touched), c(own, left_out))
    direct <- union(direct, own)
    through <- union(through, carried)
    if (length(own) > 0L && !own_said) why <- c(why, paste0(path, ": ", paste(own, collapse = " ")))
    if (length(carried) > 0L) {
      named <- unique(unlist(lapply(c(changed_now, gone), `[[`, "defines")))
      why <- c(why, paste0(path, ": ", paste(carried, collapse = " "), " (through ",
                           paste(utils::head(named, 3L), collapse = ", "),
                           if (length(named) > 3L) sprintf(" and %d more", length(named) - 3L), ")"))
    }
    if (length(own) + length(carried) == 0L) why <- c(why, paste0(path, ": no suite drives what it reaches"))
  }
  through <- setdiff(through, direct)
  reports <- if ("reports-smoke" %in% toured) "all" else "smoke"
  suites <- sort(union(direct, through))
  if (length(through) > wide) {
    # The many-page suites, the one that visits most pages first, each kept
    # when it visits a page those before it do not.
    stand_ins <- character()
    visited <- character()
    for (tour in tours[order(-lengths(pages_driven[tours]), tours)]) {
      if (length(setdiff(pages_driven[[tour]], visited)) == 0L) next
      stand_ins <- c(stand_ins, tour)
      visited <- union(visited, pages_driven[[tour]])
    }
    # A reached suite still runs when one of its pages is visited by none of
    # them, and when which pages it reads is not known.
    stood_for <- through[vapply(pages_driven[through], function(pages) {
      length(pages) > 0L && all(pages %in% visited)
    }, logical(1))]
    if (length(stood_for) > 0L) {
      suites <- sort(unique(c(direct, setdiff(through, stood_for), stand_ins)))
      if ("reports-smoke" %in% stand_ins) reports <- "all"
      why <- c(why, sprintf("shared code reaches %d more suites: %s %s in for %s", length(through),
                            paste(stand_ins, collapse = " "), if (length(stand_ins) == 1L) "stands" else "stand",
                            paste(stood_for, collapse = " ")))
    }
  }
  idle <- setdiff(tours, suites)
  if (length(idle) > 0L) {
    why <- c(why, paste0("visits many pages, not selected by reach: ", paste(sort(idle), collapse = " ")))
  }
  list(suites = suites, reports = reports, why = why)
}

suite_reach_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  root <- "."
  base_dir <- NULL
  every <- FALSE
  changed <- character()
  i <- 1L
  while (i <= length(args)) {
    if (args[[i]] %in% c("--root", "--base-dir")) {
      if (i == length(args)) suite_stop(args[[i]], " takes a directory")
      if (args[[i]] == "--root") root <- args[[i + 1L]] else base_dir <- args[[i + 1L]]
      i <- i + 2L
    } else if (args[[i]] == "--every") {
      every <- TRUE
      i <- i + 1L
    } else if (startsWith(args[[i]], "--")) {
      suite_stop("unknown option ", args[[i]])
    } else {
      changed <- c(changed, args[[i]])
      i <- i + 1L
    }
  }
  changed <- unique(changed)
  if (length(changed) == 0L) suite_stop("give the changed paths")
  answer <- if (every) suite_reach(root, changed, base_dir, wide = Inf, tour_pages = Inf)
            else suite_reach(root, changed, base_dir)
  cat("SUITES", if (length(answer$suites) > 0L) paste0(" ", paste(answer$suites, collapse = " ")), "\n", sep = "")
  cat("REPORTS ", answer$reports, "\n", sep = "")
  cat(paste0("  ", answer$why, "\n"), sep = "")
}

if (sys.nframe() == 0L) suite_reach_main()
