# dept-courses-not-passed.R — the department's courses its majors in the three groups have not passed
#
# Dept Trends > Graduation, for one department's undergraduate majors in the
# three groups Graduation follows (GRADUATION_GROUPS): which of the
# department's own courses they have tried and not passed, whether the majors
# carrying one were found a year later less often, and how the last term of
# the majors who left ended. Each is get_courses_not_passed() read at a term:
#
#   Now           the latest fall's majors in the groups (get_credit_standing(),
#                 its latest anchor term), entering that fall.
#   A year later  the latest fall with a year later to read (its followed
#                 term), entering that fall, set beside where each was a
#                 year on: carrying a course not passed or not.
#   Left          the majors in the groups who left (get_exit_credits()),
#                 entering their last term, and that term's own result.
#
# The groups are placed by the cones that place them (the running timeline
# for the enrolled, the registrar's totals for those who left); nothing here
# places a student. One fall a year later, never a line of falls: a record
# that began before the class lists hides the courses tried then, so early
# falls would read fewer students carrying one for that reason alone.
#
# A sibling of graduation-groups.R, not a part of it: that payload counts the
# groups for any scope; this one reads one department's own courses, so it
# needs the attempts and a department, and is built for Dept Trends only.
# One text rendering, format_dept_courses_not_passed(), is the only place a
# number is rounded for text; the module rounds in its column formats.
#
#   build_dept_courses_not_passed()       the payload
#   dept_courses_not_passed_findings()    its three cards' numbers
#   format_dept_courses_not_passed()      the text preview

# The smallest count of majors that names a course, and of majors a share
# needs (the course's majors who tried it; each side of the year-later
# comparison; a group's majors on a card).
DEPT_COURSES_NOT_PASSED_MIN_LIST <- 3L
DEPT_COURSES_NOT_PASSED_MIN_N <- 10L

#' The department's courses its majors in the three groups have not passed
#'
#' @param standing A `get_credit_standing()` result for the department's
#'   majors (`students`, `meta$latest_term`, `meta$followed_term`).
#' @param exit A `get_exit_credits()` result for the same majors (`students`).
#' @param attempts `cedar_attempts`.
#' @param opt `dept_code` (required, one: whose courses are read),
#'   `data_edges` (required, with `last_graded`), `min_list`, `min_n`.
#' @return list(`now` one row a group, in `GRADUATION_GROUPS` order: `group`,
#'   `label`, `n`, `n_carrying`; `year_later` one row for carrying a course
#'   not passed and one for not (`carrying`, `n_followed`, `n_degree`,
#'   `n_enrolled`, `n_gone`, `gone_pct`, NA under `min_n`); `last_term` one
#'   row a group: `n_left`, `n_passed_some`, `n_passed_none`, `n_unknown`,
#'   `n_none_tried`, `n_not_judged`, `passed_none_pct` (of the first two; NA
#'   under `min_n`); `followed_term_result` the same counts for the year-later
#'   fall's majors in that fall, as one row; `courses` one row a course and
#'   campus that `min_list` majors carry now or carried into their last term:
#'   `subject_course`, `campus`, `n_now`, `n_tried_now`, `not_passed_pct` (of
#'   `n_tried_now`, NA under `min_n`), `n_left`; `meta`).
build_dept_courses_not_passed <- function(standing, exit, attempts, opt = list()) {
  dept <- opt$dept_code
  if (length(dept) != 1L || is.na(dept)) {
    stop("[dept-courses-not-passed.R] opt$dept_code names one department.", call. = FALSE)
  }
  if (is.null(standing$students) || !all(c("student_id", "term", "group", "outcome") %in% names(standing$students))) {
    stop("[dept-courses-not-passed.R] `standing` lacks its students (get_credit_standing()).", call. = FALSE)
  }
  if (is.null(exit$students) || !all(c("student_id", "exit_term", "group") %in% names(exit$students))) {
    stop("[dept-courses-not-passed.R] `exit` lacks its students (get_exit_credits()).", call. = FALSE)
  }
  min_list <- as.integer(opt$min_list %||% DEPT_COURSES_NOT_PASSED_MIN_LIST)
  min_n <- as.integer(opt$min_n %||% DEPT_COURSES_NOT_PASSED_MIN_N)
  sm <- standing$meta
  in_groups <- function(rows) rows %>% filter(!is.na(group))
  now <- standing$students %>% filter(term %in% sm$latest_term) %>% in_groups() %>%
    select(student_id, term, group)
  followed <- standing$students %>% filter(term %in% sm$followed_term, !is.na(outcome)) %>% in_groups() %>%
    select(student_id, term, group, outcome)
  left <- exit$students %>% in_groups() %>% transmute(student_id, term = as.integer(exit_term), group)

  asked <- bind_rows(now, followed, left) %>% distinct(student_id, term)
  read <- get_courses_not_passed(attempts, asked, list(data_edges = opt$data_edges, course_dept_code = dept))
  per_student <- read$students %>% select(student_id, term, n_not_passed, term_result)
  # A student past the graded edge is not read; each set says how many.
  with_read <- function(rows) rows %>% inner_join(per_student, by = c("student_id", "term"), relationship = "one-to-one")
  now_read <- with_read(now)
  followed_read <- with_read(followed)
  left_read <- with_read(left)

  by_group <- function(rows, ...) {
    tibble::tibble(group = GRADUATION_GROUPS$group, label = GRADUATION_GROUPS$label) %>%
      left_join(rows %>% group_by(group) %>% summarize(..., .groups = "drop"), by = "group", relationship = "one-to-one")
  }
  zero <- function(x) dplyr::coalesce(x, 0L)
  now_groups <- by_group(now_read, n = n(), n_carrying = sum(n_not_passed > 0L)) %>%
    mutate(across(c(n, n_carrying), zero))

  year_later <- tibble::tibble(carrying = c(TRUE, FALSE)) %>%
    left_join(followed_read %>%
                group_by(carrying = n_not_passed > 0L) %>%
                summarize(n_followed = n(), n_degree = sum(outcome == "degree"), n_enrolled = sum(outcome == "enrolled"),
                          n_gone = sum(outcome == "gone"), .groups = "drop"),
              by = "carrying", relationship = "one-to-one") %>%
    mutate(across(c(n_followed, n_degree, n_enrolled, n_gone), zero),
           gone_pct = ifelse(n_followed >= min_n, 100 * n_gone / n_followed, NA_real_))

  results <- function(rows) {
    rows %>% summarize(n_left = n(), n_passed_some = sum(term_result %in% "passed_some"),
                       n_passed_none = sum(term_result %in% "passed_none"), n_unknown = sum(term_result %in% "unknown"),
                       n_none_tried = sum(term_result %in% "none_tried"), n_not_judged = sum(is.na(term_result)))
  }
  passed_none_pct <- function(rows) {
    judged <- rows$n_passed_some + rows$n_passed_none
    ifelse(judged >= min_n, 100 * rows$n_passed_none / judged, NA_real_)
  }
  last_term <- tibble::tibble(group = GRADUATION_GROUPS$group, label = GRADUATION_GROUPS$label) %>%
    left_join(left_read %>% group_by(group) %>% results(), by = "group", relationship = "one-to-one") %>%
    mutate(across(c(n_left, n_passed_some, n_passed_none, n_unknown, n_none_tried, n_not_judged), zero))
  last_term$passed_none_pct <- passed_none_pct(last_term)
  followed_term_result <- results(followed_read) %>% rename(n_students = n_left)
  followed_term_result$passed_none_pct <- passed_none_pct(followed_term_result)

  carried <- read$courses %>% filter(!passed)
  key <- c("student_id", "term")
  courses <- full_join(
    read$courses %>% semi_join(now_read, by = key) %>%
      group_by(subject_course, campus) %>%
      summarize(n_now = sum(!passed), n_tried_now = n(), .groups = "drop"),
    carried %>% semi_join(left_read, by = key) %>% count(subject_course, campus, name = "n_left"),
    by = c("subject_course", "campus"), relationship = "one-to-one") %>%
    mutate(across(c(n_now, n_tried_now, n_left), zero),
           not_passed_pct = ifelse(n_tried_now >= min_n, 100 * n_now / n_tried_now, NA_real_))
  n_courses_now <- sum(courses$n_now > 0L)
  courses <- courses %>%
    filter(n_now >= min_list | n_left >= min_list) %>%
    arrange(desc(n_now), desc(n_left), subject_course, campus) %>%
    select(subject_course, campus, n_now, n_tried_now, not_passed_pct, n_left)

  em <- exit$meta
  list(now = now_groups, year_later = year_later, last_term = last_term,
       followed_term_result = followed_term_result, courses = courses,
       meta = list(dept_code = dept, now_term = sm$latest_term, followed_term = sm$followed_term,
                   graded_edge = read$meta$graded_edge, min_list = min_list, min_n = min_n,
                   n_now = nrow(now), n_now_read = nrow(now_read), n_now_carrying = sum(now_groups$n_carrying),
                   n_followed = nrow(followed), n_followed_read = nrow(followed_read),
                   n_left = nrow(left), n_left_read = nrow(left_read),
                   first_exit_term = em$first_exit_term, last_exit_term = em$last_exit_term,
                   n_courses_now = n_courses_now, n_courses_listed = nrow(courses)))
}

# A share as a card shows it, from a whole-number count of a total.
.dcnp_pct <- function(n, total) if (total > 0L) sprintf("%.1f%%", 100 * n / total) else "—"

#' The numbers behind the section's three cards
#'
#' @param payload A `build_dept_courses_not_passed()` result.
#' @return list(`now` (`n`, `n_carrying`, `share`, `meters`), `year_later`
#'   (`compared`, `gap_figure`, `reading`, `meters`, `chance` (how far chance
#'   alone could move the gap, rate_gap_chance_words(); NA when not
#'   compared), `n_carrying`, `n_not_carrying`), `last_term` (`n_judged`, `n_passed_none`, `share`,
#'   `meters`)). Each `meters` is a cedar_meter_list() frame: a group's row
#'   only when it has `min_n` students, and the share as a fraction.
dept_courses_not_passed_findings <- function(payload) {
  m <- payload$meta
  cnt <- fmt_count
  now <- payload$now
  now_meters <- now %>% filter(n >= m$min_n) %>%
    transmute(label, share = n_carrying / n, text = paste(cnt(n_carrying), "of", cnt(n), "carrying one"))

  y <- payload$year_later
  with <- y[y$carrying, ]
  without <- y[!y$carrying, ]
  compared <- !is.na(with$gone_pct) && !is.na(without$gone_pct)
  gap <- if (compared) sprintf("%+.1f points", with$gone_pct - without$gone_pct) else NA_character_
  shown <- if (compared) as.numeric(sub(" points$", "", gap)) else NA_real_
  year_meters <- if (compared) {
    data.frame(label = c("Carrying a course not passed", "Carrying none"),
               share = c(with$gone_pct, without$gone_pct) / 100,
               text = paste(cnt(c(with$n_gone, without$n_gone)), "of", cnt(c(with$n_followed, without$n_followed)),
                            "not enrolled"),
               stringsAsFactors = FALSE)
  }

  lt <- payload$last_term
  judged <- lt$n_passed_some + lt$n_passed_none
  last_meters <- lt %>% mutate(judged = n_passed_some + n_passed_none) %>% filter(judged >= m$min_n) %>%
    transmute(label, share = n_passed_none / judged, text = paste(cnt(n_passed_none), "of", cnt(judged), "passed none"))
  ft <- payload$followed_term_result
  ft_judged <- ft$n_passed_some + ft$n_passed_none
  if (ft_judged >= m$min_n) {
    last_meters <- rbind(last_meters, data.frame(
      label = paste("Every major in the groups in", fmt_term(m$followed_term)),
      share = ft$n_passed_none / ft_judged,
      text = paste(cnt(ft$n_passed_none), "of", cnt(ft_judged), "passed none that term"), stringsAsFactors = FALSE))
  }

  list(
    now = list(n = sum(now$n), n_carrying = sum(now$n_carrying), share = .dcnp_pct(sum(now$n_carrying), sum(now$n)),
               meters = now_meters),
    # The gap leads its card with its ± after it (rate_gap_chance(), from the two sides' counts).
    year_later = list(compared = compared,
                      gap_figure = if (!compared) NA_character_ else fmt_points(
                        with$gone_pct - without$gone_pct,
                        chance = rate_gap_chance(with$n_gone, with$n_followed, without$n_gone, without$n_followed)$chance),
                      reading = if (!compared) NA_character_ else if (shown > 0) "more often not enrolled a year later"
                                else if (shown < 0) "less often not enrolled a year later"
                                else "as often not enrolled a year later",
                      meters = year_meters,
                      n_carrying = with$n_followed, n_not_carrying = without$n_followed),
    last_term = list(n_judged = sum(judged), n_passed_none = sum(lt$n_passed_none),
                     share = .dcnp_pct(sum(lt$n_passed_none), sum(judged)), meters = last_meters))
}

#' The payload as text: every number the section shows
#'
#' @param payload A `build_dept_courses_not_passed()` result.
#' @param titles Optional named character vector of course titles by code.
#' @return A character vector of lines.
format_dept_courses_not_passed <- function(payload, titles = NULL) {
  m <- payload$meta
  f <- dept_courses_not_passed_findings(payload)
  cnt <- fmt_count
  pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
  lines <- c(
    paste0("# Courses not yet passed: ", m$dept_code),
    paste0("Now (", fmt_term(m$now_term), "): ", cnt(f$now$n_carrying), " of ", cnt(f$now$n),
           " majors in the three groups carry a course of the department not passed (", f$now$share, ")"),
    paste0("  ", payload$now$label, ": ", cnt(payload$now$n_carrying), " of ", cnt(payload$now$n)))
  y <- payload$year_later
  lines <- c(lines,
    paste0("A year later (", if (is.null(m$followed_term)) "no fall followed" else fmt_term(m$followed_term), "): ",
           if (f$year_later$compared) f$year_later$gap_figure else "not compared"),
    paste0("  ", ifelse(y$carrying, "Carrying one", "Carrying none"), ": ", cnt(y$n_gone), " of ", cnt(y$n_followed),
           " not enrolled (", pct(y$gone_pct), "), ", cnt(y$n_degree), " a degree, ", cnt(y$n_enrolled), " enrolled"))
  lt <- payload$last_term
  lines <- c(lines,
    paste0("Left, last term: ", cnt(f$last_term$n_passed_none), " of ", cnt(f$last_term$n_judged),
           " passed no course (", f$last_term$share, ")"),
    paste0("  ", lt$label, ": ", cnt(lt$n_passed_none), " of ", cnt(lt$n_passed_some + lt$n_passed_none),
           " (", pct(lt$passed_none_pct), "); ", cnt(lt$n_unknown), " waiting on a grade, ", cnt(lt$n_none_tried),
           " with no course tried, ", cnt(lt$n_not_judged), " not judged"))
  c_rows <- payload$courses
  lines <- c(lines, paste0("Courses: ", cnt(m$n_courses_listed), " listed; ", cnt(m$n_courses_now),
                           " carried by a major now"))
  if (nrow(c_rows) > 0L) {
    title <- if (is.null(titles)) rep("", nrow(c_rows)) else paste0(" ", dplyr::coalesce(titles[c_rows$subject_course], ""))
    lines <- c(lines, paste0("  ", c_rows$subject_course, " (", c_rows$campus, ")", title, ": now ", cnt(c_rows$n_now),
                             " of ", cnt(c_rows$n_tried_now), " who tried it (", pct(c_rows$not_passed_pct),
                             "); left carrying it ", cnt(c_rows$n_left)))
  }
  lines
}
