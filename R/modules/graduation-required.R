# Dept Trends > Graduation: The Courses Their Programs Require
#
# For a department's majors who left far along with no degree, one degree
# plan at a time: each course the plan names, as shares of the students who
# left and took it here (failed and never passed, failed and passed later),
# beside the program's students who finished and failed it at least once
# (graduation_required_shares(), plot_exit_required(),
# features/graduation-dashboard.R).
#
# It reads the department's Graduation payload (graduation_summary_payload()'s
# `summary`), so a plan is one of the department's own programs. It was a
# section of each group's tab on Bird's Eye > Graduation; a plan's courses are
# a department's to act on, so it lives with the department.
#
# The module only lays the payload out.
#
# Exported functions:
#   graduationRequiredUI(id, question, concept)
#   graduationRequiredServer(id, payload, active)

# question  the section's sentence: what it answers, for whom.
# concept   its plain account (docs/_data/concepts.yml).
graduationRequiredUI <- function(id, question, concept) {
  ns <- NS(id)
  dashboard_section(
    "The Courses Their Programs Require", question,
    method = uiOutput(ns("method")), concept = concept,
    uiOutput(ns("status")),
    selectInput(ns("plan"), "Degree plan (this section only)", choices = NULL, width = "100%"),
    plotly::plotlyOutput(ns("plot"), height = "auto"),
    cedar_data_panel(reactable::reactableOutput(ns("table")),
                     description = "Each required course: who took it here and how many failed it, then who had no attempt here."))
}

# payload  reactive: a build_graduation_dashboard() result holding `required`,
#          NULL when its build failed (the notification says why).
# active   reactive: TRUE while the section's tab is open. The plan list waits
#          for it, so a hidden tab sends no choices.
graduationRequiredServer <- function(id, payload, active) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    has_rows <- function(p) !is.null(p) && p$meta$n_far > 0L && !is.null(p$required)

    # The plans with enough students to list, largest first.
    plans <- reactive({
      p <- payload(); req(has_rows(p))
      shown <- p$required$programs[p$required$programs$shown, ]
      # No plan to show: an empty list, not a label pasted from nothing.
      if (nrow(shown) == 0L) return(character(0))
      stats::setNames(shown$catalog_id, paste0(shown$label, " (", n(shown$n_students), " students)"))
    })
    observeEvent(if (isTRUE(active())) plans(), {
      keep <- if (isTRUE(input$plan %in% plans())) input$plan else if (length(plans()) > 0L) plans()[[1]] else character(0)
      updateSelectInput(session, "plan", choices = plans(), selected = keep)
    })
    plan <- reactive({ req(length(plans()) > 0L, input$plan %in% plans()); input$plan })
    shares <- reactive({ p <- payload(); id <- plan(); graduation_required_shares(p, id) })

    # A status output says only why the figures are missing.
    output$status <- renderUI({
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_rows(p)) return(empty_state(paste0("None of these students left with ", graduation_far_words(p$meta), ".")))
      if (length(plans()) == 0L) return(empty_state("No degree plan has enough of these students to list."))
      if (isTRUE(input$plan %in% plans()) && all(is.na(shares()$failed_pct))) {
        empty_state(paste0("No course in this plan was taken here by ", p$required$meta$min_n,
                           " or more of these students."))
      }
    })
    output$plot <- plotly::renderPlotly({
      req(any(!is.na(shares()$failed_pct)))
      plot_exit_required(payload(), plan())
    })
    output$table <- reactable::renderReactable({
      rows <- shares()
      shown <- data.frame(course = rows$subject_course, title = rows$title, took = rows$n_took,
                          never = rows$n_tried, never_pct = rows$never_pct / 100,
                          later = rows$n_failed_later, later_pct = rows$later_pct / 100, none = rows$n_none,
                          finished_took = rows$n_finished_took, finished_failed = rows$n_finished_failed,
                          finished_pct = rows$finished_pct / 100, stringsAsFactors = FALSE)
      compared <- !all(is.na(shown$finished_took))
      if (!compared) shown <- shown[, setdiff(names(shown), c("finished_took", "finished_failed", "finished_pct"))]
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, pagination = FALSE,
        # Eleven columns: narrow enough that the finishers' share is on the page.
        columns = c(list(
          course = reactable::colDef(name = "Course", minWidth = 95),
          title = reactable::colDef(name = "Title", minWidth = 160),
          took = cedar_count_coldef("Left: took it here", minWidth = 80),
          never = cedar_count_coldef("Students", minWidth = 75), never_pct = cedar_percent_coldef("Share", minWidth = 70),
          later = cedar_count_coldef("Students", minWidth = 75), later_pct = cedar_percent_coldef("Share", minWidth = 70),
          none = cedar_count_coldef("Left: no attempt here", minWidth = 80)),
          if (compared) list(
            finished_took = cedar_count_coldef("Took it here", minWidth = 80),
            finished_failed = cedar_count_coldef("Failed it at least once", minWidth = 85),
            finished_pct = cedar_percent_coldef("Share", minWidth = 70))),
        columnGroups = c(list(
          reactable::colGroup(name = "Left: failed, never passed", columns = c("never", "never_pct")),
          reactable::colGroup(name = "Left: failed, passed later", columns = c("later", "later_pct"))),
          if (compared) list(reactable::colGroup(name = "Finished",
                                                 columns = c("finished_took", "finished_failed", "finished_pct")))))
    })
    output$method <- renderUI({
      p <- payload(); req(has_rows(p))
      m <- p$required$meta
      cedar_method_notes(
        start = c(
          paste0("We start with the students who left without a degree with ", graduation_far_words(p$meta),
                 ", and match each one's program in their last term to its degree plan. A pre-major counts under the plan it leads ",
                 "to. A student with two majors counts under each."),
          graduation_required_lead(p),
          if (isTRUE(input$plan %in% plans())) graduation_plan_note(p, input$plan)),
        count = c(
          "For each course the plan requires by name, we count the students who took it here on any campus. That means they got a grade or withdrew late. A lab is counted apart from its lecture.",
          "Failed at least once: the student got a grade below C or withdrew late. Never passed: no passing grade by their last term. Passed later: a pass after a failed try.",
          "Every share is out of the students who took the course here."),
        compare = if (isTRUE(p$meta$compares_finished)) c(
          "Beside them we show the program's students who finished their degree, and what share of those failed the same course at least once.",
          "If both groups often failed a course, it is hard for everyone. If the students who left failed it far more often, it may be where they got stuck. We do not test these differences, so look at the number of students as well as the share."
        ) else "We have no one to compare these students with. They are counted by attempted credits, and we have no attempted total for students who finished.",
        left_out = c(
          paste0("Students with no attempt here are not in any share. The table counts them. They may still need the course, or they ",
                 "may have met it with transfer or test credit, or before our records begin. ", graduation_credit_source_note(p)),
          "We do not look at choices between courses, electives, general education, or the starting math and English courses.",
          paste0("A share needs at least ", m$min_n, " students who took the course here. A plan needs the same number of students who left. ",
                 n(m$n_plans_withheld), if (m$n_plans_withheld == 1L) " plan has" else " plans have", " fewer (",
                 n(m$n_students_withheld), if (m$n_students_withheld == 1L) " student)." else " students).")),
        caution = c(
          "This shows how many of the students who left had failed the course. It does not show how many of the course's students went on to leave, or that the course is why they left.",
          "Plans come from the current catalog. A student may have started under a different one. A course no one had taken under its current number shows a dash."),
        statistics = "graduation#required-courses")
    })
  })
}
