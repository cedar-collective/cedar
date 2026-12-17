# Bird's Eye > Retention
#
# The first of the two student pages (Retention, then Graduation): are
# students coming back? One term type at a time: At a Glance, the page's two
# headline figures each beside its line (how many came back, and how many of
# those who did not had shown a warning sign); how often enrolled students
# came back the next regular term and whether that is rising or falling; who
# is not coming back, by the warning signs known by the end of the term; each
# classification and college; each entering class semester by semester, then
# year by year with its pace; the two summer questions; and the courses where
# a DFW grade goes with not coming back the most. Finishing in the summer is
# on Graduation.
#
# The module holds no analysis: it collects the term type, level and home
# campuses, calls build_retention_dashboard() (features/retention-dashboard.R)
# and lays out its payload. It builds only while the tab is open, once per
# scope a session asks for. The two entering-class sections, the First Year
# page until 2026-11, are a module inside this one
# (modules/retention-entering-classes.R), placed here and read under this
# page's controls.
#
# Who is counted is said twice, each where its kind belongs: as facts in the
# data scope bar under the controls (the level's students in the latest term,
# how many started first-time or transferred in, and the levels left out), and
# as the rule in each section's "How this is counted".
#
# Exported functions:
#   retentionDashboardUI(id, campuses)
#   retentionDashboardServer(id, student_terms, attempts, degrees, dims, edges, active)

RETENTION_TERM_TYPES <- c(Fall = "fall", Spring = "spring")

# campuses  the home campuses to offer; it opens on the main campus
#           (CEDAR_CAMPUS_MAIN), and none selected reads every campus.
retentionDashboardUI <- function(id, campuses) {
  ns <- NS(id)
  entering <- retentionEnteringClassesUI(ns("classes"))
  tagList(
    filter_bar(
      "Retention",
      "From the first semester on: are students coming back, are they keeping pace, and who is not?",
      fluidRow(
        # Opens on the main campuses, student_levels.csv's first level and fall.
        cedar_rate_scope_inputs(ns, NULL, c("campus", "level", "term_type"), campus = "home",
          choices = list(campus = campuses, term_type = RETENTION_TERM_TYPES),
          selected = list(campus = intersect(CEDAR_CAMPUS_MAIN, campuses), term_type = "fall")),
        column(3, filter_actions(actionButton(ns("button"), "Show Retention", class = "btn-primary", icon = icon("play")),
                                 cedar_link_menu(ns("copy_url"))))
      ),
      # Who the page counts, as facts (describe_retention_scope()).
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    # Opened by the server while it reads (cedar_with_loading()).
    cedar_loading_overlay(ns("load"), run_button = ns("button"), open_on_show = TRUE, emoji = "\U0001f332", loading_label = "Reading who came back…",
    # The page's two headline figures, each beside its line. The sections
    # under it read each in full.
    dashboard_section(
      "At a Glance",
      "Term by term: how many students came back, and of those who did not, how many had shown a warning sign?",
      method = uiOutput(ns("method_glance")), concept = "retention.glance",
      dashboard_subsection(
        "Coming Back",
        "Of every student counted, how many were enrolled again the next regular term?",
        div(class = "trend-row trend-row--takeaway",
            uiOutput(ns("return_latest")),
            plotly::plotlyOutput(ns("return_plot"), height = "320px")),
        cedar_data_panel(reactable::reactableOutput(ns("return_table")),
                         description = "Each term's students, how many came back, and how many did not.")),
      dashboard_subsection(
        "How Much of the Loss Showed a Sign",
        "Of the students who did not come back, how many had at least one warning sign by the end of the term?",
        method = uiOutput(ns("method_sign_reach")),
        div(class = "trend-row trend-row--takeaway",
            uiOutput(ns("sign_reach_latest")),
            plotly::plotlyOutput(ns("sign_reach_plot"), height = "320px")),
        cedar_data_panel(reactable::reactableOutput(ns("sign_reach_table")),
                         description = "Each term's students who did not come back, and how many of them had a sign."))
    ),
    dashboard_section(
      "How Often Students Come Back",
      paste("Each line is the students at one point in their time here, such as their 3rd semester, read across the",
            "years: is the share who come back the next term rising or falling? A line is not one class followed",
            "over time; the next section follows each class."),
      method = uiOutput(ns("method_overall")), concept = "retention.return-rate",
      fluidRow(
        column(6, radioButtons(ns("stage_entry"), "Students who started as",
                               choices = stats::setNames(names(RETENTION_STAGE_ENTRIES), unname(RETENTION_STAGE_ENTRIES)),
                               selected = "first_time", inline = TRUE)),
        column(6, radioButtons(ns("stage_started"), "In",
                               choices = stats::setNames(names(RETENTION_STAGE_STARTS), unname(RETENTION_STAGE_STARTS)),
                               selected = "fall", inline = TRUE))),
      uiOutput(ns("overall_status")),
      plotly::plotlyOutput(ns("overall_plot"), height = "420px")
    ),
    # The class followed over time sits right under the chart that is not one.
    entering$classes,
    dashboard_section(
      "By College",
      "Is the return rate moving the same way in every college?",
      method = uiOutput(ns("method_groups")), concept = "retention.groups",
      reactable::reactableOutput(ns("college_table"))
    ),
    dashboard_section(
      "Who Isn't Coming Back",
      "By the end of a term, how many warning signs did each student have, and how often did students with none, one, two or more of them come back?",
      method = uiOutput(ns("method_signs")), concept = "retention.warning-signs",
      # One figure beside the chart: how much less often the students with
      # the most signs came back than the students with none.
      div(class = "trend-row trend-row--takeaway",
          uiOutput(ns("sign_count_latest")),
          plotly::plotlyOutput(ns("sign_count_plot"), height = "380px")),
      cedar_data_panel(reactable::reactableOutput(ns("sign_count_table")),
                       description = "Each term's students by how many signs they had: how many came back, and how many did not."),
      dashboard_subsection(
        "By Semester Here",
        "For the students at one point in their time here, such as their 1st semester, how often did those with none, one, two or more warning signs come back?",
        method = uiOutput(ns("method_sign_stage")),
        fluidRow(
          column(6, radioButtons(ns("sign_entry"), "Students who started as",
                                 choices = stats::setNames(names(RETENTION_STAGE_ENTRIES), unname(RETENTION_STAGE_ENTRIES)),
                                 selected = "first_time", inline = TRUE)),
          # Filled by the server with the semesters the scope reads.
          column(6, selectInput(ns("sign_stage"), "In their", choices = character(0)))),
        uiOutput(ns("sign_stage_status")),
        div(class = "trend-row trend-row--takeaway",
            uiOutput(ns("sign_stage_latest")),
            plotly::plotlyOutput(ns("sign_stage_plot"), height = "360px")),
        cedar_data_panel(reactable::reactableOutput(ns("sign_stage_table")),
                         description = "The chosen semester's students in each term by how many signs they had: how many came back, and how many did not.")),
      dashboard_subsection(
        "Each Sign on Its Own",
        "How often did students with one sign come back, beside the students without it, and how many of those who did not come back had it?",
        method = uiOutput(ns("method_sign")),
        radioButtons(ns("sign"), "Sign", choices = stats::setNames(names(RETENTION_SIGNS), unname(RETENTION_SIGNS)),
                     selected = names(RETENTION_SIGNS)[[1]], inline = TRUE),
        div(class = "trend-row trend-row--takeaway",
            uiOutput(ns("sign_latest")),
            plotly::plotlyOutput(ns("sign_plot"), height = "360px")),
        cedar_data_panel(reactable::reactableOutput(ns("signs_table")),
                         description = "Every sign, term by term: the students with it, how many came back, and its share of those who did not."))
    ),
    dashboard_section(
      "Still Here, and Moving Forward?",
      "As each year begins, are the students still enrolled from each fall's class earning credits fast enough to finish?",
      method = uiOutput(ns("method_pace")), concept = "retention.class-pace",
      fluidRow(
        column(7, radioButtons(ns("pace_started"), "Students who started as",
                               choices = c("First-time students" = "first_time",
                                           stats::setNames(paste0("transfer:", exit_credit_band_labels(GRADUATION_ARRIVAL_BREAKS)),
                                                           paste0("Transfer, brought ", tolower(exit_credit_band_labels(GRADUATION_ARRIVAL_BREAKS)), " credits"))),
                               selected = "first_time", inline = TRUE)),
        column(5, radioButtons(ns("pace_step"), "At the start of their",
                               choices = stats::setNames(GRADUATION_PACE_STEPS, paste(names(GRADUATION_PACE_STEPS), "year here")),
                               selected = GRADUATION_PACE_STEPS[["third"]], inline = TRUE))),
      uiOutput(ns("pace_status")),
      plotly::plotlyOutput(ns("pace_plot"), height = "420px")
    ),
    entering$summer,
    dashboard_section(
      "Summer and Staying on Pace",
      "Of the students behind on credits after each spring, how many take summer courses, and does it bring them back onto pace?",
      method = uiOutput(ns("method_pace_summer")), concept = "retention.pace-summer",
      radioButtons(ns("pace_summer_year"), "After the spring of their",
                   choices = stats::setNames(names(SUMMER_PACE_YEARS), paste(names(SUMMER_PACE_YEARS), "here")),
                   selected = SUMMER_PACE_YEAR_DEFAULT, inline = TRUE),
      uiOutput(ns("pace_summer_status")),
      plotly::plotlyOutput(ns("pace_summer_plot"), height = "380px"),
      cedar_data_panel(reactable::reactableOutput(ns("pace_summer_table")),
                       description = "Each spring's class: the students read, those behind, and what the summer did."),
      dashboard_subsection(
        "Their Summer Courses",
        "The courses these students behind on credits took most that summer.",
        reactable::reactableOutput(ns("pace_summer_courses")))
    ),
    dashboard_section(
      "Courses Where a DFW Costs the Most",
      "In which courses do students who did not pass (a grade below C, or a withdrawal) come back much less often than those who passed?",
      method = uiOutput(ns("method_courses")), concept = "retention.dfw-courses",
      reactable::reactableOutput(ns("courses_table"))
    ),
    dashboard_section(
      "Courses Harder on Students with Lower GPAs",
      "Which courses do students with lower GPAs fail by more than they fail the rest of their term, and in which do they hold their own?",
      method = uiOutput(ns("method_bands")), concept = "retention.gpa-band-courses",
      radioButtons(ns("band_by"), "Students", choices = RETENTION_BAND_CHOICES, selected = "entering", inline = TRUE),
      uiOutput(ns("bands_finding")),
      info_panel("How to read the two tables", uiOutput(ns("bands_guide")),
                 description = "What each column says, and one course worked through."),
      dashboard_subsection(
        "Harder on Them",
        "They fail this course more often than their other courses that term, by a wider margin than the course's other students do. That margin is the Gap, the widest first.",
        reactable::reactableOutput(ns("bands_harder"))),
      dashboard_subsection(
        "Where They Hold Their Own",
        "They do about as well here as in their other courses that term, or better, where the course's other students do worse. The Gap is in their favour, the widest first.",
        reactable::reactableOutput(ns("bands_easier")))
    ))
  )
}

RETENTION_BAND_CHOICES <- c("Continuing students, by GPA entering the term" = "entering",
                            "First-term students, by high-school GPA" = "hs")

# One by-band list as a table: the lowest band beside the course's other
# students, each with how much more often they fail here than in their other
# courses, and the gap between the two. It opens sorted by the gap, the widest
# first (`widest`: "desc" where the gap is above zero, "asc" where below), and
# the arrow on that heading says so.
.retention_band_table <- function(rows, low_band, widest = "desc") {
  if (NROW(rows) == 0L) return(reactable::reactable(
    data.frame(Message = "No course on this list."), theme = cedar_tbl_theme, compact = TRUE))
  shown <- data.frame(
    course = rows$subject_course, campus = rows$campus, low_n = rows$low_attempts,
    low_dfw = rows$low_dfw_pct / 100, low_other = rows$low_other_dfw_pct / 100, low_more = rows$low_excess_pts,
    rest_dfw = rows$rest_dfw_pct / 100, rest_other = rows$rest_other_dfw_pct / 100, rest_more = rows$rest_excess_pts,
    gap = rows$gap_pts, chance = 2 * rows$gap_se, grades = rows$excess_dfw, stringsAsFactors = FALSE)
  reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, columns = list(
    # Twelve columns: each is given the width its heading needs, so the table fits the page.
    course = reactable::colDef(name = "Course", minWidth = 100), campus = reactable::colDef(name = "Campus", minWidth = 70),
    low_n = cedar_count_coldef("Attempts", minWidth = 80),
    low_dfw = cedar_percent_coldef("DFW here", minWidth = 75),
    low_other = cedar_percent_coldef("DFW in their other courses", minWidth = 100),
    low_more = cedar_points_coldef("More here (points)", minWidth = 85),
    rest_dfw = cedar_percent_coldef("DFW here", minWidth = 75),
    rest_other = cedar_percent_coldef("DFW in their other courses", minWidth = 100),
    rest_more = cedar_points_coldef("More here (points)", minWidth = 85),
    gap = cedar_points_coldef("Gap (points)", minWidth = 80),
    chance = reactable::colDef(name = "Chance alone, up to", align = "right", minWidth = 85,
                               format = reactable::colFormat(digits = 1)),
    grades = reactable::colDef(name = "DFW grades the gap stands for", align = "right", minWidth = 105,
                               cell = function(v) sprintf("%+.0f", v))),
    columnGroups = list(
      reactable::colGroup(name = paste0("GPA ", low_band), columns = c("low_n", "low_dfw", "low_other", "low_more")),
      reactable::colGroup(name = "The course's other students", columns = c("rest_dfw", "rest_other", "rest_more"))),
    defaultSorted = stats::setNames(list(widest), "gap"), defaultPageSize = 15)
}

# ── Layout helpers (no analysis) ─────────────────────────────────────────────

.retention_pct <- function(x) if (length(x) == 0L || is.na(x)) "—" else sprintf("%.1f%%", x)
.retention_type <- function(p) tolower(names(RETENTION_TERM_TYPES)[RETENTION_TERM_TYPES == p$meta$term_type])
.retention_rate_coldef <- function(name, ...) {
  reactable::colDef(name = name, align = "right", na = "—",
                    format = reactable::colFormat(digits = 1, suffix = "%"), ...)
}

# Students by how many warning signs they had, term by term, newest first:
# retention_sign_counts()'s rows, of every student or of one semester's.
.retention_sign_count_table <- function(rows, left_of) {
  rows <- rows[order(-rows$term, rows$n_signs), , drop = FALSE]
  shown <- data.frame(
    term = vapply(rows$term, fmt_term, character(1)), signs = rows$label, n = rows$n_observable,
    back = rows$n_returned, back_pct = rows$return_pct, left = rows$n_left, left_share = rows$left_share_pct,
    stringsAsFactors = FALSE)
  reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, defaultPageSize = 20, columns = list(
    term = reactable::colDef(name = "Term"), signs = reactable::colDef(name = "Warning signs", minWidth = 120),
    n = cedar_count_coldef("Students"), back = cedar_count_coldef("Came back"),
    back_pct = .retention_rate_coldef("Came back, share"),
    left = cedar_count_coldef("Did not come back"),
    left_share = .retention_rate_coldef(left_of)))
}

.retention_group_table <- function(g, labels = NULL) {
  shown <- data.frame(
    group = if (is.null(labels)) g$group else dplyr::coalesce(unname(labels[g$group]), g$group),
    last_term = vapply(g$last_term, fmt_term, character(1)),
    last_pct = g$last_pct, pooled_pct = g$pooled_pct, direction = g$direction,
    stringsAsFactors = FALSE)
  series <- g$rates
  reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 15,
    defaultSorted = list(last_pct = "asc"), columns = list(
      group = reactable::colDef(name = "", minWidth = 160),
      last_term = reactable::colDef(name = "Latest term"),
      last_pct = .retention_rate_coldef("Came back"),
      pooled_pct = .retention_rate_coldef("Over the terms"),
      # The line is the message; its verdict is the cell's tooltip.
      direction = reactable::colDef(name = "Trend", minWidth = 110, html = TRUE, cell = function(value, index) {
        as.character(tags$span(title = unname(DFW_DIRECTION_LABELS[value]), make_sparkline(series[[index]])))
      })))
}

# ── Shared results, as jobs ──────────────────────────────────────────────────
#
# Each result the page shares across sessions is a job, a key and a build, made
# here and nowhere else: the reactives below and the startup preload
# (retention_preload_jobs(), called from global.R) ask for the same thing, so
# the result built ahead is the one the page reads. `tables` is
# list(student_terms, attempts, degrees, programs, applicants, edges);
# `scope` is retention_page_scope().

.retention_check_tables <- function(tables) {
  missing <- setdiff(c("student_terms", "attempts", "degrees", "programs", "edges"), names(tables))
  if (length(missing)) {
    stop("[retention-dashboard.R] the Retention page's tables lack ", paste(missing, collapse = ", "), call. = FALSE)
  }
}

# One scope, one shared result, whatever order its campuses were picked in.
# No campus is every home campus.
retention_page_scope <- function(term_type, level, campus = NULL) {
  if (length(term_type) != 1L || !term_type %in% RETENTION_TERM_TYPES) {
    stop("[retention-dashboard.R] The Retention page takes one term type: ",
         paste(RETENTION_TERM_TYPES, collapse = " or "), call. = FALSE)
  }
  if (length(level) != 1L || is.na(level) || !nzchar(level)) {
    stop("[retention-dashboard.R] The Retention page takes one student level.", call. = FALSE)
  }
  list(term_type = unname(term_type), level = as.character(level),
       campus = if (length(campus) > 0L) sort(as.character(campus)) else NULL)
}

# What the page opens on: the main campuses, the first student level and
# falls, with each section's own control as it stands when the page loads.
retention_default_scope <- function(campuses) {
  list(level = names(CEDAR_STUDENT_LEVEL_LABELS)[[1]], campus = intersect(CEDAR_CAMPUS_MAIN, campuses),
       term_type = "fall", band_by = "entering", entry = "first_time")
}

# How often students come back, by semester, college and warning sign.
retention_payload_job <- function(tables, scope) {
  .retention_check_tables(tables)
  list(key = list("retention_dashboard", scope$term_type, scope$level, scope$campus),
       build = function() build_retention_dashboard(tables$student_terms, tables$attempts, tables$degrees, list(
         term_type = scope$term_type, student_level = scope$level, campus = scope$campus,
         data_edges = tables$edges, milestones = FALSE, courses = FALSE), programs = tables$programs))
}

# The courses where a DFW costs the most. It reads the payload's terms
# (`series`), so it is made once the payload is there.
retention_courses_job <- function(tables, scope, series) {
  .retention_check_tables(tables)
  list(key = list("retention_courses", scope$term_type, scope$level, scope$campus),
       build = function() retention_dashboard_course_list(
         tables$student_terms, tables$attempts, tables$degrees, series, list(
           student_level = scope$level, campus = scope$campus, data_edges = tables$edges)))
}

# The courses harder on students with lower GPAs, for one way of banding them.
retention_bands_job <- function(tables, scope, band_by) {
  .retention_check_tables(tables)
  list(key = list("retention_bands", scope$term_type, scope$level, scope$campus, band_by),
       build = function() retention_dashboard_band_courses(
         tables$attempts, tables$student_terms, tables$applicants, list(
           term_type = scope$term_type, student_level = scope$level, campus = scope$campus,
           data_edges = tables$edges, band_by = band_by)))
}

# Each fall's class as each year begins: one result for both term types.
retention_class_pace_job <- function(tables, scope) {
  .retention_check_tables(tables)
  list(key = list("class_pace", scope$level, scope$campus),
       build = function() build_class_pace(tables$student_terms, tables$degrees, tables$programs, list(
         student_level = scope$level, campus = scope$campus, data_edges = tables$edges)))
}

# Students behind on credits each spring, and what the summer did: one result
# for both term types.
# One year of study at a time (SUMMER_PACE_YEARS): the page opens on the first,
# which is the one built ahead.
retention_pace_summer_job <- function(tables, scope, year = SUMMER_PACE_YEAR_DEFAULT) {
  .retention_check_tables(tables)
  list(key = list("pace_summer", scope$level, scope$campus, year),
       build = function() build_pace_summer(
         tables$student_terms, tables$attempts, tables$degrees, tables$programs, list(
           student_level = scope$level, campus = scope$campus, year = year, data_edges = tables$edges)))
}

# What the preload builds: every part of the page as it opens, then the same
# for the other term type, which the Term type switch asks for. Opening the
# page built all of it for the first reader after a restart, about a minute
# during which the loading notice closed after the first part and R answered
# no one.
retention_preload_jobs <- function(tables, campuses) {
  .retention_check_tables(tables)
  opens_on <- retention_default_scope(campuses)
  types <- c(opens_on$term_type, setdiff(unname(RETENTION_TERM_TYPES), opens_on$term_type))
  unname(do.call(c, lapply(types, function(type) {
    scope <- retention_page_scope(type, opens_on$level, opens_on$campus)
    payload <- retention_payload_job(tables, scope)
    c(list(payload,
           # Made in its turn: it reads the payload the job before it built.
           function() {
             p <- cedar_shared_result(payload$key, payload$build)
             if (is.null(p) || nrow(p$series) == 0L) return(NULL)
             retention_courses_job(tables, scope, p$series)
           }),
      retention_entering_jobs(tables, scope, opens_on$entry),
      list(retention_bands_job(tables, scope, opens_on$band_by),
           retention_class_pace_job(tables, scope),
           retention_pace_summer_job(tables, scope)))
  })))
}

# ── Server ───────────────────────────────────────────────────────────────────

# student_terms, attempts, degrees, dims, edges   the loaded tables and edges.
# active   reactive: TRUE while the tab is open.
retentionDashboardServer <- function(id, student_terms, attempts, degrees, programs, applicants, dims, edges, active,
                                     course_dim, course_codes) {
  moduleServer(id, function(input, output, session) {
    college_names <- college_code_names(dims)
    tables <- list(student_terms = student_terms, attempts = attempts, degrees = degrees, programs = programs,
                   applicants = applicants, edges = edges)
    # A shared result read behind the page's overlay: the opening scope is
    # already there (the startup preload); another is built here the first
    # time anyone asks for it, each part behind the overlay in its turn. A
    # caught error is told to the reader and stores nothing.
    shared <- function(job, what, report_type = NULL) {
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = report_type, function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste0(what, ": ", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    }
    cedar_copy_url_observer(input, session, "copy_url", spec_title = "Retention",
                            values_fn = function() list(campus = input$campus, level = input$level,
                                                        term_type = input$term_type))
    # The page shows the opening scope when it is first opened, then whatever
    # the controls hold when Show Retention is pressed (or a link restores
    # them). The sections' own controls (who started as, GPA bands, steps) act
    # at once.
    run <- cedar_run_trigger(input, session, "button", spec_title = "Retention")
    shown <- cedar_shown_scope(input, session, run, active, c("campus", "level", "term_type"), spec_title = "Retention")
    # Each waits while the tab is closed, so nothing here builds then.
    term_type <- reactive({ s <- shown(); req(isTRUE(active()), s, s$term_type); s$term_type })
    level <- reactive({ s <- shown(); req(isTRUE(active()), s, s$level); s$level })
    # One scope, one shared result, whatever order its campuses were picked in.
    scope <- reactive({
      s <- shown(); req(isTRUE(active()), s)
      retention_page_scope(term_type(), level(), s$campus)
    })
    # The entering-class sections read this page's controls and its overlay.
    retentionEnteringClassesServer(
      "classes", student_terms, degrees, programs, attempts, course_dim, course_codes, edges,
      scope = scope, shared = shared)
    # Shared by every session (cedar_shared_result()): the tables are fixed for
    # the life of the process. The opening scope is built at start; another is
    # built by its first reader.
    payload <- reactive(shared(retention_payload_job(tables, scope()), "Retention", report_type = "retention_dashboard"))

    # Who is counted, as facts: the latest term's students, how they started,
    # and the levels left out. The rule is in each section's method.
    output$scope <- renderUI({
      p <- payload(); req(p, p$who)
      headcount_scope_bar(describe_retention_scope(p$who))
    })

    # The course list is the slowest part: read after the charts above it.
    courses <- reactive({
      p <- payload(); req(p, nrow(p$series) > 0L)
      shared(retention_courses_job(tables, scope(), p$series), "Courses")
    })

    bands <- reactive({
      req(input$band_by)
      if (identical(input$band_by, "hs") && is.null(applicants)) return(NULL)
      shared(retention_bands_job(tables, scope(), input$band_by), "Courses by GPA")
    })
    output$bands_finding <- renderUI({
      b <- bands()
      if (is.null(b)) return(empty_state("This reading needs high-school GPAs, which this installation does not hold, or could not be built; a notification says why."))
      lead_text(retention_band_sentence(b))
    })
    output$bands_guide <- renderUI({ b <- bands(); req(b); tags$ul(lapply(retention_band_guide(b), tags$li)) })
    output$bands_harder <- reactable::renderReactable({ b <- bands(); req(b); .retention_band_table(b$harder, b$meta$low_band) })
    output$bands_easier <- reactable::renderReactable({ b <- bands(); req(b); .retention_band_table(b$easier, b$meta$low_band, widest = "asc") })
    output$method_bands <- renderUI({
      b <- bands(); req(b)
      m <- b$meta
      tags$ul(
        tags$li(paste0("Graded attempts in ", paste(vapply(m$terms, fmt_term, character(1)), collapse = ", "),
                       " by students at the chosen level and home campus that term, transfer students included. ",
                       "Each course is read by the campus that taught it, and a student's other courses count ",
                       "wherever they were taught. The GPA band is ",
                       if (m$band_by == "entering") "the GPA a continuing student brought into the term, counted from their own earlier terms here; first-term students have none"
                       else "the high-school GPA on file for a student in their first graded term here",
                       ". A student is read once for each term: ", fmt_count(m$n_banded), " in all. ",
                       fmt_count(m$n_no_band), " more have no such GPA, and ", fmt_count(m$n_invalid),
                       " started before the data does, so their GPA cannot be added up; both are left out.")),
        tags$li(paste0("For each group, the DFW rate in the course is set beside the same students' DFW rate in the other ",
                       "courses they took that term. A student who is struggling everywhere shows it in both, so the ",
                       "difference is what this course adds. The gap is that difference for students with a GPA ",
                       m$low_band, " less the same difference for the course's other students: a course hard on everyone has no gap.")),
        tags$li(paste0("A course is read when both groups have ", m$min_n, " attempts, and listed when its gap is beyond ",
                       "chance alone (two standard errors). ", fmt_count(m$n_courses), " courses were read; with that ",
                       "many, chance alone lists some. Every such course is listed, the widest gap first. DFW grades the gap ",
                       "stands for is the gap times the attempts by students with a GPA ", m$low_band, ".")),
        tags$li("A place to look, not a finding. The other courses are each student's own choice of a term, and a course usually taken beside lighter ones shows a larger gap for that reason."))
    })

    # The chosen kind of student's semesters (display only: the payload holds both).
    # One kind of student and one starting season at a time: the semesters of
    # students who started in a fall and of those who started in a spring are
    # different lines, and drawn together they are too many to read.
    stage_rows <- reactive({
      p <- payload(); req(p, input$stage_entry, input$stage_started)
      retention_stage_entry(p$stages, input$stage_entry, input$stage_started)
    })
    # The chart is the answer (shiny-modules.md#below-a-chart): this says only
    # why there is no chart, or why it draws every student as one line.
    output$overall_status <- renderUI({
      p <- payload()
      if (is.null(p)) return(empty_state("The retention figures could not be built; the notification says why."))
      if (nrow(p$series) == 0L) return(empty_state("No student in this scope has a settled next term to read."))
      req(input$stage_entry, input$stage_started)
      if (NROW(stage_rows()$series) > 0L) return(NULL)
      who <- RETENTION_STAGE_WORDS[[input$stage_entry]]
      # No start on record for anyone of this kind, or none in the chosen season.
      if (NROW(retention_stage_entry(p$stages, input$stage_entry)$series) == 0L) {
        return(tags$p(class = "text-note", paste0("No ", who, " at this level have a start on record ",
                                                  "to count semesters from, so every student is drawn together.")))
      }
      tags$p(class = "text-note", paste0("No ", who, " who started in ", tolower(RETENTION_STAGE_STARTS[[input$stage_started]]),
                                         " have a semester that can be read at this level, so every student is drawn together."))
    })
    output$overall_plot <- plotly::renderPlotly({
      p <- payload(); req(p, nrow(p$series) > 0L, input$stage_entry, input$stage_started)
      if (NROW(stage_rows()$series) > 0L) plot_return_stages(p, input$stage_entry, input$stage_started) else plot_return_series(p)
    })
    output$method_overall <- renderUI({
      p <- payload(); req(p, input$stage_entry)
      m <- p$meta
      sel <- stage_rows()
      tags$ul(
        tags$li(paste0("Every student enrolled in each of the ", .retention_type(p), " terms (registered, or withdrawn ",
                       "after census) at the student level chosen above, counted once for each term, by the student's home campus. Came back means enrolled the next regular term, ",
                       "at UNM on any campus: summer is not a step, and moving campus is not leaving.")),
        tags$li(retention_who_note(p$who)),
        tags$li(paste0("Left out: ", fmt_count(m$n_graduated), " who finished rather than left. Finished means awarded a ",
                       "degree that term",
                       if (m$term_type == "spring") paste0(
                         " or in the summer after it (", fmt_count(m$n_finished_between), " students; ",
                         fmt_count(m$n_applied_between), " more have applied to graduate in a summer whose ",
                         "degrees are not posted yet, and are counted as finishing)") else "",
                       ". A degree on hold is not a degree.")),
        if (!is.null(retention_unsettled_words(m$unsettled))) tags$li(retention_unsettled_words(m$unsettled)),
        if (NROW(sel$series) > 0L) {
          st <- p$stages
          tagList(
            tags$li(paste0("Each line is a semester since the student arrived, as a first-time or a transfer student: ",
                           "the term they arrived is their 1st semester (the fall after, for a summer start), and ",
                           "every fall and spring after it counts, enrolled or not, so a student away for a year comes back in ",
                           "a later semester. A student who left and came back as a new transfer starts again. ",
                           if (m$term_type == "fall") "In a fall, the odd semesters are students who started in a fall or the summer before it, the even ones students who started in a spring. "
                           else "In a spring, the odd semesters are students who started in a spring, the even ones students who started in a fall or the summer before it. ",
                           "The switch over the chart draws one of the two at a time. ",
                           "Not by classification: a student's first semester here has none of its own, and the semester since they arrived counts every student who arrived. The dotted line is every student together.")),
            tags$li(paste0("In the dotted line only, counted over the terms: ", fmt_count(st$unplaced$n_no_start),
                           " with no start on record (readmitted, moved from another level, or here before the records begin); ",
                           fmt_count(st$unplaced$n_beyond), " after their ", .retention_ordinal(st$last), " semester; and ",
                           fmt_count(st$unplaced$n_before_records), " in a semester whose earliest starters came before the ",
                           "arrival records begin in ", fmt_term(st$arrivals_from), ", so that the semester's students could ",
                           "not all be placed.")),
            tags$li(paste0("A semester's line is rising or falling when its fitted slope is beyond both chance and the ",
                           "ordinary term-to-term swings. ",
                           paste0(sel$trend$stage_label, ": ", vapply(seq_len(nrow(sel$trend)), function(i)
                             retention_trend_arithmetic(sel$trend[i, , drop = FALSE]), character(1)), collapse = " "),
                           " Every student together: ", retention_trend_arithmetic(p$trend[1, , drop = FALSE]))),
            tags$li(paste0("Enrollment settled through ", fmt_term(m$edge), "; a semester's term is drawn when it has ",
                           m$min_n, " students whose return can be read",
                           if (sel$n_past > 0L) paste0(", and a semester with none in the latest term is left out (",
                                                       fmt_count(sel$n_past), ")") else "",
                           ". Hover a point for its counts.")))
        } else tagList(
          tags$li(paste0("The dashed line is the trend, fitted through the terms; it is rising or falling when its ",
                         "slope is beyond both chance and the ordinary term-to-term swings. ",
                         retention_trend_arithmetic(p$trend[1, , drop = FALSE]))),
          tags$li(paste0("Enrollment settled through ", fmt_term(m$edge), "; a term's rate needs ", m$min_n,
                         " students whose return can be read. Hover a term for its counts."))))
    })

    # Each fall's entering classes, year by year: read on their own, the
    # slowest part of the page.
    class_pace <- reactive(shared(retention_class_pace_job(tables, scope()), "Pace"))
    pace_step <- reactive({ req(input$pace_step); as.integer(input$pace_step) })
    # The chosen group's table: first-time students, or one band of transfer students.
    pace_table <- reactive({
      p <- class_pace(); req(p, input$pace_started)
      if (identical(input$pace_started, "first_time")) return(p$pace)
      band <- sub("^transfer:", "", input$pace_started)
      req(band %in% names(p$transfer))
      p$transfer[[band]]
    })
    pace_drawn <- function(pace) nrow(graduation_pace_shares(pace, pace_step())) > 0L
    output$pace_status <- renderUI({
      pace <- pace_table()
      if (!pace_drawn(pace)) empty_state(graduation_pace_lead(pace, pace_step()))
    })
    output$pace_plot <- plotly::renderPlotly({
      pace <- pace_table(); req(pace_drawn(pace)); plot_class_pace(pace, pace_step())
    })
    output$method_pace <- renderUI({
      p <- class_pace(); req(p)
      rates <- attr(p$pace, "pace")
      tags$ul(
        tags$li(paste0("An entering class is the students the record calls first-time that fall, at this level and ",
                       "home campus; a first-time student who started in the summer and enrolled that fall is in ",
                       "the fall class (", fmt_count(attr(p$pace, "n_summer_starts")), " students). ",
                       "A class of fewer than ", attr(p$pace, "min_n"), " is not drawn.")),
        tags$li(paste0("Transfer students are read apart, because they start part-way: each fall's students the record ",
                       "calls a new transfer, grouped by the credits they brought from elsewhere. For them the split is ",
                       "by the credits a term they earn here (", rates[["four_year"]], " or more, ", rates[["six_year"]],
                       " to ", rates[["four_year"]] - 1, ", fewer), not by a four-year pace: a student who brought 60 ",
                       "credits and earns ", rates[["four_year"]], " a term finishes in two years. Students who transfer ",
                       "in a spring are not in these classes.")),
        tags$li(graduation_transfer_record_note(p$transfer[[1]])),
        tags$li(paste0("A student the record never calls first-time or a new transfer (readmitted after time away, moved ",
                       "from another campus or level, or here before the records begin) is in no class here, though the ",
                       "return rates above count them.")),
        tags$li(paste0("Each student is in one part as the year begins: awarded a degree by then; enrolled that term; ",
                       "or not enrolled, which includes a student away for the term who later comes back.")),
        tags$li(paste0("An enrolled student is on pace for four years with ", rates[["four_year"]],
                       " credits completed here for each regular term since entering, counted before the term ",
                       "begins and with summer credits, and on pace for six with ", rates[["six_year"]],
                       ". Credit brought from elsewhere (test, dual or transfer credit) is not counted, so a ",
                       "student who arrived with credit is further along than shown.")),
        tags$li(paste0("A student whose first term here is the first term of the class lists may have earlier credits ",
                       "that cannot be seen, and is shown as enrolled with earlier credits not on record. The first ",
                       "first-time class is the exception: the record calls its ", fmt_count(attr(p$pace, "n_label_trusted")),
                       " students new that term, so their credits are counted from it. A few had earned credit here ",
                       "before entering (dual credit), and are a little further along than shown.")),
        tags$li(paste0("Degrees are posted through ", fmt_term(edges[["last_degree"]]), ". For a term after that, a student ",
                       "who has applied to graduate counts as having the degree from the following term.")),
        tags$li(paste0("Enrollment is settled through ", fmt_term(attr(p$pace, "edge")), " and credits are read through ",
                       fmt_term(attr(p$pace, "pace_edge")), ".")))
    })


    # Students behind on credits each spring, and what the summer did.
    pace_summer <- reactive({
      req(input$pace_summer_year)
      shared(retention_pace_summer_job(tables, scope(), input$pace_summer_year), "Summer and pace")
    })
    pace_summer_rows <- reactive({ s <- pace_summer(); req(s); summer_catch_up_by_term(s) })
    output$pace_summer_status <- renderUI({
      s <- pace_summer()
      if (is.null(s)) return(empty_state("The summer figures could not be built; the notification says why."))
      if (!any(pace_summer_rows()$n_behind > 0L)) empty_state("No spring in this scope has a graded summer after it to read.")
    })
    output$pace_summer_plot <- plotly::renderPlotly({
      rows <- pace_summer_rows(); req(any(rows$n_behind > 0L)); plot_summer_catch_up(rows)
    })
    output$pace_summer_table <- reactable::renderReactable({
      rows <- pace_summer_rows(); req(any(rows$n_behind > 0L))
      part <- function(n, pct) ifelse(is.na(pct), fmt_count(n), paste0(fmt_count(n), " · ", sprintf("%.1f%%", pct)))
      shown <- data.frame(
        term = vapply(rows$term, fmt_term, character(1)), n_known = rows$n_known,
        behind = part(rows$n_behind, rows$behind_pct), no_summer = part(rows$n_no_summer, rows$no_summer_pct),
        still_behind = part(rows$n_still_behind, rows$still_behind_pct),
        caught_up = part(rows$n_caught_up, rows$caught_up_pct), stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, sortable = FALSE, columns = list(
        term = reactable::colDef(name = "Behind after", minWidth = 110),
        n_known = reactable::colDef(name = "Students read", format = reactable::colFormat(separators = TRUE)),
        behind = reactable::colDef(name = "Behind, and share of those read", align = "right", minWidth = 130),
        no_summer = reactable::colDef(name = unname(SUMMER_CATCH_UP_PARTS[["n_no_summer"]]), align = "right", minWidth = 130),
        still_behind = reactable::colDef(name = unname(SUMMER_CATCH_UP_PARTS[["n_still_behind"]]), align = "right", minWidth = 130),
        caught_up = reactable::colDef(name = unname(SUMMER_CATCH_UP_PARTS[["n_caught_up"]]), align = "right", minWidth = 130)))
    })
    output$pace_summer_courses <- reactable::renderReactable({
      s <- pace_summer(); req(s)
      # `course_dim`, not `courses`: that name is this page's DFW course list.
      cedar_course_share_table(s$courses, describe_courses(s$courses$subject_course, course_dim, course_codes),
                               "Of those behind who took a summer course")
    })
    output$method_pace_summer <- renderUI({
      s <- pace_summer(); req(s)
      m <- s$meta
      rows <- pace_summer_rows()
      tags$ul(
        tags$li(paste0("First-time students who entered in a fall, read at the spring that ends their ", m$year,
                       " here, if enrolled that spring, so each bar is one entering class. Transfer students are ",
                       "not read here: they start part-way, so a four-year pace does not fit them. A student ",
                       "awarded a degree that spring is left out (", fmt_count(sum(rows$n_finished)),
                       " over these springs).")),
        tags$li(paste0("One year here is read at a time. A spring's students in all four years are four entering ",
                       "classes, and the first springs on record hold fewer of them, so every year added together ",
                       "would rise from spring to spring with no more students behind in any class.")),
        tags$li(paste0("Under each bar: the students behind, of those read that spring, and their share. In each ",
                       "part: its students, and their share of those behind.")),
        tags$li(paste0("Behind means fewer than ", m$pace_credits, " credits completed here for each fall and spring ",
                       "since entering, the pace that finishes in four years. Credit brought from elsewhere (test, ",
                       "dual or transfer credit) is not counted, so a student who arrived with credit is further ",
                       "along than shown and some counted as behind are not.")),
        tags$li(paste0("Caught up means the credits completed here that summer bring the total to that pace. A course ",
                       "attempted and not passed adds nothing. A spring is read once its summer's grades are posted ",
                       "(grades are posted through ", fmt_term(m$graded_edge), ").")),
        tags$li(paste0(fmt_count(sum(rows$n_unknown)), " students over these springs have a record that began before ",
                       "the class lists, so their total cannot be added up; they are in no bar.")),
        tags$li(if (length(m$course_terms) == 0L) "No summer in this scope has posted grades, so no course is listed."
                else paste0("Courses are graded attempts in ", paste(vapply(m$course_terms, fmt_term, character(1)), collapse = ", "),
                            ", by the campus that taught them, as a share of the ", fmt_count(m$n_course_students),
                            " students behind who took a course in those summers. A course taken by fewer than ",
                            m$min_n, " of them is not listed.")))
    })

    # ── Who Isn't Coming Back: the signs counted, then each on its own ──────
    sign_counted <- reactive({ p <- payload(); req(p, NROW(p$sign_counts) > 0L); prepare_sign_count_plot_data(p) })
    output$sign_count_latest <- renderUI({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      cedar_takeaway(retention_sign_count_takeaway(p),
                     absent = "No term has a rate for both the students with no sign and those with three or more.")
    })
    output$sign_count_plot <- plotly::renderPlotly({
      plotly::layout(plot_rate_lines(sign_counted(), "Came back the next regular term"), yaxis = list(range = c(0, 100)))
    })
    output$sign_count_table <- reactable::renderReactable({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      .retention_sign_count_table(p$sign_counts, "Of everyone who did not come back")
    })
    output$method_signs <- renderUI({
      p <- payload(); req(p)
      tags$ul(
        tags$li("The same students as the first section: everyone enrolled that term at the chosen level and home campus, transfer students included."),
        tags$li(paste0("Five signs are counted for each student, each known by the end of the term: ",
                       .retention_and(tolower(unname(RETENTION_SIGNS))), ". Each is defined under Each Sign on Its Own.")),
        tags$li(paste0("The signs overlap: a student who withdraws from a course can fall under ", FULL_TIME_TERM_CREDITS,
                       " credits by that alone, and one who passed none usually holds a DFW grade too. The count says ",
                       "how much is going wrong at once, not five separate things.")),
        tags$li("A sign that cannot be read for a student (no grade posted, or no GPA on record yet) is counted as not held, so a count is a floor."),
        tags$li(paste0("Read in terms with posted grades, through ", fmt_term(p$meta$graded_edge),
                       "; a line's rate needs ", p$meta$min_n, " students that term.")),
        tags$li("A sign marks who to reach before the term ends. It does not say why a student left."))
    })
    # The same lines for the students in one semester since they arrived. The
    # semesters offered are the ones the scope reads for that kind of student.
    sign_stage_choices <- reactive({
      p <- payload(); req(p, input$sign_entry)
      retention_sign_stage_choices(p, input$sign_entry)
    })
    observeEvent(sign_stage_choices(), {
      choices <- sign_stage_choices()
      held <- isolate(input$sign_stage)
      updateSelectInput(session, "sign_stage", choices = choices,
                        selected = if (length(held) == 1L && held %in% choices) held else utils::head(choices, 1L))
    })
    sign_stage_pick <- reactive({
      choices <- sign_stage_choices()
      req(length(choices) > 0L, input$sign_stage, input$sign_stage %in% choices)
      list(entry = input$sign_entry, stage = as.integer(input$sign_stage))
    })
    output$sign_stage_status <- renderUI({
      p <- payload(); req(p, input$sign_entry)
      if (length(sign_stage_choices()) > 0L) return(NULL)
      tags$p(class = "text-note", paste0("No semester has ", p$meta$min_n, " ", RETENTION_STAGE_WORDS[[input$sign_entry]],
                                         " to read in the latest term with posted grades."))
    })
    output$sign_stage_latest <- renderUI({
      p <- payload(); pick <- sign_stage_pick()
      cedar_takeaway(retention_sign_count_takeaway(p, pick$entry, pick$stage),
                     absent = "No term has a rate for both the students with no sign and those with three or more.")
    })
    output$sign_stage_plot <- plotly::renderPlotly({
      p <- payload(); pick <- sign_stage_pick()
      plotly::layout(plot_rate_lines(prepare_sign_count_plot_data(p, pick$entry, pick$stage), "Came back the next regular term"),
                     yaxis = list(range = c(0, 100)))
    })
    output$sign_stage_table <- reactable::renderReactable({
      p <- payload(); pick <- sign_stage_pick()
      .retention_sign_count_table(retention_sign_stage_rows(p, pick$entry, pick$stage),
                                  "Of the semester's students who did not come back")
    })
    output$method_sign_stage <- renderUI({
      p <- payload(); req(p)
      tags$ul(
        tags$li(paste0("The same five signs, counted the same way, for the students in one semester since they arrived: ",
                       "the semesters of How Often Students Come Back, first-time and transfer students apart.")),
        tags$li(paste0("A semester is offered, through the ", .retention_ordinal(RETENTION_SEMESTER_LAST), ", when it has ",
                       p$meta$min_n, " students in the latest term with posted grades. A term is read only when the ",
                       "arrival records reach back to the earliest start the semester can hold.")),
        tags$li(paste0("A student with no start on record (readmitted, moved from another level, or here before the ",
                       "records begin) is in no semester, so the semesters together hold fewer students than the chart above.")),
        tags$li(paste0("A line's rate needs ", p$meta$min_n, " students that term. The share of those who did not come ",
                       "back is of the semester's own students who did not.")),
        tags$li("A semester marked (spring start) holds the students who started in a spring."))
    })
    # At a Glance: every student together, then (below) the students who did
    # not come back by whether they had shown a sign.
    output$return_latest <- renderUI({
      p <- payload(); req(p, any(!is.na(p$series$return_pct)))
      cedar_takeaway(retention_return_takeaway(p))
    })
    output$return_plot <- plotly::renderPlotly({
      p <- payload(); req(p, any(!is.na(p$series$return_pct)))
      plotly::layout(plot_rate_lines(prepare_return_plot_data(p), "Came back the next regular term"),
                     yaxis = list(range = c(0, 100)))
    })
    output$return_table <- reactable::renderReactable({
      p <- payload(); req(p, any(!is.na(p$series$return_pct)))
      rows <- as.data.frame(retention_return_table(p))
      rows$term <- vapply(rows$term, fmt_term, character(1))
      reactable::reactable(rows, theme = cedar_tbl_theme, compact = TRUE, defaultPageSize = 20, columns = list(
        term = reactable::colDef(name = "Term"), n = cedar_count_coldef("Students"),
        k = cedar_count_coldef("Came back"), pct = .retention_rate_coldef("Came back, share"),
        n_left = cedar_count_coldef("Did not come back")))
    })
    output$method_glance <- renderUI({
      p <- payload(); req(p)
      tags$ul(
        tags$li(paste0("Coming Back is every student the page counts, whatever their semester here: each of the ",
                       .retention_type(p), " terms' students at the chosen level and home campus, less those who ",
                       "finished a degree, and how many were enrolled the next regular term. It is the dotted line of ",
                       "How Often Students Come Back, which reads the same students a semester at a time.")),
        tags$li(paste0("How Much of the Loss Showed a Sign reads the students who did not come back, in the terms ",
                       "with posted grades. Who Isn't Coming Back reads the five signs in full.")),
        tags$li(paste0("A term's figure needs ", p$meta$min_n, " students. Each chart's scale runs from 0 to 100%; ",
                       "the sections below draw the same rates closer in.")))
    })
    # The same counts from the side of the students who did not come back.
    output$sign_reach_latest <- renderUI({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      cedar_takeaway(retention_sign_reach_takeaway(p),
                     absent = paste0("No term has ", p$meta$min_n, " students who did not come back."))
    })
    output$sign_reach_plot <- plotly::renderPlotly({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      plotly::layout(plot_rate_lines(prepare_sign_reach_plot_data(p), "Of those who did not come back"),
                     yaxis = list(range = c(0, 100)))
    })
    output$sign_reach_table <- reactable::renderReactable({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      rows <- as.data.frame(retention_sign_reach_table(p))
      rows$term <- vapply(rows$term, fmt_term, character(1))
      lines <- unname(RETENTION_SIGN_REACH)
      reactable::reactable(rows, theme = cedar_tbl_theme, compact = TRUE, defaultPageSize = 20,
        columns = list(
          term = reactable::colDef(name = "Term"), n = cedar_count_coldef("Did not come back"),
          one_k = cedar_count_coldef("Students"), one_pct = .retention_rate_coldef("Share"),
          two_k = cedar_count_coldef("Students"), two_pct = .retention_rate_coldef("Share")),
        columnGroups = list(reactable::colGroup(name = lines[[1]], columns = c("one_k", "one_pct")),
                            reactable::colGroup(name = lines[[2]], columns = c("two_k", "two_pct"))))
    })
    output$method_sign_reach <- renderUI({
      p <- payload(); req(p)
      tags$ul(
        tags$li("The students who did not come back are those of the chart above: enrolled that term, followed into the next regular term, and not enrolled in it. A student awarded a degree is not among them."),
        tags$li(paste0("Five signs are counted for each, each known by the end of the term: ",
                       .retention_and(tolower(unname(RETENTION_SIGNS))), ". Who Isn't Coming Back defines each.")),
        tags$li(paste0("Each student is counted by how many of the five they had: at least one, ",
                       "and two or more. A sign that cannot be read for a student is counted as not held, so each share is a floor.")),
        tags$li(paste0("Read in terms with posted grades, through ", fmt_term(p$meta$graded_edge), "; a term's share needs ",
                       p$meta$min_n, " students who did not come back.")),
        tags$li("A sign is not a reason. It says how much of the loss could have been reached before the term ended."))
    })
    one_sign <- reactive({ p <- payload(); req(p, NROW(p$signs) > 0L, input$sign); prepare_sign_plot_data(p, input$sign) })
    output$sign_latest <- renderUI({
      p <- payload(); req(p, NROW(p$signs) > 0L, input$sign)
      cedar_takeaway(retention_sign_takeaway(p, input$sign),
                     absent = "No term has a rate for both the students with this sign and those without it.")
    })
    output$sign_plot <- plotly::renderPlotly({
      # One scale whichever sign is drawn: the switch moves the lines only.
      plotly::layout(plot_rate_lines(one_sign(), "Share of students"),
                     yaxis = list(range = retention_sign_axis_range(payload())))
    })
    output$signs_table <- reactable::renderReactable({
      p <- payload(); req(p, NROW(p$signs) > 0L)
      rows <- p$signs[order(-p$signs$term, match(p$signs$sign, names(RETENTION_SIGNS))), , drop = FALSE]
      shown <- data.frame(
        term = vapply(rows$term, fmt_term, character(1)), sign = unname(RETENTION_SIGNS[rows$sign]),
        n_with = rows$n_with, return_with = rows$return_with_pct, return_without = rows$return_without_pct,
        left_with = rows$n_with - rows$returned_with, share = rows$share_of_nonreturners_pct, stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, defaultPageSize = 20, columns = list(
        term = reactable::colDef(name = "Term"),
        sign = reactable::colDef(name = "Warning sign", minWidth = 160),
        n_with = cedar_count_coldef("Students with it"),
        return_with = .retention_rate_coldef("Came back, with it"),
        return_without = .retention_rate_coldef("Came back, without it"),
        left_with = cedar_count_coldef("Did not come back, with it"),
        share = .retention_rate_coldef("Of those who didn't come back, had it")))
    })
    output$method_sign <- renderUI({
      p <- payload(); req(p)
      tags$ul(
        tags$li("A late withdrawal: at least one course dropped after census that term."),
        tags$li(paste0("A DFW grade: at least one D, F or other non-passing grade posted that term (a late ",
                       "withdrawal is counted apart).")),
        tags$li(paste0("Passed none of their courses: no credit completed that term, whether every grade posted was ",
                       "a non-passing one or every course was withdrawn from.")),
        tags$li(paste0("Fewer than ", FULL_TIME_TERM_CREDITS, " credits: the courses the student was still registered ",
                       "in at the end of the term add up to fewer, the load most aid counts as full time for an ",
                       "undergraduate. A course withdrawn from is not carried.")),
        tags$li(paste0("GPA under ", formatC(EXIT_GPA_FLOOR, format = "f", digits = 1), " coming in: the grades earned ",
                       "here before the term average under it. Not read in a student's first graded term, or where ",
                       "their record began before the class lists.")),
        tags$li(paste0("A student whose sign cannot be read is in neither line: with no grade posted, for the two ",
                       "signs that read a grade; with no GPA on record, for the last. The grade signs are read ",
                       "through ", fmt_term(p$meta$graded_edge), ".")),
        tags$li("Each sign is read apart: a student may carry several, so the shares of those who did not come back add to more than 100%."),
        tags$li(paste0("A line's rate needs ", p$meta$min_n, " students that term.")))
    })

    output$college_table <- reactable::renderReactable({
      p <- payload(); req(p, NROW(p$groups) > 0L)
      .retention_group_table(p$groups[p$groups$dimension == "college", , drop = FALSE], college_names)
    })
    output$method_groups <- renderUI({
      p <- payload(); req(p)
      tags$ul(
        tags$li("The same students as the first section: everyone enrolled that term at the chosen level and home campus, transfer students included."),
        tags$li("College is the college of the student's primary major that term."),
        tags$li(paste0("A group's rate is read in each term it had ", p$meta$min_n, " or more students whose return ",
                       "could be read; a group not read in the latest term is left out (",
                       fmt_count(p$meta$n_groups_past), " here). Sorted with the lowest latest rate first.")))
    })

    output$courses_table <- reactable::renderReactable({
      crs <- courses(); req(crs, NROW(crs$listed) > 0L)
      top <- crs$listed
      shown <- data.frame(course = top$subject_course, campus = top$campus, n_dfw = top$pop_n_dfw,
                          dfw_rate = top$pop_dfw_rate, after_dfw = 1 - top$pop_dfw_stopout_rate,
                          after_pass = 1 - top$pop_pass_stopout_rate, gap = 100 * top$pop_stopout_gap,
                          excess = round(top$excess_not_back), stringsAsFactors = FALSE)
      # Widest gap first: the page asks where a DFW costs a student the most.
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE,
                           defaultSorted = list(gap = "desc"), columns = list(
        course = reactable::colDef(name = "Course"), campus = reactable::colDef(name = "Campus"),
        n_dfw = cedar_count_coldef("Students with a DFW"),
        dfw_rate = cedar_percent_coldef("DFW rate"),
        after_dfw = cedar_percent_coldef("Came back after a DFW"),
        after_pass = cedar_percent_coldef("Came back after passing"),
        gap = cedar_points_coldef("Gap (points)"),
        excess = cedar_count_coldef("Not back, beyond the passers' rate")))
    })
    output$method_courses <- renderUI({
      p <- payload(); crs <- courses(); req(p, crs)
      terms <- crs$terms
      tags$ul(
        tags$li(paste0("The students of the latest ", length(terms), " ", .retention_type(p), " terms with posted grades (",
                       paste(vapply(terms, fmt_term, character(1)), collapse = ", "), ") at the chosen level and home ",
                       "campus, transfer students included; each course is read by the campus that taught it. ",
                       "A degree that term counts as finishing, not leaving.")),
        tags$li(paste0("A course is listed when 100 or more of these students took it, 20 or more got a DFW, and the ",
                       "students who did not pass came back less often than those who passed by more than chance ",
                       "alone would explain. Each course is tested on its own, so among this many courses chance ",
                       "still lists a few (a chi-squared test at the 5% level, not adjusted across courses).")),
        tags$li(paste0("Chosen by the students a gap stands for: the students with a DFW times the gap, how many ",
                       "more did not come back than would have at the passers' rate, so a large course with a ",
                       "moderate gap is chosen before a small one with a wide gap. The top 25 are listed, shown ",
                       "with the widest gap first; a column's heading sorts by it.")),
        tags$li("The gap describes who fails the course as much as the course itself; Course Dynamics > Downstream > Coming Back reads one course in depth."))
    })
  })
}
