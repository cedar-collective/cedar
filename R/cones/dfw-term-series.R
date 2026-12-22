# How has the DFW rate moved, term by term?
#
# One term type at a time (a Fall's students are not a Spring's), for UNM as
# a whole or by a grouping (campus, college, department, where each student stood when
# the term began, the student's major, or the format of the section: how long
# it ran and how it was delivered): each term's DFW rate and what
# its DFW grades were (W, F, D, C-, other; NRs apart), and a verdict on the
# line through the terms, judged against chance and the terms' own scatter
# (compute_rate_trend()). A term with fewer than `min_term_n` attempts in a
# group is listed and left out of that group's line.
#
# Exported functions:
#   get_dfw_term_series(attempts, opt, group_cols, student_terms, sections, formats)

#' The DFW rate term by term, with its trend
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param opt prepare_dfw_attempts()' options (`term_type` required, `level`,
#'   `campus`, `data_edges`), plus `min_term_n` (default 30),
#'   `min_trend_terms` (default 4) and `program_only` ("keep", the default, or
#'   "leave_out": the sections the format file marks as a program's own are
#'   left out, which reads the schedule and the format file whatever the
#'   grouping; program_only_choice()).
#' @param group_cols `character()` for UNM as a whole, or what to read apart:
#'   columns of the attempts (`"campus"`, `"college"`, `"department"`: the
#'   unit that offers the course), `"student_group"`,
#'   where each student stood when the term began (a first term here, then the
#'   class standings: student_term_group()'s "classification" split),
#'   `"major"`, the student's primary major that term (student_term_major():
#'   its code, or STUDENT_TERM_NO_MAJOR), or the section's format,
#'   `"length_format"` and `"delivery_format"` (attach_section_format()).
#'   Several read each combination apart.
#' @param student_terms `cedar_student_terms`; read, and required, only for
#'   `"student_group"` and `"major"`.
#' @param sections,formats `cedar_sections` and `CEDAR_SECTION_FORMATS`; read,
#'   and required, only for a format column.
#' @return A list: `terms` (one row per group and term:
#'   summarize_attempt_outcomes()' columns and `in_trend`), `trend` (one row per group: compute_rate_trend()'
#'   columns), `meta` (`term_type`, `level`, `campus`, `group_cols`,
#'   `graded_edge`, `min_term_n`, `min_trend_terms`, `program_only`, with a
#'   format column `format_gaps`: section_format_gaps() over the attempts in
#'   scope, for the format columns grouped on, and with "leave_out"
#'   `program_only_left_out`: leave_out_program_sections()' counts).
get_dfw_term_series <- function(attempts, opt = list(), group_cols = character(), student_terms = NULL,
                                sections = NULL, formats = NULL) {
  allowed <- c("campus", "college", "department", "student_group", "major", unname(SECTION_FORMAT_COLS))
  if (length(setdiff(group_cols, allowed))) {
    stop("[dfw-term-series.R] group_cols may hold only ", paste(allowed, collapse = ", "), call. = FALSE)
  }
  min_term_n <- as.integer(opt$min_term_n %||% 30L)
  min_trend_terms <- as.integer(opt$min_trend_terms %||% 4L)
  program_only <- program_only_choice(opt$program_only)
  rows <- prepare_dfw_attempts(attempts, opt)
  if (nrow(rows) == 0L) {
    stop("[dfw-term-series.R] no ", opt$level %||% "lower", "-division ", opt$term_type,
         " attempt is in scope",
         if (length(opt$college)) paste0(" among the courses of ", paste(opt$college, collapse = ", ")),
         ".", call. = FALSE)
  }
  if ("student_group" %in% group_cols) {
    # Each attempt under the standing its student began the term with, read
    # off the student-term table (the attempts carry no description of the
    # student); a row with no student-term stops the call.
    graded_edge <- attr(rows, "graded_edge")
    rows <- student_term_group(rows, student_terms, by = "classification")
    rows$student_group <- rows$group
    rows$group <- NULL
    attr(rows, "graded_edge") <- graded_edge
  }
  if ("major" %in% group_cols) {
    # The major each attempt's student held that term, off the student-term
    # table; a row with no student-term stops the call.
    rows$major <- student_term_major(rows, student_terms)
  }
  format_gaps <- NULL
  left_out <- NULL
  if (length(intersect(group_cols, SECTION_FORMAT_COLS)) > 0L || program_only == "leave_out") {
    # Each attempt under its section's format: the length from its own part of
    # term, the delivery from the schedule's row for its term and CRN.
    if (is.null(sections) || is.null(formats)) {
      stop("[dfw-term-series.R] a format column, or leaving out a program's own sections, reads the schedule and the ",
           "format file. Pass sections = cedar_sections and formats = CEDAR_SECTION_FORMATS.", call. = FALSE)
    }
    graded_edge <- attr(rows, "graded_edge")
    rows <- attach_section_format(rows, sections, formats)
    if (program_only == "leave_out") {
      rows <- leave_out_program_sections(rows)
      left_out <- attr(rows, "program_only_left_out")
      if (nrow(rows) == 0L) {
        stop("[dfw-term-series.R] every attempt in scope is in a section kept for one program's own students.",
             call. = FALSE)
      }
    }
    # The gaps on the parts of the format this series reads.
    format_gaps <- section_format_gaps(rows)
    format_gaps <- format_gaps[SECTION_FORMAT_COLS[format_gaps$axis] %in% group_cols, , drop = FALSE]
    attr(rows, "graded_edge") <- graded_edge
  }
  terms <- summarize_attempt_outcomes(rows, c(group_cols, "term")) %>%
    dplyr::mutate(in_trend = n_attempts >= min_term_n) %>%
    dplyr::arrange(dplyr::across(dplyr::all_of(group_cols)), term)
  trend <- terms %>%
    dplyr::filter(in_trend) %>%
    dplyr::transmute(dplyr::across(dplyr::all_of(group_cols)), term, k = n_dfw, n = n_attempts) %>%
    compute_rate_trend(group_cols, min_terms = min_trend_terms)
  cedar_debug("[dfw-term-series.R] ", nrow(terms), " group-terms, ", nrow(trend), " lines")
  list(
    terms = terms,
    trend = trend,
    meta = list(term_type = opt$term_type, level = opt$level %||% "lower", campus = opt$campus,
                group_cols = group_cols, graded_edge = attr(rows, "graded_edge"),
                min_term_n = min_term_n, min_trend_terms = min_trend_terms, format_gaps = format_gaps,
                program_only = program_only, program_only_left_out = left_out)
  )
}
