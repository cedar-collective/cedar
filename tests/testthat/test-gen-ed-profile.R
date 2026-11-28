# MC01 extended gen_ed_assoc_* onto EA, so these ABQ-scenario expectations now
# pass campus = "ABQ" explicitly. They were always about the ABQ rows; the scope
# was previously implicit because the fixture had only one campus.

context("Gen Ed profile and course-major associations")


test_that("get_course_major_associations excludes prior affiliates and counts later declarations", {
  result <- get_course_major_associations(
    gen_ed_assoc_students,
    gen_ed_assoc_programs,
    opt = list(data_edges = data_objects$cedar_edges, 
      subject_code = "HIST",
      dept_codes = "HIST",
      gen_ed_only = TRUE,
      gen_ed_courses = "HIST 1110",
      min_n = 1L,
      campus = "ABQ",
      group_cols = c("campus", "subject_course", "instructor_name")
    )
  )

  adams <- result %>% dplyr::filter(instructor_name == "Adams, Erin")
  baker <- result %>% dplyr::filter(instructor_name == "Baker, Lee")

  expect_equal(adams$n_eligible, 2L)
  expect_equal(adams$n_later_declared, 2L)
  expect_equal(adams$declaration_pct, 1)

  expect_equal(baker$n_eligible, 3L)
  expect_equal(baker$n_later_declared, 2L)
  expect_equal(round(baker$declaration_pct, 3), 0.667)
})


test_that("get_course_major_associations supports aggregate course grouping", {
  result <- get_course_major_associations(
    gen_ed_assoc_students,
    gen_ed_assoc_programs,
    opt = list(data_edges = data_objects$cedar_edges, 
      subject_code = "HIST",
      dept_codes = "HIST",
      gen_ed_only = TRUE,
      gen_ed_courses = "HIST 1110",
      min_n = 1L,
      campus = "ABQ",
      group_cols = c("campus", "subject_course")
    )
  )

  expect_equal(nrow(result), 1L)
  expect_equal(result$subject_course, "HIST 1110")
  expect_equal(result$n_eligible, 4L)
  expect_equal(result$n_later_declared, 3L)
  expect_equal(result$declaration_pct, 0.75)
})


test_that("get_course_major_associations rejects campus-free course groups", {
  expect_error(
    get_course_major_associations(
      gen_ed_assoc_students,
      gen_ed_assoc_programs,
      opt = list(data_edges = data_objects$cedar_edges, 
        subject_code = "HIST",
        dept_codes = "HIST",
        gen_ed_only = TRUE,
        gen_ed_courses = "HIST 1110",
        min_n = 1L,
        group_cols = "subject_course"
      )
    ),
    "must also contain campus"
  )
})


test_that("course-major association defaults separate delivery campuses", {
  result <- get_course_major_associations(
    gen_ed_assoc_students,
    gen_ed_assoc_programs,
    opt = list(data_edges = data_objects$cedar_edges, 
      subject_code = "HIST",
      dept_codes = "HIST",
      gen_ed_only = TRUE,
      gen_ed_courses = "HIST 1110",
      min_n = 1L
    )
  )

  expect_true("campus" %in% names(result))
  expect_setequal(result$campus, c("ABQ", "EA"))
})


test_that("get_gen_ed_profile runs all-Gen-Ed default without department selection", {
  result <- get_gen_ed_profile(
    gen_ed_assoc_students,
    gen_ed_assoc_attempts,
    gen_ed_assoc_sections,
    gen_ed_assoc_programs,
    student_terms = test_student_terms_gen_ed_assoc,
    dims = test_dims,
    opt = list(data_edges = data_objects$cedar_edges, min_n = 1L, campus = "ABQ")
  )

  expect_equal(result$summary$n_courses, 1L)
  expect_equal(result$summary$n_departments, 1L)
  expect_equal(result$summary$n_students, 5L)
  expect_equal(result$summary$registered_enrollments, 6L)
  expect_equal(result$summary$overall_dfw, 33.3)
  expect_true(all(c("n_sections", "avg_section_enrl") %in% names(result$summary)))
  expect_true(all(c("n_sections", "avg_section_enrl") %in% names(result$enrl_by_dept)))
  expect_equal(
    result$summary$avg_section_enrl,
    round(result$summary$total_enrl / result$summary$n_sections, 1)
  )

  expect_true(nrow(result$enrl_by_course_modality) > 0)
  expect_true(all(c("campus", "subject_course", "modality", "enrl", "term_label") %in% names(result$enrl_by_course_modality)))
  expect_true(nrow(result$dfw_by_course) > 0)
  expect_true("non_w_dfw_pct" %in% names(result$dfw_by_course))
  expect_false("below_c_no_w_pct" %in% names(result$dfw_by_course))
  expect_true(all(c("early_drop_pct", "c_minus_pct", "d_pct", "f_pct") %in% names(result$dfw_by_course)))
  expect_false("below_c_pct" %in% names(result$dfw_by_course))
  expect_false("n_other_nonpassing" %in% names(result$dfw_by_course))
  expect_true(nrow(result$grade_dist) > 0)
  expect_true(nrow(result$major_mix) > 0)
  expect_equal(sum(result$major_mix$n_enrollments), result$summary$registered_enrollments)
  expect_true("History" %in% result$major_mix$major_label)
  expect_true(any(c("Undecided", "UNDC") %in% result$major_mix$major_label))
  expect_null(result$instructor_dfw)
  expect_true(nrow(result$associations) > 0)
  expect_true(all(c("n_later_declared", "declaration_pct") %in% names(result$associations)))
})

test_that("the per-course enrollment chart draws each term type in its own panel", {
  result <- get_gen_ed_profile(
    gen_ed_assoc_students, gen_ed_assoc_attempts, gen_ed_assoc_sections, gen_ed_assoc_programs,
    student_terms = test_student_terms_gen_ed_assoc, dims = test_dims,
    opt = list(data_edges = data_objects$cedar_edges, min_n = 1L)
  )
  series <- result$enrl_by_course_modality
  expect_setequal(series$term_type, c("fall", "spring"))

  traces <- plotly::plotly_build(plot_gen_ed_course_modality_trends(series))$x$data
  axis <- vapply(traces, function(t) t$xaxis, "")
  # A line never joins a Fall term to a Spring one: each panel holds one term
  # type's terms, on one enrollment scale.
  expect_setequal(axis, c("x", "x2"))
  for (panel in list(list(axis = "x", type = "fall"), list(axis = "x2", type = "spring"))) {
    shown <- unlist(lapply(traces[axis == panel$axis], function(t) as.character(t$x)))
    expect_true(all(shown %in% series$term_label[series$term_type == panel$type]))
  }
  expect_equal(unique(vapply(traces, function(t) t$yaxis, "")), "y")
  # Each line is in the legend once, whichever panels it is drawn in.
  names_shown <- vapply(traces[vapply(traces, function(t) isTRUE(t$showlegend), TRUE)], function(t) t$name, "")
  expect_equal(sort(names_shown), sort(unique(vapply(traces, function(t) t$name, ""))))

  # One term type is one chart.
  fall <- series[series$term_type == "fall", ]
  one <- plotly::plotly_build(plot_gen_ed_course_modality_trends(fall))$x$data
  expect_equal(unique(vapply(one, function(t) t$xaxis, "")), "x")
  expect_error(plot_gen_ed_course_modality_trends(series[, setdiff(names(series), "term_type")]), "missing term_type")
})


test_that("get_gen_ed_profile applies core filters consistently", {
  result <- get_gen_ed_profile(
    gen_ed_assoc_students,
    gen_ed_assoc_attempts,
    gen_ed_assoc_sections,
    gen_ed_assoc_programs,
    student_terms = test_student_terms_gen_ed_assoc,
    dims = test_dims,
    opt = list(data_edges = data_objects$cedar_edges, 
      campus = "ABQ",
      terms = 202010L,
      gen_ed_area = 5L,
      college = "ARTS",
      dept_code = "HIST",
      level = "lower",
      min_n = 1L
    )
  )

  expect_equal(result$summary$n_courses, 1L)
  expect_equal(result$summary$registered_enrollments, 3L)
  expect_true(all(result$enrl_by_course_modality$term == 202010L))
  expect_equal(unique(result$enrl_by_course_modality$modality), "F2F / ABQ")
  expect_true(all(result$courses$department == "HIST"))
  expect_true(all(result$courses$gen_ed_area == 5L))
})


test_that("get_gen_ed_profile can have section enrollment without qualifying student detail", {
  no_matching_students <- gen_ed_assoc_students %>%
    dplyr::filter(subject_course != "HIST 1110")

  result <- get_gen_ed_profile(
    no_matching_students,
    keyed_attempts(no_matching_students),
    gen_ed_assoc_sections,
    gen_ed_assoc_programs,
    student_terms = test_student_terms_gen_ed_assoc,
    dims = test_dims,
    opt = list(data_edges = data_objects$cedar_edges, dept_code = "HIST", min_n = 5L)
  )

  expect_gt(result$summary$total_enrl, 0)
  expect_equal(result$summary$registered_enrollments, 0L)
  expect_gt(nrow(result$enrl_by_course_modality), 0)
  expect_equal(nrow(result$dfw_by_course), 0L)
  expect_equal(nrow(result$grade_dist), 0L)
  expect_equal(nrow(result$associations), 0L)
})


test_that("get_gen_ed_profile can include chair-facing instructor DFW rows", {
  result <- get_gen_ed_profile(
    gen_ed_assoc_students,
    gen_ed_assoc_attempts,
    gen_ed_assoc_sections,
    gen_ed_assoc_programs,
    student_terms = test_student_terms_gen_ed_assoc,
    dims = test_dims,
    opt = list(data_edges = data_objects$cedar_edges, 
      dept_code = "HIST",
      min_n = 1L,
      campus = "ABQ",
      include_instructor_dfw = TRUE
    )
  )

  expect_true(all(c(
    "subject_course", "instructor_name", "n_attempts", "n_dfw",
    "dfw_rate", "course_dfw_rate", "dfw_diff_pp", "c_minus_pct",
    "d_pct", "f_pct", "w_pct", "early_drop_pct", "n_terms"
  ) %in% names(result$instructor_dfw)))

  adams <- result$instructor_dfw %>% dplyr::filter(instructor_name == "Adams, Erin")
  baker <- result$instructor_dfw %>% dplyr::filter(instructor_name == "Baker, Lee")

  expect_equal(adams$n_attempts, 3L)
  expect_equal(adams$n_dfw, 0L)
  expect_equal(adams$dfw_rate, 0)
  expect_equal(adams$course_dfw_rate, 0.3333)
  expect_equal(adams$dfw_diff_pp, -33.3)
  expect_equal(adams$f_pct, 0)
  expect_equal(adams$w_pct, 0)
  expect_equal(adams$early_drop_pct, 0)
  expect_equal(adams$n_terms, 1L)

  expect_equal(baker$n_attempts, 3L)
  expect_equal(baker$n_dfw, 2L)
  expect_equal(round(baker$dfw_rate, 3), 0.667)
  expect_equal(baker$course_dfw_rate, 0.3333)
  expect_equal(baker$dfw_diff_pp, 33.3)
  expect_equal(baker$f_pct, 33.3)
  expect_equal(baker$w_pct, 33.3)
  expect_equal(baker$early_drop_pct, 0)
  expect_equal(baker$n_terms, 1L)
})

test_that("gen_ed_scope_terms keeps the range's terms of the chosen types", {
  # The fixture's terms: 201910, 202010, 202060 (summer), 202080, 202110.
  expect_equal(gen_ed_scope_terms(test_sections$term, c("fall", "spring")),
               c(201910L, 202010L, 202080L, 202110L))
  expect_equal(gen_ed_scope_terms(test_sections$term, "summer"), 202060L)
  expect_equal(gen_ed_scope_terms(test_sections$term, c("fall", "spring"),
                                  from = 202010L, to = 202080L),
               c(202010L, 202080L))
  expect_equal(gen_ed_scope_terms(test_sections$term, "summer", from = 202080L),
               integer(0))
})

test_that("gen_ed_scope_terms refuses an empty choice or a reversed range", {
  expect_error(gen_ed_scope_terms(test_sections$term, character(0)))
  expect_error(gen_ed_scope_terms(test_sections$term, "winter"))
  expect_error(gen_ed_scope_terms(test_sections$term, "fall", from = 202110L, to = 201910L))
})

test_that("get_gen_ed_profile refuses an empty term list rather than reading every term", {
  expect_error(get_gen_ed_profile(
    gen_ed_assoc_students,
    gen_ed_assoc_attempts,
    gen_ed_assoc_sections,
    gen_ed_assoc_programs,
    student_terms = test_student_terms_gen_ed_assoc,
    dims = test_dims,
    opt = list(data_edges = data_objects$cedar_edges, min_n = 1L, campus = "ABQ",
               terms = integer(0))
  ))
})

test_that("Gen Ed deep links round-trip the term types", {
  spec <- CEDAR_SHARE_SPECS[["Gen Ed"]]
  query_string <- cedar_share_query(
    spec$slug,
    list(campus = c("ABQ", "EA"), from_term = 201910L, to_term = 202110L,
         term_type = c("fall", "spring"))
  )
  state <- cedar_parse_link_state(paste0("?", query_string))
  item <- cedar_restore_item(spec, state$query, "term_type")
  expect_equal(item$id, "gen_ed-ge_term_type")
  expect_equal(item$type, "checkbox_group")
  expect_equal(item$value, c("fall", "spring"))
})
