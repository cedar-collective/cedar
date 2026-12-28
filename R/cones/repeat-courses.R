# Which courses are students taking again after a D, F or W, and do they pass?
#
# Over the last `n_window` terms of one term type, every course on every campus
# (a campus-course is the grain): how many of its attempts are repeats
# (flag_repeat_attempts(): an earlier DFW grade in the course, no pass since),
# their share, and how often a repeat passes beside how often a first attempt
# does. Ranked by repeats, because the count is where the students are.
#
# The two pass rates describe two groups of students, not what repeating does:
# a student repeating a course has already not passed it once.
#
# The scope is DFW Rates' (prepare_dfw_attempts()), so a course's attempts here
# are its attempts there. Every count is summarize_attempt_outcomes()'.
#
# Exported functions:
#   get_repeat_courses(attempts, opt)

#' Courses ranked by the students taking them again
#'
#' @param attempts The attempt measure table (`cedar_attempts`), whole.
#' @param opt prepare_dfw_attempts()' options (`term_type` required, `level`,
#'   `campus`, `college`, `dept_code`, `data_edges`), plus `n_window` (default
#'   3 terms), `min_window_n` (default DFW_BOARD_MIN_WINDOW_N: a course is
#'   `listed` with this many attempts in the window) and `min_kind_n` (default
#'   10: the fewest repeats, or first attempts, given a pass rate).
#' @return A list: `courses` (a row per campus-course, most repeats first:
#'   `rank`, `campus`, `subject_course`, `n_attempts`, `n_repeat`,
#'   `n_after_pass`, `repeat_pct` (of attempts), `n_first`,
#'   `repeat_pass_pct`, `first_pass_pct` (NA under `min_kind_n`),
#'   `repeat_share`, `cum_share` (of the window's repeats, 0-1), `listed`);
#'   `terms` (the same counts and rates for every term of the type, all courses
#'   in scope together); `course_terms` (`n_attempts`, `n_repeat`, `repeat_pct`
#'   for each course in the window, every term of the type); `totals` (the
#'   window's one row); `meta` (`window_terms`, `graded_edge`, `history_from`
#'   (the first term of the table, before which no DFW grade is seen) and the
#'   options).
get_repeat_courses <- function(attempts, opt = list()) {
  n_window <- opt$n_window %||% 3L
  min_window_n <- as.integer(opt$min_window_n %||% DFW_BOARD_MIN_WINDOW_N)
  min_kind_n <- as.integer(opt$min_kind_n %||% 10L)
  rows <- flag_repeat_attempts(prepare_dfw_attempts(attempts, opt), attempts)
  window <- dfw_window_terms(rows, n_window)
  in_window <- rows %>% dplyr::filter(term %in% .env$window)
  key <- c("campus", "subject_course")

  courses <- .repeat_counts(in_window, key, min_kind_n) %>%
    dplyr::arrange(dplyr::desc(n_repeat), dplyr::desc(n_attempts), campus, subject_course)
  n_repeats <- sum(courses$n_repeat)
  courses <- courses %>%
    dplyr::mutate(rank = dplyr::row_number(),
                  repeat_share = if (n_repeats > 0) n_repeat / n_repeats else NA_real_,
                  cum_share = cumsum(repeat_share),
                  listed = n_attempts >= min_window_n) %>%
    dplyr::relocate(rank)
  cedar_debug("[repeat-courses.R] ", nrow(courses), " campus-courses, ", n_repeats, " repeats in ",
              paste(window, collapse = ", "))
  list(
    courses = courses,
    terms = .repeat_counts(rows, "term", min_kind_n) %>% dplyr::arrange(term),
    course_terms = .repeat_counts(rows, c(key, "term"), min_kind_n) %>%
      dplyr::semi_join(courses, by = key) %>%
      dplyr::select(campus, subject_course, term, n_attempts, n_repeat, repeat_pct) %>%
      dplyr::arrange(campus, subject_course, term),
    totals = .repeat_counts(dplyr::mutate(in_window, .all = TRUE), ".all", min_kind_n) %>% dplyr::select(-.all),
    meta = list(term_type = opt$term_type, level = opt$level %||% "lower", campus = opt$campus,
                college = opt$college, dept_code = opt$dept_code, window_terms = sort(window),
                graded_edge = attr(rows, "graded_edge"), history_from = min(as.integer(attempts$term)),
                min_window_n = min_window_n, min_kind_n = min_kind_n)
  )
}

# Attempts, repeats and the two pass rates of each group: one row a group, its
# kinds counted by summarize_attempt_outcomes().
.repeat_counts <- function(rows, group_cols, min_kind_n) {
  counted <- summarize_attempt_outcomes(rows, c(group_cols, "attempt_kind"))
  rate <- function(k, n) dplyr::if_else(n >= min_kind_n, 100 * k / n, NA_real_)
  counted %>%
    dplyr::mutate(n_pass_all = n_attempts - n_dfw) %>%
    dplyr::group_by(dplyr::across(dplyr::all_of(group_cols))) %>%
    dplyr::summarize(
      n_all = sum(n_attempts),
      n_repeat = sum(n_attempts[attempt_kind == "repeat"]),
      n_first = sum(n_attempts[attempt_kind == "first"]),
      n_after_pass = sum(n_attempts[attempt_kind == "after_pass"]),
      .repeat_pass = sum(n_pass_all[attempt_kind == "repeat"]),
      .first_pass = sum(n_pass_all[attempt_kind == "first"]),
      .groups = "drop") %>%
    dplyr::mutate(repeat_pct = 100 * n_repeat / n_all,
                  repeat_pass_pct = rate(.repeat_pass, n_repeat),
                  first_pass_pct = rate(.first_pass, n_first)) %>%
    dplyr::rename(n_attempts = n_all) %>%
    dplyr::select(-.repeat_pass, -.first_pass)
}
