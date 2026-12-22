# Bird's Eye > Course Formats: the payload, the page's scope and a text preview
#
# How students do in each kind of section, who takes each and which colleges
# teach it. A section's format has two parts, read one at a time: how long it
# runs (full term, a half, an intersession) and how it is delivered (in person,
# online, hybrid). Both come from attach_section_format(), through the
# institution's section_formats.csv.
#
# Nothing is counted here: every figure is get_dfw_term_series() grouped one
# way (the format; the format and where each student stood when the term
# began; the format and the student's major; the format and the college that
# offers the course; the two parts of the format together), under DFW Rates'
# scope rules: one course level and one
# term type at a time, the teaching campus, graded terms only. The same course
# taught two ways is a result of its own (get_course_format_comparison(), one
# for each part; R/features/course-format-comparison-view.R draws it): it takes
# as long again as the rest, and the page does not wait for it.
#
# The page describes and does not explain: who signs up for an online or a
# late-starting section is not known to be alike, and the formats hold
# different courses (course_format_caveat()).
#
# The page leaves out the sections kept for one program's own students (an
# accelerated online program's, marked program_only in section_formats.csv):
# its students did not choose a kind of section, their program did. The same
# course's other sections stay (course_formats_page_opt(); the user,
# 2026-12-22).
#
# Exported functions:
#   build_course_formats(attempts, sections, student_terms, dims, formats, opt)
#   course_formats_default_scope(campuses, terms), course_formats_page_scope(...),
#   course_formats_page_opt(scope, edges)
#   format_course_formats(payload)

#' The two ways the page reads a section's format, as its switch names them.
COURSE_FORMAT_AXES <- c("How long the section runs" = "length", "How it is delivered" = "delivery")
#' The course levels the page offers, one at a time: a level's courses differ
#' too much from another's for one rate to cover both.
COURSE_FORMAT_LEVELS <- c("Lower division" = "lower", "Upper division" = "upper", "Graduate" = "grad")

#' The Course Formats payload
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param sections `cedar_sections`, for each section's delivery method.
#' @param student_terms `cedar_student_terms`, for where each student stood.
#' @param dims The dimension tables (`cedar_dims`), for college and major names.
#' @param formats `CEDAR_SECTION_FORMATS`.
#' @param opt get_dfw_term_series()' options: `term_type`, `level`, `campus`,
#'   `college` (the courses the colleges chosen offer; default every
#'   college's), `from_term`, `to_term`, `data_edges`, `program_only` (the
#'   page leaves them out, course_formats_page_opt()).
#' @return A `course_formats` list: `overall` (the scope with no grouping),
#'   `by` (named by axis, `length` and `delivery`, each a list of four
#'   series: `format`, `who` (format and student group), `major` (format and
#'   the student's major, student_term_major(), in the last term read only)
#'   and `where` (format and
#'   college, with `college_name`; with `opt$college`, format and
#'   department, with `department_name`)), `crossed` (both parts of the
#'   format together), `major_names` (each major group read to its label,
#'   name_major_groups()) and `meta` (the scope, `college` and
#'   `college_name`, `graded_edge`, the series' floors, `format_gaps` and
#'   `program_only_left_out`, the attempts and sections left out over the
#'   terms read, NULL when none are).
build_course_formats <- function(attempts, sections, student_terms, dims, formats, opt = list()) {
  opt$college <- .dfw_dash_colleges(opt$college)
  series <- function(group_cols, o = opt) {
    get_dfw_term_series(attempts, o, group_cols, student_terms = student_terms,
                        sections = sections, formats = formats)
  }
  overall <- series(character())
  # The majors are read in the page's last term alone, the one its section
  # shows: a series of every term by format and major is a quarter of the build.
  latest_opt <- utils::modifyList(opt, list(from_term = dplyr::last(overall$terms$term)))
  # Where each format is taught: each college's part of it, or with colleges
  # chosen each of their departments', the level below (as DFW Rates does).
  by <- lapply(SECTION_FORMAT_COLS, function(col) {
    where <- if (is.null(opt$college)) {
      w <- series(c(col, "college"))
      w$terms$college_name <- .dfw_dash_college_names(w$terms$college, dims)
      w
    } else {
      w <- series(c(col, "department"))
      w$terms$department_name <- .dfw_dash_department_names(w$terms$department, dims)
      w
    }
    list(format = series(col), who = series(c(col, "student_group")), major = series(c(col, "major"), latest_opt),
         where = where)
  })
  crossed <- series(unname(SECTION_FORMAT_COLS))
  majors <- unique(unlist(lapply(by, function(b) as.character(b$major$terms$major))))
  cedar_debug("[course-formats.R] ", nrow(overall$terms), " terms, ", nrow(crossed$terms), " format-terms")
  structure(list(
    overall = overall, by = by, crossed = crossed, major_names = name_major_groups(majors, dims),
    meta = list(term_type = opt$term_type, level = overall$meta$level, campus = opt$campus,
                college = opt$college,
                college_name = if (is.null(opt$college)) NULL else .dfw_dash_college_names(opt$college, dims),
                from_term = opt$from_term, to_term = opt$to_term, graded_edge = overall$meta$graded_edge,
                min_term_n = overall$meta$min_term_n, min_trend_terms = overall$meta$min_trend_terms,
                format_gaps = crossed$meta$format_gaps, program_only_left_out = overall$meta$program_only_left_out)
  ), class = "course_formats")
}

# ── The page's scope ──────────────────────────────────────────────────────────

#' The scope the Course Formats page opens on
#'
#' DFW Rates' opening scope and the first course level offered. The page's UI
#' and the startup preload both read it here.
#'
#' @param campuses,terms As dfw_rates_default_scope() takes them.
#' @return dfw_rates_default_scope()'s list and `level`.
course_formats_default_scope <- function(campuses, terms) {
  c(dfw_rates_default_scope(campuses, terms), list(level = unname(COURSE_FORMAT_LEVELS)[[1]]))
}

#' One scope of the Course Formats page, in one form
#'
#' @param term_type,campus,from_term,to_term,college As dfw_rates_page_scope() takes them.
#' @param level One course level (COURSE_FORMAT_LEVELS).
#' @return dfw_rates_page_scope()'s list and `level`.
course_formats_page_scope <- function(term_type, campus = NULL, from_term, to_term, level, college = NULL) {
  level <- as.character(level)
  if (length(level) != 1L || !level %in% COURSE_FORMAT_LEVELS) {
    stop("[course-formats.R] The Course Formats page takes one course level: ",
         paste(COURSE_FORMAT_LEVELS, collapse = ", "), ".", call. = FALSE)
  }
  c(dfw_rates_page_scope(term_type, campus, from_term, to_term, college), list(level = level))
}

#' The options the Course Formats page builds a scope under
#'
#' @param scope [course_formats_page_scope()].
#' @param edges The data edges.
#' @return The `opt` [build_course_formats()] takes: the page leaves out the
#'   sections kept for one program's own students.
course_formats_page_opt <- function(scope, edges) {
  c(dfw_rates_page_opt(scope, edges), list(level = scope$level, program_only = "leave_out"))
}

# ── Text preview ──────────────────────────────────────────────────────────────

#' The Course Formats payload as text
#'
#' @param payload build_course_formats() output.
#' @return One character string.
format_course_formats <- function(payload) {
  facts <- describe_course_formats_scope(payload)
  pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
  axis_lines <- function(axis) {
    latest <- course_format_latest_table(payload, axis)
    trend <- course_format_trend_table(payload, axis)
    col <- SECTION_FORMAT_COLS[[axis]]
    who <- course_format_who_table(payload, axis)
    where <- course_format_where_table(payload, axis)
    majors <- course_format_major_table(payload, axis)
    wide <- function(t, first) {
      keys <- names(t$formats)
      apply(as.data.frame(t$rows), 1, function(r) {
        paste0("    ", formatC(substr(r[[first]], 1, 30), width = -30), " ",
               paste(sprintf("%6s", pct(100 * as.numeric(r[keys]))), collapse = " "))
      })
    }
    c(paste0("By ", tolower(names(COURSE_FORMAT_AXES)[COURSE_FORMAT_AXES == axis])),
      paste0("  ", fmt_term(latest$term), ": share of attempts, DFW rate (DFW grades of attempts)"),
      sprintf("    %-22s %6s  %6s  (%s of %s)", latest$rows[[col]], pct(100 * latest$rows$share_attempts),
              pct(latest$rows$dfw_pct), ifelse(is.na(latest$rows$n_dfw), "—", fmt_count(latest$rows$n_dfw)),
              fmt_count(latest$rows$n_attempts)),
      "  Term by term (first term -> last, trend)",
      sprintf("    %-22s %6s -> %6s  %s", trend$label, pct(trend$first_pct), pct(trend$last_pct),
              unname(DFW_DIRECTION_LABELS[dplyr::coalesce(trend$direction, "none")])),
      paste0("  Who takes each, ", fmt_term(who$term), " (share of the format's attempts): ",
             paste(who$formats, collapse = " | ")),
      wide(who, "student_group"),
      paste0("  Which majors take each, ", fmt_term(majors$term), " (share of the kind's attempts, then of ",
             tolower(majors$reference), " attempts)"),
      unlist(lapply(majors$formats, function(f) {
        r <- majors$rows[majors$rows$format == f, , drop = FALSE]
        c(paste0("    ", f, ", ", fmt_count(sum(r$n_attempts)), " attempts"),
          sprintf("      %-46s %6s  %6s", substr(r$major_label, 1, 46), pct(100 * r$share), pct(100 * r$reference_share)))
      })),
      paste0("  Where each is taught, ", fmt_term(where$term), " (share of the ", where$unit, "'s attempts): ",
             paste(where$formats, collapse = " | ")),
      wide(where, "unit_name"))
  }
  crossed <- course_format_crossed_table(payload)
  paste(c(
    "Course Formats",
    paste0("  ", names(facts), ": ", facts),
    unlist(lapply(unname(COURSE_FORMAT_AXES), axis_lines)),
    paste0("Length and delivery together, ", fmt_term(crossed$term), " (DFW rate; attempts): ",
           paste(crossed$deliveries, collapse = " | ")),
    apply(as.data.frame(crossed$rows), 1, function(r) {
      keys <- names(crossed$deliveries)
      paste0("    ", formatC(r[["length_format"]], width = -18), " ",
             paste(sprintf("%6s (%s)", pct(as.numeric(r[paste0("pct_", keys)])),
                           trimws(format(as.integer(r[paste0("n_", keys)]), big.mark = ","))), collapse = "  "))
    }),
    course_format_caveat()
  ), collapse = "\n")
}
