# Bird's Eye > Graduation: How the Three Groups Differ (nested in modules/graduation.R)
#
# Each group's tab reads its own students: where their credits came from,
# what they took, and where they were a year later. This section, above the
# tabs, sets the three groups against each other on those three findings, a
# card a finding and a bar a group, so the differences can be seen without
# opening a tab. The tabs hold the detail.
#
# The module holds no analysis: it lays out past_degree_group_glance()
# (features/credits-past-degree.R) over the scope's build_credits_past_degree()
# payload, the one the tabs read (graduation_past_job(),
# modules/graduation-past.R: built once for the scope, shared by every
# session, and built ahead for the scope the page opens on).
#
# Exported functions:
#   graduationGlanceUI(id)
#   graduationGlanceServer(id, tables, shown, active, overlay)

graduationGlanceUI <- function(id) {
  ns <- NS(id)
  dashboard_section(
    "How the Three Groups Differ",
    "How do the three groups differ in where their credits came from, what they take, and who was gone a year later?",
    method = uiOutput(ns("method")), concept = "graduation.groups-differ",
    uiOutput(ns("cards"))
  )
}

# tables    the Graduation page's tables (GRADUATION_TABLES).
# shown     reactive: the scope the page shows (cedar_shown_scope()).
# active    reactive: TRUE while the Graduation page is open.
# overlay   the Graduation page's loading overlay, by its full id.
graduationGlanceServer <- function(id, tables, shown, active, overlay) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    level <- credits_past_degree_level()
    at_level <- reactive({ s <- shown(); req(s, s$level); identical(as.character(s$level), level) })
    payload <- .graduation_past_payload(session, tables, shown, active, overlay, at_level)

    # One finding: a bar a group, the groups with a share to show.
    card <- function(title, scope, rows, share, text) {
      rows <- rows[!is.na(rows[[share]]), , drop = FALSE]
      if (nrow(rows) == 0L) return(NULL)
      cedar_finding_card(title, scope = scope,
                         cedar_meter_list(tibble::tibble(label = rows$label, share = rows[[share]], text = text(rows))))
    }

    output$cards <- renderUI({
      s <- shown(); req(s, s$level)
      if (!isTRUE(at_level())) {
        return(empty_state(paste("Read for", tolower(CEDAR_STUDENT_LEVEL_LABELS[[level]]),
                                 "students only, the level a bachelor's degree is earned at.")))
      }
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      g <- past_degree_group_glance(p)
      m <- p$meta
      cards <- list(
        card("In the group on the credits from here alone",
             paste("students enrolled in", fmt_term(m$latest_term)), g, "here_alone_share",
             function(r) paste0(n(r$n_here_alone), " of ", n(r$n), " students · brought ",
                                sprintf("%.0f", r$mean_brought), " credits on average")),
        if (!is.null(m$course_term)) card(
          "Courses in their own major's department",
          paste("the courses each group took in", fmt_term(m$course_term)), g, "own_dept_share",
          function(r) paste0(n(r$n_own_dept), " of ", n(r$n_courses), " courses")),
        if (!is.null(m$followed_term)) card(
          "Not enrolled a year later, with no degree",
          paste("the students in each group in", fmt_term(m$followed_term)), g, "gone_share",
          function(r) paste0(n(r$n_gone), " of ", n(r$n_followed), " students · ",
                             scales::percent(r$degree_share, accuracy = 0.1), " had a degree")))
      cards <- Filter(Negate(is.null), cards)
      if (length(cards) == 0L) {
        return(empty_state("No group in this scope has enough students with credits that can be read."))
      }
      div(class = "finding-card-row", cards)
    })

    output$method <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      tags$ul(
        tags$li(paste0("Each bar is one of the three groups, read as its own tab reads it; the tabs hold the detail ",
                       "(Where Their Credits Came From, What They Took).")),
        tags$li(paste0("On the credits from here alone: of the students enrolled in ", fmt_term(m$latest_term),
                       " in the group, those who would be in it counting only the credits earned at this university ",
                       "(attempted here, for the group past the aid limit). The others are in the group only because ",
                       "of credit they brought. Credit brought is earned at other institutions: transfer, test and ",
                       "dual credit.")),
        tags$li(if (is.null(m$course_term)) "No fall with posted grades can be read for the courses taken." else paste0(
          "Courses in their own major's department: of every course the group's students took in ",
          fmt_term(m$course_term), ", the latest fall with posted grades, those taught by the department of the ",
          "student's own major. A required course another department teaches is not among them, so this is a floor ",
          "under the courses that count toward the major.")),
        tags$li(if (is.null(m$followed_term)) "No fall can be followed for a year yet." else paste0(
          "Not enrolled a year later: the students who began ", fmt_term(m$followed_term), " in the group, the latest ",
          "fall whose next fall is settled with its degrees posted. A student who finished elsewhere is not known ",
          "to have and counts as not enrolled.")),
        tags$li(paste0("A bar needs ", m$min_n, " students. Not counted, because their credits cannot be read: ",
                       n(m$n_not_readable), " students enrolled that fall whose record began before the class lists ",
                       "or whose credit from elsewhere is not on record yet.")),
        tags$li("One fall each, so no line is drawn: the students whose credits can be read change from fall to fall, and a share over the falls would move for that reason alone."))
    })
  })
}
