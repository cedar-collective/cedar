# The College page's payload (R/features/college-page.R) over CP01
# (fixtures/scenario_tables.R): Headcount over test_programs, Retention over
# RT03 / RT04, census over course_history_terms and the designed data, DFW Rates
# over df_attempts and Course Formats over DF01.

test_that("the majors are Headcount's first majors, a line a level, in the page's terms", {
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed, cp01$dfw,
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
  page <- build_college_page("AS", test_dims, majors, cp01$retention, cp01$enrollment, cp01$gen_ed, cp01$dfw,
                             cp01$formats, cp01_opt)
  expect_equal(page$students$majors$series$value, 10)

  # Before Fall 2020 settles there is no fall to read, and the page says so.
  early <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed, cp01$dfw,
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

test_that("coming back is the college's first-time students after their 1st, 2nd, 3rd and 5th semesters", {
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed,
                             cp01$dfw, cp01$formats, cp01_opt)
  r <- page$students$returning
  # RT03 and RT04: AS's own first-time students. The 5th semester is EN's.
  expect_equal(r$lines, c("1st semester", "2nd semester", "3rd semester"))
  first <- r$series[r$series$line == "1st semester", ]
  expect_equal(first$term, c(202080L, 202180L, 202280L, 202380L))
  expect_equal(first$n, rep(200L, 4))
  expect_equal(first$k, c(140L, 148L, 156L, 164L))
  expect_equal(first$value, 100 * c(140, 148, 156, 164) / 200)
  # The 2nd semester is read in the springs: the fall starters, not the
  # spring's own new students (a spring start's 1st) or its transfers.
  second <- r$series[r$series$line == "2nd semester", ]
  expect_equal(second$term, c(202110L, 202210L, 202310L))
  expect_equal(second$n, rep(50L, 3))
  expect_equal(second$k, c(38L, 40L, 42L))
  third <- r$series[r$series$line == "3rd semester", ]
  expect_equal(third$n, rep(100L, 4))
  expect_equal(third$k, rep(85L, 4))
  # Each line's trend is Retention's for that semester and college.
  t <- cp01$retention$fall$college_stages$trend
  expect_equal(r$trend$direction[r$trend$line == "1st semester"],
               t$direction[t$college == "AS" & t$entry_type == "first_time" & t$stage == 1L])

  # EN's students are in their 5th semester only.
  en <- build_college_page("EN", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed,
                           cp01$dfw, cp01$formats, cp01_opt)
  expect_equal(en$students$returning$lines, "5th semester")
  expect_equal(en$students$returning$series$k, c(92L, 86L, 80L, 74L))
  expect_equal(en$students$returning$trend$direction, "falling")

  # A college with no semester read says why, and has no line.
  uc <- build_college_page("UC", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed,
                           cp01$dfw, cp01$formats, cp01_opt)
  expect_equal(nrow(uc$students$returning$series), 0L)
  expect_false(is.na(college_line_absent(uc, "returning")))

  # The spring payload is not a fall's.
  swapped <- list(fall = cp01$retention$spring, spring = cp01$retention$fall)
  expect_error(build_college_page("AS", test_dims, cp01$majors, swapped, cp01$enrollment, cp01$gen_ed,
                                  cp01$dfw, cp01$formats, cp01_opt), "reads spring terms")
})

test_that("the courses' lines are the census series, DFW Rates' college line and its formats", {
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed, cp01$dfw,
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

test_that("its Gen Ed courses at census are a line an area, and only its listed courses count", {
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed,
                             cp01$dfw, cp01$formats, cp01_opt)
  g <- page$courses$gen_ed
  # SOSC's Gen Ed courses in the springs: area 4 is ANTH 1140, ANTH 2175 and
  # PSYC 1110; its other courses (ANTH 480, ANTH 490, PSYC 2210) are not on
  # the list, and POLS 1110 is taught at Gallup. Area 3's one course, ANTH
  # 2190C, is on the schedule with no class list: no census, so no line.
  expect_equal(g$lines, "4: Soc/Behav Sci")
  expect_equal(g$series$term, c(202010L, 202110L))
  expect_equal(g$series$value, c(64, 21))
  expect_equal(cp01$gen_ed$series$n_no_class_list[cp01$gen_ed$series$gen_ed_area == "3: Phys/Nat Sci"], c(2L, 1L, 1L))
  expect_equal(college_line_latest(page, "gen_ed")$value, 21)
})

test_that("a part's table puts each line in its own columns, empty where the line has no term", {
  # UC's Fall 2019 marked too small to draw, as a term under min_term_n is.
  dfw <- cp01$dfw
  first <- dfw$by_college$terms$college == "UC" & dfw$by_college$terms$term == 201980L
  dfw$by_college$terms$in_trend[first] <- FALSE
  page <- build_college_page("UC", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed, dfw,
                             cp01$formats, cp01_opt)
  t <- college_line_table(page, "dfw")
  expect_equal(unname(t$lines), "l1")
  expect_equal(t$rows$term, c(202280L, 202180L, 202080L))
  expect_equal(t$rows$l1_k, c(3L, 6L, 9L))

  # Two lines, one missing a term: the formats with Fall 2022's hybrid 0.
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed, cp01$dfw,
                             cp01$formats, cp01_opt)
  t <- college_line_table(page, "online")
  expect_equal(names(t$lines), c("In person", "Online", "Hybrid", "Not classified"))
  expect_equal(t$rows$term, c(202280L, 202180L, 202080L, 201980L))
  expect_equal(t$rows[[paste0(t$lines[["Hybrid"]], "_k")]], c(0L, 40L, 40L, 40L))

  latest <- college_line_latest(page, "online")
  expect_equal(latest$term, rep(202280L, 4))
  expect_equal(latest$line, c("In person", "Online", "Hybrid", "Not classified"))
  # Each figure comes with where its line started and its colour on the chart:
  # Hybrid from 40% in Fall 2019 to 0 in Fall 2022, the third line drawn.
  expect_equal(latest$series, 1:4)
  expect_equal(latest$first_term, rep(201980L, 4))
  hybrid <- latest[latest$line == "Hybrid", ]
  expect_equal(c(hybrid$first_value, hybrid$value), c(40, 0))
  # A line read in two terms: Gen Ed's area 4, 64 in Spring 2020 and 21 in
  # Spring 2021.
  g <- college_line_latest(page, "gen_ed")
  expect_equal(c(g$first_term, g$first_value, g$term, g$value), c(202010, 64, 202110, 21))

  # The card beside each chart is one figure. A rate part's is its first
  # line's latest term with the count behind it, keyed to that line.
  card <- college_line_takeaway(page, "online")
  expect_equal(c(card$term, card$value), c(202280, 30))
  expect_identical(card$reading, "In person")
  expect_identical(card$parts$series, 1L)
  back <- college_line_takeaway(page, "returning")
  expect_equal(c(back$term, back$value), c(202380, 82))
  # A count part's is its lines added together; one line has no parts to list.
  census <- college_line_takeaway(page, "gen_ed")
  expect_equal(c(census$term, census$value), c(202110, 21))
  expect_null(census$parts)

  p <- prepare_college_line_plot_data(page, "enrollment")
  expect_equal(levels(p$line), "Lower division")
  expect_false(any(p$everyone))
})

test_that("the College page refuses what it cannot read", {
  args <- list(test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed, cp01$dfw, cp01$formats,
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
  page <- build_college_page("AS", test_dims, cp01$majors, cp01$retention, cp01$enrollment, cp01$gen_ed, cp01$dfw,
                             cp01$formats, cp01_opt)
  expect_snapshot(format_college_page(page))
  expect_snapshot(lapply(c("majors", "returning", "enrollment", "gen_ed", "dfw", "online"),
                         function(part) unlist(college_page_method_notes(page, part))))
})
