# Course Dynamics > Downstream > At a Glance: what becomes of a course's
# students in the terms after it, in four steps, one card each, read off the
# results the other views already computed. No step is recomputed here: each
# reads one payload.
#
#   coming_back   came back 1, 2 and 3 semesters on, passed against did not
#                 pass (get_course_persistence(), Coming Back's chart)
#   non_takers    enrolled 1, 2 and 3 semesters on, against similar students
#                 who did not take it (build_course_similar_students(),
#                 Against Non-Takers)
#   next_courses  the later courses the most students took, each: took it,
#                 and passed it (build_later_course() for each, Next Courses)
#   prepared      DFW in the later course, passed this one first against not
#                 (get_course_sequence_effect(), Prepared for It)
#
# A step whose payload has not arrived yet is "pending"; one that cannot be
# read for this course says why ("none"). Each ready step names the one
# campus it reads, the one with the most students, so its numbers are one
# campus's and never a blend (AGENTS.md, Campus).
#
# A ready step is a figure and no sentence: what its bars measure, then one
# panel per comparison (a semester on, or a later course), each its bars
# under a heading with a verdict the bars do not show (the gap); and, where
# the step compares two groups, what was measured about them beforehand and
# differed, each group's value beside the other's. A card never calls a
# comparison unfair: it shows the difference and leaves the reading to the
# reader.
#
# Under the cards, By Classification sets the course's students side by side
# by where each stood when the term began: how many of the course's students
# each group is, how often its passers came back the next semester beside
# those who did not pass, and how often its takers came back against similar
# students of the same group who did not take the course. It reads Coming
# Back > Group by Group's rows (course_persistence_by_group()) on the campus
# the Coming Back step reads, and Against Non-Takers' comparison run once a
# group (course_similar_students_by_group()), and counts nothing itself.
#
# Exported: downstream_glance(), downstream_glance_campus(),
#           downstream_glance_by_classification(), DOWNSTREAM_GLANCE_STEPS,
#           DOWNSTREAM_GLANCE_LATER_COURSES.

DOWNSTREAM_GLANCE_STEPS <- c(
  coming_back = "Coming Back", non_takers = "Against Non-Takers",
  next_courses = "Next Courses", prepared = "Did Passing It First Help?"
)

# The most differences a card lists by default; its note says how many there
# were.
DOWNSTREAM_GLANCE_MAX_DIFFERENCES <- 3L

# How many later courses the Next Courses step shows: those the most students
# took (downstream_most_taken_courses()).
DOWNSTREAM_GLANCE_LATER_COURSES <- 3L

.glance_pct <- function(x) sprintf("%.1f%%", x)

.glance_row <- function(step, status, note = NA_character_, measure = NA_character_, panels = list(),
                        scope = NA_character_, before = NULL) {
  list(step = step, title = DOWNSTREAM_GLANCE_STEPS[[step]], status = status, note = note,
       measure = measure, panels = panels, scope = scope, before = before)
}

# One comparison on a card: its heading (NA for a card with one), its bars (a
# tibble for cedar_compare_bars(), or NULL when there is nothing to draw), the
# verdict the bars do not show and its tone ("better", "worse" or NA).
# A panel that reads a gap gives it with its ± after it (`gap`,
# .glance_gap_line()), NA when it reads none.
.glance_panel <- function(heading = NA_character_, bars = NULL, verdict = NA_character_, tone = NA_character_,
                          gap = NA_character_) {
  list(heading = heading, bars = bars, verdict = verdict, tone = tone, gap = gap)
}

# A gap with its ± after it, as the line under a panel's bars ("Gap: +5.2 ±
# 3.1 points"); NA where chance was not read.
.glance_gap_line <- function(gap, chance) {
  ifelse(is.na(chance), NA_character_, paste("Gap:", fmt_points(gap, chance = chance)))
}

# The same for two counted rates, the first less the second.
.glance_gap_of <- function(k1, n1, k2, n2) {
  r <- rate_gap_chance(k1, n1, k2, n2)
  .glance_gap_line(r$gap, r$chance)
}

.glance_semesters_on <- function(k) {
  ifelse(k == 1L, "The next semester", paste(k, "semesters later"))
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

#' The campus At a Glance reads a course's return on
#'
#' The one with the most students who passed or did not pass at the first
#' semester on the table holds (an early drop is neither). The Coming Back
#' step and By Classification both read it, so they are one campus's numbers.
#'
#' @param persistence get_course_persistence() rows.
#' @return The campus code, or NA when no student passed or did not pass.
downstream_glance_campus <- function(persistence) {
  .glance_need(persistence, c("campus", "outcome", "semesters_later", "n_students"), "the persistence table")
  rows <- persistence[persistence$outcome != "early drop", , drop = FALSE]
  if (nrow(rows) == 0L) return(NA_character_)
  rows %>%
    dplyr::filter(semesters_later == min(semesters_later)) %>%
    dplyr::count(campus, wt = n_students, sort = TRUE) %>%
    dplyr::pull(campus) %>%
    dplyr::first()
}

# Return, students who passed against those who did not (a failing grade or a
# late withdrawal; an early drop is neither), at each semester on the table
# holds. The campus is the one with the most students the next semester
# (downstream_glance_campus()), and every panel reads it.
.glance_coming_back <- function(persistence) {
  .glance_need(persistence, c("campus", "outcome", "semesters_later", "n_students", "n_returned"),
               "the persistence table")
  rows <- persistence %>%
    dplyr::filter(outcome != "early drop") %>%
    dplyr::mutate(passed = outcome == "pass") %>%
    dplyr::group_by(campus, semesters_later, passed) %>%
    dplyr::summarize(n = sum(n_students), back = sum(n_returned), .groups = "drop")
  if (nrow(rows) == 0L) return(.glance_row("coming_back", "none", "Too few graded students to read who came back."))
  first_k <- min(rows$semesters_later)
  main <- downstream_glance_campus(persistence)
  panel <- function(k) {
    p <- rows %>% dplyr::filter(campus == main, semesters_later == .env$k, passed)
    f <- rows %>% dplyr::filter(campus == main, semesters_later == .env$k, !passed)
    if (nrow(p) == 0L || nrow(f) == 0L) {
      return(.glance_panel(.glance_semesters_on(k), verdict = "Too few students to compare yet"))
    }
    .glance_panel(
      .glance_semesters_on(k),
      bars = .glance_bars(c("Passed", "Did not pass"), 100 * c(p$back / p$n, f$back / f$n), c(p$back, f$back), c(p$n, f$n)),
      verdict = sprintf("%+.1f points for passing", 100 * (p$back / p$n - f$back / f$n)),
      gap = .glance_gap_of(p$back, p$n, f$back, f$n)
    )
  }
  first <- panel(first_k)
  if (is.null(first$bars)) {
    return(.glance_row("coming_back", "none",
                       paste0("Students on ", main, " either all passed or none did, so the two cannot be compared."),
                       scope = main))
  }
  later <- setdiff(COURSE_PERSISTENCE_SEMESTERS, first_k)
  .glance_row(
    "coming_back", "ready",
    measure = "Came back, or had graduated",
    panels = c(list(first), lapply(later, panel)),
    scope = main
  )
}

# Whom an Against Non-Takers run covers, for its card: the classifications,
# the home campuses and the terms it was run on (ISSUES M94). The other cards
# cover every student of the course on one campus; this one covers the
# students its page's Settings name.
.glance_similar_scope <- function(meta) {
  paste(c(paste(meta$classification, collapse = "; "), .glance_similar_where_when(meta)), collapse = " \u00b7 ")
}

# The home campuses and the terms of an Against Non-Takers run, whichever
# classifications it reads.
.glance_similar_where_when <- function(meta) {
  terms <- as.integer(meta$term)
  types <- unique(get_term_type(terms))
  when <- if (length(terms) == 0L) "every term"
          else if (length(terms) == 1L) fmt_term(terms)
          else if (length(types) == 1L) paste(length(terms), tools::toTitleCase(types), "terms")
          else paste(length(terms), "terms")
  where <- if (length(meta$campus) == 0L) "every home campus"
           else paste("home campus", paste(meta$campus, collapse = ", "))
  paste(where, when, sep = " \u00b7 ")
}

# A verdict against similar students in a card's words and a table cell's,
# with the tone a card or a cell gives it (course_similar_students_findings()).
.GLANCE_SIMILAR_VERDICTS <- tibble::tibble(
  verdict = c("better", "worse", "same", "unclear"),
  card = c("Better than similar students", "Worse than similar students",
           "About the same as similar students", "Too few to judge"),
  cell = c("Better", "Worse", "About the same", "Too few to judge"),
  tone = c("better", "worse", NA, NA))
.glance_similar_verdict <- function(verdict, part) {
  .GLANCE_SIMILAR_VERDICTS[[part]][match(verdict, .GLANCE_SIMILAR_VERDICTS$verdict)]
}

# Enrollment 1, 2 and 3 semesters on, the takers against similar students who
# did not take it. The step names the students its run covers: one or more
# classifications, by home campus, in the terms chosen on its page.
.glance_non_takers <- function(similar) {
  findings <- course_similar_students_findings(similar)
  returns <- findings[!is.na(findings$semesters_later), , drop = FALSE]
  if (!1L %in% returns$semesters_later) {
    return(.glance_row("non_takers", "none", "Too few takers had similar students to compare with."))
  }
  # The check outside the matching (ACT, which only some students have on
  # file): where the two groups differed on it the card lists each group's
  # score, and draws no conclusion from it.
  alike <- course_similar_students_alike(similar)
  differed <- alike$status %in% c("somewhat_apart", "apart")
  groups <- c("Took it", "Similar students")
  act <- sprintf("%.1f", c(alike$taker, alike$similar))
  with_score <- paste0("the ", fmt_count(alike$n), if (alike$n == 1L) " taker" else " takers", " with a score on file")
  panel <- function(k) {
    r <- returns[returns$semesters_later == k, , drop = FALSE]
    if (nrow(r) == 0L) return(.glance_panel(.glance_semesters_on(k), verdict = "Not yet known"))
    .glance_panel(
      .glance_semesters_on(k),
      bars = tibble::tibble(label = groups, share = c(r$taker, r$similar) / 100,
                            text = c(paste0(.glance_pct(r$taker), " of ", fmt_count(r$n)), .glance_pct(r$similar)),
                            reference = c(FALSE, TRUE)),
      verdict = .glance_similar_verdict(r$verdict, "card"),
      tone = .glance_similar_verdict(r$verdict, "tone"),
      gap = .glance_gap_line(r$gap, r$chance)
    )
  }
  .glance_row(
    "non_takers", "ready",
    measure = "Came back (a graduate who left does not count)",
    panels = lapply(c(1L, SIMILAR_LATER_RETURNS), panel),
    scope = .glance_similar_scope(similar$meta),
    before = if (differed) {
      .glance_before(groups, "ACT score", act[[1]], act[[2]],
                     note = paste0("Among ", with_score, "; the matching does not use ACT."))
    } else if (alike$status == "alike") {
      .glance_before(groups, note = paste0("Looked alike beforehand on ACT score (", act[[1]], " against ", act[[2]],
                                           "), among ", with_score, "."))
    }
  )
}

# The later courses the most students took, in that order, each read on one
# campus: the one with the most students who could have taken the first.
.glance_next_courses <- function(later_courses) {
  if (length(later_courses) == 0L) {
    return(.glance_row("next_courses", "none", "No later course was taken by enough of its students to show."))
  }
  heads <- lapply(later_courses, later_course_headline)
  if (length(heads[[1]]) == 0L) {
    return(.glance_row("next_courses", "none", "No student could have taken a later course yet."))
  }
  main <- heads[[1]][[which.max(vapply(heads[[1]], function(h) as.numeric(h$n_eligible), numeric(1)))]]$campus
  window_terms <- later_courses[[1]]$window_terms
  panel <- function(later, head) {
    y <- later$course_y_label
    h <- Filter(function(x) identical(x$campus, main), head)
    if (length(h) == 0L || is.na(h[[1]]$pct_took_y)) {
      return(.glance_panel(y, verdict = paste0("Fewer than ", later$min_n, " on ", main, " could have taken it")))
    }
    h <- h[[1]]
    graded <- !is.na(h$pct_pass)
    .glance_panel(
      y,
      bars = .glance_bars(c("Took it", "Passed it"),
                          c(h$pct_took_y, h$pct_pass %||% NA_real_),
                          c(h$n_took_y, h$n_pass), c(h$n_eligible, h$n_graded),
                          reference = c(TRUE, FALSE),
                          of_what = c("who could have", "with a grade"))[if (graded) 1:2 else 1L, ],
      verdict = if (graded) NA_character_ else "Too few have a grade in it yet"
    )
  }
  n <- length(later_courses)
  .glance_row(
    "next_courses", "ready",
    measure = paste0(if (n == 1L) "The later course" else paste("The", n, "later courses"),
                     " taken by the most students, within ", window_terms, " semester",
                     if (window_terms == 1L) "" else "s"),
    panels = Map(panel, later_courses, heads),
    scope = main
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
    panels = list(.glance_panel(
      bars = .glance_bars(groups, rates$pct, rates$dfw, rates$total),
      verdict = if (abs(gap) < 0.05) "No gap in DFW" else sprintf("%+.1f points DFW", gap),
      tone = if (abs(gap) < 0.05) NA_character_ else if (gap < 0) "better" else "worse",
      gap = .glance_gap_of(rates$dfw[[1]], rates$total[[1]], rates$dfw[[2]], rates$total[[2]]))),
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

#' The four steps of At a Glance
#'
#' @param persistence `get_course_persistence()` output at
#'   COURSE_PERSISTENCE_SEMESTERS, or NULL.
#' @param similar `build_course_similar_students()` output, or NULL.
#' @param similar_available FALSE when the institution has no admissions
#'   records, so Against Non-Takers can never read similar students.
#' @param later_courses A list of `build_later_course()` outputs, one per
#'   later course, those the most students took first
#'   (downstream_most_taken_courses()); an empty list when no later course
#'   has enough students; NULL while they are being built.
#' @param sequence `get_course_sequence_effect()` output, or NULL.
#' @param max_differences The most differences a step lists, the largest
#'   first.
#' @return A list of four rows in story order, each a list: `step`, `title`,
#'   `status` ("ready", "pending" or "none"), `note` (what a pending or none
#'   step says; NA when ready), `measure` (what a ready step's bars measure),
#'   `panels` (a ready step's comparisons, each a list: `heading`, NA for a
#'   step with one; `bars`, a tibble for cedar_compare_bars(), or NULL when
#'   there is nothing to draw; `verdict` and `tone`, "better", "worse" or
#'   NA), `scope` (the campus read, or NA) and `before` (NULL, or what the
#'   two compared groups differed on beforehand: `groups`, the bars' two
#'   labels; `rows`, one characteristic a row with `measure`, `first` and
#'   `second`; and `note`. No row means nothing to list, and the note says
#'   which: alike, or nothing measured).
downstream_glance <- function(persistence = NULL, similar = NULL, similar_available = TRUE,
                              later_courses = NULL, sequence = NULL,
                              max_differences = DOWNSTREAM_GLANCE_MAX_DIFFERENCES) {
  pending <- function(step, what) .glance_row(step, "pending", paste0(what, "…"))
  list(
    if (is.null(persistence)) pending("coming_back", "Following its students into the semesters after it")
    else .glance_coming_back(persistence),
    if (!isTRUE(similar_available)) .glance_row("non_takers", "none", "Needs admissions records, which this installation does not have.")
    else if (is.null(similar)) pending("non_takers", "Matching its students with similar students")
    else .glance_non_takers(similar),
    if (is.null(later_courses)) pending("next_courses", "Following its students into the later courses")
    else .glance_next_courses(later_courses),
    if (is.null(sequence)) pending("prepared", "Comparing the later course's students")
    else .glance_prepared(sequence, max_differences)
  )
}

#' At a Glance, by classification: who takes the course, and who came back
#'
#' One row a group, on one campus: the group's students (those who passed or
#' did not pass; an early drop is in neither, as on the Coming Back step) and
#' their share of all of them, then how often its passers came back the next
#' semester beside those who did not pass. Every count and rate is
#' course_persistence_by_group()'s, so a rate is under Group by Group's guard
#' and nothing is counted twice. A group with fewer than `min_n` students is
#' no row of its own: such groups are one last row together, with their
#' students and share and no rate, so the shares still add to the whole.
#'
#' With `similar_groups`, each row also carries its group's takers against
#' similar students of the same group who did not take the course
#' (course_similar_students_by_group()). That comparison has its own students:
#' by home campus, in the terms its run names, and only those with similar
#' students to compare with, so its count is not the row's.
#'
#' @param persistence_groups get_course_persistence() rows run with
#'   `split = "classification"` and `min_n = 1`.
#' @param campus The campus to read: downstream_glance_campus() of the course's
#'   rows, so the section and the Coming Back step read one campus.
#' @param min_n Students a row needs, and a rate (default
#'   `COURSE_PERSISTENCE_GROUP_MIN_N`).
#' @param similar_groups course_similar_students_by_group() rows, or NULL (no
#'   comparison: the installation has no admissions records, or the run has
#'   not arrived).
#' @param similar_meta The `meta` of the Against Non-Takers run the comparison
#'   was made on (build_course_similar_students()): its home campuses, terms,
#'   cells and `min_n`. Required with `similar_groups`.
#' @return A list: `status` ("ready", or "none" with `note` saying why),
#'   `campus`, `n_students` (every group's students together), `min_n`,
#'   `similar` (NULL without `similar_groups`; else `scope`, the home campuses
#'   and terms in words, `matched_on`, the cells in words, and `min_n`), and
#'   `rows`, a tibble in the page's group order: `group` (its name),
#'   `n_students`, `share` (a proportion of `n_students` together),
#'   `n_passed`, `passed_back`, `passed_rate`, `n_not_passed`,
#'   `not_passed_back`, `not_passed_rate` (rates are proportions; NA under the
#'   guard, with their `_back` counts), `gap_pts`, `gap_chance` (the gap's ±:
#'   two standard errors from the two counts, rate_gap_chance()), and `combined` (TRUE on the
#'   last row when it is the smaller groups together: its name says how many,
#'   and it has students and a share only). A group whose students all
#'   dropped early is in no row. With `similar_groups`, also `similar_n` (the
#'   takers the rate is out of; where the group has no rate, its takers with
#'   similar students; NA for a group not compared), `similar_taker_rate`,
#'   `similar_rate` (proportions), `similar_gap_pts`, `similar_chance` (its ±,
#'   two of the matched gap's standard errors), `similar_verdict` (in a
#'   cell's words) and `similar_tone` (`better`, `worse` or NA).
downstream_glance_by_classification <- function(persistence_groups, campus,
                                                min_n = COURSE_PERSISTENCE_GROUP_MIN_N,
                                                similar_groups = NULL, similar_meta = NULL) {
  if (length(campus) != 1L) {
    stop("[downstream-glance.R] downstream_glance_by_classification(): campus is one campus code, or NA.",
         call. = FALSE)
  }
  if (!is.null(similar_groups)) {
    .glance_need(similar_groups, c("group", "n_covered", "return_n", "return_pct", "return_expected_pct",
                                   "return_gap", "chance", "verdict"), "the comparison by classification")
    if (is.null(similar_meta) || is.null(similar_meta$cells) || is.null(similar_meta$min_n)) {
      stop("[downstream-glance.R] downstream_glance_by_classification(): similar_meta is the meta of the ",
           "Against Non-Takers run the comparison was made on (cells, min_n, campus, term).", call. = FALSE)
    }
  }
  none <- function(note) {
    list(status = "none", note = note, campus = campus, n_students = 0L, min_n = min_n, similar = NULL, rows = NULL)
  }
  if (is.na(campus)) return(none("Too few graded students to read who came back."))
  groups <- course_persistence_by_group(persistence_groups, semesters_later = 1L, min_n = min_n) %>%
    dplyr::filter(campus == .env$campus) %>%
    dplyr::mutate(n_students = n_passed + n_not_passed, group = as.character(group)) %>%
    dplyr::filter(n_students > 0L)
  if (nrow(groups) == 0L) {
    return(none(paste0("No student on ", campus, " has a next semester that is complete in our records yet.")))
  }
  total <- sum(groups$n_students)
  shown <- groups %>%
    dplyr::filter(n_students >= min_n) %>%
    dplyr::mutate(combined = FALSE)
  smaller <- groups[groups$n_students < min_n, , drop = FALSE]
  if (nrow(smaller) > 0L) {
    shown <- dplyr::bind_rows(shown, tibble::tibble(
      group = paste(nrow(smaller), if (nrow(smaller) == 1L) "smaller group" else "smaller groups"),
      n_students = sum(smaller$n_students), combined = TRUE))
  }
  rows <- shown %>%
    dplyr::mutate(share = n_students / total,
                  gap_chance = rate_gap_chance(passed_back, n_passed, not_passed_back, n_not_passed)$chance) %>%
    dplyr::select(group, n_students, share, n_passed, passed_back, passed_rate,
                  n_not_passed, not_passed_back, not_passed_rate, gap_pts, gap_chance, combined)
  similar <- NULL
  if (!is.null(similar_groups)) {
    # By the group's name, so the smaller groups together (a row no group is
    # named as) have no comparison.
    compared <- similar_groups %>%
      dplyr::transmute(group,
                       similar_n = dplyr::coalesce(return_n, n_covered),
                       similar_taker_rate = return_pct / 100, similar_rate = return_expected_pct / 100,
                       similar_gap_pts = return_gap, similar_chance = chance,
                       similar_verdict = .glance_similar_verdict(verdict, "cell"),
                       similar_tone = .glance_similar_verdict(verdict, "tone"))
    rows <- dplyr::left_join(rows, compared, by = "group", relationship = "one-to-one")
    similar <- list(scope = .glance_similar_where_when(similar_meta),
                    matched_on = course_similar_cells_text(similar_meta$cells),
                    min_n = as.integer(similar_meta$min_n))
  }
  list(status = "ready", note = NA_character_, campus = campus, n_students = total, min_n = min_n,
       similar = similar, rows = rows)
}
