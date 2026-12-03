# holds-leaving-view.R — Bird's Eye > Holds: what the At Registration and
# Holds and Leaving tabs show, shaped from build_holds_leaving()'s payload
#
# Every number arrives computed in the payload (get_holds_return(),
# get_hold_clearing()); these pick the rows a view shows, set two numbers in
# one cell, and draw. The module renders what they return.
#
# A term here is the term the students were enrolled in; its opening day is
# the next term's, when they could register to come back. Each tab reads one
# term type at a time (a fall's students come back in the spring, a spring's
# after the summer), chosen in the section that draws it.
#
# Exported:
#   HOLDS_GROUP_COLORS, HOLDS_GROUP_TONES, HOLDS_LEAVING_TERM_TYPES
#   describe_holds_leaving_scope(payload)
#   holds_leaving_term_types(payload)
#   holds_term_rows(payload, term_type)      one row per term and group
#   holds_term_table(rows, measure)          one row per term, a cell per group
#   holds_trend_rows(payload, term_type)
#   holds_office_table(payload, measure)
#   holds_code_rows(payload)
#   holds_withdrew_rows(payload)             who withdrew from every course
#   holds_band_finding(band)
#   holds_band_rows(payload)                 one row per GPA and credit cell
#   holds_clearing_parts(payload, group)
#   holds_opening_delay_rows(payload)
#   plot_holds_opening(rows), plot_holds_return(rows, trend)
#   plot_holds_bands(rows)
#
# Depends on: CEDAR_HOLD_GROUPS, CEDAR_HOLD_GROUP_SHORT (lists/hold_codes.R)
#             hold_decision_label() (features/holds-page.R)
#             CEDAR_HOLD_CLEARING_BANDS (cones/holds-clearing.R)
#             HOLDS_NO_GPA_BAND, CEDAR_HOLD_WITHDRAWAL_TIMING
#             (cones/holds-return.R)
#             rate_chance_range() (branches/comparison.R)
#             CEDAR_SEMANTIC_COLORS, fmt_term(), fmt_count() (trunk/utils.R)
#             trend_verdict(), trend_legend_name(), CEDAR_TREND_WORDS
#             (lists/trend_words.R)

# One colour per group, the same on every chart and figure of the page.
HOLDS_GROUP_COLORS <- c(
  blocking = unname(CEDAR_SEMANTIC_COLORS[["negative"]]),
  undecided = unname(CEDAR_SEMANTIC_COLORS[["warning"]]),
  step = unname(CEDAR_SEMANTIC_COLORS[["neutral"]]),
  not_blocking = unname(CEDAR_SEMANTIC_COLORS[["other"]]),
  none = unname(CEDAR_SEMANTIC_COLORS[["positive"]]))
HOLDS_GROUP_TONES <- c(blocking = "critical", undecided = "warning", step = "info",
                       not_blocking = "neutral", none = "success")

# The term types a series is read in, as the switch names them.
HOLDS_LEAVING_TERM_TYPES <- c(fall = "Fall to spring", spring = "Spring to fall")

# The groups a held student falls in, without "none".
.holds_held_groups <- setdiff(CEDAR_HOLD_GROUPS, "none")

.holds_pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))

#' The Holds and Leaving payload's data scope, as facts
#'
#' @param payload build_holds_leaving() output.
#' @return Named character vector, one fact each.
describe_holds_leaving_scope <- function(payload) {
  r <- payload$return
  pop <- r$population
  terms <- pop$opens$term
  c(Students = unname(CEDAR_STUDENT_LEVEL_LABELS[payload$level]),
    `Terms read` = if (length(terms) > 1L) {
      paste0(fmt_count(length(terms)), ", ", fmt_term(min(terms)), " to ", fmt_term(max(terms)))
    } else if (length(terms) == 1L) fmt_term(terms) else "none",
    `Terms not read` = if (nrow(pop$terms_not_read) > 0L) holds_terms_not_read_text(pop$terms_not_read) else "none",
    `Could come back` = fmt_count(pop$n_counted),
    `Withdrew from every course` = paste0(fmt_count(pop$n_withdrew_all),
                                          ", kept out of every number here but their own section"),
    `Left out` = fmt_count(sum(pop$left_out$n)),
    `Returns through` = if (is.null(r$edge)) "—" else fmt_term(r$edge))
}

#' The term types the payload has terms of, in the switch's order
#'
#' @param payload build_holds_leaving() output.
#' @return A named character vector, a subset of HOLDS_LEAVING_TERM_TYPES
#'   with the labels as names (for a radio button).
holds_leaving_term_types <- function(payload) {
  present <- intersect(names(HOLDS_LEAVING_TERM_TYPES), unique(payload$return$by_term$term_type))
  stats::setNames(present, HOLDS_LEAVING_TERM_TYPES[present])
}

#' One term type's terms, a row per term and group
#'
#' @param payload build_holds_leaving() output.
#' @param term_type "fall" or "spring".
#' @return Tibble: `term`, `opens` (the next term's opening day), `group`,
#'   `students`, `returned`, `return_pct`, `total` (the term's students who
#'   could come back) and `share_pct` (the group's share of them); terms
#'   with no student left out.
holds_term_rows <- function(payload, term_type) {
  r <- payload$return
  r$by_term %>%
    dplyr::filter(.data$term_type == !!term_type) %>%
    dplyr::mutate(total = sum(students), .by = term) %>%
    dplyr::filter(total > 0L) %>%
    dplyr::mutate(share_pct = 100 * students / total) %>%
    dplyr::left_join(dplyr::select(r$population$opens, term, opens), by = "term") %>%
    dplyr::select(term, opens, group, students, returned, return_pct, total, share_pct) %>%
    dplyr::arrange(term, group)
}

#' One row per term, a cell per group
#'
#' @param rows holds_term_rows() output.
#' @param measure "share" (the group's students and their share of the
#'   term's) or "return" (how many of the group came back, of how many).
#' @return Data frame: `term` (its label), `opens` (the date as text),
#'   `total`, and one character column per group, newest term first.
holds_term_table <- function(rows, measure = c("share", "return")) {
  measure <- match.arg(measure)
  cells <- rows %>%
    dplyr::mutate(cell = if (measure == "share") {
      paste0(fmt_count(students), " · ", .holds_pct(share_pct))
    } else {
      ifelse(students > 0L, paste0(fmt_count(returned), " of ", fmt_count(students), " · ",
                                   .holds_pct(return_pct)), "—")
    }) %>%
    dplyr::select(term, opens, total, group, cell) %>%
    tidyr::pivot_wider(names_from = group, values_from = cell) %>%
    dplyr::arrange(dplyr::desc(term))
  data.frame(term = fmt_term(cells$term), opens = format(cells$opens, "%Y-%m-%d"), total = cells$total,
             cells[CEDAR_HOLD_GROUPS], stringsAsFactors = FALSE, check.names = FALSE)
}

#' Each group's trend within one term type
#'
#' @param payload build_holds_leaving() output.
#' @param term_type "fall" or "spring".
#' @return Tibble, one row per group with terms: `group`, `n_terms`,
#'   `first_term`, `first_pct`, `last_term`, `last_pct`, `pooled_pct`,
#'   `slope` (points a year), `resid_sd` (how far the terms typically sit from
#'   the fitted line, in points; NA under four terms), `direction`
#'   (compute_rate_trend()'s), `verdict` (trend_verdict(): a line with no trend
#'   read as steady or up and down) and `trend` (the verdict's words).
holds_trend_rows <- function(payload, term_type) {
  payload$return$trend %>%
    dplyr::filter(.data$term_type == !!term_type) %>%
    dplyr::mutate(verdict = trend_verdict(direction, resid_sd), trend = holds_trend_words(verdict)) %>%
    dplyr::select(group, n_terms, first_term, first_pct, last_term, last_pct, pooled_pct, slope, resid_sd,
                  direction, verdict, trend) %>%
    dplyr::arrange(group)
}

# A trend_verdict() in the chart's words (CEDAR_TREND_WORDS), opening a cell.
holds_trend_words <- function(verdict) {
  words <- unname(CEDAR_TREND_WORDS[verdict])
  paste0(toupper(substr(words, 1L, 1L)), substring(words, 2L))
}

#' One row per office that placed a hold in force on an opening day
#'
#' A student-term is under the first group its holds from the office meet,
#' and under every office whose hold it had.
#'
#' @param payload build_holds_leaving() output.
#' @param measure "students" (how many, every term read together) or
#'   "return" (how many of them came back, of how many).
#' @return Data frame: `office` (its name, or "No office recorded"), `codes`
#'   (its codes in force), `held` (its students with a hold that stops
#'   registering, the order of the rows), and one character column per held
#'   group.
holds_office_table <- function(payload, measure = c("students", "return")) {
  measure <- match.arg(measure)
  bo <- payload$return$by_office %>%
    dplyr::mutate(office = dplyr::coalesce(origin_office, "No office recorded"), group = as.character(group))
  if (nrow(bo) == 0L) {
    return(data.frame(office = character(), codes = character(), held = integer(),
                      stats::setNames(rep(list(character()), length(.holds_held_groups)), .holds_held_groups),
                      stringsAsFactors = FALSE))
  }
  offices <- bo %>%
    dplyr::summarize(held = sum(students[group == "blocking"]), total = sum(students),
                     codes = paste(sort(unique(unlist(strsplit(codes, ", ", fixed = TRUE)))), collapse = ", "),
                     .by = c(origin_office_code, office)) %>%
    dplyr::arrange(dplyr::desc(held), dplyr::desc(total), office)
  cell <- if (measure == "students") fmt_count(bo$students) else {
    paste0(fmt_count(bo$returned), " of ", fmt_count(bo$students), " · ", .holds_pct(bo$return_pct))
  }
  wide <- dplyr::mutate(bo, cell = cell) %>%
    dplyr::select(origin_office_code, office, group, cell) %>%
    tidyr::pivot_wider(names_from = group, values_from = cell)
  for (g in setdiff(.holds_held_groups, names(wide))) wide[[g]] <- NA_character_
  out <- dplyr::left_join(offices, wide, by = c("origin_office_code", "office"))
  out[.holds_held_groups] <- lapply(out[.holds_held_groups], function(x) dplyr::coalesce(x, "—"))
  data.frame(out[c("office", "codes", "held", .holds_held_groups)], stringsAsFactors = FALSE)
}

#' One row per code in force on an opening day, with what it did
#'
#' @param payload build_holds_leaving() output.
#' @return Tibble: `hold_code`, `hold` (the file's name; NA for a code it
#'   does not list), `stops` (Yes, No, Not decided, Not in the file),
#'   `kind`, `students`, `returned`, `return_pct`, and for a code that stops
#'   registering, `registered` (its students who came back with a
#'   registration date) and `while_in_force_pct` (the share of them who
#'   registered before it ended); most students first.
holds_code_rows <- function(payload) {
  payload$return$by_code %>%
    dplyr::mutate(stops = hold_decision_label(status, blocks_registration)) %>%
    dplyr::left_join(payload$names, by = "hold_code") %>%
    dplyr::left_join(dplyr::select(payload$clearing$by_code, hold_code, registered = students, while_in_force_pct),
                     by = "hold_code") %>%
    dplyr::select(hold_code, hold, stops, kind, students, returned, return_pct, registered, while_in_force_pct) %>%
    dplyr::arrange(dplyr::desc(students), hold_code)
}

#' Who withdrew from every course: a row per group, and when its hold began
#'
#' @param payload build_holds_leaving() output.
#' @return Data frame, one row per group: `group`, `students`, `returned`,
#'   `return_pct`, then when the hold began against the days the student
#'   withdrew: `before`, `during` and `after`, each the students and their
#'   share of the group's students with a dated withdrawal as one cell, and
#'   `undated`, the students whose withdrawals carry no date. A dash where
#'   there is nothing to set against a withdrawal: the row with no hold, and
#'   a group none of whose students has a dated withdrawal.
holds_withdrew_rows <- function(payload) {
  timing <- payload$return$withdrew_timing
  if (is.null(timing)) {
    stop("[holds-leaving-view.R] holds_withdrew_rows(): the payload has no withdrew_timing; ",
         "get_holds_return() was not given the withdrawal days.", call. = FALSE)
  }
  n <- tidyr::pivot_wider(dplyr::mutate(timing, group = as.character(group)), names_from = when,
                          values_from = students)
  dated <- n$before + n$during + n$after
  cell <- function(x) ifelse(dated > 0L, paste0(fmt_count(x), " · ", .holds_pct(100 * x / dated)), "—")
  cells <- data.frame(group = n$group, before = cell(n$before), during = cell(n$during), after = cell(n$after),
                      undated = n$undated, stringsAsFactors = FALSE)
  w <- payload$return$withdrew_all
  out <- dplyr::left_join(data.frame(group = as.character(w$group), students = w$students, returned = w$returned,
                                     return_pct = w$return_pct, stringsAsFactors = FALSE),
                          cells, by = "group")
  timed <- c("before", "during", "after")
  out[timed] <- lapply(out[timed], function(x) dplyr::coalesce(x, "—"))
  out$group <- factor(out$group, levels = CEDAR_HOLD_GROUPS)
  out
}

#' A within-cell comparison as a finding: its two rates and their arithmetic
#'
#' @param band One of the payload's `return$bands$blocking` or
#'   `$not_blocking` (standardize_rate() output).
#' @return A list: `compared` (FALSE when no cell had enough students with
#'   no hold), `actual`, `expected` (each as "67.8%"), `gap` (points, signed,
#'   as "-21.0 points"), the gap as a card leads with it (`gap_figure`, with a
#'   minus sign, and `reading`, what it says: "came back less often than"),
#'   `meters` (the two rates for cedar_meter_list(); NULL when not compared)
#'   and `arithmetic` (the sentence that says how it was built).
holds_band_finding <- function(band) {
  if (band$n_focal_covered == 0L) {
    return(list(compared = FALSE, actual = NA_character_, expected = NA_character_, gap = NA_character_,
                gap_figure = NA_character_, reading = NA_character_, meters = NULL,
                arithmetic = paste0("No cell had ", band$min_band_n, " students with no hold to compare against.")))
  }
  cells <- length(band$bands_used)
  gap <- sprintf("%+.1f points", band$actual_pct - band$expected_pct)
  # Read from the figure as shown, so a gap that rounds to nothing says so.
  shown <- as.numeric(sub(" points$", "", gap))
  list(
    compared = TRUE, actual = .holds_pct(band$actual_pct), expected = .holds_pct(band$expected_pct),
    gap = gap,
    gap_figure = sub("^-", "\u2212", gap),
    reading = if (shown < 0) "came back less often than" else if (shown > 0) "came back more often than"
              else "came back as often as",
    meters = data.frame(label = c("Students with these holds", "Students with no hold, alike in GPA and credits"),
                        share = c(band$actual_pct, band$expected_pct) / 100,
                        text = "came back", stringsAsFactors = FALSE),
    arithmetic = paste0(
      fmt_count(band$n_focal_covered), if (band$n_focal_covered == 1L) " student" else " students",
      " in ", fmt_count(cells), if (cells == 1L) " cell" else " cells",
      " of GPA and credits entering the term. The rate expected of them is each cell's rate among students with ",
      "no hold, weighted by how many of them are in it.",
      if (band$n_focal_left_out > 0L) paste0(
        " ", fmt_count(band$n_focal_left_out), if (band$n_focal_left_out == 1L) " more was" else " more were",
        " in cells with fewer than ", band$min_band_n, " students with no hold, and ",
        if (band$n_focal_left_out == 1L) "is" else "are", " not compared.") else ""))
}

# The groups the comparison among students alike reads: no hold, and the two
# held groups set against it.
.holds_band_groups <- c("none", "blocking", "not_blocking")

# A cell as a row names it: "GPA below 2.5 · 30 to 59 credits".
.holds_cell_label <- function(gpa_band, credit_band) {
  gpa <- as.character(gpa_band)
  credit <- as.character(credit_band)
  paste0(ifelse(gpa == HOLDS_NO_GPA_BAND, "No GPA yet", paste("GPA", gpa)), " \u00b7 ",
         ifelse(credit == "not on record", "credits not on record", paste(tolower(credit), "credits")))
}

#' Each GPA and credit cell's return rates, the held groups beside no hold
#'
#' The cells the comparison among students alike is built from, one row per
#' cell holding a student of the three groups. A group's rate in a cell needs
#' the comparison's floor of students (`min_band_n`), the same for every
#' group: under it the rate is NA and the count stays. A gap needs both rates.
#' The cards' gap is these cells' gaps weighed by the held students in each,
#' and also reads cells with fewer held students than the floor.
#'
#' @param payload build_holds_leaving() output.
#' @return Tibble in band order: `gpa_band`, `credit_band`, `cell` (both, as
#'   a row names it), `drawn` (the chart has a mark there: no hold, or a hold
#'   that stops registering, has a rate), and for `none`,
#'   `blocking` and `not_blocking` each `<group>_n` (students), `<group>_pct`
#'   (came back, 0-100; NA under the floor), `<group>_lo` and `<group>_hi`
#'   (how far chance alone could move that rate, rate_chance_range(); NA with
#'   the rate), and `blocking_gap`, `not_blocking_gap` (points against no
#'   hold). Attribute `min_n`, the floor.
holds_band_rows <- function(payload) {
  b <- payload$return$bands
  floor_n <- b$blocking$min_band_n
  cells <- b$cells[as.character(b$cells$group) %in% .holds_band_groups, , drop = FALSE]
  out <- dplyr::distinct(cells, gpa_band, credit_band) %>%
    dplyr::arrange(gpa_band, credit_band)
  for (g in .holds_band_groups) {
    one <- cells[as.character(cells$group) == g, , drop = FALSE]
    range <- rate_chance_range(one$n_events, one$n)
    shown <- one$n >= floor_n
    one <- tibble::tibble(gpa_band = one$gpa_band, credit_band = one$credit_band, n = one$n,
                          pct = ifelse(shown, 100 * one$n_events / one$n, NA_real_),
                          lo = ifelse(shown, range$lo, NA_real_), hi = ifelse(shown, range$hi, NA_real_))
    names(one)[3:6] <- paste0(g, c("_n", "_pct", "_lo", "_hi"))
    out <- dplyr::left_join(out, one, by = c("gpa_band", "credit_band"))
    out[[paste0(g, "_n")]] <- dplyr::coalesce(out[[paste0(g, "_n")]], 0L)
  }
  out <- out %>%
    dplyr::mutate(cell = .holds_cell_label(gpa_band, credit_band),
                  drawn = !is.na(none_pct) | !is.na(blocking_pct),
                  blocking_gap = blocking_pct - none_pct,
                  not_blocking_gap = not_blocking_pct - none_pct) %>%
    dplyr::relocate(cell, drawn, .after = credit_band) %>%
    dplyr::relocate(blocking_gap, .after = blocking_hi)
  attr(out, "min_n") <- floor_n
  out
}

#' How soon one group's students registered once their hold ended, as parts
#'
#' @param payload build_holds_leaving() output.
#' @param group "blocking" or "step".
#' @return A list: `parts` (cedar_segment_figure()'s `n`, `tone`, `label`,
#'   `detail`, without the students with no registration date), `n_dated`,
#'   `n_no_date`, `n_soon` (registered within a week of the end, or the
#'   same or next day), `soon_pct` (of `n_dated`; NA with none) and
#'   `n_while_on` (registered while it was still in force).
holds_clearing_parts <- function(payload, group) {
  t <- payload$clearing$timing
  t <- t[as.character(t$group) == group, , drop = FALSE]
  n_of <- function(b) sum(t$students[as.character(t$band) == b])
  bands <- setdiff(names(CEDAR_HOLD_CLEARING_BANDS), "no_date")
  tones <- c(while_in_force = "warning", same_or_next = "success", within_week = "info",
             within_month = "neutral", later = "muted")
  parts <- tibble::tibble(n = vapply(bands, n_of, integer(1), USE.NAMES = FALSE), tone = unname(tones[bands]),
                          label = unname(CEDAR_HOLD_CLEARING_BANDS[bands]), detail = NA_character_)
  n_soon <- n_of("same_or_next") + n_of("within_week")
  n_dated <- sum(parts$n)
  list(parts = parts, n_dated = n_dated, n_no_date = n_of("no_date"), n_soon = n_soon,
       soon_pct = if (n_dated > 0L) 100 * n_soon / n_dated else NA_real_, n_while_on = n_of("while_in_force"))
}

#' Days from the opening day to registering, for each group's students who
#' came back
#'
#' @param payload build_holds_leaving() output.
#' @return Tibble: `group`, `students` (came back), `dated` (with a
#'   registration date) and `median_days`.
holds_opening_delay_rows <- function(payload) {
  dplyr::select(payload$clearing$from_opening, group, students, dated, median_days)
}

# ── Plots ────────────────────────────────────────────────────────────────────

.holds_term_axis <- function(rows) {
  labels <- fmt_term(sort(unique(rows$term)))
  list(title = "", type = "category", categoryorder = "array", categoryarray = labels)
}

#' Each term's students by what stood in their way on the opening day
#'
#' A stacked bar per term, one colour per group, the share of the term's
#' students who could come back; each segment's count and share on hover.
#'
#' @param rows holds_term_rows() output.
plot_holds_opening <- function(rows) {
  p <- plotly::plot_ly()
  for (g in CEDAR_HOLD_GROUPS) {
    s <- rows[as.character(rows$group) == g, , drop = FALSE]
    if (nrow(s) == 0L) next
    p <- plotly::add_trace(
      p, x = fmt_term(s$term), y = s$share_pct, type = "bar", name = unname(CEDAR_HOLD_GROUP_SHORT[[g]]),
      marker = list(color = HOLDS_GROUP_COLORS[[g]]),
      hovertext = paste0(fmt_term(s$term), "<br>", unname(CEDAR_HOLD_GROUP_SHORT[[g]]), ": ",
                         fmt_count(s$students), " of ", fmt_count(s$total), " · ", .holds_pct(s$share_pct)),
      hoverinfo = "text", textposition = "none")
  }
  plotly::layout(p, barmode = "stack", bargap = 0.35, xaxis = .holds_term_axis(rows),
                 yaxis = list(title = "Share of the term's students", ticksuffix = "%", range = c(0, 100)),
                 legend = list(orientation = "h", y = -0.15))
}

#' Each group's return rate, term by term
#'
#' One line per group in its colour; a group's term with no student is not
#' drawn. Each point's counts on hover. A line's legend name carries its trend
#' verdict, so the chart says what the line is doing and no table under it has
#' to.
#'
#' @param rows holds_term_rows() output.
#' @param trend holds_trend_rows() output for the same term type.
plot_holds_return <- function(rows, trend) {
  missing <- setdiff(c("group", "verdict"), names(trend))
  if (length(missing)) {
    stop("[holds-leaving-view.R] plot_holds_return(): trend lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  rows <- rows[rows$students > 0L, , drop = FALSE]
  verdicts <- stats::setNames(trend$verdict, as.character(trend$group))
  p <- plotly::plot_ly()
  for (g in CEDAR_HOLD_GROUPS) {
    s <- rows[as.character(rows$group) == g, , drop = FALSE]
    if (nrow(s) == 0L) next
    p <- plotly::add_trace(
      p, x = fmt_term(s$term), y = s$return_pct, type = "scatter", mode = "lines+markers",
      name = trend_legend_name(unname(CEDAR_HOLD_GROUP_SHORT[[g]]), unname(verdicts[g])),
      line = list(color = HOLDS_GROUP_COLORS[[g]], width = 2), marker = list(color = HOLDS_GROUP_COLORS[[g]], size = 8),
      hovertext = paste0(fmt_term(s$term), "<br>", unname(CEDAR_HOLD_GROUP_SHORT[[g]]), ": ",
                         fmt_count(s$returned), " of ", fmt_count(s$students), " came back · ",
                         .holds_pct(s$return_pct)),
      hoverinfo = "text")
  }
  plotly::layout(p, xaxis = .holds_term_axis(rows),
                 yaxis = list(title = "Came back the next regular term", ticksuffix = "%",
                              range = c(max(0, min(rows$return_pct, na.rm = TRUE) - 8), 100)),
                 legend = list(orientation = "h", y = -0.15))
}

#' Each cell's return rates on one line: no hold, and a hold that stops
#' registering
#'
#' A row per cell where either has a rate, top to bottom in band order, and a
#' mark for each. The pale band behind a mark is how far chance alone could
#' move it (wide for a group of few students); a thin line joins the two
#' marks, and that gap, in points, is written at the right. Students whose
#' only holds stop nothing are too few in a cell to draw: their rates are in
#' holds_band_rows(), for the table.
#'
#' @param rows holds_band_rows() output.
plot_holds_bands <- function(rows) {
  groups <- c("none", "blocking")
  need <- c("cell", "blocking_gap", paste0(rep(groups, each = 4L), c("_n", "_pct", "_lo", "_hi")))
  missing <- setdiff(need, names(rows))
  if (length(missing)) {
    stop("[holds-leaving-view.R] plot_holds_bands(): rows lack ", paste(missing, collapse = ", "), call. = FALSE)
  }
  rows <- rows[!is.na(rows$none_pct) | !is.na(rows$blocking_pct), , drop = FALSE]
  joined <- rows[!is.na(rows$blocking_gap), , drop = FALSE]
  p <- plotly::plot_ly()
  if (nrow(joined) > 0L) {
    p <- plotly::add_trace(
      p, x = as.vector(rbind(joined$none_pct, joined$blocking_pct, NA_real_)),
      y = as.vector(rbind(joined$cell, joined$cell, NA_character_)), type = "scatter", mode = "lines",
      line = list(color = unname(CEDAR_SEMANTIC_COLORS[["reference"]]), width = 1.5),
      hoverinfo = "skip", showlegend = FALSE)
  }
  for (g in groups) {
    col <- function(suffix) rows[[paste0(g, suffix)]]
    s <- !is.na(col("_pct"))
    if (!any(s)) next
    short <- unname(CEDAR_HOLD_GROUP_SHORT[[g]])
    p <- plotly::add_trace(
      p, x = col("_pct")[s], y = rows$cell[s], type = "scatter", mode = "markers", name = short,
      marker = list(color = HOLDS_GROUP_COLORS[[g]], size = 11),
      error_x = list(type = "data", symmetric = FALSE, array = (col("_hi") - col("_pct"))[s],
                     arrayminus = (col("_pct") - col("_lo"))[s],
                     color = plotly::toRGB(HOLDS_GROUP_COLORS[[g]], alpha = 0.3), thickness = 7, width = 0),
      hovertext = paste0(rows$cell[s], "<br>", short, ": ", .holds_pct(col("_pct")[s]), " of ",
                         fmt_count(col("_n")[s]), " came back<br>Chance alone could put it between ",
                         sprintf("%.0f", col("_lo")[s]), " and ", sprintf("%.0f%%", col("_hi")[s])),
      hoverinfo = "text")
  }
  gaps <- lapply(seq_len(nrow(joined)), function(i) list(
    x = 1, xref = "paper", xanchor = "left", xshift = 8, y = joined$cell[[i]], yref = "y", showarrow = FALSE,
    text = sub("^-", "\u2212", sprintf("%+.1f", joined$blocking_gap[[i]]))))
  heading <- list(list(x = 1, xref = "paper", xanchor = "left", xshift = 8, y = 1, yref = "paper", yanchor = "bottom",
                       showarrow = FALSE, text = "Gap, points"))
  low <- min(c(rows$none_lo, rows$blocking_lo), na.rm = TRUE)
  plotly::layout(p,
                 xaxis = list(title = "Came back the next regular term", ticksuffix = "%",
                              range = c(max(0, low - 3), 101)),
                 yaxis = list(title = "", categoryorder = "array", categoryarray = rev(rows$cell), automargin = TRUE),
                 annotations = c(heading, gaps), margin = list(r = 90, t = 30),
                 legend = list(orientation = "h", y = -0.12))
}
