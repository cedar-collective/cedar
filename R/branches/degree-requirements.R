# Degree Explorer planning: rule outlines, semester scheduling, row layout and
# prerequisite-chain metrics for one selected route.
#
# Planning reads catalog and roadmap metadata only. Nothing here reads a student
# record, infers eligibility or audits a degree. Rules:
# docs/developers/degree-explorer-rules.md; contract:
# docs/developers/degree-requirements.md.

#' The courses each board names as required, one row per course
#'
#' A requirement here is a board tile with courses of its own and no
#' alternatives: one named course, or a lecture and lab required together
#' (a row each, sharing the tile's title).
#' Choices, elective and Gen Ed space, preparation courses and the math and
#' English entry routes are not named requirements and are counted in
#' `not_read`, never guessed at. Reads the boards only.
#'
#' @param roadmaps The boards (`publish_degree_drafts()$roadmaps`).
#' @param catalog_ids The degrees wanted.
#' @return list(`courses`: `catalog_id`, `requirement_id` (the tile),
#'   `title`, `semester`, `subject_course`; `not_read`: `catalog_id`,
#'   `n_not_read`, the board's other main-track tiles).
degree_named_requirements <- function(roadmaps, catalog_ids) {
  key <- function(df) paste(df$catalog_id, df$node_id)
  nodes <- roadmaps$nodes[roadmaps$nodes$catalog_id %in% catalog_ids & roadmaps$nodes$track == "main", ]
  components <- roadmaps$courses[roadmaps$courses$catalog_id %in% catalog_ids, ]
  named <- key(nodes) %in% key(components) & !key(nodes) %in% key(roadmaps$options) &
    nodes$kind != "preparation"
  courses <- nodes[named, ] %>%
    transmute(catalog_id, requirement_id = node_id, title, semester = as.integer(semester)) %>%
    inner_join(components %>% transmute(catalog_id, requirement_id = node_id, subject_course),
               by = c("catalog_id", "requirement_id"), relationship = "one-to-many")
  not_read <- tibble::tibble(catalog_id = nodes$catalog_id[!named]) %>% count(catalog_id, name = "n_not_read")
  list(courses = tibble::as_tibble(courses), not_read = not_read)
}

#' The courses the degree plans of some majors name as required
#'
#' A plan is keyed on Banner's degree program (`BA-HIST-AS`); a page that
#' reads students by major code finds the plans through the declarations,
#' which carry both. Only named requirements mark a course
#' (`degree_named_requirements()`): a choice, an elective or a Gen Ed slot
#' names none.
#'
#' @param boards `publish_degree_drafts()` output (`catalog`, `roadmaps`).
#' @param major_codes The majors read.
#' @param declarations `cedar_programs`: `major_code`, `program_code`.
#' @param course_codes `cedar_course_codes`, to resolve the plans' codes to courses.
#' @param include_options TRUE to mark, too, a course a plan lists as one
#'   option of a choice on its main track; its plan then reads "<label> (one
#'   of a choice)", unless the plan also requires it outright.
#' @return list(`courses`: `subject_course` (the course id), `in_plan` (the
#'   plans naming it, by label, joined with "; "); `plans`: the labels of the
#'   plans read, sorted).
degree_plan_course_marks <- function(boards, major_codes, declarations, course_codes, include_options = FALSE) {
  missing <- setdiff(c("major_code", "program_code"), names(declarations))
  if (length(missing) > 0) stop("[degree-requirements.R] the declarations lack ", paste(missing, collapse = ", "), call. = FALSE)
  degree_programs <- unique(declarations$program_code[declarations$major_code %in% major_codes &
                                                        !is.na(declarations$program_code)])
  keyed <- boards$catalog$program_codes
  plan_ids <- unique(keyed$catalog_id[keyed$program_code %in% degree_programs])
  labels <- boards$catalog$catalogs$degree_label[match(plan_ids, boards$catalog$catalogs$catalog_id)]
  courses <- .degree_plan_named_courses(boards$roadmaps, plan_ids, include_options) %>%
    transmute(subject_course = course_code_ids(subject_course, course_codes),
              plan = labels[match(catalog_id, plan_ids)], option) %>%
    # CAMPUS_ROLLUP: a degree plan names a course, not a campus's offering of it.
    group_by(subject_course, plan) %>%
    summarize(option = all(option), .groups = "drop") %>%
    mutate(plan = if_else(option, paste(plan, "(one of a choice)"), plan)) %>%
    group_by(subject_course) %>%
    summarize(in_plan = paste(sort(plan), collapse = "; "), .groups = "drop")
  list(courses = courses, plans = sort(labels))
}

# The courses some plans name: each named requirement's (`option` FALSE) and,
# with `include_options`, each option of a choice on a plan's main track
# (`option` TRUE). One row a plan and course, and a course both ways twice.
.degree_plan_named_courses <- function(roadmaps, plan_ids, include_options) {
  named <- degree_named_requirements(roadmaps, plan_ids)$courses %>%
    transmute(catalog_id, subject_course, option = FALSE)
  if (!isTRUE(include_options)) return(named)
  main <- roadmaps$nodes[roadmaps$nodes$catalog_id %in% plan_ids & roadmaps$nodes$track == "main" &
                           roadmaps$nodes$kind != "preparation", c("catalog_id", "node_id")]
  options <- roadmaps$options %>%
    semi_join(main, by = c("catalog_id", "node_id")) %>%
    transmute(catalog_id, subject_course, option = TRUE)
  bind_rows(named, options)
}

#' The courses each degree program's plan names
#'
#' One row a Banner degree program (`BA-HIST-AS`) and course: every course
#' its plan requires by name, and every option of a choice on the plan's main
#' track. A page that reads each student against their own plan joins this to
#' their declarations by `program_code`. An elective or a Gen Ed slot names no
#' course, so a course a plan does not name may still count toward the
#' degree: this says what a plan names, never what a student still needs.
#'
#' @param boards `publish_degree_drafts()` output (`catalog`, `roadmaps`).
#' @param course_codes Optional `cedar_course_codes`: with it each code is
#'   resolved to its course (a renamed course is one course). Without it the
#'   plans' own codes are returned, which are the current catalog's.
#' @return `program_code`, `subject_course`, one row a pair.
degree_program_plan_courses <- function(boards, course_codes = NULL) {
  keyed <- boards$catalog$program_codes
  missing <- setdiff(c("catalog_id", "program_code"), names(keyed))
  if (is.null(keyed) || length(missing) > 0) {
    stop("[degree-requirements.R] the boards' program_codes lack ", paste(missing, collapse = ", "), call. = FALSE)
  }
  named <- .degree_plan_named_courses(boards$roadmaps, unique(keyed$catalog_id), include_options = TRUE)
  if (!is.null(course_codes)) named$subject_course <- course_code_ids(named$subject_course, course_codes)
  # CAMPUS_ROLLUP: a degree plan names a course, not a campus's offering of it.
  named %>%
    inner_join(distinct(keyed, catalog_id, program_code), by = "catalog_id", relationship = "many-to-many") %>%
    distinct(program_code, subject_course) %>%
    arrange(program_code, subject_course)
}

#' The credits each major's degree asks for, from the plans on file
#'
#' The catalog's total for a degree is its plan's `degree_credit_target`,
#' which cites its source on the board. A plan is keyed on Banner program
#' codes, so one major code can have more than one plan (a B.A. and a B.S.,
#' or a B.A. and a B.F.A.), and a pre-major's code reads the plan it leads
#' to. Where a major's plans ask for different totals both ends are kept:
#' nothing here picks one. It is the current catalog's total, not the one a
#' student entered under, and it describes a degree, never a student.
#'
#' @param boards The degree boards (`publish_degree_drafts()`):
#'   `catalog$program_codes` (`catalog_id`, `major_code`), `roadmaps$plans`
#'   (`catalog_id`, `degree_credit_target`), `status` (`catalog_id`,
#'   `source`, `review`).
#' @return One row per major code with a plan: `major_code`, `credits_min`,
#'   `credits_max` (equal unless its plans differ), `n_plans`, `n_draft`
#'   (plans compiled from a catalog reading that is not yet reviewed).
degree_credit_totals <- function(boards) {
  need <- list(program_codes = c("catalog_id", "major_code"), plans = c("catalog_id", "degree_credit_target"),
               status = c("catalog_id", "source", "review"))
  have <- list(program_codes = boards$catalog$program_codes, plans = boards$roadmaps$plans, status = boards$status)
  for (name in names(need)) {
    missing <- setdiff(need[[name]], names(have[[name]]))
    if (is.null(have[[name]]) || length(missing) > 0L) {
      stop("[degree-requirements.R] the boards' ", name, " lack ", paste(missing, collapse = ", "), call. = FALSE)
    }
  }
  plans <- tibble::tibble(catalog_id = have$plans$catalog_id,
                          credits = as.numeric(have$plans$degree_credit_target))
  if (anyDuplicated(plans$catalog_id) > 0L || anyNA(plans$credits)) {
    stop("[degree-requirements.R] each plan holds one degree credit total.", call. = FALSE)
  }
  status <- have$status
  draft <- status$catalog_id[status$source %in% "compiled" & !status$review %in% "reviewed"]
  # A plan, once, under each major code it is keyed on.
  dplyr::distinct(tibble::as_tibble(have$program_codes), catalog_id, major_code) %>%
    inner_join(plans, by = "catalog_id", relationship = "many-to-one") %>%
    group_by(major_code) %>%
    summarize(credits_min = min(credits), credits_max = max(credits), n_plans = n(),
              n_draft = sum(catalog_id %in% draft), .groups = "drop") %>%
    arrange(major_code)
}

#' The degree picker's choices, alphabetical by label; with `status`
#' (publish_degree_drafts()), a draft board says so.
#'
#' @param catalog_ids Optional: only these degrees (a college's).
degree_catalog_choices <- function(catalog, status = NULL, catalog_ids = NULL) {
  label <- paste(catalog$catalogs$degree_label, catalog$catalogs$catalog_year, sep = " · ")
  if (!is.null(status)) {
    draft <- status$review[match(catalog$catalogs$catalog_id, status$catalog_id)] %in% "draft"
    label[draft] <- paste(label[draft], "draft", sep = " · ")
  }
  ids <- catalog$catalogs$catalog_id
  keep <- if (is.null(catalog_ids)) rep(TRUE, length(ids)) else ids %in% catalog_ids
  ids <- ids[keep]; label <- label[keep]
  ord <- order(tolower(label))
  stats::setNames(ids[ord], label[ord])
}

#' Each degree's college, from the mapping files
#'
#' A degree's college is its program codes' college under the program
#' hierarchy (`attach_unit()`), so programs.csv decides it as it decides a
#' declaration's, and a major it has not decided takes Banner's college. A
#' degree whose codes resolve to no college, or to two, stops: the picker
#' could not place it.
#'
#' @param catalog A degree catalog with `program_codes` (`load_degree_catalog()`).
#' @param dims `build_cedar_dims()` output.
#' @return One row per catalog: `catalog_id`, `college_code`, `college_name`.
degree_catalog_colleges <- function(catalog, dims) {
  codes <- catalog$program_codes
  for (col in c("catalog_id", "major_code", "source_college_code")) {
    if (!col %in% names(codes)) stop("[degree-requirements.R] catalog$program_codes lacks ", col, call. = FALSE)
  }
  # The catalog carries Banner's college code, not its name.
  codes$source_college <- NA_character_
  placed <- attach_unit(codes, dims, "program")
  colleges <- unique(placed[!is.na(placed$college_code), c("catalog_id", "college_code")])
  n <- table(factor(colleges$catalog_id, levels = catalog$catalogs$catalog_id))
  if (any(n != 1L)) {
    stop("[degree-requirements.R] Each degree needs exactly one college; check programs.csv for: ",
         paste(names(n)[n != 1L], collapse = ", "), call. = FALSE)
  }
  colleges$college_name <- unname(college_code_names(dims)[colleges$college_code])
  colleges[match(catalog$catalogs$catalog_id, colleges$catalog_id), , drop = FALSE]
}

#' The college picker's choices: every college with a degree, alphabetical,
#' with its degree count, after "All colleges"
degree_college_choices <- function(colleges) {
  n <- table(colleges$college_code)
  codes <- names(n)
  names_ <- colleges$college_name[match(codes, colleges$college_code)]
  ord <- order(tolower(names_))
  c("All colleges" = "all", stats::setNames(codes[ord], paste0(names_[ord], " (", as.integer(n[ord]), ")")))
}

degree_math_start_choices <- function(roadmaps, catalog_id) {
  routes <- roadmaps$math_routes[roadmaps$math_routes$catalog_id == catalog_id, ]
  stats::setNames(routes$start_id, routes$label)
}

#' The starting point a track's picker opens on
#'
#' The institution names it: the one row of `degree_roadmap_starts.csv` in the
#' track whose `opens` is TRUE (the validator holds it to one). Every degree
#' has a math route for every math start, so the same start opens each.
#'
#' @param roadmaps The roadmap tables ([read_degree_roadmaps()]).
#' @param track "math" or "english".
#' @return The `start_id`.
degree_start_default <- function(roadmaps, track) {
  starts <- roadmaps$starts
  opens <- starts$start_id[starts$track == track & starts$opens == "TRUE"]
  if (length(opens) != 1L) {
    stop("[degree-requirements.R] No single opening starting point for track: ", track, call. = FALSE)
  }
  opens
}

#' One row per rule; nested alternatives retain their depth and timing language
degree_rule_outline <- function(catalog, catalog_ids) {
  if (!length(catalog_ids) || any(!catalog_ids %in% catalog$catalogs$catalog_id)) {
    stop("[degree-requirements.R] Select known catalog IDs")
  }
  rules <- catalog$rules[catalog$rules$catalog_id %in% catalog_ids, ]
  rules$depth <- vapply(rules$parent_id, function(parent) {
    depth <- 0L
    while (nzchar(parent)) {
      depth <- depth + 1L
      parent <- rules$parent_id[match(parent, rules$rule_id)]
    }
    depth
  }, integer(1), USE.NAMES = FALSE)

  phrases <- c(all = "Take all", choose_n = "Choose at least", course = "Take",
    credits = "Earn at least", condition = "Condition", none = "Not required",
    prior = "Complete before", concurrent = "Take concurrently",
    prior_or_concurrent = "Complete before or take concurrently")
  course <- catalog$courses[match(rules$rule_id, catalog$courses$rule_id), ]
  title <- ifelse(is.na(course$rule_id), rules$label,
    paste0(course$subject_course, " — ", course$course_title, " (", course$credits, " credits)"))
  amount <- ifelse(rules$operator == "choose_n",
    paste0(" ", rules$minimum, ifelse(rules$minimum == "1", " option", " options")),
    ifelse(rules$operator == "credits", paste0(" ", rules$minimum, " credits"), ""))
  target <- ifelse(nzchar(rules$target_course), paste0(" [for ", rules$target_course, "]"), "")
  grade <- ifelse(nzchar(rules$min_grade), paste0("; minimum grade ", rules$min_grade), "")
  detail <- ifelse(nzchar(rules$detail), paste0(". ", rules$detail), "")
  conflict <- ifelse(rules$review_status == "conflict", " [SOURCE CONFLICT]", "")
  rules$text <- paste0(title, target, ": ", unname(phrases[rules$operator]), amount, grade, detail,
                       conflict, recycle0 = TRUE)

  # File order is not assumed to be a pre-order traversal.
  preorder <- function(id) {
    children <- rules$rule_id[rules$parent_id == id]
    c(id, unlist(lapply(children, preorder), use.names = FALSE))
  }
  ordered <- unlist(lapply(rules$rule_id[!nzchar(rules$parent_id)], preorder), use.names = FALSE)
  rules[match(ordered, rules$rule_id), ]
}

#' Classify a course once for descriptive pathways, never as degree fulfillment
#'
#' @param groups Keyed by course: `subject_course`, `group_id`, `group_label`
#'   (course_path_roles()). A course it does not name is unmapped.
attach_pathway_groups <- function(rows, groups) {
  missing <- setdiff(c("subject_course", "group_id", "group_label"), names(groups))
  if (length(missing)) stop("[degree-requirements.R] Course path grouping missing: ", paste(missing, collapse = ", "))
  groups <- groups[c("subject_course", "group_id", "group_label")]
  if (anyNA(groups) || any(!nzchar(as.matrix(groups)))) stop("[degree-requirements.R] Blank course path grouping field")
  if (anyDuplicated(groups$subject_course)) stop("[degree-requirements.R] A course has two course path groups")
  rows %>%
    left_join(groups, by = "subject_course", relationship = "many-to-one") %>%
    mutate(group_id = coalesce(group_id, "unmapped"),
           group_label = coalesce(group_label, "Unmapped coursework"))
}

#' What each course is to a population, the groups of the course grid
#'
#' Course paths group a population's courses by what each is to these
#' students, not by subject family. A course is the first of these it is:
#' one of their department's subjects; one their degree plan names, as a
#' requirement or one option of a choice; a Gen Ed course; anything else.
#' PSYC 1110 for Psychology majors is their department's, not Gen Ed.
COURSE_PATH_ROLES <- c(
  department = "Their department's courses",
  plan = "Named in their degree plan",
  gen_ed = "Gen Ed",
  other = "Everything else"
)

#' @param course_ids Every course id a path can hold (`cedar_courses$course_id`).
#' @param department_subjects The subject codes of the population's departments
#'   (resolve_pathways_focal_subjects()).
#' @param plan_courses Course ids their degree plans name as required
#'   (degree_plan_course_marks()).
#' @param gen_ed_courses Course ids in the Gen Ed curriculum.
#' @return One row per course id: `subject_course`, `group_id` (a name of
#'   COURSE_PATH_ROLES), `group_label`.
course_path_roles <- function(course_ids, department_subjects, plan_courses, gen_ed_courses) {
  ids <- unique(as.character(course_ids[!is.na(course_ids)]))
  role <- dplyr::case_when(
    sub(" .*", "", ids) %in% department_subjects ~ "department",
    ids %in% plan_courses ~ "plan",
    ids %in% gen_ed_courses ~ "gen_ed",
    TRUE ~ "other")
  tibble::tibble(subject_course = ids, group_id = role, group_label = unname(COURSE_PATH_ROLES[role]))
}

# The order course path groups run in: those `group_order` names, in its
# order, then any other by label.
path_group_levels <- function(rows, group_order) {
  groups <- distinct(rows, group_id, group_label)
  rest <- groups[!groups$group_id %in% group_order, ]
  c(intersect(group_order, groups$group_id), rest$group_id[order(rest$group_label)])
}

#' One kind of arrival's course paths
#'
#' get_grouped_student_paths() given arrivals keys every table by
#' `entry_type`; the grid, the course table and the page read one at a time.
#'
#' @param paths get_grouped_student_paths() output, split by arrival.
#' @param entry_type "first_time" or "transfer".
#' @return `paths` with only that arrival's rows, `entry_type` dropped,
#'   `meta$n_observed` that arrival's students and `meta$entry_type` set. An
#'   arrival with no students has no rows.
path_entry_slice <- function(paths, entry_type) {
  if (!isTRUE(paths$meta$split_entry)) stop("[degree-requirements.R] These course paths were not split by arrival")
  if (length(entry_type) != 1L || !entry_type %in% c("first_time", "transfer")) {
    stop("[degree-requirements.R] entry_type must be first_time or transfer")
  }
  keep <- function(df) df[df$entry_type %in% entry_type, setdiff(names(df), "entry_type")]
  for (part in c("cells", "courses", "subjects")) paths[[part]] <- keep(paths[[part]])
  paths$meta$n_observed <- unname(paths$meta$n_observed_by_entry[[entry_type]])
  paths$meta$entry_type <- entry_type
  paths
}

#' The course grid: a group's share of a term's students, with what they took in it
#'
#' Reads get_grouped_student_paths(): its cells (a group's share of a
#' campus's students in one enrolled term, and how many courses and subjects
#' they took in it) and its courses and subjects (already past the small-cell
#' guards). A cell lists its `n_top` most-taken courses, or for a group in
#' `by_subject` its most-taken subjects, and counts the rest, those too small
#' to list included; a suppressed cell lists and counts nothing.
#'
#' @param paths get_grouped_student_paths() output, one arrival at a time
#'   (path_entry_slice()) when it was split.
#' @param n_top The most courses or subjects a cell lists.
#' @param by_subject Group ids whose cells list subjects, not courses.
#' @param group_order Group ids in the order the rows run; a group not named
#'   follows, by label.
#' @return list(`cells`: `campus`, `group_id`, `group_label`, `relative_term`,
#'   `n_eligible`, `n_students`, `pct_students`, `band_suppressed`,
#'   `suppressed`, `detail` ("course" or "subject"), `n_items`, `n_shown`,
#'   `n_more`; `items`: `campus`, `group_id`, `relative_term`, `rank`,
#'   `detail`, `item` (a course or a subject code), `n_students`,
#'   `pct_students`; `meta`: `paths$meta` with `n_top` and `by_subject`).
degree_path_course_grid <- function(paths, n_top = 3L, by_subject = "other", group_order = names(COURSE_PATH_ROLES)) {
  if (length(n_top) != 1L || !is.finite(n_top) || n_top < 1 || n_top != floor(n_top)) {
    stop("[degree-requirements.R] n_top must be a whole number of at least 1")
  }
  if (!is.character(by_subject)) stop("[degree-requirements.R] by_subject must name group ids")
  if ("entry_type" %in% names(paths$cells)) {
    stop("[degree-requirements.R] Course grid reads one arrival at a time: path_entry_slice() first")
  }
  term_cols <- c("campus", "relative_term", "group_id", "n_students", "pct_students")
  for (need in list(list(paths$cells, c("campus", "relative_term", "group_id", "group_label", "n_eligible",
                                        "n_students", "pct_students", "band_suppressed", "suppressed",
                                        "n_courses", "n_subjects"), "cells"),
                    list(paths$courses, c(term_cols, "subject_course"), "courses"),
                    list(paths$subjects, c(term_cols, "subject_code"), "subjects"))) {
    missing <- setdiff(need[[2]], names(need[[1]]))
    if (length(missing)) stop("[degree-requirements.R] Course grid ", need[[3]], " missing: ", paste(missing, collapse = ", "))
  }
  items <- bind_rows(
    paths$courses %>% filter(!group_id %in% by_subject) %>%
      transmute(campus, group_id, relative_term, detail = "course", item = subject_course, n_students, pct_students),
    paths$subjects %>% filter(group_id %in% by_subject) %>%
      transmute(campus, group_id, relative_term, detail = "subject", item = subject_code, n_students, pct_students)) %>%
    arrange(campus, relative_term, group_id, desc(n_students), item) %>%
    group_by(campus, relative_term, group_id) %>%
    mutate(rank = row_number()) %>%
    ungroup() %>%
    filter(rank <= n_top) %>%
    select(campus, group_id, relative_term, rank, detail, item, n_students, pct_students)
  shown <- items %>% count(campus, relative_term, group_id, name = "n_shown")
  levels <- path_group_levels(paths$cells, group_order)
  cells <- paths$cells %>%
    left_join(shown, by = c("campus", "relative_term", "group_id")) %>%
    mutate(detail = if_else(group_id %in% by_subject, "subject", "course"),
           n_items = if_else(detail == "subject", n_subjects, n_courses),
           n_shown = coalesce(n_shown, 0L),
           n_more = if_else(suppressed, NA_integer_, n_items - n_shown)) %>%
    select(campus, group_id, group_label, relative_term, n_eligible, n_students, pct_students,
           band_suppressed, suppressed, detail, n_items, n_shown, n_more) %>%
    arrange(campus, match(group_id, levels), relative_term)
  list(cells = cells, items = items,
       meta = c(paths$meta, list(n_top = as.integer(n_top), by_subject = by_subject)))
}

#' The courses inside the groups, one row per campus and course, a column per term
#'
#' Reads get_grouped_student_paths()'s `courses` (already past its small-cell
#' guards) and turns its campus x term x course rows into a matrix: what share
#' of a campus's students in each enrolled term took the course.
#'
#' @param paths get_grouped_student_paths() output.
#' @param group_id A group's id, or "all".
#' @param descriptions Optional: one row per `subject_course` with columns
#'   that describe it (`describe_courses()`, with `in_plan` joined), carried
#'   onto each row after `subject_course`.
#' @return Tibble: `campus`, `group_id`, `group_label`, `subject_course`,
#'   `peak_pct` (the course's largest share in any term), then for each term
#'   k in 1..`paths$meta$max_terms`, `term_k` (percent of that campus's
#'   students that term, NA where the course had too few) and `n_k` (its
#'   students). Rows run by group, campus, then largest share first.
degree_path_course_table <- function(paths, group_id = "all", descriptions = NULL,
                                     group_order = names(COURSE_PATH_ROLES)) {
  needed <- c("campus", "relative_term", "group_id", "group_label", "subject_course", "n_students", "pct_students")
  missing <- setdiff(needed, names(paths$courses))
  if (length(missing)) stop("[degree-requirements.R] Course detail missing: ", paste(missing, collapse = ", "))
  if ("entry_type" %in% names(paths$courses)) {
    stop("[degree-requirements.R] Course table reads one arrival at a time: path_entry_slice() first")
  }
  terms <- seq_len(paths$meta$max_terms)
  courses <- if (identical(group_id, "all")) paths$courses else paths$courses[paths$courses$group_id == group_id, ]
  if (any(!courses$relative_term %in% terms)) stop("[degree-requirements.R] Course detail past max_terms")
  key <- c("campus", "group_id", "group_label", "subject_course")
  wide <- courses %>%
    select(all_of(key), relative_term, n_students, pct_students) %>%
    tidyr::pivot_wider(id_cols = all_of(key), names_from = relative_term, values_from = c(pct_students, n_students),
                       names_glue = "{ifelse(.value == 'pct_students', 'term', 'n')}_{relative_term}")
  for (k in terms) for (col in paste0(c("term_", "n_"), k)) {
    if (!col %in% names(wide)) wide[[col]] <- if (startsWith(col, "n_")) NA_integer_ else NA_real_
  }
  pct_cols <- paste0("term_", terms)
  wide$peak_pct <- if (nrow(wide)) apply(as.matrix(wide[pct_cols]), 1, max, na.rm = TRUE) else numeric(0)
  table <- wide %>%
    select(all_of(key), peak_pct, all_of(as.vector(rbind(pct_cols, paste0("n_", terms))))) %>%
    arrange(match(group_id, path_group_levels(courses, group_order)), campus, desc(peak_pct), subject_course)
  if (is.null(descriptions)) return(table)
  if (!"subject_course" %in% names(descriptions) || anyDuplicated(descriptions$subject_course) > 0L) {
    stop("[degree-requirements.R] descriptions must hold one row per subject_course")
  }
  # CAMPUS_ROLLUP: a description is the course's, the same on every campus.
  table %>%
    left_join(descriptions, by = "subject_course") %>%
    relocate(all_of(setdiff(names(descriptions), "subject_course")), .after = subject_course)
}

#' Schedule one selected route using prerequisite timing and authored semester floors
#'
#' Metadata only: no transcript, admission, availability or degree-audit
#' inference. Courses are placed by prerequisite timing, course-count
#' conditions, the upper-level planning stage and the credit maximum; other
#' degree work then fills each semester toward the usual load.
build_degree_roadmap <- function(catalog, roadmaps, catalog_id, math_start, english_start) {
  if (length(catalog_id) != 1L || !catalog_id %in% catalog$catalogs$catalog_id) {
    stop("[degree-requirements.R] Select one known degree")
  }
  if (length(math_start) != 1L || length(english_start) != 1L) {
    stop("[degree-requirements.R] Select one starting point per subject")
  }
  policy <- roadmaps$plans[roadmaps$plans$catalog_id == catalog_id, ]
  if (nrow(policy) != 1L) stop("[degree-requirements.R] Select a degree with planning rules")

  starts <- c(math = math_start, english = english_start)
  entry <- resolve_degree_entry_routes(roadmaps, catalog_id, starts)
  nodes <- prepare_degree_roadmap_nodes(roadmaps$nodes, catalog_id, unlist(entry$routes),
                                        as.integer(policy$upper_level_from_semester),
                                        as.integer(policy$senior_level_from_semester),
                                        rbind(roadmaps$courses[c("catalog_id", "node_id", "subject_course")],
                                              roadmaps$options[c("catalog_id", "node_id", "subject_course")]))
  nodes$component_count <- vapply(seq_len(nrow(nodes)), function(i) as.integer(max(1L,
    sum(roadmaps$courses$catalog_id == nodes$catalog_id[i] & roadmaps$courses$node_id == nodes$node_id[i]))), integer(1))
  # Shared entry courses omitted by placement are already satisfied for this scenario.
  links <- roadmaps$links[roadmaps$links$catalog_id %in% c("*", catalog_id), ]
  links <- links[links$from %in% nodes$node_id & links$to %in% nodes$node_id, ]
  conditions <- attach_degree_condition_evidence(
    roadmaps$conditions[roadmaps$conditions$catalog_id == catalog_id, ], catalog)

  schedule <- schedule_degree_roadmap(nodes, links, conditions, as.numeric(policy$max_load))
  nodes <- schedule$nodes
  nodes$moved <- nodes$semester > nodes$base_semester & nodes$catalog_id == catalog_id
  nodes <- assign_degree_roadmap_rows(nodes)
  nodes$family_row <- nodes$row
  nodes <- nodes[order(nodes$semester, match(nodes$track, c("math", "english", "main")), nodes$base_semester), ]
  terms <- allocate_degree_semester_credits(nodes, schedule$loads, policy, entry$completed_credits)
  layout <- layout_degree_roadmap_bands(nodes,
    build_degree_allowance_slots(terms, as.numeric(policy$allowance_slot_credits)))
  nodes <- layout$nodes
  allowances <- layout$slots

  metrics <- get_degree_chain_metrics(nodes, links, conditions)
  nodes <- cbind(nodes, metrics[match(nodes$node_id, metrics$node_id), setdiff(names(metrics), "node_id")])
  nodes <- attach_degree_roadmap_evidence(nodes, roadmaps, catalog, catalog_id)
  cedar_debug("[degree-requirements.R] ", catalog_id, ": ", nrow(nodes), " courses over ",
              nrow(terms), " semesters (math ", math_start, ", English ", english_start, ").")

  list(catalog = catalog$catalogs[match(catalog_id, catalog$catalogs$catalog_id), ],
    nodes = nodes, allowances = allowances, links = links, conditions = conditions,
    terms = terms, starts = starts, policy = policy,
    degree_credits = as.numeric(policy$degree_credit_target),
    preparation_credits = sum(nodes$credits[nodes$kind == "preparation"]),
    completed_credits = entry$completed_credits,
    n_preparation = sum(nodes$kind == "preparation"), n_moved = sum(nodes$moved),
    math_target = nodes[nodes$node_id == tail(entry$routes$math, 1), ])
}

#' The entry courses each starting point adds, and the degree credit it already earned
#'
#' Math placement resolves per program: a statistics major never inherits the
#' calculus sequence. English routes are shared by every program.
resolve_degree_entry_routes <- function(roadmaps, catalog_id, starts) {
  routes <- list()
  completed_credits <- 0
  for (track in names(starts)) {
    start <- roadmaps$starts[roadmaps$starts$track == track & roadmaps$starts$start_id == starts[[track]], ]
    if (nrow(start) != 1L) stop("[degree-requirements.R] Select a known ", track, " starting point")
    route <- start$node_ids
    if (track == "math") {
      math_routes <- roadmaps$math_routes
      route <- math_routes$node_ids[math_routes$catalog_id == catalog_id & math_routes$start_id == starts[[track]]]
      if (length(route) != 1L) stop("[degree-requirements.R] Select a known program math starting route")
    }
    routes[[track]] <- degree_split_ids(route)
    completed_credits <- completed_credits + as.numeric(start$completed_degree_credits)
  }
  list(routes = routes, completed_credits = completed_credits)
}

#' The program's tiles plus the shared entry courses its routes use, typed for scheduling
#'
#' @param codes The course codes behind each tile (`catalog_id`, `node_id`,
#'   `subject_course`): its components, or a choice's options. A tile whose
#'   codes are all in the highest undergraduate band (`course_is_senior_level()`)
#'   waits for `senior_start`.
prepare_degree_roadmap_nodes <- function(nodes, catalog_id, entry_ids, upper_start, senior_start, codes) {
  nodes <- nodes[nodes$catalog_id == catalog_id | (nodes$catalog_id == "*" & nodes$node_id %in% entry_ids), ]
  nodes$credits <- as.numeric(nodes$credits)
  nodes$base_semester <- as.integer(nodes$semester)
  key <- paste(codes$catalog_id, codes$node_id)
  nodes$senior_level <- vapply(paste(nodes$catalog_id, nodes$node_id), function(k) {
    own <- codes$subject_course[key == k]
    length(own) > 0L && all(course_is_senior_level(own))
  }, logical(1), USE.NAMES = FALSE)
  # An authored planning preference, distinct from catalog prerequisites. Choice
  # groups carry explicit levels; a display label is never parsed for one. An
  # elective slot with no codes carries its band in its authored semester.
  nodes$earliest_semester <- pmax(nodes$base_semester, ifelse(nodes$course_level == "upper", upper_start, 1L),
                                  ifelse(nodes$senior_level, senior_start, 1L))
  nodes$semester <- nodes$base_semester
  nodes$bundle <- nodes$bundle == "1"
  nodes
}

attach_degree_condition_evidence <- function(conditions, catalog) {
  evidence <- catalog$evidence[match(conditions$evidence_id, catalog$evidence$evidence_id), ]
  for (field in c("section", "quote", "source_url")) conditions[[field]] <- evidence[[field]]
  conditions
}

#' Place each course in the earliest semester its constraints allow
#'
#' A course is ready once every prerequisite is placed and each of its
#' course-count conditions has enough pool members placed. Foundation courses
#' go first and file order breaks ties. A course then waits for its
#' prerequisites (a "before" link adds a semester), for the earliest qualifying
#' pool completions, and for a semester with room under `max_load`.
#' @return list(nodes with `semester` set, loads = credits per semester).
schedule_degree_roadmap <- function(nodes, links, conditions, max_load) {
  # A threshold over a pool is not an AND edge from every possible member.
  count_conditions <- conditions[conditions$kind == "course_count", ]
  pools <- lapply(count_conditions$eligible_node_ids, degree_split_ids)
  pool_minimums <- as.integer(count_conditions$minimum)
  pool_met <- function(id, scheduled) {
    own <- which(count_conditions$node_id == id)
    all(vapply(own, function(k) sum(pools[[k]] %in% scheduled) >= pool_minimums[k], logical(1)))
  }

  unscheduled <- nodes$node_id
  loads <- numeric(0)
  while (length(unscheduled)) {
    scheduled <- setdiff(nodes$node_id, unscheduled)
    ready <- setdiff(unscheduled, links$to[links$from %in% unscheduled])
    ready <- ready[vapply(ready, pool_met, logical(1), scheduled = scheduled)]
    if (!length(ready)) {
      stop("[degree-requirements.R] Cycle or unsatisfied course-count condition in selected roadmap")
    }
    ready <- ready[order(nodes$earliest_semester[match(ready, nodes$node_id)])]
    id <- ready[1]
    i <- match(id, nodes$node_id)

    semester <- nodes$earliest_semester[i]
    incoming <- links[links$to == id, ]
    if (nrow(incoming)) {
      prerequisite_terms <- nodes$semester[match(incoming$from, nodes$node_id)]
      semester <- max(semester, prerequisite_terms + as.integer(incoming$timing == "before"))
    }
    # Use the earliest qualifying completions in the actual scheduled scenario.
    for (k in which(count_conditions$node_id == id)) {
      qualifying_terms <- sort(nodes$semester[match(intersect(pools[[k]], scheduled), nodes$node_id)])
      semester <- max(semester, qualifying_terms[pool_minimums[k]] + 1L)
    }
    while (semester <= length(loads) && loads[semester] + nodes$credits[i] > max_load) {
      semester <- semester + 1L
    }
    if (semester > length(loads)) loads <- c(loads, rep(0, semester - length(loads)))
    loads[semester] <- loads[semester] + nodes$credits[i]
    nodes$semester[i] <- semester
    unscheduled <- setdiff(unscheduled, id)
  }
  list(nodes = nodes, loads = loads)
}

#' Per-semester credits: shown courses plus other degree work
#'
#' Other degree work fills each semester toward the usual load first; the
#' permitted maximum absorbs the remainder. The horizon grows with the workload
#' rather than forcing the baseline number of semesters.
allocate_degree_semester_credits <- function(nodes, loads, policy, completed_credits) {
  normal_load <- as.numeric(policy$normal_load)
  max_load <- as.numeric(policy$max_load)
  degree_credits <- as.numeric(policy$degree_credit_target)
  upper_start <- as.integer(policy$upper_level_from_semester)
  preparation_credits <- sum(nodes$credits[nodes$kind == "preparation"])
  workload <- degree_credits - completed_credits + preparation_credits
  horizon <- max(as.integer(policy$baseline_semesters), nodes$semester, ceiling(workload / max_load))
  loads <- c(loads, rep(0, horizon - length(loads)))

  unallocated <- degree_credits - completed_credits - sum(nodes$credits[nodes$kind != "preparation"])
  if (unallocated < 0) stop("[degree-requirements.R] Shown degree courses exceed the planning credit target")
  other <- numeric(horizon)
  for (limit in c(normal_load, max_load)) {
    for (semester in seq_len(horizon)) {
      amount <- min(unallocated, max(0, limit - loads[semester]))
      other[semester] <- other[semester] + amount
      loads[semester] <- loads[semester] + amount
      unallocated <- unallocated - amount
    }
  }
  if (unallocated > 0) stop("[degree-requirements.R] Planning workload exceeds the available semester budget")

  semesters <- seq_len(horizon)
  data.frame(semester = semesters, known_credits = loads - other, other_credits = other,
    planned_credits = loads, year = ceiling(semesters / 2),
    other_phase = ifelse(semesters < upper_start, "foundation", "advanced"))
}

#' Align authored course families after scheduling; never change their semesters
#'
#' Math and writing rows are reserved. Other families may share a row only
#' outside each other's full semester span, so gaps inside a sequence remain
#' visible.
assign_degree_roadmap_rows <- function(nodes) {
  families <- unique(nodes$row_group)
  foundation <- intersect(c("math", "writing"), families)
  families <- c(foundation, setdiff(families, foundation))
  row_spans <- list()
  n_reserved <- 0L
  nodes$row <- integer(nrow(nodes))
  for (family in families) {
    members <- which(nodes$row_group == family)
    # A family can contain parallel courses. The first, second, ... course of the
    # family in each semester go to separate rows rather than overlapping.
    slot <- ave(nodes$semester[members], nodes$semester[members], FUN = seq_along)
    for (subrow in seq_len(max(slot))) {
      ids <- members[slot == subrow]
      span <- seq.int(min(nodes$semester[ids]), max(nodes$semester[ids]))
      if (family %in% foundation) {
        row <- length(row_spans) + 1L
      } else {
        row <- n_reserved + 1L
        while (row <= length(row_spans) && any(span %in% row_spans[[row]])) row <- row + 1L
      }
      if (row > length(row_spans)) row_spans[[row]] <- integer()
      row_spans[[row]] <- c(row_spans[[row]], span)
      nodes$row[ids] <- row
    }
    if (family %in% foundation) n_reserved <- length(row_spans)
  }
  nodes
}

#' Break every semester's planning allowance into course-sized slots without adding credit
#'
#' Later semesters get cards too, the same size as a course, so elective and
#' minor space is not overlooked. Suggestions have no prerequisite edges and
#' never become catalog requirement nodes.
build_degree_allowance_slots <- function(terms, slot_credits) {
  slots <- data.frame(node_id = character(), semester = integer(), credits = numeric(), row = integer(),
    purpose = character())
  for (i in which(terms$other_credits > 0)) {
    semester <- terms$semester[i]
    unallocated <- terms$other_credits[i]
    index <- 0L
    while (unallocated > 0) {
      # Permit a one-credit extension of a usual slot (e.g. 3 + 4), while
      # leaving small remainders explicit rather than rounding the budget up.
      amount <- if (unallocated <= slot_credits + 1) unallocated else slot_credits
      index <- index + 1L
      slots[nrow(slots) + 1L, ] <- list(paste0("allowance-", semester, "-", index), semester, amount, index, "elective")
      unallocated <- unallocated - amount
    }
  }
  slots
}

#' Stack the board's bands: Gen Ed, math and writing, electives, then the program
#'
#' Read top-left to bottom-right, the board moves from breadth to the major's
#' upper-level work. Math and writing are early work and stay near Gen Ed;
#' elective space is mostly later and sits just above the program's courses.
#' Rows are shared across semesters, so each band is as tall as its fullest
#' semester. `family_row` is the row from `assign_degree_roadmap_rows()`, whose
#' math and writing rows come first. Layout never changes a semester or a credit.
layout_degree_roadmap_bands <- function(nodes, slots) {
  gen_ed <- slots$purpose == "gen_ed"
  position <- ave(seq_along(gen_ed), slots$semester, gen_ed, FUN = seq_along)
  n_gen_ed <- max(c(0L, position[gen_ed]))
  n_elective <- max(c(0L, position[!gen_ed]))
  foundation <- nodes$row_group %in% c("math", "writing")
  n_foundation <- max(c(0L, nodes$family_row[foundation]))
  slots$row <- as.integer(ifelse(gen_ed, position, n_gen_ed + n_foundation + position))
  nodes$row <- as.integer(nodes$family_row + n_gen_ed + ifelse(foundation, 0L, n_elective))
  list(nodes = nodes, slots = slots)
}

degree_semester_seasons <- function(semesters, start_season) {
  if (length(start_season) != 1L || !start_season %in% c("fall", "spring")) {
    stop("[degree-requirements.R] Select a fall or spring starting semester")
  }
  second <- if (start_season == "fall") "spring" else "fall"
  ifelse(semesters %% 2L == 1L, start_season, second)
}

#' Prerequisite burden and downstream reach on the selected route, not readiness
#'
#' Counts unique direct and indirect prerequisite courses (a lecture/lab pair
#' counts twice), the longest chain of earlier semesters, and the courses that
#' depend on each one. `upstream_ids` / `downstream_ids` carry the same chains
#' to the browser, which draws them without walking the graph itself.
get_degree_chain_metrics <- function(nodes, links, conditions = NULL) {
  ids <- nodes$node_id
  ancestors <- descendants <- stats::setNames(vector("list", length(ids)), ids)
  depth_before <- depth_after <- stats::setNames(integer(length(ids)), ids)
  unvisited <- ids
  topological <- character()
  while (length(unvisited)) {
    ready <- setdiff(unvisited, links$to[links$from %in% unvisited])
    if (!length(ready)) stop("[degree-requirements.R] Cycle in selected prerequisite route")
    for (id in ready) {
      incoming <- links[links$to == id, ]
      ancestors[[id]] <- unique(c(incoming$from, unlist(ancestors[incoming$from], use.names = FALSE)))
      if (nrow(incoming)) {
        depth_before[[id]] <- max(depth_before[incoming$from] + as.integer(incoming$timing == "before"))
      }
    }
    topological <- c(topological, ready)
    unvisited <- setdiff(unvisited, ready)
  }
  for (id in rev(topological)) {
    outgoing <- links[links$from == id, ]
    descendants[[id]] <- unique(c(outgoing$to, unlist(descendants[outgoing$to], use.names = FALSE)))
    if (nrow(outgoing)) {
      depth_after[[id]] <- max(depth_after[outgoing$to] + as.integer(outgoing$timing == "before"))
    }
  }

  # A lecture/lab pair occupies one graph node but represents two actual courses.
  weights <- stats::setNames(if ("component_count" %in% names(nodes)) as.integer(nodes$component_count) else ifelse(nodes$bundle, 2L, 1L), ids)
  n_prerequisites <- unname(vapply(ancestors, function(chain) sum(weights[chain]), integer(1)))
  n_direct <- vapply(ids, function(id) sum(weights[links$from[links$to == id]]), integer(1), USE.NAMES = FALSE)
  n_downstream <- unname(vapply(descendants, function(chain) sum(weights[chain]), integer(1)))
  n_conditions <- vapply(ids, function(id) sum(conditions$node_id == id), integer(1), USE.NAMES = FALSE)
  data.frame(node_id = ids, n_prerequisites = n_prerequisites, n_direct = n_direct,
    prereq_depth = unname(depth_before), n_downstream = n_downstream,
    chain_terms = unname(depth_before + depth_after + 1L), n_conditions = n_conditions,
    upstream_ids = unname(vapply(ancestors, paste, character(1), collapse = "|")),
    downstream_ids = unname(vapply(descendants, paste, character(1), collapse = "|")),
    planning_level = case_when(
      nodes$kind == "choice" ~ "unresolved",
      n_prerequisites == 0L & n_conditions > 0L ~ "conditional",
      n_prerequisites == 0L ~ "green",
      n_prerequisites <= 2L ~ "yellow",
      TRUE ~ "red"))
}

#' Resolve why a tile is present against a year-specific program or requisite citation
attach_degree_roadmap_evidence <- function(nodes, roadmaps, catalog, catalog_id) {
  basis <- roadmaps$basis[roadmaps$basis$catalog_id == catalog_id, ]
  basis <- basis[match(nodes$node_id, basis$node_id), ]
  evidence <- catalog$evidence[match(basis$evidence_id, catalog$evidence$evidence_id), ]
  if (anyNA(basis$node_id) || anyNA(evidence$evidence_id)) {
    stop("[degree-requirements.R] Missing roadmap provenance")
  }
  nodes$basis <- basis$basis
  nodes$basis_explanation <- basis$explanation
  for (field in c("section", "quote", "source_url", "catalog_year", "retrieved_on", "review_status", "note")) {
    nodes[[paste0("evidence_", field)]] <- evidence[[field]]
  }
  nodes
}
