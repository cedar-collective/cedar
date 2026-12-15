# holds-clearing.R — When do the students who come back first register,
# when did the hold in front of them end, and did they register when it did?
#
# The students are holds_returning_registrations()'s (branches/holds.R): those
# of holds_next_term_population() who came back the next regular term,
# leaving out those who withdrew from every course, each with their first
# registration day for the next term and the day their first class began
# (first_registration_dates(), branches/registration-dates.R).
#
# `registered` is each group's students by when they first registered
# (registration_timing_band(): in registration's first week, later but more
# than 30 days before their first class, in those 30 days, once it had
# begun). `from_opening` is each group's median days from
# the opening day to the first registration.
#
# For each student with a hold that stops registering in force on the opening
# day (a step held apart: the `step` group's advisement or orientation holds
# are read the same way, as their own rows), the hold's end is the last end
# among those holds. `ended` puts that end against the same two days
# (CEDAR_HOLD_END_BANDS), for the students with a registration date.
# `timing` sets the first registration against the end, in bands, within
# each band of when they registered:
#
#   while_in_force  registered before the hold ended, or while it was still
#                   open as last seen: the hold did not stop them (an
#                   override, or a code that does not stop registering)
#   same_or_next    the day it ended or the day after
#   within_week     two to seven days after
#   within_month    eight to thirty days after
#   later           more than thirty days after
#   no_date         no dated registered row in the next term (enrolled there
#                   by a late withdrawal alone)
#
# A student who registered late within days of the hold ending may have been
# kept from registering by it; one who registered late a month after it ended
# was not. Neither is shown to be so: paying a balance and registering are
# often one errand.
#
# `by_code` asks of each code that the file says stops registering how many
# registered while it was in force, against that code's own end: a code many
# students registered under while it was in force is a code whose answer in
# hold_codes.csv deserves a second look. A registered row's status date moves
# later when its status changes (a section swap), never earlier, so
# `while_in_force` is a floor and a late first registration a ceiling.
#
# Depends on: holds_next_term_population(), holds_returning_registrations()
#             (branches/holds.R)
#             first_registration_dates(), CEDAR_REGISTRATION_TIMING,
#             CEDAR_REGISTRATION_FIRST_WEEK_DAYS, CEDAR_REGISTRATION_LAST_DAYS
#             (branches/registration-dates.R)

CEDAR_HOLD_CLEARING_BANDS <- c(
  while_in_force = "Registered while it was in force",
  same_or_next = "The day it ended or the next",
  within_week = "2 to 7 days after",
  within_month = "8 to 30 days after",
  later = "More than 30 days after",
  no_date = "No registration date")

# `registered` the first registration day (NA: none dated), `ended_on` the
# hold's last end, `still_on` TRUE when a hold was open as last seen.
.holds_clearing_band <- function(registered, ended_on, still_on) {
  if (any(!still_on & is.na(ended_on))) {
    stop("[holds-clearing.R] a hold that is not open-ended has no end date; rebuild cedar_holds.", call. = FALSE)
  }
  days <- as.integer(registered - ended_on)
  band <- dplyr::case_when(
    is.na(registered) ~ "no_date",
    still_on | days < 0L ~ "while_in_force",
    days <= 1L ~ "same_or_next",
    days <= 7L ~ "within_week",
    days <= 30L ~ "within_month",
    TRUE ~ "later")
  factor(band, levels = names(CEDAR_HOLD_CLEARING_BANDS))
}

# When the hold ended, against the opening day and the student's first class.
CEDAR_HOLD_END_BANDS <- c(
  first_week = "In registration's first week",
  before_month = "Later, over 30 days before their first class",
  last_month = "In the 30 days before their first class",
  first_weeks = "In their first two weeks of classes",
  later = "Two weeks or more into their classes",
  still_on = "Still on as last seen")
# A hold that ended this many days or more after the first class ended well
# into the term.
CEDAR_HOLD_END_CLASS_DAYS <- 14L

# `ended_on` the hold's last end, `still_on` TRUE when a hold was open as
# last seen, `opens` the opening day, `first_class_on` the student's first
# class day.
.holds_end_band <- function(ended_on, still_on, opens, first_class_on) {
  into_classes <- as.integer(ended_on - first_class_on)
  band <- dplyr::case_when(
    still_on ~ "still_on",
    into_classes >= CEDAR_HOLD_END_CLASS_DAYS ~ "later",
    into_classes >= 0L ~ "first_weeks",
    into_classes >= -CEDAR_REGISTRATION_LAST_DAYS ~ "last_month",
    ended_on <= opens + CEDAR_REGISTRATION_FIRST_WEEK_DAYS ~ "first_week",
    TRUE ~ "before_month")
  factor(band, levels = names(CEDAR_HOLD_END_BANDS))
}

#' When returning students first registered, and when their hold ended
#'
#' @param student_terms,holds,codes,terms,degrees As get_holds_return().
#' @param registered_on first_registration_dates() of the class list with
#'   `section_starts`: each student's first registration day for each term
#'   and the day their first class began (`student_id`, `term`,
#'   `first_registered_on`, `first_class_on`).
#' @param opt `level` and `data_edges` (both required), `terms`, as
#'   holds_next_term_population().
#' @return A list: `registered` (`group`, every CEDAR_HOLD_GROUPS; `timing`,
#'   CEDAR_REGISTRATION_TIMING; `students`); `ended` (`group`, blocking or
#'   step; `ended`, CEDAR_HOLD_END_BANDS; `students` with a registration
#'   date); `timing` (`group`, blocking or step; `registered`, when they
#'   first registered; `band`, CEDAR_HOLD_CLEARING_BANDS; `students`);
#'   `by_code` (`hold_code`, `kind`, `students` who came back with it in
#'   force and a dated registration, `while_in_force`, `while_in_force_pct`);
#'   `from_opening` (`group`, `students` who came back, `dated`,
#'   `median_days`); `registered_by_term` (`term`, the term they came back
#'   from, with its `term_type`; `group`, every CEDAR_HOLD_GROUPS; `dated`,
#'   the group's returning students with a registration date and a first
#'   class; `late`, those of them who first registered in a band of
#'   CEDAR_REGISTRATION_LATE; `late_pct`, NA with none dated); `level`.
get_hold_clearing <- function(student_terms, holds, codes, terms, degrees, registered_on, opt = list()) {
  pop <- holds_next_term_population(student_terms, holds, codes, terms, degrees, opt)
  back <- holds_returning_registrations(pop, registered_on)
  stopping <- dplyr::filter(pop$in_force, blocks_registration %in% TRUE) %>%
    dplyr::mutate(step = kind %in% "step")
  registered <- dplyr::count(back, group, timing, name = "students", .drop = FALSE)
  # The same students term by term: how many of each group registered late.
  registered_by_term <- back %>%
    dplyr::filter(timing != "no_date") %>%
    dplyr::summarize(dated = dplyr::n(), late = sum(timing %in% CEDAR_REGISTRATION_LATE), .by = c(term, group)) %>%
    dplyr::mutate(group = as.character(group)) %>%
    dplyr::right_join(tidyr::crossing(term = sort(unique(back$term)), group = CEDAR_HOLD_GROUPS),
                      by = c("term", "group")) %>%
    dplyr::mutate(dated = dplyr::coalesce(dated, 0L), late = dplyr::coalesce(late, 0L),
                  late_pct = dplyr::if_else(dated > 0L, 100 * late / dated, NA_real_),
                  group = factor(group, levels = CEDAR_HOLD_GROUPS)) %>%
    dplyr::arrange(term, group) %>%
    add_term_type_col("term")

  # Each student's hold end: the last end among the holds of their group's
  # kind (a step for the step group, the others for the blocking group).
  ends <- back %>%
    dplyr::filter(group %in% c("blocking", "step")) %>%
    dplyr::select(student_id, term, group, opens, first_registered_on, first_class_on, registered = timing) %>%
    dplyr::inner_join(stopping, by = c("student_id", "term")) %>%
    dplyr::filter(step == (group == "step")) %>%
    dplyr::summarize(still_on = any(open_ended), ended_on = max(hold_to_date),
                     .by = c(student_id, term, group, opens, first_registered_on, first_class_on, registered)) %>%
    dplyr::mutate(group = factor(as.character(group), levels = c("blocking", "step")),
                  band = .holds_clearing_band(first_registered_on, ended_on, still_on))
  timing <- dplyr::count(ends, group, registered, band, name = "students", .drop = FALSE)
  ended <- ends %>%
    dplyr::filter(registered != "no_date") %>%
    dplyr::mutate(ended = .holds_end_band(ended_on, still_on, opens, first_class_on)) %>%
    dplyr::count(group, ended, name = "students", .drop = FALSE)

  by_code <- back %>%
    dplyr::filter(!is.na(first_registered_on)) %>%
    dplyr::select(student_id, term, first_registered_on) %>%
    dplyr::inner_join(stopping, by = c("student_id", "term")) %>%
    dplyr::summarize(still_on = any(open_ended), ended_on = max(hold_to_date),
                     .by = c(student_id, term, hold_code, kind, first_registered_on)) %>%
    dplyr::mutate(while_on = still_on | first_registered_on < ended_on) %>%
    dplyr::summarize(students = dplyr::n(), while_in_force = sum(while_on), .by = c(hold_code, kind)) %>%
    dplyr::mutate(while_in_force_pct = 100 * while_in_force / students) %>%
    dplyr::arrange(dplyr::desc(students), hold_code)

  from_opening <- back %>%
    dplyr::mutate(days = as.integer(first_registered_on - opens)) %>%
    dplyr::summarize(students = dplyr::n(), dated = sum(!is.na(days)),
                     median_days = if (any(!is.na(days))) stats::median(days, na.rm = TRUE) else NA_real_,
                     .by = group) %>%
    dplyr::right_join(tibble::tibble(group = factor(CEDAR_HOLD_GROUPS, levels = CEDAR_HOLD_GROUPS)), by = "group") %>%
    dplyr::mutate(students = dplyr::coalesce(students, 0L), dated = dplyr::coalesce(dated, 0L)) %>%
    dplyr::arrange(group)

  cedar_debug(sprintf("[holds-clearing.R] %d came back; %d with a hold that stops registering or a step",
                      nrow(back), nrow(ends)))
  list(registered = registered, ended = ended, timing = timing, by_code = by_code,
       from_opening = from_opening, registered_by_term = registered_by_term, level = pop$level)
}
