# Bird's Eye > Holds: what the page draws
#
# Hold Codes: every hold code in the data or in the institution's
# hold_codes.csv, what the file says the code stops, how many students have
# had it, and what the pulls cover. A code the file has not decided, or does
# not list, comes first, with the line to edit or the row to add: the page is
# where whoever keeps the file sees what is left. R/modules/holds.R lays it out.
#
# Exported functions:
#   build_hold_codes_page(holds, codes)   the payload
#   hold_codes_lead(page)                 its lead sentence
#   describe_holds_scope(page)            the scope bar's facts
#   hold_code_rows_to_add(page)           file rows for the codes it lacks

#' The Hold Codes payload
#'
#' @param holds cedar_holds as the app keeps it (thin_cedar_holds()), or NULL
#'   when the Student Holds report has not been pulled.
#' @param codes The hold-code file as validate_hold_codes() returns it.
#' @return A list: `codes` (hold_code_summary()), `coverage` (holds_coverage(),
#'   NULL without holds), `has_holds`, and `totals`: the codes in the data
#'   (`n_codes`), of them those that stop registering, those that do not, those
#'   the file leaves blank and those it lacks; the file's codes no pull has
#'   listed (`n_file_only`); every hold and student as last seen, and the holds
#'   and students of the codes not yet decided.
build_hold_codes_page <- function(holds, codes) {
  summary <- hold_code_summary(holds, codes)
  has_holds <- !is.null(holds)
  seen <- if (has_holds) summary[summary$n_holds > 0L, ] else summary[0, ]
  open <- seen$hold_code[seen$status != "decided"]
  coverage <- if (has_holds) holds_coverage(holds)
  latest <- if (has_holds) holds$in_latest_pull
  totals <- list(
    n_codes = nrow(seen),
    n_blocking = sum(seen$blocks_registration %in% TRUE),
    n_not_blocking = sum(seen$blocks_registration %in% FALSE),
    n_undecided = sum(seen$status == "undecided"),
    n_not_in_file = sum(seen$status == "not_in_file"),
    n_file_only = if (has_holds) sum(summary$in_file & summary$n_holds == 0L) else NA_integer_,
    n_file_codes = nrow(codes),
    n_file_decided = sum(!is.na(codes$blocks_registration)),
    n_holds = if (has_holds) coverage$n_holds else NA_integer_,
    n_students = if (has_holds) coverage$n_students else NA_integer_,
    n_holds_open = if (has_holds) sum(seen$n_holds[seen$status != "decided"]) else NA_integer_,
    n_students_open = if (has_holds) dplyr::n_distinct(holds$student_id[latest & holds$hold_code %in% open])
                      else NA_integer_)
  list(codes = summary, coverage = coverage, has_holds = has_holds, totals = totals)
}

#' The Hold Codes lead: how much of the data waits on a decision
#'
#' @param page build_hold_codes_page() output.
#' @return One or two sentences.
hold_codes_lead <- function(page) {
  t <- page$totals
  n <- fmt_count
  plural <- function(k, one, many) if (k == 1L) one else many
  if (!page$has_holds) {
    return(paste0("No Student Holds report has been loaded, so no hold can be counted. The hold-code file lists ",
                  n(t$n_file_codes), plural(t$n_file_codes, " code", " codes"), ", ", n(t$n_file_decided),
                  " of them decided."))
  }
  n_decided <- t$n_blocking + t$n_not_blocking
  decided <- paste0(n(t$n_blocking), plural(t$n_blocking, " stops", " stop"), " a student registering and ",
                    n(t$n_not_blocking), plural(t$n_not_blocking, " does", " do"), " not")
  n_open <- t$n_undecided + t$n_not_in_file
  if (n_open == 0L) {
    return(paste0("All ", n(t$n_codes), " hold codes in the data are decided: ", decided, "."))
  }
  missing <- if (t$n_not_in_file > 0L) paste0(", ", n(t$n_not_in_file), " of them not in the file at all")
  share <- sprintf("%.1f%%", 100 * t$n_holds_open / t$n_holds)
  paste0(n(n_open), " of the ", n(t$n_codes), " hold codes in the data ", plural(n_open, "is", "are"),
         " not yet decided", missing, ": ", share, " of holds (", n(t$n_holds_open), " of ", n(t$n_holds),
         "), on ", n(t$n_students_open), " students. Of the ", n(n_decided),
         plural(n_decided, " decided code, ", " decided codes, "), decided, ".")
}

#' The Holds page's scope bar: what the pulls cover, as facts
#'
#' @param page build_hold_codes_page() output.
#' @return A named character vector for headcount_scope_bar().
describe_holds_scope <- function(page) {
  t <- page$totals
  codes <- paste0(fmt_count(t$n_codes), " in the data, ", fmt_count(t$n_undecided + t$n_not_in_file),
                  " not decided")
  if (!page$has_holds) return(c(`Student Holds report` = "not loaded",
                                `Codes in the file` = fmt_count(t$n_file_codes)))
  cv <- page$coverage
  day <- function(d) sub(" 0", " ", format(d, "%b %d, %Y"))
  terms <- if (cv$first_term == cv$last_term) fmt_term(cv$first_term)
           else paste0(fmt_term(cv$first_term), " to ", fmt_term(cv$last_term))
  pulled <- if (cv$first_pulled == cv$last_pulled) day(cv$first_pulled)
            else paste0(day(cv$first_pulled), " to ", day(cv$last_pulled))
  c(`Terms pulled` = paste0(fmt_count(cv$n_terms), ": ", terms),
    `Pulled on` = pulled,
    `Holds` = fmt_count(t$n_holds),
    `Students` = fmt_count(t$n_students),
    `Codes` = codes)
}

#' What the file says a code stops, as a page names it
#'
#' @param status "decided", "undecided" or "not_in_file".
#' @param blocks The file's `blocks_registration` (NA: not decided).
#' @return Character vector: "Yes", "No", "Not decided" or "Not in the file".
hold_decision_label <- function(status, blocks) {
  ifelse(status == "not_in_file", "Not in the file",
         ifelse(is.na(blocks), "Not decided", ifelse(blocks, "Yes", "No")))
}

#' Rows for the hold-code file, one for each code in the data it lacks
#'
#' Each carries the code and the report's name, and leaves the decision, the
#' kind and the source blank for whoever adds it.
#'
#' @param page build_hold_codes_page() output.
#' @return Character vector of CSV lines, in the file's column order; empty
#'   when the file lists every code in the data.
hold_code_rows_to_add <- function(page) {
  add <- page$codes[page$codes$status == "not_in_file", ]
  # paste() reads a zero-length column as "" beside the blank ones, which
  # would make one empty row out of no code at all.
  if (nrow(add) == 0L) return(character(0))
  quote <- function(x) ifelse(grepl("[\",]", x), paste0("\"", gsub("\"", "\"\"", x, fixed = TRUE), "\""), x)
  name <- ifelse(is.na(add$report_name), "", add$report_name)
  paste(add$hold_code, quote(name), "", "", "", "", sep = ",")
}
