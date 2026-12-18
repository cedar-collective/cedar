# What the Courses > Drops page draws, from build_drops()'s payload
#
# Plot-prep and table shaping for the page's sections, and their method text.
# Nothing here reads a table or recounts: every number is the payload's
# (get_drop_term_series()), shaped for a chart line, a card or a table, and
# rounded only by the page's display.
#
# Two measures, each on its own denominator:
#   early  early drops, of every registration
#   late   late withdrawals, of the students at census
#
# At a Glance draws each measure's line term by term, a term in progress as a
# point of its own, "so far", so its partial count is never read as a fall.
# Where draws the same rate a line per group (college, course level, section
# length, campus) beside every course in scope, the term in progress left out.
#
# Exported functions:
#   DROPS_MEASURES, DROPS_EVERY_COURSE
#   describe_drops_scope(payload, edges)
#   prepare_drops_glance_plot_data(payload, measure), drops_glance_takeaway(payload, measure),
#   drops_glance_table(payload, measure), drops_in_progress_labels(payload)
#   prepare_drops_where_plot_data(payload, by, measure), drops_where_takeaway(payload, by, measure),
#   drops_where_table(payload, by), drops_where_range(payload, measure)
#   drops_method_notes(payload, section, by)
#
# Depends on: rate_lines_takeaway() (features/dfw-dashboard-view.R),
#             term_axis_factor(), fmt_term() (trunk/utils.R), fmt_count(),
#             shared_axis_range() (trunk/display-format.R),
#             method_trend_words() (trunk/definitions.R), trend_verdict(),
#             CEDAR_TREND_WORDS (lists/trend_words.R)

#' The two measures: what each counts, out of what, and how the page names it.
DROPS_MEASURES <- list(
  early = list(rate = "early_pct", k = "early_drops", n = "registrations", line = "Dropped early",
               of = "registrations", y_title = "Share of registrations"),
  late = list(rate = "late_pct", k = "late_withdrawals", n = "at_census", line = "Withdrew late",
              of = "students at census", y_title = "Share of students at census"))

#' The dotted line every group is set against on Where.
DROPS_EVERY_COURSE <- "Every course"

# Which groups Where draws: those holding this share of the latest complete
# term's denominator, the largest at most this many. The table has them all.
DROPS_CHART_MIN_SHARE <- 0.05
DROPS_CHART_MAX_LINES <- 6L

.drops_check <- function(payload) {
  if (is.null(payload$overall) || is.null(payload$by) || is.null(payload$meta)) {
    stop("[drops-view.R] pass build_drops() output.", call. = FALSE)
  }
}
.drops_measure <- function(measure) {
  if (length(measure) != 1L || !measure %in% names(DROPS_MEASURES)) {
    stop("[drops-view.R] measure is one of ", paste(names(DROPS_MEASURES), collapse = ", "), ".", call. = FALSE)
  }
  DROPS_MEASURES[[measure]]
}
.drops_by <- function(payload, by) {
  if (length(by) != 1L || !by %in% DROPS_BY) {
    stop("[drops-view.R] by is one of ", paste(DROPS_BY, collapse = ", "), ".", call. = FALSE)
  }
  payload$by[[by]]
}
.drops_by_name <- function(by) tolower(names(DROPS_BY)[DROPS_BY == by])

# One point's hover: the line, the term, the rate and the count behind it.
.drops_hover <- function(line, term_label, pct, k, n, of) {
  paste0(line, ", ", term_label, "<br>", sprintf("%.1f%%", pct), ": ", fmt_count(k), " of ", fmt_count(n), " ", of)
}

#' The facts of the page's scope, for its scope bar
#'
#' @param payload build_drops() output.
#' @param edges The data edges, for the term in progress and the last graded term.
#' @return A named list of character vectors, in display order.
describe_drops_scope <- function(payload, edges) {
  .drops_check(payload)
  m <- payload$meta
  t <- payload$overall$terms
  n <- nrow(t)
  read <- paste0(fmt_term(t$term[[1]]), if (n > 1L) paste0(" to ", fmt_term(t$term[[n]])),
                 " (", n, " ", m$term_type, " term", if (n != 1L) "s", ")")
  c(list(Campus = if (length(m$campus)) paste(m$campus, collapse = ", ") else "every campus",
         `Terms read` = read,
         Registrations = fmt_count(sum(t$registrations))),
    cedar_scope_time_facts(cedar_in_progress_terms(edges), edges))
}

#' One measure term by term, for At a Glance
#'
#' @param payload build_drops() output.
#' @param measure "early" or "late".
#' @return plot_rate_lines()'s rows: the measure's line over the complete
#'   terms, and a term in progress as a line of its own ("Fall 2026 so far"),
#'   each with `term`, `pct`, `k`, `n` and `hover`.
prepare_drops_glance_plot_data <- function(payload, measure) {
  .drops_check(payload)
  m <- .drops_measure(measure)
  t <- payload$overall$terms
  t <- t[t$shown, , drop = FALSE]
  t$line <- ifelse(t$in_progress, paste(vapply(t$term, fmt_term, character(1)), "so far"), m$line)
  rows <- tibble::tibble(line = t$line, term = t$term, pct = t[[m$rate]], k = t[[m$k]], n = t[[m$n]],
                         everyone = FALSE)
  rows$line <- factor(rows$line, levels = unique(c(m$line, rows$line)))
  rows$term_label <- term_axis_factor(rows$term)
  rows$hover <- .drops_hover(as.character(rows$line), as.character(rows$term_label), rows$pct, rows$k, rows$n, m$of)
  rows[order(rows$line, rows$term), , drop = FALSE]
}

#' The axis labels of the terms in progress At a Glance draws, to shade them
#'
#' @param payload build_drops() output.
#' @return Character: mark_plotly_terms()'s `term_labels`.
drops_in_progress_labels <- function(payload) {
  .drops_check(payload)
  t <- payload$overall$terms
  as.character(term_axis_factor(t$term[t$in_progress & t$shown]))
}

#' At a Glance's one figure: the measure in the latest complete term
#'
#' @param payload build_drops() output.
#' @param measure "early" or "late".
#' @return rate_lines_takeaway()'s list, or NULL when no complete term is drawn.
drops_glance_takeaway <- function(payload, measure) {
  m <- .drops_measure(measure)
  rate_lines_takeaway(prepare_drops_glance_plot_data(payload, measure), "figure", reading = m$line,
                      lines = m$line, of = m$of)
}

#' The table behind At a Glance's chart
#'
#' @param payload build_drops() output.
#' @param measure "early" or "late".
#' @return One row per term read, newest first: `term` (its name, "so far"
#'   for a term in progress), `n` (the denominator), `k` (the count),
#'   `share` (0 to 1).
drops_glance_table <- function(payload, measure) {
  .drops_check(payload)
  m <- .drops_measure(measure)
  t <- payload$overall$terms
  t <- t[order(-t$term), , drop = FALSE]
  tibble::tibble(term = paste0(vapply(t$term, fmt_term, character(1)), ifelse(t$in_progress, ", so far", "")),
                 n = t[[m$n]], k = t[[m$k]], share = t[[m$rate]] / 100)
}

# The groups Where draws for one grouping: the largest in the latest complete
# term, by the measure's denominator, never one whose value is not known.
.drops_where_groups <- function(payload, by, measure) {
  m <- .drops_measure(measure)
  s <- .drops_by(payload, by)$terms
  s <- s[s$in_trend, , drop = FALSE]
  if (nrow(s) == 0L) return(character(0))
  latest <- s[s$term == max(s$term), , drop = FALSE]  # MAX-TERM-OK: the grouping's own latest complete term, to pick its lines
  latest$label <- drops_group_label(payload, by, latest[[by]])
  latest <- latest[!latest$label %in% c("Not known", CEDAR_SECTION_FORMAT_NOT_CLASSIFIED), , drop = FALSE]
  share <- latest[[m$n]] / sum(latest[[m$n]])
  latest <- latest[share >= DROPS_CHART_MIN_SHARE, , drop = FALSE]
  utils::head(latest$label[order(-latest[[m$n]])], DROPS_CHART_MAX_LINES)
}

#' One measure a line per group, beside every course, for Where
#'
#' @param payload build_drops() output.
#' @param by A `DROPS_BY` value.
#' @param measure "early" or "late".
#' @return plot_rate_lines()'s rows: the groups drawn (the largest first),
#'   then every course in scope dotted, over the complete terms each has at
#'   the floor; each with `term`, `pct`, `k`, `n` and `hover`.
prepare_drops_where_plot_data <- function(payload, by, measure) {
  m <- .drops_measure(measure)
  groups <- .drops_where_groups(payload, by, measure)
  s <- .drops_by(payload, by)$terms
  s$line <- drops_group_label(payload, by, s[[by]])
  s <- s[s$in_trend & s$line %in% groups, , drop = FALSE]
  o <- payload$overall$terms
  o <- o[o$in_trend, , drop = FALSE]
  o$line <- rep(DROPS_EVERY_COURSE, nrow(o))
  t <- dplyr::bind_rows(s[c("line", "term", m$rate, m$k, m$n)], o[c("line", "term", m$rate, m$k, m$n)])
  rows <- tibble::tibble(line = factor(t$line, levels = c(groups, DROPS_EVERY_COURSE)), term = t$term,
                         pct = t[[m$rate]], k = t[[m$k]], n = t[[m$n]])
  rows$everyone <- rows$line == DROPS_EVERY_COURSE
  rows$term_label <- term_axis_factor(rows$term)
  rows$hover <- .drops_hover(as.character(rows$line), as.character(rows$term_label), rows$pct, rows$k, rows$n, m$of)
  rows[order(rows$line, rows$term), , drop = FALSE]
}

#' Where's one figure: the group drawn with the highest rate, against every course
#'
#' @param payload build_drops() output.
#' @param by A `DROPS_BY` value.
#' @param measure "early" or "late".
#' @return rate_lines_takeaway()'s gap list, in the latest complete term the
#'   group and every course both have; NULL when no group is drawn.
drops_where_takeaway <- function(payload, by, measure) {
  m <- .drops_measure(measure)
  rows <- prepare_drops_where_plot_data(payload, by, measure)
  groups <- rows[!rows$everyone, , drop = FALSE]
  if (nrow(groups) == 0L) return(NULL)
  latest <- groups[groups$term == max(groups$term), , drop = FALSE]  # MAX-TERM-OK: the latest complete term drawn, for the chart's own figure
  top <- as.character(latest$line[which.max(latest$pct)])
  rate_lines_takeaway(rows, "gap", reading = tolower(m$line), lines = c(top, DROPS_EVERY_COURSE))
}

#' Every group in the latest complete term, and each share's trend, behind Where's charts
#'
#' @param payload build_drops() output.
#' @param by A `DROPS_BY` value.
#' @return list(`term`: the latest complete term; `rows`: every course
#'   first, then one row per group, the largest at census first: `group`,
#'   the two measures' counts and shares that term (`registrations`,
#'   `early_drops`, `early_share`, `at_census`, `late_withdrawals`,
#'   `late_share`; shares 0 to 1, NA under the floor of students at census;
#'   counts NA for a group with no registration that term) and each share's
#'   trend over the complete terms in words (`early_trend`, `late_trend`:
#'   CEDAR_TREND_WORDS over trend_verdict()). NULL when no term is complete.
drops_where_table <- function(payload, by) {
  s <- .drops_by(payload, by)
  o <- payload$overall
  complete <- o$terms$term[!o$terms$in_progress]
  if (length(complete) == 0L) return(NULL)
  term <- max(complete)  # MAX-TERM-OK: the series' own latest complete term, for its table
  words <- function(trend, groups) {
    at <- if (is.null(groups)) rep(1L, max(nrow(trend), 1L)) else match(groups, as.character(trend[[by]]))
    if (nrow(trend) == 0L) at <- rep(NA_integer_, length(at))
    verdict <- trend_verdict(trend$direction[at], trend$resid_sd[at])
    verdict[is.na(verdict)] <- "too_few_terms"
    unname(CEDAR_TREND_WORDS[verdict])
  }
  one <- function(t) {
    tibble::tibble(registrations = t$registrations, early_drops = t$early_drops,
                   early_share = ifelse(t$shown, t$early_pct / 100, NA_real_),
                   at_census = t$at_census, late_withdrawals = t$late_withdrawals,
                   late_share = ifelse(t$shown, t$late_pct / 100, NA_real_))
  }
  every <- o$terms[o$terms$term == term, , drop = FALSE]
  groups <- unique(as.character(s$terms[[by]]))
  latest <- s$terms[s$terms$term == term, , drop = FALSE]
  latest <- latest[match(groups, as.character(latest[[by]])), , drop = FALSE]
  rows <- dplyr::bind_rows(
    dplyr::bind_cols(tibble::tibble(group = DROPS_EVERY_COURSE), one(every),
                     tibble::tibble(early_trend = words(o$trend$early, NULL), late_trend = words(o$trend$late, NULL))),
    dplyr::bind_cols(tibble::tibble(group = drops_group_label(payload, by, groups)), one(latest),
                     tibble::tibble(early_trend = words(s$trend$early, groups), late_trend = words(s$trend$late, groups))))
  every_row <- rows[1L, , drop = FALSE]
  rest <- rows[-1L, , drop = FALSE]
  rest <- rest[order(-dplyr::coalesce(rest$at_census, 0), rest$group), , drop = FALSE]
  list(term = term, rows = dplyr::bind_rows(every_row, rest)[c(
    "group", "registrations", "early_drops", "early_share", "early_trend",
    "at_census", "late_withdrawals", "late_share", "late_trend")])
}

#' One scale for a measure's Where chart, across every grouping its switch offers
#'
#' @param payload build_drops() output.
#' @param measure "early" or "late".
#' @return shared_axis_range()'s c(low, high), in percent.
drops_where_range <- function(payload, measure) {
  values <- unlist(lapply(unname(DROPS_BY), function(by) prepare_drops_where_plot_data(payload, by, measure)$pct))
  shared_axis_range(values, low = 0, limits = c(0, 100))
}

#' What a section's "How this is counted" says, for this view
#'
#' @param payload build_drops() output.
#' @param section "early", "late" or "where".
#' @param by Where's grouping (a `DROPS_BY` value); read by "where" only.
#' @return cedar_method_notes()'s arguments, as a list.
drops_method_notes <- function(payload, section, by = NULL) {
  .drops_check(payload)
  m <- payload$meta
  t <- payload$overall$terms
  campus <- if (length(m$campus)) paste(m$campus, collapse = " and ") else "every campus"
  terms <- paste0(fmt_term(t$term[[1]]), " to ", fmt_term(t$term[[nrow(t)]]), ", ", m$term_type, " terms only")
  registrations <- paste0(
    "We start with the class list for every course taught at ", campus, ", ", terms, ". ",
    "A registration is one student in one course in one term. A student who changed sections of a course is counted ",
    "once, in the section they kept, so changing sections is not a drop. Students who were only on a waitlist are not counted.")
  census <- paste(
    "The students at census are those still in a course on the 15th day of class:",
    "everyone still registered, plus everyone who withdrew after the drop deadline.")
  early <- paste(
    "An early drop is a course dropped before the drop deadline. It leaves no grade on the record.",
    "The share is a term's early drops divided by all its registrations, the early drops included.")
  late <- paste(
    "A late withdrawal is a course withdrawn from after the drop deadline. It leaves a W, counts as a DFW, and its",
    "credits count as attempted. The share is a term's late withdrawals divided by its students at census.")
  in_progress <- t$term[t$in_progress]
  so_far <- if (length(in_progress)) paste0(
    fmt_term(in_progress), " has not ended, so its drops are counted so far, from the latest class list. ",
    "Students drop and withdraw until a term ends, so it is drawn on its own and left out of the trend.")
  schedule <- if (m$schedule_only > 0L) paste0(
    fmt_count(m$schedule_only), " courses the schedule lists for these terms have no class list, so no registration ",
    "is known for them. They are left out rather than counted as having no drops.")
  caution <- "The class list records that a student dropped a course, not why they did."
  glance_trend <- paste("Whether the share is rising or falling over the complete terms is in the Every course row",
                        "of the table under Where They Drop.")
  current <- paste0("Drops and withdrawals are complete through ", fmt_term(m$complete_edge),
                    ", the latest term with grades, since a term with grades has ended.")
  switch(section,
    early = list(start = registrations, count = early, compare = glance_trend,
                 left_out = c(so_far, schedule), caution = caution, current = current,
                 statistics = "drops#early-drops"),
    late = list(start = c(registrations, census), count = late, compare = glance_trend,
                left_out = c(so_far, schedule), caution = caution, current = current,
                statistics = "drops#late-withdrawals"),
    where = {
      name <- .drops_by_name(by)
      what <- switch(by,
        college = "A course's college is the college of the department that teaches it.",
        level = "A course's level is the one its number gives it: lower division, upper division or graduate.",
        length_format = paste(
          "A course's section length comes from the part of the term its sections are listed in: the whole term, its first",
          "or second half, the winter intersession, or a calendar of its own, such as a professional school's."),
        campus = "A course's campus is the campus that taught it.")
      list(start = c(registrations, census), count = c(early, late, what, paste0(
             "Each line is one ", name, ", and the dotted line is every course together. A ", name, " is drawn when it ",
             "holds at least ", round(100 * DROPS_CHART_MIN_SHARE), "% of the latest term's registrations or students at ",
             "census, up to the ", DROPS_CHART_MAX_LINES, " largest. The table has every one, in the latest complete term.")),
           compare = c(paste0("The figure beside each chart is the ", name, " drawn with the highest share in the latest ",
                              "complete term, set against every course, in points."),
                       method_trend_words(m$min_trend_terms, "a share"),
                       "The table gives each share's trend over the complete terms."),
           left_out = c(paste0("A term with fewer than ", m$min_term_n, " students at census is left out of a ", name,
                               "'s line, and the table shows no share for it."),
                        if (length(in_progress)) paste0(fmt_term(in_progress), " has not ended, so it is left out here."),
                        schedule),
           caution = caution, current = current, statistics = "drops#where")
    },
    stop("[drops-view.R] drops_method_notes(): section is early, late or where.", call. = FALSE))
}
