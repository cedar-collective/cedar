# Shiny Module: Course Dynamics > Downstream > Against Non-Takers ("Takers vs
# Non-Takers", then "Against Students Who Didn't Take It", before 2026-11-17)
#
# A course's takers against its non-takers, read against the college's other
# courses. The module owns the controls and the rendering; every number comes
# from build_course_cohort_context() (R/features/course-cohort-context.R),
# whose defaults open the page on the course's own classification, college,
# level and recent terms.
#
# Exported functions:
#   courseCohortUI(id)
#   courseCohortServer(id, student_terms, attempts, programs, dims, edges,
#                      course, campus, applicants, view)
#   course_cohort_defaults_job(), course_cohort_job(),
#   course_similar_groups_job()   the view's shared results, each its key and
#                      its build, for the server and for the build ahead at
#                      start (downstream_preload_jobs())
#
# It runs when its subtab (or At a Glance) is open and the course has
# changed, on the page's defaults; Update Results reruns it on the settings.
# It returns its two results for At a Glance, and the same comparison within
# each classification group (At a Glance > By Classification), which is built
# when that table asks for it.
#
# With the applicants table, the same run also reads the course against
# similar non-takers (build_course_similar_students()): the like-with-like
# gap, its change over time, every course the population takes, and the
# course's instructors.

courseCohortUI <- function(id) {
  ns <- NS(id)
  # Opened by the server while it compares (cedar_with_loading()).
  cedar_loading_overlay(ns("load"), run_button = ns("run"), open_on_show = TRUE, emoji = "\U0001f332", loading_label = "Comparing takers with non-takers…",
                        uiOutput(ns("body")))
}

# ── Shared results ───────────────────────────────────────────────────────────
#
# The view's results are the same for every session, so each is built once and
# shared (cedar_shared_result()). A job is one result's key and its build. The
# server and the build ahead at start make their jobs here, so a result built
# ahead is the one the page asks for (R/modules/graduation.R is the pattern).
#
# tables   named list: student_terms, attempts, programs, dims, edges and
#          applicants (programs and applicants may be NULL), as
#          courseCohortServer() takes them.

# What the controls open on, named once for the control and for the job.
COURSE_COHORT_MIN_N <- 10L
COURSE_COHORT_COMPARISON <- "all"

# What the view opens on for a course and the page's campuses.
course_cohort_defaults_job <- function(tables, crs, campus = NULL) {
  list(key = list("course_cohort_defaults", crs, campus),
       build = function() course_cohort_context_defaults(crs, tables$student_terms, tables$attempts,
                                                         tables$edges, list(campus = campus)))
}

# The settings the view runs on before anyone has changed one: the defaults,
# compared with the course's own college.
course_cohort_opening_settings <- function(defaults) {
  list(classification = defaults$classification, benchmark = "college", college = defaults$college,
       campus = defaults$campus, terms = defaults$terms, level = defaults$level)
}

# Settings name a comparison when they hold a classification and, unless the
# Gen Ed courses are the benchmark, a college.
course_cohort_settings_complete <- function(settings) {
  shiny::isTruthy(settings$classification) &&
    (identical(settings$benchmark, "gen_ed") || length(settings$college) > 0L)
}

# The comparison for a course under one set of settings: the takers against
# the non-takers and, with the applicants table, against similar non-takers.
# A part caught on its own (the balance table, the similar students) leaves
# the rest standing; `keep` then declines to store the result, so the next
# reader builds it whole.
course_cohort_job <- function(tables, crs, settings, min_n = COURSE_COHORT_MIN_N,
                              comparison = COURSE_COHORT_COMPARISON) {
  college_names <- college_code_names(tables$dims)
  college <- settings$college
  opt <- list(
    course = crs,
    classification = settings$classification,
    campus = if (length(settings$campus) > 0) settings$campus else NULL,
    term = if (length(settings$terms) > 0) as.integer(settings$terms) else NULL,
    benchmark = settings$benchmark,
    college = college,
    level = if (length(settings$level) > 0) settings$level else NULL,
    min_n = as.integer(min_n),
    data_edges = tables$edges,
    college_label = if (length(college) && college %in% names(college_names)) unname(college_names[[college]]) else college
  )
  whole <- TRUE
  list(
    key = list("course_cohort", opt[setdiff(names(opt), "data_edges")], comparison),
    build = function() {
      payload <- build_course_cohort_context(tables$student_terms, tables$attempts, opt)
      if (!is.null(payload) && !is.null(tables$programs)) {
        # The programs table may lack the demographic columns the balance
        # needs; the groups stand without it, and the page says the table is
        # missing rather than failing the comparison.
        payload <- tryCatch(
          course_cohort_context_balance(payload, tables$student_terms, tables$attempts, tables$programs),
          error = function(e) {
            cedar_notify_caught("Balance table unavailable", e, type = "warning", duration = 8)
            whole <<- FALSE
            payload
          }
        )
      }
      matched <- if (!is.null(payload) && !is.null(tables$applicants)) tryCatch(
        build_course_similar_students(
          tables$student_terms, tables$attempts, tables$applicants,
          list(course = crs, classification = opt$classification, campus = opt$campus, term = opt$term,
               comparison = comparison, match_credits = TRUE, data_edges = tables$edges),
          tables$programs),
        error = function(e) {
          cedar_notify_caught("Similar-students comparison", e)
          whole <<- FALSE
          NULL
        }
      )
      if (!is.null(payload)) list(result = payload, similar = matched)
    },
    keep = function(value) whole
  )
}

# The similar-students comparison within each classification group (At a
# Glance > By Classification), on the home campuses, terms and comparison of
# one Against Non-Takers run: the group that holds the run's classification
# then shows the run's own figures. The groups are every classification the
# view offers, in the page's groups (classification_groups()). `scope` is the
# run's `campus`, `term` and `comparison` (its meta's, or the settings the
# view opens on: the same key either way).
course_similar_groups_job <- function(tables, crs, defaults, scope = list()) {
  groups <- classification_groups(defaults$choices$classifications$student_classification)$members
  opt <- list(
    course = crs,
    campus = if (length(scope$campus) > 0) as.character(scope$campus) else NULL,
    term = if (length(scope$term) > 0) as.integer(scope$term) else NULL,
    comparison = scope$comparison %||% COURSE_COHORT_COMPARISON,
    match_credits = TRUE
  )
  list(
    key = list("course_similar_groups", opt, groups),
    build = function() course_similar_students_by_group(
      tables$student_terms, tables$attempts, tables$applicants, groups,
      c(opt, list(data_edges = tables$edges)), tables$programs)
  )
}

#' @param course Reactive: the analysed course's id (NULL before Analyze Course).
#' @param campus Reactive: the page's campus selection, offered as the home
#'   campuses where it names one.
#' @param applicants `cedar_applicants`, or NULL: without it the page has no
#'   similar-students sections and says so.
#' @param instructor_access The session's shared instructor-gate flag
#'   (`reactiveVal`); the by-instructor table renders only when it is TRUE.
#' @param instructor_password The gate's password ("" when none is configured).
#' @param view Reactive: the open Downstream subtab's value (NULL when
#'   Downstream is not open); the comparison runs on "non_takers" and "glance".
#' @param page_overlay The id of the page's loading overlay, or NULL. At a
#'   Glance runs this view while its subtab, and the overlay on it, is hidden:
#'   the wait is then shown on the page's overlay (ISSUES I82).
courseCohortServer <- function(id, student_terms, attempts, programs, dims, edges,
                               course, campus, applicants = NULL,
                               instructor_access = reactiveVal(FALSE), instructor_password = "",
                               view = reactive("non_takers"), page_overlay = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    result <- reactiveVal(NULL)
    similar <- reactiveVal(NULL)
    college_names <- college_code_names(dims)
    tables <- list(student_terms = student_terms, attempts = attempts, programs = programs, dims = dims,
                   edges = edges, applicants = applicants)
    instructorGateServer("instructor_gate", instructor_access, instructor_password,
                         what = "Results by instructor")

    # The analysed course as a value. course() is invalidated whenever the
    # page's course data gains a tab (server.R's cr_load_tab), with the course
    # unchanged; a reset on that threw away a finished run, and At a Glance
    # waited on Against Non-Takers for good. A reactiveVal ignores an
    # unchanged value, so everything below follows this, and it is set first.
    analysed <- reactiveVal(NULL)
    observe(analysed(course()), priority = 2)

    # Shared by every session (cedar_shared_result()): what the view opens on
    # for a course and the page's campuses is the same for everyone.
    defaults <- reactive({
      crs <- analysed()
      req(crs, nzchar(crs))
      job <- course_cohort_defaults_job(tables, crs, campus())
      cedar_shared_result(job$key, job$build)
    })

    last_run <- reactiveVal(NULL)
    # A new course is a new question: the old answer leaves with it, before
    # the run below asks the new one.
    observeEvent(analysed(), { result(NULL); similar(NULL); last_run(NULL) }, ignoreNULL = FALSE, priority = 1)

    output$body <- renderUI({
      crs <- analysed()
      if (is.null(crs) || !nzchar(crs)) {
        return(empty_state("Select a course and click Analyze Course first, then open this tab."))
      }
      d <- tryCatch(defaults(), error = function(e) {
        cedar_notify_caught("Comparison with non-takers", e)
        NULL
      })
      if (is.null(d)) return(empty_state(paste0("No graded attempt of ", crs, " to read.")))

      college_choices <- stats::setNames(names(college_names), paste0(college_names, " (", names(college_names), ")"))
      if (!is.na(d$college) && !d$college %in% names(college_names)) {
        college_choices <- c(college_choices, stats::setNames(d$college, d$college))
      }
      # Lower, upper, grad, then any level the table holds beside them.
      taught <- unique(attempts$level[!is.na(attempts$level)])
      taught <- c(intersect(CEDAR_COURSE_LEVELS, taught), sort(setdiff(taught, CEDAR_COURSE_LEVELS)))
      level_choices <- stats::setNames(taught, tools::toTitleCase(taught))

      tagList(
        subtab_header(
          "Against Non-Takers",
          paste0("How do students similar to those in ", crs, ", but not taking it that semester, do?"),
          method = tagList(
            cedar_definition_note("course-cohort-effect"),
            tags$p("The view opens on this course's takers whose home campus is among the page's campuses (every home campus when none is): every term of the term type most of them took it in, the classification most of them held, and the course's own college and level. Change any of them under Settings and click Update Results."),
            tags$p("A Fall cohort and a Spring one are different students, so read one term type at a time. Students are counted by home campus, and a student who took the course on any campus is a taker.")
          )
        ),
        # The settings in three groups, by the sections each one changes
        # (course_cohort_job(): the first group feeds both comparisons, the
        # second the similar students, the third the unmatched benchmark).
        info_panel(
          "Settings",
          description = paste0("Which students are compared, and what ", crs, " is set beside. The page opens on the classification and the term type most of ", crs, "'s students share."),
          tags$p(paste0("This page starts from one pool of students: those of the classification, home campus and terms chosen here. It divides the pool into the students who took ", crs, " that term and those who did not, and every section below compares how the two did afterwards.")),
          tags$p("The settings are in three groups, by what they change. Change any of them, then click Update Results."),
          section_block(
            "Which students",
            "Changes every section below.",
            fluidRow(
              column(4, selectizeInput(ns("classification"), "Classification",
                                       choices = d$choices$classifications$student_classification,
                                       selected = d$classification, multiple = TRUE)),
              column(3, selectizeInput(ns("campus"), "Home campus", choices = d$choices$campuses,
                                       selected = d$campus, multiple = TRUE,
                                       options = list(placeholder = "Every home campus"))),
              column(5, cedar_terms_input(ns("terms"), d$choices$terms, selected = d$term_type))
            ),
            level = "h6"
          ),
          section_block(
            "Which non-takers count as similar",
            paste0("Changes Against Similar Students, Over Time, ", crs, " by Instructor and Against Other Courses."),
            fluidRow(
              column(5, selectInput(ns("comparison"), "Similar students are drawn from",
                                    choices = stats::setNames(names(course_similar_comparisons()),
                                                              c("Every student who did not take it",
                                                                "Only those in a Gen Ed course that term")),
                                    selected = COURSE_COHORT_COMPARISON)),
              column(7, tags$p(class = "text-note", paste0("A similar student is one who did not take ", crs, " that term and was like a student who did before the term began. Against Similar Students says what they are alike on.")))
            ),
            level = "h6"
          ),
          section_block(
            "Which other courses it is set beside",
            "Changes Before Matching only, the comparison with no matching further down the page.",
            fluidRow(
              column(5, radioButtons(ns("benchmark"), "Courses to compare with",
                                     choices = c("A college's courses" = "college",
                                                 "The Gen Ed courses these students take most" = "gen_ed"),
                                     selected = "college")),
              column(3, numericInput(ns("min_n"), "Min students per group", value = COURSE_COHORT_MIN_N, min = 1, max = 1000)),
              column(4, tags$p(class = "text-note", paste0("Passing almost any course goes with coming back, so Before Matching reads ", crs, "'s lead beside the same lead for each of these courses. A group under the minimum keeps its count and shows no rate.")))
            ),
            conditionalPanel(
              condition = "input.benchmark == 'college'", ns = ns,
              fluidRow(
                column(5, selectizeInput(ns("college"), "College", choices = college_choices,
                                         selected = d$college)),
                column(7, checkboxGroupInput(ns("level"), "Course levels", choices = level_choices,
                                             selected = d$level, inline = TRUE))
              )
            ),
            level = "h6"
          ),
          tags$div(class = "mt-3 mb-2", actionButton(ns("run"), "Update Results", icon = icon("rotate"), class = "btn-primary"))
        ),
        uiOutput(ns("results"))
      )
    })

    # Run when this view is wanted and its question has changed: another
    # course, or Update Results after a setting. Before the settings are
    # shown (At a Glance reads this view first) the run reads the defaults
    # they open on.
    observe({
      crs <- analysed()
      req(crs, nzchar(crs), isTRUE(view() %in% c("glance", "non_takers")))
      key <- list(crs, cedar_click_count(input$run))
      if (identical(key, isolate(last_run()))) return()
      last_run(key)
      isolate(run_comparison(crs))
    })

    run_comparison <- function(crs) {
      shown <- !is.null(input$run)
      d <- tryCatch(defaults(), error = function(e) {
        cedar_notify_caught("Comparison with non-takers", e)
        NULL
      })
      if (is.null(d)) return()
      # Terms names term types and terms (cedar_terms_input()): the job reads
      # the term codes they name, so "Every Fall term" is the run the page
      # opened on and the one built ahead.
      settings <- if (shown) {
        list(classification = input$classification, benchmark = input$benchmark, college = input$college,
             campus = input$campus, terms = resolve_term_selection(input$terms, d$choices$terms),
             level = input$level)
      } else course_cohort_opening_settings(d)
      req(course_cohort_settings_complete(settings))
      result(NULL)
      similar(NULL)
      # Shared by every session (cedar_shared_result()): the tables are fixed
      # for the life of the process, so one course's answer to one set of
      # settings is built once, behind the overlay, by the first session to
      # ask (or ahead, at start, for the courses opened most), and read by
      # every later one with no wait. A run that lost a part to an error is
      # shown to this session and not kept.
      job <- course_cohort_job(tables, crs, settings, min_n = input$min_n %||% COURSE_COHORT_MIN_N,
                               comparison = input$comparison %||% COURSE_COHORT_COMPARISON)
      overlay <- if (identical(view(), "glance") && !is.null(page_overlay)) page_overlay else ns("load")
      built <- cedar_shared_result(
        job$key,
        function() cedar_with_loading(session, overlay, label = "Comparing takers with non-takers…",
                                      report_type = "course_cohort", {
          tryCatch(job$build(), error = function(e) {
            cedar_notify_caught("Comparison with non-takers", e)
            NULL
          })
        }),
        keep = job$keep
      )
      similar(built$similar)
      result(built$result)
    }

    # The results in Downstream's order: the answer (against similar
    # students), its change over time, by instructor, against other courses,
    # then How Far to Trust It. Without the applicants table the answer is
    # the unmatched comparison with the college's courses.
    output$results <- renderUI({
      p <- result()
      if (is.null(p)) return(NULL)
      meta <- p$meta
      lo <- p$left_out
      n <- fmt_count
      tagList(
        uiOutput(ns("similar_ui")),
        dashboard_subsection(
          if (identical(meta$benchmark, "gen_ed")) "Before Matching: Against the Gen Ed Courses They Take Most"
          else "Before Matching: Against the College's Courses",
          paste0("Whether passing ", meta$course, " goes with a bigger lead over every student who never took it than passing the other ", meta$benchmark_label, " does, with no matching."),
          method = tags$p("A course's gap is its passers' rate minus the rate of the students who never took it, in percentage points; it describes who takes and passes the course before it describes the course. The same gap for each of the other ", meta$benchmark_label,
                          if (identical(meta$benchmark, "gen_ed")) paste0(" (up to 25, each taken by at least ", meta$min_n, " of them in the selected terms)")
                          else " that the population took",
                          ", summarised as the median and quartiles across courses, with the share of courses whose gap is below ",
                          meta$course, "'s. A median over courses counts a small course as much as a large one."),
          reactable::reactableOutput(ns("benchmark_table")),
          info_panel(
            "Every course in the benchmark",
            description = paste0("The same comparison for each of the other ", meta$benchmark_label, "."),
            tags$p(class = "text-note", "One row per benchmark course, term and home campus. Sort by a gap column to see which courses' passers return most, or fail least, relative to the students who never took them."),
            reactable::reactableOutput(ns("courses_table")),
            tone = "data"
          ),
          info_panel(
            "The population",
            description = "How often every student in the population came back, and passed their courses, the next semester.",
            tags$p(class = "text-note", "Every enrolled student of the selected classification in each selected term and home campus, with that group's own return rate and share of next-semester attempts not passed (DFW): the baseline for both comparisons."),
            reactable::reactableOutput(ns("population_table")),
            tone = "data"
          )
        ),
        downstream_trust_section(
          paste0("Who was compared with whom, and whether the students who took ", meta$course, " already differed from those who never did."),
          who_counted = tagList(
            tags$p(class = "text-note", tags$strong("Data window: "), cedar_longitudinal_edge_note(edges, grade_dependent = FALSE)),
            tags$ul(class = "mb-0",
              tags$li("The population is every enrolled student-term of the selected classification(s) in the selected terms, by home campus: ",
                      n(meta$n_population_student_terms), " student-terms."),
              tags$li("Passed and never took it are read off every graded attempt (", meta$course,
                      " taken on any campus counts); return is enrollment the next regular term, and summer is not a step."),
              tags$li("The next-term DFW share is DFW over the group's classified attempts in that next term; it is blank where the next term is not yet graded."),
              tags$li("In the population and in no group: ", n(sum(lo$n_early_drops)), " early drops and ",
                      n(sum(lo$n_unclassified)), " registrations with no posted grade."),
              tags$li("A group under ", meta$min_n, " students keeps its count and shows no rate. A benchmark course needs ",
                      meta$min_n, " in both its passed and its never-took groups, and this course is never its own benchmark; ",
                      n(meta$n_benchmark_candidates), " of the ", meta$benchmark_label, " were candidates.")
            )
          ),
          if (!is.null(p$balance)) cedar_alike_block(
            p$balance, c("Took it", "Never took it"),
            paste0("The students who took ", meta$course, " against those who never did, measured at each student's first selected term."),
            method = tags$p("The last row, dimmed, is ACT scores in the comparison with similar students above: the takers with a score on file against the similar students. ACT is held out of the matching because only some students have a score on file."),
            held_out = if (!is.null(similar())) course_similar_students_act_row(similar()),
            title = "How Alike Takers and Never-Takers Were"),
          method = tags$p("The matching removes the differences it names and nothing else: placement, advising, major and motivation are not in it. The unmatched comparison removes none.")
        )
      )
    })

    # ── Against similar non-takers ──────────────────────────────────────────
    output$similar_ui <- renderUI({
      s <- similar()
      if (is.null(s)) return(NULL)
      m <- s$meta
      txt <- course_similar_students_text(s)
      fnd <- course_similar_students_findings(s)
      tagList(
        dashboard_subsection(
          "Against Similar Students",
          paste0("Did students who took ", m$course, " do better than students like them who did not",
                 if (identical(m$comparison, "gen_ed")) " and took a Gen Ed course instead" else "", "?"),
          method = tagList(
            tags$p("Each student who took ", m$course, " is set beside students of the same ", course_similar_cells_text(m$cells), " who did not take it, pooled over the selected terms. ",
                   "The similar students' figure is what the takers would have shown at their similar students' rates, each group of similar students weighted by its takers. A group smaller than ", m$min_cell_n,
                   " supplies no figure, and its takers are left out. Credits already earned here are counted from the student's own terms: none, 1 to 14, or 15 or more."),
            if (length(txt$comparison)) tags$p(txt$comparison),
            tags$ul(
              tags$li(tags$strong("Came back the next semester: "), "enrolled in the next fall or spring semester (summer does not count). A student who graduated and left counts as not enrolled."),
              tags$li(tags$strong("Enrolled 2 or 3 semesters later: "), "enrolled in that fall or spring semester, whether or not in the ones between; read only for takers whose that semester has settled. A student who graduated and left counts as not enrolled."),
              tags$li(tags$strong("DFW rate in their other courses that semester: "), "of every attempt the takers made in their other courses the same semester, the share that was DFW: a grade below C, a late withdrawal, or another grade that does not pass. An early drop is not an attempt. The similar students' rate is over their attempts that semester."),
              tags$li(tags$strong("GPA the next semester: "), "the semester GPA of those who came back.")
            ),
            tags$p("Each card's ± is chance alone: two standard errors of the gap at the similar students' rates. A card says better or worse only when the gap is beyond it."),
            tags$p("The matching uses only what the records hold for nearly every student, so placement, advising, major and motivation are not in it. ACT scores are held out of it: only some students have one on file, a shrinking share since the ACT became optional. How Far to Trust It compares the takers who have one with the similar students.")
          ),
          if (nrow(fnd) == 0L) lapply(txt$findings, lead_text) else tagList(
            div(class = "finding-card-row", lapply(seq_len(nrow(fnd)), function(i) similar_finding_card(fnd[i, ], m$course))),
            tags$p(class = "text-note", "This shows who takes the course and how they fare, not what the course causes: students are matched on ",
                   course_similar_cells_text(m$cells), " only."),
            local({
              act <- course_similar_students_alike(s)
              if (!is.na(act$title)) info_panel(act$title, tone = "warning",
                tags$p(act$sentence, " ACT is held out of the matching: only some students have a score on file."))
            })
          ),
          if (!is.null(s$focal)) reactable::reactableOutput(ns("similar_focal_table"))
        ),
        if (nrow(s$by_term) > 0L) dashboard_subsection(
          "Over Time",
          paste0("Has each gap grown or shrunk from one ", m$trend_term_type, " to the next?"),
          method = tagList(
            tags$p("Each term is its own comparison: that term's takers against similar students in the same term, matched as above, with the same three measures. A term is drawn when ",
                   m$min_term_n, " or more of its takers can be compared. Chance alone is two standard errors of the term's gap at its similar students' rates."),
            tags$p("The line is fitted to ", m$trend_term_type, " terms only, the term type with the most takers, and needs three of them. It is called rising or falling only when its slope a year is beyond two standard errors, taking the larger of chance and the terms' own ups and downs.")
          ),
          plotly::plotlyOutput(ns("similar_trend_plot"), height = "680px"),
          info_panel(
            "How to read this chart",
            description = "Dots, bars and the dashed line.",
            tags$p("Each dot is one term's gap: the takers' figure minus the similar students'. Above zero, the takers came back more often, had a higher DFW rate in their other courses, or earned a higher GPA; for the DFW rate, below zero is better."),
            tags$p("The bar through a dot is the range chance alone gives that term: where it crosses zero, the term's gap is within chance. The dashed line is the fitted trend, and each panel's title ends in its verdict.")
          ),
          cedar_data_panel(reactable::reactableOutput(ns("similar_term_table")), description = "Each term's gaps.")
        ),
        if (nrow(s$instructors) > 0L) dashboard_subsection(
          paste0(m$course, " by Instructor"),
          paste0("The comparison for each instructor's students."),
          method = tagList(
            tags$p("The course's takers by the instructor of their attempt, each against the course's similar students; instructors with ",
                   m$min_n, " or more students who can be compared."),
            if (length(txt$instructors)) tags$p(txt$instructors)),
          tags$p(class = "text-note", "Not a measure of teaching and not a basis for evaluating anyone: a section tied to a program, a learning community or a time of day shows who enrolled in it."),
          if (isTRUE(instructor_access())) reactable::reactableOutput(ns("similar_instructors_table"))
          else instructorGateUI(ns("instructor_gate"))
        ),
        dashboard_subsection(
          "Against Other Courses",
          paste0("How does ", m$course, "'s return gap compare with every other course these students take?"),
          method = tags$p("Every course these students take in the selected terms with ", m$min_n, " or more takers who can be compared, each read against its own similar students exactly as ", m$course,
                          " is above: its gap in coming back the next semester. The typical course is the median of those gaps, and the middle half runs from the 25th to the 75th percentile. ",
                          paste0("The table's return trend is each course's gap ", m$trend_term_type, " to ", m$trend_term_type, ", judged as in Over Time.")),
          if (length(txt$benchmark)) plotly::plotlyOutput(ns("similar_benchmark_plot"), height = "220px"),
          if (length(txt$benchmark)) info_panel(
            "How to read this chart",
            description = "The dots, the band and the lines.",
            tags$p("Each dot is a course at its return gap; ", m$course, " is the large, labelled dot. The shaded band holds the middle half of the courses, the solid line marks the typical course, and the dotted line marks zero. Dots are spread up and down only so that they do not sit on one another.")
          ),
          cedar_data_panel(reactable::reactableOutput(ns("similar_courses_table")),
                           description = "Every course these students take, largest return gap first, with its trend.")
        )
      )
    })

    # One outcome's card: the gap, the two values as bars, the verdict.
    similar_finding_card <- function(row, course) {
      verdict <- switch(row$verdict,
                        better = list(class = "stat-compare stat-compare--better", text = "Better than similar students"),
                        worse = list(class = "stat-compare stat-compare--worse", text = "Worse than similar students"),
                        same = list(class = "stat-compare", text = "About the same as similar students"),
                        unclear = list(class = "stat-compare", text = "Too few similar students to judge"))
      fmt <- if (row$unit == "pct") function(v) sprintf("%.1f%%", v) else function(v) sprintf("%.2f", v)
      scale <- if (row$unit == "pct") 100 else 4
      cedar_finding_card(
        row$title,
        scope = row$counted,
        headline = row$gap_label, caption = "against similar students",
        tags$p(class = verdict$class, verdict$text,
               span(class = "text-note", paste0(" (chance alone: \u00b1", if (row$unit == "pct") sprintf("%.1f", row$chance) else sprintf("%.2f", row$chance), ")"))),
        cedar_compare_bars(tibble::tibble(
          label = c(paste0("Took ", course), "Similar students"),
          share = c(row$taker, row$similar) / scale,
          text = c(fmt(row$taker), fmt(row$similar)),
          reference = c(FALSE, TRUE)))
      )
    }

    # The later returns (enrolled 2 and 3 semesters on) are columns of the
    # course's own table only; the term, instructor and course tables keep
    # the next semester's.
    later_return_cols <- function(k) paste0("return_", k, c("_pct", "_expected_pct", "_gap"))
    similar_columns <- function(first, later = FALSE) {
      c(first, list(
        n_covered = cedar_count_coldef("Takers"),
        return_pct = cedar_percent_coldef("Actual"),
        return_expected_pct = cedar_percent_coldef("Expected"),
        return_gap = cedar_points_coldef("Gap"),
        return_chance = reactable::colDef(name = "Chance, ±", align = "right", na = "—",
                                          format = reactable::colFormat(digits = 1))),
        if (later) unlist(lapply(SIMILAR_LATER_RETURNS, function(k) stats::setNames(
          list(cedar_percent_coldef("Actual"), cedar_percent_coldef("Expected"), cedar_points_coldef("Gap")),
          later_return_cols(k))), recursive = FALSE),
        list(
        other_dfw_pct = cedar_percent_coldef("Actual"),
        other_dfw_expected_pct = cedar_percent_coldef("Expected"),
        other_dfw_gap = cedar_points_coldef("Gap"),
        next_gpa = reactable::colDef(name = "Actual", align = "right", na = "—",
                                     format = reactable::colFormat(digits = 2)),
        next_gpa_expected = reactable::colDef(name = "Expected", align = "right", na = "—",
                                              format = reactable::colFormat(digits = 2)),
        next_gpa_gap = reactable::colDef(name = "Gap", align = "right", na = "—",
                                         format = reactable::colFormat(digits = 2))
      ))
    }
    similar_groups <- function(later = FALSE) c(list(
      reactable::colGroup(name = "Returned next term", columns = c("return_pct", "return_expected_pct", "return_gap", "return_chance"))),
      if (later) lapply(SIMILAR_LATER_RETURNS, function(k) {
        reactable::colGroup(name = paste("Enrolled", k, "semesters later"), columns = later_return_cols(k))
      }),
      list(
      reactable::colGroup(name = "DFW rate in their other courses that semester (lower is better)",
                          columns = c("other_dfw_pct", "other_dfw_expected_pct", "other_dfw_gap")),
      reactable::colGroup(name = "Next-term GPA, returners", columns = c("next_gpa", "next_gpa_expected", "next_gpa_gap"))
    ))
    similar_display <- function(rows, first_cols, extra_cols = character(), later = FALSE) {
      shown <- rows %>% transmute(
        across(all_of(first_cols)), n_covered, across(all_of(extra_cols)),
        return_pct = return_pct / 100, return_expected_pct = return_expected_pct / 100, return_gap,
        return_chance = 2 * return_gap_se)
      if (later) for (k in SIMILAR_LATER_RETURNS) {
        cols <- later_return_cols(k)
        shown[[cols[[1]]]] <- rows[[cols[[1]]]] / 100
        shown[[cols[[2]]]] <- rows[[cols[[2]]]] / 100
        shown[[cols[[3]]]] <- rows[[cols[[3]]]]
      }
      dplyr::bind_cols(shown, rows %>% transmute(
        other_dfw_pct = other_dfw_pct / 100, other_dfw_expected_pct = other_dfw_expected_pct / 100, other_dfw_gap,
        next_gpa, next_gpa_expected, next_gpa_gap))
    }
    similar_table <- function(rows, first_cols, first_defs, extra_defs = list(), later = FALSE, ...) {
      reactable::reactable(
        similar_display(rows, first_cols, names(extra_defs), later), theme = cedar_tbl_theme, compact = TRUE,
        striped = TRUE, columns = c(similar_columns(first_defs, later), extra_defs),
        columnGroups = similar_groups(later), ...)
    }
    # A course's return gap across terms: the line, its slope a year, the verdict.
    trend_def <- function(rows) {
      verdict <- c(rising = "rising", falling = "falling", steady = "steady", too_few_terms = "too few terms")
      list(return_trend_slope = reactable::colDef(
        name = "Return trend", minWidth = 150, align = "left", na = "—",
        cell = function(value, index) {
          dir <- rows$return_trend[index]
          if (is.na(dir)) return("—")
          label <- if (dir == "too_few_terms") verdict[[dir]]
                   else paste0(sprintf("%+.1f", value), " a year, ", verdict[[dir]])
          htmltools::tagList(make_sparkline(rows$return_gap_series[[index]]), " ", label)
        }))
    }
    course_def <- list(course = reactable::colDef(name = "Course", minWidth = 110))

    output$similar_focal_table <- reactable::renderReactable({
      s <- similar(); req(s, !is.null(s$focal))
      similar_table(s$focal, "course", course_def, later = TRUE, pagination = FALSE)
    })
    output$similar_term_table <- reactable::renderReactable({
      s <- similar(); req(s, nrow(s$by_term) > 0L)
      similar_table(s$by_term, "term",
                    list(term = reactable::colDef(name = "Term", cell = function(v) fmt_term(v), minWidth = 100)),
                    pagination = FALSE, defaultSorted = list(term = "desc"))
    })
    output$similar_benchmark_plot <- plotly::renderPlotly({
      s <- similar(); req(s)
      plot_course_similar_students_benchmark(s)
    })
    output$similar_trend_plot <- plotly::renderPlotly({
      s <- similar(); req(s)
      plot_course_similar_students_trend(s)
    })
    output$similar_courses_table <- reactable::renderReactable({
      s <- similar(); req(s)
      similar_table(s$courses, "course", course_def, extra_defs = trend_def(s$courses), highlight = TRUE, searchable = TRUE,
                    defaultPageSize = 15, showPageSizeOptions = TRUE, pageSizeOptions = c(15, 30, 100),
                    rowClass = reactable::JS(sprintf(
                      "function(rowInfo) { return rowInfo && rowInfo.values.course === %s ? 'fw-semibold' : null }",
                      jsonlite::toJSON(s$meta$course, auto_unbox = TRUE))))
    })
    output$similar_instructors_table <- reactable::renderReactable({
      s <- similar(); req(s, nrow(s$instructors) > 0L, isTRUE(instructor_access()))
      similar_table(s$instructors, "instructor_name",
                    list(instructor_name = reactable::colDef(name = "Instructor", minWidth = 160)),
                    pagination = FALSE)
    })

    term_coldef <- reactable::colDef(name = "Term", cell = function(v) fmt_term(v), minWidth = 100)
    campus_coldef <- reactable::colDef(name = "Home campus", maxWidth = 110)
    pct <- function(x) x / 100

    output$population_table <- reactable::renderReactable({
      p <- result(); req(p)
      display <- p$population %>%
        transmute(term, student_campus, population, return_pct = pct(return_pct),
                  next_attempts, next_dfw_pct = pct(next_dfw_pct))
      reactable::reactable(
        display, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, pagination = FALSE,
        defaultSorted = list(term = "desc"),
        columns = list(
          term = term_coldef, student_campus = campus_coldef,
          population = cedar_count_coldef("Students"),
          return_pct = cedar_percent_coldef("Returned"),
          next_attempts = cedar_count_coldef("Next-term attempts"),
          next_dfw_pct = cedar_percent_coldef("Next-term DFW")
        )
      )
    })

    output$benchmark_table <- reactable::renderReactable({
      p <- result(); req(p)
      if (nrow(p$benchmark) == 0L) {
        return(reactable::reactable(
          tibble::tibble(Message = paste0("None of the ", p$meta$benchmark_label, " has both groups at ", p$meta$min_n, " students.")),
          theme = cedar_tbl_theme, pagination = FALSE, columns = list(Message = reactable::colDef(minWidth = 260))
        ))
      }
      display <- p$benchmark %>%
        left_join(p$focal %>% select(term, student_campus, focal_lift_return = lift_return, focal_lift_next_dfw = lift_next_dfw),
                  by = c("term", "student_campus")) %>%
        transmute(term, student_campus, n_courses,
                  passed_return_median = pct(passed_return_median), passed_return_q1 = pct(passed_return_q1), passed_return_q3 = pct(passed_return_q3),
                  lift_return_median, lift_return_q1, lift_return_q3, focal_lift_return, share_below_return,
                  lift_next_dfw_median, focal_lift_next_dfw, share_below_next_dfw)
      reactable::reactable(
        display, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, pagination = FALSE,
        defaultSorted = list(term = "desc"),
        columns = list(
          term = term_coldef, student_campus = campus_coldef,
          n_courses = cedar_count_coldef("Courses"),
          passed_return_median = cedar_percent_coldef("Median"),
          passed_return_q1 = cedar_percent_coldef("Q1"),
          passed_return_q3 = cedar_percent_coldef("Q3"),
          lift_return_median = cedar_points_coldef("Median"),
          lift_return_q1 = cedar_points_coldef("Q1"),
          lift_return_q3 = cedar_points_coldef("Q3"),
          focal_lift_return = cedar_points_coldef(p$meta$course),
          share_below_return = cedar_percent_coldef("Courses below it"),
          lift_next_dfw_median = cedar_points_coldef("Median"),
          focal_lift_next_dfw = cedar_points_coldef(p$meta$course),
          share_below_next_dfw = cedar_percent_coldef("Courses below it")
        ),
        columnGroups = list(
          reactable::colGroup(name = "Passers' return", columns = c("passed_return_median", "passed_return_q1", "passed_return_q3")),
          reactable::colGroup(name = "Return gap, points", columns = c("lift_return_median", "lift_return_q1", "lift_return_q3", "focal_lift_return", "share_below_return")),
          reactable::colGroup(name = "Next-term DFW gap, points (larger is worse)", columns = c("lift_next_dfw_median", "focal_lift_next_dfw", "share_below_next_dfw"))
        )
      )
    })

    output$courses_table <- reactable::renderReactable({
      p <- result(); req(p)
      display <- p$courses %>%
        filter(in_benchmark) %>%
        transmute(term, student_campus, course,
                  passed_n_students, passed_return_pct = pct(passed_return_pct),
                  none_n_students, none_return_pct = pct(none_return_pct),
                  lift_return, lift_next_dfw)
      reactable::reactable(
        display, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, highlight = TRUE,
        searchable = TRUE, defaultPageSize = 15, showPageSizeOptions = TRUE, pageSizeOptions = c(15, 30, 100),
        defaultSorted = list(term = "desc", lift_return = "desc"),
        columns = list(
          term = term_coldef, student_campus = campus_coldef,
          course = reactable::colDef(name = "Course", minWidth = 110),
          passed_n_students = cedar_count_coldef("Passed"),
          passed_return_pct = cedar_percent_coldef("Passers returned"),
          none_n_students = cedar_count_coldef("Never took it"),
          none_return_pct = cedar_percent_coldef("Never-takers returned"),
          lift_return = cedar_points_coldef("Return gap"),
          lift_next_dfw = cedar_points_coldef("Next-term DFW gap")
        )
      )
    })

    # At a Glance > By Classification: the comparison above within each
    # classification group, on that run's home campuses, terms and
    # comparison, with the run's meta beside it so the table names the
    # students its rows were read from. NULL while there is no run to follow
    # (none yet, or no admissions records). Shared by every session, and
    # built when the table asks for it (or ahead, at start, for the courses
    # opened most).
    similar_by_classification <- reactive({
      s <- similar()
      if (is.null(s)) return(NULL)
      job <- course_similar_groups_job(tables, s$meta$course, defaults(),
                                       scope = list(campus = s$meta$campus, term = s$meta$term,
                                                    comparison = s$meta$comparison))
      rows <- cedar_shared_result(
        job$key,
        function() cedar_with_loading(session, page_overlay %||% ns("load"),
                                      label = "Comparing each classification with similar students…",
                                      report_type = "course_similar_groups", {
          tryCatch(job$build(), error = function(e) {
            cedar_notify_caught("Comparison by classification", e)
            NULL
          })
        })
      )
      if (is.null(rows)) NULL else list(rows = rows, meta = s$meta)
    })

    list(result = result, similar = similar, similar_by_classification = similar_by_classification)
  })
}
