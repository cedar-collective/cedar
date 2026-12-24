# return-after-drops.R — After dropping a class, do students who take a later one come back more often?
#
# One question, of one term type's terms: of the students who dropped one or
# two full-term classes and still had a class that term, did those who then
# took a later class (a second-half class after the drop, an intersession
# class after a fall, summer classes after a spring) come back the next
# regular term more often than those who did not?
#
#   Who        the enrolled student-terms of the scope (scope_student_terms():
#              level, home campus, college), whose primary major that term is
#              not one of `opt$leave_out_majors` (the accelerated online
#              programs: their program, not the student, decides what kind of
#              section they take). Counted out.
#   Drops      the term's full-term classes (attach_section_format()'s
#              length) the student dropped early (STATUS_DROP_EARLY) or
#              withdrew from late (STATUS_DROP_LATE), read off cedar_attempts:
#              one row a student, course, campus and term, so a student who
#              moved to another section of a course did not drop it. Each kind
#              is its own line, and a student who did one of each is on both.
#              One or two drops in all, both kinds together; more is counted
#              out.
#   Kept       a class still registered that term, other than an intersession
#              class (which runs after the term's classes). A student with
#              none had nothing left that term, and is counted out.
#   Took       second_half: a second-half class still registered whose status
#              date is on or after the student's first drop of that kind. The
#              class list keeps only the date of a row's current status
#              (`registration_date`), so a term whose class list is not dated
#              throughout (class_list_status_date_coverage()) has no
#              second-half line, and is named.
#              intersession: an intersession class still registered that fall.
#              summer: credits attempted here in the summer after the spring
#              (cedar_student_terms; get_summer_after_spring()'s "took").
#   Back       Retention's return (return_observation()): enrolled the next
#              regular term, at UNM on any campus; a student awarded a degree
#              that term or before the next is out of the rate; read only
#              where the next term is settled.
#   Like       comparison_closeness() step by step: the groups as they are;
#   students   the same term and the same number of drops in all; the same standing
#              as the term began; the same GPA coming in; the same credits
#              kept in full-term classes. The closest is the last step that
#              keeps half of those who took the class; each term's gap is read
#              at it (standardized_gap_by()), and the line through those gaps
#              is compute_rate_trend()'s.
#   Not a      that the later class brought anyone back: a student who signs
#   claim      up for one has usually already decided to stay.
#
# Reads cedar_registrations for the two facts no measure table holds: each
# row's status date and its credits.
#
# Exported: get_return_after_drops(), RETURN_AFTER_DROP_KINDS,
#           RETURN_AFTER_DROP_OPTIONS, RETURN_AFTER_DROP_OPTION_LABELS,
#           RETURN_AFTER_DROP_STEPS, RETURN_AFTER_DROP_CREDIT_BANDS
#
# Depends on: attach_section_format() (branches/section-formats.R),
#             scope_student_terms() (branches/student-terms.R),
#             return_observation() (branches/retention-context.R),
#             attach_term_start_position(), comparison_closeness(),
#             standardized_gap_by() (branches/comparison.R),
#             class_list_status_date_coverage() (branches/enrl.R),
#             advance_term() (branches/cedar-terms.R), compute_rate_trend(),
#             get_term_type() (trunk/utils.R)

#' The two kinds of drop, each a line.
RETURN_AFTER_DROP_KINDS <- c(early = "Dropped early", late = "Withdrew late")
#' The later classes a term type offers, in the order a page shows them.
RETURN_AFTER_DROP_OPTIONS <- list(fall = c("second_half", "intersession"), spring = c("second_half", "summer"))
RETURN_AFTER_DROP_OPTION_LABELS <- c(second_half = "A second-half class", intersession = "An intersession class",
                                     summer = "Summer classes")
# The most drops of a kind a student can have and be read.
RETURN_AFTER_DROP_MAX <- 2L
# Credits kept in full-term classes after the drops, banded for matching.
RETURN_AFTER_DROP_CREDIT_BREAKS <- c(6, 9, 12)
RETURN_AFTER_DROP_CREDIT_BANDS <- paste(exit_credit_band_labels(RETURN_AFTER_DROP_CREDIT_BREAKS), "credits")
# The matching ladder, in order, each step the one before and more.
RETURN_AFTER_DROP_STEPS <- list(
  as_is    = character(0),
  term     = c("term", "n_dropped"),
  standing = c("term", "n_dropped", "standing"),
  gpa      = c("term", "n_dropped", "standing", "gpa_band"),
  credits  = c("term", "n_dropped", "standing", "gpa_band", "credit_band"))
# What the ladder reports at every step, each group's value and how far apart.
RETURN_AFTER_DROP_MEASURES <- c(gpa_entering = "mean", first_term = "share", credits_kept = "mean")

#' After dropping a class: who took a later one, and who came back
#'
#' @param attempts `cedar_attempts`.
#' @param registrations `cedar_registrations`: each row's status date
#'   (`registration_date`) and `credits`.
#' @param sections `cedar_sections`, for each section's part of term.
#' @param student_terms `cedar_student_terms`, whole.
#' @param formats `CEDAR_SECTION_FORMATS`.
#' @param opt `term_type` (required: "fall" or "spring"), `data_edges`
#'   (required: the settled, graded and degree edges), `student_level`,
#'   `campus` (home campuses), `college` (scope_student_terms()'s; NULL
#'   keeps all), `leave_out_majors` (program codes whose students are left
#'   out), `min_n` (students a plain rate needs; default 10), `min_band_n`
#'   (students who did not take the class a cell needs to supply a rate;
#'   default 10), `min_term_n` (students a term's gap needs to be drawn;
#'   default 30).
#' @param degrees `cedar_degrees`, or NULL (return_observation()).
#' @return A list of class `return_after_drops`: `rates` (one row per `term`,
#'   `kind`, `option` and `took`: `n`, `n_graduated`, `n_unobservable`,
#'   `n_observable`, `n_returned`, `return_pct`, NA under `min_n`),
#'   `rates_by_count` (the same by `n_dropped` too), `ladder` (one row per
#'   `kind`, `option` and step: comparison_closeness()'s, with `closest`),
#'   `balance`, `gaps` (each term's gap at the closest step: `kind`,
#'   `option`, `term`, `step`, standardized_gap_by()'s columns and
#'   `in_trend`), `trend` (compute_rate_trend() over the drawn gaps, or
#'   NULL), `left_out` (`n_majors`, `n_none_kept` and `n_too_many`,
#'   student-terms; `undated_terms`, the terms with no second-half line) and
#'   `meta`. When the scope holds no enrolled student-term of the term type,
#'   a list of class `return_after_drops_none` with `meta` alone: a scope a
#'   reader can choose (a college with no undergraduates), not an error.
get_return_after_drops <- function(attempts, registrations, sections, student_terms, formats, opt = list(),
                                   degrees = NULL) {
  term_type <- opt$term_type
  if (length(term_type) != 1L || !term_type %in% names(RETURN_AFTER_DROP_OPTIONS)) {
    stop("[return-after-drops.R] opt$term_type must be one of ", paste(names(RETURN_AFTER_DROP_OPTIONS), collapse = ", "),
         ".", call. = FALSE)
  }
  .rad_require(attempts, c("student_id", "term", "crn", "part_term", "registration_status_code"), "attempts")
  .rad_require(registrations, c("student_id", "term", "crn", "registration_status_code", "registration_date", "credits"),
               "registrations")
  .rad_require(student_terms, c("student_id", "term", "enrolled", "primary_major_code", "attempted_unm_credits",
                                "degree_awarded", "return_observable", "returned_next_regular_term"), "student_terms")
  edges <- opt$data_edges
  edge <- cedar_longitudinal_edge(edges)
  graded_edge <- edges[["last_graded"]]
  if (is.null(edge) || is.null(graded_edge)) {
    stop("[return-after-drops.R] opt$data_edges needs the settled enrollment edge and the graded edge: ",
         "the drops are read off cedar_attempts, which ends at the graded edge.", call. = FALSE)
  }
  last_term <- min(as.integer(edge), as.integer(graded_edge))
  min_n <- as.integer(opt$min_n %||% 10L)
  min_band_n <- as.integer(opt$min_band_n %||% 10L)
  min_term_n <- as.integer(opt$min_term_n %||% 30L)
  options <- RETURN_AFTER_DROP_OPTIONS[[term_type]]
  meta <- list(term_type = term_type, options = options, student_level = opt$student_level, campus = opt$campus,
               college = opt$college, edge = as.integer(edge), graded_edge = as.integer(graded_edge),
               last_term = last_term, leave_out_majors = opt$leave_out_majors, min_n = min_n,
               min_band_n = min_band_n, min_term_n = min_term_n, min_covered = CEDAR_CLOSENESS_MIN_COVERED,
               between_terms = !is.null(degrees))

  # Who: the scope's enrolled student-terms of the term type, to the edge.
  st <- student_terms[student_terms$enrolled %in% TRUE & student_terms$term <= last_term &
                        get_term_type(student_terms$term) %in% term_type, , drop = FALSE]
  st <- scope_student_terms(st, opt$student_level, opt$campus, opt$college)
  # A scope a reader can choose that holds no student is not malformed input
  # (a college with no undergraduates, ISSUES I153): the result says so, in a
  # class of its own, and holds nothing to draw.
  if (nrow(st) == 0L) return(structure(list(meta = meta), class = "return_after_drops_none"))
  keys <- st[c("student_id", "term")]

  # Each of their classes that term, its length, status date and credits.
  classes <- dplyr::semi_join(attempts[c("student_id", "term", "crn", "part_term", "registration_status_code")],
                              keys, by = c("student_id", "term"))
  classes <- attach_section_format(classes, sections, formats)
  listed <- dplyr::semi_join(registrations[c("student_id", "term", "crn", "registration_date", "credits")],
                             keys, by = c("student_id", "term"))
  if (anyDuplicated(listed[c("student_id", "term", "crn")]) > 0L) {
    stop("[return-after-drops.R] the class list holds one student in one section twice in a term.", call. = FALSE)
  }
  at <- match(paste(classes$student_id, classes$term, classes$crn), paste(listed$student_id, listed$term, listed$crn))
  if (anyNA(at)) {
    stop("[return-after-drops.R] ", sum(is.na(at)), " attempt(s) have no class-list row: the measure table and ",
         "the class list are from different builds.", call. = FALSE)
  }
  classes$registration_date <- listed$registration_date[at]
  classes$credits <- listed$credits[at]
  labels <- CEDAR_SECTION_LENGTH_LABELS
  still <- classes$registration_status_code %in% STATUS_REGISTERED
  found <- .rad_dropped(classes, st, labels, opt$leave_out_majors)
  rows <- found$rows

  later <- .rad_later_classes(rows, classes[still, , drop = FALSE], student_terms, labels, options)
  # A term whose class list is not dated throughout has no second-half line.
  coverage <- class_list_status_date_coverage(
    dplyr::semi_join(registrations[c("term", "student_id", "registration_status_code", "registration_date")],
                     keys, by = c("student_id", "term")))
  undated_terms <- sort(coverage$term[coverage$coverage != "complete" & coverage$term %in% rows$term])

  rows <- rows %>%
    dplyr::left_join(return_observation(st, degrees, edges[["last_degree"]]) %>%
                       dplyr::select(student_id, term, graduated, observable, returned),
                     by = c("student_id", "term"), relationship = "many-to-one") %>%
    attach_term_start_position(student_terms)
  rows$n_dropped <- as.character(rows$n_dropped)
  long <- dplyr::bind_rows(lapply(options, function(o) {
    r <- rows
    r$option <- o
    r$took <- later[[o]]
    if (o == "second_half") r <- r[!r$term %in% undated_terms, , drop = FALSE]
    r
  }))

  rates <- .rad_rates(long, c("term", "kind", "option", "took"), min_n)
  rates_by_count <- .rad_rates(long, c("term", "kind", "option", "n_dropped", "took"), min_n)

  read <- long[long$observable, , drop = FALSE]
  read$term_key <- as.character(read$term)
  read$group <- ifelse(read$took, "took", "did_not")
  read$event <- read$returned
  steps <- lapply(RETURN_AFTER_DROP_STEPS, function(k) sub("^term$", "term_key", k))
  # A pair is compared only where both groups have someone whose return is read.
  pairs <- unique(read[c("kind", "option")])
  both <- vapply(seq_len(nrow(pairs)), function(i) {
    took <- read$took[read$kind == pairs$kind[[i]] & read$option == pairs$option[[i]]]
    any(took) && !all(took)
  }, logical(1))
  pairs <- pairs[both, , drop = FALSE]
  pairs <- pairs[order(match(pairs$option, options), pairs$kind), , drop = FALSE]
  read_pair <- lapply(seq_len(nrow(pairs)), function(i) {
    r <- read[read$kind == pairs$kind[[i]] & read$option == pairs$option[[i]], , drop = FALSE]
    l <- comparison_closeness(r, steps, RETURN_AFTER_DROP_MEASURES, min_band_n, focal = "took", reference = "did_not")
    list(rows = r, closeness = l, kind = pairs$kind[[i]], option = pairs$option[[i]])
  })
  ladder <- dplyr::bind_rows(lapply(read_pair, function(p) {
    l <- p$closeness
    tibble::tibble(kind = p$kind, option = p$option, l$ladder, closest = !is.na(l$closest) & l$ladder$step == l$closest)
  }))
  balance <- dplyr::bind_rows(lapply(read_pair, function(p) {
    # The balance table's own `kind` (a mean or a share) is `measure_kind` here.
    tibble::tibble(kind = p$kind, option = p$option, dplyr::rename(p$closeness$balance, measure_kind = kind))
  }))
  gaps <- dplyr::bind_rows(.rad_no_gaps(), lapply(read_pair, .rad_gap_by_term, steps = steps, min_band_n = min_band_n))
  gaps$in_trend <- gaps$n_covered >= min_term_n & gaps$se > 0
  in_line <- gaps[gaps$in_trend %in% TRUE, , drop = FALSE]
  trend <- if (nrow(in_line) > 0L) {
    compute_rate_trend(dplyr::transmute(in_line, kind, option, term, value = gap, se), group_cols = c("kind", "option"))
  } else NULL

  cedar_debug("[return-after-drops.R] ", term_type, ": ", nrow(rows), " student-term-kinds after one or two drops; ",
              found$n_none_kept, " kept no class, ", found$n_too_many, " dropped more, ", found$n_majors,
              " in programs left out")
  structure(list(
    rates = rates, rates_by_count = rates_by_count, ladder = ladder, balance = balance, gaps = gaps, trend = trend,
    left_out = list(n_majors = found$n_majors, n_none_kept = found$n_none_kept, n_too_many = found$n_too_many,
                    undated_terms = as.integer(undated_terms)),
    meta = meta),
    class = "return_after_drops")
}

# Each student-term's full-term drops, the classes kept, and who is left out:
# list(`rows`, one row a student-term and kind of drop, with `n_dropped` (both
# kinds together), `first_drop`, `credits_kept` and `credit_band`; and the
# three counts left out in turn, `n_majors`, `n_too_many`, `n_none_kept`).
.rad_dropped <- function(classes, st, labels, leave_out_majors) {
  early <- classes$registration_status_code %in% STATUS_DROP_EARLY
  late <- classes$registration_status_code %in% STATUS_DROP_LATE
  still <- classes$registration_status_code %in% STATUS_REGISTERED
  full <- classes$length_format == labels[["full"]]

  # Each student-term's full-term drops, both kinds together, and the date
  # of the first of each kind (NA where a drop is undated).
  first_of <- function(dates, of) if (any(of)) min(dates[of]) else as.Date(NA)
  dropped <- classes[(early | late) & full, , drop = FALSE]
  dropped$early <- dropped$registration_status_code %in% STATUS_DROP_EARLY
  dropped <- dropped %>%
    dplyr::summarize(n_early = sum(early), n_late = sum(!early), first_early = first_of(registration_date, early),
                     first_late = first_of(registration_date, !early), .by = c(student_id, term)) %>%
    dplyr::mutate(n_dropped = n_early + n_late)
  kept <- classes[still & classes$length_format != labels[["intersession"]], , drop = FALSE] %>%
    dplyr::summarize(credits_kept = sum(credits[length_format == labels[["full"]]]), .by = c(student_id, term))

  # Left out in turn, each a count of student-terms: a program left out, more
  # than two drops, no class kept.
  st_key <- paste(st$student_id, st$term)
  d_key <- paste(dropped$student_id, dropped$term)
  in_program <- st$primary_major_code[match(d_key, st_key)] %in% leave_out_majors
  n_majors <- sum(in_program)
  dropped <- dropped[!in_program, , drop = FALSE]
  too_many <- dropped$n_dropped > RETURN_AFTER_DROP_MAX
  n_too_many <- sum(too_many)
  dropped <- dropped[!too_many, , drop = FALSE]
  at_kept <- match(paste(dropped$student_id, dropped$term), paste(kept$student_id, kept$term))
  n_none_kept <- sum(is.na(at_kept))
  dropped <- dropped[!is.na(at_kept), , drop = FALSE]
  dropped$credits_kept <- kept$credits_kept[at_kept[!is.na(at_kept)]]
  if (nrow(dropped) == 0L) {
    stop("[return-after-drops.R] no student in scope dropped one or two full-term classes and kept one.", call. = FALSE)
  }
  dropped$credit_band <- RETURN_AFTER_DROP_CREDIT_BANDS[
    findInterval(dropped$credits_kept, RETURN_AFTER_DROP_CREDIT_BREAKS) + 1L]
  # A row a kind: a student who did one of each is on both lines.
  rows <- dplyr::bind_rows(
    dropped[dropped$n_early > 0L, , drop = FALSE] %>% dplyr::mutate(kind = "early", first_drop = first_early),
    dropped[dropped$n_late > 0L, , drop = FALSE] %>% dplyr::mutate(kind = "late", first_drop = first_late)) %>%
    dplyr::select(-first_early, -first_late)

  list(rows = rows, n_majors = n_majors, n_too_many = n_too_many, n_none_kept = n_none_kept)
}

# Each group's students, those finished, those whose return is read, and how
# many came back (a rate under `min_n` is NA).
.rad_rates <- function(long, by, min_n) {
  long %>%
    dplyr::summarize(n = dplyr::n(), n_graduated = sum(graduated), n_unobservable = sum(!graduated & !observable),
                     n_observable = sum(observable), n_returned = sum(returned), .by = dplyr::all_of(by)) %>%
    dplyr::mutate(return_pct = dplyr::if_else(n_observable >= min_n, 100 * n_returned / n_observable, NA_real_)) %>%
    dplyr::arrange(dplyr::across(dplyr::all_of(by)))
}

.rad_require <- function(df, cols, what) {
  missing <- setdiff(cols, names(df))
  if (length(missing)) {
    stop("[return-after-drops.R] ", what, " lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
}

# Whether each row's student took each later class: a list, an option to a
# logical vector over `rows`. `still` is the term's classes still registered.
.rad_later_classes <- function(rows, still, student_terms, labels, options) {
  key <- paste(rows$student_id, rows$term)
  out <- list()
  if ("second_half" %in% options) {
    second <- still[still$length_format == labels[["second_half"]], , drop = FALSE]
    # On or after the student's first drop of the row's kind; an undated
    # row is never after (its term has no second-half line).
    latest <- tapply(second$registration_date, paste(second$student_id, second$term), max)
    signed_up <- as.Date(latest[key], origin = "1970-01-01")
    out$second_half <- as.vector(!is.na(signed_up) & !is.na(rows$first_drop) & signed_up >= rows$first_drop)
  }
  if ("intersession" %in% options) {
    inter <- still[still$length_format == labels[["intersession"]], , drop = FALSE]
    out$intersession <- key %in% paste(inter$student_id, inter$term)
  }
  if ("summer" %in% options) {
    summer <- student_terms[student_terms$enrolled %in% TRUE & get_term_type(student_terms$term) %in% "summer" &
                              dplyr::coalesce(student_terms$attempted_unm_credits > 0, FALSE),
                            c("student_id", "term"), drop = FALSE]
    out$summer <- paste(rows$student_id, advance_term(rows$term, 1L, summer = TRUE)) %in%
      paste(summer$student_id, summer$term)
  }
  out
}

# Each term's gap at the pair's closest step: the students who took the
# class, cell by cell, against those who did not.
.rad_gap_by_term <- function(pair, steps, min_band_n) {
  closest <- pair$closeness$closest
  if (is.na(closest)) return(.rad_no_gaps())
  r <- pair$rows
  cell_keys <- setdiff(steps[[closest]], "term_key")
  r$.cell <- if (length(cell_keys)) do.call(paste, c(lapply(cell_keys, function(k) r[[k]]), sep = " \u00b7 ")) else "all"
  cells <- r %>%
    dplyr::summarize(n_f = sum(took), k_f = sum(took & event), n_r = sum(!took), k_r = sum(!took & event),
                     .by = c(term, .cell))
  gaps <- standardized_gap_by(cells, "term", min_band_n)
  if (nrow(gaps) == 0L) return(.rad_no_gaps())
  gaps %>%
    dplyr::mutate(kind = pair$kind, option = pair$option, term = as.integer(term), step = closest, .before = 1L) %>%
    dplyr::arrange(term)
}

.rad_no_gaps <- function() {
  tibble::tibble(kind = character(), option = character(), term = integer(), step = character(),
                 n_covered = integer(), n_reference = integer(), actual_pct = numeric(), expected_pct = numeric(),
                 gap = numeric(), se = numeric())
}
