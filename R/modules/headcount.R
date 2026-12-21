# Shiny Module: Headcount Tab
#
# Unduplicated student headcount by program, with cascading college → dept →
# major → minor → concentration filters.
#
# Exported functions:
#   headcountUI(id, college_names)
#   headcountServer(id, programs, dims, in_progress_terms)
#   headcount_choices_job(programs, dims, scope)   a scope's program choices, as a shared result
#   headcount_preload_jobs(programs, dims)         the choices every session opens on, for the preload

# college_names  college_code_names(dims): this page's College control holds
#                college names (programs' student_college), and the session's
#                college is shared as codes (cedar_carried_input()).
headcountUI <- function(id, college_names) {
  ns <- NS(id)
  tagList(
    filter_bar(
      "Headcount",
      cedar_definition_summary("program-headcount"),
      fluidRow(
        column(4,
          selectizeInput(ns("campus"), "Home campus", multiple = TRUE, choices = NULL,
                         options = list(placeholder = "Every home campus"))
        ),
        column(4,
          # The session's college is put in here and runs the page (cedar_carried_input()).
          # Its departments and programs narrow to it, as for a college picked here.
          cedar_carried_input(selectizeInput(ns("college"), "College", multiple = TRUE, choices = NULL), "college",
                              values = college_names)
        ),
        # A department or program picked here is the narrower scope: the
        # session's college is not put beside one, since the college narrows
        # these pickers and would drop what the reader chose.
        column(4,
          cedar_carried_input(selectizeInput(ns("dept"), "Department", multiple = TRUE, choices = NULL),
                              "college", role = "narrower")
        )
      ),
      fluidRow(
        column(3,
          cedar_carried_input(selectizeInput(ns("major"), "Major", multiple = TRUE, choices = NULL),
                              "college", role = "narrower")
        ),
        column(3,
          cedar_carried_input(selectizeInput(ns("minor"), "Minor", multiple = TRUE, choices = NULL),
                              "college", role = "narrower")
        ),
        column(3,
          cedar_carried_input(selectizeInput(ns("concentration"), "Concentration", multiple = TRUE, choices = NULL),
                              "college", role = "narrower")
        ),
        column(3,
          filter_actions(
            # No copy-shareable-link button here: Headcount's filters cascade
            # (college→dept→major→…) and its deep-link RESTORE is broken, so we do
            # not hand out share URLs that won't reload correctly. See AGENTS.md
            # "URL deep links & shareable state".
            actionButton(ns("button"), label = "Update Headcount",
                         icon = icon("users"), class = "btn-primary")
          )
        )
      ),

      filter_scope_stripe(uiOutput(ns("scope_summary")))
    ),

    cedar_loading_overlay(id, NS(id, "button"), emoji = "\U0001f465",
      report_type = "headcount", fresh_default = 8,
      uiOutput(ns("output"))
    )
  )
}

# ── Shared results ───────────────────────────────────────────────────────────
#
# The Major / Minor / Concentration choices for a scope are the same for every
# session, so they are counted once and shared (cedar_shared_result()). A job
# is the result's key and its build. The server and the startup preload make
# their jobs here, so the choices built ahead are the ones a session asks for.

HEADCOUNT_CHOICE_SCOPE <- c("college", "dept_code", "major_codes", "minor_codes")

# The choices for the scope picked so far: headcount_filter_choices()'s opt.
# The scope is put in one form before it becomes a key: a part nobody picked
# is an empty vector, however the input says so (NULL from a select left
# alone), and the same picks in another order are one scope.
headcount_choices_job <- function(programs, dims, scope = list()) {
  if (is.null(programs) || is.null(dims)) {
    stop("[headcount.R] The Headcount choices need programs and dims.", call. = FALSE)
  }
  unknown <- setdiff(names(scope) %||% rep("", length(scope)), HEADCOUNT_CHOICE_SCOPE)
  if (length(unknown) > 0L) {
    stop("[headcount.R] headcount_choices_job: the scope is ", paste(HEADCOUNT_CHOICE_SCOPE, collapse = ", "),
         "; it was given '", paste(unknown, collapse = "', '"), "'.", call. = FALSE)
  }
  scope <- lapply(stats::setNames(HEADCOUNT_CHOICE_SCOPE, HEADCOUNT_CHOICE_SCOPE),
                  function(part) sort(unique(as.character(scope[[part]]))))
  list(key = c(list("headcount_filter_choices"), scope),
       build = function() headcount_filter_choices(programs, dims, scope))
}

# What the preload builds: the choices with nothing picked. Every session asks
# for them as it starts, on whatever page it opened, and the first session of
# a process counted them itself, 1.3 of its seconds (ISSUES M75).
headcount_preload_jobs <- function(programs, dims) {
  list(headcount_choices_job(programs, dims))
}

# ── Server ───────────────────────────────────────────────────────────────────

headcountServer <- function(id, programs, dims, in_progress_terms, error_handler = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    hc_has_run <- reactiveVal(FALSE)

    output$output <- renderUI({
      if (!hc_has_run()) {
        return(empty_state("Select a department, major, or program, then click Update Headcount."))
      }
      tagList(
        cedar_definition_panel("program-headcount", "How to read these charts"),
        uiOutput(ns("download_ui")),
        card(
          card_header("Undergraduate Headcount"),
          style = "height:100vh; min-height:100vh; overflow-y:auto;",
          plotlyOutput(ns("undergrad_plot"))
        ),
        card(
          card_header("Graduate Headcount"),
          style = "height:100vh; min-height:100vh; overflow-y:auto;",
          plotlyOutput(ns("grad_plot"))
        )
      )
    })

    # The Major / Minor / Concentration choices for the scope picked so far,
    # one branch call (headcount_filter_choices()): majors and minors by program
    # code, renames joined, a department's own programs only.
    program_labels <- reactiveVal(character(0))
    update_program_choices <- function(which = c("major", "minor", "concentration")) {
      # Shared by every session (cedar_shared_result(), ISSUES I80); the
      # choices with nothing picked are already there, built at start.
      job <- headcount_choices_job(programs, dims, list(
        college = input$college, dept_code = input$dept,
        major_codes = input$major, minor_codes = input$minor))
      choices <- cedar_shared_result(job$key, job$build)
      # Code to label, so the scope bar names a picked program as the picker did.
      known <- c(choices$major, choices$minor)
      program_labels(c(stats::setNames(names(known), known),
                       program_labels()[setdiff(names(program_labels()), known)]))
      for (key in which) {
        updateSelectizeInput(session, key, choices = choices[[key]],
                             selected = intersect(input[[key]] %||% character(0),
                                                  unname(choices[[key]])),
                             server = TRUE)
      }
    }

    # College changes narrow the departments and every program list.
    observeEvent(input$college, {
      if (cedar_logging_enabled) {
        write_log("INFO", "data_filter", "headcount_college", session$token, list(
          college = input$college
        ))
      }

      filtered_data <- programs
      if (!is.null(input$college) && length(input$college) > 0) {
        filtered_data <- filtered_data %>% filter(student_college %in% input$college)
      }

      available_codes <- filtered_data %>%
        filter(!is.na(dept_code), dept_code != "") %>%
        distinct(dept_code) %>%
        pull(dept_code)
      filtered_choices <- .dept_choices[.dept_choices %in% available_codes]

      updateSelectizeInput(session, "dept",
                           choices = filtered_choices,
                           selected = intersect(input$dept %||% character(0), unname(filtered_choices)),
                           server = TRUE)
      update_program_choices()
    }, ignoreInit = FALSE, ignoreNULL = FALSE)

    observeEvent(input$dept, {
      if (cedar_logging_enabled) {
        write_log("INFO", "data_filter", "headcount_dept", session$token, list(
          dept = input$dept
        ))
      }
      update_program_choices()
    }, ignoreInit = TRUE, ignoreNULL = FALSE)

    # A picked major narrows the minors to those its students hold; a picked
    # minor narrows the concentrations.
    observeEvent(input$major, update_program_choices(c("minor", "concentration")),
                 ignoreInit = TRUE, ignoreNULL = FALSE)
    observeEvent(input$minor, update_program_choices("concentration"),
                 ignoreInit = TRUE, ignoreNULL = FALSE)

    # A dozen colleges: the browser holds the list, so the session's college
    # can be put in from it (www/cedar-session-scope.js).
    updateSelectizeInput(session, "college",
                         choices = sort(unique(programs$student_college[!is.na(programs$student_college) & programs$student_college != ""])))
    updateSelectizeInput(session, "dept",
                         choices = .dept_choices,
                         server = TRUE)
    # Home campus: the values are the declarations' own (Banner's names, not
    # codes), labelled as every campus box is; it opens on the main campus,
    # through the campus file's names for it.
    .campus_choices <- cedar_campus_choices(programs, col = "student_campus")
    updateSelectizeInput(session, "campus",
                         choices = .campus_choices,
                         selected = unname(.campus_choices[cedar_campus_code_from_source(.campus_choices) %in% CEDAR_CAMPUS_MAIN]),
                         server = TRUE)

    hc_data_rv <- reactiveVal(NULL)

    # Scope stripe — matches Regstats/Waitlists/Cancellations/Open Seats so the
    # counting scope for the headcount tables is visible on screen.
    output$scope_summary <- renderUI({
      result <- hc_data_rv()
      if (is.null(result) || is.null(result$data) || !is.data.frame(result$data)) {
        return(div(class = "scope-bar scope-bar-placeholder",
                   "Set filters and click Update Headcount to see the current scope."))
      }

      # What the run counted, in words, and what was picked for it -- both read
      # off the result, not the inputs: a control changed since (or a college
      # put in from another page, before its run) is not part of what is on show.
      described <- describe_headcount_scope(result$scope, in_progress_terms)
      selected <- result$selected

      # The codes behind each department the run counted, by name, from the
      # mapping files: the same block Dept Trends and the Dept Dashboard show.
      codes <- if (length(result$scope$dept_codes)) {
        unit_codes_scope(unit_mapping_rows(result$scope$dept_codes, cedar_institution_files))
      }
      tagList(
        headcount_scope_bar(described,
                            scope_chip("Selected", if (length(selected)) selected else "everything")),
        codes)
    })

    output$download_ui <- renderUI({
      result <- hc_data_rv()
      if (is.null(result) || is.null(result$data) || !is.data.frame(result$data) ||
          nrow(result$data) == 0) {
        return(NULL)
      }

      div(class = "download-row",
        downloadButton(
          ns("download_headcount"),
          "Download headcount CSV",
          class = "btn btn-outline-secondary btn-sm"
        )
      )
    })

    output$download_headcount <- downloadHandler(
      filename = function() {
        scope <- c(input$dept, input$major, input$minor, input$concentration,
                   input$college, input$campus)
        scope <- scope[!is.na(scope) & nzchar(scope)]
        scope <- if (length(scope) > 0) paste(scope, collapse = "-") else "all"
        scope <- gsub("[^A-Za-z0-9_-]+", "-", scope)
        paste0("cedar-headcount-", tolower(scope), ".csv")
      },
      content = function(file) {
        utils::write.csv(format_headcount_export(hc_data_rv()), file, row.names = FALSE)
      }
    )

    # Copy-shareable-link observer intentionally removed: Headcount's cascading
    # server-side selectizes don't restore reliably from a URL yet. See AGENTS.md
    # "URL deep links & shareable state" for the general mechanism and why
    # Headcount deviates.

    observeEvent(input$button, {
      hc_has_run(TRUE)
      log_report_generation(session, "headcount", list(
        college       = input$college,
        dept          = input$dept,
        campus        = input$campus,
        major         = input$major,
        minor         = input$minor,
        concentration = input$concentration
      ))

      timer <- start_report_timer("headcount", list(
        college = input$college,
        dept    = input$dept
      ))

      if (is.null(programs)) {
        end_report_timer(timer, success = FALSE)
        signal_load_complete(session, id, error = TRUE)
        showNotification("cedar_programs data is NULL!", type = "error", duration = 5)
        return(NULL)
      }

      cedar_debug("[headcount] Counting heads with major:", toString(input$major),
                  " minor:", toString(input$minor),
                  " concentration:", toString(input$concentration))

      opt <- list(
        shiny         = TRUE,
        college       = input$college,
        dept_code     = input$dept,
        campus        = input$campus,
        major_codes   = input$major,
        minor_codes   = input$minor,
        concentration = input$concentration
      )

      result <- tryCatch({
        hc_result <- get_headcount(programs, opt, dims = dims)
        # Build plots here too, so the timer/overlay covers the actual slow part
        # (per-program subplot generation), not just the data filter/summarize step.
        hc_result$plots <- make_headcount_plots_by_level(hc_result)
        # What was picked for this run, named as the pickers named it.
        labels <- program_labels()
        picked <- c(input$major, input$minor)
        hc_result$selected <- c(input$college, input$dept,
                                ifelse(picked %in% names(labels), labels[picked], picked),
                                input$concentration)
        hc_result
      }, error = function(e) {
        if (is.function(error_handler)) {
          error_handler(e, "[headcount] headcount_calculation")
        } else {
          message("[headcount] Error: ", conditionMessage(e))
          showNotification(paste("Error:", conditionMessage(e)), type = "error", duration = 8)
        }
        tryCatch(end_report_timer(timer, success = FALSE, error = e), error = function(te) {
          message("[headcount] Error ending timer: ", te$message)
        })
        signal_load_complete(session, id, error = TRUE)
        return(NULL)
      })

      if (!is.null(result)) {
        duration_sec <- end_report_timer(timer, result = result)
        signal_load_complete(session, id, duration_sec = duration_sec)
      }

      if (!is.null(result) && nrow(result$data) == 0) {
        showNotification("No data found for the selected filters.", type = "warning", duration = 5)
      }
      hc_data_rv(result)
    }, ignoreNULL = TRUE, ignoreInit = TRUE)

    output$undergrad_plot <- renderPlotly({
      data <- hc_data_rv()
      req(data)
      data$plots$undergrad
    })
    output$grad_plot <- renderPlotly({
      data <- hc_data_rv()
      req(data)
      data$plots$graduate
    })
  })
}
