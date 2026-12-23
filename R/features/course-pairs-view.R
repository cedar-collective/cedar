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
#'   without the students who failed every course), `n_both` (and past what
#'   their other courses predict too), `n_courses` and `n_by_chance` (what
#'   chance alone would list).
course_pairs_findings <- function(payload) {
  .course_pairs_check(payload)
  payload$summary %>%
    mutate(label = unname(COURSE_PAIRS_SIDES[side]), n_by_chance = payload$n_by_chance) %>%
    select(side, label, n_pairs, n_hold, n_both, n_courses, n_by_chance)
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
#'   `dfw_expected_pct`, `gap_pts`, `chance_pts` (how far chance alone could
#'   move the gap, in points), `n_beyond` (the DFW grades the gap comes
#'   to, more than expected on one list and fewer on the other, as a count),
#'   `dfw_usual_pct` (the rate expected from how the students who took both
#'   do in their other courses), `beyond_usual_pts` (the rate past it),
#'   `past_usual` ("Yes", "No", or "—" with nothing to expect), `passed_none_pct`, `gap_rest_pts`
#'   and `holds` ("Yes" or "No").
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
    chance_pts = rows$chance_pts, n_beyond = abs(rows$n_beyond), dfw_usual_pct = rows$dfw_usual_pct, beyond_usual_pts = rows$beyond_usual_pts,
    past_usual = .course_pairs_yes_no(rows$beyond_usual),
    passed_none_pct = rows$passed_none_pct, gap_rest_pts = rows$gap_rest_pts,
    holds = .course_pairs_yes_no(rows$holds)
  )
}

.course_pairs_yes_no <- function(x) dplyr::case_when(is.na(x) ~ "—", x ~ "Yes", TRUE ~ "No")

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
#'   `holds` (still listed with the students who passed nothing set aside),
#'   `dfw_usual_pct` (NA with no usual) and each mark's hover text
#'   (`hover_with`, `hover_expected`, `hover_usual`).
prepare_course_pairs_range_plot_data <- function(payload, side, n = COURSE_PAIRS_CHART_N) {
  .course_pairs_check(payload)
  if (length(side) != 1L || !side %in% names(COURSE_PAIRS_SIDES)) {
    stop("[course-pairs-view.R] side is one of ", paste(names(COURSE_PAIRS_SIDES), collapse = ", "), ".", call. = FALSE)
  }
  rows <- utils::head(payload$pairs[payload$pairs$side == side, , drop = FALSE], n)
  pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
  without <- ifelse(
    rows$n_student_terms_rest > 0L & !is.na(rows$gap_rest_pts),
    paste0("Without students who failed every course that term: ", fmt_points(rows$gap_rest_pts),
           if_else(rows$holds, ", still listed", ", off the list")),
    "Without students who failed every course that term: no one left")
  usual <- ifelse(is.na(rows$beyond_usual), "Too few to tell what their other courses predict",
                  paste0(fmt_points(rows$beyond_usual_pts), " against what their other courses predict",
                         ifelse(rows$beyond_usual %in% TRUE, ", beyond chance", ", within chance")))
  tibble::tibble(
    row = paste0(rows$course, " with ", rows$other_course, " (", rows$campus, ")"),
    dfw_with_pct = rows$dfw_with_pct, dfw_expected_pct = rows$dfw_expected_pct,
    gap = fmt_points(rows$gap_pts), holds = rows$holds, dfw_usual_pct = rows$dfw_usual_pct,
    hover_with = paste0(rows$course, " with ", rows$other_course, "<br>", fmt_count(rows$n_student_terms),
                        " took both: ", pct(rows$dfw_with_pct), " got a D, F or withdrawal<br>",
                        fmt_points(rows$gap_pts), " against similar students without it (",
                        tolower(substr(rate_gap_chance_words(rows$chance_pts, abs(rows$gap_pts) > rows$chance_pts), 1, 1)),
                        substring(rate_gap_chance_words(rows$chance_pts, abs(rows$gap_pts) > rows$chance_pts), 2),
                        ")<br>", usual, "<br>", without),
    hover_expected = paste0("Similar students who took ", rows$course, " without ", rows$other_course, ": ",
                            pct(rows$dfw_expected_pct), " got a D, F or withdrawal"),
    hover_usual = paste0("Expected from how the students who took both do in their other courses: ",
                         pct(rows$dfw_usual_pct), " would get a D, F or withdrawal in ", rows$course)
  )
}

# What the chart's marks are called, in its legend.
COURSE_PAIRS_RANGE_MARKS <- c(
  like = "Similar students without the second course",
  usual = "Expected from their other courses",
  both = "Took both",
  rests = "Took both; off the list without students who failed every course that term"
)

#' A list's first pairs, each a row with its two rates
#'
#' A row a pair, the list's first at the top. One dot is the course's DFW
#' rate among like students who took it without the other course, the other
#' its rate among the students who took both, hollow where the pair is no
#' longer listed with the students who passed nothing set aside. A line joins
#' the two. A tick marks the rate at the other course's students' usual,
#' where it is known, and the gap is written past the row's furthest mark.
#'
#' @param plot_data prepare_course_pairs_range_plot_data() output, at least
#'   one row.
#' @param side "more" or "less": the list drawn. The students who took both
#'   are drawn in the colour for a higher rate on one and a lower on the other.
plot_course_pairs_ranges <- function(plot_data, side) {
  needed <- c("row", "dfw_with_pct", "dfw_expected_pct", "gap", "holds", "dfw_usual_pct", "hover_with",
              "hover_expected", "hover_usual")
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
  known <- plot_data[!is.na(plot_data$dfw_usual_pct), , drop = FALSE]
  if (nrow(known) > 0L) {
    usual <- unname(CEDAR_SEMANTIC_COLORS[["neutral"]])
    p <- plotly::add_trace(
      p, x = known$dfw_usual_pct, y = known$row, type = "scatter", mode = "markers",
      name = COURSE_PAIRS_RANGE_MARKS[["usual"]],
      marker = list(symbol = "line-ns-open", size = 18, color = usual, line = list(width = 3, color = usual)),
      hovertext = known$hover_usual, hoverinfo = "text")
  }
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
  # Past the row's furthest mark, the tick included, so no mark crosses it.
  far <- pmax(plot_data$dfw_with_pct, plot_data$dfw_expected_pct, plot_data$dfw_usual_pct, na.rm = TRUE)
  right <- max(far)
  p <- plotly::add_trace(
    p, x = far, y = rows, type = "scatter", mode = "text", text = paste0("   ", plot_data$gap),
    textposition = "middle right", showlegend = FALSE, hoverinfo = "skip", cliponaxis = FALSE)
  ticks <- seq(0, min(100, 20 * ceiling(right / 20)), by = 20)
  plotly::layout(
    p,
    xaxis = list(title = "DFW rate", range = c(0, right * 1.18 + 2), zeroline = FALSE,
                 tickmode = "array", tickvals = ticks, ticktext = paste0(ticks, "%")),
    yaxis = list(title = "", categoryorder = "array", categoryarray = rev(rows), automargin = TRUE),
    # Above the plot: under it, a chart of few rows puts the legend over the
    # axis title.
    legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"), margin = list(t = 80)
  )
}

#' What a list's chart may suggest, in the fewest plain words
#'
#' The hint over a list's chart: what the marks mean is on its legend, and
#' the user guide reads it at length.
#' @param side "more" or "less".
#' @return One paragraph.
course_pairs_chart_key <- function(side) {
  if (length(side) != 1L || !side %in% names(COURSE_PAIRS_SIDES)) {
    stop("[course-pairs-view.R] side is one of ", paste(names(COURSE_PAIRS_SIDES), collapse = ", "), ".", call. = FALSE)
  }
  if (side == "less") {
    return(paste("A green dot well to the left of the blue tick may suggest that taking the two courses together goes with",
                 "fewer D, F and withdrawal grades in the first than these students' other courses explain; one near the",
                 "tick is mostly about who takes the second course."))
  }
  paste("A red dot well past the blue tick may suggest that taking the two courses together goes with more D, F and",
        "withdrawal grades in the first than these students' other courses explain; one near the tick, or short of it, is",
        "mostly about who takes the second course.")
}

#' The height of a list's chart, by its rows
#'
#' @param n_rows The pairs drawn.
#' @return Pixels.
course_pairs_range_plot_height <- function(n_rows) 150L + 34L * as.integer(n_rows)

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
  c(paste("With", detail$pair$other_course), "Similar students without it")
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
    hover = paste0(vapply(rows$term, fmt_term, character(1)), "<br>", course, ", similar students without ",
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
  gap <- last$dfw_with_pct - last$dfw_expected_pct
  gap_takeaway(last$term, gap,
               rates = c(last$dfw_with_pct, last$dfw_expected_pct), labels = .course_pair_lines(detail),
               series = c(1L, NA_integer_), counted = "got a D, F or withdrawal",
               chance = tibble::tibble(chance = last$chance_pts, beyond = abs(gap) > last$chance_pts))
}

#' A pair's terms, as the table behind its chart
#'
#' @param detail build_course_pair_detail() output.
#' @return One row a term: `term`, `n_student_terms`, `dfw_with_pct`,
#'   `dfw_expected_pct`, `gap_pts`, `chance_pts` (how far chance alone could
#'   move it), `beyond` (the gap is larger) and `in_line` ("Yes", or why not).
course_pair_term_table <- function(detail) {
  .course_pair_detail_check(detail)
  rows <- detail$by_term
  tibble::tibble(
    term = rows$term, n_student_terms = rows$n_student_terms, dfw_with_pct = rows$dfw_with_pct,
    dfw_expected_pct = rows$dfw_expected_pct, gap_pts = rows$dfw_with_pct - rows$dfw_expected_pct,
    chance_pts = rows$chance_pts, beyond = abs(gap_pts) > chance_pts,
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
#'   `dfw_with_pct`, `dfw_expected_pct`, `gap_pts`, `chance_pts` and `beyond`
#'   (each NA where not shown).
course_pair_group_table <- function(detail) {
  .course_pair_detail_check(detail)
  g <- detail$groups
  hide <- function(x) if_else(g$shown, x, NA_real_)
  tibble::tibble(
    dimension = unname(STUDENT_GROUP_DIMENSIONS[g$dimension]), group = g$group,
    took_both = if_else(g$shown, fmt_count(g$n_student_terms), paste("fewer than", detail$meta$group_min_n)),
    dfw_with_pct = hide(g$dfw_with_pct), dfw_expected_pct = hide(g$dfw_expected_pct), gap_pts = hide(g$gap_pts),
    chance_pts = hide(g$chance_pts), beyond = if_else(g$shown, abs(g$gap_pts) > g$chance_pts, NA)
  )
}

#' A pair with each third course
#'
#' @param detail build_course_pair_detail() output.
#' @return One row a third course, most students first: `third_course`,
#'   `n_student_terms`, `dfw_with_pct`, `dfw_expected_pct`, `gap_pts`,
#'   `chance_pts` (how far chance alone could move it) and `beyond` (the gap
#'   is larger).
course_pair_third_table <- function(detail) {
  .course_pair_detail_check(detail)
  t <- detail$thirds
  tibble::tibble(
    third_course = t$third_course, n_student_terms = t$n_student_terms, dfw_with_pct = t$dfw_with_pct,
    dfw_expected_pct = t$dfw_expected_pct, gap_pts = t$gap_pts,
    chance_pts = t$chance_pts, beyond = abs(t$gap_pts) > t$chance_pts
  )
}

# ── How it is counted ─────────────────────────────────────────────────────────

# Who is compared with whom, for the students the page read.
.course_pairs_like_note <- function(m) {
  continuing <- paste0("continuing students who came into the term with a similar GPA (in these ranges: ", paste(m$gpa_bands, collapse = ", "), ")")
  first <- paste0("first-term students with a similar high-school GPA (", paste(m$hs_gpa_bands, collapse = ", "), ")")
  # A first-term student is one with no GPA here yet: nearly all are in their
  # first term, a few in a later one with no letter grade before it.
  paste0("Similar students are in the same course and the same term. They are ",
         switch(m$students, continuing = continuing, first_term = first, all = paste0(continuing, ", or ", first)), ".",
         if (m$students != "continuing") " A first-term student is one with no GPA from earlier terms here." else "")
}

#' A section's "How this is counted" lines
#'
#' @param payload build_course_pairs() output.
#' @param which "count" (How Many Pairs Stand Out), "list" (either list) or
#'   "closer" (One Pair, Closer).
#' @return The parts of the dialog, for cedar_method_notes().
course_pairs_method_notes <- function(payload, which) {
  .course_pairs_check(payload)
  m <- payload$meta
  t <- payload$totals
  start <- "We start with the courses each student was graded in, or withdrew from late, in the same term on the same campus. Two courses are a pair when at least one student took both."
  pair <- paste0("We look at a pair only when at least ", m$min_n, " students took both. We look at it twice, once for each course: the grades in ",
                 "the first course when the second is taken with it, and the other way round.")
  expected <- c(
    paste0("For each pair we compare two groups of the course's students: those who took the other course in the same term, and ",
           "similar students who did not. ", .course_pairs_like_note(m)),
    paste0("We take the DFW rate of the students who did not take the other course, and adjust it to the same mix of GPAs as those who ",
           "did. That is the rate of similar students. The gap is the rate of the students who took both minus it."))
  listed <- paste0("We list a pair when the gap is larger than we would expect from chance alone (", m$z_min, " or more standard errors). It must also go ",
                   "the same way in at least ", m$min_terms, " terms with ", m$min_term_n, " or more students who took both, and in most such terms.")
  many <- paste0("We made ", fmt_count(payload$n_pairs_read), " of these comparisons. With that many, chance alone would put about ", fmt_count(payload$n_by_chance),
                 " past the first test on each side.")
  left_out <- c(
    "A course and its own lab or other half, when their numbers differ only in the last letter.",
    paste0(fmt_count(t$n_invalid), " of ", fmt_count(t$n_graded), " attempts, because the student's earlier grades are not on record and we cannot ",
           "tell what GPA they came in with.",
           switch(m$students,
                  continuing = paste0(" Another ", fmt_count(t$n_first_term), " were by first-term students, whom you have chosen to leave out."),
                  first_term = paste0(" Another ", fmt_count(t$n_continuing), " were by continuing students, whom you have chosen to leave out."),
                  all = "")),
    "Courses dropped early, and courses with no grade yet.")
  nothing <- paste0(
    "Some students failed every course that term: they had two or more graded courses, on any campus, and a D, F or withdrawal in each. They account for ",
    sprintf("%.1f%%", course_pairs_passed_none_pct(payload)), " of the DFW grades here. They would have failed this course whatever they took with it, so ",
    "we also make each comparison without them. A pair is still listed then only if it passes the same tests again.")
  not_cause <- "Students who take two courses together may differ from those who do not in ways a GPA does not show. A gap does not show that one course makes the other harder."
  usual <- c(
    paste0("Some students get more D, F and withdrawal grades in all their courses than similar students do, so a course they ",
           "take turns up beside many others on the first list. So for each pair we also work out what to expect of the students ",
           "who took both: how much more, or less, often they got a D, F or withdrawal than similar students in their other ",
           "courses that term, leaving out the first course and its lab, carried over to the first course. We carry it over in ",
           "proportion to the odds, not point for point, so a course few students fail is not expected to show the gap of one ",
           "many fail."),
    paste0("A pair goes past what their other courses predict when its rate is further from that than chance explains (",
           m$z_min, " or more standard errors), in the list's direction. When fewer than ", m$min_n, " of their attempts in ",
           "other courses can be compared, or none of them failed on one side, there is nothing to expect and the table shows ",
           "a dash."))
  switch(
    which,
    count = list(start = start, count = c(pair, METHOD_DFW_WORDS, nothing), compare = c(expected, listed, many, usual),
                 left_out = left_out, caution = not_cause, statistics = "course-pairs#the-comparison"),
    list = list(
      start = "We take every pair that passed the tests described in the first section.",
      count = c(METHOD_DFW_WORDS,
                "The pairs are listed by how many DFW grades the gap adds up to: the number of students who took both, times the gap. The largest comes first.",
                nothing),
      compare = c(expected, listed, many, usual, cedar_gap_chance_note()), caution = not_cause, statistics = "course-pairs#the-comparison"),
    closer = list(
      start = "We take one pair and repeat the comparison in three ways.",
      count = METHOD_DFW_WORDS,
      compare = c(
        expected,
        paste0("By group: we compare a group's students who took both courses with similar students from the same group who did not."),
        "With a third course: we compare the students who took both of the other courses with similar students who did not take both.",
        cedar_gap_chance_note()),
      left_out = c(
        paste0("A group with fewer than ", COURSE_PAIRS_GROUP_MIN_N, " students who took both shows no rate."),
        paste0("A third course is listed when at least ", m$min_n, " students took all three.")),
      caution = c("Each way divides the students into smaller groups, so more of the differences will be chance.", not_cause),
      statistics = "course-pairs#one-pair"),
    stop("[course-pairs-view.R] no method notes for '", which, "'.", call. = FALSE)
  )
}

#' Why a listed pair is not a finding about the pairing
#'
#' @return One line, shown open over the lists.
course_pairs_caveat <- function() {
  paste("A pair on these lists is a place to look, not proof that taking one course makes the other harder or easier:",
        "students who take both may differ in ways their GPA does not show.")
}
