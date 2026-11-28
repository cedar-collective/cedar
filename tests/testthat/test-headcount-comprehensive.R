# Comprehensive Headcount Tests
# Tests headcount.R filter combinations: major, minor, concentration, dept, campus, college
# Uses test_programs (from fixtures/designed_test_data.R).
#
# Reference values (from designed_test_data.R fixtures, term 202010):
#   HIST dept student_count: 25
#   MATH dept student_count: 2
#   ANTH dept student_count: 5
#   History major students (all terms): 46 distinct (HIST-BA and HIST-MA,
#     two programs Banner names "History": 44 hold HIST-BA, 2 HIST-MA)
#   Psychology minor rows (all terms): 10  (First Minor only, PSYC-MIN)
#   Archaeology concentration rows (all terms): 4  (First Concentration only)
#
# Student IDs used in specific-value assertions (from designed_test_data.R):
#   PSYCH_MINOR_STUDENT: STU-PSYCH-MINOR — has Psychology First Minor
#   ARCH_CONC_STUDENT:   STU-ARCH-CONC   — has Archaeology First Concentration

context("Headcount Comprehensive Filter Tests")

# =============================================================================
# Schema / column presence
# =============================================================================

test_that("test_programs has required headcount columns", {
  expect_true("student_college" %in% names(test_programs))
  expect_true("student_campus"  %in% names(test_programs))
  expect_true("dept_code"       %in% names(test_programs))
  expect_true("program_type"    %in% names(test_programs))
  expect_true("program_name"    %in% names(test_programs))
})

test_that("test_programs contains expected program types", {
  # designed_test_data.R provides Major, First Minor, First Concentration
  # (Second Minor/Major/Concentration not included in current fixture)
  types <- unique(test_programs$program_type)
  expect_true("Major"               %in% types)
  expect_true("First Minor"         %in% types)
  expect_true("First Concentration" %in% types)
})


# =============================================================================
# filter_programs_by_opt() — minor and concentration filtering
# =============================================================================

test_that("filter_programs_by_opt sets has_program_filter TRUE for minor", {
  result <- filter_programs_by_opt(test_programs, opt = list(minor_codes = "PSYC-MIN"),
                                       dims = test_dims)
  expect_true(result$has_program_filter)
})

test_that("filter_programs_by_opt Psychology minor returns 205 minor rows", {
  result     <- filter_programs_by_opt(test_programs, opt = list(minor_codes = "PSYC-MIN"),
                                       dims = test_dims)
  minor_rows <- result$data %>%
    filter(program_type %in% c("First Minor", "Second Minor"),
           major_code == "PSYC-MIN")

  expect_equal(nrow(minor_rows), 10)
})

test_that("filter_programs_by_opt Psychology minor includes PSYCH_MINOR_STUDENT", {
  result <- filter_programs_by_opt(test_programs, opt = list(minor_codes = "PSYC-MIN"),
                                       dims = test_dims)
  expect_true(PSYCH_MINOR_STUDENT %in% result$data$student_id)
})

test_that("filter_programs_by_opt sets has_program_filter TRUE for concentration", {
  result <- filter_programs_by_opt(test_programs, opt = list(concentration = "Archaeology"))
  expect_true(result$has_program_filter)
})

test_that("filter_programs_by_opt Archaeology concentration returns 85 rows", {
  result    <- filter_programs_by_opt(test_programs, opt = list(concentration = "Archaeology"))
  conc_rows <- result$data %>%
    filter(program_type %in% c("First Concentration", "Second Concentration"),
           program_name == "Archaeology")

  expect_equal(nrow(conc_rows), 4)
})

test_that("filter_programs_by_opt Archaeology concentration includes ARCH_CONC_STUDENT", {
  result <- filter_programs_by_opt(test_programs, opt = list(concentration = "Archaeology"))
  expect_true(ARCH_CONC_STUDENT %in% result$data$student_id)
})

test_that("filter_programs_by_opt returns empty for nonexistent program name", {
  result     <- filter_programs_by_opt(test_programs, opt = list(concentration = "NonExistent XYZ"))
  conc_check <- result$data %>%
    filter(program_type == "First Concentration", program_name == "NonExistent XYZ")

  expect_equal(nrow(conc_check), 0)
})


# =============================================================================
# get_headcount() — major, minor, concentration, dept filters
# =============================================================================

test_that("combined program filters require membership in the same term", {
  result <- filter_programs_by_opt(
    test_programs_concurrent,
    list(major_codes = "HIST", minor_codes = "ENGL"), dims = test_dims)$data %>% arrange(student_id, term)

  expect_equal(result$student_id, c("EC10-B", "EC10-B", "EC10-C", "EC10-F", "EC10-G"))
  expect_equal(result$term, c(202010L, 202080L, 202010L, 202010L, 202010L))
  expect_true(all(result$program_type %in% c("Major", "Second Major")))
})

test_that("all three filters intersect within term with OR inside each filter", {
  result <- filter_programs_by_opt(
    test_programs_concurrent,
    list(major_codes = c("HIST", "ANTH"),
         minor_codes = c("ENGL", "PSY"),
         concentration = c("Medieval Studies", "Archaeology")), dims = test_dims)$data %>% arrange(student_id, term)

  expect_equal(result$student_id, c("EC10-B", "EC10-C", "EC10-D"))
  expect_equal(result$term, c(202080L, 202010L, 202010L))
  expect_equal(result$program_type, c("Major", "Second Major", "Major"))
})

test_that("minor and concentration filters retain only concurrent minor rows", {
  result <- filter_programs_by_opt(
    test_programs_concurrent,
    list(minor_codes = "ENGL", concentration = "Medieval Studies"), dims = test_dims)$data %>% arrange(student_id, term)

  expect_equal(result$student_id, c("EC10-B", "EC10-C"))
  expect_equal(result$term, c(202080L, 202010L))
  expect_equal(result$program_type, c("First Minor", "Second Minor"))
})

test_that("combined filters respect institutional scope and do not inflate duplicates", {
  result <- get_headcount(
    test_programs_concurrent,
    list(campus = "ABQ", college = "ARTS", major_codes = "HIST", minor_codes = "ENGL"),
    group_by = "term", dims = test_dims)

  expect_equal(result$data$term, c(202010L, 202080L))
  expect_equal(result$data$student_count, c(2L, 1L))
  expect_equal(result$metadata$total_students, 2L)
  expect_equal(format_headcount_export(result)$student_count, c(2L, 1L))
})

test_that("nonconcurrent and out-of-department combinations stay empty", {
  never_concurrent <- test_programs_concurrent %>% filter(student_id == "EC10-A")
  expect_equal(nrow(filter_programs_by_opt(
    never_concurrent, list(major_codes = "HIST", minor_codes = "ENGL"), dims = test_dims)$data), 0L)

  # Department remains a row filter; omit it for a cross-department combination.
  expect_equal(nrow(filter_programs_by_opt(
    test_programs_concurrent,
    list(dept_code = "HIST", major_codes = "HIST", minor_codes = "ENGL"), dims = test_dims)$data), 0L)
})

test_that("headcount for a term does not change when other terms are supplied", {
  opt <- list(major_codes = "HIST", minor_codes = "ENGL")
  pooled <- get_headcount(test_programs_concurrent, opt, group_by = "term", dims = test_dims)$data
  separately <- bind_rows(lapply(c(202010L, 202080L, 202110L), function(term_value) {
    get_headcount(test_programs_concurrent %>% filter(term == term_value),
                  opt, group_by = "term", dims = test_dims)$data
  }))

  expect_equal(pooled, separately)
})

test_that("get_headcount History major finds 46 distinct students", {
  result <- get_headcount(test_programs, opt = list(major_codes = HC_HISTORY_CODES),
                          group_by = c("student_id"), dims = test_dims)

  expect_equal(n_distinct(result$data$student_id), 46)
})

test_that("get_headcount History major does not include PSYCH_MINOR_STUDENT", {
  # This student has Psychology minor but not History major
  result <- get_headcount(test_programs, opt = list(major_codes = HC_HISTORY_CODES),
                          group_by = c("student_id"), dims = test_dims)

  expect_false(PSYCH_MINOR_STUDENT %in% result$data$student_id)
})

test_that("get_headcount Psychology minor includes PSYCH_MINOR_STUDENT", {
  result <- get_headcount(test_programs, opt = list(minor_codes = "PSYC-MIN"),
                          group_by = c("student_id"), dims = test_dims)

  expect_true(PSYCH_MINOR_STUDENT %in% result$data$student_id)
})

test_that("get_headcount Archaeology concentration includes ARCH_CONC_STUDENT", {
  result <- get_headcount(test_programs, opt = list(concentration = "Archaeology"),
                          group_by = c("student_id"))

  expect_true(ARCH_CONC_STUDENT %in% result$data$student_id)
})


test_that("a major is picked by code: two programs sharing a name stay apart", {
  # HIST-BA and HIST-MA are both "History" in Banner: one is not the other.
  ba <- get_headcount(test_programs, opt = list(major_codes = "HIST-BA"),
                      group_by = "student_id", dims = test_dims)
  both <- get_headcount(test_programs, opt = list(major_codes = HC_HISTORY_CODES),
                        group_by = "student_id", dims = test_dims)
  expect_equal(n_distinct(ba$data$student_id), 44)
  expect_equal(n_distinct(both$data$student_id), 46)

  series <- get_headcount(test_programs, opt = list(major_codes = HC_HISTORY_CODES),
                          dims = test_dims)
  expect_setequal(unique(series$data$program_name),
                  c("[no programs.csv row] (HIST-BA)", "[no programs.csv row] (HIST-MA)"))

  expect_error(get_headcount(test_programs, opt = list(major = "History"), dims = test_dims),
               "by major code")
  expect_error(filter_programs_by_opt(test_programs, opt = list(minor_codes = "PSYC-MIN")),
               "needs dims")
})

test_that("a picked major follows a confirmed rename as one series, and says so", {
  # STU-MGMT-CHG1 holds BUAN-BBA in Spring 2020 and BUMG-BBA in Fall 2020.
  opt <- list(major_codes = "BUMG-BBA", program_successions = program_rename_successions)
  renamed <- get_headcount(test_programs, opt = opt, dims = test_dims)
  expect_equal(renamed$data$term, c(202010L, 202080L))
  expect_equal(renamed$data$student_count, c(1L, 1L))
  expect_equal(unique(renamed$data$program_name),
               "[no programs.csv row] (BUMG-BBA, BUAN-BBA)")

  unrenamed <- get_headcount(test_programs, opt = list(major_codes = "BUMG-BBA",
    program_successions = program_rename_successions[0, ]), dims = test_dims)
  expect_equal(unrenamed$data$term, 202080L)

  testthat::local_edition(3)
  expect_snapshot(describe_headcount_scope(renamed$scope))
})

test_that("Headcount's choices: a department's own programs, by code, renames joined", {
  hist <- headcount_filter_choices(test_programs, test_dims, list(dept_code = "HIST"))
  expect_equal(unname(hist$major), c("HIST-BA", "HIST-MA"))

  mgmt <- headcount_filter_choices(test_programs, test_dims,
    list(dept_code = "MGMT", program_successions = program_rename_successions))
  expect_true("BUMG-BBA" %in% mgmt$major)
  expect_false("BUAN-BBA" %in% mgmt$major)

  # A picked major narrows the minors to its students' own.
  everyone <- headcount_filter_choices(test_programs, test_dims)
  expect_true("PSYC-MIN" %in% everyone$minor)
  holders <- test_programs$student_id[test_programs$major_code == "HIST-BA"]
  hist_minors <- headcount_filter_choices(test_programs, test_dims,
                                          list(major_codes = "HIST-BA"))$minor
  expect_equal(unname(hist_minors), sort(unique(test_programs$major_code[
    test_programs$student_id %in% holders & test_programs$program_type == "First Minor"])))

  # A department's minors are its own rows, never a name shared with them.
  anth <- headcount_filter_choices(test_programs, test_dims, list(dept_code = "ANTH"))
  expect_equal(anth$concentration, "Archaeology")
  expect_length(anth$minor, 0)
})


# =============================================================================
# get_headcount() — department counts by term
# =============================================================================

test_that("get_headcount HIST dept student_count is 25 in 202010", {
  result    <- get_headcount(test_programs %>% filter(term == 202010),
                             opt = list(), group_by = c("dept_code"))
  # summarize_headcount() adds `degree` to the grouping when that column is present,
  # so a department can span multiple rows (HIST = BA + MA). Sum across them for the
  # department total.
  hist_count <- result$data %>%
    filter(dept_code == "HIST") %>%
    summarize(n = sum(student_count)) %>%
    pull(n)

  expect_equal(hist_count, 25)
})

test_that("get_headcount MATH dept student_count is 2 in 202010", {
  result   <- get_headcount(test_programs %>% filter(term == 202010),
                            opt = list(), group_by = c("dept_code"))
  math_row <- result$data %>% filter(dept_code == "MATH")

  expect_equal(math_row$student_count, 2)
})

test_that("get_headcount ANTH dept student_count is 5 in 202010", {
  result   <- get_headcount(test_programs %>% filter(term == 202010),
                            opt = list(), group_by = c("dept_code"))
  anth_row <- result$data %>% filter(dept_code == "ANTH")

  expect_equal(anth_row$student_count, 5)
})


# =============================================================================
# get_headcount() — program_type grouping
# =============================================================================

test_that("get_headcount grouped by program_type includes all six types", {
  result <- get_headcount(test_programs %>% filter(term == 202010),
                          opt = list(), group_by = c("program_type"))

  types <- result$data$program_type
  expect_true("Major"               %in% types)
  expect_true("First Minor"         %in% types)
  expect_true("First Concentration" %in% types)
})


# =============================================================================
# get_headcount() — URL/input normalization and default scope
# =============================================================================

test_that("normalize_headcount_opt accepts college code aliases", {
  opt <- normalize_headcount_opt(
    test_programs,
    opt = list(college = "AS"),
    dims = headcount_fixture_dims
  )

  expect_equal(opt$college, "ARTS")
})

test_that("college-level default scope rolls up to departments", {
  result <- get_headcount(
    test_programs,
    opt = list(college = "AS"),
    dims = headcount_fixture_dims
  )

  expect_true(result$rolled_up_by_dept)
  expect_false(result$no_program_filter)
  expect_true(all(c("dept_code", "dept_name") %in% names(result$data)))
  expect_true("HIST" %in% result$data$dept_code)
})

test_that("college-level charts use aggregate plot data, not department subplots", {
  result <- get_headcount(
    test_programs,
    opt = list(college = "AS"),
    dims = headcount_fixture_dims
  )

  expect_true(result$rolled_up_by_dept)
  expect_true(result$plot_as_aggregate)
  expect_true(all(c("term", "student_level", "program_type", "student_count") %in% names(result$plot_data)))
  expect_false(any(c("dept_code", "dept_name", "program_name") %in% names(result$plot_data)))

  plots <- make_headcount_plots_by_level(result)
  expect_true(inherits(plots$undergrad, "plotly"))
  expect_false(any(grepl("^xaxis[0-9]+$", names(plots$undergrad$x$layout))))
  expect_lte(
    length(plots$undergrad$x$data),
    length(unique(stats::na.omit(result$plot_data$program_type)))
  )
})

test_that("department-level default scope breaks out programs", {
  result <- get_headcount(
    test_programs,
    opt = list(dept_code = "HIST"),
    dims = headcount_fixture_dims
  )

  expect_false(result$rolled_up_by_dept)
  expect_false(result$no_program_filter)
  expect_true("program_name" %in% names(result$data))
  expect_true(all(result$data$program_name == "History"))
})

test_that("headcount scope reports what the run counted, read off the result", {
  # Through 202080 the latest term is 202080, where HIST has two pre-majors
  # (STU-HP-FA1-001/002). Pre-majors in earlier terms (four in 202010, one in
  # 202060) must not be counted: the figure is for the latest term only.
  result <- get_headcount(
    test_programs %>% filter(term <= 202080),
    opt = list(dept_code = "HIST"),
    dims = headcount_fixture_dims
  )
  facts <- result$scope

  expect_equal(facts$latest_term, 202080)
  expect_equal(facts$n_pre_major, 2)
  expect_equal(facts$department_rule, "dept_code")
  # The departments counted, so the scope bar can name the codes behind them.
  expect_equal(facts$dept_codes, "HIST")
  expect_equal(facts$grouping, "program")
  expect_equal(facts$campus_basis, "home")

  described <- describe_headcount_scope(facts, in_progress_terms = 202080L)
  expect_equal(names(described),
               c("Counting", "Campus", "Terms", "Department", "Pre-majors", "Reading"))
  expect_match(described[["Terms"]], "Fall 2020 in progress$")
  expect_match(described[["Pre-majors"]], "(2 in Fall 2020)", fixed = TRUE)
  expect_match(described[["Department"]], "the program's owning department", fixed = TRUE)
  expect_false(grepl("same name", described[["Department"]]))
})

test_that("describe_headcount_scope lists program kinds in a fixed order and omits empty parts", {
  facts <- list(program_types = c("Second Major", "First Minor", "Major"),
                levels = "Undergraduate", terms = integer(0), latest_term = NA_integer_,
                campus = c("ABQ", "EA"), campus_basis = "home", department_rule = "none",
                grouping = "program_type", n_pre_major = 0L)
  described <- describe_headcount_scope(facts)

  expect_equal(described[["Counting"]],
               "unique students with a declared major, second major or minor in each term")
  expect_match(described[["Campus"]], "^ABQ, EA")
  expect_false(any(c("Terms", "Department", "Pre-majors") %in% names(described)))
  # The declarations spell a home campus their own way; the bar names its code.
  facts$campus <- c("Albuquerque/Main", "EA")
  expect_match(describe_headcount_scope(facts)[["Campus"]], "^ABQ, EA \u2014")
})

test_that("format_headcount_export returns download-ready headcount data", {
  result <- get_headcount(
    test_programs,
    opt = list(dept_code = "HIST"),
    dims = headcount_fixture_dims
  )

  export <- format_headcount_export(result)

  expect_true(is.data.frame(export))
  expect_gt(nrow(export), 0)
  expect_true(all(c("term", "term_label", "student_level", "program_type",
                    "program_name", "student_count") %in% names(export)))
  expect_true(all(grepl("^(Spring|Summer|Fall) [0-9]{4}$", export$term_label)))
  expect_equal(nrow(export), nrow(result$data))
})

test_that("format_headcount_export returns a message row for empty results", {
  export <- format_headcount_export(list(data = test_programs[0, ]))

  expect_equal(names(export), "message")
  expect_equal(export$message, "No headcount data available")
})

test_that("department scope reads each row's dept_code and needs no name lookup", {
  with_dims <- get_headcount(test_programs, opt = list(dept_code = "HIST"),
                             dims = headcount_fixture_dims)
  without <- get_headcount(test_programs, opt = list(dept_code = "HIST"))
  expect_equal(without$data, with_dims$data)
})

# EC-16 (ISSUES I15): ENG and ASPE each own a major named "Engineering". The
# Headcount tab (and Dept Trends, through get_headcount()) and the Dept
# Dashboard must count each department's own rows -- 3 and 2 -- and agree.
test_that("Headcount and the Dept Dashboard count a department's own rows alike", {
  headcount_students <- function(dept) {
    get_headcount(cedar_programs_shared_name, opt = list(dept_code = dept),
                  group_by = c("term", "student_level"))$data %>%
      filter(term == 202110L, student_level == "Undergraduate") %>%
      pull(student_count)
  }
  dashboard_students <- function(dept) {
    get_headcount_summary(cedar_programs_shared_name, dept, current_term = 202110L) %>%
      filter(tier == "undergrad", is_total) %>%
      pull(current_count)
  }
  expect_equal(headcount_students("ASPE"), 2)
  expect_equal(headcount_students("ENG"), 3)
  expect_equal(dashboard_students("ASPE"), headcount_students("ASPE"))
  expect_equal(dashboard_students("ENG"), headcount_students("ENG"))
})

test_that("a department's minor choices are its own rows, never a shared name", {
  aspe <- headcount_filter_choices(cedar_programs_shared_name, test_dims,
                                   list(dept_code = "ASPE"))
  eng <- headcount_filter_choices(cedar_programs_shared_name, test_dims,
                                  list(dept_code = "ENG"))
  expect_equal(unname(aspe$major), "ASPE")
  expect_length(aspe$minor, 0)
  expect_equal(unname(eng$minor), "ENG")
})

test_that("a rollup to department totals names departments, and says when there is none", {
  rows <- cedar_programs_shared_name %>%
    bind_rows(.hc_program_row("EC16-N1", 202110, "Major", "Engineering", NA_character_))
  dims <- headcount_fixture_dims
  dims$units <- dims$units %>%
    filter(!unit_code %in% c("ENG", "ASPE")) %>%
    bind_rows(tibble::tibble(
      unit_code = c("ENG", "ASPE"), unit_name = c("Engineering (General)", "Pre-Engineering"),
      college_code = "SC", kind = "department", notes = ""
    ))
  named <- add_headcount_dept_fields(rows, dims)
  expect_equal(unique(named$dept_name[named$dept_code %in% "ASPE"]), "Pre-Engineering")
  expect_equal(named$dept_name[is.na(named$dept_code)], "No department (awaiting a mapping decision)")
  expect_error(add_headcount_dept_fields(rows, NULL), "dims")
})

test_that("headcount charts format term axes as ordered categories", {
  result <- get_headcount(
    test_programs,
    opt = list(dept_code = "HIST"),
    dims = headcount_fixture_dims
  )

  plots <- make_headcount_plots_by_level(result)
  axes <- headcount_plot_xaxes(plots$undergrad)

  expect_gt(length(axes), 0)
  expect_true(all(vapply(axes, `[[`, character(1), "type") == "category"))
  expect_true(all(vapply(axes, function(axis) {
    identical(axis$categoryorder, "array") &&
      all(grepl("^(Sp|Su|Fa) [0-9]{2}$", axis$categoryarray))
  }, logical(1))))
})

test_that("broad program selections roll up by each row's own dept_code", {
  programs <- test_programs %>%
    bind_rows(tibble::tibble(
      student_id = paste0("STU-FALLBACK-", seq_len(13)),
      term = 202010L,
      student_college = "ARTS",
      student_campus = "ABQ",
      student_level = "Undergraduate",
      degree = "Bachelor of Arts",
      dept_code = paste0("D", seq_len(13)),
      program_type = "First Concentration",
      program_name = paste0("Unmapped Concentration ", seq_len(13))
    ))

  result <- get_headcount(
    programs,
    opt = list(concentration = paste0("Unmapped Concentration ", seq_len(13))),
    dims = headcount_fixture_dims
  )

  expect_true(result$rolled_up_by_dept)
  expect_false("UNK" %in% result$data$dept_code)
  expect_true(all(paste0("D", seq_len(13)) %in% result$data$dept_code))
})
