# Dept Trends > Graduation: The Three Groups, Courses Not Yet Passed, Leaving
# Without a Degree, and The Courses Their Programs Require
#
# A department's undergraduate majors who are far along with no degree, in the
# three groups the Graduation page follows (GRADUATION_GROUPS,
# lists/aid_progress.R): how many are enrolled in each now, where the latest
# fall that can be followed had them a year later, and how many left; then the
# ones who left, term by term and by major, what the majors that far along
# still had to pass, and what happens to those who reach the credits a degree
# asks for. Between them, the department's own courses those majors have
# tried and not passed, and under Leaving, how the last term of the ones who
# left ended (build_dept_courses_not_passed(), features/dept-courses-not-passed.R).
# Last, each of the department's degree plans: how often the majors who left
# failed its courses, beside the majors who finished
# (modules/graduation-required.R).
#
# The first and last are the Graduation page's results for one department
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
#   graduationSummaryServer(id, payload, courses, course_codes, active)
#   graduation_summary_payload(tables, dept_code)   the three payloads, for Dept Trends' load

# One department's three results: the three groups (`groups`), the courses
# its majors in them have not passed (`courses`) and the Graduation page's
# payload (`summary`), each a shared job for graduation_dept_scope(), built
# once for every session (tables as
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
  if (is.null(scope)) return(list(groups = NULL, courses = NULL, summary = NULL))
  list(
    groups = shared("The Three Groups", function() {
      graduation_groups_job(tables, scope$level, scope$campus, scope$college, scope$dept_code)
    }),
    courses = shared("Courses Not Yet Passed", function() {
      graduation_courses_not_passed_job(tables, scope$level, scope$campus, scope$college, scope$dept_code)
    }),
    summary = shared("Leaving Without a Degree", function() {
      graduation_payload_job(tables, scope$level, scope$campus, scope$line, scope$college, scope$dept_code,
                             scope$crossing_line, scope$coursework_left, scope$group, required_courses = TRUE)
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
    "Courses Not Yet Passed",
    "Which of the department's courses have its majors in the three groups tried and not yet passed?",
    method = uiOutput(ns("courses_method")), concept = "dept-trends.courses-not-passed",
    uiOutput(ns("courses_status")),
    uiOutput(ns("courses_cards")),
    reactable::reactableOutput(ns("courses_table"))),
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
      "Their Last Term", "How many of the majors who left passed no course in the last term they were enrolled?",
      method = uiOutput(ns("last_term_method")),
      uiOutput(ns("last_term_card"))),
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
  ),
  graduationRequiredUI(
    ns("required"),
    paste("Of the department's majors who left in the three groups and took each course their program requires",
          "here, what share failed it, against the program's majors who finished?"),
    concept = "dept-trends.required-courses"))
}

# payload   reactive: graduation_summary_payload() for one department, or
#           NULL before one is loaded. Each part is NULL when its build failed
#           (the notification says why).
# courses, course_codes   the course dimension, for titles.
# active    reactive: TRUE while the tab holding these sections is open.
graduationSummaryServer <- function(id, payload, courses, course_codes, active) {
  moduleServer(id, function(input, output, session) {
    graduationRequiredServer("required", reactive({ req(payload()); payload()$summary }), active)
    graduationThreeGroupsServer("groups", reactive({ req(payload()); payload()$groups }), who = paste0(
      "The department's undergraduate majors: a student's primary major in the term counted (the fall enrolled, ",
      "the last term for those who left) is one of the department's, whose department the mapping files give it, ",
      "on every home campus. A student with two majors counts under the first. The Campus box above does not ",
      "apply here: it is the campus that teaches the department's courses."))
    n <- fmt_count

    # ── Courses Not Yet Passed, and Their Last Term under Leaving ──
    course_p <- reactive({ req(payload()); payload()$courses })
    has_course_rows <- function(p) !is.null(p) && (p$meta$n_now_read > 0L || p$meta$n_left_read > 0L)
    output$courses_status <- renderUI({
      p <- course_p()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_course_rows(p)) empty_state("None of this department's majors is in one of the three groups.")
    })
    output$courses_cards <- renderUI({
      p <- course_p(); req(has_course_rows(p))
      m <- p$meta
      f <- dept_courses_not_passed_findings(p)
      now_card <- if (f$now$n == 0L) {
        cedar_finding_card("Carrying a Course Not Passed", tags$p(class = "text-note", paste(
          "None of the department's majors is in the three groups in", fmt_term(m$now_term), "so far.")))
      } else {
        cedar_finding_card(
          "Carrying a Course Not Passed", scope = paste0("the ", n(f$now$n), " majors in the groups, ", fmt_term(m$now_term)),
          headline = f$now$share, caption = "have tried one of the department's courses and not passed it",
          if (nrow(f$now$meters) > 0L) cedar_meter_list(f$now$meters))
      }
      y <- f$year_later
      year_card <- cedar_finding_card(
        "Not Enrolled a Year Later",
        scope = if (!is.null(m$followed_term)) paste("the majors in the groups in", fmt_term(m$followed_term)),
        headline = if (y$compared) y$gap_figure, caption = if (y$compared) paste(y$reading, "than those carrying none"),
        if (y$compared) cedar_meter_list(y$meters)
        else tags$p(class = "text-note", if (is.null(m$followed_term)) "No fall has a year later to read yet." else paste0(
          "Too few to compare: ", n(y$n_carrying), " majors carrying one and ", n(y$n_not_carrying),
          " carrying none were followed, and each side needs ", m$min_n, ".")))
      div(class = "finding-card-row", now_card, year_card)
    })
    output$courses_table <- reactable::renderReactable({
      p <- course_p(); req(has_course_rows(p))
      listed <- p$courses
      if (nrow(listed) == 0L) {
        return(reactable::reactable(
          data.frame(Message = paste("No course is carried by", p$meta$min_list, "or more of these majors.")),
          theme = cedar_tbl_theme, compact = TRUE))
      }
      titles <- describe_courses(listed$subject_course, courses, course_codes)
      shown <- data.frame(course = listed$subject_course, campus = listed$campus,
                          title = titles$title[match(listed$subject_course, titles$subject_course)],
                          now = listed$n_now, share = listed$not_passed_pct / 100, left = listed$n_left,
                          stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 10,
        columns = list(
          course = reactable::colDef(name = "Course", minWidth = 110),
          campus = reactable::colDef(name = "Campus", minWidth = 70),
          title = reactable::colDef(name = "Title", minWidth = 200, na = "\u2014"),
          now = cedar_count_coldef("Majors carrying it now"),
          share = cedar_percent_coldef("Not passed, of the majors who took it"),
          left = cedar_count_coldef("Majors who left carrying it")))
    })
    output$courses_method <- renderUI({
      p <- course_p(); req(p)
      m <- p$meta
      tagList(cedar_definition_note("dfw"), tags$ul(
        tags$li(paste0("The department's undergraduate majors in the three groups entering ", fmt_term(m$now_term),
                       " (", n(m$n_now), " students), placed as The Three Groups above places them: by the credits ",
                       "on record entering the fall, so a student whose record cannot be read is not counted.")),
        tags$li(paste0("A course is the department's when the mapping files give its subject to the department. ",
                       "A major tried it when an attempt has a posted grade or a withdrawal after the drop deadline ",
                       "(a course dropped early was not tried), and has not passed it when no attempt before ",
                       fmt_term(m$now_term), " earned A through C or CR. A course passed on any campus is passed. A ",
                       "course being taken again this term is not passed yet.")),
        tags$li(paste("A course is counted under the campus that taught the student's latest attempt, and a student",
                      "counts once a course.")),
        tags$li(if (is.null(m$followed_term)) "No fall has a year later to read yet, so the two are not compared." else paste0(
          "Not enrolled a year later sets the majors in the groups in ", fmt_term(m$followed_term), " who carried a ",
          "course not passed against those who carried none, and counts the ones with no degree who were not ",
          "enrolled the next fall. Each side needs ", m$min_n, " majors. It shows how far apart the two were, not ",
          "what a course does: the majors carrying one may differ from the rest in other ways.")),
        tags$li(paste0("The table lists a course that ", m$min_list, " or more majors carry now, or carried into the ",
                       "last term of those who left. The share is the majors carrying it now of the majors in the ",
                       "groups who have taken it, for a course ", m$min_n, " or more have taken. Majors who left ",
                       "carrying it are the department's majors in the three groups who left without a degree (last ",
                       "terms ", fmt_term(m$first_exit_term), " to ", fmt_term(m$last_exit_term), ") who had taken it ",
                       "and not passed it before their last term.")),
        tags$li(paste("A course taken before the class lists begin, or at another institution, is not on record,",
                      "so every count is the least it could be."))))
    })
    output$last_term_card <- renderUI({
      p <- course_p(); req(p)
      f <- dept_courses_not_passed_findings(p)$last_term
      if (f$n_judged == 0L) {
        return(empty_state("None of the department's majors in the three groups who left has a last term with grades to read."))
      }
      div(class = "finding-card-row", cedar_finding_card(
        "Passed No Course", scope = paste("the", n(f$n_judged), "majors in the groups who left"),
        headline = f$share, caption = "passed none of their courses in their last term",
        if (nrow(f$meters) > 0L) cedar_meter_list(f$meters)))
    })
    output$last_term_method <- renderUI({
      p <- course_p(); req(p)
      m <- p$meta
      lt <- p$last_term
      ft <- p$followed_term_result
      not_read <- m$n_left - m$n_left_read
      tagList(cedar_definition_note("dfw"), tags$ul(
        tags$li(paste0("The department's majors in the three groups who left, as the chart above counts them, by the ",
                       "last term they were enrolled. Passed no course means every course they tried that term ended ",
                       "in a DFW. A course dropped early was not tried.")),
        tags$li(paste0("A course with no grade posted is not known, never a failure: ", n(sum(lt$n_unknown)),
                       " passed none and wait on a grade, and ", n(sum(lt$n_none_tried)), " tried no course that ",
                       "term. Neither is in a share.",
                       if (not_read > 0L) paste0(" ", n(not_read), " have a last term too recent to read.") else "")),
        if (ft$n_passed_some + ft$n_passed_none >= m$min_n) {
          tags$li(paste0("For comparison, the last row is every major in the three groups in ", fmt_term(m$followed_term),
                         ", in that term, whether or not they stayed."))
        },
        tags$li(paste0("Every last term since the class lists begin is counted together: a department has too few ",
                       "such majors in one term to read a share. A group's row needs ", m$min_n, " majors."))))
    })

    # The summary payload alone, from here on.
    summary <- reactive({ req(payload()); payload()$summary })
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
