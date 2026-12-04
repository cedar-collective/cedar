# courses-not-passed.R — Which courses had these students tried and not passed, and did they pass anything in the term?
#
# One question about a set of students, each read at a term the caller names:
# entering that term, which courses had the student tried without passing any
# attempt of them, and in the term itself, did the student pass a course? Read
# for a department's majors far along with no degree, it is the department's
# courses standing between them and a degree, and whether the last term of
# the ones who left ended with no course passed.
#
#   Students      one row a student and term (`student_id`, `term`), named by
#                 the caller: the fall a student was enrolled in, the last
#                 term of a student who left. Nothing here decides who is
#                 read. Any other column is carried to `students`.
#   Tried         an attempt that counts in a DFW rate (attempt_outcome_flags()'s
#                 `is_denominator_attempt`: a posted grade or a late
#                 withdrawal). An early drop is not a course tried, and an
#                 attempt with no grade is unknown, never a failure.
#   Not passed    tried in a term before the student's term, and no attempt of
#                 it passed before that term (the default pass policy: A+
#                 through C and CR). A course passed on any campus is passed,
#                 because a degree counts it wherever it was taught; its row
#                 keeps the campus of the student's latest attempt, so a
#                 course is counted under the campus that last taught it to
#                 the student.
#   Courses       `opt$course_dept_code` keeps the courses of those
#                 departments in `courses` (cedar_attempts' `department`, the
#                 subject's unit). NULL keeps every course. The term's own
#                 result reads every course the student took.
#   The term      the student's attempts in the term itself: `term_result` is
#                 "passed_some" when one passed, "passed_none" when every
#                 attempt with an outcome is a DFW and none waits for a grade,
#                 "unknown" when none passed and one has no grade, and
#                 "none_tried" when the term holds no attempt that counts.
#   Edge          the attempts run to the graded edge. A student is read only
#                 when every term before theirs is graded: their term is at
#                 most the one after `last_graded`, summer counted. A later
#                 one is counted (`meta$n_past_graded`) and left out. The
#                 term's own result is read only to `last_graded`; past it
#                 `term_result` is NA.
#   Not seen      an attempt before the class lists begin, or at another
#                 institution, is not on record: a course failed then is not
#                 counted, and a course passed then and tried again here
#                 without passing reads as not passed.
#
# A sibling of get_coursework_to_degree(), not an extension: that one reads
# what the students who finished passed after a starting term. This one reads
# what students had tried and not passed before a term, whether or not they
# finished, so it counts DFW attempts the other never reads.
#
# Depends on: attempt_outcome_flags() (branches/attempts.R)
#             advance_term() (branches/cedar-terms.R)

#' The courses students had tried and not passed entering a term
#'
#' @param attempts `cedar_attempts`.
#' @param students One row per student and term to read: `student_id`,
#'   `term`; other columns are carried to `students`.
#' @param opt `data_edges` (required, with `last_graded`), `course_dept_code`
#'   (departments whose courses `courses` lists; NULL lists every course).
#' @return list(`courses` one row per student, term and course tried before
#'   the term: `student_id`, `term`, `subject_course`, `campus` (of the
#'   latest attempt), `passed`, `n_tries` (attempts tried), `last_tried`
#'   (the term of the latest); `students` the students read, with their
#'   columns and `n_tried` and `n_not_passed` (courses in `courses`),
#'   `n_term_tried`, `n_term_passed`, `n_term_dfw`, `n_term_no_grade` (the
#'   term's attempts) and `term_result`; `meta` (`graded_edge`, `read_to`,
#'   `n_students`, `n_past_graded`, `course_dept_code`)).
get_courses_not_passed <- function(attempts, students, opt = list()) {
  need <- list(
    attempts = c("student_id", "term", "subject_course", "campus", "department", "outcome_category", "final_grade"),
    students = c("student_id", "term"))
  have <- list(attempts = attempts, students = students)
  for (name in names(need)) {
    missing <- setdiff(need[[name]], names(have[[name]]))
    if (length(missing) > 0L) {
      stop("[courses-not-passed.R] ", name, " lacks ", paste(missing, collapse = ", "), call. = FALSE)
    }
  }
  if (anyDuplicated(students[c("student_id", "term")]) > 0L) {
    stop("[courses-not-passed.R] students must hold one row per student and term.", call. = FALSE)
  }
  graded <- opt$data_edges[["last_graded"]]
  if (is.null(graded) || length(graded) != 1L || is.na(graded)) {
    stop("[courses-not-passed.R] opt$data_edges needs last_graded.", call. = FALSE)
  }
  graded <- as.integer(graded)
  read_to <- advance_term(graded, 1L, summer = TRUE)
  depts <- opt$course_dept_code

  students <- students %>% mutate(term = as.integer(term))
  read <- students %>% filter(term <= read_to)

  rows <- attempts %>%
    filter(student_id %in% read$student_id) %>%
    attempt_outcome_flags() %>%
    filter(is_denominator_attempt | is_blank_outcome) %>%
    transmute(student_id, attempt_term = as.integer(term), subject_course, campus, department,
              tried = is_denominator_attempt, passed = is_pass, dfw = is_dfw_legacy, no_grade = is_blank_outcome) %>%
    # A student read at two terms has each attempt read at both.
    inner_join(read %>% select(student_id, term), by = "student_id", relationship = "many-to-many")

  before <- rows %>% filter(attempt_term < term, tried)
  if (!is.null(depts)) before <- before %>% filter(department %in% depts)
  courses <- before %>%
    arrange(student_id, term, subject_course, desc(attempt_term), campus) %>%
    # CAMPUS_ROLLUP: a course passed on any campus is passed, as a degree
    # counts it wherever it was taught; the row keeps the latest attempt's campus.
    group_by(student_id, term, subject_course) %>%
    summarize(campus = first(campus), passed = any(passed), n_tries = n(),
              last_tried = first(attempt_term), .groups = "drop")

  in_term <- rows %>%
    filter(attempt_term == term) %>%
    group_by(student_id, term) %>%
    summarize(n_term_tried = sum(tried), n_term_passed = sum(passed), n_term_dfw = sum(dfw),
              n_term_no_grade = sum(no_grade), .groups = "drop")
  counts <- courses %>%
    group_by(student_id, term) %>%
    summarize(n_tried = n(), n_not_passed = sum(!passed), .groups = "drop")

  read <- read %>%
    left_join(counts, by = c("student_id", "term"), relationship = "one-to-one") %>%
    left_join(in_term, by = c("student_id", "term"), relationship = "one-to-one") %>%
    mutate(across(c(n_tried, n_not_passed, n_term_tried, n_term_passed, n_term_dfw, n_term_no_grade),
                  ~ dplyr::coalesce(.x, 0L)),
           term_result = case_when(
             term > graded ~ NA_character_,
             n_term_passed > 0L ~ "passed_some",
             n_term_no_grade > 0L ~ "unknown",
             n_term_tried > 0L ~ "passed_none",
             .default = "none_tried"))

  n_past <- nrow(students) - nrow(read)
  cedar_debug("[courses-not-passed.R] ", nrow(read), " students read; ", n_past, " past the graded edge; ",
              sum(!courses$passed), " courses not passed")
  list(courses = courses, students = read,
       meta = list(graded_edge = graded, read_to = read_to, n_students = nrow(students),
                   n_past_graded = n_past, course_dept_code = depts))
}
