# Bird's Eye > Course Formats: what the page draws
#
# Shapes build_course_formats()' payload into the page's tables, charts and
# notes. Nothing is counted here beyond shares of counts the payload holds.
# The rate chart is DFW Rates' (plot_dfw_standing()), and the latest-term and
# trend tables are its too (dfw_group_latest_table(), dfw_group_table()).
#
# Calculation and tables:
#   describe_course_formats_scope(payload)
#   course_format_share_table(payload, axis)
#   course_format_latest_table(payload, axis), course_format_trend_table(payload, axis)
#   course_format_crossed_table(payload)
#   course_format_who_table(payload, axis), course_format_major_table(payload, axis, min_n)
#   course_format_where_table(payload, axis)
#   course_format_code_table(formats, payload)
#   course_format_delivery_notes(payload)
#   course_format_caveat(), course_format_method_notes(payload, section, compare)
# Plot prep and plots:
#   prepare_course_format_share_plot_data(payload, axis), plot_course_format_shares(plot_data)
#   prepare_course_format_rate_plot_data(payload, axis)
#   prepare_course_format_major_plot_data(payload, axis, format, n_top), plot_course_format_majors(plot_data)
#   course_format_colors(formats)

#' A student group under this share of the latest term's attempts is listed
#' with the other small groups, not on its own.
COURSE_FORMAT_WHO_MIN_SHARE <- 0.01
#' A major with fewer attempts than this in a kind of section is listed with
#' the other small ones there (Which Majors Take Each).
COURSE_FORMAT_MAJOR_MIN_N <- 10L
#' The majors under that floor, together.
COURSE_FORMAT_OTHER_MAJORS <- "All other majors"
#' The chart of a kind of section's majors draws this many, the most attempts first.
COURSE_FORMAT_MAJOR_TOP_N <- 10L

.course_formats_check <- function(payload) {
  if (!inherits(payload, "course_formats")) {
    stop("[course-formats-view.R] payload must come from build_course_formats().", call. = FALSE)
  }
}

# One axis of the payload: its three series and its column.
.course_formats_axis <- function(payload, axis) {
  .course_formats_check(payload)
  if (length(axis) != 1L || !axis %in% COURSE_FORMAT_AXES) {
    stop("[course-formats-view.R] axis is one of: ", paste(COURSE_FORMAT_AXES, collapse = ", "), ".", call. = FALSE)
  }
  c(payload$by[[axis]], list(col = SECTION_FORMAT_COLS[[axis]]))
}

# The last term the page reads, off the ungrouped series (oldest first).
.course_formats_latest_term <- function(payload) dplyr::last(payload$overall$terms$term)

#' What Course Formats read, as facts for its scope bar
#'
#' @param payload build_course_formats() output.
#' @return dfw_scope_facts()' named character vector.
describe_course_formats_scope <- function(payload) {
  .course_formats_check(payload)
  facts <- dfw_scope_facts(payload$meta, payload$overall$terms)
  left <- payload$meta$program_only_left_out
  if (!is.null(left) && left$n_attempts > 0L) {
    facts[["Left out"]] <- paste0(fmt_count(left$n_attempts), " attempts in ", fmt_count(left$n_sections),
                                  " sections of accelerated online programs")
  }
  facts
}

#' Each term's attempts, format by format
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @return One row per term and format with an attempt that term: `term`, the
#'   format column, `n_attempts`, `share` (of the term's attempts, 0 to 1).
course_format_share_table <- function(payload, axis) {
  a <- .course_formats_axis(payload, axis)
  a$format$terms %>%
    dplyr::group_by(term) %>%
    dplyr::mutate(share = as.numeric(prop.table(n_attempts))) %>%
    dplyr::ungroup() %>%
    dplyr::select(term, dplyr::all_of(a$col), n_attempts, share) %>%
    dplyr::arrange(term, .data[[a$col]])
}

#' The page's last term, format by format
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @return dfw_group_latest_table()'s list, the formats in display order.
course_format_latest_table <- function(payload, axis) {
  a <- .course_formats_axis(payload, axis)
  dfw_group_latest_table(a$format, .course_formats_latest_term(payload), a$col)
}

#' Each format's line: its first and last term and its trend
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @return dfw_group_table()'s columns, `label` the format: the formats with a
#'   term of the series' floor of attempts, in display order.
course_format_trend_table <- function(payload, axis) {
  a <- .course_formats_axis(payload, axis)
  a$format$terms$format_label <- as.character(a$format$terms[[a$col]])
  groups <- dfw_group_table(a$format, "format_label")
  groups <- groups[!is.na(groups$first_term), , drop = FALSE]
  groups[order(groups[[a$col]]), , drop = FALSE]
}

# A wide table of one term: a row per `row_col`, a column per format (f1, f2,
# ...; `formats` names them), filled by `value`.
.course_formats_wide <- function(long, row_col, format_col, value) {
  present <- levels(droplevels(long[[format_col]]))
  # sprintf(), not paste0(): with no format present paste0() still returns "f".
  keys <- stats::setNames(present, sprintf("f%d", seq_along(present)))
  long$key <- names(keys)[match(as.character(long[[format_col]]), keys)]
  wide <- long %>%
    dplyr::select(dplyr::all_of(c(row_col, "key", value))) %>%
    tidyr::pivot_wider(names_from = key, values_from = dplyr::all_of(value))
  list(wide = wide[, c(row_col, intersect(names(keys), names(wide))), drop = FALSE], formats = keys)
}

#' Length and delivery together, in the page's last term
#'
#' @param payload build_course_formats() output.
#' @return `rows`: one row per length with an attempt that term, in display
#'   order: `length_format`, and for each delivery present `n_<key>` (attempts;
#'   0 where there is none) and `pct_<key>` (the DFW rate; NA under the
#'   series' floor of attempts). `deliveries`: each key's delivery. `term`,
#'   `min_term_n`.
course_format_crossed_table <- function(payload) {
  .course_formats_check(payload)
  term <- .course_formats_latest_term(payload)
  long <- payload$crossed$terms[payload$crossed$terms$term == term, , drop = FALSE]
  long$dfw_pct[!long$in_trend] <- NA_real_
  n <- .course_formats_wide(long, "length_format", "delivery_format", "n_attempts")
  pct <- .course_formats_wide(long, "length_format", "delivery_format", "dfw_pct")
  keys <- names(n$formats)
  rows <- dplyr::left_join(
    stats::setNames(n$wide, c("length_format", paste0("n_", keys))),
    stats::setNames(pct$wide, c("length_format", paste0("pct_", keys))), by = "length_format")
  for (k in paste0("n_", keys)) rows[[k]] <- dplyr::coalesce(rows[[k]], 0L)
  rows <- rows[order(rows$length_format), c("length_format", as.vector(rbind(paste0("n_", keys), paste0("pct_", keys)))), drop = FALSE]
  rows$length_format <- as.character(rows$length_format)
  list(rows = rows, deliveries = n$formats, term = term, min_term_n = payload$crossed$meta$min_term_n)
}

#' Who takes each format: where its students stood when the term began
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @param min_share A group under this share of the term's attempts is listed
#'   with the other small groups.
#' @return `rows`: one row per student group with an attempt in the page's
#'   last term, in the groups' own order: `student_group`, `all` (the group's
#'   share of every attempt that term, 0 to 1) and a column per format with
#'   the series' floor of attempts that term (`f1`, ...): the group's share of
#'   that format's attempts. The groups under `min_share` of the term's
#'   attempts are one row together (a single one keeps its name),
#'   and the students whose start is not known are last. `formats`: each
#'   key's format. `term`, `min_term_n`, `n_small` (groups under the share).
course_format_who_table <- function(payload, axis, min_share = COURSE_FORMAT_WHO_MIN_SHARE) {
  a <- .course_formats_axis(payload, axis)
  term <- .course_formats_latest_term(payload)
  long <- a$who$terms[a$who$terms$term == term, , drop = FALSE]
  floor_n <- a$who$meta$min_term_n
  everyone <- long %>%
    dplyr::group_by(student_group) %>%
    dplyr::summarize(n = sum(n_attempts), .groups = "drop") %>%
    dplyr::mutate(all = as.numeric(prop.table(n)))
  kept <- long %>%
    dplyr::group_by(.data[[a$col]]) %>%
    dplyr::mutate(of_format = sum(n_attempts), share = as.numeric(prop.table(n_attempts))) %>%
    dplyr::ungroup() %>%
    dplyr::filter(of_format >= floor_n)
  w <- .course_formats_wide(kept, "student_group", a$col, "share")
  rows <- dplyr::left_join(everyone[, c("student_group", "all")], w$wide, by = "student_group")
  for (k in names(w$formats)) rows[[k]] <- dplyr::coalesce(rows[[k]], 0)
  rows <- rows[order(rows$student_group), , drop = FALSE]
  rows$student_group <- as.character(rows$student_group)
  # The groups that are a sliver of the term's attempts are one row together,
  # set before the students whose start is not known.
  unknown <- rows$student_group == CLASSIFICATION_NOT_KNOWN
  small <- rows$all < min_share & !unknown
  together <- rows[small, , drop = FALSE]
  if (nrow(together) > 1L) {
    summed <- tibble::as_tibble(as.list(colSums(together[, setdiff(names(together), "student_group"), drop = FALSE])))
    together <- dplyr::bind_cols(tibble::tibble(student_group = paste(nrow(together), "smaller groups together")), summed)
  }
  rows <- dplyr::bind_rows(rows[!small & !unknown, , drop = FALSE], together, rows[unknown, , drop = FALSE])
  list(rows = rows, formats = w$formats, term = term, min_term_n = floor_n, n_small = sum(small))
}

#' Which majors take each kind of section, beside the usual kind
#'
#' For each kind of section other than the usual one (COURSE_FORMAT_REFERENCE:
#' the full term, in person) with the series' floor of attempts in the page's
#' last term and a major of `min_n` attempts in it, each major's share of its
#' attempts beside the same major's share of the usual kind's attempts that
#' term. A section whose code is not
#' on the file's list is no kind of section here; the code table counts it.
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @param min_n A major with fewer attempts in a kind of section is in
#'   COURSE_FORMAT_OTHER_MAJORS there.
#' @return `rows`: per kind of section listed and major group, `format` (the
#'   kind's label), `major` (a major code, STUDENT_TERM_NO_MAJOR or
#'   COURSE_FORMAT_OTHER_MAJORS), `major_label`, `n_attempts` and `share`
#'   (of the kind's attempts, 0 to 1), `n_reference` and `reference_share`
#'   (the same students in the usual kind: for All other majors, every major
#'   not listed on its own; `reference_share` NA when the usual kind has no
#'   attempt) and `gap` (`share` less `reference_share`, in points). Within a
#'   kind, the majors with the most attempts first, then All other majors,
#'   then STUDENT_TERM_NO_MAJOR, so each of the two share columns adds to 1.
#'   `formats`: the kinds listed, in display order, each named by its
#'   attempts. `reference`: the usual kind's label; `n_reference`: its
#'   attempts. `term`, `min_n`, `min_term_n`.
course_format_major_table <- function(payload, axis, min_n = COURSE_FORMAT_MAJOR_MIN_N) {
  a <- .course_formats_axis(payload, axis)
  if (is.null(a$major) || is.null(payload$major_names)) {
    stop("[course-formats-view.R] course_format_major_table(): the payload holds no series by major.", call. = FALSE)
  }
  term <- .course_formats_latest_term(payload)
  floor_n <- a$major$meta$min_term_n
  reference <- unname(CEDAR_SECTION_FORMAT_LABELS[[axis]][[COURSE_FORMAT_REFERENCE[[axis]]]])
  long <- a$major$terms[a$major$terms$term == term, , drop = FALSE]
  long$format <- as.character(long[[a$col]])
  totals <- tapply(long$n_attempts, long$format, sum)
  kinds <- setdiff(levels(droplevels(long[[a$col]])), c(reference, CEDAR_SECTION_FORMAT_NOT_CLASSIFIED))
  kinds <- kinds[totals[kinds] >= floor_n]
  usual <- long[long$format == reference, c("major", "n_attempts"), drop = FALSE]
  n_usual <- sum(usual$n_attempts)
  label <- function(major) dplyr::coalesce(unname(payload$major_names[major]), major)
  one_kind <- function(kind) {
    own <- long[long$format == kind, c("major", "n_attempts"), drop = FALSE]
    # Every major on either side, so both share columns add to the whole.
    both <- tibble::tibble(major = union(own$major, usual$major))
    both$n_attempts <- dplyr::coalesce(own$n_attempts[match(both$major, own$major)], 0L)
    both$n_reference <- dplyr::coalesce(usual$n_attempts[match(both$major, usual$major)], 0L)
    none <- both$major == STUDENT_TERM_NO_MAJOR
    listed <- !none & both$n_attempts >= min_n
    listed_rows <- both[listed, , drop = FALSE]
    listed_rows <- listed_rows[order(-listed_rows$n_attempts, label(listed_rows$major)), , drop = FALSE]
    rest <- both[!listed & !none, , drop = FALSE]
    others <- if (nrow(rest) > 0L) tibble::tibble(major = COURSE_FORMAT_OTHER_MAJORS, n_attempts = sum(rest$n_attempts),
                                                n_reference = sum(rest$n_reference))
    rows <- dplyr::bind_rows(listed_rows, others, both[none, , drop = FALSE])
    rows$share <- rows$n_attempts / totals[[kind]]
    rows$reference_share <- if (n_usual > 0L) rows$n_reference / n_usual else NA_real_
    rows$gap <- 100 * (rows$share - rows$reference_share)
    tibble::tibble(format = kind, major = rows$major, major_label = label(rows$major), n_attempts = rows$n_attempts,
                   share = rows$share, n_reference = rows$n_reference, reference_share = rows$reference_share,
                   gap = rows$gap)
  }
  rows <- dplyr::bind_rows(tibble::tibble(format = character(), major = character(), major_label = character(),
                                          n_attempts = integer(), share = numeric(), n_reference = integer(),
                                          reference_share = numeric(), gap = numeric()),
                           lapply(kinds, one_kind))
  # A kind whose every major is under the floor would show one row of all of
  # them together: it is not listed.
  kinds <- intersect(kinds, rows$format[!rows$major %in% c(COURSE_FORMAT_OTHER_MAJORS, STUDENT_TERM_NO_MAJOR)])
  rows <- rows[rows$format %in% kinds, , drop = FALSE]
  list(rows = rows, formats = stats::setNames(kinds, unname(totals[kinds])), reference = reference,
       n_reference = n_usual, term = term, min_n = as.integer(min_n), min_term_n = floor_n)
}

#' Where each format is taught: its part of each college's attempts, or with
#' colleges chosen each of their departments'
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @return `rows`: one row per college (department) that offers a course in
#'   scope in the page's last term, the most attempts first: `unit_name`,
#'   `n_attempts` (the unit's, every format) and a column per format present
#'   that term (`f1`, ...): the format's share of the unit's attempts, 0 to
#'   1. `formats`: each key's format. `term`. `unit`: "college" or
#'   "department".
course_format_where_table <- function(payload, axis) {
  a <- .course_formats_axis(payload, axis)
  term <- .course_formats_latest_term(payload)
  unit <- if (is.null(payload$meta$college)) "college" else "department"
  name_col <- paste0(unit, "_name")
  if (!name_col %in% names(a$where$terms)) {
    stop("[course-formats-view.R] course_format_where_table(): the where-taught series lacks ", name_col, ".",
         call. = FALSE)
  }
  long <- a$where$terms[a$where$terms$term == term, , drop = FALSE] %>%
    dplyr::mutate(unit_name = .data[[name_col]]) %>%
    dplyr::group_by(unit_name) %>%
    dplyr::mutate(of_unit = sum(n_attempts), share = n_attempts / of_unit) %>%
    dplyr::ungroup()
  w <- .course_formats_wide(long, "unit_name", a$col, "share")
  totals <- dplyr::distinct(long, unit_name, n_attempts = of_unit)
  rows <- dplyr::left_join(totals, w$wide, by = "unit_name")
  for (k in names(w$formats)) rows[[k]] <- dplyr::coalesce(rows[[k]], 0)
  list(rows = dplyr::arrange(rows, dplyr::desc(n_attempts), unit_name), formats = w$formats, term = term, unit = unit)
}

#' One college's formats, term by term: each format's part of its attempts
#'
#' The where-taught series of every term, for one college (the College page):
#' course_format_where_table()'s shares, a line a format. A term is drawn when
#' the college has the payload's floor of attempts (`meta$min_term_n`); each
#' format's trend is compute_rate_trend() of its attempts over the college's.
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @param college A college code.
#' @return list(`series`: one row per format and term the college is read:
#'   the format column, `term`, `k` (the format's attempts), `n` (the
#'   college's, every format), `pct`; `trend`: one row per format, its
#'   `direction`; `col`, the format column's name; `min_term_n`).
course_format_college_series <- function(payload, axis, college) {
  if (!is.null(payload$meta$college)) {
    stop("[course-formats-view.R] course_format_college_series() reads the every-college payload, whose ",
         "where-taught series is by college.", call. = FALSE)
  }
  a <- .course_formats_axis(payload, axis)
  floor_n <- payload$meta$min_term_n
  if (is.null(floor_n) || is.na(floor_n)) stop("[course-formats-view.R] payload$meta lacks min_term_n.", call. = FALSE)
  rows <- a$where$terms[a$where$terms$college %in% college, , drop = FALSE] %>%
    dplyr::group_by(term) %>%
    dplyr::mutate(n = sum(n_attempts)) %>%
    dplyr::ungroup() %>%
    dplyr::filter(n >= floor_n)
  # Every format the college has in any term drawn, 0 in a term it has none.
  terms <- sort(unique(rows$term))
  formats <- levels(droplevels(factor(rows[[a$col]])))
  totals <- dplyr::distinct(rows, term, n)
  full <- tidyr::expand_grid(term = terms, format = factor(formats, levels = levels(factor(rows[[a$col]])))) %>%
    dplyr::rename(!!a$col := format) %>%
    dplyr::left_join(totals, by = "term", relationship = "many-to-one") %>%
    dplyr::left_join(rows[c("term", a$col, "n_attempts")], by = c("term", a$col), relationship = "one-to-one") %>%
    dplyr::mutate(k = dplyr::coalesce(n_attempts, 0L), pct = 100 * k / n) %>%
    dplyr::select(dplyr::all_of(a$col), term, k, n, pct) %>%
    dplyr::arrange(.data[[a$col]], term)
  trend <- if (nrow(full) == 0L) tibble::tibble(!!a$col := factor(), direction = character()) else {
    compute_rate_trend(full[c(a$col, "term", "k", "n")], group_cols = a$col) %>%
      dplyr::select(dplyr::all_of(a$col), direction)
  }
  list(series = full, trend = trend, col = a$col, min_term_n = floor_n)
}

#' Which of the institution's codes is which format, and the codes with none
#'
#' @param formats `CEDAR_SECTION_FORMATS`.
#' @param payload build_course_formats() output, for the codes in scope the
#'   file has no row for.
#' @return One row per row of the file, then one per unclassified code in
#'   scope: `part` ("Length" or "Delivery"), `code` ("(none recorded)" for the
#'   blank code, "(no schedule row)" for a section the schedule does not
#'   hold), `format`, `note` (saying a program-only code's sections are left
#'   out, when the payload leaves them out), `n_unclassified` (attempts in
#'   scope; NA on a row of the file).
course_format_code_table <- function(formats, payload) {
  .course_formats_check(payload)
  part <- c(length = "Length", delivery = "Delivery")
  listed <- tibble::tibble(
    part = unname(part[formats$axis]),
    code = ifelse(nzchar(formats$code), formats$code, "(none recorded)"),
    format = unname(mapply(function(axis, key) CEDAR_SECTION_FORMAT_LABELS[[axis]][[key]], formats$axis, formats$format)),
    note = ifelse(formats$program_only & !is.null(payload$meta$program_only_left_out),
                  trimws(paste(formats$note, "Left out of this page: these sections are kept for accelerated online programs' students.")),
                  formats$note),
    n_unclassified = NA_integer_)
  gaps <- payload$meta$format_gaps
  missing <- tibble::tibble(
    part = unname(part[gaps$axis]), code = dplyr::coalesce(as.character(gaps$code), "(no schedule row)"),
    format = rep(CEDAR_SECTION_FORMAT_NOT_CLASSIFIED, nrow(gaps)),
    note = rep("No row in section_formats.csv.", nrow(gaps)), n_unclassified = gaps$n)
  missing$note[is.na(gaps$code)] <- "The schedule holds no row for the section, so its delivery is not known."
  dplyr::bind_rows(listed, missing)
}

#' What is recorded about the delivery code in the terms the page reads
#'
#' @param payload build_course_formats() output.
#' @return The reader-facing summary of each CEDAR_DATA_SEMANTICS entry about
#'   the schedule's delivery method that reaches a term in scope; none when
#'   no entry does.
course_format_delivery_notes <- function(payload) {
  .course_formats_check(payload)
  notes <- cedar_semantic_notes("cedar_sections", terms = payload$overall$terms$term)
  cedar_semantic_caption(Filter(function(note) identical(note$scope$column, "delivery_method"), notes))
}

#' Why a gap between formats is not the format's doing, in one paragraph
course_format_caveat <- function() {
  paste("The formats hold different courses and different students. A gap between two formats may come from either, and it does",
        "not show what the format does. We do not know whether students who choose an online or late-starting section are like",
        "the students who choose the other kind.")
}

#' How a section of the page is counted
#'
#' @param payload build_course_formats() output.
#' @param section "share", "rate", "crossed", "who", "majors", "where" or "compare".
#' @param compare For "compare", get_course_format_comparison() output.
#' @return The parts of the dialog, for cedar_method_notes().
course_format_method_notes <- function(payload, section, compare = NULL) {
  .course_formats_check(payload)
  m <- payload$meta
  facts <- describe_course_formats_scope(payload)
  start <- paste0(
    "We start with the grades and late withdrawals in ", facts[["Courses"]], " courses taught at ", facts[["Campus"]], ", ",
    facts[["Terms read"]], ". Each one is an attempt: one student in one course in one term.")
  left <- m$program_only_left_out
  if (!is.null(left) && left$n_attempts > 0L) {
    start <- c(start, paste0(
      "We leave out the sections kept for the students of accelerated online programs: ", fmt_count(left$n_attempts),
      " attempts in ", fmt_count(left$n_sections), " sections. Their program decides what kind of section they take, ",
      "so these sections show no choice between kinds. The same course's other sections are kept."))
  }
  format <- paste(
    "We put each attempt in a format using the class schedule. Length comes from the part of the term the section is listed in,",
    "and delivery from its delivery code. The list of codes is at the bottom of the page. A code that is not on the list is counted as Not classified.")
  latest <- paste0("These figures are for ", fmt_term(.course_formats_latest_term(payload)), ", the latest term with grades.")
  few <- paste0("fewer than ", m$min_term_n, " attempts")
  switch(section,
    share = list(
      start = start, count = c(format, "Each format's share is its attempts divided by all the attempts that term."),
      caution = "We count students and not sections, so one large lecture counts for more than several small seminars.",
      statistics = "course-formats#share"),
    rate = list(
      start = start,
      count = c(format, "For each format we work out the DFW rate: the share of attempts that ended in a DFW.", METHOD_DFW_WORDS,
                "The dotted line is all the formats together.",
                "The table shows each format's share of the latest term's attempts next to its share of the DFW grades."),
      compare = method_trend_words(m$min_trend_terms, "a format's rate"),
      left_out = c(
        paste0("A term with ", few, " is left out of a format's line. A format needs two terms to be drawn."),
        paste0("In the latest term's table, formats with ", few, " are added together, and we show no rate for them.")),
      caution = "The formats hold different courses and different students, so a higher rate does not mean the format caused it. The next section compares like with like.",
      current = latest, statistics = "course-formats#rate"),
    crossed = list(
      start = start, count = c(format, "Each cell is one combination of length and delivery, with its DFW rate.", METHOD_DFW_WORDS),
      left_out = paste0("A combination with ", few, " shows its attempts and no rate."),
      current = latest, statistics = "course-formats#rate"),
    who = list(
      start = start, count = c(format, "Each column is one format and adds to 100%. It shows what share of the format's attempts came from each group of students. The first column is all sections together.",
                cedar_classification_note()),
      left_out = c(
        paste0("A format with ", few, " that term has no column."),
        paste0("Groups with less than ", sprintf("%.0f%%", 100 * COURSE_FORMAT_WHO_MIN_SHARE), " of the term's attempts are added together in one row.")),
      current = latest, statistics = "course-formats#share"),
    majors = list(
      start = start,
      count = c(format,
                paste("A student's major is the primary major on their record for that term. A pre-major is its own group,",
                      paste0("apart from the major it leads to. A student with no major on record is counted as ",
                             STUDENT_TERM_NO_MAJOR, ".")),
                paste("Each kind of section is set beside the usual kind: full-term sections when the page reads how long a",
                      "section runs, and in-person sections when it reads how it is delivered."),
                "Each major's two shares are its attempts in each kind, divided by all the attempts in that kind that term.",
                paste0("The chart shows the ", COURSE_FORMAT_MAJOR_TOP_N, " majors with the most attempts. The table behind it ",
                       "lists every major, and each of its two share columns adds to 100%.")),
      left_out = c(
        paste0("A major with fewer than ", COURSE_FORMAT_MAJOR_MIN_N, " attempts in a kind of section is counted in ",
               COURSE_FORMAT_OTHER_MAJORS, " there."),
        paste0("A kind of section with ", few, " that term, or with no major of ", COURSE_FORMAT_MAJOR_MIN_N,
               " or more attempts, is not shown."),
        "Sections whose code is not on our list are left out here. The list at the bottom of the page counts them."),
      caution = "The major is the student's own: a student in another department's course is counted under their own major.",
      current = latest, statistics = "course-formats#majors"),
    where = if (is.null(m$college)) list(
      start = start, count = c(format, "Each row is the college that offers the courses, and adds to 100%. It shows what share of the college's attempts are in each format."),
      caution = "The college is the one that teaches the course, which may not be the student's own.",
      current = latest, statistics = "course-formats#share") else list(
      start = start, count = c(format, "Each row is a department of the colleges chosen that offers the courses, and adds to 100%. It shows what share of the department's attempts are in each format."),
      left_out = "A course no department is assigned to is in a row of its own.",
      caution = "The department is the one that teaches the course, which may not be the student's own.",
      current = latest, statistics = "course-formats#share"),
    compare = c(list(start = start), course_format_compare_method_notes(compare)),
    stop("[course-formats-view.R] no method note for section ", section, call. = FALSE))
}

# ── Plot prep ────────────────────────────────────────────────────────────────

#' Each term's attempts split by format, for the share chart
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @return course_format_share_table()'s rows with `format` (the format, a
#'   factor in display order) and `term_label`.
prepare_course_format_share_plot_data <- function(payload, axis) {
  rows <- course_format_share_table(payload, axis)
  rows$format <- droplevels(rows[[SECTION_FORMAT_COLS[[axis]]]])
  rows$term_label <- term_axis_factor(rows$term)
  rows
}

#' Each format's DFW rate term by term, and every student's, for plot_dfw_standing()
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @return dfw_group_line_rows()' rows: a line for each format with two or
#'   more terms of the series' floor of attempts (one term is a dot, not a
#'   line; course_format_trend_table() still lists it), in display order,
#'   then every student's.
prepare_course_format_rate_plot_data <- function(payload, axis) {
  a <- .course_formats_axis(payload, axis)
  terms_read <- table(as.character(a$format$terms[[a$col]][a$format$terms$in_trend]))
  groups <- intersect(levels(a$format$terms[[a$col]]), names(terms_read)[terms_read >= 2L])
  dfw_group_line_rows(a$format, a$col, groups, payload$overall)
}

#' One kind of section's majors, for plot_course_format_majors()
#'
#' The majors with the most attempts in the kind of section (All other majors
#' and the students with no major on record are in the table only), on one
#' scale for every kind the page's switch offers.
#'
#' @param payload build_course_formats() output.
#' @param axis "length" or "delivery".
#' @param format One of course_format_major_table()'s kinds of section.
#' @param n_top How many majors to draw.
#' @return list(`rows`: the majors drawn, course_format_major_table()'s
#'   columns, the most attempts first; `format`, `reference`, `term`;
#'   `colors`: the kind's colour, as the share chart draws it, and the usual
#'   kind's; `range`: the share axis in percent, from every kind's majors
#'   drawn, NULL when no kind has one).
prepare_course_format_major_plot_data <- function(payload, axis, format, n_top = COURSE_FORMAT_MAJOR_TOP_N) {
  t <- course_format_major_table(payload, axis)
  if (length(format) != 1L || !format %in% t$formats) {
    stop("[course-formats-view.R] prepare_course_format_major_plot_data(): format is one of: ",
         paste(t$formats, collapse = ", "), ".", call. = FALSE)
  }
  drawn <- t$rows[!t$rows$major %in% c(COURSE_FORMAT_OTHER_MAJORS, STUDENT_TERM_NO_MAJOR), , drop = FALSE]
  drawn <- dplyr::slice_head(dplyr::group_by(drawn, format), n = n_top) %>% dplyr::ungroup()
  values <- 100 * c(drawn$share, drawn$reference_share)
  colors <- course_format_colors(levels(prepare_course_format_share_plot_data(payload, axis)$format))
  list(rows = drawn[drawn$format == format, , drop = FALSE], format = format, reference = t$reference, term = t$term,
       colors = c(format = unname(colors[[format]]), reference = unname(CEDAR_SEMANTIC_COLORS[["reference"]])),
       range = if (any(is.finite(values))) shared_axis_range(values, pad = 0.25, limits = c(0, 100)))
}

# ── Plots ────────────────────────────────────────────────────────────────────

#' Each term's attempts as one bar, split by format
#'
#' @param plot_data prepare_course_format_share_plot_data() output.
#' Each format's colour, as every chart on the page draws it
#'
#' @param formats The formats the share chart draws, in its order.
#' @return Colours named by format.
course_format_colors <- function(formats) {
  stats::setNames(rep_len(unname(CEDAR_PALETTE), length(formats)), formats)
}

plot_course_format_shares <- function(plot_data) {
  formats <- levels(plot_data$format)
  colors <- course_format_colors(formats)
  p <- plotly::plot_ly()
  for (f in formats) {
    rows <- plot_data[plot_data$format == f, , drop = FALSE]
    share <- sprintf("%.1f%%", 100 * rows$share)
    p <- plotly::add_trace(
      p, x = as.character(rows$term_label), y = 100 * rows$share, type = "bar", name = f,
      marker = list(color = colors[[f]]),
      text = ifelse(rows$share >= 0.04, share, ""), textposition = "inside", insidetextanchor = "middle",
      hovertext = paste0(f, ", ", rows$term_label, "<br>", share, " of attempts: ", fmt_count(rows$n_attempts)),
      hoverinfo = "text"
    )
  }
  plotly::layout(
    p, barmode = "stack",
    xaxis = list(title = "", type = "category", categoryorder = "array",
                 categoryarray = as.character(levels(droplevels(plot_data$term_label)))),
    yaxis = list(title = "Share of attempts", ticksuffix = "%", range = c(0, 100)),
    uniformtext = list(minsize = 10, mode = "hide"),
    # The legend in the bars' order, bottom to top, as the formats are listed.
    showlegend = TRUE, legend = c(.dfw_plot_legend, list(traceorder = "normal"))
  )
}

#' One kind of section's majors beside the usual kind
#'
#' A pair of bars a major: its share of the kind's attempts, and its share of
#' the usual kind's (full term, in person) below it. Each bar is labelled with
#' its share and its attempts.
#'
#' @param plot_data prepare_course_format_major_plot_data() output, with a
#'   major to draw.
plot_course_format_majors <- function(plot_data) {
  rows <- plot_data$rows
  if (nrow(rows) == 0L) stop("[course-formats-view.R] plot_course_format_majors(): no major to draw.", call. = FALSE)
  majors <- factor(rows$major_label, levels = rev(rows$major_label))
  bar <- function(p, share, n, name, color, side) {
    label <- paste0(sprintf("%.1f%%", 100 * share), " \u00b7 ", fmt_count(n))
    plotly::add_trace(
      p, type = "bar", orientation = "h", y = majors, x = 100 * share, name = name, marker = list(color = color),
      text = label, textposition = "outside", cliponaxis = FALSE,
      hovertext = paste0(rows$major_label, "<br>", label, " of the attempts in ", side), hoverinfo = "text")
  }
  kind <- paste(plot_data$format, "sections")
  usual <- paste(plot_data$reference, "sections")
  # Plotly sets a horizontal group's first trace lowest: the usual kind goes
  # first, so each major's own bar is on top and the legend reads it first.
  p <- plotly::plot_ly()
  p <- bar(p, rows$reference_share, rows$n_reference, usual, plot_data$colors[["reference"]], tolower(usual))
  p <- bar(p, rows$share, rows$n_attempts, kind, plot_data$colors[["format"]], tolower(kind))
  plotly::layout(
    p, barmode = "group", bargap = 0.25,
    xaxis = list(title = "Share of the attempts in that kind of section", ticksuffix = "%", range = plot_data$range),
    yaxis = list(title = "", type = "category", automargin = TRUE),
    # The key above the bars, clear of the axis title under them.
    showlegend = TRUE, legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom", traceorder = "reversed"))
}
