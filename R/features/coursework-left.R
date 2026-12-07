# coursework-left.R — What Was Left: the view of get_coursework_to_degree() for a page
#
# The Graduation payload's `left` (build_graduation_dashboard() with
# opt$coursework_left): the students who reached the far-along line, had two
# years to finish and were awarded a degree, and what they still passed here
# on the way. Dept Trends > Graduation > Leaving Without a Degree shows it for
# a department's majors. This file lays the reading out: whether there is
# enough to describe, the headline numbers, each figure's parts, the course
# rows, and one text rendering, format_coursework_left(), the only place a
# number is rounded for text.
#
#   coursework_left_ready(), coursework_left_status()
#   coursework_left_facts()          the cards' headline numbers
#   coursework_left_kind_parts()     the courses, by kind
#   coursework_left_term_parts()     the students, by regular terms still to go
#   coursework_left_field_parts()    the students with a minor or second major
#   coursework_left_course_rows()    the courses most of them still passed
#   format_coursework_left()         the text preview

# The kinds as a figure draws them: the two kinds of other course are one
# part, with the upper-division ones named beside it. A tone is a swatch, not
# a verdict.
COURSEWORK_LEFT_PARTS <- tibble::tribble(
  ~part,          ~tone,     ~label,
  "major_upper",  "info",    "upper-division in the major",
  "major_lower",  "neutral", "lower-division in the major",
  "second_field", "success", "in the department of their minor or second major",
  "gen_ed",       "warning", "on the Gen Ed list",
  "other",        "muted",   "anything else"
)
# Regular terms still to go, as a figure's parts, by number. The first part
# holds none too; the last holds every count from its number up when students
# are given longer than that to finish.
COURSEWORK_LEFT_TERM_WORDS <- c("one", "two", "three", "four")

#' Whether enough students finished to describe what they had left
#' @param left `payload$left` ([build_graduation_dashboard()]), or NULL.
coursework_left_ready <- function(left) {
  !is.null(left) && left$meta$n_finished >= left$meta$min_n
}

#' Why there are no figures, in the page's words
#' @param left `payload$left`.
#' @return One sentence; NULL when the figures can be drawn.
coursework_left_status <- function(left) {
  if (is.null(left)) return("What was left is not read for this scope.")
  if (coursework_left_ready(left)) return(NULL)
  m <- left$meta
  words <- graduation_line_words(m$line, m$basis)
  if (m$n_starts == 0L) return(paste0("No major here reached ", words, " where it can be seen."))
  if (m$n_followed == 0L) {
    return(paste0("The majors who reached ", words, " did so too recently to have had ", m$follow_terms,
                  " regular terms to finish."))
  }
  paste0("Too few to describe: ", fmt_count(m$n_finished), " of the ", fmt_count(m$n_followed),
         " majors who reached ", words, " and had ", m$follow_terms,
         " regular terms to finish were awarded a degree in that time.")
}

#' The headline numbers of what was left
#'
#' The middle student's, so one student with a great deal left does not move
#' them.
#' @param left `payload$left`.
#' @return list(`n_finished`, `n_followed`, `median_courses`, `median_terms`,
#'   `median_credits`, `n_with_field`, `field_pct`, `mean_field_courses` (in
#'   the second field's department, over the students who have one; NA with
#'   none)).
coursework_left_facts <- function(left) {
  s <- left$students
  m <- left$meta
  in_field <- left$kinds$n_courses[left$kinds$kind == "second_field"]
  list(n_finished = m$n_finished, n_followed = m$n_followed,
       median_courses = stats::median(s$n_courses), median_terms = stats::median(s$n_terms),
       median_credits = stats::median(s$credits), n_with_field = m$n_with_field,
       field_pct = if (m$n_finished > 0L) 100 * m$n_with_field / m$n_finished else NA_real_,
       mean_field_courses = if (m$n_with_field > 0L) in_field / m$n_with_field else NA_real_)
}

#' The courses they still passed, by kind, as a figure's parts
#' @param left `payload$left`.
#' @return `n`, `tone`, `label`, `detail`, as cedar_segment_figure() takes
#'   them, with `mean_courses` (a student, over everyone who finished).
coursework_left_kind_parts <- function(left) {
  k <- left$kinds
  count <- function(kinds) sum(k$n_courses[k$kind %in% kinds])
  parts <- COURSEWORK_LEFT_PARTS %>%
    mutate(n = vapply(part, function(p) count(if (p == "other") c("other_upper", "other_lower") else p), numeric(1),
                      USE.NAMES = FALSE),
           mean_courses = if (left$meta$n_finished > 0L) n / left$meta$n_finished else NA_real_,
           detail = paste0(sprintf("%.2f", mean_courses), " a student"))
  upper <- count("other_upper")
  parts$detail[parts$part == "other"] <- paste0(parts$detail[parts$part == "other"], "; ", fmt_count(upper),
                                                " of them upper-division")
  parts %>% mutate(n = as.integer(n)) %>% select(part, n, tone, label, detail, mean_courses)
}

#' The students by the regular terms they still enrolled in
#' @param left `payload$left`.
#' @return `n`, `tone`, `label`, `detail`, as cedar_segment_figure() takes them.
coursework_left_term_parts <- function(left) {
  top <- length(COURSEWORK_LEFT_TERM_WORDS)
  slot <- pmin(pmax(left$students$n_terms, 1L), top)
  label <- paste(COURSEWORK_LEFT_TERM_WORDS, "more regular", c("term", rep("terms", top - 1L)))
  label[[1]] <- paste0(label[[1]], ", or none")
  if (left$meta$follow_terms > top) label[[top]] <- paste(COURSEWORK_LEFT_TERM_WORDS[[top]], "or more regular terms")
  tibble::tibble(n = tabulate(slot, nbins = top), tone = c("success", "info", "neutral", "warning"),
                 label = label, detail = NA_character_)
}

#' The students with a minor or a second major, and without
#' @param left `payload$left`.
#' @return `n`, `tone`, `label`, `detail`, as cedar_segment_figure() takes them.
coursework_left_field_parts <- function(left) {
  f <- coursework_left_facts(left)
  tibble::tibble(
    n = c(f$n_with_field, f$n_finished - f$n_with_field), tone = c("success", "muted"),
    label = c("had one", "had neither"),
    detail = c(if (is.na(f$mean_field_courses)) NA_character_ else {
      paste0(sprintf("%.2f", f$mean_field_courses), " courses passed in its department, on average")
    }, NA_character_))
}

#' The courses most of them still passed
#' @param left `payload$left`.
#' @param top How many to keep.
#' @return The cone's `courses`, the most common first: `subject_course`,
#'   `n_students`, `share_pct`, `n_major`, `n_second_field`, `upper`, with
#'   `n_for_field`: the students it was in a minor's or second major's
#'   department for, NA for a course that was every student's own major's
#'   (it cannot be anyone's second field, so a zero there says nothing).
coursework_left_course_rows <- function(left, top = 25L) {
  utils::head(left$courses, top) %>%
    mutate(n_for_field = dplyr::if_else(n_major == n_students, NA_integer_, n_second_field))
}

#' What was left, as text
#'
#' @param left `payload$left`.
#' @return Character vector, one element per line.
format_coursework_left <- function(left) {
  if (is.null(left)) return("What was left: not read.")
  m <- left$meta
  words <- graduation_line_words(m$line, m$basis)
  head <- c(
    paste0("What was left at ", words),
    sprintf("  reached it and can be read: %s (%s cannot); too recent to follow: %s; followed: %s",
            fmt_count(m$n_starts), fmt_count(m$n_not_readable), fmt_count(m$n_too_recent), fmt_count(m$n_followed)),
    sprintf("  awarded a degree within %d regular terms: %s (%s in the term they reached it); not in that time: %s",
            m$follow_terms, fmt_count(m$n_finished), fmt_count(m$n_same_term), fmt_count(m$n_not_finished)))
  if (!coursework_left_ready(left)) return(c(head, paste0("  ", coursework_left_status(left))))
  f <- coursework_left_facts(left)
  num <- function(x) format(round(x, 1), nsmall = 0)
  parts <- coursework_left_kind_parts(left)
  total <- sum(parts$n)
  terms <- coursework_left_term_parts(left)
  courses <- coursework_left_course_rows(left)
  c(head,
    sprintf("  started between %s and %s; grades and degrees read through %s", fmt_term(m$first_start),
            fmt_term(m$last_start), fmt_term(m$edge)),
    sprintf("  the middle student still passed %s courses here, over %s regular terms, for %s credits",
            num(f$median_courses), num(f$median_terms), num(f$median_credits)),
    sprintf("  the %s courses they passed, by kind (courses, share, a student):", fmt_count(total)),
    sprintf("    %-52s %6s %6s %6s", parts$label, fmt_count(parts$n),
            if (total > 0L) sprintf("%.1f%%", 100 * parts$n / total) else "--", sprintf("%.2f", parts$mean_courses)),
    sprintf("    other upper-division courses among anything else: %s",
            fmt_count(left$kinds$n_courses[left$kinds$kind == "other_upper"])),
    sprintf("  regular terms still to go: %s", paste0(terms$label, " ", fmt_count(terms$n), collapse = "; ")),
    sprintf("  a minor or a second major: %s of %s (%.1f%%)%s%s", fmt_count(f$n_with_field), fmt_count(f$n_finished),
            f$field_pct,
            if (is.na(f$mean_field_courses)) "" else {
              sprintf("; %.2f courses in its department a student", f$mean_field_courses)
            },
            if (m$n_field_no_unit == 0L) "" else {
              sprintf("; %s whose minor has no unit on file", fmt_count(m$n_field_no_unit))
            }),
    sprintf("  courses %s or more of them still passed (students, share, of them for a minor or second major):",
            m$min_n),
    if (nrow(courses) == 0L) "    none" else {
      sprintf("    %-12s %5s %6s %5s", courses$subject_course, fmt_count(courses$n_students),
              sprintf("%.1f%%", courses$share_pct), fmt_count(courses$n_second_field))
    })
}
