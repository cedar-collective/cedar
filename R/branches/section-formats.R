# What kind of offering each row's section is
#
# A section's format has two parts: how long it runs (its part of term) and
# how it is delivered (its delivery method). The class list and the measure
# tables carry a section's part of term; the delivery method is on the
# schedule (cedar_sections), one row a term and CRN. This file is the one
# place a row gets its format: the codes are read through the institution's
# section_formats.csv (R/lists/section_formats.R), never written here.
#
# A code the file has no row for, and a row whose section the schedule does
# not hold, is "Not classified": counted and named as such
# (section_format_gaps()), never folded into another format.
#
# A row is `program_only` when the file marks its part of term or its delivery
# as a section kept for one program's own students (an accelerated online
# program's sections). Only the file says so: a code it does not hold, or a
# section the schedule does not hold, is not program-only, and stays visible
# as "Not classified".
#
# Exported functions:
#   attach_section_format(rows, sections, formats)
#   section_format_name(axis, codes, formats)   a code's format, for a reader with no CRN
#   section_format_gaps(rows)
#   program_only_choice(value), leave_out_program_sections(rows)

SECTION_FORMAT_COLS <- c(length = "length_format", delivery = "delivery_format")

# A code as the file writes it: trimmed, and blank when nothing is recorded.
.section_format_code <- function(x) {
  x <- trimws(as.character(x))
  x[is.na(x)] <- ""
  x
}

#' Each row's format: how long its section ran and how it was delivered
#'
#' @param rows Rows of a section's students or attempts: `term`, `crn`,
#'   `part_term` (`cedar_attempts`, the class list).
#' @param sections `cedar_sections`: `term`, `crn`, `delivery_method`. A
#'   section is one delivery method; a term and CRN with two stops the call.
#' @param formats `CEDAR_SECTION_FORMATS` (validate_section_formats()).
#' @return `rows` with `length_code` and `delivery_code` (the codes as
#'   recorded; `delivery_code` NA where the schedule holds no row for the
#'   section), `length_format` and `delivery_format` (factors, the platform's
#'   formats in display order and then "Not classified") and `program_only`
#'   (TRUE where the file marks either code as a program's own section).
attach_section_format <- function(rows, sections, formats) {
  missing <- setdiff(c("term", "crn", "part_term"), names(rows))
  if (length(missing)) stop("[section-formats.R] attach_section_format(): rows lack ", paste(missing, collapse = ", "), call. = FALSE)
  missing <- setdiff(c("term", "crn", "delivery_method"), names(sections))
  if (length(missing)) stop("[section-formats.R] attach_section_format(): sections lack ", paste(missing, collapse = ", "), call. = FALSE)
  missing <- setdiff(c("axis", "code", "format", "program_only"), names(formats))
  if (length(missing)) stop("[section-formats.R] attach_section_format(): formats lack ", paste(missing, collapse = ", "), call. = FALSE)
  if (!is.logical(formats$program_only)) {
    stop("[section-formats.R] attach_section_format(): pass formats as validate_section_formats() returns them.", call. = FALSE)
  }

  key <- tibble::tibble(term = as.integer(sections$term), crn = as.character(sections$crn),
                        delivery_code = .section_format_code(sections$delivery_method)) %>%
    dplyr::distinct()
  twice <- key[duplicated(key[c("term", "crn")]), , drop = FALSE]
  if (nrow(twice) > 0L) {
    stop("[section-formats.R] attach_section_format(): ", nrow(twice), " section(s) carry two delivery methods (first: term ",
         twice$term[[1]], ", CRN ", twice$crn[[1]], "). A section is delivered one way.", call. = FALSE)
  }
  at <- match(paste(as.integer(rows$term), as.character(rows$crn)), paste(key$term, key$crn))
  rows$length_code <- .section_format_code(rows$part_term)
  rows$delivery_code <- key$delivery_code[at]

  rows$length_format <- section_format_name("length", rows$length_code, formats)
  rows$delivery_format <- section_format_name("delivery", rows$delivery_code, formats)
  marked <- function(axis, codes) {
    of_axis <- formats[formats$axis == axis & formats$program_only, , drop = FALSE]
    !is.na(codes) & codes %in% of_axis$code
  }
  rows$program_only <- marked("length", rows$length_code) | marked("delivery", rows$delivery_code)
  rows
}

#' A code's format, as a page names it
#'
#' What attach_section_format() gives each row, for a reader that holds a
#' code and no section: a course-term's part of term (`cedar_course_terms`).
#'
#' @param axis "length" or "delivery".
#' @param codes The codes as recorded, trimmed here. NA is a code the file
#'   cannot have a row for ("Not classified"): a reader whose NA means blank
#'   passes "" (attach_section_format() does, for a part of term).
#' @param formats `CEDAR_SECTION_FORMATS` (validate_section_formats()).
#' @return A factor: the platform's formats in display order, then "Not
#'   classified" for a code the file has no row for.
section_format_name <- function(axis, codes, formats) {
  if (length(axis) != 1L || !axis %in% CEDAR_SECTION_FORMAT_AXES) {
    stop("[section-formats.R] section_format_name(): axis is one of ", paste(CEDAR_SECTION_FORMAT_AXES, collapse = ", "),
         call. = FALSE)
  }
  missing <- setdiff(c("axis", "code", "format"), names(formats))
  if (length(missing)) stop("[section-formats.R] section_format_name(): formats lack ", paste(missing, collapse = ", "), call. = FALSE)
  of_axis <- formats[formats$axis == axis, , drop = FALSE]
  labels <- CEDAR_SECTION_FORMAT_LABELS[[axis]]
  label <- unname(labels[of_axis$format[match(trimws(as.character(codes)), of_axis$code)]])
  label[is.na(label)] <- CEDAR_SECTION_FORMAT_NOT_CLASSIFIED
  factor(label, levels = c(unname(labels), CEDAR_SECTION_FORMAT_NOT_CLASSIFIED))
}

#' What a reader does with sections kept for one program's own students
CEDAR_PROGRAM_ONLY_CHOICES <- c("keep", "leave_out")

#' A reader's choice about program-only sections, checked
#'
#' @param value `opt$program_only`: "keep" (the default: every section, as
#'   DFW Rates reads them) or "leave_out" (the sections the format file marks
#'   `program_only` are left out, as Course Formats reads them).
#' @return The choice.
program_only_choice <- function(value) {
  value <- value %||% "keep"
  if (length(value) != 1L || !value %in% CEDAR_PROGRAM_ONLY_CHOICES) {
    stop("[section-formats.R] opt$program_only must be one of ", paste(CEDAR_PROGRAM_ONLY_CHOICES, collapse = ", "),
         call. = FALSE)
  }
  value
}

#' The rows of sections kept for one program's own students, left out
#'
#' An accelerated online program's students are taught in sections of their
#' own: a page that compares kinds of section leaves those sections out, and
#' keeps the same course's other sections.
#'
#' @param rows attach_section_format() output.
#' @return `rows` without its program-only rows, with the attribute
#'   `program_only_left_out`: `n_attempts` (rows left out) and `n_sections`
#'   (their sections, by term and CRN).
leave_out_program_sections <- function(rows) {
  if (!"program_only" %in% names(rows)) {
    stop("[section-formats.R] leave_out_program_sections(): pass attach_section_format() output.", call. = FALSE)
  }
  out <- rows$program_only
  left_out <- list(n_attempts = sum(out),
                   n_sections = nrow(unique(as.data.frame(rows[out, c("term", "crn"), drop = FALSE]))))
  kept <- rows[!out, , drop = FALSE]
  attr(kept, "program_only_left_out") <- left_out
  kept
}

#' The rows no format could be given to, by axis and code
#'
#' @param rows attach_section_format() output.
#' @return One row per axis and code that is "Not classified": `axis`,
#'   `code` (NA for a section the schedule does not hold), `n` (rows), the
#'   largest first within an axis. No rows when every row has a format.
section_format_gaps <- function(rows) {
  missing <- setdiff(c("length_code", "delivery_code", unname(SECTION_FORMAT_COLS)), names(rows))
  if (length(missing)) stop("[section-formats.R] section_format_gaps(): pass attach_section_format() output.", call. = FALSE)
  one <- function(axis) {
    gap <- rows[[SECTION_FORMAT_COLS[[axis]]]] == CEDAR_SECTION_FORMAT_NOT_CLASSIFIED
    codes <- rows[[paste0(axis, "_code")]][gap]
    counted <- as.data.frame(table(code = codes, useNA = "ifany"), stringsAsFactors = FALSE, responseName = "n")
    tibble::tibble(axis = rep(axis, nrow(counted)), code = as.character(counted$code), n = as.integer(counted$n))
  }
  dplyr::bind_rows(lapply(names(SECTION_FORMAT_COLS), one)) %>%
    dplyr::arrange(match(axis, names(SECTION_FORMAT_COLS)), dplyr::desc(n), code)
}
