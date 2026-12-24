# retention-dashboard.R — Bird's Eye > Retention: are students coming back?
#
# Settled return first (decided 2026-11-19): one term type at a time, how
# often enrolled students came back the next regular term and whether that is
# rising or falling; who is not coming back, by the warning signs known by the
# end of the term; each college; and the courses where a
# DFW grade goes with not coming back the most. The return watch (this term's
# students not yet registered, against the same day a year earlier) joins it
# as the top section once the snapshots allow exact comparisons (ROADMAP).
#
# The return rate leads at each semester since a student arrived (decided
# 2026-11-26: "overall rates obscure too much and everything gets washed
# out"; "first semester retention over time, 2nd, 3rd"), first-time and
# transfer students apart (student_term_semesters(), branches/population.R).
# Not by classification: a student's first term has none of its own, where
# the semester since arrival counts every student who arrived (ISSUES I92).
# Every student stays on the page, seniors included, and the rate for every
# student together is drawn faint behind.
#
# Every rate is get_return_rates() (cones/return-rates.R) over
# cedar_student_terms; the trend is compute_rate_trend(); the courses are
# get_stopout() (cones/stopout.R) over the latest terms' students. The payload
# is typed; format_retention_dashboard() is its one text rendering.
#
# Each entering class followed one to four regular terms on
# (get_entering_class_retention(), cones/entering-class-retention.R) sits
# beside the one-step return: where a class is lost, not only how many.
#
# Who the rates count is stated with them: retention_scope_facts() counts the
# latest term's students by how the record says they arrived (first-time, a
# new transfer, or neither), which of them are new that term (their 1st
# semester, as the semester lines read it), and the students at another
# level, who are left out; describe_retention_scope() words it for the page's
# data scope bar.
#
# Depends on: get_return_rates(), get_stopout(), compute_rate_trend(),
#             get_entering_class_retention(), student_term_semesters()

# The warning signs known by the end of a term (get_return_rates()'s
# RETURN_RATE_SIGNS), as the page names them.
RETENTION_SIGNS <- c(late_withdrawal = "A late withdrawal", dfw = "A DFW grade",
                     passed_none = "Passed none of their courses",
                     light_load = paste0("Fewer than ", FULL_TIME_TERM_CREDITS, " credits"),
                     low_gpa = paste0("GPA under ", formatC(EXIT_GPA_FLOOR, format = "f", digits = 1), " coming in"))
# The same signs inside a sentence.
RETENTION_SIGN_WORDS <- c(late_withdrawal = "a late withdrawal", dfw = "a D, an F or another grade that does not count as passing",
                          passed_none = "no courses passed at all",
                          light_load = paste0("fewer than ", FULL_TIME_TERM_CREDITS, " credits"),
                          low_gpa = paste0("a GPA under ", formatC(EXIT_GPA_FLOOR, format = "f", digits = 1), " coming into the term"))
# How many of them a student had, the last group every count from it up.
RETENTION_SIGN_COUNTS <- c("No sign", "One sign", "Two signs", "Three or more")
# One sign's three lines: its students, the students without it, and how much
# of the group that did not come back carried it.
RETENTION_SIGN_LINES <- c(with = "With the sign", without = "Without it",
                          share = "Of those who did not come back, had it")
# Warning Signs Among Those Who Left: how many signs a student had to be
# counted (the section's switch), and its two lines, the students who did not
# come back and, for how common the signs are anyway, those who did.
RETENTION_SIGN_REACH <- c(one = "At least one sign", two = "Two or more signs")
RETENTION_SIGN_REACH_FROM <- c(one = 1L, two = 2L)
RETENTION_SIGN_REACH_LINES <- c(left = "Did not come back", back = "Came back")

# The line of every student the page counts, whatever their semester here: At
# a Glance's first line, and the dotted line behind the semesters.
RETENTION_EVERYONE_LINE <- "Every student together"
# With a college chosen, the line its students' are set against: DFW Rates'
# name for the same line.
RETENTION_UNIVERSITY_LINE <- "UNM, every college"

# The level of the chi-squared test a course's gap must pass to be listed.
RETENTION_COURSE_ALPHA <- 0.05

#' Build the retention dashboard payload
#'
#' @param student_terms `cedar_student_terms`.
#' @param attempts `cedar_attempts`, for the courses section.
#' @param degrees `cedar_degrees`, so a degree counts as completion there.
#' @param opt `term_type` (one anchor term type; required), `student_level`
#'   (level codes; NULL keeps every level), `campus` (home campuses; NULL
#'   keeps every campus), `college` (college codes: the students whose major
#'   that term is in one of them; NULL keeps every college, and needs `dims`
#'   otherwise), `data_edges` (required), `min_n` (observable
#'   student-terms a group-term needs for a rate; default 30), `course_terms`
#'   (how many of the latest anchor terms the courses section reads; default
#'   3), `course_min_n` / `course_min_dfw_n` (get_stopout()'s guards; default
#'   100 and 20).
#' @param programs `cedar_programs`, or NULL: then `who` and `milestones`
#'   (which read how the record says a student arrived) are left out.
#' @param dims The dimension tables, to name the colleges chosen
#'   (`meta$college_name`); required with `opt$college`.
#' @return A `retention_dashboard` list: `meta`; `who` (retention_scope_facts()
#'   for the latest term read: the students counted, how they started, and
#'   the levels left out); `series` (one row per anchor
#'   term: the counts and `return_pct`); `trend` (compute_rate_trend() of the
#'   series); `signs` (per sign and term: with and without the sign, and the
#'   share of the term's non-returners who had it); `signs_latest` (each
#'   sign's latest term); `sign_counts` (per term with posted grades and
#'   number of signs, `n_signs` 0 to 3 where 3 is three or more: `label`,
#'   `n_observable`, `n_returned`, `return_pct`, `n_left` and
#'   `left_share_pct`, its share of the term's students who did not come
#'   back; every count a row in every term) and `sign_count_trend`
#'   (compute_rate_trend() of each count's line); `sign_stages` (the same
#'   counts for the students in each semester since they arrived, first-time
#'   and transfer apart: retention_sign_stages(); NULL without `programs`);
#'   `stages` (retention_stage_series(): each semester
#'   since arrival's series and trend, first-time and transfer students apart,
#'   and who is in no semester's line; NULL without `programs`);
#'   `college_stages` (the same lines for each college's students, by their
#'   primary major's college in the term read: retention_college_stages(),
#'   which the College page reads; NULL without `programs`); `groups` (each college read
#'   in the latest term, or with `opt$college` each of its departments, by
#'   the primary major's department: its series and trend, `dimension`
#'   "college" or "department"; `meta$n_groups_past` counts the others);
#'   `university` (with `opt$college`, UNM's own `series` for the same
#'   level, campuses and term type, every college together; NULL
#'   otherwise); `courses`
#'   (get_stopout()'s `by_course` over the latest `course_terms` anchors with
#'   posted grades, its `terms` and coverage, and `listed`: the 25 gaps beyond
#'   chance that stand for the most students, `excess_not_back`);
#'   `milestones` (get_entering_class_retention() for the scope's entering
#'   classes, four steps). A scope
#'   with no readable return has an empty `series` and NULL elsewhere.
build_retention_dashboard <- function(student_terms, attempts, degrees, opt = list(), programs = NULL, dims = NULL) {
  term_type <- opt$term_type
  if (length(term_type) != 1L || is.na(term_type)) {
    stop("[retention-dashboard.R] opt$term_type (one term type) is required.", call. = FALSE)
  }
  if (!is.null(opt$college) && is.null(dims)) {
    stop("[retention-dashboard.R] a college chosen (opt$college) needs dims, to name it.", call. = FALSE)
  }
  min_n <- as.integer(opt$min_n %||% 30L)
  scope <- list(term_type = term_type, student_level = opt$student_level, campus = opt$campus,
                college = opt$college, data_edges = opt$data_edges, min_n = min_n)
  rates <- function(group_cols) get_return_rates(student_terms, c(scope, list(group_cols = group_cols)), degrees)

  overall <- rates(character(0))
  series <- overall$rates %>% filter(n_observable > 0L)
  # With a college chosen, UNM's own line for the same students otherwise:
  # what the college's line is set against.
  university <- if (is.null(opt$college)) NULL else {
    get_return_rates(student_terms, c(scope[setdiff(names(scope), "college")], list(group_cols = character(0))),
                     degrees)$rates %>% filter(n_observable > 0L)
  }
  meta <- list(term_type = term_type, student_level = opt$student_level, campus = opt$campus,
               college = opt$college,
               college_name = if (is.null(opt$college)) NULL
                              else dplyr::coalesce(unname(college_code_names(dims)[opt$college]), opt$college),
               min_n = min_n, edge = overall$meta$edge, graded_edge = overall$meta$graded_edge,
               n_enrolled = sum(overall$rates$n_enrolled), n_graduated = sum(overall$rates$n_graduated),
               n_finished_between = sum(overall$rates$n_finished_between),
               n_applied_between = sum(overall$rates$n_applied_between),
               n_unobservable = sum(overall$rates$n_unobservable),
               unsettled = overall$rates %>% filter(n_unobservable > 0L) %>% select(term, n_unobservable),
               n_groups_past = 0L)
  # A scope with no student whose return can be read (a campus with none at
  # this level, say) is an answer, not an error: an empty payload says so.
  if (nrow(series) == 0L) {
    return(structure(list(meta = meta, who = NULL, series = series, university = university, trend = NULL,
                          signs = NULL, signs_latest = NULL,
                          sign_counts = NULL, sign_count_trend = NULL, sign_stages = NULL,
                          stages = NULL, college_stages = NULL, groups = NULL,
                          courses = list(terms = integer(0), by_course = NULL, listed = NULL),
                          milestones = NULL),
                     class = "retention_dashboard"))
  }
  trend <- compute_rate_trend(series %>% transmute(term, k = n_returned, n = n_observable))

  # Every sign in one pass: a row a term and combination of signs. Each sign
  # apart (a student may carry several): with it, without it, and the share
  # of the term's non-returners who had it. A sign that is unknown for a
  # student (no posted grade, say) puts them in neither group.
  combos <- rates(names(RETENTION_SIGNS))$rates %>% filter(n_observable > 0L)
  signs <- bind_rows(lapply(names(RETENTION_SIGNS), function(sign) {
    combos %>%
      filter(!is.na(.data[[sign]])) %>%
      group_by(term) %>%
      summarize(
        n_with = sum(n_observable[.data[[sign]]]),
        returned_with = sum(n_returned[.data[[sign]]]),
        n_without = sum(n_observable[!.data[[sign]]]),
        returned_without = sum(n_returned[!.data[[sign]]]),
        .groups = "drop"
      ) %>%
      mutate(sign = sign,
             return_with_pct = if_else(n_with >= min_n, 100 * returned_with / n_with, NA_real_),
             return_without_pct = if_else(n_without >= min_n, 100 * returned_without / n_without, NA_real_),
             nonreturners = (n_with - returned_with) + (n_without - returned_without),
             share_of_nonreturners_pct = if_else(nonreturners > 0,
                                                 100 * (n_with - returned_with) / nonreturners, NA_real_))
  })) %>%
    select(sign, term, n_with, returned_with, return_with_pct, n_without, returned_without,
           return_without_pct, nonreturners, share_of_nonreturners_pct)

  sign_counts <- retention_sign_counts(combos, overall$meta$graded_edge, min_n)
  sign_count_trend <- compute_rate_trend(
    sign_counts %>% filter(n_observable > 0L) %>% transmute(n_signs, term, k = n_returned, n = n_observable),
    group_cols = "n_signs")

  latest <- max(series$term)
  # Each semester since arrival, for the students whose arrival is on
  # record, for the scope and for each college's students; without the
  # declarations there is none to read.
  stages <- NULL
  college_stages <- NULL
  sign_stages <- NULL
  if (!is.null(programs)) {
    semesters <- student_term_semesters(student_terms %>% filter(enrolled), programs) %>%
      select(student_id, term, entry_type, semester_here)
    placed <- student_terms %>% left_join(semesters, by = c("student_id", "term"))
    by_semester <- function(extra) {
      get_return_rates(placed, c(scope, list(group_cols = c("entry_type", "semester_here", extra))), degrees)$rates
    }
    # The declarations' first term is the first whose arrivals are recorded.
    recorded <- as.integer(programs$term[!is.na(programs$student_population)])
    if (length(recorded) == 0L) stop("[retention-dashboard.R] programs records no student_population.", call. = FALSE)
    stages <- retention_stage_series(by_semester(character(0)), min_n, latest, arrivals_from = min(recorded))
    college_stages <- retention_college_stages(by_semester("primary_college_code"), min_n, latest,
                                               arrivals_from = min(recorded))
    sign_stages <- retention_sign_stages(by_semester(names(RETENTION_SIGNS)), overall$meta$graded_edge, min_n,
                                         arrivals_from = min(recorded))
  }

  # Each college: its series (rates and their counts) and trend, over the
  # terms it had min_n observable. A college not read in the latest term
  # (merged, say) is left out and counted. The College page reads its line.
  # With a college chosen, each of its departments instead.
  by <- if (is.null(opt$college)) c(college = "primary_college_code") else c(department = "primary_dept_code")
  groups <- bind_rows(lapply(names(by), function(dimension) {
    col <- by[[dimension]]
    r <- rates(col)$rates %>%
      filter(!is.na(.data[[col]]), nzchar(.data[[col]]), n_observable >= min_n) %>%
      transmute(group = .data[[col]], term, n_observable, n_returned, return_pct)
    tr <- compute_rate_trend(r %>% transmute(group, term, k = n_returned, n = n_observable), group_cols = "group")
    r %>%
      group_by(group) %>%
      summarize(terms = list(term), rates = list(return_pct), observable = list(n_observable),
                returned = list(n_returned), .groups = "drop") %>%
      inner_join(tr, by = "group") %>%
      mutate(dimension = dimension)
  }))
  meta$n_groups_past <- sum(groups$last_term < latest)
  groups <- groups %>% filter(last_term == latest)

  # The slowest part; the page reads it on its own (opt$courses = FALSE).
  courses <- if (isFALSE(opt$courses)) NULL else retention_dashboard_course_list(student_terms, attempts, degrees, series, opt)

  structure(list(
    meta = meta,
    who = if (is.null(programs)) NULL
          else retention_scope_facts(student_terms, programs, c(opt, list(college_name = meta$college_name)), latest),
    series = series, university = university, trend = trend, signs = signs,
    signs_latest = signs %>% group_by(sign) %>% filter(term == max(term)) %>% ungroup(),
    sign_counts = sign_counts, sign_count_trend = sign_count_trend, sign_stages = sign_stages,
    stages = stages, college_stages = college_stages, groups = groups, courses = courses,
    milestones = if (isFALSE(opt$milestones)) NULL else retention_dashboard_milestones(student_terms, degrees, opt, programs)
  ), class = "retention_dashboard")
}

#' How many warning signs each student had, and how often each count came back
#'
#' A student's signs counted over RETENTION_SIGNS, an unknown sign counted as
#' not held; the counts from the last of RETENTION_SIGN_COUNTS up are one
#' group. Read only in terms with posted grades: past them two of the signs
#' are unknown for everyone, and a count of the rest is not the same count.
#'
#' @param combos get_return_rates()'s rows grouped by every sign.
#' @param graded_edge The last term with posted grades.
#' @param min_n Students whose return can be read that a rate needs.
#' @param by Columns of `combos` that set groups of students apart (a
#'   semester since arrival, say); none counts every student together.
#' @return One row per group, term and count (every count in every term a
#'   group has students in): the `by` columns, `term`, `n_signs`, `label`,
#'   `n_observable`, `n_returned`, `return_pct`, `n_left`, `left_share_pct`
#'   (of the group's students who did not come back that term).
retention_sign_counts <- function(combos, graded_edge, min_n, by = character(0)) {
  missing <- setdiff(by, names(combos))
  if (length(missing) > 0L) {
    stop("[retention-dashboard.R] retention_sign_counts(): combos lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  top <- length(RETENTION_SIGN_COUNTS) - 1L
  counted <- combos %>%
    filter(term <= graded_edge) %>%
    mutate(n_signs = pmin(as.integer(rowSums(across(all_of(names(RETENTION_SIGNS)), ~ .x %in% TRUE))), top)) %>%
    group_by(across(all_of(c(by, "term", "n_signs")))) %>%
    summarize(n_observable = sum(n_observable), n_returned = sum(n_returned), .groups = "drop")
  read <- counted %>% distinct(across(all_of(c(by, "term")))) %>% arrange(across(all_of(c(by, "term"))))
  grid <- read[rep(seq_len(nrow(read)), each = top + 1L), , drop = FALSE]
  grid$n_signs <- rep(0:top, times = nrow(read))
  grid %>%
    left_join(counted, by = c(by, "term", "n_signs"), relationship = "one-to-one") %>%
    mutate(across(c(n_observable, n_returned), ~ dplyr::coalesce(.x, 0L)),
           label = RETENTION_SIGN_COUNTS[n_signs + 1L],
           return_pct = if_else(n_observable >= min_n, 100 * n_returned / n_observable, NA_real_),
           n_left = n_observable - n_returned) %>%
    group_by(across(all_of(c(by, "term")))) %>%
    mutate(left_share_pct = if (sum(n_left) > 0L) 100 * n_left / sum(n_left) else NA_real_) %>%
    ungroup() %>%
    select(all_of(by), term, n_signs, label, n_observable, n_returned, return_pct, n_left, left_share_pct)
}

#' The signs counted for the students in each semester since they arrived
#'
#' retention_sign_counts() for one kind of student at one point in their time
#' here: first-time and transfer students apart, a semester a group, as How
#' Often Students Come Back draws them (retention_stage_series()). A
#' semester's term is read only when the arrival records reach back to the
#' earliest start it can hold, and a semester is kept when it has `min_n`
#' students whose return can be read in the latest term with posted grades.
#' A student with no start on record, or past the `last` semester, is in none.
#'
#' @param rates get_return_rates()'s `rates`, grouped by `entry_type`,
#'   `semester_here` and every sign, over fall or spring terms.
#' @param graded_edge,min_n As retention_sign_counts().
#' @param arrivals_from The first term whose arrivals are recorded.
#' @param last The last semester read.
#' @return retention_sign_counts()'s rows with `entry_type`, `stage` and
#'   `stage_label` first; no row when no semester is read.
retention_sign_stages <- function(rates, graded_edge, min_n, arrivals_from, last = RETENTION_SEMESTER_LAST) {
  missing <- setdiff(c("term", "entry_type", "semester_here", names(RETENTION_SIGNS), "n_observable", "n_returned"),
                     names(rates))
  if (length(missing) > 0L) stop("[retention-dashboard.R] retention_sign_stages(): rates lacks ", paste(missing, collapse = ", "), call. = FALSE)
  if (length(arrivals_from) != 1L || !is.finite(arrivals_from)) {
    stop("[retention-dashboard.R] arrivals_from must be one term code.", call. = FALSE)
  }
  placed <- rates %>% filter(n_observable > 0L, !is.na(entry_type))
  if (length(unique(as.integer(placed$term) %% 100L)) > 1L) {
    stop("[retention-dashboard.R] rates must be of one term type: a semester's starters differ between falls and springs.", call. = FALSE)
  }
  if (anyNA(placed$semester_here)) {
    stop("[retention-dashboard.R] a fall or spring student-term with an arrival has no semester.", call. = FALSE)
  }
  placed <- placed %>%
    mutate(stage = as.integer(semester_here)) %>%
    filter(stage <= last, semester_earliest_arrival(term, stage) >= arrivals_from)
  counts <- retention_sign_counts(placed, graded_edge, min_n, by = c("entry_type", "stage"))
  if (nrow(counts) > 0L) {
    latest <- .retention_signs_latest_term(counts)
    counts <- counts %>%
      group_by(entry_type, stage) %>%
      filter(sum(n_observable[term == latest]) >= min_n) %>%
      ungroup()
  }
  counts %>%
    mutate(stage_label = retention_semester_label(stage, term), .after = stage) %>%
    arrange(entry_type, stage, term, n_signs)
}

# The latest term a set of sign counts is read in: the rows are already
# bounded by the graded edge, so this is their own latest term, not an edge.
.retention_signs_latest_term <- function(counts) {
  # MAX-TERM-OK: the counts' own latest term, read within the graded edge
  max(counts$term)
}

#' One semester's sign counts, for one kind of student
#'
#' @param payload `build_retention_dashboard()` output.
#' @param entry "first_time" or "transfer".
#' @param stage The semester since arrival.
#' @return The rows of `payload$sign_stages` for that semester; an error when
#'   it is not read.
retention_sign_stage_rows <- function(payload, entry, stage) {
  if (length(entry) != 1L || !entry %in% names(RETENTION_STAGE_ENTRIES)) {
    stop("[retention-dashboard.R] retention_sign_stage_rows(): entry is one of ",
         paste(names(RETENTION_STAGE_ENTRIES), collapse = ", "), call. = FALSE)
  }
  stage <- suppressWarnings(as.integer(stage))
  if (length(stage) != 1L || is.na(stage)) {
    stop("[retention-dashboard.R] retention_sign_stage_rows(): stage is one semester since arrival.", call. = FALSE)
  }
  if (is.null(payload$sign_stages)) {
    stop("[retention-dashboard.R] no semester's signs are counted: the payload was built without the declarations.", call. = FALSE)
  }
  rows <- payload$sign_stages[payload$sign_stages$entry_type == entry & payload$sign_stages$stage == stage, , drop = FALSE]
  if (nrow(rows) == 0L) {
    stop("[retention-dashboard.R] the signs are not read for ", RETENTION_STAGE_WORDS[[entry]], " in their ",
         .retention_ordinal(stage), " semester.", call. = FALSE)
  }
  rows
}

#' The semesters whose signs are counted, for one kind of student
#'
#' @param payload `build_retention_dashboard()` output.
#' @param entry "first_time" or "transfer".
#' @return The semesters read, in order, named by their labels; none when the
#'   payload has no semester for them.
retention_sign_stage_choices <- function(payload, entry) {
  s <- payload$sign_stages
  if (is.null(s)) return(stats::setNames(integer(0), character(0)))
  read <- distinct(s[s$entry_type == entry, c("stage", "stage_label"), drop = FALSE]) %>% arrange(stage)
  stats::setNames(read$stage, read$stage_label)
}

# The last semester drawn as a line. Later semesters are not pooled into it:
# each year a pooled "or later" line would take in students from further back
# in the records, so its trend would follow the records' length.
RETENTION_SEMESTER_LAST <- 8L

# How a stage's students started, as the page's control offers them and in
# the sentence's words.
RETENTION_STAGE_ENTRIES <- c(first_time = ARRIVAL_STARTED_FIRST_TIME, transfer = ARRIVAL_STARTED_TRANSFER)
RETENTION_STAGE_WORDS <- c(first_time = "first-time students", transfer = "transfer students")

.retention_ordinal <- function(k) {
  k <- as.integer(k)
  paste0(k, ifelse(k %% 100L %in% 11:13, "th", c("th", "st", "nd", "rd", rep("th", 6))[k %% 10L + 1L]))
}

# Whether a semester's students started in a spring: in a fall the even
# semesters, in a spring the odd ones (a summer start counts with the fall
# after it).
.retention_spring_start <- function(stage, term) {
  (as.integer(stage) %% 2L == 1L) == (as.integer(term) %% 100L == 10L)
}

#' A semester's name: "1st semester", "2nd semester (spring start)", ...
#'
#' Marked when its students started in a spring, so that a fall's 2nd
#' semester is not read as the fall's freshmen.
#' @param stage Semester since arrival.
#' @param term The fall or spring term it is read in.
retention_semester_label <- function(stage, term) {
  paste0(.retention_ordinal(stage), " semester", ifelse(.retention_spring_start(stage, term), " (spring start)", ""))
}

#' Each semester since arrival's return series, first-time and transfer
#' students apart
#'
#' A stage is a semester since the student arrived (student_term_semesters()),
#' 1st to `last`. A stage's term is read when it has `min_n` students whose
#' return can be read, and only when the arrival records reach back to the
#' earliest start it can hold (semester_earliest_arrival()): before that its
#' students are partly unplaceable, so the share would be of an incomplete
#' set. A stage read in some term but not the latest is left out. Every
#' student in no line is counted: no start on record (readmitted, moved from
#' another level, here before the records begin), a semester after `last`,
#' or a term the records do not reach back far enough for.
#'
#' @param rates get_return_rates()'s `rates`, grouped by `entry_type` and
#'   `semester_here`, over fall or spring terms.
#' @param min_n Students whose return can be read a stage's term needs.
#' @param latest The latest term the page reads.
#' @param arrivals_from The first term whose arrivals are recorded.
#' @param last The last semester drawn.
#' @return list(`series`: one row per entry type, stage and term read, with
#'   `entry_type`, `stage`, `stage_label`, `term`, `n_observable`,
#'   `n_returned`, `return_pct`; `trend`: compute_rate_trend() per entry type
#'   and stage, with `stage_label`; `unplaced`: `n_no_start`, `n_beyond`
#'   (after `last`) and `n_before_records`, students summed over the terms;
#'   `n_past`: `entry_type` and stages left out; `last`; `arrivals_from`).
retention_stage_series <- function(rates, min_n, latest, arrivals_from, last = RETENTION_SEMESTER_LAST) {
  missing <- setdiff(c("term", "entry_type", "semester_here", "n_observable", "n_returned"), names(rates))
  if (length(missing) > 0L) stop("[retention-dashboard.R] rates lacks ", paste(missing, collapse = ", "), call. = FALSE)
  if (length(arrivals_from) != 1L || !is.finite(arrivals_from)) {
    stop("[retention-dashboard.R] arrivals_from must be one term code.", call. = FALSE)
  }
  rows <- rates %>% filter(n_observable > 0L)
  if (length(unique(as.integer(rows$term) %% 100L)) > 1L) {
    stop("[retention-dashboard.R] rates must be of one term type: a semester's starters differ between falls and springs.", call. = FALSE)
  }
  placed <- rows %>% filter(!is.na(entry_type))
  if (anyNA(placed$semester_here)) {
    stop("[retention-dashboard.R] a fall or spring student-term with an arrival has no semester.", call. = FALSE)
  }
  placed <- placed %>%
    mutate(stage = as.integer(semester_here),
           reached = semester_earliest_arrival(term, stage) >= arrivals_from)
  unplaced <- list(n_no_start = sum(rows$n_observable[is.na(rows$entry_type)]),
                   n_beyond = sum(placed$n_observable[placed$stage > last]),
                   n_before_records = sum(placed$n_observable[placed$stage <= last & !placed$reached]))
  read <- placed %>%
    filter(stage <= last, reached, n_observable >= min_n) %>%
    transmute(entry_type, stage, stage_label = retention_semester_label(stage, term), term, n_observable, n_returned,
              return_pct = 100 * n_returned / n_observable)
  current <- read %>%
    group_by(entry_type, stage) %>%
    filter(any(term == latest)) %>%
    ungroup() %>%
    arrange(entry_type, stage, term)
  trend <- if (nrow(current) == 0L) NULL else
    compute_rate_trend(current %>% transmute(entry_type, stage, term, k = n_returned, n = n_observable),
                       group_cols = c("entry_type", "stage")) %>%
      inner_join(distinct(current, entry_type, stage, stage_label), by = c("entry_type", "stage")) %>%
      arrange(entry_type, stage)
  past <- read %>%
    distinct(entry_type, stage) %>%
    anti_join(distinct(current, entry_type, stage), by = c("entry_type", "stage")) %>%
    count(entry_type, name = "n_past")
  list(series = current, trend = trend, unplaced = unplaced, n_past = past, last = last, arrivals_from = arrivals_from)
}

#' Each college's semester-since-arrival lines
#'
#' retention_stage_series() for each college's students apart: a student is
#' in the college whose primary major they held in the term read, as
#' Retention's college line counts them. A college's stage is read on its own
#' students, under the same `min_n` and records' reach, and kept only when it
#' is read in the scope's latest term.
#'
#' @param rates get_return_rates()'s `rates`, grouped by `entry_type`,
#'   `semester_here` and `primary_college_code`, over fall or spring terms.
#' @param min_n,latest,arrivals_from,last As retention_stage_series().
#' @return list(`series`, `trend`): retention_stage_series()'s, with
#'   `college` first; a student-term with no college is in neither.
retention_college_stages <- function(rates, min_n, latest, arrivals_from, last = RETENTION_SEMESTER_LAST) {
  if (!"primary_college_code" %in% names(rates)) {
    stop("[retention-dashboard.R] rates lacks primary_college_code.", call. = FALSE)
  }
  rates <- rates[!is.na(rates$primary_college_code) & nzchar(rates$primary_college_code), , drop = FALSE]
  each <- lapply(split(rates, rates$primary_college_code), function(r) {
    s <- retention_stage_series(r %>% select(-primary_college_code), min_n, latest, arrivals_from, last)
    college <- r$primary_college_code[[1]]
    list(series = tibble::add_column(s$series, college = rep(college, nrow(s$series)), .before = 1),
         trend = if (is.null(s$trend)) NULL else tibble::add_column(s$trend, college = rep(college, nrow(s$trend)),
                                                                     .before = 1))
  })
  series <- bind_rows(lapply(each, `[[`, "series"))
  trend <- bind_rows(lapply(each, `[[`, "trend"))
  # No college read: the columns a reader looks for, with no row.
  if (ncol(series) == 0L) {
    series <- tibble::tibble(college = character(), entry_type = character(), stage = integer(),
                             stage_label = character(), term = integer(), n_observable = integer(),
                             n_returned = integer(), return_pct = numeric())
  }
  if (ncol(trend) == 0L) {
    trend <- tibble::tibble(college = character(), entry_type = character(), stage = integer(), direction = character())
  }
  list(series = series, trend = trend)
}

# The season a semester's students started in, as the page's switch names it.
# In one term type the two seasons are different semesters (a fall's odd
# semesters started in a fall, its even ones in a spring), so the switch halves
# the lines drawn and each chart is one group of students at different points.
RETENTION_STAGE_STARTS <- c(fall = "A fall", spring = "A spring")

#' One kind of student's stages: their series, trend and stages left out
#'
#' @param stages `retention_stage_series()` output, or NULL.
#' @param entry "first_time" or "transfer".
#' @param started NULL for every semester, or "fall" / "spring" for the
#'   semesters whose students started in that season (a summer start counts
#'   with the fall after it). `n_past` is not split: it counts the entry's.
retention_stage_entry <- function(stages, entry, started = NULL) {
  if (is.null(stages) || NROW(stages$series) == 0L) {
    return(list(series = NULL, trend = NULL, n_past = 0L))
  }
  series <- stages$series[stages$series$entry_type == entry, , drop = FALSE]
  trend <- stages$trend[stages$trend$entry_type == entry, , drop = FALSE]
  if (!is.null(started)) {
    if (length(started) != 1L || !started %in% names(RETENTION_STAGE_STARTS)) {
      stop("[retention-dashboard.R] retention_stage_entry: started is one of ",
           paste(names(RETENTION_STAGE_STARTS), collapse = ", "), call. = FALSE)
    }
    series <- series[.retention_spring_start(series$stage, series$term) == (started == "spring"), , drop = FALSE]
    trend <- trend[trend$stage %in% series$stage, , drop = FALSE]
  }
  list(series = series, trend = trend,
       n_past = sum(stages$n_past$n_past[stages$n_past$entry_type == entry]))
}

.retention_and <- function(x) {
  if (length(x) <= 1L) return(paste(x, collapse = ""))
  paste0(paste(x[-length(x)], collapse = ", "), " and ", x[[length(x)]])
}

RETENTION_ARRIVALS <- c(first_time = ARRIVAL_STARTED_FIRST_TIME, transfer = ARRIVAL_STARTED_TRANSFER,
                        not_recorded = ARRIVAL_START_NOT_ON_RECORD)

# "1 transfer", "3,023 transfers".
.retention_noun <- function(n, one, many = paste0(one, "s")) paste(fmt_count(n), if (n == 1L) one else many)

# "3,820 first-time students, 1,142 transfers": one kind of start each way.
.retention_starts <- function(first_time, transfer, sep = ", ") {
  paste0(.retention_noun(first_time, "first-time student"), sep, .retention_noun(transfer, "transfer"))
}

#' Who the page's return rates count, in one term
#'
#' The enrolled students of the scope's level and home campus in `term`, as
#' get_return_rates() picks them; how the record says each most recently
#' arrived at that level by then, and whether `term` is their 1st semester
#' (student_term_semesters(), as the semester lines read it); and the
#' students of the same term and home campus at another level, who are not
#' counted.
#'
#' @param student_terms `cedar_student_terms`.
#' @param programs `cedar_programs`, for `student_population`.
#' @param opt The dashboard's scope: `student_level`, `campus`, `college`
#'   (with `college_name`, its names).
#' @param term The term to describe (the latest the page reads).
#' @return list(`term`, `student_level`, `campus`, `college`, `college_name`,
#'   `n_counted`, `arrivals`
#'   (a count for each of `RETENTION_ARRIVALS`, adding to `n_counted`: how
#'   each student started, in this term or an earlier one), `new_arrivals`
#'   (the first-time and transfer students whose 1st semester is `term`: who
#'   arrived in it, or for a fall in the summer before; part of `arrivals`),
#'   `other_levels` (`student_level`, `n`: the same term, campuses and
#'   colleges at another level; largest first, empty when the scope names no
#'   level)).
retention_scope_facts <- function(student_terms, programs, opt = list(), term) {
  missing <- setdiff(c("student_id", "term", "enrolled", "student_level", "student_campus"), names(student_terms))
  if (length(missing) > 0L) {
    stop("[retention-dashboard.R] student_terms lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  as_of <- as.integer(term)
  in_term <- scope_student_terms(student_terms %>% filter(term == as_of), NULL, opt$campus, opt$college) %>%
    select(student_id, term, student_level, student_campus)
  at_level <- if (is.null(opt$student_level)) rep(TRUE, nrow(in_term)) else in_term$student_level %in% opt$student_level
  counted <- in_term[at_level, ] %>% distinct(student_id, term, student_level)
  arrived <- counted %>%
    left_join(student_term_semesters(counted, programs) %>% select(student_id, entry_type, semester_here),
              by = "student_id", relationship = "one-to-one") %>%
    mutate(arrival = dplyr::coalesce(entry_type, "not_recorded"))
  arrivals <- vapply(names(RETENTION_ARRIVALS), function(a) sum(arrived$arrival == a), integer(1))
  new_arrivals <- vapply(c("first_time", "transfer"),
                         function(a) sum(arrived$arrival == a & arrived$semester_here %in% 1L), integer(1))
  list(term = as_of, student_level = opt$student_level, campus = opt$campus, college = opt$college,
       college_name = opt$college_name, n_counted = nrow(counted), arrivals = arrivals, new_arrivals = new_arrivals,
       other_levels = in_term[!at_level, ] %>%
         distinct(student_id, student_level) %>%
         count(student_level, name = "n") %>%
         arrange(desc(n), student_level))
}

#' Who the page counts, as short labelled facts for its data scope bar
#'
#' @param who retention_scope_facts() output.
#' @return A named character vector, in display order: the college chosen
#'   (absent when none is);
#'   the students counted;
#'   of them, the first-time and transfer students new that term, those who
#'   started before it, and those with no start on record (the three add to
#'   the students counted; the first two absent when no student counted has a
#'   start on record at the level); and the levels not counted (absent when no
#'   other level has a student in the term).
describe_retention_scope <- function(who) {
  level_name <- function(code) ifelse(is.na(code), "no level recorded",
                                      dplyr::coalesce(unname(CEDAR_STUDENT_LEVEL_LABELS[code]), code))
  level <- if (is.null(who$student_level)) "students at every level"
           else paste(paste(level_name(who$student_level), collapse = " and "), "students")
  campus <- if (is.null(who$campus)) "every home campus" else paste("home campus", paste(who$campus, collapse = ", "))
  a <- who$arrivals
  new <- who$new_arrivals
  term <- fmt_term(who$term)
  described <- c(paste0(fmt_count(who$n_counted), " ", level, ", ", campus),
                 .retention_starts(new[["first_time"]], new[["transfer"]]),
                 .retention_starts(a[["first_time"]] - new[["first_time"]], a[["transfer"]] - new[["transfer"]]),
                 .retention_noun(a[["not_recorded"]], "student"))
  names(described) <- c(paste0("Counted, ", term), paste0("New in ", term), paste0("Started before ", term),
                        unname(RETENTION_ARRIVALS[["not_recorded"]]))
  if (sum(a[c("first_time", "transfer")]) == 0L) described <- described[c(1L, 4L)]
  if (!is.null(who$college)) {
    if (length(who$college_name) != length(who$college)) {
      stop("[retention-dashboard.R] describe_retention_scope(): who$college_name must name each college chosen.", call. = FALSE)
    }
    described <- c(c("Their major's college" = paste(who$college_name, collapse = ", ")), described)
  }
  if (nrow(who$other_levels) > 0L) {
    described[["Not counted"]] <- paste0(
      "students at another level: ",
      paste0(level_name(who$other_levels$student_level), " ", fmt_count(who$other_levels$n), collapse = "; "))
  }
  described
}

#' Who is counted, as the rule: for the first section's "How this is counted"
#'
#' @param who retention_scope_facts() output, or NULL when the payload has none.
#' @return One sentence group: how a transfer student and a student at another
#'   level are treated, with the latest term's counts when they are known.
retention_who_note <- function(who) {
  rule <- paste0("Transfer students are counted from their first term here, like everyone else. Students at another ",
                 "level are not counted. To see them, choose that level above.")
  if (is.null(who)) return(rule)
  a <- who$arrivals
  new <- who$new_arrivals
  term <- fmt_term(who$term)
  before <- a[c("first_time", "transfer")] - new
  if (sum(a[c("first_time", "transfer")]) == 0L) {
    return(paste0(rule, " We cannot tell which of the ", fmt_count(who$n_counted), " students in ", term,
                  " were new, because the registrar's records never call any of them first-time or a new transfer at this level."))
  }
  paste0(rule, " In ", term, " we counted ", fmt_count(who$n_counted), " students. ", fmt_count(sum(new)),
         if (sum(new) == 1L) " was" else " were", " new that term (",
         .retention_starts(new[["first_time"]], new[["transfer"]], " and "),
         if (who$term %% 100L == 80L) ", including any who started the summer before" else "", "), and ",
         fmt_count(sum(before)), " had started earlier (", .retention_starts(before[["first_time"]], before[["transfer"]], " and "),
         "). For the other ", fmt_count(a[["not_recorded"]]), ", our records do not show when they started. Most of these were ",
         "readmitted, moved from another campus or level, or were here before our records begin. If a student started ",
         "more than once, we use the latest start.")
}

#' The terms whose students are not read yet, in words
#'
#' @param unsettled The payload's `meta$unsettled`: `term`, `n_unobservable`.
#' @return One sentence naming each term, its students and the next regular
#'   term they wait on, or NULL when every term's next term has settled.
retention_unsettled_words <- function(unsettled) {
  if (is.null(unsettled) || nrow(unsettled) == 0L) return(NULL)
  waiting <- add_next_term_col(unsettled, "term")
  each <- paste0(vapply(waiting$n_unobservable, fmt_count, character(1)), " in ",
                 vapply(waiting$term, fmt_term, character(1)), ", whose next term, ",
                 vapply(waiting$next_term, fmt_term, character(1)), ", is not complete")
  paste0("Not shown yet: ", .retention_and(each), ".")
}

#' The courses where a DFW goes with not coming back, and the 25 listed
#'
#' @param series The dashboard's `series` (its terms set which are read).
#' @param opt The dashboard's scope.
#' @return retention_dashboard_courses()'s list with `n_tested` (courses with a
#'   p-value), `n_by_chance` (how many of them chance alone would list) and
#'   `listed`: a gap beyond
#'   chance (unadjusted across courses), ranked by the students it stands
#'   for, the DFW students who did not come back beyond the passers' rate
#'   (Roadblocks' impact with no baseline): a large course with a moderate
#'   gap ahead of a small one with a wide gap.
retention_dashboard_course_list <- function(student_terms, attempts, degrees, series, opt = list()) {
  courses <- retention_dashboard_courses(student_terms, attempts, degrees, series, opt)
  # Nothing to list when no term is graded (NULL) or the scope's students hold
  # no graded attempt in the terms (get_stopout()'s table with no columns).
  # How many courses were tested, and how many of those chance alone would
  # list: half of the 5% level, since only a gap in one direction is listed.
  courses$n_tested <- if (NROW(courses$by_course) == 0L) 0L else sum(!is.na(courses$by_course$pop_p_value))
  courses$n_by_chance <- courses$n_tested * RETENTION_COURSE_ALPHA / 2
  courses$listed <- if (NROW(courses$by_course) == 0L) NULL else courses$by_course %>%
    filter(!is.na(pop_p_value), pop_p_value < RETENTION_COURSE_ALPHA, pop_stopout_gap > 0) %>%
    mutate(excess_not_back = pop_n_dfw * pop_stopout_gap) %>%
    arrange(desc(excess_not_back)) %>%
    utils::head(25L)
  courses
}

#' The page's entering classes: its scope handed to get_entering_class_retention()
#'
#' Its own function so the page can change who an entering class holds
#' without rebuilding the rest (`opt$milestones = FALSE` leaves it out of
#' build_retention_dashboard()).
#'
#' @param opt The dashboard's scope (`term_type`, `student_level`, `campus`, `college`,
#'   `data_edges`, `min_n`), with `entry` and `entry_time_status`.
#' @return get_entering_class_retention()'s rows, four semesters on.
retention_dashboard_milestones <- function(student_terms, degrees, opt = list(), programs = NULL) {
  get_entering_class_retention(student_terms, degrees, list(
    term_type = opt$term_type, student_level = opt$student_level, campus = opt$campus, college = opt$college,
    data_edges = opt$data_edges, min_n = as.integer(opt$min_n %||% 30L), n_terms = 4L,
    entry = opt$entry %||% "all", time_status = opt$entry_time_status), programs)
}

#' The courses where a DFW grade goes with not coming back the most
#'
#' get_stopout() over the student-terms of the latest `course_terms` anchor
#' terms whose grades are posted and whose return is observable.
#' @noRd
retention_dashboard_courses <- function(student_terms, attempts, degrees, series, opt) {
  graded_edge <- opt$data_edges[["last_graded"]]
  terms <- utils::tail(sort(series$term[series$term <= graded_edge]), as.integer(opt$course_terms %||% 3L))
  if (length(terms) == 0L) return(list(terms = integer(0), by_course = NULL, observation_info = NULL))
  members <- scope_student_terms(student_terms, opt$student_level, opt$campus, opt$college) %>% filter(term %in% terms)
  population <- members %>% distinct(student_id) %>% mutate(population_label = "Population")
  # The population's own outcome rows in those terms (its membership window).
  window <- attempts %>% semi_join(members %>% select(student_id, term), by = c("student_id", "term"))
  r <- get_stopout(NULL, population, degrees = degrees, opt = list(
    term = terms, min_n = as.integer(opt$course_min_n %||% 100L),
    min_dfw_n = as.integer(opt$course_min_dfw_n %||% 20L),
    graded_through = graded_edge, observation_end_term = cedar_longitudinal_edge(opt$data_edges)
  ), attempts = window, student_terms = student_terms)
  list(terms = terms, by_course = r$by_course, observation_info = r$observation_info)
}

RETENTION_DIRECTION_WORDS <- c(rising = "rising (better)", falling = "falling (worse)", steady = "steady",
                               too_few_terms = "too few terms for a trend")

#' A return trend in one sentence
#'
#' Its first and last rate, the fitted line's slope a year, and what chance
#' and the terms' own scatter give.
#' @param t One row of compute_rate_trend() output.
retention_trend_sentence <- function(t) {
  pct <- function(x) ifelse(is.na(x), "\u2014", sprintf("%.1f%%", x))
  if (t$direction == "too_few_terms") {
    return(paste0("We need at least 3 terms to judge a trend, and there ", if (t$n_terms == 1L) "is 1." else paste0("are ", t$n_terms, ".")))
  }
  paste0(pct(t$first_pct), " for ", fmt_term(t$first_term), ", ", pct(t$last_pct), " for ",
         fmt_term(t$last_term), "; ", retention_trend_arithmetic(t))
}

#' How a return trend's verdict was reached: the slope beside what chance gives
#' @param t One row of compute_rate_trend() output.
retention_trend_arithmetic <- function(t) {
  if (t$direction == "too_few_terms") {
    return(paste0("we need at least 3 terms to judge a trend, and there ", if (t$n_terms == 1L) "is 1." else paste0("are ", t$n_terms, ".")))
  }
  # One decimal, or two where one would print a slope and its bar the same.
  digits <- if (isTRUE(round(abs(t$slope), 1) == round(2 * t$slope_se, 1))) 2L else 1L
  slope <- round(t$slope, digits)
  paste0("over ", t$n_terms, " terms the line changes by ", formatC(if (slope == 0) 0 else slope, format = "f", digits = digits, flag = "+"),
         " points a year. Chance and ordinary ups and downs could account for a change of about ",
         formatC(2 * t$slope_se, format = "f", digits = digits), ", so we call it ", RETENTION_DIRECTION_WORDS[[t$direction]], ".")
}

#' How a step after an entering term is named: the semester it is, and its season
#'
#' The entering term is the 1st semester, so one regular term later is the
#' 2nd and a year later the 3rd, the one retention is usually quoted at.
#'
#' @param step Regular terms after the entering term.
#' @param target_term The term that step lands on.
#' @return "2nd semester (spring)", "3rd semester (fall)", and so on.
retention_milestone_label <- function(step, target_term) {
  paste0(.retention_ordinal(as.integer(step) + 1L), " semester (", get_term_type(target_term), ")")
}

#' The retention dashboard as text
#'
#' @param payload `build_retention_dashboard()` output.
#' @return A character vector, one line each.
format_retention_dashboard <- function(payload) {
  if (!inherits(payload, "retention_dashboard")) stop("[retention-dashboard.R] not a retention_dashboard payload")
  m <- payload$meta
  n <- fmt_count
  pct <- function(x) ifelse(is.na(x), "—", paste0(formatC(x, format = "f", digits = 1), "%"))
  t <- payload$trend
  lines <- c(
    paste0("Came back the next fall or spring, ", m$term_type, " terms",
           if (!is.null(m$student_level)) paste0(", level ", paste(m$student_level, collapse = "/")) else "",
           if (!is.null(m$campus)) paste0(", home campus ", paste(m$campus, collapse = "/")) else "",
           "; settled through ", fmt_term(m$edge), ", grades through ", fmt_term(m$graded_edge), "."),
    paste0("Left out: ", n(m$n_graduated), " awarded a degree that term or before the next fall or spring (",
           n(m$n_finished_between), " in between, ", n(m$n_applied_between), " applied for one not yet posted).",
           if (!is.null(retention_unsettled_words(m$unsettled))) paste0(" ", retention_unsettled_words(m$unsettled)) else ""),
    if (nrow(payload$series) > 0L) paste0("Overall: ", retention_trend_sentence(t))
    else "Overall: no student in these filters has a next term that is complete yet."
  )
  if (nrow(payload$series) == 0L) return(lines)
  if (!is.null(payload$who)) {
    described <- describe_retention_scope(payload$who)
    lines <- c(lines, paste0("  ", names(described), ": ", described))
  }
  for (i in seq_len(nrow(payload$series))) {
    s <- payload$series[i, ]
    lines <- c(lines, paste0("  ", fmt_term(s$term), ": ", n(s$n_returned), " of ", n(s$n_observable),
                             " returned, ", pct(s$return_pct), "."))
  }
  last <- payload$signs_latest
  for (i in seq_len(nrow(last))) {
    g <- last[i, ]
    lines <- c(lines, paste0(RETENTION_SIGNS[[g$sign]], ", ", fmt_term(g$term), ": ", n(g$n_with),
                             " students, ", pct(g$return_with_pct), " returned against ", pct(g$return_without_pct),
                             " without; ", pct(g$share_of_nonreturners_pct), " of those who did not return."))
  }
  counts <- payload$sign_counts
  # MAX-TERM-OK: the latest term whose signs are counted, not an edge of its own
  counts <- counts[counts$term == suppressWarnings(max(counts$term)), , drop = FALSE]
  for (i in seq_len(nrow(counts))) {
    g <- counts[i, ]
    lines <- c(lines, paste0(g$label, ", ", fmt_term(g$term), ": ", n(g$n_returned), " of ", n(g$n_observable),
                             " returned, ", pct(g$return_pct), "; ", n(g$n_left), " did not, ",
                             pct(g$left_share_pct), " of those who did not return."))
  }
  if (NROW(payload$sign_counts) > 0L) {
    for (from in names(RETENTION_SIGN_REACH)) {
      reach <- retention_sign_reach_table(payload, from)[1L, , drop = FALSE]
      lines <- c(lines, paste0(RETENTION_SIGN_REACH[[from]], ", ", fmt_term(reach$term), ": ",
                               n(reach$left_k), " of the ", n(reach$left_n), " who did not return, ", pct(reach$left_pct), "; ",
                               n(reach$back_k), " of the ", n(reach$back_n), " who returned, ", pct(reach$back_pct), "."))
    }
  }
  staged <- payload$sign_stages
  if (NROW(staged) > 0L) {
    staged <- staged[staged$term == .retention_signs_latest_term(staged), , drop = FALSE]
    for (key in unique(paste(staged$entry_type, staged$stage))) {
      g <- staged[paste(staged$entry_type, staged$stage) == key, , drop = FALSE]
      lines <- c(lines, paste0(RETENTION_STAGE_ENTRIES[[g$entry_type[[1]]]], ", ", g$stage_label[[1]], ", ",
                               fmt_term(g$term[[1]]), ", returned by signs: ",
                               paste0(tolower(g$label), " ", pct(g$return_pct), " (", n(g$n_returned), " of ",
                                      n(g$n_observable), ")", collapse = "; "), "."))
    }
  }
  st <- payload$stages
  for (i in seq_len(NROW(st$trend))) {
    g <- st$trend[i, ]
    lines <- c(lines, paste0(RETENTION_STAGE_ENTRIES[[g$entry_type]], ", ", g$stage_label, ": ", pct(g$last_pct), " in ",
                             fmt_term(g$last_term), "; ", g$direction, "."))
  }
  if (!is.null(st)) {
    lines <- c(lines, paste0("In no semester's line: ", n(st$unplaced$n_no_start), " with no start on record, ",
                             n(st$unplaced$n_beyond), " after their ", .retention_ordinal(st$last), " semester, ",
                             n(st$unplaced$n_before_records), " in a semester reaching back before the arrival records (",
                             fmt_term(st$arrivals_from), ")."))
    for (i in seq_len(nrow(st$n_past))) {
      lines <- c(lines, paste0(RETENTION_STAGE_ENTRIES[[st$n_past$entry_type[i]]], ", semesters not read in the latest term, left out: ",
                               st$n_past$n_past[i], "."))
    }
  }
  if (m$n_groups_past > 0L) lines <- c(lines, paste0("Groups not read in the latest term, left out: ", m$n_groups_past, "."))
  for (i in seq_len(nrow(payload$groups))) {
    g <- payload$groups[i, ]
    lines <- c(lines, paste0(tools::toTitleCase(g$dimension), " ", g$group, ": ", pct(g$last_pct), " in ",
                             fmt_term(g$last_term), "; ", g$direction, "."))
  }
  ms <- payload$milestones
  for (class_term in unique(ms$term)) {
    rows <- ms[ms$term == class_term, ]
    lines <- c(lines, paste0("Entered ", fmt_term(class_term), " (", n(rows$n_entering[[1]]), "): ",
                             paste0(pct(rows$here_pct), " ", retention_milestone_label(rows$step, rows$target_term),
                                    collapse = "; "), "."))
  }
  for (i in seq_len(NROW(payload$courses$listed))) {
    c <- payload$courses$listed[i, ]
    lines <- c(lines, paste0("Course ", c$subject_course, " (", c$campus, "): ", n(c$pop_n_dfw), " with a DFW, ",
                             pct(100 * (1 - c$pop_dfw_stopout_rate)), " back against ",
                             pct(100 * (1 - c$pop_pass_stopout_rate)), " after passing; ",
                             formatC(c$excess_not_back, format = "f", digits = 1), " beyond the passers' rate."))
  }
  lines
}

# ── Plot preparation: every student together (At a Glance) ───────────────────

#' Every student's return rate, term by term, for plot_rate_lines()
#'
#' The page's own series (`payload$series`), one line: the students whose
#' return can be read each term and how many came back, whatever their
#' semester here. With a college chosen, that line is the college's students,
#' named for it, and UNM's own (`payload$university`) is dotted beside it.
#'
#' @param payload `build_retention_dashboard()` output.
#' @return plot_rate_lines()'s rows: `line`, `term`, `term_label`, `pct`, `k`
#'   (came back), `n` (the students read), `everyone` (TRUE on UNM's dotted
#'   line, the one the college's is set against) and `hover`. The page's line
#'   is RETENTION_EVERYONE_LINE, or the colleges' names; UNM's is
#'   RETENTION_UNIVERSITY_LINE. A term under `meta$min_n` students has no row.
prepare_return_plot_data <- function(payload) {
  s <- payload$series
  missing <- setdiff(c("term", "n_observable", "n_returned", "return_pct"), names(s))
  if (length(missing)) {
    stop("[retention-dashboard.R] prepare_return_plot_data(): payload$series lacks ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  s <- s[!is.na(s$return_pct), , drop = FALSE]
  if (nrow(s) == 0L) stop("[retention-dashboard.R] prepare_return_plot_data(): no term has a return rate.", call. = FALSE)
  own <- retention_return_line_name(payload)
  u <- payload$university
  # Two lines drawn: each hover names its line.
  lines <- function(rows, name, everyone) {
    rows %>%
      transmute(line = name, term, pct = return_pct, k = n_returned, n = n_observable, everyone = everyone,
                hover = paste0(if (!is.null(u)) paste0(name, ", "), vapply(term, fmt_term, character(1)), "<br>",
                               sprintf("%.1f%%", pct), " came back: ", fmt_count(k), " of ", fmt_count(n), "<br>",
                               fmt_count(n - k), " did not come back"))
  }
  drawn <- lines(s, own, FALSE)
  if (!is.null(u)) {
    # UNM's terms are drawn where the college's are, so the two share an axis.
    u <- u[!is.na(u$return_pct) & u$term %in% s$term, , drop = FALSE]
    drawn <- bind_rows(drawn, lines(u, RETENTION_UNIVERSITY_LINE, TRUE))
  }
  drawn %>%
    arrange(term) %>%
    mutate(line = factor(line, levels = unique(c(own, if (!is.null(u)) RETENTION_UNIVERSITY_LINE))),
           term_label = term_axis_factor(term), .after = term) %>%
    arrange(line, term)
}

#' The page's own line's name: every student, or the colleges chosen
#'
#' @param payload `build_retention_dashboard()` output.
retention_return_line_name <- function(payload) {
  if (is.null(payload$meta$college)) return(RETENTION_EVERYONE_LINE)
  if (length(payload$meta$college_name) != length(payload$meta$college)) {
    stop("[retention-dashboard.R] meta$college_name must name each college chosen.", call. = FALSE)
  }
  paste(payload$meta$college_name, collapse = " and ")
}

#' The one figure beside it: the latest term's return rate
#'
#' With a college chosen, its gap from UNM's rate instead, in points, in the
#' latest term both have, the two rates its parts.
#'
#' @param payload `build_retention_dashboard()` output.
#' @return rate_lines_takeaway()'s list (features/dfw-dashboard-view.R): the
#'   latest term's rate with the count behind it, or the gap.
retention_return_takeaway <- function(payload) {
  d <- prepare_return_plot_data(payload)
  if (is.null(payload$university)) {
    return(rate_lines_takeaway(d, "figure", reading = "Came back the next term", of = "students"))
  }
  rate_lines_takeaway(d, "gap", reading = "came back", lines = c(retention_return_line_name(payload),
                                                                 RETENTION_UNIVERSITY_LINE))
}

#' The terms behind Coming Back, newest first
#'
#' @param payload `build_retention_dashboard()` output.
#' @return One row a term with a rate: `term`, `n` (the students read), `k`
#'   (came back), `pct` and `n_left` (did not come back: the students How
#'   Much of the Loss Showed a Sign is a share of); with a college chosen,
#'   also `unm_pct` (UNM's rate that term) and `gap` (`pct` less it, points).
retention_return_table <- function(payload) {
  d <- prepare_return_plot_data(payload)
  rows <- d[!d$everyone, , drop = FALSE] %>% transmute(term, n, k, pct, n_left = n - k)
  if (!is.null(payload$university)) {
    unm <- d[d$everyone, , drop = FALSE]
    # How far chance alone could move the gap (rate_gap_chance()). UNM's
    # students include the college's, so the two are not quite apart and the
    # range is a little wider than the overlap warrants.
    at <- match(rows$term, unm$term)
    read <- rate_gap_chance(rows$k, rows$n, unm$k[at], unm$n[at])
    rows <- rows %>%
      mutate(unm_pct = unm$pct[at], gap = pct - unm_pct,
             chance = ifelse(is.na(gap), NA_real_, read$chance), beyond = ifelse(is.na(gap), NA, read$beyond))
  }
  rows %>% arrange(desc(term))
}

# ── Plot preparation: the warning signs ──────────────────────────────────────

#' The return rate by how many warning signs a student had, for plot_rate_lines()
#'
#' @param payload `build_retention_dashboard()` output.
#' @param entry,stage NULL for every student in the scope, or one kind of
#'   student ("first_time", "transfer") in one semester since they arrived
#'   (retention_sign_stage_rows()).
#' @return plot_rate_lines()'s rows, a line a count of RETENTION_SIGN_COUNTS:
#'   `line`, `direction`, `term`, `term_label`, `pct`, `k`, `n`, `everyone`
#'   (FALSE) and `hover` (with the students of the count who did not come
#'   back, and their share of everyone who did not).
prepare_sign_count_plot_data <- function(payload, entry = NULL, stage = NULL) {
  staged <- !is.null(entry) || !is.null(stage)
  s <- if (staged) retention_sign_stage_rows(payload, entry, stage) else payload$sign_counts
  if (NROW(s) == 0L) stop("[retention-dashboard.R] prepare_sign_count_plot_data(): no term has its signs counted.", call. = FALSE)
  trend <- payload$sign_count_trend
  who <- if (staged) paste0(", ", RETENTION_STAGE_WORDS[[entry]], " in their ", s$stage_label) else ""
  left <- paste0(fmt_count(s$n_left), " did not come back: ",
                 ifelse(is.na(s$left_share_pct), "—", sprintf("%.1f%%", s$left_share_pct)), " of those who did not")
  rows <- tibble::tibble(
    line = factor(s$label, levels = RETENTION_SIGN_COUNTS),
    direction = if (staged) NA_character_ else trend$direction[match(s$n_signs, trend$n_signs)],
    term = s$term, term_label = term_axis_factor(s$term), pct = s$return_pct, k = s$n_returned, n = s$n_observable,
    everyone = FALSE,
    hover = paste0(s$label, who, ", ", vapply(s$term, fmt_term, character(1)), "<br>",
                   ifelse(is.na(s$return_pct), "too few students for a rate", sprintf("%.1f%% came back", s$return_pct)),
                   ": ", fmt_count(s$n_returned), " of ", fmt_count(s$n_observable), "<br>", left))
  rows[order(rows$line, rows$term), , drop = FALSE]
}

#' One warning sign term by term, for plot_rate_lines()
#'
#' Three lines (RETENTION_SIGN_LINES): the students with the sign and the
#' students without it, each the share who came back, and the share of the
#' students who did not come back who had it.
#'
#' @param payload `build_retention_dashboard()` output.
#' @param sign A name of `RETENTION_SIGNS`.
#' @return plot_rate_lines()'s rows: `line`, `direction`, `term`,
#'   `term_label`, `pct`, `k`, `n`, `everyone` (FALSE) and `hover`.
prepare_sign_plot_data <- function(payload, sign) {
  if (length(sign) != 1L || !sign %in% names(RETENTION_SIGNS)) {
    stop("[retention-dashboard.R] prepare_sign_plot_data(): sign must be one of ",
         paste(names(RETENTION_SIGNS), collapse = ", "), call. = FALSE)
  }
  s <- payload$signs[payload$signs$sign == sign, , drop = FALSE]
  one <- function(which, pct, k, n, of) {
    tibble::tibble(key = which, term = s$term, pct = pct, k = k, n = n,
                   hover = paste0(RETENTION_SIGNS[[sign]], ": ", tolower(RETENTION_SIGN_LINES[[which]]), ", ",
                                  vapply(s$term, fmt_term, character(1)), "<br>",
                                  ifelse(is.na(pct), "too few students for a rate", sprintf("%.1f%%", pct)), ": ",
                                  fmt_count(k), " of ", fmt_count(n), " ", of))
  }
  rows <- bind_rows(
    one("with", s$return_with_pct, s$returned_with, s$n_with, "came back"),
    one("without", s$return_without_pct, s$returned_without, s$n_without, "came back"),
    one("share", s$share_of_nonreturners_pct, s$n_with - s$returned_with, s$nonreturners, "who did not come back"))
  drawn <- rows %>% filter(!is.na(pct), n > 0L)
  trend <- compute_rate_trend(drawn %>% select(key, term, k, n), group_cols = "key")
  rows %>%
    transmute(line = factor(unname(RETENTION_SIGN_LINES[key]), levels = unname(RETENTION_SIGN_LINES)),
              direction = trend$direction[match(key, trend$key)],
              term, term_label = term_axis_factor(term), pct, k, n, everyone = FALSE, hover) %>%
    arrange(line, term)
}

#' What a warning sign is, in one line under the section's question
#'
#' The five signs as RETENTION_SIGN_WORDS words them, each with its cutoff:
#' the same words the method note and Who Isn't Coming Back use.
#'
#' @return One sentence.
retention_sign_definition <- function() {
  words <- unname(RETENTION_SIGN_WORDS[names(RETENTION_SIGNS)])
  paste0("A warning sign is any one of these five, known by the end of the term: ",
         paste(words[-length(words)], collapse = "; "), "; or ", words[[length(words)]], ".")
}

.retention_sign_reach_from <- function(from) {
  if (length(from) != 1L || !from %in% names(RETENTION_SIGN_REACH)) {
    stop("[retention-dashboard.R] Warning Signs Among Those Who Left counts students from ",
         paste(names(RETENTION_SIGN_REACH), collapse = " or "), " sign up.", call. = FALSE)
  }
  RETENTION_SIGN_REACH_FROM[[from]]
}

#' The share with a sign, among those who left and those who came back, for plot_rate_lines()
#'
#' The signs counted (retention_sign_counts()), read from both sides: of the
#' students who did not come back, the share who had `from` signs or more by
#' the end of the term, and the same share among the students who came back,
#' which says how common the signs are among students who stay. No student is
#' counted again here; each line adds up the counts' own rows.
#'
#' @param payload `build_retention_dashboard()` output.
#' @param from "one" (at least one sign) or "two" (two or more): a name of
#'   RETENTION_SIGN_REACH.
#' @return plot_rate_lines()'s rows, a line each of RETENTION_SIGN_REACH_LINES:
#'   `line`, `term`, `term_label`, `pct`, `k` (the students on that side with
#'   that many signs), `n` (every student on that side), `everyone` (FALSE)
#'   and `hover`. A term's share needs `meta$min_n` students on its side.
prepare_sign_reach_plot_data <- function(payload, from = "one") {
  at_least <- .retention_sign_reach_from(from)
  s <- payload$sign_counts
  if (NROW(s) == 0L) stop("[retention-dashboard.R] prepare_sign_reach_plot_data(): no term has its signs counted.", call. = FALSE)
  min_n <- payload$meta$min_n
  if (is.null(min_n) || is.na(min_n)) stop("[retention-dashboard.R] prepare_sign_reach_plot_data(): payload$meta lacks min_n.", call. = FALSE)
  terms <- s %>%
    group_by(term) %>%
    summarize(left_n = sum(n_left), left_k = sum(n_left[n_signs >= at_least]),
              back_n = sum(n_returned), back_k = sum(n_returned[n_signs >= at_least]), .groups = "drop")
  rows <- bind_rows(lapply(names(RETENTION_SIGN_REACH_LINES), function(s) {
    k <- terms[[paste0(s, "_k")]]
    n <- terms[[paste0(s, "_n")]]
    tibble::tibble(side = s, term = terms$term, k = k, n = n)
  })) %>%
    mutate(pct = if_else(n >= min_n, 100 * k / n, NA_real_))
  had <- tolower(RETENTION_SIGN_REACH[[from]])
  rows %>%
    transmute(line = factor(unname(RETENTION_SIGN_REACH_LINES[side]), levels = unname(RETENTION_SIGN_REACH_LINES)),
              term, term_label = term_axis_factor(term), pct, k, n, everyone = FALSE,
              hover = paste0(unname(RETENTION_SIGN_REACH_LINES[side]), ", ", vapply(term, fmt_term, character(1)), "<br>",
                             ifelse(is.na(pct), "too few students for a share", sprintf("%.1f%%", pct)), ": ",
                             fmt_count(k), " of ", fmt_count(n), " had ", had)) %>%
    arrange(line, term)
}

#' The one figure beside it: how much more often those who left had a sign
#'
#' The gap between the two lines in the latest term both have a share, in
#' points, with the two shares under it.
#'
#' @param payload `build_retention_dashboard()` output.
#' @param from As prepare_sign_reach_plot_data().
#' @return rate_lines_takeaway()'s list (features/dfw-dashboard-view.R), or
#'   NULL when no term has both shares.
retention_sign_reach_takeaway <- function(payload, from = "one") {
  lines <- unname(RETENTION_SIGN_REACH_LINES)
  card <- rate_lines_takeaway(prepare_sign_reach_plot_data(payload, from), "gap",
                              reading = paste("had", tolower(RETENTION_SIGN_REACH[[from]])), lines = lines)
  if (is.null(card)) return(NULL)
  # Who had the signs, named: those who left, against those who came back.
  often <- sub("^.* ((more|less|as) often)$", "\\1", card$reading)
  card$reading <- paste0("Those who left had ", tolower(RETENTION_SIGN_REACH[[from]]), " ", often,
                         if (often == "as often") " as" else " than", " those who came back")
  card
}

#' The terms behind Warning Signs Among Those Who Left, newest first
#'
#' @param payload `build_retention_dashboard()` output.
#' @param from As prepare_sign_reach_plot_data().
#' @return One row a term: `term`, and for each side of
#'   RETENTION_SIGN_REACH_LINES `<side>_n` (its students), `<side>_k` (those
#'   with the signs) and `<side>_pct` (NA under `meta$min_n` students), then
#'   `gap` (the first share less the second, in points; NA without both).
retention_sign_reach_table <- function(payload, from = "one") {
  rows <- prepare_sign_reach_plot_data(payload, from)
  out <- rows %>% distinct(term) %>% arrange(desc(term))
  for (side in names(RETENTION_SIGN_REACH_LINES)) {
    one <- rows[as.character(rows$line) == RETENTION_SIGN_REACH_LINES[[side]], c("term", "n", "k", "pct"), drop = FALSE]
    names(one)[-1] <- paste0(side, c("_n", "_k", "_pct"))
    out <- left_join(out, one, by = "term", relationship = "one-to-one")
  }
  read <- rate_gap_chance(out$left_k, out$left_n, out$back_k, out$back_n)
  out %>% mutate(gap = left_pct - back_pct,
                 chance = ifelse(is.na(gap), NA_real_, read$chance), beyond = ifelse(is.na(gap), NA, read$beyond))
}

#' The one figure beside the signs counted
#'
#' How much less often the students with the most signs came back than the
#' students with none: the gap between the last line and the first, in the
#' latest term both have a rate.
#'
#' @param payload `build_retention_dashboard()` output.
#' @param entry,stage As prepare_sign_count_plot_data().
#' @return rate_lines_takeaway()'s list (features/dfw-dashboard-view.R), or
#'   NULL when no term has both rates.
retention_sign_count_takeaway <- function(payload, entry = NULL, stage = NULL) {
  rate_lines_takeaway(prepare_sign_count_plot_data(payload, entry, stage), "gap", reading = "came back",
                      lines = RETENTION_SIGN_COUNTS[c(length(RETENTION_SIGN_COUNTS), 1L)])
}

#' The one figure beside one sign's chart
#'
#' How much less often the students with the sign came back than the
#' students without it, in the latest term both have a rate.
#'
#' @param payload `build_retention_dashboard()` output.
#' @param sign A name of `RETENTION_SIGNS`.
#' @return rate_lines_takeaway()'s list, or NULL when no term has both rates.
retention_sign_takeaway <- function(payload, sign) {
  rate_lines_takeaway(prepare_sign_plot_data(payload, sign), "gap", reading = "came back",
                      lines = unname(RETENTION_SIGN_LINES[c("with", "without")]))
}

#' The scale every warning sign's chart shares
#'
#' The Sign control redraws one chart, so its axis is set from every sign's
#' lines (shared_axis_range()): the switch moves the lines, never the scale.
#'
#' @return c(low, high), in percent.
retention_sign_axis_range <- function(payload) {
  s <- payload$signs
  shared_axis_range(c(s$return_with_pct, s$return_without_pct, s$share_of_nonreturners_pct), low = 0, high = 100)
}

# ── Plotting ─────────────────────────────────────────────────────────────────

#' Each anchor term's return rate as a line, labelled with its rate
#'
#' @param payload `build_retention_dashboard()` output.
plot_return_series <- function(payload) {
  s <- payload$series
  t <- payload$trend[1, , drop = FALSE]
  labels <- vapply(s$term, fmt_term, character(1))
  p <- plotly::plot_ly(
    x = labels, y = s$return_pct, type = "scatter", mode = "lines+markers+text",
    text = sprintf("%.1f%%", s$return_pct), textposition = "top center",
    line = list(color = CEDAR_PALETTE[[2]], width = 3), marker = list(color = CEDAR_PALETTE[[2]], size = 8),
    hovertext = paste0(labels, "<br>", format(s$n_returned, big.mark = ",", trim = TRUE), " of ",
                       format(s$n_observable, big.mark = ",", trim = TRUE), " came back"),
    hoverinfo = "text", showlegend = FALSE, name = "Came back")
  # The fitted trend, drawn from compute_rate_trend()'s own line, labelled at
  # its end with its slope and verdict (the colour says which way, when it is
  # a trend at all).
  trend_label <- NULL
  if (!is.na(t$slope)) {
    p <- plotly::add_trace(p, x = vapply(c(t$first_term, t$last_term), fmt_term, character(1)),
                           y = c(t$fit_first_pct, t$fit_last_pct), type = "scatter", mode = "lines",
                           line = list(color = CEDAR_SEMANTIC_COLORS[["reference"]], width = 2, dash = "dash"),
                           text = NULL, hoverinfo = "skip", showlegend = FALSE, name = "Trend",
                           inherit = FALSE)
    tone <- switch(t$direction, falling = "negative", rising = "positive", "reference")
    trend_label <- list(list(
      x = fmt_term(t$last_term), y = t$fit_last_pct, xref = "x", yref = "y",
      text = paste0("<b>", sprintf("%+.1f", t$slope), " points a year</b><br>",
                    RETENTION_DIRECTION_WORDS[[t$direction]]),
      showarrow = FALSE, xanchor = "left", xshift = 12, align = "left",
      font = list(color = CEDAR_SEMANTIC_COLORS[[tone]], size = 13)))
  }
  plotly::layout(p,
    xaxis = list(title = "", type = "category", categoryorder = "array", categoryarray = labels),
    yaxis = list(title = "Came back the next fall or spring", ticksuffix = "%",
                 range = c(max(0, min(s$return_pct, na.rm = TRUE) - 8), 100)),
    annotations = trend_label,
    margin = list(r = if (is.null(trend_label)) 20 else 150))
}


#' Each semester's return rate as a line, with every student together faint behind
#'
#' One colour per semester, in its order (colour follows the semester, never
#' its rank), a legend naming each line, and each term's counts
#' on hover; no number on any point. The faint line is the page's overall series.
#'
#' @param payload `build_retention_dashboard()` output with `stages`.
#' @param entry "first_time" or "transfer": whose semesters are drawn.
#' @param started NULL for every semester, or "fall" / "spring" for those
#'   whose students started in that season (retention_stage_entry()).
plot_return_stages <- function(payload, entry, started = NULL) {
  sel <- retention_stage_entry(payload$stages, entry, started)
  st <- sel$series
  if (NROW(st) == 0L) {
    stop("[retention-dashboard.R] plot_return_stages: no semester is read for ", paste(c(entry, started), collapse = ", "),
         call. = FALSE)
  }
  overall <- payload$series %>% filter(!is.na(return_pct))
  terms <- sort(unique(c(overall$term, st$term)))
  labels <- vapply(terms, fmt_term, character(1))
  colours <- stats::setNames(CEDAR_PALETTE[seq_len(payload$stages$last)], seq_len(payload$stages$last))
  hover <- function(name, rows) paste0(name, "<br>", vapply(rows$term, fmt_term, character(1)), ": ",
                                       sprintf("%.1f%%", rows$return_pct), "<br>",
                                       format(rows$n_returned, big.mark = ",", trim = TRUE), " of ",
                                       format(rows$n_observable, big.mark = ",", trim = TRUE), " came back")
  p <- plotly::plot_ly(
    x = vapply(overall$term, fmt_term, character(1)), y = overall$return_pct, type = "scatter", mode = "lines",
    line = list(color = CEDAR_SEMANTIC_COLORS[["reference"]], width = 2, dash = "dot"),
    hovertext = hover(RETENTION_EVERYONE_LINE, overall), hoverinfo = "text",
    name = RETENTION_EVERYONE_LINE)
  for (k in unique(st$stage)) {
    rows <- st[st$stage == k, ]
    # A term between its first and last that is not read breaks the line.
    span <- range(rows$term)
    gaps <- setdiff(terms[terms > span[[1]] & terms < span[[2]]], rows$term)
    if (length(gaps) > 0L) {
      rows <- dplyr::bind_rows(rows, tibble::tibble(term = gaps, return_pct = NA_real_, n_returned = NA_integer_,
                                                    n_observable = NA_integer_)) %>% arrange(term)
    }
    p <- plotly::add_trace(p, x = vapply(rows$term, fmt_term, character(1)), y = rows$return_pct,
                           type = "scatter", mode = "lines+markers",
                           name = rows$stage_label[[1]],
                           line = list(color = colours[[as.character(k)]], width = 2),
                           marker = list(color = colours[[as.character(k)]], size = 8),
                           hovertext = hover(rows$stage_label[[1]], rows), hoverinfo = "text", connectgaps = FALSE,
                           inherit = FALSE)
  }
  low <- min(c(st$return_pct, overall$return_pct), na.rm = TRUE)
  plotly::layout(p,
    xaxis = list(title = "", type = "category", categoryorder = "array", categoryarray = labels),
    yaxis = list(title = "Came back the next fall or spring", ticksuffix = "%", range = c(max(0, low - 4), 100)),
    legend = list(orientation = "h", x = 0, y = -0.15, traceorder = "normal"),
    margin = list(r = 20))
}


#' Each entering class's share still enrolled, one line per step
#'
#' The x axis is the entering class; each line is a distance from entry, so a
#' line that falls says later classes are being kept less well at that
#' distance, and the space between two lines is the loss between those steps.
#' A line stops where its target term has not settled.
#'
#' @param payload `build_retention_dashboard()` output with `milestones`.
plot_entering_class_milestones <- function(payload) {
  m <- payload$milestones %>% filter(!is.na(here_pct))
  classes <- sort(unique(payload$milestones$term))
  labels <- vapply(classes, fmt_term, character(1))
  steps <- sort(unique(m$step))
  # One name per step: every class of one term type lands on the same season.
  names_by_step <- vapply(steps, function(k) retention_milestone_label(k, m$target_term[m$step == k][[1]]), character(1))
  colours <- cedar_plotly_palette(names_by_step)
  p <- plotly::plot_ly()
  for (i in seq_along(steps)) {
    rows <- m[m$step == steps[[i]], ]
    p <- plotly::add_trace(
      p, x = vapply(rows$term, fmt_term, character(1)), y = rows$here_pct, type = "scatter", mode = "lines+markers",
      name = names_by_step[[i]], line = list(color = colours[[i]], width = 3), marker = list(color = colours[[i]], size = 8),
      hovertext = paste0("Entered ", vapply(rows$term, fmt_term, character(1)), "<br>", names_by_step[[i]], ", in ",
                         vapply(rows$target_term, fmt_term, character(1)), ": ",
                         format(rows$n_here, big.mark = ",", trim = TRUE), " of ", format(rows$n_entering, big.mark = ",", trim = TRUE),
                         sprintf(" (%.1f%%)", rows$here_pct)),
      hoverinfo = "text")
  }
  plotly::layout(p,
    xaxis = list(title = "Entering class", type = "category", categoryorder = "array", categoryarray = labels),
    yaxis = list(title = "Still enrolled, or graduated", ticksuffix = "%",
                 range = c(max(0, min(m$here_pct) - 8), 100)),
    legend = list(orientation = "h", y = -0.2))
}

# ── Courses by GPA band ───────────────────────────────────────────────────────

# Who each band choice reads, in the page's words.
RETENTION_BAND_WORDS <- c(
  entering = "continuing students who entered the term with a GPA",
  hs = "first-term students with a high-school GPA of"
)

#' The courses harder, and easier, on the lowest-GPA students than the rest of their term
#'
#' get_course_band_dfw() over the latest `band_terms` graded terms of the
#' page's term type, for the page's students, with the two lists the page
#' shows and how many courses chance alone would put on each.
#'
#' @param opt The dashboard's scope: `term_type` (required), `student_level`,
#'   `campus` and `college` (the students' level, home campus and major's
#'   college that term, as every section of the page reads them; NULL reads
#'   everyone), `data_edges`
#'   (required). Each course is read on every campus that taught it to those
#'   students, each apart. Also `band_by` (`"entering"` or `"hs"`),
#'   `band_terms` (terms pooled; default 5), `min_n`, `z_min`.
#' @return get_course_band_dfw()'s list with `harder` and `easier` (every
#'   course of each verdict, the widest gap first:
#'   retention_band_course_list()) and `meta$n_courses`, `meta$n_by_chance`
#'   (the courses read times the one-sided chance of a gap beyond `z_min`).
retention_dashboard_band_courses <- function(attempts, student_terms, applicants = NULL, opt = list()) {
  if (length(opt$term_type) != 1L || is.na(opt$term_type)) {
    stop("[retention-dashboard.R] opt$term_type (one term type) is required.", call. = FALSE)
  }
  edge <- opt$data_edges[["last_graded"]]
  if (is.null(edge)) stop("[retention-dashboard.R] opt$data_edges has no graded edge (last_graded).", call. = FALSE)
  terms <- sort(unique(as.integer(attempts$term)))
  terms <- terms[terms <= as.integer(edge) & get_term_type(terms) %in% opt$term_type]
  terms <- utils::tail(terms, as.integer(opt$band_terms %||% 5L))
  if (length(terms) == 0L) stop("[retention-dashboard.R] no graded ", opt$term_type, " term to read.", call. = FALSE)
  # The page's campus is the student's home campus (opt$campus), never the
  # campus that taught the course: the cone is given it as the student scope.
  r <- get_course_band_dfw(attempts, student_terms,
                           c(opt[intersect(names(opt), c("student_level", "data_edges", "band_by", "min_n", "z_min"))],
                             list(term = terms, student_campus = opt$campus, student_college = opt$college)),
                           applicants)
  r$harder <- retention_band_course_list(r$courses, "harder")
  r$easier <- retention_band_course_list(r$courses, "easier")
  r$meta$n_harder <- nrow(r$harder)
  r$meta$n_easier <- nrow(r$easier)
  r$meta$n_courses <- nrow(r$courses)
  r$meta$n_by_chance <- nrow(r$courses) * stats::pnorm(-r$meta$z_min)
  r
}

#' The courses of one verdict, the widest gap first
#'
#' The list is about the gap, so it is sorted by the gap, the column a reader
#' sees. It was sorted by the attempts the gap stands for, a number that was
#' not on the page, and cut to the 15 largest; that number is now a column of
#' its own (`excess_dfw`) and every course is listed.
#'
#' @param courses get_course_band_dfw()'s `courses`.
#' @param which "harder" or "easier".
#' @return The courses with that verdict, the widest gap first whichever its
#'   sign, with `excess_dfw`: the gap as grades (the lowest band's attempts
#'   times the gap; negative on the easier list).
retention_band_course_list <- function(courses, which) {
  if (length(which) != 1L || !which %in% c("harder", "easier")) {
    stop("[retention-dashboard.R] retention_band_course_list(): which is \"harder\" or \"easier\".", call. = FALSE)
  }
  courses %>%
    filter(verdict == which) %>%
    mutate(excess_dfw = low_attempts * gap_pts / 100) %>%
    arrange(desc(abs(gap_pts)), subject_course, campus)
}

#' How to read the two by-band tables: each kind of column, then one course worked through
#'
#' @param result `retention_dashboard_band_courses()` output.
#' @return A character vector, a line an item: the columns in the order they
#'   are read, and last the first listed course with its own numbers (no such
#'   line when neither list has a course).
retention_band_guide <- function(result) {
  m <- result$meta
  low <- paste0("students with a GPA ", m$low_band)
  lines <- c(
    paste0("DFW here: of the grades this group got in this course, the share that were a D, an F or a withdrawal."),
    paste0("DFW in their other courses: the same share, for all the other courses those students took that term."),
    paste0("More here: the first minus the second, in percentage points. It shows how much harder this course was for ",
           "the group than the rest of their own term."),
    paste0("Gap: More here for ", low, ", minus More here for the course's other students. Above zero, the course is ",
           "a bigger step up for them than for everyone else. A course that is equally hard for everyone has a Gap of ",
           "zero. Each table starts with the widest Gap."),
    paste0("The \u00b1 after a Gap: how far the Gap could move by chance (two standard errors). Every ",
           "course listed has a Gap wider than its \u00b1."),
    paste0("Extra DFW grades: the Gap times the number of grades earned by ", low, ". It estimates how ",
           "many more D, F and W grades they got here than they would have with the other students' step up. Click ",
           "the heading to sort by it."))
  first <- if (NROW(result$harder) > 0L) result$harder[1, ] else if (NROW(result$easier) > 0L) result$easier[1, ] else NULL
  if (is.null(first)) return(lines)
  pct <- function(x) sprintf("%.1f%%", x)
  pts <- function(x) sprintf("%+.1f", x)
  c(lines, paste0(
    "An example, ", first$subject_course, " (", first$campus, "). ", toupper(substr(low, 1, 1)), substring(low, 2),
    " got a D, F or W in ", pct(first$low_dfw_pct), " of their ", fmt_count(first$low_attempts), " grades here, and in ",
    pct(first$low_other_dfw_pct), " of their other courses. The difference is ", pts(first$low_excess_pts),
    " points. For the course's other students the two rates are ", pct(first$rest_dfw_pct), " and ",
    pct(first$rest_other_dfw_pct), ", a difference of ", pts(first$rest_excess_pts), " points. The Gap is ",
    pts(first$low_excess_pts), " minus ", pts(first$rest_excess_pts), ", or ", pts(first$gap_pts), " points. Over those ",
    fmt_count(first$low_attempts), " grades, that is about ", sprintf("%.0f", abs(first$excess_dfw)),
    if (first$excess_dfw >= 0) " more" else " fewer", " D, F and W grades."))
}

#' The by-band course result in a sentence
#'
#' @param result `retention_dashboard_band_courses()` output.
#' @return One sentence: how many courses were read, how many fell on each
#'   list, and how many chance alone would put there.
retention_band_sentence <- function(result) {
  m <- result$meta
  who <- paste0(RETENTION_BAND_WORDS[[m$band_by]], " ", m$low_band)
  if (m$n_courses == 0L) {
    return(paste0("No course had at least ", m$min_n, " grades from ", who, " and ", m$min_n,
                  " from its other students over these terms."))
  }
  n <- fmt_count
  paste0("We checked ", n(m$n_courses), if (m$n_courses == 1L) " course" else " courses", " for ", who, ". ",
         n(m$n_harder), if (m$n_harder == 1L) " was" else " were", " harder on them than on the course's other students, and ",
         n(m$n_easier), if (m$n_easier == 1L) " was" else " were", " easier. Chance alone would put ",
         if (m$n_by_chance < 0.5) "fewer than 1" else paste0("about ", sprintf("%.0f", m$n_by_chance)),
         " on each list.")
}
