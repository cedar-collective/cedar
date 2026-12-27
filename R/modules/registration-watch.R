# registration-watch.R — the This Term section, and what it and Regstats show
# alike (a Shiny module and its UI helpers)
#
# thisTermSignalsUI() / thisTermSignalsServer() are the This Term section as a
# page mounts it: the six screens' cards, the list a card opens under them,
# how to read the charts, Worth a Look's four groups, and the courses near
# full term after term (Saturation). The College page
# mounts it for a college or for every college; a page that holds a run of the
# screens for its own scope mounts the same section over
# read_this_term_signals().
#
# The helpers under it are each screen's card, Worth a Look's group of a chart
# and its ranked list, the list's table and how to read the charts. Regstats
# opens a tab from a card; This Term opens a screen's list under its cards. No
# business logic: the payloads are get_reg_stats()'s, read by
# regstats_tab_highlights() and build_registration_watch().
#
# Exported functions:
#   thisTermSignalsUI(id, sentence, concept), thisTermSignalsServer(id, payload)
#   registration_watch_card(h, selected, tabset, href)
#   registration_watch_family_ui(watch, family, plot_id, table_id)
#   registration_watch_table(rows, several_terms, wording)
#   registration_watch_guide(plot_data)

# The value of This Term's empty list tab: no screen's list open.
THIS_TERM_LIST_CLOSED <- "closed"

# The term's four groups of Worth a Look: each one's subsection, chart and
# list (ids written out, so the browser suites' selector check finds them).
THIS_TERM_FAMILY_IDS <- list(
  short  = c(ui = "tt_short",  plot = "tt_plot_short",  table = "tt_table_short"),
  moving = c(ui = "tt_moving", plot = "tt_plot_moving", table = "tt_table_moving"),
  drops  = c(ui = "tt_drops",  plot = "tt_plot_drops",  table = "tt_table_drops"),
  full   = c(ui = "tt_full",   plot = "tt_plot_full",   table = "tt_table_full"))

#' The This Term section
#'
#' The section's heading names the term it reads (`Spring 2027`), never "this
#' term": a reader has a term of their own in mind. A page whose every section
#' reads one term gives the section a name of its own instead.
#'
#' @param id The section's id on its page.
#' @param sentence What the section answers on this page, in one sentence.
#' @param concept The section's paragraph in docs/_data/concepts.yml.
#' @param title The section's heading on this page; NULL names the term the
#'   payload read.
thisTermSignalsUI <- function(id, sentence, concept, title = NULL) {
  ns <- NS(id)
  dashboard_section(
    if (is.null(title)) textOutput(ns("tt_title"), inline = TRUE) else title, sentence,
    concept = concept, method = uiOutput(ns("method_this_term")),
    uiOutput(ns("tt_cards")),
    uiOutput(ns("tt_lists")),
    uiOutput(ns("tt_colleges")),
    info_panel("How to read these charts",
               description = "Where a course sits, and its colour, shape and size.",
               uiOutput(ns("tt_guide"))),
    uiOutput(ns("tt_short")),
    uiOutput(ns("tt_moving")),
    uiOutput(ns("tt_drops")),
    uiOutput(ns("tt_full")),
    uiOutput(ns("tt_saturation"))
  )
}

#' Draws the This Term section
#'
#' @param id The id thisTermSignalsUI() was given.
#' @param payload reactive: the page's This Term payload, a scope and
#'   read_this_term_signals()'s parts (build_this_term_signals() for a
#'   college). A Waiting count carries the scope's `dept_code` and `level` to
#'   the Waitlists page.
#' @param college_names College names by code (college_code_names()), for a
#'   page whose scope can hold several colleges; its lists name each row's.
thisTermSignalsServer <- function(id, payload, college_names = NULL) {
  moduleServer(id, function(input, output, session) {
    # The lists name a row's college and part of term, and leave out what the
    # scope holds to one value: the term always, the college under one college
    # or one department.
    places <- reactive(registration_place_coldefs(this_term_fixed_columns(payload()$scope), college_names))
    # The heading, on a page that names the section for its term.
    output$tt_title <- renderText(fmt_term(payload()$scope$term))
    # Each screen's card opens the screen's courses in a list under the cards,
    # and a second click closes it (www/cedar-navigation.js): the lists are
    # a hidden tabset (tt_screens, inside tt_lists) whose first tab is empty,
    # so the page opens with none.
    output$tt_cards <- renderUI({
      cards <- payload()$cards
      cedar_card_row(compact = TRUE, three = TRUE, role = "group", `aria-label` = "What each list holds",
          lapply(seq_len(nrow(cards)), function(i) {
            registration_watch_card(cards[i, ], tabset = session$ns("tt_screens"), closed = THIS_TERM_LIST_CLOSED)
          }))
    })
    output$tt_lists <- renderUI({
      cards <- payload()$cards
      do.call(tabsetPanel, c(
        list(id = session$ns("tt_screens"), type = "hidden", selected = THIS_TERM_LIST_CLOSED,
             tabPanelBody(THIS_TERM_LIST_CLOSED)),
        lapply(seq_len(nrow(cards)), function(i) {
          tabPanelBody(cards$tab[i], registration_screen_list(cards[i, ], session$ns(paste0("tt_list_", cards$key[i]))))
        })))
    })
    lapply(REGSTATS_TAB_HIGHLIGHTS$key, function(key) {
      output[[paste0("tt_list_", key)]] <- reactable::renderReactable({
        p <- payload()
        registration_screen_table(p$screens[[key]], key,
                                  nav = list(dept_code = p$scope[["dept_code"]], level = p$scope[["level"]]),
                                  places = places())
      })
    })
    # Every college at once has the colleges side by side; one college or one
    # department has nothing to set beside itself.
    output$tt_colleges <- renderUI({
      p <- payload()
      req(!is.null(p[["colleges"]]))
      college_near_full_ui(p$colleges, regstats_count_wording(p$count_point$at_census)$point, session$ns("tt_plot_colleges"))
    })
    output$tt_plot_colleges <- plotly::renderPlotly({
      colleges <- payload()[["colleges"]]
      req(!is.null(colleges), nrow(colleges$rows) > 0)
      plot_college_near_full(colleges)
    })
    output$tt_guide <- renderUI(registration_watch_guide(payload()$plot))
    output$tt_saturation <- renderUI(saturation_chart_ui(payload()$saturation, session$ns("tt_plot_saturation"),
                                                         session$ns("tt_table_saturation")))
    output$tt_plot_saturation <- plotly::renderPlotly({
      s <- payload()$saturation
      req(nrow(s$courses) > 0)
      plot_saturation(s)
    })
    output$tt_table_saturation <- reactable::renderReactable({
      s <- payload()$saturation
      req(nrow(s$courses) > 0)
      registration_screen_table(s$courses, "sat", places = places())
    })
    output$method_this_term <- renderUI(do.call(cedar_method_notes, this_term_method_notes(payload())))
    lapply(names(THIS_TERM_FAMILY_IDS), function(f) {
      ids <- THIS_TERM_FAMILY_IDS[[f]]
      output[[ids[["ui"]]]] <- renderUI({
        registration_watch_family_ui(payload()$watch, f, session$ns(ids[["plot"]]), session$ns(ids[["table"]]))
      })
      output[[ids[["plot"]]]] <- plotly::renderPlotly({
        pd <- payload()$plot
        shiny::validate(shiny::need(any(pd$points$family == f),
          "No course in this group has both an earlier offering and usable seats to place on the chart."))
        plot_registration_watch(pd, f)
      })
      output[[ids[["table"]]]] <- reactable::renderReactable({
        w <- payload()$watch
        rows <- w$courses[w$courses$family == f, ]
        req(nrow(rows) > 0)
        registration_watch_table(rows, several_terms = length(w$meta$terms) > 1,
                                 wording = regstats_count_wording(w$courses$at_census), places = places())
      })
    })
  })
}

#' One screen's card: its count of courses and the courses with the most
#' behind its flag
#'
#' Each card keeps its screen's colour (REGISTRATION_SCREEN_SERIES,
#' features/registration-watch.R), on Regstats and on College, the colour of
#' its courses' marks on Worth a Look's charts.
#'
#' @param h One row of [regstats_tab_highlights()].
#' @param selected The tab open now (Regstats), or NULL.
#' @param tabset The tabset a click opens the screen's tab in (the browser
#'   opens it, www/cedar-navigation.js), or NULL.
#' @param href Where a click goes instead, or NULL.
#' @param closed With a tabset, the value of its empty tab: a click on the
#'   card already open shows it, closing the screen's list (College > This
#'   Term), or NULL.
registration_watch_card <- function(h, selected = NULL, tabset = NULL, href = NULL, closed = NULL) {
  if (is.null(tabset) == is.null(href)) stop("registration_watch_card(): give a tabset or an href, one of them")
  top <- h$top[[1]]
  value_text <- function(v) {
    if (h$key == "sat") sprintf("%.1f%%", 100 * v) else format(round(v), big.mark = ",")
  }
  cedar_link_card(
    cedar_card_eyebrow(h$tab),
    cedar_card_figure(format(h$courses, big.mark = ","), unit = if (h$courses == 1) "course" else "courses"),
    cedar_card_label(if (nrow(top) > 0) h$caption else "None flagged"),
    if (nrow(top) > 0) cedar_card_list(top$label, vapply(top$value, value_text, character(1))),
    href = href,
    button = if (!is.null(tabset)) c(list(`data-cedar-tabset` = tabset, `data-cedar-tab` = h$tab),
                                     if (!is.null(closed)) list(`data-cedar-tab-closed` = closed)),
    current = identical(selected, h$tab),
    compact = TRUE, stripe = REGISTRATION_SCREEN_SERIES[[h$key]], empty = h$courses == 0,
    attrs = list(`data-screen` = h$key))
}

#' One group of Worth a Look: its count, then its chart, and its ranked list
#' folded under it (the data behind the chart)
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
      cedar_data_panel(reactable::reactableOutput(table_id),
                       description = "Every course in the group, ranked by pattern, then by the students behind it."))
    else empty_state("No course in this scope to draw.")
  )
}

#' Each college's share of courses near full, side by side
#'
#' @param colleges [prepare_college_near_full()].
#' @param point Where the counts sat against census (regstats_count_wording()'s `point`).
#' @param plot_id The chart's output id, namespaced.
college_near_full_ui <- function(colleges, point, plot_id) {
  counted <- c(census = "at census", so_far = "so far",
               mixed = "(at census, or so far where census has not come)")[[point]]
  n <- nrow(colleges$rows)
  dashboard_subsection(
    "Near Full, College by College",
    sprintf("%s of %s courses have at least %s%% of their seats filled %s; each bar is one college's share of its own courses.",
            fmt_count(colleges$all$near_full), fmt_count(colleges$all$courses), format(colleges$near_full_pct), counted),
    if (n > 0) plotly::plotlyOutput(plot_id, height = paste0(100 + 30 * n, "px"))
    else empty_state("No college in this scope has enough courses to draw.")
  )
}

#' The courses near full term after term: the count, the chart, and the list
#' folded under it
#'
#' @param saturation [prepare_saturation_plot_data()].
#' @param plot_id,table_id The chart's and the list's output ids, namespaced.
saturation_chart_ui <- function(saturation, plot_id, table_id) {
  n <- nrow(saturation$courses)
  dashboard_subsection(
    "Saturation, Term After Term",
    sprintf("%s near full in at least %d earlier %s of the same season, whether or not %s on a chart above.",
            paste(format(n, big.mark = ","), if (n == 1) "course" else "courses"), saturation$min_terms,
            if (saturation$min_terms == 1L) "term" else "terms", if (n == 1) "it is" else "they are"),
    if (n > 0) tagList(
      cedar_chart_hint(
        "A course far to the right and still near the top may need more seats than it is usually given; one far to the right and low still has seats, though it usually fills.",
        "users/college#saturation-term-after-term"),
      plotly::plotlyOutput(plot_id, height = "460px"),
      cedar_data_panel(reactable::reactableOutput(table_id), description = "Every course on the chart, the fullest first."))
    else empty_state("No course in this scope to draw.")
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
#' @param places [registration_place_coldefs()], to name the college and the
#'   part of term; NULL gives each as its code.
registration_watch_table <- function(rows, several_terms, wording, places = NULL) {
  columns <- function(cols) {
    if (!is.null(places)) cols[names(places)] <- places
    cols
  }
  df <- rows %>%
    dplyr::select(dplyr::any_of(if (several_terms) "term"), label, subject_course, course_title,
                  campus, college, part_term, students, census_enrl, census_enrl_mean,
                  enrl_ratio, fill_rate, waiting, n_screens, at_census)
  reactable::reactable(
    df,
    theme = cedar_tbl_theme, striped = TRUE, highlight = TRUE, compact = TRUE,
    defaultPageSize = 10, showPageSizeOptions = TRUE, pageSizeOptions = c(10, 25, 100),
    defaultColDef = reactable::colDef(na = "\u2014"),
    columns = columns(list(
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
    ))[names(df)]
  )
}

#' How to read Worth a Look's charts
#'
#' @param plot_data [prepare_registration_watch_plot_data()].
registration_watch_guide <- function(plot_data) {
  tagList(
    tags$p("Left to right: how the course's number of students compares with its usual number. A course at 1 has its usual ",
           "number. Half as many and twice as many are the same distance from the middle."),
    tags$p("Bottom to top: how much of its seats are taken. The dashed line marks near full. The charts share the same ",
           "left-to-right scale, but each has its own bottom-to-top scale, so read the percentages on each chart's own axis."),
    tags$p("Color matches the cards above: each course is drawn in the color of the card that counts its students ",
           "(Enrollment Bumps, Enrollment Dips, High Waitlists, Early Drops or Late Drops), or Saturation's for a course ",
           "listed for how full it is. A course with both early and late drops takes the color of the one with more. ",
           "The shape points down for fewer students than usual and up for more. A larger mark means more students are ",
           "behind it: outside the usual range, waiting, or dropping. A course listed only for being full has the smallest mark."),
    if (plot_data$wording$point != "census")
      tags$p("Before census, the number is the students registered so far. Point to a mark to see which it is.")
  )
}
