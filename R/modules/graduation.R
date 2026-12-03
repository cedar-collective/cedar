# Bird's Eye > Graduation
#
# Where do students leave without a degree, and how far along were they? The
# students whose last enrolled term is behind them and who hold no degree: how
# many credits they had when they stopped, when they stopped, where they stood
# against the general standards for aid, and which colleges, departments and
# majors the far-along ones were in. Then the students who reach the line with
# no degree, and what happened to them; the spring students who finish in the summer;
# and last, under its own Degree plan box, how many tried each course their
# program's plan names here and never passed. A second tab, Past 120 Credits
# (modules/graduation-past.R, a nested module), reads the students with more
# credits than a degree asks for.
#
# The module holds no analysis: it collects the home campuses, the colleges,
# the level and the credit line, calls build_graduation_dashboard()
# (features/graduation-dashboard.R) and lays out its payload. Each scope is
# built once and shared by every session. The scope the page opens on, with
# each of its credit lines, is built in the background when the app starts
# (graduation_preload_jobs(), called from global.R), so the page opens without
# a wait; any other scope is built when first asked for.
#
# Exported functions:
#   graduationUI(id, campuses, colleges)
#   graduationServer(id, student_terms, programs, degrees, terms, dims, edges, active, attempts, boards,
#                    courses, course_codes)
#   graduation_payload_job(), graduation_summer_job()   a shared result's key and build
#                                                       (the payload job also builds Dept Trends' summary)
#   graduation_preload_jobs(tables, campuses)           the opening scope's, for the preload

# colleges   graduation_college_choices(): the colleges offered, named.
graduationUI <- function(id, campuses, colleges) {
  ns <- NS(id)
  lines <- stats::setNames(GRADUATION_LINES$line,
                           paste(graduation_line_words(GRADUATION_LINES$line, GRADUATION_LINES$basis), "or more"))
  # The opening values are the scope the preload builds: one source for both.
  opens_on <- graduation_default_scope(campuses)
  tagList(
    filter_bar(
      "Graduation",
      "Who leaves without a degree and how far along were they, and who has more credits than a degree asks for?",
      fluidRow(
        cedar_rate_scope_inputs(ns, NULL, c("campus", "college", "level"), campus = "home",
          choices = list(campus = campuses, college = colleges), selected = opens_on[c("campus", "level")],
          widths = c(campus = 2, college = 3, level = 2)),
        column(3, selectInput(ns("line"), "Far along means", choices = lines, selected = opens_on$lines[[1]])),
        column(2, filter_actions(actionButton(ns("button"), "Show Graduation", class = "btn-primary", icon = icon("play")),
                                 cedar_link_menu(ns("copy_url"))))
      ),
      # What the page counted, as facts (describe_graduation_scope()).
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    cedar_loading_overlay(ns("load"), run_button = NULL, emoji = "\U0001f332",
                          loading_label = "Reading who left…",
    navset_tab(
      id = ns("view"),
      nav_panel(
        "Leaving Without a Degree", value = "leaving",
        dashboard_section(
          "How Far Along They Were",
          "Of the students who left without a degree, how many credits had each earned when they stopped?",
          method = uiOutput(ns("method_bands")), concept = "graduation.left-far-along",
          uiOutput(ns("bands_status")),
          plotly::plotlyOutput(ns("bands_plot"), height = "360px")
        ),
        dashboard_section(
          "Term by Term",
          "How many far-along students stopped after each term?",
          method = uiOutput(ns("method_series")), concept = "graduation.term-by-term",
          plotly::plotlyOutput(ns("series_plot"), height = "340px")
        ),
        dashboard_section(
          "Where They Stood",
          "In each credit band, how many had ever been Pell-eligible, and how many had a GPA too low for aid? The last row is the students who had attempted 160 credits or more.",
          method = uiOutput(ns("method_standing")), concept = "graduation.standing",
          reactable::reactableOutput(ns("standing_table"))
        ),
        dashboard_section(
          "By College, Department and Major",
          "Of the students who got this far in each college, department and major and then stopped, what share left without a degree?",
          method = uiOutput(ns("method_groups")), concept = "graduation.college-major",
          dashboard_subsection("College", "The college of the student's primary major in their last term.",
                               reactable::reactableOutput(ns("college_table"))),
          dashboard_subsection("Department", "The department of the student's primary major in their last term.",
                               reactable::reactableOutput(ns("department_table"))),
          dashboard_subsection("Major", "The student's primary major in their last term, with its code: two majors may share a name.",
                               reactable::reactableOutput(ns("major_table")))
        ),
        dashboard_section(
          "Reaching the Line",
          "When students reach the line with no degree yet, where did their credits come from, and what happens next?",
          method = uiOutput(ns("method_crossing")), concept = "graduation.reaching-the-line",
          uiOutput(ns("crossing_status")),
          plotly::plotlyOutput(ns("crossing_parts_plot"), height = "auto"),
          dashboard_subsection(
            "What happened next",
            "By each term after they reached it, how many had a degree, were still enrolled, or were not enrolled?",
            plotly::plotlyOutput(ns("crossing_outcomes_plot"), height = "380px"))
        ),
        dashboard_section(
          "Finishing in the Summer",
          "How many spring students finish their degree that summer, and what do they take to do it?",
          method = uiOutput(ns("method_summer")), concept = "graduation.summer-finishers",
          uiOutput(ns("summer_status")),
          plotly::plotlyOutput(ns("summer_plot"), height = "340px"),
          dashboard_subsection(
            "Their Summer Courses",
            "The courses these students took most in the summer they finished.",
            reactable::reactableOutput(ns("summer_courses"))),
          dashboard_subsection(
            "By Major",
            "Which majors' students finish in the summer, and how many of them carried a full summer of courses?",
            reactable::reactableOutput(ns("summer_majors")))
        ),
        dashboard_section(
          "The Courses Their Program Requires",
          "Of the far-along students who left without a degree, how many had tried each course their program requires here and never passed it?",
          method = uiOutput(ns("method_required")), concept = "graduation.required-courses",
          uiOutput(ns("required_status")),
          selectInput(ns("plan"), "Degree plan (this section only)", choices = NULL, width = "100%"),
          plotly::plotlyOutput(ns("required_plot"), height = "auto"),
          cedar_data_panel(reactable::reactableOutput(ns("required_table")),
                           description = "Each required course: tried and never passed, passed, never tried.")
        )
      ),
      nav_panel("Past 120 Credits", value = "past", graduationPastUI(ns("past")))
    )
    )
  )
}

# ── Layout helpers (no analysis) ─────────────────────────────────────────────

# show_code adds the group's code beside its name (majors: names repeat).
# Dept Trends' summary (graduation-summary.R) lists its majors with it too.
graduation_group_table <- function(g, done_at, first_col, show_code = FALSE) {
  if (NROW(g) == 0L) return(reactable::reactable(
    data.frame(Message = "No student in this scope."), theme = cedar_tbl_theme, compact = TRUE))
  shown <- data.frame(group = g$label, code = g$group, n = g$n, n_finished = g$n_finished, left = g$left_pct / 100,
                      n_done = g$n_done, n_flagged = g$n_flagged, n_pell = g$n_pell, stringsAsFactors = FALSE)
  # A count of the students who left, with its share of them beside it; the
  # column sorts by the count.
  of_left <- function(name) {
    reactable::colDef(name = name, align = "right", minWidth = 130, cell = function(value, index) {
      paste0(fmt_count(value), " \u00b7 ", sprintf("%.1f%%", 100 * value / shown$n[[index]]))
    })
  }
  # Largest share who left first: a count alone lists the largest programs.
  # The attempted line has no one to be set against, and keeps the count's order.
  compares <- any(!is.na(g$n_finished))
  reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 15,
    defaultSorted = if (compares) list(left = "desc") else list(n = "desc"),
    columns = list(
      group = reactable::colDef(name = first_col, minWidth = 200),
      code = reactable::colDef(name = "Code", show = show_code, na = "\u2014", minWidth = 80),
      n = cedar_count_coldef("Left"),
      n_finished = cedar_count_coldef("Finished with a degree", show = compares),
      left = cedar_percent_coldef("Share who left", sortNALast = TRUE, show = compares),
      n_done = of_left(paste(done_at, "credits or more")),
      n_flagged = of_left("No longer met a standard"),
      n_pell = of_left("Ever Pell-eligible")),
    columnGroups = list(reactable::colGroup(name = "Of those who left", columns = c("n_done", "n_flagged", "n_pell"))))
}

# ── Shared results ───────────────────────────────────────────────────────────
#
# The page's results are the same for every session, so each is built once and
# shared (cedar_shared_result()). A job is one result's key and its build. The
# server's reactives and the startup preload make their jobs here, so a result
# built ahead is the one the page asks for.
#
# tables   named list: student_terms, programs, degrees, terms, dims, edges,
#          attempts, boards (as graduationServer() takes them).

GRADUATION_TABLES <- c("student_terms", "programs", "degrees", "terms", "dims", "edges", "attempts", "boards")

# A table left out would not fail: the payload would be built without the
# part that reads it. Stop instead.
.graduation_check_tables <- function(tables) {
  missing <- setdiff(GRADUATION_TABLES, names(tables)[!vapply(tables, is.null, logical(1))])
  if (length(missing) > 0L) {
    stop("[graduation.R] The Graduation page needs: ", paste(missing, collapse = ", "), call. = FALSE)
  }
}

# The payload for one level, home campuses, colleges, departments and credit
# line. Who left does not depend on the line: it is a shared result of its
# own, built once for the scope and read by each line. The page has no
# department box; Dept Trends' summary is the same job for one department
# (graduation_dept_scope()), which follows its majors from a line of its own
# (crossing_line; the page follows from the line it shows) and reads what the
# majors at the line still had to pass (coursework_left; the page does not).
graduation_payload_job <- function(tables, level, campus, line, college = NULL, dept_code = NULL,
                                   crossing_line = line, coursework_left = FALSE) {
  .graduation_check_tables(tables)
  scope <- graduation_page_scope(level, campus, line, college, dept_code, crossing_line, coursework_left)
  opt <- graduation_page_opt(scope, tables$edges)
  parts <- function() {
    cedar_shared_result(list("graduation_parts", scope$level, scope$campus, scope$college, scope$dept_code), function() {
      graduation_scope_parts(tables$student_terms, tables$programs, tables$degrees, tables$terms, opt)
    })
  }
  list(key = list("graduation_dashboard", scope$level, scope$campus, scope$college, scope$dept_code, scope$line,
                  scope$crossing_line, scope$coursework_left),
       build = function() build_graduation_dashboard(
         tables$student_terms, tables$programs, tables$degrees, tables$terms, tables$dims, opt,
         attempts = tables$attempts, boards = tables$boards, parts = parts()))
}

# The spring students who finish in the summer, for one level, home campuses
# and colleges.
graduation_summer_job <- function(tables, level, campus, college = NULL) {
  .graduation_check_tables(tables)
  scope <- graduation_page_scope(level, campus, college = college)
  list(key = list("graduation_summer", scope$level, scope$campus, scope$college),
       build = function() get_summer_finishers(tables$student_terms, tables$degrees, tables$attempts, list(
         term_type = "spring", student_level = scope$level, campus = scope$campus, college = scope$college,
         data_edges = tables$edges)))
}

# What the preload builds: the scope the page opens on, under each credit line
# (the opening line first), its summer finishers and its Past 120 Credits tab.
graduation_preload_jobs <- function(tables, campuses) {
  opens_on <- graduation_default_scope(campuses)
  c(lapply(opens_on$lines, function(line) {
      graduation_payload_job(tables, opens_on$level, opens_on$campus, line, opens_on$college)
    }),
    list(graduation_summer_job(tables, opens_on$level, opens_on$campus, opens_on$college),
         graduation_past_job(tables, opens_on$level, opens_on$campus, opens_on$college)))
}

# ── Server ───────────────────────────────────────────────────────────────────

# student_terms, programs, degrees, terms, dims, edges   the loaded tables and edges.
# active   reactive: TRUE while the tab is open.
# attempts, boards   cedar_attempts and the degree boards (publish_degree_drafts()).
# courses, course_codes   the course dimension, for titles.
graduationServer <- function(id, student_terms, programs, degrees, terms, dims, edges, active, attempts, boards,
                             courses, course_codes) {
  moduleServer(id, function(input, output, session) {
    tables <- list(student_terms = student_terms, programs = programs, degrees = degrees, terms = terms,
                   dims = dims, edges = edges, attempts = attempts, boards = boards)
    # Shared by every session: the tables are fixed for the life of the process.
    # The opening scope is already there (the startup preload); another is
    # built here, behind the overlay, the first time anyone asks for it.
    # The page shows the opening scope when it is first opened, then whatever
    # the controls hold when Show Graduation is pressed (or a link restores them).
    run <- cedar_run_trigger(input, session, "button", spec_title = "Graduation")
    shown <- cedar_shown_scope(input, session, run, active, c("campus", "college", "level", "line"),
                               spec_title = "Graduation")

    past_open <- reactive(identical(input$view, "past"))
    past <- graduationPastServer("past", tables, shown, active = reactive(isTRUE(active()) && past_open()),
                                 overlay = session$ns("load"), courses = courses, course_codes = course_codes)

    payload <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$level, s$line)
      job <- graduation_payload_job(tables, s$level, s$campus, s$line, s$college)
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "graduation_dashboard", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Graduation:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })

    cedar_copy_url_observer(input, session, "copy_url", spec_title = "Graduation",
                            values_fn = function() list(campus = input$campus, college = input$college,
                                                        level = input$level, line = input$line))

    n <- fmt_count
    has_rows <- function(p) !is.null(p) && p$meta$n_left > 0L

    # The bar states what the open tab counted.
    output$scope <- renderUI({
      if (past_open()) {
        pp <- past(); req(pp)
        return(headcount_scope_bar(describe_credits_past_degree(pp)))
      }
      p <- payload(); req(p)
      headcount_scope_bar(describe_graduation_scope(p))
    })

    # Each chart is its section's answer (shiny-modules.md#below-a-chart): a
    # status output says only why a chart is missing.
    output$bands_status <- renderUI({
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_rows(p)) empty_state(graduation_headline(p))
    })
    output$bands_plot <- plotly::renderPlotly({ p <- payload(); req(has_rows(p)); plot_exit_bands(p) })
    output$series_plot <- plotly::renderPlotly({ p <- payload(); req(has_rows(p)); plot_exit_series(p) })

    output$method_bands <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      tags$ul(
        tags$li(paste0("A student's last term is the last one they were enrolled in at this university, at any level, ",
                       "scoped by their level, home campus and college (their primary major's) that term. They left when the two regular terms after it ",
                       "passed with no enrollment (summer is not a step) and they have been awarded no degree of any ",
                       "kind. A degree on hold, or one applied for and not yet awarded, is not a degree: ",
                       n(m$n_applied_to_graduate), " of those who left have an application to graduate on file for a ",
                       "later term.")),
        tags$li(paste0("Enrollment is settled through ", fmt_term(m$edge), " and degrees are posted through ",
                       fmt_term(m$degree_edge), ". ", n(m$n_not_judged), " students' last terms are too recent to judge: ",
                       "everyone still enrolled is among them. ", n(m$n_with_degree),
                       " students whose last term can be judged hold a degree and are not shown.")),
        tags$li(paste0("Credits are the total earned on the registrar's record when the student stopped, transfer and ",
                       "test credit included. For ", n(m$n_last_term_added), " students that record was pulled before ",
                       "the last term's grades were in it, so the credits completed in that term are added. ",
                       n(m$n_not_recorded), " have no total on record.")),
        tags$li(paste0("The coloured part of each bar is the students with ", graduation_line_words(m$line, m$basis),
                       " or more",
                       if (identical(m$basis, "attempted")) {
                         paste0(", on the registrar's attempted total (", n(m$n_line_not_recorded),
                                " have none on record). Students far along in attempted credits are spread across ",
                                "the earned bands.")
                       } else ": the line falls between bands, so a band is either all in or all out.")),
        tags$li("A student who finished at another institution is not known to have, and counts here as having left."))
    })
    output$method_series <- renderUI({
      p <- payload(); req(p)
      tags$ul(
        tags$li(paste0("Each bar is the students whose last term it was and who had ",
                       graduation_line_words(p$meta$line, p$meta$basis), " or more. Hover a term for those at ",
                       p$meta$done_at, " earned or more and for everyone who left.")),
        tags$li("Terms are not alike: more students stop after a spring than a fall, and few after a summer. Compare a term with the same term a year earlier."),
        tags$li(graduation_later_return_note(p$meta)))
    })

    output$standing_table <- reactable::renderReactable({
      p <- payload(); req(has_rows(p))
      # A row a band, then the students past the attempted-credit ceiling as a
      # row of their own (graduation_standing_rows()): one question a column.
      b <- graduation_standing_rows(p)
      m <- p$meta
      shown <- data.frame(band = b$band, n = b$n, share = b$share_pct / 100, pell = b$pell_pct / 100,
                          gpa = b$gpa_below_pct / 100, stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, sortable = FALSE, columns = list(
        band = reactable::colDef(name = "Credits earned when they stopped", minWidth = 260),
        n = cedar_count_coldef("Left"),
        share = cedar_percent_coldef("Share of all who left"),
        pell = cedar_percent_coldef("Ever Pell-eligible"),
        gpa = cedar_percent_coldef(paste0("GPA under ", format(m$gpa_floor, nsmall = 1)))))
    })
    output$method_standing <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      tags$ul(
        tags$li(paste0("The two standards are general ones, computed here: a cumulative GPA under ",
                       format(m$gpa_floor, nsmall = 1), ", and ", m$credit_ceiling,
                       " attempted credits or more. The data holds no record of anyone's aid, so this is who would no ",
                       "longer have met the standard, not who lost aid.")),
        tags$li(paste0("The last row counts students a second time: those with ", m$credit_ceiling,
                       " attempted credits or more are each also in the band of the credits they earned, so the ",
                       "rows above it add to everyone who left and the last row does not add to them.")),
        tags$li("GPA and attempted credits are the registrar's figures when the student stopped. Ever Pell-eligible means in any term on record."),
        tags$li(paste0("Each share is of the students the figure is known for; a band needs ", m$min_n,
                       " of them to show a share.")))
    })

    output$college_table <- reactable::renderReactable({
      p <- payload(); req(has_rows(p)); graduation_group_table(p$colleges, p$meta$done_at, "College")
    })
    output$department_table <- reactable::renderReactable({
      p <- payload(); req(has_rows(p)); graduation_group_table(p$departments, p$meta$done_at, "Department")
    })
    output$major_table <- reactable::renderReactable({
      p <- payload(); req(has_rows(p)); graduation_group_table(p$majors, p$meta$done_at, "Major", show_code = TRUE)
    })
    output$method_groups <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      tags$ul(
        tags$li(paste0("The ", n(m$n_far), " students who left with ", graduation_line_words(m$line, m$basis),
                       " or more, by the primary major ",
                       "on record in their last term, that major's department and its college. A major no department ",
                       "owns, and a student with no major on record, are under No department on record, which has no ",
                       "share: it is not a department. No longer met a standard counts the students below the GPA line ",
                       "or at the credit line above.")),
        if (isTRUE(m$compares_finished)) {
          tags$li(paste0("Finished with a degree: the students whose last term at this student level was in the same ",
                         "college, department or major and who hold a degree, over the same terms. Share who left is the ",
                         "students who left as a share of both groups, so a large program is not listed first for its ",
                         "size; the tables open with the largest share first. A group needs ", m$min_n, " students in ",
                         "the two for a share, and a pre-major has none: it awards no degree. A graduate who went on ",
                         "to another student level here is counted where they finished this one."))
        } else {
          tags$li(paste0("On this line the tables do not set the students who left against those who finished: ",
                         "CEDAR holds no attempted total for a student who finished. The earned lines do."))
        },
        tags$li("The three columns to the right give a count of the students who left and its share of them."),
        tags$li(paste0("A department or a major with fewer than ", m$min_list, " such students is not named: ",
                       n(m$n_departments_pooled), " departments are counted together as all other departments, and ",
                       n(m$n_majors_pooled), " majors as all other majors.")),
        tags$li("The courses these students' programs require are in the last section of this tab, for the programs with a degree plan on file."))
    })

    # The plans with enough students to list, largest first.
    plans <- reactive({
      p <- payload(); req(has_rows(p))
      shown <- p$required$programs[p$required$programs$shown, ]
      # No plan to show: an empty list, not a label pasted from nothing.
      if (nrow(shown) == 0L) return(character(0))
      stats::setNames(shown$catalog_id, paste0(shown$label, " (", n(shown$n_students), " students)"))
    })
    # The plan list follows this tab's scope. It waits while the other tab is
    # open, so a scope run there does not build this tab's result for no reader:
    # it is built, behind the overlay, when this tab is opened again.
    observeEvent(if (!past_open()) plans(), {
      keep <- if (isTRUE(input$plan %in% plans())) input$plan else if (length(plans()) > 0L) plans()[[1]] else character(0)
      updateSelectInput(session, "plan", choices = plans(), selected = keep)
    })
    plan <- reactive({ req(length(plans()) > 0L, input$plan %in% plans()); input$plan })
    output$required_status <- renderUI({
      p <- payload(); req(has_rows(p))
      if (length(plans()) == 0L) empty_state("No degree plan has enough of these students to list.")
    })
    output$required_plot <- plotly::renderPlotly({
      p <- payload(); id <- plan()
      req(any(p$required$courses$readable[p$required$courses$catalog_id == id]))
      plot_exit_required(p, id)
    })
    output$required_table <- reactable::renderReactable({
      p <- payload(); id <- plan()
      rows <- p$required$courses[p$required$courses$catalog_id == id, ]
      shown <- data.frame(course = rows$subject_course, title = rows$title, tried = rows$n_tried,
                          passed = rows$n_passed, none = rows$n_none, stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, pagination = FALSE,
        columns = list(
          course = reactable::colDef(name = "Course", minWidth = 110),
          title = reactable::colDef(name = "Title", minWidth = 220),
          tried = cedar_count_coldef("Tried here, never passed"),
          passed = cedar_count_coldef("Passed here"),
          none = cedar_count_coldef("No attempt here")))
    })
    output$crossing_status <- renderUI({
      p <- payload(); req(p)
      if (p$crossings$meta$n_passed == 0L) empty_state(graduation_crossing_lead(p$crossings))
    })
    output$crossing_parts_plot <- plotly::renderPlotly({
      p <- payload(); req(p, p$crossings$meta$n_passed > 0L); plot_crossing_parts(p$crossings)
    })
    output$crossing_outcomes_plot <- plotly::renderPlotly({
      p <- payload(); req(p, nrow(graduation_crossing_outcomes(p$crossings)) > 0L); plot_crossing_outcomes(p$crossings)
    })
    output$method_crossing <- renderUI({
      p <- payload(); req(p)
      m <- p$crossings$meta
      words <- graduation_line_words(m$line, m$basis)
      attempted <- identical(m$basis, "attempted")
      who <- if (m$n_passed > 0L) graduation_crossing_lead(p$crossings)
      tags$ul(
        if (!is.null(who)) tags$li(who),
        if (attempted) {
          tags$li(paste0(words, " is a general standard for aid, computed here. The data holds no record of ",
                         "anyone's aid, so this is who would no longer have met the standard, not who lost aid."))
        },
        tags$li(paste0(if (attempted) "Attempted credits are counted term by term from the class lists" else
                         "Earned credits are counted term by term from the class lists, every course passed with a grade that earns credit",
                       ", with the credit a student brought from elsewhere (transfer, test and dual credit) added. A ",
                       "student reaches the line in the first enrolled term that ends at or past ", m$line,
                       ", and is counted at their level, home campus and college that term.")),
        tags$li(paste0("This is a different count from the chart of students who left: that one reads the registrar's ",
                       "total when they stopped, which holds credit from before the class lists begin. Here a student is ",
                       "followed from the term they reached the line, which can be seen only for students whose ",
                       "whole record is in the class lists.")),
        tags$li(paste0("Not placed, because reaching the line cannot be seen: ", n(m$n_not_readable),
                       " students whose record began before the class lists or whose credit from elsewhere is not ",
                       "on record yet, and ", n(m$n_already_past),
                       " already past it in their first term on record. ", n(m$n_prior_degree),
                       " who already held a degree are left out. Because earlier records cannot be read, the count ",
                       "of students reaching it each term is not shown as a trend: it would rise only because more ",
                       "records become readable.")),
        if (attempted) {
          tags$li(paste0("Attempted here, not completed, is credit for courses failed, withdrawn from, left incomplete ",
                         "or repeated. The three parts are averages, so they add to the average total."))
        } else tags$li("The two parts are averages, so they add to the average total."),
        tags$li(paste0("What happened next counts only the students whose later term is settled (enrollment through ",
                       fmt_term(m$settled_edge), ", degrees through ", fmt_term(m$degree_edge),
                       "), so each bar has its own number of students, in the hover. A bar with fewer than ",
                       GRADUATION_CROSSING_MIN_N, " is not drawn. Terms of reaching it run through ", fmt_term(m$edge), ".")))
    })

    # Spring students who finish in the summer.
    summer <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$level)
      job <- graduation_summer_job(tables, s$level, s$campus, s$college)
      cedar_shared_result(job$key, function() tryCatch(job$build(), error = function(e) {
        showNotification(paste("Summer finishers:", conditionMessage(e)), type = "error", duration = 10)
        NULL
      }))
    })
    output$summer_status <- renderUI({
      s <- summer()
      if (is.null(s)) return(empty_state("The summer figures could not be built; the notification says why."))
      if (s$meta$n_finishers == 0L) empty_state("No spring student in this scope finished in the summer after it.")
    })
    output$summer_majors <- reactable::renderReactable({
      s <- summer(); req(s)
      m <- s$by_major
      if (NROW(m) == 0L) return(reactable::reactable(
        data.frame(Message = "No major has enough summer finishers to list."), theme = cedar_tbl_theme, compact = TRUE))
      names_by_code <- name_program_codes(m$primary_major_code, dims)
      shown <- data.frame(major = dplyr::coalesce(unname(names_by_code[m$primary_major_code]), "No major on record"),
                          code = m$primary_major_code, n = m$n, full = m$n_full / m$n, none = m$n_no_course / m$n,
                          stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 15,
        columns = list(major = reactable::colDef(name = "Major", minWidth = 200),
                       code = reactable::colDef(name = "Code", na = "\u2014", minWidth = 80),
                       n = cedar_count_coldef("Finished in a summer"),
                       full = cedar_percent_coldef("Took 7 credits or more"),
                       none = cedar_percent_coldef("Took no course here")))
    })
    output$summer_plot <- plotly::renderPlotly({ s <- summer(); req(s, s$meta$n_finishers > 0L); plot_summer_finishers(s) })
    output$summer_courses <- reactable::renderReactable({
      s <- summer(); req(s)
      cedar_course_share_table(s$courses, describe_courses(s$courses$subject_course, courses, course_codes),
                               "Of the summer finishers")
    })
    output$method_summer <- renderUI({
      s <- summer(); req(s)
      m <- s$meta
      tags$ul(
        tags$li(paste0("Students enrolled in a spring, at this level, home campus and college, who were awarded a degree in the ",
                       "summer after it. They are the students Retention's spring return rate counts as finished. Where a ",
                       "summer's degrees are not posted yet (they are posted through ", fmt_term(m$degree_edge),
                       "), the bar shows students who have applied to graduate then, and is marked.")),
        tags$li(paste0("Credits are those attempted here in that summer. No course here means the degree was posted in ",
                       "the summer with no summer enrollment: an incomplete made up, a course finished elsewhere, or ",
                       "the paperwork.")),
        tags$li(if (length(m$course_terms) == 0L) "No summer in this scope has posted grades, so no course is listed."
                else paste0("Courses are graded attempts in ", paste(vapply(m$course_terms, fmt_term, character(1)), collapse = ", "),
                            ", by the campus that taught them, as a share of the ", fmt_count(m$n_course_finishers),
                            " students who finished in those summers. A course taken by fewer than ", m$min_n,
                            " of them is not listed.")),
        tags$li(paste0("By major counts every summer with degrees posted, under the primary major on the spring's ",
                       "record. A major most of whose summer finishers carried 7 credits or more is a program that ",
                       "ends in summer; one whose finishers mostly took a course or none is students completing a ",
                       "last requirement. A major with fewer than ", m$min_n, " summer finishers is not listed (",
                       fmt_count(m$n_majors_small), " majors).")),
        tags$li("What a student took is not what they were required to take: the data holds registrations, not degree audits."))
    })

    output$method_required <- renderUI({
      p <- payload(); req(has_rows(p))
      m <- p$required$meta
      tags$ul(
        tags$li(graduation_required_lead(p)),
        if (isTRUE(input$plan %in% plans())) tags$li(paste("In this plan:", graduation_plan_note(p, input$plan))),
        tags$li(graduation_credit_source_note(p)),
        tags$li(paste0("Everyone counted here left without a degree with ", graduation_line_words(p$meta$line, p$meta$basis),
                       " or more. A count is ",
                       "how many of them had that history in the course, not how many of the course's students ",
                       "went on to leave, and it does not say the course is why they left.")),
        tags$li(paste0("A student's program is the one on their last term's record, matched to its degree plan; a ",
                       "pre-major counts under the plan it leads to, and a student with two majors under each. The ",
                       "plan is the current catalog's, not the one a student entered under.")),
        tags$li(paste0("Each course the plan names is counted by itself, a lab apart from its lecture. Passed means a ",
                       "passing grade here, on any campus. Tried means a grade or a late withdrawal here and never a pass.")),
        tags$li(paste0("No attempt here is not the same as still required: the course may have been met by transfer or ",
                       "test credit, or before the class lists begin. Only the tried count says a student met the ",
                       "course and did not get through it.")),
        tags$li(paste0("Choices, elective space, general education and the math and English starting courses are not ",
                       "read. A course no one had taken under the plan's number by these students' last terms shows a dash.")),
        tags$li(paste0("A plan with fewer than ", m$min_n, " such students is not listed: ", n(m$n_plans_withheld),
                       if (m$n_plans_withheld == 1L) " plan, " else " plans, ", n(m$n_students_withheld),
                       if (m$n_students_withheld == 1L) " student." else " students.")))
    })
  })
}
