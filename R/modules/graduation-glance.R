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
      cedar_method_notes(
        start = "We start with the students in each of the three groups. Each bar is one group in one fall. The tabs below show the same numbers in more detail.",
        count = c(
          paste0("On the credits from here alone: of the students in the group in ", fmt_term(m$latest_term), ", the share who ",
                 "would be in it if we counted only credits from this university. The others are in the group because of ",
                 "credit they brought from other institutions, by transfer, test or dual credit."),
          if (is.null(m$course_term)) "We have no fall with grades yet for the courses they took." else paste0(
            "Courses in their own major's department: of all the courses the group's students took in ", fmt_term(m$course_term),
            ", the latest fall with grades, the share taught by the department of the student's own major."),
          if (is.null(m$followed_term)) "We do not yet have a fall we can follow for a full year." else paste0(
            "Not enrolled a year later: of the students in the group at the start of ", fmt_term(m$followed_term),
            ", the share who were not enrolled the next fall and had no degree.")),
        left_out = paste0("A bar needs at least ", m$min_n, " students. ", n(m$n_not_readable), " students enrolled that fall are ",
                          "not counted, because we cannot add up their credits. They started before our records begin, or their ",
                          "credit from elsewhere is not recorded yet."),
        caution = c(
          "Majors also require courses that other departments teach. The second bar does not count them, so it is lower than the share of courses that count toward the major.",
          "If a student finished at another institution, we have no record of it, and they count as not enrolled.",
          "We show one fall and no trend. Each year our records cover more students' full histories, and the shares would change for that reason alone."),
        statistics = "graduation#credit-sources")
    })
  })
}
