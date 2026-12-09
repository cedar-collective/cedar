# credits-past-degree.R — the payload for the past-120 sections of Bird's Eye > Graduation > Has the Credits
#
# Who has more credits than a bachelor's degree asks for, in which programs,
# and what are they taking? Two sets of students, never added together: the
# students enrolled this fall who have the credits (the page's middle group,
# graduation_group(): at or past the line in earned credits and under the
# ceiling in attempted ones; get_credit_standing(), the running timeline,
# readable students only), and the graduates, by the credits on their degree
# record (get_degree_credits(): the registrar's total, every graduate). A
# student past the ceiling is the page's third group and is not counted in
# those sections, but where this fall's students past it got their credits
# is read here too (`sources`, every group), for Past the Aid Limit's card;
# where each group was a year later is graduation-groups.R's. A graduate's
# credit brought from elsewhere is read beside their degree record
# (credit_brought_from_elsewhere()), for each program's middle graduate,
# and beside it the middle of the graduates who brought nothing, whose
# credits were all taken here; a program whose middle graduate brought half a
# degree is marked degree completion. Where its graduates started is the
# cone's (`started_dept_code`), named here. What the graduates furthest past
# a program's total took that its others did not is get_past_total_courses()
# over the same recent graduates and their credit brought (`past_total`).
# This file scopes the two for the page, lays the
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
#   past_total_programs(), past_total_view()   What Took Them Past It, a program at a time
#   plot_degree_credits()
#   format_credits_past_degree()     the text preview

# Credits brought from elsewhere: lower edges after "None".
PAST_DEGREE_BROUGHT_BREAKS <- c(1, 30, 60)
PAST_DEGREE_BROUGHT_LABELS <- c("None", "1 to 29", "30 to 59", "60 or more")
# A program whose middle graduate brought this many credits from elsewhere,
# half a bachelor's degree, is marked degree completion: most of its students
# begin their degree somewhere else.
PAST_DEGREE_COMPLETION_BROUGHT <- 60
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
#'   credits: `bands`), `sources` (this fall's students in each group, where
#'   their credits came from: `groups`, one row a group with `n`,
#'   `mean_brought`, `mean_here`, `n_attempted`, `mean_not_earned`; and
#'   `brought`, students by group and band of credit brought), `programs`
#'   (one row a listed major, the one whose middle graduate finished with the
#'   most credits first; `median_brought` is its middle graduate's credit
#'   brought from elsewhere and `n_brought` the graduates with it on record;
#'   `median_credits_none` the middle credits of its `n_brought_none`
#'   graduates who brought nothing; `completion` whether its middle graduate
#'   brought `PAST_DEGREE_COMPLETION_BROUGHT` or more; `n_origin`,
#'   `n_started_elsewhere`, `top_origin_dept_code`, `top_origin` (named) and
#'   `n_top_origin`, where its graduates started (get_degree_credits());
#'   `asks_min` and `asks_max` are what its degree asks for, NA with no plan
#'   on file),
#'   `grad_series` (one row a spring: graduates by band, with each band's
#'   trend), `past_total` (get_past_total_courses() over the recent
#'   graduates), `meta`).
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

  # Where each group's credits came from, this fall: brought from elsewhere,
  # earned here, and attempted (here or elsewhere) and not earned. The three
  # add up to the attempted credits the ceiling reads.
  sources <- .past_degree_sources(now)
  # A recent graduate's credit brought from elsewhere: for the programs'
  # middle, and to keep a graduate whose surplus was brought out of what the
  # graduates furthest past a total took.
  recent <- .past_degree_recent_graduates(graduates, programs, opt$student_level)
  grads_brought <- .past_degree_graduates_brought(recent, min_n)
  past_total <- get_past_total_courses(recent, attempts, student_terms,
                                       list(student_level = opt$student_level,
                                            terms = graduates$meta$recent_terms, min_n = min_n))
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
              n_past_30 = .data[[paste0("n_", max(graduates$meta$breaks))]],
              n_origin, n_started_elsewhere, top_origin_dept_code, n_top_origin) %>%
    left_join(grads_brought, by = "primary_major_code", relationship = "one-to-one")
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
           completion = !is.na(median_brought) & median_brought >= PAST_DEGREE_COMPLETION_BROUGHT,
           top_origin = unit_names(dims)$dept_name[match(top_origin_dept_code, unit_names(dims)$dept_code)],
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
                         filter(band %in% past_bands) %>% transmute(band = as.character(band), n)),
       sources = sources,
       programs = shown, grad_series = .past_degree_grad_series(graduates), past_total = past_total,
       meta = list(line = line, near = sm$near, ceiling = sm$ceiling, latest_term = latest,
                   followed_term = sm$followed_term, course_term = sm$course_term,
                   n_past = nrow(past_now), n_placed = nrow(now),
                   n_not_readable = sum(standing$terms$n_not_readable[standing$terms$term %in% latest]),
                   n_prior_degree = sum(standing$terms$n_prior_degree[standing$terms$term %in% latest]),
                   n_majors_unlisted = sum(unlisted$n_past > 0L), n_past_unlisted = sum(unlisted$n_past),
                   # Listed programs by what is known of their degree's total.
                   n_with_total = sum(!is.na(shown$asks_min)),
                   n_two_totals = sum(shown$asks_min != shown$asks_max, na.rm = TRUE),
                   n_total_draft = sum(shown$n_plans_draft > 0L, na.rm = TRUE),
                   n_with_brought = sum(!is.na(shown$median_brought)),
                   n_with_none = sum(!is.na(shown$median_credits_none)),
                   n_completion = sum(shown$completion),
                   n_with_origin = sum(shown$n_origin >= min_n, na.rm = TRUE),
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

# Each group's students this fall, where their credits came from: one row a
# group (every group a row), with `n`, the means of credit brought from
# elsewhere, earned here, and attempted and not earned (over the students
# whose attempted credit from elsewhere is on record, `n_attempted`), and
# `brought`, the students by how much they brought (every band a row).
.past_degree_sources <- function(now) {
  grouped <- now %>% filter(!is.na(group))
  means <- grouped %>%
    group_by(group) %>%
    summarize(n = n(), mean_brought = mean(elsewhere), mean_here = mean(earned_here),
              n_attempted = sum(!is.na(attempted)),
              mean_not_earned = ifelse(n_attempted > 0L, mean((attempted - earned)[!is.na(attempted)]), NA_real_),
              .groups = "drop")
  bands <- grouped %>%
    mutate(group = factor(group, levels = GRADUATION_GROUPS$group),
           band = factor(PAST_DEGREE_BROUGHT_LABELS[findInterval(elsewhere, PAST_DEGREE_BROUGHT_BREAKS) + 1L],
                         levels = PAST_DEGREE_BROUGHT_LABELS)) %>%
    count(group, band, name = "n", .drop = FALSE) %>%
    mutate(group = as.character(group), band = as.character(band))
  list(groups = tibble::tibble(group = GRADUATION_GROUPS$group) %>%
         left_join(means, by = "group", relationship = "one-to-one") %>%
         mutate(across(c(n, n_attempted), ~ dplyr::coalesce(.x, 0L))),
       brought = bands)
}

# The middle graduate's credit brought from elsewhere, by major, over the
# graduates by_major counts (the recent degree terms): among the graduates
# with it on record (`n_brought`), and NA under `min_n` of them. Beside it
# the middle credits of the graduates who brought nothing (`n_brought_none`),
# NA under `min_n` of them. Read from the
# rows at the degree's level: a graduate who went on has later graduate pulls
# (ISSUES I125).
# The recent graduates (a row a graduate and major), each with the credit they
# brought from elsewhere (NA with none on record).
.past_degree_recent_graduates <- function(graduates, programs, level) {
  recent <- graduates$graduates %>% filter(term %in% graduates$meta$recent_terms)
  recent %>%
    left_join(credit_brought_from_elsewhere(programs, unique(recent$student_id), level), by = "student_id",
              relationship = "many-to-one")
}

# Each major's recent graduates: the middle credit brought, and the middle
# credits of those who brought nothing.
.past_degree_graduates_brought <- function(recent, min_n) {
  recent %>%
    group_by(primary_major_code = major_code) %>%
    summarize(n_brought = sum(!is.na(brought)),
              median_brought = ifelse(n_brought >= min_n, stats::median(brought, na.rm = TRUE), NA_real_),
              n_brought_none = sum(brought %in% 0),
              median_credits_none = ifelse(n_brought_none >= min_n, stats::median(credits[brought %in% 0]),
                                           NA_real_),
              .groups = "drop")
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

#' One group's students this fall by the credits they brought from elsewhere
#' @param payload A `build_credits_past_degree()` result.
#' @param group One of `GRADUATION_GROUPS$group`: "credits" (the students
#'   past the line, the default) or "limit" (past the ceiling).
#' @return As [past_degree_enrolled_parts()].
past_degree_brought_parts <- function(payload, group = "credits") {
  b <- payload$sources$brought[payload$sources$brought$group == group, ]
  if (nrow(b) == 0L) stop("[credits-past-degree.R] no such group: ", group, call. = FALSE)
  tibble::tibble(n = b$n, tone = c("muted", "neutral", "info", "warning"),
                 label = ifelse(b$band == "None", "brought none", paste("brought", b$band)), detail = NA_character_)
}

#' Where one group's credits came from, on average
#' @param payload A `build_credits_past_degree()` result.
#' @param group As [past_degree_brought_parts()].
#' @return One row: `group`, `n`, `mean_brought`, `mean_here`,
#'   `n_attempted`, `mean_not_earned` (NA with no student).
past_degree_sources <- function(payload, group = "credits") {
  row <- payload$sources$groups[payload$sources$groups$group == group, ]
  if (nrow(row) != 1L) stop("[credits-past-degree.R] no such group: ", group, call. = FALSE)
  row
}

#' The programs, for display
#' @param payload A `build_credits_past_degree()` result.
#' @return `label`, `code`, `completion`, then the graduates: `n_graduates`,
#'   `median_credits`, `median_brought` (the middle graduate's credit brought
#'   from elsewhere; NA under the guard), `asks_for` (what the degree asks for, as text: one
#'   total, or both ends where the program's plans differ; NA with no plan
#'   on file), `beyond` (the middle graduate's credits past that total; NA
#'   without one total) and `past_30_share`; the graduates who brought
#'   nothing: `median_credits_none` and `beyond_none` (NA under the guard or
#'   without one total); where the graduates started:
#'   `n_origin` (the graduates it can be read for),
#'   `started_elsewhere_share` (of `n_origin`), `top_origin` and
#'   `top_origin_share` (of those who started elsewhere), NA under the
#'   guard; then the enrolled: `n_past`,
#'   `past_share`; then a year later: `n_then`, `degree_share`,
#'   `enrolled_share`, `gone_share` (NA under the guard).
past_degree_program_table <- function(payload) {
  min_n <- payload$meta$min_n
  payload$programs %>%
    transmute(label, code = primary_major_code, completion,
              n_graduates, median_credits, median_brought,
              asks_for = dplyr::case_when(is.na(asks_min) ~ NA_character_,
                                          asks_min == asks_max ~ format(asks_min, trim = TRUE),
                                          TRUE ~ paste(format(asks_min, trim = TRUE), "to",
                                                       format(asks_max, trim = TRUE))),
              # Against one total only: with two, which one a graduate's degree asked for is not known here.
              beyond = ifelse(!is.na(asks_min) & asks_min == asks_max, median_credits - asks_min, NA_real_),
              past_30_share = n_past_30 / n_graduates,
              median_credits_none,
              beyond_none = ifelse(!is.na(asks_min) & asks_min == asks_max, median_credits_none - asks_min, NA_real_),
              n_origin,
              started_elsewhere_share = ifelse(!is.na(n_origin) & n_origin >= min_n,
                                               n_started_elsewhere / n_origin, NA_real_),
              top_origin = ifelse(!is.na(n_started_elsewhere) & n_started_elsewhere >= min_n, top_origin, NA_character_),
              top_origin_share = ifelse(!is.na(n_started_elsewhere) & n_started_elsewhere >= min_n,
                                        n_top_origin / n_started_elsewhere, NA_real_),
              n_past, past_share,
              n_then = ifelse(followed_enough, n_followed, NA_integer_),
              degree_share = ifelse(followed_enough, n_degree / n_followed, NA_real_),
              enrolled_share = ifelse(followed_enough, n_enrolled / n_followed, NA_real_),
              gone_share = ifelse(followed_enough, n_gone / n_followed, NA_real_))
}

#' The programs What They Took can be narrowed to
#'
#' The majors with `min_list` of their students past the line in the term the
#' courses are read (`meta$course_term`), most students first.
#' @param payload A `build_credits_past_degree()` result.
#' @param dims The dimension tables, to name the majors.
#' @return `code`, `label`, `n_students`.
past_degree_course_programs <- function(payload, dims) {
  mix <- payload$standing$course_mix_by_major
  past <- mix[mix$group == "past" & mix$n_students >= payload$meta$min_list, , drop = FALSE]
  if (nrow(past) == 0L) return(tibble::tibble(code = character(), label = character(), n_students = integer()))
  tibble::tibble(code = past$primary_major_code, n_students = past$n_students) %>%
    mutate(label = dplyr::coalesce(unname(name_program_codes(code, dims)[code]), code)) %>%
    arrange(desc(n_students), code) %>%
    select(code, label, n_students)
}

#' What They Took, for every program or one
#'
#' @param payload A `build_credits_past_degree()` result.
#' @param major A major code from [past_degree_course_programs()], or NULL
#'   (or "") for every program.
#' @return list(`courses` (`subject_course`, `campus`, `n_students`,
#'   `n_own_dept`, `share_pct` of the students past the line, that major's
#'   when one is named), `mix` (`group` "past" and "near", as
#'   `get_credit_standing()$course_mix`), `n_students` (past the line),
#'   `min_n` (the students a course needs to be listed), `major`).
past_degree_course_view <- function(payload, major = NULL) {
  st <- payload$standing
  if (is.null(major) || !nzchar(major)) {
    return(list(courses = st$courses, mix = st$course_mix, n_students = st$meta$n_course_students,
                min_n = st$meta$min_n, major = NULL))
  }
  mix <- st$course_mix_by_major[st$course_mix_by_major$primary_major_code == major, , drop = FALSE]
  if (!any(mix$group == "past")) stop("[credits-past-degree.R] no student past the line in major ", major, call. = FALSE)
  courses <- st$courses_by_major[st$courses_by_major$primary_major_code == major, , drop = FALSE]
  list(courses = courses %>% select(subject_course, campus, n_students, n_own_dept, share_pct),
       mix = mix %>% select(group, n_students, n_courses, n_own_dept, n_upper),
       n_students = mix$n_students[mix$group == "past"], min_n = st$meta$min_major_n, major = major)
}

#' The programs What Took Them Past It can show, a program at a time
#'
#' The programs get_past_total_courses() read, most graduates read first.
#' @param payload A `build_credits_past_degree()` result.
#' @param dims The dimension tables, to name the majors.
#' @return `code`, `label`, `n_read`.
past_total_programs <- function(payload, dims) {
  m <- payload$past_total$majors
  tibble::tibble(code = m$major_code, n_read = m$n_read) %>%
    mutate(label = dplyr::coalesce(unname(name_program_codes(code, dims)[code]), code)) %>%
    select(code, label, n_read)
}

#' What Took Them Past It, for one program
#'
#' @param payload A `build_credits_past_degree()` result.
#' @param major A major code from [past_total_programs()].
#' @return list(`program` (its row of `past_total$majors`), `courses` (its
#'   listed courses: `subject_course`, `campus`, `n_top`, `top_share` and
#'   `rest_share` as fractions, `gap_pts`, `n_before`, `own_dept`), `min_n`).
past_total_view <- function(payload, major) {
  pt <- payload$past_total
  program <- pt$majors[pt$majors$major_code == major, , drop = FALSE]
  if (nrow(program) != 1L) stop("[credits-past-degree.R] no program read for major ", major, call. = FALSE)
  courses <- pt$courses[pt$courses$major_code == major, , drop = FALSE] %>%
    transmute(subject_course, campus, n_top, top_share = pct_top / 100, rest_share = pct_rest / 100, gap_pts,
              n_before, own_dept)
  list(program = program, courses = courses, min_n = pt$meta$min_n)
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
  pt <- payload$past_total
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
    unlist(lapply(c("credits", "limit"), function(g) {
      src <- past_degree_sources(payload, g)
      b <- payload$sources$brought[payload$sources$brought$group == g, ]
      dec <- function(x) ifelse(is.na(x), "--", sprintf("%.1f", x))
      paste0("Where the credits came from (", graduation_group_words(g), ", ", fmt_count(src$n), "): ",
             paste0(b$band, ": ", fmt_count(b$n), collapse = "; "), "; mean brought ", dec(src$mean_brought),
             ", earned here ", dec(src$mean_here), ", attempted and not earned ", dec(src$mean_not_earned),
             " (", fmt_count(src$n_attempted), " with attempted on record)")
    })),
    "", paste0("PROGRAMS (", nrow(t), " listed, ", fmt_count(m$n_with_total), " with a degree total on file; ",
               fmt_count(m$n_majors_unlisted), " more with ", fmt_count(m$n_past_unlisted),
               " students past the line)"),
    sprintf("  %-34s %-6s %6s %7s %8s %10s %7s %7s %6s %7s %7s %7s %7s", "Program", "Code", "Grads", "Median",
            "Brought", "Asks for", "Beyond", "150+", "Past", "Of 90+", "Degree", "Enr.", "Gone"),
    sprintf("  %-34s %-6s %6s %7s %8s %10s %7s %7s %6s %7s %7s %7s %7s", substr(t$label, 1, 34), t$code,
            num(t$n_graduates), ifelse(is.na(t$median_credits), "--", sprintf("%.0f", t$median_credits)),
            ifelse(is.na(t$median_brought), "--", sprintf("%.0f", t$median_brought)),
            ifelse(is.na(t$asks_for), "--", t$asks_for),
            ifelse(is.na(t$beyond), "--", sprintf("%.0f", t$beyond)), share(t$past_30_share),
            num(t$n_past), share(t$past_share), share(t$degree_share),
            share(t$enrolled_share), share(t$gone_share)),
    "", paste0("WHERE GRADUATES' CREDITS PAST THE TOTAL COME FROM (", fmt_count(m$n_completion),
               " marked degree completion; ", fmt_count(m$n_with_none), " with a middle for those who brought nothing; ",
               fmt_count(m$n_with_origin), " with where they started)"),
    sprintf("  %-34s %-6s %-10s %8s %7s %9s %9s %10s  %s", "Program", "Code", "Completion", "Brought", "Beyond",
            "None: mid", "None: bey", "Elsewhere", "Most often from"),
    sprintf("  %-34s %-6s %-10s %8s %7s %9s %9s %10s  %s", substr(t$label, 1, 34), t$code,
            ifelse(t$completion, "yes", ""),
            ifelse(is.na(t$median_brought), "--", sprintf("%.0f", t$median_brought)),
            ifelse(is.na(t$beyond), "--", sprintf("%.0f", t$beyond)),
            ifelse(is.na(t$median_credits_none), "--", sprintf("%.0f", t$median_credits_none)),
            ifelse(is.na(t$beyond_none), "--", sprintf("%.0f", t$beyond_none)),
            share(t$started_elsewhere_share),
            ifelse(is.na(t$top_origin), "--", paste0(t$top_origin, " (", share(t$top_origin_share), ")"))),
    "", paste0("WHAT TOOK THEM PAST IT (", fmt_count(pt$meta$n_read), " recent graduates read of ",
               fmt_count(pt$meta$n_graduates), "; left out: ", fmt_count(pt$meta$n_not_readable),
               " record not whole, ", fmt_count(pt$meta$n_brought_more), " brought ", pt$meta$max_brought,
               " or more, ", fmt_count(pt$meta$n_brought_unknown), " nothing on record of credit brought; ",
               fmt_count(pt$meta$n_majors_small), " programs too small)"),
    if (nrow(pt$majors) > 0L) unlist(lapply(seq_len(nrow(pt$majors)), function(i) {
      mj <- pt$majors[i, ]
      cr <- utils::head(pt$courses[pt$courses$major_code == mj$major_code, ], 5L)
      c(sprintf("  %-6s %4s read, %3s from %s credits (%s with a second major); one major: middle %s against %s",
                mj$major_code, num(mj$n_read), num(mj$n_top), sprintf("%.0f", mj$credits_from),
                num(mj$n_top_two_majors), sprintf("%.0f", mj$median_top_one), sprintf("%.0f", mj$median_rest_one)),
        if (nrow(cr) > 0L) sprintf("    %-12s %-4s %6s against %6s  %5.1f pts  before the major %s%s",
                                   cr$subject_course, cr$campus, pct(cr$pct_top), pct(cr$pct_rest), cr$gap_pts,
                                   num(cr$n_before), ifelse(cr$own_dept, "  own department", "")))
    })),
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
