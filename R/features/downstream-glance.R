# Course Dynamics > Downstream > At a Glance: the story of a course's
# students in five steps, one row each, read off the results the other views
# already computed. No step is recomputed here: each reads one payload.
#
#   in_course     the course's DFW rate across its terms and its trend
#                 (get_course_outcome_rates() by campus and term, the DFW tab's)
#   coming_back   next-semester return, passed against did not pass
#                 (get_course_persistence(), Coming Back's chart)
#   non_takers    return against similar students who did not take it
#                 (build_course_similar_students(), Against Non-Takers)
#   next_courses  took the later course, and passed it
#                 (build_later_course(), Next Courses)
#   prepared      DFW in the later course, passed this one first against not
#                 (get_course_sequence_effect(), Prepared for It)
#
# A step whose payload has not arrived yet is "pending"; one that cannot be
# read for this course says why ("none"). Each ready step names the one
# campus it reads, the one with the most students, so its numbers are one
# campus's and never a blend (AGENTS.md, Campus).
#
# A ready step is a figure and no sentence: what its bars measure, the bars,
# a verdict the bars do not show (the gap, or the trend), and, where the step
# compares two groups, what was measured about them beforehand and differed,
# each group's value beside the other's. A card never calls a comparison
# unfair: it shows the difference and leaves the reading to the reader.
#
# Exported: downstream_glance(), DOWNSTREAM_GLANCE_STEPS.

DOWNSTREAM_GLANCE_STEPS <- c(
  in_course = "In the Course", coming_back = "Coming Back", non_takers = "Against Non-Takers",
  next_courses = "Next Courses", prepared = "Did Passing It First Help?"
)

# The most differences a card lists by default; its note says how many there
# were.
DOWNSTREAM_GLANCE_MAX_DIFFERENCES <- 3L

.glance_pct <- function(x) sprintf("%.1f%%", x)

.glance_row <- function(step, status, note = NA_character_, measure = NA_character_, bars = NULL,
                        verdict = NA_character_, tone = NA_character_, scope = NA_character_,
                        before = NULL) {
  list(step = step, title = DOWNSTREAM_GLANCE_STEPS[[step]], status = status, note = note,
       measure = measure, bars = bars, verdict = verdict, tone = tone, scope = scope, before = before)
}

# `of_what` names what each bar's count is out of ("2,487 who could have").
.glance_bars <- function(label, pct, n, of, reference = c(FALSE, TRUE), of_what = "") {
  tibble::tibble(label = label, share = pct / 100,
                 text = sprintf("%s (%s of %s%s)", .glance_pct(pct), fmt_count(n), fmt_count(of),
                                ifelse(nzchar(of_what), paste0(" ", of_what), "")),
                 reference = reference[seq_along(label)])
}

# What two compared groups differed on beforehand: `groups` names them as the
# bars do, `rows` holds one measured characteristic a row (`measure`, `first`,
# `second`: the two values, formatted) and `note` says who or what the rows
# cover. No row and a note is a comparison with nothing to list.
.glance_before <- function(groups, measure = character(), first = character(), second = character(), note) {
  list(groups = groups, rows = tibble::tibble(measure = measure, first = first, second = second), note = note)
}

.glance_need <- function(df, cols, what) {
  missing <- setdiff(cols, names(df))
  if (length(missing) > 0) {
    stop("[downstream-glance.R] ", what, " lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
}

# The DFW rate over every term on the campus with the most attempts, and the
# fitted line through the term type with the most attempts there.
.glance_in_course <- function(dfw_by_term) {
  .glance_need(dfw_by_term, c("campus", "term", "n_attempts", "n_dfw"), "the DFW-by-term table")
  by_term <- dfw_by_term %>%
    dplyr::filter(!is.na(n_attempts), n_attempts > 0) %>%
    dplyr::group_by(campus, term) %>%
    dplyr::summarize(n = sum(n_attempts), k = sum(n_dfw), .groups = "drop")
  if (nrow(by_term) == 0L) return(.glance_row("in_course", "none", "No graded attempt of this course to read."))
  campus_n <- by_term %>% dplyr::count(campus, wt = n, sort = TRUE)
  main <- campus_n$campus[[1]]
  rows <- by_term %>% dplyr::filter(campus == main) %>% dplyr::mutate(term_type = get_term_type(term))
  type <- rows %>% dplyr::count(term_type, wt = n, sort = TRUE) %>% dplyr::pull(term_type)
  type <- type[[1]]
  trend <- compute_rate_trend(rows %>% dplyr::filter(term_type == type), "term_type")
  pooled <- 100 * sum(rows$k) / sum(rows$n)
  .glance_row(
    "in_course", "ready",
    measure = paste0("DFW rate across ", nrow(rows), if (nrow(rows) == 1L) " term" else " terms"),
    bars = .glance_bars("All terms", pooled, sum(rows$k), sum(rows$n), reference = FALSE,
                        of_what = "graded attempts"),
    # The bar is every term pooled; the trend it cannot show is said here,
    # with the first and last rate of the term type it was fitted through.
    verdict = if (trend$direction == "too_few_terms") paste0("Too few ", type, " terms to read a trend") else paste0(
      c(rising = "DFW rising ", falling = "DFW falling ", steady = "DFW steady ")[[trend$direction]],
      type, " to ", type, ": ", .glance_pct(trend$first_pct), " in ", fmt_term(trend$first_term), ", ",
      .glance_pct(trend$last_pct), " in ", fmt_term(trend$last_term)),
    tone = c(rising = "worse", falling = "better", steady = NA, too_few_terms = NA)[[trend$direction]],
    scope = main
  )
}

# Next-semester return, students who passed against those who did not (a
# failing grade or a late withdrawal; an early drop is neither).
.glance_coming_back <- function(persistence) {
  .glance_need(persistence, c("campus", "outcome", "n_students", "n_returned"), "the persistence table")
  rows <- persistence %>%
    dplyr::filter(outcome != "early drop") %>%
    dplyr::mutate(passed = outcome == "pass") %>%
    dplyr::group_by(campus, passed) %>%
    dplyr::summarize(n = sum(n_students), k = sum(n_returned), .groups = "drop")
  if (nrow(rows) == 0L) return(.glance_row("coming_back", "none", "Too few graded students to read who came back."))
  main <- rows %>% dplyr::count(campus, wt = n, sort = TRUE) %>% dplyr::pull(campus)
  main <- main[[1]]
  p <- rows %>% dplyr::filter(campus == main, passed)
  f <- rows %>% dplyr::filter(campus == main, !passed)
  if (nrow(p) == 0L || nrow(f) == 0L) {
    return(.glance_row("coming_back", "none",
                       paste0("Students on ", main, " either all passed or none did, so the two cannot be compared."),
                       scope = main))
  }
  gap <- 100 * (p$k / p$n - f$k / f$n)
  .glance_row(
    "coming_back", "ready",
    measure = "Came back the next semester",
    bars = .glance_bars(c("Passed", "Did not pass"), 100 * c(p$k / p$n, f$k / f$n), c(p$k, f$k), c(p$n, f$n)),
    verdict = sprintf("%+.1f points for passing", gap),
    scope = main
  )
}

.glance_non_takers <- function(similar) {
  findings <- course_similar_students_findings(similar)
  r <- findings[findings$outcome == "return", , drop = FALSE]
  if (nrow(r) == 0L) {
    return(.glance_row("non_takers", "none", "Too few takers had similar students to compare with."))
  }
  # The check outside the matching (ACT, which the course cannot have
  # changed): where the two groups differed on it the card shows each
  # group's score and colours nothing, since part of the gap is the students.
  alike <- course_similar_students_alike(similar)
  differed <- alike$status %in% c("somewhat_apart", "apart")
  groups <- c("Took it", "Similar students")
  act <- sprintf("%.1f", c(alike$taker, alike$similar))
  with_score <- paste0("the ", fmt_count(alike$n), if (alike$n == 1L) " taker" else " takers", " with a score on file")
  .glance_row(
    "non_takers", "ready",
    measure = "Came back the next semester",
    bars = tibble::tibble(label = groups, share = c(r$taker, r$similar) / 100,
                          text = c(paste0(.glance_pct(r$taker), " of ", fmt_count(r$n)), .glance_pct(r$similar)),
                          reference = c(FALSE, TRUE)),
    verdict = c(better = "Better than similar students", worse = "Worse than similar students",
                same = "About the same as similar students", unclear = "Too few to judge")[[r$verdict]],
    tone = if (differed) NA_character_ else c(better = "better", worse = "worse", same = NA, unclear = NA)[[r$verdict]],
    before = if (differed) {
      .glance_before(groups, "ACT score", act[[1]], act[[2]],
                     note = paste0("Among ", with_score, "; the matching does not use ACT."))
    } else if (alike$status == "alike") {
      .glance_before(groups, note = paste0("Looked alike beforehand on ACT score (", act[[1]], " against ", act[[2]],
                                           "), among ", with_score, "."))
    }
  )
}

.glance_next_courses <- function(later) {
  heads <- later_course_headline(later)
  if (length(heads) == 0L) return(.glance_row("next_courses", "none", "No student could have taken the later course yet."))
  main <- heads[[which.max(vapply(heads, function(h) as.numeric(h$n_eligible), numeric(1)))]]
  y <- later$course_y_label
  if (is.na(main$pct_took_y)) {
    return(.glance_row("next_courses", "none",
                       paste0("Fewer than ", later$min_n, " students on ", main$campus, " could have taken ", y, "."),
                       scope = main$campus))
  }
  window <- paste0(later$window_terms, " regular term", if (later$window_terms == 1L) "" else "s")
  graded <- !is.na(main$pct_pass)
  .glance_row(
    "next_courses", "ready",
    measure = paste0(y, " within ", window),
    bars = .glance_bars(c("Took it", "Passed it"),
                        c(main$pct_took_y, main$pct_pass %||% NA_real_),
                        c(main$n_took_y, main$n_pass), c(main$n_eligible, main$n_graded),
                        reference = c(TRUE, FALSE),
                        of_what = c("who could have", "with a grade"))[if (graded) 1:2 else 1L, ],
    verdict = if (graded) NA_character_ else paste0("Too few have a grade in ", y, " yet"),
    scope = main$campus
  )
}

.glance_prepared <- function(sequence, max_differences) {
  rates <- course_sequence_rates(sequence)
  x <- sequence$course_x
  y <- paste(sequence$course_y, collapse = " or ")
  gap <- rates$pct[[1]] - rates$pct[[2]]
  groups <- course_sequence_group_labels(sequence)
  differed <- course_sequence_differences(sequence)
  things <- paste0(differed$measured, if (differed$measured == 1L) " thing" else " things", " measured beforehand")
  shown <- utils::head(differed$rows, max_differences)
  # The cone reads each group as it entered the course it is compared from
  # (its covariate terms), so the card says which course that is for each.
  read_at <- paste0(" Read entering ", x, " for those who passed it first, and entering ",
                    course_sequence_control_entry(sequence), " for the rest.")
  .glance_row(
    "prepared", "ready",
    measure = paste0("DFW rate in ", y),
    bars = .glance_bars(groups, rates$pct, rates$dfw, rates$total),
    verdict = if (abs(gap) < 0.05) "No gap in DFW" else sprintf("%+.1f points DFW", gap),
    tone = if (abs(gap) < 0.05) NA_character_ else if (gap < 0) "better" else "worse",
    before = if (differed$measured == 0L) {
      .glance_before(groups, note = "Nothing measured beforehand could be compared.")
    } else if (nrow(shown) == 0L) {
      .glance_before(groups, note = paste0("Not far apart on the ", things, ".", read_at))
    } else {
      .glance_before(
        groups, shown$label, shown$treatment, shown$control,
        note = paste0(nrow(differed$rows), " of the ", things, " differed",
                      if (nrow(differed$rows) > nrow(shown)) {
                        if (nrow(shown) == 1L) "; the largest is shown" else paste0("; the ", nrow(shown), " largest are shown")
                      }, ".", read_at))
    }
  )
}

#' The five steps of At a Glance
#'
#' @param dfw_by_term `get_course_outcome_rates()` by campus and term, or NULL.
#' @param persistence `get_course_persistence()` output, or NULL.
#' @param similar `build_course_similar_students()` output, or NULL.
#' @param similar_available FALSE when the institution has no admissions
#'   records, so Against Non-Takers can never read similar students.
#' @param later `build_later_course()` output, or NULL.
#' @param sequence `get_course_sequence_effect()` output, or NULL.
#' @param max_differences The most differences a step lists, the largest
#'   first.
#' @return A list of five rows in story order, each a list: `step`, `title`,
#'   `status` ("ready", "pending" or "none"), `note` (what a pending or none
#'   step says; NA when ready), `measure` (what a ready step's bars measure),
#'   `bars` (a tibble for cedar_compare_bars(), or NULL), `verdict`, `tone`
#'   ("better", "worse" or NA), `scope` (the campus read, or NA) and `before`
#'   (NULL, or what the two compared groups differed on beforehand: `groups`,
#'   the bars' two labels; `rows`, one characteristic a row with `measure`,
#'   `first` and `second`; and `note`. No row means nothing to list, and the
#'   note says which: alike, or nothing measured).
downstream_glance <- function(dfw_by_term = NULL, persistence = NULL, similar = NULL,
                              similar_available = TRUE, later = NULL, sequence = NULL,
                              max_differences = DOWNSTREAM_GLANCE_MAX_DIFFERENCES) {
  pending <- function(step, what) .glance_row(step, "pending", paste0(what, "…"))
  list(
    if (is.null(dfw_by_term)) pending("in_course", "Reading the course's grades")
    else .glance_in_course(dfw_by_term),
    if (is.null(persistence)) pending("coming_back", "Following its students to the next semester")
    else .glance_coming_back(persistence),
    if (!isTRUE(similar_available)) .glance_row("non_takers", "none", "Needs admissions records, which this installation does not have.")
    else if (is.null(similar)) pending("non_takers", "Matching its students with similar students")
    else .glance_non_takers(similar),
    if (is.null(later)) pending("next_courses", "Following its students into the later course")
    else .glance_next_courses(later),
    if (is.null(sequence)) pending("prepared", "Comparing the later course's students")
    else .glance_prepared(sequence, max_differences)
  )
}
