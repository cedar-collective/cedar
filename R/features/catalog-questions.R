# Catalog Issues: every place the institution's catalog is unclear or
# contradicts itself, as CEDAR's readings found them, each with the catalog's
# own words and where it stands, on one page and as a document.
#
# A reading asks what the catalog leaves unclear: its questions and its
# unresolved rules, each citing a passage, and its triage writes each issue
# up for a reader new to the catalog (degree_reading_triage()).
# scripts/compile-degree-interpretations.R --write lists them for every latest
# reading, board or not, in degree_drafts/degree_reading_questions.csv, with
# the catalog's words behind each issue in degree_reading_quotes.csv. Where
# each issue stands is the status table beside the readings
# (catalog_interpretations/catalog_issue_status.csv, read_catalog_issue_status()):
# an issue CEDAR has settled stays listed, drawn from the reading that raised
# it (carry_catalog_issues()). read_degree_drafts() reads all three.
# catalog_issue_rows() makes one row per issue for Admin > Catalog Issues
# (R/modules/catalog-issues.R), and format_catalog_issues() is the same list
# as text.

CATALOG_QUESTION_NOT_SORTED <- "Not sorted yet"

# An issue's items as the compile builds them: the written file's columns but
# `still_open`, which carry_catalog_issues() adds.
CATALOG_ISSUE_ITEM_COLUMNS <- setdiff(CEDAR_CONFIG_FILE_SPECS$degree_reading_questions, "still_open")

#' The programs whose catalog page states the degree's total two ways, as open items
#'
#' The catalog scan flags a program whose Degree Hours field disagrees with a
#' total printed on its own page (`catalog_credit_conflict_rows()`, saved in
#' the analysis's `source-issues.csv`). Each is an item for the catalog to
#' settle, whether or not CEDAR has read the program, so it names no reading:
#' `reading`, `reading_file_sha256`, `catalog_id` and `block_id` are empty.
#' These were the one flag of the retired Extraction diagnostics tab worth
#' acting on.
#'
#' @param issues The analysis's `source-issues.csv`, as character columns.
#' @param landing_url The catalog's landing page, from the capture's settings.
#' @return The `CATALOG_ISSUE_ITEM_COLUMNS`, one row per flagged program.
catalog_total_conflict_questions <- function(issues, landing_url) {
  absent <- setdiff(c("issue", "entity", "title", "detail"), names(issues))
  if (length(absent)) stop("[catalog-questions.R] source-issues.csv lacks: ", paste(absent, collapse = ", "))
  if (length(landing_url) != 1L || !nzchar(landing_url)) stop("[catalog-questions.R] The capture names no catalog landing page")
  rows <- issues[issues$issue == "total_credit_conflict", , drop = FALSE]
  pattern <- "^Conflicting total-credit mentions on this program's own captured page \u2014 (.+)\\. This flag does not say which number is correct"
  odd <- !grepl(pattern, rows$detail, perl = TRUE) | !startsWith(rows$entity, "programs:")
  if (any(odd)) stop("[catalog-questions.R] A total-credit flag is not in the analyser's form: ", rows$entity[odd][1])
  totals <- gsub(" \\(/[^)]*\\)", "", sub(paste0(pattern, ".*$"), "\\1", rows$detail, perl = TRUE))
  totals <- gsub("(structured field)", "field", totals, fixed = TRUE)
  pid <- sub("^programs:", "", rows$entity)
  question <- "The catalog gives this degree two totals. Which is right?"
  data.frame(reading = rep("", nrow(rows)), reading_file_sha256 = "", program_id = pid, program_title = rows$title,
    catalog_url = paste0(sub("#.*$", "", landing_url), "#/programs/", pid), catalog_id = "",
    item = "total", kind = "total", label = "Degree total", question = question, block_id = "",
    section = "Total credits", passage = totals, issue = "total",
    headline = "The catalog gives this degree two totals", problem = "numbers",
    why = "Students can't tell how many credits the degree takes.", on_map = "", stringsAsFactors = FALSE)[
      CATALOG_ISSUE_ITEM_COLUMNS]
}

#' The catalog's own words behind each degree total the scan flags
#'
#' The Degree Hours field under its heading, and every total-credit line the
#' program's sections print, in the section's words ("Grand Total Credits:
#' 122 - 127", as the page has it, where the scan's flag reads "122-127").
#' Each is on the program's page.
#'
#' @param records The analysis's records (`records.jsonl`, parsed).
#' @param totals `catalog_total_conflict_questions()` output.
#' @param landing_url The catalog's landing page, from the capture's settings.
#' @return Data frame: `program_id`, `section`, `quote`, `quote_kind` (the
#'   field, then the passages) and `catalog_url`, in the page's order.
catalog_total_conflict_quotes <- function(records, totals, landing_url) {
  programs <- Filter(function(r) identical(r$kind, "programs") && r$pid %in% totals$program_id, records)
  found <- vapply(programs, function(r) r$pid, "")
  missing <- setdiff(totals$program_id, found)
  if (length(missing) || anyDuplicated(found)) {
    stop("[catalog-questions.R] The analysis holds no single record for a program the scan flags: ", paste(c(missing, found[duplicated(found)]), collapse = ", "))
  }
  do.call(rbind, lapply(programs, function(r) {
    url <- paste0(sub("#.*$", "", landing_url), "#/programs/", r$pid)
    lines <- do.call(rbind, lapply(r$sections, function(section) {
      said <- catalog_credit_mentions_in_text(section$text)
      if (!length(said)) return(NULL)
      data.frame(section = section$label, quote = vapply(said, function(m) m$text, ""), quote_kind = "passage")
    }))
    field <- data.frame(section = CATALOG_RECORD_FIELDS$degreeHours$heading, quote = r$degree_hours, quote_kind = "field")
    data.frame(program_id = r$pid, rbind(field, lines), catalog_url = url)
  }))
}

#' The catalog scan's degree totals, joined to the readings that ask about them
#'
#' A reading may already ask about the two totals the scan flags for its
#' program: its triage marks that issue `scan_total`. The scan's row then
#' joins the issue (its reading, its lead, no write-up of its own) rather than
#' standing as a second card for the same problem. Every scan row's totals are
#' quoted under its issue.
#'
#' @param questions Every reading's items, the compile's rows
#'   (`degree_reading_question_rows()` with the reading's columns), with `scan_total`.
#' @param totals `catalog_total_conflict_questions()` output.
#' @param total_quotes `catalog_total_conflict_quotes()` output: the catalog's
#'   words behind each scan row, quoted under its issue.
#' @return List: `questions` (the readings' items, then the scan's rows, the
#'   `CATALOG_ISSUE_ITEM_COLUMNS`) and `quotes` (the scan's rows'
#'   `degree_reading_quotes`). A reading that marks the scan's total for a
#'   program the scan does not flag stops.
join_catalog_total_conflicts <- function(questions, totals, total_quotes) {
  marked <- questions[questions$scan_total, , drop = FALSE]
  unflagged <- setdiff(marked$program_id, totals$program_id)
  if (length(unflagged)) {
    stop("[catalog-questions.R] A reading marks the catalog scan's degree total, but the scan flags no total for: ",
         paste(marked$reading[marked$program_id %in% unflagged], collapse = ", "))
  }
  at <- match(totals$program_id, marked$program_id)
  joined <- !is.na(at)
  totals$reading[joined] <- marked$reading[at[joined]]
  totals$reading_file_sha256[joined] <- marked$reading_file_sha256[at[joined]]
  totals$catalog_id[joined] <- marked$catalog_id[at[joined]]
  totals$issue[joined] <- marked$item[at[joined]]
  totals[joined, c("headline", "problem", "why", "on_map")] <- ""
  spec <- CATALOG_ISSUE_ITEM_COLUMNS
  said <- total_quotes[total_quotes$program_id %in% totals$program_id, , drop = FALSE]
  at <- match(said$program_id, totals$program_id)
  list(questions = rbind(as.data.frame(questions)[spec], totals[spec]),
       quotes = data.frame(program_id = said$program_id, reading = totals$reading[at], issue = totals$issue[at],
                           block_id = "", section = said$section, quote = said$quote, quote_kind = said$quote_kind,
                           catalog_url = said$catalog_url))
}

#' The status table: where each decided catalog issue stands
#'
#' One row per issue whose status was decided, beside the readings
#' (`CEDAR_CONFIG_FILE_SPECS$catalog_issue_status`). Each set code is a
#' recorded code of `CATALOG_ISSUE_CEDAR_STATUSES` or
#' `CATALOG_ISSUE_CATALOG_STATUSES` with its note; a row sets at least one,
#' names its issue once, and gives the day it was decided. Only "not an issue"
#' may be said of the catalog scan's degree total for a program CEDAR has not
#' read (`reading` ""): CEDAR has no reading of it to settle.
#'
#' @param dir The readings' folder (`institution/<id>/catalog_interpretations`).
#' @return The table, every column text; every problem stops it at once.
read_catalog_issue_status <- function(dir) {
  status <- read_institution_file("catalog_issue_status", dir)
  cedar <- CATALOG_ISSUE_CEDAR_STATUSES$code[CATALOG_ISSUE_CEDAR_STATUSES$recorded]
  catalog <- CATALOG_ISSUE_CATALOG_STATUSES$code[CATALOG_ISSUE_CATALOG_STATUSES$recorded]
  row <- function(i) paste0(status$program_id[i], " ", status$issue[i])
  problems <- c(
    if (!all(status$cedar_status %in% c("", cedar))) paste0("cedar_status must be empty or one of ", paste(cedar, collapse = ", ")),
    if (!all(status$catalog_status %in% c("", catalog))) paste0("catalog_status must be empty or one of ", paste(catalog, collapse = ", ")),
    vapply(which(!nzchar(status$cedar_status) & !nzchar(status$catalog_status)), function(i) paste0(row(i), ": sets no status"), ""),
    vapply(which(nzchar(status$cedar_status) != nzchar(status$cedar_note)), function(i) paste0(row(i), ": a CEDAR status and its note come together"), ""),
    vapply(which(nzchar(status$catalog_status) != nzchar(status$catalog_note)), function(i) paste0(row(i), ": a catalog status and its note come together"), ""),
    vapply(which(is.na(as.Date(status$decided, "%Y-%m-%d")) | !grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", status$decided)),
           function(i) paste0(row(i), ": decided must be a day, YYYY-MM-DD"), ""),
    vapply(which(!nzchar(status$reading) & status$cedar_status == "resolved"),
           function(i) paste0(row(i), ": CEDAR has no reading of the program, so it cannot have resolved its degree total"), ""),
    if (anyDuplicated(paste(status$program_id, status$reading, status$issue))) "an issue is named twice")
  if (length(problems)) stop("[catalog-questions.R] ", file.path(dir, "catalog_issue_status.csv"), ": ", paste(problems, collapse = "; "))
  status
}

#' The status table checked against the issues it names
#'
#' Each row names an issue the list holds. "Resolved" says what CEDAR's map
#' does, so it must agree with the reading: an issue CEDAR resolved is no
#' longer open in the program's latest reading (the reading is revised in the
#' same change). "Not an issue" only takes a flag off the list, and the reading
#' may still hold it. An issue the latest reading no longer leaves open has
#' been marked one or the other, so it is not left open on the page.
#'
#' @param status `read_catalog_issue_status()`.
#' @param questions The compiled issues' items, with `still_open` (TRUE for
#'   an item of a latest reading or the scan, FALSE for one an earlier reading
#'   raised).
#' @return Problems, as text; none when the two agree.
catalog_issue_status_problems <- function(status, questions) {
  lead <- questions[questions$item == questions$issue, , drop = FALSE]
  at <- match(paste(status$program_id, status$reading, status$issue), paste(lead$program_id, lead$reading, lead$issue))
  row <- function(i) paste0(status$program_id[i], " ", if (nzchar(status$reading[i])) paste0(status$reading[i], " "), status$issue[i])
  open <- as.logical(lead$still_open[at])
  decided <- nzchar(status$cedar_status)
  c(vapply(which(is.na(at)), function(i) paste0(row(i), ": the list holds no such issue (recompile the maps, or correct the row)"), ""),
    vapply(which(!is.na(at) & open & status$cedar_status == "resolved"),
           function(i) paste0(row(i), ": marked resolved, but the reading still leaves it open: revise the reading in the same change"), ""),
    vapply(which(!is.na(at) & !open & !decided),
           function(i) paste0(row(i), ": the program's latest reading no longer leaves it open: mark it resolved or not an issue"), ""))
}

#' The issues earlier readings raised that the status table names, carried into the list
#'
#' A resolved issue stays on the page after its reading is revised: its items
#' and quotes come from the reading that raised it. An issue carried forward
#' must not still be open in the program's latest reading under the same key
#' and passage, which would list it twice.
#'
#' @param status `read_catalog_issue_status()`.
#' @param latest The latest readings' items and the scan's (the compile's
#'   `degree_reading_questions` rows).
#' @param earlier The items of the earlier readings the status table names
#'   (`degree_reading_question_rows()` with the reading's columns), and
#'   `earlier_quotes` their quotes.
#' @return List: `questions` (`latest`, then the carried issues' items, with
#'   `still_open`) and `quotes` (the carried issues' quotes). Any problem stops.
carry_catalog_issues <- function(status, latest, earlier, earlier_quotes) {
  named <- paste(status$program_id, status$reading, status$issue)
  carried <- earlier[paste(earlier$program_id, earlier$reading, earlier$issue) %in% named, , drop = FALSE]
  latest$still_open <- rep(TRUE, nrow(latest))
  carried$still_open <- rep(FALSE, nrow(carried))
  spec <- CEDAR_CONFIG_FILE_SPECS$degree_reading_questions
  questions <- rbind(as.data.frame(latest)[spec], as.data.frame(carried)[spec])
  lead <- carried[carried$item == carried$issue, , drop = FALSE]
  again <- paste(lead$program_id, lead$item, lead$block_id) %in%
    paste(latest$program_id, latest$item, latest$block_id)[latest$item == latest$issue]
  problems <- c(catalog_issue_status_problems(status, questions),
    if (any(again)) paste0(lead$program_id[again], " ", lead$reading[again], " ", lead$item[again],
                           ": the latest reading still leaves the same item open on the same passage"))
  if (length(problems)) stop("[catalog-questions.R] catalog_issue_status.csv: ", paste(problems, collapse = "; "))
  quotes <- earlier_quotes[paste(earlier_quotes$program_id, earlier_quotes$reading, earlier_quotes$issue) %in% named, , drop = FALSE]
  list(questions = questions, quotes = quotes)
}

#' Each issue, one per row, with where it stands, for the Catalog Issues page
#'
#' Items that repeat one problem are one issue (`issue`); the item that leads
#' it carries the write-up. An item no triage names yet is shown by its own
#' question and has no kind. Each issue's status for CEDAR and in the catalog
#' is its row of the status table, or what no row means: open, or CEDAR's
#' guess when the write-up says how the map reads it; unclear.
#'
#' @param questions `read_degree_drafts()$questions`.
#' @param quotes `read_degree_drafts()$quotes`.
#' @param status `publish_degree_drafts()$status`: whether each program's map
#'   is hand-built, a draft, or signed off.
#' @param issue_status `read_degree_drafts()$issue_status`.
#' @return Tibble, by program and then the reading's order: `program_id`,
#'   `program`, `catalog_url`, `catalog_id` (the map compiled from the
#'   reading, "" for none), `reading`, `issue`, `problem` ("" when not
#'   sorted), `problem_label`, `headline`, `why`, `on_map`, `cedar_status`,
#'   `cedar_label`, `cedar_note` (the status table's note, else `on_map`),
#'   `catalog_status`, `catalog_label`, `catalog_note`, `decided`, `map` (the
#'   program's map in words), `items` (how many open items it gathers) and
#'   `quotes` (a list of tibbles: `section`, the page's heading; `quote`,
#'   words on the page; `quote_kind`; `catalog_url`, the page they are on).
#'   Issues found to be no issue are rows too; the page lists them apart.
catalog_issue_rows <- function(questions, quotes, status, issue_status) {
  required <- c("program_id", "program_title", "reading", "item", "issue", "headline", "problem",
                "why", "on_map", "question", "label", "catalog_id", "catalog_url")
  absent <- setdiff(required, names(questions))
  if (length(absent)) stop("[catalog-questions.R] questions lacks: ", paste(absent, collapse = ", "))
  key <- function(df, col) paste(df$program_id, df$reading, df[[col]], sep = "\r")
  lead <- questions[questions$item == questions$issue, , drop = FALSE]
  lead <- lead[order(catalog_issue_program_key(lead$program_title), lead$program_title, seq_len(nrow(lead))), , drop = FALSE]
  items <- table(key(questions, "issue"))
  quote_key <- key(quotes, "issue")
  # An item no triage names has no write-up yet: its own question stands for it.
  unsorted <- !nzchar(lead$problem)
  plain_label <- !lead$label %in% c("Interpretation question", "Unresolved source treatment", "Flagged source passage")
  headline <- ifelse(unsorted, ifelse(plain_label, lead$label, lead$question), lead$headline)
  set <- issue_status[match(key(lead, "issue"), key(issue_status, "issue")), , drop = FALSE]
  pick <- function(col) ifelse(is.na(set[[col]]), "", set[[col]])
  cedar <- ifelse(nzchar(pick("cedar_status")), pick("cedar_status"), ifelse(nzchar(lead$on_map), "provisional", "open"))
  catalog <- ifelse(nzchar(pick("catalog_status")), pick("catalog_status"), "unclear")
  label <- function(codes, table) table$label[match(codes, table$code)]
  tibble::tibble(program_id = lead$program_id, program = lead$program_title, catalog_url = lead$catalog_url,
    catalog_id = lead$catalog_id, reading = lead$reading, issue = lead$issue, problem = lead$problem,
    problem_label = ifelse(unsorted, CATALOG_QUESTION_NOT_SORTED, unname(CATALOG_PROBLEM_KINDS[lead$problem])),
    headline = headline, why = lead$why, on_map = lead$on_map,
    cedar_status = cedar, cedar_label = label(cedar, CATALOG_ISSUE_CEDAR_STATUSES),
    cedar_note = ifelse(nzchar(pick("cedar_note")), pick("cedar_note"), lead$on_map),
    catalog_status = catalog, catalog_label = label(catalog, CATALOG_ISSUE_CATALOG_STATUSES),
    catalog_note = pick("catalog_note"), decided = pick("decided"),
    map = catalog_issue_map_label(lead$catalog_id, lead$reading, status),
    items = as.integer(items[key(lead, "issue")]),
    quotes = lapply(key(lead, "issue"), function(k) {
      own <- quotes[quote_key == k, , drop = FALSE]
      tibble::tibble(section = own$section, quote = own$quote, quote_kind = own$quote_kind, catalog_url = own$catalog_url)
    }))
}

# Programs sort by their subject, as a reader looks one up: "Bachelor of
# Science in Dental Hygiene" under D, beside the B.A.s and the minors, and
# "Bachelor of Science in Education in Physical Education" under P.
catalog_issue_program_key <- function(title) {
  tolower(sub("^((Bachelor|Associate|Master) of [A-Za-z. ]+? in (Education in )?|Minor in )", "", title, perl = TRUE))
}

# A program's map, in words: none, hand-built, or a draft compiled from the
# reading (signed off or not); a program the scan flagged and CEDAR has not
# read says so.
catalog_issue_map_label <- function(catalog_id, reading, status) {
  at <- match(catalog_id, status$catalog_id)
  ifelse(!nzchar(reading), "Not read by CEDAR yet",
    ifelse(!nzchar(catalog_id) | is.na(at), "No map",
      ifelse(status$source[at] == "authored", "Hand-built map",
        ifelse(status$review[at] %in% "reviewed", "Map signed off", "Draft map"))))
}

#' The program picker: every program with an issue, in the list's order, with its count
#'
#' A program is picked by its id, named by its title: a title may hold a
#' comma, and a link's values are split on commas (cedar_restore_item()).
catalog_issue_program_choices <- function(issues) {
  ids <- unique(issues$program_id)
  n <- vapply(ids, function(p) sum(issues$program_id == p), 1L)
  c(stats::setNames("", paste0("All programs (", length(ids), ")")),
    stats::setNames(ids, paste0(issues$program[match(ids, issues$program_id)], " (", n, ")")))
}

#' The kind-of-problem picker: every kind first, then each kind, with its count
#'
#' Counted over the issues listed (`catalog_issue_listed()`). "Every kind"
#' counts them all, an issue not sorted yet included; each kind counts its own.
#' @return Data frame: `value` ("" for every kind, else a `CATALOG_PROBLEM_KINDS`
#'   name), `label`, `n`.
catalog_issue_kind_counts <- function(issues) {
  n <- vapply(names(CATALOG_PROBLEM_KINDS), function(k) sum(issues$problem == k), 1L)
  data.frame(value = c("", names(CATALOG_PROBLEM_KINDS)), label = c("Every kind", unname(CATALOG_PROBLEM_KINDS)),
             n = c(nrow(issues), unname(n)))
}

#' The status picker: every status first, then each status for CEDAR an issue listed can have, with its count
#' @return Data frame: `value` ("" for every status, else a
#'   `CATALOG_ISSUE_CEDAR_STATUSES` code), `label`, `n`.
catalog_issue_status_counts <- function(issues) {
  codes <- setdiff(CATALOG_ISSUE_CEDAR_STATUSES$code, "not_an_issue")
  n <- vapply(codes, function(k) sum(issues$cedar_status == k), 1L)
  data.frame(value = c("", codes), label = c("Any status", CATALOG_ISSUE_CEDAR_STATUSES$label[match(codes, CATALOG_ISSUE_CEDAR_STATUSES$code)]),
             n = c(nrow(issues), unname(n)))
}

#' The issues the page lists: all but those found to be no issue
catalog_issue_listed <- function(issues) issues[issues$cedar_status != "not_an_issue", ]

#' The issues a reader asked for
#'
#' @param issues `catalog_issue_listed()` output.
#' @param program "" or a program's id (`program_id`), one of `issues`'.
#' @param problem "" or a `CATALOG_PROBLEM_KINDS` name.
#' @param cedar "" or a status for CEDAR (a `CATALOG_ISSUE_CEDAR_STATUSES` code).
#' @param search Words that must all appear in the issue's program, headline,
#'   why, its notes or the catalog's words, in any case.
#' @return The rows of `issues` that match, in order.
filter_catalog_issues <- function(issues, program = "", problem = "", cedar = "", search = "") {
  if (!problem %in% c("", names(CATALOG_PROBLEM_KINDS))) stop("[catalog-questions.R] Unknown problem: ", problem)
  if (!cedar %in% c("", CATALOG_ISSUE_CEDAR_STATUSES$code)) stop("[catalog-questions.R] Unknown status: ", cedar)
  if (nzchar(program) && !program %in% issues$program_id) stop("[catalog-questions.R] Unknown program: ", program)
  keep <- rep(TRUE, nrow(issues))
  if (nzchar(program)) keep <- keep & issues$program_id == program
  if (nzchar(problem)) keep <- keep & issues$problem == problem
  if (nzchar(cedar)) keep <- keep & issues$cedar_status == cedar
  words <- strsplit(tolower(trimws(search)), "[[:space:]]+")[[1]]
  if (length(words)) {
    text <- tolower(paste(issues$program, issues$headline, issues$why, issues$cedar_note, issues$catalog_note,
      vapply(issues$quotes, function(q) paste(q$quote, collapse = " "), "")))
    for (w in words) keep <- keep & grepl(w, text, fixed = TRUE)
  }
  issues[keep, ]
}

#' What a filtered list holds, in words, for the document's opening line
#'
#' @param program "" or the program's title.
catalog_issue_scope <- function(program = "", problem = "", cedar = "", search = "") {
  parts <- c(if (nzchar(problem)) paste0("Kind of problem: ", CATALOG_PROBLEM_KINDS[[problem]]),
             if (nzchar(cedar)) paste0("Status: ", CATALOG_ISSUE_CEDAR_STATUSES$label[CATALOG_ISSUE_CEDAR_STATUSES$code == cedar]),
             if (nzchar(program)) paste0("Program: ", program),
             if (nzchar(trimws(search))) paste0("Matching: “", trimws(search), "”"))
  if (length(parts)) paste(parts, collapse = ". ") else "Every issue"
}

#' Each Degree Explorer map's unsettled catalog issues, counted
#'
#' Unsettled is open for CEDAR, or CEDAR's guess (the map reads it one way,
#' unconfirmed): the issues a reader of the map should know of. An issue is
#' counted against the map compiled from its reading (`catalog_id`); one whose
#' reading drew no map is counted against none.
#'
#' @param issues `catalog_issue_rows()` output.
#' @return Tibble, one row per map with an unsettled issue, in the list's
#'   order: `catalog_id`, `program_id`, `program`, `n_unsettled`.
catalog_issues_by_map <- function(issues) {
  absent <- setdiff(c("catalog_id", "program_id", "program", "cedar_status"), names(issues))
  if (length(absent)) stop("[catalog-questions.R] issues lacks: ", paste(absent, collapse = ", "))
  open <- issues[nzchar(issues$catalog_id) & issues$cedar_status %in% c("open", "provisional"), , drop = FALSE]
  ids <- unique(open$catalog_id)
  at <- match(ids, open$catalog_id)
  tibble::tibble(catalog_id = ids, program_id = open$program_id[at], program = open$program[at],
                 n_unsettled = vapply(ids, function(id) sum(open$catalog_id == id), 1L, USE.NAMES = FALSE))
}

#' The line under a Degree Explorer map with unsettled catalog issues
#'
#' @param maps `catalog_issues_by_map()` output, or NULL (no readings compiled).
#' @param catalog_id The map on show.
#' @return NULL when the map has none, else a list: `words` (the sentence
#'   before the link) and `href` (Catalog Issues set to the program, by its id).
catalog_issue_map_note <- function(maps, catalog_id) {
  if (is.null(maps) || is.null(catalog_id) || !catalog_id %in% maps$catalog_id) return(NULL)
  row <- maps[maps$catalog_id == catalog_id, , drop = FALSE]
  n <- row$n_unsettled[1]
  list(words = paste0("Its catalog page is unclear in ", n, if (n == 1L) " place" else " places",
                      " CEDAR has not settled:"),
       href = paste0("?", cedar_share_query("catalog-issues", list(program = row$program_id[1]), autorun = FALSE)))
}

#' The compiled boards, whether each reading is signed off, and what each board leaves out
#'
#' @param boards `publish_degree_drafts()` output.
#' @return Tibble, one row per compiled board in the degree list's order:
#'   `degree`, `review` (the status note), `note` (the catalog row's notes:
#'   what the board does not draw, and why it is a draft).
degree_draft_board_rows <- function(boards) {
  compiled <- boards$status[boards$status$source == "compiled", ]
  rows <- boards$catalog$catalogs[match(compiled$catalog_id, boards$catalog$catalogs$catalog_id), ]
  tibble::tibble(degree = rows$degree_label, review = compiled$note, note = rows$notes)
}

# One quote in words: the page's heading and its words, or, for a record
# field left empty, that the page has no such heading.
catalog_quote_line <- function(section, quote) {
  ifelse(nzchar(quote), paste0(section, ": “", quote, "”"), paste0("The page has no “", section, "” section"))
}

# Where an issue stands, in words, after "For CEDAR" and "In the catalog":
# each status with its note, or with what it means when it has none.
catalog_issue_standing <- function(issue) {
  side <- function(code, table, note) {
    at <- match(code, table$code)
    paste0(table$short[at], if (nzchar(note)) paste0(": ", note) else paste0(". ", table$meaning[at]))
  }
  c(cedar = side(issue$cedar_status, CATALOG_ISSUE_CEDAR_STATUSES, issue$cedar_note),
    catalog = side(issue$catalog_status, CATALOG_ISSUE_CATALOG_STATUSES, issue$catalog_note))
}

#' The issues as a document: by program, each with where it stands and the catalog's words
#'
#' One heading per program with its catalog page, then each issue's headline,
#' where it stands for CEDAR and in the catalog, and the catalog's words,
#' shortened, each with its own page where that is not the program's (a
#' concentration's).
#'
#' @param issues `catalog_issue_rows()` output, listed and filtered.
#' @param scope What the rows are, in words (`catalog_issue_scope()`).
#' @param quote_chars How much of each quote to keep.
#' @return One string, Markdown.
format_catalog_issues <- function(issues, scope, quote_chars = 300L) {
  title <- "# Catalog issues"
  if (!nrow(issues)) return(paste0(title, "\n\n", scope, ".\n\nNo issues.\n"))
  cut <- function(text) if (nchar(text) > quote_chars) paste0(substr(text, 1L, quote_chars), "…") else text
  programs <- unique(issues$program)
  blocks <- vapply(programs, function(p) {
    own <- issues[issues$program == p, ]
    items <- vapply(seq_len(nrow(own)), function(i) {
      said <- own$quotes[[i]]
      standing <- catalog_issue_standing(own[i, ])
      paste0(i, ". **", own$headline[i], "** (", own$problem_label[i], ")",
        "\n   For CEDAR: ", standing[["cedar"]], "\n   In the catalog: ", standing[["catalog"]],
        if (nrow(said)) paste0("\n", paste0("   > ", catalog_quote_line(said$section, vapply(said$quote, cut, "")),
          ifelse(said$catalog_url == own$catalog_url[i], "", paste0(" (", said$catalog_url, ")")), collapse = "\n")))
    }, "")
    paste0("## ", p, "\n\nCatalog page: ", own$catalog_url[1], "\n\n", paste(items, collapse = "\n\n"))
  }, "")
  paste0(title, "\n\n", scope, ": ", nrow(issues), if (nrow(issues) == 1L) " issue" else " issues",
    " in ", length(programs), if (length(programs) == 1L) " program" else " programs",
    ", each with where it stands and the catalog's own words.\n\n", paste(blocks, collapse = "\n\n"), "\n")
}
