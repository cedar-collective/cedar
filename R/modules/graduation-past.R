# Bird's Eye > Graduation > Past 120 Credits (nested in modules/graduation.R)
#
# Who has more credits than a bachelor's degree asks for, in which programs,
# and what are they taking? This fall's students past 120 earned credits with
# no degree and where their credits came from; the programs, by the credits
# their graduates finished with beside what each degree asks for, and the
# students each has past 120 now; where the
# students at each number of credits were a year later; what the students
# past 120 took; and each spring's graduates by the credits on their degree
# record.
#
# The module holds no analysis: it reads the Graduation page's level, home
# campuses and colleges, calls build_credits_past_degree()
# (features/credits-past-degree.R) and lays out its payload. A scope is built
# once and shared by every session; the opening scope is built when the app
# starts (graduation_preload_jobs()).
#
# Exported functions:
#   graduationPastUI(id)
#   graduationPastServer(id, tables, shown, active, overlay, courses, course_codes)
#   graduation_past_job()   the shared result's key and build

graduationPastUI <- function(id) {
  ns <- NS(id)
  tagList(
    subtab_header(
      "Past 120 Credits",
      "Who has more credits than a bachelor's degree asks for, in which programs, and what are they taking?",
      method = uiOutput(ns("method")), concept = "graduation.past-120"),
    uiOutput(ns("status")),
    dashboard_section(
      "Enrolled Past 120",
      "How many students began this fall with 120 earned credits or more and no degree, and where did those credits come from?",
      method = uiOutput(ns("method_enrolled")), concept = "graduation.past-120-enrolled",
      uiOutput(ns("enrolled_cards"))
    ),
    dashboard_section(
      "By Program",
      "In which programs do graduates finish with the most credits, how far is that past what the degree asks for, and how many students are past 120 there now?",
      method = uiOutput(ns("method_programs")), concept = "graduation.past-120-programs",
      reactable::reactableOutput(ns("program_table"))
    ),
    dashboard_section(
      "A Year Later",
      "A year after beginning a fall with each number of credits, how many students had a degree, were still enrolled, or were not enrolled?",
      method = uiOutput(ns("method_later")), concept = "graduation.past-120-later",
      # The section's own control: it acts at once.
      radioButtons(ns("measure"), "Show", choices = c("Students" = "count", "Share of each group" = "share"),
                   selected = "count", inline = TRUE),
      uiOutput(ns("later_status")),
      plotly::plotlyOutput(ns("later_plot"), height = "460px"),
      cedar_data_panel(reactable::reactableOutput(ns("later_table")),
                       description = "Each group of students: how many were followed, and where they were a year later.")
    ),
    dashboard_section(
      "What They Took",
      "Which courses did the students past 120 credits take most, and were those courses in their own major's department?",
      method = uiOutput(ns("method_courses")), concept = "graduation.past-120-courses",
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
  list(key = list("graduation_past", scope$level, scope$campus, scope$college),
       build = function() build_credits_past_degree(
         tables$student_terms, tables$programs, tables$degrees, tables$attempts, tables$dims,
         degree_totals = degree_credit_totals(tables$boards),
         opt = list(student_level = scope$level, campus = scope$campus, college = scope$college,
                    data_edges = tables$edges)))
}

# tables    the Graduation page's tables (GRADUATION_TABLES).
# shown     reactive: the scope the page shows (cedar_shown_scope()).
# active    reactive: TRUE while this tab is open.
# overlay   the Graduation page's loading overlay, by its full id.
# courses, course_codes   the course dimension, for titles.
# Returns the payload reactive, for the page's scope bar.
graduationPastServer <- function(id, tables, shown, active, overlay, courses, course_codes) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    level <- credits_past_degree_level()
    at_level <- reactive({ s <- shown(); req(s, s$level); identical(as.character(s$level), level) })

    payload <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$level, at_level())
      job <- graduation_past_job(tables, s$level, s$campus, s$college)
      cedar_shared_result_loading(session, overlay, job$key, report_type = "graduation_past", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("Past 120 Credits:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })
    has_students <- function(p) !is.null(p) && p$meta$n_placed > 0L
    has_followed <- function(p) has_students(p) && !is.null(p$meta$followed_term) &&
      any(past_degree_outcome_rows(p)$n_followed >= p$meta$min_n)
    has_graduates <- function(p) !is.null(p) && nrow(p$grad_series) > 0L
    table <- function(shown, columns, ...) {
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, columns = columns, ...)
    }
    nothing <- function(msg) reactable::reactable(data.frame(Message = msg), theme = cedar_tbl_theme, compact = TRUE)

    # A status output says only why the figures are missing.
    output$status <- renderUI({
      if (!isTRUE(at_level())) {
        return(empty_state(paste0("120 credits is the line a bachelor's degree asks for: choose ",
                                  CEDAR_STUDENT_LEVEL_LABELS[[level]], " as the student level.")))
      }
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_students(p)) empty_state("No student in this scope has credits that can be read.")
    })

    output$enrolled_cards <- renderUI({
      p <- payload(); req(has_students(p))
      m <- p$meta
      fall <- fmt_term(m$latest_term)
      both <- tibble::tibble(n = c(m$n_past_both, m$n_past_ceiling - m$n_past_both), tone = c("critical", "neutral"),
                             label = c(paste("also past", m$line, "earned"), paste("under", m$line, "earned")),
                             detail = NA_character_)
      div(class = "finding-card-row",
          cedar_finding_card(
            paste("Past", m$line, "earned credits"), scope = paste0(fall, ", no degree yet"),
            headline = n(m$n_past), caption = paste("of the", n(m$n_placed), "students whose credits can be read"),
            cedar_segment_figure(past_degree_enrolled_parts(p), shares = TRUE, description = paste(
              n(m$n_past), "students began", fall, "with", m$line, "earned credits or more and no degree.")),
            tags$p(class = "text-note", paste0("At least: ", n(m$n_not_readable),
                                               " more students' credits cannot be read."))),
          cedar_finding_card(
            "Where their credits came from", scope = paste("the", n(m$n_past), "students past", m$line),
            headline = sprintf("%.0f", m$mean_brought),
            caption = paste0("credits brought from elsewhere on average, and ", sprintf("%.0f", m$mean_here),
                             " earned here"),
            cedar_segment_figure(past_degree_brought_parts(p), shares = TRUE, description = paste(
              "The students past", m$line, "credits by how many they brought from elsewhere."))),
          cedar_finding_card(
            paste("Past", m$ceiling, "attempted credits"), scope = paste0(fall, ", no degree yet"), warn = TRUE,
            headline = n(m$n_past_ceiling), caption = "at the line where aid generally stops",
            cedar_segment_figure(both, shares = TRUE, description = paste(
              n(m$n_past_both), "of the", n(m$n_past_ceiling), "students past", m$ceiling,
              "attempted credits are also past", m$line, "earned."))))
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
      # Twelve number columns: each narrow enough for the three groups to sit
      # side by side on a desktop window, its heading on two or three lines.
      w <- 84
      credits <- function(name, show = TRUE) reactable::colDef(
        name = name, align = "right", na = "—", show = show, minWidth = w, format = reactable::colFormat(digits = 0))
      has_totals <- m$n_with_total > 0L
      table(as.data.frame(t), defaultPageSize = 15, searchable = TRUE, columns = list(
        label = reactable::colDef(name = "Program", minWidth = 190),
        code = reactable::colDef(name = "Code", minWidth = 64),
        n_graduates = cedar_count_coldef("Graduates", minWidth = w),
        median_credits = credits("Middle graduate's credits"),
        asks_for = reactable::colDef(name = "The degree asks for", align = "right", na = "—", show = has_totals,
                                     minWidth = w),
        beyond = credits("Credits past that", show = has_totals),
        past_30_share = cedar_percent_coldef(paste(max(p$graduates$meta$breaks), "credits or more"), minWidth = w),
        n_past = cedar_count_coldef(paste("Past", m$line), minWidth = w),
        past_share = cedar_percent_coldef(paste("Of its students past", m$near), minWidth = w),
        n_ceiling = cedar_count_coldef(paste("Also past", m$ceiling, "attempted"), minWidth = w),
        n_then = cedar_count_coldef("Students", minWidth = w),
        degree_share = cedar_percent_coldef("Awarded a degree", minWidth = w),
        enrolled_share = cedar_percent_coldef("Still enrolled", minWidth = w),
        gone_share = cedar_percent_coldef("Not enrolled", minWidth = w)),
        columnGroups = list(
          reactable::colGroup(name = if (length(recent) == 0L) "Graduates" else
                                paste0("Graduates, ", fmt_term(recent[[1]]), " to ", fmt_term(recent[[length(recent)]])),
                              columns = c("n_graduates", "median_credits", "asks_for", "beyond", "past_30_share")),
          reactable::colGroup(name = paste("Enrolled in", fmt_term(m$latest_term)),
                              columns = c("n_past", "past_share", "n_ceiling")),
          reactable::colGroup(name = if (is.null(m$followed_term)) "A year later" else
                                paste0("A year later (past ", m$line, " in ", fmt_term(m$followed_term), ")"),
                              columns = c("n_then", "degree_share", "enrolled_share", "gone_share"))))
    })

    output$later_status <- renderUI({
      p <- payload(); req(has_students(p))
      if (!has_followed(p)) empty_state("No fall in this scope can be followed for a year yet.")
    })
    output$later_plot <- plotly::renderPlotly({
      p <- payload(); req(has_followed(p)); plot_past_degree_outcomes(p, input$measure %||% "count")
    })
    output$later_table <- reactable::renderReactable({
      p <- payload(); req(has_students(p))
      if (!has_followed(p)) return(nothing("No fall in this scope can be followed for a year yet."))
      o <- past_degree_outcome_rows(p)
      shown <- data.frame(group = o$group, n = o$n_followed, n_degree = o$n_degree, degree = o$degree_pct / 100,
                          n_enrolled = o$n_enrolled, enrolled = o$enrolled_pct / 100, n_gone = o$n_gone,
                          gone = o$gone_pct / 100, stringsAsFactors = FALSE)
      table(shown, sortable = FALSE, pagination = FALSE, columns = list(
        group = reactable::colDef(name = paste("Credits entering", fmt_term(p$meta$followed_term)), minWidth = 190),
        n = cedar_count_coldef("Students followed"),
        n_degree = cedar_count_coldef("Students"), degree = cedar_percent_coldef("Share"),
        n_enrolled = cedar_count_coldef("Students"), enrolled = cedar_percent_coldef("Share"),
        n_gone = cedar_count_coldef("Students"), gone = cedar_percent_coldef("Share")),
        columnGroups = list(
          reactable::colGroup(name = PAST_DEGREE_OUTCOMES[["degree"]], columns = c("n_degree", "degree")),
          reactable::colGroup(name = PAST_DEGREE_OUTCOMES[["enrolled"]], columns = c("n_enrolled", "enrolled")),
          reactable::colGroup(name = PAST_DEGREE_OUTCOMES[["gone"]], columns = c("n_gone", "gone"))))
    })

    output$course_mix <- renderUI({
      p <- payload(); req(has_students(p))
      mix <- p$standing$course_mix
      past <- mix[mix$group == "past", ]
      near <- mix[mix$group == "near", ]
      if (nrow(past) == 0L || past$n_courses == 0L) {
        return(empty_state("No fall in this scope has posted grades and students past the line."))
      }
      m <- p$meta
      beside <- function(col) if (nrow(near) == 1L && near$n_courses > 0L) {
        paste0(" · ", scales::percent(near[[col]] / near$n_courses, accuracy = 0.1), " for students with ",
               m$near, " to ", m$line - 1, " credits")
      } else ""
      cedar_meter_list(tibble::tibble(
        label = c("In their own major's department", "Numbered 300 or above"),
        share = c(past$n_own_dept, past$n_upper) / past$n_courses,
        text = paste0("of the ", n(past$n_courses), " courses they took in ", fmt_term(m$course_term),
                      c(beside("n_own_dept"), beside("n_upper")))))
    })
    output$course_table <- reactable::renderReactable({
      p <- payload(); req(has_students(p))
      listed <- p$standing$courses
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
        share = cedar_percent_coldef(paste("Of the students past", p$meta$line)),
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
    output$method <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      tags$ul(
        tags$li(paste0("Three groups, never added together: the students enrolled now, the same kind of students ",
                       "a year on, and the graduates. The first two are counted from the class lists term by ",
                       "term, which can be done only for students whose whole record is in them. The graduates ",
                       "are read from the total on the degree record, which is there for every graduate.")),
        tags$li(paste0(m$line, " credits is what a bachelor's degree asks for in general. A program may ask for ",
                       "more: By Program shows a program's own total beside its graduates' credits where its ",
                       "degree plan is on file, and a dash where it is not.")),
        tags$li(paste0("The Home campus and College boxes above apply here; the Far along means box does not. ",
                       "A student is counted at their home campus and their primary major's college in the term ",
                       "in question.")))
    })
    output$method_enrolled <- renderUI({
      p <- payload(); req(has_students(p))
      m <- p$meta
      tags$ul(
        tags$li(paste0("Students enrolled in ", fmt_term(m$latest_term), " who had been awarded no degree before it. ",
                       "Credits are those earned before the term began: every course passed here with a grade ",
                       "that earns credit, plus the credit brought from elsewhere (transfer, test and dual credit).")),
        tags$li(paste0("Not counted, because their credits cannot be read: ", n(m$n_not_readable), " students whose ",
                       "record began before the class lists, or whose credit from elsewhere is not on record yet ",
                       "(most new students in their first term). The students who have been here longest are among ",
                       "them, so each count here is a floor. ", n(m$n_prior_degree),
                       " who already held a degree are left out.")),
        tags$li(paste0(m$ceiling, " attempted credits counts every credit attempted, here and elsewhere, passed ",
                       "or not. It is a general standard for aid, computed here: the data holds no record of ",
                       "anyone's aid, so this is who would no longer meet the standard, not who lost aid.")),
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
                       " earned credits or more who are already past ", m$line, ": it says how usual it is in ",
                       "that program to still be enrolled past ", m$line, ". It needs ", m$min_n,
                       " such students to show.")),
        tags$li(if (is.null(m$followed_term)) "No fall can be followed for a year yet." else paste0(
          "A year later reads the program's students who began ", fmt_term(m$followed_term), " past ", m$line,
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
        tags$li(paste0("Credits past that is the middle graduate's credits less that total. ",
                       if (m$n_two_totals > 0L) paste0(
                         n(m$n_two_totals), if (m$n_two_totals == 1L) " program has" else " programs have",
                         " two degrees that ask for different totals (a B.A. and a B.S.): both are shown, and no ",
                         "difference, because the table does not separate their graduates. "),
                       "It is not a count of wasted credits: credit brought from elsewhere, a second major or ",
                       "a minor, and a change of major are all in it.")),
        tags$li(paste0("Listed: a program with ", m$min_list, " students past ", m$line, " or ", m$min_list,
                       " graduates. ", n(m$n_majors_unlisted), " more programs hold ", n(m$n_past_unlisted),
                       " of the students past ", m$line, ".")))
    })
    output$method_later <- renderUI({
      p <- payload(); req(has_followed(p))
      m <- p$meta
      tags$ul(
        tags$li(paste0("Every student who began ", fmt_term(m$followed_term), " with no degree, by the credits ",
                       "they had earned by then, and where they were the next fall: awarded a degree by then, ",
                       "enrolled that fall at this university at any level, or neither.")),
        tags$li(paste0("The last bar is the students who began that fall at or past ", m$ceiling,
                       " attempted credits. They are also in the bars above it, by their earned credits.")),
        tags$li("A student who finished at another institution is not known to have, and counts as not enrolled."),
        tags$li(paste0("This is the latest fall that can be followed: the fall after it is settled and its degrees ",
                       "are posted (through ", fmt_term(m$degree_edge), "). A group with fewer than ", m$min_n,
                       " students is not drawn.")))
    })
    output$method_courses <- renderUI({
      p <- payload(); req(has_students(p), !is.null(p$meta$course_term))
      m <- p$meta
      tags$ul(
        tags$li(paste0("The ", n(p$standing$meta$n_course_students), " students who began ", fmt_term(m$course_term),
                       " past ", m$line, " earned credits with no degree: the latest fall with posted grades. A ",
                       "course counts if they finished it or withdrew late; a course dropped early does not.")),
        tags$li(paste0("Courses are listed by the campus that taught them. A course's department is the one its ",
                       "subject belongs to; a student's is their primary major's.")),
        tags$li(paste0("A course taken by fewer than ", m$min_n, " of these students is not listed.")),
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
