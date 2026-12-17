# rate_pct() (R/trunk/rates.R): a count as a percent of its whole.

test_that("a rate is unrounded, and NA where its whole is zero, missing or under the floor", {
  expect_equal(rate_pct(c(1, 0, 5, 2), c(3, 4, 0, NA)), c(100 / 3, 0, NA, NA))
  expect_equal(rate_pct(3L, 12L), 25)
  # A floor: 2 of 4 is a rate at four and none at five.
  expect_equal(rate_pct(c(2, 6), c(4, 12), min_n = 5L), c(NA, 50))
  # One count against several wholes.
  expect_equal(rate_pct(1, c(2, 4)), c(50, 25))
  expect_error(rate_pct("3", 12), "takes counts")
  expect_error(rate_pct(3, 12, min_n = 0), "min_n is one whole number")
})
