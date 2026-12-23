# Courses > Course Pairs (Shiny module)
#
# Which pairs of courses students fail more often, or less often, when they
# take them in the same term: the two lists, how many pairs on each still
# stand with the students who passed nothing that term set aside, the courses
# that keep appearing alongside, and one picked pair read closer (term by
# term, by group of students, with a third course).
#
# The page opens with its answer: it reads the opening scope as soon as the
# tab is open, and that scope is built in the background when the app starts
# (course_pairs_preload_jobs(), called from global.R). A picked pair is read
# when it is picked, behind the page's overlay. No business logic here:
# R/features/course-pairs.R builds the payloads and
# R/features/course-pairs-view.R shapes what is drawn.
#
# Exported functions:
#   coursePairsUI(id, campuses), coursePairsServer(id, ...)
#   course_pairs_payload_job(tables, students, campus, term_type)
#   course_pairs_groups_job(tables)
#   course_pairs_detail_job(tables, students, campus, term_type, pair)
#   course_pairs_preload_jobs(tables, campuses)

# ── UI ───────────────────────────────────────────────────────────────────────

# campuses  the teaching campuses to offer; the default ones are selected, and
#           none selected reads every campus.
coursePairsUI <- function(id, campuses) {
  ns <- NS(id)
  # The opening values are the scope the preload builds: one source for both.
  opens_on <- course_pairs_default_scope(campuses)
  tagList(
    filter_bar(
      "Course Pairs",
      "Courses students fail more often, or less often, when they take them in the same term.",
      fluidRow(
        column(3, selectInput(ns("cp_students"), "Students", choices = COURSE_PAIRS_STUDENTS,
                              selected = opens_on$students)),
        cedar_rate_scope_inputs(ns, "cp", c("campus", "term_type"),
          choices = list(campus = campuses, term_type = DFW_RATES_TERM_TYPES),
          selected = opens_on[c("campus", "term_type")]),
        column(3, filter_actions(
          actionButton(ns("cp_button"), "Show Course Pairs", class = "btn-primary", icon = icon("play")),
          cedar_link_menu(ns("cp_copy_url"))))
      ),
      # What the page read, as facts (describe_course_pairs_scope()).
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    cedar_loading_overlay(
      ns("load"), run_button = ns("cp_button"), open_on_show = TRUE, emoji = "\U0001f332",
      loading_label = "Reading every course beside the courses taken with it…",
      dashboard_section(
        "How Many Pairs Stand Out",
        "How many pairs of courses taken in the same term went worse, or better, together than chance would explain.",
        method = uiOutput(ns("method_count")), concept = "course-pairs.count",
        uiOutput(ns("findings")),
        uiOutput(ns("struggle_link"))
      ),
      dashboard_section(
        "Failed More Together",
        paste("Pairs of courses taken in the same term where students who took both got more D, F and withdrawal grades in",
              "the first course than similar students who did not take the second."),
        method = uiOutput(ns("method_more")), concept = "course-pairs.more",
        div(class = "alert-box alert-box--warning", course_pairs_caveat()),
        .course_pairs_key("more"),
        uiOutput(ns("more_chart")),
        cedar_data_panel(reactable::reactableOutput(ns("more_table")), title = "Every pair on this list",
                         description = .course_pairs_list_fold)
      ),
      dashboard_section(
        "Failed Less Together",
        paste("Pairs of courses taken in the same term where students who took both got fewer D, F and withdrawal grades in",
              "the first course than similar students who did not take the second."),
        method = uiOutput(ns("method_less")), concept = "course-pairs.less",
        .course_pairs_key("less"),
        uiOutput(ns("less_chart")),
        cedar_data_panel(reactable::reactableOutput(ns("less_table")), title = "Every pair on this list",
                         description = .course_pairs_list_fold)
      ),
      dashboard_section(
        "One Pair, Closer",
        "One listed pair: students who took both courses in the same term beside similar students who did not take the second, term by term, within each group of students, and with a third course.",
        method = uiOutput(ns("method_closer")), concept = "course-pairs.closer",
        fluidRow(column(6, selectizeInput(ns("cp_pair"), "Pair", choices = c("Pick a pair" = ""),
                                          options = list(placeholder = "Pick a pair from either list")))),
        uiOutput(ns("detail"))
      )
    )
  )
}

# What the fold under a list's chart holds.
.course_pairs_list_fold <- paste(
  "Each pair's students, terms and rates, what their other courses predict, and how much of it is students who failed",
  "every course that term. Search for a course to see its pairs.")

# What a list's chart may suggest, over it, with the user guide's reading a link away.
.course_pairs_key <- function(side) {
  cedar_chart_hint(course_pairs_chart_key(side), "users/course-pairs#reading-the-chart")
}

# One list of pairs. `side` names the column of terms and of DFW grades.
.course_pairs_list_reactable <- function(rows, side) {
  more <- side == "more"
  rate <- function(name, ...) .dfw_rates_rate_coldef(name, ...)
  .dfw_rates_table(rows, list(
    course = reactable::colDef(name = "First course", minWidth = 105),
    other_course = reactable::colDef(name = "Second course", minWidth = 105),
    campus = reactable::colDef(name = "Campus", minWidth = 75),
    n_student_terms = cedar_count_coldef("Took both", minWidth = 75),
    terms = reactable::colDef(name = if (more) "Terms higher" else "Terms lower", minWidth = 75, align = "right"),
    dfw_with_pct = rate("With it", minWidth = 70),
    dfw_expected_pct = rate("Similar students without it", minWidth = 95),
    gap_pts = cedar_points_coldef("Gap, points", minWidth = 70),
    chance_pts = cedar_chance_coldef(minWidth = 75),
    n_beyond = reactable::colDef(name = if (more) "More DFW grades than similar students" else "Fewer DFW grades than similar students",
                                 minWidth = 95, align = "right", format = reactable::colFormat(digits = 0)),
    dfw_usual_pct = rate("Expected", minWidth = 75),
    beyond_usual_pts = cedar_points_coldef("Past it, points", minWidth = 70),
    past_usual = reactable::colDef(name = "Beyond chance", minWidth = 80, align = "center"),
    passed_none_pct = rate("Their share of the DFW grades", minWidth = 85),
    gap_rest_pts = cedar_points_coldef("Gap without them, points", minWidth = 90),
    holds = reactable::colDef(name = "Still listed without them", minWidth = 90, align = "center")
  ), page_size = 15L, searchable = TRUE, columnGroups = list(
    reactable::colGroup(name = "DFW rate in the first course",
                        columns = c("dfw_with_pct", "dfw_expected_pct", "gap_pts", "chance_pts")),
    reactable::colGroup(name = "Expected from their other courses",
                        columns = c("dfw_usual_pct", "beyond_usual_pts", "past_usual")),
    reactable::colGroup(name = "Without students who failed every course that term",
                        columns = c("passed_none_pct", "gap_rest_pts", "holds"))))
}

# One side's count as a card: the pairs listed, then two steps, each a part
# of the one above: how many are still listed without the students who failed
# every course that term, and how many of those also go past what the
# students' other courses predict.
.course_pairs_finding_card <- function(f) {
  if (f$n_pairs == 0L) {
    return(cedar_finding_card(f$label, headline = "0", caption = "pairs"))
  }
  cedar_finding_card(
    f$label, headline = fmt_count(f$n_pairs),
    caption = paste0("pair", if (f$n_pairs != 1L) "s", ", over ", fmt_count(f$n_courses), " course",
                     if (f$n_courses != 1L) "s"),
    cedar_compare_bars(tibble::tibble(
      label = c("Still listed without students who failed every course",
                paste("And", if (f$side == "more") "worse" else "better", "than their other courses predict")),
      note = c("Those students would have failed whatever they took with it.",
               "Where how these students do in their other courses does not explain the gap."),
      share = c(f$n_hold / f$n_pairs, f$n_both / f$n_pairs),
      text = paste(fmt_count(c(f$n_hold, f$n_both)), "of", fmt_count(f$n_pairs)),
      reference = c(TRUE, FALSE))),
    tags$p(class = "text-note", paste0("Chance alone would put about ", fmt_count(f$n_by_chance), " on this list.")))
}

# ── Shared results ───────────────────────────────────────────────────────────
#
# A scope's payload is the same for every session, so it is built once and
# shared (cedar_shared_result()). A job is the result's key and its build. The
# server's reactives and the startup preload make their jobs here, so the
# result built ahead is the one the page asks for.
#
# tables   named list: attempts, student_terms, applicants, programs, edges
#          (as coursePairsServer() takes them).

COURSE_PAIRS_TABLES <- c("attempts", "student_terms", "applicants", "programs", "edges")

.course_pairs_tables_check <- function(tables) {
  missing <- setdiff(COURSE_PAIRS_TABLES, names(tables)[!vapply(tables, is.null, logical(1))])
  if (length(missing) > 0L) {
    stop("[course-pairs.R] The Course Pairs page needs: ", paste(missing, collapse = ", "), call. = FALSE)
  }
}

# The payload for one group of students, teaching campuses and term type.
course_pairs_payload_job <- function(tables, students, campus, term_type) {
  .course_pairs_tables_check(tables)
  scope <- course_pairs_page_scope(students, campus, term_type)
  list(key = list("course_pairs", scope$students, scope$campus, scope$term_type),
       build = function() build_course_pairs(tables$attempts, tables$student_terms, tables$applicants,
                                             course_pairs_page_opt(scope, tables$edges)))
}

# Each student-term's group, every way the page groups: the same for every
# scope and every pair.
course_pairs_groups_job <- function(tables) {
  .course_pairs_tables_check(tables)
  list(key = list("course_pairs_groups"), build = function() student_term_group_tables(tables$programs))
}

# One pair read closer, in a scope. `pair` is course_pair_from_key()'s list.
course_pairs_detail_job <- function(tables, students, campus, term_type, pair) {
  .course_pairs_tables_check(tables)
  scope <- course_pairs_page_scope(students, campus, term_type)
  groups <- course_pairs_groups_job(tables)
  list(key = list("course_pair_detail", scope$students, scope$term_type, pair$campus, pair$course, pair$other_course),
       build = function() build_course_pair_detail(
         tables$attempts, tables$student_terms, tables$applicants,
         cedar_shared_result(groups$key, groups$build),
         list(course = pair$course, other_course = pair$other_course, campus = pair$campus,
              students = scope$students, term_type = scope$term_type, data_edges = tables$edges)))
}

# What the preload builds: the scope the page opens on, and the groups every
# picked pair is read within.
course_pairs_preload_jobs <- function(tables, campuses) {
  opens_on <- course_pairs_default_scope(campuses)
  list(course_pairs_payload_job(tables, opens_on$students, opens_on$campus, opens_on$term_type),
       course_pairs_groups_job(tables))
}

# ── Server ───────────────────────────────────────────────────────────────────

# attempts        cedar_attempts.
# student_terms   cedar_student_terms: each student's GPA entering a term.
# applicants      cedar_applicants: a first-term student's high-school GPA.
# programs        cedar_programs: the groups a picked pair is read within.
# edges           the data edges.
# active          reactive: TRUE while Course Pairs is the open tab.
coursePairsServer <- function(id, attempts, student_terms, applicants, programs, edges, active) {
  moduleServer(id, function(input, output, session) {
    tables <- list(attempts = attempts, student_terms = student_terms, applicants = applicants,
                   programs = programs, edges = edges)

    cedar_copy_url_observer(input, session, "cp_copy_url", spec_title = "Course Pairs",
                            values_fn = function() list(students = input$cp_students, term_type = input$cp_term_type,
                                                        campus = input$cp_campus))

    # The page shows the opening scope when it is first opened, then whatever
    # the controls hold when Show Course Pairs is pressed (or a link restores them).
    run <- cedar_run_trigger(input, session, "cp_button", spec_title = "Course Pairs")
    shown <- cedar_shown_scope(input, session, run, active, c("cp_students", "cp_term_type", "cp_campus"),
                               spec_title = "Course Pairs")

    # Shared by every session: the tables are fixed for the life of the process.
    # The opening scope is already there (the startup preload); another is
    # built here, behind the overlay, the first time anyone asks for it. No
    # campus picked reads every campus.
    payload <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$cp_students, s$cp_term_type)
      job <- course_pairs_payload_job(tables, s$cp_students, s$cp_campus, s$cp_term_type)
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "course_pairs", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Course Pairs:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })

    output$scope <- renderUI({
      p <- payload(); req(p)
      headcount_scope_bar(describe_course_pairs_scope(p))
    })

    output$findings <- renderUI({
      p <- payload(); req(p)
      f <- course_pairs_findings(p)
      cedar_card_row(lapply(seq_len(nrow(f)), function(i) .course_pairs_finding_card(f[i, ])))
    })
    output$method_count <- renderUI({
      p <- payload(); req(p)
      do.call(cedar_method_notes, course_pairs_method_notes(p, "count"))
    })
    # The courses whose students struggle in every course: DFW Rates, set to
    # the same term type and campuses (it reads lower-division courses).
    output$struggle_link <- renderUI({
      p <- payload(); req(p)
      href <- paste0("?", cedar_share_query("dfw-rates", list(term_type = p$meta$term_type, campus = p$meta$campus)))
      cedar_page_link_line(href, paste("Which lower-division courses' students get more D, F and withdrawal grades in",
                                       "all their courses, under Who Struggles in Every Course:"),
                           "Bird's Eye > DFW Rates")
    })

    # A list's chart: its first pairs, or a line saying the list is empty.
    list_rows <- function(side) {
      p <- payload(); req(p)
      prepare_course_pairs_range_plot_data(p, side)
    }
    list_chart <- function(side) renderUI({
      rows <- list_rows(side)
      if (nrow(rows) == 0L) return(empty_state("No pair is listed on this side."))
      plotly::plotlyOutput(session$ns(paste0(side, "_plot")),
                           height = paste0(course_pairs_range_plot_height(nrow(rows)), "px"))
    })
    list_plot <- function(side) plotly::renderPlotly({
      rows <- list_rows(side); req(nrow(rows) > 0L)
      plot_course_pairs_ranges(rows, side)
    })
    output$more_chart <- list_chart("more")
    output$less_chart <- list_chart("less")
    output$more_plot <- list_plot("more")
    output$less_plot <- list_plot("less")

    output$more_table <- reactable::renderReactable({
      p <- payload(); req(p)
      .course_pairs_list_reactable(course_pairs_table(p, "more"), "more")
    })
    output$less_table <- reactable::renderReactable({
      p <- payload(); req(p)
      .course_pairs_list_reactable(course_pairs_table(p, "less"), "less")
    })
    list_method <- function() {
      p <- payload(); req(p)
      do.call(cedar_method_notes, course_pairs_method_notes(p, "list"))
    }
    output$method_more <- renderUI(list_method())
    output$method_less <- renderUI(list_method())

    # ── One Pair, Closer ──
    # The picker offers the pairs of the scope shown. A new scope puts the
    # picked pair away at once, before the browser's emptied picker is heard
    # from, so a pair is never read in a scope it was not picked in.
    picked_key <- reactiveVal(NULL)
    observeEvent(payload(), {
      p <- payload(); req(p)
      picked_key(NULL)
      updateSelectizeInput(session, "cp_pair", choices = c(list("Pick a pair" = ""), course_pair_choices(p)),
                           selected = "")
    }, priority = 10)
    observeEvent(input$cp_pair, picked_key(input$cp_pair), ignoreNULL = FALSE)
    picked <- reactive({
      p <- payload(); req(p)
      key <- picked_key()
      if (is.null(key) || !key %in% unlist(course_pair_choices(p), use.names = FALSE)) return(NULL)
      course_pair_from_key(key)
    })
    detail <- reactive({
      pair <- picked(); req(pair)
      s <- shown()
      job <- course_pairs_detail_job(tables, s$cp_students, s$cp_campus, s$cp_term_type, pair)
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "course_pair_detail",
                                  label = "Reading the pair closer…", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Course Pairs:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })
    output$detail <- renderUI({
      if (is.null(picked())) return(empty_state("Pick a pair above to read it term by term, by group of students and with a third course."))
      d <- detail(); req(d)
      ns <- session$ns
      lines <- prepare_course_pair_term_plot_data(d)
      tagList(
        dashboard_subsection(
          "Term by Term",
          paste0(d$pair$course, "'s DFW rate among its students who also took ", d$pair$other_course,
                 ", beside similar students who took it without."),
          if (nrow(lines) == 0L) empty_state("No term has enough students who took both to draw a line.") else
            div(class = "trend-row trend-row--takeaway", uiOutput(ns("term_figure")),
                plotly::plotlyOutput(ns("term_plot"), height = "360px")),
          cedar_data_panel(reactable::reactableOutput(ns("term_table")),
                           description = "Each term's students who took both, the two rates and the gap.")
        ),
        dashboard_subsection(
          "By Group of Students",
          "Students grouped by Pell eligibility, first generation, gender, and race and ethnicity: a group's students who took both beside similar students of the same group.",
          reactable::reactableOutput(ns("group_table"))
        ),
        dashboard_subsection(
          "With a Third Course",
          paste0(d$pair$course, "'s DFW rate among its students who took ", d$pair$other_course,
                 " and one more course, each third course a row."),
          reactable::reactableOutput(ns("third_table"))
        )
      )
    })
    output$term_figure <- renderUI({
      d <- detail(); req(d)
      cedar_takeaway(course_pair_term_takeaway(d))
    })
    output$term_plot <- plotly::renderPlotly({
      d <- detail(); req(d)
      lines <- prepare_course_pair_term_plot_data(d); req(nrow(lines) > 0L)
      plot_rate_lines(lines, "DFW rate")
    })
    output$term_table <- reactable::renderReactable({
      d <- detail(); req(d)
      rows <- course_pair_term_table(d)
      rows$term <- vapply(rows$term, fmt_term, character(1))
      notes <- cedar_chance_notes(rows$beyond)
      rows$beyond <- NULL
      .dfw_rates_table(rows, list(
        term = reactable::colDef(name = "Term", minWidth = 110),
        n_student_terms = cedar_count_coldef("Took both"),
        dfw_with_pct = .dfw_rates_rate_coldef(paste("With", d$pair$other_course)),
        dfw_expected_pct = .dfw_rates_rate_coldef("Similar students without it"),
        gap_pts = cedar_points_coldef("Gap, points", notes = notes),
        chance_pts = cedar_chance_coldef(),
        in_line = reactable::colDef(name = "In the line", minWidth = 170)
      ), page_size = 25L)
    })
    output$group_table <- reactable::renderReactable({
      d <- detail(); req(d)
      rows <- course_pair_group_table(d)
      notes <- cedar_chance_notes(rows$beyond)
      rows$beyond <- NULL
      .dfw_rates_table(rows, list(
        dimension = reactable::colDef(name = "Grouped by", minWidth = 140),
        group = reactable::colDef(name = "Group", minWidth = 180),
        took_both = reactable::colDef(name = "Took both", minWidth = 110, align = "right"),
        dfw_with_pct = .dfw_rates_rate_coldef(paste("With", d$pair$other_course)),
        dfw_expected_pct = .dfw_rates_rate_coldef("Similar students without it"),
        gap_pts = cedar_points_coldef("Gap, points", notes = notes),
        chance_pts = cedar_chance_coldef()
      ), page_size = 30L)
    })
    output$third_table <- reactable::renderReactable({
      d <- detail(); req(d)
      rows <- course_pair_third_table(d)
      notes <- cedar_chance_notes(rows$beyond)
      rows$beyond <- NULL
      .dfw_rates_table(rows, list(
        third_course = reactable::colDef(name = "Third course", minWidth = 130),
        n_student_terms = cedar_count_coldef("Took all three"),
        dfw_with_pct = .dfw_rates_rate_coldef("With both"),
        dfw_expected_pct = .dfw_rates_rate_coldef("Similar students without both"),
        gap_pts = cedar_points_coldef("Gap, points", notes = notes),
        chance_pts = cedar_chance_coldef()
      ), page_size = 15L)
    })
    output$method_closer <- renderUI({
      p <- payload(); req(p)
      do.call(cedar_method_notes, course_pairs_method_notes(p, "closer"))
    })
  })
}
