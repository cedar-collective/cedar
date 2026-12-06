# Bird's Eye > Graduation: one group's tab (nested in modules/graduation.R, once a group)
#
# The page follows three groups of students who are far along with no degree
# (GRADUATION_GROUPS, lists/aid_progress.R), and each has a tab with the same
# sections: the students who left in it, term by term and by college,
# department and major; the students who reached the credits the group begins
# at, and what happened to them; and the courses their program requires that
# the ones who left had tried and never passed. Where its students are a year
# later is the page's own section, over the tabs: one fall, the three groups
# side by side (build_graduation_groups() says why not a line of falls).
#
# The module holds no analysis: it reads the page's scope, calls
# build_graduation_dashboard() for its group (graduation_payload_job()) and
# lays the payload out.
#
# Exported functions:
#   graduationGroupUI(id, group, concept)
#   graduationGroupServer(id, group, tables, shown, active, overlay)

# What each tab asks, under its name.
GRADUATION_GROUP_QUESTIONS <- c(
  close = "Of the students about a year of courses from a degree, who finishes and who leaves?",
  credits = "Of the students who have the credits a bachelor's degree asks for and no degree, who finishes and who leaves?",
  limit = "Of the students past the credits where financial aid generally stops, who finishes and who leaves?")

# group     one of GRADUATION_GROUPS$group.
# concept   the tab's plain account of its group (docs/_data/concepts.yml).
graduationGroupUI <- function(id, group, concept) {
  ns <- NS(id)
  g <- GRADUATION_GROUPS[GRADUATION_GROUPS$group == group, ]
  if (nrow(g) != 1L) stop("[graduation-group.R] not a Graduation group: ", group, call. = FALSE)
  line <- graduation_line_words(g$line, g$basis)
  tagList(
    subtab_header(g$label, GRADUATION_GROUP_QUESTIONS[[group]], method = uiOutput(ns("method")),
                  concept = concept),
    uiOutput(ns("status")),
    dashboard_section(
      "Term by Term",
      "How many students in this group stopped after each term without a degree?",
      method = uiOutput(ns("method_series")), concept = "graduation.term-by-term",
      uiOutput(ns("series_status")),
      plotly::plotlyOutput(ns("series_plot"), height = "340px")
    ),
    dashboard_section(
      "By College, Department and Major",
      if (g$basis == "attempted") "Which colleges, departments and majors were the students who left in this group in?"
      else "Set against the students who finished a degree in the same college, department or major, what share left in this group?",
      method = uiOutput(ns("method_groups")), concept = "graduation.college-major",
      dashboard_subsection("College", "The college of the student's primary major in their last term.",
                           reactable::reactableOutput(ns("college_table"))),
      dashboard_subsection("Department", "The department of the student's primary major in their last term.",
                           reactable::reactableOutput(ns("department_table"))),
      dashboard_subsection("Major", "The student's primary major in their last term, with its code: two majors may share a name.",
                           reactable::reactableOutput(ns("major_table")))
    ),
    dashboard_section(
      paste("After Reaching", g$line, tools::toTitleCase(g$basis), "Credits"),
      paste0("When students reach ", line, " with no degree yet, where did their credits come from, and what happens next?"),
      method = uiOutput(ns("method_crossing")), concept = "graduation.reaching-the-line",
      uiOutput(ns("crossing_status")),
      plotly::plotlyOutput(ns("crossing_parts_plot"), height = "auto"),
      dashboard_subsection(
        "What happened next",
        "By each term after they reached it, how many had a degree, were still enrolled, or were not enrolled?",
        plotly::plotlyOutput(ns("crossing_outcomes_plot"), height = "380px"))
    ),
    dashboard_section(
      "The Courses Their Program Requires",
      if (g$basis == "attempted") "Of the students who left in this group and took each course their program requires here, what share failed it?"
      else "Of the students who left in this group and took each course their program requires here, what share failed it, against the program's students who finished?",
      method = uiOutput(ns("method_required")), concept = "graduation.required-courses",
      uiOutput(ns("required_status")),
      selectInput(ns("plan"), "Degree plan (this section only)", choices = NULL, width = "100%"),
      plotly::plotlyOutput(ns("required_plot"), height = "auto"),
      cedar_data_panel(reactable::reactableOutput(ns("required_table")),
                       description = "Each required course: who took it here and how many failed it, then who had no attempt here.")
    )
  )
}

# group     one of GRADUATION_GROUPS$group.
# tables    the Graduation page's tables (GRADUATION_TABLES).
# shown     reactive: the scope the page shows (cedar_shown_scope()).
# active    reactive: TRUE while this tab is open.
# overlay   the Graduation page's loading overlay, by its full id.
graduationGroupServer <- function(id, group, tables, shown, active, overlay) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    label <- GRADUATION_GROUPS$label[GRADUATION_GROUPS$group == group]
    who <- graduation_group_words(group)

    # The group's students who left, for the page's scope: built once and
    # shared by every session, and only while this tab is the open one.
    payload <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$level)
      job <- graduation_payload_job(tables, s$level, s$campus, college = s$college, group = group)
      cedar_shared_result_loading(session, overlay, job$key, report_type = "graduation_dashboard", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste0("Graduation, ", label, ": ", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })
    has_rows <- function(p) !is.null(p) && p$meta$n_far > 0L
    # A status output says only why the figures are missing.
    output$status <- renderUI({
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_rows(p)) empty_state(paste0("No student in this scope left with ", who, "."))
    })
    output$method <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      tags$ul(
        tags$li(paste0("This group is the students with ", who, ". A student is in one of the page's three groups ",
                       "or in none: anyone at ", m$credit_ceiling, " attempted credits or more is in ",
                       GRADUATION_GROUPS$label[GRADUATION_GROUPS$group == "limit"], ", whatever they earned.")),
        tags$li(paste0("The students who left are placed by the registrar's totals when they stopped, which hold ",
                       "credit from before the class lists begin. The students followed after reaching the line are ",
                       "placed by credits counted term by term from the class lists. The two are different counts, ",
                       "and no rate on this tab mixes them.")),
        tags$li(paste0(n(m$n_far), " students left in this group between ", fmt_term(m$first_exit_term), " and ",
                       fmt_term(m$last_exit_term), ", of the ", n(m$n_left), " who left without a degree.")))
    })

    # ── The students who left ────────────────────────────────────────────────
    output$series_status <- renderUI({
      p <- payload(); req(p)
      if (!has_rows(p)) empty_state("No student left in this group.")
    })
    output$series_plot <- plotly::renderPlotly({ p <- payload(); req(has_rows(p)); plot_exit_series(p) })
    output$method_series <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      tags$ul(
        tags$li(paste0("Each bar is the students whose last term it was and who left with ", who,
                       ". Hover a term for everyone who left after it.")),
        tags$li(paste0("A student's last term is the last one they were enrolled in at this university, at any level, ",
                       "scoped by their level, home campus and college (their primary major's) that term. They left ",
                       "when the two regular terms after it passed with no enrollment (summer is not a step) and they ",
                       "have been awarded no degree of any kind. A degree applied for and not yet awarded is not a degree.")),
        tags$li(paste0("Credits are the totals on the registrar's record when the student stopped, transfer and test ",
                       "credit included. For ", n(m$n_last_term_added), " students that record was pulled before the ",
                       "last term's grades were in it, so the credits completed in that term are added. ",
                       n(m$n_not_recorded), " have no earned total on record and are in no group.")),
        tags$li("Terms are not alike: more students stop after a spring than a fall, and few after a summer. Compare a term with the same term a year earlier."),
        tags$li(graduation_later_return_note(m)),
        tags$li("A student who finished at another institution is not known to have, and counts here as having left."))
    })

    group_table <- function(rows, first_col, ...) {
      p <- payload(); req(has_rows(p))
      graduation_group_table(rows(p), p$meta$done_at, first_col, show_done = identical(p$meta$basis, "attempted"),
                             gpa_floor = p$meta$gpa_floor, ...)
    }
    output$college_table <- reactable::renderReactable(group_table(function(p) p$colleges, "College"))
    output$department_table <- reactable::renderReactable(group_table(function(p) p$departments, "Department"))
    output$major_table <- reactable::renderReactable(group_table(function(p) p$majors, "Major", show_code = TRUE))
    output$method_groups <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      tags$ul(
        tags$li(paste0("The ", n(m$n_far), " students who left with ", who, ", by the primary major on record in ",
                       "their last term, that major's department and its college. A major no department owns, and a ",
                       "student with no major on record, are under No department on record, which has no share: it is ",
                       "not a department. GPA is the registrar's when the student stopped; a student with none ",
                       "on record is not counted under ", format(m$gpa_floor, nsmall = 1), ".")),
        if (isTRUE(m$compares_finished)) {
          tags$li(paste0("Finished with a degree: the students whose last term at this student level was in the same ",
                         "college, department or major and who hold a degree, over the same terms. Share who left is ",
                         "this group's students who left as a share of the two together, so a large program is not ",
                         "listed first for its size; the tables open with the largest share first. A group needs ",
                         m$min_n, " students in the two for a share, and a pre-major has none: it awards no degree. ",
                         "A graduate who went on to another student level here is counted where they finished this one."))
        } else {
          tags$li(paste0("This group is not set against the students who finished: CEDAR holds no attempted total ",
                         "for a student who finished, so who finished past ", m$credit_ceiling,
                         " attempted credits is not known. The tables open with the most students first."))
        },
        tags$li("The columns to the right give a count of the students who left and its share of them."),
        tags$li(paste0("A department or a major with fewer than ", m$min_list, " such students is not named: ",
                       n(m$n_departments_pooled), " departments are counted together as all other departments, and ",
                       n(m$n_majors_pooled), " majors as all other majors.")))
    })

    # ── After reaching the credits the group begins at ───────────────────────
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
      lead <- if (m$n_passed > 0L) graduation_crossing_lead(p$crossings)
      tags$ul(
        if (!is.null(lead)) tags$li(lead),
        tags$li(paste0("These are the students who reached ", words, ", whichever group they were in afterwards: ",
                       "a student followed from here may later pass into another group.")),
        if (attempted) {
          tags$li(paste0(words, " is a general standard for aid, computed here. The data holds no record of ",
                         "anyone's aid, so this is who would no longer have met the standard, not who lost aid."))
        },
        tags$li(paste0(if (attempted) "Attempted credits are counted term by term from the class lists" else
                         "Earned credits are counted term by term from the class lists, every course passed with a grade that earns credit",
                       ", with the credit a student brought from elsewhere (transfer, test and dual credit) added. A ",
                       "student reaches the line in the first enrolled term that ends at or past ", m$line,
                       ", and is counted at their level, home campus and college that term.")),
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

    # ── The courses their program requires ───────────────────────────────────
    # The plans with enough students to list, largest first.
    plans <- reactive({
      p <- payload(); req(has_rows(p))
      shown <- p$required$programs[p$required$programs$shown, ]
      # No plan to show: an empty list, not a label pasted from nothing.
      if (nrow(shown) == 0L) return(character(0))
      stats::setNames(shown$catalog_id, paste0(shown$label, " (", n(shown$n_students), " students)"))
    })
    # The plan list follows the scope, and waits while another tab is open.
    observeEvent(if (isTRUE(active())) plans(), {
      keep <- if (isTRUE(input$plan %in% plans())) input$plan else if (length(plans()) > 0L) plans()[[1]] else character(0)
      updateSelectInput(session, "plan", choices = plans(), selected = keep)
    })
    plan <- reactive({ req(length(plans()) > 0L, input$plan %in% plans()); input$plan })
    shares <- reactive({ p <- payload(); id <- plan(); graduation_required_shares(p, id) })
    output$required_status <- renderUI({
      p <- payload(); req(has_rows(p))
      if (length(plans()) == 0L) return(empty_state("No degree plan has enough of these students to list."))
      if (isTRUE(input$plan %in% plans()) && all(is.na(shares()$failed_pct))) {
        empty_state(paste0("No course in this plan was taken here by ", p$required$meta$min_n,
                           " or more of these students."))
      }
    })
    output$required_plot <- plotly::renderPlotly({
      req(any(!is.na(shares()$failed_pct)))
      plot_exit_required(payload(), plan())
    })
    output$required_table <- reactable::renderReactable({
      rows <- shares()
      shown <- data.frame(course = rows$subject_course, title = rows$title, took = rows$n_took,
                          never = rows$n_tried, never_pct = rows$never_pct / 100,
                          later = rows$n_failed_later, later_pct = rows$later_pct / 100, none = rows$n_none,
                          finished_took = rows$n_finished_took, finished_failed = rows$n_finished_failed,
                          finished_pct = rows$finished_pct / 100, stringsAsFactors = FALSE)
      compared <- !all(is.na(shown$finished_took))
      if (!compared) shown <- shown[, setdiff(names(shown), c("finished_took", "finished_failed", "finished_pct"))]
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, pagination = FALSE,
        # Eleven columns: narrow enough that the finishers' share is on the page.
        columns = c(list(
          course = reactable::colDef(name = "Course", minWidth = 95),
          title = reactable::colDef(name = "Title", minWidth = 160),
          took = cedar_count_coldef("Left: took it here", minWidth = 80),
          never = cedar_count_coldef("Students", minWidth = 75), never_pct = cedar_percent_coldef("Share", minWidth = 70),
          later = cedar_count_coldef("Students", minWidth = 75), later_pct = cedar_percent_coldef("Share", minWidth = 70),
          none = cedar_count_coldef("Left: no attempt here", minWidth = 80)),
          if (compared) list(
            finished_took = cedar_count_coldef("Took it here", minWidth = 80),
            finished_failed = cedar_count_coldef("Failed it at least once", minWidth = 85),
            finished_pct = cedar_percent_coldef("Share", minWidth = 70))),
        columnGroups = c(list(
          reactable::colGroup(name = "Left: failed, never passed", columns = c("never", "never_pct")),
          reactable::colGroup(name = "Left: failed, passed later", columns = c("later", "later_pct"))),
          if (compared) list(reactable::colGroup(name = "Finished",
                                                 columns = c("finished_took", "finished_failed", "finished_pct")))))
    })
    output$method_required <- renderUI({
      p <- payload(); req(has_rows(p))
      m <- p$required$meta
      tags$ul(
        tags$li(graduation_required_lead(p)),
        if (isTRUE(input$plan %in% plans())) tags$li(paste("In this plan:", graduation_plan_note(p, input$plan))),
        tags$li(graduation_credit_source_note(p)),
        tags$li(paste0("The students who left are those who left without a degree with ", who, ". A share is of ",
                       "those who took the course here: how many of them failed it, not how many of the course's ",
                       "students went on to leave, and it does not say the course is why they left.")),
        if (isTRUE(p$meta$compares_finished)) {
          tags$li(paste0("Set against them: the students in this scope who stopped at this level holding a degree, ",
                         "under the same plan in their last term, and of those who took the course here, the share ",
                         "who failed it at least once on the way. Everyone who finished got past every earned ",
                         "line. A course both groups often fail is hard for everyone; one the students who left ",
                         "failed far more often is where they got stuck."))
        } else {
          tags$li(paste0("No one is set against this group: it is counted by attempted credits, which are not held ",
                         "for students who finished."))
        },
        tags$li(paste0("A student's program is the one on their last term's record, matched to its degree plan; a ",
                       "pre-major counts under the plan it leads to, and a student with two majors under each. The ",
                       "plan is the current catalog's, not the one a student entered under.")),
        tags$li(paste0("Each course the plan names is counted by itself, a lab apart from its lecture. Took it here ",
                       "means a grade or a late withdrawal here, on any campus. Failed means at least one attempt that ",
                       "did not pass: a grade below the passing line or a late withdrawal. Never passed means no ",
                       "passing grade by the student's last term; passed later, a pass after a failed attempt.")),
        tags$li(paste0("Students with no attempt here are left out of every share and counted in the table. It is not ",
                       "the same as still required: the course may have been met by transfer or test credit, or ",
                       "before the class lists begin.")),
        tags$li(paste0("The courses most often failed and never passed come first. A share needs ", m$min_n,
                       " students who took the course here; a course under that is not drawn and shows a dash.")),
        tags$li(paste0("Choices, elective space, general education and the math and English starting courses are not ",
                       "read. A course no one had taken under the plan's number by these students' last terms shows a dash.")),
        tags$li(paste0("A plan with fewer than ", m$min_n, " such students is not listed: ", n(m$n_plans_withheld),
                       if (m$n_plans_withheld == 1L) " plan, " else " plans, ", n(m$n_students_withheld),
                       if (m$n_students_withheld == 1L) " student." else " students.")))
    })

    payload
  })
}
