# Catalog Issues: every place the institution's catalog is unclear or
# contradicts itself, as CEDAR's readings found them, on one page and as a
# document to send.
#
# A reading asks what the catalog leaves unclear: its questions and its
# unresolved rules, each citing a passage, and its triage writes each issue
# up for a reader new to the catalog (degree_reading_triage()).
# scripts/compile-degree-interpretations.R --write lists them for every latest
# reading, board or not, in degree_drafts/degree_reading_questions.csv, with
# the catalog's words behind each issue in degree_reading_quotes.csv;
# read_degree_drafts() reads both. catalog_issue_rows() makes one row per
# issue for Pathways > Catalog Issues (R/modules/catalog-issues.R), and
# format_catalog_issues() is the same list as text, for a department or the
# catalog office.

CATALOG_QUESTION_NOT_SORTED <- "Not sorted yet"

# Who settles each item, in words; a reading that names no one is "Not sorted yet".
catalog_question_settler_label <- function(settled_by) {
  ifelse(nzchar(settled_by), unname(CATALOG_QUESTION_SETTLERS[settled_by]), CATALOG_QUESTION_NOT_SORTED)
}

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
#' @return The `degree_reading_questions` columns, one row per flagged program.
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
    section = "Total credits", passage = totals, settled_by = "catalog", issue = "total",
    headline = "The catalog gives this degree two totals", problem = "numbers", ask = question,
    why = "Students can't tell how many credits the degree takes.", on_map = "", stringsAsFactors = FALSE)[
      CEDAR_CONFIG_FILE_SPECS$degree_reading_questions]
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
#'   `degree_reading_questions` columns) and `quotes` (the scan's rows'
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
  totals[joined, c("headline", "problem", "ask", "why", "on_map")] <- ""
  spec <- CEDAR_CONFIG_FILE_SPECS$degree_reading_questions
  said <- total_quotes[total_quotes$program_id %in% totals$program_id, , drop = FALSE]
  at <- match(said$program_id, totals$program_id)
  list(questions = rbind(as.data.frame(questions)[spec], totals[spec]),
       quotes = data.frame(program_id = said$program_id, reading = totals$reading[at], issue = totals$issue[at],
                           block_id = "", section = said$section, quote = said$quote, quote_kind = said$quote_kind,
                           catalog_url = said$catalog_url))
}

# Who can answer an issue, in words, by who the reading says settles it.
CATALOG_ISSUE_ANSWERERS <- c(
  catalog = "The program's department, or the catalog office",
  capture = "CEDAR: the catalog says it on a page CEDAR's copy did not keep",
  reading = "CEDAR: a reviewer confirms or changes CEDAR's reading")

#' The open issues, one per row, for the Catalog Issues page
#'
#' Items that repeat one problem are one issue (`issue`); the item that leads
#' it carries the write-up. An issue the catalog must settle is the
#' catalog's; one in CEDAR's copy of the catalog or its reading is CEDAR's;
#' an item no triage names yet is "unsorted", shown by its own question.
#'
#' @param questions `read_degree_drafts()$questions`.
#' @param quotes `read_degree_drafts()$quotes`.
#' @param status `publish_degree_drafts()$status`: whether each program's map
#'   is hand-built, a draft, or signed off.
#' @return Tibble, by program and then the reading's order: `program_id`,
#'   `program`, `catalog_url`, `reading`, `issue`, `side` ("catalog", "cedar"
#'   or "unsorted"), `settled_by`, `problem`, `problem_label`, `headline`,
#'   `ask`, `why`, `on_map`, `who`, `map` (the program's map in words),
#'   `items` (how many open items it gathers) and `quotes` (a list of tibbles:
#'   `section`, the page's heading; `quote`, words on the page; `quote_kind`;
#'   `catalog_url`, the page they are on).
catalog_issue_rows <- function(questions, quotes, status) {
  required <- c("program_id", "program_title", "reading", "item", "issue", "settled_by", "headline", "problem",
                "ask", "why", "on_map", "question", "label", "catalog_id", "catalog_url")
  absent <- setdiff(required, names(questions))
  if (length(absent)) stop("[catalog-questions.R] questions lacks: ", paste(absent, collapse = ", "))
  key <- function(df, col) paste(df$program_id, df$reading, df[[col]], sep = "\r")
  lead <- questions[questions$item == questions$issue, , drop = FALSE]
  lead <- lead[order(catalog_issue_program_key(lead$program_title), lead$program_title, seq_len(nrow(lead))), , drop = FALSE]
  items <- table(key(questions, "issue"))
  quote_key <- key(quotes, "issue")
  side <- ifelse(lead$settled_by == "catalog", "catalog", ifelse(nzchar(lead$settled_by), "cedar", "unsorted"))
  # An item no triage names has no write-up yet: its own question stands for it.
  unsorted <- side == "unsorted"
  plain_label <- !lead$label %in% c("Interpretation question", "Unresolved source treatment", "Flagged source passage")
  headline <- ifelse(unsorted, ifelse(plain_label, lead$label, lead$question), lead$headline)
  ask <- ifelse(unsorted, lead$question, lead$ask)
  tibble::tibble(program_id = lead$program_id, program = lead$program_title, catalog_url = lead$catalog_url,
    reading = lead$reading, issue = lead$issue, side = side, settled_by = lead$settled_by, problem = lead$problem,
    problem_label = ifelse(nzchar(lead$problem), unname(CATALOG_PROBLEM_KINDS[lead$problem]), ""),
    headline = headline, ask = ask, why = lead$why, on_map = lead$on_map,
    who = ifelse(nzchar(lead$settled_by), unname(CATALOG_ISSUE_ANSWERERS[lead$settled_by]), CATALOG_QUESTION_NOT_SORTED),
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
catalog_issue_program_choices <- function(issues) {
  programs <- unique(issues$program)
  n <- vapply(programs, function(p) sum(issues$program == p), 1L)
  c(stats::setNames("", paste0("All programs (", length(programs), ")")),
    stats::setNames(programs, paste0(programs, " (", n, ")")))
}

#' The kind-of-problem picker: every kind first, then each kind, with its count
#'
#' "Every kind" counts what the list shows with no kind chosen: the catalog's
#' issues and any not sorted yet (CEDAR's own are listed apart). Each kind
#' counts the catalog's issues of that kind; an unsorted one has none.
#' @return Data frame: `value` ("" for every kind, else a `CATALOG_PROBLEM_KINDS`
#'   name), `label`, `n`.
catalog_issue_kind_counts <- function(issues) {
  listed <- issues[issues$side != "cedar", ]
  n <- vapply(names(CATALOG_PROBLEM_KINDS), function(k) sum(listed$problem == k), 1L)
  data.frame(value = c("", names(CATALOG_PROBLEM_KINDS)), label = c("Every kind", unname(CATALOG_PROBLEM_KINDS)),
             n = c(nrow(listed), unname(n)))
}

#' The issues a reader asked for
#'
#' @param issues `catalog_issue_rows()` output.
#' @param program "" or a program's name.
#' @param problem "" or a `CATALOG_PROBLEM_KINDS` name: CEDAR's own issues have none.
#' @param search Words that must all appear in the issue's program, headline,
#'   question, why or the catalog's words, in any case.
#' @return The rows of `issues` that match, in order.
filter_catalog_issues <- function(issues, program = "", problem = "", search = "") {
  if (!problem %in% c("", names(CATALOG_PROBLEM_KINDS))) stop("[catalog-questions.R] Unknown problem: ", problem)
  keep <- rep(TRUE, nrow(issues))
  if (nzchar(program)) keep <- keep & issues$program == program
  if (nzchar(problem)) keep <- keep & issues$problem == problem
  words <- strsplit(tolower(trimws(search)), "[[:space:]]+")[[1]]
  if (length(words)) {
    text <- tolower(paste(issues$program, issues$headline, issues$ask, issues$why,
      vapply(issues$quotes, function(q) paste(q$quote, collapse = " "), "")))
    for (w in words) keep <- keep & grepl(w, text, fixed = TRUE)
  }
  issues[keep, ]
}

#' What a filtered list holds, in words, for the document's opening line
catalog_issue_scope <- function(program = "", problem = "", search = "") {
  parts <- c(if (nzchar(problem)) paste0("Kind of problem: ", CATALOG_PROBLEM_KINDS[[problem]]),
             if (nzchar(program)) paste0("Program: ", program),
             if (nzchar(trimws(search))) paste0("Matching: “", trimws(search), "”"))
  if (length(parts)) paste(parts, collapse = ". ") else "Every open issue"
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

#' The issues as a document to send: by program, each question with the catalog's words
#'
#' The text a manager downloads for a department or the catalog office: one
#' heading per program with its catalog page, then each issue's headline, its
#' question as it stands and the catalog's words, shortened, each with its own
#' page where that is not the program's (a concentration's).
#'
#' @param issues `catalog_issue_rows()` output, filtered.
#' @param scope What the rows are, in words (`catalog_issue_scope()`).
#' @param quote_chars How much of each quote to keep.
#' @return One string, Markdown.
format_catalog_issues <- function(issues, scope, quote_chars = 300L) {
  title <- "# Questions about the catalog"
  if (!nrow(issues)) return(paste0(title, "\n\n", scope, ".\n\nNo open issues.\n"))
  cut <- function(text) if (nchar(text) > quote_chars) paste0(substr(text, 1L, quote_chars), "…") else text
  programs <- unique(issues$program)
  blocks <- vapply(programs, function(p) {
    own <- issues[issues$program == p, ]
    items <- vapply(seq_len(nrow(own)), function(i) {
      said <- own$quotes[[i]]
      # An issue not yet written up is its own question: say it once.
      paste0(i, ". **", own$headline[i], "**", if (!identical(own$ask[i], own$headline[i])) paste0("\n   ", own$ask[i]),
        if (nrow(said)) paste0("\n", paste0("   > ", catalog_quote_line(said$section, vapply(said$quote, cut, "")),
          ifelse(said$catalog_url == own$catalog_url[i], "", paste0(" (", said$catalog_url, ")")), collapse = "\n")))
    }, "")
    paste0("## ", p, "\n\nCatalog page: ", own$catalog_url[1], "\n\n", paste(items, collapse = "\n\n"))
  }, "")
  paste0(title, "\n\n", scope, ": ", nrow(issues), if (nrow(issues) == 1L) " issue" else " issues",
    " in ", length(programs), if (length(programs) == 1L) " program" else " programs",
    ", each with the question to answer and the catalog's own words.\n\n", paste(blocks, collapse = "\n\n"), "\n")
}
