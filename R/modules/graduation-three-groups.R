# The Three Groups: Bird's Eye > Graduation's first section, and Dept Trends >
# Headcount's for one department's majors
#
# Who is close to a degree, who has the credits for one, and who is past the
# aid limit: how many are enrolled in the latest fall, where the latest fall
# that can be followed had them a year later, and how many left. It lays out
# one build_graduation_groups() payload (features/graduation-groups.R) and
# holds no analysis. Both pages mount it, so one scope's three groups read
# alike wherever they are shown; each page builds its own payload
# (graduation_groups_job(), R/modules/graduation.R).
#
# Exported functions:
#   graduationThreeGroupsUI(id, question, concept, later_concept)
#   graduationThreeGroupsServer(id, groups, who = NULL)

# question                 the section's one plain sentence.
# concept, later_concept   the section's and its year-later subsection's
#                          paragraphs (docs/_data/concepts.yml), passed by
#                          each page as literal keys.
graduationThreeGroupsUI <- function(id, question, concept, later_concept) {
  ns <- NS(id)
  dashboard_section(
    "The Three Groups", question,
    method = uiOutput(ns("method")), concept = concept,
    uiOutput(ns("status")),
    reactable::reactableOutput(ns("table")),
    dashboard_subsection(
      "A Year Later",
      paste("A year after beginning a fall in each group, how many students had a degree, were still enrolled,",
            "or were not enrolled?"),
      method = uiOutput(ns("method_later")), concept = later_concept,
      # The section's own control: it acts at once.
      radioButtons(ns("measure"), "Show", choices = c("Students" = "count", "Share of each group" = "share"),
                   selected = "count", inline = TRUE),
      uiOutput(ns("later_status")),
      plotly::plotlyOutput(ns("later_plot"), height = "300px"),
      cedar_data_panel(reactable::reactableOutput(ns("later_table")),
                       description = "Each group: how many students were followed, and where they were a year later."))
  )
}

# groups   reactive: a build_graduation_groups() result (NULL when its build
#          failed: the notification says why).
# who      NULL, or a sentence saying whose students these are (a
#          department's majors), the method's first point.
graduationThreeGroupsServer <- function(id, groups, who = NULL) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    pct <- function(name, ...) cedar_percent_coldef(name, ...)

    # A status output says only why the figures are missing.
    output$status <- renderUI({
      if (is.null(groups())) empty_state("The figures could not be built; the notification says why.")
    })
    output$table <- reactable::renderReactable({
      g <- groups(); req(g)
      t <- graduation_groups_table(g)
      m <- g$meta
      shown <- data.frame(label = t$label, who = t$who, n_enrolled = t$n_enrolled, degree = t$degree_pct / 100,
                          enrolled = t$enrolled_pct / 100, gone = t$gone_pct / 100, n_left = t$n_left,
                          pell = t$pell_pct / 100, gpa = t$gpa_below_pct / 100, stringsAsFactors = FALSE)
      # The enrolled side is read at the bachelor's level only (the status
      # under the chart below says so): its columns are left out elsewhere.
      enrolled <- m$has_enrolled
      later <- enrolled && !is.null(m$followed_term)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, sortable = FALSE, columns = list(
        label = reactable::colDef(name = "Group", minWidth = 150),
        who = reactable::colDef(name = "Who is in it", minWidth = 250),
        n_enrolled = cedar_count_coldef("Students", show = enrolled),
        degree = pct("Awarded a degree", show = later), enrolled = pct("Still enrolled", show = later),
        gone = pct("Not enrolled", show = later),
        n_left = cedar_count_coldef("Students"),
        pell = pct("Ever Pell-eligible"), gpa = pct(paste0("GPA under ", format(m$gpa_floor, nsmall = 1)))),
        columnGroups = c(
          if (enrolled) list(reactable::colGroup(name = paste("Enrolled in", fmt_term(m$latest_term)), columns = "n_enrolled")),
          if (later) list(reactable::colGroup(name = paste0("A year later (in the group in ", fmt_term(m$followed_term), ")"),
                                              columns = c("degree", "enrolled", "gone"))),
          list(reactable::colGroup(name = paste0("Left without a degree, ", fmt_term(m$first_exit_term), " to ",
                                                 fmt_term(m$last_exit_term)),
                                   columns = c("n_left", "pell", "gpa")))))
    })
    output$method <- renderUI({
      g <- groups(); req(g)
      m <- g$meta
      tags$ul(
        if (!is.null(who)) tags$li(who),
        tags$li(paste0("A student is in one group or in none. Anyone at ", m$credit_ceiling, " attempted credits or ",
                       "more is in the third group whatever they earned, and is not in the first two. Attempted ",
                       "credits count every credit attempted, here and elsewhere, passed or not. ", m$credit_ceiling,
                       " is a general standard for aid, computed here: the data holds no record of anyone's aid, ",
                       "so this is who would no longer meet the standard, not who lost aid.")),
        if (m$has_enrolled) {
          tags$li(paste0("Enrolled: students enrolled in ", fmt_term(m$latest_term), " with no degree, placed by the ",
                         "credits they began it with, counted term by term from the class lists with the credit ",
                         "brought from elsewhere added. ", n(m$n_not_readable), " more students' credits cannot be ",
                         "read (a record that began before the class lists, or credit from elsewhere not on record ",
                         "yet), so each count is a floor. ", n(m$n_prior_degree), " who already held a degree are left out."))
        },
        tags$li(paste0("Left without a degree: students whose last enrolled term was followed by two regular terms ",
                       "with no enrollment and who hold no degree, placed by the registrar's totals when they ",
                       "stopped. ", n(m$n_left - m$n_left_in_groups), " of the ", n(m$n_left),
                       " who left are in none of the three groups: they had under ",
                       GRADUATION_GROUPS$line[[1]], " earned credits, or no total on record. They are on the Retention page.")),
        tags$li(paste0("The enrolled and the left are different counts and are not added or divided: one reads the ",
                       "class lists, the other the registrar's total, which holds credit from before the class lists begin.")),
        tags$li(paste0("Ever Pell-eligible means in any term on record. GPA is the registrar's when the student ",
                       "stopped. Each share is of the students the figure is known for, and needs ", m$exit_min_n,
                       " of them to show; a year later's shares need ", m$min_n, " students followed.")))
    })

    followed <- function(g) !is.null(g) && g$meta$has_enrolled && !is.null(g$meta$followed_term)
    has_later <- function(g) followed(g) && any(graduation_group_outcome_rows(g)$n_followed >= g$meta$min_n)
    output$later_status <- renderUI({
      g <- groups(); req(g)
      m <- g$meta
      if (!m$has_enrolled) {
        return(empty_state(paste0("The three groups are read against a bachelor's degree's credits: choose ",
                                  CEDAR_STUDENT_LEVEL_LABELS[[credits_past_degree_level()]],
                                  " as the student level to see the students enrolled.")))
      }
      if (!followed(g)) return(empty_state("No fall in this scope can be followed for a year yet."))
      if (!has_later(g)) {
        return(empty_state(paste0("No group had ", m$min_n, " or more students to follow from ",
                                  fmt_term(m$followed_term), ", too few to draw. The counts are in the fold below.")))
      }
      # Some groups drawn, some not: say which are missing from the chart.
      o <- graduation_group_outcome_rows(g)
      short <- o$label[o$n_followed < m$min_n]
      if (length(short) > 0L) {
        empty_state(paste0(paste(short, collapse = " and "), " had fewer than ", m$min_n, " students to follow from ",
                           fmt_term(m$followed_term), ", too few to draw. The counts are in the fold below."))
      }
    })
    output$later_plot <- plotly::renderPlotly({
      g <- groups(); req(has_later(g)); plot_group_outcomes(g, input$measure %||% "count")
    })
    # The counts are shown whenever a fall was followed; a share needs the guard's students.
    output$later_table <- reactable::renderReactable({
      g <- groups(); req(followed(g))
      o <- graduation_group_outcome_rows(g)
      shown <- data.frame(group = o$label, n = o$n_followed, n_degree = o$n_degree, degree = o$degree_pct / 100,
                          n_enrolled = o$n_enrolled, enrolled = o$enrolled_pct / 100, n_gone = o$n_gone,
                          gone = o$gone_pct / 100, stringsAsFactors = FALSE)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, sortable = FALSE, columns = list(
        group = reactable::colDef(name = paste("Group entering", fmt_term(g$meta$followed_term)), minWidth = 190),
        n = cedar_count_coldef("Students followed"),
        n_degree = cedar_count_coldef("Students"), degree = pct("Share"),
        n_enrolled = cedar_count_coldef("Students"), enrolled = pct("Share"),
        n_gone = cedar_count_coldef("Students"), gone = pct("Share")),
        columnGroups = list(
          reactable::colGroup(name = GRADUATION_OUTCOMES[["degree"]], columns = c("n_degree", "degree")),
          reactable::colGroup(name = GRADUATION_OUTCOMES[["enrolled"]], columns = c("n_enrolled", "enrolled")),
          reactable::colGroup(name = GRADUATION_OUTCOMES[["gone"]], columns = c("n_gone", "gone"))))
    })
    output$method_later <- renderUI({
      g <- groups(); req(followed(g))
      m <- g$meta
      tags$ul(
        tags$li(paste0("Every student who began ", fmt_term(m$followed_term), " in a group with no degree, and where ",
                       "they were the next fall: awarded a degree by then, enrolled that fall at this university ",
                       "at any level, or neither.")),
        tags$li("A student who finished at another institution is not known to have, and counts as not enrolled."),
        tags$li(paste0("This is the latest fall that can be followed: the fall after it is settled and its degrees ",
                       "are posted (through ", fmt_term(m$degree_edge), "). A group with fewer than ", m$min_n,
                       " students followed is not drawn and has no share.")),
        tags$li(paste0("Of that fall's students with no degree, ", n(m$n_followed_placed), " could be placed by their ",
                       "credits and ", n(m$n_followed_not_readable), " could not (a record that began before the class ",
                       "lists, or credit from elsewhere not on record). Those students are not in the bars.")),
        tags$li(paste0("Earlier falls are not drawn beside it. A record that began before the class lists cannot be ",
                       "read, so in the early falls the only students this far along whose credits can be read had ",
                       "just arrived with most of their credit. A line of falls would move because more records can ",
                       "be read, not because more students finished.")))
    })
  })
}
