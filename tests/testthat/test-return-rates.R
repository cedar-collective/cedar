# RR01 (fixtures/scenario_tables.R): four falls of ABQ freshmen, EA
# sophomores, graduating seniors and graduate students, and a Fall 2024 whose
# return is not yet observable. rr01$dashboard is the page's payload over it
# (minimum 5 a rate; courses with 10 takers and 5 DFW).

test_that("RR01: a degree that term and an unsettled next term stay out of the rate, counted", {
  r <- get_return_rates(rr01$student_terms, list(term_type = "fall", student_level = "UG", data_edges = rr01_edges))$rates
  expect_equal(r$term, c(202080L, 202180L, 202280L, 202380L, 202480L))
  expect_equal(r$n_enrolled, c(62L, 62L, 62L, 62L, 10L))
  expect_equal(r$n_graduated, c(2L, 2L, 2L, 2L, 0L))
  expect_equal(r$n_unobservable, c(0L, 0L, 0L, 0L, 10L))
  expect_equal(r$n_observable, c(60L, 60L, 60L, 60L, 0L))
  expect_equal(r$n_returned, c(43L, 45L, 47L, 49L, 0L))
  expect_equal(r$return_pct, c(100 * c(43, 45, 47, 49) / 60, NA))
})

test_that("RR01: the level scope keeps graduate students out, and every level reads them", {
  all_levels <- get_return_rates(rr01$student_terms, list(term_type = "fall", data_edges = rr01_edges))$rates
  expect_equal(all_levels$n_observable[1:4], rep(65L, 4))
  expect_equal(all_levels$n_returned[1:4], c(48L, 50L, 52L, 54L))
})

test_that("RR01: each home campus is its own row, and a small one gets no rate", {
  r <- get_return_rates(rr01$student_terms, c(list(term_type = "fall", student_level = "UG", data_edges = rr01_edges), list(group_cols = "student_campus", min_n = 25L)))$rates
  fall20 <- r[r$term == 202080L, ]
  expect_equal(fall20$student_campus, c("ABQ", "EA"))
  expect_equal(fall20$n_observable, c(40L, 20L))
  expect_equal(fall20$n_returned, c(28L, 15L))
  expect_equal(fall20$return_pct, c(70, NA))
})

test_that("RR01: by classification, a first term is its own group, never blank (ISSUES D4)", {
  # Mark the ABQ freshmen's terms as their first, as the student-term table
  # does for a student whose record says they arrived that term.
  first <- rr01$student_terms$student_classification %in% "Freshman, 1st Yr, 1st Sem"
  st <- dplyr::mutate(rr01$student_terms,
                      classification_source = dplyr::if_else(first, "first_term_first_time", "previous_term"),
                      student_classification = dplyr::if_else(first, NA_character_, student_classification))
  r <- get_return_rates(st, c(list(term_type = "fall", student_level = "UG", data_edges = rr01_edges),
                              list(group_cols = "student_classification")))$rates
  fall20 <- r[r$term == 202080L, ]
  expect_true(CLASSIFICATION_FIRST_TERM %in% fall20$student_classification)
  expect_false(anyNA(r$student_classification))
  expect_equal(sum(fall20$n_observable), 60L)
})

test_that("RR01: the DFW sign is unknown without a posted grade and past the graded edge", {
  r <- get_return_rates(rr01$student_terms, c(list(term_type = "fall", student_level = "UG", data_edges = rr01_edges), list(group_cols = "dfw")))$rates
  fall22 <- r[r$term == 202280L, ]
  expect_equal(fall22$dfw, c(FALSE, TRUE, NA))
  expect_equal(fall22$n_observable, c(52L, 7L, 1L))
  expect_equal(fall22$n_returned, c(45L, 2L, 0L))
  # Fall 2023 is past the graded edge (Fall 2022): every student-term unknown.
  fall23 <- r[r$term == 202380L, ]
  expect_equal(nrow(fall23), 1L)
  expect_true(is.na(fall23$dfw))
  expect_equal(fall23$n_observable, 60L)
})

test_that("RR01: a late withdrawal is any course dropped after census", {
  r <- get_return_rates(rr01$student_terms, c(list(term_type = "fall", student_level = "UG", data_edges = rr01_edges), list(group_cols = "late_withdrawal")))$rates
  fall23 <- r[r$term == 202380L, ]
  expect_equal(fall23$late_withdrawal, c(FALSE, TRUE))
  expect_equal(fall23$n_observable, c(54L, 6L))
  expect_equal(fall23$n_returned, c(49L, 0L))
})

test_that("RR01: passed none, a light load and a low GPA coming in are each known, held or unknown", {
  opt <- list(term_type = "fall", student_level = "UG", data_edges = rr01_edges)
  one <- function(sign, term) {
    r <- get_return_rates(rr01$student_terms, c(opt, list(group_cols = sign)))$rates
    r[r$term == term, c(sign, "n_observable", "n_returned")]
  }
  # Fall 2022: A36..A40 completed no credit (A38 by withdrawing from every
  # course, so no grade is awaited and the sign is known); none came back.
  none <- one("passed_none", 202280L)
  expect_equal(none$passed_none, c(FALSE, TRUE))
  expect_equal(none$n_observable, c(55L, 5L))
  expect_equal(none$n_returned, c(47L, 0L))
  # Past the graded edge the sign is unknown for everyone.
  expect_true(is.na(one("passed_none", 202380L)$passed_none))
  # Fall 2023: A33..A40 finished in under the full-time load; A33 and A34 came back.
  light <- one("light_load", 202380L)
  expect_equal(light$light_load, c(FALSE, TRUE))
  expect_equal(light$n_observable, c(52L, 8L))
  expect_equal(light$n_returned, c(47L, 2L))
  # Six entered under a 2.0; A01 (record began before the class lists) and A02
  # (no earlier graded hours) are unknown, never "not low".
  gpa <- one("low_gpa", 202380L)
  expect_equal(gpa$low_gpa, c(FALSE, TRUE, NA))
  expect_equal(gpa$n_observable, c(52L, 6L, 2L))
  expect_equal(gpa$n_returned, c(43L, 4L, 2L))

  # A course still registered with no grade posted leaves passed-none unknown:
  # A38 carrying 9 ungraded credits beside the 3 withdrawn, in place of none.
  awaiting <- dplyr::mutate(rr01$student_terms,
                            attempted_unm_credits = ifelse(grepl("^RR01-A38-", student_id), 12, attempted_unm_credits))
  r <- get_return_rates(awaiting, c(opt, list(group_cols = "passed_none")))$rates
  fall22 <- r[r$term == 202280L, ]
  expect_equal(fall22$passed_none, c(FALSE, TRUE, NA))
  expect_equal(fall22$n_observable, c(55L, 4L, 1L))
})

test_that("RR01: At a Glance's first line is every student together, its one figure the latest term's rate", {
  testthat::local_edition(3)
  p <- rr01$dashboard
  rows <- prepare_return_plot_data(p)
  expect_equal(levels(rows$line), RETENTION_EVERYONE_LINE)
  expect_equal(rows$term, c(202080L, 202180L, 202280L, 202380L))
  expect_equal(rows$k, c(43L, 45L, 47L, 49L))
  expect_equal(rows$n, rep(60L, 4))
  expect_equal(rows$pct, 100 * c(43, 45, 47, 49) / 60)
  # It is the line drawn, not one others are set against: it takes a colour and a card.
  expect_false(any(rows$everyone))

  took <- retention_return_takeaway(p)
  expect_equal(c(took$term, took$value), c(202380, 100 * 49 / 60))
  expect_identical(took$parts$series, 1L)

  # The fold's terms, newest first. Those who did not come back and those who
  # did are the students Warning Signs Among Those Who Left reads, in the
  # terms with posted grades (Fall 2023 has a return rate and no grades yet).
  terms <- retention_return_table(p)
  expect_equal(terms$term, c(202380L, 202280L, 202180L, 202080L))
  expect_equal(terms$n_left, c(11L, 13L, 15L, 17L))
  reach <- retention_sign_reach_table(p)
  expect_equal(reach$term, c(202280L, 202180L, 202080L))
  expect_equal(terms$n_left[match(reach$term, terms$term)], reach$left_n)
  expect_equal(terms$k[match(reach$term, terms$term)], reach$back_n)

  # A term with too few students for a rate is no point on the line.
  thin <- p
  thin$series$return_pct[thin$series$term == 202180L] <- NA_real_
  expect_equal(prepare_return_plot_data(thin)$term, c(202080L, 202280L, 202380L))
  thin$series$return_pct <- NA_real_
  expect_error(prepare_return_plot_data(thin), "no term has a return rate")
  expect_error(prepare_return_plot_data(list(series = p$series["term"])), "lacks n_observable, n_returned, return_pct")

  expect_snapshot({
    writeLines(gsub("<br>", "\n  ", rows$hover[rows$term == 202380L], fixed = TRUE))
    str(took[c("figure", "unit", "reading")])
    as.data.frame(took$parts)
  })
})

test_that("RR01: the dashboard counts each student's signs, three or more as one group, in graded terms only", {
  counts <- rr01$dashboard$sign_counts
  # Fall 2023 is past the graded edge: two signs unknown for everyone, so no count.
  expect_equal(unique(counts$term), c(202080L, 202180L, 202280L))
  fall22 <- counts[counts$term == 202280L, ]
  expect_equal(fall22$label, RETENTION_SIGN_COUNTS)
  expect_equal(fall22$n_observable, c(48L, 2L, 4L, 6L))
  expect_equal(fall22$n_returned, c(43L, 2L, 2L, 0L))
  # A rate needs 5 students: the one- and two-sign groups have none.
  expect_equal(fall22$return_pct, c(100 * 43 / 48, NA, NA, 0))
  expect_equal(fall22$n_left, c(5L, 0L, 2L, 6L))
  expect_equal(fall22$left_share_pct, 100 * c(5, 0, 2, 6) / 13)
  # Each count's students over the falls: the same 60 every fall.
  expect_equal(as.integer(tapply(counts$n_observable, counts$term, sum)), c(60L, 60L, 60L))
  expect_equal(rr01$dashboard$sign_count_trend$n_signs, 0:3)

  latest <- rr01$dashboard$signs_latest
  expect_setequal(latest$sign, names(RETENTION_SIGNS))
  none <- latest[latest$sign == "passed_none", ]
  expect_equal(none$term, 202280L)
  expect_equal(none$share_of_nonreturners_pct, 100 * 5 / 13)
  gpa <- latest[latest$sign == "low_gpa", ]
  expect_equal(c(gpa$term, gpa$n_with, gpa$returned_with, gpa$n_without, gpa$returned_without),
               c(202380L, 6L, 4L, 52L, 43L))
  expect_equal(gpa$share_of_nonreturners_pct, 100 * 2 / 11)
})

test_that("RR01: the signs' charts draw a line a count, three lines a sign, and each line's latest figure", {
  p <- rr01$dashboard
  counted <- prepare_sign_count_plot_data(p)
  expect_equal(levels(counted$line), RETENTION_SIGN_COUNTS)
  expect_false(any(counted$everyone))
  latest <- rate_lines_latest(counted)
  # The one- and two-sign groups never reach a rate in Fall 2022; one sign
  # does not in any fall, so it has no figure, and two signs never does either.
  expect_equal(latest$line, c("No sign", "Three or more"))
  expect_equal(latest$term, c(202280L, 202280L))
  expect_equal(latest$value, c(100 * 43 / 48, 0))
  expect_equal(latest$first_term, c(202080L, 202080L))
  # A card is keyed to its line's colour: the first and the fourth drawn.
  expect_equal(latest$series, c(1L, 4L))
  expect_equal(c(latest$k[[1]], latest$n[[1]]), c(43L, 48L))

  one <- prepare_sign_plot_data(p, "light_load")
  expect_equal(levels(one$line), unname(RETENTION_SIGN_LINES))
  fall23 <- one[one$term == 202380L, ]
  expect_equal(fall23$pct, 100 * c(2 / 8, 47 / 52, 6 / 11))
  expect_equal(retention_sign_axis_range(p), c(0, 100))
  expect_error(prepare_sign_plot_data(p, "standing"), "sign must be one of")
})

test_that("RR01: each signs chart has one figure, the gap between two of its lines", {
  testthat::local_edition(3)
  p <- rr01$dashboard
  # The signs counted: three or more against none, in Fall 2022, the latest
  # fall both have a rate (0 of its students came back, against 43 of 48).
  counted <- retention_sign_count_takeaway(p)
  expect_equal(c(counted$term, counted$value), c(202280, 0 - 100 * 43 / 48))
  expect_identical(counted$parts$label, c("Three or more", "No sign"))
  # Each rate is keyed to its own line: the fourth drawn, then the first.
  expect_identical(counted$parts$series, c(4L, 1L))
  # One sign: its students against the students without it, in Fall 2023.
  one <- retention_sign_takeaway(p, "light_load")
  expect_equal(c(one$term, one$value), c(202380, 100 * (2 / 8 - 47 / 52)))
  expect_identical(one$parts$label, unname(RETENTION_SIGN_LINES[c("with", "without")]))
  expect_identical(one$parts$series, 1:2)
  expect_error(retention_sign_takeaway(p, "standing"), "sign must be one of")
  expect_snapshot({
    str(counted[c("figure", "unit", "reading")])
    as.data.frame(counted$parts)
    str(one[c("figure", "unit", "reading")])
    as.data.frame(one$parts)
  })
})

test_that("RR01: the share with a sign among those who left, beside the same share among those who came back", {
  testthat::local_edition(3)
  p <- rr01$dashboard
  # Fall 2020: 17 did not come back, 5 of them with no sign, 2 with one, 4
  # with two and 6 with three or more; the 43 who came back had none. Fall
  # 2021: 2 of the 45 who came back had one sign; Fall 2022: 2 of 47 had one
  # and 2 had two.
  reach <- prepare_sign_reach_plot_data(p)
  expect_equal(levels(reach$line), unname(RETENTION_SIGN_REACH_LINES))
  fall20 <- reach[reach$term == 202080L, ]
  expect_equal(fall20$n, c(17L, 43L))
  expect_equal(fall20$k, c(12L, 0L))
  expect_equal(fall20$pct, c(100 * 12 / 17, 0))
  # Two or more signs: the same students, a higher bar.
  two <- prepare_sign_reach_plot_data(p, "two")
  expect_equal(two$k[two$term == 202080L], c(10L, 0L))
  expect_equal(two$k[two$term == 202280L], c(8L, 2L))
  expect_error(prepare_sign_reach_plot_data(p, "three"), "counts students from")
  # The fold's table: a row a term, newest first, both sides and the gap.
  shown <- retention_sign_reach_table(p)
  expect_equal(shown$term, c(202280L, 202180L, 202080L))
  expect_equal(unlist(shown[1, c("left_n", "left_k", "back_n", "back_k")]),
               c(left_n = 13L, left_k = 8L, back_n = 47L, back_k = 4L))
  expect_equal(shown$gap, c(100 * 8 / 13 - 100 * 4 / 47, 100 * 10 / 15 - 100 * 2 / 45, 100 * 12 / 17))
  # Each gap's chance from its own term's counts (Fall 2020's returners had no
  # sign at all: a share of 0, not one withheld).
  chance <- rate_gap_chance(c(8L, 10L, 12L), c(13L, 15L, 17L), c(4L, 2L, 0L), c(47L, 45L, 43L))
  expect_equal(shown$chance, chance$chance)
  expect_identical(shown$beyond, chance$beyond)
  # The card is the gap in the latest term, with both shares under it.
  card <- retention_sign_reach_takeaway(p)
  expect_equal(c(card$term, card$value), c(202280, 100 * 8 / 13 - 100 * 4 / 47))
  expect_identical(card$parts$series, 1:2)
  # How far chance alone could move it, from that term's counts on each side.
  reach_chance <- rate_gap_chance(8L, 13L, 4L, 47L)
  expect_identical(c(card$figure, card$unit), c(fmt_points(100 * 8 / 13 - 100 * 4 / 47, unit = FALSE),
                                                sprintf("\u00b1 %.1f points", reach_chance$chance)))
  expect_null(card$chance)
  # A term with too few students on a side has no share there, and the card
  # moves to the latest term with both.
  few <- p
  few$meta$min_n <- 14L
  expect_equal(is.na(prepare_sign_reach_plot_data(few)$pct), c(FALSE, FALSE, TRUE, FALSE, FALSE, FALSE))
  expect_equal(retention_sign_reach_takeaway(few)$term, 202180)
  expect_snapshot({
    str(card[c("figure", "unit", "reading")])
    as.data.frame(card$parts)
    retention_sign_definition()
  })
})

test_that("get_return_rates() stops on an unknown group, a missing edge or a missing column", {
  st <- rr01$student_terms
  expect_error(get_return_rates(st, c(list(term_type = "fall", student_level = "UG", data_edges = rr01_edges), list(group_cols = "major"))), "group_cols")
  expect_error(get_return_rates(st, list(term_type = "fall")), "settled enrollment edge")
  expect_error(get_return_rates(st, list(group_cols = "dfw",
                                         data_edges = list(last_enrolled_complete = 202480L))), "last_graded")
  expect_error(get_return_rates(dplyr::select(st, -degree_awarded), list(term_type = "fall", student_level = "UG", data_edges = rr01_edges)), "degree_awarded")
})

test_that("RR01: the dashboard's signs compare with and without, and share the non-returners", {
  p <- rr01$dashboard
  expect_equal(p$series$term, c(202080L, 202180L, 202280L, 202380L))
  latest <- p$signs_latest
  lw <- latest[latest$sign == "late_withdrawal", ]
  expect_equal(lw$term, 202380L)
  expect_equal(c(lw$n_with, lw$returned_with, lw$n_without, lw$returned_without), c(6L, 0L, 54L, 49L))
  expect_equal(lw$share_of_nonreturners_pct, 100 * 6 / 11)
  # The DFW sign's latest known term is the graded edge's, Fall 2022.
  dfw <- latest[latest$sign == "dfw", ]
  expect_equal(dfw$term, 202280L)
  expect_equal(c(dfw$n_with, dfw$returned_with, dfw$n_without, dfw$returned_without), c(7L, 2L, 52L, 45L))
  expect_equal(dfw$share_of_nonreturners_pct, 100 * 5 / 12)
})

test_that("RR01: each college is its own series, and without the declarations there are no semesters", {
  g <- rr01$dashboard$groups
  expect_setequal(paste(g$dimension, g$group), c("college AS", "college EN"))
  expect_null(rr01$dashboard$stages)
  expect_equal(rr01$dashboard$meta$n_groups_past, 0L)
})

test_that("RR01: a college chosen reads its own students, and their return is read UNM-wide", {
  r <- get_return_rates(rr01$student_terms, list(term_type = "fall", student_level = "UG", college = "AS",
                                                 data_edges = rr01_edges, min_n = 5L))
  # Fall 2024's return cannot be read yet: 0 observable.
  read <- function(x) x$rates[x$rates$n_observable > 0L, ]
  expect_equal(read(r)$n_observable, rep(40L, 4))
  expect_equal(read(r)$n_returned, c(28L, 30L, 32L, 34L))
  expect_equal(r$meta$college, "AS")
  en <- get_return_rates(rr01$student_terms, list(term_type = "fall", student_level = "UG", college = "EN",
                                                  data_edges = rr01_edges, min_n = 5L))
  expect_equal(read(en)$n_returned, rep(15L, 4))
  # Both colleges are every undergraduate.
  both <- get_return_rates(rr01$student_terms, list(term_type = "fall", student_level = "UG", college = c("AS", "EN"),
                                                    data_edges = rr01_edges, min_n = 5L))
  expect_equal(read(both)$n_observable, rr01$dashboard$series$n_observable)
  expect_error(get_return_rates(dplyr::select(rr01$student_terms, -primary_college_code),
                                list(college = "AS", data_edges = rr01_edges)), "primary_college_code")
})

test_that("RR01: with a college chosen, the page reads its students beside UNM's line, its departments as groups", {
  testthat::local_edition(3)
  p <- rr01$college_dashboard
  name <- unname(college_code_names(test_dims)[["AS"]])
  expect_equal(p$meta$college_name, name)
  expect_equal(p$series$n_returned, c(28L, 30L, 32L, 34L))
  # UNM's own line is the page without a college.
  expect_equal(p$university, rr01$dashboard$series)
  # Its departments stand where the colleges were.
  g <- p$groups
  expect_setequal(paste(g$dimension, g$group), c("department ENGL", "department HIST"))
  expect_equal(g$returned[g$group == "ENGL"][[1]], c(14L, 15L, 16L, 17L))

  rows <- prepare_return_plot_data(p)
  expect_equal(levels(rows$line), c(name, RETENTION_UNIVERSITY_LINE))
  expect_equal(rows$everyone, rep(c(FALSE, TRUE), each = 4))
  expect_equal(rows$k[rows$everyone], c(43L, 45L, 47L, 49L))
  # The card is the gap from UNM's rate in the latest term, in points.
  took <- retention_return_takeaway(p)
  expect_equal(c(took$term, took$value), c(202380, 100 * 34 / 40 - 100 * 49 / 60))
  terms <- retention_return_table(p)
  expect_equal(terms$term, c(202380L, 202280L, 202180L, 202080L))
  expect_equal(terms$unm_pct, 100 * c(49, 47, 45, 43) / 60)
  expect_equal(terms$gap, terms$pct - terms$unm_pct)
  # The college's gap from UNM, and how far chance alone could move it.
  expect_equal(terms$chance, rate_gap_chance(terms$k, terms$n, c(49L, 47L, 45L, 43L), rep(60L, 4))$chance)
  expect_identical(c(took$figure, took$unit), c(fmt_points(took$value, unit = FALSE), sprintf("\u00b1 %.1f points", terms$chance[[1]])))
  expect_null(took$chance)
  expect_false(any(c("unm_pct", "gap", "chance") %in% names(retention_return_table(rr01$dashboard))))

  expect_error(build_retention_dashboard(rr01$student_terms, rr01$attempts, NULL, list(
    term_type = "fall", student_level = "UG", college = "AS", data_edges = rr01_edges)), "needs dims")
  expect_snapshot({
    writeLines(gsub("<br>", "\n  ", rows$hover[rows$term == 202380L], fixed = TRUE))
    str(took[c("figure", "unit", "reading")])
    as.data.frame(took$parts)
  })
})

test_that("RT02: a semester counts the regular terms since the latest arrival, enrolled or not", {
  s <- student_term_semesters(rt02$student_terms, rt02$programs)
  got <- stats::setNames(s$semester_here, paste(s$student_id, s$term))
  expect_equal(got[c("A 202080", "A 202110", "A 202180")], c(`A 202080` = 1L, `A 202110` = 2L, `A 202180` = 3L))
  # A summer start: the summer has no semester; the fall after is the 1st.
  expect_true(is.na(got[["B 202060"]]))
  expect_equal(got[c("B 202080", "B 202110")], c(`B 202080` = 1L, `B 202110` = 2L))
  # Away for a year and back: terms passed count.
  expect_equal(got[["C 202280"]], 5L)
  # Left and came back as a new transfer: the count starts again.
  expect_equal(s$entry_type[s$student_id == "D"], c("first_time", "transfer"))
  expect_equal(got[c("D 202110", "D 202280")], c(`D 202110` = 4L, `D 202280` = 1L))
  # No arrival on record, or a row before the arrival: no row.
  expect_false(any(c("E 202080", "G 202010") %in% names(got)))
  expect_equal(got[["G 202080"]], 1L)
  # Recorded both ways in one term: first-time.
  expect_equal(s$entry_type[s$student_id == "F"], "first_time")
  expect_equal(got[c("H 202110", "H 202180")], c(`H 202110` = 1L, `H 202180` = 2L))
  # An arrival counts only at its own level.
  expect_equal(got[["I 202180"]], 3L)
  expect_false("I 202480" %in% names(got))
  expect_equal(got[["J 202310"]], 2L)
  expect_equal(s$entry_type[s$student_id == "J"], "transfer")
  expect_error(student_term_semesters(dplyr::select(rt02$student_terms, -term), rt02$programs), "term")
  expect_error(student_term_semesters(rt02$student_terms, dplyr::select(rt02$programs, -student_level)), "student_level")
  expect_error(student_term_semesters(rt02$student_terms, dplyr::mutate(rt02$programs, student_level = "Postdoctoral")),
               "Postdoctoral")
})

test_that("RT02: a semester's earliest start is that many regular terms back, a fall's summer before it", {
  expect_equal(semester_earliest_arrival(c(202080L, 202110L, 202110L, 202180L, 202380L, 202280L), c(1L, 1L, 2L, 3L, 8L, 5L)),
               c(202060L, 202110L, 202060L, 202060L, 202010L, 202060L))
  # Every RT02 row's arrival is on or after its semester's earliest start.
  s <- student_term_semesters(rt02$student_terms, rt02$programs) %>% dplyr::filter(!is.na(semester_here))
  expect_true(all(s$arrived_term >= semester_earliest_arrival(s$term, s$semester_here)))
  expect_equal(retention_semester_label(1:2, 202110L), c("1st semester (spring start)", "2nd semester"))
  expect_equal(retention_semester_label(1:2, 202180L), c("1st semester", "2nd semester (spring start)"))
  expect_error(semester_earliest_arrival(202060L, 1L), "falls or springs")
  expect_error(semester_earliest_arrival(202080L, 0L), "semesters 1 or more")
})

test_that("RT01: each semester since arrival to the 8th is a line, each term read at min_n", {
  st <- rt01$dashboard$stages
  first <- st$series[st$series$entry_type == "first_time", ]
  # The 2nd semester never reaches min_n; the 7th is not read in the latest
  # fall; the 10th is after the last drawn.
  expect_equal(sort(unique(first$stage)), c(1L, 3L, 5L, 8L))
  # A fall's 8th semester started in a spring, and says so.
  expect_equal(unique(first$stage_label[first$stage == 8L]), "8th semester (spring start)")
  expect_equal(unique(first$stage_label[first$stage == 1L]), "1st semester")
  expect_equal(first$n_returned[first$stage == 8L], rep(5L, 4))
  expect_equal(st$arrivals_from, 201610L)
  expect_equal(first$return_pct[first$stage == 1L], c(70, 74, 78, 82))
  expect_equal(first$return_pct[first$stage == 5L], c(92, 86, 80, 74))
  ft <- st$trend[st$trend$entry_type == "first_time", ]
  expect_equal(stats::setNames(ft$direction, ft$stage),
               c(`1` = "rising", `3` = "steady", `5` = "falling", `8` = "steady"))
  expect_equal(st$n_past$n_past[st$n_past$entry_type == "first_time"], 1L)
  # Transfer students are their own lines.
  tr <- st$series[st$series$entry_type == "transfer", ]
  expect_equal(unique(tr$stage), 1L)
  expect_equal(tr$return_pct, rep(75, 4))
  # The overall series still counts every student, those with no start on record included.
  expect_equal(rt01$dashboard$series$n_observable, c(469L, 469L, 459L, 459L))
})

test_that("RT01: a semester's term is read only when the arrival records reach back to its earliest start", {
  st <- retention_stage_series(rt01$by_semester, 5L, 202380L, arrivals_from = 202160L)
  first <- st$series[st$series$entry_type == "first_time", ]
  # Records from Summer 2021: Fall 2020 reaches no semester; Fall 2021 the 1st
  # (its summer starters are recorded); the 3rd from Fall 2022, the 5th in
  # Fall 2023; the 8th never.
  expect_equal(first$term[first$stage == 1L], c(202180L, 202280L, 202380L))
  expect_equal(first$term[first$stage == 3L], c(202280L, 202380L))
  expect_equal(first$term[first$stage == 5L], 202380L)
  expect_false(8L %in% first$stage)
  # Fall 2020's 459, then Fall 2021's 3rd, 5th, 7th, 8th and 2nd (219), Fall
  # 2022's 5th and 8th (106), Fall 2023's 8th (6).
  expect_equal(st$unplaced$n_before_records, 790L)
  expect_equal(st$unplaced$n_beyond, 24L)
  expect_error(retention_stage_series(rt01$by_semester, 5L, 202380L, arrivals_from = Inf), "one term code")
  expect_error(retention_stage_series(dplyr::mutate(rt01$by_semester, term = dplyr::if_else(term == 202080L, 202110L, term)),
                                      5L, 202380L, 201610L), "one term type")
})

test_that("RT01: students with no start on record are counted apart, never dropped unsaid", {
  st <- rt01$dashboard$stages
  expect_equal(st$unplaced$n_no_start, 16L)
  expect_equal(st$unplaced$n_beyond, 24L)
  expect_equal(st$unplaced$n_before_records, 0L)
  # Every student is in a line, the 7th's and 2nd's left out (20 and 12),
  # after the 8th, or has no start.
  expect_equal(st$unplaced$n_no_start + st$unplaced$n_beyond + sum(st$series$n_observable) + 20L + 12L,
               sum(rt01$dashboard$series$n_observable))
  expect_error(retention_stage_series(rt01$dashboard$series, 5L, 202380L, 201610L), "entry_type")
  expect_error(plot_return_stages(rr01$dashboard, "first_time"), "no semester is read")
})

test_that("RT03: each college's semester lines are its own students', and every student together is unchanged", {
  cs <- rt03$dashboard$college_stages
  as <- cs$series[cs$series$college == "AS" & cs$series$entry_type == "first_time", ]
  expect_equal(sort(unique(as$stage)), c(1L, 3L, 8L))
  first <- as[as$stage == 1L, ]
  expect_equal(first$n_observable, rep(200L, 4))
  expect_equal(first$n_returned, c(140L, 148L, 156L, 164L))
  en <- cs$series[cs$series$college == "EN", ]
  expect_equal(unique(en$entry_type), "first_time")
  expect_equal(unique(en$stage), 5L)
  expect_equal(en$n_returned, c(92L, 86L, 80L, 74L))
  expect_equal(cs$trend$direction[cs$trend$college == "EN"], "falling")
  # Every student together reads as RT01 does.
  expect_equal(rt03$dashboard$stages$series, rt01$dashboard$stages$series)
  expect_error(retention_college_stages(rt01$by_semester, 5L, 202380L, 201610L), "primary_college_code")
})

test_that("RT01: each semester's line is named for its semester, with no trend word", {
  d <- rt01$dashboard
  for (entry in c("first_time", "transfer")) {
    sel <- retention_stage_entry(d$stages, entry)
    names <- vapply(plotly::plotly_build(plot_return_stages(d, entry))$x$data, function(t) t$name, character(1))
    expect_equal(names[[1]], "Every student together")
    # A line a semester, in order, each under its own label.
    expect_equal(names[-1], unique(dplyr::arrange(sel$series, stage)$stage_label))
  }
  # Another verdict is the same name: the legend follows the line, not its trend.
  falling <- d
  falling$stages$trend$direction <- "falling"
  expect_equal(vapply(plotly::plotly_build(plot_return_stages(falling, "first_time"))$x$data, function(t) t$name, character(1)),
               vapply(plotly::plotly_build(plot_return_stages(d, "first_time"))$x$data, function(t) t$name, character(1)))
})

test_that("RT01: the chart draws a semester a line, breaking it at a term not read", {
  # The 3rd semester not read in Fall 2021.
  p <- rt01$dashboard
  p$stages$series <- p$stages$series[!(p$stages$series$stage == 3L & p$stages$series$term == 202180L), ]
  traces <- plotly::plotly_build(plot_return_stages(p, "first_time"))$x$data
  # Each name less its verdict (the test above holds the verdicts).
  names <- sub(" \u00b7 .*$", "", vapply(traces, function(t) t$name, character(1)))
  expect_equal(names, c("Every student together", "1st semester", "3rd semester", "5th semester", "8th semester (spring start)"))
  third <- traces[[which(names == "3rd semester")]]
  # A missing point between Fall 2020 and Fall 2022: the line does not join them.
  x <- unname(as.character(unlist(third$x)))
  y <- unlist(lapply(third$y, function(v) if (is.null(v)) NA else v))
  expect_equal(x[!is.na(x)], c("Fall 2020", "Fall 2022", "Fall 2023"))
  expect_equal(is.na(y), c(FALSE, TRUE, FALSE, FALSE))
  expect_false(isTRUE(third$connectgaps))
  # A count narrower than the others in its line is not padded on hover.
  p$stages$series$n_returned[p$stages$series$stage == 1L & p$stages$series$term == 202080L] <- 9L
  first <- plotly::plotly_build(plot_return_stages(p, "first_time"))$x$data[[2]]
  expect_false(any(grepl("  ", unlist(first$hovertext))))
  p$series$n_returned[[1]] <- 9L
  overall <- plotly::plotly_build(plot_return_series(p))$x$data[[1]]
  expect_false(any(grepl("  ", unlist(overall$hovertext))))
  # One starting season at a time: a fall's odd semesters started in a fall,
  # its even ones in a spring, and the dotted line is drawn with either.
  season <- function(started) {
    sub(" \u00b7 .*$", "", vapply(plotly::plotly_build(plot_return_stages(rt01$dashboard, "first_time", started))$x$data,
                                  function(t) t$name, character(1)))
  }
  expect_equal(season("fall"), c("Every student together", "1st semester", "3rd semester", "5th semester"))
  expect_equal(season("spring"), c("Every student together", "8th semester (spring start)"))
  fall_only <- retention_stage_entry(rt01$dashboard$stages, "first_time", "fall")
  expect_equal(sort(unique(fall_only$series$stage)), c(1L, 3L, 5L))
  expect_equal(sort(fall_only$trend$stage), c(1L, 3L, 5L))
  expect_error(retention_stage_entry(rt01$dashboard$stages, "first_time", "summer"), "started is one of")
  expect_error(plot_return_stages(rt01$dashboard, "transfer", "spring"), "no semester is read for transfer, spring")
  # Transfer students' chart is their own semesters.
  transfer <- plotly::plotly_build(plot_return_stages(rt01$dashboard, "transfer"))$x$data
  expect_equal(sub(" \u00b7 .*$", "", vapply(transfer, function(t) t$name, character(1))), c("Every student together", "1st semester"))
})

test_that("RT01: the dashboard as text carries each semester's line and who has none", {
  testthat::local_edition(3)
  lines <- format_retention_dashboard(rt01$dashboard)
  expect_snapshot(cat(lines[grepl("semester|no start", lines)], sep = "\n"))
})

test_that("RT05: the signs are counted for the students in each semester, first-time and transfer apart", {
  s <- rt05$dashboard$sign_stages
  # The semesters read are How Often Students Come Back's: F7 is in the first
  # two falls only and F2 has 3 students.
  read <- unique(s[, c("entry_type", "stage", "stage_label")])
  expect_equal(read$entry_type, c(rep("first_time", 4), "transfer"))
  expect_equal(read$stage, c(1L, 3L, 5L, 8L, 1L))
  expect_equal(read$stage_label, c("1st semester", "3rd semester", "5th semester", "8th semester (spring start)", "1st semester"))
  # Grades are posted through Fall 2022: three falls, every count a row in each.
  expect_equal(unique(s$term), c(202080L, 202180L, 202280L))
  expect_equal(nrow(s), 5L * 3L * length(RETENTION_SIGN_COUNTS))

  f1 <- s[s$entry_type == "first_time" & s$stage == 1L, ]
  expect_equal(f1$label, rep(RETENTION_SIGN_COUNTS, 3))
  expect_equal(f1$n_observable, rep(c(150L, 30L, 14L, 6L), 3))
  expect_equal(f1$n_returned, c(140L, 0L, 0L, 0L, 148L, 0L, 0L, 0L, 150L, 6L, 0L, 0L))
  fall22 <- f1[f1$term == 202280L, ]
  expect_equal(fall22$return_pct, c(100, 20, 0, 0))
  expect_equal(fall22$n_left, c(0L, 24L, 14L, 6L))
  # A share of the semester's own students who did not come back, not the term's.
  expect_equal(fall22$left_share_pct, 100 * c(0, 24, 14, 6) / 44)

  # A count with no student in a semester is a row with no rate, never a missing row.
  f3 <- s[s$entry_type == "first_time" & s$stage == 3L & s$term == 202280L, ]
  expect_equal(f3$n_observable, c(90L, 10L, 0L, 0L))
  expect_equal(f3$return_pct, c(100 * 85 / 90, 0, NA, NA))
  t1 <- s[s$entry_type == "transfer" & s$term == 202280L, ]
  expect_equal(t1$n_observable, c(35L, 0L, 5L, 0L))
  expect_equal(t1$return_pct, c(100 * 30 / 35, NA, 0, NA))
  expect_equal(t1$left_share_pct, c(50, 0, 50, 0))

  # Transfer students' signs are not first-time students': the two 1st
  # semesters together are not either group's row.
  both <- s[s$stage == 1L & s$term == 202280L & s$n_signs == 2L, ]
  expect_equal(both$n_observable, c(14L, 5L))
})

test_that("RT05: a semester's signs are read under the rules of its line: the records' reach and min_n", {
  # Records from Fall 2020: a fall's 1st semester holds the summer before it,
  # so Fall 2020 reaches no semester; the 3rd is read from Fall 2022; the 5th
  # and 8th in no graded fall.
  later <- retention_sign_stages(rt05$by_semester, 202280L, 5L, arrivals_from = 202080L)
  first <- later[later$entry_type == "first_time", ]
  expect_equal(unique(first$term[first$stage == 1L]), c(202180L, 202280L))
  expect_equal(unique(first$term[first$stage == 3L]), 202280L)
  expect_setequal(first$stage, c(1L, 3L))
  # A semester needs min_n students in the latest graded fall, and a count
  # needs min_n for a rate: at 20 the 8th semester (6) is not read, and the
  # 1st semester's two and three signs (14 and 6) have none.
  strict <- retention_sign_stages(rt05$by_semester, 202280L, 20L, arrivals_from = 201610L)
  expect_equal(unique(strict$stage[strict$entry_type == "first_time"]), c(1L, 3L, 5L))
  expect_equal(strict$return_pct[strict$entry_type == "first_time" & strict$stage == 1L & strict$term == 202280L],
               c(100, 20, NA, NA))
  # Past the graded edge nothing is counted.
  expect_equal(unique(retention_sign_stages(rt05$by_semester, 202180L, 5L, 201610L)$term), c(202080L, 202180L))

  expect_error(retention_sign_stages(dplyr::select(rt05$by_semester, -semester_here), 202280L, 5L, 201610L),
               "rates lacks semester_here")
  expect_error(retention_sign_stages(rt05$by_semester, 202280L, 5L, arrivals_from = Inf), "one term code")
  expect_error(retention_sign_stages(dplyr::mutate(rt05$by_semester, term = dplyr::if_else(term == 202080L, 202110L, term)),
                                     202280L, 5L, 201610L), "one term type")
  expect_error(retention_sign_counts(rt05$by_semester, 202280L, 5L, by = "college"), "combos lacks college")
})

test_that("RT05: a semester's chart is its own students' lines, with one figure and no trend word", {
  testthat::local_edition(3)
  p <- rt05$dashboard
  expect_equal(retention_sign_stage_choices(p, "first_time"),
               c("1st semester" = 1L, "3rd semester" = 3L, "5th semester" = 5L, "8th semester (spring start)" = 8L))
  expect_equal(retention_sign_stage_choices(p, "transfer"), c("1st semester" = 1L))
  # Without the declarations no semester is read, and none is offered.
  expect_length(retention_sign_stage_choices(rr01$dashboard, "first_time"), 0L)

  first <- prepare_sign_count_plot_data(p, "first_time", 1L)
  expect_equal(levels(first$line), RETENTION_SIGN_COUNTS)
  expect_equal(first$pct[first$term == 202280L], c(100, 20, 0, 0))
  expect_equal(c(first$k[first$term == 202280L][[2]], first$n[first$term == 202280L][[2]]), c(6L, 30L))
  expect_true(all(is.na(first$direction)))
  # Every student together is unchanged by the semesters beside it.
  expect_identical(prepare_sign_count_plot_data(p), prepare_sign_count_plot_data(p, NULL, NULL))
  expect_equal(nrow(prepare_sign_count_plot_data(p)), nrow(p$sign_counts))

  # The figure: three or more signs against none, in the latest fall both have
  # a rate. The 5th semester has no student with a sign, so no figure.
  gap <- retention_sign_count_takeaway(p, "first_time", 1L)
  expect_equal(c(gap$term, gap$value), c(202280, 0 - 100))
  expect_identical(gap$parts$label, c("Three or more", "No sign"))
  expect_null(retention_sign_count_takeaway(p, "first_time", 5L))

  expect_error(retention_sign_stage_rows(p, "first_time", 2L), "not read for first-time students in their 2nd semester")
  expect_error(retention_sign_stage_rows(p, "freshman", 1L), "entry is one of")
  expect_error(retention_sign_stage_rows(p, "first_time", "soon"), "one semester since arrival")
  expect_error(retention_sign_stage_rows(rr01$dashboard, "first_time", 1L), "built without the declarations")

  transfer <- prepare_sign_count_plot_data(p, "transfer", 1L)
  expect_snapshot({
    writeLines(gsub("<br>", "\n  ", first$hover[first$term == 202280L], fixed = TRUE))
    writeLines(gsub("<br>", "\n  ", transfer$hover[transfer$term == 202280L & transfer$line == "Two signs"], fixed = TRUE))
    str(gap[c("figure", "unit", "reading")])
    cat(grep("returned by signs", format_retention_dashboard(p), value = TRUE), sep = "\n")
  })
})

test_that("RR01: a scope with no student to read is an empty payload, not an error", {
  p <- build_retention_dashboard(rr01$student_terms, rr01$attempts, NULL, list(
    term_type = "fall", student_level = "UG", campus = "LA", data_edges = rr01_edges, min_n = 5L))
  expect_equal(nrow(p$series), 0L)
  expect_null(p$groups)
  expect_null(p$courses$listed)
  expect_match(format_retention_dashboard(p)[[3]], "no student")
})

test_that("RS01: the page says who it counts: the level's students by how they started, other levels left out", {
  who <- retention_scope_facts(rs01$student_terms, rs01$programs, rs01$opt, 202280L)
  expect_equal(who$n_counted, 7L)
  expect_equal(who$arrivals, c(first_time = 3L, transfer = 2L, not_recorded = 2L))
  # New that fall: W-A and W-G first-time, W-D a transfer; W-B (Fall 2021) and
  # W-C (Spring 2022) started before it.
  expect_equal(who$new_arrivals, c(first_time = 2L, transfer = 1L))
  # A summer starter is in the fall's new class: W-C arriving in Summer 2022.
  summer_start <- rs01$programs %>% mutate(term = if_else(student_id == "W-C" & term == 202210L, 202260L, term))
  summer <- retention_scope_facts(rs01$student_terms, summer_start, rs01$opt, 202280L)
  expect_equal(summer$new_arrivals, c(first_time = 2L, transfer = 2L))
  expect_equal(summer$arrivals, who$arrivals)
  expect_equal(who$other_levels, tibble::tibble(student_level = c("GR", NA), n = c(2L, 1L)))
  # They are the students the return rates count that term.
  rates <- get_return_rates(rs01$returns, c(rs01$opt, list(data_edges = rs01_edges)))$rates
  expect_equal(rates$n_enrolled[rates$term == 202280L], who$n_counted)

  # Every home campus adds the EA transfer student; no level named counts
  # everyone and leaves no level out.
  everywhere <- retention_scope_facts(rs01$student_terms, rs01$programs, list(student_level = "UG"), 202280L)
  expect_equal(c(everywhere$n_counted, everywhere$arrivals[["transfer"]]), c(8L, 3L))
  every_level <- retention_scope_facts(rs01$student_terms, rs01$programs, list(campus = "ABQ"), 202280L)
  expect_equal(every_level$n_counted, 10L)
  expect_equal(nrow(every_level$other_levels), 0L)
  # Graduate students whose start the record does not call first-time or a
  # new transfer (W-H, W-I): none is new or started before, by the record.
  graduate <- retention_scope_facts(rs01$student_terms, rs01$programs, list(student_level = "GR", campus = "ABQ"), 202280L)
  expect_equal(graduate$arrivals, c(first_time = 0L, transfer = 0L, not_recorded = 2L))
  expect_error(retention_scope_facts(rs01$student_terms["student_id"], rs01$programs, rs01$opt, 202280L),
               "student_terms lacks term, enrolled")
  expect_error(retention_scope_facts(rs01$student_terms, rs01$programs["student_id"], rs01$opt, 202280L),
               "programs lacks student_level")

  testthat::local_edition(3)
  expect_snapshot({
    describe_retention_scope(who)
    describe_retention_scope(everywhere)
    describe_retention_scope(every_level)
    describe_retention_scope(graduate)
    cat(retention_who_note(who))
    cat(retention_who_note(graduate))
    cat(retention_who_note(NULL))
  })
})

test_that("RR01: the dashboard describes the latest term it reads, when it has the declarations", {
  p <- build_retention_dashboard(rr01$student_terms, rr01$attempts, NULL, list(
    term_type = "fall", student_level = "UG", data_edges = rr01_edges, min_n = 5L,
    courses = FALSE, milestones = FALSE), programs = rs01$programs)
  latest <- p$series[p$series$term == max(p$series$term), ]
  expect_equal(p$who$term, 202380L)
  expect_equal(p$who$n_counted, latest$n_enrolled)
  # None of RR01's students is in RS01's declarations, and its five graduate
  # students are another level.
  expect_equal(p$who$arrivals[["not_recorded"]], p$who$n_counted)
  expect_equal(p$who$other_levels$n, 5L)
  # The text preview carries the same facts the page's bar shows.
  described <- describe_retention_scope(p$who)
  expect_true(all(paste0("  ", names(described), ": ", described) %in% format_retention_dashboard(p)))
  # Without them the payload says nothing of who, as before.
  expect_null(rr01$dashboard$who)

  # A college chosen is named first, and only its students are counted: AS's
  # 40 freshmen and 2 seniors, and its 5 graduate students another level.
  as <- build_retention_dashboard(rr01$student_terms, rr01$attempts, NULL, list(
    term_type = "fall", student_level = "UG", college = "AS", data_edges = rr01_edges, min_n = 5L,
    courses = FALSE, milestones = FALSE), programs = rs01$programs, dims = test_dims)
  expect_equal(c(as$who$n_counted, as$who$other_levels$n), c(42L, 5L))
  described <- describe_retention_scope(as$who)
  expect_equal(names(described)[[1]], "Their major's college")
  expect_equal(unname(described[[1]]), unname(college_code_names(test_dims)[["AS"]]))
  broken <- as$who
  broken$college_name <- NULL
  expect_error(describe_retention_scope(broken), "must name each college")
})

test_that("RR01: the courses read the latest graded falls' students", {
  courses <- rr01$dashboard$courses
  expect_equal(courses$terms, c(202080L, 202180L, 202280L))
  expect_equal(courses$listed$subject_course, "MATH 101")
  expect_equal(courses$listed$campus, "ABQ")
  # The page's students only: the five graduate students a fall who got a
  # DFW in MATH 101 are not among the 21.
  expect_equal(c(courses$listed$pop_n_dfw, courses$listed$pop_n_pass), c(21L, 96L))
  expect_equal(courses$listed$pop_dfw_stopout_rate, 19 / 21)
  # 21 DFW students, 19 not back, against the passers' 8 of 96 not back.
  expect_equal(courses$listed$excess_not_back, 21 * (19 / 21 - 8 / 96))
  # The page's campus is the students' home campus: MATH 101 is taught on ABQ,
  # and no student whose home campus is EA took it.
  ea <- retention_dashboard_course_list(rr01$student_terms, rr01$attempts, NULL, rr01$dashboard$series, list(
    student_level = "UG", campus = "EA", data_edges = rr01_edges, course_min_n = 10L, course_min_dfw_n = 5L))
  expect_equal(NROW(ea$listed), 0L)
})

test_that("RR01: the trend carries its fitted line's ends, the least-squares line through the terms", {
  # plot_return_series() draws the trend from these, so the dashed line is the
  # fit the verdict was read from.
  s <- rr01$dashboard$series
  t <- rr01$dashboard$trend
  fit <- stats::lm(return_pct ~ I(term %/% 100L), data = s)
  expect_equal(t$fit_first_pct, unname(stats::fitted(fit)[1]))
  expect_equal(t$fit_last_pct, unname(stats::fitted(fit)[nrow(s)]))
  expect_equal((t$fit_last_pct - t$fit_first_pct) / ((t$last_term - t$first_term) %/% 100L), t$slope)
})

# RR01's students each hold one term's row (a new id every fall), so every
# entering class reads 0% still enrolled: the text shows the lines are there.
# The arithmetic is EC01's (test-entering-class-retention.R).
test_that("RR01: the dashboard as text", {
  testthat::local_edition(3)
  expect_snapshot(cat(format_retention_dashboard(rr01$dashboard), sep = "\n"))
})

test_that("RR01: the method note gives the arithmetic behind the trend's verdict", {
  testthat::local_edition(3)
  t <- rr01$dashboard$trend[1, , drop = FALSE]
  expect_snapshot(cat(retention_trend_arithmetic(t), sep = "\n"))
})

test_that("SG01: a spring student awarded a degree that summer finished, and is not a student who left", {
  r <- get_return_rates(sg01$student_terms, sg01$opt, sg01$degrees)$rates
  s22 <- r[r$term == 202210L, ]
  expect_equal(c(s22$n_enrolled, s22$n_graduated, s22$n_finished_between, s22$n_applied_between,
                 s22$n_observable, s22$n_returned), c(7L, 4L, 3L, 0L, 3L, 1L))
  # Summer 2023's degrees are not posted: the application stands in, counted apart.
  s23 <- r[r$term == 202310L, ]
  expect_equal(c(s23$n_graduated, s23$n_finished_between, s23$n_applied_between, s23$n_observable, s23$n_returned),
               c(1L, 0L, 1L, 1L, 1L))
  # Without the degrees table only the term's own degree is completion.
  plain <- get_return_rates(sg01$student_terms, sg01$opt)
  expect_equal(c(plain$rates$n_graduated[1], plain$rates$n_observable[1]), c(1L, 6L))
  expect_false(plain$meta$between_terms)
  # A fall's next regular term is the spring: nothing lies between.
  fall <- get_return_rates(sg01$student_terms, utils::modifyList(sg01$opt, list(term_type = "fall")), sg01$degrees)$rates
  expect_equal(sum(fall$n_finished_between + fall$n_applied_between), 0L)
  no_degree_edge <- sg01$opt
  no_degree_edge$data_edges <- list(last_enrolled_complete = 202380L)
  expect_error(get_return_rates(sg01$student_terms, no_degree_edge, sg01$degrees), "degree edge")
})
