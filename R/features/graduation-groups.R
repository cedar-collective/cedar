# graduation-groups.R — the three groups Bird's Eye > Graduation follows, term by term
#
# Who is close to a degree, who has the credits for one, and who is past the
# aid limit: how many are enrolled in each, term by term, and how many left?
# The groups are defined once (GRADUATION_GROUPS and graduation_group(),
# lists/aid_progress.R) and a student is in one of them or in none.
#
# Two sources of credits, kept apart, as on the rest of the page. The students
# enrolled each term are placed by the running timeline (get_credit_standing(),
# readable records only, so every enrolled count is a floor). The students who
# left are placed by the registrar's totals when they stopped
# (get_exit_credits()). No rate mixes the two.
#
# A count a term, never a rate, and no trend read from it. The credits of a
# student whose record began before the class lists cannot be read, so an
# early term's groups hold only recent arrivals who brought most of their
# credit. The lines therefore begin GRADUATION_SERIES_YEARS after the records
# do, and the students who still cannot be placed are a line of their own
# beside them: those already at the first group's credits on the part of
# their record that can be read, who are in a group for certain and in no
# line. A group's rise is read against that line's fall. A share of each
# term's students would move for the same reason and correct nothing.
#
# A sibling of graduation-dashboard.R, not a part of it: that payload is one
# group's students who left, built once a group; this one sets the three
# groups beside each other, built once a scope, and is the only reader of the
# enrolled side. One text rendering, format_graduation_groups(), is the only
# place a number is rounded.
#
#   build_graduation_groups()            the payload
#   describe_graduation_groups()         its scope bar's facts
#   graduation_group_series_types()      the term types with a term to draw
#   prepare_group_series_plot_data()     one term type's lines, for plot_rate_lines()
#   graduation_group_series_range()      the one scale every term type is drawn on
#   graduation_group_series_table()      one term type's counts, a row a term
#   format_graduation_groups()           the text preview

# How long after the records begin a term's groups are drawn. A student is
# placed only when their whole record is on the class lists, so for the first
# years most students this far along cannot be: by five years on, a student
# in their first five years here can.
GRADUATION_SERIES_YEARS <- 5L

# The students who are in a group and cannot be put in one, drawn beside the
# three as the reference line: their record began before the class lists, and
# what can be read of it already reaches the first group's credits.
GRADUATION_UNPLACED_LABEL <- "Cannot Be Placed"
GRADUATION_UNPLACED_WORDS <- paste0(
  GRADUATION_GROUPS$line[[1]], " earned credits or more on record, with more from before the class lists")

# The regular term types a line of terms is drawn for, with the control's labels.
GRADUATION_SERIES_TERM_TYPES <- c(fall = "Fall", spring = "Spring")

#' The three groups, term by term
#'
#' @param exit A `get_exit_credits()` result: the students who left.
#' @param standing A `get_credit_standing()` result for the same scope: the
#'   students enrolled each fall. NULL at a student level the enrolled side is
#'   not read for (the groups are a bachelor's degree's credits): the payload
#'   then holds the students who left only.
#' @param opt `series_years` (how long after the records begin the lines
#'   start; default `GRADUATION_SERIES_YEARS`).
#' @param other_terms A `get_credit_standing()` result for the same scope
#'   and the other regular term type (`opt$term_type = "spring"`), drawn as a
#'   line of its own terms. NULL draws `standing`'s terms only.
#' @return list(`groups` (one row a group, in `GRADUATION_GROUPS` order:
#'   `group`, `label`, `who`, the students who left in it (`n_left`,
#'   `left_share_pct` of everyone who left, `pell_pct`, `gpa_below_pct`) and
#'   the students enrolled in the latest fall (`n_enrolled`, NA without
#'   `standing`)), `series` (one row per term type, term and line:
#'   `term_type`, `term`, `line` (a factor: the groups' labels, then
#'   `GRADUATION_UNPLACED_LABEL`), `group` (NA on the last), `n`, `placed`
#'   (FALSE on the last: `get_credit_standing()`'s `n_before_records_far`)),
#'   `series_terms` (one row per term type and term: `n_placed`,
#'   `n_unplaced_far` (the last line), `n_unplaced_under` (the other students
#'   whose record began before the class lists, under the first group's
#'   credits on what can be read), `n_credit_unknown` (a whole record whose
#'   credit from elsewhere is not on record), `n_prior_degree`), `meta`).
#'
#' The terms drawn are those `series_years` or more after the records begin
#' (`standing$meta$records_begin`), and each standing's latest term whatever
#' its distance, so a short history still shows where the groups stand.
build_graduation_groups <- function(exit, standing = NULL, opt = list(), other_terms = NULL) {
  if (is.null(exit$groups) || !identical(exit$groups$group, GRADUATION_GROUPS$group)) {
    stop("[graduation-groups.R] `exit` lacks its groups (get_exit_credits()).", call. = FALSE)
  }
  if (!is.null(standing) && is.null(standing$by_group)) {
    stop("[graduation-groups.R] `standing` lacks by_group (get_credit_standing()).", call. = FALSE)
  }
  if (is.null(standing) && !is.null(other_terms)) {
    stop("[graduation-groups.R] `other_terms` is read beside `standing`, never without it.", call. = FALSE)
  }
  left <- exit$groups
  sm <- standing$meta
  enrolled_now <- rep(NA_integer_, nrow(GRADUATION_GROUPS))
  if (!is.null(standing)) {
    now <- standing$by_group[standing$by_group$term %in% sm$latest_term, ]
    if (nrow(now) > 0L) enrolled_now <- now$n[match(GRADUATION_GROUPS$group, now$group)]
  }
  groups <- tibble::tibble(group = GRADUATION_GROUPS$group, label = GRADUATION_GROUPS$label,
                           who = graduation_group_words(GRADUATION_GROUPS$group),
                           n_left = left$n, left_share_pct = left$share_pct, pell_pct = left$pell_pct,
                           gpa_below_pct = left$gpa_below_pct, n_enrolled = enrolled_now)
  years <- as.integer(opt$series_years %||% GRADUATION_SERIES_YEARS)
  drawn <- .graduation_group_series(c(list(standing), list(other_terms)), years)
  # A count of the latest fall's students, NA where no fall is read.
  in_fall <- function(col) {
    row <- standing$terms[standing$terms$term %in% sm$latest_term, ]
    if (NROW(row) == 1L) row[[col]] else NA_integer_
  }
  em <- exit$meta
  list(groups = groups, series = drawn$series, series_terms = drawn$terms,
       meta = list(has_enrolled = !is.null(standing),
                   n_left = em$n_left, n_left_in_groups = sum(groups$n_left),
                   first_exit_term = em$first_exit_term, last_exit_term = em$last_exit_term,
                   n_not_judged = em$n_not_judged, edge = em$edge, degree_edge = em$degree_edge,
                   gpa_floor = em$gpa_floor, credit_ceiling = em$credit_ceiling, exit_min_n = em$min_n,
                   latest_term = sm$latest_term, records_begin = sm$records_begin, series_years = years,
                   n_placed = in_fall("n_placed"), n_not_readable = in_fall("n_not_readable"),
                   n_prior_degree = in_fall("n_prior_degree")))
}

# The lines' rows from each standing: a group's students each term drawn, and
# the students in a group whose record began before the class lists.
.graduation_group_series <- function(standings, years) {
  lines <- c(GRADUATION_GROUPS$label, GRADUATION_UNPLACED_LABEL)
  standings <- Filter(Negate(is.null), standings)
  types <- vapply(standings, function(s) as.character(s$meta$term_type %||% NA_character_), character(1))
  if (anyNA(types) || anyDuplicated(types) > 0L) {
    stop("[graduation-groups.R] each standing is one term type, and no two the same (",
         paste(types, collapse = ", "), ").", call. = FALSE)
  }
  one <- function(s) {
    begin <- s$meta$records_begin
    if (is.null(begin)) {
      stop("[graduation-groups.R] the standing does not say when the records begin ",
           "(get_credit_standing() reads opt$data_edges$first_enrolled).", call. = FALSE)
    }
    missing <- setdiff(c("term", "n_placed", "n_not_readable", "n_before_records", "n_before_records_far",
                         "n_prior_degree"), names(s$terms))
    if (length(missing) > 0L) {
      stop("[graduation-groups.R] the standing's terms lack ", paste(missing, collapse = ", "), call. = FALSE)
    }
    terms <- s$terms[s$terms$term >= begin + 100L * years | s$terms$term %in% s$meta$latest_term, , drop = FALSE]
    placed <- s$by_group[s$by_group$term %in% terms$term, , drop = FALSE]
    list(
      series = dplyr::bind_rows(
        tibble::tibble(term = placed$term, group = placed$group,
                       line = GRADUATION_GROUPS$label[match(placed$group, GRADUATION_GROUPS$group)],
                       n = placed$n, placed = TRUE),
        tibble::tibble(term = terms$term, group = NA_character_, line = GRADUATION_UNPLACED_LABEL,
                       n = terms$n_before_records_far, placed = FALSE)) %>%
        mutate(term_type = s$meta$term_type),
      terms = tibble::tibble(term_type = s$meta$term_type, term = terms$term, n_placed = terms$n_placed,
                             n_unplaced_far = terms$n_before_records_far,
                             n_unplaced_under = terms$n_before_records - terms$n_before_records_far,
                             n_credit_unknown = terms$n_not_readable - terms$n_before_records,
                             n_prior_degree = terms$n_prior_degree))
  }
  parts <- lapply(standings, one)
  series <- dplyr::bind_rows(
    tibble::tibble(term = integer(), group = character(), line = character(), n = integer(), placed = logical(),
                   term_type = character()),
    lapply(parts, `[[`, "series")) %>%
    mutate(line = factor(line, levels = lines)) %>%
    select(term_type, term, line, group, n, placed) %>%
    arrange(match(term_type, names(GRADUATION_SERIES_TERM_TYPES)), term, line)
  terms <- dplyr::bind_rows(
    tibble::tibble(term_type = character(), term = integer(), n_placed = integer(), n_unplaced_far = integer(),
                   n_unplaced_under = integer(), n_credit_unknown = integer(), n_prior_degree = integer()),
    lapply(parts, `[[`, "terms")) %>%
    arrange(match(term_type, names(GRADUATION_SERIES_TERM_TYPES)), term)
  list(series = series, terms = terms)
}

#' The term types with a term to draw, for the section's control
#' @param payload A `build_graduation_groups()` result.
#' @return A named character vector, label = term type, in the control's order.
graduation_group_series_types <- function(payload) {
  have <- intersect(names(GRADUATION_SERIES_TERM_TYPES), unique(payload$series$term_type))
  stats::setNames(have, unname(GRADUATION_SERIES_TERM_TYPES[have]))
}

# One term type's first and last term drawn, as words; NULL when none is.
.graduation_series_span <- function(payload, term_type) {
  terms <- payload$series_terms$term[payload$series_terms$term_type %in% term_type]
  if (length(terms) == 0L) return(NULL)
  ends <- range(terms)
  if (ends[[1]] == ends[[2]]) fmt_term(ends[[1]]) else paste(fmt_term(ends[[1]]), "to", fmt_term(ends[[2]]))
}

#' What the page counted, as facts for its scope bar
#' @param payload A `build_graduation_groups()` result.
#' @return A named character vector, in display order.
describe_graduation_groups <- function(payload) {
  m <- payload$meta
  terms <- if (m$n_left > 0L) paste0(fmt_term(m$first_exit_term),
                                     if (m$last_exit_term != m$first_exit_term) paste0(" to ", fmt_term(m$last_exit_term)))
  c(`Left without a degree` = fmt_count(m$n_left),
    `Last terms` = terms %||% "none",
    `In one of the three groups` = fmt_count(m$n_left_in_groups),
    `Enrolled, credits readable` = if (!m$has_enrolled || is.null(m$latest_term)) "not read" else
      paste0(fmt_count(m$n_placed), " in ", fmt_term(m$latest_term)),
    `Lines begin` = if (nrow(payload$series_terms) == 0L) "not read" else fmt_term(min(payload$series_terms$term)),
    `Enrollment settled through` = fmt_term(m$edge),
    `Degrees through` = fmt_term(m$degree_edge))
}

#' One term type's lines: a group a line, and the students who cannot be placed
#'
#' @param payload A `build_graduation_groups()` result.
#' @param term_type One of `graduation_group_series_types(payload)`.
#' @return plot_rate_lines()'s rows (features/dfw-dashboard-view.R), drawn as
#'   counts (`y = "n"`): `line`, `term`, `term_label`, `n`, `direction` (NA: no
#'   trend is read, see the file header), `everyone` (TRUE on the line of
#'   students who cannot be placed) and `hover` (the term's count, and who
#'   is on the line).
prepare_group_series_plot_data <- function(payload, term_type) {
  s <- payload$series[payload$series$term_type %in% term_type, , drop = FALSE]
  if (length(term_type) != 1L || nrow(s) == 0L) {
    stop("[graduation-groups.R] no term to draw for term type: ", paste(term_type, collapse = ", "), call. = FALSE)
  }
  who <- stats::setNames(graduation_group_words(GRADUATION_GROUPS$group), GRADUATION_GROUPS$group)
  s %>%
    mutate(direction = NA_character_, term_label = term_axis_factor(term), everyone = !placed,
           hover = paste0(as.character(line), ", ", vapply(term, fmt_term, character(1)), "<br>", fmt_count(n),
                          ifelse(n == 1L, " student", " students"), "<br>",
                          ifelse(placed, unname(who[group]), GRADUATION_UNPLACED_WORDS))) %>%
    arrange(line, term)
}

#' The one figure beside a term type's lines: the students in a group
#'
#' The three groups' students in the latest term drawn, added together (a
#' student is in one group), each group a part. The students who cannot be
#' placed are the chart's dotted line and no part of the figure.
#'
#' @param payload A `build_graduation_groups()` result.
#' @param term_type One of `graduation_group_series_types(payload)`.
#' @return rate_lines_takeaway()'s list (features/dfw-dashboard-view.R), or
#'   NULL when no group has a count.
graduation_group_series_takeaway <- function(payload, term_type) {
  rate_lines_takeaway(prepare_group_series_plot_data(payload, term_type), "total",
                      reading = "Students in the three groups", y = "n", percent = FALSE)
}

#' The one scale every term type's lines are drawn on
#'
#' The Term type control redraws the chart, so its axis comes from every
#' term type's counts (shared_axis_range()).
#' @param payload A `build_graduation_groups()` result with a term to draw.
#' @return Numeric c(low, high) for plotly's `range`.
graduation_group_series_range <- function(payload) shared_axis_range(as.numeric(payload$series$n))

#' One term type's counts, a row a term, for the fold under the chart
#'
#' @param payload A `build_graduation_groups()` result.
#' @param term_type One of `graduation_group_series_types(payload)`.
#' @return One row a term, latest first: `term`, a column a group (named by
#'   `GRADUATION_GROUPS$group`), `n_unplaced_far`, `n_unplaced_under`,
#'   `n_credit_unknown`, `n_prior_degree`.
graduation_group_series_table <- function(payload, term_type) {
  terms <- payload$series_terms[payload$series_terms$term_type %in% term_type, , drop = FALSE]
  placed <- payload$series[payload$series$term_type %in% term_type & payload$series$placed, , drop = FALSE]
  at <- function(group) placed$n[match(paste(terms$term, group), paste(placed$term, placed$group))]
  counts <- stats::setNames(lapply(GRADUATION_GROUPS$group, at), GRADUATION_GROUPS$group)
  dplyr::bind_cols(tibble::tibble(term = terms$term), tibble::as_tibble(counts),
                   terms[c("n_unplaced_far", "n_unplaced_under", "n_credit_unknown", "n_prior_degree")]) %>%
    arrange(desc(term))
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The payload as text: computational evidence, not the page
#' @param payload A `build_graduation_groups()` result.
#' @return Character lines.
format_graduation_groups <- function(payload) {
  m <- payload$meta
  pct <- function(x) ifelse(is.na(x), "--", sprintf("%.1f%%", x))
  num <- function(x) ifelse(is.na(x), "--", fmt_count(x))
  term <- function(x) if (is.null(x)) "none" else fmt_term(x)
  g <- payload$groups
  lines <- c("THE THREE GROUPS",
    paste0("Left without a degree: ", fmt_count(m$n_left), ", ", fmt_count(m$n_left_in_groups),
           " of them in one of the three groups"),
    paste0("Enrolled side: ", if (!m$has_enrolled) "not read at this level" else
      paste0(term(m$latest_term), ", ", num(m$n_placed), " readable, ", num(m$n_not_readable),
             " not readable; lines begin ", m$series_years, if (m$series_years == 1L) " year" else " years",
             " after ", term(m$records_begin))),
    "",
    sprintf("  %-20s %9s %8s %8s %8s", "Group", "Enrolled", "Left", "Pell", "GPA low"),
    sprintf("  %-20s %9s %8s %8s %8s", g$label, num(g$n_enrolled), fmt_count(g$n_left), pct(g$pell_pct),
            pct(g$gpa_below_pct)),
    paste0("  ", g$label, ": ", g$who))
  cols <- c(GRADUATION_GROUPS$group, "n_unplaced_far", "n_unplaced_under", "n_credit_unknown", "n_prior_degree")
  row <- function(cells) paste0("  ", sprintf("%-12s", cells[[1]]), paste(sprintf("%11s", cells[-1]), collapse = ""))
  for (type in unname(graduation_group_series_types(payload))) {
    t <- graduation_group_series_table(payload, type)
    cells <- cbind(vapply(t$term, fmt_term, character(1)), do.call(cbind, lapply(t[cols], num)))
    lines <- c(lines, "", paste0(toupper(GRADUATION_SERIES_TERM_TYPES[[type]]), " TERMS (",
                                 .graduation_series_span(payload, type), ")"),
               row(c("Term", GRADUATION_GROUPS$group, "unplaced", "under", "no credit", "has degree")),
               apply(cells, 1L, row))
  }
  lines
}
