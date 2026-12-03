# credit-crossings.R — What happens to students who reach a credit line with no degree?
#
# One question: of the students whose credits reach a line with no degree yet,
# where did those credits come from, and what happens in the terms after? The
# Graduation page's lines: 90, 105 or 120 credits earned (how far along a
# degree), and 160 attempted (a general standard for aid).
#
#   Basis         `opt$basis`. "earned": credits earned here (every grade that
#                 earns credit, GRADES_EARN_CREDIT) plus the earned block from
#                 elsewhere. "attempted": every credit attempted, here and
#                 elsewhere, the basis of the aid ceiling. Both are
#                 build_credit_timeline()'s running position, the one
#                 sanctioned per-term position (field-reliability.md).
#   Reaching      the first enrolled term that ends at or past the line,
#                 having begun under it. Level, home campus, college and
#                 department (the primary major's) are that term's
#                 (scope_student_terms()). A
#                 student already past it in their first term on record did
#                 not reach it where it can be seen (`n_already_past`), and one
#                 whose record began before the class lists, or whose credit
#                 from elsewhere is not on record yet, has no readable total
#                 (`n_not_readable`): both are counted, neither is placed.
#   No degree     awarded_degrees(): a degree on hold or applied for is not
#                 one. A student awarded a degree before the reaching term is
#                 working on another and is left out (`n_prior_degree`).
#   Where from    the total at the reaching term in parts: brought from
#                 elsewhere and completed here, and on the attempted basis
#                 also attempted here and not completed (failed, withdrawn,
#                 incomplete or repeated without credit). The parts sum to
#                 the total; on the earned basis `not_completed_here` is NA.
#   What next     at the reaching term and each regular term after it: awarded
#                 a degree by then, enrolled, or not enrolled. A step is
#                 counted only for students whose target term is settled and
#                 within the degree edge, so the denominators shrink with the
#                 step and each row says its own.
#   Edges         reaching terms run to the grade-dependent longitudinal edge:
#                 the completed part needs the term's grades.
#   Not a claim   that anyone lost aid: the data holds no aid record
#                 (R/lists/aid_progress.R).
#
# Depends on: build_credit_timeline() (branches/credit-timeline.R)
#             scope_student_terms() (branches/student-terms.R)
#             cedar_longitudinal_edge() (branches/data-edges.R)
#             follow_students() (branches/retention-context.R), EXIT_CREDIT_CEILING

CREDIT_CROSSING_BASES <- c("earned", "attempted")

#' The running credit totals the crossings are read from
#'
#' Every enrolled student-term to the settled edge, whatever the scope (a
#' student is placed by the term they reach a line, so the totals behind it
#' are everyone's). One build therefore serves every line on a basis: a caller
#' reading two lines builds it once and hands it to each
#' [get_credit_crossings()] call, which otherwise builds its own.
#'
#' @param student_terms `cedar_student_terms`.
#' @param programs `cedar_programs`, for the credit brought from elsewhere.
#' @param opt `data_edges` (required) and `basis`, as [get_credit_crossings()]
#'   takes them.
#' @return One row per enrolled student-term: `student_id`, `term`,
#'   `timeline_valid`, `unm_credits_after`, `entering`, `after`, `elsewhere`,
#'   `elsewhere_known`, with the basis and the settled edge it was built under
#'   as attributes (`basis`, `settled`).
credit_crossing_timeline <- function(student_terms, programs, opt = list()) {
  basis <- opt$basis %||% "attempted"
  if (length(basis) != 1L || !basis %in% CREDIT_CROSSING_BASES) {
    stop("[credit-crossings.R] opt$basis is one of ", paste(CREDIT_CROSSING_BASES, collapse = ", "), ".",
         call. = FALSE)
  }
  settled <- cedar_longitudinal_edge(opt$data_edges)
  if (is.null(settled)) stop("[credit-crossings.R] opt$data_edges needs the settled edge.", call. = FALSE)
  earned <- identical(basis, "earned")
  enrolled <- student_terms %>% filter(enrolled, term <= settled) %>% mutate(term = as.integer(term))
  # The basis's running total entering and after each term, whether its
  # credit from elsewhere is on record, and that part.
  timeline <- build_credit_timeline(enrolled, programs, list(earned = earned)) %>%
    mutate(term = as.integer(term))
  timeline <- if (earned) {
    timeline %>% transmute(student_id, term, timeline_valid, unm_credits_after,
                           entering = total_earned_entering, after = total_earned_after,
                           elsewhere = transfer_earned, elsewhere_known = transfer_earned_known)
  } else {
    timeline %>% transmute(student_id, term, timeline_valid, unm_credits_after,
                           entering = total_credits_entering, after = total_credits_after,
                           elsewhere = transfer_credits, elsewhere_known = transfer_credits_known)
  }
  attr(timeline, "basis") <- basis
  attr(timeline, "settled") <- as.integer(settled)
  timeline
}

#' Students reaching a credit line without a degree
#'
#' @param student_terms `cedar_student_terms`, with `primary_college_code`
#'   (attached at load).
#' @param programs `cedar_programs`, for the credit brought from elsewhere.
#' @param degrees `cedar_degrees`.
#' @param opt `data_edges` (required: settled, graded and degree edges),
#'   `line` (credits; default `EXIT_CREDIT_CEILING`), `basis` ("attempted",
#'   the default, or "earned"), `student_level`, `campus`, `college`, `dept_code`
#'   (of the reaching term; the department needs `primary_dept_code`; NULL
#'   keeps all), `n_terms` (regular terms followed after
#'   reaching it; default 4).
#' @param timeline [credit_crossing_timeline()] for these tables, on this
#'   basis and settled edge, when the caller has built it for another line;
#'   NULL (the default) builds it here. One built under another basis or edge
#'   is refused.
#' @return list(`students` one row per student who reached it: `student_id`,
#'   `term`, `primary_major_code`, `college` (`primary_college_code` that
#'   term), `student_campus`, `total`, `elsewhere`, `completed_here`,
#'   `not_completed_here`; `by_term` (`term`, `n`); `outcomes` one row per
#'   step 0..`n_terms`: `step`, `n_observed`, `n_degree`, `n_enrolled`,
#'   `n_gone`; `meta` with `line`, `basis` and `scope`: the level, campus,
#'   college and department it was counted in).
get_credit_crossings <- function(student_terms, programs, degrees, opt = list(), timeline = NULL) {
  basis <- opt$basis %||% "attempted"
  if (length(basis) != 1L || !basis %in% CREDIT_CROSSING_BASES) {
    stop("[credit-crossings.R] opt$basis is one of ", paste(CREDIT_CROSSING_BASES, collapse = ", "), ".",
         call. = FALSE)
  }
  earned <- identical(basis, "earned")
  needed <- c("student_id", "term", "enrolled", "student_level", "student_campus", "primary_major_code",
              "primary_college_code", "cumulative_completed_unm_credits",
              if (!is.null(opt$dept_code)) "primary_dept_code")
  missing <- setdiff(needed, names(student_terms))
  if (length(missing) > 0L) {
    stop("[credit-crossings.R] student_terms lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (!all(c("student_id", "term") %in% names(degrees))) {
    stop("[credit-crossings.R] degrees lacks student_id or term.", call. = FALSE)
  }
  edge <- cedar_longitudinal_edge(opt$data_edges, grade_dependent = TRUE)
  settled <- cedar_longitudinal_edge(opt$data_edges)
  degree_edge <- opt$data_edges[["last_degree"]]
  if (is.null(edge) || is.null(degree_edge)) {
    stop("[credit-crossings.R] opt$data_edges needs settled, graded and degree edges.", call. = FALSE)
  }
  line <- as.numeric(opt$line %||% EXIT_CREDIT_CEILING)
  if (length(line) != 1L || !is.finite(line) || line <= 0) {
    stop("[credit-crossings.R] opt$line is one positive number of credits.", call. = FALSE)
  }
  n_terms <- as.integer(opt$n_terms %||% 4L)

  enrolled <- student_terms %>% filter(enrolled, term <= settled) %>% mutate(term = as.integer(term))
  if (is.null(timeline)) {
    timeline <- credit_crossing_timeline(student_terms, programs, opt)
  } else if (!identical(attr(timeline, "basis"), basis) || !identical(attr(timeline, "settled"), as.integer(settled))) {
    stop("[credit-crossings.R] the timeline given was built for another basis or settled edge (",
         attr(timeline, "basis") %||% "none", ", ", attr(timeline, "settled") %||% "none", "), not ", basis, ", ",
         settled, ".", call. = FALSE)
  }
  # Each student's first enrolled term at or past the line.
  first_past <- enrolled %>%
    select(all_of(needed)) %>%
    inner_join(timeline, by = c("student_id", "term"), relationship = "one-to-one") %>%
    filter(after >= line) %>%
    arrange(student_id, term) %>%
    distinct(student_id, .keep_all = TRUE) %>%
    filter(term <= edge)
  first_past <- scope_student_terms(first_past, opt$student_level, opt$campus, opt$college, opt$dept_code)

  awarded <- awarded_degrees(degrees) %>% filter(degree_term <= degree_edge)
  prior <- first_past %>%
    inner_join(awarded, by = "student_id", relationship = "many-to-many") %>%
    filter(degree_term < term) %>%
    distinct(student_id)
  candidates <- first_past %>% anti_join(prior, by = "student_id")
  # Readable: the running total is whole, and the credit brought from
  # elsewhere is on record (a missing record would read as none brought).
  readable <- candidates %>% filter(timeline_valid, elsewhere_known)
  passed <- readable %>% filter(entering < line)
  cedar_debug("[credit-crossings.R] ", nrow(passed), " reached ", line, " ", basis, "; ",
              nrow(candidates) - nrow(readable), " not readable; ", nrow(readable) - nrow(passed), " already past")

  students <- passed %>%
    transmute(student_id, term, primary_major_code, college = primary_college_code, student_campus,
              total = after, elsewhere,
              completed_here = as.numeric(cumulative_completed_unm_credits),
              not_completed_here = if (earned) NA_real_ else unm_credits_after - completed_here)

  outcomes <- follow_students(students %>% transmute(student_id, start = term), enrolled, awarded,
                              n_terms, settled, degree_edge) %>%
    mutate(here = enrolled & !degree) %>%
    group_by(step) %>%
    summarize(n_observed = n(), n_degree = sum(degree), n_enrolled = sum(here),
              n_gone = sum(!degree & !here), .groups = "drop")
  outcomes <- tibble::tibble(step = 0:n_terms) %>%
    left_join(outcomes, by = "step", relationship = "one-to-one") %>%
    mutate(across(c(n_observed, n_degree, n_enrolled, n_gone), ~ dplyr::coalesce(.x, 0L)))

  list(
    students = students,
    by_term = students %>% count(term, name = "n") %>% arrange(term),
    outcomes = outcomes,
    meta = list(line = line, basis = basis, edge = edge, settled_edge = settled, degree_edge = degree_edge,
                n_passed = nrow(students), n_prior_degree = nrow(prior),
                n_not_readable = nrow(candidates) - nrow(readable),
                n_already_past = nrow(readable) - nrow(passed), n_terms = n_terms,
                scope = list(student_level = opt$student_level, campus = opt$campus, college = opt$college,
                             dept_code = opt$dept_code))
  )
}
