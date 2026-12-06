#!/usr/bin/env Rscript
# Degree compiler: print each catalog interpretation as draft board rows beside
# its hand-built board, and with --write, publish the compiled boards. No model
# or network calls. See docs/developers/catalog-normalization.md.
#
# Rscript --vanilla scripts/compile-degree-interpretations.R --root REVIEW_ROOT [--analysis DIR [--write]] [--institution ID]
#   REVIEW_ROOT  the prepared packets (scripts/normalize-degree-catalog.R prepare --output)
#   DIR          a catalog analysis from extractor 1.4.0 or later: with it, each
#                reading is also assembled into a draft board and placed beside
#                the hand-built board, semester by semester
#   --write      replace institution/<id>/degree_drafts/ with every compiled board.
#                Each takes the place of the hand-built board for its program on
#                the page (labelled a draft until its reading is signed off); the
#                hand-built files are not touched. A program with no hand-built
#                board is written when degree_reading_catalogs.csv gives its
#                catalog row, and joins the degree list. Each reading must be
#                staged in REVIEW_ROOT (scripts/normalize-degree-catalog.R stage).
#                Every latest reading's open questions, board or not, are
#                written beside the boards (degree_reading_questions.csv) with
#                their passages and the write-up of each issue (the reading's
#                triage), and the catalog's words behind each issue
#                (degree_reading_quotes.csv): Pathways > Catalog Issues. So is
#                every issue an earlier reading raised that the status table
#                (catalog_interpretations/catalog_issue_status.csv) names, and
#                the table is checked against the readings.
args <- commandArgs(trailingOnly = TRUE)
usage <- "Usage: Rscript --vanilla scripts/compile-degree-interpretations.R --root REVIEW_ROOT [--analysis DIR [--write]] [--institution ID]"
if (!length(args) || args[1] %in% c("--help", "-h")) { cat(usage, "\n"); quit(status = 0) }
write <- "--write" %in% args; args <- setdiff(args, "--write")
opts <- list()
while (length(args)) {
  if (!args[1] %in% c("--root", "--analysis", "--institution") || args[1] %in% names(opts) || length(args) < 2L) stop(usage, call. = FALSE)
  opts[[args[1]]] <- args[2]; args <- args[-c(1L, 2L)]
}
if (is.null(opts[["--root"]]) || (write && is.null(opts[["--analysis"]]))) stop(usage, call. = FALSE)
script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
base <- normalizePath(file.path(dirname(script), ".."))
cedar_base_dir <- base
cedar_data_dir <- file.path(base, "data")
cedar_output_dir <- file.path(base, "output")
suppressPackageStartupMessages(library(dplyr))
if (!is.null(opts[["--institution"]])) Sys.setenv(CEDAR_INSTITUTION = opts[["--institution"]])
source(file.path(base, "R/trunk/load-funcs.R")); load_funcs(base, modules = FALSE)

root <- normalizePath(opts[["--root"]], mustWork = TRUE)
keys <- basename(list.dirs(file.path(root, "programs"), recursive = FALSE))
packets <- lapply(stats::setNames(keys, keys), function(key) load_catalog_normalization_program(root, key)$packet)
# A program can have packets prepared under several schemas; each reading names
# its unit, and the program unit's key picks the packet it was read from.
packet_units <- vapply(packets, function(p) {
  own <- Filter(function(u) startsWith(u$request$documents[[1]]$id, "programs:"), p$units)
  if (length(own) != 1L) stop("Packet ", p$program_id, " has no single program unit")
  own[[1]]$key
}, "")
if (!is.null(opts[["--analysis"]])) {
  rule_nodes <- utils::read.csv(file.path(normalizePath(opts[["--analysis"]], mustWork = TRUE), "rule-nodes.csv"),
                                colClasses = "character", check.names = FALSE)
  # A program with no math course of its own plans each start's preparation
  # only, as most such hand-built boards do; the area is a Gen Ed card.
  general_routes <- degree_general_math_routes(CEDAR_DEGREE_ROADMAPS)
}
# The Gen Ed areas a reading's pools can name (degree_reading_gen_ed_pools()).
shared_rules <- load_degree_shared_requirements(CEDAR_DEGREE_CATALOG, cedar_institution_dir())
gen_ed_areas <- if (!is.null(shared_rules)) degree_shared_gen_ed_areas(shared_rules)
profiled <- if (!is.null(shared_rules)) vapply(shared_rules$bundle$profiles, function(p) p$catalog_id, "")
readings <- list.files(file.path(cedar_institution_dir(), "catalog_interpretations"), "\\.json$", recursive = TRUE, full.names = TRUE)
# A program with a reading and no hand-built board takes its catalog row (names,
# Banner program codes) from degree_reading_catalogs.csv; an institution with
# no such file has none.
reading_catalogs <- if (file.exists(file.path(cedar_institution_dir(), "degree_reading_catalogs.csv"))) {
  read_institution_file("degree_reading_catalogs", cedar_institution_dir())
} else {
  CEDAR_DEGREE_CATALOG$catalogs[0, ]
}
both <- intersect(reading_catalogs$catalog_id, CEDAR_DEGREE_CATALOG$catalogs$catalog_id)
if (length(both)) stop("degree_reading_catalogs.csv repeats a hand-built board's catalog id: ", paste(both, collapse = ", "))
boards <- list(); manifest <- list(); questions <- list(); quotes <- list()
if (!length(readings)) stop("No catalog interpretations under ", file.path(cedar_institution_dir(), "catalog_interpretations"))
# Earlier versions are kept for the record; each program compiles from its latest.
versions <- do.call(rbind, lapply(readings, function(path) {
  r <- read_source_json(path); data.frame(path = path, program_id = r$program_id, version = as.numeric(r$version))
}))
readings <- versions$path[versions$version == stats::ave(versions$version, versions$program_id, FUN = max)]
if (anyDuplicated(versions$program_id[versions$path %in% readings])) stop("Two readings share a program's latest version")

# A reading's packet, its board's catalog row ids, and its open items with the
# catalog's words behind them, as Catalog Issues lists them.
reading_packet <- function(reading, path) {
  key <- names(packet_units)[packet_units == reading$unit_key]
  if (length(key) != 1L) stop("No single prepared packet for ", basename(path), " (unit ", reading$unit_key, ")")
  list(key = key, packet = packets[[key]])
}
reading_boards <- function(reading, path) {
  board <- CEDAR_DEGREE_CATALOG$catalogs$catalog_id[grepl(reading$program_id, CEDAR_DEGREE_CATALOG$catalogs$source_url, fixed = TRUE)]
  listed <- reading_catalogs$catalog_id[grepl(reading$program_id, reading_catalogs$source_url, fixed = TRUE)]
  if (length(board) > 1L || length(listed) > 1L) stop("Several catalog rows name the program page of ", basename(path))
  list(board = board, listed = listed)
}
relative_path <- function(path) sub(paste0("^", normalizePath(cedar_institution_dir()), "/"), "", normalizePath(path))
reading_issue_rows <- function(reading, path, packet, open) {
  ids <- reading_boards(reading, path)
  list(questions = data.frame(reading = relative_path(path),
         reading_file_sha256 = degree_reading_file_sha256(path), program_id = reading$program_id, program_title = trimws(packet$title),
         catalog_url = degree_packet_program_record(packet)$catalog_url, catalog_id = c(ids$board, ids$listed, "")[1], open),
       quotes = data.frame(program_id = reading$program_id, reading = relative_path(path), degree_reading_quote_rows(reading, packet, open)))
}

for (path in readings) {
  reading <- read_source_json(path)
  found <- reading_packet(reading, path)
  key <- found$key; packet <- found$packet
  compiled <- compile_degree_interpretation(reading$proposal, degree_packet_course_facts(packet))
  ids <- reading_boards(reading, path)
  board <- ids$board; listed <- ids$listed
  comparison <- if (length(board) == 1L) compare_compiled_degree(compiled, CEDAR_DEGREE_ROADMAPS, board)
  cat(format_compiled_degree_preview(packet$title, compiled, comparison), "\n\n")
  # Every latest reading's open items, board or not, for the Catalog Issues page.
  open <- degree_reading_question_rows(reading, packet)
  if (any(!open$sorted)) {
    cat("Not sorted:", packet$title, "has", sum(!open$sorted), "open items its triage does not name:",
        paste(open$item[!open$sorted], collapse = ", "), "\n\n")
  }
  if (nrow(open)) {
    rows <- reading_issue_rows(reading, path, packet, open)
    questions[[path]] <- rows$questions
    quotes[[path]] <- rows$quotes
  }
  if (write && length(board) + length(listed) == 0L) {
    cat("Not written:", packet$title, "has no hand-built board and no row in degree_reading_catalogs.csv.\n\n")
  }
  if (is.null(opts[["--analysis"]]) || length(board) + length(listed) == 0L) next
  courses <- degree_packet_course_facts(packet)
  # The draft takes its hand-built board's catalog id, and replaces that board on
  # the page; a program with none takes its degree_reading_catalogs.csv row. Its
  # notes say what the draft leaves out: the hand-built board's describe another
  # board. Whether it is a draft is read at startup (degree_board_review_status()),
  # never stored here, where it would outlast the sign-off.
  if (length(board) == 1L) {
    row <- CEDAR_DEGREE_CATALOG$catalogs[CEDAR_DEGREE_CATALOG$catalogs$catalog_id == board, ]
    row$notes <- ""
  } else {
    board <- listed
    row <- reading_catalogs[reading_catalogs$catalog_id == board, ]
  }
  # A board with no shared-rules profile gets no Gen Ed cards, so its reading
  # may name no Gen Ed pools.
  gen_ed_pools <- degree_reading_gen_ed_pools(reading, compiled, if (board %in% profiled) gen_ed_areas)
  draft <- assemble_compiled_degree_board(compiled, courses, degree_packet_program_facts(packet),
    degree_course_requisites(rule_nodes, courses), row, CEDAR_DEGREE_ROADMAPS, CEDAR_DEGREE_CATALOG$evidence, general_routes,
    degree_course_conditions(rule_nodes, courses), reading$proposal, gen_ed_pools)
  for (math in c("calculus", "intermediate")) {
    placed <- build_degree_roadmap(draft$catalog, draft$roadmaps, row$catalog_id, math, "composition")
    hand <- if (!is.null(comparison)) build_degree_roadmap(CEDAR_DEGREE_CATALOG, CEDAR_DEGREE_ROADMAPS, board, math, "composition")
    cat(format_degree_board_comparison(packet$title, math, placed, hand, draft$held), "\n\n")
  }
  if (write) {
    boards[[board]] <- draft
    manifest[[board]] <- data.frame(catalog_id = board, program_id = reading$program_id,
      reading = sub(paste0("^", normalizePath(cedar_institution_dir()), "/"), "", normalizePath(path)), packet_key = key,
      unit_key = reading$unit_key, proposal_key = degree_reading_proposal_key(root, load_catalog_normalization_program(root, key), reading),
      reading_sha256 = source_sha256(source_json_bytes(reading$proposal)), analysis = basename(normalizePath(opts[["--analysis"]])),
      compiled_on = format(Sys.Date()))
  }
}
if (write) {
  dir <- file.path(cedar_institution_dir(), "degree_drafts")
  open <- do.call(rbind, questions)
  # And every program whose catalog page states its degree total two ways,
  # read or not, from the analysis the boards were compiled against.
  analysis_dir <- normalizePath(opts[["--analysis"]], mustWork = TRUE)
  issues <- utils::read.csv(file.path(analysis_dir, "source-issues.csv"), colClasses = "character", check.names = FALSE)
  landing <- catalog_capture_manifest(dirname(analysis_dir), verify_sources = FALSE)$settings$source$landing_url
  totals <- catalog_total_conflict_questions(issues, landing)
  # Each total quoted in the page's own words, from the analysis's records.
  records <- lapply(readLines(file.path(analysis_dir, "records.jsonl"), warn = FALSE), jsonlite::fromJSON, simplifyVector = FALSE)
  # A reading that already asks about the scan's two totals takes its row into that issue.
  joined <- join_catalog_total_conflicts(open, totals, catalog_total_conflict_quotes(records, totals, landing))
  # Every issue an earlier reading raised that the status table names stays
  # listed, from that reading; the table is checked against the readings.
  status <- read_catalog_issue_status(file.path(cedar_institution_dir(), "catalog_interpretations"))
  latest_paths <- vapply(readings, relative_path, "")
  earlier <- lapply(setdiff(unique(status$reading[nzchar(status$reading)]), latest_paths), function(relative) {
    path <- file.path(cedar_institution_dir(), relative)
    if (!file.exists(path)) stop("catalog_issue_status.csv names a reading that does not exist: ", relative)
    reading <- read_source_json(path)
    packet <- reading_packet(reading, path)$packet
    reading_issue_rows(reading, path, packet, degree_reading_question_rows(reading, packet))
  })
  spec <- CATALOG_ISSUE_ITEM_COLUMNS
  earlier_questions <- do.call(rbind, c(list(joined$questions[0, spec]), lapply(earlier, function(e) e$questions[spec])))
  earlier_quotes <- do.call(rbind, c(list(joined$quotes[0, ]), lapply(earlier, function(e) e$quotes[names(joined$quotes)])))
  kept <- carry_catalog_issues(status, joined$questions, earlier_questions, earlier_quotes)
  write_degree_drafts(boards, do.call(rbind, manifest), dir, CEDAR_DEGREE_CATALOG$evidence, kept$questions,
                      rbind(do.call(rbind, quotes), joined$quotes, kept$quotes))
  issues_n <- length(unique(paste(kept$questions$program_id, kept$questions$reading, kept$questions$issue)))
  cat("Wrote", length(boards), "compiled boards and", nrow(open), "open questions from", length(questions),
      "readings, and", nrow(totals), "degree totals the catalog states two ways, to", dir, "\n")
  cat("Together they are", issues_n, "issues:", sum(nzchar(joined$questions$reading) & joined$questions$item == "total"),
      "of the scan's totals are asked in a reading too;", sum(!kept$questions$still_open & kept$questions$item == kept$questions$issue),
      "were raised by an earlier reading and are kept by the status table.\n")
}
