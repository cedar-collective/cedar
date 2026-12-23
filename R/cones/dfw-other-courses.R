# dfw-other-courses.R — Do a course's students get DFW grades in more of
# their other courses than students with the same GPA who do not take it?
#
# One term type at a time, over the DFW page's attempts (prepare_dfw_attempts():
# the level, campuses and terms in scope). For a course on a campus, its
# students' other attempts that term (in scope, wherever taught) are set
# beside the attempts of the students of the same term and GPA band who did
# not take the course (attach_gpa_band(): a continuing student by the GPA
# they brought into the term, a first term by high-school GPA among first
# terms only): the expected rate is the course's students' own mix of cells
# at those students' rates (indirect standardization). A course its students
# share with no one else in their cell has nothing to compare with there.
#
# What it finds is where students who need more support are gathered: a
# course students are placed into, a first-year seminar for students on
# probation, a section of a program for students who arrive less prepared.
# It says where they are, not that the course is the reason; a course whose
# own grades are fine can top the list. Read beside Course Pairs, it is
# each course's usual gap, against which a pair's is measured.
#
# Why not get_course_similar_students() (cones/course-similar-students.R),
# which also sets a course's takers' other-course DFW beside similar
# non-takers: it reads a population of student-terms by classification and
# home campus, matches on high-school GPA band and time status, and reads a
# course wherever it was taught. On every student, its cells cannot see a
# continuing student's GPA or how far along they are, and it ranks
# introductory courses first because their non-takers are further along.
# This page reads attempts by the campus that taught them, within the
# page's level and campuses, and compares within entering-GPA bands. The
# overlap is ISSUES M116.
#
# A candidate, never a verdict, listed on either side only when the gap is
# beyond chance (`z_min`, at the expected rate, attempts taken as
# independent: a floor) and holds in at least `min_terms` terms read (terms
# with `min_term_n` of the course's students), and in most of them.
# Student-terms with no valid GPA timeline have no band and are left out and
# counted. With `opt$college`, only the courses of those colleges are
# listed; their students' other courses are every college's.
#
# Depends on: prepare_dfw_attempts() (branches/dfw-scope.R),
#             attach_gpa_band() (branches/gpa-timeline.R),
#             rate_pct() (trunk/rates.R)
#
# Exported functions:
#   get_dfw_other_course_gaps(attempts, student_terms, applicants, opt)

#' Each course's students in their other courses, beside students with the same GPA
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param student_terms `cedar_student_terms`, for attach_gpa_band().
#' @param applicants `cedar_applicants` (high-school GPA), for
#'   attach_gpa_band().
#' @param opt prepare_dfw_attempts()' options (`term_type` required,
#'   `level`, `campus`, `from_term`, `to_term`, `data_edges`), `college`
#'   (the colleges whose courses are listed; NULL lists every course),
#'   `min_n` (the course's students, with another course, a course needs to
#'   be read; default 100), `min_term_n` (a term counts toward holding with
#'   this many; default 20), `min_terms` (default 3), `z_min` (default 3).
#' @return A list. `courses`: one row per `campus` and `course` read, with
#'   its `college`; `n_students` (student-terms with another course in
#'   scope), `n_other` (their other attempts), `n_other_fail` (of them, DFW),
#'   `other_pct`, `expected_pct` (at the rates of the students of the same
#'   term and band who did not take it), `gap_pts`, `excess` (DFW grades
#'   beyond expected), `se_pts` (the gap's standard error at the expected
#'   rate, attempts taken as independent), `z`, `n_terms`, `n_terms_read`, `n_terms_worse`,
#'   `n_terms_better`, `more` and `less` (beyond chance and holding, on each
#'   side); `more` first, by gap. `by_term`: each course's terms
#'   (`n_students`, `other_pct`, `expected_pct`, `gap_pts`, `read`). `meta`:
#'   the options, `graded_edge`, `terms`, `n_student_terms` (in scope),
#'   `n_no_band` (with no valid GPA timeline), `n_alone` (students whose only
#'   attempt in scope is the course: nothing else to read) and
#'   `n_courses_small` (under `min_n`).
get_dfw_other_course_gaps <- function(attempts, student_terms, applicants, opt = list()) {
  min_n <- as.integer(opt$min_n %||% 100L)
  min_term_n <- as.integer(opt$min_term_n %||% 20L)
  min_terms <- as.integer(opt$min_terms %||% 3L)
  z_min <- as.numeric(opt$z_min %||% 3)
  college <- opt$college
  # Every college's attempts: the listed courses' students take others.
  rows <- prepare_dfw_attempts(attempts, utils::modifyList(opt, list(college = NULL)))
  if (nrow(rows) == 0L) {
    stop("[dfw-other-courses.R] no ", opt$level %||% "lower", "-division ", opt$term_type,
         " attempt is in scope.", call. = FALSE)
  }
  graded_edge <- attr(rows, "graded_edge")
  rows <- rows %>%
    transmute(student_id, term, campus, course = subject_course, college, fail = is_dfw_legacy)
  if (anyDuplicated(rows[c("student_id", "term", "campus", "course")])) {
    stop("[dfw-other-courses.R] attempts holds more than one row for a student in a course, campus and term.",
         call. = FALSE)
  }
  bands <- attach_gpa_band(distinct(rows, student_id, term), student_terms, applicants, "all") %>%
    select(student_id, term, band)
  n_student_terms <- nrow(bands)
  n_no_band <- sum(is.na(bands$band))
  # Each student-term's attempts in scope, and how many were DFW.
  rows <- rows %>%
    inner_join(filter(bands, !is.na(band)), by = c("student_id", "term"), relationship = "many-to-one") %>%
    group_by(student_id, term) %>%
    mutate(n_term = n(), fail_term = sum(fail)) %>%
    ungroup()
  cells <- rows %>%
    distinct(student_id, term, band, n_term, fail_term) %>%
    group_by(term, band) %>%
    summarize(cell_n = sum(n_term), cell_fail = sum(fail_term), .groups = "drop")
  # A course's students leave its cells' reference whole, every attempt of
  # theirs, once each however many campuses they took it on.
  takers <- rows %>%
    distinct(course, student_id, term, band, n_term, fail_term) %>%
    group_by(course, term, band) %>%
    summarize(taker_n = sum(n_term), taker_fail = sum(fail_term), .groups = "drop")
  by_cell <- rows %>%
    filter(n_term >= 2L) %>%
    group_by(campus, course, term, band) %>%
    summarize(n_students = n(), n_other = sum(n_term - 1L), n_other_fail = sum(fail_term - fail),
              .groups = "drop") %>%
    inner_join(takers, by = c("course", "term", "band"), relationship = "many-to-one") %>%
    inner_join(cells, by = c("term", "band"), relationship = "many-to-one") %>%
    mutate(ref_n = cell_n - taker_n, ref_fail = cell_fail - taker_fail) %>%
    # No other student in the cell: nothing to compare with.
    filter(ref_n > 0L) %>%
    mutate(expected = n_other * rate_pct(ref_fail, ref_n) / 100)
  by_term <- by_cell %>%
    group_by(campus, course, term) %>%
    summarize(n_students = sum(n_students), n_other = sum(n_other), n_other_fail = sum(n_other_fail),
              expected = sum(expected), .groups = "drop") %>%
    mutate(other_pct = rate_pct(n_other_fail, n_other), expected_pct = rate_pct(expected, n_other),
           gap_pts = other_pct - expected_pct, read = n_students >= min_term_n,
           worse = read & n_other_fail > expected, better = read & n_other_fail < expected)
  course_college <- rows %>% distinct(campus, course, college)
  if (anyDuplicated(course_college[c("campus", "course")])) {
    stop("[dfw-other-courses.R] a course on a campus is under more than one college.", call. = FALSE)
  }
  pooled <- by_term %>%
    group_by(campus, course) %>%
    summarize(n_students = sum(n_students), n_other = sum(n_other), n_other_fail = sum(n_other_fail),
              expected = sum(expected), n_terms = n(), n_terms_read = sum(read),
              n_terms_worse = sum(worse), n_terms_better = sum(better), .groups = "drop") %>%
    left_join(course_college, by = c("campus", "course"), relationship = "one-to-one")
  if (!is.null(college)) pooled <- pooled %>% filter(college %in% .env$college)
  courses <- pooled %>%
    filter(n_students >= min_n) %>%
    mutate(
      other_pct = rate_pct(n_other_fail, n_other),
      expected_pct = rate_pct(expected, n_other),
      gap_pts = other_pct - expected_pct,
      excess = n_other_fail - expected,
      se_pts = sqrt(expected_pct * (100 - expected_pct) / n_other),
      z = if_else(se_pts > 0, gap_pts / se_pts, NA_real_),
      more = !is.na(z) & z >= z_min & n_terms_worse >= min_terms & n_terms_worse > n_terms_read / 2,
      less = !is.na(z) & z <= -z_min & n_terms_better >= min_terms & n_terms_better > n_terms_read / 2
    ) %>%
    arrange(desc(more), desc(gap_pts)) %>%
    select(campus, course, college, n_students, n_other, n_other_fail, other_pct, expected_pct, gap_pts,
           excess, se_pts, z, n_terms, n_terms_read, n_terms_worse, n_terms_better, more, less)
  cedar_debug("[dfw-other-courses.R] ", nrow(courses), " courses read, ", sum(courses$more), " more and ",
              sum(courses$less), " less beyond chance")
  list(
    courses = courses,
    by_term = by_term %>%
      semi_join(courses, by = c("campus", "course")) %>%
      select(campus, course, term, n_students, other_pct, expected_pct, gap_pts, read),
    meta = list(term_type = opt$term_type, level = opt$level %||% "lower", campus = opt$campus,
                college = college, graded_edge = graded_edge, terms = sort(unique(rows$term)),
                min_n = min_n, min_term_n = min_term_n, min_terms = min_terms, z_min = z_min,
                n_student_terms = n_student_terms, n_no_band = n_no_band,
                n_alone = nrow(distinct(filter(rows, n_term < 2L), student_id, term)),
                n_courses_small = sum(pooled$n_students < min_n))
  )
}
