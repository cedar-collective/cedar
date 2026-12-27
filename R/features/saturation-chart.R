# saturation-chart.R — the courses near full term after term, as one chart
#
# A chronic state, kept apart from Worth a Look's charts, which show the
# named term's situation (user, 2026-12-26 and 2026-12-27). It holds every
# course near full in enough earlier terms of the same season
# (`is_chronic_hist`, get_reg_stats()'s own flag), including one that is also
# on another chart, and one with room in the named term: across, how many
# earlier terms it was near full; up, how full it is in the named term.
# Nothing is counted here: both numbers are the Saturation screen's.
#
# Exported functions:
#   prepare_saturation_plot_data(flagged)  the courses placed on the two axes
#   plot_saturation(plot_data)             the chart
#
# Depends on: regstats_count_wording() (features/regstats.R),
#             REGISTRATION_SCREEN_SERIES (features/registration-watch.R),
#             fmt_count(), CEDAR_PALETTE, CEDAR_SEMANTIC_COLORS (trunk/utils.R)

#' The courses near full in most earlier terms, placed on the chart
#'
#' @param flagged get_reg_stats() output: its `sat` table and `thresholds`.
#' @return A list: `courses` (the Saturation screen's rows for these courses,
#'   the list under the chart), `points` (one row a course: `x`, the earlier
#'   terms near full, moved sideways inside its own whole number so courses
#'   filled alike do not hide one another; `terms_full`, the number itself;
#'   `y`, percent of seats filled; `size`, by students; `label`, the largest
#'   course in each column; `hover`), `near_full_pct`, `min_terms` and
#'   `wording` (regstats_count_wording()).
prepare_saturation_plot_data <- function(flagged) {
  sat <- flagged[["sat"]]
  if (!is.data.frame(sat)) stop("[saturation-chart.R] flagged has no `sat` table", call. = FALSE)
  near_full <- flagged$thresholds[["chronic_fill_rate"]]
  min_terms <- flagged$thresholds[["min_sat_terms"]]
  if (length(near_full) != 1L || is.na(near_full) || length(min_terms) != 1L || is.na(min_terms)) {
    stop("[saturation-chart.R] flagged$thresholds lacks chronic_fill_rate or min_sat_terms", call. = FALSE)
  }
  need <- c("term", "campus", "college", "subject_course", "part_term", "census_enrl", "capacity", "fill_rate",
            "n_chronic_terms", "n_hist_terms", "is_chronic_hist", "at_census")
  missing <- setdiff(need, names(sat))
  if (nrow(sat) > 0L && length(missing) > 0L) {
    stop("[saturation-chart.R] flagged$sat lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  courses <- dplyr::ungroup(sat)
  if (nrow(courses) > 0L) courses <- dplyr::filter(courses, is_chronic_hist)
  out <- list(courses = courses, points = NULL, near_full_pct = 100 * near_full, min_terms = as.integer(min_terms),
              wording = regstats_count_wording(courses$at_census))
  if (nrow(courses) == 0L) return(out)

  row_word <- out$wording$row
  biggest <- max(courses$census_enrl)
  out$points <- courses %>%
    dplyr::transmute(
      campus, college, subject_course, part_term, terms_full = as.integer(n_chronic_terms),
      y = 100 * fill_rate, students = census_enrl,
      size = 7 + 19 * sqrt(census_enrl / biggest),
      hover = paste0(
        "<b>", subject_course, "</b> \u00b7 ", campus, " \u00b7 ", college,
        dplyr::if_else(as.character(part_term) == "1", "", paste0(" \u00b7 part ", part_term)),
        "<br>Near full in ", n_chronic_terms, " of ", n_hist_terms, " earlier terms",
        "<br>", sprintf("%.1f%%", 100 * fill_rate), " of ", fmt_count(capacity), " seats filled ", row_word)) %>%
    # Courses in one column filled within the same five points sit side by
    # side about its number, closer together the more there are, and never
    # nearer the next column's number than their own.
    dplyr::arrange(terms_full, y, subject_course, campus, part_term) %>%
    dplyr::group_by(terms_full, .band = floor(y / 5)) %>%
    dplyr::mutate(x = terms_full + (dplyr::row_number() - (dplyr::n() + 1) / 2) * min(0.05, 0.72 / dplyr::n())) %>%
    dplyr::group_by(terms_full) %>%
    dplyr::mutate(label = dplyr::row_number(dplyr::desc(students)) == 1L) %>%
    dplyr::ungroup() %>%
    dplyr::select(-.band)
  out
}

#' The courses near full term after term, as a chart
#'
#' @param plot_data prepare_saturation_plot_data() output, with a course to draw.
#' @return A plotly object.
plot_saturation <- function(plot_data) {
  pts <- plot_data$points
  if (is.null(pts) || nrow(pts) == 0L) {
    stop("[saturation-chart.R] no course to draw; show the empty state", call. = FALSE)
  }
  guide <- unname(CEDAR_SEMANTIC_COLORS["reference"])
  ink <- unname(CEDAR_COLORS["text"])
  lab <- pts[pts$label, ]
  labels <- lapply(seq_len(nrow(lab)), function(i) list(
    x = lab$x[i], y = lab$y[i], text = lab$subject_course[i], showarrow = FALSE, xanchor = "center",
    yanchor = "bottom", yshift = lab$size[i] / 2 + 1, font = list(size = 11, color = ink)))
  terms <- seq(min(pts$terms_full), max(pts$terms_full))
  plotly::plot_ly(
    pts, x = ~x, y = ~y, type = "scatter", mode = "markers", text = ~hover,
    hovertemplate = "%{text}<extra></extra>",
    marker = list(color = unname(CEDAR_PALETTE[REGISTRATION_SCREEN_SERIES[["sat"]]]), size = ~size,
                  opacity = 0.65, line = list(width = 0))) %>%
    plotly::layout(
      xaxis = list(title = sprintf("Earlier terms at least %s%% full, same season", format(plot_data$near_full_pct)),
                   range = c(min(terms) - 0.5, max(terms) + 0.5), tickvals = terms, ticktext = as.character(terms),
                   zeroline = FALSE, showgrid = FALSE),
      yaxis = list(title = plot_data$wording$up, ticksuffix = "%",
                   range = c(max(0, floor(min(c(pts$y, plot_data$near_full_pct)) / 10) * 10 - 10),
                             max(110, ceiling(max(pts$y) / 10) * 10 + 5)),
                   zeroline = FALSE),
      shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = plot_data$near_full_pct,
                         y1 = plot_data$near_full_pct, line = list(color = guide, width = 1, dash = "dash"))),
      annotations = c(labels, list(list(
        text = sprintf("near full (%s%%)", format(plot_data$near_full_pct)), x = 1, xref = "paper",
        y = plot_data$near_full_pct, yref = "y", xanchor = "right", yanchor = "bottom", showarrow = FALSE,
        font = list(size = 11, color = guide)))),
      showlegend = FALSE, margin = list(t = 20, r = 20, b = 60, l = 65), hoverlabel = list(align = "left")) %>%
    plotly::config(displaylogo = FALSE)
}

# The fewest courses a college needs to have a share drawn.
COLLEGE_NEAR_FULL_MIN_COURSES <- 5L

#' Each college's share of courses near full, side by side
#'
#' @param flagged get_reg_stats() output for one term and every college.
#' @param college_names College names by code (college_code_names()).
#' @return A list: `rows` (college, `name`, `courses`, `near_full`, `pct`, the
#'   highest share first), `all` (the same three over every college, those too
#'   small to draw included), `too_few` (the names of the colleges left out),
#'   `min_courses` and `near_full_pct`.
prepare_college_near_full <- function(flagged, college_names) {
  counts <- flagged[["near_full_by_college"]]
  if (!is.data.frame(counts)) stop("[saturation-chart.R] flagged has no `near_full_by_college` table", call. = FALSE)
  if (dplyr::n_distinct(counts$term) > 1L) {
    stop("[saturation-chart.R] prepare_college_near_full() reads one term", call. = FALSE)
  }
  code <- as.character(counts$college)
  rows <- counts %>%
    dplyr::mutate(name = dplyr::coalesce(unname(college_names[code]), code, "No college on file"),
                  pct = 100 * near_full / courses) %>%
    dplyr::arrange(dplyr::desc(pct), dplyr::desc(courses), name)
  drawn <- rows$courses >= COLLEGE_NEAR_FULL_MIN_COURSES
  total <- c(courses = sum(rows$courses), near_full = sum(rows$near_full))
  list(rows = rows[drawn, ], too_few = sort(rows$name[!drawn]), min_courses = COLLEGE_NEAR_FULL_MIN_COURSES,
       all = list(courses = total[["courses"]], near_full = total[["near_full"]],
                  pct = if (total[["courses"]] > 0) 100 * total[["near_full"]] / total[["courses"]] else NA_real_),
       near_full_pct = 100 * flagged$thresholds[["chronic_fill_rate"]])
}

#' The colleges' shares as bars, with every college together as a line
#'
#' @param colleges prepare_college_near_full() output, with a college to draw.
#' @return A plotly object.
plot_college_near_full <- function(colleges) {
  rows <- colleges$rows
  if (nrow(rows) == 0L) stop("[saturation-chart.R] no college to draw; show the empty state", call. = FALSE)
  guide <- unname(CEDAR_SEMANTIC_COLORS["reference"])
  words <- sprintf("%.1f%% (%s of %s)", rows$pct, fmt_count(rows$near_full), fmt_count(rows$courses))
  plotly::plot_ly(
    x = rows$pct, y = factor(rows$name, levels = rev(rows$name)), type = "bar", orientation = "h",
    text = words, textposition = "outside", cliponaxis = FALSE, hoverinfo = "none",
    marker = list(color = unname(CEDAR_PALETTE[REGISTRATION_SCREEN_SERIES[["sat"]]]))) %>%
    plotly::layout(
      xaxis = list(title = sprintf("Courses at least %s%% full", format(colleges$near_full_pct)), ticksuffix = "%",
                   range = c(0, min(130, max(rows$pct, colleges$all$pct) * 1.3 + 5)), zeroline = FALSE),
      yaxis = list(title = "", automargin = TRUE),
      shapes = list(list(type = "line", yref = "paper", y0 = 0, y1 = 1, x0 = colleges$all$pct, x1 = colleges$all$pct,
                         line = list(color = guide, width = 1, dash = "dash"))),
      annotations = list(list(text = sprintf("every college, %.1f%%", colleges$all$pct), x = colleges$all$pct,
                              y = 1, yref = "paper", xanchor = "left", yanchor = "bottom", showarrow = FALSE,
                              font = list(size = 11, color = guide))),
      showlegend = FALSE, margin = list(t = 30, r = 20, b = 50, l = 10)) %>%
    plotly::config(displaylogo = FALSE)
}
