# holds-leaving.R — Bird's Eye > Holds: holds and coming back
#
# The payload the At Registration and Holds and Leaving tabs will draw, and
# its text preview: get_holds_return() (cones/holds-return.R) and
# get_hold_clearing() (cones/holds-clearing.R) over the one population
# holds_next_term_population() defines (branches/holds.R), with each
# student's first registration day read off the class list
# (first_registration_dates(), branches/registration-dates.R).
#
# The question is whether students with a hold that stops registering, in
# force on the day the next term's registration opened, come back less often,
# and how soon they register once it ends. The answer is a difference among
# students alike in GPA and credits, never a cause: format_holds_leaving()
# says so in its last line, as the page will.
#
# Exported functions:
#   build_holds_leaving(student_terms, holds, codes, terms, registrations, programs, opt)
#   format_holds_leaving(payload)

#' The holds-and-coming-back payload
#'
#' @param student_terms `cedar_student_terms`.
#' @param holds cedar_holds (thin_cedar_holds() is enough), with its pulls.
#' @param codes The hold-code file as validate_hold_codes() returns it.
#' @param terms `cedar_terms`, with `registration_opens`.
#' @param registrations `cedar_registrations`: each student's first
#'   registration day for the next term.
#' @param programs `cedar_programs` or NULL (transfer credit in the bands).
#' @param opt `level` (default the first level of student_levels.csv);
#'   `terms`, `min_band_n` and `data_edges`, as get_holds_return().
#' @return A list: `level`, `return` (get_holds_return()), `clearing`
#'   (get_hold_clearing()).
build_holds_leaving <- function(student_terms, holds, codes, terms, registrations, programs = NULL,
                                opt = list()) {
  if (is.null(holds)) {
    stop("[holds-leaving.R] build_holds_leaving() needs cedar_holds; the Student Holds report has not been loaded.",
         call. = FALSE)
  }
  opt$level <- opt$level %||% names(CEDAR_STUDENT_LEVEL_LABELS)[[1]]
  registered_on <- first_registration_dates(registrations, terms = terms$term[terms$is_regular %in% TRUE])
  list(level = opt$level,
       return = get_holds_return(student_terms, holds, codes, terms, programs, opt),
       clearing = get_hold_clearing(student_terms, holds, codes, terms, registered_on, opt))
}

#' The holds-and-coming-back payload as text
#'
#' @param payload A build_holds_leaving() result.
#' @return A character vector, one line each.
format_holds_leaving <- function(payload) {
  r <- payload$return
  cl <- payload$clearing
  pop <- r$population
  dash <- "—"
  pct <- function(x) ifelse(is.na(x), dash, sprintf("%.1f%%", x))
  count <- function(n, one, many) paste(fmt_count(n), if (n == 1L) one else many)
  group_label <- function(g) unname(CEDAR_HOLD_GROUP_LABELS[as.character(g)])
  level_label <- unname(CEDAR_STUDENT_LEVEL_LABELS[payload$level])
  # Columns padded by characters (sprintf pads by bytes, and an em dash is
  # three); the first `left` columns are left-aligned, the rest right.
  row <- function(..., widths, left = 1L) {
    cols <- list(...)
    padded <- Map(function(x, w, i) stringr::str_pad(x, w, side = if (i <= left) "right" else "left"),
                  cols, widths, seq_along(cols))
    paste0("  ", do.call(paste, c(padded, sep = " ")))
  }
  rates <- function(x) {
    c(row("", "Students", "Back", widths = c(42, 9, 8)),
      row(group_label(x$group), fmt_count(x$students), pct(x$return_pct), widths = c(42, 9, 8)))
  }
  band_line <- function(label, s) {
    if (s$n_focal_covered == 0L) return(paste0("  ", label, ": no cell has enough students with no hold to compare."))
    paste0("  ", label, ": ", pct(s$actual_pct), " came back, against ", pct(s$expected_pct),
           " for students with no hold in the same cells; ", count(s$n_focal_covered, "student", "students"),
           " in ", count(length(s$bands_used), "cell", "cells"), ", ", fmt_count(s$n_focal_left_out),
           " in cells with fewer than ", s$min_band_n, " students with no hold to compare")
  }
  stops <- function(status, blocks) {
    ifelse(status == "not_in_file", "not in file", ifelse(is.na(blocks), "undecided", ifelse(blocks, "yes", "no")))
  }
  kind <- function(k) ifelse(is.na(k), dash, k)
  opens <- pop$opens
  left <- pop$left_out
  timing <- cl$timing
  c(
    paste0("# Holds and coming back: ", level_label, " students"),
    paste0("Terms read: ", paste(fmt_term(opens$term), collapse = ", "), "."),
    paste0("The next term's registration opened: ",
           paste0(fmt_term(opens$next_term), " on ", format(opens$opens, "%Y-%m-%d"), collapse = "; "), "."),
    paste0("Counted: ", fmt_count(pop$n_counted), " student-terms that could come back the next term."),
    paste0("Read apart: ", fmt_count(pop$n_withdrew_all), " who withdrew from every course that term."),
    "Left out:",
    paste0("  ", stringr::str_pad(fmt_count(left$n), 9), "  ", left$label),
    if (!is.null(r$edge)) paste0("Returns judged through ", fmt_term(r$edge), ", the last settled term."),
    "",
    "## Came back the next term, by what stood in the way on the opening day",
    rates(r$overall),
    "",
    "## Among students alike in GPA and credits entering the term",
    band_line(group_label("blocking"), r$bands$blocking),
    band_line(group_label("not_blocking"), r$bands$not_blocking),
    paste0("  Not placed in a cell: ", fmt_count(r$bands$n_left_out), " whose running credits cannot be rebuilt",
           if (!r$transfer_credit) "; credits are those attempted here, without transfer credit" else "", "."),
    "",
    "## Who withdrew from every course",
    rates(r$withdrew_all),
    "",
    "## Came back, by each code in force on the opening day",
    row("Code", "Stops", "Kind", "Students", "Back", widths = c(6, 11, 12, 9, 8), left = 3L),
    row(r$by_code$hold_code, stops(r$by_code$status, r$by_code$blocks_registration), kind(r$by_code$kind),
        fmt_count(r$by_code$students), pct(r$by_code$return_pct), widths = c(6, 11, 12, 9, 8), left = 3L),
    "",
    "## Once the hold ended, those who came back registered",
    row("", "Stops", "Step", widths = c(34, 9, 9)),
    row(unname(CEDAR_HOLD_CLEARING_BANDS[levels(timing$band)]),
        fmt_count(timing$students[timing$group == "blocking"]),
        fmt_count(timing$students[timing$group == "step"]), widths = c(34, 9, 9)),
    "",
    "## Registered while a code that stops registering was in force",
    row("Code", "Kind", "Back", "While on", "Share", widths = c(6, 12, 9, 9, 8), left = 2L),
    row(cl$by_code$hold_code, kind(cl$by_code$kind), fmt_count(cl$by_code$students),
        fmt_count(cl$by_code$while_in_force), pct(cl$by_code$while_in_force_pct),
        widths = c(6, 12, 9, 9, 8), left = 2L),
    "",
    "## Days from the opening day to registering, for those who came back (median)",
    row(group_label(cl$from_opening$group),
        ifelse(is.na(cl$from_opening$median_days), dash, fmt_count(cl$from_opening$median_days)),
        widths = c(42, 9)),
    "",
    paste0("Not a cause: students with a hold differ from students without one in ways GPA and credits do not ",
           "capture, so these differences do not say that lifting a hold would bring a student back.")
  )
}
