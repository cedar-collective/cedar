#' Summarize Student Demographics
#'
#' Flexible demographic summary function that groups students by any specified columns
#' (majors, classifications, or other demographic fields) and calculates enrollment
#' counts, means across terms, and percentages of course enrollment. This provides
#' insight into "who" is taking courses over time.
#'
#' Lives in branches/ because it is consumed by multiple cones
#' (course-demographics.R and waitlist.R).
#'
#' @param filtered_students Data frame of student enrollments from cedar_registrations table,
#'   already filtered by desired criteria. Must include: student_id, term, campus,
#'   college, subject_course, and any grouping column that describes the course
#'   row rather than the student.
#' @param student_terms The `cedar_student_terms` table. A grouping by
#'   `student_classification` or `major_code` reads the student's description
#'   off it (`student_classification`, `primary_major_code`), never off the
#'   class-list row (ADR-001 step 2); the class-list copies are dropped first.
#'   May be `NULL` only when no grouping column describes the student.
#' @param course_terms `cedar_course_terms`: the course enrollment each
#'   group's share is taken against (`registered`, summed over part of term
#'   for the course-terms the rows come from, and its mean across terms of one
#'   type), never recounted from the rows (ADR-001 step 7).
#' @param opt Options list containing:
#'   \itemize{
#'     \item \code{group_cols} - Character vector of column names to group by.
#'       If NULL, uses default: campus, college, term, term_type, major,
#'       student_classification, subject_course, course_title, level
#'   }
#'
#' @return Data frame with student demographic breakdown including:
#'   \describe{
#'     \item{count}{Number of distinct students in this group for THIS SPECIFIC TERM}
#'     \item{mean}{Average count across all terms OF THE SAME TERM_TYPE (e.g., avg across all falls).
#'       This is the key value used for plotting "average students per term type".}
#'     \item{registered}{Total course enrollment for this specific term}
#'     \item{registered_mean}{Average course enrollment across terms of same term_type}
#'     \item{term_pct}{Percentage of course enrollment this group represents IN THIS TERM
#'       (count / registered * 100)}
#'     \item{term_type_pct}{AVERAGE percentage across all terms of this term_type
#'       (mean / registered_mean * 100). This is what the pie charts display.}
#'   }
#'   Plus all columns specified in group_cols.
#'
#' @section Key Concept - Term Type Averaging:
#' The \code{mean} and \code{term_type_pct} columns answer: "On average, what percentage
#' of students in HIST 1105 are freshmen in fall semesters?" This averages across
#' Fall 2022, Fall 2023, Fall 2024, etc. to give a stable "typical" value.
#'
#' @seealso
#' \code{\link{get_course_demographics}} for the main entry point,
#' \code{\link{build_course_terms}} for the enrollment the shares are taken against
#'
#' @export
summarize_student_demographics <- function(filtered_students, student_terms, course_terms,
                                           opt = list()) {
  require_course_terms_build(course_terms, "summarize_student_demographics")
  message("[demographics.R] Welcome to summarize_student_demographics!")

  group_cols <- opt[["group_cols"]]

  if (is.null(group_cols)) {
    message("[demographics.R] No group_cols specified. Using defaults.")
    group_cols <- c("campus", "college", "term", "term_type",
                    "major_code", "student_classification", "subject_course", "course_title", "level")
  } else {
    message("[demographics.R] Using provided group_cols.")
    group_cols <- convert_param_to_list(group_cols)
    group_cols <- as.character(group_cols)
  }

  message("[demographics.R] group_cols: ", paste(group_cols, collapse = ", "))

  described <- intersect(group_cols, names(DEMOGRAPHIC_STUDENT_TERM_COLS))
  if (length(described) > 0L) {
    filtered_students <- attach_student_descriptions(filtered_students, student_terms, described)
  }

  # Group and count distinct students.
  summary <- filtered_students %>%
    group_by_at(group_cols) %>%
    distinct(student_id, .keep_all = TRUE) %>%
    summarize(.groups = "drop", count = n())

  # Materialize zero-count category rows for every offered term in the same
  # campus/course/term-type scope. Without these rows, a major present in one of
  # three fall terms gets averaged over one term rather than three and its
  # "typical fall" share is silently inflated.
  structural_cols <- intersect(
    c("campus", "college", "term", "term_type", "subject_course", "course_title", "level"),
    group_cols
  )
  category_cols <- setdiff(group_cols, structural_cols)
  scope_cols <- setdiff(structural_cols, "term")
  if ("term" %in% structural_cols && length(category_cols) > 0L) {
    offered_terms <- filtered_students %>%
      distinct(across(all_of(structural_cols)))
    categories <- summary %>%
      distinct(across(all_of(c(scope_cols, category_cols))))
    summary <- categories %>%
      inner_join(offered_terms, by = scope_cols, relationship = "many-to-many") %>%
      left_join(summary, by = group_cols) %>%
      mutate(count = coalesce(count, 0L)) %>%
      select(all_of(group_cols), count)
  }

  # Regroup without "term" to calculate means across terms
  average_cols <- setdiff(group_cols, "term")

  summary <- summary %>%
    group_by_at(average_cols) %>%
    mutate(mean = round(mean(count), digits = 1))

  # The course enrollment each share is taken against: the course-term
  # table's registered count, summed over part of term, for the course-terms
  # the rows come from; its mean across terms of one type is the counterpart
  # of `mean` above (over the same offered terms). A part-of-term or level
  # scope in opt reaches the table through its own filter; options about the
  # student or the grouping do not scope the denominator.
  denom_keys <- c("campus", "college", "term", "subject_course")
  scope_opt <- opt[setdiff(names(opt), c("group_cols", "reg_status_code", "registration_status_code",
                                         "classification", "student_campus"))]
  offered <- filtered_students %>%
    ungroup() %>%
    mutate(term = as.integer(term)) %>%
    distinct(across(all_of(denom_keys)))
  crse_enrollment <- filter_course_terms(course_terms, scope_opt) %>%
    filter(!is.na(registered)) %>%
    semi_join(offered, by = denom_keys) %>%
    group_by(across(all_of(c(denom_keys, "term_type")))) %>%
    summarize(registered = sum(registered), .groups = "drop") %>%
    group_by(campus, college, subject_course, term_type) %>%
    mutate(registered_mean = round(mean(registered), digits = 2)) %>%
    ungroup() %>%
    select(all_of(denom_keys), registered, registered_mean)
  if (nrow(crse_enrollment) < nrow(offered)) {
    stop("[demographics.R] summarize_student_demographics(): ", nrow(offered) - nrow(crse_enrollment),
         " course-term(s) in the rows have no registered count in cedar_course_terms; ",
         "the rows and the table must come from one class list.")
  }

  merge_sum_enrl <- merge(summary, crse_enrollment, by = c("campus", "college",
                                                           "term", "subject_course"))
  merge_sum_enrl <- merge_sum_enrl %>%
    group_by(campus, college, term, subject_course) %>%
    mutate(term_pct      = round(count / registered * 100, digits = 1)) %>%
    mutate(term_type_pct = round(mean / registered_mean  * 100, digits = 1)) %>%
    arrange(campus, college, term, subject_course, desc(term_pct))

  message("[demographics.R] Returning student demographic summary with ", nrow(merge_sum_enrl), " rows...")
  return(merge_sum_enrl)
}

#' The grouping columns that describe the student, mapped to the
#' `cedar_student_terms` column each is read from. The summary keeps the
#' class-list names (`major_code`, `student_classification`) because its
#' readers pivot and plot on them.
DEMOGRAPHIC_STUDENT_TERM_COLS <- c(
  student_classification = "student_classification",
  # The report's value, for the projections alone (ISSUES I92).
  classification_as_pulled = "classification_as_pulled",
  major_code             = "primary_major_code",
  is_pre_major           = "is_pre_major",
  student_campus         = "student_campus"
)

#' Replace class-list student descriptions with the student-term table's
#'
#' @param rows Class-list rows with `student_id` and `term`.
#' @param student_terms The `cedar_student_terms` table.
#' @param cols Names of `DEMOGRAPHIC_STUDENT_TERM_COLS` to attach.
#' @return `rows` with each named column read off the student-term table,
#'   `student_classification` as a page shows it (shown_classification()).
#' @keywords internal
attach_student_descriptions <- function(rows, student_terms, cols) {
  term_cols <- DEMOGRAPHIC_STUDENT_TERM_COLS[cols]
  if (is.null(student_terms)) {
    stop("[demographics.R] Grouping by ", paste(cols, collapse = ", "),
         " reads cedar_student_terms. Pass student_terms = cedar_student_terms.")
  }
  missing <- setdiff(c("student_id", "term", unname(term_cols),
                       if ("student_classification" %in% cols) "classification_source"),
                     names(student_terms))
  if (length(missing) > 0L) {
    stop("[demographics.R] student_terms is missing required column(s): ",
         paste(missing, collapse = ", "))
  }
  rows <- rows %>%
    select(-any_of(c(cols, unname(term_cols)))) %>%
    mutate(term = as.integer(term))
  # Only the key and the attached columns are copied out of the table.
  source <- student_terms[c("student_id", "term", unname(term_cols))]
  # A classification is what a page shows: a first term at the level is its
  # own group, "First term here", and an unknown start is "Not known", never
  # a blank group (shown_classification(), ISSUES I92).
  if ("student_classification" %in% cols) {
    source$student_classification <- with_shown_classification(
      student_terms[c("student_classification", "classification_source")])$student_classification
  }
  source$term <- as.integer(source$term)
  source$.st_matched <- TRUE
  joined <- attach_student_term(rows, source, c(unname(term_cols), ".st_matched"))
  # The table has a row for every student-term with a class-list row, so a
  # miss means the two tables were not built from the same class lists.
  unmatched <- is.na(joined$.st_matched)
  joined$.st_matched <- NULL
  if (any(unmatched)) {
    stop("[demographics.R] ", sum(unmatched), " enrollment rows have no row on ",
         "cedar_student_terms; the two tables were not built from the same class lists.")
  }
  rename(joined, !!!setNames(unname(term_cols), cols))
}

