# Tests for R/branches/credit-timeline.R
#
# The branch exists because the cumulative credit columns on cedar_programs are
# a snapshot of the pull date replicated onto every historical row. Read the
# field reliability contract in AGENTS.md, then the CT01 block in
# fixtures/designed_test_data.R — every number below is stated there.

context("Per-Term Credit Position")


test_that("timeline gives credits entering the term, not after it", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)
  a <- dplyr::filter(tl, student_id == "CT_A") %>% dplyr::arrange(term)

  # Transfer block 30, then 12 credits a term. Entering the first term the
  # student has only their transfer credit — the term's own load must not be
  # counted toward the position it is being placed at.
  expect_equal(a$total_credits_entering, c(30, 42, 54, 66))
  expect_equal(a$total_credits_after,    c(42, 54, 66, 78))
})

test_that("the transfer block is recovered from the frozen pair", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)
  # overall(78) - inst(48) = 30. Both columns are frozen, but their difference
  # is taken at one instant and so survives the freeze.
  expect_equal(unique(tl$transfer_credits[tl$student_id == "CT_A"]), 30)
  expect_equal(unique(tl$transfer_credits[tl$student_id == "CT_B"]), 30)
})

test_that("students with no program record get a UNM-only timeline, not an error", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)
  c3 <- dplyr::filter(tl, student_id == "CT_C")

  expect_equal(unique(c3$transfer_credits), 0)
  expect_equal(c3$total_credits_entering, c3$unm_credits_entering)
})

test_that("programs = NULL yields an honest UNM-only timeline", {
  tl <- build_credit_timeline(cedar_student_terms_ct, programs = NULL)
  expect_true(all(tl$transfer_credits == 0))
  expect_equal(tl$total_credits_entering, tl$unm_credits_entering)
})

test_that("timeline_valid marks students whose history predates the data", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)

  # CT_B's first term IS the first term in the data, so their running total
  # starts mid-career at zero and every position is understated. The table
  # says so on every one of their rows.
  expect_false(unique(tl$timeline_valid[tl$student_id == "CT_B"]))
  expect_true(all(tl$timeline_valid[tl$student_id == "CT_A"]))
})

test_that("a term-filtered slice of the table keeps the flag the builder set", {
  # The trap the old class-list series had: slicing away CT_B's 202010 row made
  # their history look like it started at 202080, and a guard re-derived from
  # the slice marked them valid. The flag now travels on the row, set over the
  # whole data at build time, so the slice cannot change the answer.
  slice <- dplyr::filter(cedar_student_terms_ct, term >= 202080L)
  tl <- build_credit_timeline(slice, cedar_programs_ct)
  expect_false(any(tl$timeline_valid[tl$student_id == "CT_B"]))
  expect_true(all(tl$timeline_valid[tl$student_id == "CT_A"]))
})

test_that("an NA flag on the table is invalid, never valid", {
  # Unknown is not the same as fine — fail closed, as the builder does.
  na_flag <- cedar_student_terms_ct %>%
    dplyr::mutate(timeline_valid = dplyr::if_else(student_id == "CT_C", NA, timeline_valid))
  tl <- build_credit_timeline(na_flag, cedar_programs_ct)
  expect_false(any(tl$timeline_valid[tl$student_id == "CT_C"]))
  expect_false(anyNA(tl$timeline_valid))
})

test_that("the running total is read from the table, never recomputed from a slice", {
  # CT_A's 202180 row says 24 entering; dropping their earlier rows must not
  # restart the total at zero.
  slice <- dplyr::filter(cedar_student_terms_ct, term >= 202180L)
  tl <- build_credit_timeline(slice, cedar_programs_ct)
  a <- dplyr::filter(tl, student_id == "CT_A") %>% dplyr::arrange(term)
  expect_equal(a$unm_credits_entering, c(24, 36))
  expect_equal(a$total_credits_entering, c(54, 66))
})

test_that("the position actually moves across a student's terms", {
  # The single property the frozen columns fail: within one student, the value
  # must change from term to term or it is not a timeline.
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)
  moved <- tl %>% dplyr::group_by(student_id) %>%
    dplyr::summarize(n_vals = dplyr::n_distinct(total_credits_entering),
                     n_terms = dplyr::n(), .groups = "drop") %>%
    dplyr::filter(n_terms > 1)
  expect_true(all(moved$n_vals == moved$n_terms))
})

test_that("student_ids restricts the timeline", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct,
                              opt = list(student_ids = "CT_A"))
  expect_equal(unique(tl$student_id), "CT_A")
})

test_that("an empty student filter returns a typed empty frame", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct,
                              opt = list(student_ids = "NOBODY"))
  expect_equal(nrow(tl), 0)
  expect_true(is.character(tl$student_id))
  expect_true(is.numeric(tl$total_credits_entering))
})

test_that("a malformed student_terms table fails loudly", {
  expect_error(
    build_credit_timeline(dplyr::select(cedar_student_terms_ct,
                                        -cumulative_attempted_unm_credits)),
    "missing required column"
  )
  # The flag is read, not derived, so a table without it is not usable either.
  expect_error(
    build_credit_timeline(dplyr::select(cedar_student_terms_ct, -timeline_valid)),
    "missing required column"
  )
})

test_that("a programs table without the credit pair fails loudly", {
  expect_error(
    build_credit_timeline(cedar_student_terms_ct,
                          dplyr::select(cedar_programs_ct, student_id, term)),
    "to recover transfer credit"
  )
})


test_that("the earned position counts credits completed here and the earned block, beside the attempted", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct, opt = list(earned = TRUE))
  a <- dplyr::filter(tl, student_id == "CT_A") %>% dplyr::arrange(term)
  # Earned block overall(70) - inst(45) = 25; then 12, 12, 9 (a failed course), 12 completed.
  expect_equal(a$transfer_earned, rep(25, 4))
  expect_equal(a$unm_earned_entering, c(0, 12, 24, 33))
  expect_equal(a$total_earned_entering, c(25, 37, 49, 58))
  expect_equal(a$total_earned_after, c(37, 49, 58, 70))
  # The attempted position is the same as without the option.
  expect_equal(a$total_credits_entering, c(30, 42, 54, 66))
  c_rows <- dplyr::filter(tl, student_id == "CT_C") %>% dplyr::arrange(term)
  expect_equal(c_rows$total_earned_entering, c(0, 9))
  expect_equal(c_rows$unm_earned_after, c(9, 15))
  expect_false(any(c_rows$transfer_earned_known))
  expect_equal(names(tl)[ncol(tl)], "timeline_valid")
})

test_that("a student with no earned pair on record has an unknown earned block, whatever the attempted one", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct, opt = list(earned = TRUE))
  b <- dplyr::filter(tl, student_id == "CT_B")
  expect_true(all(b$transfer_credits_known))
  expect_false(any(b$transfer_earned_known))
  expect_equal(b$transfer_earned, c(0, 0))
})

test_that("without the option the timeline is the attempted one alone, as its callers read it", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)
  expect_identical(names(tl), c("student_id", "term", "unm_credits_entering", "unm_credits_after",
                                "transfer_credits", "transfer_credits_known", "total_credits_entering",
                                "total_credits_after", "timeline_valid"))
  # The earned columns are not needed then: a caller's frame without them still reads.
  plain <- build_credit_timeline(dplyr::select(cedar_student_terms_ct, -completed_unm_credits, -cumulative_completed_unm_credits),
                                 dplyr::select(cedar_programs_ct, -inst_credits_earned, -overall_credits_earned))
  expect_identical(plain, tl)
  empty <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct, opt = list(student_ids = "NOBODY", earned = TRUE))
  expect_equal(nrow(empty), 0)
  expect_true(is.numeric(empty$total_earned_entering))
})

test_that("the earned position stops without the columns it reads", {
  expect_error(
    build_credit_timeline(dplyr::select(cedar_student_terms_ct, -cumulative_completed_unm_credits), cedar_programs_ct,
                          opt = list(earned = TRUE)),
    "missing required column")
  expect_error(
    build_credit_timeline(cedar_student_terms_ct, dplyr::select(cedar_programs_ct, -overall_credits_earned),
                          opt = list(earned = TRUE)),
    "overall_credits_earned")
})


# =============================================================================
# attach_credit_position()
# =============================================================================

test_that("attach_credit_position joins the entering position onto events", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)
  events <- tibble::tibble(student_id = c("CT_A", "CT_A"),
                           change_term = c(202110L, 202210L))
  out <- attach_credit_position(events, tl, term_col = "change_term")

  expect_equal(out$credits_entering, c(42, 66))
  expect_true(all(out$timeline_valid))
})

test_that("attach_credit_position can use the UNM-only basis", {
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)
  events <- tibble::tibble(student_id = "CT_A", term = 202110L)
  out <- attach_credit_position(events, tl, basis = "unm")

  expect_equal(out$credits_entering, 12)   # 42 total minus the 30 transfer block
})

test_that("an event in a term the student has no row for keeps the row with NA", {
  # Dropping it would silently shrink the event count; the change still happened.
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct)
  events <- tibble::tibble(student_id = "CT_A", term = 202480L)
  out <- attach_credit_position(events, tl)

  expect_equal(nrow(out), 1)
  expect_true(is.na(out$credits_entering))
})


# =============================================================================
# get_course_timing() credit axes now route through the timeline
# =============================================================================
#
# Regression guard for the migration: inst_credit_band and overall_credit_band
# used to read cedar_programs' frozen cumulative columns directly. If either
# ever falls back to them the position stops moving across a student's terms,
# which is precisely what these assert against.

test_that("inst_credit_band places a course by UNM credits entering the term", {
  timing <- suppressMessages(get_course_timing(
    ct_students, ct_population,
    opt = list(x_axis = "inst_credit_band", min_n = 1L, campus = "ABQ",
               group_campus = FALSE),
    student_terms = cedar_student_terms_ct
  ))
  # UNM entering: 0, 12, 24, 36 -> all band 1 (0-30) except the last (31-60).
  expect_setequal(timing$relative_term, c(1L, 2L))
})

test_that("overall_credit_band adds the transfer block and shifts the bands", {
  timing <- suppressMessages(get_course_timing(
    ct_students, ct_population, programs = cedar_programs_ct,
    opt = list(x_axis = "overall_credit_band", min_n = 1L, campus = "ABQ",
               group_campus = FALSE),
    student_terms = cedar_student_terms_ct
  ))
  # Total entering: 30, 42, 54, 66 -> bands 1, 2, 2, 3. The same student sits a
  # band higher than on the UNM axis, which is the whole point of the transfer
  # block; a frozen source would have put every term in one band.
  expect_setequal(timing$relative_term, c(1L, 2L, 3L))
})

test_that("credit axes refuse to run without student_terms", {
  expect_error(
    suppressMessages(get_course_timing(
      ct_students, ct_population, programs = cedar_programs_ct,
      opt = list(x_axis = "inst_credit_band", min_n = 1L, campus = "ABQ"))),
    "require cedar_student_terms"
  )
})

test_that("overall_credit_band refuses to run without programs", {
  # Without programs there is no transfer block, and silently returning the
  # UNM-only axis under the transfer-inclusive name would be the wrong number
  # under the right label.
  expect_error(
    suppressMessages(get_course_timing(
      ct_students, ct_population,
      opt = list(x_axis = "overall_credit_band", min_n = 1L, campus = "ABQ"),
      student_terms = cedar_student_terms_ct)),
    "recover the transfer block"
  )
})

test_that("the credit position moves across a student's terms on both axes", {
  # The single property the frozen columns failed.
  for (ax in c("inst_credit_band", "overall_credit_band")) {
    timing <- suppressMessages(get_course_timing(
      ct_students, ct_population, programs = cedar_programs_ct,
      opt = list(x_axis = ax, min_n = 1L, campus = "ABQ", group_campus = FALSE),
      student_terms = cedar_student_terms_ct))
    expect_gt(dplyr::n_distinct(timing$relative_term), 1)
  }
})

test_that("credit brought from elsewhere: the earned pair's gap, a row only where it is on record", {
  # CS01: C-A brought 60 and C-K 100; DC01's graduates have no program record.
  b <- credit_brought_from_elsewhere(cs01$programs, c("C-K", "C-A", "C-A", "D-A"), "UG")
  expect_equal(b$student_id, c("C-A", "C-K"))
  expect_equal(b$brought, c(60, 100))
  expect_error(credit_brought_from_elsewhere(NULL, "C-A", "UG"), "programs is required")
})

test_that("CT01: the pair is read at one level, so later graduate pulls do not outvote it (ISSUES I125)", {
  # CT_D: one undergraduate pull with 60 brought, two graduate pulls whose
  # own pairs are equal.
  expect_equal(credit_brought_from_elsewhere(cedar_programs_ct, "CT_D", "UG")$brought, 60)
  expect_equal(credit_brought_from_elsewhere(cedar_programs_ct, "CT_D", "GR")$brought, 0)
  tl <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct, opt = list(earned = TRUE))
  d <- dplyr::filter(tl, student_id == "CT_D")
  expect_equal(c(unique(d$transfer_credits), unique(d$transfer_earned)), c(60, 60))
  expect_equal(d$total_earned_entering, c(60, 72))
  # Read at another level, the undergraduate pull is not that level's.
  gr <- build_credit_timeline(cedar_student_terms_ct, cedar_programs_ct, opt = list(student_level = "GR"))
  expect_equal(unique(gr$transfer_credits[gr$student_id == "CT_D"]), 0)
  expect_false(any(gr$transfer_credits_known[gr$student_id == "CT_A"]))
  # A level the institution's file does not name stops the read.
  odd <- dplyr::mutate(cedar_programs_ct, student_level = dplyr::if_else(student_id == "CT_A", "Postdoc", student_level))
  expect_error(build_credit_timeline(cedar_student_terms_ct, odd), "does not name: Postdoc")
  expect_error(credit_brought_from_elsewhere(cedar_programs_ct, "CT_D", "Undergraduate"), "one level code")
})
