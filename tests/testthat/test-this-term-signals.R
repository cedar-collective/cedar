# College > This Term: Regstats' screens for one college, or every college,
# read at a glance (R/features/this-term-signals.R).

test_that("This Term is Regstats' own screens for the scope, cards and Worth a Look", {
  th <- regstats_history_opt()$thresholds[names(THIS_TERM_THRESHOLDS)]
  scope <- this_term_scope(NULL, 202080L, c("EA", "ABQ"), NULL, th, th)
  payload <- build_this_term_signals(test_students_regstats, test_sections_regstats,
                                     test_course_terms_regstats, scope, test_dims)
  flagged <- get_reg_stats(test_students_regstats, test_sections_regstats,
                           list(course_campus = c("ABQ", "EA"), term = "202080", thresholds = th,
                                bypass_cache = TRUE),
                           course_terms = test_course_terms_regstats)
  expect_identical(payload$cards, regstats_tab_highlights(flagged))
  expect_identical(payload$watch, build_registration_watch(flagged))
  # Each card opens its screen's list: the same screen's rows, a course each
  # where the card counts one.
  expect_identical(names(payload$screens), payload$cards$key)
  for (k in payload$cards$key) expect_identical(payload$screens[[k]], dplyr::ungroup(flagged[[k]]), info = k)
  listed <- vapply(payload$screens, function(df) {
    nrow(dplyr::distinct(df, term, campus, college, subject_course, part_term))
  }, integer(1))
  expect_equal(unname(listed), payload$cards$courses)
  expect_identical(payload$count_point, flagged$count_point)
  # Fall 2020 at ABQ and EA: four courses raised, every screen but waitlists.
  expect_equal(payload$cards$courses, c(3L, 1L, 0L, 4L, 1L, 1L))
  expect_equal(payload$watch$meta$n_listed, 4L)
  expect_true(is.na(payload$scope$college_name))
  # A page that holds a run of its own reads the same parts from it.
  expect_identical(read_this_term_signals(flagged), payload[setdiff(names(payload), c("scope", "colleges"))])
  expect_error(read_this_term_signals(flagged$bumps), "get_reg_stats")
  # Every college at once is read college by college; one college is not.
  expect_identical(payload$colleges, prepare_college_near_full(flagged, college_code_names(test_dims)))
  one <- this_term_scope("ARTS", 202080L, c("EA", "ABQ"), NULL, th, th)
  expect_null(build_this_term_signals(test_students_regstats, test_sections_regstats,
                                      test_course_terms_regstats, one, test_dims)[["colleges"]])
})

test_that("This Term reads one college's courses, named, and keeps no file of its own", {
  th <- regstats_history_opt()$thresholds[names(THIS_TERM_THRESHOLDS)]
  local_dir <- withr::local_tempdir()
  rlang::local_bindings(cedar_data_dir = local_dir, cedar_regstats_thresholds = th, .env = .GlobalEnv)
  arts <- build_this_term_signals(test_students_regstats, test_sections_regstats, test_course_terms_regstats,
                                  this_term_scope("ARTS", 202080L, c("ABQ", "EA"), NULL, th, th), test_dims)
  expect_true(all(arts$watch$courses$college == "ARTS"))
  expect_equal(arts$watch$meta$n_listed, 4L)
  # On the standard thresholds Regstats keeps the day's file; the page keeps
  # its own result, so nothing is written.
  expect_length(list.files(file.path(local_dir, "regstats")), 0L)
  get_reg_stats(test_students_regstats, test_sections_regstats,
                list(course_campus = c("ABQ", "EA"), course_college = "ARTS", term = "202080"),
                course_terms = test_course_terms_regstats)
  expect_length(list.files(file.path(local_dir, "regstats")), 1L)
  # A college of the mapping files is named; one with nothing raised in the
  # scope has empty cards, not an error.
  as <- build_this_term_signals(test_students, test_sections, test_course_terms,
                                this_term_scope("AS", 202080L, c("ABQ", "EA"), NULL, th, th), test_dims)
  expect_equal(as$scope$college_name, unname(college_code_names(test_dims)[["AS"]]))
  expect_equal(as$cards$courses, rep(0L, 6))
  expect_true(all(vapply(as$screens, nrow, integer(1)) == 0L))
  expect_equal(as$watch$meta$n_listed, 0L)
})

test_that("This Term's scope is checked, and says whether its thresholds are the standard ones", {
  th <- regstats_history_opt()$thresholds[names(THIS_TERM_THRESHOLDS)]
  changed <- utils::modifyList(th, list(min_wait = 5))
  expect_true(this_term_scope(NULL, "202710", "ABQ", "lower", th, th)$standard)
  expect_false(this_term_scope(NULL, "202710", "ABQ", "lower", changed, th)$standard)
  expect_null(this_term_scope("", "202710", "ABQ", character(0), th, th)$college)
  expect_null(this_term_scope("", "202710", "ABQ", character(0), th, th)$level)
  expect_error(this_term_scope(c("AS", "EN"), "202710", "ABQ", NULL, th, th), "one college")
  expect_error(this_term_scope(NULL, c("202710", "202680"), "ABQ", NULL, th, th), "one term")
  expect_error(this_term_scope(NULL, "202710", character(0), NULL, th, th), "campuses")
  expect_error(this_term_scope(NULL, "202710", "ABQ", "doctoral", th, th), "Unknown course level")
  expect_error(this_term_scope(NULL, "202710", "ABQ", NULL, th[-1], th), "lack min_impacted")
  expect_error(this_term_scope(NULL, "202710", "ABQ", NULL, utils::modifyList(th, list(min_wait = NA)), th),
               "number for min_wait")
  # The parts of the term a run keeps to are the platform's lengths, in
  # display order; none picked reads every part, and a registrar's code is
  # not one.
  expect_null(this_term_scope(NULL, "202710", "ABQ", NULL, th, th)[["part"]])
  expect_null(this_term_scope(NULL, "202710", "ABQ", NULL, th, th, part = "")[["part"]])
  expect_identical(this_term_scope(NULL, "202710", "ABQ", NULL, th, th, part = c("second_half", "first_half"))[["part"]],
                   c("first_half", "second_half"))
  expect_error(this_term_scope(NULL, "202710", "ABQ", NULL, th, th, part = "2H"), "Unknown part of term")
})

test_that("a list leaves out what the page's scope holds to one value", {
  th <- regstats_history_opt()$thresholds[names(THIS_TERM_THRESHOLDS)]
  # The term is the section's own, so it is never a column. The college is
  # one when every college is read, and is left out under one college.
  expect_equal(this_term_fixed_columns(this_term_scope(NULL, "202710", c("ABQ", "EA"), NULL, th, th)), "term")
  expect_equal(this_term_fixed_columns(this_term_scope("AS", "202710", c("ABQ", "EA"), NULL, th, th)),
               c("term", "college"))
  # A built payload's scope carries the college's name too; it reads the same.
  built <- build_this_term_signals(test_students, test_sections, test_course_terms,
                                   this_term_scope(NULL, 202080L, c("ABQ", "EA"), "lower", th, th), test_dims)
  expect_equal(this_term_fixed_columns(built$scope), "term")
  expect_error(this_term_fixed_columns(list(college = "AS")), "its one term")
  expect_error(this_term_fixed_columns(list(college = "AS", term = c(202710L, 202680L))), "its one term")
})

test_that("This Term keeps to the parts of the term a reader picks", {
  th <- regstats_history_opt()$thresholds[names(THIS_TERM_THRESHOLDS)]
  run <- function(part, formats = CEDAR_SECTION_FORMATS) {
    build_this_term_signals(test_students_regstats, test_sections_regstats, test_course_terms_regstats,
                            this_term_scope(NULL, 202080L, c("ABQ", "EA"), NULL, th, th, part = part),
                            test_dims, formats = formats)
  }
  parts_listed <- function(payload) sort(unique(unlist(lapply(payload$screens, function(df) df$part_term))))
  # Fall 2020 at ABQ and EA has full-term courses and one first-half course
  # raised: each part's run holds its own courses, and the two together are
  # every part's.
  every <- run(NULL)
  full <- run("full")
  first <- run("first_half")
  expect_equal(every$cards$courses, c(3L, 1L, 0L, 4L, 1L, 1L))
  expect_equal(full$cards$courses, c(2L, 1L, 0L, 3L, 1L, 1L))
  expect_equal(first$cards$courses, c(1L, 0L, 0L, 1L, 0L, 0L))
  expect_identical(parts_listed(every), c("1", "1H"))
  expect_identical(parts_listed(full), "1")
  expect_identical(parts_listed(first), "1H")
  expect_identical(first$count_point$part_term, "1H")
  # It is the screens' own part-of-term filter, on the codes the
  # institution's file gives the part.
  flagged <- get_reg_stats(test_students_regstats, test_sections_regstats,
                           list(course_campus = c("ABQ", "EA"), term = "202080", thresholds = th, pt = "1H",
                                bypass_cache = TRUE),
                           course_terms = test_course_terms_regstats)
  expect_identical(first$cards, regstats_tab_highlights(flagged))
  expect_identical(run(c("second_half", "first_half"))$cards, first$cards)
  # A part with no course in the term has empty cards, not an error.
  second <- run("second_half")
  expect_equal(second$cards$courses, rep(0L, 6))
  expect_equal(second$watch$meta$n_listed, 0L)
  expect_identical(second$scope[["part"]], "second_half")
  # The codes come from the institution's file: a run that keeps to a part
  # cannot be read without it, nor for a part the file gives no code.
  expect_error(run("second_half", formats = NULL), "needs the section formats")
  no_second <- CEDAR_SECTION_FORMATS[CEDAR_SECTION_FORMATS$format != "second_half", ]
  expect_error(run("second_half", formats = no_second), "no part-of-term code for: second_half")
  expect_identical(unname(this_term_part_choices(no_second)), c("full", "first_half", "intersession", "other"))
  expect_identical(names(this_term_part_choices(CEDAR_SECTION_FORMATS)),
                   unname(CEDAR_SECTION_LENGTH_LABELS))
})

test_that("This Term offers the terms with a class list and a schedule, and the term it opens on", {
  # The fixture terms: Spring 2019 (a schedule only), Spring, Summer and Fall
  # 2020, Spring 2021 (each with a schedule and a class list).
  terms <- build_cedar_terms(test_students, sections = test_sections, degrees = test_degrees)
  offered <- this_term_choices(terms, 202110L)
  expect_identical(offered, c(202110L, 202080L, 202060L, 202010L))
  # The term it opens on is offered whatever it holds: the setting can name a
  # term nobody has registered for yet.
  expect_identical(this_term_choices(terms, "201910"), c(offered, 201910L))
  expect_error(this_term_choices(terms[c("term", "is_enrolled")], 202110L), "section_rows")
  expect_error(this_term_choices(terms, NA), "one term")
  # A run reads a term on offer, and no other.
  th <- regstats_history_opt()$thresholds[names(THIS_TERM_THRESHOLDS)]
  expect_identical(this_term_scope(NULL, "202080", "ABQ", NULL, th, th, offered = offered)$term, 202080L)
  expect_error(this_term_scope(NULL, "201910", "ABQ", NULL, th, th, offered = offered), "Spring 2019 is not offered")
})

test_that("This Term's words: its text preview and how it is counted", {
  testthat::local_edition(3)
  th <- regstats_history_opt()$thresholds[names(THIS_TERM_THRESHOLDS)]
  payload <- build_this_term_signals(test_students_regstats, test_sections_regstats, test_course_terms_regstats,
                                     this_term_scope(NULL, 202080L, c("ABQ", "EA"), "lower", th, th), test_dims)
  expect_snapshot(cat(format_this_term_signals(payload)))
  expect_snapshot(cat(unlist(this_term_method_notes(payload)), sep = "\n"))
  # The Dept Dashboard's scope names a department, and may read every campus:
  # the first note says whose courses were read, and where.
  dept <- utils::modifyList(payload, list(scope = list(dept_code = "HIST", level = NULL)), keep.null = TRUE)
  expect_snapshot(cat(this_term_method_notes(dept)$start))
  every_campus <- utils::modifyList(dept, list(scope = list(campus = NULL)), keep.null = TRUE)
  expect_snapshot(cat(this_term_method_notes(every_campus)$start))
  # A run that keeps to parts of the term says so, in the first note and in
  # the preview's scope line.
  halves <- utils::modifyList(payload, list(scope = list(part = c("first_half", "second_half"))))
  expect_snapshot(cat(this_term_method_notes(halves)$start))
  expect_snapshot(cat(strsplit(format_this_term_signals(halves), "\n")[[1]][1]))
})
