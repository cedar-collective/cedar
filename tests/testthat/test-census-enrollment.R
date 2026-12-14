# get_census_enrollment() (R/cones/census-enrollment.R) over
# course_history_terms (fixtures/scenario_tables.R): college ARTS's
# lower-division SOCI courses at ABQ and EA, Fall 2018 to Fall 2021, with
# SOCI 104's Fall 2020 row on the schedule and not the class list.

test_that("a college's census is its course-terms' census added up, term by term", {
  ce <- get_census_enrollment(course_history_terms, list(
    course_college = "ARTS", course_campus = c("ABQ", "EA"), term_type = "fall", data_edges = cm01_edges))
  s <- ce$series
  expect_equal(s$level, rep("lower", 4))
  expect_equal(s$term, c(201880L, 201980L, 202080L, 202180L))
  # Fall 2018: 44 + 10 + 80 + 20 at ABQ, 5 at EA; Fall 2020: 100 + 30 + 10 +
  # 60 + 60 at ABQ, 60 at EA, and SOCI 104 left out and counted.
  expect_equal(s$census_enrl, c(159L, 194L, 320L, 120L))
  expect_equal(s$n_no_class_list, c(0L, 0L, 1L, 0L))
  expect_equal(ce$meta$n_no_class_list, 1L)
  expect_equal(ce$trend$level, "lower")
  expect_equal(ce$trend$n_terms, 4L)
  expect_equal(ce$meta$campus, c("ABQ", "EA"))

  # The spring in the fixture is another term type, never in a fall series.
  expect_false(202010L %in% s$term)
})

test_that("the census is the scope's own: its campuses, and terms through the last settled one", {
  abq <- get_census_enrollment(course_history_terms, list(
    course_college = "ARTS", course_campus = "ABQ", term_type = "fall", data_edges = cm01_edges))
  expect_equal(abq$series$census_enrl, c(154L, 184L, 260L, 120L))

  # history_edges: settled through Fall 2020, so Fall 2021 has no census yet.
  settled <- get_census_enrollment(course_history_terms, list(
    course_college = "ARTS", course_campus = c("ABQ", "EA"), term_type = "fall", data_edges = history_edges))
  expect_equal(settled$series$term, c(201880L, 201980L, 202080L))

  # A group-term whose every row lacks a class-list side has no census, not 0.
  no_list <- course_history_terms
  no_list$census_enrl[no_list$term == 202180L] <- NA
  missing <- get_census_enrollment(no_list, list(
    course_college = "ARTS", course_campus = c("ABQ", "EA"), term_type = "fall", data_edges = cm01_edges))
  expect_true(is.na(missing$series$census_enrl[missing$series$term == 202180L]))
  expect_equal(missing$trend$n_terms, 3L)
})

test_that("a scope's courses can be grouped by a table, and only its courses count", {
  opt <- list(course_college = "ARTS", course_campus = c("ABQ", "EA"), term_type = "fall", data_edges = cm01_edges)
  shelves <- get_census_enrollment(course_history_terms, c(opt, list(course_groups = cm02_course_groups,
                                                                    group_cols = "shelf")))
  s <- shelves$series
  expect_equal(unique(s$shelf), c("Intro", "Methods"))
  # SOCI 100 and 101 over the falls, SOCI 102 apart; SOCI 103 and 104 in neither.
  expect_equal(sum(s$census_enrl[s$shelf == "Intro"]), 278L + 75L + 260L)
  expect_equal(sum(s$census_enrl[s$shelf == "Methods"]), 100L)
  expect_equal(shelves$trend$shelf, c("Intro", "Methods"))

  # A course in two groups, a group named like a course-terms column, or a
  # table not keyed by course is refused.
  expect_error(get_census_enrollment(course_history_terms, c(opt, list(
    course_groups = rbind(cm02_course_groups, cm02_course_groups[1, ]), group_cols = "shelf"))), "twice")
  expect_error(get_census_enrollment(course_history_terms, c(opt, list(
    course_groups = dplyr::rename(cm02_course_groups, level = shelf), group_cols = "level"))), "already a course-terms")
  expect_error(get_census_enrollment(course_history_terms, c(opt, list(
    course_groups = dplyr::rename(cm02_course_groups, course = subject_course), group_cols = "shelf"))),
    "keyed by subject_course")
})

test_that("the census refuses what it cannot count", {
  opt <- list(course_college = "ARTS", term_type = "fall", data_edges = cm01_edges)
  expect_error(get_census_enrollment(course_history_terms["term"], opt), "lacks")
  unsettled <- opt
  unsettled$data_edges <- list(last_enrolled = 202180L)
  expect_error(get_census_enrollment(course_history_terms, unsettled), "last_enrolled_complete")
  expect_error(get_census_enrollment(course_history_terms, utils::modifyList(opt, list(term_type = c("fall", "spring")))),
               "one term type")
  expect_error(get_census_enrollment(course_history_terms, c(opt, list(group_cols = "instructor"))), "no column")
  # A scope the measure does not carry is an error, never ignored.
  expect_error(get_census_enrollment(course_history_terms, c(opt, list(inst = "Smith"))), "does not carry")
})
