# rate_gap_chance(), rate_gap_chance_words() (R/branches/comparison.R): how far
# chance alone could move a gap between two rates, the same on every page.

test_that("a gap's chance is two unpooled standard errors, in points, and says when the gap is larger", {
  testthat::local_edition(3)
  # Retention's RR01 Fall 2022: 8 of the 13 who left had a sign, 4 of the 47
  # who came back; then two halves of 100 five points apart.
  g <- rate_gap_chance(c(8L, 50L), c(13L, 100L), c(4L, 45L), c(47L, 100L))
  expect_equal(g$gap, c(100 * (8 / 13 - 4 / 47), 5))
  expect_equal(g$chance, 200 * sqrt(c((8 / 13) * (5 / 13) / 13 + (4 / 47) * (43 / 47) / 47, 0.25 / 100 + 0.2475 / 100)))
  expect_equal(round(g$chance, 2), c(28.19, 14.11))
  expect_identical(g$beyond, c(TRUE, FALSE))
  expect_snapshot(rate_gap_chance_words(c(g$chance, NA), c(g$beyond, NA)))

  # A side that counts no one has no gap and no chance.
  none <- rate_gap_chance(3L, 10L, 0L, 0L)
  expect_true(is.na(none$gap) && is.na(none$chance) && is.na(none$beyond))
  expect_error(rate_gap_chance(5L, 4L, 1L, 2L), "between 0 and the students counted")
  expect_error(rate_gap_chance(1:2, 4L, 1L, 2L), "the same length")
})
