# The Three Groups: Bird's Eye > Graduation's first section, and Dept Trends >
# Graduation's for one department's majors
#
# Who is close to a degree, who has the credits for one, and who is past the
# aid limit: how many students are enrolled in each, term by term, a line a
# group, with the students who are in a group and cannot be put in one drawn
# beside them. One figure stands beside the chart: the students in the three
# groups in the latest term, and each group's part of them. It lays out one
# build_graduation_groups() payload (features/graduation-groups.R) and holds
# no analysis. Both pages mount it, so one scope's three groups read alike
# wherever they are shown; each page builds its own payload
# (graduation_groups_job(), R/modules/graduation.R).
#
# Exported functions:
#   graduationThreeGroupsUI(id, question, concept)
#   graduationThreeGroupsServer(id, groups, who = NULL)

# question   the section's one plain sentence.
# concept    the section's paragraph (docs/_data/concepts.yml), passed by each
#            page as a literal key.
graduationThreeGroupsUI <- function(id, question, concept) {
  ns <- NS(id)
  dashboard_section(
    "The Three Groups", question,
    method = uiOutput(ns("method")), concept = concept,
    uiOutput(ns("status")),
    # The section's own control: it acts at once. One term type at a time: a
    # fall and the spring after it are not two steps of one line.
    radioButtons(ns("term_type"), "Term type", inline = TRUE,
                 choices = stats::setNames(names(GRADUATION_SERIES_TERM_TYPES), GRADUATION_SERIES_TERM_TYPES),
                 selected = names(GRADUATION_SERIES_TERM_TYPES)[[1]]),
    div(class = "trend-row trend-row--takeaway", uiOutput(ns("latest")),
        plotly::plotlyOutput(ns("plot"), height = "380px")),
    cedar_data_panel(
      reactable::reactableOutput(ns("table")),
      description = "Each term's students in each group, and the students who could not be placed or were left out."),
    info_panel(
      "Part of each line's rise is records that can now be read", tone = "warning",
      p(paste("A student whose record here began before the class lists cannot be placed in a group. As those",
              "students finish or leave, the students who take their place can be placed, so a group's line rises",
              "for that reason as well as because more students are this far along.")),
      p(paste("Set a group's rise against the fall of the dotted line: students who are in one of the groups and",
              "could not be placed. For the same reason no trend is named beside a line, and no group is given as",
              "a share of a term's students."))))
}

# groups   reactive: a build_graduation_groups() result (NULL when its build
#          failed: the notification says why).
# who      NULL, or a sentence saying whose students these are (a
#          department's majors), the method's first point.
graduationThreeGroupsServer <- function(id, groups, who = NULL) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count

    # The term type drawn: the control's, when the payload has a term of it.
    drawn_type <- reactive({
      g <- groups(); req(g)
      types <- unname(graduation_group_series_types(g))
      req(length(types) > 0L, input$term_type %in% types)
      input$term_type
    })
    lines <- reactive(prepare_group_series_plot_data(groups(), drawn_type()))

    # A status output says only why the figures are missing.
    output$status <- renderUI({
      g <- groups()
      if (is.null(g)) return(empty_state("The figures could not be built; the notification says why."))
      if (!g$meta$has_enrolled) {
        return(empty_state(paste0("The three groups are read against a bachelor's degree's credits: choose ",
                                  CEDAR_STUDENT_LEVEL_LABELS[[credits_past_degree_level()]],
                                  " as the student level to see the students enrolled.")))
      }
      types <- unname(graduation_group_series_types(g))
      if (length(types) == 0L) return(empty_state("No term in this scope has students enrolled to place."))
      if (!is.null(input$term_type) && !input$term_type %in% types) {
        empty_state(paste0("No ", tolower(GRADUATION_SERIES_TERM_TYPES[[input$term_type]]),
                           " term in this scope can be drawn yet."))
      }
    })
    output$latest <- renderUI({
      cedar_takeaway(graduation_group_series_takeaway(groups(), drawn_type()),
                     absent = "No term of this type has students in a group.")
    })
    output$plot <- plotly::renderPlotly({
      # One scale whichever term type is drawn: the switch moves the lines only.
      plotly::layout(plot_rate_lines(lines(), "Students enrolled, no degree", y = "n", percent = FALSE),
                     yaxis = list(range = graduation_group_series_range(groups())))
    })
    output$table <- reactable::renderReactable({
      t <- graduation_group_series_table(groups(), drawn_type())
      near <- GRADUATION_GROUPS$line[[1]]
      shown <- data.frame(term = vapply(t$term, fmt_term, character(1)), t[GRADUATION_GROUPS$group],
                          far = t$n_unplaced_far, under = t$n_unplaced_under, unknown = t$n_credit_unknown,
                          degree = t$n_prior_degree, stringsAsFactors = FALSE)
      group_cols <- stats::setNames(lapply(GRADUATION_GROUPS$label, cedar_count_coldef), GRADUATION_GROUPS$group)
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, sortable = FALSE, columns = c(
        list(term = reactable::colDef(name = "Term", minWidth = 110)), group_cols,
        list(far = cedar_count_coldef(paste(GRADUATION_UNPLACED_LABEL, "(the dotted line)"), minWidth = 130),
             under = cedar_count_coldef(paste("Under", near, "credits on record"), minWidth = 130),
             unknown = cedar_count_coldef("Credit from elsewhere not on record yet", minWidth = 130),
             degree = cedar_count_coldef("Already held a degree"))),
        columnGroups = list(
          reactable::colGroup(name = "Placed in a group", columns = GRADUATION_GROUPS$group),
          reactable::colGroup(name = "Record began before the class lists", columns = c("far", "under")),
          reactable::colGroup(name = "Left out", columns = c("unknown", "degree"))))
    })
    output$method <- renderUI({
      g <- groups(); req(g)
      m <- g$meta
      enrolled <- m$has_enrolled && nrow(g$series_terms) > 0L
      now <- if (enrolled) g$series_terms[g$series_terms$term %in% m$latest_term, , drop = FALSE]
      tags$ul(
        if (!is.null(who)) tags$li(who),
        tags$li(paste0("A student is in one group or in none. Anyone at ", m$credit_ceiling, " attempted credits or ",
                       "more is in the third group whatever they earned, and is not in the first two. Attempted ",
                       "credits count every credit attempted, here and elsewhere, passed or not. ", m$credit_ceiling,
                       " is a general standard for aid, computed here: the data holds no record of anyone's aid, ",
                       "so this is who would no longer meet the standard, not who lost aid.")),
        if (enrolled) tagList(
          tags$li(paste0("Each point is the students enrolled that term with no degree, placed by the credits they ",
                         "began it with: counted term by term from the class lists, with the credit brought from ",
                         "elsewhere added. A fall and a spring are drawn apart, each against its own earlier terms.")),
          tags$li(paste0("A student whose record here began before the class lists do (", fmt_term(m$records_begin),
                         ") is in no group: what they earned before then cannot be read. ", GRADUATION_UNPLACED_LABEL,
                         " counts those of them who already have ", GRADUATION_GROUPS$line[[1]], " earned credits ",
                         "or more on the part of the record that can be read. They are in one of the three groups ",
                         "for certain, and which cannot be said, so each group's count is a floor. The others, ",
                         "under ", GRADUATION_GROUPS$line[[1]], " on what can be read, are counted in the table ",
                         "behind the chart: some of them are far along too.")),
          tags$li(paste0("The lines begin ", m$series_years, " years after the class lists do. Before then most ",
                         "students this far along could not be placed, and a group held mainly students who had ",
                         "just arrived with most of their credit.")),
          if (NROW(now) == 1L) tags$li(paste0(
            "In ", fmt_term(m$latest_term), ", ", n(now$n_credit_unknown), " more students have nothing on record ",
            "yet of credit brought from elsewhere, most of them new that term. A transfer student among them ",
            "who brought enough credit joins a group once it is recorded. ", n(now$n_prior_degree),
            " students who already held a degree are left out."))),
        tags$li(paste0("Left without a degree, in the sections below: students whose last enrolled term was followed ",
                       "by two regular terms with no enrollment and who hold no degree, placed by the registrar's ",
                       "totals when they stopped. ", n(m$n_left - m$n_left_in_groups), " of the ", n(m$n_left),
                       " who left are in none of the three groups: they had under ", GRADUATION_GROUPS$line[[1]],
                       " earned credits, or no total on record. They are on the Retention page.")),
        tags$li(paste0("The enrolled and the left are different counts and are not added or divided: one reads the ",
                       "class lists, the other the registrar's total, which holds credit from before the class lists begin.")))
    })
  })
}
