# coursework-to-degree.R — What did the students who went on to a degree still pass here, after a starting term?
#
# One question: of the students who stood at a starting term with no degree
# (the term they reached a credit line, say) and were awarded one within
# `follow_terms` regular terms, what did they pass here after that term, up to
# the degree: how many courses, of which kinds, and which courses most? Read
# at 90 earned credits for a department's majors, it is what tends to be left
# of a degree a year from its end, the minor included.
#
#   Starts        one row a student: the term they are read from. The caller
#                 names them (get_credit_crossings()$students: the term a
#                 student reached the line). Nothing here decides who starts.
#   Followed      a start is read only when the `follow_terms` regular terms
#                 after it are behind both the graded edge and the degree
#                 edge (the opportunity edge): a later start has not had the
#                 time to finish and is counted (`meta$n_too_recent`), never
#                 read, so a class is not described by its fastest students.
#   Finished      awarded a degree (awarded_degrees()) in the starting term
#                 or within `follow_terms` regular terms of it. The rest of
#                 the followed students are counted (`meta$n_not_finished`):
#                 what they had left is not known from what they passed.
#   After         a passing attempt (cedar_attempts' `outcome`, the default
#                 pass policy) in a term after the starting term, to the term
#                 of the degree. The starting term's own courses are behind
#                 the student when the term ends, which is when the line is
#                 reached. A course passed in one term is one course wherever
#                 it was taught.
#   Kind          each passed course is one kind, the first that fits:
#                   major_upper   in the department of the student's primary
#                                 major in the starting term, above the lower
#                                 division
#                   major_lower   in that department, lower division
#                   second_field  in the department of a minor or a second
#                                 major the student declared between the
#                                 starting term and the degree
#                   gen_ed        on the Gen Ed list (gen_ed_course_ids())
#                   other_upper   any other course above the lower division
#                   other_lower   any other lower-division course
#                 A kind is the course's department, not a degree audit: a
#                 minor may ask for a course another department teaches, and
#                 a course on the Gen Ed list may have been taken for another
#                 reason. A minor whose program has no unit in the mapping
#                 files cannot be recognised (`meta$n_field_no_unit`).
#   Not seen      credit earned elsewhere after the starting term has no
#                 course on record; the count is what was passed here.
#
# A sibling of get_exit_requirement_progress(), not an extension: that one
# starts from a degree plan and asks which of its named courses the students
# who left had passed. This one starts from the students who finished and
# reads what they passed, so it needs no plan, covers every program, and
# reads the minor; extending the other would change what its callers count.
#
# Depends on: awarded_degrees() (branches/retention-context.R)
#             advance_term() (branches/cedar-terms.R), add_term_type_col() (trunk/utils.R)
#             gen_ed_course_ids() (branches/courses.R)
#             cedar_longitudinal_edge() (branches/data-edges.R)
#             HEADCOUNT_MINOR_TYPES (branches/headcount.R)

# The kinds a passed course is sorted into, in the order they are tried.
COURSEWORK_KINDS <- c("major_upper", "major_lower", "second_field", "gen_ed", "other_upper", "other_lower")
# The declarations that give a student a second field of study.
COURSEWORK_SECOND_FIELD_TYPES <- c(HEADCOUNT_MINOR_TYPES, "Second Major")

#' What the students who finished passed here after a starting term
#'
#' @param starts One row per student: `student_id`, `term` (the starting
#'   term; `get_credit_crossings()$students`).
#' @param student_terms `cedar_student_terms`, with `primary_dept_code`
#'   (attached at load).
#' @param programs `cedar_programs`, with `dept_code` (attached at load): the
#'   minors and second majors.
#' @param degrees `cedar_degrees`.
#' @param attempts `cedar_attempts`.
#' @param opt `data_edges` (required: graded and degree edges), `follow_terms`
#'   (regular terms a student is given to finish; default 4), `min_n`
#'   (students a listed course needs; default 10).
#' @return list(`students` one row per student who finished: `student_id`,
#'   `start`, `degree_term`, `dept_code`, `n_terms` (regular terms enrolled
#'   after the start, to the degree), `n_courses`, `credits` (completed here
#'   in those terms), `has_field`; `kinds` one row per kind, in
#'   `COURSEWORK_KINDS` order: `kind`, `n_courses`, `mean_courses` (over every
#'   student who finished, so the kinds add to the mean of all courses),
#'   `n_students` (with one or more); `courses` one row per course `min_n` or
#'   more of them passed: `subject_course`, `n_students`, `share_pct`,
#'   `n_major`, `n_second_field` (the students it was in the major's, or the
#'   second field's, department for), `upper`; `meta`).
get_coursework_to_degree <- function(starts, student_terms, programs, degrees, attempts, opt = list()) {
  need <- list(
    starts = c("student_id", "term"),
    student_terms = c("student_id", "term", "enrolled", "primary_dept_code", "completed_unm_credits"),
    programs = c("student_id", "term", "program_type", "dept_code"),
    attempts = c("student_id", "term", "subject_course", "listed_code", "department", "level", "outcome")
  )
  have <- list(starts = starts, student_terms = student_terms, programs = programs, attempts = attempts)
  for (name in names(need)) {
    missing <- setdiff(need[[name]], names(have[[name]]))
    if (length(missing) > 0L) {
      stop("[coursework-to-degree.R] ", name, " lacks ", paste(missing, collapse = ", "), call. = FALSE)
    }
  }
  if (anyDuplicated(starts$student_id) > 0L) {
    stop("[coursework-to-degree.R] starts must hold one row per student.", call. = FALSE)
  }
  graded <- cedar_longitudinal_edge(opt$data_edges, grade_dependent = TRUE)
  degree_edge <- opt$data_edges[["last_degree"]]
  if (is.null(graded) || is.null(degree_edge)) {
    stop("[coursework-to-degree.R] opt$data_edges needs graded and degree edges.", call. = FALSE)
  }
  follow_terms <- as.integer(opt$follow_terms %||% 4L)
  if (length(follow_terms) != 1L || is.na(follow_terms) || follow_terms < 1L) {
    stop("[coursework-to-degree.R] opt$follow_terms is one whole number of regular terms, 1 or more.", call. = FALSE)
  }
  min_n <- as.integer(opt$min_n %||% 10L)
  # A passed course needs its grade and a degree needs to be posted: the
  # earlier of the two edges bounds the window.
  edge <- min(as.integer(graded), as.integer(degree_edge))

  starts <- starts %>%
    transmute(student_id, start = as.integer(term)) %>%
    mutate(last = advance_term(start, follow_terms))
  # The opportunity edge: only a start whose whole window is behind the edge.
  followed <- starts %>% filter(last <= edge)
  first_degree <- awarded_degrees(degrees) %>%
    inner_join(followed, by = "student_id", relationship = "many-to-one") %>%
    filter(degree_term >= start, degree_term <= last) %>%
    arrange(degree_term) %>%
    distinct(student_id, .keep_all = TRUE) %>%
    select(student_id, degree_term)
  own <- student_terms %>%
    transmute(student_id, start = as.integer(term), dept_code = primary_dept_code, .has_row = TRUE)
  finished <- followed %>%
    inner_join(first_degree, by = "student_id", relationship = "one-to-one") %>%
    left_join(own, by = c("student_id", "start"), relationship = "one-to-one")
  if (any(is.na(finished$.has_row))) {
    stop("[coursework-to-degree.R] ", sum(is.na(finished$.has_row)),
         " starting term(s) are not on student_terms: a start is an enrolled term.", call. = FALSE)
  }
  finished <- finished %>% select(student_id, start, degree_term, dept_code)
  cedar_debug("[coursework-to-degree.R] ", nrow(starts), " starts; ", nrow(followed), " followed; ",
              nrow(finished), " finished within ", follow_terms, " regular terms")

  # A minor or a second major declared between the starting term and the degree.
  fields <- programs %>%
    filter(program_type %in% COURSEWORK_SECOND_FIELD_TYPES) %>%
    transmute(student_id, term = as.integer(term), field_dept = dept_code) %>%
    inner_join(finished %>% select(student_id, start, degree_term), by = "student_id",
               relationship = "many-to-one") %>%
    filter(term >= start, term <= degree_term)
  field_depts <- fields %>% filter(!is.na(field_dept)) %>% distinct(student_id, field_dept) %>% mutate(in_field = TRUE)

  # CAMPUS_ROLLUP: a student passed the course wherever it was taught; what
  # was left of a degree is the course, not one campus's offering of it.
  gen_ed <- gen_ed_course_ids(attempts, "get_coursework_to_degree")
  passed <- attempts %>%
    filter(student_id %in% finished$student_id, outcome %in% "pass") %>%
    transmute(student_id, term = as.integer(term), subject_course, department, level) %>%
    inner_join(finished, by = "student_id", relationship = "many-to-one") %>%
    filter(term > start, term <= degree_term) %>%
    distinct(student_id, term, subject_course, .keep_all = TRUE) %>%
    left_join(field_depts, by = c("student_id", "department" = "field_dept"), relationship = "many-to-one") %>%
    mutate(upper = !is.na(level) & level != "lower",
           major = !is.na(dept_code) & !is.na(department) & department == dept_code,
           second_field = !major & in_field %in% TRUE,
           kind = dplyr::case_when(major & upper ~ "major_upper", major ~ "major_lower",
                                   second_field ~ "second_field", subject_course %in% gen_ed ~ "gen_ed",
                                   upper ~ "other_upper", TRUE ~ "other_lower"))

  n_finished <- nrow(finished)
  kinds <- passed %>%
    group_by(kind) %>%
    summarize(n_courses = n(), n_students = n_distinct(student_id), .groups = "drop")
  kinds <- tibble::tibble(kind = COURSEWORK_KINDS) %>%
    left_join(kinds, by = "kind", relationship = "one-to-one") %>%
    mutate(across(c(n_courses, n_students), ~ dplyr::coalesce(.x, 0L)),
           mean_courses = if (n_finished > 0L) n_courses / n_finished else NA_real_) %>%
    select(kind, n_courses, mean_courses, n_students)

  # CAMPUS_ROLLUP: as above, the course a student still passed, wherever it
  # was taught.
  courses <- passed %>%
    group_by(subject_course) %>%
    summarize(n_students = n_distinct(student_id), n_major = n_distinct(student_id[major]),
              n_second_field = n_distinct(student_id[second_field]), upper = any(upper), .groups = "drop") %>%
    filter(n_students >= min_n) %>%
    mutate(share_pct = 100 * n_students / n_finished) %>%
    arrange(desc(n_students), subject_course) %>%
    select(subject_course, n_students, share_pct, n_major, n_second_field, upper)

  # Regular terms enrolled, and credits completed here, after the start.
  later <- student_terms %>%
    filter(enrolled) %>%
    transmute(student_id, term = as.integer(term), credits = as.numeric(completed_unm_credits)) %>%
    inner_join(finished %>% select(student_id, start, degree_term), by = "student_id",
               relationship = "many-to-one") %>%
    filter(term > start, term <= degree_term)
  later <- suppressMessages(add_term_type_col(later, term)) %>%
    group_by(student_id) %>%
    summarize(n_terms = sum(term_type != "summer"), credits = sum(credits, na.rm = TRUE), .groups = "drop")
  per_student <- passed %>% count(student_id, name = "n_courses")
  students <- finished %>%
    left_join(later, by = "student_id", relationship = "one-to-one") %>%
    left_join(per_student, by = "student_id", relationship = "one-to-one") %>%
    mutate(n_terms = dplyr::coalesce(n_terms, 0L), credits = dplyr::coalesce(credits, 0),
           n_courses = dplyr::coalesce(n_courses, 0L), has_field = student_id %in% fields$student_id)

  list(
    students = students, kinds = kinds, courses = courses,
    meta = list(follow_terms = follow_terms, edge = edge, graded_edge = as.integer(graded),
                degree_edge = as.integer(degree_edge), min_n = min_n,
                n_starts = nrow(starts), n_too_recent = nrow(starts) - nrow(followed),
                n_followed = nrow(followed), n_finished = n_finished,
                n_not_finished = nrow(followed) - n_finished,
                first_start = if (nrow(followed) > 0L) min(followed$start) else NA_integer_,
                # MAX-TERM-OK: the latest starting term read, a description of the group, not an edge
                last_start = if (nrow(followed) > 0L) max(followed$start) else NA_integer_,
                n_same_term = sum(finished$degree_term == finished$start),
                n_with_field = sum(students$has_field),
                n_field_no_unit = dplyr::n_distinct(fields$student_id[is.na(fields$field_dept)]),
                n_courses = nrow(passed), n_level_unknown = sum(is.na(passed$level)))
  )
}
