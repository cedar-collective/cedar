# college-page.R — one college at a glance: its students and its courses
#
# The College page shows one college's own trend from each Bird's Eye page, a
# small chart each, every one linking to the page it comes from. It sets the
# college beside its own past only: what matters at a glance is which way each
# line is going, which the line shows, not where the college stands against
# another.
#
# "The college" is two things, kept apart in this payload and on the page:
#
#   students  the students whose major is in the college (a program's unit):
#             how many there are (Headcount, first majors) and how many of its
#             first-time students came back after their 1st, 2nd, 3rd and 5th
#             semesters (Retention's semester lines).
#   courses   the courses the college teaches (a subject's unit, `college` on
#             the course-terms and attempts): its students at census
#             (get_census_enrollment()), those in its Gen Ed courses, an area a
#             line, DFW grades in its lower-division courses (DFW Rates) and
#             how its lower-division sections are delivered (Course Formats).
#
# Every part is a trend: a figure is shown only beside its line, so the page
# holds nothing read as one span of terms. Graduation's students who left
# without a degree are read that way (who can be placed by their credits
# shifts from term to term) and are left to Graduation, which the page links
# to.
#
# Little is counted here. Each line is read from the result its own page
# builds, at the scope that page opens on: Headcount's count for the college
# (get_headcount()), Retention's college semester lines, a fall's and a
# spring's (build_retention_dashboard()'s `college_stages`), DFW
# Rates' by_college line (build_dfw_dashboard()), Course Formats' where-taught
# series (course_format_college_series()) and the census series, the college's
# Gen Ed courses' among them (college_gen_ed_census()). This file
# picks out the college's lines, adds up Headcount's rows by degree, names the
# trends of the counts and shapes each for display. The figures are rounded
# once, in the display shapers and the text preview.
#
#   college_page_choices()            the colleges the page offers
#   college_page_program_campuses()   Headcount's spelling of the page's campuses
#   college_gen_ed_census()           its Gen Ed courses at census, an area a line
#   build_college_page()              the payload
#   college_line_absent()             why a part has no line, if it has none
#   college_line_table()              one part's terms, a column group a line
#   college_line_takeaway()           one part's one figure, for the card beside
#                                     its chart
#   college_line_latest()             one part's latest term, a line each, with
#                                     where the line started (the text preview)
#   prepare_college_line_plot_data(), plotted by plot_rate_lines()
#   college_page_method_notes()       how each part is counted
#   format_college_page()             the text preview

# Each part's words: its kind (a count or a rate), the axis title, what one of
# its counts is and of what (a table's column names), and which section it is
# in. The order is the page's.
# `card` is what the part's one figure counts, in a few words
# (college_line_takeaway()): a count part's lines added together; a rate
# part's first line, which the words name where the part has several.
COLLEGE_PAGE_PARTS <- list(
  majors = list(section = "students", kind = "count", y_title = "Students", value = "Students",
                card = "Students with a major in it"),
  returning = list(section = "students", kind = "rate", y_title = "Came back the next term",
                   k = "Came back", n = "Could be followed", of = "students who could be followed",
                   card = function(line) paste("Came back after their", line)),
  enrollment = list(section = "courses", kind = "count", y_title = "Students at census", value = "At census",
                    card = "Registrations at census"),
  gen_ed = list(section = "courses", kind = "count", y_title = "Students at census", value = "At census",
                card = "Gen Ed registrations at census"),
  dfw = list(section = "courses", kind = "rate", y_title = "DFW rate", k = "DFW grades", n = "Attempts",
             of = "attempts", card = "Ended in a D, F or W"),
  online = list(section = "courses", kind = "rate", y_title = "Share of attempts", k = "Attempts", n = "Of all",
                of = "lower-division attempts", card = function(line) line)
)

# The semesters the college's return is read after, and the term type each
# is read in: a first-time student who started in a fall is in their 1st, 3rd
# and 5th semesters in a fall and their 2nd in a spring. Each line is one term
# type, so its trend compares like terms.
COLLEGE_PAGE_SEMESTERS <- tibble::tibble(stage = c(1L, 2L, 3L, 5L),
                                         term_type = c("fall", "spring", "fall", "fall"),
                                         line = c("1st semester", "2nd semester", "3rd semester", "5th semester"))

# A course level's name on a line.
COLLEGE_PAGE_COURSE_LEVELS <- c(lower = "Lower division", upper = "Upper division", grad = "Graduate")

#' The colleges the College page offers
#'
#' Every college in the mapping files that has a student-term's primary major
#' in it or teaches a course attempt, by name.
#'
#' @param dims `cedar_dims`, with `colleges`.
#' @param student_terms `cedar_student_terms`, with `primary_college_code`.
#' @param attempts `cedar_attempts`, with `college`.
#' @return A named character vector: college codes, named "Name (CODE)",
#'   sorted by name.
college_page_choices <- function(dims, student_terms, attempts) {
  if (!"primary_college_code" %in% names(student_terms)) {
    stop("[college-page.R] student_terms lacks primary_college_code.", call. = FALSE)
  }
  if (!"college" %in% names(attempts)) stop("[college-page.R] attempts lacks college.", call. = FALSE)
  names_of <- college_code_names(dims)
  codes <- union(unique(student_terms$primary_college_code), unique(attempts$college))
  codes <- intersect(names(names_of), codes)
  codes <- codes[order(names_of[codes])]
  stats::setNames(codes, paste0(names_of[codes], " (", codes, ")"))
}

#' The program table's own spellings of some campuses
#'
#' Headcount reads a student's home campus as the declarations spell it
#' ("Albuquerque/Main"), where every other table codes it (ABQ); campuses.csv's
#' `source_names` says which is which (cedar_campus_code_from_source()).
#'
#' @param program_campuses `cedar_programs$student_campus`.
#' @param codes Campus codes.
#' @return The spellings in `program_campuses` that name one of `codes`.
college_page_program_campuses <- function(program_campuses, codes) {
  values <- unique(program_campuses[!is.na(program_campuses)])
  values[cedar_campus_code_from_source(values) %in% codes]
}

#' One college at a glance
#'
#' @param college A college code in `dims$colleges`.
#' @param dims `cedar_dims`.
#' @param majors get_headcount() for the college, grouped by `term`,
#'   `student_level` and `program_type` (`$data`).
#' @param retention build_retention_dashboard() at the scope Retention opens
#'   on, for fall and for spring terms, with `programs` (its semester lines):
#'   list(`fall`, `spring`).
#' @param enrollment get_census_enrollment() for the college's courses, a
#'   line a course level.
#' @param gen_ed college_gen_ed_census() for the college's courses.
#' @param dfw build_dfw_dashboard() at the scope DFW Rates opens on.
#' @param formats build_course_formats() at the scope Course Formats opens on.
#' @param opt `term_type` (the majors' terms, one), `edge` (the last term
#'   counted for the majors: the last settled term) and `campus` (the majors'
#'   home campuses, for the method).
#' @return A `college_page`: `college`, `college_name`, `students` (`majors`,
#'   `returning`: lines), `courses`
#'   (`enrollment`, `gen_ed`, `dfw`, `online`: lines) and `scopes` (each part's scope,
#'   for its method). A line is `series` (one row per line and term: `line`,
#'   `term`, `value` (a count, or a rate in percent), `k`, `n` (NA on a
#'   count)), `trend` (one row per line: `direction`), `lines` (the lines in
#'   drawing order) and `absent` (why the college has no line, or NA).
build_college_page <- function(college, dims, majors, retention, enrollment, gen_ed, dfw, formats, opt) {
  names_of <- college_code_names(dims)
  if (length(college) != 1L || is.na(college) || !college %in% names(names_of)) {
    stop("[college-page.R] '", paste(college, collapse = ", "), "' is not a college in the mapping files.",
         call. = FALSE)
  }
  for (key in c("term_type", "edge")) {
    if (length(opt[[key]]) != 1L || is.na(opt[[key]])) stop("[college-page.R] opt$", key, " is required.", call. = FALSE)
  }
  structure(list(
    college = college, college_name = unname(names_of[[college]]),
    students = list(majors = .college_majors_line(majors, opt$term_type, opt$edge),
                    returning = .college_return_line(retention, college)),
    courses = list(enrollment = .college_enrollment_line(enrollment),
                   gen_ed = .college_gen_ed_line(gen_ed),
                   dfw = .college_dfw_line(dfw, college),
                   online = .college_online_line(formats, college)),
    scopes = list(majors = list(term_type = opt$term_type, edge = opt$edge, campus = opt$campus),
                  retention = retention$fall$meta,
                  enrollment = enrollment$meta,
                  gen_ed = gen_ed$meta,
                  dfw = c(dfw$meta, list(min_term_n = dfw$overall$meta$min_term_n)),
                  formats = formats$meta)
  ), class = "college_page")
}

# One line from its rows (`line`, `term`, `value`, `k`, `n`) and trends
# (`line`, `direction`), the lines in the order given.
.college_line <- function(rows, trend, lines, absent) {
  rows <- tibble::tibble(line = as.character(rows$line), term = as.integer(rows$term),
                         value = as.numeric(rows$value), k = as.integer(rows$k), n = as.integer(rows$n))
  lines <- intersect(lines, unique(rows$line))
  trend <- tibble::tibble(line = as.character(trend$line), direction = as.character(trend$direction))
  list(series = rows[order(match(rows$line, lines), rows$term), , drop = FALSE],
       trend = trend[trend$line %in% lines, , drop = FALSE], lines = lines,
       absent = if (nrow(rows) == 0L) absent else NA_character_)
}

# A count's trend, a line each: compute_rate_trend() with a counting error.
.college_count_trend <- function(rows) {
  rows <- rows[!is.na(rows$value) & rows$value > 0, , drop = FALSE]
  if (nrow(rows) == 0L) return(tibble::tibble(line = character(), direction = character()))
  compute_rate_trend(tibble::tibble(line = rows$line, term = rows$term, value = rows$value, se = sqrt(rows$value)),
                     group_cols = "line") %>%
    dplyr::select(line, direction)
}

# Headcount's first majors in the college, a line a student level: its rows
# for the program type "Major", added up across the degrees Headcount splits
# them by (a student has one first major a term), in the term type and
# through the edge given.
.college_majors_line <- function(majors, term_type, edge) {
  need <- c("term", "student_level", "program_type", "student_count")
  missing <- setdiff(need, names(majors$data))
  if (length(missing)) {
    stop("[college-page.R] majors$data lacks ", paste(missing, collapse = ", "), ": pass get_headcount() grouped ",
         "by term, student_level and program_type.", call. = FALSE)
  }
  d <- add_term_type_col(majors$data, "term")
  d <- d[d$program_type %in% "Major" & d$term <= edge & d$term_type %in% term_type, , drop = FALSE]
  rows <- d %>%
    dplyr::group_by(line = as.character(student_level), term) %>%
    dplyr::summarize(value = sum(student_count), .groups = "drop") %>%
    dplyr::mutate(k = NA_integer_, n = NA_integer_)
  # The largest level first, by its students over every term read.
  order <- rows %>%
    dplyr::group_by(line) %>%
    dplyr::summarize(total = sum(value), .groups = "drop") %>%
    dplyr::arrange(dplyr::desc(total), line)
  .college_line(rows, .college_count_trend(rows), order$line,
                absent = "No student had a first major in the college in these terms.")
}

# Retention's semester lines for the college: its first-time students after
# their 1st, 2nd, 3rd and 5th semesters, each from the payload of the term type
# that semester is read in.
.college_return_line <- function(retention, code) {
  if (!is.list(retention) || !all(c("fall", "spring") %in% names(retention))) {
    stop("[college-page.R] retention must be list(fall, spring) of build_retention_dashboard() output.", call. = FALSE)
  }
  for (type in c("fall", "spring")) {
    r <- retention[[type]]
    if (!inherits(r, "retention_dashboard")) {
      stop("[college-page.R] retention$", type, " must be build_retention_dashboard() output.", call. = FALSE)
    }
    if (!identical(r$meta$term_type, type)) {
      stop("[college-page.R] retention$", type, " reads ", r$meta$term_type, " terms.", call. = FALSE)
    }
  }
  same <- vapply(c("student_level", "campus", "min_n", "edge"), function(k) {
    identical(retention$fall$meta[[k]], retention$spring$meta[[k]])
  }, logical(1))
  if (!all(same)) {
    stop("[college-page.R] the fall and spring retention payloads differ in ", paste(names(same)[!same], collapse = ", "),
         ": one scope is read in both.", call. = FALSE)
  }
  # A scope with no return to read has no semester lines; one built without
  # the declarations cannot have them.
  stages <- lapply(c(fall = "fall", spring = "spring"), function(type) {
    r <- retention[[type]]
    if (nrow(r$series) > 0L && is.null(r$college_stages)) {
      stop("[college-page.R] retention$", type, " has no college_stages: build it with programs.", call. = FALSE)
    }
    r$college_stages
  })
  rows <- list()
  trend <- list()
  for (i in seq_len(nrow(COLLEGE_PAGE_SEMESTERS))) {
    want <- COLLEGE_PAGE_SEMESTERS[i, ]
    cs <- stages[[want$term_type]]
    if (is.null(cs)) next
    hit <- cs$series$college %in% code & cs$series$entry_type %in% "first_time" & cs$series$stage == want$stage
    s <- cs$series[hit, , drop = FALSE]
    rows[[i]] <- tibble::tibble(line = rep(want$line, nrow(s)), term = s$term, value = s$return_pct,
                                k = s$n_returned, n = s$n_observable)
    t <- cs$trend[cs$trend$college %in% code & cs$trend$entry_type %in% "first_time" & cs$trend$stage == want$stage, ,
                  drop = FALSE]
    if (nrow(t) == 1L) trend[[i]] <- tibble::tibble(line = want$line, direction = t$direction)
  }
  rows <- dplyr::bind_rows(tibble::tibble(line = character(), term = integer(), value = numeric(), k = integer(),
                                          n = integer()), rows)
  trend <- dplyr::bind_rows(tibble::tibble(line = character(), direction = character()), trend)
  .college_line(rows, trend, COLLEGE_PAGE_SEMESTERS$line,
                absent = paste0("No semester had ", fmt_count(retention$fall$meta$min_n), " first-time students in ",
                                "its majors who could be followed in the latest term, so it has no line here."))
}

# DFW Rates' line for the college (by_college), over the terms it draws.
.college_dfw_line <- function(dfw, code) {
  if (!inherits(dfw, "dfw_dashboard")) {
    stop("[college-page.R] dfw must be build_dfw_dashboard() output.", call. = FALSE)
  }
  missing <- setdiff(c("college", "term", "n_dfw", "n_attempts", "dfw_pct", "in_trend"), names(dfw$by_college$terms))
  if (length(missing)) {
    stop("[college-page.R] dfw$by_college$terms lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  label <- "DFW rate"
  ct <- dfw$by_college$terms
  ct <- ct[ct$college %in% code & ct$in_trend, , drop = FALSE]
  tr <- dfw$by_college$trend[dfw$by_college$trend$college %in% code, , drop = FALSE]
  .college_line(tibble::tibble(line = rep(label, nrow(ct)), term = ct$term, value = ct$dfw_pct, k = ct$n_dfw,
                               n = ct$n_attempts),
                tibble::tibble(line = label, direction = if (nrow(tr) == 1L) tr$direction else NA_character_),
                label,
                absent = paste0("No term has ", fmt_count(dfw$overall$meta$min_term_n), " lower-division attempts ",
                                "in its courses, so it has no line here."))
}

# The census series, a line a course level.
.college_enrollment_line <- function(enrollment) {
  need <- c("level", "term", "census_enrl")
  missing <- setdiff(need, names(enrollment$series))
  if (length(missing)) {
    stop("[college-page.R] enrollment$series lacks ", paste(missing, collapse = ", "),
         ": pass get_census_enrollment() grouped by level.", call. = FALSE)
  }
  s <- enrollment$series[!is.na(enrollment$series$census_enrl), , drop = FALSE]
  name <- function(level) unname(ifelse(level %in% names(COLLEGE_PAGE_COURSE_LEVELS),
                                        COLLEGE_PAGE_COURSE_LEVELS[as.character(level)], as.character(level)))
  rows <- tibble::tibble(line = name(s$level), term = s$term, value = s$census_enrl, k = NA_integer_,
                         n = NA_integer_)
  .college_line(rows, tibble::tibble(line = name(enrollment$trend$level), direction = enrollment$trend$direction),
                unname(COLLEGE_PAGE_COURSE_LEVELS),
                absent = "The college's courses had no student on the class list at census in these terms.")
}

#' The college's Gen Ed courses at census, an area a line
#'
#' get_census_enrollment() over the college's courses that are on the
#' institution's Gen Ed list, grouped by their area. The list's codes are read
#' as course ids (describe_courses()), so a renamed course keeps its area, and
#' a course listed under two areas counts under the first.
#'
#' @param course_terms `cedar_course_terms`.
#' @param courses,course_codes The course dimension, `cedar_courses` and
#'   `cedar_course_codes`.
#' @param opt get_census_enrollment()'s options (`data_edges`, `term_type`,
#'   `course_college`, `course_campus`, ...), without `group_cols` or
#'   `course_groups`.
#' @return get_census_enrollment()'s result, grouped by `gen_ed_area`.
college_gen_ed_census <- function(course_terms, courses, course_codes, opt = list()) {
  if (!is.null(opt$group_cols) || !is.null(opt$course_groups)) {
    stop("[college-page.R] college_gen_ed_census() groups by Gen Ed area itself.", call. = FALSE)
  }
  areas <- describe_courses(unique(course_terms$subject_course), courses, course_codes)
  areas <- areas[!is.na(areas$gen_ed_area), c("subject_course", "gen_ed_area"), drop = FALSE]
  get_census_enrollment(course_terms, c(opt, list(course_groups = areas, group_cols = "gen_ed_area")))
}

# The college's Gen Ed courses at census, a line an area, in the areas' order.
.college_gen_ed_line <- function(gen_ed) {
  need <- c("gen_ed_area", "term", "census_enrl")
  missing <- setdiff(need, names(gen_ed$series))
  if (length(missing)) {
    stop("[college-page.R] gen_ed$series lacks ", paste(missing, collapse = ", "),
         ": pass college_gen_ed_census().", call. = FALSE)
  }
  s <- gen_ed$series[!is.na(gen_ed$series$census_enrl), , drop = FALSE]
  rows <- tibble::tibble(line = s$gen_ed_area, term = s$term, value = s$census_enrl, k = NA_integer_, n = NA_integer_)
  .college_line(rows, tibble::tibble(line = gen_ed$trend$gen_ed_area, direction = gen_ed$trend$direction),
                unique(CEDAR_GEN_ED_COURSES$area_label),
                absent = "None of the college's courses is on the Gen Ed list, or none had a student at census.")
}

# Course Formats' delivery, for the college: each delivery's part of its
# lower-division attempts.
.college_online_line <- function(formats, code) {
  s <- course_format_college_series(formats, "delivery", code)
  col <- s$col
  .college_line(tibble::tibble(line = as.character(s$series[[col]]), term = s$series$term, value = s$series$pct,
                               k = s$series$k, n = s$series$n),
                tibble::tibble(line = as.character(s$trend[[col]]), direction = s$trend$direction),
                levels(droplevels(factor(s$series[[col]]))),
                absent = paste0("No term has ", fmt_count(s$min_term_n), " lower-division attempts in its courses, ",
                                "so it has no line here."))
}

# ── Display shapers ──────────────────────────────────────────────────────────

.college_page_check <- function(page) {
  if (!inherits(page, "college_page")) {
    stop("[college-page.R] expected build_college_page() output.", call. = FALSE)
  }
}

.college_page_line <- function(page, part) {
  .college_page_check(page)
  if (!part %in% names(COLLEGE_PAGE_PARTS)) stop("[college-page.R] no line named '", part, "'.", call. = FALSE)
  page[[COLLEGE_PAGE_PARTS[[part]]$section]][[part]]
}

#' Why a part has no line for the college
#'
#' @return The reason in words, or NA when the part has a line.
college_line_absent <- function(page, part) .college_page_line(page, part)$absent

#' One part's terms, a column group a line
#'
#' @param page `build_college_page()` output.
#' @param part A name of `COLLEGE_PAGE_PARTS` with a line.
#' @return list(`rows`: one row per term any line is read, newest first:
#'   `term` and, for each line (`l1`, `l2`, ...), `<key>_value` (a count, or
#'   a rate in percent) and on a rate `<key>_k` and `<key>_n`; NA where the
#'   line has no term; `lines`: the keys, named by line).
college_line_table <- function(page, part) {
  shown <- .college_page_line(page, part)
  rate <- COLLEGE_PAGE_PARTS[[part]]$kind == "rate"
  keys <- stats::setNames(sprintf("l%d", seq_along(shown$lines)), shown$lines)
  rows <- tibble::tibble(term = sort(unique(shown$series$term), decreasing = TRUE))
  for (l in shown$lines) {
    one <- shown$series[shown$series$line == l, c("term", "value", "k", "n"), drop = FALSE]
    if (!rate) one <- one[c("term", "value")]
    names(one)[-1] <- paste0(keys[[l]], "_", names(one)[-1])
    rows <- dplyr::left_join(rows, one, by = "term", relationship = "one-to-one")
  }
  list(rows = rows, lines = keys)
}

#' One part's one figure, for the card beside its chart
#'
#' A count part (majors, students at census) is its lines added together in
#' the latest term any has, a part a line where they are few. A rate part is
#' its first line's latest term with the count behind it: the 1st semester's
#' return, the DFW rate, the first way of teaching drawn.
#'
#' @return rate_lines_takeaway()'s list (features/dfw-dashboard-view.R), or
#'   NULL when the part has no line.
college_line_takeaway <- function(page, part) {
  shown <- .college_page_line(page, part)
  words <- COLLEGE_PAGE_PARTS[[part]]
  rate <- words$kind == "rate"
  s <- shown$series
  s$direction <- shown$trend$direction[match(s$line, shown$trend$line)]
  s$line <- factor(s$line, levels = shown$lines)
  rate_lines_takeaway(s, if (rate) "figure" else "total", reading = words$card, of = if (rate) words$of,
                      y = "value", percent = rate)
}

#' One part's latest term, a line each
#'
#' Each line's latest figure with where the line started in the terms drawn
#' and its trend, for the text preview (the page's card is
#' college_line_takeaway()).
#'
#' @return One row per line, in drawing order: `line`, `term` (the line's
#'   latest), `value`, `k`, `n`, `direction`, `first_term` and `first_value`
#'   (the line's earliest term drawn and its value) and `series` (the line's
#'   place in the drawing order, the colour plot_rate_lines() gives it).
college_line_latest <- function(page, part) {
  shown <- .college_page_line(page, part)
  s <- shown$series
  s$direction <- shown$trend$direction[match(s$line, shown$trend$line)]
  s$line <- factor(s$line, levels = shown$lines)
  rate_lines_latest(s, "value")
}

#' A part's lines, for plot_rate_lines()
#'
#' @return plot_rate_lines()'s rows: `line` (in drawing order), `direction`,
#'   `term`, `term_label`, `value`, `everyone` (FALSE: no line is a
#'   reference) and `hover`.
prepare_college_line_plot_data <- function(page, part) {
  shown <- .college_page_line(page, part)
  words <- COLLEGE_PAGE_PARTS[[part]]
  s <- shown$series
  figure <- if (words$kind == "rate") {
    paste0(sprintf("%.1f%%", s$value), ": ", fmt_count(s$k), " of ", fmt_count(s$n), " ", words$of)
  } else fmt_count(s$value)
  rows <- tibble::tibble(
    line = factor(s$line, levels = shown$lines),
    direction = shown$trend$direction[match(s$line, shown$trend$line)],
    term = s$term, term_label = term_axis_factor(s$term), value = s$value, everyone = FALSE,
    hover = paste0(s$line, ", ", fmt_term(s$term), "<br>", figure))
  rows[order(rows$line, rows$term), , drop = FALSE]
}

#' How each part of the page is counted
#'
#' @param part A name of `COLLEGE_PAGE_PARTS`.
#' @return The parts of the dialog, for cedar_method_notes().
college_page_method_notes <- function(page, part) {
  .college_page_check(page)
  s <- page$scopes
  complete <- function(scope) paste0("The latest term shown is ", fmt_term(scope$edge), ", the last one with complete registration records.")
  at <- function(campus) paste0("at teaching campus", if (length(campus) > 1L) "es", " ", paste(campus, collapse = " and "))
  census <- "We count each student at census, the 15th day of class. That includes students who withdrew later. A student in two of the college's courses counts twice."
  switch(part,
    majors = list(
      start = paste0("We start with the students enrolled in each ", .college_term_type_words(s$majors$term_type), " term, ",
                     .college_campus_words(s$majors$campus, "home campus"), "."),
      count = "We count a student in this college if their first major that term belongs to it. A second major, minor or concentration in another college does not move them. There is one line for each student level. Headcount counts the same way.",
      current = complete(s$majors),
      statistics = "college#students"),
    returning = list(
      start = paste0("We start with first-time students whose first major was in this college that term: ",
                     .college_level_words(s$retention$student_level), ", ", .college_campus_words(s$retention$campus, "home campus"), "."),
      count = c(
        "Each line is one semester, counted from when the student started here. We work out the share who were enrolled in the next fall or spring. Retention counts the same way.",
        "Students who started in a fall are in their 1st, 3rd and 5th semesters in later falls, and their 2nd in a spring. So the 2nd semester is shown for springs and the others for falls."),
      left_out = c(
        "Transfer students, and students who finished a degree that term.",
        paste0("A term needs at least ", fmt_count(s$retention$min_n), " students to have a point. A line is drawn only if it has a point for the latest term.")),
      current = complete(s$retention),
      statistics = "retention#coming-back"),
    enrollment = list(
      start = paste0("We start with the registrations in this college's courses each ", .college_term_type_words(s$enrollment$term_type), " term, ",
                     at(s$enrollment$campus), ". A course belongs to the college that its subject belongs to, whoever takes it."),
      count = c(census, "There is one line for each course level. In a class listed under more than one code, each student is counted under the code they registered for."),
      current = complete(s$enrollment),
      statistics = "college#courses"),
    gen_ed = list(
      start = paste0("We start with the registrations in this college's General Education courses each ", .college_term_type_words(s$gen_ed$term_type),
                     " term, ", at(s$gen_ed$campus), ". A course counts if it is on the university's current Gen Ed list."),
      count = c(census, "There is one line for each Gen Ed area. A course listed in two areas counts in the first."),
      caution = "We use today's Gen Ed list for every term, so a course that was added or removed since is counted as it is now.",
      current = complete(s$gen_ed),
      statistics = "college#courses"),
    dfw = list(
      start = paste0("We start with the grades and late withdrawals in the college's lower-division courses each ", .college_term_type_words(s$dfw$term_type),
                     " term, ", .college_campus_words(s$dfw$campus, "teaching campus"), ", whoever takes them. Each one is an attempt."),
      count = c("The DFW rate is the share of attempts that ended in a DFW. The DFW Rates page counts the same way.", METHOD_DFW_WORDS),
      left_out = paste0("A term needs at least ", fmt_count(s$dfw$min_term_n), " attempts to have a point."),
      current = paste0("Grades are in through ", fmt_term(s$dfw$graded_edge), "."),
      statistics = "dfw-rates#rate"),
    online = list(
      start = paste0("We start with the grades and late withdrawals in the college's lower-division courses each ", .college_term_type_words(s$formats$term_type),
                     " term, ", .college_campus_words(s$formats$campus, "teaching campus"), ". Each one is an attempt."),
      count = "We divide the attempts by how the section was delivered, using the class schedule. Each line is one way of teaching, as a share of all the attempts that term. The Course Formats page counts the same way.",
      left_out = paste0("A term needs at least ", fmt_count(s$formats$min_term_n), " attempts to have a point."),
      current = paste0("Grades are in through ", fmt_term(s$formats$graded_edge), "."),
      statistics = "course-formats#share"),
    stop("[college-page.R] no part named '", part, "'.", call. = FALSE))
}

.college_term_type_words <- function(term_type) {
  if (length(term_type) == 0L) return("all")
  paste(tolower(term_type), collapse = " and ")
}

.college_campus_words <- function(campus, kind) {
  if (length(campus) == 0L) return(paste0("every ", kind))
  paste0(kind, if (length(campus) > 1L) "es", " ", paste(campus, collapse = " and "))
}

.college_level_words <- function(level) {
  if (length(level) == 0L) return("every level")
  words <- CEDAR_STUDENT_LEVEL_LABELS[level]
  paste(tolower(ifelse(is.na(words), level, words)), collapse = " and ")
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The College page as text
#'
#' @return A character vector, one line each.
format_college_page <- function(page) {
  .college_page_check(page)
  figure <- function(part, value, k, n) {
    if (COLLEGE_PAGE_PARTS[[part]]$kind == "rate") {
      paste0(sprintf("%.1f%%", value), " (", fmt_count(k), " of ", fmt_count(n), ")")
    } else fmt_count(value)
  }
  part_text <- function(part, title) {
    shown <- .college_page_line(page, part)
    if (!is.na(shown$absent)) return(c(paste0(" ", title), paste0("  ", shown$absent)))
    latest <- college_line_latest(page, part)
    rate <- COLLEGE_PAGE_PARTS[[part]]$kind == "rate"
    card <- college_line_takeaway(page, part)
    from <- ifelse(latest$first_term == latest$term, "",
                   paste0(", from ", if (rate) sprintf("%.1f%%", latest$first_value) else fmt_count(latest$first_value),
                          " in ", vapply(latest$first_term, fmt_term, character(1))))
    c(paste0(" ", title),
      # The page's card, then the lines the chart draws.
      paste0("  Card: ", fmt_term(card$term), " ", card$figure, ", ", card$reading,
             if (!is.null(card$parts)) paste0(" (", paste(card$parts$value, card$parts$label, collapse = "; "), ")")),
      paste0("  ", latest$line, ": ", vapply(latest$term, fmt_term, character(1)), " ",
             mapply(function(v, k, n) figure(part, v, k, n), latest$value, latest$k, latest$n), from, "; ",
             ifelse(is.na(latest$direction), "trend not read", unname(CEDAR_TREND_WORDS[latest$direction])),
             " (", vapply(latest$line, function(l) {
               n <- sum(shown$series$line == l)
               paste0(n, if (n == 1L) " term" else " terms")
             }, character(1)), ")"))
  }
  c(paste0("College: ", page$college_name, " (", page$college, ")"),
    "Students in its majors",
    part_text("majors", "Majors"),
    part_text("returning", "Coming back the next term, first-time students"),
    "Courses it teaches",
    part_text("enrollment", "Students at census"),
    part_text("gen_ed", "Students at census in its Gen Ed courses"),
    part_text("dfw", "DFW grades in lower-division courses"),
    part_text("online", "How its lower-division sections are delivered"))
}
