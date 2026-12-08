# Bird's Eye > Graduation > Has the Credits: its past-120 sections (nested in modules/graduation.R)
#
# The middle of the page's three groups has the credits a bachelor's degree
# asks for and no degree. After the sections every group's tab has
# (modules/graduation-group.R), this adds what is particular to it: how far
# past 120 this fall's students are and where their credits came from; the
# programs, by the credits their graduates finished with beside what each
# degree asks for, and the students each has in the group now; what a
# program's graduates furthest past its total took more often than its others
# (graduationPastTotalUI(), modules/graduation-past-total.R); what the
# group's students took, for every program or one; and each spring's
# graduates by the credits on their degree record. Past the Aid Limit gets
# one section from the same payload: where this fall's students past the
# ceiling got their credits (graduationLimitSourcesUI()).
#
# The module holds no analysis: it reads the Graduation page's level, home
# campuses and colleges, calls build_credits_past_degree()
# (features/credits-past-degree.R) over the scope's shared credit standing
# (graduation_standing_job()) and lays out its payload. A scope is built
# once and shared by every session; the opening scope is built when the app
# starts (graduation_preload_jobs()).
#
# Exported functions:
#   graduationPastUI(id)
#   graduationLimitSourcesUI(id), graduationLimitSourcesServer(id, tables, shown, active, overlay)
#   graduationPastServer(id, tables, shown, active, overlay, courses, course_codes)
#   graduation_past_job()   the shared result's key and build

graduationPastUI <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("status")),
    dashboard_section(
      "How Far Past 120",
      "How far past 120 earned credits are this fall's students in this group, and where did those credits come from?",
      method = uiOutput(ns("method_enrolled")), concept = "graduation.past-120-enrolled",
      uiOutput(ns("enrolled_cards"))
    ),
    dashboard_section(
      "By Program",
      "In which programs do graduates finish with the most credits, how far is that past what the degree asks for, and how many students are in this group there now?",
      method = uiOutput(ns("method_programs")), concept = "graduation.past-120-programs",
      reactable::reactableOutput(ns("program_table"))
    ),
    graduationPastTotalUI(ns("past_total")),
    dashboard_section(
      "What They Took",
      "Which courses did this group's students take most, and were those courses in their own major's department?",
      method = uiOutput(ns("method_courses")), concept = "graduation.past-120-courses",
      fluidRow(column(5, selectInput(ns("course_program"), "Program", choices = c("Every program" = "all"), selected = "all"))),
      uiOutput(ns("course_mix")),
      reactable::reactableOutput(ns("course_table"))
    ),
    dashboard_section(
      "Credits at Graduation",
      "How many credits had each spring's bachelor's graduates earned when they finished?",
      method = uiOutput(ns("method_graduates")), concept = "graduation.credits-at-graduation",
      uiOutput(ns("graduates_status")),
      plotly::plotlyOutput(ns("graduates_plot"), height = "400px"),
      cedar_data_panel(reactable::reactableOutput(ns("graduates_table")),
                       description = "Each degree term: graduates, the middle graduate's credits, and the shares past 135 and 150.")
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

# Where one group's credits came from: the average brought from elsewhere,
# earned here, and attempted and not earned, over the students by how much
# they brought. `who` names the students ("past 120").
.graduation_sources_card <- function(p, group, who) {
  src <- past_degree_sources(p, group)
  whole <- function(x) if (is.na(x)) "—" else sprintf("%.0f", x)
  cedar_finding_card(
    "Where their credits came from", scope = paste("the", fmt_count(src$n), "students", who),
    headline = whole(src$mean_brought),
    caption = paste0("credits brought from elsewhere on average, ", whole(src$mean_here), " earned here and ",
                     whole(src$mean_not_earned), " attempted and not earned"),
    cedar_segment_figure(past_degree_brought_parts(p, group), shares = TRUE, description = paste(
      "The students", who, "by how many credits they brought from elsewhere.")))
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
                                               " more students' credits cannot be read."))),
          .graduation_sources_card(p, "credits", paste("past", m$line)))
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
        top_origin = reactable::colDef(show = FALSE),
        n_past = cedar_count_coldef(paste("Past", m$line), minWidth = w),
        past_share = cedar_percent_coldef(paste("Of its students past", m$near), minWidth = w),
        n_then = cedar_count_coldef("Students", minWidth = w),
        degree_share = cedar_percent_coldef("Awarded a degree", minWidth = w),
        enrolled_share = cedar_percent_coldef("Still enrolled", minWidth = w),
        gone_share = cedar_percent_coldef("Not enrolled", minWidth = w)),
        columnGroups = list(
          reactable::colGroup(name = if (length(recent) == 0L) "Graduates" else
                                paste0("Graduates, ", fmt_term(recent[[1]]), " to ", fmt_term(recent[[length(recent)]])),
                              columns = c("n_graduates", "median_credits", "median_brought", "asks_for", "beyond",
                                          "past_30_share")),
          reactable::colGroup(name = "Graduates who brought nothing", columns = c("median_credits_none", "beyond_none")),
          reactable::colGroup(name = "Where its graduates started", columns = "started_elsewhere_share"),
          reactable::colGroup(name = paste("Enrolled in", fmt_term(m$latest_term)),
                              columns = c("n_past", "past_share")),
          reactable::colGroup(name = if (is.null(m$followed_term)) "A year later" else
                                paste0("A year later (in the group in ", fmt_term(m$followed_term), ")"),
                              columns = c("n_then", "degree_share", "enrolled_share", "gone_share"))))
    })

    # What They Took narrows to one program: the choices are the programs
    # with enough students past the line that fall, kept across a new scope
    # when the program is still offered.
    observeEvent(payload(), {
      p <- payload(); req(has_students(p))
      progs <- past_degree_course_programs(p, tables$dims)
      choices <- c("Every program" = "all", stats::setNames(
        progs$code, paste0(progs$label, " (", progs$code, "), ", n(progs$n_students), " students")))
      held <- isolate(input$course_program)
      updateSelectInput(session, "course_program", choices = choices,
                        selected = if (!is.null(held) && held %in% progs$code) held else "all")
    })
    course_view <- reactive({
      p <- payload(); req(has_students(p))
      chosen <- input$course_program
      past_degree_course_view(p, if (!is.null(chosen) && chosen %in% p$standing$course_mix_by_major$primary_major_code)
                                   chosen else NULL)
    })

    output$course_mix <- renderUI({
      p <- payload(); req(has_students(p))
      v <- course_view()
      mix <- v$mix
      past <- mix[mix$group == "past", ]
      near <- mix[mix$group == "near", ]
      if (nrow(past) == 0L || past$n_courses == 0L) {
        return(empty_state("No fall in this scope has posted grades and students past the line."))
      }
      m <- p$meta
      beside <- function(col) if (nrow(near) == 1L && near$n_courses > 0L) {
        paste0(" · ", scales::percent(near[[col]] / near$n_courses, accuracy = 0.1), " for ",
               if (is.null(v$major)) "students" else "its students", " with ", m$near, " to ", m$line - 1, " credits")
      } else ""
      cedar_meter_list(tibble::tibble(
        label = c("In their own major's department", "Numbered 300 or above"),
        share = c(past$n_own_dept, past$n_upper) / past$n_courses,
        text = paste0("of the ", n(past$n_courses), " courses they took in ", fmt_term(m$course_term),
                      c(beside("n_own_dept"), beside("n_upper")))))
    })
    output$course_table <- reactable::renderReactable({
      p <- payload(); req(has_students(p))
      v <- course_view()
      listed <- v$courses
      if (nrow(listed) == 0L) return(nothing("No course was taken by enough of these students to list."))
      titles <- describe_courses(listed$subject_course, courses, course_codes)
      shown <- data.frame(course = listed$subject_course,
                          title = titles$title[match(listed$subject_course, titles$subject_course)],
                          campus = listed$campus, n = listed$n_students, share = listed$share_pct / 100,
                          own = listed$n_own_dept, stringsAsFactors = FALSE)
      table(shown, defaultPageSize = 15, searchable = TRUE, columns = list(
        course = reactable::colDef(name = "Course", minWidth = 110),
        title = reactable::colDef(name = "Title", minWidth = 220, na = "—"),
        campus = reactable::colDef(name = "Campus"),
        n = cedar_count_coldef("Students"),
        share = cedar_percent_coldef(if (is.null(v$major)) "Of this group's students" else "Of the program's students in this group"),
        own = cedar_count_coldef("Of them, majors in the course's department")))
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
        tags$li(paste0("Of its students past ", m$near, " is the share of the program's students with ", m$near,
                       " earned credits or more and under ", m$ceiling, " attempted who are already past ", m$line,
                       ": it says how usual it is in that program to still be enrolled past ", m$line,
                       ". It needs ", m$min_n, " such students to show.")),
        tags$li(if (is.null(m$followed_term)) "No fall can be followed for a year yet." else paste0(
          "A year later reads the program's students who began ", fmt_term(m$followed_term), " in this group",
          ": the latest fall whose next fall is settled with its degrees posted. It needs ", m$min_n,
          " students to show.")),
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
        tags$li(paste0("Listed: a program with ", m$min_list, " students in this group or ", m$min_list,
                       " graduates. ", n(m$n_majors_unlisted), " more programs hold ", n(m$n_past_unlisted),
                       " of the group's students.")))
    })
    output$method_courses <- renderUI({
      p <- payload(); req(has_students(p), !is.null(p$meta$course_term))
      m <- p$meta
      tags$ul(
        tags$li(paste0("The ", n(p$standing$meta$n_course_students), " students who began ", fmt_term(m$course_term),
                       " in this group: the latest fall with posted grades. A course counts if they finished it ",
                       "or withdrew late; a course dropped early does not. The figures beside them are for the ",
                       "students close to a degree that fall.")),
        tags$li(paste0("Courses are listed by the campus that taught them. A course's department is the one its ",
                       "subject belongs to; a student's is their primary major's.")),
        tags$li(paste0("A course taken by fewer than ", m$min_n, " of these students is not listed. With a ",
                       "program chosen, the list and the two bars are that program's students alone (its primary ",
                       "major that fall), and a course needs ", p$standing$meta$min_major_n, " of them. The ",
                       "programs offered have ", m$min_list, " students or more in this group that fall.")),
        tags$li("What a student took is not what they were required to take: the data holds registrations, not degree audits."))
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
        tags$li("Each part's name says whether its share of graduates is rising, falling or neither across the springs shown."))
    })

    payload
  })
}

# ── Past the Aid Limit: where their credits came from ───────────────────────

graduationLimitSourcesUI <- function(id) {
  ns <- NS(id)
  dashboard_section(
    "Where Their Credits Came From",
    "Of this fall's students past the aid limit, how many of their credits did they bring from elsewhere, earn here, or attempt and not earn?",
    method = uiOutput(ns("method")), concept = "graduation.limit-credit-sources",
    uiOutput(ns("card"))
  )
}

# Arguments as graduationPastServer() takes them; `active` is TRUE while Past
# the Aid Limit is open.
graduationLimitSourcesServer <- function(id, tables, shown, active, overlay) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    level <- credits_past_degree_level()
    at_level <- reactive({ s <- shown(); req(s, s$level); identical(as.character(s$level), level) })
    payload <- .graduation_past_payload(session, tables, shown, active, overlay, at_level)

    output$card <- renderUI({
      s <- shown(); req(s, s$level)
      if (!isTRUE(at_level())) {
        return(empty_state(paste("Read for", tolower(CEDAR_STUDENT_LEVEL_LABELS[[level]]),
                                 "students only, the level a bachelor's degree is earned at.")))
      }
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      src <- past_degree_sources(p, "limit")
      if (src$n == 0L) return(empty_state("No student enrolled this fall in this scope is past the aid limit with credits that can be read."))
      div(class = "finding-card-row",
          .graduation_sources_card(p, "limit", paste("past", p$meta$ceiling, "attempted")))
    })

    output$method <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      src <- past_degree_sources(p, "limit")
      tags$ul(
        tags$li(paste0("Students enrolled in ", fmt_term(m$latest_term), " with no degree who had attempted ",
                       m$ceiling, " credits or more when it began, here and elsewhere, passed or not: the credits ",
                       "where financial aid generally stops.")),
        tags$li(paste0("Brought from elsewhere is credit earned at other institutions (transfer, test and dual ",
                       "credit); earned here is every course passed here with a grade that earns credit; attempted ",
                       "and not earned is the rest of what they attempted: courses here that earned no credit, and ",
                       "credit attempted elsewhere that was not earned. A course dropped here, early or late, is not ",
                       "attempted credit. The three add up to the attempted credits the aid limit reads. Each is the ",
                       "average of the students counted.")),
        tags$li(paste0(n(src$n_attempted), " of the ", n(src$n), " have their attempted credit from elsewhere on ",
                       "record; attempted and not earned is averaged over them.")),
        tags$li(paste0("Not counted, because their credits cannot be read: ", n(m$n_not_readable), " students ",
                       "enrolled that fall whose record began before the class lists or whose credit from elsewhere ",
                       "is not on record yet. The students who have been here longest are among them.")))
    })
  })
}
