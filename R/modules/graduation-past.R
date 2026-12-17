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
      tags$ul(
        tags$li(paste0("Students enrolled in ", fmt_term(m$latest_term), " who had been awarded no degree before it. ",
                       "Credits are those earned before the term began: every course passed here with a grade ",
                       "that earns credit, plus the credit brought from elsewhere (transfer, test and dual credit).")),
        tags$li(paste0(m$line, " credits is what a bachelor's degree asks for in general. A program may ask for ",
                       "more: By Program shows a program's own total beside its graduates' credits where its ",
                       "degree plan is on file, and a dash where it is not.")),
        tags$li(paste0("Not counted, because their credits cannot be read: ", n(m$n_not_readable), " students whose ",
                       "record began before the class lists, or whose credit from elsewhere is not on record yet ",
                       "(most new students in their first term). The students who have been here longest are among ",
                       "them, so each count here is a floor. ", n(m$n_prior_degree),
                       " who already held a degree are left out.")),
        tags$li(paste0("A student at ", m$ceiling, " attempted credits or more, counting every credit attempted ",
                       "here and elsewhere, passed or not, is in Past the Aid Limit and is not counted here.")),
        tags$li(paste0("Enrollment is settled through ", fmt_term(m$settled_edge), " and grades are posted through ",
                       fmt_term(m$graded_edge), ". The count is not drawn fall by fall: an earlier fall would be ",
                       "lower only because fewer records could be read then.")))
    })
    output$method_programs <- renderUI({
      p <- payload(); req(has_students(p))
      m <- p$meta
      g <- p$graduates$meta
      tags$ul(
        tags$li(paste0("A program is a major code, so two codes that share a name are two rows (an online program, ",
                       "or a pre-major, beside the main one). A student is counted under the primary major on ",
                       "record that term.")),
        tags$li(paste0("The program's students enrolled in this group now, and where last fall's were a year ",
                       "later, are in Which Programs above.")),
        tags$li(paste0("The table opens with the program whose middle graduate finished with the most credits; ",
                       "any column sorts it. Ranked by students it would list the largest programs.")),
        tags$li(paste0("Graduates are those awarded a bachelor's degree in the program in the latest ",
                       length(g$recent_terms), " degree terms, by the total credits on their degree record. The ",
                       "middle graduate is the median: half finished with more. A graduate with two majors is ",
                       "counted under each. A program needs ", m$min_list, " graduates for its middle to show.")),
        tags$li(if (m$n_with_total == 0L) "No listed program has a degree plan on file, so none shows what its degree asks for." else paste0(
          "The degree asks for is the total credits in the current catalog, from the program's degree plan in ",
          "Degree Explorer, which cites the catalog page it was read from. ", n(m$n_with_total), " of the ",
          n(nrow(p$programs)), " programs listed have a plan on file; the rest show a dash, and their graduates ",
          "may simply be asked for more than ", m$line, ". ",
          if (m$n_total_draft > 0L) paste0("For ", n(m$n_total_draft), " of them the plan is a draft read from ",
                                           "the catalog and not yet reviewed. "),
          "It is today's total, not the one a graduate entered under.")),
        tags$li(paste0("Brought from elsewhere is the middle graduate's credit from other institutions (transfer, ",
                       "test and dual credit), among the graduates with it on record; it needs ", m$min_n,
                       " of them to show. A program whose graduates finish far past the degree and brought much ",
                       "of it with them carries credit from before they came, not credit piled up here.")),
        tags$li(paste0("Credits past that is the middle graduate's credits less that total. ",
                       if (m$n_two_totals > 0L) paste0(
                         n(m$n_two_totals), if (m$n_two_totals == 1L) " program has" else " programs have",
                         " two degrees that ask for different totals (a B.A. and a B.S.): both are shown, and no ",
                         "difference, because the table does not separate their graduates. "),
                       "It is not a count of wasted credits: credit brought from elsewhere, a second major or ",
                       "a minor, and a change of major are all in it.")),
        tags$li(paste0("Graduates who brought nothing are the program's graduates with no credit from other ",
                       "institutions on record: every credit on their degree record was taken here, so their ",
                       "credits past the total were taken here too. It needs ", m$min_n, " of them to show, ",
                       "and the difference needs one total, as above.")),
        tags$li(paste0("Degree completion marks a program whose middle graduate brought ",
                       PAST_DEGREE_COMPLETION_BROUGHT, " credits or more from elsewhere, half of the ", m$line,
                       " a bachelor's degree asks for: most of its students begin their degree somewhere else. ",
                       n(m$n_completion), " of the programs listed are marked.")),
        tags$li(paste0("Where its graduates started reads the department of each graduate's first major on record ",
                       "(a pre-major counts as its department's), for the graduates whose whole record is in the ",
                       "class lists; for anyone else the first major on record need not be their first. Started in ",
                       "another department is the share whose first department was not their department at the ",
                       "degree, out of the graduates it can be read for; under it is the department most of them ",
                       "started in, and its share of them. Each needs ", m$min_n, " graduates.")),
        tags$li(paste0("Listed: a program with ", m$min_list, " graduates in those degree terms.")))
    })
    output$method_graduates <- renderUI({
      p <- payload(); req(p)
      g <- p$graduates$meta
      tags$ul(
        tags$li(paste0("Students awarded a bachelor's degree through ", fmt_term(g$degree_edge), ", once each, at ",
                       "their latest bachelor's degree, by the total credits earned on the degree record: credit ",
                       "from elsewhere included. The chart draws spring graduates, the largest group each year; ",
                       "the table lists every degree term.")),
        tags$li(paste0("That total is the registrar's as of the latest data pull, not as of the day the degree was ",
                       "awarded. So ", n(g$n_enrolled_after), " graduates who enrolled as undergraduates again ",
                       "afterwards are left out: their total holds the later credit.")),
        tags$li(paste0("Also left out: ", n(g$n_no_total), " with no total on record and ", n(g$n_no_record),
                       " with no undergraduate term on record to place them by campus and college. ",
                       n(g$n_under_line), " graduates' totals are under ", g$line, ", which a degree that asks for ",
                       g$line, " cannot be: those records are not whole. They are kept and drawn as their own part.")),
        tags$li("Each part's name says whether its share of graduates is rising, falling or neither across the springs shown."),
        tags$li(paste0("By the credit they brought reads the graduates of the latest ", length(g$recent_terms),
                       " degree terms who have their credit from other institutions on record (transfer, test and ",
                       "dual credit), once each. They are split at ", p$meta$graduates_past, " credits: those who ",
                       "finished with that many or more, and those who finished with fewer. Each side is divided by ",
                       "the credit its graduates brought, so a side's parts add to 100%; a side needs ", p$meta$min_n,
                       " graduates. A graduate who brought nothing took every credit here, so that part of the ",
                       "first side cannot be put down to credit from elsewhere.")),
        tags$li(paste0("The table under the figures reads the same graduates the other way, a row for each amount ",
                       "of credit brought: its share is of the row's graduates, needs ", p$meta$min_n,
                       " of them, and does not add to 100% down the column.")))
    })

    payload
  })
}
