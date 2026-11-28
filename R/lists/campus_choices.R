# CEDAR-PLATFORM: the labelled list a campus box offers
# Every campus box shows one spelling of a campus, the campus file's code and
# name. This lives apart from campuses.R, which is projection model source: no
# projection reads a box's labels, so changing them should not rebuild the
# projection bundles. This file contains no campus code.


#' Campus choices for a selectInput, labelled where a label is known
#'
#' Every campus box shows one spelling, the campus file's code and name ("ABQ —
#' Main"), whichever spelling its column holds: a code (sections, the class
#' list, student-terms) or the student record's own name for a home campus
#' ("Albuquerque/Main", in declarations). The values stay the column's own, so
#' a filter on that column and a copied link read them unchanged.
#'
#' @param df Optional data frame. When supplied, only the values present in
#'   `col` are offered, so a filter bar cannot advertise a campus the loaded
#'   data has no rows for. When NULL, every known code is offered.
#' @param col The campus column of `df`: `campus`, the campus that taught the
#'   section, or `student_campus`, the student's home campus.
#' @return Named character vector suitable for `choices =`: the labels as
#'   names, the column's values as values. A value the campus file does not
#'   name is its own label.
cedar_campus_choices <- function(df = NULL, col = "campus") {
  values <- if (is.null(df)) {
    c(CEDAR_CAMPUS_MAIN, CEDAR_CAMPUS_ONLINE, CEDAR_CAMPUS_BRANCH)
  } else {
    if (!col %in% names(df)) stop("[campus_choices.R] cedar_campus_choices(): the table has no ", col, " column")
    sort(unique(df[[col]][!is.na(df[[col]]) & nzchar(df[[col]])]))
  }
  if (length(values) == 0) return(character(0))
  codes <- cedar_campus_code_from_source(values)
  labels <- unname(ifelse(!is.na(codes) & codes %in% names(CEDAR_CAMPUS_LABELS), CEDAR_CAMPUS_LABELS[codes], values))
  # Two spellings of one campus in a column would be one label over two sets
  # of rows, and picking it would read only one of them.
  if (anyDuplicated(labels)) {
    clash <- labels[duplicated(labels)]
    stop("[campus_choices.R] cedar_campus_choices(): ", col, " spells one campus more than one way (",
         paste(values[labels %in% clash], collapse = ", "), "); name the spellings in campuses.csv or fix the data")
  }
  stats::setNames(values, labels)
}
