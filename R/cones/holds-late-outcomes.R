# holds-late-outcomes.R — Do students who register late for a term, with a
# hold in front of them or without one, get more D, F and W grades in it?
#
# The students are holds_returning_registrations()'s (branches/holds.R) with
# a registration date, whose next term has grades
# (cedar_longitudinal_edge(grade_dependent = TRUE)). Each keeps the group
# holds_next_term_population() gave them on the opening day and the band
# registration_timing_band() gave their first registration. The term's
# outcomes are their rows of cedar_attempts in that next term, at every
# campus (the question is the student's term, not a course's), counted by
# summarize_attempt_outcomes(): a rate is the share of the cell's graded
# attempts that ended in a D, an F or a withdrawal, never a share of
# students.
#
# Students who register late walk into the term with lower GPAs, so every
# rate is also given within each band of that GPA (attach_gpa_position(),
# entering_gpa_band()). A student whose record cannot place one is counted in
# the "all" rows only. A rate needs opt$min_n students in its cell.
#
# This is a difference between groups, never a cause: a student who registers
# late differs from one who registers early in ways a GPA does not hold.
#
# Depends on: holds_next_term_population(), holds_returning_registrations()
#             (branches/holds.R)
#             CEDAR_REGISTRATION_TIMING (branches/registration-dates.R)
#             attempt_outcome_flags() (branches/attempts.R)
#             summarize_attempt_outcomes() (branches/course-attempts.R)
#             build_gpa_timeline(), attach_gpa_position() (branches/gpa-timeline.R)
#             entering_gpa_band(), CEDAR_ENTERING_GPA_BANDS (branches/comparison.R)
#             cedar_longitudinal_edge() (branches/data-edges.R)

# The rows that read every student, whatever GPA they came in with.
HOLDS_LATE_ALL_GPA <- "all"
# A cell's rate is given when it holds this many students.
CEDAR_HOLDS_LATE_MIN_N <- 20L

#' The term's D, F and W share by when students registered and their hold
#'
#' @param student_terms,holds,codes,terms,degrees As get_holds_return().
#' @param registered_on As get_hold_clearing(): first_registration_dates()
#'   with `section_starts`.
#' @param attempts `cedar_attempts`.
#' @param opt `level` (required) and `terms`, as holds_next_term_population();
#'   `data_edges` (required: cedar_data_edges() output); `min_n`, the
#'   students a cell needs for its rate (default CEDAR_HOLDS_LATE_MIN_N).
#' @return A list: `rates`, one row per GPA band (HOLDS_LATE_ALL_GPA, then
#'   CEDAR_ENTERING_GPA_BANDS), group and registration band (`gpa_band`,
#'   `group`, `timing`, `students`, `attempts`, `n_dfw`, `dfw_pct`, NA under
#'   `min_n` students or with no graded attempt, and `gpa_mean`, the cell's
#'   mean GPA coming in); `edge` (the last term read for grades); `terms`
#'   (the next terms read); `min_n`; `n_students`; `n_not_graded` (returning
#'   students with a registration date whose next term has no grades yet);
#'   `n_no_gpa` (students in no GPA band); `level`.
get_late_registration_outcomes <- function(student_terms, holds, codes, terms, degrees, registered_on, attempts,
                                           opt = list()) {
  missing <- setdiff(c("student_id", "term", "outcome_category", "final_grade"), names(attempts))
  if (length(missing)) {
    stop("[holds-late-outcomes.R] attempts needs column(s): ", paste(missing, collapse = ", "), call. = FALSE)
  }
  edge <- cedar_longitudinal_edge(opt$data_edges, grade_dependent = TRUE)
  if (is.null(edge)) {
    stop("[holds-late-outcomes.R] get_late_registration_outcomes() needs opt$data_edges with the settled ",
         "and graded edges; refusing to read grades without them.", call. = FALSE)
  }
  min_n <- as.integer(opt$min_n %||% CEDAR_HOLDS_LATE_MIN_N)
  pop <- holds_next_term_population(student_terms, holds, codes, terms, degrees, opt)
  dated <- holds_returning_registrations(pop, registered_on) %>%
    dplyr::filter(timing != "no_date") %>%
    dplyr::mutate(timing = factor(as.character(timing),
                                  levels = setdiff(names(CEDAR_REGISTRATION_TIMING), "no_date")))
  graded <- dplyr::filter(dated, next_term <= edge)

  # The GPA each walked into the next term with, and its band.
  ids <- unique(graded$student_id)
  placed <- attach_gpa_position(graded, build_gpa_timeline(student_terms, opt = list(student_ids = ids)),
                                term_col = "next_term")
  known <- placed$timeline_valid %in% TRUE & !is.na(placed$gpa_entering)
  placed$gpa_band <- NA_character_
  placed$gpa_band[known] <- as.character(entering_gpa_band(placed$gpa_entering[known]))
  placed$gpa_entering[!known] <- NA_real_
  placed <- dplyr::select(placed, student_id, next_term, group, timing, gpa_band, gpa_entering)
  # Every student once under "all", and once more under their own band.
  both <- function(rows) {
    dplyr::bind_rows(dplyr::mutate(rows, gpa_band = HOLDS_LATE_ALL_GPA), dplyr::filter(rows, !is.na(gpa_band)))
  }
  keys <- c("gpa_band", "group", "timing")
  cells <- both(placed) %>%
    dplyr::summarize(students = dplyr::n(),
                     gpa_mean = if (any(!is.na(gpa_entering))) mean(gpa_entering, na.rm = TRUE) else NA_real_,
                     .by = dplyr::all_of(keys))

  # A student's attempts in the term they registered for, and no other: the
  # join on student and term is what keeps another term's grades out.
  mine <- attempts[attempts$student_id %in% ids, c("student_id", "term", "outcome_category", "final_grade")]
  classified <- attempt_outcome_flags(mine) %>%
    dplyr::mutate(next_term = as.integer(term)) %>%
    dplyr::inner_join(dplyr::select(placed, -gpa_entering), by = c("student_id", "next_term"))
  outcomes <- summarize_attempt_outcomes(both(classified), keys)
  if (nrow(outcomes) == 0L) {
    outcomes <- tibble::tibble(gpa_band = character(), group = placed$group[0], timing = placed$timing[0],
                               n_attempts = integer(), n_dfw = integer(), dfw_pct = numeric())
  }

  gpa_levels <- c(HOLDS_LATE_ALL_GPA, CEDAR_ENTERING_GPA_BANDS)
  rates <- tidyr::expand_grid(gpa_band = gpa_levels,
                              group = factor(CEDAR_HOLD_GROUPS, levels = CEDAR_HOLD_GROUPS),
                              timing = factor(levels(placed$timing), levels = levels(placed$timing))) %>%
    dplyr::left_join(cells, by = keys) %>%
    dplyr::left_join(dplyr::select(outcomes, dplyr::all_of(keys), attempts = n_attempts, n_dfw, dfw_pct),
                     by = keys) %>%
    dplyr::mutate(gpa_band = factor(gpa_band, levels = gpa_levels),
                  students = dplyr::coalesce(students, 0L),
                  attempts = dplyr::coalesce(as.integer(attempts), 0L),
                  n_dfw = dplyr::coalesce(as.integer(n_dfw), 0L),
                  dfw_pct = dplyr::if_else(students >= min_n & attempts > 0L, dfw_pct, NA_real_)) %>%
    dplyr::select(gpa_band, group, timing, students, attempts, n_dfw, dfw_pct, gpa_mean) %>%
    dplyr::arrange(gpa_band, group, timing)

  cedar_debug(sprintf("[holds-late-outcomes.R] %d students read through %s; %d past the graded edge",
                      nrow(graded), edge, nrow(dated) - nrow(graded)))
  list(rates = rates, edge = edge, terms = sort(unique(graded$next_term)), min_n = min_n,
       n_students = nrow(graded), n_not_graded = nrow(dated) - nrow(graded), n_no_gpa = sum(!known),
       level = pop$level)
}
