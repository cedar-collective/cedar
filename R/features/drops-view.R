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
# Which Courses lists each course in the latest complete term (get_drop_courses()):
# every course that lost a student, the most first, and the courses that lost
# more than their usual, by Regstats' screen read one way. Who Drops draws
# Where's lines a group of students to a line (class standing, first term or
# continuing, credit load, major), beside every student, through the same
# functions: a grouping names its part of the payload. Credit load is read for
# late withdrawals only (drops_by_reads()).
#
# Exported functions:
#   DROPS_MEASURES, DROPS_EVERY_COURSE, DROPS_EVERY_STUDENT, drops_by_reads(by, measure),
#   drops_group_noun(by)
#   describe_drops_scope(payload, edges)
#   prepare_drops_glance_plot_data(payload, measure), drops_glance_takeaway(payload, measure),
#   drops_glance_table(payload, measure), drops_in_progress_labels(payload)
#   prepare_drops_where_plot_data(payload, by, measure), drops_where_takeaway(payload, by, measure),
#   drops_where_table(payload, by), drops_where_range(payload, measure, bys)
#   drops_courses_table(payload), drops_usual_table(payload)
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

#' The dotted line every group is set against on Where, and on Who.
DROPS_EVERY_COURSE <- "Every course"
DROPS_EVERY_STUDENT <- "Every student"

# Which groups Where draws: those holding this share of the latest complete
# term's denominator, the largest at most this many. The table has them all.
# No major holds that share, so the majors drawn are the largest.
DROPS_CHART_MIN_SHARE <- 0.05
DROPS_CHART_MAX_LINES <- 6L
.drops_min_share <- function(by) if (by == "major") 0 else DROPS_CHART_MIN_SHARE

# The groups a chart never draws: a value not known, and a group that is no
# group of its kind (every other level's credit load). The table has them.
.drops_undrawn <- c("Not known", CEDAR_SECTION_FORMAT_NOT_CLASSIFIED, DROP_LOAD_OTHER_LEVELS)

#' Whether a grouping reads a measure
#'
#' A student's credit load is counted after their early drops, so a student
#' who dropped from 13 credits to 10 is under 12 because of the drop: credit
#' load reads late withdrawals only.
#'
#' @param by A `DROPS_BY` or `DROPS_WHO` value.
#' @param measure "early" or "late".
#' @return TRUE or FALSE.
drops_by_reads <- function(by, measure) {
  .drops_measure(measure)
  !(by == "load" && measure == "early")
}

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
  if (length(by) != 1L || !by %in% c(DROPS_BY, DROPS_WHO)) {
    stop("[drops-view.R] by is one of ", paste(c(DROPS_BY, DROPS_WHO), collapse = ", "), ".", call. = FALSE)
  }
  if (by %in% DROPS_BY) return(payload$by[[by]])
  if (is.null(payload$who)) stop("[drops-view.R] no term in this scope is complete, so no student is read.", call. = FALSE)
  payload$who$by[[by]]
}
# What a grouping's groups are set against: every course, for a grouping of
# courses; every student, over the same complete terms, for one of students.
.drops_every <- function(payload, by) {
  if (by %in% DROPS_BY) list(series = payload$overall, label = DROPS_EVERY_COURSE)
  else list(series = payload$who$overall, label = DROPS_EVERY_STUDENT)
}
.drops_by_name <- function(by) {
  groupings <- c(DROPS_BY, DROPS_WHO)
  tolower(names(groupings)[groupings == by])
}

#' What one of a grouping's groups is called in a sentence
#'
#' @param by A `DROPS_BY` or `DROPS_WHO` value.
#' @return The switch's label in lower case ("college", "course level"), or
#'   for a grouping whose label is no noun, one ("group" for first term or
#'   continuing).
drops_group_noun <- function(by) {
  if (identical(by, "first_term")) "group" else .drops_by_name(by)
}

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
  share <- latest[[m$n]] / sum(latest[[m$n]])
  latest <- latest[!latest$label %in% .drops_undrawn & share >= .drops_min_share(by), , drop = FALSE]
  utils::head(latest$label[order(-latest[[m$n]])], DROPS_CHART_MAX_LINES)
}

#' One measure a line per group, beside every course (or student), for Where and Who
#'
#' @param payload build_drops() output.
#' @param by A `DROPS_BY` or `DROPS_WHO` value.
#' @param measure "early" or "late".
#' @return plot_rate_lines()'s rows: the groups drawn (the largest first),
#'   then every course in scope dotted (every student, for a `DROPS_WHO`
#'   grouping), over the complete terms each has at the floor; each with
#'   `term`, `pct`, `k`, `n` and `hover`. No rows for a measure the grouping
#'   does not read (drops_by_reads()).
prepare_drops_where_plot_data <- function(payload, by, measure) {
  m <- .drops_measure(measure)
  every <- .drops_every(payload, by)
  groups <- if (drops_by_reads(by, measure)) .drops_where_groups(payload, by, measure) else character(0)
  s <- .drops_by(payload, by)$terms
  s$line <- drops_group_label(payload, by, s[[by]])
  s <- s[s$in_trend & s$line %in% groups, , drop = FALSE]
  o <- every$series$terms
  o <- o[o$in_trend & drops_by_reads(by, measure), , drop = FALSE]
  o$line <- rep(every$label, nrow(o))
  t <- dplyr::bind_rows(s[c("line", "term", m$rate, m$k, m$n)], o[c("line", "term", m$rate, m$k, m$n)])
  rows <- tibble::tibble(line = factor(t$line, levels = c(groups, every$label)), term = t$term,
                         pct = t[[m$rate]], k = t[[m$k]], n = t[[m$n]])
  rows$everyone <- rows$line == every$label
  rows$term_label <- term_axis_factor(rows$term)
  rows$hover <- .drops_hover(as.character(rows$line), as.character(rows$term_label), rows$pct, rows$k, rows$n, m$of)
  rows[order(rows$line, rows$term), , drop = FALSE]
}

#' Where's (and Who's) one figure: the group drawn with the highest rate, against every course (or student)
#'
#' @param payload build_drops() output.
#' @param by A `DROPS_BY` or `DROPS_WHO` value.
#' @param measure "early" or "late".
#' @return rate_lines_takeaway()'s gap list, in the latest complete term the
#'   group and every course (or student) both have; NULL when no group is drawn.
drops_where_takeaway <- function(payload, by, measure) {
  m <- .drops_measure(measure)
  rows <- prepare_drops_where_plot_data(payload, by, measure)
  groups <- rows[!rows$everyone, , drop = FALSE]
  if (nrow(groups) == 0L) return(NULL)
  latest <- groups[groups$term == max(groups$term), , drop = FALSE]  # MAX-TERM-OK: the latest complete term drawn, for the chart's own figure
  top <- as.character(latest$line[which.max(latest$pct)])
  rate_lines_takeaway(rows, "gap", reading = tolower(m$line), lines = c(top, .drops_every(payload, by)$label))
}

#' Every group in the latest complete term, and each share's trend, behind Where's (and Who's) charts
#'
#' @param payload build_drops() output.
#' @param by A `DROPS_BY` or `DROPS_WHO` value.
#' @return list(`term`: the latest complete term; `rows`: every course
#'   (every student) first, then one row per group, the largest at census
#'   first, the early-drop columns left off for a grouping that does not
#'   read them (drops_by_reads()): `group`,
#'   the two measures' counts and shares that term (`registrations`,
#'   `early_drops`, `early_share`, `at_census`, `late_withdrawals`,
#'   `late_share`; shares 0 to 1, NA under the floor of students at census;
#'   counts NA for a group with no registration that term) and each share's
#'   trend over the complete terms in words (`early_trend`, `late_trend`:
#'   CEDAR_TREND_WORDS over trend_verdict()). NULL when no term is complete.
drops_where_table <- function(payload, by) {
  .drops_check(payload)
  o <- payload$overall
  complete <- o$terms$term[!o$terms$in_progress]
  if (length(complete) == 0L) return(NULL)
  s <- .drops_by(payload, by)
  every_label <- .drops_every(payload, by)$label
  o <- .drops_every(payload, by)$series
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
    dplyr::bind_cols(tibble::tibble(group = every_label), one(every),
                     tibble::tibble(early_trend = words(o$trend$early, NULL), late_trend = words(o$trend$late, NULL))),
    dplyr::bind_cols(tibble::tibble(group = drops_group_label(payload, by, groups)), one(latest),
                     tibble::tibble(early_trend = words(s$trend$early, groups), late_trend = words(s$trend$late, groups))))
  every_row <- rows[1L, , drop = FALSE]
  rest <- rows[-1L, , drop = FALSE]
  rest <- rest[order(-dplyr::coalesce(rest$at_census, 0), rest$group), , drop = FALSE]
  cols <- c("group", if (drops_by_reads(by, "early")) c("registrations", "early_drops", "early_share", "early_trend"),
            "at_census", "late_withdrawals", "late_share", "late_trend")
  list(term = term, rows = dplyr::bind_rows(every_row, rest)[cols])
}

#' Every course that lost a student in the latest complete term, the most first
#'
#' @param payload build_drops() output.
#' @return NULL when no term is complete; else a list: `term`, and `rows`, one
#'   per course, teaching campus and section length with an early drop or a
#'   late withdrawal, the most late withdrawals first: `course`, `campus`,
#'   `college` (its name), `length` (its section length), `registrations`,
#'   `early_drops`, `early_share`, `early_usual_share`, `at_census`,
#'   `late_withdrawals`, `late_share`, `late_usual_share` (shares 0 to 1; a
#'   share NA under the page's floor of students at census, a usual share NA
#'   with fewer than two earlier offerings, as the screen asks).
drops_courses_table <- function(payload) {
  .drops_check(payload)
  if (is.null(payload$courses)) return(NULL)
  c <- payload$courses$courses
  c <- c[c$early_drops + c$late_withdrawals > 0, , drop = FALSE]
  floor <- c$at_census >= payload$meta$min_term_n
  usual <- c$earlier_terms >= 2L
  rows <- tibble::tibble(
    course = c$subject_course, campus = c$campus, college = drops_group_label(payload, "college", c$college),
    length = c$length_format, registrations = c$registrations, early_drops = c$early_drops,
    early_share = ifelse(floor, c$early_share, NA_real_), early_usual_share = ifelse(usual, c$early_usual_share, NA_real_),
    at_census = c$at_census, late_withdrawals = c$late_withdrawals,
    late_share = ifelse(floor, c$late_share, NA_real_), late_usual_share = ifelse(usual, c$late_usual_share, NA_real_))
  list(term = payload$courses$meta$term, rows = rows)
}

#' The courses that lost more students than usual in the latest complete term
#'
#' @param payload build_drops() output.
#' @return NULL when no term is complete; else a list: `term`, and `rows`, one
#'   per course, campus, section length and measure the screen raised, the most
#'   students past the usual range first: `course`, `campus`, `college`,
#'   `length`, `what` (the measure's line name), `count` (this term), `usual`
#'   (the mean of its earlier offerings), `earlier_terms`, `past` (students
#'   past the usual range), `share`, `usual_share` (0 to 1).
drops_usual_table <- function(payload) {
  .drops_check(payload)
  if (is.null(payload$courses)) return(NULL)
  c <- payload$courses$courses
  one <- function(measure) {
    m <- DROPS_MEASURES[[measure]]
    hit <- c[c[[paste0(measure, "_above")]], , drop = FALSE]
    tibble::tibble(
      course = hit$subject_course, campus = hit$campus, college = drops_group_label(payload, "college", hit$college),
      length = hit$length_format, what = rep(m$line, nrow(hit)), count = hit[[m$k]],
      usual = hit[[paste0(measure, "_usual")]], earlier_terms = hit$earlier_terms,
      past = hit[[paste0(measure, "_past")]], share = hit[[paste0(measure, "_share")]],
      usual_share = hit[[paste0(measure, "_usual_share")]])
  }
  rows <- dplyr::bind_rows(one("late"), one("early"))
  list(term = payload$courses$meta$term, rows = rows[order(-rows$past, rows$course), , drop = FALSE])
}

#' One scale for a measure's chart, across every grouping its switch offers
#'
#' @param payload build_drops() output.
#' @param measure "early" or "late".
#' @param bys The switch's groupings: `DROPS_BY` (Where) or `DROPS_WHO` (Who).
#' @return shared_axis_range()'s c(low, high), in percent.
drops_where_range <- function(payload, measure, bys = DROPS_BY) {
  values <- unlist(lapply(unname(bys), function(by) prepare_drops_where_plot_data(payload, by, measure)$pct))
  shared_axis_range(values, low = 0, limits = c(0, 100))
}

#' What a section's "How this is counted" says, for this view
#'
#' @param payload build_drops() output.
#' @param section "early", "late", "where", "courses" or "who" (the last two
#'   NULL when no term is complete).
#' @param by Where's grouping (a `DROPS_BY` value) for "where", Who's (a
#'   `DROPS_WHO` value) for "who".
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
  courses_notes <- function() {
    cm <- payload$courses$meta
    th <- cm$thresholds
    excluded <- paste(
      "Thesis, dissertation, independent study and like courses are left out of these lists, as they are of every",
      "list of courses: their counts are real, but their many small rows would crowd it.")
    list(
      start = c(paste0(
        "We take each course taught at ", campus, " in ", fmt_term(cm$term), ", the latest ", m$term_type,
        " term with grades, from the class list. A course is listed once for each campus that taught it and each ",
        "part of the term its sections ran in, so a course's second-half sections are a row of their own."),
        excluded),
      count = c(early, late, paste0(
        "A course's usual is the average of its earlier ", m$term_type, " terms on the same campus and in the same ",
        "part of the term, every one this data holds, not only those the page reads. The usual share is the average ",
        "of those terms' shares, given when the course has at least two of them.")),
      compare = c(
        paste0("More Than Their Usual lists a course when its drops, or its withdrawals, are more than ",
               th$min_impacted, if (isTRUE(as.numeric(th$min_impacted) == 1)) " student" else " students",
               " above its usual range. The usual range is its usual, give or take ",
               if (isTRUE(as.numeric(th$pct_sd) == 1)) "the size of its usual ups and downs (one standard deviation)"
               else paste(th$pct_sd, "times the size of its usual ups and downs (standard deviations)"),
               ". These are the limits the College page's lists use."),
        paste("Most Students Lost is sorted by late withdrawals, then early drops; More Than Their Usual by how many",
              "students are above the usual range.")),
      left_out = c(
        paste0("A course with fewer than two earlier terms, or whose earlier terms never differed, has no usual ",
               "range and is not judged: ", fmt_count(cm$unscreened[["late"]]), " courses for withdrawals and ",
               fmt_count(cm$unscreened[["early"]]), " for early drops in ", fmt_term(cm$term), "."),
        paste0("A course with fewer than ", m$min_term_n, " students at census is listed with its counts, and no share."),
        paste0("A course with no drop and no withdrawal in ", fmt_term(cm$term), " is not listed.")),
      caution = paste(
        caution, "A course on the list is unusual for itself; with many courses, some will be above their usual",
        "range by chance."),
      current = current, statistics = "drops#courses")
  }
  lines_note <- function(name, every) paste0(
    "Each line is one ", name, ", and the dotted line is ", every, " together. A ", name, " is drawn when it ",
    "holds at least ", round(100 * DROPS_CHART_MIN_SHARE), "% of the latest term's registrations or students at ",
    "census, up to the ", DROPS_CHART_MAX_LINES, " largest. The table has every one, in the latest complete term.")
  compare_note <- function(name, every) c(
    paste0("The figure beside each chart is the ", name, " drawn with the highest share in the latest ",
           "complete term, set against ", every, ", in points."),
    method_trend_words(m$min_trend_terms, "a share"),
    "The table gives each share's trend over the complete terms.")
  floor_note <- function(name) paste0("A term with fewer than ", m$min_term_n, " students at census is left out of a ",
                                      name, "'s line, and the table shows no share for it.")
  who_notes <- function(by) {
    name <- drops_group_noun(by)
    level <- tolower(CEDAR_STUDENT_LEVEL_LABELS[[1]])
    bands <- drop_load_labels()
    what <- switch(by,
      classification = paste(
        "A student's class standing is where they stood when the term began, from their record the term before.",
        "A student in their first term here is a group of their own. One whose standing is not on record is under",
        "Not known, as is one whose record before that term is missing."),
      first_term = paste(
        "A student's first term here is their first term at their level on the record: apart for those who arrived",
        "first-time and those who arrived as a transfer. A continuing student had an earlier term at the level.",
        "Not known is a student with no earlier term on record whose record shows no arrival that term."),
      load = c(paste0(
        "A student's credit load is every UNM credit they carried at census, in every course on every campus: the ",
        "courses they were still in when the term ended and those they withdrew from late. Transfer credit is not part ",
        "of it. The bands are ", paste(bands, collapse = ", "), ": under ", FULL_TIME_TERM_CREDITS,
        " is part-time for most aid, and ", DEGREE_PACE_TERM_CREDITS[["four_year"]],
        " a term reaches 120 credits in four years."),
        paste0("The bands are for ", level, " students. Every other level's students are one group, ",
               DROP_LOAD_OTHER_LEVELS, ", in the table and not drawn: a graduate or professional load is not the ",
               "same kind.")),
      major = paste0(
        "A student's major is their primary major that term, as their declarations record it, named with its code. ",
        "A student with none on record is under ", DROP_NO_MAJOR, ". Each line is one major, and the dotted line is ",
        "every student together. The chart draws the ", DROPS_CHART_MAX_LINES, " largest majors in the latest term, ",
        "whatever their share; the table has every one, and its search box finds a major."),
      stop("[drops-view.R] drops_method_notes(): by is one of ", paste(DROPS_WHO, collapse = ", "), ".", call. = FALSE))
    lines <- if (by == "major") NULL else lines_note(name, "every student")
    list(
      start = c(registrations, census, paste(
        "Only the terms with grades are read here: each student is placed by their record for the term, and a term",
        "still under way is left out. Audits are not counted, so a total can differ by a few from the sections above.")),
      count = c(if (drops_by_reads(by, "early")) early, late, what, lines),
      compare = compare_note(name, "every student"),
      left_out = c(
        floor_note(name),
        if (!drops_by_reads(by, "early")) paste(
          "Early drops are not read by credit load. The load is counted after any early drop, so a student who dropped",
          "from 13 credits to 10 would be under 12 because of the drop.")),
      caution = paste(caution, "A group that drops more is where drops are, not why: its students differ from others",
                      "in more ways than the one the switch names."),
      current = current, statistics = "drops#who")
  }
  switch(section,
    courses = if (is.null(payload$courses)) NULL else courses_notes(),
    who = if (is.null(payload$who)) NULL else who_notes(by),
    early = list(start = registrations, count = early, compare = glance_trend,
                 left_out = c(so_far, schedule), caution = caution, current = current,
                 statistics = "drops#early-drops"),
    late = list(start = c(registrations, census), count = late, compare = glance_trend,
                left_out = c(so_far, schedule), caution = caution, current = current,
                statistics = "drops#late-withdrawals"),
    where = {
      name <- drops_group_noun(by)
      what <- switch(by,
        college = "A course's college is the college of the department that teaches it.",
        level = "A course's level is the one its number gives it: lower division, upper division or graduate.",
        length_format = paste(
          "A course's section length comes from the part of the term its sections are listed in: the whole term, its first",
          "or second half, the winter intersession, or a calendar of its own, such as a professional school's."),
        campus = "A course's campus is the campus that taught it.")
      list(start = c(registrations, census), count = c(early, late, what, lines_note(name, "every course")),
           compare = compare_note(name, "every course"),
           left_out = c(floor_note(name),
                        if (length(in_progress)) paste0(fmt_term(in_progress), " has not ended, so it is left out here."),
                        schedule),
           caution = caution, current = current, statistics = "drops#where")
    },
    stop("[drops-view.R] drops_method_notes(): section is early, late, where, courses or who.", call. = FALSE))
}
