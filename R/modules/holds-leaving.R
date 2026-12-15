# Bird's Eye > Holds > At a Glance, At Registration, Holds and Leaving, and
# By Office
#
# Of the students who could come back next term, what stood between them and
# registering on the day the next term's registration opened (At
# Registration), and did those with a hold that stops registering come back
# less often (Holds and Leaving)? At a Glance, the tab the page opens on,
# watches three of those answers term by term, a row each: a topic's latest
# figures beside its line. The three tabs, and the By Office section on
# Codes and Offices, read one payload, build_holds_leaving()
# (features/holds-leaving.R), shaped for the page by
# features/holds-leaving-view.R. The module holds no analysis.
#
# The payload is the same for every session and takes about 20 seconds, so it
# is built ahead when the app starts (holds_leaving_preload_jobs(), called
# from global.R) and shared (cedar_shared_result()). It is a nested module of
# holdsServer(), which shows its scope on the page's bar.
#
# Exported functions:
#   holdsGlanceTab(id), holdsRegistrationTab(id), holdsLeavingTab(id)   the three nav panels
#   holdsOfficeSection(id)                          By Office, on Codes and Offices
#   holds_leaving_job(tables, level), holds_leaving_preload_jobs(tables)
#   holdsLeavingServer(id, tables, active)          returns the payload reactive

# The switch's choices: its labels as names, the term types as values.
.holds_term_type_choices <- stats::setNames(names(HOLDS_LEAVING_TERM_TYPES), HOLDS_LEAVING_TERM_TYPES)

holdsGlanceTab <- function(id) {
  ns <- NS(id)
  # A topic's row: the one figure it finds beside its lines, the terms folded under.
  row <- function(topic, table_holds) {
    tagList(
      div(class = "trend-row trend-row--takeaway", uiOutput(ns(paste0("glance_", topic, "_cards"))),
          plotly::plotlyOutput(ns(paste0("glance_", topic, "_plot")), height = "340px")),
      cedar_data_panel(reactable::reactableOutput(ns(paste0("glance_", topic, "_table"))), description = table_holds))
  }
  nav_panel(
    "At a Glance", value = "glance",
    # The status and the switch sit inside the header, so the first section
    # still follows it (cedar-custom.css closes the gap only for a section
    # right after a header). The switch is every row's.
    tagAppendChildren(
      subtab_header(
        "At a Glance",
        "Term by term: how many students did a hold stand in front of, how late did they register, and how often did they come back?",
        method = uiOutput(ns("method_glance")), concept = "holds.glance"),
      uiOutput(ns("glance_status")),
      radioButtons(ns("glance_type"), NULL, choices = .holds_term_type_choices, inline = TRUE)),
    dashboard_section(
      "Held When Registration Opened",
      "Of each term's students who could come back, how many had a hold in front of them the day the next term's registration opened?",
      method = uiOutput(ns("method_glance_held")),
      row("held", "Each term's students with each kind of hold, of the students who could come back.")),
    dashboard_section(
      "Registering Late",
      paste0("Of those who came back, how many first registered in the ", CEDAR_REGISTRATION_LAST_DAYS,
             " days before their first class, or once it had begun?"),
      method = uiOutput(ns("method_glance_late")),
      row("late", "Each term's students who registered late, of those who came back with a registration date, and the gap to students with no hold.")),
    dashboard_section(
      "Coming Back",
      "How often did students with a hold that stops registering come back the next term, against students alike in GPA and credits with no hold?",
      method = uiOutput(ns("method_glance_back")),
      row("back", "Each term's students who came back, the rate of students alike with no hold, and the gap between them.")))
}

holdsRegistrationTab <- function(id) {
  ns <- NS(id)
  nav_panel(
    "At Registration", value = "registration",
    # The status sits inside the header, so the first section still follows it
    # (cedar-custom.css closes the gap only for a section right after a header).
    tagAppendChild(subtab_header(
      "At Registration",
      "When the next term's registration opened, what stood between students and registering, and how soon did they register?",
      method = uiOutput(ns("method_registration")), concept = "holds.registration"),
      uiOutput(ns("registration_status"))),
    dashboard_section(
      "When Registration Opens",
      "Each term's students who could come back, by what was in force the day registration opened.",
      method = uiOutput(ns("method_opening")), concept = "holds.opening-day",
      radioButtons(ns("opening_type"), NULL, choices = .holds_term_type_choices, inline = TRUE),
      plotly::plotlyOutput(ns("opening_plot"), height = "380px"),
      cedar_data_panel(reactable::reactableOutput(ns("opening_table")), description = "Each term's shares.")),
    dashboard_section(
      "When They Registered",
      "When the students who came back first registered, by what was in force the day registration opened.",
      method = uiOutput(ns("method_registered")), concept = "holds.when-registered",
      uiOutput(ns("registered_cards")),
      cedar_data_panel(reactable::reactableOutput(ns("registered_table")), title = "Data behind the figures",
                       description = "Every group's counts, and its median days from the opening day."),
      dashboard_subsection(
        "When the Hold Ended",
        "When the hold in front of them ended, against the same two days.",
        method = uiOutput(ns("method_ended")),
        uiOutput(ns("ended_cards"))),
      dashboard_subsection(
        "Did They Register When It Ended?",
        "How soon after the hold ended they registered, for those who registered early and those who registered late.",
        method = uiOutput(ns("method_followed")),
        reactable::reactableOutput(ns("followed_table")))),
    dashboard_section(
      "Registering Late and the Term's Grades",
      "The share of their graded courses that ended in a D, F or W in the term they registered for.",
      method = uiOutput(ns("method_late")), concept = "holds.late-grades",
      radioButtons(ns("late_gpa"), NULL, choices = holds_late_gpa_choices(), inline = TRUE),
      uiOutput(ns("late_status")),
      plotly::plotlyOutput(ns("late_plot"), height = "400px"),
      cedar_data_panel(reactable::reactableOutput(ns("late_table")),
                       description = "Each bar's students and courses, and the group's average GPA coming in.")))
}

holdsLeavingTab <- function(id) {
  ns <- NS(id)
  nav_panel(
    "Holds and Leaving", value = "leaving",
    # The status sits inside the header, so the first section still follows it
    # (cedar-custom.css closes the gap only for a section right after a header).
    tagAppendChild(subtab_header(
      "Holds and Leaving",
      "Did students with a hold that stops registering come back the next term less often?",
      method = uiOutput(ns("method_leaving")), concept = "holds.leaving"),
      uiOutput(ns("leaving_status"))),
    dashboard_section(
      "Among Students Alike in GPA and Credits",
      "How often students with a hold came back the next term, against students with no hold who entered the term with the same GPA and credits.",
      method = uiOutput(ns("method_alike")), concept = "holds.alike",
      uiOutput(ns("alike_cards")),
      dashboard_subsection(
        "Band by Band",
        "Is the gap the same for students at every GPA and number of credits, or wider for some?",
        method = uiOutput(ns("method_bands")), concept = "holds.band-by-band",
        uiOutput(ns("band_plot_ui")),
        cedar_data_panel(reactable::reactableOutput(ns("band_table")),
                         description = "Each row's students and how many came back, group by group.")),
      dashboard_subsection(
        "Every Student Who Could Come Back",
        "How often each group came back the next term, before any comparison.",
        uiOutput(ns("overall_meters")))),
    dashboard_section(
      "Term by Term",
      "Each group's return rate, one term type at a time.",
      method = uiOutput(ns("method_terms")), concept = "holds.term-by-term",
      radioButtons(ns("return_type"), NULL, choices = .holds_term_type_choices, inline = TRUE),
      plotly::plotlyOutput(ns("return_plot"), height = "380px"),
      cedar_data_panel(reactable::reactableOutput(ns("return_table")),
                       reactable::reactableOutput(ns("trend_table")),
                       description = "How many in each group came back, term by term, and each line's fitted trend.")),
    dashboard_section(
      "By Code",
      "How often the students each code was in force on came back the next term, and for a code that stops registering, how many registered before it ended.",
      method = uiOutput(ns("method_codes_back")),
      reactable::reactableOutput(ns("codes_back"))),
    dashboard_section(
      "Who Withdrew From Every Course",
      "How often students who withdrew from every course that term came back the next term, and whether a hold on them began before they withdrew or after. They are counted here and in no other number on this tab or At Registration.",
      method = uiOutput(ns("method_withdrew")), concept = "holds.withdrew-all",
      reactable::reactableOutput(ns("withdrew_table"))))
}

# The offices whose holds were in force on an opening day: Codes and Offices
# holds it (holdsUI()), and holdsLeavingServer() fills it from the payload.
holdsOfficeSection <- function(id) {
  ns <- NS(id)
  dashboard_section(
    "By Office",
    "The offices whose holds were in force the day registration opened: how many students each stood in front of, and how many of them came back the next term.",
    method = uiOutput(ns("method_office")), concept = "holds.offices",
    reactable::reactableOutput(ns("office_table")))
}

# ── Shared result ────────────────────────────────────────────────────────────
#
# tables   named list: student_terms, holds (NULL without the report), codes,
#          terms, degrees, registrations, programs, sections, attempts, edges.

HOLDS_LEAVING_TABLES <- c("student_terms", "codes", "terms", "degrees", "registrations", "programs", "sections",
                          "attempts", "edges")

# The payload for one student level, as the page and the preload ask for it.
holds_leaving_job <- function(tables, level = names(CEDAR_STUDENT_LEVEL_LABELS)[[1]]) {
  missing <- setdiff(HOLDS_LEAVING_TABLES, names(tables)[!vapply(tables, is.null, logical(1))])
  if (length(missing) > 0L) {
    stop("[holds-leaving.R] Holds and Leaving needs: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  list(key = list("holds_leaving", level),
       build = function() build_holds_leaving(
         tables$student_terms, tables$holds, tables$codes, tables$terms, tables$degrees, tables$registrations,
         tables$programs,
         sections = tables$sections, attempts = tables$attempts,
         opt = list(level = level, data_edges = tables$edges)))
}

# What the preload builds: the payload the page opens on, when the report is loaded.
holds_leaving_preload_jobs <- function(tables) {
  if (is.null(tables$holds)) return(list())
  list(holds_leaving_job(tables))
}

# ── Server ───────────────────────────────────────────────────────────────────

# active   reactive: TRUE while a tab that reads the payload is open.
holdsLeavingServer <- function(id, tables, active) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
    group_short <- function(g) unname(CEDAR_HOLD_GROUP_SHORT[as.character(g)])
    group_label <- function(g) unname(CEDAR_HOLD_GROUP_LABELS[as.character(g)])
    table <- function(df, columns, page = 30, ...) {
      reactable::reactable(df, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE,
                           defaultPageSize = page, columns = columns, ...)
    }
    group_cols <- function(groups = CEDAR_HOLD_GROUPS) {
      stats::setNames(lapply(groups, function(g) reactable::colDef(name = group_short(g), align = "right",
                                                                   minWidth = 120)), groups)
    }

    payload <- reactive({
      req(isTRUE(active()), !is.null(tables$holds))
      job <- holds_leaving_job(tables)
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "holds_leaving", function() {
        tryCatch(job$build(), error = function(e) {
          cedar_notify_caught("Holds and Leaving", e)
          NULL
        })
      })
    })

    status <- function() {
      if (is.null(tables$holds)) return(empty_state("The Student Holds report has not been pulled, so there are no holds to read."))
      if (is.null(payload())) return(empty_state("The holds could not be read against coming back; the notification says why."))
      NULL
    }
    output$glance_status <- renderUI(status())
    output$registration_status <- renderUI(status())
    output$leaving_status <- renderUI(status())

    # ── At a Glance ──
    glance_row <- function(topic, y_title) {
      # One figure a row, what the row finds, filling the space beside the
      # chart: the gap where the first line is set against another, the first
      # line's own latest term where it is not. The chart draws the trend and
      # its hover has each line's terms, so the card words neither.
      output[[paste0("glance_", topic, "_cards")]] <- renderUI({
        p <- payload(); req(p, input$glance_type)
        found <- holds_glance_takeaway(p, topic, input$glance_type)
        if (is.null(found)) return(empty_state("No term of this type has been read."))
        cedar_takeaway_card(fmt_term(found$term), found$figure, found$reading, unit = found$unit, parts = found$parts)
      })
      output[[paste0("glance_", topic, "_plot")]] <- plotly::renderPlotly({
        p <- payload(); req(p, input$glance_type)
        rows <- prepare_holds_glance_plot_data(p, topic, input$glance_type); req(nrow(rows) > 0L)
        plotly::layout(plot_rate_lines(rows, y_title), yaxis = list(range = holds_glance_range(p, topic)))
      })
      output[[paste0("glance_", topic, "_table")]] <- reactable::renderReactable({
        p <- payload(); req(p, input$glance_type)
        shown <- holds_glance_table(p, topic, input$glance_type); req(nrow(shown) > 0L)
        lines <- HOLDS_GLANCE_LINES[[topic]]
        table(shown, c(
          list(term = reactable::colDef(name = "Term", minWidth = 110)),
          stats::setNames(lapply(unname(lines), function(l) reactable::colDef(name = l, align = "right", minWidth = 170)),
                          names(lines)),
          if ("gap" %in% names(shown)) list(gap = reactable::colDef(name = "Gap, in points", align = "right",
                                                                    minWidth = 110))))
      })
    }
    glance_row("held", "Share of the term's students")
    glance_row("late", "Registered late")
    glance_row("back", "Came back the next regular term")

    # ── At Registration ──
    opening_rows <- reactive({ p <- payload(); req(p, input$opening_type); holds_term_rows(p, input$opening_type) })
    output$opening_plot <- plotly::renderPlotly({ rows <- opening_rows(); req(nrow(rows) > 0L); plot_holds_opening(rows) })
    output$opening_table <- reactable::renderReactable({
      rows <- opening_rows(); req(nrow(rows) > 0L)
      table(holds_term_table(rows, "share"), c(
        list(term = reactable::colDef(name = "Term", minWidth = 110),
             opens = reactable::colDef(name = "Next term's registration opened", minWidth = 130),
             total = cedar_count_coldef("Could come back")),
        group_cols()))
    })

    # A count beside its share of the row's students; a dash with no students.
    with_share <- function(k, share) ifelse(is.na(share), "—", paste0(n(k), " · ", pct(share)))
    timing_label <- function(x) unname(CEDAR_REGISTRATION_TIMING[as.character(x)])
    output$registered_cards <- renderUI({
      p <- payload(); req(p)
      card <- function(group) {
        r <- holds_registered_parts(p, group)
        cedar_finding_card(
          group_label(group), scope = paste(n(r$n_dated), "who came back with a registration date"),
          headline = pct(r$late_pct),
          caption = "first registered in the 30 days before their first class, or after it began",
          cedar_segment_figure(r$parts, shares = TRUE, description = paste0(
            n(r$n_late), " of ", n(r$n_dated),
            " first registered in the 30 days before their first class, or after it began.")),
          if (r$n_no_date > 0L) tags$p(class = "text-note", paste(
            n(r$n_no_date), "more came back with no dated registration to read.")))
      }
      div(class = "finding-card-row", card("blocking"), card("step"), card("none"))
    })
    output$registered_table <- reactable::renderReactable({
      p <- payload(); req(p)
      d <- holds_registered_rows(p)
      placed <- d$first_week + d$before_month + d$last_month + d$after_start
      share <- function(k) with_share(k, ifelse(placed > 0L, 100 * k / placed, NA_real_))
      table(data.frame(group = group_label(d$group), students = d$students, dated = d$dated,
                       first_week = share(d$first_week), before_month = share(d$before_month),
                       last_month = share(d$last_month), after_start = share(d$after_start),
                       median_days = d$median_days, stringsAsFactors = FALSE),
            c(list(group = reactable::colDef(name = "On the opening day", minWidth = 220),
                   students = cedar_count_coldef("Came back"),
                   dated = cedar_count_coldef("With a registration date")),
              stats::setNames(lapply(c("first_week", "before_month", "last_month", "after_start"), function(b) {
                reactable::colDef(name = timing_label(b), align = "right", minWidth = 150)
              }), c("first_week", "before_month", "last_month", "after_start")),
              list(median_days = cedar_count_coldef("Median days after the opening"))))
    })
    output$ended_cards <- renderUI({
      p <- payload(); req(p)
      card <- function(group) {
        e <- holds_ended_parts(p, group)
        cedar_finding_card(
          group_label(group), scope = paste(n(e$n), "who came back with a registration date"),
          headline = pct(e$still_pct), caption = "still had it 30 days before their first class",
          cedar_segment_figure(e$parts, shares = TRUE, description = paste0(
            n(e$n_still), " of ", n(e$n), " still had the hold 30 days before their first class.")))
      }
      div(class = "finding-card-row", card("blocking"), card("step"))
    })
    output$followed_table <- reactable::renderReactable({
      p <- payload(); req(p)
      f <- holds_followed_rows(p)
      table(data.frame(group = group_short(f$group), registered = timing_label(f$registered), students = f$students,
                       soon = with_share(f$soon, f$soon_pct), month = with_share(f$month, f$month_pct),
                       later = with_share(f$later, f$later_pct), while_on = with_share(f$while_on, f$while_on_pct),
                       stringsAsFactors = FALSE),
            list(group = reactable::colDef(name = "On the opening day", minWidth = 140),
                 registered = reactable::colDef(name = "First registered", minWidth = 250),
                 students = cedar_count_coldef("Students"),
                 soon = reactable::colDef(name = "Within a week of the hold ending", align = "right", minWidth = 150),
                 month = reactable::colDef(name = "8 to 30 days after", align = "right", minWidth = 120),
                 later = reactable::colDef(name = "More than 30 days after", align = "right", minWidth = 130),
                 while_on = reactable::colDef(name = "Before it ended", align = "right", minWidth = 120)))
    })

    late_rows <- reactive({ p <- payload(); req(p, input$late_gpa); holds_late_rows(p, input$late_gpa) })
    output$late_status <- renderUI({
      rows <- late_rows()
      if (any(!is.na(rows$dfw_pct))) return(NULL)
      empty_state("No group here has enough students with grades to give a rate.")
    })
    output$late_plot <- plotly::renderPlotly({
      rows <- late_rows(); req(any(!is.na(rows$dfw_pct)))
      plot_holds_late(rows, holds_late_range(payload()))
    })
    output$late_table <- reactable::renderReactable({
      rows <- late_rows()
      table(data.frame(group = group_short(rows$group), when = rows$when, students = rows$students,
                       attempts = rows$attempts, n_dfw = rows$n_dfw, rate = pct(rows$dfw_pct),
                       gpa = ifelse(is.na(rows$gpa_mean), "—", sprintf("%.2f", rows$gpa_mean)),
                       stringsAsFactors = FALSE),
            list(group = reactable::colDef(name = "On the opening day", minWidth = 140),
                 when = reactable::colDef(name = "First registered", minWidth = 250),
                 students = cedar_count_coldef("Students"),
                 attempts = cedar_count_coldef("Graded courses"),
                 n_dfw = cedar_count_coldef("Ended in a D, F or W"),
                 rate = reactable::colDef(name = "Share", align = "right", minWidth = 80),
                 gpa = reactable::colDef(name = "Average GPA coming in", align = "right", minWidth = 120)))
    })
    output$office_table <- reactable::renderReactable({
      p <- payload(); req(p)
      table(holds_office_table(p),
            c(list(office = reactable::colDef(name = "Office", minWidth = 170),
                   codes = reactable::colDef(name = "Codes", minWidth = 90),
                   held = reactable::colDef(show = FALSE)),
              group_cols(setdiff(CEDAR_HOLD_GROUPS, "none"))),
            columnGroups = list(reactable::colGroup(name = "Came back, of the students in each group",
                                                    columns = setdiff(CEDAR_HOLD_GROUPS, "none"))))
    })

    # ── Holds and Leaving ──
    output$alike_cards <- renderUI({
      p <- payload(); req(p)
      card <- function(group) {
        f <- holds_band_finding(p$return$bands[[group]])
        # The gap leads: it is what the comparison finds. The two rates it
        # is the difference of are drawn under it.
        cedar_finding_card(
          group_label(group), warn = group == "blocking" && f$compared,
          headline = if (f$compared) f$gap_figure else NULL,
          caption = if (f$compared) paste(f$reading, "students with no hold alike in GPA and credits") else NULL,
          if (f$compared) cedar_meter_list(f$meters),
          tags$p(class = "text-note", f$arithmetic))
      }
      tagList(div(class = "finding-card-row", card("blocking"), card("not_blocking")),
              lead_text(paste("This is how far apart the groups are among students alike in GPA and credits, not what a",
                              "hold does: students with a hold differ from others in ways GPA and credits do not show.")))
    })
    # The cells behind the cards, a row each: tall enough for the rows drawn.
    band_rows <- reactive({ p <- payload(); req(p); holds_band_rows(p) })
    output$band_plot_ui <- renderUI({
      rows <- band_rows()
      if (!any(rows$drawn)) {
        return(empty_state(paste0("No cell has ", attr(rows, "min_n"), " students of one group, so no rate is drawn.")))
      }
      plotly::plotlyOutput(session$ns("band_plot"), height = paste0(130L + 30L * sum(rows$drawn), "px"))
    })
    output$band_plot <- plotly::renderPlotly({
      rows <- band_rows(); req(any(rows$drawn))
      plot_holds_bands(rows)
    })
    output$band_table <- reactable::renderReactable({
      rows <- band_rows()
      held <- function(g) stats::setNames(
        list(cedar_count_coldef("Students"), reactable::colDef(name = "Came back", align = "right"),
             cedar_points_coldef("Gap, points")),
        paste0(g, c("_n", "_shown", "_gap")))
      shown <- data.frame(
        gpa = ifelse(as.character(rows$gpa_band) == HOLDS_NO_GPA_BAND, "No GPA yet", as.character(rows$gpa_band)),
        credits = as.character(rows$credit_band),
        none_n = rows$none_n, none_shown = pct(rows$none_pct),
        blocking_n = rows$blocking_n, blocking_shown = pct(rows$blocking_pct), blocking_gap = rows$blocking_gap,
        not_blocking_n = rows$not_blocking_n, not_blocking_shown = pct(rows$not_blocking_pct),
        not_blocking_gap = rows$not_blocking_gap, stringsAsFactors = FALSE)
      table(shown, c(
        list(gpa = reactable::colDef(name = "GPA entering the term", minWidth = 150),
             credits = reactable::colDef(name = "Credits entering", minWidth = 120),
             none_n = cedar_count_coldef("Students"),
             none_shown = reactable::colDef(name = "Came back", align = "right")),
        held("blocking"), held("not_blocking")),
        columnGroups = list(
          reactable::colGroup(name = group_label("none"), columns = c("none_n", "none_shown")),
          reactable::colGroup(name = group_label("blocking"),
                              columns = paste0("blocking", c("_n", "_shown", "_gap"))),
          reactable::colGroup(name = group_label("not_blocking"),
                              columns = paste0("not_blocking", c("_n", "_shown", "_gap")))))
    })
    output$overall_meters <- renderUI({
      p <- payload(); req(p)
      cedar_meter_list(holds_overall_meters(p))
    })

    return_rows <- reactive({ p <- payload(); req(p, input$return_type); holds_term_rows(p, input$return_type) })
    trend_rows <- reactive({ p <- payload(); req(p, input$return_type); holds_trend_rows(p, input$return_type) })
    output$return_plot <- plotly::renderPlotly({
      rows <- return_rows(); req(nrow(rows) > 0L)
      plot_holds_return(rows, trend_rows(), holds_return_range(payload()))
    })
    # Each line's fitted trend, in the fold with the counts: the chart's legend
    # carries the verdict, and these are the figures behind it.
    output$trend_table <- reactable::renderReactable({
      t <- trend_rows()
      req(nrow(t) > 0L)
      table(data.frame(group = group_label(t$group), terms = t$n_terms, pooled = pct(t$pooled_pct),
                       slope = ifelse(is.na(t$slope), "—", sprintf("%+.1f", t$slope)),
                       scatter = ifelse(is.na(t$resid_sd), "—", sprintf("%.1f", t$resid_sd)), trend = t$trend),
            list(group = reactable::colDef(name = "The line", minWidth = 220),
                 terms = cedar_count_coldef("Terms"),
                 pooled = reactable::colDef(name = "Every term together", align = "right"),
                 slope = reactable::colDef(name = "Points a year", align = "right"),
                 scatter = reactable::colDef(name = "Points its terms sit from the line", align = "right",
                                             minWidth = 150),
                 trend = reactable::colDef(name = "Trend", minWidth = 150)))
    })
    output$return_table <- reactable::renderReactable({
      rows <- return_rows(); req(nrow(rows) > 0L)
      table(holds_term_table(rows, "return"), c(
        list(term = reactable::colDef(name = "Term", minWidth = 110),
             opens = reactable::colDef(name = "Next term's registration opened", minWidth = 130),
             total = cedar_count_coldef("Could come back")),
        group_cols()))
    })

    output$codes_back <- reactable::renderReactable({
      p <- payload(); req(p)
      cr <- holds_code_rows(p)
      table(data.frame(code = cr$hold_code, hold = cr$hold, stops = cr$stops,
                       kind = unname(CEDAR_HOLD_KIND_LABELS[cr$kind]), students = cr$students,
                       back = paste0(n(cr$returned), " · ", pct(cr$return_pct)),
                       while_on = ifelse(is.na(cr$registered), "—",
                                         paste0(pct(cr$while_in_force_pct), " of ", n(cr$registered))),
                       stringsAsFactors = FALSE),
            list(code = reactable::colDef(name = "Code", minWidth = 70),
                 hold = reactable::colDef(name = "Name", minWidth = 180, na = "—"),
                 stops = reactable::colDef(name = "Stops registering", minWidth = 120),
                 kind = reactable::colDef(name = "Kind", minWidth = 120, na = "—"),
                 students = cedar_count_coldef("Students"),
                 back = reactable::colDef(name = "Came back", align = "right", minWidth = 120),
                 while_on = reactable::colDef(name = "Registered while it was on", align = "right", minWidth = 150)))
    })
    output$withdrew_table <- reactable::renderReactable({
      p <- payload(); req(p)
      w <- holds_withdrew_rows(p)
      when <- CEDAR_HOLD_WITHDRAWAL_TIMING
      timed <- function(key) reactable::colDef(name = when[[key]], align = "right", minWidth = 120)
      table(data.frame(group = group_label(w$group), students = w$students, returned = w$returned,
                       rate = pct(w$return_pct), before = w$before, during = w$during, after = w$after,
                       undated = w$undated, stringsAsFactors = FALSE),
            list(group = reactable::colDef(name = "On the opening day", minWidth = 200),
                 students = cedar_count_coldef("Withdrew from every course"),
                 returned = cedar_count_coldef("Came back"),
                 rate = reactable::colDef(name = "Share who came back", align = "right"),
                 before = timed("before"), during = timed("during"), after = timed("after"),
                 undated = cedar_count_coldef(when[["undated"]], minWidth = 120)),
            columnGroups = list(reactable::colGroup(name = "When the hold began",
                                                    columns = names(when))))
    })

    holds_leaving_methods(output, payload)
    payload
  })
}

# ── How each section is counted ──────────────────────────────────────────────

holds_leaving_methods <- function(output, payload) {
  n <- fmt_count
  li <- function(...) tags$li(paste0(...))
  # What coming back means, in the same words in every box that gives a
  # return rate.
  back <- li("Came back means enrolled in the very next regular term (the spring after a fall, the fall after a ",
             "spring), on any campus: registered, or withdrawn after census. Summer is not a step either way, and ",
             "a student who sat that term out and returned in a later one counts as not coming back.")
  who <- function(p) {
    pop <- p$return$population
    left <- pop$left_out
    not_read <- pop$terms_not_read
    tagList(
      li("Every ", tolower(unname(CEDAR_STUDENT_LEVEL_LABELS[p$level])), " student enrolled in a fall or spring ",
         "(registered, or withdrawn after census), counted once for each term: ", n(pop$n_counted),
         " student-terms."),
      li("Kept out of that count: ", n(pop$n_withdrew_all), " student-terms in which the student withdrew from ",
         "every course (enrolled that term, with no course still registered at its end). Kept out means they are ",
         "in no rate, comparison, chart or table on At Registration or Holds and Leaving, nor in By Office on ",
         "Codes and Offices, except Who Withdrew From Every Course at the foot of Holds and Leaving, which ",
         "counts only them and says why."),
      tags$li("Left out, under the first reason that applies:",
              tags$ul(lapply(seq_len(nrow(left)), function(i) tags$li(paste0(n(left$n[[i]]), ": ", left$label[[i]]))))),
      li("The opening day is the first day before classes on which at least half as many students first ",
         "registered as on the busiest day, read from the dates on the class list's registrations. Terms read: ",
         paste(fmt_term(pop$opens$term), collapse = ", "), "."),
      if (nrow(not_read) > 0L) li(
        "Terms not read, because none of their students could be counted: ", holds_terms_not_read_text(not_read), ".",
        if ("no_opening" %in% not_read$reason) paste0(
          " A term's students are read against the day the next term's registration opened, and a class list ",
          "downloaded without its registration dates gives no such day. Downloading that term's class list ",
          "again fills it in.")),
      li("A hold was in force on the opening day when it had begun by that day and had not ended before it, ",
         "as the student's latest holds pull lists it. What a code stops is what the hold-code file says."))
  }
  opened <- function(fn) renderUI({ p <- payload(); req(p); fn(p) })

  output$method_registration <- opened(function(p) tags$ul(who(p)))
  # At a Glance: the same students, read one term at a time.
  glance_term <- li("A term is the term the students were enrolled in; the opening day is the next term's. Fall ",
                    "to spring reads the fall terms, spring to fall the spring terms, each against its own ",
                    "earlier terms on one scale.")
  glance_trend <- li("A line's trend, named in the legend, is a line fitted through its terms of the chosen ",
                     "type: rising or falling when the slope is beyond both chance and the ordinary ",
                     "term-to-term swings, which takes three terms; otherwise steady, or up and down when its ",
                     "terms sit more than ", CEDAR_TREND_SWING_POINTS, " points from the fitted line.")
  glance_gap <- li("The figure beside the chart is the latest term's gap: the first rate less the second, in ",
                   "points, with the two rates under it. Each line's own rate and counts, term by term, are in ",
                   "the chart's hover and in the table under it, which also gives each term's gap.")
  output$method_glance <- opened(function(p) tags$ul(
    li("Three figures from the two tabs beside this one, each counted one term at a time, so a change shows ",
       "as it happens. At Registration and Holds and Leaving read every term together and break each figure ",
       "down."),
    who(p)))
  output$method_glance_held <- opened(function(p) tags$ul(
    li("Each point is the students in a group, of the term's students who could come back. A student is in ",
       "one group, the first that applies: a hold that stops registering (not a step), a hold whose code the ",
       "file has not decided or does not list, a step only, holds that stop nothing, no hold. The two groups ",
       "drawn are the two that stand between a student and registering."),
    li("The figure beside the chart is the latest term's share with a hold that stops registering, with its ",
       "count under it. Each line's rate and counts, term by term, are in the chart's hover and in the table ",
       "under it."),
    li("A step is a hold every student in a group is given and clears by doing something: meeting an advisor, ",
       "attending orientation."),
    glance_term, glance_trend,
    li("When Registration Opens, on At Registration, draws every group.")))
  output$method_glance_late <- opened(function(p) tags$ul(
    li("Each point is the students who first registered late, of the group's students who came back the next ",
       "regular term with a registration date and a first class. Late is in the ", CEDAR_REGISTRATION_LAST_DAYS,
       " days before their first class, or on or after the day it began."),
    li("The group is the one the student was in on the day registration opened: the hold, if any, was in ",
       "force that day. Students who did not come back are in no point."),
    registration_date,
    glance_gap, glance_term, glance_trend,
    li("Registering late is not shown to be the hold's doing: students with a hold differ from students with ",
       "none in other ways. When They Registered, on At Registration, sets each hold's end against the day ",
       "the student registered.")))
  output$method_glance_back <- opened(function(p) {
    b <- p$return$bands
    held <- b$by_term[b$by_term$group == "blocking", , drop = FALSE]
    tags$ul(
      back,
      li("Each term's students are placed in a cell by the GPA they entered the term with (from grades before ",
         "it) and the credits they entered it with",
         if (isTRUE(p$return$transfer_credit)) " (attempted here, plus transfer credit)" else " (attempted here)",
         ". The dotted line is the rate expected of the held students that term: each cell's rate among that ",
         "term's students with no hold, weighted by how many held students are in it."),
      li("A cell needs ", b$blocking$min_band_n, " students with no hold that term to give a rate. Over the ",
         "terms read, ", n(sum(held$students)), " student-terms with a hold that stops registering are ",
         "compared and ", n(sum(held$left_out)), " more, in smaller cells, are not. A term is a smaller group ",
         "than every term together, so more are left out here than in Among Students Alike on Holds and ",
         "Leaving."),
      glance_gap, glance_term,
      li("The solid line's trend, named in the legend, is read as any rate's: rising or falling when the slope ",
         "is beyond both chance and the ordinary term-to-term swings. The dotted line is a weighted rate, and ",
         "no trend is read for it."),
      li("This is how far apart the groups are among students alike in GPA and credits, not what a hold does: ",
         "students with a hold differ from students with none in ways GPA and credits do not hold."))
  })
  output$method_leaving <- opened(function(p) tags$ul(
    back,
    who(p),
    li("Returns are read through ", if (is.null(p$return$edge)) "the last settled term" else fmt_term(p$return$edge),
       ", the last settled term.")))
  output$method_opening <- opened(function(p) tags$ul(
    li("A term is the term the students were enrolled in; the opening day is the next term's. Each student is ",
       "in one group, the first that applies: a hold that stops registering (not a step), a hold whose code ",
       "the file has not decided or does not list, a step only, holds that stop nothing, no hold."),
    li("Fall to spring reads the fall terms; spring to fall the spring terms. Each cell is the group's ",
       "students and their share of the term's. Hover a bar for its counts.")))
  registration_date <- li(
    "A registration date is the earliest status date of the student's rows still registered for the next ",
    "term. A row's date moves when its status changes, so the true first day can be earlier, never later: a ",
    "student dropped and registered again reads as registering on the later day.")
  output$method_registered <- opened(function(p) tags$ul(
    li("Students who came back the next regular term, in the group they were in on the day its registration ",
       "opened: the hold, if any, was in force that day."),
    registration_date,
    li("Their first class is the earliest start among the sections they are registered in: the term's first ",
       "day for nearly everyone, later for a student whose only courses begin partway through the term."),
    li("Registration's first week runs to the seventh day after the opening day, priority registration ",
       "before it included. The figure at the head of each card is its last two parts together: registered ",
       "in the ", CEDAR_REGISTRATION_LAST_DAYS, " days before the first class, or on or after the day it began."),
    li("A student with no dated registration, or in sections with no start date, is in no part and is counted ",
       "under the card.")))
  output$method_ended <- opened(function(p) tags$ul(
    li("Students who came back with a registration date and had a hold that stops registering, or only a ",
       "step, on the opening day. The hold's end is the last end among the holds of that kind the student had ",
       "in force."),
    li("Still had it ", CEDAR_REGISTRATION_LAST_DAYS, " days before their first class: the hold ended in those ",
       "days or later, or was still on when the holds were last pulled. The first two weeks of classes are ",
       "the first ", CEDAR_HOLD_END_CLASS_DAYS, " days from the student's first class.")))
  output$method_followed <- opened(function(p) tags$ul(
    li("Each row is the students of one part of When They Registered, with their share of the row beside ",
       "each count. Within a week of the hold ending includes the day it ended."),
    li("Registering within days of a hold ending does not show the hold kept the student waiting: paying a ",
       "balance and registering are often one errand. Registering late more than 30 days after it ended does ",
       "show the hold was not what they were waiting on."),
    li("Before it ended: the first registration came before the hold ended. For a hold the file says stops ",
       "registering, that is a question for the office that decides what it does; Holds and Leaving lists it ",
       "code by code.")))
  output$method_late <- opened(function(p) {
    late <- p$late
    tagList(cedar_definition_note("dfw"), tags$ul(
      li("The students of When They Registered whose term has grades, read through ", fmt_term(late$edge), ": ",
         n(late$n_students), " students. ", n(late$n_not_graded),
         " more registered for a term with no grades yet and are left out."),
      li("A bar is the share of the group's graded courses in the term they registered for, at every campus, ",
         "that ended in a D, an F or a withdrawal. It is a share of courses, not of students; an early drop and ",
         "an audit are not graded courses. C- and D count as not passing: this page has no switch for them."),
      li("GPA coming in is the student's cumulative GPA here before that term's grades. ", n(late$n_no_gpa),
         " students whose earlier record gives none are under Every student only."),
      li("A bar needs ", late$min_n, " students; the table under the chart keeps the counts of a group with fewer."),
      registration_date,
      li("A difference between groups, not a cause: students who register late differ from those who ",
         "register early in ways a GPA does not hold, so this does not say an earlier registration would ",
         "have changed a grade.")))
  })
  office <- function(p) tagList(
    li("The office is the one the report names as placing the hold. A student with holds from two offices is ",
       "under both, in the first group that office's holds meet; Codes lists the office's codes in force."),
    li("Every term read together, students who withdrew from every course left out. A hold placed with no ",
       "office recorded is under No office recorded."))
  output$method_office <- opened(function(p) tags$ul(
    li("Each cell is one group's students whose hold from the office was in force on the day the next term's ",
       "registration opened: how many of them came back, of how many."),
    back, office(p),
    li("The groups and the students are At Registration's; a student with no hold is under no office.")))
  output$method_alike <- opened(function(p) {
    b <- p$return$bands
    tags$ul(
      back,
      li("Each student-term is placed in a cell by the GPA they entered the term with (from grades before it) ",
         "and the credits they entered it with",
         if (isTRUE(p$return$transfer_credit)) " (attempted here, plus transfer credit)" else " (attempted here)",
         ". A student with no GPA yet is a cell of their own."),
      li("The rate expected of the held students is each cell's rate among students with no hold, weighted by ",
         "how many held students are in it. A cell needs ", b$blocking$min_band_n, " students with no hold to ",
         "give a rate; held students in a smaller cell are not compared."),
      li(n(b$n_left_out), " student-terms are not placed in a cell: their running credits cannot be rebuilt ",
         "from the records."),
      li("A hold that does not stop registering marks much the same students as one that does (mostly money ",
         "owed), so its comparison shows how much of the gap comes with owing money rather than being stopped."))
  })
  output$method_bands <- opened(function(p) {
    rows <- holds_band_rows(p)
    floor_n <- attr(rows, "min_n")
    tags$ul(
      li("Each row is a cell of the comparison above: the students who entered the term with that GPA and those ",
         "credits, every term read together. A mark is the share of a group's students in the cell who came back ",
         "the next regular term (a student who returned only in a later term did not)."),
      li("A group's mark needs ", floor_n, " of its students in the cell. ", n(sum(rows$drawn)), " of ",
         n(nrow(rows)), " cells have one; every cell's counts are in the data behind the chart."),
      li("The pale band behind a mark is how far chance alone could move it, given how many students it counts ",
         "(a 95% range). A gap is beyond chance where the two bands do not reach each other."),
      li("The line between the marks and the figure at the right are the gap between students with a hold that ",
         "stops registering and students with no hold. The first card's gap is these gaps weighed by how many ",
         "held students are in each cell, and it also counts cells with fewer than ", floor_n, " held students."),
      li("Students whose only holds stop nothing are not drawn: ", n(sum(rows$not_blocking_n)), " in all, too few ",
         "in a cell for a mark to mean much. Their counts and rates are in the data behind the chart."))
  })
  output$method_terms <- opened(function(p) tags$ul(
    li("Each point is a group's students who came back the next regular term, of the group's students that ",
       "term. A group with no student in a term has no point."),
    back,
    li("The trend is a line fitted through a group's terms of the chosen type, in points a year. It is ",
       "rising or falling when its slope is beyond both chance and the ordinary term-to-term swings; it needs ",
       "three terms."),
    li("A line that is neither is steady when its terms typically sit within ", CEDAR_TREND_SWING_POINTS,
       " points of the fitted line, and up and down when they sit farther; that takes four terms, and a line ",
       "of three has no clear trend. A group with few students in a term swings by chance alone: each term's ",
       "counts are in the data behind the chart.")))
  output$method_codes_back <- opened(function(p) tags$ul(
    back,
    li("A student is under every code in force on the opening day, so a student with two holds is under both. ",
       "Students who withdrew from every course are left out."),
    li("Registered while it was on: of the students who came back with a registration date, the share whose ",
       "first registration came before the code's hold ended. It is a floor, since a row's date can only move ",
       "later. Shown for codes the file says stop registering.")))
  output$method_withdrew <- opened(function(p) {
    dated <- p$return$withdrew_dated
    none_dated <- dated$term[dated$dated == 0L]
    tags$ul(
      li("Withdrew from every course means enrolled that term (registered, or withdrawn after census) with no ",
         "course still registered at its end. A student who dropped every course before census was not enrolled ",
         "that term and is on neither tab."),
      li("They are counted in this table only: ", n(p$return$population$n_withdrew_all), " student-terms. ",
         "Every other rate, comparison, chart and table on At Registration and Holds and Leaving, and By ",
         "Office on Codes and Offices, leaves them out."),
      li("Why: they left during the term, for reasons the records do not give, and a hold on them can be a ",
         "result of withdrawing (money owed back) as well as something that was there first. When the hold ",
         "began says which."),
      li("Each row is what was in force on the day the next term's registration opened, the first group that ",
         "applies, as in the sections above."),
      li("When the hold began sets the day the row's kind of hold began against the days the student withdrew ",
         "that term, read from the dates on the class list's withdrawals. Before they withdrew: such a hold had ",
         "begun before the first withdrawal. After they withdrew: every such hold began after the last. As they ",
         "withdrew: on a day of withdrawal, or between the first and the last. Each cell is the students and ",
         "their share of the row's students with a dated withdrawal."),
      li("A hold that began after the student withdrew cannot have caused the withdrawal. One that began before ",
         "can have had a part in it, or can have been there for another reason: which came first does not say ",
         "why the student left."),
      li("Only holds in force on the opening day are read, as on the rest of the page: one that began and ended ",
         "earlier in the term is not seen, and neither is one that began after the opening day."),
      li("The withdrawals carry a date in ", n(sum(dated$dated)), " of these ", n(sum(dated$students)),
         " student-terms.",
         if (length(none_dated) > 0L) paste0(
           " None do in ", paste(fmt_term(none_dated), collapse = ", "), ": a class list downloaded without ",
           "its dates gives no day of withdrawal, and downloading it again fills them in.")),
      back)
  })
}
