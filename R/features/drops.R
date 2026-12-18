# Courses > Drops: how many students drop courses, and where?
#
# One payload for the page, from one cone over cedar_course_terms
# (get_drop_term_series()), one term type at a time: the courses in scope as a
# whole, and the same series read apart by college, course level, part of the
# term and teaching campus. format_drops() is the one text rendering of it
# (text-first preview). The payload is typed and unrounded; the page rounds
# once, in its display.
#
# Exported functions:
#   build_drops(course_terms, dims, formats, opt)
#   DROPS_BY, DROPS_TERM_TYPES, DROPS_OPENING_TERM_TYPE
#   drops_default_scope(campuses, terms), drops_page_scope(), drops_page_opt()
#                                    the page's scope: where it opens, one form of it
#   drops_group_label(payload, by, values)   a group's name as the page shows it
#   format_drops(payload)
#
# Depends on: get_drop_term_series() (cones/drop-term-series.R),
#             college_code_names() (branches/dims.R), section_format_name()
#             (branches/section-formats.R), fmt_term() (trunk/utils.R)

# What the Where section reads the drops apart by: its switch's labels as
# names, the cone's grouping columns as values.
DROPS_BY <- c("College" = "college", "Course level" = "level", "Section length" = "length_format",
              "Campus" = "campus")

DROPS_TERM_TYPES <- c(Fall = "fall", Spring = "spring", Summer = "summer")
DROPS_OPENING_TERM_TYPE <- "fall"

# A course level's name, by the course-term table's value.
DROPS_LEVEL_NAMES <- c(lower = "Lower division", upper = "Upper division", grad = "Graduate")

#' The Drops payload
#'
#' @param course_terms `cedar_course_terms`.
#' @param dims `cedar_dims`, for the colleges' names.
#' @param formats `CEDAR_SECTION_FORMATS`: how long a part of term runs. A
#'   course-term with no part of term recorded is read as blank, as
#'   attach_section_format() reads the class list's.
#' @param opt get_drop_term_series()'s options (`term_type` and `data_edges`
#'   required).
#' @return A list: `overall` (get_drop_term_series() with no grouping), `by`
#'   (the same, one a `DROPS_BY` value), `college_names` (code to name, for
#'   the colleges read) and `meta` (the overall series' meta).
build_drops <- function(course_terms, dims, formats, opt = list()) {
  if (is.null(dims)) stop("[drops.R] build_drops() needs cedar_dims, for the colleges' names.", call. = FALSE)
  if (!"part_term" %in% names(course_terms)) stop("[drops.R] course_terms lacks part_term.", call. = FALSE)
  course_terms$length_format <- section_format_name("length", dplyr::coalesce(course_terms$part_term, ""), formats)
  overall <- get_drop_term_series(course_terms, opt)
  by <- lapply(stats::setNames(unname(DROPS_BY), unname(DROPS_BY)),
               function(col) get_drop_term_series(course_terms, opt, group_cols = col))
  names <- college_code_names(dims)
  read <- unique(by$college$terms$college)
  list(overall = overall, by = by,
       college_names = stats::setNames(dplyr::coalesce(unname(names[read]), read), read),
       meta = overall$meta)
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
#' @return The `opt` [build_drops()] takes.
drops_page_opt <- function(scope, edges) {
  list(term_type = scope$term_type, campus = scope$campus, from_term = scope$from_term,
       to_term = scope$to_term, data_edges = edges)
}

#' A group's name as the page shows it
#'
#' @param payload build_drops() output.
#' @param by A `DROPS_BY` value.
#' @param values The group values (college codes, levels, section lengths,
#'   campus codes).
#' @return Character, one name a value: a college's name, a level's, a
#'   section length and a campus code as they are. A missing value is "Not
#'   known".
drops_group_label <- function(payload, by, values) {
  values <- as.character(values)
  named <- switch(by,
    college = unname(payload$college_names[values]),
    level = unname(DROPS_LEVEL_NAMES[values]),
    length_format = values,
    campus = values,
    stop("[drops.R] drops_group_label(): by is one of ", paste(DROPS_BY, collapse = ", "), ".", call. = FALSE))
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
  for (by in unname(DROPS_BY)) {
    s <- payload$by[[by]]$terms
    s <- s[!s$in_progress, , drop = FALSE]
    if (nrow(s) == 0L) next
    latest <- s[s$term == max(s$term), , drop = FALSE]  # MAX-TERM-OK: the series' own latest complete term, for its rows
    latest <- latest[order(-latest$late_withdrawals), , drop = FALSE]
    lines <- c(lines, "", paste0("By ", names(DROPS_BY)[DROPS_BY == by], ", ", fmt_term(latest$term[[1]]), ":"),
               sprintf("  %-28s %8d late (%s of %d at census), %d early drops",
                       drops_group_label(payload, by, latest[[by]]), as.integer(latest$late_withdrawals),
                       pct(latest$late_pct), as.integer(latest$at_census), as.integer(latest$early_drops)))
  }
  paste(lines, collapse = "\n")
}
