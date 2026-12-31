message("[global.R] Welcome to global.R!")
message("[global.R] CEDAR-ONLY DATA MODEL - All data must be in CEDAR format")

# Packages are prepared explicitly from renv.lock. Docker uses its image library;
# native startup may select the copied project library. No runtime installation.

# Function to detect if running in Docker
is_docker <- function() {
  file.exists("/.dockerenv") ||
    (file.exists("/proc/1/cgroup") && any(grepl("docker|containerd", readLines("/proc/1/cgroup"))))
}

# Log environment
if (is_docker()) {
  message("[global.R] Running inside a Docker container.")
  Sys.setenv("docker" = TRUE)
} else {
  message("[global.R] Running locally or in an unknown environment.")
  Sys.setenv("docker" = FALSE)
}

# Set Shiny environment variable to be TRUE
message("[global.R] Setting shiny environment variable to be TRUE...")
Sys.setenv("shiny" = TRUE)

message("[global.R] Loading libraries...")
library(jsonlite)
library(shiny)
library(plotly)
library(DT)
library(reactable)
library(bslib)
library(tidyverse)
library(htmlwidgets)
library(htmltools)
library(yaml)
library(qs2)

message("[global.R] Loading shiny_config...")
source("config/shiny_config.R")

# Container deployments default this to INFO in Dockerfile.shiny. Keep the
# local config useful for interactive debugging while allowing operations to
# enforce a quieter level without rewriting the ignored machine-local file.
.cedar_log_level_env <- toupper(trimws(Sys.getenv("CEDAR_LOG_LEVEL", unset = "")))
if (nzchar(.cedar_log_level_env)) {
  if (!.cedar_log_level_env %in% c("DEBUG", "INFO", "WARN", "ERROR")) {
    stop("[global.R] CEDAR_LOG_LEVEL must be DEBUG, INFO, WARN, or ERROR.")
  }
  cedar_log_level <- .cedar_log_level_env
}
rm(.cedar_log_level_env)

message("[global.R] Loading functions...")
source("R/trunk/load-funcs.R")

message("[global.R] Calling load_funcs...")
load_funcs(cedar_base_dir)
CEDAR_SHARED_REQUIREMENTS <- load_degree_shared_requirements(CEDAR_DEGREE_CATALOG,
  cedar_institution_dir())


# if running in a docker container, look for data in the usual data dir
if (is_docker()) {
  data_dir <- "/srv/shiny-server/cedar/data/"
  message("[global.R] Loading data files for Docker environment. Data dir: ", data_dir)

  # Helper function to time data loading
  timed_read_data <- function(path, label) {
    message(sprintf("loading %s...", label))
    t <- system.time({ obj <- load_cedar_data(path) })
    message(sprintf("[global.R] Loaded %s in %.2f seconds.", label, t["elapsed"]))
    obj
  }

#=============================================================================
# CEDAR DATA LOADING - CEDAR-ONLY APPROACH
#=============================================================================
# This section enforces CEDAR data model naming conventions.
# All data must be in CEDAR format with lowercase column names and underscores.
#
# CEDAR Data Files:
#   - cedar_sections.qs    - Course sections
#   - cedar_registrations.qs - Student registrations (the class list; cedar_students.qs before 2026-11-09)
#   - cedar_student_terms.qs - One row per student-term: enrolled, returned (ADR-001)
#   - cedar_programs.qs    - Program enrollments
#   - cedar_degrees.qs     - Degrees awarded
#
# data_objects Structure (what cones expect):
#   data_objects[["cedar_sections"]]  - Course sections
#   data_objects[["cedar_registrations"]]  - Student enrollments
#   data_objects[["cedar_student_terms"]] - One row per student-term (enrolled, returned)
#   data_objects[["cedar_programs"]]  - Program enrollments
#   data_objects[["cedar_degrees"]]   - Degrees awarded
#   data_objects[["cedar_dims"]]      - The mapping files as dimension tables (units, colleges, subjects, programs), built at load
#
# Note: Runtime code should use the CEDAR table names above. Short aliases are
#       provided only for analyst convenience in interactive sessions.
#=============================================================================

# CEDAR file list - these are the actual file names on disk
cedar_files <- list(
  cedar_sections   = "cedar_sections",
  cedar_registrations = cedar_table_file("cedar_registrations"),
  cedar_programs   = "cedar_programs",
  cedar_degrees    = "cedar_degrees",
  cedar_student_terms = "cedar_student_terms", # One row per student-term: enrolled, returned (ADR-001 step 2)
  cedar_applicants = "cedar_applicants"  # Admissions data — used for course impact covariate matching
)

# Function to get the correct file path (regular or _small)
get_cedar_data_path <- function(base_name, data_dir, use_small = FALSE) {
  ext <- get_data_extension()
  message(sprintf("[global.R] get_data_extension() returned: %s", ext))

  if (use_small) {
    # Try QS format for small file
    small_path_qs <- file.path(data_dir, paste0(base_name, "_small.qs"))
    if (file.exists(small_path_qs)) {
      message(sprintf("[global.R] Using small data file: %s", small_path_qs))
      return(small_path_qs)
    }

    # Try RDS format for small file
    small_path_rds <- file.path(data_dir, paste0(base_name, "_small.Rds"))
    if (file.exists(small_path_rds)) {
      message(sprintf("[global.R] Using small data file: %s", small_path_rds))
      return(small_path_rds)
    }

    message(sprintf("[global.R] No small data file found for %s, falling back to full dataset", base_name))
  }

  # Return path with preferred extension (load_cedar_data will handle fallback)
  full_path <- file.path(data_dir, paste0(base_name, ext))
  message(sprintf("[global.R] Using full data file: %s", full_path))
  return(full_path)
}

# Validate CEDAR data structure
validate_cedar_data <- function(data, data_name, required_cols) {
  if (is.null(data)) {
    warning(sprintf("[global.R] %s is NULL - skipping validation", data_name))
    return(FALSE)
  }

  if (nrow(data) == 0) {
    warning(sprintf("[global.R] %s has 0 rows - skipping validation", data_name))
    return(FALSE)
  }

  missing_cols <- setdiff(required_cols, colnames(data))

  if (length(missing_cols) > 0) {
    stop(sprintf("[global.R] %s is missing required CEDAR columns: %s\n",
                 data_name,
                 paste(missing_cols, collapse = ", ")),
         sprintf("  Expected CEDAR format with lowercase column names.\n"),
         sprintf("  Found columns: %s\n", paste(colnames(data), collapse = ", ")),
         sprintf("  Ensure data files are in CEDAR format."))
  }

  message(sprintf("[global.R] ✓ %s validated: %d rows, %d columns",
                  data_name, nrow(data), ncol(data)))
  return(TRUE)
}

# Load all CEDAR data files into a named list
data_objects <- list()
cedar_source_fingerprints <- list()

# Iterate over each CEDAR file and load it
for (key in names(cedar_files)) {
  cedar_file_name <- cedar_files[[key]]
  use_small <- exists("cedar_use_small_data") && isTRUE(cedar_use_small_data)

  message(sprintf("[global.R] Loading %s from file: %s (use_small: %s)...",
                  key, cedar_file_name, use_small))

  data_path <- get_cedar_data_path(cedar_file_name, data_dir, use_small)
  message(sprintf("[global.R] Data path: %s", data_path))

  # Let load_cedar_data handle file existence and format fallback (QS -> RDS)
  data_objects[[key]] <- timed_read_data(data_path, basename(data_path))
  cedar_source_fingerprints[[key]] <- cedar_source_fingerprint(data_path)
}

# ── Dimensions and the default unit (ADR-001 step 3) ─────────────────────────
# The mapping files are the dimension tables, read at every start; every unit
# column (department, college, dept_code, college_code, the student-term's
# primary_dept_code, and the crosslist columns that follow a department) is
# attached here, so a mapping edit changes the next start and rebuilds
# nothing. The saved tables carry keys only; a file stamped by an older
# transform loads the same way, its copy dropped first.
#
# Trim first (cedar_min_term, set in shiny_config.R): rows that go are never
# attached, so the attach's transient copy is of the rows the app keeps.
for (.key in c("cedar_sections", "cedar_registrations", "cedar_student_terms", "cedar_degrees", "cedar_programs")) {
  if (!is.null(data_objects[[.key]]) && "term" %in% names(data_objects[[.key]])) {
    .n_before <- nrow(data_objects[[.key]])
    data_objects[[.key]] <- dplyr::filter(data_objects[[.key]], term >= cedar_min_term)
    message(sprintf("[global.R] %s: trimmed to term >= %s (%d -> %d rows)",
                    .key, cedar_min_term, .n_before, nrow(data_objects[[.key]])))
  }
}
rm(.key, .n_before)

# The class list carries no student description (ADR-001 step 5): the
# transform saves it once per student-term and pull as
# cedar_class_list_descriptions, and readers attach cedar_student_terms'
# values. The app reads the description table only for the roster's own major
# names, which Admin > Mappings' audit uses to name a code programs.csv lacks,
# and keeps that small summary. A class list saved before 2026-11-07 still
# carries the columns: they are read from it and dropped (thin_class_list()).
local({
  path <- file.path(data_dir, paste0("cedar_class_list_descriptions", get_data_extension()))
  descriptions <- resolve_class_list_descriptions(
    if (file.exists(path)) timed_read_data(path, basename(path)) else NULL,
    data_objects[["cedar_registrations"]], "global.R")
  descriptions <- descriptions[descriptions$term >= cedar_min_term, , drop = FALSE]
  data_objects[["cedar_class_list_majors"]] <<- summarize_class_list_majors(descriptions)
})
data_objects[["cedar_registrations"]] <- thin_class_list(data_objects[["cedar_registrations"]])
gc(verbose = FALSE)

cedar_dims <- build_cedar_dims()
data_objects <- attach_default_units(data_objects, cedar_dims)
data_objects[["cedar_dims"]] <- cedar_dims

# The course dimension (ADR-001 step 4): one course_id per code, following the
# confirmed successions in course_code_history.csv. attach_course_ids() keys the
# sections, the class lists and the grades on it: subject_course is the course
# from here on, and listed_code the code the registrar used that term. Never
# saved: a confirmed row changes it at the next start, as a unit decision does.
cedar_courses <- build_cedar_courses(data_objects[["cedar_sections"]], data_objects[["cedar_registrations"]], cedar_dims)
data_objects <- attach_course_ids(data_objects, cedar_courses)
data_objects[["cedar_courses"]] <- cedar_courses$courses
data_objects[["cedar_course_codes"]] <- cedar_courses$codes
# The mapping files now decide the unit columns on the attached tables without
# changing any saved file, so they are an input to every cache keyed on those
# tables' fingerprints (caching cardinal rule 1): cedar_table_cache_hashes()
# folds this into each attached table's, and a mapping edit is a miss.
cedar_dims_hash <- cedar_dims_fingerprint(cedar_dims)

message("[global.R] Data loading complete. Validating CEDAR data structure...")

# Validate critical CEDAR datasets
# These validations ensure data is in CEDAR format before the app starts
validation_specs <- list(
  cedar_sections = c("section_id", "term", "department", "instructor_id", "subject_course", "part_term"),
  cedar_registrations = c("student_id", "term", "department", "final_grade", "credits", "subject_code", "level", "instructor_id", "part_term"),
  cedar_programs = c("term", "student_level", "program_type", "program_name", "dept_code", "student_college", "student_campus"),
  cedar_degrees = c("term", "degree", "major_code"),
  cedar_student_terms = c("student_id", "term", "enrolled", "returned_next_regular_term", "return_observable",
                          # the credit position every Pathways credit axis reads
                          "cumulative_attempted_unm_credits", "cumulative_completed_unm_credits",
                          "unm_credits_entering", "timeline_valid")
)

# cedar_student_terms is built by the transform from students, programs and
# degrees (ADR-001 step 2) and the deploy gate rebuilds it whenever one of them
# is newer. An app without it has no definition of enrolled or returned, so it
# does not start: Roadblocks and Course Dynamics retention read nothing else.
if (is.null(data_objects[["cedar_student_terms"]]) ||
    nrow(data_objects[["cedar_student_terms"]]) == 0) {
  stop("[global.R] cedar_student_terms is missing or empty in ", data_dir, ".\n",
       "  Build it with: Rscript --vanilla R/data-parsers/transform-to-cedar.R ",
       "--tables student_terms\n",
       "  (or run scripts/rebuild-programs-if-mappings-changed.R, which builds it ",
       "when it is missing or stale).")
}

validation_failed <- FALSE
for (key in names(validation_specs)) {
  if (!validate_cedar_data(data_objects[[key]], key, validation_specs[[key]])) {
    validation_failed <- TRUE
  }
}

if (validation_failed) {
  stop("[global.R] CEDAR data validation failed. Cannot start application.\n",
       "  Please ensure all data files are in CEDAR format.")
}

message("[global.R] ✅ All CEDAR data validated successfully!")

# ── Data edges ──────────────────────────────────────────────────────────────
# Read once from the loaded data, never derived from cedar_current_term. Local
# data runs behind the registrar and a term arrives in stages — registration
# months early, grades weeks late — so the last enrolled term and the last
# GRADEABLE term are routinely different. Bounding a grade-based rate by the
# enrollment edge produces a confident wrong number: before this existed, the
# DFW rate for the newest term read 0.3% against 6-8% for every other term,
# because the denominator counted every attempt while the numerator saw only
# the handful of grades that had posted. The cache-warming scripts call the
# same function, so the caches they write match what the app asks for. See the
# right-edge policy in AGENTS.md.
.report_edges <- cedar_report_edges(
  data_objects[["cedar_registrations"]],
  degrees = data_objects[["cedar_degrees"]]
)
cedar_edges <- .report_edges$edges
data_objects[["cedar_edges"]] <- cedar_edges
# Anything that reads a grade.
cedar_graded_through <- .report_edges$graded_through
# Settled enrollment reporting, trend comparisons and longitudinal follow-up:
# the last term whose registration has settled, so an in-flight term does not
# read as a collapse.
cedar_report_end_term <- .report_edges$report_end_term
# The newest term with any registrations. Descriptive enrollment charts (Dept
# Trends headcount, course enrollment, attempted SCH) run to here and label the
# terms after the graded edge as in progress -- see cedar_in_progress_terms().
cedar_report_latest_term <- .report_edges$report_latest_term
rm(.report_edges)
# The term dimension (ADR-001 step 1): one row per term in the loaded data,
# the edges above as per-term flags, the next and previous regular terms, and
# each term's first day and census date read from its sections. A reader may
# bound an analysis with filter(is_settled) instead of comparing against the
# globals above; the flags are the same edges, passed in, never recomputed.
cedar_terms <- build_cedar_terms(
  data_objects[["cedar_registrations"]],
  sections = data_objects[["cedar_sections"]],
  degrees  = data_objects[["cedar_degrees"]],
  edges    = cedar_edges
)
data_objects[["cedar_terms"]] <- cedar_terms
message(sprintf("[global.R] cedar_terms: %d terms, %s to %s", nrow(cedar_terms),
                cedar_terms$label[[1]], cedar_terms$label[[nrow(cedar_terms)]]))

# Pre-compute stable source hashes for cache keys. Each combines the loaded
# dimensions with file size and modification time, so a same-shape replacement
# still invalidates. Stored as globals so cache lookups do not touch large data.
# The cache-warming scripts call the same function, so the keys they write
# are the ones the app asks for.
list2env(cedar_table_cache_hashes(data_objects, cedar_source_fingerprints, cedar_dims_hash,
                                  unit_tables = names(CEDAR_ATTACHED_UNIT_COLUMNS)),
         envir = environment())
# Dept Trends uses content hashes, prepared once so individual tab requests
# never rescan source tables or invalidate just because a file was rewritten.
cedar_dept_source_hashes <- hash_dept_cache_sources(data_objects)
message(sprintf(
  paste0("[global.R] Cache hashes: students=%s sections=%s programs=%s ",
         "degrees=%s"),
  cedar_registrations_hash, cedar_sections_hash, cedar_programs_hash,
  cedar_degrees_hash
))

message("[global.R] Data objects ready:")
message("  - cedar_sections: ", nrow(data_objects[["cedar_sections"]]), " rows")
message("  - cedar_registrations: ", nrow(data_objects[["cedar_registrations"]]), " rows")
message("  - cedar_student_terms: ", nrow(data_objects[["cedar_student_terms"]]), " rows")
message("  - cedar_programs: ", nrow(data_objects[["cedar_programs"]]), " rows")
message("  - cedar_degrees: ", nrow(data_objects[["cedar_degrees"]]), " rows")
} # end data loading for docker

# ── The measure tables (ADR-001 step 6): built by the transform, loaded here ──
# cedar_attempts (every graded attempt classified once, R/branches/attempts.R),
# cedar_course_terms (the class list counted by course, term, campus and part
# of term, course-terms.R) and cedar_course_flows (every next-term course
# pair, course-flows.R) are built by transform_measures() over the class list
# as this file loads it: trimmed to cedar_min_term, keyed on the course and
# carrying the default units from the same mapping files. The app never
# builds one: a restart is a load. Each is refused, and the start stops, when
# it is missing, older than the class list, built from other mapping files or
# over another first term, or (its own check) from another build, outcome
# policy, edge or set of course codes. The deploy gate
# (scripts/rebuild-programs-if-mappings-changed.R) and the data refresh build
# them; by hand, CEDAR_MEASURES_REBUILD_HINT.
if (!is.null(data_objects[["cedar_registrations"]]) && nrow(data_objects[["cedar_registrations"]]) > 0) {
  data_objects <- c(data_objects, load_measure_tables(data_objects[["cedar_registrations"]], data_dir,
                                                     cedar_edges, cedar_dims_hash, cedar_min_term))
}

# ── Student holds (cedar_holds), for Bird's Eye > Holds ──────────────────────
# Built by the transform's holds stage when the Student Holds report has been
# pulled; without the file there is no holds table, and the page says so. Kept
# without the reason staff typed on each hold and who placed it
# (thin_cedar_holds()), which no page shows.
local({
  path <- file.path(data_dir, paste0("cedar_holds", get_data_extension()))
  if (file.exists(path)) {
    data_objects[["cedar_holds"]] <<- thin_cedar_holds(timed_read_data(path, basename(path)))
    message("[global.R] cedar_holds: ", format(nrow(data_objects[["cedar_holds"]]), big.mark = ","), " rows")
  } else {
    message("[global.R] No cedar_holds at ", path, ": the Student Holds report has not been pulled.")
  }
})

# ── Pre-compute data summary for Data & Usage page ─────────────────────────
# This avoids expensive reactive computations and makes the tab load instantly
message("[global.R] Pre-computing data summary...")

# Helper: per-term last-update dates for a dataset → named list(term_code = date_str)
.term_dates <- function(data) {
  if (is.null(data) || nrow(data) == 0) return(setNames(list(), character(0)))
  terms <- sort(unique(data[["term"]]), decreasing = TRUE)
  dates <- vapply(terms, function(t) {
    as.character(max(data[["as_of_date"]][data[["term"]] == t], na.rm = TRUE))
  }, character(1))
  setNames(as.list(dates), as.character(terms))
}

# Helper: choose which terms to display and in what order:
#   current | future summers (asc) | future non-summers (asc) | previous terms (desc)
#   Summers are shown but don't consume one of the 2 "previous" non-summer slots.
.select_display_terms <- function(available_terms, current_term) {
  available_terms <- as.integer(available_terms)
  is_summer <- function(t) (as.integer(t) %% 100L) == 60L
  non_sum <- sort(available_terms[!is_summer(available_terms)], decreasing = TRUE)
  summers <- sort(available_terms[ is_summer(available_terms)], decreasing = TRUE)
  next_ns   <- head(non_sum[non_sum >  current_term], 1L)
  curr_prev <- head(non_sum[non_sum <= current_term], 3L)   # current + 2 prev
  low  <- if (length(curr_prev) == 3L) curr_prev[3L] else 0L
  high <- if (length(next_ns)  == 1L) next_ns else Inf
  rel_sum <- summers[summers > low & summers < high]
  selected <- unique(as.integer(c(next_ns, curr_prev, rel_sum)))
  # Reorder: current first, then futures (summers then non-summers, nearest first), then prev desc
  curr    <- selected[selected == current_term]
  futures <- sort(selected[selected > current_term], decreasing = FALSE)
  fut_sum <- futures[ is_summer(futures)]
  fut_ns  <- futures[!is_summer(futures)]
  prev    <- sort(selected[selected < current_term], decreasing = TRUE)
  c(curr, fut_sum, fut_ns, prev)
}

# Helper: short human-readable term label with (next)/(curr) annotation
.term_label <- function(t) {
  t <- as.integer(t)
  yr <- t %/% 100L; ss <- t %% 100L
  season <- if (ss == 10L) "Sp" else if (ss == 80L) "Fa" else if (ss == 60L) "Su" else paste0("T", ss)
  paste0(season, " ", yr)
}

cedar_data_summary <- list()

# Sections
if (!is.null(data_objects[["cedar_sections"]]) && nrow(data_objects[["cedar_sections"]]) > 0) {
  cedar_data_summary$sections_count      <- nrow(data_objects[["cedar_sections"]])
  cedar_data_summary$sections_term_dates <- .term_dates(data_objects[["cedar_sections"]])
} else {
  cedar_data_summary$sections_count      <- 0L
  cedar_data_summary$sections_term_dates <- list()
}

# Students
if (!is.null(data_objects[["cedar_registrations"]]) && nrow(data_objects[["cedar_registrations"]]) > 0) {
  cedar_data_summary$students_count      <- nrow(data_objects[["cedar_registrations"]])
  cedar_data_summary$students_term_dates <- .term_dates(data_objects[["cedar_registrations"]])
  cedar_data_summary$students_status_dates <- class_list_status_date_coverage(data_objects[["cedar_registrations"]])
} else {
  cedar_data_summary$students_count      <- 0L
  cedar_data_summary$students_term_dates <- list()
}

# Programs
if (!is.null(data_objects[["cedar_programs"]]) && nrow(data_objects[["cedar_programs"]]) > 0) {
  cedar_data_summary$programs_count      <- nrow(data_objects[["cedar_programs"]])
  cedar_data_summary$programs_term_dates <- .term_dates(data_objects[["cedar_programs"]])
} else {
  cedar_data_summary$programs_count      <- 0L
  cedar_data_summary$programs_term_dates <- list()
}

# Degrees
if (!is.null(data_objects[["cedar_degrees"]]) && nrow(data_objects[["cedar_degrees"]]) > 0) {
  cedar_data_summary$degrees_count      <- nrow(data_objects[["cedar_degrees"]])
  cedar_data_summary$degrees_term_dates <- .term_dates(data_objects[["cedar_degrees"]])
} else {
  cedar_data_summary$degrees_count      <- 0L
  cedar_data_summary$degrees_term_dates <- list()
}

# Determine display terms: next + current + prev 2 non-summer + relevant summers
all_data_terms <- unique(unlist(lapply(
  c("cedar_sections","cedar_registrations","cedar_programs","cedar_degrees"),
  function(k) if (!is.null(data_objects[[k]])) data_objects[[k]][["term"]] else integer(0)
)))
cedar_data_summary$display_terms <- .select_display_terms(all_data_terms, cedar_current_term)

configured_default_term <- if (exists("cedar_default_term", inherits = FALSE)) {
  cedar_default_term
} else {
  NULL
}
cedar_default_term <- resolve_default_term_choice(
  all_data_terms,
  default_term = configured_default_term,
  fallback_term = cedar_current_term
)

# Human-readable label for the current term (e.g. 202610 → "Spring 2026")
cedar_current_term_label <- local({
  t  <- as.integer(cedar_current_term)
  yr <- t %/% 100L; ss <- t %% 100L
  season <- switch(as.character(ss), "10" = "Spring", "80" = "Fall", "60" = "Summer",
                   paste0("Term ", ss))
  paste0(season, " ", yr)
})

cedar_default_term_label <- if (!is.null(cedar_default_term)) {
  term_code_to_str(cedar_default_term)
} else {
  NULL
}

# The term the pages that follow registration open on (Regstats, Open Seats,
# Waitlists, Low Enrollment, Cancellations): the term students are registering
# for once its registration has begun, read from the tables at each start, and
# cedar_default_term until then (cedar_registration_term()). Nobody edits a
# setting in November or April for it.
.registration_term <- cedar_registration_term(data_objects[["cedar_terms"]], cedar_current_term,
                                              cedar_default_term)
cedar_default_reg_term <- as.character(.registration_term)
message("[global.R] Registration pages open on ", fmt_term(.registration_term),
        if (.registration_term == as.integer(cedar_default_term)) {
          ": the default term (no later term has students registered)"
        } else {
          paste0(": its registration has begun (the default term is ",
                 fmt_term(as.integer(cedar_default_term)), ")")
        })

# Pathways population selectors use small choice lists derived from the large
# cedar_programs table. Build them once at startup so each browser session does
# not scan the full program history before the Majors input becomes searchable.
# One Majors choice per program code (renames in program_code_history.csv joined), named
# from programs.csv; departments named from units.csv.
cedar_pathways_choices <- pathways_population_choice_lists(data_objects[["cedar_programs"]],
                                                           data_objects[["cedar_dims"]])
message("[global.R] Pathways choices ready: ",
        length(cedar_pathways_choices$program_choices), " programs, ",
        length(cedar_pathways_choices$dept_choices), " departments")

# Degree Explorer's boards: each compiled draft in place of its authored board,
# or added for a program with none, labelled draft or reviewed from the Catalog
# Review store (R/features/degree-drafts.R). Catalog Readings itself keeps the
# authored boards, the compiler's baseline.
CEDAR_DEGREE_DRAFTS <- read_degree_drafts(file.path(cedar_institution_dir(), "degree_drafts"),
                                          read_institution_file("programs", cedar_institution_dir()))
CEDAR_DEGREE_BOARDS <- publish_degree_drafts(CEDAR_DEGREE_CATALOG, CEDAR_DEGREE_ROADMAPS, CEDAR_DEGREE_DRAFTS,
  degree_board_review_status(CEDAR_DEGREE_DRAFTS, file.path(data_dir, "catalog-normalizations", cedar_institution_id())))
# Each degree's college, for Degree Explorer's College picker.
CEDAR_DEGREE_BOARDS$colleges <- degree_catalog_colleges(CEDAR_DEGREE_BOARDS$catalog, cedar_dims)
message("[global.R] Degree boards: ", sum(CEDAR_DEGREE_BOARDS$status$source == "compiled"), " compiled from the catalog, ",
        sum(CEDAR_DEGREE_BOARDS$status$review %in% "reviewed"), " of them reviewed")

# Timestamp when computed
cedar_data_summary$computed_at <- Sys.time()

message("[global.R] ✓ Data summary computed: ",
        length(cedar_data_summary$display_terms), " display terms (",
        paste(cedar_data_summary$display_terms, collapse = ", "), ")")

# Initialize logging system
message("[global.R] Initializing logging system...")
init_logging()

# ── Preload ─────────────────────────────────────────────────────────────────
# The home campuses the student pages offer (Retention, Graduation), labelled
# as every campus box is.
cedar_home_campuses <- cedar_campus_choices(data_objects[["cedar_student_terms"]], col = "student_campus")
# What the DFW Rates page offers: the teaching campuses and the graded terms.
# ui.R and the preload below both read them here.
cedar_dfw_rates_offers <- list(campuses = cedar_campus_choices(data_objects[["cedar_attempts"]]),
                               terms = unique(data_objects[["cedar_attempts"]]$term))
# What the Drops page offers: the teaching campuses and the terms with a
# class list. ui.R and the preload below both read them here.
cedar_drops_offers <- list(
  campuses = cedar_campus_choices(data_objects[["cedar_course_terms"]]),
  terms = unique(data_objects[["cedar_course_terms"]]$term[!is.na(data_objects[["cedar_course_terms"]]$cl_total)]))
# The campuses Course Dynamics opens on, in the order its picker lists them
# (the opening selection of a picker comes back in its list's order, and a
# result is shared under the campuses as the page sends them). ui.R selects
# them and the preload below builds for them.
cedar_course_dynamics_campuses <- intersect(
  sort(unique(data_objects[["cedar_sections"]]$campus)),
  cedar_campus_default(data_objects[["cedar_sections"]]))
# Graduation opens on the same view for everyone, and building it is the
# longest wait in the app (about 25 seconds on production, during which R
# answers no one). It is built here instead, in the background once the app is
# running, so the page opens at once: the opening scope's three groups side by
# side, each group's tab and the summer finishers. Any other scope is built when first asked for.
# Nothing is saved to disk: the results live in this process, like the tables
# they are counted from (cedar_preload_shared_results(), R/modules/ui-helpers.R).
# DFW Rates opens on one view too (12 seconds on production), and is built
# after Graduation: the jobs run one at a time. Holds' At Registration and
# Holds and Leaving read one payload (about 20 seconds on this machine's
# data), built after DFW Rates when the Student Holds report is loaded.
# Retention opened on a minute's wait for the first reader after every
# restart: seven results, of which only the first was behind its loading
# notice. They are built after Graduation, for falls and then springs
# (retention_preload_jobs(), R/modules/retention-dashboard.R).
# Headcount's program choices with nothing picked are asked for by every
# session as it starts, on whatever page it opened (the module's set-up fills
# its pickers). They are built first: about a second, and the first session of
# a process otherwise counts them itself (headcount_preload_jobs(), ISSUES M75).
# Course Dynamics > Downstream is opened for a course the reader picks, so no
# one view can be built ahead for everyone; the courses analysed most in the
# last month are, after the two pages above (downstream_preload_jobs(),
# R/modules/later-course.R): ten of them, or CEDAR_PRELOAD_COURSES when the
# environment sets it (0 for none: each course is about 40 seconds of this
# process on production, and a restart on a development machine should be
# ready at once).
cedar_preload_course_count <- suppressWarnings(as.integer(Sys.getenv("CEDAR_PRELOAD_COURSES", "10")))
if (is.na(cedar_preload_course_count) || cedar_preload_course_count < 0L) {
  stop("[global.R] CEDAR_PRELOAD_COURSES must be a whole number, 0 or more; it is '",
       Sys.getenv("CEDAR_PRELOAD_COURSES"), "'.", call. = FALSE)
}
cedar_preload_courses <- downstream_courses_ahead(read_report_timings(), cedar_preload_course_count)
message("[global.R] Downstream built ahead for: ",
        if (length(cedar_preload_courses) > 0L) paste(cedar_preload_courses, collapse = ", ") else "no course")
# Retention for each college it offers, falls only, comes last: about a
# minute a college, and a reader who picked one waited through it
# (retention_college_preload_jobs()). CEDAR_PRELOAD_COLLEGES = 1 builds them
# and docker-compose.yml sets it when .env does not; 0 is the setting for a
# development machine. Unset here is 0: a process the entrypoint did not
# start (an image older than the setting, a script) builds no college ahead.
cedar_preload_colleges <- Sys.getenv("CEDAR_PRELOAD_COLLEGES", "0")
if (!cedar_preload_colleges %in% c("0", "1")) {
  stop("[global.R] CEDAR_PRELOAD_COLLEGES must be 1 (build each college's Retention ahead) or 0; it is '",
       cedar_preload_colleges, "'.", call. = FALSE)
}
cedar_retention_colleges <- if (cedar_preload_colleges == "1") {
  graduation_college_choices(data_objects[["cedar_student_terms"]], data_objects[["cedar_dims"]])
}
message("[global.R] Retention built ahead for ", length(cedar_retention_colleges), " colleges, falls only")
# The colleges the College page offers, and what its This Term section reads:
# the term being registered for, which it opens on, the terms a reader may
# pick in its place, the campuses Regstats opens on and the screens' standard
# thresholds. ui.R, server.R and the preload below read them.
cedar_college_page_choices <- college_page_choices(data_objects[["cedar_dims"]], data_objects[["cedar_student_terms"]],
                                                   data_objects[["cedar_attempts"]])
cedar_this_term_settings <- list(term = cedar_default_reg_term,
                                 terms = this_term_choices(data_objects[["cedar_terms"]], cedar_default_reg_term),
                                 campus = cedar_campus_default(data_objects[["cedar_sections"]]),
                                 thresholds = cedar_regstats_thresholds)
# The tables Holds' two tabs read, for the preload here and the page (server.R).
cedar_holds_leaving_tables <- list(
  student_terms = data_objects[["cedar_student_terms"]], holds = data_objects[["cedar_holds"]],
  codes = CEDAR_HOLD_CODES, terms = data_objects[["cedar_terms"]], degrees = data_objects[["cedar_degrees"]],
  registrations = data_objects[["cedar_registrations"]], programs = data_objects[["cedar_programs"]],
  sections = data_objects[["cedar_sections"]], attempts = data_objects[["cedar_attempts"]],
  edges = data_objects[["cedar_edges"]])
# The catalog scans' archive, whose readings the preload stages into the
# catalog store (catalog_review_preload_jobs()).
cedar_catalog_scan_root <- file.path(data_dir, "catalog-scans", cedar_institution_id())
# How much the cache every session shares keeps (cedar_shared_result()):
# CEDAR_SHARED_CACHE_MB, megabytes. Shiny's own limit is 200, and the pages
# built ahead on production fill 172 of it, so the views readers open after
# them pushed built pages out. docker-compose.yml sets 500 when .env does not
# and compose.local.yml 200, for a development machine's small container.
# Unset here is 200: a process the entrypoint did not start (an image older
# than the setting, a script) keeps Shiny's limit. Shiny makes its cache
# before it runs this file, so the one made here replaces it; the
# build-ahead's last line says what the cache holds and what it keeps.
cedar_shared_cache_mb <- Sys.getenv("CEDAR_SHARED_CACHE_MB", "200")
if (!grepl("^[0-9]+$", cedar_shared_cache_mb) || as.numeric(cedar_shared_cache_mb) < 100) {
  stop("[global.R] CEDAR_SHARED_CACHE_MB must be a whole number of megabytes, 100 or more; it is '",
       cedar_shared_cache_mb, "'.", call. = FALSE)
}
shiny::shinyOptions(cache = cachem::cache_mem(max_size = as.numeric(cedar_shared_cache_mb) * 1024^2))
# A development machine builds no page ahead: `cedar_preload_pages <- FALSE`
# in its config/shiny_config.R. The fifty jobs take about seven and a half
# minutes of a ten-minute restart there, and leave the small container near
# its memory limit (ISSUES I128); without them the app is ready once the data
# is loaded and each page builds when first opened, as any scope not built
# ahead does. Unset is TRUE, production's setting.
cedar_preload_pages <- get0("cedar_preload_pages", ifnotfound = TRUE)
if (!isTRUE(cedar_preload_pages) && !isFALSE(cedar_preload_pages)) {
  stop("[global.R] cedar_preload_pages (config/shiny_config.R) must be TRUE or FALSE.", call. = FALSE)
}
# Holds' three tabs come early: together they take under half a minute, and
# behind Graduation's and Retention's builds a reader who opened Holds in the
# first minutes after a start waited for the queue (five minutes on production).
cedar_preload_shared_results(c(
  headcount_preload_jobs(data_objects[["cedar_programs"]], data_objects[["cedar_dims"]]),
  holds_preload_jobs(data_objects[["cedar_holds"]], CEDAR_HOLD_CODES, cedar_holds_leaving_tables),
  # The College page opens on This Term: every college, then each, in about
  # two seconds apiece.
  college_this_term_preload_jobs(
    list(registrations = data_objects[["cedar_registrations"]], sections = data_objects[["cedar_sections"]],
         course_terms = data_objects[["cedar_course_terms"]], dims = data_objects[["cedar_dims"]]),
    colleges = cedar_college_page_choices, term = cedar_this_term_settings$term,
    campus = cedar_this_term_settings$campus, thresholds = cedar_this_term_settings$thresholds),
  graduation_preload_jobs(
    list(student_terms = data_objects[["cedar_student_terms"]], programs = data_objects[["cedar_programs"]],
         degrees = data_objects[["cedar_degrees"]], terms = data_objects[["cedar_terms"]],
         dims = data_objects[["cedar_dims"]], edges = data_objects[["cedar_edges"]],
         attempts = data_objects[["cedar_attempts"]], boards = CEDAR_DEGREE_BOARDS),
    cedar_home_campuses),
  retention_preload_jobs(
    list(student_terms = data_objects[["cedar_student_terms"]], attempts = data_objects[["cedar_attempts"]],
         degrees = data_objects[["cedar_degrees"]], programs = data_objects[["cedar_programs"]],
         applicants = data_objects[["cedar_applicants"]], edges = data_objects[["cedar_edges"]],
         registrations = data_objects[["cedar_registrations"]], sections = data_objects[["cedar_sections"]],
         dims = data_objects[["cedar_dims"]]),
    cedar_home_campuses),
  dfw_rates_preload_jobs(
    list(attempts = data_objects[["cedar_attempts"]], student_terms = data_objects[["cedar_student_terms"]],
         applicants = data_objects[["cedar_applicants"]], programs = data_objects[["cedar_programs"]],
         dims = data_objects[["cedar_dims"]], edges = data_objects[["cedar_edges"]]),
    campuses = cedar_dfw_rates_offers$campuses, terms = cedar_dfw_rates_offers$terms),
  repeated_courses_preload_jobs(
    list(attempts = data_objects[["cedar_attempts"]], student_terms = data_objects[["cedar_student_terms"]],
         programs = data_objects[["cedar_programs"]], degrees = data_objects[["cedar_degrees"]],
         edges = data_objects[["cedar_edges"]]),
    campuses = cedar_dfw_rates_offers$campuses),
  # Course Formats offers what DFW Rates does: the same campuses and graded terms.
  course_formats_preload_jobs(
    list(attempts = data_objects[["cedar_attempts"]], sections = data_objects[["cedar_sections"]],
         student_terms = data_objects[["cedar_student_terms"]], dims = data_objects[["cedar_dims"]],
         edges = data_objects[["cedar_edges"]], formats = CEDAR_SECTION_FORMATS),
    campuses = cedar_dfw_rates_offers$campuses, terms = cedar_dfw_rates_offers$terms),
  downstream_preload_jobs(
    list(registrations = data_objects[["cedar_registrations"]], sections = data_objects[["cedar_sections"]],
         attempts = data_objects[["cedar_attempts"]], programs = data_objects[["cedar_programs"]],
         applicants = data_objects[["cedar_applicants"]], student_terms = data_objects[["cedar_student_terms"]],
         dims = data_objects[["cedar_dims"]], edges = data_objects[["cedar_edges"]]),
    courses = cedar_preload_courses, campus = cedar_course_dynamics_campuses),
  drops_preload_jobs(
    list(course_terms = data_objects[["cedar_course_terms"]], attempts = data_objects[["cedar_attempts"]],
         student_terms = data_objects[["cedar_student_terms"]], dims = data_objects[["cedar_dims"]],
         edges = data_objects[["cedar_edges"]], formats = CEDAR_SECTION_FORMATS,
         thresholds = cedar_regstats_thresholds),
    campuses = cedar_drops_offers$campuses, terms = cedar_drops_offers$terms),
  # Course Pairs offers DFW Rates' campuses. Half a minute in one piece, so
  # it comes after the pages built in seconds.
  course_pairs_preload_jobs(
    list(attempts = data_objects[["cedar_attempts"]], student_terms = data_objects[["cedar_student_terms"]],
         applicants = data_objects[["cedar_applicants"]], programs = data_objects[["cedar_programs"]],
         edges = data_objects[["cedar_edges"]]),
    campuses = cedar_dfw_rates_offers$campuses),
  # Half a minute or more in one piece, and no page waits for it.
  catalog_review_preload_jobs(cedar_catalog_scan_root),
  # Last: a quarter of an hour on production, each college's first run.
  if (length(cedar_retention_colleges) > 0L) retention_college_preload_jobs(
    list(student_terms = data_objects[["cedar_student_terms"]], attempts = data_objects[["cedar_attempts"]],
         degrees = data_objects[["cedar_degrees"]], programs = data_objects[["cedar_programs"]],
         applicants = data_objects[["cedar_applicants"]], edges = data_objects[["cedar_edges"]],
         registrations = data_objects[["cedar_registrations"]], sections = data_objects[["cedar_sections"]],
         dims = data_objects[["cedar_dims"]]),
    cedar_home_campuses, cedar_retention_colleges)), ahead = cedar_preload_pages)

message("[global.R] Loading ui.R and server.R...")
source("ui.R")
# server.R's last line reads this: nothing is compiled yet at this read.
cedar_compiled_server <- NULL
source("server.R")

# ── Compile the servers now ─────────────────────────────────────────────────
# R compiles a function as it is first used. Left to that, the first person to
# open CEDAR after a restart waits while every module's server is compiled
# (4.5 seconds here, more on production; ISSUES I81), and the second while the
# server function is (3 more). Compiled at start, that wait is part of the
# start, which the restart's own warm-up request sits through instead. Shiny
# reads server.R again for the first session and runs what that read returns,
# so the file's last line hands back the function compiled here
# (cedar_server_to_run()).
.compile_started <- Sys.time()
for (.module_server in ls(globalenv(), pattern = "Server$")) {
  if (is.function(get(.module_server, envir = globalenv()))) {
    assign(.module_server, compiler::cmpfun(get(.module_server, envir = globalenv())), envir = globalenv())
  }
}
cedar_compiled_server <- cedar_compile_server(server, "server.R")
message(sprintf("[global.R] Server functions compiled in %.1fs",
                as.numeric(difftime(Sys.time(), .compile_started, units = "secs"))))
rm(.module_server, .compile_started)
