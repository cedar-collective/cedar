# Bird's Eye > Repeated Courses: the page's scope, and what it draws from
# get_repeat_courses() (R/cones/repeat-courses.R), get_repeat_followup()
# (R/cones/repeat-followup.R) and get_repeat_endings() (R/cones/repeat-endings.R).
#
# The page reads undergraduate courses, one term type at a time, at the campuses
# and for the colleges or departments picked, so a department reads the courses
# it offers. Its line leaves out the terms in the first year of the data
# (REPEATS_HISTORY_TERMS): a DFW grade before the data begins is not seen, so
# those terms count too few repeats.
#
# Exported functions:
#   repeated_courses_default_scope(campuses), repeated_courses_page_scope(...),
#   repeated_courses_opt(scope, edges), build_repeated_courses(tables, scope)
#   describe_repeated_courses_scope(r, dims), prepare_repeat_share_plot_data(r),
#   repeat_course_table(r, by), prepare_repeat_course_bars(r, by),
#   plot_repeat_course_bars(bars), prepare_repeat_pass_plot_data(r, order),
#   plot_repeat_pass(plot_data), repeat_followup_table(r),
#   prepare_repeat_followup_plot_data(r), plot_repeat_followup(plot_data),
#   repeat_endings_table(r), prepare_repeat_endings_plot_data(r),
#   plot_repeat_endings(plot_data), repeated_courses_method_notes(r, section)

REPEATED_COURSES_TERM_TYPES <- c(Fall = "fall", Spring = "spring", Summer = "summer")
REPEATED_COURSES_LEVELS <- c("lower", "upper")
REPEATED_COURSES_RANKS <- c("Most repeats" = "count", "Largest share of attempts" = "rate")
REPEATED_COURSES_CHART_N <- 15L
# How Do They Pass? orders its courses, and the fewest repeats it draws one for:
# under 20, one student moves the rate by more than 5 points, and the lowest
# rates are the smallest courses'.
REPEAT_PASS_ORDERS <- c("Lowest pass rate" = "lowest", "Widest gap" = "gap")
REPEAT_PASS_MIN_N <- 20L
# A term is drawn when the data holds the whole year before it.
REPEATS_HISTORY_TERMS <- 100L

#' The scope the page opens on; the preload builds the same one
#' @param campuses The teaching campuses offered.
repeated_courses_default_scope <- function(campuses) {
  list(term_type = "fall", campus = intersect(CEDAR_CAMPUS_DEFAULT, campuses), college = NULL, dept = NULL)
}

#' One scope of the page in one form, so picks in another order share a result
#' @param term_type One of REPEATED_COURSES_TERM_TYPES.
#' @param campus,college,dept Codes; NULL or empty reads every one.
repeated_courses_page_scope <- function(term_type, campus = NULL, college = NULL, dept = NULL) {
  term_type <- as.character(term_type)
  if (length(term_type) != 1L || !term_type %in% REPEATED_COURSES_TERM_TYPES) {
    stop("[repeated-courses.R] The page takes one term type: ",
         paste(REPEATED_COURSES_TERM_TYPES, collapse = ", "), ".", call. = FALSE)
  }
  codes <- function(x) { x <- sort(unique(as.character(x))); if (length(x)) x else NULL }
  list(term_type = term_type, campus = codes(campus), college = codes(college), dept = codes(dept))
}

#' The options get_repeat_courses() builds a scope under
repeated_courses_opt <- function(scope, edges) {
  list(term_type = scope$term_type, campus = scope$campus, college = scope$college, dept_code = scope$dept,
       level = REPEATED_COURSES_LEVELS, data_edges = edges)
}

# Who Takes It Again: the groupings in the order drawn, each named for a reader
# (everyone and class standing are the cone's own), and the fewest D, F and W
# grades a group needs to be listed: under 30, one student moves a share by
# more than 3 points.
REPEAT_FOLLOWUP_GROUPINGS <- c(all = "Every student", standing = "Class standing", STUDENT_GROUP_DIMENSIONS)
REPEAT_FOLLOWUP_MIN_N <- 30L
# The chart draws a group with this share of the D, F and W grades; the table
# lists every one.
REPEAT_FOLLOWUP_CHART_MIN_SHARE <- 0.01
REPEAT_FOLLOWUP_PARTS <- c(again = "Took the course again", enrolled = "Enrolled, did not take it again",
                           gone = "Did not enroll again")

# Finished or Left: the two endings and the four parts, named for a reader, and
# the fewest students an ending needs to be given shares.
REPEAT_ENDING_LABELS <- c(finished = "Finished a degree", left = "Left without one")
REPEAT_ENDING_PART_LABELS <- c(none = "No D, F or W", repeated = "Repeated a course",
                               later = "Enrolled again, repeated none", last = "Only in their last term")
REPEAT_ENDING_MIN_N <- 30L

#' Everything the page draws, for one scope
#' @param tables `attempts`, `student_terms`, `programs`, `degrees`, `edges`.
#' @param scope repeated_courses_page_scope() output.
#' @return get_repeat_courses() output with `followup`, get_repeat_followup()'s,
#'   and `endings`, get_repeat_endings()'. A scope with no graded attempt (a
#'   department with no undergraduate course) is `list(nothing = TRUE)`.
build_repeated_courses <- function(tables, scope) {
  missing <- setdiff(c("attempts", "student_terms", "programs", "degrees", "edges"), names(tables)[!vapply(tables, is.null, logical(1))])
  if (length(missing)) stop("[repeated-courses.R] The page needs: ", paste(missing, collapse = ", "), ".", call. = FALSE)
  opt <- repeated_courses_opt(scope, tables$edges)
  if (nrow(prepare_dfw_attempts(tables$attempts, opt)) == 0L) return(list(nothing = TRUE))
  r <- get_repeat_courses(tables$attempts, opt)
  r$followup <- get_repeat_followup(tables$attempts, tables$student_terms, student_term_group_tables(tables$programs), opt)
  r$endings <- get_repeat_endings(tables$attempts, tables$student_terms, tables$programs, tables$degrees, opt)
  r
}

#' What the page read, as the scope bar's facts
#' @param r get_repeat_courses() output.
#' @param dims The dimension tables, to name colleges and departments.
describe_repeated_courses_scope <- function(r, dims) {
  m <- r$meta
  named <- function(codes, names_) paste(dplyr::coalesce(unname(names_[codes]), codes), collapse = ", ")
  units <- unit_names(dims)
  c(list(Campus = if (length(m$campus)) paste(m$campus, collapse = ", ") else "every campus"),
    if (length(m$college)) list(College = named(m$college, college_code_names(dims))),
    if (length(m$dept_code)) list(Department = named(m$dept_code, stats::setNames(units$dept_name, units$dept_code))),
    list(Courses = "undergraduate",
         `Courses ranked over` = paste(vapply(m$window_terms, fmt_term, character(1)), collapse = ", "),
         Attempts = fmt_count(r$totals$n_attempts), Repeats = fmt_count(r$totals$n_repeat),
         `Grades through` = fmt_term(m$graded_edge)))
}

#' Repeats as a share of attempts, term by term: plot_rate_lines()'s rows
prepare_repeat_share_plot_data <- function(r) {
  t <- r$terms[r$terms$term >= r$meta$history_from + REPEATS_HISTORY_TERMS, , drop = FALSE]
  rows <- tibble::tibble(line = factor(rep("Repeats", nrow(t))), term = t$term, pct = t$repeat_pct,
                         k = t$n_repeat, n = t$n_attempts, everyone = FALSE)
  rows$term_label <- term_axis_factor(rows$term)
  rows$hover <- sprintf("%s<br>%s repeats of %s attempts (%.1f%%)", as.character(rows$term_label),
                        fmt_count(rows$k), fmt_count(rows$n), rows$pct)
  rows
}

# The listed courses with a repeat, in the order picked.
.repeat_ranked <- function(r, by) {
  if (length(by) != 1L || !by %in% REPEATED_COURSES_RANKS) {
    stop("[repeated-courses.R] by must be one of ", paste(REPEATED_COURSES_RANKS, collapse = ", "), ".", call. = FALSE)
  }
  rows <- r$courses[r$courses$listed & r$courses$n_repeat > 0, , drop = FALSE]
  if (by == "rate") rows <- rows[order(-rows$repeat_pct, -rows$n_repeat), , drop = FALSE]
  rows$label <- .dfw_view_label(rows$subject_course, rows$campus)
  rows
}

#' The table behind both charts: every listed course with a repeat
repeat_course_table <- function(r, by = "count") {
  rows <- .repeat_ranked(r, by)
  gap <- rate_gap_chance(rows$n_repeat_pass, rows$n_repeat, rows$n_first_pass, rows$n_first)
  known <- !is.na(rows$repeat_pass_pct) & !is.na(rows$first_pass_pct)
  tibble::tibble(subject_course = rows$subject_course, campus = rows$campus, n_attempts = rows$n_attempts,
                 n_repeat = rows$n_repeat, repeat_share = rows$repeat_pct / 100,
                 repeat_pass = rows$repeat_pass_pct / 100, first_pass = rows$first_pass_pct / 100,
                 gap_pts = ifelse(known, gap$gap, NA_real_), chance = ifelse(known, gap$chance, NA_real_))
}

#' The first courses in the order picked, a bar each
prepare_repeat_course_bars <- function(r, by = "count", n = REPEATED_COURSES_CHART_N) {
  bars <- utils::head(.repeat_ranked(r, by), n)[, c("label", "n_attempts", "n_repeat", "repeat_pct")]
  attr(bars, "rank_by") <- by
  bars
}

#' @param bars prepare_repeat_course_bars() output.
plot_repeat_course_bars <- function(bars) {
  by <- attr(bars, "rank_by")
  if (is.null(by)) stop("[repeated-courses.R] bars must come from prepare_repeat_course_bars().", call. = FALSE)
  said <- paste0(fmt_count(bars$n_repeat), " of ", fmt_count(bars$n_attempts), " \u00b7 ",
                 sprintf("%.1f%%", bars$repeat_pct))
  p <- plotly::plot_ly(
    x = if (by == "rate") bars$repeat_pct else bars$n_repeat, y = bars$label, type = "bar", orientation = "h",
    marker = list(color = unname(CEDAR_PALETTE)[[1]]), text = said, textposition = "outside", cliponaxis = FALSE,
    hovertext = paste0(bars$label, "<br>", fmt_count(bars$n_repeat), " repeats of ", fmt_count(bars$n_attempts),
                       " attempts (", sprintf("%.1f%%", bars$repeat_pct), ")"), hoverinfo = "text")
  xaxis <- if (by == "rate") list(title = "Repeats as a share of attempts", ticksuffix = "%", rangemode = "tozero")
           else list(title = "Repeats", separatethousands = TRUE)
  plotly::layout(p, showlegend = FALSE, xaxis = xaxis, margin = list(l = 140, r = 130),
                 yaxis = list(title = "", categoryorder = "array", categoryarray = rev(bars$label)))
}

#' The courses' two pass rates, a row a course, in the order picked
#'
#' @param r get_repeat_courses() output.
#' @param order One of REPEAT_PASS_ORDERS: the lowest pass rate among repeats
#'   first, or the widest gap below first attempts first.
#' @param n The most courses drawn.
#' @return The listed courses with REPEAT_PASS_MIN_N repeats and a rate for
#'   first attempts too: `row` (course, campus and its repeats), `repeat_pct`,
#'   `first_pct`, `gap` (repeats minus first attempts, points), `hover_repeat`
#'   and `hover_first`.
prepare_repeat_pass_plot_data <- function(r, order = "lowest", n = REPEATED_COURSES_CHART_N) {
  if (length(order) != 1L || !order %in% REPEAT_PASS_ORDERS) {
    stop("[repeated-courses.R] order must be one of ", paste(REPEAT_PASS_ORDERS, collapse = ", "), ".", call. = FALSE)
  }
  rows <- .repeat_ranked(r, "count")
  rows <- rows[rows$n_repeat >= REPEAT_PASS_MIN_N & !is.na(rows$repeat_pass_pct) & !is.na(rows$first_pass_pct), , drop = FALSE]
  behind <- rate_gap_chance(rows$n_repeat_pass, rows$n_repeat, rows$n_first_pass, rows$n_first)
  d <- tibble::tibble(
    row = paste0(rows$label, " \u00b7 ", fmt_count(rows$n_repeat), " repeats"),
    repeat_pct = rows$repeat_pass_pct, first_pct = rows$first_pass_pct, gap = behind$gap,
    hover_repeat = paste0(rows$label, "<br>Repeats: ", fmt_count(rows$n_repeat_pass), " of ", fmt_count(rows$n_repeat),
                          " passed (", sprintf("%.1f%%", rows$repeat_pass_pct), ")<br>",
                          fmt_points(behind$gap, chance = behind$chance), " against first attempts"),
    hover_first = paste0(rows$label, "<br>First attempts: ", fmt_count(rows$n_first_pass), " of ", fmt_count(rows$n_first),
                         " passed (", sprintf("%.1f%%", rows$first_pass_pct), ")"))
  utils::head(d[if (order == "gap") order(d$gap) else order(d$repeat_pct), , drop = FALSE], n)
}

#' Each course's two pass rates as two dots on one line, the percent beside each
#'
#' The axis is 0 to 100% in every order and scope, so a dot means the same
#' wherever it is drawn.
#' @param plot_data prepare_repeat_pass_plot_data() output, at least one row.
plot_repeat_pass <- function(plot_data) {
  if (nrow(plot_data) == 0L) stop("[repeated-courses.R] plot_repeat_pass() needs a course to draw.", call. = FALSE)
  first <- CEDAR_SEMANTIC_COLORS[["reference"]]
  repeats <- unname(CEDAR_PALETTE)[[1]]
  rows <- plot_data$row
  # Each percent on the outer side of its dot, so the two never meet.
  lower <- plot_data$repeat_pct <= plot_data$first_pct
  side <- function(left) ifelse(left, "middle left", "middle right")
  p <- plotly::plot_ly(height = repeat_pass_plot_height(nrow(plot_data)))
  p <- plotly::add_trace(
    p, x = c(rbind(plot_data$repeat_pct, plot_data$first_pct, NA)), y = c(rbind(rows, rows, NA)),
    type = "scatter", mode = "lines", line = list(color = first, width = 1.5), showlegend = FALSE, hoverinfo = "skip")
  dots <- function(p, x, name, color, left, hover) plotly::add_trace(
    p, x = x, y = rows, type = "scatter", mode = "markers+text", name = name, marker = list(color = color, size = 10),
    text = paste0("  ", sprintf("%.0f%%", x), "  "), textposition = side(left), cliponaxis = FALSE,
    hovertext = hover, hoverinfo = "text")
  p <- dots(p, plot_data$repeat_pct, "Repeats", repeats, lower, plot_data$hover_repeat)
  p <- dots(p, plot_data$first_pct, "First attempts", first, !lower, plot_data$hover_first)
  plotly::layout(
    p, xaxis = list(title = "Passed", ticksuffix = "%", range = c(-4, 104), tickvals = seq(0, 100, 20), zeroline = FALSE),
    yaxis = list(title = "", categoryorder = "array", categoryarray = rev(rows), automargin = TRUE),
    legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"), margin = list(t = 50))
}

#' The chart's height in pixels, by its rows
repeat_pass_plot_height <- function(n_rows) 110L + 26L * as.integer(n_rows)

#' What each group did in the year after a D, F or W
#'
#' @param r build_repeated_courses() output.
#' @return One row per group with REPEAT_FOLLOWUP_MIN_N D, F and W grades:
#'   `grouping`, `grouping_label`, `group`, `n_dfw`, the three counts and their
#'   shares of `n_dfw` (`again_pct`, `enrolled_pct`, `gone_pct`), `gap` (took it
#'   again, points against the grouping's other students) with its `chance`, and
#'   `series` (took it again, each judged term with enough students) with
#'   `series_terms`.
repeat_followup_table <- function(r) {
  g <- r$followup$groups
  g <- g[g$n_dfw >= REPEAT_FOLLOWUP_MIN_N, , drop = FALSE]
  gap <- rate_gap_chance(g$n_again, g$n_dfw, g$others_again, g$others_dfw)
  # Beside too few other students, no gap.
  read <- g$others_dfw >= REPEAT_FOLLOWUP_MIN_N
  terms <- r$followup$by_term
  terms <- terms[terms$n_dfw >= REPEAT_FOLLOWUP_MIN_N, , drop = FALSE]
  own <- lapply(seq_len(nrow(g)), function(i) {
    terms[terms$grouping == g$grouping[[i]] & terms$group == g$group[[i]], , drop = FALSE]
  })
  pct <- function(k) 100 * k / g$n_dfw
  g %>%
    dplyr::mutate(
      grouping_label = unname(REPEAT_FOLLOWUP_GROUPINGS[grouping]),
      again_pct = pct(n_again), enrolled_pct = pct(n_enrolled), gone_pct = pct(n_gone),
      gap = ifelse(read, .env$gap$gap, NA_real_), chance = ifelse(read, .env$gap$chance, NA_real_),
      series = lapply(own, function(t) 100 * t$n_again / t$n_dfw), series_terms = lapply(own, function(t) t$term))
}

#' Each group's year, cut into its three parts: plot_repeat_followup()'s rows
#' @return One row per part of each group drawn (REPEAT_FOLLOWUP_CHART_MIN_SHARE
#'   of the grades, and never the students whose standing is not known): `row`
#'   (the group's name), `grouping`, `part` (a factor), `pct` and `hover`.
prepare_repeat_followup_plot_data <- function(r) {
  d <- repeat_followup_table(r)
  every <- sum(d$n_dfw[d$grouping == REPEAT_FOLLOWUP_ALL])
  d <- d[d$n_dfw >= REPEAT_FOLLOWUP_CHART_MIN_SHARE * every & d$group != CLASSIFICATION_NOT_KNOWN, , drop = FALSE]
  parts <- lapply(names(REPEAT_FOLLOWUP_PARTS), function(k) {
    n <- d[[paste0("n_", k)]]
    pct <- d[[paste0(k, "_pct")]]
    tibble::tibble(row = d$group, grouping = d$grouping, part = REPEAT_FOLLOWUP_PARTS[[k]], pct = pct,
                   hover = paste0(d$group, "<br>", REPEAT_FOLLOWUP_PARTS[[k]], ": ", fmt_count(n), " of ",
                                  fmt_count(d$n_dfw), " (", sprintf("%.1f%%", pct), ")", recycle0 = TRUE))
  })
  rows <- dplyr::bind_rows(parts)
  rows$part <- factor(rows$part, levels = unname(REPEAT_FOLLOWUP_PARTS))
  rows
}

#' One bar a group, cut into what its students did in the year after
#' @param plot_data prepare_repeat_followup_plot_data() output, at least one row.
plot_repeat_followup <- function(plot_data) {
  .plot_parts_of_whole(plot_data, c(unname(CEDAR_PALETTE)[[1]], CEDAR_SEMANTIC_COLORS[["reference"]],
                                    CEDAR_SEMANTIC_COLORS[["warning"]]),
                       "Share of D, F and W grades", repeat_followup_plot_height(dplyr::n_distinct(plot_data$row)))
}

#' The chart's height in pixels, by its rows
repeat_followup_plot_height <- function(n_rows) 120L + 26L * as.integer(n_rows)

# A part thinner than this holds no label: its percent is in the hover and the table.
PARTS_LABEL_MIN_PCT <- 2

# One bar a `row`, cut into its `part`s (a factor, drawn in its order, a colour
# each), with a line between one `grouping` and the next.
.plot_parts_of_whole <- function(plot_data, colors, x_title, height) {
  if (nrow(plot_data) == 0L) stop("[repeated-courses.R] a chart of parts needs a row to draw.", call. = FALSE)
  groups <- plot_data[!duplicated(plot_data$row), , drop = FALSE]
  n <- nrow(groups)
  colors <- stats::setNames(colors, levels(plot_data$part))
  p <- plotly::plot_ly(height = height)
  for (k in levels(plot_data$part)) {
    rows <- plot_data[plot_data$part == k, , drop = FALSE]
    p <- plotly::add_trace(
      p, x = rows$pct, y = rows$row, type = "bar", orientation = "h", name = k,
      marker = list(color = colors[[k]], line = list(width = 0)), text = ifelse(rows$pct < PARTS_LABEL_MIN_PCT, "", sprintf("%.0f%%", rows$pct)),
      textposition = "inside", insidetextanchor = "middle", textangle = 0, constraintext = "none",
      insidetextfont = list(size = 12, color = text_on_fill(colors[[k]])), hovertext = rows$hover, hoverinfo = "text")
  }
  # Row k from the top sits at n - k.
  ends <- which(groups$grouping[-1] != groups$grouping[-n])
  plotly::layout(
    p, barmode = "stack", bargap = 0.25,
    shapes = lapply(ends, function(k) {
      list(type = "line", xref = "paper", yref = "y", x0 = 0, x1 = 1, y0 = n - k - 0.5, y1 = n - k - 0.5,
           line = list(color = CEDAR_SEMANTIC_COLORS[["other"]], width = 1))
    }),
    xaxis = list(title = x_title, ticksuffix = "%", range = c(0, 100), zeroline = FALSE),
    yaxis = list(title = "", categoryorder = "array", categoryarray = rev(groups$row), automargin = TRUE),
    legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom", traceorder = "normal"), margin = list(t = 50))
}

#' How the time here of students who finished, and who left, went
#' @param r build_repeated_courses() output.
#' @return One row per ending with REPEAT_ENDING_MIN_N students: `ending`,
#'   `label`, `n_students`, a count and a share (0-100) per part (`n_none`,
#'   `none_pct`, ...).
repeat_endings_table <- function(r) {
  # Widened before it is narrowed, so an empty scope keeps every column.
  wide <- tidyr::pivot_wider(r$endings$endings, id_cols = c("ending", "n_students"), names_from = "part",
                             values_from = "n", names_prefix = "n_")
  wide <- wide[wide$n_students >= REPEAT_ENDING_MIN_N, , drop = FALSE]
  for (k in REPEAT_ENDING_PARTS) wide[[paste0(k, "_pct")]] <- 100 * wide[[paste0("n_", k)]] / wide$n_students
  dplyr::mutate(wide, label = unname(REPEAT_ENDING_LABELS[ending]), .after = "ending")
}

#' Each ending's students, cut into the four parts: plot_repeat_endings()' rows
#' @return `row` (the ending and its students), `grouping` (one), `part` (a
#'   factor), `pct` and `hover`, with the entering classes as the attribute
#'   `classes`.
prepare_repeat_endings_plot_data <- function(r) {
  d <- repeat_endings_table(r)
  rows <- dplyr::bind_rows(lapply(REPEAT_ENDING_PARTS, function(k) {
    n <- d[[paste0("n_", k)]]
    pct <- d[[paste0(k, "_pct")]]
    part <- REPEAT_ENDING_PART_LABELS[[k]]
    tibble::tibble(row = paste0(d$label, " \u00b7 ", fmt_count(d$n_students), " students", recycle0 = TRUE),
                   grouping = rep("ending", nrow(d)), part = part, pct = pct,
                   hover = paste0(d$label, "<br>", part, ": ", fmt_count(n), " of ", fmt_count(d$n_students),
                                  " students (", sprintf("%.1f%%", pct), ")", recycle0 = TRUE))
  }))
  rows$part <- factor(rows$part, levels = unname(REPEAT_ENDING_PART_LABELS))
  attr(rows, "classes") <- r$endings$meta$class_terms
  rows
}

#' One bar an ending, cut into the four parts
#' @param plot_data prepare_repeat_endings_plot_data() output, at least one row.
plot_repeat_endings <- function(plot_data) {
  .plot_parts_of_whole(
    plot_data, c(CEDAR_SEMANTIC_COLORS[["neutral"]], unname(CEDAR_PALETTE)[[1]], CEDAR_SEMANTIC_COLORS[["reference"]],
                 CEDAR_SEMANTIC_COLORS[["warning"]]),
    paste("Share of first-time students who entered in", .list_terms(attr(plot_data, "classes"), "or")),
    REPEAT_ENDINGS_PLOT_HEIGHT)
}
REPEAT_ENDINGS_PLOT_HEIGHT <- 220L

# "Fall 2019 and Fall 2020"
.list_terms <- function(terms, word = "and") {
  said <- vapply(terms, fmt_term, character(1))
  if (length(said) < 2L) return(paste(said))
  paste(paste(utils::head(said, -1L), collapse = ", "), word, utils::tail(said, 1L))
}

#' How each section is counted: cedar_method_notes()' arguments
#' @param section "share", "courses", "followup" or "endings".
repeated_courses_method_notes <- function(r, section) {
  m <- r$meta
  if (length(section) != 1L || !section %in% c("share", "courses", "followup", "endings")) {
    stop("[repeated-courses.R] section is share, courses, followup or endings.", call. = FALSE)
  }
  start <- paste0(
    "We start with every graded attempt and late withdrawal in undergraduate courses, ", m$term_type,
    " terms only, at the campuses and for the colleges or departments picked. An attempt is one student in one ",
    "course in one term.")
  repeat_is <- paste(
    "An attempt is a repeat when the student got a D, F or W in the same course in an earlier term and had not",
    "passed it since. The earlier attempt can be in any term and on any campus. A C- counts as not passing, as on DFW Rates.")
  before <- paste0(
    "The data begins in ", fmt_term(m$history_from), ". A student who did not pass a course before then, or at another ",
    "institution, looks like a first-time student here.")
  left_out <- c(
    "A course dropped before the drop deadline is not an attempt, and does not make the next one a repeat.",
    "A student who passed a course and takes it again is in the attempts and is not a repeat.")
  if (section == "followup") {
    f <- r$followup$meta
    over <- if (length(f$window_terms)) paste(vapply(f$window_terms, fmt_term, character(1)), collapse = ", ")
            else "no term with a full year after it"
    return(list(
      start = paste0("We start with every D, F and W in undergraduate courses at the campuses and for the colleges or ",
                     "departments picked, over ", over, ". A student with two is counted twice. A C- counts as not ",
                     "passing, as on DFW Rates."),
      count = c(
        "We look at the year after each one: the next three terms, summer included.",
        paste("Took the course again: a grade or late withdrawal in the same course, on any campus. Enrolled, did not",
              "take it again: enrolled at UNM in at least one of those terms. Did not enroll again: in none of them."),
        paste("Class standing is the student's when the term began. New students were in their first term here; the",
              "freshmen are continuing students whose credits still placed them in a freshman semester. Pell eligibility, first generation, gender, and race",
              "and ethnicity are what was on file that term.")),
      left_out = c(
        paste0("A grade whose year is not over is not judged: ", fmt_count(f$n_too_recent), " of them, after ",
               fmt_term(f$judged_through), "."),
        paste0("Left out: ", fmt_count(f$n_passed_before), " by students who had already passed the course, and ",
               fmt_count(f$n_degree), " in the term the student finished a degree."),
        paste0("A group with fewer than ", REPEAT_FOLLOWUP_MIN_N, " D, F and W grades is not listed, and the chart leaves out ",
               "groups with under 1% of them. A student with ",
               "nothing on file is in no group for that question.")),
      compare = paste(
        "The gap is a group's share who took the course again minus everyone else's, in points. The \u00b1 after it is how",
        "far it could move just from which students happened to be counted (two standard errors)."),
      caution = paste(
        "Not taking a course again is not always a setback: a student may have changed majors, taken another course in",
        "its place, or not needed it. The groups also take different courses, and they overlap."),
      current = paste0("Grades are complete through ", fmt_term(f$graded_edge), ".")))
  }
  if (section == "endings") {
    e <- r$endings$meta
    who <- if (length(e$class_terms)) {
      paste0("We start with first-time students who entered in ", .list_terms(e$class_terms),
             ": the latest fall classes with ", e$years, " years behind them, up to three.")
    } else {
      paste("No fall class has", e$years, "years behind it yet, so no student is counted.")
    }
    return(list(
      start = paste0(who, " Each student is counted once, over every term since they entered, ",
                     "whichever term type is picked. Only undergraduate courses at the campuses and for the colleges or ",
                     "departments picked are read."),
      count = c(
        paste("Finished a degree: a degree or certificate awarded here since they entered. Left without one: no degree, and",
              "not enrolled in the two regular terms after their last one."),
        paste("Repeated a course: took at least one course again after a D, F or W in it. Enrolled again, repeated none:",
              "came back for a later term after a D, F or W and took none of those courses again. Only in their last term:",
              "every D, F and W came in the last term they enrolled, so no term followed in which to repeat one."),
        "A C- counts as not passing, as on DFW Rates."),
      left_out = c(
        paste0(fmt_count(e$n_here), " students of these classes have neither finished nor left, and ",
               fmt_count(e$n_no_attempt), " more took none of the courses read. Neither is counted."),
        "Transfer students are left out, because their courses elsewhere are not seen.",
        paste0("With fewer than ", REPEAT_ENDING_MIN_N, " students a bar is not drawn.")),
      caution = paste(
        "This does not show that repeating a course helps a student finish. Students who finished were here longer and",
        "took more courses, so they had more chances both to get a D, F or W and to repeat a course."),
      current = paste0("Grades are complete through ", fmt_term(m$graded_edge), ".")))
  }
  if (section == "share") {
    return(list(
      start = start, count = c(repeat_is, "The share is a term's repeats divided by all its attempts."),
      left_out = c(left_out, paste(
        before, "The terms in the first year of the data are left off the line, because most of their repeats cannot be seen.",
        "The next few terms still read a little low: a student who came back after more than a year is missed there.")),
      current = paste0("Grades are complete through ", fmt_term(m$graded_edge), ".")))
  }
  list(
    start = c(start, paste0("The courses are read over ",
                            paste(vapply(m$window_terms, fmt_term, character(1)), collapse = ", "),
                            " together. A course taught on two campuses is two rows.")),
    count = c(repeat_is, "The share is a course's repeats divided by all its attempts.", paste(
      "Passed is the share of attempts that ended in a C or better, or CR. It is given for a course's repeats and",
      "for its first attempts: students with no earlier attempt in it.")),
    left_out = c(left_out, paste0("A course with fewer than ", m$min_window_n, " attempts is not listed, and a pass rate over fewer than ",
                                  m$min_kind_n, " attempts is not given. The Do They Pass? chart draws courses with ",
                                  REPEAT_PASS_MIN_N, " repeats or more: in a smaller course one student moves the rate by more than 5 points."),
                 before),
    compare = paste(
      "The gap is the repeats' pass rate minus the first attempts', in points. The \u00b1 after it is how far it could move",
      "just from which students happened to take the course (two standard errors)."),
    caution = paste(
      "Students repeating a course have already not passed it once, so the gap between the two pass rates does not",
      "show what repeating a course does."),
    current = paste0("Grades are complete through ", fmt_term(m$graded_edge), "."))
}
