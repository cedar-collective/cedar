#!/usr/bin/env Rscript

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(stringr)
  library(forcats)
  library(ggplot2)
  library(plotly)
  library(scales)
  library(qs2)
  library(digest)
  library(jsonlite)
})

message("[warm-dept-dashboard-cache] Starting Dept Dashboard cache warm")
Sys.setenv(shiny = "FALSE")

base_dir <- normalizePath(file.path(dirname(commandArgs(trailingOnly = FALSE)[1]), ".."),
                          mustWork = FALSE)
script_arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
if (length(script_arg) > 0) {
  base_dir <- normalizePath(file.path(dirname(sub("^--file=", "", script_arg[[1]])), ".."))
}
setwd(base_dir)

config_path <- if (file.exists("config/shiny_config.R")) {
  "config/shiny_config.R"
} else {
  "config/config.R"
}
if (!file.exists(config_path)) {
  stop("[warm-dept-dashboard-cache] No config file found at config/shiny_config.R or config/config.R")
}
source(config_path)

if (!exists("cedar_base_dir", inherits = TRUE) || is.null(cedar_base_dir)) {
  cedar_base_dir <- base_dir
}
cedar_base_dir <- normalizePath(cedar_base_dir)

if (!exists("cedar_data_dir", inherits = TRUE) || is.null(cedar_data_dir)) {
  cedar_data_dir <- file.path(cedar_base_dir, "data")
}
cedar_data_dir <- normalizePath(cedar_data_dir, mustWork = FALSE)

source(file.path(cedar_base_dir, "R", "trunk", "load-funcs.R"))
load_funcs(cedar_base_dir, modules = FALSE)

split_env <- function(name, default = character(0)) {
  val <- Sys.getenv(name, unset = "")
  if (!nzchar(val)) return(default)
  trimws(strsplit(val, ",", fixed = TRUE)[[1]])
}

dashboard_source_fingerprints <- list()
resolve_data_path <- function(name) {
  preferred <- file.path(cedar_data_dir, paste0(cedar_table_file(name), get_data_extension()))
  alternate <- if (grepl("\\.qs$", preferred, ignore.case = TRUE)) {
    sub("\\.qs$", ".Rds", preferred, ignore.case = TRUE)
  } else {
    sub("\\.Rds$", ".qs", preferred, ignore.case = TRUE)
  }
  existing <- c(preferred, alternate)[file.exists(c(preferred, alternate))]
  if (length(existing) == 0) preferred else existing[[1]]
}

load_table <- function(name) {
  path <- resolve_data_path(name)
  tbl <- load_cedar_data(path)
  if (is.null(tbl) || nrow(tbl) == 0) {
    stop("[warm-dept-dashboard-cache] Missing or empty table: ", name)
  }
  dashboard_source_fingerprints[[name]] <<- cedar_source_fingerprint(path)
  tbl
}

# Every table create_dept_dashboard_data() reads, loaded as global.R loads
# it. The measure tables come after the edges, through load_measure_tables(),
# as the app reads them (ISSUES I69: a script that loaded fewer tables than
# the dashboard reads failed every department nightly).
data_objects <- list(
  cedar_sections = load_table("cedar_sections"),
  cedar_registrations = load_table("cedar_registrations"),
  cedar_programs = load_table("cedar_programs"),
  cedar_degrees = load_table("cedar_degrees"),
  cedar_student_terms = load_table("cedar_student_terms")
)

# Trimmed to cedar_min_term as global.R trims: the measure tables are stamped
# with it, and load_measure_tables() refuses a table built over other terms.
for (key in names(data_objects)) {
  if ("term" %in% names(data_objects[[key]])) {
    data_objects[[key]] <- dplyr::filter(data_objects[[key]], term >= cedar_min_term)
  }
}

# The class list as global.R loads it: no student-description columns
# (thin_class_list(), ADR-001 step 5).
data_objects[["cedar_registrations"]] <- thin_class_list(data_objects[["cedar_registrations"]])

# The default unit columns, attached at load as global.R attaches them, so the
# cache the app reads was built on the same units (ADR-001 step 3).
cedar_dims <- build_cedar_dims()
data_objects <- attach_default_units(data_objects, cedar_dims)
data_objects[["cedar_dims"]] <- cedar_dims

# The course dimension (ADR-001 step 4): one course_id per code, following the
# confirmed successions in course_code_history.csv, attached to the sections and the
# class lists beside subject_course. Never saved: a confirmed row changes it at
# the next start, as a unit decision does.
cedar_courses <- build_cedar_courses(data_objects[["cedar_sections"]], data_objects[["cedar_registrations"]], cedar_dims)
data_objects <- attach_course_ids(data_objects, cedar_courses)
data_objects[["cedar_courses"]] <- cedar_courses$courses
data_objects[["cedar_course_codes"]] <- cedar_courses$codes

# The same edges global.R computes, so the cache keys match what the app asks for.
report_edges <- cedar_report_edges(data_objects[["cedar_registrations"]],
                                   degrees = data_objects[["cedar_degrees"]])
cedar_edges <- report_edges$edges
data_objects[["cedar_edges"]] <- cedar_edges
cedar_graded_through <- report_edges$graded_through
cedar_report_end_term <- report_edges$report_end_term
cedar_report_latest_term <- report_edges$report_latest_term

# The measure tables, checked against the class list as global.R checks them.
cedar_dims_hash <- cedar_dims_fingerprint(cedar_dims)
data_objects <- c(data_objects, load_measure_tables(data_objects[["cedar_registrations"]], cedar_data_dir,
                                                   cedar_edges, cedar_dims_hash, cedar_min_term))

# The source hashes global.R computes, by the same function, so each saved
# dashboard sits under the key the app asks for.
list2env(cedar_table_cache_hashes(data_objects, dashboard_source_fingerprints, cedar_dims_hash,
                                  unit_tables = names(CEDAR_ATTACHED_UNIT_COLUMNS)),
         envir = globalenv())
cedar_dept_source_hashes <- hash_dept_cache_sources(data_objects)

warm_campuses <- split_env("CEDAR_DASHBOARD_WARM_CAMPUSES", c("ABQ", "EA"))
warm_colleges <- split_env("CEDAR_DASHBOARD_WARM_COLLEGES", c("AS", "ARTS"))
warm_depts <- split_env("CEDAR_DASHBOARD_WARM_DEPTS")
warm_term <- Sys.getenv("CEDAR_DASHBOARD_WARM_TERM", unset = "")
warm_term <- if (nzchar(warm_term)) {
  as.integer(warm_term)
} else if (exists("cedar_default_term", inherits = TRUE)) {
  as.integer(cedar_default_term)
} else {
  as.integer(cedar_current_term)
}

sections_for_scope <- data_objects[["cedar_sections"]] %>%
  dplyr::filter(
    term == warm_term,
    status == "A",
    campus %in% warm_campuses,
    !is.na(department),
    nzchar(department)
  )

if (length(warm_depts) == 0) {
  if ("college" %in% names(sections_for_scope)) {
    sections_for_scope <- sections_for_scope %>%
      dplyr::filter(college %in% warm_colleges)
  }
  warm_depts <- sort(unique(sections_for_scope$department))
}

if (length(warm_depts) == 0) {
  stop("[warm-dept-dashboard-cache] No departments resolved for cache warming")
}

message("[warm-dept-dashboard-cache] Term: ", warm_term)
message("[warm-dept-dashboard-cache] Campuses: ", paste(warm_campuses, collapse = ", "))
message("[warm-dept-dashboard-cache] Departments: ", paste(warm_depts, collapse = ", "))

failures <- character(0)
for (dept in warm_depts) {
  message("[warm-dept-dashboard-cache] Warming ", dept, "...")
  # MUST be dept_code, not dept: both create_dept_dashboard_data() and
  # get_dept_dashboard_cache_key() read opt[["dept_code"]]. With `dept`,
  # every department built a NULL-dept
  # dashboard and saved it under the same "dashboard_dept_unknown_..." key,
  # so the morning warm produced nothing the app could ever hit.
  opt <- list(
    dept_code = dept,
    campus = warm_campuses,
    term = warm_term,
    shiny = FALSE
  )
  ok <- tryCatch({
    dashboard <- create_dept_dashboard_data(data_objects, opt)
    save_dept_dashboard_cache(opt, dashboard, data_objects)
  }, error = function(e) {
    message("[warm-dept-dashboard-cache] Failed ", dept, ": ", conditionMessage(e))
    FALSE
  })
  if (!isTRUE(ok)) failures <- c(failures, dept)
}

if (length(failures) > 0) {
  stop("[warm-dept-dashboard-cache] Failed departments: ", paste(failures, collapse = ", "))
}

message("[warm-dept-dashboard-cache] Complete: warmed ", length(warm_depts), " department dashboard cache(s)")
