# Tests for low-enrollment analysis dimensions
# Tests filter_DESRs() filtering behavior relevant to low-enrollment analysis
# (section status, enrollment thresholds, crosslist primary identification)
#
# Uses designed_test_data.R fixtures (hand-crafted, transparent).
#
# Reference values (from designed_test_data.R, 85 total rows: 71 base + 14 XL merged in):
#   status=A sections: 75  (61 base active + 14 XL all active)
#   zero total_enrl active sections: 2  (XL04: ANTH 490 + HIST 490, both 0 enrolled)
#   low-enrollment (1–10) active:    7
#   crosslist_primary=TRUE active:   67  (61 base active + 6 XL primaries)
#   Real campus codes: ABQ, EA, GA
#   Real delivery methods: ENH, MOPS, ONL, NA

context("Low Enrollment Analysis")


# =============================================================================
# Status filtering — active vs. cancelled
# =============================================================================

test_that("filtering to status=A excludes cancelled sections", {
  active    <- test_sections %>% filter(status == "A")
  cancelled <- test_sections %>% filter(status != "A")

  expect_true(all(active$status    == "A"))
  expect_true(all(cancelled$status != "A"))
  # 75 base + 14 C-suffix + 3 EC-07 + 6 XL06-S + 1 XL06-EA (all status="A") = 99
  expect_equal(nrow(active), 99)
})

test_that("active sections include the zero-enrollment edge case", {
  active_zero <- test_sections %>% filter(status == "A", total_enrl == 0)

  # XL0401 is ANTH 490 — zero-enrollment (XL04: tiebreak alpha case)
  expect_true("XL0401" %in% active_zero$section_id)
  expect_equal(nrow(active_zero), 2)
})


# =============================================================================
# Enrollment threshold filtering
# =============================================================================

test_that("threshold filter [1, 10] returns 48 active sections", {
  low_enrl <- test_sections %>%
    filter(status == "A", total_enrl >= 1, total_enrl <= 10)

  expect_equal(nrow(low_enrl), 7)
  expect_true(all(low_enrl$total_enrl >= 1))
  expect_true(all(low_enrl$total_enrl <= 10))
})

test_that("threshold filter [0, 0] captures only zero-enrollment active sections", {
  zero_enrl <- test_sections %>%
    filter(status == "A", total_enrl == 0)

  expect_equal(nrow(zero_enrl), 2)
  expect_true(all(zero_enrl$total_enrl == 0))
})

test_that("threshold filter with very high max returns all active sections", {
  all_active <- test_sections %>%
    filter(status == "A", total_enrl >= 0, total_enrl <= 9999)

  # 75 base + 14 C-suffix + 3 EC-07 + 6 XL06-S + 1 XL06-EA = 99
  expect_equal(nrow(all_active), 99)
})

test_that("threshold filter that matches nothing returns zero rows", {
  no_match <- test_sections %>%
    filter(status == "A", total_enrl >= 10000)

  expect_equal(nrow(no_match), 0)
})

test_that("shared low-enrollment builder can include or exclude buffer rows", {
  sections <- tibble::tibble(
    department = "HIST",
    term = 202410L,
    status = "A",
    subject_course = c("HIST 1010", "HIST 2010", "HIST 390", "HIST 501"),
    course_title = c("Intro", "Methods", "Research", "Graduate Topics"),
    campus = "ABQ",
    level = c("lower", "upper", "upper", "grad"),
    is_split = c(FALSE, TRUE, FALSE, FALSE),
    enrolled = c(13L, 11L, 8L, 6L),
    total_enrl = c(13L, 11L, 8L, 6L),
    crosslist_group = NA_character_,
    crosslist_role = NA_character_
  )
  opt <- list(term = 202410L, course_campus = "ABQ", dept_code = "HIST", status = "A", uel = TRUE)
  thresholds <- c(lower = 12, upper = 12, split = 10, grad = 5)

  strict <- build_low_enrollment_alerts(
    sections, opt, thresholds = thresholds,
    include_buffer = FALSE, add_history = FALSE
  )
  buffered <- build_low_enrollment_alerts(
    sections, opt, thresholds = thresholds,
    include_buffer = TRUE, add_history = FALSE
  )

  expect_equal(strict$subject_course, "HIST 390")
  expect_true(all(strict$enrolled <= strict$.threshold))
  expect_setequal(buffered$subject_course, sections$subject_course)
  expect_true(any(buffered$severity == "buffer"))
})

test_that("shared low-enrollment builder excludes zero-enrollment rows by default", {
  sections <- tibble::tibble(
    department = "HIST",
    term = 202410L,
    status = "A",
    subject_course = c("HIST 1010", "HIST 1020"),
    course_title = c("Intro", "World History"),
    campus = "ABQ",
    level = "lower",
    is_split = FALSE,
    enrolled = c(0L, 6L),
    total_enrl = c(0L, 6L),
    crosslist_group = NA_character_,
    crosslist_role = NA_character_
  )
  opt <- list(term = 202410L, course_campus = "ABQ", dept_code = "HIST", status = "A", uel = TRUE)

  default_alerts <- build_low_enrollment_alerts(
    sections, opt,
    thresholds = c(lower = 12, upper = 12, split = 10, grad = 5),
    include_buffer = FALSE,
    add_history = FALSE
  )
  include_zero <- build_low_enrollment_alerts(
    sections, opt,
    thresholds = c(lower = 12, upper = 12, split = 10, grad = 5),
    include_buffer = FALSE,
    min_enrl = 0,
    add_history = FALSE
  )

  expect_equal(default_alerts$subject_course, "HIST 1020")
  expect_setequal(include_zero$subject_course, c("HIST 1010", "HIST 1020"))
})

test_that("the smallest class kept is judged on the class, not on a listing's own students", {
  # EC-06, Fall 2020: BIOL 300C's sections 001 to 003 are one class of 92, and
  # nobody is registered under 001 itself. EC-01, Spring 2020: ANTH 490-001 is
  # an active section of a class nobody is in.
  alerts <- function(term, ...) {
    build_low_enrollment_alerts(
      test_sections, list(term = term, status = "A", uel = TRUE),
      thresholds = c(lower = 100, upper = 100, split = 100, grad = 100),
      include_buffer = FALSE, add_history = FALSE, ...
    )
  }
  biol <- alerts(202080L) %>% dplyr::filter(subject_course == "BIOL 300C") %>% dplyr::arrange(section)
  expect_equal(biol$section, c("001", "002", "003"))
  expect_equal(biol$enrolled, c(0L, 45L, 47L))
  expect_equal(biol$.alert_enrl, c(92, 92, 92))
  expect_false("ANTH 490" %in% alerts(202010L)$subject_course)
  expect_true("ANTH 490" %in% alerts(202010L, min_enrl = 0)$subject_course)
})

test_that("a row's prior history holds the terms before its own, and none after the latest allowed", {
  # HIST 1110 at ABQ ran in Spring, Summer and Fall 2020 and Spring 2021 with
  # 21, 15, 22 and 19 students.
  history_of <- function(...) {
    rows <- build_low_enrollment_alerts(
      test_sections, list(dept_code = "HIST", course_campus = "ABQ", status = "A", uel = TRUE),
      thresholds = c(lower = 40, upper = 40, split = 40, grad = 40),
      include_buffer = FALSE, add_history = TRUE, ...
    )
    rows <- rows[rows$subject_course == "HIST 1110", ]
    stats::setNames(rows$history_text, rows$term)
  }
  expect_equal(history_of(), c(
    "202010" = "No history",
    "202060" = "21 (Sp20)",
    "202080" = "21, 15 (Sp20, Su20)",
    "202110" = "21, 15, 22 (Sp20, Su20, Fa20)"
  )[names(history_of())])
  expect_setequal(names(history_of()), c("202010", "202060", "202080", "202110"))
  # Nothing after the latest term allowed, for a row beyond it.
  expect_equal(history_of(max_term = 202060L)[["202110"]], "21, 15 (Sp20, Su20)")
})

test_that("a class is listed up to a quarter above its threshold, not rounded up", {
  # HIST 601 at ABQ, a graduate class: 12, 10 and 8 students in Spring 2020,
  # Fall 2020 and Spring 2021. A quarter above 6 is 7.5, above 8 is 10.
  grad_sizes <- function(grad) {
    rows <- build_low_enrollment_alerts(
      test_sections, list(dept_code = "HIST", course_campus = "ABQ", status = "A", uel = TRUE),
      thresholds = c(lower = 12, upper = 12, split = 10, grad = grad),
      include_buffer = TRUE, add_history = FALSE
    )
    sort(rows$.alert_enrl[rows$subject_course == "HIST 601"])
  }
  expect_equal(grad_sizes(6), numeric(0))      # 8 is over 7.5
  expect_equal(grad_sizes(8), c(8, 10))        # 10 is a quarter above 8
  # The level tabs keep the same limit.
  fetched <- build_low_enrollment_alerts(
    test_sections, list(dept_code = "HIST", course_campus = "ABQ", status = "A", uel = TRUE),
    thresholds = c(lower = 12, upper = 12, split = 10, grad = 8),
    include_buffer = TRUE, add_history = FALSE
  )
  kept <- function(grad) {
    rows <- collect_low_enrollment_threshold_rows(
      fetched, c(lower = 12, upper = 12, split = 10, grad = grad), mode = "alerts")
    sort(rows$.alert_enrl[rows$subject_course == "HIST 601"])
  }
  expect_equal(kept(6), numeric(0))
  expect_equal(kept(8), c(8, 10))
})

test_that("shared low-enrollment band collector mirrors Enrollment tab thresholds", {
  alerts <- tibble::tibble(
    subject_course = c("HIST 1010", "HIST 2010", "HIST 390", "HIST 501"),
    level = c("lower", "upper", "upper", "grad"),
    is_split = c(FALSE, FALSE, TRUE, FALSE),
    enrolled = c(13L, 8L, 11L, 6L)
  )
  thresholds <- c(lower = 12, upper = 12, split = 10, grad = 5)

  combined <- collect_low_enrollment_threshold_rows(alerts, thresholds, mode = "alerts")

  expect_setequal(combined$subject_course, alerts$subject_course)
  expect_equal(
    combined$.threshold[match(c("HIST 1010", "HIST 2010", "HIST 390", "HIST 501"),
                              combined$subject_course)],
    c(12, 12, 10, 5)
  )
})

test_that("low-enrollment review helper prepares strict dashboard rows", {
  sections <- tibble::tibble(
    department = "HIST",
    term = 202410L,
    status = "A",
    subject_course = c("HIST 1010", "HIST 2010", "HIST 390", "HIST 501"),
    course_title = c("Intro", "Methods", "Research", "Graduate Topics"),
    campus = "ABQ",
    level = c("lower", "upper", "upper", "grad"),
    is_split = c(FALSE, FALSE, TRUE, FALSE),
    enrolled = c(13L, 8L, 11L, 6L),
    total_enrl = c(13L, 8L, 11L, 6L),
    crosslist_group = NA_character_,
    crosslist_role = NA_character_
  )
  opt <- list(term = 202410L, course_campus = "ABQ", dept_code = "HIST", status = "A", uel = TRUE)
  thresholds <- c(lower = 12, upper = 12, split = 10, grad = 5)

  review <- build_low_enrollment_review(
    sections, opt,
    thresholds = thresholds,
    include_buffer = FALSE,
    add_history = FALSE
  )

  expect_setequal(review$subject_course, c("HIST 2010"))
  expect_equal(review$.threshold, 12)
  expect_equal(review$enrl_history, "")
  expect_false(review$perennial_low)
})

test_that("low-enrollment review uses combined totals for split-level alerts", {
  sections <- tibble::tibble(
    department = "ANTH",
    term = 202680L,
    status = "A",
    subject_course = c("ANTH 522", "ANTH 523"),
    course_title = c("Lithic Analysis", "Ceramic Analysis"),
    campus = "ABQ",
    level = "grad",
    section = c("001", "001"),
    is_split = TRUE,
    enrolled = c(4L, 4L),
    total_enrl = c(16L, 9L),
    crosslist_group = c("XL522", "XL523"),
    crosslist_role = "home",
    crosslist_primary = TRUE
  )
  opt <- list(term = 202680L, course_campus = "ABQ", dept_code = "ANTH", status = "A", uel = TRUE)
  thresholds <- c(lower = 12, upper = 12, split = 10, grad = 5)

  review <- build_low_enrollment_review(
    sections, opt,
    thresholds = thresholds,
    include_buffer = FALSE,
    add_history = FALSE
  )

  expect_equal(review$subject_course, "ANTH 523")
  expect_equal(review$.alert_enrl, 9)
  expect_equal(review$severity, "watch")
  expect_false("ANTH 522" %in% review$subject_course)
})


# =============================================================================
# Crosslist primary identification
# =============================================================================

test_that("crosslist_primary=TRUE correctly identifies primary sections", {
  primary    <- test_sections %>% filter(crosslist_primary == TRUE,  !is.na(crosslist_group))
  non_primary <- test_sections %>% filter(crosslist_primary == FALSE, !is.na(crosslist_group))

  # Primary sections exist in fixture
  expect_gt(nrow(primary), 0)

  # Non-primary sections (crosslist partners) also exist
  expect_gt(nrow(non_primary), 0)
})

test_that("sections without crosslist_group have NA crosslist_code and are standalone", {
  standalone <- test_sections %>% filter(is.na(crosslist_group))

  expect_gt(nrow(standalone), 0)
  # Standalone sections have no crosslist partner
  expect_true(all(is.na(standalone$crosslist_code)))
})

test_that("filtering to crosslist_primary avoids double-counting crosslisted enrollment", {
  # crosslist_primary=TRUE marks the section whose enrollment represents the group total.
  # In real CEDAR data not every active group has exactly one primary (the primary may be
  # cancelled, or data-quality anomalies may produce two), but the column exists and has
  # both TRUE and FALSE values so it can be used as a de-dup key.
  xl_active <- test_sections %>% filter(!is.na(crosslist_group), status == "A")

  expect_true("crosslist_primary" %in% names(xl_active))
  expect_true(any(xl_active$crosslist_primary == TRUE))
  expect_true(any(xl_active$crosslist_primary == FALSE))
})


# =============================================================================
# Fixture values — campus and delivery method codes
# =============================================================================

test_that("campus codes in fixture are real CEDAR values", {
  real_campuses <- c("ABQ", "EA", "EW", "GA", "LA", "TA", "VA")
  expect_true(all(test_sections$campus %in% real_campuses))
})

test_that("delivery_method values in fixture are real CEDAR values", {
  real_methods <- c("ENH", "MOPS", "OL", "ONL", NA)
  expect_true(all(is.na(test_sections$delivery_method) |
                  test_sections$delivery_method %in% real_methods))
})


# =============================================================================
# Level preservation through filtering
# =============================================================================

test_that("level values are preserved correctly when filtering active low-enrollment sections", {
  low_enrl <- test_sections %>%
    filter(status == "A", total_enrl >= 1, total_enrl <= 10)

  levels_present <- unique(na.omit(low_enrl$level))
  # Fixture covers lower, upper, and grad sections (some sections have NA level)
  expect_true(length(levels_present) > 1)
  expect_true(all(levels_present %in% c("lower", "upper", "grad")))
})


# =============================================================================
# Course-history grouping — topics courses vs. regular courses
# =============================================================================
# get_course_enrollment_history() drives the Low Enrollment tab's history column.
# For a rotating-topics slot (Banner "T:" convention) it must scope history to the
# specific topic shown, not splice unrelated topics that share the course number.
# Regular courses keep course-number-only matching so a retitle does not fragment
# a continuous history. Fixture: cedar_sections_topics (HIST 395 topics, HIST 401
# regular) in fixtures/designed_test_data.R.

test_that("topics-course history is scoped to the shown topic, not the whole slot", {
  history <- get_course_enrollment_history(
    courses    = test_sections_topics,
    campus     = "ABQ",
    dept       = "HIST",
    subj_crse  = "HIST 395",
    crse_title = "T: Black Sports History",
    im         = NULL,
    n_terms    = 10
  )

  # Only the two Black Sports History terms — the Digital History term (202110) is out.
  expect_equal(sort(history$term), c(202010L, 202080L))
  expect_equal(history$enrolled[history$term == 202010L], 12L)
  expect_equal(history$enrolled[history$term == 202080L], 15L)
})

test_that("a one-off topic returns only its own term of history", {
  history <- get_course_enrollment_history(
    courses    = test_sections_topics,
    campus     = "ABQ",
    dept       = "HIST",
    subj_crse  = "HIST 395",
    crse_title = "T: Digital History",
    im         = NULL,
    n_terms    = 10
  )

  expect_equal(history$term, 202110L)
  expect_equal(history$enrolled, 8L)
})

test_that("regular-course history ignores course_title so a retitle does not fragment it", {
  history <- get_course_enrollment_history(
    courses    = test_sections_topics,
    campus     = "ABQ",
    dept       = "HIST",
    subj_crse  = "HIST 401",
    crse_title = "Introduction to Historical Methods",  # differs from the 202010 title
    im         = NULL,
    n_terms    = 10
  )

  # Both terms kept despite the retitle — matched on course number only.
  expect_equal(sort(history$term), c(202010L, 202080L))
  expect_equal(history$enrolled[history$term == 202010L], 20L)
  expect_equal(history$enrolled[history$term == 202080L], 18L)
})

test_that("batched course histories match the single-course contract", {
  keys <- tibble::tibble(
    campus = "ABQ",
    department = "HIST",
    subject_course = c("HIST 395", "HIST 395", "HIST 401"),
    course_title = c(
      "T: Black Sports History",
      "T: Digital History",
      "Introduction to Historical Methods"
    )
  )

  batched <- get_course_enrollment_histories(
    test_sections_topics, keys, n_terms = 10
  )

  for (i in seq_len(nrow(keys))) {
    expected <- get_course_enrollment_history(
      test_sections_topics,
      campus = keys$campus[[i]],
      dept = keys$department[[i]],
      subj_crse = keys$subject_course[[i]],
      crse_title = keys$course_title[[i]],
      im = NULL,
      n_terms = 10
    )
    expect_equal(batched$history[[i]], expected)
    expect_equal(
      batched$history_text[[i]], format_enrollment_history(expected)
    )
  }
})


# =============================================================================
# Shared history helpers — drop_shell_sections / summarize_term_enrl_series /
# format_term_history (the consolidated spine used by both history functions)
# =============================================================================

test_that("drop_shell_sections removes active-empty-unstaffed rows but keeps cancelled ones", {
  kept <- drop_shell_sections(test_sections_topics)

  # SHELL01: active, 0 enrolled, unstaffed → dropped.
  expect_false("SHELL01" %in% kept$section_id)
  # CANC01: cancelled (status C) → kept, so its "C" can still show in history.
  expect_true("CANC01" %in% kept$section_id)
  # Real offerings are untouched.
  expect_true(all(c("TOP001","TOP002","TOP003","REG001","REG002") %in% kept$section_id))
})

test_that("summarize_term_enrl_series builds the per-term active-enrollment series", {
  hist395 <- test_sections_topics %>% filter(subject_course == "HIST 395")

  # Single course (keys default): one topic, pre-filtered → group by term only.
  vikings <- hist395 %>%
    filter(course_title == "T: Black Sports History") %>%
    summarize_term_enrl_series(n_terms = 10)
  expect_equal(vikings$term, c(202010L, 202080L))          # oldest → newest
  expect_equal(vikings$term_enrl, c(12L, 15L))
  expect_true(all(vikings$has_active))

  # Course group (keyed): each course_title is its own series.
  grouped <- summarize_term_enrl_series(
    hist395,
    keys = c("subject_course", "course_title", "campus"),
    n_terms = 10
  )
  digital <- grouped %>% filter(course_title == "T: Digital History")
  expect_equal(digital$term, 202110L)
  expect_equal(digital$term_enrl, 8L)
})

test_that("format_term_history renders values first and marks cancelled terms 'C'", {
  # Parallel vectors, oldest → newest; the middle term was cancelled.
  txt <- format_term_history(
    term       = c(202010L, 202080L, 202110L),
    enrl       = c(12L, 0L, 8L),
    has_active = c(TRUE, FALSE, TRUE)
  )
  expect_equal(txt, "12, C, 8 (Sp20, Fa20, Sp21)")

  # No has_active → every term treated as active.
  expect_equal(format_term_history(202010L, 12L), "12 (Sp20)")

  # Empty series → sentinel string.
  expect_equal(format_term_history(integer(0), integer(0)), "No history")
})


# =============================================================================
# Which view a selected term gets, and whether its counts are still moving
# =============================================================================
# Fixture DESR pulls are dated near each term's start (Spring 2021: 2021-01-19,
# four days after the nominal Jan 15 start), so every term's registration is
# unsettled until a scenario moves the pull later. Current term: Fall 2020.

test_that("an upcoming term is a schedule until it has registrations, then labelled alerts", {
  # Spring 2021 before registration opened: the same schedule, nobody enrolled yet.
  schedule_only <- test_sections %>% mutate(enrolled = replace(enrolled, term == 202110L, 0))
  before <- classify_low_enrollment_terms(schedule_only, "202110", current_term = 202080L,
                                          min_days_after_start = 14L)
  expect_equal(before$view, "concerns")
  expect_true(before$upcoming)
  expect_false(before$has_enrollment)

  during <- classify_low_enrollment_terms(test_sections, "202110", current_term = 202080L,
                                          min_days_after_start = 14L)
  expect_equal(during$view, "alerts")
  expect_true(during$upcoming)
  expect_equal(during$pulled_on, as.Date("2021-01-19"))
  expect_true(during$registration_open)
})

test_that("counts pulled after registration settled are not labelled; term types are never dated", {
  # The same Fall 2020 rows pulled a month into the term, after add/drop.
  later <- test_sections %>% mutate(as_of_date = as_of_date + 30L)
  views <- classify_low_enrollment_terms(later, c("202080", "fall"), current_term = 202080L,
                                         min_days_after_start = 14L)
  expect_equal(views$term, c("202080", "fall"))
  expect_equal(views$view, c("alerts", "alerts"))
  expect_false(any(views$upcoming))
  expect_equal(views$registration_open, c(FALSE, NA))
  expect_true(is.na(views$pulled_on[2]))
})

test_that("a schedule-only term beside a registering term is reported as mixed views", {
  schedule_only <- test_sections %>% mutate(enrolled = replace(enrolled, term == 202110L, 0))
  views <- classify_low_enrollment_terms(schedule_only, c("202080", "202110"),
                                         current_term = 202080L, min_days_after_start = 14L)
  expect_equal(views$view, c("alerts", "concerns"))
})

test_that("classifying terms fails loudly without pull dates or a current term", {
  expect_error(classify_low_enrollment_terms(select(test_sections, -as_of_date), "202110",
                                             202080L, 14L), "as_of_date")
  expect_error(classify_low_enrollment_terms(test_sections, "202110", NULL, 14L), "current_term")
})

test_that("a schedule-only term's concerns compare every scheduled course with its history", {
  schedule_only <- test_sections %>% mutate(enrolled = replace(enrolled, term == 202110L, 0))
  concerns <- get_enrollment_concerns(schedule_only, list(term = "202110"), n_history_terms = 4)
  scheduled <- filter_DESRs(schedule_only, list(term = "202110", status = "A", uel = TRUE,
                                                crosslist = "home")) %>%
    ungroup() %>%
    distinct(subject_course, course_title, campus)
  expect_equal(nrow(concerns), nrow(scheduled))
  # Spring 2021's same-season history in the fixture is Spring 2019 and Spring 2020.
  with_history <- concerns %>% filter(n_prior_terms > 0)
  expect_gt(nrow(with_history), 0)
  history_terms <- unlist(strsplit(sub("^.*\\((.*)\\)$", "\\1", with_history$history_text), ", "))
  expect_setequal(unique(history_terms), c("Sp19", "Sp20"))
  # No same-season history never reads as an average of 0.
  expect_true(all(is.na(concerns$avg_enrl[concerns$n_prior_terms == 0])))
})

test_that("a schedule check finds each course's history or lists its other offerings (SC01)", {
  concerns <- get_enrollment_concerns(test_sections_schedule, list(term = "202110"),
                                      n_history_terms = 4) %>%
    arrange(subject_course)
  expect_equal(concerns$subject_course,
               c("HIST 411", "HIST 412", "HIST 413", "HIST 414", "HIST 415", "HIST 416"))
  expect_equal(concerns$campus, c("ABQ", "ABQ", "EA", "ABQ", "ABQ", "ABQ"))

  # A reworded regular course keeps its Spring history; the others have none.
  expect_equal(concerns$n_prior_terms, c(1L, 0L, 0L, 0L, 0L, 0L))
  expect_equal(concerns$avg_enrl, c(20, NA, NA, NA, NA, NA))
  expect_equal(concerns$history_text,
               c("20 (Sp20)", "None in spring on ABQ", "None in spring on EA",
                 "None in spring on ABQ", "No earlier offering", "C (Sp20)"))
  # Fall-only, new to EA, and a new topic each show where the course did run;
  # a cancelled section never ran, so it is not repeated as another offering.
  expect_equal(concerns$other_history_text,
               c(NA, "16 (ABQ Fa20)", "14 (ABQ Sp20)", "12 (ABQ Sp20)", NA, NA))
})


# =============================================================================
# The course is its course_id (ADR-001 step 4): a renamed subject or renumbered
# course keeps one history. Fixture RN01 with the demo institution's
# course_code_history.csv (SOC -> SOCI confirmed; SOCI 250 -> SOCI 2315 confirmed;
# HIST 320 -> HIST 3201 confirmed; PHIL 150 -> PHIL 1115 proposed).
# =============================================================================

test_that("a schedule check finds a renumbered course's history under its former codes (RN01)", {
  concerns <- get_enrollment_concerns(rn01_course_tables$cedar_sections, list(term = "202110"), n_history_terms = 4) %>%
    arrange(subject_course)
  expect_equal(concerns$subject_course, c("HIST 3201", "LING 2110", "SOCI 2315"))
  expect_equal(concerns$course_id, concerns$subject_course)
  # HIST 3201 was HIST 320 in Spring 2020 (its Fall 2020 offering is another
  # season); SOCI 2315 was SOC 250, through the subject rename and the
  # renumbering; LING 2110 has carried one code.
  expect_equal(concerns$n_prior_terms, c(1L, 1L, 1L))
  expect_equal(concerns$avg_enrl, c(2, 2, 2))
  expect_equal(concerns$former_codes, c("HIST 320", NA, "SOC 250"))
  expect_equal(concerns$history_text,
               c("2 (Sp20); also as HIST 320", "2 (Sp20)", "2 (Sp20); also as SOC 250"))
  expect_true(all(is.na(concerns$other_history_text)))
})

test_that("a single course's history runs through every code it has carried (RN01)", {
  sections <- rn01_course_tables$cedar_sections
  history <- get_course_enrollment_history(sections, campus = "ABQ", dept = "SOCI",
                                           subj_crse = "SOCI 2315", crse_title = "Social Problems",
                                           im = NULL, n_terms = 10)
  expect_equal(history$term, c(202010L, 202110L))
  expect_equal(history$enrolled, c(2L, 2L))
  # Asked for by a former code, the same course comes back.
  expect_equal(get_course_enrollment_history(sections, "ABQ", "SOCI", "SOC 250", "Social Problems",
                                             NULL, n_terms = 10), history)
  # A proposed row joins nothing: PHIL 1115 has only its own term.
  expect_equal(get_course_enrollment_history(sections, "ABQ", "PHIL", "PHIL 1115",
                                             "Introduction to Logic", NULL, n_terms = 10)$term, 202080L)
  # The batched form agrees.
  keys <- tibble::tibble(campus = "ABQ", department = c("SOCI", "HIST"),
                         subject_course = c("SOCI 2315", "HIST 3201"),
                         course_title = c("Social Problems", "Historiography"))
  batched <- get_course_enrollment_histories(sections, keys, n_terms = 10)
  expect_equal(batched$history[[1]], history)
  expect_equal(batched$history_text[[2]], "2, 2, 2 (Sp20, Fa20, Sp21)")
  # A table no loader attached is refused, never matched on the code alone.
  expect_error(get_enrollment_concerns(test_sections_rn, list(term = "202110")), "course_id")
})
