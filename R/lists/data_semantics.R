# CEDAR-PLATFORM: registry mechanism; its ENTRIES are institution-specific
# data_semantics.R — what CEDAR knows about its own data that the data does not say.
#
# Banner records facts. It does not record that a code changed meaning, that a
# program used a major code for intent rather than admission, or that two tables
# name the same thing differently. Those are things people learn once, usually
# the hard way, and then have to remember forever.
#
# This is where they get written down, as DATA rather than as an exception coded
# into whichever surface tripped over it first. A caveat recorded here is
# available to every consumer; a caveat coded into one cone is available to that
# cone, until someone rewrites it.
#
# ── The one hard rule ─────────────────────────────────────────────────────────
#
# ANNOTATE, NEVER MUTATE. An entry here explains what a value means. It must
# never be used to rewrite rows so they mean something else. Recoding historical
# Radiologic Sciences majors as pre-majors, for instance, would assert a
# per-student fact the data does not support -- some of those students really
# were admitted -- and would silently change nine years of numbers with no trace.
# Marking the range as intent-coded is honest; rewriting it is fabrication.
#
# ── What belongs here, and what does not ──────────────────────────────────────
#
#   Belongs:      a code's meaning changed at a known term; a program's major
#                 code records intent rather than admission; two tables that
#                 look joinable are not; a value that is a snapshot rather than
#                 a per-term fact.
#
#   Does NOT:     a mapping ERROR -- that is wrong data, and belongs in
#                 institution/<id>/*.csv where it can be corrected retroactively.
#                 Nor a DERIVED measure: "which students were admitted" is not
#                 recorded anywhere, so no annotation can supply it. That needs
#                 a computed proxy and is genuinely code.
#
#   Also not:     rules governing what an analysis may DO, as opposed to what a
#                 value MEANS. The field-reliability contract (AGENTS.md) is
#                 deliberately rules-plus-tests rather than a registry entry,
#                 because it constrains analyses, not values.
#
# ── Entry shape ───────────────────────────────────────────────────────────────
#
#   id           stable slug, referenced by tests and surfaces
#   kind         "semantic_break" | "intent_coding" | "join_hazard" | "pull_snapshot"
#   summary      one line, safe to show a reader verbatim
#   scope        list(table, column, values) -- what the entry is about
#   terms        list(from, through) -- inclusive bounds, NA for open-ended
#   effect       "warn" (surface a caveat) | "exclude" (drop from an analysis)
#   detail       the full explanation, for a developer or a methodology panel
#   evidence     the measurement that established it, so it can be rechecked
#   recorded_on  when it was written down

CEDAR_DATA_SEMANTICS <- list(

  list(
    id = "rads-major-code-records-intent",
    kind = "intent_coding",
    summary = paste(
      "Before Fall 2026, the Radiologic Sciences major code recorded intent to",
      "enter the program, not admission to it. Outcome mixes for this program",
      "measure an admission funnel, not attrition from an admitted cohort."
    ),
    scope = list(table = "cedar_programs", column = "major_code", values = "RADS"),
    terms = list(from = NA_integer_, through = 202610L),
    effect = "warn",
    detail = paste(
      "The pre-major code FRAD first appears in 202660. Before that every",
      "student intending Radiologic Sciences was carried as a declared RADS",
      "major, so the population conflates 'wants this program' with 'was",
      "admitted to it'. A Pathways population for this program therefore shows",
      "roughly a third switched out and a third stopped out, which is the",
      "admission ratio rather than students failing out. From 202660 the two",
      "are separable through is_pre_major; before it they are not, and no",
      "annotation can separate them -- that needs a derived admission proxy."
    ),
    evidence = paste(
      "143-189 declared RADS majors per recent term against 13-19 degrees",
      "awarded per year, steady across 2018-2026. FRAD first appears 202660",
      "(40 students), reaching 194 by 202680 against 35 declared."
    ),
    recorded_on = "2026-09-09"
  ),

  list(
    id = "phrd-undergraduate-pre-pharmacy",
    kind = "semantic_break",
    summary = paste(
      "Before Spring 2025, undergraduates carrying the Doctor of Pharmacy code",
      "were pre-pharmacy students, not doctoral candidates. From 202580 they",
      "carry FPHS instead."
    ),
    scope = list(table = "cedar_programs", column = "major_code", values = "PHRD"),
    terms = list(from = NA_integer_, through = 202510L),
    effect = "warn",
    detail = paste(
      "transform_programs() encodes this as an is_pre_major condition:",
      "major_code == 'PHRD' & student_level in ('UG','NG'). The rule is correct",
      "and stays where it is -- deriving a stored column is not something an",
      "annotation can do -- but the REASON it exists belongs here, where a",
      "reader of any PHRD figure can find it. Counting undergraduate PHRD rows",
      "as doctoral students overstates the professional programme and",
      "understates its pipeline."
    ),
    evidence = paste(
      "The code switched to FPHS at 202580; the transform's condition names",
      "202580 as the boundary and this entry bounds at the preceding term."
    ),
    recorded_on = "2026-09-09"
  ),

  list(
    id = "degrees-programs-name-mismatch",
    kind = "join_hazard",
    summary = paste(
      "cedar_degrees and cedar_programs use different program-name",
      "vocabularies. Join them on major_code, never on program_name."
    ),
    scope = list(table = "cedar_degrees", column = "program_name", values = NA_character_),
    terms = list(from = NA_integer_, through = NA_integer_),
    effect = "warn",
    detail = paste(
      "Only 3 of 303 distinct program_name values in cedar_degrees appear in",
      "cedar_programs$program_name. A join on program_name therefore returns",
      "almost nothing while erroring on nothing -- the failure mode is an empty",
      "or tiny result that looks like a real finding. major_code joins cleanly.",
      "Note also that cedar_degrees carries multiple award rows per student and",
      "mixes award levels, so count distinct students and filter award_category",
      "before comparing degrees to an undergraduate major headcount."
    ),
    evidence = paste(
      "3/303 name overlap measured 2026-09-09. NURS shows 3,026 degree rows",
      "for 1,007 distinct students across three award categories."
    ),
    recorded_on = "2026-09-09"
  ),

  list(
    id = "classification-counts-graded-terms",
    kind = "pull_snapshot",
    summary = paste(
      "A report's classification counts the term's own credits once its grades",
      "post: a term pulled after its grades says where students stood at its",
      "end, one pulled before them where they stood at its start, a step lower."
    ),
    # The undergraduate labels: the registrar's step is its 30/60/90
    # earned-hour thresholds. Listed, so a note asked for by program code
    # never carries it.
    scope = list(table = "cedar_programs", column = "student_classification",
                 values = c("Freshman, 1st Yr, 1st Sem", "Freshman, 1st Yr, 2nd Sem", "Sophomore, 2nd Yr",
                            "Junior, 3rd Yr", "Senior, 4th Yr")),
    terms = list(from = NA_integer_, through = NA_integer_),
    effect = "warn",
    detail = paste(
      "The registrar classifies on the hours a student has earned through the",
      "term, as far as its grades have posted when the report is pulled, and",
      "never a later term's: Fall 2023 rows pulled in 2026 still say where",
      "students stood at the end of Fall 2023. Academic studies and the class",
      "list print it alike. As pulled for production, measured 2026-12-08:",
      "academic studies for Summer 2025 (pulled 2025-05-31) and Fall 2025",
      "(2025-11-06) before their grades, every other past term after; the class",
      "lists of 201880, 201910, 201960 and 202680 before theirs. The build",
      "judges each pull from its own rows (term credits earned, final grades),",
      "so this list is a record, not an input. cedar_student_terms reads every",
      "term at its start, the end of the student's previous term from a pull",
      "after that term's grades (student_classification, classification_source),",
      "and keeps the report's value as classification_as_pulled. ISSUES I92."
    ),
    evidence = paste(
      "Rows pulled after their term's grades match the registrar's 30/60/90",
      "earned-hour thresholds on hours earned through the term 87-97%; rows",
      "pulled before them match the hours at the start 82-92%. Among students",
      "who fell four or more credits short of their load, hours earned through",
      "the term fit 91-97% against hours registered 76-89%."
    ),
    recorded_on = "2026-12-08"
  ),

  list(
    id = "delivery-code-pandemic-terms",
    kind = "semantic_break",
    summary = paste(
      "From Spring 2020 through Spring 2021 the schedule's delivery code does",
      "not show the move to remote teaching: it lists those terms as it lists",
      "the ones before them. In those terms a section's delivery is how it was",
      "listed, not how it met."
    ),
    scope = list(table = "cedar_sections", column = "delivery_method", values = NA_character_),
    terms = list(from = 202010L, through = 202110L),
    effect = "warn",
    detail = paste(
      "A section's delivery_method is set when the schedule is built. The",
      "share of attempts in sections listed in person (web enhanced, or no",
      "method recorded) is level from Fall 2019 through Spring 2021, the terms",
      "taught largely by remote instruction; the code starts to move in Summer",
      "2021, when hybrid first holds more than a sliver. A comparison of",
      "delivery across those terms, or of an in-person and an online rate",
      "inside them, compares listings. Nothing is rewritten: Course Formats",
      "shows the note when the terms it reads reach into the range. That",
      "teaching was largely remote in Fall 2020 and Spring 2021 is not in the",
      "data and is not confirmed with the Registrar."
    ),
    evidence = paste(
      "Attempts at the main and online campuses in sections listed in person,",
      "measured 2026-12-12: Fall 2019 77.2%, Spring 2020 75.5%, Fall 2020",
      "76.3%, Spring 2021 78.0%; Fall 2021 60.0% with 12.4% hybrid."
    ),
    recorded_on = "2026-12-12"
  )
)


cedar_data_semantics <- function(kind = NULL) {
  entries <- CEDAR_DATA_SEMANTICS
  if (is.null(kind)) return(entries)
  Filter(function(entry) entry$kind %in% kind, entries)
}


#' Semantic annotations that apply to a table, optionally narrowed
#'
#' @param table CEDAR table name, e.g. "cedar_programs".
#' @param values Optional codes/values in scope; an entry whose scope names
#'   specific values matches only when one of them is present.
#' @param terms Optional term codes; an entry with term bounds matches only when
#'   at least one term falls inside them.
#' @return A list of matching entries.
cedar_semantic_notes <- function(table, values = NULL, terms = NULL) {
  if (length(table) != 1L || is.na(table)) {
    stop("[data_semantics.R] One table name is required.", call. = FALSE)
  }
  Filter(function(entry) {
    if (!identical(entry$scope$table, table)) return(FALSE)
    scoped <- entry$scope$values
    if (!is.null(values) && length(scoped) > 0 && !all(is.na(scoped))) {
      if (!any(values %in% scoped)) return(FALSE)
    }
    if (!is.null(terms) && length(terms) > 0) {
      from <- entry$terms$from
      through <- entry$terms$through
      in_range <- rep(TRUE, length(terms))
      if (!is.na(from)) in_range <- in_range & terms >= from
      if (!is.na(through)) in_range <- in_range & terms <= through
      if (!any(in_range)) return(FALSE)
    }
    TRUE
  }, CEDAR_DATA_SEMANTICS)
}


#' Render semantic notes as reader-facing caveat lines
#'
#' Returns the `summary` of each note, which is written to be shown verbatim.
cedar_semantic_caption <- function(notes) {
  if (length(notes) == 0) return(character(0))
  vapply(notes, function(entry) entry$summary, character(1))
}
