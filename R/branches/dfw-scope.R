# The rows every DFW dashboard cone shares (Bird's Eye > DFW).
#
#   prepare_dfw_attempts()   the attempts in scope, one term type, flagged
#   dfw_window_terms()       the last terms of the type with an attempt
#
# The rows are cedar_attempts' (the outcome hub's prepare_course_attempts()),
# flagged with attempt_outcome_flags() under the default policy: A+ through C
# and CR pass; every other recorded grade and every late withdrawal is DFW;
# an early drop is in no denominator. A page with a visible control for it
# may pass GRADES_PASS_SUB_C_OPT_IN as `opt$passing_grades` (Course Dynamics >
# DFW's "What counts as non-passing?"); Bird's Eye's dashboard never does. The cones count them with the hub's
# one counter, summarize_attempt_outcomes(), whose columns say what the DFW
# grades were (W, F, D, C-, other nonpassing) and how many were NR, a grade
# the instructor did not post, counted as DFW like any other: a term with
# many of them reads high for that reason (ISSUES I61).
#
# Exported functions:
#   prepare_dfw_attempts(attempts, opt)
#   dfw_window_terms(rows, n_window)

DFW_TERM_TYPES <- c("fall", "spring", "summer")

#' The DFW attempts in scope
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param opt `term_type` (required: "fall", "spring" or "summer"), `course`
#'   (course ids; NULL for every course of the level), `level` (default
#'   "lower"; with `course`, every level, since a named course is read at its
#'   own), `campus` (teaching campus codes; NULL for every campus),
#'   `college` (the codes of the colleges that offer the course, its
#'   `college` column; NULL for every college), `dept_code` (the departments
#'   that offer it; NULL for every department), `from_term` and `to_term` (the first and last terms read; NULL for the
#'   whole history to the graded edge), `data_edges` (optional; must agree
#'   with the table's graded edge), `passing_grades` (default GRADES_PASS;
#'   only from a page's visible grade-rule control).
#' @return The denominator attempts of that term type (graded or late
#'   withdrawn), with attempt_outcome_flags()' columns; attribute
#'   `graded_edge`.
prepare_dfw_attempts <- function(attempts, opt = list()) {
  edge <- require_attempts_build(attempts, "prepare_dfw_attempts")
  term_type <- opt$term_type
  if (is.null(term_type) || length(term_type) != 1L || !term_type %in% DFW_TERM_TYPES) {
    stop("[dfw-scope.R] opt$term_type must be one of ", paste(DFW_TERM_TYPES, collapse = ", "),
         "; a DFW series is read one term type at a time.", call. = FALSE)
  }
  level <- if (is.null(opt$course)) opt$level %||% "lower" else opt$level
  scoped <- prepare_course_attempts(attempts, list(
    course = opt$course, level = level, course_campus = opt$campus, course_college = opt$college,
    dept_code = opt$dept_code, data_edges = opt$data_edges,
    min_term = opt$from_term, max_term = opt$to_term))
  rows <- scoped %>%
    dplyr::filter(get_term_type(term) == .env$term_type) %>%
    attempt_outcome_flags(passing_values = opt$passing_grades %||% GRADES_PASS) %>%
    dplyr::filter(is_denominator_attempt)
  cedar_debug("[dfw-scope.R] ", nrow(rows), " ", level %||% "every", "-division ", term_type,
              " attempts graded through ", edge)
  attr(rows, "graded_edge") <- edge
  rows
}

#' The last terms of the type that hold an attempt
#'
#' @param rows prepare_dfw_attempts() output.
#' @param n_window How many terms.
#' @return Integer term codes, newest first; fewer when the history is shorter.
dfw_window_terms <- function(rows, n_window) {
  n_window <- as.integer(n_window)
  if (length(n_window) != 1L || is.na(n_window) || n_window < 1L) {
    stop("[dfw-scope.R] the window must be a whole number of terms, 1 or more.", call. = FALSE)
  }
  terms <- sort(unique(as.integer(rows$term)), decreasing = TRUE)
  if (length(terms) == 0L) {
    stop("[dfw-scope.R] no attempt is in scope, so there is no window to read.", call. = FALSE)
  }
  utils::head(terms, n_window)
}
