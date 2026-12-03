# Dept Trends > Headcount: The Three Groups, and Leaving Without a Degree
#
# A department's undergraduate majors who are far along with no degree, in the
# three groups the Graduation page follows (GRADUATION_GROUPS,
# lists/aid_progress.R): how many are enrolled in each now, where the latest
# fall that can be followed had them a year later, and how many left; then the
# ones who left, term by term and by major, what the majors that far along
# still had to pass, and what happens to those who reach the credits a degree
# asks for.
#
# Both are the Graduation page's results for one department
# (graduation_dept_scope(): its undergraduate majors on every home campus, far
# along when in any of the three groups, with what was left at the first
# group's line (features/coursework-left.R), and followed from
# GRADUATION_DEPT_CROSSING_LINE), built by the same jobs
# (graduation_groups_job() and graduation_payload_job(), R/modules/graduation.R)
# and shared by every session. The three groups are laid out by the module
# Bird's Eye > Graduation opens with (modules/graduation-three-groups.R), so
# the two pages draw one department's students alike.
#
# The module only lays the payloads out. Dept Trends builds them behind its
# own loading overlay, while the department loads, and hands them in.
#
# Exported functions:
#   graduationSummaryUI(id)
#   graduationSummaryServer(id, payload, courses, course_codes)
#   graduation_summary_payload(tables, dept_code)   both payloads, for Dept Trends' load

# One department's two results: the three groups (`groups`) and the
# Graduation page's payload (`summary`), each the page's shared job for
# graduation_dept_scope(), built once for every session (tables as
# graduation_payload_job() takes them). Called inside a reactive context. A
# failure is shown and gives NULL for that part, so the rest of Dept Trends
# still loads.
graduation_summary_payload <- function(tables, dept_code) {
  shared <- function(what, job) {
    tryCatch({
      j <- job()
      cedar_shared_result(j$key, j$build)
    }, error = function(e) {
      showNotification(paste0(what, ": ", conditionMessage(e)), type = "error", duration = 10)
      NULL
    })
  }
  scope <- tryCatch(graduation_dept_scope(dept_code), error = function(e) {
    showNotification(paste("Far along with no degree:", conditionMessage(e)), type = "error", duration = 10)
    NULL
  })
  if (is.null(scope)) return(list(groups = NULL, summary = NULL))
  list(
    groups = shared("The Three Groups", function() {
      graduation_groups_job(tables, scope$level, scope$campus, scope$college, scope$dept_code)
    }),
    summary = shared("Leaving Without a Degree", function() {
      graduation_payload_job(tables, scope$level, scope$campus, scope$line, scope$college, scope$dept_code,
                             scope$crossing_line, scope$coursework_left, scope$group)
    }))
}

graduationSummaryUI <- function(id) {
  ns <- NS(id)
  line_words <- graduation_line_words(GRADUATION_DEPT_CROSSING_LINE)
  far_words <- graduation_line_words(GRADUATION_GROUPS$line[[1]])
  tagList(
  graduationThreeGroupsUI(
    ns("groups"),
    paste("Of this department's undergraduate majors who are far along with no degree, how many are close to a",
          "degree, how many have the credits for one, and how many are past the aid limit?"),
    concept = "dept-trends.three-groups", later_concept = "dept-trends.groups-year-later"),
  dashboard_section(
    "Leaving Without a Degree",
    paste("How many of this department's majors in the three groups leave without a degree, from which majors,",
          "and what do majors that far along still have to pass?"),
    method = uiOutput(ns("method")), concept = "dept-trends.leaving-without-a-degree",
    uiOutput(ns("status")),
    # Full width: at half width the term chart's newest bars, each marked not
    # final, run their marks together.
    dashboard_subsection(
      "Term by Term", "The department's majors in the three groups who left, by the last term they were enrolled.",
      plotly::plotlyOutput(ns("series_plot"), height = "320px")),
    dashboard_subsection(
      paste("What Was Left at", tools::toTitleCase(far_words)),
      paste("What did the majors who reached it and went on to a degree still pass here before they finished:",
            "how many courses, of which kinds, and which ones?"),
      uiOutput(ns("left_status")),
      uiOutput(ns("left_cards")),
      reactable::reactableOutput(ns("left_courses"))),
    uiOutput(ns("crossing_status")),
    dashboard_subsection(
      paste("After Reaching", tools::toTitleCase(line_words)),
      paste("Of the majors who reached the credits a bachelor's degree asks for with no degree yet, how many had",
            "a degree, were still enrolled, or were not enrolled, term by term?"),
      plotly::plotlyOutput(ns("crossing_plot"), height = "340px")),
    dashboard_subsection(
      "By Major", "The students in the three groups who left, by their major in their last term, beside the majors who finished.",
      reactable::reactableOutput(ns("major_table")))
  ))
}

# payload   reactive: graduation_summary_payload() for one department, or
#           NULL before one is loaded. Each part is NULL when its build failed
#           (the notification says why).
# courses, course_codes   the course dimension, for titles.
graduationSummaryServer <- function(id, payload, courses, course_codes) {
  moduleServer(id, function(input, output, session) {
    graduationThreeGroupsServer("groups", reactive({ req(payload()); payload()$groups }), who = paste0(
      "The department's undergraduate majors: a student's primary major in the term counted (the fall enrolled, ",
      "the last term for those who left) is one of the department's, whose department the mapping files give it, ",
      "on every home campus. A student with two majors counts under the first. The Campus box above does not ",
      "apply here: it is the campus that teaches the department's courses."))
    # The summary payload alone, from here on.
    summary <- reactive({ req(payload()); payload()$summary })
    n <- fmt_count
    has_left <- function(p) !is.null(p) && coursework_left_ready(p$left)
    has_rows <- function(p) !is.null(p) && p$meta$n_left > 0L
    # Some of those who left were in one of the three groups.
    has_far <- function(p) has_rows(p) && p$meta$n_far > 0L
    followed_from <- function(p) graduation_line_words(p$crossings$meta$line, p$crossings$meta$basis)

    output$status <- renderUI({
      p <- summary()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_rows(p)) empty_state("No undergraduate in this department's majors has a last term that can be judged yet.")
      else if (p$meta$n_far == 0L) empty_state("None of this department's majors who left was in one of the three groups.")
    })
    output$series_plot <- plotly::renderPlotly({ p <- summary(); req(has_far(p)); plot_exit_series(p) })

    output$left_status <- renderUI({
      p <- summary(); req(p)
      why <- coursework_left_status(p$left)
      if (!is.null(why)) empty_state(why)
    })
    output$left_cards <- renderUI({
      p <- summary(); req(has_left(p))
      left <- p$left
      m <- left$meta
      f <- coursework_left_facts(left)
      reached <- graduation_line_words(m$line, m$basis)
      who <- paste("the", n(f$n_finished), "majors who finished")
      # The middle student's count is whole or a half: shown as it is.
      middle <- function(x) format(x, big.mark = ",")
      div(class = "finding-card-row",
          cedar_finding_card(
            "Courses still to pass", scope = who, headline = middle(f$median_courses),
            caption = paste0("more courses for the middle student, and ", middle(f$median_credits), " credits"),
            cedar_segment_figure(coursework_left_kind_parts(left), shares = TRUE, description = paste(
              "The", n(m$n_courses), "courses these majors passed here after reaching", reached, "by kind."))),
          cedar_finding_card(
            "Terms still to go", scope = who, headline = middle(f$median_terms),
            caption = "more regular terms for the middle student",
            cedar_segment_figure(coursework_left_term_parts(left), shares = TRUE, description = paste(
              "These majors by the regular terms they enrolled in after reaching", reached, "to the degree."))),
          cedar_finding_card(
            "A minor or a second major", scope = who, headline = sprintf("%.1f%%", f$field_pct),
            caption = "had one on record between reaching it and the degree",
            cedar_segment_figure(coursework_left_field_parts(left), shares = TRUE, description = paste(
              n(f$n_with_field), "of these", n(f$n_finished), "majors had a minor or a second major."))))
    })
    output$left_courses <- reactable::renderReactable({
      p <- summary(); req(has_left(p))
      listed <- coursework_left_course_rows(p$left)
      if (nrow(listed) == 0L) {
        return(reactable::reactable(data.frame(Message = "No course was passed by enough of these majors to list."),
                                    theme = cedar_tbl_theme, compact = TRUE))
      }
      titles <- describe_courses(listed$subject_course, courses, course_codes)
      shown <- data.frame(course = listed$subject_course,
                          title = titles$title[match(listed$subject_course, titles$subject_course)],
                          n = listed$n_students, share = listed$share_pct / 100, field = listed$n_for_field,
                          stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 10,
        columns = list(
          course = reactable::colDef(name = "Course", minWidth = 110),
          title = reactable::colDef(name = "Title", minWidth = 220, na = "\u2014"),
          n = cedar_count_coldef("Majors who still passed it"),
          share = cedar_percent_coldef("Of the majors who finished"),
          field = cedar_count_coldef("Of them, in their minor's or second major's department")))
    })

    output$crossing_status <- renderUI({
      p <- summary(); req(p)
      if (p$crossings$meta$n_passed == 0L) return(empty_state(graduation_crossing_lead(p$crossings)))
      if (nrow(graduation_crossing_outcomes(p$crossings)) == 0L) {
        empty_state(graduation_crossing_outcome_note(p$crossings))
      }
    })
    output$crossing_plot <- plotly::renderPlotly({
      p <- summary(); req(p, nrow(graduation_crossing_outcomes(p$crossings)) > 0L)
      plot_crossing_outcomes(p$crossings)
    })

    output$major_table <- reactable::renderReactable({
      p <- summary(); req(has_far(p))
      graduation_group_table(p$majors, p$meta$done_at, "Major", show_code = TRUE, gpa_floor = p$meta$gpa_floor)
    })

    output$method <- renderUI({
      p <- summary(); req(p)
      m <- p$meta
      x <- p$crossings$meta
      tags$ul(
        tags$li(paste0("Undergraduates whose primary major was one of this department's in the term in question, on ",
                       "every home campus: a major's department is the one the mapping files give it. A student with ",
                       "two majors counts under the first. The Campus box above does not apply here: it is the ",
                       "campus that teaches the department's courses.")),
        tags$li(paste0("A student left when the two regular terms after their last term passed with no enrollment ",
                       "(summer is not a step) and they hold no degree of any kind. Enrollment is settled through ",
                       fmt_term(m$edge), " and degrees are posted through ", fmt_term(m$degree_edge), "; ",
                       n(m$n_not_judged), " of the department's majors have a last term too recent to judge, ",
                       "everyone still enrolled among them.")),
        tags$li(paste0("The group a student who left was in is read from the registrar's totals when they ",
                       "stopped, transfer and test credit included (", n(m$n_not_recorded), " have no earned total ",
                       "on record): ", n(m$n_far), " of the ", n(m$n_left), " who left had ", graduation_far_words(m),
                       ". The rest are on the Retention page. The newest last terms are marked not final: some of ",
                       "those students come back.")),
        if (!is.null(p$left)) {
          l <- p$left$meta
          reached <- graduation_line_words(l$line, l$basis)
          tags$li(paste0(
            "What was left starts from the department's majors who reached ", reached, " with no degree yet, ",
            "counted term by term from the class lists as the chart under it counts its students (", n(l$n_starts),
            " can be read, ", n(l$n_not_readable), " cannot). The ", n(l$n_followed), " who reached it early ",
            "enough to have had ", l$follow_terms, " regular terms to finish are followed, and the ",
            n(l$n_finished), " awarded a degree in that time are the majors described. The ", n(l$n_not_finished),
            " who took longer or left are not described, and neither are the ", n(l$n_too_recent),
            " who reached it more recently. A course is one passed here in a term after the term they reached ",
            reached, ", to the term of the degree, counted once. It is sorted by its department: the major's ",
            "first, then the department of a minor or a second major the student had on record in those terms, then ",
            "the Gen Ed list. A minor may ask for another department's course, which counts under anything ",
            "else, so this is what they passed, not an audit of what each still owed. Credit earned somewhere ",
            "else in those terms has no course on record. The middle student is the one with as many of ",
            "these majors above as below, on each count. A course is listed when ", l$min_n, " or more of ",
            "them passed it; the last column is blank for the major's own courses."))
        },
        tags$li(paste0("After reaching the line starts from every one of the department's majors who reached ",
                       followed_from(p), " with no degree yet (", n(x$n_passed), " students), counted under their ",
                       "major in that term, and follows them. ", DEGREE_CREDITS, " credits is what a bachelor's ",
                       "degree asks for, so these are the majors who had the credits and not the degree; a program ",
                       "may ask for more. Earned credits are counted term by term from the class lists, ",
                       "so only students whose whole record is there can be followed (", n(x$n_not_readable),
                       " cannot). A bar with fewer than ", GRADUATION_CROSSING_MIN_N, " students is not drawn.")),
        tags$li(paste0("By Major names a major with ", m$min_list, " or more such students; the rest are counted ",
                       "together as all other majors. Finished with a degree is the majors whose last undergraduate ",
                       "term was in the same major and who hold a degree, over the same terms; Share who left is ",
                       "the students who left as a share of both, for a major with ", m$min_n, " of them or more ",
                       "(a pre-major awards no degree and has none). The three columns to the right give a count of ",
                       "the students who left and its share of them.")),
        tags$li("Every college and major, the other credit lines, where the far-along students stood against the ",
                "general standards for aid, and the courses their programs require are on ",
                tags$a("Bird's Eye > Graduation", href = "?tab=graduation"), "."))
    })
  })
}
