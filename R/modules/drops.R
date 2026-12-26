# Courses > Drops (Shiny module)
#
# How many students drop courses, and in which courses? Term by term, one term
# type at a time: early drops, of every registration, and late withdrawals, of
# the students at census (At a Glance), then the same two read by the course's
# college, level, section length or campus (Where), then course by course in
# the latest complete term, and the courses above their usual (Which Courses),
# then by the students who dropped: class standing, first term or continuing,
# credit load, major (Who Drops), over the terms with grades.
# A term that has not ended is drawn as a point of its own, "so far". For
# deciding which courses and sections to plan for, never for reaching
# individual students.
#
# The page opens with its answer: it reads the opening scope as soon as the
# tab is open, and that scope is built in the background when the app starts
# (drops_preload_jobs(), called from global.R). No business logic here:
# R/features/drops.R builds the payload over cedar_course_terms (and
# cedar_attempts with cedar_student_terms, for who drops) and
# R/features/drops-view.R shapes what is drawn.
#
# Exported functions:
#   dropsUI(id, campuses, terms),
#   dropsServer(id, course_terms, attempts, student_terms, dims, edges, formats, thresholds, active)
#   drops_payload_job(tables, term_type, campus, from_term, to_term)
#   drops_preload_jobs(tables, campuses, terms)

# ── UI ───────────────────────────────────────────────────────────────────────

# campuses  the teaching campuses to offer; the default ones are selected, and
#           none selected reads every campus.
# terms     the terms with registrations, offered as the first and last term read.
dropsUI <- function(id, campuses, terms) {
  ns <- NS(id)
  terms <- sort(unique(as.integer(terms)))
  # The opening values are the scope the preload builds: one source for both.
  opens_on <- drops_default_scope(campuses, terms)
  # A measure's row: its one figure beside its line (or what to say where a
  # scope has nothing to draw), and the terms folded under. The ids are
  # written out, so the browser suites' check finds them.
  row <- function(card, chart, table = NULL, table_holds = NULL) {
    tagList(
      div(class = "trend-row trend-row--takeaway", uiOutput(ns(card)), uiOutput(ns(chart))),
      if (!is.null(table)) cedar_data_panel(reactable::reactableOutput(ns(table)), description = table_holds))
  }
  tagList(
    filter_bar(
      "Drops",
      "How many registrations end in an early drop or a late withdrawal, term by term, and in which courses.",
      fluidRow(
        cedar_rate_scope_inputs(ns, "dp", c("campus", "from_term", "to_term", "term_type"),
          choices = list(campus = campuses, from_term = terms, to_term = terms, term_type = DROPS_TERM_TYPES),
          selected = opens_on[c("campus", "from_term", "to_term", "term_type")],
          widths = c(campus = 3, term_type = 2)),
        column(3, filter_actions(
          cedar_requires(actionButton(ns("dp_button"), "Show Drops", class = "btn-primary", icon = icon("play")),
                         c(ns("dp_from_term"), ns("dp_to_term")), "Pick the From and To terms first."),
          cedar_link_menu(ns("dp_copy_url"))))
      ),
      # What the page read, as facts (describe_drops_scope()).
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    cedar_loading_overlay(
      ns("load"), run_button = ns("dp_button"), open_on_show = TRUE, emoji = "\U0001f343",
      loading_label = "Counting every term's drops and withdrawals…",
      dashboard_section(
        "Dropped Early",
        "Of each term's registrations, how many were dropped before the drop deadline?",
        method = uiOutput(ns("method_early")), concept = "drops.early",
        row("early_card", "early_chart", "early_table", "Each term's registrations and early drops.")),
      dashboard_section(
        "Withdrew Late",
        "Of the students still in a course at census, how many withdrew after the drop deadline?",
        method = uiOutput(ns("method_late")), concept = "drops.late",
        row("late_card", "late_chart", "late_table", "Each term's students at census and late withdrawals.")),
      dashboard_section(
        "Where They Drop",
        "Which colleges, course levels, section lengths and campuses have the most drops and withdrawals for their size?",
        method = uiOutput(ns("method_where")), concept = "drops.where",
        radioButtons(ns("dp_by"), "Read by", choices = DROPS_BY, inline = TRUE),
        dashboard_subsection(
          "Dropped Early",
          "Each group's share of its registrations dropped early, beside every course.",
          row("where_early_card", "where_early_chart")),
        dashboard_subsection(
          "Withdrew Late",
          "Each group's share of its students at census who withdrew late, beside every course.",
          row("where_late_card", "where_late_chart")),
        uiOutput(ns("where_table_panel"))
      ),
      dashboard_section(
        "Which Courses",
        "Which courses lost the most students in the latest term with grades, and which lost more than they usually do?",
        method = uiOutput(ns("method_courses")), concept = "drops.courses",
        # Each sentence names the term, so the server writes it.
        dashboard_subsection(
          "Most Students Lost",
          uiOutput(ns("courses_lede"), container = tags$p, class = "cedar-dashboard-subsection-description"),
          uiOutput(ns("courses_panel"))),
        dashboard_subsection(
          "More Than Their Usual",
          uiOutput(ns("usual_lede"), container = tags$p, class = "cedar-dashboard-subsection-description"),
          uiOutput(ns("usual_panel")))
      ),
      dashboard_section(
        "Who Drops",
        "Which students drop and withdraw most for their numbers: by class standing, first term, credit load and major?",
        method = uiOutput(ns("method_who")), concept = "drops.who",
        radioButtons(ns("dp_who"), "Read by", choices = DROPS_WHO, inline = TRUE),
        # A student's credit load is counted after their early drops, so
        # credit load reads late withdrawals only (drops_by_reads()).
        conditionalPanel(
          "input.dp_who !== 'load'", ns = ns,
          dashboard_subsection(
            "Dropped Early",
            "Each group's share of its registrations dropped early, beside every student.",
            row("who_early_card", "who_early_chart"))),
        dashboard_subsection(
          "Withdrew Late",
          "Each group's share of its students at census who withdrew late, beside every student.",
          row("who_late_card", "who_late_chart")),
        uiOutput(ns("who_table_panel"))
      )
    )
  )
}

# ── Shared results ───────────────────────────────────────────────────────────
#
# A scope's payload is the same for every session, so it is built once and
# shared (cedar_shared_result()). The server's reactive and the startup
# preload make their jobs here, so the result built ahead is the one the page
# asks for.
#
# tables   named list: course_terms, attempts, student_terms, dims, edges,
#          formats, thresholds (as dropsServer() takes them).

DROPS_TABLES <- c("course_terms", "attempts", "student_terms", "dims", "edges", "formats", "thresholds")

# The payload for one term type, teaching campuses and term range.
drops_payload_job <- function(tables, term_type, campus, from_term, to_term) {
  missing <- setdiff(DROPS_TABLES, names(tables)[!vapply(tables, is.null, logical(1))])
  if (length(missing) > 0L) {
    stop("[drops.R] The Drops page needs: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  scope <- drops_page_scope(term_type, campus, from_term, to_term)
  opt <- drops_page_opt(scope, tables$edges, tables$thresholds)
  list(key = list("drops", scope$term_type, scope$campus, scope$from_term, scope$to_term, opt$thresholds),
       build = function() build_drops(tables$course_terms, tables$attempts, tables$student_terms, tables$dims,
                                      tables$formats, opt))
}

# What the preload builds: the scope the page opens on.
drops_preload_jobs <- function(tables, campuses, terms) {
  opens_on <- drops_default_scope(campuses, terms)
  list(drops_payload_job(tables, opens_on$term_type, opens_on$campus, opens_on$from_term, opens_on$to_term))
}

# ── Server ───────────────────────────────────────────────────────────────────

# course_terms   cedar_course_terms: each course-term's registrations, drops
#                and students at census.
# attempts, student_terms
#                cedar_attempts and cedar_student_terms: each registration's
#                student, and the group they were in, for who drops.
# dims, edges    cedar_dims and the data edges.
# formats        CEDAR_SECTION_FORMATS: how long each part of term runs.
# thresholds     the screen's limits (cedar_regstats_thresholds: Regstats'
#                standard ones), for the courses above their usual.
# active         reactive: TRUE while Drops is the open tab.
dropsServer <- function(id, course_terms, attempts, student_terms, dims, edges, formats, thresholds, active) {
  moduleServer(id, function(input, output, session) {
    tables <- list(course_terms = course_terms, attempts = attempts, student_terms = student_terms, dims = dims,
                   edges = edges, formats = formats, thresholds = thresholds)

    cedar_copy_url_observer(input, session, "dp_copy_url", spec_title = "Drops",
                            values_fn = function() list(term_type = input$dp_term_type, campus = input$dp_campus,
                                                        from_term = input$dp_from_term, to_term = input$dp_to_term,
                                                        by = input$dp_by, who = input$dp_who))

    # The page shows the opening scope when it is first opened, then whatever
    # the controls hold when Show Drops is pressed (or a link restores them).
    run <- cedar_run_trigger(input, session, "dp_button", spec_title = "Drops")
    shown <- cedar_shown_scope(input, session, run, active,
                               c("dp_term_type", "dp_campus", "dp_from_term", "dp_to_term"), spec_title = "Drops")

    # Shared by every session: the tables are fixed for the life of the
    # process. No campus picked reads every campus.
    payload <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$dp_term_type, s$dp_from_term, s$dp_to_term)
      if (as.integer(s$dp_from_term) > as.integer(s$dp_to_term)) {
        showNotification("Drops: the From term is after the To term.", type = "warning",
                         duration = 6, id = "drops_term_order")
        req(FALSE)
      }
      job <- drops_payload_job(tables, s$dp_term_type, s$dp_campus, s$dp_from_term, s$dp_to_term)
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "drops", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Drops:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })
    by <- reactive({ req(input$dp_by %in% DROPS_BY); input$dp_by })
    who <- reactive({ req(input$dp_who %in% DROPS_WHO); input$dp_who })

    output$scope <- renderUI({
      p <- payload(); req(p)
      headcount_scope_bar(describe_drops_scope(p, edges))
    })
    notes <- function(...) do.call(cedar_method_notes, drops_method_notes(...))
    # A chart where its scope has terms to draw; where it has none, what to
    # say in its place (absent: a function of the payload), so no chart frame
    # stands empty.
    chart <- function(chart_id, plot_id, rows, absent) {
      output[[chart_id]] <- renderUI({
        p <- payload(); req(p)
        if (nrow(rows()) == 0L) return(empty_state(absent(p)))
        plotly::plotlyOutput(session$ns(plot_id), height = "340px")
      })
    }

    # ── At a Glance: one measure a section ──
    glance_row <- function(measure, chart_id, plot_id) {
      m <- DROPS_MEASURES[[measure]]
      rows <- reactive({ p <- payload(); req(p); prepare_drops_glance_plot_data(p, measure) })
      output[[paste0(measure, "_card")]] <- renderUI({
        p <- payload(); req(p)
        cedar_takeaway(drops_glance_takeaway(p, measure),
                       absent = "No complete term has enough students to show.")
      })
      chart(chart_id, plot_id, rows, function(p) paste0("No term in this scope has ", p$meta$min_term_n,
                                                         " students at census, so there is no line to draw."))
      output[[plot_id]] <- plotly::renderPlotly({
        p <- payload(); req(p, nrow(rows()) > 0L)
        mark_plotly_terms(plot_rate_lines(rows(), m$y_title), drops_in_progress_labels(p))
      })
      output[[paste0(measure, "_table")]] <- reactable::renderReactable({
        p <- payload(); req(p)
        .dfw_rates_table(drops_glance_table(p, measure), list(
          term = reactable::colDef(name = "Term", minWidth = 130),
          n = cedar_count_coldef(if (measure == "early") "Registrations" else "Students at census"),
          k = cedar_count_coldef(m$line),
          share = cedar_percent_coldef("Share")
        ), page_size = 25L)
      })
      output[[paste0("method_", measure)]] <- renderUI({ p <- payload(); req(p); notes(p, measure) })
    }
    glance_row("early", "early_chart", "early_plot")
    glance_row("late", "late_chart", "late_plot")

    # ── Where and Who: the same two, a line a group ──
    # part     "where" (groups of courses, DROPS_BY) or "who" (groups of
    #          students, DROPS_WHO); the outputs' ids begin with it.
    # grouping the part's switch (a reactive).
    # plots, table  the ids of its two plots (by measure) and its table,
    #          written out so the browser suites' check finds them.
    group_rows <- function(part, grouping, groupings, plots, table_id) {
      # Who reads the terms with grades only: a scope with none has no students
      # placed, and its charts say so.
      read <- function(p) part == "where" || !is.null(p$who)
      for (measure in names(DROPS_MEASURES)) local({
        measure <- measure
        m <- DROPS_MEASURES[[measure]]
        id <- function(what) paste0(part, "_", measure, "_", what)
        rows <- reactive({
          p <- payload(); req(p)
          if (!read(p)) return(tibble::tibble())
          prepare_drops_where_plot_data(p, grouping(), measure)
        })
        output[[id("card")]] <- renderUI({
          p <- payload(); req(p, read(p))
          cedar_takeaway(drops_where_takeaway(p, grouping(), measure),
                         absent = "No group has enough students in a complete term to show.")
        })
        chart(id("chart"), plots[[measure]], rows, function(p) {
          if (!read(p)) return("No term in this scope has ended yet.")
          paste0("No group has ", p$meta$min_term_n, " students at census in a complete term, ",
                 "so there is no line to draw.")
        })
        output[[plots[[measure]]]] <- plotly::renderPlotly({
          p <- payload(); req(p, nrow(rows()) > 0L)
          # One scale for every grouping the switch offers.
          plotly::layout(plot_rate_lines(rows(), m$y_title),
                         yaxis = list(range = drops_where_range(p, measure, groupings)))
        })
      })
      name <- function() names(groupings)[groupings == grouping()]
      table <- reactive({ p <- payload(); req(p, read(p)); drops_where_table(p, grouping()) })
      # Its description names the term, so the server writes it.
      output[[paste0(part, "_table_panel")]] <- renderUI({
        t <- table(); req(t)
        cedar_data_panel(reactable::reactableOutput(session$ns(table_id)),
                         description = paste0("Every ", drops_group_noun(grouping()), " in ", fmt_term(t$term),
                                              ", including those too small to draw, and each share's trend."))
      })
      output[[table_id]] <- reactable::renderReactable({
        t <- table(); req(t)
        cols <- list(
          group = reactable::colDef(name = name(), minWidth = 200),
          registrations = cedar_count_coldef("Registrations"),
          early_drops = cedar_count_coldef("Early drops"),
          early_share = cedar_percent_coldef("Share"),
          early_trend = reactable::colDef(name = "Trend", minWidth = 120),
          at_census = cedar_count_coldef("At census"),
          late_withdrawals = cedar_count_coldef("Late withdrawals"),
          late_share = cedar_percent_coldef("Share"),
          late_trend = reactable::colDef(name = "Trend", minWidth = 120))
        # A grouping that does not read early drops has no early columns.
        bands <- list(
          early = reactable::colGroup(name = "Dropped early",
                                      columns = c("registrations", "early_drops", "early_share", "early_trend")),
          late = reactable::colGroup(name = "Withdrew late",
                                     columns = c("at_census", "late_withdrawals", "late_share", "late_trend")))
        read <- vapply(bands, function(g) all(g$columns %in% names(t$rows)), logical(1))
        .dfw_rates_table(t$rows, cols[names(t$rows)], page_size = 25L, searchable = part == "who",
                         columnGroups = unname(bands[read]))
      })
      output[[paste0("method_", part)]] <- renderUI({ p <- payload(); req(p, read(p)); notes(p, part, grouping()) })
    }
    group_rows("where", by, DROPS_BY, c(early = "where_early_plot", late = "where_late_plot"), "where_table")
    group_rows("who", who, DROPS_WHO, c(early = "who_early_plot", late = "who_late_plot"), "who_table")

    # ── Which Courses: the latest complete term, course by course ──
    course_cols <- function() list(
      course = reactable::colDef(name = "Course", minWidth = 110),
      campus = reactable::colDef(name = "Campus", minWidth = 80),
      college = reactable::colDef(name = "College", minWidth = 170),
      length = reactable::colDef(name = "Section length", minWidth = 120))
    courses <- reactive({ p <- payload(); req(p); drops_courses_table(p) })
    usual <- reactive({ p <- payload(); req(p); drops_usual_table(p) })
    output$courses_lede <- renderText({
      t <- courses()
      if (is.null(t)) return("No term in this scope has ended yet.")
      paste0("Every course that lost a student in ", fmt_term(t$term), ", the most withdrawals first.")
    })
    output$courses_panel <- renderUI({
      t <- courses(); req(t)
      if (nrow(t$rows) == 0L) return(empty_state(paste0("No course lost a student in ", fmt_term(t$term), ".")))
      reactable::reactableOutput(session$ns("courses_table"))
    })
    output$courses_table <- reactable::renderReactable({
      t <- courses(); req(t, nrow(t$rows) > 0L)
      .dfw_rates_table(t$rows, c(course_cols(), list(
        registrations = cedar_count_coldef("Registrations"),
        early_drops = cedar_count_coldef("Early drops"),
        early_share = cedar_percent_coldef("Share"),
        early_usual_share = cedar_percent_coldef("Usual share"),
        at_census = cedar_count_coldef("At census"),
        late_withdrawals = cedar_count_coldef("Late withdrawals"),
        late_share = cedar_percent_coldef("Share"),
        late_usual_share = cedar_percent_coldef("Usual share"))),
        page_size = 15L, searchable = TRUE, columnGroups = list(
          reactable::colGroup(name = "Dropped early",
                              columns = c("registrations", "early_drops", "early_share", "early_usual_share")),
          reactable::colGroup(name = "Withdrew late",
                              columns = c("at_census", "late_withdrawals", "late_share", "late_usual_share"))))
    })
    output$usual_lede <- renderText({
      t <- usual()
      if (is.null(t)) return("No term in this scope has ended yet.")
      paste0("The courses that lost more students in ", fmt_term(t$term),
             " than in their earlier terms, by more than those terms varied.")
    })
    output$usual_panel <- renderUI({
      t <- usual(); req(t)
      if (nrow(t$rows) == 0L) return(empty_state(paste0("No course lost more students than its usual in ",
                                                        fmt_term(t$term), ".")))
      reactable::reactableOutput(session$ns("usual_table"))
    })
    output$usual_table <- reactable::renderReactable({
      t <- usual(); req(t, nrow(t$rows) > 0L)
      .dfw_rates_table(t$rows, c(course_cols(), list(
        what = reactable::colDef(name = "Students who", minWidth = 120),
        count = cedar_count_coldef(fmt_term(t$term)),
        # Both at one decimal, as Regstats shows the same two numbers.
        usual = reactable::colDef(name = "Usual", align = "right", format = reactable::colFormat(digits = 1)),
        earlier_terms = cedar_count_coldef("Earlier terms"),
        past = reactable::colDef(name = "Above its usual range by", align = "right", minWidth = 130,
                                 format = reactable::colFormat(digits = 1)),
        share = cedar_percent_coldef("Share"),
        usual_share = cedar_percent_coldef("Usual share"))), page_size = 15L)
    })
    output$method_courses <- renderUI({ p <- payload(); req(p, p$courses); notes(p, "courses") })

    payload
  })
}
