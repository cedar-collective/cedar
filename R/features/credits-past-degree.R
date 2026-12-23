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
# those sections. What every group's tab shows of this fall's students is
# read here too, a group at a time: where their credits came from, how many
# would be at the group's line on the credits from here alone, and where last
# fall's students were a year later by how much they brought (`sources`);
# what they took, against their own degree plan where one is on file
# (past_degree_course_view()); and which programs they are in, each
# program's students in the group set against its students in any of the
# three (`group_programs`). A graduate's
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
#   past_degree_sources(), past_degree_followed_rows()   one group's credits, and a year later by credit brought
#   past_degree_group_program_table()   one group's programs, for display
#   past_degree_course_programs(), past_degree_course_view()   What They Took, a group and a program at a time
#   past_degree_graduates_brought()  recent graduates by the credit they brought
#   past_degree_graduates_brought_split()  the same graduates, each side of 135 a whole
#   past_degree_program_table()      the programs' graduates, for display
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
#' @param plan_courses Optional: the courses each degree program's plan names
#'   (`degree_program_plan_courses()`), for what the students took against
#'   their own plan; read when `standing` is built here. A `standing` built
#'   ahead holds its own.
#' @return list(`standing` (get_credit_standing()), `graduates`
#'   (get_degree_credits()), `enrolled` (this fall's students with the
#'   credits: `bands`), `sources` (this fall's students in each group, where
#'   their credits came from: `groups`, one row a group with `n`,
#'   `mean_brought`, `mean_here`, `n_attempted`, `mean_not_earned` and
#'   `n_here_alone`, the students at the group's line on the credits earned
#'   here alone (attempted here, for the group past the ceiling); `brought`,
#'   students by group and band of credit brought; and `followed`, last
#'   fall's students in each group by the same bands, with how many were
#'   followed a year and held a degree, were enrolled or were gone),
#'   `group_programs` (`programs`: one row a group and listed major, the
#'   major's students in the group `n_group`, in any group `n_far`, `share`
#'   of the second (NA under `min_n`), `all_share` (every program's) and
#'   `gap_pts`, then last fall's students of the major in the group a year
#'   later; `groups`: one row a group with `n_group`, `share`, and the
#'   programs and students too few to list), `graduates_brought` (the recent
#'   graduates by band of credit brought: `n`, `n_past` at
#'   `meta$graduates_past` credits or more, `median`), `programs`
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
                                      opt = list(), standing = NULL, plan_courses = NULL) {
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
    standing <- get_credit_standing(student_terms, programs, degrees, attempts, c(scope, list(min_n = min_n)),
                                    plan_courses = plan_courses)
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
  sources <- .past_degree_sources(now, then, c(close = sm$near, credits = line, limit = sm$ceiling))
  # A recent graduate's credit brought from elsewhere: for the programs'
  # middle, and to keep a graduate whose surplus was brought out of what the
  # graduates furthest past a total took.
  recent <- .past_degree_recent_graduates(graduates, programs, opt$student_level)
  grads_brought <- .past_degree_graduates_brought(recent, min_n)
  graduates_past <- graduates$meta$breaks[[2]]
  graduates_brought <- .past_degree_graduates_by_brought(recent, graduates_past)
  past_total <- get_past_total_courses(recent, attempts, student_terms,
                                       list(student_level = opt$student_level,
                                            terms = graduates$meta$recent_terms, min_n = min_n))
  outcome_counts <- function(rows) {
    rows %>% summarize(n = n(), n_followed = sum(!is.na(outcome)), n_degree = sum(outcome %in% "degree"),
                       n_enrolled = sum(outcome %in% "enrolled"), n_gone = sum(outcome %in% "gone"), .groups = "drop")
  }
  group_programs <- .past_degree_group_programs(now, then, dims, min_list, min_n, outcome_counts)
  major_grads <- graduates$by_major %>%
    transmute(primary_major_code = major_code, n_graduates = n, median_credits = median,
              n_past_30 = .data[[paste0("n_", max(graduates$meta$breaks))]],
              n_origin, n_started_elsewhere, top_origin_dept_code, n_top_origin) %>%
    left_join(grads_brought, by = "primary_major_code", relationship = "one-to-one")
  # A program is listed for its graduates; its students with the credits now
  # are Which Programs' (`group_programs`).
  shown <- major_grads %>%
    # What the program's degree asks for, where a plan is on file.
    left_join(totals %>% transmute(primary_major_code = major_code, asks_min = credits_min, asks_max = credits_max,
                                   n_plans, n_plans_draft = n_draft),
              by = "primary_major_code", relationship = "many-to-one") %>%
    mutate(label = dplyr::coalesce(unname(name_program_codes(primary_major_code, dims)[primary_major_code]),
                                   "No major on record"),
           completion = !is.na(median_brought) & median_brought >= PAST_DEGREE_COMPLETION_BROUGHT,
           top_origin = unit_names(dims)$dept_name[match(top_origin_dept_code, unit_names(dims)$dept_code)]) %>%
    # The programs whose graduates finish with the most credits first: ranked
    # by count the table would list the largest programs.
    arrange(desc(median_credits), desc(n_graduates), primary_major_code)

  list(standing = standing, graduates = graduates,
       enrolled = list(bands = past_now %>% count(band, name = "n", .drop = FALSE) %>%
                         filter(band %in% past_bands) %>% transmute(band = as.character(band), n)),
       sources = sources, group_programs = group_programs, graduates_brought = graduates_brought,
       programs = shown, grad_series = .past_degree_grad_series(graduates), past_total = past_total,
       meta = list(line = line, near = sm$near, ceiling = sm$ceiling, latest_term = latest,
                   followed_term = sm$followed_term, course_term = sm$course_term,
                   n_past = nrow(past_now), n_placed = nrow(now),
                   n_not_readable = sum(standing$terms$n_not_readable[standing$terms$term %in% latest]),
                   n_prior_degree = sum(standing$terms$n_prior_degree[standing$terms$term %in% latest]),
                   graduates_past = graduates_past, plans_read = isTRUE(sm$plans_read),
                   # The courses the plans name, and those never taught under
                   # that number through the course term.
                   n_plan_codes = sm$n_plan_codes, n_plan_codes_new = sm$n_plan_codes_new,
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

# Each group's students this fall (`now`), where their credits came from:
# one row a group (every group a row), with `n`, the means of credit brought
# from elsewhere, earned here, and attempted and not earned (over the
# students whose attempted credit from elsewhere is on record,
# `n_attempted`), and `n_here_alone`, the students who would be at the
# group's line (`lines`, by group) on the credits from here alone: earned
# here, or attempted here for the group the ceiling defines. `brought` is
# the students by how much they brought (every band a row). `followed` is
# last fall's students in each group (`then`) by the same bands, with where
# each was a year later; a student not followed (the term after is past an
# edge) is in no row.
.past_degree_sources <- function(now, then, lines) {
  by_band <- function(rows) {
    rows %>% mutate(group = factor(group, levels = GRADUATION_GROUPS$group),
                    band = factor(PAST_DEGREE_BROUGHT_LABELS[findInterval(elsewhere, PAST_DEGREE_BROUGHT_BREAKS) + 1L],
                                  levels = PAST_DEGREE_BROUGHT_LABELS))
  }
  as_text <- function(rows) mutate(rows, group = as.character(group), band = as.character(band))
  grouped <- now %>%
    filter(!is.na(group)) %>%
    mutate(here = ifelse(group == "limit", attempted_here, earned_here), at = unname(lines[group]))
  means <- grouped %>%
    group_by(group) %>%
    summarize(n = n(), mean_brought = mean(elsewhere), mean_here = mean(earned_here),
              n_attempted = sum(!is.na(attempted)),
              mean_not_earned = ifelse(n_attempted > 0L, mean((attempted - earned)[!is.na(attempted)]), NA_real_),
              n_here_alone = sum(here >= at),
              .groups = "drop")
  followed <- then %>%
    filter(!is.na(group), !is.na(outcome)) %>%
    by_band() %>%
    group_by(group, band, .drop = FALSE) %>%
    summarize(n_followed = n(), n_degree = sum(outcome == "degree"), n_enrolled = sum(outcome == "enrolled"),
              n_gone = sum(outcome == "gone"), .groups = "drop")
  list(groups = tibble::tibble(group = GRADUATION_GROUPS$group) %>%
         left_join(means, by = "group", relationship = "one-to-one") %>%
         mutate(across(c(n, n_attempted, n_here_alone), ~ dplyr::coalesce(.x, 0L))),
       brought = grouped %>% by_band() %>% count(group, band, name = "n", .drop = FALSE) %>% as_text(),
       followed = as_text(followed))
}

# Which programs each group's students are in, this fall. A program's
# students in a group are set against its students in any of the three, so a
# large program is not listed first for its size: `share`, beside every
# program's (`all_share`) and the gap between them in points, with how far
# chance alone could move it (`chance_pts`, two standard errors from the two
# counts; the program is one of every program, so the range is a little
# wide, `beyond` the gap is larger). A program is
# listed for a group at `min_list` of its students in it, and has a share at
# `min_n` in the three. Beside them, last fall's students of the program in
# the group, a year later (`count_outcomes`, the payload's).
.past_degree_group_programs <- function(now, then, dims, min_list, min_n, count_outcomes) {
  far <- now %>% filter(!is.na(group))
  every <- tibble::tibble(group = GRADUATION_GROUPS$group) %>%
    left_join(count(far, group, name = "n_group"), by = "group", relationship = "one-to-one") %>%
    mutate(n_group = dplyr::coalesce(n_group, 0L), share = if (nrow(far) > 0L) n_group / nrow(far) else NA_real_)
  a_year_on <- then %>% filter(!is.na(group)) %>% group_by(primary_major_code, group) %>% count_outcomes() %>%
    rename(n_then = n)
  rows <- far %>%
    count(primary_major_code, group, name = "n_group") %>%
    inner_join(count(far, primary_major_code, name = "n_far"), by = "primary_major_code",
               relationship = "many-to-one") %>%
    left_join(a_year_on, by = c("primary_major_code", "group"), relationship = "one-to-one") %>%
    mutate(label = dplyr::coalesce(unname(name_program_codes(primary_major_code, dims)[primary_major_code]),
                                   "No major on record"),
           share = ifelse(n_far >= min_n, n_group / n_far, NA_real_),
           all_share = every$share[match(group, every$group)],
           gap_pts = 100 * (share - all_share),
           .chance = rate_gap_chance(n_group, n_far, every$n_group[match(group, every$group)], rep(nrow(far), dplyr::n())),
           chance_pts = ifelse(is.na(share), NA_real_, .chance$chance),
           beyond = ifelse(is.na(share), NA, abs(gap_pts) > chance_pts),
           followed_enough = !is.na(n_followed) & n_followed >= min_n) %>%
    select(-.chance)
  listed <- rows %>%
    filter(n_group >= min_list) %>%
    # The largest share first: a count alone lists the largest programs.
    arrange(match(group, GRADUATION_GROUPS$group), desc(share), desc(n_group), primary_major_code)
  unlisted <- rows %>% filter(n_group < min_list) %>%
    group_by(group) %>% summarize(n_majors_unlisted = n(), n_students_unlisted = sum(n_group), .groups = "drop")
  list(programs = listed,
       groups = every %>% left_join(unlisted, by = "group", relationship = "one-to-one") %>%
         mutate(across(c(n_majors_unlisted, n_students_unlisted), ~ dplyr::coalesce(.x, 0L))))
}

# The recent graduates by the credit they brought from elsewhere (a graduate
# once, whatever their majors; one with none on record is in no band): how
# many finished at `past` credits or more, and the middle graduate's credits.
.past_degree_graduates_by_brought <- function(recent, past) {
  recent %>%
    filter(!is.na(brought)) %>%
    distinct(student_id, .keep_all = TRUE) %>%
    mutate(band = factor(PAST_DEGREE_BROUGHT_LABELS[findInterval(brought, PAST_DEGREE_BROUGHT_BREAKS) + 1L],
                         levels = PAST_DEGREE_BROUGHT_LABELS)) %>%
    group_by(band, .drop = FALSE) %>%
    summarize(n = n(), n_past = sum(credits >= past), median = if (n() > 0L) stats::median(credits) else NA_real_,
              .groups = "drop") %>%
    mutate(band = as.character(band))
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
  .past_degree_brought_part_rows(b$band, b$n)
}

# The credit-brought bands as a figure's parts: one tone and one label a band,
# wherever the page divides students by the credit they brought.
.past_degree_brought_part_rows <- function(band, n) {
  if (!identical(as.character(band), PAST_DEGREE_BROUGHT_LABELS)) {
    stop("[credits-past-degree.R] the credit-brought bands are not a row each, in order: ",
         paste(band, collapse = ", "), call. = FALSE)
  }
  tibble::tibble(n = as.integer(n), tone = c("muted", "neutral", "info", "warning"),
                 label = ifelse(band == "None", "brought none", paste("brought", band)), detail = NA_character_)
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
#'   guard. The program's students enrolled now are
#'   [past_degree_group_program_table()]'s.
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
                                        n_top_origin / n_started_elsewhere, NA_real_))
}

#' One group's programs, for display
#'
#' @param payload A `build_credits_past_degree()` result.
#' @param group One of `GRADUATION_GROUPS$group`.
#' @return The programs listed for the group, the largest share first:
#'   `label`, `code`, `n_group` (its students in the group this fall),
#'   `n_far` (its students in any of the three groups), `share` (the first
#'   of the second; NA under the guard), `all_share` (every program's) and
#'   `gap_pts` (the two apart, in points), `chance_pts` (how far chance
#'   alone could move it) and `beyond` (the gap is larger); then last fall's students of the
#'   program in the group, a year later: `n_then`, `degree_share`,
#'   `enrolled_share`, `gone_share` (NA under the guard).
past_degree_group_program_table <- function(payload, group) {
  if (!group %in% GRADUATION_GROUPS$group) stop("[credits-past-degree.R] no such group: ", group, call. = FALSE)
  rows <- payload$group_programs$programs
  rows[rows$group == group, , drop = FALSE] %>%
    transmute(label, code = primary_major_code, n_group, n_far, share, all_share, gap_pts, chance_pts, beyond,
              n_then = ifelse(followed_enough, n_followed, NA_integer_),
              degree_share = ifelse(followed_enough, n_degree / n_followed, NA_real_),
              enrolled_share = ifelse(followed_enough, n_enrolled / n_followed, NA_real_),
              gone_share = ifelse(followed_enough, n_gone / n_followed, NA_real_))
}

#' Last fall's students in one group, a year later, by the credit they brought
#'
#' @param payload A `build_credits_past_degree()` result.
#' @param group One of `GRADUATION_GROUPS$group`.
#' @return One row a band of credit brought with a student followed: `band`,
#'   `n_followed`, `n_degree`, `n_enrolled`, `n_gone`, and `gone_share` and
#'   `degree_share` of those followed (NA under `meta$min_n` of them).
past_degree_followed_rows <- function(payload, group) {
  if (!group %in% GRADUATION_GROUPS$group) stop("[credits-past-degree.R] no such group: ", group, call. = FALSE)
  f <- payload$sources$followed
  enough <- function(n) n >= payload$meta$min_n
  f[f$group == group & f$n_followed > 0L, , drop = FALSE] %>%
    transmute(band, n_followed, n_degree, n_enrolled, n_gone,
              gone_share = ifelse(enough(n_followed), n_gone / n_followed, NA_real_),
              degree_share = ifelse(enough(n_followed), n_degree / n_followed, NA_real_))
}

#' The three groups set against each other, for the top of Graduation
#'
#' What each group's tab finds about its students, one row a group, so the
#' three can be read against each other without opening a tab: how many are
#' in the group on the credits from this university alone, how many of the
#' courses they took were in their own major's department, and how many of
#' last fall's were gone a year later. It counts nothing: each figure is the
#' payload's own (`sources`, the standing's `course_mix`).
#'
#' @param payload A `build_credits_past_degree()` result.
#' @return One row a group, in `GRADUATION_GROUPS` order: `group`, `label`;
#'   this fall's students in it `n`, their `mean_brought`, `n_here_alone` and
#'   `here_alone_share`; the courses its students took in `meta$course_term`:
#'   `n_course_students`, `n_courses`, `n_own_dept` and `own_dept_share`; last
#'   fall's students of the group who were followed a year: `n_followed`,
#'   `n_gone`, `n_degree`, `gone_share` and `degree_share`. A share is NA
#'   under `meta$min_n` students (those in the group, those who took the
#'   courses, those followed).
past_degree_group_glance <- function(payload) {
  src <- payload$sources$groups
  if (!identical(src$group, GRADUATION_GROUPS$group)) {
    stop("[credits-past-degree.R] past_degree_group_glance(): payload$sources$groups is not a row a group.", call. = FALSE)
  }
  min_n <- payload$meta$min_n
  if (is.null(min_n) || is.na(min_n)) {
    stop("[credits-past-degree.R] past_degree_group_glance(): payload$meta lacks min_n.", call. = FALSE)
  }
  mix <- payload$standing$course_mix
  missing <- setdiff(c("group", "n_students", "n_courses", "n_own_dept"), names(mix))
  if (length(missing)) {
    stop("[credits-past-degree.R] past_degree_group_glance(): the standing's course_mix lacks ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  followed <- payload$sources$followed %>%
    group_by(group) %>%
    summarize(n_followed = sum(n_followed), n_gone = sum(n_gone), n_degree = sum(n_degree), .groups = "drop")
  share <- function(k, n, of = n) ifelse(!is.na(of) & of >= min_n & n > 0L, k / n, NA_real_)
  tibble::tibble(group = src$group, label = GRADUATION_GROUPS$label, n = src$n, mean_brought = src$mean_brought,
                 n_here_alone = src$n_here_alone) %>%
    left_join(transmute(mix, group, n_course_students = n_students, n_courses, n_own_dept),
              by = "group", relationship = "one-to-one") %>%
    left_join(followed, by = "group", relationship = "one-to-one") %>%
    mutate(across(c(n_course_students, n_courses, n_own_dept, n_followed, n_gone, n_degree),
                  ~ dplyr::coalesce(as.integer(.x), 0L)),
           here_alone_share = share(n_here_alone, n),
           own_dept_share = share(n_own_dept, n_courses, of = n_course_students),
           gone_share = share(n_gone, n_followed), degree_share = share(n_degree, n_followed)) %>%
    select(group, label, n, mean_brought, n_here_alone, here_alone_share, n_course_students, n_courses, n_own_dept,
           own_dept_share, n_followed, n_gone, n_degree, gone_share, degree_share)
}

#' The recent graduates by the credit they brought from elsewhere
#'
#' @param payload A `build_credits_past_degree()` result.
#' @return One row a band with a graduate: `band`, `n`, `n_past` (those who
#'   finished at `meta$graduates_past` credits or more), `past_share` (NA
#'   under `meta$min_n` graduates) and `median`.
past_degree_graduates_brought <- function(payload) {
  g <- payload$graduates_brought
  g[g$n > 0L, , drop = FALSE] %>%
    mutate(past_share = ifelse(n >= payload$meta$min_n, n_past / n, NA_real_))
}

#' The recent graduates on each side of `meta$graduates_past`, by credit brought
#'
#' The same graduates as [past_degree_graduates_brought()], read the other
#' way: each side is one whole divided by the credit its graduates brought,
#' so a side's parts add to it.
#'
#' @param payload A `build_credits_past_degree()` result.
#' @return A list: `n` (the recent graduates with their credit brought on
#'   record), then `past` (those who finished at `meta$graduates_past`
#'   credits or more) and `fewer` (those who finished with fewer), each a
#'   list of `n` and `parts` (as [past_degree_enrolled_parts()], a row a
#'   band; NULL under `meta$min_n` graduates on that side).
past_degree_graduates_brought_split <- function(payload) {
  g <- payload$graduates_brought
  min_n <- payload$meta$min_n
  required <- c("band", "n", "n_past")
  if (!is.data.frame(g) || !all(required %in% names(g))) {
    stop("[credits-past-degree.R] graduates_brought needs ", paste(required, collapse = ", "), ".", call. = FALSE)
  }
  if (is.null(min_n) || is.na(min_n)) stop("[credits-past-degree.R] the payload has no meta$min_n.", call. = FALSE)
  side <- function(k) {
    list(n = sum(k), parts = if (sum(k) >= min_n) .past_degree_brought_part_rows(g$band, k))
  }
  list(n = sum(g$n), past = side(g$n_past), fewer = side(g$n - g$n_past))
}

#' The programs What They Took can be narrowed to
#'
#' The majors with `min_list` of their students in the group in the term the
#' courses are read (`meta$course_term`), most students first.
#' @param payload A `build_credits_past_degree()` result.
#' @param dims The dimension tables, to name the majors.
#' @param group One of `GRADUATION_GROUPS$group` (default the students with
#'   the credits).
#' @return `code`, `label`, `n_students`.
past_degree_course_programs <- function(payload, dims, group = "credits") {
  mix <- payload$standing$course_mix_by_major
  past <- mix[mix$group == group & mix$n_students >= payload$meta$min_list, , drop = FALSE]
  if (nrow(past) == 0L) return(tibble::tibble(code = character(), label = character(), n_students = integer()))
  tibble::tibble(code = past$primary_major_code, n_students = past$n_students) %>%
    mutate(label = dplyr::coalesce(unname(name_program_codes(code, dims)[code]), code)) %>%
    arrange(desc(n_students), code) %>%
    select(code, label, n_students)
}

#' What They Took, for one group: every program or one
#'
#' @param payload A `build_credits_past_degree()` result.
#' @param major A major code from [past_degree_course_programs()], or NULL
#'   (or "") for every program.
#' @param group One of `GRADUATION_GROUPS$group` (default the students with
#'   the credits).
#' @return list(`courses` (`subject_course`, `campus`, `n_students`,
#'   `n_own_dept` (majors in the course's department), `n_other_with_plan`
#'   and `n_other_named` (the other majors with a plan on file, and those of
#'   them whose plan names the course), `share_pct` of the group's
#'   students, that major's when one is named), `mix` (the group's row of
#'   `get_credit_standing()$course_mix`; no row when it has no student) and
#'   `others` (the other groups' rows, to set beside it), `n_students` (in
#'   the group), `min_n` (the students a course needs to be listed), `major`,
#'   `group`).
past_degree_course_view <- function(payload, major = NULL, group = "credits") {
  if (!group %in% GRADUATION_GROUPS$group) stop("[credits-past-degree.R] no such group: ", group, call. = FALSE)
  st <- payload$standing
  every <- is.null(major) || !nzchar(major)
  mix <- if (every) st$course_mix else {
    st$course_mix_by_major[st$course_mix_by_major$primary_major_code == major, , drop = FALSE]
  }
  courses <- if (every) st$courses else {
    st$courses_by_major[st$courses_by_major$primary_major_code == major, , drop = FALSE]
  }
  if (!every && !any(mix$group == group)) {
    stop("[credits-past-degree.R] no student in the group in major ", major, call. = FALSE)
  }
  mix <- mix[, setdiff(names(mix), "primary_major_code"), drop = FALSE]
  list(courses = courses[courses$group == group, , drop = FALSE] %>%
         select(subject_course, campus, n_students, n_own_dept, n_other_with_plan, n_other_named, share_pct),
       mix = mix[mix$group == group, , drop = FALSE], others = mix[mix$group != group, , drop = FALSE],
       n_students = sum(mix$n_students[mix$group == group]),
       min_n = if (every) st$meta$min_n else st$meta$min_major_n, major = if (every) NULL else major, group = group)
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
#'   `rest_share` as fractions, `gap_pts`, `chance_pts`, `beyond`, `n_before`,
#'   `own_dept`), `min_n`).
past_total_view <- function(payload, major) {
  pt <- payload$past_total
  program <- pt$majors[pt$majors$major_code == major, , drop = FALSE]
  if (nrow(program) != 1L) stop("[credits-past-degree.R] no program read for major ", major, call. = FALSE)
  courses <- pt$courses[pt$courses$major_code == major, , drop = FALSE] %>%
    transmute(subject_course, campus, n_top, top_share = pct_top / 100, rest_share = pct_rest / 100, gap_pts,
              chance_pts, beyond, n_before, own_dept)
  list(program = program, courses = courses, min_n = pt$meta$min_n)
}

# ── Plots ────────────────────────────────────────────────────────────────────

#' Bachelor's graduates each spring by the credits on their degree record
#'
#' @param payload A `build_credits_past_degree()` result.
#' @return A plotly figure: one bar a spring, a part a band.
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
      name = paste(bands[[i]], "credits"),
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
  gb <- past_degree_graduates_brought(payload)
  groups <- GRADUATION_GROUPS$group
  c(paste0("PAST ", m$line, " CREDITS"),
    paste0("Enrolled in ", term(m$latest_term), " with no degree: ", fmt_count(m$n_placed), " readable, ",
           fmt_count(m$n_not_readable), " not readable, ", fmt_count(m$n_prior_degree), " with an earlier degree left out"),
    paste0("Past ", m$line, " earned and under ", m$ceiling, " attempted: ", fmt_count(m$n_past), " (",
           paste0(payload$enrolled$bands$band, ": ", fmt_count(payload$enrolled$bands$n), collapse = "; "), ")"),
    "", "WHERE THEIR CREDITS CAME FROM, a group at a time",
    unlist(lapply(groups, function(g) {
      src <- past_degree_sources(payload, g)
      b <- payload$sources$brought[payload$sources$brought$group == g, ]
      f <- past_degree_followed_rows(payload, g)
      dec <- function(x) ifelse(is.na(x), "--", sprintf("%.1f", x))
      c(paste0("  ", graduation_group_words(g), ", ", fmt_count(src$n), ": ",
               paste0(b$band, ": ", fmt_count(b$n), collapse = "; "), "; mean brought ", dec(src$mean_brought),
               ", earned here ", dec(src$mean_here), ", attempted and not earned ", dec(src$mean_not_earned),
               " (", fmt_count(src$n_attempted), " with attempted on record); at the line on credits from here alone: ",
               fmt_count(src$n_here_alone)),
        if (nrow(f) > 0L) sprintf("    a year after %s, brought %-12s %5s followed: degree %s, not enrolled %s",
                                  term(m$followed_term), f$band, num(f$n_followed), share(f$degree_share),
                                  share(f$gone_share)))
    })),
    "", "WHICH PROGRAMS, a group at a time (a program's students in the group, of its students in the three)",
    unlist(lapply(groups, function(g) {
      gp <- past_degree_group_program_table(payload, g)
      all <- payload$group_programs$groups[payload$group_programs$groups$group == g, ]
      c(paste0("  ", graduation_group_words(g), ": ", fmt_count(all$n_group), " students, ", share(all$share),
               " of those in the three groups; ", nrow(gp), " programs listed, ", fmt_count(all$n_majors_unlisted),
               " more with ", fmt_count(all$n_students_unlisted), " students"),
        if (nrow(gp) > 0L) sprintf("    %-30s %-6s %5s of %5s  %7s  %9s %-23s a year later: %5s followed, degree %s, gone %s",
                                   substr(gp$label, 1, 30), gp$code, num(gp$n_group), num(gp$n_far), share(gp$share),
                                   ifelse(is.na(gp$gap_pts), "--", sprintf("%+.1f pts", gp$gap_pts)),
                                   ifelse(is.na(gp$chance_pts), "", paste0("\u00b1", sprintf("%.1f", gp$chance_pts),
                                                                           ifelse(gp$beyond %in% FALSE, " could be chance", ""))),
                                   num(gp$n_then), share(gp$degree_share), share(gp$gone_share)))
    })),
    "", paste0("PROGRAMS' GRADUATES (", nrow(t), " listed, ", fmt_count(m$n_with_total),
               " with a degree total on file)"),
    sprintf("  %-34s %-6s %6s %7s %8s %10s %7s %7s", "Program", "Code", "Grads", "Median",
            "Brought", "Asks for", "Beyond", "150+"),
    sprintf("  %-34s %-6s %6s %7s %8s %10s %7s %7s", substr(t$label, 1, 34), t$code,
            num(t$n_graduates), ifelse(is.na(t$median_credits), "--", sprintf("%.0f", t$median_credits)),
            ifelse(is.na(t$median_brought), "--", sprintf("%.0f", t$median_brought)),
            ifelse(is.na(t$asks_for), "--", t$asks_for),
            ifelse(is.na(t$beyond), "--", sprintf("%.0f", t$beyond)), share(t$past_30_share)),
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
        if (nrow(cr) > 0L) sprintf("    %-12s %-4s %6s against %6s  %5.1f pts \u00b1%4.1f%-17s  before the major %s%s",
                                   cr$subject_course, cr$campus, pct(cr$pct_top), pct(cr$pct_rest), cr$gap_pts,
                                   cr$chance_pts, ifelse(cr$beyond %in% FALSE, " could be chance", ""),
                                   num(cr$n_before), ifelse(cr$own_dept, "  own department", "")))
    })),
    "", paste0("CREDITS AT GRADUATION (", fmt_count(g$n_graduates), " graduates; left out: ",
               fmt_count(g$n_enrolled_after), " enrolled again, ", fmt_count(g$n_no_total), " no total, ",
               fmt_count(g$n_no_record), " no term on record; ", fmt_count(g$n_under_line), " under ", g$line, ")"),
    if (nrow(s) > 0L) sprintf("  %-12s %-14s %6s of %6s  %s", vapply(s$term, fmt_term, character(1)), s$band,
                              num(s$k), num(s$n), pct(100 * s$k / s$n)),
    if (nrow(gb) > 0L) c(
      paste0("  Recent graduates by the credit they brought (finished at ", m$graduates_past, " or more):"),
      sprintf("    brought %-12s %6s graduates, %6s at %s or more (%s), middle %s", gb$band, num(gb$n), num(gb$n_past),
              m$graduates_past, share(gb$past_share), sprintf("%.0f", gb$median))),
    "", paste0("WHAT THEY TOOK (", term(m$course_term), "), a group at a time",
               if (m$plans_read) paste0("; the plans name ", num(m$n_plan_codes), " courses, ", num(m$n_plan_codes_new),
                                        " never taught under that number through that term")
               else "; no degree plans read"),
    sprintf("  %-8s students %6s  courses %6s  own department %s  300 or above %s", mix$group, num(mix$n_students),
            num(mix$n_courses), pct(100 * mix$n_own_dept / mix$n_courses), pct(100 * mix$n_upper / mix$n_courses)),
    if (m$plans_read && nrow(mix) > 0L) sprintf(
      "  %-8s with a plan on file %6s: of their %s courses, their plan names %s, toward the major %s; %s of %s who took a course took none toward it",
      mix$group, num(mix$n_plan_students), num(mix$n_plan_courses), pct(100 * mix$n_in_plan / mix$n_plan_courses),
      pct(100 * mix$n_toward / mix$n_plan_courses), num(mix$n_none_toward), num(mix$n_plan_took)),
    unlist(lapply(groups, function(g) {
      courses <- utils::head(past_degree_course_view(payload, group = g)$courses, 8L)
      if (nrow(courses) == 0L) return(NULL)
      paste0(sprintf("  %-8s %-12s %-4s %6s %7s  own dept %s", g, courses$subject_course, courses$campus,
                     num(courses$n_students), pct(courses$share_pct), num(courses$n_own_dept)),
             if (m$plans_read) sprintf("  other majors whose plan names it %s of %s", num(courses$n_other_named),
                                       num(courses$n_other_with_plan)))
    })))
}
