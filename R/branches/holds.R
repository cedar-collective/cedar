# Student holds: the table as the app keeps it, and each hold code's count
#
# cedar_holds (the transform's holds stage, docs/developers/data-model.md §6)
# is one row per hold as the latest pull listing it saw it. The app keeps it
# without the reason staff typed on the hold (`hold_explanation`, partly free
# text that can name people, never shown on a page) or who placed it
# (`created_by`): thin_cedar_holds(). What each code stops is the
# institution's hold_codes.csv (R/lists/hold_codes.R); hold_code_summary()
# puts the two side by side, so a code the file has not decided, or does not
# list, is counted where it can be seen.
#
# Exported functions:
#   thin_cedar_holds(holds)            the columns the app keeps
#   hold_code_summary(holds, codes)    one row per code in the data or the file
#   holds_coverage(holds)              what the pulls cover

# What the app keeps of cedar_holds.
CEDAR_HOLD_APP_COLUMNS <- c("student_id", "hold_code", "hold", "origin_office_code", "origin_office",
                            "hold_from_date", "hold_to_date", "open_ended", "pull_term", "as_of_date",
                            "in_latest_pull")

.holds_need <- function(holds, cols, fn) {
  missing <- setdiff(cols, names(holds))
  if (length(missing)) {
    stop("[holds.R] ", fn, "() needs cedar_holds column(s): ", paste(missing, collapse = ", "), call. = FALSE)
  }
  pulls <- attr(holds, "pulls")
  if (is.null(pulls) || !all(c("pull_term", "as_of_date", "students", "rows") %in% names(pulls))) {
    stop("[holds.R] ", fn, "() needs cedar_holds' pulls attribute (pull_term, as_of_date, students, rows). ",
         "Rebuild the table: Rscript --vanilla R/data-parsers/transform-to-cedar.R --tables holds", call. = FALSE)
  }
  invisible(pulls)
}

#' cedar_holds as the app keeps it
#'
#' @param holds cedar_holds as the transform saved it.
#' @return The CEDAR_HOLD_APP_COLUMNS columns, with the `pulls` attribute.
thin_cedar_holds <- function(holds) {
  pulls <- .holds_need(holds, CEDAR_HOLD_APP_COLUMNS, "thin_cedar_holds")
  out <- tibble::as_tibble(holds[, CEDAR_HOLD_APP_COLUMNS])
  attr(out, "pulls") <- pulls
  out
}

#' Each hold code: what the institution's file says of it, and how many
#' students the data shows with it
#'
#' Counts are of the holds each student's latest pull lists
#' (`in_latest_pull`): the student's record as last seen. A hold the report
#' lists twice, with two end dates, counts twice. The years are of the holds
#' that had begun by the day they were pulled; one dated later is counted by
#' holds_coverage().
#'
#' @param holds cedar_holds (thin_cedar_holds() is enough), or NULL when the
#'   report has not been pulled: the counts are then NA, not zero.
#' @param codes The hold-code file as validate_hold_codes() returns it.
#' @return One row per code in either, with `hold_code`; `hold`, the file's
#'   name, else the report's; `report_name`; `blocks_registration` (NA while not
#'   decided), `kind`, `source`, `note` and `line` from the file (NA off it);
#'   `in_file`; `status`, "not_in_file", "undecided" or "decided";
#'   `n_holds`, `n_students`, `first_year` and `last_year`. Codes with no
#'   decision come first, then by students, most first.
hold_code_summary <- function(holds, codes) {
  need <- c("hold_code", "hold", "blocks_registration", "kind", "source", "note", "line")
  missing <- setdiff(need, names(codes))
  if (length(missing)) {
    stop("[holds.R] hold_code_summary() needs the validated hold-code file (validate_hold_codes()); ",
         "missing: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  file <- tibble::tibble(hold_code = codes$hold_code, file_name = codes$hold,
                         blocks_registration = codes$blocks_registration, kind = codes$kind,
                         source = codes$source, note = codes$note, line = codes$line)
  if (is.null(holds)) {
    seen <- tibble::tibble(hold_code = character(), report_name = character(), n_holds = integer(),
                           n_students = integer(), first_year = integer(), last_year = integer())
  } else {
    .holds_need(holds, c("student_id", "hold_code", "hold", "hold_from_date", "as_of_date", "in_latest_pull"),
                "hold_code_summary")
    year_of <- function(d, fn) if (length(d)) as.integer(format(fn(d), "%Y")) else NA_integer_
    # The name the report gives a code most often (one, in every pull so far).
    top_name <- function(x) {
      x <- x[!is.na(x)]
      if (length(x)) names(sort(table(x), decreasing = TRUE))[1] else NA_character_
    }
    seen <- holds |>
      dplyr::filter(in_latest_pull) |>
      dplyr::summarize(
        report_name = top_name(hold),
        n_holds = dplyr::n(),
        n_students = dplyr::n_distinct(student_id),
        first_year = year_of(hold_from_date[hold_from_date <= as_of_date], min),
        last_year = year_of(hold_from_date[hold_from_date <= as_of_date], max),
        .by = hold_code)
  }
  counted <- if (is.null(holds)) NA_integer_ else 0L
  out <- dplyr::full_join(file, seen, by = "hold_code") |>
    dplyr::mutate(
      in_file = !is.na(line),
      hold = dplyr::if_else(in_file, file_name, report_name),
      status = dplyr::case_when(!in_file ~ "not_in_file",
                                is.na(blocks_registration) ~ "undecided",
                                TRUE ~ "decided"),
      n_holds = dplyr::coalesce(n_holds, counted),
      n_students = dplyr::coalesce(n_students, counted))
  out |>
    dplyr::arrange(status == "decided", dplyr::desc(n_students), hold_code) |>
    dplyr::select(hold_code, hold, report_name, blocks_registration, kind, source, note, line, in_file,
                  status, n_holds, n_students, first_year, last_year)
}

#' What the Student Holds pulls cover
#'
#' @param holds cedar_holds (thin_cedar_holds() is enough).
#' @return A list: `pulls` (one row a term: `pull_term`, `as_of_date`, the
#'   `students` and `rows` it held); the first and last term and pull day; the
#'   holds and students as last seen (`n_holds`, `n_students`); the holds no
#'   longer listed by the student's latest pull (`n_not_latest`); and, of the
#'   holds as last seen, those dated to start after the day they were pulled
#'   (`n_after_pull`) and the earliest start (`earliest_start`).
holds_coverage <- function(holds) {
  pulls <- .holds_need(holds, c("student_id", "hold_from_date", "as_of_date", "in_latest_pull"), "holds_coverage")
  pulls <- dplyr::arrange(tibble::as_tibble(pulls), pull_term)
  latest <- holds$in_latest_pull
  list(pulls = pulls,
       n_terms = nrow(pulls),
       first_term = min(pulls$pull_term), last_term = max(pulls$pull_term),
       first_pulled = min(pulls$as_of_date), last_pulled = max(pulls$as_of_date),
       n_holds = sum(latest),
       n_students = dplyr::n_distinct(holds$student_id[latest]),
       n_not_latest = sum(!latest),
       n_after_pull = sum(latest & holds$hold_from_date > holds$as_of_date),
       earliest_start = min(holds$hold_from_date[latest]))
}
