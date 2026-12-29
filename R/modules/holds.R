# Bird's Eye > Holds
#
# Which holds stop students registering, and do the students they stop come
# back? At a Glance, the tab the page opens on, watches the answers term by
# term; At Registration and Holds and Leaving read holds against coming back
# and break each answer down (modules/holds-leaving.R, a nested module).
# Codes and Offices, last, is about the holds themselves: each pull of the
# report, every hold code in the data or in the institution's hold_codes.csv
# (R/lists/hold_codes.R) with what the file says the code stops, where that
# answer came from, how many students have had it and a link to its line, and
# the offices that place them (holdsOfficeSection(), from the nested module).
# A code the file leaves blank, or does not list, comes first, so whoever
# keeps the file sees what is left: the answer is an edit to the file, by pull
# request, read at the next start.
#
# The module holds no analysis. build_hold_codes_page()
# (features/holds-page.R) makes the codes payload once a process
# (cedar_shared_result()): it counts the whole holds table, in about a
# second. It is built when the app starts, with the payload the other tabs
# share (holds_preload_jobs(), called from global.R), so every tab opens on a
# result already made.
#
# Exported functions:
#   holdsUI(id, colleges)
#   holdsServer(id, holds, codes, dims, active, leaving_tables)
#   holds_codes_job(holds, codes), holds_preload_jobs(holds, codes, leaving_tables)

# The Hold Codes payload, as the page and the preload ask for it.
holds_codes_job <- function(holds, codes) {
  list(key = list("holds_codes"), build = function() build_hold_codes_page(holds, codes))
}

# What the preload builds for Holds: every tab's payload. Hold Codes has its
# own; At Registration and Holds and Leaving share one
# (holds_leaving_preload_jobs(), nothing when the report is not loaded).
holds_preload_jobs <- function(holds, codes, leaving_tables) {
  c(list(holds_codes_job(holds, codes)), holds_leaving_preload_jobs(leaving_tables))
}

# colleges  the colleges to offer (graduation_college_choices(): a student's
#           college is their major's); none picked reads every college. With
#           one or more, At a Glance, At Registration, Holds and Leaving and By
#           Office read their students; the pulls and the codes stay whole.
holdsUI <- function(id, colleges) {
  ns <- NS(id)
  tagList(
    filter_bar(
      "Holds",
      "Which holds stop students registering, and do the students they stop come back?",
      fluidRow(
        cedar_rate_scope_inputs(ns, NULL, "college", choices = list(college = colleges),
                                widths = c(college = 4)),
        column(3, filter_actions(actionButton(ns("button"), "Show Holds", class = "btn-primary", icon = icon("play")),
                                 cedar_link_menu(ns("copy_url"))))
      ),
      # What the pulls cover, or on the two tabs that read holds against
      # coming back, what they count, as facts (describe_holds_scope(),
      # describe_holds_leaving_scope()).
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    # Open while the two tabs' payload is first built in this process: the
    # preload has usually built it already.
    cedar_loading_overlay(NS(ns("leaving"))("load"), run_button = ns("button"), open_on_show = TRUE, emoji = "\U0001f332",
                          loading_label = "Reading holds against coming back\u2026",
    navset_tab(
      id = ns("view"),
      holdsGlanceTab(ns("leaving")),
      holdsRegistrationTab(ns("leaving")),
      holdsLeavingTab(ns("leaving")),
      nav_panel(
        "Codes and Offices", value = "codes",
        subtab_header(
          "Codes and Offices",
          "What did each pull of the report hold, what does each hold code stop, and which offices place them?",
          concept = "holds.codes"),
        dashboard_section(
          "Terms Pulled",
          "Each term the report was pulled for, and how many holds the pull listed.",
          method = uiOutput(ns("method_pulls")),
          uiOutput(ns("pulls_chart")),
          cedar_data_panel(reactable::reactableOutput(ns("pulls_table")),
                           description = "Each pull's day, and the students and holds it listed.")),
        dashboard_section(
          "Hold Codes",
          "What each code stops, and how many students have had it: codes not yet decided first, then the rest by how many students have had them.",
          method = uiOutput(ns("method_codes")),
          uiOutput(ns("codes_lead")),
          uiOutput(ns("codes_to_add")),
          reactable::reactableOutput(ns("codes_table"))),
        holdsOfficeSection(ns("leaving"))
      )
    ))
  )
}

# ── Layout helpers (no analysis) ─────────────────────────────────────────────

.holds_link <- function(href, label) tags$a(href = href, target = "_blank", rel = "noopener", label)

# ── Server ───────────────────────────────────────────────────────────────────

# holds    cedar_holds as the app keeps it (thin_cedar_holds()), or NULL when
#          the Student Holds report has not been pulled.
# codes    CEDAR_HOLD_CODES, the validated hold-code file.
# dims     cedar_dims, whose settings give the repository the links point to
#          (mapping_file_url()).
# active   reactive: TRUE while the tab is open.
# leaving_tables   the tables holdsLeavingServer() reads (holds_leaving_job()).
holdsServer <- function(id, holds, codes, dims, active, leaving_tables) {
  moduleServer(id, function(input, output, session) {
    # The three analysis tabs show the payload's scope on the bar; Codes and
    # Offices reads the payload too, for By Office, under the pulls' scope.
    leaving_open <- reactive(isTRUE(active()) && isTRUE(input$view %in% c("glance", "registration", "leaving")))
    # The colleges shown: those the control held when the tab first opened
    # (none, the payload built at start), then at each press of Show Holds or
    # a link's run.
    cedar_copy_url_observer(input, session, "copy_url", spec_title = "Holds",
                            values_fn = function() list(college = input$college, view = input$view))
    # A link can name a tab (view). The three analysis tabs read one payload,
    # so the first tab adds no build on the way to another.
    cedar_linked_tab(session, "Holds", "view", tabs = HOLDS_VIEWS,
                     open = function(tab) nav_select("view", tab, session = session))
    run <- cedar_run_trigger(input, session, "button", spec_title = "Holds")
    shown <- cedar_shown_scope(input, session, run, active, "college", spec_title = "Holds")
    leaving <- holdsLeavingServer("leaving", leaving_tables,
                                  reactive(isTRUE(active()) &&
                                             isTRUE(input$view %in% c("glance", "registration", "leaving", "codes"))),
                                  scope = reactive({ s <- shown(); req(s); s }))
    college_names <- college_code_names(dims)

    # Shared by every session: the tables and the file are fixed for the life
    # of the process.
    page <- reactive({
      req(isTRUE(active()))
      job <- holds_codes_job(holds, codes)
      cedar_shared_result(job$key, function() {
        tryCatch(job$build(), error = function(e) {
          cedar_notify_caught("Holds", e)
          NULL
        })
      })
    })
    edit_url <- mapping_file_url(dims, "hold_codes")
    n <- fmt_count

    output$scope <- renderUI({
      if (leaving_open()) {
        lp <- leaving(); req(lp)
        return(headcount_scope_bar(describe_holds_leaving_scope(lp, college_names)))
      }
      p <- page(); req(p)
      headcount_scope_bar(describe_holds_scope(p))
    })

    output$codes_lead <- renderUI({
      p <- page()
      if (is.null(p)) return(empty_state("The hold codes could not be counted; the notification says why."))
      tagList(lead_text(hold_codes_lead(p)),
              tags$p(tags$a(href = edit_url, target = "_blank", rel = "noopener",
                            class = "btn btn-outline-secondary btn-sm", icon("pen"),
                            " Edit hold_codes.csv")))
    })

    # A code the data has and the file lacks: its row, ready to paste in.
    output$codes_to_add <- renderUI({
      p <- page(); req(p)
      rows <- hold_code_rows_to_add(p)
      if (!length(rows)) return(NULL)
      dashboard_subsection(
        "Codes to Add",
        paste0("The data has ", n(length(rows)), if (length(rows) == 1L) " code" else " codes",
               " the file does not list. Each row below is ready to paste in; fill in what it stops and the source."),
        tags$pre(paste(rows, collapse = "\n")))
    })

    output$codes_table <- reactable::renderReactable({
      p <- page(); req(p)
      cd <- p$codes
      shown <- data.frame(
        code = cd$hold_code, hold = cd$hold,
        blocks = hold_decision_label(cd$status, cd$blocks_registration),
        kind = unname(CEDAR_HOLD_KIND_LABELS[cd$kind]),
        n_students = cd$n_students, n_holds = cd$n_holds,
        years = ifelse(is.na(cd$first_year), NA_character_,
                       ifelse(cd$first_year == cd$last_year, as.character(cd$first_year),
                              paste0(cd$first_year, "–", cd$last_year))),
        source = cd$source, note = cd$note,
        line = cd$line, stringsAsFactors = FALSE)
      line_urls <- ifelse(is.na(shown$line), edit_url, mapping_file_url(dims, "hold_codes", shown$line))
      reactable::reactable(
        shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 50,
        columns = list(
          code = reactable::colDef(name = "Code", minWidth = 70),
          hold = reactable::colDef(name = "Name", minWidth = 190, na = "—"),
          blocks = reactable::colDef(name = "Stops registering", minWidth = 120),
          kind = reactable::colDef(name = "Kind", minWidth = 130, na = "—"),
          n_students = cedar_count_coldef("Students", minWidth = 90),
          n_holds = cedar_count_coldef("Holds", minWidth = 90),
          years = reactable::colDef(name = "Started", minWidth = 90, na = "—"),
          source = reactable::colDef(name = "Source", minWidth = 120, cell = function(value) {
            if (is.na(value) || !nzchar(value)) return("—")
            if (grepl("^https?://", value)) .holds_link(value, sub("^https?://([^/]+).*$", "\\1", value)) else value
          }),
          note = reactable::colDef(name = "Note", minWidth = 260, na = "—"),
          line = reactable::colDef(name = "File", minWidth = 80, cell = function(value, index) {
            .holds_link(line_urls[index], if (is.na(value)) "Add a row" else paste("Line", value))
          })))
    })

    output$pulls_chart <- renderUI({
      p <- page(); req(p)
      if (!p$has_holds) return(empty_state("No Student Holds report has been loaded."))
      plotly::plotlyOutput(session$ns("pulls_plot"), height = "300px")
    })
    output$pulls_plot <- plotly::renderPlotly({
      p <- page(); req(p, p$has_holds)
      plot_holds_pulls(p)
    })

    output$pulls_table <- reactable::renderReactable({
      p <- page(); req(p)
      if (!p$has_holds) {
        return(reactable::reactable(data.frame(Message = "No Student Holds report has been loaded."),
                                    theme = cedar_tbl_theme, compact = TRUE))
      }
      pulls <- p$coverage$pulls
      shown <- data.frame(term = fmt_term(pulls$pull_term), pulled = format(pulls$as_of_date, "%Y-%m-%d"),
                          students = pulls$students, rows = pulls$rows, stringsAsFactors = FALSE)
      reactable::reactable(
        shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 30,
        columns = list(term = reactable::colDef(name = "Term", minWidth = 110),
                       pulled = reactable::colDef(name = "Pulled on", minWidth = 110),
                       students = cedar_count_coldef("Students with a hold"),
                       rows = cedar_count_coldef("Holds listed")))
    })

    output$method_pulls <- renderUI({
      p <- page(); req(p)
      if (!p$has_holds) return(cedar_method_notes(start = "The holds report has not been loaded, so there is nothing to show."))
      cv <- p$coverage
      cedar_method_notes(
        start = paste0("Once a term we download the university's holds report. Each download lists every hold its students have had in ",
                       "the ten years before that day, including holds that have ended. The earliest began on ",
                       format(cv$earliest_start, "%Y-%m-%d"), "."),
        count = c(
          "Each bar is the number of holds in one download.",
          "A student in two downloads is in both bars. Everywhere else on this tab, a student's holds are counted once, from the latest download they are in."),
        caution = c(
          "A bar shows how large the download was. It does not show how many holds were placed that term, so do not look for a trend.",
          "Summer downloads are smaller because fewer students are enrolled. If a bar is much shorter than others for the same season, the download may be incomplete."),
        statistics = "holds#the-report")
    })

    output$method_codes <- renderUI({
      p <- page(); req(p)
      t <- p$totals
      cv <- p$coverage
      cedar_method_notes(
        start = c(
          "The holds report gives each hold's code and name. It does not say what the hold stops. We keep a separate list that says whether each code stops registration, and where that answer came from: a web page, or a person and a date.",
          "If a code is not on the list, or no one has decided it yet, we show it as undecided. We never assume it is harmless."),
        count = if (p$has_holds) c(
          "For each code we count the students who have had it and the number of holds. Each student's holds come from the latest download they are in. A hold the report lists twice, with two end dates, counts twice.",
          "Started shows the years in which the code's first and last holds began."),
        left_out = if (p$has_holds) c(
          paste0(n(cv$n_not_latest), " holds that were in an earlier download and are no longer listed."),
          paste0(n(cv$n_after_pull), " holds dated to begin after the day we downloaded them are left out of Started."),
          if (t$n_file_only > 0L) paste0(
            n(t$n_file_only), if (t$n_file_only == 1L) " code on our list has" else " codes on our list have",
            " no hold in the latest data, and show no students.")),
        current = tagList(tags$p("To change an answer on the list, see ",
                                 cedar_docs_link("users/holds#deciding-a-code", label = "Deciding a code"), ". Changes appear the next time CEDAR starts.")),
        statistics = "holds#the-report")
    })
  })
}
