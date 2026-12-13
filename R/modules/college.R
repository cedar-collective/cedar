# College (Shiny module)
#
# One college beside the university, in two parts kept apart: the students
# whose major is in it and the courses it teaches. A thin page that links out:
# each figure is the one its own page draws (Retention, Graduation, DFW
# Rates), read from the result that page builds at the scope it opens on, and
# each part links to that page. A college is set beside its own past and the
# university, never ranked against other colleges. No business logic here:
# R/features/college-page.R picks the college's lines out of those results.
#
# The results are those pages' own, under the same keys (the jobs their
# modules define, college_page_jobs()): Retention's, DFW Rates' and
# Graduation's at the scope each opens on are built when the app starts, so
# only the college's three groups who left are built here, the first time
# anyone asks for that college.
#
# Exported functions:
#   collegeUI(id, choices), collegeServer(id, ...)
#   college_page_jobs(tables, college, home_campuses, dfw_offers)

# ── UI ───────────────────────────────────────────────────────────────────────

# choices  college_page_choices(): college codes named "Name (CODE)".
collegeUI <- function(id, choices) {
  ns <- NS(id)
  # One line: its card, chart, data and link (ids written out, so the
  # browser suites' selector check can find them).
  line <- function(card, plot, table, link) {
    tagList(
      uiOutput(ns(card)),
      plotly::plotlyOutput(ns(plot), height = "340px"),
      cedar_data_panel(reactable::reactableOutput(ns(table)),
                       description = "Each term's counts, the college beside the university."),
      uiOutput(ns(link))
    )
  }
  tagList(
    filter_bar(
      "College",
      "One college beside the university: the students in its majors and the courses it teaches.",
      fluidRow(
        # The session's college is preselected here; the page reads it on its run.
        column(4, cedar_carried_input(
          selectizeInput(ns("cp_college"), "College", choices = c("Pick a college" = "", choices)), "college")),
        column(2, filter_actions(
          cedar_requires(actionButton(ns("cp_button"), "Show College", class = "btn-primary", icon = icon("play")),
                         ns("cp_college"), "Pick a college first."),
          cedar_link_menu(ns("cp_copy_url"))))
      ),
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    cedar_loading_overlay(
      ns("load"), run_button = ns("cp_button"), emoji = "\U0001f3db",
      loading_label = "Reading the college's students and courses…",
      dashboard_section(
        "Students in Its Majors",
        "How the students whose major is in the college fare, beside every student.",
        concept = "college.students",
        dashboard_subsection(
          "Coming Back the Next Term",
          "The share of its students who came back the next term, term by term.",
          method = uiOutput(ns("method_returning")),
          line("returning_card", "returning_plot", "returning_table", "returning_link")
        ),
        dashboard_subsection(
          "Leaving Without a Degree",
          "The students who left with most of a degree's credits, and no degree.",
          method = uiOutput(ns("method_leaving")),
          reactable::reactableOutput(ns("leaving_table")),
          uiOutput(ns("leaving_link"))
        )
      ),
      dashboard_section(
        "Courses It Teaches",
        "How the students in the college's courses do, whatever their major, beside every course.",
        concept = "college.courses",
        dashboard_subsection(
          "DFW Grades in Lower-Division Courses",
          "The share of attempts in its lower-division courses that ended in a D, F or W, term by term.",
          method = uiOutput(ns("method_dfw")),
          line("dfw_card", "dfw_plot", "dfw_table", "dfw_link")
        )
      )
    )
  )
}

# ── Jobs ─────────────────────────────────────────────────────────────────────

# The results the page reads, each the job its own page makes for the scope it
# opens on, so a result built ahead for that page is the one read here.
#   tables         list(retention, dfw, graduation): each page's own tables.
#   home_campuses  the students' home campuses Retention and Graduation offer.
#   dfw_offers     DFW Rates' campuses and graded terms (cedar_dfw_rates_offers).
college_page_jobs <- function(tables, college, home_campuses, dfw_offers) {
  r <- retention_default_scope(home_campuses)
  d <- dfw_rates_default_scope(dfw_offers$campuses, dfw_offers$terms)
  g <- graduation_default_scope(home_campuses)
  list(retention = retention_payload_job(tables$retention, r),
       dfw = dfw_rates_payload_job(tables$dfw, d$term_type, d$campus, d$from_term, d$to_term),
       graduation_all = graduation_groups_job(tables$graduation, g$level, g$campus),
       graduation_college = graduation_groups_job(tables$graduation, g$level, g$campus, college = college))
}

# The links out: each page as it opens, Graduation set to the college.
.college_links <- function(college, home_campuses, dfw_offers) {
  r <- retention_default_scope(home_campuses)
  d <- dfw_rates_default_scope(dfw_offers$campuses, dfw_offers$terms)
  g <- graduation_default_scope(home_campuses)
  list(
    returning = paste0("?", cedar_share_query("retention", list(campus = r$campus, level = r$level,
                                                                term_type = r$term_type))),
    leaving = paste0("?", cedar_share_query("graduation", list(campus = g$campus, college = college,
                                                               level = g$level))),
    dfw = paste0("?", cedar_share_query("dfw-rates", list(term_type = d$term_type, campus = d$campus,
                                                          from_term = d$from_term, to_term = d$to_term))))
}

# ── Server ───────────────────────────────────────────────────────────────────

# student_terms, attempts, degrees, programs, applicants, terms, dims, edges,
# boards   the tables Retention, DFW Rates and Graduation read (as their
#          servers take them).
# home_campuses, dfw_offers  as college_page_jobs() takes them.
# active   reactive: TRUE while College is the open tab.
collegeServer <- function(id, student_terms, attempts, degrees, programs, applicants, terms, dims, edges, boards,
                          home_campuses, dfw_offers, active) {
  moduleServer(id, function(input, output, session) {
    tables <- list(
      retention = list(student_terms = student_terms, attempts = attempts, degrees = degrees, programs = programs,
                       applicants = applicants, edges = edges),
      dfw = list(attempts = attempts, student_terms = student_terms, dims = dims, edges = edges),
      graduation = list(student_terms = student_terms, programs = programs, degrees = degrees, terms = terms,
                        dims = dims, edges = edges, attempts = attempts, boards = boards))

    cedar_copy_url_observer(input, session, "cp_copy_url", spec_title = "College",
                            values_fn = function() list(college = input$cp_college))
    run <- cedar_run_trigger(input, session, "cp_button", spec_title = "College")
    shown <- cedar_shown_scope(input, session, run, active, "cp_college", spec_title = "College")

    # The page reads nothing until a college is picked and run.
    page <- reactive({
      s <- shown()
      req(isTRUE(active()), s, nzchar(s$cp_college %||% ""))
      college <- s$cp_college
      jobs <- college_page_jobs(tables, college, home_campuses, dfw_offers)
      cedar_with_loading(session, session$ns("load"), report_type = "college", tryCatch({
        r <- lapply(jobs, function(job) cedar_shared_result(job$key, job$build))
        build_college_page(college, dims, r$retention, r$dfw, r$graduation_college, r$graduation_all)
      }, error = function(e) {
        showNotification(paste("College:", conditionMessage(e)), type = "error", duration = 10)
        NULL
      }))
    })
    links <- reactive({ p <- page(); req(p); .college_links(p$college, home_campuses, dfw_offers) })

    output$scope <- renderUI({
      p <- page(); req(p)
      s <- p$scopes
      headcount_scope_bar(list(
        College = paste0(p$college_name, " (", p$college, ")"),
        Students = paste0("majors in it, home campus ", paste(s$retention$campus, collapse = " and ")),
        Courses = paste0("taught by it, at ", paste(s$dfw$campus, collapse = " and ")),
        `Settled through` = fmt_term(s$retention$edge),
        `Grades through` = fmt_term(s$dfw$graded_edge)))
    })

    # One line (coming back; DFW grades): its card, chart, data and link.
    lapply(c("returning", "dfw"), function(part) {
      words <- COLLEGE_PAGE_LINES[[part]]
      output[[paste0(part, "_card")]] <- renderUI({
        p <- page(); req(p)
        div(class = "finding-card-row", .college_card(college_line_card(p, part), p$college_name, words$rate))
      })
      output[[paste0(part, "_plot")]] <- plotly::renderPlotly({
        p <- page(); req(p)
        plot_rate_lines(prepare_college_line_plot_data(p, part), words$y_title)
      })
      output[[paste0(part, "_table")]] <- reactable::renderReactable({
        p <- page(); req(p)
        rows <- college_line_table(p, part)
        rows$term <- vapply(rows$term, fmt_term, character(1))
        cols <- list(
          term = reactable::colDef(name = "Term", minWidth = 110),
          college_k = cedar_count_coldef(words$k_col), college_n = cedar_count_coldef(words$n_col),
          college_pct = .dfw_rates_rate_coldef("Rate"),
          university_k = cedar_count_coldef(words$k_col), university_n = cedar_count_coldef(words$n_col),
          university_pct = .dfw_rates_rate_coldef("Rate"))
        groups <- list(
          reactable::colGroup(name = p$college_name, columns = c("college_k", "college_n", "college_pct")),
          reactable::colGroup(name = COLLEGE_PAGE_UNIVERSITY, columns = c("university_k", "university_n", "university_pct")))
        .dfw_rates_table(rows, cols, page_size = 25L, columnGroups = groups)
      })
      output[[paste0(part, "_link")]] <- renderUI({
        req(links())
        .college_link_out(links()[[part]], switch(part,
          returning = "Every college's line, and who came back semester by semester:",
          dfw = "Every college's line, and the courses behind the rate:"),
          switch(part, returning = "Bird's Eye > Retention", dfw = "Bird's Eye > DFW Rates"))
      })
      output[[paste0("method_", part)]] <- renderUI({
        p <- page(); req(p)
        tags$ul(lapply(college_page_method_notes(p, part), tags$li),
                if (part == "dfw") tags$li(cedar_definition_note("dfw")))
      })
    })

    output$leaving_table <- reactable::renderReactable({
      p <- page(); req(p)
      rows <- college_leaving_table(p)
      # Shares of a whole, drawn on its scale (0-1).
      rows$college_pct <- rows$college_pct / 100
      rows$university_pct <- rows$university_pct / 100
      .dfw_rates_table(rows, list(
        label = reactable::colDef(name = "Group", minWidth = 150),
        who = reactable::colDef(name = "Who they are", minWidth = 220),
        college_n = cedar_count_coldef("Left"), college_pct = cedar_share_coldef("Share of those who left"),
        university_n = cedar_count_coldef("Left"), university_pct = cedar_share_coldef("Share of those who left")
      ), page_size = 10L, columnGroups = list(
        reactable::colGroup(name = p$college_name, columns = c("college_n", "college_pct")),
        reactable::colGroup(name = COLLEGE_PAGE_UNIVERSITY, columns = c("university_n", "university_pct"))))
    })
    output$leaving_link <- renderUI({
      req(links())
      .college_link_out(links()$leaving, "Where these students were a year before they left, and what they had left to take:",
                        "Bird's Eye > Graduation, set to this college")
    })
    output$method_leaving <- renderUI({
      p <- page(); req(p)
      tags$ul(lapply(college_page_method_notes(p, "leaving"), tags$li))
    })
  })
}

# A line's latest term: the gap leading, the college's and the university's
# rates as bars, or why the college has no line.
.college_card <- function(card, college_name, rate_words) {
  title <- fmt_term(card$term)
  if (is.na(card$college_pct)) {
    return(cedar_finding_card(title, p(class = "text-note", if (is.na(card$absent)) {
      paste0("The college has no rate in ", title, ".")
    } else card$absent)))
  }
  gap <- round(card$gap, 1)
  bars <- tibble::tibble(
    label = c(college_name, COLLEGE_PAGE_UNIVERSITY),
    share = c(card$college_pct, card$university_pct) / 100,
    text = c(paste0(sprintf("%.1f%%", card$college_pct), " (", fmt_count(card$college_k), " of ",
                    fmt_count(card$college_n), ")"),
             paste0(sprintf("%.1f%%", card$university_pct), " (", fmt_count(card$university_k), " of ",
                    fmt_count(card$university_n), ")")),
    reference = c(FALSE, TRUE))
  cedar_finding_card(
    title,
    headline = if (gap == 0) "No gap" else paste0(if (gap > 0) "+" else "−", sprintf("%.1f", abs(gap)), " points"),
    caption = paste0(rate_words, ", ", if (gap > 0) "above" else if (gap < 0) "below" else "level with",
                     " the university"),
    cedar_compare_bars(bars))
}

.college_link_out <- function(href, words, page_name) {
  p(class = "text-note", words, " ", tags$a(href = href, page_name, .noWS = "after"), ".")
}
