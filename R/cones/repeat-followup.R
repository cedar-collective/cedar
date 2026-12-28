# After a D, F or W, who takes the course again?
#
# One question: of the attempts that ended in a DFW grade, how many of their
# students took the course again within a year, were enrolled in the year but
# did not take it, or did not enroll again; for everyone and by group.
#
# The attempts are the DFW pages' (prepare_dfw_attempts(): one term type, the
# courses in scope). The year is the three terms after, through the same season
# a year later, and an attempt whose year is not over at the graded edge is not
# judged. Taking the course again is a graded attempt or late withdrawal, on
# any campus, as flag_repeat_attempts() counts one. Left out, and counted: an
# attempt by a student who had passed the course before (not a course to pass),
# and one in the term a student finished a degree.
#
# get_course_retake_timing() (cones/course-retake-timing.R) asks when one named
# course is taken again, and reads neither enrollment nor groups. Extending it
# would change what its "not within a year" holds for Course Reports.
#
# Depends on: prepare_dfw_attempts(), dfw_window_terms() (branches/dfw-scope.R),
#             flag_repeat_attempts() (branches/repeat-attempts.R),
#             attach_student_term(), student_term_group()
#             (branches/student-terms.R), cedar_longitudinal_edge()
#             (branches/data-edges.R)
#
# Exported functions:
#   get_repeat_followup(attempts, student_terms, groups, opt)

REPEAT_FOLLOWUPS <- c("again", "enrolled", "gone")
# The groupings the cone adds itself: everyone, and class standing.
REPEAT_FOLLOWUP_ALL <- "all"
REPEAT_FOLLOWUP_STANDING <- "standing"

# Counts of each follow-up by `cols`.
.repeat_followup_count <- function(rows, cols) {
  rows %>%
    dplyr::group_by(dplyr::across(dplyr::all_of(cols))) %>%
    dplyr::summarize(n_dfw = dplyr::n(), n_again = sum(followup == "again"),
                     n_enrolled = sum(followup == "enrolled"), n_gone = sum(followup == "gone"), .groups = "drop")
}

#' What students did in the year after a DFW grade, by group
#'
#' @param attempts The attempt measure table (`cedar_attempts`), whole.
#' @param student_terms `cedar_student_terms`: `enrolled`, `degree_awarded` and
#'   the classification.
#' @param groups A named list, one table a grouping (`student_id`, `term`,
#'   `group`), as student_term_group_tables() gives it.
#' @param opt prepare_dfw_attempts()' options (`term_type` required, `level`,
#'   `campus`, `college`, `dept_code`, `data_edges` required), plus `n_window`
#'   (judged terms pooled; default 3).
#' @return A list. `groups`: one row per grouping and group over the window
#'   (`all` first, then `standing`, then the groupings given): `n_dfw`,
#'   `n_again`, `n_enrolled`, `n_gone`, and `others_dfw`, `others_again`, the
#'   grouping's other students (0 for `all`). `by_term`: the same counts for
#'   each judged term. `meta`: `window_terms`, `judged_through`,
#'   `graded_edge`, `n_passed_before`, `n_degree` (left out of the window) and
#'   `n_too_recent` (of the type's later terms). No judged attempt gives
#'   tables with no rows.
get_repeat_followup <- function(attempts, student_terms, groups, opt = list()) {
  if (!is.list(groups) || is.data.frame(groups) || is.null(names(groups)) ||
      any(names(groups) %in% c("", REPEAT_FOLLOWUP_ALL, REPEAT_FOLLOWUP_STANDING))) {
    stop("[repeat-followup.R] groups is a named list, one table a grouping, none named \"",
         REPEAT_FOLLOWUP_ALL, "\" or \"", REPEAT_FOLLOWUP_STANDING, "\".", call. = FALSE)
  }
  for (g in names(groups)) {
    if (dplyr::n_distinct(groups[[g]]$student_id, groups[[g]]$term) < nrow(groups[[g]])) {
      stop("[repeat-followup.R] groups$", g, " has more than one group for a student-term.", call. = FALSE)
    }
  }
  missing <- setdiff(c("student_id", "term", "enrolled", "degree_awarded"), names(student_terms))
  if (length(missing)) {
    stop("[repeat-followup.R] student_terms lacks ", paste(missing, collapse = ", "), ".", call. = FALSE)
  }
  edge <- cedar_longitudinal_edge(opt$data_edges, grade_dependent = TRUE)
  if (is.null(edge)) {
    stop("[repeat-followup.R] opt$data_edges must carry the settled and graded edges.", call. = FALSE)
  }
  rows <- prepare_dfw_attempts(attempts, opt)
  graded_edge <- attr(rows, "graded_edge")
  rows <- rows %>%
    dplyr::filter(outcome == "dfw") %>%
    dplyr::mutate(term = as.integer(term)) %>%
    dplyr::select(student_id, subject_course, campus, term)
  too_recent <- rows$term + 100L > edge
  n_too_recent <- sum(too_recent)
  rows <- rows[!too_recent, , drop = FALSE]

  empty_groups <- tibble::tibble(grouping = character(), group = character(), n_dfw = integer(), n_again = integer(),
                                 n_enrolled = integer(), n_gone = integer())
  meta <- list(window_terms = integer(), judged_through = as.integer(edge) - 100L, graded_edge = graded_edge,
               n_passed_before = 0L, n_degree = 0L, n_too_recent = n_too_recent)
  none <- list(groups = dplyr::mutate(empty_groups, others_dfw = integer(), others_again = integer()),
               by_term = dplyr::mutate(empty_groups, term = integer()), meta = meta)
  if (nrow(rows) == 0L) return(none)

  window <- dfw_window_terms(rows, opt$n_window %||% 3L)
  rows <- rows %>%
    flag_repeat_attempts(attempts) %>%
    attach_student_term(student_terms, "degree_awarded")
  passed <- rows$attempt_kind == "after_pass"
  degree <- !passed & rows$degree_awarded %in% TRUE
  in_window <- rows$term %in% window
  meta$window_terms <- sort(window)
  meta$n_passed_before <- sum(passed & in_window)
  meta$n_degree <- sum(degree & in_window)
  rows <- rows[!passed & !degree, , drop = FALSE]
  if (nrow(rows) == 0L) { none$meta <- meta; return(none) }

  rows$.row <- seq_len(nrow(rows))
  within_year <- function(later, by) {
    rows %>%
      dplyr::inner_join(later, by = by, relationship = "many-to-many") %>%
      dplyr::filter(.later > term, .later <= term + 100L) %>%
      dplyr::pull(.row) %>%
      unique()
  }
  # CAMPUS_ROLLUP: a course taken again on another campus is taken again; the
  # attempt it follows keeps its own campus.
  again <- within_year(
    attempts %>%
      dplyr::filter(!is.na(outcome), student_id %in% rows$student_id) %>%
      dplyr::distinct(student_id, subject_course, .later = as.integer(term)),
    c("student_id", "subject_course"))
  enrolled <- within_year(
    student_terms %>%
      dplyr::filter(enrolled %in% TRUE, student_id %in% rows$student_id) %>%
      dplyr::distinct(student_id, .later = as.integer(term)),
    "student_id")
  rows$followup <- dplyr::case_when(rows$.row %in% again ~ "again", rows$.row %in% enrolled ~ "enrolled", TRUE ~ "gone")

  standing <- student_term_group(rows, student_terms, by = "classification")
  standing_order <- levels(standing$group)
  tables <- c(
    stats::setNames(list(dplyr::mutate(rows, group = "Every student"),
                         dplyr::mutate(standing, group = as.character(group))),
                    c(REPEAT_FOLLOWUP_ALL, REPEAT_FOLLOWUP_STANDING)),
    lapply(groups, function(g) {
      dplyr::inner_join(rows, dplyr::select(g, student_id, term, group), by = c("student_id", "term"),
                        relationship = "many-to-one")
    }))
  counted <- dplyr::bind_rows(lapply(names(tables), function(g) {
    .repeat_followup_count(tables[[g]], c("group", "term")) %>% dplyr::mutate(grouping = g, .before = 1)
  }))
  pooled <- counted %>%
    dplyr::filter(term %in% window) %>%
    dplyr::group_by(grouping, group) %>%
    dplyr::summarize(dplyr::across(c(n_dfw, n_again, n_enrolled, n_gone), sum), .groups = "drop") %>%
    dplyr::group_by(grouping) %>%
    dplyr::mutate(others_dfw = sum(n_dfw) - n_dfw, others_again = sum(n_again) - n_again) %>%
    dplyr::ungroup()
  # Standing in its own order; the other groupings, most attempts first.
  place <- ifelse(pooled$grouping == REPEAT_FOLLOWUP_STANDING, match(pooled$group, standing_order), -pooled$n_dfw)
  pooled <- pooled[order(match(pooled$grouping, names(tables)), place), , drop = FALSE]
  cedar_debug("[repeat-followup.R] ", nrow(rows), " DFW attempts judged, ", n_too_recent, " too recent")
  list(groups = pooled, by_term = dplyr::arrange(counted, grouping, group, term), meta = meta)
}
