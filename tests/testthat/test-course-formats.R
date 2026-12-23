# Tests for Bird's Eye > Course Formats: the DFW series grouped by a section's
# format (R/cones/dfw-term-series.R), the payload (R/features/course-formats.R)
# and what the page draws (R/features/course-formats-view.R), on DF01 with a
# format on every section (df_format_attempts, df_format_sections).

test_that("the series reads each length of section apart", {
  s <- get_dfw_term_series(df_format_attempts, df01_fall_opt, "length_format",
                           sections = df_format_sections, formats = section_formats_sf)
  of <- function(format) s$terms[s$terms$length_format == format, ]
  expect_equal(of("Full term")$n_attempts, rep(90L, 4))
  expect_equal(of("Full term")$n_dfw, c(16L, 30L, 20L, 34L))
  expect_equal(of("Second half")$n_attempts, rep(40L, 4))
  expect_equal(of("Second half")$n_dfw, c(13L, 12L, 11L, 10L))
  expect_equal(round(of("Second half")$dfw_pct, 1), c(32.5, 30, 27.5, 25))
  # Ten attempts a fall: counted, and under the floor a line needs.
  expect_equal(of("First half")$n_dfw, c(3L, 2L, 1L, 1L))
  expect_false(any(of("First half")$in_trend))
  # The formats add to the scope: nothing is counted twice or dropped.
  whole <- get_dfw_term_series(df_format_attempts, df01_fall_opt)$terms
  expect_equal(as.integer(tapply(s$terms$n_attempts, s$terms$term, sum)), whole$n_attempts)
  expect_equal(as.integer(tapply(s$terms$n_dfw, s$terms$term, sum)), whole$n_dfw)
  expect_equal(nrow(s$meta$format_gaps), 0L)
})

test_that("the series reads each delivery apart, and names what it could not classify", {
  s <- get_dfw_term_series(df_format_attempts, df01_fall_opt, "delivery_format",
                           sections = df_format_sections, formats = section_formats_sf)
  of <- function(format) s$terms[s$terms$delivery_format == format, ]
  expect_equal(of("In person")$n_dfw, c(12L, 14L, 16L, 18L))
  expect_equal(of("In person")$n_attempts, rep(50L, 4))
  expect_equal(of("Online")$n_attempts, c(40L, 50L, 50L, 50L))
  expect_equal(of("Online")$n_dfw, c(13L, 14L, 12L, 11L))
  expect_equal(of("Hybrid")$term, c(201980L, 202080L, 202180L))
  expect_equal(of("Hybrid")$n_dfw, c(4L, 16L, 4L))
  # Fall 2019's section the schedule does not hold, and Fall 2022's SL section.
  expect_equal(of("Not classified")$term, c(201980L, 202280L))
  expect_equal(of("Not classified")$n_attempts, c(10L, 40L))
  expect_equal(of("Not classified")$n_dfw, c(3L, 16L))
  gaps <- s$meta$format_gaps
  expect_equal(gaps$axis, c("delivery", "delivery"))
  expect_equal(gaps$code, c("SL", NA))
  expect_equal(gaps$n, c(40L, 10L))
  # Fifty attempts a fall: a climb of 12 points over four falls is within what
  # chance moves a rate of that size, so neither line is called a trend.
  trend <- function(format) s$trend$direction[s$trend$delivery_format == format]
  expect_equal(trend("In person"), "steady")
  expect_equal(trend("Online"), "steady")
  expect_equal(trend("Hybrid"), "too_few_terms")
})

test_that("a format column needs the schedule and the format file", {
  expect_error(get_dfw_term_series(df_format_attempts, df01_fall_opt, "length_format"), "cedar_sections")
  expect_error(get_dfw_term_series(df_format_attempts, df01_fall_opt, "delivery_format",
                                   sections = df_format_sections), "CEDAR_SECTION_FORMATS")
})

test_that("the page's last term sets each format's attempts beside its DFW grades", {
  p <- df_formats()
  length_rows <- course_format_latest_table(p, "length")
  expect_equal(length_rows$term, 202280L)
  expect_equal(length_rows$rows$length_format, c("Full term", "Second half", "First half"))
  expect_equal(length_rows$rows$n_attempts, c(90L, 40L, 10L))
  expect_equal(round(length_rows$rows$share_attempts, 4), c(0.6429, 0.2857, 0.0714))
  # First half is under the floor: its attempts, and no DFW figure.
  expect_equal(length_rows$rows$n_dfw, c(34L, 10L, NA))
  expect_equal(round(length_rows$rows$dfw_pct, 1), c(37.8, 25, NA))
  expect_equal(length_rows$n_small, 1L)
  delivery_rows <- course_format_latest_table(p, "delivery")$rows
  expect_equal(delivery_rows$delivery_format, c("In person", "Online", "Not classified"))
  expect_equal(delivery_rows$n_dfw, c(18L, 11L, 16L))
  expect_equal(round(delivery_rows$share_dfw, 4), c(0.4, 0.2444, 0.3556))
})

test_that("each format's share of a term adds to the whole term", {
  shares <- course_format_share_table(df_formats(), "delivery")
  expect_equal(as.numeric(tapply(shares$share, shares$term, sum)), rep(1, 4))
  fall19 <- shares[shares$term == 201980L, ]
  expect_equal(as.character(fall19$delivery_format), c("In person", "Online", "Hybrid", "Not classified"))
  expect_equal(fall19$n_attempts, c(50L, 40L, 40L, 10L))
  expect_equal(round(fall19$share, 4), c(0.3571, 0.2857, 0.2857, 0.0714))
  plot_rows <- prepare_course_format_share_plot_data(df_formats(), "length")
  expect_equal(levels(plot_rows$format), c("Full term", "First half", "Second half"))
})

test_that("a format's line needs a term over the floor, and its trend four of them", {
  p <- df_formats()
  trend <- course_format_trend_table(p, "delivery")
  expect_equal(trend$label, c("In person", "Online", "Hybrid", "Not classified"))
  expect_equal(trend$direction, c("steady", "steady", "too_few_terms", "too_few_terms"))
  expect_equal(round(trend$first_pct, 1), c(24, 32.5, 10, 40))
  expect_equal(round(trend$last_pct, 1), c(36, 22, 10, 40))
  # First half never reaches the floor, so it has no line.
  expect_equal(course_format_trend_table(p, "length")$label, c("Full term", "Second half"))
  lines <- prepare_course_format_rate_plot_data(p, "length")
  expect_equal(levels(lines$line), c("Full term", "Second half", "Every student"))
  expect_equal(lines$n_dfw[lines$line == "Every student"], c(32L, 44L, 32L, 45L))
  expect_equal(unique(lines$everyone[lines$line == "Every student"]), TRUE)
  # Not classified has one fall over the floor (Fall 2022): listed in the
  # trend table above, and not drawn as a line of one point.
  expect_equal(levels(prepare_course_format_rate_plot_data(p, "delivery")$line),
               c("In person", "Online", "Hybrid", "Every student"))
})

test_that("length and delivery together count each cell once and hold back a small cell's rate", {
  t <- course_format_crossed_table(df_formats())
  expect_equal(t$term, 202280L)
  expect_equal(unname(t$deliveries), c("In person", "Online", "Not classified"))
  expect_equal(t$rows$length_format, c("Full term", "First half", "Second half"))
  expect_equal(t$rows$n_f1, c(50L, 0L, 0L))
  expect_equal(t$rows$n_f2, c(0L, 10L, 40L))
  expect_equal(t$rows$n_f3, c(40L, 0L, 0L))
  expect_equal(round(t$rows$pct_f1, 1), c(36, NA, NA))
  # First half online has ten attempts: counted, no rate.
  expect_equal(round(t$rows$pct_f2, 1), c(NA, NA, 25))
  expect_equal(round(t$rows$pct_f3, 1), c(40, NA, NA))
})

test_that("who takes each format is a share of the format's attempts, not of the group's", {
  p <- df_formats()
  t <- course_format_who_table(p, "length")
  # First half (ten attempts) is under the floor and has no column.
  expect_equal(unname(t$formats), c("Full term", "Second half"))
  expect_equal(t$rows$student_group, c("New students", "Sophomore"))
  expect_equal(t$rows$all, c(0.5, 0.5))
  expect_equal(t$rows$f1, c(0.5, 0.5))
  expect_equal(t$rows$f2, c(0.5, 0.5))
  expect_equal(t$n_small, 0L)
  # Groups under the share are one row together, and each column still adds to 1.
  folded <- course_format_who_table(p, "length", min_share = 0.6)
  expect_equal(folded$rows$student_group, "2 smaller groups together")
  expect_equal(c(folded$rows$all, folded$rows$f1, folded$rows$f2), c(1, 1, 1))
  expect_equal(folded$n_small, 2L)
})

test_that("which majors take each kind of section, beside the same majors in the usual kind", {
  p <- df_formats()
  # The series by major is the last term's, and adds to the series by format:
  # nothing counted twice or dropped.
  by_major <- p$by$length$major$terms
  by_format <- p$by$length$format$terms[p$by$length$format$terms$term == 202280L, ]
  expect_identical(unique(by_major$term), 202280L)
  expect_equal(as.integer(tapply(by_major$n_attempts, by_major$length_format, sum)),
               as.integer(tapply(by_format$n_attempts, by_format$length_format, sum)))
  t <- course_format_major_table(p, "length")
  # First half (ten attempts) is under the floor; the full term is the usual kind.
  expect_identical(unname(t$formats), "Second half")
  expect_identical(t$reference, "Full term")
  expect_identical(t$n_reference, 90L)
  expect_identical(t$rows$major_label, c("Psychology (PSY)", "Anthropology (pre-major, FANT)", COURSE_FORMAT_OTHER_MAJORS,
                                         STUDENT_TERM_NO_MAJOR))
  expect_identical(t$rows$n_attempts, c(26L, 10L, 4L, 0L))
  # All other majors holds HIST (4) here and BIOL, ENGL and ANTH in the full term.
  expect_identical(t$rows$n_reference, c(10L, 0L, 60L, 20L))
  expect_equal(c(sum(t$rows$share), sum(t$rows$reference_share)), c(1, 1))
  expect_equal(round(t$rows$gap, 1), c(53.9, 25, -56.7, -22.2))
  # Under a lower floor HIST is a row of its own.
  low <- course_format_major_table(p, "length", min_n = 4L)
  expect_identical(low$rows$major, c("PSY", "FANT", "HIST", COURSE_FORMAT_OTHER_MAJORS, STUDENT_TERM_NO_MAJOR))
  # By delivery, online beside in person; PSYC 1110's unclassified sections are no kind of section.
  d <- course_format_major_table(p, "delivery")
  expect_identical(c(unname(d$formats), d$reference), c("Online", "In person"))
  expect_identical(d$rows$major, c("PSY", "ANTH", "FANT", COURSE_FORMAT_OTHER_MAJORS))
  expect_identical(d$rows$n_attempts, c(26L, 10L, 10L, 4L))
  expect_identical(d$rows$n_reference, c(0L, 0L, 0L, 50L))
  # No major with thirty attempts: the second half would show one row of every major together, so it is not listed.
  none <- course_format_major_table(p, "length", min_n = 30L)
  expect_length(none$formats, 0L)
  expect_identical(nrow(none$rows), 0L)
  # The chart draws the majors on their own, in the share chart's colour, on one scale for every kind.
  plot <- prepare_course_format_major_plot_data(p, "length", "Second half")
  expect_identical(plot$rows$major, c("PSY", "FANT"))
  shares <- prepare_course_format_share_plot_data(p, "length")
  expect_identical(plot$colors[["format"]], unname(course_format_colors(levels(shares$format))[["Second half"]]))
  expect_equal(plot$range, shared_axis_range(100 * c(plot$rows$share, plot$rows$reference_share), pad = 0.25,
                                             limits = c(0, 100)))
  expect_error(prepare_course_format_major_plot_data(p, "length", "First half"), "format is one of")
})

test_that("where each format is taught is a share of the college's attempts", {
  t <- course_format_where_table(df_formats(), "length")
  expect_equal(unname(t$formats), c("Full term", "First half", "Second half"))
  expect_equal(t$rows$n_attempts, c(100L, 40L))
  expect_equal(t$rows$f1, c(0.7, 0.5))
  expect_equal(t$rows$f2, c(0, 0.25))
  expect_equal(t$rows$f3, c(0.3, 0.25))
  expect_equal(rowSums(t$rows[c("f1", "f2", "f3")]), c(1, 1))
})

test_that("one college's formats, term by term, are its where-taught shares of every term", {
  p <- df_formats()
  s <- course_format_college_series(p, "delivery", "AS")
  # AS's 100 attempts a fall: in person 30, online 30, hybrid 40, until Fall
  # 2022, when its 40 are not classified and hybrid has none (0, not missing).
  hybrid <- s$series[s$series$delivery_format == "Hybrid", ]
  expect_equal(hybrid$term, c(201980L, 202080L, 202180L, 202280L))
  expect_equal(hybrid$k, c(40L, 40L, 40L, 0L))
  expect_equal(unique(s$series$n), 100L)
  expect_equal(s$series$pct, 100 * s$series$k / s$series$n)
  # The latest term matches the page's where-taught table.
  latest <- course_format_where_table(p, "delivery")
  as_row <- latest$rows[latest$rows$unit_name == "College of Arts and Sciences", ]
  last <- s$series[s$series$term == latest$term, ]
  expect_equal(unname(unlist(as_row[names(latest$formats)])),
               last$pct[match(latest$formats, as.character(last$delivery_format))] / 100)
  expect_setequal(as.character(s$trend$delivery_format), levels(droplevels(s$series$delivery_format)))

  # A term is drawn when the college reaches the payload's floor.
  high <- p
  high$meta$min_term_n <- 101L
  expect_equal(nrow(course_format_college_series(high, "delivery", "AS")$series), 0L)
  expect_error(course_format_college_series(p, "colour", "AS"), "axis")
})

test_that("a college chosen reads the courses it offers, and where each is taught by its departments", {
  every <- df_formats()
  as <- df_formats(modifyList(df01_fall_opt, list(college = "AS")))
  expect_equal(as$meta$college, "AS")
  expect_equal(as$meta$college_name, unname(college_code_names(test_dims)[["AS"]]))
  expect_null(every$meta$college)
  # Its attempts are its row of the every-college where-taught series.
  every_where <- every$by$length$where$terms
  expect_equal(as$overall$terms$n_attempts,
               unname(vapply(split(every_where$n_attempts[every_where$college == "AS"],
                                   every_where$term[every_where$college == "AS"]), sum, numeric(1))))
  # Where each is taught: its departments, adding to the college's attempts.
  latest <- course_format_where_table(as, "length")
  expect_equal(latest$unit, "department")
  every_latest <- course_format_where_table(every, "length")
  expect_equal(every_latest$unit, "college")
  expect_equal(sum(latest$rows$n_attempts),
               every_latest$rows$n_attempts[every_latest$rows$unit_name == as$meta$college_name])
  expect_false(any(latest$rows$unit_name %in% every_latest$rows$unit_name))
  expect_true("department_name" %in% names(as$by$delivery$where$terms))
  # The scope bar says whose courses are read; the College page reads the
  # every-college payload only.
  expect_match(describe_course_formats_scope(as)[["Courses"]], as$meta$college_name, fixed = TRUE)
  expect_error(course_format_college_series(as, "delivery", "AS"), "every-college payload")
  expect_error(df_formats(modifyList(df01_fall_opt, list(college = ""))), "college codes")
  # The page's scope carries the college sorted, and its options pass it on.
  scope <- course_formats_page_scope("fall", "ABQ", 201980L, 202280L, "lower", c("UC", "AS"))
  expect_equal(scope$college, c("AS", "UC"))
  expect_equal(course_formats_page_opt(scope, df01_edges)$college, c("AS", "UC"))
})

test_that("the code table lists the file and then what the file does not hold", {
  codes <- course_format_code_table(section_formats_sf, df_formats())
  expect_equal(nrow(codes), 10L)
  expect_equal(codes$code[c(4, 6)], c("(none recorded)", "(none recorded)"))
  expect_equal(tail(codes$code, 2), c("SL", "(no schedule row)"))
  expect_equal(tail(codes$format, 2), rep("Not classified", 2))
  expect_equal(tail(codes$n_unclassified, 2), c(40L, 10L))
  expect_true(all(is.na(codes$n_unclassified[1:8])))
})

test_that("a scope where no format reaches the floor, or nothing is unclassified, still draws", {
  # A floor of 100 attempts a term: full term has 90 a fall, so no format has
  # a line, a rate in the latest term or a column of who takes it.
  thin <- df_formats(modifyList(df01_fall_opt, list(min_term_n = 100L)))
  latest <- course_format_latest_table(thin, "length")
  expect_equal(latest$rows$length_format, "3 smaller groups together")
  expect_equal(latest$rows$n_attempts, 140L)
  expect_true(is.na(latest$rows$dfw_pct))
  expect_equal(nrow(course_format_trend_table(thin, "length")), 0L)
  expect_equal(levels(prepare_course_format_rate_plot_data(thin, "length")$line), "Every student")
  who <- course_format_who_table(thin, "length")
  expect_length(who$formats, 0L)
  expect_equal(names(who$rows), c("student_group", "all"))
  expect_equal(who$rows$all, c(0.5, 0.5))
  crossed <- course_format_crossed_table(thin)
  expect_true(all(is.na(unlist(crossed$rows[grepl("^pct_", names(crossed$rows))]))))
  expect_equal(sum(unlist(crossed$rows[grepl("^n_", names(crossed$rows))])), 140L)
  # Fall 2020 and 2021 hold neither gap (Fall 2019's section the schedule does
  # not hold, Fall 2022's SL): the code table is the file and nothing more.
  whole <- df_formats(modifyList(df01_fall_opt, list(from_term = 202080L, to_term = 202180L)))
  expect_equal(nrow(whole$meta$format_gaps), 0L)
  codes <- course_format_code_table(section_formats_sf, whole)
  expect_equal(nrow(codes), 8L)
  expect_true(all(is.na(codes$n_unclassified)))
})

test_that("a note on the delivery code is shown only when the terms read reach into it", {
  # Fall 2020 is inside the terms the registry marks (delivery-code-pandemic-terms).
  notes <- course_format_delivery_notes(df_formats())
  expect_length(notes, 1L)
  expect_equal(notes, cedar_semantic_caption(Filter(function(e) e$id == "delivery-code-pandemic-terms",
                                                    cedar_data_semantics())))
  after <- df_formats(modifyList(df01_fall_opt, list(from_term = 202180L, to_term = 202280L)))
  expect_length(course_format_delivery_notes(after), 0L)
})

test_that("the page's scope is one course level, and the level is part of what is read", {
  scope <- course_formats_page_scope("fall", c("EA", "ABQ"), "201980", 202280L, "upper")
  expect_equal(scope$level, "upper")
  expect_equal(course_formats_page_opt(scope, df01_edges)$level, "upper")
  expect_error(course_formats_page_scope("fall", "ABQ", 201980L, 202280L, c("lower", "upper")), "one course level")
  expect_error(course_formats_page_scope("fall", "ABQ", 201980L, 202280L, "UG"), "one course level")
  opens_on <- course_formats_default_scope(c("ABQ", "EA"), c(201980L, 202080L, 202180L, 202280L))
  expect_equal(opens_on$level, "lower")
  # Upper division reads other courses: HIST 3010 and 3110, every one full term.
  upper <- df_formats(modifyList(df01_fall_opt, list(level = "upper")))
  expect_equal(upper$meta$level, "upper")
  expect_equal(course_format_latest_table(upper, "length")$rows$length_format, "Full term")
  expect_error(course_format_latest_table(upper, "place"), "axis is one of")
  expect_error(course_format_latest_table(list(), "length"), "build_course_formats")
})

test_that("the same course taught two ways: each card reads its closest match", {
  cmp <- df_format_compare("delivery")
  cards <- course_format_compare_cards(cmp)
  expect_identical(cards$format, c("Online", "Hybrid"))
  # Hybrid (PSYC 1110 alone) is never taught in person: no headline, a reason.
  expect_identical(cards$compared, c(TRUE, FALSE))
  expect_true(is.na(cards$headline[[2]]) && !is.na(cards$note[[2]]))
  # Online's card is the ladder's closest step, the last that keeps half.
  closest <- cmp$ladder[cmp$ladder$format == "Online" & cmp$ladder$closest, ]
  expect_identical(closest$step, "gpa")
  expect_equal(c(cards$actual_pct[[1]], cards$expected_pct[[1]]), c(closest$actual_pct, closest$expected_pct))
  # Its gap says how far chance alone could move it: two of the step's standard errors.
  expect_identical(cards$chance[[1]], rate_gap_chance_words(2 * closest$se, abs(closest$gap) > 2 * closest$se))
  expect_true(is.na(cards$chance[[2]]))
  # The steps name the other part of the format the last step holds.
  steps <- course_format_compare_steps(cmp)
  online <- cmp$ladder[cmp$ladder$format == "Online", ]
  expect_equal(steps$chance[steps$format == "Online"], 2 * online$se)
  expect_identical(steps$beyond[steps$format == "Online"], abs(online$gap) > 2 * online$se)
  expect_identical(steps$label[steps$format == "Online"],
                   c("As they are", "Same course, same term", "+ same standing when the term began",
                     "+ same GPA coming in (closest)", "+ same length of section"))
  by_length <- df_format_compare("length")
  expect_identical(tail(course_format_compare_steps(by_length)$label, 1), "+ same delivery")
  # Second half: 40 of its 160 attempts are in a course also run full term,
  # under half; the card reads that step and says it speaks for those only.
  second <- course_format_compare_cards(by_length)
  second <- second[second$format == "Second half", ]
  course <- by_length$ladder[by_length$ladder$format == "Second half" & by_length$ladder$step == "course", ]
  expect_true(second$compared && second$partial)
  expect_equal(c(second$actual_pct, second$expected_pct), c(course$actual_pct, course$expected_pct))
  expect_false(cards$partial[[1]])
  # The line: Online's four falls, under the format's name alone; by length
  # no term reaches the page's floor of 30 attempts.
  lines <- prepare_course_format_gap_plot_data(cmp)
  expect_identical(lines$term, c(201980L, 202080L, 202180L, 202280L))
  expect_identical(unique(lines$name), "Online")
  expect_identical(nrow(prepare_course_format_gap_plot_data(by_length)), 0L)
  # Courses: the gap, how far chance alone could move it, and whether it is larger.
  courses <- course_format_compare_course_table(cmp)
  expect_equal(round(courses$gap, 1), c(-2.5, -7.0))
  expect_identical(courses$beyond, c(FALSE, FALSE))
  expect_true(all(courses$chance > abs(courses$gap)))
  # Upper division is all full term in person: nothing to compare, no error.
  upper <- df_format_compare("length", modifyList(df01_fall_opt, list(level = "upper")))
  expect_identical(nrow(course_format_compare_cards(upper)), 0L)
  expect_identical(nrow(course_format_compare_steps(upper)), 0L)
  expect_identical(nrow(prepare_course_format_gap_plot_data(upper)), 0L)
  expect_error(course_format_compare_cards(df_formats()), "get_course_format_comparison")
})

test_that("the page leaves out the sections kept for a program's own students, and keeps the course's others", {
  # The hybrid code marked as a program's own sections: PSYC 1110's section in
  # Fall 2019, 2020 and 2021, 40 attempts each. Its Fall 2022 section carries
  # SL, a code the file does not hold, and stays (Not classified).
  marked <- transform(section_formats_sf, program_only = axis == "delivery" & code == "HYB")
  opt <- c(df01_fall_opt, list(program_only = "leave_out"))
  p <- build_course_formats(df_format_attempts, df_format_sections, df_format_student_terms, test_dims, marked, opt)
  expect_identical(p$meta$program_only_left_out, list(n_attempts = 120L, n_sections = 3L))
  expect_identical(p$overall$terms$n_attempts, c(100L, 100L, 100L, 140L))
  delivery <- p$by$delivery$format$terms
  expect_false("Hybrid" %in% as.character(delivery$delivery_format))
  expect_identical(delivery$n_attempts[delivery$delivery_format == "Not classified" & delivery$term == 202280L], 40L)
  # Every series of the payload reads the same attempts: no format, by length
  # or by delivery, each adds to the same total a term.
  by_length <- p$by$length$format$terms
  expect_identical(as.integer(tapply(by_length$n_attempts, by_length$term, sum)), c(100L, 100L, 100L, 140L))
  expect_identical(as.integer(tapply(delivery$n_attempts, delivery$term, sum)), c(100L, 100L, 100L, 140L))
  # The same course compared two ways reads the same scope.
  cmp <- get_course_format_comparison(df_format_attempts, df_format_sections, df_format_student_terms, marked,
                                      c(opt, list(axis = "delivery")))
  expect_identical(cmp$focal, "Online")
  expect_identical(cmp$meta$program_only_left_out, list(n_attempts = 120L, n_sections = 3L))
  # Read by default, as DFW Rates reads them, every section is kept.
  kept <- df_formats()
  expect_null(kept$meta$program_only_left_out)
  expect_identical(kept$overall$terms$n_attempts, rep(140L, 4))
  expect_false("Left out" %in% names(describe_course_formats_scope(kept)))
  # The page's own options leave them out.
  expect_identical(course_formats_page_opt(list(level = "lower"), df01_edges)$program_only, "leave_out")
  # A scope with nothing but a program's own sections stops, and so does a
  # choice the page does not know.
  every <- transform(section_formats_sf, program_only = axis == "delivery")
  expect_error(build_course_formats(df_format_attempts, df_format_sections, df_format_student_terms, test_dims, every,
                                    modifyList(opt, list(level = "upper"))), "kept for one program's own students")
  expect_error(build_course_formats(df_format_attempts, df_format_sections, df_format_student_terms, test_dims, marked,
                                    c(df01_fall_opt, list(program_only = "drop"))), "program_only must be one of")
})

test_that("the page's words when a program's own sections are left out", {
  testthat::local_edition(3)
  marked <- transform(section_formats_sf, program_only = axis == "delivery" & code == "HYB")
  p <- build_course_formats(df_format_attempts, df_format_sections, df_format_student_terms, test_dims, marked,
                            c(df01_fall_opt, list(program_only = "leave_out")))
  expect_snapshot(describe_course_formats_scope(p))
  expect_snapshot(writeLines(course_format_method_notes(p, "share")$start))
  codes <- course_format_code_table(marked, p)
  expect_snapshot(writeLines(codes$note[codes$code == "HYB"]))
})

test_that("the page's words", {
  testthat::local_edition(3)
  p <- df_formats()
  expect_snapshot(cat(format_course_formats(p)))
  expect_snapshot(describe_course_formats_scope(p))
  for (section in c("share", "rate", "crossed", "who", "majors", "where")) {
    expect_snapshot(writeLines(unlist(course_format_method_notes(p, section))))
  }
  for (axis in c("delivery", "length")) {
    cmp <- df_format_compare(axis)
    expect_snapshot(writeLines(unlist(course_format_method_notes(p, "compare", cmp))))
    expect_snapshot(writeLines(format_course_format_comparison(cmp)))
  }
})
