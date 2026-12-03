# Dept Trends > Headcount: Leaving Without a Degree
#
# How many of a department's undergraduate majors leave without a degree, how
# far along they were, and what happens to those who reach the credits a
# degree asks for. It is the Graduation page's payload
# (build_graduation_dashboard()) for one department (graduation_dept_scope():
# its undergraduate majors on every home campus, far along at the page's
# opening line and followed from GRADUATION_DEPT_CROSSING_LINE), built by the
# same job (graduation_payload_job(), R/modules/graduation.R) and shared by
# every session.
#
# The module only lays the payload out. Dept Trends builds it behind its own
# loading overlay, while the department loads, and hands it in; the charts are
# the Graduation page's (features/graduation-dashboard.R), so the two pages
# draw one department's students alike.
#
# Exported functions:
#   graduationSummaryUI(id)
#   graduationSummaryServer(id, payload)
#   graduation_summary_payload(tables, dept_code)   the payload, for Dept Trends' load

# One department's payload: the Graduation page's shared job for
# graduation_dept_scope(), built once for every session (tables as
# graduation_payload_job() takes them). Called inside a reactive context. A
# failure is shown and gives NULL, so the rest of Dept Trends still loads.
graduation_summary_payload <- function(tables, dept_code) {
  tryCatch({
    scope <- graduation_dept_scope(dept_code)
    job <- graduation_payload_job(tables, scope$level, scope$campus, scope$line, scope$college, scope$dept_code,
                                  scope$crossing_line)
    cedar_shared_result(job$key, job$build)
  }, error = function(e) {
    showNotification(paste("Leaving Without a Degree:", conditionMessage(e)), type = "error", duration = 10)
    NULL
  })
}

graduationSummaryUI <- function(id) {
  ns <- NS(id)
  line_words <- graduation_line_words(GRADUATION_DEPT_CROSSING_LINE)
  dashboard_section(
    "Leaving Without a Degree",
    "How many of this department's undergraduate majors leave without a degree, and how far along were they?",
    method = uiOutput(ns("method")), concept = "dept-trends.leaving-without-a-degree",
    uiOutput(ns("status")),
    # Full width and stacked: at half width the term chart's newest bars,
    # each marked not final, run their marks together.
    dashboard_subsection(
      "How Far Along They Were", "Credits earned when they stopped.",
      plotly::plotlyOutput(ns("bands_plot"), height = "320px")),
    dashboard_subsection(
      "Term by Term", "The far-along students, by the last term they were enrolled.",
      plotly::plotlyOutput(ns("series_plot"), height = "320px")),
    uiOutput(ns("crossing_status")),
    dashboard_subsection(
      paste("After Reaching", tools::toTitleCase(line_words)),
      paste("Of the majors who reached the credits a bachelor's degree asks for with no degree yet, how many had",
            "a degree, were still enrolled, or were not enrolled, term by term?"),
      plotly::plotlyOutput(ns("crossing_plot"), height = "340px")),
    dashboard_subsection(
      "By Major", "The far-along students who left, by their major in their last term, beside the majors who finished.",
      reactable::reactableOutput(ns("major_table")))
  )
}

# payload   reactive: a build_graduation_dashboard() result for one department
#           (NULL when its build failed: the notification says why).
graduationSummaryServer <- function(id, payload) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    has_rows <- function(p) !is.null(p) && p$meta$n_left > 0L
    words <- function(p) graduation_line_words(p$meta$line, p$meta$basis)
    followed_from <- function(p) graduation_line_words(p$crossings$meta$line, p$crossings$meta$basis)

    output$status <- renderUI({
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_rows(p)) empty_state("No undergraduate in this department's majors has a last term that can be judged yet.")
    })
    output$bands_plot <- plotly::renderPlotly({ p <- payload(); req(has_rows(p)); plot_exit_bands(p) })
    output$series_plot <- plotly::renderPlotly({ p <- payload(); req(has_rows(p)); plot_exit_series(p) })

    output$crossing_status <- renderUI({
      p <- payload(); req(p)
      if (p$crossings$meta$n_passed == 0L) return(empty_state(graduation_crossing_lead(p$crossings)))
      if (nrow(graduation_crossing_outcomes(p$crossings)) == 0L) {
        empty_state(graduation_crossing_outcome_note(p$crossings))
      }
    })
    output$crossing_plot <- plotly::renderPlotly({
      p <- payload(); req(p, nrow(graduation_crossing_outcomes(p$crossings)) > 0L)
      plot_crossing_outcomes(p$crossings)
    })

    output$major_table <- reactable::renderReactable({
      p <- payload(); req(has_rows(p)); graduation_group_table(p$majors, p$meta$done_at, "Major", show_code = TRUE)
    })

    output$method <- renderUI({
      p <- payload(); req(p)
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
        tags$li(paste0("How far along is the registrar's total of earned credits when they stopped, transfer and ",
                       "test credit included (", n(m$n_not_recorded), " have none on record). The coloured part is ",
                       "the students with ", words(p), " or more. The newest last terms are marked not final: ",
                       "some of those students come back.")),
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
