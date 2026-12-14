# census-enrollment.R — a scope's students at census, term by term
#
# Answers: how many students did a scope of courses (a college's, a
# department's) hold at census each term, and is that rising or falling?
#
# A filter and a sum over cedar_course_terms, scoped by filter_course_terms():
# `census_enrl` is the class list's count at the 15th day of instruction
# (registered + late drops, add_census_enrl()), each listing's own students, so
# a crosslisted class's students are counted once, under the listing they
# registered in. A student in two of the scope's courses is two registrations.
# A row with no class-list side (`census_enrl` NA: a schedule row no student is
# on) is left out of the sum and counted (`n_no_class_list`).
#
# A scope can be grouped by something the course-terms do not hold, such as a
# course's Gen Ed area: `opt$course_groups` names each course's group, and only
# its courses are counted.
#
# The series stops at the last settled term (`last_enrolled_complete`): a term
# still enrolling has no census yet. One term type at a time, so the trend
# compares like with like. A count's trend is compute_rate_trend() over the
# count with a counting error (its square root); the terms' own scatter guards
# the verdict, as it does a rate's.
#
#   get_census_enrollment()   the series by term (and group), each group's trend

#' A scope's registrations at census, term by term
#'
#' @param course_terms `cedar_course_terms`.
#' @param opt `data_edges` (required: the series stops at
#'   `last_enrolled_complete`), `term_type` (required, one), `group_cols`
#'   (default "level": a line a course level), `course_groups` (optional: a
#'   table keyed by `subject_course`, a course id, one row a course, whose
#'   other columns are groups to name in `group_cols`; only its courses are
#'   counted), and any scope filter_course_terms() answers (`course_college`,
#'   `course_campus`, `dept_code`, `level`, ...).
#' @return list(`series`: one row per group and term with `census_enrl` (NA
#'   when no row of the group-term has a class-list side), `n_rows` (the
#'   course-term rows) and `n_no_class_list`; `trend`: one row per group,
#'   compute_rate_trend()'s columns; `meta`: `edge`, `term_type`,
#'   `group_cols`, `college` and `campus` (the scope's), `n_no_class_list`).
get_census_enrollment <- function(course_terms, opt = list()) {
  need <- c("term", "term_type", "campus", "college", "level", "census_enrl")
  missing <- setdiff(need, names(course_terms))
  if (length(missing)) {
    stop("[census-enrollment.R] get_census_enrollment(): course_terms lacks ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  edge <- opt$data_edges[["last_enrolled_complete"]]
  if (is.null(edge) || length(edge) != 1L || is.na(edge)) {
    stop("[census-enrollment.R] get_census_enrollment(): opt$data_edges needs last_enrolled_complete.",
         call. = FALSE)
  }
  term_type <- opt$term_type
  if (length(term_type) != 1L || is.na(term_type)) {
    stop("[census-enrollment.R] get_census_enrollment(): opt$term_type must be one term type: a trend compares ",
         "like terms.", call. = FALSE)
  }
  group_cols <- opt$group_cols %||% "level"
  groups <- opt$course_groups
  if (!is.null(groups)) {
    if (!"subject_course" %in% names(groups)) {
      stop("[census-enrollment.R] get_census_enrollment(): opt$course_groups must be keyed by subject_course.",
           call. = FALSE)
    }
    if (anyDuplicated(groups$subject_course)) {
      stop("[census-enrollment.R] get_census_enrollment(): opt$course_groups names a course twice: each course ",
           "is in one group.", call. = FALSE)
    }
    clash <- intersect(setdiff(names(groups), "subject_course"), names(course_terms))
    if (length(clash)) {
      stop("[census-enrollment.R] get_census_enrollment(): opt$course_groups' ", paste(clash, collapse = ", "),
           " is already a course-terms column.", call. = FALSE)
    }
    course_terms <- course_terms %>% inner_join(groups, by = "subject_course")
  }
  missing <- setdiff(group_cols, names(course_terms))
  if (length(missing)) {
    stop("[census-enrollment.R] get_census_enrollment(): no column ", paste(missing, collapse = ", "),
         " to group by.", call. = FALSE)
  }

  scope <- opt[setdiff(names(opt), c("data_edges", "group_cols", "course_groups"))]
  rows <- filter_course_terms(course_terms, scope) %>%
    ungroup() %>%
    filter(term <= edge)

  # n_no_class_list before census_enrl: summarize() reads a column it has
  # already replaced.
  series <- rows %>%
    group_by(across(all_of(c(group_cols, "term")))) %>%
    summarize(n_rows = n(), n_no_class_list = sum(is.na(census_enrl)),
              census_enrl = if (all(is.na(census_enrl))) NA_integer_ else as.integer(sum(census_enrl, na.rm = TRUE)),
              .groups = "drop") %>%
    arrange(across(all_of(c(group_cols, "term"))))

  counted <- series %>% filter(!is.na(census_enrl), census_enrl > 0L)
  trend <- compute_rate_trend(
    counted %>% transmute(across(all_of(group_cols)), term, value = census_enrl, se = sqrt(census_enrl)),
    group_cols = group_cols)

  cedar_debug("[census-enrollment.R] ", nrow(series), " group-terms through ", edge, "; ",
              sum(series$n_no_class_list), " course-term rows with no class-list side left out")
  list(series = series, trend = trend,
       meta = list(edge = edge, term_type = term_type, group_cols = group_cols, college = opt$course_college,
                   campus = opt$course_campus, n_no_class_list = sum(series$n_no_class_list)))
}
