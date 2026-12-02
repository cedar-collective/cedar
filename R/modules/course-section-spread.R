# Shiny Module: Course Dynamics > Overview > Grading Across Sections
#
# One course's sections, a row a term: each section's DFW rate set against
# the course's rate that term, coloured where it is outside what chance gives
# a section its size, with how far apart the sections sit on average.
#
# The module holds no analysis. It reads build_course_section_spread()
# (features/course-section-spread.R) once for the course and campuses on the
# page, every term type, and lays out that file's findings, chart and table
# for the term type the Overview tab shows.
#
# A section's rate beside its CRN is one instructor's rate, so the CRN is
# written into a dot's hover text only while the shared instructor gate
# (modules/instructor-gate.R) is open.
#
# Exported functions:
#   courseSectionSpreadUI(id)
#   courseSectionSpreadServer(id, course, campus, term_type, active, attempts, edges, instructor_access)

courseSectionSpreadUI <- function(id) {
  ns <- NS(id)
  dashboard_subsection(
    "Grading Across Sections",
    "Do this course's sections have about the same DFW rate? Each dot is a section, set against the course's rate that term.",
    method = uiOutput(ns("method")), concept = "course-dynamics.section-spread",
    uiOutput(ns("body")))
}

# course, campus     reactives: the page's course id and teaching campuses (NULL for every campus).
# term_type          reactive: the Overview tab's Term type ("all", or one type).
# active             reactive: TRUE while the Overview tab is open.
# attempts, edges    cedar_attempts and the data edges.
# instructor_access  the session's shared instructor-gate flag.
courseSectionSpreadServer <- function(id, course, campus, term_type, active, attempts, edges, instructor_access) {
  moduleServer(id, function(input, output, session) {
    payload <- reactive({
      req(isTRUE(active()), course())
      tryCatch(
        build_course_section_spread(attempts, list(course = course(), campus = campus(), data_edges = edges)),
        error = function(e) {
          showNotification(paste("The course's sections could not be read:", conditionMessage(e)),
                           type = "error", duration = 10)
          NULL
        })
    })
    shown_type <- reactive(term_type() %||% "all")
    strip <- reactive({
      p <- payload(); req(p)
      section_strip_data(p, shown_type(), with_crn = isTRUE(instructor_access()))
    })

    output$body <- renderUI({
      p <- payload(); req(p)
      rows <- strip()$rows
      if (length(rows) == 0L) {
        return(empty_state(paste0(
          "No term shown here had ", p$meta$min_sections, " sections of ", p$meta$min_section_n,
          " or more graded students, so there are no sections to set side by side.")))
      }
      f <- section_spread_findings(p, shown_type())
      pct <- function(v) sprintf("%.1f%%", v)
      tagList(
        # One card a series, worded as Bird's Eye > DFW Rates words its own.
        if (nrow(f) > 0L) div(class = "finding-card-row", lapply(seq_len(nrow(f)), function(i) {
          cedar_finding_card(
            f$label[[i]], headline = sprintf("%.1f", f$spread_pts[[i]]),
            caption = "points between a section's DFW rate and the course's, beyond chance",
            tags$p(class = "stat-compare", paste0(
              "Lowest section ", pct(f$lo_pct[[i]]), ", highest ", pct(f$hi_pct[[i]]), " on average, over ",
              f$terms_read[[i]], if (f$terms_read[[i]] == 1L) " term." else " terms.")),
            tags$p(class = "stat-compare", "Term by term:",
                   tags$span(title = paste0("Points apart each term: ",
                                            paste(vapply(f$series_terms[[i]], fmt_term, character(1)),
                                                  sprintf("%.1f", f$series[[i]]), collapse = " \u00b7 ")),
                             make_sparkline(f$series[[i]])),
                   paste0(" ", f$direction[[i]], ".")))
        })),
        plotly::plotlyOutput(session$ns("strip"), height = paste0(150L + 34L * length(rows), "px")),
        cedar_data_panel(reactable::reactableOutput(session$ns("terms")),
                         description = "Each term drawn: its sections, the course's rate, the lowest and highest section, and how far apart they sit beyond chance."))
    })
    output$strip <- plotly::renderPlotly({
      s <- strip(); req(length(s$rows) > 0L)
      plot_section_strip(s)
    })
    output$terms <- reactable::renderReactable({
      p <- payload(); req(p)
      t <- section_term_table(p, shown_type())
      req(nrow(t) > 0L)
      rate <- function(name) reactable::colDef(name = name, align = "right", na = "\u2014",
                                               format = reactable::colFormat(suffix = "%", digits = 1))
      reactable::reactable(
        t, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 30,
        columns = list(
          term = reactable::colDef(name = "Term", minWidth = 150),
          n_sections = cedar_count_coldef("Sections drawn"),
          n_small_sections = cedar_count_coldef("Smaller sections left out"),
          dfw_pct = rate("The course's DFW rate"),
          lo_pct = rate("Lowest section"),
          hi_pct = rate("Highest section"),
          n_above = cedar_count_coldef("Higher than chance allows"),
          n_below = cedar_count_coldef("Lower than chance allows"),
          spread_pts = reactable::colDef(name = "Points apart, beyond chance", align = "right", na = "\u2014",
                                         format = reactable::colFormat(digits = 1))))
    })
    output$method <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      li <- function(...) tags$li(paste0(...))
      tagList(cedar_definition_note("dfw"), tags$ul(
        li("A term is drawn when the course had ", m$min_sections, " or more sections of ", m$min_section_n,
           " or more graded students on a campus; a smaller section is left out. ", fmt_count(nrow(p$terms)), " of ",
           fmt_count(m$n_course_terms), " terms are drawn, a campus at a time, every term type together."),
        li("A dot is one section's DFW rate, under the standard definition above (this section has no control ",
           "for it). A larger dot is a larger section, and dots at one rate show as a darker dot. The upright ",
           "mark is the course's rate that term, the sections drawn read together."),
        li("A dot is coloured when its rate is outside what chance alone gives a section of its size around the ",
           "course's rate (a 95% range). In a course of twenty sections, about one is outside by chance."),
        li("Points apart is about how far a section's rate sits from the course's, after taking out the ",
           "difference chance alone gives sections of their sizes; sections that differ only as chance would ",
           "make them read 0. The figure pools the terms of one term type, a larger term counting for more. The ",
           "lowest and highest section are each term's, averaged over the terms."),
        li("A direction needs ", m$min_trend_terms, " terms of one term type and is judged as on Bird's Eye > DFW ",
           "Rates: the line through the terms has to clear both chance and the terms' own scatter to be called ",
           "spreading or consolidating. The bar is strict, so most courses read no clear change."),
        if (!is.null(m$graded_edge)) li("Grades are read through ", fmt_term(m$graded_edge), "."),
        li("Sections differ for reasons the grades do not record: the time of day, how it was taught, which ",
           "students chose it. No instructor is shown. A section's CRN appears when a dot is pointed at once ",
           "the instructor password has been entered on the DFW tab.")))
    })
  })
}
