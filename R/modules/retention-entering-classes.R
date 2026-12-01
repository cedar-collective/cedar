# Bird's Eye > Retention: the entering-class sections
#
# Two sections of the Retention page (modules/retention-dashboard.R), as a
# module of their own inside it: how much of each entering class is still
# enrolled in its first semesters, by how the students entered, and the summer
# after a class's first spring. They were the First Year page until 2026-11;
# ?tab=first-year opens Retention.
#
# The module holds no analysis: it reads the page's term type, level and home
# campuses (`scope`) and who a class holds, calls
# retention_dashboard_milestones() (features/retention-dashboard.R) and
# build_first_year_summer() (features/summer-sections.R) and lays out their
# rows. Each is read once per scope a process is asked for.
#
# Exported functions:
#   retentionEnteringClassesUI(id)   list(`classes`, `summer`): the two sections, for the page to place
#   retentionEnteringClassesServer(id, student_terms, degrees, programs, attempts, courses, course_codes, edges, scope)

# The two sections. The page places each where it belongs: the classes before
# its year-by-year pace section, the summer beside its other summer section.
retentionEnteringClassesUI <- function(id) {
  ns <- NS(id)
  list(
    classes = dashboard_section(
      "Each Entering Class, Semester by Semester",
      "How much of each entering class is still enrolled in its 2nd, 3rd, 4th and 5th semesters?",
      method = uiOutput(ns("method_milestones")), concept = "retention.entering-classes",
      radioButtons(ns("entry"), "Entering students", choices = RETENTION_ENTRY_CHOICES,
                   selected = "first_time", inline = TRUE),
      uiOutput(ns("milestones_status")),
      plotly::plotlyOutput(ns("milestones_plot"), height = "380px")
    ),
    summer = dashboard_section(
      "The Summer After the First Spring",
      "Do students who take a course the summer after their first spring come back in the fall more often?",
      method = uiOutput(ns("method_summer")), concept = "retention.first-spring-summer",
      uiOutput(ns("summer_status")),
      plotly::plotlyOutput(ns("summer_plot"), height = "340px"),
      info_panel(
        "Coming back goes with a summer course; this does not show the course is why", tone = "warning",
        tags$p("A student who signs up for summer has usually already decided to come back, and differs from one who ",
               "does not in ways the data holds (credits, grades) and ways it does not (money, work, plans).")),
      dashboard_subsection(
        "Their Summer Courses",
        "The courses these students took most that summer.",
        reactable::reactableOutput(ns("summer_courses")))
    )
  )
}

# Who an entering class holds: the page's choices, and what each asks the cone
# for. Full-time is the time status of the entering term.
RETENTION_ENTRY_CHOICES <- c("First-time" = "first_time", "First-time, full-time" = "first_time_ft",
                             "New transfer" = "transfer", "Everyone new at this level" = "all")
RETENTION_ENTRY_OPTIONS <- list(
  first_time = list(entry = "first_time", time_status = NULL),
  first_time_ft = list(entry = "first_time", time_status = "FT"),
  transfer = list(entry = "transfer", time_status = NULL),
  all = list(entry = "all", time_status = NULL)
)

.retention_entry_note <- function(entry, type, n_summer_starts) {
  switch(entry,
    first_time = paste0(
      "An entering class is the students the registrar's record calls first-time in that ", type,
      " term and who were enrolled in it, by home campus that term. A student who took college courses in high school ",
      "enters when the record calls them first-time, not at their first course. A first-time student who started in the ",
      "summer and was enrolled that fall is in the fall class, as federal reporting counts them (",
      fmt_count(n_summer_starts), " over these classes). The full-time choice keeps those full-time in their entering term."),
    transfer = paste0("An entering class is the students the registrar's record calls a new transfer in that ", type,
                      " term and who were enrolled in it, by home campus that term."),
    all = paste0("An entering class is every student whose first enrolled term at this level was that ", type,
                 " term, by home campus that term. It includes transfer students and, among undergraduates, students ",
                 "taking college courses while in high school."))
}

# ── Shared results, as jobs ──────────────────────────────────────────────────

# The two results the entering-class sections share across sessions, each a
# key and a build, for one way of choosing who a class holds (`entry`, a name
# of RETENTION_ENTRY_OPTIONS): `milestones` (each class, semester by semester)
# and `summer` (each class in the summer after its first spring). Read by the
# reactives below and by the page's preload (retention_preload_jobs()).
# `tables` is list(student_terms, attempts, degrees, programs, edges); `scope`
# is retention_page_scope().
retention_entering_jobs <- function(tables, scope, entry) {
  if (length(entry) != 1L || !entry %in% names(RETENTION_ENTRY_OPTIONS)) {
    stop("[retention-entering-classes.R] an entering class is one of ",
         paste(names(RETENTION_ENTRY_OPTIONS), collapse = ", "), call. = FALSE)
  }
  option <- RETENTION_ENTRY_OPTIONS[[entry]]
  opt <- list(term_type = scope$term_type, student_level = scope$level, campus = scope$campus,
              data_edges = tables$edges, entry = option$entry, entry_time_status = option$time_status)
  list(
    milestones = list(
      key = list("retention_milestones", scope$term_type, scope$level, scope$campus, entry),
      build = function() retention_dashboard_milestones(tables$student_terms, tables$degrees, opt, tables$programs)),
    summer = list(
      key = list("first_year_summer", scope$term_type, scope$level, scope$campus, entry),
      build = function() build_first_year_summer(tables$student_terms, tables$attempts, tables$degrees,
                                                 tables$programs, opt)))
}

# ── Server ───────────────────────────────────────────────────────────────────

# student_terms, degrees, programs, attempts, edges   the loaded tables and edges.
# courses, course_codes   the course dimension, for titles.
# scope   reactive: the page's retention_page_scope(); it waits (req()) while
#         the page is not open.
# shared  function(job, what): the page's reader of a shared result, behind its
#         overlay, telling the reader of a caught error.
retentionEnteringClassesServer <- function(id, student_terms, degrees, programs, attempts, courses, course_codes, edges,
                                           scope, shared) {
  moduleServer(id, function(input, output, session) {
    tables <- list(student_terms = student_terms, attempts = attempts, degrees = degrees, programs = programs,
                   edges = edges)
    jobs <- reactive({ sc <- scope(); req(sc, input$entry); retention_entering_jobs(tables, sc, input$entry) })
    # Each class in the summer after its first spring.
    summer <- reactive(shared(jobs()$summer, "Summer"))
    summer_rows <- reactive({ s <- summer(); req(s); summer_return_by_taking(s) })
    output$summer_status <- renderUI({
      s <- summer()
      if (is.null(s)) return(empty_state("The summer figures could not be built; the notification says why."))
      if (!any(!is.na(summer_rows()$back_took_pct))) empty_state("No entering class in this scope has a settled fall after its first spring.")
    })
    output$summer_plot <- plotly::renderPlotly({
      rows <- summer_rows(); req(any(!is.na(rows$back_took_pct)))
      plot_summer_return(rows, label = function(r) paste(vapply(as.integer(r$group), fmt_term, character(1)), "class"))
    })
    output$summer_courses <- reactable::renderReactable({
      s <- summer(); req(s)
      cedar_course_share_table(s$courses, describe_courses(s$courses$subject_course, courses, course_codes),
                               "Of those who took a summer course")
    })
    output$method_summer <- renderUI({
      s <- summer(); req(s)
      m <- s$meta
      tags$ul(
        tags$li(paste0("The students of each entering class who were enrolled in its first spring: the 2nd semester ",
                       "of a fall class, the entering term of a spring one. ", fmt_count(m$n_students), " students over ",
                       "these classes; ", fmt_count(m$n_took), " took a course here in the summer after.")),
        tags$li(paste0("Back in the fall means enrolled then at this university, on any campus, or awarded a degree by ",
                       "then. A class is read once that fall has settled (enrollment is settled through ",
                       fmt_term(m$edge), "), and a line needs 30 students for a point.")),
        tags$li(if (length(m$course_terms) == 0L) "No summer in this scope has posted grades, so no course is listed."
                else paste0("Courses are graded attempts in ", paste(vapply(m$course_terms, fmt_term, character(1)), collapse = ", "),
                            ", by the campus that taught them, as a share of the ", fmt_count(m$n_course_students),
                            " students who took a course in those summers. A course taken by fewer than ", m$min_n,
                            " of them is not listed.")))
    })

    # The entering classes are read on their own, so choosing who a class
    # holds rebuilds this chart and nothing else.
    milestones <- reactive(shared(jobs()$milestones, "Entering classes"))

    output$milestones_status <- renderUI({
      ms <- milestones()
      if (is.null(ms)) return(empty_state("The entering classes could not be read; the notification says why."))
      if (!any(!is.na(ms$here_pct))) empty_state("No entering class in this scope has a settled later term to read.")
    })
    output$milestones_plot <- plotly::renderPlotly({
      ms <- milestones(); req(ms, any(!is.na(ms$here_pct)))
      plot_entering_class_milestones(list(milestones = ms))
    })
    output$method_milestones <- renderUI({
      ms <- milestones(); req(ms)
      tags$ul(
        tags$li(.retention_entry_note(attr(ms, "entry"), tolower(names(RETENTION_TERM_TYPES)[RETENTION_TERM_TYPES == scope()$term_type]), attr(ms, "n_summer_starts"))),
        tags$li("Still enrolled means enrolled in that later term on any campus, or awarded a degree by then. A student away one term and back the next is missing from the first and counted in the second."),
        tags$li(paste0("Each line is one semester of the class's time here: the entering term is the 1st, so a year on is ",
                       "the 3rd, the one retention is usually quoted at. A semester is a fall or a spring; summer is not ",
                       "counted. The gap between two lines is the share lost between them.")),
        tags$li(paste0("A line stops at the last class whose later term has settled (enrollment settled through ",
                       fmt_term(attr(ms, "edge")), "). ",
                       if (identical(attr(ms, "entry"), "all")) paste0(
                         fmt_term(attr(ms, "first_term")), " is the first term on record, so no one can be called new in it: ",
                         fmt_count(attr(ms, "n_first_term")), " students first seen then are in no class. "),
                       "A class needs ",
                       attr(ms, "min_n"), " students for a rate.")))
    })
  })
}
