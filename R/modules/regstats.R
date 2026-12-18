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

    # Every colour on this page is a token, so the tables read in light and
    # dark mode (ISSUES M58): a pill is cedar_tone_pill(), a shaded cell an
    # alert surface, a bar a brand colour that is the same in both.
    tier_badge <- function(value) {
      cfg <- switch(value,
        critical_high   = list(tone = "critical",     lbl = "Critical ↑"),
        critical_low    = list(tone = "critical",     lbl = "Critical ↓"),
        moderate_high   = list(tone = "warning",      lbl = "Moderate ↑"),
        moderate_low    = list(tone = "warning",      lbl = "Moderate ↓"),
        marginally_high = list(tone = "warning-soft", lbl = "Marginal ↑"),
        marginally_low  = list(tone = "warning-soft", lbl = "Marginal ↓"),
        normal          = list(tone = "success",      lbl = "Normal"),
        list(tone = "neutral", lbl = value)
      )
      cedar_tone_pill(cfg$lbl, cfg$tone)
    }

    fill_bar <- function(value) {
      if (is.na(value)) return("")
      pct  <- round(value * 100)
      col  <- if (value >= CEDAR_NEAR_FULL_FILL) "var(--danger-red)"
              else if (value >= 0.75) "var(--lichen-gold)" else "var(--cedar-green-light)"
      htmltools::div(
        style = "display:flex;align-items:center;gap:6px",
        htmltools::div(
          style = "flex:0 0 56px;background:var(--border-warm);border-radius:3px;overflow:hidden",
          htmltools::div(style = paste0("width:", pct, "%;height:8px;background:", col, ";border-radius:3px"))
        ),
        htmltools::span(style = "font-size:0.82rem;color:var(--text-muted)", paste0(pct, "%"))
      )
    }

    # A cell shaded by how many standard deviations its value sits from the
    # course's usual one. sd_style() shades either direction; Saturation's
    # column passes the signed value, so only a course above its usual is shaded.
    sd_shade <- function(sds) {
      if (is.na(sds)) return(list())
      if (sds >= 1.5) list(background = "var(--alert-critical-bg)", fontWeight = "600")
      else if (sds >= 1.0) list(background = "var(--alert-warning-bg)", fontWeight = "600")
      else if (sds >= 0.5) list(background = "var(--surface-warm)")
      else list()
    }
    sd_style <- function(value) sd_shade(abs(value))

    # trend_cell_html() (with trend_slope/fmt_slope) lives in modules/ui-helpers.R
    # so the waitlists course overview can render the same enrollment sparkline;
    # create_regstats_reactable() and the saturation table use it unchanged.

    # The report keys every table on course_id and names the codes a course
    # used to carry in former_codes (NA when one code); the Course cell shows
    # them beneath the code through the shared course_code_cell().
    former_codes_at <- function(df, i) {
      if ("former_codes" %in% names(df)) df$former_codes[[i]] else NA_character_
    }

    # A count column named by where its counts sat against census
    # (regstats_count_wording()); when a table holds both, each count taken
    # before its census date says so beside it (ISSUES I121).
    count_coldef <- function(df, name, maxWidth = 100) {
      wording <- regstats_count_wording(df$at_census)
      reactable::colDef(
        name = name, maxWidth = maxWidth, align = "right",
        cell = function(value, index) {
          shown <- if (is.na(value)) "\u2014" else format(round(value), big.mark = ",")
          if (wording$point != "mixed" || isTRUE(df$at_census[index])) return(shown)
          htmltools::tagList(shown, " ", htmltools::span(class = "text-sub", wording$row[index]))
        })
    }

    # Each screen tab's card: its count of courses and the courses with the
    # most behind the flag (regstats_tab_highlights()). A click opens the tab
    # and the open tab's card is marked, both in the browser
    # (www/cedar-navigation.js), so a tab change never waits on the server.
    tab_card <- function(h, selected) {
      top <- h$top[[1]]
      value_text <- function(v) {
        if (h$key == "sat") sprintf("%.1f%%", 100 * v) else format(round(v), big.mark = ",")
      }
      tags$button(
        type = "button",
        class = paste(c("rs-tab-card", if (h$courses == 0) "rs-tab-card--empty"), collapse = " "),
        `data-cedar-tabset` = ns("rs_tabs"), `data-cedar-tab` = h$tab,
        `aria-current` = if (identical(selected, h$tab)) "true",
        div(class = "rs-tab-card-title", h$tab),
        div(class = "rs-tab-card-count",
            span(class = "rs-tab-card-num", format(h$courses, big.mark = ",")), " ",
            span(class = "rs-tab-card-unit", if (h$courses == 1) "course" else "courses")),
        if (nrow(top) > 0) tagList(
          div(class = "rs-tab-card-caption", h$caption),
          tags$ol(class = "rs-tab-card-top", lapply(seq_len(nrow(top)), function(i)
            tags$li(span(class = "rs-tab-card-course", top$label[i]),
                    span(class = "rs-tab-card-value", value_text(top$value[i])))))
        ) else div(class = "rs-tab-card-caption", "None flagged")
      )
    }

    create_regstats_reactable <- function(table_data) {
      if (is.null(table_data) || nrow(table_data) == 0) return(NULL)
      table_data <- dplyr::ungroup(table_data)

      # Trend sparkline of the flagged metric across the course's same-term-type history
      # (the report attaches trend_hist / trend_terms). Precompute the HTML via the shared
      # trend_cell_html (pct = FALSE → counts), then drop the list-columns before reactable.
      if (all(c("trend_hist", "trend_terms") %in% names(table_data))) {
        mean_col <- intersect(c("dr_early_mean", "dr_late_mean", "census_enrl_mean"), names(table_data))[1]
        table_data$trend <- vapply(seq_len(nrow(table_data)),
          function(i) trend_cell_html(table_data$trend_hist[[i]], table_data$trend_terms[[i]],
                                      table_data$term[i], pct = FALSE,
                                      baseline_mean = table_data[[mean_col]][i],
                                      baseline_n = table_data$n_hist_terms[i]),
          character(1))
        table_data <- dplyr::select(table_data, -dplyr::any_of(c("trend_hist", "trend_terms")))
      }

      # Consistent column order across every regstats table: Term, College, Course,
      # Title lead, then PoT and Tier; Trend then Hist Terms are always last. Remaining
      # columns keep their relative order.
      table_data <- table_data %>%
        dplyr::relocate(dplyr::any_of(c("term", "college", "subject_course", "course_title",
                                        "part_term", "concern_tier"))) %>%
        dplyr::relocate(dplyr::any_of("n_hist_terms"), .after = dplyr::last_col())
      if ("trend" %in% names(table_data))
        table_data <- dplyr::relocate(table_data, dplyr::any_of("trend"),
                                      .before = dplyr::any_of("n_hist_terms"))

      drop_col <- intersect(c("drop_early", "drop_late"), names(table_data))
      mean_col <- intersect(c("dr_early_mean", "dr_late_mean"), names(table_data))
      wording <- regstats_count_wording(table_data$at_census)

      col_defs <- list(
        concern_tier   = reactable::colDef(name = "Tier",       width = 105, cell = tier_badge),
        subject_course = reactable::colDef(name = "Course",     minWidth = 90,
          cell = function(v, index) course_code_cell(v, former_codes_at(table_data, index))),
        former_codes   = reactable::colDef(show = FALSE),
        course_title   = reactable::colDef(name = "Title",      minWidth = 130,
          cell = function(v) if (!is.na(v)) htmltools::span(class = "text-sub", v) else ""),
        part_term      = cedar_pot_coldef(),
        college        = reactable::colDef(name = "College",    maxWidth = 80),
        term           = reactable::colDef(name = "Term",       maxWidth = 75),
        term_type      = reactable::colDef(show = FALSE),
        campus         = reactable::colDef(show = FALSE),
        pop_sd         = reactable::colDef(name = "Hist SD",   maxWidth = 75, align = "right", format = reactable::colFormat(digits = 2)),
        trend          = reactable::colDef(name = "Trend", minWidth = 108, maxWidth = 150,
          align = "left", html = TRUE),
        n_hist_terms   = reactable::colDef(name = "Hist Terms", maxWidth = 85, align = "right"),
        census_enrl      = count_coldef(table_data, if (wording$point == "census") "Enrolled" else wording$column),
        census_enrl_mean = reactable::colDef(name = if (wording$point == "census") "Hist Avg" else "Hist Avg at census",
                                             maxWidth = 90, align = "right", format = reactable::colFormat(digits = 1)),
        at_census        = reactable::colDef(show = FALSE),
        drop_denominator = reactable::colDef(name = "Rate N",    maxWidth = 70, align = "right"),
        drop_rate        = reactable::colDef(name = "Drop Rate", maxWidth = 85, align = "right",
          format = reactable::colFormat(percent = TRUE, digits = 1)),
        drop_rate_mean   = reactable::colDef(name = "Rate Hist", maxWidth = 85, align = "right",
          format = reactable::colFormat(percent = TRUE, digits = 1)),
        drop_rate_change_pp = reactable::colDef(name = "Rate Delta", maxWidth = 88,
          align = "right", format = reactable::colFormat(digits = 1, suffix = " pp")),
        rate_hist_terms  = reactable::colDef(name = "Rate Terms", maxWidth = 88, align = "right"),
        sd_deviation    = reactable::colDef(name = "SDs",       maxWidth = 65, align = "right",
          format = reactable::colFormat(digits = 2), style = sd_style),
        impacted        = reactable::colDef(name = "Outside SD",  maxWidth = 100, align = "right",
          format = reactable::colFormat(digits = 1),
          style = function(v) {
            if (is.na(v) || v <= 0) list(color = "var(--text-muted)")
            else list(color = "var(--text-critical)", fontWeight = "600")
          })
      )

      if (length(drop_col) > 0)
        col_defs[[drop_col]] <- reactable::colDef(name = "Drops",      maxWidth = 70, align = "right")
      if (length(mean_col) > 0)
        col_defs[[mean_col]] <- reactable::colDef(name = "Drops Hist", maxWidth = 85, align = "right", format = reactable::colFormat(digits = 1))

      col_defs <- col_defs[intersect(names(col_defs), names(table_data))]

      reactable::reactable(
        table_data,
        theme               = cedar_tbl_theme,
        striped             = TRUE,
        highlight           = TRUE,
        compact             = TRUE,
        defaultPageSize     = 10,
        showPageSizeOptions = TRUE,
        pageSizeOptions     = c(10, 25, 50),
        columns             = col_defs
      )
    }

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
    threshold_labels <- c(min_impacted = "Min Impacted", pct_sd = "Min SDs",
                          chronic_fill_rate = "Chronic Fill Rate",
                          min_wait = "Min Waiting", min_sat_terms = "Min Terms at Cap")
    output$rs_threshold_state <- renderText({
      values <- lapply(setNames(nm = names(threshold_labels)),
                       function(key) input[[paste0("rs_", key)]])
      cedar_threshold_state(values, thresholds, threshold_labels)
    })

    # The thresholds a run used, in words, for its method panel.
    threshold_sentences <- function(th) {
      c(
        sprintf(paste0(
          "Enrollment and drops: we list a course when it is more than %s students outside its usual range. The usual range is its ",
          "average in earlier terms, give or take %s of %s usual ups and downs (%s)."),
          th$min_impacted, if (isTRUE(as.numeric(th$pct_sd) == 1)) "the size" else paste(th$pct_sd, "times the size"), "its",
          if (isTRUE(as.numeric(th$pct_sd) == 1)) "one standard deviation" else paste(th$pct_sd, "standard deviations")),
        sprintf("Waitlists: at least %s students are still waiting, not counting anyone already registered in the course.", th$min_wait),
        sprintf(paste0(
          "Full classes: at least %s%% of the seats are taken. A course is always full when that was true in at least %s earlier ",
          "terms of the same season. It also needs at least %s students at census."),
          round(as.numeric(th$chronic_fill_rate) * 100), th$min_sat_terms, th$min_impacted))
    }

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
      watch_family_ui <- function(f) {
        n <- sum(watch$courses$family == f)
        dashboard_subsection(
          unname(.REGISTRATION_WATCH_FAMILIES[f]),
          paste0(format(n, big.mark = ","), if (n == 1) " course " else " courses ",
                 REGISTRATION_WATCH_FAMILY_SENTENCES[[f]], "."),
          if (n > 0) tagList(
            plotly::plotlyOutput(ns(paste0("rs_watch_plot_", f)), height = "420px"),
            reactable::reactableOutput(ns(paste0("rs_watch_table_", f))))
          else empty_state(paste0("No course in this scope was ", tolower(.REGISTRATION_WATCH_FAMILIES[[f]]), "."))
        )
      }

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
                  "Each flagged course by its count against its usual and how full its seats are, in three groups, each ranked under its chart.",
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
                    "We divide the students at census by the seats on the schedule. Full now means at least %s%% of the seats are taken. Chronically full means that was true in at least %s earlier terms, even if the course is not full now. Running hot means it is fuller than it usually is.",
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
                tags$p("Courses with many more early drops than usual, or many fewer. Drop Rate divides the drops by everyone who ever registered for the course that term, so you can tell whether more students dropped only because more enrolled. An early drop leaves no grade and is not a DFW."),
                cedar_definition_panel(c("regstats"), "About early drops"),
                if (early_drops_count > 0) reactable::reactableOutput(ns("rs_early_drops_table"))
                else div(class = "alert alert-info mt-2",
                  icon("circle-check"), " No early drop anomalies found with the current filters.")
              ),

              tabPanel("Late Drops",
                tags$p("Courses with many more late drops (withdrawals) than usual, or many fewer. Drop Rate divides the drops by the students in the course at census, so you can tell whether more students withdrew only because more enrolled."),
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

    output$rs_watch_guide <- renderUI({
      pd <- rs_watch_plot_data()
      tagList(
        tags$p("Left to right: how the course's number of students compares with its usual number. A course at 1 has its usual ",
               "number. Half as many and twice as many are the same distance from the middle."),
        tags$p("Bottom to top: how much of its seats are taken. The dashed line marks near full. The three charts share the same ",
               "left-to-right scale, but each has its own bottom-to-top scale, so read the percentages on each chart's own axis."),
        tags$p("Color shows the kind of list: short of seats in rust, demand changing in blue, and anything else in gray. The shape ",
               "points down for fewer students than usual and up for more. A larger mark means more students are behind it: ",
               "outside the usual range, waiting, or dropping. A course listed only for being full has the smallest mark."),
        if (pd$wording$point != "census")
          tags$p("Before census, the number is the students registered so far. Point to a mark to see which it is.")
      )
    })

    watch_table <- function(rows, several_terms, wording) {
      df <- rows %>%
        dplyr::select(dplyr::any_of(if (several_terms) "term"), label, subject_course, course_title,
                      campus, college, part_term, students, census_enrl, census_enrl_mean,
                      enrl_ratio, fill_rate, waiting, n_screens, at_census)
      reactable::reactable(
        df,
        theme = cedar_tbl_theme, striped = TRUE, highlight = TRUE, compact = TRUE,
        defaultPageSize = 10, showPageSizeOptions = TRUE, pageSizeOptions = c(10, 25, 100),
        defaultColDef = reactable::colDef(na = "\u2014"),
        columns = list(
          term             = reactable::colDef(name = "Term", maxWidth = 75),
          label            = reactable::colDef(name = "Pattern", minWidth = 130),
          subject_course   = reactable::colDef(name = "Course", minWidth = 90),
          course_title     = reactable::colDef(name = "Title", minWidth = 130,
            cell = function(v) if (!is.na(v)) htmltools::span(class = "text-sub", v) else ""),
          campus           = reactable::colDef(name = "Campus", maxWidth = 75),
          college          = reactable::colDef(name = "College", maxWidth = 75),
          part_term        = cedar_pot_coldef(),
          students         = reactable::colDef(name = "Students", maxWidth = 85, align = "right",
                                               format = reactable::colFormat(digits = 0)),
          census_enrl      = count_coldef(df, wording$column, maxWidth = 110),
          census_enrl_mean = reactable::colDef(name = wording$usual, maxWidth = 90, align = "right",
                                               format = reactable::colFormat(digits = 0, separators = TRUE)),
          enrl_ratio       = reactable::colDef(name = "\u00d7 Usual", maxWidth = 80, align = "right",
                                               format = reactable::colFormat(digits = 2)),
          fill_rate        = reactable::colDef(name = "Fill", maxWidth = 75, align = "right",
                                               format = reactable::colFormat(percent = TRUE, digits = 1)),
          waiting          = reactable::colDef(name = "Waiting", maxWidth = 80, align = "right"),
          n_screens        = reactable::colDef(name = "Screens", maxWidth = 80, align = "right"),
          at_census        = reactable::colDef(show = FALSE)
        )[names(df)]
      )
    }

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
      div(class = "rs-tab-cards", role = "group", `aria-label` = "What each screen flagged",
          lapply(seq_len(nrow(highlights)), function(i) tab_card(highlights[i, ], selected)))
    })

    # ── Data tables ────────────────────────────────────────────────────────────

    output$rs_bumps_table <- reactable::renderReactable({
      data <- regstats_data()
      if (!is.null(data) && "bumps" %in% names(data$flagged))
        create_regstats_reactable(data$flagged$bumps)
    })

    output$rs_dips_table <- reactable::renderReactable({
      data <- regstats_data()
      if (!is.null(data) && "dips" %in% names(data$flagged))
        create_regstats_reactable(data$flagged$dips)
    })

    output$rs_early_drops_table <- reactable::renderReactable({
      data <- regstats_data()
      if (!is.null(data) && "early_drops" %in% names(data$flagged))
        create_regstats_reactable(data$flagged$early_drops)
    })

    output$rs_late_drops_table <- reactable::renderReactable({
      data <- regstats_data()
      if (!is.null(data) && "late_drops" %in% names(data$flagged))
        create_regstats_reactable(data$flagged$late_drops)
    })

    output$rs_waits_table <- reactable::renderReactable({
      data <- regstats_data()
      if (is.null(data) || !"waits" %in% names(data$flagged)) return(NULL)
      df <- data$flagged$waits %>%
        dplyr::ungroup() %>%   # else select() below re-adds grouping vars (campus)
        # Explicit display columns in the shared lead order (Term · College · Course ·
        # Title · PoT · …). Drops get_enrl's leaked extras (sections, xl_sections,
        # reg_sections, avg_size, total_enrl, enrolled, avail) so only the waitlist view
        # shows, matching the other regstats tables.
        dplyr::select(dplyr::any_of(c("term", "campus", "college", "subject_course", "former_codes",
                                      "course_title", "part_term", "gen_ed_area", "waiting")))
      reactable::reactable(
        df,
        theme               = cedar_tbl_theme,
        striped             = TRUE,
        highlight           = TRUE,
        compact             = TRUE,
        defaultPageSize     = 10,
        showPageSizeOptions = TRUE,
        pageSizeOptions     = c(10, 25, 50),
        columns = local({
          defs <- list(
            campus         = reactable::colDef(name = "Campus", maxWidth = 80),
            subject_course = reactable::colDef(name = "Course",   minWidth = 90,
              cell = function(v, index) course_code_cell(v, former_codes_at(df, index))),
            former_codes   = reactable::colDef(show = FALSE),
            course_title   = reactable::colDef(name = "Title",    minWidth = 130,
              cell = function(v) if (!is.na(v)) htmltools::span(class = "text-sub", v) else ""),
            college        = reactable::colDef(name = "College",  maxWidth = 80),
            part_term      = cedar_pot_coldef(),
            term           = reactable::colDef(name = "Term",     maxWidth = 75),
            gen_ed_area    = reactable::colDef(name = "Gen Ed",   maxWidth = 90),
            waiting        = reactable::colDef(name = "Waiting",  maxWidth = 80,
              align = "right", cell = function(v, i) {
                if (is.na(v) || v <= 0) return(v)

                # This row is calculated at course-title, campus, college, term,
                # and part-of-term grain. Carry that scope to Waitlists so the
                # linked count cannot silently broaden after navigation.
                nav <- list(
                  course  = as.character(df$subject_course[i]),
                  course_title = as.character(df$course_title[i]),
                  term    = as.character(df$term[i]),
                  campus  = as.character(df$campus[i]),
                  college = as.character(df$college[i]),
                  pt      = as.character(df$part_term[i]),
                  dept    = data$opt$dept_code,
                  level   = data$opt$level
                )
                nav <- lapply(nav, function(x) {
                  x <- as.character(x)
                  if (length(x) == 0 || all(is.na(x))) return("")
                  x[is.na(x)] <- ""
                  x
                })
                payload <- jsonlite::toJSON(nav, auto_unbox = TRUE)

                htmltools::tags$a(
                  href = "javascript:void(0)",
                  onclick = sprintf(
                    "Shiny.setInputValue('waitlist-wl_navigate',%s,{priority:'event'})",
                    payload
                  ),
                  v
                )
              })
          )
          defs[intersect(names(defs), names(df))]
        })
      )
    })

    output$rs_sat_table <- reactable::renderReactable({
      data <- regstats_data()
      if (is.null(data) || !"sat" %in% names(data$flagged)) return(NULL)
      df <- data$flagged$sat
      # Precompute the Fill Trend sparkline HTML from the per-course history list-columns
      # (attached in the report) via the shared trend_cell_html (pct = TRUE → census fill
      # rate), then let the display-order select drop the list-columns so they never reach
      # reactable's JSON serializer.
      df$fill_trend <- if (all(c("fill_hist", "fill_hist_terms") %in% names(df)))
        vapply(seq_len(nrow(df)),
               function(i) trend_cell_html(df$fill_hist[[i]], df$fill_hist_terms[[i]], df$term[i], pct = TRUE,
                                           baseline_mean = df$fill_rate_mean[i], baseline_n = df$n_hist_terms[i]),
               character(1))
      else rep("", nrow(df))

      # Status badges from the report's saturation flags. A course can be full right now,
      # chronically full (historically, even if soft this term), and/or running hot — shown
      # together so each row's saturation type is obvious at a glance. These are visual
      # tags; sort by Term Fill for "full now" and Hist Fill for "historically full".
      sat_badge <- function(txt, tone) as.character(cedar_tone_pill(txt, tone, compact = TRUE))
      flag_col <- function(nm) if (nm %in% names(df)) as.logical(df[[nm]]) else rep(FALSE, nrow(df))
      .full_now <- flag_col("is_full_now")
      .chr_hist <- flag_col("is_chronic_hist")
      .running_hot <- flag_col("is_running_hot")
      df$status <- vapply(seq_len(nrow(df)), function(i) {
        b <- character(0)
        if (isTRUE(.full_now[i])) b <- c(b, sat_badge("Full now", "critical"))
        if (isTRUE(.chr_hist[i])) b <- c(b, sat_badge("Chronically full", "warning"))
        if (isTRUE(.running_hot[i])) b <- c(b, sat_badge("Running hot", "info"))
        paste(b, collapse = "")
      }, character(1))

      # Select only what the table shows, in display order (Term · College · Course ·
      # Title · Status lead, Hist Terms last). Three fill columns: Term Fill (current
      # term), Hist Fill (historic mean), and Fill Trend (the historic series). The DESR
      # snapshot fill and late-drop count are kept for the Term Fill tooltip/chip.
      # Everything else get_enrl or the history join leaked (xl_sections, reg_sections,
      # avg_size, total_enrl, waiting, avail, campus, the is_* flag + fill_hist columns)
      # is dropped here.
      display_order <- c(
        "term", "college", "subject_course", "former_codes", "course_title", "part_term", "status",
        "census_enrl", "capacity", "sections",
        "fill_rate", "fill_rate_mean", "fill_trend", "sd_above_mean", "n_chronic_terms", "n_hist_terms",
        "enrolled", "desr_snapshot_fill", "dr_late", "at_census"
      )
      sat_point <- regstats_count_wording(df$at_census)$row
      df <- df[, intersect(display_order, names(df)), drop = FALSE]

      sat_wording <- regstats_count_wording(df$at_census)
      sat_col_defs <- list(
        enrolled        = reactable::colDef(show = FALSE),
        desr_snapshot_fill = reactable::colDef(show = FALSE),
        dr_late         = reactable::colDef(show = FALSE),
        subject_course  = reactable::colDef(name = "Course", minWidth = 82,
          cell = function(v, index) course_code_cell(v, former_codes_at(df, index))),
        former_codes    = reactable::colDef(show = FALSE),
        course_title    = reactable::colDef(name = "Title", minWidth = 150,
          cell = function(v) if (!is.na(v)) htmltools::span(class = "text-sub", v) else ""),
        college         = reactable::colDef(name = "College", maxWidth = 64, align = "center"),
        part_term       = cedar_pot_coldef(),
        term            = reactable::colDef(name = "Term", maxWidth = 64, align = "center"),
        status          = reactable::colDef(name = "Status", minWidth = 132, align = "left",
          html = TRUE, sortable = FALSE),
        census_enrl     = count_coldef(df, sat_wording$column, maxWidth = 96),
        at_census       = reactable::colDef(show = FALSE),
        capacity        = reactable::colDef(name = "Cap", maxWidth = 56, align = "right"),
        sections        = reactable::colDef(name = "Sects", maxWidth = 58, align = "right"),
        # The class-list census proxy is the headline numerator. Hover shows the
        # independently timed DESR snapshot fill; the chip reports late drops
        # included in the class-list census proxy.
        fill_rate       = reactable::colDef(name = "Term Fill", minWidth = 140, maxWidth = 178,
          align = "left",
          cell = function(value, index) {
            if (is.na(value)) return("")
            snapshot <- if ("desr_snapshot_fill" %in% names(df)) df$desr_snapshot_fill[index] else NA_real_
            late <- if ("dr_late" %in% names(df)) df$dr_late[index] else NA_real_
            snapshot_txt <- if (!is.na(snapshot))
              paste0("DESR snapshot fill ", round(snapshot * 100), "%; extract timing can differ")
            else "No DESR snapshot fill"
            htmltools::div(
              title = paste0(if (sat_point[index] == "at census") "Students at census"
                             else "Students registered so far",
                             " divided by the scheduled seats. ", snapshot_txt),
              style = "display:flex;align-items:center;gap:6px",
              fill_bar(value),
              if (!is.na(late) && late >= 5)
                cedar_tone_pill(paste0("▾", late), "warning", compact = TRUE,
                                title = paste0(late, " of them withdrew later"))
              else NULL
            )
          }),
        fill_rate_mean  = reactable::colDef(name = "Hist Fill", minWidth = 96, maxWidth = 120,
          align = "left",
          # Historic mean census fill — "how full is this course usually", independent of
          # this term. Same bar as Term Fill so the two read side by side; sort desc to
          # bring perennially-packed courses to the top even when they're soft right now.
          cell = function(value) if (is.na(value)) "" else fill_bar(value)),
        fill_trend      = reactable::colDef(name = "Fill Trend", minWidth = 108, maxWidth = 150,
          align = "left", html = TRUE),
        sd_above_mean   = reactable::colDef(name = "SDs Hist", maxWidth = 78, align = "right",
          format = reactable::colFormat(digits = 2),
          style = sd_shade),
        n_chronic_terms = reactable::colDef(name = "Terms at Cap", maxWidth = 92, align = "right",
          style = function(v) {
            if (is.na(v)) return(list())
            if (v >= 5) list(color = "var(--text-critical)", fontWeight = "700")
            else if (v >= 3) list(color = "var(--status-warning)", fontWeight = "600")
            else list()
          }),
        n_hist_terms    = reactable::colDef(name = "Hist Terms", maxWidth = 78, align = "right")
      )
      reactable::reactable(
        df,
        theme               = cedar_tbl_theme,
        striped             = TRUE,
        highlight           = TRUE,
        compact             = TRUE,
        defaultPageSize     = 10,
        showPageSizeOptions = TRUE,
        pageSizeOptions     = c(10, 25, 50),
        defaultSorted       = list(fill_rate = "desc"),
        columns             = sat_col_defs[intersect(names(sat_col_defs), names(df))]
      )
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
