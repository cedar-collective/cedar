# return-after-drops-view.R — Retention > After Dropping a Class: what the page shows
#
# Display adapters over get_return_after_drops() (cones/return-after-drops.R):
# each later class's two lines (took one, did not), the card beside them (the
# gap among students alike, in the latest term), the tables behind the chart,
# the matching step by step, the words of "How this is counted", and a text
# preview of the whole result. Nothing here counts: every number is the
# cone's, rounded once, here.
#
# Exported functions:
#   prepare_return_after_drops_plot_data(result, kind, option)
#   return_after_drops_range(result, option)
#   return_after_drops_takeaway(result, kind, option)
#   return_after_drops_term_table(result, kind, option)
#   return_after_drops_count_table(result, kind, option)
#   return_after_drops_steps(result, kind, option)
#   return_after_drops_method_notes(result)
#   return_after_drops_question(option)
#   return_after_drops_none_words(result)   (a scope with no student)
#   format_return_after_drops(result)
#   RETURN_AFTER_DROP_LINES, RETURN_AFTER_DROP_HEADINGS, RETURN_AFTER_DROP_KIND_CHOICES

#' The two lines of each chart, in drawing order.
RETURN_AFTER_DROP_LINES <- c(took = "Took one", like = "Students like them who did not")
#' Each later class's heading on the page.
RETURN_AFTER_DROP_HEADINGS <- c(second_half = "A Second-Half Class", intersession = "An Intersession Class",
                                summer = "Summer Classes")
#' The section's switch: which students it reads.
RETURN_AFTER_DROP_KIND_CHOICES <- c("Dropped a class early" = "early", "Withdrew from a class late" = "late")
# Each step of matching, as the table names it.
RETURN_AFTER_DROP_STEP_LABELS <- c(
  as_is = "As they are",
  term = "The same term, and as many classes dropped",
  standing = "Also the same standing as the term began",
  gpa = "Also the same GPA coming in",
  credits = "Also as many credits still taken in full-term classes")
# What the steps table reports for each measure.
RETURN_AFTER_DROP_MEASURE_LABELS <- c(gpa_entering = "GPA coming in", first_term = ARRIVAL_NEW_STUDENTS,
                                      credits_kept = "Full-term credits kept")

#' What the section says for a scope with no student
#'
#' @param result get_return_after_drops()'s `return_after_drops_none`.
#' @return One sentence.
return_after_drops_none_words <- function(result) {
  if (!inherits(result, "return_after_drops_none")) {
    stop("[return-after-drops-view.R] return_after_drops_none_words() words a scope with no student.", call. = FALSE)
  }
  paste0("No student in these choices was enrolled in a ", result$meta$term_type,
         " term, so there is nothing to read here.")
}

.rad_check <- function(result, kind = NULL, option = NULL) {
  if (!inherits(result, "return_after_drops")) {
    stop("[return-after-drops-view.R] result must come from get_return_after_drops().", call. = FALSE)
  }
  if (!is.null(kind) && (length(kind) != 1L || !kind %in% names(RETURN_AFTER_DROP_KINDS))) {
    stop("[return-after-drops-view.R] kind must be one of ", paste(names(RETURN_AFTER_DROP_KINDS), collapse = ", "),
         ".", call. = FALSE)
  }
  if (!is.null(option) && (length(option) != 1L || !option %in% result$meta$options)) {
    stop("[return-after-drops-view.R] option must be one of this term type's: ",
         paste(result$meta$options, collapse = ", "), ".", call. = FALSE)
  }
  result
}

.rad_pct <- function(x) ifelse(is.na(x), "\u2014", sprintf("%.1f%%", x))

# The two groups' rates in one term-by-term table, a row a term (and count).
.rad_wide <- function(rates, by) {
  took <- rates[rates$took, , drop = FALSE]
  not <- rates[!rates$took, , drop = FALSE]
  keys <- unique(rbind(took[by], not[by]))
  at_t <- match(do.call(paste, keys), do.call(paste, took[by]))
  at_n <- match(do.call(paste, keys), do.call(paste, not[by]))
  tibble::as_tibble(keys) %>%
    dplyr::mutate(took_n = dplyr::coalesce(took$n_observable[at_t], 0L), took_pct = took$return_pct[at_t],
                  took_back = dplyr::coalesce(took$n_returned[at_t], 0L),
                  did_not_n = dplyr::coalesce(not$n_observable[at_n], 0L), did_not_pct = not$return_pct[at_n],
                  did_not_back = dplyr::coalesce(not$n_returned[at_n], 0L))
}

# ── Plot preparation ─────────────────────────────────────────────────────────

#' One later class's two lines, for plot_rate_lines()
#'
#' The comparison the card states, term by term: the students who took one
#' and have students alike (the cells kept at the closest match), and the
#' rate expected of them from students like them who did not. A term whose
#' gap is not drawn (too few students alike, or no status dates for a
#' second-half line) keeps its place on the axis and breaks both lines. The
#' plain rates of everyone are in the table behind the chart.
#'
#' @param result get_return_after_drops() output.
#' @param kind "early" or "late".
#' @param option One of `result$meta$options`.
#' @return plot_rate_lines()'s rows (features/dfw-dashboard-view.R): `line`
#'   (RETURN_AFTER_DROP_LINES), `term`, `term_label`, `pct` (NA where the
#'   term is not drawn), `n` (the students the rate rests on), `everyone`
#'   (FALSE: neither line is the one the other is set against) and `hover`.
prepare_return_after_drops_plot_data <- function(result, kind, option) {
  .rad_check(result, kind, option)
  g <- result$gaps[result$gaps$kind == kind & result$gaps$option == option & result$gaps$in_trend %in% TRUE, ,
                   drop = FALSE]
  lines <- unname(RETURN_AFTER_DROP_LINES)
  if (nrow(g) == 0L) {
    return(tibble::tibble(line = factor(character(), levels = lines), term = integer(), term_label = factor(),
                          pct = numeric(), n = integer(), everyone = logical(), hover = character()))
  }
  every <- sort(unique(result$rates$term))
  # The chart's own first and last drawn terms, not an edge (the cone bounds the terms read).
  terms <- every[every >= min(g$term) & every <= max(g$term)]  # MAX-TERM-OK: the span this chart draws
  at <- match(terms, g$term)
  when <- vapply(terms, fmt_term, character(1))
  took <- tibble::tibble(line = lines[[1]], term = as.integer(terms), pct = g$actual_pct[at], n = g$n_covered[at],
                         hover = paste0(lines[[1]], ", ", when, "<br>", sprintf("%.1f%%", pct), " came back, of the ",
                                        fmt_count(n), " with students like them"))
  like <- tibble::tibble(line = lines[[2]], term = as.integer(terms), pct = g$expected_pct[at], n = g$n_reference[at],
                         hover = paste0(lines[[2]], ", ", when, "<br>", sprintf("%.1f%%", pct), " came back, from ",
                                        fmt_count(n), " who did not take one, weighted to the mix of those who did"))
  dplyr::bind_rows(took, like) %>%
    dplyr::mutate(line = factor(line, levels = lines), everyone = FALSE,
                  hover = dplyr::if_else(is.na(pct), NA_character_, hover)) %>%
    dplyr::mutate(term_label = term_axis_factor(term), .after = term) %>%
    dplyr::arrange(line, term)
}

#' The y axis of one later class's chart, the same for both kinds of drop
#'
#' The switch between early drops and late withdrawals moves the lines,
#' never the scale (shared_axis_range()).
#'
#' @param result get_return_after_drops() output.
#' @param option One of `result$meta$options`.
#' @return c(low, high), in percent. Stops when neither kind has a term drawn.
return_after_drops_range <- function(result, option) {
  .rad_check(result, option = option)
  g <- result$gaps[result$gaps$option == option & result$gaps$in_trend %in% TRUE, , drop = FALSE]
  shared_axis_range(c(g$actual_pct, g$expected_pct), low = NULL, limits = c(0, 100))
}

#' The figure beside one later class's chart: the gap among students alike
#'
#' In the latest term with a gap drawn: the students who took one, matched,
#' against students like them who did not, at the closest match (the last
#' step that keeps at least half of those who took one).
#'
#' @param result get_return_after_drops() output.
#' @param kind,option As prepare_return_after_drops_plot_data().
#' @return gap_takeaway()'s list (features/dfw-dashboard-view.R), its two
#'   parts keyed to the two lines' colours; NULL when no term has a gap.
return_after_drops_takeaway <- function(result, kind, option) {
  .rad_check(result, kind, option)
  g <- result$gaps[result$gaps$kind == kind & result$gaps$option == option & result$gaps$in_trend %in% TRUE, ,
                   drop = FALSE]
  if (nrow(g) == 0L) return(NULL)
  g <- g[which.max(g$term), , drop = FALSE]
  # Its chance is two of the gap's own standard errors (standardized_gap_by()):
  # each rate's error among students alike, not two separate groups' counts.
  found <- gap_takeaway(g$term, g$gap, c(g$actual_pct, g$expected_pct),
                        unname(RETURN_AFTER_DROP_LINES), c(1L, 2L),
                        counted = "came back",
                        chance = tibble::tibble(chance = 2 * g$se, beyond = abs(g$gap) > 2 * g$se))
  # Who came back, named: the students who took one (the first rate under the
  # card), against students like them who did not.
  often <- sub("^.* ((more|less|as) often)$", "\\1", found$reading)
  found$reading <- paste0("Those who took one came back ", often, if (often == "as often") " as" else " than",
                          " students like them who did not")
  found
}

# ── Tables ───────────────────────────────────────────────────────────────────

#' The terms behind one later class's chart, newest first
#'
#' @param result get_return_after_drops() output.
#' @param kind,option As prepare_return_after_drops_plot_data().
#' @return One row a term: first what the chart draws, among students
#'   alike: `matched_pct`, `like_pct`, `like_gap` (points; NA where the
#'   term's gap is not drawn) and `like_chance`, `like_beyond` (two of its
#'   standard errors, and whether the gap is larger); then everyone as they
#'   are: `took_n`, `took_pct`, `did_not_n`, `did_not_pct` (students whose
#'   return is read, and the share back), `gap` (the two rates' difference,
#'   points) and `chance`, `beyond` (rate_gap_chance(), from the counts).
return_after_drops_term_table <- function(result, kind, option) {
  .rad_check(result, kind, option)
  r <- result$rates[result$rates$kind == kind & result$rates$option == option, , drop = FALSE]
  w <- .rad_wide(r, "term")
  g <- result$gaps[result$gaps$kind == kind & result$gaps$option == option & result$gaps$in_trend %in% TRUE, ,
                   drop = FALSE]
  at <- match(w$term, g$term)
  read <- rate_gap_chance(w$took_pct / 100 * w$took_n, w$took_n, w$did_not_pct / 100 * w$did_not_n, w$did_not_n)
  w %>%
    dplyr::transmute(term, matched_pct = g$actual_pct[at], like_pct = g$expected_pct[at], like_gap = g$gap[at],
                     like_chance = 2 * g$se[at], like_beyond = abs(like_gap) > like_chance,
                     took_n, took_pct, did_not_n, did_not_pct, gap = read$gap, chance = read$chance,
                     beyond = read$beyond) %>%
    dplyr::arrange(dplyr::desc(term))
}

#' The same terms, by how many classes each student dropped
#'
#' @param result get_return_after_drops() output.
#' @param kind,option As prepare_return_after_drops_plot_data().
#' @return One row a term and count: `term`, `dropped` ("One class", "Two
#'   classes"), `took_n`, `took_pct`, `did_not_n`, `did_not_pct`.
return_after_drops_count_table <- function(result, kind, option) {
  .rad_check(result, kind, option)
  r <- result$rates_by_count[result$rates_by_count$kind == kind & result$rates_by_count$option == option, ,
                             drop = FALSE]
  .rad_wide(r, c("term", "n_dropped")) %>%
    dplyr::transmute(term, dropped = ifelse(n_dropped == "1", "One class", "Two classes"), took_n, took_pct,
                     did_not_n, did_not_pct) %>%
    dplyr::arrange(dplyr::desc(term), dropped)
}

#' Each step of matching, for one later class
#'
#' @param result get_return_after_drops() output.
#' @param kind,option As prepare_return_after_drops_plot_data().
#' @return One row a step: `step`, `label` (with "(closest)" on the
#'   closest), `kept` ("1,075 of 2,023"), `matched_pct`, `like_pct`, `gap`
#'   (signed text), and each measure as text for those who took one and the
#'   students like them ("2.95 / 2.91").
return_after_drops_steps <- function(result, kind, option) {
  .rad_check(result, kind, option)
  l <- result$ladder[result$ladder$kind == kind & result$ladder$option == option, , drop = FALSE]
  b <- result$balance[result$balance$kind == kind & result$balance$option == option, , drop = FALSE]
  value <- function(measure) {
    m <- b[b$measure == measure, , drop = FALSE]
    m <- m[match(l$step, m$step), , drop = FALSE]
    shown <- function(v) {
      if (RETURN_AFTER_DROP_MEASURES[[measure]] == "share") return(.rad_pct(100 * v))
      digits <- if (measure == "credits_kept") "%.1f" else "%.2f"
      ifelse(is.na(v), "\u2014", sprintf(digits, v))
    }
    paste(shown(m$focal_value), "/", shown(m$reference_value))
  }
  tibble::tibble(step = l$step, label = paste0(unname(RETURN_AFTER_DROP_STEP_LABELS[l$step]),
                                               ifelse(l$closest, " (closest)", "")),
                 kept = paste(fmt_count(l$n_covered), "of", fmt_count(l$n_focal)),
                 matched_pct = l$actual_pct, like_pct = l$expected_pct, gap = fmt_points(l$gap, unit = FALSE),
                 gpa_entering = value("gpa_entering"), first_term = value("first_term"),
                 credits_kept = value("credits_kept"))
}

# ── Words ────────────────────────────────────────────────────────────────────

#' The sentence under each later class's heading
#'
#' @param option One of the names of RETURN_AFTER_DROP_HEADINGS.
return_after_drops_question <- function(option) {
  switch(option,
    second_half = "Did students who signed up for a second-half class after the drop come back the next term more often than students like them who did not?",
    intersession = "Did students who took an intersession class after the fall come back in the spring more often than students like them who did not?",
    summer = "Did students who took summer classes after the spring come back in the fall more often than students like them who did not?",
    stop("[return-after-drops-view.R] no question for ", option, call. = FALSE))
}

.rad_and <- function(x) {
  if (length(x) <= 1L) return(paste(x, collapse = ""))
  paste(paste(x[-length(x)], collapse = ", "), "and", x[[length(x)]])
}

#' The words of "How this is counted"
#'
#' @param result get_return_after_drops() output.
#' @return A named list of character vectors for cedar_method_notes():
#'   `start`, `count`, `compare`, `left_out`, `caution`, `current`,
#'   `statistics`.
return_after_drops_method_notes <- function(result) {
  .rad_check(result)
  m <- result$meta
  o <- result$left_out
  type <- m$term_type
  level <- if (length(m$student_level) == 1L) tolower(unname(CEDAR_STUDENT_LEVEL_LABELS[m$student_level])) else NULL
  counts <- c(
    second_half = "A second-half class counts when the student signed up for it on or after the day of their first drop of that kind, and was still in it at the end of the term.",
    intersession = "An intersession class counts when the student took one that fall and was still in it at the end.",
    summer = "Summer classes count when the student took any class here the summer after the spring.")
  list(
    start = paste0(
      "We start with the ", if (!is.null(level)) paste0(level, " "), "students at the chosen home campuses who were ",
      "enrolled in a ", type, " term, leaving out the students of the accelerated online programs, whose program ",
      "decides what kind of class they take. Of them we keep the students who dropped one or two full-term classes ",
      "that term and still had at least one class. A class dropped early (in the first weeks, with no grade) and a ",
      "class withdrawn from late (with a W) are read apart; a student who did one of each is read in both."),
    count = c(unname(counts[m$options]),
              "For each group we work out the share who were enrolled the next fall or spring, at UNM on any campus."),
    compare = c(
      paste0("Students who take another class differ from those who do not. We match them step by step: the same ",
             "term and as many classes dropped, then the same standing as the term began, then the same GPA coming ",
             "in, then as many credits still taken in full-term classes. A group of students who did not take one ",
             "needs at least ", m$min_band_n, " in a step to be used."),
      paste0("The chart and the card read the last step that keeps at least half of those who took one; the steps ",
             "table shows every step and what each one keeps."),
      cedar_plus_minus_note()),
    left_out = c(
      paste0("We leave out ", fmt_count(o$n_majors), " student-terms in the accelerated online programs, ",
             fmt_count(o$n_too_many), " in which the student dropped more than two full-term classes, and ",
             fmt_count(o$n_none_kept), " with no class left after the drops."),
      "A student awarded a degree that term, or before the next fall or spring, finished rather than left and is not counted.",
      paste0("A term is drawn when at least ", fmt_count(m$min_term_n), " of the students who took one have students ",
             "like them; the table behind the chart gives everyone's rate for a group of ", fmt_count(m$min_n), " or more.")),
    caution = c(
      "Students who sign up for another class have usually already decided to stay. Matching on what we know does not remove that, so the gap says how differently the two groups came back, not that the class brought anyone back.",
      if ("second_half" %in% m$options) "The class list keeps only the date of each class's latest change, so a second-half class counts as after the drop by the day it was last changed."),
    current = c(
      if ("second_half" %in% m$options && length(o$undated_terms) > 0L)
        paste0("The second-half chart leaves out ", .rad_and(vapply(o$undated_terms, fmt_term, character(1))),
               ": their class lists do not carry the dates of each change."),
      paste0("A term appears once its next fall or spring is settled. Enrollment is settled through ", fmt_term(m$edge),
             ".")),
    statistics = "retention#after-a-drop")
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The whole result as text, for a console
#'
#' @param result get_return_after_drops() output.
#' @return Character lines.
format_return_after_drops <- function(result) {
  .rad_check(result)
  m <- result$meta
  o <- result$left_out
  lines <- c(paste0("After dropping a class, ", m$term_type, " terms to ", fmt_term(m$edge)),
             paste0("  left out: ", o$n_majors, " in programs left out, ", o$n_too_many, " dropped more than two, ",
                    o$n_none_kept, " kept no class; undated (no second-half line): ",
                    if (length(o$undated_terms)) paste(o$undated_terms, collapse = ", ") else "none"))
  for (option in m$options) for (kind in names(RETURN_AFTER_DROP_KINDS)) {
    if (!any(result$rates$kind == kind & result$rates$option == option)) next
    t <- return_after_drops_term_table(result, kind, option)
    lines <- c(lines, "", paste0(RETURN_AFTER_DROP_HEADINGS[[option]], " — ", RETURN_AFTER_DROP_KINDS[[kind]]),
               sprintf("  %-8s took %6s back %6s  did not %6s back %6s  gap %6s  alike %6s vs %6s gap %6s",
                       t$term, fmt_count(t$took_n), .rad_pct(t$took_pct), fmt_count(t$did_not_n), .rad_pct(t$did_not_pct),
                       fmt_points(t$gap, unit = FALSE), .rad_pct(t$matched_pct), .rad_pct(t$like_pct),
                       fmt_points(t$like_gap, unit = FALSE)))
    s <- return_after_drops_steps(result, kind, option)
    closest <- endsWith(s$label, " (closest)")
    lines <- c(lines, sprintf("  step %-56s kept %-12s gap %6s%s", sub(" \\(closest\\)$", "", s$label), s$kept, s$gap,
                              ifelse(closest, "  closest", "")))
  }
  lines
}
