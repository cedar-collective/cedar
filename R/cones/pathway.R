#' Curriculum Pathway Analysis
#'
#' @description
#' Maps how a defined student population moves through the curriculum over time.
#' The core question is: when do students in this population typically take each
#' course, and what sequences are most common?
#'
#' Timing is expressed in **relative terms** — the 1st, 2nd, 3rd term a student
#' was enrolled — rather than calendar years. This aligns students who started
#' in different semesters or years so their academic trajectories are comparable.
#'
#' **Note on terminology:** The `cohort` parameter accepted by these functions
#' is a student population defined by program membership (e.g., "all students
#' who ever declared Nursing"), not an entry-term cohort in the IPEDS sense.
#' There is no entry-term filter. Students from all entry years are included
#' and aligned by their own first enrolled term.
#'
#' @section What is and isn't reliable:
#'
#' **Reliable:**
#' - Course timing: what fraction of population students took a course in their
#'   1st, 2nd, 3rd term, etc.
#' - Ordered pairs: of students who took course A, what fraction later took B?
#' - Co-enrollment: which courses cluster together in the same term?
#'
#' **Less reliable / interpret with care:**
#' - Full path sequences. Even a population of 200 students typically produces
#'   150+ unique full course sequences. Per-path N is too small for statistics.
#'   Use timing + pairs instead.
#' - Transfer students. Their relative term 1 may be junior-year coursework.
#'   Use `opt$start_classification` to restrict to students who started as
#'   freshmen if you want a clean traditional-student picture.
#'
#' @section RStudio Exploration:
#'
#' ```r
#' library(qs2); library(dplyr); library(ggplot2)
#'
#' cedar_programs <- qs_read("data/cedar_programs.qs")
#' cedar_registrations <- qs_read("data/cedar_registrations.qs")
#' source("R/trunk/load-funcs.R")
#' load_funcs(".")   # loads population.R, pathway.R, and all dependencies
#'
#' # Build a student population and get course timing
#' population <- build_population(cedar_programs,
#'                                opt = list(type = "dept", dept_code = "NURS"))
#' timing <- get_course_timing(cedar_registrations, population, opt = list(min_n = 5))
#'
#' # Visualize as a curriculum map heatmap
#' plot_curriculum_map(timing)
#'
#' # Ordered course pairs (A before B)
#' pairs <- get_course_pairs(cedar_registrations, population, opt = list())
#' head(pairs, 20)
#'
#' # Restrict to students who started as freshmen
#' timing <- get_course_timing(cedar_registrations, population,
#'                             opt = list(start_classification = "Freshman"))
#'
#' # Focus on a subject area
#' plot_curriculum_map(timing %>% filter(subject_code == "BIOL"))
#' ```
#'
#' @name pathway



# 30-credit bands = one academic year of full-time study, mapping a credit total
# onto a "year" 1–5+. Shared by every credit-band x_axis mode so the three
# differ only in where the credit total comes from, never in where the cuts sit.
.credit_band <- function(credits) {
  dplyr::case_when(
    credits <  31 ~ 1L,   # 0–30   credits (year 1)
    credits <  61 ~ 2L,   # 31–60  credits (year 2)
    credits <  91 ~ 3L,   # 61–90  credits (year 3)
    credits < 121 ~ 4L,   # 91–120 credits (year 4)
    TRUE          ~ 5L    # 121+           (year 5+)
  )
}


#' Get Course Timing for a Student Population
#'
#' For each course taken by population students, computes how many students took
#' it in each relative term of their academic career (1st, 2nd, 3rd term
#' enrolled, etc.). Returns a data frame suitable for `plot_curriculum_map()`.
#'
#' The `cohort` parameter accepts any tibble with `student_id` and
#' `population_label` columns — typically output from `build_population()`. Despite the
#' parameter name, this is a program-based population filter, not an entry-term
#' cohort. Students from all entry years are included and each student's
#' relative term 1 is anchored to their own first enrolled semester.
#'
#' @param students Data frame. The `cedar_registrations` table.
#' @param cohort Data frame. Output of `build_population()`. Must have columns
#'   `student_id` and `population_label`. Defines the student population to analyze.
#' @param opt List of options:
#'   \describe{
#'     \item{`start_classification`}{Character vector. Restrict to students
#'       by how they started here: `"Freshman"` (their first enrolled term is
#'       one the registrar's record calls them a first-time student, read
#'       through `programs`) and `"Transfer"` (the population's origin). A
#'       first term has no classification (ISSUES I92), so no other value is
#'       taken. Default: no restriction (all students included).}
#'     \item{`include_summer`}{Logical. Whether to count summer as a separate
#'       relative term. If `FALSE` (default), summer enrollments are included
#'       in the surrounding term's count but summer itself does not advance
#'       the relative term counter.}
#'     \item{`max_relative_term`}{Integer. Cap on relative terms shown.
#'       Default: `8`.}
#'     \item{`min_n`}{Integer. Minimum number of population students who must
#'       have taken a course (across all terms) for it to appear. Default: `10`.}
#'     \item{`campus`}{Character vector of course-delivery campus codes. Scopes
#'       which enrollment rows are counted. This is the campus that taught the
#'       section, not the student's home campus — the two differ on roughly 28%
#'       of enrollment rows, so a population scoped by home campus still pulls in
#'       branch-delivered course rows without it. NULL includes every campus;
#'       pass NULL only for a deliberate UNM-wide aggregate.}
#'     \item{`subject_code`}{Character vector. Restrict to courses in these
#'       subjects (e.g., `c("BIOL", "CHEM")`). Optional.}
#'     \item{`subject_course`}{Character vector. Restrict to an explicit course
#'       list (e.g., the Gen Ed catalog). Applied alongside `subject_code` and,
#'       like it, after `n_eligible` is computed so the denominator stays the
#'       whole population. Optional.}
#'     \item{`denominator`}{Character. What `pct_pop` is a share OF.
#'       `"eligible"` (default) divides by the students who reached that x-axis
#'       position, giving a conditional rate: "of students who got this far, what
#'       share took this course". `"population"` divides by the whole population,
#'       giving "what share of everyone took this course at this point".
#'
#'       The choice matters most at the thin end of an axis. Eligibility falls
#'       away sharply — on a History graduate cohort the five credit bands hold
#'       98, 80, 33, 16 and 4 students — so under `"eligible"` a single student
#'       in the top band reports 25%, indistinguishable from a 23% built on a
#'       hundred. Under `"population"` that same student reports 1%: small,
#'       visible, and comparable with every other cell in the grid. Use
#'       `"population"` when the question is *when* something happens across a
#'       fixed group, and `"eligible"` when it is genuinely conditional on having
#'       got that far.}
#'     \item{`group_campus`}{Logical. Keep `campus` in the output key. Default
#'       `TRUE`, per the CEDAR campus policy. `FALSE` counts each student once
#'       per course regardless of delivery campus — a deliberate exception for
#'       trajectory questions only; see the comment at Step 6.}
#'     \item{`x_axis`}{Character. One of `"relative_term"` (default),
#'       `"classification"`, `"inst_credit_band"`, `"overall_credit_band"`, or
#'       `"unm_credit_band"`. The three band modes all use the same 30-credit
#'       cut points and differ only in where the credit total comes from — see
#'       the `student_terms` parameter for `"unm_credit_band"`.}
#'   }
#'
#' @return Data frame with columns:
#'   \describe{
#'     \item{`subject_course`}{Course identifier, e.g., `"BIOL 2310"`.}
#'     \item{`subject_code`}{Subject prefix, e.g., `"BIOL"`.}
#'     \item{`course_title`}{Course title (most common title for that course).}
#'     \item{`relative_term`}{Integer. Relative term number (1 = student's
#'       first term enrolled, 2 = second, etc.).}
#'     \item{`n_students`}{Number of population students who took this course
#'       in this relative term.}
#'     \item{`n_eligible`}{Number of population students who reached this
#'       relative term (denominator). Students with fewer terms than
#'       `relative_term` are excluded so later terms aren't penalized.}
#'     \item{`pct_pop`}{`n_students / n_eligible`, rounded to 3 decimal
#'       places. Column name retained for downstream compatibility.}
#'     \item{`median_term`}{Median relative term in which this course is
#'       taken, across all population students who took it. Used for sorting
#'       in `plot_curriculum_map()`.}
#'   }
#'
#' @examples
#' \dontrun{
#' population <- build_population(cedar_programs,
#'                            opt = list(type = "health",
#'                                       health_programs = "Radiologic Sciences"))
#' timing <- get_course_timing(cedar_registrations, population, opt = list())
#' plot_curriculum_map(timing)
#' }
#'
#' @seealso [plot_curriculum_map()], [get_course_pairs()]
#' @export
#' @param student_terms Data frame or NULL. The `cedar_student_terms` table.
#'   **Required by every credit-band x_axis** — `inst_credit_band` and
#'   `overall_credit_band` resolve their position through
#'   [build_credit_timeline()], and `unm_credit_band` reads the table's
#'   completed-credit running total directly — **and by the `classification`
#'   axis and `opt$start_classification`**, which read its
#'   `student_classification` (where the student stood when the term began,
#'   ISSUES I92) and `classification_source` and, for the start filter, its
#'   `enrolled` rows for the student's first term. Ignored by `relative_term`
#'   without a start filter.
#'
#'   None of them may read the Academic Studies cumulative columns on
#'   `cedar_programs`. Those are stamped as of the data pull onto every
#'   historical row the report returns: within a single full historical re-pull
#'   they move across a student's own terms just 16% of the time, and at a
#'   student's first term they overstate the position by a median of 84 credits.
#'   See the field reliability contract in AGENTS.md.
#'
#'   The three modes differ only in what they count:
#'   \describe{
#'     \item{`inst_credit_band`}{UNM credits attempted. Needs `student_terms`.}
#'     \item{`overall_credit_band`}{UNM + transfer. Needs `student_terms` and
#'       `programs`, the latter only to recover the transfer block.}
#'     \item{`unm_credit_band`}{UNM credits completed entering the term.}
#'   }
#'
#' @param programs Data frame or NULL. Used only by `overall_credit_band`, to
#'   recover each student's transfer block. Never read for a per-term credit
#'   total.
get_course_timing <- function(students, population, programs = NULL, opt = list(),
                              students_full = NULL, student_terms = NULL) {

  message("[pathway.R] Starting course timing analysis...")

  validate_population(population, "get_course_timing")

  # --- Read options, using defaults for anything not specified ---
  x_axis            <- opt$x_axis            %||% "relative_term"
  include_summer    <- opt$include_summer    %||% FALSE
  max_relative_term <- opt$max_relative_term %||% 8L
  min_n             <- opt$min_n             %||% 10L  # suppress courses taken by fewer than this many population students
  min_band_n        <- opt$min_band_n        %||% min(15L, as.integer(min_n))
  min_cell_n        <- opt$min_cell_n        %||% min(5L, as.integer(min_n))
  pop_ids           <- unique(population$student_id)

  x_axis <- match.arg(x_axis, c("relative_term", "classification",
                                 "inst_credit_band", "overall_credit_band",
                                 "unm_credit_band"))

  cedar_require_campus(students, "pathway.R get_course_timing")

  # --- Step 1: Pull registered enrollment rows for population students only ---
  # RE/RS/RR = registered. Drops waitlisted, dropped, and audit rows.
  enrolled <- students %>%
    filter(
      student_id %in% pop_ids,
      registration_status_code %in% STATUS_REGISTERED
    ) %>%
    cedar_filter_campus(opt$campus, fn = "get_course_timing")

  # Optional: restrict to a course level (undergrad, lower-div, upper-div, grad)
  if (!is.null(opt$level) && length(opt$level) > 0) {
    enrolled <- enrolled %>% filter(level %in% opt$level)
  }

  # Optional: restrict to specific term types (fall, spring, summer).
  # When NULL, all term types are included (default pathway behavior).
  if (!is.null(opt$term_type) && length(opt$term_type) > 0) {
    enrolled <- enrolled %>% filter(term_type %in% opt$term_type)
  }

  # Keep only the columns we need; deduplicate (a student registered in the
  # same course twice in one term gets one row).
  enrolled <- enrolled %>%
    # No credit or description columns carried through from cedar_registrations:
    # every credit axis resolves through build_credit_timeline(), and a
    # student's classification in a term is read off cedar_student_terms
    # (ADR-001 step 2), never off the course row.
    select(student_id, term, campus, subject_course, course_title) %>%
    distinct()

  # The classification axis and the start-classification filter read the
  # student-term table's `student_classification`, where the student stood
  # when the term began, and `classification_source` (ISSUES I92).
  reads_classification <- x_axis == "classification" ||
    (!is.null(opt$start_classification) && length(opt$start_classification) > 0)
  if (reads_classification) {
    if (is.null(student_terms)) {
      stop("[pathway.R] the classification axis and start_classification need ",
           "cedar_student_terms. Pass student_terms = cedar_student_terms to get_course_timing().")
    }
    needed <- c("student_id", "term", "student_classification", "classification_source", "enrolled")
    missing_cols <- setdiff(needed, names(student_terms))
    if (length(missing_cols) > 0) {
      stop("[pathway.R] student_terms is missing required column(s): ",
           paste(missing_cols, collapse = ", "))
    }
    enrolled <- attach_student_term(enrolled, student_terms,
                                    c("student_classification", "classification_source"))
    unmatched <- !(paste(enrolled$student_id, enrolled$term) %in%
                     paste(student_terms$student_id, student_terms$term))
    if (any(unmatched)) {
      stop("[pathway.R] ", sum(unmatched), " enrollment rows have no row on ",
           "cedar_student_terms; the two tables were not built from the same class lists.")
    }
  }

  if (nrow(enrolled) == 0) {
    message("[pathway.R] No registered enrollment records found for this population.")
    return(data.frame())
  }

  # --- Step 2: Optionally restrict to students by how they started here ---
  # Useful for separating students who began here from transfer students, who
  # arrive part way through and distort timing, and for the relative-term
  # axis, whose term 1 is only a real first term for a student seen arriving.
  #
  # "Freshman" is a student whose first enrolled term, read off
  # cedar_student_terms (every term the student was enrolled, not the windowed
  # rows passed as `students`), is one the registrar's record calls them a
  # first-time student (student_term_entry_type()). A first term has no
  # classification of its own (ISSUES I92): where a student stands is known
  # from the end of a previous term, so it is the arrival that is read.
  # "Transfer" is the population's origin.
  if (!is.null(opt$start_classification) && length(opt$start_classification) > 0) {

    unreadable <- setdiff(opt$start_classification, c("Freshman", "Transfer"))
    if (length(unreadable) > 0) {
      stop("[pathway.R] start_classification takes \"Freshman\" or \"Transfer\", not ",
           paste(unreadable, collapse = ", "), ": a student's first term has no classification ",
           "(ISSUES I92).", call. = FALSE)
    }
    wants_transfer  <- "Transfer" %in% opt$start_classification
    wants_first_time <- "Freshman" %in% opt$start_classification

    # Resolve transfer students via population$origin
    transfer_ids <- if (wants_transfer && "origin" %in% names(population)) {
      ts <- population$origin
      population$student_id[!is.na(ts) & ts == "transfer"]
    } else {
      character(0)
    }

    # First-time students: the first enrolled term is a first-time arrival.
    class_ids <- if (wants_first_time) {
      if (is.null(programs)) {
        stop("[pathway.R] start_classification \"Freshman\" reads who arrived first-time from ",
             "cedar_programs. Pass programs to get_course_timing().", call. = FALSE)
      }
      first_time <- student_term_entry_type(dplyr::filter(programs, student_id %in% pop_ids)) %>%
        filter(entry_type == "first_time") %>%
        select(student_id, term)
      student_terms %>%
        filter(student_id %in% pop_ids, enrolled) %>%
        mutate(term = as.integer(term)) %>%
        group_by(student_id) %>%
        slice_min(order_by = term, n = 1, with_ties = FALSE) %>%
        ungroup() %>%
        semi_join(first_time, by = c("student_id", "term")) %>%
        pull(student_id) %>%
        unique()
    } else {
      character(0)
    }

    first_class <- union(transfer_ids, class_ids)
    message("[pathway.R] Restricting to ", length(first_class),
            " students matching start_classification: '",
            paste(opt$start_classification, collapse = ", "), "'",
            if (wants_transfer) paste0(" (", length(transfer_ids), " via origin)"))
    enrolled <- enrolled %>% filter(student_id %in% first_class)
  }

  # Record how many students are contributing data at this point — after level
  # and start_classification filters but before subject filter. The subject filter
  # narrows courses shown but doesn't change who's in the analysis population.
  n_analyzed <- n_distinct(enrolled$student_id)

  # Extract subject prefix from course identifier (e.g., "BIOL 2310" → "BIOL")
  # Done here so subject filter and n_eligible both operate on the same column
  enrolled <- enrolled %>%
    mutate(subject_code = sub(" .*", "", subject_course))

  # --- Step 3: Assign the x-axis position for each enrollment row ---
  # Three modes: relative term number, classification year, or credit band.
  # n_eligible_df is computed here too — it counts how many students "reached"
  # each x-axis position, and is used as the denominator for pct_pop later.

  # Only the credit-band axes drop students for left truncation. The
  # classification axis reads where the student stood when each term began,
  # known from the previous term; a term whose start is not known is left off
  # that axis and counted.
  n_truncated <- 0L
  # Course-takings left off the classification axis because where the student
  # stood when the term began is not known (ISSUES I92). Zero on every other axis.
  n_classification_not_known <- 0L

  if (x_axis == "relative_term") {

    # Rank each student's full observed enrollment history before applying
    # course campus, level, term-type, or subject filters. Those controls decide
    # which course rows are displayed; they must not renumber a student's
    # career so an upper-division-only view calls junior year "Term 1".
    # Term 1 = their first ever enrolled semester, Term 2 = second, etc.
    # Summer does not advance the counter (summer courses pin to the prior fall/spring).
    message("[pathway.R] Computing relative terms per student...")
    active_ids <- unique(enrolled$student_id)
    relative_source <- (students_full %||% students) %>%
      filter(
        student_id %in% active_ids,
        registration_status_code %in% STATUS_REGISTERED
      ) %>%
      select(student_id, term) %>%
      distinct() %>%
      assign_relative_terms(include_summer)

    relative_lookup <- relative_source %>%
      select(student_id, term, relative_term) %>%
      distinct()
    enrolled <- enrolled %>%
      left_join(relative_lookup, by = c("student_id", "term"))

    enrolled <- enrolled %>%
      filter(relative_term <= max_relative_term, !is.na(relative_term))

    # n_eligible at relative term T = students who have at least T enrolled terms.
    # A student with only 3 terms is excluded from the denominator at term 4+
    # so later terms aren't penalized for short careers.
    students_per_term <- relative_source %>%
      filter(relative_term <= max_relative_term, !is.na(relative_term)) %>%
      group_by(student_id) %>%
      summarize(max_term = max(relative_term), .groups = "drop")

    eligible_by_rterm <- purrr::map_int(
      seq_len(max_relative_term),
      ~ sum(students_per_term$max_term >= .x)
    )
    n_eligible_df <- tibble(
      relative_term = seq_len(max_relative_term),
      n_eligible    = eligible_by_rterm
    )

  } else if (x_axis == "classification") {

    # Map where the student stood when the term began to an integer:
    # a first term here=0, Freshman=1, Sophomore=2, Junior=3, Senior=4. A
    # first term has no classification of its own and is its own column
    # (ISSUES I92). Graduate and professional ladders are dropped, and so are
    # terms whose start is not known: no earlier term on record, or a
    # previous term with no report pulled after its grades. Those are counted.
    message("[pathway.R] Using student classification as x-axis...")
    n_classification_not_known <- enrolled %>%
      filter(classification_source %in% c("no_earlier_term", "previous_term_ungraded")) %>%
      nrow()
    enrolled <- enrolled %>%
      mutate(
        relative_term = case_when(
          classification_source %in% STUDENT_TERMS_FIRST_TERM_SOURCES ~ 0L,
          startsWith(student_classification, "Freshman")  ~ 1L,
          startsWith(student_classification, "Sophomore") ~ 2L,
          startsWith(student_classification, "Junior")    ~ 3L,
          startsWith(student_classification, "Senior")    ~ 4L,
          TRUE ~ NA_integer_
        )
      ) %>%
      filter(!is.na(relative_term))

    # n_eligible = students who have ANY enrollment at that classification level
    # (different from the relative_term mode where it's a career-length threshold)
    n_eligible_df <- enrolled %>%
      distinct(student_id, relative_term) %>%
      count(relative_term, name = "n_eligible")

  } else {  # inst_credit_band, overall_credit_band, or unm_credit_band

    # Group students into 30-credit bands based on how many credits they had
    # accumulated at the time they took each course.
    # inst_credit_band = UNM credits only; overall_credit_band = UNM + transfer;
    # unm_credit_band  = UNM credits completed entering the term (class-list derived).
    credit_col <- "credit_band_source"

    if (x_axis == "unm_credit_band") {

      # Credits the student had already EARNED walking into the term, so the
      # course being placed is not counted toward its own band. Sourced from
      # cedar_student_terms' completed-credit running total rather than the
      # program records — see the student_terms parameter docs above.
      if (is.null(student_terms)) {
        stop("[pathway.R] unm_credit_band mode requires cedar_student_terms. ",
             "Pass student_terms = cedar_student_terms to get_course_timing().")
      }
      needed <- c("student_id", "term", "completed_unm_credits",
                  "cumulative_completed_unm_credits", "timeline_valid")
      missing_cols <- setdiff(needed, names(student_terms))
      if (length(missing_cols) > 0) {
        stop("[pathway.R] student_terms is missing required column(s): ",
             paste(missing_cols, collapse = ", "))
      }

      pop_terms <- student_terms %>%
        dplyr::filter(student_id %in% pop_ids)
      credit_lookup <- pop_terms %>%
        dplyr::transmute(
          student_id, term,
          credit_band_source = cumulative_completed_unm_credits - completed_unm_credits
        ) %>%
        dplyr::distinct(student_id, term, .keep_all = TRUE)
      enrolled <- enrolled %>%
        dplyr::left_join(credit_lookup, by = c("student_id", "term"))

      # This axis derives its position from the same running series, so it
      # inherits the same left-truncation exposure. The table carries the flag,
      # set over the whole data at build time.
      validity <- pop_terms %>%
        dplyr::distinct(student_id, timeline_valid)

    } else {

      # inst_credit_band / overall_credit_band. These used to read
      # cedar_programs' cumulative columns directly at each enrollment term.
      # They cannot: those columns are stamped as of the data pull onto every
      # historical row, so they reported the student's total today no matter
      # which term was being placed — see the field reliability contract in
      # AGENTS.md. Both modes now go through build_credit_timeline(), which
      # rebuilds the position from the per-term class-list series and, for the
      # transfer-inclusive mode, adds a transfer block recovered as the gap
      # between the two frozen columns (a difference taken at one instant, so it
      # survives the freeze).
      #
      # The names are kept because they still describe what the caller gets:
      #   inst_credit_band    — UNM credits only
      #   overall_credit_band — UNM + transfer
      if (is.null(student_terms)) {
        stop("[pathway.R] credit_band modes require cedar_student_terms. ",
             "Pass student_terms = cedar_student_terms to get_course_timing(). ",
             "The cedar_programs credit columns cannot answer a per-term question ",
             "(see the field reliability contract in AGENTS.md).")
      }
      if (x_axis == "overall_credit_band" && is.null(programs)) {
        stop("[pathway.R] overall_credit_band needs cedar_programs to recover the ",
             "transfer block. Pass programs = cedar_programs, or use ",
             "inst_credit_band for a UNM-only axis.")
      }

      timeline <- build_credit_timeline(
        student_terms,
        programs = if (x_axis == "overall_credit_band") programs else NULL,
        opt = list(student_ids = pop_ids)
      )
      position_col <- if (x_axis == "inst_credit_band")
        "unm_credits_entering" else "total_credits_entering"

      enrolled <- enrolled %>%
        dplyr::left_join(
          timeline %>% dplyr::select(student_id, term,
                                     credit_band_source = dplyr::all_of(position_col)),
          by = c("student_id", "term"))

      validity <- timeline %>% dplyr::distinct(student_id, timeline_valid)
    }

    enrolled <- enrolled %>%
      dplyr::filter(!is.na(.data[[credit_col]])) %>%
      dplyr::mutate(relative_term = .credit_band(.data[[credit_col]]))

    # --- Left-truncation guard -------------------------------------------------
    # A credit band is a claim about where a student was in their career, and the
    # running total that answers it starts at zero on the student's first term IN
    # THE DATA. For anyone already enrolled when the window opens that is
    # mid-career, so a senior in the first term is placed in the 0-30 band.
    #
    # This is not a rare edge. Measured on current data: 30.1% of students are
    # left-truncated, and 100% of them read 0 credits entering their first
    # in-window term. The error only ever points one way — truncated students are
    # shifted left — so the uncorrected map shows courses being taken earlier in a
    # career than they actually are, and the contamination rises across the bands
    # (32% of records in 0-30, 71% in 150+).
    #
    # The relative_term axis has carried a guard for this for a while. These axes
    # did not need one while they read Banner's frozen cumulative columns, which
    # were wrong in a different way but were not built from a running total. Once
    # they moved onto build_credit_timeline() they acquired the exposure and the
    # guard did not follow. It does now.
    n_students_pre <- dplyr::n_distinct(enrolled$student_id)
    enrolled <- enrolled %>%
      dplyr::left_join(validity, by = "student_id") %>%
      # Unknown validity is not the same as valid — fail closed, as the timeline
      # builder itself does when a student's first term cannot be established.
      dplyr::filter(!is.na(timeline_valid), timeline_valid) %>%
      dplyr::select(-timeline_valid)
    n_truncated <- n_students_pre - dplyr::n_distinct(enrolled$student_id)

    # n_analyzed was taken before the x-axis step, so on a credit axis it still
    # counts the students this guard just removed. Left alone the scope bar reads
    # "629 students analyzed ... 228 students excluded" against a population of
    # 646 — two true numbers that cannot both be post-filter. Restate it as who
    # actually contributed.
    n_analyzed <- dplyr::n_distinct(enrolled$student_id)

    message("[pathway.R] Credit band mode (", x_axis, ") — ",
            nrow(enrolled), " enrollment records with credit data; ",
            n_truncated, " students excluded as left-truncated.")

    # n_eligible = students with any enrollment in each credit band
    n_eligible_df <- enrolled %>%
      dplyr::distinct(student_id, relative_term) %>%
      dplyr::count(relative_term, name = "n_eligible")

  }

  # Guard the axis band and the visible cell separately. A band can be too thin
  # even when a particular course cell is not, and vice versa. Apply the band
  # guard before subject filtering so the denominator remains population-wide.
  n_bands_before_guard <- nrow(n_eligible_df)
  n_eligible_df <- n_eligible_df %>%
    filter(!is.na(n_eligible), n_eligible >= min_band_n)
  n_bands_suppressed <- n_bands_before_guard - nrow(n_eligible_df)
  enrolled <- enrolled %>%
    semi_join(n_eligible_df %>% select(relative_term), by = "relative_term")

  # --- Step 4: Apply optional subject filter ---
  # Done AFTER n_eligible_df is built so the denominator counts all population
  # students at each x-axis position, not just those in the filtered subject.
  # (If we filtered first, n_eligible would only count students who took at
  # least one BIOL course — which understates the true eligible population.)
  if (!is.null(opt$subject_code) && length(opt$subject_code) > 0) {
    enrolled <- enrolled %>%
      filter(subject_code %in% opt$subject_code)
  }
  if (!is.null(opt$subject_course) && length(opt$subject_course) > 0) {
    enrolled <- enrolled %>%
      filter(subject_course %in% opt$subject_course)
  }

  # --- Step 5: Set the course grain ---
  # n_students = distinct population students who took this course at position X.
  # pct_pop = n_students / n_eligible (how many of the students who REACHED
  # this position actually took this course there).
  # Campus is part of the key: the same course delivered in Albuquerque and at a
  # branch is two offerings with different students, and a row that merges them
  # reads as a single main-campus course. n_eligible stays population-wide, so
  # pct_pop is the share of all students who reached this position and took the
  # course *on this campus*.
  #
  # opt$group_campus = FALSE drops campus from the key. This is a deliberate
  # exception to the CEDAR campus policy, of the same kind get_course_pairs()
  # takes: when the question is about one student's trajectory rather than about
  # a course's delivery, campus does not belong in the key. A student who took
  # ENGL 1120 online and PSYC 1110 in Albuquerque has one trajectory, and
  # splitting their row by delivery campus answers a different question while
  # halving every count on a small population. Campus SCOPING (opt$campus) is
  # unaffected and still applies. Only pass FALSE when the caller is reading
  # trajectories; a delivery-mix or course-audience view must keep the default.
  group_campus <- opt$group_campus %||% TRUE
  course_key_cols <- if (isTRUE(group_campus)) {
    c("campus", "subject_course")
  } else {
    "subject_course"
  }
  timing_keys <- if (isTRUE(group_campus)) {
    c("campus", "subject_course", "subject_code", "relative_term")
  } else {
    c("subject_course", "subject_code", "relative_term")
  }

  # A course may have multiple recorded titles across terms. Resolve the most
  # common title inside the same campus-course grain used by the metric.
  course_titles <- enrolled %>%
    group_by(across(all_of(c(course_key_cols, "course_title")))) %>%
    summarize(n = n(), .groups = "drop") %>%
    group_by(across(all_of(course_key_cols))) %>%
    slice_max(n, n = 1, with_ties = FALSE) %>%
    ungroup() %>%
    select(all_of(course_key_cols), course_title)

  # --- Step 6: Count students per course per x-axis position ---

  # n_eligible is returned either way — it is what tells a reader how thin a
  # position is — but it only drives pct_pop under the conditional denominator.
  denominator <- match.arg(opt$denominator %||% "eligible", c("eligible", "population"))
  n_population <- length(pop_ids)

  timing <- enrolled %>%
    group_by(across(all_of(timing_keys))) %>%
    summarize(n_students = n_distinct(student_id), .groups = "drop") %>%
    left_join(n_eligible_df, by = "relative_term") %>%
    mutate(pct_pop = if (denominator == "population") {
      round(n_students / n_population, 3)
    } else {
      round(n_students / n_eligible, 3)
    }) %>%
    left_join(course_titles, by = course_key_cols) %>%
    filter(n_students >= min_cell_n)

  # --- Step 7: Compute each course's median x-axis position ---
  # Used as the sort key in the heatmap: courses taken earlier appear at the top.
  # Each enrollment row contributes one relative_term value, so a course taken
  # by 30 students at Term 2 and 10 at Term 3 gets median ~2.25.
  median_terms <- enrolled %>%
    group_by(across(all_of(course_key_cols))) %>%
    summarize(median_term = median(relative_term), .groups = "drop")

  timing <- timing %>%
    left_join(median_terms, by = course_key_cols)

  # --- Step 8: Drop courses below the minimum student threshold ---
  # min_n applies to total students across ALL x-axis positions for a course.
  # A course taken by 5 students in Term 1 and 3 in Term 2 has total=8 and
  # would be dropped at the default min_n=10.
  course_totals <- enrolled %>%
    group_by(across(all_of(course_key_cols))) %>%
    summarize(total_students = n_distinct(student_id), .groups = "drop") %>%
    filter(total_students >= min_n) %>%
    select(all_of(course_key_cols))

  timing <- timing %>%
    semi_join(course_totals, by = course_key_cols) %>%
    arrange(across(any_of(c("campus", "subject_course"))), relative_term)

  n_course_groups <- nrow(distinct(timing, across(all_of(course_key_cols))))
  message("[pathway.R] Returning timing data for ", n_course_groups,
          " campus-course groups across ", n_distinct(timing$relative_term),
          " relative terms.")

  # Tag the result with the x_axis mode so plot_curriculum_map() knows which
  # axis labels to use without being told again.
  # Also attach timing_meta so the UI can surface filtering context without
  # re-computing it in the module.
  attr(timing, "x_axis") <- x_axis
  attr(timing, "denominator") <- denominator
  attr(timing, "timing_meta") <- list(
    n_population         = length(pop_ids),
    n_analyzed           = n_analyzed,
    start_classification = opt$start_classification %||% NULL,
    min_n                = min_n,
    min_band_n           = min_band_n,
    min_cell_n           = min_cell_n,
    n_bands_suppressed   = n_bands_suppressed,
    n_courses            = n_course_groups,
    # Students dropped because their record starts at the edge of the data, so a
    # credit position could not be established for them. Zero on every non-credit
    # axis. The UI states this rather than letting the cohort silently shrink.
    n_truncated          = n_truncated,
    n_classification_not_known = n_classification_not_known
  )
  return(timing)
}


#' Plot Curriculum Map Heatmap
#'
#' Visualizes course timing data as a heatmap: relative term on the x-axis,
#' course on the y-axis (sorted by median term taken), and cell fill showing
#' what percentage of eligible cohort students took that course in that term.
#'
#' @param timing_data Data frame. Output of `get_course_timing()`.
#' @param opt List of options:
#'   \describe{
#'     \item{`title`}{Character. Plot title. Default: `"Curriculum Map"`.}
#'     \item{`pct_label_threshold`}{Numeric (0-1). Only show percentage labels
#'       inside cells above this value. Default: `0.05` (5%).}
#'     \item{`fill_color`}{Character. High-end fill color. Defaults to the CEDAR
#'       green (`CEDAR_COLORS["green"]`). Can be any ggplot2-compatible color.}
#'     \item{`facet_by_subject`}{Logical. If `TRUE`, facet rows by subject code
#'       (e.g., all BIOL courses grouped, then CHEM, etc.). Default: `FALSE`.}
#'     \item{`top_n`}{Integer. Maximum number of courses to display. Courses
#'       are ranked by their peak `pct_pop` across all terms; only the top
#'       `top_n` are shown. Default: `40`.}
#'     \item{`min_pct`}{Numeric (0–1). Courses where no term exceeds this
#'       percentage are dropped before applying `top_n`. Default: `0.05`.}
#'   }
#'
#' @return A ggplot2 object. Use `ggsave()` to save or display in RStudio viewer.
#'
#' @examples
#' \dontrun{
#' timing <- get_course_timing(cedar_registrations, cohort, opt = list())
#' plot_curriculum_map(timing)
#'
#' # Save to file
#' p <- plot_curriculum_map(timing, opt = list(title = "Radiologic Sciences Pathway"))
#' ggsave("output/radiology-pathway.png", p, width = 12, height = 8)
#'
#' # Subject-only view
#' plot_curriculum_map(timing %>% filter(subject_code %in% c("BIOL","CHEM","PHYS")))
#' }
#'
#' @seealso [get_course_timing()]
#' @export
plot_curriculum_map <- function(timing_data, opt = list()) {

  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    stop("[pathway.R] ggplot2 is required for plot_curriculum_map()")
  }

  title               <- opt$title               %||% "Curriculum Map"
  note                <- opt$note                %||% NULL
  pct_label_threshold <- opt$pct_label_threshold %||% 0.05
  fill_color          <- opt$fill_color          %||% unname(CEDAR_COLORS["green"])
  facet_by_subject    <- opt$facet_by_subject    %||% FALSE
  top_n               <- opt$top_n               %||% 40L
  min_pct             <- opt$min_pct             %||% 0.05
  # Prefer the x_axis mode embedded in the data (set by get_course_timing),
  # falling back to opt$x_axis, then "relative_term"
  x_axis <- attr(timing_data, "x_axis") %||% opt$x_axis %||% "relative_term"
  # The subtitle states what the denominator IS, so it has to follow the data
  # rather than assume the conditional one. A chart that says "denominator =
  # students who reached that term" while dividing by the whole population is
  # describing a different calculation than the one it drew.
  denominator <- attr(timing_data, "denominator") %||% opt$denominator %||% "eligible"

  if (nrow(timing_data) == 0) {
    message("[pathway.R] plot_curriculum_map: timing_data is empty, returning NULL")
    return(NULL)
  }

  has_campus <- "campus" %in% names(timing_data)
  timing_data <- timing_data %>%
    mutate(
      .course_key = if (has_campus) {
        paste(campus, subject_course, sep = "|")
      } else {
        as.character(subject_course)
      },
      .course_label = if (has_campus) {
        paste(subject_course, campus, sep = " · ")
      } else {
        as.character(subject_course)
      }
    )

  # Drop campus-course groups that never exceed min_pct in any term.
  timing_data <- timing_data %>%
    group_by(.course_key) %>%
    filter(max(pct_pop, na.rm = TRUE) >= min_pct) %>%
    ungroup()

  # If still more than top_n groups, keep only the top_n by peak pct_pop.
  if (dplyr::n_distinct(timing_data$.course_key) > top_n) {
    top_courses <- timing_data %>%
      group_by(.course_key) %>%
      summarize(peak_pct = max(pct_pop, na.rm = TRUE), .groups = "drop") %>%
      dplyr::slice_max(peak_pct, n = top_n) %>%
      pull(.course_key)
    timing_data <- timing_data %>% filter(.course_key %in% top_courses)
  }

  message("[pathway.R] Plotting ", dplyr::n_distinct(timing_data$.course_key),
          " campus-course groups.")

  # Order campus-course groups by median term, then label.
  course_order <- timing_data %>%
    select(.course_key, .course_label, median_term) %>%
    distinct() %>%
    arrange(median_term, .course_label) %>%
    pull(.course_label)

  plot_data <- timing_data %>%
    mutate(
      .course_label = factor(.course_label, levels = rev(course_order)),
      label          = ifelse(pct_pop >= pct_label_threshold,
                              scales::percent(pct_pop, accuracy = 1),
                              "")
    )

  p <- ggplot2::ggplot(
    plot_data,
    ggplot2::aes(x = relative_term, y = .course_label, fill = pct_pop)
  ) +
    ggplot2::geom_tile(color = "white", linewidth = 0.4) +
    ggplot2::geom_text(
      ggplot2::aes(label = label),
      size = 3.5, color = "white", fontface = "bold"
    ) +
    ggplot2::scale_fill_gradient(
      low      = "#EAF1EC",   # pale cedar tint — sequential ramp toward fill_color
      high     = fill_color,
      na.value = unname(CEDAR_COLORS["gray"]),
      labels   = scales::percent_format(accuracy = 1),
      name     = "% of students\n(in that term)"
    ) +
    {
      x_breaks <- sort(unique(plot_data$relative_term))
      if (x_axis == "classification") {
        class_labels <- c("0" = CLASSIFICATION_FIRST_TERM, "1" = "Freshman", "2" = "Sophomore",
                          "3" = "Junior",   "4" = "Senior")
        ggplot2::scale_x_continuous(
          breaks = x_breaks,
          labels = class_labels[as.character(x_breaks)]
        )
      } else if (x_axis %in% c("inst_credit_band", "overall_credit_band",
                               "unm_credit_band")) {
        band_labels <- c("1" = "0–30", "2" = "31–60", "3" = "61–90",
                         "4" = "91–120", "5" = "121+")
        ggplot2::scale_x_continuous(
          breaks = x_breaks,
          labels = band_labels[as.character(x_breaks)]
        )
      } else {
        ggplot2::scale_x_continuous(
          breaks = x_breaks,
          labels = paste0("Term\n", x_breaks)
        )
      }
    } +
    ggplot2::labs(
      title    = title,
      subtitle = {
        position <- dplyr::case_when(
          x_axis == "classification"      ~ "at that classification level",
          x_axis == "inst_credit_band"    ~ "at that UNM-credit band (transfer not included; 30-credit bands)",
          x_axis == "overall_credit_band" ~ "at that overall-credit band (UNM + transfer; 30-credit bands)",
          x_axis == "unm_credit_band"     ~ "at that credit band (UNM credits entering the term; 30-credit bands)",
          TRUE                            ~ "in that relative term"
        )
        if (denominator == "population") {
          paste0("Each cell = % of ALL population students who took this course ", position,
                 ". Denominator = the whole population, so cells are comparable across the axis ",
                 "and a row sums to the share who ever took the course.")
        } else {
          paste0("Each cell = % of population students who took this course ", position,
                 ". Denominator = students who reached that position.")
        }
      },
      x = NULL,
      y = NULL,
      caption = {
        base_caption <- dplyr::case_when(
          x_axis == "classification" ~
            "Classification at time of enrollment (Freshman/Sophomore/Junior/Senior).",
          x_axis == "inst_credit_band" ~
            "Credit bands based on institution credits attempted (UNM only) at time of enrollment.",
          x_axis == "overall_credit_band" ~
            "Credit bands based on overall credits earned (UNM + transfer) at time of enrollment.",
          x_axis == "unm_credit_band" ~
            "Credit bands based on UNM credits completed before the term, from class-list records.",
          TRUE ~
            paste0("Relative terms count from each student's first enrolled term, ",
                   "excluding summer unless opt$include_summer = TRUE.")
        )
        if (!is.null(note)) paste0(base_caption, "\n", note) else base_caption
      }
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      panel.grid    = ggplot2::element_blank(),
      axis.text.y   = ggplot2::element_text(size = 9),
      axis.text.x   = ggplot2::element_text(size = 9),
      plot.title    = ggplot2::element_text(face = "bold", size = 11),
      plot.subtitle = ggplot2::element_text(size = 8, color = "grey40"),
      plot.caption  = ggplot2::element_text(size = 7, color = "grey50"),
      plot.margin   = ggplot2::margin(6, 6, 6, 6),
      legend.position = "right"
    )

  if (facet_by_subject && "subject_code" %in% names(plot_data)) {
    p <- p + ggplot2::facet_grid(
      rows     = ggplot2::vars(subject_code),
      scales   = "free_y",
      space    = "free_y"
    )
  }

  return(p)
}


# Null-coalescing operator - define only if not already loaded.
if (!exists("%||%")) {
  `%||%` <- function(a, b) if (!is.null(a)) a else b
}
