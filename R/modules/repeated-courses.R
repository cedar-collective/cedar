# Bird's Eye > Repeated Courses (Shiny module)
#
# How often do students take a course again after a D, F or W, in which courses,
# and do they pass? Undergraduate courses, one term type at a time, for every
# college or the colleges and departments picked.
#
# No analysis here: get_repeat_courses() counts and
# R/features/repeated-courses.R shapes what is drawn. The opening scope is built
# ahead (repeated_courses_preload_jobs(), called from global.R).
#
# Exported functions:
#   repeatedCoursesUI(id, campuses, colleges, departments)
#   repeatedCoursesServer(id, attempts, dims, edges, active)
#   repeated_courses_job(attempts, edges, scope)
#   repeated_courses_preload_jobs(attempts, edges, campuses)

# campuses     teaching campuses to offer; the default ones are selected.
# colleges     the colleges that offer an undergraduate course.
# departments  departments by name; none picked reads every one.
repeatedCoursesUI <- function(id, campuses, colleges, departments) {
  ns <- NS(id)
  opens_on <- repeated_courses_default_scope(campuses)
  scope <- cedar_rate_scope_inputs(
    ns, "rc", c("campus", "college", "term_type"),
    choices = list(campus = campuses, college = colleges, term_type = REPEATED_COURSES_TERM_TYPES),
    selected = opens_on[c("campus", "term_type")], widths = c(campus = 2, college = 3, term_type = 2))
  tagList(
    filter_bar(
      "Repeated Courses",
      "Which courses students take again after a D, F or W, and how often they pass.",
      fluidRow(
        scope[1:2],
        column(3, cedar_carried_input(
          selectizeInput(ns("rc_dept"), "Department", choices = departments, selected = NULL, multiple = TRUE,
                         options = list(placeholder = "Every department")),
          "college", role = "narrower")),
        scope[3],
        column(2, filter_actions(
          actionButton(ns("rc_button"), "Show Repeats", class = "btn-primary", icon = icon("play")),
          cedar_link_menu(ns("rc_copy_url"))))
      ),
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    cedar_loading_overlay(
      ns("load"), run_button = ns("rc_button"), open_on_show = TRUE, emoji = "\U0001f332",
      loading_label = "Finding the courses students took again\u2026",
      dashboard_section(
        "How Many Are Repeats",
        "Of each term's course attempts, how many were by a student who had already taken the course and not passed it?",
        method = uiOutput(ns("method_share")), concept = "repeats.share",
        div(class = "trend-row trend-row--takeaway", uiOutput(ns("share_card")),
            plotly::plotlyOutput(ns("share_plot"), height = "320px"))),
      dashboard_section(
        "Which Courses",
        "Which courses do students take again most, and do they pass? Attempts are grouped by course and campus, over the latest three terms of the type picked.",
        method = uiOutput(ns("method_courses")), concept = "repeats.courses",
        # The section's own control: it acts at once, without Show Repeats.
        radioButtons(ns("rank"), "Rank courses by", choices = REPEATED_COURSES_RANKS, inline = TRUE),
        dashboard_subsection(
          "Where the Repeats Are",
          "Each course's repeats, of all its attempts.",
          uiOutput(ns("courses_chart"))),
        dashboard_subsection(
          "Do They Pass?",
          "Of the courses with 20 repeats or more, where do the fewest repeats pass, and where do they fall furthest behind first attempts?",
          radioButtons(ns("pass_order"), "Show first", choices = REPEAT_PASS_ORDERS, inline = TRUE),
          cedar_chart_hint(
            "A green dot far to the left may mark a course where a second try needs more support than the first one had.",
            "users/repeated-courses#reading-do-they-pass"),
          uiOutput(ns("pass_chart"))),
        cedar_data_panel(reactable::reactableOutput(ns("course_table")),
                         description = "Every course with a repeat, in the first chart's order."))
    )
  )
}

# One scope's result: its key and its build, for the page and the preload alike.
repeated_courses_job <- function(attempts, edges, scope) {
  scope <- do.call(repeated_courses_page_scope, scope)
  list(key = list("repeated_courses", scope),
       build = function() get_repeat_courses(attempts, repeated_courses_opt(scope, edges)))
}

repeated_courses_preload_jobs <- function(attempts, edges, campuses) {
  list(repeated_courses_job(attempts, edges, repeated_courses_default_scope(campuses)))
}

# active  reactive: TRUE while Repeated Courses is the open tab.
repeatedCoursesServer <- function(id, attempts, dims, edges, active) {
  moduleServer(id, function(input, output, session) {
    cedar_copy_url_observer(input, session, "rc_copy_url", spec_title = "Repeated Courses",
                            values_fn = function() list(term_type = input$rc_term_type, campus = input$rc_campus,
                                                        college = input$rc_college, dept = input$rc_dept))
    run <- cedar_run_trigger(input, session, "rc_button", spec_title = "Repeated Courses")
    shown <- cedar_shown_scope(input, session, run, active, c("rc_term_type", "rc_campus", "rc_college", "rc_dept"),
                               spec_title = "Repeated Courses")
    result <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$rc_term_type)
      job <- repeated_courses_job(attempts, edges, list(term_type = s$rc_term_type, campus = s$rc_campus,
                                                        college = s$rc_college, dept = s$rc_dept))
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "repeated_courses", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Repeated Courses:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })
    pass_order <- reactive({ req(input$pass_order %in% REPEAT_PASS_ORDERS); input$pass_order })
    rank <- reactive({ req(input$rank %in% REPEATED_COURSES_RANKS); input$rank })

    output$scope <- renderUI({ r <- result(); req(r); headcount_scope_bar(describe_repeated_courses_scope(r, dims)) })
    output$method_share <- renderUI({
      r <- result(); req(r); do.call(cedar_method_notes, repeated_courses_method_notes(r, "share"))
    })
    output$method_courses <- renderUI({
      r <- result(); req(r); do.call(cedar_method_notes, repeated_courses_method_notes(r, "courses"))
    })

    share <- reactive({ r <- result(); req(r); prepare_repeat_share_plot_data(r) })
    output$share_card <- renderUI({
      cedar_takeaway(rate_lines_takeaway(share(), "figure", reading = "of attempts were repeats", of = "attempts"),
                     absent = "No term here has a full year of earlier data.")
    })
    output$share_plot <- plotly::renderPlotly({
      req(nrow(share()) > 0L)
      plot_rate_lines(share(), "Repeats as a share of attempts")
    })

    # A chart where its courses have bars to draw, or what to say in its place.
    bars <- reactive({ r <- result(); req(r); prepare_repeat_course_bars(r, rank()) })
    passes <- reactive({ r <- result(); req(r); prepare_repeat_pass_plot_data(r, pass_order()) })
    output$courses_chart <- renderUI({
      if (nrow(bars()) == 0L) return(empty_state("No course here has a repeat in these terms."))
      plotly::plotlyOutput(session$ns("courses_plot"), height = "460px")
    })
    output$courses_plot <- plotly::renderPlotly({ req(nrow(bars()) > 0L); plot_repeat_course_bars(bars()) })
    output$pass_chart <- renderUI({
      if (nrow(passes()) == 0L) {
        return(empty_state(paste0("No course here has ", REPEAT_PASS_MIN_N, " repeats in these terms. ",
                                  "The table below gives a pass rate from ", result()$meta$min_kind_n, ".")))
      }
      plotly::plotlyOutput(session$ns("pass_plot"), height = paste0(repeat_pass_plot_height(nrow(passes())), "px"))
    })
    output$pass_plot <- plotly::renderPlotly({ req(nrow(passes()) > 0L); plot_repeat_pass(passes()) })
    output$course_table <- reactable::renderReactable({
      r <- result(); req(r)
      d <- repeat_course_table(r, rank())
      .dfw_rates_table(d[setdiff(names(d), "chance")], list(
        subject_course = reactable::colDef(name = "Course", minWidth = 120),
        campus = reactable::colDef(name = "Campus", minWidth = 80),
        n_attempts = cedar_count_coldef("Attempts"),
        n_repeat = cedar_count_coldef("Repeats"),
        repeat_share = cedar_percent_coldef("Share"),
        repeat_pass = cedar_percent_coldef("Repeats"),
        first_pass = cedar_percent_coldef("First attempts"),
        gap_pts = cedar_points_coldef("Gap", chance = d$chance, minWidth = 120)),
        searchable = TRUE,
        columnGroups = list(reactable::colGroup(name = "Passed", columns = c("repeat_pass", "first_pass", "gap_pts"))))
    })
    result
  })
}
