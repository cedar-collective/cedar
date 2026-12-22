# CEDAR-PLATFORM: what kind of offering a section is, from section_formats.csv
#
# A section's schedule row says how long it runs (its part of term) and how it
# is delivered (its delivery method), each in the institution's own codes. An
# institution says what each code is in institution/<id>/section_formats.csv,
# read and validated here at load: one row per axis and code, naming one of
# the platform's formats below. The blank code is a section with nothing
# recorded on that axis. A code in the data with no row is not classified: it
# is counted and shown as such, never taken for the commonest format. A row may
# also say its code marks a section kept for one program's own students
# (`program_only`): an accelerated online program's sections, which a page
# that compares like with like leaves out. Only the file says so; a code it
# does not hold is never program-only.
# Bird's Eye > Course Formats reads the file (R/branches/section-formats.R).

#' The two things that make a section's format.
CEDAR_SECTION_FORMAT_AXES <- c("length", "delivery")

#' How long a section runs, in display order, and each as a page names it.
CEDAR_SECTION_LENGTH_LABELS <- c(
  full = "Full term", first_half = "First half", second_half = "Second half",
  intersession = "Intersession", other = "Another calendar")
#' How a section is delivered, in display order, and each as a page names it.
CEDAR_SECTION_DELIVERY_LABELS <- c(
  in_person = "In person", online = "Online", hybrid = "Hybrid", other = "Another way")
#' Each axis's formats, by axis.
CEDAR_SECTION_FORMAT_LABELS <- list(length = CEDAR_SECTION_LENGTH_LABELS,
                                    delivery = CEDAR_SECTION_DELIVERY_LABELS)
#' A code the file has no row for, as a page names it.
CEDAR_SECTION_FORMAT_NOT_CLASSIFIED <- "Not classified"

#' Check section_formats.csv
#'
#' @param df The table as read_institution_file() returns it.
#' @param intersession The part-of-term codes settings.csv names as an
#'   intersession: each must be an intersession here too, so the two files
#'   cannot say different things about one code.
#' @return The table with `line`, the file line of each row, and
#'   `program_only` as logical. Stops listing every problem otherwise.
validate_section_formats <- function(df, intersession = character(0)) {
  problems <- character(0)
  df$code <- trimws(df$code)
  if (!"program_only" %in% names(df)) {
    problems <- c(problems, "section_formats.csv: no program_only column")
  } else {
    flag <- .csv_flag(as.character(df$program_only))
    if (anyNA(flag)) {
      problems <- c(problems, paste0("section_formats.csv: program_only must be TRUE or FALSE, got ",
                                     paste(unique(df$program_only[is.na(flag)]), collapse = ", ")))
    }
    df$program_only <- flag
  }
  bad <- !df$axis %in% CEDAR_SECTION_FORMAT_AXES
  if (any(bad)) {
    problems <- c(problems, paste0("section_formats.csv: axis must be one of ",
                                   paste(CEDAR_SECTION_FORMAT_AXES, collapse = ", "), ", got ",
                                   paste(unique(df$axis[bad]), collapse = ", ")))
  }
  for (axis in CEDAR_SECTION_FORMAT_AXES) {
    rows <- df[df$axis == axis, , drop = FALSE]
    formats <- names(CEDAR_SECTION_FORMAT_LABELS[[axis]])
    if (nrow(rows) == 0L) problems <- c(problems, paste0("section_formats.csv: no row for the ", axis, " axis"))
    bad <- !rows$format %in% formats
    if (any(bad)) {
      problems <- c(problems, paste0("section_formats.csv: a ", axis, " format must be one of ",
                                     paste(formats, collapse = ", "), ", got ",
                                     paste(unique(rows$format[bad]), collapse = ", ")))
    }
    twice <- unique(rows$code[duplicated(rows$code)])
    if (length(twice)) {
      problems <- c(problems, paste0("section_formats.csv: more than one ", axis, " row for ",
                                     paste(ifelse(nzchar(twice), twice, "the blank code"), collapse = ", ")))
    }
  }
  named <- df$code[df$axis == "length" & df$format == "intersession"]
  missed <- setdiff(intersession, named)
  if (length(missed)) {
    problems <- c(problems, paste0("section_formats.csv: settings.csv names ", paste(missed, collapse = ", "),
                                   " as an intersession part of term, so its length row here must be intersession"))
  }
  if (length(problems)) stop("[section_formats.R] Invalid section_formats.csv:\n  ", paste(problems, collapse = "\n  "))
  df$line <- seq_len(nrow(df)) + 1L
  df
}

#' The institution's section formats, as validate_section_formats() returns them.
CEDAR_SECTION_FORMATS <- validate_section_formats(read_institution_file("section_formats"),
                                                  CEDAR_INTERSESSION_PARTS_OF_TERM)
