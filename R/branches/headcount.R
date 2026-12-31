#' Headcount: Student Program Enrollment Analysis
#'
#' Functions for analyzing student enrollment by academic program
#' (majors, minors, concentrations) over time.
#'
#' @section Data Requirements:
#' Requires cedar_programs table with CEDAR column names (lowercase with underscores):
#' - student_id (hashed student identifier)
#' - term (integer term code, e.g., 202580)
#' - student_campus (student-campus value, consistent across program rows per student-term)
#' - student_college (student's primary college)
#' - student_level ("Undergraduate", "Graduate/GASM")
#' - degree (degree type)
#' - dept_code (department code derived from the program's major code)
#' - program_type ("Major", "Second Major", "First Minor", "Second Minor",
#'                 "First Concentration", "Second Concentration", "Third Concentration")
#' - program_name (program name)
#'
#' @section Main Functions:
#' - get_headcount(): Main orchestrating function for flexible headcount analysis
#' - get_headcount_data_for_dept_report(): Generate complete dept report data/plots
#' - make_headcount_plots_by_level(): Create separate UG/Grad plots
#' - make_headcount_plot(): Create single combined plot
#'
#' @section Helper Functions:
#' - filter_programs_by_opt(): Apply institutional and program filters
#' - summarize_headcount(): Group and count students
#' - format_headcount_result(): Package data with metadata
#'
#' @examples
#' \dontrun{
#' # Headcount for a department
#' result <- get_headcount(cedar_programs, list(dept_code = "MATH"))
#'
#' # Students with both a History major and an Anthropology minor (program
#' # codes; a renamed program's other codes follow)
#' result <- get_headcount(cedar_programs, list(major_codes = "HIST", minor_codes = "ANTH"),
#'                         dims = cedar_dims)
#'
#' # Custom grouping by department and level
#' result <- get_headcount(
#'   cedar_programs,
#'   opt      = list(),
#'   group_by = c("term", "dept_code", "student_level")
#' )
#'
#' plots <- make_headcount_plots_by_level(result)
#' }
#'
#' @name headcount



#' Normalize Headcount Filter Options
#'
#' @param programs CEDAR program records used to validate college values.
#' @param opt Filter options; empty selections become NULL.
#' @param lookups Optional college-code-to-name lookup.
#' @return Normalized filter options.
#' @keywords internal
normalize_headcount_opt <- function(programs, opt = list(), dims = NULL) {
  opt <- opt %||% list()

  normalize_empty <- function(x) {
    if (is.null(x)) return(NULL)
    x <- as.character(x)
    x <- x[!is.na(x) & nzchar(x)]
    if (length(x) == 0) NULL else x
  }

  opt$campus        <- normalize_empty(opt$campus)
  opt$college       <- normalize_empty(opt$college)
  opt$dept_code     <- toupper(normalize_empty(opt$dept_code))
  # Majors and minors are picked by program code, never by name: one Banner
  # name covers several programs (ISSUES I62, M55). Concentrations carry no
  # code, so they are the one program picked by name.
  # [[ ]], not $: opt$major would partial-match major_codes.
  if (length(opt[["major"]]) || length(opt[["minor"]])) {
    stop("[headcount.R] Headcount selects majors and minors by major code: pass ",
         "opt$major_codes / opt$minor_codes, not major / minor (one name covers ",
         "several programs).", call. = FALSE)
  }
  opt$major_codes   <- normalize_empty(opt$major_codes)
  opt$minor_codes   <- normalize_empty(opt$minor_codes)
  opt$concentration <- normalize_empty(opt$concentration)

  if (!is.null(opt$college) && "student_college" %in% names(programs)) {
    valid_colleges <- sort(unique(programs$student_college[
      !is.na(programs$student_college) & nzchar(programs$student_college)
    ]))

    college_map <- stats::setNames(valid_colleges, valid_colleges)
    if (!is.null(dims)) {
      # A college code (the URL's "AS") names the college colleges.csv gives it.
      code_map <- college_code_names(dims)
      code_map <- code_map[!is.na(code_map) & nzchar(code_map)]
      college_map <- c(college_map, code_map)
    }

    lower_map <- stats::setNames(unname(college_map), tolower(names(college_map)))
    opt$college <- vapply(opt$college, function(x) {
      lower_map[[tolower(x)]] %||% x
    }, character(1), USE.NAMES = FALSE)
    opt$college <- unique(opt$college)

    unknown_colleges <- setdiff(opt$college, valid_colleges)
    if (length(unknown_colleges) > 0) {
      stop("[headcount.R] Unknown college filter value(s): ",
           paste(unknown_colleges, collapse = ", "),
           ". Values must match cedar_programs$student_college or ",
           "a college code in colleges.csv.", call. = FALSE)
    }
  }

  opt
}


headcount_has_program_filter <- function(opt) {
  any(vapply(c("major_codes", "minor_codes", "concentration"), function(key) {
    !is.null(opt[[key]]) && length(opt[[key]]) > 0
  }, logical(1)))
}


headcount_default_scope <- function(opt, has_program_filter) {
  if (has_program_filter) return("program")
  if (!is.null(opt$dept_code) && length(opt$dept_code) > 0) return("program")
  if (!is.null(opt$college) && length(opt$college) > 0) return("department")
  "program_type"
}


headcount_should_plot_aggregate <- function(opt) {
  (is.null(opt$dept_code) || length(opt$dept_code) == 0) && !headcount_has_program_filter(opt)
}


HEADCOUNT_MAJOR_TYPES <- c("Major", "Second Major")
HEADCOUNT_MINOR_TYPES <- c("First Minor", "Second Minor")
HEADCOUNT_CONCENTRATION_TYPES <- c("First Concentration", "Second Concentration",
                                   "Third Concentration")


#' The Headcount tab's Major, Minor and Concentration choices for a scope
#'
#' The picker cascade in one place: a college or department narrows the
#' majors, a picked major narrows the minors to those its students hold, a
#' picked minor narrows the concentrations. A department's rows are those whose
#' own `dept_code` it is (filter_programs_to_dept()), never rows sharing a name
#' with one of its programs (ISSUES I15, M55). Majors and minors are offered by
#' program code through program_choices() (a renamed program is one choice;
#' two sharing a name are two); a concentration has no code and is offered by
#' name.
#'
#' @param programs cedar_programs.
#' @param dims The dimension tables (build_cedar_dims()).
#' @param opt college, dept_code, major_codes, minor_codes: the scope so far;
#'   program_successions overrides the renames.
#' @return list(major, minor, concentration): major and minor are named
#'   character vectors (label to program id), concentration a character vector
#'   of names.
headcount_filter_choices <- function(programs, dims, opt = list()) {
  needed <- c("student_id", "program_type", "program_name", "major_code",
              "dept_code", "student_college")
  missing <- setdiff(needed, names(programs))
  if (length(missing) > 0) {
    stop("[headcount.R] headcount_filter_choices: programs lack ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  successions <- opt$program_successions %||% program_successions
  scope <- programs
  if (length(opt$college)) scope <- filter(scope, student_college %in% opt$college)
  dept <- opt$dept_code
  in_dept <- function(rows) if (length(dept)) filter_programs_to_dept(rows, dept) else rows
  # The students among ids holding one of codes (a rename followed) as types.
  holders <- function(ids, types, codes) {
    if (!length(codes)) return(ids)
    family <- program_succession_family(codes, successions)
    unique(programs$student_id[programs$student_id %in% ids &
                                 programs$program_type %in% types &
                                 programs$major_code %in% family])
  }

  majors <- in_dept(filter(scope, program_type %in% HEADCOUNT_MAJOR_TYPES))
  ids <- unique(stats::na.omit(in_dept(scope)$student_id))
  ids <- holders(ids, HEADCOUNT_MAJOR_TYPES, opt$major_codes)
  minors <- in_dept(filter(programs, student_id %in% ids,
                           program_type %in% HEADCOUNT_MINOR_TYPES))
  conc_ids <- holders(ids, HEADCOUNT_MINOR_TYPES, opt$minor_codes)
  concentrations <- in_dept(filter(programs, student_id %in% conc_ids,
                                   program_type %in% HEADCOUNT_CONCENTRATION_TYPES,
                                   !is.na(program_name), nzchar(program_name)))

  list(
    # A major's label says its degrees, campuses and years, read from first
    # majors (a second major's or a minor's row carries the student's primary
    # program's degree, so minors are labelled by name and codes alone).
    major = program_choices(majors$major_code, dims, successions,
                            profile = majors[majors$program_type == "Major", , drop = FALSE]),
    minor = program_choices(minors$major_code, dims, successions),
    concentration = sort(unique(concentrations$program_name))
  )
}


#' Program rows that belong to a department
#'
#' A row belongs to the department its own `dept_code` names -- nothing else.
#' Since ADR-002 Stage 3 that is the unit the mapping files give the program
#' (a concentration takes its primary major's). Matching by program name as
#' well credited a department with every program sharing a name with one of
#' its own: ASPE's "Engineering" pulled in 231-246 ENG graduate students a
#' term (ISSUES.md I15). The Headcount tab, Dept Trends and the Dept Dashboard
#' all scope through here, so they cannot disagree about which rows count.
#'
#' @param programs cedar_programs rows.
#' @param dept_code One or more department (unit) codes.
#' @return The rows whose dept_code is one of them.
filter_programs_to_dept <- function(programs, dept_code) {
  if (!"dept_code" %in% names(programs)) {
    stop("[headcount.R] filter_programs_to_dept: programs lacks dept_code", call. = FALSE)
  }
  programs %>% dplyr::filter(.data$dept_code %in% .env$dept_code)
}


# Department code and name for a rollup to department totals: the row's own
# unit, named through units.csv (unit_names(dims)). A program with no unit
# (awaiting a mapping decision) is labelled as such rather than guessed from
# its name.
add_headcount_dept_fields <- function(df, dims = NULL) {
  if (!"dept_code" %in% names(df)) {
    stop("[headcount.R] add_headcount_dept_fields: rows lack dept_code", call. = FALSE)
  }
  if (is.null(dims)) {
    stop("[headcount.R] add_headcount_dept_fields: a department rollup names its ",
         "departments through dims (units.csv); pass the loaded cedar_dims",
         call. = FALSE)
  }
  dept_names <- unit_names(dims)
  df %>%
    left_join(dept_names %>% select(dept_code, lookup_dept_name = dept_name), by = "dept_code") %>%
    mutate(dept_name = dplyr::case_when(
      is.na(dept_code) ~ "No department (awaiting a mapping decision)",
      TRUE             ~ coalesce(lookup_dept_name, dept_code))) %>%
    select(-lookup_dept_name)
}


#' Filter Programs Data by Options
#'
#' Helper function that applies institutional and program filters to CEDAR programs data.
#'
#' @param programs Data frame of student program enrollment data (CEDAR format)
#' @param opt Options list with possible filters:
#'   \itemize{
#'     \item campus - Values from student_campus to include
#'     \item college - Values from student_college, or codes resolved through lookups
#'     \item dept_code - Vector of department codes to include
#'     \item major - Vector of major program names to include
#'     \item minor - Vector of minor program names to include
#'     \item concentration - Vector of concentration names to include
#'   }
#' @param lookups Optional college-code and program-to-department lookups.
#'
#' @return List with:
#'   \describe{
#'     \item{data}{Filtered data frame}
#'     \item{has_program_filter}{Boolean indicating if program-specific filters were applied}
#'   }
#'
#' @details
#' **Filtering strategy**
#'
#' Campus and college are row-level filters. Because these attributes are the same
#' across all program rows for a student in a given term, row-level filtering is
#' equivalent to student-level filtering and safe to apply directly.
#'
#' Dept is a row-level filter on each row's own dept_code
#' (\code{\link{filter_programs_to_dept}}), never on program name (ISSUES I15).
#' Cross-dept combinations (e.g. History major + Anthropology minor) are handled by
#' using the major/minor/concentration filters directly instead of the dept filter.
#'
#' Major, minor, and concentration each independently find matching student-term
#' pairs, then intersect them. A student must satisfy every active program filter
#' in the same term (AND across filters; OR among selections within one filter).
#' Records with a missing student ID or term cannot establish membership and are
#' excluded when a program filter is active. Only rows for the primary filter are
#' returned (major > minor > concentration), so the plot does not add secondary
#' program types as separate series.
#'
#' @keywords internal
filter_programs_by_opt <- function(programs, opt = list(), dims = NULL) {
  opt <- normalize_headcount_opt(programs, opt, dims)

  # Select important columns (CEDAR naming)
  important_cols <- c("student_id", "term", "student_college", "student_campus",
                      "student_level", "degree", "dept_code",
                      "program_type", "program_name", "major_code",
                      # Carried for the scope description (pre-majors counted).
                      "is_pre_major")

  message("[headcount.R] Selecting CEDAR columns...")
  available_cols <- important_cols[important_cols %in% colnames(programs)]
  df <- programs %>% select(all_of(available_cols)) %>% distinct()
  message("[headcount.R] Data shape: ", nrow(df), " rows, ", ncol(df), " cols")

  # Campus/college: row-level filters (consistent within each student's term).
  if (!is.null(opt$campus) && length(opt$campus) > 0) {
    message("[headcount.R] Filtering by campus: ", paste(opt$campus, collapse = ", "))
    df <- df %>% filter(student_campus %in% opt$campus)
  }

  if (!is.null(opt$college) && length(opt$college) > 0) {
    message("[headcount.R] Filtering by college: ", paste(opt$college, collapse = ", "))
    df <- df %>% filter(student_college %in% opt$college)
  }

  if (!is.null(opt$dept_code) && length(opt$dept_code) > 0) {
    message("[headcount.R] Filtering by department code: ", paste(opt$dept_code, collapse = ", "))
    df <- filter_programs_to_dept(df, opt$dept_code)
  }

  has_program_filter <- headcount_has_program_filter(opt)

  # Match each criterion against the full institutional scope before narrowing
  # it: filtering to major rows first would erase the minor/concentration evidence.
  # Carry term through every intersection so earlier/later declarations cannot
  # qualify a student in a term when they did not hold the selected combination.
  scoped_terms <- df %>%
    filter(!is.na(student_id), !is.na(term)) %>%
    distinct(student_id, term)

  # A picked major or minor is a program code; a renamed program's other codes
  # count with it (program_code_history.csv, program_successions).
  successions <- opt$program_successions %||% program_successions
  major_family <- if (length(opt$major_codes)) program_succession_family(opt$major_codes, successions)
  minor_family <- if (length(opt$minor_codes)) program_succession_family(opt$minor_codes, successions)
  if ((length(major_family) || length(minor_family)) && !"major_code" %in% names(df)) {
    stop("[headcount.R] filter_programs_by_opt: programs lack major_code, which a ",
         "major or minor filter matches", call. = FALSE)
  }
  is_major <- function(d) d$program_type %in% HEADCOUNT_MAJOR_TYPES & d$major_code %in% major_family
  is_minor <- function(d) d$program_type %in% HEADCOUNT_MINOR_TYPES & d$major_code %in% minor_family
  is_conc <- function(d) d$program_type %in% HEADCOUNT_CONCENTRATION_TYPES &
    d$program_name %in% opt$concentration

  keep_terms <- function(scoped_terms, rows, what, values) {
    message("[headcount.R] Filtering by ", what, ": ", paste(values, collapse = ", "))
    held <- rows %>% filter(!is.na(student_id)) %>% distinct(student_id, term)
    semi_join(scoped_terms, held, by = c("student_id", "term"), na_matches = "never")
  }
  if (length(major_family)) scoped_terms <- keep_terms(scoped_terms, df[is_major(df), ], "major", major_family)
  if (length(minor_family)) scoped_terms <- keep_terms(scoped_terms, df[is_minor(df), ], "minor", minor_family)
  if (length(opt$concentration)) {
    scoped_terms <- keep_terms(scoped_terms, df[is_conc(df), ], "concentration", opt$concentration)
  }

  if (has_program_filter) {
    df <- semi_join(df, scoped_terms, by = c("student_id", "term"), na_matches = "never")

    # When multiple program filters are combined (e.g. major + minor), secondary filters
    # already narrowed scoped_terms above. Now keep only the rows for the PRIMARY filter
    # so the plot shows a single series rather than one facet per program type.
    # Priority: major > minor > concentration.
    df <- if (length(major_family)) df[is_major(df), ] else
      if (length(minor_family)) df[is_minor(df), ] else df[is_conc(df), ]

    # A picked program's series is named as the picker names it: one per
    # program, renames joined, two programs sharing a Banner name apart.
    if (length(major_family) || length(minor_family)) {
      if (is.null(dims)) {
        stop("[headcount.R] filter_programs_by_opt: a major or minor filter needs dims ",
             "to name its programs", call. = FALSE)
      }
      labels <- program_choices(df$major_code, dims, successions)
      df$program_name <- names(labels)[match(program_id_of(df$major_code, successions), labels)]
    }
  }

  message("[headcount.R] Data shape after filters: ", nrow(df), " rows")

  return(list(data = df, has_program_filter = has_program_filter))
}


#' Summarize Headcount Data
#'
#' Helper function that groups and counts students from filtered programs data.
#'
#' @param df Filtered programs data frame (from filter_programs_by_opt)
#' @param has_program_filter Boolean indicating if program filters were applied
#' @param group_by Character vector of column names to group by. When NULL:
#'   - No program filter: groups by c("term", "student_level", "program_type")
#'   - Program filter active: groups by c("term", "student_level", "program_type", "program_name")
#'   Pass explicitly for custom aggregations (e.g. by department and level: c("term", "dept_code", "student_level")).
#'
#' @param dims The dimension tables (\code{build_cedar_dims()}), used only to
#'   name departments through units.csv when a broad program selection is
#'   rolled up to department totals (see Details).
#'
#' @return Data frame with columns from group_by plus student_count (distinct student IDs)
#'
#' @details
#' **Department/unit rollup**
#'
#' When no explicit \code{group_by} is given and a program filter selects more than
#' \code{UNIT_ROLLUP_THRESHOLD} distinct programs (e.g. every major in a college),
#' faceting one panel per program doesn't scale. In that case the data is regrouped
#' by each row's own department (\code{dept_code}) instead of by
#' individual program, and \code{attr(result, "rolled_up_by_dept")} is set to TRUE so
#' \code{\link{make_headcount_plots_by_level}} can facet/label by department.
#'
#' @keywords internal
summarize_headcount <- function(df, has_program_filter, group_by = NULL,
                                dims = NULL, opt = list()) {

  UNIT_ROLLUP_THRESHOLD <- 12
  rolled_up_by_dept <- FALSE

  # Determine grouping columns
  if (is.null(group_by)) {
    scope <- headcount_default_scope(opt, has_program_filter)
    if (identical(scope, "program_type")) {
      message("[headcount.R] No program filters - summarizing by program type only")
      group_by <- c("term", "student_level", "program_type")
    } else if (identical(scope, "department")) {
      message("[headcount.R] College-level scope - summarizing by department/unit")
      df <- add_headcount_dept_fields(df, dims)
      rolled_up_by_dept <- TRUE
      group_by <- c("term", "student_level", "program_type", "dept_code", "dept_name")
    } else {
      n_programs <- n_distinct(df$program_name[!is.na(df$program_name) & df$program_name != ""])

      if (n_programs > UNIT_ROLLUP_THRESHOLD) {
        message("[headcount.R] ", n_programs, " distinct programs selected (> ",
                UNIT_ROLLUP_THRESHOLD, ") - rolling up to department/unit totals")

        df <- add_headcount_dept_fields(df, dims)
        rolled_up_by_dept <- TRUE
        group_by <- c("term", "student_level", "program_type", "dept_code", "dept_name")
      } else {
        message("[headcount.R] Summarizing by specific programs")
        group_by <- c("term", "student_level", "program_type", "program_name")
      }
    }
  } else {
    message("[headcount.R] Using custom grouping: ", paste(group_by, collapse = ", "))
  }

  # Include degree in grouping when available — enables degree-type breakdown in the grad plot
  if ("degree" %in% names(df) && !"degree" %in% group_by) {
    group_by <- c(group_by, "degree")
  }

  # Filter out empty program names and summarize
  summarized <- df %>%
    filter(!is.na(program_name) & program_name != "") %>%
    group_by(across(all_of(group_by))) %>%
    summarize(student_count = n_distinct(student_id), .groups = "drop") %>%
    arrange(across(all_of(group_by)))

  message("[headcount.R] Summary data shape: ", nrow(summarized), " rows")

  attr(summarized, "rolled_up_by_dept") <- rolled_up_by_dept
  return(summarized)
}


summarize_headcount_plot_data <- function(df, opt = list()) {
  if (!headcount_should_plot_aggregate(opt)) {
    return(NULL)
  }

  group_by <- c("term", "student_level", "program_type")
  if ("degree" %in% names(df)) {
    group_by <- c(group_by, "degree")
  }

  df %>%
    filter(!is.na(program_name) & program_name != "") %>%
    group_by(across(all_of(group_by))) %>%
    summarize(student_count = n_distinct(student_id), .groups = "drop") %>%
    arrange(across(all_of(group_by)))
}


#' Format Headcount Result with Metadata
#'
#' Helper function that packages headcount data with metadata.
#'
#' @param summarized Summarized headcount data frame
#' @param df Original filtered data (for metadata calculation)
#' @param has_program_filter Boolean indicating if program filters were applied
#' @param opt Options list used for filtering
#'
#' @return List with data and metadata:
#'   \describe{
#'     \item{data}{Summarized headcount data frame}
#'     \item{no_program_filter}{Boolean - TRUE if no program filters applied}
#'     \item{metadata}{List with total_students, programs_included, filters_applied}
#'   }
#'
#' @keywords internal
format_headcount_result <- function(summarized, df, has_program_filter, opt,
                                    rolled_up_by_dept = FALSE, plot_data = NULL) {
  has_display_unit <- any(c("program_name", "dept_name") %in% names(summarized))

  result <- list(
    data = summarized,
    plot_data = plot_data,
    plot_as_aggregate = !is.null(plot_data),
    no_program_filter = !has_display_unit,
    rolled_up_by_dept = rolled_up_by_dept,
    metadata = list(
      total_students = n_distinct(df$student_id),
      programs_included = if (!has_program_filter) "all" else c(opt$major, opt$minor, opt$concentration),
      filters_applied = names(opt)[!sapply(opt, is.null)]
    )
  )

  return(result)
}


#' Format Headcount Results for CSV Export
#'
#' @param result Result list returned by \code{get_headcount()}.
#' @return Data frame suitable for a user-facing CSV download.
#' @export
format_headcount_export <- function(result) {
  if (is.null(result) || is.null(result$data) || !is.data.frame(result$data) ||
      nrow(result$data) == 0) {
    return(data.frame(message = "No headcount data available"))
  }

  export <- result$data %>%
    ungroup()

  if ("term" %in% names(export)) {
    export <- export %>%
      mutate(term_label = vapply(term, fmt_term, character(1))) %>%
      relocate(term_label, .after = term)
  }

  preferred_cols <- c(
    "term", "term_label", "student_level", "program_type", "program_name",
    "dept_code", "dept_name", "degree", "student_count"
  )
  present_preferred <- intersect(preferred_cols, names(export))
  other_cols <- setdiff(names(export), present_preferred)

  export %>%
    select(all_of(c(present_preferred, other_cols))) %>%
    arrange(across(any_of(c("term", "student_level", "program_type",
                           "program_name", "dept_code", "degree"))))
}


#' Get Student Headcount
#'
#' Main orchestrating function for calculating student headcount from CEDAR programs data.
#'
#' @param programs Student program enrollment data in CEDAR format.
#'   Required columns: student_id, term, student_level, program_type, program_name, dept_code.
#'   Optional columns: student_college, student_campus, degree.
#' @param opt Options list for filtering:
#'   \itemize{
#'     \item campus - Filter by values from student_campus
#'     \item college - Filter by student_college values or mapped college codes
#'     \item dept_code - Filter program rows by department code(s) or the
#'           program-to-department lookup; omit for cross-department combinations
#'     \item major - Filter by major program name(s)
#'     \item minor - Filter by minor program name(s)
#'     \item concentration - Filter by concentration name(s)
#'   }
#'   Multiple program filters (major + minor, etc.) are combined with AND logic:
#'   only students satisfying all specified filters in the same term are counted.
#'   Multiple choices within one filter use OR. The plot reflects the primary
#'   filter (major > minor > concentration).
#' @param group_by Optional character vector of columns to group by.
#'   Defaults to c("term", "student_level", "program_type", "program_name") when a
#'   program filter is active, or c("term", "student_level", "program_type") otherwise.
#'   Pass explicitly for custom aggregations (e.g. by department and level: c("term", "dept_code", "student_level")).
#'
#' @return List with:
#'   \describe{
#'     \item{data}{Data frame with student_count and grouping columns}
#'     \item{no_program_filter}{TRUE when no major/minor/concentration filter was applied}
#'     \item{metadata}{List with total_students, programs_included, filters_applied}
#'   }
#'
#' @details
#' Delegates to \code{\link{filter_programs_by_opt}}, \code{\link{summarize_headcount}},
#' and \code{\link{format_headcount_result}}. See \code{\link{filter_programs_by_opt}}
#' for details on the student-term filtering strategy.
#'
#' @examples
#' \dontrun{
#' # All programs in a department
#' result <- get_headcount(cedar_programs, list(dept_code = "HIST"))
#'
#' # History majors who also have an Anthropology minor
#' result <- get_headcount(cedar_programs, list(major_codes = "HIST", minor_codes = "ANTH"),
#'                         dims = cedar_dims)
#'
#' # By department and level
#' result <- get_headcount(
#'   cedar_programs,
#'   opt      = list(),
#'   group_by = c("term", "dept_code", "student_level")
#' )
#' }
#'
#' @seealso \code{\link{filter_programs_by_opt}}, \code{\link{make_headcount_plots_by_level}}
#'
#' Related functions:
#' \code{\link{get_headcount_data_for_dept_report}},
#' \code{\link{make_headcount_plots_by_level}},
#' \code{\link{make_headcount_plot}}
#'
#' @export
get_headcount <- function(programs, opt = list(), group_by = NULL, dims = NULL) {

  message("[headcount.R] Welcome to get_headcount!")
  message("[headcount.R] opt contents: ", paste(names(opt), collapse = ", "))

  # Step 1: Filter programs data
  filtered <- filter_programs_by_opt(programs, opt, dims = dims)
  opt <- normalize_headcount_opt(programs, opt, dims)

  # Step 2: Summarize headcount by specified groups
  summarized <- summarize_headcount(
    df = filtered$data,
    has_program_filter = filtered$has_program_filter,
    group_by = group_by,
    dims = dims,
    opt = opt
  )
  rolled_up_by_dept <- isTRUE(attr(summarized, "rolled_up_by_dept"))
  plot_data <- if (is.null(group_by)) summarize_headcount_plot_data(filtered$data, opt) else NULL

  message("[headcount.R] Sample data (", nrow(summarized), " rows, columns: ", paste(names(summarized), collapse=", "), "):")
  message(paste(capture.output(print(head(summarized, 10))), collapse = "\n"))

  # Step 3: Format result with metadata
  result <- format_headcount_result(
    summarized = summarized,
    df = filtered$data,
    has_program_filter = filtered$has_program_filter,
    opt = opt,
    rolled_up_by_dept = rolled_up_by_dept,
    plot_data = plot_data
  )
  # What this run counted, for the page to say in words.
  result$scope <- headcount_scope_facts(filtered$data, summarized, opt, rolled_up_by_dept)

  return(result)
}

#' What a headcount run actually counted
#'
#' Facts read off the run itself -- not the filter inputs -- so the page can say
#' exactly what its numbers mean. Shared by the Headcount tab and the Dept
#' Dashboard (see describe_headcount_scope()).
#'
#' @param df The filtered program rows the count was taken over.
#' @param summarized The summarized counts (only its columns are read).
#' @param opt The normalized options.
#' @param rolled_up_by_dept Whether programs were rolled up to departments.
#' @return A list: program_types, levels, terms, campus, department_rule,
#'   dept_codes, grouping, n_pre_major (pre-major students in the latest term),
#'   latest_term.
headcount_scope_facts <- function(df, summarized, opt, rolled_up_by_dept) {
  # Read from the counted rows: the summary keeps only the caller's grouping
  # columns, which need not include term, type, or level.
  required <- c("student_id", "term", "program_type", "student_level")
  missing <- setdiff(required, names(df))
  if (length(missing)) stop("headcount_scope_facts: missing columns: ",
                            paste(missing, collapse = ", "))
  terms <- sort(unique(df$term))
  latest <- if (length(terms)) max(terms) else NA_integer_
  grouping <- if (rolled_up_by_dept) "department" else
    if ("program_name" %in% names(summarized)) "program" else "program_type"
  # A picked major or minor: the programs counted (named as the picker names
  # them, every code shown) and the renames that joined their codes.
  picked <- c(opt$major_codes, opt$minor_codes)
  successions <- opt$program_successions %||% program_successions
  renames <- if (length(picked)) {
    family <- program_succession_family(picked, successions)
    successions[successions$from_code %in% family, , drop = FALSE]
  } else successions[0, , drop = FALSE]
  list(
    programs = if (length(picked)) sort(unique(df$program_name)) else character(0),
    renames = renames,
    program_types = sort(unique(df$program_type)),
    levels = sort(unique(df$student_level)),
    terms = terms,
    latest_term = latest,
    campus = if (length(opt$campus)) opt$campus else character(0),
    campus_basis = "home",
    # How rows were assigned to the selected department: by each program's
    # own department, as the Dept Dashboard does (filter_programs_to_dept()).
    department_rule = if (length(opt$dept_code)) "dept_code" else "none",
    # The departments the run counted, so a scope bar can name their codes.
    dept_codes = if (length(opt$dept_code)) as.character(opt$dept_code) else character(0),
    grouping = grouping,
    n_pre_major = if ("is_pre_major" %in% names(df) && !is.na(latest))
      dplyr::n_distinct(df$student_id[df$term == latest & df$is_pre_major %in% TRUE]) else NA_integer_
  )
}

#' The scope of a headcount, in words
#'
#' One labelled part per fact, for a scope bar: what is counted, where, which
#' terms, how departments were decided, and how to read totals across groups.
#'
#' @param facts headcount_scope_facts() output, or a list of the same shape.
#' @param in_progress_terms Terms still in progress, labelled as such:
#'   `cedar_in_progress_terms(edges)$term`.
#' @return A named character vector, in display order.
describe_headcount_scope <- function(facts, in_progress_terms = integer(0)) {
  type_words <- c(Major = "major", `Second Major` = "second major",
                  `First Minor` = "minor", `Second Minor` = "minor",
                  `First Concentration` = "concentration",
                  `Second Concentration` = "concentration",
                  `Third Concentration` = "concentration")
  kinds <- unique(unname(type_words[intersect(names(type_words), facts$program_types)]))
  joined <- if (length(kinds) <= 1) kinds else
    paste(paste(head(kinds, -1), collapse = ", "), "or", tail(kinds, 1))
  counting <- paste0("unique students with a declared ",
                     if (length(joined)) joined else "program",
                     if (length(facts$terms) == 1) " in the selected term" else " in each term")

  campus <- if (identical(facts$campus_basis, "all")) {
    "all campuses (this count ignores the campus control)"
  } else if (length(facts$campus)) {
    # The codes every scope bar names a campus by; the declarations' own
    # spelling ("Albuquerque/Main") only where the campus file does not name it.
    codes <- cedar_campus_code_from_source(facts$campus)
    paste0(paste(ifelse(is.na(codes), facts$campus, codes), collapse = ", "), " \u2014 the student's home campus")
  } else {
    "all campuses (student's home campus)"
  }

  terms <- facts$terms
  in_progress <- intersect(as.integer(terms), as.integer(in_progress_terms))
  term_text <- if (!length(terms)) NA_character_ else {
    span <- if (length(terms) == 1) fmt_term(terms) else
      paste0(fmt_term(min(terms)), " \u2013 ", fmt_term(max(terms)))
    if (length(in_progress)) paste0(span, "; ", paste(fmt_term(in_progress), collapse = ", "),
                                    " in progress") else span
  }

  department <- switch(facts$department_rule,
    dept_code = paste("the program's owning department, from the mapping files;",
                      "a program awaiting a mapping decision counts toward none"),
    NA_character_)

  pre <- if (!is.na(facts$n_pre_major) && facts$n_pre_major > 0) {
    paste0("included, counted with the program and department they lead to (",
           format(facts$n_pre_major, big.mark = ","), " in ", fmt_term(facts$latest_term), ")")
  } else NA_character_

  reading <- switch(facts$grouping,
    program = "a student in two programs counts in each; rows don't add up to unique students",
    department = "shown as department totals; a student in two departments counts in each",
    program_type = "each program type counted separately; a student with a major and a minor counts in each",
    cards = paste("each total counts a student once, including second majors; degree cards count",
                  "primary majors only; percentages compare the same term 1, 3 and 6 years earlier"),
    NA_character_)

  programs <- if (length(facts$programs)) paste(facts$programs, collapse = "; ") else NA_character_
  renames <- if (NROW(facts$renames)) {
    paste0(paste0(facts$renames$from_code, " \u2192 ", facts$renames$to_code, " from ",
                  fmt_term(facts$renames$effective_term), collapse = "; "),
           " (program_code_history.csv)")
  } else NA_character_

  out <- c(Counting = counting, Programs = programs, Renames = renames,
           Campus = campus, Terms = term_text,
           Department = department, `Pre-majors` = pre, Reading = reading)
  out[!is.na(out)]
}



#' Create Headcount Plots by Student Level
#'
#' Creates separate interactive plots for undergraduate and graduate students,
#' with appropriate visualization choices for each level.
#'
#' @param result Result list from count_heads_by_program() containing data and metadata
#'
#' @return Named list with plotly plots:
#'   \describe{
#'     \item{undergrad}{Undergraduate enrollment plot (stacked bars by program)}
#'     \item{graduate}{Graduate enrollment plot (dodged bars by program)}
#'   }
#'
#' @details
#' Undergraduate plots use stacked bars faceted by program for density.
#' Graduate plots use dodged bars for easier comparison of smaller cohorts.
#'
#' @export
make_headcount_plots_by_level <- function(result) {

  message("[headcount.R] Welcome to make_headcount_plots_by_level!")

  # Extract data and metadata
  plot_as_aggregate <- isTRUE(result$plot_as_aggregate)
  summarized <- if (plot_as_aggregate && !is.null(result$plot_data)) {
    result$plot_data
  } else {
    result$data
  }
  no_program <- isTRUE(result$no_program_filter) || plot_as_aggregate
  rolled_up_by_dept <- isTRUE(result$rolled_up_by_dept) && !plot_as_aggregate
  has_program_type <- "program_type" %in% colnames(summarized)

  # When summarize_headcount() rolled a broad program selection up to department
  # totals, reuse the existing program_name faceting code below by renaming
  # dept_name → program_name (titles are adjusted separately further down).
  if (rolled_up_by_dept && "dept_name" %in% colnames(summarized)) {
    summarized <- summarized %>%
      rename(program_name = dept_name) %>%
      select(-any_of("dept_code"))
  }

  plots <- list()

  # Keep terms as ordered categories so Plotly does not treat Banner codes as
  # continuous numbers and abbreviate them as 202k.
  term_levels <- headcount_term_levels(summarized$term)
  summarized$term <- term_axis_factor(summarized$term)

  # Define program type ordering (academic hierarchy) - only if column exists
  if (has_program_type) {
    program_type_order <- c("Major", "Second Major", "First Minor", "Second Minor",
                           "First Concentration", "Second Concentration")
    summarized$program_type <- factor(summarized$program_type,
                                     levels = program_type_order,
                                     ordered = TRUE)
  }

  # Order program values alphabetically for consistent display
  if (!no_program && "program_name" %in% colnames(summarized)) {
    program_value_order <- sort(unique(summarized$program_name))
    summarized$program_name <- factor(summarized$program_name,
                                      levels = program_value_order,
                                      ordered = TRUE)
  }

  # Undergraduate plot (CEDAR naming)
  message("[headcount.R] Creating Undergraduate plot...")
  undergrad_data <- summarized[summarized$student_level == "Undergraduate", ]

  # Collapse degree for the undergrad plot — degree breakdown is shown only in the grad plot
  if ("degree" %in% names(undergrad_data)) {
    ug_agg_cols <- setdiff(names(undergrad_data), c("degree", "student_count"))
    undergrad_data <- undergrad_data %>%
      dplyr::group_by(dplyr::across(dplyr::all_of(ug_agg_cols))) %>%
      dplyr::summarize(student_count = sum(student_count), .groups = "drop")
  }

  if (nrow(undergrad_data) > 0) {
    if (!has_program_type) {
      plots$undergrad <- plot_ly(undergrad_data, x = ~term, y = ~student_count,
                                 type = "bar", marker = list(color = unname(CEDAR_COLORS["blue"])),
                                 hovertemplate = "%{x}<br>Students: %{y}<extra></extra>") %>%
        layout(title = list(text = "Undergraduate Headcount", x = 0),
               xaxis = headcount_term_axis(term_levels, title = "Term"),
               yaxis = list(title = "Student Count"))
    } else if (no_program) {
      plots$undergrad <- plot_ly(undergrad_data, x = ~term, y = ~student_count,
                                 color = ~program_type,
                                 colors = cedar_plotly_palette(undergrad_data$program_type, label_order = CEDAR_PROGRAM_TYPE_ORDER),
                                 type = "bar",
                                 hovertemplate = "%{x}<br>Students: %{y}<extra>%{fullData.name}</extra>") %>%
        layout(barmode = "stack",
               title  = list(text = "Undergraduate Headcount", x = 0),
               xaxis  = headcount_term_axis(term_levels, title = "Term"),
               yaxis  = list(title = "Student Count"),
               legend = list(orientation = "h", x = 0, y = -0.15))
    } else if (!no_program && "program_name" %in% colnames(summarized)) {
      prog_names <- unique(undergrad_data$program_name)
      sub_plots  <- lapply(seq_along(prog_names), function(i) {
        pn <- prog_names[[i]]
        plot_ly(undergrad_data %>% filter(program_name == pn),
                x = ~term, y = ~student_count, color = ~program_type,
                colors = cedar_plotly_palette(undergrad_data$program_type, label_order = CEDAR_PROGRAM_TYPE_ORDER),
                type = "bar",
                showlegend  = (i == 1), legendgroup = ~program_type,
                hovertemplate = "%{x}<br>Students: %{y}<extra>%{fullData.name}</extra>") %>%
          layout(barmode = "stack",
                 annotations = list(list(text = pn, showarrow = FALSE,
                                         xref = "paper", yref = "paper",
                                         x = 0.5, y = 1.05, font = list(size = 11))),
                 xaxis = headcount_term_axis(term_levels))
      })
      plots$undergrad <- subplot(sub_plots, nrows = ceiling(length(prog_names) / 2),
                                 shareX = FALSE, shareY = FALSE,
                                 titleX = TRUE, titleY = TRUE, margin = 0.08) %>%
        layout(title  = list(text = if (rolled_up_by_dept) "Undergraduate Headcount by Department"
                                     else "Undergraduate Headcount by Program", x = 0),
               yaxis  = list(title = "Student Count"),
               legend = list(orientation = "h", x = 0, y = -0.15))
    } else {
      prog_types <- unique(undergrad_data$program_type)
      sub_plots  <- lapply(seq_along(prog_types), function(i) {
        pt <- prog_types[[i]]
        plot_ly(undergrad_data %>% filter(program_type == pt),
                x = ~term, y = ~student_count, color = ~program_type,
                colors = cedar_plotly_palette(undergrad_data$program_type, label_order = CEDAR_PROGRAM_TYPE_ORDER),
                type = "bar",
                showlegend  = (i == 1), legendgroup = ~program_type,
                hovertemplate = "%{x}<br>Students: %{y}<extra>%{fullData.name}</extra>") %>%
          layout(barmode = "stack",
                 annotations = list(list(text = pt, showarrow = FALSE,
                                         xref = "paper", yref = "paper",
                                         x = 0.5, y = 1.05, font = list(size = 11))),
                 xaxis = headcount_term_axis(term_levels))
      })
      plots$undergrad <- subplot(sub_plots, nrows = ceiling(length(prog_types) / 2),
                                 shareX = FALSE, shareY = FALSE,
                                 titleX = TRUE, titleY = TRUE, margin = 0.08) %>%
        layout(title  = list(text = "Undergraduate Headcount", x = 0),
               yaxis  = list(title = "Student Count"),
               legend = list(orientation = "h", x = 0, y = -0.15))
    }
  } else {
    plots$undergrad <- NULL
    message("[headcount.R] No undergraduate data to plot")
  }

  # Graduate plot (CEDAR naming) - use flexible matching for graduate levels
  message("[headcount.R] Creating Graduate plot...")
  grad_data <- summarized[grepl("^Grad", summarized$student_level, ignore.case = TRUE), ]

  if (nrow(grad_data) > 0) {
    if (!has_program_type) {
      plots$graduate <- plot_ly(grad_data, x = ~term, y = ~student_count,
                                type = "bar", marker = list(color = unname(CEDAR_COLORS["green"])),
                                hovertemplate = "%{x}<br>Students: %{y}<extra></extra>") %>%
        layout(title = list(text = "Graduate Headcount", x = 0),
               xaxis = headcount_term_axis(term_levels, title = "Term"),
               yaxis = list(title = "Student Count"))
    } else if (no_program && !"degree" %in% colnames(grad_data)) {
      plots$graduate <- plot_ly(grad_data, x = ~term, y = ~student_count,
                                color = ~program_type,
                                colors = cedar_plotly_palette(grad_data$program_type, label_order = CEDAR_PROGRAM_TYPE_ORDER),
                                type = "bar",
                                hovertemplate = "%{x}<br>Students: %{y}<extra>%{fullData.name}</extra>") %>%
        layout(barmode = "stack",
               title  = list(text = "Graduate Headcount", x = 0),
               xaxis  = headcount_term_axis(term_levels, title = "Term"),
               yaxis  = list(title = "Student Count"),
               legend = list(orientation = "h", x = 0, y = -0.2))
    } else {
      fill_col <- if ("degree" %in% colnames(grad_data)) ~degree
                  else if (!no_program && "program_name" %in% colnames(summarized)) ~program_name
                  else ~program_type
      fill_values <- if ("degree" %in% colnames(grad_data)) grad_data$degree
                     else if (!no_program && "program_name" %in% colnames(summarized)) grad_data$program_name
                     else grad_data$program_type
      grad_title <- if ("degree" %in% colnames(grad_data)) "Graduate Headcount by Degree Type"
                    else "Graduate Headcount"
      plots$graduate <- plot_ly(grad_data, x = ~term, y = ~student_count, color = fill_col,
                                colors = cedar_plotly_palette(fill_values),
                                type = "bar",
                                hovertemplate = "%{x}<br>Students: %{y}<extra>%{fullData.name}</extra>") %>%
        layout(barmode = "stack",
               title  = list(text = grad_title, x = 0),
               xaxis  = headcount_term_axis(term_levels, title = "Term"),
               yaxis  = list(title = "Student Count"),
               legend = list(orientation = "h", x = 0, y = -0.2))
    }
  } else {
    plots$graduate <- NULL
    message("[headcount.R] No graduate data to plot")
  }

  message("[headcount.R] Returning ", length(plots), " plots")
  return(plots)
}


headcount_term_levels <- function(term) {
  term_axis_levels(term)
}


headcount_term_axis <- function(term_levels, title = NULL) {
  axis <- list(
    type = "category",
    categoryorder = "array",
    categoryarray = as.character(term_levels),
    tickangle = -45
  )

  if (!is.null(title)) {
    axis$title <- title
  }

  axis
}


#' Create Single Combined Headcount Plot
#'
#' Creates a single stacked bar chart showing enrollment across all programs and levels.
#'
#' @param summarized Summarized data frame from count_heads_by_program()
#'
#' @return Interactive plotly plot or NULL if no data
#'
#' @details
#' This is a simplified plotting function that creates a single view.
#' For more detailed analysis, use make_headcount_plots_by_level() instead.
#'
#' @export
make_headcount_plot <- function(summarized) {
  message("[headcount.R] Creating combined plot for ", nrow(summarized), " rows...")

  if (nrow(summarized) > 0) {
    term_levels <- headcount_term_levels(summarized$term)
    summarized$term <- term_axis_factor(summarized$term)

    message("[headcount.R] Creating plotly chart...")
    plot <- plot_ly(summarized, x = ~term, y = ~student_count, color = ~program_type,
                   colors        = cedar_plotly_palette(summarized$program_type, label_order = CEDAR_PROGRAM_TYPE_ORDER),
                   type          = "bar",
                   hovertemplate = "%{x}<br>Students: %{y}<extra>%{fullData.name}</extra>") %>%
      layout(barmode = "stack",
             xaxis   = headcount_term_axis(term_levels, title = "Term"),
             legend  = list(orientation = "h", x = 0, y = -0.2))
  } else {
    plot <- NULL
    message("[headcount.R] No data to plot")
  }

  return(plot)
}



#' Label Department Program Headcount Rows for Display
#'
#' A department can own several programs at one level -- PADM's graduate
#' majors include the MPA and the MHA. Colouring
#' the Dept Trends headcount charts by program_type stacked them all into one
#' unlabelled "Major" series, so no program could be read off the chart. Each
#' row is labelled with its program instead.
#'
#' `degree` identifies the program only on a primary Major row. On a second
#' major or a minor it is the student's primary degree from another program
#' (a History minor carries "BS in Computer Science"), so those rows are
#' labelled by program name and type, never by degree. A primary major's degree
#' is appended only when one program name carries more than one degree in the
#' table (History MA vs PhD; Public Policy MPP vs certificate).
#'
#' @param data Rows from get_headcount_data_for_dept_report()$tables.
#'   Required columns: term, program_type, program_name, degree, student_count.
#' @return Tibble with one row per term and program_label, summing student_count.
label_dept_program_headcount <- function(data) {
  required_cols <- c("term", "program_type", "program_name", "degree", "student_count")
  missing_cols <- setdiff(required_cols, names(data))
  if (length(missing_cols) > 0) {
    stop("[headcount.R] label_dept_program_headcount() missing columns: ",
         paste(missing_cols, collapse = ", "), call. = FALSE)
  }

  multi_degree_programs <- data %>%
    filter(program_type == "Major", !is.na(degree), degree != "") %>%
    distinct(program_name, degree) %>%
    count(program_name) %>%
    filter(n > 1) %>%
    pull(program_name)

  data %>%
    mutate(program_label = case_when(
      program_type == "Major" & program_name %in% multi_degree_programs ~
        paste0(program_name, " (", degree, ")"),
      program_type %in% c("Major", "First Minor") ~ program_name,
      TRUE ~ paste0(program_name, " (", tolower(program_type), ")")
    )) %>%
    group_by(term, program_label) %>%
    summarize(student_count = sum(student_count), .groups = "drop") %>%
    arrange(term, program_label)
}


#' Plot Department Program Headcount by Program
#'
#' Stacked bars, one series per program label from
#' \code{label_dept_program_headcount()}. Used both when the Dept Trends
#' headcount tab is computed and when it is rebuilt from cached tables, so the
#' two paths cannot draw different charts.
#'
#' @param data Rows from get_headcount_data_for_dept_report()$tables.
#' @return A plotly object, or NULL when there are no rows.
plot_dept_program_headcount <- function(data) {
  if (is.null(data) || nrow(data) == 0) return(NULL)

  labelled <- label_dept_program_headcount(data)
  # Largest program first, so it gets the first palette colour and the bottom
  # of every stack.
  label_order <- labelled %>%
    group_by(program_label) %>%
    summarize(total = sum(student_count), .groups = "drop") %>%
    arrange(desc(total)) %>%
    pull(program_label)
  labelled <- labelled %>%
    mutate(
      term = term_axis_factor(term),
      program_label = factor(program_label, levels = label_order)
    )

  plot_ly(labelled, x = ~term, y = ~student_count, color = ~program_label,
          colors        = cedar_plotly_palette(label_order),
          type          = "bar",
          hovertemplate = "%{x}<br>Students: %{y}<extra>%{fullData.name}</extra>") %>%
    layout(barmode = "stack",
           # The term labels name the axis; a column name never reaches the
           # reader (ISSUES M46).
           xaxis   = list(tickangle = -45, title = ""),
           yaxis   = list(title = "Students"),
           legend  = list(orientation = "h", x = 0, y = -0.2))
}

#' Headcount Sparkline for Department Dashboard
#'
#' A compact native plotly chart of term-by-term headcount for a department's
#' major and minor programs: one panel per student level present
#' (Undergraduate, Graduate), a line each for Majors and Minors. Native plotly,
#' so dark mode recolours its grid and labels (www/cedar-theme.js); it was a
#' static ggplot whose light grid glared on the dark page. Summer terms are
#' already excluded by \code{get_headcount_series()}.
#'
#' @param series Data frame returned by \code{get_headcount_series()} in
#'   dept-dashboard.R. Columns: term, group, student_level_clean, program_cat, count.
#' @return A plotly object, or NULL if series is NULL/empty.
make_headcount_sparklines <- function(series) {
  if (is.null(series) || nrow(series) == 0) return(NULL)
  levels_present <- intersect(c("Undergraduate", "Graduate"), unique(series$student_level_clean))
  if (length(levels_present) == 0) return(NULL)

  colors <- cedar_plotly_palette(CEDAR_MAJOR_MINOR_ORDER)
  shown <- c(Majors = "Majors (incl. 2nd)", Minors = "Minors")
  panels <- lapply(seq_along(levels_present), function(i) {
    level_rows <- series[series$student_level_clean == levels_present[[i]], , drop = FALSE]
    p <- plotly::plot_ly()
    for (cat in intersect(names(shown), unique(as.character(level_rows$program_cat)))) {
      d <- level_rows[level_rows$program_cat == cat, , drop = FALSE]
      d <- d[order(d$term), , drop = FALSE]
      p <- plotly::add_trace(p, x = term_axis_factor(d$term), y = d$count,
        type = "scatter", mode = "lines+markers", name = unname(shown[[cat]]),
        legendgroup = cat, showlegend = i == 1L,
        line = list(color = unname(colors[[cat]]), width = 2),
        marker = list(color = unname(colors[[cat]]), size = 6),
        hovertemplate = paste0(levels_present[[i]], " ", unname(shown[[cat]]), ", %{x}: %{y:,}<extra></extra>"))
    }
    p
  })
  n <- length(panels)
  titles <- lapply(seq_len(n), function(i) list(
    text = paste0("<b>", levels_present[[i]], "</b>"), x = (i - 0.5) / n, y = 1.02,
    xref = "paper", yref = "paper", xanchor = "center", yanchor = "bottom",
    showarrow = FALSE, font = list(size = 12)))
  fig <- if (n == 1L) panels[[1]] else plotly::subplot(panels, nrows = 1, shareY = FALSE, margin = 0.06)
  fig |>
    plotly::layout(annotations = titles, hovermode = "closest",
                   legend = list(orientation = "h", x = 0.5, xanchor = "center", y = 1.25),
                   margin = list(t = 50, b = 40, l = 40, r = 10),
                   font = list(size = 11)) |>
    plotly::config(displayModeBar = FALSE)
}


#' Count Students by Program (Legacy Function)
#'
#' Legacy headcount function for backward compatibility with older code.
#' Uses mapped DEPT and PRGM codes for filtering.
#'
#' @param academic_studies_data Academic studies data with original column names
#' @param opt Options list with dept, prgm, and term filters
#'
#' @return Data frame with headcount summary
#'
#' @details
#' **DEPRECATED**: This function uses legacy column naming and mapping logic.
#' New code should use count_heads_by_program() with CEDAR-formatted data instead.
#'
#' This function:
#' 1. Pivots programs to long format
#' 2. Maps program names to PRGM and DEPT codes
#' 3. Filters by DEPT or PRGM
#' 4. Summarizes student counts
#'
#' @export
#' Generate Headcount Data and Plots for Department Reports
#'
#' Comprehensive function that generates all headcount data and visualizations
#' needed for department reports. Creates separate plots for undergraduate/graduate
#' and major/minor programs.
#'
#' @param programs Student program enrollment data in CEDAR format.
#'   Required columns: student_id, term, student_level, program_type, program_name.
#'   This is typically the academic_studies dataset with CEDAR naming.
#' @param dept_code Character. Department code for filtering (e.g., "HIST", "MATH").
#' @param term_start Integer. Starting term code for filtering (e.g., 201980).
#' @param term_end Integer. Ending term code for filtering (e.g., 202580).
#' @param opt Options list for filtering (passed to get_headcount).
#'   Can include filters for campus, college, etc. If empty, dept_code is used.
#'
#' @return List with structure:
#'   list(
#'     plots  = list(hc_progs_under_long_majors_plot, hc_progs_under_long_minors_plot,
#'                   hc_progs_grad_long_majors_plot,   hc_progs_grad_long_minors_plot),
#'     tables = list(hc_progs_under, hc_progs_under_long_majors, hc_progs_under_long_minors,
#'                   hc_progs_grad,  hc_progs_grad_long_majors,  hc_progs_grad_long_minors)
#'   )
#'
#' @details
#' **CEDAR Data Model Only**
#'
#' This function requires CEDAR-formatted data and will error if legacy column
#' names are provided. There are no fallbacks - CEDAR naming is mandatory.
#'
#' Workflow:
#' 1. Validates CEDAR column structure (errors with clear message if missing)
#' 2. Calls get_headcount() to get aggregated headcount data
#' 3. Filters by term range
#' 4. Splits into undergraduate/graduate and major/minor subsets
#' 5. Creates plotly plots for each subset, one series per program
#'    (see \code{label_dept_program_headcount()})
#' 6. Returns plots and tables as a plain list
#'
#' **Column Mappings (Legacy → CEDAR):**
#' - term_code → term
#' - Student Level → student_level
#' - major_type → program_type
#' - major_name → program_name
#'
#' @export
get_headcount_data_for_dept_report <- function(programs, dept_code, term_start, term_end,
                                               opt = list(), dims = NULL) {
  message("[headcount.R] Welcome to get_headcount_data_for_dept_report!")

  # Validate CEDAR data structure
  required_cols <- c("student_id", "term", "student_level", "program_type", "program_name")
  missing_cols <- setdiff(required_cols, colnames(programs))
  if (length(missing_cols) > 0) {
    stop("[headcount.R] Missing required CEDAR columns in programs data: ",
         paste(missing_cols, collapse = ", "),
         "\n  Expected CEDAR format with lowercase column names.",
         "\n  Run data transformation scripts to create CEDAR-formatted data.")
  }

  if (length(opt) == 0) {
    opt$dept_code <- dept_code
    message("[headcount.R] filtering by dept_code = ", dept_code)
  }

  # Get headcount data using CEDAR function. Group by program explicitly: a
  # department report always shows its own programs. Left to its default,
  # get_headcount() rolls more than 12 programs up to department totals -- right
  # for a college-wide explorer query, but it drops program_name, and LCL's
  # report (14 programs) failed in the per-program charts.
  message("[headcount.R] Counting heads with CEDAR data model...")
  result <- get_headcount(
    programs, opt,
    group_by = c("term", "student_level", "program_type", "program_name"),
    dims = dims
  )
  headcount <- result$data


  # Filter by term range (CEDAR: term not term_code)
  headcount_filtered <- headcount %>%
    filter(term >= term_start & term <= term_end)

  # Define program type groups
  major_types <- c("Major", "Second Major")
  minor_types <- c("First Minor", "Second Minor")

  tables <- list()
  plots  <- list()

  # UNDERGRADUATE data splits (CEDAR: student_level not `Student Level`)
  message("[headcount.R] Processing undergraduate data...")
  hc_progs_under <- headcount_filtered %>%
    filter(student_level == "Undergraduate")
  tables[["hc_progs_under"]] <- hc_progs_under

  hc_progs_under_long_majors <- hc_progs_under %>%
    filter(program_type %in% major_types & student_count > 0)
  tables[["hc_progs_under_long_majors"]] <- hc_progs_under_long_majors

  hc_progs_under_long_minors <- hc_progs_under %>%
    filter(program_type %in% minor_types & student_count > 0)
  tables[["hc_progs_under_long_minors"]] <- hc_progs_under_long_minors

  # GRADUATE data splits (CEDAR: student_level not `Student Level`)
  # Use ^Grad to match only strings STARTING with "Grad" (not "Undergraduate" which contains "grad")
  message("[headcount.R] Processing graduate data...")
  grad_levels <- unique(headcount_filtered$student_level[grepl("^Grad", headcount_filtered$student_level, ignore.case = TRUE)])
  message("[headcount.R] Detected graduate levels: ", paste(grad_levels, collapse = ", "))
  hc_progs_grad <- headcount_filtered %>%
    filter(grepl("^Grad", student_level, ignore.case = TRUE))
  tables[["hc_progs_grad"]] <- hc_progs_grad

  hc_progs_grad_long_majors <- hc_progs_grad %>%
    filter(program_type %in% major_types & student_count > 0)
  tables[["hc_progs_grad_long_majors"]] <- hc_progs_grad_long_majors

  hc_progs_grad_long_minors <- hc_progs_grad %>%
    filter(program_type %in% minor_types & student_count > 0)
  tables[["hc_progs_grad_long_minors"]] <- hc_progs_grad_long_minors

  # CREATE PLOTS for each data subset
  message("[headcount.R] Creating plots...")

  plot_names <- c("hc_progs_under_long_majors",
                  "hc_progs_under_long_minors",
                  "hc_progs_grad_long_majors",
                  "hc_progs_grad_long_minors")

  for (data_name in plot_names) {
    plot <- plot_dept_program_headcount(tables[[data_name]])
    if (is.null(plot)) {
      message("[headcount.R] No data for ", data_name, " - skipping plot")
    } else {
      plots[[paste0(data_name, "_plot")]] <- plot
    }
  }

  message("[headcount.R] Returning ", length(tables), " tables and ", length(plots), " plots")
  list(plots = plots, tables = tables)
}
