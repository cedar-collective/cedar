# Bird's Eye > Repeated Courses: the page's scope, and what it draws from
# get_repeat_courses() (R/cones/repeat-courses.R).
#
# The page reads undergraduate courses, one term type at a time, at the campuses
# and for the colleges or departments picked, so a department reads the courses
# it offers. Its line leaves out the terms in the first year of the data
# (REPEATS_HISTORY_TERMS): a DFW grade before the data begins is not seen, so
# those terms count too few repeats.
#
# Exported functions:
#   repeated_courses_default_scope(campuses), repeated_courses_page_scope(...),
#   repeated_courses_opt(scope, edges)
#   describe_repeated_courses_scope(r, dims), prepare_repeat_share_plot_data(r),
#   repeat_course_table(r, by), prepare_repeat_course_bars(r, by),
#   plot_repeat_course_bars(bars), prepare_repeat_pass_plot_data(r, by),
#   plot_repeat_pass(plot_data), repeated_courses_method_notes(r, section)

REPEATED_COURSES_TERM_TYPES <- c(Fall = "fall", Spring = "spring", Summer = "summer")
REPEATED_COURSES_LEVELS <- c("lower", "upper")
REPEATED_COURSES_RANKS <- c("Most repeats" = "count", "Largest share of attempts" = "rate")
REPEATED_COURSES_CHART_N <- 15L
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
  tibble::tibble(subject_course = rows$subject_course, campus = rows$campus, n_attempts = rows$n_attempts,
                 n_repeat = rows$n_repeat, repeat_share = rows$repeat_pct / 100,
                 repeat_pass = rows$repeat_pass_pct / 100, first_pass = rows$first_pass_pct / 100)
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

#' The same courses' two pass rates: a row per course and kind that has one
prepare_repeat_pass_plot_data <- function(r, by = "count", n = REPEATED_COURSES_CHART_N) {
  rows <- utils::head(.repeat_ranked(r, by), n)
  rows <- rows[!is.na(rows$repeat_pass_pct) & !is.na(rows$first_pass_pct), , drop = FALSE]
  one <- function(kind, pct, k) tibble::tibble(label = rows$label, kind = kind, pct = pct, n = k)
  dplyr::bind_rows(one("First attempts", rows$first_pass_pct, rows$n_first),
                   one("Repeats", rows$repeat_pass_pct, rows$n_repeat))
}

#' @param plot_data prepare_repeat_pass_plot_data() output.
plot_repeat_pass <- function(plot_data) {
  colors <- c("First attempts" = CEDAR_SEMANTIC_COLORS[["reference"]], "Repeats" = unname(CEDAR_PALETTE)[[1]])
  p <- plotly::plot_ly()
  # Drawn from the bottom up, so Repeats stands over First attempts.
  for (kind in names(colors)) {
    d <- plot_data[plot_data$kind == kind, , drop = FALSE]
    p <- plotly::add_trace(
      p, x = d$pct, y = d$label, type = "bar", orientation = "h", name = kind, marker = list(color = colors[[kind]]),
      text = sprintf("%.0f%%", d$pct), textposition = "outside", cliponaxis = FALSE,
      hovertext = paste0(d$label, "<br>", kind, ": ", sprintf("%.1f%%", d$pct), " passed, of ", fmt_count(d$n)),
      hoverinfo = "text")
  }
  plotly::layout(p, barmode = "group", margin = list(l = 140, r = 40),
                 xaxis = list(title = "Passed", ticksuffix = "%", range = c(0, 105)),
                 yaxis = list(title = "", categoryorder = "array", categoryarray = rev(unique(plot_data$label))),
                 legend = c(.dfw_plot_legend, list(traceorder = "reversed")))
}

#' How each section is counted: cedar_method_notes()' arguments
#' @param section "share" or "courses".
repeated_courses_method_notes <- function(r, section) {
  m <- r$meta
  if (length(section) != 1L || !section %in% c("share", "courses")) {
    stop("[repeated-courses.R] section is share or courses.", call. = FALSE)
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
                                  m$min_kind_n, " attempts is not given."), before),
    caution = paste(
      "Students repeating a course have already not passed it once, so the gap between the two pass rates does not",
      "show what repeating a course does."),
    current = paste0("Grades are complete through ", fmt_term(m$graded_edge), "."))
}
