# Extracted from test-course-impact.R:432

# prequel ----------------------------------------------------------------------
context("Course impact — observational machinery")

# test -------------------------------------------------------------------------
fixture <- .sequence_band_fixture
result <- .run_sequence_bands(fixture, course_y = "SEQ 201", min_band_n = 1L)
bands <- result$by_hs_gpa_band
expect_equal(as.character(bands$band), c("2.76 to 3.25", "2.76 to 3.25", "not on file", "not on file"))
expect_equal(bands$group, c("treatment", "control", "treatment", "control"))
expect_equal(bands$n, c(1L, 3L, 1L, 1L))
expect_equal(bands$n_dfw, c(1L, 1L, 1L, 0L))
std <- result$standardized
expect_equal(std$matched_on, c("band", "credit_band"))
expect_equal(std$n_treatment_covered, 2L)
expect_equal(std$n_treatment_left_out, 0L)
expect_equal(std$n_treatment_credits_unknown, 2L)
expect_equal(std$actual_dfw_pct, 100)
expect_equal(std$expected_dfw_pct, 100 / 6)
expect_equal(result$standardized_hs_gpa[c("actual_dfw_pct", "expected_dfw_pct")],
               std[c("actual_dfw_pct", "expected_dfw_pct")])
expect_equal(as.character(unique(result$by_hs_gpa_credit_band$credit_band)), "not on record")
guarded <- .run_sequence_bands(fixture, course_y = "SEQ 201", min_band_n = 2L)
expect_equal(guarded$standardized$bands_used, "2.76 to 3.25 \u00b7 not on record")
expect_equal(guarded$standardized_hs_gpa$bands_used, "2.76 to 3.25")
expect_equal(guarded$standardized$n_treatment_covered, 1L)
expect_equal(guarded$standardized$n_treatment_left_out, 1L)
expect_equal(guarded$standardized$expected_dfw_pct, 100 / 3)
no_app <- fixture
no_app["applicants"] <- list(NULL)
bare <- .run_sequence_bands(no_app, course_y = "SEQ 201")
expect_null(bare$by_hs_gpa_band)
expect_null(bare$by_hs_gpa_credit_band)
expect_null(bare$standardized)
expect_null(bare$standardized_hs_gpa)
testthat::local_edition(3)
expect_snapshot(cat(course_sequence_headline(result), sep = "\n"))
