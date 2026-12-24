# Bird's Eye > Course Formats (Shiny module)
#
# How students do in each kind of section, who takes each and which colleges
# teach it. A section's format is read one way at a time, by a switch: how
# long it runs, or how it is delivered. The switch changes what is drawn, not
# what is read: a scope's payload holds both (build_course_formats()). The
# same course taught two ways is a result of its own, one a part of the format
# (get_course_format_comparison()): it takes as long again as the rest of the
# page, so it is read once the page has been sent, and its section fills in
# after.
#
# The page opens with its answer: it reads the opening scope as soon as the
# tab is open, and that scope is built in the background when the app starts
# (course_formats_preload_jobs(), called from global.R). Its controls and
# scope rules are DFW Rates' (one term type and one course level at a time,
# the teaching campus, graded terms), and the rate chart and tables are DFW
# Rates' own. No business logic here: R/features/course-formats.R builds the
# payload and R/features/course-formats-view.R shapes what is drawn.
#
# Exported functions:
#   courseFormatsUI(id, campuses, terms, colleges), courseFormatsServer(id, ...)
#   course_formats_payload_job(tables, term_type, campus, from_term, to_term, level, college)
#   course_formats_compare_job(tables, term_type, campus, from_term, to_term, level, axis, college)
#   course_formats_preload_jobs(tables, campuses, terms)

# ── UI ───────────────────────────────────────────────────────────────────────

# campuses  the teaching campuses to offer; the default ones are selected, and
#           none selected reads every campus.
# terms     the graded terms to offer as the first and last term read.
# colleges  the colleges to offer (dfw_rates_college_choices() at every course
#           level); none picked reads every college's courses. With one or
#           more, every section reads the courses they offer, and Where Each
#           Is Taught their departments.
courseFormatsUI <- function(id, campuses, terms, colleges) {
  ns <- NS(id)
  terms <- sort(unique(as.integer(terms)))
  # The opening values are the scope the preload builds: one source for both.
  opens_on <- course_formats_default_scope(campuses, terms)
  tagList(
    filter_bar(
      "Course Formats",
      "How students do in each kind of section, who takes it and which colleges teach it.",
      # Two rows: what is read (the courses and the terms), then the term
      # type and the run. Eight controls do not fit one row.
      fluidRow(
        column(2, selectInput(ns("cf_level"), "Course level", choices = COURSE_FORMAT_LEVELS,
                              selected = opens_on$level)),
        cedar_rate_scope_inputs(ns, "cf", c("campus", "college", "from_term", "to_term"),
          choices = list(campus = campuses, college = colleges, from_term = terms, to_term = terms),
          selected = opens_on[c("campus", "from_term", "to_term")],
          widths = c(campus = 3, college = 3, from_term = 2, to_term = 2))
      ),
      fluidRow(
        cedar_rate_scope_inputs(ns, "cf", "term_type", choices = list(term_type = DFW_RATES_TERM_TYPES),
                                selected = opens_on["term_type"], widths = c(term_type = 3)),
        column(3, filter_actions(
          cedar_requires(actionButton(ns("cf_button"), "Show Course Formats", class = "btn-primary", icon = icon("play")),
                         c(ns("cf_from_term"), ns("cf_to_term")), "Pick the From and To terms first."),
          cedar_link_menu(ns("cf_copy_url"))))
      ),
      # What the page read, as facts (describe_course_formats_scope()).
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    # The page opens behind it and a run opens it; it stays until the
    # comparison, read after the rest, is drawn too.
    cedar_loading_overlay(
      ns("load"), run_button = ns("cf_button"), open_on_show = TRUE, emoji = "\U0001f332",
      loading_label = "Reading every section's format and its students' grades…",
      radioButtons(ns("cf_axis"), "Read a section's format by", choices = COURSE_FORMAT_AXES, inline = TRUE),
      dashboard_section(
        "How Much Is Taught Each Way",
        "The share of course attempts in each kind of section, term by term.",
        method = uiOutput(ns("method_share")), concept = "course-formats.share",
        plotly::plotlyOutput(ns("share_plot"), height = "380px"),
        cedar_data_panel(reactable::reactableOutput(ns("share_table")),
                         description = "Each term's attempts in each format, and its share of the term."),
        # What is recorded about the delivery code in the terms read, when
        # the page is reading delivery (course_format_delivery_notes()).
        uiOutput(ns("delivery_note"))
      ),
      dashboard_section(
        "How Students Do in Each",
        "Whether D, F and withdrawal grades come at the same rate in each kind of section.",
        method = uiOutput(ns("method_rate")), concept = "course-formats.rate",
        dashboard_subsection(
          "Term by Term",
          "Each format's DFW rate in every term, beside every student's.",
          plotly::plotlyOutput(ns("rate_plot"), height = "440px"),
          cedar_data_panel(reactable::reactableOutput(ns("trend_table")),
                           description = "Each format's first and last term, and its trend."),
          info_panel("A gap between formats is partly a difference in students and courses", tone = "warning",
                     p(course_format_caveat()))
        ),
        # Its heading names the term, so the server writes it.
        uiOutput(ns("latest"))
      ),
      dashboard_section(
        "The Same Course, Taught Two Ways",
        "Whether students in one kind of section of a course end with more DFW grades than like students in the usual kind.",
        method = uiOutput(ns("method_compare")), concept = "course-formats.same-course",
        # One card a format, the gap at the closest match leading.
        uiOutput(ns("compare_cards")),
        cedar_data_panel(reactable::reactableOutput(ns("compare_steps")),
                         title = "How close each comparison gets, step by step",
                         description = paste("Each step matches the students on more and keeps fewer of them. The two",
                                             "last columns are the kind of section / the students alike.")),
        dashboard_subsection(
          "Term by Term",
          "The gap between each kind of section and the usual kind, in the same courses, term after term.",
          uiOutput(ns("compare_plot_ui")),
          cedar_data_panel(reactable::reactableOutput(ns("compare_term_table")),
                           description = "Each term's attempts in courses taught both ways, the two rates and the gap.")
        ),
        dashboard_subsection(
          "By Standing and GPA Coming In",
          paste("In the same courses, each kind of section's DFW rate beside the usual kind's, among one group of students",
                "at a time: grouped by where they stood when the term began, then by the GPA they came in with."),
          reactable::reactableOutput(ns("compare_band_table"))
        ),
        dashboard_subsection(
          "Course by Course",
          "Each course taught both ways, and its DFW rate in each over the terms it was.",
          reactable::reactableOutput(ns("compare_course_table"))
        ),
        info_panel("Alike in what is measured is not alike in everything", tone = "warning",
                   p(course_format_compare_caveat()))
      ),
      dashboard_section(
        "Which Majors Take Each",
        "Which majors the students in each kind of section come from, beside the usual kind, in the latest term.",
        method = uiOutput(ns("method_majors")), concept = "course-formats.majors",
        # One kind of section at a time: the kinds the payload lists (the server writes them).
        uiOutput(ns("majors_switch")),
        uiOutput(ns("majors_plot_ui")),
        cedar_data_panel(reactable::reactableOutput(ns("majors_table")),
                         description = "Every major in the kind of section chosen, beside the same students in the usual kind."),
        # Whether a later class goes with coming back: Retention's After Dropping a Class.
        uiOutput(ns("retention_link"))
      ),
      dashboard_section(
        "Length and Delivery Together",
        "The DFW rate of each length of section, by how it is delivered, in the latest term.",
        method = uiOutput(ns("method_crossed")), concept = "course-formats.together",
        reactable::reactableOutput(ns("crossed_table"))
      ),
      dashboard_section(
        "Who Takes Each",
        "Where the students in each kind of section stood when the term began, in the latest term.",
        method = uiOutput(ns("method_who")), concept = "course-formats.who",
        reactable::reactableOutput(ns("who_table"))
      ),
      dashboard_section(
        "Where Each Is Taught",
        # Each college, or with colleges chosen each of their departments: the server words it.
        tags$span(id = ns("where_question"), class = "shiny-text-output",
                  "Attempts in the latest term, grouped by the college that offers the course: how much of each college's teaching is in each kind of section?"),
        method = uiOutput(ns("method_where")), concept = "course-formats.where",
        reactable::reactableOutput(ns("where_table"))
      ),
      dashboard_section(
        "Which Codes Are Which Format",
        "The schedule's own codes for a section's length and delivery, and the format this page reads each as.",
        method = uiOutput(ns("method_codes")),
        reactable::reactableOutput(ns("code_table"))
      )
    )
  )
}

.course_formats_notes <- function(...) do.call(cedar_method_notes, course_format_method_notes(...))

# A wide table's format columns (f1, f2, ...) as shares under one heading.
.course_formats_wide_reactable <- function(t, first, heading, page_size = 20L) {
  keys <- names(t$formats)
  format_cols <- stats::setNames(lapply(keys, function(k) cedar_share_coldef(t$formats[[k]])), keys)
  # No format reached the floor of attempts: the first columns alone, and no
  # heading over nothing.
  groups <- if (length(keys) > 0L) list(reactable::colGroup(name = heading, columns = keys))
  .dfw_rates_table(t$rows, c(first, format_cols), page_size = page_size, columnGroups = groups)
}

# ── Shared results ───────────────────────────────────────────────────────────
#
# A scope's payload is the same for every session, so it is built once and
# shared (cedar_shared_result()). A job is the result's key and its build. The
# server's reactive and the startup preload make their jobs here, so the
# result built ahead is the one the page asks for.
#
# tables   named list: attempts, sections, student_terms, dims, edges, formats
#          (as courseFormatsServer() takes them).

COURSE_FORMATS_TABLES <- c("attempts", "sections", "student_terms", "dims", "edges", "formats")

# The payload for one course level, term type, teaching campuses, term range
# and the colleges chosen (NULL, every college: the page's opening scope).
course_formats_payload_job <- function(tables, term_type, campus, from_term, to_term, level, college = NULL) {
  missing <- setdiff(COURSE_FORMATS_TABLES, names(tables)[!vapply(tables, is.null, logical(1))])
  if (length(missing) > 0L) {
    stop("[course-formats.R] The Course Formats page needs: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  scope <- course_formats_page_scope(term_type, campus, from_term, to_term, level, college)
  list(key = list("course_formats", scope$level, scope$term_type, scope$campus, scope$from_term, scope$to_term,
                  scope$college),
       build = function() build_course_formats(tables$attempts, tables$sections, tables$student_terms, tables$dims,
                                               tables$formats, course_formats_page_opt(scope, tables$edges)))
}

# The same course taught two ways, for one scope and one part of the format.
course_formats_compare_job <- function(tables, term_type, campus, from_term, to_term, level, axis, college = NULL) {
  job <- course_formats_payload_job(tables, term_type, campus, from_term, to_term, level, college)
  if (length(axis) != 1L || !axis %in% COURSE_FORMAT_AXES) {
    stop("[course-formats.R] The comparison reads one part of the format: ", paste(COURSE_FORMAT_AXES, collapse = ", "),
         call. = FALSE)
  }
  scope <- course_formats_page_scope(term_type, campus, from_term, to_term, level, college)
  list(key = c(list("course_formats_compare", axis), job$key[-1L]),
       build = function() get_course_format_comparison(tables$attempts, tables$sections, tables$student_terms,
                                                       tables$formats,
                                                       c(course_formats_page_opt(scope, tables$edges),
                                                         list(axis = axis))))
}

# What the preload builds: the scope the page opens on, and its comparison
# both ways.
course_formats_preload_jobs <- function(tables, campuses, terms) {
  opens_on <- course_formats_default_scope(campuses, terms)
  args <- list(tables, opens_on$term_type, opens_on$campus, opens_on$from_term, opens_on$to_term, opens_on$level)
  c(list(do.call(course_formats_payload_job, args)),
    lapply(unname(COURSE_FORMAT_AXES), function(axis) do.call(course_formats_compare_job, c(args, list(axis)))))
}

# ── Server ───────────────────────────────────────────────────────────────────

# attempts, sections   cedar_attempts and cedar_sections (a section's delivery).
# student_terms        cedar_student_terms: where each student stood when a
#                      term began (Who Takes Each).
# dims, edges          cedar_dims and the data edges.
# formats              CEDAR_SECTION_FORMATS.
# active               reactive: TRUE while Course Formats is the open tab.
courseFormatsServer <- function(id, attempts, sections, student_terms, dims, edges, formats, active) {
  moduleServer(id, function(input, output, session) {
    tables <- list(attempts = attempts, sections = sections, student_terms = student_terms, dims = dims,
                   edges = edges, formats = formats)

    cedar_copy_url_observer(input, session, "cf_copy_url", spec_title = "Course Formats",
                            values_fn = function() list(level = input$cf_level, term_type = input$cf_term_type,
                                                        campus = input$cf_campus, college = input$cf_college,
                                                        from_term = input$cf_from_term,
                                                        to_term = input$cf_to_term, axis = input$cf_axis))

    # The page shows the opening scope when it is first opened, then whatever
    # the controls hold when Show Course Formats is pressed (or a link restores them).
    run <- cedar_run_trigger(input, session, "cf_button", spec_title = "Course Formats")
    shown <- cedar_shown_scope(input, session, run, active,
                               c("cf_level", "cf_term_type", "cf_campus", "cf_college", "cf_from_term", "cf_to_term"),
                               spec_title = "Course Formats")

    # Shared by every session: the tables are fixed for the life of the process.
    # The opening scope is already there (the startup preload); another is
    # built here, behind the overlay, the first time anyone asks for it. No
    # campus picked reads every campus.
    payload <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$cf_level, s$cf_term_type, s$cf_from_term, s$cf_to_term)
      if (as.integer(s$cf_from_term) > as.integer(s$cf_to_term)) {
        showNotification("Course Formats: the From term is after the To term.", type = "warning",
                         duration = 6, id = "course_formats_term_order")
        req(FALSE)
      }
      job <- course_formats_payload_job(tables, s$cf_term_type, s$cf_campus, s$cf_from_term, s$cf_to_term, s$cf_level,
                                        s$cf_college)
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "course_formats", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Course Formats:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })
    # The way the page reads a format: a switch over what is drawn.
    axis <- reactive({ req(input$cf_axis %in% COURSE_FORMAT_AXES); input$cf_axis })
    axis_name <- function() if (axis() == "length") "Length" else "Delivery"

    output$scope <- renderUI({
      p <- payload(); req(p)
      headcount_scope_bar(describe_course_formats_scope(p))
    })

    output$share_plot <- plotly::renderPlotly({
      p <- payload(); req(p)
      plot_course_format_shares(prepare_course_format_share_plot_data(p, axis()))
    })
    output$share_table <- reactable::renderReactable({
      p <- payload(); req(p)
      rows <- course_format_share_table(p, axis())
      rows$term <- vapply(rows$term, fmt_term, character(1))
      names(rows)[2] <- "format"
      .dfw_rates_table(rows, list(
        term = reactable::colDef(name = "Term", minWidth = 110),
        format = reactable::colDef(name = axis_name(), minWidth = 150),
        n_attempts = cedar_count_coldef("Attempts"),
        share = cedar_share_coldef("Share of the term's attempts")
      ), page_size = 25L)
    })
    output$delivery_note <- renderUI({
      p <- payload(); req(p)
      notes <- course_format_delivery_notes(p)
      if (axis() != "delivery" || length(notes) == 0L) return(NULL)
      info_panel("In some of these terms a delivery code is how a section was listed, not how it met",
                 tone = "warning", lapply(notes, tags$p))
    })
    output$method_share <- renderUI({ p <- payload(); req(p); .course_formats_notes(p, "share") })

    output$rate_plot <- plotly::renderPlotly({
      p <- payload(); req(p)
      plot_dfw_standing(prepare_course_format_rate_plot_data(p, axis()))
    })
    output$trend_table <- reactable::renderReactable({
      p <- payload(); req(p)
      .dfw_rates_group_reactable(course_format_trend_table(p, axis()), axis_name(), attempts = FALSE)
    })
    output$latest <- renderUI({
      p <- payload(); req(p)
      dashboard_subsection(
        paste0(fmt_term(course_format_latest_table(p, axis())$term), ", Format by Format"),
        "Each format's share of the term's attempts beside its share of the term's DFW grades.",
        reactable::reactableOutput(session$ns("latest_table")))
    })
    output$latest_table <- reactable::renderReactable({
      p <- payload(); req(p)
      rows <- course_format_latest_table(p, axis())$rows
      names(rows)[1] <- "format"
      .dfw_rates_table(rows, list(
        format = reactable::colDef(name = axis_name(), minWidth = 170),
        n_attempts = cedar_count_coldef("Attempts"),
        share_attempts = cedar_share_coldef("Share of attempts"),
        n_dfw = cedar_count_coldef("DFW grades"),
        share_dfw = cedar_share_coldef("Share of DFW grades"),
        dfw_pct = .dfw_rates_rate_coldef("DFW rate")
      ), page_size = 25L)
    })
    output$method_rate <- renderUI({
      p <- payload(); req(p)
      .course_formats_notes(p, "rate")
    })

    # ── The Same Course, Taught Two Ways ──
    # Read after the rest of the page has gone out: Shiny sends a cycle's
    # outputs together, so the page would otherwise wait for it. `sent` is the
    # scope and part of the format whose page has been sent; the comparison
    # follows it, behind the page's overlay when it is built here.
    sent <- reactiveVal(NULL)
    showing <- reactive(c(shown(), list(axis = axis())))
    observe({
      p <- payload(); req(p)
      s <- showing()
      session$onFlushed(function() sent(s), once = TRUE)
    })
    compare <- reactive({
      s <- showing()
      req(identical(sent(), s))
      job <- course_formats_compare_job(tables, s$cf_term_type, s$cf_campus, s$cf_from_term, s$cf_to_term, s$cf_level,
                                        s$axis, s$cf_college)
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "course_formats_compare",
                                  label = "Comparing the same course taught two ways\u2026", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Course Formats:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })
    output$compare_cards <- renderUI({
      cmp <- compare(); req(cmp)
      cards <- course_format_compare_cards(cmp)
      if (nrow(cards) == 0L) return(empty_state("Every attempt in scope is in the usual kind of section."))
      cedar_card_row(lapply(seq_len(nrow(cards)), function(i) {
        k <- cards[i, ]
        cedar_finding_card(
          k$format, headline = if (k$compared) k$headline else NULL, caption = if (k$compared) k$caption else NULL,
          if (k$compared) cedar_compare_bars(tibble::tibble(
            label = c(k$format, k$reference_label), share = c(k$actual_pct, k$expected_pct) / 100,
            text = sprintf("%.1f%% DFW", c(k$actual_pct, k$expected_pct)), reference = c(FALSE, TRUE))),
          tags$p(class = "text-note", k$note))
      }))
    })
    output$compare_steps <- reactable::renderReactable({
      cmp <- compare(); req(cmp)
      rows <- course_format_compare_steps(cmp)
      # Each gap's ± goes in the gap's own cell.
      chance <- rows$chance
      rows$step <- rows$beyond <- rows$chance <- NULL
      .dfw_rates_table(rows, list(
        format = reactable::colDef(name = axis_name(), minWidth = 120),
        label = reactable::colDef(name = "Matched on", minWidth = 240),
        kept = reactable::colDef(name = "Attempts kept", minWidth = 150, align = "right"),
        actual_pct = .dfw_rates_rate_coldef("DFW rate"),
        expected_pct = .dfw_rates_rate_coldef("Students alike: DFW rate", minWidth = 120),
        gap = cedar_points_coldef("Gap, points", chance = chance),
        gpa_entering = reactable::colDef(name = "GPA coming in", minWidth = 120, align = "right"),
        first_term = reactable::colDef(name = "In their first term here", minWidth = 150, align = "right")
      ), page_size = 25L)
    })
    compare_lines <- reactive({ cmp <- compare(); req(cmp); prepare_course_format_gap_plot_data(cmp) })
    output$compare_plot_ui <- renderUI({
      if (nrow(compare_lines()) == 0L) {
        return(empty_state("No term has enough attempts in courses taught both ways to draw a line."))
      }
      plotly::plotlyOutput(session$ns("compare_plot"), height = "400px")
    })
    output$compare_plot <- plotly::renderPlotly({
      rows <- compare_lines(); req(nrow(rows) > 0L)
      plot_course_format_gaps(rows)
    })
    output$compare_term_table <- reactable::renderReactable({
      cmp <- compare(); req(cmp)
      rows <- course_format_compare_term_table(cmp)
      rows$term <- vapply(rows$term, fmt_term, character(1))
      chance <- rows$chance
      rows$beyond <- rows$chance <- NULL
      .dfw_rates_table(rows, list(
        format = reactable::colDef(name = axis_name(), minWidth = 120),
        term = reactable::colDef(name = "Term", minWidth = 110),
        n_covered = cedar_count_coldef("Attempts in courses taught both ways"),
        actual_pct = .dfw_rates_rate_coldef("DFW rate"),
        expected_pct = .dfw_rates_rate_coldef(paste(cmp$reference, "in the same courses")),
        gap = cedar_points_coldef("Gap, points", chance = chance),
        in_line = reactable::colDef(name = "In the line", minWidth = 130)
      ), page_size = 25L)
    })
    output$compare_band_table <- reactable::renderReactable({
      cmp <- compare(); req(cmp)
      rows <- course_format_compare_band_table(cmp)
      chance <- rows$chance
      rows$chance <- rows$n_reference <- NULL
      .dfw_rates_table(rows, list(
        format = reactable::colDef(name = axis_name(), minWidth = 110),
        kind = reactable::colDef(name = "Students grouped by", minWidth = 120),
        band = reactable::colDef(name = "Group", minWidth = 150),
        n_covered = cedar_count_coldef("Attempts in courses taught both ways"),
        actual_pct = .dfw_rates_rate_coldef("DFW rate"),
        expected_pct = .dfw_rates_rate_coldef(paste(cmp$reference, "in the same courses")),
        gap = cedar_points_coldef("Gap, points", chance = chance)
      ), page_size = 25L)
    })
    output$compare_course_table <- reactable::renderReactable({
      cmp <- compare(); req(cmp)
      rows <- course_format_compare_course_table(cmp)
      chance <- rows$chance
      rows$beyond <- rows$chance <- NULL
      # Narrow enough for every column to fit the page.
      count <- function(name) cedar_count_coldef(name, minWidth = 80)
      rate <- function(name) .dfw_rates_rate_coldef(name, minWidth = 75)
      .dfw_rates_table(rows, list(
        format = reactable::colDef(name = axis_name(), minWidth = 95),
        subject_course = reactable::colDef(name = "Course", minWidth = 95),
        campuses = reactable::colDef(name = "Campuses", minWidth = 90),
        terms = count("Terms taught both ways"),
        n_focal = count("Attempts"), dfw_focal = count("DFW grades"), focal_pct = rate("DFW rate"),
        n_reference = count("Attempts"), dfw_reference = count("DFW grades"), reference_pct = rate("DFW rate"),
        gap = cedar_points_coldef("Gap, points", chance = chance, minWidth = 105)
      ), page_size = 15L, columnGroups = list(
        reactable::colGroup(name = "This kind of section", columns = c("n_focal", "dfw_focal", "focal_pct")),
        reactable::colGroup(name = cmp$reference, columns = c("n_reference", "dfw_reference", "reference_pct"))))
    })
    output$method_compare <- renderUI({
      p <- payload(); cmp <- compare(); req(p, cmp)
      .course_formats_notes(p, "compare", cmp)
    })

    # Retention's After Dropping a Class, set to the same term type where
    # Retention has it (a fall or a spring).
    output$retention_link <- renderUI({
      p <- payload(); req(p)
      type <- p$meta$term_type
      href <- paste0("?", cedar_share_query("retention", if (isTRUE(type %in% RETENTION_TERM_TYPES)) list(term_type = type)))
      cedar_page_link_line(href, paste("Whether students who dropped a class and then took a second-half, intersession",
                                       "or summer class came back the next term: After Dropping a Class on"),
                           "Bird's Eye > Retention")
    })

    # ── Which Majors Take Each ──
    # One kind of section at a time, by a switch the server writes: the kinds
    # change with the part of the format read and the scope.
    majors <- reactive({ p <- payload(); req(p); course_format_major_table(p, axis()) })
    output$majors_switch <- renderUI({
      t <- majors()
      if (length(t$formats) == 0L) return(NULL)
      kept <- isolate(input$cf_major_format)
      radioButtons(session$ns("cf_major_format"), "Kind of section", choices = unname(t$formats), inline = TRUE,
                   selected = if (isTRUE(kept %in% t$formats)) kept else t$formats[[1]])
    })
    major_format <- reactive({ f <- input$cf_major_format; req(isTRUE(f %in% majors()$formats)); f })
    output$majors_plot_ui <- renderUI({
      t <- majors()
      if (length(t$formats) == 0L) {
        return(empty_state(paste0("No kind of section other than ", tolower(t$reference), " has a major with ",
                                  t$min_n, " attempts in ", fmt_term(t$term), ".")))
      }
      plotly::plotlyOutput(session$ns("majors_plot"), height = "500px")
    })
    output$majors_plot <- plotly::renderPlotly({
      plot_course_format_majors(prepare_course_format_major_plot_data(payload(), axis(), major_format()))
    })
    output$majors_table <- reactable::renderReactable({
      t <- majors(); f <- major_format()
      rows <- t$rows[t$rows$format == f, c("major_label", "n_attempts", "share", "n_reference", "reference_share", "gap"),
                     drop = FALSE]
      rows$gap <- fmt_points(rows$gap, unit = FALSE)
      .dfw_rates_table(rows, list(
        major_label = reactable::colDef(name = "Major", minWidth = 260),
        n_attempts = cedar_count_coldef("Attempts"),
        share = cedar_share_coldef("Share"),
        n_reference = cedar_count_coldef("Attempts"),
        reference_share = cedar_share_coldef("Share"),
        gap = reactable::colDef(name = "Difference, points", align = "right", minWidth = 110)
      ), page_size = 15L, columnGroups = list(
        reactable::colGroup(name = paste(f, "sections"), columns = c("n_attempts", "share")),
        reactable::colGroup(name = paste(t$reference, "sections"), columns = c("n_reference", "reference_share"))))
    })
    output$method_majors <- renderUI({ p <- payload(); req(p); .course_formats_notes(p, "majors") })

    output$crossed_table <- reactable::renderReactable({
      p <- payload(); req(p)
      t <- course_format_crossed_table(p)
      keys <- names(t$deliveries)
      cols <- c(list(length_format = reactable::colDef(name = "Length", minWidth = 150)),
                unlist(lapply(keys, function(k) stats::setNames(
                  list(cedar_count_coldef("Attempts"), .dfw_rates_rate_coldef("DFW rate")),
                  paste0(c("n_", "pct_"), k))), recursive = FALSE))
      .dfw_rates_table(t$rows, cols, page_size = 25L, columnGroups = lapply(keys, function(k) {
        reactable::colGroup(name = t$deliveries[[k]], columns = paste0(c("n_", "pct_"), k))
      }))
    })
    output$method_crossed <- renderUI({ p <- payload(); req(p); .course_formats_notes(p, "crossed") })

    output$who_table <- reactable::renderReactable({
      p <- payload(); req(p)
      t <- course_format_who_table(p, axis())
      .course_formats_wide_reactable(t, list(
        student_group = reactable::colDef(name = "When the term began", minWidth = 220),
        all = cedar_share_coldef("All sections")
      ), paste0(fmt_term(t$term), ": share of each format's attempts"))
    })
    output$method_who <- renderUI({
      p <- payload(); req(p)
      .course_formats_notes(p, "who")
    })

    output$where_table <- reactable::renderReactable({
      p <- payload(); req(p)
      t <- course_format_where_table(p, axis())
      .course_formats_wide_reactable(t, list(
        unit_name = reactable::colDef(name = if (t$unit == "college") "College" else "Department", minWidth = 220),
        n_attempts = cedar_count_coldef("Attempts")
      ), paste0(fmt_term(t$term), ": share of the ", t$unit, "'s attempts"))
    })
    output$where_question <- renderText({
      p <- payload(); req(p)
      if (is.null(p$meta$college)) "Attempts in the latest term, grouped by the college that offers the course: how much of each college's teaching is in each kind of section?"
      else "Attempts in the latest term, grouped by the department that offers the course: how much of each department's teaching is in each kind of section?"
    })
    output$method_where <- renderUI({ p <- payload(); req(p); .course_formats_notes(p, "where") })

    output$code_table <- reactable::renderReactable({
      p <- payload(); req(p)
      .dfw_rates_table(course_format_code_table(formats, p), list(
        part = reactable::colDef(name = "Part of the format", minWidth = 110),
        code = reactable::colDef(name = "Code", minWidth = 130),
        format = reactable::colDef(name = "Read as", minWidth = 130),
        note = reactable::colDef(name = "Note", minWidth = 320),
        n_unclassified = cedar_count_coldef("Attempts not classified")
      ), page_size = 30L)
    })
    output$method_codes <- renderUI({
      cedar_method_notes(
        start = "The class schedule gives each section a code for its part of the term and a code for its delivery. We keep a list that says which format each code means, in a file called section_formats.csv.",
        count = c(
          "Each row is one code, with the attempts it covers in the courses and terms chosen.",
          "A code that is not on our list is counted as Not classified, here and on the rest of the page. The blank code is for sections with nothing recorded."),
        current = "A change to the list appears the next time CEDAR starts.",
        statistics = "course-formats#share")
    })
  })
}
