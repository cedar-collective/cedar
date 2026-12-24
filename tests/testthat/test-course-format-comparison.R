# The same course in two formats (cones/course-format-comparison.R), on DF01
# with a format on every section and a GPA coming in
# (fixtures/scenario_tables.R, df_format_student_terms, which works the counts).

test_that("each format is read against the usual one, step by step as the students are matched", {
  r <- format_comparison(axis = "delivery")
  expect_identical(r$reference, "In person")
  expect_identical(r$focal, c("Online", "Hybrid"))
  # Fall 2019's ENGL 1110 d (no schedule row) and Fall 2022's PSYC 1110 (SL).
  expect_identical(r$n_not_classified, 50L)
  online <- r$ladder[r$ladder$format == "Online", ]
  expect_identical(online$step, names(COURSE_FORMAT_COMPARISON_STEPS))
  expect_identical(online$n_focal, rep(190L, 5))
  # As they are: 50 of 190 online attempts DFW, against 60 of 200 in person.
  expect_equal(online$actual_pct[[1]], 100 * 50 / 190)
  expect_equal(online$expected_pct[[1]], 30)
  # The same course and term keeps every online attempt: MATH 1220's online
  # sections are on the online campus, read with the main campus's.
  expect_identical(online$n_covered, c(190L, 190L, 190L, 176L, 0L))
  # GPA too: ENGL 1110's sophomores at 3.0 to 3.49 have too few like students
  # in person (4 a term, under the floor of 5) and are left out.
  expect_equal(online$actual_pct[[4]], 100 * 50 / 176)
  # No in-person section runs half a term: holding the length keeps none.
  expect_true(is.na(online$gap[[5]]))
  # Hybrid is PSYC 1110 alone, never taught in person: nothing to match.
  hybrid <- r$ladder[r$ladder$format == "Hybrid" & r$ladder$step != "as_is", ]
  expect_identical(hybrid$n_covered, rep(0L, 4))
  expect_true(all(is.na(hybrid$gap)))
  # The groups' GPA coming in, matched: the same at the GPA step.
  gpa <- r$balance[r$balance$format == "Online" & r$balance$measure == "gpa_entering" & r$balance$step == "gpa", ]
  expect_equal(gpa$focal_value, gpa$reference_value)
})

test_that("by delivery the online campus is read with the main campus; by length each campus is its own", {
  expect_identical(format_comparison(axis = "delivery")$campus_pair, "ABQ + EA")
  expect_identical(format_comparison(axis = "delivery")$by_course$campuses, rep("ABQ + EA", 2))
  by_length <- format_comparison(axis = "length")
  expect_true(is.na(by_length$campus_pair))
  expect_identical(by_length$by_course$campuses, c("ABQ", "ABQ"))
})

test_that("holding the other part the same: online against in person of the same length", {
  # MATH 1220 ABQ c made a second-half section: the one in person that runs
  # as long as the online sections.
  attempts <- df_format_attempts
  half <- attempts$subject_course == "MATH 1220" & attempts$campus == "ABQ" & grepl("c$", attempts$crn)
  attempts$part_term[half] <- "2H"
  r <- get_course_format_comparison(attempts, df_format_sections, df_format_student_terms, section_formats_sf,
                                    c(df01_fall_opt, list(axis = "delivery", min_band_n = 5L)))
  last <- r$ladder[r$ladder$format == "Online" & r$ladder$step == "other", ]
  # MATH 1220 EA's first-term students (15 a fall, 5 DFW) against c's five
  # a fall, of whom 1, 2, 4 and 5 are DFW.
  expect_identical(c(last$n_covered, last$n_reference_used), c(60L, 20L))
  expect_equal(c(last$actual_pct, last$expected_pct), c(100 / 3, 60))
})

test_that("the same-course gap term by term, with its line", {
  r <- format_comparison(axis = "delivery")
  t <- r$by_term[r$by_term$format == "Online", ]
  expect_identical(t$term, c(201980L, 202080L, 202180L, 202280L))
  expect_identical(t$n_covered, c(40L, 50L, 50L, 50L))
  expect_equal(t$gap, c(10, 0, -8, -14))
  # Fall 2019: ENGL 1110 3 of 10 online, 6 of 20 in person; MATH 1220 10 of
  # 30 online, 6 of 30 in person. Each side's error, cell by cell, adds.
  expect_equal(t$se[[1]], 100 * sqrt((10 * 0.3 * 0.7 + 30 * (1 / 3) * (2 / 3)) / 40^2 +
                                       (10 / 40)^2 * 0.3 * 0.7 / 20 + (30 / 40)^2 * 0.2 * 0.8 / 30))
  expect_true(all(t$in_trend))
  expect_identical(r$trend$format, "Online")
  expect_identical(r$trend$direction, "falling")
  # Under the floor of attempts a term needs, nothing is in the line.
  few <- format_comparison(axis = "delivery", min_term_n = 55L)
  expect_false(any(few$by_term$in_trend))
  expect_null(few$trend)
})

test_that("the same-course gap among one group of students at a time: by standing, then by GPA coming in", {
  r <- format_comparison(axis = "delivery")
  b <- r$by_band
  # Hybrid is never taught in person: no group to read.
  expect_identical(unique(b$format), "Online")
  standing <- b[b$kind == "standing", ]
  expect_identical(standing$band, c("New students", "Sophomore"))
  expect_identical(standing$n_covered, c(95L, 95L))
  expect_equal(standing$actual_pct, 100 * c(27, 23) / 95)
  expect_equal(standing$expected_pct, 100 * c(32, 25) / 95)
  expect_equal(standing$gap, 100 * c(27 - 32, 23 - 25) / 95)
  # Two standard errors of each gap, cell by cell as the term's is.
  expect_equal(standing$chance, c(12.95493, 11.80951), tolerance = 1e-6)
  # The groups are the cells of the standing step: together, its attempts.
  kept <- r$ladder[r$ladder$format == "Online" & r$ladder$step == "standing", ]
  expect_identical(sum(standing$n_covered), kept$n_covered)
  expect_equal(sum(standing$n_covered * standing$actual_pct) / sum(standing$n_covered), kept$actual_pct)
  # By GPA coming in, from the lowest range, with no GPA yet after them. A
  # new student has none, so that row is the new students' again.
  gpa <- b[b$kind == "gpa", ]
  expect_identical(gpa$band, c("below 2.5", "3.0 to 3.49", CEDAR_NO_GPA_ENTERING))
  expect_identical(gpa$n_covered, c(53L, 28L, 95L))
  expect_equal(gpa$actual_pct[1:2], 100 * c(15 / 53, 8 / 28))
  expect_equal(gpa$expected_pct[[2]], 25)
  expect_equal(unlist(gpa[3, c("actual_pct", "expected_pct", "gap", "chance")]),
               unlist(standing[1, c("actual_pct", "expected_pct", "gap", "chance")]))
  # Under the floor of attempts a group needs, its count stays and its rates go.
  few <- format_comparison(axis = "delivery", min_term_n = 55L)$by_band
  expect_identical(few$n_covered, b$n_covered)
  expect_identical(is.na(few$gap), c(FALSE, FALSE, TRUE, TRUE, FALSE))
  expect_true(all(is.na(few$chance[is.na(few$gap)]) & is.na(few$actual_pct[is.na(few$gap)])))
  # The table names each kind of group.
  expect_identical(unique(course_format_compare_band_table(r)$kind), unname(COURSE_FORMAT_BAND_LABELS))
  # By length, each half is read against the full term, group by group.
  by_length <- format_comparison(axis = "length")$by_band
  expect_identical(by_length$format, rep(c("First half", "Second half"), each = 4))
  expect_identical(by_length$n_covered, rep(c(20L, 20L, 12L, 20L), 2))
})

test_that("course by course, over the terms a course was taught both ways", {
  c <- format_comparison(axis = "delivery")$by_course
  expect_identical(c$subject_course, c("MATH 1220", "ENGL 1110"))
  expect_identical(c$terms, c(4L, 4L))
  expect_identical(c(c$n_focal, c$dfw_focal), c(120L, 70L, 40L, 10L))
  expect_identical(c(c$n_reference, c$dfw_reference), c(120L, 80L, 43L, 17L))
  expect_equal(c$gap, c(100 * 40 / 120 - 100 * 43 / 120, 100 * 10 / 70 - 100 * 17 / 80))
  # Chance alone as every page gives it: two standard errors of the gap,
  # from 40 of 120 against 43 of 120, and 10 of 70 against 17 of 80.
  expect_equal(c$chance, 200 * sqrt(c((40 / 120) * (80 / 120) / 120 + (43 / 120) * (77 / 120) / 120,
                                      (10 / 70) * (60 / 70) / 70 + (17 / 80) * (63 / 80) / 80)))
  expect_identical(c$beyond, c(FALSE, FALSE))
  # Under the floor each side needs, the counts stay and the rates go.
  few <- format_comparison(axis = "delivery", min_course_n = 75L)$by_course
  expect_identical(few$n_focal, c(120L, 70L))
  expect_false(is.na(few$gap[[1]]))
  expect_true(is.na(few$focal_pct[[2]]) && is.na(few$gap[[2]]) && is.na(few$chance[[2]]) && is.na(few$beyond[[2]]))
})

test_that("by length, a half-term section is read against the full term", {
  r <- format_comparison(axis = "length")
  expect_identical(r$reference, "Full term")
  expect_identical(r$focal, c("First half", "Second half"))
  steps <- r$ladder[r$ladder$step == "course", ]
  # ENGL 1110 d is every first-half attempt; MATH 1220 EA's second-half
  # sections have no full-term section on their campus.
  expect_identical(steps$n_covered, c(40L, 40L))
  expect_identical(steps$n_focal, c(40L, 160L))
  expect_equal(steps$expected_pct, c(21.25, 21.25))
})

test_that("the comparison stops without what it needs", {
  expect_error(format_comparison(axis = NULL), "opt\\$axis")
  expect_error(format_comparison(axis = "campus"), "opt\\$axis")
  expect_error(get_course_format_comparison(df_format_attempts, df_format_sections, NULL, section_formats_sf,
                                            c(df01_fall_opt, list(axis = "delivery"))),
               "cedar_student_terms")
  # A student-term without its running record stops the GPA step's reading.
  expect_error(get_course_format_comparison(df_format_attempts, df_format_sections, df_student_terms,
                                            section_formats_sf, c(df01_fall_opt, list(axis = "delivery"))),
               "quality_points")
})
