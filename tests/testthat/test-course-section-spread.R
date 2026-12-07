# Course Dynamics > Overview > Grading Across Sections: one course's sections
# against its own DFW rate (features/course-section-spread.R), on scenario
# DF01 (designed_test_data.R): MATH 1220 on ABQ runs three sections of 10
# each fall, 2019 to 2022, with 2,2,2 / 3,3,3 / 0,4,8 / 2,4,10 DFW; one
# section of 30 on EA each fall; one section of 10 on ABQ in Spring 2021.

test_that("the cone reads one course at its own level, and returns each section when asked", {
  s <- get_dfw_section_spread(df_attempts, modifyList(df01_fall_opt, list(course = "MATH 1220", sections = TRUE)))
  # The course's four falls on ABQ, as the every-course run reads them.
  every <- get_dfw_section_spread(df_attempts, df01_fall_opt)
  expect_equal(s$spread_terms, every$spread_terms[every$spread_terms$subject_course == "MATH 1220", ])
  expect_null(every$sections)
  expect_null(every$read_terms)
  # Its eight campus-terms with a fall attempt (four on ABQ, four on EA).
  expect_identical(s$meta$n_course_terms, 8L)
  expect_identical(nrow(s$read_terms), 4L)

  sec <- s$sections
  expect_identical(nrow(sec), 12L)
  # Each section comes back with who taught it; the spreads name no one.
  expect_false(any(grepl("instructor", c(names(s$spread_terms), names(s$read_terms), names(s$spread_courses)))))
  expect_identical(sort(unique(sec$instructor_name)), c("Abbott, Ada", "Baker, Ben", "Cole, Cy"))
  f21 <- sec[sec$term == 202180L, ]
  # Fall 2021: 0, 4 and 8 of 10 around a course rate of 40%. Chance gives a
  # section of 10 a range of 40 +/- 1.96 * sqrt(.4 * .6 / 10), about 9.6 to
  # 70.4: the highest and lowest sections are outside it.
  half <- 100 * stats::qnorm(0.975) * sqrt(0.4 * 0.6 / 10)
  expect_equal(f21$dfw_pct, c(80, 40, 0))
  expect_equal(f21$course_dfw_pct, rep(40, 3))
  expect_equal(c(f21$band_lo[1], f21$band_hi[1]), c(40 - half, 40 + half))
  expect_identical(f21$position, c("above", "within", "below"))
  # Section c (8 of 10) is Cole's, b Baker's, a (0 of 10) Abbott's.
  expect_identical(f21$instructor_name, c("Cole, Cy", "Baker, Ben", "Abbott, Ada"))
  # Fall 2019: 2 of 10 in each section, every one at the course's rate.
  expect_identical(sec$position[sec$term == 201980L], rep("within", 3))
  # Fall 2022: 2, 4 and 10 of 10 around 53.3%: the band stops at 100.
  f22 <- sec[sec$term == 202280L, ]
  expect_identical(f22$position, c("above", "within", "below"))
  expect_lte(max(f22$band_hi), 100)

  # A named course is read at its own level: HIST 3010 is upper division,
  # outside the dashboard's default scope, and has one section of 10.
  upper <- modifyList(df01_fall_opt, list(course = "HIST 3010", sections = TRUE))
  expect_identical(nrow(prepare_dfw_attempts(df_attempts, upper)), 10L)
  expect_false("HIST 3010" %in% prepare_dfw_attempts(df_attempts, df01_fall_opt)$subject_course)
  one <- get_dfw_section_spread(df_attempts, upper)
  expect_identical(c(nrow(one$sections), nrow(one$read_terms), one$meta$n_course_terms), c(0L, 0L, 1L))

  # The change: every MATH 1220 ABQ Fall 2019 attempt passes, so that term's
  # rate is 0. It has no spread to read, and it is still a term read, its
  # sections returned at the course's rate.
  none_fail <- df_attempts
  fall_2019 <- none_fail$subject_course == "MATH 1220" & none_fail$campus == "ABQ" & none_fail$term == 201980L
  none_fail$outcome_category[fall_2019] <- "pass"
  none_fail$final_grade[fall_2019] <- "A"
  z <- get_dfw_section_spread(none_fail, modifyList(df01_fall_opt, list(course = "MATH 1220", sections = TRUE)))
  expect_identical(c(nrow(z$read_terms), nrow(z$spread_terms), z$meta$n_without_spread), c(4L, 3L, 1L))
  expect_identical(z$sections$position[z$sections$term == 201980L], rep("within", 3))
  # The page's rows for it: drawn, counted, and no points apart.
  p0 <- build_course_section_spread(none_fail, list(course = "MATH 1220", data_edges = df01_edges))
  expect_identical(p0$terms$term, c(201980L, 202080L, 202180L, 202280L))
  expect_identical(p0$terms$n_small_sections, rep(0L, 4))
  expect_identical(is.na(p0$terms$spread_pts), c(TRUE, FALSE, FALSE, FALSE))
  expect_identical(section_strip_data(p0, "fall")$rows[4], "Fall 2019")

  # The change: Fall 2021's section a is unstaffed as Banner writes it, two
  # of section b's attempts are a second instructor's, and Fall 2022's
  # section c carries the CRN Fall 2021's section b had (a registrar uses a
  # CRN again in another term). A placeholder is no name, a section two
  # people taught names both, and a section is named for its own term only.
  staffed <- df_attempts
  f21_abq <- staffed$subject_course == "MATH 1220" & staffed$campus == "ABQ" & staffed$term == 202180L
  staffed$instructor_name[f21_abq & staffed$crn == "DFMATHABQ2180a"] <- "NA, NA"
  staffed$instructor_name[which(f21_abq & staffed$crn == "DFMATHABQ2180b")[1:2]] <- "Avery, Al"
  staffed$crn[staffed$crn == "DFMATHABQ2280c"] <- "DFMATHABQ2180b"
  st <- get_dfw_section_spread(staffed, modifyList(df01_fall_opt, list(course = "MATH 1220", sections = TRUE)))$sections
  expect_identical(st$instructor_name[st$term == 202180L], c("Cole, Cy", "Avery, Al; Baker, Ben", NA))
  expect_identical(st$crn[st$term == 202280L][1], "DFMATHABQ2180b")
  expect_identical(st$instructor_name[st$term == 202280L], c("Cole, Cy", "Baker, Ben", "Abbott, Ada"))
  # No instructor recorded at all (ENGL 1110) is NA, not an error.
  engl <- get_dfw_section_spread(df_attempts, modifyList(df01_fall_opt, list(course = "ENGL 1110", sections = TRUE)))
  expect_true(nrow(engl$sections) == 16L && all(is.na(engl$sections$instructor_name)))

  # Nothing in scope is said, not returned as an empty answer.
  expect_error(get_dfw_section_spread(df_attempts, list(term_type = "summer", course = "MATH 1220",
                                                        data_edges = df01_edges)),
               "no attempt is in scope")
})

test_that("a course's terms, sections and average spread come back term type by term type", {
  p <- build_course_section_spread(df_attempts, list(course = "MATH 1220", data_edges = df01_edges))
  expect_s3_class(p, "course_section_spread")
  # Four falls on ABQ are read. Spring 2021 has one section and EA one a fall:
  # counted among the course's terms, and not read. The course never ran in a
  # summer, which is not asked.
  t <- p$terms
  expect_identical(t$term, c(201980L, 202080L, 202180L, 202280L))
  expect_identical(unique(t$term_type), "fall")
  expect_identical(unique(t$campus), "ABQ")
  expect_identical(t$n_sections, rep(3L, 4))
  expect_equal(t$dfw_pct, c(20, 30, 40, 160 / 3))
  expect_equal(t$lo_pct, c(20, 30, 0, 20))
  expect_equal(t$hi_pct, c(20, 30, 80, 100))
  expect_identical(t$n_above, c(0L, 0L, 1L, 1L))
  expect_identical(t$n_below, c(0L, 0L, 1L, 1L))
  expect_equal(t$spread_pts[1:3], c(0, 0, sqrt(1360)))
  expect_identical(p$meta$n_course_terms, 9L)
  expect_identical(nrow(p$sections), 12L)

  s <- p$summary
  expect_identical(nrow(s), 1L)
  expect_identical(c(s$term_type, s$campus, s$direction), c("fall", "ABQ", "rising"))
  expect_equal(c(s$terms_read, s$lo_pct, s$hi_pct), c(4, 17.5, 57.5))
  every <- get_dfw_section_spread(df_attempts, df01_fall_opt)$spread_courses
  expect_equal(s$spread_pts, every$spread_pts[every$subject_course == "MATH 1220"])

  # The page's campus filter: EA runs one section a fall, so nothing is read.
  ea <- build_course_section_spread(df_attempts, list(course = "MATH 1220", campus = "EA", data_edges = df01_edges))
  expect_identical(c(nrow(ea$terms), nrow(ea$sections), nrow(ea$summary), ea$meta$n_course_terms), c(0L, 0L, 0L, 4L))
  expect_error(build_course_section_spread(df_attempts, list(data_edges = df01_edges)), "must name the course")
  expect_error(build_course_section_spread(df_attempts, list(course = "MATH 1220", term_types = "winter")),
               "term_types must be among")
})

test_that("the chart's rows, the table and the finding are the term type shown", {
  p <- build_course_section_spread(df_attempts, list(course = "MATH 1220", data_edges = df01_edges))
  strip <- section_strip_data(p, "fall")
  # Newest term first; one campus and one course, so a row is its term.
  expect_identical(strip$rows, c("Fall 2022", "Fall 2021", "Fall 2020", "Fall 2019"))
  expect_identical(nrow(strip$sections), 12L)
  expect_identical(as.integer(table(strip$sections$position)), c(2L, 8L, 2L))
  # A dot names no one unless asked: the module asks when the instructor
  # gate is open. A section's CRN is never written.
  expect_false(any(grepl("CRN|DFMATH|Taught by|Abbott|Baker|Cole|instructor", strip$sections$hover)))
  expect_false(any(grepl("instructor", names(strip$sections))))
  named <- section_strip_data(p, "fall", with_instructor = TRUE)
  expect_true(all(grepl("<br>Taught by (Abbott, Ada|Baker, Ben|Cole, Cy)<br>", named$sections$hover)))
  expect_false(any(grepl("CRN|DFMATH", named$sections$hover)))
  expect_identical(named$course_terms$hover, strip$course_terms$hover)
  expect_identical(named$sections[c("row", "dfw_pct", "n_attempts", "position")],
                   strip$sections[c("row", "dfw_pct", "n_attempts", "position")])
  # A section with no instructor recorded says so, when asked.
  engl <- build_course_section_spread(df_attempts, list(course = "ENGL 1110", data_edges = df01_edges))
  expect_true(all(grepl("<br>No instructor recorded<br>", section_strip_data(engl, "fall", with_instructor = TRUE)$sections$hover)))

  # The sections with who taught them, newest term and highest rate first:
  # what the gated table lists.
  taught <- section_instructor_table(p, "fall")
  expect_identical(nrow(taught), 12L)
  expect_identical(taught$term[c(1, 4, 12)], c("Fall 2022", "Fall 2021", "Fall 2019"))
  expect_identical(taught$instructor[1:6], c("Cole, Cy", "Baker, Ben", "Abbott, Ada", "Cole, Cy", "Baker, Ben", "Abbott, Ada"))
  expect_equal(c(taught$n_attempts[4], taught$n_dfw[4], taught$dfw_pct[4], taught$course_dfw_pct[4]), c(10, 8, 80, 40))
  expect_identical(taught$position[4:6], unname(SECTION_POSITION_LABELS[c("above", "within", "below")]))
  expect_false("crn" %in% names(taught))
  expect_true(all(is.na(section_instructor_table(engl, "fall")$instructor)))
  expect_identical(nrow(section_instructor_table(p, "spring")), 0L)
  # A term type with nothing read draws nothing, and "all" is every type.
  expect_identical(section_strip_data(p, "spring")$rows, character())
  expect_identical(section_strip_data(p, "all")$rows, strip$rows)

  table <- section_term_table(p, "fall")
  expect_identical(table$term, strip$rows)
  expect_identical(c(table$n_above[1], table$n_below[1], table$n_sections[1]), c(1L, 1L, 3L))
  expect_identical(nrow(section_term_table(p, "summer")), 0L)

  # One finding a series: the fall terms on ABQ, with the spread fall by fall.
  f <- section_spread_findings(p, "all")
  expect_identical(c(f$label, nrow(f)), c("Fall terms", "1"))
  expect_identical(f$terms_read, 4L)
  expect_equal(c(f$spread_pts, f$lo_pct, f$hi_pct), c(p$summary$spread_pts, 17.5, 57.5))
  expect_equal(f$series[[1]], p$terms$spread_pts)
  expect_identical(f$series_terms[[1]], p$terms$term)
  expect_identical(nrow(section_spread_findings(p, "spring")), 0L)
  expect_error(section_strip_data(p, "winter"), "term_type must be")
  expect_error(section_strip_data(list(), "fall"), "must come from build_course_section_spread")

  built <- plotly::plotly_build(plot_section_strip(strip))$x
  expect_identical(vapply(built$data, `[[`, character(1), "name"),
                   c("The course's rate that term", unname(SECTION_POSITION_LABELS)))
  expect_identical(unlist(built$layout$yaxis$categoryarray), rev(strip$rows))
  expect_error(plot_section_strip(strip["rows"]), "strip lacks course_terms, sections")
})

test_that("the section's words: the finding and what a dot says", {
  testthat::local_edition(3)
  p <- build_course_section_spread(df_attempts, list(course = "MATH 1220", data_edges = df01_edges))
  expect_snapshot({
    f <- section_spread_findings(p, "fall")
    cat(f$label, f$direction, sep = "\n")
    strip <- section_strip_data(p, "fall")
    cat(gsub("<br>", "\n", strip$course_terms$hover[1]), "\n")
    cat(gsub("<br>", "\n", strip$sections$hover[1]), "\n")
    named <- section_strip_data(p, "fall", with_instructor = TRUE)
    cat(gsub("<br>", "\n", named$sections$hover[1]), "\n")
  })
})

# Course Dynamics > DFW > Instructors Term by Term: the same cone with an
# instructor as the unit, on HIST 3110 ABQ (designed_test_data.R, DF01): each
# fall Dalton teaches sections a and b (20 each), Ellis c (40), Flores d (40),
# and section e (10) has no instructor recorded. The gap closes fall by fall:
# Dalton 10, 15, 20, 30%; Ellis 50, 45, 40, 30%; Flores 30% every fall.

test_that("an instructor's sections are pooled, and attempts with no instructor are left out and counted", {
  hist_fall <- modifyList(df01_fall_opt, list(course = "HIST 3110", sections = TRUE))
  by_instructor <- get_dfw_section_spread(df_attempts, modifyList(hist_fall, list(unit = "instructor")))
  t <- by_instructor$read_terms
  expect_identical(t$term, c(201980L, 202080L, 202180L, 202280L))
  expect_identical(t$n_sections, rep(3L, 4))
  expect_identical(t$n_attempts, rep(120L, 4))
  expect_identical(t$n_unattributed, rep(10L, 4))
  expect_identical(by_instructor$meta$n_unattributed, 40L)
  expect_identical(by_instructor$meta$unit, "instructor")
  expect_equal(t$dfw_pct, rep(30, 4))
  # Each fall's weight is 120 - 3 * 40^2 / 120 = 80, a unit of 30 * 70 / 80
  # squared points. Measured: 400, 225, 100, 0; chance alone 2 units, 52.5.
  expect_equal(t$observed_var, c(400, 225, 100, 0))
  expect_equal(t$chance_var, rep(52.5, 4))
  expect_equal(t$spread_var, c(347.5, 172.5, 47.5, -52.5))
  expect_equal(t$observed_pts, c(20, 15, 10, 0))
  expect_equal(t$chance_pts, rep(sqrt(52.5), 4))
  expect_equal(t$spread_pts, c(sqrt(347.5), sqrt(172.5), sqrt(47.5), 0))
  # They add as squares, never as points.
  expect_equal(t$observed_pts[1:3]^2, t$chance_pts[1:3]^2 + t$spread_pts[1:3]^2)
  c1 <- by_instructor$spread_courses
  expect_equal(c(c1$observed_var, c1$chance_var, c1$spread_var), c(181.25, 52.5, 128.75))
  expect_identical(c1$direction, "falling")

  # Fall 2019: Dalton's two sections (0 and 4 of 20) are one rate, 4 of 40.
  sec <- by_instructor$sections[by_instructor$sections$term == 201980L, ]
  expect_identical(sec$instructor_name, c("Ellis, Eve", "Flores, Fay", "Dalton, Dee"))
  expect_identical(sec$n_crns, c(1L, 1L, 2L))
  expect_identical(sec$n_attempts, rep(40L, 3))
  expect_equal(sec$dfw_pct, c(50, 30, 10))
  expect_identical(sec$position, c("above", "within", "below"))
  expect_false("crn" %in% names(sec))

  # By section the same fall is five rates: Dalton's 0 and 20%, and section e.
  by_section <- get_dfw_section_spread(df_attempts, hist_fall)
  s19 <- by_section$sections[by_section$sections$term == 201980L, ]
  expect_identical(nrow(s19), 5L)
  expect_equal(sort(s19$dfw_pct), c(0, 20, 30, 50, 50))
  expect_false("n_unattributed" %in% names(by_section$read_terms))
  expect_identical(by_section$meta$n_unattributed, NA_integer_)
  expect_error(get_dfw_section_spread(df_attempts, modifyList(hist_fall, list(unit = "course"))),
               "must be \"section\" or \"instructor\"")

  # The page's opt-in grade rule: a D passes, so Fall 2019's DFW grades,
  # cycling F, W, D, lose their Ds: Ellis 14 of 40, Flores 8, Dalton 3.
  opt_in <- get_dfw_section_spread(df_attempts, modifyList(hist_fall, list(
    unit = "instructor", passing_grades = GRADES_PASS_SUB_C_OPT_IN)))
  expect_equal(opt_in$sections$dfw_pct[opt_in$sections$term == 201980L], c(35, 20, 7.5))
})

test_that("each term's gap beyond chance is drawn beside what chance alone gives", {
  p <- build_course_section_spread(df_attempts, list(course = "HIST 3110", data_edges = df01_edges,
                                                     unit = "instructor"))
  expect_identical(p$meta$unit, "instructor")
  expect_identical(p$meta$n_unattributed, 40L)
  expect_identical(section_spread_default_type(p), "fall")

  lines <- section_spread_lines(p, "fall")
  expect_identical(lines$when, c("Fall 2019", "Fall 2020", "Fall 2021", "Fall 2022"))
  expect_identical(lines$series, rep("", 4))
  expect_equal(lines$spread_pts, c(sqrt(347.5), sqrt(172.5), sqrt(47.5), 0))
  expect_equal(lines$chance_pts, rep(sqrt(52.5), 4))
  expect_identical(lines$n_above, c(1L, 1L, 0L, 0L))
  expect_identical(lines$direction, rep("falling", 4))
  expect_error(section_spread_lines(p, "all"), "within one term type")
  expect_identical(nrow(section_spread_lines(p, "spring")), 0L)

  # Pooled over the four falls: 11.3 points beyond chance against 7.2 from
  # chance alone, so most of the difference is more than chance.
  f <- section_spread_findings(p, "fall")
  expect_equal(c(f$spread_pts, f$chance_pts), c(sqrt(128.75), sqrt(52.5)))
  expect_identical(f$verdict, "beyond_chance")
  # 128.75 of 181.25 squared points is beyond chance: 71%, past two thirds.
  # A gap of 6.2 beside 5.9 is about half (52%), 3 beside 7 mostly chance
  # (16%), and 11 beside 7 most (71%).
  expect_identical(section_spread_verdict(c(0, 3, 6.2, 11, NA), c(7, 7, 5.9, 7, 7)),
                   c("chance", "mostly_chance", "about_half", "beyond_chance", NA))

  # The table behind it: the attempts with no instructor, by term.
  table <- section_term_table(p, "fall")
  expect_identical(table$n_unattributed, rep(10L, 4))
  expect_equal(table$chance_pts, rep(sqrt(52.5), 4))
  taught <- section_instructor_table(p, "fall")
  expect_identical(taught$n_crns[taught$term == "Fall 2019"], c(1L, 1L, 2L))

  # A dot is an instructor, named only when asked; the axis says so.
  strip <- section_strip_data(p, "fall")
  expect_identical(strip$axis_title, "Instructor's DFW rate")
  expect_false(any(grepl("Dalton|Ellis|Flores|Taught by|DFHIST", strip$sections$hover)))
  named <- section_strip_data(p, "fall", with_instructor = TRUE)
  expect_true(any(grepl("<br>Taught by Dalton, Dee<br>Their 40 students in 2 sections", named$sections$hover)))

  built <- plotly::plotly_build(plot_section_spread_lines(lines, "instructor"))$x
  expect_identical(vapply(built$data, `[[`, character(1), "name"),
                   c("Gap beyond chance · falling", "What chance alone gives classes this size"))
  expect_identical(unlist(built$layout$xaxis$categoryarray), lines$when)
  expect_error(plot_section_spread_lines(lines[0, ]), "no term to draw")

  # The tab's opt-in grade rule reaches the view: Fall 2019 loses its Ds
  # (Ellis 14 of 40, Flores 8, Dalton 3), so the instructors read closer.
  o <- build_course_section_spread(df_attempts, list(course = "HIST 3110", data_edges = df01_edges,
                                                     unit = "instructor", passing_grades = GRADES_PASS_SUB_C_OPT_IN))
  expect_equal(o$sections$dfw_pct[o$sections$term == 201980L], c(35, 20, 7.5))
  expect_error(plot_section_spread_lines(lines["when"]), "lines lack")

  # The opening term type is the one with the most students: MATH 1220 ran
  # four falls of sections and one spring.
  m <- build_course_section_spread(df_attempts, list(course = "MATH 1220", data_edges = df01_edges))
  expect_identical(m$meta$n_attempts_by_type[["fall"]] > m$meta$n_attempts_by_type[["spring"]], TRUE)
  expect_identical(section_spread_default_type(m), "fall")
  ea <- build_course_section_spread(df_attempts, list(course = "MATH 1220", campus = "EA", data_edges = df01_edges))
  expect_identical(section_spread_default_type(ea), NA_character_)
  expect_error(build_course_section_spread(df_attempts, list(course = "HIST 3110", unit = "course")),
               "must be \"section\" or \"instructor\"")
})

test_that("the instructors' gap as text", {
  testthat::local_edition(3)
  p <- build_course_section_spread(df_attempts, list(course = "HIST 3110", data_edges = df01_edges,
                                                     unit = "instructor"))
  expect_snapshot(cat(format_course_section_spread(p, "fall"), sep = "\n"))
})
