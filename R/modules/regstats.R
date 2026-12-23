regstatsUI <- function(id, sections, thresholds, dept_choices, default_term = NULL) {
  ns <- NS(id)

  tagList(
    filter_bar(
      "Registration Statistics",
      cedar_definition_summary("regstats"),
      fluidRow(class = "explore-filter-row",
        cedar_section_scope_inputs(
          ns, "rs", sections, dept_choices, default_term,
          fields = c("campus", "college", "term", "pt", "dept", "level"),
          widths = c(dept = 3)),
        column(2,
          filter_actions(
            actionButton(ns("rs_dashboard_button"), "Get Stats",
              class = "btn-primary", icon = icon("tachometer-alt")),
            cedar_link_menu(ns("rs_copy_url"))
          )
        )
      ),
      fluidRow(
        column(10,
          cedar_threshold_fold(ns("rs_threshold_state"),
            column(2,
              numericInput(ns("rs_min_impacted"), "Min Impacted",
                value = thresholds[["min_impacted"]])
            ),
            column(2,
              numericInput(ns("rs_pct_sd"), "Min SDs",
                value = thresholds[["pct_sd"]])
            ),
            column(2,
              numericInput(ns("rs_chronic_fill_rate"), "Chronic Fill Rate",
                value = thresholds[["chronic_fill_rate"]], min = 0, max = 1, step = 0.05)
            ),
            column(2,
              numericInput(ns("rs_min_wait"), "Min Waiting",
                value = thresholds[["min_wait"]])
            ),
            column(2,
              numericInput(ns("rs_min_sat_terms"), "Min Terms at Cap",
                value = thresholds[["min_sat_terms"]], min = 1, step = 1)
            )
          )
        )
      ),
      filter_scope_stripe(uiOutput(ns("rs_filter_summary")))
    ),

    cedar_loading_overlay(id, NS(id, "rs_dashboard_button"), emoji = "\U0001f332",
      report_type = "regstats_dashboard", fresh_default = 30, cached_default = 2,
      uiOutput(ns("rs_dashboard"))
    )
  )
}


regstatsServer <- function(id, students, sections, course_flows, data_summary, thresholds,
                           course_terms = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # ── Helpers ────────────────────────────────────────────────────────────────

    # Each screen tab's card (registration_watch_card()): a click opens the
    # tab and the open tab's card is marked, both in the browser
    # (www/cedar-navigation.js), so a tab change never waits on the server.
    tab_card <- function(h, selected) registration_watch_card(h, selected = selected, tabset = ns("rs_tabs"))


    build_opt <- function() {
      opt <- list(
        shiny          = TRUE,
        course_campus  = input$rs_campus,
        course_college = input$rs_college,
        dept_code      = input$rs_dept,
        term           = input$rs_term,
        pt             = input$rs_pt,
        level          = input$rs_level,
        thresholds     = list(
          min_impacted      = input$rs_min_impacted,
          min_wait          = input$rs_min_wait,
          pct_sd            = input$rs_pct_sd,
          chronic_fill_rate = input$rs_chronic_fill_rate,
          min_sat_terms     = input$rs_min_sat_terms
        )
      )
      opt
    }

    # ── Reactive state ─────────────────────────────────────────────────────────

    regstats_data   <- reactiveVal(NULL)
    signals_data    <- reactiveVal(NULL)
    rs_selected_tab <- reactiveVal(NULL)

    observeEvent(input$rs_tabs, {
      rs_selected_tab(input$rs_tabs)
    }, ignoreInit = TRUE, ignoreNULL = TRUE)

    # A copied link names the tab it was copied from. The tabs are drawn with
    # the run's result, so the link's tab is kept here until then.
    cedar_linked_tab(session, "Regstats", "subtab", open = rs_selected_tab,
      tabs = c("Worth a Look", REGSTATS_TAB_HIGHLIGHTS$tab, "Downstream Concerns"))

    # ── Generate dashboard ─────────────────────────────────────────────────────

    rs_run <- cedar_run_trigger(input, session, "rs_dashboard_button", "Regstats")
    observeEvent(rs_run(), {
      opt <- build_opt()

      log_report_generation(session, "regstats_dashboard", list(
        campus     = input$rs_campus,
        college    = input$rs_college,
        dept       = input$rs_dept,
        term       = input$rs_term,
        thresholds = opt$thresholds
      ))

      timer <- start_report_timer("regstats_dashboard", list(
        campus = input$rs_campus, college = input$rs_college, term = input$rs_term
      ))

      tryCatch({
        result       <- get_reg_stats(students, sections, opt, course_terms = course_terms)
        cache_info   <- result$cache_info %||% list()
        is_cached    <- isTRUE(cache_info$loaded_from_cache) || isTRUE(cache_info$cached)
        duration_sec <- end_report_timer(timer, cached = is_cached, result = result)
        signals_data(NULL)
        regstats_data(list(flagged = result, opt = opt, generated_at = Sys.time(),
                           duration_sec = round(duration_sec, 1)))
        signal_load_complete(session, id, duration_sec = duration_sec, cached = is_cached)
      }, error = function(e) {
        tryCatch(end_report_timer(timer, success = FALSE, error = e),
                 error = function(te) NULL)
        handle_error(e, "regstats_dashboard")
        signal_load_complete(session, id, error = TRUE)
      })
    }, ignoreInit = TRUE)

    # ── Regenerate (bypass cache) ──────────────────────────────────────────────

    observeEvent(input$rs_regenerate, {
      opt <- build_opt()
      opt[["bypass_cache"]] <- TRUE

      regen_start <- Sys.time()
      tryCatch({
        result       <- get_reg_stats(students, sections, opt, course_terms = course_terms)
        duration_sec <- round(as.numeric(difftime(Sys.time(), regen_start, units = "secs")), 1)
        signals_data(NULL)
        regstats_data(list(flagged = result, opt = opt, generated_at = Sys.time(),
                           duration_sec = duration_sec))
        signal_load_complete(session, id, duration_sec = duration_sec, cached = FALSE)
      }, error = function(e) {
        handle_error(e, "regstats_regenerate")
        signal_load_complete(session, id, error = TRUE)
      })
    }, ignoreInit = TRUE)

    # ── Load downstream signals on demand ─────────────────────────────────────

    observeEvent(input$rs_load_signals, {
      data <- regstats_data()
      if (is.null(data)) return()

      showNotification("Computing downstream concerns...",
        type = "message", duration = NULL, id = "signals_loading")

      tryCatch({
        campus_filter <- data$opt$course_campus
        signals_result <- get_next_term_signals(data$flagged, course_flows, campus = campus_filter)

        log_data_filter(session, "downstream_campus_filter",
          paste0("[", paste(campus_filter, collapse = ","), "] rows_before=",
                 nrow(signals_result$downstream)))

        if (!is.null(campus_filter) && length(campus_filter) > 0 &&
            !is.null(signals_result$downstream) && nrow(signals_result$downstream) > 0) {
          if ("campus" %in% names(signals_result$downstream)) {
            signals_result$downstream <- signals_result$downstream %>%
              filter(campus %in% campus_filter)
          } else {
            campus_courses <- sections %>%
              filter(campus %in% campus_filter) %>%
              pull(subject_course) %>%
              unique()
            signals_result$downstream <- signals_result$downstream %>%
              filter(dest_course %in% campus_courses)
          }
          log_data_filter(session, "downstream_campus_filter",
            paste0("rows_after=", nrow(signals_result$downstream)))
        }

        signals_data(signals_result)
        removeNotification("signals_loading")
        updateTabsetPanel(session, "rs_tabs", selected = "Downstream Concerns")
      }, error = function(e) {
        removeNotification("signals_loading")
        handle_error(e, "rs_load_signals", "signals_loading")
      })
    }, ignoreInit = TRUE)

    # ── Copy shareable URL ─────────────────────────────────────────────────────

    cedar_copy_url_observer(input, session, "rs_copy_url", spec_title = "Regstats",
      values_fn = function() list(
        campus            = input$rs_campus,
        college           = input$rs_college,
        dept              = input$rs_dept,
        term              = input$rs_term,
        level             = input$rs_level,
        pt                = input$rs_pt,
        min_impacted      = input$rs_min_impacted,
        pct_sd            = input$rs_pct_sd,
        chronic_fill_rate = input$rs_chronic_fill_rate,
        min_wait          = input$rs_min_wait,
        min_sat_terms     = input$rs_min_sat_terms,
        subtab            = input$rs_tabs
      ))

    # ── Thresholds ─────────────────────────────────────────────────────────────

    # The closed "Adjust thresholds" line says which values differ from the
    # configured standard ones, so a reader (or a shared link) never runs on
    # changed thresholds without seeing it.
    threshold_labels <- THIS_TERM_THRESHOLDS
    output$rs_threshold_state <- renderText({
      values <- lapply(setNames(nm = names(threshold_labels)),
                       function(key) input[[paste0("rs_", key)]])
      cedar_threshold_state(values, thresholds, threshold_labels)
    })

    # The thresholds a run used, in words, for its method panel.
    threshold_sentences <- regstats_threshold_sentences

    # ── Scope stripe ───────────────────────────────────────────────────────────

    output$rs_filter_summary <- renderUI({
      data    <- regstats_data()
      signals <- signals_data()

      if (is.null(data)) {
        return(div(class = "scope-bar scope-bar--stacked scope-bar-placeholder",
          tags$span("Set filters and click Get Stats to load data.")
        ))
      }

      flagged    <- data$flagged
      thresholds <- if (is.null(data$opt$thresholds)) thresholds else data$opt$thresholds

      scope_campus  <- if (length(data$opt$course_campus)  == 0) "All" else paste(data$opt$course_campus,  collapse = ", ")
      scope_college <- if (length(data$opt$course_college) == 0) "All" else paste(data$opt$course_college, collapse = ", ")
      scope_dept    <- if (length(data$opt$dept_code)      == 0) "All" else paste(data$opt$dept_code,      collapse = ", ")
      scope_term    <- if (length(data$opt$term)           == 0) "All" else paste(data$opt$term,           collapse = ", ")
      scope_level   <- if (length(data$opt$level)          == 0) "All levels" else paste(data$opt$level, collapse = ", ")
      scope_pt      <- if (length(data$opt$pt)             == 0) "All parts" else paste(data$opt$pt, collapse = ", ")

      sections_dates  <- data_summary$sections_term_dates
      data_as_of_date <- if (length(sections_dates) > 0)
        as.Date(max(unlist(sections_dates), na.rm = TRUE)) else Sys.Date()
      age_days  <- as.numeric(Sys.Date() - data_as_of_date)
      age_label <- format(data_as_of_date, "%b %d, %Y")
      age_class <- if (age_days <= 1) "rs-age-fresh" else if (age_days <= 7) "rs-age-warn" else "rs-age-stale"
      calc_label <- if (!is.null(data$duration_sec)) paste0(" · calc ", data$duration_sec, "s") else ""
      cache_info <- flagged$cache_info %||% list()
      cache_label <- if (isTRUE(cache_info$loaded_from_cache) || isTRUE(cache_info$cached)) {
        age <- cache_info$cache_age_hours
        if (!is.null(age)) paste0("cache hit · ", round(age, 1), "h old") else "cache hit"
      } else if (isTRUE(cache_info$using_standard_thresholds %||% TRUE)) {
        "fresh run · cacheable"
      } else {
        "fresh run · custom thresholds"
      }
      baseline <- flagged$baseline_info
      hist_label <- if (!is.null(baseline$n_hist_terms)) {
        paste0(baseline$n_hist_terms, " earlier term",
               if (baseline$n_hist_terms != 1) "s" else "")
      } else {
        "listed in the tables"
      }
      baseline_label <- if (!is.null(baseline$scope)) {
        baseline$scope
      } else {
        "only terms before the one shown, from the same season and part of term"
      }

      div(class = "scope-bar scope-bar--stacked",
        div(class = "rs-stripe-row",
          tags$span(class = "rs-stripe-label", "Scope:"),
          tags$span(scope_campus,  class = "rs-stripe-val"),
          tags$span("·", class = "rs-stripe-sep"),
          tags$span(scope_college, class = "rs-stripe-val"),
          tags$span("·", class = "rs-stripe-sep"),
          tags$span(scope_dept,    class = "rs-stripe-val"),
          tags$span("·", class = "rs-stripe-sep"),
          tags$span(scope_term,    class = "rs-stripe-val"),
          tags$span("·", class = "rs-stripe-sep"),
          tags$span(scope_level,   class = "rs-stripe-val"),
          tags$span("·", class = "rs-stripe-sep"),
          tags$span(scope_pt,      class = "rs-stripe-val"),
          tags$span(class = paste("rs-data-age rs-stripe-right", age_class),
            paste0("Data as of ", age_label, calc_label))
        ),
        div(class = "rs-stripe-row",
          tags$span(class = "rs-stripe-label", "Counts:"),
          tags$span(class = "rs-stripe-val", regstats_count_point_fact(flagged$count_point))
        ),
        cedar_method_panel(cedar_method_notes(
          start = "We take every course in the filters, on each campus, and count its students and its drops from the class lists.",
          count = c(
            "The count is the number of students at census, the 15th day of class: everyone still registered, plus everyone who withdrew after the drop deadline.",
            "Before census, it is the number registered so far. We still compare it with the census count in earlier terms, so early in a term more courses look low."),
          compare = c(
            "We compare each course with its own earlier terms of the same season and the same part of term.",
            threshold_sentences(thresholds),
            paste0("The earlier terms used: ", hist_label, ", ", baseline_label, "."),
            if (!is.null(baseline$coverage_note)) baseline$coverage_note,
            if (!is.null(flagged$course_key_info$note)) flagged$course_key_info$note),
          caution = "A course on a list is unusual for itself. The list does not say why, and it is not a statistical test. With many courses, some will be outside their usual range by chance.",
          current = paste0("This run: ", cache_label, "."),
          statistics = "regstats#unusual-terms"), title = "How courses are flagged")
      )
    })

    # ── Main dashboard UI ──────────────────────────────────────────────────────

    output$rs_dashboard <- renderUI({
      data    <- regstats_data()
      signals <- signals_data()
      cedar_debug("[regstats] rs_dashboard renderUI called. Data is null: ", is.null(data))

      if (is.null(data)) {
        return(div(
          class = "alert alert-info m-4",
          icon("chart-line"), " ",
          "Set your filters and click ", tags$strong("Get Stats"),
          " to view registration anomalies for the selected term.",
          tags$br(), tags$br(),
          tags$small(
            "Registration statistics flag courses with unusual enrollment bumps, high waitlists,
             near-capacity squeezes, or unusual drop counts — compared against each course's own
             historical pattern. Use this to identify where demand is outpacing supply before
             the end of registration."
          )
        ))
      }

      cedar_debug("[regstats] Rendering dashboard with data. Names: ", paste(names(data), collapse = ", "))
      flagged <- data$flagged

      bumps_count       <- if ("bumps"       %in% names(flagged)) nrow(flagged$bumps)       else 0
      dips_count        <- if ("dips"        %in% names(flagged)) nrow(flagged$dips)        else 0
      waits_count       <- if ("waits"       %in% names(flagged)) nrow(flagged$waits)       else 0
      sat_count         <- if ("sat"         %in% names(flagged)) nrow(flagged$sat)         else 0
      early_drops_count <- if ("early_drops" %in% names(flagged)) nrow(flagged$early_drops) else 0
      late_drops_count  <- if ("late_drops"  %in% names(flagged)) nrow(flagged$late_drops)  else 0
      watch           <- rs_watch()
      watch_listed    <- watch$meta$n_listed %||% 0
      # One group of the watch: its chart, then its ranked list.
      watch_family_ui <- function(f) registration_watch_family_ui(
        watch, f, ns(paste0("rs_watch_plot_", f)), ns(paste0("rs_watch_table_", f)))

      downstream_df <- filter_downstream_by_dept(
        if (!is.null(signals$downstream)) signals$downstream else tibble(),
        data$opt$dept_code,
        sections
      )
      downstream_count      <- nrow(downstream_df)
      downstream_scope_note <- if (length(data$opt$dept_code) > 0)
        paste0("Showing destinations within ", paste(data$opt$dept_code, collapse = ", "),
               ". Run without a dept filter to see all.")
      else
        "Showing all destination courses. Select a dept to narrow to a specific unit."

      # Chronic fill ceiling actually used by this run (drives current-term flag AND
      # the "Terms at Cap" historical count); shown in the saturation help text.
      chronic_fill_pct <- {
        cfr <- data$opt$thresholds$chronic_fill_rate
        if (is.null(cfr)) 90 else round(cfr * 100)
      }
      # Min prior near-full terms required for a chronic flag (the "Min Terms at Cap" input).
      min_cap_terms <- data$opt$thresholds$min_sat_terms %||% 3

      tagList(
        uiOutput(ns("rs_tab_highlights")),
        fluidRow(
          column(12,
            tabsetPanel(
              id = ns("rs_tabs"),
              selected = isolate(rs_selected_tab()),

              tabPanel("Worth a Look",
                dashboard_section(
                  "Worth a look",
                  "The courses the other tabs flag, a course on each campus once, in three groups by its count against its usual and how full its seats are, each ranked under its chart.",
                  method = uiOutput(ns("rs_watch_method")),
                  if (watch_listed > 0) tagList(
                    info_panel("How to read these charts",
                      description = "Where a course sits, and its colour, shape and size.",
                      uiOutput(ns("rs_watch_guide"))),
                    lapply(names(.REGISTRATION_WATCH_FAMILIES), watch_family_ui))
                  else empty_state("No course in this scope was flagged by a Regstats screen.")
                )
              ),

              tabPanel("Enrollment Bumps",
                cedar_definition_panel(c("census-enrollment", "regstats"), "About enrollment bumps"),
                if (bumps_count > 0) reactable::reactableOutput(ns("rs_bumps_table"))
                else div(class = "alert alert-info mt-2",
                  icon("circle-check"), " No enrollment bumps found with the current filters and thresholds.")
              ),

              tabPanel("Enrollment Dips",
                cedar_definition_panel(c("census-enrollment", "regstats"), "About enrollment dips"),
                if (dips_count > 0) reactable::reactableOutput(ns("rs_dips_table"))
                else div(class = "alert alert-info mt-2",
                  icon("circle-check"), " No enrollment dips found with the current filters and thresholds.")
              ),

              tabPanel("High Waitlists",
                tags$p("Courses with at least Min Waiting students still waiting, not counting anyone already registered in the course. The Waitlists page counts the same way."),
                cedar_definition_panel(c("waitlist"), "About high waitlists"),
                if (waits_count > 0) reactable::reactableOutput(ns("rs_waits_table"))
                else div(class = "alert alert-info mt-2",
                  icon("circle-check"), " No high waitlist courses found with the current filters.")
              ),

              tabPanel("Saturation",
                info_panel("About saturation",
                  tags$p(sprintf(
                    "We divide the students at census by the seats on the schedule. Full now means at least %s%% of the seats are taken. Usually full means that was true in at least %s earlier terms, even if the course is not full now. Fuller than usual means it is fuller than it usually is.",
                    chronic_fill_pct, min_cap_terms
                  )),
                  cedar_definition_note("regstats"),
                  cedar_docs_link("users/regstats#saturation")
                ),
                if (sat_count > 0) reactable::reactableOutput(ns("rs_sat_table"))
                else div(class = "alert alert-info mt-2",
                  icon("circle-check"), " No saturation found with the current filters.")
              ),

              tabPanel("Early Drops",
                tags$p("Courses with many more early drops than usual, or many fewer. The drop rate divides the drops by everyone who ever registered for the course that term, so you can tell whether more students dropped only because more enrolled. An early drop leaves no grade and is not a DFW."),
                cedar_definition_panel(c("regstats"), "About early drops"),
                if (early_drops_count > 0) reactable::reactableOutput(ns("rs_early_drops_table"))
                else div(class = "alert alert-info mt-2",
                  icon("circle-check"), " No early drop anomalies found with the current filters.")
              ),

              tabPanel("Late Drops",
                tags$p("Courses with many more late drops (withdrawals) than usual, or many fewer. The drop rate divides the drops by the students in the course at census, so you can tell whether more students withdrew only because more enrolled."),
                cedar_definition_panel(c("regstats"), "About late drops"),
                if (late_drops_count > 0) reactable::reactableOutput(ns("rs_late_drops_table"))
                else div(class = "alert alert-info mt-2",
                  icon("circle-check"), " No late drop anomalies found with the current filters.")
              ),

              tabPanel("Downstream Concerns",
                info_panel("About downstream concerns",
                  tags$p("These courses may have more students than usual next term, going by which courses students took one after another in earlier terms."),
                  tags$p(tags$strong("Bump"), ": students often take this course after one that has more students than usual now. ",
                         tags$strong("Drop"), ": more students than usual dropped this course now, and some may take it again."),
                  tags$p("This works best with no department chosen. With one chosen, you see only the courses that department teaches."),
                  cedar_docs_link("users/regstats#downstream-concerns")
                ),
                if (is.null(signals)) {
                  div(class = "my-4",
                    tags$p(class = "text-muted-sm",
                      "Downstream analysis requires scanning the full enrollment history and may take 30+ seconds."),
                    actionButton(ns("rs_load_signals"), "Load Downstream Concerns",
                      class = "btn-primary", icon = icon("arrow-right"))
                  )
                } else if (downstream_count > 0) {
                  tagList(
                    tags$p(class = "text-muted-sm", downstream_scope_note),
                    tags$p(class = "text-muted-sm", paste0(
                      "This uses terms through ", fmt_term(signals$enrolled_edge),
                      ", the latest one with complete enrollment.")),
                    reactable::reactableOutput(ns("rs_signals_downstream_table"))
                  )
                } else {
                  empty_state("No course in these filters points to a change in another course next term.")
                }
              )
            )
          )
        )
      )
    })

    # ── Worth a look: the screens read together (features/registration-watch.R) ──

    rs_watch <- reactive({
      data <- regstats_data()
      req(data)
      tryCatch(build_registration_watch(data$flagged), error = function(e) {
        showNotification(paste("Worth a look could not be built:", conditionMessage(e)),
                         type = "error", duration = NULL)
        NULL
      })
    })

    rs_watch_plot_data <- reactive({
      w <- rs_watch()
      req(w)
      prepare_registration_watch_plot_data(w)
    })

    # One chart and one ranked list for each group of the watch.
    lapply(names(.REGISTRATION_WATCH_FAMILIES), function(f) {
      output[[paste0("rs_watch_plot_", f)]] <- plotly::renderPlotly({
        pd <- rs_watch_plot_data()
        shiny::validate(shiny::need(any(pd$points$family == f),
          "No course in this group has both an earlier offering and usable seats to place on the chart."))
        plot_registration_watch(pd, f)
      })
      output[[paste0("rs_watch_table_", f)]] <- reactable::renderReactable({
        w <- rs_watch()
        req(w)
        rows <- w$courses[w$courses$family == f, ]
        req(nrow(rows) > 0)
        watch_table(rows, several_terms = length(w$meta$terms) > 1,
                    wording = regstats_count_wording(w$courses$at_census))
      })
    })

    output$rs_watch_method <- renderUI({
      w <- rs_watch()
      req(w)
      near_full <- format(100 * .registration_watch_near_full(w$meta))
      cedar_method_notes(
        start = "The other tabs each look for one thing: more or fewer students than usual, waitlists, full classes, or drops. This tab takes every course on any of those lists and shows it once, for each campus.",
        count = tagList(
          tags$p("We describe each course by the first of these that fits:"),
          tags$ul(lapply(seq_len(nrow(REGISTRATION_WATCH_PATTERNS)), function(i)
            tags$li(tags$strong(REGISTRATION_WATCH_PATTERNS$label[i]), ": ",
                    REGISTRATION_WATCH_PATTERNS$sentence[i], "."))),
          tags$p("The number of students is the count at census, or the number registered so far if census has not come. The usual number is the average at census in earlier terms of the same season.")),
        compare = sprintf("Near full means at least %s%% of the seats are taken.", near_full),
        left_out = c(
          sprintf("%d %s near full most terms, with nothing else unusual. We count %s here and do not list %s.", w$meta$n_usually_full,
                  if (w$meta$n_usually_full == 1) "course is" else "courses are",
                  if (w$meta$n_usually_full == 1) "it" else "them", if (w$meta$n_usually_full == 1) "it" else "them"),
          registration_watch_plot_note(rs_watch_plot_data())),
        statistics = "regstats#unusual-terms")
    })

    output$rs_watch_guide <- renderUI(registration_watch_guide(rs_watch_plot_data()))

    watch_table <- registration_watch_table

    # ── Tab cards: what each screen tab holds; a click opens it (in the browser)

    output$rs_tab_highlights <- renderUI({
      data <- regstats_data()
      req(data)
      highlights <- tryCatch(regstats_tab_highlights(data$flagged), error = function(e) {
        showNotification(paste("The tab cards could not be built:", conditionMessage(e)),
                         type = "error", duration = NULL)
        NULL
      })
      req(highlights)
      # The tab open now (until the browser reports it, the one the tabs were
      # drawn on); a later change is marked in the browser.
      selected <- isolate(input$rs_tabs %||% rs_selected_tab())
      cedar_card_row(compact = TRUE, three = TRUE, role = "group", `aria-label` = "What each screen flagged",
          lapply(seq_len(nrow(highlights)), function(i) tab_card(highlights[i, ], selected)))
    })

    # ── Data tables ────────────────────────────────────────────────────────────

    # Each screen's courses, drawn as College > This Term draws them
    # (registration_screen_table(), R/modules/registration-screens.R).
    lapply(c("bumps", "dips", "waits", "sat", "early_drops", "late_drops"), function(key) {
      output[[paste0("rs_", key, "_table")]] <- reactable::renderReactable({
        data <- regstats_data()
        if (is.null(data) || !key %in% names(data$flagged)) return(NULL)
        registration_screen_table(data$flagged[[key]], key,
                                  nav = list(dept_code = data$opt$dept_code, level = data$opt$level))
      })
    })


    output$rs_signals_downstream_table <- reactable::renderReactable({
      signals <- signals_data()
      data    <- regstats_data()
      df <- filter_downstream_by_dept(signals$downstream, data$opt$dept_code, sections)
      if (is.null(df) || nrow(df) == 0) return(NULL)
      display <- df %>%
        dplyr::rename(`Course` = dest_course, `Reason` = reason, `Top feeders` = top_feeders)
      display_cols <- intersect(c("campus", "Course", "Reason", "Top feeders"), names(display))
      reactable::reactable(
        display %>% dplyr::select(dplyr::all_of(display_cols)),
        theme           = cedar_tbl_theme,
        striped         = TRUE,
        highlight       = TRUE,
        compact         = TRUE,
        defaultPageSize = 25,
        columns = list(
          Course        = reactable::colDef(minWidth = 100,
            cell = function(v) htmltools::span(class = "fw-semibold", v)),
          Reason        = reactable::colDef(minWidth = 80),
          `Top feeders` = reactable::colDef(minWidth = 200)
        )
      )
    })

  })
}
