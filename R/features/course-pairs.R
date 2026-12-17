# course-pairs.R — Courses > Course Pairs: the payload and its text preview
#
# Which pairs of courses do students fail more often, or less often, when they
# take them in the same term? Every course is read beside every other course
# its students took that term (get_course_pair_dfw(), cones/course-pair-dfw.R,
# with `every_course`), at a bar set for a list drawn from thousands of pairs
# (COURSE_PAIRS_Z_MIN). A picked pair is then read closer
# (build_course_pair_detail()): term by term, within each group of students,
# and with each third course its students also took.
#
# A pair on either list is a candidate, never a verdict (the cone's header
# says why). Each one says how many of its DFW grades belong to students who
# passed nothing that term, and whether it is still listed with them set aside.
#
# The view of these payloads (tables, chart rows, method notes) is
# features/course-pairs-view.R.
#
# Depends on: get_course_pair_dfw(), COURSE_PAIR_STUDENTS (cones/course-pair-dfw.R),
#             student_term_aid() (branches/comparison.R)

# How far beyond chance a pair on the page must be. The cone's own default (2)
# reads one course's few dozen pairs; over thousands of pairs chance alone
# clears 2 for about one in forty.
COURSE_PAIRS_Z_MIN <- 3

# Whose attempts the page reads (the cone's `students`), as the control offers them.
COURSE_PAIRS_STUDENTS <- c("Everyone" = "all", "Continuing students" = "continuing",
                           "First-term students" = "first_term")
COURSE_PAIRS_OPENING_STUDENTS <- "all"

# The two lists, by which way the gap runs.
COURSE_PAIRS_SIDES <- c(more = "Failed more together", less = "Failed less together")

# The listed pairs a course must sit alongside in to be shown as recurring.
COURSE_PAIRS_RECURRING_MIN <- 2L

# The groups of students a picked pair is read within, and the fewest
# co-takers a group needs for its rates to be shown.
COURSE_PAIRS_DIMENSIONS <- c(pell = "Pell eligibility", first_gen = "First generation",
                             gender = "Gender", race = "Race and ethnicity")
COURSE_PAIRS_GROUP_MIN_N <- 20L

#' The Course Pairs payload
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param student_terms `cedar_student_terms`.
#' @param applicants `cedar_applicants`, for first-term students' high-school GPA.
#' @param opt `students` (one of `COURSE_PAIRS_STUDENTS`), `campus` (teaching
#'   campuses; NULL reads every campus, each apart), `term_type` (one term
#'   type) and `data_edges`. The cone's sizes (`min_n`, `min_term_n`,
#'   `min_terms`) pass through when given; the page leaves them at the cone's.
#' @return A `course_pairs` list. `pairs`: get_course_pair_dfw()'s rows for
#'   the pairs listed on either side, with `side` ("more" or "less"), `holds`
#'   (still listed on that side with the students who passed nothing set
#'   aside) and `n_beyond` (DFW grades more, or fewer, than expected);
#'   most such grades first within a side. `by_term`: their terms. `summary`:
#'   one row a side with `n_pairs`, `n_hold` and `n_courses`. `recurring`: one
#'   row per `campus` and course taken alongside (`other_course`) in
#'   `COURSE_PAIRS_RECURRING_MIN` or more listed pairs, with the pairs on each
#'   side (`n_more`, `n_less`) and their courses (`courses_more`,
#'   `courses_less`). `n_pairs_read`,
#'   `n_by_chance` (pairs chance alone would list on each side) and
#'   `totals` (the student-terms graded, read and left out, the DFW grades
#'   read and how many are from students who passed nothing). `meta`: the
#'   cone's.
build_course_pairs <- function(attempts, student_terms, applicants, opt = list()) {
  students <- opt$students %||% COURSE_PAIRS_OPENING_STUDENTS
  screen <- get_course_pair_dfw(attempts, student_terms, c(
    list(every_course = TRUE, students = students, campus = opt$campus, term_type = opt$term_type,
         data_edges = opt$data_edges, z_min = COURSE_PAIRS_Z_MIN),
    .course_pairs_sizes(opt)), applicants = applicants)
  listed <- screen$pairs %>%
    filter(harder_together | easier_together) %>%
    mutate(side = if_else(harder_together, "more", "less"),
           holds = if_else(harder_together, harder_together_rest, easier_together_rest),
           n_beyond = n_student_terms * gap_pts / 100) %>%
    arrange(match(side, names(COURSE_PAIRS_SIDES)), desc(abs(n_beyond)), campus, course, other_course)
  # A course that sits alongside several courses on the lists: which, each side.
  beside <- function(courses, on_side) paste(courses[on_side], collapse = ", ")
  recurring <- listed %>%
    group_by(campus, other_course) %>%
    summarize(n_more = sum(side == "more"), courses_more = beside(course, side == "more"),
              n_less = sum(side == "less"), courses_less = beside(course, side == "less"), .groups = "drop") %>%
    filter(n_more + n_less >= COURSE_PAIRS_RECURRING_MIN) %>%
    arrange(desc(n_more + n_less), desc(n_more), campus, other_course)
  summary <- tibble::tibble(side = names(COURSE_PAIRS_SIDES)) %>%
    left_join(listed %>%
                group_by(side) %>%
                summarize(n_pairs = n(), n_hold = sum(holds),
                          n_courses = n_distinct(paste(campus, course)), .groups = "drop"),
              by = "side") %>%
    mutate(across(c(n_pairs, n_hold, n_courses), ~ coalesce(.x, 0L)))
  counts <- screen$meta$counts
  structure(
    list(
      pairs = listed,
      by_term = screen$by_term %>% semi_join(listed, by = c("campus", "course", "other_course")),
      summary = summary,
      recurring = recurring,
      n_pairs_read = nrow(screen$pairs),
      n_by_chance = stats::pnorm(-COURSE_PAIRS_Z_MIN) * nrow(screen$pairs),
      totals = list(
        n_courses = nrow(counts), n_graded = sum(counts$n_graded), n_read = sum(counts$n_read),
        n_first_term = sum(counts$n_first_term), n_continuing = sum(counts$n_continuing),
        n_invalid = sum(counts$n_invalid), n_dfw = sum(counts$n_dfw),
        n_dfw_passed_none = sum(counts$n_dfw_passed_none), n_pairs_small = sum(counts$n_pairs_small)
      ),
      meta = screen$meta
    ),
    class = "course_pairs"
  )
}

# The cone's size options a caller gave, to pass on as given.
.course_pairs_sizes <- function(opt) {
  sizes <- opt[intersect(names(opt), c("min_n", "min_term_n", "min_terms"))]
  sizes[!vapply(sizes, is.null, logical(1))]
}

#' Each student-term's group, one table a way of grouping
#'
#' @param programs `cedar_programs`: `student_id`, `term`, `pell_eligible`,
#'   `first_gen`, `gender`, `ipeds_race`.
#' @return A list named by `COURSE_PAIRS_DIMENSIONS`, each a tibble of
#'   `student_id`, `term` and `group`, one row per student-term with a value
#'   on file (the first on file, for gender and for race and ethnicity).
course_pair_group_tables <- function(programs) {
  missing <- setdiff(c("student_id", "term", "gender", "ipeds_race"), names(programs))
  if (length(missing) > 0L) {
    stop("[course-pairs.R] programs lacks ", paste(missing, collapse = ", "), call. = FALSE)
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

#' One pair, read closer
#'
#' @param attempts,student_terms,applicants As build_course_pairs() takes them.
#' @param group_tables course_pair_group_tables()'s list (or a part of it).
#' @param opt `course` and `other_course` (the pair), `campus` (the one
#'   teaching campus the pair is read on), and the page's `students`,
#'   `term_type` and `data_edges`. The cone's sizes pass through as in
#'   build_course_pairs(); `group_min_n` is the co-takers a group needs for
#'   its rates to be shown (default `COURSE_PAIRS_GROUP_MIN_N`).
#' @return A `course_pair_detail` list. `pair`: the pair's row
#'   (get_course_pair_dfw()'s, with `side`, NA when it is on neither list).
#'   `by_term`: its terms. `groups`: one row per way of grouping
#'   (`dimension`) and `group` with `n_student_terms`, `n_dfw`,
#'   `dfw_with_pct`, `dfw_expected_pct`, `gap_pts` and `shown` (has
#'   `group_min_n` co-takers), largest group first; `no_group`:
#'   per `dimension`, the course's student-terms with nothing on file.
#'   `thirds`: the pair with each third course (`third_course`,
#'   `n_student_terms`, the rates, `gap_pts`, `z`, `side`), most students
#'   first. `meta`: the cone's, for the course alone, and `group_min_n`.
build_course_pair_detail <- function(attempts, student_terms, applicants, group_tables, opt = list()) {
  course <- opt$course
  other <- opt$other_course
  if (length(other) != 1L || is.na(other) || !nzchar(other)) {
    stop("[course-pairs.R] opt$other_course (the course taken alongside) is required.", call. = FALSE)
  }
  if (length(opt$campus) != 1L) {
    stop("[course-pairs.R] a pair is read on one teaching campus (opt$campus).", call. = FALSE)
  }
  unknown <- setdiff(names(group_tables), names(COURSE_PAIRS_DIMENSIONS))
  if (length(unknown) > 0L) {
    stop("[course-pairs.R] group_tables holds ", paste(unknown, collapse = ", "), "; a way of grouping is one of ",
         paste(names(COURSE_PAIRS_DIMENSIONS), collapse = ", "), ".", call. = FALSE)
  }
  group_min_n <- as.integer(opt$group_min_n %||% COURSE_PAIRS_GROUP_MIN_N)
  base <- c(list(course = course, students = opt$students %||% COURSE_PAIRS_OPENING_STUDENTS, campus = opt$campus,
                 term_type = opt$term_type, data_edges = opt$data_edges, z_min = COURSE_PAIRS_Z_MIN),
            .course_pairs_sizes(opt))
  # A reading's own options replace the page's of the same name.
  read <- function(...) get_course_pair_dfw(attempts, student_terms, utils::modifyList(base, list(...)),
                                            applicants = applicants)
  side_of <- function(rows) case_when(rows$harder_together ~ "more", rows$easier_together ~ "less", TRUE ~ NA_character_)

  one <- read()
  pair <- one$pairs %>% filter(other_course == .env$other)
  if (nrow(pair) != 1L) {
    stop("[course-pairs.R] ", course, " is not read with ", other, " on ", opt$campus,
         ": fewer than ", one$meta$min_n, " of its students took both.", call. = FALSE)
  }
  pair$side <- side_of(pair)

  by_group <- lapply(names(group_tables), function(d) {
    # Every group, however small: the page says which are too small to show.
    g <- read(groups = group_tables[[d]], min_n = 1L)
    list(
      rows = g$pairs %>%
        filter(other_course == .env$other) %>%
        transmute(dimension = d, group, n_student_terms, n_dfw, dfw_with_pct, dfw_expected_pct, gap_pts,
                  shown = n_student_terms >= group_min_n) %>%
        arrange(desc(n_student_terms), group),
      no_group = tibble::tibble(dimension = d, n_no_group = sum(g$meta$counts$n_no_group),
                                n_read = sum(g$meta$counts$n_read))
    )
  })
  three <- read(alongside = other)$pairs
  thirds <- three %>%
    transmute(third_course = other_course, n_student_terms, n_terms_read, n_terms_worse, n_terms_better,
              dfw_with_pct, dfw_expected_pct, gap_pts, z, side = side_of(three)) %>%
    arrange(desc(n_student_terms), third_course)

  structure(
    list(
      pair = pair,
      by_term = one$by_term %>% filter(other_course == .env$other),
      groups = bind_rows(lapply(by_group, `[[`, "rows")),
      no_group = bind_rows(lapply(by_group, `[[`, "no_group")),
      thirds = thirds,
      meta = c(one$meta, list(group_min_n = group_min_n))
    ),
    class = "course_pair_detail"
  )
}

# ── The page's scope ──────────────────────────────────────────────────────────

#' The scope the Course Pairs page opens on
#'
#' @param campuses The teaching campuses the page offers.
#' @return list(`students`, `campus`, `term_type`): what its controls open on
#'   and what the startup preload builds.
course_pairs_default_scope <- function(campuses) {
  list(students = COURSE_PAIRS_OPENING_STUDENTS, campus = intersect(CEDAR_CAMPUS_DEFAULT, campuses),
       term_type = DFW_RATES_OPENING_TERM_TYPE)
}

#' One scope of the Course Pairs page, in one form
#'
#' The same campuses picked in another order are one scope, so they share one
#' result.
#'
#' @param students One of `COURSE_PAIRS_STUDENTS`.
#' @param campus Teaching campus codes; NULL or empty for every campus.
#' @param term_type One term type.
#' @return list(`students`, `campus` (character, or NULL), `term_type`).
course_pairs_page_scope <- function(students, campus = NULL, term_type) {
  students <- as.character(students)
  if (length(students) != 1L || !students %in% COURSE_PAIRS_STUDENTS) {
    stop("[course-pairs.R] The Course Pairs page reads one group of students: ",
         paste(COURSE_PAIRS_STUDENTS, collapse = ", "), ".", call. = FALSE)
  }
  term_type <- as.character(term_type)
  if (length(term_type) != 1L || is.na(term_type) || !nzchar(term_type)) {
    stop("[course-pairs.R] The Course Pairs page takes one term type.", call. = FALSE)
  }
  campus <- sort(unique(as.character(campus)))
  list(students = students, campus = if (length(campus) > 0L) campus else NULL, term_type = term_type)
}

#' The options the Course Pairs page builds a scope under
#'
#' @param scope [course_pairs_page_scope()].
#' @param edges The data edges.
#' @return The `opt` [build_course_pairs()] takes.
course_pairs_page_opt <- function(scope, edges) {
  list(students = scope$students, campus = scope$campus, term_type = scope$term_type, data_edges = edges)
}

# ── Text preview ──────────────────────────────────────────────────────────────

.course_pairs_pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
.course_pairs_n <- function(n, word) paste0(fmt_count(n), " ", word, if (n != 1L) "s")

# One pair in one line: its rates, its size, and how much of it is students
# who passed nothing.
.course_pairs_line <- function(r) {
  held <- if (r$side == "more") r$n_terms_worse else r$n_terms_better
  paste0("  ", r$course, " with ", r$other_course, " (", r$campus, "): ", .course_pairs_pct(r$dfw_with_pct),
         " against ", .course_pairs_pct(r$dfw_expected_pct), " expected, ", fmt_points(r$gap_pts), "; ",
         fmt_count(r$n_student_terms), " took both; ", if (r$side == "more") "higher" else "lower", " in ", held, " of ",
         r$n_terms_read, " terms; ", .course_pairs_pct(r$passed_none_pct),
         " of its DFW grades from students who passed nothing; without them ", fmt_points(r$gap_rest_pts),
         if (isTRUE(r$holds)) " (still listed)" else " (no longer listed)")
}

#' The Course Pairs payload as text
#'
#' @param payload build_course_pairs() output.
#' @param n The pairs to list on each side.
#' @return One character string.
format_course_pairs <- function(payload, n = 10L) {
  facts <- describe_course_pairs_scope(payload)
  t <- payload$totals
  lines <- c(
    paste0("Course Pairs: ", paste(names(facts), facts, sep = ": ", collapse = "; ")),
    paste0("Pairs read: ", fmt_count(payload$n_pairs_read), ". By chance alone about ",
           fmt_count(payload$n_by_chance), " would be listed on each side."),
    paste0("DFW grades read: ", fmt_count(t$n_dfw), "; from students who passed nothing that term: ",
           fmt_count(t$n_dfw_passed_none), " (", .course_pairs_pct(course_pairs_passed_none_pct(payload)), ").")
  )
  for (side in names(COURSE_PAIRS_SIDES)) {
    s <- payload$summary[payload$summary$side == side, ]
    rows <- payload$pairs[payload$pairs$side == side, , drop = FALSE]
    lines <- c(lines, paste0(COURSE_PAIRS_SIDES[[side]], ": ", .course_pairs_n(s$n_pairs, "pair"), " over ",
                             .course_pairs_n(s$n_courses, "course"), "; ", fmt_count(s$n_hold),
                             " still listed with students who passed nothing set aside."))
    for (i in seq_len(min(n, nrow(rows)))) lines <- c(lines, .course_pairs_line(rows[i, ]))
    if (nrow(rows) > n) lines <- c(lines, paste0("  … and ", fmt_count(nrow(rows) - n), " more."))
  }
  paste(lines, collapse = "\n")
}

#' One pair's closer reading as text
#'
#' @param detail build_course_pair_detail() output.
#' @return One character string.
format_course_pair_detail <- function(detail) {
  p <- detail$pair
  lines <- c(
    paste0(p$course, " with ", p$other_course, " (", p$campus, "): ",
           if (is.na(p$side)) "on neither list" else COURSE_PAIRS_SIDES[[p$side]], "."),
    paste0("  ", .course_pairs_pct(p$dfw_with_pct), " against ", .course_pairs_pct(p$dfw_expected_pct), " expected, ",
           fmt_points(p$gap_pts), "; ", fmt_count(p$n_student_terms), " took both."),
    "Term by term:"
  )
  for (i in seq_len(nrow(detail$by_term))) {
    r <- detail$by_term[i, ]
    lines <- c(lines, paste0("  ", fmt_term(r$term), ": ", .course_pairs_pct(r$dfw_with_pct), " against ",
                             .course_pairs_pct(r$dfw_expected_pct), " expected; ", fmt_count(r$n_student_terms),
                             " took both", if (!r$read) " (too few to count as a term)"))
  }
  for (d in unique(detail$groups$dimension)) {
    none <- detail$no_group[detail$no_group$dimension == d, ]
    lines <- c(lines, paste0(COURSE_PAIRS_DIMENSIONS[[d]], " (nothing on file for ", fmt_count(none$n_no_group), " of ",
                             fmt_count(none$n_no_group + none$n_read), " of the course's students):"))
    rows <- detail$groups[detail$groups$dimension == d, , drop = FALSE]
    for (i in seq_len(nrow(rows))) {
      r <- rows[i, ]
      lines <- c(lines, if (r$shown) {
        paste0("  ", r$group, ": ", .course_pairs_pct(r$dfw_with_pct), " against ", .course_pairs_pct(r$dfw_expected_pct),
               " expected, ", fmt_points(r$gap_pts), "; ", fmt_count(r$n_student_terms), " took both")
      } else {
        paste0("  ", r$group, ": fewer than ", detail$meta$group_min_n, " took both")
      })
    }
  }
  lines <- c(lines, "With a third course:")
  if (nrow(detail$thirds) == 0L) lines <- c(lines, "  no third course was taken by enough of them.")
  for (i in seq_len(nrow(detail$thirds))) {
    r <- detail$thirds[i, ]
    lines <- c(lines, paste0("  and ", r$third_course, ": ", .course_pairs_pct(r$dfw_with_pct), " against ",
                             .course_pairs_pct(r$dfw_expected_pct), " expected, ", fmt_points(r$gap_pts), "; ",
                             fmt_count(r$n_student_terms), " took all three"))
  }
  paste(lines, collapse = "\n")
}
