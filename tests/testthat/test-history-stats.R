# Generic numeric histories are a trunk input contract, not institutional rows.
test_that("prior statistics exclude the current value and use population SD", {
  stats <- prior_history_stats(c(44, 64, 100))
  expect_equal(stats$hist_n, c(0L, 1L, 2L))
  expect_equal(stats$hist_mean, c(NA, 44, 54))
  expect_equal(stats$hist_sd, c(NA, NA, 10))
  expect_equal(stats$hist_sum, c(0, 44, 108))
})

test_that("missing evidence and flat histories cannot manufacture a spread", {
  stats <- prior_history_stats(c(NA, Inf, 20, 20, 60))
  expect_equal(stats$hist_n, c(0L, 0L, 0L, 1L, 2L))
  expect_equal(stats$hist_sd, c(NA, NA, NA, NA, 0))
  expect_equal(nrow(prior_history_stats(numeric())), 0L)
})

test_that("population SD remains accurate on a large numeric offset", {
  stats <- prior_history_stats(1e12 + c(44, 64, 100))
  expect_equal(stats$hist_sd[3], 10)
})

test_that("grouped histories reject ambiguous observation order", {
  frame <- tibble(group = "a", time = c(1L, 1L), value = c(20, 60))
  expect_error(add_prior_history_stats(frame, "value", "group", "time"), "unique, non-missing")
  frame$time <- c(1L, NA_integer_)
  expect_error(add_prior_history_stats(frame, "value", "group", "time"), "unique, non-missing")
})

test_that("the statistics at one term are the running statistics' row at that term", {
  keys <- c("campus", "college", "subject_course", "term_type", "part_term")
  ct <- test_course_terms_regstats[!is.na(test_course_terms_regstats$cl_total), , drop = FALSE]
  ct$late_share <- ifelse(ct$census_enrl > 0, ct$dr_late / ct$census_enrl, NA_real_)
  at <- prior_history_at(ct, c("dr_late", "late_share"), keys, "term", 202080L)
  running <- add_prior_history_stats(ct, c("dr_late", "late_share"), keys, "term")
  running <- running[running$term == 202080L, , drop = FALSE]
  key <- function(df) do.call(paste, df[keys])
  running <- running[match(key(at), key(running)), , drop = FALSE]
  expect_equal(nrow(at), nrow(running))
  for (col in c("dr_late_hist_n", "dr_late_hist_mean", "dr_late_hist_sd", "dr_late_hist_sum",
                "late_share_hist_n", "late_share_hist_mean", "late_share_hist_sd")) {
    expect_equal(at[[col]], running[[col]], info = col)
  }
  expect_error(prior_history_at(ct, "dr_late", keys, "term", c(202080L, 202180L)), "one point")
})

test_that("every group's history is its own, read in one pass as it is read alone", {
  keys <- c("campus", "college", "subject_course", "term_type", "part_term")
  ct <- test_course_terms_regstats[!is.na(test_course_terms_regstats$cl_total), , drop = FALSE]
  ct$late_share <- ifelse(ct$census_enrl > 0, ct$dr_late / ct$census_enrl, NA_real_)
  running <- add_prior_history_stats(ct, c("dr_late", "late_share"), keys, "term")
  # The rows as a grouped split gives them: the group columns first, the
  # groups in group_by()'s order, each group's rows in time.
  expect_equal(names(running)[seq_along(keys)], keys)
  grouped <- dplyr::arrange(tibble::as_tibble(ct), dplyr::across(dplyr::all_of(keys)), term)
  expect_identical(running$term, grouped$term)
  expect_identical(running$subject_course, grouped$subject_course)
  # Each group read on its own, by prior_history_stats(), gives the same
  # numbers to the last bit: no history carries into the next.
  expect_gt(dplyr::n_distinct(grouped[keys]), 1L)
  alone <- dplyr::bind_rows(lapply(split(grouped, dplyr::group_indices(dplyr::group_by(
    grouped, dplyr::across(dplyr::all_of(keys))))), function(g) {
    tibble::tibble(dr_late = prior_history_stats(g$dr_late), late_share = prior_history_stats(g$late_share))
  }))
  for (value in c("dr_late", "late_share")) {
    for (stat in c("hist_n", "hist_mean", "hist_sd", "hist_sum")) {
      expect_identical(running[[paste0(value, "_", stat)]], alone[[value]][[stat]], info = paste(value, stat))
    }
  }
  # The table it returns is a new one: a measure table's stamps stay on it.
  expect_false(is.null(attr(ct, "course_terms_build_version")))
  expect_null(attr(running, "course_terms_build_version"))
  expect_error(add_prior_history_stats(dplyr::mutate(ct, dr_late = as.character(dr_late)), "dr_late", keys, "term"),
               "reads numbers")
})
