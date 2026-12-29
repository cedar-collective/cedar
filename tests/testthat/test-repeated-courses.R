# Bird's Eye > Repeated Courses: what the page draws and says
# (R/features/repeated-courses.R), on RC01.

test_that("the line leaves out the first year of the data", {
  r <- get_repeat_courses(rc_attempts, repeated_courses_opt(repeated_courses_page_scope("fall"), df01_edges))
  line <- prepare_repeat_share_plot_data(r)
  # The data begins in Fall 2020, so Fall 2021 is the first with a year behind it.
  expect_equal(line$term, c(202180L, 202280L))
  expect_equal(line$k, c(1L, 4L))
})

test_that("courses are ranked by repeats or by share, from the listed ones", {
  r <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(min_window_n = 1L, min_kind_n = 1L)))
  # The change: a small course where half the attempts are repeats.
  small <- r$courses[1, ]
  small$subject_course <- "MATH 1350"; small$n_attempts <- 4L; small$n_repeat <- 2L; small$n_repeat_pass <- 1L; small$repeat_pct <- 50
  r$courses <- dplyr::bind_rows(r$courses, small)
  expect_equal(repeat_course_table(r, "count")$subject_course, c("MATH 1220", "MATH 1350"))
  expect_equal(repeat_course_table(r, "rate")$subject_course, c("MATH 1350", "MATH 1220"))
  expect_equal(repeat_course_table(r)$repeat_pass[[1]], 0.8)
  # Repeats 4 of 5, first attempts 4 of 8: 30 points, in favour of repeats.
  expect_equal(repeat_course_table(r)$gap_pts[[1]], 30)
  expect_error(repeat_course_table(r, "name"), "by must be")
})

test_that("pass rates come lowest first or widest gap first, from courses with enough repeats", {
  r <- get_repeat_courses(rc_attempts, c(df01_fall_opt, list(min_window_n = 1L, min_kind_n = 1L)))
  # The change: four courses in place of MATH 1220. A passes least; B is
  # furthest behind; D has one repeat too few to be drawn and would lead both.
  one <- function(course, repeats, k_repeat, k_first) {
    dplyr::mutate(r$courses[1, ], subject_course = course, n_attempts = 200L, n_repeat = repeats, n_first = 100L,
                  n_repeat_pass = k_repeat, n_first_pass = k_first,
                  repeat_pass_pct = 100 * k_repeat / repeats, first_pass_pct = k_first)
  }
  r$courses <- dplyr::bind_rows(one("A 1", 20L, 4L, 40L), one("B 1", 40L, 16L, 90L), one("C 1", 50L, 40L, 85L),
                                one("D 1", 19L, 0L, 99L))
  low <- prepare_repeat_pass_plot_data(r, "lowest")
  expect_equal(low$row, c("A 1 (ABQ) \u00b7 20 repeats", "B 1 (ABQ) \u00b7 40 repeats", "C 1 (ABQ) \u00b7 50 repeats"))
  expect_equal(low$repeat_pct, c(20, 40, 80))
  wide <- prepare_repeat_pass_plot_data(r, "gap")
  expect_equal(wide$gap, c(-50, -20, -5))
  expect_match(wide$row[[1]], "^B 1")
  expect_equal(nrow(prepare_repeat_pass_plot_data(r, "gap", n = 2L)), 2L)
  expect_error(prepare_repeat_pass_plot_data(r, "count"), "order must be")
})

test_that("a group's year is cut in three, and a small group is not listed", {
  r <- build_repeated_courses(
    list(attempts = rc_attempts, student_terms = rc_student_terms, programs = rc_programs,
         degrees = re_degrees, edges = df01_degree_edges),
    repeated_courses_page_scope("fall"))
  # Five D, F and W grades: too few to list or draw.
  expect_equal(nrow(prepare_repeat_followup_plot_data(r)), 0L)
  # The change: the same grades ten times over.
  counts <- c("n_dfw", "n_again", "n_enrolled", "n_gone")
  r$followup$groups[c(counts, "others_dfw", "others_again")] <- 10L * r$followup$groups[c(counts, "others_dfw", "others_again")]
  r$followup$by_term[counts] <- 10L * r$followup$by_term[counts]
  d <- repeat_followup_table(r)
  expect_equal(unlist(d[1, c("again_pct", "enrolled_pct", "gone_pct")], use.names = FALSE), c(80, 20, 0))
  # Not Pell eligible: 20 of 30, beside 20 students, too few for a gap.
  not_pell <- d[d$group == "Not Pell eligible", ]
  expect_equal(not_pell$again_pct, 100 * 2 / 3)
  expect_true(is.na(not_pell$gap))
  expect_false("Pell eligible" %in% d$group)
  # Fall 2020 had 10: only Fall 2021 is in the series.
  expect_equal(d$series_terms[[1]], 202180L)
  bars <- prepare_repeat_followup_plot_data(r)
  expect_equal(as.numeric(tapply(bars$pct, bars$row, sum)), rep(100, dplyr::n_distinct(bars$row)))
  # The changes: 5,000 grades in all, so a group of 30 is under 1% of them; and
  # a large group whose standing is not known. Both are listed, neither drawn.
  r$followup$groups$n_dfw[1] <- 5000L
  not_known <- dplyr::mutate(r$followup$groups[1, ], grouping = "standing", group = CLASSIFICATION_NOT_KNOWN)
  r$followup$groups <- dplyr::bind_rows(r$followup$groups, not_known)
  both <- c("Not Pell eligible", CLASSIFICATION_NOT_KNOWN)
  expect_true(all(both %in% repeat_followup_table(r)$group))
  expect_false(any(both %in% prepare_repeat_followup_plot_data(r)$row))
})

test_that("each ending's students are cut in four, and too few are not drawn", {
  # The endings alone: what the page's other parts read is not in RE01.
  r <- list(endings = get_repeat_endings(re_attempts, re_student_terms, re_programs, re_degrees,
                                         list(data_edges = df01_degree_edges, years = 1L)))
  expect_equal(nrow(prepare_repeat_endings_plot_data(r)), 0L)
  # The change: the four who left ten times over, the two who finished not.
  left <- r$endings$endings$ending == "left"
  r$endings$endings[left, c("n", "n_students")] <- 10L * r$endings$endings[left, c("n", "n_students")]
  bars <- prepare_repeat_endings_plot_data(r)
  expect_equal(unique(bars$row), "Left without one \u00b7 40 students")
  expect_equal(bars$pct, c(25, 25, 25, 25))
  expect_equal(attr(bars, "classes"), c(202080L, 202180L))
})

test_that("a scope with no graded attempt says so, and is not an error", {
  tables <- list(attempts = rc_attempts, student_terms = rc_student_terms, programs = rc_programs,
                 degrees = re_degrees, edges = df01_degree_edges)
  expect_identical(build_repeated_courses(tables, repeated_courses_page_scope("summer", "ABQ")), list(nothing = TRUE))
})

test_that("a scope is one scope whatever order it was picked in", {
  expect_identical(repeated_courses_page_scope("fall", c("EA", "ABQ"), character(0), NULL),
                   repeated_courses_page_scope("fall", c("ABQ", "EA")))
  expect_error(repeated_courses_page_scope(c("fall", "spring")), "one term type")
})

test_that("the page's words", {
  testthat::local_edition(3)
  r <- build_repeated_courses(
    list(attempts = rc_attempts, student_terms = rc_student_terms, programs = rc_programs,
         degrees = re_degrees, edges = df01_degree_edges),
    repeated_courses_page_scope("fall", "ABQ", dept = "MATH"))
  # RC01's students have no six years behind them: RE01's classes, after one.
  r$endings <- get_repeat_endings(re_attempts, re_student_terms, re_programs, re_degrees,
                                  list(data_edges = df01_degree_edges, years = 1L))
  expect_snapshot({
    describe_repeated_courses_scope(r, test_dims)
    repeated_courses_method_notes(r, "share")
    repeated_courses_method_notes(r, "courses")
    repeated_courses_method_notes(r, "followup")
    repeated_courses_method_notes(r, "endings")
  })
})
