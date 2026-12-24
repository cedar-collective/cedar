# After Dropping a Class (Retention): who dropped one or two full-term
# classes, which later class they took, and who came back. RD01
# (fixtures/scenario_tables.R) works every count.

test_that("a student counts once a drop of a full-term class leaves them a class, each kind its own line", {
  r <- run_return_after_drops("fall")
  rates <- r$rates
  early_2h <- rates[rates$kind == "early" & rates$option == "second_half", ]
  expect_identical(early_2h$term, c(202180L, 202180L))
  expect_identical(early_2h$took, c(FALSE, TRUE))
  expect_identical(early_2h$n, c(3L, 4L))
  expect_identical(early_2h$n_graduated, c(1L, 0L))
  expect_identical(early_2h$n_observable, c(2L, 4L))
  expect_equal(early_2h$return_pct, c(50, 75))

  late_int <- rates[rates$kind == "late" & rates$option == "intersession", ]
  expect_identical(late_int$n_observable, c(3L, 1L))
  expect_identical(late_int$n_returned, c(2L, 1L))
  # A7 dropped one early and withdrew from one late: on both lines.
  early_int <- rates[rates$kind == "early" & rates$option == "intersession", ]
  expect_identical(early_int$term, c(202080L, 202080L, 202180L))
  expect_identical(early_int$n_returned, c(0L, 1L, 4L))
  expect_identical(early_int$n_observable, c(1L, 1L, 6L))

  expect_identical(r$left_out, list(n_majors = 1L, n_none_kept = 1L, n_too_many = 2L, undated_terms = 202080L))
  by_count <- r$rates_by_count[r$rates_by_count$kind == "early" & r$rates_by_count$option == "second_half", ]
  expect_identical(paste(by_count$n_dropped, by_count$took), c("1 FALSE", "1 TRUE", "2 TRUE"))
  expect_identical(by_count$n_observable, c(2L, 2L, 2L))
})

test_that("a second-half class counts only when signed up for after the drop, and an undated term has none", {
  r <- run_return_after_drops("fall")
  late_2h <- r$rates[r$rates$kind == "late" & r$rates$option == "second_half", ]
  # A7's second-half class came after its early drop and before its late one.
  expect_identical(late_2h$took, c(FALSE, TRUE))
  expect_identical(late_2h$n_observable, c(3L, 1L))
  expect_false(any(r$rates$term[r$rates$option == "second_half"] == 202080L))
  expect_true(any(r$rates$term[r$rates$option == "intersession"] == 202080L))
})

test_that("students alike: each step of matching, and each term's gap at the closest", {
  r <- run_return_after_drops("fall")
  l <- r$ladder[r$ladder$kind == "early" & r$ladder$option == "second_half", ]
  expect_identical(l$step, names(RETURN_AFTER_DROP_STEPS))
  expect_equal(l$gap, c(25, 0, 0, 0, 50))
  expect_identical(l$n_covered, c(4L, 2L, 2L, 2L, 2L))
  expect_identical(l$step[l$closest], "credits")
  g <- r$gaps[r$gaps$kind == "early" & r$gaps$option == "second_half", ]
  expect_identical(g$term, 202180L)
  expect_equal(c(g$actual_pct, g$expected_pct, g$gap), c(50, 0, 50))
  expect_equal(g$se, 100 * sqrt(0.125))
  # Only one term: no line through it.
  expect_identical(r$trend$direction[r$trend$kind == "early" & r$trend$option == "second_half"], "too_few_terms")
  # Fall 2020's intersession gap has no spread to read (one student a side).
  expect_false(r$gaps$in_trend[r$gaps$kind == "early" & r$gaps$option == "intersession"])
})

test_that("summer classes after a spring, and a later class no one is set against is not compared", {
  r <- run_return_after_drops("spring")
  expect_identical(r$meta$options, c("second_half", "summer"))
  summer <- r$rates[r$rates$option == "summer", ]
  expect_identical(paste(summer$kind, summer$took, summer$n_returned), c("early FALSE 0", "early TRUE 1", "late TRUE 1"))
  early_2h <- r$rates[r$rates$kind == "early" & r$rates$option == "second_half", ]
  expect_identical(early_2h$took, FALSE)
  expect_identical(early_2h$n_returned, 1L)
  expect_identical(unique(paste(r$ladder$kind, r$ladder$option)), "early summer")
})

test_that("the scope and the edges are required, and the class list must hold every attempt", {
  expect_error(run_return_after_drops(NULL), "term_type")
  expect_error(get_return_after_drops(rd01_attempts, rd01_registrations, rd01_sections, rd01_student_terms, rd01_formats,
                                      list(term_type = "fall", data_edges = rd01_edges["last_enrolled_complete"])),
               "graded edge")
  expect_error(get_return_after_drops(rd01_attempts, rd01_registrations[-1, ], rd01_sections, rd01_student_terms,
                                      rd01_formats, list(term_type = "fall", data_edges = rd01_edges)),
               "no class-list row")
})

test_that("a scope with no student says so and is not an error", {
  testthat::local_edition(3)
  # A campus no RD01 student is on: a choice a reader can make (a college
  # with no undergraduates, ISSUES I153).
  none <- run_return_after_drops("fall", campus = "NOWHERE")
  expect_s3_class(none, "return_after_drops_none")
  expect_false(inherits(none, "return_after_drops"))
  expect_identical(names(none), "meta")
  expect_identical(none$meta$term_type, "fall")
  expect_identical(none$meta$campus, "NOWHERE")
  # Nothing draws it: a view asked for it stops.
  expect_error(prepare_return_after_drops_plot_data(none, "early", "second_half"), "must come from get_return_after_drops")
  expect_error(return_after_drops_none_words(run_return_after_drops("fall")), "a scope with no student")
  expect_snapshot(cat(return_after_drops_none_words(none), "\n"))
})

test_that("each later class's two lines, its card and its tables", {
  testthat::local_edition(3)
  r <- run_return_after_drops("fall")
  # The two lines are the comparison among students alike, the card's own.
  d <- prepare_return_after_drops_plot_data(r, "early", "second_half")
  expect_identical(as.character(d$line), unname(RETURN_AFTER_DROP_LINES))
  expect_equal(d$pct, c(50, 0))
  # A term between two drawn ones keeps its place, with no point: both lines
  # break. Here Fall 2020 (early drops, an intersession class) is read but
  # its gap is not drawn (no spread to read a standard error from); a third
  # fall, drawn, is stated on the result.
  spaced <- r
  spaced$rates <- dplyr::bind_rows(spaced$rates, dplyr::mutate(spaced$rates[spaced$rates$term == 202080L, ], term = 201980L))
  spaced$gaps <- dplyr::bind_rows(spaced$gaps, dplyr::mutate(spaced$gaps[spaced$gaps$kind == "late" & spaced$gaps$option == "intersession", ],
                                                             kind = "early", term = 201980L))
  spaced$gaps$in_trend[spaced$gaps$kind == "early" & spaced$gaps$option == "intersession" & spaced$gaps$term == 202080L] <- FALSE
  spaced$gaps$in_trend[spaced$gaps$kind == "early" & spaced$gaps$option == "intersession" & spaced$gaps$term == 201980L] <- TRUE
  spaced$gaps <- dplyr::bind_rows(spaced$gaps, dplyr::mutate(spaced$gaps[spaced$gaps$kind == "late" & spaced$gaps$option == "intersession", ],
                                                             kind = "early"))
  gap <- prepare_return_after_drops_plot_data(spaced, "early", "intersession")
  expect_identical(gap$term, rep(c(201980L, 202080L, 202180L), 2))
  expect_identical(is.na(gap$pct), rep(c(FALSE, TRUE, FALSE), 2))
  expect_identical(is.na(gap$hover), is.na(gap$pct))
  card <- return_after_drops_takeaway(r, "early", "second_half")
  expect_identical(card$term, 202180L)
  expect_equal(card$value, 50)
  expect_identical(card$parts$series, c(1L, 2L))
  expect_snapshot(str(card[c("figure", "unit", "reading")]))
  expect_null(return_after_drops_takeaway(r, "early", "intersession"))
  # One scale for both kinds of drop: a second-half class's reads early
  # drops' 0% and late withdrawals' 100%; an intersession class's only late
  # withdrawals' 50% and 100%, early drops having no term drawn.
  expect_equal(return_after_drops_range(r, "second_half"), c(0, 100))
  expect_equal(return_after_drops_range(r, "intersession"), c(47.5, 100))
  t <- return_after_drops_term_table(r, "early", "second_half")
  expect_identical(t$term, 202180L)
  expect_equal(t$like_gap, 50)
  g <- r$gaps[r$gaps$kind == "early" & r$gaps$option == "second_half", ]
  expect_equal(t$like_chance, 2 * g$se)
  expect_equal(t$chance, rate_gap_chance(t$took_pct / 100 * t$took_n, t$took_n, t$did_not_pct / 100 * t$did_not_n,
                                         t$did_not_n)$chance)
  # A gap the chart does not draw (Fall 2020's, no spread to read a standard
  # error from) is missing in the table too, its chance with it (the column
  # shows a dash).
  undrawn <- return_after_drops_term_table(r, "early", "intersession")
  expect_identical(undrawn$term, c(202180L, 202080L))
  expect_identical(undrawn$like_gap, rep(NA_real_, 2))
  expect_identical(undrawn$like_chance, rep(NA_real_, 2))
  expect_error(prepare_return_after_drops_plot_data(r, "early", "summer"), "this term type")
})

test_that("the section's words", {
  testthat::local_edition(3)
  expect_snapshot(writeLines(format_return_after_drops(run_return_after_drops("fall"))))
  expect_snapshot(str(return_after_drops_method_notes(run_return_after_drops("spring")), nchar.max = 1000))
})
