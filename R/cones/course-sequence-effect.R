# course-sequence-effect.R — Course Sequence Effect
#
# Do students who took course X before course Y earn better grades in Y?
#
#   Treatment: passed X strictly before their first classifiable Y attempt.
#   Control:   took Y with no prior in-scope X pass.
#   Outcome:   pass/DFW in that one selected Y attempt.
#
# An observational comparison, never a causal estimate. Students self-select
# into completing prerequisites, so build_comparison() (branches/comparison.R)
# joins the covariates and compute_balance() reports how comparable the two
# groups actually are. The optional HS GPA band and the interactive covariate
# filters (opt$filters) narrow the pool *after* group assignment, so a user can
# watch the result move under different comparability assumptions without
# rebuilding the groups from scratch.
#
# Split from the former cones/course-impact.R on 2026-09-07. The instructor
# question that shared that file is now Later Course's gated breakdown
# (cones/downstream-outcomes.R, cones/downstream-instructor-balance.R); the
# two shared no code, only a filename.
#
#   (A RETENTION analysis, get_course_retention(), was removed 2026-08-01: it had
#   no callers, and its private .compute_retention() was shadowed at load time by
#   a same-named function in cones/course-retention.R. Course Dynamics > Retention
#   is served by get_retention_trend() in that file.)
#
# How close can the comparison get? The groups are matched step by step on
# more of what is known beforehand (high-school GPA, then credits already
# taken, then Pell and first-generation status, then ACT where on file), and
# each step reports the gap, the students who still have like students on the
# other path, and how far apart the groups still are on each measure
# (comparison_closeness()). A reader sees both what matching closes and what
# it costs in students, instead of one matched number.
#
# Depends on: build_comparison(), compute_balance(), comparison_closeness(),
#             hs_gpa_band(), entering_credit_band(), act_score_band() (branches/comparison.R)
#             prepare_course_attempts() (branches/course-attempts.R): both
#               courses' outcomes come off cedar_attempts (ADR-001 step 7)
#             cedar_longitudinal_edge() (branches/data-edges.R)

# ── Internal helpers ──────────────────────────────────────────────────────────

# NOTE: a private .advance_n_terms() lived here until 2026-08-01. It duplicated
# add_next_term_col() (R/trunk/utils.R) and got the summer case wrong
# (202460 + 70 = 202530, a code with no season). It went unnoticed because its
# only caller was the removed retention analysis. The canonical helper handles
# Summer -> Fall correctly and is what the live retention path uses.

# Apply a named list of covariate equality filters to a groups tibble.
# Students with NA in the filtered column are excluded.
# Example: filters = list(first_gen = TRUE, pell_eligible = TRUE)
.apply_covariate_filters <- function(groups, filters) {
  for (col in names(filters)) {
    val <- filters[[col]]
    if (!col %in% names(groups)) {
      message("[course-sequence-effect.R] Filter column '", col, "' not in groups — skipping.")
      next
    }
    groups <- filter(groups, !is.na(.data[[col]]) & .data[[col]] == val)
  }
  groups
}


# Summarize group covariates into a compact profile table.
#
# The academic-position figures are RECONSTRUCTED at each student's covariate_term
# (the term they took course X for treatment, course Y for control), not read off
# cedar_programs. The cumulative fields there are stamped at the data pull, so
# they describe where a student ended up rather than where they stood at the
# point of comparison — see .attach_position_covariates() in branches/comparison.R
# and the field reliability contract in AGENTS.md.
.group_profile <- function(groups) {
  groups %>%
    group_by(group) %>%
    summarize(
      n                    = n(),
      pct_first_gen        = round(100 * mean(first_gen,     na.rm = TRUE), 1),
      pct_pell             = round(100 * mean(pell_eligible, na.rm = TRUE), 1),
      mean_hs_gpa          = if ("high_school_cum_gpa"    %in% names(.))
                               round(mean(high_school_cum_gpa,    na.rm = TRUE), 2) else NA_real_,
      mean_act             = if ("unm_act_combined_score" %in% names(.))
                               round(mean(unm_act_combined_score, na.rm = TRUE), 1) else NA_real_,
      mean_cum_gpa         = if ("cum_gpa_entering" %in% names(.))
                               round(mean(cum_gpa_entering, na.rm = TRUE), 2) else NA_real_,
      # Descriptive companion: where the two groups ended up overall. Much better
      # covered than the reconstruction, and NOT a matching covariate — it is
      # measured after the outcome. See comparison.R.
      mean_current_gpa     = if ("current_unm_gpa" %in% names(.))
                               round(mean(current_unm_gpa, na.rm = TRUE), 2) else NA_real_,
      mean_credits_earned  = if ("total_credits_entering" %in% names(.))
                               round(mean(total_credits_entering, na.rm = TRUE), 1) else NA_real_,
      .groups = "drop"
    )
}




# The two groups' Y outcomes inside each cell.
.sequence_cell_rates <- function(rows, keys) {
  rows %>%
    group_by(across(all_of(c(keys, "group")))) %>%
    summarize(n = n(), n_dfw = sum(y_outcome == "dfw"), .groups = "drop") %>%
    mutate(dfw_pct = 100 * n_dfw / n) %>%
    arrange(across(all_of(keys)), desc(group))
}

# Cells are the high-school GPA band and the band of total credits entering
# (entering_credit_band(), at each student's covariate term), each group's
# rate in each: the table a reader checks the matched readings against.
.sequence_band_comparison <- function(groups, y_outcomes) {
  if (!"total_credits_entering" %in% names(groups)) {
    stop("[course-sequence-effect.R] groups lack total_credits_entering; build them with build_comparison().",
         call. = FALSE)
  }
  rows <- groups %>%
    transmute(student_id, group, band = hs_gpa_band(high_school_cum_gpa),
              credit_band = entering_credit_band(total_credits_entering)) %>%
    inner_join(y_outcomes, by = "student_id")
  list(by_band = .sequence_cell_rates(rows, "band"),
       by_cell = .sequence_cell_rates(rows, c("band", "credit_band")))
}

# What each step of the closeness ladder matches on, in order: the groups as
# they are, then the same high-school GPA band, then the same band of credits
# already taken too (students who passed X first can be at another point in
# their careers than those who did not, which the GPA band does not see), then
# the same Pell and first-generation status, then, where the applicants table
# carries ACT, the same ACT band. A value not on file is a cell of its own,
# so a student with none is matched with others with none, except for ACT:
# on file for a minority, it is matched on among the students who have a
# score, and the rest count as not kept at that step.
SEQUENCE_CLOSENESS_STEPS <- list(
  as_is   = character(0),
  hs_gpa  = "hs_gpa_band",
  credits = c("hs_gpa_band", "credit_band"),
  aid     = c("hs_gpa_band", "credit_band", "pell_key", "first_gen_key"),
  act     = c("hs_gpa_band", "credit_band", "pell_key", "first_gen_key", "act_band")
)

# What the ladder reports at every step: each group's value, and how far
# apart they still are. College GPA entering is reported and never matched
# on: a student taking X in their first term has none yet, so matching on it
# would set aside most of the first group.
SEQUENCE_CLOSENESS_MEASURES <- c(
  high_school_cum_gpa = "mean", unm_act_combined_score = "mean", cum_gpa_entering = "mean",
  total_credits_entering = "mean", pell_eligible = "share", first_gen = "share"
)

# The like-with-like reading, step by step (comparison_closeness()): how
# close the two groups get as they are matched on more, the students each
# step keeps, and the gap at each. With no ACT on the applicants table the
# ACT step is not taken and not reported as one.
.sequence_closeness <- function(groups, y_outcomes, min_band_n) {
  required <- c("high_school_cum_gpa", "total_credits_entering", "pell_eligible", "first_gen")
  missing <- setdiff(required, names(groups))
  if (length(missing) > 0L) {
    stop("[course-sequence-effect.R] groups lack ", paste(missing, collapse = ", "),
         "; build them with build_comparison() and an applicants table.", call. = FALSE)
  }
  has_act <- "unm_act_combined_score" %in% names(groups)
  steps <- if (has_act) SEQUENCE_CLOSENESS_STEPS else SEQUENCE_CLOSENESS_STEPS[names(SEQUENCE_CLOSENESS_STEPS) != "act"]
  measures <- SEQUENCE_CLOSENESS_MEASURES[names(SEQUENCE_CLOSENESS_MEASURES) %in% names(groups)]
  yes_no <- function(x) {
    x <- as.logical(x)
    if_else(is.na(x), "not on record", if_else(x, "yes", "no"))
  }
  rows <- groups %>%
    select(student_id, group, all_of(names(measures))) %>%
    mutate(hs_gpa_band = as.character(hs_gpa_band(high_school_cum_gpa)),
           credit_band = as.character(entering_credit_band(total_credits_entering)),
           pell_key = yes_no(pell_eligible), first_gen_key = yes_no(first_gen)) %>%
    inner_join(y_outcomes, by = "student_id") %>%
    mutate(event = y_outcome == "dfw")
  among <- list()
  if (has_act) {
    rows$act_band <- as.character(act_score_band(rows$unm_act_combined_score))
    rows$act_on_file <- !is.na(rows$unm_act_combined_score)
    among <- list(act = "act_on_file")
  }
  comparison_closeness(rows, steps, measures, min_band_n, among = among)
}

# ── Course Sequence Effect ────────────────────────────────────────────────────

#' Course Sequence Effect
#'
#' Compares grades in course Y between students who passed course X before
#' their first observed, classifiable Y attempt (treatment) and students whose
#' first such Y attempt occurred without a prior in-scope X pass (control).
#' Surfaces whether completing X meaningfully prepares students for Y.
#'
#' @param students cedar_registrations data frame: the comparison's covariates.
#' @param attempts The attempt measure table (`cedar_attempts`): both courses'
#'   outcomes, classified once (ADR-001 step 7).
#' @param programs cedar_programs data frame.
#' @param applicants cedar_applicants data frame, or NULL.
#' @param data_edges Optional output of [cedar_data_edges()]. Y outcomes stop at
#'   the longitudinal grade edge: the earlier of `last_enrolled_complete` and
#'   `last_graded`.
#' @param opt Named list:
#'   \describe{
#'     \item{course_x}{Character. The preparatory course. Required.}
#'     \item{course_y}{Character. The outcome course, or several codes read as
#'       one course (a course and its modular or stretch forms): a student's
#'       outcome is their earliest attempt of any of them. Required.}
#'     \item{campus}{Character vector. Optional campus filter.}
#'     \item{min_n}{Integer. Minimum students per group (default 15).}
#'     \item{filters}{Named list of covariate equality filters. Optional.}
#'     \item{hs_gpa_min, hs_gpa_max, act_min, act_max}{Optional windows on
#'       high-school GPA and ACT composite; a student with no value is left
#'       out while a window on it is active, and counted.}
#'     \item{min_band_n}{Smallest control group a cell needs to supply a
#'       rate to a matched reading (default 10).}
#'   }
#'
#' @return Named list:
#'   \describe{
#'     \item{course_x, course_y}{Course identifiers.}
#'     \item{outcomes}{Tibble: group, outcome (pass/dfw), n, pct.}
#'     \item{group_profile}{Compact covariate summary per group.}
#'     \item{balance}{From compute_balance().}
#'     \item{n_treatment, n_control}{Group sizes.}
#'     \item{control_split}{The control group by what they did in X before Y:
#'       `prior_x` (`attempted_not_passed`: a classified X attempt strictly
#'       before Y, none passed; `no_prior_attempt`), `n`, `n_dfw`, `dfw_pct`.}
#'     \item{by_term}{Per term of the Y attempt and group: `term`,
#'       `term_type`, `n`, `n_dfw`, `dfw_pct` (NA under `min_n`), oldest
#'       first. `main_term_type` is the term type holding the most students,
#'       and `n_min_term` the guard.}
#'     \item{by_hs_gpa_band}{Per high-school GPA band and group: `n`, `n_dfw`,
#'       `dfw_pct`; NULL without an applicants table.}
#'     \item{by_hs_gpa_credit_band}{The same per high-school GPA band, band
#'       of total credits entering (`credit_band`, entering_credit_band()) and
#'       group; NULL without an applicants table.}
#'     \item{closeness}{How close the two groups get as they are matched on
#'       more (comparison_closeness() over SEQUENCE_CLOSENESS_STEPS and
#'       SEQUENCE_CLOSENESS_MEASURES): each step's DFW rates, the students
#'       it keeps and the gap; each measure's values and how far apart they
#'       still are; the closest step. NULL without an applicants table.}
#'     \item{n_missing_hs_gpa_excluded, n_missing_act_excluded}{Students left
#'       out by an active window for having no value.}
#'   }
get_course_sequence_effect <- function(students, attempts, programs, applicants = NULL,
                                       opt = list(), student_terms = NULL,
                                       data_edges = NULL) {
  course_x <- opt$course_x
  course_y <- opt$course_y
  if (is.null(course_x) || is.null(course_y))
    stop("[course-sequence-effect.R] opt$course_x and opt$course_y are both required.")

  min_n  <- as.integer(opt$min_n %||% 15L)
  campus <- opt$campus
  data_edges <- data_edges %||% opt$data_edges %||% cedar_data_edges(students)
  analysis_end_term <- cedar_longitudinal_edge(data_edges, grade_dependent = TRUE)
  if (is.null(analysis_end_term)) {
    stop("[course-sequence-effect.R] No complete term with sufficiently complete grades is available.")
  }

  y_label <- paste(course_y, collapse = " or ")
  min_band_n <- as.integer(opt$min_band_n %||% 10L)
  message("[course-sequence-effect.R] get_course_sequence_effect: ", course_x, " → ", y_label)

  # Apply the delivery-campus scope once, before deriving either side of the
  # sequence. Otherwise an excluded-campus X pass can relabel an in-scope Y
  # student as treatment. Both sides are read off cedar_attempts: `outcome` is
  # the stored pass / dfw, NA for an early drop or an ungraded registration,
  # which is what "classifiable" means here.
  scoped <- prepare_course_attempts(attempts, list(course = c(course_x, course_y),
                                                   course_campus = campus)) %>%
    filter(term <= analysis_end_term, !is.na(outcome))

  # Select one Y outcome per student: the earliest in-scope term with a
  # classifiable outcome. Attempts on several campuses in that term collapse
  # to one outcome, with any DFW taking precedence over a pass.
  # One sort and each student's first row: the earliest term and, within it, a
  # DFW ahead of a pass. Asking each student in turn (a summarize() per
  # student-term, then a slice per student) was a third of the run for a large
  # pair (ISSUES M71).
  first_y <- scoped %>%
    filter(subject_course %in% course_y) %>%
    arrange(student_id, term, outcome != "dfw") %>%
    distinct(student_id, .keep_all = TRUE)
  took_y <- tibble::tibble(student_id = first_y$student_id, term_y = first_y$term,
                           y_outcome = if_else(first_y$outcome == "dfw", "dfw", "pass"))

  if (nrow(took_y) == 0)
    stop("[course-sequence-effect.R] No students found for course_y: ", y_label)

  # When did each student first pass X inside the same campus and grade edge?
  first_pass_x <- scoped %>%
    filter(subject_course %in% course_x, outcome == "pass") %>%
    arrange(student_id, term) %>%
    distinct(student_id, .keep_all = TRUE)
  passed_x <- tibble::tibble(student_id = first_pass_x$student_id, term_x = first_pass_x$term)

  # Label treatment (passed X strictly before taking Y) vs. control (took Y, no prior X)
  sequence_data <- took_y %>%
    left_join(passed_x, by = "student_id") %>%
    mutate(
      group = if_else(!is.na(term_x) & term_x < term_y, "treatment", "control")
    )

  treatment_ids <- filter(sequence_data, group == "treatment") %>% pull(student_id) %>% unique()
  pool_ids      <- filter(sequence_data, group == "control")   %>% pull(student_id) %>% unique()

  if (length(treatment_ids) < min_n || length(pool_ids) < min_n)
    stop("[course-sequence-effect.R] Groups too small (min_n = ", min_n, "). ",
         "Try a different course pair or lower min_n.")

  # Summarize the term range and gap distribution for transparency
  term_range_x <- range(
    passed_x$term_x[passed_x$student_id %in% treatment_ids], na.rm = TRUE
  )
  term_range_y <- range(took_y$term_y)

  message("[course-sequence-effect.R]   Took ", course_x, " before ", y_label, ": ",
          length(treatment_ids), " students")
  message("[course-sequence-effect.R]   ", course_x, " offered: ", term_range_x[1], "–", term_range_x[2])
  message("[course-sequence-effect.R]   ", y_label, " offered: ", term_range_y[1], "–", term_range_y[2])
  message("[course-sequence-effect.R]   Took ", y_label, " without prior ", course_x, ": ",
          length(pool_ids), " students")
  message("[course-sequence-effect.R]   Note: treatment requires passing (not just taking) ", course_x)

  # Build per-student covariate terms: treatment uses the term they took X,
  # control uses the term they took Y. This gives a meaningful GPA/credits
  # snapshot at the moment of comparison, not at their entry term years earlier.
  covariate_terms <- bind_rows(
    sequence_data %>%
      filter(group == "treatment") %>%
      transmute(student_id, covariate_term = as.integer(term_x)),
    sequence_data %>%
      filter(group == "control") %>%
      transmute(student_id, covariate_term = as.integer(term_y))
  ) %>%
    distinct(student_id, .keep_all = TRUE)

  comparison <- build_comparison(
    treatment_ids   = treatment_ids,
    pool_ids        = pool_ids,
    programs        = programs,
    applicants      = applicants,
    covariate_terms = covariate_terms,
    student_terms   = student_terms
  )
  groups <- comparison$groups
  n_dropped_by_programs <- length(treatment_ids) - comparison$n_treatment
  n_missing_hs_gpa_excluded <- 0L

  # ── GPA band filter ──────────────────────────────────────────────────────────
  # HS GPA is often imbalanced in sequence analyses because stronger students
  # self-select into completing prerequisites. Restricting both groups to a
  # common GPA window makes the comparison more defensible.
  # opt$hs_gpa_min / opt$hs_gpa_max are optional; NULL means no restriction.
  hs_gpa_min <- opt$hs_gpa_min
  hs_gpa_max <- opt$hs_gpa_max
  if (!is.null(hs_gpa_min) || !is.null(hs_gpa_max)) {
    if (!"high_school_cum_gpa" %in% names(groups)) {
      message("[course-sequence-effect.R]   GPA band requested but high_school_cum_gpa not available ",
              "(cedar_applicants may not be loaded) — skipping GPA filter.")
    } else {
      before <- nrow(groups)
      n_missing_hs_gpa_excluded <- sum(is.na(groups$high_school_cum_gpa))
      groups <- filter(groups, !is.na(high_school_cum_gpa))
      if (!is.null(hs_gpa_min))
        groups <- filter(groups, high_school_cum_gpa >= hs_gpa_min)
      if (!is.null(hs_gpa_max))
        groups <- filter(groups, high_school_cum_gpa <= hs_gpa_max)
      message("[course-sequence-effect.R]   GPA band [", hs_gpa_min %||% "-∞", ", ",
              hs_gpa_max %||% "+∞", "]: ", before, " → ", nrow(groups),
              " students; ", n_missing_hs_gpa_excluded, " missing GPA excluded")
    }
  }

  # ── ACT band filter ──────────────────────────────────────────────────────────
  # The placement measure, beside the GPA window. ACT is on file for a
  # minority of students at a test-optional institution, so the count left
  # out for having none is reported and is often most of the pool.
  act_min <- opt$act_min
  act_max <- opt$act_max
  n_missing_act_excluded <- 0L
  if (!is.null(act_min) || !is.null(act_max)) {
    if (!"unm_act_combined_score" %in% names(groups)) {
      stop("[course-sequence-effect.R] An ACT window needs the applicants table's ",
           "unm_act_combined_score, which the comparison does not carry.")
    }
    n_missing_act_excluded <- sum(is.na(groups$unm_act_combined_score))
    groups <- filter(groups, !is.na(unm_act_combined_score))
    if (!is.null(act_min)) groups <- filter(groups, unm_act_combined_score >= act_min)
    if (!is.null(act_max)) groups <- filter(groups, unm_act_combined_score <= act_max)
  }

  filters <- opt$filters %||% list()
  if (length(filters) > 0)
    groups <- .apply_covariate_filters(groups, filters)

  n_t <- sum(groups$group == "treatment")
  n_c <- sum(groups$group == "control")
  if (n_t < min_n || n_c < min_n)
    stop("[course-sequence-effect.R] Groups too small after filtering (treatment=", n_t,
         ", control=", n_c, ", min_n=", min_n, ").")

  if (!is.null(hs_gpa_min) || !is.null(hs_gpa_max) || !is.null(act_min) || !is.null(act_max) ||
      length(filters) > 0) {
    comparison$balance     <- compute_balance(groups)
    comparison$n_treatment <- n_t
    comparison$n_control   <- n_c
  }

  # Grade outcomes in the single selected Y attempt, restricted to students
  # that survived covariate construction and optional filters.
  outcomes <- sequence_data %>%
    filter(student_id %in% groups$student_id) %>%
    transmute(student_id, group, outcome = y_outcome) %>%
    group_by(group, outcome) %>%
    summarize(n = n_distinct(student_id), .groups = "drop") %>%
    group_by(group) %>%
    mutate(pct = round(100 * n / sum(n), 1)) %>%
    ungroup()

  # The control group is two different kinds of student: those who tried X
  # before Y and did not pass it, and those who never sat X before Y (placed
  # past it, transferred it in, or skipped it). Strictly earlier only: an X
  # attempt in Y's own term is not "before".
  tried_x <- scoped %>%
    filter(subject_course %in% course_x) %>%
    inner_join(took_y %>% select(student_id, term_y), by = "student_id") %>%
    filter(term < term_y) %>%
    distinct(student_id)
  final <- sequence_data %>% filter(student_id %in% groups$student_id)
  control_split <- final %>%
    filter(group == "control") %>%
    mutate(prior_x = if_else(student_id %in% tried_x$student_id, "attempted_not_passed", "no_prior_attempt")) %>%
    group_by(prior_x) %>%
    summarize(n = n(), n_dfw = sum(y_outcome == "dfw"), .groups = "drop") %>%
    mutate(dfw_pct = 100 * n_dfw / n)

  # With an applicants table, the outcome by high-school GPA and credit band,
  # and the like-with-like reading step by step.
  y_final <- final %>% select(student_id, y_outcome)
  with_hs <- "high_school_cum_gpa" %in% names(groups)
  bands <- if (with_hs) .sequence_band_comparison(groups, y_final) else list(by_band = NULL, by_cell = NULL)
  closeness <- if (with_hs) .sequence_closeness(groups, y_final, min_band_n) else NULL

  # The same two rates by the term of the Y attempt, for change over time.
  # One row per term, never per calendar year: a Fall holds new students
  # placed straight into Y and a Spring the students who passed X the term
  # before, so a year mixes two populations in proportions that change with
  # which of its terms are graded. A group under min_n in a term keeps its
  # count and has no rate.
  by_term <- final %>%
    mutate(term = as.integer(term_y), term_type = get_term_type(term)) %>%
    group_by(term, term_type, group) %>%
    summarize(n = n(), n_dfw = sum(y_outcome == "dfw"), .groups = "drop") %>%
    mutate(dfw_pct = if_else(n >= min_n, 100 * n_dfw / n, NA_real_)) %>%
    arrange(term, desc(group))
  type_sizes <- by_term %>% group_by(term_type) %>% summarize(n = sum(n), .groups = "drop") %>%
    arrange(desc(n), match(term_type, c("fall", "spring", "summer")))
  main_term_type <- type_sizes$term_type[[1]]

  message("[course-sequence-effect.R]   Sequence effect computed. Done.")

  list(
    course_x                = course_x,
    course_y                = course_y,
    outcomes                = outcomes,
    group_profile           = .group_profile(groups),
    balance                 = comparison$balance,
    n_treatment             = comparison$n_treatment,
    n_control               = comparison$n_control,
    n_took_x_before_y       = length(treatment_ids),
    n_took_y_without_x      = length(pool_ids),
    n_dropped_by_programs   = n_dropped_by_programs,
    n_missing_hs_gpa_excluded = n_missing_hs_gpa_excluded,
    n_missing_act_excluded  = n_missing_act_excluded,
    control_split           = control_split,
    by_term                 = by_term,
    main_term_type          = main_term_type,
    n_min_term              = min_n,
    by_hs_gpa_band          = bands$by_band,
    by_hs_gpa_credit_band   = bands$by_cell,
    closeness               = closeness,
    y_attempt_rule          = "earliest classifiable in-scope Y attempt per student",
    term_range_x            = term_range_x,
    term_range_y            = term_range_y,
    analysis_end_term       = analysis_end_term,
    edge_note               = cedar_longitudinal_edge_note(
      data_edges, grade_dependent = TRUE
    )
  )
}

# Null-coalescing operator - define only if not already loaded.
if (!exists("%||%")) {
  `%||%` <- function(a, b) if (!is.null(a)) a else b
}
