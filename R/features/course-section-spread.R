# course-section-spread.R — Course Dynamics > Overview: do a course's
# sections grade alike? And Course Dynamics > DFW: do its instructors?
#
# One course's sections, term by term: each section's DFW rate set against
# the course's rate that term and the range chance gives a section its size,
# and how far apart the sections sit beyond chance, on average and over time.
# With `unit = "instructor"` the same for its instructors, each instructor's
# sections in a term pooled (Course Dynamics > DFW > Instructors Term by
# Term): there the gap is drawn over the terms beside what chance alone gives
# classes of those sizes, so a reader sees whether chance is the whole story.
#
# Every number is get_dfw_section_spread()'s (cones/dfw-section-spread.R),
# the cone Bird's Eye > DFW Rates reads for every course at once. This asks
# it for one course, with each section, one term type at a time (a spread's
# direction is read within a term type), and sets the answers side by side.
# It is not a sibling calculation: nothing is counted here.
#
# A section is drawn for everyone, as a dot that names no one, and its CRN is
# never shown. Who taught it is another matter: a section's rate beside its
# instructor's name is one instructor's rate, so the name is written only for
# a viewer who has opened the instructor gate (the module passes that in),
# into a dot's hover text and into the table of sections.
#
#   Calculation   build_course_section_spread(attempts, opt)
#   Plot prep     section_spread_findings(payload, term_type)
#                 section_spread_default_type(payload)
#                 section_strip_data(payload, term_type, with_instructor)
#                 section_spread_lines(payload, term_type)
#                 section_term_table(payload, term_type)
#                 section_instructor_table(payload, term_type)   names instructors
#   Plotting      plot_section_strip(strip)
#                 plot_section_spread_lines(lines)
#   Text preview  format_course_section_spread(payload, term_type)
#
# Depends on: get_dfw_section_spread() (cones/dfw-section-spread.R)
#             prepare_dfw_attempts(), DFW_TERM_TYPES (branches/dfw-scope.R)
#             prepare_course_attempts() (branches/course-attempts.R)
#             dfw_spread_direction_phrase() (features/dfw-dashboard.R)
#             trend_legend_name() (lists/trend_words.R)
#             CEDAR_SEMANTIC_COLORS, fmt_term(), fmt_count(), get_term_type()
#             (trunk/utils.R)
#
# section_strip_data(with_instructor = TRUE) and section_instructor_table()
# name instructors beside their sections' rates: a caller renders either only
# behind the instructor gate.

# Where a section sits against the range chance gives one its size, as the
# chart's legend names it (get_dfw_section_spread()'s `position`).
SECTION_POSITION_LABELS <- c(above = "Higher than chance allows", within = "Within chance of the course's rate",
                             below = "Lower than chance allows")

# How much of a series' spread chance explains, pooled over its terms. The
# spread beyond chance and the spread chance alone gives add as squares, so
# the share of the spread as measured that is beyond chance is
# spread^2 / (spread^2 + chance^2). Most is beyond chance past two thirds (the
# gap beyond chance more than 1.41 times chance alone), most is chance under
# one third, and between the two it is about half: a gap of 6.2 points beside
# 5.9 from chance is about half, not most.
SECTION_SPREAD_VERDICTS <- c(
  beyond_chance = "Most of the difference is more than chance",
  about_half = "About half of the difference is more than chance",
  mostly_chance = "Most of the difference is chance",
  chance = "The difference is no more than chance gives classes this size")

#' How much of a spread chance explains
#'
#' @param spread_pts The spread beyond chance, in points (0 or more).
#' @param chance_pts What chance alone gives, in points.
#' @return names(SECTION_SPREAD_VERDICTS), NA where either is.
section_spread_verdict <- function(spread_pts, chance_pts) {
  share <- spread_pts^2 / (spread_pts^2 + chance_pts^2)
  dplyr::case_when(is.na(spread_pts) | is.na(chance_pts) ~ NA_character_,
                   spread_pts <= 0 ~ "chance",
                   share > 2 / 3 ~ "beyond_chance",
                   share < 1 / 3 ~ "mostly_chance",
                   TRUE ~ "about_half")
}

# What a unit is called, by the payload's unit.
.section_spread_unit_words <- function(payload) {
  if (identical(payload$meta$unit, "instructor")) {
    list(one = "instructor", many = "instructors", rate = "Instructor's DFW rate")
  } else {
    list(one = "section", many = "sections", rate = "Section DFW rate")
  }
}

# ── Calculation ──────────────────────────────────────────────────────────────

#' One course's sections against the course's own DFW rate, term by term
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param opt `course` (required: the course's id, or several), `campus`
#'   (teaching campus codes; NULL for every campus), `term_types` (default
#'   all of DFW_TERM_TYPES), `data_edges`, `passing_grades` (default
#'   GRADES_PASS; only from a page's visible grade-rule control), and
#'   get_dfw_section_spread()'s `unit` ("section" or "instructor"),
#'   `min_section_n`, `min_sections` and `min_trend_terms`.
#' @return A `course_section_spread` list: `terms` (the cone's `read_terms`,
#'   one row per campus, course and term read, a term at a rate of 0 or 100%
#'   included: `term_type`, `n_sections`, `n_small_sections`, `n_attempts`,
#'   `n_dfw`, `dfw_pct`, `lo_pct`, `hi_pct`, `n_above`, `n_below` (its
#'   sections outside what chance allows) and `spread_pts`, NA where there is
#'   no spread to read; `observed_pts` and `chance_pts`, the spread as
#'   measured and what chance alone gives; with `unit = "instructor"`,
#'   `n_unattributed`), `sections` (the cone's `sections`, with `term_type`;
#'   they carry `instructor_name`, which only a gated view may show),
#'   `summary`
#'   (the cone's `spread_courses`, one row per campus, course and term type
#'   with a spread: `terms_read`, `sections_per_term`, `lo_pct`, `hi_pct`,
#'   `spread_pts`, `observed_pts`, `chance_pts`, `direction`, `first_term`,
#'   `last_term`, `first_spread_pts`, `last_spread_pts`), `meta` (`course`,
#'   `campus`, `term_types` asked, `unit`, `graded_edge`, the three floors,
#'   `n_course_terms`: every campus-term of those types with an attempt, read
#'   or not; `n_unattributed`: attempts left out for no instructor, NA by
#'   section; `n_attempts_by_type`: the attempts of each type held).
build_course_section_spread <- function(attempts, opt = list()) {
  course <- opt$course
  if (!is.character(course) || length(course) == 0L || anyNA(course)) {
    stop("[course-section-spread.R] opt$course must name the course.", call. = FALSE)
  }
  types <- opt$term_types %||% DFW_TERM_TYPES
  if (length(types) == 0L || !all(types %in% DFW_TERM_TYPES)) {
    stop("[course-section-spread.R] opt$term_types must be among ", paste(DFW_TERM_TYPES, collapse = ", "), call. = FALSE)
  }
  # The course's attempts, scoped once; each term type is read from these.
  scoped <- prepare_course_attempts(attempts, list(course = course, course_campus = opt$campus,
                                                   data_edges = opt$data_edges))
  floors <- opt[intersect(names(opt), c("min_section_n", "min_sections", "min_trend_terms"))]
  unit <- opt$unit %||% "section"
  if (length(unit) != 1L || !unit %in% c("section", "instructor")) {
    stop("[course-section-spread.R] opt$unit must be \"section\" or \"instructor\".", call. = FALSE)
  }
  type_opt <- function(type) {
    c(list(term_type = type, course = course, campus = opt$campus, data_edges = opt$data_edges, sections = TRUE,
           passing_grades = opt$passing_grades, unit = unit),
      floors)
  }
  # A term type the course never ran in has nothing to read, and is not asked.
  by_type <- vapply(types, function(type) nrow(prepare_dfw_attempts(scoped, type_opt(type))), integer(1))
  held <- types[by_type > 0L]
  read <- stats::setNames(lapply(held, function(type) get_dfw_section_spread(scoped, type_opt(type))), held)

  key <- c("campus", "subject_course", "term")
  typed <- function(part) {
    dplyr::bind_rows(lapply(names(read), function(type) {
      rows <- read[[type]][[part]]
      if (nrow(rows) == 0L) return(NULL)
      dplyr::mutate(rows, term_type = type, .before = 1L)
    }))
  }
  sections <- typed("sections")
  terms <- typed("read_terms")
  if (nrow(terms) > 0L) {
    # How many of a term's sections sit outside chance: the one thing the
    # cone's term rows do not carry, counted from the positions it gave.
    outside <- dplyr::summarize(sections, n_above = sum(position == "above"), n_below = sum(position == "below"),
                                .by = dplyr::all_of(key))
    terms <- terms %>%
      dplyr::left_join(outside, by = key) %>%
      dplyr::select(term_type, dplyr::all_of(key), n_sections, n_small_sections, dplyr::any_of("n_unattributed"),
                    n_attempts, n_dfw, dfw_pct, lo_pct, hi_pct, n_above, n_below, spread_pts, observed_pts,
                    chance_pts) %>%
      dplyr::arrange(campus, subject_course, term)
    if (anyNA(terms$n_above)) {
      stop("[course-section-spread.R] a term read has no section: the cone's terms and sections disagree.",
           call. = FALSE)
    }
  }
  summary <- typed("spread_courses")
  if (nrow(summary) > 0L) {
    summary <- dplyr::select(summary, term_type, campus, subject_course, terms_read, sections_per_term, lo_pct, hi_pct,
                             spread_pts, observed_pts, chance_pts, direction, first_term, last_term, first_spread_pts,
                             last_spread_pts)
  }
  first_meta <- if (length(read) > 0L) read[[1L]]$meta else NULL
  defaults <- function(name, default) as.integer(first_meta[[name]] %||% opt[[name]] %||% default)
  structure(
    list(terms = terms, sections = sections, summary = summary,
         meta = list(course = course, campus = opt$campus, term_types = types, unit = unit,
                     graded_edge = attr(scoped, "graded_edge") %||% first_meta$graded_edge,
                     min_section_n = defaults("min_section_n", 10L), min_sections = defaults("min_sections", 3L),
                     min_trend_terms = defaults("min_trend_terms", 4L),
                     n_course_terms = sum(vapply(read, function(r) r$meta$n_course_terms, integer(1))),
                     n_unattributed = if (unit == "instructor") {
                       sum(vapply(read, function(r) as.integer(r$meta$n_unattributed), integer(1)))
                     } else NA_integer_,
                     n_attempts_by_type = by_type)),
    class = "course_section_spread")
}

# ── Plot prep ────────────────────────────────────────────────────────────────

.section_spread_check <- function(payload, term_type) {
  if (!inherits(payload, "course_section_spread")) {
    stop("[course-section-spread.R] payload must come from build_course_section_spread().", call. = FALSE)
  }
  if (length(term_type) != 1L || !term_type %in% c("all", DFW_TERM_TYPES)) {
    stop("[course-section-spread.R] term_type must be \"all\" or one of ", paste(DFW_TERM_TYPES, collapse = ", "),
         call. = FALSE)
  }
}

# The rows of one part for the term type shown: every type under "all".
.section_spread_of <- function(rows, term_type) {
  if (nrow(rows) == 0L || term_type == "all") return(rows)
  rows[rows$term_type == term_type, , drop = FALSE]
}

# A row as the chart and table name it: the term, with the campus and the
# course only where the rows shown differ in them.
.section_spread_row_label <- function(rows, within) {
  paste0(fmt_term(rows$term),
         if (dplyr::n_distinct(within$campus) > 1L) paste0(" · ", rows$campus) else "",
         if (dplyr::n_distinct(within$subject_course) > 1L) paste0(" · ", rows$subject_course) else "")
}

#' How far apart the sections sit on average, one finding per series
#'
#' @param payload build_course_section_spread() output.
#' @param term_type "all", or one of DFW_TERM_TYPES.
#' @return A data frame, one row per campus, course and term type with a
#'   spread: `label` ("Fall terms", with the campus or course where they
#'   differ), `spread_pts`, `chance_pts` (what chance alone gives, pooled
#'   the same way), `verdict` (section_spread_verdict()), `lo_pct`, `hi_pct`
#'   (its lowest and highest section, averaged over its terms),
#'   `terms_read`, `direction` (as dfw_spread_direction_phrase() words it),
#'   and the spread term by term, oldest first: `series` (points) and
#'   `series_terms`, a list each.
section_spread_findings <- function(payload, term_type = "all") {
  .section_spread_check(payload, term_type)
  s <- .section_spread_of(payload$summary, term_type)
  if (nrow(s) == 0L) {
    return(data.frame(label = character(), spread_pts = numeric(), chance_pts = numeric(), verdict = character(),
                      lo_pct = numeric(), hi_pct = numeric(), terms_read = integer(), direction = character(),
                      series = I(list()), series_terms = I(list()), stringsAsFactors = FALSE))
  }
  s <- s[order(match(s$term_type, DFW_TERM_TYPES), s$campus, s$subject_course), , drop = FALSE]
  type_name <- paste0(toupper(substr(s$term_type, 1, 1)), substring(s$term_type, 2), " terms")
  # A series' terms with a spread, oldest first.
  read <- payload$terms[!is.na(payload$terms$spread_pts), , drop = FALSE]
  read <- read[order(read$term), , drop = FALSE]
  of_series <- function(i, col) {
    read[[col]][read$term_type == s$term_type[i] & read$campus == s$campus[i] &
                  read$subject_course == s$subject_course[i]]
  }
  rows <- seq_len(nrow(s))
  data.frame(
    label = paste0(type_name,
                   if (dplyr::n_distinct(s$campus) > 1L) paste0(" \u00b7 ", s$campus) else "",
                   if (dplyr::n_distinct(s$subject_course) > 1L) paste0(" \u00b7 ", s$subject_course) else ""),
    spread_pts = s$spread_pts, chance_pts = s$chance_pts,
    verdict = section_spread_verdict(s$spread_pts, s$chance_pts), lo_pct = s$lo_pct, hi_pct = s$hi_pct,
    terms_read = as.integer(s$terms_read),
    direction = vapply(rows, function(i) dfw_spread_direction_phrase(s[i, ]), character(1)),
    series = I(lapply(rows, of_series, col = "spread_pts")),
    series_terms = I(lapply(rows, of_series, col = "term")),
    stringsAsFactors = FALSE)
}

#' The sections to draw, a row a term, newest first
#'
#' @param payload build_course_section_spread() output.
#' @param term_type "all", or one of DFW_TERM_TYPES.
#' @param with_instructor TRUE writes who taught each section in its hover
#'   text: only for a viewer the instructor gate has let in. A section's CRN
#'   is never written.
#' @return A list: `rows` (the row labels in the order drawn, newest term
#'   first), `course_terms` (one row each: `row`, `dfw_pct`, `hover`),
#'   `sections` (one row per section, or instructor: `row`, `dfw_pct`,
#'   `n_attempts`, `position` (a factor of SECTION_POSITION_LABELS) and
#'   `hover`) and `axis_title`.
section_strip_data <- function(payload, term_type = "all", with_instructor = FALSE) {
  .section_spread_check(payload, term_type)
  terms <- .section_spread_of(payload$terms, term_type)
  if (nrow(terms) == 0L) {
    return(list(rows = character(), course_terms = data.frame(), sections = data.frame(), axis_title = character()))
  }
  words <- .section_spread_unit_words(payload)
  by_instructor <- identical(payload$meta$unit, "instructor")
  key <- c("campus", "subject_course", "term")
  terms <- terms[order(-terms$term, terms$campus, terms$subject_course), , drop = FALSE]
  terms$row <- .section_spread_row_label(terms, terms)
  sections <- dplyr::inner_join(.section_spread_of(payload$sections, term_type), terms[c(key, "row")], by = key)
  # What a dot is: a section of its size, or an instructor's students, with
  # how many sections of theirs were pooled when more than one.
  unit_line <- if (by_instructor) {
    paste0("Their ", fmt_count(sections$n_attempts), " students",
           ifelse(sections$n_crns > 1L, paste0(" in ", sections$n_crns, " sections"), ""))
  } else {
    paste0("A section of ", fmt_count(sections$n_attempts))
  }
  list(
    rows = terms$row,
    course_terms = data.frame(
      row = terms$row, dfw_pct = terms$dfw_pct,
      hover = paste0(terms$row, "<br>The course: ", fmt_count(terms$n_dfw), " DFW of ", fmt_count(terms$n_attempts),
                     " (", sprintf("%.1f%%", terms$dfw_pct), ")", if (by_instructor) " across " else " in ",
                     terms$n_sections, " ", words$many),
      stringsAsFactors = FALSE),
    sections = data.frame(
      row = sections$row, dfw_pct = sections$dfw_pct, n_attempts = sections$n_attempts,
      position = factor(unname(SECTION_POSITION_LABELS[sections$position]), levels = unname(SECTION_POSITION_LABELS)),
      hover = paste0(sections$row, if (isTRUE(with_instructor)) paste0("<br>", .section_taught_by(sections)) else "",
                     "<br>", unit_line, ": ", fmt_count(sections$n_dfw), " DFW (",
                     sprintf("%.1f%%", sections$dfw_pct), ")<br>Chance allows ", sprintf("%.0f", sections$band_lo),
                     " to ", sprintf("%.0f%%", sections$band_hi), " for ",
                     if (by_instructor) "classes this size" else "a section this size"),
      stringsAsFactors = FALSE),
    axis_title = words$rate)
}

# Who taught a section, as a dot's hover text says it.
.section_taught_by <- function(sections) {
  ifelse(is.na(sections$instructor_name), "No instructor recorded", paste0("Taught by ", sections$instructor_name))
}

#' The term type a page opens on: the one with the most students
#'
#' @param payload build_course_section_spread() output.
#' @return One of DFW_TERM_TYPES: of the types with a term drawn, the one
#'   whose attempts are the most (the earlier type on a tie); NA when no term
#'   is drawn.
section_spread_default_type <- function(payload) {
  .section_spread_check(payload, "all")
  if (nrow(payload$terms) == 0L) return(NA_character_)
  drawn <- intersect(DFW_TERM_TYPES, unique(payload$terms$term_type))
  if (length(drawn) == 0L) return(NA_character_)
  sizes <- payload$meta$n_attempts_by_type[drawn]
  drawn[[which.max(sizes)]]
}

#' The gap term by term beside what chance alone gives, for one term type
#'
#' @param payload build_course_section_spread() output.
#' @param term_type One of DFW_TERM_TYPES: a line is read within a type.
#' @return A data frame, one row per campus, course and term drawn, oldest
#'   first: `series` (the campus or course where several are drawn, else
#'   ""), `term`, `when` (fmt_term()), `n_sections`, `n_attempts`,
#'   `spread_pts` (the gap beyond chance), `chance_pts` (what chance alone
#'   gives), both NA where the term's rate is 0 or 100%, `n_above`,
#'   `n_below`, and the series' `direction` (the cone's; NA where the series
#'   has no spread in any term).
section_spread_lines <- function(payload, term_type) {
  .section_spread_check(payload, term_type)
  if (term_type == "all") {
    stop("[course-section-spread.R] a gap's line is read within one term type.", call. = FALSE)
  }
  terms <- .section_spread_of(payload$terms, term_type)
  if (nrow(terms) == 0L) {
    return(data.frame(series = character(), term = integer(), when = character(), n_sections = integer(),
                      n_attempts = integer(), spread_pts = numeric(), chance_pts = numeric(), n_above = integer(),
                      n_below = integer(), direction = character(), stringsAsFactors = FALSE))
  }
  terms <- terms[order(terms$campus, terms$subject_course, terms$term), , drop = FALSE]
  series <- paste0(if (dplyr::n_distinct(terms$campus) > 1L) terms$campus else "",
                   if (dplyr::n_distinct(terms$campus) > 1L && dplyr::n_distinct(terms$subject_course) > 1L) " \u00b7 " else "",
                   if (dplyr::n_distinct(terms$subject_course) > 1L) terms$subject_course else "")
  summary <- .section_spread_of(payload$summary, term_type)
  direction <- if (nrow(summary) == 0L) rep(NA_character_, nrow(terms)) else
    summary$direction[match(paste(terms$campus, terms$subject_course), paste(summary$campus, summary$subject_course))]
  data.frame(series = series, term = terms$term, when = vapply(terms$term, fmt_term, character(1)),
             n_sections = terms$n_sections, n_attempts = terms$n_attempts, spread_pts = terms$spread_pts,
             chance_pts = terms$chance_pts, n_above = terms$n_above, n_below = terms$n_below,
             direction = direction, stringsAsFactors = FALSE)
}

#' Each section drawn, with who taught it
#'
#' Names instructors beside their sections' rates: a caller renders it only
#' behind the instructor gate.
#'
#' @param payload build_course_section_spread() output.
#' @param term_type "all", or one of DFW_TERM_TYPES.
#' @return A data frame, one row per section (or instructor) drawn, newest
#'   term first and a term's highest rate first: `term` (as the chart names
#'   the row), `instructor` (NA where none is recorded), `n_crns` (with
#'   `unit = "instructor"` only: their sections pooled), `n_attempts`, `n_dfw`,
#'   `dfw_pct`, `course_dfw_pct`, `band_lo`, `band_hi` (0-100: what chance
#'   gives a section its size) and `position` (as SECTION_POSITION_LABELS
#'   words it).
section_instructor_table <- function(payload, term_type = "all") {
  .section_spread_check(payload, term_type)
  sections <- .section_spread_of(payload$sections, term_type)
  if (nrow(sections) == 0L) return(data.frame())
  by_instructor <- identical(payload$meta$unit, "instructor")
  unit_key <- if (by_instructor) sections$instructor_id else sections$crn
  sections <- sections[order(-sections$term, sections$campus, sections$subject_course, -sections$dfw_pct,
                             unit_key), , drop = FALSE]
  out <- data.frame(term = .section_spread_row_label(sections, sections), instructor = sections$instructor_name,
                    n_attempts = sections$n_attempts, n_dfw = sections$n_dfw, dfw_pct = sections$dfw_pct,
                    course_dfw_pct = sections$course_dfw_pct, band_lo = sections$band_lo, band_hi = sections$band_hi,
                    position = unname(SECTION_POSITION_LABELS[sections$position]), stringsAsFactors = FALSE)
  if (by_instructor) out <- tibble::add_column(out, n_crns = sections$n_crns, .after = "instructor")
  out
}

#' Each term read, as the table behind the chart lists it
#'
#' @param payload build_course_section_spread() output.
#' @param term_type "all", or one of DFW_TERM_TYPES.
#' @return A data frame, newest term first: `term` (as the chart names the
#'   row), `n_sections`, `n_small_sections` (left out for their size),
#'   `n_unattributed` (with `unit = "instructor"` only: attempts with no
#'   instructor recorded), `n_attempts`, `dfw_pct`, `lo_pct`, `hi_pct`
#'   (0-100), `n_above`, `n_below`, `chance_pts` and `spread_pts` (NA where
#'   the term has no spread to read).
section_term_table <- function(payload, term_type = "all") {
  .section_spread_check(payload, term_type)
  terms <- .section_spread_of(payload$terms, term_type)
  if (nrow(terms) == 0L) return(data.frame())
  terms <- terms[order(-terms$term, terms$campus, terms$subject_course), , drop = FALSE]
  out <- data.frame(term = .section_spread_row_label(terms, terms), n_sections = terms$n_sections,
                    n_small_sections = terms$n_small_sections, n_attempts = terms$n_attempts,
                    dfw_pct = terms$dfw_pct, lo_pct = terms$lo_pct, hi_pct = terms$hi_pct, n_above = terms$n_above,
                    n_below = terms$n_below, chance_pts = terms$chance_pts, spread_pts = terms$spread_pts,
                    stringsAsFactors = FALSE)
  if ("n_unattributed" %in% names(terms)) {
    out <- tibble::add_column(out, n_unattributed = terms$n_unattributed, .after = "n_small_sections")
  }
  out
}

# ── Plotting ─────────────────────────────────────────────────────────────────

#' Each term's sections against the course's rate that term
#'
#' A row a term, newest at the top. A dot is a section, larger for more
#' students, coloured by whether its rate is outside what chance gives a
#' section its size; the upright mark is the course's rate that term. Dots
#' are see-through, so sections at one rate show as a darker dot.
#'
#' @param strip section_strip_data() output.
plot_section_strip <- function(strip) {
  missing <- setdiff(c("rows", "course_terms", "sections"), names(strip))
  if (length(missing)) {
    stop("[course-section-spread.R] plot_section_strip(): strip lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  colors <- stats::setNames(unname(CEDAR_SEMANTIC_COLORS[c("negative", "reference", "positive")]),
                            unname(SECTION_POSITION_LABELS))
  sec <- strip$sections
  mark <- unname(CEDAR_SEMANTIC_COLORS[["neutral"]])
  p <- plotly::plot_ly()
  p <- plotly::add_trace(
    p, x = strip$course_terms$dfw_pct, y = strip$course_terms$row, type = "scatter", mode = "markers",
    name = "The course's rate that term",
    marker = list(symbol = "line-ns-open", size = 20, color = mark, line = list(width = 2.5, color = mark)),
    hovertext = strip$course_terms$hover, hoverinfo = "text")
  for (pos in intersect(levels(sec$position), as.character(sec$position))) {
    rows <- sec[sec$position == pos, , drop = FALSE]
    p <- plotly::add_trace(
      p, x = rows$dfw_pct, y = rows$row, type = "scatter", mode = "markers", name = pos,
      # No outline: plotly gives a marker sized point by point one, in its
      # own default colours.
      marker = list(color = colors[[pos]], size = pmin(6 + 1.6 * sqrt(rows$n_attempts), 30), opacity = 0.75,
                    line = list(width = 0)),
      hovertext = rows$hover, hoverinfo = "text")
  }
  plotly::layout(p,
                 xaxis = list(title = strip$axis_title %||% "Section DFW rate", ticksuffix = "%", range = c(-3, 103),
                              zeroline = FALSE),
                 yaxis = list(title = "", categoryorder = "array", categoryarray = rev(strip$rows), automargin = TRUE),
                 # Above the plot: under it, a chart of few rows put the
                 # legend over the axis title.
                 legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"), margin = list(t = 40))
}

#' The gap beyond chance term by term, beside what chance alone gives
#'
#' A solid line a series, the gap beyond chance, named with its direction;
#' a dashed one beside it, what chance alone gives classes of that term's
#' sizes. Where the solid line is above the dashed, most of that term's
#' difference is more than chance.
#'
#' @param lines section_spread_lines() output.
#' @param unit "section" or "instructor": how the lines name what they
#'   compare.
plot_section_spread_lines <- function(lines, unit = "section") {
  missing <- setdiff(c("series", "term", "when", "spread_pts", "chance_pts", "n_sections", "n_attempts",
                       "direction"), names(lines))
  if (length(missing)) {
    stop("[course-section-spread.R] plot_section_spread_lines(): lines lack ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  if (nrow(lines) == 0L) stop("[course-section-spread.R] no term to draw.", call. = FALSE)
  many <- if (identical(unit, "instructor")) "instructors" else "sections"
  pts <- function(x) ifelse(is.na(x), "\u2014", sprintf("%.1f points", x))
  # One series in the neutral blue the card's bar uses (green would read as
  # good); several in the palette, a colour each.
  n_series <- dplyr::n_distinct(lines$series)
  gap_colors <- if (n_series == 1L) CEDAR_SEMANTIC_COLORS[["neutral"]] else CEDAR_PALETTE[seq_len(n_series)]
  fig <- plotly::plot_ly()
  for (i in seq_along(unique(lines$series))) {
    name <- unique(lines$series)[[i]]
    d <- lines[lines$series == name, , drop = FALSE]
    suffix <- if (nzchar(name)) paste0(" (", name, ")") else ""
    hover <- paste0(d$when, if (nzchar(name)) paste0(" \u00b7 ", name) else "", "<br>Beyond chance: ",
                    pts(d$spread_pts), "<br>Chance alone: ", pts(d$chance_pts), "<br>", d$n_sections, " ", many, ", ",
                    fmt_count(d$n_attempts), " students")
    fig <- plotly::add_trace(
      fig, x = d$when, y = d$spread_pts, type = "scatter", mode = "lines+markers",
      name = trend_legend_name(paste0("Gap beyond chance", suffix), d$direction[[1]]),
      line = list(color = gap_colors[[i]], width = 3), marker = list(color = gap_colors[[i]], size = 8),
      hovertext = hover, hoverinfo = "text")
    fig <- plotly::add_trace(
      fig, x = d$when, y = d$chance_pts, type = "scatter", mode = "lines",
      name = paste0("What chance alone gives classes this size", suffix),
      # One series: chance alone in the reference grey. Several: in its own
      # series' colour, so each pair reads together.
      line = list(color = if (nzchar(name)) gap_colors[[i]] else CEDAR_SEMANTIC_COLORS[["reference"]], width = 2,
                  dash = "dash"),
      hovertext = hover, hoverinfo = "text")
  }
  terms <- vapply(sort(unique(lines$term)), fmt_term, character(1))
  plotly::layout(fig,
                 xaxis = list(title = "", type = "category", categoryorder = "array", categoryarray = terms),
                 yaxis = list(title = "Points from the course's DFW rate", rangemode = "tozero"),
                 legend = list(orientation = "h", x = 0, y = -0.15, traceorder = "normal"), margin = list(t = 20))
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The payload for one term type as text: computational evidence, not the page
#'
#' Names no one: it reads the terms and the findings, never the sections.
#'
#' @param payload build_course_section_spread() output.
#' @param term_type One of DFW_TERM_TYPES.
#' @return Character lines.
format_course_section_spread <- function(payload, term_type) {
  .section_spread_check(payload, term_type)
  m <- payload$meta
  words <- .section_spread_unit_words(payload)
  pts <- function(x) ifelse(is.na(x), "--", sprintf("%.1f", x))
  f <- section_spread_findings(payload, term_type)
  lines <- if (term_type == "all") data.frame() else section_spread_lines(payload, term_type)
  c(paste0(paste(m$course, collapse = ", "), ", ", term_type, " terms, by ", words$one,
           " (", m$min_sections, " or more of ", m$min_section_n, " or more graded students a term)"),
    if (identical(m$unit, "instructor")) paste0("Attempts with no instructor recorded, left out: ",
                                                fmt_count(m$n_unattributed)),
    if (nrow(f) == 0L) "No term has a spread to read." else
      paste0(f$label, ": beyond chance ", pts(f$spread_pts), " points, chance alone ", pts(f$chance_pts),
             " (", SECTION_SPREAD_VERDICTS[f$verdict], "); ", f$terms_read, " terms, ", f$direction),
    if (nrow(lines) > 0L) paste0("  ", lines$when, if (any(nzchar(lines$series))) paste0(" ", lines$series) else "",
                                 ": ", lines$n_sections, " ", words$many, ", ", fmt_count(lines$n_attempts),
                                 " students, beyond chance ", pts(lines$spread_pts), ", chance alone ",
                                 pts(lines$chance_pts), ", outside chance ", lines$n_above, " above and ",
                                 lines$n_below, " below"))
}
