# Course Dynamics > Downstream > Coming Back > Group by Group (nested in server.R's Coming Back tab)
#
# The course's students side by side in groups: for each group, how often
# those who passed came back against those who did not. A Compare by switch
# picks the grouping (COURSE_PERSISTENCE_SPLITS: classification, a first term
# here or a later one, how the student arrived). A pair of bars a group, a
# panel a campus, then the counts in a data fold.
#
# The module holds no analysis. server.R passes a function that runs
# get_course_persistence() with the chosen `split` (a group is
# student_term_group()'s); course_persistence_by_group() and
# build_course_persistence_group_plot() (features/course-report.R) lay the
# rows out.
#
# Exported functions:
#   comingBackGroupsUI(id, course)
#   comingBackGroupsServer(id, persistence, semesters)

comingBackGroupsUI <- function(id, course) {
  ns <- NS(id)
  splits <- COURSE_PERSISTENCE_SPLITS
  dashboard_subsection(
    "Group by Group",
    paste0("Did some groups of ", course, "'s students come back more often than others?"),
    method = tags$ul(
      tags$li("Compare by sets each student's term in the course in one group."),
      tags$li(tags$strong("Classification: "), "the group the student began that term in: the registrar's classification at the end of their previous term, which goes by credits earned, transfer credit included. First term here is a student's first term at their level, whether they arrived first-time or as a transfer. Not known is a term whose previous term has no graded report on file, or a record that begins before the data."),
      tags$li(tags$strong("First term here or continuing: "), "a student's first term at their level is First term here, apart for students the registrar records as arriving first-time and as transfers. Any term after it is Continuing. Not known is a student with no earlier term on file whose record shows no arrival that term: they were here before the data begins, were readmitted, or changed level."),
      tags$li(tags$strong("How they arrived: "), "how the registrar's record says the student first arrived at their level, first-time or as a transfer, carried to every later term of theirs. Arrival not on record is a student whose first term in the data shows no arrival: they were here before the data begins, were readmitted, or changed level."),
      tags$li("Passed and did not pass follow the failing rule in Settings. Did not pass is a failing grade or a late withdrawal; a student who dropped early is in neither and is counted in the table."),
      tags$li("Came back is as in Passed Against Did Not Pass, read at the semester chosen there: enrolled that fall or spring semester, or graduated first."),
      tags$li(paste0("A rate needs ", COURSE_PERSISTENCE_GROUP_MIN_N, " students, and the difference needs both rates. A group with fewer has no bar, and the table shows how many students it has and not how many came back.")),
      tags$li("A student who took the course in two terms counts once a term, in the group that term falls in. Students are counted by the campus that taught the course."),
      tags$li("It describes who came back, not why.")
    ),
    concept = "course-dynamics.coming-back-groups",
    radioButtons(ns("by"), "Compare by",
                 choices = stats::setNames(names(splits), vapply(splits, function(x) x$label, character(1))),
                 selected = names(splits)[[1]], inline = TRUE),
    uiOutput(ns("body"))
  )
}

# persistence   function(split): get_course_persistence() rows with `group`
#               for that split, run with min_n = 1 (the guard is the view's).
#               It is called inside a reactive, so it may read reactives.
# semesters     reactive: the regular terms on the tab reads (1, 2 or 3).
comingBackGroupsServer <- function(id, persistence, semesters) {
  moduleServer(id, function(input, output, session) {
    split <- reactive({
      by <- input$by
      req(length(by) == 1L, by %in% names(COURSE_PERSISTENCE_SPLITS))
      by
    })
    by_group <- reactive({
      rows <- tryCatch(persistence(split()), error = function(e) {
        # A failed req() is not an error to report: it waits for its inputs.
        if (inherits(e, "shiny.silent.error")) stop(e)
        showNotification(paste("Coming Back, group by group:", conditionMessage(e)), type = "error", duration = 10)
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
          group = reactable::colDef(name = COURSE_PERSISTENCE_SPLITS[[split()]]$column, minWidth = 250),
          n_passed = cedar_count_coldef("Students"),
          passed_back = cedar_count_coldef("Came back"),
          passed_rate = cedar_percent_coldef("Rate"),
          n_not_passed = cedar_count_coldef("Students"),
          not_passed_back = cedar_count_coldef("Came back"),
          not_passed_rate = cedar_percent_coldef("Rate"),
          gap = reactable::colDef(name = "Difference (points)", align = "right", na = "\u2014",
                                  format = reactable::colFormat(digits = 1)),
          early = cedar_count_coldef("Dropped early")),
        columnGroups = list(
          reactable::colGroup(name = "Passed", columns = c("n_passed", "passed_back", "passed_rate")),
          reactable::colGroup(name = "Did not pass", columns = c("n_not_passed", "not_passed_back", "not_passed_rate"))))
    })
  })
}
