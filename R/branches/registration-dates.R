# registration-dates.R — when each term's registration opened, when each
# student first registered for a term, and the days each withdrew from
# courses in it, read off the class list's status dates
#
# The class list keeps one date per row: the date of its latest status
# (Registration Status Date). For a row still registered that is the day the
# student registered for the section, unless its status changed later (a
# swap re-dates the row), so a student's earliest registered row in a term is
# the day they first registered for it, near enough. For a withdrawn row it
# is the day of the withdrawal. Banner keeps no earlier date. A pull exported
# without the column has no date on any row, and its term has neither an
# opening day nor a registration or withdrawal day here
# (class_list_status_date_coverage() in enrl.R reports which terms).
#
# The opening day is the first day on which at least
# CEDAR_REGISTRATION_OPENING_SHARE as many students first registered as on
# the term's busiest day before its first day of classes. A few students
# register early (priority registration, about a week ahead), then the
# opening day brings the rush: a fixed share of a term's students would land
# on a priority day in one term and miss the rush in another, while half the
# busiest day falls between the two in every term on record
# (docs/developers/data-model.md, the term dimension). Days on or after the
# first day are not read, so the add/drop rush is never taken for it.
#
# Each function reads three columns of the class list as vectors and never
# copies the table: the app runs this at load, over the whole class list.
#
# Depends on: STATUS_REGISTERED, STATUS_DROP_LATE (lists/status_codes.R)

# A day opens registration when at least this share of the term's busiest
# day's students first registered on it.
CEDAR_REGISTRATION_OPENING_SHARE <- 0.5

.registration_dates_need <- function(students, fn) {
  missing <- setdiff(c("student_id", "term", "registration_status_code", "registration_date"),
                     names(students))
  if (length(missing) > 0L) {
    stop("[registration-dates.R] ", fn, "() needs the class list's column(s): ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
}

#' Each student's first registration day for each term
#'
#' @param students `cedar_registrations`.
#' @param terms Integer term codes to keep, or NULL for every term.
#' @return Tibble with `student_id`, `term` and `first_registered_on` (the
#'   earliest status date of the student's rows still registered that term),
#'   one row per student-term with a dated registered row, by term. A
#'   student-term with none (only drops or waitlists, or an undated pull) has
#'   no row.
first_registration_dates <- function(students, terms = NULL) {
  .registration_dates_need(students, "first_registration_dates")
  keep <- students$registration_status_code %in% STATUS_REGISTERED & !is.na(students$registration_date)
  if (!is.null(terms)) keep <- keep & as.integer(students$term) %in% as.integer(terms)
  idx <- which(keep)
  student_id <- as.character(students$student_id[idx])
  term <- as.integer(students$term[idx])
  day <- as.Date(students$registration_date[idx])
  # Earliest first, then each student-term's first row: a third of the time
  # a grouped min takes over the whole class list (about 1 s against 3).
  o <- order(day)
  first <- o[!duplicated(paste(term[o], student_id[o]))]
  first <- first[order(term[first])]
  tibble::tibble(student_id = student_id[first], term = term[first], first_registered_on = day[first])
}

#' The days each student withdrew from courses in each term
#'
#' A withdrawal is a late drop (STATUS_DROP_LATE); an early drop is not one.
#' A student leaving a term may withdraw from every course on one day or
#' over several, so the first and the last day are both kept.
#'
#' @param students `cedar_registrations`.
#' @param terms Integer term codes to keep, or NULL for every term.
#' @return Tibble with `student_id`, `term`, `withdrawals` (the student's
#'   withdrawn rows that term), `first_withdrew_on` and `last_withdrew_on`
#'   (their earliest and latest status date), one row per student-term with a
#'   withdrawn row, by term. Both days are NA when any of those rows has no
#'   date: a day read from some of a student's withdrawals is not the day
#'   they began or finished withdrawing.
withdrawal_dates <- function(students, terms = NULL) {
  .registration_dates_need(students, "withdrawal_dates")
  keep <- students$registration_status_code %in% STATUS_DROP_LATE
  if (!is.null(terms)) keep <- keep & as.integer(students$term) %in% as.integer(terms)
  idx <- which(keep)
  tibble::tibble(student_id = as.character(students$student_id[idx]), term = as.integer(students$term[idx]),
                 day = as.Date(students$registration_date[idx])) %>%
    # min() and max() of days with one missing are missing: the rule above.
    dplyr::summarize(withdrawals = dplyr::n(), first_withdrew_on = min(day), last_withdrew_on = max(day),
                     .by = c(student_id, term)) %>%
    dplyr::arrange(term, student_id)
}

#' The day each term's registration opened
#'
#' @param students `cedar_registrations`.
#' @param first_days Tibble with `term` and `start_date` (the term's first day
#'   of classes, as `cedar_terms` holds it). Only days before it are read; a
#'   term with no start date has no opening day.
#' @return Tibble with `term`, `registration_opens`, `opening_day_students`
#'   (who first registered that day), `busiest_day_students` and
#'   `dated_students` (every student first registered before the first day),
#'   one row per term with a dated registered row before its first day.
registration_open_days <- function(students, first_days) {
  if (!all(c("term", "start_date") %in% names(first_days))) {
    stop("[registration-dates.R] registration_open_days() needs first_days with term and start_date.",
         call. = FALSE)
  }
  starts <- dplyr::transmute(first_days, term = as.integer(term), start_date = as.Date(start_date)) %>%
    dplyr::filter(!is.na(start_date))
  daily <- first_registration_dates(students, terms = starts$term) %>%
    dplyr::inner_join(starts, by = "term") %>%
    dplyr::filter(first_registered_on < start_date) %>%
    dplyr::count(term, first_registered_on, name = "n") %>%
    dplyr::arrange(term, first_registered_on)
  if (nrow(daily) == 0L) {
    return(tibble::tibble(term = integer(), registration_opens = as.Date(character()),
                          opening_day_students = integer(), busiest_day_students = integer(),
                          dated_students = integer()))
  }
  daily %>%
    dplyr::summarize(
      at = which(n >= CEDAR_REGISTRATION_OPENING_SHARE * max(n))[[1]],
      registration_opens = first_registered_on[at],
      opening_day_students = n[at],
      busiest_day_students = max(n),
      dated_students = sum(n),
      .by = term) %>%
    dplyr::select(-at)
}
