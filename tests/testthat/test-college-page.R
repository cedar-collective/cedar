# The College page's payload (R/features/college-page.R) over CP01
# (fixtures/scenario_tables.R): Retention over RR01, DFW Rates over
# df_attempts and Graduation's three groups over XC01 / CS01.

test_that("the students' line is Retention's own college group beside every student's", {
  page <- build_college_page("AS", test_dims, cp01$retention, cp01$dfw, cp01$graduation, cp01$graduation)
  s <- page$students$returning$series
  college <- s[s$who == "college", ]
  everyone <- s[s$who == "university", ]
  # RR01: 40 AS freshmen a fall, 28, 30, 32 and 34 came back; the two seniors
  # who finished are left out. Every student adds the 20 EN sophomores, 15 back.
  expect_equal(college$term, c(202080L, 202180L, 202280L, 202380L))
  expect_equal(college$n, rep(40L, 4))
  expect_equal(college$k, c(28L, 30L, 32L, 34L))
  expect_equal(everyone$n, rep(60L, 4))
  expect_equal(everyone$k, c(43L, 45L, 47L, 49L))
  expect_equal(college$pct, 100 * c(28, 30, 32, 34) / 40)
  expect_equal(page$students$returning$trend$direction, c(
    cp01$retention$groups$direction[cp01$retention$groups$group == "AS"], cp01$retention$trend$direction))
  expect_true(is.na(page$students$returning$absent))

  card <- college_line_card(page, "returning")
  expect_equal(card$term, 202380L)
  expect_equal(card$gap, 100 * 34 / 40 - 100 * 49 / 60)
})

test_that("the courses' line is DFW Rates' own college series beside every course's", {
  page <- build_college_page("UC", test_dims, cp01$retention, cp01$dfw, cp01$graduation, cp01$graduation)
  s <- page$courses$dfw$series
  uc <- cp01$dfw$by_college$terms[cp01$dfw$by_college$terms$college == "UC" & cp01$dfw$by_college$terms$in_trend, ]
  expect_equal(s$k[s$who == "college"], uc$n_dfw)
  expect_equal(s$n[s$who == "college"], uc$n_attempts)
  expect_equal(s$n[s$who == "university"], rep(140L, 4))
  expect_equal(s$k[s$who == "university"], c(32L, 44L, 32L, 45L))
  expect_equal(page$courses$dfw$trend$direction[1], "falling")

  # A college with no students in the fixture's majors has no students' line,
  # and says why.
  expect_equal(nrow(page$students$returning$series[page$students$returning$series$who == "college", ]), 0L)
  expect_match(page$students$returning$absent, "Fall 2023")
  expect_true(is.na(college_line_card(page, "returning")$college_pct))
})

test_that("the students who left pair the college's groups with everyone's by group", {
  reordered <- cp01$graduation
  reordered$groups <- reordered$groups[rev(seq_len(nrow(reordered$groups))), ]
  page <- build_college_page("AS", test_dims, cp01$retention, cp01$dfw, cp01$graduation, reordered)
  rows <- college_leaving_table(page)
  expect_equal(rows$label, cp01$graduation$groups$label)
  expect_equal(rows$college_n, cp01$graduation$groups$n_left)
  expect_equal(rows$university_n, cp01$graduation$groups$n_left)
})

test_that("each line's table and plot keep the college and the university apart", {
  page <- build_college_page("AS", test_dims, cp01$retention, cp01$dfw, cp01$graduation, cp01$graduation)
  t <- college_line_table(page, "returning")
  expect_equal(t$term, c(202380L, 202280L, 202180L, 202080L))
  expect_equal(t$college_k, c(34L, 32L, 30L, 28L))
  expect_equal(t$university_n, rep(60L, 4))
  d <- prepare_college_line_plot_data(page, "returning")
  expect_equal(levels(d$line), c(page$college_name, COLLEGE_PAGE_UNIVERSITY))
  expect_equal(sum(d$everyone), 4L)
})

test_that("a term the college is not drawn in stays empty, beside the university's", {
  # UC's Fall 2019 marked too small to draw, as a term under min_term_n is.
  dfw <- cp01$dfw
  first <- dfw$by_college$terms$college == "UC" & dfw$by_college$terms$term == 201980L
  dfw$by_college$terms$in_trend[first] <- FALSE
  page <- build_college_page("UC", test_dims, cp01$retention, dfw, cp01$graduation, cp01$graduation)
  t <- college_line_table(page, "dfw")
  uc <- dfw$by_college$terms[dfw$by_college$terms$college == "UC", ]
  expect_equal(t$term, c(202280L, 202180L, 202080L, 201980L))
  expect_equal(t$college_k, c(rev(uc$n_dfw[uc$term > 201980L]), NA))
  expect_equal(t$university_n, rep(140L, 4))
})

test_that("the College page refuses what it cannot read", {
  expect_error(build_college_page("ZZ", test_dims, cp01$retention, cp01$dfw, cp01$graduation, cp01$graduation),
               "not a college")
  expect_error(build_college_page("AS", test_dims, list(), cp01$dfw, cp01$graduation, cp01$graduation),
               "build_retention_dashboard")
  expect_error(college_line_table(list(), "dfw"), "build_college_page")
  page <- build_college_page("AS", test_dims, cp01$retention, cp01$dfw, cp01$graduation, cp01$graduation)
  expect_error(college_line_table(page, "holds"), "no line named")
})

test_that("the College page's words", {
  testthat::local_edition(3)
  page <- build_college_page("AS", test_dims, cp01$retention, cp01$dfw, cp01$graduation, cp01$graduation)
  expect_snapshot(format_college_page(page))
  expect_snapshot(lapply(c("returning", "leaving", "dfw"), function(part) college_page_method_notes(page, part)))
})
