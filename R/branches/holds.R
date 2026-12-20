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
#
# holds_next_term_population() is the core the holds-and-leaving cones read
# (cones/holds-return.R, cones/holds-clearing.R, cones/holds-late-outcomes.R):
# the students who could come back the next regular term, and what stood
# between each and registering on the day that term's registration opened.
# It lives here so the cones cannot disagree on who is counted or what was in
# force. holds_returning_registrations() is the same for the students who
# came back: who they are and when each first registered.
#
# Exported functions:
#   thin_cedar_holds(holds)            the columns the app keeps
#   hold_code_summary(holds, codes)    one row per code in the data or the file
#   holds_coverage(holds)              what the pulls cover
#   hold_group_each(blocks, kind, status)
#                                      each hold's own group
#   holds_next_term_population(student_terms, holds, codes, terms, degrees, opt)
#                                      who could come back, and the holds in
#                                      force when registration opened
#   holds_returning_registrations(pop, registered_on)
#                                      who came back, and when each registered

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

# The reasons a student-term at the level is not counted, in the order they
# are applied; each row is counted under the first that applies.
CEDAR_HOLDS_LEFT_OUT <- c(
  degree = "were awarded a degree that term",
  finished = "finished a degree the next summer, or had applied to in a summer whose degrees are not recorded yet",
  not_observable = "were enrolled in a term whose next term is not complete in our records yet",
  no_opening = "were enrolled in a term whose next term's records have no registration dates, so we do not know the day registration opened",
  not_pulled = "were enrolled in a term whose holds report was downloaded before registration opened")

# Why a whole term is not read, in a few words: the reason that left out most
# of its students (holds_next_term_population()'s `terms_not_read`), as a
# scope bar and a method note give it after the terms it applies to.
CEDAR_HOLDS_TERM_NOT_READ <- c(
  degree = "every student was awarded a degree",
  finished = "every student finished a degree before the next term",
  not_observable = "the next term is not complete in our records yet",
  no_opening = "the next term's records have no registration dates",
  not_pulled = "the holds report was downloaded before registration opened")

#' Each hold's own group: the first of CEDAR_HOLD_GROUPS (other than none)
#' it meets
#'
#' A student-term's group, or an office's for it, is the first group any of
#' its holds meets, so one rule ranks both.
#'
#' @param blocks The file's `blocks_registration` (NA: not decided).
#' @param kind The file's `kind`.
#' @param status "decided", "undecided" or "not_in_file".
#' @return Character vector: "blocking" (stops registering and is not a
#'   step), "undecided" (the file has not decided it or does not list it),
#'   "step" or "not_blocking".
hold_group_each <- function(blocks, kind, status) {
  dplyr::case_when(blocks %in% TRUE & !kind %in% "step" ~ "blocking",
                   status != "decided" ~ "undecided",
                   blocks %in% TRUE ~ "step",
                   TRUE ~ "not_blocking")
}

#' Who could come back next term, and what stood in their way when its
#' registration opened
#'
#' A student-term counts when the student was enrolled (cedar_student_terms'
#' one definition) at `opt$level` in a Fall or Spring, was awarded no degree
#' that term or before the next regular term (a spring student awarded one in
#' the summer finished, and did not leave: between_term_finishers(), as the
#' return rates read it; ISSUES I142), and their return to the next regular term can be judged
#' (`return_observable`: the next term is settled and has a class list). The
#' next term's registration must have an opening day (`cedar_terms`'
#' `registration_opens`), and the term's own holds pull must be dated on or
#' after that day: a student with no hold is in no pull, so their having none
#' is known only from a pull made after the day. Every other student-term at
#' the level is counted under the first reason in CEDAR_HOLDS_LEFT_OUT.
#'
#' A hold was in force on the opening day when it had begun by that day (and
#' by the day it was pulled) and had not ended before it: an end on the
#' opening day itself counts as in force that morning. Holds are read as each
#' student's latest pull lists them. A pull lists holds begun in the ten
#' years before it, so an older hold still open is not seen.
#'
#' Each student-term gets one group, the first of CEDAR_HOLD_GROUPS that
#' applies: a hold the file says stops registering and is not a step; a hold
#' whose code the file has not decided or does not list; a step that stops
#' registering (advisement, orientation); holds the file says do not stop
#' registering; none. `withdrew_all` marks a term whose every course was a
#' late withdrawal: such a student left during the term, and a hold on them
#' can follow from the withdrawal (money owed back) as well as come before
#' it, so readers keep them apart.
#'
#' @param student_terms `cedar_student_terms`.
#' @param holds cedar_holds (thin_cedar_holds() is enough), with its pulls.
#' @param codes The hold-code file as validate_hold_codes() returns it.
#' @param terms `cedar_terms`, with `registration_opens`.
#' @param degrees `cedar_degrees`, for the students who finished before the
#'   next regular term.
#' @param opt `level` (required: a student level code, as student_levels.csv
#'   names them); `data_edges` (required: its `last_degree` says how far
#'   degrees are posted); `terms`, the term codes to read (default every term
#'   that qualifies); `college`, college codes: only the student-terms whose
#'   main major that term (`primary_college_code`, attached at load) is in
#'   one of them are read, every count and reason left out among them
#'   (default every college). Coming back is still to any college.
#' @return A list: `rows`, one row per student-term counted (`student_id`,
#'   `term`, `next_term`, `opens`, `returned`, `withdrew_all`, `group`);
#'   `in_force`, one row per hold in force for a counted student-term
#'   (`student_id`, `term`, `hold_code`, `origin_office_code`,
#'   `origin_office`, `hold_from_date`, `hold_to_date`, `open_ended`,
#'   `blocks_registration`, `kind`, `status`, and `hold_group`, the hold's
#'   own group, hold_group_each()); `left_out`, one
#'   row per reason (`reason`, `label`, `n`); `terms_not_read`, each term at
#'   the level none of whose students was counted (`term`, `reason`, the
#'   reason that left out most of them); `opens`, the opening day used for
#'   each term read (`term`, `next_term`, `opens`, `pulled_on`); `level`.
holds_next_term_population <- function(student_terms, holds, codes, terms, degrees, opt = list()) {
  level <- opt$level
  if (is.null(level) || length(level) != 1L) {
    stop("[holds.R] holds_next_term_population() needs opt$level, one student level code.", call. = FALSE)
  }
  degree_edge <- opt$data_edges[["last_degree"]]
  if (is.null(degrees) || is.null(degree_edge)) {
    stop("[holds.R] holds_next_term_population() needs cedar_degrees and opt$data_edges' degree edge ",
         "(last_degree): a student who finished a degree before the next term did not leave (ISSUES I142).",
         call. = FALSE)
  }
  need_st <- c("student_id", "term", "enrolled", "student_level", "degree_awarded", "return_observable",
               "returned_next_regular_term", "next_regular_term", "registered_courses",
               if (!is.null(opt$college)) "primary_college_code")
  missing <- setdiff(need_st, names(student_terms))
  if (length(missing)) {
    stop("[holds.R] holds_next_term_population() needs cedar_student_terms column(s): ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  missing <- setdiff(c("term", "is_regular", "registration_opens"), names(terms))
  if (length(missing)) {
    stop("[holds.R] holds_next_term_population() needs cedar_terms column(s): ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  if (!all(c("hold_code", "blocks_registration", "kind") %in% names(codes))) {
    stop("[holds.R] holds_next_term_population() needs the validated hold-code file (validate_hold_codes()).",
         call. = FALSE)
  }
  pulls <- .holds_need(holds, c("student_id", "hold_code", "origin_office_code", "origin_office", "hold_from_date",
                                "hold_to_date", "open_ended", "as_of_date", "in_latest_pull"),
                       "holds_next_term_population")

  regular <- as.integer(terms$term[terms$is_regular %in% TRUE])
  at_level <- student_terms %>%
    dplyr::filter(enrolled %in% TRUE, student_level == level, as.integer(term) %in% regular)
  if (!is.null(opt$college)) at_level <- dplyr::filter(at_level, primary_college_code %in% opt$college)
  at_level <- at_level %>%
    dplyr::transmute(student_id, term = as.integer(term), next_term = as.integer(next_regular_term),
                     degree_awarded, return_observable, returned = returned_next_regular_term,
                     withdrew_all = registered_courses %in% 0L)
  if (!is.null(opt$terms)) at_level <- dplyr::filter(at_level, term %in% as.integer(opt$terms))
  finished <- between_term_finishers(dplyr::select(at_level, student_id, term), degrees, degree_edge)
  at_level$finished <- paste(at_level$student_id, at_level$term) %in% paste(finished$student_id, finished$term)

  opens <- dplyr::transmute(terms, next_term = as.integer(term), opens = registration_opens)
  pulled <- dplyr::transmute(tibble::as_tibble(pulls), term = as.integer(pull_term), pulled_on = as.Date(as_of_date))
  at_level <- at_level %>%
    dplyr::left_join(opens, by = "next_term") %>%
    dplyr::left_join(pulled, by = "term") %>%
    dplyr::mutate(reason = dplyr::case_when(
      degree_awarded %in% TRUE ~ "degree",
      finished ~ "finished",
      !return_observable %in% TRUE ~ "not_observable",
      is.na(opens) ~ "no_opening",
      is.na(pulled_on) | pulled_on < opens ~ "not_pulled",
      TRUE ~ NA_character_))
  left_out <- tibble::tibble(reason = names(CEDAR_HOLDS_LEFT_OUT), label = unname(CEDAR_HOLDS_LEFT_OUT)) %>%
    dplyr::left_join(dplyr::count(dplyr::filter(at_level, !is.na(reason)), reason), by = "reason") %>%
    dplyr::mutate(n = dplyr::coalesce(n, 0L))
  rows <- dplyr::filter(at_level, is.na(reason))
  # A term none of whose students were counted, under the reason that left out
  # most of them: the opening day and the pull belong to the term, so a term
  # without either is not read at all.
  terms_not_read <- at_level %>%
    dplyr::filter(!term %in% rows$term) %>%
    dplyr::count(term, reason) %>%
    dplyr::arrange(term, dplyr::desc(n), match(reason, names(CEDAR_HOLDS_LEFT_OUT))) %>%
    dplyr::distinct(term, .keep_all = TRUE) %>%
    dplyr::select(term, reason)
  if (anyNA(rows$returned)) {
    stop("[holds.R] holds_next_term_population(): a return marked observable has no answer; ",
         "rebuild cedar_student_terms.", call. = FALSE)
  }

  file <- dplyr::transmute(codes, hold_code, blocks_registration, kind)
  in_force <- holds %>%
    dplyr::filter(in_latest_pull) %>%
    dplyr::select(student_id, hold_code, origin_office_code, origin_office, hold_from_date, hold_to_date,
                  open_ended, as_of_date) %>%
    dplyr::inner_join(dplyr::select(rows, student_id, term, opens), by = "student_id",
                      relationship = "many-to-many") %>%
    dplyr::filter(hold_from_date <= opens, hold_from_date <= as_of_date,
                  open_ended | hold_to_date >= opens) %>%
    dplyr::left_join(file, by = "hold_code") %>%
    dplyr::mutate(status = dplyr::case_when(!hold_code %in% file$hold_code ~ "not_in_file",
                                            is.na(blocks_registration) ~ "undecided",
                                            TRUE ~ "decided")) %>%
    dplyr::select(student_id, term, hold_code, origin_office_code, origin_office, hold_from_date, hold_to_date,
                  open_ended, blocks_registration, kind, status)

  in_force <- dplyr::mutate(in_force, hold_group = hold_group_each(blocks_registration, kind, status))
  groups <- in_force %>%
    dplyr::summarize(group = CEDAR_HOLD_GROUPS[min(match(hold_group, CEDAR_HOLD_GROUPS))],
                     .by = c(student_id, term))
  rows <- rows %>%
    dplyr::left_join(groups, by = c("student_id", "term")) %>%
    dplyr::mutate(group = factor(dplyr::coalesce(group, "none"), levels = CEDAR_HOLD_GROUPS)) %>%
    dplyr::select(student_id, term, next_term, opens, returned, withdrew_all, group) %>%
    dplyr::arrange(term, student_id)

  list(rows = rows, in_force = in_force, left_out = left_out, terms_not_read = terms_not_read,
       opens = dplyr::distinct(rows, term, next_term, opens) %>%
         dplyr::left_join(pulled, by = "term") %>%
         dplyr::arrange(term),
       level = level)
}

#' The students who came back, with when each first registered
#'
#' @param pop holds_next_term_population() output.
#' @param registered_on first_registration_dates() of the class list with
#'   `section_starts`: each student's first registration day for each term
#'   and the day their first class began (`student_id`, `term`,
#'   `first_registered_on`, `first_class_on`).
#' @return `pop$rows` for the students who came back the next regular term
#'   and had not withdrawn from every course, with `first_registered_on` and
#'   `first_class_on` for the next term (NA with no dated registered row) and
#'   `timing`, the first registration's band (registration_timing_band()).
holds_returning_registrations <- function(pop, registered_on) {
  missing <- setdiff(c("student_id", "term", "first_registered_on", "first_class_on"), names(registered_on))
  if (length(missing)) {
    stop("[holds.R] holds_returning_registrations(): registered_on needs column(s): ",
         paste(missing, collapse = ", "),
         ". Build it with first_registration_dates(students, terms, section_starts).", call. = FALSE)
  }
  pop$rows %>%
    dplyr::filter(returned, !withdrew_all) %>%
    dplyr::left_join(dplyr::transmute(registered_on, student_id, next_term = as.integer(term),
                                      first_registered_on, first_class_on),
                     by = c("student_id", "next_term")) %>%
    dplyr::mutate(timing = registration_timing_band(first_registered_on, opens, first_class_on))
}
