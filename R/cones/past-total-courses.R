# past-total-courses.R — What did a program's graduates furthest past its total take that its others did not?
#
# One question: among a program's bachelor's graduates, the quarter who
# finished with the most credits on their degree record are its graduates
# furthest past what the degree asks for (every graduate of a program has the
# same total to reach). What did they take that the program's other graduates
# did not?
#
#   Read          a graduate of `opt$terms` whose record at the level is
#                 whole (`readable`), so the class lists hold everything they
#                 took here, and who brought fewer than `opt$max_brought`
#                 credits from elsewhere: past that, a graduate's surplus is
#                 credit brought, not taken here. Who is left out is counted.
#   Furthest past the quarter of a program's read graduates with the most
#                 credits: at or above the credits three quarters of them
#                 reach (`credits_from`). Every graduate of the program is in
#                 one of the two groups, the double majors included, and how
#                 many of each group finished a second major is counted: a
#                 second major is a surplus by design.
#   Courses       compared between the two groups' graduates with one major,
#                 so a second major's own courses do not fill the list. A
#                 course counts once a graduate however often they took it,
#                 if they finished it or withdrew late by their degree term
#                 (`cedar_attempts`; an early drop is not taking it), by the
#                 campus that taught it. It
#                 is listed when `opt$min_n` of the group furthest past took
#                 it there and a larger share of them than of the others.
#   Before        `n_before`: the graduates furthest past who took the course
#                 before the first term their primary major was the program
#                 (or a pre-major leading to it, `opt$premajor_leads_to`).
#   Own           the course's department is the program's own (the
#                 graduate's department at the degree, `dept_code`).
#   Programs      read when `opt$min_n` graduates with one major are in the
#                 group furthest past; the others are counted.
#
# Depends on: get_degree_credits() (cones/degree-credits.R) for `graduates`,
#             credit_brought_from_elsewhere() (branches/credit-timeline.R)
#             for their `brought`; the feature joins the two.

# A graduate who brought this many credits from elsewhere is not read: a year
# of credit brought makes the surplus credit brought, not taken here.
PAST_TOTAL_MAX_BROUGHT <- 30
# The share of a program's graduates read as furthest past its total.
PAST_TOTAL_TOP_SHARE <- 0.25

#' What a program's graduates furthest past its total took that its others did not
#'
#' @param graduates One row a graduate and major: `student_id`, `term`,
#'   `major_code`, `credits`, `dept_code`, `readable`, `n_majors`
#'   (get_degree_credits()$graduates) and `brought`
#'   (credit_brought_from_elsewhere(), NA where none is on record).
#' @param attempts `cedar_attempts`: `student_id`, `term`, `campus`,
#'   `subject_course`, `department`, `outcome_category`.
#' @param student_terms `cedar_student_terms`: `student_id`, `term`,
#'   `student_level`, `primary_major_code`.
#' @param opt `student_level` (required), `terms` (required: the degree terms
#'   read), `max_brought` (default `PAST_TOTAL_MAX_BROUGHT`), `min_n`
#'   (default 10), `premajor_leads_to` (default `premajor_leads_to`).
#' @return list(`majors` one row a program read: `major_code`, `n_read`,
#'   `credits_from`, `n_top`, `n_top_two_majors`, `n_rest`,
#'   `n_rest_two_majors`, `n_top_one`, `n_rest_one`, `median_top_one`,
#'   `median_rest_one`; `courses` one row a program, course and campus listed:
#'   `major_code`, `subject_course`, `campus`, `n_top`, `pct_top`, `pct_rest`,
#'   `gap_pts`, `chance_pts` (how far chance alone could move the gap, two
#'   standard errors, rate_gap_chance()), `beyond` (the gap is larger),
#'   `n_before`, `own_dept`, the largest gap first; `meta`).
get_past_total_courses <- function(graduates, attempts, student_terms, opt = list()) {
  need <- list(graduates = c("student_id", "term", "major_code", "credits", "dept_code", "readable", "n_majors",
                             "brought"),
               attempts = c("student_id", "term", "campus", "subject_course", "department", "outcome_category"),
               student_terms = c("student_id", "term", "student_level", "primary_major_code"))
  have <- list(graduates = graduates, attempts = attempts, student_terms = student_terms)
  for (name in names(need)) {
    missing <- setdiff(need[[name]], names(have[[name]]))
    if (length(missing) > 0L) stop("[past-total-courses.R] ", name, " lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  level <- opt$student_level
  if (is.null(level)) stop("[past-total-courses.R] opt$student_level is the level the degree was earned at.", call. = FALSE)
  terms <- opt$terms
  if (is.null(terms)) stop("[past-total-courses.R] opt$terms names the degree terms to read.", call. = FALSE)
  max_brought <- as.numeric(opt$max_brought %||% PAST_TOTAL_MAX_BROUGHT)
  min_n <- as.integer(opt$min_n %||% 10L)
  leads_to <- opt$premajor_leads_to %||% premajor_leads_to

  in_terms <- graduates %>% filter(term %in% terms)
  people <- in_terms %>% distinct(student_id, readable, brought)
  read <- in_terms %>% filter(readable %in% TRUE, !is.na(brought), brought < max_brought)
  # The program's graduates furthest past its total: its top quarter by credits.
  grouped <- read %>%
    group_by(major_code) %>%
    mutate(credits_from = unname(stats::quantile(credits, 1 - PAST_TOTAL_TOP_SHARE)),
           top = credits >= credits_from, one = n_majors == 1L) %>%
    ungroup()
  majors <- grouped %>%
    group_by(major_code) %>%
    summarize(n_read = n(), credits_from = dplyr::first(credits_from),
              n_top = sum(top), n_top_two_majors = sum(top & !one),
              n_rest = sum(!top), n_rest_two_majors = sum(!top & !one),
              n_top_one = sum(top & one), n_rest_one = sum(!top & one),
              median_top_one = ifelse(n_top_one > 0L, stats::median(credits[top & one]), NA_real_),
              median_rest_one = ifelse(n_rest_one > 0L, stats::median(credits[!top & one]), NA_real_),
              .groups = "drop")
  shown <- majors %>% filter(n_top_one >= min_n, n_rest_one > 0L) %>% arrange(desc(n_read), major_code)

  # The one-major graduates of the programs read, and when each first had the
  # program (or a pre-major leading to it) as their primary major.
  one <- grouped %>% filter(one, major_code %in% shown$major_code) %>%
    select(student_id, degree_term = term, major_code, dept_code, top)
  # The two whole tables are cut to the graduates' rows and the columns read
  # by index first: a filter over every column of every row costs the app's
  # process far more memory than the few rows it keeps.
  declared <- student_terms[student_terms$student_id %in% one$student_id,
                            c("student_id", "term", "student_level", "primary_major_code")] %>%
    filter(student_level %in% level, !is.na(primary_major_code)) %>%
    transmute(student_id, term = as.integer(term),
              major_code = dplyr::coalesce(unname(leads_to[as.character(primary_major_code)]),
                                           as.character(primary_major_code))) %>%
    inner_join(distinct(one, student_id, major_code), by = c("student_id", "major_code")) %>%
    arrange(student_id, major_code, term) %>%
    distinct(student_id, major_code, .keep_all = TRUE) %>%
    rename(first_in_major = term)
  took <- attempts[attempts$student_id %in% one$student_id,
                   c("student_id", "term", "campus", "subject_course", "department", "outcome_category")] %>%
    filter(outcome_category != "early_drop") %>%
    select(student_id, term, campus, subject_course, department) %>%
    mutate(term = as.integer(term)) %>%
    inner_join(one, by = "student_id", relationship = "many-to-many") %>%
    filter(term <= degree_term) %>%
    left_join(declared, by = c("student_id", "major_code")) %>%
    mutate(before = !is.na(first_in_major) & term < first_in_major) %>%
    # A course once a graduate, by the campus that taught it.
    group_by(major_code, top, student_id, subject_course, campus) %>%
    summarize(before = any(before), own = any(!is.na(department) & department == dept_code), .groups = "drop")
  sizes <- shown %>% select(major_code, n_top_one, n_rest_one)
  courses <- took %>%
    group_by(major_code, subject_course, campus) %>%
    summarize(n_top = sum(top), n_rest = sum(!top), n_before = sum(top & before), own_dept = any(own),
              .groups = "drop") %>%
    inner_join(sizes, by = "major_code", relationship = "many-to-one") %>%
    mutate(pct_top = 100 * n_top / n_top_one, pct_rest = 100 * n_rest / n_rest_one, gap_pts = pct_top - pct_rest) %>%
    filter(n_top >= min_n, gap_pts > 0) %>%
    mutate(.chance = rate_gap_chance(n_top, n_top_one, n_rest, n_rest_one),
           chance_pts = .chance$chance, beyond = .chance$beyond) %>%
    arrange(major_code, desc(gap_pts), subject_course, campus) %>%
    select(major_code, subject_course, campus, n_top, pct_top, pct_rest, gap_pts, chance_pts, beyond, n_before, own_dept)
  cedar_debug("[past-total-courses.R] ", nrow(shown), " programs read; ", nrow(courses), " courses listed")

  list(majors = shown, courses = courses,
       meta = list(terms = terms, max_brought = max_brought, min_n = min_n, top_share = PAST_TOTAL_TOP_SHARE,
                   n_graduates = nrow(people),
                   n_not_readable = sum(!(people$readable %in% TRUE)),
                   n_brought_unknown = sum(people$readable %in% TRUE & is.na(people$brought)),
                   n_brought_more = sum(people$readable %in% TRUE & !is.na(people$brought) &
                                          people$brought >= max_brought),
                   n_read = dplyr::n_distinct(read$student_id),
                   n_majors_read = nrow(shown), n_majors_small = nrow(majors) - nrow(shown)))
}
