# Bird's Eye > Course Formats > The Same Course, Taught Two Ways: what it draws
#
# Shapes get_course_format_comparison()' result (one for each part of the
# format, a shared result of its own beside the page's payload) into the
# section's cards, its gap line, its course table and its steps of matching.
# Nothing is counted here. Its own file because course-formats-view.R holds the
# rest of the page and is near the length a file should keep to.
#
# Calculation and tables (each takes `cmp`, the comparison):
#   course_format_compare_cards(cmp), course_format_compare_steps(cmp)
#   course_format_compare_term_table(cmp), course_format_compare_band_table(cmp)
#   course_format_compare_course_table(cmp)
#   course_format_compare_method_notes(cmp), course_format_compare_caveat()
#   format_course_format_comparison(cmp)   (text preview lines)
# Plot prep and plots:
#   prepare_course_format_gap_plot_data(cmp), plot_course_format_gaps(plot_data)

#' Each step of matching, as the steps table names it. The last step's label
#' depends on the part read (COURSE_FORMAT_OTHER_STEP_LABELS).
COURSE_FORMAT_STEP_LABELS <- c(
  as_is = "As they are", course = "Same course, same term", standing = "+ same standing when the term began",
  gpa = "+ same GPA coming in")
COURSE_FORMAT_OTHER_STEP_LABELS <- c(delivery = "+ same length of section", length = "+ same delivery")

# What a card's closest step matched on, said after the comparison.
.course_format_matched_words <- function(step, axis) {
  standing <- "among students who stood in the same place when the term began"
  switch(step,
    course = "in the same course and term",
    standing = paste("in the same course and term,", standing),
    gpa = paste("in the same course and term,", standing, "and brought the same GPA"),
    other = paste("in the same course and term,", standing, "and brought the same GPA, in sections",
                  if (axis == "delivery") "of the same length" else "delivered the same way"),
    stop("[course-format-comparison-view.R] no words for step ", step, call. = FALSE))
}

#' The usual format, as a sentence names its sections.
COURSE_FORMAT_REFERENCE_WORDS <- c(delivery = "in-person sections", length = "full-term sections")

#' The kinds of group the gap is read within (COURSE_FORMAT_BANDS), as the table names them.
# Short: the label is on every row, and the section says what standing is.
COURSE_FORMAT_BAND_LABELS <- c(standing = "Standing", gpa = "GPA coming in")

#' The measures the steps table shows, each as it names them.
COURSE_FORMAT_MEASURE_LABELS <- c(gpa_entering = "GPA coming in", first_term = ARRIVAL_NEW_STUDENTS)

# The comparison, checked.
.course_format_compare <- function(cmp) {
  if (!inherits(cmp, "course_format_comparison")) {
    stop("[course-format-comparison-view.R] cmp must come from get_course_format_comparison().", call. = FALSE)
  }
  cmp
}

.course_format_pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
# A gap in points, signed, with a true minus sign; a gap that rounds to
# nothing is 0.0.
.course_format_points <- function(x) {
  out <- sprintf("%+.1f", x)
  out[!is.na(x) & abs(x) < 0.05] <- "0.0"
  out <- sub("^-", "−", out)
  out[is.na(x)] <- "—"
  out
}

#' One card a format: the gap at the closest match, leading
#'
#' The closest match is the last step that keeps at least half the format's
#' attempts. When no step past "as they are" keeps half, the card reads the
#' same course and term for the attempts it does keep, and says it speaks for
#' those courses only: a format mostly taught in courses never run the usual
#' way still has its courses that were.
#'
#' @param cmp get_course_format_comparison() output.
#' @return One row per format set against the usual one: `format`,
#'   `compared` (FALSE when no attempt is in a course also taught the usual
#'   way), `partial` (TRUE when the card reads under half the format's
#'   attempts), `headline` (the gap with its ± after it, two of the step's
#'   standard errors: "+4.1 ± 2.0 points"; NA when not compared), `caption`,
#'   `actual_pct`, `expected_pct`, `reference_label` (the bar's name for the
#'   usual format's side: the same courses, or the students alike), `note` (how many the reading keeps, and the gap as they
#'   are; or why there is no comparison).
course_format_compare_cards <- function(cmp) {
  cmp <- .course_format_compare(cmp)
  axis <- cmp$axis
  ref_words <- COURSE_FORMAT_REFERENCE_WORDS[[axis]]
  rows <- lapply(cmp$focal, function(f) {
    l <- cmp$ladder[cmp$ladder$format == f, , drop = FALSE]
    as_is <- l[l$step == "as_is", ]
    course <- l[l$step == "course", ]
    k <- l[l$closest, , drop = FALSE]
    partial <- !(nrow(k) == 1L && k$step != "as_is")
    if (partial) k <- course
    compared <- k$n_covered > 0L
    base <- tibble::tibble(format = f, compared = compared, partial = compared && partial,
                           headline = NA_character_, caption = NA_character_,
                           actual_pct = NA_real_, expected_pct = NA_real_,
                           reference_label = paste0(cmp$reference, ", students alike"), note = NA_character_)
    if (!compared) {
      base$note <- paste0("None of its ", fmt_count(course$n_focal), " attempts is in a course that had ",
                          cmp$meta$min_band_n, " or more attempts in ", ref_words,
                          " that term, so there is nothing like it to compare.")
      return(base)
    }
    shown <- as.numeric(sub("−", "-", .course_format_points(k$gap), fixed = TRUE))
    reading <- if (shown > 0) "a higher DFW rate than" else if (shown < 0) "a lower DFW rate than" else
      "the same DFW rate as"
    pm <- if (is.na(k$se)) "" else sprintf(" \u00b1 %.1f", 2 * k$se)
    base$headline <- if (shown == 0) paste0("No gap", if (nzchar(pm)) paste0(",", pm, " points"))
                     else paste0(.course_format_points(k$gap), pm, " points")
    base$caption <- paste(reading, ref_words, .course_format_matched_words(k$step, axis))
    base$actual_pct <- k$actual_pct
    base$expected_pct <- k$expected_pct
    # At the course step the courses are matched, not the students.
    if (k$step == "course") base$reference_label <- paste0(cmp$reference, ", the same courses")
    as_they_are <- paste0(" As they are, every course together, the gap is ", .course_format_points(as_is$gap),
                          " points.")
    base$note <- if (base$partial) {
      paste0("Only ", fmt_count(k$n_covered), " of its ", fmt_count(k$n_focal), " attempts are in a course also ",
             "taught in ", ref_words, " that term, under half: this speaks for those courses only.", as_they_are)
    } else {
      paste0(fmt_count(k$n_covered), " of its ", fmt_count(k$n_focal), " attempts ",
             if (k$step == "course") paste0("are in a course also taught in ", ref_words, " that term") else
               paste0("have students alike in ", ref_words),
             ": the closest match that keeps at least half of them.", as_they_are)
    }
    base
  })
  dplyr::bind_rows(rows)
}

#' Each step of matching, format by format
#'
#' @param cmp get_course_format_comparison() output.
#' @return One row per format and step: `format`, `step`, `label` (with
#'   "(closest)" on the closest), `kept` ("39,163 of 72,627"), `actual_pct`,
#'   `expected_pct`, `gap` (points), `chance` (two of its standard errors)
#'   and `beyond` (the gap is larger), and for each measure
#'   its value in the format and among the students alike, as text
#'   (`gpa_entering`, `first_term`: "3.25 / 3.29").
course_format_compare_steps <- function(cmp) {
  cmp <- .course_format_compare(cmp)
  axis <- cmp$axis
  labels <- c(COURSE_FORMAT_STEP_LABELS, other = COURSE_FORMAT_OTHER_STEP_LABELS[[axis]])
  l <- cmp$ladder
  if (nrow(l) == 0L) {
    return(tibble::tibble(format = character(), step = character(), label = character(), kept = character(),
                          actual_pct = numeric(), expected_pct = numeric(), gap = numeric(), chance = numeric(),
                          beyond = logical(), gpa_entering = character(), first_term = character()))
  }
  value <- function(measure) {
    b <- cmp$balance[cmp$balance$measure == measure, , drop = FALSE]
    b <- b[match(paste(l$format, l$step), paste(b$format, b$step)), ]
    shown <- function(v) if (COURSE_FORMAT_COMPARISON_MEASURES[[measure]] == "share") .course_format_pct(100 * v) else
      ifelse(is.na(v), "—", sprintf("%.2f", v))
    paste(shown(b$focal_value), "/", shown(b$reference_value))
  }
  tibble::tibble(
    format = l$format, step = l$step,
    label = paste0(unname(labels[l$step]), ifelse(l$closest, " (closest)", "")),
    kept = paste(fmt_count(l$n_covered), "of", fmt_count(l$n_focal)),
    actual_pct = l$actual_pct, expected_pct = l$expected_pct, gap = l$gap, chance = 2 * l$se,
    beyond = abs(l$gap) > 2 * l$se, gpa_entering = value("gpa_entering"), first_term = value("first_term"))
}

#' The same-course gap, term by term
#'
#' @param cmp get_course_format_comparison() output.
#' @return One row per format and term: `format`, `term`, `n_covered`,
#'   `actual_pct`, `expected_pct`, `gap` (points), `chance` (two of its
#'   standard errors) and `beyond`, `in_line` ("Yes", or why not).
course_format_compare_term_table <- function(cmp) {
  cmp <- .course_format_compare(cmp)
  t <- cmp$by_term
  if (nrow(t) == 0L) {
    return(tibble::tibble(format = character(), term = integer(), n_covered = integer(), actual_pct = numeric(),
                          expected_pct = numeric(), gap = numeric(), chance = numeric(), beyond = logical(),
                          in_line = character()))
  }
  tibble::tibble(format = t$format, term = t$term, n_covered = t$n_covered, actual_pct = t$actual_pct,
                 expected_pct = t$expected_pct, gap = t$gap, chance = 2 * t$se, beyond = abs(t$gap) > 2 * t$se,
                 in_line = ifelse(t$in_trend, "Yes", paste("Under", cmp$meta$min_term_n, "attempts")))
}

#' The same-course gap among one group of students at a time
#'
#' @param cmp get_course_format_comparison() output.
#' @return The comparison's `by_band` rows (a format, a kind of group and a
#'   group each, in the order a page lists them), with `kind` as the table
#'   names it (COURSE_FORMAT_BAND_LABELS).
course_format_compare_band_table <- function(cmp) {
  cmp <- .course_format_compare(cmp)
  rows <- cmp$by_band
  unknown <- setdiff(rows$kind, names(COURSE_FORMAT_BAND_LABELS))
  if (length(unknown) > 0L) {
    stop("[course-format-comparison-view.R] no name for the kind of group: ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  rows$kind <- unname(COURSE_FORMAT_BAND_LABELS[rows$kind])
  rows
}

#' Each course taught both ways
#'
#' @param cmp get_course_format_comparison() output.
#' @return The comparison's `by_course` rows: the gap in points, how far
#'   chance alone could move it (`chance`) and whether it is larger (`beyond`).
course_format_compare_course_table <- function(cmp) {
  cmp <- .course_format_compare(cmp)
  cmp$by_course
}

#' How The Same Course, Taught Two Ways is counted
#'
#' @param cmp get_course_format_comparison() output.
#' @return The parts of the dialog for this section, after the records
#'   (course_format_method_notes()), for cedar_method_notes().
course_format_compare_method_notes <- function(cmp) {
  cmp <- .course_format_compare(cmp)
  axis <- cmp$axis
  m <- cmp$meta
  ref <- COURSE_FORMAT_REFERENCE_WORDS[[axis]]
  other <- if (axis == "delivery") "the section's length" else "how the section is delivered"
  list(
    count = c(
      paste0("We keep only courses taught both ways in the same term, so each format is compared with ", ref, " of the same course."),
      METHOD_DFW_WORDS),
    compare = c(
      paste0("For each course we take the DFW rate of its ", ref, ". We average those rates, giving each course the weight it has in the ",
             "other format. That is the rate we would expect if the format made no difference. The gap is the actual rate minus the expected one."),
      paste0("Then we make the two groups of students more alike, one step at a time. First we compare students who were at the same point when ",
             "the term began (first term here, sophomore and so on). Then we also match them on the GPA they came in with. Then we also ",
             "match on ", other, "."),
      "Each step leaves out students who have no one like them in the other format, and says how many are left. The card shows the last step that still keeps at least half of the format's attempts. If no step does, it shows the comparison by course and term only, and says so.",
      "Term by Term compares the same courses but does not match the students.",
      paste("By Standing and GPA Coming In compares the same courses among one group of students at a time. First it takes students",
            "who were at the same point when the term began. Then, separately, it takes students who came in with a GPA in the same range.",
            "A first-term student has no GPA yet and is in a group of their own."),
      "Course by Course adds together the terms when a course was taught both ways.",
      paste(cedar_plus_minus_note(), "We check every course this way, so about one in twenty courses with no real difference will look larger by chance alone.")),
    left_out = c(
      paste0("A group of similar students needs at least ", m$min_band_n, " attempts from ", ref, ". A term needs at least ", m$min_term_n,
             " attempts in courses taught both ways to be in the line."),
      paste0("A group of students with fewer than ", m$min_term_n, " attempts in courses taught both ways shows its count and no rate."),
      paste0("A course with fewer than ", m$min_course_n, " attempts in either format shows its counts and no rate.")),
    caution = c(
      if (!is.na(cmp$campus_pair)) paste0(
        "Online courses here are taught by a separate online campus. To compare the same course online and in person, we put the two campuses ",
        "together (", cmp$campus_pair, "). Every other campus is kept apart."),
      "Students choose their sections, often for reasons we cannot see. A gap that remains after matching is a difference between similar students. It does not show what the format does."),
    statistics = "course-formats#same-course")
}

#' Why matched students are still not the same students, in one paragraph
course_format_compare_caveat <- function() {
  paste("Matching on where students stood and the GPA they brought leaves them alike in what the records hold,",
        "not in everything. Students choose an online or a late-starting section for reasons no record shows:",
        "work, family, distance, or how they like to learn. A gap that remains is a difference between the",
        "students in each kind of section of the same course, not what the format does to them.")
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The comparison for one part of the format, as text lines
#'
#' @param cmp get_course_format_comparison() output.
#' @return Character lines: each format's card, its steps, its line, the
#'   groups of students the gap is read within, and the courses taught both
#'   ways.
format_course_format_comparison <- function(cmp) {
  cmp <- .course_format_compare(cmp)
  cards <- course_format_compare_cards(cmp)
  steps <- course_format_compare_steps(cmp)
  courses <- course_format_compare_course_table(cmp)
  bands <- course_format_compare_band_table(cmp)
  per_format <- unlist(lapply(seq_len(nrow(cards)), function(i) {
    f <- cards$format[[i]]
    s <- steps[steps$format == f, ]
    trend <- if (is.null(cmp$trend)) NULL else cmp$trend[cmp$trend$format == f, , drop = FALSE]
    c(paste0("    ", f, ": ", if (cards$compared[[i]]) paste(cards$headline[[i]], cards$caption[[i]]) else "not compared"),
      paste0("      ", cards$note[[i]]),
      sprintf("      %-38s %16s  %6s against %6s  gap %5s  GPA %s  first term %s", s$label, s$kept,
              .course_format_pct(s$actual_pct), .course_format_pct(s$expected_pct), .course_format_points(s$gap), s$gpa_entering,
              s$first_term),
      if (!is.null(trend) && nrow(trend) == 1L) paste0("      Term by term: ", unname(DFW_DIRECTION_LABELS[dplyr::coalesce(trend$direction, "none")])))
  }))
  c(paste0("  The same course, taught two ways (against ", cmp$reference, ")"),
    per_format,
    paste0("  By standing and GPA coming in: ", nrow(bands), " groups; shown with a rate: ", sum(!is.na(bands$gap))),
    if (nrow(bands) > 0L) sprintf("    %-12s %-14s %-28s %6s  %6s against %6s  gap %s",
                                  bands$format, bands$kind, bands$band, fmt_count(bands$n_covered),
                                  .course_format_pct(bands$actual_pct), .course_format_pct(bands$expected_pct),
                                  paste0(.course_format_points(bands$gap),
                                         ifelse(is.na(bands$chance), "", sprintf(" \u00b1 %.1f", bands$chance)))),
    paste0("  Courses taught both ways: ", nrow(courses), "; with a gap larger than its \u00b1: ", sum(courses$beyond %in% TRUE)),
    if (nrow(courses) > 0L) sprintf("    %-12s %-10s %-10s %6s of %6s against %6s of %6s  gap %s",
                                    courses$format, courses$subject_course, courses$campuses,
                                    fmt_count(courses$dfw_focal), fmt_count(courses$n_focal),
                                    fmt_count(courses$dfw_reference), fmt_count(courses$n_reference),
                                    paste0(.course_format_points(courses$gap),
                                           ifelse(is.na(courses$chance), "", sprintf(" \u00b1 %.1f", courses$chance)))))
}

# ── Plot prep ────────────────────────────────────────────────────────────────

#' The same-course gap term by term, for the line chart
#'
#' @param cmp get_course_format_comparison() output.
#' @return The terms in each format's line: `format`, `term`, `term_label`,
#'   `gap`, `actual_pct`, `expected_pct`, `n_covered`, `name` (the line's
#'   legend name, the format's), `color`, `reference` (the usual format's
#'   label).
prepare_course_format_gap_plot_data <- function(cmp) {
  cmp <- .course_format_compare(cmp)
  axis <- cmp$axis
  t <- cmp$by_term[cmp$by_term$in_trend %in% TRUE, , drop = FALSE]
  labels <- unname(CEDAR_SECTION_FORMAT_LABELS[[axis]])
  tibble::tibble(
    format = t$format, term = t$term, term_label = term_axis_factor(t$term), gap = t$gap,
    actual_pct = t$actual_pct, expected_pct = t$expected_pct, n_covered = t$n_covered,
    name = as.character(t$format),
    # The format's colour on the share chart above (its place among the part's formats).
    color = unname(CEDAR_PALETTE[(match(t$format, labels) - 1L) %% length(CEDAR_PALETTE) + 1L]),
    reference = cmp$reference)
}

# ── Plots ────────────────────────────────────────────────────────────────────

#' Each format's same-course gap, term by term, against a line at no gap
#'
#' @param plot_data prepare_course_format_gap_plot_data() output.
plot_course_format_gaps <- function(plot_data) {
  if (nrow(plot_data) == 0L) stop("[course-format-comparison-view.R] no term to draw.", call. = FALSE)
  terms <- as.character(levels(droplevels(plot_data$term_label)))
  fig <- plotly::plot_ly()
  fig <- plotly::add_trace(fig, x = terms, y = rep(0, length(terms)), type = "scatter", mode = "lines",
                           name = paste("No gap: the same rate as", tolower(plot_data$reference[[1]])),
                           line = list(color = CEDAR_SEMANTIC_COLORS[["reference"]], width = 2, dash = "dot"),
                           hoverinfo = "skip")
  for (f in unique(plot_data$format)) {
    d <- plot_data[plot_data$format == f, , drop = FALSE]
    hover <- paste0(d$term_label, " · ", f, "<br>Gap: ", .course_format_points(d$gap), " points<br>", f, ": ",
                    .course_format_pct(d$actual_pct), "; ", tolower(d$reference), " in the same courses: ",
                    .course_format_pct(d$expected_pct), "<br>", fmt_count(d$n_covered), " attempts")
    fig <- plotly::add_trace(fig, x = as.character(d$term_label), y = d$gap, type = "scatter", mode = "lines+markers",
                             name = d$name[[1]], line = list(color = d$color[[1]], width = 3),
                             marker = list(color = d$color[[1]], size = 8), hovertext = hover, hoverinfo = "text")
  }
  plotly::layout(fig,
                 xaxis = list(title = "", type = "category", categoryorder = "array", categoryarray = terms),
                 yaxis = list(title = paste("Points from", tolower(plot_data$reference[[1]])), zeroline = FALSE),
                 showlegend = TRUE, legend = c(.dfw_plot_legend, list(traceorder = "normal")), margin = list(t = 20))
}
