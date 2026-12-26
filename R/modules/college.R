# College (Shiny module)
#
# One college at a glance. First, This Term: what is unusual in its courses
# in one term, Regstats' screens as cards and Worth a Look
# (R/features/this-term-signals.R), for the college or for every college. The
# Term box beside the College box sets that term and nothing else on the
# page: it opens on the term being registered for, which is the term in
# session until registration for the next begins. Then two parts kept apart:
# the students whose major
# is in it and the courses it teaches. Each topic is a row of its own, the full
# width: its one figure (a count topic's lines added together, a rate topic's
# first line) beside the chart of the college's own lines from a Bird's Eye
# page; the data under both, and a link to that page. No business logic here: R/features/college-page.R picks the
# college's lines out of each page's result.
#
# The results are those pages' own, under the same keys (the jobs their
# modules define, college_page_jobs()): Retention's (a fall's and a spring's),
# DFW Rates' and Course Formats' at the scope each opens on are built when the
# app starts. The college's Headcount count and its students at census, in all
# its courses and in its Gen Ed courses, are built here, the first time anyone
# asks for that college, and kept for every session. The overlay names each
# result as it is built, and a run that built nothing is timed apart from one
# that did, so each of its two estimates is read from runs of its own kind.
#
# This Term is built ahead for every college and for all of them, in the term
# it opens on and at the standard settings (college_this_term_preload_jobs(),
# from global.R); another term, or a reader's own levels or thresholds, is
# built when they press Show College, in a few seconds.
#
# Exported functions:
#   collegeUI(id, choices, this_term), collegeServer(id, ...)
#   college_page_jobs(tables, college, home_campuses, dfw_offers)
#   college_this_term_job(tables, scope), college_this_term_preload_jobs(tables, colleges, term, campus, thresholds)

# ── UI ───────────────────────────────────────────────────────────────────────

# The college box's value for every college at once: This Term alone.
COLLEGE_PAGE_ALL <- "all"

# The value of This Term's empty list tab: no screen's list open.
THIS_TERM_LIST_CLOSED <- "closed"

# This Term's three groups of Worth a Look: each one's subsection, chart and
# list (ids written out, so the browser suites' selector check finds them).
COLLEGE_THIS_TERM_FAMILIES <- list(
  short  = c(ui = "tt_short",  plot = "tt_plot_short",  table = "tt_table_short"),
  moving = c(ui = "tt_moving", plot = "tt_plot_moving", table = "tt_table_moving"),
  other  = c(ui = "tt_other",  plot = "tt_plot_other",  table = "tt_table_other"))

# choices    college_page_choices(): college codes named "Name (CODE)".
# this_term  This Term's settings, as the server takes them: the term it opens
#            on (`term`), the terms it offers (`terms`, this_term_choices())
#            and the screens' standard thresholds (`thresholds`).
collegeUI <- function(id, choices, this_term) {
  ns <- NS(id)
  thresholds <- this_term$thresholds
  term_choices <- stats::setNames(as.character(this_term$terms), vapply(this_term$terms, fmt_term, character(1)))
  # One topic, a row: its heading and sentence, its one figure beside its
  # chart (cedar_takeaway()), then its data and links (ids written out, so
  # the browser suites' selector check can find them). A chart of many lines
  # is taller, so its legend fits under it.
  tile <- function(title, sentence, method, latest, plot, table, link, height = "320px") {
    dashboard_subsection(
      title, sentence, method = uiOutput(ns(method)), class = "college-glance-tile",
      div(class = "trend-row trend-row--takeaway",
          uiOutput(ns(latest)),
          plotly::plotlyOutput(ns(plot), height = height)),
      cedar_data_panel(reactable::reactableOutput(ns(table)), description = "Each term's figures, a column group a line."),
      uiOutput(ns(link)))
  }
  threshold_input <- function(key, ...) {
    column(2, numericInput(ns(paste0("cp_", key)), THIS_TERM_THRESHOLDS[[key]], value = thresholds[[key]], ...))
  }
  tagList(
    filter_bar(
      "College",
      "One college at a glance: what is unusual in its courses in one term, then its students and its courses, term by term.",
      fluidRow(
        # The session's college is put in here and runs the page; the page reads it on its run.
        column(4, cedar_carried_input(
          selectizeInput(ns("cp_college"), "College",
                         choices = c("Pick a college" = "", "All colleges" = COLLEGE_PAGE_ALL, choices)),
          "college")),
        # This Term's term: the two parts under This Term read every term.
        column(2, selectizeInput(ns("cp_term"), "Term", choices = term_choices,
                                 selected = as.character(this_term$term))),
        column(2, filter_actions(
          cedar_requires(actionButton(ns("cp_button"), "Show College", class = "btn-primary", icon = icon("play")),
                         c(ns("cp_college"), ns("cp_term"), ns("cp_level")),
                         "Pick a college, or All colleges, a term and at least one course level."),
          cedar_link_menu(ns("cp_copy_url"))))
      ),
      fluidRow(
        column(12, cedar_threshold_fold(ns("cp_threshold_state"), title = "This Term's settings",
          column(2, selectizeInput(ns("cp_level"), "Course levels", multiple = TRUE,
                                   choices = stats::setNames(names(THIS_TERM_LEVELS), THIS_TERM_LEVELS),
                                   selected = THIS_TERM_DEFAULT_LEVEL)),
          threshold_input("min_impacted"),
          threshold_input("pct_sd"),
          threshold_input("chronic_fill_rate", min = 0, max = 1, step = 0.05),
          threshold_input("min_wait"),
          threshold_input("min_sat_terms", min = 1, step = 1)))
      ),
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    # Its runs are timed as college_page: those under "college" (before
    # 2026-12-14) logged a run that built nothing as one that built
    # everything, and an estimate read from both fits neither.
    cedar_loading_overlay(
      ns("load"), run_button = ns("cp_button"), emoji = "\U0001f3db",
      loading_label = "Reading the college's students and courses…",
      report_type = "college_page", fresh_default = 15L, cached_default = 1L,
      cedar_until_run(ns, "Pick a college, or All colleges, then press Show College.",
      dashboard_section(
        "This Term",
        "The courses that look unusual in the term chosen above, each course set against its own earlier terms of the same season.",
        concept = "college.this-term", method = uiOutput(ns("method_this_term")),
        uiOutput(ns("tt_cards")),
        uiOutput(ns("tt_lists")),
        info_panel("How to read these charts",
                   description = "Where a course sits, and its colour, shape and size.",
                   uiOutput(ns("tt_guide"))),
        uiOutput(ns("tt_short")),
        uiOutput(ns("tt_moving")),
        uiOutput(ns("tt_other"))
      ),
      # Every college at once is This Term alone: the two parts below are one
      # college's lines.
      conditionalPanel("!output.cp_one_college", ns = ns,
        empty_state("Pick one college to see its students and the courses it teaches, term by term.")),
      conditionalPanel("output.cp_one_college", ns = ns,
      dashboard_section(
        "Students in Its Majors",
        "How many students have their major in the college, and how they fare.",
        concept = "college.students",
        div(class = "college-glance",
          tile("Majors", "Students whose first major is in the college, each fall.",
               "method_majors", "majors_latest", "majors_plot", "majors_table", "majors_link"),
          tile("Coming Back the Next Term",
               "The share of its first-time students who came back after their 1st, 2nd, 3rd and 5th semesters.",
               "method_returning", "returning_latest", "returning_plot", "returning_table", "returning_link"))
      ),
      dashboard_section(
        "Courses It Teaches",
        "How many students its courses hold, and how they do, whatever their major.",
        concept = "college.courses",
        div(class = "college-glance",
          tile("Students at Census", "Registrations in its courses on the 15th day of classes, each fall.",
               "method_enrollment", "enrollment_latest", "enrollment_plot", "enrollment_table", "enrollment_link"),
          tile("Students in Its Gen Ed Courses",
               "Registrations in its Gen Ed courses on the 15th day of classes, each fall, an area a line.",
               "method_gen_ed", "gen_ed_latest", "gen_ed_plot", "gen_ed_table", "gen_ed_link",
               height = "400px"),
          tile("DFW Grades", "The share of attempts in its lower-division courses that ended in a D, F or W.",
               "method_dfw", "dfw_latest", "dfw_plot", "dfw_table", "dfw_link"),
          tile("How Its Sections Are Delivered",
               "The part of its lower-division attempts in sections taught each way.",
               "method_online", "online_latest", "online_plot", "online_table", "online_link"))
      )))
    )
  )
}

# ── Jobs ─────────────────────────────────────────────────────────────────────

# The results the page reads. Retention's, DFW Rates', Course Formats' and
# Graduation's are the jobs their own pages make for the scope each opens on,
# so a result built ahead for that page is the one read here; the college's
# Headcount count and its students at census are this page's own.
#   tables         list(headcount, retention, census, dfw, formats):
#                  the tables each reads (census with the course dimension,
#                  for its Gen Ed courses).
#   home_campuses  the students' home campuses Retention and Graduation offer.
#   dfw_offers     DFW Rates' campuses and graded terms (cedar_dfw_rates_offers).
college_page_jobs <- function(tables, college, home_campuses, dfw_offers) {
  r <- retention_default_scope(home_campuses)
  d <- dfw_rates_default_scope(dfw_offers$campuses, dfw_offers$terms)
  f <- course_formats_default_scope(dfw_offers$campuses, dfw_offers$terms)
  edge <- tables$census$edges[["last_enrolled_complete"]]
  list(
    majors = list(
      key = list("college_majors", college, r$campus),
      build = function() get_headcount(
        tables$headcount$programs,
        list(college = college,
             campus = college_page_program_campuses(tables$headcount$programs$student_campus, r$campus)),
        group_by = c("term", "student_level", "program_type"), dims = tables$headcount$dims)),
    retention = retention_payload_job(tables$retention, r),
    # The 2nd semester of a fall starter is a spring.
    retention_spring = retention_payload_job(tables$retention, retention_page_scope("spring", r$level, r$campus)),
    enrollment = list(
      key = list("college_census", college, d$campus, d$term_type, edge),
      build = function() get_census_enrollment(tables$census$course_terms, list(
        course_college = college, course_campus = d$campus, term_type = d$term_type,
        data_edges = tables$census$edges, group_cols = "level"))),
    gen_ed = list(
      key = list("college_gen_ed", college, d$campus, d$term_type, edge),
      build = function() college_gen_ed_census(tables$census$course_terms, tables$census$courses,
                                               tables$census$course_codes, list(
        course_college = college, course_campus = d$campus, term_type = d$term_type,
        data_edges = tables$census$edges))),
    dfw = dfw_rates_payload_job(tables$dfw, d$term_type, d$campus, d$from_term, d$to_term),
    formats = course_formats_payload_job(tables$formats, f$term_type, f$campus, f$from_term, f$to_term, f$level))
}

# This Term's result for a scope (this_term_scope()), kept for every session
# under its scope: the college (or every college), the term, the campuses, the
# levels and the thresholds.
#   tables  list(registrations, sections, course_terms, dims).
college_this_term_job <- function(tables, scope) {
  list(key = list("college_this_term", scope$college %||% COLLEGE_PAGE_ALL, scope$term, scope$campus,
                  scope$level, scope$thresholds),
       build = function() build_this_term_signals(tables$registrations, tables$sections, tables$course_terms,
                                                  scope, tables$dims))
}

# What the preload builds: every college at once, then each college, at the
# settings the page opens on (lower division, the standard thresholds). About
# two seconds each on this machine's data.
#   colleges    college_page_choices().
#   term        the term being registered for (cedar_default_reg_term).
#   campus      the teaching campuses read.
#   thresholds  the standard thresholds.
college_this_term_preload_jobs <- function(tables, colleges, term, campus, thresholds) {
  lapply(c(list(NULL), as.list(unname(colleges))), function(college) {
    college_this_term_job(tables, this_term_scope(college, term, campus, THIS_TERM_DEFAULT_LEVEL,
                                                  thresholds, thresholds))
  })
}

# What the overlay names while a job is built, in a phrase after "Reading".
COLLEGE_PAGE_READING <- c(this_term = "what is unusual this term", majors = "its majors", retention = "Retention's fall terms",
                          retention_spring = "Retention's spring terms", enrollment = "its students at census",
                          gen_ed = "its Gen Ed courses", dfw = "DFW Rates", formats = "Course Formats")

# The links out: each page as it opens, set to the college where it has one.
.college_links <- function(page, home_campuses, dfw_offers) {
  r <- retention_default_scope(home_campuses)
  d <- dfw_rates_default_scope(dfw_offers$campuses, dfw_offers$terms)
  g <- graduation_default_scope(home_campuses)
  f <- course_formats_default_scope(dfw_offers$campuses, dfw_offers$terms)
  enrolled <- college_line_latest(page, "enrollment")
  list(
    majors = paste0("?", cedar_share_query("headcount", list(), autorun = FALSE)),
    returning = paste0("?", cedar_share_query("retention", list(campus = r$campus, college = page$college,
                                                                level = r$level, term_type = r$term_type))),
    leaving = paste0("?", cedar_share_query("graduation", list(campus = g$campus, college = page$college,
                                                               level = g$level))),
    enrollment = paste0("?", cedar_share_query("enrollment", list(
      campus = d$campus, college = page$college,
      term = if (nrow(enrolled)) max(enrolled$term)))),  # MAX-TERM-OK: the college's latest census term, to open on
    gen_ed = paste0("?", cedar_share_query("gen-ed", list(campus = d$campus, college = page$college,
                                                          term_type = d$term_type))),
    dfw = paste0("?", cedar_share_query("dfw-rates", list(term_type = d$term_type, campus = d$campus,
                                                          college = page$college,
                                                          from_term = d$from_term, to_term = d$to_term))),
    online = paste0("?", cedar_share_query("course-formats", list(
      level = f$level, term_type = f$term_type, campus = f$campus, college = page$college,
      from_term = f$from_term, to_term = f$to_term, axis = "delivery"))))
}

# Each link's words and the page it opens.
# A topic's links: its own page's, and for Coming Back Graduation's too, which
# reads the students who left without a degree.
COLLEGE_PAGE_LINKS <- list(
  majors = c("Every department and program, by level:", "Bird's Eye > Headcount"),
  returning = c("Its students beside UNM's, each of its departments, and who came back semester by semester:",
                "Bird's Eye > Retention, set to this college"),
  leaving = c("Its students who left without a degree, by the credits they had:",
              "Bird's Eye > Graduation, set to this college"),
  enrollment = c("Its courses and sections in the latest of these terms:", "Bird's Eye > Enrollment"),
  gen_ed = c("Each Gen Ed course, its sections and how they are delivered:", "Bird's Eye > Gen Ed, set to this college"),
  dfw = c("Its departments, and the courses behind the rate:", "Bird's Eye > DFW Rates, set to this college"),
  online = c("Every format's DFW rate, and the same course taught two ways:",
             "Bird's Eye > Course Formats, set to this college"))

# ── Server ───────────────────────────────────────────────────────────────────

# student_terms, attempts, degrees, programs, applicants, dims, edges,
# sections, course_terms, formats   the tables each page read here reads (as
#          their servers take them).
# courses, course_codes   the course dimension, for the Gen Ed courses.
# home_campuses, dfw_offers  as college_page_jobs() takes them.
# registrations  cedar_registrations, for This Term's screens.
# this_term  list(term, terms, campus, thresholds): the term This Term opens
#          on (the one being registered for), the terms it offers, the
#          teaching campuses read and the standard thresholds.
# active   reactive: TRUE while College is the open tab.
collegeServer <- function(id, student_terms, attempts, degrees, programs, applicants, dims, edges,
                          sections, course_terms, formats, courses, course_codes, home_campuses, dfw_offers,
                          registrations, this_term, active) {
  moduleServer(id, function(input, output, session) {
    term_tables <- list(registrations = registrations, sections = sections, course_terms = course_terms,
                        dims = dims)
    setting_ids <- c("cp_level", paste0("cp_", names(THIS_TERM_THRESHOLDS)))
    # This Term's scope as a run read it.
    term_scope <- function(s) this_term_scope(
      if (identical(s$cp_college, COLLEGE_PAGE_ALL)) NULL else s$cp_college, s$cp_term, this_term$campus,
      s$cp_level, stats::setNames(lapply(names(THIS_TERM_THRESHOLDS), function(k) s[[paste0("cp_", k)]]),
                                  names(THIS_TERM_THRESHOLDS)),
      this_term$thresholds, offered = this_term$terms)
    tables <- list(
      headcount = list(programs = programs, dims = dims),
      retention = list(student_terms = student_terms, attempts = attempts, degrees = degrees, programs = programs,
                       applicants = applicants, edges = edges, dims = dims),
      census = list(course_terms = course_terms, edges = edges, courses = courses, course_codes = course_codes),
      dfw = list(attempts = attempts, student_terms = student_terms, applicants = applicants, programs = programs,
                 dims = dims, edges = edges),
      formats = list(attempts = attempts, sections = sections, student_terms = student_terms, dims = dims,
                     edges = edges, formats = formats))

    cedar_copy_url_observer(input, session, "cp_copy_url", spec_title = "College",
                            values_fn = function() c(list(college = input$cp_college, term = input$cp_term,
                                                          level = input$cp_level),
                              stats::setNames(lapply(names(THIS_TERM_THRESHOLDS), function(k) input[[paste0("cp_", k)]]),
                                              names(THIS_TERM_THRESHOLDS))))
    run <- cedar_run_trigger(input, session, "cp_button", spec_title = "College")
    shown <- cedar_shown_scope(input, session, run, active, c("cp_college", "cp_term", setting_ids),
                               spec_title = "College")
    # The prompt stands where the tiles go until a college is shown.
    cedar_ran_output(output, reactive({ s <- shown(); !is.null(s) && nzchar(s$cp_college %||% "") }))
    # Every college at once shows This Term alone.
    output$cp_one_college <- reactive({
      s <- shown()
      !is.null(s) && nzchar(s$cp_college %||% "") && !identical(s$cp_college, COLLEGE_PAGE_ALL)
    })
    outputOptions(output, "cp_one_college", suspendWhenHidden = FALSE)

    # The closed settings line: the standard settings, or what is changed.
    output$cp_threshold_state <- renderText({
      values <- stats::setNames(lapply(names(THIS_TERM_THRESHOLDS), function(k) input[[paste0("cp_", k)]]),
                                names(THIS_TERM_THRESHOLDS))
      levels <- sort(as.character(input$cp_level %||% character(0)))
      state <- cedar_threshold_state(values, this_term$thresholds, THIS_TERM_THRESHOLDS)
      if (identical(levels, THIS_TERM_DEFAULT_LEVEL)) return(state)
      paste0("course levels ", if (length(levels)) paste(THIS_TERM_LEVELS[levels], collapse = ", ") else "none",
             "; thresholds ", state)
    })

    # The page reads nothing until a college, or every college, is picked and
    # run. This Term first; one college's two parts after it.
    page_all <- reactive({
      s <- shown()
      req(isTRUE(active()), s, nzchar(s$cp_college %||% ""))
      college <- s$cp_college
      one <- !identical(college, COLLEGE_PAGE_ALL)
      built <- 0L
      cedar_with_loading(session, session$ns("load"), report_type = "college_page",
                         cached = function() built == 0L, tryCatch({
        jobs <- c(list(this_term = college_this_term_job(term_tables, term_scope(s))),
                  if (one) college_page_jobs(tables, college, home_campuses, dfw_offers))
        r <- Map(function(job, name, i) cedar_shared_result(job$key, function() {
          built <<- built + 1L
          signal_load_progress(session, session$ns("load"), paste0(
            "Reading ", COLLEGE_PAGE_READING[[name]], " (", i, " of ", length(jobs), ")…"))
          job$build()
        }), jobs, names(jobs), seq_along(jobs))
        list(this_term = r$this_term,
             college = if (one) build_college_page(
               college, dims, r$majors, list(fall = r$retention, spring = r$retention_spring),
               r$enrollment, r$gen_ed, r$dfw, r$formats,
               list(term_type = retention_default_scope(home_campuses)$term_type,
                    edge = edges[["last_enrolled_complete"]],
                    campus = retention_default_scope(home_campuses)$campus)))
      }, error = function(e) {
        showNotification(paste("College:", conditionMessage(e)), type = "error", duration = 10)
        NULL
      }))
    })
    page <- reactive({ p <- page_all(); req(p, p$college); p$college })
    term_page <- reactive({ p <- page_all(); req(p); p$this_term })
    links <- reactive({ p <- page(); req(p); .college_links(p, home_campuses, dfw_offers) })

    output$scope <- renderUI({
      pa <- page_all(); req(pa)
      t <- pa$this_term$scope
      pulled <- pa$this_term$count_point$pull_date
      # The class list's pull: the day these counts are as of.
      pulled <- if (length(pulled) && any(!is.na(pulled))) max(pulled, na.rm = TRUE)
      facts <- list(
        College = if (is.null(t$college)) "All colleges"
                  else paste0(if (is.na(t$college_name)) t$college else t$college_name, " (", t$college, ")"),
        `This term` = paste0(fmt_term(t$term), if (!is.null(pulled)) paste0(", as of ", format(pulled, "%b %d, %Y"))),
        `This term's courses` = paste0(paste(tolower(THIS_TERM_LEVELS[t$level]), collapse = " and "), ", at ",
                                       paste(t$campus, collapse = " and "), "; ",
                                       if (isTRUE(t$standard)) "standard thresholds" else "changed thresholds"))
      p <- pa$college
      if (!is.null(p)) {
        s <- p$scopes
        facts <- c(facts, list(
          Students = paste0("majors in it, home campus ", paste(s$retention$campus, collapse = " and ")),
          Courses = paste0("taught by it, at ", paste(s$dfw$campus, collapse = " and ")),
          Terms = "fall; a 2nd semester's return, spring",
          `Settled through` = fmt_term(s$retention$edge),
          `Grades through` = fmt_term(s$dfw$graded_edge)))
      }
      headcount_scope_bar(facts)
    })

    # ── This Term ─────────────────────────────────────────────────────────────

    # Each screen's card opens the screen's courses in a list under the cards,
    # and a second click closes it (www/cedar-navigation.js): the lists are
    # a hidden tabset (tt_screens, inside tt_lists) whose first tab is empty,
    # so the page opens with none.
    output$tt_cards <- renderUI({
      cards <- term_page()$cards
      cedar_card_row(compact = TRUE, three = TRUE, role = "group", `aria-label` = "What each list holds",
          lapply(seq_len(nrow(cards)), function(i) {
            registration_watch_card(cards[i, ], tabset = session$ns("tt_screens"), closed = THIS_TERM_LIST_CLOSED)
          }))
    })
    output$tt_lists <- renderUI({
      cards <- term_page()$cards
      do.call(tabsetPanel, c(
        list(id = session$ns("tt_screens"), type = "hidden", selected = THIS_TERM_LIST_CLOSED,
             tabPanelBody(THIS_TERM_LIST_CLOSED)),
        lapply(seq_len(nrow(cards)), function(i) {
          tabPanelBody(cards$tab[i], registration_screen_list(cards[i, ], session$ns(paste0("tt_list_", cards$key[i]))))
        })))
    })
    lapply(REGSTATS_TAB_HIGHLIGHTS$key, function(key) {
      output[[paste0("tt_list_", key)]] <- reactable::renderReactable({
        tp <- term_page()
        registration_screen_table(tp$screens[[key]], key, nav = list(dept_code = NULL, level = tp$scope$level))
      })
    })
    output$tt_guide <- renderUI(registration_watch_guide(term_page()$plot))
    output$method_this_term <- renderUI(do.call(cedar_method_notes, this_term_method_notes(term_page())))
    lapply(names(COLLEGE_THIS_TERM_FAMILIES), function(f) {
      ids <- COLLEGE_THIS_TERM_FAMILIES[[f]]
      output[[ids[["ui"]]]] <- renderUI({
        registration_watch_family_ui(term_page()$watch, f, session$ns(ids[["plot"]]), session$ns(ids[["table"]]))
      })
      output[[ids[["plot"]]]] <- plotly::renderPlotly({
        pd <- term_page()$plot
        shiny::validate(shiny::need(any(pd$points$family == f),
          "No course in this group has both an earlier offering and usable seats to place on the chart."))
        plot_registration_watch(pd, f)
      })
      output[[ids[["table"]]]] <- reactable::renderReactable({
        w <- term_page()$watch
        rows <- w$courses[w$courses$family == f, ]
        req(nrow(rows) > 0)
        registration_watch_table(rows, several_terms = length(w$meta$terms) > 1,
                                 wording = regstats_count_wording(w$courses$at_census))
      })
    })

    # ── One college's lines ───────────────────────────────────────────────────

    # One tile a line part: its one figure, chart, data, link and method.
    lapply(c("majors", "returning", "enrollment", "gen_ed", "dfw", "online"), function(part) {
      words <- COLLEGE_PAGE_PARTS[[part]]
      rate <- words$kind == "rate"
      output[[paste0(part, "_latest")]] <- renderUI({
        p <- page(); req(p)
        absent <- college_line_absent(p, part)
        if (!is.na(absent)) return(tags$p(class = "text-note", absent))
        cedar_takeaway(college_line_takeaway(p, part), absent = "The college has no figure here.")
      })
      output[[paste0(part, "_plot")]] <- plotly::renderPlotly({
        p <- page(); req(p)
        req(is.na(college_line_absent(p, part)))
        d <- prepare_college_line_plot_data(p, part)
        fig <- plot_rate_lines(d, words$y_title, y = "value", percent = rate)
        if (part != "returning") return(fig)
        # The 2nd semester is read in the springs, between the falls: the axis
        # names the page's own terms only, so a dozen labels do not crowd it.
        own <- COLLEGE_PAGE_SEMESTERS$line[COLLEGE_PAGE_SEMESTERS$term_type == p$scopes$retention$term_type]
        ticks <- levels(droplevels(d$term_label))
        ticks <- ticks[ticks %in% as.character(d$term_label[d$line %in% own])]
        plotly::layout(fig, xaxis = list(tickmode = "array", tickvals = ticks, ticktext = ticks))
      })
      output[[paste0(part, "_table")]] <- reactable::renderReactable({
        p <- page(); req(p)
        t <- college_line_table(p, part)
        rows <- t$rows
        rows$term <- vapply(rows$term, fmt_term, character(1))
        cols <- list(term = reactable::colDef(name = "Term", minWidth = 100))
        for (key in t$lines) {
          cols[[paste0(key, "_value")]] <- if (rate) .dfw_rates_rate_coldef("Rate") else cedar_count_coldef(words$value)
          if (rate) {
            cols[[paste0(key, "_k")]] <- cedar_count_coldef(words$k)
            cols[[paste0(key, "_n")]] <- cedar_count_coldef(words$n)
          }
        }
        groups <- lapply(names(t$lines), function(l) {
          key <- t$lines[[l]]
          reactable::colGroup(name = l, columns = intersect(paste0(key, c("_k", "_n", "_value")), names(rows)))
        })
        .dfw_rates_table(rows[c("term", unlist(lapply(groups, `[[`, "columns")))], cols, page_size = 25L,
                         columnGroups = groups)
      })
      output[[paste0(part, "_link")]] <- renderUI({
        req(links())
        keys <- if (part == "returning") c("returning", "leaving") else part
        tagList(lapply(keys, function(k) cedar_page_link_line(links()[[k]], COLLEGE_PAGE_LINKS[[k]][[1]],
                                                           COLLEGE_PAGE_LINKS[[k]][[2]])))
      })
      output[[paste0("method_", part)]] <- renderUI({
        p <- page(); req(p)
        do.call(cedar_method_notes, college_page_method_notes(p, part))
      })
    })

  })
}


