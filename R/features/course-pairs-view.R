# course-pairs-view.R — what the Courses > Course Pairs page draws
#
# The tables, figures, chart rows and method notes over build_course_pairs()
# and build_course_pair_detail() (features/course-pairs.R). Nothing here
# recounts: each function arranges what a payload already holds.
#
# Depends on: gap_takeaway() (features/dfw-dashboard-view.R),
#             term_axis_factor(), fmt_term() (trunk/utils.R),
#             fmt_count(), fmt_points() (trunk/display-format.R)

.course_pairs_check <- function(payload) {
  if (!inherits(payload, "course_pairs")) {
    stop("[course-pairs-view.R] not a Course Pairs payload (build_course_pairs()).", call. = FALSE)
  }
}
.course_pair_detail_check <- function(detail) {
  if (!inherits(detail, "course_pair_detail")) {
    stop("[course-pairs-view.R] not a pair's closer reading (build_course_pair_detail()).", call. = FALSE)
  }
}

# Whose attempts were read, in the page's words.
COURSE_PAIRS_STUDENT_WORDS <- c(all = "everyone", continuing = "continuing students",
                                first_term = "first-term students")

#' What the page read, as scope-bar facts
#'
#' @param payload build_course_pairs() output.
#' @return A named character vector, one short value a fact.
describe_course_pairs_scope <- function(payload) {
  .course_pairs_check(payload)
  m <- payload$meta
  terms <- sort(m$terms)
  n <- length(terms)
  read <- if (n == 0L) "none" else
    paste0(fmt_term(terms[1]), if (n > 1L) paste0(" to ", fmt_term(terms[n])),
           " (", n, " ", m$term_type, " term", if (n != 1L) "s", ")")
  c(Students = COURSE_PAIRS_STUDENT_WORDS[[m$students]],
    Campus = if (length(m$campus)) paste(m$campus, collapse = ", ") else "every campus",
    `Terms read` = read,
    Courses = fmt_count(payload$totals$n_courses),
    `Pairs read` = fmt_count(payload$n_pairs_read),
    `Grades through` = fmt_term(m$edge))
}

#' How many pairs stand out on each side, and how many still do
#'
#' @param payload build_course_pairs() output.
#' @return One row a side: `side`, `label`, `n_pairs`, `n_hold` (still listed
#'   with the students who passed nothing set aside), `n_courses` and
#'   `n_by_chance` (what chance alone would list).
course_pairs_findings <- function(payload) {
  .course_pairs_check(payload)
  payload$summary %>%
    mutate(label = unname(COURSE_PAIRS_SIDES[side]), n_by_chance = payload$n_by_chance) %>%
    select(side, label, n_pairs, n_hold, n_courses, n_by_chance)
}

#' The share of every DFW grade read that is a student who passed nothing
#'
#' The figure a pair's own share is set against.
#' @param payload build_course_pairs() output.
#' @return The share in percent, or NA with no DFW grade read.
course_pairs_passed_none_pct <- function(payload) {
  .course_pairs_check(payload)
  rate_pct(payload$totals$n_dfw_passed_none, payload$totals$n_dfw)
}

#' One side's pairs, as the page lists them
#'
#' @param payload build_course_pairs() output.
#' @param side "more" or "less".
#' @return One row a pair, in the payload's order (the most DFW grades beyond
#'   or short of expected first): `course`, `other_course`, `campus`,
#'   `n_student_terms`, `terms` ("5 of 6": the terms the gap ran that way, of
#'   the terms with enough students to count), `dfw_with_pct`,
#'   `dfw_expected_pct`, `gap_pts`, `n_beyond` (the DFW grades the gap comes
#'   to, more than expected on one list and fewer on the other, as a count),
#'   `passed_none_pct`, `gap_rest_pts` and `holds` ("Yes" or "No").
course_pairs_table <- function(payload, side) {
  .course_pairs_check(payload)
  if (length(side) != 1L || !side %in% names(COURSE_PAIRS_SIDES)) {
    stop("[course-pairs-view.R] side is one of ", paste(names(COURSE_PAIRS_SIDES), collapse = ", "), ".", call. = FALSE)
  }
  rows <- payload$pairs[payload$pairs$side == side, , drop = FALSE]
  ran <- if (side == "more") rows$n_terms_worse else rows$n_terms_better
  tibble::tibble(
    course = rows$course, other_course = rows$other_course, campus = rows$campus,
    n_student_terms = rows$n_student_terms, terms = paste(ran, "of", rows$n_terms_read),
    dfw_with_pct = rows$dfw_with_pct, dfw_expected_pct = rows$dfw_expected_pct, gap_pts = rows$gap_pts,
    n_beyond = abs(rows$n_beyond), passed_none_pct = rows$passed_none_pct, gap_rest_pts = rows$gap_rest_pts,
    holds = if_else(rows$holds, "Yes", "No")
  )
}

# ── A list's chart ───────────────────────────────────────────────────────────

# The pairs a list's chart draws: the first of the list, in its order.
COURSE_PAIRS_CHART_N <- 12L

#' The first pairs of a list, as the rows of its chart
#'
#' @param payload build_course_pairs() output.
#' @param side "more" or "less".
#' @param n How many pairs, from the top of the list.
#' @return One row a pair, in the list's order: `row` (the pair as the picker
#'   names it), `dfw_with_pct`, `dfw_expected_pct`, `gap` (the gap as text),
#'   `holds` (still listed with the students who passed nothing set aside)
#'   and each dot's hover text (`hover_with`, `hover_expected`).
prepare_course_pairs_range_plot_data <- function(payload, side, n = COURSE_PAIRS_CHART_N) {
  .course_pairs_check(payload)
  if (length(side) != 1L || !side %in% names(COURSE_PAIRS_SIDES)) {
    stop("[course-pairs-view.R] side is one of ", paste(names(COURSE_PAIRS_SIDES), collapse = ", "), ".", call. = FALSE)
  }
  rows <- utils::head(payload$pairs[payload$pairs$side == side, , drop = FALSE], n)
  pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
  without <- ifelse(
    rows$n_student_terms_rest > 0L & !is.na(rows$gap_rest_pts),
    paste0("With students who passed nothing set aside: ", fmt_points(rows$gap_rest_pts),
           if_else(rows$holds, ", still listed", ", no longer listed")),
    "With students who passed nothing set aside: no one left to read")
  tibble::tibble(
    row = paste0(rows$course, " with ", rows$other_course, " (", rows$campus, ")"),
    dfw_with_pct = rows$dfw_with_pct, dfw_expected_pct = rows$dfw_expected_pct,
    gap = fmt_points(rows$gap_pts), holds = rows$holds,
    hover_with = paste0(rows$course, " with ", rows$other_course, "<br>", fmt_count(rows$n_student_terms),
                        " took both: ", pct(rows$dfw_with_pct), " got a D, F or withdrawal<br>",
                        fmt_points(rows$gap_pts), " against like students without it<br>", without),
    hover_expected = paste0("Like students who took ", rows$course, " without ", rows$other_course, ": ",
                            pct(rows$dfw_expected_pct), " got a D, F or withdrawal")
  )
}

# What the chart's marks are called, in its legend.
COURSE_PAIRS_RANGE_MARKS <- c(
  like = "Like students who took it without the other course",
  both = "Took both",
  rests = "Took both: the pair is not listed once students who passed nothing are set aside"
)

#' A list's first pairs, each a row with its two rates
#'
#' A row a pair, the list's first at the top. One dot is the course's DFW
#' rate among like students who took it without the other course, the other
#' its rate among the students who took both, hollow where the pair is no
#' longer listed with the students who passed nothing set aside. A line joins
#' the two and the gap is written past the far dot.
#'
#' @param plot_data prepare_course_pairs_range_plot_data() output, at least
#'   one row.
#' @param side "more" or "less": the list drawn. The students who took both
#'   are drawn in the colour for a higher rate on one and a lower on the other.
plot_course_pairs_ranges <- function(plot_data, side) {
  needed <- c("row", "dfw_with_pct", "dfw_expected_pct", "gap", "holds", "hover_with", "hover_expected")
  missing <- setdiff(needed, names(plot_data))
  if (length(missing) || nrow(plot_data) == 0L) {
    stop("[course-pairs-view.R] plot_course_pairs_ranges(): plot_data needs a row and ",
         paste(needed, collapse = ", "), ".", call. = FALSE)
  }
  if (length(side) != 1L || !side %in% names(COURSE_PAIRS_SIDES)) {
    stop("[course-pairs-view.R] side is one of ", paste(names(COURSE_PAIRS_SIDES), collapse = ", "), ".", call. = FALSE)
  }
  both <- unname(CEDAR_SEMANTIC_COLORS[[if (side == "more") "negative" else "positive"]])
  like <- unname(CEDAR_SEMANTIC_COLORS[["reference"]])
  rows <- plot_data$row
  p <- plotly::plot_ly(height = course_pairs_range_plot_height(nrow(plot_data)))
  # The line from like students' rate to the rate of those who took both.
  p <- plotly::add_trace(
    p, x = c(rbind(plot_data$dfw_expected_pct, plot_data$dfw_with_pct, NA)), y = c(rbind(rows, rows, NA)),
    type = "scatter", mode = "lines", line = list(color = like, width = 2), showlegend = FALSE, hoverinfo = "skip")
  p <- plotly::add_trace(
    p, x = plot_data$dfw_expected_pct, y = rows, type = "scatter", mode = "markers",
    name = COURSE_PAIRS_RANGE_MARKS[["like"]], marker = list(color = like, size = 10),
    hovertext = plot_data$hover_expected, hoverinfo = "text")
  for (mark in c("both", "rests")) {
    d <- plot_data[plot_data$holds == (mark == "both"), , drop = FALSE]
    if (nrow(d) == 0L) next
    p <- plotly::add_trace(
      p, x = d$dfw_with_pct, y = d$row, type = "scatter", mode = "markers", name = COURSE_PAIRS_RANGE_MARKS[[mark]],
      marker = if (mark == "both") list(color = both, size = 11) else
        list(symbol = "circle-open", color = both, size = 11, line = list(width = 2.5, color = both)),
      hovertext = d$hover_with, hoverinfo = "text")
  }
  # The gap, written past the row's far dot; the axis leaves it room.
  far <- pmax(plot_data$dfw_with_pct, plot_data$dfw_expected_pct)
  p <- plotly::add_trace(
    p, x = far, y = rows, type = "scatter", mode = "text", text = paste0("   ", plot_data$gap),
    textposition = "middle right", showlegend = FALSE, hoverinfo = "skip", cliponaxis = FALSE)
  ticks <- seq(0, min(100, 20 * ceiling(max(far) / 20)), by = 20)
  plotly::layout(
    p,
    xaxis = list(title = "DFW rate", range = c(0, max(far) * 1.18 + 2), zeroline = FALSE,
                 tickmode = "array", tickvals = ticks, ticktext = paste0(ticks, "%")),
    yaxis = list(title = "", categoryorder = "array", categoryarray = rev(rows), automargin = TRUE),
    # Above the plot: under it, a chart of few rows puts the legend over the
    # axis title.
    legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"), margin = list(t = 80)
  )
}

#' How a list's chart is read
#'
#' @return One paragraph, for the fold under the first chart.
course_pairs_chart_reading <- function() {
  paste0("Each row is a pair, the course whose grades are read first. One dot is that course's DFW rate among like ",
         "students who took it without the other course; the other dot is its rate among the students who took both, ",
         "and the number at the end of the row is the gap between them. A hollow dot marks a pair that is no longer ",
         "listed once the students who passed nothing that term are set aside. Each chart draws the first ",
         COURSE_PAIRS_CHART_N, " pairs of its list, those whose gap comes to the most DFW grades; the table under it ",
         "holds every pair.")
}

#' The height of a list's chart, by its rows
#'
#' @param n_rows The pairs drawn.
#' @return Pixels.
course_pairs_range_plot_height <- function(n_rows) 150L + 34L * as.integer(n_rows)

#' The courses that sit alongside several courses on the lists
#'
#' @param payload build_course_pairs() output.
#' @return The payload's `recurring` rows: `other_course`, `campus`, `n_more`,
#'   `courses_more`, `n_less`, `courses_less`.
course_pairs_recurring_table <- function(payload) {
  .course_pairs_check(payload)
  payload$recurring %>% select(other_course, campus, n_more, courses_more, n_less, courses_less)
}

# A pair as one value, for the page's picker and its link: the campus, the
# course and the course taken alongside.
COURSE_PAIR_KEY_SEP <- " | "

#' The pairs the page offers to read closer
#'
#' @param payload build_course_pairs() output.
#' @return A list of named character vectors, one a side with a pair on it
#'   (named by the side's label): each pair's key, named as the page words it.
course_pair_choices <- function(payload) {
  .course_pairs_check(payload)
  sides <- lapply(names(COURSE_PAIRS_SIDES), function(side) {
    rows <- payload$pairs[payload$pairs$side == side, , drop = FALSE]
    # A side with no pair offers nothing: paste0() over no rows is one empty
    # label, not none.
    if (nrow(rows) == 0L) return(character(0))
    stats::setNames(paste(rows$campus, rows$course, rows$other_course, sep = COURSE_PAIR_KEY_SEP),
                    paste0(rows$course, " with ", rows$other_course, " (", rows$campus, ")"))
  })
  names(sides) <- unname(COURSE_PAIRS_SIDES)
  sides[lengths(sides) > 0L]
}

#' A picked pair's parts
#'
#' @param key One of course_pair_choices()'s values.
#' @return list(`campus`, `course`, `other_course`), or NULL for a value that
#'   is not a pair.
course_pair_from_key <- function(key) {
  if (length(key) != 1L || is.na(key)) return(NULL)
  parts <- strsplit(key, COURSE_PAIR_KEY_SEP, fixed = TRUE)[[1]]
  if (length(parts) != 3L || any(!nzchar(parts))) return(NULL)
  list(campus = parts[[1]], course = parts[[2]], other_course = parts[[3]])
}

# ── One pair, closer ──────────────────────────────────────────────────────────

# The two lines of a pair's chart: the course's students who took both, and
# like students who took the course without the other.
.course_pair_lines <- function(detail) {
  c(paste("With", detail$pair$other_course), "Like students without it")
}

#' A pair's chart rows: the course's DFW rate with the other course and without
#'
#' Only the terms with enough students who took both to count as a term.
#' @param detail build_course_pair_detail() output.
#' @return plot_rate_lines()'s rows: `line`, `term`, `term_label`, `pct`,
#'   `everyone` (TRUE on the line of like students without it) and `hover`.
prepare_course_pair_term_plot_data <- function(detail) {
  .course_pair_detail_check(detail)
  rows <- detail$by_term[detail$by_term$read, , drop = FALSE]
  lines <- .course_pair_lines(detail)
  course <- detail$pair$course
  with_it <- tibble::tibble(
    line = lines[[1]], term = rows$term, pct = rows$dfw_with_pct, everyone = FALSE,
    hover = paste0(vapply(rows$term, fmt_term, character(1)), "<br>", course, " with ", detail$pair$other_course, ": ",
                   sprintf("%.1f%%", rows$dfw_with_pct), " DFW (", fmt_count(rows$n_student_terms), " students)"))
  without <- tibble::tibble(
    line = lines[[2]], term = rows$term, pct = rows$dfw_expected_pct, everyone = TRUE,
    hover = paste0(vapply(rows$term, fmt_term, character(1)), "<br>", course, ", like students without ",
                   detail$pair$other_course, ": ", sprintf("%.1f%%", rows$dfw_expected_pct), " DFW"))
  bind_rows(with_it, without) %>%
    mutate(line = factor(line, levels = lines), term_label = term_axis_factor(term)) %>%
    arrange(line, term)
}

#' The one figure beside a pair's chart: the gap in its latest term
#'
#' @param detail build_course_pair_detail() output.
#' @return gap_takeaway()'s list, or NULL when no term has enough students.
course_pair_term_takeaway <- function(detail) {
  .course_pair_detail_check(detail)
  rows <- detail$by_term[detail$by_term$read, , drop = FALSE]
  if (nrow(rows) == 0L) return(NULL)
  last <- rows[which.max(rows$term), , drop = FALSE] # MAX-TERM-OK: the pair's own latest term read, not an edge
  gap_takeaway(last$term, last$dfw_with_pct - last$dfw_expected_pct,
               rates = c(last$dfw_with_pct, last$dfw_expected_pct), labels = .course_pair_lines(detail),
               series = c(1L, NA_integer_), counted = "got a D, F or withdrawal")
}

#' A pair's terms, as the table behind its chart
#'
#' @param detail build_course_pair_detail() output.
#' @return One row a term: `term`, `n_student_terms`, `dfw_with_pct`,
#'   `dfw_expected_pct`, `gap_pts` and `in_line` ("Yes", or why not).
course_pair_term_table <- function(detail) {
  .course_pair_detail_check(detail)
  rows <- detail$by_term
  tibble::tibble(
    term = rows$term, n_student_terms = rows$n_student_terms, dfw_with_pct = rows$dfw_with_pct,
    dfw_expected_pct = rows$dfw_expected_pct, gap_pts = rows$dfw_with_pct - rows$dfw_expected_pct,
    in_line = if_else(rows$read, "Yes", paste("No: fewer than", detail$meta$min_term_n, "took both"))
  )
}

#' A pair within each group of students
#'
#' A group with fewer students who took both than the detail's `group_min_n`
#' shows no count and no rate.
#' @param detail build_course_pair_detail() output.
#' @return One row a group: `dimension` (its way of grouping, as the page
#'   names it), `group`, `took_both` (the count as text, or "fewer than N"),
#'   `dfw_with_pct`, `dfw_expected_pct` and `gap_pts` (NA where not shown).
course_pair_group_table <- function(detail) {
  .course_pair_detail_check(detail)
  g <- detail$groups
  hide <- function(x) if_else(g$shown, x, NA_real_)
  tibble::tibble(
    dimension = unname(COURSE_PAIRS_DIMENSIONS[g$dimension]), group = g$group,
    took_both = if_else(g$shown, fmt_count(g$n_student_terms), paste("fewer than", detail$meta$group_min_n)),
    dfw_with_pct = hide(g$dfw_with_pct), dfw_expected_pct = hide(g$dfw_expected_pct), gap_pts = hide(g$gap_pts)
  )
}

#' A pair with each third course
#'
#' @param detail build_course_pair_detail() output.
#' @return One row a third course, most students first: `third_course`,
#'   `n_student_terms`, `dfw_with_pct`, `dfw_expected_pct`, `gap_pts` and
#'   `beyond_chance` ("Higher", "Lower" or "No").
course_pair_third_table <- function(detail) {
  .course_pair_detail_check(detail)
  t <- detail$thirds
  tibble::tibble(
    third_course = t$third_course, n_student_terms = t$n_student_terms, dfw_with_pct = t$dfw_with_pct,
    dfw_expected_pct = t$dfw_expected_pct, gap_pts = t$gap_pts,
    beyond_chance = case_when(t$side == "more" ~ "Higher", t$side == "less" ~ "Lower", TRUE ~ "No")
  )
}

# ── How it is counted ─────────────────────────────────────────────────────────

# Who is compared with whom, for the students the page read.
.course_pairs_like_note <- function(m) {
  continuing <- paste0("a continuing student with the course's other continuing students of the same term and the same",
                       " band of GPA coming into the term (", paste(m$gpa_bands, collapse = ", "), ")")
  first <- paste0("a first-term student with the course's other first-term students of the same term and the same",
                  " band of high-school GPA (", paste(m$hs_gpa_bands, collapse = ", "), ")")
  # A first-term student is one with no GPA here yet: nearly all are in their
  # first term, a few in a later one with no letter grade before it.
  who <- " A first-term student is one with no GPA from earlier terms here."
  paste0("Like students: ", switch(m$students, continuing = continuing, first_term = first,
                                   all = paste0(continuing, "; ", first)), ".",
         if (m$students != "continuing") who)
}

#' A section's "How this is counted" lines
#'
#' @param payload build_course_pairs() output.
#' @param which "count" (How Many Pairs Stand Out), "list" (either list),
#'   "recurring" (Courses That Keep Appearing) or "closer" (One Pair, Closer).
#' @return A character vector, one line a point.
course_pairs_method_notes <- function(payload, which) {
  .course_pairs_check(payload)
  m <- payload$meta
  t <- payload$totals
  pair <- paste0("A pair is a course and another course that ", m$min_n, " or more of its students took in the same term",
                 " on the same teaching campus. Each pair is read twice, once from each course's side: a course's",
                 " grades with the other course alongside, not the other way round.")
  expected <- paste0("The rate expected is the course's DFW rate among like students who took it without the other course",
                     " that term, weighted to the students who took both. ", .course_pairs_like_note(m))
  listed <- paste0("A pair is listed when the gap is beyond what chance gives (", m$z_min, " standard errors or more),",
                   " runs the same way in at least ", m$min_terms, " terms that each have ", m$min_term_n,
                   " or more students who took both, and in most such terms.")
  left_out <- paste0("Left out: a course's own lab or other half (codes that differ only in a final letter); ",
                     fmt_count(t$n_invalid), " of ", fmt_count(t$n_graded),
                     " graded course attempts by students whose earlier grades are not on record, so they have no GPA to be",
                     " matched on",
                     switch(m$students,
                            continuing = paste0("; ", fmt_count(t$n_first_term), " by first-term students"),
                            first_term = paste0("; ", fmt_count(t$n_continuing), " by continuing students"),
                            all = ""),
                     "; early drops and courses with no grade yet.")
  nothing <- paste0("A student who passed nothing is one with two or more graded courses that term, on any campus, and no",
                    " passing grade in any. Across every course read, ",
                    sprintf("%.1f%%", course_pairs_passed_none_pct(payload)),
                    " of DFW grades are theirs. With them set aside, on both sides of the comparison, a pair is still",
                    " listed only if it meets the same three tests again.")
  switch(
    which,
    count = c(pair, listed,
              paste0("With ", fmt_count(payload$n_pairs_read), " pairs read, chance alone would list about ",
                     fmt_count(payload$n_by_chance), " on each side."),
              nothing, left_out),
    list = c(expected, listed,
             paste("DFW grades beyond expected (or fewer than expected) is the count the gap comes to: the students who",
                   "took both, times the gap. The list is in that order, largest first."),
             nothing),
    recurring = c(paste0("A course is shown when it is the course taken alongside in ", COURSE_PAIRS_RECURRING_MIN,
                         " or more listed pairs on one teaching campus."),
                  "Each listed pair counts once, on the side it is listed on."),
    closer = c(expected,
               paste0("By group: a group's students who took both are compared with like students of the same group who took",
                      " the course without the other. A group with fewer than ", COURSE_PAIRS_GROUP_MIN_N,
                      " students who took both shows no rate."),
               paste0("With a third course: the course's students who took both other courses, compared with like students",
                      " of the course who did not take both. A third course is listed when ", m$min_n,
                      " or more took all three.")),
    stop("[course-pairs-view.R] no method notes for '", which, "'.", call. = FALSE)
  )
}

#' What a course that keeps appearing is likely to mean
#'
#' @return One paragraph.
course_pairs_recurring_reading <- function() {
  paste("A course that sits alongside many different courses on one list more likely marks who takes it than what",
        "taking it does to any one of them. A first-year seminar, a support course or a stretch course is taken by",
        "students placed into it, and placement is not something this page can match on.")
}

#' Why a listed pair is not a finding about the pairing
#'
#' @return One paragraph.
course_pairs_caveat <- function() {
  paste("A pair on this list is a place to look, not a finding that one course makes the other harder or easier.",
        "The students are matched on GPA only. A course taken alongside can mark who the student is:",
        "a support or stretch course marks a lower placement, a course usually taken earlier marks a student out of",
        "sequence, and a lecture taken with its lab marks one on the usual path.")
}
