# holds-return.R — Do students with a hold that stops registering, in force on
# the day the next term's registration opened, come back less often?
#
# The students are holds_next_term_population()'s (branches/holds.R): enrolled
# at one level in a Fall or Spring, no degree that term, their return to the
# next regular term judged by cedar_student_terms (`returned_next_regular_term`,
# to the settled edge), and the next term's opening day known. Each has one
# group: a hold that stops registering, a hold not yet decided, only a step
# (advisement, orientation), only holds that do not stop registering, or none.
# A student who withdrew from every course that term was already leaving, and
# a hold placed then can follow from it (a refund owed back), so they are
# counted apart (`withdrew_all`), never in the comparison.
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
#                      money from being stopped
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

HOLDS_NO_GPA_BAND <- "no GPA entering the term"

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

#' Do students with a registration-stopping hold come back less often?
#'
#' @param student_terms `cedar_student_terms`.
#' @param holds cedar_holds (thin_cedar_holds() is enough), with its pulls.
#' @param codes The hold-code file as validate_hold_codes() returns it.
#' @param terms `cedar_terms`, with `registration_opens`.
#' @param programs `cedar_programs` or NULL: the transfer credit in each
#'   student's credits entering (build_credit_timeline()); NULL counts credits
#'   attempted here only, and the result says so.
#' @param opt `level` (required, a student level code); `terms` (the terms to
#'   read; default every one that qualifies); `min_band_n` (the fewest
#'   students with no hold a GPA × credit cell needs to supply a rate, default
#'   20); `data_edges` (cedar_data_edges(), recorded on the result).
#' @return A list: `overall` and `by_term` (`group`, `students`, `returned`,
#'   `return_pct`, by term and with its `term_type` for `by_term`); `trend`
#'   (compute_rate_trend() of each group's return rate within each term
#'   type, over the terms it has students); `withdrew_all` (the same as
#'   `overall` for the students who withdrew from every course); `by_code`
#'   (`hold_code`, `blocks_registration`, `kind`, `status`, `students`,
#'   `returned`, `return_pct`); `by_office` (`origin_office_code`,
#'   `origin_office`, NA for a hold placed with no office recorded; `group`,
#'   the first group the office's holds in force meet for the student;
#'   `codes`, those holds' codes; `students`, `returned`, `return_pct`; a
#'   student with holds from two offices is under each); `bands` (`cells`, every GPA × credit cell's groups;
#'   `blocking` and `not_blocking`, each standardize_rate() against no hold;
#'   `n_left_out`, the student-terms whose running totals cannot be rebuilt);
#'   `population` (holds_next_term_population()'s `left_out`, `opens` and
#'   `level`, and `n_counted`, `n_withdrew_all`); `transfer_credit` (whether
#'   credits include transfer); `edge` (the settled edge returns are judged
#'   to, when `data_edges` was given).
get_holds_return <- function(student_terms, holds, codes, terms, programs = NULL, opt = list()) {
  min_band_n <- opt$min_band_n %||% 20L
  pop <- holds_next_term_population(student_terms, holds, codes, terms, opt)
  main <- dplyr::filter(pop$rows, !withdrew_all)
  apart <- dplyr::filter(pop$rows, withdrew_all)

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
    by_code = by_code,
    by_office = by_office,
    bands = list(cells = cells,
                 blocking = standardize_rate(cells, keys, "blocking", "none", min_band_n),
                 not_blocking = standardize_rate(cells, keys, "not_blocking", "none", min_band_n),
                 n_left_out = sum(!valid)),
    population = list(left_out = pop$left_out, terms_not_read = pop$terms_not_read, opens = pop$opens,
                      level = pop$level,
                      n_counted = nrow(main), n_withdrew_all = nrow(apart)),
    transfer_credit = !is.null(programs),
    edge = if (!is.null(opt$data_edges)) opt$data_edges[["last_enrolled_complete"]] else NULL
  )
}
