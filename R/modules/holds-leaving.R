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
#   holds_leaving_job(tables, level, college), holds_leaving_preload_jobs(tables)
#   holdsLeavingServer(id, tables, active, scope)   returns the payload reactive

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
        "The students who came back with a hold the day registration opened, grouped by when it ended, against the same two days.",
        method = uiOutput(ns("method_ended")),
        uiOutput(ns("ended_cards"))),
      dashboard_subsection(
        "Did They Register When It Ended?",
        "The same students, those who registered early apart from those who registered late: how soon after the hold ended did they register?",
        method = uiOutput(ns("method_followed")),
        reactable::reactableOutput(ns("followed_table")))),
    dashboard_section(
      "Registering Late and the Term's Grades",
      "Every course they were graded in the term they registered for, the students who registered late beside those on time: what share ended in a D, F or W?",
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
        "By GPA and Credits",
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
      "The same groups of students, by the hold they had, one point a term and one term type at a time: how often did each come back?",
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

# The payload for one student level and the colleges chosen (NULL, every
# college: what the page opens on and the preload builds), as the page and the
# preload ask for it. One result whatever order the colleges were picked in.
holds_leaving_job <- function(tables, level = names(CEDAR_STUDENT_LEVEL_LABELS)[[1]], college = NULL) {
  college <- if (length(college) > 0L) sort(as.character(college)) else NULL
  missing <- setdiff(HOLDS_LEAVING_TABLES, names(tables)[!vapply(tables, is.null, logical(1))])
  if (length(missing) > 0L) {
    stop("[holds-leaving.R] Holds and Leaving needs: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  list(key = list("holds_leaving", level, college),
       build = function() build_holds_leaving(
         tables$student_terms, tables$holds, tables$codes, tables$terms, tables$degrees, tables$registrations,
         tables$programs,
         sections = tables$sections, attempts = tables$attempts,
         opt = list(level = level, college = college, data_edges = tables$edges)))
}

# What the preload builds: the payload the page opens on, when the report is loaded.
holds_leaving_preload_jobs <- function(tables) {
  if (is.null(tables$holds)) return(list())
  list(holds_leaving_job(tables))
}

# ── Server ───────────────────────────────────────────────────────────────────

# active   reactive: TRUE while a tab that reads the payload is open.
# scope    reactive: the scope the page shows, list(college = the codes
#          chosen, NULL for every college) (cedar_shown_scope()); it waits
#          (req()) until the page has one.
holdsLeavingServer <- function(id, tables, active, scope) {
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
      job <- holds_leaving_job(tables, college = scope()$college)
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
        cedar_takeaway_card(fmt_term(found$term), found$figure, found$reading, unit = found$unit, parts = found$parts,
                            chance = found$chance)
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
                                                                    minWidth = 110),
                                            chance = reactable::colDef(name = "Chance alone, \u00b1", align = "right",
                                                                       minWidth = 90))))
      })
    }
    glance_row("held", "Share of the term's students")
    glance_row("late", "Registered late")
    glance_row("back", "Came back the next fall or spring")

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
      cedar_card_row(card("blocking"), card("step"), card("none"))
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
      cedar_card_row(card("blocking"), card("step"))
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
          if (!is.na(f$chance)) cedar_card_note(f$chance),
          tags$p(class = "text-note", f$arithmetic))
      }
      tagList(cedar_card_row(card("blocking"), card("not_blocking")),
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
      plot_holds_return(rows, holds_return_range(payload()))
    })
    # Each line's fitted trend, in the fold with the counts: the chart names
    # no trend, and this is where a line's is read.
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
  text <- function(...) paste0(...)
  # What coming back means, in the same words in every box that gives a
  # return rate.
  back <- text("A student came back if they were enrolled in the very next fall or spring, on any campus. We skip summer. ",
               "A student who sat out that term and returned later counts as not coming back.")
  # The students of every section, and the holds in front of them.
  who <- function(p) text(
    "We start with the registration records: every ", tolower(unname(CEDAR_STUDENT_LEVEL_LABELS[p$level])),
    " student enrolled in a fall or spring",
    if (!is.null(p$college)) " whose main major that term was in the colleges chosen",
    " who could have come back the next term (to any college). A student counts once for each ",
    "term, so one student can count several times. That makes ", n(p$return$population$n_counted), " in all.")
  held_on <- text(
    "Then we look at the holds report and find the holds each student had on the day the next term's registration ",
    "opened. A hold counts if it had started by that day and had not ended before it.")
  one_group <- text(
    "Each student goes in one group, the first of these that fits: a hold that stops registration; a hold we have not ",
    "looked up yet; a step, such as meeting an advisor or attending orientation; only holds that do not stop ",
    "registration; no hold.")
  left_out <- function(p) {
    pop <- p$return$population
    left <- pop$left_out
    not_read <- pop$terms_not_read
    tagList(
      tags$p(text(n(pop$n_withdrew_all), " times, a student withdrew from every course in the term. We keep them out of every ",
                  "number on this page except the last section of Holds and Leaving, which explains why.")),
      tags$p("We also leave out students who:"),
      tags$ul(lapply(which(left$n > 0L), function(i) tags$li(text(n(left$n[[i]]), " ", left$label[[i]], ".")))),
      if (nrow(not_read) > 0L) tags$p(text(
        "Some terms have no students we can count: ", holds_terms_not_read_text(not_read), ".",
        if ("no_opening" %in% not_read$reason) text(
          " To find the day registration opened, we need the date of each registration, and some terms' records were ",
          "downloaded without dates. Downloading those terms again would fill them in.") else "")))
  }
  terms_used <- function(p) text(
    "This page covers ", paste(fmt_term(p$return$population$opens$term), collapse = ", "), ". We take registration as open ",
    "on the first day when at least half as many students registered as on the busiest day.")
  similar <- function(p) text(
    "We put students into groups that began the term with a similar GPA and a similar number of credits",
    if (isTRUE(p$return$transfer_credit)) " (attempted here, plus transfer credit)" else " (attempted here)",
    ". GPA comes from grades before that term. In each group we find how often the students with no hold came back. Then we ",
    "average those rates, giving each group the weight it has among the students with a hold. That tells us how often ",
    "students with a hold would have come back if they had done so as often as similar students with no hold.")
  not_cause <- text(
    "This does not show that the hold is why students left. Students with a hold differ from other students in ways that GPA ",
    "and credits do not capture. For example, they may owe money.")
  registration_date <- text(
    "We take a student's registration date from the earliest date on the courses they are still registered in. That date ",
    "changes if the student drops a course and adds it again, so some students really registered earlier than we show.")
  opened <- function(fn) renderUI({ p <- payload(); req(p); fn(p) })

  output$method_registration <- opened(function(p) cedar_method_notes(
    start = c(who(p), held_on), count = one_group, left_out = left_out(p), current = terms_used(p),
    statistics = "holds#who-is-counted"))

  # At a Glance: the same students, one term at a time.
  glance_term <- text("A term on the chart is the one the students were enrolled in. \"Fall to spring\" shows fall terms and ",
                      "\"spring to fall\" shows spring terms.")
  glance_gap <- text("The large figure is the gap in the latest term: the first rate minus the second, in percentage points.")
  output$method_glance <- opened(function(p) cedar_method_notes(
    start = c(who(p), held_on),
    count = "We show three figures one term at a time, so you can see when one changes. The other tabs add all the terms together and give more detail.",
    left_out = left_out(p), current = terms_used(p), statistics = "holds#who-is-counted"))
  output$method_glance_held <- opened(function(p) cedar_method_notes(
    start = held_on,
    count = c(
      one_group,
      "We draw two of these groups, the ones with something to clear before they can register. Each point is the share of that term's students who could come back.",
      "The large figure is the share with a hold that stops registration in the latest term."),
    current = glance_term, statistics = "holds#who-is-counted"))
  output$method_glance_late <- opened(function(p) cedar_method_notes(
    start = "We start with the students who came back, and group them by the holds they had on the day registration opened. Students who did not come back are not in these shares.",
    count = c(
      text("A student registered late if their first registration was in the ", CEDAR_REGISTRATION_LAST_DAYS,
           " days before their first class, or after it had begun. Each point is the share of the group who did."),
      registration_date),
    compare = c(glance_gap, cedar_gap_chance_note()),
    left_out = "Students with no registration date, or no start date for their courses.",
    caution = text("Students with a hold differ from other students in many ways, so this does not show that the hold made them ",
                   "late. When They Registered, on the next tab, compares the day each hold ended with the day the student registered."),
    current = glance_term, statistics = "holds#registering-late"))
  output$method_glance_back <- opened(function(p) {
    b <- p$return$bands
    held <- b$by_term[b$by_term$group == "blocking", , drop = FALSE]
    cedar_method_notes(
      start = "We start with the students who had a hold that stops registration, and the students who had no hold, each term.",
      count = back,
      compare = c(similar(p), glance_gap, cedar_gap_chance_note()),
      left_out = text(
        "A group of similar students needs at least ", b$blocking$min_band_n, " students with no hold that term. ",
        if (sum(held$left_out) == 0L) text("Every group had that many, so all ", n(sum(held$students)), " students with a hold are compared.")
        else text("We could compare ", n(sum(held$students)), " of the students with a hold. ", n(sum(held$left_out)),
                  " were in groups too small to use. Single terms are smaller, so more students are left out here than on Holds and Leaving.")),
      caution = not_cause, current = glance_term, statistics = "holds#alike")
  })
  output$method_leaving <- opened(function(p) cedar_method_notes(
    start = c(who(p), held_on), count = c(one_group, back), left_out = left_out(p),
    current = c(text("Registration records are complete through ",
                     if (is.null(p$return$edge)) "the latest complete term" else fmt_term(p$return$edge), "."),
                terms_used(p)),
    statistics = "holds#who-is-counted"))
  output$method_opening <- opened(function(p) cedar_method_notes(
    start = held_on,
    count = c(one_group, "Each bar is one term's students who could come back, divided into these groups. Point to a bar for its counts."),
    caution = "This shows who had a hold on that day. Some of them may have cleared it within hours.",
    current = glance_term, statistics = "holds#who-is-counted"))
  output$method_registered <- opened(function(p) cedar_method_notes(
    start = "We start with the students who came back, and group them by the holds they had on the day registration opened.",
    count = c(
      "For each student we find the day they first registered for the next term, and the day their first class began. For most students that is the first day of the term. It is later for a student whose only courses start partway through.",
      text("We divide the students into four parts: registered in the first week, later than that, in the ",
           CEDAR_REGISTRATION_LAST_DAYS, " days before their first class, or after it had begun. The first week runs through the ",
           "seventh day after registration opened, and includes anyone who had priority registration. The large figure on each card is the last two parts together."),
      registration_date),
    left_out = "Students with no registration date, or no start date for their courses. The number is under each card.",
    statistics = "holds#registering-late"))
  output$method_ended <- opened(function(p) cedar_method_notes(
    start = "We start with the students who came back and had, on the day registration opened, a hold that stops registration or a step to complete.",
    count = c(
      "For each student we find the day the hold ended. If they had several of that kind, we use the last one to end.",
      text("\"Still had it ", CEDAR_REGISTRATION_LAST_DAYS, " days before their first class\" means the hold ended after that point or had ",
           "not ended when we last downloaded the report. \"The first two weeks of classes\" is the first ", CEDAR_HOLD_END_CLASS_DAYS,
           " days from the student's first class.")),
    left_out = "Students with no registration date.",
    statistics = "holds#registering-late"))
  output$method_followed <- opened(function(p) cedar_method_notes(
    start = "We take the same students as When the Hold Ended. Each row is one part of When They Registered.",
    count = c(
      "We count the days from the end of the hold to the student's first registration. Each percentage is out of the row. \"Within a week\" includes the day it ended.",
      "\"Before it ended\" means the student registered while the hold was still on. If our list says the hold stops registration, the office that places it may be able to explain. Holds and Leaving lists these code by code."),
    caution = "A student who registered within days of a hold ending may have been waiting for it, or may simply have paid a bill and registered in one sitting. A student who registered more than 30 days after it ended was probably not waiting for it.",
    statistics = "holds#registering-late"))
  output$method_late <- opened(function(p) {
    late <- p$late
    cedar_method_notes(
      start = text("We start with the ", n(late$n_students), " students from When They Registered whose new term has grades, and take ",
                   "every course they were graded in that term, on any campus."),
      count = c(
        "Each bar is the share of those courses that ended in a D, an F or a withdrawal (DFW). A C- counts as not passing. It is a share of courses, so a student with five courses counts five times.",
        "GPA coming in is the student's GPA here from all their terms before that one."),
      compare = "Students who register late tend to come in with lower GPAs. Use the switch to compare only students who came in with a similar GPA. We do not test whether the differences are larger than chance.",
      left_out = c(
        text(n(late$n_not_graded), " students registered for a term whose grades are not in yet."),
        text(n(late$n_no_gpa), " students have no GPA we can work out. They are included only under Every student."),
        text("A bar needs at least ", late$min_n, " students. Smaller groups are in the table under the chart."),
        "Courses dropped early, and audits."),
      caution = "Students who register late differ from others in ways a GPA does not show. This does not tell us that registering earlier would have changed a grade.",
      current = text("Grades are in through ", fmt_term(late$edge), "."),
      statistics = "holds#late-grades")
  })
  output$method_office <- opened(function(p) cedar_method_notes(
    start = "We start with the holds students had on the day the next term's registration opened, and the office the report says placed each one.",
    count = c(
      "Each cell shows how many students had a hold from that office, and how many of them came back. All terms are added together.",
      back,
      "A student with holds from two offices is counted under both. Within an office, a student is in one group, by the most restrictive hold that office placed."),
    left_out = "Students who withdrew from every course, and students with no hold. Holds with no office recorded are under \"No office recorded\".",
    statistics = "holds#by-code-and-office"))
  output$method_alike <- opened(function(p) {
    b <- p$return$bands
    cedar_method_notes(
      start = "We start with the students who had a hold on the day registration opened, and the students who had none. All terms are added together.",
      count = back,
      compare = c(
        similar(p),
        "We also compare students whose only holds do not stop registration. Most of those holds are for money owed, such as a hold on transcripts. If their gap is about as large, owing money goes with not coming back even when nothing stops a student from registering.",
        cedar_gap_chance_note()),
      left_out = c(
        text("A group of similar students needs at least ", b$blocking$min_band_n, " students with no hold. Students with a hold in a smaller group are not compared."),
        text(n(b$n_left_out), " times, we could not add up a student's earlier credits, because they started before our records begin."),
        "Students with no GPA yet are compared with each other."),
      caution = not_cause, statistics = "holds#alike")
  })
  output$method_bands <- opened(function(p) {
    rows <- holds_band_rows(p)
    floor_n <- attr(rows, "min_n")
    cedar_method_notes(
      start = "We take the groups of similar students from the comparison above and show each one on its own row. All terms are added together.",
      count = text("Each mark is the share of the group who came back the next fall or spring. A mark needs at least ", floor_n, " students. ",
                   n(sum(rows$drawn)), " of ", n(nrow(rows)), " rows have one. The table behind the chart has the counts for every row."),
      compare = c(
        "The pale band around a mark shows how far chance alone could move it, given the number of students (a 95% range). If the two bands in a row do not touch, the gap is larger than chance would explain.",
        text("The line between the marks, and the figure on the right, are the gap between students with a hold that stops registration ",
             "and students with none. The gap on the first card is the average of these, with more weight on rows that have more ",
             "students with a hold. It also includes rows with fewer than ", floor_n, " such students.")),
      left_out = text("Students whose only holds do not stop registration are not drawn. There are ", n(sum(rows$not_blocking_n)),
                      " of them, too few in most rows. They are in the table behind the chart."),
      statistics = "holds#alike")
  })
  output$method_terms <- opened(function(p) cedar_method_notes(
    start = "We take the same groups as the section above, one term at a time.",
    count = c("Each point is the share of the group who came back that term.", back),
    compare = c(
      method_trend_words(3L),
      text("Otherwise we call it steady if its terms usually fall within ", CEDAR_TREND_SWING_POINTS, " points of the fitted line, and up and down if ",
           "they do not. That takes four terms.")),
    caution = "A group with few students can move a lot from term to term by chance. The table behind the chart has the counts.",
    statistics = "holds#trends"))
  output$method_codes_back <- opened(function(p) cedar_method_notes(
    start = "We start with the holds students had on the day registration opened, and group them by hold code.",
    count = c(
      "For each code we count the students who had it, and how many came back. A student with two holds is counted under both.",
      back,
      "\"Registered while it was on\" is for codes that stop registration. It is the share of the students who came back whose first registration was before the hold ended. If it is high, the code may not really stop registration."),
    left_out = "Students who withdrew from every course.",
    caution = "Our registration dates can be later than the real ones, so the true share who registered while the hold was on may be higher.",
    statistics = "holds#by-code-and-office"))
  output$method_withdrew <- opened(function(p) {
    dated <- p$return$withdrew_dated
    none_dated <- dated$term[dated$dated == 0L]
    cedar_method_notes(
      start = text("We start with the students who were enrolled in a term and withdrew from every course in it: ",
                   n(p$return$population$n_withdrew_all), " in all, counting each student once a term. A student who dropped everything ",
                   "before census was never counted as enrolled and is not here."),
      count = c(
        "We group them by the holds they had on the day the next term's registration opened, as in the sections above, and count how many came back.",
        "Then we compare the day the hold began with the days the student withdrew. Before: it began before the first withdrawal. After: it began after the last. As they withdrew: it began on one of those days or between them. Each percentage is out of the students in the row whose withdrawals have a date.",
        back),
      left_out = c(
        "We keep these students out of every other number on the page. They left during the term, for reasons we do not have, and some holds are the result of withdrawing, such as money owed back. Counting them with everyone else would mix those two things together.",
        text("Withdrawals have a date for ", n(sum(dated$dated)), " of ", n(sum(dated$students)), " students.",
             if (length(none_dated) > 0L) text(" There are none for ", paste(fmt_term(none_dated), collapse = ", "),
                                               ", because those terms' records were downloaded without dates.") else "")),
      caution = c(
        "A hold that began after a student withdrew cannot be why they withdrew. A hold that began before might have played a part, or might have been there for another reason.",
        "We see only holds that were still on when registration opened. A hold that began and ended earlier in the term is not counted."),
      statistics = "holds#withdrew-from-everything")
  })
}
