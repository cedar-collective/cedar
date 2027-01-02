# course-demographics.R — who is in a course or set of courses
#
# Answers: what is the major and classification breakdown of students in a given
# course (or set of courses), and how has that composition changed over time?
#
# No params required, but results will be very broad without at least a course
# or term filter.


#' Abbreviate Student Classification Labels
#'
#' Converts verbose MyReports classification labels to shorter display labels
#' to prevent layout issues in pie charts and legends.
#'
#' @param classification Character vector of student classification values
#' @return Character vector with abbreviated labels
#' @examples
#' abbreviate_classification("Freshman, 1st Yr, 1st Sem")  # Returns "Freshman"
#' abbreviate_classification("Junior, 3rd Yr.")  # Returns "Junior"
abbreviate_classification <- function(classification) {
  abbreviations <- c(
    "Freshman, 1st Yr, 1st Sem"  = "Freshman",
    "Freshman, 1st Yr, 2nd Sem"  = "Freshman",
    "Freshman, 1st Yr."           = "Freshman",
    "Sophomore, 2nd Yr, 1st Sem" = "Sophomore",
    "Sophomore, 2nd Yr, 2nd Sem" = "Sophomore",
    "Sophomore, 2nd Yr."          = "Sophomore",
    "Junior, 3rd Yr, 1st Sem"    = "Junior",
    "Junior, 3rd Yr, 2nd Sem"    = "Junior",
    "Junior, 3rd Yr."             = "Junior",
    "Senior, 4th Yr, 1st Sem"    = "Senior",
    "Senior, 4th Yr, 2nd Sem"    = "Senior",
    "Senior, 4th Yr."             = "Senior",
    "Senior, 5th Yr. and Beyond" = "Senior 5+",
    "Graduate, Masters"           = "Masters",
    "Graduate, Doctoral"          = "Doctoral",
    "Graduate"                    = "Graduate",
    "Freshman"                    = "Freshman",
    "Sophomore"                   = "Sophomore",
    "Junior"                      = "Junior",
    "Senior"                      = "Senior"
  )

  result <- ifelse(
    classification %in% names(abbreviations),
    abbreviations[classification],
    gsub(",.*$", "", classification)
  )

  return(result)
}


#' Get Major Mix for a Course Set
#'
#' Summarizes the major/program mix for students enrolled in a selected set of
#' courses. Counts are enrollment rows, not unique students, so a student taking
#' two selected courses contributes two seats to the mix. Each row's major is
#' the student-term table's `primary_major_code` for that student and term:
#' the academic studies primary major where the student has one, else the
#' major Banner stamped on the roster (ADR-001 step 2; the rule is in
#' docs/developers/student-terms.md). Nothing here re-derives it from the
#' class list.
#'
#' @param students Data frame of student enrollments from cedar_registrations.
#' @param student_terms Data frame. The `cedar_student_terms` table, read for
#'   `primary_major_code` and `is_pre_major` on each enrollment row's
#'   student-term. Every registered row has one; a row without is an error.
#' @param dims The dimension tables (`build_cedar_dims()`), read only to name
#'   each code through `name_program_codes()`: programs.csv's name, with a
#'   pre-major's "Pre" already taken off. A code the file does not carry is
#'   shown as itself, and the mapping audit lists it.
#' @param opt Options list. Supports course/term/campus/college filters accepted
#'   by filter_class_list(), plus min_n and top_n for display grouping.
#' @return Tibble with major_label, n_enrollments, n_students, pct_enrollments.
get_course_major_mix <- function(students, student_terms, dims, opt = list()) {
  if (is.null(students) || nrow(students) == 0) {
    return(tibble::tibble())
  }

  required_student_cols <- c("student_id", "term", "subject_course")
  missing_student_cols <- setdiff(required_student_cols, names(students))
  if (length(missing_student_cols) > 0) {
    stop("[course-demographics.R] get_course_major_mix missing student columns: ",
         paste(missing_student_cols, collapse = ", "))
  }

  required_term_cols <- c("student_id", "term", "primary_major_code", "is_pre_major")
  if (is.null(student_terms) || !all(required_term_cols %in% names(student_terms))) {
    stop("[course-demographics.R] get_course_major_mix needs cedar_student_terms with ",
         paste(required_term_cols, collapse = ", "))
  }

  min_n <- suppressWarnings(as.integer(opt$min_n %||% 5L))
  if (length(min_n) == 0 || is.na(min_n) || min_n < 1L) min_n <- 5L
  top_n <- suppressWarnings(as.integer(opt$top_n %||% 10L))
  if (length(top_n) == 0 || is.na(top_n) || top_n < 1L) top_n <- 10L

  filtered <- filter_class_list(students, opt)
  if ("registration_status_code" %in% names(filtered) && !isTRUE(opt$include_all_statuses)) {
    filtered <- filtered %>%
      dplyr::filter(registration_status_code %in% STATUS_REGISTERED)
  }
  if (nrow(filtered) == 0) {
    return(tibble::tibble())
  }

  # CAMPUS_ROLLUP: this answers which majors are represented in the selected
  # course scope, not a per-course delivery rate. The campus filter defines the
  # scope; each student-course contributes once to the curriculum mix.
  enrollment_rows <- filtered %>%
    dplyr::mutate(term = as.integer(term)) %>%
    dplyr::distinct(student_id, term, subject_course)

  joined <- attach_student_term(
    enrollment_rows,
    dplyr::mutate(student_terms, term = as.integer(term)),
    c("primary_major_code", "is_pre_major")
  )
  # The table has a row for every student-term with a class-list row, so a
  # miss means the two tables were not built from the same class lists.
  unmatched <- !(paste(joined$student_id, joined$term) %in%
                   paste(student_terms$student_id, student_terms$term))
  if (any(unmatched)) {
    stop("[course-demographics.R] ", sum(unmatched), " enrollment rows have no row on ",
         "cedar_student_terms; the two tables were not built from the same class lists.")
  }

  # One name per code, shared with every other reader of the table's primary
  # major (name_program_codes(), R/branches/student-terms.R).
  labels <- name_program_codes(joined$primary_major_code, dims, is_pre_major = joined$is_pre_major)

  major_counts <- joined %>%
    dplyr::mutate(
      major_label = dplyr::if_else(is.na(primary_major_code), "No major code",
                                   unname(labels[primary_major_code]))
    ) %>%
    dplyr::group_by(major_label) %>%
    dplyr::summarize(
      n_enrollments = dplyr::n(),
      n_students = dplyr::n_distinct(student_id),
      n_terms = dplyr::n_distinct(term),
      student_ids = list(unique(student_id)),
      .groups = "drop"
    ) %>%
    dplyr::arrange(dplyr::desc(n_enrollments), major_label)

  if (nrow(major_counts) == 0) {
    return(tibble::tibble())
  }

  shown <- major_counts %>%
    dplyr::filter(n_enrollments >= min_n) %>%
    dplyr::slice_head(n = top_n)

  other <- major_counts %>%
    dplyr::anti_join(shown %>% dplyr::select(major_label), by = "major_label")

  if (nrow(other) > 0) {
    shown <- dplyr::bind_rows(
      shown,
      other %>%
        dplyr::summarize(
          major_label = "Other",
          n_enrollments = sum(n_enrollments, na.rm = TRUE),
          n_students = dplyr::n_distinct(unlist(student_ids, use.names = FALSE)),
          n_terms = max(n_terms, na.rm = TRUE),
          student_ids = list(unique(unlist(student_ids, use.names = FALSE))),
          .groups = "drop"
        )
    )
  }

  total_enrollments <- sum(shown$n_enrollments, na.rm = TRUE)
  shown$pct_enrollments <- if (total_enrollments > 0) {
    round(100 * shown$n_enrollments / total_enrollments, 1)
  } else {
    NA_real_
  }

  shown %>%
    dplyr::select(-student_ids) %>%
    dplyr::arrange(dplyr::desc(n_enrollments), major_label)
}


# summarize_student_demographics() lives in R/branches/demographics.R: it is
# consumed by more than one cone, so it belongs in the branch layer.


#' Create Consistent Color Palette for Demographics Plots
#'
#' Generates a consistent color mapping for categories across multiple plots to ensure
#' the same majors/classifications have the same colors in fall, spring, and summer plots.
#'
#' @param demographics_data A dataframe from \code{summarize_student_demographics()}.
#' @param fill_column The column name to use for color mapping (e.g., "student_classification" or "major")
#' @param top_n Number of top categories to include in color palette (default: 10)
#' @return A named vector of colors where names are category values
#' @examples
#' color_palette <- create_demographics_color_palette(demographics_data, "major", top_n = 8)
create_demographics_color_palette <- function(demographics_data, fill_column, top_n = 10) {
  message("[course-demographics.R] Creating consistent color palette for ", fill_column)

  working_data <- demographics_data

  if (fill_column == "student_classification" && "student_classification" %in% colnames(working_data)) {
    working_data <- working_data %>%
      mutate(student_classification = abbreviate_classification(student_classification))
    message("[course-demographics.R] Abbreviated classification labels for color palette")
  }

  if ("term_type" %in% colnames(working_data)) {
    top_by_term <- working_data %>%
      group_by(term_type, !!sym(fill_column)) %>%
      summarise(term_pct = sum(term_type_pct, na.rm = TRUE), .groups = "drop") %>%
      group_by(term_type) %>%
      slice_max(order_by = term_pct, n = top_n, with_ties = FALSE) %>%
      ungroup()

    all_categories <- top_by_term %>%
      group_by(!!sym(fill_column)) %>%
      summarise(total_pct = sum(term_pct, na.rm = TRUE), .groups = "drop") %>%
      arrange(desc(total_pct)) %>%
      pull(!!sym(fill_column))
  } else {
    all_categories <- working_data %>%
      group_by(!!sym(fill_column)) %>%
      summarise(total_pct = sum(term_type_pct, na.rm = TRUE), .groups = "drop") %>%
      arrange(desc(total_pct)) %>%
      slice_head(n = top_n) %>%
      pull(!!sym(fill_column))
  }

  color_mapping <- build_color_map(all_categories)

  message("[course-demographics.R] Created color palette for ", length(all_categories), " categories: ", paste(all_categories, collapse = ", "))
  return(color_mapping)
}


#' Plot Demographics Summary (Donut Charts)
#'
#' Creates interactive donut charts showing the average distribution of student
#' classifications or majors for a course, grouped by term type (fall, spring, summer).
#'
#' @section Important - Plotting Only:
#' This function does NOT perform calculations. It expects pre-calculated values
#' from \code{\link{summarize_student_demographics}}:
#' \itemize{
#'   \item \code{mean} - Average student count for each category across terms of same term_type
#'   \item \code{term_type_pct} - Percentage based on average total enrollment for term_type
#' }
#'
#' @param demographics_data Data frame from \code{summarize_student_demographics()}.
#'   Must contain columns: fill_column, term_type, mean, term_type_pct, campus, college, subject_course
#' @param fill_column Column name to group by (e.g., "student_classification" or "major")
#' @param color_palette Named vector of colors from \code{create_demographics_color_palette()}
#' @param filter_column Optional list with \code{column} and \code{values} for filtering
#'
#' @return Named list of plotly donut charts: fall, spring, summer, by_term
#'
#' @seealso
#' \code{\link{summarize_student_demographics}} for data preparation,
#' \code{\link{create_demographics_color_palette}} for consistent colors,
#' \code{\link{plot_demographics_with_consistent_colors}} for the wrapper function
plot_demographics_summary <- function(demographics_data, fill_column = "student_classification", color_palette = NULL, filter_column = NULL) {
  message("[course-demographics.R] Creating donut chart for demographics using fill column: ", fill_column)

  if (!is.null(filter_column) && !is.null(filter_column$column) && !is.null(filter_column$values)) {
    filter_col  <- filter_column$column
    filter_vals <- filter_column$values

    if (filter_col %in% colnames(demographics_data) && length(filter_vals) > 0) {
      original_rows   <- nrow(demographics_data)
      demographics_data <- demographics_data %>% filter(!!sym(filter_col) %in% filter_vals)
      message("[course-demographics.R] Applied filter on '", filter_col, "' for values: ", paste(filter_vals, collapse = ", "))
      message("[course-demographics.R] Filtered data from ", original_rows, " to ", nrow(demographics_data), " rows")
    } else {
      message("[course-demographics.R] Warning: Filter column '", filter_col, "' not found or no filter values provided")
    }
  }

  message("[course-demographics.R] Input data has ", nrow(demographics_data), " rows and ", ncol(demographics_data), " columns")
  message("[course-demographics.R] Available columns: ", paste(colnames(demographics_data), collapse = ", "))

  if (!fill_column %in% colnames(demographics_data)) {
    message("[course-demographics.R] Warning: Column '", fill_column, "' not found in data.")
    return(NULL)
  }

  if (!"term_type_pct" %in% colnames(demographics_data)) {
    message("[course-demographics.R] Warning: 'term_type_pct' column not found in data")
    return(NULL)
  }

  if (fill_column == "student_classification" && "student_classification" %in% colnames(demographics_data)) {
    demographics_data <- demographics_data %>%
      mutate(student_classification = abbreviate_classification(student_classification))
    message("[course-demographics.R] Abbreviated classification labels for display")
  }

  message("[course-demographics.R] Preparing data for plotting (using pre-calculated averages)...")

  # Deliberate selected-campus rollup: first combine campus counts inside each
  # actual term, then average those combined counts across terms. Summing the
  # campus-specific precomputed means would overweight campuses that offered
  # the course in fewer terms. Completing categories with zero also ensures a
  # category seen in only one fall is averaged across every fall shown.
  if (all(c("term", "count") %in% names(demographics_data))) {
    data_for_plot <- demographics_data %>%
      ungroup() %>%
      group_by(term_type, term, .data[[fill_column]]) %>%
      summarize(count = sum(count, na.rm = TRUE), .groups = "drop") %>%
      group_by(term_type) %>%
      tidyr::complete(term, !!rlang::sym(fill_column), fill = list(count = 0L)) %>%
      group_by(term_type, .data[[fill_column]]) %>%
      summarize(avg_students = mean(count), .groups = "drop") %>%
      arrange(term_type, desc(avg_students))
  } else {
    # Backward-compatible input contract for standalone callers that supply
    # already averaged rows rather than the term-level rollcall table.
    data_for_plot <- demographics_data %>%
      ungroup() %>%
      select(all_of(c(fill_column, "term_type", "mean"))) %>%
      rename(avg_students = mean) %>%
      group_by(term_type, .data[[fill_column]]) %>%
      summarize(avg_students = sum(avg_students, na.rm = TRUE), .groups = "drop") %>%
      arrange(term_type, desc(avg_students))
  }

  term_types <- unique(data_for_plot$term_type)
  message("[course-demographics.R] Found ", length(term_types), " term types: ", paste(term_types, collapse = ", "))

  plots_by_term <- list()

  for (tt in term_types) {
    message("[course-demographics.R] Creating plot for ", tt)

    all_term_data <- data_for_plot %>% filter(term_type == tt)

    if (nrow(all_term_data) == 0) {
      message("[course-demographics.R] No data for ", tt)
      next
    }

    # Top 5 by headcount, with everything else rolled into a single "Other"
    # slice so the donut sums to 100%. Previously the remainder was simply
    # dropped, so a course with many small majors showed a donut adding to well
    # under 100 with no indication anything was missing.
    top_data <- all_term_data %>%
      slice_max(order_by = avg_students, n = 5, with_ties = FALSE)

    rest_data <- all_term_data %>%
      filter(!(.data[[fill_column]] %in% top_data[[fill_column]]))

    if (nrow(rest_data) > 0) {
      other_row <- tibble::tibble(term_type = tt, avg_students = sum(rest_data$avg_students, na.rm = TRUE))
      other_row[[fill_column]] <- "Other"
      term_data <- bind_rows(top_data, other_row)
    } else {
      term_data <- top_data
    }

    # Percentages are derived from the values actually plotted, so the labels
    # always total 100% and agree with the slice sizes. Summing a pre-computed
    # percentage column cannot guarantee either.
    term_total <- sum(term_data$avg_students, na.rm = TRUE)
    term_data <- term_data %>%
      mutate(
        avg_pct          = if (term_total > 0) round(100 * avg_students / term_total, 1) else NA_real_,
        display_students = round(avg_students, 0),
        custom_text      = paste0(avg_pct, "%\n(", display_students, " avg)")
      )

    # Colour rule: gray belongs to "Other" and nothing else. The shared palette
    # only covers the overall top categories, so a term's top 5 can include a
    # category it does not know — those used to fall through to the same gray as
    # "Other", making two or three slices indistinguishable. Anything unmapped
    # now takes the next CEDAR colour not already used in this chart.
    other_grey      <- unname(CEDAR_SEMANTIC_COLORS["other"])
    category_values <- as.character(term_data[[fill_column]])
    plot_colors     <- if (is.null(color_palette)) {
      rep(NA_character_, length(category_values))
    } else {
      unname(color_palette[category_values])
    }

    is_other <- category_values == "Other"
    plot_colors[is_other] <- other_grey

    unmapped <- which(is.na(plot_colors) & !is_other)
    if (length(unmapped) > 0) {
      spare <- setdiff(CEDAR_PALETTE, c(stats::na.omit(plot_colors), other_grey))
      if (length(spare) == 0) spare <- setdiff(CEDAR_PALETTE, other_grey)
      plot_colors[unmapped] <- rep_len(spare, length(unmapped))
      message("[course-demographics.R] ", length(unmapped),
              " category/categories outside the shared palette in ", tt,
              "; assigned distinct CEDAR colours (gray is reserved for Other)")
    }
    message("[course-demographics.R] Applied colors for ", length(plot_colors), " slices in ", tt)

    term_plot_interactive <- plot_ly(
      data           = term_data,
      labels         = ~get(fill_column),
      values         = ~avg_students,
      type           = "pie",
      hole           = 0.4,
      text           = ~custom_text,
      textinfo       = "label+text",
      hovertemplate  = paste0("<b>%{label}</b><br>",
                              "Avg Students: %{value:.0f}<br>",
                              "Avg Percentage: %{customdata}%<br>",
                              "<extra></extra>"),
      customdata     = ~avg_pct,
      # No slice outline: plotly draws a slice's outline around its legend
      # key too, and a white one shows as a frame on a dark page.
      marker         = list(colors = plot_colors, line = list(width = 0))
    ) %>%
      layout(
        # No plot title: the page supplies the heading and the methodology note
        # via dashboard_subsection(), so spacing stays under layout control
        # instead of being baked into each chart's margin.
        margin     = list(t = 10, b = 10),
        showlegend = TRUE,
        legend     = list(orientation = "v", x = 1.1, y = 0.5)
      )

    plots_by_term[[tolower(tt)]] <- term_plot_interactive
  }

  message("[course-demographics.R] Created ", length(plots_by_term), " separate plots")
  message("[course-demographics.R] Returning donut chart(s).")

  return(list(
    fall   = plots_by_term[["fall"]],
    spring = plots_by_term[["spring"]],
    summer = plots_by_term[["summer"]],
    by_term = plots_by_term
  ))
}


#' Get Course Demographics
#'
#' Analyzes the demographic composition (majors, classifications, etc.) of students
#' in a course or set of courses over time. Returns counts, means across terms,
#' and percentages of course enrollment — answering "who is in this course?"
#'
#' @param students Data frame of student enrollments from cedar_registrations table.
#' @param student_terms The `cedar_student_terms` table. A grouping by
#'   `student_classification` or `major_code` reads the student's description
#'   off it, never off the class-list row (ADR-001 step 2). May be `NULL` only
#'   when no grouping column describes the student.
#' @param opt Options list for filtering and grouping:
#'   \itemize{
#'     \item \code{group_cols} - Character vector of columns to group by. If NULL, uses defaults:
#'       campus, college, term, term_type, student_classification, major_code, subject_course,
#'       course_title, level
#'     \item \code{reg_status_code} - Registration status codes to include (default: STATUS_REGISTERED)
#'     \item \code{course} - Course identifier(s) to filter by
#'     \item \code{term} - Term code(s) to filter by
#'     \item \code{uel} - Apply the excluded-course list (default: TRUE); a
#'       page showing one course asked for by name passes FALSE
#'     \item Other filtering options supported by \code{filter_class_list()}
#'   }
#'
#' @return Data frame with student demographic breakdown including counts, means,
#'   and percentages. See \code{\link{summarize_student_demographics}} for column details.
#'
#' @examples
#' \dontrun{
#' # Major composition of a course over time
#' opt <- list(
#'   course     = "BIOL 2305",
#'   group_cols = c("campus", "term", "term_type", "major_code", "subject_course")
#' )
#' major_breakdown <- get_course_demographics(cedar_registrations, cedar_student_terms,
#'                                            cedar_course_terms, opt)
#'
#' # Classification breakdown across all MATH courses
#' opt <- list(
#'   subject    = "MATH",
#'   group_cols = c("campus", "term", "student_classification", "subject_course")
#' )
#' class_breakdown <- get_course_demographics(cedar_registrations, cedar_student_terms,
#'                                            cedar_course_terms, opt)
#' }
#'
#' @param course_terms `cedar_course_terms`: the course enrollment the shares
#'   are taken against (ADR-001 step 7), never recounted from the rows.
#'
#' @seealso
#' \code{\link{summarize_student_demographics}} for the aggregation function,
#' \code{\link{filter_class_list}} for filtering options,
#' \code{\link{plot_demographics_summary}} for visualization
#'
#' @export
get_course_demographics <- function(students, student_terms, course_terms, opt = list()) {
  message("[course-demographics.R] Starting course demographics analysis...")

  if (is.null(opt[["group_cols"]])) {
    message("[course-demographics.R] No group_cols specified. Using defaults.")
    opt[["group_cols"]] <- c("campus", "college", "term", "term_type",
                             "student_classification", "major_code", "subject_course", "course_title", "level")
  }

  if (is.null(opt[["reg_status_code"]])) {
    message("[course-demographics.R] No reg_status_code specified. Using defaults.")
    opt[["reg_status_code"]] <- STATUS_REGISTERED
  }

  message("[course-demographics.R] group_cols: ", paste(opt[["group_cols"]], collapse = ", "))
  message("[course-demographics.R] reg_status_code: ", paste(opt[["reg_status_code"]], collapse = ", "))

  # The excluded-course list applies unless the caller turns it off: a page
  # showing one course asked for by name shows it, listed or not.
  opt[["uel"]] <- opt[["uel"]] %||% TRUE
  # A classification filter selects on the student-term's classification: the
  # loaded class list carries none (thin_class_list(), ADR-001 step 5).
  if (!is.null(opt[["classification"]])) {
    students <- attach_student_descriptions(students, student_terms, "student_classification")
  }
  filtered_students <- filter_class_list(students, opt)

  # Exclude terms before Fall 2019 — data quality is inconsistent before this
  message("[course-demographics.R] Removing students pre-201980...")
  filtered_students$term <- as.integer(filtered_students$term)
  filtered_students      <- filtered_students %>% filter(term >= 201980)

  message("[course-demographics.R] Aggregating student demographics...")
  summary <- summarize_student_demographics(filtered_students, student_terms, course_terms, opt)

  message("[course-demographics.R] Returning summary from get_course_demographics...")
  return(summary)
}


#' Plot Classification Time Series
#'
#' Creates line plots showing the actual term-level percentage of students in
#' each classification or major across terms over time.
#'
#' @param demographics_data A dataframe from \code{summarize_student_demographics()}.
#' @param fill_column Column to group by (default: "student_classification")
#' @param value_column Column to use for y-axis values (default: "term_pct")
#' @param top_n Number of top categories to display (default: 5)
#' @return A plotly object showing time series lines.
#' The term type most of a course's students take it in
#'
#' Rollcall's trend charts open on it: a fall class and a spring class are
#' different students, so a trend is read one term type at a time.
#'
#' @param demographics_data A Rollcall plot table (`rollcall_by_class_plot_data`
#'   or `rollcall_by_major_plot_data`): one row per campus, course, term and
#'   category, with the course-term's `registered` count on every row.
#' @return "fall", "spring" or "summer"; NA when the table has no rows. A tie
#'   goes to fall, then spring.
rollcall_main_term_type <- function(demographics_data) {
  missing <- setdiff(c("campus", "subject_course", "term", "registered"), names(demographics_data))
  if (length(missing) > 0L) {
    stop("[course-demographics.R] rollcall_main_term_type(): missing ", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (nrow(demographics_data) == 0L) return(NA_character_)
  sizes <- demographics_data %>%
    ungroup() %>%
    distinct(campus, subject_course, term, registered) %>%
    mutate(term_type = factor(get_term_type(term), levels = c("fall", "spring", "summer"))) %>%
    filter(!is.na(term_type)) %>%
    group_by(term_type) %>%
    summarize(registered = sum(registered, na.rm = TRUE), .groups = "drop") %>%
    arrange(desc(registered), term_type)
  if (nrow(sizes) == 0L) return(NA_character_)
  as.character(sizes$term_type[[1]])
}

plot_time_series <- function(demographics_data, fill_column = "student_classification", value_column = "term_pct", top_n = 5) {
  message("[course-demographics.R] Creating time series plot for ", fill_column, ".")

  grouping_cols <- c("subject_course", "term", fill_column)

  message("[course-demographics.R] grouping_cols: ", paste(grouping_cols, collapse = ", "))

  required_cols <- c(fill_column, "term", value_column, "count")
  missing_cols  <- required_cols[!required_cols %in% colnames(demographics_data)]

  if (length(missing_cols) > 0) {
    message("[course-demographics.R] Warning: Missing required columns: ", paste(missing_cols, collapse = ", "))
    return(NULL)
  }

  message("[course-demographics.R] Identifying top ", top_n, " ", fill_column, " by total student count...")
  top_categories <- demographics_data %>%
    group_by(across(all_of(fill_column))) %>%
    summarize(total_students = sum(count, na.rm = TRUE), .groups = "drop") %>%
    arrange(desc(total_students)) %>%
    slice_head(n = top_n) %>%
    pull(!!sym(fill_column))

  message("[course-demographics.R] Top categories: ", paste(top_categories, collapse = ", "))

  # CAMPUS_ROLLUP: the chart's selected delivery campuses form one course market.
  # Denominators come from distinct campus-course-term enrollment rows, not
  # from whichever campus happened to contain a given category. This keeps a
  # multi-campus rollup from inflating a category absent at one campus.
  enrollment_by_term <- demographics_data %>%
    ungroup() %>%
    distinct(campus, college, subject_course, term, registered) %>%
    group_by(subject_course, term) %>%
    summarize(registered = sum(registered, na.rm = TRUE), .groups = "drop")

  # CAMPUS_ROLLUP: category counts use the same combined-campus market as the
  # independently summed denominator above.
  time_series_data <- demographics_data %>%
    filter(!!sym(fill_column) %in% top_categories) %>%
    group_by(across(all_of(grouping_cols))) %>%
    summarize(count = sum(count, na.rm = TRUE), .groups = "drop") %>%
    group_by(subject_course) %>%
    tidyr::complete(term, !!rlang::sym(fill_column), fill = list(count = 0L)) %>%
    ungroup() %>%
    left_join(enrollment_by_term, by = c("subject_course", "term")) %>%
    mutate(pct = if_else(registered > 0, round(count / registered * 100, 1), NA_real_)) %>%
    arrange(term, !!sym(fill_column))

  time_series_data$term <- factor(time_series_data$term,
                                   levels  = sort(unique(time_series_data$term)),
                                   ordered = TRUE)

  if (nrow(time_series_data) == 0) {
    message("[course-demographics.R] No data available for time series plot")
    return(NULL)
  }

  message("[course-demographics.R] Prepared time series data with ", nrow(time_series_data), " rows.")
  time_series_data <- time_series_data %>%
    dplyr::mutate(term = term_axis_factor(term))
  line_colors <- build_color_map(unique(time_series_data[[fill_column]]))

  plot_title <- if (identical(value_column, "term_pct")) {
    "Actual Term Composition Over Time"
  } else {
    "Trends Over Time"
  }

  time_plot <- plot_ly(
    data          = time_series_data,
    x             = ~term,
    y             = ~pct,
    color         = ~get(fill_column),
    colors        = line_colors,
    type          = "scatter",
    mode          = "lines+markers",
    hovertemplate = paste0("<b>%{fullData.name}</b><br>",
                           "Term: %{x}<br>",
                           "Percentage: %{y:.1f}%<br>",
                           "Count: %{customdata}<br>",
                           "<extra></extra>"),
    customdata    = ~count,
    line          = list(width = 3),
    marker        = list(size = 6)
  ) %>%
    layout(
      title   = plot_title,
      xaxis   = list(title = "Academic Term", tickangle = -45, type = "category"),
      yaxis   = list(title = "Percentage of Course Enrollment"),
      hovermode = "closest",
      legend  = list(orientation = "v", x = 1.02, y = 0.5)
    )

  message("[course-demographics.R] Returning time series plot...")
  return(time_plot)
}


#' Plot Demographics with Consistent Colors Across Terms
#'
#' Wrapper that creates demographics donut charts with a consistent color mapping
#' across all term types (fall, spring, summer).
#'
#' @param demographics_data A dataframe from \code{summarize_student_demographics()}.
#' @param fill_column The column name to use for fill aesthetic.
#' @param top_n Number of top categories to include (default: 7)
#' @param filter_column Optional list with column name and values to filter
#'   (e.g., list(column = "campus", values = c("ABQ")))
#' @return A list of plotly charts with consistent colors across term types.
#' @examples
#' consistent_plots <- plot_demographics_with_consistent_colors(demographics_data, "major", top_n = 8)
plot_demographics_with_consistent_colors <- function(demographics_data, fill_column = "student_classification", top_n = 7, filter_column = NULL) {
  message("[course-demographics.R] Creating demographics plots with consistent colors for ", fill_column)

  color_palette <- create_demographics_color_palette(demographics_data, fill_column, top_n)
  plots         <- plot_demographics_summary(demographics_data, fill_column, color_palette, filter_column)

  message("[course-demographics.R] Generated demographics plots with consistent ", fill_column, " colors")
  return(plots)
}
