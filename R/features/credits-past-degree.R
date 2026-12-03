# credits-past-degree.R — the payload for the past-120 sections of Bird's Eye > Graduation > Has the Credits
#
# Who has more credits than a bachelor's degree asks for, in which programs,
# and what are they taking? Two sets of students, never added together: the
# students enrolled this fall who have the credits (the page's middle group,
# graduation_group(): at or past the line in earned credits and under the
# ceiling in attempted ones; get_credit_standing(), the running timeline,
# readable students only), and the graduates, by the credits on their degree
# record (get_degree_credits(): the registrar's total, every graduate). A
# student past the ceiling is the page's third group and is not counted here;
# where each group was a year later is graduation-groups.R's. This file scopes the two for the page, lays the
# programs side by side, graduates' credits first and beside them what each
# program's degree asks for where a degree plan is on file
# (degree_credit_totals()), and holds the page's figures, tables and charts.
# One text rendering, format_credits_past_degree(), is the only place a
# number is rounded.
#
#   build_credits_past_degree()      the payload
#   credits_past_degree_level()      the one level the view is read at
#   past_degree_enrolled_parts(), past_degree_brought_parts()   the two figures
#   past_degree_program_table()      the programs, for display
#   plot_degree_credits()
#   format_credits_past_degree()     the text preview

# Credits brought from elsewhere: lower edges after "None".
PAST_DEGREE_BROUGHT_BREAKS <- c(1, 30, 60)
PAST_DEGREE_BROUGHT_LABELS <- c("None", "1 to 29", "30 to 59", "60 or more")
# The term type whose graduates the term-by-term chart draws: one term type a
# line (a spring's graduates and a summer's are different groups).
PAST_DEGREE_SERIES_TERM_TYPE <- "spring"

#' The level a bachelor's degree is earned at
#'
#' The level the Graduation page opens on (graduation_default_scope()): the
#' first the institution's student_levels file lists.
credits_past_degree_level <- function() names(CEDAR_STUDENT_LEVEL_LABELS)[[1]]

#' The payload for the past-120 sections of Graduation > Has the Credits
#'
#' @param student_terms,programs,degrees,attempts The loaded tables.
#' @param dims The dimension tables, to name majors.
#' @param degree_totals Optional: the credits each major's degree asks for
#'   (`degree_credit_totals()`: `major_code`, `credits_min`, `credits_max`,
#'   `n_plans`, `n_draft`). Without it no program has a total.
#' @param opt `data_edges` (required), `student_level` (required), `campus`,
#'   `college`, `min_list` (students past the line, or graduates, a major
#'   needs to be listed; default 10), `min_n` (students a course, or a
#'   major's followed group, needs; default 10).
#' @param standing Optional: `get_credit_standing()` already built for this
#'   scope (the page builds it once and reads it here and in
#'   `build_graduation_groups()`). One built under another scope is refused.
#' @return list(`standing` (get_credit_standing()), `graduates`
#'   (get_degree_credits()), `enrolled` (this fall's students with the
#'   credits: `bands`, `brought`), `programs` (one row a listed major, the one
#'   whose middle graduate finished with the most credits first; `asks_min`
#'   and `asks_max` are what its degree asks for, NA with no plan on file),
#'   `grad_series` (one row a spring: graduates by band, with each band's
#'   trend), `meta`).
build_credits_past_degree <- function(student_terms, programs, degrees, attempts, dims, degree_totals = NULL,
                                      opt = list(), standing = NULL) {
  min_list <- as.integer(opt$min_list %||% 10L)
  min_n <- as.integer(opt$min_n %||% 10L)
  totals <- degree_totals %||% tibble::tibble(major_code = character(), credits_min = numeric(),
                                              credits_max = numeric(), n_plans = integer(), n_draft = integer())
  missing <- setdiff(c("major_code", "credits_min", "credits_max", "n_plans", "n_draft"), names(totals))
  if (length(missing) > 0L) {
    stop("[credits-past-degree.R] degree_totals lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  scope <- opt[intersect(names(opt), c("data_edges", "student_level", "campus", "college", "dept_code"))]
  if (is.null(standing)) {
    standing <- get_credit_standing(student_terms, programs, degrees, attempts, c(scope, list(min_n = min_n)))
  } else if (!identical(standing$meta$scope, list(student_level = opt$student_level, campus = opt$campus,
                                                  college = opt$college, dept_code = opt$dept_code)) ||
             !identical(standing$meta$min_n, min_n)) {
    stop("[credits-past-degree.R] `standing` was built under another scope than `opt`.", call. = FALSE)
  }
  graduates <- get_degree_credits(degrees, student_terms, c(scope, list(min_n = min_list)))
  sm <- standing$meta
  line <- sm$line
  # The first band has no lower edge of its own.
  past_bands <- sm$bands[c(FALSE, sm$breaks >= line)]
  latest <- sm$latest_term
  now <- standing$students %>% filter(term %in% latest)
  then <- standing$students %>% filter(term %in% sm$followed_term)
  # The students with the credits: at or past the line, under the ceiling.
  past_now <- now %>% filter(group %in% "credits")

  brought <- past_now %>%
    mutate(band = factor(PAST_DEGREE_BROUGHT_LABELS[findInterval(elsewhere, PAST_DEGREE_BROUGHT_BREAKS) + 1L],
                         levels = PAST_DEGREE_BROUGHT_LABELS)) %>%
    count(band, name = "n", .drop = FALSE)
  outcome_counts <- function(rows) {
    rows %>% summarize(n = n(), n_followed = sum(!is.na(outcome)), n_degree = sum(outcome %in% "degree"),
                       n_enrolled = sum(outcome %in% "enrolled"), n_gone = sum(outcome %in% "gone"), .groups = "drop")
  }
  # A major's students with the credits, of its students close to a degree
  # or with the credits: the two groups under the ceiling.
  major_now <- now %>%
    group_by(primary_major_code) %>%
    summarize(n_near = sum(group %in% c("close", "credits")), n_past = sum(group %in% "credits"), .groups = "drop")
  major_then <- then %>% filter(group %in% "credits") %>% group_by(primary_major_code) %>% outcome_counts() %>%
    rename(n_then = n)
  major_grads <- graduates$by_major %>%
    transmute(primary_major_code = major_code, n_graduates = n, median_credits = median,
              n_past_30 = .data[[paste0("n_", max(graduates$meta$breaks))]])
  listed <- major_now %>%
    full_join(major_grads, by = "primary_major_code", relationship = "one-to-one") %>%
    left_join(major_then, by = "primary_major_code", relationship = "one-to-one") %>%
    mutate(across(c(n_near, n_past), ~ dplyr::coalesce(.x, 0L)))
  shown <- listed %>% filter(n_past >= min_list | !is.na(n_graduates))
  shown <- shown %>%
    # What the program's degree asks for, where a plan is on file.
    left_join(totals %>% transmute(primary_major_code = major_code, asks_min = credits_min, asks_max = credits_max,
                                   n_plans, n_plans_draft = n_draft),
              by = "primary_major_code", relationship = "many-to-one") %>%
    mutate(label = dplyr::coalesce(unname(name_program_codes(primary_major_code, dims)[primary_major_code]),
                                   "No major on record"),
           # A rate needs enough students under it.
           past_share = ifelse(n_near >= min_n, n_past / n_near, NA_real_),
           followed_enough = !is.na(n_followed) & n_followed >= min_n) %>%
    # The programs whose graduates finish with the most credits first: ranked
    # by count the table would list the largest programs. A program with too
    # few graduates to have a middle comes after the ones that have one.
    arrange(desc(median_credits), desc(n_past), primary_major_code)

  # The programs with students past the line that are too small to list.
  unlisted <- listed %>% filter(!primary_major_code %in% shown$primary_major_code)

  list(standing = standing, graduates = graduates,
       enrolled = list(bands = past_now %>% count(band, name = "n", .drop = FALSE) %>%
                         filter(band %in% past_bands) %>% transmute(band = as.character(band), n),
                       brought = brought),
       programs = shown, grad_series = .past_degree_grad_series(graduates),
       meta = list(line = line, near = sm$near, ceiling = sm$ceiling, latest_term = latest,
                   followed_term = sm$followed_term, course_term = sm$course_term,
                   n_past = nrow(past_now), n_placed = nrow(now),
                   n_not_readable = sum(standing$terms$n_not_readable[standing$terms$term %in% latest]),
                   n_prior_degree = sum(standing$terms$n_prior_degree[standing$terms$term %in% latest]),
                   mean_brought = if (nrow(past_now) > 0L) mean(past_now$elsewhere) else NA_real_,
                   mean_here = if (nrow(past_now) > 0L) mean(past_now$earned_here) else NA_real_,
                   n_majors_unlisted = sum(unlisted$n_past > 0L), n_past_unlisted = sum(unlisted$n_past),
                   # Listed programs by what is known of their degree's total.
                   n_with_total = sum(!is.na(shown$asks_min)),
                   n_two_totals = sum(shown$asks_min != shown$asks_max, na.rm = TRUE),
                   n_total_draft = sum(shown$n_plans_draft > 0L, na.rm = TRUE),
                   min_list = min_list, min_n = min_n, settled_edge = sm$settled_edge, graded_edge = sm$graded_edge,
                   degree_edge = sm$degree_edge, scope = sm$scope))
}

# One row a term of the series' term type: graduates in each band, long, with
# the band's share and its trend across those terms.
.past_degree_grad_series <- function(graduates) {
  breaks <- graduates$meta$breaks
  cols <- paste0("n_", breaks)
  wide <- graduates$by_term %>% filter(get_term_type(term) %in% PAST_DEGREE_SERIES_TERM_TYPE)
  labels <- exit_credit_band_labels(breaks)
  long <- bind_rows(lapply(seq_along(labels), function(i) {
    at_or_past <- if (i == 1L) wide$n else wide[[cols[[i - 1L]]]]
    past_next <- if (i == length(labels)) 0L else wide[[cols[[i]]]]
    tibble::tibble(term = wide$term, band = labels[[i]], k = as.integer(at_or_past - past_next), n = wide$n,
                   median = wide$median)
  }))
  if (nrow(long) == 0L) return(mutate(long, direction = character()))
  trend <- compute_rate_trend(long, group_cols = "band") %>% select(band, direction)
  long %>%
    left_join(trend, by = "band", relationship = "many-to-one") %>%
    mutate(band = factor(band, levels = labels)) %>%
    arrange(term, band)
}

#' This fall's students past the line, by band, as a figure's parts
#' @param payload A `build_credits_past_degree()` result.
#' @return `n`, `tone`, `label`, `detail`, as cedar_segment_figure() takes them.
past_degree_enrolled_parts <- function(payload) {
  b <- payload$enrolled$bands
  tones <- c("info", "warning", "critical")
  tibble::tibble(n = b$n, tone = tones[pmin(seq_len(nrow(b)), length(tones))],
                 label = paste(b$band, "earned credits"), detail = NA_character_)
}

#' The same students by the credits they brought from elsewhere
#' @param payload A `build_credits_past_degree()` result.
#' @return As [past_degree_enrolled_parts()].
past_degree_brought_parts <- function(payload) {
  b <- payload$enrolled$brought
  tibble::tibble(n = b$n, tone = c("muted", "neutral", "info", "warning"),
                 label = ifelse(b$band == "None", "brought none", paste("brought", b$band)), detail = NA_character_)
}

#' The programs, for display
#' @param payload A `build_credits_past_degree()` result.
#' @return `label`, `code`, then the graduates: `n_graduates`,
#'   `median_credits`, `asks_for` (what the degree asks for, as text: one
#'   total, or both ends where the program's plans differ; NA with no plan
#'   on file), `beyond` (the middle graduate's credits past that total; NA
#'   without one total) and `past_30_share`; then the enrolled: `n_past`,
#'   `past_share`; then a year later: `n_then`, `degree_share`,
#'   `enrolled_share`, `gone_share` (NA under the guard).
past_degree_program_table <- function(payload) {
  payload$programs %>%
    transmute(label, code = primary_major_code,
              n_graduates, median_credits,
              asks_for = dplyr::case_when(is.na(asks_min) ~ NA_character_,
                                          asks_min == asks_max ~ format(asks_min, trim = TRUE),
                                          TRUE ~ paste(format(asks_min, trim = TRUE), "to",
                                                       format(asks_max, trim = TRUE))),
              # Against one total only: with two, which one a graduate's degree asked for is not known here.
              beyond = ifelse(!is.na(asks_min) & asks_min == asks_max, median_credits - asks_min, NA_real_),
              past_30_share = n_past_30 / n_graduates,
              n_past, past_share,
              n_then = ifelse(followed_enough, n_followed, NA_integer_),
              degree_share = ifelse(followed_enough, n_degree / n_followed, NA_real_),
              enrolled_share = ifelse(followed_enough, n_enrolled / n_followed, NA_real_),
              gone_share = ifelse(followed_enough, n_gone / n_followed, NA_real_))
}

# ── Plots ────────────────────────────────────────────────────────────────────

#' Bachelor's graduates each spring by the credits on their degree record
#'
#' @param payload A `build_credits_past_degree()` result.
#' @return A plotly figure: one bar a spring, a part a band, each part named
#'   with its trend across the springs.
plot_degree_credits <- function(payload) {
  s <- payload$grad_series
  if (nrow(s) == 0L) stop("[credits-past-degree.R] no spring's graduates to draw.", call. = FALSE)
  bands <- levels(s$band)
  colours <- c(CEDAR_SEMANTIC_COLORS[["reference"]], CEDAR_PALETTE[[3]], CEDAR_PALETTE[[2]], CEDAR_PALETTE[[4]])
  fig <- plotly::plot_ly()
  for (i in seq_along(bands)) {
    d <- s[s$band == bands[[i]], ]
    when <- vapply(d$term, fmt_term, character(1))
    share <- 100 * d$k / d$n
    fig <- plotly::add_trace(
      fig, x = when, y = d$k, type = "bar",
      name = trend_legend_name(paste(bands[[i]], "credits"), d$direction[[1]]),
      marker = list(color = colours[[pmin(i, length(colours))]]),
      text = paste0(fmt_count(d$k), " · ", sprintf("%.0f%%", share)), textposition = "inside", textangle = 0,
      hovertext = paste0(when, "<br>", bands[[i]], " credits: ", fmt_count(d$k), " of ", fmt_count(d$n),
                         " graduates (", sprintf("%.1f%%", share), ")<br>Middle graduate: ",
                         format(round(d$median), nsmall = 0), " credits"),
      hoverinfo = "text")
  }
  terms <- vapply(sort(unique(s$term)), fmt_term, character(1))
  plotly::layout(fig, barmode = "stack",
                 xaxis = list(title = "", type = "category", categoryorder = "array", categoryarray = terms),
                 yaxis = list(title = "Bachelor's graduates"),
                 legend = list(orientation = "h", y = -0.15, traceorder = "normal"), margin = list(t = 20))
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The payload as text: computational evidence, not the page
#' @param payload A `build_credits_past_degree()` result.
#' @return Character lines.
format_credits_past_degree <- function(payload) {
  m <- payload$meta
  g <- payload$graduates$meta
  pct <- function(x) ifelse(is.na(x), "--", sprintf("%.1f%%", x))
  share <- function(x) ifelse(is.na(x), "--", sprintf("%.1f%%", 100 * x))
  num <- function(x) ifelse(is.na(x), "--", fmt_count(x))
  term <- function(x) if (is.null(x)) "none" else fmt_term(x)
  t <- past_degree_program_table(payload)
  s <- payload$grad_series
  mix <- payload$standing$course_mix
  courses <- utils::head(payload$standing$courses, 15L)
  c(paste0("PAST ", m$line, " CREDITS"),
    paste0("Enrolled in ", term(m$latest_term), " with no degree: ", fmt_count(m$n_placed), " readable, ",
           fmt_count(m$n_not_readable), " not readable, ", fmt_count(m$n_prior_degree), " with an earlier degree left out"),
    paste0("Past ", m$line, " earned and under ", m$ceiling, " attempted: ", fmt_count(m$n_past), " (",
           paste0(payload$enrolled$bands$band, ": ", fmt_count(payload$enrolled$bands$n), collapse = "; "), ")"),
    paste0("Credits brought (past ", m$line, "): ",
           paste0(payload$enrolled$brought$band, ": ", fmt_count(payload$enrolled$brought$n), collapse = "; "),
           "; mean brought ", sprintf("%.1f", m$mean_brought), ", mean earned here ", sprintf("%.1f", m$mean_here)),
    "", paste0("PROGRAMS (", nrow(t), " listed, ", fmt_count(m$n_with_total), " with a degree total on file; ",
               fmt_count(m$n_majors_unlisted), " more with ", fmt_count(m$n_past_unlisted),
               " students past the line)"),
    sprintf("  %-34s %-6s %6s %7s %10s %7s %7s %6s %7s %7s %7s %7s", "Program", "Code", "Grads", "Median",
            "Asks for", "Beyond", "150+", "Past", "Of 90+", "Degree", "Enr.", "Gone"),
    sprintf("  %-34s %-6s %6s %7s %10s %7s %7s %6s %7s %7s %7s %7s", substr(t$label, 1, 34), t$code,
            num(t$n_graduates), ifelse(is.na(t$median_credits), "--", sprintf("%.0f", t$median_credits)),
            ifelse(is.na(t$asks_for), "--", t$asks_for),
            ifelse(is.na(t$beyond), "--", sprintf("%.0f", t$beyond)), share(t$past_30_share),
            num(t$n_past), share(t$past_share), share(t$degree_share),
            share(t$enrolled_share), share(t$gone_share)),
    "", paste0("CREDITS AT GRADUATION (", fmt_count(g$n_graduates), " graduates; left out: ",
               fmt_count(g$n_enrolled_after), " enrolled again, ", fmt_count(g$n_no_total), " no total, ",
               fmt_count(g$n_no_record), " no term on record; ", fmt_count(g$n_under_line), " under ", g$line, ")"),
    if (nrow(s) > 0L) sprintf("  %-12s %-14s %6s of %6s  %s", vapply(s$term, fmt_term, character(1)), s$band,
                              num(s$k), num(s$n), pct(100 * s$k / s$n)),
    "", paste0("WHAT THEY TOOK (", term(m$course_term), "; ", fmt_count(payload$standing$meta$n_course_students),
               " students past the line)"),
    sprintf("  %-6s students %6s  courses %6s  own department %s  300 or above %s", mix$group, num(mix$n_students),
            num(mix$n_courses), pct(100 * mix$n_own_dept / mix$n_courses), pct(100 * mix$n_upper / mix$n_courses)),
    if (nrow(courses) > 0L) sprintf("  %-12s %-4s %6s %7s  own dept %s", courses$subject_course, courses$campus,
                                    num(courses$n_students), pct(courses$share_pct), num(courses$n_own_dept)))
}
