# holds-return.R — Do students with a hold that stops registering, in force on
# the day the next term's registration opened, come back less often?
#
# The students are holds_next_term_population()'s (branches/holds.R): enrolled
# at one level in a Fall or Spring, no degree that term, their return to the
# next regular term judged by cedar_student_terms (`returned_next_regular_term`,
# to the settled edge), and the next term's opening day known. Each has one
# group: a hold that stops registering, a hold not yet decided, only a step
# (advisement, orientation), only holds that do not stop registering, or none.
# A student who withdrew from every course that term left during it, for
# reasons the records do not give, and a hold on them can follow from the
# withdrawal (money owed back) as well as come before it, so they are counted
# apart (`withdrew_all`), never in the comparison. Given the days they
# withdrew (withdrawal_dates(), branches/registration-dates.R),
# `withdrew_timing` says which came first: the hold or the withdrawal.
#
# Four readings of the one question:
#   overall / by_term  the return rate of each group, pooled and term by term,
#                      with a trend for each term type (compute_rate_trend())
#   by_code            the return rate of the students each code was in force on
#   by_office          the same for each office that placed a hold, by the first
#                      group the office's holds meet for the student
#                      (hold_group_each(), branches/holds.R)
#   bands              the held students' return rate against the rate students
#                      with no hold had in the same GPA × credit cells, weighted
#                      to the held students' mix (standardize_rate(),
#                      branches/comparison.R); the same for students whose only
#                      holds do not stop registering, which separates owing
#                      money from being stopped; and the same comparison one
#                      term at a time (`bands$by_term`), each term's held
#                      students against that term's students with no hold
#
# Not causal. A hold marks a student who owes money, has not met an advisor or
# has a record problem, and those students differ in ways the bands do not see.
# The comparison says how far apart the groups are among students alike in
# GPA and credits, never that lifting a hold would bring a student back.
#
# The bands read build_gpa_timeline()'s `gpa_entering` (grades before the
# term, field-reliability.md) and build_credit_timeline()'s
# `total_credits_entering` (attempted here plus transfer, I91). A student-term
# whose running totals cannot be rebuilt (`timeline_valid` FALSE or NA) is
# left out of the bands and counted. One with no GPA entering the term (no
# graded term before it here) is its own band.
#
# Depends on: holds_next_term_population(), hold_group_each() (branches/holds.R)
#             compute_rate_trend(), add_term_type_col() (trunk/utils.R)
#             standardize_rate(), entering_gpa_band(), entering_credit_band()
#               (branches/comparison.R)
#             build_gpa_timeline() (branches/gpa-timeline.R)
#             build_credit_timeline() (branches/credit-timeline.R)
#             withdrawal_dates() (branches/registration-dates.R), for its output

HOLDS_NO_GPA_BAND <- "no GPA entering the term"

# When the hold began, set against the days the student withdrew from every
# course: before the first, on a day of withdrawal or between the first and
# the last, after the last; or the withdrawals carry no date.
CEDAR_HOLD_WITHDRAWAL_TIMING <- c(
  before = "Before they withdrew",
  during = "As they withdrew",
  after = "After they withdrew",
  undated = "Withdrawal not dated")

# Students, returned and the return rate (0 to 100, unrounded) of each group
# of `rows` by `by`, with every hold group present.
.holds_return_rates <- function(rows, by = character(0)) {
  counted <- rows %>%
    dplyr::summarize(students = dplyr::n(), returned = sum(returned), .by = dplyr::all_of(c(by, "group"))) %>%
    dplyr::mutate(group = as.character(group))
  frame <- if (length(by)) {
    tidyr::crossing(dplyr::distinct(rows, dplyr::across(dplyr::all_of(by))), group = CEDAR_HOLD_GROUPS)
  } else tibble::tibble(group = CEDAR_HOLD_GROUPS)
  frame %>%
    dplyr::left_join(counted, by = c(by, "group")) %>%
    dplyr::mutate(students = dplyr::coalesce(students, 0L), returned = dplyr::coalesce(returned, 0L),
                  return_pct = dplyr::if_else(students > 0L, 100 * returned / students, NA_real_),
                  group = factor(group, levels = CEDAR_HOLD_GROUPS)) %>%
    dplyr::arrange(dplyr::across(dplyr::all_of(by)), group)
}

# The comparison among students alike, one term at a time: each held group
# against that term's students with no hold in the same cells
# (standardize_rate()), a row a term and group. A term whose held students
# are all in cells with too few students with no hold has no rates.
.holds_bands_by_term <- function(placed, keys, min_band_n) {
  cells <- placed %>%
    dplyr::summarize(n = dplyr::n(), n_events = sum(returned), .by = dplyr::all_of(c("term", keys, "group")))
  grid <- tidyr::crossing(term = sort(unique(cells$term)), group = c("blocking", "not_blocking"))
  rows <- lapply(seq_len(nrow(grid)), function(i) {
    s <- standardize_rate(cells[cells$term == grid$term[[i]], , drop = FALSE], keys, grid$group[[i]], "none",
                          min_band_n)
    tibble::tibble(term = grid$term[[i]], group = grid$group[[i]], students = s$n_focal_covered,
                   left_out = s$n_focal_left_out, returned = s$n_focal_events, return_pct = s$actual_pct,
                   expected_pct = s$expected_pct, se = s$se)
  })
  empty <- tibble::tibble(term = integer(), group = character(), students = integer(), left_out = integer(),
                          returned = integer(), return_pct = numeric(), expected_pct = numeric(), se = numeric())
  dplyr::bind_rows(c(list(empty), rows)) %>%
    dplyr::mutate(gap = return_pct - expected_pct) %>%
    add_term_type_col("term")
}

# For the students who withdrew from every course (`apart`, the population's
# rows): which came first, the hold or the withdrawal. The hold is the
# earliest of the holds that put the student in their group (`in_force`, the
# population's), so "before" is any such hold begun before the first
# withdrawal and "after" is every one begun after the last. A hold of
# another group is not read: a step that was there all term says nothing of
# when the hold that stops registering came. Returns `timing` (each held
# group by each name of CEDAR_HOLD_WITHDRAWAL_TIMING, `students`) and `dated`
# (each term's students who withdrew from every course, and how many of them
# have dated withdrawals, whatever their group).
.holds_withdrew_timing <- function(apart, in_force, withdrew_on) {
  missing <- setdiff(c("student_id", "term", "first_withdrew_on", "last_withdrew_on"), names(withdrew_on))
  if (length(missing)) {
    stop("[holds-return.R] withdrew_on needs column(s): ", paste(missing, collapse = ", "),
         ". Build it with withdrawal_dates().", call. = FALSE)
  }
  days <- dplyr::transmute(withdrew_on, student_id, term = as.integer(term), first_withdrew_on, last_withdrew_on,
                           withdrawn_rows = TRUE)
  placed <- apart %>%
    dplyr::mutate(group = as.character(group)) %>%
    dplyr::left_join(days, by = c("student_id", "term"))
  # Enrolled with no course still registered means a withdrawn row: without
  # one, the class list given is not the one the student-terms were built on.
  if (anyNA(placed$withdrawn_rows)) {
    stop("[holds-return.R] ", sum(is.na(placed$withdrawn_rows)), " student-term(s) withdrew from every course ",
         "and have no withdrawn row in withdrew_on; it must be withdrawal_dates() of the class list ",
         "cedar_student_terms was built on, with these terms.", call. = FALSE)
  }
  began <- in_force %>%
    dplyr::inner_join(dplyr::select(placed, student_id, term, group), by = c("student_id", "term")) %>%
    dplyr::filter(hold_group == group) %>%
    dplyr::summarize(hold_began = min(hold_from_date), .by = c(student_id, term))
  held <- placed %>%
    dplyr::filter(group != "none") %>%
    dplyr::inner_join(began, by = c("student_id", "term")) %>%
    dplyr::mutate(when = dplyr::case_when(
      is.na(first_withdrew_on) ~ "undated",
      hold_began < first_withdrew_on ~ "before",
      hold_began <= last_withdrew_on ~ "during",
      TRUE ~ "after"))
  held_groups <- setdiff(CEDAR_HOLD_GROUPS, "none")
  timing <- tidyr::crossing(group = held_groups, when = names(CEDAR_HOLD_WITHDRAWAL_TIMING)) %>%
    dplyr::left_join(dplyr::count(held, group, when, name = "students"), by = c("group", "when")) %>%
    dplyr::mutate(students = dplyr::coalesce(students, 0L),
                  group = factor(group, levels = CEDAR_HOLD_GROUPS),
                  when = factor(when, levels = names(CEDAR_HOLD_WITHDRAWAL_TIMING))) %>%
    dplyr::arrange(group, when)
  list(timing = timing,
       dated = placed %>%
         dplyr::summarize(students = dplyr::n(), dated = sum(!is.na(first_withdrew_on)), .by = term) %>%
         dplyr::arrange(term))
}

#' Do students with a registration-stopping hold come back less often?
#'
#' @param student_terms `cedar_student_terms`.
#' @param holds cedar_holds (thin_cedar_holds() is enough), with its pulls.
#' @param codes The hold-code file as validate_hold_codes() returns it.
#' @param terms `cedar_terms`, with `registration_opens`.
#' @param degrees `cedar_degrees`: a student who finished before the next
#'   term is left out (holds_next_term_population()).
#' @param programs `cedar_programs` or NULL: the transfer credit in each
#'   student's credits entering (build_credit_timeline()); NULL counts credits
#'   attempted here only, and the result says so.
#' @param withdrew_on withdrawal_dates() of the class list the student-terms
#'   were built on (`student_id`, `term`, `first_withdrew_on`,
#'   `last_withdrew_on`), or NULL: the days each student withdrew, which a
#'   hold's first day is set against for those who withdrew from every
#'   course. NULL leaves `withdrew_timing` and `withdrew_dated` out.
#' @param opt `level` (required, a student level code); `terms` (the terms to
#'   read; default every one that qualifies); `min_band_n` (the fewest
#'   students with no hold a GPA × credit cell needs to supply a rate, default
#'   20); `data_edges` (required, cedar_data_edges(): the degree edge, and
#'   recorded on the result).
#' @return A list: `overall` and `by_term` (`group`, `students`, `returned`,
#'   `return_pct`, by term and with its `term_type` for `by_term`); `trend`
#'   (compute_rate_trend() of each group's return rate within each term
#'   type, over the terms it has students); `withdrew_all` (the same as
#'   `overall` for the students who withdrew from every course);
#'   `withdrew_timing` (for those students with a hold: `group`, `when`, a
#'   name of CEDAR_HOLD_WITHDRAWAL_TIMING, and `students`, every pair
#'   present; the hold is the earliest of those that put the student in the
#'   group) and `withdrew_dated` (`term`, `students` who withdrew from every
#'   course, `dated`, those whose withdrawals all carry a date), both NULL
#'   without `withdrew_on`; `by_code`
#'   (`hold_code`, `blocks_registration`, `kind`, `status`, `students`,
#'   `returned`, `return_pct`); `by_office` (`origin_office_code`,
#'   `origin_office`, NA for a hold placed with no office recorded; `group`,
#'   the first group the office's holds in force meet for the student;
#'   `codes`, those holds' codes; `students`, `returned`, `return_pct`; a
#'   student with holds from two offices is under each); `bands` (`cells`, every GPA × credit cell's groups;
#'   `blocking` and `not_blocking`, each standardize_rate() against no hold;
#'   `by_term`, the same comparison within each term: `term`, `term_type`,
#'   `group` (blocking or not_blocking), `students` (in cells with enough
#'   students with no hold that term), `left_out` (the group's others that
#'   term), `returned`, `return_pct`, `expected_pct` and `gap`, the two rates
#'   apart, in points (NA where no student is covered);
#'   `n_left_out`, the student-terms whose running totals cannot be rebuilt);
#'   `population` (holds_next_term_population()'s `left_out`, `opens` and
#'   `level`, and `n_counted`, `n_withdrew_all`); `transfer_credit` (whether
#'   credits include transfer); `edge` (the settled edge returns are judged
#'   to, when `data_edges` was given).
get_holds_return <- function(student_terms, holds, codes, terms, degrees, programs = NULL, withdrew_on = NULL,
                             opt = list()) {
  min_band_n <- opt$min_band_n %||% 20L
  pop <- holds_next_term_population(student_terms, holds, codes, terms, degrees, opt)
  main <- dplyr::filter(pop$rows, !withdrew_all)
  apart <- dplyr::filter(pop$rows, withdrew_all)
  withdrew <- if (!is.null(withdrew_on)) .holds_withdrew_timing(apart, pop$in_force, withdrew_on)

  by_code <- pop$in_force %>%
    dplyr::semi_join(main, by = c("student_id", "term")) %>%
    dplyr::distinct(student_id, term, hold_code, blocks_registration, kind, status) %>%
    dplyr::inner_join(dplyr::select(main, student_id, term, returned), by = c("student_id", "term")) %>%
    dplyr::summarize(students = dplyr::n(), returned = sum(returned),
                     .by = c(hold_code, blocks_registration, kind, status)) %>%
    dplyr::mutate(return_pct = 100 * returned / students) %>%
    dplyr::arrange(dplyr::desc(students), hold_code)

  # Each office's holds for each student-term, ranked as a student's are: the
  # office's group is the first its holds meet, and its codes are those holds'.
  office_keys <- c("student_id", "term", "origin_office_code", "origin_office")
  office_top <- pop$in_force %>%
    dplyr::semi_join(main, by = c("student_id", "term")) %>%
    dplyr::mutate(rank = match(hold_group, CEDAR_HOLD_GROUPS)) %>%
    dplyr::filter(rank == min(rank), .by = dplyr::all_of(office_keys))
  office_codes <- office_top %>%
    dplyr::summarize(codes = paste(sort(unique(hold_code)), collapse = ", "),
                     .by = c(origin_office_code, origin_office, hold_group))
  by_office <- office_top %>%
    dplyr::distinct(dplyr::across(dplyr::all_of(c(office_keys, "hold_group")))) %>%
    dplyr::inner_join(dplyr::select(main, student_id, term, returned), by = c("student_id", "term")) %>%
    dplyr::summarize(students = dplyr::n(), returned = sum(returned),
                     .by = c(origin_office_code, origin_office, hold_group)) %>%
    dplyr::left_join(office_codes, by = c("origin_office_code", "origin_office", "hold_group")) %>%
    dplyr::transmute(origin_office_code, origin_office,
                     group = factor(hold_group, levels = CEDAR_HOLD_GROUPS), codes,
                     students, returned, return_pct = 100 * returned / students) %>%
    dplyr::arrange(dplyr::desc(students), origin_office, group)

  # Each term's rates, and each group's trend within a term type.
  by_term <- add_term_type_col(.holds_return_rates(main, "term"), "term")
  trend <- by_term %>%
    dplyr::filter(students > 0L) %>%
    dplyr::transmute(term_type, group, term, k = returned, n = students) %>%
    compute_rate_trend(c("term_type", "group"))

  # GPA and credits entering the term, for the bands.
  ids <- unique(main$student_id)
  credits <- build_credit_timeline(student_terms, programs, opt = list(student_ids = ids)) %>%
    dplyr::transmute(student_id, term = as.integer(term), total_credits_entering, timeline_valid)
  # The GPA walking into the term: the latest graded term at or before it
  # (attach_gpa_position()), so a term with no graded hours is still placed.
  placed <- main %>%
    attach_gpa_position(build_gpa_timeline(student_terms, opt = list(student_ids = ids))) %>%
    dplyr::select(-timeline_valid) %>%
    dplyr::left_join(credits, by = c("student_id", "term"))
  valid <- placed$timeline_valid %in% TRUE
  placed <- placed[valid, ]
  band <- rep(HOLDS_NO_GPA_BAND, nrow(placed))
  known <- !is.na(placed$gpa_entering)
  band[known] <- as.character(entering_gpa_band(placed$gpa_entering[known]))
  placed <- dplyr::mutate(placed,
                          gpa_band = factor(band, levels = c(CEDAR_ENTERING_GPA_BANDS, HOLDS_NO_GPA_BAND)),
                          credit_band = entering_credit_band(total_credits_entering))
  cells <- placed %>%
    dplyr::summarize(n = dplyr::n(), n_events = sum(returned), .by = c(gpa_band, credit_band, group)) %>%
    dplyr::arrange(gpa_band, credit_band, group)
  keys <- c("gpa_band", "credit_band")

  cedar_debug(sprintf("[holds-return.R] %d student-terms counted, %d withdrew from every course, %d out of the bands",
                      nrow(main), nrow(apart), sum(!valid)))
  list(
    overall = .holds_return_rates(main),
    by_term = by_term,
    trend = trend,
    withdrew_all = .holds_return_rates(apart),
    withdrew_timing = withdrew$timing,
    withdrew_dated = withdrew$dated,
    by_code = by_code,
    by_office = by_office,
    bands = list(cells = cells,
                 blocking = standardize_rate(cells, keys, "blocking", "none", min_band_n),
                 not_blocking = standardize_rate(cells, keys, "not_blocking", "none", min_band_n),
                 by_term = .holds_bands_by_term(placed, keys, min_band_n),
                 n_left_out = sum(!valid)),
    population = list(left_out = pop$left_out, terms_not_read = pop$terms_not_read, opens = pop$opens,
                      level = pop$level,
                      n_counted = nrow(main), n_withdrew_all = nrow(apart)),
    transfer_credit = !is.null(programs),
    edge = if (!is.null(opt$data_edges)) opt$data_edges[["last_enrolled_complete"]] else NULL
  )
}
