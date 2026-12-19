# Courses > Drops: how many students drop courses, and where?
#
# One payload for the page, from two cones over cedar_course_terms, one term
# type at a time: get_drop_term_series() for the courses in scope as a whole
# and the same series read apart by college, course level, part of the term
# and teaching campus; get_drop_courses() for each course in the latest
# complete term of the series, against its earlier offerings; and
# get_drop_term_series() again over drop_counts_by_student()'s counts, for
# who drops: class standing, first term or continuing, credit load and major,
# over the complete terms (cedar_attempts ends at the last graded term). format_drops()
# is the one text rendering of it (text-first preview). The payload is typed
# and unrounded; the page rounds once, in its display.
#
# Exported functions:
#   build_drops(course_terms, attempts, student_terms, dims, formats, opt)
#   DROPS_BY, DROPS_WHO, DROPS_TERM_TYPES, DROPS_OPENING_TERM_TYPE
#   drops_default_scope(campuses, terms), drops_page_scope(), drops_page_opt()
#                                    the page's scope: where it opens, one form of it
#   drops_group_label(payload, by, values)   a group's name as the page shows it
#   format_drops(payload)
#
# Depends on: get_drop_term_series() (cones/drop-term-series.R),
#             get_drop_courses() (cones/drop-courses.R),
#             drop_counts_by_student() (branches/drop-students.R),
#             name_program_codes() (branches/student-terms.R),
#             college_code_names() (branches/dims.R), section_format_name()
#             (branches/section-formats.R), fmt_term() (trunk/utils.R)

# What the Where section reads the drops apart by: its switch's labels as
# names, the cone's grouping columns as values.
DROPS_BY <- c("College" = "college", "Course level" = "level", "Section length" = "length_format",
              "Campus" = "campus")
# What the Who section reads them apart by: groups of students
# (drop_counts_by_student()'s columns).
DROPS_WHO <- c("Class standing" = "classification", "First term or continuing" = "first_term",
               "Credit load" = "load", "Major" = "major")

DROPS_TERM_TYPES <- c(Fall = "fall", Spring = "spring", Summer = "summer")
DROPS_OPENING_TERM_TYPE <- "fall"

# A course level's name, by the course-term table's value.
DROPS_LEVEL_NAMES <- c(lower = "Lower division", upper = "Upper division", grad = "Graduate")

#' The Drops payload
#'
#' @param course_terms `cedar_course_terms`.
#' @param attempts `cedar_attempts`, for who drops.
#' @param student_terms `cedar_student_terms`, for the group each student was in.
#' @param dims `cedar_dims`, for the colleges' and majors' names.
#' @param formats `CEDAR_SECTION_FORMATS`: how long a part of term runs. A
#'   course-term with no part of term recorded is read as blank, as
#'   attach_section_format() reads the class list's.
#' @param opt get_drop_term_series()'s options (`term_type` and `data_edges`
#'   required), and `thresholds` (required: get_drop_courses()'s
#'   `min_impacted` and `pct_sd`, Regstats' standard ones on the page).
#' @return A list: `overall` (get_drop_term_series() with no grouping), `by`
#'   (the same, one a `DROPS_BY` value), `courses` (get_drop_courses() for the
#'   series' latest complete term, each row with its `length_format`; NULL
#'   when no term in the series is complete), `who` (list(`overall`, `by`):
#'   the same two series over the students' counts, `by` one a `DROPS_WHO`
#'   value; NULL when no term in the series is complete), `college_names`
#'   (code to name, for the colleges read), `major_names` (major code to its
#'   name and code) and `meta` (the overall series' meta).
build_drops <- function(course_terms, attempts, student_terms, dims, formats, opt = list()) {
  if (is.null(dims)) stop("[drops.R] build_drops() needs cedar_dims, for the colleges' names.", call. = FALSE)
  if (!"part_term" %in% names(course_terms)) stop("[drops.R] course_terms lacks part_term.", call. = FALSE)
  course_terms$length_format <- section_format_name("length", dplyr::coalesce(course_terms$part_term, ""), formats)
  if (is.null(opt$thresholds)) {
    stop("[drops.R] build_drops() needs opt$thresholds, for the courses above their usual.", call. = FALSE)
  }
  overall <- get_drop_term_series(course_terms, opt)
  by <- lapply(stats::setNames(unname(DROPS_BY), unname(DROPS_BY)),
               function(col) get_drop_term_series(course_terms, opt, group_cols = col))
  complete <- overall$terms$term[!overall$terms$in_progress]
  courses <- if (length(complete) > 0L) {
    one <- get_drop_courses(course_terms, list(
      term = max(complete),  # MAX-TERM-OK: the series' own latest complete term, the one Where's table reads
      data_edges = opt$data_edges, thresholds = opt$thresholds,
      campus = opt$campus, college = opt$college, level = opt$level))
    one$courses$length_format <- as.character(
      section_format_name("length", dplyr::coalesce(one$courses$part_term, ""), formats))
    one
  }
  who <- if (length(complete) > 0L) {
    students <- drop_counts_by_student(attempts, student_terms, list(campus = opt$campus, term_type = opt$term_type))
    list(overall = get_drop_term_series(students, opt),
         by = lapply(stats::setNames(unname(DROPS_WHO), unname(DROPS_WHO)),
                     function(col) get_drop_term_series(students, opt, group_cols = col)))
  }
  majors <- setdiff(as.character(unique(who$by$major$terms$major)), DROP_NO_MAJOR)
  # A major's name with its code, so two majors of one name are two groups,
  # and a pre-major said to be one (the mapping file's flag).
  pre <- majors %in% dims$programs$program_code[dims$programs$is_pre_major %in% TRUE]
  major_names <- name_program_codes(majors, dims, is_pre_major = pre)
  codes <- names(major_names)
  coded <- major_names != codes
  pre_named <- endsWith(major_names, " (pre-major)")
  major_names[coded] <- ifelse(pre_named[coded],
                               paste0(sub(" \\(pre-major\\)$", "", major_names[coded]), " (pre-major, ", codes[coded], ")"),
                               paste0(major_names[coded], " (", codes[coded], ")"))
  names <- college_code_names(dims)
  read <- unique(c(by$college$terms$college, courses$courses$college))
  read <- read[!is.na(read)]
  list(overall = overall, by = by, courses = courses, who = who,
       college_names = stats::setNames(dplyr::coalesce(unname(names[read]), read), read),
       major_names = major_names, meta = overall$meta)
}

#' The scope the Drops page opens on
#'
#' The controls' starting values. The page's UI and the startup preload both
#' read them here, so the result built ahead is the one the page asks for.
#'
#' @param campuses The teaching campuses the page offers.
#' @param terms The terms the page offers as its first and last term.
#' @return list(`term_type`, `campus` (the default campuses it offers),
#'   `from_term`, `to_term` (the first and last term offered)).
drops_default_scope <- function(campuses, terms) {
  terms <- sort(unique(as.integer(terms)))
  if (length(terms) == 0L || anyNA(terms)) {
    stop("[drops.R] The Drops page needs the terms it offers.", call. = FALSE)
  }
  list(term_type = DROPS_OPENING_TERM_TYPE, campus = intersect(CEDAR_CAMPUS_DEFAULT, campuses),
       from_term = terms[[1]], to_term = terms[[length(terms)]])
}

#' One scope of the Drops page, in one form
#'
#' The controls as the browser sends them, or as the preload names them: one
#' term type, the teaching campuses sorted (none means every campus) and the
#' two terms as integers, so the same campuses picked in another order share
#' one result.
#'
#' @param term_type One term type.
#' @param campus Teaching campus codes; NULL or empty for every campus.
#' @param from_term,to_term The first and last term read.
#' @return list(`term_type`, `campus` (character, or NULL), `from_term`, `to_term`).
drops_page_scope <- function(term_type, campus = NULL, from_term, to_term) {
  term_type <- as.character(term_type)
  if (length(term_type) != 1L || !term_type %in% DROPS_TERM_TYPES) {
    stop("[drops.R] The Drops page takes one term type: ", paste(DROPS_TERM_TYPES, collapse = ", "), ".", call. = FALSE)
  }
  terms <- suppressWarnings(as.integer(c(from_term, to_term)))
  if (length(terms) != 2L || anyNA(terms)) {
    stop("[drops.R] The Drops page takes a first and a last term, as term codes.", call. = FALSE)
  }
  if (terms[[1]] > terms[[2]]) stop("[drops.R] The Drops page's first term is after its last.", call. = FALSE)
  campus <- sort(unique(as.character(campus)))
  list(term_type = term_type, campus = if (length(campus) > 0L) campus else NULL,
       from_term = terms[[1]], to_term = terms[[2]])
}

#' The options the Drops page builds a scope under
#'
#' @param scope [drops_page_scope()].
#' @param edges The data edges.
#' @param thresholds The screen's `min_impacted` and `pct_sd`.
#' @return The `opt` [build_drops()] takes.
drops_page_opt <- function(scope, edges, thresholds) {
  list(term_type = scope$term_type, campus = scope$campus, from_term = scope$from_term,
       to_term = scope$to_term, data_edges = edges, thresholds = thresholds[c("min_impacted", "pct_sd")])
}

#' A group's name as the page shows it
#'
#' @param payload build_drops() output.
#' @param by A `DROPS_BY` or `DROPS_WHO` value.
#' @param values The group values (college codes, levels, section lengths,
#'   campus codes, the students' groups, major codes).
#' @return Character, one name a value: a college's name, a level's, a
#'   major's with its code, and the rest as they are. A missing value is
#'   "Not known".
drops_group_label <- function(payload, by, values) {
  values <- as.character(values)
  named <- switch(by,
    college = unname(payload$college_names[values]),
    level = unname(DROPS_LEVEL_NAMES[values]),
    length_format = , campus = , classification = , first_term = , load = values,
    major = unname(payload$major_names[values]),
    stop("[drops.R] drops_group_label(): by is one of ", paste(c(DROPS_BY, DROPS_WHO), collapse = ", "), ".",
         call. = FALSE))
  dplyr::case_when(is.na(values) ~ "Not known", is.na(named) ~ values, TRUE ~ named)
}

#' The Drops payload as text
#'
#' @param payload build_drops() output.
#' @return One string: the scope, each term's counts and rates, the two
#'   trends, then each grouping's latest complete term.
format_drops <- function(payload) {
  m <- payload$meta
  pct <- function(x) ifelse(is.na(x), "-", sprintf("%.1f%%", x))
  t <- payload$overall$terms
  lines <- c(
    paste0("Drops, ", m$term_type, " terms, ", fmt_term(min(t$term)), " to ",
           fmt_term(max(t$term)),  # MAX-TERM-OK: the series' own last term read, for its heading
           "; campus: ", if (length(m$campus)) paste(m$campus, collapse = ", ") else "every campus"),
    paste0("Complete through ", fmt_term(m$complete_edge), "; course-terms in the schedule with no class list: ",
           m$schedule_only),
    "",
    sprintf("%-12s %8s %8s %7s %8s %8s %7s", "Term", "Regs", "Early", "Early%", "Census", "Late", "Late%"),
    sprintf("%-12s %8d %8d %7s %8d %8d %7s%s", vapply(t$term, fmt_term, character(1)), as.integer(t$registrations),
            as.integer(t$early_drops), pct(t$early_pct), as.integer(t$at_census), as.integer(t$late_withdrawals),
            pct(t$late_pct), ifelse(t$in_progress, "  in progress", "")),
    "",
    paste0("Early drops: ", payload$overall$trend$early$direction %||% "no line"),
    paste0("Late withdrawals: ", payload$overall$trend$late$direction %||% "no line"))
  groupings <- c(DROPS_BY, DROPS_WHO)
  for (by in unname(groupings)) {
    series <- if (by %in% DROPS_BY) payload$by[[by]] else payload$who$by[[by]]
    if (is.null(series)) next
    s <- series$terms
    s <- s[!s$in_progress, , drop = FALSE]
    if (nrow(s) == 0L) next
    latest <- s[s$term == max(s$term), , drop = FALSE]  # MAX-TERM-OK: the series' own latest complete term, for its rows
    latest <- latest[order(-latest$late_withdrawals), , drop = FALSE]
    # Every major is on the page; the text has the ten with the most.
    if (by == "major") latest <- utils::head(latest, 10L)
    lines <- c(lines, "", paste0("By ", tolower(names(groupings)[groupings == by]), ", ", fmt_term(latest$term[[1]]),
                                 if (by == "major") ", the ten with the most late withdrawals", ":"),
               sprintf("  %-28s %8d late (%s of %d at census)%s",
                       drops_group_label(payload, by, latest[[by]]), as.integer(latest$late_withdrawals),
                       pct(latest$late_pct), as.integer(latest$at_census),
                       # A student's load is counted after their early drops (drops_by_reads()).
                       if (by == "load") "" else sprintf(", %d early drops", as.integer(latest$early_drops))))
  }
  if (!is.null(payload$courses)) {
    cm <- payload$courses$meta
    c <- payload$courses$courses
    course <- function(rows) paste0(rows$subject_course, " ", rows$campus, " (", rows$length_format, ")")
    top <- utils::head(c[c$late_withdrawals > 0, , drop = FALSE], 10L)
    lines <- c(lines, "", paste0("Courses, ", fmt_term(cm$term), ": the most late withdrawals"),
               sprintf("  %-32s %5d of %5d at census, usual %s", course(top), as.integer(top$late_withdrawals),
                       as.integer(top$at_census), ifelse(is.na(top$late_usual), "-", sprintf("%.1f", top$late_usual))))
    for (measure in c("early", "late")) {
      hit <- c[c[[paste0(measure, "_above")]], , drop = FALSE]
      hit <- hit[order(-hit[[paste0(measure, "_past")]]), , drop = FALSE]
      k <- if (measure == "early") hit$early_drops else hit$late_withdrawals
      lines <- c(lines, "", paste0(if (measure == "early") "Early drops" else "Late withdrawals",
                                   " above the usual range (more than ", cm$thresholds$min_impacted,
                                   " students past it): ", nrow(hit)),
                 if (nrow(hit)) sprintf("  %-32s %5d, usual %.1f over %d earlier terms, %.1f past", course(hit),
                                        as.integer(k), hit[[paste0(measure, "_usual")]], as.integer(hit$earlier_terms),
                                        hit[[paste0(measure, "_past")]]))
    }
  }
  paste(lines, collapse = "\n")
}
