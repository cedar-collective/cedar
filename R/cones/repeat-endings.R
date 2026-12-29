# Did the students who finished repeat courses more often than those who left?
#
# One question: of first-time students whose time here has ended, how many ever
# got a DFW grade, and of those, how many took a course again; apart for the
# students who finished a degree and the students who left without one.
#
# The students are the latest fall entering classes with `years` years behind
# them (entering_students(), first-time), so every term of their time is in
# the data and most of it is over. Each is counted once, from every term since
# they entered, in one of four parts (REPEAT_ENDING_PARTS):
#   none      no DFW grade in the courses in scope (one after a pass is not
#             counted: there was nothing left to pass).
#   repeated  at least one repeat, as flag_repeat_attempts() counts one.
#   later     a DFW grade, enrolled in a later term, and no repeat.
#   last      every DFW grade was in the last term they enrolled: no term
#             followed in which to repeat one.
# `last` is its own part because it is common among students who left and
# rare among those who finished; folded into "did not repeat", it reads as a
# difference in what students did when it is one in the time they had.
#
#   Finished  a degree of any kind awarded in or after the entering term, to
#             the degree edge.
#   Left      get_exit_credits()' rule: no degree, no enrollment in the two
#             regular terms after the last one, both at or before the settled
#             edge, and the last term at or before the degree edge.
#   Neither   still here, or not yet judged: counted (`meta$n_here`), not drawn.
#
# A sibling of get_repeat_followup(), not an extension: that one counts DFW
# grades over one year and one term type, this one students over their whole
# time here.
#
# Depends on: entering_students(), awarded_degrees() (branches/retention-context.R),
#             prepare_dfw_attempts() (branches/dfw-scope.R),
#             flag_repeat_attempts() (branches/repeat-attempts.R),
#             cedar_longitudinal_edge() (branches/data-edges.R),
#             advance_term() (branches/cedar-terms.R)
#
# Exported functions:
#   get_repeat_endings(attempts, student_terms, programs, degrees, opt)

REPEAT_ENDINGS <- c("finished", "left")
REPEAT_ENDING_PARTS <- c("none", "repeated", "later", "last")

#' Whether students who finished, and students who left, ever repeated a course
#'
#' @param attempts The attempt measure table (`cedar_attempts`), whole.
#' @param student_terms `cedar_student_terms`.
#' @param programs `cedar_programs`: who was first-time, and when.
#' @param degrees `cedar_degrees`.
#' @param opt `data_edges` (required, with `last_degree`), the course scope
#'   (`level`, `campus`, `college`, `dept_code`, as prepare_dfw_attempts()
#'   reads them; a `term_type` is not read: every term counts), `years` (that
#'   an entering class must have behind it; default 6) and `n_classes` (the
#'   latest such classes read; default 3).
#' @return A list. `endings`: one row per ending and part, every pair present:
#'   `ending`, `part`, `n`, `n_students` (the ending's students, all with a
#'   graded attempt in scope). `meta`: `class_terms` (the entering terms read),
#'   `years`, `n_entering`, `n_here` (neither finished nor left) and
#'   `n_no_attempt` (finished or left with no attempt in scope).
get_repeat_endings <- function(attempts, student_terms, programs, degrees, opt = list()) {
  edge <- cedar_longitudinal_edge(opt$data_edges, grade_dependent = TRUE)
  degree_edge <- opt$data_edges[["last_degree"]]
  if (is.null(edge) || is.null(degree_edge)) {
    stop("[repeat-endings.R] opt$data_edges must carry the settled, graded and degree edges.", call. = FALSE)
  }
  years <- as.integer(opt$years %||% 6L)
  n_classes <- as.integer(opt$n_classes %||% 3L)
  if (is.na(years) || years < 1L || is.na(n_classes) || n_classes < 1L) {
    stop("[repeat-endings.R] opt$years and opt$n_classes are whole numbers, 1 or more.", call. = FALSE)
  }
  found <- entering_students(student_terms, programs, edge, list(entry = "first_time", term_type = "fall"))
  starts <- found$entering %>%
    dplyr::transmute(student_id, start = as.integer(term)) %>%
    dplyr::filter(start + 100L * years <= edge)
  classes <- sort(utils::head(sort(unique(starts$start), decreasing = TRUE), n_classes))
  starts <- dplyr::filter(starts, start %in% classes)

  # Each student's own last enrolled term, not an edge.
  last <- found$enrolled %>%
    dplyr::semi_join(starts, by = "student_id") %>%
    dplyr::arrange(dplyr::desc(term)) %>%
    dplyr::distinct(student_id, .keep_all = TRUE) %>%
    dplyr::transmute(student_id, last_term = as.integer(term))
  finished <- awarded_degrees(degrees) %>%
    dplyr::inner_join(starts, by = "student_id", relationship = "many-to-one") %>%
    dplyr::filter(degree_term >= start, degree_term <= degree_edge)
  students <- starts %>%
    dplyr::left_join(last, by = "student_id", relationship = "one-to-one") %>%
    dplyr::mutate(ending = dplyr::case_when(
      student_id %in% finished$student_id ~ "finished",
      advance_term(last_term, 2L) <= edge & last_term <= degree_edge ~ "left",
      TRUE ~ "here"))
  ended <- dplyr::filter(students, ending != "here")

  scope <- opt[intersect(names(opt), c("level", "campus", "college", "dept_code", "data_edges"))]
  rows <- dplyr::bind_rows(lapply(DFW_TERM_TYPES, function(type) {
    prepare_dfw_attempts(attempts, c(scope, list(term_type = type))) %>%
      dplyr::filter(student_id %in% ended$student_id) %>%
      dplyr::transmute(student_id, subject_course, campus, term = as.integer(term), outcome)
  }))
  each <- rows %>%
    flag_repeat_attempts(attempts) %>%
    dplyr::inner_join(ended, by = "student_id", relationship = "many-to-one") %>%
    dplyr::filter(term >= start) %>%
    dplyr::mutate(to_pass = outcome == "dfw" & attempt_kind != "after_pass") %>%
    dplyr::group_by(student_id, ending) %>%
    dplyr::summarize(repeated = any(attempt_kind == "repeat"), dfw = any(to_pass),
                     had_time = any(to_pass & term < last_term), .groups = "drop") %>%
    dplyr::mutate(part = dplyr::case_when(repeated ~ "repeated", !dfw ~ "none", had_time ~ "later", TRUE ~ "last"))
  endings <- tidyr::expand_grid(ending = REPEAT_ENDINGS, part = REPEAT_ENDING_PARTS) %>%
    dplyr::left_join(dplyr::count(each, ending, part), by = c("ending", "part"), relationship = "one-to-one") %>%
    # A part no student is in: zero, counted, not missing.
    dplyr::mutate(n = dplyr::coalesce(n, 0L)) %>%
    dplyr::group_by(ending) %>%
    dplyr::mutate(n_students = sum(n)) %>%
    dplyr::ungroup()
  cedar_debug("[repeat-endings.R] ", nrow(each), " students of ", nrow(starts), " entering in ",
              paste(classes, collapse = ", "))
  list(endings = endings,
       meta = list(class_terms = classes, years = years, n_entering = nrow(starts),
                   n_here = sum(students$ending == "here"), n_no_attempt = nrow(ended) - nrow(each)))
}
