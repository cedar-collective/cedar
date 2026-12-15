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
# When a student first registered is read against two days: the day the
# term's registration opened, and the day the student's own first class
# began (the earliest start among the sections they are registered in, which
# for a student in a second-half course only is weeks after the term's first
# day). registration_timing_band() puts the first registration in one of
# CEDAR_REGISTRATION_TIMING: in registration's first week (to the seventh day
# after the opening day, priority registration before it included), later
# but more than 30 days before the first class, in those 30 days, or once the
# first class had begun (on or after its day).
#
# Each function reads a few columns of the class list as vectors and never
# copies the table: the app runs this at load, over the whole class list.
#
# Depends on: STATUS_REGISTERED, STATUS_DROP_LATE (lists/status_codes.R)

# A day opens registration when at least this share of the term's busiest
# day's students first registered on it.
CEDAR_REGISTRATION_OPENING_SHARE <- 0.5

# When a student first registered for a term, in the order a reader meets
# them; the first of after_start, last_month, first_week that applies.
CEDAR_REGISTRATION_TIMING <- c(
  first_week = "In registration's first week",
  before_month = "Later, over 30 days before their first class",
  last_month = "In the 30 days before their first class",
  after_start = "Once their first class had begun",
  no_date = "No registration date")
# The bands that are registering late: in the 30 days before the first
# class, or once it had begun.
CEDAR_REGISTRATION_LATE <- c("last_month", "after_start")
# Registering by this many days after the opening day is registering in
# registration's first week; within this many days of the first class is
# registering in the last month.
CEDAR_REGISTRATION_FIRST_WEEK_DAYS <- 7L
CEDAR_REGISTRATION_LAST_DAYS <- 30L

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
#' @param section_starts NULL, or the sections' start dates (`term`, `crn`,
#'   `start_date`; `cedar_sections` is enough): the result then carries
#'   `first_class_on`, and the class list needs `crn`.
#' @return Tibble with `student_id`, `term` and `first_registered_on` (the
#'   earliest status date of the student's rows still registered that term),
#'   one row per student-term with a dated registered row, by term. A
#'   student-term with none (only drops or waitlists, or an undated pull) has
#'   no row. With `section_starts`, also `first_class_on`: the earliest start
#'   among the sections of those rows, NA when none of them has a start date.
first_registration_dates <- function(students, terms = NULL, section_starts = NULL) {
  .registration_dates_need(students, "first_registration_dates")
  keep <- students$registration_status_code %in% STATUS_REGISTERED & !is.na(students$registration_date)
  if (!is.null(terms)) keep <- keep & as.integer(students$term) %in% as.integer(terms)
  idx <- which(keep)
  student_id <- as.character(students$student_id[idx])
  term <- as.integer(students$term[idx])
  day <- as.Date(students$registration_date[idx])
  # Earliest first, then each student-term's first row: a third of the time
  # a grouped min takes over the whole class list (about 1 s against 3).
  student_term <- paste(term, student_id)
  o <- order(day)
  first <- o[!duplicated(student_term[o])]
  first <- first[order(term[first])]
  out <- tibble::tibble(student_id = student_id[first], term = term[first], first_registered_on = day[first])
  if (is.null(section_starts)) return(out)

  if (!all(c("term", "crn", "start_date") %in% names(section_starts))) {
    stop("[registration-dates.R] first_registration_dates() needs section_starts with term, crn and start_date.",
         call. = FALSE)
  }
  if (!"crn" %in% names(students)) {
    stop("[registration-dates.R] first_registration_dates() needs the class list's crn to read each ",
         "student's first class.", call. = FALSE)
  }
  # A section listed twice starts on its earlier date: sorted by date, the
  # first match is the earliest.
  starts <- section_starts[!is.na(section_starts$start_date), c("term", "crn", "start_date")]
  starts <- starts[order(as.Date(starts$start_date)), ]
  class_start <- as.Date(starts$start_date)[match(paste(term, students$crn[idx]),
                                                  paste(as.integer(starts$term), starts$crn))]
  # The same trick as above: rows with no start sort last, so a student-term
  # reads NA only when none of its sections has one.
  by_start <- order(class_start)
  earliest <- by_start[!duplicated(student_term[by_start])]
  out$first_class_on <- class_start[earliest][match(student_term[first], student_term[earliest])]
  out
}

#' When a student first registered, against the opening day and their first class
#'
#' @param registered_on The student's first registration day (NA: none dated).
#' @param opens The day the term's registration opened.
#' @param first_class_on The day the student's first class began (NA: no
#'   section of theirs has a start date).
#' @return A factor over `CEDAR_REGISTRATION_TIMING`'s names. A registration
#'   before the opening day (priority registration) is in the first week. A
#'   student with no registration date, or no first class to read it against,
#'   is `no_date`.
registration_timing_band <- function(registered_on, opens, first_class_on) {
  if (anyNA(opens)) {
    stop("[registration-dates.R] registration_timing_band(): a term with no opening day has no timing.",
         call. = FALSE)
  }
  before_class <- as.integer(first_class_on - registered_on)
  band <- dplyr::case_when(
    is.na(before_class) ~ "no_date",
    before_class <= 0L ~ "after_start",
    before_class <= CEDAR_REGISTRATION_LAST_DAYS ~ "last_month",
    registered_on <= opens + CEDAR_REGISTRATION_FIRST_WEEK_DAYS ~ "first_week",
    TRUE ~ "before_month")
  factor(band, levels = names(CEDAR_REGISTRATION_TIMING))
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
