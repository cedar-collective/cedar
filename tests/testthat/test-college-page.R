# The College page's payload (R/features/college-page.R) over CP01
# (fixtures/scenario_tables.R): Headcount over test_programs, Retention over
# RR01, Graduation's three groups over XC01 / CS01, census over
# course_history_terms, DFW Rates over df_attempts and Course Formats over DF01.

test_that("the majors are Headcount's first majors, a line a level, in the page's terms", {
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                             cp01$formats, cp01_opt)
  m <- page$students$majors
  # Fall 2020's 7 undergraduates: the springs and the graduate students' one
  # spring are not fall terms.
  expect_equal(m$lines, "Undergraduate")
  expect_equal(m$series$term, 202080L)
  expect_equal(m$series$value, 7)

  # A student is counted once: Headcount splits a term's first majors by
  # degree, and the page adds the degrees back up. 3 more Fall 2020
  # undergraduates, in a BS.
  majors <- cp01$majors
  majors$data <- rbind(majors$data, tibble::tibble(term = 202080L, student_level = "Undergraduate",
                                                   program_type = "Major", degree = "BS", student_count = 3L))
  # And a minor that term, which is not a first major.
  majors$data <- rbind(majors$data, tibble::tibble(term = 202080L, student_level = "Undergraduate",
                                                   program_type = "First Minor", degree = "BA", student_count = 5L))
  page <- build_college_page("AS", test_dims, majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                             cp01$formats, cp01_opt)
  expect_equal(page$students$majors$series$value, 10)

  # Before Fall 2020 settles there is no fall to read, and the page says so.
  early <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                              cp01$formats, utils::modifyList(cp01_opt, list(edge = 202060L)))
  expect_equal(nrow(early$students$majors$series), 0L)
  expect_false(is.na(college_line_absent(early, "majors")))
})

test_that("the majors' campus is passed to Headcount as the declarations spell it", {
  # Academic Studies spells ABQ "Albuquerque/Main" (campuses.csv's
  # source_names); a code the file knows is its own spelling.
  spelled <- c("Albuquerque/Main", "Gallup", NA, "ABQ", "Albuquerque/Main")
  expect_equal(college_page_program_campuses(spelled, "ABQ"), c("Albuquerque/Main", "ABQ"))
  expect_equal(college_page_program_campuses(spelled, "LA"), character())
})

test_that("coming back is Retention's own group for the college, and no one else's", {
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                             cp01$formats, cp01_opt)
  s <- page$students$returning$series
  # RR01: 40 AS freshmen a fall, 28, 30, 32 and 34 came back; the two seniors
  # who finished are left out. EN's 20 sophomores are not in it.
  expect_equal(unique(s$line), "Came back")
  expect_equal(s$term, c(202080L, 202180L, 202280L, 202380L))
  expect_equal(s$n, rep(40L, 4))
  expect_equal(s$k, c(28L, 30L, 32L, 34L))
  expect_equal(s$value, 100 * c(28, 30, 32, 34) / 40)
  expect_equal(page$students$returning$trend$direction,
               cp01$retention$groups$direction[cp01$retention$groups$dimension == "college" &
                                                 cp01$retention$groups$group == "AS"])

  # A college with no group says why, and has no line.
  uc <- build_college_page("UC", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                           cp01$formats, cp01_opt)
  expect_equal(nrow(uc$students$returning$series), 0L)
  expect_false(is.na(college_line_absent(uc, "returning")))
})

test_that("the students who left are everyone who left: the three groups, then the rest", {
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                             cp01$formats, cp01_opt)
  parts <- college_leaving_parts(page)
  # 7 left: 2 close to a degree, 1 with the credits, 1 past the aid limit and
  # 3 with fewer credits than any group.
  expect_equal(parts$label, c(cp01$leaving$groups$label, "Fewer credits"))
  expect_equal(parts$n, c(2L, 1L, 1L, 3L))
  expect_equal(sum(parts$n), cp01$leaving$meta$n_left)

  # Groups holding more students than left cannot be drawn as parts of them.
  overlapping <- cp01$leaving
  overlapping$meta$n_left <- 3L
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, overlapping, cp01$enrollment, cp01$dfw,
                             cp01$formats, cp01_opt)
  expect_error(college_leaving_parts(page), "must not overlap")
})

test_that("the courses' lines are the census series, DFW Rates' college line and its formats", {
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                             cp01$formats, cp01_opt)
  e <- page$courses$enrollment
  expect_equal(e$lines, "Lower division")
  expect_equal(e$series$term, c(201880L, 201980L, 202080L, 202180L))
  expect_equal(e$series$value, c(159, 194, 320, 120))
  expect_equal(e$trend$direction, cp01$enrollment$trend$direction)

  d <- page$courses$dfw$series
  expect_equal(d$k, c(20L, 35L, 26L, 42L))
  expect_equal(d$n, rep(100L, 4))

  o <- page$courses$online
  expect_equal(o$lines, c("In person", "Online", "Hybrid", "Not classified"))
  hybrid <- o$series[o$series$line == "Hybrid", ]
  expect_equal(hybrid$k, c(40L, 40L, 40L, 0L))
  expect_equal(hybrid$n, rep(100L, 4))
})

test_that("a part's table puts each line in its own columns, empty where the line has no term", {
  # UC's Fall 2019 marked too small to draw, as a term under min_term_n is.
  dfw <- cp01$dfw
  first <- dfw$by_college$terms$college == "UC" & dfw$by_college$terms$term == 201980L
  dfw$by_college$terms$in_trend[first] <- FALSE
  page <- build_college_page("UC", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, dfw,
                             cp01$formats, cp01_opt)
  t <- college_line_table(page, "dfw")
  expect_equal(unname(t$lines), "l1")
  expect_equal(t$rows$term, c(202280L, 202180L, 202080L))
  expect_equal(t$rows$l1_k, c(3L, 6L, 9L))

  # Two lines, one missing a term: the formats with Fall 2022's hybrid 0.
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                             cp01$formats, cp01_opt)
  t <- college_line_table(page, "online")
  expect_equal(names(t$lines), c("In person", "Online", "Hybrid", "Not classified"))
  expect_equal(t$rows$term, c(202280L, 202180L, 202080L, 201980L))
  expect_equal(t$rows[[paste0(t$lines[["Hybrid"]], "_k")]], c(0L, 40L, 40L, 40L))

  latest <- college_line_latest(page, "online")
  expect_equal(latest$term, rep(202280L, 4))
  expect_equal(latest$line, c("In person", "Online", "Hybrid", "Not classified"))

  p <- prepare_college_line_plot_data(page, "enrollment")
  expect_equal(levels(p$line), "Lower division")
  expect_false(any(p$everyone))
})

test_that("the College page refuses what it cannot read", {
  args <- list(test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw, cp01$formats,
               cp01_opt)
  expect_error(do.call(build_college_page, c(list("ZZ"), args)), "not a college")
  bad <- args
  bad[[3]] <- list()
  expect_error(do.call(build_college_page, c(list("AS"), bad)), "build_retention_dashboard")
  bad <- args
  bad[[8]] <- list(edge = 202110L)
  expect_error(do.call(build_college_page, c(list("AS"), bad)), "term_type")
  bad <- args
  bad[[2]] <- list(data = cp01$majors$data["term"])
  expect_error(do.call(build_college_page, c(list("AS"), bad)), "get_headcount")
  expect_error(college_line_table(list(), "dfw"), "build_college_page")
  page <- do.call(build_college_page, c(list("AS"), args))
  expect_error(college_line_table(page, "holds"), "no line named")
})

test_that("the College page's words", {
  testthat::local_edition(3)
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$leaving, cp01$enrollment, cp01$dfw,
                             cp01$formats, cp01_opt)
  expect_snapshot(format_college_page(page))
  expect_snapshot(lapply(c("majors", "returning", "leaving", "enrollment", "dfw", "online"),
                         function(part) college_page_method_notes(page, part)))
})
