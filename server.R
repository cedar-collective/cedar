server <- function(input, output, session) {

  # Register immediately so performance rows can distinguish single-session
  # runs from periods when this R worker has several connected browsers.
  performance_register_session(session$token)

  # ============================================================================
  # Server Logic for Cedar Analytics Application
  # ============================================================================
  #
  # DEPENDENCIES (loaded via global.R):
  #   - data_objects[["cedar_sections"]]  - Course sections (DESRs)
  #   - data_objects[["cedar_registrations"]]  - Student enrollments (class lists)
  #   - data_objects[["cedar_student_terms"]] - One row per student-term: enrolled, returned
  #   - data_objects[["cedar_programs"]]  - Student programs (academic studies)
  #   - data_objects[["cedar_degrees"]]   - Degree completions
  #
  # DATA MODEL: CEDAR (lowercase column names, no backticks)
  #   - All data uses CEDAR naming conventions (e.g., campus, department, term)
  #   - No legacy column names (e.g., CAMP, DEPT, TERM)
  #
  # ============================================================================

  # Convenience variables for server logic (all from data_objects loaded in global.R)
  cedar_sections  <- data_objects[["cedar_sections"]]
  cedar_registrations  <- data_objects[["cedar_registrations"]]
  cedar_programs  <- data_objects[["cedar_programs"]]
  cedar_degrees   <- data_objects[["cedar_degrees"]]
  # One row per student-term (ADR-001 step 2): the one definition of enrolled
  # and returned, read by Roadblocks and Course Dynamics retention.
  cedar_student_terms <- data_objects[["cedar_student_terms"]]

  # Initialize session logging within reactive context. Client data arrives
  # reactively, so guard this observer to one session_start row per Shiny token.
  session_start_logged <- FALSE
  observe({
    if (session_start_logged) return()

    # Access reactive values for session start logging
    user_agent <- session$clientData$user_agent
    url_hostname <- session$clientData$url_hostname
    url_protocol <- session$clientData$url_protocol
    url_port <- session$clientData$url_port
    url_pathname <- session$clientData$url_pathname
    if (is.null(user_agent) && is.null(url_hostname) && is.null(url_pathname)) return()
    
    # Log session start with reactive data
    session_id <- session$token
    details <- list(
      url = url_hostname,
      protocol = url_protocol, 
      port = url_port,
      pathname = url_pathname
    )
    
    write_log("INFO", "session_start", details, session_id, user_agent)
    session_start_logged <<- TRUE
  }) # end observe for session start logging
  

  # Log session end when session ends
  session$onSessionEnded(function() {
    session_id <- session$token
    write_log("INFO", "session_end", NULL, session_id, NULL)
    performance_unregister_session(session_id)
  }) # end onSessionEnded

  # Log main tab changes
  observeEvent(input$main_navbar, {
    if (cedar_logging_enabled && !is.null(input$main_navbar)) {
      log_tab_change(session, input$main_navbar)
    }
  }, ignoreInit = TRUE)

  # Loading overlays request current timing estimates when a report starts.
  # Reading them here, instead of embedding them only when ui.R is sourced,
  # makes an Admin timing reset visible immediately to every active session on
  # its next report run.
  observeEvent(input$cedar_timing_estimate_request, {
    req <- input$cedar_timing_estimate_request
    if (is.null(req$prefix) || is.null(req$report_type) ||
        !nzchar(req$prefix) || !nzchar(req$report_type)) return()

    scalar_default <- function(x) {
      if (is.null(x) || length(x) != 1L) return(NULL)
      value <- suppressWarnings(as.numeric(x))
      if (!is.finite(value)) NULL else value
    }

    estimates <- report_time_estimates(
      req$report_type,
      fresh_default = scalar_default(req$fresh_default),
      cached_default = scalar_default(req$cached_default)
    )
    session$sendCustomMessage(
      paste0(req$prefix, "_timing_estimates"),
      estimates
    )
  }, ignoreInit = TRUE)

  # Browser telemetry complements the R calculation timer with the time until
  # the output has been delivered and painted. It records aggregate report type
  # and size/timing data only — no filter values or query contents.
  observeEvent(input$cedar_client_render_timing, {
    tryCatch(
      log_client_render_timing(
        input$cedar_client_render_timing,
        session_id = session$token,
        connected_sessions = cedar_connected_session_count()
      ),
      error = function(e) message("[server.R] Could not record client timing: ", e$message)
    )
  }, ignoreInit = TRUE)

  # One controller owns initial URL parsing, field restoration, and autorun for
  # every registered tab. The browser starts it only after link handlers exist.
  cedar_link_server(input, session)


  # Helper function for consistent error logging and notifications
  handle_error <- function(e, context = "general", notification_id = NULL) {
    # Build a full error message including any parent (root cause) errors
    # dplyr 1.1+ wraps errors: e$message = context ("In argument: `x == y`"),
    # e$parent$message = actual cause. Show both so the notification is useful.
    parts <- character(0)
    if (!is.null(e$message) && nzchar(e$message))        parts <- c(parts, e$message)
    if (!is.null(e$parent$message) && nzchar(e$parent$message)) parts <- c(parts, e$parent$message)
    error_msg <- if (length(parts) > 0) {
      paste(parts, collapse = " — ")
    } else {
      as.character(e)
    }
    
    # Log the error with full details
    error_details <- list(
      error_message = error_msg,
      error_call = if(!is.null(e$call)) as.character(e$call) else "unknown",
      error_trace = if(!is.null(e$trace)) as.character(e$trace) else NULL,
      context = context,
      timestamp = Sys.time()
    )
    
    # Write to log file
    write_log("ERROR", context, error_details, session$token, session$clientData$user_agent)
    
    # Also log to console for immediate visibility during development
    message("[ERROR] ", context, ": ", error_msg)
    if(!is.null(e$call)) {
      message("[ERROR] Call: ", paste(as.character(e$call), collapse = " "))
    }
    
    # Remove any existing notification if specified
    if (!is.null(notification_id)) {
      removeNotification(notification_id)
    }
    
    # Show user-friendly notification
    showNotification(
      paste("Error in", context, ":", error_msg), 
      type = "error", 
      duration = 8
    )
  } # end handle_error function




  # ── Changelog modal — set to FALSE to suppress without removing code ─────────
  CHANGELOG_MODAL_ENABLED <- FALSE

  if (CHANGELOG_MODAL_ENABLED) {
    # Show changelog modal when user visits with a new version.
    # Compares last seen version (from localStorage) with current latest version.
    observeEvent(input$cedar_last_seen_version, {
      req(input$cedar_last_seen_version)

      last_seen <- input$cedar_last_seen_version
      cedar_debug("[server.R] User's last seen version: ", last_seen)

      version_info <- get_cedar_version_info()
      if (identical(version_info$version, "unknown")) {
        cedar_debug("[server.R] No changelog entries found, skipping modal")
        return()
      }

      current_version <- version_info$version
      cedar_debug("[server.R] Current CEDAR version: ", current_version)

      if (last_seen != current_version) {
        cedar_debug("[server.R] New version detected, showing changelog modal")

        changelog_html <- format_changelog_html(max_entries = 2)

        showModal(cedar_info_modal(
          title = "Latest CEDAR Updates",
          HTML(paste0(
            "<style>",
            ".changelog-title { margin-top: 0; margin-bottom: 0rem; }",
            ".changelog-entry { margin-bottom: 0; }",
            ".changelog-date { font-size: 1.5rem; color: var(--text-muted); margin-bottom: 5px; }",
            "</style>",
            changelog_html,
            "<hr>",
            "<p>Please make suggestions or report problems: fwgibbs@unm.edu</p>"
          )),
          close_label = "Got it"
        ))

        session$sendCustomMessage('cedar_mark_changelog_version', list(version = current_version))
        cedar_debug("[server.R] Modal shown and sent version ", current_version, " to client")
      } else {
        cedar_debug("[server.R] User has already seen version ", current_version, ", skipping modal")
      }
    }) # end observeEvent for changelog modal
  } # end if (CHANGELOG_MODAL_ENABLED)


  # configure selectize inputs
  cedar_linked_server_selectize(
    session = session,
    root_session = session,
    input_id = "enrl_course",
    choices = course_picker_choices(cedar_sections, data_objects[["cedar_courses"]]),
    spec_title = "Enrollment",
    key = "course",
    # A link copied before the box listed current numbers only may name an
    # earlier one: it picks the course that number became.
    resolve = function(codes) course_ids_of(codes, cedar_sections, caller = "Enrollment link")
  )
  updateSelectizeInput(session, 'enrl_inst', choices = sort(unique(cedar_sections$instructor_name)), server = TRUE)
  cedar_linked_server_selectize(
    session = session,
    root_session = session,
    input_id = "cr_course",
    choices = course_picker_choices(cedar_sections, data_objects[["cedar_courses"]]),
    spec_title = "Course Dynamics",
    key = "course",
    resolve = function(codes) course_ids_of(codes, cedar_sections, caller = "Course Dynamics link")
  )



  # ===========================================================================
  # Headcount tab (Shiny module)
  # ===========================================================================
  headcountServer("headcount", cedar_programs, data_objects[["cedar_dims"]],
                  in_progress_terms = cedar_in_progress_terms(data_objects[["cedar_edges"]])$term,
                  error_handler = handle_error)

  projection_tab_opened <- reactiveVal(FALSE)
  observeEvent(input$main_navbar, {
    if (identical(input$main_navbar, "Projections")) projection_tab_opened(TRUE)
  })
  # One bundle per published season. The server owns the path and the file I/O;
  # the module chooses which target term to show.
  projection_bundle_dir <- file.path(cedar_base_dir, "output", "projections")
  enrollment_projection_bundles <- reactive({
    req(projection_tab_opened())
    tryCatch(
      find_enrollment_projection_bundles(projection_bundle_dir),
      error = function(e) {
        message(
          "[server.R] Enrollment projection bundles unavailable: ",
          conditionMessage(e)
        )
        NULL
      }
    )
  })
  enrollmentProjectionsServer(
    "enrollment_projections",
    bundles = enrollment_projection_bundles,
    load_bundle = function(target_term) {
      load_enrollment_projection_bundle(projection_bundle_dir, target_term)
    }
  )

#    ENROLLMENT    #
#####################
enrl_run_request <- cedar_run_trigger(input, session, "enrl_button", "Enrollment")

# Gate the shared run signal, not only the browser button: deep-link autoruns
# bypass DOM button state and must be prevented from launching an unscoped scan.
# This is deliberately a plain reactive rather than a second eventReactive.
# A linked run can arrive before a hidden output first subscribes; the current
# non-NULL signal must still be readable when that output wakes up.
enrl_run <- reactive({
  request <- enrl_run_request()
  if (is.null(request)) return(NULL)
  scope_ready <- enrollment_scope_is_ready(
    college = isolate(input$enrl_college),
    dept_codes = isolate(input$enrl_dept),
    campus = isolate(input$enrl_campus),
    term = isolate(input$enrl_term),
    part_term = isolate(input$enrl_pt),
    subject = isolate(input$enrl_subj),
    course = isolate(input$enrl_course),
    instructor = isolate(input$enrl_inst),
    delivery_method = isolate(input$enrl_im),
    gen_ed = isolate(input$enrl_gen_ed),
    level = isolate(input$enrl_level)
  )
  if (!scope_ready) {
    showNotification(
      "Choose at least one Enrollment filter other than Level before gathering enrollments.",
      type = "warning", duration = 7
    )
    signal_load_complete(session, "enrl", error = TRUE)
    return(NULL)
  }
  request
})

enrl_data <- eventReactive(enrl_run(), {
  # Log enrollment button click
  log_report_generation(session, "enrollment", list(
    dept = input$enrl_dept,
    campus = input$enrl_campus,
    college = input$enrl_college,
    term = input$enrl_term,
    level = input$enrl_level,
    agg_by = input$enrl_agg_by
  ))

  timer <- start_report_timer("enrollment", list(
    dept = input$enrl_dept,
    term = input$enrl_term
  ))
  
  opt <- list()
  opt[["status"]] <- "A"
  opt[["uel"]] <- input$enrl_uel
  opt[["group_cols"]] <- enforce_course_campus_grouping(input$enrl_agg_by)
  opt[["course_campus"]] <- input$enrl_campus
  opt[["course_college"]] <- input$enrl_college
  opt[["dept_code"]] <- input$enrl_dept
  opt[["subj"]] <- input$enrl_subj
  opt[["inst"]] <- input$enrl_inst
  opt[["pt"]] <- input$enrl_pt
  opt[["im"]] <- input$enrl_im
  opt[["term"]] <- input$enrl_term
  opt[["level"]] <- resolve_enrollment_levels(input$enrl_level)
  opt[["gen_ed"]] <- input$enrl_gen_ed
  opt[["course"]] <- input$enrl_course
  opt[["facet_field"]] <- input$enrl_facet_field
  opt[["crosslist"]] <- "all"  # fetch all sections; crosslist tab in UI filters post-query

  # Ensure facet column survives aggregation by adding it to group_cols.
  # summarize_courses() drops columns not in group_cols, so if the user
  # facets by "level" but doesn't include it in "Group by", the column
  # vanishes and faceting silently fails.
  facet <- input$enrl_facet_field
  if (!is.null(facet) && nchar(facet) > 0 && !(facet %in% opt[["group_cols"]])) {
    opt[["group_cols"]] <- enforce_course_campus_grouping(c(opt[["group_cols"]], facet))
  }

# Census Min/Max: applied per crosslist view by summarize_enrollment_view().
  opt[["enrl_min"]] <- input$enrl_min
  opt[["enrl_max"]] <- input$enrl_max

  cedar_debug("[server.R] getting enrollment data with options: ", toString(opt))

  # Section rows through the shared query: each crosslist view filters these
  # first and groups second, so crosslist classification is never lost.
  raw_opt <- opt
  raw_opt[c("enrl_min", "enrl_max", "group_cols")] <- NULL
  timer_enrl <- start_report_timer("get_enrl", list(dept_code = opt[["dept_code"]], term = opt[["term"]]))
  desr_raw <- get_enrl(cedar_sections, raw_opt)
  end_report_timer(timer_enrl, result = desr_raw)

  # The class list counted by section: the table's rows are the sections the
  # filters chose (instructor, method, part of term), which cedar_course_terms
  # cannot answer. A deliberate class-list count (AGENTS.md, CEDAR Data Tables).
  timer_cl <- start_report_timer("attach_enrollment_section_counts")
  counted <- attach_enrollment_section_counts(desr_raw, cedar_registrations, cedar_sections)
  end_report_timer(timer_cl, result = counted$rows)

  payload <- list(
    desr_raw = desr_raw,
    section_rows = counted$rows,
    n_placeholders = counted$n_placeholders,
    opt = opt,
    level_selection = input$enrl_level
  )
  duration_sec <- end_report_timer(timer, result = payload)
  signal_load_complete(session, "enrl", duration_sec = duration_sec)
  payload
}, ignoreNULL = TRUE, ignoreInit = FALSE)

.enrl_desr_view_ids <- c(
  home = "home",
  split = "split",
  crosslisted = "xl-home",
  away = "away",
  all = "all"
)

# Build every crosslist view once per Gather action. The table, the scope bar
# and the downloads read this one result, so display and export cannot diverge.
.enrl_views_data <- reactive({
  out <- enrl_data()
  if (is.null(out) || is.null(out$section_rows)) return(list())
  views <- unique(unname(.enrl_desr_view_ids))
  stats::setNames(lapply(views, function(view) {
    summarize_enrollment_view(out$section_rows, list(
      view = view,
      group_cols = out$opt[["group_cols"]],
      enrl_min = out$opt[["enrl_min"]],
      enrl_max = out$opt[["enrl_max"]]
    ))
  }), views)
})

.enrl_view <- function(view = input$enrl_crosslist_tabs) {
  view <- as.character(view %||% "home")[[1]]
  .enrl_views_data()[[view]]
}

.enrl_view_table <- function(view = input$enrl_crosslist_tabs) {
  result <- .enrl_view(view)
  if (is.null(result)) return(NULL)
  enrollment_table_display(result)
}

# Which codes the chosen departments count, each with its name: the
# mapping-file rows behind them (unit_mapping_rows()), rendered by the shared
# unit_codes_scope(). Enrollment, Dept Trends and Headcount show the same block.
dept_codes_scope <- function(dept, time_facts = NULL, time_meaning = NULL) {
  unit_codes_scope(unit_mapping_rows(dept, cedar_institution_files),
                   time_facts = time_facts, time_meaning = time_meaning)
}

output$enrl_filter_summary <- renderUI({
  out <- enrl_data()
  if (is.null(out) || is.null(out$opt)) {
    return(div(class = "scope-bar scope-bar-placeholder",
               "Set filters and click Gather Enrollments to see the current scope."))
  }

  opt <- out$opt

  # Build filter label list — only show filters that are set
  labels <- list()
  if (length(opt$course_campus)  > 0) labels[["Campus"]]  <- paste(opt$course_campus,  collapse = ", ")
  if (length(opt$course_college) > 0) labels[["College"]] <- paste(opt$course_college, collapse = ", ")
  if (length(opt$dept_code)      > 0) labels[["Dept"]]    <- paste(opt$dept_code,      collapse = ", ")
  if (length(opt$term)           > 0) labels[["Term"]]    <- paste(opt$term,            collapse = ", ")
  level_selection <- out$level_selection %||% opt$level
  if (length(level_selection) > 0) {
    level_labels <- dplyr::recode(
      as.character(level_selection),
      undergrad = "Undergraduate", lower = "Lower Division",
      upper = "Upper Division", grad = "Graduate"
    )
    labels[["Level"]] <- paste(level_labels, collapse = ", ")
  }
  if (length(opt$pt)             > 0) labels[["PoT"]]     <- paste(opt$pt,              collapse = ", ")
  if (length(opt[["course"]])    > 0) labels[["Course"]]  <- paste(opt[["course"]],     collapse = ", ")

  filter_chips <- if (length(labels) > 0) {
    lapply(names(labels), function(k) scope_chip(k, labels[[k]]))
  } else {
    list(scope_chip("Sections", "all"))
  }
  # A picked course is counted with every earlier number it was listed under.
  earlier_chip <- course_earlier_numbers_chip(opt[["course"]], cedar_sections)

  tab <- as.character(input$enrl_crosslist_tabs %||% "home")[[1]]
  view_shown <- .enrl_view(tab)
  data_shown <- view_shown$rows
  data_all <- .enrl_view("all")$rows

  n_rows_total <- if (!is.null(data_all)) nrow(data_all) else 0
  n_c <- if (!is.null(data_shown) && "subject_course" %in% names(data_shown)) {
    length(unique(data_shown$subject_course))
  } else 0
  n_rows <- if (!is.null(data_shown)) nrow(data_shown) else 0
  tab_display <- switch(
    tab,
    home = "Home",
    split = "Split-level",
    `xl-home` = "Crosslisted",
    away = "Away",
    all = "All",
    tab
  )
  count_str <- paste0(
    tab_display, ": ",
    n_c, " course", if (n_c != 1) "s" else "",
    ", ", n_rows, " row", if (n_rows != 1) "s" else ""
  )

  dedup_note <- if (n_rows < n_rows_total) {
    n_hidden <- n_rows_total - n_rows
    tab_label <- switch(tab,
      home      = "home view hides crosslist partners",
      split     = "split view shows split-level only",
      `xl-home` = "crosslist view shows external home sections only",
      away      = "partner view shows external partner sections only",
      "tab filter applied"
    )
    tags$span(class = "scope-dedup-note",
      paste0(n_rows_total, " rows in All · ", n_hidden, " not shown: ", tab_label)
    )
  } else NULL

  # Facts about the counts: which count Min/Max read, the rows it could not
  # judge, the placeholder sections left out, and any term still in progress.
  count_facts <- list()
  if (any(!is.na(c(opt$enrl_min %||% NA, opt$enrl_max %||% NA)))) {
    count_facts[["Min/Max on"]] <- "census"
  }
  n_unregistered <- view_shown$n_no_registrations %||% 0L
  if (n_unregistered > 0) {
    count_facts[["No registrations"]] <- paste0(n_unregistered, " row", if (n_unregistered != 1) "s")
  }
  if ((out$n_placeholders %||% 0L) > 0) {
    count_facts[["Not offered"]] <- paste0(out$n_placeholders, " section",
                                           if (out$n_placeholders != 1) "s", " with no seats or students")
  }
  in_progress <- cedar_in_progress_terms(data_objects[["cedar_edges"]])
  if (!is.null(data_shown) && "term" %in% names(data_shown)) {
    in_progress <- in_progress[in_progress$term %in% data_shown$term, , drop = FALSE]
    count_facts <- c(count_facts, cedar_scope_time_facts(in_progress, data_objects[["cedar_edges"]])["In progress"])
  }
  count_facts <- Filter(Negate(is.null), count_facts)
  fact_chips <- lapply(names(count_facts), function(k) scope_chip(k, paste(count_facts[[k]], collapse = "; ")))

  # The codes behind each department chosen, from the mapping files: the
  # block Headcount, Dept Trends and the Dept Dashboard show.
  codes <- if (length(opt$dept_code) > 0) dept_codes_scope(opt$dept_code)

  tagList(
    div(class = "enrl-scope-bar",
      tagList(filter_chips),
      earlier_chip,
      tags$span(class = "scope-count", count_str),
      tagList(fact_chips),
      dedup_note
    ),
    codes
  )
})

# Build and copy a shareable URL for the current enrollment view to the clipboard.
# Standard copy_cedar_url wiring (see R/trunk/url-state.R). Enrollment is top-level
# (not a module), so the button id stays unnamespaced.
cedar_copy_url_observer(
  input, session, "enrl_copy_url", button_id = "enrl_copy_url_menu", spec_title = "Enrollment",
  values_fn = function() list(
    campus  = input$enrl_campus,
    college = input$enrl_college,
    dept    = input$enrl_dept,
    term    = input$enrl_term,
    pt      = input$enrl_pt,
    level   = input$enrl_level,
    course  = input$enrl_course
  )
)

# Course Dynamics is top-level (not a module), so keep the button id
# unnamespaced while using the shared Course Dynamics URL spec.
cedar_copy_url_observer(
  input, session, "cr_copy_url", button_id = "cr_copy_url_menu",
  spec_title = "Course Dynamics",
  values_fn = function() list(
    campus = input$cr_campus,
    course = input$cr_course
  )
)

# Dept Dashboard is top-level too: its link menu copies the view or makes it
# this browser's start page (the department a chair opens every morning).
cedar_copy_url_observer(
  input, session, "dashboard_copy_url", button_id = "dashboard_copy_url_menu",
  spec_title = "Dept Dashboard",
  values_fn = function() list(
    campus = input$dashboard_campus,
    dept   = input$dashboard_dept,
    term   = input$dashboard_term
  )
)

  # Enrollment trends — computed alongside main query, but only for single dept.
  # Enrollment trend helpers live with the enrollment branch.
  enrl_trends_data <- eventReactive(enrl_run(), {
    dept <- input$enrl_dept
    if (is.null(dept) || length(dept) != 1) return(NULL)

    campus <- if (!is.null(input$enrl_campus) && length(input$enrl_campus) > 0)
      input$enrl_campus else NULL

    term_scope <- resolve_enrollment_trend_term_scope(input$enrl_term, cedar_current_term)

    tryCatch({
      # campus in group_cols: campuses are never merged — each campus trends
      # against its own history (see CAMPUS RULE in dept-dashboard.R).
      opt <- list(dept_code = dept, status = "A", crosslist = "home", uel = TRUE,
                  level = resolve_enrollment_levels(input$enrl_level),
                  group_cols = c("subject_course", "course_title", "campus", "term", "is_topics"))
      if (!is.null(term_scope$term_types)) opt$term <- term_scope$term_types
      if (!is.null(campus)) opt$course_campus  <- campus
      raw_history <- get_enrl(cedar_sections, opt) %>%
        ungroup() %>%
        filter_enrollment_trend_scope(term_scope) %>%
        filter(enrolled > 0)
      history <- prepare_enrollment_trend_history(raw_history)
      momentum <- get_enrollment_momentum(history)
      list(
        growing = momentum$growing,
        investigate = momentum$investigate,
        history = history,
        scope = term_scope
      )
    }, error = function(e) {
      cedar_debug("[server.R] enrl_trends_data error: ", conditionMessage(e))
      NULL
    })
  }, ignoreInit = FALSE)

  output$enrl_trends_scope <- renderUI({
    trends <- enrl_trends_data()
    if (is.null(trends)) {
      return(p("Trends are available after gathering data for a single department.",
               class = "cedar-body text-muted"))
    }
    scope <- trends$scope %||% resolve_enrollment_trend_term_scope(NULL, cedar_current_term)
    p(
      tags$strong("Trend scope: "),
      "single selected department, selected campus and course-level filters, active home sections, exclude list, and the last 6 offerings per course. ",
      scope$description,
      scope$exact_note,
      " Regular-course title changes are collapsed; rotating topics remain separate.",
      class = "cedar-body text-muted"
    )
  })

  # Helper: empty plotly with a centred message (used when no data is available)
  .empty_trend_plot <- function(msg) {
    plot_ly(type = "scatter", mode = "text") %>%
      layout(
        annotations = list(text = msg, x = 0.5, y = 0.5,
                           xref = "paper", yref = "paper",
                           showarrow = FALSE, font = list(size = 13, color = "#999")),
        xaxis = list(visible = FALSE), yaxis = list(visible = FALSE),
        paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)"
      )
  }

  # Helper: line chart for top-n courses from a momentum list
  .make_course_trend_plot <- function(courses, history, n = 5) {
    if (is.null(courses) || nrow(courses) == 0 || is.null(history) || nrow(history) == 0)
      return(NULL)
    plot_data <- prepare_enrollment_trend_plot_series(courses, history, n)
    if (is.null(plot_data) || nrow(plot_data) == 0) return(NULL)
    plot_ly(plot_data, x = ~term_label, y = ~enrolled,
            split = ~series_key, color = ~trace_name,
            colors = cedar_plotly_palette(plot_data$trace_name),
            type = "scatter", mode = "lines+markers",
            hovertemplate = "%{y:,} enrolled<extra>%{fullData.name}</extra>") %>%
      layout(
        xaxis  = list(title = "", tickangle = -45),
        yaxis  = list(title = "Enrolled"),
        legend = list(orientation = "h", x = 0, y = -0.35, font = list(size = 10)),
        margin = list(b = 120),
        paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)"
      )
  }

  output$enrl_trends_growth_plot <- renderPlotly({
    trends <- enrl_trends_data()
    if (is.null(trends)) return(.empty_trend_plot("Select a single department to see trends."))
    p <- .make_course_trend_plot(trends$growing, trends$history)
    if (is.null(p)) .empty_trend_plot("No growing courses found.") else p
  })

  output$enrl_trends_decline_plot <- renderPlotly({
    trends <- enrl_trends_data()
    if (is.null(trends)) return(.empty_trend_plot("Select a single department to see trends."))
    p <- .make_course_trend_plot(trends$investigate, trends$history)
    if (is.null(p)) .empty_trend_plot("No declining courses found.") else p
  })

  # Auto campus-by-level plot — uses the same filters as the main query.
  output$enrl_level_plot <- renderPlotly({
    out <- enrl_data()
    req(!is.null(out), !is.null(out$desr_raw), nrow(out$desr_raw) > 0)

    # Reuse the already-filtered section rows instead of scanning cedar_sections
    # a second time solely to change the aggregation grain for this plot.
    level_data <- tryCatch(
      aggregate_courses(
        out$desr_raw,
        list(group_cols = c("term", "level", "campus"))
      ),
      error = function(e) NULL
    )
    req(!is.null(level_data) && nrow(level_data) > 0)

    plot <- build_enrollment_level_trend_plot(level_data)
    req(!is.null(plot))
    plot
  })


.enrl_col_defs <- function(df, grouped = FALSE) {
  # Header labels match the rest of the site: whole words, uppercased by the
  # shared table theme. Counts wrap onto two lines so their source stays
  # visible in narrow tables; a missing count is a dash.
  header_nowrap <- list(whiteSpace = "nowrap")
  header_wrap   <- list(whiteSpace = "normal", lineHeight = "1.1")
  count_def <- function(name, width = 82, ...) {
    reactable::colDef(name = name, minWidth = width, align = "right", na = "—",
                      headerStyle = header_wrap, ...)
  }

  defs <- list(
    campus          = reactable::colDef(name = "Campus",    maxWidth = 70,  headerStyle = header_nowrap),
    college         = reactable::colDef(name = "College",   maxWidth = 72,  headerStyle = header_nowrap),
    department      = reactable::colDef(name = "Dept",      maxWidth = 72,  headerStyle = header_nowrap),
    term            = reactable::colDef(name = "Term",      maxWidth = 75,  headerStyle = header_nowrap,
                                        cell = function(value) as.character(value)),
    term_type       = reactable::colDef(name = "Term Type", maxWidth = 82,  headerStyle = header_wrap),
    subject         = reactable::colDef(name = "Subject",   maxWidth = 80,  headerStyle = header_nowrap),
    subject_course  = reactable::colDef(name = "Course",    minWidth = 90,  headerStyle = header_nowrap),
    listed_code     = reactable::colDef(name = "Course",    minWidth = 90,  headerStyle = header_nowrap),
    section         = reactable::colDef(name = "Sec",       maxWidth = 55,  headerStyle = header_nowrap),
    part_term       = cedar_pot_coldef(),
    level           = reactable::colDef(name = "Level",     maxWidth = 70,  headerStyle = header_nowrap),
    course_title    = reactable::colDef(name = "Title",     minWidth = 180, headerStyle = header_nowrap),
    instructor_name = reactable::colDef(name = "Instructor", minWidth = 160, headerStyle = header_nowrap),
    delivery_method = reactable::colDef(name = "Method",    maxWidth = 72,  headerStyle = header_nowrap),
    gen_ed_area     = reactable::colDef(name = "Gen Ed",    maxWidth = 80,  headerStyle = header_nowrap),
    partners        = reactable::colDef(name = "Partners",  minWidth = 120, headerStyle = header_nowrap,
                                        na = ""),
    # A grouped row whose sections are not all on the class list says how
    # many are; one with none says so in Census.
    sections        = count_def("Sections", 72, cell = function(value, index) {
      matched <- if ("sections_matched" %in% names(df)) df$sections_matched[[index]] else NA
      if (is.na(value) || is.na(matched) || matched == 0L || matched >= value) return(as.character(value))
      tagList(as.character(value), tags$span(class = "text-note", paste0(" \u00b7 ", matched, " registered")))
    }),
    # In the download, not on screen: With Registrations is in Sections and
    # Census, and the DESR counts repeat Final but for pull timing.
    sections_matched = reactable::colDef(show = FALSE),
    xl_sections     = count_def("XL Sections", 82),
    seats           = count_def("Seats", 64),
    first_day_enrl  = count_def("First Day", 72),
    first_day_fill  = count_def("First-Day Fill", 96, cell = function(value, index) {
      if (is.na(value)) return("—")
      status <- df$fill_status[[index]]
      tagList(sprintf("%.1f%%", value),
              if (!is.na(status)) tags$span(class = "text-note", paste0(" ", status)))
    }),
    fill_status     = reactable::colDef(show = FALSE),
    census_enrl     = count_def("Census", 78, cell = function(value, index) {
      if (!is.na(value)) return(as.character(value))
      if (identical(df$sections_matched[[index]], 0L)) {
        return(tags$span(class = "text-note", "no registrations"))
      }
      "—"
    }),
    avg_census      = count_def("Avg Census per Section", 100),
    registered      = count_def("Final", 64),
    dr_early        = count_def("Early Drops", 72),
    dr_late         = count_def("Late Drops", 72),
    enrolled        = reactable::colDef(show = FALSE),
    total_enrl      = reactable::colDef(show = FALSE)
  )
  defs[intersect(names(defs), names(df))]
}

output$enrl_summary <- reactable::renderReactable({
  result <- .enrl_view(input$enrl_crosslist_tabs)
  req(!is.null(result))
  tryCatch({
    data <- enrollment_table_display(result)
    if (nrow(data) == 0) {
      if (result$n_before_filter > 0) {
        showNotification(paste0(
          "No rows have a census inside Census Min/Max; ", result$n_before_filter,
          " rows were in this view before the filter."
        ), type = "warning", duration = 10, id = "enrl_filter_warning")
      }
      return(NULL)
    }

    course_col <- intersect(c("subject_course", "listed_code"), names(data))[1]
    default_sorted <- list()
    if (!is.na(course_col)) default_sorted[[course_col]] <- "asc"
    if ("term" %in% names(data)) default_sorted[["term"]] <- "desc"

    reactable::reactable(data, theme = cedar_tbl_theme, striped = TRUE, highlight = TRUE,
                         compact = TRUE, resizable = TRUE, defaultPageSize = 50,
                         showPageSizeOptions = TRUE, pageSizeOptions = c(25, 50, 100),
                         defaultSorted = default_sorted,
                         columns = .enrl_col_defs(data, grouped = result$grouped))
  }, error = function(e) {
    showNotification(paste("Enrollment table failed:", conditionMessage(e)),
                     type = "error", duration = 10, id = "enrl_table_error")
    NULL
  })
})


# Each DESR subtab owns a contextual download directly under its description.
# A fixed view per handler also means a click cannot race a tab change.
for (.download_key in names(.enrl_desr_view_ids)) {
  local({
    download_key <- .download_key
    view <- .enrl_desr_view_ids[[download_key]]
    ui_id <- paste0("enrl_desr_download_", download_key, "_ui")
    download_id <- paste0("enrl_desr_download_", download_key)

    output[[ui_id]] <- renderUI({
      data <- .enrl_view_table(view)
      if (is.null(data) || nrow(data) == 0) return(NULL)
      downloadLink(
        download_id,
        tagList(icon("download"), " Download CSV"),
        style = "font-size: 0.85em; color: var(--text-muted); display: inline-block; margin-bottom: 8px;"
      )
    })

    output[[download_id]] <- downloadHandler(
      filename = function() {
        paste0("enrollment_", gsub("-", "_", view), "_", Sys.Date(), ".csv")
      },
      content = function(file) {
        data <- isolate(.enrl_view_table(view))
        if (is.null(data) || nrow(data) == 0) {
          data <- data.frame(message = "No enrollment data available for this view")
        }
        write.csv(data, file, row.names = FALSE)
      }
    )
  })
}

  # Update subject choices when college or department changes
  observeEvent(list(input$enrl_college, input$enrl_dept), {
    secs <- cedar_sections
    if (!is.null(input$enrl_college) && length(input$enrl_college) > 0)
      secs <- secs[secs$college %in% input$enrl_college, ]
    if (!is.null(input$enrl_dept) && length(input$enrl_dept) > 0)
      secs <- secs[secs$department %in% input$enrl_dept, ]
    updateSelectizeInput(session, "enrl_subj",
                         choices = sort(unique(secs$subject)), server = TRUE)
  }, ignoreNULL = FALSE)

  # Whether the course box has held a course yet this session.
  enrl_link_course_arrived <- FALSE
  observeEvent(input$enrl_course, { enrl_link_course_arrived <<- TRUE }, once = TRUE)

  # Update course choices when academic-unit or subject scope changes. Preserve
  # a linked selection when it remains valid so URL restoration cannot be
  # erased by the dependent choices refresh.
  observeEvent(list(input$enrl_college, input$enrl_dept, input$enrl_subj), {
    log_data_filter(session, "enrollment_dept", input$enrl_dept)
    secs <- cedar_sections
    if (!is.null(input$enrl_college) && length(input$enrl_college) > 0)
      secs <- secs[secs$college %in% input$enrl_college, ]
    if (!is.null(input$enrl_dept) && length(input$enrl_dept) > 0)
      secs <- secs[secs$department %in% input$enrl_dept, ]
    if (!is.null(input$enrl_subj) && length(input$enrl_subj) > 0)
      secs <- secs[secs$subject %in% input$enrl_subj, ]
    choices <- course_picker_choices(secs, data_objects[["cedar_courses"]])
    selected <- isolate(input$enrl_course)
    # A link's course is on its way to the box as the page opens and has not
    # reached the server yet: this refill would empty the box before it
    # arrived, and the link would open with no course and never run (I146).
    # Kept until the box first holds a course.
    if (length(selected) == 0L && !enrl_link_course_arrived) {
      selected <- session$userData$cedar_link_resolved[["enrl_course"]]
    }
    selected <- selected[selected %in% choices$value]
    updateSelectizeInput(session, "enrl_course",
                         choices = choices, selected = selected, server = TRUE)
  }, ignoreNULL = FALSE)
  
  

  #################################
  #         COURSE REPORT         #
  #################################

  # Reactive values for every manually computed Course Dynamics result. Keeping
  # them together makes scope invalidation complete when the course or campus
  # changes; otherwise a result can remain on screen under a new selection.
  course_report_data <- reactiveVal(NULL)
  cr_retention_data <- reactiveVal(NULL)
  # Whether cr_retention_data() was computed with the instructor breakout. The
  # renderers read this, never the checkbox: ticking the box before Run would
  # otherwise re-render the previous course-only result as if it were split by
  # instructor (ISSUES.md I49).
  cr_retention_by_instructor <- reactiveVal(FALSE)
  cr_dept_retention_data <- reactiveVal(NULL)
  cr_college_retention_data <- reactiveVal(NULL)
  cr_unm_retention_data <- reactiveVal(NULL)
  # The department, college and level Coming Back's lines are drawn from
  # (course_retention_units()).
  cr_retention_units <- reactiveVal(NULL)
  cr_course_retention_data <- reactiveVal(NULL)
  cr_impact_sequence_data <- reactiveVal(NULL)
  # Why the comparison has no result when a group had too few students: the
  # sizes and courses course_sequence_too_few_text() words.
  cr_impact_sequence_short <- reactiveVal(NULL)

  # Terms after the grade edge are still in progress: their "final" point is
  # current registration, so the enrollment history marks them.
  cr_in_progress_terms <- cedar_in_progress_terms(data_objects[["cedar_edges"]])$term

  # Course Dynamics follows a course across the codes it has carried (ADR-001
  # step 4): the loaded tables are keyed on the course, and the picked code
  # resolves to its course once. create_course_base_data() does the same for
  # the main run, so the tabs agree on what the course is.
  cr_students <- data_objects[["cedar_registrations"]]
  cr_course_id <- reactive({
    course <- input$cr_course
    req(course, nzchar(course))
    course_id_of(data_objects[["cedar_sections"]], course, "server.R Course Dynamics")
  })

  invalidate_course_dynamics_results <- function() {
    course_report_data(NULL)
    cr_retention_data(NULL)
    cr_dept_retention_data(NULL)
    cr_college_retention_data(NULL)
    cr_unm_retention_data(NULL)
    cr_retention_units(NULL)
    cr_course_retention_data(NULL)
    cr_impact_sequence_data(NULL)
    cr_impact_sequence_short(NULL)
    invisible(NULL)
  }

  # Course Dynamics DFW authentication state. Named-instructor DFW content is
  # sensitive, so this gate is owned by Course Dynamics rather than Dept Trends.
  dfw_authenticated <- reactiveVal(FALSE)
  dfw_password <- trimws(Sys.getenv("CEDAR_DFW_PASSWORD", unset = ""))
  dfw_password_configured <- nzchar(dfw_password)
  # The same flag gates every table that names an instructor beside student
  # outcomes (R/modules/instructor-gate.R): unlocking one unlocks all.
  instructorGateServer("cr_ret_instructor_gate", dfw_authenticated, dfw_password,
                       what = "Retention rows by instructor")

  create_password_gate_ui <- function(password_input_id, submit_button_id,
                                      message_text = "This section contains sensitive academic performance data and requires authentication. Enter the password below to continue.") {
    if (!isTRUE(dfw_password_configured)) {
      return(div(
        class = "alert alert-warning",
        style = "margin: 20px 0;",
        h5(icon("lock"), " Access Unavailable"),
        p("Instructor-level outcomes are disabled because CEDAR_DFW_PASSWORD is not configured. Course-level results remain available.")
      ))
    }
    div(
      class = "alert alert-warning",
      style = "margin: 20px 0;",
      h5(icon("lock"), " Access Restricted"),
      p(message_text),
      br(),
      div(
        style = "display: flex; gap: 10px; align-items: flex-start;",
        div(
          style = "flex: 1; max-width: 300px;",
          passwordInput(password_input_id, "", placeholder = "Enter password")
        ),
        actionButton(submit_button_id, "Access", class = "btn-primary",
                     style = "margin-top: 0px; white-space: nowrap;")
      )
    )
  }

  observeEvent(input$cr_dfw_submit_btn, {
    if (!isTRUE(dfw_password_configured)) {
      dfw_authenticated(FALSE)
      showNotification("Instructor outcomes are disabled until CEDAR_DFW_PASSWORD is configured.", type = "error", duration = 5)
    } else if (identical(input$cr_dfw_password, dfw_password)) {
      dfw_authenticated(TRUE)
      showNotification("Access granted", type = "message", duration = 3)
    } else {
      showNotification("Incorrect password. Please try again.", type = "error", duration = 3)
    }
  }, ignoreInit = TRUE)
  
  # Selecting a course prepares the workspace but does not run it. Manual and
  # linked analysis share cr_run below, avoiding a second execution path here.
  observeEvent(input$cr_course, {
    course <- input$cr_course
    req(course, nzchar(course))
    log_data_filter(session, "course_report_course", course)
    invalidate_course_dynamics_results()
  }, ignoreInit = TRUE)

  # Log campus filter changes
  observeEvent(input$cr_campus, {
    log_data_filter(session, "cr_campus", input$cr_campus)
    invalidate_course_dynamics_results()
  }, ignoreInit = TRUE)

  # Helper function for campus filtering
  get_campus_filter <- function() {
    if (!is.null(input$cr_campus) && length(input$cr_campus) > 0) {
      return(list(
        column = "campus",  # CEDAR column name
        values = input$cr_campus
      ))
    }
    return(NULL)
  }
  
  # Helper function for rollcall pie charts (fall/spring)
  # Reduces 40+ lines of repeated code to single function calls
  build_rollcall_pie_plots <- function(data_table_name, fill_column, plot_name) {
    data <- course_report_data()
    cedar_debug("[server.R] Building ", plot_name)

    if (!is.null(data) && "tables" %in% names(data) && data_table_name %in% names(data$tables)) {

      campus_filter <- get_campus_filter()
      if (!is.null(campus_filter)) {
        cedar_debug("[server.R] Regenerating ", plot_name, " with campus filter: ", paste(campus_filter$values, collapse = ", "))
      }

      return(plot_demographics_with_consistent_colors(
        data$tables[[data_table_name]],
        fill_column,
        filter_column = campus_filter
      ))
    }

    list()
  }

  # One reactive build serves both seasonal outputs. Shiny retains the plot
  # list until the report data or campus selection changes.
  cr_rollcall_class_pie_plots <- reactive({
    build_rollcall_pie_plots(
      "rollcall_by_class_plot_data",
      "student_classification",
      "classification rollcall plots"
    )
  })

  cr_rollcall_major_pie_plots <- reactive({
    build_rollcall_pie_plots(
      "rollcall_by_major_plot_data",
      "major_code",
      "major rollcall plots"
    )
  })
  
  # Helper function for rollcall time series plots
  # Reduces 25+ lines of repeated code to single function calls
  render_rollcall_time_plot <- function(data_table_name, fill_column, plot_name, term_type = "all") {
    data <- course_report_data()
    cedar_debug("[server.R] ", plot_name, " renderer called")

    if (!is.null(data) && "tables" %in% names(data) && data_table_name %in% names(data$tables)) {

      campus_filter <- get_campus_filter()
      if (!is.null(campus_filter)) {
        cedar_debug("[server.R] Regenerating time series with campus filter for ", plot_name, ": ", paste(campus_filter$values, collapse = ", "))
      }

      rollcall_data <- data$tables[[data_table_name]]
      if (!is.null(campus_filter)) {
        rollcall_data <- rollcall_data %>%
          filter(!!sym(campus_filter$column) %in% campus_filter$values)
      }

      # One term type at a time (the section's control), or every term.
      if (!identical(term_type, "all")) {
        rollcall_data <- rollcall_data[get_term_type(rollcall_data$term) %in% term_type, , drop = FALSE]
        shiny::validate(shiny::need(nrow(rollcall_data) > 0,
                      paste0("No ", term_type, " terms of this course to show.")))
      }

      time_plot <- plot_time_series(rollcall_data, fill_column = fill_column)
      if (!is.null(time_plot)) {
        return(time_plot)
      }
    }

    return(NULL)
  }
  
  # Helper function for rollcall data tables
  # Reduces 15+ lines of repeated code to single function calls
  render_rollcall_table <- function(data_table_name, table_name) {
    data <- course_report_data()
    if (!is.null(data) && "tables" %in% names(data) && !is.null(data$tables[[data_table_name]])) {
      
      # Get campus filter and apply to table data
      campus_filter <- get_campus_filter()
      table_data <- data$tables[[data_table_name]]
      if (!is.null(campus_filter)) {
        table_data <- table_data %>%
          filter(!!sym(campus_filter$column) %in% campus_filter$values)
        cedar_debug("[server.R] Applied campus filter for ", table_name, ": ", paste(campus_filter$values, collapse = ", "))
      }
      
      return(table_data)
    }
    return(NULL)
  }

  output$cr_rollcall_scope_note <- renderUI({
    campus_filter <- get_campus_filter()
    scope_label <- if (is.null(campus_filter)) {
      "all campuses"
    } else {
      paste(campus_filter$values, collapse = ", ")
    }
    tags$p("The rings and lines add the campuses together (", scope_label,
           "). The table of majors has a row for each campus.")
  })


  # Shared helper — generates the Course Dynamics payload for a given course code.
  # Manual runs and deep-link autoruns both reach it through the Analyze button.
  run_course_report <- function(course) {
    req(course, nzchar(course))
    log_report_generation(session, "course_report", list(course = course))

    timer <- start_report_timer("course_report", list(course = course))

    tryCatch({
      opt <- list(
        shiny = TRUE,
        course = course,
        course_campus = if (length(input$cr_campus) > 0) input$cr_campus else NULL
      )
      cedar_debug("[server.R] Generating interactive report data for: ", course)
      c_params <- create_course_base_data(data_objects, opt)

      duration_sec <- end_report_timer(timer, result = c_params)
      course_report_data(c_params)
      cr_load_tab(isolate(input$cr_tabs), c_params)
      signal_load_complete(session, "cr", duration_sec = duration_sec)
    }, error = function(e) {
      signal_load_complete(session, "cr", error = TRUE)
      handle_error(e, "course_report")
      tryCatch(end_report_timer(timer, success = FALSE, error = e),
               error = function(te) NULL)
    })
  }

  # The report tabs stay hidden until Analyze Course has returned results for
  # the current selection. Showing them on course selection alone left empty
  # headers and plots that read as "still loading" when nothing had been asked.
  output$cr_has_loaded_data <- renderText({
    if (is.null(course_report_data())) "false" else "true"
  })
  outputOptions(output, "cr_has_loaded_data", suspendWhenHidden = FALSE)

  # Manual and linked runs share one event source and one report path.
  cr_run <- cedar_run_trigger(input, session, "cr_generate_button", "Course Dynamics")
  observeEvent(cr_run(), {
    course <- input$cr_course
    req(course, nzchar(course))
    course_report_data(NULL)
    run_course_report(course)
  }, ignoreInit = TRUE)

  # A subtab's first computation runs behind Course Dynamics' overlay, timed in
  # its own log so the overlay says how long it usually takes.
  with_cr_tab_loading <- function(message_text, report_type, expr) {
    cedar_with_loading(session, "cr", expr, label = message_text, report_type = report_type)
  }

  # Shared helper — compute one tab's data and merge it into course_report_data().
  # Called from both the tab-click observer and the "Analyze Course" handler
  # (for the case where the user was already on a tab other than Overview).
  cr_load_tab <- function(tab, base = course_report_data()) {
    if (is.null(base) || is.null(tab)) return()

    if (tab == "Other Courses" && !isTRUE(base$flows_loaded)) {
      flow_payload <- with_cr_tab_loading(
        "Following students to their other courses…", "course_report_flows",
        compute_cr_flows_tab(base, data_objects)
      )
      base$plots <- c(base$plots, flow_payload$plots)
      base$tables <- c(base$tables, flow_payload$tables)
      base$flows_loaded <- TRUE
      course_report_data(base)

    }

    if (tab == "Section Plan") {
      base <- course_report_data() %||% base
      if (is.null(base$projections)) {
        base$projections <- with_cr_tab_loading(
          "Reading the saved projections…", "course_report_projections",
          lapply(
            load_cr_projection_bundles(),
            enrollment_projection_course_outlook,
            subject_course = base$course_code
          )
        )
        course_report_data(base)
        for (target_term in names(base$projections)) local({
          key <- target_term
          bind_projection_detail_outputs(
            output, NS(paste0("cr_projection_", key)),
            function() course_report_data()$projections[[key]]$detail
          )
        })
      }
    }

    # Outcomes (dfw_trend, instructor_dfw, persistence) are needed by both the
    # DFW and Downstream tabs.
    if (tab %in% c("DFW", "Downstream")) {
      base <- course_report_data() %||% base
      if (is.null(base$outcomes)) {
        outcomes <- with_cr_tab_loading(
          "Reading the course's outcomes…", "course_report_outcomes",
          compute_cr_outcomes_tab(base, data_objects)
        )
        base$outcomes <- outcomes
        course_report_data(base)
      }
    }
  }

  # Lazy-load per-tab data when user clicks a Course Dynamics tab for the first time.
  observeEvent(input$cr_tabs, {
    cr_load_tab(input$cr_tabs)
  }, ignoreInit = TRUE)

  # Course Dynamics > Section Plan reads the saved bundles Courses >
  # Projections reads, one per published target term, through the same loader
  # and view (enrollment-projections.md: Shiny never fits a model). Each file is
  # read once per session; a bundle this build cannot read is reported and left
  # out, as on the Projections page.
  cr_projection_bundle_cache <- new.env(parent = emptyenv())
  load_cr_projection_bundles <- function() {
    saved <- find_enrollment_projection_bundles(projection_bundle_dir)
    saved <- saved[order(saved$target_term), , drop = FALSE]
    bundles <- list()
    for (i in seq_len(nrow(saved))) {
      key <- paste0(saved$path[[i]], "@", format(saved$modified[[i]], "%Y%m%d%H%M%S"))
      bundle <- cr_projection_bundle_cache[[key]]
      if (is.null(bundle)) {
        bundle <- tryCatch(
          {
            value <- load_enrollment_projection_bundle(
              projection_bundle_dir, saved$target_term[[i]]
            )
            if (!is.null(value)) validate_enrollment_projection_bundle(value)
            value
          },
          error = function(e) {
            showNotification(
              paste0(
                "The saved projection for ", fmt_term(saved$target_term[[i]]),
                " cannot be read by this version of CEDAR: ", conditionMessage(e)
              ),
              type = "warning", duration = 12
            )
            NULL
          }
        )
        if (is.null(bundle)) next
        assign(key, bundle, envir = cr_projection_bundle_cache)
      }
      bundles[[as.character(saved$target_term[[i]])]] <- bundle
    }
    bundles
  }

  output$cr_projections_ui <- renderUI({
    data <- course_report_data()
    req(!is.null(data))
    outlooks <- data$projections
    if (is.null(outlooks)) return(NULL)
    if (length(outlooks) == 0L) {
      return(empty_state("No validated enrollment projection bundle is available."))
    }
    tagList(lapply(outlooks, function(outlook) {
      ns <- NS(paste0("cr_projection_", outlook$meta$target_term))
      dashboard_subsection(
        paste(outlook$meta$target_term_label, "plan"),
        "The course's published projection for the term: its projected demand and the sections planned.",
        projection_scope_bar(outlook$meta, course_count = FALSE),
        if (identical(outlook$status, "projected")) {
          projection_detail_ui(outlook$detail, ns)
        } else {
          tags$p(class = "enrollment-projection-lead", outlook$sentence)
        }
      )
    }))
  })

  # "Update Flow Diagrams" button — recompute Sankey with current min/max settings.
  observeEvent(input$cr_update_flows, {
    base <- course_report_data()
    req(!is.null(base))
    min_contrib <- as.integer(input$cr_flow_min_contrib %||% 2L)
    max_courses <- as.integer(input$cr_flow_max_courses %||% 6L)
    base$opt$course_campus <- if (length(input$cr_campus) > 0) input$cr_campus else NULL
    flow_payload <- with_cr_tab_loading(
      "Recomputing flow diagrams...",
      compute_cr_flows_tab(base, data_objects, min_contrib = min_contrib, max_courses = max_courses)
    )
    existing <- base$plots[!grepl("^sankey_", names(base$plots))]
    base$plots <- c(existing, flow_payload$plots)
    base$flows_loaded <- TRUE
    course_report_data(base)
  }, ignoreInit = TRUE)

  # NOTE: output$cr_report (a legacy full-page course report renderer) was
  # removed 2026-08-01. It was defined here but referenced by no UI — the
  # Course Dynamics nav_panels render their own outputs directly. It carried a
  # duplicate copy of the Student Flow description and the only references to
  # cr_rollcall_class_table / cr_rollcall_major_table, which are also unused.

  # Render individual Course Dynamics plot outputs. Overview term choices are
  # derived from the assembled payload and reset only when the course changes.
  observeEvent({
    data <- course_report_data()
    if (is.null(data)) NULL else data$course_code
  }, {
    data <- course_report_data()
    req(!is.null(data$overview))
    available <- course_overview_term_types(data$overview)
    req(length(available) > 0)
    labels <- c(all = "All", fall = "Fall", spring = "Spring", summer = "Summer")
    current_term <- if (exists("cedar_current_term")) cedar_current_term else NULL
    selected <- default_course_overview_term_type(data$overview, current_term)
    updateRadioButtons(
      session,
      "cr_overview_term_type",
      choices = stats::setNames(c("all", available), labels[c("all", available)]),
      selected = selected,
      inline = TRUE
    )
  }, ignoreInit = TRUE)

  cr_overview_data <- reactive({
    data <- course_report_data()
    if (is.null(data) || is.null(data$overview)) return(NULL)
    filter_course_overview(
      data$overview,
      campuses = input$cr_campus,
      term_type = input$cr_overview_term_type
    )
  })

  output$cr_overview_scope_note <- renderUI({
    data <- course_report_data()
    overview <- cr_overview_data()
    req(!is.null(data), !is.null(overview))
    selected_type <- input$cr_overview_term_type %||% "all"
    type_label <- if (identical(selected_type, "all")) {
      "All term types"
    } else {
      paste0(stringr::str_to_title(selected_type), " terms")
    }
    campuses <- sort(unique(c(
      overview$lifecycle$campus %||% character(0),
      overview$sections$campus %||% character(0)
    )))
    crosslisted_codes <- unlist(strsplit(
      overview$sections$crosslist_courses[
        overview$sections$has_crosslist %in% TRUE
      ] %||% character(0),
      " + ", fixed = TRUE
    ))
    partners <- sort(setdiff(unique(crosslisted_codes), data$course_code))
    crosslist_note <- if (length(partners) > 0) {
      tagList(
        " ", tags$strong(paste0("Crosslisted with ", paste(partners, collapse = ", "), ": ")),
        "enrollment counts every ", data$course_code,
        " section plus the students registered under ",
        paste(partners, collapse = " or "),
        " in the sections they share, each student once. ",
        "The table splits the latest term by code. The report for the other code can show a different total."
      )
    } else {
      NULL
    }
    tags$p(
      class = "cedar-body text-hint",
      tags$strong(paste0(type_label, ";")),
      paste0(" campuses shown separately: ", paste(campuses, collapse = ", "), "."),
      crosslist_note
    )
  })

  # What the report covers: the course by the number it carries now, the
  # campuses it was run for, and the earlier numbers counted with it (the
  # course box lists a course once, under its current number).
  output$cr_scope <- renderUI({
    data <- course_report_data()
    if (is.null(data)) {
      return(div(class = "scope-bar scope-bar-placeholder",
                 "Choose a course and click Analyze Course to see what is counted."))
    }
    course <- data$course_code
    courses <- data_objects[["cedar_courses"]]
    title <- courses$course_title[match(course, courses$course_id)]
    named <- if (is.na(title) || !nzchar(trimws(title))) course else paste0(course, " \u00b7 ", title)
    campuses <- data$opt$course_campus
    div(class = "scope-bar scope-bar--line",
        scope_chip("Course", named),
        scope_chip("Campus", if (length(campuses) > 0) campuses else "all"),
        course_earlier_numbers_chip(course, cedar_sections, cr_students))
  })

  output$cr_overview_metrics <- renderUI({
    data <- course_report_data()
    req(!is.null(data), !is.null(data$overview))
    tables <- prepare_course_snapshot_tables(
      data$overview,
      selected_course = data$course_code,
      campuses = input$cr_campus,
      term_type = input$cr_overview_term_type,
      in_progress_terms = cr_in_progress_terms
    )
    req(length(tables) > 0)
    div(class = "cedar-snapshot-grid", lapply(tables, cedar_snapshot_table))
  })

  output$cr_overview_enrollment_plot <- renderPlotly({
    overview <- cr_overview_data()
    req(!is.null(overview))
    plot <- build_course_enrollment_history_plot(
      overview$lifecycle, in_progress_terms = cr_in_progress_terms
    )
    req(!is.null(plot))
    plot
  })

  output$cr_overview_sections_plot <- renderPlotly({
    data <- course_report_data()
    req(!is.null(data), !is.null(data$overview))
    plot <- build_course_overview_metric_plot(
      data$overview,
      source = "sections",
      metric = "sections",
      y_label = "Active sections",
      term_type = input$cr_overview_term_type,
      campuses = input$cr_campus
    )
    req(!is.null(plot))
    plot
  })

  output$cr_overview_avg_size_plot <- renderPlotly({
    data <- course_report_data()
    req(!is.null(data), !is.null(data$overview))
    plot <- build_course_overview_metric_plot(
      data$overview,
      source = "sections",
      metric = "avg_section_size",
      y_label = "Average section size",
      term_type = input$cr_overview_term_type,
      campuses = input$cr_campus
    )
    req(!is.null(plot))
    plot
  })

  # Overview's drops chart reads the same lifecycle series as its enrollment
  # chart, under the same campus and Term type scope (ISSUES M49).
  output$cr_enrollment_drop_plot <- renderPlotly({
    overview <- cr_overview_data()
    req(!is.null(overview))
    plot <- build_course_drop_plot(overview$lifecycle)
    req(!is.null(plot))
    plot
  })

  output$cr_flow_scope_note <- renderUI({
    campus_vals <- input$cr_campus
    campus_text <- if (!is.null(campus_vals) && length(campus_vals) > 0) {
      paste(campus_vals, collapse = ", ")
    } else {
      "all campuses"
    }

    tags$p(
      class = "cedar-body text-hint",
      tags$strong("Campus: "), campus_text, ". ",
      "We count students who were registered, and leave out waitlists and drops. ",
      method_records_through(data_objects[["cedar_edges"]])
    )
  })

  # Generate UI for flow plots
  output$cr_flow_plots_ui <- renderUI({
    data <- course_report_data()
    if (!is.null(data) && "plots" %in% names(data)) {
      sankey_plot_names <- names(data$plots)[grepl("sankey_.*_plot", names(data$plots))]
      
      if (length(sankey_plot_names) > 0) {
        plot_list <- list()
        
        for (plot_name in sankey_plot_names) {
          term_type <- gsub("sankey_(.*)_plot", "\\1", plot_name)
          output_name <- paste0("cr_sankey_", term_type, "_plot")
          
          # One diagram per term type. dashboard_subsection() rather than a bare
          # h5 so these headings match every other block on the tab.
          plot_list[[length(plot_list) + 1]] <- dashboard_subsection(
            paste(stringr::str_to_title(term_type), "Terms"),
            paste0("What do students take before, after and alongside this course in ", term_type, " terms?"),
            plotlyOutput(output_name, height = "500px"),
            method = cedar_method_notes(
              count = "The width of each band is the average number of students a term who took both courses.",
              caution = "Each band is counted on its own. The diagram does not follow the same students from left to right.",
              statistics = "course-dynamics#before-and-after")
          )
        }
        
        do.call(tagList, plot_list)
      } else {
        p("No flow data available for this course.", style = "color: var(--text-muted);")
      }
    } else {
      p("Generate a report to see student flow diagrams.", style = "color: var(--text-muted);")
    }
  })

  # Render sankey plots dynamically
  observe({
    data <- course_report_data()
    if (!is.null(data) && "plots" %in% names(data)) {
      sankey_plot_names <- names(data$plots)[grepl("sankey_.*_plot", names(data$plots))]
      
      for (plot_name in sankey_plot_names) {
        term_type <- gsub("sankey_(.*)_plot", "\\1", plot_name)
        output_name <- paste0("cr_sankey_", term_type, "_plot")
        
        # Use local() to capture the current values
        local({
          current_plot_name <- plot_name
          output[[output_name]] <- renderPlotly({
            current_data <- course_report_data()
            if (!is.null(current_data) && "plots" %in% names(current_data) && current_plot_name %in% names(current_data$plots)) {
              current_data$plots[[current_plot_name]]
            }
          })
        })
      }
    }
  })

  cr_cedar_reactable <- function(d, columns = list(), default_page_size = 15L,
                                 default_sorted = NULL, searchable = TRUE) {
    reactable::reactable(
      d,
      theme               = cedar_tbl_theme,
      striped             = TRUE,
      highlight           = TRUE,
      compact             = TRUE,
      searchable          = searchable,
      defaultPageSize     = default_page_size,
      showPageSizeOptions = TRUE,
      pageSizeOptions     = c(10, 15, 25, 50),
      defaultSorted       = default_sorted,
      columns             = columns[intersect(names(columns), names(d))]
    )
  }
  cr_dfw_reactable <- cr_cedar_reactable

  cr_title_case <- function(x) {
    tools::toTitleCase(gsub("_", " ", x))
  }

  cr_humanize_columns <- function(d) {
    if (is.null(d)) return(NULL)
    label_lookup <- c(
      campus = "Campus",
      college = "College",
      term = "Term",
      year = "Year",
      term_type = "Term Type",
      subject_course = "Course",
      course_title = "Course Title",
      first_day_enrl = "First Day Enrollment",
      final_enrl = "Final Enrollment",
      registered = "Current Enrollment",
      census_enrl = "Census Enrollment",
      registered_mean = "Current Enrl Avg",
      cl_total = "Classlist Total",
      cl_total_mean = "Classlist Total Avg",
      dr_early = "Early Drops",
      dr_early_mean = "Early Drop Avg",
      dr_late = "Late Drops",
      dr_late_mean = "Late Drop Avg",
      dr_all = "All Drops",
      dr_all_mean = "All Drop Avg",
      student_classification = "Classification",
      major_code = "Major Code",
      major_name = "Major",
      n = "Students",
      pct = "Percent",
      dfw_pct = "DFW %",
      passed = "Passed",
      failed = "Non-Passing",
      early_dropped = "Early Drops",
      late_dropped = "Late Drops",
      covariate = "Measure",
      type = "Type",
      n_treatment = "First group, students",
      n_control = "Second group, students",
      value_treatment = "First group",
      value_control = "Second group",
      unit = "Unit",
      smd = "Difference, in standard deviations",
      group = "Group",
      outcome = "Outcome",
      n = "Students",
      pct = "Percent",
      mean_cum_gpa = "Mean Cum GPA (entering)",
      mean_current_gpa = "Mean Current UNM GPA",
      mean_hs_gpa = "Mean HS GPA",
      mean_act = "Mean ACT",
      mean_credits_earned = "Mean Credits Earned",
      n_total_in_x = "Students in X",
      students_taking_x = "Students Taking X",
      passed_y_before_x = "Passed Y Before X",
      passed_y_same_term = "Passed Y Same Term",
      passed_y_before_or_same = "Passed Y Before or Same",
      pct_before_or_same = "% Before or Same",
      n_took_y = "Took Y",
      pct_took_y = "% Took Y",
      n_pass = "Passed",
      pct_pass = "% Passed",
      n_failed = "Failed",
      pct_failed = "% Failed",
      n_dropped = "Late Drops",
      pct_dropped = "% Late Drops",
      pct_dfw = "DFW %",
      selected_course = "Selected Course",
      coenrolled_student_terms = "Students in Both, Each Term Counted",
      target_student_terms = "Students in the Selected Course, Each Term Counted",
      target_terms = "Selected-Course Terms",
      avg_students_per_target_term = "Average Students per Term",
      pct_selected_student_terms = "% Taking Both"
    )
    labels <- unname(label_lookup[names(d)])
    missing_labels <- is.na(labels)
    labels[missing_labels] <- cr_title_case(names(d)[missing_labels])
    names(d) <- labels
    d
  }

  # `columns`: a column's own definition, by name, in place of the one its
  # name and type would get.
  cr_basic_reactable <- function(d, default_page_size = 10L, searchable = TRUE,
                                 default_sorted = NULL, columns = list()) {
    own <- columns
    if (is.null(d) || nrow(d) == 0) return(NULL)
    pct_cols <- grep("%|Percent|Pct", names(d), value = TRUE)
    avg_cols <- grep("Avg|Average|Mean", names(d), value = TRUE)
    numeric_cols <- setdiff(
      names(d)[vapply(d, is.numeric, logical(1))],
      c("Term", "Year")
    )
    columns <- stats::setNames(
      lapply(names(d), function(col) {
        if (col %in% pct_cols) {
          reactable::colDef(
            align = "right", na = "\u2014",
            format = reactable::colFormat(digits = 1, suffix = "%")
          )
        } else if (col %in% avg_cols) {
          reactable::colDef(
            align = "right", na = "\u2014",
            format = reactable::colFormat(digits = 1)
          )
        } else if (col %in% numeric_cols) {
          reactable::colDef(
            align = "right", na = "\u2014",
            format = reactable::colFormat(digits = 0, separators = TRUE)
          )
        } else {
          reactable::colDef(minWidth = if (col %in% c("Course Title", "Major")) 180 else 90)
        }
      }),
      names(d)
    )
    if (length(setdiff(names(own), names(d)))) {
      stop("cr_basic_reactable(): no column named ", paste(setdiff(names(own), names(d)), collapse = ", "), ".")
    }
    columns[names(own)] <- own
    cr_cedar_reactable(
      d,
      columns = columns,
      default_page_size = default_page_size,
      default_sorted = default_sorted,
      searchable = searchable
    )
  }

  # Render Course Dynamics data tables
  output$cr_enrollment_table <- reactable::renderReactable({
    data <- course_report_data()
    if (!is.null(data) && "tables" %in% names(data) && !is.null(data$tables$cl_enrls)) {
      cl_enrls_data <- data$tables$cl_enrls

      campus_vals <- input$cr_campus
      if (!is.null(campus_vals) && length(campus_vals) > 0) {
        cl_enrls_data <- cl_enrls_data %>% filter(campus %in% campus_vals)
      }
      # On Overview, the table reads the terms its charts draw.
      selected_type <- input$cr_overview_term_type %||% "all"
      if (!identical(selected_type, "all")) {
        cl_enrls_data <- cl_enrls_data %>% filter(get_term_type(term) == selected_type)
      }

      cl_enrls_data <- cl_enrls_data %>%
        add_census_enrl() %>%
        ungroup() %>%
        select(
        campus,
        college,
        term,
        term_type,
        subject_course,
        first_day_enrl,
        census_enrl,
        final_enrl = registered,
        registered_mean,
        cl_total,
        cl_total_mean,
        dr_early,
        dr_early_mean,
        dr_late,
        dr_late_mean,
        dr_all,
        dr_all_mean
      ) %>% arrange(subject_course, campus, term)

      return(cr_basic_reactable(
        cr_humanize_columns(cl_enrls_data),
        default_page_size = 15L,
        searchable = TRUE
      ))
    }
    return(NULL)
  })
  



  output$cr_rollcall_by_class_plot <- renderPlotly({
    data <- course_report_data()
    if (!is.null(data) && "plots" %in% names(data) && "rollcall_by_class_plot" %in% names(data$plots)) {
      plots <- data$plots$rollcall_by_class_plot
      if (!is.null(plots$fall))   return(plots$fall)
      if (!is.null(plots$spring)) return(plots$spring)
      if (!is.null(plots$main))   return(plots$main)
    }
    return(NULL)
  })
  
  output$cr_rollcall_by_class_other_plot <- renderPlotly({
    data <- course_report_data()
    if (!is.null(data) && "plots" %in% names(data) && "rollcall_by_class_plot" %in% names(data$plots)) {
      plots <- data$plots$rollcall_by_class_plot
      if (!is.null(plots$spring)) return(plots$spring)
      if (!is.null(plots$summer)) return(plots$summer)
    }
    return(NULL)
  })


  output$cr_rollcall_by_major_plot <- renderPlotly({
    data <- course_report_data()
    if (!is.null(data) && "plots" %in% names(data) && "rollcall_by_major_plot" %in% names(data$plots)) {
      plots <- data$plots$rollcall_by_major_plot
      if (!is.null(plots$fall))   return(plots$fall)
      if (!is.null(plots$spring)) return(plots$spring)
      if (!is.null(plots$main))   return(plots$main)
    }
    return(NULL)
  })
  
  output$cr_rollcall_by_major_other_plot <- renderPlotly({
    data <- course_report_data()
    if (!is.null(data) && "plots" %in% names(data) && "rollcall_by_major_plot" %in% names(data$plots)) {
      plots <- data$plots$rollcall_by_major_plot
      if (!is.null(plots$spring)) return(plots$spring)
      if (!is.null(plots$summer)) return(plots$summer)
    }
    return(NULL)
  })

  
  # ================================================================================
  # ROLLCALL PLOT OUTPUTS with separate fall and spring rollcall plots for side-by-side display
  # ================================================================================
  
  # Fall classification plot with campus filtering
  output$cr_rollcall_by_class_fall_plot <- renderPlotly({
    cr_rollcall_class_pie_plots()[["fall"]]
  })
  
  # Spring classification plot with campus filtering
  output$cr_rollcall_by_class_spring_plot <- renderPlotly({
    cr_rollcall_class_pie_plots()[["spring"]]
  })
  
  # Fall major plot with campus filtering
  output$cr_rollcall_by_major_fall_plot <- renderPlotly({
    cr_rollcall_major_pie_plots()[["fall"]]
  })

  # Spring major plot with campus filtering
  output$cr_rollcall_by_major_spring_plot <- renderPlotly({
    cr_rollcall_major_pie_plots()[["spring"]]
  })

  # Classification time series plot with campus filtering
  # Rollcall's trend charts open on the term type most of the course's
  # students take it in, each time a course is run.
  observeEvent(course_report_data(), {
    rows <- course_report_data()$tables[["rollcall_by_class_plot_data"]]
    if (is.null(rows)) return()
    main <- rollcall_main_term_type(rows)
    if (is.na(main)) return()
    updateRadioButtons(session, "cr_rollcall_class_term_type", selected = main)
    updateRadioButtons(session, "cr_rollcall_major_term_type", selected = main)
  })

  output$cr_rollcall_by_class_time_plot <- renderPlotly({
    render_rollcall_time_plot("rollcall_by_class_plot_data", "student_classification", "classification time series",
                              input$cr_rollcall_class_term_type %||% "all")
  })

  # Major time series plot with campus filtering
  output$cr_rollcall_by_major_time_plot <- renderPlotly({
    render_rollcall_time_plot("rollcall_by_major_plot_data", "major_code", "major time series",
                              input$cr_rollcall_major_term_type %||% "all")
  })
  
  # The by-classification rollcall tables were removed from the Rollcall subtab:
  # they pivot one column per term (very wide) to restate what the classification
  # donut and trend chart already show. The by-classification data is still
  # rendered on the Detailed Data panel (cr_rollcall_class_table).

  # Single major table (combining all terms) with campus filtering
  output$cr_rollcall_major_fall_table <- reactable::renderReactable({
    cr_basic_reactable(
      cr_humanize_columns(render_rollcall_table("rollcall_by_major", "major table")),
      default_page_size = 10L
    )
  })


  # Passing grades vector for DFW calculation — driven by cr_dfw_threshold input.
  # "below_c": canonical default — A+ through C and CR pass.
  # "f_only": legacy input id retained for bookmarked URLs; explicitly opts in
  # to adding C- and D-range grades to passing. P/S remain nonpassing.
  dfw_passing_grades <- reactive({
    threshold <- input$cr_dfw_threshold %||% "below_c"
    if (identical(threshold, "f_only")) {
      GRADES_PASS_SUB_C_OPT_IN
    } else {
      GRADES_PASS
    }
  })

  # The options every DFW section reads: the course's scope, the grade rule
  # chosen on the tab, the graded edge (grade-based outcomes stop there, and
  # the branches refuse to read grades without it) and the campus filter. One
  # builder, so no section can leave the edge out: the DFW by Term table did,
  # and stopped with an error from 2026-10-16 (#143) to 2026-11-13 (I59).
  cr_dfw_opt <- reactive({
    data <- course_report_data()
    req(!is.null(data), !is.null(data$opt))
    opt <- data$opt
    opt$passing_grades <- dfw_passing_grades()
    opt$data_edges <- data_objects[["cedar_edges"]]
    campus_filter <- get_campus_filter()
    if (!is.null(campus_filter)) opt$course_campus <- campus_filter$values
    opt
  })

  cr_dfw_status_exclusions_reactive <- reactive({
    d <- summarize_outcome_status_exclusions(data_objects[["cedar_registrations"]], cr_dfw_opt())
    campus_filter <- get_campus_filter()
    if (!is.null(campus_filter) && nrow(d) > 0) {
      d <- d %>% filter(campus %in% campus_filter$values)
    }
    d
  })

  cr_dfw_by_term_reactive <- reactive({
    get_course_outcome_rates(
      data_objects[["cedar_attempts"]],
      opt = cr_dfw_opt(),
      group_cols = c("campus", "college", "term", "subject_course"),
      min_n = 1L
    )
  })

  cr_dfw_demographics_reactive <- reactive({
    attempts <- data_objects[["cedar_attempts"]]
    opt <- cr_dfw_opt()
    student_terms <- data_objects[["cedar_student_terms"]]

    list(
      classification = get_course_dfw_demographics(
        attempts, student_terms, opt,
        group_col = "student_classification",
        min_n = 1L
      ),
      major = get_course_dfw_demographics(
        attempts, student_terms, opt,
        group_col = "major_code",
        min_n = 1L,
        max_groups = 25L,
        dims = data_objects[["cedar_dims"]]
      )
    )
  })

  cr_dfw_context_reactive <- reactive({
    get_course_dfw_context(
      data_objects[["cedar_attempts"]],
      opt = cr_dfw_opt(),
      min_cell = 5L
    )
  })

  # The term types ticked under the term chart. Summer starts unticked: its
  # students and its compressed courses differ, so a summer point reads as a
  # change in the course that is not one. The chart and the DFW by Term table
  # read the same terms.
  cr_dfw_term_types <- reactive({
    shiny::validate(shiny::need(length(input$cr_dfw_term_type) > 0, "Tick at least one term type."))
    input$cr_dfw_term_type
  })
  cr_dfw_by_term_shown <- reactive({
    d <- cr_dfw_by_term_reactive()
    req(!is.null(d))
    d %>% dplyr::filter(get_term_type(term) %in% cr_dfw_term_types())
  })

  # DFW by term plot
  output$dfw_by_term_plot <- renderPlotly({
    d <- cr_dfw_by_term_shown()
    shiny::validate(shiny::need(nrow(d) > 0, "No term of the ticked types has DFW data for this course."))

    td <- d %>%
      dplyr::arrange(term, campus, subject_course) %>%
      dplyr::mutate(
        term_label = term_code_to_axis_label(term),
        attempts = n_attempts,
        dfw_rate = dfw_pct,
        late_withdrawal_rate = dplyr::if_else(
          n_attempts > 0,
          round(100 * n_w / n_attempts, 1),
          NA_real_
        ),
        early_drop_rate = dplyr::if_else(
          n_attempts + n_early_drop > 0,
          round(100 * n_early_drop / (n_attempts + n_early_drop), 1),
          NA_real_
        )
      )

    term_levels <- unique(td$term_label)
    campuses <- sort(unique(td$campus))
    metrics <- tibble::tribble(
      ~metric, ~label, ~color, ~dash,
      "dfw_rate", "DFW %", "#7a2e2e", "solid",
      "late_withdrawal_rate", "Late withdrawal %", "#b06b2f", "dot",
      "early_drop_rate", "Early drop %", "#486f84", "dash"
    )

    p <- plotly::plot_ly()
    for (camp in campuses) {
      cd <- td %>% dplyr::filter(campus == camp)
      for (i in seq_len(nrow(metrics))) {
        metric <- metrics$metric[[i]]
        label <- metrics$label[[i]]
        trace_name <- if (length(campuses) > 1) paste(camp, label) else label
        cd_metric <- cd
        cd_metric$.value <- cd_metric[[metric]]
        cd_metric <- cd_metric %>%
          dplyr::filter(!is.na(.value)) %>%
          dplyr::arrange(term)
        if (nrow(cd_metric) == 0) next

        p <- plotly::add_trace(
          p,
          x = cd_metric$term_label,
          y = cd_metric$.value,
          type = "scatter",
          mode = "lines+markers",
          name = trace_name,
          legendgroup = label,
          line = list(color = metrics$color[[i]], dash = metrics$dash[[i]],
                      width = 3, shape = "linear"),
          marker = list(color = metrics$color[[i]], size = 6),
          customdata = paste0(
            "Attempts: ", cd_metric$attempts,
            "<br>DFW count: ", cd_metric$n_dfw,
            "<br>Late withdrawals: ", cd_metric$n_w,
            "<br>Early drops: ", cd_metric$n_early_drop
          ),
          hovertemplate = paste0(
            "Term: %{x}<br>Campus: ", camp,
            "<br>", label, ": %{y:.1f}%",
            "<br>%{customdata}<extra></extra>"
          )
        )
      }
    }

    p %>% plotly::layout(
      xaxis = list(title = "Term", tickangle = -45,
                   categoryorder = "array",
                   categoryarray = term_levels),
      yaxis = list(title = "Rate %"),
      legend = list(orientation = "h", x = 0, y = 1.12,
                    xanchor = "left", yanchor = "bottom"),
      margin = list(t = 60, b = 80)
    )
  })

  output$dfw_instructor_summary_plot <- renderPlotly({
    req(dfw_authenticated())
    data <- course_report_data()
    req(!is.null(data), !is.null(data$outcomes), !is.null(data$outcomes$instructor_dfw))
    d <- data$outcomes$instructor_dfw
    campus_filter <- get_campus_filter()
    if (!is.null(campus_filter)) d <- d %>% dplyr::filter(campus %in% campus_filter$values)
    multi_campus <- dplyr::n_distinct(d$campus) > 1L
    d <- d %>%
      dplyr::filter(!is.na(instructor_name), instructor_name != "", !is.na(dfw_diff)) %>%
      dplyr::arrange(dfw_diff, instructor_name) %>%
      dplyr::mutate(
        instructor_label = if (multi_campus) {
          paste0(instructor_name, " (", campus, ")")
        } else {
          instructor_name
        },
        instructor_label = factor(instructor_label, levels = unique(instructor_label)),
        direction = ifelse(dfw_diff >= 0, "Above course average", "Below course average"),
        bar_color = ifelse(dfw_diff >= 0, "#7a2e2e", "#2f6f5e")
      )
    req(nrow(d) > 0)

    plotly::plot_ly(
      data = d,
      x = ~dfw_diff,
      y = ~instructor_label,
      type = "bar",
      orientation = "h",
      marker = list(color = d$bar_color),
      customdata = paste0(
        "Instructor DFW: ", round(d$dfw_pct, 1), "%",
        "<br>Course average: ", round(d$course_avg_dfw, 1), "%",
        "<br>Attempts: ", d$n_attempts,
        "<br>DFW count: ", d$n_dfw
      ),
      hovertemplate = paste0(
        "%{y}<br>Difference: %{x:.1f} percentage points",
        "<br>%{customdata}<extra></extra>"
      )
    ) %>%
      plotly::layout(
        xaxis = list(title = "Difference from course DFW average (percentage points)"),
        yaxis = list(title = "", automargin = TRUE),
        shapes = list(list(
          type = "line", x0 = 0, x1 = 0, y0 = 0, y1 = 1,
          xref = "x", yref = "paper",
          line = list(color = "#666666", width = 1, dash = "dot")
        )),
        margin = list(t = 25, b = 65, l = 140, r = 20),
        showlegend = FALSE
      )
  })

  # Course Dynamics DFW tab content
  output$cr_dfw_tab_content <- renderUI({
    tryCatch({

    data <- course_report_data()

    if (is.null(data)) {
      return(empty_state("Select a course, then click Analyze Course to view DFW data."))
    }

    {
      threshold <- input$cr_dfw_threshold %||% "below_c"
      tagList(
        subtab_header(
          "DFW",
          "Every grade and late withdrawal in this course, one rate a term: how often do students not pass, and is that failing or leaving?",
          method = cedar_method_notes(
            count = cedar_definition_plain("dfw"),
            compare = "The chart shows three rates for each term: DFW, withdrawals and early drops. Together they show whether students are failing the course or leaving it.",
            caution = "The box below sets which grades count as passing. It changes every chart and table on this tab.",
            statistics = "dfw-rates#rate", definition = "dfw")
        ),
        # Kept as an always-open box rather than folded away: it holds the
        # threshold control that drives every chart on the tab, not just prose.
        div(class = "alert alert-info", style = "font-size: 0.85em;",
          icon("circle-info"), " ",
          method_grades_through(data_objects[["cedar_edges"]]),
          tags$br(), tags$br(),
          tags$strong("Which grades count as passing?"),
          tags$span(style = "font-size: 0.85em; color: var(--text-secondary); margin-left: 8px;",
            "This changes every chart and table below."),
          radioButtons("cr_dfw_threshold", label = NULL,
            choices = c(
              "Standard: A+ through C and CR pass, and everything else is a DFW" = "below_c",
              "Also count C−, D+, D and D− as passing" = "f_only"
            ),
            selected = threshold,
            inline = FALSE
          )
        ),
        dashboard_subsection(
          "DFW and Drop Rates by Term",
          "Has this course's DFW rate risen or fallen, term by term?",
          method = cedar_method_notes(
            count = "Each line is one rate, for the term types you tick. Late withdrawals are part of the DFW rate. Early drops are shown on their own, because a student who drops early gets no grade.",
            caution = "Summer is off when the page opens. Summer classes are shorter and draw different students, so a summer point does not show a change in the course.",
            statistics = "dfw-rates#rate"),
          # Kept across a redraw of the tab (the grade rule above redraws it).
          checkboxGroupInput("cr_dfw_term_type", "Term types",
                             choices = c("Fall" = "fall", "Spring" = "spring", "Summer" = "summer"),
                             selected = isolate(input$cr_dfw_term_type) %||% c("fall", "spring"),
                             inline = TRUE),
          plotlyOutput("dfw_by_term_plot", height = "400px"),
          uiOutput("cr_dfw_status_ui"),
          cedar_data_panel(uiOutput("cr_dfw_trend_ui"),
                           description = "Each term's attempts and outcomes under the grade rule above; early drops are not attempts.")
        ),
        courseInstructorGapUI("cr_instructor_gap"),
        uiOutput("cr_dfw_context_ui"),
        uiOutput("cr_dfw_demographics_ui"),
        hr(),
        dashboard_subsection(
          "Restricted Instructor DFW",
          "Each instructor's section outcomes, behind sign-in, for context and review, never for evaluating teaching.",
          if (dfw_authenticated()) {
            tagList(
              plotlyOutput("dfw_instructor_summary_plot", height = "400px"),
              cedar_data_panel(uiOutput("cr_instructor_dfw_ui"), description = "Each instructor's sections and outcomes.")
            )
          } else {
            create_password_gate_ui(
              "cr_dfw_password",
              "cr_dfw_submit_btn",
              "Instructor-level DFW data requires authentication. Course-level DFW rates and methodology remain visible above."
            )
          }
        )
      )
    }
  }, error = function(e) {
    write_log("ERROR", "cr_dfw_tab_content",
              list(error = conditionMessage(e)), session$token)
    div(class = "alert alert-danger", class = "m-4",
      icon("circle-exclamation"), " ",
      "Error rendering DFW tab: ", conditionMessage(e))
  }) # end tryCatch
  }) # end renderUI cr_dfw_tab_content

  # Class-list rows with a status that is neither registered nor a drop are
  # not attempts. A caveat under the term chart, whose title says how many and
  # whether any carries a grade (shiny-modules.md#below-a-chart).
  output$cr_dfw_status_ui <- renderUI({
    status_exclusions <- cr_dfw_status_exclusions_reactive()
    if (is.null(status_exclusions) || nrow(status_exclusions) == 0) return(NULL)
    graded <- sum(status_exclusions$nonblank_grade_rows, na.rm = TRUE)
    info_panel(
      if (graded > 0) {
        paste0(fmt_count(graded), " records left out of DFW have a final grade. Check them before you use these rates")
      } else {
        paste0(fmt_count(sum(status_exclusions$rows, na.rm = TRUE)),
               " records are left out of DFW. They are waitlisted or have another status, and none has a grade")
      },
      tags$p("We count a DFW only for students who were registered or officially dropped. These records have another status, so we do not count them as attempts."),
      reactable::reactableOutput("cr_dfw_status_exclusions"),
      tone = "warning"
    )
  })

  output$cr_dfw_trend_ui <- renderUI({
    by_term <- cr_dfw_by_term_reactive()
    if (is.null(by_term))
      return(p("Loading...", class = "text-muted"))
    if (nrow(by_term) == 0)
      p("No DFW trend data available for this course.", class = "text-muted")
    else
      tagList(
        info_panel(
          "Explain Columns",
          tags$ul(
            tags$li(tags$b("Campus, College, Term, Course"), ": which course, where and when."),
            tags$li(tags$b("Attempts"), ": students who passed, did not pass, or withdrew late. Early drops are not in this number."),
            tags$li(tags$b("Passed"), ": students with a passing grade, under the choice made above."),
            tags$li(tags$b("Non-Passing Grades"), ": students with any other grade."),
            tags$li(tags$b("Late Withdrawals"), ": students who withdrew after the drop deadline. They count as a DFW."),
            tags$li(tags$b("DFW Count"), ": Non-Passing Grades plus Late Withdrawals."),
            tags$li(tags$b("DFW %"), ": DFW Count divided by Attempts."),
            tags$li(tags$b("Early Drops"), ": students who dropped before the deadline. They leave no grade and are not a DFW.")
          ),
          description = "What each column of the table by term means."
        ),
        reactable::reactableOutput("cr_outcomes_dfw_trend")
      )
  })

  output$cr_dfw_demographics_ui <- renderUI({
    demo <- cr_dfw_demographics_reactive()
    has_class <- !is.null(demo$classification) && nrow(demo$classification) > 0
    has_major <- !is.null(demo$major) && nrow(demo$major) > 0

    if (!has_class && !has_major) {
      return(NULL)
    }

    dfw_demo_column_guide <- function(group_label) {
      info_panel(
        "Explain columns",
        tags$ul(
          tags$li(tags$b(group_label), ": the group of students."),
          tags$li(tags$b("Attempts"), ": students in the group who passed, did not pass, or withdrew late. Early drops are not in this number."),
          tags$li(tags$b("DFW Count"), ": how many of them did not pass or withdrew late."),
          tags$li(tags$b("DFW %"), ": DFW Count divided by Attempts. This is the group's own rate."),
          tags$li(tags$b("Share of DFW"), ": the group's DFW Count divided by all the DFWs in this course."),
          tags$li(tags$b("Late Withdrawals"), ": students who withdrew after the drop deadline. They are in the DFW Count."),
          tags$li(tags$b("Early Drops"), ": students who dropped before the deadline. They are not a DFW.")
        ),
        description = paste("What each column of the table by", tolower(group_label), "means.")
      )
    }

    tagList(
      hr(),
      dashboard_subsection(
        "Who Is DFWing?",
        "Which students, by class standing and major, make up this course's DFW?",
        method = cedar_method_notes(
          start = "We group the course's students by their classification and by their major, as recorded in the term they took the course.",
          count = tags$ul(
            tags$li("DFW % is the share of that group who got a DFW."),
            tags$li("Share of DFW is that group's part of all the DFWs in the course.")),
          caution = "A large group can have a low rate and still make up most of the DFWs. Look at both numbers.",
          statistics = "dfw-rates#by-group")
      ),
      if (has_class) {
        div(class = "mb-4",
          tags$h4(class = "cedar-dashboard-subsection-title cedar-dashboard-subsection-title--minor", "By Classification"),
          dfw_demo_column_guide("Classification"),
          reactable::reactableOutput("cr_dfw_demo_classification")
        )
      },
      if (has_major) {
        div(class = "mb-4",
          tags$h4(class = "cedar-dashboard-subsection-title cedar-dashboard-subsection-title--minor", "By Major"),
          dfw_demo_column_guide("Major"),
          reactable::reactableOutput("cr_dfw_demo_major")
        )
      }
    )
  })

  output$cr_dfw_context_ui <- renderUI({
    ctx <- cr_dfw_context_reactive()
    if (is.null(ctx)) return(NULL)

    if (isTRUE(ctx$suppressed)) {
      return(tagList(
        hr(),
        dashboard_subsection(
          "DFW Term Context",
          "Was this course a student's only DFW that term, or one of several?",
          div(
            class = "alert alert-info alert-compact",
            icon("circle-info"), " ",
            ctx$suppression_reason %||%
              "Not shown: too few students got a DFW in this course."
          )
        )
      ))
    }

    d <- ctx$summary
    if (is.null(d) || nrow(d) == 0) return(NULL)

    tagList(
      hr(),
      dashboard_subsection(
        "DFW Term Context",
        "Was this course a student's only DFW that term, or one of several?",
        method = cedar_method_notes(
          start = "We take each student who got a DFW in this course, and look at their other courses that same term.",
          count = "We count a student once for each term they got a DFW here.",
          left_out = if (isTRUE(ctx$merged_buckets)) sprintf("A group with fewer than %d is added to the one next to it. The combined group's name says what is in it.",
                                                             as.integer(ctx$min_cell %||% 5L)),
          statistics = "dfw-rates#by-group"),
        plotlyOutput("cr_dfw_context_plot", height = "240px"),
        info_panel(
          "How to read this",
          tags$ul(
            tags$li("Each student counts once for each term they got a DFW in this course."),
            tags$li(tags$b("DFW only in this course"), ": the student passed everything else they took that term."),
            tags$li(tags$b("Some broader difficulty"), ": the student had a DFW in at least one other course, but in fewer than half of their courses."),
            tags$li(tags$b("DFW/non-pass in most courses"), ": the student had a DFW in at least half of their courses that term."),
            tags$li(tags$b("Only course attempted"), ": this was the only course we have a result for that term."),
            tags$li("We look at all of the student's courses that term, on every campus.")
          ),
          description = "Whether the student had trouble only here or in other courses too."
        ),
        cedar_data_panel(reactable::reactableOutput("cr_dfw_context_table"),
                         description = "Each kind of term: the students who had a DFW here, and their share.")
      )
    )
  })

  output$cr_dfw_context_plot <- renderPlotly({
    ctx <- cr_dfw_context_reactive()
    req(!is.null(ctx), !isTRUE(ctx$suppressed))
    d <- ctx$summary
    req(!is.null(d), nrow(d) > 0)

    colors <- c(
      "DFW only in this course" = "#2f6f5e",
      "Some broader difficulty" = "#486f84",
      "DFW/non-pass in most courses" = "#7a2e2e",
      "Only course attempted" = "#8a7a4a"
    )

    p <- plotly::plot_ly()
    for (bucket_name in as.character(d$bucket)) {
      bd <- d %>% dplyr::filter(as.character(bucket) == bucket_name)
      # Single-bracket lookup: merged buckets carry a combined label that is not
      # in `colors`, and `[[` would error on the missing name rather than fall
      # through to the default.
      bucket_color <- unname(colors[bucket_name])
      if (is.na(bucket_color)) bucket_color <- "#666666"
      p <- plotly::add_trace(
        p,
        x = bd$pct_student_terms,
        y = "DFWs",
        type = "bar",
        orientation = "h",
        name = bucket_name,
        marker = list(color = bucket_color),
        text = paste0(bd$pct_student_terms, "%"),
        textposition = "auto",
        customdata = paste0(
          "Students: ", bd$n_student_terms,
          "<br>Median attempted courses: ", bd$median_attempted_courses,
          "<br>Median DFW/non-pass courses: ", bd$median_dfw_courses
        ),
        hovertemplate = paste0(
          bucket_name,
          "<br>Share: %{x:.1f}%",
          "<br>%{customdata}<extra></extra>"
        )
      )
    }

    p %>% plotly::layout(
      barmode = "stack",
      xaxis = list(title = "Share of DFWs", range = c(0, 100), ticksuffix = "%"),
      yaxis = list(title = "", showticklabels = FALSE),
      legend = list(orientation = "h", x = 0, y = 1.16,
                    xanchor = "left", yanchor = "bottom"),
      margin = list(t = 60, b = 50, l = 10, r = 10)
    )
  })

  output$cr_dfw_context_table <- reactable::renderReactable({
    ctx <- cr_dfw_context_reactive()
    req(!is.null(ctx), !isTRUE(ctx$suppressed))
    d <- ctx$summary
    req(!is.null(d), nrow(d) > 0)

    display <- d %>%
      dplyr::transmute(
        Context = as.character(bucket),
        `Students` = n_student_terms,
        `Share` = pct_student_terms,
        `Median Courses Attempted` = median_attempted_courses,
        `Median DFW/Non-Pass Courses` = median_dfw_courses
      )

    cr_dfw_reactable(
      display,
      default_page_size = 5L,
      searchable = FALSE,
      columns = list(
        Context = reactable::colDef(minWidth = 190),
        `Student-Terms` = reactable::colDef(align = "right"),
        Share = reactable::colDef(
          align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")
        ),
        `Median Courses Attempted` = reactable::colDef(align = "right"),
        `Median DFW/Non-Pass Courses` = reactable::colDef(align = "right")
      )
    )
  })

  output$cr_instructor_dfw_ui <- renderUI({
    req(dfw_authenticated())
    outcomes <- course_report_data()$outcomes
    if (is.null(outcomes))
      return(p("Loading…", class = "text-muted"))
    if (!is.null(outcomes$instructor_dfw) && nrow(outcomes$instructor_dfw) > 0)
      reactable::reactableOutput("cr_outcomes_instructor_dfw")
    else
      p("No instructor comparison data available for this course.", class = "text-muted")
  })

  # The UNM-wide return and graduation history every Course Dynamics retention
  # view reads. Built once per session: it depends on the data edges only, not
  # on the course, so the persistence table and the retention trend share it and
  # cannot use different definitions of "returned" (ISSUES.md I17).
  cr_retention_context <- reactive({
    build_retention_context(
      cr_students, data_objects[["cedar_degrees"]],
      list(data_edges = data_objects[["cedar_edges"]]),
      student_terms = data_objects[["cedar_student_terms"]]
    )
  })

  # Return by outcome one, two and three semesters on, for the course and
  # campus selection.
  cr_persistence_reactive <- reactive({
    data <- course_report_data()
    req(!is.null(data))
    course <- data$opt[["course"]]
    req(!is.null(course) && nzchar(course))
    campus_filter <- get_campus_filter()
    get_course_persistence(
      data_objects[["cedar_registrations"]], data_objects[["cedar_degrees"]],
      opt = list(
        course         = course,
        campus         = if (!is.null(campus_filter)) campus_filter$values,
        min_n          = 5L,
        semesters      = COURSE_PERSISTENCE_SEMESTERS,
        passing_grades = cr_ret_passing_grades(),
        data_edges     = data_objects[["cedar_edges"]]
      ),
      context = cr_retention_context()
    )
  })

  # The same return, within each group of a split: one run a split, read by
  # Coming Back > Group by Group (the split its switch picks) and by At a
  # Glance > By Classification, so the two show one count. Every count comes
  # back; each view guards its own rates.
  cr_persistence_group_runs <- lapply(stats::setNames(nm = names(COURSE_PERSISTENCE_SPLITS)), function(split) {
    reactive({
      data <- course_report_data()
      req(!is.null(data))
      course <- data$opt[["course"]]
      req(!is.null(course) && nzchar(course))
      campus_filter <- get_campus_filter()
      get_course_persistence(
        data_objects[["cedar_registrations"]], data_objects[["cedar_degrees"]],
        opt = list(
          course         = course,
          campus         = if (!is.null(campus_filter)) campus_filter$values,
          min_n          = 1L,
          semesters      = COURSE_PERSISTENCE_SEMESTERS,
          passing_grades = cr_ret_passing_grades(),
          data_edges     = data_objects[["cedar_edges"]],
          split          = split
        ),
        context = cr_retention_context(),
        student_terms = data_objects[["cedar_student_terms"]]
      )
    })
  })
  cr_persistence_groups <- function(split) cr_persistence_group_runs[[split]]()
  comingBackGroupsServer("cr_ret_groups", cr_persistence_groups,
                         reactive(as.integer(input$cr_persistence_semesters %||% 1L)))

  cr_ret_passing_grades <- reactive({
    threshold <- input$cr_ret_threshold %||% "below_c"
    if (identical(threshold, "f_only")) {
      GRADES_PASS_SUB_C_OPT_IN
    } else {
      GRADES_PASS
    }
  })

  output$cr_outcomes_persistence <- reactable::renderReactable({
    d <- cr_persistence_reactive()
    req(!is.null(d) && nrow(d) > 0)
    display <- d %>%
      dplyr::transmute(
        Campus = campus,
        `Semesters later` = semesters_later,
        Outcome = outcome,
        Students = n_students,
        Returned = n_returned,
        `Returned %` = round(pct_returned * 100, 1)
      )
    cr_cedar_reactable(
      display,
      default_page_size = 12L,
      searchable = FALSE,
      columns = list(
        Campus = reactable::colDef(maxWidth = 90),
        `Semesters later` = reactable::colDef(align = "right", maxWidth = 110),
        Outcome = reactable::colDef(minWidth = 110),
        Students = reactable::colDef(align = "right", maxWidth = 90),
        Returned = reactable::colDef(align = "right", maxWidth = 90),
        `Returned %` = reactable::colDef(
          align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")
        )
      )
    )
  })

  output$cr_outcomes_dfw_trend <- reactable::renderReactable({
    d <- cr_dfw_by_term_shown()
    shiny::validate(shiny::need(nrow(d) > 0, "No term of the ticked types has DFW data for this course."))
    d <- d %>%
      dplyr::arrange(term, campus, subject_course) %>%
      dplyr::transmute(
        Campus = campus,
        College = college,
        Term = term,
        Course = subject_course,
        Attempts = n_attempts,
        Passed = n_pass,
        `Non-Passing Grades` = failed,
        `Late Withdrawals` = n_w,
        `DFW Count` = n_dfw,
        `DFW %` = dfw_pct,
        `Early Drops` = n_early_drop
      )

    cr_dfw_reactable(
      d,
      default_page_size = 15L,
      columns = list(
        Campus = reactable::colDef(maxWidth = 90),
        College = reactable::colDef(maxWidth = 90),
        Term = reactable::colDef(maxWidth = 85),
        Course = reactable::colDef(minWidth = 100,
          cell = function(v) htmltools::span(class = "fw-semibold", v)),
        Attempts = reactable::colDef(align = "right"),
        Passed = reactable::colDef(align = "right"),
        `Non-Passing Grades` = reactable::colDef(align = "right"),
        `Late Withdrawals` = reactable::colDef(align = "right"),
        `DFW Count` = reactable::colDef(align = "right"),
        `DFW %` = reactable::colDef(
          align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")
        ),
        `Early Drops` = reactable::colDef(align = "right")
      )
    )
  })

  output$cr_dfw_status_exclusions <- reactable::renderReactable({
    d <- cr_dfw_status_exclusions_reactive()
    req(!is.null(d), nrow(d) > 0)
    display <- d %>%
      dplyr::transmute(
        Campus = campus,
        College = college,
        Term = term,
        Course = subject_course,
        `Status Code` = status_code,
        `Status` = status_label,
        Rows = rows,
        Students = students,
        `Rows With Grade` = nonblank_grade_rows,
        `Grade Values` = grade_values
      )
    cr_dfw_reactable(
      display,
      default_page_size = 10L,
      columns = list(
        Campus = reactable::colDef(maxWidth = 90),
        College = reactable::colDef(maxWidth = 90),
        Term = reactable::colDef(maxWidth = 85),
        Course = reactable::colDef(minWidth = 100),
        `Status Code` = reactable::colDef(maxWidth = 95),
        Rows = reactable::colDef(align = "right"),
        Students = reactable::colDef(align = "right"),
        `Rows With Grade` = reactable::colDef(align = "right")
      )
    )
  })

  output$cr_dfw_demo_classification <- reactable::renderReactable({
    demo <- cr_dfw_demographics_reactive()
    d <- demo$classification
    req(!is.null(d), nrow(d) > 0)
    display <- d %>%
      dplyr::transmute(
        Classification = group,
        Attempts = n_attempts,
        `DFW Count` = n_dfw,
        `DFW %` = dfw_pct,
        `Share of DFW` = share_of_dfw,
        `Late Withdrawals` = n_late_withdrawal,
        `Early Drops` = n_early_drop
      )
    cr_dfw_reactable(
      display,
      default_page_size = 10L,
      default_sorted = list(`DFW Count` = "desc"),
      columns = list(
        Classification = reactable::colDef(minWidth = 130),
        Attempts = reactable::colDef(align = "right"),
        `DFW Count` = reactable::colDef(align = "right"),
        `DFW %` = reactable::colDef(align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")),
        `Share of DFW` = reactable::colDef(align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")),
        `Late Withdrawals` = reactable::colDef(align = "right"),
        `Early Drops` = reactable::colDef(align = "right")
      )
    )
  })

  output$cr_dfw_demo_major <- reactable::renderReactable({
    demo <- cr_dfw_demographics_reactive()
    d <- demo$major
    req(!is.null(d), nrow(d) > 0)
    display <- d %>%
      dplyr::transmute(
        Major = group,
        Attempts = n_attempts,
        `DFW Count` = n_dfw,
        `DFW %` = dfw_pct,
        `Share of DFW` = share_of_dfw,
        `Late Withdrawals` = n_late_withdrawal,
        `Early Drops` = n_early_drop
      )
    cr_dfw_reactable(
      display,
      default_page_size = 10L,
      default_sorted = list(`DFW Count` = "desc"),
      columns = list(
        Major = reactable::colDef(minWidth = 180),
        Attempts = reactable::colDef(align = "right"),
        `DFW Count` = reactable::colDef(align = "right"),
        `DFW %` = reactable::colDef(align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")),
        `Share of DFW` = reactable::colDef(align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")),
        `Late Withdrawals` = reactable::colDef(align = "right"),
        `Early Drops` = reactable::colDef(align = "right")
      )
    )
  })

  output$cr_outcomes_instructor_dfw <- reactable::renderReactable({
    req(dfw_authenticated())
    req(course_report_data())
    d <- course_report_data()$outcomes$instructor_dfw
    req(!is.null(d) && nrow(d) > 0)
    campus_filter <- get_campus_filter()
    if (!is.null(campus_filter)) d <- d %>% filter(campus %in% campus_filter$values)
    display <- d %>%
      dplyr::select(dplyr::any_of(c(
        "campus", "college", "subject_course", "instructor_name",
        "n_attempts", "n_dfw", "dfw_pct", "course_avg_dfw", "dfw_diff"
      ))) %>%
      dplyr::rename(
        Campus = campus,
        College = college,
        Course = subject_course,
        Instructor = instructor_name,
        Attempts = n_attempts,
        `DFW Count` = n_dfw,
        `DFW %` = dfw_pct,
        `Course Avg DFW %` = course_avg_dfw,
        `Diff From Course` = dfw_diff
      )
    cr_dfw_reactable(
      display,
      default_page_size = 15L,
      columns = list(
        Campus = reactable::colDef(maxWidth = 90),
        College = reactable::colDef(maxWidth = 90),
        Course = reactable::colDef(minWidth = 100),
        Instructor = reactable::colDef(minWidth = 150),
        Attempts = reactable::colDef(align = "right"),
        `DFW Count` = reactable::colDef(align = "right"),
        `DFW %` = reactable::colDef(align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")),
        `Course Avg DFW %` = reactable::colDef(align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")),
        `Diff From Course` = reactable::colDef(align = "right",
          format = reactable::colFormat(digits = 1))
      )
    )
  })

  # ── Course Impact: Retention, Sequence, Instructor ───────────────────────────
  # These three tabs share the cr_course selector at the top of Course Dynamics
  # and run on-demand (separate run buttons per tab) because each is slow and
  # may not be relevant for every course the user looks up.

  # ── Retention tab (Course Dynamics) ─────────────────────────────────────────
  # For the selected course, shows how T+1 to T+N retention has changed
  # term-over-term, optionally broken out by instructor.
  # Uses get_retention_trend() from R/modules/retention.R.
  # (The cross-course comparable-groups analysis lives in the full Retention
  #  module and is hidden from Explore until that work is ready.)

  output$cr_impact_retention_ui <- renderUI({
    course <- input$cr_course
    if (is.null(course) || !nzchar(course))
      return(empty_state("Select a course and click Analyze Course first, then open this tab."))
    tagList(
      subtab_header(
        "Coming Back",
        paste0("Did the students who passed ", course, " come back more often than those who did not?"),
        method = cedar_method_notes(
          start = "We take every student registered in the course, of any classification. They are counted by the campus that taught it.",
          count = "Came back means the student was enrolled the next fall or spring, or had graduated by then. We skip summer.",
          compare = "We compare how often students who passed came back with how often students who did not pass came back. If the two are close, the course is probably not where students are leaving. If they are far apart, it may be.",
          caution = c(
            "This shows who came back. It does not show why.",
            "Settings has a choice of which grades count as passing. It changes this view only."),
          statistics = "course-dynamics#coming-back")
      ),
      info_panel(
        "Settings",
        radioButtons("cr_ret_threshold", label = "What counts as failing?",
          choices = c(
            "Standard: A+ through C and CR pass, and everything else does not" = "below_c",
            "Also count C−, D+, D and D− as passing" = "f_only"
          ),
          selected = input$cr_ret_threshold %||% "below_c",
          inline = FALSE
        ),
        fluidRow(
          # Campus is a scope control, not a nicety: a course taught on six
          # campuses otherwise reports one blended cohort. Defaults to main +
          # online. Results stay split by campus regardless of what is selected.
          column(3,
            selectInput("cr_ret_campus", "Campus", multiple = TRUE,
              choices  = cedar_campus_choices(data_objects[["cedar_registrations"]]),
              selected = cedar_campus_default(data_objects[["cedar_registrations"]]))
          ),
          column(2,
            numericInput("cr_ret_n_terms", "Semesters to track:", value = 4, min = 1, max = 8)
          ),
          column(2,
            numericInput("cr_ret_min_n", "Min students per summary:", value = 10, min = 1)
          ),
          column(3,
            if (isTRUE(dfw_authenticated())) {
              div(class = "mt-4",
                checkboxInput("cr_ret_by_instructor", "Break out by instructor", value = FALSE))
            } else instructorGateUI("cr_ret_instructor_gate")
          ),
          column(2,
            div(class = "mt-4",
              actionButton("cr_ret_run", "Update Results", icon = icon("rotate"), class = "btn-primary")
            )
          )
        ),
        tags$p(class = "text-note", "The failing rule changes the chart at once. The other settings apply to Semesters Later: change one, then click Update Results."),
        description = "Standard failing rule; main and online campuses; 4 semesters; 10 students per summary, unless changed."
      ),
      dashboard_subsection(
        "Passed Against Did Not Pass",
        paste0("How often ", course, "'s students came back one, two and three semesters later, by their result here."),
        method = cedar_method_notes(
          start = "We put the course's students into groups by how they did: passed, did not pass, or withdrew. Settings decides which grades count as passing.",
          count = c(
            "For each group we work out the share who were enrolled one, two or three semesters later. We count falls and springs only.",
            "A student counts as back if they were enrolled in that semester, whether or not they were in between. A student who had graduated by then also counts."),
          left_out = "A group needs at least 5 students to be shown. We leave out students whose later semester is not complete in our records. So the rates for two and three semesters later come from fewer students, who took the course longer ago.",
          statistics = "course-dynamics#coming-back"),
        radioButtons("cr_persistence_semesters", label = "Came back",
          choices = stats::setNames(COURSE_PERSISTENCE_SEMESTERS,
                                    ifelse(COURSE_PERSISTENCE_SEMESTERS == 1L, "The next semester",
                                           paste(COURSE_PERSISTENCE_SEMESTERS, "semesters later"))),
          selected = isolate(input$cr_persistence_semesters) %||% 1L, inline = TRUE),
        uiOutput("cr_persistence_ui")
      ),
      comingBackGroupsUI("cr_ret_groups", course),
      dashboard_subsection(
        "Semesters Later",
        "How many of the course's students are still enrolled one, two and more semesters on, against the department's and the college's other courses.",
        method = cedar_method_notes(
          start = "We take every student registered in the course each term, of any classification.",
          count = c(
            "We check whether they were enrolled anywhere at the university one, two or more semesters later. We count falls and springs only. A student who had graduated by then counts as still here.",
            "Fall, spring and summer classes are kept apart. Within each, we add the terms together, so a larger class counts for more."),
          compare = "We do the same for every student in the department's, the college's and the university's other courses at the same level.",
          left_out = "A blank cell means that semester has not happened yet, or is not complete in our records. It does not mean nobody came back.",
          caution = "Some courses have many high-school students taking college courses. They often skip a term, so the rate one semester later can be lower than the rate two semesters later.",
          current = method_records_through(data_objects[["cedar_edges"]]),
          statistics = "course-dynamics#coming-back", definition = "course-retention"),
        uiOutput("cr_retention_results")
      )
    )
  })

  output$cr_persistence_ui <- renderUI({
    data <- course_report_data()
    if (is.null(data)) return(NULL)
    d <- cr_persistence_reactive()
    if (nrow(d) == 0)
      return(p("Insufficient graded students to compute persistence (need 5+ per outcome).",
               class = "text-muted"))
    bars <- max(table(d$semesters_later))
    plot_height <- max(250L, 52L + 38L * bars)
    tagList(
      plotlyOutput("cr_persistence_plot", height = paste0(plot_height, "px")),
      cedar_data_panel(reactable::reactableOutput("cr_outcomes_persistence"),
                       description = "Each outcome's students and how many came back, one, two and three semesters later.")
    )
  })

  output$cr_persistence_plot <- renderPlotly({
    d <- cr_persistence_reactive()
    req(!is.null(d), nrow(d) > 0)
    plot <- build_course_persistence_plot(d, as.integer(input$cr_persistence_semesters %||% 1L))
    shiny::validate(shiny::need(!is.null(plot), "Too few students to show yet this many semesters later."))
    plot
  })

  cr_retention_benchmark_diff_data <- reactive({
    course_result  <- cr_course_retention_data()
    dept_result    <- cr_dept_retention_data()
    college_result <- cr_college_retention_data()
    if (is.null(course_result) || nrow(course_result) == 0) return(tibble::tibble())
    compare_retention_to_benchmarks(course_result, dept_result, college_result,
                                    institution_result = cr_unm_retention_data(), institution_label = "UNM")
  })

  # Semesters Later runs when Coming Back is open and its question has
  # changed: another course, or Update Results after a setting. At a Glance
  # reads only the pass/fail chart above it, which needs no run. A setting
  # never shown reads its default.
  cr_retention_last <- reactiveVal(NULL)
  observe({
    req(isTRUE(cr_downstream_active() %in% "coming_back"),
        input$cr_course, nzchar(input$cr_course))
    key <- list(cr_course_id(), cedar_click_count(input$cr_ret_run))
    if (identical(key, isolate(cr_retention_last()))) return()
    cr_retention_last(key)
    isolate(cr_run_retention())
  })

  cr_run_retention <- function() {
    req(input$cr_course, nzchar(input$cr_course))
    cr_retention_data(NULL)
    cr_dept_retention_data(NULL)
    cr_college_retention_data(NULL)
    cr_unm_retention_data(NULL)
    cr_retention_units(NULL)
    cr_course_retention_data(NULL)

    students  <- cr_students
    degrees   <- data_objects[["cedar_degrees"]]
    course    <- cr_course_id()
    n_terms   <- as.integer(input$cr_ret_n_terms %||% 4L)
    min_n     <- as.integer(input$cr_ret_min_n   %||% 10L)

    campus_sel <- if (is.null(input$cr_ret_run)) cedar_campus_default(data_objects[["cedar_registrations"]])
                  else input$cr_ret_campus
    if (length(campus_sel) == 0) campus_sel <- NULL

    opt <- list(
      course        = course,
      n_terms       = n_terms,
      min_n         = min_n,
      campus        = campus_sel,
      # Named instructors only behind the gate, whatever the input says.
      by_instructor = isTRUE(input$cr_ret_by_instructor) && isTRUE(dfw_authenticated()),
      data_edges    = data_objects[["cedar_edges"]]
    )

    notify_id <- "cr_ret_loading"
    showNotification("Computing retention trend…", type = "warning",
                     duration = NULL, id = notify_id)
    on.exit(removeNotification(notify_id))

    tryCatch({
      # All four retention views use the same UNM-wide return and graduation
      # history. Prepare it once so a single click does not repeatedly scan and
      # copy the full student table.
      retention_context <- cr_retention_context()

      # The primary tables pool terms by term type. Keep every instructor-term
      # cohort for that pooling step; the requested minimum is applied to the
      # pooled denominator below. Small cells remain suppressed in the optional
      # individual-semester drill-down.
      result <- get_retention_trend(
        students,
        modifyList(opt, list(min_n = 1L)),
        degrees = degrees,
        context = retention_context
      )
      cr_retention_by_instructor(isTRUE(opt$by_instructor))
      cr_retention_data(result)
      course_result <- if (!isTRUE(opt$by_instructor)) {
        filter_retention_min_n(result, min_n)
      } else {
        get_retention_trend(
          students,
          modifyList(opt, list(by_instructor = FALSE)),
          degrees = degrees,
          context = retention_context
        )
      }
      cr_course_retention_data(course_result)

      # The department, college and level the benchmarks are drawn from: the
      # ones most of the course's registered rows carry. Level keeps a
      # 100-level course from being read against graduate cohorts.
      units <- course_retention_units(students, data_objects[["cedar_dims"]], course, campus_sel)
      cr_retention_units(units)
      dept_val    <- if (!is.na(units$department)) units$department
      college_val <- if (!is.na(units$college)) units$college
      level_val   <- if (!is.na(units$level)) units$level

      # Restrict benchmark to the same anchor terms as the course result so
      # the tables align row-for-row.
      anchor_terms <- if (!is.null(course_result) && nrow(course_result) > 0) course_result$term else NULL

      # Same campus scope as the course trend — a benchmark drawn from different
      # campuses is a comparison against a different institution.
      bench_opt <- list(n_terms = n_terms, min_n = 5L, terms = anchor_terms,
                        level = level_val, campus = campus_sel,
                        data_edges = data_objects[["cedar_edges"]])

      if (!is.null(dept_val) && nzchar(dept_val)) {
        dept_result <- tryCatch(
          get_dept_retention_trend(
            students,
            c(bench_opt, list(dept_code = dept_val)),
            degrees = degrees,
            context = retention_context
          ),
          error = function(e) { message("[server.R] dept benchmark error: ", e$message); NULL }
        )
        cr_dept_retention_data(dept_result)
      }

      if (!is.null(college_val) && nzchar(college_val)) {
        college_result <- tryCatch(
          get_dept_retention_trend(
            students,
            c(bench_opt, list(college = college_val)),
            degrees = degrees,
            context = retention_context
          ),
          error = function(e) { message("[server.R] college benchmark error: ", e$message); NULL }
        )
        cr_college_retention_data(college_result)
      }

      # Every course at the same level and campuses: the same for every course,
      # so built once a process for its scope and read here for the course's
      # terms.
      unm_key <- list("course_retention_institution", level_val, campus_sel, n_terms)
      unm_result <- tryCatch(
        cedar_shared_result(unm_key, function() get_dept_retention_trend(
          students, c(bench_opt[setdiff(names(bench_opt), "terms")], list(institution = TRUE)),
          degrees = degrees, context = retention_context)),
        error = function(e) {
          cedar_notify_caught("The UNM line", e, type = "warning", duration = 8)
          NULL
        }
      )
      if (!is.null(unm_result) && nrow(unm_result) > 0 && !is.null(anchor_terms)) {
        unm_result <- unm_result[unm_result$term %in% anchor_terms, , drop = FALSE]
      }
      cr_unm_retention_data(unm_result)

    }, error = function(e) {
      showNotification(paste("Retention trend failed:", conditionMessage(e)),
                       type = "error", duration = 10)
      message("[server.R] cr_retention error: ", conditionMessage(e))
    })
  }

  output$cr_retention_results <- renderUI({
    result <- cr_retention_data()
    if (is.null(result)) return(NULL)
    by_instructor <- cr_retention_by_instructor()
    min_n <- as.integer(input$cr_ret_min_n %||% 10L)
    aggregate <- summarize_retention_by_term_type(
      result,
      by_instructor = by_instructor,
      min_n = min_n
    )
    if (nrow(aggregate) == 0)
      return(div(class = "alert alert-warning",
                 "This course does not have enough students in any one kind of term (fall, spring or summer) to show a rate."))
    # Downstream's order: the rates, their change over time against the
    # department and college, by instructor, then the benchmark tables.
    tagList(
      dashboard_subsection(
        "Rates by Term Type",
        "The course's students on each campus, every fall class together, every spring and every summer: what share were enrolled, or had graduated, one, two and more semesters later? These change less from year to year than any one term.",
        method = cedar_method_notes(
          count = tagList(
            tags$p("Each row adds together the fall, spring or summer classes in the terms you chose, on one campus."),
            tags$ul(
              tags$li("Terms: the terms in which the course was taught. With instructors shown, the terms that instructor taught it."),
              tags$li("Students: the number of students in those classes, added up."),
              tags$li("+1 sem, +2 sem and so on: the share of those students enrolled that many falls and springs later, or graduated by then. A larger class counts for more."))),
          left_out = "Each rate uses only the terms whose later semester is complete in our records. A blank cell means there are none.",
          statistics = "course-dynamics#coming-back"),
        reactable::reactableOutput("cr_retention_table"),
        info_panel(
          "Each semester",
          tags$p(class = "text-note", "Use this to look at one term on its own."),
          reactable::reactableOutput("cr_retention_term_table"),
          description = "One row per term.",
          tone = "data"
        )
      ),
      uiOutput("cr_retention_benchmark_diff_ui"),
      if (by_instructor) uiOutput("cr_retention_instructor_highlights"),
      uiOutput("cr_retention_benchmarks")
    )
  })

  output$cr_retention_benchmark_diff_ui <- renderUI({
    diff_data <- cr_retention_benchmark_diff_data()
    if (is.null(diff_data) || nrow(diff_data) == 0) return(NULL)
    campus_n <- max(
      1L,
      dplyr::n_distinct(stats::na.omit(diff_data$campus))
    )
    plot_height <- max(280L, 220L * campus_n + 60L)
    units <- cr_retention_units()
    course <- input$cr_course
    level <- if (!is.null(units) && !is.na(units$level_label)) paste0(units$level_label, " ") else ""
    named <- function(name, code) if (is.na(code)) NULL else if (is.na(name)) code else paste0(name, " (", code, ")")
    caveats <- if (is.null(units)) NULL
               else course_retention_unit_caveats(units, diff_data, course)
    dashboard_subsection(
      "Over Time, Against the Department, College and UNM",
      paste0("Whether ", course, "'s students come back the next semester more or less often than the students of its department's, its college's and all of UNM's ", level, "courses, term by term."),
      method = cedar_method_notes(
        start = paste0("Each line is a group of students, term by term, on one campus: this course's students, and everyone in a ", level, "course in its department, in its college, and anywhere at the university. The other lines include this course's own students."),
        count = "Each point is the share of that term's students who were enrolled the next fall or spring, or had graduated by then.",
        compare = "We put the lines side by side and do not test the gaps between them. A small course's line will jump about from term to term by chance.",
        caution = "A course belongs to the department that CEDAR's list of subjects gives it to, and to that department's college. The line above the chart names them.",
        statistics = "course-dynamics#coming-back"),
      if (!is.null(units)) headcount_scope_bar(list(
        Department = named(units$department_name, units$department),
        College = named(units$college_name, units$college),
        UNM = paste0("every ", level, "course"))),
      plotlyOutput(
        "cr_retention_benchmark_diff_plot",
        height = paste0(plot_height, "px")
      ),
      if (!is.null(caveats)) lapply(seq_len(nrow(caveats)), function(i) {
        info_panel(caveats$title[[i]], tags$p(caveats$text[[i]]), tone = "warning")
      })
    )
  })

  output$cr_retention_benchmark_diff_plot <- renderPlotly({
    diff_data <- cr_retention_benchmark_diff_data()
    req(!is.null(diff_data), nrow(diff_data) > 0)
    build_retention_benchmark_plot(diff_data)
  })

  output$cr_retention_instructor_highlights <- renderUI({
    result <- cr_retention_data()
    ranked <- summarize_instructor_retention_rows(
      result,
      top_n = 10L,
      min_n = as.integer(input$cr_ret_min_n %||% 10L)
    )
    if ((is.null(ranked$top) || nrow(ranked$top) == 0) &&
        (is.null(ranked$bottom) || nrow(ranked$bottom) == 0)) {
      return(NULL)
    }
    dashboard_subsection(
      "Instructor Patterns To Review",
      "Instructors whose students stayed the most and the least, as a list to look into, not a verdict.",
      method = cedar_method_notes(
        count = "For each instructor and term type, we average the share of students still here one, two and more semesters later. Each rate counts for more when more students can be followed. Then we put the instructors in order.",
        caution = c(
          "We do not test these differences. Check how many terms and students are behind each row. A small class can be at the top or bottom by chance.",
          "This does not measure teaching. Instructors teach different students."),
        statistics = "course-dynamics#coming-back"),
      fluidRow(
        column(6,
          tags$strong("Highest"),
          reactable::reactableOutput("cr_retention_instructor_top_table")
        ),
        column(6,
          tags$strong("Lowest"),
          reactable::reactableOutput("cr_retention_instructor_bottom_table")
        )
      )
    )
  })

  .retention_display_table <- function(tbl, by_instructor = FALSE, include_avg = FALSE) {
    if (is.null(tbl) || nrow(tbl) == 0) return(NULL)
    ret_cols <- grep("^ret_\\d+$", names(tbl), value = TRUE)
    ret_cols <- intersect(ret_cols, names(tbl))
    instructor_col <- if (by_instructor && "instructor_name" %in% names(tbl)) {
      "instructor_name"
    } else if (by_instructor && "instructor_id" %in% names(tbl)) {
      "instructor_id"
    } else {
      NULL
    }
    # Campus leads the row: these tables are one row per campus and time grain, and a
    # reader who cannot see which campus a rate belongs to will read every row
    # as main campus.
    campus_col <- if ("campus" %in% names(tbl)) "campus" else NULL
    period_col <- if ("term_type_label" %in% names(tbl)) {
      "term_type_label"
    } else {
      "term_label"
    }
    terms_col <- if ("terms" %in% names(tbl)) "terms" else NULL
    display_cols <- c(campus_col, period_col, instructor_col, terms_col, "n",
                      if (include_avg) "avg_retention", ret_cols)
    display <- tbl %>%
      dplyr::select(dplyr::all_of(display_cols))
    if (identical(period_col, "term_type_label")) {
      display <- display %>%
        dplyr::rename(`Term Type` = term_type_label,
                      `Students` = n)
    } else {
      display <- display %>% dplyr::rename(Term = term_label, Students = n)
    }
    if (!is.null(terms_col)) {
      display <- display %>% dplyr::rename(Terms = terms)
    }
    if (!is.null(campus_col)) {
      display <- display %>% dplyr::rename(Campus = dplyr::all_of(campus_col))
    }
    if (!is.null(instructor_col)) {
      display <- display %>% dplyr::rename(Instructor = dplyr::all_of(instructor_col))
    }
    if (include_avg && "avg_retention" %in% names(display)) {
      display <- display %>% dplyr::rename(Avg = avg_retention)
    }
    for (i in seq_along(ret_cols)) {
      old <- ret_cols[[i]]
      new <- paste0("+", i, " sem")
      names(display)[names(display) == old] <- new
    }
    pct_cols <- c(if (include_avg) "Avg", paste0("+", seq_along(ret_cols), " sem"))
    for (col in intersect(pct_cols, names(display))) {
      display[[col]] <- round(display[[col]] * 100, 1)
    }
    display
  }

  .render_retention_reactable <- function(display, default_page_size = 10L,
                                          searchable = FALSE) {
    if (is.null(display) || nrow(display) == 0) return(NULL)
    pct_cols <- grep("^(Avg|\\+\\d+ sem)$", names(display), value = TRUE)
    pct_defs <- stats::setNames(
      lapply(pct_cols, function(col) {
        reactable::colDef(
          align = "right",
          format = reactable::colFormat(digits = 1, suffix = "%")
        )
      }),
      pct_cols
    )
    cr_cedar_reactable(
      display,
      default_page_size = default_page_size,
      searchable = searchable,
      columns = c(
        list(
          Campus = reactable::colDef(maxWidth = 90),
          Term = reactable::colDef(maxWidth = 95),
          `Term Type` = reactable::colDef(maxWidth = 95),
          Instructor = reactable::colDef(minWidth = 150),
          Terms = reactable::colDef(align = "right", maxWidth = 70),
          Students = reactable::colDef(align = "right", maxWidth = 90),
          `Students` = reactable::colDef(align = "right", minWidth = 110)
        ),
        pct_defs
      )
    )
  }

  output$cr_retention_instructor_top_table <- reactable::renderReactable({
    ranked <- summarize_instructor_retention_rows(
      cr_retention_data(),
      top_n = 10L,
      min_n = as.integer(input$cr_ret_min_n %||% 10L)
    )
    display <- .retention_display_table(ranked$top, by_instructor = TRUE, include_avg = TRUE)
    .render_retention_reactable(display, default_page_size = 10L)
  })

  output$cr_retention_instructor_bottom_table <- reactable::renderReactable({
    ranked <- summarize_instructor_retention_rows(
      cr_retention_data(),
      top_n = 10L,
      min_n = as.integer(input$cr_ret_min_n %||% 10L)
    )
    display <- .retention_display_table(ranked$bottom, by_instructor = TRUE, include_avg = TRUE)
    .render_retention_reactable(display, default_page_size = 10L)
  })

  output$cr_retention_table <- reactable::renderReactable({
    result <- cr_retention_data()
    req(!is.null(result) && nrow(result) > 0)

    by_instructor <- cr_retention_by_instructor()
    aggregate <- summarize_retention_by_term_type(
      result,
      by_instructor = by_instructor,
      min_n = as.integer(input$cr_ret_min_n %||% 10L)
    )
    display <- .retention_display_table(aggregate, by_instructor = by_instructor)
    .render_retention_reactable(display, default_page_size = 15L, searchable = FALSE)
  })

  output$cr_retention_term_table <- reactable::renderReactable({
    result <- cr_retention_data()
    req(!is.null(result) && nrow(result) > 0)

    by_instructor <- cr_retention_by_instructor()
    min_n <- as.integer(input$cr_ret_min_n %||% 10L)
    display <- .retention_display_table(
      result %>% dplyr::filter(n >= min_n),
      by_instructor = by_instructor
    )
    .render_retention_reactable(display, default_page_size = 15L, searchable = FALSE)
  })

  # ── Retention benchmark tables (dept / college) ───────────────────────────
  # Helper: render one benchmark table given a data frame.
  .render_benchmark_reactable <- function(bmark, n_terms_course) {
    if (is.null(bmark) || nrow(bmark) == 0) return(NULL)

    n_terms   <- min(n_terms_course, sum(startsWith(names(bmark), "ret_")))
    ret_cols  <- paste0("ret_", seq_len(n_terms))
    aggregate <- summarize_retention_by_term_type(bmark, by_instructor = FALSE)
    display <- .retention_display_table(
      aggregate %>%
        dplyr::select(
          dplyr::any_of(c("campus", "term_type_label", "terms", "n")),
          dplyr::all_of(intersect(ret_cols, names(aggregate)))
        ),
      by_instructor = FALSE
    )
    .render_retention_reactable(display, default_page_size = 10L)
  }

  output$cr_retention_benchmarks <- renderUI({
    course_result  <- cr_course_retention_data()
    dept_result    <- cr_dept_retention_data()
    college_result <- cr_college_retention_data()
    unm_result     <- cr_unm_retention_data()
    units          <- cr_retention_units()
    req(!is.null(course_result) && nrow(course_result) > 0, !is.null(units))

    # The units the benchmarks were drawn from, as the run read them.
    dept_code    <- if (is.na(units$department_name)) units$department
                    else paste0(units$department_name, " (", units$department, ")")
    college_code <- if (is.na(units$college_name)) units$college else units$college_name
    level_phrase <- if (!is.na(units$level_label)) paste0(units$level_label, " ") else ""

    n_terms_course <- sum(startsWith(names(course_result), "ret_"))
    items <- list()

    if (!is.null(dept_result) && nrow(dept_result) > 0) {
      items <- c(items, list(
        section_heading(paste0("Department Average — ", dept_code), level = "h6"),
        p(paste0("How often students registered in any ", level_phrase,
                 "course of ", dept_code, " came back, with fall, spring and summer classes each added together."),
          class = "text-note"),
        reactable::reactableOutput("cr_retention_dept_table")
      ))
    }

    if (!is.null(college_result) && nrow(college_result) > 0) {
      items <- c(items, list(
        section_heading(paste0("College Average — ", college_code), level = "h6"),
        p(paste0("How often students registered in any ", level_phrase,
                 "course of ", college_code, " came back, with fall, spring and summer classes each added together."),
          class = "text-note"),
        reactable::reactableOutput("cr_retention_college_table")
      ))
    }

    if (!is.null(unm_result) && nrow(unm_result) > 0) {
      items <- c(items, list(
        section_heading("UNM Average", level = "h6"),
        p(paste0("How often students registered in any ", level_phrase,
                 "course at UNM on the same campuses came back, with fall, spring and summer classes each added together."),
          class = "text-note"),
        reactable::reactableOutput("cr_retention_unm_table")
      ))
    }

    if (length(items) == 0) return(NULL)
    info_panel(
      "Data behind the chart",
      p(
        paste0("The share of students in ", level_phrase,
               "courses who came back, for the department, the college and all of UNM, over the same terms. ",
               "Larger classes count for more. We compare courses at the same level because first-year and ",
               "graduate students come back at very different rates.")
      ),
      tagList(items),
      description = "The rates for the department, the college and UNM.",
      tone = "data"
    )
  })

  output$cr_retention_dept_table <- reactable::renderReactable({
    bmark <- cr_dept_retention_data()
    course_result <- cr_course_retention_data()
    req(!is.null(bmark), !is.null(course_result))
    n_terms_course <- sum(startsWith(names(course_result), "ret_"))
    .render_benchmark_reactable(bmark, n_terms_course)
  })

  output$cr_retention_college_table <- reactable::renderReactable({
    bmark <- cr_college_retention_data()
    course_result <- cr_course_retention_data()
    req(!is.null(bmark), !is.null(course_result))
    n_terms_course <- sum(startsWith(names(course_result), "ret_"))
    .render_benchmark_reactable(bmark, n_terms_course)
  })

  output$cr_retention_unm_table <- reactable::renderReactable({
    bmark <- cr_unm_retention_data()
    course_result <- cr_course_retention_data()
    req(!is.null(bmark), !is.null(course_result))
    n_terms_course <- sum(startsWith(names(course_result), "ret_"))
    .render_benchmark_reactable(bmark, n_terms_course)
  })

  # ── Downstream: which view is open ─────────────────────────────────────────
  # Each Downstream view runs when its subtab is open (or At a Glance, which
  # reads them all) and its question has changed, never on a hidden tab. NULL
  # when Downstream itself is not the open Course Dynamics tab.
  cr_downstream_active <- reactive({
    if (!identical(input$cr_tabs, "Downstream")) return(NULL)
    input$cr_downstream_view
  })

  # ── Later-course choices, shared by Next Courses and Prepared for It ──────
  # The views start from different students (ISSUES M52): Next Courses
  # (Later Course in code, R/modules/later-course.R) from everyone who took
  # this course; Prepared for It (Course Sequence in code) from everyone in a
  # later course, split by whether they passed this one first.
  #
  # These choices come from courses students actually took after X, within the
  # default follow-up window. Department ownership is retained only as a
  # navigation aid and for the optional rollup; it is not evidence for or
  # against a curricular sequence. Valid pathways routinely cross department
  # boundaries. The grouped labels are downstream_course_choices()
  # (R/modules/later-course.R).
  # Shared by every session (cedar_shared_result()): a course's list on a set
  # of campuses is the same for everyone, and reading it follows the whole
  # class list. Its job, and the other Downstream results', are made in
  # R/modules/later-course.R, for this page and for the build ahead at start.
  cr_downstream_tables <- list(
    registrations = cr_students, sections = data_objects[["cedar_sections"]],
    attempts = data_objects[["cedar_attempts"]], programs = data_objects[["cedar_programs"]],
    applicants = data_objects[["cedar_applicants"]], student_terms = data_objects[["cedar_student_terms"]],
    dims = data_objects[["cedar_dims"]], edges = data_objects[["cedar_edges"]])
  cr_downstream_options <- reactive({
    course <- input$cr_course
    req(course, nzchar(course))
    job <- downstream_course_options_job(
      cr_downstream_tables, cr_course_id(), if (length(input$cr_campus) > 0) input$cr_campus else NULL)
    cedar_shared_result(job$key, job$build)
  })

  # ── Prepared for It (Course Sequence in code; "Against Students Who Didn't
  # Pass It First" before 2026-11-17) ──
  # What the comparison can and cannot show sits in the header's method slot;
  # the result's "Who is being counted" panel stays separate because it
  # documents the groups and sample the selected comparison produced.

  output$cr_impact_sequence_ui <- renderUI({
    course <- input$cr_course
    if (is.null(course) || !nzchar(course))
      return(empty_state("Select a course, then click Analyze Course to view this tab."))
    dashboard_section(
      "Did Passing It First Help?",
      paste0("Of the later course's students, did those who passed ", course,
             " first do better there than those who had not, or than those taking it a second time?"),
      method = cedar_method_notes(
        start = cedar_definition_plain("course-sequence"),
        compare = "We count each student's GPA and credits up to the term before the course that put them in their group.",
        caution = c(
          "Students choose their own courses, so the two groups can differ in ways we cannot see, such as motivation, advising or how heavy their term was. This comparison does not show what the course did.",
          "You can keep both groups inside one range of high-school GPA. If the gap is still there, different preparation is less likely to explain it."),
        statistics = "course-dynamics#passed-first", definition = "course-sequence"),
      # Who they are set against is the question, not a setting: it runs as
      # soon as it changes.
      radioButtons("cr_impact_seq_compare", paste0("Set those who passed ", course, " first against"),
                   choices = c("Students with no prior pass" = "no_prior_pass",
                               "Students taking the later course a second time, after a first try that did not pass" = "second_try"),
                   selected = "no_prior_pass", inline = TRUE),
      info_panel(
        "Settings",
        fluidRow(
          column(2, numericInput("cr_impact_seq_min_n", "Min students per group:", value = COURSE_SEQUENCE_MIN_N, min = 5, max = 100)),
          column(2, numericInput("cr_impact_seq_gpa_min", "HS GPA min:", value = NA, min = 0, max = 5, step = 0.1)),
          column(2, numericInput("cr_impact_seq_gpa_max", "HS GPA max:", value = NA, min = 0, max = 5, step = 0.1)),
          column(2, numericInput("cr_impact_seq_act_min", "ACT min:", value = NA, min = 1, max = 36, step = 1)),
          column(2, numericInput("cr_impact_seq_act_max", "ACT max:", value = NA, min = 1, max = 36, step = 1)),
          column(2, br(), actionButton("cr_impact_seq_update", "Update Results", icon = icon("rotate"), class = "btn-primary"))
        ),
        tags$p(class = "text-note", "Leave the GPA and ACT boxes empty to include every student. If you fill them in, we keep only students in that range and leave out anyone with no score on file. Most students have no ACT score, so an ACT range usually removes most of both groups. Either way, the results compare students with similar high-school GPAs. Change a setting, then click Update Results."),
        description = "Unless you change it: at least 15 students in a group, and no GPA or ACT range."
      ),
      uiOutput("cr_impact_sequence_results")
    )
  })

  # Runs when Prepared for It (or At a Glance) is open and its question has
  # changed: another course, campus or later course (the choice Next Courses
  # shares, cr_later below; observers run after the server function returns,
  # so cr_later exists by then), or Update Results after a setting. A setting
  # never shown reads its default.
  cr_impact_sequence_last <- reactiveVal(NULL)
  observeEvent(list(input$cr_course, input$cr_campus), {
    cr_impact_sequence_data(NULL)
    cr_impact_sequence_short(NULL)
    cr_impact_sequence_last(NULL)
  }, ignoreInit = TRUE)

  cr_run_sequence <- function(course_y, compare_with) {
    cr_impact_sequence_data(NULL)
    cr_impact_sequence_short(NULL)
    window_value <- function(v) if (is.numeric(v) && length(v) == 1L && !is.na(v)) v else NULL
    # Shared by every session (cedar_shared_result()): one pair of courses
    # under one set of settings is compared once, by the first session to ask
    # (or ahead, at start, for the courses opened most), behind Course
    # Dynamics' own overlay, labelled for this comparison.
    job <- course_sequence_job(
      cr_downstream_tables, cr_course_id(), course_y,
      campus = if (length(input$cr_campus) > 0) input$cr_campus else NULL,
      settings = list(
        compare_with = compare_with,
        act_min    = window_value(input$cr_impact_seq_act_min),
        act_max    = window_value(input$cr_impact_seq_act_max),
        min_n      = input$cr_impact_seq_min_n %||% COURSE_SEQUENCE_MIN_N,
        hs_gpa_min = window_value(input$cr_impact_seq_gpa_min),
        hs_gpa_max = window_value(input$cr_impact_seq_gpa_max)))
    cr_impact_sequence_data(cedar_shared_result(
      job$key,
      function() cedar_with_loading(session, "cr", label = "Building the sequence comparison…",
                                    report_type = "course_sequence", {
        # Too few students in a group is an answer, said on the page; any
        # other error is a failure.
        tryCatch(job$build(), sequence_too_few = function(e) {
          cr_impact_sequence_short(c(list(course_x = cr_course_id(), course_y = course_y, compare_with = compare_with),
                                     e[c("n_treatment", "n_control", "min_n", "after_windows")]))
          NULL
        }, error = function(e) {
          cedar_notify_caught("Sequence analysis failed", e)
          NULL
        })
      })
    ))
  }

  observe({
    req(isTRUE(cr_downstream_active() %in% c("glance", "next_courses")),
        input$cr_course, nzchar(input$cr_course))
    y <- cr_later$course_y()
    req(length(y) > 0, all(nzchar(y)))
    # Who those who passed it first are set against is Next Courses' own
    # choice; At a Glance reads the comparison the page opens on.
    compare_with <- if (identical(cr_downstream_active(), "next_courses")) input$cr_impact_seq_compare %||% "no_prior_pass" else "no_prior_pass"
    key <- list(cr_course_id(), input$cr_campus, y, compare_with, cedar_click_count(input$cr_impact_seq_update))
    if (identical(key, isolate(cr_impact_sequence_last()))) return()
    cr_impact_sequence_last(key)
    isolate(cr_run_sequence(y, compare_with))
  })

  output$cr_impact_sequence_over_time <- reactable::renderReactable({
    result <- cr_impact_sequence_data()
    req(result, length(input$cr_impact_seq_term_type) > 0)
    other <- if (result$compare_with == "second_try") "Second try" else "No prior pass"
    wide <- result$by_term %>%
      dplyr::filter(term_type %in% input$cr_impact_seq_term_type) %>%
      dplyr::mutate(group = factor(group, levels = c("treatment", "control"))) %>%
      tidyr::pivot_wider(names_from = group, values_from = c(n, n_dfw, dfw_pct), names_expand = TRUE) %>%
      dplyr::arrange(term)
    # Each term's gap has its ± after it, from the two groups' counts that term.
    chance <- rate_gap_chance(wide$n_dfw_treatment, wide$n_treatment, wide$n_dfw_control, wide$n_control)$chance
    rows <- wide %>%
      dplyr::transmute(
        Term = fmt_term(term),
        first_n = dplyr::coalesce(n_treatment, 0L), first_pct = round(dfw_pct_treatment, 1),
        other_n = dplyr::coalesce(n_control, 0L), other_pct = round(dfw_pct_control, 1),
        `Gap, points` = dfw_pct_treatment - dfw_pct_control)
    names(rows)[2:5] <- c("Passed first: students", "Passed first: DFW %",
                          paste0(other, ": students"), paste0(other, ": DFW %"))
    cr_basic_reactable(rows, default_page_size = 12L, searchable = FALSE,
                       columns = list(`Gap, points` = cedar_points_coldef("Gap, points", chance = chance, minWidth = 110)))
  })

  output$cr_impact_sequence_trend_plot <- renderPlotly({
    result <- cr_impact_sequence_data()
    req(result, length(input$cr_impact_seq_term_type) > 0)
    p <- plot_course_sequence_trend(result, input$cr_impact_seq_term_type)
    req(!is.null(p))
    p
  })

  # Only why the chart is empty.
  output$cr_impact_sequence_trend_status <- renderUI({
    result <- cr_impact_sequence_data()
    req(result, length(input$cr_impact_seq_term_type) > 0)
    if (nrow(.course_sequence_trend_rows(result, input$cr_impact_seq_term_type)) == 0L) {
      tags$p(class = "text-note", paste0("No term of this type has ", result$n_min_term, " students in a group to give a rate."))
    }
  })

  # The result in Downstream's order: the answer, its change over time, the
  # breakdowns, then How Far to Trust It.
  output$cr_impact_sequence_results <- renderUI({
    result <- cr_impact_sequence_data()
    short <- cr_impact_sequence_short()
    if (is.null(result) && !is.null(short)) {
      return(empty_state(paste(course_sequence_too_few_text(short), collapse = " ")))
    }
    if (is.null(result)) return(empty_state("Choose a later course at the top of this tab; the comparison follows."))

    x <- result$course_x
    y_label <- paste(result$course_y, collapse = " or ")
    groups <- course_sequence_group_labels(result)
    second_try <- result$compare_with == "second_try"
    # Where each comparison student is described from: the later course, or
    # their first try at it.
    entry <- course_sequence_control_entry(result)
    n_fmt <- function(v) format(as.integer(v), big.mark = ",", trim = TRUE)
    rates <- course_sequence_rates(result)
    closeness <- course_sequence_closeness(result)
    pct_counts <- function(tbl, labels) {
      tbl %>% dplyr::transmute(
        !!labels[1] := as.character(.data[[names(tbl)[1]]]),
        Students = n, `Did not pass` = n_dfw, `DFW %` = round(dfw_pct, 1))
    }
    # The registrar's current GPA describes where each group stands now, after
    # both courses; it joins the balance table as description, never balanced on.
    profile <- result$group_profile
    current_gpa <- if (!is.null(profile) && "mean_current_gpa" %in% names(profile)) {
      v <- function(g) {
        x <- profile$mean_current_gpa[profile$group == g]
        if (length(x) == 0L || is.na(x)) "—" else sprintf("%.2f", x)
      }
      tibble::tibble(measure = "Current UNM GPA", value_treatment = v("treatment"),
                     value_control = v("control"), note = "Measured after both courses, so for information only")
    }

    tagList(
      dashboard_subsection(
        paste0("Passed ", x, " First, Against ", if (second_try) "a Second Try" else "Not"),
        paste0("Students at ", if (second_try) "a try" else "their first try", " at ", y_label, ", those who passed ", x,
               " first beside ", if (second_try) "those at a second try who had not" else "those who had not",
               ": how often did each group not pass it?"),
        method = cedar_method_notes(
          start = if (second_try) c(
            paste0("A student who passed ", x, " first is counted at their first try at ", y_label, "."),
            paste0("A student in the second group is counted at their second try at ", y_label, ". They did not pass the first time, and had not passed ", x, " before the second."))
            else paste0("Each student is counted once, at their first try at ", y_label, "."),
          count = paste0("We work out the share of each group who did not pass ", y_label, ". A through C and CR are passing. Every other grade, and a withdrawal after the drop deadline, is not."),
          left_out = "A try counts only if it has a grade or a late withdrawal. Courses dropped early do not count.",
          compare = cedar_plus_minus_note(),
          statistics = "course-dynamics#passed-first"),
        cedar_finding_card(
          paste0("DFW rate in ", y_label),
          cedar_compare_bars(tibble::tibble(
            label = groups,
            share = rates$pct / 100,
            text = sprintf("%.1f%% (%s of %s)", rates$pct, n_fmt(rates$dfw), n_fmt(rates$total)),
            reference = c(FALSE, TRUE))),
          # The two rates as the bars give them, treatment then control.
          local({
            read <- rate_gap_chance(rates$dfw[[1]], rates$total[[1]], rates$dfw[[2]], rates$total[[2]])
            if (!is.na(read$chance)) cedar_card_note(paste("Gap:", fmt_points(read$gap, chance = read$chance)))
          })
        ),
        # The bars give the two rates; what follows them says how alike the
        # groups were beforehand, which no chart on the page shows.
        tags$p(paste(course_sequence_headline(result)[-1], collapse = " ")),
        cedar_data_panel(
          description = paste0("Each group's results in ", y_label, ", counted."),
          cr_basic_reactable(
            cr_humanize_columns(result$outcomes %>% dplyr::mutate(
              group = .course_sequence_group_label(result, group),
              outcome = dplyr::recode(outcome, pass = "Passed", dfw = "Did not pass (DFW)"))),
            default_page_size = 10L, searchable = FALSE)
        )
      ),
      if (!is.null(closeness)) dashboard_subsection(
        "How Close Can We Get",
        paste0("The same two groups, matched step by step on more of what was known about them beforehand: how alike do they get, and what happens to the gap in ",
               y_label, "?"),
        concept = "course-dynamics.sequence-closeness",
        method = cedar_method_notes(
          start = "The two groups were different before they started. Here we compare only students who were alike, and add one more thing to match on at each step.",
          compare = tagList(
            tags$p("The steps are:"),
            tags$ol(
              tags$li("the same range of high-school GPA"),
              tags$li(paste0("also the same range of credits, taken here and brought in, when they started the course that put them in their group (", x, " for the first group, ", entry, " for the other)")),
              tags$li("also the same Pell and first-generation status"),
              tags$li("also the same range of ACT scores. Only some students have a score, so this step uses only them.")),
            tags$p(paste0("At each step we compare each student who passed ", x, " first with the students in the other group who match them, and average the results. The closest match is the last step that still includes at least half of the first group."))),
          left_out = paste0("A set of matching students needs at least ", closeness$min_band_n, " in the other group. If it has fewer, the students it would be compared with are left out. The count kept shows how many remain."),
          caution = c(
            "Still apart means the two groups differ on something by a tenth or more of the usual spread between students (0.10 standard deviations). △ is up to a quarter and ⚠ is more than that.",
            "College GPA is shown and not matched on, because most students take the first course before they have one."),
          statistics = "statistics#matching"),
        cedar_closeness_block(closeness, course_sequence_closeness_verdict(result), groups, y_label)
      ),
      dashboard_subsection(
        "Over Time",
        paste0("Has either group's DFW rate in ", y_label, " risen or fallen from one term to the next?"),
        method = cedar_method_notes(
          start = paste0("We group the same students by the term of their try at ", y_label, if (second_try) ". For the second group, that is their second try." else "."),
          count = "Each point is one group's DFW rate that term. Fall, spring and summer have their own lines.",
          left_out = paste0("A group needs at least ", result$n_min_term, " students in a term for a rate. The table still shows how many there were."),
          caution = paste0("Different students take ", y_label, " in fall and in spring. In fall, many are new students who were placed straight into it. In spring, many passed ", x, " the term before."),
          statistics = "course-dynamics#passed-first"),
        checkboxGroupInput(
          "cr_impact_seq_term_type", "Term types",
          choices = stats::setNames(unique(result$by_term$term_type),
                                    tools::toTitleCase(unique(result$by_term$term_type))),
          selected = result$main_term_type, inline = TRUE),
        plotlyOutput("cr_impact_sequence_trend_plot", height = "340px"),
        uiOutput("cr_impact_sequence_trend_status"),
        cedar_data_panel(reactable::reactableOutput("cr_impact_sequence_over_time"),
                         description = "Each term's rates and the gap between them.")
      ),
      if (second_try) dashboard_subsection(
        "Who Took It Again",
        paste0("What became of every first try at ", y_label, " that did not pass, with no pass in ", x, " before it."),
        method = cedar_method_notes(
          start = paste0("We take every student whose first try at ", y_label, " did not pass and who had not passed ", x, " before it."),
          count = paste0("We look for another try, with a grade or a late withdrawal, on the campuses you chose, through ", fmt_term(result$analysis_end_term), ". A try dropped early does not count."),
          caution = paste0("Only the students who took ", y_label, " again are in the comparison above. A student whose first try was in the last term of our records has not had time to take it again."),
          statistics = "course-dynamics#passed-first"),
        cedar_segment_figure(course_sequence_retake_parts(result),
                             description = format_course_sequence_retakes(result)[[1]], shares = TRUE)
      ) else dashboard_subsection(
        "Who Is in the Comparison Group",
        paste0("The students who had not passed ", x, ": those who tried it earlier and did not pass, and those who had not taken it before ", y_label, "."),
        method = cedar_method_notes(
          count = paste0("We divide these students by whether they had tried ", x, " in an earlier term. Trying it in the same term as ", y_label, " does not count as earlier."),
          caution = paste0("Students who never took ", x, " may have been placed past it, brought it as transfer credit, or skipped it. The records do not say which."),
          statistics = "course-dynamics#passed-first"),
        cr_basic_reactable(
          pct_counts(result$control_split %>% dplyr::mutate(prior_x = dplyr::recode(
            prior_x,
            attempted_not_passed = paste0("Attempted ", x, " earlier, did not pass"),
            no_prior_attempt = paste0("Had not taken ", x, " before"))), "Students"),
          default_page_size = 5L, searchable = FALSE)
      ),
      if (!is.null(result$by_hs_gpa_credit_band)) dashboard_subsection(
        "By High-School GPA and Credits",
        "The same outcome among students who arrived with similar high-school GPAs and had taken a similar number of credits.",
        method = cedar_method_notes(
          start = paste0("We group both sets of students by high-school GPA, and by the credits they had taken here or brought with them. We count the credits when they started the course that put them in their group: ", x, " for the first group and ", entry, " for the other."),
          count = "Credits are in steps of 30, about a year of full-time study. Students with no high-school GPA on file, or whose credits we cannot add up, have rows of their own.",
          compare = paste0("How Close Can We Get uses these rows. It counts each one by how many of the first group are in it, and uses the rows with at least ", closeness$min_band_n, " students in the other group."),
          statistics = "statistics#matching"),
        cr_basic_reactable(
          result$by_hs_gpa_credit_band %>% dplyr::transmute(
            `High-school GPA` = as.character(band),
            `Credits entering` = as.character(credit_band),
            Group = dplyr::if_else(group == "treatment", groups[[1]], groups[[2]]),
            Students = n, `Did not pass` = n_dfw, `DFW %` = round(dfw_pct, 1)),
          default_page_size = 12L, searchable = FALSE)
      ),
      downstream_trust_section(
        paste0("Who was in each group, and whether the two groups already differed as they entered the course that put them there."),
        who_counted = tagList(
          cedar_method_notes(
            count = c(
              paste0(groups[[1]], ": students who passed ", x, " and took ", y_label, " in any later term. We found ",
                     n_fmt(result$n_took_x_before_y), ", who took ", x, " from ", fmt_term(result$term_range_x[1]), " to ", fmt_term(result$term_range_x[2]), ". ",
                     if (result$n_dropped_by_programs > 0)
                       paste0(n_fmt(result$n_dropped_by_programs), " of them have no program record, so ", n_fmt(result$n_treatment), " are in the comparison.")
                     else "All of them are in the comparison."),
              paste0(groups[[2]], ": ",
                     if (second_try) paste0("students who did not pass ", y_label, " the first time and took it again, without having passed ", x, " first. ")
                     else paste0("students who took ", y_label, " and had not passed ", x, " before it. "),
                     "We found ", n_fmt(result$n_took_y_without_x), ", who took it from ", fmt_term(result$term_range_y[1]), " to ", fmt_term(result$term_range_y[2]),
                     ". ", n_fmt(result$n_control), " are in the comparison."),
              if (second_try) "We use one try for each student. A third try does not change anyone's group or result."
              else "We use each student's first try. Taking the course again does not change anyone's group or result."),
            left_out = c(
              if (result$n_missing_act_excluded > 0L) paste0(n_fmt(result$n_missing_act_excluded), " students with no ACT score, because you set an ACT range."),
              if (result$n_missing_hs_gpa_excluded > 0L) paste0(n_fmt(result$n_missing_hs_gpa_excluded), " students with no high-school GPA, because you set a GPA range.")),
            current = method_grades_through(data_objects[["cedar_edges"]]))
        ),
        cedar_alike_block(
          result$balance, groups,
          paste0("Each student's record entering the term they took ", x, " (the first group) or ", entry, " (the comparison group)."),
          described = current_gpa,
          caution = "To compare students with similar preparation, set a range of high-school GPA under Settings.")
      )
    )
  })

  # Debug outputs for Course Dynamics
  output$cr_debug_tables <- renderPrint({
    data <- course_report_data()
    if (!is.null(data) && "tables" %in% names(data)) {
      cat("Table names:\n")
      print(names(data$tables))
      cat("\nTable structures:\n")
      for(i in 1:min(3, length(data$tables))) {
        if (!is.null(data$tables[[i]])) {
          cat(paste("\n", names(data$tables)[i], ":\n"))
          print(str(data$tables[[i]]))
        }
      }
    } else {
      "No tables found"
    }
  })

  output$cr_debug_plots <- renderPrint({
    data <- course_report_data()
    if (!is.null(data) && "plots" %in% names(data)) {
      cat("Plot names:\n")
      print(names(data$plots))
      
      cat("\nSankey plots specifically:\n")
      sankey_names <- names(data$plots)[grepl("sankey_.*_plot", names(data$plots))]
      if (length(sankey_names) > 0) {
        print(sankey_names)
      } else {
        cat("NO SANKEY PLOTS FOUND\n")
      }
      
      cat("\nPlot types:\n")
      for(i in 1:min(5, length(data$plots))) {
        cat(paste("\n", names(data$plots)[i], ": ", class(data$plots[[i]])[1], "\n"))
      }
      
      # Check if course-neighbors data exists
      if ("tables" %in% names(data)) {
        cat("\nCourse-neighbors data availability:\n")
        cat("where_from exists: ", !is.null(data$tables$where_from), "\n")
        cat("where_to exists: ", !is.null(data$tables$where_to), "\n")
        if (!is.null(data$tables$where_from)) {
          cat("where_from rows: ", nrow(data$tables$where_from), "\n")
        }
        if (!is.null(data$tables$where_to)) {
          cat("where_to rows: ", nrow(data$tables$where_to), "\n")  
        }
      }
    } else {
      "No plots found"
    }
  })



  # ===========================================================================
  # Open Seats tab (Shiny module)
  # ===========================================================================
  seatfinderServer("seatfinder", data_objects[["cedar_attempts"]], cedar_sections,
                   edges = data_objects[["cedar_edges"]],
                   error_handler = handle_error)

  # ===========================================================================
  # Cancellations tab (Shiny module)
  # ===========================================================================
  cancellationsServer("cancellations", cedar_sections, error_handler = handle_error)

  # ===========================================================================
  # Low Enrollment tab (Shiny module)
  # ===========================================================================
  lowEnrollmentServer("low_enrollment", cedar_sections,
                      current_term = cedar_current_term,
                      min_days_after_start = data_objects[["cedar_edges"]]$min_days_after_start,
                      error_handler = handle_error)

  # ===========================================================================
  # Bird's Eye > DFW Rates (Shiny module); builds only while the tab is open
  # ===========================================================================
  dfwRatesServer("dfw_rates", attempts = data_objects[["cedar_attempts"]],
                 student_terms = data_objects[["cedar_student_terms"]],
                 applicants = data_objects[["cedar_applicants"]], programs = data_objects[["cedar_programs"]],
                 dims = data_objects[["cedar_dims"]],
                 edges = data_objects[["cedar_edges"]],
                 active = reactive(identical(input$main_navbar, "DFW Rates")))

  # ===========================================================================
  # Courses > Course Pairs (Shiny module); builds only while the tab is open
  # ===========================================================================
  coursePairsServer("course_pairs", attempts = data_objects[["cedar_attempts"]],
                    student_terms = data_objects[["cedar_student_terms"]],
                    applicants = data_objects[["cedar_applicants"]], programs = data_objects[["cedar_programs"]],
                    edges = data_objects[["cedar_edges"]],
                    active = reactive(identical(input$main_navbar, "Course Pairs")))

  # ===========================================================================
  # Courses > Drops (Shiny module); builds only while the tab is open
  # ===========================================================================
  dropsServer("drops", course_terms = data_objects[["cedar_course_terms"]], attempts = data_objects[["cedar_attempts"]],
              student_terms = data_objects[["cedar_student_terms"]], dims = data_objects[["cedar_dims"]],
              edges = data_objects[["cedar_edges"]], formats = CEDAR_SECTION_FORMATS,
              thresholds = cedar_regstats_thresholds,
              active = reactive(identical(input$main_navbar, "Drops")))

  # ===========================================================================
  # Bird's Eye > Course Formats (Shiny module); builds only while the tab is open
  # ===========================================================================
  courseFormatsServer("course_formats", attempts = data_objects[["cedar_attempts"]],
                      sections = data_objects[["cedar_sections"]],
                      student_terms = data_objects[["cedar_student_terms"]], dims = data_objects[["cedar_dims"]],
                      edges = data_objects[["cedar_edges"]], formats = CEDAR_SECTION_FORMATS,
                      active = reactive(identical(input$main_navbar, "Course Formats")))

  # ===========================================================================
  # Bird's Eye > Retention (Shiny module); builds only while the tab is open
  # ===========================================================================
  retentionDashboardServer("retention_dashboard", student_terms = data_objects[["cedar_student_terms"]],
                           attempts = data_objects[["cedar_attempts"]], degrees = cedar_degrees,
                           programs = data_objects[["cedar_programs"]],
                           applicants = data_objects[["cedar_applicants"]],
                           dims = data_objects[["cedar_dims"]], edges = data_objects[["cedar_edges"]],
                           active = reactive(identical(input$main_navbar, "Retention")),
                           course_dim = data_objects[["cedar_courses"]],
                           course_codes = data_objects[["cedar_course_codes"]],
                           registrations = data_objects[["cedar_registrations"]],
                           sections = data_objects[["cedar_sections"]])

  # ===========================================================================
  # Bird's Eye > Graduation (Shiny module); builds only while the tab is open
  # ===========================================================================
  graduationServer("graduation", student_terms = data_objects[["cedar_student_terms"]],
                   programs = data_objects[["cedar_programs"]], degrees = cedar_degrees,
                   terms = data_objects[["cedar_terms"]], dims = data_objects[["cedar_dims"]],
                   edges = data_objects[["cedar_edges"]],
                   active = reactive(identical(input$main_navbar, "Graduation")),
                   attempts = data_objects[["cedar_attempts"]], boards = CEDAR_DEGREE_BOARDS,
                   courses = data_objects[["cedar_courses"]],
                   course_codes = data_objects[["cedar_course_codes"]])

  # ===========================================================================
  # College (Shiny module): reads Retention's, DFW Rates' and Graduation's
  # results; builds only while the tab is open
  # ===========================================================================
  collegeServer("college", student_terms = data_objects[["cedar_student_terms"]],
                attempts = data_objects[["cedar_attempts"]], degrees = cedar_degrees,
                programs = data_objects[["cedar_programs"]], applicants = data_objects[["cedar_applicants"]],
                dims = data_objects[["cedar_dims"]], edges = data_objects[["cedar_edges"]],
                sections = data_objects[["cedar_sections"]], course_terms = data_objects[["cedar_course_terms"]],
                formats = CEDAR_SECTION_FORMATS, courses = data_objects[["cedar_courses"]],
                course_codes = data_objects[["cedar_course_codes"]],
                home_campuses = cedar_home_campuses, dfw_offers = cedar_dfw_rates_offers,
                registrations = cedar_registrations, this_term = cedar_this_term_settings,
                active = reactive(identical(input$main_navbar, "College")))

  # ===========================================================================
  # Bird's Eye > Holds (Shiny module); counts only while the tab is open
  # ===========================================================================
  holdsServer("holds", holds = data_objects[["cedar_holds"]], codes = CEDAR_HOLD_CODES,
              dims = data_objects[["cedar_dims"]],
              active = reactive(identical(input$main_navbar, "Holds")),
              leaving_tables = cedar_holds_leaving_tables)

  # ===========================================================================
  # Waitlists tab (Shiny module)
  # ===========================================================================
  waitlistServer("waitlist", cedar_registrations, session,
                 sections      = data_objects[["cedar_sections"]],
                 course_terms  = data_objects[["cedar_course_terms"]],
                 student_terms = cedar_student_terms,
                 courses       = data_objects[["cedar_courses"]])


  # ===========================================================================
  # Regstats tab (Shiny module)
  # ===========================================================================
  regstatsServer("regstats",
    students     = cedar_registrations,
    sections     = cedar_sections,
    course_flows = data_objects[["cedar_course_flows"]],
    data_summary = cedar_data_summary,
    thresholds   = cedar_regstats_thresholds,
    course_terms = data_objects[["cedar_course_terms"]]
  )

  # ===========================================================================
  # Gen Ed tab (Shiny module)
  # ===========================================================================
  genEdExploreServer("gen_ed",
    students = cedar_registrations,
    attempts = data_objects[["cedar_attempts"]],
    sections = cedar_sections,
    programs = cedar_programs,
    degrees = cedar_degrees,
    student_terms = cedar_student_terms,
    edges = data_objects[["cedar_edges"]],
    current_term = cedar_current_term,
    dims = data_objects[["cedar_dims"]]
  )

  #################################
  ##### EXPLORE YOUR UNIT DASHBOARD
  #################################

  dashboard_data <- reactiveVal(NULL)
  dashboard_loaded_key <- reactiveVal(NULL)

  dashboard_filter_key <- function(dept, campus, term) {
    dept <- if (is.null(dept) || length(dept) == 0) "" else as.character(dept[[1]])
    campus <- if (is.null(campus) || length(campus) == 0) "" else paste(sort(as.character(campus)), collapse = ",")
    term <- suppressWarnings(as.integer(term))
    term <- if (length(term) == 0 || is.na(term)) "" else as.character(term[[1]])
    paste(dept, campus, term, sep = "|")
  }

  # Dashboard color palette and table constants
  .dash_up       <- "var(--text-green)"  # green — above average / positive trend
  .dash_down     <- "var(--text-critical)"  # red   — below average / negative trend
  .dash_neu      <- "var(--text-muted)"  # grey  — neutral / no trend
  .dash_max_rows <- 8L         # max rows shown per course table

  # Render a single trend line: "1yr: ↑ 12%" with the arrow colored
  trend_line <- function(period_label, pct) {
    if (is.na(pct)) return(tags$span(
      style = "color: var(--text-muted); white-space: nowrap;",
      paste0(period_label, ": —")
    ))
    color <- if (pct > 0) .dash_up else if (pct < 0) .dash_down else .dash_neu
    arrow <- if (pct > 0) "↑" else if (pct < 0) "↓" else "→"
    tags$span(
      style = "white-space: nowrap;",
      tags$span(class = "text-muted", paste0(period_label, ": ")),
      tags$span(style = paste0("color: ", color, "; font-weight: 600;"),
                paste0(arrow, " ", abs(pct), "%"))
    )
  }

  # Filter department choices to only depts with sections at the selected campus(es).
  # When no campus is selected, show all departments.
  # ignoreInit = TRUE: .dept_choices is already pre-filtered to the default ABQ+EA
  # campuses in ui.R, so an on-init update is a no-op that still triggers a
  # selectize round-trip, which briefly emits value="" and blanks the dashboard.
  observeEvent(input$dashboard_campus, {
    campus <- input$dashboard_campus
    if (is.null(campus) || length(campus) == 0) {
      choices <- c("Select a department..." = "", .dept_choices)
    } else {
      depts_at_campus <- sort(unique(cedar_sections$department[
        !is.na(cedar_sections$department) &
        cedar_sections$department != "" &
        cedar_sections$campus %in% campus
      ]))
      # Filter .dept_choices to those present at the selected campus
      filtered <- .dept_choices[.dept_choices %in% depts_at_campus]
      choices <- c("Select a department..." = "", filtered)
    }
    # Preserve the user's current dept selection when updating choices.
    # Passing only choices (no selected) can still cause selectize.js to briefly
    # fire inputchanged with value="" during the widget update, which triggers the
    # data-loading observer, sets dashboard_data(NULL), and blanks the dashboard.
    # Explicitly re-passing the current selection prevents this. Use isolate() to
    # avoid adding input$dashboard_dept as a reactive dependency of this observer.
    # Only set selected if the current dept is still valid in the new choices;
    # if the campus changed and the dept is gone, let selectize.js deselect naturally.
    current_dept <- isolate(input$dashboard_dept)
    if (!is.null(current_dept) && nchar(current_dept) > 0 &&
        current_dept %in% unname(choices)) {
      updateSelectizeInput(session, "dashboard_dept", choices = choices,
                           selected = current_dept)
    } else {
      updateSelectizeInput(session, "dashboard_dept", choices = choices)
    }
  }, ignoreInit = TRUE)

  # Load dashboard data on demand — the user picks campus, department, and term,
  # then clicks "Gather Data" (input$dashboard_button). No auto-fire on selection
  # change: nothing loads until the button is pressed, so the term choice is
  # applied together with campus/dept in a single pass.
  dashboard_run <- cedar_run_trigger(input, session, "dashboard_button", "Dept Dashboard")
  observeEvent(dashboard_run(), {
    dept   <- input$dashboard_dept
    campus <- input$dashboard_campus
    term   <- suppressWarnings(as.integer(input$dashboard_term))
    request_key <- dashboard_filter_key(dept, campus, term)

    # Guard: without a department there is nothing to build. Clear the overlay
    # (a button click always raises it) and prompt rather than hanging.
    if (is.null(dept) || dept == "") {
      dashboard_data(NULL)
      dashboard_loaded_key(NULL)
      signal_load_complete(session, "dashboard")
      showNotification("Select a department first.", type = "warning", duration = 4)
      return()
    }

    log_data_filter(session, "dashboard_dept", dept)
    log_report_generation(session, "dept_dashboard", list(
      dept_code = dept,
      campus = campus,
      term = term
    ))
    dashboard_data(NULL)
    dashboard_loaded_key(NULL)

    timer <- start_report_timer("dept_dashboard", list(dept_code = dept, term = term))

    tryCatch({
      campus_val <- if (is.null(campus) || length(campus) == 0) NULL else campus
      term_val   <- if (length(term) == 0 || is.na(term)) NULL else term
      opt <- list(dept_code = dept, campus = campus_val, term = term_val, shiny = TRUE)
      cached <- load_dept_dashboard_cache(opt, data_objects)
      if (!is.null(cached)) {
        d <- cached
        duration_sec <- end_report_timer(timer, cached = TRUE, result = d)
      } else {
        d <- create_dept_dashboard_data(data_objects, opt)
        save_dept_dashboard_cache(opt, d, data_objects)
        duration_sec <- end_report_timer(timer, cached = FALSE, result = d)
      }
      # DEBUG: uncomment to diagnose false-positive "new this term" courses
      # course_history <- get_dept_course_enrl_history(data_objects[["cedar_sections"]], d$dept_code)
      # diagnose_new_this_term(course_history, if (exists("cedar_current_term")) cedar_current_term else max(course_history$term))
      dashboard_data(d)
      dashboard_loaded_key(request_key)
      signal_load_complete(session, "dashboard", duration_sec = duration_sec,
                           cached = !is.null(cached))
    }, error = function(e) {
      tryCatch(end_report_timer(timer, success = FALSE, error = e),
               error = function(e2) NULL)
      dashboard_loaded_key(NULL)
      signal_load_complete(session, "dashboard", error = TRUE)
      showNotification(paste("Dashboard error:", conditionMessage(e)), type = "error", duration = 5)
      message("[server.R] Dashboard error: ", conditionMessage(e))
    })
  })

  # Subject selector — populated from cedar_sections for the selected dept
  # Subject dropdown removed: dashboard now only uses campus and department selectors

  # The selected department's codes (dept_codes_scope()), as a stripe.
  dept_scope_info_ui <- function(dept, time_facts = NULL, time_meaning = NULL) {
    filter_scope_stripe(dept_codes_scope(dept, time_facts = time_facts, time_meaning = time_meaning))
  }

  deptTrendsServer(
    "dept_trends",
    data_objects = data_objects,
    dept_choices = .dept_choices,
    current_term = cedar_current_term,
    error_handler = handle_error,
    scope_info_ui = dept_scope_info_ui,
    dfw_password = dfw_password,
    boards = CEDAR_DEGREE_BOARDS
  )

  # TRUE only when dashboard_data() was produced by the filters currently on
  # screen. Changing any filter invalidates it until Gather Data runs again.
  # Single definition so the scope strip and the content panel can never
  # disagree about whether the dashboard is showing real results.
  dashboard_data_is_current <- reactive({
    loaded_key <- dashboard_loaded_key()
    current_key <- dashboard_filter_key(input$dashboard_dept, input$dashboard_campus, input$dashboard_term)
    !is.null(dashboard_data()) && !is.null(loaded_key) && identical(loaded_key, current_key)
  })

  # Scope strip stays hidden until Gather Data has actually returned results.
  # It used to appear the moment a department was picked, which read as "the
  # page is loading" when in fact nothing had been requested yet.
  output$dashboard_program_info <- renderUI({
    req(dashboard_data_is_current())
    dept <- input$dashboard_dept
    req(dept, dept != "")
    dept_scope_info_ui(dept)
  })

  output$dashboard_has_loaded_data <- renderText({
    if (dashboard_data_is_current()) "true" else "false"
  })
  outputOptions(output, "dashboard_has_loaded_data", suspendWhenHidden = FALSE)

  # Headcount stat cards — count alone (no arrow), then 6yr and 3yr pct trends.
  # When a subject is selected, show current-term enrollment summary for that subject
  # instead of the multi-year headcount cards.
  output$dashboard_headcount_cards <- renderUI({
    subj <- input$dashboard_subject

    # Subject mode: quick stats from cedar_sections for the selected subject
    if (!is.null(subj) && nchar(subj) > 0) {
      ct    <- if (exists("cedar_current_term")) cedar_current_term else NA_integer_
      stats <- get_subject_current_stats(cedar_sections, subj, ct)

      return(cedar_card_row(
        compact = TRUE,
        cedar_stat_card(stats$total_enrl, paste0(subj, " enrolled (current term)")),
        cedar_stat_card(stats$n_sections, paste0(subj, " sections (current term)"))
      ))
    }

    # Department mode: normal multi-year headcount summary cards
    d <- dashboard_data()
    req(d)

    hc <- d$headcount_summary
    if (is.null(hc) || nrow(hc) == 0) return(NULL)

    # A level's total is the card its programs are read against; a program's
    # card under it is the quieter one.
    make_card <- function(label, count, pct_1yr, pct_3yr, pct_6yr, transparent = FALSE) {
      cedar_stat_card(
        count, label,
        div(class = "dept-headcount-trends",
            trend_line("1yr", pct_1yr),
            trend_line("3yr", pct_3yr),
            trend_line("6yr", pct_6yr)),
        tone = if (transparent) "part" else "reference"
      )
    }

    render_tier_row <- function(tier_label) {
      tier_rows <- hc %>%
        dplyr::filter(tier == tier_label) %>%
        dplyr::filter(is_total | current_count > 0)

      cards <- lapply(seq_len(nrow(tier_rows)), function(i) {
        row <- tier_rows[i, ]
        make_card(
          row$group, row$current_count,
          row$pct_change_1yr, row$pct_change_3yr, row$pct_change_6yr,
          transparent = !isTRUE(row$is_total)
        )
      })
      cedar_card_row(compact = TRUE, cards)
    }

    tagList(
      render_tier_row("undergrad"),
      render_tier_row("grad")
    )
  })

  # What the cards count, in the Headcount tab's words. It sits in the Students
  # section's collapsed method panel, not under the cards (ISSUES M43).
  output$dashboard_headcount_scope <- renderUI({
    d <- dashboard_data()
    req(d)
    headcount_scope_bar(describe_headcount_scope(
      d$headcount_scope, cedar_in_progress_terms(data_objects[["cedar_edges"]])$term))
  })
  # Rendered while the panel is closed, so opening it never shows an empty box.
  outputOptions(output, "dashboard_headcount_scope", suspendWhenHidden = FALSE)

  # Headcount sparkline (native plotly, so dark mode recolours it).
  # Hidden when a subject is selected (sparklines show dept-level trends, not subject).
  output$dashboard_headcount_sparkline <- plotly::renderPlotly({
    subj <- input$dashboard_subject
    if (!is.null(subj) && nchar(subj) > 0) return(NULL)
    d <- dashboard_data()
    req(d)
    req(d$headcount_series)
    fig <- make_headcount_sparklines(d$headcount_series)
    req(fig)
    fig
  })

  output$dashboard_credit_hour_shifts <- renderUI({
    d <- dashboard_data()
    req(d)
    shifts <- d$credit_hour_shifts
    if (is.null(shifts) || nrow(shifts) == 0) {
      return(p(
        "No course level is far from its usual credit hours this term.",
        class = "cedar-dashboard-empty-note"
      ))
    }

    fmt_ch <- function(x) {
      ifelse(is.na(x), "-", scales::comma(round(x)))
    }
    fmt_diff <- function(diff, pct) {
      if (is.na(diff)) return("-")
      sign_chr <- if (diff > 0) "+" else ""
      pct_txt <- if (!is.na(pct)) paste0(" (", sign_chr, sprintf("%.1f", pct), "%)") else ""
      paste0(sign_chr, scales::comma(round(diff)), pct_txt)
    }
    diff_color <- function(x) {
      ifelse(is.na(x), "var(--text-muted)", ifelse(x > 0, "var(--text-warning)", "var(--text-green)"))
    }
    cell_left <- "padding: 4px 10px 4px 0; font-weight: 600;"
    cell_num <- "padding: 4px 10px; text-align: right; white-space: nowrap;"

    rows <- lapply(seq_len(nrow(shifts)), function(i) {
      r <- shifts[i, ]
      tags$tr(
        tags$td(style = cell_left, r$level),
        tags$td(style = cell_num,
                fmt_ch(r$current_credit_hours)),
        tags$td(style = paste0(cell_num, " color: var(--text-muted);"),
                fmt_ch(r$hist_avg_credit_hours)),
        tags$td(
          style = paste0(
            "padding: 4px 0 4px 10px; text-align: right; white-space: nowrap;",
            " font-weight: 700; color: ", diff_color(r$diff), ";"
          ),
          fmt_diff(r$diff, r$pct_diff)
        )
      )
    })

    tags$table(
      class = "table table-sm",
      style = "font-size: 0.84em; margin-bottom: 0;",
      tags$thead(tags$tr(
        tags$th("Level"),
        tags$th(style = "text-align: right;", "Current SCH"),
        tags$th(style = "text-align: right;", "Recent Norm"),
        tags$th(style = "text-align: right;", "Difference")
      )),
      tags$tbody(rows)
    )
  })

  output$dashboard_composition_shifts <- renderUI({
    d <- dashboard_data()
    req(d)
    shifts <- d$composition_shifts
    if (is.null(shifts) || nrow(shifts) == 0) {
      return(p(
        "No group's share of the students is far from its usual share this term.",
        class = "text-hint"
      ))
    }

    fmt_share <- function(x) ifelse(is.na(x), "-", paste0(round(x, 1), "%"))
    fmt_diff <- function(x) {
      ifelse(
        is.na(x), "-",
        paste0(ifelse(x > 0, "+", ""), round(x, 1), " pts")
      )
    }
    diff_color <- function(x) {
      ifelse(is.na(x), "var(--text-muted)", ifelse(x > 0, "var(--text-warning)", "var(--text-green)"))
    }
    cell_signal <- "padding: 4px 10px 4px 0; font-weight: 600; white-space: nowrap;"
    cell_text <- "padding: 4px 10px; color: var(--text-secondary);"
    cell_num <- "padding: 4px 10px; text-align: right; white-space: nowrap;"

    rows <- lapply(seq_len(min(nrow(shifts), 10L)), function(i) {
      r <- shifts[i, ]
      tags$tr(
        tags$td(style = cell_signal, r$signal),
        tags$td(style = cell_text, r$group),
        tags$td(style = paste0(cell_text, " color: var(--table-text);"), r$category),
        tags$td(style = cell_num,
                fmt_share(r$current_share)),
        tags$td(style = paste0(cell_num, " color: var(--text-muted);"),
                fmt_share(r$hist_avg_share)),
        tags$td(
          style = paste0(
            "padding: 4px 0 4px 10px; text-align: right; white-space: nowrap;",
            " font-weight: 700; color: ", diff_color(r$diff_pp), ";"
          ),
          fmt_diff(r$diff_pp)
        )
      )
    })

    tagList(
      tags$table(
        class = "table table-sm",
        style = "font-size: 0.84em; margin-bottom: 0;",
        tags$thead(tags$tr(
          tags$th("Signal"),
          tags$th("Group"),
          tags$th("Category"),
          tags$th(style = "text-align: right;", "Current"),
          tags$th(style = "text-align: right;", "Recent Norm"),
          tags$th(style = "text-align: right;", "Difference")
        )),
        tags$tbody(rows)
      )
    )
  })

  # Helper: format an enrollment diff as "↑34% (+12)" or "↓8% (−5)"
  fmt_enrl_diff <- function(diff, pct) {
    if (is.na(diff)) return("")
    arrow_chr <- if (diff > 0) "↑" else if (diff < 0) "↓" else "→"
    sign_chr  <- if (diff >= 0) "+" else "−"
    count_str <- paste0(" (", sign_chr, abs(diff), ")")
    if (!is.na(pct)) paste0(arrow_chr, abs(pct), "%", count_str) else paste0(sign_chr, abs(diff))
  }

  fmt_enrl_avg_context <- function(r) {
    label <- if ("hist_window_label" %in% names(r) && !is.na(r$hist_window_label)) {
      r$hist_window_label
    } else {
      "avg"
    }
    paste0(label, " ", round(r$hist_avg_enrl, 0))
  }

  # Current enrollment vs historical avg — above average
  # Helper: build a <table class="table table-sm"> from a list of tags$tr() items.
  # Each column gets a td_style vector element. empty_msg shown when rows is empty.
  .make_dashboard_table <- function(rows, empty_msg = "No data available.") {
    if (length(rows) == 0)
      return(p(empty_msg, style = "color: var(--text-muted); font-size: 0.85em;"))
    tags$table(
      class = "table table-sm",
      style = "font-size: 0.82em; margin-bottom: 0;",
      lapply(rows, identity)
    )
  }

  # Campus tag for dashboard course rows. Course history is per-campus (campuses
  # are never merged), so in an "all campuses" view the same course can appear
  # once per campus — tag the rows whenever a table spans more than one campus.
  .campus_suffix <- function(r, x) {
    if (!"campus" %in% names(x) || dplyr::n_distinct(x$campus) <= 1) return("")
    paste0(" (", r$campus, ")")
  }

  # Render a standard dashboard course table, capping at max_rows (default: .dash_max_rows).
  # Pass max_rows = Inf to render all rows without a cap.
  # row_fn(i, data) should return a tags$tr() for row i.
  # With show_rest = TRUE the rows past max_rows are kept, one click away under
  # a "Show N more" line, instead of dropped or listed in full (ISSUES M48).
  .render_course_table <- function(data, row_fn, empty_msg = "No courses to display",
                                   max_rows = .dash_max_rows, show_rest = FALSE) {
    if (is.null(data) || nrow(data) == 0) {
      return(p(empty_msg, class = "cedar-dashboard-empty-note"))
    }
    shown <- seq_len(min(max_rows, nrow(data)))
    head_table <- .make_dashboard_table(lapply(shown, function(i) row_fn(i, data)))
    if (!show_rest || nrow(data) <= max_rows) return(head_table)
    rest <- setdiff(seq_len(nrow(data)), shown)
    tagList(
      head_table,
      tags$details(
        class = "cedar-more-rows",
        tags$summary(sprintf("Show %d more", length(rest))),
        .make_dashboard_table(lapply(rest, function(i) row_fn(i, data)))
      )
    )
  }

  output$dashboard_above_avg_courses <- renderUI({
    d <- dashboard_data(); req(d)
    .render_course_table(d$current_enrl_vs_avg$above,
                         empty_msg = "No courses running above their historical average.",
                         function(i, x) {
      r        <- x[i, ]
      diff_str <- fmt_enrl_diff(r$diff, r$pct_diff)
      tags$tr(
        tags$td(style = "padding: 2px 6px 2px 0; font-weight: 600; white-space: nowrap;",
                paste0(r$subject_course, .campus_suffix(r, x))),
        tags$td(style = "padding: 2px 4px; color: var(--text-secondary);", r$course_title),
        tags$td(style = "padding: 2px 4px; text-align: right; white-space: nowrap;",
                paste0(r$total_enrl, " enrolled")),
        tags$td(style = paste0("padding: 2px 0 2px 6px; text-align: right; white-space: nowrap; color: ", .dash_up, ";"),
                paste0(diff_str, " vs ", fmt_enrl_avg_context(r)))
      )
    })
  })

  # Current enrollment vs historical avg — below average
  output$dashboard_below_avg_courses <- renderUI({
    d <- dashboard_data(); req(d)
    .render_course_table(d$current_enrl_vs_avg$below,
                         empty_msg = "No courses running below their historical average.",
                         function(i, x) {
      r        <- x[i, ]
      diff_str <- fmt_enrl_diff(r$diff, r$pct_diff)
      tags$tr(
        tags$td(style = "padding: 2px 6px 2px 0; font-weight: 600; white-space: nowrap;",
                paste0(r$subject_course, .campus_suffix(r, x))),
        tags$td(style = "padding: 2px 4px; color: var(--text-secondary);", r$course_title),
        tags$td(style = "padding: 2px 4px; text-align: right; white-space: nowrap;",
                paste0(r$total_enrl, " enrolled")),
        tags$td(style = paste0("padding: 2px 0 2px 6px; text-align: right; white-space: nowrap; color: ", .dash_down, ";"),
                paste0(diff_str, " vs ", fmt_enrl_avg_context(r)))
      )
    })
  })

  output$dashboard_high_waitlist_scope <- renderUI({
    d <- dashboard_data(); req(d)
    source <- d$enrollment_flags$waitlist_info$source %||% "unknown"
    if (identical(source, "classlist_true_demand")) {
      return(cedar_definition_panel("waitlist", "What this dashboard counts"))
    }
    info_panel(
      "These waitlist numbers come from the schedule and may not match the Waitlists page",
      tags$p("We could not count the waitlisted students one by one for this table, so it uses the waitlist total on the schedule. That total can include students who are already registered in another section."),
      tone = "warning"
    )
  })

  output$dashboard_high_waitlist_table <- reactable::renderReactable({
    d <- dashboard_data(); req(d)
    flags <- d$enrollment_flags$high_waitlist

    make_waitlist_course_overview_reactable(
      flags,
      empty_msg = "No selected-term courses with waitlists.",
      include_supply = FALSE,
      include_hist_terms = FALSE,
      include_scope = FALSE,
      searchable = TRUE,
      defaultPageSize = 10,
      showPageSizeOptions = TRUE,
      pageSizeOptions = c(10, 25, 50)
    )
  })

  output$dashboard_early_drop_watch <- renderUI({
    d <- dashboard_data(); req(d)
    flags <- format_dashboard_early_drop_watch(d$regstats_flags)
    .render_course_table(flags,
                         empty_msg = "No selected-term courses with elevated early drops under dashboard thresholds.",
                         function(i, x) {
      r <- x[i, ]
      # Two lines per figure: the count, then its rate. "Usual" is the
      # course's own history, the comparison the watch is built on.
      diff_txt <- if (!is.na(r$diff)) paste0("+", r$diff, " drops") else ""
      rate_txt <- if (!is.na(r$drop_rate)) sprintf("rate %.1f%%", 100 * r$drop_rate) else "rate unknown"
      hist_rate_txt <- if (!is.na(r$hist_rate)) sprintf("%.1f%%", 100 * r$hist_rate) else "unknown"
      rate_diff_txt <- if (!is.na(r$rate_diff_pp)) sprintf("%+.1f pts", r$rate_diff_pp) else ""
      tags$tr(
        tags$td(style = "padding: 2px 6px 2px 0; font-weight: 600; white-space: nowrap;",
                paste0(r$subject_course, .campus_suffix(r, x))),
        tags$td(style = "padding: 2px 4px; color: var(--text-secondary);", r$course_title),
        tags$td(style = "padding: 2px 4px; text-align: right; white-space: nowrap;",
                paste0(r$drop_early, " early drops"), tags$br(),
                tags$small(style = "color:var(--text-muted);", rate_txt)),
        tags$td(style = "padding: 2px 4px; text-align: right; white-space: nowrap; color: var(--text-muted);",
                paste0("usually ", r$hist_avg), tags$br(),
                tags$small(paste0("usual rate ", hist_rate_txt))),
        tags$td(style = paste0("padding: 2px 0 2px 6px; text-align: right; white-space: nowrap; color: ", .dash_down, ";"),
                diff_txt, tags$br(), tags$small(rate_diff_txt))
      )
    })
  })

  output$dashboard_late_drop_watch <- renderUI({
    d <- dashboard_data(); req(d)
    flags <- format_dashboard_late_drop_watch(d$regstats_flags)
    .render_course_table(flags,
                         empty_msg = "No selected-term courses with elevated late drops under dashboard thresholds.",
                         function(i, x) {
      r <- x[i, ]
      # Two lines per figure: the count, then its rate. "Usual" is the
      # course's own history, the comparison the watch is built on.
      diff_txt <- if (!is.na(r$diff)) paste0("+", r$diff, " drops") else ""
      rate_txt <- if (!is.na(r$drop_rate)) sprintf("rate %.1f%%", 100 * r$drop_rate) else "rate unknown"
      hist_rate_txt <- if (!is.na(r$hist_rate)) sprintf("%.1f%%", 100 * r$hist_rate) else "unknown"
      rate_diff_txt <- if (!is.na(r$rate_diff_pp)) sprintf("%+.1f pts", r$rate_diff_pp) else ""
      tags$tr(
        tags$td(style = "padding: 2px 6px 2px 0; font-weight: 600; white-space: nowrap;",
                paste0(r$subject_course, .campus_suffix(r, x))),
        tags$td(style = "padding: 2px 4px; color: var(--text-secondary);", r$course_title),
        tags$td(style = "padding: 2px 4px; text-align: right; white-space: nowrap;",
                paste0(r$drop_late, " late drops"), tags$br(),
                tags$small(style = "color:var(--text-muted);", rate_txt)),
        tags$td(style = "padding: 2px 4px; text-align: right; white-space: nowrap; color: var(--text-muted);",
                paste0("usually ", r$hist_avg), tags$br(),
                tags$small(paste0("usual rate ", hist_rate_txt))),
        tags$td(style = paste0("padding: 2px 0 2px 6px; text-align: right; white-space: nowrap; color: ", .dash_down, ";"),
                diff_txt, tags$br(), tags$small(rate_diff_txt))
      )
    })
  })

  output$dashboard_low_enrollment_review_summary <- renderUI({
    d <- dashboard_data(); req(d)
    flags <- d$enrollment_flags$low_enrollment
    if (is.null(flags) || nrow(flags) == 0) {
      return(p("No selected-term sections are under the low-enrollment thresholds.",
               class = "text-hint"))
    }
    NULL
  })

  output$dashboard_low_enrollment_review_table <- reactable::renderReactable({
    d <- dashboard_data(); req(d)
    flags <- d$enrollment_flags$low_enrollment
    display <- format_dashboard_low_enrollment_review(flags)

    if (nrow(display) == 0) {
      return(reactable::reactable(
        tibble(Message = "No selected-term sections are under the low-enrollment thresholds."),
        columns = list(Message = reactable::colDef(minWidth = 280)),
        pagination = FALSE,
        theme = cedar_tbl_theme
      ))
    }

    header_nowrap <- list(whiteSpace = "nowrap")
    header_wrap <- list(whiteSpace = "normal", lineHeight = "1.1")
    priority_badge <- function(value) {
      cfg <- switch(as.character(value),
        Critical = list(bg = "var(--alert-critical-bg)", fg = "var(--text-critical)"),
        Warning  = list(bg = "var(--alert-warning-bg)",  fg = "var(--text-warning)"),
        Watch    = list(bg = "var(--alert-info-bg)",     fg = "var(--bs-info-text-emphasis)"),
        Buffer   = list(bg = "var(--alert-success-bg)",  fg = "var(--text-green)"),
        list(bg = "var(--alert-neutral-bg)", fg = "var(--text-secondary)")
      )
      htmltools::span(
        style = paste0(
          "display:inline-block;border-radius:8px;padding:1px 7px;",
          "font-size:0.78em;font-weight:700;white-space:nowrap;",
          "background:", cfg$bg, ";color:", cfg$fg, ";"
        ),
        value
      )
    }
    row_style <- function(index) {
      rank <- display$.priority_rank[index]
      if (identical(rank, 1L)) {
        list(background = "var(--alert-critical-bg)", borderLeft = "3px solid var(--text-critical)")
      } else if (identical(rank, 2L)) {
        list(background = "var(--alert-warning-bg)", borderLeft = "3px solid var(--status-warning)")
      } else if (identical(rank, 3L)) {
        list(background = "var(--alert-info-bg)", borderLeft = "3px solid var(--status-info)")
      } else {
        list(background = "var(--alert-success-bg)", borderLeft = "3px solid var(--status-success)")
      }
    }
    enrl_style <- function(value) {
      if (is.na(value)) return(NULL)
      if (value < 6) list(fontWeight = "700", color = "var(--text-critical)")
      else if (value < 10) list(fontWeight = "700", color = "var(--text-warning)")
      else list(fontWeight = "600")
    }
    # Recent History has no fixed length, so it wraps within its column
    # rather than clipping at the table's edge (ISSUES M48).

    reactable::reactable(
      display,
      columns = list(
        campus = reactable::colDef(name = "Campus", minWidth = 76, maxWidth = 86, headerStyle = header_nowrap),
        course = reactable::colDef(name = "Course", minWidth = 112, maxWidth = 130, headerStyle = header_nowrap),
        section = reactable::colDef(name = "S#", width = 40, align = "center", headerStyle = header_nowrap),
        title = reactable::colDef(name = "Title", minWidth = 260, headerStyle = header_nowrap),
        sections = reactable::colDef(name = "Sects", width = 58, align = "right", headerStyle = header_nowrap),
        level = reactable::colDef(show = FALSE),
        enrolled = reactable::colDef(name = "Sect Enrl", width = 78, align = "right", style = enrl_style, headerStyle = header_wrap),
        course_total = reactable::colDef(name = "Total Enrl", width = 68, align = "right", headerStyle = header_wrap),
        threshold = reactable::colDef(name = "Target", minWidth = 66, maxWidth = 78, align = "right", headerStyle = header_nowrap),
        priority = reactable::colDef(name = "Priority", minWidth = 84, maxWidth = 96, cell = priority_badge, headerStyle = header_nowrap),
        repeated = reactable::colDef(name = "Rpt", minWidth = 54, maxWidth = 62, align = "center", headerStyle = header_nowrap),
        recent_history = reactable::colDef(name = "Recent History", minWidth = 180, style = list(whiteSpace = "normal"), headerStyle = header_nowrap),
        .priority_rank = reactable::colDef(show = FALSE)
      ),
      defaultSorted = list(.priority_rank = "asc", enrolled = "asc"),
      defaultPageSize = 12,
      striped = TRUE,
      highlight = TRUE,
      rowStyle = row_style,
      searchable = TRUE,
      theme = cedar_tbl_theme
    )
  })

  # New this term — T: topics courses also show slot average across all prior T: offerings
  output$dashboard_new_courses <- renderUI({
    d <- dashboard_data(); req(d)
    .render_course_table(d$new_this_term,
                         empty_msg = "No new courses found for this term.",
                         show_rest = TRUE,
                         function(i, x) {
      r        <- x[i, ]
      has_slot <- !is.na(r$slot_avg_enrl)
      slot_txt <- if (has_slot)
        paste0("slot avg: ", r$slot_avg_enrl, " (", r$n_slot_prior, " prior topics)")
        else ""
      tags$tr(
        tags$td(style = "padding: 2px 6px 2px 0; font-weight: 600; white-space: nowrap;",
                paste0(r$subject_course, .campus_suffix(r, x))),
        tags$td(style = "padding: 2px 4px; color: var(--text-secondary);", r$course_title),
        tags$td(style = "padding: 2px 4px; text-align: right; white-space: nowrap; color: var(--link-color);",
                paste0(r$total_enrl, " enrolled")),
        tags$td(style = "padding: 2px 0 2px 6px; text-align: right; white-space: nowrap; color: var(--text-muted);",
                slot_txt)
      )
    })
  })

  # Missing from two years ago — shows last 3 prior appearances with enrollment
  output$dashboard_dormant_courses <- renderUI({
    d <- dashboard_data(); req(d)
    .render_course_table(d$missing_from_earlier,
                         empty_msg = "No courses missing vs. two years ago.",
                         show_rest = TRUE,
                         function(i, x) {
      r        <- x[i, ]
      hist_txt <- if (!is.na(r$recent_history)) r$recent_history else paste0("last seen: ", r$prior_enrl)
      tags$tr(
        tags$td(style = "padding: 2px 6px 2px 0; font-weight: 600; white-space: nowrap;",
                paste0(r$subject_course, .campus_suffix(r, x))),
        tags$td(style = "padding: 2px 4px; color: var(--text-secondary);", r$course_title),
        tags$td(style = "padding: 2px 0 2px 6px; text-align: right; white-space: nowrap; color: var(--text-muted);",
                hist_txt)
      )
    })
  })

  # Recurring topics courses running this term
  output$dashboard_repeated_topics <- renderUI({
    d <- dashboard_data(); req(d)
    .render_course_table(d$repeated_topics,
                         empty_msg = "No recurring topics courses this term.",
                         show_rest = TRUE,
                         function(i, x) {
      r <- x[i, ]
      hist_txt <- if (!is.null(r$recent_history) && !is.na(r$recent_history))
        r$recent_history else paste0("avg ", r$avg_prior_enrl)
      tags$tr(
        tags$td(style = "padding: 2px 6px 2px 0; font-weight: 600; white-space: nowrap;",
                paste0(r$subject_course, .campus_suffix(r, x))),
        tags$td(style = "padding: 2px 4px; color: var(--text-secondary);", r$course_title),
        tags$td(style = "padding: 2px 4px; text-align: right; white-space: nowrap;",
                paste0(r$total_enrl, " enrolled")),
        tags$td(style = "padding: 2px 0 2px 6px; text-align: right; white-space: nowrap; color: var(--text-muted);",
                hist_txt)
      )
    })
  })


  ##############################
  ##### DEPARTMENT TRENDS #####
  ##############################

  # Dept Trends is implemented in R/modules/dept-trends.R.

  #########################
  ##### DATA & USAGE TAB #####
  #########################

  .admin_reactable <- function(d, columns = list(), page_size = 15L,
                               searchable = TRUE, pagination = TRUE,
                               default_sorted = NULL) {
    if (is.null(d)) d <- data.frame(Message = "No data available")
    d <- as.data.frame(d, stringsAsFactors = FALSE)
    numeric_cols <- names(d)[vapply(d, is.numeric, logical(1))]
    default_columns <- stats::setNames(
      lapply(names(d), function(col) {
        if (col %in% numeric_cols) {
          reactable::colDef(
            align = "right",
            format = reactable::colFormat(separators = TRUE, digits = 1)
          )
        } else {
          reactable::colDef(minWidth = if (col %in% c("Details", "Summary")) 260 else 110)
        }
      }),
      names(d)
    )
    reactable::reactable(
      d,
      theme               = cedar_tbl_theme,
      striped             = TRUE,
      highlight           = TRUE,
      compact             = TRUE,
      searchable          = searchable,
      pagination          = pagination,
      defaultPageSize     = page_size,
      showPageSizeOptions = pagination,
      pageSizeOptions     = c(10, 15, 25, 50, 100),
      defaultSorted       = default_sorted,
      columns             = utils::modifyList(default_columns, columns)[names(d)]
    )
  }

  .admin_humanize_columns <- function(d) {
    if (is.null(d)) return(d)
    label_lookup <- c(
      issue_type = "Issue Type",
      severity = "Severity",
      review_status = "Review Status",
      program_code = "Program Code",
      major_code = "Major Code",
      college_code = "College Code",
      dept_code = "Dept Code",
      degree_level = "Degree Level",
      program_type = "Program Type",
      canonical_code = "Canonical Code",
      subject_code = "Subject Code",
      dept_name = "Dept Name",
      details = "Details",
      # tools::toTitleCase() leaves "where" lowercase, so a column definition
      # keyed "Where" silently never matched.
      where = "Where",
      # What CEDAR reports a program or subject under now -- not something to edit.
      reported_today = "Reported Today As",
      banner_code = "Banner Code"
    )
    labels <- unname(label_lookup[names(d)])
    missing_labels <- is.na(labels)
    labels[missing_labels] <- tools::toTitleCase(gsub("_", " ", names(d)[missing_labels]))
    names(d) <- labels
    d
  }

  # ── Tab 1: Data Summary (uses pre-computed data from global.R) ────────────
  # Freshness and version are embedded as static HTML by dataStatusUI().
  # ── Tab 2: Mapping Transparency ───────────────────────────────────────
  # Startup exclusions PLUS the runtime screens. Regenerating program_map.qs no
  # longer stops on an unmapped code -- a handful of them must not block a data
  # refresh the whole app depends on -- so this page is where they have to be
  # seen instead. The screens also catch what a clean regenerate cannot: a
  # program that reached the dept_code identity fallback is mapped as far as the
  # map is concerned, and names a department that does not exist.
  .mapping_issues <- reactive({
    build_admin_mapping_issues(
      # program_map's startup checks were retired at ADR-002 Stage 4.
      startup = NULL,
      programs = data_objects[["cedar_programs"]],
      known_departments = get0("subj_dept_map", ifnotfound = NULL)$dept_code
    )
  })

  # Every unit CEDAR shows is attached when the app starts, from the mapping
  # files as deployed (ADR-001 step 3). There is no stored department to go
  # stale against the files any more: a file edit takes effect at the next
  # restart, and the deploy restarts the app. Say so, with what was read.
  output$mapping_freshness <- renderUI({
    dims <- data_objects[["cedar_dims"]]
    if (is.null(dims)) return(NULL)
    div(
      class = "alert alert-success",
      tags$strong("Departments follow the mapping files. "),
      sprintf(paste0(
        "Every unit and college on this site was attached when the app started, ",
        "from institution/%s/ as deployed: %s program rows, %s subject rows, %s units. ",
        "An edit to a file takes effect at the next restart; nothing is rebuilt."),
        cedar_institution_id(), format(nrow(dims$programs), big.mark = ","),
        format(nrow(dims$subjects), big.mark = ","), format(nrow(dims$units), big.mark = ","))
    )
  })

  .dash_if_blank <- function(value) if (is.na(value) || !nzchar(value)) "\u2014" else value
  # Where to make the change in a local checkout, e.g. "programs.csv:187" --
  # VS Code's Go to File accepts it as typed. A file alone where the fix is a
  # new row.
  .where_label <- function(file, line) ifelse(is.na(line), paste0(file, ".csv"),
                                              paste0(file, ".csv:", line))

  # The mapping work list, by kind of work: decisions made by editing a mapping
  # file, and other problems no mapping can fix. Computed live, so it reflects
  # both the loaded data and the files; scripts/mapping-review.R prints the same
  # list. Decisions are edits to the files, reviewed as a diff; nothing here
  # writes to the running app.
  .mapping_worklist <- reactive({
    audit <- audit_mapping_coverage(cedar_institution_files,
                                    sections = data_objects[["cedar_sections"]],
                                    students = data_objects[["cedar_registrations"]],
                                    programs = data_objects[["cedar_programs"]],
                                    degrees  = data_objects[["cedar_degrees"]],
                                    class_list_majors = data_objects[["cedar_class_list_majors"]])
    build_mapping_worklist(cedar_institution_files, data_objects[["cedar_programs"]],
                           .mapping_issues(), audit,
                           source_departments = read_institution_file("source_departments"))
  })

  output$mapping_decisions_summary <- renderUI({
    decisions <- .mapping_worklist()$decisions
    if (nrow(decisions) == 0) {
      return(div(class = "alert alert-success", tags$strong("No mapping decisions are waiting.")))
    }
    # By tab, so the counts match the tables below.
    groups <- c(programs = "program", subjects = "course subject", colleges = "college value")
    n <- vapply(names(groups), function(g) sum(decisions$group == g), integer(1))
    div(
      class = "alert alert-warning",
      tags$strong(paste0(nrow(decisions), " mapping decision(s): ",
                         paste(sprintf("%d %s%s", n[n > 0], groups[n > 0], ifelse(n[n > 0] == 1, "", "s")),
                               collapse = ", "), ". ")),
      "To accept a suggestion, open its line and change status to confirmed. To ",
      "choose otherwise, also change unit_code (or college_code) and, in ",
      "programs.csv, set basis to decided. A note saying why helps the next reader."
    )
  })

  # One table per kind of decision, in tabs: programs (and their college
  # checks), course subjects, and college values. Each opens with what the row
  # is -- Banner code, Name, Kind, Where, Needs -- then the evidence. Name is
  # the code's own name or nothing; a subject has none, and says instead which
  # college teaches it.
  .mapping_decisions_reactable <- function(group, empty) {
    decisions <- .mapping_worklist()$decisions
    decisions <- decisions[decisions$group == group, ]
    if (nrow(decisions) == 0) {
      return(.admin_reactable(data.frame(Message = empty), pagination = FALSE, searchable = FALSE))
    }
    display <- decisions %>%
      # What to supply is the link: to the row to edit, or the file for a new row.
      mutate(needs_url = ifelse(is.na(line), mapping_file_url(cedar_institution_files, file),
                                mapping_file_url(cedar_institution_files, file, line)),
             where = .where_label(file, line),
             # The code with its name: "ARTS - Art Studio", not a bare code.
             suggested = ifelse(is.na(suggested) | !nzchar(suggested), NA_character_,
                                ifelse(is.na(suggested_name), suggested,
                                       paste0(suggested, " \u2014 ", suggested_name)))) %>%
      select(banner_code = code, name, taught_in, kind, where, needs, size, size_unit,
             reported_today, suggested, confidence, detail, needs_url, reported_detail, evidence)
    keep <- switch(group,
      programs = setdiff(names(display), c("taught_in", "detail")),
      subjects = setdiff(names(display), c("name", "kind", "detail")),
      colleges = setdiff(names(display), c("taught_in", "reported_today", "suggested", "confidence")))
    display <- display[, keep] %>% .admin_humanize_columns()
    .admin_reactable(
      display,
      columns = list(
        # Banner's own code: a program's major or minor code, a course subject,
        # or a college value.
        `Banner Code` = reactable::colDef(minWidth = 80),
        Name  = reactable::colDef(minWidth = 160, cell = .dash_if_blank),
        `Taught in` = reactable::colDef(name = "Taught in college", minWidth = 170),
        Kind  = reactable::colDef(minWidth = 120),
        Where = reactable::colDef(minWidth = 140),
        Needs = reactable::colDef(minWidth = 190, cell = function(value, index) {
          tags$a(href = display$`Needs Url`[index], target = "_blank", rel = "noopener", value)
        }),
        Size  = reactable::colDef(minWidth = 110, align = "right", cell = function(value, index) {
          if (is.na(value)) return("\u2014")
          unit <- display$`Size Unit`[index]
          paste(format(value, big.mark = ","), if (value == 1) sub("s$", "", unit) else unit)
        }),
        `Size Unit` = reactable::colDef(show = FALSE),
        # What CEDAR shows now; the old checks' finding on hover, where there is one.
        `Reported Today As` = reactable::colDef(name = "Reported today as", minWidth = 130,
                                             cell = function(value, index) {
          if (is.na(value)) return("\u2014")
          detail <- display$`Reported Detail`[index]
          # Only rows the old checks reported have a hover text; an NA title
          # reaches the browser as null and crashes the whole table.
          if (is.na(detail)) return(value)
          tags$span(title = detail, value)
        }),
        # The department (unit) the mapping assistant suggests should own it --
        # or, for a college check, the college it is mapped to.
        Suggested = reactable::colDef(name = "Suggested department", minWidth = 170,
                                      cell = .dash_if_blank),
        # How far to trust the suggestion; the full evidence on hover.
        Confidence = reactable::colDef(minWidth = 210, cell = function(value, index) {
          if (is.na(value)) return("\u2014")
          ev <- display$Evidence[index]
          if (is.na(ev) || !nzchar(ev)) return(value)
          tags$span(title = ev, value)
        }),
        # Where the audit found a college value, or the record a code came from.
        Detail = reactable::colDef(name = "Found in", minWidth = 160, cell = .dash_if_blank),
        Evidence  = reactable::colDef(show = FALSE),
        `Needs Url` = reactable::colDef(show = FALSE),
        `Reported Detail` = reactable::colDef(show = FALSE)
      )[intersect(c("Banner Code", "Name", "Taught in", "Kind", "Where", "Needs", "Size",
                    "Size Unit", "Reported Today As", "Suggested", "Confidence", "Detail",
                    "Evidence", "Needs Url", "Reported Detail"), names(display))],
      page_size = 15L
    )
  }

  output$mapping_decisions_programs_table <- reactable::renderReactable(
    .mapping_decisions_reactable("programs", "No program decisions are waiting"))
  output$mapping_decisions_subjects_table <- reactable::renderReactable(
    .mapping_decisions_reactable("subjects", "No course subject decisions are waiting"))
  output$mapping_decisions_colleges_table <- reactable::renderReactable(
    .mapping_decisions_reactable("colleges", "No college decisions are waiting"))

  # code_history.csv: which code replaced which, with when the schedule lists
  # each (build_code_history_table()). Read-only like the tables above: a
  # decision is an edit to the file, effective at the next restart.
  # From cedar_dims, the files' own tables in file order, so a row's line holds.
  .code_history <- reactive(build_code_history_table(data_objects[["cedar_dims"]],
                                                     data_objects[["cedar_sections"]]))

  output$code_history_summary <- renderUI({
    ch <- .code_history()
    if (nrow(ch) == 0) return(div(class = "alert alert-info", tags$strong("code_history.csv has no rows.")))
    n_proposed <- sum(ch$status == "proposed")
    n_checks <- sum(!is.na(ch$check))
    div(
      class = if (n_proposed > 0) "alert alert-warning" else "alert alert-success",
      tags$strong(sprintf("%d successions: %d confirmed, %d proposed. ", nrow(ch),
                          sum(ch$status == "confirmed"), n_proposed)),
      if (n_proposed > 0) paste0(
        "To confirm a proposed row, open its line and change status to confirmed, with a ",
        "note saying why; to reject it, delete the row. "),
      if (n_checks > 0) sprintf("%d row%s carr%s a schedule check worth a look. ", n_checks,
                                if (n_checks == 1) "" else "s", if (n_checks == 1) "ies" else "y"),
      # The offered columns read the schedule the app loaded, which can start
      # after a code retired: say where, so a dash is not read as never offered.
      sprintf("The offered columns read the schedule loaded here, %s onward; a code retired before then shows \u2014.",
              fmt_term(min(as.integer(data_objects[["cedar_sections"]]$term))))
    )
  })

  output$code_history_table <- reactable::renderReactable({
    ch <- .code_history()
    if (nrow(ch) == 0) {
      return(.admin_reactable(data.frame(Message = "No code history rows"),
                              pagination = FALSE, searchable = FALSE))
    }
    offered <- function(first, last, n) {
      span <- ifelse(first == last, fmt_term(first), paste0(fmt_term(first), "\u2013", fmt_term(last)))
      ifelse(is.na(first), "\u2014",
             paste0(span, " \u00b7 ", format(n, big.mark = ","), ifelse(n == 1, " section", " sections")))
    }
    basis_label <- c(section_crn = "Same section, both codes", title_match = "Title match",
                     catalog = "Catalog", decided = "Decided")
    # What the row is and where to edit it first; then when each code was
    # offered, the check, and the notes, which lead with why a row is held.
    display <- data.frame(
      status = ch$status, from_code = ch$from_code, to_code = ch$to_code,
      where = paste0("code_history.csv:", ch$line),
      effective = fmt_term(ch$effective_term),
      from_offered = offered(ch$from_first, ch$from_last, ch$from_sections),
      to_offered = offered(ch$to_first, ch$to_last, ch$to_sections),
      check = ch$check, notes = ch$notes, basis = unname(basis_label[ch$basis]),
      evidence = ch$evidence,
      url = mapping_file_url(data_objects[["cedar_dims"]], "code_history", ch$line),
      stringsAsFactors = FALSE)
    .admin_reactable(display, page_size = 15L, columns = list(
      status       = reactable::colDef(name = "Status", minWidth = 90, filterable = TRUE),
      from_code    = reactable::colDef(name = "Old code", minWidth = 90, filterable = TRUE),
      to_code      = reactable::colDef(name = "New code", minWidth = 90, filterable = TRUE),
      effective    = reactable::colDef(name = "From", minWidth = 90),
      from_offered = reactable::colDef(name = "Old code offered", minWidth = 190),
      to_offered   = reactable::colDef(name = "New code offered", minWidth = 190),
      check        = reactable::colDef(name = "Check", minWidth = 130, na = "\u2014"),
      basis        = reactable::colDef(name = "Basis", minWidth = 120),
      evidence     = reactable::colDef(name = "Evidence", minWidth = 280),
      notes        = reactable::colDef(name = "Notes", minWidth = 320),
      where        = reactable::colDef(name = "Where", minWidth = 150, cell = function(value, index) {
        tags$a(href = display$url[index], target = "_blank", rel = "noopener", value)
      }),
      url          = reactable::colDef(show = FALSE)))
  })

  output$mapping_other_summary <- renderUI({
    res <- .mapping_worklist()
    expected <- if (res$n_expected > 0) paste0(
      res$n_expected, " expected difference(s) are not listed: pre-majors reporting ",
      "under the college they lead to, where Banner keeps some in an advising college.")
    div(class = if (nrow(res$other) > 0) "alert alert-info" else "alert alert-success",
        tags$strong(paste0(nrow(res$other), " other problem(s). ")), expected)
  })

  output$mapping_other_table <- reactable::renderReactable({
    other <- .mapping_worklist()$other
    if (nrow(other) == 0) {
      return(.admin_reactable(data.frame(Message = "No other problems found"),
                              pagination = FALSE, searchable = FALSE))
    }
    .admin_reactable(
      other %>% select(needs, kind, code, context, size) %>% .admin_humanize_columns(),
      columns = list(
        Needs   = reactable::colDef(minWidth = 260),
        Kind    = reactable::colDef(minWidth = 150),
        Code    = reactable::colDef(minWidth = 80),
        Context = reactable::colDef(minWidth = 300),
        Size    = reactable::colDef(minWidth = 70, align = "right", na = "\u2014",
                                    format = reactable::colFormat(separators = TRUE, digits = 0))
      ),
      page_size = 10L
    )
  })

  # The mapping files as code-to-department tables, each code with its name.
  .mapping_reference <- reactive(build_mapping_reference_tables(cedar_institution_files))
  .reference_columns <- list(
    program_code = reactable::colDef(name = "Program code", minWidth = 90),
    program_name = reactable::colDef(name = "Program name", minWidth = 200),
    subject_code = reactable::colDef(name = "Subject code", minWidth = 90),
    in_college   = reactable::colDef(name = "Only in college", minWidth = 170, na = "Every college"),
    in_level     = reactable::colDef(name = "Only at level", minWidth = 100, na = "Every level"),
    dept_code    = reactable::colDef(name = "Dept code", minWidth = 80, na = "\u2014"),
    dept_name    = reactable::colDef(name = "Dept name", minWidth = 200),
    college      = reactable::colDef(name = "College", minWidth = 220, na = "\u2014"),
    kind         = reactable::colDef(name = "Kind", minWidth = 100)
  )
  .reference_reactable <- function(d) {
    .admin_reactable(d, columns = .reference_columns[names(d)], page_size = 25L)
  }

  output$program_dept_mapping_table <- reactable::renderReactable(
    .reference_reactable(.mapping_reference()$programs))
  output$subject_dept_mapping_table <- reactable::renderReactable(
    .reference_reactable(.mapping_reference()$subjects))
  output$dept_name_mapping_table <- reactable::renderReactable(
    .reference_reactable(.mapping_reference()$units))
  output$college_mapping_table <- reactable::renderReactable(
    .admin_reactable(.mapping_reference()$colleges, page_size = 25L, columns = list(
      college_code = reactable::colDef(name = "College code", minWidth = 80),
      college_name = reactable::colDef(name = "College name", minWidth = 220),
      also_matches = reactable::colDef(name = "Also matches", minWidth = 260, na = "\u2014"),
      depts        = reactable::colDef(name = "Departments", minWidth = 90, align = "right"))))

  # Campus codes, and where each is counted. Sections and enrollments count the
  # campus that taught them; home-campus rows the student's that term, off
  # cedar_student_terms.
  output$campus_mapping_table <- reactable::renderReactable({
    campuses <- build_campus_reference(data_objects[["cedar_sections"]],
                                       data_objects[["cedar_registrations"]],
                                       data_objects[["cedar_student_terms"]])
    whole <- reactable::colFormat(separators = TRUE, digits = 0)
    .admin_reactable(campuses, page_size = 25L, columns = list(
      campus             = reactable::colDef(name = "Campus code", minWidth = 80),
      label              = reactable::colDef(name = "Label", minWidth = 140, na = "\u2014"),
      group              = reactable::colDef(name = "Group", minWidth = 110),
      default_scope      = reactable::colDef(name = "In default scope", minWidth = 90,
                                             cell = function(value) if (isTRUE(value)) "Yes" else "No"),
      sections           = reactable::colDef(name = "Sections taught", minWidth = 100, format = whole),
      enrollments_taught = reactable::colDef(name = "Enrollments taught", minWidth = 110, format = whole),
      enrollments_home   = reactable::colDef(name = "Enrollments by home campus", minWidth = 130, format = whole)))
  })

  # The rules that place or drop rows without a mapping-file row, with what
  # each touches in the loaded tables.
  output$counting_rules_table <- reactable::renderReactable({
    rules <- build_counting_rules(cedar_institution_files, data_objects[["cedar_programs"]],
                                  data_objects[["cedar_sections"]], data_objects[["cedar_registrations"]],
                                  data_objects[["cedar_student_terms"]])
    .admin_reactable(rules, pagination = FALSE, searchable = FALSE, columns = list(
      rule     = reactable::colDef(name = "Rule", minWidth = 130),
      what     = reactable::colDef(name = "What CEDAR does", minWidth = 340),
      affects  = reactable::colDef(name = "Affects now", minWidth = 280),
      coded_in = reactable::colDef(name = "Coded in", minWidth = 200)))
  })

  # ── Usage & Cache (lazy loaded) ───────────────────────────────────────
  # One date range and one read of the log for the usage half of the tab: the
  # dashboard, its tables and the event log are all counted from usage_logs(),
  # so they always describe the same dates. The log is never read while the
  # tab is hidden; Refresh rereads it (today's file grows while the app runs).
  usage_logs <- reactive({
    req(input$main_navbar == "Data & Usage", input$data_usage_tabs == "Usage & Cache")
    req(input$usage_start_date, input$usage_end_date)
    input$refresh_usage_overview
    cedar_debug("[server.R] Reading usage logs for ", input$usage_start_date, " to ", input$usage_end_date)
    read_logs(as.character(input$usage_start_date), as.character(input$usage_end_date))
  })

  usage_overview_data <- reactive({
    logs <- usage_logs()
    tryCatch(
      get_usage_overview(as.character(input$usage_start_date), as.character(input$usage_end_date), logs = logs),
      error = function(e) {
        message("[server.R] Error loading usage overview: ", e$message)
        list(message = paste("Error loading usage data:", e$message))
      })
  })

  .usage_label <- function(x) {
    x <- gsub("[-_]+", " ", as.character(x))
    tools::toTitleCase(x)
  }

  observeEvent(input$refresh_usage_overview, {
    showNotification("Usage refreshed", type = "message")
  })

  # Render usage overview UI
  output$usage_overview_ui <- renderUI({
    overview <- usage_overview_data()

    if ("message" %in% names(overview)) {
      return(div(
        style = "padding: 20px;",
        p(overview$message)
      ))
    }

    fmt_count <- function(x) {
      if (is.null(x) || length(x) == 0 || is.na(x)) return("0")
      format(as.integer(x), big.mark = ",")
    }
    top_label <- function(df, label_col, pretty = identity) {
      if (is.null(df) || nrow(df) == 0) return("None yet")
      paste0(pretty(df[[label_col]][[1]]), " (", fmt_count(df$count[[1]]), ")")
    }
    metric_card <- function(value, label, note = NULL) cedar_stat_card(value, label, note)

    range_label <- "Selected date range"
    if (!is.null(overview$date_range)) {
      start_day <- as.Date(overview$date_range$start)
      end_day <- as.Date(overview$date_range$end)
      if (!is.na(start_day) && !is.na(end_day)) {
        range_label <- if (identical(start_day, end_day)) {
          format(start_day, "%b %d, %Y")
        } else {
          paste(format(start_day, "%b %d, %Y"), "to", format(end_day, "%b %d, %Y"))
        }
      }
    }

    busiest_note <- NULL
    if (!is.null(overview$busiest_day) && nrow(overview$busiest_day) > 0) {
      busiest_note <- paste0(
        "Busiest day: ", format(overview$busiest_day$date[[1]], "%b %d"),
        " (", fmt_count(overview$busiest_day$events[[1]]), " events)"
      )
    }

    tagList(
      div(class = "scope-bar scope-bar--stacked",
        strong(range_label),
        tags$span(overview$user_identity_note %||%
                    "CEDAR logs browser sessions, not authenticated user identities.")
      ),
      cedar_card_row(
        compact = TRUE,
        metric_card(fmt_count(overview$unique_sessions), "Active sessions",
                    paste0("Of ", fmt_count(overview$sessions_opened), " opened: those with tab, report, ",
                           "or download activity; not unique users.")),
        metric_card(fmt_count(overview$total_reports), "Reports run",
                    top_label(overview$report_type_usage, "report_type", .usage_label)),
        metric_card(fmt_count(overview$total_tab_views), "Tab views",
                    top_label(overview$tab_usage, "tab")),
        metric_card(fmt_count(overview$errors_count), "Errors logged",
                    if (overview$errors_count > 0) "See the event log below." else "No logged errors."),
        metric_card(fmt_count(overview$total_events), "Total events", busiest_note),
        metric_card(fmt_count(overview$total_downloads), "Downloads"),
        metric_card(top_label(overview$dept_reports, "department"), "Top department"),
        metric_card(top_label(overview$course_reports, "course"), "Top course")
      )
    )
  })

  # Tab usage table
  output$tab_usage_table <- reactable::renderReactable({
    overview <- usage_overview_data()

    if (is.null(overview) || is.null(overview$tab_usage) || nrow(overview$tab_usage) == 0) {
      return(.admin_reactable(data.frame(Message = "No tab usage data available"), pagination = FALSE, searchable = FALSE))
    }

    display <- overview$tab_usage
    names(display) <- c("Tab/Feature", "Usage Count")
    .admin_reactable(display, page_size = 10L, searchable = FALSE)
  })

  # Report type table
  output$report_type_usage_table <- reactable::renderReactable({
    overview <- usage_overview_data()

    if (is.null(overview) || is.null(overview$report_type_usage) || nrow(overview$report_type_usage) == 0) {
      return(.admin_reactable(data.frame(Message = "No report runs logged for this date range"), pagination = FALSE, searchable = FALSE))
    }

    display <- overview$report_type_usage
    display$report_type <- .usage_label(display$report_type)
    names(display) <- c("Report Type", "Runs")
    .admin_reactable(display, page_size = 10L, searchable = FALSE)
  })

  # Department reports table
  output$dept_reports_table <- reactable::renderReactable({
    overview <- usage_overview_data()

    if (is.null(overview) || is.null(overview$dept_reports) || nrow(overview$dept_reports) == 0) {
      return(.admin_reactable(data.frame(Message = "No department reports data available"), pagination = FALSE, searchable = FALSE))
    }

    display <- overview$dept_reports
    names(display) <- c("Department", "Report Count")
    .admin_reactable(display, page_size = 10L, searchable = FALSE)
  })

  # Course reports table
  output$course_reports_table <- reactable::renderReactable({
    overview <- usage_overview_data()

    if (is.null(overview) || is.null(overview$course_reports) || nrow(overview$course_reports) == 0) {
      return(.admin_reactable(data.frame(Message = "No course reports data available"), pagination = FALSE, searchable = FALSE))
    }

    display <- overview$course_reports
    names(display) <- c("Course", "Report Count")
    .admin_reactable(display, page_size = 10L, searchable = FALSE)
  })

  # Campus scope table
  output$campus_usage_table <- reactable::renderReactable({
    overview <- usage_overview_data()

    if (is.null(overview) || is.null(overview$campus_usage) || nrow(overview$campus_usage) == 0) {
      return(.admin_reactable(data.frame(Message = "No campus-scoped report data available"), pagination = FALSE, searchable = FALSE))
    }

    display <- overview$campus_usage
    names(display) <- c("Campus", "Report Count")
    .admin_reactable(display, page_size = 10L, searchable = FALSE)
  })

  # Daily activity table
  output$usage_daily_table <- reactable::renderReactable({
    overview <- usage_overview_data()

    if (is.null(overview) || is.null(overview$daily_activity) || nrow(overview$daily_activity) == 0) {
      return(.admin_reactable(data.frame(Message = "No daily usage data available"), pagination = FALSE, searchable = FALSE))
    }

    display <- overview$daily_activity %>%
      dplyr::mutate(date = format(date, "%Y-%m-%d")) %>%
      dplyr::arrange(dplyr::desc(date))
    names(display) <- c("Date", "Sessions", "Events", "Reports", "Errors")
    .admin_reactable(display, page_size = 10L, searchable = FALSE)
  })

  # ── The Usage tab's event log ───────────────────────────────────────────

  # Human-readable labels for event types
  .event_labels <- c(
    session_start    = "Session started",
    session_end      = "Session ended",
    report_generated = "Report generated",
    tab_change       = "Tab viewed",
    data_filter      = "Filter applied",
    query_executed   = "Query run",
    error            = "Error"
  )

  # Parse a JSON details string into a short human-readable summary
  .format_details <- function(details_str, event_type) {
    tryCatch({
      d <- jsonlite::fromJSON(details_str)
      p <- d$parameters %||% d
      if (event_type == "report_generated") {
        rt <- d[["report_type"]] %||% "report"
        if (!is.null(p[["department"]]))  return(paste0(rt, ": ", p[["department"]]))
        if (!is.null(p[["dept_code"]]))   return(paste0(rt, ": ", p[["dept_code"]]))
        if (!is.null(p[["course"]]))      return(paste0(rt, ": ", p[["course"]]))
        if (!is.null(p[["subject_course"]])) return(paste0(rt, ": ", p[["subject_course"]]))
        if (!is.null(p[["dept"]]))        return(paste0(rt, ": ", p[["dept"]]))
        if (!is.null(p[["college"]]))     return(paste0(rt, ": ", p[["college"]]))
        return(rt)
      }
      if (event_type == "tab_change")   return(d[["tab"]]   %||% details_str)
      if (event_type == "data_filter")  return(d[["filter_type"]] %||% details_str)
      if (event_type == "session_start") {
        return(paste0(d[["url"]] %||% "", if (!is.null(d[["port"]]) && nchar(d[["port"]]) > 0) paste0(":", d[["port"]]) else ""))
      }
      details_str
    }, error = function(e) details_str)
  }

  # The newest events of the same read the dashboard counts (usage_logs()).
  output$feature_usage_table <- reactable::renderReactable({
    cedar_debug("[server.R] FEATURE USAGE TABLE rendering")
    tryCatch({
      logs <- recent_usage_log_entries(usage_logs())
      cedar_debug("[server.R] Read ", nrow(logs), " log entries for feature usage table")

      if (nrow(logs) == 0) {
        return(.admin_reactable(data.frame(Message = "No log data found for this date range"), pagination = FALSE, searchable = FALSE))
      }

      display <- logs %>%
        arrange(desc(timestamp)) %>%
        mutate(
          Time = format(
            lubridate::with_tz(as.POSIXct(timestamp, tz = "UTC"), "America/Denver"),
            "%b %d %I:%M %p"
          ),
          Event = .event_labels[event_type] %||% event_type,
          Summary = mapply(.format_details, details, event_type)
        ) %>%
        select(Time, Event, Summary)

      .admin_reactable(display, page_size = 20L)
    }, error = function(e) {
      # req() in usage_logs() says "not ready yet" with a silent error,
      # whose message is empty. Catching it logged "*** ERROR in
      # feature_usage_table:  ***" whenever the output ran before its tab was
      # ready; pass it on so Shiny waits quietly.
      if (inherits(e, "shiny.silent.error")) stop(e)
      message("[server.R] *** ERROR in feature_usage_table: ", e$message, " ***")
      .admin_reactable(
        data.frame(Error = paste("Error loading data:", e$message)),
        pagination = FALSE,
        searchable = FALSE
      )
    })
  })


  # ===========================================================================
  # Changelog tab (Shiny module)
  # ===========================================================================
  changelogServer("changelog")

  # ===========================================================================
  # Cache Management (Shiny module), on Admin > Data & Usage > Usage & Cache:
  # its clear and reset buttons are locked behind CEDAR_ADMIN_PASSWORD.
  # ===========================================================================
  cacheServer("cache", password = trimws(Sys.getenv("CEDAR_ADMIN_PASSWORD", unset = "")))
  # Admin > Catalog Issues (Pathways until 2026-12-21, as Catalog Readings until 2026-12;
  # Admin > Data & Usage > Catalog Review until 2026-11).
  catalogReviewServer("catalog_review", drafts = CEDAR_DEGREE_DRAFTS, boards = CEDAR_DEGREE_BOARDS)

  # =============================================================================
  # Pathways tab — population-aware curriculum analytics (Shiny module)
  # =============================================================================
  pathwaysServer("pathways", cedar_registrations, cedar_programs, degrees = cedar_degrees,
                 attempts = data_objects[["cedar_attempts"]],
                 cedar_student_terms = cedar_student_terms,
                 dims = data_objects[["cedar_dims"]],
                 program_choices = cedar_pathways_choices$program_choices,
                 dept_choices = cedar_pathways_choices$dept_choices,
                 edges = data_objects[["cedar_edges"]],
                 instructor_access = dfw_authenticated, instructor_password = dfw_password,
                 courses = data_objects[["cedar_courses"]], course_codes = data_objects[["cedar_course_codes"]],
                 boards = CEDAR_DEGREE_BOARDS)

  # A map with unsettled catalog issues links to them (Admin > Catalog Issues).
  degreeExplorerServer("degree_explorer", CEDAR_DEGREE_BOARDS$catalog, CEDAR_DEGREE_BOARDS$roadmaps, status = CEDAR_DEGREE_BOARDS$status,
    colleges = CEDAR_DEGREE_BOARDS$colleges,
    catalog_issues = if (!is.null(CEDAR_DEGREE_DRAFTS))
      catalog_issues_by_map(catalog_review_issues(CEDAR_DEGREE_DRAFTS, CEDAR_DEGREE_BOARDS)),
    sections = cedar_sections, course_terms = data_objects[["cedar_course_terms"]],
    edges = data_objects[["cedar_edges"]], shared = CEDAR_SHARED_REQUIREMENTS)

  # =============================================================================
  # Retention tab — institution-level retention by course (Shiny module)
  # =============================================================================
  # Parked with its UI: retentionUI() is commented out in ui.R pending the
  # cross-course comparison work. The server was still running on every session,
  # registering outputs nothing rendered. Re-enable both together.
  # retentionServer("retention", students = cedar_registrations, student_terms = cedar_student_terms)

  # Course Dynamics > Other Courses > Courses Taken Alongside: what the analysed
  # course's students take the same term, by major
  # (R/modules/concurrent-by-major.R). It counts only while Other Courses is
  # open, for the course the report was run for.
  concurrentByMajorServer(
    "cr_concurrent",
    course = reactive({
      d <- course_report_data()
      if (is.null(d)) NULL else d$course_code
    }),
    campus = reactive(if (length(input$cr_campus) > 0) input$cr_campus else NULL),
    active = reactive(identical(input$cr_tabs, "Other Courses")),
    registrations = cr_students,
    student_terms = data_objects[["cedar_student_terms"]],
    dims = data_objects[["cedar_dims"]],
    edges = data_objects[["cedar_edges"]],
    attempts = data_objects[["cedar_attempts"]]
  )

  # Course Dynamics > Downstream > Next Courses: the analysed course's students
  # in a later course, by term, grade and instructor (R/modules/later-course.R).
  # Its later-course choice is Prepared for It's too.
  cr_later <- laterCourseServer(
    "cr_later",
    course        = cr_course_id,
    campus        = reactive(if (length(input$cr_campus) > 0) input$cr_campus else NULL),
    students      = cr_students,
    attempts      = data_objects[["cedar_attempts"]],
    programs      = data_objects[["cedar_programs"]],
    applicants    = data_objects[["cedar_applicants"]],
    student_terms = data_objects[["cedar_student_terms"]],
    edges         = data_objects[["cedar_edges"]],
    default_options = cr_downstream_options,
    view          = cr_downstream_active,
    instructor_access = dfw_authenticated, instructor_password = dfw_password,
    page_overlay  = "cr"
  )

  # Course Dynamics > Downstream > Against Non-Takers: the analysed course against the
  # students of its classification who never took it, read against the
  # college's other courses (R/modules/course-cohort.R).
  cr_cohort <- courseCohortServer(
    "cr_cohort",
    student_terms = data_objects[["cedar_student_terms"]],
    attempts      = data_objects[["cedar_attempts"]],
    programs      = data_objects[["cedar_programs"]],
    dims          = data_objects[["cedar_dims"]],
    edges         = data_objects[["cedar_edges"]],
    applicants    = data_objects[["cedar_applicants"]],
    instructor_access = dfw_authenticated, instructor_password = dfw_password,
    course        = reactive({
      data <- course_report_data()
      if (is.null(data)) NULL else data$course_code
    }),
    campus        = reactive(input$cr_campus),
    view          = cr_downstream_active,
    page_overlay  = "cr"
  )

  # Course Dynamics > Downstream > At a Glance: one card a step, each read off
  # the subtab named on it (R/features/downstream-glance.R). Opening it runs
  # Against Non-Takers, Next Courses (for each of the later courses the most
  # students took) and Prepared for It on their defaults (each runs on
  # "glance" as on its own subtab); Coming Back's pass/fail return needs no
  # run.
  output$cr_downstream_glance_ui <- renderUI({
    course <- input$cr_course
    if (is.null(course) || !nzchar(course) || is.null(course_report_data()))
      return(empty_state("Select a course and click Analyze Course first, then open this tab."))
    # A summary that cannot be read says so on the page: the notice closes by
    # itself, and a page with a heading and no step looked like one still
    # loading (ISSUES I85).
    failed <- NULL
    rows <- tryCatch(
      downstream_glance(
        persistence = tryCatch(cr_persistence_reactive(), error = function(e) {
          if (inherits(e, "shiny.silent.error")) NULL else stop(e)
        }),
        similar = cr_cohort$similar(),
        similar_available = !is.null(data_objects[["cedar_applicants"]]),
        later_courses = cr_later$most_taken(),
        sequence = {
          sequence <- cr_impact_sequence_data()
          if (!is.null(sequence) && sequence$compare_with == "no_prior_pass") sequence
        }
      ),
      error = function(e) {
        # Not ready yet (a req() upstream) is not a failure: the output waits.
        if (inherits(e, "shiny.silent.error")) stop(e)
        cedar_notify_caught("At a Glance", e)
        failed <<- conditionMessage(e)
        NULL
      })
    tagList(
      subtab_header(
        "At a Glance",
        paste0("What happens to ", course, "'s students in the semesters after it: coming back, against students who skipped it, in the courses they take next, and whether it prepared them."),
        method = cedar_method_notes(
          start = c(
            "Each card takes its figure from the tab it names, as that tab opens. Click through to see the same figure over time, by group, and with more about how far to trust it.",
            paste0("Each card uses one campus, the one where the most students took the course, and names it. Against Non-Takers is different. It uses the students ",
                   "that tab is set to, and names their classification, home campus and terms.")),
          count = c(
            "Coming Back and Against Non-Takers follow the students for one, two and three falls or springs. Came back means enrolled in that semester, whether or not they were in between. Coming Back also counts a student who had graduated by then, and Against Non-Takers does not.",
            paste0("Next Courses shows the ", DOWNSTREAM_GLANCE_LATER_COURSES, " courses that the most students took within the next three falls and springs, in any department. It shows how many took each one, of those who have had the time, and how many of them passed."),
            "Did Passing It First Help? looks at one later course, the one Next Courses opens on. If the department has a course that usually follows this one, it is that course."),
          compare = c(
            "When a card compares two groups, it also lists up to three things that were different about them beforehand, the largest first. We list a thing when the groups differ by a tenth or more of the usual spread between students (0.10 standard deviations).",
            "Against Non-Takers lists ACT scores here, for the students who have one. We do not match on them, because many students have none. Did Passing It First Help? checks everything we know about the students before the course that put them in their group."),
          left_out = "A student is counted for a later semester only if that semester is complete in our records.",
          caution = "Coming Back uses the choice of passing grades made on its own tab. The other cards count A through C and CR as passing.",
          statistics = "course-dynamics#similar-students")
      ),
      if (!is.null(rows)) div(class = "downstream-glance", lapply(seq_along(rows), function(i) .downstream_glance_card(i, rows[[i]])))
      else if (!is.null(failed)) empty_state(paste0("This summary could not be put together: ", failed))
    )
  })

  .downstream_glance_targets <- c(coming_back = "coming_back", non_takers = "non_takers",
                                  next_courses = "next_courses", prepared = "next_courses",
                                  groups = "coming_back")

  # A ready step is its figure: what the bars measure, a panel for each
  # comparison, and what the two groups differed on beforehand.
  .downstream_glance_card <- function(i, row) {
    ready <- row$status == "ready"
    open_label <- if (row$step == "prepared") "Open Next Courses \u2192" else paste0("Open ", row$title, " \u2192")
    cedar_finding_card(
      paste0(i, ". ", row$title),
      scope = row$scope,
      class = paste0("downstream-glance-step downstream-glance-step--", row$status),
      if (ready) tags$p(class = "downstream-glance-measure", row$measure) else tags$p(class = "text-note", row$note),
      if (ready) lapply(row$panels, .downstream_glance_panel),
      if (ready && !is.null(row$before)) cedar_difference_table(row$before$rows, row$before$groups, note = row$before$note),
      actionLink(paste0("cr_glance_go_", row$step), open_label, class = "downstream-glance-open")
    )
  }

  # One comparison: under a heading, with its verdict on the heading's line,
  # where the card holds several; the verdict under the bars where it holds
  # one.
  # The gap with its ± goes under the bars.
  .downstream_glance_panel <- function(panel) {
    verdict <- if (!is.na(panel$verdict)) cedar_card_note(panel$verdict, tone = panel$tone, inline = TRUE)
    chance <- if (!is.na(panel$gap)) cedar_card_note(panel$gap)
    if (is.na(panel$heading)) {
      return(tagList(if (!is.null(panel$bars)) cedar_compare_bars(panel$bars),
                     if (!is.null(verdict)) tags$p(class = "downstream-glance-verdict", verdict), chance))
    }
    div(class = "downstream-glance-panel",
        tags$p(class = "downstream-glance-panel-heading", span(panel$heading), verdict),
        if (!is.null(panel$bars)) cedar_compare_bars(panel$bars), chance)
  }

  lapply(names(.downstream_glance_targets), function(step) {
    observeEvent(input[[paste0("cr_glance_go_", step)]], {
      nav_select("cr_downstream_view", .downstream_glance_targets[[step]])
    })
  })

  # At a Glance > By Classification, under the steps: the course's students
  # side by side by where each stood when the term began, on the campus the
  # Coming Back step reads (downstream_glance_by_classification()). It reads
  # Group by Group's run and, once Against Non-Takers has run, that
  # comparison within each group (cr_cohort$similar_by_classification()),
  # and counts nothing here.
  cr_glance_groups <- reactive({
    similar <- cr_cohort$similar_by_classification()
    downstream_glance_by_classification(
      cr_persistence_groups("classification"),
      campus = downstream_glance_campus(cr_persistence_reactive()),
      similar_groups = similar$rows, similar_meta = similar$meta)
  })

  output$cr_downstream_glance_groups_ui <- renderUI({
    course <- input$cr_course
    req(!is.null(course), nzchar(course), !is.null(course_report_data()))
    view <- tryCatch(cr_glance_groups(), error = function(e) {
      # Not ready yet (a req() upstream) is not a failure: the output waits.
      if (inherits(e, "shiny.silent.error")) stop(e)
      cedar_notify_caught("At a Glance, by classification", e)
      NULL
    })
    ready <- !is.null(view) && view$status == "ready"
    # The section has the page's width, not the steps' column: its table is
    # nine columns once the comparison is in.
    dashboard_subsection(
      "By Classification",
      if (ready) paste0(course, "'s students on ", view$campus, ", grouped by their classification that term: who takes it, and did each group come back the next semester?")
      else paste0(course, "'s students, grouped by their classification that term: who takes it, and did each group come back the next semester?"),
      method = if (ready) cedar_method_notes(
        start = c(
          paste0("We take ", course, "'s students on ", view$campus, ", the same campus as the Coming Back card above, and put them in groups. ", cedar_classification_note()),
          "A student who took the course in two terms counts once for each, in the group they were in that term."),
        count = c(
          "Students counts those who passed the course or did not pass it. Share is the group's part of all of them.",
          "Came back means enrolled the next fall or spring, or graduated by then. What counts as passing is set on the Coming Back tab."),
        compare = if (!is.null(view$similar)) c(
          paste0("The last three columns compare the group's students with similar students who did not take the course, as Against Non-Takers does. Similar means the same ",
                 view$similar$matched_on, ". Took it is how often those who took ", course, " came back the next semester. Similar students is how often we would expect them to, going by the students who did not take it."),
          "The last column says Better or Worse when the difference is larger than chance alone would explain (two standard errors). Otherwise it says About the same."),
        left_out = c(
          "Students who dropped the course early, and terms whose next semester is not complete in our records.",
          paste0("A group needs ", view$min_n, " students to have a row or a rate. Smaller groups are added together in the last row, with no rate."),
          if (!is.null(view$similar)) paste0("In the last three columns a group needs ", view$similar$min_n, " students who can be compared. Otherwise it has a dash.")),
        caution = c(
          if (!is.null(view$similar)) paste0("The last three columns count different students from the first ones. They go by home campus, use the terms set on Against Non-Takers (",
                                             view$similar$scope, "), and leave out students with too few others like them. So the number beside Took it is not the same as Students."),
          "This shows who came back. It does not show why."),
        statistics = "course-dynamics#similar-students"),
      concept = "course-dynamics.glance-by-classification",
      if (is.null(view)) empty_state("The figures could not be built; the notification says why.")
      else if (!ready) empty_state(view$note)
      else tagList(
        reactable::reactableOutput("cr_glance_groups_table"),
        actionLink("cr_glance_go_groups", "Open Coming Back \u2192", class = "downstream-glance-open"))
    )
  })

  output$cr_glance_groups_table <- reactable::renderReactable({
    view <- cr_glance_groups()
    req(view$status == "ready")
    t <- view$rows
    shown <- data.frame(group = t$group, n = t$n_students, share = t$share,
                        passed = 100 * t$passed_rate, not_passed = 100 * t$not_passed_rate, gap = t$gap_pts,
                        stringsAsFactors = FALSE)
    columns <- list(
      group = reactable::colDef(name = COURSE_PERSISTENCE_SPLITS$classification$column, minWidth = 200),
      n = cedar_count_coldef("Students", minWidth = 80),
      share = cedar_share_coldef("Share"),
      passed = cedar_pct_count_coldef("Passed", counts = t$n_passed, of = TRUE),
      not_passed = cedar_pct_count_coldef("Did not pass", counts = t$n_not_passed, of = TRUE),
      gap = cedar_points_coldef("Difference (points)", chance = t$gap_chance, minWidth = 110))
    column_groups <- list(
      reactable::colGroup(name = "Who takes it", columns = c("n", "share")),
      reactable::colGroup(name = "Came back the next semester", columns = c("passed", "not_passed", "gap")))
    # Once Against Non-Takers has run: the same question against similar
    # students who did not take the course, whose students are that step's
    # (home campus, its terms), named over the columns.
    if (!is.null(view$similar)) {
      shown$took <- 100 * t$similar_taker_rate
      shown$similar <- t$similar_rate
      shown$similar_gap <- t$similar_gap_pts
      columns <- c(columns, list(
        took = cedar_pct_count_coldef("Took it", counts = t$similar_n, of = TRUE),
        similar = cedar_percent_coldef("Similar students"),
        similar_gap = cedar_points_coldef("Difference (points)", notes = t$similar_verdict, tones = t$similar_tone,
                                          chance = t$similar_chance, minWidth = 130)))
      column_groups <- c(column_groups, list(reactable::colGroup(
        name = paste0("Came back, against similar students who did not take it (", view$similar$scope, ")"),
        columns = c("took", "similar", "similar_gap"))))
    }
    reactable::reactable(
      shown, theme = cedar_tbl_theme, compact = TRUE, sortable = FALSE, pagination = FALSE,
      columns = columns, columnGroups = column_groups)
  })

  # Course Dynamics > Overview > Grading Across Sections: the course's
  # sections against its own DFW rate, a row a term
  # (R/modules/course-section-spread.R). It reads the course the report was
  # run for while Overview is open, under Overview's Term type control. A dot
  # names no one; who taught a section is shown only with the instructor
  # gate open.
  courseSectionSpreadServer(
    "cr_sections",
    course = reactive({
      data <- course_report_data()
      if (is.null(data)) NULL else data$course_code
    }),
    campus = reactive(if (length(input$cr_campus) > 0) input$cr_campus else NULL),
    term_type = reactive(input$cr_overview_term_type),
    active = reactive(identical(input$cr_tabs, "Overview")),
    attempts = data_objects[["cedar_attempts"]],
    edges = data_objects[["cedar_edges"]],
    instructor_access = dfw_authenticated, instructor_password = dfw_password
  )

  # Course Dynamics > DFW > Instructors Term by Term: how far apart the
  # course's instructors sit on DFW each term, beside what chance alone gives
  # classes their sizes (R/modules/course-instructor-gap.R). It reads the
  # course the report was run for while the DFW tab is open, under the tab's
  # grade rule. A dot names no one; who it is shows only with the instructor
  # gate open.
  courseInstructorGapServer(
    "cr_instructor_gap",
    course = reactive({
      data <- course_report_data()
      if (is.null(data)) NULL else data$course_code
    }),
    campus = reactive(if (length(input$cr_campus) > 0) input$cr_campus else NULL),
    passing_grades = dfw_passing_grades,
    active = reactive(identical(input$cr_tabs, "DFW")),
    attempts = data_objects[["cedar_attempts"]],
    edges = data_objects[["cedar_edges"]],
    instructor_access = dfw_authenticated, instructor_password = dfw_password
  )

  # Course Dynamics > Topics: a course number's topics side by side
  # (R/modules/course-topics.R). The tab is there only when the analysed
  # course offered two or more topics in a term on the page's campuses.
  cr_offers_topics <- courseTopicsServer(
    "cr_topics",
    course        = reactive({
      data <- course_report_data()
      if (is.null(data)) NULL else data$course_code
    }),
    campus        = reactive(if (length(input$cr_campus) > 0) input$cr_campus else NULL),
    sections      = data_objects[["cedar_sections"]],
    students      = cr_students,
    attempts      = data_objects[["cedar_attempts"]],
    student_terms = data_objects[["cedar_student_terms"]],
    edges         = data_objects[["cedar_edges"]],
    topic_titles  = CEDAR_TOPIC_TITLES,
    instructor_access = dfw_authenticated, instructor_password = dfw_password
  )
  observe({
    if (isTRUE(cr_offers_topics())) {
      nav_show("cr_tabs", "Topics")
    } else {
      if (identical(isolate(input$cr_tabs), "Topics")) nav_select("cr_tabs", "Overview")
      nav_hide("cr_tabs", "Topics")
    }
  })

} # end server

# The value of this line is the function Shiny runs: the one global.R compiled
# at start, unless this file has changed since (cedar_server_to_run(),
# R/trunk/utils.R; ISSUES I81, M70). Keep it last.
cedar_server_to_run(server, cedar_compiled_server, "server.R")
