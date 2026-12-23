# Course Dynamics > Downstream > Next Courses ("Later Course" in code, and
# "Where Students Go Next" before 2026-11-17; the page names the students it
# starts from, ISSUES M52)
#
# Of the analysed course's students, how many took a later course within a set
# number of regular terms, when, and how did they do in it, read by the term
# they took the course, by the grade they earned in it and, behind the
# instructor gate, by their instructor in it?
#
# The module holds no analysis: it collects inputs, calls
# build_later_course() / later_course_balance() (features/later-course.R), and
# lays out that file's tables, chart and sentences.
#
# Every row that names an instructor sits behind the shared instructor gate
# (modules/instructor-gate.R). The breakdown is on the payload either way; it
# is rendered only while the gate is open.
#
# One choice of later course serves the whole Next Courses subtab: this
# module's sections and, under them, Did Passing It First Help? (server.R's
# course-sequence comparison, a subtab of its own until 2026-11-20). It opens on downstream_default_course() (the
# intended sequel course_sequels.csv names, else the
# own department's most-taken sequel when enough students take it, otherwise
# the most-taken later course of any department), so neither
# subtab opens empty, and each view runs when its subtab is open and its
# course, campus, later course or Update Results click has changed.
#
# Exported functions:
#   laterCoursePickerUI(id, slot)   the shared picker; slot "next" or "seq"
#   laterCourseUI(id)
#   laterCourseServer(id, ...)  returns list(course_y, result, options)
#   downstream_course_choices(opts, include_rollup, dept)
#   downstream_course_options_job(), later_course_job(), course_sequence_job()
#                               each shared result's key and its build
#   downstream_courses_ahead(), downstream_preload_jobs()
#                               the courses built ahead at start, and their jobs

LATER_COURSE_WINDOW_CHOICES <- stats::setNames(
  as.character(1:6),
  c("1 semester", paste(2:6, "semesters"))
)

# Later-course choices, grouped by whether the course belongs to the analysed
# course's department and labelled with how many of its students took each
# within the window. The groups are navigation, not evidence for or against a
# sequence: real pathways cross departments.
downstream_course_choices <- function(opts, include_rollup = FALSE, dept = NULL) {
  if (is.null(opts) || nrow(opts) == 0) return(list())
  label <- function(d) stats::setNames(
    d$subject_course,
    paste0(d$subject_course, " — ", format(d$n_students, big.mark = ",", trim = TRUE),
           " students (", formatC(d$pct_of_x, format = "f", digits = 1), "%)")
  )
  same <- opts[opts$same_dept %in% TRUE, , drop = FALSE]
  other <- opts[!(opts$same_dept %in% TRUE), , drop = FALSE]
  if (is.null(dept)) dept <- unique(same$department)
  dept <- dept[!is.na(dept) & nzchar(dept)]
  out <- list()
  if (include_rollup && nrow(same) > 1) {
    out[["Summary"]] <- stats::setNames(
      CR_ROLLUP_SENTINEL,
      paste0("All later courses in this department (", nrow(same), ")")
    )
  }
  if (nrow(same) > 0) {
    out[[paste0("Same department", if (length(dept) == 1L) paste0(" (", dept, ")"))]] <- label(same)
  }
  if (nrow(other) > 0) out[["Other departments"]] <- label(utils::head(other, 40))
  out
}

# The later-course picker (slot "next", on Next Courses). The slot argument
# stays so a second view could show the same choice; the server keeps every
# slot on one value.
laterCoursePickerUI <- function(id, slot) {
  ns <- NS(id)
  div(
    class = "later-course-picker",
    uiOutput(ns(paste0("picker_", slot))),
    cedar_method_panel(cedar_method_notes(
      start = "The list has the courses that this course's students took afterwards, within the number of falls and springs chosen in Settings (three when the page opens). Beside each one is how many students took it, and what share that is of the students who have had the time.",
      count = c(
        "Students are grouped by the campus that taught them this course. The later course counts on any campus.",
        "You can choose several codes and treat them as one course, for example a course and its stretch version. Each student counts once, at their earliest try at any of them."),
      compare = paste0("The list opens on the later course in this course's own department that the most students took, if at least ", DOWNSTREAM_OWN_DEPT_DEFAULT_PCT, "% of them took one. Otherwise it opens on the later course that the most students took, in any department."),
      caution = c(
        "A course that many students take next may not be meant to follow this one.",
        "Every section of this tab uses the course you choose here. Did Passing It First Help? counts a pass of this course in any earlier term."),
      statistics = "course-dynamics#later-course"), title = "About this list")
  )
}

laterCourseUI <- function(id) {
  ns <- NS(id)
  tagList(
    subtab_header("Next Courses",
                  "Of this course's students, how many went on to a later course, how did they do in it by their grade here, and did passing this course first help?",
                  method = cedar_method_notes(start = cedar_definition_plain("downstream-outcomes"), statistics = "course-dynamics#later-course", definition = "downstream-outcomes")),
    laterCoursePickerUI(id, "next"),
    info_panel(
      "Settings",
      fluidRow(
        column(4, selectInput(ns("window_terms"), "Within", choices = LATER_COURSE_WINDOW_CHOICES,
                              selected = as.character(DOWNSTREAM_DEFAULT_WINDOW))),
        column(4, numericInput(ns("min_n"), "Min students per rate:", value = LATER_COURSE_MIN_N, min = 5, max = 100)),
        column(4, br(), actionButton(ns("update"), "Update Results", icon = icon("rotate"), class = "btn-primary"))
      ),
      tags$p(class = "text-note", "The window also sets which later courses the list offers. Change a setting, then click Update Results."),
      description = "Within 3 semesters (falls and springs), and 10 students per rate, unless changed."
    ),
    # Opened by the server while it follows students (cedar_with_loading()).
    cedar_loading_overlay(ns("load"), run_button = ns("update"), open_on_show = TRUE, emoji = "\U0001f332", loading_label = "Following students into the later course…",
                          uiOutput(ns("results")))
  )
}

# ── Layout helpers (no analysis) ─────────────────────────────────────────────


.later_course_fmt_pct <- function(x) {
  if (length(x) == 0L || is.na(x)) "—" else paste0(formatC(x, format = "f", digits = 1), "%")
}

.later_course_table <- function(d, columns, page_size = 25L, searchable = FALSE, ...) {
  reactable::reactable(
    d, theme = cedar_tbl_theme, striped = TRUE, highlight = TRUE, compact = TRUE,
    searchable = searchable, defaultPageSize = page_size,
    showPageSizeOptions = nrow(d) > page_size, pageSizeOptions = c(10, 25, 50),
    columns = columns, ...
  )
}

.later_course_campus_coldef <- function() reactable::colDef(name = "Campus", maxWidth = 90)

.later_course_rate_coldef <- function(name) {
  reactable::colDef(name = name, align = "right", na = "—",
                    format = reactable::colFormat(digits = 1, suffix = "%"))
}

# Column name for the pass rate in Y. For a set, the first term with any member
# passes only when everything taken from the set that term passed.
.later_course_passed_label <- function(r) {
  if (isTRUE(r$rollup)) "Passed what they took" else paste("Passed", r$course_y_label)
}

# One campus's counts, from everyone who took X down to the pass rate in Y:
# what is removed, what remains, and what became of it.
.later_course_steps <- function(steps) {
  sign <- c(total = "", removed = "−", denominator = "=", count = "",
            outcome = "", detail = "", unknown = "")
  row_class <- c(total = NA, removed = "text-muted", denominator = "fw-semibold",
                 count = "fw-semibold", outcome = NA, detail = "text-muted",
                 unknown = "text-muted")
  label_class <- c(detail = "ps-4", outcome = "ps-3", unknown = "ps-3")
  tags$table(
    class = "table table-sm mb-2",
    tags$tbody(lapply(seq_len(nrow(steps)), function(i) {
      role <- steps$role[[i]]
      cls <- row_class[[role]]
      tags$tr(
        class = if (!is.na(cls)) cls,
        tags$td(class = "text-end text-nowrap", paste0(sign[[role]], fmt_count(steps$n[[i]]))),
        tags$td(class = if (role %in% names(label_class)) label_class[[role]], steps$label[[i]])
      )
    }))
  )
}

# The two rates for one campus, with the counts behind them open underneath.
.later_course_headline_row <- function(h, r) {
  y <- r$course_y_label
  window <- paste0(r$window_terms, " semester", if (r$window_terms == 1L) "" else "s")
  small <- paste0("fewer than ", r$min_n, " students")
  n <- fmt_count
  cedar_stat_row(
    paste0(r$course_x, " taught on"), code = h$campus,
    cedar_stat_card(
      .later_course_fmt_pct(h$pct_took_y),
      paste0("took ", y, " within ", window),
      if (is.na(h$pct_took_y)) small else paste0(n(h$n_took_y), " of ", n(h$n_eligible), " who could have")
    ),
    cedar_stat_card(
      .later_course_fmt_pct(h$pct_pass),
      if (isTRUE(r$rollup)) "of them passed what they took" else paste0("of them passed ", y),
      if (is.na(h$pct_pass)) small else paste0(n(h$n_pass), " of ", n(h$n_graded), " with a grade")
    ),
    below = tagList(
      .later_course_steps(h$steps),
      if (isTRUE(r$rollup)) tags$p(class = "text-hint", paste0(
        "Nobody is removed for having passed one of these courses: passing one does not rule out the others. ",
        n(h$n_passed_y_before_x), " had passed one before ", r$course_x, " and ",
        n(h$n_passed_y_same_term), " in the same term; Course Order, below, counts them by year."))
      else if (h$n_passed_y_same_term > 0) tags$p(class = "text-hint", paste0(
        n(h$n_passed_y_same_term), " passed ", y, " in the same term as ", r$course_x,
        ". They stay among the ", n(h$n_eligible), " and count as taking ", y,
        " only if they enrolled in it again later."))
    )
  )
}

.later_course_term_reactable <- function(d, r) {
  x <- r$course_x
  y <- r$course_y_label
  .later_course_table(d, list(
    campus = .later_course_campus_coldef(),
    term_x = reactable::colDef(name = paste("Term of", x), cell = function(v) fmt_term(v), minWidth = 110),
    term_type = reactable::colDef(show = FALSE),
    n_in_x = cedar_count_coldef(paste("Took", x)),
    n_eligible = cedar_count_coldef("Could have taken it"),
    n_took_y = reactable::colDef(show = FALSE),
    pct_took_y = cedar_pct_count_coldef(paste("Took", y), d$n_eligible, of = TRUE),
    n_graded = reactable::colDef(show = FALSE),
    n_pass = reactable::colDef(show = FALSE),
    pct_pass = cedar_pct_count_coldef(.later_course_passed_label(r), d$n_graded, of = TRUE),
    n_not_graded = cedar_count_coldef("Not yet graded")
  ), defaultSorted = list(term_x = "desc"))
}

.later_course_band_reactable <- function(d, r) {
  .later_course_table(d, list(
    campus = .later_course_campus_coldef(),
    x_band = reactable::colDef(name = paste("Grade in", r$course_x), minWidth = 130, sortable = FALSE),
    n_eligible = cedar_count_coldef("Could have taken it"),
    n_took_y = reactable::colDef(show = FALSE),
    pct_took_y = cedar_pct_count_coldef(paste("Took", r$course_y_label), d$n_eligible, of = TRUE),
    n_graded = reactable::colDef(show = FALSE),
    n_pass = reactable::colDef(show = FALSE),
    pct_pass = cedar_pct_count_coldef(.later_course_passed_label(r), d$n_graded, of = TRUE)
  ))
}

.later_course_timing_reactable <- function(d, r) {
  y <- r$course_y_label
  .later_course_table(d, list(
    campus = .later_course_campus_coldef(),
    when = reactable::colDef(name = paste("Took", y), minWidth = 150, sortable = FALSE),
    n = cedar_count_coldef("Students"),
    pct_of_continuers = .later_course_rate_coldef(paste("Share of those who took", y)),
    cum_pct_of_eligible = .later_course_rate_coldef("Had taken it by then, of all who could"),
    n_graded = reactable::colDef(show = FALSE),
    n_pass = reactable::colDef(show = FALSE),
    pct_pass = cedar_pct_count_coldef(.later_course_passed_label(r), d$n_graded, of = TRUE)
  ))
}

.later_course_instructor_reactable <- function(d, r) {
  x <- r$course_x
  y <- r$course_y_label
  bands <- names(GRADE_LETTER_BANDS)
  passed <- .later_course_passed_label(r)
  band_cols <- unlist(lapply(bands, function(b) {
    stats::setNames(
      list(cedar_pct_count_coldef(paste0("After ", b), d[[paste0("graded_", b)]], of = TRUE),
           reactable::colDef(show = FALSE)),
      c(paste0("pass_", b), paste0("graded_", b))
    )
  }), recursive = FALSE)
  .later_course_table(
    d,
    c(list(
      campus = .later_course_campus_coldef(),
      instructor = reactable::colDef(name = paste("Instructor in", x), minWidth = 170),
      n_eligible = cedar_count_coldef(paste("Could have taken", y)),
      pct_x_pass = .later_course_rate_coldef(paste("Passed", x)),
      pct_x_a_or_b = .later_course_rate_coldef(paste("A or B in", x)),
      n_took_y = reactable::colDef(show = FALSE),
      pct_took_y = cedar_pct_count_coldef(paste("Took", y), d$n_eligible, of = TRUE),
      n_graded = reactable::colDef(show = FALSE),
      n_pass = reactable::colDef(show = FALSE),
      pct_pass = cedar_pct_count_coldef(passed, d$n_graded, of = TRUE),
      n_dfw = reactable::colDef(show = FALSE),
      pct_dfw = cedar_pct_count_coldef(paste("DFW in", y), d$n_graded, of = TRUE)
    ), band_cols),
    searchable = TRUE,
    columnGroups = list(
      reactable::colGroup(name = paste0(passed, ", by grade in ", x), columns = paste0("pass_", bands))
    )
  )
}

.later_course_order_reactable <- function(d, r) {
  x <- r$course_x
  y <- r$course_y_label
  .later_course_table(d, list(
    campus = .later_course_campus_coldef(),
    acad_year = reactable::colDef(name = "Academic year"),
    students_taking_x = cedar_count_coldef(paste("Took", x)),
    passed_y_before_x = cedar_count_coldef(paste("Passed", y, "before")),
    passed_y_same_term = cedar_count_coldef(paste("Passed", y, "the same term")),
    passed_y_before_or_same = cedar_count_coldef("Either"),
    pct_before_or_same = .later_course_rate_coldef("Either, %")
  ))
}

# Whether the two largest instructor groups started alike, or why that cannot
# be said: a block of How Far to Trust It, shown only behind the gate.
.later_course_balance_section <- function(r) {
  b <- r$balance
  x <- r$course_x
  title <- "Did the Two Largest Instructor Groups Start Alike?"
  if (is.null(b)) {
    return(div(class = "cedar-alike-block", section_heading(title, level = "h6"), tags$p(
      class = "text-note", "The balance check could not be built for this run; the rates above do not depend on it.")))
  }
  if (is.null(b$balance)) {
    return(div(class = "cedar-alike-block", section_heading(title, level = "h6"), tags$p(
      class = "text-note",
      paste0("A balance check compares two instructors' students who went on to ", r$course_y_label,
             ", and needs ", b$min_n, " such students in each group. ", b$n_comparable, " of ",
             b$n_groups, " instructor groups have that many, so no two can be compared."))))
  }
  cedar_alike_block(
    b$balance, c(b$reference_instructor, b$comparison_instructor),
    paste0("Students of ", b$reference_instructor, " (", b$reference_campus, ", ", b$n_treatment,
           ") and of ", b$comparison_instructor, " (", b$comparison_campus, ", ", b$n_control,
           ") who went on to ", r$course_y_label, ", measured as they entered ", x, "."),
    compare = "We compare what we know about the two instructors' students before they took the course.",
    caution = "This does not change the table above. If the two groups were different to begin with, a gap between their rows may come from that and not from the instructors.",
    title = title)
}

# The whole result. `access` is whether the instructor gate is open now.
later_course_view <- function(r, ns, access) {
  x <- r$course_x
  y <- r$course_y_label
  window <- paste0(r$window_terms, " semester", if (r$window_terms == 1L) "" else "s")
  types <- later_course_term_types(r)
  tagList(
    div(class = "scope-bar scope-bar--stacked", later_course_scope_note(r)),
    dashboard_subsection(
      paste0(x, " → ", y),
      paste0("How many of ", x, "'s students took ", y, " within ", window, ", and how many of them passed it."),
      method = cedar_method_notes(
        start = paste0("We start with each student's first time in ", x, ", in the terms shown in the bar above. We count students who were still registered at the end and students who withdrew late."),
        count = c(
          paste0("We look at the next ", window, " and count the students who took ", y, "."),
          paste0("The pass rate is out of the students who took it and have a grade. The counts are under each pair of rates.")),
        left_out = c(
          paste0("Students whose next ", window, " are not complete in our records yet. They have not had the same chance."),
          if (!isTRUE(r$rollup)) paste0("Students who had already passed ", y, " before they took ", x, ".")),
        caution = "This follows one group of students forward. It does not compare them with students who skipped the first course.",
        statistics = "course-dynamics#later-course"),
      if (isTRUE(r$rollup)) tags$p(class = "text-hint", paste0(
        "Each student counts once, at the first term they took any of these courses, and passed only if they passed everything they took from them that term: ",
        paste(r$course_y, collapse = ", "), ".")),
      lapply(later_course_headline(r), .later_course_headline_row, r = r)
    ),
    dashboard_subsection(
      "Over Time",
      paste0("The same students grouped by the term they took ", x, ", each term type its own line: have the two rates risen or fallen from one term to the next?"),
      method = cedar_method_notes(
        start = paste0("We take the same students and group them by the term they took ", x, "."),
        count = "The two rates are worked out as above, one term at a time. Fall, spring and summer have their own lines, because different students take the course in each.",
        left_out = c(
          paste0("A term needs at least ", r$min_n, " students for a rate."),
          paste0("Some students in recent terms have no grade in ", y, " yet. The table counts them.")),
        statistics = "course-dynamics#later-course"),
      checkboxGroupInput(ns("term_type"), "Term types",
                         choices = stats::setNames(types, tools::toTitleCase(types)),
                         selected = r$main_term_type, inline = TRUE),
      plotly::plotlyOutput(ns("trend_plot"), height = "340px"),
      uiOutput(ns("trend_status")),
      cedar_data_panel(reactable::reactableOutput(ns("term_table")), description = "Each term's rates.")
    ),
    dashboard_subsection(
      paste0("Results in ", y, " by Grade in ", x),
      paste0("Students who took ", y, " after ", x, ", grouped by the grade they earned in ", x,
             ": the grade tells you more about how they did later than anything else here."),
      method = cedar_method_notes(
        count = "Each rate shows how many students it is out of.",
        left_out = paste0("A group needs at least ", r$min_n, " students for a rate.")),
      .later_course_band_reactable(later_course_band_table(r), r)
    ),
    dashboard_subsection(
      paste0("When They Took ", y),
      paste0("How soon after ", x, " its students took ", y, ", and how many of each group passed it."),
      method = cedar_method_notes(
        start = paste0("We take the students who took ", y, " within ", window, " of ", x, "."),
        count = paste0("We count the falls and springs between the two courses. A summer course counts toward the fall that follows. The pass rate is out of each row's students who have a grade in ", y, "."),
        left_out = paste0("A row needs at least ", r$min_n, " students for a rate."),
        caution = paste0("Students chose when to take ", y, ". Those who waited may have had a lower grade in ", x, ", a heavier load or a change of major. A difference between rows does not show what waiting does."),
        statistics = "course-dynamics#later-course"),
      .later_course_timing_reactable(later_course_timing_table(r), r)
    ),
    dashboard_subsection(
      paste0("By Instructor in ", x),
      paste0("Students grouped by their instructor in their first attempt at ", x, ". Read the ", x,
             " columns first. If an instructor passed fewer students, those who went on are a stronger group, and may do better later for that reason. The last columns compare students with the same grade in ",
             x, ". This does not measure teaching, and it should not be used to evaluate anyone."),
      if (access) .later_course_instructor_reactable(later_course_instructor_table(r), r)
      else instructorGateUI(ns("instructor_gate")),
      # The check that belongs to this table: were two instructors' students
      # alike to begin with? It says nothing about the course-level rates above.
      if (access) .later_course_balance_section(r)
    ),
    downstream_trust_section(
      paste0("How many students had already passed ", y, " before they took ", x, ", or passed it in the same term."),
      div(class = "cedar-alike-block",
        section_heading("Course Order", level = "h6"),
        tags$p(class = "text-hint", paste0(
          "Students who had already passed ", y, " before ", x, " or in the same term, by the academic year of their first ",
          x, " attempt. Students who had passed it earlier are not in the rates above",
          if (isTRUE(r$rollup)) " when one later course is chosen. With several chosen, no one is left out" else "",
          ". Students who passed both in the same term are. \"Either\" counts each student once.")),
        .later_course_order_reactable(later_course_order_table(r), r)
      )
    )
  )
}

# ── Server ───────────────────────────────────────────────────────────────────

# course, campus      reactives: the Course Dynamics course (its course id)
#                     and campus inputs (campus NULL means every campus).
# students, attempts, programs, applicants, student_terms, edges
#                     CEDAR tables and the data edges; applicants may be NULL.
# default_options     reactive: get_downstream_course_options() at the default
#                     window.
# view                reactive: the open Downstream subtab's value, NULL when
#                     Downstream is not open. The list is built when a subtab
#                     that reads it is open; this view runs on "next_courses"
#                     (and on "glance", which reads its result).
# instructor_access   the session's shared instructor-gate flag.
# instructor_password the configured password ("" when none is).
# page_overlay        the id of the page's loading overlay, or NULL. At a Glance
#                     runs this view while its subtab, and the overlay on it,
#                     is hidden: the wait is then shown on the page's overlay
#                     (ISSUES I82).
# ── Shared results ───────────────────────────────────────────────────────────
#
# Downstream's results are the same for every session, so each is built once
# and shared (cedar_shared_result()). A job is one result's key and its build.
# The page (this module and server.R) and the build ahead at start make their
# jobs here, so a result built ahead is the one the page asks for
# (R/modules/graduation.R is the pattern).
#
# tables   named list: registrations, sections, attempts, programs,
#          applicants, student_terms, dims, edges (programs and applicants may
#          be NULL). A job reads the ones it names.
#
# What a view opens on is named once, for its control and for its job: a
# result built ahead under another value is one no page asks for.
LATER_COURSE_MIN_N <- 10L
COURSE_SEQUENCE_MIN_N <- 15L

# The later courses a course's students took, within a follow-up window.
downstream_course_options_job <- function(tables, course, campus = NULL,
                                          window_terms = DOWNSTREAM_DEFAULT_WINDOW) {
  window_terms <- as.integer(window_terms)
  list(key = list("downstream_course_options", course, campus, window_terms),
       build = function() get_downstream_course_options(
         tables$registrations, tables$attempts, course,
         list(campus = campus, window_terms = window_terms, min_n = 15L, data_edges = tables$edges)))
}

# The later course the later views open on: none when the list offers none.
later_course_opening_choice <- function(options, course, registrations) {
  downstream_default_course(options, course_sequel(CEDAR_COURSE_SEQUELS, course, registrations))
}

# Next Courses for one pair of courses: the outcomes and, with the programs
# table, the instructor balance check. The outcomes stand without the check;
# `keep` then declines to store the result, so the next reader builds it whole.
later_course_job <- function(tables, course_x, course_y, campus = NULL,
                             window_terms = DOWNSTREAM_DEFAULT_WINDOW, min_n = LATER_COURSE_MIN_N) {
  opt <- list(course_x = course_x, course_y = course_y, campus = campus,
              window_terms = as.integer(window_terms), min_n = as.integer(min_n),
              data_edges = tables$edges)
  whole <- TRUE
  list(
    key = list("later_course", opt[setdiff(names(opt), "data_edges")]),
    build = function() {
      payload <- build_later_course(tables$registrations, tables$attempts, opt)
      if (!is.null(payload) && !is.null(tables$programs)) {
        # The page says the check is missing rather than failing the run.
        payload <- tryCatch(
          later_course_balance(payload, tables$registrations, tables$attempts, tables$programs,
                               tables$applicants, tables$student_terms, list(data_edges = tables$edges)),
          error = function(e) {
            cedar_notify_caught("Instructor balance check unavailable", e, type = "warning", duration = 8)
            whole <<- FALSE
            payload
          }
        )
      }
      payload
    },
    keep = function(value) whole
  )
}

# Did Passing It First Help? for one pair of courses (the course-sequence
# comparison, drawn by server.R). `settings` holds what its controls hold:
# act_min, act_max, hs_gpa_min, hs_gpa_max (NULL for no window), min_n, and
# compare_with (who those who passed it first are set against; the page and
# the build ahead open on "no_prior_pass", written into the key either way).
course_sequence_job <- function(tables, course_x, course_y, campus = NULL, settings = list()) {
  opt <- list(
    course_x    = course_x,
    compare_with = settings$compare_with %||% "no_prior_pass",
    # Both courses by id; the shared picker lists course ids already.
    course_y    = unique(vapply(course_y, course_id_of, character(1), tbl = tables$sections,
                                caller = "course_sequence_job", USE.NAMES = FALSE)),
    act_min     = settings$act_min,
    act_max     = settings$act_max,
    min_n       = as.integer(settings$min_n %||% COURSE_SEQUENCE_MIN_N),
    hs_gpa_min  = settings$hs_gpa_min,
    hs_gpa_max  = settings$hs_gpa_max,
    campus      = campus
  )
  list(key = list("course_sequence", opt),
       build = function() get_course_sequence_effect(
         students = tables$registrations, attempts = tables$attempts, programs = tables$programs,
         applicants = tables$applicants, opt = opt, student_terms = tables$student_terms,
         data_edges = tables$edges))
}

# ── Built ahead at start ─────────────────────────────────────────────────────
#
# Downstream is opened for a course the reader picks, so no one view can be
# built ahead for everyone. The courses analysed most are: for each, what At a
# Glance asks for as it opens, on the campuses the page opens on, so the first
# reader of the day does not wait either. Any other course, campus or setting
# is built when first asked for.

# How far back the timing log is read for the courses analysed most.
DOWNSTREAM_AHEAD_DAYS <- 30L

# The `n` courses analysed most in the last DOWNSTREAM_AHEAD_DAYS days, most
# first, as their readers picked them (the code in the course picker).
downstream_courses_ahead <- function(timings, n, today = Sys.Date()) {
  most_run_report_values(timings, "course_report", "course", n = n, since = today - DOWNSTREAM_AHEAD_DAYS)
}

# The jobs for those courses, nine a course, each a turn of its own (R
# answers one request at a time, and a click made meanwhile is answered
# between two): the later-course list, Next Courses for the later course it
# opens on and for each of the later courses the most students took (At a
# Glance's), the settings Against Non-Takers opens on, that comparison, the
# same comparison within each classification group (At a Glance > By
# Classification; with the admissions records only), and Did Passing It
# First Help? for the later course Next Courses opens on. The
# later courses and the settings are read off results built a turn before, so
# every job is made when its turn comes; a course with no later course, or no
# comparison to open on, has nothing to build there, and a later course built
# already is not built again. A picked code is resolved to its course as the
# page resolves it (course_id_of()).
downstream_preload_jobs <- function(tables, courses, campus = NULL,
                                    cache = function() shiny::getShinyOption("cache")) {
  campus <- if (length(campus) > 0L) campus else NULL
  shared <- function(job) cedar_shared_result(job$key, job$build, cache())
  one_course <- function(code) {
    id <- function() course_id_of(tables$sections, code, "downstream_preload_jobs")
    later <- function() later_course_opening_choice(
      shared(downstream_course_options_job(tables, id(), campus)), id(), tables$registrations)
    settings <- function() course_cohort_opening_settings(shared(course_cohort_defaults_job(tables, id(), campus)))
    most_taken <- function(rank) {
      function() {
        y <- downstream_most_taken_courses(shared(downstream_course_options_job(tables, id(), campus)),
                                           DOWNSTREAM_GLANCE_LATER_COURSES)
        if (length(y) >= rank) later_course_job(tables, id(), y[[rank]], campus)
      }
    }
    c(list(
      function() downstream_course_options_job(tables, id(), campus),
      function() { y <- later(); if (length(y) > 0L) later_course_job(tables, id(), y, campus) }),
      lapply(seq_len(DOWNSTREAM_GLANCE_LATER_COURSES), most_taken), list(
      function() course_cohort_defaults_job(tables, id(), campus),
      function() { s <- settings(); if (course_cohort_settings_complete(s)) course_cohort_job(tables, id(), s) },
      function() {
        defaults <- shared(course_cohort_defaults_job(tables, id(), campus))
        s <- course_cohort_opening_settings(defaults)
        if (course_cohort_settings_complete(s) && !is.null(tables$applicants)) {
          course_similar_groups_job(tables, id(), defaults,
                                    scope = list(campus = s$campus, term = s$terms, comparison = COURSE_COHORT_COMPARISON))
        }
      },
      function() { y <- later(); if (length(y) > 0L) course_sequence_job(tables, id(), y, campus) }
    ))
  }
  as.list(do.call(c, lapply(courses, one_course)))
}

LATER_COURSE_PICKER_SLOTS <- "next"
LATER_COURSE_LIST_VIEWS <- c("glance", "next_courses")
LATER_COURSE_RUN_VIEWS <- c("glance", "next_courses")

laterCourseServer <- function(id, course, campus, students, attempts, programs, applicants,
                              student_terms, edges, default_options, view, instructor_access,
                              instructor_password, page_overlay = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    result <- reactiveVal(NULL)
    last_run <- reactiveVal(NULL)
    # At a Glance: Next Courses for each later course the most students took.
    most_taken <- reactiveVal(NULL)
    most_taken_last <- reactiveVal(NULL)
    tables <- list(registrations = students, attempts = attempts, programs = programs,
                   applicants = applicants, student_terms = student_terms, edges = edges)
    # The later course(s) both subtabs read; each picker writes it.
    chosen <- reactiveVal(character())
    instructorGateServer("instructor_gate", instructor_access, instructor_password,
                         what = "Later-course results by instructor")

    # A result always describes the course and campus above it.
    # A new course is a new question: its later course is chosen afresh.
    observeEvent(list(course(), campus()), {
      result(NULL); last_run(NULL); chosen(character()); most_taken(NULL); most_taken_last(NULL)
    }, ignoreInit = TRUE)

    window_terms <- reactive(as.integer(input$window_terms %||% DOWNSTREAM_DEFAULT_WINDOW))

    course_options <- reactive({
      req(course(), isTRUE(view() %in% LATER_COURSE_LIST_VIEWS))
      k <- window_terms()
      tryCatch(
        if (identical(k, DOWNSTREAM_DEFAULT_WINDOW)) default_options() else {
          job <- downstream_course_options_job(tables, course(), campus(), k)
          cedar_shared_result(job$key, job$build)
        },
        error = function(e) {
          cedar_notify_caught("Later-course list", e)
          NULL
        }
      )
    })

    # Keep what was chosen while the list still offers it; otherwise open on
    # the default later course, so neither subtab opens empty.
    observe({
      opts <- course_options()
      offered <- if (is.null(opts)) character() else opts$subject_course
      current <- chosen()
      keep <- intersect(current, c(offered, CR_ROLLUP_SENTINEL))
      if (length(keep) == 0L) chosen(later_course_opening_choice(opts, course(), students))
      else if (!identical(keep, current)) chosen(keep)
    })

    lapply(LATER_COURSE_PICKER_SLOTS, function(slot) {
      input_id <- paste0("course_y_", slot)
      output[[paste0("picker_", slot)]] <- renderUI({
        choices <- downstream_course_choices(course_options(), include_rollup = TRUE)
        offered <- unlist(choices, use.names = FALSE)
        selectizeInput(
          ns(input_id), "Later course(s) its students took", choices = choices,
          selected = intersect(isolate(chosen()), offered), multiple = TRUE, width = "100%",
          options = list(placeholder = if (length(offered) > 0) "Choose one or more…"
                                       else "No later course had 15 students")
        )
      })
      # A picker that arrives empty is not a choice: clearing one keeps the
      # last course until another is picked.
      observeEvent(input[[input_id]], {
        if (!setequal(input[[input_id]], chosen())) chosen(input[[input_id]])
      }, ignoreInit = TRUE)
    })
    observeEvent(chosen(), {
      for (slot in LATER_COURSE_PICKER_SLOTS) {
        input_id <- paste0("course_y_", slot)
        if (!is.null(input[[input_id]]) && !setequal(input[[input_id]], chosen())) {
          updateSelectizeInput(session, input_id, selected = chosen())
        }
      }
    }, ignoreNULL = FALSE)

    # The chosen later course(s), the department rollup expanded to its courses.
    resolved_y <- reactive({
      y <- chosen()
      if (CR_ROLLUP_SENTINEL %in% y) {
        opts <- course_options()
        y <- union(setdiff(y, CR_ROLLUP_SENTINEL), opts$subject_course[opts$same_dept %in% TRUE])
      }
      y
    })

    run_later_course <- function(y) {
      result(NULL)
      # Shared by every session (cedar_shared_result()): the tables are fixed
      # for the life of the process, so one pair of courses under one set of
      # settings is followed once, behind the overlay, by the first session to
      # ask (or ahead, at start, for the courses opened most). A run that
      # lost its balance check to an error is shown to this session and not
      # kept.
      job <- later_course_job(tables, course(), y, campus(), window_terms(), input$min_n %||% LATER_COURSE_MIN_N)
      overlay <- if (identical(view(), "glance") && !is.null(page_overlay)) page_overlay else session$ns("load")
      result(cedar_shared_result(
        job$key,
        function() cedar_with_loading(session, overlay, label = "Following students into the later course…",
                                      report_type = "later_course", {
          tryCatch(job$build(), error = function(e) {
            cedar_notify_caught("Next Courses", e)
            NULL
          })
        }),
        keep = job$keep
      ))
    }

    # Run when this view is wanted and its question has changed: another
    # course, campus or later course, or Update Results after a setting.
    observe({
      req(course(), isTRUE(view() %in% LATER_COURSE_RUN_VIEWS))
      y <- resolved_y()
      req(length(y) > 0L)
      key <- list(course(), campus(), y, cedar_click_count(input$update))
      if (identical(key, isolate(last_run()))) return()
      last_run(key)
      isolate(run_later_course(y))
    })

    # At a Glance reads Next Courses on its defaults for each of the later
    # courses the most students took, each a shared result of its own (the
    # one a reader who picks that course here is shown). A course whose run
    # failed is left out; its notice says why.
    observe({
      req(course(), identical(view(), "glance"))
      opts <- tryCatch(default_options(), error = function(e) {
        if (inherits(e, "shiny.silent.error")) stop(e)
        cedar_notify_caught("Later-course list", e)
        NULL
      })
      ys <- downstream_most_taken_courses(opts, DOWNSTREAM_GLANCE_LATER_COURSES)
      key <- list(course(), campus(), ys)
      if (identical(key, isolate(most_taken_last()))) return()
      most_taken_last(key)
      overlay <- if (!is.null(page_overlay)) page_overlay else session$ns("load")
      isolate(most_taken(Filter(Negate(is.null), lapply(ys, function(y) {
        job <- later_course_job(tables, course(), y, campus())
        cedar_shared_result(
          job$key,
          function() cedar_with_loading(session, overlay, label = paste0("Following students into ", y, "\u2026"),
                                        report_type = "later_course", {
            tryCatch(job$build(), error = function(e) {
              cedar_notify_caught("Next Courses", e)
              NULL
            })
          }),
          keep = job$keep
        )
      }))))
    })

    output$results <- renderUI({
      r <- result()
      if (is.null(r)) return(empty_state("Choose a later course above; the results follow."))
      later_course_view(r, ns, isTRUE(instructor_access()))
    })

    output$trend_plot <- plotly::renderPlotly({
      r <- result()
      req(r, length(input$term_type) > 0)
      p <- plot_later_course_trend(r, input$term_type)
      req(!is.null(p))
      p
    })
    # Only why the chart is empty.
    output$trend_status <- renderUI({
      r <- result()
      req(r, length(input$term_type) > 0)
      if (nrow(later_course_trend(r, input$term_type)) == 0L) {
        tags$p(class = "text-note", paste0("No term of this type has ", r$min_n, " students to give a rate."))
      }
    })
    output$term_table <- reactable::renderReactable({
      r <- result()
      req(r, length(input$term_type) > 0)
      .later_course_term_reactable(later_course_term_table(r, input$term_type), r)
    })

    # For Prepared for It and At a Glance: the chosen later course(s), with
    # the department rollup resolved, this view's result, the list, and the
    # results for the later courses the most students took.
    list(course_y = resolved_y, result = result, options = course_options, most_taken = most_taken)
  })
}
