# Each Regstats screen's courses as a table: College > This Term opens one
# under its card, and Regstats shows one on each screen's tab until it is
# retired (ROADMAP). The six screens and their cards are REGSTATS_TAB_HIGHLIGHTS
# (R/features/regstats.R); a screen's rows are get_reg_stats()'s frame of the
# same name, kept on This Term's payload as `screens`.
#
# The columns are named in a reader's words: "Usual" is a course's average in
# its earlier terms of the same kind, and its spread is the standard deviation
# (SD), named after the plain words.
#
# Every colour is a token: a pill is cedar_tone_pill(), a shaded cell an alert
# surface, a fill bar the meter list's (cedar_share_coldef()).

# What each screen's list holds, under its card, in one sentence.
REGISTRATION_SCREEN_SENTENCES <- c(
  bumps       = "Courses with more students than their usual range.",
  dips        = "Courses with fewer students than their usual range.",
  waits       = paste("Courses with students still waiting for a seat, not counting anyone already registered in",
                      "the course. The Waitlists page counts the same way."),
  sat         = paste("Courses whose seats are full now, were full in several earlier terms, or are fuller than",
                      "they usually are."),
  early_drops = paste("Courses with many more early drops than usual, or many fewer. An early drop leaves no grade",
                      "and is not a DFW."),
  late_drops  = "Courses with many more late drops (withdrawals) than usual, or many fewer."
)

# A tier pill: how far a course sits outside its usual range, and which way.
.registration_tier_pill <- function(value) {
  cfg <- switch(value,
    critical_high   = list(tone = "critical",     lbl = "Critical \u2191"),
    critical_low    = list(tone = "critical",     lbl = "Critical \u2193"),
    moderate_high   = list(tone = "warning",      lbl = "Moderate \u2191"),
    moderate_low    = list(tone = "warning",      lbl = "Moderate \u2193"),
    marginally_high = list(tone = "warning-soft", lbl = "Marginal \u2191"),
    marginally_low  = list(tone = "warning-soft", lbl = "Marginal \u2193"),
    normal          = list(tone = "success",      lbl = "Normal"),
    list(tone = "neutral", lbl = value)
  )
  cedar_tone_pill(cfg$lbl, cfg$tone)
}

# A cell shaded by how many standard deviations its value sits from the
# course's usual one. Signed for Saturation, so only a course above its usual
# is shaded; either way for the others (.registration_sd_either()).
.registration_sd_shade <- function(sds) {
  if (is.na(sds)) return(list())
  if (sds >= 1.5) list(background = "var(--alert-critical-bg)", fontWeight = "600")
  else if (sds >= 1.0) list(background = "var(--alert-warning-bg)", fontWeight = "600")
  else if (sds >= 0.5) list(background = "var(--surface-warm)")
  else list()
}
.registration_sd_either <- function(value) .registration_sd_shade(abs(value))

# The codes a course used to carry, under its code (course_code_cell()).
.registration_former_codes <- function(df, i) {
  if ("former_codes" %in% names(df)) df$former_codes[[i]] else NA_character_
}

# A seat fill as the meter list's bar with its percentage, the bar in the
# critical colour once the course is near full (CEDAR_NEAR_FULL_FILL).
.registration_fill_cell <- function(value, title = NULL, extra = NULL) {
  if (is.na(value)) return("")
  text <- sprintf("%.0f%%", 100 * value)
  near_full <- value >= CEDAR_NEAR_FULL_FILL
  htmltools::div(
    class = "screen-fill-cell", title = title,
    htmltools::tags$svg(
      class = "meter-bar", role = "img", `aria-label` = text,
      htmltools::tags$rect(class = "meter-bar-track", width = "100%", height = "100%"),
      htmltools::tags$rect(class = paste(c("meter-bar-fill", if (near_full) "meter-bar-fill--full"), collapse = " "),
                           height = "100%", width = paste0(round(100 * min(max(value, 0), 1), 3), "%"))),
    htmltools::tags$span(class = "meter-list-figure", text),
    extra)
}

#' How a list names where a row sits: its term, its college, its part of term
#'
#' Regstats' own page gives each as its code. The section the College page
#' and the Dept Dashboard mount names them (Spring 2027, College of Fine
#' Arts, Second half), and leaves out a column the page's scope holds to one
#' value: the page has said it.
#'
#' @param fixed The columns the scope holds to one value ("term", "college";
#'   this_term_fixed_columns()): not drawn.
#' @param college_names College names by code (college_code_names()); needed
#'   when the college is drawn. A code the colleges file does not name is
#'   shown as its code, as the College box offers it.
#' @param formats The institution's section formats, which name each
#'   part-of-term code as the Part of term box does.
#' @return Column definitions for `term`, `college` and `part_term`.
registration_place_coldefs <- function(fixed = character(), college_names = NULL,
                                       formats = CEDAR_SECTION_FORMATS) {
  unknown <- setdiff(fixed, c("term", "college"))
  if (length(unknown) > 0L) {
    stop("registration_place_coldefs(): fixed is \"term\" or \"college\", got ", paste(unknown, collapse = ", "),
         call. = FALSE)
  }
  if (!"college" %in% fixed && is.null(college_names)) {
    stop("registration_place_coldefs(): a list that draws the college needs the colleges' names", call. = FALSE)
  }
  # A column the scope fixes is hidden and carries no cell: reactable draws a
  # hidden column's cells too, and a fixed college has no names to read.
  drawn <- function(column, def) if (column %in% fixed) reactable::colDef(show = FALSE) else def
  list(
    term = drawn("term", reactable::colDef(name = "Term", minWidth = 96, maxWidth = 110,
      cell = function(v) if (is.na(v)) "\u2014" else fmt_term(as.integer(v)))),
    # A name is longer than its code: it is set as the title is, so a row
    # keeps its height and the list its width.
    college = drawn("college", reactable::colDef(name = "College", minWidth = 110, maxWidth = 190,
      cell = function(v) {
        if (is.na(v)) return("\u2014")
        named <- unname(college_names[as.character(v)])
        htmltools::span(class = "text-sub", if (is.na(named)) as.character(v) else named)
      })),
    part_term = reactable::colDef(name = "Part of term", minWidth = 88, maxWidth = 120,
      cell = function(v) as.character(section_format_name("length", if (is.na(v)) "" else v, formats))))
}

# `places` (registration_place_coldefs()) replaces a list's own term, college
# and part-of-term columns, which give each as its code.
.registration_table <- function(df, columns, ..., places = NULL) {
  if (!is.null(places)) columns[names(places)] <- places
  reactable::reactable(
    df, theme = cedar_tbl_theme, striped = TRUE, highlight = TRUE, compact = TRUE,
    defaultPageSize = 10, showPageSizeOptions = TRUE, pageSizeOptions = c(10, 25, 50),
    columns = columns[intersect(names(columns), names(df))], ...)
}

#' One screen's list, under its card: its name, what it holds and its table,
#' under a rule in the card's colour
#'
#' @param h One row of [regstats_tab_highlights()].
#' @param table_id The table's output id, namespaced.
registration_screen_list <- function(h, table_id) {
  div(class = paste0("screen-list screen-list--series-", REGISTRATION_SCREEN_SERIES[[h$key]]),
      dashboard_subsection(
        h$tab, unname(REGISTRATION_SCREEN_SENTENCES[[h$key]]),
        if (h$courses > 0) reactable::reactableOutput(table_id)
        else empty_state(paste0("No course in this scope was flagged by ", h$tab, "."))))
}

#' One screen's courses as a table
#'
#' @param df The screen's frame from get_reg_stats() (`flagged$bumps`, ...).
#' @param key The screen: a REGSTATS_TAB_HIGHLIGHTS key.
#' @param nav For High Waitlists, the scope a Waiting count carries to the
#'   Waitlists page: `dept_code` and `level` (NULL for none).
#' @param places [registration_place_coldefs()], to name the term, college
#'   and part of term; NULL gives each as its code.
#' @return A reactable, or NULL when the screen flagged no course.
registration_screen_table <- function(df, key, nav = list(), places = NULL) {
  if (!key %in% REGSTATS_TAB_HIGHLIGHTS$key) {
    stop("registration_screen_table(): key is one of ", paste(REGSTATS_TAB_HIGHLIGHTS$key, collapse = ", "), call. = FALSE)
  }
  if (is.null(df) || nrow(df) == 0) return(NULL)
  df <- dplyr::ungroup(df)
  switch(key,
         waits = .registration_waits_table(df, nav, places),
         sat = .registration_sat_table(df, places),
         .registration_change_table(df, places))
}

# Enrollment Bumps and Dips, Early and Late Drops: each course against its
# usual range, with its trend across earlier terms.
.registration_change_table <- function(df, places = NULL) {
  if (all(c("trend_hist", "trend_terms") %in% names(df))) {
    mean_col <- intersect(c("dr_early_mean", "dr_late_mean", "census_enrl_mean"), names(df))[1]
    df$trend <- vapply(seq_len(nrow(df)), function(i) {
      trend_cell_html(df$trend_hist[[i]], df$trend_terms[[i]], df$term[i], pct = FALSE,
                      baseline_mean = df[[mean_col]][i], baseline_n = df$n_hist_terms[i])
    }, character(1))
    df <- dplyr::select(df, -dplyr::any_of(c("trend_hist", "trend_terms")))
  }
  # Term, Campus, College, Course, Title lead, then part of term and tier;
  # the trend and the number of earlier terms are last. A page reading two
  # campuses can list a course twice, so the campus is shown.
  df <- df %>%
    dplyr::relocate(dplyr::any_of(c("term", "campus", "college", "subject_course", "course_title", "part_term",
                                    "concern_tier"))) %>%
    dplyr::relocate(dplyr::any_of("n_hist_terms"), .after = dplyr::last_col())
  if ("trend" %in% names(df)) df <- dplyr::relocate(df, dplyr::any_of("trend"), .before = dplyr::any_of("n_hist_terms"))
  drop_col <- intersect(c("drop_early", "drop_late"), names(df))
  mean_col <- intersect(c("dr_early_mean", "dr_late_mean"), names(df))
  wording <- regstats_count_wording(df$at_census)
  cols <- list(
    concern_tier   = reactable::colDef(name = "How far off", width = 110, cell = .registration_tier_pill),
    subject_course = reactable::colDef(name = "Course", minWidth = 90,
      cell = function(v, index) course_code_cell(v, .registration_former_codes(df, index))),
    former_codes   = reactable::colDef(show = FALSE),
    course_title   = reactable::colDef(name = "Title", minWidth = 130,
      cell = function(v) if (!is.na(v)) htmltools::span(class = "text-sub", v) else ""),
    part_term      = cedar_pot_coldef(),
    college        = reactable::colDef(name = "College", minWidth = 84, maxWidth = 90),
    term           = reactable::colDef(name = "Term", maxWidth = 75),
    term_type      = reactable::colDef(show = FALSE),
    campus         = reactable::colDef(name = "Campus", minWidth = 80, maxWidth = 86),
    pop_sd         = reactable::colDef(name = "Usual spread (SD)", maxWidth = 90, align = "right",
                                       format = reactable::colFormat(digits = 2)),
    trend          = reactable::colDef(name = "Earlier terms", minWidth = 108, maxWidth = 150, align = "left", html = TRUE),
    n_hist_terms   = reactable::colDef(name = "Terms read", maxWidth = 85, align = "right"),
    census_enrl    = .registration_watch_count_coldef(df, if (wording$point == "census") "Students" else wording$column),
    # Beside the drops, the usual is of students, not of drops.
    census_enrl_mean = reactable::colDef(name = if (length(drop_col) > 0) "Usual students"
                                                else if (wording$point == "census") "Usual" else "Usual at census",
                                         maxWidth = 90, align = "right", format = reactable::colFormat(digits = 1)),
    at_census      = reactable::colDef(show = FALSE),
    drop_denominator = reactable::colDef(name = "Students counted", maxWidth = 90, align = "right"),
    drop_rate      = reactable::colDef(name = "Drop rate", maxWidth = 85, align = "right",
                                       format = reactable::colFormat(percent = TRUE, digits = 1)),
    drop_rate_mean = reactable::colDef(name = "Usual rate", maxWidth = 85, align = "right",
                                       format = reactable::colFormat(percent = TRUE, digits = 1)),
    drop_rate_change_pp = reactable::colDef(name = "Rate change, points", maxWidth = 95, align = "right",
                                            format = reactable::colFormat(digits = 1)),
    rate_hist_terms = reactable::colDef(name = "Terms with a rate", maxWidth = 90, align = "right"),
    sd_deviation   = reactable::colDef(name = "Off usual (SDs)", maxWidth = 85, align = "right",
                                       format = reactable::colFormat(digits = 2), style = .registration_sd_either),
    impacted       = reactable::colDef(name = "Students past the usual range", maxWidth = 110, align = "right",
      format = reactable::colFormat(digits = 1),
      style = function(v) {
        if (is.na(v) || v <= 0) list(color = "var(--text-muted)")
        else list(color = "var(--text-critical)", fontWeight = "600")
      })
  )
  if (length(drop_col) > 0) cols[[drop_col]] <- reactable::colDef(name = "Drops", maxWidth = 70, align = "right")
  if (length(mean_col) > 0) {
    cols[[mean_col]] <- reactable::colDef(name = "Usual drops", maxWidth = 85, align = "right",
                                          format = reactable::colFormat(digits = 1))
  }
  .registration_table(df, cols, places = places)
}

# High Waitlists: each course's students still waiting, each count a link to
# the Waitlists page at the row's own grain.
.registration_waits_table <- function(df, nav, places = NULL) {
  df <- dplyr::select(df, dplyr::any_of(c("term", "campus", "college", "subject_course", "former_codes",
                                          "course_title", "part_term", "gen_ed_area", "waiting")))
  cols <- list(
    campus         = reactable::colDef(name = "Campus", minWidth = 80, maxWidth = 86),
    subject_course = reactable::colDef(name = "Course", minWidth = 90,
      cell = function(v, index) course_code_cell(v, .registration_former_codes(df, index))),
    former_codes   = reactable::colDef(show = FALSE),
    course_title   = reactable::colDef(name = "Title", minWidth = 130,
      cell = function(v) if (!is.na(v)) htmltools::span(class = "text-sub", v) else ""),
    college        = reactable::colDef(name = "College", minWidth = 84, maxWidth = 90),
    part_term      = cedar_pot_coldef(),
    term           = reactable::colDef(name = "Term", maxWidth = 75),
    gen_ed_area    = reactable::colDef(name = "Gen Ed", maxWidth = 90),
    waiting        = reactable::colDef(name = "Waiting", maxWidth = 80, align = "right", cell = function(v, i) {
      if (is.na(v) || v <= 0) return(v)
      # The row is counted at course title, campus, college, term and part of
      # term: the link carries that scope to Waitlists, so its count cannot
      # broaden there.
      to <- list(course = df$subject_course[i], course_title = df$course_title[i], term = df$term[i],
                 campus = df$campus[i], college = df$college[i], pt = df$part_term[i],
                 dept = nav$dept_code, level = nav$level)
      to <- lapply(to, function(x) {
        x <- as.character(x)
        if (length(x) == 0 || all(is.na(x))) return("")
        x[is.na(x)] <- ""
        x
      })
      htmltools::tags$a(
        href = "javascript:void(0)",
        onclick = sprintf("Shiny.setInputValue('waitlist-wl_navigate',%s,{priority:'event'})",
                          jsonlite::toJSON(to, auto_unbox = TRUE)),
        v)
    })
  )
  .registration_table(df, cols, places = places)
}

# Saturation: each course's seats filled now and usually, which kind of full
# it is, and its fill across earlier terms.
.registration_sat_table <- function(df, places = NULL) {
  df$fill_trend <- if (all(c("fill_hist", "fill_hist_terms") %in% names(df))) {
    vapply(seq_len(nrow(df)), function(i) {
      trend_cell_html(df$fill_hist[[i]], df$fill_hist_terms[[i]], df$term[i], pct = TRUE,
                      baseline_mean = df$fill_rate_mean[i], baseline_n = df$n_hist_terms[i])
    }, character(1))
  } else {
    rep("", nrow(df))
  }
  # A course can be full now, full in several earlier terms (even if not now)
  # and fuller than it usually is, all at once: each says so.
  flag <- function(nm) if (nm %in% names(df)) as.logical(df[[nm]]) else rep(FALSE, nrow(df))
  pill <- function(txt, tone) as.character(cedar_tone_pill(txt, tone, compact = TRUE))
  full_now <- flag("is_full_now"); usually_full <- flag("is_chronic_hist"); hot <- flag("is_running_hot")
  df$status <- vapply(seq_len(nrow(df)), function(i) {
    paste(c(if (isTRUE(full_now[i])) pill("Full now", "critical"),
            if (isTRUE(usually_full[i])) pill("Usually full", "warning"),
            if (isTRUE(hot[i])) pill("Fuller than usual", "info")), collapse = "")
  }, character(1))
  shown <- c("term", "campus", "college", "subject_course", "former_codes", "course_title", "part_term", "status",
             "census_enrl", "capacity", "sections", "fill_rate", "fill_rate_mean", "fill_trend", "sd_above_mean",
             "n_chronic_terms", "n_hist_terms", "desr_snapshot_fill", "dr_late", "at_census")
  point <- regstats_count_wording(df$at_census)$row
  df <- df[, intersect(shown, names(df)), drop = FALSE]
  wording <- regstats_count_wording(df$at_census)
  cols <- list(
    desr_snapshot_fill = reactable::colDef(show = FALSE),
    dr_late         = reactable::colDef(show = FALSE),
    subject_course  = reactable::colDef(name = "Course", minWidth = 82,
      cell = function(v, index) course_code_cell(v, .registration_former_codes(df, index))),
    former_codes    = reactable::colDef(show = FALSE),
    course_title    = reactable::colDef(name = "Title", minWidth = 150,
      cell = function(v) if (!is.na(v)) htmltools::span(class = "text-sub", v) else ""),
    campus          = reactable::colDef(name = "Campus", minWidth = 80, maxWidth = 86),
    college         = reactable::colDef(name = "College", minWidth = 84, maxWidth = 90, align = "center"),
    part_term       = cedar_pot_coldef(),
    term            = reactable::colDef(name = "Term", maxWidth = 64, align = "center"),
    status          = reactable::colDef(name = "Status", minWidth = 132, align = "left", html = TRUE, sortable = FALSE),
    census_enrl     = .registration_watch_count_coldef(df, wording$column, maxWidth = 96),
    at_census       = reactable::colDef(show = FALSE),
    capacity        = reactable::colDef(name = "Seats", maxWidth = 60, align = "right"),
    sections        = reactable::colDef(name = "Sections", minWidth = 90, maxWidth = 96, align = "right"),
    # The class list's count is the fill's numerator; the hover gives the
    # schedule's own fill, pulled at another time, and a pill the late drops
    # the count includes.
    fill_rate       = reactable::colDef(name = "Filled", minWidth = 140, maxWidth = 178, align = "left",
      cell = function(value, index) {
        snapshot <- if ("desr_snapshot_fill" %in% names(df)) df$desr_snapshot_fill[index] else NA_real_
        late <- if ("dr_late" %in% names(df)) df$dr_late[index] else NA_real_
        .registration_fill_cell(
          value,
          title = paste0(if (point[index] == "at census") "Students at census" else "Students registered so far",
                         " divided by the scheduled seats. ",
                         if (!is.na(snapshot)) paste0("The schedule's own count fills ", round(snapshot * 100),
                                                      "%; it is pulled at another time.")
                         else "The schedule has no count of its own."),
          extra = if (!is.na(late) && late >= 5) {
            cedar_tone_pill(paste0("\u25be", late), "warning", compact = TRUE, title = paste0(late, " of them withdrew later"))
          })
      }),
    fill_rate_mean  = reactable::colDef(name = "Usually filled", minWidth = 110, maxWidth = 130, align = "left",
      cell = function(value) .registration_fill_cell(value)),
    fill_trend      = reactable::colDef(name = "Earlier terms", minWidth = 108, maxWidth = 150, align = "left", html = TRUE),
    sd_above_mean   = reactable::colDef(name = "Above usual (SDs)", maxWidth = 90, align = "right",
                                        format = reactable::colFormat(digits = 2), style = .registration_sd_shade),
    n_chronic_terms = reactable::colDef(name = "Terms full", maxWidth = 80, align = "right",
      style = function(v) {
        if (is.na(v)) return(list())
        if (v >= 5) list(color = "var(--text-critical)", fontWeight = "700")
        else if (v >= 3) list(color = "var(--status-warning)", fontWeight = "600")
        else list()
      }),
    n_hist_terms    = reactable::colDef(name = "Terms read", maxWidth = 78, align = "right")
  )
  .registration_table(df, cols, defaultSorted = list(fill_rate = "desc"), places = places)
}
