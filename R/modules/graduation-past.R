# Bird's Eye > Graduation > Has the Credits: its past-120 sections (nested in modules/graduation.R)
#
# The middle of the page's three groups has the credits a bachelor's degree
# asks for and no degree. After the sections every group's tab has
# (modules/graduation-group.R on the students who left, and
# modules/graduation-group-now.R on the students enrolled now), this adds
# what is particular to it: how far past 120 this fall's students are; the
# programs, by the credits their graduates finished with beside what each
# degree asks for; what a program's graduates furthest past its total took
# more often than its others (graduationPastTotalUI(),
# modules/graduation-past-total.R); and each spring's graduates by the
# credits on their degree record, with the recent graduates by the credit
# they brought.
#
# The module holds no analysis: it reads the Graduation page's level, home
# campuses and colleges, calls build_credits_past_degree()
# (features/credits-past-degree.R) over the scope's shared credit standing
# (graduation_standing_job()) and lays out its payload. A scope is built
# once and shared by every session and by the three tabs' sections on the
# students enrolled now; the opening scope is built when the app starts
# (graduation_preload_jobs()).
#
# Exported functions:
#   graduationPastUI(id)
#   graduationPastServer(id, tables, shown, active, overlay, courses, course_codes)
#   graduation_past_job()   the shared result's key and build

graduationPastUI <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("status")),
    dashboard_section(
      "How Far Past 120",
      "How far past 120 earned credits are this fall's students in this group?",
      method = uiOutput(ns("method_enrolled")), concept = "graduation.past-120-enrolled",
      uiOutput(ns("enrolled_cards"))
    ),
    dashboard_section(
      "By Program",
      "In which programs do graduates finish with the most credits, and how far is that past what the degree asks for?",
      method = uiOutput(ns("method_programs")), concept = "graduation.past-120-programs",
      reactable::reactableOutput(ns("program_table"))
    ),
    graduationPastTotalUI(ns("past_total")),
    dashboard_section(
      "Credits at Graduation",
      "How many credits had each spring's bachelor's graduates earned when they finished?",
      method = uiOutput(ns("method_graduates")), concept = "graduation.credits-at-graduation",
      uiOutput(ns("graduates_status")),
      plotly::plotlyOutput(ns("graduates_plot"), height = "400px"),
      cedar_data_panel(reactable::reactableOutput(ns("graduates_table")),
                       description = "Each degree term: graduates, the middle graduate's credits, and the shares past 135 and 150."),
      dashboard_subsection(
        "By the credit they brought",
        "Had the recent graduates who finished well past 120 credits brought more credit from elsewhere than those who did not?",
        uiOutput(ns("graduates_brought")),
        cedar_data_panel(reactable::reactableOutput(ns("graduates_brought_table")), title = "Data behind the figures",
                         description = "The same graduates by the credit they brought: how many, how many finished well past 120, and the middle graduate's credits."))
    )
  )
}

# The payload for one level, home campuses and colleges: a shared result's key
# and build. tables as graduation_payload_job() takes them.
graduation_past_job <- function(tables, level, campus, college = NULL) {
  .graduation_check_tables(tables)
  scope <- graduation_page_scope(level, campus, college = college)
  standing <- graduation_standing_job(tables, level, campus, college)
  list(key = list("graduation_past", scope$level, scope$campus, scope$college),
       build = function() build_credits_past_degree(
         tables$student_terms, tables$programs, tables$degrees, tables$attempts, tables$dims,
         degree_totals = degree_credit_totals(tables$boards),
         opt = list(student_level = scope$level, campus = scope$campus, college = scope$college,
                    data_edges = tables$edges),
         standing = cedar_shared_result(standing$key, standing$build)))
}

# The scope's payload while a tab that reads it is open, built once and
# shared (graduation_past_job()); NULL, with a notification, when it fails.
# Read at the level a bachelor's degree is earned at only (`at_level`).
.graduation_past_payload <- function(session, tables, shown, active, overlay, at_level) {
  reactive({
    s <- shown()
    req(isTRUE(active()), s, s$level, at_level())
    job <- graduation_past_job(tables, s$level, s$campus, s$college)
    cedar_shared_result_loading(session, overlay, job$key, report_type = "graduation_past", function() {
      tryCatch(job$build(), error = function(e) {
        showNotification(paste("Graduation, past 120 credits:", conditionMessage(e)), type = "error", duration = 10)
        NULL
      })
    })
  })
}

# tables    the Graduation page's tables (GRADUATION_TABLES).
# shown     reactive: the scope the page shows (cedar_shown_scope()).
# active    reactive: TRUE while this tab is open.
# overlay   the Graduation page's loading overlay, by its full id.
# courses, course_codes   the course dimension, for titles.
graduationPastServer <- function(id, tables, shown, active, overlay, courses, course_codes) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    level <- credits_past_degree_level()
    at_level <- reactive({ s <- shown(); req(s, s$level); identical(as.character(s$level), level) })

    payload <- .graduation_past_payload(session, tables, shown, active, overlay, at_level)
    graduationPastTotalServer("past_total", payload, tables$dims, courses, course_codes)
    has_students <- function(p) !is.null(p) && p$meta$n_placed > 0L
    has_graduates <- function(p) !is.null(p) && nrow(p$grad_series) > 0L
    table <- function(shown, columns, ...) {
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, columns = columns, ...)
    }
    nothing <- function(msg) reactable::reactable(data.frame(Message = msg), theme = cedar_tbl_theme, compact = TRUE)

    # A status output says only why the figures are missing.
    output$status <- renderUI({
      # At another level the tab's first section has already said why.
      if (!isTRUE(at_level())) return(NULL)
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_students(p)) empty_state("No student in this scope has credits that can be read.")
    })

    output$enrolled_cards <- renderUI({
      p <- payload(); req(has_students(p))
      m <- p$meta
      fall <- fmt_term(m$latest_term)
      div(class = "finding-card-row",
          cedar_finding_card(
            paste("Past", m$line, "earned credits"), scope = paste0(fall, ", no degree yet"),
            headline = n(m$n_past), caption = paste("of the", n(m$n_placed), "students whose credits can be read"),
            cedar_segment_figure(past_degree_enrolled_parts(p), shares = TRUE, description = paste(
              n(m$n_past), "students began", fall, "with", m$line, "earned credits or more, under", m$ceiling,
              "attempted, and no degree.")),
            tags$p(class = "text-note", paste0("At least: ", n(m$n_not_readable),
                                               " more students' credits cannot be read."))))
    })

    output$program_table <- reactable::renderReactable({
      p <- payload(); req(has_students(p))
      t <- past_degree_program_table(p)
      if (nrow(t) == 0L) return(nothing("No program has enough of these students to list."))
      m <- p$meta
      recent <- p$graduates$meta$recent_terms
      # Graduates first, the program whose middle graduate finished with the
      # most credits at the top (the payload's order). With no degree plan on
      # file for any listed program, the two columns that read one are left out.
      # Fifteen number columns, each as narrow as its heading's longest word
      # allows, on two or three lines: on a window under about 1,700 pixels
      # wide the table scrolls sideways.
      w <- 84
      wide <- 98
      credits <- function(name, show = TRUE, minWidth = w) reactable::colDef(
        name = name, align = "right", na = "—", show = show, minWidth = minWidth,
        format = reactable::colFormat(digits = 0))
      has_totals <- m$n_with_total > 0L
      # The started-elsewhere rate shows with the graduates it is out of, and
      # under it the department most of them left.
      shown <- as.data.frame(t)
      table(shown, defaultPageSize = 15, searchable = TRUE, columns = list(
        label = reactable::colDef(name = "Program", minWidth = 190, cell = function(value, index) {
          if (!isTRUE(shown$completion[[index]])) return(value)
          htmltools::tagList(value, htmltools::div(class = "text-sub", "Degree completion"))
        }),
        code = reactable::colDef(name = "Code", minWidth = 64),
        completion = reactable::colDef(show = FALSE),
        n_origin = reactable::colDef(show = FALSE),
        top_origin_share = reactable::colDef(show = FALSE),
        n_graduates = cedar_count_coldef("Graduates", minWidth = wide),
        median_credits = credits("Middle graduate's credits", minWidth = wide),
        median_brought = credits("Brought from elsewhere", show = m$n_with_brought > 0L),
        asks_for = reactable::colDef(name = "The degree asks for", align = "right", na = "—", show = has_totals,
                                     minWidth = w),
        beyond = credits("Credits past that", show = has_totals),
        past_30_share = cedar_percent_coldef(paste(max(p$graduates$meta$breaks), "credits or more"), minWidth = w),
        median_credits_none = credits("Middle graduate's credits", show = m$n_with_none > 0L, minWidth = wide),
        beyond_none = credits("Credits past the total", show = has_totals && m$n_with_none > 0L),
        started_elsewhere_share = reactable::colDef(
          name = "Started in another department", minWidth = 160, align = "right", show = m$n_with_origin > 0L,
          cell = function(value, index) {
            if (is.na(value)) return("\u2014")
            pct <- function(x) paste0(formatC(100 * x, format = "f", digits = 1), "%")
            from <- shown$top_origin[[index]]
            htmltools::tagList(
              htmltools::span(class = "text-nowrap", paste(pct(value), "of", n(shown$n_origin[[index]]))),
              if (!is.na(from)) htmltools::div(class = "text-sub", paste0(
                "most from ", from, ", ", pct(shown$top_origin_share[[index]]))))
          }),
        top_origin = reactable::colDef(show = FALSE)),
        columnGroups = list(
          reactable::colGroup(name = if (length(recent) == 0L) "Graduates" else
                                paste0("Graduates, ", fmt_term(recent[[1]]), " to ", fmt_term(recent[[length(recent)]])),
                              columns = c("n_graduates", "median_credits", "median_brought", "asks_for", "beyond",
                                          "past_30_share")),
          reactable::colGroup(name = "Graduates who brought nothing", columns = c("median_credits_none", "beyond_none")),
          reactable::colGroup(name = "Where its graduates started", columns = "started_elsewhere_share")))
    })

    output$graduates_status <- renderUI({
      p <- payload(); req(p)
      if (!has_graduates(p)) empty_state("No spring's bachelor's graduates in this scope have a credit total on record.")
    })
    output$graduates_plot <- plotly::renderPlotly({ p <- payload(); req(has_graduates(p)); plot_degree_credits(p) })
    output$graduates_table <- reactable::renderReactable({
      p <- payload(); req(p)
      b <- p$graduates$by_term
      if (nrow(b) == 0L) return(nothing("No bachelor's graduate in this scope has a credit total on record."))
      breaks <- p$graduates$meta$breaks
      past <- function(at) b[[paste0("n_", at)]] / b$n
      shown <- data.frame(term = vapply(b$term, fmt_term, character(1)), n = b$n, median = b$median,
                          half = paste(round(b$q1), "to", round(b$q3)), past_15 = past(breaks[[2]]),
                          past_30 = past(breaks[[3]]), stringsAsFactors = FALSE)
      table(shown, sortable = FALSE, defaultPageSize = 12, columns = list(
        term = reactable::colDef(name = "Degree term", minWidth = 110),
        n = cedar_count_coldef("Graduates"),
        median = reactable::colDef(name = "Middle graduate's credits", align = "right",
                                   format = reactable::colFormat(digits = 0)),
        half = reactable::colDef(name = "Middle half", align = "right"),
        past_15 = cedar_percent_coldef(paste(breaks[[2]], "credits or more")),
        past_30 = cedar_percent_coldef(paste(breaks[[3]], "credits or more"))))
    })

    # Each side of the line is one whole, divided by the credit its graduates
    # brought: a card a side, its parts adding to it.
    output$graduates_brought <- renderUI({
      p <- payload(); req(p)
      split <- past_degree_graduates_brought_split(p)
      past <- p$meta$graduates_past
      if (is.null(split$past$parts) && is.null(split$fewer$parts)) {
        return(empty_state("Too few recent graduates in this scope have their credit from elsewhere on record."))
      }
      side <- function(title, half, words) {
        cedar_finding_card(
          title, scope = paste(n(half$n), "of the", n(split$n), "recent graduates"),
          if (is.null(half$parts)) {
            empty_state(paste("Too few graduates to divide by the credit they brought."))
          } else {
            cedar_segment_figure(half$parts, shares = TRUE, description = paste(
              "The", n(half$n), "recent graduates who finished with", words,
              "by how many credits they had brought from elsewhere."))
          })
      }
      div(class = "finding-card-row",
          side(paste("Finished with", past, "credits or more"), split$past, paste(past, "credits or more")),
          side(paste("Finished with fewer than", past), split$fewer, paste("fewer than", past, "credits")))
    })

    output$graduates_brought_table <- reactable::renderReactable({
      p <- payload(); req(p)
      b <- past_degree_graduates_brought(p)
      if (nrow(b) == 0L) return(nothing("No recent graduate in this scope has their credit from elsewhere on record."))
      past <- p$meta$graduates_past
      shown <- data.frame(band = ifelse(b$band == "None", "Brought none", paste("Brought", b$band)), n = b$n,
                          n_past = b$n_past, past_share = b$past_share, n_fewer = b$n - b$n_past, median = b$median,
                          stringsAsFactors = FALSE)
      table(shown, sortable = FALSE, columns = list(
        band = reactable::colDef(name = "Credit brought from elsewhere", minWidth = 160),
        n = cedar_count_coldef("Graduates"),
        n_past = cedar_count_coldef(paste("Finished with", past, "or more")),
        past_share = cedar_percent_coldef("Share of the row"),
        n_fewer = cedar_count_coldef(paste("Finished with fewer than", past)),
        median = reactable::colDef(name = "Middle graduate's credits", align = "right",
                                   format = reactable::colFormat(digits = 0))))
    })

    # ── How each part is counted ──
    output$method_enrolled <- renderUI({
      p <- payload(); req(has_students(p))
      m <- p$meta
      cedar_method_notes(
        start = paste0("We start with the students enrolled in ", fmt_term(m$latest_term), " who had no degree before it."),
        count = c(
          paste0("We add up the credits each had earned when the term began: every course passed here for credit, plus the ",
                 "credit they brought from other institutions by transfer, test or dual credit. We count those with ",
                 m$line, " or more."),
          paste0("A student who has attempted ", m$ceiling, " credits or more, here and elsewhere, passed or not, is in Past the ",
                 "Aid Limit and is not counted here.")),
        left_out = paste0(
          n(m$n_not_readable), " students are not counted, because we cannot add up their credits. They started before our ",
          "records begin, or have no record yet of credit from elsewhere (most new students in their first term). We also ",
          "leave out ", n(m$n_prior_degree), " who already had a degree."),
        caution = c(
          "The students who have been here longest are among those left out, so the true number is higher.",
          paste0("Most bachelor's degrees take ", m$line, " credits, and some take more. Where we have a program's degree plan, By ",
                 "Program shows its own total."),
          "We do not show this number for earlier falls. It would be lower in those years only because our records covered fewer students' full histories."),
        current = paste0("Registration records are complete through ", fmt_term(m$settled_edge), ", and grades are in through ",
                         fmt_term(m$graded_edge), "."),
        statistics = "graduation#three-groups")
    })
    output$method_programs <- renderUI({
      p <- payload(); req(has_students(p))
      m <- p$meta
      g <- p$graduates$meta
      cedar_method_notes(
        start = c(
          paste0("We start with the degree records: everyone awarded a bachelor's degree in the latest ", length(g$recent_terms),
                 " terms. We group them by the program of the degree. A graduate with two majors is counted under each."),
          "Each row is one program code. An online version of a program, or its pre-major, has its own code, so the same name can appear twice."),
        count = c(
          "Credits at graduation are the total on the degree record, including credit from other institutions. We show the middle graduate (the median): half finished with more and half with fewer.",
          "Brought from elsewhere is the middle graduate's credit from other institutions, among the graduates who have it on record.",
          if (m$n_with_total == 0L) "\"The degree asks for\" is blank, because none of these programs has a degree plan on file." else paste0(
            "\"The degree asks for\" is the total in the current catalog, from the program's degree plan. ", n(m$n_with_total), " of the ",
            n(nrow(p$programs)), " programs listed have a plan on file. The others show a dash, and their degrees may ask for more than ",
            m$line, ".",
            if (m$n_total_draft > 0L) paste0(" For ", n(m$n_total_draft), " of them the plan is a draft from the catalog that no one has reviewed yet.") else ""),
          "Credits past that is the middle graduate's total minus what the degree asks for.",
          "Graduates who brought nothing have no credit from other institutions on record, so every credit past the total was taken here.",
          paste0("A program is marked degree completion when its middle graduate brought ", PAST_DEGREE_COMPLETION_BROUGHT,
                 " credits or more, half of a ", m$line, "-credit degree. ", n(m$n_completion), " of the programs listed are marked."),
          paste0("Where its graduates started uses the department of each graduate's first major here. A pre-major counts as its ",
                 "department. We show the share who started in a different department, and the one most of them started in. We can ",
                 "do this only for graduates whose whole record here is in our data.")),
        compare = "The table starts with the program whose middle graduate finished with the most credits. Sorting by the number of students would put the largest programs first.",
        left_out = paste0("A program is listed if it has at least ", m$min_list, " graduates in those terms. Figures about credit brought, ",
                          "graduates who brought nothing, and where graduates started each need at least ", m$min_n, " graduates."),
        caution = c(
          "Credits past the total are not wasted credits. They include a second major or a minor, a change of major, and credit brought from elsewhere that did not count toward the degree.",
          "The catalog total is today's. A graduate may have started under a different one.",
          if (m$n_two_totals > 0L) paste0(
            n(m$n_two_totals), if (m$n_two_totals == 1L) " program offers" else " programs offer",
            " two degrees with different totals (a B.A. and a B.S.). We show both totals and no difference, because the table does not separate their graduates.")),
        statistics = "graduation#credits-at-graduation")
    })
    output$method_graduates <- renderUI({
      p <- payload(); req(p)
      g <- p$graduates$meta
      cedar_method_notes(
        start = paste0("We start with the degree records: every student awarded a bachelor's degree through ", fmt_term(g$degree_edge),
                       ". Each student counts once, at their latest bachelor's degree."),
        count = c(
          "For each graduate we take the total credits on the degree record. It includes credit from other institutions.",
          "The chart shows spring graduates, the largest group each year. The table has every term.",
          paste0("For By the Credit They Brought, we take the graduates of the latest ", length(g$recent_terms), " terms and split them in ",
                 "two: those who finished with ", p$meta$graduates_past, " credits or more, and those who finished with fewer. We then ",
                 "divide each half by how much credit they had brought from other institutions. The parts of each half add to 100%."),
          "The table under those figures counts the same graduates the other way: for each amount of credit brought, what share finished well past 120. Those shares do not add to 100%, because each row is out of its own graduates."),
        compare = paste0("The name of each part says whether its share is rising, falling or steady. To decide, we fit a straight line through ",
                         "the springs. We call it rising or falling only when the yearly change is larger than chance and the ",
                         "usual ups and downs would explain (more than two standard errors)."),
        left_out = c(
          paste0(n(g$n_enrolled_after), " graduates who came back as undergraduates after their degree. The total on their record includes the later credit, so we cannot tell what they finished with."),
          paste0(n(g$n_no_total), if (g$n_no_total == 1L) " graduate" else " graduates", " with no total on record, and ", n(g$n_no_record), " with no undergraduate term on record to tell us their campus and college."),
          paste0("Each half of By the Credit They Brought needs at least ", p$meta$min_n, " graduates with their credit from elsewhere on record.")),
        caution = paste0(n(g$n_under_line), " graduates have fewer than ", g$line, " credits on record. A ", g$line, "-credit degree cannot be ",
                         "awarded for fewer, so their records are incomplete. We show them as their own part."),
        statistics = "graduation#credits-at-graduation")
    })

    payload
  })
}
