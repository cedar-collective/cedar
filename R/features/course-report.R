# course-report assembles the data behind the app's Course Dynamics tab.
# create_course_base_data() gathers enrollment and rollcall data; the per-sub-tab
# helpers compute flows and outcomes lazily when a sub-tab is opened.
# REQUIRES: opt$course (and typically opt$course_campus)
# TODO: separate remaining processing from report assembly as with the lazy tab helpers.

get_course_data <- function(data_objects, opt, skip_neighbors = FALSE,
                            enrollment_payload = NULL) {
  # for studio testing...
  # students <- load_students()
  # courses <- load_courses()
  # opt <- list()
  # opt[["course"]] <- "MATH 1350"
  # opt[["term"]] <- 202580

  # Extract CEDAR data objects (no legacy fallbacks)
  students <- data_objects[["cedar_registrations"]]
  courses <- data_objects[["cedar_sections"]]
  # Rollcall reads each student's classification and major off the student-term
  # table, and each share's denominator off the course-term table.
  student_terms <- data_objects[["cedar_student_terms"]]
  course_terms <- data_objects[["cedar_course_terms"]]

  # Bail out early with a clear error if required datasets are missing
  if (is.null(courses)) {
    stop("[course_report.R] cedar_sections dataset is NULL in data_objects\n",
         "  Found data_objects keys: ", paste(names(data_objects), collapse = ", "))
  }
  if (is.null(students)) {
    stop("[course_report.R] cedar_registrations dataset is NULL in data_objects\n",
         "  Found data_objects keys: ", paste(names(data_objects), collapse = ", "))
  }
  if (is.null(student_terms)) {
    stop("[course_report.R] cedar_student_terms dataset is NULL in data_objects\n",
         "  Found data_objects keys: ", paste(names(data_objects), collapse = ", "))
  }
  if (is.null(course_terms)) {
    stop("[course_report.R] cedar_course_terms dataset is NULL in data_objects\n",
         "  Found data_objects keys: ", paste(names(data_objects), collapse = ", "))
  }

  cedar_debug("[course_report.R] Students: ", nrow(students), " rows / Courses: ", nrow(courses), " rows")

  # Course Dynamics follows the course, not the code (ADR-001 step 4): both
  # tables are read keyed on course_id, so every filter, grouping and flow
  # below sees SOCI 371's SOC 371 terms as its own and a feeder renumbered
  # mid-history as one course. The code asked for resolves to its course once.
  if (is.null(opt[["course"]]) || length(opt[["course"]]) == 0) {
    stop("[course_report.R] get_course_data requires opt$course")
  }
  opt[["course"]] <- course_id_of(courses, as.character(opt[["course"]])[[1]], "get_course_data")

  # init payload list for return value
  course_data <- list()

  # Set term range for filtering (parallel to dept-trends.R)
  course_data[["term_start"]] <- cedar_report_start_term
  course_data[["term_end"]] <- cedar_report_end_term

  # these should always be set this way
  opt$status <- "A"
  opt$uel <- TRUE

  # keep students as is for course-neighbors analysis
  filtered_students <- students %>% filter_class_list(opt)

  if (is.null(filtered_students) || nrow(filtered_students) == 0) {
    message("[course_report.R] WARNING: No students found after filtering for course ", opt[["course"]])
  }

  # create term agnostic opt param for getting historic enrollments from DESRs
  myopt <- opt
  myopt[["term"]] <- NULL
  myopt[["group_cols"]] <- c("campus","college","term", "term_type", "subject", "subject_course", "course_title")

  # Use the same crosslist-aware registration payload as Overview. Keeping the
  # family total under the established `cl_enrls` key means every Course
  # Dynamics enrollment plot and table consumes the same canonical counts;
  # the selected-code series remains available only for explicitly labeled
  # comparison context.
  if (is.null(enrollment_payload)) {
    enrollment_payload <- assemble_course_enrollment_payload(
      students, courses, opt
    )
  }
  course_data[["cl_enrls"]] <- enrollment_payload[["classlist"]]
  course_data[["selected_cl_enrls"]] <- enrollment_payload[["selected_classlist"]]

  ####################
  # run LOOKOUT functions to see where students are coming and going from
  # Use caching to avoid expensive recomputation.
  # Skipped when skip_neighbors = TRUE (Shiny lazy-loads this on Other Courses tab click).
  if (!skip_neighbors) {
    use_cache <- is.null(opt[["skip_cache"]]) || !opt[["skip_cache"]]
    campus_scope <- opt[["course_campus"]] %||% opt[["campus"]] %||% NULL
    # The term-before and term-after courses are read off cedar_course_flows
    # (every next-term pair, counted by the transform to the longitudinal
    # edge); only the same-term courses are counted from the class list.
    course_flows <- data_objects[["cedar_course_flows"]]
    if (is.null(course_flows)) {
      stop("[course_report.R] cedar_course_flows dataset is NULL in data_objects\n",
           "  Found data_objects keys: ", paste(names(data_objects), collapse = ", "))
    }
    require_course_flows(course_flows, "get_course_data")
    neighbor_students <- students
    neighbor_courses <- courses

    if (!is.null(campus_scope) && length(campus_scope) > 0) {
      neighbor_students <- neighbor_students %>% dplyr::filter(campus %in% .env$campus_scope)
      neighbor_courses <- neighbor_courses %>% dplyr::filter(campus %in% .env$campus_scope)
    }
    # The renames in the frame are an input to a result read by course, so
    # they are in the key: a newly confirmed code_history row is a miss. So is
    # the flows' edge: a newly settled term adds pairs.
    cache_scope <- list(
      course_campus = campus_scope,
      code_renames = course_code_renames(neighbor_students),
      enrolled_edge = attr(course_flows, "enrolled_edge", exact = TRUE)
    )

    if (use_cache) {
      course_neighbors_cache <- load_course_neighbors_cache(
        opt[["course"]], neighbor_students, neighbor_courses, cache_scope)

      if (!is.null(course_neighbors_cache)) {
        message("[course_report.R] Cache hit: course-neighbors for ", opt[["course"]])
        course_data[["where_from"]] <- course_neighbors_cache$where_from
        course_data[["where_to"]] <- course_neighbors_cache$where_to
        course_data[["where_at"]] <- course_neighbors_cache$where_at
      } else {
        message("[course_report.R] Cache miss: computing course-neighbors for ", opt[["course"]])
        course_data[["where_from"]] <- get_course_feeders(course_flows, myopt)
        course_data[["where_to"]] <- get_course_destinations(course_flows, myopt)
        course_data[["where_at"]] <- get_concurrent_courses(neighbor_students, myopt)

        course_neighbors_data <- list(
          where_from = course_data[["where_from"]],
          where_to = course_data[["where_to"]],
          where_at = course_data[["where_at"]]
        )
        save_course_neighbors_cache(
          opt[["course"]], course_neighbors_data, neighbor_students, neighbor_courses, cache_scope)
      }
    } else {
      cedar_debug("[course_report.R] Cache disabled — computing fresh course-neighbors.")
      course_data[["where_from"]] <- get_course_feeders(course_flows, myopt)
      course_data[["where_to"]] <- get_course_destinations(course_flows, myopt)
      course_data[["where_at"]] <- get_concurrent_courses(neighbor_students, myopt)
    }
  } else {
    cedar_debug("[course_report.R] Skipping course-neighbors (lazy-loaded on tab click).")
  }


  ###################
  # get DEMOGRAPHICS data (and pivot to wide for report display)
  ####################
  myopt[["registration_status_code"]] <- STATUS_REGISTERED

  # demographics by classification
  myopt[["group_cols"]] <- c("campus", "college", "term", "term_type", "student_classification", "subject_course", "level")
  demo_by_class_raw <- get_course_demographics(filtered_students, student_terms, course_terms, myopt)
  cedar_debug("[course_report.R] demo_by_class: ", nrow(demo_by_class_raw), " rows")

  demo_by_class_for_plot <- demo_by_class_raw

  demo_by_class_table <- demo_by_class_for_plot %>%
    pivot_wider(names_from = term, values_from = term_pct, values_fill = 0)

  course_data[["rollcall_by_class"]] <- demo_by_class_table
  course_data[["rollcall_by_class_plot_data"]] <- demo_by_class_for_plot


  # demographics by major
  myopt[["group_cols"]] <- c("campus", "college", "term", "term_type", "major_code", "subject_course", "level")
  demo_by_major_raw <- get_course_demographics(filtered_students, student_terms, course_terms, myopt)
  cedar_debug("[course_report.R] demo_by_major: ", nrow(demo_by_major_raw), " rows")

  demo_by_major_for_plot <- demo_by_major_raw

  demo_by_major_table <- demo_by_major_for_plot %>%
    pivot_wider(names_from = term, values_from = term_pct, values_fill = 0)

  course_data[["rollcall_by_major"]] <- demo_by_major_table
  course_data[["rollcall_by_major_plot_data"]] <- demo_by_major_for_plot

  return(course_data)
}


# ---- Course Overview assembly ----------------------------------------------

prepare_course_lifecycle_history <- function(cl_enrls) {
  # A course can have active sections and no class-list rows at all. Its
  # history is empty but keeps its columns, so the overview still shows the
  # sections and leaves enrollment blank instead of failing on a missing column.
  if (is.null(cl_enrls) || nrow(cl_enrls) == 0) {
    return(tibble::tibble(
      campus = character(), college = character(), term = integer(),
      term_type = character(), subject_course = character(),
      first_day_enrl = integer(), current_enrl = integer(),
      census_enrl = numeric(), early_drops = integer(), late_drops = integer(),
      waitlisted = integer(), all_drops = integer(), classlist_total = integer()
    ))
  }
  cedar_require_campus(cl_enrls, "prepare_course_lifecycle_history")
  if (!"first_day_enrl" %in% names(cl_enrls)) {
    stop("[course-report.R] prepare_course_lifecycle_history() needs first_day_enrl; ",
         "attach it with add_first_day_enrl()")
  }

  cl_enrls %>%
    add_census_enrl() %>%
    dplyr::ungroup() %>%
    dplyr::mutate(
      term = suppressWarnings(as.integer(as.character(term))),
      term_type = vapply(term, get_term_type, character(1)),
      current_enrl = registered,
      classlist_total = cl_total
    ) %>%
    dplyr::select(
      campus, college, term, term_type, subject_course,
      first_day_enrl, current_enrl, census_enrl, early_drops = dr_early,
      late_drops = dr_late, waitlisted = wl_all,
      all_drops = dr_all, classlist_total
    ) %>%
    dplyr::arrange(campus, term)
}


assemble_course_overview <- function(sections, cl_enrls, opt,
                                     crosslist_cl_enrls = NULL,
                                     listing_cl_enrls = NULL,
                                     listing_overlap = NULL) {
  selected_lifecycle <- prepare_course_lifecycle_history(cl_enrls)
  family_lifecycle <- if (!is.null(crosslist_cl_enrls) &&
                          nrow(crosslist_cl_enrls) > 0) {
    prepare_course_lifecycle_history(crosslist_cl_enrls)
  } else {
    selected_lifecycle
  }

  selected_counts <- selected_lifecycle %>%
    dplyr::select(
      campus, term, term_type, subject_course,
      selected_current_enrl = current_enrl,
      selected_census_enrl = census_enrl
    )
  # A family term with no rows under the selected code is a measured zero:
  # every student in that offering registered under a partner listing.
  lifecycle <- family_lifecycle %>%
    dplyr::left_join(
      selected_counts,
      by = c("campus", "term", "term_type", "subject_course")
    ) %>%
    dplyr::mutate(
      selected_current_enrl = dplyr::coalesce(selected_current_enrl, 0L),
      selected_census_enrl = dplyr::coalesce(selected_census_enrl, 0)
    )

  # Each code's own count, so a crosslisted total can be read against the
  # listings it combines. Without a family, the selected code is the only one.
  listings <- if (!is.null(listing_cl_enrls) && nrow(listing_cl_enrls) > 0) {
    prepare_course_lifecycle_history(listing_cl_enrls)
  } else {
    selected_lifecycle
  }

  overlap <- if (!is.null(listing_overlap) && nrow(listing_overlap) > 0) {
    listing_overlap %>%
      dplyr::mutate(
        term = as.integer(term),
        term_type = vapply(term, get_term_type, character(1))
      )
  } else {
    tibble::tibble(
      campus = character(), term = integer(), term_type = character(),
      kind = character(), from_code = character(), to_code = character(),
      students = integer()
    )
  }

  list(
    lifecycle = lifecycle,
    sections = get_course_section_history(sections, opt),
    listings = listings %>%
      dplyr::select(
        campus, term, term_type, subject_course, first_day_enrl,
        census_enrl, current_enrl, early_drops, late_drops, waitlisted
      ),
    overlap = overlap
  )
}


#' Assemble the shared Course Dynamics enrollment payload
#'
#' Resolves the selected course's active crosslist family once, calculates its
#' class-list lifecycle through the standard enrollment branch, and supplies
#' that same family series to Overview's enrollment and drops charts.
#' Each listing's own counts are retained only for labeled comparison in the
#' Overview snapshot and the enrollment-history hover.
#'
#' @param students `cedar_registrations`.
#' @param sections `cedar_sections`.
#' @param opt Course Dynamics options including `course`.
#' @return A list containing `overview`, crosslist-family `classlist`, and
#'   `selected_classlist` comparison data.
assemble_course_enrollment_payload <- function(students, sections, opt) {
  classlist <- get_course_crosslist_classlist_enrl(students, sections, opt)
  list(
    overview = assemble_course_overview(
      sections, classlist$selected, opt,
      crosslist_cl_enrls = classlist$family,
      listing_cl_enrls = classlist$listings,
      listing_overlap = classlist$overlap
    ),
    classlist = classlist$family,
    selected_classlist = classlist$selected
  )
}


filter_course_overview <- function(overview, campuses = NULL, term_type = NULL) {
  filter_one <- function(data, source_name) {
    if (is.null(data) || nrow(data) == 0) return(data)
    data <- cedar_filter_campus(data, campuses, paste0("filter_course_overview$", source_name))
    selected_types <- setdiff(term_type %||% character(0), "all")
    if (length(selected_types) > 0) {
      data <- data[data$term_type %in% selected_types, , drop = FALSE]
    }
    data
  }

  list(
    lifecycle = filter_one(overview$lifecycle, "lifecycle"),
    sections = filter_one(overview$sections, "sections"),
    listings = filter_one(overview$listings, "listings"),
    overlap = filter_one(overview$overlap, "overlap")
  )
}


course_overview_term_types <- function(overview) {
  types <- unique(c(
    overview$lifecycle$term_type %||% character(0),
    overview$sections$term_type %||% character(0)
  ))
  intersect(c("fall", "spring", "summer"), types[!is.na(types)])
}


default_course_overview_term_type <- function(overview, current_term = NULL) {
  available <- course_overview_term_types(overview)
  if (length(available) == 0) return(NULL)

  current_type <- if (!is.null(current_term) && length(current_term) > 0) {
    get_term_type(current_term[[1]])
  } else {
    NULL
  }
  if (!is.null(current_type) && current_type %in% available) return(current_type)

  terms <- c(
    overview$lifecycle$term %||% integer(0),
    overview$sections$term %||% integer(0)
  )
  terms <- suppressWarnings(as.integer(as.character(terms)))
  terms <- terms[!is.na(terms)]
  if (length(terms) == 0) return(available[[1]])

  latest_type <- get_term_type(max(terms))
  if (latest_type %in% available) latest_type else available[[1]]
}


#' Join one campus-term row of every Overview measure
#'
#' @param overview Overview payload from `assemble_course_overview()`.
#' @param campuses,term_type Optional scope filters.
#' @return One row per campus, term, and course with the snapshot's lifecycle
#'   and section measures; a term missing from either source carries NA for
#'   its measures. Stops if either source holds a key twice, since joining or
#'   reading such a key would double a measure or silently keep one row.
course_overview_history <- function(overview, campuses = NULL, term_type = NULL) {
  scoped <- filter_course_overview(overview, campuses, term_type)
  keys <- c("campus", "term", "term_type", "subject_course")
  lifecycle_cols <- c(
    keys, "first_day_enrl", "census_enrl", "current_enrl",
    "early_drops", "late_drops", "waitlisted"
  )
  section_cols <- c(keys, "sections", "avg_section_size")
  lifecycle <- scoped$lifecycle
  sections <- scoped$sections
  if (nrow(lifecycle) == 0 && nrow(sections) == 0) return(tibble::tibble())
  missing <- c(
    if (nrow(lifecycle) > 0) setdiff(lifecycle_cols, names(lifecycle)),
    if (nrow(sections) > 0) setdiff(section_cols, names(sections))
  )
  if (length(missing) > 0) {
    stop("[course-report.R] course_overview_history() needs column(s): ",
         paste(missing, collapse = ", "))
  }
  for (source in c("lifecycle", "sections")) {
    data <- get(source)
    if (nrow(data) > 0 && anyDuplicated(data[, keys]) > 0) {
      stop("[course-report.R] course_overview_history(): overview$", source,
           " has more than one row per campus, term, and course")
    }
  }
  if (nrow(lifecycle) == 0) lifecycle <- NULL else lifecycle <- lifecycle[, lifecycle_cols]
  if (nrow(sections) == 0) sections <- NULL else sections <- sections[, section_cols]
  if (is.null(lifecycle)) return(dplyr::arrange(sections, campus, term))
  if (is.null(sections)) return(dplyr::arrange(lifecycle, campus, term))

  dplyr::full_join(lifecycle, sections, by = keys, relationship = "one-to-one") %>%
    dplyr::arrange(campus, term)
}


# The measures in the Overview snapshot, in display order. `split` measures are
# counted per listing; section measures are not, because a shared section is
# one room with one count.
COURSE_SNAPSHOT_MEASURES <- tibble::tribble(
  ~group,       ~key,               ~label,            ~digits, ~split, ~settles,
  "Enrollment", "first_day_enrl",   "First day",       0L,      TRUE,   FALSE,
  "Enrollment", "census_enrl",      "Census",          0L,      TRUE,   FALSE,
  "Enrollment", "current_enrl",     "Final",           0L,      TRUE,   TRUE,
  "Churn",      "early_drops",      "Early drops",     0L,      TRUE,   FALSE,
  "Churn",      "late_drops",       "Late drops",      0L,      TRUE,   TRUE,
  "Churn",      "waitlisted",       "Waitlisted",      0L,      TRUE,   FALSE,
  "Sections",   "sections",         "Active sections", 0L,      FALSE,  FALSE,
  "Sections",   "avg_section_size", "Average size",    1L,      FALSE,  FALSE
)


#' Prepare the Course Overview snapshot table for each campus
#'
#' One table per delivery campus: the latest term in the selected term type
#' beside the same term in up to `n_prior` earlier years. When that term was
#' crosslisted, its column splits into All listings and each code's own count,
#' selected code first. Earlier years stay totals and carry their split as hover
#' text. A footnote names students listed under more than one code, since their
#' rows make the code columns add up to more than All. Measures that keep
#' moving until a term ends say "so far" while it is in progress.
#'
#' This is the display adapter, so values arrive formatted.
#'
#' @param overview Overview payload from `assemble_course_overview()`.
#' @param selected_course The course code the report was run for.
#' @param campuses,term_type Optional scope filters.
#' @param in_progress_terms Term codes after the grade edge.
#' @param n_prior Earlier same-season years to show.
#' @return A list of table specs for `cedar_snapshot_table()`, one per campus.
prepare_course_snapshot_tables <- function(overview, selected_course,
                                           campuses = NULL, term_type = NULL,
                                           in_progress_terms = NULL,
                                           n_prior = 3L) {
  history <- course_overview_history(overview, campuses, term_type)
  if (nrow(history) == 0) return(list())
  scoped <- filter_course_overview(overview, campuses, term_type)
  lapply(sort(unique(history$campus)), function(campus_code) {
    course_snapshot_table_spec(
      history[history$campus == campus_code, , drop = FALSE],
      listings = scoped$listings[scoped$listings$campus == campus_code, , drop = FALSE],
      overlap = scoped$overlap[scoped$overlap$campus == campus_code, , drop = FALSE],
      campus_code = campus_code,
      selected_course = selected_course,
      in_progress_terms = in_progress_terms,
      n_prior = n_prior
    )
  })
}


course_snapshot_table_spec <- function(history, listings, overlap, campus_code,
                                       selected_course, in_progress_terms,
                                       n_prior) {
  current <- max(history$term, na.rm = TRUE)
  prior_terms <- current - 100L * seq_len(n_prior)
  in_progress <- current %in% in_progress_terms

  fmt <- function(x, digits) {
    if (length(x) == 0 || is.na(x)) return("\u2014")
    formatC(x, format = "f", digits = digits, big.mark = ",")
  }
  value_at <- function(term, key) {
    row <- history[history$term == term, , drop = FALSE]
    if (nrow(row) == 0) NA_real_ else row[[key]][[1]]
  }
  # The selected code's sections define the family, so a code with no rows in
  # a term it was offered is a measured zero.
  listing_codes <- function(term) {
    codes <- unique(listings$subject_course[listings$term == term])
    if (length(setdiff(codes, selected_course)) == 0) return(character(0))
    c(selected_course, sort(setdiff(codes, selected_course)))
  }
  listing_value <- function(term, code, key) {
    rows <- listings[listings$term == term & listings$subject_course == code, , drop = FALSE]
    if (nrow(rows) == 0) 0 else sum(rows[[key]])
  }
  listing_title <- function(term, key, digits) {
    codes <- listing_codes(term)
    if (length(codes) == 0) return(NA_character_)
    paste(
      paste(codes, vapply(codes, function(code) fmt(listing_value(term, code, key), digits), "")),
      collapse = " \u00b7 "
    )
  }

  codes <- listing_codes(current)
  rows <- lapply(seq_len(nrow(COURSE_SNAPSHOT_MEASURES)), function(i) {
    m <- COURSE_SNAPSHOT_MEASURES[i, ]
    split_here <- length(codes) > 0 && m$split
    list(
      group = m$group,
      label = paste0(m$label, if (in_progress && m$settles) " (so far)" else ""),
      current = c(
        fmt(value_at(current, m$key), m$digits),
        if (split_here) {
          vapply(codes, function(code) fmt(listing_value(current, code, m$key), m$digits),
                 "", USE.NAMES = FALSE)
        }
      ),
      span_listings = length(codes) > 0 && !m$split,
      prior = vapply(prior_terms, function(term) fmt(value_at(term, m$key), m$digits), ""),
      prior_titles = vapply(prior_terms, function(term) {
        if (m$split) listing_title(term, m$key, m$digits) else NA_character_
      }, "")
    )
  })

  list(
    caption = paste(selected_course, "\u00b7", campus_code),
    current_label = paste0(fmt_term(current), if (in_progress) " \u00b7 in progress" else ""),
    sub_labels = if (length(codes) > 0) c("All", codes) else NULL,
    prior_labels = fmt_term(prior_terms),
    rows = rows,
    footnote = if (length(codes) > 0) {
      course_listing_overlap_note(overlap[overlap$term == current, , drop = FALSE], length(codes))
    }
  )
}


#' Explain why listing counts add up to more than All
#'
#' @param overlap `summarize_listing_overlap()` rows for one campus and term.
#' @param n_codes Number of codes in the family that term.
#' @return A sentence, or NULL when no student is listed under two codes.
course_listing_overlap_note <- function(overlap, n_codes) {
  total <- sum(overlap$students)
  if (total == 0) return(NULL)
  where <- if (n_codes == 2) "both codes" else "more than one code"
  both <- if (n_codes == 2) "both" else "more than one"
  parts <- character(0)
  moved <- overlap[overlap$kind == "moved", , drop = FALSE]
  for (i in seq_len(nrow(moved))) {
    parts <- c(parts, paste0(moved$students[[i]], " moved from ", moved$from_code[[i]],
                             " to ", moved$to_code[[i]]))
  }
  n_of <- function(kind) sum(overlap$students[overlap$kind == kind])
  if (n_of("enrolled_both") > 0) {
    parts <- c(parts, paste0(n_of("enrolled_both"),
                             if (n_of("enrolled_both") == 1) " is" else " are",
                             " enrolled under ", both))
  }
  if (n_of("dropped_both") > 0) parts <- c(parts, paste0(n_of("dropped_both"), " dropped ", both))
  if (n_of("other") > 0) {
    parts <- c(parts, paste0(n_of("other"), " dropped or waitlisted under ", both))
  }
  joined <- if (length(parts) <= 2) {
    paste(parts, collapse = " and ")
  } else {
    paste0(paste(parts[-length(parts)], collapse = ", "), ", and ", parts[[length(parts)]])
  }
  paste0(
    total, if (total == 1) " student is" else " students are",
    " listed under ", where, ": ", joined, ". ",
    "All counts each student once, so the code columns can add up to more than All."
  )
}


#' Say which other codes the course has been listed under
#'
#' Reads `listed_as` off the overview's section history: the schedule's code
#' for the course in each campus-term, beside the `course_id` the report is
#' keyed on. Names every former code with the terms it covered, so a reader
#' knows the SOC 371 years are in SOCI 371's charts and why.
#'
#' @param overview Overview payload from `assemble_course_overview()`.
#' @param course_code The course's id, the code the report is named by.
#' @param selected_code The code that was picked, when it differs.
#' @return One or two sentences, or NULL when the course has carried one code.
course_former_codes_note <- function(overview, course_code, selected_code = NULL) {
  sections <- overview$sections
  spans <- character(0)
  former <- tibble::tibble(listed_as = character(), term = integer())
  if (!is.null(sections) && nrow(sections) > 0 && "listed_as" %in% names(sections)) {
    former <- sections %>%
      dplyr::filter(!is.na(listed_as), nzchar(listed_as)) %>%
      tidyr::separate_rows(listed_as, sep = " / ") %>%
      dplyr::filter(listed_as != .env$course_code)
  }
  if (nrow(former) > 0) {
    former <- former %>%
      dplyr::group_by(listed_as) %>%
      dplyr::summarize(first = min(term), last = max(term), .groups = "drop") %>%
      dplyr::arrange(first)
    spans <- paste0(
      former$listed_as, " (",
      ifelse(former$first == former$last, fmt_term(former$first),
             paste(fmt_term(former$first), "to", fmt_term(former$last))),
      ")"
    )
  }
  picked <- if (!is.null(selected_code) && !identical(selected_code, course_code)) {
    paste0(selected_code, " is now ", course_code, ". ")
  } else {
    ""
  }
  if (length(spans) == 0 && !nzchar(picked)) return(NULL)
  listed <- if (length(spans) > 0) {
    paste0("Also listed as ", paste(spans, collapse = ", "),
           ": every term under a former code is counted here as ", course_code, ".")
  } else {
    ""
  }
  paste0(picked, listed)
}


build_course_overview_metric_plot <- function(overview, source, metric, y_label,
                                              term_type = NULL, campuses = NULL) {
  source <- match.arg(source, c("lifecycle", "sections"))
  scoped <- filter_course_overview(overview, campuses, term_type)[[source]]
  if (is.null(scoped) || nrow(scoped) == 0 || !metric %in% names(scoped)) return(NULL)

  plot_data <- scoped %>%
    dplyr::filter(!is.na(.data[[metric]])) %>%
    dplyr::mutate(term_label = term_axis_factor(term)) %>%
    dplyr::arrange(campus, term)
  if (nrow(plot_data) == 0) return(NULL)

  plotly::plot_ly(
    plot_data,
    x = ~term_label,
    y = stats::as.formula(paste0("~", metric)),
    color = ~campus,
    split = ~campus,
    colors = cedar_plotly_palette(plot_data$campus),
    type = "scatter",
    mode = "lines+markers",
    line = list(width = 3),
    marker = list(size = 7),
    customdata = ~campus,
    hovertemplate = paste0(
      "Term: %{x}<br>Campus: %{customdata}<br>",
      y_label, ": %{y:,.1f}<extra></extra>"
    )
  ) %>%
    plotly::layout(
      xaxis = list(title = "", tickangle = -45),
      yaxis = list(title = y_label),
      legend = list(title = list(text = "Campus"), orientation = "h", x = 0, y = 1.12),
      margin = list(t = 52, b = 70),
      paper_bgcolor = "rgba(0,0,0,0)",
      plot_bgcolor = "rgba(0,0,0,0)"
    )
}


#' Plot first-day, census, and final enrollment for each campus over time
#'
#' Three points in each term's life, one line style each and the same colour
#' per campus: first day (dotted), census (solid), final (dashed). First day is
#' a gap, not a zero, wherever it cannot be reconstructed, and absent when no
#' term in scope has it. For a term still in
#' progress the final line is current registration, so those terms are shaded
#' and labelled.
#'
#' @param lifecycle Lifecycle rows from `prepare_course_lifecycle_history()`.
#' @param term_type,campuses Optional scope filters.
#' @param in_progress_terms Term codes after the grade edge
#'   (`cedar_in_progress_terms()$term`).
build_course_enrollment_history_plot <- function(lifecycle, term_type = NULL,
                                                  campuses = NULL,
                                                  in_progress_terms = NULL) {
  if (is.null(lifecycle) || nrow(lifecycle) == 0) return(NULL)
  missing <- setdiff(c("first_day_enrl", "census_enrl", "current_enrl"), names(lifecycle))
  if (length(missing) > 0) {
    stop("[course-report.R] build_course_enrollment_history_plot() needs column(s): ",
         paste(missing, collapse = ", "))
  }
  data <- cedar_filter_campus(
    lifecycle, campuses, "build_course_enrollment_history_plot"
  )
  if (!is.null(term_type) && length(term_type) > 0) {
    data <- data[data$term_type %in% term_type, , drop = FALSE]
  }
  if (nrow(data) == 0) return(NULL)

  data <- data %>%
    dplyr::mutate(term_label = term_axis_factor(term)) %>%
    dplyr::arrange(campus, term)
  campus_colors <- cedar_plotly_palette(data$campus)
  measures <- list(
    list(col = "first_day_enrl", label = "First day", dash = "dot", symbol = "diamond"),
    list(col = "census_enrl", label = "Census", dash = "solid", symbol = "circle"),
    list(col = "current_enrl", label = "Final", dash = "dash", symbol = "square")
  )
  plot <- plotly::plot_ly()

  for (campus_code in unique(data$campus)) {
    campus_data <- data[data$campus == campus_code, , drop = FALSE]
    in_progress <- campus_data$term %in% in_progress_terms
    # When a term combines crosslisted codes, name the selected code's own
    # share so the history never leaves the combined figure unexplained.
    listing_only <- if ("selected_current_enrl" %in% names(campus_data)) {
      combined <- campus_data$selected_current_enrl != campus_data$current_enrl |
        campus_data$selected_census_enrl != campus_data$census_enrl
      ifelse(
        combined %in% TRUE,
        paste0(
          "<br>All listings combined; ", campus_data$subject_course, " alone: ",
          campus_data$selected_census_enrl, " census, ",
          campus_data$selected_current_enrl, " final"
        ),
        ""
      )
    } else {
      ""
    }
    hover <- paste0(
      "Campus: ", campus_data$campus,
      "<br>First day: ", ifelse(
        is.na(campus_data$first_day_enrl),
        "\u2014 (not reconstructable for this term)",
        campus_data$first_day_enrl
      ),
      "<br>Census: ", campus_data$census_enrl,
      "<br>Final: ", campus_data$current_enrl,
      ifelse(in_progress, " (term in progress: current registration)", ""),
      listing_only,
      "<br>Early drops: ", campus_data$early_drops,
      "<br>Late drops: ", campus_data$late_drops,
      "<br>Waitlisted: ", campus_data$waitlisted
    )
    color <- unname(campus_colors[[campus_code]])

    for (measure in measures) {
      # A line with no values in scope is left out: plotly turns an all-NA
      # trace into a nameless categorical one that corrupts the y axis. The
      # hover on the other lines still says why first day is missing.
      if (all(is.na(campus_data[[measure$col]]))) next
      plot <- plot %>%
        plotly::add_trace(
          data = campus_data,
          x = ~term_label,
          y = campus_data[[measure$col]],
          type = "scatter",
          mode = "lines+markers",
          name = paste(campus_code, "\u00b7", measure$label),
          legendgroup = campus_code,
          line = list(color = color, width = 3, dash = measure$dash),
          marker = list(color = color, size = 7, symbol = measure$symbol),
          customdata = hover,
          hovertemplate = paste0(
            "Term: %{x}<br>", measure$label, ": %{y}<br>%{customdata}<extra></extra>"
          )
        )
    }
  }

  plot %>%
    plotly::layout(
      xaxis = list(title = "", tickangle = -45),
      yaxis = list(title = "Students"),
      legend = list(
        title = list(text = "Campus \u00b7 point in term"),
        orientation = "h", x = 0, y = 1.12,
        xanchor = "left", yanchor = "bottom"
      ),
      margin = list(t = 52, b = 70),
      paper_bgcolor = "rgba(0,0,0,0)",
      plot_bgcolor = "rgba(0,0,0,0)"
    ) %>%
    mark_plotly_terms(as.character(term_code_to_axis_label(in_progress_terms)))
}


build_course_drop_plot <- function(lifecycle, campuses = NULL) {
  if (is.null(lifecycle) || nrow(lifecycle) == 0) return(NULL)
  data <- cedar_filter_campus(lifecycle, campuses, "build_course_drop_plot")
  if (nrow(data) == 0) return(NULL)

  plot_data <- dplyr::bind_rows(
    data %>%
      dplyr::transmute(
        term, campus, drop_type = "Early drops", count = early_drops,
        current_enrl, census_enrl
      ),
    data %>%
      dplyr::transmute(
        term, campus, drop_type = "Late drops", count = late_drops,
        current_enrl, census_enrl
      )
  ) %>%
    dplyr::mutate(
      term_campus = paste(term_code_to_axis_label(term), campus, sep = " / "),
      term_campus = factor(
        term_campus,
        levels = unique(term_campus[order(term, campus)])
      )
    )

  plotly::plot_ly(
    plot_data,
    x = ~term_campus,
    y = ~count,
    color = ~drop_type,
    colors = c("Early drops" = "#486f84", "Late drops" = "#b06b2f"),
    type = "bar",
    customdata = ~paste0(
      "Campus: ", campus,
      "<br>Current enrollment: ", current_enrl,
      "<br>Census enrollment: ", census_enrl
    ),
    hovertemplate = paste0(
      "Term / campus: %{x}<br>%{fullData.name}: %{y}",
      "<br>%{customdata}<extra></extra>"
    )
  ) %>%
    plotly::layout(
      barmode = "group",
      xaxis = list(title = "", tickangle = -45),
      yaxis = list(title = "Students"),
      legend = list(orientation = "h", x = 0, y = 1.12),
      margin = list(t = 52, b = 80),
      paper_bgcolor = "rgba(0,0,0,0)",
      plot_bgcolor = "rgba(0,0,0,0)"
    )
}


# The regular terms on Coming Back reads its students' return at, by their
# result in the course (get_course_persistence()'s `semesters`); At a Glance
# shows each.
COURSE_PERSISTENCE_SEMESTERS <- 1:3

# Coming Back's chart: each outcome's return `semesters_later` regular terms
# on, one bar an outcome (and campus). NULL when there is nothing to draw.
build_course_persistence_plot <- function(persistence, semesters_later = 1L) {
  required <- c(
    "campus", "outcome", "semesters_later", "n_students", "n_returned", "pct_returned"
  )
  if (is.null(persistence) || nrow(persistence) == 0 ||
      !all(required %in% names(persistence))) {
    return(NULL)
  }
  persistence <- persistence[persistence$semesters_later == semesters_later, , drop = FALSE]
  when <- if (semesters_later == 1L) "the next semester" else paste(semesters_later, "semesters later")

  outcome_order <- c("early drop", "late drop", "fail", "pass")
  outcome_colors <- c(
    "early drop" = unname(CEDAR_COLORS["blue"]),
    "late drop" = unname(CEDAR_COLORS["amber"]),
    "fail" = unname(CEDAR_COLORS["red"]),
    "pass" = unname(CEDAR_COLORS["green"])
  )
  multiple_campuses <- dplyr::n_distinct(persistence$campus) > 1L

  plot_data <- persistence %>%
    dplyr::filter(
      !is.na(campus), !is.na(outcome), !is.na(pct_returned),
      outcome %in% outcome_order
    ) %>%
    dplyr::mutate(
      outcome = as.character(outcome),
      outcome_rank = match(outcome, outcome_order),
      outcome_label = tools::toTitleCase(outcome)
    ) %>%
    dplyr::arrange(campus, outcome_rank) %>%
    dplyr::mutate(
      bar_label = if (multiple_campuses) {
        paste0(campus, " · ", outcome_label)
      } else {
        outcome_label
      },
      bar_label = factor(bar_label, levels = rev(unique(bar_label))),
      pct_label = paste0(round(100 * pct_returned, 1), "%"),
      bar_color = unname(outcome_colors[outcome]),
      hover_text = paste0(
        "Campus: ", campus,
        "<br>Outcome: ", outcome_label,
        "<br>Came back ", when, ": ", n_returned, " of ", n_students, " (", pct_label, ")"
      )
    )

  if (nrow(plot_data) == 0) return(NULL)

  plotly::plot_ly(
    plot_data,
    x = ~pct_returned,
    y = ~bar_label,
    type = "bar",
    orientation = "h",
    marker = list(color = ~bar_color, line = list(width = 0)),
    text = ~pct_label,
    textposition = "outside",
    cliponaxis = FALSE,
    hovertext = ~hover_text,
    hoverinfo = "text",
    showlegend = FALSE
  ) %>%
    plotly::layout(
      bargap = 0.28,
      xaxis = list(
        title = paste0("Came back ", when),
        tickformat = ".0%",
        tickvals = seq(0, 1, by = 0.2),
        range = c(0, 1.08),
        showgrid = TRUE,
        gridcolor = "#E8E3DA",
        zeroline = FALSE
      ),
      yaxis = list(title = "", automargin = TRUE),
      margin = list(l = 105, r = 48, t = 10, b = 45),
      font = list(color = unname(CEDAR_COLORS["text"])),
      paper_bgcolor = "rgba(0,0,0,0)",
      plot_bgcolor = "#FFFFFF"
    )
}


# ── Coming Back, group by group ──────────────────────────────────────────────

# A group's passers, or its students who did not pass, need this many for
# their return rate to show.
COURSE_PERSISTENCE_GROUP_MIN_N <- 10L

# The ways Coming Back sets a course's students side by side: each a split of
# student_term_group() (`STUDENT_TERM_SPLITS`), with the name its switch
# shows and the heading of its table's group column. The first is what the
# section opens on.
COURSE_PERSISTENCE_SPLITS <- list(
  classification = list(label = "Classification", column = "When the term began"),
  first_term     = list(label = "First term here or continuing", column = "When the term began"),
  arrival        = list(label = "How they arrived", column = "How they arrived"))

#' Coming Back's groups side by side: who passed and who did not, and who came back
#'
#' One row a campus and group, from get_course_persistence() run with a
#' `split` and `min_n = 1`: its students who passed and who did not pass
#' (failed or withdrew late; an early drop is neither and is counted apart),
#' how many of each came back `semesters_later` regular terms on, and the
#' difference between the two rates in percentage points. A rate needs `min_n`
#' students and the difference needs both rates. Under the guard a group
#' keeps how many students it has, and neither how many came back nor a rate.
#'
#' @param persistence get_course_persistence() rows with `group`.
#' @param semesters_later The regular terms on to read.
#' @param min_n Students a rate needs (default
#'   `COURSE_PERSISTENCE_GROUP_MIN_N`).
#' @return Tibble: `campus`, `group` (a factor, in the page's order),
#'   `n_passed`, `passed_back`, `passed_rate`, `n_not_passed`,
#'   `not_passed_back`, `not_passed_rate` (rates are proportions; they and
#'   the two `_back` counts are NA under the guard), `gap_pts` (passed less
#'   did not pass), `n_early_drop`; sorted
#'   by campus and group. No rows when no group reaches that term.
course_persistence_by_group <- function(persistence, semesters_later = 1L,
                                        min_n = COURSE_PERSISTENCE_GROUP_MIN_N) {
  required <- c("campus", "group", "outcome", "semesters_later", "n_students", "n_returned")
  missing <- setdiff(required, names(persistence))
  if (length(missing) > 0L) {
    stop("[course-report.R] course_persistence_by_group(): persistence lacks ", paste(missing, collapse = ", "),
         "; run get_course_persistence() with opt$split.", call. = FALSE)
  }
  not_passed <- c("fail", "late drop")
  persistence %>%
    dplyr::filter(semesters_later == .env$semesters_later) %>%
    dplyr::group_by(campus, group) %>%
    dplyr::summarize(
      n_passed = sum(n_students[outcome == "pass"]), passed_back = sum(n_returned[outcome == "pass"]),
      n_not_passed = sum(n_students[outcome %in% not_passed]),
      not_passed_back = sum(n_returned[outcome %in% not_passed]),
      n_early_drop = sum(n_students[outcome == "early drop"]), .groups = "drop") %>%
    dplyr::mutate(
      passed_back = ifelse(n_passed >= min_n, passed_back, NA_integer_),
      not_passed_back = ifelse(n_not_passed >= min_n, not_passed_back, NA_integer_),
      passed_rate = passed_back / n_passed, not_passed_rate = not_passed_back / n_not_passed,
      gap_pts = 100 * (passed_rate - not_passed_rate)) %>%
    dplyr::arrange(campus, group) %>%
    dplyr::select(campus, group, n_passed, passed_back, passed_rate, n_not_passed, not_passed_back, not_passed_rate,
                  gap_pts, n_early_drop)
}

#' Coming Back's chart of groups: two bars a group, passed and did not pass
#'
#' Campus is a panel: one campus is one chart, several are panels side by
#' side (three to a row) that share the list of groups, so a group sits on
#' the same line in each.
#'
#' @param by_group course_persistence_by_group() rows.
#' @param semesters_later The regular terms on the rows read, for the axis.
#' @return A plotly figure, a pair of bars a group for every group with a
#'   rate to draw, each labelled with its rate and the students it is out of;
#'   NULL when no group has one.
build_course_persistence_group_plot <- function(by_group, semesters_later = 1L) {
  required <- c("campus", "group", "n_passed", "passed_back", "passed_rate", "n_not_passed", "not_passed_back",
                "not_passed_rate")
  missing <- setdiff(required, names(by_group))
  if (length(missing) > 0L) {
    stop("[course-report.R] build_course_persistence_group_plot(): by_group lacks ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  drawn <- by_group[!is.na(by_group$passed_rate) | !is.na(by_group$not_passed_rate), , drop = FALSE]
  if (nrow(drawn) == 0L) return(NULL)
  when <- if (semesters_later == 1L) "the next semester" else paste(semesters_later, "semesters later")
  groups <- course_persistence_groups_drawn(by_group)
  campuses <- unique(drawn$campus)
  several <- length(campuses) > 1L
  # A legend entry is shown once, on the first panel that draws the bar.
  first_with <- function(rate) campuses[campuses %in% drawn$campus[!is.na(drawn[[rate]])]][[1]]
  panel <- function(campus) {
    d <- drawn[drawn$campus == campus, , drop = FALSE]
    bar <- function(plot, rate, back, n, name, colour) {
      d <- d[!is.na(d[[rate]]), , drop = FALSE]
      if (nrow(d) == 0L) return(plot)
      pct <- sprintf("%.1f%%", 100 * d[[rate]])
      plotly::add_trace(
        plot, x = d[[rate]], y = as.character(d$group), type = "bar", orientation = "h", name = name,
        legendgroup = name, showlegend = identical(campus, first_with(rate)),
        marker = list(color = colour, line = list(width = 0)),
        text = paste0(pct, " of ", fmt_count(d[[n]])), textposition = "outside", cliponaxis = FALSE,
        hovertext = paste0(if (several) paste0(campus, " \u00b7 "), d$group, "<br>", name, ": ",
                           fmt_count(d[[back]]), " of ", fmt_count(d[[n]]), " came back ", when, " (", pct, ")"),
        hoverinfo = "text")
    }
    # Did not pass is added first: in a grouped horizontal bar the last trace
    # is drawn on top, so each group reads passed, then did not pass.
    plotly::plot_ly() %>%
      bar("not_passed_rate", "not_passed_back", "n_not_passed", "Did not pass", unname(CEDAR_COLORS["red"])) %>%
      bar("passed_rate", "passed_back", "n_passed", "Passed", unname(CEDAR_COLORS["green"])) %>%
      plotly::layout(
        xaxis = list(title = paste0("Came back ", when), tickformat = ".0%", tickvals = seq(0, 1, by = 0.25),
                     range = c(0, if (several) 1.4 else 1.22), showgrid = TRUE, zeroline = FALSE),
        yaxis = list(title = "", automargin = TRUE, categoryorder = "array", categoryarray = rev(groups)),
        annotations = if (several) list(list(
          text = paste0("<b>", campus, "</b>"), x = 0, y = 1, xref = "paper", yref = "paper", xanchor = "left",
          yanchor = "bottom", showarrow = FALSE)))
  }
  panels <- lapply(campuses, panel)
  figure <- if (!several) panels[[1]] else {
    plotly::subplot(panels, nrows = ceiling(length(panels) / COURSE_PERSISTENCE_GROUP_PANELS_A_ROW),
                    shareY = TRUE, titleX = TRUE, margin = c(0.02, 0.02, 0.1, 0.1))
  }
  plotly::layout(figure, barmode = "group", bargap = 0.3,
                 legend = list(orientation = "h", x = 1, xanchor = "right", y = 1.03, yanchor = "bottom",
                               traceorder = "reversed"),
                 margin = list(l = 105, r = 30, t = 40, b = 45))
}

# Campus panels to a row on the chart of groups, and the height the chart
# needs: a line a group in each row of panels.
COURSE_PERSISTENCE_GROUP_PANELS_A_ROW <- 3L

# The groups with a rate to draw on any campus, in the page's order.
course_persistence_groups_drawn <- function(by_group) {
  drawn <- by_group[!is.na(by_group$passed_rate) | !is.na(by_group$not_passed_rate), , drop = FALSE]
  if (is.factor(drawn$group)) levels(droplevels(drawn$group)) else unique(as.character(drawn$group))
}

#' The height, in pixels, build_course_persistence_group_plot() needs
#' @param by_group course_persistence_by_group() rows.
#' @return A whole number: a line a group for each row of campus panels.
course_persistence_group_plot_height <- function(by_group) {
  drawn <- by_group[!is.na(by_group$passed_rate) | !is.na(by_group$not_passed_rate), , drop = FALSE]
  panel_rows <- ceiling(dplyr::n_distinct(drawn$campus) / COURSE_PERSISTENCE_GROUP_PANELS_A_ROW)
  as.integer(max(240, panel_rows * (95 + 46 * length(course_persistence_groups_drawn(by_group)))))
}


# Build the Course Dynamics next-term retention benchmark chart. Campus is a
# panel, not a color or an implicit aggregation: every course line must be
# compared only with the department and college cohorts from the same campus.
# ── Coming Back: what a course's return is set against ───────────────────────

# A department line made mostly of the course's own students says little about
# the department: at this share of its students or more, the page says so.
COURSE_RETENTION_SELF_SHARE <- 0.5

#' The units a course's return is set against on Coming Back
#'
#' The department is the unit the mapping files give the course's rows
#' (attach_unit(): by subject, and where subjects.csv says so the section's
#' college and level), the one most of its registered rows on the campuses
#' carry; the college and the level are those rows' too. A course can be
#' credited to a unit that is no department: a college-wide unit (`kind`
#' "college" in units.csv), or a unit of one subject that is mostly this one
#' course. course_retention_unit_caveats() says which.
#'
#' @param students cedar_registrations, with `department`, `college` and
#'   `level` attached.
#' @param dims cedar_dims.
#' @param course The course id.
#' @param campus Campuses, or NULL for every campus.
#' @return A list: `department` (the unit code, NA when the course's rows
#'   carry none), `department_name`, `department_kind` (units.csv's `kind`),
#'   `college`, `college_name`, `level` ("lower", "upper", "grad" or NA),
#'   `level_label` ("lower-division", ...; NA), `n_rows` (the course's
#'   registered rows) and `n_rows_department` (those carrying the
#'   department).
course_retention_units <- function(students, dims, course, campus = NULL) {
  missing <- setdiff(c("subject_course", "campus", "registration_status_code", "department", "college", "level"),
                     names(students))
  if (length(missing) > 0L) {
    stop("[course-report.R] course_retention_units(): the class list lacks ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  validate_cedar_dims(dims)
  rows <- students %>%
    dplyr::filter(subject_course == .env$course, registration_status_code %in% STATUS_REGISTERED)
  if (!is.null(campus)) rows <- rows %>% dplyr::filter(campus %in% .env$campus)
  most <- function(x) {
    x <- x[!is.na(x) & nzchar(x)]
    if (length(x) == 0L) return(NA_character_)
    counts <- sort(table(x), decreasing = TRUE)
    names(counts)[[1]]
  }
  dept <- most(rows$department)
  unit <- dims$units[dims$units$unit_code %in% dept, , drop = FALSE]
  college <- most(rows$college[rows$department %in% dept])
  college_names <- college_code_names(dims)
  level <- most(rows$level[rows$department %in% dept])
  if (!is.na(level) && level == "unknown") level <- NA_character_
  list(
    department = dept,
    department_name = if (nrow(unit) > 0L) unit$unit_name[[1]] else NA_character_,
    department_kind = if (nrow(unit) > 0L) unit$kind[[1]] else NA_character_,
    college = college,
    college_name = if (!is.na(college) && college %in% names(college_names)) unname(college_names[[college]]) else college,
    level = level,
    level_label = if (is.na(level)) NA_character_
                  else unname(c(lower = "lower-division", upper = "upper-division", grad = "graduate")[level]),
    n_rows = nrow(rows),
    n_rows_department = sum(rows$department %in% dept)
  )
}

#' What a reader needs to know about the department line before reading it
#'
#' @param units course_retention_units() output.
#' @param diff_data compare_retention_to_benchmarks() output (its next-term
#'   rows give each benchmark's students beside the course's).
#' @param course The course as the page names it.
#' @return A tibble: `title` (the caveat, for a warning fold's title) and
#'   `text`. No rows when the department is a department and not mostly the
#'   course.
course_retention_unit_caveats <- function(units, diff_data, course) {
  out <- tibble::tibble(title = character(), text = character())
  if (is.na(units$department)) {
    return(tibble::add_row(out, title = "No department for this course",
      text = paste0(course, "'s subject has no confirmed unit in the mapping files, so there is no department line.")))
  }
  or_code <- function(name, code) if (is.na(name)) code else name
  name <- paste0(or_code(units$department_name, units$department), " (", units$department, ")")
  if (identical(units$department_kind, "college")) {
    out <- tibble::add_row(out, title = "Its department is a college-wide unit",
      text = paste0(course, " is credited to ", name, ": the courses ", or_code(units$college_name, units$college),
                    " teaches directly, with no department. The department line is those courses."))
  }
  dept <- if (is.null(diff_data) || nrow(diff_data) == 0L) NULL
          else diff_data[diff_data$benchmark == "Department" & diff_data$horizon_n == 1L, , drop = FALSE]
  if (!is.null(dept) && nrow(dept) > 0L) {
    share <- dept %>%
      dplyr::group_by(campus) %>%
      dplyr::summarize(share = sum(n_course) / sum(n_benchmark), .groups = "drop") %>%
      dplyr::filter(share >= COURSE_RETENTION_SELF_SHARE) %>%
      dplyr::arrange(dplyr::desc(share))
    if (nrow(share) > 0L) {
      where <- paste0(sprintf("%.0f%%", 100 * share$share), " (", share$campus, ")")
      out <- tibble::add_row(out, title = paste0(course, " is most of its department line"),
        text = paste0("Over the terms compared, ", course, "'s students are ", paste(where, collapse = " and "),
                      " of the students in ",
                      if (!is.na(units$level_label)) paste0("the ", units$level_label, " courses of ") else "the courses of ",
                      name, ", so the department line is mostly the course itself."))
    }
  }
  out
}

build_retention_benchmark_plot <- function(diff_data) {
  required <- c(
    "campus", "term", "term_label", "horizon_n", "benchmark",
    "n_course", "course_retention_pct", "n_benchmark",
    "benchmark_retention_pct", "diff_pct"
  )
  if (is.null(diff_data) || nrow(diff_data) == 0 ||
      !all(required %in% names(diff_data))) {
    return(NULL)
  }

  one_term <- diff_data %>%
    dplyr::filter(horizon_n == 1L, !is.na(campus)) %>%
    dplyr::arrange(campus, term)
  if (nrow(one_term) == 0) return(NULL)

  # Department and College first, then any other benchmark (the
  # institution's), each with a dash of its own.
  benchmarks <- c(intersect(c("Department", "College"), one_term$benchmark),
                  setdiff(unique(one_term$benchmark), c("Department", "College")))
  versus <- one_term %>%
    dplyr::mutate(benchmark = factor(benchmark, levels = benchmarks)) %>%
    dplyr::arrange(campus, term, benchmark) %>%
    dplyr::group_by(campus, term) %>%
    dplyr::summarize(versus = paste0("<br>vs ", benchmark, ": ", diff_pct, " pts", collapse = ""),
                     .groups = "drop")
  course_line <- one_term %>%
    dplyr::distinct(
      campus, term, term_label, n_course, course_retention_pct
    ) %>%
    dplyr::left_join(versus, by = c("campus", "term")) %>%
    dplyr::transmute(
      campus,
      term,
      term_label,
      series = "Course",
      retention_pct = course_retention_pct,
      hover_text = paste0(
        "Campus: ", campus,
        "<br>", term_label,
        "<br>Course: ", course_retention_pct, "%",
        "<br>Students: ", n_course,
        dplyr::coalesce(versus, "")
      )
    )

  benchmark_lines <- one_term %>%
    dplyr::transmute(
      campus,
      term,
      term_label,
      series = benchmark,
      retention_pct = benchmark_retention_pct,
      hover_text = paste0(
        "Campus: ", campus,
        "<br>", term_label,
        "<br>", benchmark, ": ", benchmark_retention_pct, "%",
        "<br>Students: ", n_benchmark,
        "<br>Course difference: ", diff_pct, " pts"
      )
    )

  series_order <- c("Course", benchmarks)
  plot_data <- dplyr::bind_rows(course_line, benchmark_lines) %>%
    dplyr::mutate(series = factor(series, levels = series_order)) %>%
    dplyr::arrange(campus, series, term)
  campuses <- sort(unique(as.character(plot_data$campus)))
  colors <- cedar_plotly_palette(series_order, label_order = series_order)
  dashes <- stats::setNames(rep("dashdot", length(series_order)), series_order)
  dashes[intersect(c("Course", "Department", "College"), series_order)] <-
    c(Course = "solid", Department = "dash", College = "dot")[intersect(c("Course", "Department", "College"), series_order)]

  panels <- lapply(seq_along(campuses), function(campus_i) {
    campus_value <- campuses[[campus_i]]
    campus_data <- plot_data %>% dplyr::filter(campus == campus_value)
    term_levels <- campus_data %>%
      dplyr::distinct(term, term_label) %>%
      dplyr::arrange(term) %>%
      dplyr::pull(term_label)

    panel <- plotly::plot_ly()
    for (series_name in series_order) {
      series_data <- campus_data %>%
        dplyr::filter(as.character(series) == series_name)
      if (nrow(series_data) == 0) next
      panel <- plotly::add_trace(
        panel,
        x = series_data$term_label,
        y = series_data$retention_pct,
        type = "scatter",
        mode = "lines+markers",
        name = series_name,
        legendgroup = series_name,
        showlegend = campus_i == 1L,
        line = list(
          color = unname(colors[[series_name]]),
          dash = dashes[[series_name]],
          width = 3
        ),
        marker = list(color = unname(colors[[series_name]]), size = 6),
        text = series_data$hover_text,
        hovertemplate = "%{text}<extra></extra>"
      )
    }

    panel %>%
      plotly::layout(
        annotations = list(list(
          text = paste0("Campus: ", campus_value),
          showarrow = FALSE,
          xref = "paper",
          yref = "paper",
          x = 0.01,
          y = 0.98,
          xanchor = "left",
          yanchor = "top",
          # No box: a white one stayed white in dark mode behind text the
          # theme lightens (cedar-theme.js recolours an annotation's font only).
          font = list(size = 12, color = unname(CEDAR_COLORS["text"]))
        )),
        xaxis = list(
          title = "",
          tickangle = -45,
          categoryorder = "array",
          categoryarray = term_levels
        ),
        yaxis = list(title = "+1 retention", ticksuffix = "%")
      )
  })

  plotly::subplot(
    panels,
    nrows = length(panels),
    shareX = FALSE,
    shareY = TRUE,
    titleX = TRUE,
    titleY = TRUE,
    margin = 0.08
  ) %>%
    plotly::layout(
      legend = list(
        orientation = "h", x = 0, y = 1.04,
        xanchor = "left", yanchor = "bottom"
      ),
      margin = list(l = 58, r = 25, t = 58, b = 70),
      font = list(color = unname(CEDAR_COLORS["text"])),
      paper_bgcolor = "rgba(0,0,0,0)",
      plot_bgcolor = "#FFFFFF"
    )
}


# ---- Shiny lazy-tab helpers ------------------------------------------------
#
# create_course_base_data(): fast initial load — skips course-neighbors.
#   Enrollment table and rollcall tables are available immediately because
#   renderers read directly from tables$.
#
# compute_cr_flows_tab(): Other Courses — the term-before and term-after
#   flow diagrams. The same-term courses are the Courses Taken Alongside
#   module's (get_concurrent_courses_by_major()).
# compute_cr_outcomes_tab(): Outcomes — calls get_course_outcomes().
#
# Server merges each result's plots/outcomes back into course_report_data().

create_course_base_data <- function(data_objects, opt) {
  cedar_debug("[course_report.R] create_course_base_data: ", opt[["course"]])
  if (is.null(opt[["course"]]) || length(opt[["course"]]) == 0) {
    stop("[course_report.R] create_course_base_data requires opt$course")
  }
  # The report is for the course (ADR-001 step 4), named by its current code:
  # a former code picked from the schedule resolves to it here, once, and every
  # tab below reads opt$course as that course_id. `selected_code` keeps what
  # was picked so the page can say "SOC 371 is now SOCI 371".
  sections <- data_objects[["cedar_sections"]]
  selected_code <- as.character(opt[["course"]])[[1]]
  opt[["course"]] <- course_id_of(sections, selected_code, "create_course_base_data")
  enrollment_payload <- assemble_course_enrollment_payload(
    data_objects[["cedar_registrations"]], sections, opt
  )
  course_data <- get_course_data(
    data_objects, opt, skip_neighbors = TRUE,
    enrollment_payload = enrollment_payload
  )
  list(
    course_code  = opt[["course"]],
    course_name  = opt[["course"]],
    selected_code = selected_code,
    overview     = enrollment_payload$overview,
    plots        = list(),
    tables       = course_data,
    outcomes     = NULL,
    flows_loaded = FALSE,
    opt          = opt,
    generated_at = Sys.time()
  )
}

compute_cr_flows_tab <- function(base, data_objects, min_contrib = 2, max_courses = 8) {
  opt      <- base$opt
  # The loaded tables are keyed on the course: a feeder or destination
  # renumbered mid-history is one course.
  students <- data_objects[["cedar_registrations"]]
  courses  <- data_objects[["cedar_sections"]]
  myopt    <- opt
  myopt[["term"]] <- NULL
  observation_end <- cedar_longitudinal_edge(
    data_objects[["cedar_edges"]], grade_dependent = FALSE
  )
  if (is.null(observation_end)) {
    stop("[course_report.R] Course flows need a complete longitudinal observation term.")
  }
  # The term-before and term-after courses are read off cedar_course_flows,
  # counted by the transform to the same edge.
  course_flows <- data_objects[["cedar_course_flows"]]
  if (is.null(course_flows)) {
    stop("[course_report.R] cedar_course_flows dataset is NULL in data_objects\n",
         "  Found data_objects keys: ", paste(names(data_objects), collapse = ", "))
  }
  require_course_flows(course_flows, "compute_cr_flows_tab")
  flows_edge <- attr(course_flows, "enrolled_edge", exact = TRUE)
  if (!identical(as.integer(flows_edge), as.integer(observation_end))) {
    stop("[course_report.R] cedar_course_flows is bounded at ", flows_edge,
         " but the data edges settle at ", observation_end,
         "; the table and the edges must come from one class list.")
  }
  students <- students %>% dplyr::filter(term <= .env$observation_end)
  courses  <- courses %>% dplyr::filter(term <= .env$observation_end)
  campus_scope <- opt[["course_campus"]] %||% opt[["campus"]] %||% NULL

  if (!is.null(campus_scope) && length(campus_scope) > 0) {
    students <- students %>% dplyr::filter(campus %in% .env$campus_scope)
    courses <- courses %>% dplyr::filter(campus %in% .env$campus_scope)
  }
  cache_scope <- list(
    course_campus = campus_scope, observation_end = observation_end,
    code_renames = course_code_renames(students)
  )

  use_cache <- is.null(opt[["skip_cache"]]) || !opt[["skip_cache"]]
  if (use_cache) {
    cached <- load_course_neighbors_cache(opt[["course"]], students, courses, cache_scope)
    if (!is.null(cached)) {
      message("[course_report.R] Cache hit: course-neighbors (flows tab) for ", opt[["course"]])
      where_from_data <- cached$where_from
      where_to_data   <- cached$where_to
    } else {
      message("[course_report.R] Cache miss: computing course-neighbors (flows tab) for ", opt[["course"]])
      where_from_data <- get_course_feeders(course_flows, myopt)
      where_to_data   <- get_course_destinations(course_flows, myopt)
      message("[course_report.R] Course-neighbors rows (flows tab): destinations=",
              nrow(where_to_data), ", feeders=", nrow(where_from_data))
      save_course_neighbors_cache(opt[["course"]],
        list(where_from = where_from_data, where_to = where_to_data),
        students, courses, cache_scope)
    }
  } else {
    where_from_data <- get_course_feeders(course_flows, myopt)
    where_to_data   <- get_course_destinations(course_flows, myopt)
    message("[course_report.R] Course-neighbors rows (flows tab, no cache): destinations=",
            nrow(where_to_data), ", feeders=", nrow(where_from_data))
  }

  sankey_opt <- opt
  sankey_opt$min_contrib <- min_contrib
  sankey_opt$max_courses <- max_courses
  raw_plots <- plot_course_sankey_by_term_with_flow_counts(where_to_data, where_from_data, sankey_opt)

  # Rename fall/spring/etc. → sankey_fall_plot/sankey_spring_plot/etc.
  # to match the pattern the renderers expect.
  plots <- list()
  for (term_type in names(raw_plots)) {
    plots[[paste0("sankey_", term_type, "_plot")]] <- raw_plots[[term_type]]
  }

  list(plots = plots, tables = list())
}

compute_cr_outcomes_tab <- function(base, data_objects) {
  outcome_opt <- modifyList(base$opt, list(data_edges = data_objects[["cedar_edges"]]))
  get_course_outcomes(data_objects[["cedar_attempts"]], outcome_opt)
}


# ── Course Sequence: the result in plain words ───────────────────────────────
#
# The sequence comparison's page renders its outcome and balance tables, but a
# reader asking "did students who took X first do better in Y?" wants the two
# rates first, in one sentence, with the arithmetic beside them and the
# balance verdict right after: the groups are self-selected, and for a
# first-year course they differ on entering credits by construction, so the
# gap describes who took each path before it describes the course. The
# sentences are built here, over the cone's payload, so a test can pin them.

CEDAR_COVARIATE_LABELS <- c(
  unm_credits_entering   = "UNM credits entering",
  total_credits_entering = "total credits entering",
  cum_gpa_entering       = "GPA entering",
  high_school_cum_gpa    = "high-school GPA",
  unm_act_combined_score = "ACT score",
  transfer_gpa           = "transfer GPA",
  current_age            = "age",
  pell_eligible          = "Pell eligibility",
  first_gen              = "first-generation share"
)

#' The two groups' names on a page
#'
#' @param result `get_course_sequence_effect()` output.
#' @return Two names: those who passed X first, then the group they are set
#'   against (`compare_with`): those with no prior pass, or those on a second
#'   try at Y.
course_sequence_group_labels <- function(result) {
  .course_sequence_compare_with(result)
  c(paste0("Passed ", result$course_x, " first"),
    if (result$compare_with == "second_try") paste0("Second try at ", paste(result$course_y, collapse = " or "))
    else "No prior pass")
}

#' Where the comparison group is described from, in a sentence
#'
#' @param result `get_course_sequence_effect()` output.
#' @return The course, or the try, each comparison student is described as
#'   entering (the cone's covariate term): Y, or their first try at Y.
course_sequence_control_entry <- function(result) {
  y <- paste(result$course_y, collapse = " or ")
  if (.course_sequence_compare_with(result) == "second_try") paste0("their first try at ", y) else y
}

.course_sequence_compare_with <- function(result) {
  if (length(result$compare_with) != 1L || !result$compare_with %in% SEQUENCE_COMPARE_WITH) {
    stop("[course-report.R] the sequence result names no comparison group (compare_with)", call. = FALSE)
  }
  result$compare_with
}

#' What became of the first tries at Y that did not pass
#'
#' The second-try comparison reads only the students who took Y again, so
#' the page draws the whole it is drawn from: every first try that did not
#' pass, with no pass of X before it, split by what came next.
#'
#' @param result `get_course_sequence_effect()` output with
#'   `compare_with = "second_try"`.
#' @return `cedar_segment_figure()` parts: `n`, `tone`, `label`, `detail`,
#'   one row each for those who took Y again (the comparison group, before
#'   matching), those who passed X between the two tries, those who did not
#'   take Y again with a term left in the records, and those with none.
course_sequence_retake_parts <- function(result) {
  r <- result$retakes
  needed <- c("n_failed_first", "n_no_time", "n_retook", "n_x_between", "n_second_try")
  if (.course_sequence_compare_with(result) != "second_try" || !all(needed %in% names(r))) {
    stop("[course-report.R] course_sequence_retake_parts: needs a second-try result with ",
         paste(needed, collapse = ", "), call. = FALSE)
  }
  x <- result$course_x
  y <- paste(result$course_y, collapse = " or ")
  tibble::tibble(
    n = c(r$n_second_try, r$n_x_between, r$n_failed_first - r$n_retook - r$n_no_time, r$n_no_time),
    tone = c("info", "neutral", "warning", "muted"),
    label = c(paste0("took ", y, " again"), paste0("passed ", x, ", then took ", y, " again"),
              paste0("did not take ", y, " again"), "had no term left in the records to take it again"),
    detail = c("the comparison group, before matching", "on neither path", NA_character_, NA_character_)
  )
}

#' What became of the first tries at Y that did not pass, as text
#'
#' @param result `get_course_sequence_effect()` output with
#'   `compare_with = "second_try"`.
#' @return Two sentences: how many first tries did not pass and what came of
#'   them, then the share of those with a term left who took it again.
format_course_sequence_retakes <- function(result) {
  parts <- course_sequence_retake_parts(result)
  r <- result$retakes
  y <- paste(result$course_y, collapse = " or ")
  with_time <- r$n_failed_first - r$n_no_time
  c(paste0(fmt_count(r$n_failed_first), " first tries at ", y, " did not pass, with no pass in ", result$course_x,
           " before: ", paste(paste(fmt_count(parts$n), parts$label), collapse = "; "), "."),
    if (with_time > 0L) paste0(sprintf("%.1f%%", 100 * r$n_retook / with_time), " of those with a term left took ",
                               y, " again (", fmt_count(r$n_retook), " of ", fmt_count(with_time), ")."))
}

#' Why a comparison has no result: a group with too few students
#'
#' @param short A list: `course_x`, `course_y`, `compare_with`, and the
#'   `sequence_too_few` condition's `n_treatment`, `n_control`, `min_n` and
#'   `after_windows`.
#' @return One or two sentences naming each group under the minimum, with
#'   its size, then what a reader can change.
course_sequence_too_few_text <- function(short) {
  needed <- c("course_x", "course_y", "compare_with", "n_treatment", "n_control", "min_n", "after_windows")
  missing <- setdiff(needed, names(short))
  if (length(missing) > 0L) {
    stop("[course-report.R] course_sequence_too_few_text: lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  x <- short$course_x
  y <- paste(short$course_y, collapse = " or ")
  who <- c(
    if (short$n_treatment < short$min_n) paste0(fmt_count(short$n_treatment), " passed ", x, " before taking ", y),
    if (short$n_control < short$min_n) {
      if (identical(short$compare_with, "second_try")) {
        paste0(fmt_count(short$n_control), " took ", y, " a second time after a first try that did not pass, with no pass in ", x, " before")
      } else {
        paste0(fmt_count(short$n_control), " took ", y, " without a prior pass in ", x)
      }
    }
  )
  c(paste0(if (isTRUE(short$after_windows)) "Inside the windows in Settings, only " else "Only ",
           .closeness_and(who), ": fewer than the ", short$min_n, " students each group needs to be compared."),
    "Lower Min students per group in Settings to read a smaller group, or choose another later course.")
}

#' The two groups' DFW rates in Y
#'
#' @param result `get_course_sequence_effect()` output.
#' @return Two rows, treatment then control: `group`, `dfw`, `total`, `pct`.
#'   Stops when a group has no classified outcome.
course_sequence_rates <- function(result) {
  outcomes <- result$outcomes
  if (is.null(outcomes) || !all(c("group", "outcome", "n") %in% names(outcomes))) {
    stop("[course-report.R] course_sequence_rates: result$outcomes needs group, outcome and n", call. = FALSE)
  }
  dplyr::bind_rows(lapply(c("treatment", "control"), function(group) {
    rows <- outcomes[outcomes$group == group, , drop = FALSE]
    total <- sum(rows$n)
    dfw <- sum(rows$n[rows$outcome == "dfw"])
    if (total == 0L) stop("[course-report.R] course_sequence_headline: no classified outcomes for ", group,
                          call. = FALSE)
    tibble::tibble(group = group, dfw = dfw, total = total, pct = 100 * dfw / total)
  }))
}

#' What the two groups differed on beforehand
#'
#' The characteristics `compute_balance()` could compare, and those it bands
#' `review` (a standardized difference of 0.10 to 0.25) or `substantial`
#' (above 0.25), each with the two groups' values as a page shows them: a
#' share to one decimal, an average to two.
#'
#' @param result `get_course_sequence_effect()` output.
#' @return A list: `measured` (how many characteristics could be compared)
#'   and `rows`, one per characteristic the groups differed on, the largest
#'   difference first: `covariate`, `label`, `band`, and `treatment` and
#'   `control` (each group's value, formatted).
course_sequence_differences <- function(result) {
  smd <- result$balance$smd_table
  if (is.null(smd) || nrow(smd) == 0L) {
    return(list(measured = 0L, rows = tibble::tibble(
      covariate = character(), label = character(), band = character(),
      treatment = character(), control = character())))
  }
  missing <- setdiff(c("covariate", "type", "value_treatment", "value_control", "smd", "balance_band"), names(smd))
  if (length(missing) > 0) {
    stop("[course-report.R] course_sequence_differences: the balance table lacks ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  flagged <- smd[smd$balance_band %in% c("substantial", "review"), , drop = FALSE]
  flagged <- flagged[order(-abs(flagged$smd)), , drop = FALSE]
  label <- unname(CEDAR_COVARIATE_LABELS[flagged$covariate])
  label[is.na(label)] <- gsub("_", " ", flagged$covariate[is.na(label)])
  value <- function(v) as.character(ifelse(flagged$type == "binary", sprintf("%.1f%%", v), sprintf("%.2f", v)))
  list(
    measured = sum(!smd$balance_band %in% "unavailable"),
    rows = tibble::tibble(covariate = flagged$covariate, label = label, band = flagged$balance_band,
                          treatment = value(flagged$value_treatment), control = value(flagged$value_control))
  )
}

#' The Course Sequence result as two or three sentences
#'
#' @param result `get_course_sequence_effect()` output.
#' @return Character vector of sentences: the two groups' DFW rates with their
#'   counts, then the balance verdict (how many measured covariates differ
#'   substantially, and the one that differs most), then, when a GPA or ACT
#'   range was active, how many students had no value and were left out. The
#'   matched readings are course_sequence_closeness()'s.
course_sequence_headline <- function(result) {
  required <- c("course_x", "course_y", "outcomes", "balance", "n_treatment", "n_control", "compare_with")
  missing <- setdiff(required, names(result))
  if (length(missing) > 0) {
    stop("[course-report.R] course_sequence_headline: result lacks ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  course_y <- paste(result$course_y, collapse = " or ")
  rates <- course_sequence_rates(result)
  t <- as.list(rates[rates$group == "treatment", ])
  c <- as.list(rates[rates$group == "control", ])
  fmt_n <- fmt_count
  fmt_pct <- function(p) sprintf("%.1f%%", p)
  gap <- t$pct - c$pct
  direction <- if (abs(gap) < 0.05) "the same rate" else if (gap > 0) "a higher rate" else "a lower rate"

  others <- if (.course_sequence_compare_with(result) == "second_try") {
    paste0("students taking ", course_y, " a second time after a first try that did not pass, with no pass in ",
           result$course_x, " before, did not pass that second try ")
  } else {
    paste0("students who took ", course_y, " without a prior pass in ", result$course_x, ", ")
  }
  rates <- paste0(
    "Students who passed ", result$course_x, " before ", course_y, " did not pass ",
    course_y, " ", fmt_pct(t$pct), " of the time (", fmt_n(t$dfw), " of ", fmt_n(t$total),
    "); ", others,
    fmt_pct(c$pct), " (", fmt_n(c$dfw), " of ", fmt_n(c$total), "): ", direction,
    if (direction == "the same rate") "." else paste0(", by ", sprintf("%.1f", abs(gap)), " points.")
  )

  differed <- course_sequence_differences(result)
  measured <- differed$measured
  if (measured == 0L) {
    verdict <- "Nothing known about the students beforehand could be compared, so nothing says how alike the two groups were."
  } else {
    flagged <- differed$rows[differed$rows$band == "substantial", , drop = FALSE]
    if (nrow(flagged) == 0L) {
      verdict <- paste0(
        "On the ", measured, " things measured beforehand the groups were not far apart; ",
        "the gap still describes two paths students chose, not what ", result$course_x, " did."
      )
    } else {
      # The rows run from the largest difference down.
      top <- flagged[1L, , drop = FALSE]
      verdict <- paste0(
        "The groups were far apart beforehand on ", nrow(flagged), " of the ", measured, " things measured, ",
        "most on ", top$label, " (", top$treatment, " against ", top$control,
        "), so the gap describes who took each path before it describes ", result$course_x, "."
      )
    }
  }

  sentences <- c(rates, verdict)
  if (isTRUE(result$n_missing_act_excluded > 0L)) {
    sentences <- c(sentences, paste0(
      fmt_n(result$n_missing_act_excluded),
      " students with no ACT score were left out because an ACT range was active."
    ))
  }
  if (isTRUE(result$n_missing_hs_gpa_excluded > 0L)) {
    sentences <- c(sentences, paste0(
      fmt_n(result$n_missing_hs_gpa_excluded),
      " students with no high-school GPA were left out because a GPA range was active."
    ))
  }
  sentences
}

# ── Course Sequence: how close the comparison can get ────────────────────────
#
# Downstream > Next Courses > How Close Can We Get reads the cone's
# `closeness` (comparison_closeness() over the sequence's steps): one row a
# step of matching, the closest step that keeps half the first group, and
# each measure's values at every step.

COURSE_SEQUENCE_STEP_LABELS <- c(
  as_is = "As they are", hs_gpa = "Same high-school GPA", credits = "+ same credits already taken",
  aid = "+ same Pell and first-generation status", act = "+ same ACT score, among those with one on file"
)

# What a step adds to the one before it, said in a sentence.
COURSE_SEQUENCE_STEP_ADDS <- c(
  hs_gpa = "high-school GPA", credits = "credits already taken",
  aid = "Pell and first-generation status", act = "ACT score"
)

# What a step matches on, said in a sentence.
COURSE_SEQUENCE_STEP_MATCHED <- c(
  hs_gpa = "high-school GPA", credits = "high-school GPA and credits already taken",
  aid = "high-school GPA, credits already taken, and Pell and first-generation status",
  act = "high-school GPA, credits already taken, Pell and first-generation status, and ACT score"
)

.closeness_and <- function(x) {
  if (length(x) <= 1L) return(paste(x, collapse = ""))
  paste0(paste(x[-length(x)], collapse = ", "), " and ", x[[length(x)]])
}

#' How close the two groups get, step by step, for a page
#'
#' @param result `get_course_sequence_effect()` output with `closeness`.
#' @return NULL without an applicants table (no closeness was read), else a
#'   list: `steps` (one row a step: `step`, `label`, `n_focal`,
#'   `n_covered`, `n_reference_used`, `actual_pct`, `expected_pct`, `gap`,
#'   `apart` (the measures still apart, labelled, largest first; empty when
#'   none), `closest`), `measures` (one row a measure and step: `measure`,
#'   `label` (CEDAR_COVARIATE_LABELS', in a sentence's case), `step`, `n_focal_with`, `n_reference_with`, `focal_value`,
#'   `reference_value`, `difference`, `band`, `kind`), `closest` (one row of
#'   `steps`, or NULL when no step keeps the share it needs), `min_band_n`
#'   and `min_covered`.
course_sequence_closeness <- function(result) {
  c <- result$closeness
  if (is.null(c)) return(NULL)
  missing <- setdiff(c("ladder", "balance", "closest", "min_band_n", "min_covered"), names(c))
  if (length(missing) > 0L) {
    stop("[course-report.R] course_sequence_closeness: result$closeness lacks ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  unknown <- setdiff(c$ladder$step, names(COURSE_SEQUENCE_STEP_LABELS))
  if (length(unknown) > 0L) {
    stop("[course-report.R] course_sequence_closeness: no label for step ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  label <- unname(CEDAR_COVARIATE_LABELS[c$balance$measure])
  label[is.na(label)] <- gsub("_", " ", c$balance$measure[is.na(label)])
  measures <- dplyr::mutate(c$balance, label = label)
  apart <- measures %>%
    dplyr::filter(band %in% c("review", "substantial")) %>%
    dplyr::arrange(step, dplyr::desc(abs(difference))) %>%
    dplyr::group_by(step) %>%
    dplyr::summarize(apart = list(label), .groups = "drop")
  steps <- c$ladder %>%
    dplyr::mutate(label = unname(COURSE_SEQUENCE_STEP_LABELS[step])) %>%
    dplyr::left_join(apart, by = "step") %>%
    dplyr::mutate(apart = lapply(apart, function(a) if (is.null(a)) character(0) else a),
                  closest = !is.na(c$closest) & step == c$closest) %>%
    dplyr::select(step, label, n_focal, n_covered, n_reference_used, actual_pct, expected_pct, gap, apart, closest)
  list(steps = steps, measures = measures,
       closest = if (any(steps$closest)) steps[steps$closest, , drop = FALSE] else NULL,
       min_band_n = c$min_band_n, min_covered = c$min_covered)
}

# A step that matches only the students with a value on file says how many
# of the first group have one.
.closeness_on_file <- function(view, step) {
  if (step != "act") return("")
  act <- view$measures[view$measures$step == "as_is" & view$measures$measure == "unm_act_combined_score", ]
  if (nrow(act) != 1L) return("")
  paste0(": ACT is on file for ", fmt_count(act$n_focal_with), " of the ", fmt_count(view$steps$n_focal[[1]]))
}

#' The closest reading as one sentence
#'
#' @param result `get_course_sequence_effect()` output with `closeness`.
#' @return One sentence: what the closest step matched on, how many of the
#'   first group it keeps, and whether the groups were still apart there on
#'   anything measured; NULL without a closeness reading.
course_sequence_closeness_verdict <- function(result) {
  view <- course_sequence_closeness(result)
  if (is.null(view)) return(NULL)
  x <- result$course_x
  first <- view$steps[1L, ]
  keep <- if (isTRUE(all.equal(view$min_covered, 0.5))) "half" else paste0(round(100 * view$min_covered), "%")
  if (is.null(view$closest)) {
    return(paste0("No reading, even with the groups as they are, keeps ", keep, " of those who passed ", x, " first."))
  }
  k <- view$closest
  apart <- k$apart[[1]]
  there <- if (length(apart) == 0L) "the groups were close on everything measured" else
    paste0("the groups were still apart on ", .closeness_and(apart))
  if (k$step == "as_is") {
    nxt <- view$steps[2L, ]
    return(paste0(
      "Matching on high-school GPA alone keeps ", fmt_count(nxt$n_covered), " of the ", fmt_count(nxt$n_focal),
      " who passed ", x, " first, under ", keep, " of them, so no matched reading speaks for them; as they are, ", there, "."))
  }
  after <- view$steps[match(k$step, view$steps$step) + 1L, ]
  paste0(
    "Matched on ", COURSE_SEQUENCE_STEP_MATCHED[[k$step]], ", ", fmt_count(k$n_covered), " of the ",
    fmt_count(k$n_focal), " who passed ", x, " first have like students on the other path: the closest match that ",
    "keeps at least ", keep, " of them. There ", there, ".",
    if (!is.na(after$step)) paste0(" Matching on ", COURSE_SEQUENCE_STEP_ADDS[[after$step]], " too keeps ",
                                   fmt_count(after$n_covered), .closeness_on_file(view, after$step), ".") else ""
  )
}

#' How Close Can We Get as text
#'
#' @param result `get_course_sequence_effect()` output with `closeness`.
#' @return Character lines: one a step (who it keeps, the two rates, the gap,
#'   what is still apart), then the verdict; character(0) without a
#'   closeness reading.
format_course_sequence_closeness <- function(result) {
  view <- course_sequence_closeness(result)
  if (is.null(view)) return(character(0))
  pct <- function(v) ifelse(is.na(v), "\u2014", sprintf("%.1f%%", v))
  gap <- function(v) ifelse(is.na(v), "\u2014", sprintf("%+.1f", v))
  lines <- vapply(seq_len(nrow(view$steps)), function(i) {
    r <- view$steps[i, ]
    paste0(r$label, if (r$closest) " (closest)" else "", ": ", fmt_count(r$n_covered), " of ", fmt_count(r$n_focal),
           " matched; DFW ", pct(r$actual_pct), " against ", pct(r$expected_pct), ", gap ", gap(r$gap),
           if (r$n_covered == 0L) "; no one kept" else paste0(
             "; still apart on ", if (length(r$apart[[1]]) == 0L) "nothing measured" else .closeness_and(r$apart[[1]])))
  }, character(1))
  c(lines, course_sequence_closeness_verdict(result))
}

# ── Course Sequence: the two rates over time ─────────────────────────────────
#
# Downstream > Prepared for It reads each view's change over time the same way
# (Over Time: one term type at a time, two lines, each named with its verdict).
# These read the cone's `by_term` (one row per term of the Y attempt and
# group; `dfw_pct` is NA for a group under the cone's `min_n` that term).

.course_sequence_trend_rows <- function(result, term_types = NULL) {
  required <- c("course_x", "course_y", "by_term")
  missing <- setdiff(required, names(result))
  if (length(missing) > 0) {
    stop("[course-report.R] course sequence trend: result lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  cols <- c("term", "term_type", "group", "n", "n_dfw", "dfw_pct")
  missing <- setdiff(cols, names(result$by_term))
  if (length(missing) > 0) {
    stop("[course-report.R] course sequence trend: by_term lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  rows <- result$by_term
  if (!is.null(term_types)) rows <- rows[rows$term_type %in% term_types, , drop = FALSE]
  rows[!is.na(rows$dfw_pct), , drop = FALSE]
}

.course_sequence_group_label <- function(result, group) {
  labels <- course_sequence_group_labels(result)
  ifelse(group == "treatment", labels[[1]], labels[[2]])
}

#' The Course Sequence DFW rates' trend verdicts
#'
#' One row per term type and group: the fitted line's verdict across every
#' term with a rate ([compute_rate_trend()]), which the chart names in each
#' line's legend entry.
#'
#' @param result `get_course_sequence_effect()` output.
#' @param term_types Term types of the Y attempt to read; NULL reads all.
#' @return `compute_rate_trend()` output with `term_type` and `group`, fall
#'   before spring before summer and the passed-first group first; no rows
#'   when no term holds a rate.
course_sequence_trend <- function(result, term_types = NULL) {
  rows <- .course_sequence_trend_rows(result, term_types)
  trend <- compute_rate_trend(dplyr::transmute(rows, term_type, group, term, k = n_dfw, n = n),
                              group_cols = c("term_type", "group"))
  trend[order(match(trend$term_type, c("fall", "spring", "summer")),
              match(trend$group, c("treatment", "control"))), , drop = FALSE]
}

#' The two groups' DFW rates in Y by term
#'
#' One line per group and term type; a line never joins a Fall to a Spring.
#'
#' @param result `get_course_sequence_effect()` output.
#' @param term_types Term types of the Y attempt to draw; NULL draws all.
#' @return A plotly object, or NULL when no term has a rate.
plot_course_sequence_trend <- function(result, term_types = NULL) {
  rows <- .course_sequence_trend_rows(result, term_types)
  if (nrow(rows) == 0L) return(NULL)
  rows <- rows[order(rows$term), , drop = FALSE]
  rows$term_label <- term_axis_factor(rows$term)
  colors <- c(treatment = unname(CEDAR_SEMANTIC_COLORS["positive"]),
              control = unname(CEDAR_SEMANTIC_COLORS["reference"]))
  symbols <- c(fall = "circle", spring = "square", summer = "diamond")
  types <- intersect(c("fall", "spring", "summer"), unique(rows$term_type))
  trend <- course_sequence_trend(result, term_types)
  p <- plotly::plot_ly()
  for (g in c("treatment", "control")) {
    for (type in types) {
      d <- rows[rows$group == g & rows$term_type == type, , drop = FALSE]
      if (nrow(d) == 0L) next
      p <- plotly::add_trace(
        p, data = d, x = ~term_label, y = ~dfw_pct / 100, customdata = ~n,
        type = "scatter", mode = "lines+markers",
        name = trend_legend_name(paste(c(.course_sequence_group_label(result, g),
                                         if (length(types) > 1L) tools::toTitleCase(type)), collapse = ", "),
                                 trend$direction[trend$group == g & trend$term_type == type]),
        line = list(color = colors[[g]]), marker = list(color = colors[[g]], symbol = symbols[[type]]),
        hovertemplate = "%{x}<br>DFW: %{y:.1%} of %{customdata}<extra>%{fullData.name}</extra>"
      )
    }
  }
  plotly::layout(
    p,
    xaxis = list(title = paste0("Term of ", paste(result$course_y, collapse = " or ")), tickangle = -45,
                 categoryorder = "array", categoryarray = levels(rows$term_label)),
    yaxis = list(title = "DFW rate", tickformat = ".0%", rangemode = "tozero"),
    legend = list(orientation = "h", x = 0, y = -0.3)
  )
}
