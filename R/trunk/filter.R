# this function inspects and parses a param to a vector (not list as it did originally)
# named vectors/lists should returned with their value
# commma separated strings should be converted to a list
# char vectors should be returned as is

# TODO: fix list vs vector throughout code
# TODO: handle a list/vector of named lists/vectors

convert_param_to_list <- function(param, split_on_comma = TRUE) {
  # Returns a vector (not list) suitable for use with %in% operator
  # split_on_comma: If FALSE, don't treat comma as a delimiter (for fields like instructor names)

  # Handle NULL or empty
  if (is.null(param) || length(param) == 0) {
    return(character(0))
  }

  # If already a vector with multiple elements, return as-is
  if (length(param) > 1) {
    return(param)
  }

  # If list type, unlist and return
  if (is.list(param)) {
    return(unlist(param))
  }

  # Check for comma-separated string (only if split_on_comma is TRUE)
  if (split_on_comma && is.character(param) && length(param) == 1 && grepl(",", param)) {
    # Remove spaces around commas and split
    param <- gsub("\\s*,\\s*", ",", param)
    return(strsplit(param, ",")[[1]])
  }

  # Single character/numeric value - return as vector
  if (is.character(param) || is.numeric(param)) {
    return(param)
  }

  # Unknown type - error with helpful message
  stop("[filter.R] convert_param_to_list: Unsupported param type: ", class(param))
}




#' Filter a data frame by a column and value(s)
#'
#' This function filters a data frame by a specified column and value(s). The column name is provided as a string,
#' and the value can be a vector, list, or comma-separated string. The function uses \code{convert_param_to_list}
#' to standardize the value input and then filters the data frame to rows where the column matches any of the values.
#'
#' @param data A data frame to filter.
#' @param col A string specifying the column name to filter by.
#' @param val The value(s) to filter for. Can be a vector, list, or comma-separated string.
#'
#' @return A filtered data frame containing only rows where \code{col} matches \code{val}.
#' @examples
#' filter_by_col(df, "Course Campus Code", "ABQ")
#' filter_by_col(df, "Course College Code", c("A", "B"))
#' filter_by_col(df, "SUBJ_CRSE", "MATH 1430,ENGL 1110")

filter_by_col <- function(data, col, val) {
  cedar_debug("[filter.R] Filtering by ",col, "=", val)

  # Validate that column exists in data
  if (!col %in% colnames(data)) {
    stop("[filter.R] ERROR: Column '", col, "' not found in data. ",
         "Available columns: ", paste(colnames(data), collapse = ", "))
  }

  # Don't split on comma for values that contain one: instructor names, and
  # classifications ("Sophomore, 2nd Yr"), which a split turned into two values
  # that match nothing (ISSUES.md I51).
  split_on_comma <- !(col %in% c("instructor_name", "student_classification"))
  filter_values <- convert_param_to_list(val, split_on_comma = split_on_comma)
  cedar_debug("[filter.R]   Filter values after convert: ", paste(filter_values, collapse=", "))

  debug_enabled <- exists("cedar_log_level", inherits = TRUE) &&
    identical(get("cedar_log_level", inherits = TRUE), "DEBUG")
  if (debug_enabled) {
    all_vals <- unique(data[[col]])
    all_vals <- all_vals[!is.na(all_vals)]
    cedar_debug("[filter.R]   Total unique values in column '", col, "': ", length(all_vals))
    cedar_debug("[filter.R]   Sample values (first 5): ",
                paste(head(all_vals, 5), collapse=" | "))
    matches <- filter_values %in% all_vals
    cedar_debug("[filter.R]   Does filter value exist in data? ",
                if(any(matches)) "YES" else "NO")
  }

  # Warn if column has all NA values
  if (all(is.na(data[[col]]))) {
    message("[filter.R]   WARNING: Column '", col, "' has all NA values!")
    message("[filter.R]   Cannot filter by this column - will return 0 rows")
    message("[filter.R]   Consider checking if data is loaded correctly or if transform script is working")
  }

  # Compute the match vector once; it is also used for optional diagnostics.
  match_vector <- data[[col]] %in% filter_values
  if (debug_enabled) {
    cedar_debug("[filter.R]   Direct match count (data[[col]] %in% filter_values): ",
                sum(match_vector, na.rm = TRUE))
  }

  # Use base R subsetting for portability (no rlang dependency)
  data <- data[match_vector, , drop = FALSE]

  return(data)
}


# The term types a term selection may name beside term codes, and the two
# digits a term code of each ends in (get_term_type() reads the same digits).
TERM_TYPE_CODE_ENDS <- c(fall = "80", spring = "10", summer = "60")

#' Filter a Data Frame by Term(s)
#'
#' Keeps the rows whose term a selection names. A selection is what a Terms
#' control returns (cedar_terms_input(), cedar_section_scope_inputs()): term
#' codes, term types (every term of the type), or both; or one range.
#'
#' @param data A data frame to filter.
#' @param term Term codes ("202510", c("202510", "202520")); term types
#'   ("fall", "spring", "summer"), alone, several, or beside term codes; or one
#'   range ("202280-202480", or "202280-" for that term on).
#' @param term_col_name The name of the column in `data` holding the term.
#'
#' @return The rows of `data` whose term is one of the codes named or of one
#'   of the types named.
#'
#' @examples
#' filter_by_term(df, "202510", "term")
#' filter_by_term(df, c("202510", "202520"), "term")
#' filter_by_term(df, c("fall", "202510"), "term")   # every Fall term, and Spring 2025
filter_by_term <- function(data, term, term_col_name) {
  cedar_debug("[filter.R] Welcome to filter_by_term!")

  # if term is not a list, convert to string
  if (!is.list(term)) {
    term <- as.character(term)
  }

  if (length(term) > 0 || !is.null(term)) {
    # check for single string and dash to indicate range
    if (length(term) == 1 && grepl("-",term)) {
      cedar_debug("[filter.R] Parsing term code range...")
      terms <- unlist(str_split(term,"-"))
      cedar_debug("[filter.R] terms: ",terms)

      # for terms like 202280-
      if (terms[2] == "") {
        term_str <- paste0("`",term_col_name,"` >= ",terms[1])
      }
      else {
        term_str <- paste0(term_col_name," >= ",terms[1], " & ", term_col_name , " <= ",terms[2])
      }

      cedar_debug("term_str: ",term_str)

      data <- data %>% filter (!!rlang::parse_expr(term_str))
    } # end if not list
    else if (any(unlist(term) %in% names(TERM_TYPE_CODE_ENDS))) {
      # Term types, alone or beside term codes: every term of a type named,
      # and each term named. Two types, or a type with a term, used to reach
      # the code match below, which read a type as no term at all (ISSUES I129).
      picked <- as.character(unlist(term))
      types <- intersect(picked, names(TERM_TYPE_CODE_ENDS))
      codes <- setdiff(picked, types)
      not_codes <- codes[!grepl("^[0-9]{6}$", codes)]
      if (length(not_codes) > 0) {
        stop("[filter.R] filter_by_term(): beside a term type, a term selection holds six-digit ",
             "term codes only; got ", paste(not_codes, collapse = ", "), ".")
      }
      values <- as.character(data[[term_col_name]])
      # Use base R subsetting for portability
      data <- data[substring(values, 5, 6) %in% TERM_TYPE_CODE_ENDS[types] | values %in% codes, , drop = FALSE]
    }
    else {  # convert param to list and filter
      term_list <- convert_param_to_list(term)
      # Coerce to match column type — JS always passes term as character but
      # cedar tables store it as integer, causing %in% to silently return FALSE.
      col_type <- class(data[[term_col_name]])
      cedar_debug("[filter.R] term_list type before coerce: ", class(term_list), " | col type: ", col_type)
      if (is.integer(data[[term_col_name]])) {
        term_list <- suppressWarnings(as.integer(term_list))
      } else if (is.numeric(data[[term_col_name]])) {
        term_list <- suppressWarnings(as.numeric(term_list))
      }
      cedar_debug("[filter.R] term_list type after coerce: ", class(term_list))
      if (exists("cedar_log_level", inherits = TRUE) &&
          identical(get("cedar_log_level", inherits = TRUE), "DEBUG")) {
        actual_terms <- sort(unique(data[[term_col_name]]))
        cedar_debug("[filter.R] Terms in data (", length(actual_terms), "): ",
                    paste(tail(actual_terms, 10), collapse = ", "))
      }
      cedar_debug("[filter.R] About to filter ", term_col_name, " by ", term_list)
      data <- data[data[[term_col_name]] %in% term_list, , drop = FALSE]
    }
  } # end if term is not null

  cedar_debug("[filter.R] Term filtering done! Returning ",nrow(data)," rows.")
  return (data)
}


#' The terms a term selection names
#'
#' For a page that reads a set of terms and offers them as filter_by_term()
#' reads them: each term type (every term of it) and each term.
#'
#' @param selection Term types and term codes, as a Terms control returns
#'   them (cedar_terms_input()).
#' @param terms The term codes on offer.
#' @return The codes among `terms` that the selection names, oldest first, as
#'   integers; none for an empty selection, which the caller gives its own
#'   meaning (a control left empty usually reads every term).
resolve_term_selection <- function(selection, terms) {
  terms <- sort(unique(as.integer(terms[!is.na(terms)])))
  if (length(selection) == 0L) return(integer(0))
  filter_by_term(data.frame(term = terms), selection, "term")$term
}


# filter out summer from DF
filter_out_summer <- function (data,term_col_name) {
  data <- data[substring(as.character(data[[term_col_name]]), 5, 6) != "60", , drop = FALSE]
  return(data)
}


#' Generic filter for a MyReports data frame.
#'
#' @param df The data frame to filter (DESRs or class list).
#' @param opt The options list.
#' @param opt_col_map Named list mapping opt param names to column names in df.
#' @param special_filters (Optional) Named list of functions for special-case filtering.
#' @return Filtered data frame.
filter_data <- function(df, opt, opt_col_map, special_filters = list()) {
  for (opt_name in names(opt_col_map)) {
    col_name <- opt_col_map[[opt_name]]
    if (!is.null(opt[[opt_name]])) {
      cedar_debug("[filter.R] Filtering by ", opt_name, " with value: ", opt[[opt_name]])
      cedar_debug("[filter.R]   Rows before filter: ", nrow(df))
      
      # Use special filter if defined, otherwise default to filter_by_col
      if (opt_name %in% names(special_filters)) {
        cedar_debug("[filter.R]   Using special filter for ", opt_name)
        if (!is.function(special_filters[[opt_name]])) {
          stop(paste0("[filter.R] ERROR: Special filter for ", opt_name, " is not a function."))
        }
        if (length(formals(special_filters[[opt_name]])) == 2) {
          df <- special_filters[[opt_name]](df, opt[[opt_name]])
        } else {
          stop(paste0("[filter.R] ERROR: Special filter for ", opt_name, " has an unexpected number of arguments."))
        }
      } else {
        # Default to filter_by_col
        df <- filter_by_col(df, col_name, opt[[opt_name]])
      }
      cedar_debug("[filter.R]   Rows after filter: ", nrow(df))
    }
  }
  # Display the number of rows after filtering
  cedar_debug("[filter.R] Returning filtered data with ", nrow(df), " rows.")

  return(df)
}

# CEDAR sections filter options map
# Maps user-facing filter option names to cedar_sections column names
opt_col_map_desr <- list(
  dept_code     = "department",
  subj          = "subject",
  crn           = "crn",
  course        = "subject_course",
  term          = "term",
  term_type     = "term_type",
  course_campus = "campus",
  course_college = "college",
  status         = "status",
  pt            = "part_term",
  inst          = "instructor_name",
  gen_ed        = "gen_ed_area",
  level         = "level",
  im            = "delivery_method",
  enrl_min      = "enrolled",
  enrl_max      = "enrolled",
  uel           = "",
  crosslist     = ""
)

# CEDAR students filter options map
# Maps user-facing filter option names to cedar_registrations column names.
# The loaded class list describes the registration, not the student
# (ADR-001 step 5): `classification` filters a column the caller attached from
# cedar_student_terms (attach_student_descriptions()), and stops loudly on
# rows without it. Major, home campus and student college have no key here;
# a reader filters the student-term table's columns.
opt_col_map_classlist <- list(
  crn               = "crn",
  course            = "subject_course",
  course_title      = "course_title",
  subj              = "subject_code",
  dept_code         = "department",
  term              = "term",
  inst              = "instructor_name",
  course_campus      = "campus",
  course_college     = "college",
  classification    = "student_classification",
  level             = "level",
  pt                = "part_term",
  # gen_ed          = "gen_ed_area",  # REMOVED: gen_ed_area doesn't exist in cedar_registrations (only in cedar_sections)
  reg_status_code   = "registration_status_code",
  im                = "delivery_method",
  uel               = ""
)


# The excluded-course list (`excluded_courses`, institution/<id>/excluded_courses.csv)
# names codes. A table read by code drops the rows whose code it names. A
# loaded table, keyed on the course (attach_course_ids(), R/branches/courses.R:
# `subject_course` is the course, `listed_code` the registrar's code) drops every row of a course
# the list names under any code it carries there, so the list's CCS 699 removes
# the CCST 699 rows that course is keyed on, and an aggregate counted by course
# can be filtered by the same ids. Read off the table given, so a keyed table
# drops at least every row the by-code rule would (ISSUES M39).
normalize_course_code <- function(x) stringr::str_squish(toupper(x))

# Which of `x` normalize into `codes`; normalizes each distinct value once.
course_code_in <- function(x, codes) {
  u <- unique(x)
  x %in% u[normalize_course_code(u) %in% codes]
}

#' The courses the excluded-course list removes from keyed tables
#'
#' @param ... Loaded tables, keyed on the course by attach_course_ids().
#' @param excl The excluded-course list; `excluded_courses` by default.
#' @return The listed codes and the course ids of every keyed row whose code is
#'   listed, normalized, sorted.
excluded_course_ids <- function(..., excl = excluded_courses) {
  excl <- normalize_course_code(excl)
  ids <- unlist(lapply(list(...), function(tbl) {
    if (!all(c("subject_course", "listed_code") %in% names(tbl))) {
      stop("[filter.R] excluded_course_ids() reads tables keyed on course_id; ",
           "every loader keys them with attach_course_ids() (R/branches/courses.R)")
    }
    hit <- course_code_in(tbl$listed_code, excl) | course_code_in(tbl$subject_course, excl)
    normalize_course_code(unique(tbl$subject_course[hit]))
  }))
  sort(unique(c(excl, ids)))
}

# Drop the excluded courses from one table: by course when it is keyed on
# course_id, by code when it is not.
drop_excluded_courses <- function(df, excl = excluded_courses) {
  drop <- if ("listed_code" %in% names(df)) {
    excluded_course_ids(df, excl = excl)
  } else {
    normalize_course_code(excl)
  }
  df %>%
    mutate(subject_course = normalize_course_code(subject_course)) %>%
    filter(!is.na(subject_course) & !(subject_course %in% drop))
}

# A picked course, by its current code or any former one, keeps the whole
# course: a loaded table is keyed on the course (`subject_course`, with the
# term's code in `listed_code`), so a picked former code (SOC 371, or CCS 1150
# where the course is CCST 1150) adds the course it is listed under. A table
# without listed_code is filtered by code.
.course_filter <- function(df, value) {
  picked <- convert_param_to_list(value)
  if ("listed_code" %in% names(df)) {
    picked <- union(picked, unique(df$subject_course[df$listed_code %in% picked]))
  }
  filter_by_col(df, "subject_course", picked)
}

special_filters_desr <- list(
  term = function(df, value) filter_by_term(df, value, "term"),
  course = function(df, value) .course_filter(df, value),
  crosslist = function(df, value) .xlist_filter(df, value),
  enrl_min = function(df, value) df %>% filter(enrolled >= as.integer(value)),
  enrl_max = function(df, value) df %>% filter(enrolled <= as.integer(value)),
  uel = function(df, value) {
    # Only apply exclude list filter if value is TRUE
    if (isTRUE(value) && exists("excluded_courses")) {
      drop_excluded_courses(df)
    } else {
      df
    }
  }
)

# Maps the filter options to cedar_attempts' columns (R/branches/attempts.R),
# the same option names a class-list reader takes, so a caller's `opt` scopes
# either table. The measure carries the class list's course, section and
# instructor keys and no description of the student.
opt_col_map_attempts <- list(
  crn               = "crn",
  course            = "subject_course",
  subj              = "subject_code",
  dept_code         = "department",
  term              = "term",
  inst              = "instructor_name",
  course_campus     = "campus",
  course_college    = "college",
  level             = "level",
  pt                = "part_term",
  reg_status_code   = "registration_status_code",
  uel               = ""
)

# Options the class list answers and cedar_attempts cannot. A classification
# or major is the student-term's (attach_student_descriptions()); a title or
# delivery method is the section's.
ATTEMPTS_UNSUPPORTED_OPTS <- c("course_title", "classification", "im")

#' Scope cedar_attempts by the standard filter options
#'
#' @param attempts The attempt measure table, or rows of it.
#' @param opt The options (`course`, `term`, `course_campus`, `inst`, ...).
#' @return The rows matching every option set; an option the measure cannot
#'   answer is an error, never ignored.
filter_attempts <- function(attempts, opt) {
  set <- Filter(function(name) !is.null(opt[[name]]), ATTEMPTS_UNSUPPORTED_OPTS)
  if (length(set)) {
    stop("[filter.R] filter_attempts(): opt$", paste(set, collapse = ", opt$"),
         " scopes a column cedar_attempts does not carry; attach a student description from ",
         "cedar_student_terms, or scope the sections, instead.")
  }
  filter_data(attempts, opt, opt_col_map_attempts, special_filters_classlist)
}

# Maps the filter options to cedar_course_terms' columns
# (R/branches/course-terms.R): the course, unit and part-of-term keys a
# class-list or schedule reader takes, so a caller's `opt` scopes the measure.
opt_col_map_course_terms <- list(
  course            = "subject_course",
  subj              = "subject_code",
  dept_code         = "department",
  term              = "term",
  term_type         = "term_type",
  course_campus     = "campus",
  course_college    = "college",
  level             = "level",
  pt                = "part_term",
  uel               = ""
)

# Options the class list or the schedule answers and cedar_course_terms
# cannot: anything about one section (its CRN, instructor, delivery method,
# title, crosslist role, size) or one student (classification, registration
# status). `status` is the one schedule option it does answer, by definition:
# its offerings are the active sections, so `status = "A"` is its own scope
# and any other status is an error.
COURSE_TERMS_UNSUPPORTED_OPTS <- c("crn", "inst", "im", "course_title", "gen_ed",
                                   "crosslist", "enrl_min", "enrl_max", "reg_status_code",
                                   "classification")

#' Scope cedar_course_terms by the standard filter options
#'
#' @param course_terms The course-term measure table, or rows of it.
#' @param opt The options (`course`, `term`, `course_campus`, `dept_code`, `pt`, ...).
#' @return The rows matching every option set; an option the measure cannot
#'   answer is an error, never ignored.
filter_course_terms <- function(course_terms, opt) {
  is_set <- function(name) !is.null(opt[[name]]) && !identical(opt[[name]], "")
  set <- Filter(is_set, COURSE_TERMS_UNSUPPORTED_OPTS)
  if (length(set)) {
    stop("[filter.R] filter_course_terms(): opt$", paste(set, collapse = ", opt$"),
         " scopes a column cedar_course_terms does not carry; it counts every section and ",
         "every student of a course-term. Scope the sections or the class list instead.")
  }
  if (is_set("status") && !all(opt[["status"]] == "A")) {
    stop("[filter.R] filter_course_terms(): opt$status = ", paste(opt[["status"]], collapse = ", "),
         "; cedar_course_terms counts the active sections (status A) and no other.")
  }
  filter_data(course_terms, opt, opt_col_map_course_terms, special_filters_classlist)
}

special_filters_classlist <- list(
  term = function(df, value) filter_by_term(df, value, "term"),
  course = function(df, value) .course_filter(df, value),
  uel = function(df, value) {
    # Only apply exclude list filter if value is TRUE
    if (isTRUE(value) && exists("excluded_courses")) {
      drop_excluded_courses(df)
    } else {
      df
    }
  }
)

# Filter DESRs based on provided options
filter_DESRs <- function(courses, opt) {
  cedar_debug("[filter.R] Filtering DESRs with supplied options...")
  cedar_debug("[filter.R] Starting with ", nrow(courses), " rows.")

  # Check for at least one filter option
  if (!length(opt)){
    print_help(opt_parser)
    stop("[filter.R] ERROR in filter_DESRs: Please supply at least one filter parameter", call.=FALSE)
  }
  
  # Use the generic filter_data function with the DESR mapping and special filters
  courses <- filter_data(courses, opt, opt_col_map_desr, special_filters_desr)
  
  # display available columns
  cedar_debug("[filter.R] Available columns: ", paste(colnames(courses), collapse = ", "))

  # Set default groupings for output (only use columns that exist)
  all_groups <- c("term", "subject_course", "course_title", "pt", "delivery_method", "level", "instructor_name")
  groups <- all_groups[all_groups %in% colnames(courses)]
  cedar_debug("[filter.R] Setting default groupings for output: ", paste(groups, collapse = ", "))
  courses <- courses %>% group_by(across(all_of(groups))) %>% arrange(term, subject_course)
  
  # many courses are listed multiple times because of crosslisting info;
  # there is a row for each XLed section.
  # could reduce rows here to keep just unique courses, 
  # but generic filtering should preserve xl info for xl filtering
  cedar_debug("[filter.R] Done filtering DESRs! Returning ", nrow(courses), " rows...")
  return(courses)
}



# Filter class lists based on provided options 
filter_class_list <- function(students, opt) {
  cedar_debug("[filter.R] Filtering class lists with supplied options...")
  cedar_debug("[filter.R] Starting with ", nrow(students), " rows.")

  # Check for at least one filter option
  if (!length(opt)){
    print_help(opt_parser)
    stop("[filter.R] Error in filter_class_list: Please supply at least one filter parameter", call.=FALSE)
  }
  
  # Use the generic filter_data function with the DESR mapping and special filters
  students <- filter_data(students, opt, opt_col_map_classlist, special_filters_classlist)

  cedar_debug("[filter.R] Done filtering class lists! Returning ", nrow(students), " students...")

  return(students)
}
  

#' Keep one row per crosslist group (the home section) plus all non-crosslisted rows
#'
#' Every section in a crosslist group carries the group's combined enrollment in
#' \code{total_enrl}, so summing across all of a group's rows multiply-counts the
#' course. This keeps each group's administrative home section (\code{crosslist_role}
#' "home", or "internal" for same-subject split-level groups where home/partner is
#' meaningless) plus every non-crosslisted section, so each course is represented
#' exactly once. This is the canonical crosslist de-dup predicate — call it instead
#' of re-writing \code{is.na(crosslist_group) | crosslist_role \%in\% ...} inline.
#'
#' @param sections Section rows; must include \code{crosslist_group} and
#'   \code{crosslist_role}.
#' @return \code{sections} with crosslist partner (non-home) rows removed.
#' Keep the sections that were offered
#'
#' An active section (status "A") with seats or students. A zero-seat,
#' zero-enrollment active section is a placeholder, not an offering; one whose
#' capacity is unknown still offers. The rule cedar_course_terms counts its
#' offerings and seats by (build_course_terms()).
#'
#' @param sections Section rows with `status`, `enrolled`, `available` and
#'   `total_enrl`.
#' @return The offered rows.
keep_offered_sections <- function(sections) {
  missing <- setdiff(c("status", "enrolled", "available", "total_enrl"), names(sections))
  if (length(missing) > 0) {
    stop("[filter.R] keep_offered_sections() requires column(s) ", paste(missing, collapse = ", "))
  }
  sections %>%
    filter(status == "A",
           !is.finite(enrolled + available) | enrolled + available > 0 | total_enrl > 0)
}

keep_home_sections <- function(sections) {
  if (!all(c("crosslist_group", "crosslist_role") %in% names(sections))) {
    stop("[filter.R] keep_home_sections() requires columns crosslist_group and crosslist_role")
  }
  sections %>%
    filter(.is_home_section(crosslist_group, crosslist_role))
}

#' Keep the partner listings of crosslisted classes
#'
#' The rows keep_home_sections() leaves out, and only those: every listing
#' but the home one of a crosslisted class whose listings span subjects. Most
#' are the class under another subject's code; some are a further section of
#' the home course in the same group. The class is one offering, counted
#' under its home listing; each partner listing has an enrollment limit and
#' students of its own, so its seats are its own and a class's seats are its
#' listings' added together (ISSUES I138).
#'
#' @param sections Section rows; must include \code{crosslist_group} and
#'   \code{crosslist_role}.
#' @return The partner rows.
keep_partner_sections <- function(sections) {
  if (!all(c("crosslist_group", "crosslist_role") %in% names(sections))) {
    stop("[filter.R] keep_partner_sections() requires columns crosslist_group and crosslist_role")
  }
  sections %>%
    filter(!.is_home_section(crosslist_group, crosslist_role))
}

# The one predicate both filters read, so every row is in exactly one of them.
.is_home_section <- function(crosslist_group, crosslist_role) {
  is.na(crosslist_group) | crosslist_role %in% c("home", "internal")
}

# CROSSLIST FILTER
.xlist_filter <- function(df,action) {
  cedar_debug("[filter.R] Welcome to xlist_filter.R!")

  # Studio testing
  #df <- courses
  #action <- "home"

  # home will filter out all xled rows of a course except the one that matches dept filtering.
  # "internal" crosslists (all sections same subject, e.g. STAT 427/527) keep all their
  # sections — home/partner is meaningless when both sides belong to the same dept.
  if (action == "home") {
    cedar_debug("[filter.R] Filtering cross-listed courses to keep only home dept entries...")

    if ("crosslist_group" %in% names(df) && "crosslist_role" %in% names(df)) {
      df <- keep_home_sections(df)
    } else if ("crosslist_group" %in% names(df)) {
      # fallback: crosslist_role not present, use crosslist_primary
      non_xl     <- df %>% filter(is.na(crosslist_group))
      xl_primary <- df %>% filter(!is.na(crosslist_group) & crosslist_primary == TRUE)
      df <- bind_rows(non_xl, xl_primary)
    } else {
      message("[filter.R] WARNING: crosslist_group column not found in data, skipping crosslist filter")
    }

    cedar_debug("[filter.R] Filtered to ", nrow(df), " courses (home dept entries only)")
    return(df)
  }


  # EXCLUDE ignores all crosslisted courses
  else if (action == "exclude") {
    cedar_debug("[filter.R] Excluding cross-listed courses...")

    if ("crosslist_group" %in% colnames(df)) {
      df <- df %>% filter(is.na(crosslist_group))
    } else {
      message("[filter.R] WARNING: crosslist fields not found in data model, skipping crosslist filter")
    }
    return(df)
  }

  # ALL returns every section without crosslist filtering
  else if (action == "all") {
    cedar_debug("[filter.R] Crosslist filter set to ALL: returning all sections unchanged.")
    return(df)
  }

  # EXTERNAL keeps only partner (non-home) crosslisted sections
  else if (action == "external") {
    cedar_debug("[filter.R] Filtering to show only external (partner) crosslisted sections...")

    if ("crosslist_group" %in% colnames(df)) {
      df <- df %>% filter(!is.na(crosslist_group) & crosslist_primary == FALSE)
    } else {
      message("[filter.R] WARNING: crosslist fields not found in data model, skipping crosslist filter")
    }
    cedar_debug("[filter.R] Filtered to ", nrow(df), " external crosslist partner sections.")
    return(df)
  }

  # Error out to make sure this gets noticed.
  else {
    stop("[filter.R] ERROR: unknown crosslist filter setting (action=", action, ")!")
  }
}
