# Bird's Eye > DFW: how is UNM doing on DFW rates, and where is action needed?
#
# One payload for the page, assembled from three cones over cedar_attempts,
# lower-division courses by default, one term type at a time, UNM's or the
# courses of the colleges picked (`opt$college`: the college that offers the
# course):
#   overall, by_campus, by_college,  get_dfw_term_series()   the rate term by
#   by_standing; with a college,     term and its trend
#   university and by_department
#   courses                          get_dfw_course_board()  which courses hold
#                                    the DFW grades, and how each is moving
#   sections                         get_dfw_section_spread() how far apart
#                                    a course's sections are, and whether
#                                    that is changing
#   struggle$groups                  get_dfw_group_gaps()    which groups of
#                                    students get DFW grades in more of their
#                                    courses, raw and at the same GPA
#   struggle$courses                 get_dfw_other_course_gaps() whose
#                                    students get them in more of their
#                                    other courses
# format_dfw_dashboard() is the one text rendering of it (text-first preview).
# The payload is typed and unrounded; a page rounds once, in its display.
#
# Exported functions:
#   build_dfw_dashboard(attempts, dims, opt)
#   dfw_rates_default_scope(campuses, terms), dfw_rates_page_scope(), dfw_rates_page_opt()
#                                    the page's scope: where it opens, one form of it
#   dfw_rates_college_choices(attempts, dims)  the colleges it offers
#   format_dfw_dashboard(payload, n_list)
#   dfw_trend_sentence(trend_row, min_terms)
#   dfw_spread_direction_phrase(trend_row)
#
# Depends on: get_dfw_term_series() (cones/dfw-term-series.R)
#             get_dfw_course_board() (cones/dfw-course-board.R)
#             get_dfw_section_spread() (cones/dfw-section-spread.R)
#             get_dfw_group_gaps() (cones/dfw-group-gaps.R)
#             get_dfw_other_course_gaps() (cones/dfw-other-courses.R)
#             college_code_names() (branches/dims.R), fmt_term() (trunk/utils.R)

DFW_COLLEGE_UNDECIDED <- "College not decided"
DFW_DEPARTMENT_UNDECIDED <- "Department not decided"

# A term whose NR grades are at least this share of its attempts is named.
DFW_NR_NOTE_SHARE <- 0.01

# Who struggles in every course: the groupings read, each named for a reader
# (student_term_group_tables()' groupings and the cone's own high-school GPA
# bands), and for a grouping of two the group read against the other.
DFW_STRUGGLE_GROUPINGS <- c(pell = "Pell eligibility", first_gen = "First generation",
                            race = "Race and ethnicity", hs_gpa = "High-school GPA, first term here")
DFW_STRUGGLE_FOCAL <- list(pell = "Pell eligible", first_gen = "First generation")

# if_else(), not ifelse(): no codes (a list with no course) stays character.
.dfw_dash_college_names <- function(codes, dims) {
  names <- unname(college_code_names(dims)[codes])
  dplyr::coalesce(names, dplyr::if_else(is.na(codes), DFW_COLLEGE_UNDECIDED, codes))
}

.dfw_dash_department_names <- function(codes, dims) {
  units <- unit_names(dims)
  names <- units$dept_name[match(codes, units$dept_code)]
  dplyr::coalesce(names, dplyr::if_else(is.na(codes), DFW_DEPARTMENT_UNDECIDED, codes))
}

# The colleges a scope names: NULL for every college, else distinct codes.
.dfw_dash_colleges <- function(college) {
  if (is.null(college) || length(college) == 0L) return(NULL)
  college <- as.character(college)
  if (anyNA(college) || !all(nzchar(college))) {
    stop("[dfw-dashboard.R] opt$college holds college codes; got a missing or empty one.", call. = FALSE)
  }
  sort(unique(college))
}

#' The DFW dashboard payload
#'
#' @param attempts The attempt measure table (`cedar_attempts`).
#' @param dims The dimension tables (`cedar_dims`), for college names.
#' @param opt `term_type` (required), `level` (default "lower"), `campus`
#'   (teaching campus codes; NULL for every campus), `college` (the codes of
#'   the colleges that offer the course; NULL for UNM), `from_term` and `to_term`
#'   (NULL for the whole history), `data_edges`, and the cones' thresholds
#'   (`n_window`, `min_window_n`, `min_term_n`, `min_trend_terms`,
#'   `min_section_n`, `min_sections`). The group gaps share the series'
#'   `min_term_n` and `n_window` (attempts a term, terms in the window); the
#'   course screen counts students, so its floors are its own:
#'   `struggle_courses`, a list of get_dfw_other_course_gaps()' `min_n`,
#'   `min_term_n`, `min_terms` and `z_min` (its defaults when absent).
#' @param student_terms `cedar_student_terms`, for `by_standing`; without it
#'   the payload has none (the page always passes it).
#' @param applicants,groups `cedar_applicants` and
#'   student_term_group_tables() output, for `struggle`, with
#'   `student_terms`; given together or not at all. Without them the payload
#'   has none (the page always passes them).
#' @return A list of class `dfw_dashboard`: `overall`, `by_campus`,
#'   `by_college` (get_dfw_term_series() output; `by_campus` reads every
#'   campus whatever `campus` says, so the page can set each campus beside
#'   the others; `by_college` carries
#'   `college_name`), `by_standing` (the series by where each student stood
#'   when the term began, `student_group`; NULL without `student_terms`),
#'   `courses` (get_dfw_course_board(), with
#'   `college_name`), `sections` (get_dfw_section_spread()), `meta`. With a
#'   college, every part reads its courses alone, and `by_college` gives way
#'   to `by_department` (the series by the department that offers the
#'   course, with `department_name`); `university` is UNM's own series, the
#'   line the college is read against (NULL without a college). `meta`
#'   carries `college` and `college_name`. `struggle`: `groups`
#'   (get_dfw_group_gaps() over the groupings of DFW_STRUGGLE_GROUPINGS) and
#'   `courses` (get_dfw_other_course_gaps(), with `college_name`); a
#'   college's groups read its courses, its courses' students every
#'   college's.
#'
#'   A college's `overall` is the same series as its row of UNM's
#'   `by_college` (the College page reads that row): one calculation, its
#'   attempts filtered rather than grouped.
build_dfw_dashboard <- function(attempts, dims, opt = list(), student_terms = NULL, applicants = NULL,
                                groups = NULL) {
  opt$level <- opt$level %||% "lower"
  opt$college <- .dfw_dash_colleges(opt$college)
  if (is.null(applicants) != is.null(groups) || (!is.null(groups) && is.null(student_terms))) {
    stop("[dfw-dashboard.R] who struggles in every course reads student_terms, applicants and groups together; ",
         "give all three or neither applicants nor groups.", call. = FALSE)
  }
  overall <- get_dfw_term_series(attempts, opt)
  # A college's rate is read against UNM's: its own line, the same scope
  # with every college.
  university <- if (is.null(opt$college)) NULL else {
    get_dfw_term_series(attempts, utils::modifyList(opt, list(college = NULL)))
  }
  by_standing <- if (is.null(student_terms)) NULL else {
    get_dfw_term_series(attempts, opt, "student_group", student_terms = student_terms)
  }
  # Every campus, beside each other, whichever the page scopes to.
  by_campus <- get_dfw_term_series(attempts, utils::modifyList(opt, list(campus = NULL)), "campus")
  # UNM's courses by college; a college's by department, the level below.
  by_college <- by_department <- NULL
  if (is.null(opt$college)) {
    by_college <- get_dfw_term_series(attempts, opt, "college")
    by_college$terms$college_name <- .dfw_dash_college_names(by_college$terms$college, dims)
    by_college$trend$college_name <- .dfw_dash_college_names(by_college$trend$college, dims)
  } else {
    by_department <- get_dfw_term_series(attempts, opt, "department")
    by_department$terms$department_name <- .dfw_dash_department_names(by_department$terms$department, dims)
    by_department$trend$department_name <- .dfw_dash_department_names(by_department$trend$department, dims)
  }
  courses <- get_dfw_course_board(attempts, opt)
  courses$courses$college_name <- .dfw_dash_college_names(courses$courses$college, dims)
  sections <- get_dfw_section_spread(attempts, opt)
  struggle <- if (is.null(groups)) NULL else {
    missing <- setdiff(setdiff(names(DFW_STRUGGLE_GROUPINGS), DFW_GROUP_GAP_HS_GPA), names(groups))
    if (length(missing) > 0L) {
      stop("[dfw-dashboard.R] groups lacks ", paste(missing, collapse = ", "), call. = FALSE)
    }
    read <- groups[setdiff(names(DFW_STRUGGLE_GROUPINGS), DFW_GROUP_GAP_HS_GPA)]
    # The course screen's floors count students: the series' are not its own.
    course_opt <- utils::modifyList(opt[setdiff(names(opt), c("min_n", "min_term_n", "min_terms", "z_min"))],
                                    opt$struggle_courses %||% list())
    course_opt$struggle_courses <- NULL
    other <- get_dfw_other_course_gaps(attempts, student_terms, applicants, course_opt)
    other$courses$college_name <- .dfw_dash_college_names(other$courses$college, dims)
    list(groups = get_dfw_group_gaps(attempts, student_terms, applicants, read,
                                     utils::modifyList(opt, list(focal = DFW_STRUGGLE_FOCAL))),
         courses = other)
  }
  structure(list(
    overall = overall, university = university, by_campus = by_campus, by_college = by_college,
    by_department = by_department, by_standing = by_standing, courses = courses, sections = sections,
    struggle = struggle,
    meta = list(term_type = opt$term_type, level = opt$level, campus = opt$campus,
                college = opt$college,
                college_name = if (is.null(opt$college)) NULL else .dfw_dash_college_names(opt$college, dims),
                from_term = opt$from_term, to_term = opt$to_term,
                graded_edge = overall$meta$graded_edge, window_terms = courses$meta$window_terms)
  ), class = "dfw_dashboard")
}

# ── The page's scope ──────────────────────────────────────────────────────────

# The term type the page opens on.
DFW_RATES_OPENING_TERM_TYPE <- "fall"

#' The scope the DFW Rates page opens on
#'
#' The controls' starting values. The page's UI and the startup preload both
#' read them here, so what is built ahead is what the page first asks for.
#'
#' @param campuses The teaching campuses the page offers.
#' @param terms The graded terms the page offers as its first and last term.
#' @return list(`term_type`, `campus` (the default campuses it offers),
#'   `from_term`, `to_term` (the first and last term offered)).
dfw_rates_default_scope <- function(campuses, terms) {
  terms <- sort(unique(as.integer(terms)))
  if (length(terms) == 0L || anyNA(terms)) {
    stop("[dfw-dashboard.R] The DFW Rates page needs the graded terms it offers.", call. = FALSE)
  }
  list(term_type = DFW_RATES_OPENING_TERM_TYPE, campus = intersect(CEDAR_CAMPUS_DEFAULT, campuses),
       from_term = terms[[1]], to_term = terms[[length(terms)]])
}

#' One scope of the DFW Rates page, in one form
#'
#' The controls as the browser sends them, or as the preload names them: one
#' term type, the teaching campuses sorted (none means every campus) and the
#' two terms as integers. The same campuses picked in another order are one
#' scope, so they share one result.
#'
#' @param term_type One term type.
#' @param campus Teaching campus codes; NULL or empty for every campus.
#' @param from_term,to_term The first and last term read.
#' @param college The codes of the colleges whose courses are read; NULL or
#'   empty for UNM.
#' @return list(`term_type`, `campus` (character, or NULL for every campus),
#'   `college` (character, or NULL for UNM), `from_term`, `to_term`).
dfw_rates_page_scope <- function(term_type, campus = NULL, from_term, to_term, college = NULL) {
  term_type <- as.character(term_type)
  if (length(term_type) != 1L || is.na(term_type) || !nzchar(term_type)) {
    stop("[dfw-dashboard.R] The DFW Rates page takes one term type.", call. = FALSE)
  }
  terms <- suppressWarnings(as.integer(c(from_term, to_term)))
  if (length(terms) != 2L || anyNA(terms)) {
    stop("[dfw-dashboard.R] The DFW Rates page takes a first and a last term, as term codes.", call. = FALSE)
  }
  if (terms[[1]] > terms[[2]]) {
    stop("[dfw-dashboard.R] The DFW Rates page's first term is after its last.", call. = FALSE)
  }
  campus <- sort(unique(as.character(campus)))
  college <- sort(unique(as.character(college[nzchar(as.character(college))])))
  list(term_type = term_type, campus = if (length(campus) > 0L) campus else NULL,
       college = if (length(college) > 0L) college else NULL,
       from_term = terms[[1]], to_term = terms[[2]])
}

#' The options the DFW Rates page builds a scope under
#'
#' @param scope [dfw_rates_page_scope()].
#' @param edges The data edges.
#' @return The `opt` [build_dfw_dashboard()] takes.
dfw_rates_page_opt <- function(scope, edges) {
  list(term_type = scope$term_type, campus = scope$campus, college = scope$college,
       from_term = scope$from_term, to_term = scope$to_term, data_edges = edges)
}

#' The colleges the DFW Rates page offers
#'
#' Every college that offers a course with an attempt at one of `levels`
#' (DFW Rates reads lower-division courses; Course Formats offers every
#' course level), by name.
#' @param attempts `cedar_attempts`.
#' @param dims The dimension tables, to name the colleges.
#' @param levels The course levels whose colleges are offered.
#' @return College codes named "Name (CODE)", in order of name; a code the
#'   colleges file does not name is offered by its code.
dfw_rates_college_choices <- function(attempts, dims, levels = "lower") {
  missing <- setdiff(c("college", "level"), names(attempts))
  if (length(missing)) {
    stop("[dfw-dashboard.R] attempts lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  college_choices(attempts$college[attempts$level %in% levels], dims)
}

# ── Text preview ──────────────────────────────────────────────────────────────

.dfw_dash_pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
.dfw_dash_terms <- function(terms) paste(vapply(terms, fmt_term, character(1)), collapse = ", ")
.dfw_dash_direction <- c(rising = "rising (worse)", falling = "falling (better)", steady = "steady",
                         too_few_terms = "too few terms for a trend")

# What the direction of a course's spread between sections is called
# (get_dfw_section_spread()'s `direction`).
DFW_SPREAD_DIRECTIONS <- c(rising = "spreading", falling = "consolidating", steady = "no clear change",
                           too_few_terms = "too few terms for a direction")

# A group's trend line in one sentence: its first and last rate, the slope a
# year, and what chance and the terms' scatter give. Shared with the page.
dfw_trend_sentence <- function(t, min_terms) {
  if (t$direction == "too_few_terms") {
    return(paste0("A trend is read from ", min_terms, " or more terms; ", t$n_terms, " have enough attempts."))
  }
  paste0(.dfw_dash_pct(t$first_pct), " for ", fmt_term(t$first_term), ", ", .dfw_dash_pct(t$last_pct), " for ",
         fmt_term(t$last_term), ". Across the ", t$n_terms, " terms the fitted line moves ",
         sprintf("%+.1f", t$slope), " points a year, where chance and the terms' own scatter give about ",
         sprintf("%.1f", 2 * t$slope_se), ": ", .dfw_dash_direction[[t$direction]], ".")
}

.dfw_dash_overall <- function(p) {
  s <- p$overall
  terms <- s$terms
  lines <- sprintf("  %-12s %6s  %s of %s DFW  (W %s, F %s, D or C- %s, other %s)",
                   vapply(terms$term, fmt_term, character(1)), .dfw_dash_pct(terms$dfw_pct),
                   fmt_count(terms$n_dfw), fmt_count(terms$n_attempts), fmt_count(terms$n_w),
                   fmt_count(terms$n_f), fmt_count(terms$n_d + terms$n_c_minus),
                   fmt_count(terms$n_other_nonpassing))
  nr <- terms[terms$n_nr / terms$n_attempts >= DFW_NR_NOTE_SHARE, , drop = FALSE]
  # A college's line, then UNM's beside it, term by term, and the gap.
  beside <- if (!is.null(p$university)) {
    u <- p$university$terms[match(terms$term, p$university$terms$term), , drop = FALSE]
    gap <- terms$dfw_pct - u$dfw_pct
    c("  Beside UNM's own rate:",
      sprintf("  %-12s %6s  UNM %6s  %s points", vapply(terms$term, fmt_term, character(1)),
              .dfw_dash_pct(terms$dfw_pct), .dfw_dash_pct(u$dfw_pct),
              ifelse(is.na(gap), "—", sprintf("%+.1f", gap))))
  }
  c(paste0("1. How ", if (is.null(p$meta$college_name)) "UNM" else paste(p$meta$college_name, collapse = " and "),
           " is doing"), lines,
    paste0("  Trend: ", dfw_trend_sentence(s$trend[1, ], s$meta$min_trend_terms)),
    beside,
    if (nrow(nr)) paste0("  Not reported: ", fmt_term(nr$term), " holds ", fmt_count(nr$n_nr),
                         " NR grades (", .dfw_dash_pct(100 * nr$n_nr / nr$n_attempts),
                         " of its attempts), each counted as DFW."))
}

.dfw_dash_course_label <- function(d) paste0(d$subject_course, " (", d$campus, ")")

.dfw_dash_courses <- function(p, n_list) {
  b <- p$courses
  tot <- b$totals
  listed <- utils::head(b$courses[b$courses$listed, , drop = FALSE], n_list)
  rows <- sprintf("  %3d  %-18s %-30s %7s %6s %6s %6s %6s  %s%s",
                  listed$rank, .dfw_dash_course_label(listed), substr(listed$college_name, 1, 30),
                  fmt_count(listed$n_attempts), fmt_count(listed$n_dfw), .dfw_dash_pct(listed$dfw_pct),
                  .dfw_dash_pct(100 * listed$dfw_share), .dfw_dash_pct(100 * listed$cum_share),
                  dplyr::coalesce(unname(.dfw_dash_direction[listed$direction]), "no trend"),
                  ifelse(listed$swings, ", swings", ""))
  c(paste0("2. Where the DFW grades are (", .dfw_dash_terms(b$meta$window_terms), ")"),
    paste0("  ", fmt_count(tot$n_dfw), " DFW grades in ", fmt_count(tot$n_attempts), " attempts (",
           .dfw_dash_pct(tot$dfw_pct), ") over ", fmt_count(tot$n_courses), " campus-courses. The top ",
           tot$courses_for_quarter, " hold a quarter of them; the top ", tot$courses_for_half, " hold half."),
    sprintf("  %3s  %-18s %-30s %7s %6s %6s %6s %6s  %s", "#", "course", "college", "tries", "DFW",
            "rate", "share", "cum", "trend"),
    rows)
}

.dfw_dash_changing <- function(p, n_list) {
  b <- p$courses
  c_listed <- b$courses[b$courses$listed, , drop = FALSE]
  one <- function(dir, title) {
    d <- utils::head(c_listed[c_listed$direction %in% dir, , drop = FALSE], n_list)
    n_all <- sum(c_listed$direction %in% dir)
    c(paste0("  ", title, ": ", n_all, " listed course", if (n_all == 1L) "" else "s",
             if (nrow(d)) ", most DFW grades first:" else "."),
      if (nrow(d)) sprintf("    %-18s %6s -> %6s (%s to %s), %+.1f points a year",
                           .dfw_dash_course_label(d), .dfw_dash_pct(d$first_pct), .dfw_dash_pct(d$last_pct),
                           vapply(d$first_term, fmt_term, character(1)),
                           vapply(d$last_term, fmt_term, character(1)), d$slope))
  }
  sw <- utils::head(c_listed[c_listed$swings, , drop = FALSE], n_list)
  c(paste0("3. What is changing (every ", p$meta$term_type, " term with ", b$meta$min_term_n,
           " or more attempts; the courses listed in 2)"),
    one("rising", "Rising"), one("falling", "Falling"),
    paste0("  Swinging more than courses usually do (a typical course moves ",
           sprintf("%.1f", b$meta$typical_extra_sd), " points a term beyond chance; ",
           fmt_count(b$meta$n_swing_tests), " courses tested at once): ", sum(c_listed$swings),
           if (nrow(sw)) ", most DFW grades first:" else "."),
    if (nrow(sw)) sprintf("    %-18s %4.1f points a term around its line", .dfw_dash_course_label(sw), sw$resid_sd))
}

.dfw_dash_sections <- function(p, n_list) {
  c("4. Sections that disagree", .dfw_dash_spread(p$sections, n_list))
}

# A spread's direction in a phrase: what it is called and, with a line, where
# the fitted line starts and ends, in points. Shared with the page.
dfw_spread_direction_phrase <- function(t) {
  if (t$direction == "too_few_terms") return(DFW_SPREAD_DIRECTIONS[["too_few_terms"]])
  paste0(DFW_SPREAD_DIRECTIONS[[t$direction]], ", the fitted line from ", sprintf("%.1f", t$first_spread_pts),
         " to ", sprintf("%.1f", t$last_spread_pts))
}

# How far apart sections are over every term in scope: every course and term
# pooled, every course term by term, then each course's average and its
# direction, widest first. A course read in too few terms for a direction is
# one or two terms, not an average: counted, not listed.
.dfw_dash_spread <- function(s, n_list) {
  pts <- function(x) sprintf("%.1f", x)
  terms <- s$overall$terms
  if (nrow(terms) == 0L) {
    return("  How far apart: no course-term in scope has a spread between sections to read.")
  }
  avg <- s$overall$average
  listed <- s$spread_courses[s$spread_courses$direction != "too_few_terms", , drop = FALSE]
  n_short <- nrow(s$spread_courses) - nrow(listed)
  courses <- utils::head(listed, n_list)
  c(paste0("  How far apart, in points beyond what chance gives sections of their sizes (",
           fmt_term(min(terms$term)), " to ", fmt_term(max(terms$term)), "; a direction is read from ",
           s$meta$min_trend_terms, " or more terms):"),
    paste0("    Every course and term: ", pts(avg$spread_pts), " over ", fmt_count(avg$n_course_terms),
           " course-term", if (avg$n_course_terms == 1L) "" else "s", " in ", fmt_count(avg$n_courses), " course",
           if (avg$n_courses == 1L) "" else "s", " (lowest section ", .dfw_dash_pct(avg$lo_pct), ", highest ",
           .dfw_dash_pct(avg$hi_pct), " on average)."),
    paste0("    Every course, by term: ", paste(pts(terms$spread_pts), collapse = ", "), " (",
           paste(terms$n_courses, collapse = ", "), " courses): ", dfw_spread_direction_phrase(s$overall$trend), "."),
    vapply(seq_len(nrow(courses)), function(i) {
      r <- courses[i, ]
      paste0("    ", sprintf("%-18s", .dfw_dash_course_label(r)), " ", pts(r$spread_pts), " over ", r$terms_read,
             " term", if (r$terms_read == 1L) "" else "s", " (", pts(r$sections_per_term),
             " sections a term; lowest ", .dfw_dash_pct(r$lo_pct), ", highest ", .dfw_dash_pct(r$hi_pct),
             " on average): ", dfw_spread_direction_phrase(r), ".")
    }, character(1)),
    if (n_short > 0L) {
      paste0("    Not listed: ", fmt_count(n_short), " course", if (n_short == 1L) "" else "s",
             " read in fewer than ", s$meta$min_trend_terms, " terms.")
    },
    if (s$meta$n_without_spread > 0L) {
      paste0("    Left out: ", fmt_count(s$meta$n_without_spread), " course-term",
             if (s$meta$n_without_spread == 1L) "" else "s",
             " in which no student, or every student, got a DFW grade.")
    })
}

.dfw_dash_groups <- function(series, label_col, title) {
  # Every group with a term, largest last term first (dfw_group_table(), the
  # page's table too); a group with too few terms of enough attempts has no
  # line and says so.
  groups <- dfw_group_table(series, label_col)
  c(title,
    sprintf("  %-36s %6s -> %6s  %s", substr(groups$label, 1, 36), .dfw_dash_pct(groups$first_pct),
            .dfw_dash_pct(groups$last_pct),
            ifelse(is.na(groups$direction), paste0("fewer than ", series$meta$min_trend_terms, " terms of ",
                                                   series$meta$min_term_n, "+ attempts"),
                   unname(.dfw_dash_direction[groups$direction]))))
}

# Who struggles in every course: each group's gap over the window, raw and
# at the same GPA (dfw_struggle_group_table(), the page's table too), then
# the courses whose students fail more of their other courses.
.dfw_dash_struggle <- function(payload, n_list) {
  g <- payload$struggle$groups
  rows <- dfw_struggle_group_table(payload)
  c_meta <- payload$struggle$courses$meta
  more <- payload$struggle$courses$courses %>% dplyr::filter(more)
  pts <- function(x) ifelse(is.na(x), "—", sprintf("%+.1f", x))
  c(paste0("8. Who struggles in every course (", paste(vapply(g$meta$window_terms, fmt_term, character(1)),
                                                        collapse = ", "), ")"),
    "  Each group's DFW rate beside everyone else's, and beside students with the same GPA (points):",
    sprintf("    %-32s %-22s %6s of %6s attempts, others %6s: %6s; same GPA %6s", rows$grouping_label,
            substr(rows$group, 1, 22), .dfw_dash_pct(rows$dfw_pct), fmt_count(rows$n_attempts),
            .dfw_dash_pct(rows$others_pct), pts(rows$gap_pts), pts(rows$gap_same_gpa_pts)),
    paste0("  Left out of the same-GPA gap: ", fmt_count(g$meta$counts$n_no_band[1]), " of ",
           fmt_count(g$meta$counts$n_on_file[1]), " attempts in these terms, with no GPA history we can rebuild."),
    paste0("  Courses whose students get DFW grades in more of their other courses than students with the same GPA",
           " (", nrow(more), " of ", nrow(payload$struggle$courses$courses), " read; beyond chance in ",
           c_meta$min_terms, " or more terms):"),
    if (nrow(more) == 0L) "    none" else {
      top <- utils::head(more, n_list)
      sprintf("    %-18s %6s in their other courses against %6s expected  %s  (%s students)",
              paste0(top$course, " (", top$campus, ")"), .dfw_dash_pct(top$other_pct),
              .dfw_dash_pct(top$expected_pct), pts(top$gap_pts), fmt_count(top$n_students))
    })
}

.dfw_dash_standing <- function(payload) {
  # Each group's line in the groups' own order (a first term here first),
  # then the page's last term: who took the courses and who got the DFW
  # grades (dfw_standing_trend_table() and dfw_standing_table(), the page's
  # tables too).
  series <- payload$by_standing
  groups <- dfw_standing_trend_table(payload)
  last <- dfw_standing_table(payload)
  c("7. By classification, where each student stood when the term began (first term -> last, trend)",
    sprintf("  %-36s %6s -> %6s  %s", substr(groups$label, 1, 36), .dfw_dash_pct(groups$first_pct),
            .dfw_dash_pct(groups$last_pct),
            ifelse(is.na(groups$direction), paste0("fewer than ", series$meta$min_trend_terms, " terms of ",
                                                   series$meta$min_term_n, "+ attempts"),
                   unname(.dfw_dash_direction[groups$direction]))),
    paste0("  ", fmt_term(last$term), ": share of attempts -> share of DFW grades"),
    sprintf("    %-34s %5s of attempts (%s), %5s of DFW grades (%s)", substr(last$rows$student_group, 1, 34),
            .dfw_dash_pct(100 * last$rows$share_attempts), fmt_count(last$rows$n_attempts),
            .dfw_dash_pct(100 * last$rows$share_dfw),
            ifelse(is.na(last$rows$n_dfw), "—", fmt_count(last$rows$n_dfw))))
}

#' The DFW dashboard as text
#'
#' @param payload build_dfw_dashboard() output.
#' @param n_list How many courses each list shows.
#' @return One character string.
format_dfw_dashboard <- function(payload, n_list = 15L) {
  if (!inherits(payload, "dfw_dashboard")) {
    stop("[dfw-dashboard.R] payload must come from build_dfw_dashboard().", call. = FALSE)
  }
  m <- payload$meta
  head <- paste0("DFW: ", m$level, "-division courses",
                 if (!is.null(m$college_name)) paste0(" offered by ", paste(m$college_name, collapse = " and ")),
                 ", ", m$term_type, " terms, ",
                 if (is.null(m$campus)) "every campus" else paste(m$campus, collapse = ", "),
                 if (!is.null(m$from_term)) paste0(", from ", fmt_term(m$from_term)),
                 if (!is.null(m$to_term)) paste0(", to ", fmt_term(m$to_term)),
                 ", graded through ", fmt_term(m$graded_edge),
                 ". DFW is every grade but A+ to C and CR, plus late withdrawals; early drops are left out.")
  paste(c(head, "",
          .dfw_dash_overall(payload), "",
          .dfw_dash_courses(payload, n_list), "",
          .dfw_dash_changing(payload, n_list), "",
          .dfw_dash_sections(payload, n_list), "",
          .dfw_dash_groups(payload$by_campus, "campus", "5. By campus, every campus (first term -> last, trend)"), "",
          if (is.null(payload$by_department)) {
            .dfw_dash_groups(payload$by_college, "college_name", "6. By college (first term -> last, trend)")
          } else {
            .dfw_dash_groups(payload$by_department, "department_name", "6. By department (first term -> last, trend)")
          },
          if (!is.null(payload$by_standing)) c("", .dfw_dash_standing(payload)),
          if (!is.null(payload$struggle)) c("", .dfw_dash_struggle(payload, n_list))),
        collapse = "\n")
}
