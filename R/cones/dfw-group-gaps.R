# dfw-group-gaps.R — Which groups of students get DFW grades in more of their
# courses, and by how much beyond students with the same GPA?
#
# One term type at a time, over the DFW page's attempts (prepare_dfw_attempts():
# the level, campuses, colleges and terms in scope). A grouping splits the
# attempts whose student has a value on file: what the declarations record of
# each student-term (Pell eligibility, first generation, race and ethnicity:
# student_term_group_tables()), and a first term's high-school GPA band
# (`hs_gpa`, among first-term students only). Each group is set beside every
# other student of the grouping with a value on file, two ways, term by term:
#
#   raw       the group's DFW rate less the others' rate.
#   same GPA  the group's DFW grades less what the others' rates would give
#             its attempts, cell by cell: the same term and GPA band
#             (attach_gpa_band(): a continuing student by the GPA they
#             brought into the term, a first term by high-school GPA among
#             first terms only), weighted by the group's own mix of cells
#             (indirect standardization), over the group's attempts in cells
#             that hold another student. An attempt whose student has no
#             valid timeline has no band and is left out of this gap only,
#             and so is one in a cell with no other student; both are
#             counted. The high-school GPA grouping has none: its groups are
#             the bands.
#
# The raw gap is how much more often the group's students get a D, F or W,
# which is what support has to meet; the same-GPA gap is how much of it the
# GPA they arrived with does not account for. Neither says why. The groups
# overlap (a Pell-eligible student is more often first generation), so the
# gaps of two groupings are not added; and a group's attempts are in the
# courses its students take.
#
# Each gap is pooled over the window too (the last `n_window` terms of the
# type in scope, dfw_window_terms()), with a standard error that treats
# attempts as independent: a floor. A gap is shown only for a group and an
# "everyone else" with `min_term_n` attempts in a term, or `min_n` over the
# window.
#
# Depends on: prepare_dfw_attempts(), dfw_window_terms() (branches/dfw-scope.R),
#             summarize_attempt_outcomes() (branches/course-attempts.R),
#             attach_gpa_band() (branches/gpa-timeline.R),
#             rate_pct() (trunk/rates.R)
#
# Exported functions:
#   get_dfw_group_gaps(attempts, student_terms, applicants, groups, opt)

# The grouping the cone adds itself: a first term's high-school GPA band.
DFW_GROUP_GAP_HS_GPA <- "hs_gpa"

# Attempts and DFW grades by `cols`. No rows (a grouping none of whose
# students took a course in scope, or no student with a GPA band) is no
# counts, in the same columns: summarize_attempt_outcomes() returns a table
# with no columns for no rows.
.dfw_group_gap_count <- function(rows, cols) {
  if (nrow(rows) == 0L) {
    return(tibble::as_tibble(rows[0, cols, drop = FALSE]) %>% mutate(n_attempts = integer(), n_dfw = integer()))
  }
  summarize_attempt_outcomes(rows, cols) %>% select(all_of(c(cols, "n_attempts", "n_dfw")))
}

# Each group's counts beside everyone else's in its grouping, by `by`.
# `counts`: one row per group and `by` value (n_attempts, n_dfw).
.dfw_group_gap_others <- function(counts, by) {
  counts %>%
    group_by(across(all_of(by))) %>%
    mutate(others_attempts = sum(n_attempts) - n_attempts, others_dfw = sum(n_dfw) - n_dfw) %>%
    ungroup()
}

# The standard error, in points, of a percent `p` over `n` attempts, or of
# the gap between it and a second percent `q` over `m`.
.dfw_group_gap_se <- function(p, n, q = NULL, m = NULL) {
  var <- p * (100 - p) / n
  if (!is.null(q)) var <- var + q * (100 - q) / m
  sqrt(var)
}

# Pool rows (one per group and term) over terms, adding counts.
.dfw_group_gap_pool <- function(rows, cols) {
  rows %>%
    group_by(grouping, group) %>%
    summarize(n_terms = n(), across(all_of(cols), sum), .groups = "drop")
}

# The rates and the two gaps, from the counts; a gap needs `min` attempts on
# each side.
.dfw_group_gap_rates <- function(rows, min) {
  rows %>%
    mutate(
      dfw_pct = rate_pct(n_dfw, n_attempts),
      others_pct = rate_pct(others_dfw, others_attempts),
      gap_pts = if_else(n_attempts >= min & others_attempts >= min, dfw_pct - others_pct, NA_real_),
      same_gpa_pct = rate_pct(expected_dfw, n_banded),
      gap_same_gpa_pts = if_else(n_banded >= min, rate_pct(banded_dfw, n_banded) - same_gpa_pct, NA_real_)
    )
}

#' Each group's DFW gap, raw and against students with the same GPA
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param student_terms `cedar_student_terms`, for attach_gpa_band().
#' @param applicants `cedar_applicants` (high-school GPA), for
#'   attach_gpa_band().
#' @param groups A named list, one table a grouping (`student_id`, `term`,
#'   `group`; one row a student-term), as student_term_group_tables() gives
#'   it. Its names are the groupings' keys; `hs_gpa` is the cone's own.
#' @param opt prepare_dfw_attempts()' options (`term_type` required,
#'   `level`, `campus`, `college`, `from_term`, `to_term`, `data_edges`),
#'   plus `focal` (a named list, a grouping's key to the groups read;
#'   a grouping not named reads every group), `n_window` (terms pooled;
#'   default 3), `min_term_n` (attempts a side needs in a term; default 30)
#'   and `min_n` (over the window; default 3 times `min_term_n`).
#' @return A list. `by_term`: one row per grouping, group and term:
#'   `n_attempts`, `n_dfw`, `dfw_pct`; everyone else in the grouping,
#'   `others_attempts`, `others_dfw`, `others_pct`; `gap_pts`; the group's
#'   attempts with a band and another student in their cell (`n_banded`,
#'   `banded_dfw`), the DFW grades the others' rates give them
#'   (`expected_dfw`, `same_gpa_pct`) and `gap_same_gpa_pts` (NA for
#'   `hs_gpa`). `window`: the same pooled over the window's terms (with
#'   `n_terms`), plus `gap_se` and `gap_same_gpa_se`. `meta`: the options,
#'   `graded_edge`, `terms`, `window_terms`, `n_attempts` (every attempt in
#'   scope) and `counts`, one row per grouping, over the window's terms:
#'   `n_on_file` (attempts whose student has a value), `n_no_band` (of them,
#'   no valid GPA timeline) and `n_no_reference` (of the groups read, in a
#'   cell with no other student).
get_dfw_group_gaps <- function(attempts, student_terms, applicants, groups, opt = list()) {
  if (!is.list(groups) || is.data.frame(groups) || is.null(names(groups)) || any(!nzchar(names(groups))) ||
      anyDuplicated(names(groups))) {
    stop("[dfw-group-gaps.R] groups is a named list, one table a grouping (student_term_group_tables()).",
         call. = FALSE)
  }
  if (DFW_GROUP_GAP_HS_GPA %in% names(groups)) {
    stop("[dfw-group-gaps.R] \"", DFW_GROUP_GAP_HS_GPA, "\" is the cone's own grouping; name the others another way.",
         call. = FALSE)
  }
  for (g in names(groups)) {
    tbl <- groups[[g]]
    missing <- setdiff(c("student_id", "term", "group"), names(tbl))
    if (length(missing) > 0L) {
      stop("[dfw-group-gaps.R] groups$", g, " lacks ", paste(missing, collapse = ", "), call. = FALSE)
    }
    if (anyDuplicated(tbl[c("student_id", "term")])) {
      stop("[dfw-group-gaps.R] groups$", g, " has more than one group for a student-term.", call. = FALSE)
    }
  }
  focal <- opt$focal %||% list()
  unknown <- setdiff(names(focal), c(names(groups), DFW_GROUP_GAP_HS_GPA))
  if (length(unknown) > 0L) {
    stop("[dfw-group-gaps.R] opt$focal names groupings not given: ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  min_term_n <- as.integer(opt$min_term_n %||% 30L)
  n_window <- as.integer(opt$n_window %||% 3L)
  min_n <- as.integer(opt$min_n %||% (n_window * min_term_n))

  rows <- prepare_dfw_attempts(attempts, opt)
  if (nrow(rows) == 0L) {
    stop("[dfw-group-gaps.R] no ", opt$level %||% "lower", "-division ", opt$term_type, " attempt is in scope",
         if (length(opt$college)) paste0(" among the courses of ", paste(opt$college, collapse = ", ")),
         ".", call. = FALSE)
  }
  graded_edge <- attr(rows, "graded_edge")
  window_terms <- dfw_window_terms(rows, n_window)
  bands <- attach_gpa_band(distinct(rows, student_id, term), student_terms, applicants, "all") %>%
    select(student_id, term, kind, band)
  rows <- rows %>% left_join(bands, by = c("student_id", "term"), relationship = "many-to-one")
  tables <- c(groups, stats::setNames(list(
    rows %>% filter(kind == "first_term") %>%
      distinct(student_id, term, group = sub("^first_term: ", "", band))
  ), DFW_GROUP_GAP_HS_GPA))

  read <- lapply(names(tables), function(g) {
    r <- rows %>% inner_join(tables[[g]], by = c("student_id", "term"), relationship = "many-to-one")
    counts <- .dfw_group_gap_count(r, c("term", "group")) %>%
      .dfw_group_gap_others("term")
    # The same GPA: the others' rate in each cell, given the group's attempts
    # there. A cell with no other student supplies none.
    same <- if (g == DFW_GROUP_GAP_HS_GPA) NULL else {
      .dfw_group_gap_count(filter(r, !is.na(band)), c("term", "band", "group")) %>%
        .dfw_group_gap_others(c("term", "band"))
    }
    expected <- if (is.null(same)) {
      tibble::tibble(term = integer(), group = character(), n_banded = integer(), banded_dfw = integer(),
                     expected_dfw = numeric(), n_no_reference = integer())
    } else {
      same %>%
        mutate(reference = others_attempts > 0L,
               expected = if_else(reference, n_attempts * rate_pct(others_dfw, others_attempts) / 100, 0)) %>%
        group_by(term, group) %>%
        summarize(n_banded = sum(n_attempts[reference]), banded_dfw = sum(n_dfw[reference]),
                  expected_dfw = sum(expected), n_no_reference = sum(n_attempts[!reference]), .groups = "drop")
    }
    by_term <- counts %>%
      left_join(expected, by = c("term", "group")) %>%
      mutate(grouping = g, n_banded = coalesce(n_banded, 0L), banded_dfw = coalesce(banded_dfw, 0L),
             expected_dfw = coalesce(expected_dfw, 0), n_no_reference = coalesce(n_no_reference, 0L))
    read_groups <- focal[[g]] %||% sort(unique(by_term$group))
    by_term <- by_term %>% filter(group %in% read_groups)
    # What the window's figures leave out, over the window's terms.
    in_window <- r$term %in% window_terms
    list(
      by_term = by_term,
      counts = tibble::tibble(
        grouping = g, n_on_file = sum(in_window), n_no_band = sum(in_window & is.na(r$band)),
        n_no_reference = if (is.null(same)) NA_integer_ else
          as.integer(sum(by_term$n_no_reference[by_term$term %in% window_terms]))
      )
    )
  })

  cols <- c("n_attempts", "n_dfw", "others_attempts", "others_dfw", "n_banded", "banded_dfw", "expected_dfw")
  by_term <- bind_rows(lapply(read, `[[`, "by_term")) %>%
    .dfw_group_gap_rates(min_term_n) %>%
    mutate(gap_same_gpa_pts = if_else(grouping == DFW_GROUP_GAP_HS_GPA, NA_real_, gap_same_gpa_pts)) %>%
    select(grouping, group, term, n_attempts, n_dfw, dfw_pct, others_attempts, others_dfw, others_pct, gap_pts,
           n_banded, banded_dfw, expected_dfw, same_gpa_pct, gap_same_gpa_pts) %>%
    arrange(grouping, group, term)
  window <- by_term %>%
    filter(term %in% window_terms) %>%
    .dfw_group_gap_pool(cols) %>%
    .dfw_group_gap_rates(min_n) %>%
    mutate(
      gap_same_gpa_pts = if_else(grouping == DFW_GROUP_GAP_HS_GPA, NA_real_, gap_same_gpa_pts),
      # Chance at the counted rates, attempts taken as independent (a floor).
      gap_se = if_else(is.na(gap_pts), NA_real_, .dfw_group_gap_se(dfw_pct, n_attempts, others_pct, others_attempts)),
      gap_same_gpa_se = if_else(is.na(gap_same_gpa_pts), NA_real_, .dfw_group_gap_se(same_gpa_pct, n_banded))
    ) %>%
    arrange(grouping, desc(gap_pts))

  cedar_debug("[dfw-group-gaps.R] ", nrow(rows), " attempts; ", nrow(window), " groups over ",
              length(window_terms), " terms")
  list(
    by_term = by_term,
    window = window,
    meta = list(term_type = opt$term_type, level = opt$level %||% "lower", campus = opt$campus,
                college = opt$college, graded_edge = graded_edge, terms = sort(unique(rows$term)),
                window_terms = sort(window_terms), min_term_n = min_term_n, min_n = min_n,
                n_attempts = nrow(rows), counts = bind_rows(lapply(read, `[[`, "counts")))
  )
}
