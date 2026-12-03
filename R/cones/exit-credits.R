# exit-credits.R — How far along were the students who left without a degree?
#
# One question: of the students whose last enrolled term is behind us and who
# hold no degree, how many credits had each earned when they stopped, and how
# many were below the GPA floor, past the credit ceiling, or ever Pell-eligible?
#
#   Last term     the student's last enrolled term at any level
#                 (cedar_student_terms' `enrolled`), to the settled edge. The
#                 level, home campus, college and department in scope are
#                 that term's (the college and department are the primary
#                 major's). A student who moved on to another level did not
#                 leave it.
#   Left          no enrollment in the two regular terms after the last term
#                 (summer is not a step), and no degree of any kind awarded
#                 (awarded_degrees(): a degree on hold or applied for is not
#                 one). Two edges
#                 decide whether that can be seen: the second regular term
#                 after the last term is at or before the settled enrollment
#                 edge, and the last term is at or before the degree edge, so
#                 a finished student whose degree is not posted yet is never
#                 read as gone. A last term past either is not judged, and is
#                 counted (`meta$n_not_judged`): it holds everyone still here.
#   Credits       total earned credits, transfer and test credit included.
#                 THE ONE SANCTIONED READ OF A PULL-STAMPED FIELD FOR A PAST
#                 TERM (field-reliability.md, "A student who has stopped"):
#                 `overall_credits_earned` is the total as of the pull of the
#                 last term's record, and a student who stopped enrolling
#                 stops earning, so the stamp is the total they left with.
#                 Where that record was pulled before the last term's grades
#                 posted (its last day of classes plus a week), the term's own
#                 credits were not yet in it and the class list's completed
#                 credits for that term are added (`credits_basis = "recorded
#                 + last term"`). A pull after the grades posted already holds
#                 them, even before the next term begins (ISSUES I108: on real
#                 data every stamp fell before the term's end or two weeks and
#                 more after it, and the late ones held the term). `inst_gpa`,
#                 `overall_credits_attempted` and `inst_credits_earned` (the
#                 part earned here; the rest came from elsewhere) are read the
#                 same way, for the same students only. None of this may be done for a student
#                 who is still enrolled, or for any term but the last.
#   Not a claim   that anyone lost aid. The floor and the ceiling are general
#                 standards (R/lists/aid_progress.R); the data has no
#                 eligibility record. Nor that a student never finished: a
#                 degree earned elsewhere is not in CEDAR.
#
# A sibling of the retention cones, not an extension: they ask who came back
# the next term; this asks who never did, and where they stood.
#
# Depends on: advance_term() (branches/cedar-terms.R)
#             scope_student_terms() (branches/student-terms.R)
#             cedar_longitudinal_edge() (branches/data-edges.R)
#             EXIT_* (lists/aid_progress.R)

# How often "away two regular terms with no degree" was not the end: of the
# enrolled student-terms in scope followed by two regular terms away and no
# degree by then, how many were followed by a later enrollment. Only terms
# with `window` further regular terms settled after the two are read, so each
# had time to show a return. The page's caveat on its newest last terms.
.exit_later_return <- function(enrolled, awarded, edge, opt) {
  window <- as.integer(opt$return_window %||% 4L)
  key <- function(id, term) paste(id, term)
  here <- key(enrolled$student_id, enrolled$term)
  rows <- scope_student_terms(enrolled, opt$student_level, opt$campus, opt$college, opt$dept_code)
  last_term <- enrolled %>% group_by(student_id) %>% summarize(last_term = max(term), .groups = "drop")
  first_degree <- awarded %>% arrange(degree_term) %>% distinct(student_id, .keep_all = TRUE)
  gaps <- rows %>%
    transmute(student_id, term, second = advance_term(term, 2L)) %>%
    filter(advance_term(term, 2L + window) <= edge,
           !key(student_id, advance_term(term, 1L)) %in% here, !key(student_id, second) %in% here) %>%
    left_join(first_degree, by = "student_id", relationship = "many-to-one") %>%
    filter(is.na(degree_term) | degree_term > second) %>%
    left_join(last_term, by = "student_id", relationship = "many-to-one")
  list(n = nrow(gaps), n_returned = sum(gaps$last_term > gaps$second), window = window,
       through = if (nrow(gaps) > 0L) max(gaps$term) else NA_integer_)
}

#' Students who left without a degree, by credits at their last term
#'
#' @param student_terms `cedar_student_terms`.
#' @param programs `cedar_programs`: the last term's stamped totals and Pell.
#' @param degrees `cedar_degrees`.
#' @param terms `cedar_terms` (`term`, `end_date`), to tell a record pulled
#'   before the last term's grades posted.
#' @param opt `data_edges` (required, with `last_enrolled_complete` and
#'   `last_degree`), `student_level` (level codes of the last term; NULL keeps
#'   all), `campus` (home campuses in the last term; NULL keeps all),
#'   `college` (colleges of the last term's primary major, which then needs
#'   `primary_college_code` on `student_terms`; NULL keeps all), `dept_code`
#'   (departments of that major, which needs `primary_dept_code`; NULL keeps
#'   all; the level, campus, college and department go through
#'   [scope_student_terms()]),
#'   `first_exit_term` (earliest last term kept; NULL keeps all), `breaks`
#'   (band lower edges), `gpa_floor`, `credit_ceiling`, `min_n` (smallest band
#'   given a rate; default 30), `return_window` (regular terms a past absence
#'   is given to show a return, for `meta$later_return`; default 4),
#'   `grades_post_days` (days after the last term's end by which its grades
#'   are in a stamp; default 7).
#'   `meta$later_return` is `n` (student-terms followed by two regular terms
#'   away with no degree), `n_returned` (followed by a later enrollment),
#'   `window` and `through` (the latest such term read).
#' @return list(`students` one row per student who left: `student_id`,
#'   `exit_term`, `primary_major_code`, `student_campus`, `credits`,
#'   `credits_here` (the part earned at this institution),
#'   `credits_basis`, `band`, `gpa`, `gpa_below`, `attempted`, `over_ceiling`,
#'   `flagged` (either line), `group` (the one of the three groups the
#'   Graduation views follow that the student left in, `graduation_group()`;
#'   NA for a student in none), `ever_pell`, `applied_to_graduate` (a pending
#'   graduation application for a term after the last one); `bands` one row per band, in order,
#'   then "Not recorded": `n`, `share_pct`, and for Pell, the floor, the
#'   ceiling and either a count, the number known and a rate, NA under
#'   `min_n`; `past_ceiling` one row, the students with `credit_ceiling`
#'   attempted credits or more whatever they earned: `n`, `share_pct` (of
#'   everyone who left) and the same for Pell and the floor; `groups` one row
#'   per group of `GRADUATION_GROUPS`, in its order, the students who left in
#'   it: `group`, `n`, `share_pct` and the same for Pell and the floor;
#'   `finished` one
#'   row per student who stopped at the level holding a degree, at the last
#'   term at the level (so a graduate who went on to another level is in it,
#'   and `meta$n_with_degree` counts fewer): `student_id`, `exit_term`,
#'   `primary_major_code`; `by_term` one row
#'   per last term and band: `n`; `meta`).
get_exit_credits <- function(student_terms, programs, degrees, terms, opt = list()) {
  need <- list(
    student_terms = c("student_id", "term", "enrolled", "student_level", "student_campus",
                      "primary_major_code", "completed_unm_credits", "attempted_unm_credits"),
    programs = c("student_id", "term", "overall_credits_earned", "overall_credits_attempted",
                 "inst_credits_earned", "inst_gpa", "pell_eligible", "as_of_date"),
    degrees = c("student_id", "term"),
    terms = c("term", "end_date")
  )
  have <- list(student_terms = student_terms, programs = programs, degrees = degrees, terms = terms)
  for (name in names(need)) {
    missing <- setdiff(need[[name]], names(have[[name]]))
    if (length(missing) > 0L) {
      stop("[exit-credits.R] ", name, " lacks ", paste(missing, collapse = ", "), call. = FALSE)
    }
  }
  edge <- cedar_longitudinal_edge(opt$data_edges)
  degree_edge <- opt$data_edges[["last_degree"]]
  if (is.null(edge) || is.null(degree_edge)) {
    stop("[exit-credits.R] opt$data_edges needs a settled enrollment edge and a degree edge.", call. = FALSE)
  }
  breaks <- opt$breaks %||% EXIT_CREDIT_BREAKS
  labels <- exit_credit_band_labels(breaks)
  gpa_floor <- opt$gpa_floor %||% EXIT_GPA_FLOOR
  ceiling <- opt$credit_ceiling %||% EXIT_CREDIT_CEILING
  min_n <- as.integer(opt$min_n %||% 30L)

  enrolled <- student_terms %>% filter(enrolled, term <= edge) %>% mutate(term = as.integer(term))
  if (nrow(enrolled) == 0L) {
    stop("[exit-credits.R] no enrolled student-term at or before the settled edge.", call. = FALSE)
  }
  last <- enrolled %>%
    arrange(student_id, desc(term)) %>%
    distinct(student_id, .keep_all = TRUE)
  last <- scope_student_terms(last, opt$student_level, opt$campus, opt$college, opt$dept_code)
  if (!is.null(opt$first_exit_term)) last <- last %>% filter(term >= opt$first_exit_term)

  # Opportunity edge: two regular terms of follow-up settled, and the last
  # term's degrees posted.
  judged <- advance_term(last$term, 2L) <= edge & last$term <= degree_edge
  n_not_judged <- sum(!judged)
  last <- last[judged, , drop = FALSE]
  awarded_terms <- awarded_degrees(degrees) %>% filter(degree_term <= degree_edge)
  later_return <- .exit_later_return(enrolled, awarded_terms, edge, opt)
  awarded <- awarded_terms %>% distinct(student_id)
  n_with_degree <- sum(last$student_id %in% awarded$student_id)
  left <- last %>% anti_join(awarded, by = "student_id")
  # Stopped at this level holding a degree: who the students who left are set
  # against, by the major of their last term at the level. A graduate who went
  # on to another level here finished this one, so the term is the last at
  # the level, under the same scope, window and opportunity edge as `last`.
  finished <- scope_student_terms(enrolled %>% semi_join(awarded, by = "student_id"), opt$student_level) %>%
    arrange(student_id, desc(term)) %>%
    distinct(student_id, .keep_all = TRUE)
  finished <- scope_student_terms(finished, NULL, opt$campus, opt$college, opt$dept_code)
  if (!is.null(opt$first_exit_term)) finished <- finished %>% filter(term >= opt$first_exit_term)
  finished <- finished %>%
    filter(advance_term(term, 2L) <= edge, term <= degree_edge) %>%
    transmute(student_id, exit_term = term, primary_major_code)
  cedar_debug("[exit-credits.R] ", nrow(left), " left without a degree; ", n_with_degree,
              " with one; ", n_not_judged, " not judged")

  # Left, with a graduation application on file for a later term: not a
  # degree, and not quite gone either. Counted, so the page can say so.
  applied <- if ("graduation_status" %in% names(degrees)) {
    pending_degrees(degrees) %>%
      inner_join(left %>% select(student_id, term), by = "student_id", relationship = "many-to-one") %>%
      filter(degree_term > term) %>%
      pull(student_id) %>% unique()
  } else character(0)

  first_known <- function(x) { x <- x[!is.na(x)]; if (length(x) == 0L) NA_real_ else as.numeric(max(x)) }
  stamped <- programs %>%
    mutate(term = as.integer(term)) %>%
    semi_join(left, by = c("student_id", "term")) %>%
    group_by(student_id, term) %>%
    summarize(recorded = first_known(overall_credits_earned),
              recorded_attempted = first_known(overall_credits_attempted),
              recorded_here = first_known(inst_credits_earned),
              gpa = first_known(inst_gpa),
              # No rows, no groups: summarize() still evaluates once.
              as_of = if (n() == 0L) as.Date(NA) else max(as_of_date), .groups = "drop")
  pell <- programs %>%
    semi_join(left, by = "student_id") %>%
    group_by(student_id) %>%
    summarize(ever_pell = if (all(is.na(pell_eligible))) NA else any(pell_eligible %in% TRUE), .groups = "drop")
  grades_post_days <- as.integer(opt$grades_post_days %||% 7L)
  term_end <- terms %>% transmute(term = as.integer(term), term_end = as.Date(end_date))

  students <- left %>%
    left_join(stamped, by = c("student_id", "term"), relationship = "one-to-one") %>%
    left_join(pell, by = "student_id", relationship = "one-to-one") %>%
    left_join(term_end, by = "term", relationship = "many-to-one") %>%
    mutate(
      # The record predates the last term's grades: its own credits were not
      # in the stamp yet. A stamp after the grades posted already holds them,
      # even when the next term has not begun (I108). An unknown end is not a
      # reason to add them.
      early = !is.na(as_of) & !is.na(term_end) & as.Date(as_of) < term_end + grades_post_days,
      credits = recorded + if_else(early, coalesce(as.numeric(completed_unm_credits), 0), 0),
      attempted = recorded_attempted + if_else(early, coalesce(as.numeric(attempted_unm_credits), 0), 0),
      credits_here = recorded_here + if_else(early, coalesce(as.numeric(completed_unm_credits), 0), 0),
      credits_basis = case_when(is.na(recorded) ~ NA_character_,
                                early ~ "recorded + last term",
                                TRUE ~ "recorded"),
      band = factor(if_else(is.na(credits), "Not recorded",
                            labels[findInterval(credits, breaks) + 1L]),
                    levels = c(labels, "Not recorded")),
      gpa_below = gpa < gpa_floor,
      over_ceiling = attempted >= ceiling,
      flagged = case_when(gpa_below %in% TRUE | over_ceiling %in% TRUE ~ TRUE,
                          is.na(gpa_below) | is.na(over_ceiling) ~ NA,
                          TRUE ~ FALSE)
    ) %>%
    transmute(student_id, exit_term = term, primary_major_code, student_campus, credits, credits_here,
              credits_basis, band, gpa, gpa_below, attempted, over_ceiling, flagged,
              group = graduation_group(credits, over_ceiling), ever_pell,
              applied_to_graduate = student_id %in% applied)

  rate <- function(hit, known) if_else(known >= min_n, 100 * hit / known, NA_real_)
  # The standing counts of a set of students (grouped, or one set), each rate
  # over the students it is known for and a share of everyone who left.
  count_standing <- function(rows) {
    rows %>%
      summarize(
        n = n(),
        n_pell = sum(ever_pell %in% TRUE), n_pell_known = sum(!is.na(ever_pell)),
        n_gpa_below = sum(gpa_below %in% TRUE), n_gpa_known = sum(!is.na(gpa_below)),
        n_over_ceiling = sum(over_ceiling %in% TRUE), n_ceiling_known = sum(!is.na(over_ceiling)),
        n_flagged = sum(flagged %in% TRUE), n_flag_known = sum(!is.na(flagged)),
        .groups = "drop"
      ) %>%
      mutate(share_pct = if (nrow(students) > 0L) 100 * n / nrow(students) else NA_real_,
             pell_pct = rate(n_pell, n_pell_known),
             gpa_below_pct = rate(n_gpa_below, n_gpa_known),
             over_ceiling_pct = rate(n_over_ceiling, n_ceiling_known),
             flagged_pct = rate(n_flagged, n_flag_known))
  }
  bands <- students %>%
    group_by(band, .drop = FALSE) %>%
    count_standing() %>%
    filter(band != "Not recorded" | n > 0L) %>%
    select(band, n, share_pct, n_pell, n_pell_known, pell_pct, n_gpa_below, n_gpa_known,
           gpa_below_pct, n_over_ceiling, n_ceiling_known, over_ceiling_pct, n_flagged,
           n_flag_known, flagged_pct)
  # The students at the attempted-credit ceiling or past it, as one set: they
  # sit in several earned-credit bands, so they are a row of their own and not
  # a column beside each band.
  past_ceiling <- students %>%
    filter(over_ceiling %in% TRUE) %>%
    count_standing() %>%
    select(n, share_pct, n_pell, n_pell_known, pell_pct, n_gpa_below, n_gpa_known, gpa_below_pct)

  # The three groups the Graduation views follow: a student is in one or in
  # none, so unlike the ceiling's row these add to no more than everyone.
  groups <- students %>%
    filter(!is.na(group)) %>%
    mutate(group = factor(group, levels = GRADUATION_GROUPS$group)) %>%
    group_by(group, .drop = FALSE) %>%
    count_standing() %>%
    transmute(group = as.character(group), n, share_pct, n_pell, n_pell_known, pell_pct, n_gpa_below, n_gpa_known,
              gpa_below_pct)

  list(
    students = students,
    bands = bands,
    past_ceiling = past_ceiling,
    groups = groups,
    finished = finished,
    by_term = students %>% count(exit_term, band, name = "n") %>% arrange(exit_term, band),
    meta = list(
      edge = edge, degree_edge = degree_edge,
      first_exit_term = if (nrow(students) > 0L) min(students$exit_term) else NA_integer_,
      last_exit_term = if (nrow(students) > 0L) max(students$exit_term) else NA_integer_,
      n_left = nrow(students), n_with_degree = n_with_degree, n_not_judged = n_not_judged,
      n_last_term_added = sum(students$credits_basis %in% "recorded + last term"),
      n_applied_to_graduate = sum(students$applied_to_graduate),
      later_return = later_return,
      breaks = breaks, gpa_floor = gpa_floor, credit_ceiling = ceiling, min_n = min_n
    )
  )
}
