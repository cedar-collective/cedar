# holds-leaving.R — Bird's Eye > Holds: holds and coming back
#
# The payload the At a Glance, At Registration and Holds and Leaving tabs
# draw, and its text preview: get_holds_return() (cones/holds-return.R),
# get_hold_clearing() (cones/holds-clearing.R) and
# get_late_registration_outcomes() (cones/holds-late-outcomes.R) over the one
# population holds_next_term_population() defines (branches/holds.R), with
# each student's first registration day, the day their first class began and
# the days they withdrew read off the class list and the sections' start
# dates (first_registration_dates(), withdrawal_dates(),
# branches/registration-dates.R).
#
# The question is whether students with a hold that stops registering, in
# force on the day the next term's registration opened, come back less often;
# when those who come back register, and when the hold ended; and whether
# registering late goes with more D, F and W grades that term. Each answer is
# a difference between groups, never a cause: format_holds_leaving() says so
# in its last line, as the page will.
#
# At a Glance watches three of those answers one term at a time
# (build_holds_glance()): how many students a hold stood in front of on the
# opening day, how much more often they then registered late, and how much
# less often they came back than students alike with no hold. Each is read
# off the cones' per-term rows, with its trend; none is counted again here.
#
# Exported functions:
#   build_holds_leaving(student_terms, holds, codes, terms, registrations, programs,
#                       sections, attempts, opt)
#   build_holds_glance(ret, clearing)
#   format_holds_leaving(payload)
#   holds_terms_not_read_text(terms_not_read)

#' The holds-and-coming-back payload
#'
#' @param student_terms `cedar_student_terms`.
#' @param holds cedar_holds (thin_cedar_holds() is enough), with its pulls.
#' @param codes The hold-code file as validate_hold_codes() returns it.
#' @param terms `cedar_terms`, with `registration_opens`.
#' @param degrees `cedar_degrees`: who finished before the next term.
#' @param registrations `cedar_registrations`: each student's first
#'   registration day for the next term, and the days they withdrew.
#' @param programs `cedar_programs` or NULL (transfer credit in the bands).
#' @param sections `cedar_sections`: each section's start date, for the day
#'   a student's first class began.
#' @param attempts `cedar_attempts`: the next term's grades.
#' @param opt `level` (default the first level of student_levels.csv);
#'   `college` (college codes: the students whose main major that term is in
#'   one, holds_next_term_population(); default every college); `terms`,
#'   `min_band_n` and `data_edges`, as get_holds_return() (the edges are
#'   required: the grades are read to the graded edge); `min_n`, as
#'   get_late_registration_outcomes().
#' @return A list: `level`, `college` (NULL for every college), `return` (get_holds_return()), `clearing`
#'   (get_hold_clearing()), `late` (get_late_registration_outcomes()),
#'   `glance` (build_holds_glance() of the first two),
#'   `names` (each code the file lists and its name, `hold_code` and `hold`).
build_holds_leaving <- function(student_terms, holds, codes, terms, degrees, registrations, programs = NULL,
                                sections, attempts, opt = list()) {
  if (is.null(holds)) {
    stop("[holds-leaving.R] build_holds_leaving() needs cedar_holds; the Student Holds report has not been loaded.",
         call. = FALSE)
  }
  opt$level <- opt$level %||% names(CEDAR_STUDENT_LEVEL_LABELS)[[1]]
  regular <- terms$term[terms$is_regular %in% TRUE]
  registered_on <- first_registration_dates(registrations, terms = regular, section_starts = sections)
  ret <- get_holds_return(student_terms, holds, codes, terms, degrees, programs,
                          withdrew_on = withdrawal_dates(registrations, terms = regular), opt = opt)
  clearing <- get_hold_clearing(student_terms, holds, codes, terms, degrees, registered_on, opt)
  list(level = opt$level,
       college = opt$college,
       return = ret,
       clearing = clearing,
       late = get_late_registration_outcomes(student_terms, holds, codes, terms, degrees, registered_on, attempts, opt),
       glance = build_holds_glance(ret, clearing),
       names = tibble::tibble(hold_code = codes$hold_code, hold = codes$hold))
}

# The three figures At a Glance watches, in the page's order.
HOLDS_GLANCE_TOPICS <- c("held", "late", "back")

#' The figures At a Glance watches, term by term
#'
#' Three topics, each a few lines of one rate a term, read one term type at
#' a time:
#'   held  of the term's students who could come back, the share with a hold
#'         that stops registering, and with only a step, in force the day
#'         the next term's registration opened (get_holds_return()'s
#'         `by_term`)
#'   late  of those who came back with a registration date, the share who
#'         first registered late (CEDAR_REGISTRATION_LATE): with a hold that
#'         stops registering and with only a step, set against no hold
#'         (get_hold_clearing()'s `registered_by_term`)
#'   back  how often students with a hold that stops registering came back,
#'         set against students alike in GPA and credits with no hold that
#'         term (get_holds_return()'s `bands$by_term`)
#'
#' A gap is the first line less the line it is set against, in points. How
#' far chance moves it is the two rates' binomial error at each line's rate
#' over the term type's terms; the students-alike rate is taken as given, so
#' the scatter of the terms around the fitted line guards the verdict
#' (compute_rate_trend()).
#'
#' @param ret get_holds_return() output.
#' @param clearing get_hold_clearing() output.
#' @return A list: `lines` (`topic`, `term_type`, `line`, `term`, `k`, `n`
#'   (both NA on the students-alike line, a weighted rate), `pct`,
#'   `reference`, TRUE on the line the others are set against; a term with
#'   no student on a line is not a row); `gaps` (`topic` "late" or "back",
#'   `term_type`, `term`, `pct`, `reference_pct` and `gap`, in points: the
#'   terms where both rates are known; `chance`, how far chance alone could
#'   move the gap, two standard errors, from the two lines' counts for "late"
#'   and the gap's own standard error among students alike for "back", and
#'   `beyond`, the gap is larger); `trend` (compute_rate_trend() within
#'   `topic`, `term_type` and `line`, for each line that counts students,
#'   with `verdict`, trend_verdict()).
build_holds_glance <- function(ret, clearing) {
  held <- ret$by_term %>%
    dplyr::mutate(n = sum(students), .by = term) %>%
    dplyr::filter(as.character(group) %in% c("blocking", "step"), n > 0L) %>%
    dplyr::transmute(topic = "held", term_type, line = as.character(group), term, k = students, n,
                     pct = 100 * k / n, reference = FALSE)
  late <- clearing$registered_by_term %>%
    dplyr::filter(as.character(group) %in% c("blocking", "step", "none"), dated > 0L) %>%
    dplyr::transmute(topic = "late", term_type, line = as.character(group), term, k = late, n = dated,
                     pct = late_pct, reference = line == "none")
  alike <- dplyr::filter(ret$bands$by_term, group == "blocking", students > 0L)
  back <- dplyr::bind_rows(
    dplyr::transmute(alike, topic = "back", term_type, line = "blocking", term, k = returned, n = students,
                     pct = return_pct, reference = FALSE),
    dplyr::transmute(alike, topic = "back", term_type, line = "alike", term, k = NA_integer_, n = NA_integer_,
                     pct = expected_pct, reference = TRUE))
  lines <- dplyr::bind_rows(held, late, back) %>%
    dplyr::arrange(match(topic, HOLDS_GLANCE_TOPICS), term_type, line, term)

  # A gap is the first line's rate less the rate it is set against, in the
  # terms where both are known.
  late_gaps <- dplyr::inner_join(
    dplyr::select(late[late$line == "blocking", , drop = FALSE], term_type, term, pct, k, n),
    dplyr::select(late[late$line == "none", , drop = FALSE], term, reference_pct = pct, k_ref = k, n_ref = n),
    by = "term") %>%
    dplyr::mutate(.chance = rate_gap_chance(k, n, k_ref, n_ref)) %>%
    dplyr::transmute(topic = "late", term_type, term, pct, reference_pct, gap = pct - reference_pct,
                     chance = .chance$chance, beyond = .chance$beyond)
  back_gaps <- back[!back$reference, , drop = FALSE] %>%
    dplyr::inner_join(dplyr::select(alike, term, reference_pct = expected_pct, se), by = "term") %>%
    dplyr::transmute(topic = "back", term_type, term, pct, reference_pct, gap = pct - reference_pct,
                     chance = 2 * se, beyond = abs(gap) > chance)
  gaps <- dplyr::bind_rows(late_gaps, back_gaps) %>% dplyr::arrange(match(topic, HOLDS_GLANCE_TOPICS), term)

  keys <- c("topic", "term_type", "line")
  trend <- lines %>%
    dplyr::filter(!is.na(k)) %>%
    dplyr::select(dplyr::all_of(keys), term, k, n) %>%
    compute_rate_trend(keys) %>%
    dplyr::mutate(verdict = trend_verdict(direction, resid_sd))
  list(lines = lines, gaps = gaps, trend = trend)
}

#' The terms not read, set together by why, as one phrase
#'
#' Terms that share a reason are listed together and the reason given once,
#' so five terms with one cause read as one cause, not five.
#'
#' @param terms_not_read holds_next_term_population()'s `terms_not_read`.
#' @return "Fall 2023, Fall 2024 (the next term's records have no registration dates);
#'   Fall 2026 (...)", the reasons in the order of their first term.
holds_terms_not_read_text <- function(terms_not_read) {
  unknown <- setdiff(terms_not_read$reason, names(CEDAR_HOLDS_TERM_NOT_READ))
  if (length(unknown) > 0L) {
    stop("[holds-leaving.R] holds_terms_not_read_text(): no words for reason(s): ",
         paste(unknown, collapse = ", "), call. = FALSE)
  }
  terms_not_read <- terms_not_read[order(terms_not_read$term), , drop = FALSE]
  reasons <- unique(terms_not_read$reason)
  paste0(vapply(reasons, function(reason) {
    paste0(paste(fmt_term(terms_not_read$term[terms_not_read$reason == reason]), collapse = ", "),
           " (", CEDAR_HOLDS_TERM_NOT_READ[[reason]], ")")
  }, character(1)), collapse = "; ")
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
  points <- function(x) ifelse(is.na(x), dash, sprintf("%+.1f", x))
  # holds_band_rows(): each cell's students and rate, group by group.
  band_table <- function(b) {
    if (nrow(b) == 0L) return("  No cell holds a student.")
    w <- c(40, 9, 8, 9, 8, 7, 9, 8, 7)
    c(paste0("  A rate needs ", attr(b, "min_n"), " of the group's students in the cell."),
      row("", "No hold", "Back", "Stops", "Back", "Gap", "Other", "Back", "Gap", widths = w),
      row(b$cell, fmt_count(b$none_n), pct(b$none_pct), fmt_count(b$blocking_n), pct(b$blocking_pct),
          points(b$blocking_gap), fmt_count(b$not_blocking_n), pct(b$not_blocking_pct),
          points(b$not_blocking_gap), widths = w))
  }
  stops <- function(status, blocks) {
    ifelse(status == "not_in_file", "not in file", ifelse(is.na(blocks), "undecided", ifelse(blocks, "yes", "no")))
  }
  kind <- function(k) ifelse(is.na(k), dash, k)
  # holds_withdrew_rows(): each held group's students by when the hold began.
  withdrew_lines <- function(w, dated) {
    w <- w[as.character(w$group) != "none", , drop = FALSE]
    labels <- unname(CEDAR_HOLD_WITHDRAWAL_TIMING)
    widths <- c(42, 22, 18, 21, 22)
    c(paste0("  Withdrawals dated: ", fmt_count(sum(dated$dated)), " of ", fmt_count(sum(dated$students)),
             " student-terms. Shares are of the group's students with a dated withdrawal."),
      row("", labels[[1]], labels[[2]], labels[[3]], labels[[4]], widths = widths),
      row(group_label(w$group), w$before, w$during, w$after, fmt_count(w$undated), widths = widths))
  }
  opens <- pop$opens
  left <- pop$left_out
  late <- payload$late
  timing <- dplyr::summarize(cl$timing, students = sum(students), .by = c(group, band))
  # Two counts to a row, one per held group, in the bands' order.
  held_rows <- function(counts, band_col, labels) {
    of <- function(g) counts$students[match(paste(g, names(labels)), paste(counts$group, counts[[band_col]]))]
    c(row("", "Stops", "Step", widths = c(52, 9, 9)),
      row(unname(labels), fmt_count(of("blocking")), fmt_count(of("step")), widths = c(52, 9, 9)))
  }
  registered <- holds_registered_rows(payload)
  followed <- holds_followed_rows(payload)
  with_share <- function(k, share) paste0(fmt_count(k), " ", pct(share))
  timing_label <- function(x) unname(CEDAR_REGISTRATION_TIMING[as.character(x)])
  late_lines <- function(band) {
    rows <- holds_late_rows(payload, band)
    w <- c(20, 50, 9, 9, 8, 6)
    c(paste0("  ", names(holds_late_gpa_choices())[match(band, holds_late_gpa_choices())], ":"),
      row("", "First registered", "Students", "Courses", "DFW", "GPA", widths = w, left = 2L),
      row(unname(CEDAR_HOLD_GROUP_SHORT[as.character(rows$group)]), rows$when, fmt_count(rows$students),
          fmt_count(rows$attempts), pct(rows$dfw_pct),
          ifelse(is.na(rows$gpa_mean), dash, sprintf("%.2f", rows$gpa_mean)), widths = w, left = 2L))
  }
  # holds_glance_table(): each topic's terms, and the one figure its row finds.
  glance_lines <- function(term_type) {
    unlist(lapply(HOLDS_GLANCE_TOPICS, function(topic) {
      t <- holds_glance_table(payload, topic, term_type)
      keys <- names(HOLDS_GLANCE_LINES[[topic]])
      heads <- c(blocking = "Stops", step = "Step", none = "No hold", alike = "Alike")[keys]
      found <- holds_glance_takeaway(payload, topic, term_type)
      widths <- c(14, rep(24, length(keys)), if (topic != "held") c(22, 8))
      c(paste0("  ", unname(HOLDS_LEAVING_TERM_TYPES[[term_type]]), ", ", HOLDS_GLANCE_COUNTED[[topic]], ":",
               if (!is.null(found)) paste0(" ", paste(c(found$figure, found$unit), collapse = " "), ". ", found$reading,
                                           " (", paste(found$parts$value, found$parts$label, collapse = "; "), ")",
                                           if (!is.null(found$chance)) paste0(". ", found$chance))),
        do.call(row, c(list("Term"), as.list(unname(heads)), if (topic != "held") list("Gap", "\u00b1"),
                       list(widths = widths))),
        do.call(row, c(list(t$term), lapply(keys, function(k) t[[k]]), if (topic != "held") list(t$gap, t$chance),
                       list(widths = widths))))
    }))
  }
  c(
    paste0("# Holds and coming back: ", level_label, " students"),
    paste0("Terms read: ", paste(fmt_term(opens$term), collapse = ", "), "."),
    if (nrow(pop$terms_not_read) > 0L) paste0("Terms not read: ", holds_terms_not_read_text(pop$terms_not_read), "."),
    paste0("The next term's registration opened: ",
           paste0(fmt_term(opens$next_term), " on ", format(opens$opens, "%Y-%m-%d"), collapse = "; "), "."),
    paste0("Counted: ", fmt_count(pop$n_counted), " student-terms that could come back the next term."),
    paste0("Kept out of every other number, and counted on their own below: ", fmt_count(pop$n_withdrew_all),
           " who withdrew from every course that term."),
    "Left out:",
    paste0("  ", stringr::str_pad(fmt_count(left$n), 9), "  ", left$label),
    if (!is.null(r$edge)) paste0("Returns judged through ", fmt_term(r$edge), ", the last settled term."),
    "",
    "## Came back the next term, by what stood in the way on the opening day",
    rates(r$overall),
    "",
    "## At a glance, term by term",
    unlist(lapply(holds_leaving_term_types(payload), glance_lines)),
    "",
    "## Among students alike in GPA and credits entering the term",
    band_line(group_label("blocking"), r$bands$blocking),
    band_line(group_label("not_blocking"), r$bands$not_blocking),
    paste0("  Not placed in a cell: ", fmt_count(r$bands$n_left_out), " whose running credits cannot be rebuilt",
           if (!r$transfer_credit) "; credits are those attempted here, without transfer credit" else "", "."),
    "",
    "## Cell by cell: came back, each held group beside no hold",
    band_table(holds_band_rows(payload)),
    "",
    "## Who withdrew from every course",
    rates(r$withdrew_all),
    "",
    "## Of those, when the hold began against the days they withdrew",
    withdrew_lines(holds_withdrew_rows(payload), r$withdrew_dated),
    "",
    "## Each group's trend, by term type",
    if (nrow(r$trend) == 0L) "  No group has a term to read." else c(
      row("", "Terms", "Points a year", "Trend", widths = c(58, 6, 14, 24), left = 1L),
      row(paste0(unname(HOLDS_LEAVING_TERM_TYPES[r$trend$term_type]), ": ", group_label(r$trend$group)),
          fmt_count(r$trend$n_terms), ifelse(is.na(r$trend$slope), dash, sprintf("%+.1f", r$trend$slope)),
          holds_trend_words(trend_verdict(r$trend$direction, r$trend$resid_sd)),
          widths = c(58, 6, 14, 24), left = 1L)),
    "",
    "## Came back, by the office that placed a hold in force on the opening day",
    if (nrow(r$by_office) == 0L) "  No hold was in force." else
      row(ifelse(is.na(r$by_office$origin_office), "No office recorded", r$by_office$origin_office),
          group_label(r$by_office$group), r$by_office$codes, fmt_count(r$by_office$students),
          pct(r$by_office$return_pct), widths = c(20, 42, 10, 9, 8), left = 3L),
    "",
    "## Came back, by each code in force on the opening day",
    row("Code", "Stops", "Kind", "Students", "Back", widths = c(6, 11, 12, 9, 8), left = 3L),
    row(r$by_code$hold_code, stops(r$by_code$status, r$by_code$blocks_registration), kind(r$by_code$kind),
        fmt_count(r$by_code$students), pct(r$by_code$return_pct), widths = c(6, 11, 12, 9, 8), left = 3L),
    "",
    "## When those who came back first registered",
    row("", "Back", "Dated", "First week", "Later", "Last 30 days", "After it began", "Median days",
        widths = c(42, 9, 9, 11, 9, 13, 15, 12)),
    row(group_label(registered$group), fmt_count(registered$students), fmt_count(registered$dated),
        fmt_count(registered$first_week), fmt_count(registered$before_month), fmt_count(registered$last_month),
        fmt_count(registered$after_start),
        ifelse(is.na(registered$median_days), dash, fmt_count(registered$median_days)),
        widths = c(42, 9, 9, 11, 9, 13, 15, 12)),
    "",
    "## When the hold ended, for those with a registration date",
    held_rows(cl$ended, "ended", CEDAR_HOLD_END_BANDS),
    "",
    "## Once the hold ended, those who came back registered",
    held_rows(timing, "band", CEDAR_HOLD_CLEARING_BANDS),
    "",
    "## Of each registration band, registered how long after the hold ended",
    row("", "First registered", "Students", "Within a week", "8 to 30 days", "Over 30 days", "Before it ended",
        widths = c(8, 50, 9, 14, 14, 14, 16), left = 2L),
    row(ifelse(followed$group == "blocking", "Stops", "Step"), timing_label(followed$registered),
        fmt_count(followed$students), with_share(followed$soon, followed$soon_pct),
        with_share(followed$month, followed$month_pct), with_share(followed$later, followed$later_pct),
        with_share(followed$while_on, followed$while_on_pct), widths = c(8, 50, 9, 14, 14, 14, 16), left = 2L),
    "",
    "## Registered while a code that stops registering was in force",
    row("Code", "Kind", "Back", "While on", "Share", widths = c(6, 12, 9, 9, 8), left = 2L),
    row(cl$by_code$hold_code, kind(cl$by_code$kind), fmt_count(cl$by_code$students),
        fmt_count(cl$by_code$while_in_force), pct(cl$by_code$while_in_force_pct),
        widths = c(6, 12, 9, 9, 8), left = 2L),
    "",
    "## The term they registered for: graded courses that ended in a D, F or W",
    paste0("  Read through ", fmt_term(late$edge), ", the last term with grades: ", fmt_count(late$n_students),
           " students with a registration date; ", fmt_count(late$n_not_graded),
           " more registered for a term with no grades yet; ", fmt_count(late$n_no_gpa),
           " in no GPA band. A rate needs ", late$min_n, " students."),
    unlist(lapply(levels(late$rates$gpa_band), late_lines)),
    "",
    paste0("Not a cause: students with a hold differ from students without one in ways GPA and credits do not ",
           "capture, so these differences do not say that lifting a hold would bring a student back, and ",
           "students who register late differ from those who register early in ways a GPA does not hold.")
  )
}
