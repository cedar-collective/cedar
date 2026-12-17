# The app institution and unit regressions share the same authored scenarios.

test_that("the institution preserves its original cohort and copies complete histories", {
  raw <- build_demo_sources(cohorts = 2L, fixture_path = "fixtures/designed_test_data.R")
  expect_identical(raw, build_demo_sources(cohorts = 2L,
    fixture_path = "fixtures/designed_test_data.R"))
  cl <- raw$class_lists
  original <- cl %>% filter(grepl("^FIX-base:", `Course Reference Number`))
  expect_equal(original$`Student ID`, test_students$student_id)
  expect_equal(original$`Final Grade`, test_students$final_grade)
  expect_equal(original$`Academic Period Code`, test_students$term)
  copied <- cl %>% filter(grepl("^COHORT2-FIX-base:", `Course Reference Number`))
  expect_equal(sub("^COHORT2-", "", copied$`Student ID`), original$`Student ID`)
  expect_equal(copied$`Final Grade`, original$`Final Grade`)
  expect_equal(copied$`Academic Period Code`, original$`Academic Period Code`)
  expect_equal(nrow(anti_join(cl, raw$DESRs,
    by = c("Academic Period Code" = "TERM", "Course Reference Number" = "CRN"))), 0L)
  expect_setequal(raw$DESRs$CAMP, c("ABQ", "EA", "GA"))
  # Every graduate took classes: the six of the graduates fixture's people with
  # a record, in each cohort. The pathway fixtures' graduates, described by
  # declarations alone, and GG_NOREC stay unit-test inputs.
  expect_true(all(raw$degrees$ID %in% cl$`Student ID`))
  expect_equal(nrow(raw$degrees), 12L)
  # HIST 1110's hand-worked grade scenario: 21 registered and nine late drops.
  hist <- original %>% filter(`Academic Period Code` == 202010L,
                             `Subject Code` == "HIST", `Course Number` == "1110")
  expect_equal(sum(hist$`Registration Status Code` %in% STATUS_REGISTERED), 21L)
  expect_equal(sum(hist$`Registration Status Code` %in% STATUS_DROP_LATE), 9L)
  expect_error(build_demo_sources(cohorts = 0), "cohorts")
})

test_that("fixture institution survives production transforms with usable provenance", {
  root <- normalizePath("../..")
  target <- tempfile("cedar-fixture-institution-")
  dir.create(target)
  on.exit(unlink(target, recursive = TRUE), add = TRUE)
  # The real exporter isolates parser globals and exercises safe publication too.
  log <- tempfile("cedar-fixture-export-", fileext = ".log")
  on.exit(unlink(log), add = TRUE)
  rc <- withr::with_dir(root, system2(file.path(R.home("bin"), "Rscript"),
    c("--vanilla", "dev/generate-demo.R", shQuote(target)), stdout = log, stderr = log))
  expect_equal(rc, 0, info = paste(tail(readLines(log), 30), collapse = "\n"))
  if (rc != 0) return(invisible(NULL))
  students <- qs2::qs_read(file.path(target, "cedar_registrations.qs"))
  sections <- qs2::qs_read(file.path(target, "cedar_sections.qs"))
  programs <- qs2::qs_read(file.path(target, "cedar_programs.qs"))
  degrees <- qs2::qs_read(file.path(target, "cedar_degrees.qs"))
  # A degree's major code is one the demo's programs.csv has, as its programs'
  # are: Dept Trends finds a department's degrees by its programs' codes.
  demo_codes <- read_institution_file("programs", cedar_institution_dir(root, "demo"))$program_code
  expect_true(all(degrees$major_code %in% demo_codes))
  # Outcomes are classified at load (cedar_attempts), never saved.
  expect_false(file.exists(file.path(target, "cedar_grades.qs")))
  # The institution has no applicants, and its empty table still reads: the
  # transform keeps the columns it knows by the export's names, so a column
  # named any other way is gone from the table the app loads, and every reader
  # of high-school GPA stops (I137).
  applicants <- qs2::qs_read(file.path(target, "cedar_applicants.qs"))
  expect_equal(nrow(applicants), 0L)
  expect_equal(nrow(applicant_hs_gpa(applicants)), 0L)
  # The saved tables carry keys, never a unit (ADR-001 step 3); the loader
  # attaches it. The demo is its own institution (ADR-002 Stage 5): PSYC-MIN
  # has a unit only in institution/demo/, so reading UNM's files instead would
  # leave it none.
  expect_false(any(c("dept_code", "college_code", "college_basis") %in% names(programs)))
  expect_false(any(c("department", "college", "college_basis") %in% names(sections)))
  demo_dims <- build_cedar_dims(read_institution_mappings(cedar_institution_dir(root, "demo")))
  attached <- suppressMessages(attach_default_units(
    list(cedar_registrations = students, cedar_sections = sections, cedar_programs = programs), demo_dims))
  students <- attached$cedar_registrations
  sections <- attached$cedar_sections
  programs <- attached$cedar_programs
  expect_equal(unique(programs$dept_code[programs$major_code %in% "PSYC-MIN"]), "PSYC")
  expect_equal(nrow(anti_join(students, sections, by = c("term", "crn"))), 0L)
  # One instructor ID in both tables (I52): the transform hashes each source
  # alike, so a section's instructor is its class-list rows'. Sections carry
  # no faculty attribute.
  expect_false("job_cat" %in% names(sections))
  expect_true(all(grepl("^[0-9a-f]{32}$", stats::na.omit(sections$instructor_id))))
  same_section <- students %>% distinct(term, crn, roster_id = instructor_id) %>%
    inner_join(distinct(sections, term, crn, instructor_id), by = c("term", "crn"))
  expect_gt(nrow(same_section), 0L)
  expect_equal(sum(same_section$roster_id != same_section$instructor_id, na.rm = TRUE), 0L)
  expect_false(anyNA(students$synthetic_cohort))
  expect_setequal(students$synthetic_cohort, 1:5)
  original <- students %>% filter(synthetic_cohort == 1L, fixture_source == "base")
  expect_setequal(original$fixture_student_id, test_students$student_id)
  hist <- calc_cl_enrls(original) %>%
    filter(subject_course == "HIST 1110", term == 202010L, campus == "ABQ")
  expect_equal(hist$registered, 21L)
  expect_equal(hist$census_enrl, 30L)
  xl <- sections %>% filter(synthetic_cohort == 1L, fixture_source == "base",
                            term == 202080L, subject_course == "BIOL 2305")
  expect_equal(get_enrl(xl, list(uel = FALSE,
    group_cols = c("term", "campus", "subject_course")))$total_enrl, 71)
  # The student-course dedup must not let a waitlist row delete the evidence
  # that the same student also held a seat. NUR2010-FA20-DUAL is WL *and* RE in
  # NURS 2010; if WL wins, the class-list demand rule can no longer exclude
  # them and 28 real waiters read as 29.
  dual <- students %>% filter(fixture_student_id == "NUR2010-FA20-DUAL")
  expect_true(all(dual$registration_status_code %in% STATUS_REGISTERED))
  demand <- get_classlist_waitlist_demand(
    original,
    list(course = "NURS 2010", term = 202080L, uel = FALSE)
  )
  expect_equal(sum(demand$waiting), 28L)

  # Replicated ordinary sections must never become one giant crosslist.
  regular <- sections %>% filter(fixture_section_id == "S10001")
  expect_true(all(is.na(regular$crosslist_group)))
  expect_equal(nrow(regular), 5L)
  # EC-10 has four concurrent History/English students in Spring 2020 and
  # one in Fall 2020, before replication. Different-term declarations do not
  # qualify; the malformed records stay out of the generated institution.
  concurrent <- programs %>% filter(fixture_source == "concurrent_programs")
  expect_setequal(concurrent$fixture_student_id, paste0("EC10-", LETTERS[1:7]))
  combined <- get_headcount(concurrent,
    list(major_codes = "HIST", minor_codes = "ENGL"), group_by = "term",
    dims = test_dims)$data
  expect_equal(combined %>% arrange(term) %>% pull(student_count), c(20L, 5L))
})

test_that("developer launcher is syntactically valid and isolated from production", {
  expect_equal(system2("bash", c("-n", "../../scripts/dev.sh")), 0)
  expect_equal(system2("bash", c("-n", "../../dev/init.sh")), 0)
  compose <- paste(readLines("../../compose.dev.yml"), collapse = "\n")
  script <- paste(readLines("../../scripts/dev.sh"), collapse = "\n")
  expect_false(grepl("CEDAR_DATA_DIR|external: true|container_name:", compose))
  expect_true(grepl("127.0.0.1:", compose, fixed = TRUE))
  expect_true(grepl("--env-file /dev/null -p cedar-demo -f compose.dev.yml", script, fixed = TRUE))
})
