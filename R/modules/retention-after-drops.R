# Bird's Eye > Retention: After Dropping a Class
#
# A section of the Retention page (modules/retention-dashboard.R), as a module
# of its own inside it: of the students who dropped one or two full-term
# classes and kept another, did those who then took a later class (a
# second-half class after the drop; an intersession class after a fall;
# summer classes after a spring) come back the next term more often than
# those who did not, as they are and among students alike?
#
# The module holds no analysis: it reads the page's term type, level, home
# campuses and colleges (`scope`), calls get_return_after_drops()
# (cones/return-after-drops.R) through its job, and lays out what
# features/return-after-drops-view.R makes of it. Its result is shared by
# every session and built ahead for the page's opening scope
# (retention_preload_jobs()).
#
# Exported functions:
#   retentionAfterDropsUI(id)
#   retentionAfterDropsServer(id, tables, scope, shared)
#   retention_after_drops_job(tables, scope)

# The section. Each term type offers two later classes; the second one's
# heading is the server's (an intersession class in the fall, summer classes
# in the spring).
retentionAfterDropsUI <- function(id) {
  ns <- NS(id)
  later <- function(i) {
    dashboard_subsection(
      tags$span(id = ns(paste0("heading_", i)), class = "shiny-text-output",
                if (i == 1L) RETURN_AFTER_DROP_HEADINGS[["second_half"]] else RETURN_AFTER_DROP_HEADINGS[["intersession"]]),
      tags$p(class = "cedar-dashboard-subsection-description", textOutput(ns(paste0("question_", i)), inline = TRUE)),
      uiOutput(ns(paste0("status_", i))),
      # One figure beside the chart: the gap among students alike.
      div(class = "trend-row trend-row--takeaway",
          uiOutput(ns(paste0("card_", i))),
          plotly::plotlyOutput(ns(paste0("plot_", i)), height = "340px")),
      cedar_data_panel(
        reactable::reactableOutput(ns(paste0("terms_", i))),
        reactable::reactableOutput(ns(paste0("counts_", i))),
        reactable::reactableOutput(ns(paste0("steps_", i))),
        description = paste("Each term's rates among students alike, as drawn, and everyone's rates as they are; the",
                            "same terms by how many classes were dropped; and each step of matching, with what it keeps.")))
  }
  dashboard_section(
    "After Dropping a Class",
    "Of students who dropped one or two classes and kept another, did those who then took a later class come back more often?",
    method = uiOutput(ns("method")), concept = "retention.after-drops",
    radioButtons(ns("kind"), "Students who", choices = RETURN_AFTER_DROP_KIND_CHOICES,
                 selected = unname(RETURN_AFTER_DROP_KIND_CHOICES[[1]]), inline = TRUE),
    uiOutput(ns("status")),
    # Shown once there is a result to draw: a scope with no student, or one
    # that could not be read, has the status line alone.
    conditionalPanel("output.has_result", ns = ns, later(1L), later(2L)),
    info_panel(
      "Coming back goes with taking another class; this does not show the class is why", tone = "warning",
      tags$p("A student who signs up for another class has usually already decided to stay, and differs from one who ",
             "does not in ways the records hold (standing, grades, credits) and ways they do not (money, work, plans). ",
             "Matching students alike narrows the first kind of difference, never the second."))
  )
}

# ── Shared result, as a job ──────────────────────────────────────────────────

# The section's one result for a scope: a key and a build, read by the
# server below and by the page's preload. `tables` holds student_terms,
# attempts, registrations, sections, degrees, edges and dims (whose
# accelerated online programs are left out); `scope` is
# retention_page_scope().
retention_after_drops_job <- function(tables, scope) {
  missing <- setdiff(c("student_terms", "attempts", "registrations", "sections", "degrees", "edges", "dims"),
                     names(tables))
  if (length(missing)) {
    stop("[retention-after-drops.R] After Dropping a Class needs ", paste(missing, collapse = ", "), call. = FALSE)
  }
  list(key = list("retention_after_drops", scope$term_type, scope$level, scope$campus, scope$college),
       build = function() get_return_after_drops(
         tables$attempts, tables$registrations, tables$sections, tables$student_terms, CEDAR_SECTION_FORMATS,
         list(term_type = scope$term_type, student_level = scope$level, campus = scope$campus, college = scope$college,
              data_edges = tables$edges, leave_out_majors = accelerated_online_codes(tables$dims)),
         degrees = tables$degrees))
}

# ── Server ───────────────────────────────────────────────────────────────────

# tables  retention_after_drops_job()'s tables.
# scope   reactive: the page's retention_page_scope(); it waits (req()) while
#         the page is not open.
# shared  function(job, what): the page's reader of a shared result, behind its
#         overlay, telling the reader of a caught error.
retentionAfterDropsServer <- function(id, tables, scope, shared) {
  moduleServer(id, function(input, output, session) {
    # What was read: NULL when it could not be, and for a scope with no
    # student a result that says so (return_after_drops_none, ISSUES I153).
    read <- reactive({ sc <- scope(); req(sc); shared(retention_after_drops_job(tables, sc), "After Dropping a Class") })
    # The result every output below draws: NULL when there is none to draw.
    result <- reactive({ r <- read(); if (inherits(r, "return_after_drops_none")) NULL else r })
    kind <- reactive({ req(input$kind %in% RETURN_AFTER_DROP_KIND_CHOICES); input$kind })

    output$status <- renderUI({
      r <- read()
      if (is.null(r)) return(empty_state("After Dropping a Class could not be read for these choices; the notification says why."))
      if (inherits(r, "return_after_drops_none")) empty_state(return_after_drops_none_words(r))
    })
    output$has_result <- reactive(!is.null(result()))
    outputOptions(output, "has_result", suspendWhenHidden = FALSE)
    output$method <- renderUI({
      r <- result(); req(r)
      do.call(cedar_method_notes, return_after_drops_method_notes(r))
    })

    pct_col <- function(name, ...) {
      reactable::colDef(name = name, align = "right", na = "\u2014", format = reactable::colFormat(digits = 1, suffix = "%"), ...)
    }
    count_col <- function(name) reactable::colDef(name = name, align = "right", format = reactable::colFormat(separators = TRUE))
    term_col <- reactable::colDef(name = "Term", minWidth = 110, cell = function(value) fmt_term(value))

    lapply(1:2, function(i) {
      option <- reactive({ r <- result(); req(r, length(r$meta$options) >= i); r$meta$options[[i]] })
      output[[paste0("heading_", i)]] <- renderText(RETURN_AFTER_DROP_HEADINGS[[option()]])
      output[[paste0("question_", i)]] <- renderText(return_after_drops_question(option()))
      rows <- reactive(prepare_return_after_drops_plot_data(result(), kind(), option()))
      output[[paste0("status_", i)]] <- renderUI({
        r <- result(); req(r)
        if (nrow(rows()) == 0L) empty_state("No term in these choices has enough of these students to show.")
      })
      output[[paste0("card_", i)]] <- renderUI({
        r <- result(); req(r, nrow(rows()) > 0L)
        cedar_takeaway(return_after_drops_takeaway(r, kind(), option()),
                       absent = "No term has enough students alike on both sides to set them against each other.")
      })
      output[[paste0("plot_", i)]] <- plotly::renderPlotly({
        r <- result(); req(r, nrow(rows()) > 0L)
        plotly::layout(plot_rate_lines(rows(), "Came back the next fall or spring"),
                       yaxis = list(range = return_after_drops_range(r, option())))
      })
      output[[paste0("terms_", i)]] <- reactable::renderReactable({
        r <- result(); req(r)
        shown <- return_after_drops_term_table(r, kind(), option()); req(nrow(shown) > 0L)
        # Each gap's ± goes in the gap's own cell.
        like_chance <- shown$like_chance
        chance <- shown$chance
        shown$like_beyond <- shown$beyond <- shown$like_chance <- shown$chance <- NULL
        reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, columns = list(
          term = term_col, matched_pct = pct_col("Took one"), like_pct = pct_col("Students like them"),
          like_gap = cedar_points_coldef("Gap, in points", chance = like_chance),
          took_n = count_col("Took one"), took_pct = pct_col("Came back"),
          did_not_n = count_col("Did not"), did_not_pct = pct_col("Came back"),
          gap = cedar_points_coldef("Gap, in points", chance = chance)),
          columnGroups = list(
            reactable::colGroup(name = "Among students alike, as drawn", columns = c("matched_pct", "like_pct", "like_gap")),
            reactable::colGroup(name = "Everyone, as they are", columns = c("took_n", "took_pct", "did_not_n", "did_not_pct", "gap"))))
      })
      output[[paste0("counts_", i)]] <- reactable::renderReactable({
        r <- result(); req(r)
        shown <- return_after_drops_count_table(r, kind(), option()); req(nrow(shown) > 0L)
        reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, columns = list(
          term = term_col, dropped = reactable::colDef(name = "Classes dropped", minWidth = 110),
          took_n = count_col("Students"), took_pct = pct_col("Came back"),
          did_not_n = count_col("Students"), did_not_pct = pct_col("Came back")),
          columnGroups = list(
            reactable::colGroup(name = "Took one", columns = c("took_n", "took_pct")),
            reactable::colGroup(name = "Did not take one", columns = c("did_not_n", "did_not_pct"))))
      })
      output[[paste0("steps_", i)]] <- reactable::renderReactable({
        r <- result(); req(r)
        shown <- return_after_drops_steps(r, kind(), option()); req(nrow(shown) > 0L)
        shown$step <- NULL
        reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, columns = list(
          label = reactable::colDef(name = "Matched on", minWidth = 220),
          kept = reactable::colDef(name = "Took one, kept", minWidth = 120),
          matched_pct = pct_col("Took one"), like_pct = pct_col("Students like them"),
          gap = reactable::colDef(name = "Gap, in points", align = "right"),
          gpa_entering = reactable::colDef(name = RETURN_AFTER_DROP_MEASURE_LABELS[["gpa_entering"]], align = "right"),
          first_term = reactable::colDef(name = RETURN_AFTER_DROP_MEASURE_LABELS[["first_term"]], align = "right"),
          credits_kept = reactable::colDef(name = RETURN_AFTER_DROP_MEASURE_LABELS[["credits_kept"]], align = "right")),
          columnGroups = list(
            reactable::colGroup(name = "Came back", columns = c("matched_pct", "like_pct", "gap")),
            reactable::colGroup(name = "Took one / students like them",
                                columns = c("gpa_entering", "first_term", "credits_kept"))))
      })
    })
  })
}
