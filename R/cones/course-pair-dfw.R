# course-pair-dfw.R — Is a course failed more, or less, by students who take
# another course the same term?
#
# For a course A on each campus: among A's students, is A's DFW rate higher
# or lower for the students who also took course B that term than for A's
# students of the same term and GPA band who did not? Each B is compared
# within term and band cells, so a B that strong or weak students take does
# not look harder or easier for that reason alone; the expected rate is the
# B-takers' own mix of cells at the rates of A's students without B.
#
# A pair is a candidate, never a verdict: a course taken together with A may
# mark a heavy term, a program's sequence, a placement or a schedule, not the
# pairing. The screen lists it as `harder_together` (or `easier_together`)
# only when the gap is beyond chance (`z_min`), holds in at least `min_terms`
# terms that have `min_term_n` co-takers each, and holds in most such terms.
# Same-family pairs (a lecture and its lab, the two halves of a stretch
# course: codes that differ only in a final letter) are left out.
#
# Whose attempts (`opt$students`):
#   "continuing"  students with a GPA entering the term, banded by it
#                 (entering_gpa_band()). The default, and the reading Course
#                 Dynamics > Other Courses shows (ROADMAP, decided 2026-11-19:
#                 a first-term student's placement courses would top any list
#                 for who takes them).
#   "first_term"  students in their first graded term, banded by high-school
#                 GPA (hs_gpa_band(); none on file is a band of its own).
#                 The band does not hold placement: a support or stretch
#                 course alongside marks it.
#   "all"         both, each compared only with its own kind and band.
#
# One call reads one course A, or every course as A (`every_course`), for a
# list across courses: across thousands of pairs chance alone clears `z_min`
# 2 for about one in forty, so such a list asks for more (its caller sets
# `z_min`). A student who passed none of two or more graded courses that term
# failed A whatever it was taken with: each pair says how many of its DFWs
# are theirs, and carries the same screen with those students set aside.
#
# Read with every course as A, a pair is also set against the other course's
# usual (.course_pair_usual()): how much more often its students got a D, F
# or withdrawal than like students in their other courses. A course whose
# students struggle everywhere is beside many courses on the list, each pair
# about as far above like students as those students usually are; a pair
# past that usual is about the pairing, or the two courses' students, more
# than about who takes the other course.
#
# Two narrower readings of one course A: with `opt$alongside`, the co-takers
# are the students who also took that second course (a group of three: A with
# it and each other course), still compared with A's students who did not
# take both; with `opt$groups`, each pair is read within each group of
# students (Pell eligible or not, and so on), a group's co-takers against the
# same group's students without B.
#
# Reads `cedar_attempts` (A's outcome, B's attempts), the GPA timeline of
# `cedar_student_terms` (build_gpa_timeline()) and, for first-term students,
# the applicants' high-school GPA; bounded at `last_graded`.
#
# Depends on: attach_gpa_band() (branches/gpa-timeline.R),
#             get_term_type() (trunk/utils.R), rate_pct() (trunk/rates.R)

COURSE_PAIR_STUDENTS <- c("continuing", "first_term", "all")

#' The family a course code belongs to: the code without a final letter
#'
#' "ENGL 1110X" and "ENGL 1110Y" are one stretch course; "CHEM 1215" and
#' "CHEM 1215L" a lecture and its lab.
#' @noRd
.course_pair_family <- function(code) sub("[A-Z]$", "", code)

# The screen itself, over A's students (`a_rows`: student_id, term, campus,
# course, band, dfw, passed_none, and `group` when read by group) and the
# other courses each took that term (`ab`: the same rows, one per other
# course). Returns the terms and the pairs before any size guard.
.course_pair_screen <- function(a_rows, ab, min_term_n, grouped) {
  who <- c("campus", "course", if (grouped) "group")
  base <- a_rows %>%
    group_by(across(all_of(c(who, "term", "band")))) %>%
    summarize(n_a = n(), d_a = sum(dfw), .groups = "drop")
  cells <- ab %>%
    group_by(across(all_of(c(who, "other_course", "term", "band")))) %>%
    summarize(n_ab = n(), d_ab = sum(dfw), d_none = sum(dfw & passed_none), .groups = "drop") %>%
    inner_join(base, by = c(who, "term", "band"), relationship = "many-to-one") %>%
    mutate(n_without = n_a - n_ab, d_without = d_a - d_ab) %>%
    # A cell where every A student also took B has no one to compare with.
    filter(n_without > 0L) %>%
    mutate(expected = n_ab * d_without / n_without)
  by_term <- cells %>%
    group_by(across(all_of(c(who, "other_course", "term")))) %>%
    summarize(n_ab = sum(n_ab), d_ab = sum(d_ab), d_none = sum(d_none), expected = sum(expected), .groups = "drop") %>%
    mutate(read = n_ab >= min_term_n, worse = read & d_ab > expected, better = read & d_ab < expected)
  pairs <- by_term %>%
    group_by(across(all_of(c(who, "other_course")))) %>%
    summarize(
      n_student_terms = sum(n_ab),
      n_terms = n(),
      n_terms_read = sum(read),
      n_terms_worse = sum(worse),
      n_terms_better = sum(better),
      n_dfw = sum(d_ab),
      n_dfw_passed_none = sum(d_none),
      dfw_with = sum(d_ab) / sum(n_ab),
      dfw_expected = sum(expected) / sum(n_ab),
      .groups = "drop"
    )
  list(cells = cells, by_term = by_term, pairs = pairs)
}

# The other course's usual, for each pair read with every course as A: how
# much more often (or less) its students got a D, F or withdrawal than like
# students in their other courses, as one odds ratio (Mantel-Haenszel over
# the term and band cells of its other pairs, the pair's own course and its
# family left out), and A's rate among them at that ratio, cell by cell. The
# odds keep a rate under 100%: a group twice as likely to fail is more points
# worse in a course many fail than in one few do. The ratio's variance is
# Robins, Breslow and Greenland's, whose terms add, so leaving a family out
# is a subtraction; the pair's own count is binomial at the usual rates, the
# reference rates taken as known, as the screen takes them. With fewer than
# `min_n` of its other student-terms, or none failing or passing on one side,
# the usual is unknown (NA). `cells` is the screen's; `pairs` the pairs to
# read (`campus`, `course`, `other_course`). Returns one row a pair: `n_usual`,
# `u` (A's DFW grades expected among the co-takers at the usual), `w` (their
# binomial variance) and `var_log_or`; `u` NA when the usual is unknown.
.course_pair_usual <- function(cells, pairs, min_n) {
  keys <- c("campus", "course", "other_course")
  sums <- c("n_usual", "mh_r", "mh_s", "mh_pr", "mh_ps_qr", "mh_qs")
  mh <- cells %>%
    mutate(p = (d_ab + n_without - d_without) / n_a, q = (n_ab - d_ab + d_without) / n_a,
           r = d_ab * (n_without - d_without) / n_a, s = (n_ab - d_ab) * d_without / n_a) %>%
    group_by(campus, other_course, family = .course_pair_family(course)) %>%
    summarize(n_usual = sum(n_ab), mh_r = sum(r), mh_s = sum(s), mh_pr = sum(p * r),
              mh_ps_qr = sum(p * s + q * r), mh_qs = sum(q * s), .groups = "drop")
  all <- mh %>%
    group_by(campus, other_course) %>%
    summarize(across(all_of(sums), sum), .groups = "drop")
  usual <- mh %>%
    inner_join(all, by = c("campus", "other_course"), suffix = c("_own", ""), relationship = "many-to-one")
  for (col in sums) usual[[col]] <- usual[[col]] - usual[[paste0(col, "_own")]]
  usual <- usual %>%
    mutate(known = n_usual >= min_n & mh_r > 0 & mh_s > 0,
           log_or = if_else(known, log(mh_r / mh_s), NA_real_),
           var_log_or = if_else(known, mh_pr / (2 * mh_r^2) + mh_ps_qr / (2 * mh_r * mh_s) + mh_qs / (2 * mh_s^2),
                                NA_real_)) %>%
    select(campus, other_course, family, n_usual, log_or, var_log_or)
  cells %>%
    semi_join(pairs, by = keys) %>%
    mutate(family = .course_pair_family(course)) %>%
    left_join(usual, by = c("campus", "other_course", "family"), relationship = "many-to-one") %>%
    mutate(p_u = stats::plogis(stats::qlogis(d_without / n_without) + log_or)) %>%
    # The usual is one per pair: a key, not a sum.
    group_by(across(all_of(c(keys, "n_usual", "var_log_or")))) %>%
    summarize(u = sum(n_ab * p_u), w = sum(n_ab * p_u * (1 - p_u)), .groups = "drop")
}

# A pair's gap, how far beyond chance it is, and whether it is a candidate
# on either side. `chance_pts` is how far chance alone could move the gap:
# two of its standard errors, in points (the expected rate taken as known).
# A pair is a candidate only past `z_min` standard errors (2 by default, 3 on
# the Course Pairs page), so a candidate's gap is always larger.
.course_pair_verdict <- function(pairs, min_terms, z_min) {
  pairs %>%
    mutate(
      gap_pts = 100 * (dfw_with - dfw_expected),
      se = sqrt(dfw_expected * (1 - dfw_expected) / n_student_terms),
      z = if_else(se > 0, (dfw_with - dfw_expected) / se, NA_real_),
      chance_pts = 200 * se,
      harder_together = !is.na(z) & z >= z_min & n_terms_worse >= min_terms &
        n_terms_worse > n_terms_read / 2,
      easier_together = !is.na(z) & z <= -z_min & n_terms_better >= min_terms &
        n_terms_better > n_terms_read / 2,
      dfw_with_pct = 100 * dfw_with,
      dfw_expected_pct = 100 * dfw_expected
    )
}

#' A course's DFW rate with and without each course taken alongside it
#'
#' @param attempts `cedar_attempts`: `student_id`, `term`, `campus`,
#'   `subject_course`, `outcome`.
#' @param student_terms `cedar_student_terms`, for build_gpa_timeline().
#' @param opt `course` (A's course id), or `every_course = TRUE` for every
#'   course as A in one pass (one of the two is required); `data_edges`
#'   (required; its `last_graded`), `campus` (delivery campuses; NULL reads
#'   every campus, each apart), `term_type` (NULL keeps every term type),
#'   `students` (one of `COURSE_PAIR_STUDENTS`; default "continuing"),
#'   `alongside` (with `course`: a second course every counted co-taker also
#'   took), `groups` (with `course`: `student_id`, `term`, `group`; each pair
#'   is read within each group), `min_n` (co-taking student-terms a pair
#'   needs to be read; default 30), `min_term_n` (co-takers a term needs to
#'   count toward replication; default 5), `min_terms` (terms the gap must
#'   hold in; default 3), `z_min` (how far beyond chance; default 2).
#' @param applicants `cedar_applicants` (`student_id`,
#'   `high_school_cum_gpa`); required unless `students` is "continuing".
#' @return list(pairs, by_term, meta). `pairs`: one row per `campus`, `course`
#'   and `other_course` (and `group`) with `n_student_terms` (A's students
#'   who also took it), `n_terms`, `n_terms_read` (terms with `min_term_n`),
#'   `n_terms_worse` and `n_terms_better` (of those, terms where A's rate
#'   with it was above or below expected), `dfw_with_pct`,
#'   `dfw_expected_pct`, `gap_pts`, `chance_pts` (two standard errors of the
#'   gap, in points), `z`, `harder_together` and `easier_together`; then how much of it is students who passed nothing:
#'   `n_dfw` (the co-takers' DFWs in A), `n_dfw_passed_none` (of them, the
#'   students who passed none of two or more graded courses that term, on any
#'   campus) and `passed_none_pct`; then the same screen with those students
#'   set aside on both sides (`n_student_terms_rest`, `dfw_with_rest_pct`,
#'   `dfw_expected_rest_pct`, `gap_rest_pts`, `z_rest`,
#'   `harder_together_rest`, `easier_together_rest`, which also need `min_n`
#'   of them). Candidates first within a course, then by gap. Pairs under
#'   `min_n` are left out and counted per campus and course in
#'   `meta$counts$n_pairs_small`. `by_term`: each kept pair's terms
#'   (`n_student_terms`, `dfw_with_pct`, `dfw_expected_pct`, `chance_pts`,
#'   `read`). `meta`:
#'   the options, `edge`, `terms`, and per campus and course A's graded
#'   student-terms (`n_graded`), continuing ones, first-term ones, ones with
#'   an invalid timeline, the ones read (`n_read`) with their DFWs (`n_dfw`)
#'   and how many of those are students who passed nothing
#'   (`n_dfw_passed_none`) and, read by group, the ones with no group on file
#'   (`n_no_group`).
#'
#'   With `every_course`, each pair also has the other course's usual
#'   (.course_pair_usual()): `n_usual` (its students' other student-terms
#'   read for it, the pair's own course and family left out),
#'   `dfw_usual_pct` (A's rate among the co-takers at that usual),
#'   `beyond_usual_pts` (`dfw_with_pct` minus it), `z_usual` (NA when the
#'   usual is unknown: fewer than `min_n` read, or no student who failed or
#'   passed on one side) and `beyond_usual` (a candidate past its usual on its
#'   own side by `z_min`; FALSE for a pair on neither side, NA unknown).
get_course_pair_dfw <- function(attempts, student_terms, opt = list(), applicants = NULL) {
  course <- opt$course
  every <- isTRUE(opt$every_course)
  if (every && !is.null(course)) {
    stop("[course-pair-dfw.R] give opt$course or opt$every_course, not both.", call. = FALSE)
  }
  if (!every && (is.null(course) || length(course) != 1L || is.na(course) || !nzchar(course))) {
    stop("[course-pair-dfw.R] opt$course (one course id) is required, or opt$every_course = TRUE.", call. = FALSE)
  }
  needed <- c("student_id", "term", "campus", "subject_course", "outcome")
  missing <- setdiff(needed, names(attempts))
  if (length(missing) > 0L) {
    stop("[course-pair-dfw.R] attempts lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  edge <- opt$data_edges[["last_graded"]]
  if (is.null(edge)) {
    stop("[course-pair-dfw.R] opt$data_edges has no graded edge (last_graded).", call. = FALSE)
  }
  edge <- as.integer(edge)
  students <- opt$students %||% "continuing"
  if (length(students) != 1L || !students %in% COURSE_PAIR_STUDENTS) {
    stop("[course-pair-dfw.R] opt$students is one of ", paste(COURSE_PAIR_STUDENTS, collapse = ", "), ".", call. = FALSE)
  }
  if (students != "continuing" && is.null(applicants)) {
    stop("[course-pair-dfw.R] first-term students are banded by high-school GPA: applicants is required.", call. = FALSE)
  }
  alongside <- opt$alongside
  groups <- opt$groups
  if (every && (!is.null(alongside) || !is.null(groups))) {
    stop("[course-pair-dfw.R] opt$alongside and opt$groups read one course (opt$course).", call. = FALSE)
  }
  grouped <- !is.null(groups)
  if (grouped) {
    missing <- setdiff(c("student_id", "term", "group"), names(groups))
    if (length(missing) > 0L) {
      stop("[course-pair-dfw.R] opt$groups lacks ", paste(missing, collapse = ", "), call. = FALSE)
    }
    if (anyDuplicated(groups[c("student_id", "term")])) {
      stop("[course-pair-dfw.R] opt$groups holds a student-term twice.", call. = FALSE)
    }
  }
  min_n <- as.integer(opt$min_n %||% 30L)
  min_term_n <- as.integer(opt$min_term_n %||% 5L)
  min_terms <- as.integer(opt$min_terms %||% 3L)
  z_min <- as.numeric(opt$z_min %||% 2)

  # A graded attempt is a pass or a DFW; an early drop and an ungraded
  # registration have no outcome and take no part.
  graded <- attempts %>% select(all_of(needed)) %>% filter(term <= edge, !is.na(outcome))
  scoped <- graded
  if (!is.null(opt$campus)) scoped <- scoped %>% filter(campus %in% opt$campus)
  if (!is.null(opt$term_type)) scoped <- scoped %>% filter(get_term_type(term) %in% opt$term_type)

  a_rows <- if (every) scoped else scoped %>% filter(subject_course == .env$course)
  a_rows <- a_rows %>% distinct(student_id, term, campus, course = subject_course, outcome)
  if (anyDuplicated(a_rows[c("student_id", "term", "campus", "course")])) {
    stop("[course-pair-dfw.R] attempts holds more than one outcome for a student in ",
         if (every) "a course" else course, " in one term and campus.", call. = FALSE)
  }
  a_rows <- attach_gpa_band(a_rows, student_terms, applicants, students)
  counts <- a_rows %>%
    group_by(campus, course) %>%
    summarize(
      n_graded = n(),
      n_first_term = sum(kind == "first_term"),
      n_invalid = sum(kind == "invalid"),
      n_continuing = sum(kind == "continuing"),
      .groups = "drop"
    )
  # A student's whole term, on every campus: one who passed none of two or
  # more graded courses failed A whatever it was taken with.
  whole_term <- graded %>%
    semi_join(a_rows, by = c("student_id", "term")) %>%
    group_by(student_id, term) %>%
    summarize(passed_none = n() >= 2L & !any(outcome == "pass"), .groups = "drop")
  kinds <- if (students == "all") c("continuing", "first_term") else students
  a_rows <- a_rows %>%
    filter(kind %in% kinds) %>%
    transmute(student_id, term, campus, course, band, dfw = outcome == "dfw") %>%
    left_join(whole_term, by = c("student_id", "term"), relationship = "many-to-one")
  if (anyNA(a_rows$passed_none) || anyNA(a_rows$band)) {
    stop("[course-pair-dfw.R] a graded attempt has no band or no term of its own in attempts.", call. = FALSE)
  }
  if (grouped) {
    a_rows <- a_rows %>%
      left_join(groups %>% transmute(student_id, term = as.integer(term), group = as.character(group)),
                by = c("student_id", "term"), relationship = "many-to-one")
    counts <- counts %>%
      left_join(a_rows %>% group_by(campus, course) %>% summarize(n_no_group = sum(is.na(group)), .groups = "drop"),
                by = c("campus", "course"))
    a_rows <- a_rows %>% filter(!is.na(group))
  }
  counts <- counts %>%
    left_join(a_rows %>% group_by(campus, course) %>%
                summarize(n_read = n(), n_dfw = sum(dfw), n_dfw_passed_none = sum(dfw & passed_none), .groups = "drop"),
              by = c("campus", "course")) %>%
    mutate(across(any_of(c("n_read", "n_dfw", "n_dfw_passed_none", "n_no_group")), ~ coalesce(.x, 0L)))
  cedar_debug("[course-pair-dfw.R] ", nrow(a_rows), " student-terms (", students, ") in ",
              if (every) "every course" else course, " to ", fmt_term(edge))

  # Every other course the same students took that term on the same campus,
  # outside A's own family.
  b_rows <- scoped %>%
    semi_join(a_rows, by = c("student_id", "term", "campus")) %>%
    distinct(student_id, term, campus, other_course = subject_course)
  ab <- a_rows %>%
    inner_join(b_rows, by = c("student_id", "term", "campus"), relationship = "many-to-many") %>%
    filter(.course_pair_family(other_course) != .course_pair_family(course))
  if (!is.null(alongside)) {
    # A group of three: the co-takers are the students who also took the
    # second course, read with each further course outside its family.
    took_it <- b_rows %>% filter(other_course == .env$alongside) %>% distinct(student_id, term, campus)
    ab <- ab %>%
      semi_join(took_it, by = c("student_id", "term", "campus")) %>%
      filter(.course_pair_family(other_course) != .course_pair_family(.env$alongside))
  }

  everyone <- .course_pair_screen(a_rows, ab, min_term_n, grouped)
  # The other course's usual is read from the screen's cells, before the
  # second screen builds its own: the two are never held at once.
  at_usual <- if (every) {
    .course_pair_usual(everyone$cells, filter(everyone$pairs, n_student_terms >= min_n), min_n)
  }
  everyone$cells <- NULL
  # The same screen with the students who passed nothing set aside, among A's
  # co-takers and among the students they are compared with.
  who <- c("campus", "course", if (grouped) "group", "other_course")
  rest <- .course_pair_screen(a_rows[!a_rows$passed_none, , drop = FALSE], ab[!ab$passed_none, , drop = FALSE],
                              min_term_n, grouped)
  rest <- .course_pair_verdict(rest$pairs, min_terms, z_min) %>%
    transmute(across(all_of(who)), n_student_terms_rest = n_student_terms,
              dfw_with_rest_pct = dfw_with_pct, dfw_expected_rest_pct = dfw_expected_pct,
              gap_rest_pts = gap_pts, z_rest = z,
              harder_together_rest = harder_together & n_student_terms >= min_n,
              easier_together_rest = easier_together & n_student_terms >= min_n)

  small <- everyone$pairs %>% filter(n_student_terms < min_n) %>% distinct(campus, course, other_course) %>%
    count(campus, course, name = "n_pairs_small")
  pairs <- everyone$pairs %>%
    filter(n_student_terms >= min_n) %>%
    .course_pair_verdict(min_terms, z_min) %>%
    mutate(passed_none_pct = rate_pct(n_dfw_passed_none, n_dfw)) %>%
    left_join(rest, by = who, relationship = "one-to-one") %>%
    mutate(n_student_terms_rest = coalesce(n_student_terms_rest, 0L),
           harder_together_rest = coalesce(harder_together_rest, FALSE),
           easier_together_rest = coalesce(easier_together_rest, FALSE)) %>%
    select(all_of(who), n_student_terms, n_terms, n_terms_read, n_terms_worse, n_terms_better,
           dfw_with_pct, dfw_expected_pct, gap_pts, chance_pts, z, harder_together, easier_together,
           n_dfw, n_dfw_passed_none, passed_none_pct,
           n_student_terms_rest, dfw_with_rest_pct, dfw_expected_rest_pct, gap_rest_pts, z_rest,
           harder_together_rest, easier_together_rest) %>%
    arrange(campus, course, desc(harder_together), desc(gap_pts))
  if (every) {
    pairs <- pairs %>%
      inner_join(at_usual, by = who, relationship = "one-to-one", unmatched = "error") %>%
      mutate(
        dfw_usual_pct = 100 * u / n_student_terms,
        beyond_usual_pts = dfw_with_pct - dfw_usual_pct,
        z_usual = if_else(!is.na(u) & w > 0, (n_dfw - u) / sqrt(w + w^2 * var_log_or), NA_real_),
        beyond_usual = if_else(is.na(z_usual), NA,
                               (harder_together & z_usual >= z_min) | (easier_together & z_usual <= -z_min))
      ) %>%
      select(-u, -w, -var_log_or)
  }
  by_term <- everyone$by_term %>%
    semi_join(pairs, by = who) %>%
    transmute(across(all_of(who)), term, n_student_terms = n_ab,
              dfw_with_pct = 100 * d_ab / n_ab, dfw_expected_pct = 100 * expected / n_ab,
              chance_pts = 200 * sqrt((expected / n_ab) * (1 - expected / n_ab) / n_ab), read) %>%
    arrange(across(all_of(c(who, "term"))))

  list(
    pairs = pairs,
    by_term = by_term,
    meta = list(
      course = course, every_course = every, alongside = alongside, students = students,
      campus = opt$campus, term_type = opt$term_type, edge = edge,
      terms = sort(unique(a_rows$term)),
      counts = counts %>%
        left_join(small, by = c("campus", "course")) %>%
        mutate(n_pairs_small = coalesce(n_pairs_small, 0L)),
      min_n = min_n, min_term_n = min_term_n, min_terms = min_terms, z_min = z_min,
      gpa_bands = CEDAR_ENTERING_GPA_BANDS, hs_gpa_bands = CEDAR_HS_GPA_BANDS
    )
  )
}
