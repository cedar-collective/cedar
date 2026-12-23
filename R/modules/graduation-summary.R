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
    paste("Term by term, how many of this department's undergraduate majors are close to a degree, have the",
          "credits for one, or are past the aid limit?"),
    concept = "dept-trends.three-groups"),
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
        if (y$compared) cedar_meter_list(y$meters),
        if (y$compared) cedar_card_note(y$chance),
        if (!y$compared) tags$p(class = "text-note", if (is.null(m$followed_term)) "No fall has a year later to read yet." else paste0(
          "Too few to compare: ", n(y$n_carrying), " majors carrying one and ", n(y$n_not_carrying),
          " carrying none were followed, and each side needs ", m$min_n, ".")))
      cedar_card_row(now_card, year_card)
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
      cedar_method_notes(
        start = paste0("We start with the department's undergraduate majors who are in one of the three groups at the beginning of ",
                       fmt_term(m$now_term), " (", n(m$n_now), " students), and their grades in the department's own courses."),
        count = c(
          "A major has a course not yet passed if they tried it and have never passed it. Trying it means getting a grade or withdrawing after the drop deadline. Passing means A through C, or CR, on any campus. A course dropped early was not tried.",
          "A course they are taking again this term still counts as not passed.",
          "Each student counts once for a course, under the campus that taught their latest try.",
          paste0("The share in the table is the majors who have not passed the course, out of the majors in the groups who have taken ",
                 "it. Majors who left are the department's majors in the three groups whose last term was between ",
                 fmt_term(m$first_exit_term), " and ", fmt_term(m$last_exit_term), " and who had not passed the course by then.")),
        compare = if (is.null(m$followed_term)) "We do not yet have a fall we can follow for a full year, so the two groups are not compared." else c(
          paste0("For \"not enrolled a year later\" we take the majors in the groups in ", fmt_term(m$followed_term),
                 ". We compare those who had a course not yet passed with those who had none, and count how many were not ",
                 "enrolled the next fall and had no degree. Each side needs at least ", m$min_n, " majors."),
          paste(cedar_gap_chance_note(), "A department's numbers are small, so the range is often wide.")),
        left_out = c(
          paste0("A course is listed when at least ", m$min_list, " majors have not passed it now, or had not passed it when they left. ",
                 "A share needs at least ", m$min_n, " majors who took it."),
          "Students whose credits we cannot add up are in none of the three groups."),
        caution = c(
          "Courses taken before our records begin, or at another institution, are not in our data, so some of these students may have met the requirement another way.",
          "The students with a course not yet passed may differ from the others in many ways. The comparison does not show that the course is why they left."),
        statistics = "graduation#courses-not-passed")
    })
    output$last_term_card <- renderUI({
      p <- course_p(); req(p)
      f <- dept_courses_not_passed_findings(p)$last_term
      if (f$n_judged == 0L) {
        return(empty_state("None of the department's majors in the three groups who left has a last term with grades to read."))
      }
      cedar_card_row(cedar_finding_card(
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
      cedar_method_notes(
        start = "We start with the department's majors in the three groups who left without a degree, the same students as the chart above, and the grades from the last term they were enrolled.",
        count = c(
          "A student passed no course if every course they tried that term ended in a D, an F or a withdrawal (DFW). A course dropped early was not tried.",
          "We add together every last term in our records. In any one term a department has too few of these students for a share to mean much."),
        compare = if (ft$n_passed_some + ft$n_passed_none >= m$min_n) paste0(
          "The last row is for comparison. It is every major in the three groups in ", fmt_term(m$followed_term), ", whether or not they stayed."),
        left_out = c(
          paste0("If a grade is missing we do not guess. ", n(sum(lt$n_unknown)), " students passed none so far and are waiting on a grade, and ",
                 n(sum(lt$n_none_tried)), " tried no course that term. Neither is in a share.",
                 if (not_read > 0L) paste0(" ", n(not_read), " left too recently for their grades to be in.") else ""),
          paste0("A row needs at least ", m$min_n, " majors.")),
        statistics = "graduation#courses-not-passed")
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
      cedar_card_row(
          cedar_finding_card(
            "Courses still to pass", scope = who, headline = middle(f$median_courses),
            caption = paste0("more courses for the middle student, and ", middle(f$median_credits), " credits"),
            cedar_segment_figure(coursework_left_kind_parts(left), shares = TRUE, description = paste(
              "The", n(m$n_courses), "courses these majors passed here after reaching", reached, "by kind."))),
          cedar_finding_card(
            "Terms still to go", scope = who, headline = middle(f$median_terms),
            caption = "more semesters for the middle student",
            cedar_segment_figure(coursework_left_term_parts(left), shares = TRUE, description = paste(
              "These majors by the falls and springs they enrolled in after reaching", reached, "to the degree."))),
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
      cedar_method_notes(
        start = c(
          "We start with undergraduates whose main major belonged to this department, on every home campus. A student with two majors counts under the first. The Campus box above does not change this section: it chooses the campus that teaches the department's courses.",
          paste0("A student left if they were not enrolled in the two falls or springs after their last term and have no degree of any kind. ",
                 n(m$n_far), " of the ", n(m$n_left), " majors who left had ", graduation_far_words(m), ". The Retention page covers the rest.")),
        count = c(
          "We place students who left by the credit total on the registrar's record when they stopped, including transfer and test credit.",
          if (!is.null(p$left)) {
            l <- p$left$meta
            reached <- graduation_line_words(l$line, l$basis)
            c(paste0("What was left describes majors who finished. We take the department's majors who reached ", reached,
                     " with no degree yet, early enough to have had ", l$follow_terms, " more falls and springs (", n(l$n_followed),
                     " students). Of those, ", n(l$n_finished), " were awarded a degree in that time. We count the courses ",
                     "they passed here between reaching it and the degree."),
              paste0("Each course goes in the first group that fits: the major's department, then the department of a minor or second ",
                     "major, then the Gen Ed list, then anything else. The middle student is the median: half passed more, and half fewer."))
          },
          paste0("After reaching follows every major who reached ", followed_from(p), " with no degree yet (", n(x$n_passed),
                 " students), under the major they had that term, whether or not they left."),
          "By Major compares the students who left with those who finished in the same major over the same terms. Share who left is the number who left divided by the two together. The columns on the right describe the students who left."),
        left_out = c(
          paste0(n(m$n_not_judged), " majors were enrolled too recently to tell whether they have left. Most are still here. ",
                 n(m$n_not_recorded), " who left have no credit total on record."),
          if (!is.null(p$left)) paste0("What was left does not describe the ", n(p$left$meta$n_not_finished), " who took longer or left, or the ",
                                       n(p$left$meta$n_too_recent), " who reached those credits more recently. A course is listed when at least ",
                                       p$left$meta$min_n, " of the majors passed it."),
          paste0("We can follow students only if their whole record is in our data. ", n(x$n_not_readable), " are left out for that ",
                 "reason. A bar needs at least ", GRADUATION_CROSSING_MIN_N, " students."),
          paste0("By Major names a major with at least ", m$min_list, " of these students and adds the rest together. A share needs at least ",
                 m$min_n, ", and a pre-major has none because it does not award a degree.")),
        caution = c(
          "The newest bars are marked not final, because some of those students will come back.",
          if (!is.null(p$left)) "What was left shows what these students passed. It does not check what each one still needed, and a minor may require courses from other departments. Credit earned elsewhere in those terms is not listed.",
          "If a student finished at another institution, we have no record of it, and they count here as having left."),
        current = tagList(
          tags$p(paste0("Registration records are complete through ", fmt_term(m$edge), ", and degrees are recorded through ", fmt_term(m$degree_edge), ".")),
          tags$p("The same counts for every college and major are on ", tags$a("Bird's Eye > Graduation", href = "?tab=graduation"), ".")),
        statistics = "graduation#department-view")
    })
  })
}
