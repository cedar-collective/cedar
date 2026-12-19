# registration-watch.R — what Regstats and the College page's This Term show
# alike (Shiny UI helpers)
#
# Each screen's card, Worth a Look's group of a chart and its ranked list, the
# list's table and how to read the charts. Regstats opens a tab from a card;
# the College page links a card to the page that lists its courses. No
# business logic: the payloads are get_reg_stats()'s, read by
# regstats_tab_highlights() and build_registration_watch().
#
# Exported functions:
#   registration_watch_card(h, selected, tabset, href)
#   registration_watch_family_ui(watch, family, plot_id, table_id)
#   registration_watch_table(rows, several_terms, wording)
#   registration_watch_guide(plot_data)

#' One screen's card: its count of courses and the courses with the most
#' behind its flag
#'
#' @param h One row of [regstats_tab_highlights()].
#' @param selected The tab open now (Regstats), or NULL.
#' @param tabset The tabset a click opens the screen's tab in (Regstats: the
#'   browser opens it, www/cedar-navigation.js), or NULL.
#' @param href Where a click goes instead (the College page), or NULL.
registration_watch_card <- function(h, selected = NULL, tabset = NULL, href = NULL) {
  if (is.null(tabset) == is.null(href)) stop("registration_watch_card(): give a tabset or an href, one of them")
  top <- h$top[[1]]
  value_text <- function(v) {
    if (h$key == "sat") sprintf("%.1f%%", 100 * v) else format(round(v), big.mark = ",")
  }
  body <- tagList(
    div(class = "rs-tab-card-title", h$tab),
    div(class = "rs-tab-card-count",
        span(class = "rs-tab-card-num", format(h$courses, big.mark = ",")), " ",
        span(class = "rs-tab-card-unit", if (h$courses == 1) "course" else "courses")),
    if (nrow(top) > 0) tagList(
      div(class = "rs-tab-card-caption", h$caption),
      tags$ol(class = "rs-tab-card-top", lapply(seq_len(nrow(top)), function(i)
        tags$li(span(class = "rs-tab-card-course", top$label[i]),
                span(class = "rs-tab-card-value", value_text(top$value[i])))))
    ) else div(class = "rs-tab-card-caption", "None flagged"))
  class <- paste(c("rs-tab-card", if (h$courses == 0) "rs-tab-card--empty"), collapse = " ")
  if (!is.null(href)) return(tags$a(class = class, href = href, `data-screen` = h$key, body))
  tags$button(type = "button", class = class, `data-cedar-tabset` = tabset, `data-cedar-tab` = h$tab,
              `aria-current` = if (identical(selected, h$tab)) "true", body)
}

#' One group of Worth a Look: its count, then its chart and ranked list
#'
#' @param watch [build_registration_watch()].
#' @param family A `.REGISTRATION_WATCH_FAMILIES` name.
#' @param plot_id,table_id The chart's and the list's output ids, namespaced.
registration_watch_family_ui <- function(watch, family, plot_id, table_id) {
  n <- sum(watch$courses$family == family)
  dashboard_subsection(
    unname(.REGISTRATION_WATCH_FAMILIES[family]),
    paste0(format(n, big.mark = ","), if (n == 1) " course " else " courses ",
           REGISTRATION_WATCH_FAMILY_SENTENCES[[family]], "."),
    if (n > 0) tagList(
      plotly::plotlyOutput(plot_id, height = "420px"),
      reactable::reactableOutput(table_id))
    else empty_state(paste0("No course in this scope was ", tolower(.REGISTRATION_WATCH_FAMILIES[[family]]), "."))
  )
}

# A count column named by where its counts sat against census
# (regstats_count_wording()); when a table holds both, each count taken
# before its census date says so beside it (ISSUES I121).
.registration_watch_count_coldef <- function(df, name, maxWidth = 100) {
  wording <- regstats_count_wording(df$at_census)
  reactable::colDef(
    name = name, maxWidth = maxWidth, align = "right",
    cell = function(value, index) {
      shown <- if (is.na(value)) "\u2014" else format(round(value), big.mark = ",")
      if (wording$point != "mixed" || isTRUE(df$at_census[index])) return(shown)
      htmltools::tagList(shown, " ", htmltools::span(class = "text-sub", wording$row[index]))
    })
}

#' One group's ranked list
#'
#' @param rows The group's rows of `build_registration_watch()$courses`.
#' @param several_terms TRUE when the run read more than one term.
#' @param wording [regstats_count_wording()] over every listed row.
registration_watch_table <- function(rows, several_terms, wording) {
  df <- rows %>%
    dplyr::select(dplyr::any_of(if (several_terms) "term"), label, subject_course, course_title,
                  campus, college, part_term, students, census_enrl, census_enrl_mean,
                  enrl_ratio, fill_rate, waiting, n_screens, at_census)
  reactable::reactable(
    df,
    theme = cedar_tbl_theme, striped = TRUE, highlight = TRUE, compact = TRUE,
    defaultPageSize = 10, showPageSizeOptions = TRUE, pageSizeOptions = c(10, 25, 100),
    defaultColDef = reactable::colDef(na = "\u2014"),
    columns = list(
      term             = reactable::colDef(name = "Term", maxWidth = 75),
      label            = reactable::colDef(name = "Pattern", minWidth = 130),
      subject_course   = reactable::colDef(name = "Course", minWidth = 90),
      course_title     = reactable::colDef(name = "Title", minWidth = 130,
        cell = function(v) if (!is.na(v)) htmltools::span(class = "text-sub", v) else ""),
      campus           = reactable::colDef(name = "Campus", maxWidth = 75),
      college          = reactable::colDef(name = "College", maxWidth = 75),
      part_term        = cedar_pot_coldef(),
      students         = reactable::colDef(name = "Students", maxWidth = 85, align = "right",
                                           format = reactable::colFormat(digits = 0)),
      census_enrl      = .registration_watch_count_coldef(df, wording$column, maxWidth = 110),
      census_enrl_mean = reactable::colDef(name = wording$usual, maxWidth = 90, align = "right",
                                           format = reactable::colFormat(digits = 0, separators = TRUE)),
      enrl_ratio       = reactable::colDef(name = "\u00d7 Usual", maxWidth = 80, align = "right",
                                           format = reactable::colFormat(digits = 2)),
      fill_rate        = reactable::colDef(name = "Fill", maxWidth = 75, align = "right",
                                           format = reactable::colFormat(percent = TRUE, digits = 1)),
      waiting          = reactable::colDef(name = "Waiting", maxWidth = 80, align = "right"),
      n_screens        = reactable::colDef(name = "Screens", maxWidth = 80, align = "right"),
      at_census        = reactable::colDef(show = FALSE)
    )[names(df)]
  )
}

#' How to read Worth a Look's charts
#'
#' @param plot_data [prepare_registration_watch_plot_data()].
registration_watch_guide <- function(plot_data) {
  tagList(
    tags$p("Left to right: how the course's number of students compares with its usual number. A course at 1 has its usual ",
           "number. Half as many and twice as many are the same distance from the middle."),
    tags$p("Bottom to top: how much of its seats are taken. The dashed line marks near full. The three charts share the same ",
           "left-to-right scale, but each has its own bottom-to-top scale, so read the percentages on each chart's own axis."),
    tags$p("Color shows the kind of list: short of seats in rust, demand changing in blue, and anything else in gray. The shape ",
           "points down for fewer students than usual and up for more. A larger mark means more students are behind it: ",
           "outside the usual range, waiting, or dropping. A course listed only for being full has the smallest mark."),
    if (plot_data$wording$point != "census")
      tags$p("Before census, the number is the students registered so far. Point to a mark to see which it is.")
  )
}
