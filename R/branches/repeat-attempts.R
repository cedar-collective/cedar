# Which attempts are repeats: the one answer to "is this student taking the
# course again?" for every reader of cedar_attempts.
#
# A repeat is an attempt by a student who got a DFW grade in the same course in
# an earlier term and had not passed it since (attempt_kind "repeat"). An
# attempt after a pass is told apart ("after_pass"): ensembles, topics courses
# and grade improvement, none of which is a second try at a course not passed.
# Everything else is "first": no earlier graded attempt here.
#
# What is read, and what is not:
#   - `outcome`, so the default grade rule: a C- or D counts as not passed.
#   - An early drop has no outcome, so it neither makes the next attempt a
#     repeat nor is one.
#   - Earlier terms only: two campuses in one term are two attempts, neither
#     a repeat of the other.
#   - The course on every campus: a course failed at one and taken again at
#     another is a repeat.
#   - The table's own history. A DFW grade before its first term, or at
#     another institution, is not seen, so the earliest terms count too few.
#
# Exported functions:
#   flag_repeat_attempts(rows, attempts)

ATTEMPT_KINDS <- c("first", "repeat", "after_pass")

#' Mark each attempt as a first try, a repeat or taken after a pass
#'
#' @param rows Attempt rows to mark (`student_id`, `subject_course`, `term`).
#' @param attempts The whole `cedar_attempts`: the history the rows are read
#'   against. Passing a scoped table would hide earlier attempts, so it must
#'   carry the table's stamps.
#' @return `rows` with `attempt_kind`, one of ATTEMPT_KINDS.
flag_repeat_attempts <- function(rows, attempts) {
  require_attempts_build(attempts, "flag_repeat_attempts")
  missing <- setdiff(c("student_id", "subject_course", "term"), names(rows))
  if (length(missing)) {
    stop("[repeat-attempts.R] rows lack ", paste(missing, collapse = ", "), ".", call. = FALSE)
  }
  key <- c("student_id", "subject_course")
  since <- attempts %>%
    dplyr::filter(!is.na(outcome), student_id %in% unique(rows$student_id)) %>%
    dplyr::select(dplyr::all_of(key), .earlier = term, outcome)
  first_term <- function(what) {
    since %>%
      dplyr::filter(outcome == what) %>%
      dplyr::arrange(.earlier) %>%
      # CAMPUS_ROLLUP: a course not passed on one campus and taken on another
      # is taken again; the attempt itself keeps its own campus.
      dplyr::distinct(student_id, subject_course, .keep_all = TRUE) %>%
      dplyr::select(dplyr::all_of(key), .earlier)
  }
  rows %>%
    dplyr::left_join(dplyr::rename(first_term("dfw"), .first_dfw = .earlier), by = key,
                     relationship = "many-to-one") %>%
    dplyr::left_join(dplyr::rename(first_term("pass"), .first_pass = .earlier), by = key,
                     relationship = "many-to-one") %>%
    dplyr::mutate(attempt_kind = dplyr::case_when(
      !is.na(.first_pass) & .first_pass < term ~ "after_pass",
      !is.na(.first_dfw) & .first_dfw < term ~ "repeat",
      TRUE ~ "first")) %>%
    dplyr::select(-.first_dfw, -.first_pass)
}
