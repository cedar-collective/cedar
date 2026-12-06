# graduation-dashboard.R — the payload for Bird's Eye > Graduation
#
# Where do students leave without a degree, and how far along were they?
# get_exit_credits() (cones/exit-credits.R) answers it; this file scopes it
# for the page, picks out the students who were far along (one of the three
# groups a tab of the page follows, `opt$group`; or, for a department's
# summary, `opt$line` credits or more), counts them by last term, college,
# department and major, and holds the page's sentences, tables and charts. One text rendering,
# format_graduation_dashboard(), is the only place a number is rounded.
#
# Two sources of credits, kept apart. A student who left is placed by their
# stamped total on their last term's row: the one sanctioned read of that
# field (field-reliability.md, "A student who has stopped"), which holds
# credit from before the class lists begin. The students who reached the line
# and what happened to them (get_credit_crossings()) are placed by the running
# timeline, which can read only the students whose record it holds whole, and
# says how many it cannot. No rate mixes the two.
#
#   build_graduation_dashboard()   the payload
#   graduation_scope_parts()       the part of it the credit line does not change
#   graduation_default_scope(), graduation_page_scope(), graduation_page_opt()
#                                  the page's scope: where it opens, one form of it
#   graduation_dept_scope()        a department's summary on Dept Trends
#   graduation_line_basis(), graduation_line_words()   a credit line's basis and name
#   graduation_far_words()         the far-along students a payload counts, in words
#   graduation_headline()          the lead sentence
#   graduation_band_table()        each band with its standing counts
#   graduation_required_table()    each plan's required courses, counted
#   graduation_required_shares()   one plan's courses as shares of who took each here
#   graduation_credit_source_note(), graduation_required_lead(), graduation_plan_note()
#   graduation_crossing_parts(), graduation_crossing_outcomes(), graduation_crossing_lead()
#   plot_exit_series(), plot_exit_required(),
#   plot_crossing_parts(), plot_crossing_outcomes()
#   format_graduation_dashboard()  the text preview

# The credit lines a student is followed from and what each counts: the lines
# the three groups begin at (GRADUATION_GROUPS, R/lists/aid_progress.R). 90 and
# 120 earned are how far along a degree; 160 attempted is the general standard
# for aid. A line is named by its number, so no two share one.
GRADUATION_LINES <- tibble::tibble(line = GRADUATION_GROUPS$line, basis = GRADUATION_GROUPS$basis)

#' The credits a line of the Graduation page counts
#' @param line One of `GRADUATION_LINES$line`.
#' @return "earned" or "attempted".
graduation_line_basis <- function(line) {
  basis <- GRADUATION_LINES$basis[GRADUATION_LINES$line %in% line]
  if (length(line) != 1L || length(basis) != 1L) {
    stop("[graduation-dashboard.R] ", paste(line, collapse = ", "), " is not one of the page's credit lines (",
         paste(GRADUATION_LINES$line, collapse = ", "), ").", call. = FALSE)
  }
  basis
}

#' A credit line as the page names it: "90 earned credits"
#' @param line,basis The line and its basis.
graduation_line_words <- function(line, basis = graduation_line_basis(line)) paste(line, basis, "credits")

#' The far-along students a payload counts, in words
#'
#' @param meta A [build_graduation_dashboard()] payload's `meta`.
#' @return The group's own words for a payload built for a group
#'   ([graduation_group_words()]); the three groups' together for one built
#'   for all of them (a department's summary); "90 earned credits or more"
#'   for one built for a line.
graduation_far_words <- function(meta) {
  group <- meta[["group"]]
  if (length(group) == 1L) return(graduation_group_words(group))
  if (length(group) > 1L) {
    return(paste(NEAR_DEGREE_CREDITS, "earned credits or more, or", EXIT_CREDIT_CEILING, "attempted credits or more"))
  }
  paste(graduation_line_words(meta$line, meta$basis), "or more")
}

# The moments a fall class is read at: regular terms since entering.
GRADUATION_PACE_STEPS <- c("second" = 2L, "third" = 4L, "fourth" = 6L, "fifth" = 8L)
# How many regular terms each class is followed for (six years).
GRADUATION_PACE_TERMS <- 12L
# A class's parts at a step, in drawing order: the cone's column, the label.
# Transfer classes are followed by the credits they brought: lower edges.
GRADUATION_ARRIVAL_BREAKS <- c(30, 60)
GRADUATION_PACE_PARTS <- c(
  n_degree = "Awarded a degree",
  n_four_year = "Enrolled, on pace for four years",
  n_six_year = "Enrolled, on pace for six years",
  n_slower = "Enrolled, slower than that",
  n_credits_unknown = "Enrolled, earlier credits not on record",
  n_gone = "Not enrolled")

#' Each fall's entering classes, year by year: still here, and at what pace
#'
#' The first-time class, and the new transfer students in one table per band
#' of credits brought (`GRADUATION_ARRIVAL_BREAKS`), each followed
#' `GRADUATION_PACE_TERMS` regular terms by get_entering_class_retention()
#' with `DEGREE_PACE_TERM_CREDITS`.
#'
#' @param student_terms,degrees,programs The loaded tables.
#' @param opt `data_edges` (required), `student_level`, `campus`, `min_n`.
#' @return list(`pace` (the first-time classes), `transfer` (named by band)).
build_class_pace <- function(student_terms, degrees, programs, opt = list()) {
  scope <- list(term_type = "fall", student_level = opt$student_level, campus = opt$campus,
                n_terms = GRADUATION_PACE_TERMS, min_n = as.integer(opt$min_n %||% 30L),
                data_edges = opt$data_edges, pace = DEGREE_PACE_TERM_CREDITS)
  pace <- get_entering_class_retention(student_terms, degrees, c(scope, list(entry = "first_time")), programs)
  attr(pace, "started") <- "first_time"
  bands <- exit_credit_band_labels(GRADUATION_ARRIVAL_BREAKS)
  edges <- c(0, GRADUATION_ARRIVAL_BREAKS, Inf)
  transfer <- stats::setNames(lapply(seq_along(bands), function(i) {
    t <- get_entering_class_retention(student_terms, degrees,
                                      c(scope, list(entry = "transfer", arrival_credits = edges[c(i, i + 1L)])), programs)
    attr(t, "started") <- "transfer"
    attr(t, "arrival_band") <- bands[[i]]
    t
  }), bands)
  list(pace = pace, transfer = transfer)
}

#' The scope the Graduation page opens on
#'
#' The controls' starting values. The page's UI and the startup preload both
#' read them here, so what is built ahead is what the page first asks for.
#'
#' @param campuses The home campuses the page offers.
#' @return list(`level` (the level a bachelor's degree is earned at: the three
#'   groups are read against its credits), `campus`, `college` (NULL: every
#'   college), `groups`: the three groups, in the page's order).
graduation_default_scope <- function(campuses) {
  list(level = names(CEDAR_STUDENT_LEVEL_LABELS)[[1]], campus = intersect(CEDAR_CAMPUS_MAIN, campuses),
       college = NULL, groups = GRADUATION_GROUPS$group)
}

#' The colleges the Graduation page offers
#'
#' Every college a student-term's primary major is in, by name.
#' @param student_terms `cedar_student_terms`, with `primary_college_code`.
#' @param dims The dimension tables, to name the colleges.
#' @return College codes named "Name (CODE)", in order of name; a code the
#'   colleges file does not name is offered by its code.
graduation_college_choices <- function(student_terms, dims) {
  if (!"primary_college_code" %in% names(student_terms)) {
    stop("[graduation-dashboard.R] student_terms lacks primary_college_code (the loader attaches it).", call. = FALSE)
  }
  codes <- sort(unique(stats::na.omit(as.character(student_terms$primary_college_code))))
  names_ <- dplyr::coalesce(unname(college_code_names(dims)[codes]), codes)
  ord <- order(tolower(names_))
  stats::setNames(codes[ord], ifelse(names_[ord] == codes[ord], codes[ord], paste0(names_[ord], " (", codes[ord], ")")))
}

#' One scope of the Graduation page, in one form
#'
#' The controls as the browser sends them, or as the preload names them: one
#' level, the home campuses, colleges and departments sorted (none means every
#' one) and the credit line as a number, with the credits it counts. The same
#' campuses picked in another order are one scope, so they share one result.
#' The line students are followed from (`crossing_line`) is the page's own
#' line unless the caller names another, and what the students who reached
#' the line still had to pass is read only when asked for (`coursework_left`):
#' a department's summary does both ([graduation_dept_scope()]).
#'
#' @param level A student level code.
#' @param campus Home campus codes; NULL or empty for every campus.
#' @param line One of `GRADUATION_LINES$line`.
#' @param college College codes (the primary major's); NULL or empty for every college.
#' @param dept_code Department (unit) codes (the primary major's); NULL or
#'   empty for every department. The page has no department box: Dept Trends
#'   reads a department's scope ([graduation_dept_scope()]).
#' @param crossing_line One of `GRADUATION_LINES$line`: the line the students
#'   who reached it are followed from. Default `line`.
#' @param coursework_left TRUE to read what the students who reached `line`
#'   and went on to a degree still passed here ([get_coursework_to_degree()]).
#' @param group One of `GRADUATION_GROUPS$group`, for a tab of the Graduation
#'   page: the far-along students are the group's, and `line` and
#'   `crossing_line` are the line the group begins at, whatever was passed.
#'   Every group (a department's summary): the far-along students are those in
#'   any of the three, `line` is the first group's and `crossing_line` is as
#'   passed. NULL reads everyone at `line` or past it.
#' @return list(`level`, `campus`, `college`, `dept_code` (character, or NULL
#'   for every one), `line`, `basis`, `crossing_line`, `coursework_left`,
#'   `group`).
graduation_page_scope <- function(level, campus = NULL, line = GRADUATION_LINES$line[[1]], college = NULL,
                                  dept_code = NULL, crossing_line = line, coursework_left = FALSE, group = NULL) {
  level <- as.character(level)
  if (!is.null(group)) {
    group <- as.character(group)
    every <- setequal(group, GRADUATION_GROUPS$group) && !anyDuplicated(group)
    if (!(length(group) == 1L && group %in% GRADUATION_GROUPS$group) && !every) {
      stop("[graduation-dashboard.R] ", paste(group, collapse = ", "), " is not one of the page's groups, nor ",
           "all of them (", paste(GRADUATION_GROUPS$group, collapse = ", "), ").", call. = FALSE)
    }
    if (every) {
      # All three, in their order: far along from the first group's line.
      group <- GRADUATION_GROUPS$group
      line <- GRADUATION_GROUPS$line[[1]]
    } else {
      # A group is followed from the line it begins at.
      line <- GRADUATION_GROUPS$line[GRADUATION_GROUPS$group == group]
      crossing_line <- line
    }
  }
  line <- suppressWarnings(as.numeric(line))
  crossing_line <- suppressWarnings(as.numeric(crossing_line))
  if (length(level) != 1L || is.na(level) || !nzchar(level)) {
    stop("[graduation-dashboard.R] The Graduation page takes one student level.", call. = FALSE)
  }
  if (length(line) != 1L || !is.finite(line) || length(crossing_line) != 1L || !is.finite(crossing_line)) {
    stop("[graduation-dashboard.R] The Graduation page takes one credit line, a number.", call. = FALSE)
  }
  # Named for its basis: a number that is not one of the page's lines stops here.
  graduation_line_basis(crossing_line)
  one_form <- function(codes) {
    codes <- sort(unique(as.character(codes)))
    if (length(codes) > 0L) codes else NULL
  }
  list(level = level, campus = one_form(campus), college = one_form(college), dept_code = one_form(dept_code),
       line = line, basis = graduation_line_basis(line), crossing_line = crossing_line,
       coursework_left = isTRUE(coursework_left), group = group)
}

# The line its majors are followed from: the credits a bachelor's degree asks
# for. A major at that line with no degree is one who should have finished;
# one at the far-along line still has a year of the degree to go.
GRADUATION_DEPT_CROSSING_LINE <- DEGREE_CREDITS

#' The scope of a department's Graduation summary (Dept Trends)
#'
#' The department's undergraduate majors on every home campus, as Headcount
#' counts them: far along when in any of the three groups (from the first
#' group's line), with what the majors who reached that line still had to
#' pass, and followed from `GRADUATION_DEPT_CROSSING_LINE`. A student is the department's when their
#' primary major's department is, in the term in question (the last term, or
#' the term they reached a line).
#'
#' @param dept_code One department (unit) code.
#' @return [graduation_page_scope()] for it.
graduation_dept_scope <- function(dept_code) {
  dept_code <- as.character(dept_code)
  if (length(dept_code) != 1L || is.na(dept_code) || !nzchar(dept_code)) {
    stop("[graduation-dashboard.R] A department's summary takes one department code.", call. = FALSE)
  }
  graduation_page_scope(names(CEDAR_STUDENT_LEVEL_LABELS)[[1]], campus = NULL, dept_code = dept_code,
                        crossing_line = GRADUATION_DEPT_CROSSING_LINE, coursework_left = TRUE,
                        group = GRADUATION_GROUPS$group)
}

#' The options the Graduation page builds a scope under
#'
#' @param scope [graduation_page_scope()].
#' @param edges The data edges.
#' @return The `opt` [build_graduation_dashboard()] and
#'   [graduation_scope_parts()] take.
graduation_page_opt <- function(scope, edges) {
  list(student_level = scope$level, campus = scope$campus, college = scope$college, dept_code = scope$dept_code,
       line = scope$line, basis = scope$basis, crossing_line = scope$crossing_line,
       coursework_left = scope$coursework_left, group = scope[["group"]], data_edges = edges, class_pace = FALSE)
}

# The options the line-independent parts are built under: every option but the
# credit lines, the group and what is laid over them.
.graduation_scope_opt <- function(opt) {
  opt[sort(setdiff(names(opt), c("line", "basis", "crossing_line", "coursework_left", "group", "min_list",
                                 "class_pace")))]
}

#' The part of the Graduation payload the credit line does not change
#'
#' Who left and with how many credits ([get_exit_credits()]) depends on the
#' level, home campuses and colleges, not on the credit line. It is most of
#' the build's time, so the page builds it once for a scope and builds each
#' credit line over it (`build_graduation_dashboard(parts =)`).
#'
#' @param student_terms,programs,degrees,terms,opt As
#'   [build_graduation_dashboard()] takes them. `opt$line` is not read.
#' @return list(`exit`, `scope`: the options it was built under).
graduation_scope_parts <- function(student_terms, programs, degrees, terms, opt = list()) {
  list(exit = get_exit_credits(student_terms, programs, degrees, terms, opt), scope = .graduation_scope_opt(opt))
}

#' The payload for Bird's Eye > Graduation
#'
#' @param student_terms,programs,degrees,terms As `get_exit_credits()` takes
#'   them; `student_terms` also carries `primary_college_code` and
#'   `primary_dept_code`, the college and the department of the student's
#'   primary major that term.
#' @param dims The dimension tables, to name majors, departments and colleges.
#' @param attempts,boards Optional: `cedar_attempts` and the degree boards
#'   (`publish_degree_drafts()`: `catalog`, `roadmaps`). With both, the
#'   payload holds `required`: the far-along students by what they did in each
#'   course their program's plan names (`get_exit_requirement_progress()`),
#'   with the students who finished under the same plan beside them
#'   (`n_finished_took`, `n_finished_failed`; NA on the attempted line).
#' @param opt `data_edges` (required), `student_level`, `campus`, `college`,
#'   `dept_code` (the primary major's department; needs `primary_dept_code`),
#'   `first_exit_term`, `line` (credits that count as far along; default 90),
#'   `basis` (the credits the line counts, "earned" or "attempted"; default
#'   the line's in `GRADUATION_LINES`), `crossing_line` (the line the
#'   students who reached it are followed from, one of `GRADUATION_LINES`;
#'   default `line`), `coursework_left` (TRUE reads what the students who
#'   reached `line` and went on to a degree still passed; needs `attempts`),
#'   `group` (one of `GRADUATION_GROUPS$group`: the far-along students are
#'   the students who left in that group, and `line` must be the line it
#'   begins at; NULL reads everyone at `line` or past it),
#'   `min_list` (fewest students for a major, a department, or a course still
#'   to pass, to be listed by name; default 10), `min_n`, `class_pace` (FALSE leaves
#'   `pace` and `transfer` NULL).
#' @param parts Optional: [graduation_scope_parts()] already built for this
#'   scope, to build another credit line without counting who left again.
#'   Parts built under another scope are refused.
#' @return list(`bands` (the cone's, with `n_far`: each band's far-along
#'   students: those in the group, or at the line or past it on its basis),
#'   `groups` (the cone's: the students who left in each of the three groups,
#'   whatever this payload's own), `series` (one row per last term: `n_left`,
#'   `n_far`, `n_done`: at 120 earned or more), `colleges`, `departments`,
#'   `majors` (far-along students by group: `n`, `n_done`, `n_flagged` (GPA
#'   under the floor or past the ceiling), `n_gpa_below`, `n_pell`;
#'   `n_finished`, the students who stopped in the group holding a degree,
#'   and `left_pct`, the far-along leavers as a share of the two, NA under
#'   `min_n` of them and for a pre-major (`is_pre_major`, majors only), and
#'   both NA on the attempted line (`meta$compares_finished` FALSE);
#'   a department is the primary major's; departments and majors under
#'   `min_list` are pooled, each into one row), `required` (NULL without
#'   `attempts` and
#'   `boards`), `pace` (each fall's first-time class at each regular term for
#'   six years: `get_entering_class_retention()` with
#'   `DEGREE_PACE_TERM_CREDITS`), `transfer` (the same table for each fall's
#'   new transfer students, one per band of credits brought, named by band),
#'   `crossings` (`get_credit_crossings()` at `crossing_line`, for the scope;
#'   its `meta` names the line it read), `left` (NULL unless
#'   `coursework_left`: `get_coursework_to_degree()` from the term each
#'   student reached `line`, its `meta` holding the line, its basis and how
#'   many reached it), `meta`).
build_graduation_dashboard <- function(student_terms, programs, degrees, terms, dims, opt = list(),
                                       attempts = NULL, boards = NULL, parts = NULL) {
  if (!"primary_college_code" %in% names(student_terms)) {
    stop("[graduation-dashboard.R] student_terms lacks primary_college_code (the loader attaches it).", call. = FALSE)
  }
  if (!"primary_dept_code" %in% names(student_terms)) {
    stop("[graduation-dashboard.R] student_terms lacks primary_dept_code (the loader attaches it).", call. = FALSE)
  }
  if (!"is_pre_major" %in% names(student_terms)) {
    stop("[graduation-dashboard.R] student_terms lacks is_pre_major.", call. = FALSE)
  }
  line <- as.numeric(opt$line %||% GRADUATION_LINES$line[[1]])
  basis <- opt$basis %||% graduation_line_basis(line)
  if (!identical(basis, graduation_line_basis(line))) {
    stop("[graduation-dashboard.R] the ", line, " line counts ", graduation_line_basis(line), " credits, not ",
         basis, ".", call. = FALSE)
  }
  # A tab of the page reads one group's students; a department's summary
  # reads the three groups', from the first group's line.
  group <- opt[["group"]]
  if (!is.null(group) && !identical(line, GRADUATION_GROUPS$line[match(group[[1]], GRADUATION_GROUPS$group)])) {
    stop("[graduation-dashboard.R] the group ", paste(group, collapse = ", "), " does not begin at the ", line,
         " line.", call. = FALSE)
  }
  crossing_line <- as.numeric(opt$crossing_line %||% line)
  min_list <- as.integer(opt$min_list %||% 10L)
  if (is.null(parts)) parts <- graduation_scope_parts(student_terms, programs, degrees, terms, opt)
  if (!identical(parts$scope, .graduation_scope_opt(opt))) {
    stop("[graduation-dashboard.R] `parts` were built under another scope than `opt`.", call. = FALSE)
  }
  exit <- parts$exit
  done_at <- max(exit$meta$breaks)
  # The registrar's total the line reads: earned, or attempted for the aid line.
  # Where each student was in the last term: the primary major's college
  # and department.
  placed <- student_terms %>%
    transmute(student_id, exit_term = as.integer(term), college = primary_college_code, dept = primary_dept_code,
              is_pre_major)
  in_group <- !is.null(group)
  students <- exit$students %>%
    left_join(placed, by = c("student_id", "exit_term"), relationship = "one-to-one") %>%
    mutate(line_credits = if (identical(basis, "attempted")) attempted else credits,
           # Far along: in the tab's group (get_exit_credits() placed each
           # student), or at the line or past it.
           is_far = if (in_group) .data$group %in% .env$group else !is.na(line_credits) & line_credits >= line)
  far <- students %>% filter(is_far)

  count_group <- function(rows, col) {
    rows %>%
      group_by(group = .data[[col]]) %>%
      summarize(n = n(), n_done = sum(credits >= done_at), n_flagged = sum(flagged %in% TRUE),
                n_gpa_below = sum(gpa_below %in% TRUE), n_pell = sum(ever_pell %in% TRUE), .groups = "drop") %>%
      arrange(desc(n), group)
  }
  # A count of who left follows a program's size. Set against the students
  # who stopped in the same group holding a degree, it is a rate: of the two,
  # the share who left. A group needs `min_n` of them for one. Everyone who
  # finished got as far as an earned line; no attempted total is held for
  # them, so the attempted line has no one to be set against.
  compares <- !identical(basis, "attempted")
  finished <- exit$finished %>%
    left_join(placed %>% select(-is_pre_major), by = c("student_id", "exit_term"), relationship = "one-to-one")
  rate_min <- exit$meta$min_n
  left_share <- function(n, n_finished) if_else(n + n_finished >= rate_min, 100 * n / (n + n_finished), NA_real_)
  with_finished <- function(groups, col) {
    done <- finished %>% count(group = .data[[col]], name = "n_finished")
    groups <- groups %>%
      left_join(done, by = "group", relationship = "one-to-one") %>%
      mutate(n_finished = dplyr::coalesce(n_finished, 0L), left_pct = left_share(n, n_finished))
    if (!compares) groups <- groups %>% mutate(n_finished = NA_integer_, left_pct = NA_real_)
    groups
  }
  # A group with few such students is not listed by name: pooled, counted,
  # and set against everyone who finished in a group not listed.
  pool_small <- function(groups, what) {
    small <- groups$n < min_list
    if (!any(small)) return(list(groups = groups, n_pooled = 0L))
    finished_listed <- sum(groups$n_finished[!small])
    pooled <- groups[small, ] %>%
      summarize(group = NA_character_, n = sum(n), n_done = sum(n_done), n_flagged = sum(n_flagged),
                n_gpa_below = sum(n_gpa_below), n_pell = sum(n_pell),
                label = paste0("All other ", what, " (", sum(small), ")")) %>%
      mutate(n_finished = if (compares) nrow(finished) - finished_listed else NA_integer_,
             left_pct = left_share(n, n_finished))
    list(groups = dplyr::bind_rows(groups[!small, ], pooled), n_pooled = sum(small))
  }
  colleges <- with_finished(count_group(far, "college"), "college")
  college_names <- college_code_names(dims)
  colleges$label <- dplyr::coalesce(unname(college_names[colleges$group]), colleges$group, "No college on record")

  # The department is the primary major's, as the college is: a major no
  # department owns, and a student with no major, have none.
  departments <- with_finished(count_group(far, "dept"), "dept")
  units <- unit_names(dims)
  departments$label <- dplyr::coalesce(units$dept_name[match(departments$group, units$dept_code)], departments$group,
                                       "No department on record")
  # That row is not a department: students finish in a major some department
  # owns, so its share would read as the worst department's. It has none.
  departments$left_pct[is.na(departments$group)] <- NA_real_
  departments <- pool_small(departments, "departments")

  majors <- with_finished(count_group(far, "primary_major_code"), "primary_major_code")
  # `group` is the major code, which the page shows beside the name: two
  # programs may share a name, and a pre-major is labelled as one.
  major_names <- name_program_codes(far$primary_major_code, dims, far$is_pre_major)
  majors$label <- dplyr::coalesce(unname(major_names[majors$group]), "No major on record")
  # A pre-major awards no degree, so nobody finishes in one: it has no share.
  majors$is_pre_major <- majors$group %in% unique(far$primary_major_code[far$is_pre_major %in% TRUE])
  majors$left_pct[majors$is_pre_major] <- NA_real_
  majors <- pool_small(majors, "majors")
  majors$groups$is_pre_major <- majors$groups$is_pre_major %in% TRUE

  required <- NULL
  if (!is.null(attempts) && !is.null(boards)) {
    plans <- degree_named_requirements(boards$roadmaps, boards$catalog$catalogs$catalog_id)
    required <- get_exit_requirement_progress(far, programs, attempts, plans$courses,
                                              boards$catalog$program_codes, list(min_n = min_list))
    at <- match(required$programs$catalog_id, boards$catalog$catalogs$catalog_id)
    required$programs$label <- boards$catalog$catalogs$degree_label[at]
    required$programs$n_not_read <- dplyr::coalesce(
      plans$not_read$n_not_read[match(required$programs$catalog_id, plans$not_read$catalog_id)], 0L)
    required <- .graduation_required_finished(required, finished, programs, attempts, plans$courses,
                                              boards$catalog$program_codes, compares)
  }
  # How much of a far-along student's earned total was earned here; the rest
  # came from elsewhere, and its courses are not on record.
  both <- far %>% filter(!is.na(credits), !is.na(credits_here))

  # Each fall's entering classes at each year: the Retention page reads them
  # on their own (build_class_pace()), and passes class_pace = FALSE here.
  class_pace <- if (isFALSE(opt$class_pace)) list(pace = NULL, transfer = NULL) else {
    build_class_pace(student_terms, degrees, programs, opt)
  }

  series <- students %>%
    group_by(exit_term) %>%
    summarize(n_left = n(), n_far = sum(is_far), n_done = sum(credits >= done_at, na.rm = TRUE), .groups = "drop") %>%
    arrange(exit_term)
  # Each earned band's students at the line: the whole band or none of it on
  # an earned line (its numbers are band edges), a part of it on the aid line.
  band_far <- students %>%
    group_by(band, .drop = FALSE) %>%
    summarize(n_far = sum(is_far), .groups = "drop")
  bands <- exit$bands %>% left_join(band_far, by = "band", relationship = "one-to-one")

  # Of the students who reached the line they are followed from, what
  # happened: the running timeline, for the students it can read.
  crossing_basis <- graduation_line_basis(crossing_line)
  crossing_opt <- function(at, on) {
    list(line = at, basis = on, student_level = opt$student_level, campus = opt$campus,
         college = opt$college, dept_code = opt$dept_code, data_edges = opt$data_edges)
  }
  # What was left reads a second line: when both count the same credits, the
  # running totals behind them are built once.
  read_left <- isTRUE(opt$coursework_left)
  if (read_left && is.null(attempts)) {
    stop("[graduation-dashboard.R] what was left at the line is read from attempts, which were not given.",
         call. = FALSE)
  }
  second_line <- read_left && !identical(crossing_line, line)
  timeline <- if (second_line && identical(crossing_basis, basis)) {
    credit_crossing_timeline(student_terms, programs, crossing_opt(line, basis))
  }
  crossings <- get_credit_crossings(student_terms, programs, degrees, crossing_opt(crossing_line, crossing_basis),
                                    timeline = timeline)

  # What the students who reached the far-along line and went on to a degree
  # still passed here. They are placed as the crossings place them: at the
  # term they reached the line, in this scope.
  left <- NULL
  if (read_left) {
    reached <- if (!second_line) crossings else {
      get_credit_crossings(student_terms, programs, degrees, crossing_opt(line, basis), timeline = timeline)
    }
    left <- get_coursework_to_degree(reached$students, student_terms, programs, degrees, attempts,
                                     list(data_edges = opt$data_edges, min_n = min_list))
    # The line as the crossing read it, not as this function was asked for it.
    left$meta <- c(left$meta, list(line = reached$meta$line, basis = reached$meta$basis,
                                   n_not_readable = reached$meta$n_not_readable))
  }

  list(
    bands = bands, past_ceiling = exit$past_ceiling, groups = exit$groups, series = series, colleges = colleges,
    departments = departments$groups, majors = majors$groups, required = required,
    pace = class_pace$pace, transfer = class_pace$transfer, crossings = crossings, left = left,
    meta = c(exit$meta, list(line = line, basis = basis, group = group, done_at = done_at, n_far = nrow(far),
                             n_done = sum(far$credits >= done_at, na.rm = TRUE),
                             n_line_not_recorded = sum(is.na(students$line_credits)),
                             n_far_flagged = sum(far$flagged %in% TRUE),
                             n_far_pell = sum(far$ever_pell %in% TRUE),
                             n_not_recorded = sum(is.na(students$credits)),
                             n_far_here_known = nrow(both),
                             median_credits = stats::median(both$credits),
                             median_credits_here = stats::median(both$credits_here),
                             n_far_mostly_elsewhere = sum(both$credits_here < both$credits / 2),
                             min_list = min_list, n_majors_pooled = majors$n_pooled,
                             n_departments_pooled = departments$n_pooled, compares_finished = compares))
  )
}


#' The entering classes' pace as text
#'
#' @param pace `payload$pace`.
#' @return Character vector, one element per line.
format_graduation_pace <- function(pace) {
  head <- c("", paste0("## Each fall's ", .graduation_pace_words(pace)$who, ": still here, and at what pace"))
  rates <- attr(pace, "pace")
  fast <- if (identical(attr(pace, "started"), "transfer")) {
    c(paste0(rates[["four_year"]], "+"), paste0(rates[["six_year"]], "-", rates[["four_year"]] - 1))
  } else c("4-year", "6-year")
  blocks <- unlist(lapply(unname(GRADUATION_PACE_STEPS), function(step) {
    s <- graduation_pace_shares(pace, step)
    if (nrow(s) == 0L) return(c("", graduation_pace_lead(pace, step)))
    pct <- function(x) sprintf("%.1f%%", x)
    c("", graduation_pace_lead(pace, step),
      sprintf("  %-10s %8s %8s %8s %8s %8s %8s %8s", "Class", "Entered", "Degree", fast[[1]], fast[[2]], "Slower",
              "Unknown", "Gone"),
      sprintf("  %-10s %8s %8s %8s %8s %8s %8s %8s", s$class, fmt_count(s$n_entering), pct(s$degree_pct),
              pct(s$four_year_pct), pct(s$six_year_pct), pct(s$slower_pct), pct(s$credits_unknown_pct),
              pct(s$gone_pct)))
  }))
  middle <- pace[pace$step <= max(GRADUATION_PACE_STEPS) & !is.na(pace$credits_median) & !is.na(pace$here_pct), ]
  credits <- if (nrow(middle) == 0L) "  No class has credits on record." else {
    sprintf("  %-10s %s", vapply(sort(unique(middle$term)), fmt_term, character(1)),
            vapply(sort(unique(middle$term)), function(class) {
              paste(sprintf("%4.0f", middle$credits_median[middle$term == class]), collapse = "")
            }, character(1)))
  }
  c(head, blocks, "", "### Credits earned here by the middle enrolled student, before each regular term since entering",
    credits)
}

.format_graduation_required <- function(payload) {
  r <- payload$required
  n <- function(x) ifelse(is.na(x), "--", fmt_count(dplyr::coalesce(x, 0L)))
  p <- function(x) ifelse(is.na(x), "--", sprintf("%.1f%%", x))
  shown <- r$programs[r$programs$shown, ]
  plans <- unlist(lapply(seq_len(nrow(shown)), function(i) {
    rows <- graduation_required_shares(payload, shown$catalog_id[i])
    c("", paste0("### ", shown$label[i]), graduation_plan_note(payload, shown$catalog_id[i]),
      sprintf("  %-12s %6s %14s %14s %6s | %8s %14s", "Course", "Took", "Never passed", "Passed later",
              "None", "Finished", "Failed once"),
      sprintf("  %-12s %6s %6s %7s %6s %7s %6s | %8s %6s %7s", substr(rows$subject_course, 1, 12), n(rows$n_took),
              n(rows$n_tried), p(rows$never_pct), n(rows$n_failed_later), p(rows$later_pct), n(rows$n_none),
              n(rows$n_finished_took), n(rows$n_finished_failed), p(rows$finished_pct)))
  }))
  c("", "## The courses their plan names, and how often the students who took them here failed them",
    graduation_credit_source_note(payload),
    paste0(graduation_required_lead(payload), " Plans with fewer than ", r$meta$min_n,
           " such students are not listed: ", r$meta$n_plans_withheld, " (",
           fmt_count(r$meta$n_students_withheld), " students)."),
    "Took: a grade or a late withdrawal here. Never passed: failed it, and no pass by the last term. Passed later: failed it, then passed.",
    "None: no attempt here, left out of the shares. Finished: the program's students who finished and took it here; Failed once: of them, failed it at least once.",
    paste0("A share needs ", r$meta$min_n, " students who took the course here. -- : under that, or no one had taken a course under this code by then."),
    plans)
}

#' The page's lead sentence: who left, and how many were far along
#' @param payload A `build_graduation_dashboard()` result.
graduation_headline <- function(payload) {
  m <- payload$meta
  if (m$n_left == 0L) return("No student in this scope has a last term that can be judged yet.")
  paste0(
    "Of the ", fmt_count(m$n_left + m$n_with_degree), " students whose last term was between ",
    fmt_term(m$first_exit_term), " and ", fmt_term(m$last_exit_term), ", ",
    fmt_count(m$n_with_degree), if (m$n_with_degree == 1L) " holds" else " hold",
    " a degree and ", fmt_count(m$n_left),
    " left without one. ", fmt_count(m$n_far), " of those who left had ", graduation_far_words(m),
    if (length(m[["group"]]) == 1L) ""
    else if (identical(m$basis, "attempted")) paste0(", ", fmt_count(m$n_done), " of them ", m$done_at, " earned or more")
    else if (m$line < m$done_at) paste0(", ", fmt_count(m$n_done), " of them ", m$done_at, " or more") else "",
    "."
  )
}

#' Each credit band with its standing counts, for display
#'
#' @param payload A `build_graduation_dashboard()` result.
#' @return A tibble: `band`, `n`, `share_pct`, then `pell_pct`,
#'   `gpa_below_pct`, `over_ceiling_pct`, `flagged_pct` (each NA under the
#'   guard or where nothing is on record).
graduation_band_table <- function(payload) {
  payload$bands %>%
    transmute(band = as.character(band), n, share_pct, pell_pct, gpa_below_pct, over_ceiling_pct, flagged_pct)
}

# ── Plots ────────────────────────────────────────────────────────────────────

#' Each plan's required courses with their counts, for display
#'
#' @param payload A `build_graduation_dashboard()` result holding `required`.
#' @return A tibble, plans by size and courses in plan order: `plan`,
#'   `n_students`, `course` (the catalog's code), `title`, `semester`,
#'   `readable`, `n_passed`, `n_tried`, `n_none`.
graduation_required_table <- function(payload) {
  r <- payload$required
  if (is.null(r)) stop("[graduation-dashboard.R] the payload holds no required-course counts.", call. = FALSE)
  r$courses %>%
    mutate(plan = r$programs$label[match(catalog_id, r$programs$catalog_id)]) %>%
    transmute(plan, n_students, course = subject_course, title, semester, readable, n_passed, n_tried, n_none)
}

# The students who finished under each listed plan, beside the ones who left:
# of those who took a course here, how many failed it at least once on the
# way. They are the students the page sets the leavers against
# (`exit$finished`), placed by the program of their last term at the level.
# Everyone who finished got past every earned line; no attempted total is
# held for them, so the attempted line has no one to set against (NA).
.graduation_required_finished <- function(required, finished, programs, attempts, requirements,
                                          program_catalogs, compares) {
  required$programs$n_finished <- NA_integer_
  required$courses$n_finished_took <- NA_integer_
  required$courses$n_finished_failed <- NA_integer_
  if (!compares) return(required)
  listed <- required$programs$catalog_id[required$programs$shown]
  done <- get_exit_requirement_progress(finished, programs, attempts,
                                        requirements[requirements$catalog_id %in% listed, ],
                                        program_catalogs, list(min_n = 1L))
  required$programs$n_finished <- dplyr::coalesce(
    done$programs$n_students[match(required$programs$catalog_id, done$programs$catalog_id)], 0L)
  key <- function(rows) paste(rows$catalog_id, rows$subject_course)
  at <- match(key(required$courses), key(done$courses))
  readable <- required$courses$readable
  required$courses$n_finished_took <- dplyr::if_else(
    readable, dplyr::coalesce(done$courses$n_passed[at] + done$courses$n_tried[at], 0L), NA_integer_)
  required$courses$n_finished_failed <- dplyr::if_else(
    readable, dplyr::coalesce(done$courses$n_failed[at], 0L), NA_integer_)
  required
}

#' One plan's required courses as shares of the students who took each here
#'
#' Of the students who left and took the course here (a grade or a late
#' withdrawal), the share who failed it and never passed, and the share who
#' failed it and passed later; of the program's students who finished and took
#' it here, the share who failed it at least once. A share needs as many
#' students who took the course here as a plan needs to be listed (`min_n`).
#' The courses most often failed and never passed come first; a course no one
#' had taken under the plan's number by then is last, with no counts.
#' @param payload A `build_graduation_dashboard()` result holding `required`.
#' @param catalog_id The plan.
#' @return A tibble, one row per course the plan names: `subject_course`,
#'   `title`, `semester`, `readable`, `n_took`, `n_tried` (failed, never
#'   passed), `n_failed_later`, `n_failed`, `n_none`, `n_finished_took`,
#'   `n_finished_failed`, then `never_pct`, `later_pct`, `failed_pct`,
#'   `finished_pct` (NA under the floor or where not readable).
graduation_required_shares <- function(payload, catalog_id) {
  r <- payload$required
  if (is.null(r)) stop("[graduation-dashboard.R] the payload holds no required-course counts.", call. = FALSE)
  if (!catalog_id %in% r$programs$catalog_id[r$programs$shown]) {
    stop("[graduation-dashboard.R] no listed plan ", catalog_id, call. = FALSE)
  }
  min_n <- r$meta$min_n
  share <- function(n, of) dplyr::if_else(!is.na(of) & of >= min_n, 100 * n / of, NA_real_)
  r$courses %>%
    filter(catalog_id == .env$catalog_id) %>%
    mutate(n_took = n_passed + n_tried, n_failed_later = n_failed - n_tried,
           never_pct = share(n_tried, n_took), later_pct = share(n_failed_later, n_took),
           failed_pct = share(n_failed, n_took), finished_pct = share(n_finished_failed, n_finished_took)) %>%
    arrange(!readable, desc(never_pct), desc(failed_pct), semester, subject_course) %>%
    select(subject_course, title, semester, readable, n_took, n_tried, n_failed_later, n_failed, n_none,
           n_finished_took, n_finished_failed, never_pct, later_pct, failed_pct, finished_pct)
}

#' The sentence on where far-along students' credits were earned
#' @param payload A `build_graduation_dashboard()` result.
graduation_credit_source_note <- function(payload) {
  m <- payload$meta
  if (m$n_far_here_known == 0L) return("Where these students earned their credits is not on record.")
  paste0("Half of these students left with ", round(m$median_credits), " earned credits or more, and half had earned ",
         round(m$median_credits_here), " or fewer of them here. ", fmt_count(m$n_far_mostly_elsewhere), " of ",
         fmt_count(m$n_far_here_known), " earned most of their credits somewhere else, so a course with no ",
         "attempt here may have been met there.")
}

#' The sentence on how many of these students a degree plan covers
#' @param payload A `build_graduation_dashboard()` result holding `required`.
graduation_required_lead <- function(payload) {
  m <- payload$required$meta
  paste0(fmt_count(m$n_with_plan), " of the ", fmt_count(m$n_students),
         " students who left without a degree with ", graduation_far_words(payload$meta),
         " were in a program with a degree plan on file; ",
         fmt_count(m$n_without_plan), " were not.")
}

#' One plan's line: its students, and what of the plan is not read
#' @param payload A `build_graduation_dashboard()` result holding `required`.
#' @param catalog_id The plan.
graduation_plan_note <- function(payload, catalog_id) {
  r <- payload$required
  plan <- r$programs[r$programs$catalog_id == catalog_id, ]
  if (nrow(plan) != 1L || !plan$shown) stop("[graduation-dashboard.R] no listed plan ", catalog_id, call. = FALSE)
  unreadable <- sum(!r$courses$readable[r$courses$catalog_id == catalog_id])
  paste0(fmt_count(plan$n_students), " students in this program left without a degree with ",
         graduation_far_words(payload$meta), ", ", fmt_count(plan$n_pre_major),
         " of them pre-majors. Not read: ", plan$n_not_read, " choices and elective slots",
         if (unreadable > 0L) paste0("; ", unreadable, if (unreadable == 1L) " course" else " courses",
                                     " no one had taken under the plan's number by then") else "", ".")
}

#' One plan's required courses: the share of those who left who failed each
#'
#' Two bars a course. The first is the students who left and took it here:
#' the part who failed it and never passed, then the part who failed it and
#' passed later. The second, where the page has them, is the program's
#' students who finished and took it here: the share who failed it at least
#' once. A course likely to be failed by everyone has both long; one the
#' students who left failed far more often stands apart. Every bar carries
#' its share and its count (a label too long for its bar is in the hover and
#' the table). A course under the floor is not drawn (the table lists it).
#' @param payload A `build_graduation_dashboard()` result holding `required`.
#' @param catalog_id The plan.
plot_exit_required <- function(payload, catalog_id) {
  rows <- graduation_required_shares(payload, catalog_id)
  rows <- rows[!is.na(rows$failed_pct), ]
  if (nrow(rows) == 0L) {
    stop("[graduation-dashboard.R] plan ", catalog_id, " has no course enough of these students took here.",
         call. = FALSE)
  }
  pct <- function(x) sprintf("%.1f%%", x)
  label <- function(share, n) paste0(pct(share), " \u00b7 ", fmt_count(n))
  course <- paste0(rows$subject_course, " \u00b7 ", rows$title)
  finished <- !is.na(rows$finished_pct)
  # The students who left: one bar of two parts, the second drawn from the
  # end of the first so the finishers' bar can sit beside it.
  left <- function(fig, share, n, base, name, what, colour, position) {
    plotly::add_trace(fig, y = rows$subject_course, x = share, base = base, type = "bar", orientation = "h",
                      offsetgroup = "left", name = name, marker = list(color = colour),
                      text = label(share, n), textposition = position, insidetextanchor = "middle", textangle = 0,
                      hovertext = paste0(course, "<br>", fmt_count(n), " of the ", fmt_count(rows$n_took),
                                         " who left and took it here ", what, " (", pct(share), ")"),
                      hoverinfo = "text")
  }
  fig <- plotly::plot_ly(height = 150 + (if (any(finished)) 62 else 36) * nrow(rows)) %>%
    left(rows$never_pct, rows$n_tried, 0, "Left: failed it, never passed", "failed it and never passed",
         CEDAR_SEMANTIC_COLORS[["warning"]], "inside") %>%
    left(rows$later_pct, rows$n_failed_later, rows$never_pct, "Left: failed it, passed later",
         "failed it and passed later", CEDAR_SEMANTIC_COLORS[["other"]], "outside")
  if (any(finished)) {
    done <- rows[finished, ]
    fig <- fig %>% plotly::add_trace(
      y = done$subject_course, x = done$finished_pct, type = "bar", orientation = "h", offsetgroup = "finished",
      name = "Finished: failed it at least once", marker = list(color = CEDAR_SEMANTIC_COLORS[["neutral"]]),
      text = label(done$finished_pct, done$n_finished_failed), textposition = "outside", textangle = 0,
      hovertext = paste0(done$subject_course, " \u00b7 ", done$title, "<br>", fmt_count(done$n_finished_failed),
                         " of the ", fmt_count(done$n_finished_took),
                         " who finished and took it here failed it at least once (", pct(done$finished_pct), ")"),
      hoverinfo = "text")
  }
  top <- max(c(rows$failed_pct, rows$finished_pct), na.rm = TRUE)
  fig %>% plotly::layout(
    barmode = "group", bargap = 0.25, bargroupgap = 0.05, uniformtext = list(minsize = 10, mode = "hide"),
    # Read from the top: the first course first, and in each course the
    # students who left above the students who finished.
    yaxis = list(title = "", type = "category", categoryorder = "array", categoryarray = rows$subject_course,
                 autorange = "reversed"),
    # Room past the longest bar for its label.
    xaxis = list(title = "Share of the students who took it here", ticksuffix = "%", range = c(0, top * 1.18)),
    legend = list(orientation = "h", y = 1.02, yanchor = "bottom", traceorder = "normal"),
    margin = list(t = 40, b = 60))
}

# The words for a pace table: first-time students are read against the
# four-year and six-year paces to a degree; transfer students, who start
# part-way, by the credits a term they are earning here.
.graduation_pace_words <- function(pace) {
  rates <- attr(pace, "pace")
  if (identical(attr(pace, "started"), "transfer")) {
    band <- attr(pace, "arrival_band")
    brought <- paste0(tolower(substr(band, 1, 1)), substring(band, 2), " credits")
    list(who = paste0("new transfer students who brought ", brought),
         parts = c(n_degree = "Awarded a degree",
                   n_four_year = paste0("Enrolled, earning ", rates[["four_year"]], " or more credits a term here"),
                   n_six_year = paste0("Enrolled, earning ", rates[["six_year"]], " to ", rates[["four_year"]] - 1),
                   n_slower = paste0("Enrolled, earning fewer than ", rates[["six_year"]]),
                   n_credits_unknown = "Enrolled, earlier credits not on record", n_gone = "Not enrolled"),
         fast = paste0("were enrolled and earning ", rates[["four_year"]], " or more credits a term here"),
         year = "year here",
         lines = c(paste(rates[["four_year"]], "credits a term"), paste(rates[["six_year"]], "credits a term")))
  } else {
    list(who = "first-time students", parts = GRADUATION_PACE_PARTS,
         fast = "were enrolled on pace for four years", year = "year",
         lines = c(paste(rates[["four_year"]], "credits a term (four years)"),
                   paste(rates[["six_year"]], "credits a term (six years)")))
  }
}

#' How often two regular terms away was not the end, for the series' caveat
#'
#' @param meta `build_graduation_dashboard()$meta` (with `later_return`).
#' @return One sentence for the method note.
graduation_later_return_note <- function(meta) {
  r <- meta$later_return
  if (is.null(r) || r$n == 0L) {
    return("The newest bars will come down a little: some students away two regular terms enroll again later.")
  }
  paste0("The hatched bars, marked not final, will come down a little, because some students away two regular terms enroll again later. ",
         "Through ", fmt_term(r$through), ", a student was away that long with no degree ", fmt_count(r$n),
         " times, and ", fmt_count(r$n_returned), " of those (", sprintf("%.1f%%", 100 * r$n_returned / r$n),
         ") were followed by a later enrollment. An older bar has already lost those students; a new one has not.")
}

#' Which transfer classes are read by credits brought, and why some are not
#'
#' @param pace One of `build_graduation_dashboard()$transfer`.
#' @return One sentence for the method note.
graduation_transfer_record_note <- function(pace) {
  unknown <- attr(pace, "n_arrival_unknown")
  held <- attr(pace, "arrival_withheld")
  base <- paste0("A transfer student is grouped by the credit from elsewhere on their record. A new student's first ",
                 "record has none, a later one fills it in, and a student who has left gets no later one.")
  if (is.null(unknown) || nrow(unknown) == 0L) return(paste(base, "Every student in these classes has it on record."))
  classes <- paste0(vapply(unknown$term, fmt_term, character(1)), " (", fmt_count(unknown$n), " of ",
                    fmt_count(unknown$n_class), ")", collapse = ", ")
  paste0(base, " Students without it are in no group: ", classes, ".",
         if (length(held) > 0L) paste0(" Where that is more than a few, the students left in the groups are mostly ",
                                       "the ones who stayed, so the class is not shown by group: ",
                                       paste(vapply(held, fmt_term, character(1)), collapse = ", "), ".") else "")
}


#' Each entering class's parts at one moment, as shares of the class
#'
#' @param pace `payload$pace`.
#' @param step Regular terms since entering (one of `GRADUATION_PACE_STEPS`).
#' @return One row per class that can be read at that step (the step is
#'   settled and graded, the class at least `min_n`): `term`, `class`,
#'   `n_entering`, `here_pct`, then each part of `GRADUATION_PACE_PARTS` as a
#'   count and, with `_pct` for `n_`, a share.
graduation_pace_shares <- function(pace, step) {
  parts <- names(GRADUATION_PACE_PARTS)
  rows <- pace[pace$step == step & !is.na(pace$here_pct) & !is.na(pace$n_degree), ]
  shares <- stats::setNames(lapply(parts, function(part) 100 * rows[[part]] / rows$n_entering),
                            sub("^n_", "", paste0(parts, "_pct")))
  tibble::as_tibble(c(list(term = rows$term, class = vapply(rows$term, fmt_term, character(1)),
                           n_entering = rows$n_entering, here_pct = rows$here_pct),
                      as.list(rows[parts]), shares))
}

#' The sentence comparing the earliest and latest class at one moment
#' @param pace `payload$pace`.
#' @param step One of `GRADUATION_PACE_STEPS`.
graduation_pace_lead <- function(pace, step) {
  s <- graduation_pace_shares(pace, step)
  words <- .graduation_pace_words(pace)
  year <- paste(names(GRADUATION_PACE_STEPS)[match(step, GRADUATION_PACE_STEPS)], words$year)
  if (nrow(s) == 0L) return(paste0("No entering class of ", words$who, " can be read at the start of its ", year, " yet."))
  # A class whose enrolled students all lack a whole record says nothing about pace.
  enrolled <- s$n_entering - s$n_gone - s$n_degree
  known <- s[!(enrolled > 0 & s$n_credits_unknown == enrolled), ]
  one <- function(row) paste0(sprintf("%.1f%%", row$here_pct), " of the ", row$class,
                              " class were still enrolled or had a degree, and ",
                              sprintf("%.1f%%", row$four_year_pct), " ", words$fast)
  if (nrow(known) == 0L) return(paste0("At the start of their ", year, ", no class's credits are on record whole."))
  first <- known[1, ]; last <- known[nrow(known), ]
  paste0("At the start of their ", year, ", ", one(first),
         if (nrow(known) > 1L) paste0(". For the ", last$class, " class it was ", sprintf("%.1f%%", last$here_pct),
                                      " and ", sprintf("%.1f%%", last$four_year_pct)) else "", ".")
}

#' Each entering class at one moment: one stacked bar a class
#' @param pace `payload$pace`.
#' @param step One of `GRADUATION_PACE_STEPS`.
plot_class_pace <- function(pace, step) {
  s <- graduation_pace_shares(pace, step)
  if (nrow(s) == 0L) stop("[graduation-dashboard.R] no class can be read at step ", step, call. = FALSE)
  colours <- c(n_degree = CEDAR_SEMANTIC_COLORS[["positive"]], n_four_year = CEDAR_SEMANTIC_COLORS[["neutral"]],
               n_six_year = CEDAR_SEMANTIC_COLORS[["caution"]], n_slower = CEDAR_SEMANTIC_COLORS[["negative"]],
               n_credits_unknown = CEDAR_SEMANTIC_COLORS[["other"]], n_gone = CEDAR_SEMANTIC_COLORS[["reference"]])
  words <- .graduation_pace_words(pace)
  fig <- plotly::plot_ly()
  for (part in names(GRADUATION_PACE_PARTS)) {
    share <- s[[sub("^n_", "", paste0(part, "_pct"))]]
    fig <- plotly::add_trace(
      fig, x = s$class, y = share, type = "bar", name = words$parts[[part]],
      marker = list(color = unname(colours[[part]])),
      text = ifelse(share >= 4, sprintf("%.0f%%", share), ""), textposition = "inside", textangle = 0,
      hovertext = paste0(s$class, " class<br>", words$parts[[part]], ": ", fmt_count(s[[part]]),
                         " of ", fmt_count(s$n_entering), " (", sprintf("%.1f%%", share), ")"),
      hoverinfo = "text")
  }
  fig %>% plotly::layout(
    barmode = "stack",
    xaxis = list(title = paste0("Entering class (", words$who, ")"), type = "category", categoryorder = "array",
                 categoryarray = s$class),
    yaxis = list(title = "Share of the entering class", ticksuffix = "%", range = c(0, 100)),
    legend = list(orientation = "h", y = -0.25, traceorder = "normal"), margin = list(t = 20))
}

#' Credits earned here by the middle enrolled student, term by term, a line a class
#'
#' Read before each term begins, against the four-year and six-year paces.
#' Shown through the start of the fifth year: after it most of a class has
#' its degree and the students left are the slowest.
#' @param pace `payload$pace`.
plot_credit_accumulation <- function(pace) {
  last_step <- max(GRADUATION_PACE_STEPS)
  rows <- pace[pace$step <= last_step & !is.na(pace$credits_median) & !is.na(pace$here_pct), ]
  if (nrow(rows) == 0L) stop("[graduation-dashboard.R] no class has credits on record to draw.", call. = FALSE)
  classes <- sort(unique(rows$term))
  colours <- build_color_map(vapply(classes, fmt_term, character(1)))
  steps <- seq_len(last_step)
  rates <- DEGREE_PACE_TERM_CREDITS
  words <- .graduation_pace_words(pace)
  fig <- plotly::plot_ly() %>%
    plotly::add_trace(x = steps, y = rates[["four_year"]] * steps, type = "scatter", mode = "lines",
                      name = words$lines[[1]],
                      line = list(color = CEDAR_SEMANTIC_COLORS[["reference"]], dash = "dash"), hoverinfo = "name") %>%
    plotly::add_trace(x = steps, y = rates[["six_year"]] * steps, type = "scatter", mode = "lines",
                      name = words$lines[[2]],
                      line = list(color = CEDAR_SEMANTIC_COLORS[["reference"]], dash = "dot"), hoverinfo = "name")
  for (class in classes) {
    r <- rows[rows$term == class, ]
    label <- fmt_term(class)
    fig <- plotly::add_trace(
      fig, x = r$step, y = r$credits_median, type = "scatter", mode = "lines+markers", name = paste(label, "class"),
      line = list(color = unname(colours[[label]])), marker = list(color = unname(colours[[label]])),
      hovertext = paste0(label, " class, after ", r$step, if_else(r$step == 1L, " term", " terms"), "<br>",
                         "The middle enrolled student: ", round(r$credits_median), " credits<br>",
                         "Half are between ", round(r$credits_q1), " and ", round(r$credits_q3)),
      hoverinfo = "text")
  }
  fig %>% plotly::layout(
    xaxis = list(title = "Regular terms completed since entering", dtick = 1),
    yaxis = list(title = "Credits earned here", rangemode = "tozero"),
    legend = list(orientation = "h", y = -0.25), margin = list(t = 20))
}

# The parts of a student's credits on reaching the line: column, label. On an
# earned line the total is the first two; attempted here and not completed is
# a part of an attempted total only.
GRADUATION_CROSSING_PARTS <- c(
  elsewhere = "Brought from elsewhere",
  completed_here = "Completed here",
  not_completed_here = "Attempted here, not completed")
# Fewest students followed to a step for it to be drawn.
GRADUATION_CROSSING_MIN_N <- 30L

#' The average student's credits on reaching the line, by where they came from
#'
#' Means, so the parts add to the total.
#' @param crossings `payload$crossings` ([get_credit_crossings()]).
#' @return One row per part of the total (`GRADUATION_CROSSING_PARTS`):
#'   `part`, `label`, `credits` (the mean), `share_pct`.
graduation_crossing_parts <- function(crossings) {
  parts <- names(GRADUATION_CROSSING_PARTS)
  if (identical(crossings$meta$basis, "earned")) parts <- setdiff(parts, "not_completed_here")
  means <- vapply(parts, function(part) {
    if (nrow(crossings$students) == 0L) NA_real_ else mean(crossings$students[[part]])
  }, numeric(1))
  tibble::tibble(part = parts, label = unname(GRADUATION_CROSSING_PARTS[parts]), credits = unname(means),
                 share_pct = 100 * unname(means) / sum(means))
}

#' What had happened by each term after reaching the line, as shares
#'
#' @param crossings `payload$crossings`.
#' @param min_n Fewest students followed to a step for it to be kept.
#' @return One row per step kept: `step`, `when`, `n_observed`, the three
#'   counts and `degree_pct`, `enrolled_pct`, `gone_pct`.
graduation_crossing_outcomes <- function(crossings, min_n = GRADUATION_CROSSING_MIN_N) {
  crossings$outcomes %>%
    filter(n_observed >= min_n) %>%
    mutate(when = if_else(step == 0L, "The term they reached it",
                          paste0(step, if_else(step == 1L, " regular term later", " regular terms later"))),
           degree_pct = 100 * n_degree / n_observed, enrolled_pct = 100 * n_enrolled / n_observed,
           gone_pct = 100 * n_gone / n_observed) %>%
    select(step, when, n_observed, n_degree, n_enrolled, n_gone, degree_pct, enrolled_pct, gone_pct)
}

#' Who reached the line, and where their credits came from
#' @param crossings `payload$crossings`.
graduation_crossing_lead <- function(crossings) {
  m <- crossings$meta
  words <- graduation_line_words(m$line, m$basis)
  if (m$n_passed == 0L) return(paste0("No student in this scope reached ", words, " where it can be seen."))
  p <- graduation_crossing_parts(crossings)
  credits <- function(part) round(p$credits[p$part == part])
  paste0(fmt_count(m$n_passed), " students reached ", words, " between ",
         fmt_term(min(crossings$by_term$term)), " and ", fmt_term(max(crossings$by_term$term)),
         " with no degree yet. On average ", credits("elsewhere"), " of those credits were brought from elsewhere",
         if (identical(m$basis, "attempted")) {
           paste0(", ", credits("completed_here"), " were completed here and ", credits("not_completed_here"),
                  " were attempted here and not completed.")
         } else paste0(" and ", credits("completed_here"), " were completed here."))
}

#' The sentence on what happened after
#' @param crossings `payload$crossings`.
graduation_crossing_outcome_note <- function(crossings) {
  o <- graduation_crossing_outcomes(crossings)
  if (nrow(o) == 0L) return("Too few of these students can be followed yet to say what happened next.")
  first <- o[1, ]; last <- o[nrow(o), ]
  pct <- function(x) sprintf("%.1f%%", x)
  paste0(pct(first$degree_pct), " were awarded a degree in the term they reached it. ",
         if (last$step > 0L) paste0("Of the ", fmt_count(last$n_observed), " who can be followed ", last$step,
                                    " regular terms on, ", pct(last$degree_pct), " had a degree, ",
                                    pct(last$enrolled_pct), " were still enrolled and ", pct(last$gone_pct),
                                    " were not enrolled.") else "")
}

#' Where the average student's credits came from: one bar in its parts
#' @param crossings `payload$crossings`.
plot_crossing_parts <- function(crossings) {
  p <- graduation_crossing_parts(crossings)
  if (anyNA(p$credits)) stop("[graduation-dashboard.R] no student reached the line.", call. = FALSE)
  colours <- c(elsewhere = CEDAR_SEMANTIC_COLORS[["neutral"]], completed_here = CEDAR_SEMANTIC_COLORS[["positive"]],
               not_completed_here = CEDAR_PALETTE[[2]])
  fig <- plotly::plot_ly(height = 170)
  for (i in seq_len(nrow(p))) {
    fig <- plotly::add_trace(fig, y = "", x = p$credits[i], type = "bar", orientation = "h", name = p$label[i],
                             marker = list(color = unname(colours[[p$part[i]]])),
                             text = round(p$credits[i]), textposition = "inside",
                             insidetextanchor = "middle", textangle = 0,
                             hovertext = paste0(p$label[i], ": ", round(p$credits[i]), " credits on average (",
                                                sprintf("%.1f%%", p$share_pct[i]), ")"), hoverinfo = "text")
  }
  m <- crossings$meta
  fig %>% plotly::layout(barmode = "stack",
                         legend = list(orientation = "h", y = 1.05, yanchor = "bottom", traceorder = "normal"),
                         xaxis = list(title = paste0("Credits of the average student on reaching ",
                                                     graduation_line_words(m$line, m$basis))),
                         yaxis = list(title = ""), margin = list(t = 30, b = 40))
}

#' What had happened by each term after: one stacked bar a step
#' @param crossings `payload$crossings`.
plot_crossing_outcomes <- function(crossings) {
  o <- graduation_crossing_outcomes(crossings)
  if (nrow(o) == 0L) stop("[graduation-dashboard.R] too few students followed to draw.", call. = FALSE)
  bar <- function(fig, share, count, name, colour) {
    plotly::add_trace(fig, x = o$when, y = share, type = "bar", name = name, marker = list(color = colour),
                      text = sprintf("%.0f%%", share), textposition = "inside", textangle = 0,
                      hovertext = paste0(o$when, "<br>", name, ": ", fmt_count(count), " of ",
                                         fmt_count(o$n_observed), " (", sprintf("%.1f%%", share), ")"),
                      hoverinfo = "text")
  }
  plotly::plot_ly() %>%
    bar(o$degree_pct, o$n_degree, "Awarded a degree", CEDAR_SEMANTIC_COLORS[["positive"]]) %>%
    bar(o$enrolled_pct, o$n_enrolled, "Still enrolled, no degree", CEDAR_PALETTE[[2]]) %>%
    bar(o$gone_pct, o$n_gone, "Not enrolled, no degree", CEDAR_SEMANTIC_COLORS[["reference"]]) %>%
    plotly::layout(barmode = "stack",
                   xaxis = list(title = "", type = "category", categoryorder = "array", categoryarray = o$when),
                   yaxis = list(title = "Share of students followed that far", ticksuffix = "%",
                                range = c(0, 100)),
                   legend = list(orientation = "h", y = -0.15, traceorder = "normal"), margin = list(t = 20))
}

#' The crossing section as text
#' @param crossings `payload$crossings`.
#' @return Character vector, one element per line.
format_graduation_crossings <- function(crossings) {
  m <- crossings$meta
  head <- c("", paste0("## Reaching ", graduation_line_words(m$line, m$basis), " with no degree yet"),
            graduation_crossing_lead(crossings),
            paste0("Not placed: ", fmt_count(m$n_not_readable), " whose record began before the class lists or whose credit from elsewhere is not on record, ",
                   fmt_count(m$n_already_past), " already past it in their first term on record, ",
                   fmt_count(m$n_prior_degree), " who already held a degree."))
  if (m$n_passed == 0L) return(head)
  o <- graduation_crossing_outcomes(crossings, min_n = 1L)
  pct <- function(x) sprintf("%.1f%%", x)
  c(head, "", graduation_crossing_outcome_note(crossings),
    sprintf("  %-26s %9s %8s %9s %8s", "When", "Followed", "Degree", "Enrolled", "Gone"),
    sprintf("  %-26s %9s %8s %9s %8s", o$when, fmt_count(o$n_observed), pct(o$degree_pct), pct(o$enrolled_pct),
            pct(o$gone_pct)))
}

#' The last terms whose count is not final yet
#'
#' A last term is final once the terms after it have had time to show a
#' return: the terms `meta$later_return` could read (through its `through`).
#' The ones after it can still lose students who enroll again.
#' @param payload A `build_graduation_dashboard()` result.
#' @return The series' `exit_term`s still open to a return; none when no term has been read.
graduation_open_terms <- function(payload) {
  through <- payload$meta$later_return$through
  if (is.null(through) || is.na(through)) return(integer(0))
  payload$series$exit_term[payload$series$exit_term > through]
}

#' Far-along students who left, by last term
#'
#' The newest last terms (graduation_open_terms()) are drawn hatched and
#' shaded, and labelled: their counts come down as students enroll again.
plot_exit_series <- function(payload) {
  s <- payload$series
  labels <- vapply(s$exit_term, fmt_term, character(1))
  m <- payload$meta
  open <- s$exit_term %in% graduation_open_terms(payload)
  far <- graduation_far_words(m)
  # A group's students are all on one side of the degree's credits, or (past
  # the ceiling) counted whatever they earned: only a line's hover, or the
  # three groups', splits them.
  done <- if (length(m[["group"]]) != 1L) paste0(fmt_count(s$n_done), " with ", m$done_at, " earned or more<br>") else ""
  p <- plotly::plot_ly(
    x = labels, y = s$n_far, type = "bar", text = fmt_count(s$n_far), textposition = "outside", cliponaxis = FALSE,
    marker = list(color = CEDAR_PALETTE[[2]], opacity = ifelse(open, 0.55, 1),
                  pattern = list(shape = ifelse(open, "/", ""))),
    name = far,
    hovertext = paste0(labels, "<br>", fmt_count(s$n_far), " left with ", far, "<br>", done,
                       fmt_count(s$n_left), " left in all",
                       ifelse(open, "<br>Not final: some of these students will enroll again", "")),
    hoverinfo = "text", showlegend = FALSE) %>%
    plotly::layout(
      xaxis = list(title = "Last enrolled term", type = "category", categoryorder = "array",
                   categoryarray = labels),
      # Headroom, so a tall bar's count clears the "Not final" label above it.
      # Students are whole: a small scope's axis steps by one, never a half.
      yaxis = c(list(title = if (is.null(m[["group"]])) paste("Left with", far)
                             else if (length(m[["group"]]) == 1L) "Left in this group"
                             else "Left in one of the three groups",
                     range = c(0, 1.2 * max(c(s$n_far, 1), na.rm = TRUE)), tickformat = ",d"),
                if (max(c(s$n_far, 1), na.rm = TRUE) <= 5) list(dtick = 1)),
      margin = list(t = 40))
  mark_plotly_terms(p, labels[open], text = "Not final")
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The Graduation payload as text
#'
#' @param payload A `build_graduation_dashboard()` result.
#' @return Character vector, one element per line.
format_graduation_dashboard <- function(payload) {
  m <- payload$meta
  pct <- function(x) ifelse(is.na(x), "--", sprintf("%.1f%%", x))
  b <- graduation_band_table(payload)
  group_lines <- function(g) sprintf("  %-40s %6s %8s %7s %8s %10s %6s", substr(g$label, 1, 40), fmt_count(g$n),
                                     fmt_count(g$n_finished), pct(g$left_pct),
                                     fmt_count(g$n_done), fmt_count(g$n_flagged), fmt_count(g$n_pell))
  group_head <- sprintf("  %-40s %6s %8s %7s %8s %10s %6s", "", "Left", "Finished", "Left %", paste0(m$done_at, "+"),
                        "Standards", "Pell")
  c(
    "# Graduation: students who left without a degree",
    paste0("Enrollment settled through ", fmt_term(m$edge), "; degrees posted through ", fmt_term(m$degree_edge),
           ". ", fmt_count(m$n_not_judged), " last terms are too recent to judge (everyone still enrolled is among them)."),
    "", graduation_headline(payload), "",
    "## By credits earned when they stopped",
    sprintf("  %-14s %7s %7s %7s %7s %10s %10s %8s", "Credits", "Left", "At line", "Share", "Pell",
            paste0("GPA <", m$gpa_floor), paste0(m$credit_ceiling, "+ att."), "Either"),
    sprintf("  %-14s %7s %7s %7s %7s %10s %10s %8s", b$band, fmt_count(b$n), fmt_count(payload$bands$n_far),
            pct(b$share_pct), pct(b$pell_pct), pct(b$gpa_below_pct), pct(b$over_ceiling_pct), pct(b$flagged_pct)),
    paste0("  At line: ", graduation_far_words(m), "."),
    paste0("  ", fmt_count(m$n_last_term_added), if (m$n_last_term_added == 1L) " total includes" else " totals include",
           " the last term's own credits, added because the record was pulled before that term's grades were in it."),
    "",
    paste0("## Left with ", graduation_far_words(m), ", by last term"),
    sprintf("  %-12s %6s %8s %8s", "Term", "At line", paste0(m$done_at, "+"), "All"),
    sprintf("  %-12s %6s %8s %8s", vapply(payload$series$exit_term, fmt_term, character(1)),
            fmt_count(payload$series$n_far), fmt_count(payload$series$n_done),
            fmt_count(payload$series$n_left)),
    "", "## By college", group_head, group_lines(payload$colleges),
    "", "## By department", group_head, group_lines(payload$departments),
    "", "## By major", group_head, group_lines(payload$majors),
    if (!is.null(payload$required)) .format_graduation_required(payload),
    if (!is.null(payload$pace)) format_graduation_pace(payload$pace),
    unlist(lapply(payload$transfer, format_graduation_pace)),
    format_graduation_crossings(payload$crossings)
  )
}
