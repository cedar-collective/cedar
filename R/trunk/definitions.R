# Shared, versioned explanatory records. This is metadata, not a second
# implementation of the calculations. Both Shiny and Jekyll read the same YAML.
# Historical versions are retained so an older app can link to its own rules.

validate_definition_registry <- function(registry) {
  scalar_text <- function(x) {
    is.character(x) && length(x) == 1L && !is.na(x) && nzchar(trimws(x))
  }
  fail <- function(message) stop("Definition registry: ", message, call. = FALSE)
  if (!identical(registry$schema_version, 1L)) fail("unsupported schema_version")
  if (!is.list(registry$definitions) || !length(registry$definitions)) {
    fail("definitions must be a nonempty list")
  }
  required <- c("version", "title", "summary", "population", "unit",
                "numerator", "denominator", "campus", "time_window",
                "exclusions", "guide")
  ids <- character()
  for (definition in registry$definitions) {
    if (!scalar_text(definition$id) ||
        !grepl("^[a-z][a-z0-9-]*$", definition$id)) fail("invalid id")
    ids <- c(ids, definition$id)
    if (!scalar_text(definition$current_version)) fail("missing current_version")
    if (!is.character(definition$plain) || !length(definition$plain) ||
        !all(vapply(definition$plain, scalar_text, logical(1)))) fail(paste(definition$id, "has no plain text"))
    if (!is.list(definition$versions) || !length(definition$versions)) fail("missing versions")
    versions <- character()
    for (record in definition$versions) {
      if (!all(vapply(required, function(key) scalar_text(record[[key]]), logical(1)))) {
        fail(paste(definition$id, "has missing or empty required fields"))
      }
      if (!grepl("^[0-9]+\\.[0-9]+\\.[0-9]+$", record$version)) fail("invalid version")
      if (!grepl("^users/[a-z0-9-]+(#[a-z0-9-]+)?$", record$guide)) fail("invalid guide")
      versions <- c(versions, record$version)
      if (!is.character(record$limitations) || !length(record$limitations) ||
          !all(vapply(record$limitations, scalar_text, logical(1)))) fail("missing limitations")
      if (!is.list(record$implementation) || !length(record$implementation)) fail("missing implementation")
      for (source in record$implementation) {
        if (!scalar_text(source$file) || !grepl("^R/[a-z-]+/[a-z0-9-]+\\.R$", source$file) ||
            !is.character(source$functions) || !length(source$functions) ||
            !all(vapply(source$functions, scalar_text, logical(1)))) fail("invalid implementation reference")
      }
    }
    if (anyDuplicated(versions)) fail(paste(definition$id, "has duplicate versions"))
    if (!definition$current_version %in% versions) fail("current_version does not exist")
  }
  if (anyDuplicated(ids)) fail("duplicate definition ids")
  invisible(registry)
}

# ── Section concepts ──────────────────────────────────────────────────────────
# docs/_data/concepts.yml: one plain paragraph a section, keyed <page>.<section>.
# The app shows it at the top of the section's "How this is counted" dialog.

read_section_concepts <- function(path) {
  if (!file.exists(path)) stop("Section concepts not found: ", path, call. = FALSE)
  file <- read_utf8_yaml(path)
  if (!identical(file$schema_version, 1L)) stop("Section concepts: unsupported schema_version", call. = FALSE)
  concepts <- file$concepts
  ok <- is.list(concepts) && length(concepts) > 0L && !is.null(names(concepts)) &&
    all(grepl("^[a-z][a-z0-9-]*\\.[a-z][a-z0-9-]*$", names(concepts))) && !anyDuplicated(names(concepts)) &&
    all(vapply(concepts, function(x) is.character(x) && length(x) == 1L && nzchar(trimws(x)), logical(1)))
  if (!ok) stop("Section concepts: every entry is <page>.<section> with one paragraph of text", call. = FALSE)
  vapply(concepts, trimws, character(1))
}

#' A section's concept paragraph; an unknown id is an error, never blank text
cedar_section_concept <- function(id, concepts = CEDAR_SECTION_CONCEPTS) {
  if (length(id) != 1L || is.na(id) || !id %in% names(concepts)) {
    stop("Unknown section concept: ", paste(id, collapse = ", "), " (docs/_data/concepts.yml)", call. = FALSE)
  }
  concepts[[id]]
}

read_definition_registry <- function(path) {
  if (!file.exists(path)) stop("Definition registry not found: ", path, call. = FALSE)
  registry <- read_utf8_yaml(path)
  validate_definition_registry(registry)
  registry
}

cedar_definition <- function(id, version = NULL, registry = CEDAR_DEFINITIONS) {
  ids <- vapply(registry$definitions, `[[`, character(1), "id")
  if (length(id) != 1L || is.na(id) || !id %in% ids) {
    stop("Unknown definition id: ", paste(id, collapse = ", "), call. = FALSE)
  }
  definition <- registry$definitions[[match(id, ids)]]
  if (is.null(version)) version <- definition$current_version
  versions <- vapply(definition$versions, `[[`, character(1), "version")
  if (length(version) != 1L || is.na(version) || !version %in% versions) {
    stop("Unknown definition version for ", id, ": ", paste(version, collapse = ", "), call. = FALSE)
  }
  record <- definition$versions[[match(version, versions)]]
  record$id <- id
  record$anchor <- paste0(id, "-v", gsub(".", "-", version, fixed = TRUE))
  record
}

#' What a metric is, in a chair's words: the paragraphs a dialog shows
#'
#' They describe the current version. The record's own fields (summary,
#' population, numerator, limitations) are the analyst's account, on the docs
#' site; a page never shows them.
#' @param id A definition id.
#' @return A character vector, one item a paragraph.
cedar_definition_plain <- function(id, registry = CEDAR_DEFINITIONS) {
  cedar_definition(id, registry = registry)
  ids <- vapply(registry$definitions, `[[`, character(1), "id")
  registry$definitions[[match(id, ids)]]$plain
}

#' The first of those paragraphs: a page's or a section's visible sentence
cedar_definition_summary <- function(id) cedar_definition_plain(id)[[1]]

# ── Sentences the method dialogs share ────────────────────────────────────────
# The same thing said the same way on every page
# (docs/developers/shiny-modules.md#the-words-in-a-method-dialog).

# What a DFW is. A page with the switch that lets C- and D pass says so itself.
METHOD_DFW_WORDS <- paste(
  "A DFW is a D, an F or a withdrawal after the drop deadline. It also includes C- and any other grade that does not count",
  "as passing, such as an incomplete. Courses dropped early, audits, and courses with no grade yet are not counted.")

#' How a page decides that a line is rising or falling (compute_rate_trend())
#'
#' @param min_terms The terms a line needs.
#' @param line What is judged, as the sentence names it.
#' @return One paragraph.
method_trend_words <- function(min_terms = 3L, line = "a line") {
  paste0("To decide whether ", line, " is rising or falling, we fit a straight line through its terms. We call it rising or ",
         "falling only when the yearly change is larger than both chance and the line's usual ups and downs would explain ",
         "(more than two standard errors). This takes at least ", min_terms, " terms.")
}

# What a classification group is, for a method note: the one statement, for
# every page that sets students in the group they began a term in
# (student_term_group(by = "classification")). Full sentences.
cedar_classification_note <- function() {
  paste("The group is where the student stood when the term began: the registrar's classification at the end of their",
        "previous term, which goes by credits earned and includes transfer credit.",
        "New students are in their first term at their level, whether they came straight from high school or transferred.",
        "Not known means we have no record of the previous term.")
}

# What "Chance alone" means wherever a page shows a gap between two rates
# (rate_gap_chance(), R/branches/comparison.R), for the section's "How this is
# counted". Full sentences.
cedar_gap_chance_note <- function() {
  paste("Chance alone is how far a gap could move just from which students happened to be counted",
        "(two standard errors of the difference). A gap no larger than that is marked as one that could be chance.")
}

# What the ± after a gap is, wherever a page shows a gap between two rates
# with one ("+5.2 ± 3.1", fmt_points(chance =)), for the section's "How this
# is counted". Full sentences.
cedar_plus_minus_note <- function() {
  paste("The \u00b1 after a gap is how far the gap could move just from which students happened to be counted",
        "(two standard errors of the difference). A gap smaller than its \u00b1 could be chance.")
}

# How far the records go, for the "How current this is" part of a dialog.
method_records_through <- function(edges) {
  paste0("Registration records are complete through ", fmt_term(edges[["last_enrolled_complete"]]), ".")
}
method_grades_through <- function(edges) paste0("Grades are in through ", fmt_term(edges[["last_graded"]]), ".")
