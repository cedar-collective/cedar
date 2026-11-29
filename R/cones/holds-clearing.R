# holds-clearing.R — Once a hold that stops registering ends, how soon do the
# students who come back register?
#
# The students are holds_next_term_population()'s (branches/holds.R) who came
# back the next regular term, leaving out those who withdrew from every
# course. For each with a hold that stops registering in force on the opening
# day (a step held apart: the `step` group's advisement or orientation holds
# are read the same way, as their own rows), the hold's end is the last end
# among those holds; the student's registration is their first registration
# day for the next term (first_registration_dates(), branches/
# registration-dates.R). The days between, in bands:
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
# `by_code` asks the same of each code that the file says stops registering,
# against that code's own end: a code many students registered under while it
# was in force is a code whose answer in hold_codes.csv deserves a second
# look. A registered row's status date moves later when its status changes
# (a section swap), never earlier, so `while_in_force` is a floor.
#
# `from_opening` is each group's median days from the opening day to the
# first registration, the plain measure of registering late.
#
# Depends on: holds_next_term_population() (branches/holds.R)
#             first_registration_dates() (branches/registration-dates.R)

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

#' Once a registration-stopping hold ends, how soon do returning students register?
#'
#' @param student_terms,holds,codes,terms As get_holds_return().
#' @param registered_on first_registration_dates() of the class list: each
#'   student's first registration day for each term (`student_id`, `term`,
#'   `first_registered_on`).
#' @param opt `level` (required), `terms`, as holds_next_term_population().
#' @return A list: `timing` (`group`, blocking or step, `band`, `students`);
#'   `by_code` (`hold_code`, `kind`, `students` who came back with it in
#'   force and a dated registration, `while_in_force`, `while_in_force_pct`); `from_opening` (`group`,
#'   `students` who came back, `dated`, `median_days`); `level`.
get_hold_clearing <- function(student_terms, holds, codes, terms, registered_on, opt = list()) {
  missing <- setdiff(c("student_id", "term", "first_registered_on"), names(registered_on))
  if (length(missing)) {
    stop("[holds-clearing.R] registered_on needs column(s): ", paste(missing, collapse = ", "),
         ". Build it with first_registration_dates().", call. = FALSE)
  }
  pop <- holds_next_term_population(student_terms, holds, codes, terms, opt)
  back <- pop$rows %>%
    dplyr::filter(returned, !withdrew_all) %>%
    dplyr::left_join(dplyr::transmute(registered_on, student_id, next_term = as.integer(term),
                                      first_registered_on),
                     by = c("student_id", "next_term"))
  stopping <- dplyr::filter(pop$in_force, blocks_registration %in% TRUE) %>%
    dplyr::mutate(step = kind %in% "step")

  # Each student's hold end: the last end among the holds of their group's
  # kind (a step for the step group, the others for the blocking group).
  ends <- back %>%
    dplyr::filter(group %in% c("blocking", "step")) %>%
    dplyr::select(student_id, term, group, first_registered_on) %>%
    dplyr::inner_join(stopping, by = c("student_id", "term")) %>%
    dplyr::filter(step == (group == "step")) %>%
    dplyr::summarize(still_on = any(open_ended), ended_on = max(hold_to_date),
                     .by = c(student_id, term, group, first_registered_on)) %>%
    dplyr::mutate(band = .holds_clearing_band(first_registered_on, ended_on, still_on))
  timing <- ends %>%
    dplyr::mutate(group = factor(as.character(group), levels = c("blocking", "step"))) %>%
    dplyr::count(group, band, name = "students", .drop = FALSE)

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
  list(timing = timing, by_code = by_code, from_opening = from_opening, level = pop$level)
}
