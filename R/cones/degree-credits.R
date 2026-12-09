# degree-credits.R — How many credits had bachelor's graduates earned when they finished?
#
# One question: of the students awarded a bachelor's degree, how many credits
# had each earned by then, term by term and major by major?
#
#   Credits       the degree record's "Cumulative Credits Earned"
#                 (`cedar_degrees$cumulative_credits`): the registrar's total,
#                 credit from elsewhere included. It is stamped when the
#                 degree report is pulled, not when the degree was awarded, so
#                 it is a graduate's total at the degree only for a student
#                 who earned no more credit at that level afterwards
#                 (field-reliability.md, "A graduate's total on the degree
#                 record"). The running timeline cannot stand in for it: it
#                 reads only the students whose whole record is in the class
#                 lists, who are the faster finishers.
#   Graduates     awarded rows of `opt$award_category`, one a student: their
#                 latest such degree term (an earlier bachelor's degree is
#                 counted in `n_earlier_degree` and not placed: both rows
#                 carry the later total).
#   Left out      students enrolled at `opt$student_level` in a term after
#                 the degree (`n_enrolled_after`: the stamped total holds
#                 that later credit); a record with no total (`n_no_total`);
#                 and a graduate with no enrolled term at that level on
#                 record at or before the degree term, who cannot be scoped
#                 (`n_no_record`). Each is counted, none is placed.
#   Scope         the graduate's level, home campus, college and department
#                 (the primary major's) in their last enrolled term at or
#                 before the degree term.
#   Major         the degree row's own `major_code`. A graduate with two
#                 majors is counted under each in `by_major` and once
#                 everywhere else.
#   Started       the department of the graduate's first primary major on
#                 record at the level (`started_dept_code`; a pre-major's is
#                 its target's, from programs.csv), read only for a graduate
#                 whose whole record is in the data (`timeline_valid`): for
#                 anyone else the first major on record need not be their
#                 first. Set against `dept_code`, their department at the
#                 degree, `by_major` counts who started in another one and
#                 the department most of them left.
#   Whole record  `readable`: the graduate's record at the level is whole in
#                 the data (`timeline_valid` on their last enrolled term at or
#                 before the degree), so what they took can be read from the
#                 class lists. `n_majors` is the majors of their degree.
#   Under the line  a total under `opt$line` on a degree that asks for that
#                 many is a record that is not whole. It is counted
#                 (`n_under_line`) and kept: dropping the low records alone
#                 would tilt every middle upward.
#   Edge          degree terms to `last_degree`.
#
# Depends on: awarded rows as awarded_degrees() reads them (graduation_status)
#             scope_student_terms() (branches/student-terms.R)
#             DEGREE_CREDITS, PAST_DEGREE_CREDIT_BREAKS (lists/aid_progress.R)

# The degree report's name for a bachelor's degree, as
# screen_program_award_ratio() and get_gen_ed_grad_profile() read it (ISSUES M85).
DEGREE_CREDITS_AWARD_CATEGORY <- "Baccalaureate Degree"

#' Credits earned by bachelor's graduates when they finished
#'
#' @param degrees `cedar_degrees`, with `graduation_status`, `award_category`,
#'   `major_code` and `cumulative_credits`.
#' @param student_terms `cedar_student_terms`, with `primary_college_code`
#'   and `primary_dept_code` (attached at load) and `timeline_valid`.
#' @param opt `data_edges` (required: the degree edge), `student_level`
#'   (required: the level the degree was earned at), `campus`, `college`,
#'   `dept_code` (NULL keeps all), `award_category` (default
#'   `DEGREE_CREDITS_AWARD_CATEGORY`), `line` (default `DEGREE_CREDITS`),
#'   `breaks` (lower edges past the line; default
#'   `PAST_DEGREE_CREDIT_BREAKS`), `recent_terms` (degree terms `by_major`
#'   reads, latest first; default 9, three years), `min_n` (graduates a
#'   listed major needs; default 10).
#' @return list(`graduates` one row per graduate and major: `student_id`,
#'   `term`, `major_code`, `credits`, `college`, `dept_code`,
#'   `student_campus`, `started_dept_code` (NA where it cannot be read),
#'   `readable` (the record at the level is whole) and `n_majors` (the
#'   majors of the degree);
#'   `by_term` one row per degree term: `term`, `n`,
#'   `median`, `q1`, `q3`, `n_under_line`, and `n_<break>` for each break
#'   (graduates at or past it); `by_major` the same columns per `major_code`
#'   over the recent terms, majors with `min_n` graduates or more, and where
#'   they started: `n_origin` (graduates it can be read for),
#'   `n_started_elsewhere`, `top_origin_dept_code` and `n_top_origin` (the
#'   department most of those started in, NA and 0 with none); `meta`).
get_degree_credits <- function(degrees, student_terms, opt = list()) {
  need <- list(degrees = c("student_id", "term", "graduation_status", "award_category", "major_code",
                           "cumulative_credits"),
               student_terms = c("student_id", "term", "enrolled", "student_level", "student_campus",
                                 "primary_college_code", "primary_dept_code", "timeline_valid"))
  have <- list(degrees = degrees, student_terms = student_terms)
  for (name in names(need)) {
    missing <- setdiff(need[[name]], names(have[[name]]))
    if (length(missing) > 0L) stop("[degree-credits.R] ", name, " lacks ", paste(missing, collapse = ", "), call. = FALSE)
  }
  degree_edge <- opt$data_edges[["last_degree"]]
  if (is.null(degree_edge)) stop("[degree-credits.R] opt$data_edges needs the degree edge.", call. = FALSE)
  level <- opt$student_level
  if (is.null(level)) stop("[degree-credits.R] opt$student_level is the level the degree was earned at.", call. = FALSE)
  award <- opt$award_category %||% DEGREE_CREDITS_AWARD_CATEGORY
  line <- as.numeric(opt$line %||% DEGREE_CREDITS)
  breaks <- as.numeric(opt$breaks %||% PAST_DEGREE_CREDIT_BREAKS)
  min_n <- as.integer(opt$min_n %||% 10L)

  rows <- dplyr::ungroup(degrees) %>%
    filter(graduation_status == "Awarded", award_category %in% award, !is.na(term), term <= degree_edge) %>%
    distinct(student_id, term = as.integer(term), major_code, credits = as.numeric(cumulative_credits))
  totals <- rows %>% distinct(student_id, term, credits)
  if (anyDuplicated(totals[c("student_id", "term")]) > 0L) {
    stop("[degree-credits.R] a graduate's degree term holds two credit totals.", call. = FALSE)
  }
  # A graduate's own latest bachelor's term (never a data edge), every major
  # of it; ranked, so a scope with no graduates is empty without a warning.
  last <- totals %>% group_by(student_id) %>% filter(dplyr::min_rank(dplyr::desc(term)) == 1L) %>% ungroup()

  # Enrolled terms at the degree's level, beside the graduate's degree term.
  at_level <- scope_student_terms(student_terms, level) %>%
    select(all_of(need$student_terms)) %>%
    rename(st_term = term) %>%
    mutate(st_term = as.integer(st_term)) %>%
    inner_join(last %>% select(student_id, term), by = "student_id", relationship = "many-to-one")
  after <- at_level %>% filter(st_term > term) %>% distinct(student_id)
  final_term <- at_level %>%
    filter(st_term <= term) %>%
    arrange(student_id, desc(st_term)) %>%
    distinct(student_id, .keep_all = TRUE)
  # Scope first, so every count of who is left out is the scope's own. A
  # graduate with no enrolled term on record has no scope to be counted in.
  scoped <- scope_student_terms(final_term, NULL, opt$campus, opt$college, opt$dept_code) %>%
    transmute(student_id, student_campus, college = primary_college_code, dept_code = primary_dept_code,
              readable = timeline_valid %in% TRUE) %>%
    inner_join(last, by = "student_id", relationship = "one-to-one")
  # The department a readable graduate's first primary major on record
  # belonged to, at or before the degree.
  started <- at_level %>%
    filter(st_term <= term, !is.na(primary_dept_code), timeline_valid %in% TRUE) %>%
    arrange(student_id, st_term) %>%
    distinct(student_id, .keep_all = TRUE) %>%
    transmute(student_id, started_dept_code = primary_dept_code)
  n_no_record <- nrow(last) - nrow(final_term)
  n_earlier_degree <- nrow(totals %>% semi_join(scoped, by = "student_id")) - nrow(scoped)
  n_enrolled_after <- sum(scoped$student_id %in% after$student_id)
  kept <- scoped %>% anti_join(after, by = "student_id")
  n_no_total <- sum(is.na(kept$credits))
  placed <- kept %>% filter(!is.na(credits))
  cedar_debug("[degree-credits.R] ", nrow(placed), " graduates placed; ", n_enrolled_after, " enrolled after")

  counted <- function(grouped) {
    grouped %>% summarize(n = n(), median = stats::median(credits),
                          q1 = unname(stats::quantile(credits, 0.25)),
                          q3 = unname(stats::quantile(credits, 0.75)),
                          n_under_line = sum(credits < line),
                          across(credits, stats::setNames(lapply(breaks, function(b) function(x) sum(x >= b)),
                                                          paste0("n_", breaks)), .names = "{.fn}"),
                          .groups = "drop")
  }
  by_term <- placed %>% group_by(term) %>% counted() %>% arrange(term)
  recent <- utils::tail(sort(unique(placed$term)), as.integer(opt$recent_terms %||% 9L))
  graduates <- placed %>%
    inner_join(rows %>% select(student_id, term, major_code), by = c("student_id", "term"),
               relationship = "one-to-many") %>%
    left_join(started, by = "student_id", relationship = "many-to-one") %>%
    group_by(student_id) %>% mutate(n_majors = dplyr::n_distinct(major_code)) %>% ungroup() %>%
    select(student_id, term, major_code, credits, college, dept_code, student_campus, started_dept_code,
           readable, n_majors)
  # Where a major's recent graduates started, among those it can be read for.
  origins <- graduates %>%
    filter(term %in% recent) %>%
    mutate(.read = !is.na(started_dept_code) & !is.na(dept_code),
           .elsewhere = .read & started_dept_code != dept_code)
  top_origin <- origins %>%
    filter(.elsewhere) %>%
    count(major_code, top_origin_dept_code = started_dept_code, name = "n_top_origin") %>%
    arrange(major_code, desc(n_top_origin), top_origin_dept_code) %>%
    distinct(major_code, .keep_all = TRUE)
  majors <- graduates %>% filter(term %in% recent) %>% group_by(major_code) %>% counted() %>%
    left_join(origins %>% group_by(major_code) %>%
                summarize(n_origin = sum(.read), n_started_elsewhere = sum(.elsewhere), .groups = "drop"),
              by = "major_code", relationship = "one-to-one") %>%
    left_join(top_origin, by = "major_code", relationship = "one-to-one") %>%
    mutate(n_top_origin = dplyr::coalesce(n_top_origin, 0L)) %>%
    arrange(desc(n), major_code)

  list(graduates = graduates, by_term = by_term, by_major = majors %>% filter(n >= min_n),
       meta = list(line = line, breaks = breaks, degree_edge = degree_edge, award_category = award,
                   n_graduates = nrow(placed), n_under_line = sum(placed$credits < line),
                   n_earlier_degree = n_earlier_degree, n_enrolled_after = n_enrolled_after, n_no_total = n_no_total,
                   n_no_record = n_no_record, recent_terms = recent, n_recent = sum(placed$term %in% recent),
                   min_n = min_n, n_majors_small = sum(majors$n < min_n),
                   scope = list(student_level = level, campus = opt$campus, college = opt$college,
                                dept_code = opt$dept_code)))
}
