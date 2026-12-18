# Shiny Module: Course Dynamics > DFW > Instructors Term by Term
#
# How far apart a course's instructors sit on its DFW rate, term by term, set
# against how far apart chance alone would put classes of their sizes: the
# gap a department can set out to close, shown so a reader can see whether
# chance is the whole story.
#
# The module holds no analysis. It reads build_course_section_spread()
# (features/course-section-spread.R) with an instructor as the unit, once for
# the course, campuses and grade rule on the page, every term type, and lays
# out one term type at a time: a card a series (the gap beyond chance pooled
# over its terms beside what chance alone gives), the two lines term by term,
# and each term's instructors as dots. The term type opens on the one with
# the most students and keeps a reader's choice while the course stays.
#
# The dots and lines are open to everyone and name no one. An instructor's
# rate beside their name is behind the shared instructor gate
# (modules/instructor-gate.R): the gate sits in a folded panel under the
# charts, and while it is open a dot's hover text names the instructor and
# the panel lists every instructor drawn.
#
# Exported functions:
#   courseInstructorGapUI(id)
#   courseInstructorGapServer(id, course, campus, passing_grades, active, attempts, edges,
#                             instructor_access, instructor_password)

courseInstructorGapUI <- function(id) {
  ns <- NS(id)
  dashboard_subsection(
    "Instructors Term by Term",
    "Is the gap between this course's instructors' DFW rates more than chance, and is it closing?",
    method = uiOutput(ns("method")), concept = "course-dynamics.instructor-gap",
    uiOutput(ns("controls")),
    uiOutput(ns("body")))
}

# course, campus       reactives: the page's course id and teaching campuses (NULL for every campus).
# passing_grades       reactive: the grades the DFW tab's grade rule counts as passing.
# active               reactive: TRUE while the DFW tab is open.
# attempts, edges      cedar_attempts and the data edges.
# instructor_access    the session's shared instructor-gate flag.
# instructor_password  the configured password ("" when none is).
courseInstructorGapServer <- function(id, course, campus, passing_grades, active, attempts, edges,
                                      instructor_access, instructor_password) {
  moduleServer(id, function(input, output, session) {
    instructorGateServer("instructor_gate", instructor_access, instructor_password,
                         what = "The names of the instructors behind these dots")
    payload <- reactive({
      req(isTRUE(active()), course())
      tryCatch(
        build_course_section_spread(attempts, list(course = course(), campus = campus(), data_edges = edges,
                                                   unit = "instructor", passing_grades = passing_grades())),
        error = function(e) {
          showNotification(paste("The course's instructors could not be read:", conditionMessage(e)),
                           type = "error", duration = 10)
          NULL
        })
    })
    types_drawn <- reactive({
      p <- payload(); req(p)
      if (nrow(p$terms) == 0L) character() else intersect(DFW_TERM_TYPES, unique(p$terms$term_type))
    })

    # One term type at a time: a gap's line is read within a type. A new
    # course opens on the type most of its students take it in; a redraw for
    # the same course (the grade rule) keeps the reader's choice.
    set_for <- reactiveVal(NULL)
    output$controls <- renderUI({
      p <- payload(); req(p)
      types <- types_drawn()
      if (length(types) == 0L) return(NULL)
      kept <- isolate(input$term_type)
      same_course <- identical(isolate(set_for()), p$meta$course)
      selected <- if (same_course && !is.null(kept) && kept %in% types) kept else section_spread_default_type(p)
      set_for(p$meta$course)
      radioButtons(session$ns("term_type"), "Term type",
                   choices = stats::setNames(types, tools::toTitleCase(types)), selected = selected, inline = TRUE)
    })
    shown_type <- reactive({
      types <- types_drawn()
      req(length(types) > 0L, input$term_type, input$term_type %in% types)
      input$term_type
    })
    strip <- reactive({
      p <- payload(); req(p)
      section_strip_data(p, shown_type(), with_instructor = isTRUE(instructor_access()))
    })

    output$body <- renderUI({
      p <- payload(); req(p)
      if (length(types_drawn()) == 0L) {
        return(empty_state(paste0(
          "No term had ", p$meta$min_sections, " instructors with ", p$meta$min_section_n,
          " or more graded students each, so there are no instructors to set side by side.")))
      }
      type <- shown_type()
      f <- section_spread_findings(p, type)
      rows <- strip()$rows
      pts <- function(v) sprintf("%.1f", v)
      tagList(
        # One card a series: the gap beyond chance, with what chance alone
        # gives drawn under it on one scale.
        if (nrow(f) > 0L) div(class = "finding-card-row", lapply(seq_len(nrow(f)), function(i) {
          top <- max(f$spread_pts[[i]], f$chance_pts[[i]], 1) * 1.15
          cedar_finding_card(
            f$label[[i]], headline = pts(f$spread_pts[[i]]),
            caption = "points between an instructor's DFW rate and the course's, chance taken out",
            warn = identical(f$verdict[[i]], "beyond_chance"),
            cedar_compare_bars(data.frame(
              label = c("Gap beyond chance", "Chance alone, classes this size"),
              share = c(f$spread_pts[[i]], f$chance_pts[[i]]) / top,
              text = paste(pts(c(f$spread_pts[[i]], f$chance_pts[[i]])), "points"),
              reference = c(FALSE, TRUE), stringsAsFactors = FALSE)),
            tags$p(class = "stat-compare", tags$strong(paste0(SECTION_SPREAD_VERDICTS[[f$verdict[[i]]]], "."))),
            tags$p(class = "stat-compare", paste0(
              "Over ", f$terms_read[[i]], if (f$terms_read[[i]] == 1L) " term: " else " terms: ",
              f$direction[[i]], ".")))
        })),
        plotly::plotlyOutput(session$ns("lines"), height = "340px"),
        plotly::plotlyOutput(session$ns("strip"), height = paste0(150L + 34L * length(rows), "px")),
        cedar_data_panel(reactable::reactableOutput(session$ns("terms")),
                         description = "Each term drawn: its instructors, the course's rate, the gap beyond chance and what chance alone gives."),
        cedar_data_panel(uiOutput(session$ns("taught")), title = "Each instructor drawn",
                         description = "Every instructor's rate each term, named, behind the instructor password."))
    })
    output$lines <- plotly::renderPlotly({
      p <- payload(); req(p)
      lines <- section_spread_lines(p, shown_type())
      req(nrow(lines) > 0L)
      plot_section_spread_lines(lines, unit = "instructor")
    })
    output$strip <- plotly::renderPlotly({
      s <- strip(); req(length(s$rows) > 0L)
      plot_section_strip(s)
    })
    output$terms <- reactable::renderReactable({
      p <- payload(); req(p)
      t <- section_term_table(p, shown_type())
      req(nrow(t) > 0L)
      t <- t[c("term", "n_sections", "n_attempts", "dfw_pct", "n_above", "n_below", "spread_pts", "chance_pts",
               "n_small_sections", "n_unattributed")]
      points <- function(name) reactable::colDef(name = name, align = "right", na = "—",
                                                 format = reactable::colFormat(digits = 1))
      reactable::reactable(
        t, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 30,
        columns = list(
          term = reactable::colDef(name = "Term", minWidth = 130),
          n_sections = cedar_count_coldef("Instructors drawn"),
          n_attempts = cedar_count_coldef("Their graded students"),
          dfw_pct = reactable::colDef(name = "The course's DFW rate", align = "right", na = "—",
                                      format = reactable::colFormat(suffix = "%", digits = 1)),
          n_above = cedar_count_coldef("Higher than chance allows"),
          n_below = cedar_count_coldef("Lower than chance allows"),
          spread_pts = points("Gap beyond chance (points)"),
          chance_pts = points("Chance alone (points)"),
          n_small_sections = cedar_count_coldef("Instructors with fewer students, left out"),
          n_unattributed = cedar_count_coldef("Students with no instructor recorded, left out")))
    })
    # The instructors by name, or the gate where they would be.
    output$taught <- renderUI({
      if (isTRUE(instructor_access())) reactable::reactableOutput(session$ns("taught_table"))
      else instructorGateUI(session$ns("instructor_gate"))
    })
    output$taught_table <- reactable::renderReactable({
      req(isTRUE(instructor_access()))
      p <- payload(); req(p)
      t <- section_instructor_table(p, shown_type())
      req(nrow(t) > 0L)
      rate <- function(name) reactable::colDef(name = name, align = "right", na = "—",
                                               format = reactable::colFormat(suffix = "%", digits = 1))
      reactable::reactable(
        t, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, searchable = TRUE, defaultPageSize = 30,
        columns = list(
          term = reactable::colDef(name = "Term", minWidth = 130),
          instructor = reactable::colDef(name = "Instructor", minWidth = 170),
          n_crns = cedar_count_coldef("Sections"),
          n_attempts = cedar_count_coldef("Graded students"),
          n_dfw = cedar_count_coldef("DFW"),
          dfw_pct = rate("Their DFW rate"),
          course_dfw_pct = rate("The course's DFW rate"),
          band_lo = rate("Chance allows from"),
          band_hi = rate("Chance allows to"),
          position = reactable::colDef(name = "Against the course's rate", minWidth = 190)))
    })
    output$method <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      cedar_method_notes(
        start = c(
          "We take the grades and late withdrawals in this course and group them by the instructor of the section. An instructor with two sections in a term has one rate for both.",
          "The DFW rate is the share that ended in a D, an F or a withdrawal. The choice at the top of this tab sets which grades count as passing."),
        count = c(
          "Each dot is one instructor's rate in one term. A larger dot means more students.",
          "The dashed line shows how far apart the instructors' rates would usually be if every instructor's students did equally well. Rates of small classes vary by chance, so this is not zero.",
          "The solid line, gap beyond chance, is about how far a typical instructor's rate is from the course's rate after we take that part out.",
          "The two lines do not add up to the total difference, because differences of this kind combine as squares. If the rates are 20 points apart as measured and chance accounts for 7, the gap beyond chance is about 19."),
        compare = c(
          "A dot is colored when its rate is further from the course's than chance usually puts a class of that size (outside a 95% range). About one instructor in twenty will be outside it by chance.",
          "The card adds the terms together, and larger terms count for more. It says most of the difference is more than chance when at least two thirds of it is, about half when it is between one third and two thirds, and mostly chance when it is less.",
          paste0("To decide whether the gap is growing or shrinking, we fit a straight line through the terms, as on DFW Rates. It takes at least ", m$min_trend_terms, " terms, and most courses show no clear change.")),
        left_out = c(
          paste0("A term is drawn when the course had at least ", m$min_sections, " instructors with at least ", m$min_section_n, " graded students each on a campus. An instructor with fewer is left out of that term."),
          if (m$n_unattributed > 0L) paste0(fmt_count(m$n_unattributed), if (m$n_unattributed == 1L) " student" else " students", " in sections with no instructor on record.")),
        caution = c(
          "Instructors teach at different times, in different formats, and to different students. This does not measure teaching.",
          "No dot is named. The names are behind the instructor password, in the panel under the charts."),
        current = if (!is.null(m$graded_edge)) paste0("Grades are in through ", fmt_term(m$graded_edge), "."),
        statistics = "dfw-rates#sections")
    })
  })
}
