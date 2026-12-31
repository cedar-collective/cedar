# CEDAR-PLATFORM: reads and validates an institution's mapping files
# institution_files.R
#
# An institution describes its own units, subjects and colleges in plain CSV
# files under institution/<id>/, so adopting CEDAR means editing reviewed text
# files rather than code. See docs/developers/architecture-decisions.md, ADR-002.
#
# This file holds the mechanism only. It knows the file names and their
# columns; it contains no institution's codes. Sourced before any list that
# reads institution files, because R/lists loads before R/trunk.
#
# Every problem fails loudly with every problem listed at once: a malformed
# mapping file silently assigns students to the wrong unit, which is the
# failure this design exists to prevent.

# Which institution's files to load. An environment variable rather than a
# config.R setting because config.R is not committed and CI, the demo stack and
# the transform run without one. UNM is the documented default.
cedar_institution_id <- function() {
  id <- Sys.getenv("CEDAR_INSTITUTION", unset = "unm")
  if (!grepl("^[a-z0-9_-]+$", id)) {
    stop("[institution_files.R] CEDAR_INSTITUTION must be a lowercase directory ",
         "name under institution/, got: '", id, "'")
  }
  id
}

# The repository root. Callers set one of two names: cedar_base_dir (the app,
# tests, cedar-repl) or cedar_root (the transform when run as a script). They
# are found through the calling frames because these lists are sourced from
# inside load_funcs() and transform_to_cedar().
.cedar_mapping_base <- function() {
  # The base load_funcs() was given, first. Looking names up the calling
  # frames found a global cedar_base_dir first -- a sourced file runs in the
  # global environment -- and production's config.R sets it to a host path
  # that does not exist inside the container (ISSUES.md I14).
  recorded <- getOption("cedar.base_dir")
  if (!is.null(recorded)) return(recorded)
  for (nm in c("cedar_base_dir", "cedar_root")) {
    v <- dynGet(nm, ifnotfound = NULL)
    if (!is.null(v)) return(v)
  }
  getwd()
}

cedar_institution_dir <- function(base_dir = .cedar_mapping_base(),
                                  id = cedar_institution_id()) {
  dir <- file.path(base_dir, "institution", id)
  if (!dir.exists(dir)) {
    stop("[institution_files.R] No mapping files for institution '", id,
         "' at ", dir, ". Set CEDAR_INSTITUTION or create the directory.")
  }
  dir
}

# The files and the columns each must have, in order.
# The columns of both succession files, course_code_history.csv and
# program_code_history.csv.
CEDAR_CODE_HISTORY_COLUMNS <- c("kind", "from_code", "to_code", "effective_term", "scope",
                                "basis", "status", "evidence", "notes")

CEDAR_MAPPING_FILE_SPECS <- list(
  # source_names: every other spelling or former code a source uses for the
  # college, `|`-separated ("College of Education|ED" for EH).
  colleges = c("college_code", "college_name", "source_names"),
  # college_code: the unit's home college. Programs reach their college through
  # their unit (ADR-002, "Colleges are mapped, not read"). kind: department,
  # program, or college -- a college-wide unit owns courses no department does
  # (ASCW, "Arts & Sciences (college-wide)").
  units    = c("unit_code", "unit_name", "college_code", "kind", "notes"),
  # in_college / in_level: blank, or the one source section college / course
  # level (lower, upper, grad) the row applies to. The most specific matching
  # row wins. college_code: blank, or the college credited with these courses
  # when it is not the unit's home college (undergraduate GLNS courses are
  # University College's; graduate ones Graduate Studies'). status: only
  # confirmed rows map a subject; a proposed row is the mapping assistant's
  # suggestion, with its evidence.
  subjects = c("subject_code", "in_college", "in_level", "unit_code", "college_code",
               "status", "evidence", "notes"),
  # in_college: blank, or the one college where this row applies instead of the
  # code's every-college row. college_code: blank, or this program's college
  # when it differs from its unit's. accelerated_online: TRUE for a program
  # whose students take their classes in sections of their own, on a calendar
  # of their own (an accelerated online program), stated per code like
  # is_pre_major and read through accelerated_online_codes(); FALSE otherwise.
  programs = c("program_code", "in_college", "program_name", "unit_code",
               "college_code", "is_pre_major", "leads_to", "accelerated_online",
               "basis", "status", "evidence", "notes"),
  # Which code replaced which (ADR-001 step 4): one row per succession.
  # effective_term: the first term the new code was in use. A proposed row is
  # a candidate, with its evidence. An annotation: a row never rewrites a
  # saved row to the new code.
  # Courses. kind: subject (every course of the subject kept its number: SOC
  # 371 became SOCI 371) or course (one course renumbered: MGMT 340 became
  # ACCT 3401). scope is blank. Confirmed rows reach the course dimension
  # (course_id).
  course_code_history = CEDAR_CODE_HISTORY_COLUMNS,
  # Degree programs. kind is program. scope: blank for a whole succession, or
  # a partial one (undergraduate PHRD to FPHS) in words. Confirmed whole rows
  # join two programs into one (program_successions, read by populations and
  # the Pathways program choices).
  program_code_history = CEDAR_CODE_HISTORY_COLUMNS,
  settings = c("setting", "value")
)

# What each succession file's rows are about, and how one was established.
CEDAR_CODE_HISTORY_KINDS <- list(course_code_history = c("subject", "course"),
                                 program_code_history = "program")
#   section_crn: the same section carries the old code on the schedule and the
#     new one on the class list (Banner back-applies a renamed subject).
#   title_match: the old code's title reappears under the new code after the
#     old one retired everywhere.
#   catalog: the catalog records the renumbering.
#   decided: a hand decision, with the reason in notes.
CEDAR_CODE_HISTORY_BASES <- c("section_crn", "title_match", "catalog", "decided")

# Settings every institution must declare in settings.csv.
#   mapping_files_url: where people edit these files -- a GitHub "blob" URL for
#   the institution's directory, e.g. https://github.com/<org>/<repo>/blob/main/institution/<id>.
#   The Admin > Mappings page links each row needing a decision to its line.
#   source_files_url: the same repository's root, as a GitHub "blob" URL, for
#   links to platform files.
CEDAR_REQUIRED_SETTINGS <- c("mapping_files_url", "source_files_url")
# Optional settings.
#   source_values_without_college: `|`-separated source college values that
#   deliberately name no college (UNM's "Non-Degree Status"), so the mapping
#   audit does not list them as unknown.
#   projection_history_start_term: the first term (YYYYSS) enrollment
#   projections read history from, so an earlier regime (UNM: the pandemic
#   terms before Spring 2022) cannot shape accuracy or selection. Without it the
#   projection builder stops; the app still loads.
#   intersession_parts_of_term: `|`-separated part-of-term codes for sessions
#   that run after a term's regular sessions (UNM's December intersession,
#   INT). Enrollment projections leave them out. Without it, none are.
#   topics_title_labels: `|`-separated labels a section title opens with when
#   the course number is a topics slot, taught under a different title each
#   time (UNM's "T:" and "ST:", special topics). Each ends in a colon. Read by
#   is_topics_course(); without it, no title marks a topics course.
CEDAR_OPTIONAL_SETTINGS <- c("source_values_without_college", "projection_history_start_term",
                             "intersession_parts_of_term", "topics_title_labels")

CEDAR_UNIT_KINDS <- c("department", "program", "college")
# Course levels as cedar_sections$level records them.
CEDAR_COURSE_LEVELS <- c("lower", "upper", "grad")
# What a page calls each level.
CEDAR_COURSE_LEVEL_LABELS <- c(lower = "Lower division", upper = "Upper division", grad = "Graduate")

# Configuration files: the institution's own lists that platform code reads
# through a named constant (AGENTS.md, "Platform vs institution"). Each is read
# and validated by the R/lists file that builds its constant, at load, so a
# malformed file stops the app with every problem listed. They are not part of
# read_institution_mappings(), which is the set the transform decides units and
# colleges from.
CEDAR_CONFIG_FILE_SPECS <- list(
  catalog_scan_sources = c("source_id", "provider", "landing_url", "api_base", "level_field",
    "undergraduate_level", "graduate_level", "untyped_minor_fields", "untyped_exclusion_fields"),
  catalog_scan_credentials = c("degree_type", "scope"),
  catalog_scan_fields = c("field", "phase"),
  # Versioned, explicitly partial catalog snapshots; never student degree audits.
  # degree_code is the Banner degree (BA, BS, BSME); program_codes are the
  # Banner program codes (degree-major-college, `|`-separated, pre-majors
  # included) of the students the degree describes. A program name alone
  # cannot tell Psychology's B.A. from its B.S.; the program code can.
  degree_catalogs = c("catalog_id", "program_name", "degree_label", "degree_code", "program_codes",
                      "catalog_year", "source_url", "retrieved_on", "coverage", "notes"),
  # The catalog row of a program with a catalog reading and no hand-built
  # board, in degree_catalogs' columns: read only by
  # scripts/compile-degree-interpretations.R, which writes the compiled board
  # with it to degree_drafts/. Its Banner codes are a decision, made here.
  degree_reading_catalogs = c("catalog_id", "program_name", "degree_label", "degree_code", "program_codes",
                              "catalog_year", "source_url", "retrieved_on", "coverage", "notes"),
  # A rule tree. Parent/child groups preserve alternatives and course bundles.
  degree_rules = c("rule_id", "catalog_id", "parent_id", "phase", "area",
                   "target_course", "label", "operator", "minimum", "min_grade",
                   "review_status", "detail"),
  degree_rule_courses = c("rule_id", "subject_course", "course_title", "credits"),
  # A compiled board's provenance (institution/<id>/degree_drafts/, beside the
  # board's own rows in the files above): the reading, its staged proposal and
  # the catalog analysis it was compiled with.
  degree_drafts = c("catalog_id", "program_id", "reading", "packet_key", "unit_key", "proposal_key",
                    "reading_sha256", "analysis", "compiled_on"),
  # Every open item of every latest reading, board or not, with its catalog
  # passage (degree_reading_question_rows()), and every issue an earlier
  # reading raised that the status table names; written beside the drafts.
  # `reading_file_sha256` is the whole file's, triage included. Items sharing
  # a reading and an `issue` are one problem; the item that leads it carries
  # the write-up (`headline` to `on_map`). `still_open` is FALSE for an issue
  # an earlier reading raised (carry_catalog_issues()).
  degree_reading_questions = c("reading", "reading_file_sha256", "program_id", "program_title", "catalog_url",
                               "catalog_id", "item", "kind", "label", "question", "block_id", "section",
                               "passage", "issue", "headline", "problem", "why", "on_map", "still_open"),
  # The catalog's own words behind each issue, and the page they are on
  # (degree_reading_quote_rows(), catalog_total_conflict_quotes()). A
  # `quote_kind` "passage" is words found on the page as they stand; a "field"
  # is a record field, found as its heading (the end of `section`) followed by
  # its value, and an empty one is a heading the page leaves out
  # (tests/e2e/check-catalog-quotes.mjs).
  degree_reading_quotes = c("program_id", "reading", "issue", "block_id", "section", "quote", "quote_kind", "catalog_url"),
  # Where each catalog issue stands, one row per issue whose status was
  # decided (institution/<id>/catalog_interpretations/, beside the readings;
  # read_catalog_issue_status()). An issue is named by its program, the
  # reading that raised it ("" for the catalog scan's degree total) and its
  # key there. `cedar_status` and `catalog_status` are recorded codes of
  # CATALOG_ISSUE_CEDAR_STATUSES / CATALOG_ISSUE_CATALOG_STATUSES, or "" to
  # leave that side as no row would; each set code has its note, and
  # `decided` is the day, YYYY-MM-DD.
  catalog_issue_status = c("program_id", "reading", "issue", "cedar_status", "cedar_note",
                           "catalog_status", "catalog_note", "decided"),
  # Authored semester templates, selected prerequisite routes and starting points.
  degree_roadmap_nodes = c("catalog_id", "node_id", "track", "code", "title", "credits",
                            "semester", "kind", "bundle", "detail", "source_url", "course_level", "row_group", "requirement_summary"),
  degree_roadmap_links = c("catalog_id", "from", "to", "timing", "detail", "source_url", "evidence_id"),
  degree_roadmap_courses = c("catalog_id", "node_id", "subject_course"),
  # Options are OR choices; rows sharing option_id are required AND components.
  degree_roadmap_options = c("catalog_id", "node_id", "option_id", "minimum", "subject_course", "course_title",
                              "credits_min", "credits_max", "source_url", "evidence_id", "requisite_evidence_id"),
  degree_catalog_evidence = c("evidence_id", "catalog_year", "source_type", "source_url",
                               "section", "quote", "retrieved_on", "review_status", "note"),
  degree_roadmap_basis = c("catalog_id", "node_id", "basis", "evidence_id", "explanation"),
  degree_roadmap_plans = c("catalog_id", "degree_credit_target", "normal_load", "max_load",
                           "baseline_semesters", "evidence_id", "assumption", "upper_level_from_semester",
                           "senior_level_from_semester",
                           "allowance_slot_credits", "gen_ed_source_url",
                           # A program's own Gen Ed area minimums where its page names them,
                           # "I:9|III:8"; empty for the University's (degree_gen_ed_area_minimums()).
                           "gen_ed_area_minimums"),
  # opens: TRUE on the one start of each track the Degree Explorer pickers open on.
  degree_roadmap_starts = c("track", "start_id", "label", "node_ids", "completed_degree_credits", "opens"),
  degree_roadmap_math_routes = c("catalog_id", "start_id", "label", "node_ids"),
  degree_roadmap_conditions = c("condition_id", "catalog_id", "node_id", "kind", "minimum",
                                 "eligible_node_ids", "label", "evidence_id"),
  # kind: main (exactly one), online (at most one) or branch. default_scope:
  # TRUE for the campuses a filter bar selects by default (CEDAR_CAMPUS_DEFAULT).
  # campus_name may be blank for a code whose expansion is not documented; it
  # then displays as the bare code rather than a guessed name.
  # source_names: every other spelling the exports use for the campus,
  # |-separated (academic studies says "Albuquerque/Main" where the class list
  # says ABQ). A value may name only one campus.
  campuses = c("campus_code", "campus_name", "kind", "default_scope", "source_names"),
  # Student level codes as the class list carries them, the readable name, and
  # every other spelling the exports use (academic studies says "Graduate/GASM"
  # where the class list says GR). A value may name only one level.
  student_levels = c("level_code", "level_name", "source_names"),
  # Each student classification as cedar_student_terms carries it, and the
  # stage of study it belongs to: stage is the stage's place in order (1 the
  # earliest), stage_label its name as a reader sees it, the same on every row
  # of the stage. Several classifications may share a stage. A classification
  # with a blank stage is in none (high-school students taking a course); one
  # the file does not list is in none either, and a page lists both under
  # their own names. Read by student_term_group().
  student_classifications = c("classification", "stage", "stage_label"),
  # One row for each leading digit 0-9 of a course number; level is one of
  # CEDAR_COURSE_LEVELS. The rule is keyed on the leading digit, whatever the
  # number's length (ISSUES.md I5).
  course_levels = c("leading_digit", "level"),
  # One row per (area, course). area is the institution's area number;
  # area_name its name, the same on every row of the area. A course listed
  # under two areas counts under the first listed.
  gen_ed_courses = c("area", "area_name", "subject_course"),
  # Courses left out of course lists and reviews when opt$uel = TRUE: thesis,
  # dissertation, honors-credit, independent study and the like. notes is free
  # text for why.
  excluded_courses = c("subject_course", "notes"),
  # One row per (group, program code). description is the same on every row of
  # a group and is shown as the selector's option label. default_for names the
  # surfaces this group is preselected on, |-separated from
  # CEDAR_POPULATION_GROUP_SURFACES; each surface at most once across the file.
  # A group lists declared program codes from programs.csv, never names (one
  # Banner name covers several programs): a renamed program's other codes join
  # through program_code_history.csv and its pre-majors through leads_to
  # (population_group_major_codes()).
  population_groups = c("group", "description", "default_for", "program_code"),
  # Enrollment-projection monitoring scopes. campuses: |-separated codes from
  # campuses.csv, the market the group projects (branch campuses never enter
  # it). include_gen_ed: TRUE adds every gen_ed_courses.csv course to the group,
  # except the courses of the areas in exclude_gen_ed_areas (|-separated area
  # numbers, blank = none); a course of an excluded area the group still wants
  # is named in projection_courses.csv. market_id names the planning market
  # saved on every row (the campus policy's documented exception).
  projection_groups = c("group_id", "label", "description", "market_id", "campuses",
                        "include_gen_ed", "exclude_gen_ed_areas"),
  # Courses named explicitly in a group, beyond include_gen_ed. always_monitored
  # TRUE skips the pressure screen. history_start_term and retention_min_terms
  # are per-course overrides of the model window and the first-day-retention
  # minimum (blank = the model default); a course's override is the same in
  # every group that names it.
  projection_courses = c("group_id", "subject_course", "always_monitored",
                         "history_start_term", "retention_min_terms"),
  # Course sequences: from_course is the course taken the term before
  # to_course (Composition I before II). A projection carries a listed
  # predecessor's enrollment change into the next course at that pair's own
  # measured rate, apart from the pooled feeders. notes is free text for why.
  projection_sequences = c("from_course", "to_course", "notes"),
  # Intended sequels: to_course is the course the curriculum means a student
  # of from_course to take next, one per course. Read for a page's default
  # later course; it changes no forecast (that is projection_sequences).
  course_sequels = c("from_course", "to_course", "notes"),
  # Text maps for exports that carry a name but no code. program_names: a
  # program name as a source writes it (without any "Pre-" prefix) to the
  # program code the transform fills in when the export has none.
  program_names = c("program_name", "program_code"),
  # A variant or historical program name to the canonical program_name
  # stored in cedar_programs (Banner rename artifacts, X-prefix variants).
  program_name_aliases = c("source_name", "program_name"),
  # Section titles of one course that name the same topic in words the
  # wording-blind key (topic_title_key()) cannot match: a typo, an
  # abbreviation, a title cut short at the schedule's length limit.
  # subject_course is the code the schedule lists the sections under; title is
  # a title as the schedule printed it; topic is the title its sections are
  # counted with. notes is free text for why. Read by R/lists/topic_titles.R.
  topic_titles = c("subject_course", "title", "topic", "notes"),
  # One row per hold code of the Student Holds report: its name, whether it
  # stops a student registering (TRUE, FALSE, or blank while nobody has said),
  # what kind of hold it is (CEDAR_HOLD_KINDS, or blank), where the answer came
  # from (a URL, or who said so and when; required once the answer is given),
  # and a note. Read by R/lists/hold_codes.R; Bird's Eye > Holds shows it.
  hold_codes = c("hold_code", "hold", "blocks_registration", "kind", "source", "note"),
  # One row per code of a section's part of term (axis `length`) or delivery
  # method (axis `delivery`): which of the platform's formats the code is
  # (CEDAR_SECTION_FORMAT_LABELS), whether the code marks a section kept for
  # one program's own students (program_only, TRUE or FALSE: an accelerated
  # online program's sections, left out where a page says so), and a note.
  # The blank code is a section with nothing recorded on that axis. Read by
  # R/lists/section_formats.R; Bird's Eye > Course Formats shows it.
  section_formats = c("axis", "code", "format", "program_only", "note")
)
CEDAR_CAMPUS_KINDS <- c("main", "online", "branch")
# Where a population group can be the preselected choice: the Pathways major
# group selector and the projections growth scenario.
CEDAR_POPULATION_GROUP_SURFACES <- c("pathways", "scenario")

# Evidence aid for the mapping assistant (scripts/propose-mappings.R). It says
# what each source-system department means; the transform never reads it, so it
# is not part of read_institution_mappings(). unit_code holds one unit for a
# `department`, several `|`-separated candidates for a `split`, and nothing for
# a `bucket` or `non_degree`.
CEDAR_SOURCE_DEPARTMENT_SPEC <- c("source_name", "unit_code", "kind", "notes")
CEDAR_SOURCE_DEPARTMENT_KINDS <- c("department", "split", "bucket", "non_degree")

# Why a program row names the unit it does. no_unit is a decision that nothing
# owns the program (Non-Degree, Undecided) -- distinct from a code with no row,
# which nobody has looked at yet. unresolved marks a proposal the assistant
# found no evidence for; it can never be confirmed.
CEDAR_PROGRAM_BASES <- c("source_department", "subject_code", "inherited",
                         "name_match", "course_taking", "decided", "override",
                         "no_unit", "unresolved")
# Only confirmed rows assign a unit. A proposed row is a suggestion, shown for
# review, that assigns nothing.
CEDAR_PROGRAM_STATUSES <- c("confirmed", "proposed")

read_institution_file <- function(name, dir = cedar_institution_dir()) {
  spec <- if (name == "source_departments") CEDAR_SOURCE_DEPARTMENT_SPEC
          else if (name %in% names(CEDAR_MAPPING_FILE_SPECS)) CEDAR_MAPPING_FILE_SPECS[[name]]
          else CEDAR_CONFIG_FILE_SPECS[[name]]
  if (is.null(spec)) stop("[institution_files.R] Unknown mapping file: ", name)
  path <- file.path(dir, paste0(name, ".csv"))
  if (!file.exists(path)) stop("[institution_files.R] Missing mapping file: ", path)
  df <- utils::read.csv(path, colClasses = "character", na.strings = character(0),
                        check.names = FALSE, strip.white = TRUE,
                        encoding = "UTF-8")
  if (!identical(names(df), spec)) {
    stop("[institution_files.R] ", path, " must have columns ",
         paste(spec, collapse = ", "), "; found ", paste(names(df), collapse = ", "))
  }
  # One row per line: every change is then a one-line diff, and a row can be
  # linked to by its line number (row i is line i + 1). A quoted field with a
  # line break, or a blank line, breaks both.
  n_lines <- length(readLines(path, warn = FALSE, encoding = "UTF-8"))
  if (n_lines != nrow(df) + 1L) {
    stop("[institution_files.R] ", path, " has ", n_lines, " lines for ", nrow(df),
         " rows. Every row must be exactly one line: remove blank lines and line ",
         "breaks inside fields.")
  }
  df
}

# A TRUE/FALSE column as the files write it. Anything else is a problem the
# caller reports; the result is logical with NA where the value was bad.
.csv_flag <- function(x) {
  out <- rep(NA, length(x))
  out[x %in% "TRUE"] <- TRUE
  out[x %in% "FALSE"] <- FALSE
  out
}

#' Check campuses.csv
#'
#' @return The table with `default_scope` as logical, if valid. Stops listing
#'   every problem otherwise.
validate_campuses <- function(df) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  if (any(blank(df$campus_code))) problems <- c(problems, "campuses.csv: blank campus_code")
  d <- unique(df$campus_code[duplicated(df$campus_code)])
  if (length(d)) problems <- c(problems, paste("campuses.csv: duplicate campus_code", paste(d, collapse = ", ")))
  bad <- unique(df$kind[!df$kind %in% CEDAR_CAMPUS_KINDS])
  if (length(bad)) problems <- c(problems, paste0("campuses.csv: kind must be ",
                                                   paste(CEDAR_CAMPUS_KINDS, collapse = ", "), "; found ",
                                                   paste(bad, collapse = ", ")))
  n_main <- sum(df$kind == "main")
  if (n_main != 1L) problems <- c(problems, paste0("campuses.csv: exactly one campus must have kind main; found ", n_main))
  if (sum(df$kind == "online") > 1L) problems <- c(problems, "campuses.csv: at most one campus may have kind online")
  flag <- .csv_flag(df$default_scope)
  if (anyNA(flag)) problems <- c(problems, paste("campuses.csv: default_scope must be TRUE or FALSE for",
                                                 paste(df$campus_code[is.na(flag)], collapse = ", ")))
  if (!anyNA(flag) && !any(flag)) problems <- c(problems, "campuses.csv: no campus has default_scope TRUE")
  d <- .ambiguous_source_values(df$campus_code, df$campus_name, df$source_names)
  if (length(d)) problems <- c(problems, paste("campuses.csv: names more than one campus:", paste(d, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid campuses.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  df$default_scope <- flag
  df
}


#' Check student_levels.csv
#'
#' @return The table, if valid. Stops listing every problem otherwise.
validate_student_levels <- function(df) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  if (any(blank(df$level_code))) problems <- c(problems, "student_levels.csv: blank level_code")
  if (any(blank(df$level_name))) problems <- c(problems, "student_levels.csv: blank level_name")
  d <- unique(df$level_code[duplicated(df$level_code)])
  if (length(d)) problems <- c(problems, paste("student_levels.csv: duplicate level_code", paste(d, collapse = ", ")))
  d <- .ambiguous_source_values(df$level_code, df$level_name, df$source_names)
  if (length(d)) problems <- c(problems, paste("student_levels.csv: names more than one level:", paste(d, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid student_levels.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  df
}


#' Check student_classifications.csv
#'
#' @return The table with `stage` as an integer (NA for a classification in no
#'   stage), if valid. Stops listing every problem otherwise.
validate_student_classifications <- function(df) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  if (any(blank(df$classification))) problems <- c(problems, "student_classifications.csv: blank classification")
  d <- unique(df$classification[duplicated(df$classification)])
  if (length(d)) problems <- c(problems, paste("student_classifications.csv: duplicate classification", paste(d, collapse = ", ")))
  stage <- suppressWarnings(as.integer(df$stage))
  bad <- !blank(df$stage) & (is.na(stage) | stage < 1L | as.character(stage) != df$stage)
  if (any(bad)) problems <- c(problems, paste("student_classifications.csv: stage must be a whole number from 1:",
                                              paste(df$classification[bad], collapse = ", ")))
  if (any(blank(df$stage) & !blank(df$stage_label))) {
    problems <- c(problems, paste("student_classifications.csv: a label with no stage:",
                                  paste(df$classification[blank(df$stage) & !blank(df$stage_label)], collapse = ", ")))
  }
  if (any(!blank(df$stage) & blank(df$stage_label))) {
    problems <- c(problems, paste("student_classifications.csv: a stage with no label:",
                                  paste(df$classification[!blank(df$stage) & blank(df$stage_label)], collapse = ", ")))
  }
  staged <- df[!is.na(stage) & !bad, , drop = FALSE]
  staged$stage <- stage[!is.na(stage) & !bad]
  labels <- tapply(staged$stage_label, staged$stage, function(x) length(unique(x)))
  if (any(labels > 1L)) problems <- c(problems, paste("student_classifications.csv: more than one label for stage",
                                                      paste(names(labels)[labels > 1L], collapse = ", ")))
  named <- tapply(staged$stage, staged$stage_label, function(x) length(unique(x)))
  if (any(named > 1L)) problems <- c(problems, paste("student_classifications.csv: one label on more than one stage:",
                                                     paste(names(named)[named > 1L], collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid student_classifications.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  df$stage <- stage
  df$stage_label[is.na(stage)] <- NA_character_
  df
}


# Every value (code, name or |-separated source spelling) that resolves to a
# code, as a two-column data frame; shared by the campus and level translators
# and the college one in .college_source_values().
.source_value_table <- function(codes, names, source_names) {
  extra <- strsplit(ifelse(is.na(source_names), "", source_names), "|", fixed = TRUE)
  out <- data.frame(
    value = c(codes, names, unlist(extra)),
    code  = c(codes, codes, rep(codes, lengths(extra))),
    stringsAsFactors = FALSE)
  out[!is.na(out$value) & nzchar(out$value), ]
}

# Values that resolve to more than one code.
.ambiguous_source_values <- function(codes, names, source_names) {
  v <- unique(.source_value_table(codes, names, source_names))
  unique(v$value[duplicated(v$value)])
}

#' Check course_levels.csv
#'
#' @return The table, if valid: one row per digit 0-9, each level one of
#'   CEDAR_COURSE_LEVELS. Stops listing every problem otherwise.
validate_course_levels <- function(df) {
  problems <- character(0)
  digits <- as.character(0:9)
  missing <- setdiff(digits, df$leading_digit)
  if (length(missing)) problems <- c(problems, paste("course_levels.csv: no row for leading_digit", paste(missing, collapse = ", ")))
  extra <- setdiff(df$leading_digit, digits)
  if (length(extra)) problems <- c(problems, paste("course_levels.csv: leading_digit must be a single digit 0-9; found", paste(extra, collapse = ", ")))
  d <- unique(df$leading_digit[duplicated(df$leading_digit)])
  if (length(d)) problems <- c(problems, paste("course_levels.csv: duplicate leading_digit", paste(d, collapse = ", ")))
  bad <- unique(df$level[!df$level %in% CEDAR_COURSE_LEVELS])
  if (length(bad)) problems <- c(problems, paste0("course_levels.csv: level must be ",
                                                   paste(CEDAR_COURSE_LEVELS, collapse = ", "), "; found ",
                                                   paste(bad, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid course_levels.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  df
}

#' Check gen_ed_courses.csv
#'
#' @return The table with `area` as integer, if valid. Stops listing every
#'   problem otherwise.
validate_gen_ed_courses <- function(df) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  if (any(!grepl("^[0-9]+$", df$area))) {
    problems <- c(problems, paste("gen_ed_courses.csv: area must be a whole number; found",
                                  paste(unique(df$area[!grepl("^[0-9]+$", df$area)]), collapse = ", ")))
  }
  if (any(blank(df$area_name))) problems <- c(problems, "gen_ed_courses.csv: blank area_name")
  if (any(blank(df$subject_course))) problems <- c(problems, "gen_ed_courses.csv: blank subject_course")
  names_per_area <- tapply(df$area_name, df$area, function(x) length(unique(x)))
  multi <- names(names_per_area)[names_per_area > 1]
  if (length(multi)) problems <- c(problems, paste("gen_ed_courses.csv: more than one area_name for area", paste(multi, collapse = ", ")))
  key <- paste(df$area, df$subject_course)
  d <- unique(df$subject_course[duplicated(key)])
  if (length(d)) problems <- c(problems, paste("gen_ed_courses.csv: duplicate course in an area:", paste(d, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid gen_ed_courses.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  df$area <- as.integer(df$area)
  df
}

#' Check excluded_courses.csv
#'
#' @return The table, if valid. Stops listing every problem otherwise.
validate_excluded_courses <- function(df) {
  problems <- character(0)
  if (any(is.na(df$subject_course) | !nzchar(df$subject_course))) {
    problems <- c(problems, "excluded_courses.csv: blank subject_course")
  }
  d <- unique(df$subject_course[duplicated(df$subject_course)])
  if (length(d)) problems <- c(problems, paste("excluded_courses.csv: duplicate subject_course", paste(d, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid excluded_courses.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  df
}

#' Check population_groups.csv
#'
#' @param df The table as read.
#' @param programs programs.csv as read: every code must be one of its
#'   declared programs (a pre-major joins through its leads_to, never by name).
#' @return The table, if valid. Stops listing every problem otherwise.
validate_population_groups <- function(df, programs) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  if (any(blank(df$group))) problems <- c(problems, "population_groups.csv: blank group")
  if (any(blank(df$program_code))) problems <- c(problems, "population_groups.csv: blank program_code")
  codes <- df$program_code[!blank(df$program_code)]
  unknown <- unique(setdiff(codes, programs$program_code))
  if (length(unknown)) problems <- c(problems, paste("population_groups.csv: a program_code programs.csv does not have:",
                                                     paste(unknown, collapse = ", ")))
  pre <- unique(intersect(codes, programs$program_code[programs$is_pre_major == "TRUE"]))
  if (length(pre)) problems <- c(problems, paste("population_groups.csv: a pre-major code (list the program it leads to; pre-majors join through leads_to):",
                                                 paste(pre, collapse = ", ")))
  one_per_group <- function(col) {
    n <- tapply(df[[col]], df$group, function(x) length(unique(x)))
    names(n)[n > 1]
  }
  multi <- one_per_group("description")
  if (length(multi)) problems <- c(problems, paste("population_groups.csv: more than one description for group", paste(multi, collapse = ", ")))
  if (any(blank(df$description))) problems <- c(problems, "population_groups.csv: blank description")
  multi <- one_per_group("default_for")
  if (length(multi)) problems <- c(problems, paste("population_groups.csv: default_for differs within group", paste(multi, collapse = ", ")))
  key <- paste(df$group, df$program_code, sep = " / ")
  d <- unique(key[duplicated(key)])
  if (length(d)) problems <- c(problems, paste("population_groups.csv: duplicate program in a group:", paste(d, collapse = "; ")))
  per_group <- df[!duplicated(df$group), c("group", "default_for")]
  surfaces <- strsplit(per_group$default_for, "|", fixed = TRUE)
  flat <- unlist(surfaces)
  bad <- unique(flat[!flat %in% CEDAR_POPULATION_GROUP_SURFACES])
  if (length(bad)) problems <- c(problems, paste0("population_groups.csv: default_for must be ",
                                                   paste(CEDAR_POPULATION_GROUP_SURFACES, collapse = ", "),
                                                   " (|-separated); found ", paste(bad, collapse = ", ")))
  dup_surface <- unique(flat[duplicated(flat)])
  if (length(dup_surface)) problems <- c(problems, paste("population_groups.csv: more than one group is default_for", paste(dup_surface, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid population_groups.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  df
}

#' Check projection_groups.csv and projection_courses.csv together
#'
#' @param groups,courses The two tables as read.
#' @param known_campuses Campus codes from campuses.csv.
#' @return list(groups, courses) with `campuses` split into character vectors,
#'   `exclude_gen_ed_areas` into integer vectors (none where blank),
#'   `include_gen_ed` and `always_monitored` logical, and the two overrides
#'   integer (NA where blank), if valid. Stops listing every problem otherwise.
validate_projection_groups <- function(groups, courses, known_campuses) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  for (col in c("group_id", "label", "description", "market_id", "campuses")) {
    if (any(blank(groups[[col]]))) problems <- c(problems, paste("projection_groups.csv: blank", col))
  }
  d <- unique(groups$group_id[duplicated(groups$group_id)])
  if (length(d)) problems <- c(problems, paste("projection_groups.csv: duplicate group_id", paste(d, collapse = ", ")))
  if (any(!grepl("^[a-z0-9_]+$", groups$group_id))) {
    problems <- c(problems, "projection_groups.csv: group_id must be lowercase letters, digits and underscores")
  }
  campuses <- strsplit(groups$campuses, "|", fixed = TRUE)
  bad <- setdiff(unlist(campuses), known_campuses)
  if (length(bad)) problems <- c(problems, paste("projection_groups.csv: campuses not in campuses.csv:", paste(bad, collapse = ", ")))
  gen_ed_flag <- .csv_flag(groups$include_gen_ed)
  if (anyNA(gen_ed_flag)) problems <- c(problems, "projection_groups.csv: include_gen_ed must be TRUE or FALSE")
  excluded_areas <- strsplit(groups$exclude_gen_ed_areas, "|", fixed = TRUE)
  bad <- unique(unlist(excluded_areas)[!grepl("^[0-9]+$", unlist(excluded_areas))])
  if (length(bad)) problems <- c(problems, paste("projection_groups.csv: exclude_gen_ed_areas must be whole area numbers separated by |; found", paste(bad, collapse = ", ")))
  if (any(lengths(excluded_areas) > 0 & !(gen_ed_flag %in% TRUE))) {
    problems <- c(problems, "projection_groups.csv: exclude_gen_ed_areas is set on a group whose include_gen_ed is not TRUE")
  }

  if (any(blank(courses$group_id))) problems <- c(problems, "projection_courses.csv: blank group_id")
  if (any(blank(courses$subject_course))) problems <- c(problems, "projection_courses.csv: blank subject_course")
  bad <- setdiff(courses$group_id, groups$group_id)
  if (length(bad)) problems <- c(problems, paste("projection_courses.csv: group_id not in projection_groups.csv:", paste(bad, collapse = ", ")))
  key <- paste(courses$group_id, courses$subject_course, sep = " / ")
  d <- unique(key[duplicated(key)])
  if (length(d)) problems <- c(problems, paste("projection_courses.csv: duplicate course in a group:", paste(d, collapse = "; ")))
  monitored <- .csv_flag(courses$always_monitored)
  if (anyNA(monitored)) problems <- c(problems, "projection_courses.csv: always_monitored must be TRUE or FALSE")
  starts <- courses$history_start_term
  bad <- unique(starts[!blank(starts) & !grepl("^[0-9]{4}(10|60|80)$", starts)])
  if (length(bad)) problems <- c(problems, paste("projection_courses.csv: history_start_term must be a term code YYYYSS; found", paste(bad, collapse = ", ")))
  mins <- courses$retention_min_terms
  bad <- unique(mins[!blank(mins) & !grepl("^[0-9]+$", mins)])
  if (length(bad)) problems <- c(problems, paste("projection_courses.csv: retention_min_terms must be a whole number; found", paste(bad, collapse = ", ")))
  for (col in c("history_start_term", "retention_min_terms")) {
    per_course <- tapply(courses[[col]], courses$subject_course, function(x) length(unique(x)))
    multi <- names(per_course)[per_course > 1]
    if (length(multi)) problems <- c(problems, paste0("projection_courses.csv: ", col, " differs between groups for ", paste(multi, collapse = ", ")))
  }
  if (length(problems)) {
    stop("[institution_files.R] Invalid projection files:\n  ", paste(problems, collapse = "\n  "))
  }
  groups$campuses <- campuses
  groups$include_gen_ed <- gen_ed_flag
  groups$exclude_gen_ed_areas <- lapply(excluded_areas, as.integer)
  courses$always_monitored <- monitored
  courses$history_start_term <- suppressWarnings(as.integer(ifelse(blank(starts), NA, starts)))
  courses$retention_min_terms <- suppressWarnings(as.integer(ifelse(blank(mins), NA, mins)))
  list(groups = groups, courses = courses)
}

#' Check projection_sequences.csv
#'
#' @param sequences The table as read.
#' @return `sequences` with `from_course` and `to_course` only, if valid.
#'   Stops listing every problem otherwise.
validate_projection_sequences <- function(sequences) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  for (col in c("from_course", "to_course")) {
    if (any(blank(sequences[[col]]))) problems <- c(problems, paste("projection_sequences.csv: blank", col))
  }
  same <- unique(sequences$from_course[sequences$from_course == sequences$to_course])
  if (length(same)) problems <- c(problems, paste("projection_sequences.csv: a course cannot precede itself:", paste(same, collapse = ", ")))
  key <- paste(sequences$from_course, sequences$to_course, sep = " -> ")
  d <- unique(key[duplicated(key)])
  if (length(d)) problems <- c(problems, paste("projection_sequences.csv: duplicate pair", paste(d, collapse = "; ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid projection_sequences.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  sequences[, c("from_course", "to_course")]
}

#' Check course_sequels.csv
#'
#' @param sequels The table as read.
#' @return `sequels` with `from_course` and `to_course` only, if valid: no
#'   blank, no course its own sequel, one sequel per course. Stops listing
#'   every problem otherwise.
validate_course_sequels <- function(sequels) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  for (col in c("from_course", "to_course")) {
    if (any(blank(sequels[[col]]))) problems <- c(problems, paste("course_sequels.csv: blank", col))
  }
  same <- unique(sequels$from_course[sequels$from_course == sequels$to_course])
  if (length(same)) problems <- c(problems, paste("course_sequels.csv: a course cannot be its own sequel:", paste(same, collapse = ", ")))
  twice <- unique(sequels$from_course[duplicated(sequels$from_course)])
  if (length(twice)) problems <- c(problems, paste("course_sequels.csv: more than one sequel for", paste(twice, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid course_sequels.csv:\n  ", paste(problems, collapse = "\n  "))
  }
  sequels[, c("from_course", "to_course")]
}

#' Check the two text-map files together
#'
#' @param program_names,aliases The tables as read.
#' @return list(program_names, aliases), if valid. Stops listing every problem
#'   otherwise.
validate_text_maps <- function(program_names, aliases) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  check <- function(df, file, key, value) {
    if (any(blank(df[[key]]))) problems <<- c(problems, paste0(file, ": blank ", key))
    if (any(blank(df[[value]]))) problems <<- c(problems, paste0(file, ": blank ", value))
    d <- unique(df[[key]][duplicated(df[[key]])])
    if (length(d)) problems <<- c(problems, paste0(file, ": duplicate ", key, " ", paste(d, collapse = ", ")))
  }
  check(program_names, "program_names.csv", "program_name", "program_code")
  check(aliases, "program_name_aliases.csv", "source_name", "program_name")
  same <- aliases$source_name[aliases$source_name == aliases$program_name]
  if (length(same)) problems <- c(problems, paste("program_name_aliases.csv: source_name equals program_name for", paste(same, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid text-map files:\n  ", paste(problems, collapse = "\n  "))
  }
  list(program_names = program_names, aliases = aliases)
}

#' Check an institution's mapping files against each other
#'
#' @return The files as a named list of data frames, if valid. Stops listing
#'   every problem otherwise.
validate_mapping_files <- function(files) {
  problems <- character(0)
  blank <- function(x) is.na(x) | !nzchar(x)
  dup <- function(df, cols) {
    key <- do.call(paste, c(df[cols], sep = " / "))
    unique(key[duplicated(key)])
  }

  # Columns that may be blank. Everything else is required on every row.
  may_be_blank <- list(
    colleges = "source_names",
    # A unit with no home college yet is listed by the mapping audit.
    units    = c("college_code", "notes"),
    # A proposed subject may have no unit yet (checked below).
    subjects = c("in_college", "in_level", "unit_code", "college_code", "evidence", "notes"),
    # The optional college qualifier and override, a pre-major's target, free
    # text, and a unit that is not yet proposed or is decided to be none
    # (checked below).
    programs = c("in_college", "unit_code", "college_code", "leads_to", "evidence", "notes"),
    course_code_history = c("scope", "evidence", "notes"),
    program_code_history = c("scope", "evidence", "notes")
  )
  for (nm in names(CEDAR_MAPPING_FILE_SPECS)) {
    key_cols <- setdiff(CEDAR_MAPPING_FILE_SPECS[[nm]], may_be_blank[[nm]])
    for (col in key_cols) {
      n_blank <- sum(blank(files[[nm]][[col]]))
      if (n_blank > 0) problems <- c(problems, sprintf("%s.csv: %d blank %s", nm, n_blank, col))
    }
  }
  d <- dup(files$colleges, "college_code")
  if (length(d)) problems <- c(problems, paste("colleges.csv: duplicate college_code", paste(d, collapse = ", ")))
  d <- dup(files$units, "unit_code")
  if (length(d)) problems <- c(problems, paste("units.csv: duplicate unit_code", paste(d, collapse = ", ")))
  d <- dup(files$subjects, c("subject_code", "in_college", "in_level"))
  if (length(d)) problems <- c(problems, paste("subjects.csv: duplicate subject/in_college/in_level", paste(d, collapse = ", ")))

  sj <- files$subjects
  bad <- setdiff(sj$unit_code[!blank(sj$unit_code)], files$units$unit_code)
  if (length(bad)) problems <- c(problems, paste("subjects.csv: unit_code not in units.csv:", paste(bad, collapse = ", ")))
  bad <- setdiff(sj$status, CEDAR_PROGRAM_STATUSES)
  if (length(bad)) problems <- c(problems, paste("subjects.csv: unknown status", paste(bad, collapse = ", ")))
  bad <- sj$subject_code[sj$status == "confirmed" & blank(sj$unit_code)]
  if (length(bad)) problems <- c(problems, paste("subjects.csv: confirmed with no unit_code:", paste(bad, collapse = ", ")))
  for (col in c("in_college", "college_code")) {
    v <- files$subjects[[col]]
    bad <- setdiff(v[!blank(v)], files$colleges$college_code)
    if (length(bad)) problems <- c(problems, paste0("subjects.csv: ", col, " not in colleges.csv: ", paste(bad, collapse = ", ")))
  }
  v <- files$subjects$in_level
  bad <- setdiff(v[!blank(v)], CEDAR_COURSE_LEVELS)
  if (length(bad)) problems <- c(problems, paste0("subjects.csv: in_level must be ",
                                                  paste(CEDAR_COURSE_LEVELS, collapse = ", "), ": ",
                                                  paste(bad, collapse = ", ")))
  bad <- setdiff(files$units$kind, CEDAR_UNIT_KINDS)
  if (length(bad)) problems <- c(problems, paste0("units.csv: kind must be ",
                                                  paste(CEDAR_UNIT_KINDS, collapse = ", "), ": ",
                                                  paste(bad, collapse = ", ")))
  bad <- setdiff(files$units$college_code[!blank(files$units$college_code)], files$colleges$college_code)
  if (length(bad)) problems <- c(problems, paste("units.csv: college_code not in colleges.csv:", paste(bad, collapse = ", ")))
  # Every source value must name exactly one college, or translation is a guess.
  values <- .college_source_values(files$colleges)
  d <- unique(values$value[duplicated(values$value)])
  if (length(d)) problems <- c(problems, paste("colleges.csv: names more than one college:", paste(d, collapse = ", ")))

  problems <- c(problems, .validate_program_rows(files))
  for (nm in names(CEDAR_CODE_HISTORY_KINDS)) {
    problems <- c(problems, .validate_code_history_rows(files, nm))
  }
  d <- dup(files$settings, "setting")
  if (length(d)) problems <- c(problems, paste("settings.csv: duplicate setting", paste(d, collapse = ", ")))
  missing <- setdiff(CEDAR_REQUIRED_SETTINGS, files$settings$setting)
  if (length(missing)) problems <- c(problems, paste("settings.csv: missing setting", paste(missing, collapse = ", ")))
  unknown <- setdiff(files$settings$setting, c(CEDAR_REQUIRED_SETTINGS, CEDAR_OPTIONAL_SETTINGS))
  if (length(unknown)) problems <- c(problems, paste("settings.csv: unknown setting", paste(unknown, collapse = ", ")))
  for (key in CEDAR_REQUIRED_SETTINGS) {
    url <- files$settings$value[files$settings$setting == key]
    if (length(url) == 1 && !grepl("^https://[^ ]+/blob/[^ ]+$", url)) {
      problems <- c(problems, paste0("settings.csv: ", key, " must be a GitHub blob URL ",
                                     "(https://github.com/<org>/<repo>/blob/<branch>[/<path>]), got ", url))
    }
  }
  start <- files$settings$value[files$settings$setting == "projection_history_start_term"]
  if (length(start) == 1 && !grepl("^[0-9]{4}(10|60|80)$", start)) {
    problems <- c(problems, paste0("settings.csv: projection_history_start_term must be a term code ",
                                   "YYYYSS (SS = 10, 60 or 80), got ", start))
  }
  parts <- files$settings$value[files$settings$setting == "intersession_parts_of_term"]
  if (length(parts) == 1 && !grepl("^[A-Za-z0-9]+(\\|[A-Za-z0-9]+)*$", parts)) {
    problems <- c(problems, paste0("settings.csv: intersession_parts_of_term must be part-of-term ",
                                   "codes separated by |, got ", parts))
  }

  labels <- files$settings$value[files$settings$setting == "topics_title_labels"]
  if (length(labels) == 1 && !grepl("^[^|:]+:(\\|[^|:]+:)*$", labels)) {
    problems <- c(problems, paste0("settings.csv: topics_title_labels must be title labels, each ",
                                   "ending in a colon, separated by |, got ", labels))
  }

  if (length(problems)) {
    stop("[institution_files.R] Invalid mapping files:\n  ",
         paste(problems, collapse = "\n  "), call. = FALSE)
  }
  files
}

.validate_program_rows <- function(files) {
  pr <- files$programs
  problems <- character(0)
  add <- function(msg, bad) {
    if (length(bad)) problems <<- c(problems, paste0("programs.csv: ", msg, " ",
                                                     paste(unique(bad), collapse = ", ")))
  }
  blank <- function(x) is.na(x) | !nzchar(x)
  key <- paste(pr$program_code, pr$in_college, sep = " / ")
  add("duplicate program/in_college", key[duplicated(key)])
  add("unknown basis", setdiff(pr$basis, CEDAR_PROGRAM_BASES))
  add("unknown status", setdiff(pr$status, CEDAR_PROGRAM_STATUSES))
  add("is_pre_major must be TRUE or FALSE:", setdiff(pr$is_pre_major, c("TRUE", "FALSE")))
  add("accelerated_online must be TRUE or FALSE:", setdiff(pr$accelerated_online, c("TRUE", "FALSE")))
  # The flag is the program's, so every row of one code states the same one.
  mixed <- tapply(pr$accelerated_online, pr$program_code, function(x) length(unique(x)) > 1L)
  add("accelerated_online differs between the rows of", names(mixed)[mixed])
  add("unit_code not in units.csv:", setdiff(pr$unit_code[!blank(pr$unit_code)], files$units$unit_code))
  add("in_college not in colleges.csv:",
      setdiff(pr$in_college[!blank(pr$in_college)], files$colleges$college_code))
  add("college_code not in colleges.csv:",
      setdiff(pr$college_code[!blank(pr$college_code)], files$colleges$college_code))
  add("leads_to is not a program_code:", setdiff(pr$leads_to[!blank(pr$leads_to)], pr$program_code))
  add("leads_to set on a row that is not a pre-major:",
      pr$program_code[!blank(pr$leads_to) & pr$is_pre_major != "TRUE"])
  # A confirmed pre-major sits in the unit of the degree it leads to. A target
  # in another unit is almost always a department code standing in for a
  # program code: FFCS once led to FCS -- Family & Child Studies' department,
  # but pre-Computer Science as a program (ISSUES M25).
  every <- pr[blank(pr$in_college), ]
  target_unit <- every$unit_code[match(pr$leads_to, every$program_code)]
  off <- pr$status == "confirmed" & !blank(pr$leads_to) & !blank(pr$unit_code) &
    !blank(target_unit) & pr$unit_code != target_unit
  add("pre-major in a different unit from its leads_to target (a department code for a program code?):",
      sprintf("%s (%s) -> %s (%s)", pr$program_code[off], pr$unit_code[off],
              pr$leads_to[off], target_unit[off]))
  # A confirmed row either names a unit or records that nothing owns it.
  add("confirmed with no unit_code (use basis no_unit if nothing owns it):",
      pr$program_code[pr$status == "confirmed" & blank(pr$unit_code) & pr$basis != "no_unit"])
  add("basis no_unit with a unit_code:", pr$program_code[pr$basis == "no_unit" & !blank(pr$unit_code)])
  add("basis unresolved must be a proposed row with no unit_code:",
      pr$program_code[pr$basis == "unresolved" & (pr$status != "proposed" | !blank(pr$unit_code))])
  problems
}

# One succession file (`name` in CEDAR_CODE_HISTORY_KINDS): it holds only its
# own kinds, every succession is well-formed, and the confirmed rows make a
# function (one successor per code, no cycles): course_id for the course file,
# program_successions for the whole rows of the program file.
.validate_code_history_rows <- function(files, name) {
  ch <- files[[name]]
  problems <- character(0)
  add <- function(msg, bad) {
    if (length(bad)) problems <<- c(problems, paste0(name, ".csv: ", msg, " ",
                                                     paste(unique(bad), collapse = ", ")))
  }
  blank <- function(x) is.na(x) | !nzchar(x)
  if (nrow(ch) == 0) return(problems)
  row_id <- function(i) sprintf("%s %s -> %s", ch$kind[i], ch$from_code[i], ch$to_code[i])
  kinds <- CEDAR_CODE_HISTORY_KINDS[[name]]
  add(paste0("kind must be ", paste(kinds, collapse = " or "), ", got"), setdiff(ch$kind, kinds))
  add("unknown basis", setdiff(ch$basis, CEDAR_CODE_HISTORY_BASES))
  add("unknown status", setdiff(ch$status, CEDAR_PROGRAM_STATUSES))
  add("effective_term must be a term code YYYYSS (SS = 10, 60 or 80):",
      ch$effective_term[!grepl("^[0-9]{4}(10|60|80)$", ch$effective_term)])
  add("a code does not succeed itself:", row_id(which(ch$from_code == ch$to_code)))
  key <- paste(ch$kind, ch$from_code, ch$to_code)
  add("duplicate succession", row_id(which(duplicated(key))))
  # A subject or program code has no space; a course code is "SUBJ NUMBER".
  code_shape <- c(subject = "^[A-Z][A-Z0-9]*$", program = "^[A-Z0-9][A-Z0-9-]*$",
                  course = "^[A-Z][A-Z0-9]* [A-Za-z0-9]+$")
  for (k in intersect(names(code_shape), ch$kind)) {
    rows <- which(ch$kind == k)
    bad <- rows[!grepl(code_shape[[k]], ch$from_code[rows]) | !grepl(code_shape[[k]], ch$to_code[rows])]
    add(paste0("a ", k, " row's codes must look like ",
               switch(k, subject = "SOCI", program = "BA-PSY-AS", course = "SOCI 371"), ":"), row_id(bad))
  }
  # The course dimension follows whole successions only: a partial one cannot
  # give a code one id.
  add("scope must be blank on a subject or course row (the course dimension follows whole successions):",
      row_id(which(ch$kind %in% c("subject", "course") & !blank(ch$scope))))
  # A program row names two programs.csv codes, so the succession joins rows
  # the mapping files already describe.
  if (!is.null(files$programs)) {
    prog_rows <- which(ch$kind == "program")
    add("a program row names a code programs.csv does not have:",
        row_id(prog_rows[!ch$from_code[prog_rows] %in% files$programs$program_code |
                         !ch$to_code[prog_rows] %in% files$programs$program_code]))
  }
  # Confirmed subject and course rows, and confirmed whole program rows (blank
  # scope; program_successions follows only those): one successor per code,
  # and no cycle, so every code resolves to exactly one id.
  # A duplicate row and a self-succession are reported above; here they would
  # only read as a split and a cycle, so each pair is taken once and a code
  # named as its own successor is left out.
  live <- ch[ch$status == "confirmed" & ch$from_code != ch$to_code &
               (ch$kind %in% c("subject", "course") | (ch$kind == "program" & blank(ch$scope))), ]
  live <- live[!duplicated(live[c("kind", "from_code", "to_code")]), ]
  for (k in kinds) {
    rows <- live[live$kind == k, ]
    split_from <- unique(rows$from_code[duplicated(rows$from_code)])
    add(paste0("a confirmed ", k, " code succeeds to more than one code (a split cannot give it one id):"), split_from)
    succ <- stats::setNames(rows$to_code, rows$from_code)
    cyclic <- character(0)
    for (start in names(succ)) {
      seen <- start; code <- start
      while (!is.na(succ[code])) {
        code <- unname(succ[code])
        if (code %in% seen) { cyclic <- c(cyclic, start); break }
        seen <- c(seen, code)
      }
    }
    add(paste0("confirmed ", k, " successions form a cycle, starting at:"), cyclic)
  }
  problems
}

#' Check a source_departments.csv against the institution's units
validate_source_departments <- function(sd, units) {
  problems <- character(0)
  d <- sd$source_name[duplicated(sd$source_name)]
  if (length(d)) problems <- c(problems, paste("duplicate source_name", paste(d, collapse = ", ")))
  bad <- setdiff(sd$kind, CEDAR_SOURCE_DEPARTMENT_KINDS)
  if (length(bad)) problems <- c(problems, paste("unknown kind", paste(bad, collapse = ", ")))
  n_units <- lengths(strsplit(sd$unit_code, "|", fixed = TRUE))
  wrong <- sd$source_name[(sd$kind == "department" & n_units != 1) |
                          (sd$kind == "split" & n_units < 2) |
                          (sd$kind %in% c("bucket", "non_degree") & n_units != 0)]
  if (length(wrong)) problems <- c(problems, paste(
    "wrong number of units for kind (department 1, split 2+, bucket/non_degree none):",
    paste(wrong, collapse = ", ")))
  bad <- setdiff(unlist(strsplit(sd$unit_code, "|", fixed = TRUE)), units$unit_code)
  if (length(bad)) problems <- c(problems, paste("unit_code not in units.csv:", paste(bad, collapse = ", ")))
  if (length(problems)) {
    stop("[institution_files.R] Invalid source_departments.csv:\n  ",
         paste(problems, collapse = "\n  "), call. = FALSE)
  }
  sd
}

read_institution_mappings <- function(dir = cedar_institution_dir()) {
  files <- lapply(stats::setNames(nm = names(CEDAR_MAPPING_FILE_SPECS)),
                  read_institution_file, dir = dir)
  validate_mapping_files(files)
}

#' The subject → unit → college table every CEDAR lookup is derived from
#'
#' One row per confirmed subjects.csv row, in file order: lookups built from it take the
#' first match, so the order is part of the contract. A subject can appear
#' under two colleges with different units -- branch campuses reuse codes such
#' as HLED, PH and SUST -- which is why subjects are keyed by subject AND college.
#' Column names are the ones the rest of CEDAR has always read.
build_subj_dept_map <- function(files) {
  # Confirmed rows only: a proposed subject maps nothing until someone confirms it.
  sj <- files$subjects[files$subjects$status == "confirmed", ]
  # The college column CEDAR's lookups have always read: the section college a
  # row applies to; for a row that applies in any college, the college credited
  # with its courses, else its unit's home college.
  home <- files$units$college_code[match(sj$unit_code, files$units$unit_code)]
  college <- ifelse(nzchar(sj$in_college), sj$in_college,
                    ifelse(nzchar(sj$college_code), sj$college_code, home))
  tibble::tibble(
    college_code = college,
    college_name = files$colleges$college_name[match(college, files$colleges$college_code)],
    dept_code    = sj$unit_code,
    dept_name    = files$units$unit_name[match(sj$unit_code, files$units$unit_code)],
    subject_code = sj$subject_code
  )
}

#' The unit each program row resolves to, under the ADR-002 contract
#'
#' One tier: the row for (program_code, in_college) if one exists, else the
#' row for program_code with a blank in_college. Only confirmed rows assign a unit;
#' a code with no row, a proposed row, or a no_unit row resolves to NA. Never
#' falls back to the code itself -- that self-naming fallback is the failure
#' ADR-002 exists to remove (ISSUES.md I7).
#'
#' @param program_code,college_code Parallel character vectors, one per data
#'   row: the program code and the college the source recorded the row under.
#' @param programs The programs.csv data frame.
#' @return A character vector of unit codes, NA where none is assigned.
resolve_program_units <- function(program_code, college_code, programs) {
  rows <- .confirmed_program_rows(program_code, college_code, programs)
  unname(ifelse(is.na(rows), NA_character_, programs$unit_code[rows]))
}

# Which confirmed programs.csv row each data row resolves through: the row for
# (code, in_college) if there is one, else the code's every-college row. NA
# where no confirmed row with a unit applies -- or, with no_unit = TRUE, a
# confirmed no_unit row too (nothing owns the program, but it may still name a
# college: Undecided reports under University College).
.confirmed_program_rows <- function(program_code, college_code, programs, no_unit = FALSE) {
  if (length(program_code) != length(college_code)) {
    stop("[institution_files.R] program_code and college_code must be the same length")
  }
  idx  <- seq_len(nrow(programs))
  ok   <- programs$status == "confirmed" &
    (nzchar(programs$unit_code) | (no_unit & programs$basis == "no_unit"))
  spec <- ok & nzchar(programs$in_college)
  gen  <- ok & !nzchar(programs$in_college)
  at_college <- idx[spec][match(paste(program_code, college_code, sep = ":"),
                               paste(programs$program_code[spec], programs$in_college[spec], sep = ":"))]
  dplyr::coalesce(at_college, idx[gen][match(program_code, programs$program_code[gen])])
}

#' Whether each program code is a pre-major, as programs.csv states it
#'
#' Read from the code's every-college row, whatever its status: the flag is
#' stated per code, not inferred from a prefix (ADR-002). NA where the code has
#' no row.
#'
#' @param program_code Program codes, one per data row.
#' @param programs The programs.csv data frame.
#' @return A logical vector, NA where programs.csv has no row for the code.
program_pre_major_flags <- function(program_code, programs) {
  every <- programs[!nzchar(programs$in_college), ]
  flag <- every$is_pre_major[match(program_code, every$program_code)]
  ifelse(is.na(flag), NA, flag == "TRUE")
}

#' The mapping-file rows a unit's figures are built from
#'
#' Every confirmed subjects.csv row that assigns a course subject to the unit,
#' and every confirmed programs.csv row that assigns a program, each program
#' with its name; rows that apply in only one college or at one level say so.
#' These are the rows the transform resolves through, so a scope bar built
#' from them names exactly the codes the unit counts. Concentrations have no
#' row: they count with the student's primary major.
#'
#' @param unit_codes Unit codes, each in units.csv.
#' @param files The list read_institution_mappings() returns.
#' @return A list of `units` (unit_code, unit_name, college_code,
#'   college_name), `subjects` (unit_code, subject_code, in_college, in_level)
#'   and `programs` (unit_code, program_code, program_name, in_college,
#'   is_pre_major, leads_to); blanks in the files are NA.
unit_mapping_rows <- function(unit_codes, files) {
  unknown <- setdiff(unit_codes, files$units$unit_code)
  if (length(unknown)) {
    stop("[institution_files.R] unit_mapping_rows: not in units.csv: ",
         paste(unknown, collapse = ", "))
  }
  blank_na <- function(x) ifelse(nzchar(x), x, NA_character_)
  un <- files$units[match(unit_codes, files$units$unit_code), ]
  sj <- files$subjects[files$subjects$status == "confirmed" &
                         files$subjects$unit_code %in% unit_codes, ]
  pr <- files$programs[files$programs$status == "confirmed" &
                         files$programs$unit_code %in% unit_codes, ]
  sj <- sj[order(sj$unit_code, sj$subject_code, sj$in_college, sj$in_level), ]
  pr <- pr[order(pr$unit_code, pr$program_code, pr$in_college), ]
  list(
    units = tibble::tibble(
      unit_code = un$unit_code, unit_name = un$unit_name,
      college_code = blank_na(un$college_code),
      college_name = college_names(blank_na(un$college_code), files)),
    subjects = tibble::tibble(
      unit_code = sj$unit_code, subject_code = sj$subject_code,
      in_college = blank_na(sj$in_college), in_level = blank_na(sj$in_level)),
    programs = tibble::tibble(
      unit_code = pr$unit_code, program_code = pr$program_code,
      program_name = pr$program_name, in_college = blank_na(pr$in_college),
      is_pre_major = pr$is_pre_major == "TRUE", leads_to = blank_na(pr$leads_to)))
}

#' College names for college codes, from colleges.csv
#'
#' @param codes College codes; NA stays NA.
#' @param files The list read_institution_mappings() returns.
#' @return The college names, unnamed.
college_names <- function(codes, files) {
  unname(files$colleges$college_name[match(codes, files$colleges$college_code)])
}

#' The college each program row reports under, under the ADR-002 contract
#'
#' Program -> unit -> college, stated in the files: the program row's own
#' college_code if it sets one, else (for a pre-major) the college of the
#' program it leads to if that program sets one, else its unit's home college
#' from units.csv. A program nothing owns (basis no_unit) has the college its
#' row names, if any (decided 2026-10-10: Undecided is University College's).
#' A code with no confirmed row has none here; the transform then reports
#' Banner's college for it, labelled (college_basis = "banner"). Never reads a
#' college off the data row: the source's college only chooses an in_college
#' row, as it chooses the unit.
#'
#' @inheritParams resolve_program_units
#' @param files The list read_institution_mappings() returns.
#' @return A character vector of college codes, NA where none is assigned.
resolve_program_colleges <- function(program_code, college_code, files) {
  pr   <- files$programs
  rows <- .confirmed_program_rows(program_code, college_code, pr, no_unit = TRUE)
  own  <- dplyr::na_if(pr$college_code[rows], "")
  target <- dplyr::na_if(pr$leads_to[rows], "")
  gen  <- !nzchar(pr$in_college)
  target_college <- dplyr::na_if(pr$college_code[gen][match(target, pr$program_code[gen])], "")
  unit_college <- dplyr::na_if(
    files$units$college_code[match(pr$unit_code[rows], files$units$unit_code)], "")
  unname(dplyr::coalesce(own, target_college, unit_college))
}

# Every value a source may use for a college, and the college it names: the
# code, the name, and each of source_names.
.college_source_values <- function(colleges) {
  extra <- strsplit(colleges$source_names, "|", fixed = TRUE)
  data.frame(
    value = c(colleges$college_code, colleges$college_name, unlist(extra)),
    college_code = c(colleges$college_code, colleges$college_code,
                     rep(colleges$college_code, lengths(extra))),
    stringsAsFactors = FALSE)
}

#' Translate source college values (codes or names) to college codes
#'
#' @return College codes; NA for a value no colleges.csv row names. Values
#'   declared in source_values_without_college are NA too -- callers that list
#'   unknown values use college_value_is_known() to tell them apart.
translate_source_college <- function(values, files) {
  v <- .college_source_values(files$colleges)
  unname(v$college_code[match(values, v$value)])
}

#' Is each source college value either a college or deliberately none?
college_value_is_known <- function(values, files) {
  none <- files$settings$value[files$settings$setting == "source_values_without_college"]
  none <- if (length(none)) strsplit(none, "|", fixed = TRUE)[[1]] else character(0)
  !is.na(translate_source_college(values, files)) | values %in% none
}

#' Links to an institution's mapping file, for people editing it
#'
#' @param files The list read_institution_mappings() returns.
#' @param name File name without extension, e.g. "programs".
#' @param line Optional line numbers: each gets a link to that line.
#' @return `edit` (opens the file in GitHub's editor) when `line` is NULL,
#'   otherwise one URL per line, showing the file's source at that line.
mapping_file_url <- function(files, name, line = NULL) {
  base <- files$settings$value[files$settings$setting == "mapping_files_url"]
  file_url <- paste0(base, "/", name, ".csv")
  if (is.null(line)) return(sub("/blob/", "/edit/", file_url, fixed = TRUE))
  # plain=1: GitHub otherwise renders a CSV as a table with no line anchors.
  paste0(file_url, "?plain=1#L", line)
}

#' The line of a mapping file holding each value, for people editing it
#'
#' Row i of a file is line i + 1 (read_institution_file() guarantees it). For
#' programs.csv, a code's every-college row (blank in_college) is preferred over
#' a college-specific one.
#'
#' @param files The list read_institution_mappings() returns.
#' @param name File name without extension, e.g. "programs".
#' @param values Values of the file's key column (its first column).
#' @return Integer line numbers, NA where no row holds the value.
mapping_file_line <- function(files, name, values) {
  df <- files[[name]]
  key <- df[[1]]
  line <- seq_len(nrow(df)) + 1L
  first <- line[match(values, key)]
  if (name != "programs") return(first)
  general <- !nzchar(df$in_college)
  dplyr::coalesce(line[general][match(values, key[general])], first)
}

#' Link to one program's line in programs.csv
#'
#' @param files The list read_institution_mappings() returns.
#' @param codes Program codes.
#' @return One URL per code, NA for a code with no row.
program_line_url <- function(files, codes) {
  at <- mapping_file_line(files, "programs", codes)
  ifelse(is.na(at), NA_character_, mapping_file_url(files, "programs", at))
}

#' Link to a file in the repository, by its path from the root
source_file_url <- function(files, path) {
  paste0(files$settings$value[files$settings$setting == "source_files_url"], "/", path)
}

#' The unit and credited college of each course row, under the ADR-002 contract
#'
#' The most specific confirmed subjects.csv row wins: subject + section college
#' + level, then subject + college, then subject + level, then subject alone.
#' A course's college is the row's college_code if it sets one, else its unit's
#' home college. NA where no confirmed row applies; never the subject itself.
#'
#' @param subject,college,level Parallel vectors, one per section or
#'   enrollment row: the subject code, the source's section college, and the
#'   course level (lower, upper, grad).
#' @param files The list read_institution_mappings() returns.
#' @return A tibble with `unit_code` and `college_code`, one row per input row.
resolve_course_units <- function(subject, college, level, files) {
  if (length(unique(c(length(subject), length(college), length(level)))) != 1) {
    stop("[institution_files.R] subject, college and level must be the same length")
  }
  # A section carries the college code the source used that term. Translate it
  # through colleges.csv first, so a renamed college still matches its rows:
  # UNM's College of Education sections are ED before 2021 and EH after, and
  # matched literally, 10,370 of them would have reached no unit. A value no
  # row names is matched as given.
  college <- dplyr::coalesce(translate_source_college(college, files), college)
  sj  <- files$subjects
  ok  <- sj$status == "confirmed" & nzchar(sj$unit_code)
  idx <- seq_len(nrow(sj))
  pick <- function(by_college, by_level) {
    rows <- ok & (nzchar(sj$in_college) == by_college) & (nzchar(sj$in_level) == by_level)
    key_rows <- paste(sj$subject_code, if (by_college) sj$in_college else "",
                      if (by_level) sj$in_level else "", sep = "|")[rows]
    key_data <- paste(subject, if (by_college) college else "", if (by_level) level else "", sep = "|")
    idx[rows][match(key_data, key_rows)]
  }
  row <- dplyr::coalesce(pick(TRUE, TRUE), pick(TRUE, FALSE), pick(FALSE, TRUE), pick(FALSE, FALSE))
  unit <- sj$unit_code[row]
  home <- files$units$college_code[match(unit, files$units$unit_code)]
  tibble::tibble(unit_code = unit,
                 college_code = dplyr::coalesce(dplyr::na_if(sj$college_code[row], ""),
                                                dplyr::na_if(home, "")))
}
