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
# The dots are open to everyone and name no one; a section's CRN is never
# shown. A section's rate beside its instructor's name is one instructor's
# rate, so who taught it is behind the shared instructor gate
# (modules/instructor-gate.R): the gate sits in a folded panel under the
# chart, and while it is open a dot's hover text names the instructor and the
# panel lists every section drawn with its instructor.
#
# Exported functions:
#   courseSectionSpreadUI(id)
#   courseSectionSpreadServer(id, course, campus, term_type, active, attempts, edges,
#                             instructor_access, instructor_password)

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
# instructor_password the configured password ("" when none is).
courseSectionSpreadServer <- function(id, course, campus, term_type, active, attempts, edges,
                                      instructor_access, instructor_password) {
  moduleServer(id, function(input, output, session) {
    instructorGateServer("instructor_gate", instructor_access, instructor_password,
                         what = "The names of the instructors who taught these sections")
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
      section_strip_data(p, shown_type(), with_instructor = isTRUE(instructor_access()))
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
                         description = "Each term drawn: its sections, the course's rate, the lowest and highest section, and how far apart they sit beyond chance."),
        cedar_data_panel(uiOutput(session$ns("taught")), title = "Each section and who taught it",
                         description = "Every section drawn, with its instructor, behind the instructor password."))
    })
    # The sections by instructor, or the gate where they would be.
    output$taught <- renderUI({
      if (isTRUE(instructor_access())) reactable::reactableOutput(session$ns("taught_table"))
      else instructorGateUI(session$ns("instructor_gate"))
    })
    output$taught_table <- reactable::renderReactable({
      req(isTRUE(instructor_access()))
      p <- payload(); req(p)
      t <- section_instructor_table(p, shown_type())
      req(nrow(t) > 0L)
      rate <- function(name) reactable::colDef(name = name, align = "right", na = "\u2014",
                                               format = reactable::colFormat(suffix = "%", digits = 1))
      reactable::reactable(
        t, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, searchable = TRUE, defaultPageSize = 30,
        columns = list(
          term = reactable::colDef(name = "Term", minWidth = 150),
          instructor = reactable::colDef(name = "Instructor", minWidth = 170, na = "None recorded"),
          n_attempts = cedar_count_coldef("Graded students"),
          n_dfw = cedar_count_coldef("DFW"),
          dfw_pct = rate("Section DFW rate"),
          course_dfw_pct = rate("The course's DFW rate"),
          band_lo = rate("Chance allows from"),
          band_hi = rate("Chance allows to"),
          position = reactable::colDef(name = "Against the course's rate", minWidth = 190)))
    })
    output$strip <- plotly::renderPlotly({
      s <- strip(); req(length(s$rows) > 0L)
      plot_section_strip(s)
    })
    output$terms <- reactable::renderReactable({
      p <- payload(); req(p)
      t <- section_term_table(p, shown_type())
      req(nrow(t) > 0L)
      t <- t[c("term", "n_sections", "n_small_sections", "dfw_pct", "lo_pct", "hi_pct", "n_above", "n_below",
               "spread_pts")]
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
      cedar_method_notes(
        start = paste0("We take each section of the course in a term and work out its DFW rate: the share of its students with a ",
                       "grade or a late withdrawal who got a D, an F or a withdrawal. A through C and CR are passing here, ",
                       "whatever the page's other settings."),
        count = c(
          "Each dot is one section. A larger dot is a larger section. The upright mark is the rate of the term's sections together.",
          paste0("Points apart is about how far a typical section's rate is from the course's. Small sections differ by chance ",
                 "even when they are graded the same way, so we take that part out first. If only chance separates the sections, ",
                 "it is 0. It combines the terms of one term type, and a larger term counts for more."),
          "The lowest and highest section are averages over the terms."),
        compare = c(
          paste0("A dot is colored when its rate is further from the course's than chance usually puts a section of its size ",
                 "(outside a 95% range). Out of twenty sections, about one will be colored by chance."),
          paste0("To decide whether sections are growing more or less alike, we fit a straight line through the terms. We say so ",
                 "only when the change is larger than chance and the usual ups and downs would explain. Most courses show no clear change.")),
        left_out = c(
          paste0("A term is drawn when the course had at least ", m$min_sections, " sections of at least ", m$min_section_n,
                 " students with a grade, on one campus. Smaller sections are left out. ", "The chart draws ", fmt_count(nrow(p$terms)), " of the course's ",
                 fmt_count(m$n_course_terms), " terms."),
          paste0("A direction needs at least ", m$min_trend_terms, " terms of one term type.")),
        caution = c(
          "Sections can differ because of the time of day, how the class is taught, or which students chose it. The chart does not show which.",
          "No dot is named. With the instructor password, pointing at a dot shows who taught it, and the panel under the chart lists every section."),
        current = if (!is.null(m$graded_edge)) paste0("Grades are in through ", fmt_term(m$graded_edge), "."),
        statistics = "dfw-rates#sections")
    })
  })
}
