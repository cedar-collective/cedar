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
# The module holds no analysis: it collects the term type, level, home
# campuses and colleges, calls build_retention_dashboard() (features/retention-dashboard.R)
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
#   retentionDashboardUI(id, campuses, colleges)
#   retentionDashboardServer(id, student_terms, attempts, degrees, dims, edges, active, ..., registrations, sections)

RETENTION_TERM_TYPES <- c(Fall = "fall", Spring = "spring")

# campuses  the home campuses to offer; it opens on the main campus
#           (CEDAR_CAMPUS_MAIN), and none selected reads every campus.
# colleges  the colleges to offer (graduation_college_choices(): a student's
#           college is their major's); none picked reads every college. With
#           one or more picked, every section reads their students, Coming
#           Back sets them beside UNM's line, and their departments stand
#           where the colleges were.
retentionDashboardUI <- function(id, campuses, colleges) {
  ns <- NS(id)
  entering <- retentionEnteringClassesUI(ns("classes"))
  tagList(
    filter_bar(
      "Retention",
      "From the first semester on: are students coming back, are they keeping pace, and who is not?",
      fluidRow(
        # Opens on the main campuses, student_levels.csv's first level and fall.
        cedar_rate_scope_inputs(ns, NULL, c("campus", "college", "level", "term_type"), campus = "home",
          choices = list(campus = campuses, college = colleges, term_type = RETENTION_TERM_TYPES),
          selected = list(campus = intersect(CEDAR_CAMPUS_MAIN, campuses), term_type = "fall"),
          widths = c(campus = 2, college = 3, level = 2, term_type = 2)),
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
      "Term by term: how many students came back, and did those who did not show a warning sign more often than those who did?",
      method = uiOutput(ns("method_glance")), concept = "retention.glance",
      dashboard_subsection(
        "Coming Back",
        "Of every student counted, how many were enrolled again the next fall or spring?",
        div(class = "trend-row trend-row--takeaway",
            uiOutput(ns("return_latest")),
            plotly::plotlyOutput(ns("return_plot"), height = "320px")),
        cedar_data_panel(reactable::reactableOutput(ns("return_table")),
                         description = "Each term's students, how many came back, and how many did not."),
        uiOutput(ns("college_link"))),
      dashboard_subsection(
        "Warning Signs Among Those Who Left",
        "Did the students who did not come back have a warning sign by the end of the term more often than the students who came back?",
        method = uiOutput(ns("method_sign_reach")),
        # What a sign is, open: every number here reads by it.
        p(class = "cedar-body", retention_sign_definition()),
        radioButtons(ns("sign_reach_from"), "Count the students who had",
                     choices = stats::setNames(names(RETENTION_SIGN_REACH), tolower(unname(RETENTION_SIGN_REACH))),
                     selected = "one", inline = TRUE),
        div(class = "trend-row trend-row--takeaway",
            uiOutput(ns("sign_reach_latest")),
            plotly::plotlyOutput(ns("sign_reach_plot"), height = "320px")),
        cedar_data_panel(reactable::reactableOutput(ns("sign_reach_table")),
                         description = "Each term's students who did not come back and who came back, how many of each had the signs, and the gap."))
    ),
    dashboard_section(
      "How Often Students Come Back",
      paste("Each line is the students at one point in their time here, such as their 3rd semester, read across the",
            "years: is the share who come back the next term rising or falling? A line is not one class followed",
            "over time; the next section follows each class."),
      method = uiOutput(ns("method_overall")), concept = "retention.return-rate",
      fluidRow(
        column(6, radioButtons(ns("stage_entry"), "Students",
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
      # "By College", or with colleges chosen "By Department": the server names it.
      tags$span(id = ns("groups_title"), class = "shiny-text-output", "By College"),
      tags$span(id = ns("groups_question"), class = "shiny-text-output",
                paste("Students grouped by the college of their main major that term, coming back anywhere at UNM:",
                      "is the share who came back the next fall or spring moving the same way in every college?")),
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
          column(6, radioButtons(ns("sign_entry"), "Students",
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
    # Of the students who dropped a class, did those who took a later one come back more often?
    retentionAfterDropsUI(ns("after_drops")),
    dashboard_section(
      "Still Here, and Moving Forward?",
      "As each year begins, are the students still enrolled from each fall's class earning credits fast enough to finish?",
      method = uiOutput(ns("method_pace")), concept = "retention.class-pace",
      fluidRow(
        column(7, radioButtons(ns("pace_started"), "Students",
                               choices = c(stats::setNames("first_time", ARRIVAL_STARTED_FIRST_TIME),
                                           stats::setNames(paste0("transfer:", exit_credit_band_labels(GRADUATION_ARRIVAL_BREAKS)),
                                                           paste0(ARRIVAL_STARTED_TRANSFER, ", brought ", tolower(exit_credit_band_labels(GRADUATION_ARRIVAL_BREAKS)), " credits"))),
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
        "A row a course where students with lower GPAs fail it more often than their other courses that term, by a wider margin than the course's other students do. That margin is the Gap, the widest first.",
        reactable::reactableOutput(ns("bands_harder"))),
      dashboard_subsection(
        "Where They Hold Their Own",
        "A row a course where students with lower GPAs do about as well as in their other courses that term, or better, while the course's other students do worse. The Gap is in their favour, the widest first.",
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
    gap = rows$gap_pts, grades = rows$excess_dfw, stringsAsFactors = FALSE)
  reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, columns = list(
    # Eleven columns: each is given the width its heading needs, so the table fits the page.
    course = reactable::colDef(name = "Course", minWidth = 100), campus = reactable::colDef(name = "Campus", minWidth = 70),
    low_n = cedar_count_coldef("Attempts", minWidth = 80),
    low_dfw = cedar_percent_coldef("DFW here", minWidth = 75),
    low_other = cedar_percent_coldef("DFW in their other courses", minWidth = 100),
    low_more = cedar_points_coldef("More here (points)", minWidth = 85),
    rest_dfw = cedar_percent_coldef("DFW here", minWidth = 75),
    rest_other = cedar_percent_coldef("DFW in their other courses", minWidth = 100),
    rest_more = cedar_points_coldef("More here (points)", minWidth = 85),
    gap = cedar_points_coldef("Gap (points)", chance = 2 * rows$gap_se, minWidth = 110),
    grades = reactable::colDef(name = "Extra DFW grades", align = "right", minWidth = 105,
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

# One scope, one shared result, whatever order its campuses and colleges were
# picked in. No campus is every home campus; no college, every college.
retention_page_scope <- function(term_type, level, campus = NULL, college = NULL) {
  if (length(term_type) != 1L || !term_type %in% RETENTION_TERM_TYPES) {
    stop("[retention-dashboard.R] The Retention page takes one term type: ",
         paste(RETENTION_TERM_TYPES, collapse = " or "), call. = FALSE)
  }
  if (length(level) != 1L || is.na(level) || !nzchar(level)) {
    stop("[retention-dashboard.R] The Retention page takes one student level.", call. = FALSE)
  }
  list(term_type = unname(term_type), level = as.character(level),
       campus = if (length(campus) > 0L) sort(as.character(campus)) else NULL,
       college = if (length(college) > 0L) sort(as.character(college)) else NULL)
}

# What the page opens on: the main campuses, the first student level and
# falls, with each section's own control as it stands when the page loads.
retention_default_scope <- function(campuses) {
  list(level = names(CEDAR_STUDENT_LEVEL_LABELS)[[1]], campus = intersect(CEDAR_CAMPUS_MAIN, campuses),
       college = NULL, term_type = "fall", band_by = "entering", entry = "first_time")
}

# How often students come back, by semester, college and warning sign.
retention_payload_job <- function(tables, scope) {
  .retention_check_tables(tables)
  # A college chosen is named from the dimension tables (tables$dims).
  list(key = list("retention_dashboard", scope$term_type, scope$level, scope$campus, scope$college),
       build = function() build_retention_dashboard(tables$student_terms, tables$attempts, tables$degrees, list(
         term_type = scope$term_type, student_level = scope$level, campus = scope$campus, college = scope$college,
         data_edges = tables$edges, milestones = FALSE, courses = FALSE), programs = tables$programs,
         dims = tables$dims))
}

# The courses where a DFW costs the most. It reads the payload's terms
# (`series`), so it is made once the payload is there.
retention_courses_job <- function(tables, scope, series) {
  .retention_check_tables(tables)
  list(key = list("retention_courses", scope$term_type, scope$level, scope$campus, scope$college),
       build = function() retention_dashboard_course_list(
         tables$student_terms, tables$attempts, tables$degrees, series, list(
           student_level = scope$level, campus = scope$campus, college = scope$college, data_edges = tables$edges)))
}

# The courses harder on students with lower GPAs, for one way of banding them.
retention_bands_job <- function(tables, scope, band_by) {
  .retention_check_tables(tables)
  list(key = list("retention_bands", scope$term_type, scope$level, scope$campus, scope$college, band_by),
       build = function() retention_dashboard_band_courses(
         tables$attempts, tables$student_terms, tables$applicants, list(
           term_type = scope$term_type, student_level = scope$level, campus = scope$campus, college = scope$college,
           data_edges = tables$edges, band_by = band_by)))
}

# Each fall's class as each year begins: one result for both term types.
retention_class_pace_job <- function(tables, scope) {
  .retention_check_tables(tables)
  list(key = list("class_pace", scope$level, scope$campus, scope$college),
       build = function() build_class_pace(tables$student_terms, tables$degrees, tables$programs, list(
         student_level = scope$level, campus = scope$campus, college = scope$college, data_edges = tables$edges)))
}

# Students behind on credits each spring, and what the summer did: one result
# for both term types.
# One year of study at a time (SUMMER_PACE_YEARS): the page opens on the first,
# which is the one built ahead.
retention_pace_summer_job <- function(tables, scope, year = SUMMER_PACE_YEAR_DEFAULT) {
  .retention_check_tables(tables)
  list(key = list("pace_summer", scope$level, scope$campus, scope$college, year),
       build = function() build_pace_summer(
         tables$student_terms, tables$attempts, tables$degrees, tables$programs, list(
           student_level = scope$level, campus = scope$campus, college = scope$college, year = year,
           data_edges = tables$edges)))
}

# What the preload builds: every part of the page as it opens, then the same
# for the other term type, which the Term type switch asks for. Opening the
# page built all of it for the first reader after a restart, about a minute
# during which the loading notice closed after the first part and R answered
# no one.
retention_preload_jobs <- function(tables, campuses) {
  # The page opens on every college; the dimension tables name the
  # accelerated online programs After Dropping a Class leaves out.
  .retention_check_tables(tables)
  opens_on <- retention_default_scope(campuses)
  types <- c(opens_on$term_type, setdiff(unname(RETENTION_TERM_TYPES), opens_on$term_type))
  unname(do.call(c, lapply(types, function(type) {
    .retention_scope_jobs(tables, retention_page_scope(type, opens_on$level, opens_on$campus, opens_on$college),
                          opens_on)
  })))
}

# Each college's page as Show Retention opens it with that one college picked
# and everything else as the page opens: falls only (the user, 2026-12-23), a
# minute or more each, which a reader waited through on every college's first
# run. `colleges` are the codes the page offers (graduation_college_choices()).
retention_college_preload_jobs <- function(tables, campuses, colleges) {
  .retention_check_tables(tables)
  opens_on <- retention_default_scope(campuses)
  unname(do.call(c, lapply(unname(colleges), function(college) {
    .retention_scope_jobs(tables, retention_page_scope("fall", opens_on$level, opens_on$campus, college), opens_on)
  })))
}

# Every result the page reads for one scope, each section's own control as the
# page opens (`opens_on`, retention_default_scope()).
.retention_scope_jobs <- function(tables, scope, opens_on) {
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
         retention_pace_summer_job(tables, scope),
         retention_after_drops_job(tables, scope)))
}

# ── Server ───────────────────────────────────────────────────────────────────

# student_terms, attempts, degrees, dims, edges   the loaded tables and edges.
# registrations, sections   the class list and the schedule (After Dropping a Class).
# active   reactive: TRUE while the tab is open.
retentionDashboardServer <- function(id, student_terms, attempts, degrees, programs, applicants, dims, edges, active,
                                     course_dim, course_codes, registrations, sections) {
  moduleServer(id, function(input, output, session) {
    college_names <- college_code_names(dims)
    units <- unit_names(dims)
    dept_names <- stats::setNames(units$dept_name, units$dept_code)
    tables <- list(student_terms = student_terms, attempts = attempts, degrees = degrees, programs = programs,
                   applicants = applicants, edges = edges, dims = dims)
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
                            values_fn = function() list(campus = input$campus, college = input$college,
                                                        level = input$level, term_type = input$term_type))
    # The page shows the opening scope when it is first opened, then whatever
    # the controls hold when Show Retention is pressed (or a link restores
    # them). The sections' own controls (who started as, GPA bands, steps) act
    # at once.
    run <- cedar_run_trigger(input, session, "button", spec_title = "Retention")
    shown <- cedar_shown_scope(input, session, run, active, c("campus", "college", "level", "term_type"),
                               spec_title = "Retention")
    # Each waits while the tab is closed, so nothing here builds then.
    term_type <- reactive({ s <- shown(); req(isTRUE(active()), s, s$term_type); s$term_type })
    level <- reactive({ s <- shown(); req(isTRUE(active()), s, s$level); s$level })
    # One scope, one shared result, whatever order its campuses and colleges
    # were picked in.
    scope <- reactive({
      s <- shown(); req(isTRUE(active()), s)
      retention_page_scope(term_type(), level(), s$campus, s$college)
    })
    # The entering-class sections read this page's controls and its overlay.
    retentionEnteringClassesServer(
      "classes", student_terms, degrees, programs, attempts, course_dim, course_codes, edges,
      scope = scope, shared = shared)
    # After Dropping a Class reads the class list's dates and the schedule too.
    retentionAfterDropsServer("after_drops", c(tables, list(registrations = registrations, sections = sections)),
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
      entering <- m$band_by == "entering"
      low <- paste0("a GPA ", m$low_band)
      cedar_method_notes(
        start = c(
          paste0("We start with the students on this page and every course they got a grade in, or withdrew from late, in ",
                 .retention_and(vapply(m$terms, fmt_term, character(1))), "."),
          if (entering) "We group the students by the GPA they had when the term began, worked out from their earlier grades here."
          else "We group the students by their high-school GPA. Only students in their first graded term here are counted."),
        count = c(
          paste0("For each course we work out four DFW rates, the share of grades that were a D, an F or a withdrawal. ",
                 "Two are for the students with ", low, ": their rate in this course, and their rate in all the other ",
                 "courses they took the same term. The other two are the same pair of rates for everyone else in the course."),
          "For each group we subtract the second rate from the first. That tells us how much harder this course was for those students than the rest of their own term."),
        compare = c(
          paste0("The Gap is that difference for the students with ", low, ", minus the same difference for everyone ",
                 "else. If a course is equally hard for everyone, the Gap is zero."),
          paste0("We list a course only when its Gap is larger than we would expect from chance alone (more than two ",
                 "standard errors from zero). We checked ", fmt_count(m$n_courses), " courses. With that many, chance ",
                 "alone would still put a few on each list, and the line above the tables says about how many.")),
        left_out = c(
          paste0("A course is checked only when both groups have at least ", m$min_n, " grades in it."),
          paste0("We counted each student once for each term, ", fmt_count(m$n_banded), " in all. We left out ",
                 fmt_count(m$n_no_band), if (entering) " who had no GPA here yet" else " with no high-school GPA in the records",
                 ", and ", fmt_count(m$n_invalid), " whose studies here began before our records do, because we cannot ",
                 "work out their GPA.")),
        caution = "Students choose which courses to take together. If a course is usually taken alongside easier ones, its Gap will look larger for that reason. A course on this list deserves a closer look before anyone draws a conclusion about it.",
        statistics = "retention#courses-by-gpa")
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
      if (nrow(p$series) == 0L) return(empty_state("No student in these filters has a next term that is complete yet."))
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
      staged <- NROW(sel$series) > 0L
      st <- p$stages
      type <- .retention_type(p)
      cedar_method_notes(
        start = c(
          paste0("We start with the registration records. For each ", type, " term we take every student at the level ",
                 "and home campus chosen above who was enrolled after the drop deadline, including students who later ",
                 "withdrew. Each student counts once a term."),
          retention_who_note(p$who)),
        count = c(
          "For each student we look at the next fall or spring term and check whether they were enrolled at UNM, on any campus. If they were, we say they came back. We skip summer.",
          if (staged) paste0(
            "We then group the students by how long it has been since they started here. The term a student starts is ",
            "their 1st semester, and every fall and spring after it adds one, whether or not they enrolled. ",
            if (m$term_type == "fall") "In a fall term, students in an odd-numbered semester started in a fall or the summer before it. Students in an even-numbered semester started in a spring. "
            else "In a spring term, students in an odd-numbered semester started in a spring. Students in an even-numbered semester started in a fall or the summer before it. ",
            "Each line is one semester. The dotted line is all the students together.")),
        compare = tagList(
          tags$p(method_trend_words(3L)),
          tags$ul(
            if (staged) lapply(seq_len(nrow(sel$trend)), function(i) {
              tags$li(paste0(sel$trend$stage_label[[i]], ": ", retention_trend_arithmetic(sel$trend[i, , drop = FALSE])))
            }),
            # A scope with no student has no line to word (ISSUES I153).
            if (NROW(p$trend) > 0L) {
              tags$li(paste0("All students together: ", retention_trend_arithmetic(p$trend[1, , drop = FALSE])))
            })),
        left_out = c(
          paste0("We leave out students in the term they finished a degree",
                 if (m$term_type == "spring") paste0(
                   " or in the summer after it") else "",
                 ": ", fmt_count(m$n_graduated), " over the terms shown.",
                 if (m$term_type == "spring") paste0(
                   " Of these, ", fmt_count(m$n_finished_between), " finished in the summer, and ", fmt_count(m$n_applied_between),
                   " have applied to graduate in a summer whose degrees are not recorded yet.") else ""),
          if (staged) paste0(
            "Some students are in the dotted line but in no semester's line. Counting each student once a term, they are ", fmt_count(st$unplaced$n_no_start),
            " whose start here is not in the records (for example, students who were readmitted or moved from another ",
            "level); ", fmt_count(st$unplaced$n_beyond), " who are past their ", .retention_ordinal(st$last),
            " semester; and ", fmt_count(st$unplaced$n_before_records), " in a semester that reaches back before our ",
            "records of new students begin, in ", fmt_term(st$arrivals_from), "."),
          paste0("A point is drawn only when at least ", m$min_n, " students stand behind it.",
                 if (staged && sel$n_past > 0L) paste0(" We leave out ", fmt_count(sel$n_past),
                                                      " semesters that had too few students in the latest term.") else "")),
        current = c(
          paste0("Registration records are complete through ", fmt_term(m$edge), ", so the latest term shown is the last one whose following term we can see in full."),
          retention_unsettled_words(m$unsettled)),
        statistics = "retention#coming-back")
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
      cedar_method_notes(
        start = c(
          paste0("We start with each fall's new students. A class of first-time students is everyone the registrar ",
                 "recorded as first-time that fall, plus ", fmt_count(attr(p$pace, "n_summer_starts")),
                 " who started in the summer and enrolled that fall."),
          "Transfer students are shown separately, grouped by how many credits they brought with them."),
        count = c(
          "At the start of each year we put every student in the class in one group: they have a degree, they are enrolled, or they are not enrolled. A student who is away that term and returns later counts as not enrolled.",
          paste0("We split the enrolled students by the credits they have completed here, including in summer, divided by ",
                 "the number of falls and springs since they started. First-time students who complete ",
                 rates[["four_year"]], " credits a term are on track for four years, and those who complete ",
                 rates[["six_year"]], " are on track for six."),
          paste0("For transfer students the same split shows how fast they are earning credits here: ", rates[["four_year"]],
                 " or more a term, ", rates[["six_year"]], " to ", rates[["four_year"]] - 1, ", or fewer. It does not say when ",
                 "they will finish, because they arrived with credits already.")),
        left_out = c(
          "Credits from elsewhere (test scores, dual credit or transfer) are not counted toward the pace, so a student who arrived with credit is further along than this chart shows.",
          "Students whom the registrar never recorded as first-time or as a new transfer are in no class here. Neither are students who transferred in a spring.",
          graduation_transfer_record_note(p$transfer[[1]]),
          paste0("Some students started here before our records begin, so we cannot see all their credits. They appear as ",
                 "\"enrolled, earlier credits not on record\". The exception is the first class of first-time students (",
                 fmt_count(attr(p$pace, "n_label_trusted")), " students): the registrar recorded them as new that term, ",
                 "so we count their credits from there."),
          paste0("A class with fewer than ", attr(p$pace, "min_n"), " students is not drawn.")),
        current = paste0(
          "Registration records are complete through ", fmt_term(attr(p$pace, "edge")), ", and credits can be counted through ",
          fmt_term(attr(p$pace, "pace_edge")), ". Degrees are recorded through ", fmt_term(edges[["last_degree"]]),
          ". After that, a student who has applied to graduate counts as having the degree from the following term."),
        statistics = "retention#pace")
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
      cedar_method_notes(
        start = paste0("We start with first-time students who entered in a fall and were enrolled in the spring at the end ",
                       "of their ", m$year, " here. Each bar is one entering class. Transfer students are not included, ",
                       "because a four-year pace does not fit a student who arrived with credits."),
        count = c(
          paste0("We add up the credits each student has completed here. A student is behind when the total is less than ",
                 m$pace_credits, " credits for each fall and spring since they entered, the rate needed to finish in four years."),
          "For the students who were behind, we then look at the summer that followed. We count how many took no summer course, how many took one and were still behind afterwards, and how many completed enough credits to catch up. A summer course they did not pass adds no credits."),
        left_out = c(
          paste0("We leave out ", fmt_count(sum(rows$n_finished)), " students who were awarded a degree that spring, and ",
                 fmt_count(sum(rows$n_unknown)), " who started here before our records begin, because we cannot add up all their credits."),
          "Credits from elsewhere (test scores, dual credit or transfer) are not counted, so some of the students shown as behind are not."),
        caution = "We show one year of study at a time. If all four years were added together, the bars would grow over time simply because our records hold more entering classes in recent years.",
        current = c(
          paste0("A spring appears once the grades for the following summer are in. Grades are in through ", fmt_term(m$graded_edge), "."),
          if (length(m$course_terms) == 0L) "No summer in this view has grades yet, so no courses are listed."
          else paste0("The course list covers ", .retention_and(vapply(m$course_terms, fmt_term, character(1))),
                      ". Each share is out of the ", fmt_count(m$n_course_students), " students who were behind and took a ",
                      "summer course. Courses taken by fewer than ", m$min_n, " of them are not listed.")),
        statistics = "retention#summer-pace")
    })

    # ── Who Isn't Coming Back: the signs counted, then each on its own ──────
    sign_counted <- reactive({ p <- payload(); req(p, NROW(p$sign_counts) > 0L); prepare_sign_count_plot_data(p) })
    output$sign_count_latest <- renderUI({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      cedar_takeaway(retention_sign_count_takeaway(p),
                     absent = "No term has a rate for both the students with no sign and those with three or more.")
    })
    output$sign_count_plot <- plotly::renderPlotly({
      plotly::layout(plot_rate_lines(sign_counted(), "Came back the next fall or spring"), yaxis = list(range = c(0, 100)))
    })
    output$sign_count_table <- reactable::renderReactable({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      .retention_sign_count_table(p$sign_counts, "Of everyone who did not come back")
    })
    output$method_signs <- renderUI({
      p <- payload(); req(p)
      cedar_method_notes(
        start = "We start with the same students as the sections above: everyone at the chosen level and home campus who was enrolled that term, including transfer students.",
        count = c(
          paste0("For each student we check five things that are known by the end of the term: ",
                 .retention_and(unname(RETENTION_SIGN_WORDS)), ". Each Sign on Its Own, below, says exactly what each one means."),
          "We count how many of the five each student had, and put the students in four groups: none, one, two, and three or more. For each group we work out the share who were enrolled the next fall or spring."),
        left_out = paste0("We leave out students who finished a degree. A group needs at least ", p$meta$min_n,
                          " students in a term to have a point on the chart."),
        caution = c(
          paste0("The signs overlap. A student who withdraws from a course may drop below ", FULL_TIME_TERM_CREDITS,
                 " credits for that reason alone, and a student who passed nothing usually has a failing grade as well."),
          "When we cannot tell whether a student had a sign, for example because a grade is missing, we count it as not present. The true number of signs may be higher.",
          "Students with more signs come back less often, but this does not tell us why any one of them left."),
        current = paste0("Only terms with grades are shown. Grades are in through ", fmt_term(p$meta$graded_edge), "."),
        compare = cedar_plus_minus_note(),
        statistics = "retention#warning-signs")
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
      plotly::layout(plot_rate_lines(prepare_sign_count_plot_data(p, pick$entry, pick$stage), "Came back the next fall or spring"),
                     yaxis = list(range = c(0, 100)))
    })
    output$sign_stage_table <- reactable::renderReactable({
      p <- payload(); pick <- sign_stage_pick()
      .retention_sign_count_table(retention_sign_stage_rows(p, pick$entry, pick$stage),
                                  "Of the semester's students who did not come back")
    })
    output$method_sign_stage <- renderUI({
      p <- payload(); req(p)
      cedar_method_notes(
        start = "We take the students from the chart above and keep those in one semester, counted from when they started here. First-time and transfer students are shown separately.",
        count = "We count the same five signs in the same way. The share of those who did not come back is out of the chosen semester's students only.",
        left_out = c(
          paste0("You can choose any semester through the ", .retention_ordinal(RETENTION_SEMESTER_LAST), " that had at least ",
                 p$meta$min_n, " students in the latest term with grades. A group needs the same number to have a point on the chart."),
          "Students whose start here is not in the records (for example, those who were readmitted or moved from another level) are in no semester. The semesters therefore add up to fewer students than the chart above.",
          "We skip a term when our records of new students do not go back far enough to find everyone who would be in that semester."),
        caution = "A semester marked \"(spring start)\" holds the students who started here in a spring.",
        compare = cedar_plus_minus_note(),
        statistics = "retention#warning-signs")
    })
    # At a Glance: every student together, then (below) the students who did
    # not come back by whether they had shown a sign.
    output$return_latest <- renderUI({
      p <- payload(); req(p, any(!is.na(p$series$return_pct)))
      cedar_takeaway(retention_return_takeaway(p))
    })
    output$return_plot <- plotly::renderPlotly({
      p <- payload(); req(p, any(!is.na(p$series$return_pct)))
      plotly::layout(plot_rate_lines(prepare_return_plot_data(p), "Came back the next fall or spring"),
                     yaxis = list(range = c(0, 100)))
    })
    output$return_table <- reactable::renderReactable({
      p <- payload(); req(p, any(!is.na(p$series$return_pct)))
      rows <- as.data.frame(retention_return_table(p))
      rows$term <- vapply(rows$term, fmt_term, character(1))
      # Each gap's ± goes in the gap's own cell (there is none with no college chosen).
      chance <- rows$chance
      rows$beyond <- rows$chance <- NULL
      # With colleges chosen, UNM's rate beside theirs and the gap.
      reactable::reactable(rows, theme = cedar_tbl_theme, compact = TRUE, defaultPageSize = 20, columns = list(
        term = reactable::colDef(name = "Term"), n = cedar_count_coldef("Students"),
        k = cedar_count_coldef("Came back"), pct = .retention_rate_coldef("Came back, share"),
        n_left = cedar_count_coldef("Did not come back"),
        unm_pct = .retention_rate_coldef("UNM, every college"),
        gap = cedar_points_coldef("Gap from UNM, points", chance = chance))[
          c("term", "n", "k", "pct", "n_left", intersect(c("unm_pct", "gap"), names(rows)))])
    })
    output$method_glance <- renderUI({
      p <- payload(); req(p)
      cedar_method_notes(
        start = paste0("We start with the registration records: every student at the chosen level and home campus",
                       if (!is.null(p$meta$college)) " whose main major that term was in the colleges chosen",
                       " who was enrolled in each ", .retention_type(p), " term."),
        count = c(
          "For Coming Back, we check whether each student was enrolled in the next fall or spring, at any college of UNM. The line is the share who were.",
          if (!is.null(p$meta$college)) paste0("The dotted line is every student at the same level and home campus, from every college, ",
                                               "counted the same way. The card is the gap between the two lines in the latest term."),
          "For Warning Signs Among Those Who Left, we count how many of the students who were not had a warning sign, and how many of those who were had one too."),
        left_out = paste0("We leave out students who finished a degree. A term needs at least ", p$meta$min_n, " students to have a point on the chart."),
        caution = "Both charts run from 0 to 100%, so small changes look small. The sections below show the same numbers in more detail.",
        current = paste0("Registration records are complete through ", fmt_term(p$meta$edge), "."),
        compare = if (!is.null(p$meta$college)) cedar_plus_minus_note(),
        statistics = "retention#coming-back")
    })
    # The same counts read by the signs: those who left beside those who came back.
    # How many signs a student had to be counted: the switch redraws the two
    # lines on the same 0 to 100 scale.
    reach_from <- reactive({ req(input$sign_reach_from %in% names(RETENTION_SIGN_REACH)); input$sign_reach_from })
    output$sign_reach_latest <- renderUI({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      cedar_takeaway(retention_sign_reach_takeaway(p, reach_from()),
                     absent = paste0("No term has ", p$meta$min_n, " students who did not come back and ",
                                     p$meta$min_n, " who did."))
    })
    output$sign_reach_plot <- plotly::renderPlotly({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      plotly::layout(plot_rate_lines(prepare_sign_reach_plot_data(p, reach_from()),
                                     paste("Had", tolower(RETENTION_SIGN_REACH[[reach_from()]]))),
                     yaxis = list(range = c(0, 100)))
    })
    output$sign_reach_table <- reactable::renderReactable({
      p <- payload(); req(p, NROW(p$sign_counts) > 0L)
      rows <- as.data.frame(retention_sign_reach_table(p, reach_from()))
      rows$term <- vapply(rows$term, fmt_term, character(1))
      had <- paste("Had", tolower(RETENTION_SIGN_REACH[[reach_from()]]))
      sides <- unname(RETENTION_SIGN_REACH_LINES)
      reactable::reactable(rows, theme = cedar_tbl_theme, compact = TRUE, defaultPageSize = 20,
        columns = list(
          term = reactable::colDef(name = "Term"),
          left_n = cedar_count_coldef("Students"), left_k = cedar_count_coldef(had), left_pct = .retention_rate_coldef("Share"),
          back_n = cedar_count_coldef("Students"), back_k = cedar_count_coldef(had), back_pct = .retention_rate_coldef("Share"),
          gap = cedar_points_coldef("Gap, points", chance = rows$chance),
          chance = reactable::colDef(show = FALSE), beyond = reactable::colDef(show = FALSE)),
        columnGroups = list(reactable::colGroup(name = sides[[1]], columns = c("left_n", "left_k", "left_pct")),
                            reactable::colGroup(name = sides[[2]], columns = c("back_n", "back_k", "back_pct"))))
    })
    output$method_sign_reach <- renderUI({
      p <- payload(); req(p)
      cedar_method_notes(
        start = paste("We start with the students who were enrolled in a term and did not finish a degree, and split them",
                      "into those who were enrolled in the next fall or spring and those who were not."),
        count = c(
          paste0("For each student we check five things that were known by the end of the term: ",
                 .retention_and(unname(RETENTION_SIGN_WORDS)), "."),
          paste("One line is the share of the students who did not come back who had at least one of the five (or two or more,",
                "with the switch). The other is the same share among the students who came back."),
          "The card is the gap between the two lines in the latest term, in points, with both shares under it."),
        left_out = paste0("A term needs at least ", p$meta$min_n, " students on each side to have a point on its line."),
        caution = c(
          paste("Many students who come back have a sign too. The line for those who came back shows how common,",
                "so it is the gap, not the first line alone, that says how much more often the students who left had one."),
          "When we cannot tell whether a student had a sign, we count it as not present, so the true shares may be higher.",
          "A sign goes with leaving here; it does not show that the sign made anyone leave."),
        current = paste0("Only terms with grades are shown. Grades are in through ", fmt_term(p$meta$graded_edge), "."),
        compare = cedar_plus_minus_note(),
        statistics = "retention#warning-signs")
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
      cedar_method_notes(
        start = "We take the same students as the chart at the top of this section, and look at one sign at a time.",
        count = tagList(
          tags$p("What each sign means:"),
          tags$ul(
            tags$li(tags$strong("A late withdrawal. "), "The student withdrew from at least one course after the drop deadline."),
            tags$li(tags$strong("A DFW grade. "), "At least one course ended in a D, an F or another grade that does not count as passing. Late withdrawals are counted separately, above."),
            tags$li(tags$strong("Passed none of their courses. "), "The student completed no credits that term, because they failed or withdrew from everything."),
            tags$li(tags$strong(paste0("Fewer than ", FULL_TIME_TERM_CREDITS, " credits. ")),
                    "The courses the student was still in at the end of the term add up to less than a full-time load. Courses they withdrew from are not included."),
            tags$li(tags$strong(paste0("GPA under ", formatC(EXIT_GPA_FLOOR, format = "f", digits = 1), " coming in. ")),
                    "The student's grades here before that term average below that."))),
        compare = c("For each sign we show three lines: how often students with the sign came back, how often students without it came back, and, of the students who did not come back, the share who had it.",
                    cedar_plus_minus_note()),
        left_out = c(
          "A student is left out of a sign's lines when we cannot tell whether they had it. That happens when no grade was recorded, or, for GPA, in a student's first graded term or when they started here before our records begin.",
          paste0("A group needs at least ", p$meta$min_n, " students in a term to have a point on the chart.")),
        caution = "A student can have several signs at once, so the shares for the five signs add up to more than 100%.",
        current = paste0("The signs that depend on grades are shown through ", fmt_term(p$meta$graded_edge), "."),
        statistics = "retention#warning-signs")
    })

    # Each college, or with colleges chosen each of their departments.
    output$groups_title <- renderText({
      p <- payload(); req(p)
      if (is.null(p$meta$college)) "By College" else "By Department"
    })
    # How it is counted, in brief: students by their main major's unit, coming
    # back anywhere at UNM; not students in a unit's classes.
    output$groups_question <- renderText({
      p <- payload(); req(p)
      if (is.null(p$meta$college)) {
        return(paste("Students grouped by the college of their main major that term, coming back anywhere at UNM:",
                     "is the share who came back the next fall or spring moving the same way in every college?"))
      }
      paste0("Students grouped by the department of their main major that term, coming back anywhere at UNM: ",
             "is the share who came back the next fall or spring moving the same way in every department of ",
             if (length(p$meta$college) == 1L) "the college?" else "the colleges chosen?")
    })
    output$college_table <- reactable::renderReactable({
      p <- payload(); req(p, NROW(p$groups) > 0L)
      by_dept <- !is.null(p$meta$college)
      .retention_group_table(p$groups[p$groups$dimension == if (by_dept) "department" else "college", , drop = FALSE],
                             if (by_dept) dept_names else college_names)
    })
    # One college chosen: its other figures, on the College page.
    output$college_link <- renderUI({
      p <- payload()
      req(p, length(p$meta$college) == 1L)
      cedar_page_link_line(paste0("?", cedar_share_query("college", list(college = p$meta$college))),
                           "The college's other figures at a glance:", "Bird's Eye > College, set to this college")
    })
    output$method_groups <- renderUI({
      p <- payload(); req(p)
      unit <- if (is.null(p$meta$college)) "college" else "department"
      units <- paste0(unit, "s")
      cedar_method_notes(
        start = paste0("We start with the same students as the sections above: everyone at the chosen level and home campus",
                       if (!is.null(p$meta$college)) " whose main major that term was in the colleges chosen",
                       " who was enrolled that term, including transfer students."),
        count = c(paste0("We group them by the ", unit, " of their main major that term, and work out the share of each group ",
                         "who were enrolled the next fall or spring, at any college of UNM. The table starts with the lowest share."),
                  paste0("The classes a student takes play no part: each student is counted once, under the ", unit,
                         " of their own main major, whichever ", units, " teach their classes.")),
        left_out = paste0("A ", unit, " needs at least ", p$meta$min_n, " students in a term to have a rate. ",
                          if (p$meta$n_groups_past == 0L) paste0("Every ", unit, " that had one in the past has one in the latest term.")
                          else paste0(fmt_count(p$meta$n_groups_past), " ", if (p$meta$n_groups_past == 1L) unit else units, " that",
                                      " had a rate in the past did not have enough students in the latest term and ",
                                      if (p$meta$n_groups_past == 1L) "is" else "are", " not shown."),
                          if (!is.null(p$meta$college)) " A major no department is assigned to is in no row."),
        caution = paste0(if (is.null(p$meta$college)) "Colleges" else "Departments", " admit different students into their ",
                         "majors, so a lower rate does not mean a ", unit, " serves its students less well."),
        current = paste0("Registration records are complete through ", fmt_term(p$meta$edge), "."),
        statistics = "retention#by-college")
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
      cedar_method_notes(
        start = paste0("We start with the students on this page who took a course in the latest ", length(terms), " ",
                       .retention_type(p), " terms with grades (", .retention_and(vapply(terms, fmt_term, character(1))),
                       "). If a student took a course more than once in those terms, we use the first time."),
        count = "For each course we split the students into those who passed and those who got a D, an F or a withdrawal (DFW). For each half we work out the share who were enrolled the next fall or spring. A student who was awarded a degree that term counts as having come back.",
        compare = c(
          "The gap is the first share minus the second. We list a course only when the gap is larger than we would expect from chance alone (a chi-squared test at the 5% level).",
          paste0("We run that test on each course separately, and we tested ", fmt_count(crs$n_tested %||% 0L),
                 " of them. Chance alone would put about ", sprintf("%.0f", crs$n_by_chance %||% 0), " on the list."),
          "To choose which courses to show, we multiply the gap by the number of students with a DFW. That estimates how many more of them would have come back if they had come back as often as the students who passed. We list the 25 courses with the highest number, and sort the table by the gap."),
        left_out = "A course needs at least 100 of these students, and at least 20 with a DFW. Courses taught on two campuses are counted separately for each.",
        caution = "Students who fail one course are often struggling in others too, so the gap is partly about who those students are. It does not show that the course caused them to leave. Course Dynamics > Downstream > Coming Back looks at one course in detail.",
        statistics = "retention#courses-and-leaving")
    })
  })
}
