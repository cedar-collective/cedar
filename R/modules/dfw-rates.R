# Bird's Eye > DFW Rates
#
# How are UNM's lower-division courses doing on DFW grades, and where is
# action needed? One term type at a time: the rate term by term and its
# verdict, the courses that hold the DFW grades, which are rising, falling or
# swinging, how far apart each course's sections are and whether that is
# changing, each campus and college, and each classification of student. With
# a college picked, every part reads the courses it offers, beside UNM's own
# rate, and its departments stand where the colleges do.
#
# The module holds no analysis: it collects the term type, campuses,
# colleges and term range, calls
# build_dfw_dashboard() (features/dfw-dashboard.R), and lays out what
# features/dfw-dashboard-view.R computes from it. A scope's result is the
# same for every session, so it is built once and shared, and the scope the
# page opens on is built in the background when the app starts
# (dfw_rates_preload_jobs(), called from global.R).
#
# Exported functions:
#   dfwRatesUI(id, campuses, terms, colleges)
#   dfwRatesServer(id, attempts, student_terms, applicants, programs, dims, edges, active)
#   dfw_rates_payload_job()                          a shared result's key and build
#   dfw_rates_preload_jobs(tables, campuses, terms)  the opening scope's, for the preload

DFW_RATES_TERM_TYPES <- c(Fall = "fall", Spring = "spring", Summer = "summer")

# The tone each part of a figure carries; the same tone marks its rows below.
DFW_RATES_TONES <- c(quarter = "critical", half = "warning", rest = "muted",
                     rising = "warning", falling = "success", steady = "muted")

# campuses  the teaching campuses to offer; ABQ and EA are selected, and none
#           selected reads every campus.
# terms     the graded terms to offer as the first and last term read.
# colleges  the colleges to offer (dfw_rates_college_choices()); none picked
#           reads UNM.
dfwRatesUI <- function(id, campuses, terms, colleges) {
  ns <- NS(id)
  terms <- sort(unique(as.integer(terms)))
  # The opening values are the scope the preload builds: one source for both.
  opens_on <- dfw_rates_default_scope(campuses, terms)
  tagList(
    filter_bar(
      "DFW Rates",
      "How lower-division courses are doing on D, F and withdrawal grades, and where to act.",
      fluidRow(
        cedar_rate_scope_inputs(ns, "dr", c("campus", "college", "from_term", "to_term", "term_type"),
          choices = list(campus = campuses, college = colleges, from_term = terms, to_term = terms,
                         term_type = DFW_RATES_TERM_TYPES),
          selected = opens_on[c("campus", "from_term", "to_term", "term_type")],
          widths = c(campus = 2, college = 2, from_term = 2, to_term = 2, term_type = 2)),
        column(2, filter_actions(
          cedar_requires(actionButton(ns("dr_button"), "Show DFW Rates", class = "btn-primary", icon = icon("play")),
                         c(ns("dr_from_term"), ns("dr_to_term")), "Pick the From and To terms first."),
          cedar_link_menu(ns("dr_copy_url"))))
      ),
      # What the page read, as facts (describe_dfw_rates_scope()).
      filter_scope_stripe(uiOutput(ns("scope")))
    ),
    # Opened by the server while it reads (cedar_with_loading()).
    cedar_loading_overlay(ns("load"), run_button = ns("dr_button"), open_on_show = TRUE, emoji = "\U0001f332",
                          loading_label = "Reading every lower-division course's DFW grades…",
    uiOutput(ns("caveat")),
    dashboard_section(
      # "How UNM Is Doing", or the college picked: the server names it.
      tags$span(id = ns("overall_title"), class = "shiny-text-output", "How UNM Is Doing"),
      "Every grade and late withdrawal in the courses your filters pick, one rate a term: is the DFW rate going up or down?",
      method = uiOutput(ns("method_overall")),
      uiOutput(ns("overall_finding")),
      plotly::plotlyOutput(ns("overall_plot"), height = "360px"),
      uiOutput(ns("college_link"))
    ),
    dashboard_section(
      "Where the DFW Grades Are",
      "Which courses hold the most DFW grades, where a change reaches the most students, and which give one to the largest share of their own students.",
      method = uiOutput(ns("method_courses")),
      uiOutput(ns("concentration")),
      # The section's own control: it acts at once, without Show DFW Rates.
      radioButtons(ns("course_rank"), "Rank courses by", choices = DFW_COURSE_RANKS,
                   selected = DFW_COURSE_RANKS[[1]], inline = TRUE),
      plotly::plotlyOutput(ns("course_bars"), height = "460px"),
      cedar_data_panel(reactable::reactableOutput(ns("course_table")),
                       description = "Every course, in the chart's order.")
    ),
    dashboard_section(
      "What Is Changing",
      "Each course listed above, its DFW rate term by term: which are getting worse or better, and which swing more than courses usually do.",
      method = uiOutput(ns("method_changing")),
      uiOutput(ns("change_cards")),
      dashboard_subsection(
        "Rising and Falling",
        paste("The ten courses getting worse and the ten getting better with the most DFW grades.",
              "A bar is how much the course's DFW rate changes in a year along its trend:",
              "+2 means a 20% rate is 22% a year later."),
        plotly::plotlyOutput(ns("slope_plot"), height = "520px")
      ),
      dashboard_subsection(
        "Swinging More Than Courses Usually Do",
        "Courses whose rate jumps around its line by more than chance and the usual term-to-term change.",
        reactable::reactableOutput(ns("swing_table"))
      )
    ),
    dashboard_section(
      "Sections That Disagree",
      "How far apart a course's sections are on DFW rate, averaged over its terms, and whether they are drawing together or moving apart.",
      method = uiOutput(ns("method_sections")),
      uiOutput(ns("section_finding")),
      dashboard_subsection(
        "Courses, Furthest Apart First",
        "Each course's average over its terms. The chart draws the fifteen courses whose sections are furthest apart.",
        plotly::plotlyOutput(ns("spread_course_bars"), height = "460px"),
        cedar_data_panel(reactable::reactableOutput(ns("section_table")),
                         description = "Every course, furthest apart first.")
      )
    ),
    dashboard_section(
      "By Campus, College and Department",
      "The same grades, grouped by the campus that taught the course and by the college that offers it, or with a college picked its departments: is each moving the same way?",
      method = uiOutput(ns("method_groups")),
      fluidRow(
        column(6, dashboard_subsection("Campus", "Grouped by the campus that taught the course: every campus, whichever the Campus filter picks.",
                                       reactable::reactableOutput(ns("campus_table")))),
        # College, or with a college picked its departments: the server says which.
        column(6, uiOutput(ns("unit_panel")))
      ),
      uiOutput(ns("formats_link"))
    ),
    dashboard_section(
      "By Classification",
      "Whether students get DFW grades at the same rate wherever they are in college, and which groups hold the most of them.",
      method = uiOutput(ns("method_standing")),
      dashboard_subsection(
        "Term by Term",
        "Each group's DFW rate in every term, beside every student's. A student is in the group they began the term in.",
        plotly::plotlyOutput(ns("standing_plot"), height = "440px"),
        cedar_data_panel(reactable::reactableOutput(ns("standing_trend_table")),
                         description = "Each group's first and last term, and its trend."),
        info_panel(
          "A gap between groups is partly a difference in courses", tone = "warning",
          p("A first-term student and a senior take different lower-division courses, and a senior still taking one is not a typical senior. A gap between two lines is the difference between those students in those courses. It does not show what a student's classification does to a grade."))
      ),
      # Its heading names the term, so the server writes it.
      uiOutput(ns("standing_latest"))
    ),
    dashboard_section(
      "Who Struggles in Every Course",
      "Which groups of students, known when they register, get D, F and W grades in more of their courses, and which courses gather them.",
      method = uiOutput(ns("method_struggle")),
      dashboard_subsection(
        "Groups Known When They Register",
        "Grades grouped by what is known of a student when they register (Pell eligibility, first generation, race and ethnicity, high-school GPA): how many more of each group's got a D, F or W than everyone else's, and than those of students who came in with the same GPA.",
        uiOutput(ns("struggle_groups")),
        cedar_data_panel(reactable::reactableOutput(ns("struggle_table")),
                         description = "Each group's rates and both gaps, and its gap term by term."),
        info_panel(
          "The groups overlap, and their gaps are not added", tone = "warning",
          p("A Pell-eligible student is more often first generation, so the same students sit in several groups. Each gap stands on its own. A gap says where more support is needed; it does not say why the group's grades differ."))
      ),
      dashboard_subsection(
        "Courses Whose Students Fail More of Their Others",
        "Courses whose students get D, F and W grades in more of their other courses than students with the same GPA who did not take them: where students who need more support are gathered.",
        uiOutput(ns("struggle_courses"))
      )
    ))
  )
}

# ── Layout helpers (no analysis) ─────────────────────────────────────────────

.dfw_rates_pct <- function(x) if (length(x) == 0L || is.na(x)) "—" else sprintf("%.1f%%", x)
.dfw_rates_terms <- function(terms) paste(vapply(terms, fmt_term, character(1)), collapse = ", ")
.dfw_rates_type <- function(p) tolower(names(DFW_RATES_TERM_TYPES)[DFW_RATES_TERM_TYPES == p$meta$term_type])
.dfw_rates_scope <- function(p) {
  m <- p$meta
  range <- if (!is.null(m$from_term) || !is.null(m$to_term)) {
    paste0(" from ", fmt_term(min(p$overall$terms$term)), " to ", fmt_term(max(p$overall$terms$term))) # MAX-TERM-OK: the last term drawn
  } else ""
  paste0(m$level, "-division courses at ", if (is.null(m$campus)) "every campus" else paste(m$campus, collapse = " and "),
         ", in ", .dfw_rates_type(p), " terms", range)
}

.dfw_rates_table <- function(d, columns, page_size = 15L, ...) {
  reactable::reactable(
    d, theme = cedar_tbl_theme, striped = TRUE, highlight = TRUE, compact = TRUE,
    defaultPageSize = page_size, showPageSizeOptions = nrow(d) > page_size,
    pageSizeOptions = c(15, 50, 100), columns = columns[names(columns) %in% names(d)], ...
  )
}
.dfw_rates_rate_coldef <- function(name, ...) {
  reactable::colDef(name = name, align = "right", na = "—",
                    format = reactable::colFormat(digits = 1, suffix = "%"), ...)
}
# A trend cell: the rates its line reads; the line is the message, and its
# verdict is the cell's tooltip. `series` is the table's list of rate vectors,
# in its row order.
.dfw_rates_trend_coldef <- function(series, name = "Trend") {
  force(series)
  reactable::colDef(name = name, minWidth = 110, html = TRUE, cell = function(value, index) {
    label <- unname(DFW_DIRECTION_LABELS[dplyr::coalesce(value, "none")])
    as.character(tags$span(title = label, make_sparkline(series[[index]])))
  })
}
.dfw_rates_campus_label <- function(codes) {
  unname(ifelse(codes %in% names(CEDAR_CAMPUS_LABELS), CEDAR_CAMPUS_LABELS[codes], codes))
}

# The first section's heading: UNM, or the colleges picked.
.dfw_rates_overall_title <- function(p) {
  names <- p$meta$college_name
  if (is.null(names)) return("How UNM Is Doing")
  if (length(names) == 1L) paste0("How ", names, " Is Doing") else "How the Colleges Picked Are Doing"
}

.dfw_rates_overall_cards <- function(f) {
  cedar_card_row(
      cedar_finding_card(
        "Latest term", scope = fmt_term(f$term), headline = .dfw_rates_pct(f$dfw_pct), caption = "DFW",
        cedar_card_note(paste0(fmt_count(f$n_dfw), " DFW grades in ",
                                              fmt_count(f$n_attempts), " attempts"))),
      # With a college, its gap from UNM's own rate that term.
      if (!is.null(f$gap_pts)) cedar_finding_card(
        "Beside UNM", scope = fmt_term(f$term),
        headline = if (is.na(f$gap_pts)) "—" else sprintf("%+.1f", f$gap_pts),
        caption = "points from UNM's rate",
        cedar_card_note(paste0("UNM, every college: ", .dfw_rates_pct(f$university_pct))),
        if (!is.na(f$chance$chance[[1L]])) cedar_card_note(rate_gap_chance_words(f$chance$chance[[1L]], f$chance$beyond[[1L]]))),
      cedar_finding_card(
        "Trend", scope = unname(DFW_DIRECTION_LABELS[f$direction]),
        headline = if (is.na(f$slope)) "—" else sprintf("%+.1f", f$slope), caption = "points a year",
        warn = identical(f$direction, "rising"),
        cedar_card_note(f$sentence)))
}

.dfw_rates_concentration <- function(p) {
  parts <- dfw_concentration_parts(p)
  tot <- p$courses$totals
  cedar_finding_card(
    "DFW grades", scope = .dfw_rates_terms(p$courses$meta$window_terms),
    headline = fmt_count(tot$n_dfw),
    caption = paste0("DFW grades in ", fmt_count(tot$n_attempts), " attempts (",
                     .dfw_rates_pct(tot$dfw_pct), ") over ", fmt_count(tot$n_courses), " courses"),
    if (nrow(parts)) cedar_segment_figure(
      data.frame(n = parts$n, tone = unname(DFW_RATES_TONES[parts$part]), label = parts$label,
                 detail = parts$detail, stringsAsFactors = FALSE),
      description = paste0("The ", tot$courses_for_quarter, " courses with the most DFW grades hold a quarter of them; the top ",
                           tot$courses_for_half, " hold half."))
  )
}

.dfw_rates_change_cards <- function(p) {
  k <- dfw_change_counts(p)
  card <- function(what, title, caption, warn = FALSE) {
    cedar_finding_card(title, scope = paste("of", fmt_count(k$n_listed[1]), "listed courses"),
                       headline = fmt_count(k$n[k$what == what]), caption = caption, warn = warn)
  }
  cedar_card_row(
      card("rising", "Rising", "getting worse", warn = TRUE),
      card("falling", "Falling", "getting better"),
      card("swings", "Swinging", "more than courses usually do"))
}

.dfw_rates_section_finding <- function(p) {
  f <- dfw_spread_finding(p)
  if (f$n_courses == 0L) {
    return(empty_state(paste0("No course in this scope has ", p$sections$meta$min_sections, " or more sections of ",
                              p$sections$meta$min_section_n, "+ attempts in a term, so there are no sections to compare.")))
  }
  parts <- dfw_spread_direction_parts(p)
  n_short <- attr(parts, "n_short")
  n_spreading <- parts$n[parts$part == "rising"]
  cedar_card_row(
      cedar_finding_card(
        "How far apart", scope = paste(fmt_term(f$first_term), "to", fmt_term(f$last_term)),
        headline = sprintf("%.1f", f$spread_pts),
        caption = "points between a section's DFW rate and its course's, beyond chance",
        cedar_card_note(paste0(
          "Lowest section ", .dfw_rates_pct(f$lo_pct), ", highest ", .dfw_rates_pct(f$hi_pct),
          " on average, over ", fmt_count(f$n_course_terms), " course-terms in ", fmt_count(f$n_courses), " courses.")),
        # Every course read each term, pooled: its line, then its direction.
        cedar_card_note("Term by term:",
               tags$span(title = paste0("Points apart each term: ",
                                        paste(vapply(f$series_terms, fmt_term, character(1)),
                                              sprintf("%.1f", f$series), collapse = " · ")),
                         make_sparkline(f$series)),
               paste0(" ", f$direction_phrase, "."))),
      cedar_finding_card(
        "Direction", scope = paste0("of ", fmt_count(sum(parts$n)), " courses read in ",
                                    attr(parts, "min_trend_terms"), " or more terms"),
        headline = fmt_count(n_spreading),
        caption = paste(if (n_spreading == 1L) "course whose sections are" else "courses whose sections are", "spreading"),
        warn = n_spreading > 0L,
        if (sum(parts$n) > 0L) cedar_segment_figure(
          data.frame(n = parts$n, tone = unname(DFW_RATES_TONES[parts$part]), label = parts$label,
                     detail = NA_character_, stringsAsFactors = FALSE),
          description = paste0(parts$n[1], " courses' sections are spreading, ", parts$n[2],
                               " consolidating, and ", parts$n[3], " show no clear change.")),
        if (n_short > 0L) cedar_card_note(paste0(
          fmt_count(n_short), if (n_short == 1L) " course" else " courses", " read in fewer than ",
          attr(parts, "min_trend_terms"), " terms ", if (n_short == 1L) "has" else "have",
          " no direction and ", if (n_short == 1L) "is" else "are", " not listed."))))
}

.dfw_rates_course_reactable <- function(t) {
  series <- t$series
  d <- dplyr::select(t, -series, -slope, -dplyr::any_of("swings"))
  .dfw_rates_table(d, list(
    rank = reactable::colDef(name = "#", maxWidth = 50, align = "right"),
    subject_course = reactable::colDef(name = "Course", minWidth = 100),
    campus = reactable::colDef(name = "Campus", maxWidth = 80),
    college_name = reactable::colDef(name = "College", minWidth = 160),
    n_attempts = cedar_count_coldef("Attempts"),
    n_dfw = cedar_count_coldef("DFW grades"),
    dfw_pct = .dfw_rates_rate_coldef("DFW rate"),
    share_pct = .dfw_rates_rate_coldef("Share of all DFW"),
    cum_pct = .dfw_rates_rate_coldef("Cumulative share"),
    direction = .dfw_rates_trend_coldef(series)
  ), searchable = TRUE)
}

.dfw_rates_swing_reactable <- function(t) {
  series <- t$series
  .dfw_rates_table(dplyr::select(t, -series), list(
    subject_course = reactable::colDef(name = "Course", minWidth = 100),
    campus = reactable::colDef(name = "Campus", maxWidth = 80),
    college_name = reactable::colDef(name = "College", minWidth = 160),
    n_dfw = cedar_count_coldef("DFW grades, last terms"),
    pooled_pct = .dfw_rates_rate_coldef("DFW rate, every term"),
    resid_sd = reactable::colDef(name = "Points a term around its line", align = "right", html = TRUE,
                                 cell = function(v, index) paste0(as.character(make_sparkline(series[[index]])),
                                                                  " ", sprintf("%.1f", v))),
    n_terms = reactable::colDef(name = "Terms", maxWidth = 70, align = "right")
  ))
}

.dfw_rates_section_reactable <- function(t) {
  series <- t$series
  .dfw_rates_table(dplyr::select(t, -series), list(
    subject_course = reactable::colDef(name = "Course", minWidth = 100),
    campus = reactable::colDef(name = "Campus", maxWidth = 80),
    spread_pts = reactable::colDef(name = "Points apart, beyond chance", align = "right",
                                   format = reactable::colFormat(digits = 1)),
    lo_pct = .dfw_rates_rate_coldef("Lowest section, average"),
    hi_pct = .dfw_rates_rate_coldef("Highest section, average"),
    # The direction's word with the spread each term behind it.
    direction = reactable::colDef(name = "Direction", minWidth = 210, html = TRUE,
                                  cell = function(value, index) paste0(as.character(make_sparkline(series[[index]])),
                                                                       " ", value)),
    dfw_pct = .dfw_rates_rate_coldef("DFW rate"),
    terms_read = reactable::colDef(name = "Terms", maxWidth = 70, align = "right"),
    sections_per_term = reactable::colDef(name = "Sections a term", align = "right",
                                          format = reactable::colFormat(digits = 1)),
    n_attempts = cedar_count_coldef("Attempts")
  ), searchable = TRUE,
  language = reactable::reactableLang(noData = "No course in this scope is read in enough terms to list."))
}

# `attempts = FALSE` leaves out each group's attempts in its own latest term,
# for a table that sits beside the page's latest term group by group.
.dfw_rates_group_reactable <- function(t, title, attempts = TRUE) {
  series <- t$series
  d <- dplyr::select(t, label, dplyr::any_of(if (attempts) "last_n"), first_pct, last_pct, direction)
  .dfw_rates_table(d, list(
    label = reactable::colDef(name = title, minWidth = 170),
    last_n = cedar_count_coldef("Attempts, latest term"),
    first_pct = .dfw_rates_rate_coldef("First term"),
    last_pct = .dfw_rates_rate_coldef("Last term"),
    direction = .dfw_rates_trend_coldef(series)
  ), page_size = 20L)
}

# The latest term, group by group: counts and shares side by side.
.dfw_rates_standing_reactable <- function(rows) {
  .dfw_rates_table(rows, list(
    student_group = reactable::colDef(name = "When the term began", minWidth = 200),
    n_attempts = cedar_count_coldef("Attempts"),
    share_attempts = cedar_share_coldef("Share of attempts"),
    n_dfw = cedar_count_coldef("DFW grades"),
    share_dfw = cedar_share_coldef("Share of DFW grades"),
    dfw_pct = .dfw_rates_rate_coldef("DFW rate")
  ), page_size = 25L)
}

# Who struggles in every course: each group's rates and gaps, the raw gap's
# terms as a small line.
.dfw_rates_struggle_reactable <- function(rows) {
  series <- rows$series
  terms <- rows$series_terms
  d <- dplyr::select(rows, grouping_label, label, n_attempts, dfw_pct, others_pct, gap_pts, chance,
                     gap_same_gpa_pts, same_gpa_chance) %>%
    dplyr::mutate(trend = NA_character_)
  .dfw_rates_table(d, list(
    grouping_label = reactable::colDef(name = "Grouping", minWidth = 150),
    label = reactable::colDef(name = "Group", minWidth = 190),
    n_attempts = cedar_count_coldef("Attempts"),
    dfw_pct = .dfw_rates_rate_coldef("DFW rate"),
    others_pct = .dfw_rates_rate_coldef("Everyone else"),
    gap_pts = cedar_points_coldef("Gap", notes = cedar_chance_notes(rows$beyond)),
    chance = cedar_chance_coldef(),
    gap_same_gpa_pts = cedar_points_coldef("Gap, same GPA", notes = cedar_chance_notes(rows$same_gpa_beyond)),
    same_gpa_chance = cedar_chance_coldef(),
    trend = reactable::colDef(name = "Gap term by term", minWidth = 120, html = TRUE, cell = function(value, index) {
      x <- series[[index]]
      title <- paste0(vapply(terms[[index]], fmt_term, character(1)), " ", .dfw_view_pts(x), collapse = "; ")
      as.character(tags$span(title = title, make_sparkline(x[!is.na(x)])))
    })
  ), page_size = 25L)
}

# The courses listed: their students' other courses beside expected.
.dfw_rates_struggle_course_reactable <- function(rows) {
  d <- rows %>%
    dplyr::mutate(label = paste0(course, " (", campus, ")"),
                  held = paste0(n_terms_worse, " of ", n_terms_read)) %>%
    dplyr::mutate(chance = 2 * se_pts) %>%
    dplyr::select(label, college_name, n_students, other_pct, expected_pct, gap_pts, chance, excess, held)
  .dfw_rates_table(d, list(
    label = reactable::colDef(name = "Course", minWidth = 150),
    college_name = reactable::colDef(name = "College", minWidth = 180),
    n_students = cedar_count_coldef("Students"),
    other_pct = .dfw_rates_rate_coldef("Their other courses"),
    expected_pct = .dfw_rates_rate_coldef("Same GPA, not in it"),
    gap_pts = cedar_points_coldef("Gap"),
    chance = cedar_chance_coldef(),
    excess = reactable::colDef(name = "More D, F and W grades", align = "right",
                               cell = function(value) fmt_count(round(value))),
    held = reactable::colDef(name = "Terms more", align = "right")
  ), page_size = 15L)
}

.dfw_rates_start <- function(p) paste0(
  "We start with the grades and late withdrawals in ", .dfw_rates_scope(p), ". Each one is an attempt: one student in one course in ",
  "one term. A student in three courses has three attempts.")

.dfw_rates_method_overall <- function(p, edges) {
  m <- p$overall$meta
  cedar_method_notes(
    start = .dfw_rates_start(p),
    count = c(
      "The DFW rate is the share of attempts that ended in a DFW.", METHOD_DFW_WORDS,
      "Each bar divides the rate by what happened: withdrawals, F, D or C-, and other grades that do not pass.",
      "Fall, spring and summer are shown separately, because different students are enrolled in each."),
    compare = c(method_trend_words(m$min_trend_terms, "the rate"),
                if (!is.null(p$university)) paste(cedar_gap_chance_note(),
                                                  "UNM's rate includes the college's own attempts, so the range is a little wider than it needs to be.")),
    left_out = paste0("A term with fewer than ", m$min_term_n, " attempts is not used to judge the trend."),
    current = method_grades_through(edges),
    statistics = "dfw-rates#rate", definition = "dfw")
}

.dfw_rates_method_courses <- function(p) {
  m <- p$courses$meta
  cedar_method_notes(
    start = paste0("We start with the attempts in each course over the last ", length(m$window_terms), " ", .dfw_rates_type(p), " terms: ",
                   .dfw_rates_terms(m$window_terms), ". A course taught on two campuses has two rows."),
    count = c(
      "For each course we count the DFW grades and work out the rate. Each bar shows both.",
      "Share is the course's part of all the DFW grades here. Cumulative share adds up the courses above it. We show it only when courses are listed by the number of DFW grades.",
      "The small line is the course's rate in every term we have."),
    compare = "Listed by number, the courses at the top are where a change would reach the most students. Listed by rate, they are where the largest share of a course's own students got a DFW. A small course can have a high rate and only a few DFW grades.",
    left_out = paste0("A course is listed if it had at least ", m$min_window_n, " attempts in those terms. Smaller courses are not listed, but they count in the totals and shares."),
    statistics = "dfw-rates#courses")
}

.dfw_rates_method_changing <- function(p) {
  m <- p$courses$meta
  cedar_method_notes(
    start = "We take the courses listed in the section above, and each one's DFW rate in every term we have.",
    count = "The chart of rising and falling courses shows ten of each, the ones with the most DFW grades.",
    compare = c(
      method_trend_words(m$min_trend_terms, "a course's rate"),
      paste0("Swinging is different. Every course goes up and down, with new instructors and new students. A typical course here moves ",
             sprintf("%.1f", m$typical_extra_sd), " points from term to term beyond what chance would explain. We say a course swings ",
             "when it moves clearly more than that."),
      paste0("We check ", fmt_count(m$n_swing_tests), " courses for this. So that chance does not put many on the list, we set the bar high: ",
             "there is about a 1 in 20 chance that even one course is listed by luck (a Bonferroni correction).")),
    caution = "A course may swing for a good reason, such as a new format, textbook or placement rule in one term.",
    statistics = "dfw-rates#changing")
}

.dfw_rates_method_sections <- function(p) {
  m <- p$sections$meta
  cedar_method_notes(
    start = paste0("We start with courses that had at least ", m$min_sections, " sections in a term with at least ", m$min_section_n,
                   " attempts each, in ", .dfw_rates_scope(p), ". Smaller sections are left out."),
    count = c(
      "For each course and term we look at how far the sections' DFW rates are from the course's own rate. Small sections differ by chance, so we subtract the amount chance would give sections of their sizes. What is left is Points apart: roughly how far a typical section is from its course. Zero means the sections differ no more than chance would explain.",
      "A course's figure is the average over its terms, with more weight on larger terms.",
      "The lowest and highest section are averages over the terms. We show them but do not use them to sort, because the distance between them grows with the number of sections."),
    compare = paste0("We judge whether sections are moving apart or drawing together the same way as the other trends on this page. It ",
                     "takes at least ", m$min_trend_terms, " terms, and most courses show no clear change."),
    left_out = c(
      paste0("A course is listed if we could do this in at least ", m$min_trend_terms, " terms. The figure at the top uses every course."),
      if (m$n_without_spread > 0L) paste0(
      fmt_count(m$n_without_spread), if (m$n_without_spread == 1L) " time, a course had" else " times, a course had",
      " a term in which no student, or every student, got a DFW. There is no difference between sections to measure then.")),
    caution = c(
      "Sections differ for reasons we cannot see here: the time of day, how they are taught, and which students choose them. We do not show instructors.",
      "The small line at the top combines every course we could use each term, so it can also move because different courses had enough sections."),
    statistics = "dfw-rates#sections")
}

.dfw_rates_method_groups <- function(p) {
  m <- p$by_campus$meta
  cedar_method_notes(
    start = paste0("We start with the same attempts as the first section, and group them by the campus that taught the course, or by the ",
                   if (is.null(p$meta$college)) "college that offers it." else "department that offers it, in the college you chose."),
    count = paste0("Each row has its own DFW rate. The small line is the rate in each term. The campus table always shows every campus. The ",
                   if (is.null(p$meta$college)) "college" else "department", " table uses only the campuses you chose."),
    compare = method_trend_words(m$min_trend_terms, "each row's rate"),
    left_out = c(
      paste0("A term with fewer than ", m$min_term_n, " attempts is not used to judge a trend."),
      if (is.null(p$meta$college)) "\"College not decided\" holds courses that no one has assigned to a college yet."
      else "\"Department not decided\" holds courses that no one has assigned to a department yet."),
    statistics = "dfw-rates#rate")
}

.dfw_rates_method_standing <- function(p) {
  m <- p$by_standing$meta
  cedar_method_notes(
    start = .dfw_rates_start(p),
    count = c(
      paste("We put each attempt in one group.", cedar_classification_note()),
      "Then we work out the DFW rate for each group, as in the first section. The dotted line is all students together.",
      "In the latest term's table, share of attempts and share of DFW grades add to 100% over all the groups. If a group's share of DFW grades is larger than its share of attempts, its students get DFW grades more often than average."),
    compare = method_trend_words(m$min_trend_terms, "each group's rate"),
    left_out = c(
      paste0("The chart shows groups with at least ", sprintf("%.0f%%", 100 * DFW_STANDING_CHART_MIN_SHARE), " of the latest term's attempts, and no more than ",
             DFW_STANDING_CHART_MAX_LINES, " of them. Smaller groups, and Not known, are in the tables."),
      paste0("A term with fewer than ", m$min_term_n, " attempts is left out of a group's line. In the latest term's table, groups that small are added together, and we show no rate for them.")),
    caution = "Groups take different courses. First-term students take more large introductory courses, for example, so part of any difference between groups is a difference in courses.",
    statistics = "dfw-rates#by-group")
}

.dfw_rates_method_struggle <- function(p) {
  g <- p$struggle$groups$meta
  o <- p$struggle$courses$meta
  pell <- g$counts[g$counts$grouping == "pell", , drop = FALSE]
  cedar_method_notes(
    start = c(
      .dfw_rates_start(p),
      paste0("Each student's groups come from their record for that term: Pell eligibility, first generation, and race and ethnicity. ",
             "A first-term student's high-school GPA comes from their admission record.")),
    count = c(
      paste0("For each group we work out the DFW rate of its students' attempts over ",
             paste(vapply(g$window_terms, fmt_term, character(1)), collapse = ", "),
             ", and the rate of everyone else with a value on file. The gap is the difference, in points."),
      "The second gap compares each group with students who came in with the same GPA: for a continuing student, the GPA they had when the term began; for a first-term student, their high-school GPA, compared only with other first-term students. It says how much of the gap the GPA students arrived with does not account for.",
      "High-school GPA has only the first gap: its groups are the GPA.",
      paste0("For each course on each campus, we take its students' other courses that term, among the courses this page reads, and compare their DFW rate with that of students with the same GPA who did not take the course. ",
             "Each course's terms from ", fmt_term(min(o$terms)), " to ", fmt_term(max(o$terms)), " are added together. ",  # MAX-TERM-OK: the scope's own last term, named
             "A course is listed when its students get D, F and W grades in more of their other courses by more than chance would give (",
             o$z_min, " standard errors), and in most of the terms with ", o$min_term_n, " or more of its students, at least ", o$min_terms, ".")),
    compare = c(
      cedar_gap_chance_note(),
      paste0("A course is held to a higher bar to be listed (", o$z_min, " standard errors), because so many are checked, so every course listed is larger than its Chance alone.")),
    left_out = c(
      paste0("A group with fewer than ", g$min_n, " attempts over these terms has no gap; it is in the table."),
      paste0(fmt_count(pell$n_no_band), " of the ", fmt_count(pell$n_on_file), " attempts in these terms are left out of the same-GPA comparison: their students studied here before our class lists begin, so we cannot tell what GPA they began the term with."),
      paste0("A course needs ", o$min_n, " students with another course to be read; ", fmt_count(o$n_courses_small), " had fewer.")),
    caution = c(
      "The groups overlap, so their gaps cannot be added. A gap shows where support is needed, not why grades differ.",
      "A course on the list gathers students who struggle in their other courses. That may be because students are placed into it, not because of the course itself."),
    statistics = "dfw-rates#struggle")
}

# ── Shared results ───────────────────────────────────────────────────────────
#
# A scope's payload is the same for every session, so it is built once and
# shared (cedar_shared_result()). A job is the result's key and its build. The
# server's reactive and the startup preload make their jobs here, so the
# result built ahead is the one the page asks for.
#
# tables   named list: attempts, student_terms, applicants, programs, dims,
#          edges (as dfwRatesServer() takes them).

DFW_RATES_TABLES <- c("attempts", "student_terms", "applicants", "programs", "dims", "edges")

# The payload for one term type, teaching campuses, term range and college
# (NULL for UNM).
dfw_rates_payload_job <- function(tables, term_type, campus, from_term, to_term, college = NULL) {
  missing <- setdiff(DFW_RATES_TABLES, names(tables)[!vapply(tables, is.null, logical(1))])
  if (length(missing) > 0L) {
    stop("[dfw-rates.R] The DFW Rates page needs: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  scope <- dfw_rates_page_scope(term_type, campus, from_term, to_term, college = college)
  list(key = list("dfw_dashboard", scope$term_type, scope$campus, scope$from_term, scope$to_term,
                  college = scope$college),
       build = function() build_dfw_dashboard(tables$attempts, tables$dims,
                                              dfw_rates_page_opt(scope, tables$edges),
                                              student_terms = tables$student_terms,
                                              applicants = tables$applicants,
                                              groups = student_term_group_tables(tables$programs)))
}

# What the preload builds: the scope the page opens on.
dfw_rates_preload_jobs <- function(tables, campuses, terms) {
  opens_on <- dfw_rates_default_scope(campuses, terms)
  list(dfw_rates_payload_job(tables, opens_on$term_type, opens_on$campus, opens_on$from_term, opens_on$to_term))
}

# ── Server ───────────────────────────────────────────────────────────────────

# attempts, dims, edges  cedar_attempts, cedar_dims and the data edges.
# student_terms          cedar_student_terms: where each student stood when
#                        a term began (By Classification), and the GPA they
#                        brought into it (Who Struggles in Every Course).
# applicants, programs   cedar_applicants (high-school GPA) and
#                        cedar_programs (Pell, first generation, race and
#                        ethnicity), for Who Struggles in Every Course.
# active                 reactive: TRUE while DFW Rates is the open tab.
dfwRatesServer <- function(id, attempts, student_terms, applicants, programs, dims, edges, active) {
  moduleServer(id, function(input, output, session) {
    tables <- list(attempts = attempts, student_terms = student_terms, applicants = applicants,
                   programs = programs, dims = dims, edges = edges)

    cedar_copy_url_observer(input, session, "dr_copy_url", spec_title = "DFW Rates",
                            values_fn = function() list(term_type = input$dr_term_type, campus = input$dr_campus,
                                                        college = input$dr_college,
                                                        from_term = input$dr_from_term, to_term = input$dr_to_term))

    # The page shows the opening scope when it is first opened, then whatever
    # the controls hold when Show DFW Rates is pressed (or a link restores them).
    run <- cedar_run_trigger(input, session, "dr_button", spec_title = "DFW Rates")
    shown <- cedar_shown_scope(input, session, run, active,
                               c("dr_term_type", "dr_campus", "dr_college", "dr_from_term", "dr_to_term"),
                               spec_title = "DFW Rates")

    # Shared by every session: the tables are fixed for the life of the process.
    # The opening scope is already there (the startup preload); another is
    # built here, behind the overlay, the first time anyone asks for it. No
    # campus picked reads every campus.
    payload <- reactive({
      s <- shown()
      req(isTRUE(active()), s, s$dr_term_type, s$dr_from_term, s$dr_to_term)
      if (as.integer(s$dr_from_term) > as.integer(s$dr_to_term)) {
        showNotification("DFW Rates: the From term is after the To term.", type = "warning",
                         duration = 6, id = "dfw_rates_term_order")
        req(FALSE)
      }
      job <- dfw_rates_payload_job(tables, s$dr_term_type, s$dr_campus, s$dr_from_term, s$dr_to_term,
                                   college = s$dr_college)
      cedar_shared_result_loading(session, session$ns("load"), job$key, report_type = "dfw_dashboard", function() {
        tryCatch(job$build(), error = function(e) {
          showNotification(paste("DFW Rates:", conditionMessage(e)), type = "error", duration = 10)
          NULL
        })
      })
    })

    output$scope <- renderUI({
      p <- payload(); req(p)
      headcount_scope_bar(describe_dfw_rates_scope(p))
    })

    output$caveat <- renderUI({
      p <- payload()
      req(p)
      nr <- dfw_overall_finding(p)$nr_terms
      if (nrow(nr) == 0L) return(NULL)
      div(class = "alert-box alert-box--warning", paste0(
        paste0(vapply(nr$term, fmt_term, character(1)), " holds ", fmt_count(nr$n_nr), " NR (not reported) grades, ",
               sprintf("%.1f%%", 100 * nr$n_nr / nr$n_attempts), " of its attempts", collapse = "; "),
        ". Each counts as DFW, so that term reads high; the grades may not have been posted when the data was pulled."))
    })

    output$overall_finding <- renderUI({
      p <- payload()
      if (is.null(p)) return(empty_state("The DFW figures could not be built; the notification says why."))
      .dfw_rates_overall_cards(dfw_overall_finding(p))
    })
    output$overall_title <- renderText({
      p <- payload()
      req(p)
      .dfw_rates_overall_title(p)
    })
    output$overall_plot <- plotly::renderPlotly({
      p <- payload()
      req(p)
      plot_dfw_overall(prepare_dfw_overall_plot_data(p), prepare_dfw_overall_reference(p))
    })
    # One college picked: its other figures, on the College page.
    output$college_link <- renderUI({
      p <- payload()
      req(p, length(p$meta$college) == 1L)
      cedar_page_link_line(paste0("?", cedar_share_query("college", list(college = p$meta$college))),
                           "The college's other figures at a glance:", "Bird's Eye > College, set to this college")
    })
    output$method_overall <- renderUI({ p <- payload(); req(p); .dfw_rates_method_overall(p, edges) })

    output$concentration <- renderUI({ p <- payload(); req(p); .dfw_rates_concentration(p) })
    output$course_bars <- plotly::renderPlotly({
      p <- payload()
      req(p, input$course_rank)
      bars <- prepare_dfw_course_bars(p, by = input$course_rank)
      req(nrow(bars) > 0L)
      plot_dfw_course_bars(bars)
    })
    output$course_table <- reactable::renderReactable({
      p <- payload()
      req(p, input$course_rank)
      .dfw_rates_course_reactable(dfw_course_table(p, by = input$course_rank))
    })
    output$method_courses <- renderUI({ p <- payload(); req(p); .dfw_rates_method_courses(p) })

    output$change_cards <- renderUI({ p <- payload(); req(p); .dfw_rates_change_cards(p) })
    output$slope_plot <- plotly::renderPlotly({
      p <- payload()
      req(p)
      slopes <- prepare_dfw_slope_plot_data(p)
      req(nrow(slopes) > 0L)
      plot_dfw_slopes(slopes)
    })
    output$swing_table <- reactable::renderReactable({
      p <- payload()
      req(p)
      .dfw_rates_swing_reactable(dfw_swing_table(p))
    })
    output$method_changing <- renderUI({ p <- payload(); req(p); .dfw_rates_method_changing(p) })

    output$section_finding <- renderUI({ p <- payload(); req(p); .dfw_rates_section_finding(p) })
    output$spread_course_bars <- plotly::renderPlotly({
      p <- payload()
      req(p)
      bars <- prepare_dfw_spread_course_bars(p)
      req(nrow(bars) > 0L)
      plot_dfw_spread_course_bars(bars)
    })
    output$section_table <- reactable::renderReactable({
      p <- payload()
      req(p)
      .dfw_rates_section_reactable(dfw_spread_course_table(p))
    })
    output$method_sections <- renderUI({ p <- payload(); req(p); .dfw_rates_method_sections(p) })

    output$campus_table <- reactable::renderReactable({
      p <- payload()
      req(p)
      t <- dfw_group_table(p$by_campus, "campus")
      t$label <- .dfw_rates_campus_label(t$campus)
      .dfw_rates_group_reactable(t, "Campus")
    })
    output$unit_panel <- renderUI({
      p <- payload()
      req(p)
      if (is.null(p$by_department)) {
        dashboard_subsection("College", "Grouped by the college that offers the course.",
                             reactable::reactableOutput(session$ns("college_table")))
      } else {
        dashboard_subsection("Department", "Grouped by the department that offers the course, in the college you chose.",
                             reactable::reactableOutput(session$ns("college_table")))
      }
    })
    output$college_table <- reactable::renderReactable({
      p <- payload()
      req(p)
      if (is.null(p$by_department)) {
        .dfw_rates_group_reactable(dfw_group_table(p$by_college, "college_name"), "College")
      } else {
        .dfw_rates_group_reactable(dfw_group_table(p$by_department, "department_name"), "Department")
      }
    })
    # By how long a section runs and how it is delivered: Course Formats, set
    # to the same terms and campuses (it reads every college).
    output$formats_link <- renderUI({
      p <- payload()
      req(p)
      m <- p$meta
      href <- paste0("?", cedar_share_query("course-formats", list(
        level = m$level, term_type = m$term_type, campus = m$campus, from_term = m$from_term, to_term = m$to_term)))
      cedar_page_link_line(href, paste0("By how long a section runs and how it is delivered",
                                        if (!is.null(m$college)) ", every college's courses", ":"),
                           "Bird's Eye > Course Formats")
    })
    output$method_groups <- renderUI({ p <- payload(); req(p); .dfw_rates_method_groups(p) })

    output$standing_plot <- plotly::renderPlotly({
      p <- payload()
      req(p)
      plot_dfw_standing(prepare_dfw_standing_plot_data(p))
    })
    output$standing_trend_table <- reactable::renderReactable({
      p <- payload()
      req(p)
      .dfw_rates_group_reactable(dfw_standing_trend_table(p), "When the term began", attempts = FALSE)
    })
    output$standing_latest <- renderUI({
      p <- payload()
      req(p)
      dashboard_subsection(
        paste0(fmt_term(dfw_standing_table(p)$term), ", Group by Group"),
        "Each group's share of the term's attempts beside its share of the term's DFW grades.",
        reactable::reactableOutput(session$ns("standing_table")))
    })
    output$standing_table <- reactable::renderReactable({
      p <- payload()
      req(p)
      .dfw_rates_standing_reactable(dfw_standing_table(p)$rows)
    })
    output$method_standing <- renderUI({ p <- payload(); req(p); .dfw_rates_method_standing(p) })

    # The groups with a gap, or a line saying none has one.
    output$struggle_groups <- renderUI({
      p <- payload()
      req(p)
      if (nrow(prepare_dfw_struggle_plot_data(p)) == 0L) {
        return(empty_state("No group has enough attempts in these terms to set beside everyone else's; the table below lists each one."))
      }
      plotly::plotlyOutput(session$ns("struggle_plot"), height = "520px")
    })
    output$struggle_plot <- plotly::renderPlotly({
      p <- payload()
      req(p)
      d <- prepare_dfw_struggle_plot_data(p)
      req(nrow(d) > 0L)
      plot_dfw_struggle(d)
    })
    output$struggle_table <- reactable::renderReactable({
      p <- payload()
      req(p)
      .dfw_rates_struggle_reactable(dfw_struggle_group_table(p))
    })
    # The courses listed, or a line saying none is.
    output$struggle_courses <- renderUI({
      p <- payload()
      req(p)
      if (nrow(prepare_dfw_struggle_course_bars(p)) == 0L) {
        return(empty_state("No course's students get D, F and W grades in more of their other courses by more than chance in these terms."))
      }
      tagList(
        plotly::plotlyOutput(session$ns("struggle_course_plot"), height = "460px"),
        cedar_data_panel(reactable::reactableOutput(session$ns("struggle_course_table")),
                         description = "Every course listed, its students' other courses beside expected."))
    })
    output$struggle_course_plot <- plotly::renderPlotly({
      p <- payload()
      req(p)
      bars <- prepare_dfw_struggle_course_bars(p)
      req(nrow(bars) > 0L)
      plot_dfw_struggle_course_bars(bars)
    })
    output$struggle_course_table <- reactable::renderReactable({
      p <- payload()
      req(p)
      courses <- p$struggle$courses$courses
      .dfw_rates_struggle_course_reactable(courses[courses$more, , drop = FALSE])
    })
    output$method_struggle <- renderUI({ p <- payload(); req(p); .dfw_rates_method_struggle(p) })
  })
}
