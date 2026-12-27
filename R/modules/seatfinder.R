# Shiny Module: Open Seats (Seatfinder) Tab
#
# Shows courses with available capacity for selected filters, with DFW history.
#
# Exported functions:
#   seatfinderUI(id, sections, default_term, dept_choices)
#   seatfinderServer(id, attempts, sections, edges, error_handler = NULL)

seatfinderUI <- function(id, sections, default_term, dept_choices) {
  ns <- NS(id)
  tagList(
    filter_bar(
      "Open Seats",
      "Courses with available capacity matching your filters, with DFW history and year-over-year schedule comparisons.",
      fluidRow(class = "explore-filter-row",
        cedar_section_scope_inputs(ns, "sf", sections, dept_choices, default_term),
        column(2,
          filter_actions(
            cedar_requires(actionButton(ns("sf_button"), label = "Find Seats",
                                        icon = icon("door-open"), class = "btn-primary"),
                           ns("sf_term"), "Choose at least one term first"),
            cedar_link_menu(ns("sf_copy_url"))
          )
        )
      ),

      filter_scope_stripe(uiOutput(ns("sf_scope_summary")))
    ),

    cedar_loading_overlay(id, NS(id, "sf_button"), emoji = "\U0001fa91",
      report_type = "open-seats", fresh_default = 30, cached_default = 2,
      uiOutput(ns("sf_output"))
    )
  )
}

seatfinderServer <- function(id, attempts, sections, edges,
                             error_handler = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    avail_style <- function(v) {
      if (is.na(v)) return(list())
      if (v <  5)  list(background = "var(--alert-critical-bg)", fontWeight = "600")
      else if (v < 15) list(background = "var(--alert-warning-bg)", fontWeight = "600")
      else             list(background = "var(--alert-success-bg)", fontWeight = "600")
    }
    diff_style <- function(v) {
      if (is.na(v)) return(list())
      if (v < -5)  list(background = "var(--alert-critical-bg)")
      else if (v <= 5) list(background = "var(--alert-warning-bg)")
      else             list(background = "var(--alert-success-bg)")
    }
    dfw_style <- function(v) {
      if (is.na(v) || v == "") return(list())
      n <- suppressWarnings(as.numeric(gsub("%", "", v)))
      if (is.na(n)) return(list())
      if (n > 30) list(background = "var(--alert-critical-bg)", fontWeight = "600")
      else if (n >= 15) list(background = "var(--alert-warning-bg)")
      else              list(background = "var(--alert-success-bg)")
    }
    enrl_style <- function(v) {
      if (is.na(v)) return(list())
      if (v < 8)  list(background = "var(--alert-critical-bg)")
      else if (v < 12) list(background = "var(--alert-warning-bg)")
      else             list(background = "var(--alert-info-bg)")
    }
    over_style <- function(v) {
      if (is.na(v) || v == 0) return(list())
      list(background = "var(--alert-warning-bg)", fontWeight = "600")
    }
    diff_enrl_style <- function(v) {
      if (is.na(v)) return(list())
      if (v < -5)  list(background = "var(--alert-critical-bg)")
      else if (v <= 5) list(background = "var(--alert-warning-bg)")
      else             list(background = "var(--alert-success-bg)")
    }

    sf_col_defs <- function(df) {
      cols <- names(df)
      defs <- list(
        campus         = reactable::colDef(show = FALSE),
        term           = reactable::colDef(show = FALSE),
        term_type      = reactable::colDef(show = FALSE),
        level          = reactable::colDef(show = FALSE),
        waiting        = reactable::colDef(show = FALSE),
        gen_ed_area    = reactable::colDef(name = "Gen Ed",    maxWidth = 90),
        # A crosslisted course names its partner listings under its code: each
        # has its own limit, and the class's open seats are theirs added
        # together (ISSUES I132).
        shares_with    = reactable::colDef(show = FALSE),
        subject_course = reactable::colDef(name = "Course",    minWidth = 125,
          cell = function(v, index) {
            partners <- if ("shares_with" %in% cols) df$shares_with[[index]] else NA_character_
            code <- htmltools::span(class = "fw-semibold", v)
            if (is.na(partners)) return(code)
            htmltools::tagList(code, htmltools::div(class = "text-muted-sm", paste("with", partners)))
          }),
        course_title   = reactable::colDef(name = "Title",     minWidth = 190),
        college        = reactable::colDef(name = "College",   maxWidth = 80),
        part_term      = cedar_pot_coldef(),
        avail          = reactable::colDef(name = "Avail",     maxWidth = 80,
          align = "right", style = avail_style),
        sections       = reactable::colDef(name = "Sections",  maxWidth = 80, align = "right"),
        avg_size       = reactable::colDef(name = "Avg Size",  maxWidth = 85, align = "right"),
        enrolled       = reactable::colDef(name = "Enrolled",  maxWidth = 90,
          align = "right", style = enrl_style),
        avail_diff     = reactable::colDef(name = "Avail Diff", maxWidth = 100,
          align = "right", style = diff_style),
        `DFW %`        = reactable::colDef(name = "DFW %",     maxWidth = 85,
          align = "right", style = dfw_style),
        dfw_pct        = reactable::colDef(name = "DFW %",     maxWidth = 85,
          align = "right", style = dfw_style),
        enrl_diff_from_last_year = reactable::colDef(name = "Enrl Diff YoY", maxWidth = 110,
          align = "right", style = diff_enrl_style),
        # No Seats: students past a section's limit, and the comparison term.
        over           = reactable::colDef(name = "Over Limit", maxWidth = 95,
          align = "right", style = over_style),
        enrolled_start = reactable::colDef(name = "Enrolled", maxWidth = 90,
          align = "right", na = "\u2014"),
        avail_start    = reactable::colDef(name = "Seats Left", maxWidth = 95,
          align = "right", na = "\u2014")
      )
      defs[intersect(names(defs), cols)]
    }

    # Standard display column order shared by every Open Seats subtab. Comparative
    # tabs append their own extra (e.g. Common's enrl_diff_from_last_year); Gen Ed
    # keeps its Likely flag and Gen Ed area. total_enrl and avail_diff are
    # intentionally omitted — total_enrl multiply-counts crosslisted sections, and
    # avail_diff belongs only where a year-over-year comparison is defined.
    # shares_with is read by the Course cell and not shown as a column.
    sf_standard_cols <- c("college", "subject_course", "course_title", "part_term",
                          "avail", "over", "sections", "avg_size", "enrolled", "dfw_pct",
                          "shares_with")
    sf_display <- function(df, extra = character(0)) {
      if (is.null(df) || nrow(df) == 0) return(df)
      # ungroup first: select silently re-adds grouping columns (some cone
      # outputs are still grouped), which would prepend campus/term to the table.
      df %>% ungroup() %>% select(any_of(c(sf_standard_cols, extra)))
    }

    make_sf_reactable <- function(df, column_groups = NULL) {
      if (is.null(df) || nrow(df) == 0) return(NULL)
      reactable::reactable(
        df,
        theme               = cedar_tbl_theme,
        striped             = TRUE,
        highlight           = TRUE,
        compact             = TRUE,
        defaultPageSize     = 50,
        showPageSizeOptions = TRUE,
        pageSizeOptions     = c(25, 50, 100),
        columns             = sf_col_defs(df),
        columnGroups        = column_groups
      )
    }

    sf_has_run   <- reactiveVal(FALSE)
    sf_data      <- reactiveVal(NULL)

    sf_all_empty <- function(data) {
      is.list(data) &&
        length(data) > 0 &&
        all(vapply(data, function(df) is.null(df) || nrow(df) == 0, logical(1)))
    }

    # Scope stripe — same green strip Regstats/Waitlists/Cancellations carry, so
    # the counting scope for these tables is visible without opening the filters.
    output$sf_scope_summary <- renderUI({
      data <- sf_data()
      if (is.null(data)) {
        return(div(class = "scope-bar scope-bar-placeholder",
                   "Set filters and click Find Seats to see the current scope."))
      }

      n_rows <- sum(vapply(data, function(df) if (is.null(df)) 0L else nrow(df), integer(1)))

      div(
        class = "scope-bar",
        scope_chip("term",   input$sf_term),
        scope_chip("campus", input$sf_campus),
        scope_chip("dept",   input$sf_dept),
        scope_chip("level",  input$sf_level),
        scope_chip("PoT",    input$sf_pt),
        span(class = "scope-count",
             paste(format(n_rows, big.mark = ","), "rows across all views"))
      )
    })

    output$type_summary <- reactable::renderReactable({
      data <- sf_data()
      if (is.null(data)) return(NULL)
      make_sf_reactable(sf_display(data[["type_summary"]]))
    })

    # No Seats: the courses every other tab leaves out, the most enrolled
    # first, with the comparison term's enrollment and remaining seats.
    output$no_seats <- reactable::renderReactable({
      data <- sf_data()
      if (is.null(data)) return(NULL)
      df <- data[["no_seats"]]
      if (is.null(df) || nrow(df) == 0) return(NULL)
      df <- df %>% ungroup() %>%
        select(all_of(c("college", "subject_course", "course_title", "part_term", "sections",
                        "enrolled", "over", "dfw_pct", "enrolled_start", "avail_start", "shares_with")))
      make_sf_reactable(df, column_groups = list(
        reactable::colGroup(name = "Last year", columns = c("enrolled_start", "avail_start"))
      ))
    })

    output$no_seats_ui <- renderUI({
      data <- sf_data()
      if (is.null(data)) return(NULL)
      df <- data[["no_seats"]]
      if (is.null(df) || nrow(df) == 0) {
        return(empty_state("Every course in this scope has at least one open seat."))
      }
      tagList(
        tags$p(class = "text-muted-sm mt-2",
          "Courses with no open seat in the selected term, the most enrolled first, ",
          "beside what each enrolled last year and the seats it ended that term with. ",
          "A dash means the course was not offered last year."),
        reactable::reactableOutput(ns("no_seats"))
      )
    })

    output$courses_common <- reactable::renderReactable({
      data <- sf_data()
      if (is.null(data)) return(NULL)
      # Common is the one deliberately comparative tab: append the year-over-year
      # enrollment change.
      make_sf_reactable(sf_display(data[["courses_common"]],
                                   extra = "enrl_diff_from_last_year"))
    })

    output$courses_prev <- reactable::renderReactable({
      data <- sf_data()
      if (is.null(data)) return(NULL)
      make_sf_reactable(sf_display(data[["courses_prev"]]))
    })

    output$courses_new <- reactable::renderReactable({
      data <- sf_data()
      if (is.null(data)) return(NULL)
      make_sf_reactable(sf_display(data[["courses_new"]]))
    })

    output$gen_ed_combined <- reactable::renderReactable({
      data <- sf_data()
      if (is.null(data)) return(NULL)
      df <- data[["gen_ed_combined"]]
      if (is.null(df) || nrow(df) == 0) return(NULL)
      # Same standard order as the other subtabs, with the Likely flag up front
      # and the Gen Ed area kept after the title.
      df <- sf_display(df, extra = c("likely", "gen_ed_area")) %>%
        select(any_of(c(
          "likely", "college", "subject_course", "course_title", "gen_ed_area",
          "part_term", "avail", "over", "sections", "avg_size", "enrolled", "dfw_pct",
          "shares_with"
        )))
      likely_def <- list(likely = reactable::colDef(
        name = "",
        width = 65,
        cell = function(value) {
          if (isTRUE(value))
            htmltools::div(
              style = paste0(
                "display:inline-block;padding:1px 7px;border-radius:9px;",
                "font-size:0.73rem;font-weight:600;",
                "background:var(--alert-warning-bg);color:var(--text-warning)"
              ),
              "Likely"
            )
          else ""
        }
      ))
      reactable::reactable(
        df,
        theme           = cedar_tbl_theme,
        striped         = FALSE,
        highlight       = TRUE,
        compact         = TRUE,
        defaultPageSize = 50,
        showPageSizeOptions = TRUE,
        pageSizeOptions = c(25, 50, 100),
        rowStyle = function(index) {
          if (isTRUE(df$likely[index]))
            list(background = "var(--surface-warm)", borderLeft = "3px solid var(--status-warning)")
          else
            list()
        },
        columns = c(likely_def, sf_col_defs(df))
      )
    })

    output$sf_output <- renderUI({
      if (!sf_has_run()) {
        return(empty_state("Set filters, then click Find Seats to view sections with open capacity."))
      }
      data <- sf_data()
      if (!is.null(data) && sf_all_empty(data)) {
        return(empty_state("No sections with open seats match these filters. Try a different term, level, or department."))
      }
      tagList(
        info_panel("Column guide",
          tags$ul(
            tags$li(tags$strong("Avail"), " — seats open now, as the schedule lists them: each section's open seats, added up. A section past its limit counts as none, so it never cancels an open seat in another section. Every tab but No Seats lists courses with at least one."),
            tags$li(tags$strong("Over Limit"), " — students enrolled past a section's limit, added up, a section with a limit of zero included. Where a course keeps its whole limit on one section and holds its students in others with a limit of zero, the seats left are Avail less Over Limit; the schedule does not say which courses do, so both are shown."),
            tags$li(tags$strong("with …"), " under a course code — the course is crosslisted: one class listed under those codes too. Each code has its own limit and its own open seats, so the class's open seats are this course's and its partners' added together."),
            tags$li(tags$strong("No Seats tab"), " — courses with no open seat: every section at its limit or past it, or offering no seats yet (Enrolled 0). ",
                    tags$strong("Last year"), " is the same term a year earlier: what the course enrolled and the seats it ended with. Last year's figures are that term's final ones and those of the term chosen above are as of the latest schedule, so a course still filling is not yet comparable."),
            tags$li(tags$strong("Sections / Avg Size"), " — number of sections of the course and the average enrollment per section."),
            tags$li(tags$strong("Enrolled"), " — current enrollment count across sections."),
            tags$li(tags$strong("DFW %"), " — historical course-level nonpassing rate; blank when no eligible history matches the query."),
            tags$li(tags$strong("Common tab"), " — courses in both terms; ", tags$strong("Enrl Diff YoY"), " shows enrollment change year-over-year."),
            tags$li(tags$strong("Prev tab"), " — courses offered last year but not in the term chosen above."),
            tags$li(tags$strong("New tab"), " — courses in the term chosen above that were not offered last year."),
            tags$li(tags$strong("Gen Ed"), " — gen ed courses with open seats. Rows flagged ", tags$strong("Likely"), " (amber) have 0 available and 0 enrolled — capped sections that may open later.")
          ),
          cedar_definition_note("dfw"),
          cedar_docs_link("users/open-seats")
        ),
        tabsetPanel(
          tabPanel("Courses",       reactable::reactableOutput(ns("type_summary"))),
          tabPanel("No Seats",      uiOutput(ns("no_seats_ui"))),
          tabPanel("Common",        reactable::reactableOutput(ns("courses_common"))),
          tabPanel("Prev",          reactable::reactableOutput(ns("courses_prev"))),
          tabPanel("New",           reactable::reactableOutput(ns("courses_new"))),
          tabPanel("Gen Ed",        reactable::reactableOutput(ns("gen_ed_combined")))
        )
      )
    })

    cedar_copy_url_observer(input, session, "sf_copy_url", spec_title = "Open Seats",
      values_fn = function() list(
        campus  = input$sf_campus,
        college = input$sf_college,
        dept    = input$sf_dept,
        term    = input$sf_term,
        pt      = input$sf_pt,
        im      = input$sf_im,
        level   = input$sf_level
      ))

    sf_run <- cedar_run_trigger(input, session, "sf_button", "Open Seats")
    observeEvent(sf_run(), {
      if (is.null(input$sf_term) || length(input$sf_term) == 0) {
        showNotification("Please select at least one term before finding open seats.",
                         type = "warning", duration = 5)
        return()
      }

      sf_has_run(TRUE)

      log_report_generation(session, "open-seats", list(
        campus  = input$sf_campus,
        college = input$sf_college,
        dept    = input$sf_dept,
        term    = input$sf_term,
        pt      = input$sf_pt,
        im      = input$sf_im,
        level   = input$sf_level
      ))



      timer <- start_report_timer("open-seats", list(
        dept = input$sf_dept,
        term = input$sf_term
      ))

      tryCatch({
        opt <- list(
          course_campus  = input$sf_campus,
          course_college = input$sf_college,
          dept_code      = input$sf_dept,
          term           = input$sf_term,
          pt             = input$sf_pt,
          im             = input$sf_im,
          level          = input$sf_level,
          # The graded edge bounds the DFW rates; it is part of the cache key
          # because a new graded term changes them.
          data_edges     = edges
        )

        cedar_debug("[seatfinder] Cache check - campus:", paste(opt$course_campus, collapse=","),
                    " college:", paste(opt$course_college, collapse=","),
                    " dept_code:", paste(opt$dept_code, collapse=","),
                    " term:", paste(opt$term, collapse=","),
                    " level:", paste(opt$level, collapse=","))

        cached <- load_seatfinder_cache(opt)
        if (!is.null(cached)) {
          sf_data(cached)
          duration_sec <- end_report_timer(timer, cached = TRUE, result = cached)
          signal_load_complete(session, id, duration_sec = duration_sec, cached = TRUE)
        } else {
          courses_list <- seatfinder(attempts, sections, opt)
          sf_data(courses_list)
          save_seatfinder_cache(opt, courses_list)
          duration_sec <- end_report_timer(timer, cached = FALSE,
                                           result = courses_list)
          signal_load_complete(session, id, duration_sec = duration_sec, cached = FALSE)
        }
      }, error = function(e) {
        if (is.function(error_handler)) {
          error_handler(e, "open-seats", NULL)
        } else {
          showNotification(paste("Open Seats error:", conditionMessage(e)),
                           type = "error", duration = 8)
        }
        tryCatch(end_report_timer(timer, success = FALSE, error = e), error = function(te) {
          cedar_debug("[seatfinder] Error ending timer: ", te$message)
        })
        signal_load_complete(session, id, error = TRUE)
      })

    }, ignoreInit = TRUE)
  })
}
