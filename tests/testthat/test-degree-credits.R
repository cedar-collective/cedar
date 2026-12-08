# DC01 (fixtures/scenario_tables.R): credits on the degree record at a bachelor's degree.

test_that("DC01: each graduate once, at their last bachelor's degree, with who is left out counted", {
  r <- get_degree_credits(dc01$degrees, dc01$student_terms, dc01$opt)
  g <- r$graduates
  expect_setequal(g$student_id, c("D-A", "D-B", "D-D", "D-H", "D-I"))
  expect_equal(r$meta$n_graduates, 5L)
  # D-D's two degrees are one graduate at the later term; D-B's two majors are two rows.
  expect_equal(c(g$term[g$student_id == "D-D"], g$major_code[g$student_id == "D-D"]), c("202210", "ANTH"))
  expect_setequal(g$major_code[g$student_id == "D-B"], c("HIST", "ANTH"))
  expect_equal(c(r$meta$n_earlier_degree, r$meta$n_enrolled_after, r$meta$n_no_total, r$meta$n_no_record,
                 r$meta$n_under_line), c(1L, 1L, 1L, 1L, 1L))
  expect_equal(r$by_term$term, c(202110L, 202210L))
  expect_equal(r$by_term$n, c(1L, 4L))
  expect_equal(r$by_term$median, c(118, 138))
  expect_equal(r$by_term$n_under_line, c(1L, 0L))
  expect_equal(c(r$by_term$n_120, r$by_term$n_135, r$by_term$n_150), c(0L, 4L, 0L, 3L, 0L, 1L))
  # By major: D-B under both of theirs.
  expect_equal(r$by_major$major_code, c("HIST", "ANTH"))
  expect_equal(r$by_major$n, c(4L, 2L))
  expect_equal(r$by_major$median, c(130, 145))
  expect_equal(get_degree_credits(dc01$degrees, dc01$student_terms,
                                  utils::modifyList(dc01$opt, list(min_n = 3L)))$meta$n_majors_small, 1L)
})

test_that("DC01: where each graduate started, for those whose whole record is on file", {
  r <- get_degree_credits(dc01$degrees, dc01$student_terms, dc01$opt)
  g <- r$graduates
  started <- function(id) unique(g$started_dept_code[g$student_id == id])
  # D-D started in History and finished in Anthropology; D-H's record is not whole.
  expect_equal(c(started("D-D"), started("D-A"), started("D-H")), c("HIST", "HIST", NA))
  # History: D-A, D-B and D-I are read, all started there. Anthropology: D-B
  # (History at the degree, as they started) and D-D, who came from History.
  expect_equal(r$by_major$major_code, c("HIST", "ANTH"))
  expect_equal(r$by_major$n_origin, c(3L, 2L))
  expect_equal(r$by_major$n_started_elsewhere, c(0L, 1L))
  expect_equal(r$by_major$top_origin_dept_code, c(NA, "HIST"))
  expect_equal(r$by_major$n_top_origin, c(0L, 1L))
  # Whose record is whole, and how many majors each degree has: D-B two, the rest one.
  expect_equal(unique(g$readable[g$student_id == "D-H"]), FALSE)
  expect_true(all(g$readable[g$student_id != "D-H"]))
  expect_equal(unique(g$n_majors[g$student_id == "D-B"]), 2L)
  expect_true(all(g$n_majors[g$student_id != "D-B"] == 1L))
  expect_error(get_degree_credits(dc01$degrees, dplyr::select(dc01$student_terms, -timeline_valid), dc01$opt),
               "student_terms lacks timeline_valid")
})

test_that("DC01: scope is the graduate's last term, and the counts of who is left out are the scope's", {
  run <- function(...) get_degree_credits(dc01$degrees, dc01$student_terms, utils::modifyList(dc01$opt, list(...)))
  expect_equal(run(campus = "EA")$graduates$student_id, "D-I")
  en <- run(college = "EN")
  expect_equal(c(en$meta$n_graduates, en$meta$n_enrolled_after), c(0L, 1L))
  expect_equal(run(college = "AS")$meta$n_enrolled_after, 0L)
  # D-D's last term is filed under Anthropology.
  expect_equal(run(dept_code = "ANTH")$graduates$student_id, "D-D")
  # Only the latest degree terms feed the majors.
  expect_equal(run(recent_terms = 1L)$by_major$n, c(3L, 2L))
  expect_error(get_degree_credits(dc01$degrees, dc01$student_terms, list(student_level = "UG")), "degree edge")
  expect_error(get_degree_credits(dc01$degrees, dc01$student_terms, dc01$opt["data_edges"]), "student_level")
  expect_error(get_degree_credits(dplyr::select(dc01$degrees, -cumulative_credits), dc01$student_terms, dc01$opt),
               "degrees lacks cumulative_credits")
  two <- dplyr::bind_rows(dc01$degrees, dplyr::mutate(dc01$degrees[1, ], cumulative_credits = 99))
  expect_error(get_degree_credits(two, dc01$student_terms, dc01$opt), "two credit totals")
})
