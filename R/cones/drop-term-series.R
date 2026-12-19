# drop-term-series.R — How many students drop courses, term by term?
#
# One question: each term of one type (a fall's students are not a spring's),
# how many registrations ended in an early drop, and how many students
# withdrew after the drop deadline, for the courses in scope as a whole or
# group by group: the course's college, its level, how long its sections ran
# (`length_format`, the caller's section_format_name() over the part of term),
# or the campus that taught it. Read off cedar_course_terms, where each of
# these is counted once, or off drop_counts_by_student()'s rows (the same
# counts with the group each student was in: class standing, first term or
# continuing, credit load, the major's college), read the same way:
#
#   Registrations     cl_total: every registration that was not a waitlist,
#                     still registered or dropped (ever registered)
#   Early drops       dr_early: dropped before the drop deadline (DR, DD). No
#                     grade, never a DFW
#   At census         census_enrl: still registered plus the late withdrawals
#                     (add_census_enrl())
#   Late withdrawals  dr_late: withdrew after the drop deadline (DG, DW)
#   Rates             early drops of every registration; late withdrawals of
#                     the students at census. A group-term with fewer than
#                     `min_term_n` students at census is listed and not drawn.
#   Right edge        descriptive (right-edge-policy.md): every term to
#                     `last_enrolled` is read. A term after `last_graded` is in
#                     progress (cedar_term_in_progress()): its counts are so
#                     far, marked so and kept out of the trend. Not `last_enrolled_complete`: a term
#                     settles two weeks in, while its late withdrawals come in
#                     until it ends and a second-half or intersession
#                     section's early drops weeks after it began (Fall 2025's
#                     class list: DW dated November and December, DR October
#                     and December). A graded term has ended, every part of it.
#   Not counted       a course-term the schedule lists with no class-list row:
#                     no registration is known for it (NA, never zero). They
#                     are counted in `meta`, never read as no drops.
#
# Not a claim about why students drop: the class list records that they did.
#
# Exported functions:
#   get_drop_term_series(course_terms, opt, group_cols)
#   DROP_SERIES_GROUPS

# What a series may be read apart by: columns of cedar_course_terms, and the
# student groupings drop_counts_by_student() adds.
DROP_SERIES_GROUPS <- c("college", "level", "length_format", "campus", DROP_STUDENT_SPLITS)

#' Early drops and late withdrawals term by term, with their trends
#'
#' @param course_terms `cedar_course_terms`, or drop_counts_by_student()'s rows.
#' @param opt `term_type` (one of fall, spring, summer; required),
#'   `data_edges` (required: `last_enrolled` and `last_graded`),
#'   `campus` (teaching campus codes; NULL for every campus), `college`,
#'   `level` (course levels), `from_term`, `to_term`, `min_term_n` (default 30)
#'   and `min_trend_terms` (default 4).
#' @param group_cols `character()` for the courses in scope as a whole, or
#'   columns of `DROP_SERIES_GROUPS` to read apart (`length_format` is the
#'   caller's: section_format_name("length", part_term, formats)).
#' @return A list: `terms` (one row per group and term: `registrations`,
#'   `early_drops`, `at_census`, `late_withdrawals`, `early_pct`, `late_pct`,
#'   `in_progress`, `shown` (at least `min_term_n` at census), `in_trend`
#'   (shown and not in progress)); `trend` (`early` and `late`:
#'   compute_rate_trend() over the terms in the trend); `meta` (`term_type`,
#'   `campus`, `college`, `level`, `group_cols`, `from_term`, `to_term`,
#'   `complete_edge` (`last_graded`), `last_enrolled`, `min_term_n`, `min_trend_terms`,
#'   `schedule_only`: the course-terms in scope with no class-list row).
get_drop_term_series <- function(course_terms, opt = list(), group_cols = character()) {
  if (length(setdiff(group_cols, DROP_SERIES_GROUPS)) > 0L) {
    stop("[drop-term-series.R] group_cols may hold only ", paste(DROP_SERIES_GROUPS, collapse = ", "), call. = FALSE)
  }
  required <- c("term", "term_type", "campus", "college", "level", group_cols,
                "cl_total", "dr_early", "dr_late", "census_enrl")
  missing <- setdiff(required, names(course_terms))
  if (length(missing) > 0L) {
    stop("[drop-term-series.R] course_terms lacks: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  term_type <- opt$term_type
  if (length(term_type) != 1L || !term_type %in% c("fall", "spring", "summer")) {
    stop("[drop-term-series.R] one term type is read at a time: fall, spring or summer.", call. = FALSE)
  }
  edges <- opt$data_edges
  last_enrolled <- edges[["last_enrolled"]]
  complete_edge <- edges[["last_graded"]]
  if (is.null(last_enrolled) || is.null(complete_edge)) {
    stop("[drop-term-series.R] opt$data_edges needs last_enrolled and last_graded.", call. = FALSE)
  }
  last_enrolled <- as.integer(last_enrolled)
  complete_edge <- as.integer(complete_edge)
  min_term_n <- as.integer(opt$min_term_n %||% 30L)
  min_trend_terms <- as.integer(opt$min_trend_terms %||% 4L)

  scope <- list(term_type = term_type, course_campus = opt$campus, course_college = opt$college, level = opt$level)
  rows <- filter_course_terms(course_terms, scope[!vapply(scope, is.null, logical(1))])
  if (nrow(rows) == 0L) stop("[drop-term-series.R] no ", term_type, " course-term is in scope.", call. = FALSE)
  from_term <- as.integer(opt$from_term %||% min(rows$term))
  to_term <- min(as.integer(opt$to_term %||% last_enrolled), last_enrolled)
  rows <- rows[rows$term >= from_term & rows$term <= to_term, , drop = FALSE]

  # A course-term the schedule lists and the class list has no row for: its
  # registrations are not known, so it is counted apart, never as no drops.
  schedule_only <- is.na(rows$cl_total)
  n_schedule_only <- sum(schedule_only)
  rows <- rows[!schedule_only, , drop = FALSE]
  if (nrow(rows) == 0L) {
    stop("[drop-term-series.R] no ", term_type, " registration is in scope.", call. = FALSE)
  }
  counts <- c("cl_total", "dr_early", "dr_late", "census_enrl")
  if (anyNA(rows[counts])) {
    stop("[drop-term-series.R] a course-term with class-list rows has no count of its drops.", call. = FALSE)
  }

  terms <- rows %>%
    dplyr::group_by(dplyr::across(dplyr::all_of(c(group_cols, "term")))) %>%
    dplyr::summarize(registrations = sum(cl_total), early_drops = sum(dr_early),
                     at_census = sum(census_enrl), late_withdrawals = sum(dr_late), .groups = "drop") %>%
    dplyr::mutate(
      early_pct = dplyr::if_else(registrations > 0, 100 * early_drops / registrations, NA_real_),
      late_pct = dplyr::if_else(at_census > 0, 100 * late_withdrawals / at_census, NA_real_),
      in_progress = cedar_term_in_progress(term, edges),
      shown = at_census >= min_term_n,
      in_trend = shown & !in_progress) %>%
    dplyr::arrange(dplyr::across(dplyr::all_of(group_cols)), term)

  trend_of <- function(k, n) {
    terms %>%
      dplyr::filter(in_trend) %>%
      dplyr::transmute(dplyr::across(dplyr::all_of(group_cols)), term, k = .data[[k]], n = .data[[n]]) %>%
      compute_rate_trend(group_cols, min_terms = min_trend_terms)
  }
  cedar_debug("[drop-term-series.R] ", nrow(terms), " group-terms; ", n_schedule_only,
              " course-terms in the schedule alone")
  list(
    terms = terms,
    trend = list(early = trend_of("early_drops", "registrations"), late = trend_of("late_withdrawals", "at_census")),
    meta = list(term_type = term_type, campus = opt$campus, college = opt$college, level = opt$level,
                group_cols = group_cols, from_term = from_term, to_term = to_term,
                complete_edge = complete_edge, last_enrolled = last_enrolled,
                min_term_n = min_term_n, min_trend_terms = min_trend_terms, schedule_only = n_schedule_only)
  )
}
