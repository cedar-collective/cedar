context("Pathways branch helpers")

test_that("grouped paths count concurrent same-category courses once per student and campus", {
  p <- get_grouped_student_paths(test_students_mc, grouped_path_population,
    grouped_path_course_groups, grouped_path_opt())
  first <- p$cells %>% filter(relative_term == 1, group_id == "languages")
  expect_equal(first$n_students[first$campus == "ABQ"], 4L)
  expect_equal(first$n_students[first$campus == "GA"], 2L)
  second <- p$cells %>% filter(relative_term == 2, campus == "ABQ", group_id == "languages")
  expect_equal(second$n_students, 4L)
  expect_equal(second$n_eligible, 5L)
  # Campus filtering must not re-anchor MC_G1 at term 1 after moving to ABQ.
  scoped <- get_grouped_student_paths(test_students_mc, grouped_path_population,
    grouped_path_course_groups, grouped_path_opt(campus = "ABQ"))
  expect_equal(scoped$cells, filter(p$cells, campus == "ABQ"))
  expect_equal(nrow(filter(p$courses, subject_course == "SPAN 201", campus == "ABQ")), 2L)
})

test_that("grouped paths suppress thin bands and cells without leaking their counts", {
  p <- get_grouped_student_paths(test_students_mc, grouped_path_population,
    grouped_path_course_groups, grouped_path_opt(min_n = 3L, min_band_n = 4L))
  thin_band <- p$cells %>% filter(campus == "GA" | relative_term == 3)
  expect_true(all(is.na(thin_band$n_students)))
  expect_true(all(is.na(thin_band$n_eligible)))
  thin_cell <- p$cells %>% filter(campus == "ABQ", relative_term == 2, group_id == "humanities")
  expect_true(thin_cell$cell_suppressed)
  expect_true(is.na(thin_cell$pct_students))
  expect_true(is.na(thin_cell$n_students))
  expect_false(any(p$courses$subject_course == "PHIL 105"))
  expect_false("student_id" %in% names(p$courses))
  expect_true(all(p$courses$n_students >= 3 & p$courses$n_eligible >= 4))
})

test_that("grouped paths honor population ceilings and the settled observation edge", {
  pop <- grouped_path_population
  pop$relevant_until[pop$student_id == "MC_A1"] <- 202010L
  p <- get_grouped_student_paths(test_students_mc, pop, grouped_path_course_groups,
    grouped_path_opt(data_edges = list(first_enrolled = 202010L, last_enrolled_complete = 202080L)))
  second <- p$cells %>% filter(campus == "ABQ", relative_term == 2, group_id == "languages")
  expect_equal(second$n_students, 3L)
  expect_false(any(p$cells$relative_term > 2))
  expect_error(get_grouped_student_paths(test_students_mc, pop, grouped_path_course_groups,
    list(data_edges = list())), "settled enrollment edge")
  partial <- grouped_path_course_groups %>% filter(subject_course != "PHIL 105")
  unmapped <- get_grouped_student_paths(test_students_mc, grouped_path_population, partial, grouped_path_opt())
  expect_equal(unmapped$meta$n_unmapped_rows, 1L)
  expect_true("Unmapped coursework" %in% unmapped$cells$group_label)
})


test_that("the courses inside the groups read as one row per campus and course, a column per term", {
  p <- get_grouped_student_paths(test_students_mc, grouped_path_population,
    grouped_path_course_groups, grouped_path_opt())
  t <- degree_path_course_table(p)
  expect_equal(paste0("term_", seq_len(p$meta$max_terms)), grep("^term_", names(t), value = TRUE))
  expect_false(anyDuplicated(t[c("campus", "subject_course")]) > 0L)
  # Every long row lands in its own cell, unchanged; nothing else is filled in.
  for (i in seq_len(nrow(p$courses))) {
    r <- p$courses[i, ]
    row <- t[t$campus == r$campus & t$subject_course == r$subject_course, ]
    expect_equal(row[[paste0("term_", r$relative_term)]], r$pct_students)
    expect_equal(row[[paste0("n_", r$relative_term)]], r$n_students)
  }
  expect_equal(sum(!is.na(as.matrix(t[grep("^term_", names(t))]))), nrow(p$courses))
  # SPAN 201 on ABQ is one row with its two terms.
  span <- t[t$campus == "ABQ" & t$subject_course == "SPAN 201", ]
  expect_equal(nrow(span), 1L)
  expect_equal(sum(!is.na(unlist(span[grep("^term_", names(span))]))), 2L)
  expect_equal(span$peak_pct, max(p$courses$pct_students[p$courses$campus == "ABQ" & p$courses$subject_course == "SPAN 201"]))
  # A group keeps only its own courses.
  langs <- degree_path_course_table(p, "languages")
  expect_true(nrow(langs) > 0L && all(langs$group_id == "languages"))
  expect_error(degree_path_course_table(list(courses = p$courses["campus"], meta = p$meta)), "Course detail missing")

  # Described: each course's title, level and Gen Ed area ride after its code,
  # the rows and their cells unchanged.
  dimension <- suppressMessages(build_cedar_courses(test_sections[0, ], test_students_mc, test_dims))
  facts <- describe_courses(t$subject_course, dimension$courses, dimension$codes)
  expect_equal(names(facts), c("subject_course", "title", "course_level", "gen_ed_area"))
  expect_false(anyDuplicated(facts$subject_course) > 0L)
  described <- degree_path_course_table(p, descriptions = facts)
  expect_equal(names(described)[match("subject_course", names(described)) + 1:3], c("title", "course_level", "gen_ed_area"))
  expect_equal(described[names(t)], t)
  expect_equal(described$course_level, course_level_from_number(described$subject_course))
  # The page's level and Gen Ed controls narrow the described rows.
  expect_true(all(filter_major_course_rows(described, level = "lower")$course_level == "lower"))
  expect_equal(nrow(filter_major_course_rows(described, gen_ed = "gen_ed")) +
                 nrow(filter_major_course_rows(described, gen_ed = "not_gen_ed")), nrow(described))
  expect_error(degree_path_course_table(p, descriptions = dplyr::bind_rows(facts, facts)), "one row per subject_course")
  expect_error(describe_courses("HIST 1110", dimension$courses["course_id"], dimension$codes), "courses lacks")
})

test_that("a course path group is what the course is to the population, the first it is", {
  roles <- course_path_roles(c("SPAN 101", "SPAN 201", "PHIL 105", "ENGL 1110", "MATH 1220", NA),
    department_subjects = "SPAN", plan_courses = c("SPAN 201", "PHIL 105"),
    gen_ed_courses = c("SPAN 101", "PHIL 105", "ENGL 1110"))
  expect_equal(roles$subject_course, c("SPAN 101", "SPAN 201", "PHIL 105", "ENGL 1110", "MATH 1220"))
  expect_equal(roles$group_id, c("department", "department", "plan", "gen_ed", "other"))
  expect_equal(roles$group_label, unname(COURSE_PATH_ROLES[roles$group_id]))
})

test_that("grouped paths read a grouping by course and count every course of a cell, small ones included", {
  roles <- course_path_roles(test_students_mc$subject_course, "SPAN", "PHIL 105", character(0))
  p <- get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt(min_n = 3L))
  expect_equal(p$meta$n_unmapped_rows, 0L)
  # SPAN 101 and its lab: the lab's two students are too few to list it, and it still counts.
  first <- p$cells %>% filter(campus == "ABQ", relative_term == 1, group_id == "department")
  expect_equal(c(first$n_students, first$n_courses), c(4L, 2L))
  expect_false(any(p$courses$subject_course == "SPAN 101L"))
  # One student took the plan's course: the cell says nothing, its course count included.
  plan <- p$cells %>% filter(campus == "ABQ", relative_term == 2, group_id == "plan")
  expect_true(plan$suppressed)
  expect_true(is.na(plan$n_courses))
  expect_error(get_grouped_student_paths(test_students_mc, grouped_path_population, dplyr::bind_rows(roles, roles[1, ]),
    grouped_path_opt()), "two course path groups")
})

test_that("the course grid lists a cell's most-taken courses and counts the rest", {
  # Change: SPAN and PHIL both the department's, so one cell holds SPAN 201
  # (four students) and PHIL 105 (one): the most-taken is listed, not the first.
  wide <- course_path_roles(test_students_mc$subject_course, c("SPAN", "PHIL"), character(0), character(0))
  top <- degree_path_course_grid(get_grouped_student_paths(test_students_mc, grouped_path_population, wide,
    grouped_path_opt()), n_top = 1L)
  second <- top$cells %>% filter(campus == "ABQ", relative_term == 2)
  expect_equal(c(second$n_items, second$n_shown, second$n_more), c(2L, 1L, 1L))
  expect_equal(top$items$item[top$items$campus == "ABQ" & top$items$relative_term == 2], "SPAN 201")

  roles <- course_path_roles(test_students_mc$subject_course, "SPAN", "PHIL 105", character(0))
  p <- get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt(min_n = 3L))
  grid <- degree_path_course_grid(p)
  expect_equal(unique(grid$cells$group_id), c("department", "plan"))
  first <- grid$cells %>% filter(campus == "ABQ", relative_term == 1, group_id == "department")
  expect_equal(c(first$n_shown, first$n_more), c(1L, 1L))
  expect_true(all(is.na(grid$cells$n_more[grid$cells$suppressed])))
  expect_false(any(grid$items$campus == "ABQ" & grid$items$relative_term == 2 & grid$items$group_id == "plan"))
  expect_error(degree_path_course_grid(p, n_top = 0), "whole number")
  expect_error(degree_path_course_grid(list(cells = p$cells["campus"], courses = p$courses, subjects = p$subjects)),
               "cells missing")
})

test_that("a cell of a spread-out kind of course lists its subjects, each student once", {
  roles <- course_path_roles(test_students_mc$subject_course, "SPAN", character(0), character(0))
  p <- get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt())
  # ABQ, term 1: SPAN 101 (4 students) and SPAN 101L (2 of them), two courses
  # and one subject of 4 students.
  first <- p$cells %>% filter(campus == "ABQ", relative_term == 1, group_id == "department")
  expect_equal(c(first$n_courses, first$n_subjects), c(2L, 1L))
  expect_equal(p$subjects$n_students[p$subjects$campus == "ABQ" & p$subjects$relative_term == 1 &
                                       p$subjects$subject_code == "SPAN"], 4L)
  by_subject <- degree_path_course_grid(p, by_subject = "department")
  listed <- by_subject$items %>% filter(campus == "ABQ", relative_term == 1)
  expect_equal(listed$item, "SPAN")
  expect_equal(listed$detail, "subject")
  cell <- by_subject$cells %>% filter(campus == "ABQ", relative_term == 1, group_id == "department")
  expect_equal(c(cell$n_items, cell$n_more), c(1L, 0L))
  # By default only everything else lists subjects: PHIL 105 is listed as PHIL.
  other <- degree_path_course_grid(p)$items %>% filter(group_id == "other")
  expect_equal(other$item, "PHIL")
  expect_equal(other$detail, "subject")
  expect_error(degree_path_course_grid(p, by_subject = 1), "name group ids")
  # The course table runs in the grid's order: the department's courses first.
  expect_equal(unique(degree_path_course_table(p)$group_id), c("department", "other"))
})

test_that("course paths start only at an arrival at the population's level", {
  ug <- course_path_arrivals(grouped_path_programs, grouped_path_population, "Undergraduate")
  expect_equal(ug, tibble::tibble(student_id = c("MC_A1", "MC_A2"), term = 202010L,
                                  entry_type = c("first_time", "transfer")))
  # The non-degree graduate transfer is MC_A1's arrival at that level only.
  ng <- course_path_arrivals(grouped_path_programs, grouped_path_population, "Non Degree Graduate")
  expect_equal(ng$student_id, "MC_A1")
  expect_equal(ng$term, 201980L)
  expect_error(course_path_arrivals(grouped_path_programs, grouped_path_population, NULL), "one level")
  expect_error(course_path_arrivals(grouped_path_programs, grouped_path_population, ""), "one level")
  expect_error(course_path_arrivals(grouped_path_programs, grouped_path_population, "Postdoc"), "not in student_levels")
  expect_error(course_path_arrivals(grouped_path_programs["student_id"], grouped_path_population, "Undergraduate"),
               "lacks student_level")
})

test_that("course paths start at each student's arrival, first-time and transfer apart", {
  roles <- course_path_roles(test_students_mc$subject_course, "SPAN", character(0), character(0))
  p <- get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt(),
                                 arrivals = grouped_path_arrivals)
  # MC_A1's later transfer record and MC_A2's term recorded both ways read
  # first-time; MC_G2 has no arrival and is left out.
  expect_equal(p$meta$n_observed_by_entry, c(first_time = 4L, transfer = 1L))
  expect_equal(p$meta$n_no_arrival, 1L)
  # MC_G2 takes courses only at GA: an ABQ view does not count them.
  expect_equal(get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt(campus = "ABQ"),
                                         arrivals = grouped_path_arrivals)$meta$n_no_arrival, 0L)
  # MC_A3 transferred in Fall 2020: their term 1 is PHIL 105 then, and the
  # SPAN 101 they took before it is left out.
  transfer <- path_entry_slice(p, "transfer")
  expect_equal(transfer$meta$n_observed, 1L)
  expect_false("entry_type" %in% names(transfer$cells))
  expect_equal(transfer$courses$subject_course, "PHIL 105")
  expect_equal(unique(transfer$cells$relative_term), 1L)
  # First-time, ABQ, term 1: MC_A1, MC_A2 and MC_A4; MC_G1 starts at GA.
  first <- path_entry_slice(p, "first_time")
  expect_equal(unique(first$cells$n_eligible[first$cells$campus == "ABQ" & first$cells$relative_term == 1]), 3L)
  expect_false("PHIL 105" %in% first$courses$subject_course)
  unsplit <- get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt())
  expect_error(path_entry_slice(unsplit, "transfer"), "not split")
  expect_error(path_entry_slice(p, "readmitted"), "first_time or transfer")
  expect_error(degree_path_course_grid(p), "one arrival at a time")
  expect_error(degree_path_course_table(p), "one arrival at a time")
  expect_error(get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt(),
                                         arrivals = grouped_path_arrivals["student_id"]), "Arrivals missing")
  # Change: no arrival on record for anyone. No path starts; the count left
  # out says why, and a campus with no courses at all still stops.
  none <- get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt(),
                                    arrivals = grouped_path_arrivals[0, ])
  expect_equal(none$meta$n_observed_by_entry, c(first_time = 0L, transfer = 0L))
  expect_equal(none$meta$n_no_arrival, 6L)
  expect_equal(nrow(degree_path_course_grid(path_entry_slice(none, "first_time"))$cells), 0L)
  expect_error(get_grouped_student_paths(test_students_mc, grouped_path_population, roles, grouped_path_opt(campus = "EA"),
                                         arrivals = grouped_path_arrivals), "selected delivery campuses")
})

test_that("a degree plan names its required courses and, when asked, its choices' options", {
  codes <- grouped_path_courses$codes
  required <- degree_plan_course_marks(st01_plan_options$boards, "HIST", st01_plan_options$programs, codes)
  expect_setequal(required$courses$subject_course, c("HIST 1110", "MATH 1215"))
  marks <- degree_plan_course_marks(st01_plan_options$boards, "HIST", st01_plan_options$programs, codes,
                                    include_options = TRUE)
  # MATH 1215 is required outright as well as one option; MATH 1220's route is off the main track.
  expect_equal(marks$courses$in_plan[match(c("HIST 1110", "MATH 1215", "HIST 300", "POLS 300"), marks$courses$subject_course)],
               c("History B.A.", "History B.A.", "History B.A. (one of a choice)", "History B.A. (one of a choice)"))
  expect_false("MATH 1220" %in% marks$courses$subject_course)
  # The same courses a degree program at a time, for a reader that sets each
  # student against their own plan: a course both required and an option is
  # once, and Anthropology's plan is its own program's.
  by_program <- degree_program_plan_courses(st01_plan_options$boards)
  expect_equal(paste(by_program$program_code, by_program$subject_course),
               c("BA-ANTH-AS ENGL 1110", "BA-HIST-AS HIST 1110", "BA-HIST-AS HIST 300", "BA-HIST-AS MATH 1215",
                 "BA-HIST-AS POLS 300"))
  expect_identical(degree_program_plan_courses(st01_plan_options$boards, codes), by_program)
  expect_error(degree_program_plan_courses(list(catalog = list(program_codes = tibble::tibble(catalog_id = "hist-ba")))),
               "program_codes lack program_code")
})

test_that("the course grid's cells read as text, one arrival at a time", {
  roles <- course_path_roles(test_students_mc$subject_course, "SPAN", "PHIL 105", character(0))
  p <- get_grouped_student_paths(test_students_mc, grouped_path_population, roles,
                                 grouped_path_opt(min_n = 3L, min_band_n = 2L), arrivals = grouped_path_arrivals)
  first <- degree_path_course_grid(path_entry_slice(p, "first_time"))
  view <- course_path_grid_view(first)
  expect_equal(nrow(view), nrow(first$cells))
  expect_true(all(is.na(view$shade[first$cells$suppressed])))
  expect_true(all(lengths(view$items[!is.na(view$note)]) == 0L))
  # The department's courses reach every first-time student in terms 1 and 2;
  # no first-time student takes the plan's PHIL 105.
  abq <- view %>% filter(campus == "ABQ", relative_term %in% 1:2)
  expect_equal(abq$shade, c(4L, 4L, 0L, 0L))
  # Change: SPAN and PHIL both the department's and courses listed from 5
  # students: term 2 holds five students, none of its two courses five.
  wide <- course_path_roles(test_students_mc$subject_course, c("SPAN", "PHIL"), character(0), character(0))
  spread <- degree_path_course_grid(get_grouped_student_paths(test_students_mc, grouped_path_population, wide,
                                                              grouped_path_opt(min_n = 5L)))
  testthat::local_edition(3)
  expect_snapshot({
    cat(format_degree_path_course_grid(first, "MC test population"), sep = "\n")
    cat(format_degree_path_course_grid(degree_path_course_grid(path_entry_slice(p, "transfer")), "MC test population"),
        sep = "\n")
    cat(format_degree_path_course_grid(spread, "MC test population", plans = "Spanish B.A."), sep = "\n")
    cat(course_paths_empty_note(p$meta, "transfer"), sep = "\n")
    cat(course_paths_empty_note(modifyList(p$meta, list(n_observed_by_entry = c(first_time = 0L, transfer = 0L))),
                                "transfer"), sep = "\n")
    # The scope bar and the method notes name the arrivals' level.
    payload <- list(paths = p, plans = "Spanish B.A.", department_subjects = "SPAN",
                    description = "MC test population", level = "Undergraduate")
    str(course_paths_scope_facts(payload))
    cat(unlist(course_paths_method_notes(payload, first)), sep = "\n")
  })
})

test_that("pathways_level_filter translates UI values to CEDAR level values", {
  expect_null(pathways_level_filter("all"))
  expect_null(pathways_level_filter(""))
  expect_equal(pathways_level_filter("undergrad"), c("lower", "upper"))
  expect_equal(pathways_level_filter("lower"), "lower")
  expect_equal(pathways_level_filter("upper"), "upper")
  expect_equal(pathways_level_filter("grad"), "grad")
})


test_that("filter_pathways_analysis_population excludes unclear entry rows only for entry split", {
  hist_pop <- build_population(
    test_programs, test_degrees,
    opt = list(type = "preset", program_codes = HIST_CODES, split_by = "entry")
  )

  filtered <- filter_pathways_analysis_population(hist_pop, split_by = "entry")

  expect_true("unclear" %in% hist_pop$entry_method)
  expect_false("unclear" %in% filtered$entry_method)
  expect_lt(nrow(filtered), nrow(hist_pop))
})


test_that("filter_pathways_analysis_population applies selected population label", {
  hist_pop <- build_population(
    test_programs, test_degrees,
    opt = list(type = "preset", program_codes = HIST_CODES, split_by = "transfer")
  )
  label <- hist_pop$population_label[1]

  filtered <- filter_pathways_analysis_population(
    hist_pop, split_by = "transfer", selected_label = label
  )

  expect_true(nrow(filtered) > 0)
  expect_true(all(filtered$population_label == label))
})


test_that("resolve_pathways_focal_dept_codes resolves selected program codes", {
  opt <- list(type = "major", program_codes = "HIST-BA")

  dept_codes <- resolve_pathways_focal_dept_codes(opt, test_programs)

  expect_equal(dept_codes, "HIST")
})


test_that("resolve_pathways_focal_subjects uses subjects.csv, not dept code as course prefix", {
  opt <- list(type = "dept", dept_code = "GES")

  subjects <- resolve_pathways_focal_subjects(opt, test_programs, test_dims)

  expect_true("GEOG" %in% subjects)
  expect_false("GES" %in% subjects)
})


test_that("resolve_pathways_gen_ed_courses keeps only focal subject courses", {
  opt <- list(type = "dept", dept_code = "HIST")
  focal_subjects <- resolve_pathways_focal_subjects(opt, test_programs, test_dims)

  courses <- resolve_pathways_gen_ed_courses(focal_subjects)

  expect_true(length(courses) > 0)
  expect_true(all(sub(" .*", "", courses) %in% focal_subjects))
})


test_that("pathways_observation_boundary walks back complete regular terms", {
  # One term of follow-up: Fall 2025 outcomes need Spring 2026 complete.
  expect_equal(pathways_observation_boundary(202610L, 1L), 202580L)
  # Two terms of follow-up (e.g. course-pairs max gap = 2).
  expect_equal(pathways_observation_boundary(202510L, 2L), 202410L)
  # Summer input steps back to the prior regular term.
  expect_equal(pathways_observation_boundary(202560L, 1L), 202510L)
  # Zero follow-up = the boundary is the last complete term itself.
  expect_equal(pathways_observation_boundary(202510L, 0L), 202510L)
})

test_that("pathways_observation_boundary returns NULL when the anchor is unknown", {
  expect_null(pathways_observation_boundary(NULL, 1L))
  expect_null(pathways_observation_boundary(NA_integer_, 1L))
})


# =============================================================================
# pathways_coverage_facts() — what the data window can see about a population
# =============================================================================
#
# These counts back an on-screen disclosure, so the failure that matters is
# overstating coverage: a student whose record is bounded at either end must not
# be counted as fully readable.

test_that("coverage facts count truncation, censoring and complete records", {
  f <- pathways_coverage_facts(cov_pop, min_data_term = 202010L, max_data_term = 202480L)

  expect_equal(f$n, 6)
  expect_equal(f$n_truncated, 2)   # S1, S3
  expect_equal(f$n_censored, 2)    # S2, S3
  expect_equal(f$n_complete, 3)    # S4, S5, S6
  expect_equal(f$pct_complete, 50)
})

test_that("a student at the boundary counts as unreadable, not as a clean start", {
  # first_unm_term == min_data_term cannot be distinguished from "started earlier",
  # so it must fall on the truncated side. Counting it as complete would overstate
  # coverage, which is the one direction this must never fail.
  f <- pathways_coverage_facts(
    tibble::tibble(student_id = "S1", first_unm_term = 202010L, last_record_term = 202310L),
    min_data_term = 202010L, max_data_term = 202480L)

  expect_equal(f$n_truncated, 1)
  expect_equal(f$n_complete, 0)
})

test_that("coverage facts return NA rather than a confident zero when bookends are missing", {
  f <- pathways_coverage_facts(
    tibble::tibble(student_id = c("S1", "S2")),
    min_data_term = 202010L, max_data_term = 202480L)

  expect_equal(f$n, 2)
  expect_true(is.na(f$pct_truncated))
  expect_true(is.na(f$n_complete))
})

test_that("an empty population yields NA counts, not zero coverage", {
  f <- pathways_coverage_facts(cov_pop[0, ], min_data_term = 202010L, max_data_term = 202480L)
  expect_equal(f$n, 0)
  expect_true(is.na(f$pct_truncated))
})

test_that("coverage percentages never exceed 100 or fall below 0", {
  f <- pathways_coverage_facts(cov_pop, min_data_term = 202010L, max_data_term = 202480L)
  for (p in c(f$pct_truncated, f$pct_censored, f$pct_complete)) {
    expect_gte(p, 0); expect_lte(p, 100)
  }
})


# =============================================================================
# latest_graded_term() — the observation boundary comes from the data
# =============================================================================
#
# Deriving it from term arithmetic on cedar_current_term goes stale (grades land
# weeks after a term ends, and nothing moves the boundary until the config is
# edited) and can overshoot (a config set ahead of the data nominates a term
# with no grades, in which every student reads as stopped out).

test_that("the boundary is the last term whose grades are posted", {
  expect_equal(latest_graded_term(graded_students), 202580L)
})

test_that("a term with a trickle of early grades does not qualify", {
  # Spring 2026 sat at 7% on real data — enough to look non-empty, nowhere near
  # enough to measure a DFW rate against.
  expect_equal(latest_graded_term(graded_students, min_graded_share = 0.5), 202580L)
  expect_true(latest_graded_term(graded_students) < 202610L)
})

test_that("the boundary advances on its own once grades land", {
  # The behaviour the arithmetic version could not have: no config edit needed.
  later <- dplyr::bind_rows(
    dplyr::filter(graded_students, term != 202610L),
    tibble::tibble(term = rep(202610L, 100),
                   final_grade = c(rep("A", 88), rep(NA_character_, 12)))
  )
  expect_equal(latest_graded_term(later), 202610L)
})

test_that("max_term caps the boundary without changing the grade rule", {
  expect_equal(latest_graded_term(graded_students, max_term = 202510L), 202480L)
})

test_that("no graded term yields NULL rather than a confident guess", {
  ungraded <- tibble::tibble(term = rep(202680L, 10), final_grade = NA_character_)
  expect_null(latest_graded_term(ungraded))
  expect_null(latest_graded_term(graded_students[0, ]))
})

test_that("missing columns fail loudly", {
  # Delegates to cedar_data_edges(), which owns the schema check.
  expect_error(latest_graded_term(tibble::tibble(term = 202480L)),
               "missing required column")
})


# ── Program choices and the codes a population counted ───────────────────────

test_that("the Majors choices are one per program code, a rename joined, a shared name split", {
  # FSEC is the fixture's dept_code on Secondary Education; units.csv has no
  # FSEC, which real data cannot carry (units come from the mapping files).
  programs <- dplyr::filter(test_programs, dept_code != "FSEC")
  # Every level's declarations, to show two programs that share a name.
  choices <- pathways_population_choice_lists(programs, test_dims, program_rename_successions,
                                              levels = c("Undergraduate", "Graduate"))
  majors <- choices$program_choices

  # Renamed: one choice, valued by the newest code, listing both codes.
  expect_true("BUMG-BBA" %in% majors)
  expect_false("BUAN-BBA" %in% majors)
  expect_match(names(majors)[majors == "BUMG-BBA"], "\\(BUMG-BBA, BUAN-BBA\\) \u00b7 BBA \u00b7 ABQ \u00b7 2020$")
  # One Banner name ("History"), two programs: two choices.
  expect_true(all(c("HIST-BA", "HIST-MA") %in% majors))
  # Labels are programs.csv's names; a code the file lacks says so, never
  # named after itself (the fixture's HIST-BA is not a UNM code).
  expect_equal(names(majors)[majors == "FDMA"],
               paste0(name_program_codes("FDMA", test_dims)[["FDMA"]], " (FDMA) \u00b7 BA \u00b7 ABQ \u00b7 2020"))
  expect_equal(names(majors)[majors == "HIST-BA"], "[no programs.csv row] (HIST-BA) \u00b7 BA \u00b7 ABQ \u00b7 2020\u20132021")
  # The two History programs differ by degree in their labels, not only by code.
  expect_match(names(majors)[majors == "HIST-MA"], "\u00b7 MA \u00b7")
  # A pre-major is never offered; it joins its program through leads_to.
  expect_false("FFDA" %in% majors)
  expect_equal(unname(majors), unname(majors[order(names(majors))]))

  # Without the rename the two codes are two programs.
  bare <- pathways_population_choice_lists(programs, test_dims, program_rename_successions[0, ],
                                           levels = c("Undergraduate", "Graduate"))
  expect_true(all(c("BUAN-BBA", "BUMG-BBA") %in% bare$program_choices))

  # Departments are named from units.csv, never by their code.
  depts <- choices$dept_choices
  expect_equal(names(depts)[depts == "HIST"], unit_names(test_dims)$dept_name[unit_names(test_dims)$dept_code == "HIST"])
  expect_error(pathways_population_choice_lists(test_programs, test_dims), "units.csv names no unit FSEC")
})

test_that("a program's label lists its degrees and home campuses, most common first, and the years declared", {
  # Programs that share a name (eight Nursing codes at UNM) are told apart by
  # what their students declared. Here History's BA rows are restated: five
  # declare an MA, three name the main campus by its campus-file name, two a
  # campus the file does not know.
  rows <- dplyr::filter(test_programs, major_code == "HIST-BA")
  expect_gt(nrow(rows), 10L)
  rows$degree[1:5] <- "MA"
  rows$student_campus[1:3] <- "Main"
  rows$student_campus[4:5] <- "Somewhere"
  choice <- program_choices(rows$major_code, test_dims, program_rename_successions[0, ], profile = rows)
  expect_equal(unname(choice), "HIST-BA")
  # The main campus's name reads as its code and joins its coded rows; an
  # unknown name is shown as given, never guessed.
  expect_equal(names(choice),
               "[no programs.csv row] (HIST-BA) \u00b7 BA, MA \u00b7 ABQ, Somewhere \u00b7 2020\u20132021")
  # Without a profile the label is the name and codes alone; a profile without
  # its columns stops.
  expect_equal(names(program_choices(rows$major_code, test_dims, program_rename_successions[0, ])),
               "[no programs.csv row] (HIST-BA)")
  expect_error(program_choices(rows$major_code, test_dims, program_rename_successions[0, ],
                               profile = rows[c("major_code", "term")]),
               "profile lacks degree, student_campus")

  # The Majors list reads first majors only: a second major's row carries the
  # student's primary program's degree. One HIST-BA row restated as a second
  # major in HIST-MA, under a BS, leaves HIST-MA's label an MA.
  programs <- dplyr::filter(test_programs, dept_code != "FSEC")
  second <- which(programs$major_code == "HIST-BA")[1]
  programs$program_type[second] <- "Second Major"
  programs$major_code[second] <- "HIST-MA"
  programs$degree[second] <- "BS"
  majors <- pathways_population_choice_lists(programs, test_dims, program_rename_successions,
                                             levels = c("Undergraduate", "Graduate"))$program_choices
  expect_match(names(majors)[majors == "HIST-MA"], "\u00b7 MA \u00b7 ABQ \u00b7 2020$")
})

test_that("Pathways offers only the programs declared at the level it studies", {
  # Pathways studies student_levels.csv's first level, undergraduates. The
  # fixture's HIST-MA is declared only by graduate students: it is not offered,
  # and History stays a department through its BA.
  programs <- dplyr::filter(test_programs, dept_code != "FSEC")
  expect_equal(unname(CEDAR_STUDENT_LEVEL_LABELS[[pathways_student_level()]]), "Undergraduate")
  offered <- pathways_population_choice_lists(programs, test_dims, program_rename_successions)
  expect_false("HIST-MA" %in% offered$program_choices)
  expect_true(all(c("HIST-BA", "BUMG-BBA", "MATH-BS") %in% offered$program_choices))
  expect_true("HIST" %in% offered$dept_choices)
  # Asked for graduate declarations, only HIST-MA; a code and a name agree.
  grad <- pathways_population_choice_lists(programs, test_dims, program_rename_successions, levels = "GR")
  expect_equal(unname(grad$program_choices), "HIST-MA")
  expect_equal(pathways_population_choice_lists(programs, test_dims, program_rename_successions, levels = "Graduate"), grad)
  # A department with no program at the level is not offered.
  ug_only <- dplyr::filter(programs, major_code != "HIST-BA")
  expect_false("HIST" %in% pathways_population_choice_lists(ug_only, test_dims, program_rename_successions)$dept_choices)
  expect_error(pathways_population_choice_lists(dplyr::select(programs, -student_level), test_dims), "student_level")
})

test_that("the focal program facts name every code a population counted and why", {
  pop <- suppressMessages(build_population(test_programs, test_degrees,
    opt = list(type = "major", program_codes = "BUMG-BBA",
               program_successions = program_rename_successions)))
  facts <- pathways_focal_program_facts(pop, test_programs, test_dims)

  expect_equal(facts$codes$program_code, c("BUMG-BBA", "BUAN-BBA"))
  expect_equal(facts$codes$role, c("selected", "succession"))
  expect_equal(facts$codes$n_students, c(1L, 1L))
  expect_equal(facts$successions$from_code, "BUAN-BBA")
  expect_equal(facts$successions$effective_term, 202080L)

  # A pre-major is listed with the code it leads to.
  film <- suppressMessages(build_population(test_programs, test_degrees,
    opt = list(type = "major", program_codes = "FDMA", premajor_leads_to = c(FFDA = "FDMA"),
               outcomes = c("graduated", "switched_out", "stopped_out", "ongoing",
                            "chose_elsewhere", "left_undeclared"))))
  film_facts <- pathways_focal_program_facts(film, test_programs, test_dims)$codes
  expect_equal(film_facts$role[film_facts$program_code == "FFDA"], "pre_major")
  expect_equal(film_facts$leads_to[film_facts$program_code == "FFDA"], "FDMA")

  # A demographic population has no focal programs and no facts.
  expect_null(pathways_focal_program_facts(tibble::tibble(student_id = "x"), test_programs, test_dims))
})
