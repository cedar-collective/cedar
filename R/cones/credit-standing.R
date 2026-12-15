# credit-standing.R — How far along is each enrolled student with no degree, and where are they a year later?
#
# One question: of the students who began a term with no degree, how many
# credits had each earned by then, and a year later did they hold a degree,
# were they still enrolled, or were they not enrolled? Read at the line a
# bachelor's degree asks for (DEGREE_CREDITS), it is who is enrolled past
# 120 credits, where those credits came from and what they took.
#
#   Anchor terms  the terms of `opt$term_type` (fall) a student was enrolled
#                 in, to the settled edge. A term is read only when every
#                 term before it has its grades: the credits a student began
#                 with are the ones earned by then, so the first term after
#                 `last_graded` is the last one read.
#   Credits       earned credits entering the term: build_credit_timeline()'s
#                 earned position, the one sanctioned per-term position
#                 (field-reliability.md). Credits earned here before the
#                 term, plus the earned block brought from elsewhere.
#   Readable      the running total is whole and the credit from elsewhere is
#                 on record; the rest are counted (`terms$n_not_readable`),
#                 never placed. They are mostly a term's new students, and
#                 students whose record began before the class lists
#                 (`terms$n_before_records`, counted apart), so every count
#                 here is a floor. Of those, the students already at the near
#                 line on the part of their record that can be read
#                 (`terms$n_before_records_far`) are in one of the groups for
#                 certain, their earlier credits coming on top: which group
#                 cannot be said.
#   No degree     awarded_degrees(). A student awarded a degree before the
#                 term is working on another and is left out
#                 (`terms$n_prior_degree`).
#   Past ceiling  `past_ceiling`: at or past `opt$ceiling` ATTEMPTED credits
#                 entering the term (EXIT_CREDIT_CEILING, a general standard
#                 for aid, not a record of anyone's aid). NA where the
#                 attempted credit from elsewhere is not on record.
#   Group         `group`: the one of the three groups the Graduation views
#                 follow that the student's credits put them in
#                 (graduation_group(), lists/aid_progress.R): close to a
#                 degree, has the credits, or past the ceiling whatever they
#                 earned. NA for a student in none, who is under the near line.
#   A year later  `opt$follow_terms` regular terms on (2: the next fall):
#                 awarded a degree by then, enrolled then, or neither
#                 (follow_students()). NA where that term is past the settled
#                 enrollment edge or the degree edge, so the latest terms
#                 have no outcome and each band says how many were followed.
#   Courses       what the students with the credits (at or past `opt$line`
#                 earned and under the ceiling) took in the latest anchor
#                 term with posted grades: graded attempts and late
#                 withdrawals (an early drop is not a course taken), by
#                 course and the campus that taught it, and how many of them
#                 were in the department of the student's own major. Beside
#                 them, the students close to a degree. A student past the
#                 ceiling is in neither. The same again for each major
#                 (the anchor term's primary major), a course listed under
#                 a major at `opt$min_major_n` of its students.
#   Attempted     `attempted`: credits attempted entering the term, here
#                 and elsewhere (the timeline's attempted position, the one
#                 the ceiling reads; NA where the attempted credit from
#                 elsewhere is not on record), so the credits a student
#                 attempted and did not earn are `attempted - earned`.
#
# A sibling of get_credit_crossings(), not an extension: that one places a
# student once, in the term they reach one line, and follows them from it.
# This one counts everyone enrolled in a term, in every band, so a student is
# a row in each anchor term; extending the other would change what its
# callers count.
#
# Depends on: build_credit_timeline() (branches/credit-timeline.R)
#             scope_student_terms() (branches/student-terms.R)
#             awarded_degrees(), follow_students() (branches/retention-context.R)
#             cedar_longitudinal_edge() (branches/data-edges.R)
#             DEGREE_CREDITS, PAST_DEGREE_CREDIT_BREAKS, EXIT_CREDIT_BREAKS,
#             EXIT_CREDIT_CEILING, exit_credit_band_labels(), GRADUATION_GROUPS,
#             graduation_group() (lists/aid_progress.R)

# Lower edges of the bands a student is placed in: the exit bands, then the
# bands past a degree's credits.
CREDIT_STANDING_BREAKS <- sort(unique(c(EXIT_CREDIT_BREAKS, PAST_DEGREE_CREDIT_BREAKS)))
CREDIT_STANDING_OUTCOMES <- c("degree", "enrolled", "gone")

#' Enrolled students with no degree by credits earned, and a year later
#'
#' @param student_terms `cedar_student_terms`, with `primary_college_code`
#'   and `primary_dept_code` (attached at load).
#' @param programs `cedar_programs`, for the credit brought from elsewhere.
#' @param degrees `cedar_degrees`.
#' @param attempts `cedar_attempts`, for what the students past the line took.
#' @param opt `data_edges` (required: settled, graded and degree edges; its
#'   `first_enrolled`, when it holds one, is recorded as `meta$records_begin`),
#'   `term_type` (default "fall"), `student_level`, `campus`, `college`,
#'   `dept_code` (of the anchor term; NULL keeps all), `breaks` (lower edges
#'   of the bands), `line` (default `DEGREE_CREDITS`), `ceiling` (default
#'   `EXIT_CREDIT_CEILING`), `follow_terms` (default 2), `min_n` (students a
#'   listed course needs; default 10), `min_major_n` (students of one major a
#'   course needs to be listed under it; default 3).
#' @return list(`students` one row per readable student and anchor term:
#'   `student_id`, `term`, `primary_major_code`, `college`, `dept_code`,
#'   `student_campus`, `earned`, `band`, `elsewhere`, `earned_here`,
#'   `attempted` (credits attempted entering the term, here and elsewhere:
#'   what the ceiling reads; NA where the attempted credit from elsewhere is
#'   not on record), so `attempted - earned` were attempted and not earned,
#'   `past_ceiling`, `group` (one of `GRADUATION_GROUPS$group`, or NA),
#'   `term_credits`, `outcome` ("degree", "enrolled", "gone"
#'   or NA); `by_term` (`term`, `band`, `n`, `n_followed`, `n_degree`,
#'   `n_enrolled`, `n_gone`); `by_group` (the same counts by `term` and
#'   `group`, every group a row in every term); `terms` (`term`, `n_enrolled`,
#'   `n_prior_degree`, `n_not_readable`, `n_before_records` (those of
#'   `n_not_readable` whose running total is not whole: the record began
#'   before the class lists), `n_before_records_far` (those of them at
#'   `opt$near` earned credits or more on the record that can be read, a floor
#'   under what they hold), `n_placed`, `followed`); `courses`
#'   (`subject_course`, `campus`, `n_students`, `n_own_dept`, `share_pct` of
#'   `meta$n_course_students`); `course_mix` (`group` "past" or "near",
#'   `n_students`, `n_courses`, `n_own_dept`, `n_upper`); `courses_by_major`
#'   and `course_mix_by_major` (the same by `primary_major_code`, a course
#'   listed under a major at `opt$min_major_n` of its students, its
#'   `share_pct` of the major's students past the line); `meta`, with
#'   `latest_term` (the last anchor term), `followed_term` (the last one
#'   with a year later to read; NULL when none has) and `records_begin` (the
#'   first term of the data, `opt$data_edges$first_enrolled`; NULL when the
#'   edges do not hold it)).
get_credit_standing <- function(student_terms, programs, degrees, attempts, opt = list()) {
  needed <- c("student_id", "term", "enrolled", "student_level", "student_campus", "primary_major_code",
              "primary_college_code", "primary_dept_code", "attempted_unm_credits")
  missing <- setdiff(needed, names(student_terms))
  if (length(missing) > 0L) {
    stop("[credit-standing.R] student_terms lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  settled <- cedar_longitudinal_edge(opt$data_edges)
  graded <- opt$data_edges[["last_graded"]]
  degree_edge <- opt$data_edges[["last_degree"]]
  if (is.null(settled) || is.null(graded) || is.null(degree_edge)) {
    stop("[credit-standing.R] opt$data_edges needs settled, graded and degree edges.", call. = FALSE)
  }
  breaks <- as.numeric(opt$breaks %||% CREDIT_STANDING_BREAKS)
  labels <- exit_credit_band_labels(breaks)
  line <- as.numeric(opt$line %||% DEGREE_CREDITS)
  ceiling <- as.numeric(opt$ceiling %||% EXIT_CREDIT_CEILING)
  near <- as.numeric(opt$near %||% NEAR_DEGREE_CREDITS)
  follow_terms <- as.integer(opt$follow_terms %||% 2L)
  term_type <- opt$term_type %||% "fall"

  enrolled <- student_terms %>% filter(enrolled, term <= settled) %>% mutate(term = as.integer(term))
  # The first term with no grades yet is the last whose entering credits are whole.
  ungraded <- enrolled$term[enrolled$term > graded]
  last_anchor <- if (length(ungraded) > 0L) min(ungraded) else settled
  anchors <- enrolled %>% filter(get_term_type(term) %in% term_type, term <= last_anchor)
  anchors <- scope_student_terms(anchors, opt$student_level, opt$campus, opt$college, opt$dept_code)

  timeline <- build_credit_timeline(anchors, programs, list(earned = TRUE)) %>%
    transmute(student_id, term = as.integer(term),
              whole = timeline_valid,
              readable = timeline_valid & transfer_earned_known & !is.na(total_earned_entering),
              earned = total_earned_entering, elsewhere = transfer_earned, earned_here = unm_earned_entering,
              attempted = ifelse(transfer_credits_known, total_credits_entering, NA_real_),
              past_ceiling = ifelse(transfer_credits_known, total_credits_entering >= ceiling, NA))
  awarded <- awarded_degrees(degrees) %>% filter(degree_term <= degree_edge)
  first_degree <- awarded %>% arrange(degree_term) %>% distinct(student_id, .keep_all = TRUE)
  placed <- anchors %>%
    select(all_of(needed)) %>%
    inner_join(timeline, by = c("student_id", "term"), relationship = "one-to-one") %>%
    left_join(first_degree, by = "student_id", relationship = "many-to-one") %>%
    mutate(prior_degree = !is.na(degree_term) & degree_term < term)
  readable <- placed %>% filter(!prior_degree, readable)
  cedar_debug("[credit-standing.R] ", nrow(readable), " readable student-terms of ", nrow(placed))

  # A year later, a term at a time: follow_students() takes one start a student.
  followed <- bind_rows(lapply(split(readable, readable$term), function(rows) {
    follow_students(rows %>% transmute(student_id, start = term), enrolled %>% select(student_id, term),
                    awarded, follow_terms, settled, degree_edge) %>%
      filter(step == follow_terms) %>%
      transmute(student_id, term = start,
                outcome = dplyr::if_else(degree, "degree", dplyr::if_else(enrolled, "enrolled", "gone")))
  }))
  if (nrow(followed) == 0L) followed <- tibble::tibble(student_id = character(), term = integer(), outcome = character())

  students <- readable %>%
    left_join(followed, by = c("student_id", "term"), relationship = "one-to-one") %>%
    transmute(student_id, term, primary_major_code, college = primary_college_code, dept_code = primary_dept_code,
              student_campus, earned, band = factor(labels[findInterval(earned, breaks) + 1L], levels = labels),
              elsewhere, earned_here, attempted, past_ceiling,
              group = graduation_group(earned, past_ceiling, near, line),
              term_credits = as.numeric(attempted_unm_credits), outcome)
  count_outcomes <- function(rows) {
    rows %>%
      summarize(n = n(), n_followed = sum(!is.na(outcome)), n_degree = sum(outcome %in% "degree"),
                n_enrolled = sum(outcome %in% "enrolled"), n_gone = sum(outcome %in% "gone"), .groups = "drop")
  }
  by_term <- students %>% group_by(term, band, .drop = FALSE) %>% count_outcomes()
  terms <- placed %>%
    group_by(term) %>%
    summarize(n_enrolled = n(), n_prior_degree = sum(prior_degree),
              n_not_readable = sum(!prior_degree & !readable), n_before_records = sum(!prior_degree & !whole),
              # What can be read of a record that began earlier is a floor under the student's credits.
              n_before_records_far = sum(!prior_degree & !whole & !is.na(earned) & earned >= near),
              n_placed = sum(!prior_degree & readable),
              .groups = "drop") %>%
    mutate(followed = term %in% followed$term) %>%
    arrange(term)
  # Every group a row in every anchor term: a group with no student that term
  # is a row of zeros, not a missing row.
  by_group <- tibble::tibble(term = rep(terms$term, each = nrow(GRADUATION_GROUPS)),
                             group = rep(GRADUATION_GROUPS$group, times = nrow(terms))) %>%
    left_join(students %>% filter(!is.na(group)) %>% group_by(term, group) %>% count_outcomes(),
              by = c("term", "group"), relationship = "one-to-one") %>%
    mutate(across(c(n, n_followed, n_degree, n_enrolled, n_gone), ~ dplyr::coalesce(.x, 0L)))

  took <- .credit_standing_courses(students, attempts, graded, as.integer(opt$min_n %||% 10L),
                                   as.integer(opt$min_major_n %||% 3L))
  followed_terms <- terms$term[terms$followed]
  list(students = students, by_term = by_term, by_group = by_group, terms = terms, courses = took$courses,
       course_mix = took$mix, courses_by_major = took$courses_by_major, course_mix_by_major = took$mix_by_major,
       meta = list(term_type = term_type, latest_term = if (nrow(terms) > 0L) terms$term[[nrow(terms)]],
                   followed_term = if (length(followed_terms) > 0L) followed_terms[[length(followed_terms)]],
                   records_begin = if (!is.null(opt$data_edges[["first_enrolled"]])) as.integer(opt$data_edges[["first_enrolled"]]),
                   line = line, near = near, ceiling = ceiling, breaks = breaks, bands = labels,
                   follow_terms = follow_terms, settled_edge = settled, graded_edge = graded,
                   degree_edge = degree_edge, last_anchor = last_anchor, course_term = took$term,
                   n_course_students = took$n_students, min_n = as.integer(opt$min_n %||% 10L),
                   min_major_n = as.integer(opt$min_major_n %||% 3L),
                   scope = list(student_level = opt$student_level, campus = opt$campus, college = opt$college,
                                dept_code = opt$dept_code)))
}

# What the students with the credits ("past": past the line, under the
# ceiling) took in the latest anchor term with grades, beside the students
# close to a degree ("near"), who are the comparison. A student past the
# ceiling is in neither. The same again by the student's major that term:
# a course is listed under a major when `min_major_n` of its students past
# the line took it (the major's count, not the pooled one, so a small
# program's courses are not hidden behind the pooled floor).
.credit_standing_courses <- function(students, attempts, graded, min_n, min_major_n) {
  need <- c("student_id", "term", "subject_course", "campus", "department", "level", "outcome_category")
  missing <- setdiff(need, names(attempts))
  if (length(missing) > 0L) stop("[credit-standing.R] attempts lacks ", paste(missing, collapse = ", "), call. = FALSE)
  graded_terms <- students$term[students$term <= graded]
  no_courses <- tibble::tibble(subject_course = character(), campus = character(), n_students = integer(),
                               n_own_dept = integer(), share_pct = numeric())
  no_mix <- tibble::tibble(group = character(), n_students = integer(), n_courses = integer(),
                           n_own_dept = integer(), n_upper = integer())
  empty <- list(courses = no_courses, mix = no_mix,
                courses_by_major = dplyr::bind_cols(tibble::tibble(primary_major_code = character()), no_courses),
                mix_by_major = dplyr::bind_cols(tibble::tibble(primary_major_code = character()), no_mix),
                term = NULL, n_students = 0L)
  if (length(graded_terms) == 0L) return(empty)
  course_term <- max(graded_terms)  # MAX-TERM-OK: the latest anchor term at or before last_graded, not an edge of its own
  who <- students %>%
    filter(term == course_term, group %in% c("credits", "close")) %>%
    transmute(student_id, primary_major_code, dept_code, group = ifelse(group == "credits", "past", "near"))
  rows <- attempts %>%
    filter(as.integer(term) == course_term, outcome_category != "early_drop") %>%
    inner_join(who, by = "student_id", relationship = "many-to-one") %>%
    mutate(own = !is.na(dept_code) & !is.na(department) & department == dept_code)
  n_past <- sum(who$group == "past")
  courses <- rows %>%
    filter(group == "past") %>%
    group_by(subject_course, campus) %>%
    summarize(n_students = n_distinct(student_id), n_own_dept = n_distinct(student_id[own]), .groups = "drop") %>%
    filter(n_students >= min_n) %>%
    mutate(share_pct = 100 * n_students / n_past) %>%
    arrange(desc(n_students), subject_course, campus)
  mix <- rows %>%
    group_by(group) %>%
    summarize(n_courses = n(), n_own_dept = sum(own), n_upper = sum(level != "lower"), .groups = "drop") %>%
    right_join(who %>% count(group, name = "n_students"), by = "group", relationship = "one-to-one") %>%
    mutate(across(c(n_courses, n_own_dept, n_upper), ~ dplyr::coalesce(.x, 0L))) %>%
    select(group, n_students, n_courses, n_own_dept, n_upper) %>%
    arrange(desc(group))
  # By major: each major's students past the line, and the share of them who
  # took each course.
  major_past <- who %>% filter(group == "past") %>% count(primary_major_code, name = "n_major")
  courses_by_major <- rows %>%
    filter(group == "past") %>%
    group_by(primary_major_code, subject_course, campus) %>%
    summarize(n_students = n_distinct(student_id), n_own_dept = n_distinct(student_id[own]), .groups = "drop") %>%
    filter(n_students >= min_major_n) %>%
    inner_join(major_past, by = "primary_major_code", relationship = "many-to-one") %>%
    mutate(share_pct = 100 * n_students / n_major) %>%
    select(primary_major_code, subject_course, campus, n_students, n_own_dept, share_pct) %>%
    arrange(primary_major_code, desc(n_students), subject_course, campus)
  mix_by_major <- rows %>%
    group_by(primary_major_code, group) %>%
    summarize(n_courses = n(), n_own_dept = sum(own), n_upper = sum(level != "lower"), .groups = "drop") %>%
    right_join(who %>% count(primary_major_code, group, name = "n_students"), by = c("primary_major_code", "group"),
               relationship = "one-to-one") %>%
    mutate(across(c(n_courses, n_own_dept, n_upper), ~ dplyr::coalesce(.x, 0L))) %>%
    select(primary_major_code, group, n_students, n_courses, n_own_dept, n_upper) %>%
    arrange(primary_major_code, desc(group))
  list(courses = courses, mix = mix, courses_by_major = courses_by_major, mix_by_major = mix_by_major,
       term = course_term, n_students = n_past)
}
