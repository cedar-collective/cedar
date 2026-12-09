# Bird's Eye > Graduation > Has the Credits > What Took Them Past It (nested in modules/graduation-past.R)
#
# A program at a time: what did the quarter of its recent graduates who
# finished with the most credits take more often than its other graduates?
# Two cards (how far apart the two groups finished, and how many of those who
# finished with the most also finished a second major), then the courses.
#
# The module holds no analysis: it lays out the `past_total` part of the
# Has the Credits payload (build_credits_past_degree(), which calls
# get_past_total_courses()), through past_total_programs() and
# past_total_view() (features/credits-past-degree.R).
#
# Exported functions:
#   graduationPastTotalUI(id)
#   graduationPastTotalServer(id, payload, dims, courses, course_codes)

graduationPastTotalUI <- function(id) {
  ns <- NS(id)
  dashboard_section(
    "What Took Them Past It",
    "In a program, what did the graduates who finished with the most credits take more often than its other graduates?",
    method = uiOutput(ns("method")), concept = "graduation.past-total-courses",
    fluidRow(column(5, selectInput(ns("program"), "Program", choices = NULL))),
    uiOutput(ns("status")),
    uiOutput(ns("cards")),
    reactable::reactableOutput(ns("table"))
  )
}

# payload       reactive: the Has the Credits payload, NULL when it failed.
# dims          the dimension tables, to name the programs.
# courses, course_codes   the course dimension, for titles.
graduationPastTotalServer <- function(id, payload, dims, courses, course_codes) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    whole <- function(x) sprintf("%.0f", x)
    read_any <- function(p) !is.null(p) && nrow(p$past_total$majors) > 0L

    # The programs read, the one with the most graduates read first; a program
    # still read is kept across a new scope.
    observeEvent(payload(), {
      p <- payload(); req(read_any(p))
      progs <- past_total_programs(p, dims)
      held <- isolate(input$program)
      updateSelectInput(session, "program", choices = stats::setNames(
        progs$code, paste0(progs$label, " (", progs$code, "), ", n(progs$n_read), " graduates")),
        selected = if (!is.null(held) && held %in% progs$code) held else progs$code[[1]])
    })
    view <- reactive({
      p <- payload(); req(read_any(p))
      chosen <- input$program
      req(chosen, chosen %in% p$past_total$majors$major_code)
      past_total_view(p, chosen)
    })

    # A status output says only why the figures are missing.
    output$status <- renderUI({
      p <- payload(); req(p)
      if (!read_any(p)) empty_state("No program in this scope has enough recent graduates whose whole record can be read.")
    })

    output$cards <- renderUI({
      v <- view()
      g <- v$program
      div(class = "finding-card-row",
          cedar_finding_card(
            "Credits at graduation", scope = "graduates with one major",
            headline = whole(g$median_top_one - g$median_rest_one),
            caption = paste0("more credits for the middle of the ", n(g$n_top_one), " who finished with the most: ",
                             whole(g$median_top_one), " against ", whole(g$median_rest_one), " for its other ",
                             n(g$n_rest_one))),
          cedar_finding_card(
            "A second major", scope = paste("the", n(g$n_top), "who finished with the most"),
            headline = n(g$n_top_two_majors),
            caption = paste0("also finished a second major; ", n(g$n_rest_two_majors), " of its other ",
                             n(g$n_rest), " graduates did"),
            cedar_segment_figure(tibble::tibble(
              n = c(g$n_top_two_majors, g$n_top_one), tone = c("info", "muted"),
              label = c("A second major", "One major"), detail = NA_character_),
              shares = TRUE, description = paste0(n(g$n_top_two_majors), " of the ", n(g$n_top),
                                                  " graduates who finished with the most also finished a second major."))))
    })

    output$table <- reactable::renderReactable({
      v <- view()
      listed <- v$courses
      if (nrow(listed) == 0L) {
        return(reactable::reactable(data.frame(Message = "No course was taken more often by enough of them to list."),
                                    theme = cedar_tbl_theme, compact = TRUE))
      }
      titles <- describe_courses(listed$subject_course, courses, course_codes)
      shown <- data.frame(course = listed$subject_course,
                          title = titles$title[match(listed$subject_course, titles$subject_course)],
                          campus = listed$campus, n_top = listed$n_top, top = listed$top_share,
                          rest = listed$rest_share, gap = listed$gap_pts, before = listed$n_before,
                          own = ifelse(listed$own_dept, "Yes", NA_character_), stringsAsFactors = FALSE)
      reactable::reactable(
        shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, searchable = TRUE, defaultPageSize = 10,
        columns = list(
          course = reactable::colDef(name = "Course", minWidth = 110),
          title = reactable::colDef(name = "Title", minWidth = 220, na = "—"),
          campus = reactable::colDef(name = "Campus"),
          n_top = cedar_count_coldef("Took it"),
          top = cedar_percent_coldef("Of those who finished with the most"),
          rest = cedar_percent_coldef("Of its other graduates"),
          gap = reactable::colDef(name = "Difference (points)", align = "right",
                                  format = reactable::colFormat(digits = 1)),
          before = cedar_count_coldef("Of them, before the program"),
          own = reactable::colDef(name = "The program's department", na = "—")))
    })

    output$method <- renderUI({
      p <- payload(); req(p)
      m <- p$past_total$meta
      g <- p$graduates$meta
      chosen <- if (read_any(p) && !is.null(input$program)) p$past_total$majors[p$past_total$majors$major_code == input$program, ]
      tags$ul(
        tags$li(paste0("Graduates are those awarded a bachelor's degree in the latest ", length(g$recent_terms),
                       " degree terms, as in By Program, whose whole undergraduate record is in the class lists and ",
                       "who brought fewer than ", m$max_brought, " credits from other institutions: the class lists ",
                       "then hold nearly everything they took. Of the ", n(m$n_graduates), " graduates in this scope, ",
                       n(m$n_read), " are read; ", n(m$n_not_readable), " studied here before the records begin, ",
                       n(m$n_brought_more), " brought ", m$max_brought, " or more, and ", n(m$n_brought_unknown),
                       " have no credit brought on record. A graduate who started before the records begin is not ",
                       "read, so slower finishers are fewer here than among all the program's graduates.")),
        tags$li(paste0("Those who finished with the most are the quarter of a program's graduates read with the most ",
                       "credits on their degree record",
                       if (!is.null(chosen) && nrow(chosen) == 1L) paste0(" (", whole(chosen$credits_from),
                                                                          " or more in this program)"),
                       ". Every graduate of a program had the same total to reach, so they are the ones who went ",
                       "furthest past it.")),
        tags$li(paste0("A graduate with a second major is counted in the cards. The courses compare the graduates ",
                       "with one major, so a second major's own courses do not fill the list.")),
        tags$li(paste0("A course counts once a graduate, however often they took it, if they finished it or withdrew ",
                       "late before their degree; a course dropped early does not. Courses are listed by the campus ",
                       "that taught them, when ", m$min_n, " of those who finished with the most took it there and a ",
                       "larger share of them than of the others; the largest difference first.")),
        tags$li(paste0("Of them, before the program counts those who took the course before the first term the ",
                       "program, or a pre-major leading to it, was their major. The program's department marks a ",
                       "course in the department the graduates' major belongs to.")),
        tags$li(paste0("A program needs ", m$min_n, " graduates with one major among those who finished with the ",
                       "most; ", n(m$n_majors_small), " more programs have too few.")),
        tags$li(paste0("What a graduate took is not what they were required to take, and a course taken more often ",
                       "is not shown to be why they finished with more: the data holds registrations, not degree audits.")))
    })
  })
}
