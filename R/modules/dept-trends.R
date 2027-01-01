# Shiny Module: Dept Trends
#
# Active department profile surface. The module owns Shiny UI/wiring only;
# tab computations are delegated to R/features/dept-trends.R helpers and lower
# branch/cone functions.

deptTrendsUI <- function(id, sections, dept_choices, current_term = NULL) {
  ns <- NS(id)

  campuses <- sort(unique(sections$campus[
    !is.na(sections$campus) & sections$campus != ""
  ]))
  default_campuses <- intersect(CEDAR_CAMPUS_DEFAULT, campuses)

  tagList(
    dept_selector_bar(
      title = "Dept Trends",
      subtitle = "How a department's students, enrollment, degrees, credit hours, Gen Ed and course outcomes have changed over time.",
      campus_input = selectizeInput(
        inputId = ns("campus"),
        label = "Campus",
        multiple = TRUE,
        choices = campuses,
        selected = default_campuses,
        options = list(placeholder = "All campuses")
      ),
      dept_input = selectizeInput(
        inputId = ns("dept"),
        label = "Department",
        multiple = FALSE,
        choices = c("Select a department..." = "", dept_choices),
        selected = ""
      ),
      actions = uiOutput(ns("actions"), inline = TRUE),
      scope_output = uiOutput(ns("program_info"))
    ),
    fluidRow(
      column(12,
        cedar_loading_overlay(ns("dept_report"), run_button = NULL,
          trigger_input = ns("dept"),
          hide_on_empty = TRUE,
          emoji = "\U0001f332",
          report_type = "dept_report",
          fresh_default = 45,
          cached_default = 5,
          loading_label = "Preparing department trends…",
          loading_detail = paste(
            "Loading Headcount, Course Demand, Credit Hours, Graduation (degrees and who leaves without one)",
            "and Demographics now so those tabs are ready when you open them."
          ),
          uiOutput(ns("profile"))
        )
      )
    )
  )
}

deptTrendsServer <- function(id, data_objects, dept_choices, current_term,
                             error_handler = NULL, scope_info_ui = NULL,
                             dfw_password = NULL, boards = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    sections <- data_objects[["cedar_sections"]]
    students <- data_objects[["cedar_registrations"]]
    programs <- data_objects[["cedar_programs"]]
    degrees  <- data_objects[["cedar_degrees"]]
    # Powers the credit-band x-axis on the graduate Gen Ed section; that section
    # hides itself when this is absent rather than substituting a credit source
    # that cannot answer the question. See R/features/gen-ed.R.
    student_terms <- data_objects[["cedar_student_terms"]]
    # The Graduation tab's far-along sections are the Graduation page's payload for
    # the department (graduation_payload_job(), graduation_dept_scope()), so it
    # reads the tables that page reads.
    graduation_tables <- list(student_terms = student_terms, programs = programs, degrees = degrees,
                              terms = data_objects[["cedar_terms"]], dims = data_objects[["cedar_dims"]],
                              edges = data_objects[["cedar_edges"]], attempts = data_objects[["cedar_attempts"]],
                              boards = boards)

    # Charts run to the newest enrolled term. Terms after the graded edge are
    # current registration, so every chart marks them and the scope bar names
    # them, with what that means behind its disclosure.
    in_progress <- cedar_in_progress_terms(data_objects[["cedar_edges"]])
    in_progress_labels <- as.character(term_code_to_axis_label(in_progress$term))
    scope_time_facts <- cedar_scope_time_facts(in_progress, data_objects[["cedar_edges"]])
    scope_time_meaning <- cedar_in_progress_meaning(in_progress)

    dept_data <- reactiveVal(NULL)
    enrl_data <- reactiveVal(NULL)
    deg_data  <- reactiveVal(NULL)
    ch_data   <- reactiveVal(NULL)
    demo_data <- reactiveVal(NULL)
    mcu_data  <- reactiveVal(NULL)   # Courses Taken; computed on open, never cached
    mcu_programs <- reactiveVal(NULL) # the unit's programs, for the tab's picker
    grad_data <- reactiveVal(NULL)    # Graduation's far-along sections; NULL after a failed build
    last_request <- reactiveVal(NULL)

    # The department and campus this page actually ran with, committed by
    # run_dept_trends() once it has decided to load. Every tab reads this
    # instead of input$dept / input$campus.
    #
    # Tabs legitimately differ in WHEN they compute: the four main tabs are
    # preloaded on the department change, Gen Ed is gated on activation because
    # it is the most expensive tab on the page. That is a cost decision and it
    # stays. What must not differ is WHAT they are scoped to. When each tab
    # re-read the live inputs, a tab that computed at a different moment could
    # read a different department, and sibling tables on one page would describe
    # two departments with nothing saying so.
    #
    # The concrete way that happens: the campus observer below repopulates the
    # department picker with updateSelectizeInput(), which momentarily reports
    # input$dept as "". A tab reading the live input during that window sees no
    # department. Reading the committed scope instead means a transient empty
    # input is simply not an event.
    active_scope <- reactiveVal(NULL)

    log_inventory <- function(data, context) {
      if (is.null(data)) return(invisible(NULL))

      table_names <- names(data$tables %||% list())
      plot_names <- names(data$plots %||% list())
      table_rows <- vapply(data$tables %||% list(), function(tbl) {
        if (is.data.frame(tbl)) nrow(tbl) else NA_integer_
      }, integer(1))

      write_log("DEBUG", "dept_profile_inventory", list(
        context = context,
        dept_code = data$dept_code %||% NULL,
        dept_name = data$dept_name %||% NULL,
        tables = table_names,
        plots = plot_names,
        table_rows = as.list(table_rows)
      ), session$token)
    }

    graduationSummaryServer("graduation", payload = grad_data, courses = data_objects[["cedar_courses"]],
                            course_codes = data_objects[["cedar_course_codes"]],
                            active = reactive(identical(input$tabs, "Graduation")))

    deptProfileGenEdServer("gen_ed",
      students = students,
      attempts = data_objects[["cedar_attempts"]],
      sections = sections,
      programs = programs,
      degrees = degrees,
      edges = data_objects[["cedar_edges"]],
      dims = data_objects[["cedar_dims"]],
      student_terms = student_terms,
      dept = reactive(active_scope()$dept),
      campus = reactive(active_scope()$campus),
      active = reactive(identical(input$tabs, "Gen Ed")),
      current_term = current_term,
      dfw_password = dfw_password
    )

    observeEvent(input$campus, {
      campus <- input$campus
      if (is.null(campus) || length(campus) == 0) {
        choices <- c("Select a department..." = "", dept_choices)
      } else {
        depts_at_campus <- sort(unique(sections$department[
          !is.na(sections$department) &
            sections$department != "" &
            sections$campus %in% campus
        ]))
        filtered <- dept_choices[dept_choices %in% depts_at_campus]
        choices <- c("Select a department..." = "", filtered)
      }

      current_dept <- isolate(input$dept)
      if (!is.null(current_dept) && nchar(current_dept) > 0 &&
          current_dept %in% unname(choices)) {
        updateSelectizeInput(session, "dept", choices = choices,
                             selected = current_dept)
      } else {
        updateSelectizeInput(session, "dept", choices = choices)
      }
    }, ignoreInit = TRUE)

    output$program_info <- renderUI({
      dept <- active_scope()$dept
      req(dept, dept != "")
      if (is.null(scope_info_ui)) return(NULL)
      scope_info_ui(dept, time_facts = scope_time_facts, time_meaning = scope_time_meaning)
    })

    tab_value <- function(tab) {
      switch(tab,
        `Course Demand` = enrl_data,
        Graduation = deg_data,
        `Credit Hours` = ch_data,
        Demographics = demo_data,
        NULL
      )
    }

    load_dept_trends_tab <- function(tab, base = dept_data(), force = FALSE,
                                     scoped_data_factory = NULL) {
      if (is.null(base)) return(invisible(NULL))
      tab_spec <- dept_trends_tab_spec(tab)
      value <- tab_value(tab)
      if (is.null(tab_spec) || is.null(value) || (!force && !is.null(value()))) {
        return(invisible(NULL))
      }

      # Both halves of the scope come from the same committed source. Taking
      # dept_code from the loaded base but campus from the live input could key
      # a cache entry to a campus the payload was never built for.
      scope_campus <- active_scope()$campus
      opt <- list(
        dept_code = base$dept_code,
        campus = if (length(scope_campus) > 0) scope_campus else NULL,
        current_term = base$current_term,
        prog = base$prog_focus
      )
      cached <- if (force) NULL else load_dept_tab_cache(
        base$dept_code, tab_spec$code, data_objects, opt
      )
      loaded_from_cache <- !is.null(cached)
      if (!is.null(cached)) {
        payload <- rehydrate_dept_tab_payload(
          cached, base, tab_spec$rebuild,
          required_plots = tab_spec$required_plots %||% character(0)
        )
        context <- paste0(tab_spec$code, "_cache_hit")
      } else {
        compute_objects <- data_objects
        compute_campus <- opt[["campus"]]
        if (isTRUE(tab_spec$campus_scoped) &&
            is.function(scoped_data_factory)) {
          compute_objects <- scoped_data_factory()
          compute_campus <- NULL
        }
        payload <- tab_spec$compute(base, compute_objects, compute_campus)
        cache_dept_tab(base$dept_code, tab_spec$code, payload, data_objects, opt)
        context <- paste0(tab_spec$code, "_fresh")
      }
      value(payload)
      log_inventory(payload, context)
      invisible(loaded_from_cache)
    }

    run_dept_trends <- function(force = FALSE) {
      dept <- input$dept
      campus <- input$campus
      req(dept, dept != "")
      request_key <- paste(
        dept,
        paste(sort(as.character(campus %||% character(0))), collapse = ","),
        sep = "|"
      )
      if (!force && identical(last_request(), request_key) && !is.null(dept_data())) {
        return(invisible(NULL))
      }
      last_request(request_key)
      active_scope(list(dept = dept, campus = campus))

      log_data_filter(session, "dept_report_dept", dept)
      log_report_generation(session, "dept_report", list(department = dept, campus = campus))
      dept_data(NULL)
      enrl_data(NULL)
      deg_data(NULL)
      ch_data(NULL)
      demo_data(NULL)
      mcu_data(NULL)
      mcu_programs(NULL)
      grad_data(NULL)

      signal_load_start(session, ns("dept_report"))
      timer <- start_report_timer("dept_report", list(department = dept))

      tryCatch({
        cedar_debug("[dept-trends.R] Checking dept trends cache for: ", dept)
        opt <- list(
          shiny = TRUE,
          dept_code = dept,
          current_term = current_term,
          campus = if (length(campus) > 0) campus else NULL
        )

        finish_base_load <- function(base, cache_context, cached) {
          # Built once per department for every session, behind this overlay,
          # so the Graduation tab opens with it. A failure is shown and leaves
          # the rest of the page standing.
          grad_data(graduation_summary_payload(graduation_tables, dept))
          dept_data(base)
          log_inventory(base, cache_context)

          # Enrollment and Credit Hours both use campus-scoped student/section
          # rows. Build that filtered source once on the first cold miss and
          # share it across the preload instead of scanning the full tables for
          # each tab. Cached tabs never invoke this factory.
          scoped_data <- NULL
          scoped_data_factory <- function() {
            if (is.null(scoped_data)) {
              scoped_data <<- filter_data_objects(data_objects, opt$campus)
            }
            scoped_data
          }
          tab_cached <- preload_dept_trends_tabs(function(tab) {
            load_dept_trends_tab(
              tab, base,
              force = force,
              scoped_data_factory = scoped_data_factory
            )
          })

          fully_cached <- isTRUE(cached) && all(tab_cached)
          duration_sec <- end_report_timer(timer, cached = fully_cached,
                                           result = base)
          signal_load_complete(
            session, ns("dept_report"), duration_sec, cached = fully_cached
          )
        }

        cached <- if (force) NULL else load_dept_headcount_cache(dept, data_objects, opt)
        if (!is.null(cached)) {
          message("[dept-trends.R] Headcount cache hit for: ", dept)
          base <- rehydrate_dept_report_base(cached, opt)
          finish_base_load(base, "headcount_cache_hit", cached = TRUE)
        } else {
          cedar_debug("[dept-trends.R] Computing headcount for: ", dept)
          base <- create_dept_report_base(data_objects, opt)
          cedar_debug("[dept-trends.R] Headcount ready for: ", dept)

          cache_dept_headcount(dept, base, data_objects, opt)
          finish_base_load(base, "headcount_fresh", cached = FALSE)
        }
      }, error = function(e) {
        tryCatch(end_report_timer(timer, success = FALSE, error = e),
                 error = function(te) NULL)
        signal_load_complete(session, ns("dept_report"), error = TRUE)
        if (!is.null(error_handler)) {
          error_handler(e, "dept_report")
        } else {
          showNotification(paste("Dept Trends error:", conditionMessage(e)),
                           type = "error", duration = 8)
        }
      })
    }

    observeEvent(input$dept, {
      run_dept_trends()
    }, ignoreInit = TRUE, ignoreNULL = TRUE)

    observeEvent(input$campus, {
      dept <- isolate(input$dept)
      req(dept, nzchar(dept))
      campus <- input$campus
      still_in_scope <- length(campus) == 0 || any(
        sections$department == dept & sections$campus %in% campus,
        na.rm = TRUE
      )
      if (still_in_scope) run_dept_trends()
    }, ignoreInit = TRUE)

    observeEvent(input$reload, {
      run_dept_trends(force = TRUE)
    }, ignoreInit = TRUE)

    observeEvent(input$tabs, {
      tryCatch(
        load_dept_trends_tab(input$tabs),
        error = function(e) {
          if (!is.null(error_handler)) {
            error_handler(e, paste0("dept_trends_", input$tabs))
          } else {
            showNotification(
              paste(input$tabs, "could not load:", conditionMessage(e)),
              type = "error", duration = 8
            )
          }
        }
      )
    }, ignoreInit = TRUE)

    # Courses Taken computes when its tab is opened, once per committed scope
    # (under two seconds over the full class list), so it is not preloaded or
    # cached; choosing one of the unit's programs computes it again.
    load_mcu <- function(program_code = NULL) {
      base <- dept_data()
      req(base)
      tryCatch({
        payload <- compute_dept_course_units_tab(base, data_objects, active_scope()$campus,
                                                 program_code = program_code, boards = boards)
        for (cmp in payload$meta$chart_campuses) local({
          campus_key <- cmp
          output[[paste0("mcu_college_share_", campus_key)]] <- renderPlotly({
            plot <- mcu_college_plots()[[campus_key]]
            shiny::validate(shiny::need(!is.null(plot), paste0("No ", campus_key, " term of the ticked types to draw.")))
            mark_plotly_terms(plot, in_progress_labels)
          })
          output[[paste0("mcu_outside_", campus_key)]] <- renderPlotly({
            plot <- mcu_course_plots()[[campus_key]]
            req(plot)
            mark_plotly_terms(plot, in_progress_labels)
          })
        })
        for (cmp in names(payload$plots$top_units)) local({
          campus_key <- cmp
          output[[paste0("mcu_top_units_", campus_key)]] <- renderPlotly({
            data <- mcu_data()
            req(data)
            data$plots$top_units[[campus_key]]
          })
        })
        mcu_data(payload)
      }, error = function(e) {
        if (!is.null(error_handler)) {
          error_handler(e, "dept_trends_courses_taken")
        } else {
          showNotification(paste("Courses Taken could not load:", conditionMessage(e)),
                           type = "error", duration = 8)
        }
      })
    }
    observeEvent(input$tabs, {
      req(identical(input$tabs, "Courses Taken"), is.null(mcu_data()))
      load_mcu()
      data <- mcu_data()
      if (!is.null(data)) mcu_programs(data$meta$programs)
    }, ignoreInit = TRUE)
    observeEvent(input$mcu_program, {
      req(!is.null(mcu_data()))
      chosen <- if (nzchar(input$mcu_program)) input$mcu_program else NULL
      if (!identical(chosen, mcu_data()$meta$program_code)) load_mcu(chosen)
    }, ignoreInit = TRUE)

    # The picker is drawn once per scope, from the programs of the first
    # load, so recomputing for a program does not redraw and reset it.
    output$mcu_controls <- renderUI({
      programs <- mcu_programs()
      if (is.null(programs) || nrow(programs) < 2L) return(NULL)
      choices <- c(stats::setNames("", "All programs"),
                   stats::setNames(programs$program_code,
                                   paste0(programs$program_label, " (", programs$program_code, ")")))
      selectInput(ns("mcu_program"), "Program", choices = choices, selected = "")
    })

    # The over-time charts draw the term types ticked on the tab. Summer is
    # unticked to begin with: few majors enrol then and they take a different
    # mix, so a summer point or bar reads as a change that is not one.
    mcu_term_types <- reactive({
      shiny::validate(shiny::need(length(input$mcu_term_type) > 0, "Tick at least one term type."))
      input$mcu_term_type
    })
    # One call for every campus, so a college keeps its colour from chart to chart.
    mcu_college_plots <- reactive({
      data <- mcu_data()
      req(data)
      plot_major_course_units_by_college(data$tables$by_college, term_types = mcu_term_types(),
                                         campuses = data$meta$chart_campuses)
    })
    # The outside courses are ranked over the terms drawn, so ticking a term
    # type re-ranks them; the grids and the table read the one ranking.
    mcu_course_history <- reactive({
      data <- mcu_data()
      req(data)
      prepare_major_course_units_course_history(data$tables$outside_courses, terms = data$tables$own_share$term,
                                                term_types = mcu_term_types(), n_top = data$meta$n_outside)
    })
    mcu_course_plots <- reactive({
      data <- mcu_data()
      req(data)
      plot_major_course_units_course_history(mcu_course_history(), campuses = data$meta$chart_campuses)
    })
    # One grid per campus with a course to draw, a row of the grid the same
    # height whether the campus lists two courses or fifteen.
    output$mcu_outside_charts <- renderUI({
      data <- mcu_data()
      req(data)
      plots <- mcu_course_plots()
      if (length(plots) == 0L) {
        return(empty_state(paste0("No outside course has ", data$meta$min_n,
                                  " or more of these majors in a term of the ticked types on a campus that is charted.")))
      }
      listed <- mcu_course_history()$courses
      lapply(names(plots), function(cmp) tagList(
        section_heading(cmp, level = "h6"),
        plotlyOutput(ns(paste0("mcu_outside_", cmp)),
                     height = paste0(major_course_grid_height(sum(listed$campus == cmp & listed$top)), "px"))
      ))
    })

    output$mcu_own_share_plot <- renderPlotly({
      data <- mcu_data()
      req(data)
      plot <- plot_major_course_units_own_share(data$tables$own_share, min_n = data$meta$min_n,
                                                term_types = mcu_term_types())
      shiny::validate(shiny::need(!is.null(plot), paste0("No term of the ticked types has ", data$meta$min_n,
                                                         " or more of these majors on a campus.")))
      mark_plotly_terms(plot, in_progress_labels)
    })

    output$mcu_body <- renderUI({
      data <- mcu_data()
      if (is.null(data)) return(empty_state("Loading where this department's majors take their courses\u2026"))
      meta <- data$meta
      n <- fmt_count
      note <- dept_course_units_note(data)
      if (nrow(data$tables$own_share) == 0L) return(empty_state(note))
      latest_label <- paste0(fmt_term(meta$latest_term), if (isTRUE(meta$latest_in_progress)) " (in progress)" else "")
      too_few <- paste0("No teaching campus has ", meta$min_n, " or more of these majors")
      # One heading per campus chart: the campus, and the majors and
      # registrations its bars are shares of.
      top_campuses <- data$tables$top_units %>%
        dplyr::distinct(campus, term_students, term_registrations)
      tagList(
        lapply(note, lead_text),
        info_panel(
          "Who is being counted",
          description = "Which students, which of their courses, and who teaches them.",
          cedar_method_notes(
            start = paste0("We take the students enrolled each term whose main major ",
                           if (is.null(meta$program_code)) paste0("belongs to ", meta$dept_name, ", including pre-majors")
                           else paste0("is ", meta$member_name, ", a program of ", meta$dept_name),
                           ". There are ", n(meta$n_members), " of them. Counting each once a term, that makes ", n(meta$n_member_student_terms), "."),
            count = c(
              "We count every course they were registered in or withdrew from late. Each student counts once for a course in a term on a campus. Waitlisted courses and early drops do not count.",
              "A course belongs to the department that teaches its subject. Each share is out of all of these majors' course registrations that term on that campus."),
            left_out = c(
              paste0(n(meta$n_unmapped), " registrations are in subjects that no one has assigned to a department yet. They are shown in a row of their own."),
              paste0("Small numbers are added together. A college or department that taught fewer than ", meta$min_n,
                     " of these majors in a term is grouped with the others like it. A campus with fewer than ", meta$min_n, " of them is in the tables and not in the charts.")),
            current = c(method_records_through(data_objects[["cedar_edges"]]),
                        if (isTRUE(meta$latest_in_progress)) "The latest term is still in progress, so its numbers will change."),
            statistics = "enrollment#majors-courses")
        ),
        dashboard_subsection(
          "Own-Unit Share Over Time",
          "The share of these majors' registrations that are in the department's own courses, one line per teaching campus.",
          method = cedar_method_notes(
            count = "For each term we take all the courses these majors were in, and work out the share taught by their own department.",
            left_out = paste0("A term with fewer than ", meta$min_n, " of these majors on a campus has no point."),
            caution = c(
              "Majors are also required to take other departments' courses, so a low share is not a sign of a problem.",
              "Summer is off when the page opens. Few majors take summer classes, and they take different ones. A shaded term is still in progress."),
            statistics = "enrollment#majors-courses"),
          if (length(meta$chart_campuses) == 0L) {
            empty_state(paste0(too_few, " in any term."))
          } else {
            plotlyOutput(ns("mcu_own_share_plot"), height = "340px")
          },
          cedar_data_panel(reactable::reactableOutput(ns("mcu_own_share_table")),
                           description = "Each term's registrations and own-unit share, by campus.")
        ),
        dashboard_subsection(
          paste0("Teaching Units, ", latest_label),
          "These majors' registrations in the latest term, grouped by the unit that taught the course, one chart per teaching campus.",
          method = cedar_method_notes(
            count = c(
              paste0("Each bar is a department, and shows how many of these majors' course registrations it taught. Their own department comes first, then the ", meta$n_top, " others that taught the most. The rest of each college's departments are together in one paler bar."),
              "Bars of one color are one college. Together they make up that college's part of the term in Teaching Colleges Over Time, below."),
            left_out = paste0("The table lists every department that taught at least ", meta$min_n, " of these majors. Smaller ones are added together by college."),
            statistics = "enrollment#majors-courses"),
          if (nrow(top_campuses) == 0L) empty_state(paste0(too_few, " in ", fmt_term(meta$latest_term), ".")),
          lapply(seq_len(nrow(top_campuses)), function(i) tagList(
            section_heading(paste0(top_campuses$campus[[i]], ": ", n(top_campuses$term_students[[i]]), " majors, ",
                                   n(top_campuses$term_registrations[[i]]), " registrations"), level = "h6"),
            # A bar keeps its thickness whether the campus has two or ten.
            plotlyOutput(ns(paste0("mcu_top_units_", top_campuses$campus[[i]])),
                         height = paste0(150L + 30L * sum(data$tables$top_units$campus == top_campuses$campus[[i]]), "px"))
          )),
          cedar_data_panel(reactable::reactableOutput(ns("mcu_units_table")), title = "Data behind the charts",
                           description = "Every unit that taught these majors in the latest term.")
        ),
        dashboard_subsection(
          "Teaching Colleges Over Time",
          "Each term's registrations by these majors, split by the college that taught the course, one chart per teaching campus.",
          method = cedar_method_notes(
            count = "Each bar is one term. We take all the courses these majors were in and divide them by the college that taught them, so each bar adds to 100%.",
            left_out = paste0("A college that taught fewer than ", meta$min_n, " of these majors in a term is in the grey part. A shaded term is still in progress."),
            statistics = "enrollment#majors-courses"),
          if (length(meta$chart_campuses) == 0L) empty_state(paste0(too_few, " in any term.")),
          lapply(meta$chart_campuses, function(cmp) tagList(
            section_heading(cmp, level = "h6"),
            plotlyOutput(ns(paste0("mcu_college_share_", cmp)), height = "340px")
          ))
        ),
        dashboard_subsection(
          "Top Outside Courses Over Time",
          "Other departments' courses these majors take most, term by term: the seats another schedule supplies, and where two curricula overlap.",
          method = cedar_method_notes(
            count = paste0("Each row is one of the ", meta$n_outside, " courses from other departments that these majors took most. The number in a cell is how many of them were in the course that term. A darker cell is a larger share of that term's majors."),
            left_out = paste0("A blank cell is a term with fewer than ", meta$min_n, " of them in the course. The table lists every course that had at least ", meta$min_n, " in any term."),
            statistics = "enrollment#majors-courses"),
          if (nrow(data$tables$outside_courses) == 0L) {
            empty_state(paste0("No outside course has ", meta$min_n, " or more of these majors in any term."))
          } else {
            tagList(
              uiOutput(ns("mcu_outside_charts")),
              cedar_data_panel(reactable::reactableOutput(ns("mcu_outside_table")), title = "Data behind the charts",
                               description = "Every outside course these majors took, term by term.")
            )
          }
        ),
        dashboard_subsection(
          "Every Course These Majors Take",
          "The full list, the department's own courses included: how many of these majors were in each course, term by term.",
          method = cedar_method_notes(
            count = c(
              "Share is the majors in the course out of all the majors on that campus, for the terms shown. If most majors take a course once in four years, its share in any one term is small.",
              "Level comes from the course number. Gen Ed is the area the course is listed under. A renumbered course is under the number it has now.",
              if (length(meta$plans) > 0L) paste0("Degree plan marks a course that a plan requires by name (", paste(meta$plans, collapse = ", "), "). It does not mark choices, electives or Gen Ed. A plan made from the catalog is a draft until a person has checked it.")
              else "We have no degree plan on file for these majors, so no course is marked as required."),
            left_out = paste0("A course is listed if at least ", meta$min_n, " of these majors were in it in some term. A blank cell is a term with fewer."),
            statistics = "enrollment#majors-courses"),
          if (nrow(data$tables$all_courses) == 0L) {
            empty_state(paste0("No course has ", meta$min_n, " or more of these majors in any term."))
          } else {
            tagList(
              fluidRow(
                column(4, radioButtons(ns("mcu_list_taught_by"), "Taught by",
                                       choices = c("Any department" = "all", "This department" = "own", "Other departments" = "outside"),
                                       selected = "all", inline = TRUE)),
                column(4, checkboxGroupInput(ns("mcu_list_level"), "Course level",
                                             choices = c("Lower" = "lower", "Upper" = "upper", "Graduate" = "grad"),
                                             selected = c("lower", "upper", "grad"), inline = TRUE)),
                column(4, radioButtons(ns("mcu_list_gen_ed"), "Gen Ed",
                                       choices = c("All courses" = "all", "Gen Ed only" = "gen_ed", "Not Gen Ed" = "not_gen_ed"),
                                       selected = "all", inline = TRUE))),
              reactable::reactableOutput(ns("mcu_all_courses_table"))
            )
          }
        )
      )
    })

    # The full course list, narrowed by its three controls.
    mcu_course_list <- reactive({
      data <- mcu_data()
      req(data, input$mcu_list_taught_by, input$mcu_list_gen_ed)
      rows <- filter_major_course_rows(data$tables$all_courses, taught_by = input$mcu_list_taught_by,
                                       level = input$mcu_list_level %||% character(0), gen_ed = input$mcu_list_gen_ed)
      prepare_major_course_units_course_history(rows, terms = data$tables$own_share$term, term_types = mcu_term_types(),
                                                keep = c("title", "is_own_unit", "course_level", "gen_ed_area", "in_plan"))
    })
    output$mcu_all_courses_table <- reactable::renderReactable({
      history <- mcu_course_list()
      data <- mcu_data()
      term_ids <- paste0("t_", history$terms)
      term_cols <- stats::setNames(lapply(history$terms, function(term) {
        cedar_count_coldef(paste0(term_code_to_axis_label(term),
                                  if (term %in% as.integer(in_progress$term)) " (in progress)" else ""),
                           minWidth = 70)
      }), term_ids)
      display <- history$table %>%
        dplyr::mutate(taught_by = dplyr::if_else(is_own_unit %in% TRUE, paste0(unit_label, " (this department)"), unit_label),
                      course_level = unname(c(lower = "Lower", upper = "Upper", grad = "Graduate")[course_level]))
      reactable::reactable(
        display[c("campus", "subject_course", "title", "taught_by", "course_level", "gen_ed_area", "in_plan",
                  "student_terms", "share_of_students", term_ids)],
        theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, highlight = TRUE,
        searchable = TRUE, defaultPageSize = 25, showPageSizeOptions = TRUE, pageSizeOptions = c(25, 50, 200),
        columns = c(
          list(
            campus = reactable::colDef(name = "Campus", maxWidth = 90),
            subject_course = reactable::colDef(name = "Course", minWidth = 110),
            title = reactable::colDef(name = "Title", minWidth = 200, na = "\u2014"),
            taught_by = reactable::colDef(name = "Taught by", minWidth = 200),
            course_level = reactable::colDef(name = "Level", maxWidth = 100, na = "\u2014"),
            gen_ed_area = reactable::colDef(name = "Gen Ed", minWidth = 150, na = "\u2014"),
            in_plan = reactable::colDef(name = "Degree plan", minWidth = 150, na = "\u2014"),
            student_terms = cedar_count_coldef("Majors, terms shown", minWidth = 110),
            share_of_students = cedar_percent_coldef("Share")
          ),
          term_cols
        )
      )
    })

    mcu_term_coldef <- reactable::colDef(name = "Term", cell = function(v) fmt_term(v), minWidth = 100)
    mcu_flag_coldef <- reactable::colDef(name = "In progress", cell = function(v) if (isTRUE(v)) "yes" else "", maxWidth = 100)

    output$mcu_units_table <- reactable::renderReactable({
      data <- mcu_data()
      req(data)
      display <- data$tables$latest_units %>%
        dplyr::transmute(campus, college_label, unit_label, dept_code, n_students, n_registrations, share_of_registrations)
      reactable::reactable(
        display, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, highlight = TRUE,
        searchable = TRUE, defaultPageSize = 15, showPageSizeOptions = TRUE, pageSizeOptions = c(15, 30, 100),
        columns = list(
          campus = reactable::colDef(name = "Campus", maxWidth = 90),
          college_label = reactable::colDef(name = "College", minWidth = 160),
          unit_label = reactable::colDef(name = "Teaching unit", minWidth = 200),
          dept_code = reactable::colDef(name = "Code", maxWidth = 90, na = "\u2014"),
          n_students = cedar_count_coldef("Students"),
          n_registrations = cedar_count_coldef("Registrations"),
          share_of_registrations = cedar_percent_coldef("Share")
        )
      )
    })

    output$mcu_outside_table <- reactable::renderReactable({
      history <- mcu_course_history()
      req(nrow(history$table) > 0L)
      term_ids <- paste0("t_", history$terms)
      term_cols <- stats::setNames(lapply(history$terms, function(term) {
        cedar_count_coldef(paste0(term_code_to_axis_label(term),
                                  if (term %in% as.integer(in_progress$term)) " (in progress)" else ""),
                           minWidth = 70)
      }), term_ids)
      reactable::reactable(
        history$table[c("campus", "subject_course", "unit_label", "student_terms", term_ids)],
        theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, highlight = TRUE,
        searchable = TRUE, defaultPageSize = 15, showPageSizeOptions = TRUE, pageSizeOptions = c(15, 30, 100),
        columns = c(
          list(
            campus = reactable::colDef(name = "Campus", maxWidth = 90),
            subject_course = reactable::colDef(name = "Course", minWidth = 110),
            unit_label = reactable::colDef(name = "Teaching unit", minWidth = 200),
            student_terms = cedar_count_coldef("Majors, terms shown", minWidth = 110)
          ),
          term_cols
        )
      )
    })

    output$mcu_own_share_table <- reactable::renderReactable({
      data <- mcu_data()
      req(data)
      display <- data$tables$own_share %>%
        dplyr::filter(get_term_type(term) %in% mcu_term_types()) %>%
        dplyr::transmute(term, campus, in_progress, students, registrations, own_registrations, own_share, n_units)
      reactable::reactable(
        display, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, highlight = TRUE,
        defaultPageSize = 10, showPageSizeOptions = TRUE, pageSizeOptions = c(10, 30, 100),
        defaultSorted = list(term = "desc"),
        columns = list(
          term = mcu_term_coldef,
          campus = reactable::colDef(name = "Campus", maxWidth = 90),
          in_progress = mcu_flag_coldef,
          students = cedar_count_coldef("Students"),
          registrations = cedar_count_coldef("Registrations"),
          own_registrations = cedar_count_coldef("In own courses"),
          own_share = cedar_percent_coldef("Own-unit share"),
          n_units = cedar_count_coldef("Teaching units")
        )
      )
    })

    output$actions <- renderUI({
      if (is.null(dept_data())) return(NULL)
      filter_actions(
        actionButton(ns("reload"), label = "Reload",
                     icon = icon("rotate"), class = "btn-sm btn-primary")
      )
    })

    output$profile <- renderUI({
      data <- dept_data()
      if (is.null(data)) {
        return(empty_state("Select a department to load its trends."))
      }

      clean_display_codes <- function(x) {
        x <- as.character(x)
        unique(x[!is.na(x) & nzchar(x)])
      }
      home_major_codes <- clean_display_codes(data$prog_codes)
      if (length(home_major_codes) == 0) {
        home_major_codes <- clean_display_codes(data$dept_code)
      }
      home_major_code_label <- paste(home_major_codes, collapse = ", ")

      selected_tab <- isolate(input$tabs) %||% "Headcount"

      tagList(
      tabsetPanel(
        id = ns("tabs"),
        selected = selected_tab,
        tabPanel("Headcount",
          subtab_header(
            "Headcount",
            "How many students hold this department's majors and minors each term?"
          ),
          fluidRow(
            column(12,
              dashboard_section(
                "Majors and Minors",
                "Students who hold one of the department's programs each term, a line a program, undergraduate and graduate apart.",
                method = cedar_method_notes(count = cedar_definition_plain("program-headcount"), statistics = "enrollment#majors", definition = "program-headcount"),
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Undergraduate Majors",
                      "Declared undergraduate majors and mapped pre-majors over time, one color per program.",
                      plotlyOutput(ns("hc_progs_under_long_majors_plot"))
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Undergraduate Minors",
                      "Students holding the department's undergraduate minors each term, one color per program.",
                      plotlyOutput(ns("hc_progs_under_long_minors_plot"))
                    )
                  )
                ),
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Graduate Majors",
                      "Graduate major headcount over time, one color per program.",
                      plotlyOutput(ns("hc_progs_grad_long_majors_plot"))
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Graduate Minors",
                      "Students holding the department's graduate minors each term, one color per program, where there are any.",
                      plotlyOutput(ns("hc_progs_grad_long_minors_plot"))
                    )
                  )
                )
              )
            )
          )
        ),
        tabPanel("Course Demand",
          subtab_header(
            "Course Demand",
            "Students and credit hours in the department's own sections, term by term, by course level ",
            "and course: how much teaching does it carry, how does that compare with its college, and ",
            "which courses drive the change?"
          ),
          fluidRow(
            column(12,
              dashboard_section(
                "Enrollment Over Time",
                "How many students the department teaches, how many sections it runs, and how section size has changed over the terms in the report.",
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Course Enrollment by Level",
                      "Total active enrollment in home-department sections each term.",
                      plotlyOutput(ns("enrl_term_enrollment_plot"), height = "320px")
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Active Sections by Level",
                      "Number of active home-department sections each term.",
                      plotlyOutput(ns("enrl_term_sections_plot"), height = "320px")
                    )
                  )
                ),
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Average Section Size",
                      "Students per active home-department section each term, by course level: growth told apart from scheduling changes.",
                      plotlyOutput(ns("enrl_term_avg_size_plot"), height = "320px")
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Section Size Distribution",
                      "The department's courses grouped by their average section size over the terms in the report.",
                      plotlyOutput(ns("highest_mean_histo_plot"), height = "320px")
                    )
                  )
                )
              ),
              dashboard_section(
                "College Context",
                "The department's credit hours and Gen Ed enrollment beside its college's, each term: is it growing faster or slower than its college? Each line starts at 100 in the first term, so the shape matters more than raw size.",
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "All Student Credit Hours",
                      "Department SCH trajectory compared with the college overall.",
                      plotlyOutput(ns("enrl_college_dept_dual_plot"), height = "320px")
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Upper-Division Student Credit Hours",
                      "Upper-division SCH trajectory compared with the college.",
                      plotlyOutput(ns("enrl_college_dept_upper_dual_plot"), height = "320px")
                    )
                  )
                ),
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Graduate Student Credit Hours",
                      "Graduate SCH trajectory compared with the college.",
                      plotlyOutput(ns("enrl_college_dept_grad_dual_plot"), height = "320px")
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Gen Ed Course Enrollment",
                      "Department Gen Ed enrollment trajectory compared with college Gen Ed enrollment.",
                      plotlyOutput(ns("enrl_gen_ed_college_context_plot"), height = "320px")
                    )
                  )
                )
              ),
              dashboard_section(
                "Course Portfolio",
                "Students in each of the department's courses, added up over the terms in the report: which courses carry its long-run enrollment?",
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Highest Total Enrollment",
                      "The courses with the most students, over the terms in the report.",
                      plotlyOutput(ns("highest_total_enrl_plot"), height = "340px")
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Highest Mean Section Size",
                      "Courses by their students per section, averaged over the terms each was offered.",
                      plotlyOutput(ns("highest_mean_enrl_plot"), height = "340px")
                    )
                  )
                )
              ),
              dashboard_section(
                "Course Trajectories",
                "Each course's students in its first two terms in the report against its latest two: which have grown or shrunk most?",
                method = cedar_method_notes(
                  count = "For each course we average its enrollment over its first two terms in the report and over its latest two, and subtract.",
                  left_out = c("A course needs at least four terms.", "Each title of a topics course is compared only with itself, so different topics under one number are not mixed."),
                  caution = "We do not test whether a change is larger than chance. A course's line over all the terms shows whether it is a steady change or one unusual year.",
                  statistics = "enrollment#growing-or-shrinking"),
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Largest Enrollment Increases",
                      "Courses that gained the most students, from their first two terms in the report to their latest two.",
                      reactable::reactableOutput(ns("enrl_largest_increase_table"))
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Largest Enrollment Decreases",
                      "Courses that lost the most students, from their first two terms in the report to their latest two.",
                      reactable::reactableOutput(ns("enrl_largest_decrease_table"))
                    )
                  )
                ),
                fluidRow(
                  column(12,
                    dashboard_subsection(
                      "Repeated Topics With History",
                      "Students in each recurring topics title, offering by offering, where a title has enough offerings to show a trend.",
                      reactable::reactableOutput(ns("enrl_repeated_topics_table"))
                    )
                  )
                )
              ),
              dashboard_section(
                "Students Served",
                "Students in the department's own sections in the term you picked, grouped by their major and their class standing, and the other programs its majors and minors hold.",
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Lower-Division Audience by Major",
                      "Students in the department's lower-division sections in the term you picked, grouped by their major.",
                      plotlyOutput(ns("enrl_lower_major_current"), height = "280px"),
                      cedar_data_panel(uiOutput(ns("enrl_lower_major_table")), description = "Each major's students and share.")
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Upper-Division Audience by Major",
                      "Students in the department's upper-division sections in the term you picked, grouped by their major.",
                      plotlyOutput(ns("enrl_upper_major_current"), height = "280px"),
                      cedar_data_panel(uiOutput(ns("enrl_upper_major_table")), description = "Each major's students and share.")
                    )
                  )
                ),
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Lower-Division Audience by Class Standing",
                      "Students in the department's lower-division sections in the term you picked, grouped by their class standing.",
                      plotlyOutput(ns("enrl_lower_class_current"), height = "280px"),
                      cedar_data_panel(uiOutput(ns("enrl_lower_class_table")), description = "Each class standing's students and share.")
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Upper-Division Audience by Class Standing",
                      "Students in the department's upper-division sections in the term you picked, grouped by their class standing.",
                      plotlyOutput(ns("enrl_upper_class_current"), height = "280px"),
                      cedar_data_panel(uiOutput(ns("enrl_upper_class_table")), description = "Each class standing's students and share.")
                    )
                  )
                ),
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Where Dept Majors Also Study",
                      "Other minors held by students majoring in this department in the selected term.",
                      plotlyOutput(ns("enrl_cross_dept_minors"), height = "320px")
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Who Minors Here",
                      "Majors held by students minoring in this department in the selected term.",
                      plotlyOutput(ns("enrl_majors_with_minor"), height = "320px")
                    )
                  )
                )
              ),
              dashboard_section(
                "Historical Signals for Review",
                "The department's courses over the terms in the report, by how often an offering had few students or a waitlist: what recurs, told apart from one unusual semester.",
                fluidRow(
                  column(6,
                    dashboard_subsection(
                      "Repeated Low Enrollment",
                      "Courses by the share of their offerings with few students.",
                      reactable::reactableOutput(ns("enrl_perennial_low_table"))
                    )
                  ),
                  column(6,
                    dashboard_subsection(
                      "Repeated Waitlist Pressure",
                      "Courses with waitlists in a high share of offerings.",
                      reactable::reactableOutput(ns("enrl_often_waitlisted_table"))
                    )
                  )
                )
              )
            )
          )
        ),
        tabPanel("Credit Hours",
          deptTrendsCreditHoursUI(ns, home_major_code_label)
        ),
        tabPanel("Courses Taken",
          deptTrendsCourseUnitsUI(ns)
        ),
        tabPanel("Gen Ed",
          deptProfileGenEdUI(ns("gen_ed"),
            sections = sections,
            current_term = current_term
          )
        ),
        tabPanel("Graduation",
          subtab_header(
            "Graduation",
            "How many degrees do this department's programs award, and of its majors far along with no degree, who finishes and who leaves?"
          ),
          fluidRow(
            column(12,
              # Full-width and stacked: side by side, each chart got half the
              # page, too cramped for several degree types and a growing run
              # of terms.
              dashboard_section(
                "Degree Completion",
                "Degrees awarded in the department's programs, over the terms in the report.",
                dashboard_subsection(
                  "By Major",
                  "Degree counts separated by major program, one small chart per major.",
                  uiOutput(ns("degree_by_major_plot_ui"))
                ),
                dashboard_subsection(
                  "By Program",
                  "Degree counts stacked by program for a compact comparison.",
                  plotlyOutput(ns("degree_summary_filtered_program_stacked_plot"))
                )
              ),
              # The department's majors far along with no degree: the three
              # groups, the courses they carry, who left, and each program's
              # required courses (R/modules/graduation-summary.R).
              graduationSummaryUI(ns("graduation"))
            )
          )
        ),
        tabPanel("Demographics",
          subtab_header(
            "Demographics",
            "Students entering the department's majors and pre-majors, each counted once in their first term, grouped by how they came: who enters, and how has that mix shifted?"
          ),
          fluidRow(
            column(12,
              dashboard_section(
                "New-Entrant Mix",
                "How the mix of new entrants has shifted over time for declared majors and pre-majors in this department. Each student is counted once at their first term in the program.",
                dashboard_subsection(
                  "Population Type Over Time",
                  "First-time freshman, transfer, continuing, and other entrant categories by first department term.",
                  plotOutput(ns("pt_plot"), height = "520px")
                )
              )
            )
          )
        )
      )
      )
    })

    plot_map <- list(
      hc_progs_under_long_majors_plot = "hc",
      hc_progs_under_long_minors_plot = "hc",
      hc_progs_grad_long_majors_plot = "hc",
      hc_progs_grad_long_minors_plot = "hc",
      enrl_term_enrollment_plot = "enrl",
      enrl_term_sections_plot = "enrl",
      enrl_term_avg_size_plot = "enrl",
      enrl_gen_ed_college_context_plot = "enrl",
      enrl_college_dept_dual_plot = "ch",
      enrl_college_dept_upper_dual_plot = "ch",
      enrl_college_dept_grad_dual_plot = "ch",
      enrl_credit_hours_by_level_plot = "enrl",
      enrl_cross_dept_minors = "enrl",
      enrl_majors_with_minor = "enrl",
      highest_total_enrl_plot = "enrl",
      highest_mean_enrl_plot = "enrl",
      highest_mean_histo_plot = "enrl",
      degree_summary_faceted_by_major_plot = "deg",
      degree_summary_filtered_program_stacked_plot = "deg",
      sch_census_final_plot = "ch",
      chd_by_year_facet_subj_plot = "ch",
      chd_by_year_subj_plot = "ch",
      chd_by_year_plot = "ch",
      sch_outside_pct_lower_plot = "ch",
      sch_outside_pct_upper_plot = "ch",
      sch_dept_pct_lower_plot = "ch",
      sch_dept_pct_upper_plot = "ch",
      sch_top_majors_lower_plot = "ch",
      sch_top_majors_upper_plot = "ch",
      college_dept_dual_plot = "ch",
      college_dept_lower_dual_plot = "ch",
      college_dept_upper_dual_plot = "ch",
      college_dept_grad_dual_plot = "ch"
    )

    lapply(names(plot_map), function(plot_name) {
      output[[plot_name]] <- renderPlotly({
        tab_data <- switch(plot_map[[plot_name]],
          hc = dept_data(),
          enrl = enrl_data(),
          deg = deg_data(),
          ch = ch_data()
        )
        if (is.null(tab_data)) return(NULL)
        plot <- tab_data$plots[[plot_name]]
        if (identical(plot_map[[plot_name]], "ch") && is.null(plot)) {
          shiny::validate(shiny::need(
            FALSE,
            "No credit-hour data are available for this department and campus scope."
          ))
        }
        mark_plotly_terms(plot, in_progress_labels)
      })
    })

    # The By Major chart grows a row of facets per three majors, so its height
    # follows the same layout the plot builder uses.
    output$degree_by_major_plot_ui <- renderUI({
      tab_data <- deg_data()
      req(!is.null(tab_data))
      majors <- tab_data$tables$degree_summary_filtered$major_code
      layout <- degree_major_facet_layout(dplyr::n_distinct(majors))
      plotlyOutput(
        ns("degree_summary_faceted_by_major_plot"),
        height = paste0(layout$height_px, "px")
      )
    })

    make_enrl_signal_table <- function(table_name, columns) {
      reactable::renderReactable({
        data <- enrl_data()
        if (is.null(data)) return(NULL)
        tbl <- data$tables[[table_name]]
        if (is.null(tbl) || !is.data.frame(tbl) || nrow(tbl) == 0) {
          return(reactable::reactable(
            tibble::tibble(Message = "No courses found for this signal."),
            theme = cedar_tbl_theme,
            pagination = FALSE,
            columns = list(Message = reactable::colDef(minWidth = 220))
          ))
        }

        display <- tbl %>%
          select(any_of(names(columns)))
        names(display) <- unname(columns[names(display)])

        column_defs <- list(
          Course = reactable::colDef(minWidth = 95),
          Title = reactable::colDef(minWidth = 160),
          Campus = reactable::colDef(minWidth = 78, maxWidth = 90),
          Level = reactable::colDef(minWidth = 80, maxWidth = 95),
          Terms = reactable::colDef(align = "right", maxWidth = 76),
          `% Low` = reactable::colDef(align = "right", maxWidth = 82),
          `% Waitlisted` = reactable::colDef(align = "right", maxWidth = 112),
          Sections = reactable::colDef(align = "right", maxWidth = 86),
          `Avg Enrl` = reactable::colDef(align = "right", maxWidth = 90),
          `Avg Wait` = reactable::colDef(align = "right", maxWidth = 90),
          `Max Wait` = reactable::colDef(align = "right", maxWidth = 90),
          Waiting = reactable::colDef(align = "right", maxWidth = 90),
          `Recent History` = reactable::colDef(minWidth = 150),
          Enrolled = reactable::colDef(align = "right", maxWidth = 90),
          `Hist Avg` = reactable::colDef(align = "right", maxWidth = 95),
          Diff = reactable::colDef(align = "right", maxWidth = 82),
          `Early Avg` = reactable::colDef(align = "right", maxWidth = 90),
          `Recent Avg` = reactable::colDef(align = "right", maxWidth = 100),
          Change = reactable::colDef(align = "right", maxWidth = 90),
          `% Change` = reactable::colDef(
            align = "right",
            maxWidth = 100,
            format = reactable::colFormat(suffix = "%")
          ),
          From = reactable::colDef(maxWidth = 90),
          To = reactable::colDef(maxWidth = 90),
          Topic = reactable::colDef(maxWidth = 70)
        )

        reactable::reactable(
          display,
          theme = cedar_tbl_theme,
          striped = TRUE,
          highlight = TRUE,
          defaultPageSize = 8,
          columns = column_defs[names(column_defs) %in% names(display)]
        )
      })
    }

    output$enrl_largest_increase_table <- make_enrl_signal_table(
      "largest_enrl_increase",
      c(
        subject_course = "Course",
        course_title = "Title",
        campus = "Campus",
        topics_flag = "Topic",
        n_terms = "Terms",
        baseline_avg_enrl = "Early Avg",
        recent_avg_enrl = "Recent Avg",
        change_abs = "Change",
        change_pct = "% Change",
        enrl_history = "Recent History"
      )
    )

    output$enrl_largest_decrease_table <- make_enrl_signal_table(
      "largest_enrl_decrease",
      c(
        subject_course = "Course",
        course_title = "Title",
        campus = "Campus",
        topics_flag = "Topic",
        n_terms = "Terms",
        baseline_avg_enrl = "Early Avg",
        recent_avg_enrl = "Recent Avg",
        change_abs = "Change",
        change_pct = "% Change",
        enrl_history = "Recent History"
      )
    )

    output$enrl_repeated_topics_table <- make_enrl_signal_table(
      "repeated_topics_history",
      c(
        subject_course = "Course",
        course_title = "Title",
        campus = "Campus",
        n_terms = "Terms",
        avg_enrl = "Avg Enrl",
        baseline_avg_enrl = "Early Avg",
        recent_avg_enrl = "Recent Avg",
        change_abs = "Change",
        change_pct = "% Change",
        first_term_label = "From",
        last_term_label = "To",
        enrl_history = "Recent History"
      )
    )

    output$enrl_perennial_low_table <- make_enrl_signal_table(
      "perennial_low",
      c(
        subject_course = "Course",
        course_title = "Title",
        campus = "Campus",
        level = "Level",
        n_terms = "Terms",
        pct_low = "% Low",
        avg_enrl = "Avg Enrl",
        enrl_history = "Recent History"
      )
    )

    output$enrl_often_waitlisted_table <- make_enrl_signal_table(
      "often_waitlisted",
      c(
        subject_course = "Course",
        course_title = "Title",
        campus = "Campus",
        n_terms = "Terms",
        pct_waitlisted = "% Waitlisted",
        avg_waiting = "Avg Wait",
        max_waiting = "Max Wait",
        enrl_history = "Recent History"
      )
    )

    for (.donut_key in c(
      "lower_major_current", "upper_major_current",
      "lower_class_current", "upper_class_current"
    )) {
      local({
        key <- .donut_key
        output[[paste0("enrl_", key)]] <- renderPlotly({
          data <- enrl_data()
          if (is.null(data)) return(NULL)
          p <- data$plots$student_donuts[[key]]
          if (!is.null(p)) p else NULL
        })
      })
    }

    render_enrl_composition_table <- function(df) {
      if (is.null(df) || nrow(df) == 0) {
        return(p("No data available.", class = "text-hint"))
      }

      header <- tags$tr(
        tags$th(style = "padding: 2px 6px 4px 0; font-weight: 600; color: var(--text-secondary); font-size: 0.8em;", ""),
        tags$th(style = "padding: 2px 4px 4px; font-weight: 600; color: var(--text-secondary); font-size: 0.8em; text-align: right;", "Count"),
        tags$th(style = "padding: 2px 0 4px 6px; font-weight: 600; color: var(--text-secondary); font-size: 0.8em; text-align: right;", "Share")
      )

      rows <- lapply(seq_len(nrow(df)), function(i) {
        r <- df[i, ]
        color <- if (!is.na(r$color) && nzchar(r$color)) r$color else "#aaaaaa"
        cur_str <- if (!is.na(r$n) && r$n > 0) as.character(round(r$n)) else "-"
        share_str <- if (!is.na(r$pct)) paste0(r$pct, "%") else "-"

        tags$tr(
          tags$td(
            style = "padding: 2px 6px 2px 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 180px;",
            tags$span(style = paste0("display:inline-block; width:9px; height:9px; border-radius:2px; background:", color, "; margin-right:5px; vertical-align:middle;")),
            tags$span(r$label, style = "font-size: 0.85em; vertical-align: middle;")
          ),
          tags$td(style = "padding: 2px 4px; text-align: right; font-size: 0.85em; white-space: nowrap;", cur_str),
          tags$td(style = "padding: 2px 0 2px 6px; text-align: right; font-size: 0.85em; white-space: nowrap; color: var(--text-secondary);", share_str)
        )
      })

      tags$table(
        class = "table table-sm",
        style = "font-size: 0.82em; margin-bottom: 0; table-layout: fixed; width: 100%;",
        tags$thead(header),
        tags$tbody(rows)
      )
    }

    for (.lvl in c("lower", "upper")) {
      local({
        lvl <- .lvl

        output[[paste0("enrl_", lvl, "_major_table")]] <- renderUI({
          data <- enrl_data()
          if (is.null(data)) return(NULL)
          df <- data$plots$student_donuts[[paste0(lvl, "_major_table_df")]]
          render_enrl_composition_table(df)
        })

        output[[paste0("enrl_", lvl, "_class_table")]] <- renderUI({
          data <- enrl_data()
          if (is.null(data)) return(NULL)
          df <- data$plots$student_donuts[[paste0(lvl, "_class_table_df")]]
          render_enrl_composition_table(df)
        })
      })
    }

    outside_major_full_breakdown <- reactive({
      data <- ch_data()
      if (is.null(data) || is.null(data$tables)) return(NULL)

      add_level <- function(tbl, level_label) {
        if (is.null(tbl) || !is.data.frame(tbl) || nrow(tbl) == 0) return(NULL)
        tbl %>%
          dplyr::mutate(level = level_label, .before = 1)
      }

      out <- dplyr::bind_rows(
        add_level(data$tables$sch_outside_full_lower, "Lower Division"),
        add_level(data$tables$sch_outside_full_upper, "Upper Division")
      )

      if (nrow(out) == 0) NULL else out
    })

    output$sch_outside_full_table <- reactable::renderReactable({
      tbl <- outside_major_full_breakdown()
      if (is.null(tbl)) {
        return(reactable::reactable(
          tibble::tibble(Message = "No outside-major credit-hour rows found."),
          theme = cedar_tbl_theme,
          pagination = FALSE,
          columns = list(Message = reactable::colDef(minWidth = 260))
        ))
      }
      display <- tbl %>%
        dplyr::rename(
          Level = level,
          `Outside Major` = major_name,
          `Total SCH` = total_hours
        ) %>%
        dplyr::mutate(`Total SCH` = round(`Total SCH`, 0))

      reactable::reactable(
        display,
        theme = cedar_tbl_theme,
        striped = TRUE,
        highlight = TRUE,
        compact = TRUE,
        searchable = TRUE,
        defaultPageSize = 20,
        showPageSizeOptions = TRUE,
        pageSizeOptions = c(10, 20, 50, 100),
        columns = list(
          Level = reactable::colDef(maxWidth = 125),
          `Outside Major` = reactable::colDef(minWidth = 220),
          `Total SCH` = reactable::colDef(
            align = "right",
            format = reactable::colFormat(separators = TRUE, digits = 0)
          )
        )
      )
    })

    output$sch_trends_lower <- renderUI({
      data <- ch_data()
      if (is.null(data)) return(NULL)
      .dept_trends_sch_trend_cards(
        data$tables$sch_major_trends_lower,
        "Lower Division"
      )
    })

    output$sch_trends_upper <- renderUI({
      data <- ch_data()
      if (is.null(data)) return(NULL)
      .dept_trends_sch_trend_cards(
        data$tables$sch_major_trends_upper,
        "Upper Division"
      )
    })

    for (output_name in c(
      "enrl_largest_increase_table", "enrl_largest_decrease_table",
      "enrl_repeated_topics_table", "enrl_perennial_low_table",
      "enrl_often_waitlisted_table", "sch_outside_full_table",
      "enrl_lower_major_current", "enrl_upper_major_current",
      "enrl_lower_class_current", "enrl_upper_class_current",
      "enrl_lower_major_table", "enrl_upper_major_table",
      "enrl_lower_class_table", "enrl_upper_class_table",
      "sch_trends_lower", "sch_trends_upper"
    )) {
      outputOptions(output, output_name, suspendWhenHidden = FALSE)
    }

    make_ch_download <- function(table_name, suffix) {
      downloadHandler(
        filename = function() {
          base <- dept_data()
          dept_code <- if (!is.null(base$dept_code)) base$dept_code else "dept"
          dept_code <- gsub("[^A-Za-z0-9_-]+", "-", dept_code)
          paste0("cedar-", tolower(dept_code), "-credit-hours-", suffix, ".csv")
        },
        content = function(file) {
          data <- ch_data()
          tbl <- data$tables[[table_name]]
          if (is.null(tbl) || !is.data.frame(tbl)) {
            tbl <- data.frame(message = "No credit-hours data available")
          }
          utils::write.csv(tbl, file, row.names = FALSE)
        }
      )
    }

    output$download_ch_period <- make_ch_download(
      "chd_by_period_table", "by-term-subject"
    )
    output$download_ch_outside <- downloadHandler(
      filename = function() {
        base <- dept_data()
        dept_code <- if (!is.null(base$dept_code)) base$dept_code else "dept"
        dept_code <- gsub("[^A-Za-z0-9_-]+", "-", dept_code)
        paste0("cedar-", tolower(dept_code), "-credit-hours-outside-majors.csv")
      },
      content = function(file) {
        tbl <- outside_major_full_breakdown()
        if (is.null(tbl) || !is.data.frame(tbl)) {
          tbl <- data.frame(message = "No outside-major credit-hours data available")
        }
        utils::write.csv(tbl, file, row.names = FALSE)
      }
    )

    output$pt_plot <- renderPlot({
      req(!is.null(demo_data()))
      demo_data()$plots$population_trend
    })
  })
}

deptTrendsCreditHoursUI <- function(ns, home_major_code_label) {
  tagList(
    # The one fact that changes how every number here reads (the course's
    # department, not the student's) stays in the sentence; the census rule,
    # statuses and exclusions are in the collapsed panel (ISSUES E18).
    subtab_header(
      "Credit Hours",
      "Credit hours taught in this department's courses each term, whoever takes them.",
      method = cedar_method_notes(count = cedar_definition_plain("credit-hours"), statistics = "enrollment#credit-hours", definition = "credit-hours")
    ),
    fluidRow(
      column(12,
        dashboard_section(
        "Credit Hour Production",
        "Credit hours at census in the department's courses each term, by subject code and course level, against its college: how much does it teach?",
        dashboard_subsection(
          "At Census and End of Term",
          "Credit hours at census (solid) and still registered at the end of term (dashed); the gap is students who withdrew after census.",
          method = cedar_method_notes(
            count = "Census is the 15th day of class. Every other chart on this tab counts credit hours then. The end-of-term line leaves out students who withdrew after it.",
            caution = "In a term still in progress, both lines are the number so far.",
            statistics = "enrollment#credit-hours"),
          plotlyOutput(ns("sch_census_final_plot"))
        ),
        dashboard_subsection(
          "By Level and Subject Code",
          "SCH at census in this department's courses each term, broken down by course level and subject code prefix.",
          div(class = "download-row",
            downloadButton(
              ns("download_ch_period"),
              "Download SCH by term/subject",
              class = "btn btn-outline-secondary btn-sm"
            )
          ),
          plotlyOutput(ns("chd_by_year_facet_subj_plot"))
        ),
        dashboard_subsection(
          "By Subject Code",
          "Credit hours at census in the department's courses each term, grouped by subject code, every level together.",
          plotlyOutput(ns("chd_by_year_subj_plot"))
        ),
        dashboard_subsection(
          "College Comparison",
          "Indexed SCH growth for this department compared with its college.",
          plotlyOutput(ns("college_dept_dual_plot"))
        )
      ),
      dashboard_section(
        "Students Served",
        "How much of the department's teaching goes to its own majors, and how much to everyone else.",
        method = cedar_method_notes(
          count = tagList(tags$p(
            "Home majors are students whose major is one of this department's programs (", tags$code(home_major_code_label),
            "). Outside majors are everyone else, including students in other programs, pre-majors and students with no major.")),
          statistics = "enrollment#credit-hours"),
        fluidRow(
          column(6,
            dashboard_subsection(
              "Outside Majors: Lower Division",
              "The share of lower-division credit hours taken by students majoring elsewhere, over the terms in the report.",
              plotlyOutput(ns("sch_outside_pct_lower_plot"))
            )
          ),
          column(6,
            dashboard_subsection(
              "Outside Majors: Upper Division",
              "The share of upper-division credit hours taken by students majoring elsewhere, over the terms in the report.",
              plotlyOutput(ns("sch_outside_pct_upper_plot"))
            )
          )
        ),
        fluidRow(
          column(6,
            dashboard_subsection(
              "Home vs Non-Major SCH: Lower Division",
              "Lower-division SCH generated by department majors compared with everyone else.",
              plotlyOutput(ns("sch_dept_pct_lower_plot"))
            )
          ),
          column(6,
            dashboard_subsection(
              "Home vs Non-Major SCH: Upper Division",
              "Upper-division SCH generated by department majors compared with everyone else.",
              plotlyOutput(ns("sch_dept_pct_upper_plot"))
            )
          )
        )
      ),
      dashboard_section(
        "Outside-Major Detail",
        "Which outside-major groups account for SCH in this department, how their contribution has changed, and the full ranked breakdown behind the summaries.",
        fluidRow(
          column(6,
            dashboard_subsection(
              "Lower-Division SCH Over Time",
              "Credit hours in the department's lower-division courses each term, grouped by the student's major: the top outside majors and an Other stack.",
              plotlyOutput(ns("sch_top_majors_lower_plot"))
            )
          ),
          column(6,
            dashboard_subsection(
              "Upper-Division SCH Over Time",
              "Credit hours in the department's upper-division courses each term, grouped by the student's major: the top outside majors and an Other stack.",
              plotlyOutput(ns("sch_top_majors_upper_plot"))
            )
          )
        ),
        fluidRow(
          column(6,
            dashboard_subsection(
              "Lower-Division Trend Cards",
              "The top outside majors in the department's lower-division courses, ranked by how many credit hours they gained or lost.",
              uiOutput(ns("sch_trends_lower"))
            )
          ),
          column(6,
            dashboard_subsection(
              "Upper-Division Trend Cards",
              "The top outside majors in the department's upper-division courses, ranked by how many credit hours they gained or lost.",
              uiOutput(ns("sch_trends_upper"))
            )
          )
        ),
        cedar_data_panel(
          title = "Data behind the charts",
          description = "Every outside-major group, ranked by SCH across the date range.",
          div(class = "download-row",
            downloadButton(
              ns("download_ch_outside"),
              "Download outside-major CSV",
              class = "btn btn-outline-secondary btn-sm"
            )
          ),
          reactable::reactableOutput(ns("sch_outside_full_table"))
        )
      )
    )
  )
  )
}


# Courses Taken: the body renders once the tab's payload is computed on open.
deptTrendsCourseUnitsUI <- function(ns) {
  tagList(
    subtab_header(
      "Courses Taken",
      "Which departments teach the courses this department's majors take, and how much of their schedule stays at home. ",
      "Its mirror is Students Served on the Credit Hours tab: whose majors fill this department's seats."
    ),
    uiOutput(ns("mcu_controls")),
    checkboxGroupInput(ns("mcu_term_type"), "Term types in the charts over time",
                       choices = c("Fall" = "fall", "Spring" = "spring", "Summer" = "summer"),
                       selected = c("fall", "spring"), inline = TRUE),
    uiOutput(ns("mcu_body"))
  )
}

# Programs' SCH trends for one division (growing, declining, new), a finding
# card each holding its table. `trends` is compute_major_sch_trends()'s list
# ($growing, $declining, $emerging), or NULL when the history is too short.
# The change columns are coloured by direction: the card's title says which
# list it is, the colour where a program's change runs against it.
.dept_trends_sch_trend_cards <- function(trends, label) {
  if (is.null(trends)) {
    return(p(class = "dd-trend-empty", paste0(label, ": insufficient term history to compute trends.")))
  }

  fmt_pct <- function(x) {
    if (is.na(x)) return("\u2014")
    paste0(if (x >= 0) "+" else "", round(x, 1), "%")
  }
  fmt_sch <- function(x) if (is.na(x)) "\u2014" else round(x)

  pct_class <- function(x, invert = FALSE) {
    if (is.na(x)) return("num text-muted")
    positive <- (!invert && x > 0) || (invert && x < 0)
    paste("num fw-semibold", if (positive) "text-success" else "text-critical")
  }

  make_rows <- function(df, show_pct = TRUE) {
    if (is.null(df) || nrow(df) == 0) return(p(class = "dd-trend-empty", "None"))
    rows <- lapply(seq_len(nrow(df)), function(i) {
      r <- df[i, ]
      cells <- list(
        tags$td(r$major_name),
        tags$td(class = "num", paste0(fmt_sch(r$avg_sch), " avg"))
      )
      if (show_pct) {
        cells <- c(cells, list(
          tags$td(class = pct_class(r$pct_1yr), fmt_pct(r$pct_1yr)),
          tags$td(class = pct_class(r$pct_2yr), fmt_pct(r$pct_2yr)),
          tags$td(class = pct_class(r$pct_4yr), fmt_pct(r$pct_4yr))
        ))
      }
      do.call(tags$tr, cells)
    })
    header_cells <- list(tags$th("Program"), tags$th(class = "num", "Avg SCH"))
    if (show_pct) {
      header_cells <- c(header_cells, list(
        tags$th(class = "num", "1yr %"),
        tags$th(class = "num", "2yr %"),
        tags$th(class = "num", "4yr %")
      ))
    }
    tags$table(class = "dd-trend-table", do.call(tags$tr, header_cells), tagList(rows))
  }

  tagList(
    div(class = "dd-trend-label", label),
    cedar_finding_card("Growing", make_rows(trends$growing), tone = "success"),
    cedar_finding_card("Declining", make_rows(trends$declining), tone = "critical"),
    cedar_finding_card("New Programs", make_rows(trends$emerging, show_pct = FALSE), tone = "warning")
  )
}
