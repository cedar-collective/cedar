# The course-term counts of drops, with the group each student was in
#
# Courses > Drops reads who drops with the counts it reads its courses with:
# registrations, early drops, students at census and late withdrawals. Here
# they are counted off cedar_attempts (one row per student, course, campus and
# term: each graded term's registered, early-drop and late-drop rows; audits
# are not on it), each row's student placed by cedar_student_terms. The rows
# come back in cedar_course_terms' shape (term, term_type, campus, college,
# level, part_term and the four counts) with one column a grouping, so
# get_drop_term_series() reads them as it reads the course-terms.
#
# The groupings (DROP_STUDENT_SPLITS), each a column:
#   classification  where the student stood when the term began:
#                   student_term_group()'s split (a first term here, the
#                   stages, a start not known)
#   first_term      a first term here, first-time or transfer, or continuing:
#                   student_term_group()'s split
#   load            the credits the student carried at census, every course
#                   and campus: still registered at the end of the term or
#                   withdrawn from late (attempted_unm_credits, which counts a
#                   late withdrawal since I151). Banded at
#                   FULL_TIME_TERM_CREDITS, a four-year pace and
#                   HEAVY_TERM_CREDITS for the institution's first student
#                   level (the first row of student_levels.csv, as Graduation
#                   reads it); every other level is one group, its loads not
#                   being the same kind. The load is what was left after any
#                   early drop, so a page reads only late withdrawals by it:
#                   a student who dropped early from 13 credits to 10 is
#                   under 12 because of the drop
#   major           the student's primary major that term
#                   (primary_major_code); a student with none on record is a
#                   group of its own
#
# Right edge: cedar_attempts ends at last_graded, so every term here is
# complete. Its counts differ from cedar_course_terms' by its audits, a handful
# of rows a term.
#
# Exported functions:
#   drop_counts_by_student(attempts, student_terms, opt)
#   drop_load_labels(), DROP_STUDENT_SPLITS, DROP_LOAD_OTHER_LEVELS, DROP_NO_MAJOR

DROP_STUDENT_SPLITS <- c("classification", "first_term", "load", "major")
DROP_LOAD_OTHER_LEVELS <- "Every other level"
# A major's group is its code; a student with no major on record is in this one.
DROP_NO_MAJOR <- "No major on record"

#' The load bands' names, lightest first
#'
#' @param breaks The lower edge of each band after the first (credits).
#' @return Character: "Under 12 credits", "12 to 14 credits", ..., "18 or more credits".
drop_load_labels <- function(breaks = c(FULL_TIME_TERM_CREDITS, DEGREE_PACE_TERM_CREDITS[["four_year"]],
                                        HEAVY_TERM_CREDITS)) {
  breaks <- as.integer(breaks)
  c(paste0("Under ", breaks[[1]], " credits"),
    if (length(breaks) > 1L) paste0(breaks[-length(breaks)], " to ", breaks[-1] - 1L, " credits"),
    paste0(breaks[[length(breaks)]], " or more credits"))
}

#' Each course-term's drops, counted apart by a grouping of its students
#'
#' @param attempts `cedar_attempts`.
#' @param student_terms `cedar_student_terms`.
#' @param opt `campus` (teaching campus codes; NULL for every campus),
#'   `term_type` (NULL for every type), `main_level` (default: the first
#'   student level in student_levels.csv).
#' @return One row per term, term type, teaching campus, college, course
#'   level, part of term and the four groupings' values: `cl_total`
#'   (registrations), `dr_early`, `dr_late`, `census_enrl` (registered plus
#'   withdrawn late). Each grouping's column a factor in the order a page
#'   lists it, but `major`, a major code (character).
drop_counts_by_student <- function(attempts, student_terms, opt = list()) {
  need <- c("student_id", "term", "campus", "college", "level", "part_term", "registration_status_code")
  missing <- setdiff(need, names(attempts))
  if (length(missing) > 0L) stop("[drop-students.R] attempts lacks: ", paste(missing, collapse = ", "), call. = FALSE)
  need_st <- c("student_id", "term", "student_level", "attempted_unm_credits", "primary_major_code")
  missing <- setdiff(need_st, names(student_terms))
  if (length(missing) > 0L) {
    stop("[drop-students.R] student_terms lacks: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  main_level <- opt$main_level %||% names(CEDAR_STUDENT_LEVEL_LABELS)[[1]]

  # The scope is picked before a column is copied: the attempts are the
  # largest table the app holds.
  term_type <- suppressMessages(add_term_type_col(data.frame(term = attempts$term), "term"))$term_type
  keep <- (is.null(opt$campus) | attempts$campus %in% opt$campus) &
    (is.null(opt$term_type) | term_type %in% opt$term_type)
  rows <- attempts[keep, need, drop = FALSE]
  rows$term_type <- term_type[keep]
  known <- c(STATUS_REGISTERED, STATUS_DROP_EARLY, STATUS_DROP_LATE)
  if (!all(rows$registration_status_code %in% known)) {
    stop("[drop-students.R] attempts holds a status that is no registration, early drop or late drop: ",
         paste(setdiff(unique(rows$registration_status_code), known), collapse = ", "), call. = FALSE)
  }

  # Each student-term placed once, then every row its student's.
  keys <- unique(rows[c("student_id", "term")])
  at <- match(paste(keys$student_id, keys$term), paste(student_terms$student_id, student_terms$term))
  if (anyNA(at)) {
    stop("[drop-students.R] ", sum(is.na(at)), " student-term(s) of the attempts have no row on ",
         "cedar_student_terms; the two tables were not built from the same class lists.", call. = FALSE)
  }
  st <- student_terms[at, need_st, drop = FALSE]
  keys$classification <- student_term_group(keys, student_terms, by = "classification")$group
  keys$first_term <- student_term_group(keys, student_terms, by = "first_term")$group
  bands <- drop_load_labels()
  band <- as.character(cut(st$attempted_unm_credits, c(-Inf, FULL_TIME_TERM_CREDITS, DEGREE_PACE_TERM_CREDITS[["four_year"]],
                                      HEAVY_TERM_CREDITS, Inf), labels = bands, right = FALSE))
  keys$load <- factor(ifelse(st$student_level %in% main_level, band, DROP_LOAD_OTHER_LEVELS),
                      levels = c(bands, DROP_LOAD_OTHER_LEVELS))
  keys$major <- ifelse(is.na(st$primary_major_code) | !nzchar(st$primary_major_code),
                       DROP_NO_MAJOR, st$primary_major_code)
  row_at <- match(paste(rows$student_id, rows$term), paste(keys$student_id, keys$term))
  for (split in DROP_STUDENT_SPLITS) rows[[split]] <- keys[[split]][row_at]

  early <- rows$registration_status_code %in% STATUS_DROP_EARLY
  late <- rows$registration_status_code %in% STATUS_DROP_LATE
  rows$.early <- early
  rows$.late <- late
  out <- rows %>%
    dplyr::group_by(dplyr::across(dplyr::all_of(c("term", "term_type", "campus", "college", "level", "part_term",
                                                  DROP_STUDENT_SPLITS)))) %>%
    dplyr::summarize(cl_total = dplyr::n(), dr_early = sum(.early), dr_late = sum(.late),
                     census_enrl = as.numeric(sum(!.early)), .groups = "drop")
  cedar_debug("[drop-students.R] ", nrow(rows), " attempts in ", length(unique(rows$term)), " terms; ",
              nrow(out), " course-term-group rows")
  out
}
