# this-term-signals.R — what is unusual in a college's courses this term
#
# The College page's This Term section: Regstats' screens for one college, or
# for every college, in the term being registered for, read at a glance. Each
# screen is a card: how many courses it raised and the three with the most
# students behind the flag (regstats_tab_highlights()). Under the cards, Worth
# a Look sets every raised course once, in three groups, by its count against
# its usual and how full its seats are (build_registration_watch()). Nothing
# is counted here: get_reg_stats() screens, and the two readers shape.
#
# The Dept Dashboard shows the same section for one department, read off the
# run of the screens it already holds (read_this_term_signals(),
# dashboard_this_term() in dept-dashboard.R): its scope names a department,
# and the method notes say so.
#
# The section reads one term, its campuses and its course levels, under the
# screens' thresholds. It opens on the term being registered for (the term in
# session until registration for the next begins: cedar_registration_term());
# a reader may pick another term the class lists hold, and change the levels
# and the thresholds, and the scope says whether the run is on the standard
# ones. A reader may also keep to some parts of the term (the second half
# alone, while its classes register): the parts are section_formats.csv's
# lengths, never a registrar's code, and none picked reads every part. The
# result is the
# page's own, kept by the module (cedar_shared_result()), so get_reg_stats()
# is asked not to keep its day's file (`disk_cache = FALSE`).
#
#   THIS_TERM_LEVELS                the course levels it offers
#   THIS_TERM_THRESHOLDS            the thresholds it reads, with their labels
#   this_term_choices()             the terms it offers
#   this_term_part_choices()        the parts of term it offers
#   this_term_part_words()          the parts a run kept to, in words
#   this_term_scope()               a run's scope, checked
#   build_this_term_signals()       the payload
#   read_this_term_signals()        the payload's parts read off a run of the
#                                   screens, for a page that has one already
#   regstats_threshold_sentences()  the thresholds in words (Regstats' too)
#   this_term_method_notes()        how the section is counted
#   format_this_term_signals()      the text preview

# The course levels a run may read, by their names on the page; it opens on
# lower division, as Regstats does.
THIS_TERM_LEVELS <- c(lower = "Lower division", upper = "Upper division", grad = "Graduate")
# The same, before "course" in a sentence.
.THIS_TERM_LEVEL_ADJECTIVES <- c(lower = "lower-division", upper = "upper-division", grad = "graduate")
THIS_TERM_DEFAULT_LEVEL <- "lower"

# The screens' thresholds, by the names the page gives them.
THIS_TERM_THRESHOLDS <- c(min_impacted = "Min Impacted", pct_sd = "Min SDs",
                          chronic_fill_rate = "Chronic Fill Rate",
                          min_wait = "Min Waiting", min_sat_terms = "Min Terms at Cap")

#' The terms This Term offers
#'
#' Every term the loaded class lists and schedule both hold: a term with no
#' class list has no students to count, and one with no schedule no seats to
#' set them against. The term the section opens on is always offered, as it
#' has been read since the section was built, whatever it holds: it is a
#' setting (`cedar_default_term`) until registration for a later term begins.
#'
#' @param terms `cedar_terms`.
#' @param opens_on The term the section opens on (`cedar_default_reg_term`).
#' @return Integer term codes, newest first, `opens_on` among them.
this_term_choices <- function(terms, opens_on) {
  missing <- setdiff(c("term", "is_enrolled", "section_rows"), names(terms))
  if (length(missing) > 0L) {
    stop("[this-term-signals.R] this_term_choices() needs cedar_terms column(s): ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  opens_on <- suppressWarnings(as.integer(opens_on))
  if (length(opens_on) != 1L || is.na(opens_on)) {
    stop("[this-term-signals.R] this_term_choices() needs the one term the section opens on.", call. = FALSE)
  }
  held <- terms$is_enrolled %in% TRUE & !is.na(terms$section_rows) & terms$section_rows > 0L
  sort(unique(c(as.integer(terms$term[held]), opens_on)), decreasing = TRUE)
}

#' The parts of term This Term offers
#'
#' @param formats `CEDAR_SECTION_FORMATS` (validate_section_formats()).
#' @return The lengths the institution's file gives a part-of-term code,
#'   in display order: the platform's format names, named by their labels.
this_term_part_choices <- function(formats) {
  missing <- setdiff(c("axis", "code", "format"), names(formats))
  if (length(missing) > 0L) {
    stop("[this-term-signals.R] this_term_part_choices() needs section formats column(s): ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  held <- unique(formats$format[formats$axis == "length"])
  parts <- names(CEDAR_SECTION_LENGTH_LABELS)[names(CEDAR_SECTION_LENGTH_LABELS) %in% held]
  stats::setNames(parts, unname(CEDAR_SECTION_LENGTH_LABELS[parts]))
}

#' The parts of term a run kept to, in words
#'
#' @param part A scope's `part` (this_term_scope()): NULL for every part.
#' @return "second half only", "first half and second half only"; NULL when
#'   the run read every part of the term.
this_term_part_words <- function(part) {
  if (is.null(part)) return(NULL)
  paste0(paste(tolower(CEDAR_SECTION_LENGTH_LABELS[part]), collapse = " and "), " only")
}

#' A This Term run's scope, checked
#'
#' @param college A college code, or NULL (or "") for every college.
#' @param term One term code: the term being registered for, or the term a
#'   reader picked.
#' @param campus The teaching campuses read.
#' @param level Course levels (`THIS_TERM_LEVELS` names); none reads every level.
#' @param thresholds The five screens' thresholds (`THIS_TERM_THRESHOLDS`).
#' @param standard The standard thresholds, to say whether a run is on them.
#' @param offered The terms a reader may pick ([this_term_choices()]); given,
#'   `term` must be one of them.
#' @param part Parts of the term to keep to (`CEDAR_SECTION_LENGTH_LABELS`
#'   names: "second_half"); none reads every part.
#' @return A list: `college` (NULL for every college), `term` (integer),
#'   `campus`, `level` (NULL for every level), `part` (NULL for every part of
#'   the term; otherwise in display order), `thresholds` (numeric, in
#'   `THIS_TERM_THRESHOLDS` order) and `standard` (TRUE when every threshold
#'   is its standard value).
this_term_scope <- function(college, term, campus, level, thresholds, standard, offered = NULL, part = NULL) {
  college <- as.character(college %||% character(0))
  college <- college[nzchar(college)]
  if (length(college) > 1L) stop("[this-term-signals.R] A run reads one college, or every college.", call. = FALSE)
  term <- suppressWarnings(as.integer(term))
  if (length(term) != 1L || is.na(term)) {
    stop("[this-term-signals.R] A run reads one term, as a term code.", call. = FALSE)
  }
  if (!is.null(offered) && !term %in% as.integer(offered)) {
    stop("[this-term-signals.R] ", fmt_term(term), " is not offered: it has no class list or no schedule on file.",
         call. = FALSE)
  }
  campus <- sort(unique(as.character(campus)))
  if (length(campus) == 0L) stop("[this-term-signals.R] A run needs its campuses.", call. = FALSE)
  level <- sort(unique(as.character(level %||% character(0))))
  unknown <- setdiff(level, names(THIS_TERM_LEVELS))
  if (length(unknown) > 0L) {
    stop("[this-term-signals.R] Unknown course level: ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  part <- unique(as.character(part %||% character(0)))
  part <- part[nzchar(part)]
  unknown <- setdiff(part, names(CEDAR_SECTION_LENGTH_LABELS))
  if (length(unknown) > 0L) {
    stop("[this-term-signals.R] Unknown part of term: ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  part <- names(CEDAR_SECTION_LENGTH_LABELS)[names(CEDAR_SECTION_LENGTH_LABELS) %in% part]
  read <- function(values, what) {
    missing <- setdiff(names(THIS_TERM_THRESHOLDS), names(values))
    if (length(missing) > 0L) {
      stop("[this-term-signals.R] ", what, " lack ", paste(missing, collapse = ", "), call. = FALSE)
    }
    out <- vapply(names(THIS_TERM_THRESHOLDS), function(k) suppressWarnings(as.numeric(values[[k]])), numeric(1))
    if (anyNA(out)) {
      stop("[this-term-signals.R] ", what, " need a number for ",
           paste(names(out)[is.na(out)], collapse = ", "), call. = FALSE)
    }
    out
  }
  values <- read(thresholds, "The thresholds")
  standard <- read(standard, "The standard thresholds")
  list(college = if (length(college)) college else NULL, term = term, campus = campus,
       level = if (length(level)) level else NULL, part = if (length(part)) part else NULL,
       thresholds = as.list(values), standard = isTRUE(all.equal(values, standard)))
}

#' What is unusual this term in a college's courses, or every college's
#'
#' @param students `cedar_registrations`, as the app loads it.
#' @param sections `cedar_sections`.
#' @param course_terms `cedar_course_terms`.
#' @param scope [this_term_scope()].
#' @param dims `cedar_dims`, for the college's name.
#' @param formats `CEDAR_SECTION_FORMATS`, which says the part-of-term codes
#'   each part is; needed when the scope keeps to some parts.
#' @return A list: `scope` (with `college_name`: NA for every college, or a
#'   code the mapping files do not name; the page offers only named ones),
#'   `cards` ([regstats_tab_highlights()]: one row a screen), `screens`
#'   (each screen's rows from get_reg_stats(), named by the card's `key`: the
#'   list a card opens), `watch`
#'   ([build_registration_watch()]), `plot`
#'   ([prepare_registration_watch_plot_data()]), `saturation`
#'   ([prepare_saturation_plot_data()]), `count_point` (where the
#'   counts sit against census, a row per part of term), `baseline` (the
#'   earlier terms read: `n_hist_terms`, `scope`, `coverage_note`) and
#'   `course_key_note` (the courses that ran under another code, or NULL).
build_this_term_signals <- function(students, sections, course_terms, scope, dims, formats = NULL) {
  need <- c("college", "term", "campus", "level", "thresholds", "standard")
  if (!is.list(scope) || !all(need %in% names(scope))) {
    stop("[this-term-signals.R] build_this_term_signals() takes this_term_scope()'s scope.", call. = FALSE)
  }
  opt <- list(course_campus = scope$campus, course_college = scope$college, term = as.character(scope$term),
              level = scope$level, thresholds = scope$thresholds, disk_cache = FALSE)
  part <- scope[["part"]]
  if (!is.null(part)) {
    # The parts are the institution's lengths; the screens filter on its codes.
    if (is.null(formats)) {
      stop("[this-term-signals.R] A run that keeps to a part of the term needs the section formats.", call. = FALSE)
    }
    offered <- this_term_part_choices(formats)
    if (length(setdiff(part, offered)) > 0L) {
      stop("[this-term-signals.R] section_formats.csv gives no part-of-term code for: ",
           paste(setdiff(part, offered), collapse = ", "), call. = FALSE)
    }
    opt$pt <- sort(unique(formats$code[formats$axis == "length" & formats$format %in% part]))
  }
  flagged <- get_reg_stats(students, sections, opt, course_terms = course_terms)
  names_of <- college_code_names(dims)
  c(list(scope = c(scope, list(college_name = if (is.null(scope$college)) NA_character_
                                              else unname(names_of[scope$college])))),
    # Every college at once is read college by college too.
    if (is.null(scope$college)) list(colleges = prepare_college_near_full(flagged, names_of)),
    read_this_term_signals(flagged))
}

#' This Term's cards, lists and Worth a Look, read off a run of the screens
#'
#' What build_this_term_signals() shows of its own run. A page that already
#' holds a run for its own scope (the Dept Dashboard's, for one department)
#' reads the same parts from it, so the two pages draw one thing.
#'
#' @param flagged get_reg_stats() output.
#' @return A list: `cards`, `screens`, `watch`, `plot`, `saturation`, `count_point`,
#'   `baseline` and `course_key_note`, as build_this_term_signals() returns
#'   them.
read_this_term_signals <- function(flagged) {
  if (!is.list(flagged) || is.data.frame(flagged) || is.null(flagged[["baseline_info"]])) {
    stop("[this-term-signals.R] read_this_term_signals() takes get_reg_stats()'s output.", call. = FALSE)
  }
  watch <- build_registration_watch(flagged)
  base <- flagged$baseline_info
  list(
    cards = regstats_tab_highlights(flagged),
    screens = this_term_screens(flagged),
    watch = watch,
    plot = prepare_registration_watch_plot_data(watch),
    saturation = prepare_saturation_plot_data(flagged),
    count_point = flagged$count_point,
    baseline = list(n_hist_terms = base$n_hist_terms, scope = base$scope, coverage_note = base$coverage_note),
    course_key_note = flagged$course_key_info$note)
}

#' Each screen's courses, as the list under its card
#'
#' A card counts its screen's courses (regstats_tab_highlights()); its list is
#' the same screen's rows, ungrouped. High Waitlists' card reads its students
#' by course and its list by course title, so a topics course is one count on
#' the card and a row a title in the list.
#'
#' @param flagged get_reg_stats() output.
#' @return A named list of tibbles, one a REGSTATS_TAB_HIGHLIGHTS key.
this_term_screens <- function(flagged) {
  keys <- REGSTATS_TAB_HIGHLIGHTS$key
  missing <- keys[!vapply(keys, function(k) is.data.frame(flagged[[k]]), logical(1))]
  if (length(missing) > 0L) {
    stop("[this-term-signals.R] this_term_screens(): flagged has no ", paste(missing, collapse = ", "), " table",
         call. = FALSE)
  }
  stats::setNames(lapply(keys, function(k) dplyr::ungroup(flagged[[k]])), keys)
}

#' The columns of a list that the page's scope holds to one value
#'
#' A list under a card repeats nothing the page has already said: the term is
#' the section's own, and a run for one college or one department has one
#' college to name.
#'
#' @param scope A payload's scope: [this_term_scope()]'s, or the Dept
#'   Dashboard's (`dept_code`; dashboard_this_term()).
#' @return The columns not to draw: "term", and "college" when the scope is
#'   one college or one department.
this_term_fixed_columns <- function(scope) {
  if (!is.list(scope) || length(scope[["term"]]) != 1L || is.na(scope[["term"]])) {
    stop("[this-term-signals.R] this_term_fixed_columns() takes a payload's scope, with its one term.",
         call. = FALSE)
  }
  one_unit <- length(scope[["college"]]) > 0L || length(scope[["dept_code"]]) > 0L
  c("term", if (one_unit) "college")
}

#' The screens' thresholds in words
#'
#' @param th The thresholds (`min_impacted`, `pct_sd`, `min_wait`,
#'   `chronic_fill_rate`, `min_sat_terms`).
#' @return Three sentences: enrollment and drops, waitlists, full classes.
regstats_threshold_sentences <- function(th) {
  one_sd <- isTRUE(as.numeric(th$pct_sd) == 1)
  c(
    sprintf(paste0(
      "Enrollment and drops: we list a course when it is more than %s %s outside its usual range. The usual range is its ",
      "average in earlier terms, give or take %s of its usual ups and downs (%s)."),
      th$min_impacted, if (isTRUE(as.numeric(th$min_impacted) == 1)) "student" else "students", if (one_sd) "the size" else paste(th$pct_sd, "times the size"),
      if (one_sd) "one standard deviation" else paste(th$pct_sd, "standard deviations")),
    sprintf("Waitlists: at least %s %s still waiting, not counting anyone already registered in the course.",
            th$min_wait, if (isTRUE(as.numeric(th$min_wait) == 1)) "student is" else "students are"),
    sprintf(paste0(
      "Full classes: at least %s%% of the seats are taken. A course is always full when that was true in at least %s earlier ",
      "%s of the same season. It also needs at least %s %s at census."),
      round(as.numeric(th$chronic_fill_rate) * 100), th$min_sat_terms,
      if (isTRUE(as.numeric(th$min_sat_terms) == 1)) "term" else "terms", th$min_impacted,
      if (isTRUE(as.numeric(th$min_impacted) == 1)) "student" else "students"))
}

#' How the This Term section is counted
#'
#' @param payload [build_this_term_signals()], or a page's own scope with
#'   [read_this_term_signals()]'s parts. The scope names whose courses were
#'   read: a `dept_code` (the Dept Dashboard), a `college`, or neither for
#'   every college; a scope with no `campus` read every campus.
#' @return Arguments for `cedar_method_notes()`: `start`, `count`, `compare`,
#'   `left_out`, `caution` and `statistics`.
this_term_method_notes <- function(payload) {
  s <- payload$scope
  w <- payload$watch
  taught <- if (!is.null(s[["dept_code"]])) "the department teaches"
            else if (is.null(s[["college"]])) "taught" else "the college teaches"
  where <- if (is.null(s[["campus"]])) "on every campus" else paste("at", paste(s[["campus"]], collapse = " and "))
  levels <- if (is.null(s$level)) "" else paste0(paste(.THIS_TERM_LEVEL_ADJECTIVES[s$level], collapse = " and "), " ")
  part <- this_term_part_words(s[["part"]])
  near_full <- format(100 * .registration_watch_near_full(w$meta))
  usually <- w$meta$n_usually_full
  list(
    start = paste0(
      "We take every ", levels, "course ", taught, " ", where, " in ", fmt_term(s$term),
      if (!is.null(part)) paste0(" (", part, ")"),
      ", and count its students and its drops from the class lists."),
    count = c(
      "Each card is one list: courses with more students than usual, courses with fewer, courses with students still waiting for a seat, full courses, and courses with more early drops or more late withdrawals than usual. A card gives how many courses are on its list and the three with the most students behind it.",
      "Worth a look takes every course on any list and shows it once, for each campus, by the first of these that fits:",
      paste0(REGISTRATION_WATCH_PATTERNS$label, ": ", REGISTRATION_WATCH_PATTERNS$sentence, "."),
      sprintf("Saturation, Term After Term takes every course that was near full in at least %s earlier %s of the same season, whether or not it is on another chart.",
              payload$saturation$min_terms, if (payload$saturation$min_terms == 1L) "term" else "terms"),
      if (!is.null(payload[["colleges"]]))
        sprintf("Near Full, College by College takes every course with seats and students enough to judge, unusual or not, once for each campus and part of the term. A college's share is its courses that are near full, divided by all of its courses counted this way.%s",
                if (length(payload$colleges$too_few)) paste0(
                  " Colleges with fewer than ", payload$colleges$min_courses, " such courses are left off the chart: ",
                  paste(payload$colleges$too_few, collapse = ", "), ".") else ""),
      "The number of students is the count at census, or the number registered so far if census has not come. The usual number is the average at census in earlier terms of the same season."),
    compare = c(
      "We compare each course with its own earlier terms of the same season and the same part of term.",
      regstats_threshold_sentences(s$thresholds),
      sprintf("Near full means at least %s%% of the seats are taken.", near_full),
      if (!is.null(payload$baseline$n_hist_terms))
        paste0("The earlier terms used: ", payload$baseline$n_hist_terms, " earlier term",
               if (payload$baseline$n_hist_terms != 1) "s", ", ", payload$baseline$scope, "."),
      payload$baseline$coverage_note,
      payload$course_key_note),
    left_out = c(
      sprintf("%d %s near full most terms, with nothing else unusual. We leave %s out of Worth a Look's four charts and draw %s on Saturation.",
              usually, if (usually == 1) "course is" else "courses are", if (usually == 1) "it" else "them",
              if (usually == 1) "it" else "them"),
      registration_watch_plot_note(payload$plot)),
    caution = "A course on a list is unusual for itself. The list does not say why, and it is not a statistical test. With many courses, some will be outside their usual range by chance.",
    statistics = "regstats#unusual-terms")
}

#' The This Term payload as text
#'
#' @param payload [build_this_term_signals()].
#' @return One string: the scope, each card's count and top courses, then
#'   Worth a Look by pattern.
format_this_term_signals <- function(payload) {
  s <- payload$scope
  cards <- payload$cards
  card_lines <- vapply(seq_len(nrow(cards)), function(i) {
    top <- cards$top[[i]]
    value <- if (cards$key[i] == "sat") sprintf("%.1f%%", 100 * top$value) else format(round(top$value), big.mark = ",")
    paste0("  ", cards$tab[i], ": ", cards$courses[i], if (cards$courses[i] == 1) " course" else " courses",
           if (nrow(top)) paste0(" (", paste0(top$label, " ", value, collapse = "; "), ")") else "")
  }, character(1))
  paste(c(
    paste0(fmt_term(s$term), "; ", if (is.null(s$college)) "every college" else
             paste0(s$college_name, " (", s$college, ")"), "; ", paste(s$campus, collapse = ", "), "; ",
           if (is.null(s$level)) "every level" else paste(s$level, collapse = ", "), "; ",
           if (!is.null(s[["part"]])) paste0(this_term_part_words(s[["part"]]), "; "),
           if (isTRUE(s$standard)) "standard thresholds" else "changed thresholds"),
    paste0("Counts: ", regstats_count_point_fact(payload$count_point)),
    "", "Each screen:", card_lines, "",
    format_registration_watch(payload$watch)), collapse = "\n")
}
