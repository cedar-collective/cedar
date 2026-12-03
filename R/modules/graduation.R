# Bird's Eye > Graduation
#
# Who is far along with no degree, who finishes, and who leaves? The page
# follows three groups, defined once (GRADUATION_GROUPS, lists/aid_progress.R)
# and with each student in one of them or in none: close to a degree (90 to
# 119 earned credits), has the credits (120 earned or more), and past the aid
# limit (160 attempted or more, whatever they earned). It opens with the three
# side by side, then gives each a tab with the same sections
# (modules/graduation-group.R, a nested module mounted once a group); the
# middle tab adds what is particular to students past 120 credits
# (modules/graduation-past.R). A last tab reads the spring students who
# finish in the summer.
#
# The module holds no analysis: it collects the home campuses, the colleges
# and the level, calls build_graduation_groups() (features/graduation-groups.R)
# and, a tab at a time, build_graduation_dashboard()
# (features/graduation-dashboard.R), and lays out their payloads. Each scope
# is built once and shared by every session. The scope the page opens on is
# built in the background when the app starts (graduation_preload_jobs(),
# called from global.R), so the page opens without a wait; any other scope is
# built when first asked for.
#
# Exported functions:
#   graduationUI(id, campuses, colleges)
#   graduationServer(id, student_terms, programs, degrees, terms, dims, edges, active, attempts, boards,
#                    courses, course_codes)
#   graduation_payload_job(), graduation_standing_job(), graduation_groups_job(), graduation_summer_job()
#                                                       a shared result's key and build
#                                                       (the payload job also builds Dept Trends' summary)
#   graduation_preload_jobs(tables, campuses)           the opening scope's, for the preload
#   graduation_group_table()                            a college, department or major table

# colleges   graduation_college_choices(): the colleges offered, named.
graduationUI <- function(id, campuses, colleges) {
  ns <- NS(id)
  # The opening values are the scope the preload builds: one source for both.
  opens_on <- graduation_default_scope(campuses)
  group_panel <- function(group, concept, ...) {
    nav_panel(GRADUATION_GROUPS$label[GRADUATION_GROUPS$group == group], value = group,
              graduationGroupUI(ns(group), group, concept), ...)
  }
  tagList(
    filter_bar(
      "Graduation",
      "Of the students who are far along with no degree, who finishes and who leaves?",
      fluidRow(
        cedar_rate_scope_inputs(ns, NULL, c("campus", "college", "level"), campus = "home",
          choices = list(campus = campuses, college = colleges), selected = opens_on[c("campus", "level")],
          widths = c(campus = 3, college = 4, level = 2)),
        column(3, filter_actions(actionButton(ns("button"), "Show Graduation", class = "btn-primary", icon = icon("play")),
                                 cedar_link_menu(ns("copy_url"))))
      ),
      # What the page counted, as facts (describe_graduation_groups()).
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    cedar_loading_overlay(ns("load"), run_button = NULL, emoji = "\U0001f332",
                          loading_label = "Reading who is far along…",
    dashboard_section(
      "The Three Groups",
      "Who is close to a degree, who has the credits for one, and who is past the aid limit?",
      method = uiOutput(ns("method_groups")), concept = "graduation.three-groups",
      uiOutput(ns("groups_status")),
      reactable::reactableOutput(ns("groups_table")),
      dashboard_subsection(
        "A Year Later",
        "A year after beginning a fall in each group, how many students had a degree, were still enrolled, or were not enrolled?",
        method = uiOutput(ns("method_later")), concept = "graduation.groups-year-later",
        # The section's own control: it acts at once.
        radioButtons(ns("measure"), "Show", choices = c("Students" = "count", "Share of each group" = "share"),
                     selected = "count", inline = TRUE),
        uiOutput(ns("later_status")),
        plotly::plotlyOutput(ns("later_plot"), height = "300px"),
        cedar_data_panel(reactable::reactableOutput(ns("later_table")),
                         description = "Each group: how many students were followed, and where they were a year later."))
    ),
    navset_tab(
      id = ns("view"),
      group_panel("close", concept = "graduation.group-close"),
      group_panel("credits", concept = "graduation.group-credits", graduationPastUI(ns("past"))),
      group_panel("limit", concept = "graduation.group-limit"),
      nav_panel(
        "Finishing in the Summer", value = "summer",
        subtab_header(
          "Finishing in the Summer",
          "How many spring students finish their degree that summer, and what do they take to do it?",
          method = uiOutput(ns("method_summer")), concept = "graduation.summer-finishers"),
        uiOutput(ns("summer_status")),
        plotly::plotlyOutput(ns("summer_plot"), height = "340px"),
        dashboard_section(
          "Their Summer Courses",
          "The courses these students took most in the summer they finished.",
          reactable::reactableOutput(ns("summer_courses"))),
        dashboard_section(
          "By Major",
          "Which majors' students finish in the summer, and how many of them carried a full summer of courses?",
          reactable::reactableOutput(ns("summer_majors")))
      )
    )
    )
  )
}

# ── Layout helpers (no analysis) ─────────────────────────────────────────────

# show_code adds the group's code beside its name (majors: names repeat).
# Dept Trends' summary (graduation-summary.R) lists its majors with it too.
# show_done is the column of students at the degree's credits or past them:
# FALSE on a tab whose group is all on one side of that line.
# gpa_floor, when given, shows the students with a GPA under it in place of
# those who no longer met either standard: a tab's group is all on one side
# of the attempted-credit ceiling, so only the GPA tells its students apart.
graduation_group_table <- function(g, done_at, first_col, show_code = FALSE, show_done = TRUE, gpa_floor = NULL) {
  if (NROW(g) == 0L) return(reactable::reactable(
    data.frame(Message = "No student in this scope."), theme = cedar_tbl_theme, compact = TRUE))
  shown <- data.frame(group = g$label, code = g$group, n = g$n, n_finished = g$n_finished, left = g$left_pct / 100,
                      n_done = g$n_done, n_flagged = if (is.null(gpa_floor)) g$n_flagged else g$n_gpa_below,
                      n_pell = g$n_pell, stringsAsFactors = FALSE)
  # A count of the students who left, with its share of them beside it; the
  # column sorts by the count.
  of_left <- function(name, ...) {
    reactable::colDef(name = name, align = "right", minWidth = 130, ..., cell = function(value, index) {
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
      n_done = of_left(paste(done_at, "earned credits or more"), show = show_done),
      n_flagged = of_left(if (is.null(gpa_floor)) "No longer met a standard"
                          else paste0("GPA under ", format(gpa_floor, nsmall = 1))),
      n_pell = of_left("Ever Pell-eligible")),
    columnGroups = list(reactable::colGroup(
      name = "Of those who left", columns = c(if (show_done) "n_done", "n_flagged", "n_pell"))))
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

# Who left, for one level, home campuses, colleges and departments: it does
# not depend on the group or the line, so it is a shared result of its own,
# built once for the scope and read by each tab and by the three-group view.
.graduation_parts <- function(tables, scope, opt) {
  cedar_shared_result(list("graduation_parts", scope$level, scope$campus, scope$college, scope$dept_code), function() {
    graduation_scope_parts(tables$student_terms, tables$programs, tables$degrees, tables$terms, opt)
  })
}

# The payload for one level, home campuses, colleges and departments, and one
# group (a tab of the page) or one credit line. The page has no department
# box and passes a group; Dept Trends' summary is the same job for one
# department (graduation_dept_scope()), which reads everyone at a line,
# follows its majors from a line of its own (crossing_line) and reads what
# the majors at the line still had to pass (coursework_left).
graduation_payload_job <- function(tables, level, campus, line = GRADUATION_LINES$line[[1]], college = NULL,
                                   dept_code = NULL, crossing_line = line, coursework_left = FALSE, group = NULL) {
  .graduation_check_tables(tables)
  scope <- graduation_page_scope(level, campus, line, college, dept_code, crossing_line, coursework_left, group)
  opt <- graduation_page_opt(scope, tables$edges)
  list(key = list("graduation_dashboard", scope$level, scope$campus, scope$college, scope$dept_code, scope$line,
                  scope$crossing_line, scope$coursework_left, scope$group),
       build = function() build_graduation_dashboard(
         tables$student_terms, tables$programs, tables$degrees, tables$terms, tables$dims, opt,
         attempts = tables$attempts, boards = tables$boards, parts = .graduation_parts(tables, scope, opt)))
}

# The students enrolled each fall with no degree, by the credits they began it
# with (get_credit_standing()), for one level, home campuses and colleges: the
# enrolled side of the three-group view and of the middle tab's past-120
# sections, built once for both.
graduation_standing_job <- function(tables, level, campus, college = NULL) {
  .graduation_check_tables(tables)
  scope <- graduation_page_scope(level, campus, college = college)
  list(key = list("graduation_standing", scope$level, scope$campus, scope$college),
       build = function() get_credit_standing(
         tables$student_terms, tables$programs, tables$degrees, tables$attempts,
         list(data_edges = tables$edges, student_level = scope$level, campus = scope$campus,
              college = scope$college, min_n = 10L)))
}

# The three groups side by side. The enrolled side is read at the level a
# bachelor's degree is earned at: the groups are that degree's credits.
graduation_groups_job <- function(tables, level, campus, college = NULL) {
  .graduation_check_tables(tables)
  scope <- graduation_page_scope(level, campus, college = college)
  opt <- graduation_page_opt(scope, tables$edges)
  standing <- graduation_standing_job(tables, level, campus, college)
  list(key = list("graduation_groups", scope$level, scope$campus, scope$college),
       build = function() build_graduation_groups(
         .graduation_parts(tables, scope, opt)$exit,
         if (identical(scope$level, credits_past_degree_level())) cedar_shared_result(standing$key, standing$build)))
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

# What the preload builds: the scope the page opens on. The three groups side
# by side first (the page's first screen), then each group's tab in the page's
# order, the middle tab's past-120 sections and the summer finishers.
graduation_preload_jobs <- function(tables, campuses) {
  opens_on <- graduation_default_scope(campuses)
  c(list(graduation_groups_job(tables, opens_on$level, opens_on$campus, opens_on$college)),
    lapply(opens_on$groups, function(group) {
      graduation_payload_job(tables, opens_on$level, opens_on$campus, college = opens_on$college, group = group)
    }),
    list(graduation_past_job(tables, opens_on$level, opens_on$campus, opens_on$college),
         graduation_summer_job(tables, opens_on$level, opens_on$campus, opens_on$college)))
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
    shown <- cedar_shown_scope(input, session, run, active, c("campus", "college", "level"),
                               spec_title = "Graduation")
    open_tab <- function(tab) {
      force(tab)
      reactive(isTRUE(active()) && identical(input$view, tab))
    }
    overlay <- session$ns("load")

    # The three groups side by side: the page's first screen, whatever tab is open.
    groups <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$level)
      job <- graduation_groups_job(tables, s$level, s$campus, s$college)
      cedar_shared_result_loading(session, overlay, job$key, report_type = "graduation_groups", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Graduation:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })
    # A tab builds its own result when it is the open one, so a scope run on
    # one tab does not build the others for no reader.
    lapply(GRADUATION_GROUPS$group, function(group) {
      graduationGroupServer(group, group, tables, shown, active = open_tab(group), overlay = overlay)
    })
    graduationPastServer("past", tables, shown, active = open_tab("credits"), overlay = overlay,
                         courses = courses, course_codes = course_codes)

    cedar_copy_url_observer(input, session, "copy_url", spec_title = "Graduation",
                            values_fn = function() list(campus = input$campus, college = input$college,
                                                        level = input$level))

    n <- fmt_count
    pct <- function(name, ...) cedar_percent_coldef(name, ...)
    output$scope <- renderUI({ g <- groups(); req(g); headcount_scope_bar(describe_graduation_groups(g)) })

    # A status output says only why the figures are missing.
    output$groups_status <- renderUI({
      if (is.null(groups())) empty_state("The figures could not be built; the notification says why.")
    })
    output$groups_table <- reactable::renderReactable({
      g <- groups(); req(g)
      t <- graduation_groups_table(g)
      m <- g$meta
      shown <- data.frame(label = t$label, who = t$who, n_enrolled = t$n_enrolled, degree = t$degree_pct / 100,
                          enrolled = t$enrolled_pct / 100, gone = t$gone_pct / 100, n_left = t$n_left,
                          pell = t$pell_pct / 100, gpa = t$gpa_below_pct / 100, stringsAsFactors = FALSE)
      # The enrolled side is read at the bachelor's level only (the status
      # under the chart below says so): its columns are left out elsewhere.
      enrolled <- m$has_enrolled
      later <- enrolled && !is.null(m$followed_term)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, sortable = FALSE, columns = list(
        label = reactable::colDef(name = "Group", minWidth = 150),
        who = reactable::colDef(name = "Who is in it", minWidth = 250),
        n_enrolled = cedar_count_coldef("Students", show = enrolled),
        degree = pct("Awarded a degree", show = later), enrolled = pct("Still enrolled", show = later),
        gone = pct("Not enrolled", show = later),
        n_left = cedar_count_coldef("Students"),
        pell = pct("Ever Pell-eligible"), gpa = pct(paste0("GPA under ", format(m$gpa_floor, nsmall = 1)))),
        columnGroups = c(
          if (enrolled) list(reactable::colGroup(name = paste("Enrolled in", fmt_term(m$latest_term)), columns = "n_enrolled")),
          if (later) list(reactable::colGroup(name = paste0("A year later (in the group in ", fmt_term(m$followed_term), ")"),
                                              columns = c("degree", "enrolled", "gone"))),
          list(reactable::colGroup(name = paste0("Left without a degree, ", fmt_term(m$first_exit_term), " to ",
                                                 fmt_term(m$last_exit_term)),
                                   columns = c("n_left", "pell", "gpa")))))
    })
    output$method_groups <- renderUI({
      g <- groups(); req(g)
      m <- g$meta
      tags$ul(
        tags$li(paste0("A student is in one group or in none. Anyone at ", m$credit_ceiling, " attempted credits or ",
                       "more is in the third group whatever they earned, and is not in the first two. Attempted ",
                       "credits count every credit attempted, here and elsewhere, passed or not. ", m$credit_ceiling,
                       " is a general standard for aid, computed here: the data holds no record of anyone's aid, ",
                       "so this is who would no longer meet the standard, not who lost aid.")),
        if (m$has_enrolled) {
          tags$li(paste0("Enrolled: students enrolled in ", fmt_term(m$latest_term), " with no degree, placed by the ",
                         "credits they began it with, counted term by term from the class lists with the credit ",
                         "brought from elsewhere added. ", n(m$n_not_readable), " more students' credits cannot be ",
                         "read (a record that began before the class lists, or credit from elsewhere not on record ",
                         "yet), so each count is a floor. ", n(m$n_prior_degree), " who already held a degree are left out."))
        },
        tags$li(paste0("Left without a degree: students whose last enrolled term was followed by two regular terms ",
                       "with no enrollment and who hold no degree, placed by the registrar's totals when they ",
                       "stopped. ", n(m$n_left - m$n_left_in_groups), " of the ", n(m$n_left),
                       " who left are in none of the three groups: they had under ",
                       GRADUATION_GROUPS$line[[1]], " earned credits, or no total on record. They are on the Retention page.")),
        tags$li(paste0("The enrolled and the left are different counts and are not added or divided: one reads the ",
                       "class lists, the other the registrar's total, which holds credit from before the class lists begin.")),
        tags$li(paste0("Ever Pell-eligible means in any term on record. GPA is the registrar's when the student ",
                       "stopped. Each share is of the students the figure is known for, and needs ", m$exit_min_n,
                       " of them to show.")))
    })

    has_later <- function(g) !is.null(g) && any(graduation_group_outcome_rows(g)$n_followed >= g$meta$min_n)
    output$later_status <- renderUI({
      g <- groups(); req(g)
      if (!g$meta$has_enrolled) {
        return(empty_state(paste0("The three groups are read against a bachelor's degree's credits: choose ",
                                  CEDAR_STUDENT_LEVEL_LABELS[[credits_past_degree_level()]],
                                  " as the student level to see the students enrolled.")))
      }
      if (!has_later(g)) empty_state("No fall in this scope can be followed for a year yet.")
    })
    output$later_plot <- plotly::renderPlotly({
      g <- groups(); req(has_later(g)); plot_group_outcomes(g, input$measure %||% "count")
    })
    output$later_table <- reactable::renderReactable({
      g <- groups(); req(has_later(g))
      o <- graduation_group_outcome_rows(g)
      shown <- data.frame(group = o$label, n = o$n_followed, n_degree = o$n_degree, degree = o$degree_pct / 100,
                          n_enrolled = o$n_enrolled, enrolled = o$enrolled_pct / 100, n_gone = o$n_gone,
                          gone = o$gone_pct / 100, stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, sortable = FALSE, columns = list(
        group = reactable::colDef(name = paste("Group entering", fmt_term(g$meta$followed_term)), minWidth = 190),
        n = cedar_count_coldef("Students followed"),
        n_degree = cedar_count_coldef("Students"), degree = pct("Share"),
        n_enrolled = cedar_count_coldef("Students"), enrolled = pct("Share"),
        n_gone = cedar_count_coldef("Students"), gone = pct("Share")),
        columnGroups = list(
          reactable::colGroup(name = GRADUATION_OUTCOMES[["degree"]], columns = c("n_degree", "degree")),
          reactable::colGroup(name = GRADUATION_OUTCOMES[["enrolled"]], columns = c("n_enrolled", "enrolled")),
          reactable::colGroup(name = GRADUATION_OUTCOMES[["gone"]], columns = c("n_gone", "gone"))))
    })
    output$method_later <- renderUI({
      g <- groups(); req(has_later(g))
      m <- g$meta
      tags$ul(
        tags$li(paste0("Every student who began ", fmt_term(m$followed_term), " in a group with no degree, and where ",
                       "they were the next fall: awarded a degree by then, enrolled that fall at this university ",
                       "at any level, or neither.")),
        tags$li("A student who finished at another institution is not known to have, and counts as not enrolled."),
        tags$li(paste0("This is the latest fall that can be followed: the fall after it is settled and its degrees ",
                       "are posted (through ", fmt_term(m$degree_edge), "). A group with fewer than ", m$min_n,
                       " students is not drawn.")),
        tags$li(paste0("Of that fall's students with no degree, ", n(m$n_followed_placed), " could be placed by their ",
                       "credits and ", n(m$n_followed_not_readable), " could not (a record that began before the class ",
                       "lists, or credit from elsewhere not on record). Those students are not in the bars.")),
        tags$li(paste0("Earlier falls are not drawn beside it. A record that began before the class lists cannot be ",
                       "read, so in the early falls the only students this far along whose credits can be read had ",
                       "just arrived with most of their credit. A line of falls would move because more records can ",
                       "be read, not because more students finished.")))
    })

    # Spring students who finish in the summer: built when its tab is opened.
    summer_open <- open_tab("summer")
    summer <- reactive({
      s <- shown()
      req(summer_open(), s, s$level)
      job <- graduation_summer_job(tables, s$level, s$campus, s$college)
      cedar_shared_result_loading(session, overlay, job$key, report_type = "graduation_summer", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Summer finishers:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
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
  })
}
