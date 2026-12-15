# College (Shiny module)
#
# One college at a glance, in two parts kept apart: the students whose major
# is in it and the courses it teaches. Each topic is a row of its own, the full
# width: its latest figures, a card a line keyed to its line and saying where
# the line started and which way it is going, beside the chart of the
# college's own line from a Bird's Eye page; the data under both, and a link to
# that page. No business logic here: R/features/college-page.R picks the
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
# Exported functions:
#   collegeUI(id, choices), collegeServer(id, ...)
#   college_page_jobs(tables, college, home_campuses, dfw_offers)

# ── UI ───────────────────────────────────────────────────────────────────────

# choices  college_page_choices(): college codes named "Name (CODE)".
collegeUI <- function(id, choices) {
  ns <- NS(id)
  # One topic, a row: its heading and sentence, its latest figures beside its
  # chart, then its data and links (ids written out, so the browser suites'
  # selector check can find them). A chart of many lines is taller, so its
  # legend fits under it.
  tile <- function(title, sentence, method, latest, plot, table, link, height = "320px") {
    dashboard_subsection(
      title, sentence, method = uiOutput(ns(method)), class = "college-glance-tile",
      div(class = "college-topic-body",
          uiOutput(ns(latest)),
          plotly::plotlyOutput(ns(plot), height = height)),
      cedar_data_panel(reactable::reactableOutput(ns(table)), description = "Each term's figures, a column group a line."),
      uiOutput(ns(link)))
  }
  tagList(
    filter_bar(
      "College",
      "One college at a glance: its students and its courses, term by term, each with its trend.",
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
    # Its runs are timed as college_page: those under "college" (before
    # 2026-12-14) logged a run that built nothing as one that built
    # everything, and an estimate read from both fits neither.
    cedar_loading_overlay(
      ns("load"), run_button = ns("cp_button"), emoji = "\U0001f3db",
      loading_label = "Reading the college's students and courses…",
      report_type = "college_page", fresh_default = 15L, cached_default = 1L,
      cedar_until_run(ns, "Pick a college, then press Show College.",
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
      ))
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

# What the overlay names while a job is built, in a phrase after "Reading".
COLLEGE_PAGE_READING <- c(majors = "its majors", retention = "Retention's fall terms",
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
    returning = paste0("?", cedar_share_query("retention", list(campus = r$campus, level = r$level,
                                                                term_type = r$term_type))),
    leaving = paste0("?", cedar_share_query("graduation", list(campus = g$campus, college = page$college,
                                                               level = g$level))),
    enrollment = paste0("?", cedar_share_query("enrollment", list(
      campus = d$campus, college = page$college,
      term = if (nrow(enrolled)) max(enrolled$term)))),  # MAX-TERM-OK: the college's latest census term, to open on
    gen_ed = paste0("?", cedar_share_query("gen-ed", list(campus = d$campus, college = page$college,
                                                          term_type = d$term_type))),
    dfw = paste0("?", cedar_share_query("dfw-rates", list(term_type = d$term_type, campus = d$campus,
                                                          from_term = d$from_term, to_term = d$to_term))),
    online = paste0("?", cedar_share_query("course-formats", list(
      level = f$level, term_type = f$term_type, campus = f$campus, from_term = f$from_term, to_term = f$to_term,
      axis = "delivery"))))
}

# Each link's words and the page it opens.
# A topic's links: its own page's, and for Coming Back Graduation's too, which
# reads the students who left without a degree.
COLLEGE_PAGE_LINKS <- list(
  majors = c("Every department and program, by level:", "Bird's Eye > Headcount"),
  returning = c("Every college's line, and who came back semester by semester:", "Bird's Eye > Retention"),
  leaving = c("Its students who left without a degree, by the credits they had:",
              "Bird's Eye > Graduation, set to this college"),
  enrollment = c("Its courses and sections in the latest of these terms:", "Bird's Eye > Enrollment"),
  gen_ed = c("Each Gen Ed course, its sections and how they are delivered:", "Bird's Eye > Gen Ed, set to this college"),
  dfw = c("Every college's line, and the courses behind the rate:", "Bird's Eye > DFW Rates"),
  online = c("Every format's DFW rate, and the same course taught two ways:", "Bird's Eye > Course Formats"))

# ── Server ───────────────────────────────────────────────────────────────────

# student_terms, attempts, degrees, programs, applicants, dims, edges,
# sections, course_terms, formats   the tables each page read here reads (as
#          their servers take them).
# courses, course_codes   the course dimension, for the Gen Ed courses.
# home_campuses, dfw_offers  as college_page_jobs() takes them.
# active   reactive: TRUE while College is the open tab.
collegeServer <- function(id, student_terms, attempts, degrees, programs, applicants, dims, edges,
                          sections, course_terms, formats, courses, course_codes, home_campuses, dfw_offers, active) {
  moduleServer(id, function(input, output, session) {
    tables <- list(
      headcount = list(programs = programs, dims = dims),
      retention = list(student_terms = student_terms, attempts = attempts, degrees = degrees, programs = programs,
                       applicants = applicants, edges = edges),
      census = list(course_terms = course_terms, edges = edges, courses = courses, course_codes = course_codes),
      dfw = list(attempts = attempts, student_terms = student_terms, dims = dims, edges = edges),
      formats = list(attempts = attempts, sections = sections, student_terms = student_terms, dims = dims,
                     edges = edges, formats = formats))

    cedar_copy_url_observer(input, session, "cp_copy_url", spec_title = "College",
                            values_fn = function() list(college = input$cp_college))
    run <- cedar_run_trigger(input, session, "cp_button", spec_title = "College")
    shown <- cedar_shown_scope(input, session, run, active, "cp_college", spec_title = "College")
    # The prompt stands where the tiles go until a college is shown.
    cedar_ran_output(output, reactive({ s <- shown(); !is.null(s) && nzchar(s$cp_college %||% "") }))

    # The page reads nothing until a college is picked and run.
    page <- reactive({
      s <- shown()
      req(isTRUE(active()), s, nzchar(s$cp_college %||% ""))
      college <- s$cp_college
      jobs <- college_page_jobs(tables, college, home_campuses, dfw_offers)
      built <- 0L
      cedar_with_loading(session, session$ns("load"), report_type = "college_page",
                         cached = function() built == 0L, tryCatch({
        r <- Map(function(job, name, i) cedar_shared_result(job$key, function() {
          built <<- built + 1L
          signal_load_progress(session, session$ns("load"), paste0(
            "Reading ", COLLEGE_PAGE_READING[[name]], " (", i, " of ", length(jobs), ")…"))
          job$build()
        }), jobs, names(jobs), seq_along(jobs))
        build_college_page(college, dims, r$majors, list(fall = r$retention, spring = r$retention_spring),
                           r$enrollment, r$gen_ed, r$dfw, r$formats,
                           list(term_type = retention_default_scope(home_campuses)$term_type,
                                edge = edges[["last_enrolled_complete"]],
                                campus = retention_default_scope(home_campuses)$campus))
      }, error = function(e) {
        showNotification(paste("College:", conditionMessage(e)), type = "error", duration = 10)
        NULL
      }))
    })
    links <- reactive({ p <- page(); req(p); .college_links(p, home_campuses, dfw_offers) })

    output$scope <- renderUI({
      p <- page(); req(p)
      s <- p$scopes
      headcount_scope_bar(list(
        College = paste0(p$college_name, " (", p$college, ")"),
        Students = paste0("majors in it, home campus ", paste(s$retention$campus, collapse = " and ")),
        Courses = paste0("taught by it, at ", paste(s$dfw$campus, collapse = " and ")),
        Terms = "fall; a 2nd semester's return, spring",
        `Settled through` = fmt_term(s$retention$edge),
        `Grades through` = fmt_term(s$dfw$graded_edge)))
    })

    # One tile a line part: its latest figures, chart, data, link and method.
    lapply(c("majors", "returning", "enrollment", "gen_ed", "dfw", "online"), function(part) {
      words <- COLLEGE_PAGE_PARTS[[part]]
      rate <- words$kind == "rate"
      output[[paste0(part, "_latest")]] <- renderUI({
        p <- page(); req(p)
        .college_latest(college_line_latest(p, part), college_line_absent(p, part), rate)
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
        tagList(lapply(keys, function(k) .college_link_out(links()[[k]], COLLEGE_PAGE_LINKS[[k]][[1]],
                                                           COLLEGE_PAGE_LINKS[[k]][[2]])))
      })
      output[[paste0("method_", part)]] <- renderUI({
        p <- page(); req(p)
        tags$ul(lapply(college_page_method_notes(p, part), tags$li),
                if (part == "dfw") tags$li(cedar_definition_note("dfw")))
      })
    })

  })
}

# A topic's latest figures, a card a line, each keyed to its line on the chart
# beside it: the latest term's figure, then where the line started and which
# way it is going, so no figure is read without its trend. Or why the college
# has no line.
.college_latest <- function(latest, absent, rate) {
  if (nrow(latest) == 0L) {
    return(p(class = "text-note", if (is.na(absent)) "The college has no figure here." else absent))
  }
  figure <- function(v) if (rate) sprintf("%.1f%%", v) else fmt_count(v)
  div(class = "college-glance-latest",
      lapply(seq_len(nrow(latest)), function(i) {
        l <- latest[i, ]
        since <- if (l$first_term == l$term) "its only term drawn"
                 else paste0("from ", figure(l$first_value), " in ", fmt_term(l$first_term))
        trend <- if (is.na(l$direction)) "trend not read" else unname(CEDAR_TREND_WORDS[[l$direction]])
        cedar_stat_card(figure(l$value), l$line,
                        note = c(paste0(fmt_term(l$term), if (rate) paste0(", ", fmt_count(l$k), " of ", fmt_count(l$n))),
                                 paste0(since, ", ", trend)),
                        series = if (l$series <= CEDAR_SERIES_KEYS) l$series)
      }))
}

.college_link_out <- function(href, words, page_name) {
  p(class = "text-note", words, " ", tags$a(href = href, page_name, .noWS = "after"), ".")
}
