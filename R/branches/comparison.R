# comparison.R — Comparison Group Builder
#
# Builds labeled treatment/control student groups for observational studies.
# Handles covariate joining from cedar_programs and (optionally) cedar_applicants,
# and computes a balance table with standardized mean differences (SMDs).
#
# The *caller* (cone) is responsible for defining who is in the treatment group
# and who is eligible for the control pool. This branch handles joining,
# labeling, and balance reporting only.
#
# Use cases (cones/course-sequence-effect.R, cones/downstream-instructor-balance.R):
#   - Retention:   took course X vs. eligible pool who didn't
#   - Sequence:    took X before Y vs. took Y without prior X
#   - Instructor:  had instructor A in X vs. instructor B, then took Y
#
# Depends on: nothing in cedar domain — pure data joining + statistics.

# ── build_comparison ──────────────────────────────────────────────────────────

#' Build a labeled treatment/control tibble with covariates and balance stats
#'
#' Joins covariates from cedar_programs at each student's reference term and
#' optionally cedar_applicants. Returns labeled groups and a balance table
#' with standardized mean differences so the caller can assess comparability.
#'
#' By default, covariates are pulled at the student's entry term (first term
#' in the system). Callers can pass \code{covariate_terms} to use a specific
#' term per student instead — e.g., the term they took course X — which gives
#' a more meaningful snapshot of GPA and credits at the point of comparison.
#'
#' @param treatment_ids Character vector of student IDs in the treatment group.
#' @param pool_ids Character vector of eligible control student IDs.
#'   Must already exclude treatment_ids and any ineligible students.
#' @param programs cedar_programs data frame.
#' @param applicants cedar_applicants data frame, or NULL to skip admissions covariates.
#' @param students cedar_registrations data frame, used to determine each student's
#'   entry term (first term with any enrollment). If NULL, entry term is derived
#'   from programs instead.
#' @param covariate_terms Optional named integer vector or two-column tibble
#'   (student_id, covariate_term) giving the term at which to pull program
#'   covariates for each student. Overrides the entry-term default for any
#'   student present in this argument; students not listed fall back to entry term.
#'
#' @return Named list:
#'   \describe{
#'     \item{groups}{Tibble: student_id, group ("treatment"/"control"),
#'       entry_term, and all available covariates.}
#'     \item{balance}{Named list from compute_balance(): smd_table and categorical.}
#'     \item{n_treatment}{Integer. Students in treatment group.}
#'     \item{n_control}{Integer. Students in control group.}
#'   }
build_comparison <- function(treatment_ids, pool_ids, programs,
                              applicants = NULL,
                              covariate_terms = NULL, student_terms = NULL) {
  message("[comparison.R] Building comparison groups...")
  message("[comparison.R]   Treatment: ", length(treatment_ids), " students")
  message("[comparison.R]   Control pool: ", length(pool_ids), " students")

  if (length(treatment_ids) == 0) stop("[comparison.R] treatment_ids is empty.")
  if (length(pool_ids) == 0)      stop("[comparison.R] pool_ids is empty.")

  all_ids <- union(treatment_ids, pool_ids)

  # Entry term: the student's first enrolled term on cedar_student_terms, or
  # the first programs term without the table. Used where covariate_terms
  # doesn't cover a student.
  if (!is.null(student_terms) && nrow(student_terms) > 0) {
    entry_terms <- student_terms %>%
      filter(student_id %in% all_ids, enrolled) %>%
      group_by(student_id) %>%
      summarize(covariate_term = as.integer(min(term, na.rm = TRUE)), .groups = "drop")
  } else {
    entry_terms <- programs %>%
      filter(student_id %in% all_ids) %>%
      group_by(student_id) %>%
      summarize(covariate_term = min(term, na.rm = TRUE), .groups = "drop")
  }

  # Override with caller-supplied covariate_terms where provided.
  # covariate_terms should be a tibble with columns (student_id, covariate_term).
  if (!is.null(covariate_terms)) {
    if (is.numeric(covariate_terms)) {
      # Named vector form: names are student_ids, values are terms
      covariate_terms <- tibble(
        student_id     = names(covariate_terms),
        covariate_term = as.integer(covariate_terms)
      )
    }
    entry_terms <- entry_terms %>%
      rows_update(covariate_terms, by = "student_id", unmatched = "ignore")
    message("[comparison.R]   Covariate terms: using caller-supplied terms for ",
            nrow(covariate_terms), " students (GPA/credits at course time, not entry term)")
  } else {
    message("[comparison.R]   Covariate terms: using entry term for all students")
  }

  # Covariates from cedar_programs at the reference term per student.
  # For each student, find the program record closest to (but not exceeding) their
  # covariate_term — handles cases where the exact term has no program record.
  prog_covs <- programs %>%
    filter(student_id %in% all_ids) %>%
    inner_join(entry_terms, by = "student_id") %>%
    filter(term <= covariate_term) %>%
    # Each student's latest such record: one sort and the first row a student
    # has, where a slice per student took a tenth of a large comparison.
    arrange(desc(term)) %>%
    distinct(student_id, .keep_all = TRUE) %>%
    arrange(student_id) %>%
    select(
      student_id, covariate_term,
      student_population, student_classification, student_level, student_campus,
      first_gen, pell_eligible, ipeds_race, gender, time_status,
      residency, academic_standing,
      # Kept DESCRIPTIVE, never as a matching covariate — see the note below and
      # the continuous_cols list in compute_balance().
      current_unm_gpa = inst_gpa
    )
  # A table of its own, built from its columns: the declarations table's
  # stamps (its schema version) describe that table and are not carried on.
  prog_covs <- tibble::tibble(!!!prog_covs)

  groups <- prog_covs %>%
    mutate(group = if_else(student_id %in% treatment_ids, "treatment", "control"))

  # WHY `current_unm_gpa` IS DESCRIPTIVE AND NOT A COVARIATE
  #
  # It is Banner's Institution GPA, stamped at the data pull — the student's UNM
  # cumulative GPA *today*, not at the covariate term. It is a perfectly good
  # answer to "how strong is this student overall", and it is the better of the
  # two on coverage: it is populated for 166,859 students against 41,016 for the
  # reconstruction (25%), because the reconstruction loses left-truncated
  # students, first graded terms, and any UNM coursework predating the window.
  # So it earns a place in the group profile.
  #
  # What it cannot do is certify balance. It is measured after the treatment AND
  # after the outcome, so balancing on it partially balances on the outcome and
  # biases the estimated effect toward zero. That is structural, not a precision
  # problem: measured against the reconstruction it sits a median 0.142 away, but
  # the gap is worst at a student's FIRST term (0.220; 44.8% differ by >0.25),
  # which is exactly where sequencing questions are asked, and the signed error
  # grows from +0.005 to +0.081 across a career because the frozen value keeps
  # folding in later work.
  #
  # Hence: shown in the profile, excluded from continuous_cols.

  # Academic-position covariates are reconstructed, not read off cedar_programs.
  #
  # `inst_gpa`, `overall_credits_earned` and `inst_credits_attempted` are stamped
  # as of the data pull onto every historical row, so the "closest record at or
  # before covariate_term" logic above returns the same number whichever term it
  # lands on. Matching on them means matching on where each student ENDED UP,
  # which for any outcome measured after the covariate term is partly the outcome
  # itself — and the balance table would then certify balance on a variable never
  # measured at the point of comparison. Measured: `inst_gpa` is identical across
  # every term of a student's own history for 67.8% of students with 5+ terms.
  # See the field reliability contract in AGENTS.md.
  groups <- .attach_position_covariates(groups, programs, student_terms)

  # Optionally join cedar_applicants covariates.
  # high_school_cum_gpa values > 5.5 are data artifacts (unscaled/weighted GPA) — capped.
  if (!is.null(applicants) && nrow(applicants) > 0) {
    message("[comparison.R]   Joining cedar_applicants covariates...")
    appl_covs <- applicants %>%
      filter(student_id %in% all_ids) %>%
      group_by(student_id) %>%
      slice(1) %>%
      ungroup() %>%
      select(student_id, any_of(c(
        "admissions_population", "high_school_cum_gpa", "unm_act_combined_score",
        "transfer_gpa", "high_school_self_reported_gpa", "current_age", "state_admit"
      ))) %>%
      mutate(across(
        any_of("high_school_cum_gpa"),
        ~ if_else(.x > 5.5 | .x <= 0, NA_real_, .x)
      ))

    groups <- left_join(groups, appl_covs, by = "student_id")
  }

  n_treatment <- sum(groups$group == "treatment")
  n_control   <- sum(groups$group == "control")
  message("[comparison.R]   Matched — treatment: ", n_treatment,
          "  control: ", n_control)

  balance <- compute_balance(groups)

  flagged_covs <- balance$smd_table %>%
    filter(balance_band == "substantial") %>%
    pull(covariate)
  if (length(flagged_covs) > 0) {
    message("[comparison.R]   WARNING: substantial observed covariate differences (|SMD| > 0.25) on: ",
            paste(flagged_covs, collapse = ", "),
            ". Groups may not be comparable on these dimensions.")
  }

  list(
    groups      = groups,
    balance     = balance,
    n_treatment = n_treatment,
    n_control   = n_control
  )
}


# ── .attach_position_covariates ───────────────────────────────────────────────

#' Reconstructed academic-position covariates at the covariate term
#'
#' Replaces the three banned cumulative fields with values rebuilt from the
#' per-term series, joined at each student's own `covariate_term`:
#'
#'   `cum_gpa_entering`       from [build_gpa_timeline()]     (was `inst_gpa`)
#'   `unm_credits_entering`   from [build_credit_timeline()]  (was `inst_credits_attempted`)
#'   `total_credits_entering` from [build_credit_timeline()]  (was `overall_credits_earned`)
#'
#' All three are *entering* values — the student's record walking into the term
#' where the comparison happens. An "after" value would include the term's own
#' coursework, which in a course-effect study is the outcome being measured.
#'
#' Any input that is unavailable yields NA columns rather than a fallback to the
#' frozen field: an absent covariate weakens a match visibly, a wrong one does
#' not. Left-truncated students get NA for the same reason — their running totals
#' start mid-career.
#'
#' @param groups Tibble with `student_id` and `covariate_term`.
#' @param students cedar_registrations, or NULL.
#' @param programs cedar_programs, for the transfer block.
#' @param student_terms cedar_student_terms, or NULL.
#' @return `groups` with the three columns added.
#' @keywords internal
.attach_position_covariates <- function(groups, programs, student_terms) {

  ids <- unique(groups$student_id)

  if (is.null(student_terms) || nrow(student_terms) == 0) {
    message("[comparison.R]   No student_terms table — cumulative GPA and credit covariates ",
            "unavailable. Pass student_terms = cedar_student_terms.")
    groups$cum_gpa_entering       <- NA_real_
    groups$unm_credits_entering   <- NA_real_
    groups$total_credits_entering <- NA_real_
  } else {
    # --- Cumulative GPA entering the covariate term (the table's grade points) ---
    gpa_tl <- build_gpa_timeline(student_terms, opt = list(student_ids = ids))
    groups <- groups %>%
      attach_gpa_position(gpa_tl, term_col = "covariate_term") %>%
      mutate(
        cum_gpa_entering = if_else(timeline_valid, gpa_entering, NA_real_)
      ) %>%
      select(-gpa_entering, -timeline_valid)

    # --- Credit position entering the covariate term ---
    credit_tl <- build_credit_timeline(
      student_terms, programs = programs, opt = list(student_ids = ids))
    groups <- groups %>%
      left_join(
        credit_tl %>%
          filter(timeline_valid) %>%
          select(student_id, covariate_term = term,
                 unm_credits_entering, total_credits_entering),
        by = c("student_id", "covariate_term"))
  }

  n_gpa <- sum(!is.na(groups$cum_gpa_entering))
  message("[comparison.R]   Position covariates: cumulative GPA for ", n_gpa,
          " of ", nrow(groups), " students; credits for ",
          sum(!is.na(groups$total_credits_entering)), ".")

  groups
}


# ── compute_balance ───────────────────────────────────────────────────────────

# Classify an absolute standardized mean difference for display and audit.
# Exact 0.10 and 0.25 values stay in the review band; only values above 0.25
# retain the legacy `flagged` warning.
classify_smd_balance <- function(smd) {
  dplyr::case_when(
    is.na(smd) ~ "unavailable",
    abs(smd) < 0.10 ~ "small",
    abs(smd) <= 0.25 ~ "review",
    TRUE ~ "substantial"
  )
}


summarize_smd_balance <- function(balance_band) {
  observed <- balance_band[balance_band != "unavailable"]
  if (length(observed) == 0L) return("unavailable")
  if (any(observed == "substantial")) return("substantial")
  if (any(observed == "review")) return("review")
  "small"
}


#' Compute covariate balance between treatment and control groups
#'
#' For binary and continuous covariates, computes group means/proportions and
#' standardized mean differences (SMDs). Absolute SMDs below 0.10 are classified
#' as small observed differences, values from 0.10 through 0.25 require review,
#' and values above 0.25 are classified as substantial observed differences.
#' These descriptive bands do not establish comparability or remove confounding.
#'
#' SMD formulas:
#'   Binary:     (p_t - p_c) / sqrt(p_bar * (1 - p_bar))
#'   Continuous: (mu_t - mu_c) / sqrt((var_t + var_c) / 2)
#'
#' Categorical covariates (ipeds_race, time_status, etc.) are returned as
#' frequency distributions rather than SMDs — proportions don't reduce to
#' a single meaningful scalar.
#'
#' @param groups Tibble from build_comparison() with a "group" column.
#' @return Named list:
#'   \describe{
#'     \item{smd_table}{Tibble sorted by |SMD| descending: covariate, type,
#'       n_treatment, n_control, value_treatment, value_control, unit, smd,
#'       balance_band, flagged. SMD retains full precision; display layers round it.}
#'     \item{categorical}{Named list of frequency tibbles for categorical covariates.}
#'     \item{overall_balance}{The most serious observed SMD band, or unavailable
#'       when no SMD can be estimated.}
#'   }
compute_balance <- function(groups) {
  treatment <- filter(groups, group == "treatment")
  control   <- filter(groups, group == "control")

  binary_cols <- intersect(
    c("first_gen", "pell_eligible"),
    names(groups)
  )
  continuous_cols <- intersect(
    # cum_gpa_entering / *_credits_entering are reconstructed at the covariate
    # term (see .attach_position_covariates). `current_unm_gpa` is deliberately
    # absent and must not be added: it is measured at the data pull, after the
    # treatment and after the outcome, so balancing on it certifies a
    # comparability that was never measured and shrinks the effect toward zero.
    # It is shown in the group profile instead.
    c("cum_gpa_entering", "high_school_cum_gpa", "unm_act_combined_score",
      "transfer_gpa", "current_age",
      "unm_credits_entering", "total_credits_entering"),
    names(groups)
  )
  categorical_cols <- intersect(
    c("ipeds_race", "gender", "time_status", "residency",
      "admissions_population", "student_population", "student_classification"),
    names(groups)
  )

  smd_rows <- list()

  for (col in binary_cols) {
    p_t   <- mean(treatment[[col]], na.rm = TRUE)
    p_c   <- mean(control[[col]],   na.rm = TRUE)
    p_bar <- (p_t + p_c) / 2
    denom <- sqrt(p_bar * (1 - p_bar))
    smd   <- if (!is.na(denom) && denom > 0) (p_t - p_c) / denom else NA_real_
    balance_band <- classify_smd_balance(smd)
    smd_rows[[col]] <- tibble(
      covariate       = col,
      type            = "binary",
      n_treatment     = sum(!is.na(treatment[[col]])),
      n_control       = sum(!is.na(control[[col]])),
      value_treatment = round(p_t * 100, 1),
      value_control   = round(p_c * 100, 1),
      unit            = "%",
      smd             = smd,
      balance_band    = balance_band,
      flagged         = balance_band == "substantial"
    )
  }

  for (col in continuous_cols) {
    mu_t  <- mean(treatment[[col]], na.rm = TRUE)
    mu_c  <- mean(control[[col]],   na.rm = TRUE)
    var_t <- var(treatment[[col]],  na.rm = TRUE)
    var_c <- var(control[[col]],    na.rm = TRUE)
    denom <- sqrt((coalesce(var_t, 0) + coalesce(var_c, 0)) / 2)
    smd   <- if (!is.na(denom) && denom > 0) (mu_t - mu_c) / denom else NA_real_
    balance_band <- classify_smd_balance(smd)
    smd_rows[[col]] <- tibble(
      covariate       = col,
      type            = "continuous",
      n_treatment     = sum(!is.na(treatment[[col]])),
      n_control       = sum(!is.na(control[[col]])),
      value_treatment = round(mu_t, 2),
      value_control   = round(mu_c, 2),
      unit            = "mean",
      smd             = smd,
      balance_band    = balance_band,
      flagged         = balance_band == "substantial"
    )
  }

  # A groups tibble can legitimately carry no SMD-able covariate (all of its
  # columns categorical). bind_rows(list()) then returns a 0x0 tibble with no
  # `smd` column and arrange() errors on it, so build the empty shape
  # explicitly. This is a real empty result, not a fallback masking a failure.
  smd_table <- if (length(smd_rows) == 0) {
    tibble(
      covariate = character(), type = character(),
      n_treatment = integer(), n_control = integer(),
      value_treatment = numeric(), value_control = numeric(),
      unit = character(), smd = numeric(), balance_band = character(),
      flagged = logical()
    )
  } else {
    bind_rows(smd_rows) %>% arrange(desc(abs(smd)))
  }

  categorical_dist <- lapply(categorical_cols, function(col) {
    bind_rows(
      treatment %>%
        count(value = .data[[col]]) %>%
        mutate(group = "treatment", pct = round(100 * n / sum(n), 1)),
      control %>%
        count(value = .data[[col]]) %>%
        mutate(group = "control",   pct = round(100 * n / sum(n), 1))
    )
  })
  names(categorical_dist) <- categorical_cols

  list(
    smd_table = smd_table,
    categorical = categorical_dist,
    overall_balance = summarize_smd_balance(smd_table$balance_band)
  )
}


# Null-coalescing operator - define only if not already loaded.
if (!exists("%||%")) {
  `%||%` <- function(a, b) if (!is.null(a)) a else b
}

# ── High-school GPA bands ─────────────────────────────────────────────────────
# The one banding every like-with-like comparison uses (Course Sequence, the
# similar-students course effect). A missing GPA is its own band, never
# dropped: who has no GPA on file is not random.
CEDAR_HS_GPA_BREAKS <- c(2.75, 3.25, 3.75)
CEDAR_HS_GPA_BANDS  <- c("2.75 or lower", "2.76 to 3.25", "3.26 to 3.75", "above 3.75", "not on file")

#' The high-school GPA band of each value
#'
#' @param gpa Numeric high-school GPAs; NA is "not on file".
#' @return A factor over `CEDAR_HS_GPA_BANDS`.
hs_gpa_band <- function(gpa) {
  band <- CEDAR_HS_GPA_BANDS[findInterval(gpa, CEDAR_HS_GPA_BREAKS, left.open = TRUE) + 1L]
  factor(if_else(is.na(gpa), "not on file", band), levels = CEDAR_HS_GPA_BANDS)
}

# ── ACT bands ────────────────────────────────────────────────────────────────
# The ACT composite in bands of about three points, for matching like with
# like where a score is on file; a student with none is a band of their own.
CEDAR_ACT_BREAKS <- c(18, 21, 24, 27)
CEDAR_ACT_BANDS  <- c("17 or lower", "18 to 20", "21 to 23", "24 to 26", "27 or higher", "not on file")

#' The ACT band of each composite score
#'
#' @param score Numeric ACT composite, 1 to 36; NA is "not on file".
#' @return A factor over `CEDAR_ACT_BANDS`.
act_score_band <- function(score) {
  band <- CEDAR_ACT_BANDS[findInterval(score, CEDAR_ACT_BREAKS) + 1L]
  factor(if_else(is.na(score), "not on file", band), levels = CEDAR_ACT_BANDS)
}

# ── Entering-GPA bands ────────────────────────────────────────────────────────
# A continuing student's GPA entering a term (build_gpa_timeline()'s
# gpa_entering), for comparisons within like students. No "not on file" band:
# a first-term student has no entering GPA, and a reader leaves them out or
# reads them apart.
CEDAR_ENTERING_GPA_BREAKS <- c(2.5, 3.0, 3.5)
CEDAR_ENTERING_GPA_BANDS  <- c("below 2.5", "2.5 to 2.99", "3.0 to 3.49", "3.5 or higher")

#' The entering-GPA band of each value
#'
#' @param gpa Numeric entering GPAs; NA stops (a band is for a known GPA).
#' @return A factor over `CEDAR_ENTERING_GPA_BANDS`.
entering_gpa_band <- function(gpa) {
  if (anyNA(gpa)) stop("[comparison.R] entering_gpa_band(): a missing GPA has no band.", call. = FALSE)
  factor(CEDAR_ENTERING_GPA_BANDS[findInterval(gpa, CEDAR_ENTERING_GPA_BREAKS) + 1L],
         levels = CEDAR_ENTERING_GPA_BANDS)
}

# ── Entering-credit bands ─────────────────────────────────────────────────────
# Total credits entering a term (build_credit_timeline()'s
# total_credits_entering: attempted credits here plus transfer credit, I91),
# in 30-credit bands, about a year of full-time study each, for comparisons
# within students equally far along. A student whose running total cannot be
# rebuilt (timeline_valid FALSE, or no cedar_student_terms) is "not on record":
# a band of its own, read apart, never a guess.
CEDAR_ENTERING_CREDIT_BREAKS <- c(30, 60, 90)
CEDAR_ENTERING_CREDIT_BANDS  <- c(exit_credit_band_labels(CEDAR_ENTERING_CREDIT_BREAKS), "not on record")

#' The entering-credit band of each value
#'
#' @param credits Numeric total credits entering; NA is "not on record".
#' @return A factor over `CEDAR_ENTERING_CREDIT_BANDS`.
entering_credit_band <- function(credits) {
  band <- CEDAR_ENTERING_CREDIT_BANDS[findInterval(credits, CEDAR_ENTERING_CREDIT_BREAKS) + 1L]
  factor(if_else(is.na(credits), "not on record", band), levels = CEDAR_ENTERING_CREDIT_BANDS)
}

# ── Rates within like students ────────────────────────────────────────────────

# The share of the first group a matched reading must keep to be the closest
# comparison: a match that keeps fewer describes a different group of
# students from the one the page counts.
CEDAR_CLOSENESS_MIN_COVERED <- 0.5

#' One group's rate against another's, cell by cell (direct standardization)
#'
#' The rate the focal group would have had at the reference group's rate in
#' each cell, weighted by the focal group's own mix of cells, beside the rate
#' it had. A cell whose reference group has fewer than `min_band_n` students
#' supplies no rate: its focal students are left out of both sides and
#' counted, never given another cell's rate. Course Sequence's GPA × credit
#' comparison and the holds-and-coming-back comparison both read this.
#'
#' @param cells Tibble with the `keys` columns, `group`, `n` (students) and
#'   `n_events` (those the rate counts), one row per cell and group.
#' @param keys The cell columns.
#' @param focal,reference The two values of `group` compared.
#' @param min_band_n The fewest reference students a cell needs.
#' @return A list: `matched_on` (the keys), `n_focal_covered`,
#'   `n_focal_events` (those of them the rate counts), `n_focal_left_out`,
#'   `bands_used` (the cells used, their keys joined by " · "), `min_band_n`,
#'   `actual_pct` and `expected_pct` (NA when no focal student is covered),
#'   and `se`, the gap's standard error in points over the cells used
#'   (standardized_gap_by(); NA when none is covered).
standardize_rate <- function(cells, keys, focal, reference, min_band_n) {
  missing <- setdiff(c(keys, "group", "n", "n_events"), names(cells))
  if (length(missing)) {
    stop("[comparison.R] standardize_rate() needs column(s): ", paste(missing, collapse = ", "), call. = FALSE)
  }
  pick <- function(g) {
    cells %>%
      filter(group == g) %>%
      select(all_of(keys), n, n_events)
  }
  wide <- full_join(pick(focal), pick(reference), by = keys, suffix = c("_focal", "_reference")) %>%
    mutate(across(c(n_focal, n_events_focal, n_reference, n_events_reference), ~ coalesce(.x, 0L)))
  usable <- wide %>% filter(n_focal > 0L, n_reference >= min_band_n)
  n_covered <- sum(usable$n_focal)
  se <- standardized_gap_by(tibble::tibble(n_f = usable$n_focal, k_f = usable$n_events_focal, n_r = usable$n_reference,
                                           k_r = usable$n_events_reference), character(0), min_band_n)$se
  list(
    matched_on       = keys,
    n_focal_covered  = n_covered,
    n_focal_events   = sum(usable$n_events_focal),
    n_focal_left_out = sum(wide$n_focal) - n_covered,
    bands_used       = do.call(paste, c(lapply(keys, function(k) as.character(usable[[k]])), sep = " · ")),
    min_band_n       = min_band_n,
    actual_pct       = if (n_covered > 0L) 100 * sum(usable$n_events_focal) / n_covered else NA_real_,
    # The reference rate first: two counts multiplied as integers pass R's
    # integer limit in a large cell, and the product is NA (I143).
    expected_pct     = if (n_covered > 0L) {
      100 * sum(usable$n_focal * (usable$n_events_reference / usable$n_reference)) / n_covered
    } else NA_real_,
    se               = if (length(se) == 1L) se else NA_real_
  )
}

#' How close a comparison gets as its groups are matched on more
#'
#' One group against another, matched step by step on more of what is known
#' about the students beforehand: how close the comparison can get, and what
#' that costs in students. At each step the students are put in cells by that
#' step's keys and the rate is [standardize_rate()]'s: a cell whose reference
#' group has fewer than `min_band_n` students supplies nothing, and its focal
#' students are left out of both sides and counted. In the cells used, each
#' reference student counts for their cell's focal students over its
#' reference students, so the reference group takes the focal group's mix;
#' read that way, measure by measure, it says what the reference group looks
#' like once matched. How far apart the two still are on a measure is the
#' difference over that measure's spread across both groups as they are (the
#' scale compute_balance() uses, so the first step's difference is
#' compute_balance()'s), and classify_smd_balance() bands it. A measure not on
#' record for a student is left out of that measure only, on both sides.
#'
#' A measure on file for only some students can be matched on only among
#' them: `among` names, for such a step, a logical column, and only the
#' students it marks are matched there; the rest of the focal group counts as
#' not kept. (Matching the students with no value with each other instead
#' would keep them while leaving out the ones the step is about.)
#'
#' The closest step is the last one that still covers `min_covered` of the
#' focal group: a match that keeps fewer describes a different group.
#'
#' @param rows One row a student: `group`, `event` (logical: what the rate
#'   counts), every key the steps name (a value not on record is its own
#'   cell, never NA) and every measure (numeric, or logical for a share).
#' @param steps A named list of key vectors, in order, each the one before it
#'   and more; `character(0)` is the groups as they are.
#' @param measures A named character vector, column to "mean" or "share".
#' @param min_band_n The fewest reference students a cell needs.
#' @param min_covered The share of the focal group a step must keep to be the
#'   closest.
#' @param among A named list, a step's name to a logical column of `rows`:
#'   the students matched at that step. A step not named matches everyone.
#' @param focal,reference The two values of `group` compared.
#' @return A list: `ladder` (one row a step: `step`, `n_focal`, `n_covered`,
#'   `n_reference_used`, `actual_pct`, `expected_pct`, `gap` the focal rate
#'   less the matched reference rate, NA with no focal student covered, and
#'   `se`, the gap's standard error in points (standardize_rate())),
#'   `balance` (one row a step and measure: `step`, `measure`, `kind`,
#'   `n_focal_with`, `n_reference_with`, `focal_value`, `reference_value`,
#'   `difference` on the measure's spread, `band`), `closest` (a step's
#'   name), `min_band_n` and `min_covered`.
comparison_closeness <- function(rows, steps, measures, min_band_n, min_covered = CEDAR_CLOSENESS_MIN_COVERED,
                                 among = list(), focal = "treatment", reference = "control") {
  keys_all <- unique(unlist(steps, use.names = FALSE))
  missing <- setdiff(c("group", "event", keys_all, names(measures), unlist(among, use.names = FALSE)), names(rows))
  if (length(missing) > 0L) {
    stop("[comparison.R] comparison_closeness() needs column(s): ", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (length(steps) == 0L || is.null(names(steps)) || any(!nzchar(names(steps)))) {
    stop("[comparison.R] comparison_closeness(): every step needs a name.", call. = FALSE)
  }
  if (is.null(names(measures)) || !all(measures %in% c("mean", "share"))) {
    stop("[comparison.R] comparison_closeness(): measures name columns as \"mean\" or \"share\".", call. = FALSE)
  }
  if (length(keys_all) > 0L && anyNA(rows[keys_all])) {
    stop("[comparison.R] comparison_closeness(): a key not on record is its own cell, never NA.", call. = FALSE)
  }
  if (length(setdiff(names(among), names(steps))) > 0L ||
      !all(vapply(among, function(col) is.logical(rows[[col]]) && !anyNA(rows[[col]]), logical(1)))) {
    stop("[comparison.R] comparison_closeness(): `among` names steps, each a TRUE or FALSE column.", call. = FALSE)
  }
  if (!is.logical(rows$event) || anyNA(rows$event)) {
    stop("[comparison.R] comparison_closeness(): every student needs a TRUE or FALSE event.", call. = FALSE)
  }
  rows <- rows[rows$group %in% c(focal, reference), , drop = FALSE]
  rows$.all <- "all"
  f <- rows$group == focal
  values <- lapply(names(measures), function(m) as.numeric(rows[[m]]))
  names(values) <- names(measures)
  # Each measure's spread across both groups as they are: every step reads
  # its difference on this one scale.
  spread <- vapply(names(measures), function(m) {
    x <- values[[m]]
    if (measures[[m]] == "share") {
      p <- (mean(x[f], na.rm = TRUE) + mean(x[!f], na.rm = TRUE)) / 2
      sqrt(p * (1 - p))
    } else {
      sqrt((dplyr::coalesce(stats::var(x[f], na.rm = TRUE), 0) +
              dplyr::coalesce(stats::var(x[!f], na.rm = TRUE), 0)) / 2)
    }
  }, numeric(1))

  per_step <- lapply(names(steps), function(step) {
    keys <- if (length(steps[[step]]) == 0L) ".all" else steps[[step]]
    inside <- if (is.null(among[[step]])) rep(TRUE, nrow(rows)) else rows[[among[[step]]]]
    # Each student's cell, as standardize_rate() names it (its keys joined by
    # " · "), and as a number to count by: counting by number keeps a large
    # table's ladder to a second or two.
    cell <- do.call(paste, c(lapply(keys, function(k) as.character(rows[[k]])), sep = " \u00b7 "))
    names_cell <- unique(cell)
    id <- match(cell, names_cell)
    count_in <- function(keep) tabulate(id[keep], nbins = length(names_cell))
    n_f <- count_in(inside & f)
    n_r <- count_in(inside & !f)
    cells <- tibble::tibble(.cell = rep(names_cell, 2L), group = rep(c(focal, reference), each = length(names_cell)),
                            n = c(n_f, n_r), n_events = c(count_in(inside & f & rows$event),
                                                          count_in(inside & !f & rows$event)))
    cells <- cells[cells$n > 0L, , drop = FALSE]
    rate <- standardize_rate(cells, ".cell", focal = focal, reference = reference, min_band_n = min_band_n)
    used <- inside & cell %in% rate$bands_used
    covered <- f & used
    matched <- !f & used
    # A reference student counts for their cell's focal students over its
    # reference students (a matched student's cell has at least one).
    w <- ifelse(matched, n_f[id] / n_r[id], 0)
    balance <- dplyr::bind_rows(lapply(names(measures), function(m) {
      x <- values[[m]]
      fx <- covered & !is.na(x)
      rx <- matched & !is.na(x)
      fv <- if (any(fx)) mean(x[fx]) else NA_real_
      rv <- if (any(rx)) sum(w[rx] * x[rx]) / sum(w[rx]) else NA_real_
      d <- if (!is.na(spread[[m]]) && spread[[m]] > 0) (fv - rv) / spread[[m]] else NA_real_
      tibble::tibble(step = step, measure = m, kind = measures[[m]], n_focal_with = sum(fx),
                     n_reference_with = sum(rx), focal_value = fv, reference_value = rv, difference = d,
                     band = classify_smd_balance(d))
    }))
    list(ladder = tibble::tibble(step = step, n_focal = sum(f), n_covered = rate$n_focal_covered,
                                 n_reference_used = sum(matched), actual_pct = rate$actual_pct,
                                 expected_pct = rate$expected_pct, gap = rate$actual_pct - rate$expected_pct, se = rate$se),
         balance = balance)
  })
  ladder <- dplyr::bind_rows(lapply(per_step, `[[`, "ladder"))
  keeps <- ladder$n_covered > 0L & ladder$n_covered >= min_covered * ladder$n_focal
  list(ladder = ladder,
       balance = dplyr::bind_rows(lapply(per_step, `[[`, "balance")),
       closest = if (any(keeps)) ladder$step[[max(which(keeps))]] else NA_character_,
       min_band_n = min_band_n, min_covered = min_covered)
}

#' A focal group's rate against the reference's in each group of cells, with its standard error
#'
#' standardize_rate()'s reading for each value of `by` (each term, say): in
#' the cells whose reference group has at least `min_band_n` students, the
#' focal group's rate beside the rate it would have had at the reference
#' group's rate in each cell, weighted by its own mix of cells. The standard
#' error of the gap adds the focal group's binomial error and that of the
#' expected rate, cell by cell. The Same Course (Course Formats) and After
#' Dropping a Class (Retention) read their gaps term by term this way.
#'
#' @param cells One row per `by` value and cell: the `by` columns, `n_f` and
#'   `k_f` (focal students and the events the rate counts), `n_r` and `k_r`
#'   (the same for the reference group). A cell with no focal student gives
#'   nothing.
#' @param by The columns a gap is read within.
#' @param min_band_n The fewest reference students a cell needs.
#' @return One row per `by` value with a usable cell: the `by` columns,
#'   `n_covered` (focal students in usable cells), `n_reference`,
#'   `actual_pct`, `expected_pct`, `gap` (the first less the second, points)
#'   and `se` (points).
standardized_gap_by <- function(cells, by, min_band_n) {
  missing <- setdiff(c(by, "n_f", "k_f", "n_r", "k_r"), names(cells))
  if (length(missing)) {
    stop("[comparison.R] standardized_gap_by() needs column(s): ", paste(missing, collapse = ", "), call. = FALSE)
  }
  usable <- cells[cells$n_f > 0 & cells$n_r >= min_band_n, , drop = FALSE]
  if (nrow(usable) == 0L) {
    empty <- usable[0, by, drop = FALSE]
    return(tibble::as_tibble(empty) %>%
             mutate(n_covered = integer(), n_reference = integer(), actual_pct = numeric(), expected_pct = numeric(),
                    gap = numeric(), se = numeric()))
  }
  usable %>%
    mutate(p_f = k_f / n_f, p_r = k_r / n_r) %>%
    summarize(
      n_covered = as.integer(sum(n_f)), n_reference = as.integer(sum(n_r)),
      actual_pct = 100 * sum(n_f * p_f) / sum(n_f),
      expected_pct = 100 * sum(n_f * p_r) / sum(n_f),
      se = 100 * sqrt(sum(n_f * p_f * (1 - p_f)) / sum(n_f)^2 +
                        sum((n_f / sum(n_f))^2 * p_r * (1 - p_r) / n_r)),
      .by = all_of(by)) %>%
    mutate(gap = actual_pct - expected_pct, .before = se) %>%
    tibble::as_tibble()
}

# Where a student stood as a term began, as the like-with-like comparisons
# match on it: standing (student_term_group()'s classification split, a
# first term here its own group) and the GPA brought into the term, banded,
# with a cell for no GPA yet and one for a record that cannot be rebuilt.
CEDAR_NO_GPA_ENTERING <- "no GPA entering the term"
CEDAR_GPA_NOT_ON_RECORD <- "not on record"

#' Each row's student as the term began: standing and GPA coming in
#'
#' @param rows Rows with `student_id` and `term`.
#' @param student_terms `cedar_student_terms`, whole (student_term_group()
#'   and build_gpa_timeline() read each student's history).
#' @return `rows` with `standing` (character), `first_term` (logical: a
#'   first term here), `gpa_entering` (NA where none, or where the running
#'   record cannot be rebuilt) and `gpa_band` (entering_gpa_band()'s band,
#'   CEDAR_NO_GPA_ENTERING or CEDAR_GPA_NOT_ON_RECORD; never NA).
attach_term_start_position <- function(rows, student_terms) {
  rows <- student_term_group(rows, student_terms, by = "classification")
  # The first group is a first term here (student_term_group()'s order).
  rows$first_term <- as.integer(rows$group) == 1L
  rows$standing <- as.character(rows$group)
  rows$group <- NULL
  timeline <- build_gpa_timeline(student_terms, opt = list(student_ids = unique(rows$student_id)))
  rows <- attach_gpa_position(rows, timeline)
  band <- rep(CEDAR_GPA_NOT_ON_RECORD, nrow(rows))
  valid <- rows$timeline_valid %in% TRUE
  band[valid] <- CEDAR_NO_GPA_ENTERING
  known <- valid & !is.na(rows$gpa_entering)
  band[known] <- as.character(entering_gpa_band(rows$gpa_entering[known]))
  rows$gpa_band <- band
  rows$gpa_entering[!valid] <- NA_real_
  rows
}

#' How far chance alone could move the gap between two rates
#'
#' The one way every page says it (the user, 2026-12-23: "make sure we
#' consistently report gaps with chance"): two standard errors of the
#' difference, unpooled (docs/methods/statistics.md#two-rates), in points as the
#' gap is. A gap no larger than that is one chance alone could make. The
#' formula treats each student as independent, as the methods page says.
#'
#' @param k1,n1 The first rate's events and the students it counts (vectors).
#' @param k2,n2 The second's, the same length.
#' @return A tibble, a row for each: `gap` (first rate minus second, points),
#'   `chance` (two standard errors, points) and `beyond` (TRUE when the gap is
#'   larger than chance). All NA where either side counts no one.
rate_gap_chance <- function(k1, n1, k2, n2) {
  lens <- lengths(list(k1, n1, k2, n2))
  if (length(unique(lens)) != 1L) stop("[comparison.R] rate_gap_chance() needs the four counts the same length.", call. = FALSE)
  if (any(k1 > n1 | k1 < 0 | k2 > n2 | k2 < 0, na.rm = TRUE)) {
    stop("[comparison.R] rate_gap_chance(): events must be between 0 and the students counted.", call. = FALSE)
  }
  some <- !is.na(n1) & !is.na(n2) & n1 > 0 & n2 > 0
  p1 <- ifelse(some, k1 / n1, NA_real_)
  p2 <- ifelse(some, k2 / n2, NA_real_)
  gap <- 100 * (p1 - p2)
  chance <- 100 * 2 * sqrt(p1 * (1 - p1) / n1 + p2 * (1 - p2) / n2)
  tibble::tibble(gap = gap, chance = chance, beyond = abs(gap) > chance)
}

#' The words for a gap's chance, the same on every card and table
#'
#' "Chance alone: ±3.1 points", and where the gap is no larger, that it could
#' be chance. NA for a gap with no chance read.
#' @param chance,beyond As rate_gap_chance() gives them.
rate_gap_chance_words <- function(chance, beyond) {
  ifelse(is.na(chance), NA_character_,
         paste0("Chance alone: \u00b1", sprintf("%.1f", chance), " points",
                ifelse(beyond %in% TRUE, "", ", so this gap could be chance")))
}

#' How far chance alone could move a rate counted from `n` students
#'
#' The 95% range of a share of `n_events` in `n` (Wilson's interval: it stays
#' inside 0 to 100 and keeps a width at 0 and at 100%, where the plain normal
#' range collapses to nothing). It says how much of a gap between two groups
#' a small group's rate could give by itself.
#'
#' @param n_events,n Counts, the same length; an `n` of 0 gives NA.
#' @return A list of `lo` and `hi`, each 0-100.
rate_chance_range <- function(n_events, n) {
  if (length(n_events) != length(n)) {
    stop("[comparison.R] rate_chance_range() needs one count of events for each count of students.", call. = FALSE)
  }
  if (any(n_events > n | n_events < 0, na.rm = TRUE)) {
    stop("[comparison.R] rate_chance_range(): events must be between 0 and the students counted.", call. = FALSE)
  }
  z <- stats::qnorm(0.975)
  share <- n_events / n
  scale <- 1 + z^2 / n
  centre <- (share + z^2 / (2 * n)) / scale
  half <- z * sqrt(share * (1 - share) / n + z^2 / (4 * n^2)) / scale
  some <- !is.na(n) & n > 0
  list(lo = ifelse(some, 100 * pmax(centre - half, 0), NA_real_),
       hi = ifelse(some, 100 * pmin(centre + half, 1), NA_real_))
}

#' One high-school GPA per student, off the applicants table
#'
#' The first row per student, as build_comparison() reads it, with the same
#' cleaning: a value above 5.5 or at or below zero is an unscaled or empty
#' record and is not a GPA.
#'
#' With `with_act`, the student's ACT composite as `act_score` too (1 to 36;
#' anything else is not a score). An applicants table with no ACT column gives
#' every student NA: an installation without test scores has none to read.
#'
#' @param applicants `cedar_applicants`.
#' @param with_act TRUE adds `act_score`. Default FALSE.
#' @return A tibble of `student_id` and `high_school_cum_gpa`, one row each.
applicant_hs_gpa <- function(applicants, with_act = FALSE) {
  missing <- setdiff(c("student_id", "high_school_cum_gpa"), names(applicants))
  if (length(missing) > 0) {
    stop("[comparison.R] applicant_hs_gpa: applicants lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  first_rows <- applicants %>% distinct(student_id, .keep_all = TRUE)
  out <- first_rows %>%
    transmute(student_id,
              high_school_cum_gpa = if_else(high_school_cum_gpa > 5.5 | high_school_cum_gpa <= 0,
                                            NA_real_, as.numeric(high_school_cum_gpa)))
  if (isTRUE(with_act)) {
    act <- if ("unm_act_combined_score" %in% names(first_rows)) as.numeric(first_rows$unm_act_combined_score) else NA_real_
    out$act_score <- if_else(!is.na(act) & act >= 1 & act <= 36, act, NA_real_)
  }
  out
}

#' Each student-term's Pell eligibility and first-generation status, as cell labels
#'
#' The declarations table carries both on every row of a student's term. A
#' student-term is "yes" when any of its rows says so, "no" when one says no
#' and none says yes, and absent from the result when no row records it.
#'
#' @param programs `cedar_programs`.
#' @return A tibble of `student_id`, `term`, `pell` and `first_gen`
#'   (`"yes"`, `"no"` or NA), one row per student-term.
student_term_aid <- function(programs) {
  missing <- setdiff(c("student_id", "term", "pell_eligible", "first_gen"), names(programs))
  if (length(missing) > 0) {
    stop("[comparison.R] student_term_aid: programs lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  # Counted over the whole table at once: which student-term each row belongs
  # to, then whether any of its rows says yes and whether any says no. Asking
  # each student-term in turn (a summarize() over half a million groups) took
  # 20 of the 50 seconds an Against Non-Takers run spent (ISSUES M68).
  by_term <- tibble::tibble(student_id = programs$student_id, term = as.integer(programs$term)) %>%
    group_by(student_id, term)
  student_terms <- group_keys(by_term)
  row_term <- group_indices(by_term)
  said <- function(x) {
    x <- as.logical(x)
    any_row <- function(rows) tabulate(row_term[rows], nrow(student_terms)) > 0L
    if_else(any_row(which(x)), "yes", if_else(any_row(which(!x)), "no", NA_character_))
  }
  student_terms %>% mutate(pell = said(programs$pell_eligible), first_gen = said(programs$first_gen))
}

# The ways of grouping students that the declarations record, each named for
# a reader (student_term_group_tables()).
STUDENT_GROUP_DIMENSIONS <- c(pell = "Pell eligibility", first_gen = "First generation",
                              gender = "Gender", race = "Race and ethnicity")

#' Each student-term's group, one table a way of grouping
#'
#' @param programs `cedar_programs`: `student_id`, `term`, `pell_eligible`,
#'   `first_gen`, `gender`, `ipeds_race`.
#' @return A list named by `STUDENT_GROUP_DIMENSIONS`, each a tibble of
#'   `student_id`, `term` and `group`, one row per student-term with a value
#'   on file (the first on file, for gender and for race and ethnicity).
student_term_group_tables <- function(programs) {
  missing <- setdiff(c("student_id", "term", "gender", "ipeds_race"), names(programs))
  if (length(missing) > 0L) {
    stop("[comparison.R] student_term_group_tables(): programs lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  aid <- student_term_aid(programs)
  described <- function(col) {
    value <- trimws(as.character(programs[[col]]))
    on_file <- !is.na(value) & nzchar(value)
    tibble::tibble(student_id = programs$student_id[on_file], term = as.integer(programs$term[on_file]),
                   group = value[on_file]) %>%
      distinct(student_id, term, .keep_all = TRUE)
  }
  list(
    pell = aid %>% filter(!is.na(pell)) %>%
      transmute(student_id, term, group = if_else(pell == "yes", "Pell eligible", "Not Pell eligible")),
    first_gen = aid %>% filter(!is.na(first_gen)) %>%
      transmute(student_id, term, group = if_else(first_gen == "yes", "First generation", "Not first generation")),
    gender = described("gender"),
    race = described("ipeds_race")
  )
}
