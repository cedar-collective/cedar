# Catalog questions: every open question in the institution's catalog
# readings, on one page and as a document to send.
#
# A reading asks what the catalog leaves unclear: its questions and its
# unresolved rules, each citing a passage. scripts/compile-degree-interpretations.R
# --write lists them for every latest reading, board or not, with the passage
# and who can settle each (the reading's `triage`, CATALOG_QUESTION_SETTLERS),
# in degree_drafts/degree_reading_questions.csv; read_degree_drafts() reads it.
# Pathways > Catalog Readings > Catalog questions shows it
# (R/modules/catalog-questions.R), and format_catalog_questions() is the same
# list as text, for the department or the catalog office.

CATALOG_QUESTION_NOT_SORTED <- "Not sorted yet"

# Who settles each item, in words; a reading that names no one is "Not sorted yet".
catalog_question_settler_label <- function(settled_by) {
  ifelse(nzchar(settled_by), unname(CATALOG_QUESTION_SETTLERS[settled_by]), CATALOG_QUESTION_NOT_SORTED)
}

# Where to change an item: its reading file and the item within it. An item
# the catalog scan found on a page CEDAR has not read changes in the catalog.
catalog_question_location <- function(reading, item) {
  ifelse(nzchar(reading), paste0(reading, " · ", sub(":", " ", item, fixed = TRUE)),
    "the catalog page, then a new catalog scan")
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
#' @return List: `questions` (the readings' items, then the scan's rows, the
#'   `degree_reading_questions` columns) and `quotes` (the scan's rows'
#'   `degree_reading_quotes`). A reading that marks the scan's total for a
#'   program the scan does not flag stops.
join_catalog_total_conflicts <- function(questions, totals) {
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
  list(questions = rbind(as.data.frame(questions)[spec], totals[spec]),
       quotes = data.frame(program_id = totals$program_id, reading = totals$reading, issue = totals$issue,
                           block_id = "", section = totals$section, quote = totals$passage))
}

#' The "Who can settle it" picker: every settler and "Not sorted yet", each with its count
#'
#' @param questions `read_degree_drafts()$questions`.
#' @return Named character vector: values "" (every item), the settler names
#'   and "none"; names are the labels with their counts.
catalog_question_settler_choices <- function(questions) {
  n <- function(x) sum(questions$settled_by == x)
  values <- c("", names(CATALOG_QUESTION_SETTLERS), "none")
  counts <- c(nrow(questions), vapply(names(CATALOG_QUESTION_SETTLERS), n, 1L), n(""))
  labels <- c("Any", unname(CATALOG_QUESTION_SETTLERS), CATALOG_QUESTION_NOT_SORTED)
  stats::setNames(values, paste0(labels, " (", counts, ")"))
}

#' What a filtered list holds, in words, for the document's opening line
catalog_question_scope <- function(settled_by = "", program = "") {
  who <- if (!nzchar(settled_by)) "All open questions" else
    paste0("Who can settle them: ", if (settled_by == "none") CATALOG_QUESTION_NOT_SORTED else CATALOG_QUESTION_SETTLERS[[settled_by]])
  paste0(who, if (nzchar(program)) paste0(". Program: ", program))
}

#' The program picker: every program with an open item, alphabetical
catalog_question_program_choices <- function(questions) {
  programs <- sort(unique(questions$program_title))
  c(stats::setNames("", paste0("All programs (", length(programs), ")")), stats::setNames(programs, programs))
}

#' The open items a reader asked for, in display order
#'
#' @param questions `read_degree_drafts()$questions`.
#' @param settled_by "" for everyone, a `CATALOG_QUESTION_SETTLERS` name, or
#'   "none" for the items no one is named for.
#' @param program "" for every program, or a `program_title`.
#' @return Tibble, by program and then the reading's own order: `program`,
#'   `catalog_url`, `settled_by` (in words), `question` (a rule's or passage's
#'   label leads its text), `section`, `passage`, `location` (file and item).
catalog_question_rows <- function(questions, settled_by = "", program = "") {
  if (!settled_by %in% c("", names(CATALOG_QUESTION_SETTLERS), "none")) stop("[catalog-questions.R] Unknown settled_by: ", settled_by)
  keep <- questions
  if (nzchar(settled_by)) keep <- keep[keep$settled_by == if (settled_by == "none") "" else settled_by, ]
  if (nzchar(program)) keep <- keep[keep$program_title == program, ]
  keep <- keep[order(keep$program_title, seq_len(nrow(keep))), ]
  tibble::tibble(program = keep$program_title, catalog_url = keep$catalog_url,
    settled_by = catalog_question_settler_label(keep$settled_by),
    question = ifelse(keep$kind == "question", keep$question,
                      paste0(keep$label, ifelse(grepl("[?.!]$", keep$label), " ", ": "), keep$question)),
    section = keep$section, passage = keep$passage, location = catalog_question_location(keep$reading, keep$item))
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

#' The open items as a document: by program, each with its passage and link
#'
#' The text a page offers to download, for the department or the catalog
#' office: one heading per program with its catalog page, then each question
#' with the start of the passage it is about.
#'
#' @param rows `catalog_question_rows()` output.
#' @param scope What the rows are, in words, for the opening line ("Who can
#'   settle them: The catalog").
#' @param passage_chars How much of each passage to quote.
#' @return One string, Markdown.
format_catalog_questions <- function(rows, scope, passage_chars = 300L) {
  if (!nrow(rows)) return(paste0("# Open questions in the catalog readings\n\n", scope, "\n\nNo open questions.\n"))
  quote <- function(text) if (nchar(text) > passage_chars) paste0(substr(text, 1L, passage_chars), "…") else text
  programs <- unique(rows$program)
  blocks <- vapply(programs, function(p) {
    own <- rows[rows$program == p, ]
    items <- vapply(seq_len(nrow(own)), function(i) paste0(i, ". ", own$question[i], "\n   ",
      own$section[i], ": \"", quote(own$passage[i]), "\"\n   (", own$settled_by[i], "; ", own$location[i], ")"), "")
    paste0("## ", p, "\n\n", own$catalog_url[1], "\n\n", paste(items, collapse = "\n\n"))
  }, "")
  paste0("# Open questions in the catalog readings\n\n", scope, ". ", nrow(rows), if (nrow(rows) == 1L) " question" else " questions",
    " in ", length(programs), if (length(programs) == 1L) " program" else " programs",
    ", each with the start of the catalog passage it is about.\n\n", paste(blocks, collapse = "\n\n"), "\n")
}
