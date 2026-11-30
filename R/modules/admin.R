# Admin UI: initial data freshness, Changelog, and Cache Management.

# This is ordinary HTML included in ui.R, not a reactive output. Tab navigation
# can reveal it even while the Shiny worker is busy with another report.
dataStatusUI <- function(summary, current_term, version = get_cedar_version_info()) {
  data <- build_admin_data_status(summary, current_term)
  cell_class <- function(column) {
    if (isTRUE(column == data$current_column)) "table-active fw-bold" else NULL
  }
  tagList(
    subtab_header("Data freshness",
      "Source extract dates for the datasets currently loaded in this app. Missing dates are not evidence of a successful update."),
    div(id = "cedar_version_summary", class = "text-hint",
        "CEDAR ", version$version, " · ", version$title),
    div(class = "table-responsive",
      tags$table(id = "data_status_table", class = "table table-sm table-striped",
        tags$caption("Dates describe source data, not when this page was opened."),
        tags$thead(tags$tr(lapply(seq_along(data$table), function(j) {
          tags$th(scope = "col", class = cell_class(j), names(data$table)[[j]])
        }))),
        tags$tbody(lapply(seq_len(nrow(data$table)), function(i) {
          tags$tr(lapply(seq_along(data$table), function(j) {
            if (j == 1L) tags$th(scope = "row", data$table[[j]][[i]]) else
              tags$td(class = cell_class(j), data$table[[j]][[i]])
          }))
        }))
      )
    ),
    if (length(data$undated_terms)) tags$p(class = "text-hint", paste0(
      "First-day enrollment is unavailable for ", paste(data$undated_terms, collapse = ", "),
      ": their class lists carry no status dates. Re-pulling those class lists fills it in.")),
    if (length(data$partly_dated_terms)) tags$p(class = "text-hint", paste0(
      "Some class-list rows lack status dates in ", paste(data$partly_dated_terms, collapse = ", "),
      "; first-day counts there are shown only for courses whose rows are all dated.")),
    if (!is.null(data$computed_at)) tags$p(class = "text-hint", paste0(
      "App snapshot loaded: ", format(data$computed_at, "%Y-%m-%d %H:%M %Z"),
      ". The morning refresh reloads this snapshot; this table does not poll the source files."))
  )
}
#
# Two small modules that live inside the Data & Usage and Changelog nav_panels.
#
# Exported functions:
#   changelogUI(id)
#   changelogServer(id)
#   cacheUI(id)
#   cacheServer(id, password)


# =============================================================================
# Changelog sub-module
# =============================================================================

changelogUI <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      column(12,
        card(
          card_header("Latest release"),
          card_body(htmlOutput(ns("changelog_recent")))
        )
      )
    ),
    fluidRow(
      column(12,
        card(
          card_header("Earlier releases"),
          card_body(htmlOutput(ns("changelog_earlier")))
        )
      )
    )
  )
}

changelogServer <- function(id) {
  moduleServer(id, function(input, output, session) {

    output$changelog_recent <- renderUI({
      tryCatch({
        recent_entries <- get_recent_changelog(max_entries = 1)
        changelog_html <- format_changelog_html(recent_entries)
        if (changelog_html == "<p>No changelog entries available.</p>") {
          empty_state("No recent changes yet. Changelog entries appear here as releases ship.")
        } else {
          HTML(changelog_html)
        }
      }, error = function(e) {
        handle_error(e, "changelog_recent")
        div(class = "alert-box alert-box--critical",
            tags$strong("Could not load the changelog."),
            tags$div(e$message))
      })
    })

    # The releases before the latest, which the card above shows.
    output$changelog_earlier <- renderUI({
      tryCatch({
        earlier <- get_earlier_changelog(after = 1)
        if (length(earlier) == 0) {
          empty_state("No earlier releases yet.")
        } else {
          HTML(format_changelog_html(earlier))
        }
      }, error = function(e) {
        handle_error(e, "changelog_earlier")
        div(class = "alert-box alert-box--critical",
            tags$strong("Could not load the earlier releases."),
            tags$div(e$message))
      })
    })
  })
}


# =============================================================================
# Cache Management sub-module
# =============================================================================

# The buttons that clear a cache or reset the timing history: anyone can open
# the page, and only someone with the admin password (CEDAR_ADMIN_PASSWORD)
# can press these. Each starts disabled and its handler checks again.
CACHE_ADMIN_BUTTONS <- c("clear_all_cache", "clear_dept_cache", "clear_dept_dashboard_cache",
                         "clear_population_benchmark_cache", "reset_report_timings")

cacheUI <- function(id) {
  ns <- NS(id)
  tagList(
    passwordGateUI(ns("admin_gate")),
    card(
      card_header("Course Dynamics Cache"),
      p("CEDAR caches expensive lookup calculations, including course-flow analysis, to speed up repeated Course Dynamics requests. The cache automatically invalidates when data changes."),
      fluidRow(
        column(4, actionButton(ns("refresh_cache_stats"), "Refresh Stats",
                               class = "btn-info", icon = icon("sync"))),
        column(4, actionButton(ns("clear_all_cache"), "Clear All Cache",
                               class = "btn-warning", icon = icon("trash"), disabled = TRUE))
      ),
      br(),
      reactable::reactableOutput(ns("cache_stats_table"))
    ),
    card(
      card_header("Department Trends Cache"),
      p("Dept Trends analytical tables and ready-to-render charts are cached to disk by department, campus scope where applicable, report window, code version, visual palette, and source-data fingerprints. Standard production scopes are warmed after data refreshes."),
      actionButton(ns("clear_dept_cache"), "Clear Dept Trends Cache",
                   class = "btn-warning", icon = icon("trash"), disabled = TRUE)
    ),
    card(
      card_header("Dept Dashboard Cache"),
      p("Dept Dashboard snapshots are cached by department, campus scope, selected term, date, and CEDAR table hashes. Production data refreshes warm the primary audience dashboards each morning."),
      actionButton(ns("clear_dept_dashboard_cache"), "Clear Dept Dashboard Cache",
                   class = "btn-warning", icon = icon("trash"), disabled = TRUE)
    ),
    card(
      card_header("Pathways Population Benchmarks"),
      p("College comparison benchmarks in the Pathways Population tab are cached by CEDAR current term, college, campus, student level, and population scope. Clear this after changing the benchmark logic or when a mid-semester data correction should be reflected immediately."),
      actionButton(ns("clear_population_benchmark_cache"), "Clear Pathways Benchmarks",
                   class = "btn-warning", icon = icon("trash"), disabled = TRUE)
    ),
    card(
      card_header("Report Timing Estimates"),
      p("CEDAR learns separate fresh and cache-hit ranges from recent browser-visible runs. The table uses medians for typical performance and the 90th percentile to expose slow runs under load. It separates calculation, waiting/delivery, browser settling, retained result size, worker memory, and output payload size."),
      fluidRow(
        column(4, actionButton(ns("refresh_timing_stats"), "Refresh Timing Stats",
                               class = "btn-info", icon = icon("sync"))),
        column(4, actionButton(ns("reset_report_timings"), "Reset Timing History",
                               class = "btn-warning", icon = icon("history"), disabled = TRUE))
      ),
      br(),
      reactable::reactableOutput(ns("timing_stats_table")),
      tags$small(class = "text-muted",
                 "Worker memory is the R process footprint at report boundaries, and result size is the retained R object; neither is a peak-allocation profile. Payload size approximates values delivered to Shiny outputs rather than network bytes.")
    )
  )
}

#' @param password The admin password ("" when none is configured: the
#'   clear and reset buttons then stay locked).
cacheServer <- function(id, password) {
  moduleServer(id, function(input, output, session) {

    cache_stats_data <- reactiveVal(NULL)
    timing_stats_data <- reactiveVal(NULL)

    admin_access <- reactiveVal(FALSE)
    passwordGateServer("admin_gate", admin_access, password,
      locked = "Clearing a cache and resetting the timing history require the admin password. Everything else on this page remains visible; unlocking here unlocks those buttons for this session.",
      unavailable = "Clearing a cache and resetting the timing history are disabled because CEDAR_ADMIN_PASSWORD is not configured. Everything else on this page remains available.")
    observe({
      for (button in CACHE_ADMIN_BUTTONS) {
        updateActionButton(session, button, disabled = !isTRUE(admin_access()))
      }
    })
    # The last guard: a click can reach the server without the button.
    admin_unlocked <- function() {
      if (isTRUE(admin_access())) return(TRUE)
      showNotification("Enter the admin password first.", type = "error", duration = 5)
      FALSE
    }

    observeEvent(input$refresh_cache_stats, {
      tryCatch({
        stats <- get_cache_stats()
        cache_stats_data(stats)
        showNotification("Cache statistics refreshed", type = "message")
        cedar_debug("[cache] Cache stats refreshed")
      }, error = function(e) {
        showNotification(paste("Error refreshing cache:", e$message), type = "error")
        message("[cache] Error refreshing cache stats: ", e$message)
      })
    })

    observeEvent(input$clear_all_cache, {
      if (!admin_unlocked()) return()
      showModal(cedar_confirm_modal(
        title = "Clear Course Dynamics Cache",
        "Are you sure you want to clear all cached Course Dynamics data? This will slow down the next request for each course.",
        confirm_button = actionButton(session$ns("confirm_clear_cache"), "Clear Cache", class = "btn-danger")
      ))
    })

    observeEvent(input$confirm_clear_cache, {
      if (!admin_unlocked()) return()
      tryCatch({
        clear_all_caches()
        removeModal()
        stats <- get_cache_stats()
        cache_stats_data(stats)
        showNotification("All cache cleared successfully", type = "message")
        cedar_debug("[cache] All cache cleared")
      }, error = function(e) {
        showNotification(paste("Error clearing cache:", e$message), type = "error")
        message("[cache] Error clearing cache: ", e$message)
      })
    })

    observeEvent(input$clear_dept_cache, {
      if (!admin_unlocked()) return()
      tryCatch({
        clear_dept_cache()
        showNotification("Department profile cache cleared", type = "message")
        cedar_debug("[cache] Dept profile cache cleared")
      }, error = function(e) {
        showNotification(paste("Error clearing dept cache:", e$message), type = "error")
        message("[cache] Error clearing dept cache: ", e$message)
      })
    })

    observeEvent(input$clear_dept_dashboard_cache, {
      if (!admin_unlocked()) return()
      tryCatch({
        n <- clear_dept_dashboard_cache()
        showNotification(
          paste0("Dept Dashboard cache cleared", if (n > 0) paste0(" (", n, " files)") else ""),
          type = "message"
        )
        cedar_debug("[cache] Dept Dashboard cache cleared")
      }, error = function(e) {
        showNotification(paste("Error clearing dept dashboard cache:", e$message), type = "error")
        message("[cache] Error clearing dept dashboard cache: ", e$message)
      })
    })

    observeEvent(input$clear_population_benchmark_cache, {
      if (!admin_unlocked()) return()
      tryCatch({
        n <- clear_population_benchmark_cache()
        showNotification(
          paste0("Pathways population benchmark cache cleared", if (n > 0) paste0(" (", n, " files)") else ""),
          type = "message"
        )
        cedar_debug("[cache] Pathways population benchmark cache cleared")
      }, error = function(e) {
        showNotification(paste("Error clearing pathways benchmark cache:", e$message), type = "error")
        message("[cache] Error clearing pathways benchmark cache: ", e$message)
      })
    })

    observeEvent(input$reset_report_timings, {
      if (!admin_unlocked()) return()
      showModal(cedar_confirm_modal(
        title = "Reset Timing Estimates",
        "Reset all recorded calculation, cache-hit, browser-visible, and payload timing history? Loading estimates will return to their configured defaults and learn again from subsequent report runs.",
        confirm_button = actionButton(
          session$ns("confirm_reset_report_timings"),
          "Reset Timings",
          class = "btn-danger"
        )
      ))
    })

    observeEvent(input$confirm_reset_report_timings, {
      if (!admin_unlocked()) return()
      tryCatch({
        n <- reset_report_timings() + reset_client_render_timings()
        timing_stats_data(get_performance_timing_summary())
        removeModal()
        showNotification(
          if (n > 0) {
            paste0("Timing estimates reset (", n, " observations removed)")
          } else {
            "Timing estimates were already empty"
          },
          type = "message"
        )
        cedar_debug("[cache] Report timing estimates reset")
      }, error = function(e) {
        showNotification(paste("Error resetting timing estimates:", e$message), type = "error")
        message("[cache] Error resetting timing estimates: ", e$message)
      })
    })

    observeEvent(input$refresh_timing_stats, {
      tryCatch({
        timing_stats_data(get_performance_timing_summary())
        showNotification("Timing statistics refreshed", type = "message")
      }, error = function(e) {
        showNotification(paste("Error refreshing timing statistics:", e$message), type = "error")
        message("[cache] Error refreshing timing statistics: ", e$message)
      })
    })

    output$timing_stats_table <- reactable::renderReactable({
      stats <- timing_stats_data()
      if (is.null(stats)) {
        return(reactable::reactable(
          data.frame(Message = "Click Refresh Timing Stats to load recent observations."),
          pagination = FALSE, theme = cedar_tbl_theme
        ))
      }
      if (nrow(stats) == 0L) {
        return(reactable::reactable(
          data.frame(Message = "No browser timing observations yet."),
          pagination = FALSE, theme = cedar_tbl_theme
        ))
      }

      names(stats) <- c(
        "Report", "Path", "Browser runs", "Server runs", "Failures",
        "Median total (s)", "P90 total (s)", "Median compute (s)",
        "P90 compute (s)", "Median wait/delivery (s)",
        "Median browser settle (s)", "Median CPU (s)",
        "Median worker growth (MB)", "P90 result size (MB)",
        "Max worker memory (MB)", "Avg payload (MB)", "Max payload (MB)",
        "Connected sessions", "Last observed"
      )
      reactable::reactable(
        stats, theme = cedar_tbl_theme, striped = TRUE, highlight = TRUE,
        compact = TRUE, searchable = TRUE, defaultPageSize = 10,
        showPageSizeOptions = TRUE, pageSizeOptions = c(10, 25, 50),
        defaultSorted = list(`P90 total (s)` = "desc")
      )
    })

    output$cache_stats_table <- reactable::renderReactable({
      stats <- cache_stats_data()

      if (is.null(stats)) {
        return(reactable::reactable(
          data.frame(Message = "Loading cache statistics..."),
          pagination = FALSE,
          theme = cedar_tbl_theme
        ))
      }
      if ("message" %in% colnames(stats)) {
        return(reactable::reactable(
          stats,
          pagination = FALSE,
          theme = cedar_tbl_theme
        ))
      }

      display_stats <- stats
      display_stats$size_mb  <- round(display_stats$size_mb, 2)
      display_stats$age_days <- round(display_stats$age_days, 1)
      display_stats$modified <- format(display_stats$modified, "%Y-%m-%d %H:%M")
      names(display_stats) <- c("Cache File", "Size (MB)", "Last Modified", "Age (days)")

      reactable::reactable(
        display_stats,
        theme = cedar_tbl_theme,
        striped = TRUE,
        highlight = TRUE,
        compact = TRUE,
        searchable = TRUE,
        defaultPageSize = 10,
        showPageSizeOptions = TRUE,
        pageSizeOptions = c(10, 25, 50),
        defaultSorted = list(`Last Modified` = "desc"),
        columns = list(
          `Size (MB)` = reactable::colDef(align = "right", format = reactable::colFormat(digits = 2)),
          `Age (days)` = reactable::colDef(align = "right", format = reactable::colFormat(digits = 1))
        )
      )
    })
  })
}
