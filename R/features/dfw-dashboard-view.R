# Bird's Eye > DFW Rates: what the page draws and lists, from
# build_dfw_dashboard()'s payload (features/dfw-dashboard.R).
#
# Every count, label and series the page shows is computed here; the module
# (modules/dfw-rates.R) only lays them out. Rates stay unrounded; the plots
# and the module's columns round once, for display.
#
#   calculation   dfw_overall_finding(), dfw_concentration_parts(),
#                 dfw_change_counts(), dfw_spread_finding(),
#                 dfw_spread_direction_parts(), dfw_course_table(),
#                 dfw_swing_table(), dfw_spread_course_table(),
#                 dfw_group_table(), dfw_standing_table(),
#                 dfw_standing_trend_table()
#   plot prep     prepare_dfw_overall_plot_data(), prepare_dfw_course_bars(),
#                 prepare_dfw_slope_plot_data(), prepare_dfw_spread_course_bars(),
#                 prepare_dfw_standing_plot_data()
#   plotting      plot_dfw_overall(), plot_dfw_course_bars(), plot_dfw_slopes(),
#                 plot_dfw_spread_course_bars(), plot_dfw_standing(), plot_rate_lines()
#   any page's    plot_rate_lines() draws a line a group for every page that
#   lines         has them; rate_lines_latest() gives each line's latest term
#                 and rate_lines_takeaway() / gap_takeaway() the one figure
#                 that stands beside the chart.
#
# Depends on: dfw_trend_sentence(), dfw_spread_direction_phrase(),
#             DFW_SPREAD_DIRECTIONS, DFW_NR_NOTE_SHARE (features/dfw-dashboard.R),
#             fmt_term(), term_axis_factor(), CEDAR_PALETTE,
#             CEDAR_SEMANTIC_COLORS (trunk/utils.R),
#             fmt_count(), fmt_points() (trunk/display-format.R),
#             CLASSIFICATION_NOT_KNOWN (branches/student-terms.R)

# What the DFW grades were, in the order they stack: the counts
# summarize_attempt_outcomes() returns (D and C- drawn together).
DFW_GRADE_KIND_LABELS <- c(n_w = "Withdrew (W)", n_f = "F", n_dc = "D or C-",
                           n_other_nonpassing = "Other nonpassing")

DFW_DIRECTION_LABELS <- c(rising = "Rising", falling = "Falling", steady = "Steady",
                          too_few_terms = "Too few terms", none = "No trend")

# The directions a spread between sections can take, in the order drawn
# (get_dfw_section_spread()'s `direction`).
DFW_SPREAD_DIRECTION_CODES <- c("rising", "falling", "steady")

# Which groups the By Classification chart draws: each with this share of the
# latest term's attempts or more, and no more lines than the palette has
# colours that can be told apart (the largest first). A smaller group, and
# the group whose start is not known, are in the tables only.
DFW_STANDING_CHART_MIN_SHARE <- 0.01
DFW_STANDING_CHART_MAX_LINES <- 8L

.dfw_view_check <- function(payload) {
  if (!inherits(payload, "dfw_dashboard")) {
    stop("[dfw-dashboard-view.R] payload must come from build_dfw_dashboard().", call. = FALSE)
  }
}

.dfw_view_label <- function(course, campus) paste0(course, " (", campus, ")")

# How Where the DFW Grades Are ranks its courses: by the DFW grades a course
# holds (where a change reaches the most students) or by its DFW rate (where
# the largest share of its own students get one). Both numbers are on every
# bar either way.
DFW_COURSE_RANKS <- c("DFW grades" = "count", "DFW rate" = "rate")

# The listed courses in the order the page ranks them. The board comes most
# DFW grades first; by rate, only listed courses are ranked, so a course with
# a few attempts cannot top the list on a handful of grades.
.dfw_view_ranked <- function(payload, by) {
  if (length(by) != 1L || !by %in% DFW_COURSE_RANKS) {
    stop("[dfw-dashboard-view.R] rank the courses by one of ", paste(DFW_COURSE_RANKS, collapse = ", "),
         ", not ", paste(by, collapse = ", "), call. = FALSE)
  }
  rows <- payload$courses$courses[payload$courses$courses$listed, , drop = FALSE]
  if (by == "rate") {
    rows <- rows[order(-rows$dfw_pct, -rows$n_dfw, rows$campus, rows$subject_course), , drop = FALSE]
  }
  rows
}
.dfw_view_direction <- function(x) {
  factor(unname(DFW_DIRECTION_LABELS[dplyr::coalesce(x, "none")]), levels = unname(DFW_DIRECTION_LABELS))
}
.dfw_view_direction_colors <- function() {
  stats::setNames(unname(CEDAR_SEMANTIC_COLORS[c("negative", "positive", "reference", "other", "other")]),
                  unname(DFW_DIRECTION_LABELS))
}

# A spread's direction as the page names it: DFW_SPREAD_DIRECTIONS' words,
# opening a cell or a legend entry.
.dfw_view_spread_direction <- function(x) {
  word <- unname(DFW_SPREAD_DIRECTIONS[x])
  paste0(toupper(substr(word, 1, 1)), substring(word, 2))
}

# The courses the page lists: read in enough terms for a direction, widest
# first. A course read in fewer is one or two terms, not an average.
.dfw_view_spread_listed <- function(payload) {
  courses <- payload$sections$spread_courses
  courses[courses$direction != "too_few_terms", , drop = FALSE]
}

# Each course's rates, oldest term first, over the terms its trend reads.
.dfw_view_series <- function(terms, rows) {
  keyed <- split(terms$dfw_pct[terms$in_trend], paste(terms$campus, terms$subject_course)[terms$in_trend])
  unname(lapply(paste(rows$campus, rows$subject_course), function(k) keyed[[k]] %||% numeric()))
}

# ── Calculation ──────────────────────────────────────────────────────────────

#' The latest term's rate and the series' verdict
#'
#' What DFW Rates read, as facts for its scope bar
#'
#' Facts only: the course level the page reads, the campuses, the terms read
#' (those of the term type with graded attempts, which can be fewer than the
#' From and To terms span), the attempts and the last graded term.
#'
#' @param payload build_dfw_dashboard() output.
#' @return A named character vector, in display order.
describe_dfw_rates_scope <- function(payload) {
  .dfw_view_check(payload)
  dfw_scope_facts(payload$meta, payload$overall$terms)
}

#' The facts of a DFW series' scope, for a scope bar
#'
#' @param m A payload's `meta`: `level`, `campus`, `term_type`, `graded_edge`,
#'   and `college_name` when the courses are one college's (or several).
#' @param terms The series' terms for everyone in scope (`term`, `n_attempts`).
#' @return A named character vector, in display order.
dfw_scope_facts <- function(m, terms) {
  levels <- c(lower = "lower division", upper = "upper division", grad = "graduate")
  read_terms <- sort(terms$term)
  n <- length(read_terms)
  read <- if (n == 0L) "none" else
    paste0(fmt_term(read_terms[1]), if (n > 1L) paste0(" to ", fmt_term(read_terms[n])),
           " (", n, " ", m$term_type, " term", if (n != 1L) "s", ")")
  c(Courses = paste0(paste(unname(levels[m$level]), collapse = ", "),
                    if (length(m$college_name)) paste0(", offered by ", paste(m$college_name, collapse = " and "))),
    Campus = if (length(m$campus)) paste(m$campus, collapse = ", ") else "every campus",
    `Terms read` = read,
    Attempts = fmt_count(sum(terms$n_attempts)),
    `Grades through` = fmt_term(m$graded_edge))
}

#' @param payload build_dfw_dashboard() output.
#' @return A list: `term`, `dfw_pct`, `n_dfw`, `n_attempts` (the latest term),
#'   `direction`, `slope`, `sentence` (dfw_trend_sentence()), `nr_terms`
#'   (the terms whose NR grades are DFW_NR_NOTE_SHARE or more of their
#'   attempts: `term`, `n_nr`, `n_attempts`), and with a college
#'   `university_pct` (UNM's rate that term), `gap_pts` (the college's
#'   rate less UNM's, in points) and `chance` (rate_gap_chance() from the
#'   two rates' counts: UNM's include the college's, so it is a little wide);
#'   all three NULL for UNM's own page.
dfw_overall_finding <- function(payload) {
  .dfw_view_check(payload)
  s <- payload$overall
  terms <- s$terms[order(s$terms$term), , drop = FALSE]
  last <- terms[nrow(terms), , drop = FALSE]
  tr <- s$trend[1, , drop = FALSE]
  u <- if (is.null(payload$university)) NULL else payload$university$terms
  at <- if (is.null(u)) NULL else match(last$term, u$term)
  u_pct <- if (is.null(u)) NULL else u$dfw_pct[at]
  list(term = last$term, dfw_pct = last$dfw_pct, n_dfw = last$n_dfw, n_attempts = last$n_attempts,
       direction = tr$direction, slope = tr$slope,
       sentence = dfw_trend_sentence(tr, s$meta$min_trend_terms),
       nr_terms = terms[terms$n_nr / terms$n_attempts >= DFW_NR_NOTE_SHARE, c("term", "n_nr", "n_attempts")],
       university_pct = u_pct, gap_pts = if (is.null(u_pct)) NULL else last$dfw_pct - u_pct,
       chance = if (is.null(u_pct)) NULL else rate_gap_chance(last$n_dfw, last$n_attempts, u$n_dfw[at], u$n_attempts[at]))
}

#' The window's DFW grades split by how few courses hold them
#'
#' @param payload build_dfw_dashboard() output.
#' @return One row per part (`quarter`, `half`, `rest`): `part`, `n` (DFW
#'   grades), `n_courses`, `label`, `detail`. No rows when the window holds no
#'   DFW grade.
dfw_concentration_parts <- function(payload) {
  .dfw_view_check(payload)
  tot <- payload$courses$totals
  cc <- payload$courses$courses
  if (tot$n_dfw == 0L) return(data.frame(part = character(), n = integer(), n_courses = integer(),
                                         label = character(), detail = character()))
  q <- tot$courses_for_quarter
  h <- tot$courses_for_half
  n <- c(sum(cc$n_dfw[seq_len(q)]), sum(cc$n_dfw[seq_len(h)]) - sum(cc$n_dfw[seq_len(q)]))
  n <- c(n, tot$n_dfw - sum(n))
  k <- c(q, h - q, tot$n_courses - h)
  data.frame(
    part = c("quarter", "half", "rest"), n = as.integer(n), n_courses = as.integer(k),
    label = c(paste0("in the ", fmt_count(k[1]), " courses with the most"),
              paste0("in the next ", fmt_count(k[2])),
              paste0("in the other ", fmt_count(k[3]))),
    detail = sprintf("%.1f%% of the DFW grades", 100 * n / tot$n_dfw),
    stringsAsFactors = FALSE
  )
}

#' How many listed courses are rising, falling and swinging
#'
#' @param payload build_dfw_dashboard() output.
#' @return One row each for `rising`, `falling`, `swings`: `what`, `n`, and
#'   `n_listed` (listed courses), `n_with_trend` (of them, with a trend).
dfw_change_counts <- function(payload) {
  .dfw_view_check(payload)
  l <- payload$courses$courses[payload$courses$courses$listed, , drop = FALSE]
  data.frame(what = c("rising", "falling", "swings"),
             n = c(sum(l$direction %in% "rising"), sum(l$direction %in% "falling"), sum(l$swings)),
             n_listed = nrow(l),
             n_with_trend = sum(l$direction %in% c("rising", "falling", "steady")),
             stringsAsFactors = FALSE)
}

#' How far apart sections are, over every course and term in scope
#'
#' @param payload build_dfw_dashboard() output.
#' @return A list: `n_courses` and `n_course_terms` read (0 when no course in
#'   scope has enough sections to compare, and the rest NA), `first_term`,
#'   `last_term`, `spread_pts` (points, beyond chance), `lo_pct`, `hi_pct`
#'   (the lowest and highest section, averaged over the course-terms),
#'   `direction_phrase` (dfw_spread_direction_phrase() of the term-by-term
#'   series), and that series, oldest first: `series` (points apart, every
#'   course read that term pooled) and `series_terms` (empty when there is
#'   nothing to read).
dfw_spread_finding <- function(payload) {
  .dfw_view_check(payload)
  s <- payload$sections
  avg <- s$overall$average
  if (nrow(avg) == 0L) {
    return(list(n_courses = 0L, n_course_terms = 0L, first_term = NA_integer_, last_term = NA_integer_,
                spread_pts = NA_real_, lo_pct = NA_real_, hi_pct = NA_real_, direction_phrase = NA_character_,
                series = numeric(), series_terms = integer()))
  }
  terms <- s$overall$terms[order(s$overall$terms$term), , drop = FALSE]
  # MAX-TERM-OK: the first and last terms of the series the payload already
  # holds, stated as its range; the build bounded it at its edge.
  list(n_courses = avg$n_courses, n_course_terms = avg$n_course_terms,
       first_term = min(terms$term), last_term = max(terms$term),
       spread_pts = avg$spread_pts, lo_pct = avg$lo_pct, hi_pct = avg$hi_pct,
       direction_phrase = dfw_spread_direction_phrase(s$overall$trend),
       series = terms$spread_pts, series_terms = terms$term)
}

#' The listed courses split by where their sections are heading
#'
#' @param payload build_dfw_dashboard() output.
#' @return One row each for `rising` (spreading), `falling` (consolidating)
#'   and `steady` (no clear change): `part`, `n` (courses), `label`;
#'   attributes `n_short` (courses read in too few terms for a direction, not
#'   listed) and `min_trend_terms`.
dfw_spread_direction_parts <- function(payload) {
  .dfw_view_check(payload)
  s <- payload$sections
  out <- data.frame(part = DFW_SPREAD_DIRECTION_CODES,
                    n = vapply(DFW_SPREAD_DIRECTION_CODES, function(d) sum(s$spread_courses$direction == d), integer(1)),
                    label = unname(DFW_SPREAD_DIRECTIONS[DFW_SPREAD_DIRECTION_CODES]),
                    row.names = NULL, stringsAsFactors = FALSE)
  attr(out, "n_short") <- sum(s$spread_courses$direction == "too_few_terms")
  attr(out, "min_trend_terms") <- s$meta$min_trend_terms
  out
}

#' The listed courses, ranked by DFW grades or by DFW rate
#'
#' @param payload build_dfw_dashboard() output.
#' @param by `"count"` (most DFW grades first) or `"rate"` (highest DFW rate
#'   first): one of DFW_COURSE_RANKS.
#' @return One row per listed campus-course: `rank`, `subject_course`,
#'   `campus`, `college_name`, `n_attempts`, `n_dfw`, `dfw_pct`, `share_pct`,
#'   `cum_pct` (0-100), `direction`, `slope`, `swings`, and `series` (a list:
#'   the rates its trend reads, oldest first). By DFW grades, `rank` counts
#'   every course in scope and `cum_pct` adds the courses above; by rate,
#'   `rank` counts the listed courses and there is no `cum_pct`, since a
#'   running share means nothing in that order.
dfw_course_table <- function(payload, by = "count") {
  .dfw_view_check(payload)
  b <- payload$courses
  rows <- .dfw_view_ranked(payload, by)
  out <- tibble::tibble(rank = if (by == "rate") seq_len(nrow(rows)) else rows$rank,
                        subject_course = rows$subject_course, campus = rows$campus,
                        college_name = rows$college_name, n_attempts = rows$n_attempts, n_dfw = rows$n_dfw,
                        dfw_pct = rows$dfw_pct, share_pct = 100 * rows$dfw_share, cum_pct = 100 * rows$cum_share,
                        direction = rows$direction, slope = rows$slope, swings = rows$swings,
                        series = .dfw_view_series(b$terms, rows))
  if (by == "rate") out$cum_pct <- NULL
  out
}

#' The listed courses that swing more than courses usually do
#'
#' @param payload build_dfw_dashboard() output.
#' @return One row per swinging listed course: `subject_course`, `campus`,
#'   `college_name`, `n_dfw` (the window), `pooled_pct` (every term of its
#'   trend), `resid_sd` (points a term around its line), `n_terms`, `series`.
dfw_swing_table <- function(payload) {
  .dfw_view_check(payload)
  b <- payload$courses
  rows <- b$courses[b$courses$listed & b$courses$swings, , drop = FALSE]
  tibble::tibble(subject_course = rows$subject_course, campus = rows$campus,
                 college_name = rows$college_name, n_dfw = rows$n_dfw, pooled_pct = rows$pooled_pct,
                 resid_sd = rows$resid_sd, n_terms = rows$n_terms,
                 series = .dfw_view_series(b$terms, rows))
}

#' The listed courses' sections, furthest apart first
#'
#' @param payload build_dfw_dashboard() output.
#' @return One row per campus-course read in enough terms for a direction:
#'   `subject_course`, `campus`, `spread_pts` (points, beyond chance, its
#'   terms pooled), `lo_pct`, `hi_pct` (its lowest and highest section,
#'   averaged over its terms), `direction` (as the page names it), `dfw_pct`
#'   (over the terms read), `terms_read`, `sections_per_term`, `n_attempts`,
#'   and `series` (a list: its spread each term, oldest first).
dfw_spread_course_table <- function(payload) {
  .dfw_view_check(payload)
  rows <- .dfw_view_spread_listed(payload)
  terms <- payload$sections$spread_terms
  keyed <- split(terms$spread_pts, paste(terms$campus, terms$subject_course))
  tibble::tibble(subject_course = rows$subject_course, campus = rows$campus, spread_pts = rows$spread_pts,
                 lo_pct = rows$lo_pct, hi_pct = rows$hi_pct,
                 direction = .dfw_view_spread_direction(rows$direction), dfw_pct = rows$dfw_pct,
                 terms_read = rows$terms_read, sections_per_term = rows$sections_per_term,
                 n_attempts = rows$n_attempts,
                 series = unname(keyed[paste(rows$campus, rows$subject_course)]))
}

#' One row per group of a term series: where it started, ended and is heading
#'
#' @param series get_dfw_term_series() output (with `label_col` on its terms).
#' @param label_col The column that names a group.
#' @return One row per group with a term, largest last term first: the group
#'   columns, `label`, `last_n` (attempts its last term), `first_term`,
#'   `first_pct`, `last_term`, `last_pct`, `slope`, `direction` (NA without a
#'   trend), `series` (the rates its trend reads, oldest first).
dfw_group_table <- function(series, label_col) {
  g <- series$meta$group_cols
  terms <- series$terms %>% dplyr::arrange(dplyr::across(dplyr::all_of(g)), term)
  groups <- terms %>%
    dplyr::group_by(dplyr::across(dplyr::all_of(c(g, label_col)))) %>%
    dplyr::summarize(last_n = dplyr::last(n_attempts),
                     series = list(dfw_pct[in_trend]), .groups = "drop") %>%
    dplyr::left_join(dplyr::select(series$trend, dplyr::all_of(g), first_term, first_pct, last_term, last_pct,
                                   slope, direction), by = g) %>%
    dplyr::arrange(dplyr::desc(last_n))
  groups$label <- groups[[label_col]]
  dplyr::relocate(groups, label, .after = dplyr::all_of(label_col))
}

.dfw_view_standing <- function(payload) {
  .dfw_view_check(payload)
  if (is.null(payload$by_standing)) {
    stop("[dfw-dashboard-view.R] the payload has no class-standing series: ",
         "build it with student_terms (build_dfw_dashboard()).", call. = FALSE)
  }
  payload$by_standing
}

#' The page's last term, group by group: who took the courses and who got the DFW grades
#'
#' @param payload build_dfw_dashboard() output, built with `student_terms`.
#' @return `rows`: one row per group with the series' floor of attempts
#'   (`min_term_n`) in the page's last term, in the groups' own order (a first
#'   term here first): `student_group`, `n_attempts`, `share_attempts` (of that
#'   term's attempts, 0 to 1), `n_dfw`, `share_dfw` (of its DFW grades, 0 to
#'   1), `dfw_pct`. The groups under the floor are one last row together, named
#'   with their number, holding their attempts and no DFW figure; a single one
#'   keeps its own name. `term`: the term. `n_small`: how many groups are under
#'   the floor. `min_term_n`: the floor.
dfw_standing_table <- function(payload) {
  series <- .dfw_view_standing(payload)
  # The last term the page reads, off the UNM-wide series (oldest first).
  dfw_group_latest_table(series, dplyr::last(payload$overall$terms$term), "student_group")
}

#' One term of a grouped series, group by group: who took the courses and who got the DFW grades
#'
#' @param series get_dfw_term_series() output, grouped by `group_col` alone.
#' @param term The term to read.
#' @param group_col The series' grouping column (a factor: its order is the
#'   rows' order).
#' @return dfw_standing_table()'s list, the groups under `group_col`.
dfw_group_latest_table <- function(series, term, group_col) {
  rows <- series$terms[series$terms$term == term, , drop = FALSE]
  rows <- rows[order(rows[[group_col]]), , drop = FALSE]
  # Each group's part of the term's total; none when the term has no DFW grade.
  share <- function(n) if (sum(n) > 0L) as.numeric(prop.table(n)) else rep(NA_real_, length(n))
  listed <- tibble::tibble(
    group = as.character(rows[[group_col]]),
    n_attempts = rows$n_attempts, share_attempts = share(rows$n_attempts),
    n_dfw = rows$n_dfw, share_dfw = share(rows$n_dfw), dfw_pct = rows$dfw_pct)
  small <- !rows$in_trend
  together <- listed[small, , drop = FALSE]
  if (nrow(together) > 0L) {
    together <- tibble::tibble(
      group = if (nrow(together) == 1L) together$group else paste(nrow(together), "smaller groups together"),
      n_attempts = sum(together$n_attempts), share_attempts = sum(together$share_attempts),
      n_dfw = NA_integer_, share_dfw = NA_real_, dfw_pct = NA_real_)
  }
  listed <- dplyr::bind_rows(listed[!small, , drop = FALSE], together)
  names(listed)[names(listed) == "group"] <- group_col
  list(rows = listed, term = term, n_small = sum(small), min_term_n = series$meta$min_term_n)
}

#' Each group's line: its first and last term and its trend, in the groups' own order
#'
#' @param payload build_dfw_dashboard() output, built with `student_terms`.
#' @return dfw_group_table()'s columns, `label` the group's name: the groups
#'   with a term of the series' floor of attempts. A group that never has one
#'   has no line and is not listed.
dfw_standing_trend_table <- function(payload) {
  series <- .dfw_view_standing(payload)
  series$terms$standing <- as.character(series$terms$student_group)
  groups <- dfw_group_table(series, "standing")
  groups <- groups[!is.na(groups$direction), , drop = FALSE]
  groups[order(groups$student_group), , drop = FALSE]
}

# ── Plot prep ────────────────────────────────────────────────────────────────

#' Each term's DFW rate, split by what the DFW grades were
#'
#' @param payload build_dfw_dashboard() output.
#' @return One row per term and kind (DFW_GRADE_KIND_LABELS order): `term`,
#'   `term_label`, `kind`, `n` (grades of that kind), `n_attempts`, `pts` (its
#'   points of the rate), `dfw_pct`, `n_dfw`. A term's `pts` sum to its rate.
prepare_dfw_overall_plot_data <- function(payload) {
  .dfw_view_check(payload)
  d <- payload$overall$terms
  d$n_dc <- d$n_d + d$n_c_minus
  long <- dplyr::bind_rows(lapply(names(DFW_GRADE_KIND_LABELS), function(k) {
    tibble::tibble(term = d$term, kind = DFW_GRADE_KIND_LABELS[[k]], n = d[[k]], n_attempts = d$n_attempts,
                   pts = 100 * d[[k]] / d$n_attempts, dfw_pct = d$dfw_pct, n_dfw = d$n_dfw)
  }))
  long$kind <- factor(long$kind, levels = unname(DFW_GRADE_KIND_LABELS))
  long$term_label <- term_axis_factor(long$term)
  dplyr::arrange(long, term, kind)
}

#' UNM's own rate in each term a college's chart draws, its dotted line
#'
#' @param payload build_dfw_dashboard() output.
#' @return NULL for UNM's own page; with a college, one row per term of the
#'   college's series: `term`, `term_label`, `dfw_pct`, `n_dfw`,
#'   `n_attempts` (UNM's, every college).
prepare_dfw_overall_reference <- function(payload) {
  .dfw_view_check(payload)
  if (is.null(payload$university)) return(NULL)
  u <- payload$university$terms
  u <- u[u$term %in% payload$overall$terms$term, , drop = FALSE]
  tibble::tibble(term = u$term, term_label = term_axis_factor(u$term), dfw_pct = u$dfw_pct,
                 n_dfw = u$n_dfw, n_attempts = u$n_attempts)
}

#' The courses with the most DFW grades, or the highest DFW rates, for a bar each
#'
#' @param payload build_dfw_dashboard() output.
#' @param n How many listed courses.
#' @param by `"count"` or `"rate"`, as dfw_course_table().
#' @return One row per course, in that order: `label`, `n_dfw`,
#'   `n_attempts`, `dfw_pct`, `share_pct`, `direction` (a factor of
#'   DFW_DIRECTION_LABELS), `swings`; `by` is its "rank_by" attribute.
prepare_dfw_course_bars <- function(payload, n = 15L, by = "count") {
  .dfw_view_check(payload)
  rows <- utils::head(.dfw_view_ranked(payload, by), n)
  bars <- tibble::tibble(label = .dfw_view_label(rows$subject_course, rows$campus), n_dfw = rows$n_dfw,
                         n_attempts = rows$n_attempts, dfw_pct = rows$dfw_pct, share_pct = 100 * rows$dfw_share,
                         direction = .dfw_view_direction(rows$direction), swings = rows$swings)
  attr(bars, "rank_by") <- by
  bars
}

#' The rising and falling listed courses with the most DFW grades
#'
#' @param payload build_dfw_dashboard() output.
#' @param n How many of each direction.
#' @return One row per course, steepest rise first: `label`, `slope` (points
#'   a year), `direction`, `first_term`, `first_pct`, `last_term`,
#'   `last_pct`, `n_dfw`.
prepare_dfw_slope_plot_data <- function(payload, n = 10L) {
  .dfw_view_check(payload)
  l <- payload$courses$courses[payload$courses$courses$listed, , drop = FALSE]
  rows <- dplyr::bind_rows(utils::head(l[l$direction %in% "rising", , drop = FALSE], n),
                           utils::head(l[l$direction %in% "falling", , drop = FALSE], n))
  tibble::tibble(label = .dfw_view_label(rows$subject_course, rows$campus), slope = rows$slope,
                 direction = .dfw_view_direction(rows$direction), first_term = rows$first_term,
                 first_pct = rows$first_pct, last_term = rows$last_term, last_pct = rows$last_pct,
                 n_dfw = rows$n_dfw) %>%
    dplyr::arrange(dplyr::desc(slope))
}

#' The listed courses whose sections are furthest apart, for a bar each
#'
#' @param payload build_dfw_dashboard() output.
#' @param n How many courses.
#' @return One row per course, furthest apart first: `label`, `spread_pts`,
#'   `lo_pct`, `hi_pct`, `dfw_pct`, `terms_read`, `direction` (a factor, in
#'   DFW_SPREAD_DIRECTION_CODES' order, as the page names each).
prepare_dfw_spread_course_bars <- function(payload, n = 15L) {
  .dfw_view_check(payload)
  rows <- utils::head(.dfw_view_spread_listed(payload), n)
  tibble::tibble(label = .dfw_view_label(rows$subject_course, rows$campus), spread_pts = rows$spread_pts,
                 lo_pct = rows$lo_pct, hi_pct = rows$hi_pct, dfw_pct = rows$dfw_pct, terms_read = rows$terms_read,
                 direction = factor(.dfw_view_spread_direction(rows$direction),
                                    levels = .dfw_view_spread_direction(DFW_SPREAD_DIRECTION_CODES)))
}

# ── Plotting ─────────────────────────────────────────────────────────────────

.dfw_plot_legend <- list(orientation = "h", x = 0, y = -0.12)

#' Each term's DFW rate as a stacked bar of what the grades were
#'
#' @param plot_data prepare_dfw_overall_plot_data() output.
#' @param reference prepare_dfw_overall_reference() output: with a college,
#'   UNM's rate as a dotted line over the bars; NULL draws none.
plot_dfw_overall <- function(plot_data, reference = NULL) {
  kinds <- levels(plot_data$kind)
  colors <- stats::setNames(CEDAR_PALETTE[2:5], kinds)
  p <- plotly::plot_ly()
  for (k in kinds) {
    rows <- plot_data[plot_data$kind == k, , drop = FALSE]
    p <- plotly::add_trace(
      p, x = as.character(rows$term_label), y = rows$pts, type = "bar", name = k,
      # No bar outline: plotly frames each legend key with it, and a light
      # one shows on a dark page.
      marker = list(color = colors[[k]], line = list(width = 0)),
      hovertext = paste0(rows$term_label, "<br>", k, ": ", fmt_count(rows$n), " of ",
                         fmt_count(rows$n_attempts), " attempts (", sprintf("%.1f", rows$pts), " points)"),
      hoverinfo = "text"
    )
  }
  if (!is.null(reference) && nrow(reference) > 0L) {
    p <- plotly::add_trace(
      p, x = as.character(reference$term_label), y = reference$dfw_pct, type = "scatter", mode = "lines+markers",
      name = "UNM, every college",
      line = list(color = CEDAR_SEMANTIC_COLORS[["reference"]], width = 2, dash = "dot"),
      marker = list(color = CEDAR_SEMANTIC_COLORS[["reference"]], size = 7),
      hovertext = paste0(reference$term_label, "<br>UNM, every college: ", sprintf("%.1f%%", reference$dfw_pct), ", ",
                         fmt_count(reference$n_dfw), " of ", fmt_count(reference$n_attempts), " attempts"),
      hoverinfo = "text"
    )
  }
  totals <- dplyr::distinct(plot_data, term_label, dfw_pct, n_dfw, n_attempts)
  plotly::layout(
    p, barmode = "stack",
    xaxis = list(title = "", type = "category", categoryorder = "array",
                 categoryarray = as.character(levels(droplevels(plot_data$term_label)))),
    yaxis = list(title = "DFW rate", ticksuffix = "%", rangemode = "tozero"),
    legend = .dfw_plot_legend,
    annotations = lapply(seq_len(nrow(totals)), function(i) list(
      x = as.character(totals$term_label[[i]]), y = totals$dfw_pct[[i]], yshift = 10, showarrow = FALSE,
      text = sprintf("%.1f%%", totals$dfw_pct[[i]]), font = list(size = 12)))
  )
}

#' The courses with the most DFW grades, a bar each, coloured by trend
#'
#' @param bars prepare_dfw_course_bars() output.
plot_dfw_course_bars <- function(bars) {
  by <- attr(bars, "rank_by")
  if (is.null(by) || !by %in% DFW_COURSE_RANKS) stop("[dfw-dashboard-view.R] bars must come from prepare_dfw_course_bars().", call. = FALSE)
  colors <- .dfw_view_direction_colors()
  order <- rev(bars$label)
  p <- plotly::plot_ly()
  for (d in intersect(levels(bars$direction), as.character(bars$direction))) {
    rows <- bars[bars$direction == d, , drop = FALSE]
    p <- plotly::add_trace(
      p, x = if (by == "rate") rows$dfw_pct else rows$n_dfw, y = rows$label, type = "bar", orientation = "h", name = d,
      marker = list(color = colors[[d]]),
      # Both numbers on the bar, whichever one ranks it.
      text = paste0(fmt_count(rows$n_dfw), " of ", fmt_count(rows$n_attempts), " \u00b7 ", sprintf("%.1f%%", rows$dfw_pct)),
      textposition = "outside", cliponaxis = FALSE,
      hovertext = paste0(rows$label, "<br>", fmt_count(rows$n_dfw), " DFW of ", fmt_count(rows$n_attempts),
                         " attempts (", sprintf("%.1f%%", rows$dfw_pct), ")<br>",
                         sprintf("%.1f%%", rows$share_pct), " of all DFW grades<br>Trend: ", d,
                         ifelse(rows$swings, ", swings", "")),
      hoverinfo = "text"
    )
  }
  xaxis <- if (by == "rate") list(title = "DFW rate", ticksuffix = "%", rangemode = "tozero")
           else list(title = "DFW grades", separatethousands = TRUE)
  plotly::layout(p, barmode = "overlay", xaxis = xaxis,
                 yaxis = list(title = "", categoryorder = "array", categoryarray = order),
                 legend = .dfw_plot_legend, margin = list(l = 140, r = 130))
}

#' Rising and falling courses by how fast, in points a year
#'
#' @param slopes prepare_dfw_slope_plot_data() output.
plot_dfw_slopes <- function(slopes) {
  colors <- .dfw_view_direction_colors()
  p <- plotly::plot_ly()
  for (d in intersect(levels(slopes$direction), as.character(slopes$direction))) {
    rows <- slopes[slopes$direction == d, , drop = FALSE]
    p <- plotly::add_trace(
      p, x = rows$slope, y = rows$label, type = "bar", orientation = "h", name = d,
      marker = list(color = colors[[d]]),
      hovertext = paste0(rows$label, "<br>", sprintf("%.1f%%", rows$first_pct), " (",
                         vapply(rows$first_term, fmt_term, character(1)), ") to ",
                         sprintf("%.1f%%", rows$last_pct), " (", vapply(rows$last_term, fmt_term, character(1)),
                         ")<br>", sprintf("%+.1f", rows$slope), " percentage points a year along its trend"),
      hoverinfo = "text"
    )
  }
  plotly::layout(p, barmode = "overlay",
                 xaxis = list(title = "Change in DFW rate per year (percentage points)", zeroline = TRUE),
                 yaxis = list(title = "", categoryorder = "array", categoryarray = rev(slopes$label)),
                 legend = .dfw_plot_legend, margin = list(l = 140))
}

#' The courses whose sections are furthest apart, a bar each, coloured by direction
#'
#' @param bars prepare_dfw_spread_course_bars() output.
plot_dfw_spread_course_bars <- function(bars) {
  colors <- stats::setNames(unname(CEDAR_SEMANTIC_COLORS[c("warning", "positive", "reference")]),
                            levels(bars$direction))
  p <- plotly::plot_ly()
  for (d in intersect(levels(bars$direction), as.character(bars$direction))) {
    rows <- bars[bars$direction == d, , drop = FALSE]
    p <- plotly::add_trace(
      p, x = rows$spread_pts, y = rows$label, type = "bar", orientation = "h", name = d,
      marker = list(color = colors[[d]]),
      hovertext = paste0(rows$label, "<br>", sprintf("%.1f", rows$spread_pts), " points apart, beyond chance, over ",
                         rows$terms_read, " terms<br>Lowest section ", sprintf("%.1f%%", rows$lo_pct), ", highest ",
                         sprintf("%.1f%%", rows$hi_pct), " on average; the course ", sprintf("%.1f%%", rows$dfw_pct),
                         "<br>Direction: ", d),
      hoverinfo = "text"
    )
  }
  plotly::layout(p, barmode = "overlay",
                 xaxis = list(title = "Points between a section's DFW rate and its course's, beyond chance"),
                 yaxis = list(title = "", categoryorder = "array", categoryarray = rev(bars$label)),
                 legend = .dfw_plot_legend, margin = list(l = 140))
}


# ── By class standing ────────────────────────────────────────────────────────

#' Each group's DFW rate term by term, beside every student's
#'
#' @param payload build_dfw_dashboard() output, built with `student_terms`.
#' @param min_share,max_lines Which groups are drawn
#'   (`DFW_STANDING_CHART_MIN_SHARE`, `DFW_STANDING_CHART_MAX_LINES`).
#' @return One row per line and term its trend reads: `line` (a factor: the
#'   groups drawn in their own order, then "Every student"), `direction` (the
#'   line's compute_rate_trend() direction; NA with too few terms), `term`,
#'   `term_label`, `dfw_pct`, `n_dfw`, `n_attempts`, `everyone` (TRUE on the
#'   UNM-wide line). A group is drawn when it holds `min_share` of the latest
#'   term's attempts, the `max_lines` largest when more do; never the group
#'   whose start is not known.
prepare_dfw_standing_plot_data <- function(payload, min_share = DFW_STANDING_CHART_MIN_SHARE,
                                           max_lines = DFW_STANDING_CHART_MAX_LINES) {
  series <- .dfw_view_standing(payload)
  everyone <- "Every student"
  # The latest term's groups by name: the row of smaller groups together is
  # not one, and is never drawn.
  latest <- dfw_standing_table(payload)$rows
  latest <- latest[latest$student_group %in% setdiff(levels(series$terms$student_group), CLASSIFICATION_NOT_KNOWN) &
                     latest$share_attempts >= min_share, , drop = FALSE]
  drawn <- utils::head(latest$student_group[order(-latest$n_attempts)], max_lines)
  groups <- intersect(levels(series$terms$student_group), drawn)
  dfw_group_line_rows(series, "student_group", groups, payload$overall, everyone)
}

#' A line per group of a term series and one for everyone, as plot_dfw_standing() draws them
#'
#' @param series get_dfw_term_series() output, grouped by `group_col` alone.
#' @param group_col The series' grouping column.
#' @param groups The groups to draw, in the order of their lines.
#' @param overall The same scope's series with no grouping (the dotted line).
#' @param everyone The dotted line's name.
#' @return prepare_dfw_standing_plot_data()'s rows.
dfw_group_line_rows <- function(series, group_col, groups, overall, everyone = "Every student") {
  one <- function(terms, trend, line) {
    terms <- terms[terms$in_trend, , drop = FALSE]
    tibble::tibble(line = line, direction = if (nrow(trend) == 1L) trend$direction else NA_character_,
                   term = terms$term, dfw_pct = terms$dfw_pct, n_dfw = terms$n_dfw,
                   n_attempts = terms$n_attempts)
  }
  rows <- dplyr::bind_rows(c(
    lapply(groups, function(g) {
      one(series$terms[series$terms[[group_col]] == g, , drop = FALSE],
          series$trend[series$trend[[group_col]] == g, , drop = FALSE], g)
    }),
    list(one(overall$terms, overall$trend, everyone))))
  rows$line <- factor(rows$line, levels = c(groups, everyone))
  rows$everyone <- rows$line == everyone
  rows$term_label <- term_axis_factor(rows$term)
  rows[order(rows$line, rows$term), , drop = FALSE]
}

#' The DFW rate term by term, a line a group
#'
#' @param plot_data prepare_dfw_standing_plot_data() output.
plot_dfw_standing <- function(plot_data) {
  plot_data$pct <- plot_data$dfw_pct
  plot_data$hover <- paste0(as.character(plot_data$line), ", ", plot_data$term_label, "<br>",
                            sprintf("%.1f%%", plot_data$dfw_pct), ": ", fmt_count(plot_data$n_dfw), " of ",
                            fmt_count(plot_data$n_attempts), " attempts")
  plot_rate_lines(plot_data, "DFW rate")
}

#' Each line's latest term, for the figure that stands beside the chart
#'
#' Each line's latest term, where it started in the terms drawn, and its
#' colour on the chart: what rate_lines_takeaway() picks the chart's one
#' figure from.
#'
#' @param plot_data plot_rate_lines()'s rows, with `term`. Whatever else a row
#'   carries (a rate's `k` and `n`, the line's `direction`) comes back with it.
#' @param y The column holding the value drawn. A term with no value (a rate
#'   under its floor) is not a line's latest.
#' @return One row per line with a value, in drawing order: `line` (its
#'   name), `term` (the line's latest), `value`, `first_term` and
#'   `first_value` (the line's earliest term drawn and its value) and
#'   `series` (the line's place among the coloured lines, the colour
#'   plot_rate_lines() gives it; NA for the dotted line the others are set
#'   against), with the rows' other columns.
rate_lines_latest <- function(plot_data, y = "pct") {
  missing <- setdiff(c("line", "term", y), names(plot_data))
  if (length(missing)) {
    stop("[dfw-dashboard-view.R] rate_lines_latest(): plot_data lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  lines <- levels(droplevels(plot_data$line))
  reference <- if ("everyone" %in% names(plot_data)) as.character(plot_data$line[plot_data$everyone %in% TRUE]) else character(0)
  coloured <- setdiff(lines, reference)
  rows <- plot_data[!is.na(plot_data[[y]]), , drop = FALSE]
  rows$value <- rows[[y]]
  rows$line <- as.character(rows$line)
  # No line with a value: no figure, in the same columns (and no max() of nothing).
  if (nrow(rows) == 0L) {
    rows$first_term <- rows$term
    rows$first_value <- rows$value
    rows$series <- integer()
    return(rows)
  }
  latest <- rows %>%
    dplyr::group_by(line) %>%
    dplyr::filter(term == max(term)) %>%  # MAX-TERM-OK: each line's own latest term drawn, for its figure
    dplyr::ungroup()
  first <- rows %>%
    dplyr::group_by(line) %>%
    dplyr::filter(term == min(term)) %>%
    dplyr::ungroup()
  latest$first_term <- first$term[match(latest$line, first$line)]
  latest$first_value <- first$value[match(latest$line, first$line)]
  latest$series <- match(latest$line, coloured)
  latest[order(match(latest$line, lines)), , drop = FALSE]
}

#' The one figure a chart of lines finds, for the card beside it
#'
#' A chart's card is its one takeaway (cedar_takeaway_card(),
#' modules/ui-helpers.R), never a card a line: the chart draws every line and
#' its hover holds every term. Three kinds of figure:
#'
#' - `"figure"`: one line's latest term, a rate with the count behind it as
#'   its one part, or a count;
#' - `"total"`: the coloured lines' counts in the latest term any of them
#'   has, added together, a part a line (no parts past `max_parts` lines:
#'   the chart has them);
#' - `"gap"`: one line's rate less another's, in points, in the latest term
#'   both have, the two rates its parts (gap_takeaway()), and, where
#'   `plot_data` has each rate's `k` and `n`, how far chance alone could move
#'   it (rate_gap_chance()).
#'
#' @param plot_data plot_rate_lines()'s rows, with `term`; a rate's `k` and
#'   `n` for the count behind a `"figure"`.
#' @param kind "figure", "total" or "gap".
#' @param reading What the figure counts, in a few words, or a function of
#'   the line's name giving them (a `"figure"` names the line it found). For
#'   a gap, what the two rates are rates of ("came back"): the card says the
#'   first line did it more often, less often or as often.
#' @param lines `"figure"`: the line (default: the first drawn that has a
#'   value). `"gap"`: the line, then the line it is set against. Not read by
#'   `"total"`.
#' @param of `"figure"` on a rate: what `n` counts ("attempts").
#' @param y The column holding the value drawn.
#' @param percent TRUE where `y` is a rate in percent, FALSE for a count.
#' @param max_parts `"total"`: the most lines listed as its parts.
#' @return NULL when there is no figure (no line has a value; for a gap, no
#'   term has both lines). Otherwise a list: `term`; `value` (the rate, the
#'   count, the total or the gap, unrounded); `figure` (as shown) and `unit`
#'   ("points" for a gap, NULL otherwise); `reading`; `parts` (NULL, or a row
#'   each: `value` as shown, `label`, and `series`, the line's colour on the
#'   chart, NA for the dotted line the others are set against); for a gap,
#'   `chance` (rate_gap_chance_words(), NULL where the counts are not there).
rate_lines_takeaway <- function(plot_data, kind, reading, lines = NULL, of = NULL, y = "pct", percent = TRUE,
                                max_parts = 4L) {
  if (length(kind) != 1L || !kind %in% c("figure", "total", "gap")) {
    stop("[dfw-dashboard-view.R] rate_lines_takeaway(): kind is \"figure\", \"total\" or \"gap\".", call. = FALSE)
  }
  if (kind == "total" && isTRUE(percent)) {
    stop("[dfw-dashboard-view.R] rate_lines_takeaway(): a total adds counts, not rates.", call. = FALSE)
  }
  if (kind == "gap" && (!isTRUE(percent) || length(lines) != 2L)) {
    stop("[dfw-dashboard-view.R] rate_lines_takeaway(): a gap is between two lines of rates: ",
         "the line, then the line it is set against.", call. = FALSE)
  }
  latest <- rate_lines_latest(plot_data, y)
  if (nrow(latest) == 0L) return(NULL)
  shown <- function(v) if (isTRUE(percent)) sprintf("%.1f%%", v) else fmt_count(v)
  words <- function(line) if (is.function(reading)) reading(line) else reading

  if (kind == "figure") {
    line <- lines %||% latest$line[[1L]]
    if (length(line) != 1L) {
      stop("[dfw-dashboard-view.R] rate_lines_takeaway(): a figure is one line's.", call. = FALSE)
    }
    l <- latest[latest$line == line, , drop = FALSE]
    if (nrow(l) == 0L) return(NULL)
    counted <- isTRUE(percent) && all(c("k", "n") %in% names(l)) && !is.na(l$k) && !is.na(l$n)
    return(list(term = l$term, value = l$value, figure = shown(l$value), unit = NULL, reading = words(line),
                parts = if (counted) tibble::tibble(value = fmt_count(l$k),
                                                    label = paste(c("of", fmt_count(l$n), of), collapse = " "),
                                                    series = l$series)))
  }

  if (kind == "total") {
    # The dotted line is what the others are set against, never one of them.
    rows <- latest[!is.na(latest$series), , drop = FALSE]
    if (nrow(rows) == 0L) return(NULL)
    term <- max(rows$term)  # MAX-TERM-OK: the latest term any line drawn has, for the chart's own figure
    # A line that stopped before it has no one to add in that term.
    rows <- rows[rows$term == term, , drop = FALSE]
    return(list(term = term, value = sum(rows$value), figure = shown(sum(rows$value)), unit = NULL,
                reading = words(rows$line),
                parts = if (nrow(rows) > 1L && nrow(rows) <= max_parts) {
                  tibble::tibble(value = shown(rows$value), label = rows$line, series = rows$series)
                }))
  }

  rows <- plot_data[!is.na(plot_data[[y]]), , drop = FALSE]
  at <- lapply(lines, function(l) rows[as.character(rows$line) == l, , drop = FALSE])
  both <- intersect(at[[1L]]$term, at[[2L]]$term)
  if (length(both) == 0L) return(NULL)
  term <- max(both)  # MAX-TERM-OK: the latest term both lines drawn have, for the chart's own figure
  rates <- vapply(at, function(a) a[[y]][a$term == term][[1L]], numeric(1))
  chance <- NULL
  if (all(c("k", "n") %in% names(rows))) {
    kn <- lapply(at, function(a) a[a$term == term, c("k", "n"), drop = FALSE][1L, ])
    drawn <- vapply(kn, function(x) 100 * x$k / x$n, numeric(1))
    if (any(!is.na(drawn) & abs(drawn - rates) > 1e-6)) {
      stop("[dfw-dashboard-view.R] rate_lines_takeaway(): a gap's k and n must be the counts of the rate drawn.",
           call. = FALSE)
    }
    chance <- rate_gap_chance(kn[[1L]]$k, kn[[1L]]$n, kn[[2L]]$k, kn[[2L]]$n)
  }
  gap_takeaway(term, rates[[1L]] - rates[[2L]], rates, lines, latest$series[match(lines, latest$line)], words(lines),
               chance = chance)
}

#' A gap between two rates as the one figure beside their chart
#'
#' @param term The term the gap is read in.
#' @param gap The first rate less the second, in points.
#' @param rates The two rates, in percent: the line's, then the line's it is
#'   set against.
#' @param labels Their lines' names.
#' @param series Their lines' colours on the chart (NA for a dotted line).
#' @param counted What the rates are rates of ("came back").
#' @param chance NULL, or how far chance alone could move the gap: a row of
#'   rate_gap_chance() (`chance`, `beyond`), from the two rates' counts or, for
#'   a gap among students alike, from its own standard error.
#' @return rate_lines_takeaway()'s list, `value` the gap; where chance was
#'   read, `unit` carries the gap's ± ("± 3.1 points"), so the card reads
#'   "+5.2 ± 3.1 points" with the ± in the unit's smaller type and the figure
#'   on one line (at the figure's size the two wrap, and the card outgrows
#'   its chart).
gap_takeaway <- function(term, gap, rates, labels, series, counted, chance = NULL) {
  if (length(rates) != 2L || length(labels) != 2L || length(series) != 2L) {
    stop("[dfw-dashboard-view.R] gap_takeaway(): a gap has two rates, two labels and two series.", call. = FALSE)
  }
  # Read from the figure as shown, so a gap that rounds to nothing says so.
  shown <- as.numeric(sprintf("%.1f", gap))
  often <- if (shown > 0) "more often" else if (shown < 0) "less often" else "as often"
  pm <- if (is.null(chance)) NA_real_ else chance$chance[[1L]]
  list(term = term, value = gap, figure = fmt_points(gap, unit = FALSE),
       unit = if (is.na(pm)) "points" else sprintf("\u00b1 %.1f points", pm),
       reading = paste0(toupper(substr(counted, 1L, 1L)), substring(counted, 2L), " ", often),
       parts = tibble::tibble(value = sprintf("%.1f%%", rates), label = as.character(labels),
                              series = as.integer(series)))
}

#' A rate (or a count) term by term, a line a group, and the line they are set against
#'
#' Each group's line in the palette's order, the line every group is set
#' against dotted in the reference grey, each under its own name in the
#' legend and nothing more: no trend word is put on a chart. Drawn by DFW
#' Rates (a line a standing), Course Formats (a line a format), the College
#' page (a college's own lines, rates and counts), Retention's sign charts,
#' Graduation's three groups and Holds > At a Glance.
#'
#' @param plot_data One row per line and term: `line` (a factor, in drawing
#'   order), `term_label`
#'   (term_axis_factor()), the value drawn (the column `y` names),
#'   `everyone` (TRUE on the dotted line) and `hover` (the point's hover
#'   text).
#' @param y_title The y axis's title.
#' @param y The column holding the value drawn.
#' @param percent TRUE for a rate in percent, FALSE for a count (whole
#'   numbers on the axis).
plot_rate_lines <- function(plot_data, y_title, y = "pct", percent = TRUE) {
  missing <- setdiff(c("line", "term_label", y, "everyone", "hover"), names(plot_data))
  if (length(missing)) {
    stop("[dfw-dashboard-view.R] plot_rate_lines(): plot_data lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  lines <- levels(droplevels(plot_data$line))
  groups <- setdiff(lines, as.character(plot_data$line[plot_data$everyone]))
  colors <- stats::setNames(rep_len(unname(CEDAR_PALETTE), length(groups)), groups)
  p <- plotly::plot_ly()
  for (l in lines) {
    rows <- plot_data[plot_data$line == l, , drop = FALSE]
    whole <- rows$everyone[[1]]
    p <- plotly::add_trace(
      p, x = as.character(rows$term_label), y = rows[[y]], type = "scatter", mode = "lines+markers",
      name = l,
      line = list(color = if (whole) CEDAR_SEMANTIC_COLORS[["reference"]] else colors[[l]],
                  width = if (whole) 2 else 2.5, dash = if (whole) "dot" else "solid"),
      marker = list(color = if (whole) CEDAR_SEMANTIC_COLORS[["reference"]] else colors[[l]], size = 7),
      hovertext = rows$hover, hoverinfo = "text"
    )
  }
  plotly::layout(
    p,
    xaxis = list(title = "", type = "category", categoryorder = "array",
                 categoryarray = as.character(levels(droplevels(plot_data$term_label)))),
    yaxis = c(list(title = y_title, rangemode = "tozero"),
              if (isTRUE(percent)) list(ticksuffix = "%") else list(tickformat = ",d")),
    # Shown with one line too: the legend is where the line is named.
    showlegend = TRUE, legend = .dfw_plot_legend
  )
}


# ── Who Struggles in Every Course ────────────────────────────────────────────

.dfw_view_struggle <- function(payload) {
  .dfw_view_check(payload)
  if (is.null(payload$struggle)) {
    stop("[dfw-dashboard-view.R] the payload has no who-struggles section: build it with student_terms, ",
         "applicants and groups (build_dfw_dashboard()).", call. = FALSE)
  }
  payload$struggle
}

# A gap in points, signed, one decimal; "—" for none.
.dfw_view_pts <- function(x) ifelse(is.na(x), "\u2014", sprintf("%+.1f", x))

#' Each group's gaps over the window, in the page's order
#'
#' @param payload build_dfw_dashboard() output, built with the struggle
#'   inputs.
#' @return One row per group read, groupings in DFW_STRUGGLE_GROUPINGS' order
#'   and the largest gap first within one: `grouping`, `grouping_label`,
#'   `group`, `label` (the group as the chart names it: a high-school GPA
#'   band says so), `n_attempts`, `n_dfw`, `dfw_pct`, `others_pct`,
#'   `gap_pts`, `same_gpa_pct`, `gap_same_gpa_pts`, `gap_se`, how far chance
#'   alone could move each gap (`chance`, `same_gpa_chance`: two standard
#'   errors) and whether it is larger (`beyond`, `same_gpa_beyond`), and `series`
#'   (the raw gap each term of the scope, NA where a side was too small) with
#'   `series_terms`.
dfw_struggle_group_table <- function(payload) {
  g <- .dfw_view_struggle(payload)$groups
  order <- names(DFW_STRUGGLE_GROUPINGS)
  series <- g$by_term %>%
    dplyr::arrange(term) %>%
    dplyr::group_by(grouping, group) %>%
    dplyr::summarize(series = list(gap_pts), series_terms = list(term), .groups = "drop")
  g$window %>%
    dplyr::left_join(series, by = c("grouping", "group")) %>%
    dplyr::mutate(
      grouping_label = unname(DFW_STRUGGLE_GROUPINGS[grouping]),
      label = dplyr::if_else(grouping == DFW_GROUP_GAP_HS_GPA, paste0("High-school GPA ", group), group),
      .order = match(grouping, order),
      chance = 2 * gap_se, beyond = abs(gap_pts) > chance,
      same_gpa_chance = 2 * gap_same_gpa_se, same_gpa_beyond = abs(gap_same_gpa_pts) > same_gpa_chance
    ) %>%
    dplyr::arrange(.order, dplyr::desc(dplyr::coalesce(gap_pts, -Inf))) %>%
    dplyr::select(grouping, grouping_label, group, label, n_attempts, n_dfw, dfw_pct, others_pct, gap_pts,
                  same_gpa_pct, gap_same_gpa_pts, gap_se, chance, beyond, same_gpa_chance, same_gpa_beyond,
                  series, series_terms)
}

#' The groups the chart draws: those with a gap over the window
#'
#' @param payload build_dfw_dashboard() output, built with the struggle inputs.
#' @return dfw_struggle_group_table()'s rows with a raw gap, in its order.
prepare_dfw_struggle_plot_data <- function(payload) {
  rows <- dfw_struggle_group_table(payload)
  rows[!is.na(rows$gap_pts), , drop = FALSE]
}

#' Each group's two gaps, a filled dot and an open one on one line
#'
#' The filled dot is the group beside everyone else; the open dot beside
#' students who came in with the same GPA, where there is one (a high-school
#' GPA band has none: it is the GPA). Zero is the line both are read from,
#' and a faint line divides one grouping from the next.
#'
#' @param plot_data prepare_dfw_struggle_plot_data() output.
plot_dfw_struggle <- function(plot_data) {
  color <- unname(CEDAR_PALETTE[[3]])
  order <- rev(plot_data$label)
  same <- plot_data[!is.na(plot_data$gap_same_gpa_pts), , drop = FALSE]
  segments <- lapply(seq_len(nrow(same)), function(i) {
    list(type = "line", xref = "x", yref = "y", x0 = same$gap_same_gpa_pts[[i]], x1 = same$gap_pts[[i]],
         y0 = same$label[[i]], y1 = same$label[[i]],
         line = list(color = CEDAR_SEMANTIC_COLORS[["other"]], width = 2))
  })
  zero <- list(type = "line", xref = "x", yref = "paper", x0 = 0, x1 = 0, y0 = 0, y1 = 1,
               line = list(color = CEDAR_SEMANTIC_COLORS[["reference"]], width = 1, dash = "dot"))
  # Between one grouping and the next: on the category axis, drawn from the
  # top, row k sits at n - k, so the gap below it is n - k - 0.5.
  n <- nrow(plot_data)
  ends <- which(plot_data$grouping[-1] != plot_data$grouping[-n])
  dividers <- lapply(ends, function(k) {
    list(type = "line", xref = "paper", yref = "y", x0 = 0, x1 = 1, y0 = n - k - 0.5, y1 = n - k - 0.5,
         line = list(color = CEDAR_SEMANTIC_COLORS[["other"]], width = 1))
  })
  p <- plotly::plot_ly()
  p <- plotly::add_trace(
    p, x = plot_data$gap_pts, y = plot_data$label, type = "scatter", mode = "markers",
    name = "Beside every other student",
    marker = list(color = color, size = 11, line = list(color = color, width = 2)),
    hovertext = paste0(plot_data$label, ": ", sprintf("%.1f%%", plot_data$dfw_pct), " of ",
                       fmt_count(plot_data$n_attempts), " attempts got a D, F or W<br>Everyone else: ",
                       sprintf("%.1f%%", plot_data$others_pct), "<br>",
                       fmt_points(plot_data$gap_pts, chance = plot_data$chance)),
    hoverinfo = "text"
  )
  if (nrow(same) > 0L) {
    p <- plotly::add_trace(
      p, x = same$gap_same_gpa_pts, y = same$label, type = "scatter", mode = "markers",
      name = "Beside students with the same GPA",
      marker = list(color = "rgba(0,0,0,0)", size = 11, line = list(color = color, width = 2)),
      hovertext = paste0(same$label, ": students who came in with the same GPA would have had ",
                         sprintf("%.1f%%", same$same_gpa_pct), "<br>",
                         fmt_points(same$gap_same_gpa_pts, chance = same$same_gpa_chance)),
      hoverinfo = "text"
    )
  }
  plotly::layout(
    p, shapes = c(segments, dividers, list(zero)),
    xaxis = list(title = "Gap in DFW rate, points (right of the line: more D, F and W grades)", zeroline = FALSE),
    yaxis = list(title = "", categoryorder = "array", categoryarray = order),
    legend = .dfw_plot_legend, margin = list(l = 220)
  )
}

#' The courses whose students fail more of their other courses, for the bars
#'
#' @param payload build_dfw_dashboard() output, built with the struggle inputs.
#' @param n How many courses: the largest gaps first.
#' @return get_dfw_other_course_gaps()' `courses` rows listed on the more
#'   side, up to `n`, with `label` ("ENGL 1110X (ABQ)").
prepare_dfw_struggle_course_bars <- function(payload, n = 15L) {
  courses <- .dfw_view_struggle(payload)$courses$courses
  rows <- courses[courses$more, , drop = FALSE] %>% dplyr::arrange(dplyr::desc(gap_pts))
  rows <- utils::head(rows, n)
  rows$label <- .dfw_view_label(rows$course, rows$campus)
  rows
}

#' Each listed course's gap, a bar, its rate and its students on it
#'
#' @param bars prepare_dfw_struggle_course_bars() output (at least one row).
plot_dfw_struggle_course_bars <- function(bars) {
  plotly::plot_ly(
    x = bars$gap_pts, y = bars$label, type = "bar", orientation = "h",
    marker = list(color = unname(CEDAR_PALETTE[[3]])),
    text = paste0(sprintf("%.1f%%", bars$other_pct), " against ", sprintf("%.1f%%", bars$expected_pct),
                  " \u00b7 ", fmt_count(bars$n_students), " students"),
    textposition = "outside", cliponaxis = FALSE,
    hovertext = paste0(bars$label, " (", bars$college_name, ")<br>", fmt_count(bars$n_students),
                       " students; ", sprintf("%.1f%%", bars$other_pct), " of their ", fmt_count(bars$n_other),
                       " other attempts got a D, F or W<br>Students with the same GPA who did not take it: ",
                       sprintf("%.1f%%", bars$expected_pct), "<br>", .dfw_view_pts(bars$gap_pts), " points; about ",
                       fmt_count(round(bars$excess)), " more D, F and W grades<br>More in ", bars$n_terms_worse,
                       " of ", bars$n_terms_read, " terms with ", "enough students"),
    hoverinfo = "text"
  ) %>%
    plotly::layout(xaxis = list(title = "Gap in their other courses' DFW rate, points", rangemode = "tozero"),
                   yaxis = list(title = "", categoryorder = "array", categoryarray = rev(bars$label)),
                   showlegend = FALSE, margin = list(l = 140, r = 230))
}
