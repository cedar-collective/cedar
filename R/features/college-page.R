# college-page.R — one college at a glance: its students and its courses
#
# The College page shows one college's own trend from each Bird's Eye page, a
# small chart each, every one linking to the page it comes from. It sets the
# college beside its own past only: what matters at a glance is which way each
# line is going (its trend, named in the legend), not where the college stands
# against another.
#
# "The college" is two things, kept apart in this payload and on the page:
#
#   students  the students whose major is in the college (a program's unit):
#             how many there are (Headcount, first majors), how many came back
#             the next term (Retention) and those who left without a degree,
#             by the credits they had (Graduation).
#   courses   the courses the college teaches (a subject's unit, `college` on
#             the course-terms and attempts): its students at census
#             (get_census_enrollment()), DFW grades in its lower-division
#             courses (DFW Rates) and how its lower-division sections are
#             delivered (Course Formats).
#
# Little is counted here. Each line is read from the result its own page
# builds, at the scope that page opens on: Headcount's count for the college
# (get_headcount()), Retention's college group (build_retention_dashboard()),
# Graduation's three groups for the college (build_graduation_groups()), DFW
# Rates' by_college line (build_dfw_dashboard()), Course Formats' where-taught
# series (course_format_college_series()) and the census series. This file
# picks out the college's lines, adds up Headcount's rows by degree, names the
# trends of the counts and shapes each for display. The figures are rounded
# once, in the display shapers and the text preview.
#
#   college_page_choices()            the colleges the page offers
#   college_page_program_campuses()   Headcount's spelling of the page's campuses
#   build_college_page()              the payload
#   college_line_absent()             why a part has no line, if it has none
#   college_line_table()              one part's terms, a column group a line
#   college_line_latest()             one part's latest term, a line each
#   college_leaving_parts()           the students who left, for a segment figure
#   prepare_college_line_plot_data(), plotted by plot_rate_lines()
#   college_page_method_notes()       how each part is counted
#   format_college_page()             the text preview

# Each part's words: its kind (a count or a rate), the axis title, what one of
# its counts is and of what (a table's column names), and which section it is
# in. The order is the page's.
COLLEGE_PAGE_PARTS <- list(
  majors = list(section = "students", kind = "count", y_title = "Students", value = "Students"),
  returning = list(section = "students", kind = "rate", y_title = "Came back the next term",
                   k = "Came back", n = "Could be followed", of = "students who could be followed"),
  enrollment = list(section = "courses", kind = "count", y_title = "Students at census", value = "At census"),
  dfw = list(section = "courses", kind = "rate", y_title = "DFW rate", k = "DFW grades", n = "Attempts",
             of = "attempts"),
  online = list(section = "courses", kind = "rate", y_title = "Share of attempts", k = "Attempts", n = "Of all",
                of = "lower-division attempts")
)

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
#' @param retention build_retention_dashboard() at the scope Retention opens on.
#' @param leaving build_graduation_groups() for the college, at the scope
#'   Graduation opens on.
#' @param enrollment get_census_enrollment() for the college's courses, a
#'   line a course level.
#' @param dfw build_dfw_dashboard() at the scope DFW Rates opens on.
#' @param formats build_course_formats() at the scope Course Formats opens on.
#' @param opt `term_type` (the majors' terms, one), `edge` (the last term
#'   counted for the majors: the last settled term) and `campus` (the majors'
#'   home campuses, for the method).
#' @return A `college_page`: `college`, `college_name`, `students` (`majors`,
#'   `returning`: lines; `leaving`: the three groups), `courses`
#'   (`enrollment`, `dfw`, `online`: lines) and `scopes` (each part's scope,
#'   for its method). A line is `series` (one row per line and term: `line`,
#'   `term`, `value` (a count, or a rate in percent), `k`, `n` (NA on a
#'   count)), `trend` (one row per line: `direction`), `lines` (the lines in
#'   drawing order) and `absent` (why the college has no line, or NA).
build_college_page <- function(college, dims, majors, retention, leaving, enrollment, dfw, formats, opt) {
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
                    returning = .college_return_line(retention, college),
                    leaving = .college_leaving(leaving)),
    courses = list(enrollment = .college_enrollment_line(enrollment),
                   dfw = .college_dfw_line(dfw, college),
                   online = .college_online_line(formats, college)),
    scopes = list(majors = list(term_type = opt$term_type, edge = opt$edge, campus = opt$campus),
                  retention = retention$meta,
                  graduation = leaving$meta,
                  enrollment = enrollment$meta,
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

# Retention's line for the college: its group.
.college_return_line <- function(retention, code) {
  if (!inherits(retention, "retention_dashboard")) {
    stop("[college-page.R] retention must be build_retention_dashboard() output.", call. = FALSE)
  }
  need <- c("dimension", "group", "terms", "rates", "observable", "returned", "direction")
  missing <- setdiff(need, names(retention$groups))
  if (length(missing)) {
    stop("[college-page.R] retention$groups lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  g <- retention$groups[retention$groups$dimension == "college" & retention$groups$group %in% code, , drop = FALSE]
  label <- "Came back"
  rows <- if (nrow(g) == 1L) {
    tibble::tibble(line = label, term = g$terms[[1]], value = g$rates[[1]], k = g$returned[[1]],
                   n = g$observable[[1]])
  } else tibble::tibble(line = character(), term = integer(), value = numeric(), k = integer(), n = integer())
  latest <- max(retention$series$term)  # MAX-TERM-OK: the latest term Retention's own series reads
  .college_line(rows, tibble::tibble(line = label, direction = if (nrow(g) == 1L) g$direction else NA_character_),
                label,
                absent = paste0("Fewer than ", fmt_count(retention$meta$min_n), " students in its majors could be ",
                                "followed in ", fmt_term(latest), ", so it has no line here."))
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

# Graduation's three groups for the college.
.college_leaving <- function(groups) {
  need <- c("group", "label", "who", "n_left", "left_share_pct")
  missing <- setdiff(need, names(groups$groups))
  if (length(missing)) {
    stop("[college-page.R] the graduation result lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  list(rows = groups$groups[need], n_left = groups$meta$n_left)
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

#' One part's latest term, a line each
#'
#' @return One row per line, in drawing order: `line`, `term` (the line's
#'   latest), `value`, `k`, `n`, `direction`.
college_line_latest <- function(page, part) {
  shown <- .college_page_line(page, part)
  s <- shown$series
  if (nrow(s) == 0L) return(dplyr::mutate(s, direction = character()))
  latest <- s %>%
    dplyr::group_by(line) %>%
    dplyr::filter(term == max(term)) %>%  # MAX-TERM-OK: each line's own latest term, for its figure
    dplyr::ungroup()
  latest$direction <- shown$trend$direction[match(latest$line, shown$trend$line)]
  latest[order(match(latest$line, shown$lines)), , drop = FALSE]
}

#' The students who left without a degree, for a segment figure
#'
#' Everyone in the college's majors who left without a degree: Graduation's
#' three groups (which do not overlap), then the rest, who left with fewer
#' credits than any group.
#'
#' @return cedar_segment_figure()'s parts: `n`, `tone`, `label`, `detail`
#'   (who they are), the three groups in Graduation's order and the rest last.
college_leaving_parts <- function(page) {
  .college_page_check(page)
  leaving <- page$students$leaving
  r <- leaving$rows
  rest <- leaving$n_left - sum(r$n_left)
  if (is.na(rest) || rest < 0L) {
    stop("[college-page.R] Graduation's groups hold more students than left (", sum(r$n_left), " of ",
         leaving$n_left, "): the groups must not overlap.", call. = FALSE)
  }
  tibble::tibble(n = c(as.integer(r$n_left), as.integer(rest)),
                 tone = c(rep_len(c("info", "warning", "critical"), nrow(r)), "muted"),
                 label = c(r$label, "Fewer credits"),
                 detail = c(r$who, "Left with fewer credits than any of the three groups"))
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
#' @param part A name of `COLLEGE_PAGE_PARTS`, or "leaving".
#' @return A character vector, a sentence each.
college_page_method_notes <- function(page, part) {
  .college_page_check(page)
  s <- page$scopes
  trend <- "A line's trend is named when it is more than the year-to-year scatter."
  switch(part,
    majors = c(
      paste0("A student is counted in the college whose program holds their first major that term, as Headcount ",
             "counts students (a second major, a minor or a concentration elsewhere does not move them)."),
      paste0("Read in ", .college_term_type_words(s$majors$term_type), " terms through ", fmt_term(s$majors$edge),
             ", the last settled term, ", .college_campus_words(s$majors$campus, "home campus"),
             ", a line a student level."),
      trend),
    returning = c(
      paste0("A student is in the college whose major was their first major that term. The rate is the share of ",
             "them who came back the next regular term (a fall's next term is the spring), with students who ",
             "finished a degree left out, as Retention counts it."),
      paste0("Read as Retention opens: ", .college_term_type_words(s$retention$term_type), " terms, ",
             .college_level_words(s$retention$student_level), ", ",
             .college_campus_words(s$retention$campus, "home campus"), ", followed into terms through ",
             fmt_term(s$retention$edge), ", the last settled term."),
      paste0("A term is drawn when at least ", fmt_count(s$retention$min_n), " of its students could be ",
             "followed. ", trend)),
    leaving = c(
      paste0("The students who left without a degree between ", fmt_term(s$graduation$first_exit_term), " and ",
             fmt_term(s$graduation$last_exit_term), ", whose last major was in the college, placed by the credits ",
             "they had when they left, as Graduation reads them."),
      paste0("Graduation reads them as one span of terms, not term by term: the credits of a student whose record ",
             "began before the class lists cannot be read, so an early term's count would hold only part of its ",
             "students.")),
    enrollment = c(
      paste0("A student is counted at census (the 15th day of instruction) in each of the college's courses they ",
             "were registered in, a late drop included: a student in two of its courses is counted twice. A ",
             "course is the college's when its subject is."),
      paste0("Read in ", .college_term_type_words(s$enrollment$term_type), " terms through ",
             fmt_term(s$enrollment$edge), ", the last settled term, at teaching campus",
             if (length(s$enrollment$campus) > 1L) "es", " ", paste(s$enrollment$campus, collapse = " and "),
             ", a line a course level. A crosslisted class's students are counted under the listing they ",
             "registered in."),
      trend),
    dfw = c(
      paste0("A course is the college's when its subject is, whoever takes it. The rate is DFW grades over graded ",
             "attempts in its lower-division courses, as DFW Rates counts it."),
      paste0("Read as DFW Rates opens: ", .college_term_type_words(s$dfw$term_type), " terms, ",
             .college_campus_words(s$dfw$campus, "teaching campus"), ", graded through ",
             fmt_term(s$dfw$graded_edge), "."),
      paste0("A term is drawn when it has at least ", fmt_count(s$dfw$min_term_n), " attempts. ", trend)),
    online = c(
      paste0("Each line is the part of the graded attempts in the college's lower-division courses that were in ",
             "sections delivered that way, as Course Formats reads a section's delivery."),
      paste0("Read as Course Formats opens: ", .college_term_type_words(s$formats$term_type), " terms, ",
             .college_campus_words(s$formats$campus, "teaching campus"), ", graded through ",
             fmt_term(s$formats$graded_edge), "."),
      paste0("A term is drawn when the college has at least ", fmt_count(s$formats$min_term_n), " attempts. ",
             trend)),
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
    c(paste0(" ", title),
      paste0("  ", latest$line, ": ", vapply(latest$term, fmt_term, character(1)), " ",
             mapply(function(v, k, n) figure(part, v, k, n), latest$value, latest$k, latest$n), "; ",
             ifelse(is.na(latest$direction), "trend not read", unname(CEDAR_TREND_WORDS[latest$direction])),
             " (", vapply(latest$line, function(l) {
               n <- sum(shown$series$line == l)
               paste0(n, if (n == 1L) " term" else " terms")
             }, character(1)), ")"))
  }
  leaving <- college_leaving_parts(page)
  c(paste0("College: ", page$college_name, " (", page$college, ")"),
    "Students in its majors",
    part_text("majors", "Majors"),
    part_text("returning", "Coming back the next term"),
    " Leaving without a degree",
    paste0("  ", leaving$label, ": ", fmt_count(leaving$n)),
    "Courses it teaches",
    part_text("enrollment", "Students at census"),
    part_text("dfw", "DFW grades in lower-division courses"),
    part_text("online", "How its lower-division sections are delivered"))
}
