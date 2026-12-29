# CEDAR-PLATFORM: which hold codes stop a student registering, from hold_codes.csv
#
# The Student Holds report (cedar_holds) gives each hold's code and name, never
# what the hold stops. Banner records that per code, and an institution says it
# in institution/<id>/hold_codes.csv, read and validated here at load. A code
# whose row leaves blocks_registration blank, or a code in the data with no row
# at all, is not yet decided: it is counted and shown as such, never taken to
# stop nothing. Bird's Eye > Holds > Hold Codes lists every code with a link to
# its line, so whoever keeps the file can see what is left to decide.

#' What a hold is for. A step is placed on a whole group as something each must
#' do (meet an advisor, attend orientation), so having one is ordinary; the
#' others are placed on a student for a reason of their own.
CEDAR_HOLD_KINDS <- c("step", "money", "conduct", "admissions", "records", "health")
#' Each kind as a page names it.
CEDAR_HOLD_KIND_LABELS <- c(step = "A step everyone takes", money = "Money owed", conduct = "Conduct",
                            admissions = "Admissions", records = "Records", health = "Health")

# The Holds page's tabs, by the value a link names one with
# (?tab=holds&view=registration).
HOLDS_VIEWS <- c("glance", "registration", "leaving", "codes")

#' What stood between a student and registering on the day it opened: one
#' group each, the first that applies (holds_next_term_population()). A hold
#' not yet decided ranks above a step because it may stop registering too.
CEDAR_HOLD_GROUPS <- c("blocking", "undecided", "step", "not_blocking", "none")
#' Each group as a page names it.
CEDAR_HOLD_GROUP_LABELS <- c(
  blocking = "A hold that stops registering",
  undecided = "A hold not yet decided",
  step = "Only a step everyone takes",
  not_blocking = "Only holds that do not stop registering",
  none = "No hold")
#' Each group in a legend or a column heading.
CEDAR_HOLD_GROUP_SHORT <- c(
  blocking = "Stops registering", undecided = "Not decided", step = "A step only",
  not_blocking = "Does not stop registering", none = "No hold")

#' Check hold_codes.csv
#'
#' @param df The table as read_institution_file() returns it.
#' @return The table with `blocks_registration` as logical (NA while not yet
#'   decided), `kind` NA where blank, and `line`, the file line of each row. Stops
#'   listing every problem otherwise.
validate_hold_codes <- function(df) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(trimws(x))
  for (col in c("hold_code", "hold")) {
    if (any(blank(df[[col]]))) problems <- c(problems, paste("hold_codes.csv: blank", col))
  }
  twice <- unique(df$hold_code[duplicated(df$hold_code)])
  if (length(twice)) problems <- c(problems, paste("hold_codes.csv: more than one row for", paste(twice, collapse = ", ")))
  bad <- !df$blocks_registration %in% c("TRUE", "FALSE", "")
  if (any(bad)) {
    problems <- c(problems, paste0("hold_codes.csv: blocks_registration must be TRUE, FALSE or blank, got ",
                                   paste(unique(df$blocks_registration[bad]), collapse = ", ")))
  }
  bad <- !blank(df$kind) & !df$kind %in% CEDAR_HOLD_KINDS
  if (any(bad)) {
    problems <- c(problems, paste0("hold_codes.csv: kind must be one of ", paste(CEDAR_HOLD_KINDS, collapse = ", "),
                                   " or blank, got ", paste(unique(df$kind[bad]), collapse = ", ")))
  }
  unsourced <- df$blocks_registration %in% c("TRUE", "FALSE") & blank(df$source)
  if (any(unsourced)) {
    problems <- c(problems, paste("hold_codes.csv: an answer needs its source (a URL, or who said so and when):",
                                  paste(df$hold_code[unsourced], collapse = ", ")))
  }
  if (length(problems)) stop("[hold_codes.R] Invalid hold_codes.csv:\n  ", paste(problems, collapse = "\n  "))
  df$blocks_registration <- .csv_flag(df$blocks_registration)
  df$kind[blank(df$kind)] <- NA_character_
  df$line <- seq_len(nrow(df)) + 1L
  df
}

#' The institution's hold codes, as validate_hold_codes() returns them.
CEDAR_HOLD_CODES <- validate_hold_codes(read_institution_file("hold_codes"))
