# Course Dynamics > Downstream > Coming Back > By Classification (nested in server.R's Coming Back tab)
#
# The course's students side by side by where each stood when the term began:
# for each group, how often those who passed came back against those who did
# not. A pair of bars a group, a panel a campus, then the counts in a data
# fold.
#
# The module holds no analysis. server.R runs get_course_persistence() with
# `split = "classification"` (a group is student_term_group()'s) and passes
# the rows in; course_persistence_by_group() and
# build_course_persistence_group_plot() (features/course-report.R) lay them
# out.
#
# Exported functions:
#   comingBackGroupsUI(id, course)
#   comingBackGroupsServer(id, persistence, semesters)

comingBackGroupsUI <- function(id, course) {
  ns <- NS(id)
  dashboard_subsection(
    "By Classification",
    paste0("Did ", course, "'s students come back at different rates depending on where they stood when the term began?"),
    method = tags$ul(
      tags$li("Each student's term in the course is set in the group they began that term in: the registrar's classification at the end of their previous term, which goes by credits earned, transfer credit included. First term here is a student's first term at their level, whether they arrived first-time or as a transfer. Not known is a term whose previous term has no graded report on file, or a record that begins before the data."),
      tags$li("Passed and did not pass follow the failing rule in Settings. Did not pass is a failing grade or a late withdrawal; a student who dropped early is in neither and is counted in the table."),
      tags$li("Came back is as in Passed Against Did Not Pass, read at the semester chosen there: enrolled that fall or spring semester, or graduated first."),
      tags$li(paste0("A rate needs ", COURSE_PERSISTENCE_GROUP_MIN_N, " students, and the difference needs both rates. A group with fewer has no bar, and the table shows how many students it has and not how many came back.")),
      tags$li("A student who took the course in two terms counts once a term, in the group they began each in. Students are counted by the campus that taught the course."),
      tags$li("It describes who came back, not why.")
    ),
    concept = "course-dynamics.coming-back-by-classification",
    uiOutput(ns("body"))
  )
}

# persistence   reactive: get_course_persistence() rows with `group`, run with
#               min_n = 1 (the guard is the view's).
# semesters     reactive: the regular terms on the tab reads (1, 2 or 3).
comingBackGroupsServer <- function(id, persistence, semesters) {
  moduleServer(id, function(input, output, session) {
    by_group <- reactive({
      rows <- tryCatch(persistence(), error = function(e) {
        showNotification(paste("Coming Back, by classification:", conditionMessage(e)), type = "error", duration = 10)
        NULL
      })
      if (is.null(rows)) return(NULL)
      if (nrow(rows) == 0L) return(tibble::tibble())
      course_persistence_by_group(rows, semesters())
    })
    has_rate <- function(t) nrow(t) > 0L && any(!is.na(t$passed_rate) | !is.na(t$not_passed_rate))

    output$body <- renderUI({
      t <- by_group()
      if (is.null(t)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_rate(t)) {
        return(empty_state(paste0("No group has ", COURSE_PERSISTENCE_GROUP_MIN_N,
                                  " students who passed, or who did not, that many semesters on.")))
      }
      tagList(
        plotly::plotlyOutput(session$ns("plot"), height = paste0(course_persistence_group_plot_height(t), "px")),
        cedar_data_panel(reactable::reactableOutput(session$ns("table")),
                         description = "Each group's students who passed and who did not, and how many of each came back."))
    })

    output$plot <- plotly::renderPlotly({
      t <- by_group()
      req(!is.null(t), has_rate(t))
      build_course_persistence_group_plot(t, semesters())
    })

    output$table <- reactable::renderReactable({
      t <- by_group()
      req(!is.null(t), nrow(t) > 0L)
      shown <- data.frame(campus = t$campus, group = as.character(t$group),
                          n_passed = t$n_passed, passed_back = t$passed_back, passed_rate = t$passed_rate,
                          n_not_passed = t$n_not_passed, not_passed_back = t$not_passed_back,
                          not_passed_rate = t$not_passed_rate, gap = t$gap_pts, early = t$n_early_drop,
                          stringsAsFactors = FALSE)
      reactable::reactable(
        shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, sortable = FALSE, pagination = FALSE,
        columns = list(
          campus = reactable::colDef(name = "Campus", minWidth = 70),
          group = reactable::colDef(name = "When the term began", minWidth = 250),
          n_passed = cedar_count_coldef("Students"),
          passed_back = cedar_count_coldef("Came back"),
          passed_rate = cedar_percent_coldef("Rate"),
          n_not_passed = cedar_count_coldef("Students"),
          not_passed_back = cedar_count_coldef("Came back"),
          not_passed_rate = cedar_percent_coldef("Rate"),
          gap = reactable::colDef(name = "Difference (points)", align = "right", na = "—",
                                  format = reactable::colFormat(digits = 1)),
          early = cedar_count_coldef("Dropped early")),
        columnGroups = list(
          reactable::colGroup(name = "Passed", columns = c("n_passed", "passed_back", "passed_rate")),
          reactable::colGroup(name = "Did not pass", columns = c("n_not_passed", "not_passed_back", "not_passed_rate"))))
    })
  })
}
