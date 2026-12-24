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
          method = cedar_method_notes(
            start = c(
              paste0("We start with every student who was enrolled in the terms chosen in Settings, at the classifications and home campuses chosen there. Some of them took ", crs, " that term and the rest did not. A student who took it on any campus counts as having taken it."),
              paste0("The page opens with the classification and the term type (fall or spring) that most of ", crs, "'s students share. Change them in Settings and click Update Results.")),
            count = "For both groups we look at what happened next: whether they came back, how they did in their other courses, and their GPA the next semester.",
            compare = "We compare them in two ways. The first compares the students who took the course with similar students who did not. The second compares them with everyone who did not, with no matching, and shows the same comparison for other courses.",
            caution = c(
              "Look at fall and spring separately. Different students take a course in each.",
              "Students who take a course are often different from those who do not. The matching covers only a few of the ways, so a gap does not show what the course does."),
            statistics = "course-dynamics#similar-students", definition = "course-cohort-effect")
        ),
        # The settings in three groups, by the sections each one changes
        # (course_cohort_job(): the first group feeds both comparisons, the
        # second the similar students, the third the unmatched benchmark).
        info_panel(
          "Settings",
          description = paste0("Which students are compared, and what ", crs, " is set beside. The page opens on the classification and the term type most of ", crs, "'s students share."),
          tags$p(paste0("We take the students with the classification, home campus and terms chosen here, and divide them into those who took ", crs, " that term and those who did not. Every section below compares the two.")),
          tags$p("The settings are in three groups. Each group says which sections it changes. Change any of them, then click Update Results."),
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
          method = cedar_method_notes(
            start = paste0("We take all the students chosen in Settings and divide them into those who passed ", meta$course, ", those who took it and did not pass, and those who have never taken it. We do not match them."),
            count = "For each group we work out the share who were enrolled the next fall or spring.",
            compare = c(
              paste0("The gap is the rate for students who passed minus the rate for students who never took it. We work out the same gap for each of the other ", meta$benchmark_label,
                     if (identical(meta$benchmark, "gen_ed")) paste0(" (up to 25, each taken by at least ", meta$min_n, " of these students)") else " that these students took",
                     ", and show the middle one (the median) and the range that holds the middle half."),
              paste0("The last figure is the share of those courses whose gap is smaller than ", meta$course, "'s. A small course counts as much as a large one.")),
            caution = "Students who pass any course tend to come back more often than students who never took it. So compare the gap with the gaps for other courses, and not with zero.",
            statistics = "course-dynamics#other-courses"),
          reactable::reactableOutput(ns("benchmark_table")),
          info_panel(
            "Every course in this comparison",
            description = paste0("The same comparison for each of the other ", meta$benchmark_label, "."),
            tags$p(class = "text-note", "There is one row for each course, term and home campus. Click a gap column to sort by it."),
            reactable::reactableOutput(ns("courses_table")),
            tone = "data"
          ),
          info_panel(
            "All the students, together",
            description = "How often all of these students came back the next semester, and how they did in their courses.",
            tags$p(class = "text-note", "Every enrolled student with the chosen classification, for each term and home campus. Use it to see what is usual for these students."),
            reactable::reactableOutput(ns("population_table")),
            tone = "data"
          )
        ),
        downstream_trust_section(
          paste0("Who was compared with whom, and whether the students who took ", meta$course, " already differed from those who never did."),
          who_counted = tagList(
            cedar_method_notes(
              start = paste0("We take every enrolled student with the chosen classification in the chosen terms. Counting each student once a term, there are ", n(meta$n_population_student_terms), "."),
              count = c(
                paste0("Passed, and never took it, come from every graded attempt at ", meta$course, ", on any campus."),
                "Came back means enrolled the next fall or spring. We skip summer.",
                "The DFW rate for the next term covers all the courses the group took that term. It is blank if those grades are not in yet."),
              left_out = c(
                paste0(n(sum(lo$n_early_drops)), " students who dropped the course early and ", n(sum(lo$n_unclassified)), " with no grade yet. They are in the total but in neither group."),
                paste0("A group with fewer than ", meta$min_n, " students shows its count and no rate. Another course is used only if it has ", meta$min_n, " students who passed it and ", meta$min_n, " who never took it. We looked at ", n(meta$n_benchmark_candidates), " of the ", meta$benchmark_label, ".")),
              current = method_records_through(edges))
          ),
          if (!is.null(p$balance)) cedar_alike_block(
            p$balance, c("Took it", "Never took it"),
            paste0("The students who took ", meta$course, " against those who never did, measured at each student's first selected term."),
            caution = "The dimmed last row is ACT scores for the comparison with similar students, above. We do not match on ACT, because only some students have a score on file.",
            held_out = if (!is.null(similar())) course_similar_students_act_row(similar()),
            title = "How Alike Takers and Never-Takers Were"),
          method = cedar_method_notes(
            caution = "Matching makes the two groups alike in the things it names and in nothing else. Placement, advising, major and motivation are not included. The comparison before matching makes no adjustment at all.",
            statistics = "course-dynamics#similar-students")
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
          method = cedar_method_notes(
            start = c(
              paste0("We start with each student who took ", m$course, " in the chosen terms. We compare them with students who did not take it and who are the same in: ", course_similar_cells_text(m$cells), "."),
              if (length(txt$comparison)) txt$comparison),
            count = tagList(
              tags$p("We look at what happened to both groups:"),
              tags$ul(
                tags$li("Came back the next semester: enrolled in the next fall or spring. We skip summer. A student who graduated and left counts as not enrolled."),
                tags$li("Enrolled 2 or 3 semesters later: enrolled in that fall or spring, whether or not they were in between. We count only students whose later semester is complete in our records."),
                tags$li("DFW rate in their other courses that semester: of all the other courses they took, the share that ended in a D, an F, a withdrawal or another grade that does not pass."),
                tags$li("GPA the next semester, for those who came back."))),
            compare = c(
              paste0("We work out each figure for every group of similar students who did not take the course. Then we average those figures, giving each group the weight it has among the students who did. That tells us what to expect from ",
                     "students like these. The gap is the actual figure minus the expected one."),
              paste(cedar_plus_minus_note(), "A card says better or worse only when the gap is larger than its ±.")),
            left_out = paste0("A group of similar students needs at least ", m$min_cell_n, " who did not take the course. Students who took it and are in a smaller group are left out."),
            caution = c(
              "We can match only on what is recorded for almost everyone. Placement, advising, major and motivation are not included.",
              "We do not match on ACT scores, because only some students have one. How Far to Trust It compares the scores of those who do."),
            statistics = "course-dynamics#similar-students"),
          if (nrow(fnd) == 0L) lapply(txt$findings, lead_text) else tagList(
            cedar_card_row(lapply(seq_len(nrow(fnd)), function(i) similar_finding_card(fnd[i, ], m$course))),
            tags$p(class = "text-note", "This shows who takes the course and how they do. It does not show what the course causes. We match students only on ",
                   course_similar_cells_text(m$cells), "."),
            local({
              act <- course_similar_students_alike(s)
              if (!is.na(act$title)) info_panel(act$title, tone = "warning",
                tags$p(act$sentence, " We do not match on ACT scores, because only some students have one."))
            })
          ),
          if (!is.null(s$focal)) reactable::reactableOutput(ns("similar_focal_table"))
        ),
        if (nrow(s$by_term) > 0L) dashboard_subsection(
          "Over Time",
          paste0("The same students and similar students who did not take it, one ", m$trend_term_type, " at a time: has each gap grown or shrunk from one to the next?"),
          method = cedar_method_notes(
            start = paste0("We repeat the comparison above for each ", m$trend_term_type, " on its own: that term's students who took the course, and similar students in the same term."),
            count = "Each dot is one term's gap. The bar through it shows how far chance alone could move it (two standard errors each way).",
            compare = method_trend_words(3L, "a gap"),
            left_out = paste0("A term needs at least ", m$min_term_n, " students who took the course and can be compared. We use ", m$trend_term_type,
                              " terms only, because most of the course's students take it then."),
            statistics = "course-dynamics#similar-students"),
          plotly::plotlyOutput(ns("similar_trend_plot"), height = "680px"),
          info_panel(
            "How to read this chart",
            description = "Dots, bars and the dashed line.",
            tags$p("Each dot is one term's gap: the figure for the students who took the course, minus the figure for similar students who did not. Above zero, they came back more often, had more DFWs in their other courses, or earned a higher GPA. For the DFW rate, below zero is better."),
            tags$p("The bar through a dot shows how far chance alone could move it. If the bar crosses zero, that term's gap could be chance. The dashed line is the line we fit through the dots. Each panel's title says what we conclude from it.")
          ),
          cedar_data_panel(reactable::reactableOutput(ns("similar_term_table")), description = "Each term's gaps.")
        ),
        if (nrow(s$instructors) > 0L) dashboard_subsection(
          paste0(m$course, " by Instructor"),
          paste0("The comparison for each instructor's students."),
          method = cedar_method_notes(
            start = "We group the students who took the course by their instructor, and compare each group with similar students who did not take it, as above.",
            compare = if (length(txt$instructors)) txt$instructors,
            left_out = paste0("An instructor needs at least ", m$min_n, " students who can be compared."),
            caution = "This does not measure teaching. A section may belong to a program, a learning community or an evening schedule, and its students may differ for that reason.",
            statistics = "course-dynamics#similar-students"),
          tags$p(class = "text-note", "This does not measure teaching, and it should not be used to evaluate anyone. A section may be for one program, a learning community or an evening class, and its students differ for that reason."),
          if (isTRUE(instructor_access())) reactable::reactableOutput(ns("similar_instructors_table"))
          else instructorGateUI(ns("instructor_gate"))
        ),
        dashboard_subsection(
          "Against Other Courses",
          paste0("How does ", m$course, "'s return gap compare with every other course these students take?"),
          method = cedar_method_notes(
            start = paste0("We take every course these students took in the chosen terms, if at least ", m$min_n, " of them can be compared with similar students."),
            count = paste0("For each course we repeat the comparison above: how often the students who took it came back the next semester, minus how often similar students who did not take it came back."),
            compare = c(
              "The typical course is the middle one (the median). The shaded band holds the middle half of the courses.",
              paste0("The table also shows whether each course's gap is changing from one ", m$trend_term_type, " to the next, judged as in Over Time.")),
            caution = "Taking almost any course goes with coming back. So compare a course with the others here, and not with zero.",
            statistics = "course-dynamics#other-courses"),
          if (length(txt$benchmark)) plotly::plotlyOutput(ns("similar_benchmark_plot"), height = "220px"),
          if (length(txt$benchmark)) info_panel(
            "How to read this chart",
            description = "The dots, the band and the lines.",
            tags$p("Each dot is a course. Its place from left to right is its gap. ", m$course, " is the large dot with a label. The shaded band holds the middle half of the courses, the solid line marks the typical course, and the dotted line marks zero. The dots are spread up and down only so that you can see them all.")
          ),
          cedar_data_panel(reactable::reactableOutput(ns("similar_courses_table")),
                           description = "Every course these students take, largest return gap first, with its trend.")
        )
      )
    })

    # One outcome's card: the gap, the two values as bars, the verdict.
    similar_finding_card <- function(row, course) {
      verdict <- switch(row$verdict,
                        better = list(tone = "better", text = "Better than similar students"),
                        worse = list(tone = "worse", text = "Worse than similar students"),
                        same = list(tone = NULL, text = "About the same as similar students"),
                        unclear = list(tone = NULL, text = "Too few similar students to judge"))
      fmt <- if (row$unit == "pct") function(v) sprintf("%.1f%%", v) else function(v) sprintf("%.2f", v)
      scale <- if (row$unit == "pct") 100 else 4
      cedar_finding_card(
        row$title,
        scope = row$counted,
        headline = row$gap_label, caption = "against similar students",
        cedar_card_note(verdict$text, tone = verdict$tone),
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
    # Each gap has its ± after it in its own cell: two of the gap's standard
    # errors, which `rows` (the cone's, in the table's row order) carries.
    similar_columns <- function(first, rows, later = FALSE) {
      se_cols <- c("return_gap_se", "other_dfw_gap_se", "next_gpa_gap_se",
                   if (later) paste0("return_", SIMILAR_LATER_RETURNS, "_gap_se"))
      if (length(setdiff(se_cols, names(rows)))) {
        stop("[course-cohort.R] the similar-students rows lack ", paste(setdiff(se_cols, names(rows)), collapse = ", "), ".")
      }
      gap_def <- function(se) cedar_points_coldef("Gap", chance = 2 * rows[[se]], minWidth = 110)
      c(first, list(
        n_covered = cedar_count_coldef("Takers"),
        return_pct = cedar_percent_coldef("Actual"),
        return_expected_pct = cedar_percent_coldef("Expected"),
        return_gap = gap_def("return_gap_se")),
        if (later) unlist(lapply(SIMILAR_LATER_RETURNS, function(k) stats::setNames(
          list(cedar_percent_coldef("Actual"), cedar_percent_coldef("Expected"), gap_def(paste0("return_", k, "_gap_se"))),
          later_return_cols(k))), recursive = FALSE),
        list(
        other_dfw_pct = cedar_percent_coldef("Actual"),
        other_dfw_expected_pct = cedar_percent_coldef("Expected"),
        other_dfw_gap = gap_def("other_dfw_gap_se"),
        next_gpa = reactable::colDef(name = "Actual", align = "right", na = "—",
                                     format = reactable::colFormat(digits = 2)),
        next_gpa_expected = reactable::colDef(name = "Expected", align = "right", na = "—",
                                              format = reactable::colFormat(digits = 2)),
        # A gap in grade points, at two decimals as a GPA is.
        next_gpa_gap = reactable::colDef(name = "Gap", align = "right", na = "—", minWidth = 110,
                                         cell = function(v, index) {
                                           if (is.na(v)) return("—")
                                           se <- rows$next_gpa_gap_se[[index]]
                                           paste0(sub("^-", "\u2212", sprintf("%+.2f", v)),
                                                  if (!is.na(se)) sprintf(" \u00b1 %.2f", 2 * se))
                                         })
      ))
    }
    similar_groups <- function(later = FALSE) c(list(
      reactable::colGroup(name = "Returned next term", columns = c("return_pct", "return_expected_pct", "return_gap"))),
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
        return_pct = return_pct / 100, return_expected_pct = return_expected_pct / 100, return_gap)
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
        striped = TRUE, columns = c(similar_columns(first_defs, rows, later), extra_defs),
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
