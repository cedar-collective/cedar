# In the same course, do students do differently in one format than another?
#
# Course Formats sets each format's DFW rate beside the others', and the
# formats hold different courses and different students. This reads the same
# course, taught in the same term in two formats: each format of one part
# (how long the section runs, or how it is delivered) against that part's
# usual format (the full term; in person).
#
# The same course is the same campus's, with one pairing: read by delivery,
# the institution's online campus is paired with its main campus
# (campuses.csv's kinds), since a course taught online there is taught by a
# campus of its own (.course_format_campuses()).
#
#   ladder     comparison_closeness() step by step: the formats as they are,
#              then the same course and term, then students who stood in the
#              same place when the term began, then the same GPA coming in,
#              then the other part of the format held the same too (the same
#              length when reading delivery). Each step keeps the attempts
#              that have like attempts in the usual format, and says how many
#              it keeps.
#   by_term    the same-course gap term by term, with its standard error,
#              and the line through it (compute_rate_trend() on a value
#              series).
#   by_band    the same-course gap among one group of students at a time:
#              each standing when the term began, and each band of GPA
#              coming in, with how far chance alone could move it.
#   by_course  each course taught both ways in a term: its attempts and DFW
#              grades in each format over those terms, the gap, and whether
#              chance alone could give a gap that size.
#
# A gap that remains after matching is still not a cause: students choose a
# format, and much of what moves them is not measured.
#
# Exported functions:
#   get_course_format_comparison(attempts, sections, student_terms, formats, opt)
#
# Depends on: prepare_dfw_attempts() (branches/dfw-scope.R),
# attach_section_format() (branches/section-formats.R), student_term_group()
# (branches/student-terms.R), attach_term_start_position(),
# comparison_closeness(), standardized_gap_by() (branches/comparison.R),
# compute_rate_trend() (trunk/utils.R).

#' Each part's usual format: the one every other format is read against.
COURSE_FORMAT_REFERENCE <- c(length = "full", delivery = "in_person")

# The matching ladder, in order. course_key is a course on a campus (or the
# paired campuses) in a term; standing is where the student stood when the
# term began (student_term_group()'s classification split, a first term here
# its own group); gpa_band is the GPA coming in, with a cell for none yet;
# other_format is the section's format on the other part (its length, when
# delivery is read). Holding the other part is last: it keeps the fewest.
COURSE_FORMAT_COMPARISON_STEPS <- list(
  as_is    = character(0),
  course   = "course_key",
  standing = c("course_key", "standing"),
  gpa      = c("course_key", "standing", "gpa_band"),
  other    = c("course_key", "standing", "gpa_band", "other_format"))

# The groups of students the same-course gap is read within, one kind at a
# time, each with the column that holds it (attach_term_start_position()).
COURSE_FORMAT_BANDS <- c(standing = "standing", gpa = "gpa_band")

# The part held the same at the ladder's last step, for each part read.
COURSE_FORMAT_OTHER_AXIS <- c(length = "delivery", delivery = "length")

# What the ladder reports at every step, each group's value and how far apart.
COURSE_FORMAT_COMPARISON_MEASURES <- c(gpa_entering = "mean", first_term = "share")


#' The same course in two formats, read like with like
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param sections `cedar_sections`, for each section's delivery method.
#' @param student_terms `cedar_student_terms`: where each student stood when
#'   the term began, and their GPA coming in.
#' @param formats `CEDAR_SECTION_FORMATS`.
#' @param opt prepare_dfw_attempts()' options (`term_type` required, `level`,
#'   `campus`, `from_term`, `to_term`, `data_edges`), plus `axis` (required,
#'   "length" or "delivery"); `min_band_n`, the fewest attempts in the usual
#'   format a cell needs to supply a rate (default 10); `min_term_n`, the
#'   fewest attempts a term's same-course gap needs to be drawn, and a group
#'   of students' to show its rates (default 30);
#'   `min_course_n`, the fewest attempts in each format a course needs for
#'   its rates (default 20); `program_only` (program_only_choice(): "keep",
#'   the default, or "leave_out").
#' @return A `course_format_comparison` list: `axis`; `reference` (the usual format's label); `focal`
#'   (the other formats with attempts in scope, in display order);
#'   `campus_pair` (the paired campuses as rows name them, "ABQ + EA", or NA
#'   when no campus is paired); `ladder`
#'   (one row per format and step: `format`, comparison_closeness()' ladder
#'   columns, and `closest`, TRUE on the last step that keeps at least
#'   CEDAR_CLOSENESS_MIN_COVERED of the format's attempts), `balance` (one row per format, step and measure:
#'   comparison_closeness()' balance columns); `by_term` (one row per format
#'   and term with any attempt in a course taught both ways: `format`, `term`,
#'   `n_covered`, `n_reference`, `actual_pct`, `expected_pct`, `gap`, `se`,
#'   `in_trend`); `trend` (one row per format: compute_rate_trend()' columns
#'   over the terms in the line); `by_band` (one row per format, kind of
#'   group and group with an attempt in a course taught both ways: `format`,
#'   `kind` (a name of COURSE_FORMAT_BANDS), `band`, in the order a page
#'   lists them, `n_covered`, `n_reference`, `actual_pct`, `expected_pct`,
#'   `gap` and `chance` (two standard errors of the gap); the rates NA under
#'   `min_term_n` attempts); `by_course` (one row per format and course
#'   on a campus: `format`, `subject_course`, `campuses` (the campus, or the
#'   paired campuses), `terms`, `n_focal`,
#'   `dfw_focal`, `focal_pct`, `n_reference`, `dfw_reference`,
#'   `reference_pct`, `gap`, `chance` (how far chance alone could move the
#'   gap, rate_gap_chance()) and `beyond` (the gap is larger); the rates NA
#'   under `min_course_n`); `n_not_classified` (attempts in scope whose format is
#'   not known); `meta` (with "leave_out", `program_only_left_out`:
#'   leave_out_program_sections()' counts).
get_course_format_comparison <- function(attempts, sections, student_terms, formats, opt = list()) {
  axis <- opt$axis
  if (is.null(axis) || length(axis) != 1L || !axis %in% names(COURSE_FORMAT_REFERENCE)) {
    stop("[course-format-comparison.R] opt$axis must be one of ", paste(names(COURSE_FORMAT_REFERENCE), collapse = ", "),
         ": the formats are compared one part at a time.", call. = FALSE)
  }
  if (is.null(student_terms)) {
    stop("[course-format-comparison.R] get_course_format_comparison() reads cedar_student_terms: where each student ",
         "stood and their GPA coming in.", call. = FALSE)
  }
  min_band_n <- as.integer(opt$min_band_n %||% 10L)
  min_term_n <- as.integer(opt$min_term_n %||% 30L)
  min_course_n <- as.integer(opt$min_course_n %||% 20L)
  program_only <- program_only_choice(opt$program_only)

  rows <- prepare_dfw_attempts(attempts, opt)
  if (nrow(rows) == 0L) {
    stop("[course-format-comparison.R] no ", opt$level %||% "lower", "-division ", opt$term_type,
         " attempt is in scope.", call. = FALSE)
  }
  graded_edge <- attr(rows, "graded_edge")
  col <- SECTION_FORMAT_COLS[[axis]]
  labels <- CEDAR_SECTION_FORMAT_LABELS[[axis]]
  reference <- unname(labels[[COURSE_FORMAT_REFERENCE[[axis]]]])
  rows <- attach_section_format(rows, sections, formats)
  left_out <- NULL
  if (program_only == "leave_out") {
    rows <- leave_out_program_sections(rows)
    left_out <- attr(rows, "program_only_left_out")
  }
  rows$format <- as.character(rows[[col]])
  rows$other_format <- as.character(rows[[SECTION_FORMAT_COLS[[COURSE_FORMAT_OTHER_AXIS[[axis]]]]]])
  n_not_classified <- sum(rows$format == CEDAR_SECTION_FORMAT_NOT_CLASSIFIED)
  rows <- rows[rows$format != CEDAR_SECTION_FORMAT_NOT_CLASSIFIED, , drop = FALSE]
  focal <- intersect(setdiff(unname(labels), reference), unique(rows$format))

  rows <- attach_term_start_position(rows, student_terms)
  # A DFW attempt as summarize_attempt_outcomes() counts one: failed or a
  # late withdrawal.
  rows$event <- rows$is_failed_legacy | rows$is_late_withdrawal
  rows$group <- rows$format
  pairing <- .course_format_campuses(rows$campus, axis)
  rows$campuses <- pairing$campuses
  rows$course_key <- paste(rows$subject_course, rows$campuses, rows$term, sep = " · ")

  ladders <- lapply(focal, function(f) {
    comparison_closeness(rows, COURSE_FORMAT_COMPARISON_STEPS, COURSE_FORMAT_COMPARISON_MEASURES, min_band_n,
                         focal = f, reference = reference)
  })
  names(ladders) <- focal
  ladder <- dplyr::bind_rows(lapply(focal, function(f) {
    l <- ladders[[f]]
    tibble::tibble(format = f, l$ladder, closest = !is.na(l$closest) & l$ladder$step == l$closest)
  }))
  balance <- dplyr::bind_rows(lapply(focal, function(f) tibble::tibble(format = f, ladders[[f]]$balance)))

  # Each course's attempts in each format and term, counted once.
  # CAMPUS_ROLLUP: by delivery, a course's main- and online-campus sections are
  # one course taught two ways (.course_format_campuses()); every other
  # campus is its own.
  counts <- summarize_attempt_outcomes(rows, c("subject_course", "campuses", "term", "course_key", "format"))
  # Each starts from its empty table, so a scope with no other format has
  # every column.
  by_term <- dplyr::bind_rows(.course_format_no_terms(),
                              lapply(focal, function(f) .course_format_gap_by_term(counts, f, reference, min_band_n)))
  by_term$in_trend <- by_term$n_covered >= min_term_n & by_term$se > 0
  in_line <- by_term[by_term$in_trend %in% TRUE, , drop = FALSE]
  trend <- if (nrow(in_line) > 0L) {
    compute_rate_trend(dplyr::transmute(in_line, format, term, value = gap, se), group_cols = "format")
  } else NULL

  by_band <- dplyr::bind_rows(.course_format_no_bands(), lapply(focal, function(f) {
    dplyr::bind_rows(lapply(names(COURSE_FORMAT_BANDS), function(kind) {
      .course_format_gap_by_band(rows, kind, f, reference, min_band_n, min_term_n)
    }))
  }))

  by_course <- dplyr::bind_rows(.course_format_no_courses(),
                                lapply(focal, function(f) .course_format_by_course(rows, counts, f, reference,
                                                                                   min_course_n)))

  cedar_debug("[course-format-comparison.R] ", axis, ": ", nrow(rows), " attempts with a format, ",
              n_not_classified, " not classified; ", length(focal), " format(s) against ", reference)
  structure(list(axis = axis, reference = reference, focal = focal, campus_pair = pairing$pair, ladder = ladder,
       balance = balance,
       by_term = by_term, trend = trend, by_band = by_band, by_course = by_course,
       n_not_classified = n_not_classified,
       meta = list(term_type = opt$term_type, level = opt$level %||% "lower", campus = opt$campus,
                   graded_edge = graded_edge, min_band_n = min_band_n, min_term_n = min_term_n,
                   min_course_n = min_course_n, min_covered = CEDAR_CLOSENESS_MIN_COVERED,
                   program_only = program_only, program_only_left_out = left_out)),
       class = "course_format_comparison")
}

# The campus a course is compared on. By length, the campus that taught the
# section. By delivery, the institution's online campus and its main campus
# are one (campuses.csv: kind online, kind main): where online sections are a
# campus of their own, a course taught online and in person in a term is on
# two campuses, and keeping them apart would leave nothing to compare. Every
# other campus is its own. Returns `campuses` (a row's campus, or the pair as
# "ABQ + EA") and `pair` (that label, NA when nothing is paired).
.course_format_campuses <- function(campus, axis) {
  paired <- c(CEDAR_CAMPUS_MAIN, CEDAR_CAMPUS_ONLINE)
  if (axis != "delivery" || length(CEDAR_CAMPUS_MAIN) == 0L || length(CEDAR_CAMPUS_ONLINE) == 0L) {
    return(list(campuses = campus, pair = NA_character_))
  }
  # CAMPUS_ROLLUP: the main and online campuses deliver the same course two
  # ways; the pair is named on every row and the page says so.
  pair <- paste(paired, collapse = " + ")
  list(campuses = ifelse(campus %in% paired, pair, campus), pair = pair)
}

# The two tables with no rows, every column typed.
.course_format_no_terms <- function() {
  tibble::tibble(format = character(), term = integer(), n_covered = integer(), n_reference = integer(),
                 actual_pct = numeric(), expected_pct = numeric(), gap = numeric(), se = numeric())
}
.course_format_no_bands <- function() {
  tibble::tibble(format = character(), kind = character(), band = character(), n_covered = integer(),
                 n_reference = integer(), actual_pct = numeric(), expected_pct = numeric(), gap = numeric(),
                 chance = numeric())
}
.course_format_no_courses <- function() {
  tibble::tibble(format = character(), subject_course = character(), campuses = character(), terms = integer(),
                 n_focal = integer(), dfw_focal = integer(), focal_pct = numeric(), n_reference = integer(),
                 dfw_reference = integer(), reference_pct = numeric(), gap = numeric(), chance = numeric(),
                 beyond = logical())
}

# The same-course gap term by term: in each term, the format's attempts in
# courses also taught the usual way that term, on the same campuses, against
# the usual format's rate in each course, weighted to the format's own mix of
# courses (standardized_gap_by()).
.course_format_gap_by_term <- function(counts, focal, reference, min_band_n) {
  gaps <- standardized_gap_by(.course_format_cells(counts, focal, reference, "term"), "term", min_band_n)
  if (nrow(gaps) == 0L) return(.course_format_no_terms())
  gaps %>%
    dplyr::mutate(format = focal, term = as.integer(term), .before = 1L) %>%
    dplyr::select(format, term, n_covered, n_reference, actual_pct, expected_pct, gap, se) %>%
    dplyr::arrange(term)
}

# The cells a same-course gap is read over: `counts` (a row for each course
# key, format and `by`) as one row per course key and `by`, the format's
# attempts and DFW grades (n_f, k_f) beside the usual format's (n_r, k_r).
# A course key is a course on a campus, or the paired campuses, in a term.
.course_format_cells <- function(counts, focal, reference, by) {
  keys <- unique(c(by, "course_key"))
  side <- function(g, n, k) {
    counts[counts$format == g, c(keys, "n_attempts", "n_dfw"), drop = FALSE] %>%
      dplyr::rename({{ n }} := n_attempts, {{ k }} := n_dfw)
  }
  dplyr::inner_join(side(focal, n_f, k_f), side(reference, n_r, k_r), by = keys)
}

# The groups of one kind, in the order a page lists them: standing as
# classification_groups() orders it (a first term here first, a start not
# known last); GPA coming in from the lowest band, then no GPA yet, then a
# record that cannot be rebuilt.
.course_format_band_order <- function(kind, values) {
  switch(kind,
    standing = classification_groups(values)$levels,
    gpa = c(CEDAR_ENTERING_GPA_BANDS, CEDAR_NO_GPA_ENTERING, CEDAR_GPA_NOT_ON_RECORD),
    stop("[course-format-comparison.R] not a kind of group: ", kind, call. = FALSE))
}

# The same-course gap among one group of students at a time: as the gap term
# by term is read, with the group in the term's place. In each group, the
# format's attempts in courses also taught the usual way that term, against
# the usual format's rate among the same group in each course
# (standardized_gap_by()). A group under `min_n` attempts keeps its counts
# and shows no rate.
.course_format_gap_by_band <- function(rows, kind, focal, reference, min_band_n, min_n) {
  rows$band <- as.character(rows[[COURSE_FORMAT_BANDS[[kind]]]])
  counts <- summarize_attempt_outcomes(rows[rows$format %in% c(focal, reference), , drop = FALSE],
                                       c("course_key", "band", "format"))
  gaps <- standardized_gap_by(.course_format_cells(counts, focal, reference, "band"), "band", min_band_n)
  if (nrow(gaps) == 0L) return(.course_format_no_bands())
  gaps <- gaps[order(match(gaps$band, .course_format_band_order(kind, gaps$band))), , drop = FALSE]
  enough <- gaps$n_covered >= min_n
  held <- function(x) dplyr::if_else(enough, x, NA_real_)
  tibble::tibble(format = focal, kind = kind, band = gaps$band, n_covered = gaps$n_covered,
                 n_reference = gaps$n_reference, actual_pct = held(gaps$actual_pct),
                 expected_pct = held(gaps$expected_pct), gap = held(gaps$gap), chance = held(2 * gaps$se))
}

# Each course taught both ways: over the terms it was taught in both
# formats, the attempts and DFW grades in each, the gap between the two
# rates, and whether it passes the two-proportion bound. Not matched on the
# students: a course's two groups are read as they are.
.course_format_by_course <- function(rows, counts, focal, reference, min_course_n) {
  ran <- function(g) unique(counts$course_key[counts$format == g])
  shared <- intersect(ran(focal), ran(reference))
  if (length(shared) == 0L) return(.course_format_no_courses())
  in_both <- rows[rows$course_key %in% shared & rows$format %in% c(focal, reference), , drop = FALSE]
  side <- function(g) {
    # CAMPUS_ROLLUP: campuses is the campus, or the main and online pair
    # (.course_format_campuses()).
    summarize_attempt_outcomes(in_both[in_both$format == g, , drop = FALSE], c("subject_course", "campuses")) %>%
      dplyr::select(subject_course, campuses, n = n_attempts, k = n_dfw, pct = dfw_pct)
  }
  terms <- counts[counts$course_key %in% shared & counts$format == focal, , drop = FALSE] %>%
    dplyr::summarize(terms = dplyr::n_distinct(term), .by = c(subject_course, campuses))
  terms %>%
    dplyr::inner_join(dplyr::rename_with(side(focal), ~ paste0(.x, "_f"), c(n, k, pct)),
                      by = c("subject_course", "campuses")) %>%
    dplyr::inner_join(dplyr::rename_with(side(reference), ~ paste0(.x, "_r"), c(n, k, pct)),
                      by = c("subject_course", "campuses")) %>%
    dplyr::mutate(
      format = focal,
      enough = n_f >= min_course_n & n_r >= min_course_n,
      focal_pct = dplyr::if_else(enough, pct_f, NA_real_),
      reference_pct = dplyr::if_else(enough, pct_r, NA_real_),
      gap = focal_pct - reference_pct,
      # Chance alone as every page gives it: two standard errors of the two
      # rates' difference (statistics.md#two-rates).
      .chance = rate_gap_chance(k_f, n_f, k_r, n_r),
      chance = dplyr::if_else(enough, .chance$chance, NA_real_),
      beyond = dplyr::if_else(enough, .chance$beyond, NA)) %>%
    dplyr::arrange(dplyr::desc(n_f), subject_course, campuses) %>%
    dplyr::select(format, subject_course, campuses, terms, n_focal = n_f, dfw_focal = k_f, focal_pct,
                  n_reference = n_r, dfw_reference = k_r, reference_pct, gap, chance, beyond)
}
