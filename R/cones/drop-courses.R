# drop-courses.R — Which courses lost students to drops in a term, and which
# lost more than they usually do?
#
# One question, for one complete term: course by course, how many of its
# registrations ended in an early drop and how many of its students withdrew
# after the drop deadline, against the course's own earlier offerings. Read off
# cedar_course_terms (the counts are drop-term-series.R's):
#
#   Grain             one row per course, teaching campus and part of term,
#                     the grain Regstats screens: a course's second-half
#                     sections are a row of their own
#   Its usual         the mean of the course's strictly earlier offerings of
#                     the same season, campus, college and part of term
#                     (prior_history_at(): add_prior_history_stats()'s
#                     statistics at one term, over the keys Regstats reads)
#   More than usual   screen_against_history(), direction "high": the
#                     count lies above its usual by more than `pct_sd` of the
#                     earlier offerings' population SD, by more than
#                     `min_impacted` students. The screen Regstats runs on
#                     drops, read one way. A course with fewer than two
#                     earlier offerings, or none that differed, is not
#                     screened, and is counted
#   Courses left out  the excluded-course list (uel: thesis, independent study
#                     and like enrollments, whose rows would crowd a list of
#                     courses); a course-term in the schedule with no class
#                     list, counted apart
#   Right edge        the term must be graded (on or before `last_graded`): a
#                     term in progress has not had its withdrawals yet
#                     (drop-term-series.R says why the graded edge)
#
# Not a claim about why students drop.
#
# Exported functions:
#   get_drop_courses(course_terms, opt)
#   DROP_COURSE_HISTORY_KEYS

# What makes an earlier offering the same course's: Regstats' history keys.
DROP_COURSE_HISTORY_KEYS <- c("campus", "college", "subject_course", "term_type", "part_term")

#' Each course's drops in one complete term, against its earlier offerings
#'
#' @param course_terms `cedar_course_terms`.
#' @param opt `term` (one graded term; required), `data_edges` (required:
#'   `last_graded`), `thresholds` (required: `min_impacted`, `pct_sd`),
#'   `campus` (teaching campus codes; NULL for every campus), `college`,
#'   `level`.
#' @return A list: `courses` (one row per course, campus and part of term with
#'   any registration in the term, none when the scope holds no course: `campus`, `college`, `subject_course`,
#'   `part_term`, `level`, `registrations`, `early_drops`, `early_share`,
#'   `at_census`, `late_withdrawals`, `late_share`, `earlier_terms` (earlier
#'   offerings read), `early_usual` / `late_usual` (their mean count),
#'   `early_usual_share` / `late_usual_share` (their mean share), `early_above`
#'   / `late_above` (raised as more than usual), `early_past` / `late_past`
#'   (students past the usual range; NA unless raised)); `meta` (`term`,
#'   `term_type`, `campus`, `college`, `level`, `thresholds`, `schedule_only`,
#'   `unscreened`: the rows with no usual range).
get_drop_courses <- function(course_terms, opt = list()) {
  required <- c(DROP_COURSE_HISTORY_KEYS, "term", "level", "cl_total", "dr_early", "dr_late", "census_enrl")
  missing <- setdiff(required, names(course_terms))
  if (length(missing) > 0L) {
    stop("[drop-courses.R] course_terms lacks: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  term <- opt[["term"]]
  if (length(term) != 1L || is.na(suppressWarnings(as.integer(term)))) {
    stop("[drop-courses.R] opt$term must be one term.", call. = FALSE)
  }
  term <- as.integer(term)
  complete_edge <- opt$data_edges[["last_graded"]]
  if (is.null(complete_edge)) stop("[drop-courses.R] opt$data_edges needs last_graded.", call. = FALSE)
  if (term > as.integer(complete_edge)) {
    stop("[drop-courses.R] ", term, " is after the last graded term (", complete_edge,
         "): its withdrawals are not all in.", call. = FALSE)
  }
  thresholds <- opt$thresholds
  if (is.null(thresholds[["min_impacted"]]) || is.null(thresholds[["pct_sd"]])) {
    stop("[drop-courses.R] opt$thresholds needs min_impacted and pct_sd.", call. = FALSE)
  }
  term_type <- unique(course_terms$term_type[course_terms$term == term])
  if (length(term_type) != 1L) {
    stop("[drop-courses.R] term ", term, " is not in course_terms with one term type.", call. = FALSE)
  }

  scope <- list(term_type = term_type, course_campus = opt$campus, course_college = opt$college,
                level = opt$level, uel = TRUE)
  rows <- filter_course_terms(course_terms, scope[!vapply(scope, is.null, logical(1))])
  rows <- rows[rows$term <= term, , drop = FALSE]

  # A course-term the schedule lists with no class list: no registration is
  # known for it, so it is neither a row nor an earlier offering. A scope with
  # no course left (every one on the excluded list, say) has no rows: an
  # answer, not an error.
  schedule_only <- is.na(rows$cl_total)
  n_schedule_only <- sum(schedule_only & rows$term == term)
  rows <- rows[!schedule_only, , drop = FALSE]
  if (anyNA(rows[c("cl_total", "dr_early", "dr_late", "census_enrl")])) {
    stop("[drop-courses.R] a course-term with class-list rows has no count of its drops.", call. = FALSE)
  }

  target <- rows %>%
    dplyr::ungroup() %>%
    dplyr::mutate(early_share = dplyr::if_else(cl_total > 0, dr_early / cl_total, NA_real_),
                  late_share = dplyr::if_else(census_enrl > 0, dr_late / census_enrl, NA_real_)) %>%
    prior_history_at(c("dr_early", "dr_late", "early_share", "late_share"),
                     DROP_COURSE_HISTORY_KEYS, "term", term)

  raised <- function(value, mean, sd) {
    hit <- screen_against_history(target, value, mean, sd, thresholds, "high")
    key <- function(df) do.call(paste, c(df[DROP_COURSE_HISTORY_KEYS], sep = "\r"))
    hit$impacted[match(key(target), key(hit))]
  }
  early_past <- raised("dr_early", "dr_early_hist_mean", "dr_early_hist_sd")
  late_past <- raised("dr_late", "dr_late_hist_mean", "dr_late_hist_sd")
  screenable <- function(sd) !is.na(sd) & sd > 0

  courses <- tibble::tibble(
    campus = target$campus, college = target$college, subject_course = target$subject_course,
    part_term = target$part_term, level = target$level,
    registrations = target$cl_total, early_drops = target$dr_early, early_share = target$early_share,
    at_census = target$census_enrl, late_withdrawals = target$dr_late, late_share = target$late_share,
    earlier_terms = target$dr_early_hist_n,
    early_usual = target$dr_early_hist_mean, early_usual_share = target$early_share_hist_mean,
    late_usual = target$dr_late_hist_mean, late_usual_share = target$late_share_hist_mean,
    early_above = !is.na(early_past), late_above = !is.na(late_past),
    early_past = early_past, late_past = late_past
  ) %>%
    dplyr::arrange(dplyr::desc(late_withdrawals), dplyr::desc(early_drops), subject_course, campus)
  cedar_debug("[drop-courses.R] ", nrow(courses), " course-terms in ", term, "; ",
              sum(courses$early_above), " early and ", sum(courses$late_above), " late above their usual")
  list(
    courses = courses,
    meta = list(term = term, term_type = term_type, campus = opt$campus, college = opt$college,
                level = opt$level, thresholds = thresholds[c("min_impacted", "pct_sd")],
                schedule_only = n_schedule_only,
                unscreened = c(early = sum(!screenable(target$dr_early_hist_sd)),
                               late = sum(!screenable(target$dr_late_hist_sd))))
  )
}
