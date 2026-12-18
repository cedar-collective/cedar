# Bird's Eye > Graduation: one group's tab (nested in modules/graduation.R, once a group)
#
# The page follows three groups of students who are far along with no degree
# (GRADUATION_GROUPS, lists/aid_progress.R), and each has a tab with the same
# sections: the students who left in it, term by term and by college,
# department and major; and the students who reached the credits the group
# begins at, and what happened to them. The courses each program requires are
# read for a department, on Dept Trends > Graduation
# (modules/graduation-required.R). Where its students are a year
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
      cedar_method_notes(
        start = paste0("This tab is about the students with ", who, "."),
        count = c(
          paste0("Each student is in one of the page's three groups at most. Anyone who has attempted ", m$credit_ceiling,
                 " credits or more is in ", GRADUATION_GROUPS$label[GRADUATION_GROUPS$group == "limit"],
                 ", however many they earned."),
          paste0(n(m$n_far), " students left without a degree while in this group, with a last term between ",
                 fmt_term(m$first_exit_term), " and ", fmt_term(m$last_exit_term), ". That is out of ", n(m$n_left),
                 " students who left without a degree at any point.")),
        caution = paste0(
          "The tab uses two credit totals, and never mixes them in one rate. Students who left are placed by the registrar's ",
          "total when they stopped, which includes credit from before our registration records begin. Students we follow ",
          "after they reached the group's credits are placed by the credits we can add up term by term."),
        statistics = "graduation#three-groups")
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
      cedar_method_notes(
        start = paste0("We start with every student who was once enrolled here, and find the last term each was enrolled in, ",
                       "at any level. Their level, campus and college are the ones they had that term."),
        count = c(
          paste0("A student left if they were not enrolled in the next two falls or springs after that term, and have been ",
                 "awarded no degree of any kind. We skip summer. A degree they have applied for but not received does not count."),
          paste0("Each bar is the number whose last term it was and who left with ", who, ". Point to a term to see everyone who left after it."),
          paste0("Credits are the totals on the registrar's record when the student stopped, including transfer and test ",
                 "credit. For ", n(m$n_last_term_added), " students that record was made before the last term's grades were ",
                 "in, so we add the credits they completed in that term.")),
        compare = paste0("Compare a term with the same term a year earlier. More students stop after a spring than after a ",
                         "fall, and few stop after a summer."),
        left_out = paste0(n(m$n_not_recorded), " students have no credit total on record and are in no group."),
        caution = c(graduation_later_return_note(m),
                    "If a student finished at another institution, we have no record of it, and they count here as having left."),
        statistics = "graduation#leaving")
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
      cedar_method_notes(
        start = c(
          paste0("We start with the ", n(m$n_far), " students who left with ", who, "."),
          paste0("We group them by the main major on record in their last term, and by that major's department and college. ",
                 "Students with no major on record, or with a major that belongs to no department, are under \"No department ",
                 "on record\". It has no share, because it is not a department.")),
        count = if (isTRUE(m$compares_finished)) c(
          paste0("For each college, department and major we also count the students who finished: those whose last term at ",
                 "this level was there, over the same terms, and who have a degree."),
          "Share who left is the number who left divided by the two together. We use a share so that large programs are not at the top only because they are large.",
          "A student who finished and went on to another level here, such as graduate school, is counted where they finished this level.",
          paste0("The columns on the right describe the students who left: how many had a GPA under ", format(m$gpa_floor, nsmall = 1),
                 ", how many had ever been eligible for a Pell grant, and what share of them that is.")
        ) else c(
          paste0("We count the students who left, and list the largest groups first. We do not compare them with students who ",
                 "finished, because we have no attempted total for students who finished."),
          paste0("The columns on the right describe the students who left: how many had a GPA under ", format(m$gpa_floor, nsmall = 1),
                 ", how many had ever been eligible for a Pell grant, and what share of them that is.")),
        left_out = c(
          if (isTRUE(m$compares_finished)) paste0(
            "A share needs at least ", m$min_n, " students, counting those who left and those who finished. A pre-major has no ",
            "share, because it does not award a degree."),
          paste0("Departments and majors with fewer than ", m$min_list, " of these students are not named. We add them ",
                 "together: ", n(m$n_departments_pooled), " departments as \"all other departments\" and ",
                 n(m$n_majors_pooled), " majors as \"all other majors\"."),
          paste0("GPA is the registrar's GPA when the student stopped. A student with no GPA on record is not counted as under ",
                 format(m$gpa_floor, nsmall = 1), ".")),
        statistics = "graduation#share-who-left")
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
      cedar_method_notes(
        start = c(
          paste0("We start with the students who reached ", words, " with no degree yet. That is the first term they finished ",
                 "with at least that many. We count them under the level, campus and college they had that term."),
          lead),
        count = c(
          paste0("We add up credits term by term from the registration records",
                 if (attempted) ", counting every course attempted" else ", counting every course passed for credit",
                 ", and add the credit the student brought from elsewhere: transfer, test and dual credit."),
          if (attempted) paste0("\"Attempted here, not completed\" is credit for courses the student failed, left incomplete ",
                                "or repeated. Courses they withdrew from are not included, though the university counts them as ",
                                "attempted. The three parts are averages and add up to the average total.")
          else "The two parts are averages and add up to the average total.",
          "Then we follow each student. In each later fall and spring we check whether they had a degree, were enrolled, or were not enrolled."),
        left_out = c(
          paste0("We cannot see when some students reached this number: ", n(m$n_not_readable), " started before our records ",
                 "begin or have no record yet of credit from elsewhere, and ", n(m$n_already_past), " already had that many ",
                 "in their first term on record. We also leave out ", n(m$n_prior_degree), " who already had a degree."),
          paste0("A later term counts only the students whose later term is already complete in our records, so each bar is ",
                 "out of a different number of students. Point to a bar to see it. A bar with fewer than ",
                 GRADUATION_CROSSING_MIN_N, " students is not drawn.")),
        caution = c(
          "Students we follow here may move into another of the page's groups later.",
          if (attempted) paste0(words, " is a common limit for financial aid. We have no records of anyone's aid, so this does ",
                                "not show who lost it."),
          paste0("We do not show how many students reach this number each term as a trend. It would rise only because our ",
                 "records cover more students' full histories each year.")),
        current = paste0("Students who reached it through ", fmt_term(m$edge), " are included. Registration records are complete through ",
                         fmt_term(m$settled_edge), ", and degrees are recorded through ", fmt_term(m$degree_edge), "."),
        statistics = "graduation#reaching-the-line")
    })

    payload
  })
}
