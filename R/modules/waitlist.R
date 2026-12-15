# Shiny Module: Waitlists Tab
#
# Course waitlist inspection — by count, major, and student classification.
# Also handles cross-tab navigation from regstats via the wl_navigate input.
#
# Exported functions:
#   waitlistUI(id, sections, default_term, dept_choices)
#   waitlistServer(id, students, parent_session, sections, course_terms,
#                  student_terms, courses)
#
# Cross-tab note: the regstats tab triggers navigation here via
# Shiny.setInputValue('waitlist-wl_navigate', ...) — the namespace prefix is
# required because wl_navigate lives inside this module.

# A Course cell's drill into this tab for one course and term, and the row's
# former_codes text (NA when the course has carried one code, or the table
# does not carry the column).
wl_drill_js <- function(course, term) {
  term <- if (is.null(term) || length(term) == 0 || is.na(term)) "" else as.character(term)
  sprintf("cedarWaitlistDrill('%s','%s')", htmltools::htmlEscape(course), htmltools::htmlEscape(term))
}
wl_former_codes_at <- function(df, i) {
  if ("former_codes" %in% names(df)) df$former_codes[[i]] else NA_character_
}

prepare_waitlist_course_overview_table <- function(data) {
  if (is.null(data) || nrow(data) == 0) return(data)

  if (!"count" %in% names(data) && "waiting" %in% names(data)) {
    data$count <- data$waiting
  }
  if (!"census_enrl" %in% names(data) && "enrolled" %in% names(data)) {
    data$census_enrl <- data$enrolled
  }
  if (!"census_enrl_mean" %in% names(data) && "hist_avg_enrl" %in% names(data)) {
    data$census_enrl_mean <- data$hist_avg_enrl
  }

  if (all(c("trend_hist", "trend_terms") %in% names(data))) {
    data$enrl_trend <- vapply(seq_len(nrow(data)),
      function(i) trend_cell_html(data$trend_hist[[i]], data$trend_terms[[i]],
                                  data$term[i], pct = FALSE),
      character(1))
    data <- dplyr::select(data, -dplyr::any_of(c("trend_hist", "trend_terms")))
  } else if (!"enrl_trend" %in% names(data) && "enrl_history" %in% names(data)) {
    data$enrl_trend <- data$enrl_history
  }

  data
}

make_waitlist_course_overview_reactable <- function(data,
                                                    empty_msg = "No waitlisted courses found.",
                                                    link_courses = FALSE,
                                                    drill_term = NULL,
                                                    include_supply = TRUE,
                                                    include_hist_terms = TRUE,
                                                    include_scope = TRUE,
                                                    searchable = TRUE,
                                                    defaultPageSize = 15,
                                                    showPageSizeOptions = TRUE,
                                                    pageSizeOptions = c(15, 30, 50)) {
  data <- prepare_waitlist_course_overview_table(data)

  if (is.null(data) || nrow(data) == 0) {
    return(reactable::reactable(
      tibble::tibble(Message = empty_msg),
      columns = list(Message = reactable::colDef(minWidth = 280)),
      pagination = FALSE,
      theme = cedar_tbl_theme
    ))
  }

  base_cols <- c(
    "campus", "college", "term", "term_type", "part_term",
    "subject_course", "former_codes", "course_title", "count", "census_enrl",
    "census_enrl_mean", "enrl_trend"
  )
  if (include_hist_terms) base_cols <- c(base_cols, "n_hist_terms")
  if (include_supply) base_cols <- c(base_cols, "n_sections", "avg_size", "sections_needed")
  # A page already scoped to one department and term (the Dept Dashboard)
  # drops the columns that would repeat its filters on every row.
  if (!include_scope) base_cols <- setdiff(base_cols, c("college", "term"))
  data <- data %>%
    dplyr::arrange(dplyr::desc(.data$count)) %>%
    dplyr::select(dplyr::any_of(base_cols))

  # The cone keys every table on course_id and names the codes a course used
  # to carry in former_codes; the shared cell shows them beneath the code.
  course_cell <- if (isTRUE(link_courses)) {
    function(v, i) {
      term_value <- if ("term" %in% names(data)) data$term[i] else drill_term
      if (is.null(term_value) || length(term_value) == 0 || is.na(term_value)) term_value <- ""
      course_code_cell(v, wl_former_codes_at(data, i), onclick = wl_drill_js(v, term_value))
    }
  } else {
    function(v, i) course_code_cell(v, wl_former_codes_at(data, i))
  }

  columns <- list(
    campus           = reactable::colDef(name = "Campus", minWidth = 74, maxWidth = 86, align = "center"),
    college          = reactable::colDef(name = "College", maxWidth = 72, align = "center"),
    term             = reactable::colDef(name = "Term", maxWidth = 64, align = "center"),
    term_type        = reactable::colDef(show = FALSE),
    part_term        = cedar_pot_coldef(),
    subject_course   = reactable::colDef(name = "Course", minWidth = 88, cell = course_cell),
    former_codes     = reactable::colDef(show = FALSE),
    course_title     = reactable::colDef(name = "Title", minWidth = 150),
    count            = reactable::colDef(name = "Waitlisted", minWidth = 92, maxWidth = 108, align = "right"),
    census_enrl      = reactable::colDef(name = "Enrolled", maxWidth = 80, align = "right"),
    census_enrl_mean = reactable::colDef(name = "Hist Avg", maxWidth = 68, align = "right"),
    enrl_trend       = reactable::colDef(name = "Enrollment Trend", minWidth = 190,
      maxWidth = 240, align = "left", html = TRUE, sortable = FALSE,
      style = list(whiteSpace = "nowrap")),
    n_hist_terms     = reactable::colDef(name = "Hist Terms", maxWidth = 66, align = "right"),
    n_sections       = reactable::colDef(name = "Sections", maxWidth = 80, align = "right"),
    avg_size         = reactable::colDef(name = "Avg Size", maxWidth = 66, align = "right"),
    sections_needed  = reactable::colDef(name = "Sects Needed", maxWidth = 80, align = "right")
  )

  reactable::reactable(
    data,
    theme               = cedar_tbl_theme,
    striped             = TRUE,
    highlight           = TRUE,
    compact             = TRUE,
    searchable          = searchable,
    defaultPageSize     = defaultPageSize,
    showPageSizeOptions = showPageSizeOptions,
    pageSizeOptions     = pageSizeOptions,
    defaultSorted       = list(count = "desc"),
    columns             = columns[intersect(names(columns), names(data))]
  )
}

waitlistUI <- function(id, sections, default_term, dept_choices) {
  ns <- NS(id)
  tagList(
    filter_bar(
      "Waitlists",
      paste(
        "Students waiting for enrollment in full courses, by count, major, and",
        "classification. Waitlist status is a live registration state, so it is",
        "only meaningfully populated for the current term \u2014 past terms retain",
        "only the few students still waitlisted when the term closed. A nearly",
        "empty result for an earlier term means the data was not retained, not",
        "that there was no demand."
      ),
      # Standard responsive filter row (matches Cancellations / Regstats): plain
      # Bootstrap columns summing to 12 so the bar wraps/stacks on small screens
      # instead of clipping. Do NOT reintroduce per-column fixed widths here.
      fluidRow(class = "explore-filter-row",
        cedar_section_scope_inputs(
          ns, "wl", sections, dept_choices, default_term,
          fields = c("campus", "college", "term", "pt", "dept", "level"),
          widths = c(campus = 1), level_selected = NULL),
        column(2,
          course_picker_input(ns("wl_course"), "Course", multiple = TRUE)
        ),
        column(2,
          filter_actions(
            cedar_requires(actionButton(ns("wl_button"), label = "Inspect Waitlists",
                                        icon = icon("list-ol"), class = "btn-primary"),
                           c(ns("wl_course"), ns("wl_term")), "Choose a course or a term first", any = TRUE),
            cedar_link_menu(ns("wl_copy_url"))
          )
        )
      ),
      # Light-green scope band hosting the minimum-waitlist control. This is a
      # display throttle, not a query input: broad, unfiltered runs ship tens of
      # thousands of rows to the browser and lag for several seconds, so this
      # slider trims rows below the threshold in ALL THREE result tables before
      # reactable draws them. Default 5 keeps the first paint of a broad view
      # fast; drag to 1 to see every row. Filtering runs client-side against the
      # already-computed data (see wl_apply_min), so it never re-runs the inspection.
      filter_scope_stripe(
        div(class = "wl-scope-slider",
          tags$span(class = "wl-scope-label", "Minimum waitlisted"),
          sliderInput(ns("wl_min"), label = NULL, min = 1, max = 50,
                      value = 5, step = 1, ticks = FALSE, width = "240px"),
          tags$span(class = "wl-scope-suffix", "hides smaller rows in all three tables"),
          # The earlier numbers counted in the courses the last run was for.
          uiOutput(ns("wl_earlier_numbers"), inline = TRUE)
        )
      )
    ),

    cedar_definition_panel("waitlist"),
    cedar_loading_overlay(id, NS(id, "wl_button"), emoji = "\U000023f3",
      report_type = "waitlist", fresh_default = 6,
      uiOutput(ns("wl_output"))
    )
  )
}

waitlistServer <- function(id, students, parent_session, sections = NULL,
                           course_terms = NULL, student_terms = NULL, courses = NULL) {
  # The course box names each course by its title, from the course dimension.
  if (is.null(courses)) stop("waitlistServer(): courses (cedar_courses) is required for the course box.")
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    wl_has_run <- reactiveVal(FALSE)
    # The courses the last run was for (none when it was for a whole term): the
    # course box lists a course once, under its current number, so the scope
    # strip names the earlier numbers counted with it.
    wl_run_courses <- reactiveVal(NULL)
    output$wl_earlier_numbers <- renderUI({
      tables <- Filter(Negate(is.null), list(students, sections))
      do.call(course_earlier_numbers_chip, c(list(wl_run_courses()), tables))
    })

    # Minimum-waitlist display filter, driven by the sliderInput in the filter
    # scope strip (see waitlistUI). NULL-guarded to the slider's own default (5)
    # as a belt-and-suspenders fallback. Shiny's slider input debounces (250ms)
    # client-side, so dragging won't thrash the three reactable re-renders.
    WL_MIN_DEFAULT <- 5L
    wl_min <- reactive({
      m <- input$wl_min
      if (is.null(m) || is.na(m)) WL_MIN_DEFAULT else as.integer(m)
    })

    # Drop rows whose Waitlisted count is below the threshold before handing data
    # to reactable. This re-filters the already-computed result reactively, so
    # moving the slider never re-runs inspect_waitlist — only the number of rows
    # shipped to the browser shrinks, which is the source of the multi-second lag
    # on broad, unfiltered views.
    wl_apply_min <- function(df, m) {
      if (m <= 1 || is.null(df) || !"count" %in% names(df)) df
      else filter(df, count >= m)
    }

    output$wl_output <- renderUI({
      if (!wl_has_run()) {
        return(empty_state("Select a course or term, then click Inspect Waitlists."))
      }
      tagList(
        section_heading("Course Overview"),
        reactable::reactableOutput(ns("wl_count")),
        tags$hr(class = "mt-4 mb-2"),
        fluidRow(
          column(6,
            section_heading("By Program"),
            tags$p(class = "cedar-body", "Which programs have students waiting."),
            reactable::reactableOutput(ns("wl_majors"))
          ),
          column(6,
            section_heading("By Classification"),
            tags$p(class = "cedar-body", "Academic level of students on the waitlist."),
            reactable::reactableOutput(ns("wl_classifications"))
          )
        )
      )
    })

    run_wl_inspection <- function(course, term, linked_scope = NULL) {
      course <- if (length(course) == 0 || identical(course, "")) NULL else course
      term   <- if (length(term)   == 0) NULL else term

      if (is.null(course) && is.null(term)) {
        showNotification("Please select a course or term before inspecting waitlists.",
                         type = "warning", duration = 5)
        # Dismiss the overlay the button click optimistically showed.
        signal_load_complete(session, id, error = TRUE)
        return()
      }

      wl_has_run(TRUE)

      # A cross-tab drill can supply the exact reporting-group scope represented
      # by its source row. Use those values immediately rather than waiting for
      # updateSelectizeInput() to complete its asynchronous browser round trip.
      scope_value <- function(name, fallback) {
        if (!is.null(linked_scope) && name %in% names(linked_scope)) {
          value <- linked_scope[[name]]
          if (length(value) == 0 || all(is.na(value)) || identical(value, "")) NULL else value
        } else {
          fallback
        }
      }

      opt <- list(
        course         = course,
        course_title   = scope_value("course_title", NULL),
        term           = term,
        course_campus  = scope_value("campus",  if (length(input$wl_campus)  > 0) input$wl_campus  else NULL),
        course_college = scope_value("college", if (length(input$wl_college) > 0) input$wl_college else NULL),
        dept_code      = scope_value("dept", if (length(input$wl_dept) > 0) input$wl_dept else NULL),
        level          = scope_value("level", if (length(input$wl_level) > 0) input$wl_level else NULL),
        pt             = scope_value("pt", if (length(input$wl_pt) > 0) input$wl_pt else NULL),
        uel            = TRUE
      )

      # Time the run and drive the loading overlay (start_report_timer /
      # end_report_timer also feed the shared report-timing log).
      timer <- start_report_timer("waitlist", list(course = course, term = term))
      waitlist_data <- tryCatch(
        inspect_waitlist(students, opt, sections, course_terms = course_terms,
                         student_terms = student_terms),
        error = function(e) {
          message("[waitlist] Error: ", conditionMessage(e))
          showNotification(paste("Waitlist error:", conditionMessage(e)),
                           type = "error", duration = 10)
          tryCatch(end_report_timer(timer, success = FALSE, error = e),
                   error = function(te) NULL)
          signal_load_complete(session, id, error = TRUE)
          NULL
        }
      )
      if (is.null(waitlist_data)) return()
      wl_run_courses(course_ids_of(course, students, caller = "Waitlists"))

      duration_sec <- end_report_timer(timer, result = waitlist_data)
      signal_load_complete(session, id, duration_sec = duration_sec)

      term_str <- paste(term, collapse = ",")

      wl_reactable <- function(data, columns) {
        reactable::reactable(
          data,
          theme               = cedar_tbl_theme,
          striped             = TRUE,
          highlight           = TRUE,
          compact             = TRUE,
          searchable          = TRUE,
          defaultPageSize     = 15,
          showPageSizeOptions = TRUE,
          pageSizeOptions     = c(15, 30, 50),
          defaultSorted       = list(count = "desc"),
          # Guard against colDefs for columns a given table doesn't carry (e.g. the
          # enrollment-context columns are only present on the count table, and only
          # when an enrollment source was available).
          columns             = columns[intersect(names(columns), names(data))]
        )
      }

      output$wl_count <- reactable::renderReactable({
        data <- wl_apply_min(waitlist_data[["count"]], wl_min()) %>% arrange(desc(count))

        make_waitlist_course_overview_reactable(
          data,
          link_courses = TRUE,
          drill_term = term_str,
          include_supply = TRUE,
          include_hist_terms = TRUE,
          defaultPageSize = 15,
          showPageSizeOptions = TRUE,
          pageSizeOptions = c(15, 30, 50)
        )
      })

      output$wl_majors <- reactable::renderReactable({
        data <- wl_apply_min(waitlist_data[["majors"]], wl_min()) %>% arrange(desc(count))
        wl_reactable(data, list(
          campus         = reactable::colDef(name = "Campus",     maxWidth = 65),
          term           = reactable::colDef(name = "Term",       maxWidth = 80),
          subject_course = reactable::colDef(name = "Course",     minWidth = 90,
            cell = function(v, i) {
              course_code_cell(v, wl_former_codes_at(data, i), onclick = wl_drill_js(v, data$term[i]))
            }),
          former_codes   = reactable::colDef(show = FALSE),
          course_title   = reactable::colDef(name = "Title",      minWidth = 140),
          major_code     = reactable::colDef(name = "Program",    minWidth = 120),
          count          = reactable::colDef(name = "Waitlisted", maxWidth = 100, align = "right")
        ))
      })

      output$wl_classifications <- reactable::renderReactable({
        data <- wl_apply_min(waitlist_data[["classifications"]], wl_min()) %>% arrange(desc(count))
        wl_reactable(data, list(
          campus                = reactable::colDef(name = "Campus",         maxWidth = 65),
          term                  = reactable::colDef(name = "Term",           maxWidth = 80),
          subject_course        = reactable::colDef(name = "Course",         minWidth = 90,
            cell = function(v, i) {
              course_code_cell(v, wl_former_codes_at(data, i), onclick = wl_drill_js(v, data$term[i]))
            }),
          former_codes   = reactable::colDef(show = FALSE),
          course_title          = reactable::colDef(name = "Title",          minWidth = 140),
          student_classification = reactable::colDef(name = "Classification", minWidth = 130),
          count                 = reactable::colDef(name = "Waitlisted",     maxWidth = 100, align = "right")
        ))
      })
    }

    # The module owns the server-side course choices; shared link infrastructure
    # supplies only the initial linked selection from the parsed session state.
    cedar_linked_server_selectize(
      session = session,
      root_session = parent_session,
      input_id = "wl_course",
      choices = course_picker_choices(students, courses),
      spec_title = "Waitlists",
      key = "course",
      # A link copied before the box listed current numbers only may name an
      # earlier one: it picks the course that number became.
      resolve = function(codes) course_ids_of(codes, students, caller = "Waitlists link")
    )

    wl_run <- cedar_run_trigger(input, session, "wl_button", "Waitlists")
    observeEvent(wl_run(), {
      log_report_generation(session, "waitlist", list(
        campus  = input$wl_campus,
        college = input$wl_college,
        dept    = input$wl_dept,
        level   = input$wl_level,
        pt      = input$wl_pt,
        course  = input$wl_course,
        term    = input$wl_term
      ))
      run_wl_inspection(input$wl_course, input$wl_term)

      # Record this view's filters on the CURRENT history entry (replaceState, not
      # push — clicking Inspect updates the view, it doesn't add a step). A later
      # course drill-down pushes a new entry on top, so Back rebuilds this list.
      # Only annotate once there's something to restore.
      if (length(input$wl_course) > 0 || length(input$wl_term) > 0) {
        session$sendCustomMessage("cedar_set_url", list(
          queryStr = cedar_share_query("waitlists", list(
            campus  = input$wl_campus, college = input$wl_college,
            dept    = input$wl_dept,   level   = input$wl_level,
            term    = input$wl_term,   pt      = input$wl_pt,
            course  = input$wl_course
          )),
          push = FALSE
        ))
      }
    }, ignoreInit = TRUE)

    # Copy a shareable URL for the current waitlist view. Standard copy/restore
    # round-trip — slug + button + restore types come from CEDAR_SHARE_SPECS.
    cedar_copy_url_observer(input, session, "wl_copy_url", spec_title = "Waitlists",
      values_fn = function() list(
        campus  = input$wl_campus,
        college = input$wl_college,
        dept    = input$wl_dept,
        level   = input$wl_level,
        term    = input$wl_term,
        pt      = input$wl_pt,
        course  = input$wl_course
      ))

    # Navigate from regstats (or any other tab) to the Waitlists tab and run inspection.
    # Regstats also supplies the row's campus, college, and part-of-term scope.
    observeEvent(input$wl_navigate, {
      nav    <- input$wl_navigate
      course <- nav$course %||% ""
      term   <- nav$term   %||% ""
      linked_scope <- list(
        course_title = nav$course_title,
        campus  = nav$campus,
        college = nav$college,
        pt      = nav$pt,
        dept    = nav$dept,
        level   = nav$level
      )
      linked_scope <- linked_scope[!vapply(linked_scope, is.null, logical(1))]
      message("[wl_navigate] course='", course, "' term='", term,
              "' campus='", paste(linked_scope$campus %||% "", collapse = ","),
              "' college='", paste(linked_scope$college %||% "", collapse = ","),
              "' pt='", paste(linked_scope$pt %||% "", collapse = ","), "'")

      updateNavbarPage(parent_session, "main_navbar", selected = "Waitlists")

      if (nzchar(course))
        parent_session$sendCustomMessage("selectize_set_value",
                                         list(id = session$ns("wl_course"), value = course))
      else
        # Restoring the full list (e.g. Back off a course drill-down): clear the box.
        updateSelectizeInput(session, "wl_course", selected = character(0))
      if (nzchar(term))
        updateSelectizeInput(session, "wl_term", selected = term)
      if ("campus" %in% names(linked_scope))
        updateSelectizeInput(session, "wl_campus", selected = linked_scope$campus)
      if ("college" %in% names(linked_scope))
        updateSelectizeInput(session, "wl_college", selected = linked_scope$college)
      if ("pt" %in% names(linked_scope))
        updateSelectInput(session, "wl_pt", selected = linked_scope$pt)
      if ("dept" %in% names(linked_scope))
        updateSelectizeInput(session, "wl_dept", selected = linked_scope$dept)
      if ("level" %in% names(linked_scope))
        updateSelectInput(session, "wl_level", selected = linked_scope$level)

      tryCatch(
        run_wl_inspection(
          if (nzchar(course)) course else NULL,
          if (nzchar(term))   term   else NULL,
          linked_scope = linked_scope
        ),
        error = function(e) showNotification(
          paste("Waitlist error:", conditionMessage(e)), type = "error", duration = 10
        )
      )
    })
  })
}
