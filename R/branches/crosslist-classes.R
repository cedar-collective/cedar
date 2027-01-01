# crosslist-classes.R — a crosslisted class and the sections it is listed as
#
# A crosslisted class is one class the schedule lists as several sections:
# under other codes (HIST 484 and HIST 584), as several sections of one code,
# or on two campuses at once (a main-campus section and an online one taught
# together). Each section has an enrollment limit and students of its own; the
# class is all of them together, and every one of its rows carries that size
# in `total_enrl`.
#
# A reader that shows a class once names its sections from here, read over the
# whole schedule: a page filtered to one department, level or campus still
# names the sections outside it.
#
#   crosslist_class_listings()   every active section of the classes given
#   summarize_class_listings()   one line a class: "HIST 484 001 (8), HIST 584 001 (3)"

# What names a class.
# CAMPUS_ROLLUP: the registrar's crosslist code is one class within a term on
# whatever campuses its sections are listed, and `total_enrl` on each of them
# counts the whole class. Keyed by campus as well, a class taught on two
# campuses would be two classes, each the size of both. (The transform's
# `crosslist_primary` and `crosslist_role` are per campus: such a class has a
# primary section on each, ISSUES D32.)
CROSSLIST_CLASS_KEY <- c("term", "crosslist_group")

#' Every active section of the crosslisted classes given
#'
#' @param sections `cedar_sections`, whole, so a section outside a page's
#'   filters (another level, department, college or campus) is found.
#' @param classes Rows naming the classes by `term` and `crosslist_group`; a
#'   row with no group names none.
#' @return One row per active section of those classes: the class's key,
#'   `campus`, `crn`, `subject_course`, `section`, `enrolled` (the section's
#'   own students) and `crosslist_primary`. Within a class the sections are in
#'   campus order, each campus's primary section first, then the rest by code
#'   and section.
crosslist_class_listings <- function(sections, classes) {
  needed <- c(CROSSLIST_CLASS_KEY, "campus", "crn", "subject_course", "section", "status",
              "enrolled", "crosslist_primary")
  missing <- setdiff(needed, names(sections))
  if (length(missing) > 0) {
    stop("[crosslist-classes.R] crosslist_class_listings(): sections lack ",
         paste(missing, collapse = ", "))
  }
  missing <- setdiff(CROSSLIST_CLASS_KEY, names(classes))
  if (length(missing) > 0) {
    stop("[crosslist-classes.R] crosslist_class_listings(): the classes lack ",
         paste(missing, collapse = ", "))
  }
  wanted <- classes %>%
    dplyr::ungroup() %>%
    dplyr::filter(!is.na(crosslist_group)) %>%
    dplyr::distinct(dplyr::across(dplyr::all_of(CROSSLIST_CLASS_KEY)))
  sections %>%
    dplyr::ungroup() %>%
    dplyr::filter(status == "A", !is.na(crosslist_group)) %>%
    dplyr::semi_join(wanted, by = CROSSLIST_CLASS_KEY) %>%
    dplyr::select(dplyr::all_of(CROSSLIST_CLASS_KEY), campus, crn, subject_course, section,
                  enrolled, crosslist_primary) %>%
    dplyr::arrange(term, crosslist_group, campus, !(crosslist_primary %in% TRUE),
                   subject_course, section)
}

#' Each class's sections as one line
#'
#' @param listings `crosslist_class_listings()` output.
#' @return One row per class: its key, `n_listings`, and `listings`, each
#'   section's code and number with its own students in parentheses, in the
#'   order given: "HIST 484 001 (8), HIST 584 001 (3)". A class with sections
#'   on more than one campus names each section's campus: "ECE 558 001 ABQ
#'   (2), ECE 558 002 EA (4)". A section with no count shows an em dash.
summarize_class_listings <- function(listings) {
  needed <- c(CROSSLIST_CLASS_KEY, "campus", "subject_course", "section", "enrolled")
  missing <- setdiff(needed, names(listings))
  if (length(missing) > 0) {
    stop("[crosslist-classes.R] summarize_class_listings(): the listings lack ",
         paste(missing, collapse = ", "))
  }
  listings %>%
    dplyr::ungroup() %>%
    dplyr::mutate(.students = dplyr::if_else(is.na(enrolled), "—", as.character(enrolled))) %>%
    dplyr::group_by(dplyr::across(dplyr::all_of(CROSSLIST_CLASS_KEY))) %>%
    dplyr::mutate(.where = if (dplyr::n_distinct(campus) > 1L) paste0(" ", campus) else "") %>%
    dplyr::summarize(
      n_listings = dplyr::n(),
      listings = paste0(subject_course, " ", section, .where, " (", .students, ")",
                        collapse = ", "),
      .groups = "drop"
    )
}
