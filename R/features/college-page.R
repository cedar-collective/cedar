# college-page.R — one college beside the university: its students and its courses
#
# The College page says where a college's numbers ask for a look, by setting
# each against the college's own past and against the university's, never
# against other colleges: a small college's rate swings on a handful of
# students. It is a summary that links out to the page each figure comes from.
#
# "The college" is two things, kept apart in this payload and on the page:
#
#   students  the students whose major is in the college (a program's unit,
#             `primary_college_code`): how many came back the next term
#             (Retention) and the students who left without a degree
#             (Graduation).
#   courses   the courses the college teaches (a subject's unit, `college` on
#             the attempts): DFW grades in its lower-division courses (DFW
#             Rates).
#
# Nothing is counted here. Each figure is the line its own page already draws,
# read from that page's payload at the scope the page opens on: Retention's
# college groups (build_retention_dashboard()$groups), DFW Rates' by_college
# (build_dfw_dashboard()), and Graduation's three groups for the college and
# for everyone (build_graduation_groups()). This file picks out the college's
# line and the university's and sets them side by side. The figures shown are
# rounded once, in the display shapers and the text preview.
#
#   college_page_choices()        the colleges the page offers
#   build_college_page()          the payload
#   college_line_table()          one line's terms, the college beside the university
#   college_line_card()           one line's latest term, for its figure card
#   college_leaving_table()       the three groups who left, the college beside the university
#   college_page_method_notes()   how each part is counted
#   prepare_college_line_plot_data(), plotted by plot_rate_lines()
#   format_college_page()         the text preview

# The name of the line every college's line is set against.
COLLEGE_PAGE_UNIVERSITY <- "The university"

# What a line counts, in words: its rate, what a count of it is, and of what.
# `k_col` and `n_col` are the counts' column names in a table.
COLLEGE_PAGE_LINES <- list(
  returning = list(rate = "came back the next term", n = "students who could be followed",
                   k_col = "Came back", n_col = "Could be followed", y_title = "Came back the next term"),
  dfw = list(rate = "DFW rate", n = "attempts", k_col = "DFW grades", n_col = "Attempts", y_title = "DFW rate")
)

#' The colleges the College page offers
#'
#' Every college in the mapping files that has a student-term's primary major
#' in it or teaches a course attempt, by name.
#'
#' @param dims `cedar_dims`, with `colleges`.
#' @param student_terms `cedar_student_terms`, with `primary_college_code`.
#' @param attempts `cedar_attempts`, with `college`.
#' @return A named character vector: college codes, named "Name (CODE)",
#'   sorted by name.
college_page_choices <- function(dims, student_terms, attempts) {
  if (!"primary_college_code" %in% names(student_terms)) {
    stop("[college-page.R] student_terms lacks primary_college_code.", call. = FALSE)
  }
  if (!"college" %in% names(attempts)) stop("[college-page.R] attempts lacks college.", call. = FALSE)
  names_of <- college_code_names(dims)
  codes <- union(unique(student_terms$primary_college_code), unique(attempts$college))
  codes <- intersect(names(names_of), codes)
  codes <- codes[order(names_of[codes])]
  stats::setNames(codes, paste0(names_of[codes], " (", codes, ")"))
}

#' One college beside the university
#'
#' @param college A college code in `dims$colleges`.
#' @param dims `cedar_dims`.
#' @param retention `build_retention_dashboard()` output at the scope the
#'   Retention page opens on.
#' @param dfw `build_dfw_dashboard()` output at the scope the DFW Rates page
#'   opens on.
#' @param graduation_college,graduation_all `build_graduation_groups()` output
#'   at the scope the Graduation page opens on: for the college, and for every
#'   college.
#' @return A `college_page`: `college`, `college_name`, `students` (`returning`,
#'   a line; `leaving`, the three groups), `courses` (`dfw`, a line) and the
#'   scope each was read at (`scopes`). A line is `series` (one row per who and
#'   term: `who` "college" or "university", `term`, `k`, `n`, `pct`), `trend`
#'   (one row per who: `direction`, `slope`) and `absent` (why the college has
#'   no line, or NA).
build_college_page <- function(college, dims, retention, dfw, graduation_college, graduation_all) {
  names_of <- college_code_names(dims)
  if (length(college) != 1L || is.na(college) || !college %in% names(names_of)) {
    stop("[college-page.R] '", paste(college, collapse = ", "), "' is not a college in the mapping files.",
         call. = FALSE)
  }
  structure(list(
    college = college, college_name = unname(names_of[[college]]),
    students = list(returning = .college_return_line(retention, college),
                    leaving = .college_leaving(graduation_college, graduation_all)),
    courses = list(dfw = .college_dfw_line(dfw, college)),
    scopes = list(retention = retention$meta, dfw = c(dfw$meta, list(min_term_n = dfw$overall$meta$min_term_n)),
                  graduation = graduation_all$meta[c("first_exit_term", "last_exit_term", "edge", "degree_edge")])
  ), class = "college_page")
}

# One line: the college's rows and trend beside the university's.
.college_line <- function(college_rows, college_trend, all_rows, all_trend, absent) {
  rows <- function(r, who) {
    tibble::tibble(who = rep(who, NROW(r)), term = as.integer(r$term), k = as.integer(r$k),
                   n = as.integer(r$n), pct = as.numeric(r$pct))
  }
  trend <- function(t, who) {
    one <- NROW(t) == 1L
    tibble::tibble(who = who, direction = if (one) t$direction else NA_character_,
                   slope = if (one) t$slope else NA_real_)
  }
  list(series = dplyr::bind_rows(rows(college_rows, "college"), rows(all_rows, "university")),
       trend = dplyr::bind_rows(trend(college_trend, "college"), trend(all_trend, "university")),
       absent = if (NROW(college_rows) == 0L) absent else NA_character_)
}

# Retention's line for the college (its group) and every student's (series).
.college_return_line <- function(retention, code) {
  if (!inherits(retention, "retention_dashboard")) {
    stop("[college-page.R] retention must be build_retention_dashboard() output.", call. = FALSE)
  }
  need <- c("dimension", "group", "terms", "rates", "observable", "returned", "direction", "slope")
  missing <- setdiff(need, names(retention$groups))
  if (length(missing)) {
    stop("[college-page.R] retention$groups lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  g <- retention$groups[retention$groups$dimension == "college" & retention$groups$group %in% code, , drop = FALSE]
  college_rows <- if (nrow(g) == 1L) {
    tibble::tibble(term = g$terms[[1]], k = g$returned[[1]], n = g$observable[[1]], pct = g$rates[[1]])
  } else NULL
  all_rows <- tibble::tibble(term = retention$series$term, k = retention$series$n_returned,
                             n = retention$series$n_observable, pct = retention$series$return_pct)
  latest <- max(all_rows$term)  # MAX-TERM-OK: the latest term Retention's own series reads
  .college_line(college_rows, g, all_rows, retention$trend,
                absent = paste0("Fewer than ", fmt_count(retention$meta$min_n), " students in its majors could be ",
                                "followed in ", fmt_term(latest), ", so it has no line here."))
}

# DFW Rates' line for the college (by_college) and every college's (overall),
# over the terms each draws.
.college_dfw_line <- function(dfw, code) {
  if (!inherits(dfw, "dfw_dashboard")) {
    stop("[college-page.R] dfw must be build_dfw_dashboard() output.", call. = FALSE)
  }
  for (part in c("overall", "by_college")) {
    missing <- setdiff(c("term", "n_dfw", "n_attempts", "dfw_pct", "in_trend"), names(dfw[[part]]$terms))
    if (length(missing)) {
      stop("[college-page.R] dfw$", part, "$terms lacks ", paste(missing, collapse = ", "), call. = FALSE)
    }
  }
  shape <- function(t) tibble::tibble(term = t$term, k = t$n_dfw, n = t$n_attempts, pct = t$dfw_pct)
  ct <- dfw$by_college$terms
  ot <- dfw$overall$terms
  .college_line(shape(ct[ct$college %in% code & ct$in_trend, , drop = FALSE]),
                dfw$by_college$trend[dfw$by_college$trend$college %in% code, , drop = FALSE],
                shape(ot[ot$in_trend, , drop = FALSE]), dfw$overall$trend,
                absent = paste0("No term has ", fmt_count(dfw$overall$meta$min_term_n), " lower-division attempts in ",
                                "its courses, so it has no line here."))
}

# Graduation's three groups for the college beside everyone's.
.college_leaving <- function(college_groups, all_groups) {
  need <- c("group", "label", "who", "n_left", "left_share_pct")
  for (g in list(college_groups, all_groups)) {
    missing <- setdiff(need, names(g$groups))
    if (length(missing)) {
      stop("[college-page.R] a graduation result lacks ", paste(missing, collapse = ", "), call. = FALSE)
    }
  }
  rows <- college_groups$groups[need] %>%
    dplyr::rename(college_n = n_left, college_pct = left_share_pct) %>%
    dplyr::left_join(all_groups$groups[c("group", "n_left", "left_share_pct")] %>%
                       dplyr::rename(university_n = n_left, university_pct = left_share_pct),
                     by = "group", relationship = "one-to-one")
  list(rows = rows, college_left = college_groups$meta$n_left, university_left = all_groups$meta$n_left,
       min_n = all_groups$meta$exit_min_n)
}

# ── Display shapers ──────────────────────────────────────────────────────────

.college_page_check <- function(page) {
  if (!inherits(page, "college_page")) {
    stop("[college-page.R] expected build_college_page() output.", call. = FALSE)
  }
}

.college_page_line <- function(page, part) {
  .college_page_check(page)
  switch(part, returning = page$students$returning, dfw = page$courses$dfw,
         stop("[college-page.R] no line named '", part, "'.", call. = FALSE))
}

#' One line's terms, the college beside the university
#'
#' @param page `build_college_page()` output.
#' @param part "returning" or "dfw".
#' @return One row per term the university is read: `term`, the college's
#'   `college_k`, `college_n`, `college_pct` (NA where its line has no
#'   term) and the university's.
college_line_table <- function(page, part) {
  s <- .college_page_line(page, part)$series
  side <- function(who, prefix) {
    rows <- s[s$who == who, c("term", "k", "n", "pct"), drop = FALSE]
    names(rows)[-1] <- paste0(prefix, "_", names(rows)[-1])
    rows
  }
  side("university", "university") %>%
    dplyr::left_join(side("college", "college"), by = "term", relationship = "one-to-one") %>%
    dplyr::select(term, college_k, college_n, college_pct, university_k, university_n, university_pct) %>%
    dplyr::arrange(dplyr::desc(term))
}

#' One line's latest term, for its figure card
#'
#' @return list(`term` (the university's latest term), `college_pct`,
#'   `college_k`, `college_n` (NA when the college is not read that term),
#'   `university_pct`, `university_k`, `university_n`, `gap` (points, the
#'   college less the university, NA without the college), `absent`).
college_line_card <- function(page, part) {
  line <- .college_page_line(page, part)
  latest <- college_line_table(page, part)[1, , drop = FALSE]
  list(term = latest$term, college_pct = latest$college_pct, college_k = latest$college_k,
       college_n = latest$college_n, university_pct = latest$university_pct,
       university_k = latest$university_k, university_n = latest$university_n,
       gap = latest$college_pct - latest$university_pct, absent = line$absent)
}

#' The students who left without a degree, the college beside the university
#'
#' @return The three groups, one row each: `label`, `who`, the college's
#'   `college_n` and `college_pct` (its share of the college's students who
#'   left), and the university's.
college_leaving_table <- function(page) {
  .college_page_check(page)
  page$students$leaving$rows %>%
    dplyr::select(label, who, college_n, college_pct, university_n, university_pct)
}

#' A line's college and university, for plot_rate_lines()
#'
#' @return plot_rate_lines()'s rows: `line` (the college, then the
#'   university), `direction`, `term`, `term_label`, `pct`, `everyone` (the
#'   university's line) and `hover`.
prepare_college_line_plot_data <- function(page, part) {
  shown <- .college_page_line(page, part)
  words <- COLLEGE_PAGE_LINES[[part]]
  s <- shown$series
  label <- c(college = page$college_name, university = COLLEGE_PAGE_UNIVERSITY)
  rows <- tibble::tibble(
    line = factor(unname(label[s$who]), levels = unname(label)),
    direction = shown$trend$direction[match(s$who, shown$trend$who)],
    term = s$term, term_label = term_axis_factor(s$term), pct = s$pct, everyone = s$who == "university",
    hover = paste0(unname(label[s$who]), ", ", fmt_term(s$term), "<br>", sprintf("%.1f%%", s$pct), ": ",
                   fmt_count(s$k), " of ", fmt_count(s$n), " ", words$n))
  rows[order(rows$line, rows$term), , drop = FALSE]
}

#' How each part of the page is counted
#'
#' @param part "returning", "leaving" or "dfw".
#' @return A character vector, a sentence each.
college_page_method_notes <- function(page, part) {
  .college_page_check(page)
  r <- page$scopes$retention
  d <- page$scopes$dfw
  g <- page$scopes$graduation
  switch(part,
    returning = c(
      paste0("The students counted are the college's: a student is in the college whose major was their first ",
             "major that term. The rate is the share of them who came back the next regular term (a fall's next ",
             "term is the spring), with students who finished a degree left out, as Retention counts it."),
      paste0("Read as Retention opens: ", .college_term_type_words(r$term_type), " terms, ",
             .college_level_words(r$student_level), ", ", .college_campus_words(r$campus, "home campus"),
             ", followed into terms through ", fmt_term(r$edge), ", the last settled term."),
      paste0("A term is drawn for the college when at least ", fmt_count(r$min_n), " of its students could be ",
             "followed. A line's trend is named when it is more than the year-to-year scatter.")),
    leaving = c(
      paste0("The students counted are the college's: a student who left is in the college of the major they ",
             "last had. They left without a degree between ", fmt_term(g$first_exit_term), " and ",
             fmt_term(g$last_exit_term), ", and each is placed in a group by the credits they had when they left."),
      paste0("The share is of the students who left: the college's share of its own students who left, the ",
             "university's of everyone who left. The groups are Graduation's, read as it opens; a share stays ",
             "blank under ", fmt_count(page$students$leaving$min_n), " students.")),
    dfw = c(
      paste0("The courses counted are the college's: a course is in the college its subject is taught by, ",
             "whoever takes it. The rate is DFW grades over graded attempts in lower-division courses, as DFW ",
             "Rates counts it."),
      paste0("Read as DFW Rates opens: ", .college_term_type_words(d$term_type), " terms, ",
             .college_campus_words(d$campus, "teaching campus"), ", graded through ", fmt_term(d$graded_edge), "."),
      paste0("A term is drawn when it has at least ", fmt_count(d$min_term_n), " attempts. A line's trend is ",
             "named when it is more than the year-to-year scatter.")),
    stop("[college-page.R] no part named '", part, "'.", call. = FALSE))
}

.college_term_type_words <- function(term_type) {
  if (length(term_type) == 0L) return("all")
  paste(tolower(term_type), collapse = " and ")
}

.college_campus_words <- function(campus, kind) {
  if (length(campus) == 0L) return(paste0("every ", kind))
  paste0(kind, if (length(campus) > 1L) "es", " ", paste(campus, collapse = " and "))
}

.college_level_words <- function(level) {
  if (length(level) == 0L) return("every level")
  words <- CEDAR_STUDENT_LEVEL_LABELS[level]
  paste(tolower(ifelse(is.na(words), level, words)), collapse = " and ")
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The College page as text
#'
#' @return A character vector, one line each.
format_college_page <- function(page) {
  .college_page_check(page)
  pct <- function(x) ifelse(is.na(x), "—", sprintf("%.1f%%", x))
  line_text <- function(part) {
    card <- college_line_card(page, part)
    trend <- .college_page_line(page, part)$trend
    c(paste0("  ", fmt_term(card$term), ": ", page$college_name, " ", pct(card$college_pct),
             if (!is.na(card$college_n)) paste0(" (", fmt_count(card$college_k), " of ", fmt_count(card$college_n), ")"),
             "; ", COLLEGE_PAGE_UNIVERSITY, " ", pct(card$university_pct), " (", fmt_count(card$university_k), " of ",
             fmt_count(card$university_n), ")"),
      paste0("  Trend: ", paste0(c(page$college_name, COLLEGE_PAGE_UNIVERSITY), " ",
                                 ifelse(is.na(trend$direction), "not read", trend$direction), collapse = "; ")),
      if (!is.na(card$absent)) paste0("  ", card$absent))
  }
  leaving <- college_leaving_table(page)
  c(paste0("College: ", page$college_name, " (", page$college, ")"),
    "Students in its majors",
    " Coming back the next term",
    line_text("returning"),
    " Leaving without a degree",
    paste0("  ", leaving$label, ": ", page$college_name, " ", fmt_count(leaving$college_n), " (",
           pct(leaving$college_pct), "); ", COLLEGE_PAGE_UNIVERSITY, " ", fmt_count(leaving$university_n), " (",
           pct(leaving$university_pct), ")"),
    "Courses it teaches",
    " DFW grades in lower-division courses",
    line_text("dfw"))
}
