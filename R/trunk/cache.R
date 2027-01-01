# CEDAR Caching System
# Functions to cache expensive computations like course-neighbors analysis

# v2 filters to final registered rows and adds exact concurrent-course
# student-term denominators used by the Course Dynamics treemap/table.
# v3 includes every analytical scope field and source-content fingerprints.
# v4 reads by course (course_id; ADR-001 step 4) and keys the renames in scope.
# v5 drops the concurrent courses' classification split, which no reader used
# and the loaded class list no longer carries (ADR-001 step 5).
# v6: where_to and where_from are read off cedar_course_flows (ADR-001 step 7
# group 4), bounded at the table's enrolled_edge, which the scope carries.
# v7: the Course Flows tab (now Other Courses) no longer saves the same-term courses (where_at);
# Courses Taken Alongside counts them by major, uncached.
cedar_course_neighbors_cache_version <- 7L

# Regstats v2 uses a separate prior-only baseline for every reported term;
# v3 preserves one reporting row when source sections carry different titles;
# v4 aligns saturation to class-list census and adds lifecycle drop-rate context.
# v5 aligns High Waitlists to shared class-list true demand.
# v6 reads by course (course_id; ADR-001 step 4): the payload records the
#    renames it was counted over, and a payload counted over others is a miss.
# v7 reads the lifecycle history and the saturation seats off cedar_course_terms
#    (ADR-001 step 7, group 3): unknown seats are NA capacity, never the
#    headcount, and a zero-seat, zero-student section is not an offering.
# v8 the table counts a crosslisted section once, under its home listing
#    (cedar_course_terms build 4): a partner listing has students and no seats.
# v9 adds course_context: every raised course's census, usual census and fill,
#    whichever screen raised it (the registration watch's two axes).
# v10 adds waits_by_course: the waiting students by course, each once, which
#    the registration watch reads (a topics course has a `waits` row per title).
# v11 adds count_point (each reported part of term's pull and census dates)
#    and `at_census` on every reported row, and drops the overview cards'
#    `summary`.
# v12: a course with a class of its own and a partner listing of another class
#    is screened on the seats of both (cedar_course_terms build 6).
#    A course that is only a partner code is still not screened (ISSUES D11).
# v13: the dashboard profile no longer has a near full of its own (it was
#    85%): a run kept under it is not read again.
# v14: the dashboard profile lists a course at 3 students waiting, not 2.
# v15: the drop screens raise more drops than usual only.
# v16 adds near_full_by_college, the courses judged and near full by college.
cedar_regstats_cache_version <- 16L

course_neighbors_content_hash <- function(df, relevant_cols) {
  cols <- intersect(relevant_cols, names(df))
  payload <- if (length(cols) > 0L) df[, cols, drop = FALSE] else df
  substr(digest::digest(payload), 1, 10)
}

cedar_cache_object_hash <- function(value, source_fingerprint = NULL) {
  dimensions <- if (is.data.frame(value)) {
    list(nrow(value), ncol(value), source_fingerprint)
  } else {
    list(length(value), source_fingerprint)
  }
  substr(digest::digest(dimensions), 1, 10)
}

# A saved file's fingerprint: its path, size and modification time, so a
# same-shape replacement still changes a hash.
cedar_source_fingerprint <- function(path) {
  info <- file.info(path)
  list(path = normalizePath(path, mustWork = FALSE), size = unname(info$size),
       modified = as.character(info$mtime))
}

#' The source hashes the app's cache keys read, for every loader
#'
#' global.R and the cache-warming scripts both call this, so a cache a script
#' writes is the one the app asks for. A table whose unit columns are attached
#' at load folds in the mapping files' fingerprint: a mapping edit is a miss.
#' @param data_objects The loaded tables, as the app holds them.
#' @param fingerprints Named list of cedar_source_fingerprint(), one per table.
#' @param dims_hash cedar_dims_fingerprint() of the dimensions loaded.
#' @param unit_tables The tables whose unit columns are attached at load
#'   (names(CEDAR_ATTACHED_UNIT_COLUMNS)).
#' @return Named list: `cedar_registrations_hash`, `cedar_sections_hash`,
#'   `cedar_programs_hash`, `cedar_degrees_hash` (the global names the keys
#'   read), a table not loaded left out.
cedar_table_cache_hashes <- function(data_objects, fingerprints, dims_hash, unit_tables) {
  tables <- c("cedar_registrations", "cedar_sections", "cedar_programs", "cedar_degrees")
  hashes <- lapply(tables, function(name) {
    if (is.null(data_objects[[name]])) return(NULL)
    fp <- fingerprints[[name]]
    if (is.null(fp)) stop("[cache.R] cedar_table_cache_hashes(): no source fingerprint for ", name, call. = FALSE)
    if (name %in% unit_tables) fp[["dims"]] <- dims_hash
    cedar_cache_object_hash(data_objects[[name]], fp)
  })
  hashes <- stats::setNames(hashes, paste0(tables, "_hash"))
  hashes[!vapply(hashes, is.null, logical(1))]
}

# Get cache directory path
get_cache_dir <- function() {
  cache_dir <- file.path(cedar_base_dir, "data", "cache")
  if (!dir.exists(cache_dir)) {
    dir.create(cache_dir, recursive = TRUE)
    message("[cache.R] Created cache directory: ", cache_dir)
  }
  return(cache_dir)
}

# Write a qs cache entry beside its final destination, then atomically rename
# it into place. tempfile() adds a random suffix as well as the process ID;
# separate containers can share a PID, so PID-only names are not sufficient on
# a shared cache volume. The on-exit cleanup handles interrupted/failed writes.
save_qs_cache_atomic <- function(value, cache_file) {
  tmp_file <- tempfile(
    pattern = paste0(basename(cache_file), ".tmp-", Sys.getpid(), "-"),
    tmpdir = dirname(cache_file)
  )
  on.exit({
    if (file.exists(tmp_file)) unlink(tmp_file)
  }, add = TRUE)

  qs2::qs_save(value, tmp_file)
  if (!file.rename(tmp_file, cache_file)) {
    stop("could not move temporary cache file into place")
  }

  invisible(cache_file)
}

# Generate cache key for course-neighbors data.
# Bump cedar_course_neighbors_cache_version whenever course-neighbor cached
# payload shape or computation logic changes. Data hashes handle source refreshes;
# the manual version handles code changes against the same data.
# Uses pre-computed global hashes (set at startup in global.R) when available
# to avoid re-running digest::digest() on the full data dimensions every lookup.
# Falls back to computing the hash inline if the globals are absent (e.g. in tests).
get_course_neighbors_cache_key <- function(course_code, students, courses, scope = list()) {
  students_hash <- if (exists("cedar_registrations_hash", envir = .GlobalEnv)) {
    cedar_registrations_hash
  } else {
    course_neighbors_content_hash(
      students,
      c("student_id", "term", "subject_course", "campus", "college",
        "term_type", "registration_status_code")
    )
  }

  courses_hash <- if (exists("cedar_sections_hash", envir = .GlobalEnv)) {
    cedar_sections_hash
  } else {
    course_neighbors_content_hash(
      courses,
      c("term", "subject_course", "campus", "college", "department", "course_title")
    )
  }

  scope <- scope %||% list()
  campus <- sort(scope$course_campus %||% scope$campus %||% character(0))
  campus_key <- if (length(campus) > 0) {
    paste0("campus-", paste(gsub("[^A-Za-z0-9]+", "-", campus), collapse = "-"))
  } else {
    "campus-all"
  }
  normalized_scope <- scope[sort(names(scope))]
  normalized_scope <- lapply(normalized_scope, function(x) {
    if (length(x) > 1L) sort(as.character(x)) else as.character(x)
  })
  scope_key <- paste0(campus_key, "-scope-",
                      substr(digest::digest(normalized_scope), 1, 10))

  paste0("v", cedar_course_neighbors_cache_version, "_",
         gsub(" ", "_", course_code), "_", scope_key, "_",
         students_hash, "_", courses_hash)
}

# Save course-neighbors data to cache
save_course_neighbors_cache <- function(course_code, course_neighbors_data, students, courses, scope = list()) {
  tryCatch({
    cache_dir <- get_cache_dir()
    cache_key <- get_course_neighbors_cache_key(course_code, students, courses, scope)
    cache_file <- file.path(cache_dir, paste0("course_neighbors_", cache_key, ".qs"))
    
    save_qs_cache_atomic(course_neighbors_data, cache_file)
    message("[cache.R] Saved course-neighbors cache for ", course_code, " to ", basename(cache_file))
    
    return(TRUE)
  }, error = function(e) {
    message("[cache.R] Error saving cache: ", e$message)
    return(FALSE)
  })
}

# Load course-neighbors data from cache
load_course_neighbors_cache <- function(course_code, students, courses, scope = list()) {
  tryCatch({
    cache_dir <- get_cache_dir()
    cache_key <- get_course_neighbors_cache_key(course_code, students, courses, scope)
    cache_file <- file.path(cache_dir, paste0("course_neighbors_", cache_key, ".qs"))
    
    if (file.exists(cache_file)) {
      # Check if cache is recent (e.g., less than 7 days old)
      cache_age_days <- as.numeric(difftime(Sys.time(), file.mtime(cache_file), units = "days"))
      
      if (cache_age_days < 7) {
        course_neighbors_data <- qs2::qs_read(cache_file)
        message("[cache.R] Loaded course-neighbors cache for ", course_code, " (", round(cache_age_days, 1), " days old)")
        return(course_neighbors_data)
      } else {
        message("[cache.R] Cache for ", course_code, " is stale (", round(cache_age_days, 1), " days old)")
        # Optionally delete stale cache
        file.remove(cache_file)
      }
    } else {
      message("[cache.R] No cache found for ", course_code)
    }
    
    return(NULL)
  }, error = function(e) {
    message("[cache.R] Error loading cache: ", e$message)
    return(NULL)
  })
}

# Clear all cached data
clear_all_caches <- function() {
  cache_dir <- get_cache_dir()
  cache_files <- list.files(cache_dir, pattern = "\\.qs($|\\.tmp)", full.names = TRUE)
  
  if (length(cache_files) > 0) {
    file.remove(cache_files)
    message("[cache.R] Cleared ", length(cache_files), " cache files")
  } else {
    message("[cache.R] No cache files to clear")
  }
}

# Clear cache for specific course
clear_course_cache <- function(course_code) {
  cache_dir <- get_cache_dir()
  safe_course <- gsub(" ", "_", course_code)
  pattern <- paste0("^course_neighbors_(v[0-9]+_)?", safe_course, "_.*\\.qs($|\\.tmp)")
  cache_files <- list.files(cache_dir, pattern = pattern, full.names = TRUE)
  
  if (length(cache_files) > 0) {
    file.remove(cache_files)
    message("[cache.R] Cleared ", length(cache_files), " cache file(s) for ", course_code)
  } else {
    message("[cache.R] No cache files found for ", course_code)
  }
}

# ---- Dept Tab Cache ----------------------------------------------------------
#
# Per-tab caching: one file per (dept, tab, analytical scope, data snapshot).
# File names: dept_v{version}_{code}_{end_term}_{tab}_{scope}_{hash}.qs
#   e.g.  dept_v7_HIST_202680_hc_all_a1b2c3d4e5f6.qs
#         dept_v7_HIST_202680_enrl_ABQ-EA_a1b2c3d4e5f6.qs
#
# Cache stores compact, ready-to-render plots with their analytical tables, but
# no live source data or configuration. Source tables are consulted only while
# computing an uncached tab; they are not retained in session state. Keeping
# the plots makes a warmed request a deserialization path instead of repeating
# chart construction in every Shiny session.
#
# Cache lifetime is content-addressed: source-data fingerprints, report-window
# settings, result-affecting scope, and a manual version determine validity.
# This avoids throwing away unchanged longitudinal work every Monday. The
# Enrollment tab also carries the calendar year because its five-year SCH view
# is defined relative to the current year.

# Generate the per-tab cache key.
# Bump when the cached payload's SHAPE or MEANING changes, so stale files are
# ignored instead of silently reused. Earlier keys were only dept + term + ISO
# week, so a payload written early in the week survived code and data changes.
#   v2 — payload no longer carries `palette` (it is config, not data; a stored
#        "Spectral" from an older config was overriding the CEDAR palette on
#        every Dept Trends chart that takes a palette argument).
#   v3 — key includes source-data dimension hashes, matching the other cache
#        families. Corrected same-week data should invalidate without requiring
#        a manual cache clear or waiting for Monday.
#   v4 — all main Dept Trends tab payloads are cacheable; keys include the
#        tab-specific campus/current-term scope and no longer expire by week.
#   v5 — payloads retain ready-to-render plots. The live report palette is
#        fingerprinted in the key so a style change creates a cache miss, while
#        the configuration value itself remains outside the cached payload.
#   v6 — Credit Hours payloads skip hidden faculty and duplicate all-undergrad
#        work; the faculty join could prevent every visible SCH chart from
#        loading when faculty data was unavailable.
#   v7 — tab-specific content hashes preserve caches across unrelated table
#        updates and unchanged file rewrites.
#   v8 — Headcount charts draw one series per program instead of one per
#        program_type, which had merged a department's programs (PADM's MPA,
#        MHA, and MPP) into a single unlabelled "Major" bar.
#   v9 — charts run to the newest enrolled term (cedar_report_latest_term) and
#        SCH is attempted rather than earned hours (credit-hours 2.0.0).
#   v10 — SCH is counted at census, late drops at their section's credit value,
#        with the end-of-term count beside it (credit-hours 3.0.0).
#   v11 — SCH by major reads each row's major off cedar_student_terms, named
#        through the programs table (credit_hours_by_major(); ADR-001 step 2).
#   v12 — the loaded tables are keyed on the course (attach_course_ids()), so a
#        renamed course's rows are one course in every tab (ADR-001 step 4).
#   v13 — the student donuts read each seat's major and class standing off
#        cedar_student_terms (ADR-001 step 5); the enrl tab hashes it.
#   v14 — Headcount charts title their axes in words ("Students", no
#        `student_count`). The charts are stored in the payload.
#   v15 — the Credit Hours charts name their terms and course levels in words.
#   v16 — Credit Hours and the Gen Ed comparison count every campus in the
#        reader's scope, where they kept only the default campuses.
cedar_dept_cache_version <- 16L

# Include lookup-derived labels/department metadata where a tab uses them.
# Credit Hours reads class lists, sections for late drops' credit values, the
# student-term table for each row's major and programs for its name.
# cedar_dims: unit, college and program names are read off the dimension
# tables since ADR-001 step 3, so a mapping edit that renames one must miss too.
DEPT_CACHE_TABLES <- list(
  hc = c("cedar_programs", "cedar_dims"),
  enrl = c("cedar_registrations", "cedar_sections", "cedar_student_terms", "cedar_programs", "cedar_dims"),
  deg = c("cedar_degrees", "cedar_dims"),
  ch = c("cedar_registrations", "cedar_sections", "cedar_student_terms", "cedar_programs", "cedar_dims"),
  demo = "cedar_programs"
)

#' Hash an object's content without copying it
#'
#' digest::digest() serializes its whole argument into memory before hashing:
#' 943 MB for the loaded class list, on top of the 496 MB table, which was the
#' app's start-up peak (3.4 of 3.83 GiB in Docker, 2026-11-07).
#' rlang::hash() streams the serialization into the hash instead (+1 MB, 2.5 s
#' for the six dept-cache sources). Any change to a value, a column, the row
#' order or an attribute changes it; the same content in the same
#' representation gives the same hash.
cedar_content_hash <- function(x) rlang::hash(x)

# Compute once for the loaded snapshot in both the app and the cache warmer.
# Hash values rather than file metadata: a corrected value invalidates even if
# dimensions stay fixed, while copying or rewriting unchanged data does not.
hash_dept_cache_sources <- function(data_objects,
                                    tables = unique(unlist(DEPT_CACHE_TABLES))) {
  stats::setNames(vapply(tables, function(name) {
    cedar_content_hash(data_objects[[name]])
  }, character(1)), tables)
}

normalize_dept_cache_scope <- function(tab, opt = list()) {
  opt <- opt %||% list()
  palette <- opt[["palette"]]
  if (is.null(palette)) {
    palette <- get0(
      "cedar_report_palette",
      envir = .GlobalEnv,
      inherits = TRUE,
      ifnotfound = NULL
    )
  }
  common <- list(
    prog = sort(as.character(opt[["prog"]] %||% character(0))),
    palette = palette %||% character(0)
  )

  if (identical(tab, "enrl")) {
    return(c(common, list(
      campus = sort(as.character(opt[["campus"]] %||% character(0))),
      current_term = as.character(opt[["current_term"]] %||% character(0)),
      analysis_year = format(Sys.Date(), "%Y")
    )))
  }
  if (identical(tab, "ch")) {
    return(c(common, list(
      campus = sort(as.character(opt[["campus"]] %||% character(0)))
    )))
  }
  common
}

get_dept_cache_key <- function(dept_code, tab, data_objects, opt = list()) {
  scope <- normalize_dept_cache_scope(tab, opt)
  tables <- DEPT_CACHE_TABLES[[tab]]
  if (is.null(tables)) stop("Unknown Dept Trends cache tab: ", tab)
  source_hashes <- get0("cedar_dept_source_hashes", envir = .GlobalEnv)
  if (is.null(source_hashes)) {
    source_hashes <- hash_dept_cache_sources(data_objects, tables)
  }
  key_obj <- list(
    version = cedar_dept_cache_version,
    dept = dept_code,
    start_term = cedar_report_start_term,
    end_term = cedar_report_end_term,
    latest_term = cedar_report_latest_term,
    tab = tab,
    scope = scope,
    source_hashes = source_hashes[tables]
  )
  scope_token <- cache_safe_token(scope[["campus"]] %||% character(0))
  paste0("dept_v", cedar_dept_cache_version, "_", dept_code, "_",
         cedar_report_latest_term, "_", tab, "_", scope_token, "_",
         substr(digest::digest(key_obj), 1, 12))
}

# Backward-compatible key helper for diagnostics that treat Headcount as the
# department profile's base artifact.
get_dept_report_cache_key <- function(dept_code, data_objects, opt = list()) {
  get_dept_cache_key(dept_code, "hc", data_objects, opt)
}

# Save one ready-to-render tab payload for a department.
# Strips any legacy data_objects_filt field and live configuration before an
# atomic temporary-file rename. A process-specific temporary name prevents two
# Shiny workers warming the same cache key from writing the same intermediate
# file.
#
# `palette` is deliberately NOT persisted: it comes from cedar_report_palette
# (configuration), not from the data. Storing it meant a cache written under an
# older config kept forcing that palette on every chart long after the config
# changed. Its value now participates in the cache key, so a palette change
# invalidates the stored plots without making configuration part of the payload.
compact_plotly_cache_value <- function(value) {
  if (inherits(value, "plotly")) {
    # plotly's unevaluated formulas retain their construction environments.
    # Serializing those environments can pull the app's source tables into a
    # nominally small chart cache. Build the traces once, then discard the
    # formula/data machinery that renderPlotly no longer needs.
    value <- plotly::plotly_build(value)
    value$x$visdat <- NULL
    value$x$cur_data <- NULL
    value$x$attrs <- list()
    value$x$layoutAttrs <- NULL
    value$preRenderHook <- NULL
    return(value)
  }
  if (inherits(value, "ggplot") || is.data.frame(value) || !is.list(value)) {
    return(value)
  }

  value_attributes <- attributes(value)
  value <- lapply(value, compact_plotly_cache_value)
  attributes(value) <- value_attributes
  value
}

cache_dept_tab <- function(dept_code, tab, data, data_objects, opt = list()) {
  tryCatch({
    cache_dir  <- get_cache_dir()
    cache_file <- file.path(cache_dir, paste0(get_dept_cache_key(dept_code, tab, data_objects, opt), ".qs"))
    data_to_save <- data[!names(data) %in% c("data_objects_filt", "palette")]
    if ("plots" %in% names(data_to_save)) {
      data_to_save$plots <- compact_plotly_cache_value(data_to_save$plots)
    }
    save_qs_cache_atomic(data_to_save, cache_file)
    size_mb <- round(file.size(cache_file) / 1024 / 1024, 1)
    message("[cache.R] Saved dept ", tab, " cache for ", dept_code,
            " (", basename(cache_file), ", ", size_mb, " MB)")
    TRUE
  }, error = function(e) {
    message("[cache.R] Error saving dept ", tab, " cache: ", e$message)
    FALSE
  })
}

# Load one tab's cached data. Returns NULL on miss or error.
load_dept_tab_cache <- function(dept_code, tab, data_objects, opt = list()) {
  tryCatch({
    cache_dir  <- get_cache_dir()
    cache_file <- file.path(cache_dir, paste0(get_dept_cache_key(dept_code, tab, data_objects, opt), ".qs"))
    if (file.exists(cache_file)) {
      data <- qs2::qs_read(cache_file)
      message("[cache.R] Loaded dept ", tab, " cache for ", dept_code,
              " (", basename(cache_file), ")")
      return(data)
    }
    message("[cache.R] No dept ", tab, " cache for ", dept_code)
    NULL
  }, error = function(e) {
    message("[cache.R] Error loading dept ", tab, " cache: ", e$message)
    NULL
  })
}

# Named wrappers keep callers explicit about which payload they are storing.
cache_dept_headcount      <- function(dept_code, data, data_objects, opt = list()) cache_dept_tab(dept_code, "hc", data, data_objects, opt)
load_dept_headcount_cache <- function(dept_code, data_objects, opt = list()) load_dept_tab_cache(dept_code, "hc", data_objects, opt)
cache_dept_enrollment      <- function(dept_code, data, data_objects, opt = list()) cache_dept_tab(dept_code, "enrl", data, data_objects, opt)
load_dept_enrollment_cache <- function(dept_code, data_objects, opt = list()) load_dept_tab_cache(dept_code, "enrl", data_objects, opt)
cache_dept_degrees      <- function(dept_code, data, data_objects, opt = list()) cache_dept_tab(dept_code, "deg", data, data_objects, opt)
load_dept_degrees_cache <- function(dept_code, data_objects, opt = list()) load_dept_tab_cache(dept_code, "deg", data_objects, opt)
cache_dept_credit_hours      <- function(dept_code, data, data_objects, opt = list()) cache_dept_tab(dept_code, "ch", data, data_objects, opt)
load_dept_credit_hours_cache <- function(dept_code, data_objects, opt = list()) load_dept_tab_cache(dept_code, "ch", data_objects, opt)
cache_dept_demographics      <- function(dept_code, data, data_objects, opt = list()) cache_dept_tab(dept_code, "demo", data, data_objects, opt)
load_dept_demographics_cache <- function(dept_code, data_objects, opt = list()) load_dept_tab_cache(dept_code, "demo", data_objects, opt)

# ---- Dept Dashboard Cache ---------------------------------------------------
#
# Dept Dashboard is the selected-term home for chairs, so this cache is keyed to
# one explicit dashboard request: dept + campus scope + snapshot term + date.
# The date key makes the cache naturally daily, while the data dimension hashes
# separate cache files when the app restarts against changed CEDAR tables.

# v4 — CEDAR_PALETTE slot order changed in v2; v3 briefly added a Dept Trends
# student_donuts bundle to the dashboard payload; v4 restores the dashboard to
# its headcount-line payload. Bump on any palette or plot shape change.
# v5 invalidates the embedded Regstats flags after the prior-history repair.
# v6 invalidates embedded flags after title enrichment stopped duplicating rows.
# v7 carries source-aligned saturation flags and lifecycle drop-rate context.
# v8 aligns high-waitlist flags with class-list true demand.
# v9 SCH shifts use attempted rather than earned hours (credit-hours 2.0.0).
# v10 carries headcount_scope, the facts behind the headcount cards' scope bar.
# v11 SCH shifts count census SCH (credit-hours 3.0.0).
# v12 major donuts and composition shifts name codes from programs.csv (dims),
#     not the retired cedar_lookups; the key hashes the dimension tables too.
# v13 reads by course (course_id; ADR-001 step 4): course history, flags and
#     waitlist follow a course across its codes, and course tables carry
#     former_codes. The key already hashes the dims, course_code_history included.
# v14 major donuts and composition shifts read each seat's major and class
#     standing off cedar_student_terms (ADR-001 step 5).
# v15 the Regstats flags read cedar_course_terms (ADR-001 step 7), which the
#     key now hashes: a rebuilt table under the same class list is a miss.
# v16 the payload records the campuses it read (`campus`), for This Term's
#     method notes, and no longer holds current_enrl_vs_avg: the This Term
#     section replaced the above- and below-average lists.
# v17 its run of the screens lists a course at 3 students waiting, not 2 (the
#     key does not hash the dashboard's thresholds).
# v18 the payload no longer holds the waitlist review (`high_waitlist`,
#     `waitlist_info`): the page's waitlists are This Term's card.
cedar_dept_dashboard_cache_version <- 18L

cache_value_or <- function(x, default) {
  if (is.null(x) || length(x) == 0) default else x
}

cache_safe_token <- function(x, default = "all") {
  x <- as.character(x)
  x <- x[!is.na(x) & nzchar(x)]
  if (length(x) == 0) return(default)
  gsub("[^A-Za-z0-9]+", "-", paste(sort(unique(x)), collapse = "-"))
}

get_cache_table_dim_hash <- function(data_objects, table_name, global_hash_name) {
  if (exists(global_hash_name, envir = .GlobalEnv)) {
    return(get(global_hash_name, envir = .GlobalEnv))
  }
  tbl <- data_objects[[table_name]]
  if (is.null(tbl)) return("missing")
  cedar_cache_object_hash(tbl)
}

get_dept_dashboard_cache_key <- function(opt, data_objects, cache_date = Sys.Date()) {
  dept <- cache_value_or(opt[["dept_code"]], "unknown")
  term <- cache_value_or(opt[["term"]], if (exists("cedar_current_term", envir = .GlobalEnv)) {
    cedar_current_term
  } else {
    "unknown-term"
  })
  campus <- cache_value_or(opt[["campus"]], opt[["course_campus"]])
  campus_key <- cache_safe_token(campus)
  date_key <- format(as.Date(cache_date), "%Y%m%d")
  campus_values <- cache_value_or(campus, character(0))

  key_obj <- list(
    version = cedar_dept_dashboard_cache_version,
    dept = dept,
    term = as.character(term),
    campus = sort(campus_values),
    date = date_key,
    students_hash = get_cache_table_dim_hash(data_objects, "cedar_registrations", "cedar_registrations_hash"),
    sections_hash = get_cache_table_dim_hash(data_objects, "cedar_sections", "cedar_sections_hash"),
    programs_hash = get_cache_table_dim_hash(data_objects, "cedar_programs", "cedar_programs_hash"),
    # Each seat's major and class standing on the donuts and composition shifts
    # (ADR-001 step 5); global.R hashes it once at start for Dept Trends.
    student_terms_hash = get0("cedar_dept_source_hashes", envir = .GlobalEnv,
                              ifnotfound = list())[["cedar_student_terms"]] %||%
      cedar_content_hash(data_objects[["cedar_student_terms"]]),
    # The mapping files name every major on the dashboard, so a renamed program
    # or a decided unit is a miss (ADR-001 step 3); the tables are small.
    dims_hash = digest::digest(data_objects[["cedar_dims"]], algo = "xxhash64"),
    # The Regstats flags read the course-term measure table (ADR-001 step 7):
    # a table rebuilt under another build or rule is a miss. It is small.
    course_terms_hash = cedar_content_hash(data_objects[["cedar_course_terms"]])
  )

  paste0(
    "dashboard_dept_",
    cache_safe_token(dept, "unknown"),
    "_", cache_safe_token(term, "unknown-term"),
    "_", campus_key,
    "_", date_key,
    "_", substr(digest::digest(key_obj), 1, 12)
  )
}

save_dept_dashboard_cache <- function(opt, data, data_objects) {
  tryCatch({
    cache_dir  <- get_cache_dir()
    cache_file <- file.path(cache_dir, paste0(get_dept_dashboard_cache_key(opt, data_objects), ".qs"))
    save_qs_cache_atomic(data, cache_file)
    size_mb <- round(file.size(cache_file) / 1024 / 1024, 1)
    message("[cache.R] Saved dept dashboard cache (", basename(cache_file), ", ", size_mb, " MB)")
    TRUE
  }, error = function(e) {
    message("[cache.R] Error saving dept dashboard cache: ", e$message)
    FALSE
  })
}

load_dept_dashboard_cache <- function(opt, data_objects) {
  tryCatch({
    cache_dir  <- get_cache_dir()
    cache_file <- file.path(cache_dir, paste0(get_dept_dashboard_cache_key(opt, data_objects), ".qs"))
    if (file.exists(cache_file)) {
      data <- qs2::qs_read(cache_file)
      message("[cache.R] Loaded dept dashboard cache (", basename(cache_file), ")")
      return(data)
    }
    message("[cache.R] No dept dashboard cache for this query")
    NULL
  }, error = function(e) {
    message("[cache.R] Error loading dept dashboard cache: ", e$message)
    NULL
  })
}

clear_dept_dashboard_cache <- function(dept_code = NULL) {
  cache_dir <- get_cache_dir()
  pattern <- if (is.null(dept_code)) {
    "^dashboard_dept_.*\\.qs($|\\.tmp)"
  } else {
    paste0("^dashboard_dept_", cache_safe_token(dept_code, "unknown"), "_.*\\.qs($|\\.tmp)")
  }
  cache_files <- list.files(cache_dir, pattern = pattern, full.names = TRUE)
  if (length(cache_files) > 0) {
    file.remove(cache_files)
    message("[cache.R] Cleared ", length(cache_files), " dept dashboard cache file(s)")
  } else {
    message("[cache.R] No dept dashboard cache files to clear")
  }
  invisible(length(cache_files))
}

# Clear dept cache files.  Pass dept_code to clear one dept, NULL for all.
# Matches all tab suffixes (_hc, _enrl, _deg, ...) and orphaned .tmp files.
clear_dept_cache <- function(dept_code = NULL) {
  cache_dir   <- get_cache_dir()
  qs_pattern  <- if (is.null(dept_code)) "^dept_.*\\.qs$"  else paste0("^dept_", dept_code, "_.*\\.qs$")
  tmp_pattern <- if (is.null(dept_code)) "^dept_.*\\.qs\\.tmp" else paste0("^dept_", dept_code, "_.*\\.qs\\.tmp")
  cache_files <- c(
    list.files(cache_dir, pattern = qs_pattern,  full.names = TRUE),
    list.files(cache_dir, pattern = tmp_pattern, full.names = TRUE)
  )
  if (length(cache_files) > 0) {
    file.remove(cache_files)
    message("[cache.R] Cleared ", length(cache_files), " dept cache file(s)")
  } else {
    message("[cache.R] No dept cache files to clear")
  }
}

# ---- Pathways Population Benchmark Cache ------------------------------------
#
# College comparison benchmarks are intentionally stable within a configured
# CEDAR term. Programs/degrees may refresh daily, but these benchmarks should
# roll when cedar_current_term changes or when the manual version is bumped.

# 2: populations match program codes, never names, and follow confirmed
# program renames (program_code_history.csv) and leads_to, which the key now records.
cedar_population_benchmark_cache_version <- 2L

get_population_benchmark_cache_key <- function(college, opt = list()) {
  term_key <- if (exists("cedar_current_term", envir = .GlobalEnv)) {
    as.character(cedar_current_term)
  } else {
    "unknown-term"
  }
  key_obj <- list(
    version = cedar_population_benchmark_cache_version,
    term = term_key,
    college = college,
    campus = sort(opt$campus %||% character(0)),
    student_level = sort(opt$student_level %||% character(0)),
    outcomes = sort(opt$outcomes %||% character(0)),
    # The mapping decisions that choose a population's codes: a newly
    # confirmed rename or pre-major target is a miss, never a stale hit.
    program_successions = opt$program_successions %||% program_successions,
    premajor_leads_to = opt$premajor_leads_to %||% premajor_leads_to
  )
  paste0("pathways_pop_benchmark_", substr(digest::digest(key_obj), 1, 16))
}

save_population_benchmark_cache <- function(college, opt, benchmark) {
  tryCatch({
    cache_dir  <- get_cache_dir()
    cache_file <- file.path(cache_dir, paste0(get_population_benchmark_cache_key(college, opt), ".qs"))
    save_qs_cache_atomic(benchmark, cache_file)
    message("[cache.R] Saved pathways population benchmark cache for ", college,
            " (", basename(cache_file), ")")
    TRUE
  }, error = function(e) {
    message("[cache.R] Error saving pathways population benchmark cache: ", e$message)
    FALSE
  })
}

load_population_benchmark_cache <- function(college, opt) {
  tryCatch({
    cache_dir  <- get_cache_dir()
    cache_file <- file.path(cache_dir, paste0(get_population_benchmark_cache_key(college, opt), ".qs"))
    if (file.exists(cache_file)) {
      benchmark <- qs2::qs_read(cache_file)
      message("[cache.R] Loaded pathways population benchmark cache for ", college,
              " (", basename(cache_file), ")")
      return(benchmark)
    }
    message("[cache.R] No pathways population benchmark cache for ", college)
    NULL
  }, error = function(e) {
    message("[cache.R] Error loading pathways population benchmark cache: ", e$message)
    NULL
  })
}

clear_population_benchmark_cache <- function() {
  cache_dir <- get_cache_dir()
  cache_files <- c(
    list.files(cache_dir, pattern = "^pathways_pop_benchmark_.*\\.qs$", full.names = TRUE),
    list.files(cache_dir, pattern = "^pathways_pop_benchmark_.*\\.qs\\.tmp", full.names = TRUE)
  )
  if (length(cache_files) > 0) {
    file.remove(cache_files)
    message("[cache.R] Cleared ", length(cache_files), " pathways population benchmark cache file(s)")
  } else {
    message("[cache.R] No pathways population benchmark cache files to clear")
  }
  invisible(length(cache_files))
}

# ---- Seatfinder Cache --------------------------------------------------------
#
# Keyed by data hash + the user's filter inputs so identical queries hit the
# cache across sessions.  Invalidates automatically when cedar_sections changes
# (cedar_sections_hash changes at startup after a data update).

# v3 discards historical DFW rates computed before term-aware attempt deduplication.
# v4: the loaded tables are keyed on the course, so a renamed course's DFW
# history is one course's (ADR-001 step 4).
cedar_seatfinder_cache_version <- 4L

get_seatfinder_cache_key <- function(opt) {
  sections_hash <- if (exists("cedar_sections_hash", envir = .GlobalEnv)) {
    cedar_sections_hash
  } else {
    "nohash"
  }
  opt_key <- paste(
    paste0("v", cedar_seatfinder_cache_version),
    paste(sort(opt$course_campus  %||% ""), collapse = "-"),
    paste(sort(opt$course_college %||% ""), collapse = "-"),
    paste(sort(opt$dept_code      %||% ""), collapse = "-"),
    paste(sort(opt$term           %||% ""), collapse = "-"),
    paste(sort(opt$pt             %||% ""), collapse = "-"),
    paste(sort(opt$im             %||% ""), collapse = "-"),
    paste(sort(opt$level          %||% ""), collapse = "-"),
    sep = "_"
  )
  paste0("sf_", substr(digest::digest(opt_key), 1, 12), "_", sections_hash)
}

save_seatfinder_cache <- function(opt, data) {
  tryCatch({
    cache_dir  <- get_cache_dir()
    cache_file <- file.path(cache_dir, paste0(get_seatfinder_cache_key(opt), ".qs"))
    save_qs_cache_atomic(data, cache_file)
    size_mb <- round(file.size(cache_file) / 1024 / 1024, 1)
    message("[cache.R] Saved seatfinder cache (", basename(cache_file), ", ", size_mb, " MB)")
    TRUE
  }, error = function(e) {
    message("[cache.R] Error saving seatfinder cache: ", e$message)
    FALSE
  })
}

load_seatfinder_cache <- function(opt) {
  tryCatch({
    cache_dir  <- get_cache_dir()
    cache_file <- file.path(cache_dir, paste0(get_seatfinder_cache_key(opt), ".qs"))
    if (file.exists(cache_file)) {
      data <- qs2::qs_read(cache_file)
      message("[cache.R] Loaded seatfinder cache (", basename(cache_file), ")")
      return(data)
    }
    message("[cache.R] No seatfinder cache for this query")
    NULL
  }, error = function(e) {
    message("[cache.R] Error loading seatfinder cache: ", e$message)
    NULL
  })
}

# ---- Cache Statistics --------------------------------------------------------

# Get cache statistics
get_cache_stats <- function() {
  cache_dir <- get_cache_dir()
  cache_files <- list.files(cache_dir, pattern = "\\.qs$", full.names = TRUE)
  
  if (length(cache_files) == 0) {
    return(data.frame(
      message = "No cached data",
      stringsAsFactors = FALSE
    ))
  }
  
  stats <- data.frame(
    file = basename(cache_files),
    size_mb = file.size(cache_files) / 1024 / 1024,
    modified = file.mtime(cache_files),
    age_days = as.numeric(difftime(Sys.time(), file.mtime(cache_files), units = "days")),
    stringsAsFactors = FALSE
  )
  
  stats <- stats[order(stats$modified, decreasing = TRUE), ]
  rownames(stats) <- NULL
  
  return(stats)
}
