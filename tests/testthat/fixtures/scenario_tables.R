# Scenario tables: the fixed tables one test file reads.
#
# fixtures/designed_test_data.R is the test database. This file holds what the
# tests read beyond it: a minimal frame typed by hand as the input of one
# function, or a table derived once from the designed fixtures (a population,
# an attempts table, a scenario's edges). Each is built once, when setup.R
# sources this file after the fixtures and the measure tables exist, and is the
# same object for every test. Nothing here is a function: a table that needs
# an argument is a helper (helper-<topic>.R), and a test that needs a variant
# says so in its own body.
#
# Sections are named for the test file that reads them, in the order testthat
# runs them. A table may read one defined above it.

# ── test-admin.R ────────────────────────────────────────────────────────────────

# Scaffolding: a mapping-file list with three program rows. FRAD carries
# students in the HP01 fixture; ZZZZ appears only in the file (a degree-only
# code) and must still be listed, with no students; NURS is confirmed and must
# not be.
review_files <- list(
  programs = data.frame(
    program_code = c("NURS", "FRAD", "ZZZZ"), in_college = "",
    program_name = c("Nursing", "Radiologic Sciences", "Ghost"),
    unit_code = c("NURS", "RADS", ""), college_code = "", is_pre_major = c("FALSE", "TRUE", "FALSE"),
    leads_to = "", accelerated_online = "FALSE", basis = c("decided", "inherited", "unresolved"),
    status = c("confirmed", "proposed", "proposed"), evidence = "", notes = ""),
  settings = data.frame(setting = c("mapping_files_url", "source_files_url"),
                        value = c("https://github.com/org/repo/blob/main/institution/x",
                                  "https://github.com/org/repo/blob/main"))
)

# ── test-scope-bar.R ────────────────────────────────────────────────────────────

# Scaffolding: unit_mapping_rows() output for one department with one subject,
# one program and one pre-major, the shape unit_codes_scope() reads.
scope_unit_rows <- list(
  units = tibble::tibble(unit_code = "HIST", unit_name = "History", college_code = "AS",
                         college_name = "Arts and Sciences"),
  subjects = tibble::tibble(unit_code = "HIST", subject_code = "HIST", in_college = NA_character_,
                            in_level = NA_character_),
  programs = tibble::tibble(unit_code = "HIST", program_code = c("HIST", "FHIS"),
                            program_name = c("History", "Pre-History"), is_pre_major = c(FALSE, TRUE),
                            leads_to = c(NA, "HIST"), in_college = NA_character_)
)

# Scaffolding: what build_admin_mapping_issues() would say about three codes.
# FRAD is proposed in the file (merged into its row), NOFILE has no row at all
# (listed, unlinked), and NURS is already confirmed (not listed, but counted).
review_issues <- tibble::tibble(
  issue_type = c("pre_major_self_mapped_department", "declared_majors_far_exceed_graduates",
                 "identity_fallback_department"),
  severity = "warning", review_status = "needs_review",
  program_code = c(NA, "BA-NOFILE-AS", NA), major_code = c("FRAD", "NOFILE", "NURS"),
  college_code = NA, dept_code = NA, degree_level = NA, program_type = NA,
  details = c("pre-major maps to itself", "no department owner", "falls back to itself"))

# Scaffolding for build_counting_rules(): the transform's output columns the
# rules read, as small frames. Programs: two concentration rows (one under an
# undecided major, so no department, and flagged a pre-major by its name, as
# tables built before I21's fix show "Pre-Law"), one coded pre-major by name (FZZZ),
# one PHRD undergraduate, rows reporting Banner's college. Sections: a cross-list
# group spanning HIST and ENGL (home and partner) and one within HIST, an
# excluded course, levels 3 lower / 1 upper / 1 grad. Students: S1-S3 in
# 202080; S3 at TA has no program record. Student terms: their home campus and
# whether they declared, as cedar_student_terms records it, plus S4, declared
# with no class-list row, whom the no-program-record rule never counts.
counting_rule_tables <- local({
  programs <- tibble::tibble(
    student_id = c("S1", "S1", "S2", "S2", "S1", "S2"), term = 202080L,
    program_type = c("Major", "First Concentration", "Major", "First Concentration",
                     "Second Major", "First Minor"),
    program_name = c("History", "Public Policy", "Zed", "Law", "Pharmacy", "Undecided"),
    major_code = c("HIST", NA, "FZZZ", NA, "PHRD", "UNDC"),
    dept_code = c("HIST", "HIST", NA, NA, "PHRM", NA),
    is_pre_major = c(FALSE, FALSE, TRUE, TRUE, TRUE, FALSE),
    pre_major_basis = c("programs_csv", "name_prefix", "name_prefix", "name_prefix",
                        "phrd_undergraduate", "programs_csv"),
    college_basis = c("mapped", "mapped", "banner", "banner", "mapped", "banner"),
    student_campus = c("Albuquerque/Main", "Albuquerque/Main", "Albuquerque/Main",
                       "Albuquerque/Main", "Albuquerque/Main", "Albuquerque/Main"))
  sections <- tibble::tibble(
    term = 202080L, campus = c("ABQ", "ABQ", "ABQ", "ABQ", "EA"),
    subject = c("HIST", "ENGL", "HIST", "HIST", "ZZZZ"),
    subject_course = c("HIST 300", "ENGL 300", "HIST 101", "HIST 501", excluded_courses[1]),
    level = c("upper", "lower", "lower", "grad", "lower"),
    department = c("HIST", "ENGL", "HIST", "HIST", NA),
    college_basis = c("mapped", "mapped", "mapped", "mapped", "banner"),
    crosslist_group = c("G1", "G1", "G2", "G2", NA),
    crosslist_role = c("home", "partner", "internal", "internal", NA))
  # As the loader keys them (attach_course_ids()); no code is renamed here.
  sections$course_id <- sections$subject_course
  sections$listed_code <- sections$subject_course
  students <- tibble::tibble(
    student_id = c("S1", "S2", "S3", "S3"), term = 202080L,
    campus = c("ABQ", "EA", "TA", "ZZ"),
    college_basis = c("mapped", "mapped", "banner", "mapped"))
  student_terms <- tibble::tibble(
    student_id = c("S1", "S2", "S3", "S4"), term = 202080L,
    student_campus = c("ABQ", "ABQ", "TA", "ABQ"),
    declared = c(TRUE, TRUE, FALSE, TRUE), class_list_rows = c(1L, 1L, 2L, 0L))
  list(programs = programs, sections = sections, students = students,
       student_terms = student_terms)
})

# ── test-catalogs.R ─────────────────────────────────────────────────────────────

# One valid row of each mapping file: what a mapping directory holds when a
# test needs the file and nothing in particular in it.
mapping_program_row <- data.frame(
  program_code = "HIST", in_college = "", program_name = "HIST", unit_code = "HIST",
  college_code = "", is_pre_major = "FALSE", leads_to = "", accelerated_online = "FALSE",
  basis = "decided", status = "confirmed", evidence = "", notes = "")

mapping_subject_row <- data.frame(
  subject_code = "HIST", in_college = "AS", in_level = "", unit_code = "HIST",
  college_code = "", status = "confirmed", evidence = "", notes = "")

mapping_history_row <- data.frame(
  kind = "course", from_code = "MATH 120", to_code = "MATH 1215",
  effective_term = "202080", scope = "", basis = "catalog", status = "confirmed",
  evidence = "", notes = "")

# programs.csv as five tests design it, typed once; a test reads its rows by
# name (mapping_programs$invalid). Every program's name is its code, and HIST
# is the unit of every row that names no other.
mapping_programs <- local({
  rows <- tibble::tribble(
    ~table,       ~program_code, ~in_college, ~unit_code, ~college_code, ~is_pre_major, ~leads_to, ~basis,          ~status,
    # invalid: one row per fault the programs validator names.
    "invalid",    "HIST",        "",          "HIST",     "",            "FALSE",       "",        "decided",       "confirmed",  # a duplicate...
    "invalid",    "HIST",        "",          "HIST",     "",            "FALSE",       "",        "decided",       "confirmed",  # ...of this row
    "invalid",    "FHIS",        "",          "HIST",     "",            "TRUE",        "NOPE",    "decided",       "confirmed",  # target not a program
    "invalid",    "ANTH",        "",          "ANTH",     "",            "FALSE",       "",        "decided",       "confirmed",  # unit not in units.csv
    "invalid",    "NOND",        "",          "",         "",            "FALSE",       "",        "decided",       "confirmed",  # confirmed, no unit, not no_unit
    "invalid",    "GUES",        "",          "",         "",            "FALSE",       "",        "unresolved",    "confirmed",  # unresolved but confirmed
    "invalid",    "ODD",         "",          "HIST",     "",            "FALSE",       "",        "vibes",         "maybe",      # no such basis, no such status
    "invalid",    "LEAD",        "",          "HIST",     "",            "FALSE",       "HIST",    "decided",       "confirmed",  # target on a non-pre-major
    "invalid",    "SOCI",        "",          "SOCI",     "",            "FALSE",       "",        "decided",       "confirmed",
    "invalid",    "FSOC",        "",          "HIST",     "",            "TRUE",        "SOCI",    "decided",       "confirmed",  # target in another unit
    "invalid",    "FSOX",        "",          "HIST",     "",            "TRUE",        "SOCI",    "course_taking", "proposed",   # ...which is a fault only once confirmed
    # colleges: CRIM's unit, and so its college, depends on the in_college row.
    # BCHM is owned by HIST (college AS) and sets its own college; its pre-major
    # FBCH sets none. GUES is undecided. Nothing owns UNDC or NOND; UNDC names
    # a college, NOND names none.
    "colleges",   "CRIM",        "",          "SOCI",     "",            "FALSE",       "",        "decided",       "confirmed",
    "colleges",   "CRIM",        "AD",        "CJUS",     "",            "FALSE",       "",        "override",      "confirmed",
    "colleges",   "BCHM",        "",          "HIST",     "AD",          "FALSE",       "",        "decided",       "confirmed",
    "colleges",   "FBCH",        "",          "HIST",     "",            "TRUE",        "BCHM",    "decided",       "confirmed",
    "colleges",   "GUES",        "",          "",         "",            "FALSE",       "",        "unresolved",    "proposed",
    "colleges",   "UNDC",        "",          "",         "AS",          "FALSE",       "",        "no_unit",       "confirmed",
    "colleges",   "NOND",        "",          "",         "",            "FALSE",       "",        "no_unit",       "confirmed",
    # line_order: CRIM's college-specific row is first, on purpose (file line 2);
    # its every-college row is last (line 4).
    "line_order", "CRIM",        "AD",        "CJUS",     "",            "FALSE",       "",        "override",      "confirmed",
    "line_order", "HIST",        "",          "HIST",     "",            "FALSE",       "",        "decided",       "confirmed",
    "line_order", "CRIM",        "",          "SOCI",     "",            "FALSE",       "",        "decided",       "confirmed",
    # units: mirrors UNM's CRIM, Sociology on main campus and Criminal Justice at
    # the branches (college AD); ART is a proposal; nothing owns NOND.
    "units",      "CRIM",        "",          "SOCI",     "",            "FALSE",       "",        "decided",       "confirmed",
    "units",      "CRIM",        "AD",        "CJUS",     "",            "FALSE",       "",        "override",      "confirmed",
    "units",      "ART",         "",          "HIST",     "",            "FALSE",       "",        "course_taking", "proposed",
    "units",      "NOND",        "",          "",         "",            "FALSE",       "",        "no_unit",       "confirmed",
    # attach: HIST and CRIM (SOCI, but CJUS at the branch college AD), BCHM owned
    # by HIST but credited to AD, its pre-major FBCH, and UNDC, which nothing
    # owns but college AS reports.
    "attach",     "HIST",        "",          "HIST",     "",            "FALSE",       "",        "decided",       "confirmed",
    "attach",     "CRIM",        "",          "SOCI",     "",            "FALSE",       "",        "decided",       "confirmed",
    "attach",     "CRIM",        "AD",        "CJUS",     "",            "FALSE",       "",        "override",      "confirmed",
    "attach",     "BCHM",        "",          "HIST",     "AD",          "FALSE",       "",        "decided",       "confirmed",
    "attach",     "FBCH",        "",          "HIST",     "",            "TRUE",        "BCHM",    "decided",       "confirmed",
    "attach",     "UNDC",        "",          "",         "AS",          "FALSE",       "",        "no_unit",       "confirmed"
  ) %>%
    mutate(program_name = program_code, accelerated_online = "FALSE", evidence = "", notes = "")
  lapply(split(rows[names(mapping_program_row)], rows$table), as.data.frame)
})

# subjects.csv as four tests design it, typed once and read by name.
mapping_subjects <- local({
  rows <- tibble::tribble(
    ~table,           ~subject_code, ~in_college, ~in_level, ~unit_code, ~college_code, ~status,
    # invalid: ANTH names a unit units.csv does not have and a college
    # colleges.csv does not have.
    "invalid",        "HIST",        "AS",        "",        "HIST",     "",            "confirmed",
    "invalid",        "ANTH",        "XX",        "",        "ANTH",     "",            "confirmed",
    # with_proposals: HIST is confirmed; ANTH is a proposal with a suggested
    # unit; GEX is a proposal nothing settled.
    "with_proposals", "HIST",        "AS",        "",        "HIST",     "",            "confirmed",
    "with_proposals", "ANTH",        "AS",        "",        "SOCI",     "",            "proposed",
    "with_proposals", "GEX",         "AS",        "",        "",         "",            "proposed",
    # specificity: mirrors UNM's GLNS, one unit (SOCI, home college AS) whose
    # graduate courses keep the unit's college and whose other courses are
    # credited to AD, with its lower-division courses in AD sections taught by
    # CJUS. HIST has a row for section college AS and one for graduate courses
    # in any college.
    "specificity",    "HIST",        "AS",        "",        "HIST",     "",            "confirmed",
    "specificity",    "HIST",        "",          "grad",    "SOCI",     "",            "confirmed",
    "specificity",    "GLNS",        "",          "grad",    "SOCI",     "",            "confirmed",
    "specificity",    "GLNS",        "",          "",        "SOCI",     "AD",          "confirmed",
    "specificity",    "GLNS",        "AD",        "lower",   "CJUS",     "",            "confirmed",
    # bad_level: senior is not a level.
    "bad_level",      "HIST",        "AS",        "",        "HIST",     "",            "confirmed",
    "bad_level",      "HIST",        "AS",        "senior",  "HIST",     "",            "confirmed"
  ) %>%
    mutate(evidence = "", notes = "")
  lapply(split(rows[names(mapping_subject_row)], rows$table), as.data.frame)
})

# course_code_history.csv with one row or pair of rows per fault the code-history
# validator names.
mapping_code_history_invalid <- tibble::tribble(
  ~kind,     ~from_code, ~to_code,    ~effective_term, ~scope,          ~basis,    ~status,
  "course",  "SOCI 371", "SOCI 371",  "202080",        "",              "catalog", "confirmed",  # a code does not succeed itself
  "course",  "MATH 120", "MATH 1215", "202080",        "",              "catalog", "confirmed",  # a duplicate...
  "course",  "MATH 120", "MATH 1215", "202080",        "",              "catalog", "confirmed",  # ...of this row
  "course",  "MATH 121", "MATH 1220", "202080",        "",              "catalog", "confirmed",  # a confirmed split...
  "course",  "MATH 121", "MATH 1230", "202080",        "",              "catalog", "confirmed",  # ...into two codes
  "course",  "MATH 122", "MATH 1240", "202080",        "",              "catalog", "proposed",   # a proposed split is fine
  "course",  "MATH 122", "MATH 1250", "202080",        "",              "catalog", "proposed",
  "subject", "PSY",      "PSYC",      "202080",        "undergraduate", "catalog", "confirmed",  # scope on a subject row
  "subject", "ALB",      "ALBS",      "2020",          "",              "catalog", "confirmed",  # not a term code
  "subject", "A",        "B",         "202080",        "",              "catalog", "confirmed",  # a cycle...
  "subject", "B",        "A",         "202080",        "",              "catalog", "confirmed",  # ...of two
  "course",  "soci 371", "SOCI 3710", "202080",        "",              "catalog", "confirmed",  # a lower-case code
  "major",   "RADS",     "FRAD",      "202080",        "",              "vibes",   "maybe"       # no such kind, basis or status
) %>%
  mutate(evidence = "", notes = "") %>%
  as.data.frame()

# program_code_history.csv rows, one or a pair per fault the validator names,
# over programs.csv rows OLD, NEW, ALT, P and Q (mapping_program_row, each
# named for its code).
mapping_program_history <- list(
  programs = do.call(rbind, lapply(c("OLD", "NEW", "ALT", "P", "Q"), function(code)
    transform(mapping_program_row, program_code = code, program_name = code))),
  program_code_history = tibble::tribble(
    ~kind,     ~from_code, ~to_code, ~effective_term, ~scope,           ~basis,    ~status,
    "program", "GONE",     "NEW",    "202380",        "",               "decided", "confirmed",  # GONE is not in programs.csv
    "program", "OLD",      "NEW",    "202380",        "",               "decided", "confirmed",  # a confirmed split...
    "program", "OLD",      "ALT",    "202380",        "",               "decided", "confirmed",  # ...into two codes
    "program", "P",        "Q",      "202380",        "",               "decided", "confirmed",  # a cycle...
    "program", "Q",        "P",      "202380",        "",               "decided", "confirmed",  # ...of two
    "program", "NEW",      "P",      "202380",        "graduate only",  "decided", "confirmed"   # partial: not followed, so no split
  ) %>%
    mutate(evidence = "", notes = "") %>%
    as.data.frame()
)

unm_settings <- data.frame(
  setting = c("mapping_files_url", "source_files_url", "projection_history_start_term"),
  value   = c("https://github.com/org/repo/blob/main/institution/x",
              "https://github.com/org/repo/blob/main", "202210"))

one_unit <- list(
  colleges = data.frame(college_code = c("AS", "AD"), college_name = c("Arts and Sciences", "Branch"),
                        source_names = c("", "Branch Campuses|ED")),
  units    = data.frame(unit_code = c("HIST", "SOCI", "CJUS"),
                        unit_name = c("History", "Sociology", "Criminal Justice"),
                        college_code = c("AS", "AS", "AD"), kind = "department", notes = ""),
  subjects = mapping_subject_row
)

good_levels <- data.frame(leading_digit = as.character(0:9),
                          level = c(rep("lower", 3), rep("upper", 2), rep("grad", 5)))

unm_programs <- read_institution_mappings(cedar_institution_dir(cedar_base_dir, "unm"))$programs

# A program renamed in program_code_history.csv, stated on the shared fixture's
# STU-MGMT-CHG1 (Business Analytics, BUAN-BBA, in Spring 2020; Business
# Management, BUMG-BBA, in Fall 2020): read as one program renamed from Fall
# 2020. The real files rename no fixture code, so without this table the two
# are two programs. Read by test-population.R, test-pathways-helpers.R and
# test-pathways-integration.R.
program_rename_successions <- data.frame(
  from_code = "BUAN-BBA", to_code = "BUMG-BBA", effective_term = 202080L,
  stringsAsFactors = FALSE)

# ── test-course-attempts.R ──────────────────────────────────────────────────────

# The designed seats of the DFW demographics tests: HIST 1110 rows copied from
# the fixture's first, one per student, with the status and grade each test
# reads.
#   demo:      demo-01 A, demo-02 F, demo-03 late drop, demo-04 early drop,
#              demo-05 C-, demo-06 A
#   threshold: threshold-01 C-, threshold-02 A
dfw_demo_rows <- local({
  base_row <- test_students %>%
    dplyr::filter(subject_course == "HIST 1110") %>%
    dplyr::slice(1)
  seats <- function(ids, statuses, grades) {
    dplyr::bind_rows(lapply(seq_along(ids), function(i) {
      base_row %>% dplyr::mutate(
        student_id = ids[[i]], crn = as.character(93000 + i),
        registration_status_code = statuses[[i]], final_grade = grades[[i]]
      )
    }))
  }
  list(
    demo = seats(paste0("demo-0", 1:6), c("RE", "RE", "DW", "DR", "RE", "RE"),
                 c("A", "F", NA, NA, "C-", "A")),
    threshold = seats(c("threshold-01", "threshold-02"), c("RE", "RE"), c("C-", "A"))
  )
})

# The groups are the student-term table's, never the class list's (ADR-001
# step 5): the loaded class list carries no description, so each designed seat
# gets its classification and primary major from a student-term row here. The
# demo seats carry two codes programs.csv does not, so each is named as itself;
# the second is a pre-major, so it reads with the suffix every major table uses.
dfw_demo_student_terms <- list(
  demo = tibble::tibble(
    student_id = dfw_demo_rows$demo$student_id, term = as.integer(dfw_demo_rows$demo$term),
    student_classification = c(rep("Freshman", 4), "Sophomore", "Sophomore"),
    classification_source = "previous_term",
    primary_major_code = c(rep("ZZHIST", 4), "ZZBIOL", "ZZBIOL"),
    is_pre_major = c(rep(FALSE, 4), TRUE, TRUE)
  ),
  threshold = tibble::tibble(
    student_id = dfw_demo_rows$threshold$student_id,
    term = as.integer(dfw_demo_rows$threshold$term),
    student_classification = "Sophomore", classification_source = "previous_term",
    primary_major_code = "ZZBIOL", is_pre_major = FALSE
  )
)

# ── test-course-demographics-donuts.R ───────────────────────────────────────────

# Same category at two campuses, and a percentage column deliberately
# inconsistent with the headcounts — both true of the real source.
multi_campus_demo <- local({
  majors <- c("HIST", "ANTH", "ENGL", "PSYC", "BIOL", "MATH", "CHEM", "ECON", "SOCI")
  demo <- expand.grid(major_code = majors, campus = c("ABQ", "EA"),
                      stringsAsFactors = FALSE)
  demo$college        <- "AS"
  demo$subject_course <- "HIST 1105"
  demo$term_type      <- "fall"
  demo$mean           <- c(40, 30, 20, 15, 10, 5, 4, 3, 2,
                           20, 15, 10,  8,  5, 3, 2, 1, 1)
  demo$term_type_pct  <- round(100 * demo$mean / sum(demo$mean[demo$campus == "ABQ"]), 1)
  demo
})

# ── test-course-demographics.R ──────────────────────────────────────────────────

.hist_1110_registered <- test_students %>%
  filter(subject_course == "HIST 1110",
         registration_status_code %in% STATUS_REGISTERED)

# HIST 1110's Rollcall table by classification, as create_course_base_data()
# builds it: registered 21 in 202010, 2 in 202060, 2 in 202080, 2 in 202110.
rollcall_hist_1110 <- suppressMessages(get_course_demographics(
  test_students, test_student_terms, test_course_terms,
  list(course = "HIST 1110", registration_status_code = STATUS_REGISTERED,
       group_cols = c("campus", "college", "term", "term_type", "student_classification", "subject_course", "level"))))

# ── test-course-impact.R ────────────────────────────────────────────────────────

# The two cones read outcomes off cedar_attempts (ADR-001 step 7): MC02's
# attempt table, built to these edges; a test that adds rows rebuilds it.
.impact_attempts <- keyed_attempts(test_students_mc, .impact_edges)

.sequence_audit_fixture <- local({
  late_y <- .mc_row(
    "SEQ_T2", 202080, "SEQ 201", "ABQ", "SEQ",
    grade = NA_character_, instructor = "SEQ_I1"
  ) %>%
    dplyr::mutate(registration_status_code = "DW")

  students <- dplyr::bind_rows(
    .mc_row("SEQ_T1", 202010, "SEQ 101", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_T2", 202010, "SEQ 101", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_T1", 202080, "SEQ 201", "ABQ", "SEQ", "F", "SEQ_I1"),
    late_y,
    .mc_row("SEQ_T1", 202110, "SEQ 201", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_C1", 202080, "SEQ 201", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_C2", 202080, "SEQ 201", "ABQ", "SEQ", "B", "SEQ_I1"),
    # This X pass is outside the requested campus. The student's ABQ Y attempt
    # must therefore remain in the control group.
    .mc_row("SEQ_XC", 202010, "SEQ 101", "GA", "SEQ", "A", "SEQ_I2"),
    .mc_row("SEQ_XC", 202080, "SEQ 201", "ABQ", "SEQ", "A", "SEQ_I1")
  )

  ids <- c("SEQ_T1", "SEQ_T2", "SEQ_C1", "SEQ_C2", "SEQ_XC")
  program_template <- test_programs_mc %>%
    dplyr::filter(student_id == "MC_A2", term == 202010L) %>%
    dplyr::slice(1L)
  programs <- dplyr::bind_rows(lapply(seq_along(ids), function(i) {
    program_template %>%
      dplyr::mutate(
        student_id = ids[[i]],
        program_id = paste0("SEQ-PROG-", i),
        student_campus = "ABQ"
      )
  }))

  list(students = students, programs = programs, ids = ids)
})

# The audit fixture plus SEQ_F1, who failed SEQ 101 on ABQ in 202010 and then
# failed SEQ 201 in 202080 (control: attempted X earlier, did not pass), and
# SEQ_M1, who passed SEQ 101 and then passed the modular SEQ 201X (in no group
# until SEQ 201X is read as part of the later course).
#   Treatment: SEQ_T1 (Y dfw, HS 3.0, ACT 20), SEQ_T2 (Y dfw, no HS, no ACT)
#   Control:   SEQ_C1 (pass, 3.2, 22), SEQ_C2 (pass, 2.8, 16),
#              SEQ_XC (pass, none, none), SEQ_F1 (dfw, 3.0, 19)
.sequence_band_fixture <- local({
  fixture <- .sequence_audit_fixture
  fixture$students <- dplyr::bind_rows(
    fixture$students,
    .mc_row("SEQ_F1", 202010, "SEQ 101", "ABQ", "SEQ", "F", "SEQ_I1"),
    .mc_row("SEQ_F1", 202080, "SEQ 201", "ABQ", "SEQ", "F", "SEQ_I1"),
    .mc_row("SEQ_M1", 202010, "SEQ 101", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_M1", 202080, "SEQ 201X", "ABQ", "SEQ", "A", "SEQ_I1")
  )
  extra <- c("SEQ_F1", "SEQ_M1")
  fixture$programs <- dplyr::bind_rows(fixture$programs, lapply(seq_along(extra), function(i) {
    fixture$programs %>% dplyr::slice(1L) %>%
      dplyr::mutate(student_id = extra[[i]], program_id = paste0("SEQ-PROG-X", i))
  }))
  fixture$applicants <- tibble::tibble(
    student_id = c(fixture$ids, extra),
    high_school_cum_gpa    = c(3.0, NA, 3.2, 2.8, NA, 3.0, NA),
    unm_act_combined_score = c(20, NA, 22, 16, NA, 19, NA)
  )
  fixture
})

# The band fixture plus six students whose first try at SEQ 201 did not pass
# (with no SEQ 101 before), for the second-try comparison
# (opt$compare_with = "second_try"). The edge is Spring 2021 (202110).
#   SEQ_RT1: F 202010, C 202110: second try a pass, in 202110.
#   SEQ_RT2: D 202010, F 202080, A 202110: second try a DFW, in 202080; the
#     third try is never read.
#   SEQ_RS:  F 202010, then SEQ 101 A and SEQ 201 B both in 202080: an X pass
#     in the second try's own term is not before it, so second try, a pass.
#   SEQ_RB:  F 202010, SEQ 101 A 202080, SEQ 201 A 202110: passed X between
#     the tries, in neither group.
#   SEQ_RE:  F 202010, then an early drop (DR, no grade) in 202080: not a try,
#     so not taken again.
#   SEQ_RL:  F 202110, the edge term: no term left to take it again.
# With the band fixture's SEQ_F1 (failed 202080, never again), 7 first tries
# did not pass: 4 were taken again (1 after passing X between), 2 were not
# with a term left, and 1 had none. Comparison group: SEQ_RT1, SEQ_RT2,
# SEQ_RS (1 DFW in 3) against SEQ_T1 and SEQ_T2 (2 in 2).
# SEQ_RT1, SEQ_RT2 and SEQ_RS each have a program record in 202010 (not Pell)
# and in 202080 (Pell): described at their first try, none is Pell.
.sequence_retake_fixture <- local({
  fixture <- .sequence_band_fixture
  early_drop <- .mc_row("SEQ_RE", 202080, "SEQ 201", "ABQ", "SEQ", grade = NA_character_, instructor = "SEQ_I1") %>%
    dplyr::mutate(registration_status_code = "DR")
  fixture$students <- dplyr::bind_rows(
    fixture$students,
    .mc_row("SEQ_RT1", 202010, "SEQ 201", "ABQ", "SEQ", "F", "SEQ_I1"),
    .mc_row("SEQ_RT1", 202110, "SEQ 201", "ABQ", "SEQ", "C", "SEQ_I1"),
    .mc_row("SEQ_RT2", 202010, "SEQ 201", "ABQ", "SEQ", "D", "SEQ_I1"),
    .mc_row("SEQ_RT2", 202080, "SEQ 201", "ABQ", "SEQ", "F", "SEQ_I1"),
    .mc_row("SEQ_RT2", 202110, "SEQ 201", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_RS", 202010, "SEQ 201", "ABQ", "SEQ", "F", "SEQ_I1"),
    .mc_row("SEQ_RS", 202080, "SEQ 101", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_RS", 202080, "SEQ 201", "ABQ", "SEQ", "B", "SEQ_I1"),
    .mc_row("SEQ_RB", 202010, "SEQ 201", "ABQ", "SEQ", "F", "SEQ_I1"),
    .mc_row("SEQ_RB", 202080, "SEQ 101", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_RB", 202110, "SEQ 201", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_RE", 202010, "SEQ 201", "ABQ", "SEQ", "F", "SEQ_I1"),
    early_drop,
    .mc_row("SEQ_RL", 202110, "SEQ 201", "ABQ", "SEQ", "F", "SEQ_I1")
  )
  retakers <- c("SEQ_RT1", "SEQ_RT2", "SEQ_RS")
  others <- c("SEQ_RB", "SEQ_RE", "SEQ_RL")
  template <- fixture$programs %>% dplyr::slice(1L)
  fixture$programs <- dplyr::bind_rows(
    fixture$programs,
    template[rep(1L, 3L), ] %>% dplyr::mutate(student_id = retakers, term = 202010L, pell_eligible = FALSE,
                                              program_id = paste0("SEQ-PROG-RT", 1:3)),
    template[rep(1L, 3L), ] %>% dplyr::mutate(student_id = retakers, term = 202080L, pell_eligible = TRUE,
                                              program_id = paste0("SEQ-PROG-RU", 1:3)),
    template[rep(1L, 3L), ] %>% dplyr::mutate(student_id = others, program_id = paste0("SEQ-PROG-RO", 1:3))
  )
  fixture
})

# The audit fixture plus two students whose rows give a choice of attempt:
#   SEQ_R1 passed SEQ 101 in 202010, passed SEQ 201 in 202080 and passed
#     SEQ 101 again in 202110: treatment, by the first pass.
#   SEQ_D1 sat SEQ 201 on two campuses in 202080, an A on ABQ (listed first)
#     and an F on EA, with no SEQ 101: control, and one outcome, the DFW.
# Read with campuses ABQ and EA:
#   Treatment: SEQ_T1 (Y dfw), SEQ_T2 (Y dfw), SEQ_R1 (Y pass)
#   Control:   SEQ_C1, SEQ_C2, SEQ_XC (pass), SEQ_D1 (dfw)
.sequence_repeat_fixture <- local({
  fixture <- .sequence_audit_fixture
  fixture$students <- dplyr::bind_rows(
    fixture$students,
    .mc_row("SEQ_R1", 202010, "SEQ 101", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_R1", 202080, "SEQ 201", "ABQ", "SEQ", "B", "SEQ_I1"),
    .mc_row("SEQ_R1", 202110, "SEQ 101", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_D1", 202080, "SEQ 201", "ABQ", "SEQ", "A", "SEQ_I1"),
    .mc_row("SEQ_D1", 202080, "SEQ 201", "EA", "SEQ", "F", "SEQ_I2")
  )
  extra <- c("SEQ_R1", "SEQ_D1")
  fixture$programs <- dplyr::bind_rows(fixture$programs, lapply(seq_along(extra), function(i) {
    fixture$programs %>% dplyr::slice(1L) %>%
      dplyr::mutate(student_id = extra[[i]], program_id = paste0("SEQ-PROG-R", i))
  }))
  fixture
})

# .sequence_band_comparison()'s input as build_comparison() leaves it: twelve
# students, where those who passed X first had taken fewer credits.
#   GPA 3.0 (band 2.76 to 3.25):
#     Under 30 credits:  treatment SC_T1 (dfw), SC_T2 (pass); control SC_C1 (dfw), SC_C2 (pass)
#     30 to 59:          treatment SC_T3 (pass); control SC_C3, SC_C4, SC_C5 (pass)
#     not on record:     treatment SC_T5 (pass); control SC_C6 (pass)
#   GPA 3.5 (band 3.26 to 3.75):
#     60 to 89:          treatment SC_T4 (dfw); no control
#     Under 30:          control SC_C7 (pass)
# On the GPA band alone the control rate is 1 of 6 at 3.0 and 0 of 1 at 3.5:
# the five treatment students' 40% stands against an expected 13.3%. Matched
# on credits too, SC_T4 has no one to compare with, and the four left fail 25%
# against an expected 25%: the gap was the credits.
# Pell: SC_T1, SC_T3, SC_C1, SC_C3, SC_C6 and SC_C7 yes; SC_T4 not on record;
# the rest no. No one is first-generation. Matched on Pell too, SC_T5 (no) has
# only SC_C6 (yes) beside it and leaves: three of the five are matched
# (SC_T1 with SC_C1, SC_T2 with SC_C2, SC_T3 with SC_C3), failing 1 in 3
# against 1 in 3.
.sequence_cell_groups <- tibble::tibble(
  student_id = c(paste0("SC_T", 1:5), paste0("SC_C", 1:7)),
  group = rep(c("treatment", "control"), c(5L, 7L)),
  high_school_cum_gpa = c(3.0, 3.0, 3.0, 3.5, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.5),
  total_credits_entering = c(10, 10, 45, 70, NA, 10, 10, 45, 45, 45, NA, 10),
  pell_eligible = c(TRUE, FALSE, TRUE, NA, FALSE, TRUE, FALSE, TRUE, FALSE, FALSE, TRUE, TRUE),
  first_gen = FALSE
)
.sequence_cell_outcomes <- tibble::tibble(
  student_id = .sequence_cell_groups$student_id,
  y_outcome = c("dfw", "pass", "pass", "dfw", "pass", "dfw", "pass", "pass", "pass", "pass", "pass", "pass")
)

# ── test-course-overview.R ──────────────────────────────────────────────────────

# A hand-built overview with only the columns the snapshot reads, so expected
# values are visible here: four falls at ABQ, two at EA.
.snapshot_overview <- local({
  lifecycle <- tibble::tibble(
    campus = c(rep("ABQ", 4), "EA", "EA"),
    term = c(202080L, 202180L, 202280L, 202380L, 202180L, 202280L),
    term_type = "fall",
    subject_course = "HIST 1110",
    first_day_enrl = c(NA, 64L, 80L, 1104L, 10L, 15L),
    census_enrl = c(55, 66, 80, 1110, 10, 15),
    current_enrl = c(50L, 60L, 75L, 1000L, 10L, 15L),
    early_drops = c(5L, 6L, 8L, 10L, 0L, 1L),
    late_drops = c(5L, 6L, 5L, 110L, 0L, 0L),
    waitlisted = c(1L, 2L, 4L, 8L, 0L, 0L)
  )
  list(
    lifecycle = lifecycle,
    sections = tibble::tibble(
      campus = lifecycle$campus, term = lifecycle$term, term_type = "fall",
      subject_course = "HIST 1110", sections = c(2L, 3L, 4L, 40L, 1L, 1L),
      avg_section_size = c(25, 20, 18.75, 25.04, 10, 15)
    ),
    listings = lifecycle[, c("campus", "term", "term_type", "subject_course",
                             "first_day_enrl", "census_enrl", "current_enrl",
                             "early_drops", "late_drops", "waitlisted")],
    overlap = tibble::tibble(
      campus = character(), term = integer(), term_type = character(),
      kind = character(), from_code = character(), to_code = character(),
      students = integer()
    )
  )
})

# ── test-course-pair-dfw.R ──────────────────────────────────────────────────────

# PD01: CHEM 121 on ABQ in three falls (202080, 202180, 202280), the same
# fourteen seats each fall (student ids carry the term):
#   low band (entering GPA 2.0), L1-L4: L1 and L2 also take ENGL 220; L1 and
#     L3 DFW, so CHEM 121's DFW is 1 of 2 with ENGL 220 and 1 of 2 without.
#   mid band (3.2), M1-M9: M1-M3 also take MATH 162 and M1, M2 DFW; of M4-M8,
#     M4 DFWs. M9's timeline is not valid, so M9 is left out.
#   F1, a first-term student (no entering GPA), takes MATH 162 too and DFWs.
# Every seat also takes the lab, CHEM 121L, one family with CHEM 121.
# Per fall, MATH 162: 2 of 3 DFW against 3 x 1/5 = 0.6 expected.
pd01 <- local({
  falls <- c(202080L, 202180L, 202280L)
  seats <- tibble::tribble(
    ~seat, ~gpa, ~valid, ~dfw,  ~others,
    "L1",  2.0,  TRUE,   TRUE,  "ENGL 220",
    "L2",  2.0,  TRUE,   FALSE, "ENGL 220",
    "L3",  2.0,  TRUE,   TRUE,  NA,
    "L4",  2.0,  TRUE,   FALSE, NA,
    "M1",  3.2,  TRUE,   TRUE,  "MATH 162",
    "M2",  3.2,  TRUE,   TRUE,  "MATH 162",
    "M3",  3.2,  TRUE,   FALSE, "MATH 162",
    "M4",  3.2,  TRUE,   TRUE,  NA,
    "M5",  3.2,  TRUE,   FALSE, NA,
    "M6",  3.2,  TRUE,   FALSE, NA,
    "M7",  3.2,  TRUE,   FALSE, NA,
    "M8",  3.2,  TRUE,   FALSE, NA,
    "M9",  3.2,  FALSE,  FALSE, NA,
    "F1",  NA,   TRUE,   TRUE,  "MATH 162"
  )
  rows <- tidyr::crossing(term = falls, seats) %>%
    dplyr::mutate(student_id = paste0("PD01-", seat, "-", term))
  attempt <- function(r, course, outcome) tibble::tibble(
    student_id = r$student_id, term = r$term, campus = "ABQ", subject_course = course, outcome = outcome)
  attempts <- dplyr::bind_rows(
    attempt(rows, "CHEM 121", ifelse(rows$dfw, "dfw", "pass")),
    attempt(rows, "CHEM 121L", "pass"),
    attempt(dplyr::filter(rows, !is.na(others)), dplyr::filter(rows, !is.na(others))$others, "pass")
  )
  # 30 earlier graded hours at the seat's GPA, then 12 this term; a first-term
  # student has only this term's.
  prior_hours <- ifelse(is.na(rows$gpa), 0, 30)
  student_terms <- tibble::tibble(
    student_id = rows$student_id, term = rows$term,
    quality_points = 36, graded_hours = 12,
    cumulative_quality_points = 36 + prior_hours * dplyr::coalesce(rows$gpa, 0),
    cumulative_graded_hours = 12 + prior_hours,
    timeline_valid = rows$valid
  )
  list(attempts = attempts, student_terms = student_terms)
})

# PD02: PD01's CHEM 121 seats with more said about each, on ABQ in the same
# three falls (student ids carry the term). Every seat takes the lab but M4.
#   Passed nothing: M1 DFWs all four of its courses; L3 both of its two. M2
#     DFWs its three ABQ courses and passes HIST 101 on EA, so it passed one;
#     M4 takes CHEM 121 alone and DFWs it, which is not "none of two or more".
#   First-term students F1-F8 (no entering GPA), by high-school GPA: F1-F6
#     3.0; F7 is not among the applicants and F8's is blank. F1, F2 and F7
#     take MATH 162.
#   X1 has no entering GPA and no valid timeline: a record that begins before
#     the data, left out as incomplete, never counted as a first term (I148).
#   A third course: M1 and M3 take PHYS 160 with MATH 162; M5 takes it alone.
#   STAT 145: M5, M6, M7, M8, who all pass CHEM 121.
#   Pell (pd02$groups): yes M1, M2, M4, M5, L1, L3; no M3, M6, M7, M8, L2;
#     L4 has none on file.
# CHEM 121 with MATH 162, per fall:
#   continuing   M1, M2, M3 (2 DFW) against M4-M8 (1 of 5): 3 x 1/5 = 0.6
#     expected. With M1 set aside: M2, M3 (1 DFW) against M4-M8: 2 x 1/5.
#   first-term   F1, F2 (1 DFW) against F3-F6 (1 of 4): 0.5; F7 (DFW) against
#     F8 (pass): 0. So 2 of 3 against 0.5 expected.
#   Pell yes     M1, M2 (2 DFW) against M4, M5 (1 of 2): 1 expected.
#   Pell no      M3 (pass) against M6, M7, M8 (0 of 3): 0 expected.
#   with PHYS 160 too   M1, M3 (1 DFW) against the mid band's other six (2 DFW).
# CHEM 121 with ENGL 220: L1, L2 (1 DFW) against L3, L4 (1 of 2); with L3 set
#   aside, against L4 alone (0 of 1): 0 expected.
# CHEM 121 with PHYS 160: M1, M3, M5 (1 DFW) against M2, M4, M6-M8 (2 of 5).
# CHEM 121 with STAT 145: M5-M8 (0 DFW) against M1-M4 (3 of 4): 3 expected;
#   with M1 set aside, against M2-M4 (2 of 3): 4 x 2/3.
# CHEM 121L with MATH 162: M1, M2, M3 (2 DFW) against M5-M8 (0 of 4).
# MATH 162 with PHYS 160: M1, M3 (1 DFW) against M2 (DFW); every MATH 162
#   student takes CHEM 121, so MATH 162 has no pair with it.
pd02 <- local({
  falls <- c(202080L, 202180L, 202280L)
  seats <- tibble::tribble(
    ~seat, ~gpa, ~hs,  ~valid, ~chem,  ~lab,
    "L1",  2.0,  NA,   TRUE,   "dfw",  "pass",
    "L2",  2.0,  NA,   TRUE,   "pass", "pass",
    "L3",  2.0,  NA,   TRUE,   "dfw",  "dfw",
    "L4",  2.0,  NA,   TRUE,   "pass", "pass",
    "M1",  3.2,  NA,   TRUE,   "dfw",  "dfw",
    "M2",  3.2,  NA,   TRUE,   "dfw",  "dfw",
    "M3",  3.2,  NA,   TRUE,   "pass", "pass",
    "M4",  3.2,  NA,   TRUE,   "dfw",  NA,
    "M5",  3.2,  NA,   TRUE,   "pass", "pass",
    "M6",  3.2,  NA,   TRUE,   "pass", "pass",
    "M7",  3.2,  NA,   TRUE,   "pass", "pass",
    "M8",  3.2,  NA,   TRUE,   "pass", "pass",
    "M9",  3.2,  NA,   FALSE,  "pass", "pass",
    "F1",  NA,   3.0,  TRUE,   "dfw",  "pass",
    "F2",  NA,   3.0,  TRUE,   "pass", "pass",
    "F3",  NA,   3.0,  TRUE,   "pass", "pass",
    "F4",  NA,   3.0,  TRUE,   "pass", "pass",
    "F5",  NA,   3.0,  TRUE,   "dfw",  "pass",
    "F6",  NA,   3.0,  TRUE,   "pass", "pass",
    "F7",  NA,   NA,   TRUE,   "dfw",  "pass",
    "F8",  NA,   NA,   TRUE,   "pass", "pass",
    "X1",  NA,   NA,   FALSE,  "pass", "pass"
  )
  others <- tibble::tribble(
    ~seat, ~subject_course, ~campus, ~outcome,
    "L1",  "ENGL 220",      "ABQ",   "pass",
    "L2",  "ENGL 220",      "ABQ",   "pass",
    "M1",  "MATH 162",      "ABQ",   "dfw",
    "M2",  "MATH 162",      "ABQ",   "dfw",
    "M3",  "MATH 162",      "ABQ",   "pass",
    "F1",  "MATH 162",      "ABQ",   "pass",
    "F2",  "MATH 162",      "ABQ",   "pass",
    "F7",  "MATH 162",      "ABQ",   "pass",
    "M2",  "HIST 101",      "EA",    "pass",
    "M1",  "PHYS 160",      "ABQ",   "dfw",
    "M3",  "PHYS 160",      "ABQ",   "pass",
    "M5",  "PHYS 160",      "ABQ",   "pass",
    "M5",  "STAT 145",      "ABQ",   "pass",
    "M6",  "STAT 145",      "ABQ",   "pass",
    "M7",  "STAT 145",      "ABQ",   "pass",
    "M8",  "STAT 145",      "ABQ",   "pass"
  )
  pell <- tibble::tibble(
    seat = c("M1", "M2", "M4", "M5", "L1", "L3", "M3", "M6", "M7", "M8", "L2"),
    group = c(rep("yes", 6), rep("no", 5))
  )
  rows <- tidyr::crossing(term = falls, seats) %>%
    dplyr::mutate(student_id = paste0("PD02-", seat, "-", term))
  ids <- dplyr::select(rows, seat, term, student_id)
  attempts <- dplyr::bind_rows(
    dplyr::transmute(rows, student_id, term, campus = "ABQ", subject_course = "CHEM 121", outcome = chem),
    rows %>% dplyr::filter(!is.na(lab)) %>%
      dplyr::transmute(student_id, term, campus = "ABQ", subject_course = "CHEM 121L", outcome = lab),
    others %>% dplyr::inner_join(ids, by = "seat", relationship = "many-to-many") %>%
      dplyr::select(student_id, term, campus, subject_course, outcome)
  )
  # 30 earlier graded hours at the seat's GPA, then 12 this term; a first-term
  # student has only this term's.
  prior_hours <- ifelse(is.na(rows$gpa), 0, 30)
  student_terms <- tibble::tibble(
    student_id = rows$student_id, term = rows$term,
    quality_points = 36, graded_hours = 12,
    cumulative_quality_points = 36 + prior_hours * dplyr::coalesce(rows$gpa, 0),
    cumulative_graded_hours = 12 + prior_hours,
    timeline_valid = rows$valid
  )
  applicants <- rows %>%
    dplyr::filter(is.na(gpa), seat != "F7") %>%
    dplyr::transmute(student_id, high_school_cum_gpa = hs)
  groups <- pell %>%
    dplyr::inner_join(ids, by = "seat", relationship = "one-to-many") %>%
    dplyr::select(student_id, term, group)
  list(attempts = attempts, student_terms = student_terms, applicants = applicants, groups = groups)
})

# PD03: a pair set against the other course's usual (get_course_pair_dfw()
# with every course). The same 40 continuing students on ABQ each fall
# 2020-2022, all in one GPA band (3.2 entering): every one takes PSYC 110,
# MATH 120 and HIST 110; S01-S20 also take ENGL 110X and T01-T20 COMM 110,
# which all pass. DFW grades each fall:
#               PSYC 110   MATH 120   HIST 110
#   S01-S20     8 of 20    8 of 20    16 of 20
#   T01-T20     4 of 20    4 of 20     4 of 20
# Each of the three courses with ENGL 110X is set against T, and with COMM
# 110 against S: six pairs listed, each with 60 who took both (PSYC 110 with
# ENGL 110X: 40% against 20%, z = 0.2 / sqrt(0.2 x 0.8 / 60) = 3.87).
# ENGL 110X's usual beside HIST 110 is its students' PSYC 110 and MATH 120
# (n_usual 120): each fall's cell is 8 of 20 against 4 of 20, so
# R = 8 x 16 / 40 = 3.2 and S = 12 x 4 / 40 = 1.2, P = 0.6, Q = 0.4 over six
# cells; odds ratio 19.2 / 7.2 = 8/3. HIST 110's 4 of 20 (odds 1/4) at it is
# odds 2/3, 40%: 24 of 60 expected, 48 seen, 40 points past it. Variance
# 11.52 / (2 x 19.2^2) + 12 / (2 x 19.2 x 7.2) + 2.88 / (2 x 7.2^2) = 0.0868,
# w = 60 x 0.4 x 0.6 = 14.4, z = 24 / sqrt(14.4 + 14.4^2 x 0.0868) = 4.22.
# Beside PSYC 110 its usual is MATH 120 and HIST 110 (HIST's cell 16 of 20
# against 4: R 6.4, S 0.4, P 0.8, Q 0.2): odds ratio 28.8 / 4.8 = 6, so 60%
# expected and 40% seen, 20 points short, z = -12 / sqrt(14.4 + 14.4^2 x
# 0.0883) = -2.10: within it. MATH 120 beside it is the same.
# COMM 110 mirrors it: its students' usual is an odds ratio of 3/8 beside
# HIST 110 (60% expected of their 20%: 40 points under, z = -4.22) and 1/6
# beside PSYC 110 (10% expected of their 20%: 10 points over, z = 2.13).
pd03 <- local({
  falls <- c(202080L, 202180L, 202280L)
  k <- seq_len(20)
  seats <- tibble::tibble(
    seat = c(sprintf("S%02d", k), sprintf("T%02d", k)),
    fourth = rep(c("ENGL 110X", "COMM 110"), each = 20),
    psyc = c(k <= 8, k <= 4), math = c(k <= 8, k <= 4), hist = c(k <= 16, k <= 4)
  )
  rows <- tidyr::crossing(term = falls, seats) %>%
    dplyr::mutate(student_id = paste0("PD03-", seat, "-", term))
  graded <- function(course, fail) {
    tibble::tibble(student_id = rows$student_id, term = rows$term, campus = "ABQ", subject_course = course,
                   outcome = ifelse(fail, "dfw", "pass"))
  }
  attempts <- dplyr::bind_rows(
    graded("PSYC 110", rows$psyc), graded("MATH 120", rows$math), graded("HIST 110", rows$hist),
    tibble::tibble(student_id = rows$student_id, term = rows$term, campus = "ABQ", subject_course = rows$fourth,
                   outcome = "pass")
  )
  # 30 earlier graded hours at 3.2, then 12 this term.
  student_terms <- tibble::tibble(
    student_id = rows$student_id, term = rows$term, quality_points = 36, graded_hours = 12,
    cumulative_quality_points = 36 + 30 * 3.2, cumulative_graded_hours = 42, timeline_valid = TRUE
  )
  list(attempts = attempts, student_terms = student_terms)
})

# ── test-course-pairs.R ─────────────────────────────────────────────────────────

# PS01: five listed pairs, as course_pairs_summary() reads them, every way
# the two checks can fall. On the failed-more side:
#   CHEM 121 still listed and past what its other courses predict (both),
#   MATH 162 still listed, within it,
#   PHYS 160 off the list without the students who failed every course,
#     and past it,
#   BIOL 201 still listed, nothing to expect.
# On the failed-less side, ENGL 220 still listed and past it.
# So more: 4 pairs over 4 courses, 3 still listed, 2 past, 1 both, 1 unknown;
# less: 1, 1, 1, 1, 0. A count of both read off either check alone is 2 or 3,
# and one that takes nothing to expect as past it is 2.
ps01 <- tibble::tribble(
  ~side,  ~campus, ~course,    ~holds, ~beyond_usual,
  "more", "ABQ",   "CHEM 121", TRUE,   TRUE,
  "more", "ABQ",   "MATH 162", TRUE,   FALSE,
  "more", "ABQ",   "PHYS 160", FALSE,  TRUE,
  "more", "ABQ",   "BIOL 201", TRUE,   NA,
  "less", "ABQ",   "ENGL 220", TRUE,   TRUE
)

# PG01: the declarations of three students in Fall 2022, as far as
# student_term_group_tables() reads them.
#   S1 has two rows (two majors): Pell eligible on one and not on the other
#     (yes wins), not first-generation on both, Female on both, and a race
#     that is blank on its first row and on file on its second.
#   S2 has one row: not Pell eligible, nothing on first generation, a blank
#     gender.
#   S3 has one row with nothing on file.
pg01 <- tibble::tribble(
  ~student_id, ~term,   ~pell_eligible, ~first_gen, ~gender,  ~ipeds_race,
  "PG01-S1",   202280L, TRUE,           FALSE,      "Female", "",
  "PG01-S1",   202280L, FALSE,          FALSE,      "Female", "Hispanic",
  "PG01-S2",   202280L, FALSE,          NA,         "",       "White",
  "PG01-S3",   202280L, NA,             NA,         NA,       NA
)

# ── test-course-band-dfw.R ──────────────────────────────────────────────────────

# BD01: GATE 101 and OTHR 200 on ABQ in three falls (202080, 202180, 202280),
# the same seats each fall (student ids carry the term). Every seat but EA1
# takes both.
#   low band (entering GPA 2.0), L01-L10: L01-L06 DFW GATE 101; L01, L02 DFW
#     OTHR 200. GATE 101: 60% against 20% in their other course, excess 40.
#   higher band (3.2), H01-H10: H01, H02 DFW GATE 101; H01 DFWs OTHR 200.
#     GATE 101: 20% against 10%, excess 10.
# So GATE 101's gap is +30 points and OTHR 200's is -30 (its excesses are -40
# and -10): over three falls, 30 attempts a side,
#   se = 100 * sqrt((.6*.4 + .2*.8 + .2*.8 + .1*.9) / 30) = 100 * sqrt(.65 / 30).
# Left out of the entering-GPA reading: F1-F3, first-term students (no
# entering GPA), and V1, whose timeline is not valid. F1 (high-school GPA 2.5)
# DFWs GATE 101 and passes OTHR 200; F2 (3.9) passes both; F3 has no
# high-school GPA on file. EA1 (2.0) takes GATE 101 on EA and nothing else: a
# course of one, banded and never read.
bd01 <- local({
  falls <- c(202080L, 202180L, 202280L)
  seats <- tibble::tibble(
    seat = c(sprintf("L%02d", 1:10), sprintf("H%02d", 1:10), "F1", "F2", "F3", "V1", "EA1"),
    gpa = c(rep(2.0, 10), rep(3.2, 10), NA, NA, NA, 2.0, 2.0),
    valid = c(rep(TRUE, 23), FALSE, TRUE),
    gate_dfw = c(rep(TRUE, 6), rep(FALSE, 4), TRUE, TRUE, rep(FALSE, 8), TRUE, FALSE, FALSE, TRUE, TRUE),
    othr_dfw = c(TRUE, TRUE, rep(FALSE, 8), TRUE, rep(FALSE, 9), FALSE, FALSE, FALSE, TRUE, FALSE)
  )
  rows <- tidyr::crossing(term = falls, seats) %>%
    dplyr::mutate(student_id = paste0("BD01-", seat, "-", term))
  attempts <- dplyr::bind_rows(
    tibble::tibble(student_id = rows$student_id, term = rows$term,
                   campus = ifelse(rows$seat == "EA1", "EA", "ABQ"), subject_course = "GATE 101",
                   outcome = ifelse(rows$gate_dfw, "dfw", "pass")),
    tibble::tibble(student_id = rows$student_id, term = rows$term, campus = "ABQ", subject_course = "OTHR 200",
                   outcome = ifelse(rows$othr_dfw, "dfw", "pass")) %>%
      dplyr::filter(!grepl("-EA1-", student_id))
  )
  prior_hours <- ifelse(is.na(rows$gpa), 0, 30)
  student_terms <- tibble::tibble(
    student_id = rows$student_id, term = rows$term,
    quality_points = 36, graded_hours = 12,
    cumulative_quality_points = 36 + prior_hours * dplyr::coalesce(rows$gpa, 0),
    cumulative_graded_hours = 12 + prior_hours,
    timeline_valid = rows$valid
  )
  first_term <- rows[rows$seat %in% c("F1", "F2"), ]
  applicants <- tibble::tibble(student_id = first_term$student_id,
                               high_school_cum_gpa = ifelse(first_term$seat == "F1", 2.5, 3.9))
  list(attempts = attempts, student_terms = student_terms, applicants = applicants,
       edges = list(last_graded = 202280L, last_enrolled_complete = 202280L))
})

# BD02: BD01 as a page about students reads it. Every BD01 seat is an
# undergraduate whose home campus is ABQ (EA1 too: its GATE 101 is the one
# taught on EA), and twenty more seats take GATE 101 and OTHR 200 on ABQ in
# the same three falls:
#   G01-G10, graduate students, home campus ABQ, entering GPA 2.0: all pass
#     GATE 101, all DFW OTHR 200.
#   T01-T10, undergraduates whose home campus is EA, entering GPA 3.2: all
#     DFW GATE 101, all pass OTHR 200.
# and S1, the one student with two terms (home campus ABQ in both): an
#   undergraduate in 202080, in a first term (no entering GPA, so in no
#   band), who passes OTHR 200; a graduate student in 202180 (entering GPA
#   3.0), who passes SEMR 600, a course nobody else takes. A level is the
#   term's: the undergraduates' reading never holds SEMR 600.
# Undergraduates of home campus ABQ are BD01's seats: GATE 101 on ABQ is +30
#   points, harder, and EA's GATE 101 is read (EA1's home campus is ABQ). 61
#   student-terms are outside that scope: the 60 above and S1's 202180.
# Every level, home campus ABQ: GATE 101's low band is 60 attempts at 30%
#   against 60% in their other course (excess -30) and its other students'
#   excess is 10: gap -40, easier.
# Undergraduates of every home campus: GATE 101's other students are 60
#   attempts at 60% against 5% (excess 55): gap -15, inside chance
#   (se = 100 * sqrt(.6*.4/30 + .2*.8/30 + .6*.4/60 + .05*.95/60) = 13.5).
# No seat is a law student, and no graduate student-term is a first term.
# Colleges (`primary_college_code`): every home-campus-ABQ seat (BD01's, G01-G10
# and S1) majors in AS, T01-T10 in EN. So AS's undergraduates are the
# undergraduates of home campus ABQ, and EN's are T01-T10 alone.
bd02 <- local({
  more <- tidyr::crossing(
    term = c(202080L, 202180L, 202280L),
    tibble::tibble(
      seat = c(sprintf("G%02d", 1:10), sprintf("T%02d", 1:10)),
      gpa = rep(c(2.0, 3.2), each = 10),
      student_level = rep(c("GR", "UG"), each = 10),
      student_campus = rep(c("ABQ", "EA"), each = 10),
      gate_dfw = rep(c(FALSE, TRUE), each = 10),
      othr_dfw = rep(c(TRUE, FALSE), each = 10)
    )
  ) %>%
    dplyr::mutate(student_id = paste0("BD02-", seat, "-", term))
  attempts <- dplyr::bind_rows(
    bd01$attempts,
    tibble::tibble(student_id = more$student_id, term = more$term, campus = "ABQ", subject_course = "GATE 101",
                   outcome = ifelse(more$gate_dfw, "dfw", "pass")),
    tibble::tibble(student_id = more$student_id, term = more$term, campus = "ABQ", subject_course = "OTHR 200",
                   outcome = ifelse(more$othr_dfw, "dfw", "pass")),
    tibble::tibble(student_id = "BD02-S1", term = c(202080L, 202180L), campus = "ABQ",
                   subject_course = c("OTHR 200", "SEMR 600"), outcome = "pass")
  )
  student_terms <- dplyr::bind_rows(
    bd01$student_terms %>% dplyr::mutate(enrolled = TRUE, student_level = "UG", student_campus = "ABQ",
                                         primary_college_code = "AS"),
    tibble::tibble(student_id = more$student_id, term = more$term, quality_points = 36, graded_hours = 12,
                   cumulative_quality_points = 36 + 30 * more$gpa, cumulative_graded_hours = 42,
                   timeline_valid = TRUE, enrolled = TRUE,
                   student_level = more$student_level, student_campus = more$student_campus,
                   primary_college_code = ifelse(more$student_campus == "EA", "EN", "AS")),
    tibble::tibble(student_id = "BD02-S1", term = c(202080L, 202180L), quality_points = 36, graded_hours = 12,
                   cumulative_quality_points = c(36, 72), cumulative_graded_hours = c(12, 24),
                   timeline_valid = TRUE, enrolled = TRUE, student_level = c("UG", "GR"), student_campus = "ABQ",
                   primary_college_code = "AS")
  )
  list(attempts = attempts, student_terms = student_terms, applicants = bd01$applicants, edges = bd01$edges)
})

# BD03: five courses the by-band reading has already judged, typed as
# retention_band_course_list()'s input. The widest gap is not the one that
# stands for the most grades, on either list:
#   SML 201  harder, 30 attempts by the lowest band, gap +30: 9 DFW grades.
#   BIG 101  harder, 200 attempts, gap +10: 20 DFW grades.
#   EAS 201  easier, 40 attempts, gap -25: -10.
#   EAS 101  easier, 100 attempts, gap -12: -12.
#   NOD 101  no difference: on neither list.
# By the gap: SML 201 then BIG 101; EAS 201 then EAS 101. By the grades the
# gap stands for, each list would be the other way round.
bd03_courses <- tibble::tribble(
  ~subject_course, ~campus, ~verdict,        ~low_attempts, ~gap_pts,
  "BIG 101",       "ABQ",   "harder",        200L,          10,
  "SML 201",       "ABQ",   "harder",        30L,           30,
  "EAS 101",       "ABQ",   "easier",        100L,          -12,
  "EAS 201",       "ABQ",   "easier",        40L,           -25,
  "NOD 101",       "ABQ",   "no_difference", 50L,           2)

# ── test-course-planning-history.R ──────────────────────────────────────────────

course_history_terms <- course_terms_for(test_students_course_history, test_sections_course_history)
# CM02: a grouping of some of course_history_terms' courses
# (test-census-enrollment.R): SOCI 100 and 101 on one shelf, SOCI 102 on
# another; SOCI 103 and 104 on none.
cm02_course_groups <- tibble::tibble(subject_course = c("SOCI 100", "SOCI 101", "SOCI 102"),
                                     shelf = c("Intro", "Intro", "Methods"))

pending_session_terms <- course_terms_for(test_students_pending_session, test_sections_pending_session)

# Catalog membership is analytical scaffolding over EC-11's recorded histories.
planning_gen_ed <- data.frame(subject_course = c("SOCI 100", "SOCI 101", "SOCI 104"),
  area_label = c("4: Social sciences", "4: Social sciences", "5: Humanities"))

# ── test-course-retention.R ─────────────────────────────────────────────────────

# Coming Back's lines for HIST 1110 on the ABQ campus, lower division, one and
# two terms on, as cr_run_retention builds them. In Spring 2020 the course has
# 21 students, all of HIST's and of ARTS's lower-division ones, and 93 are in
# a lower-division course anywhere.
coming_back_hist_1110 <- local({
  opt <- list(n_terms = 2L, min_n = 1L, campus = "ABQ", level = "lower")
  bench <- function(scope) {
    get_dept_retention_trend(test_students, c(opt, scope), degrees = test_degrees, student_terms = test_student_terms)
  }
  list(
    course = get_retention_trend(test_students, list(course = "HIST 1110", n_terms = 2L, min_n = 1L, campus = "ABQ"),
                                 degrees = test_degrees, student_terms = test_student_terms),
    department = bench(list(dept_code = "HIST")),
    college = bench(list(college = "ARTS")),
    unm = bench(list(institution = TRUE))
  )
})

# ── test-course-similar-students.R ──────────────────────────────────────────────

ss_attempts <- keyed_attempts(test_students_rp, rp01_edges)

ss_attempts2 <- local({
  .ss_row <- function(sid, term_code, outcome_value, instructor = "RP_I1") {
    ss_attempts %>% slice(1L) %>%
      mutate(student_id = sid, term = as.integer(term_code), subject_course = "HIST 101",
             outcome = outcome_value, instructor_id = instructor, instructor_name = instructor)
  }
  bind_rows(
    ss_attempts,
    .ss_row("RP_BACK", 202010, "pass"), .ss_row("RP_FAIL", 202010, "pass", "RP_I3"),
    .ss_row("RP_REP", 202080, "dfw"), .ss_row("RP_BACK", 202080, "pass"), .ss_row("RP_FAIL", 202080, "dfw")
  )
})

# The same attempts with two rows that are not classified attempts, for the
# count of a member's courses in 202010:
#   FAIL's HIST 101 is restated as an ungraded registration (no outcome): FAIL
#     holds a row in the course and is neither its taker nor its non-taker,
#     which leaves BACK the one taker against DROP, GONE, GRAD and REP.
#   BACK's HIST 101 is also listed on a second campus, ungraded, under another
#     instructor (RP_I9), ahead of the graded row: one member-course, whose
#     instructor is the classified attempt's (RP_I1).
ss_attempts_unclassified <- bind_rows(
  ss_attempts2 %>%
    filter(student_id == "RP_BACK", term == 202010L, subject_course == "HIST 101") %>%
    mutate(campus = "EA", outcome = NA_character_, instructor_id = "RP_I9", instructor_name = "RP_I9"),
  ss_attempts2 %>%
    mutate(outcome = if_else(student_id == "RP_FAIL" & term == 202010L & subject_course == "HIST 101",
                             NA_character_, outcome))
)

# ── Course Cohort populations of a known classification ─────────────────────
# get_course_cohort_effect(), get_course_similar_students(),
# build_course_cohort_context() and the Downstream glance scope a population
# by classification. Most rows of RP01, MC02 and RW01 are a student's first
# term on record, which has no classification at its start (ISSUES I92), so
# these tables take each term's as its class list printed it, as a
# continuing student's would read: the cones' counting is tested over them,
# and the rule that reads a start from the term before in ST02
# (test-student-terms.R).
cohort_student_terms_rp <- dplyr::mutate(test_student_terms_rp, student_classification = classification_as_pulled,
                                         classification_source = "previous_term")
cohort_student_terms_mc <- dplyr::mutate(test_student_terms_mc, student_classification = classification_as_pulled,
                                         classification_source = "previous_term")
cohort_student_terms_rw <- dplyr::mutate(test_student_terms_rw, student_classification = classification_as_pulled,
                                         classification_source = "previous_term")
# RW01 with its settled edge moved to Spring 2021, so Fall 2020 returns are
# observable (build_course_cohort_context()'s RW01 tests).
cohort_student_terms_rw_settled <- suppressMessages(build_student_terms(
  cedar_registrations_rw, cedar_programs_rw, sections = cedar_sections,
  edges = list(last_enrolled_complete = 202110L))) %>%
  dplyr::mutate(student_classification = classification_as_pulled, classification_source = "previous_term")

# CB01: Coming Back group by group (test-course-outcomes.R,
# test-course-persistence-plot.R). RP01's HIST 499 students, each with a
# stated start of term; Spring 2020 is every student's first term on the
# table. The stages file lists Senior, then a classification in no stage,
# then Junior, the stage before Senior's.
#
#   student   term         began it as                      result      back
#   RP_GRAD   Spring 2020  Senior                           passed      yes (graduated)
#   RP_BACK   Spring 2020  no earlier term, no arrival      passed      yes
#   RP_DROP   Spring 2020  Junior                           passed      no
#   RP_GONE   Spring 2020  first term, arrived first-time   passed      no
#   RP_REP    Spring 2020  first term, arrived a transfer   passed      yes
#   RP_REP    Fall 2020    Junior                           passed      yes
#   RP_FAIL   Spring 2020  Junior                           failed      yes
#   RP_EDROP  Spring 2020  previous term not graded         early drop  yes
#
# By classification:  First term here passed 2, back 1 (RP_GONE, RP_REP).
#                     Juniors passed 2, back 1 (RP_DROP, RP_REP's Fall 2020);
#                     did not pass 1, back 1. Seniors passed 1, back 1.
#                     Not known passed 1, back 1 (RP_BACK); dropped early 1.
# By first term:      first-time passed 1, back 0; transfer passed 1, back 1.
#                     Continuing passed 3, back 2 (RP_GRAD, RP_DROP, RP_REP's
#                     Fall 2020); did not pass 1, back 1; dropped early 1
#                     (RP_EDROP: an ungraded previous term is still an
#                     earlier term). Not known passed 1, back 1 (RP_BACK).
# By arrival:         first-time passed 1, back 0 (RP_GONE). Transfer passed
#                     2, back 2: RP_REP's Fall 2020 term too, a continuing
#                     term of a student who arrived as a transfer. Not on
#                     record passed 3, back 2 (RP_GRAD, RP_BACK, RP_DROP);
#                     did not pass 1, back 1; dropped early 1.
# Every other student-term is a later term of one of these students, with no
# graded report of the term before it.
cb01 <- local({
  start <- tibble::tribble(
    ~student_id, ~term,   ~student_classification, ~classification_source,
    "RP_GRAD",   202010L, "Senior",                "previous_term",
    "RP_BACK",   202010L, NA_character_,           "no_earlier_term",
    "RP_DROP",   202010L, "Junior",                "previous_term",
    "RP_GONE",   202010L, NA_character_,           "first_term_first_time",
    "RP_REP",    202010L, NA_character_,           "first_term_transfer",
    "RP_REP",    202080L, "Junior",                "previous_term",
    "RP_FAIL",   202010L, "Junior",                "previous_term",
    "RP_EDROP",  202010L, NA_character_,           "previous_term_ungraded")
  student_terms <- test_student_terms_rp %>%
    dplyr::select(-student_classification, -classification_source) %>%
    dplyr::mutate(term = as.integer(term)) %>%
    dplyr::left_join(start, by = c("student_id", "term"), relationship = "one-to-one") %>%
    dplyr::mutate(classification_source = dplyr::coalesce(classification_source, "previous_term_ungraded"))
  # The file's rows are not in stage order: the order is the stage's.
  stages <- tibble::tibble(classification = c("Senior", "Concurrent", "Junior"), stage = c(2L, NA, 1L),
                           stage_label = c("Seniors", NA, "Juniors"))
  list(student_terms = student_terms, stages = stages,
       opt = list(course = "HIST 499", campus = "ABQ", min_n = 1L, split = "classification", stages = stages))
})

ss_student_terms2 <- cohort_student_terms_rp %>%
  mutate(sem_gpa = case_when(
    term == 202080L & student_id == "RP_BACK" ~ 3.0,
    term == 202080L & student_id == "RP_FAIL" ~ 2.0,
    term == 202080L & student_id == "RP_REP" ~ 4.0,
    TRUE ~ sem_gpa
  ))

ss_ids <- unique(test_student_terms_rp$student_id)

ss_app <- tibble::tibble(student_id = ss_ids, high_school_cum_gpa = 3.0)

# The same applicants with ACT scores, for the alike check. HIST 101's two
# takers in 202010 (BACK, FAIL) average 19; its non-takers with a score
# (DROP, GONE, GRAD; REP has none) average 24, variance 8/3.
ss_app_act <- ss_app %>%
  mutate(unm_act_combined_score = c(RP_BACK = 18, RP_DROP = 22, RP_EDROP = 30, RP_FAIL = 20,
                                    RP_GONE = 24, RP_GRAD = 26, RP_REP = NA)[student_id])
# The takers scoring as their non-takers do: 24 each.
ss_app_act_alike <- ss_app_act %>%
  mutate(unm_act_combined_score = if_else(student_id %in% c("RP_BACK", "RP_FAIL"), 24, unm_act_combined_score))

# Pell eligibility and first-generation status for 202010, in the declarations
# table's shape. HIST 101's takers split: BACK is Pell-eligible with GONE (who
# did not return) as the only non-taker like that; FAIL is not, with DROP,
# GRAD and REP. REP has two rows that term, one of them recording nothing.
ss_aid <- tibble::tibble(
  student_id    = c("RP_BACK", "RP_FAIL", "RP_GONE", "RP_DROP", "RP_GRAD", "RP_REP", "RP_REP"),
  term          = 202010L,
  pell_eligible = c(TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, NA),
  first_gen     = c(FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, NA)
)

# The same declarations with a term whose rows disagree and one that records
# nothing: REP's blank Pell row restated as eligible (a yes beside a no is a
# yes), and DROP's only row as blank (no label). First-generation status is
# as it was: REP's no beside a blank is a no.
ss_aid_mixed <- ss_aid %>%
  mutate(pell_eligible = case_when(student_id == "RP_REP" & is.na(pell_eligible) ~ TRUE,
                                   student_id == "RP_DROP" ~ NA,
                                   TRUE ~ pell_eligible))

# Per-term gaps in by_term's shape, four falls (2019-2022) with a spring and a
# summer between: GAP 100's return gap climbs 0, 2, 4, 6 (+2 a year) with
# standard error 0.5; GAP 200's falls 6, 4, 2, 0; GAP 300's zigzags 0, 6, 0, 6
# with standard error 0.1, a line chance alone calls rising and its scatter
# does not. The DFW gap is the return gap's; the GPA gap is NA but in two
# terms, too few for a line. A spring term (202110) sits in each course.
ss_gap_series <- local({
  terms <- c(201980L, 202080L, 202110L, 202160L, 202180L, 202280L)
  course_rows <- function(course, falls, se) {
    gap <- c(falls[1:2], 50, 50, falls[3:4])
    tibble::tibble(course = course, term = terms,
                   return_gap = gap, return_gap_se = se,
                   other_dfw_gap = gap, other_dfw_gap_se = se,
                   next_gpa_gap = c(0.1, 0.2, NA, NA, NA, NA), next_gpa_gap_se = 0.05)
  }
  bind_rows(course_rows("GAP 100", c(0, 2, 4, 6), 0.5),
            course_rows("GAP 200", c(6, 4, 2, 0), 0.5),
            course_rows("GAP 300", c(0, 6, 0, 6), 0.1))
})

# ── test-courses.R ──────────────────────────────────────────────────────────────

demo_files <- read_institution_mappings(cedar_institution_dir(cedar_base_dir, "demo"))

# The demo institution's files, whichever institution load_funcs() read.
demo_dims <- build_cedar_dims(demo_files)

# RN01's course dimension, read with the demo file as rn01_course_tables is:
# the titles course_picker_choices() names each course by.
rn01_courses <- suppressMessages(build_cedar_courses(test_sections_rn, test_students_rn, demo_dims))$courses

# ── test-credit-hours-outside-colors.R ──────────────────────────────────────────

# Home major codes the way Dept Trends resolves them (set_payload's prog_codes).
hist_major_codes <- names(major_to_dept)[!is.na(major_to_dept) & major_to_dept == "HIST"]

# test_student_terms names no primary major (built without programs), so the
# raw fixture cannot tell a home major from an outside one. Stamp one on the
# student-term table: HIST students sorted by id, first half "HIST-BA" (home),
# second half "BIOL-BS" (outside). Local scaffolding for this contract; the
# shared tables stay unchanged.
ch_student_terms_with_majors <- local({
  st  <- test_student_terms
  ids <- sort(unique(test_students$student_id[test_students$department == "HIST"]))
  home_ids <- ids[seq_len(ceiling(length(ids) / 2))]
  st$primary_major_code <- dplyr::case_when(
    st$student_id %in% home_ids ~ "HIST-BA",
    st$student_id %in% ids      ~ "BIOL-BS",
    TRUE                        ~ st$primary_major_code
  )
  st
})

# ── test-credit-timeline.R ──────────────────────────────────────────────────────

ct_population <- tibble::tibble(student_id = c("CT_A", "CT_C"), population_label = "ct")

# CT_A takes one course per term across their four terms.
ct_students <- tibble::tibble(
  student_id = rep("CT_A", 4),
  term = c(202080L, 202110L, 202180L, 202210L),
  subject_course = "CTMP 101",
  course_title = "Test Course",
  student_classification = "Freshman",
  registration_status_code = "RE",
  campus = "ABQ"
)

# ── test-crosslist-split.R ──────────────────────────────────────────────────────

# Derived view used throughout — mirrors how production code sees XL sections
xl_sections <- test_sections %>% filter(!is.na(crosslist_group))

# ── test-data-anomalies.R ───────────────────────────────────────────────────────

# DA01 (local): three programs over 2024-2026, each with 50 majors a term.
#   SEL   50 undergrad majors,  5 grads/yr  -> ratio 10.0, flagged
#   NORM  50 undergrad majors, 25 grads/yr  -> ratio  2.0, not flagged
#   GRAD  45 GRADUATE + 5 undergrad majors, 5 baccalaureate grads/yr
#         -> ratio 1.0 when levels are paired; 10.0 if they are not.
anomaly_ratio_programs <- local({
  terms <- c(202480L, 202580L, 202680L)
  build <- function(code, n, level) {
    tidyr::expand_grid(term = terms, i = seq_len(n)) %>%
      dplyr::transmute(
        student_id = paste0(code, "-", level, "-", i), term, major_code = code,
        program_name = code, is_pre_major = FALSE, program_type = "Major",
        student_level = level
      )
  }
  dplyr::bind_rows(
    build("SEL", 50L, "Undergraduate"),
    build("NORM", 50L, "Undergraduate"),
    build("GRAD", 45L, "Graduate"),
    build("GRAD", 5L, "Undergraduate")
  )
})

anomaly_ratio_degrees <- local({
  terms <- c(202410L, 202510L, 202610L)
  build <- function(code, n) {
    tidyr::expand_grid(term = terms, i = seq_len(n)) %>%
      dplyr::transmute(
        student_id = paste0(code, "-grad-", term, "-", i), term, major_code = code,
        award_category = "Baccalaureate Degree"
      )
  }
  dplyr::bind_rows(build("SEL", 5L), build("NORM", 25L), build("GRAD", 5L))
})

# Scaffolding: mapping files for the designed fixture's synthetic institution,
# with one deliberate gap of each kind. BIOL has no subject row; section college
# AS and Translated College EDU name no college; ENGL-BA and FSEC-BS have no
# program row; PSYC has no home college. POLS-BA and BUSA-BBA are mapped to a
# college Banner's Translated College disagrees with -- BUSA-BBA's pre-major
# rows are the expected kind of difference, its others need review.
audit_files <- local({
  prog <- function(code, unit, pre = "FALSE") data.frame(
    program_code = code, in_college = "", program_name = code, unit_code = unit,
    college_code = "", is_pre_major = pre, leads_to = "", accelerated_online = "FALSE", basis = "decided",
    status = "confirmed", evidence = "", notes = "")
  list(
    colleges = data.frame(college_code = c("ARTS", "SOSC", "STEM", "NURS", "BUS"),
                          college_name = c("Arts", "Social Science", "STEM", "Nursing", "Business"),
                          source_names = ""),
    units = data.frame(unit_code = c("ANTH", "HIST", "MATH", "NURS", "BUSN", "PSYC"),
                       unit_name = "", college_code = c("SOSC", "ARTS", "STEM", "NURS", "BUS", ""),
                       kind = "department", notes = ""),
    subjects = data.frame(subject_code = c("ANTH", "HIST", "MATH", "NURS"),
                          in_college = c("SOSC", "ARTS", "STEM", "NURS"), in_level = "",
                          college_code = "",
                          unit_code = c("ANTH", "HIST", "MATH", "NURS"),
                          status = "confirmed", evidence = "", notes = ""),
    programs = rbind(
      prog(c("ANTH-BA", "ANTH"), "ANTH"), prog(c("HIST-BA", "HIST-MA", "HIST"), "HIST"),
      prog(c("MATH-BS", "BIOL-BS", "MATH"), "MATH"), prog("NURS-BS", "NURS"),
      prog(c("POLS-BA", "PSYC-MIN"), "HIST"),
      prog("BUSA-BBA", "MATH"), prog(c("ACCT-BBA", "BUAN-BBA", "BUMG-BBA", "FINC-BBA"), "BUSN")),
    settings = data.frame(setting = c("mapping_files_url", "source_files_url"),
                          value = c("https://github.com/org/repo/blob/main/institution/x",
                                    "https://github.com/org/repo/blob/main"))
  )
})

# ── test-data-edges.R ───────────────────────────────────────────────────────────

edge_students <- local({
  mk <- function(term, n, graded) tibble::tibble(
    term = rep(as.integer(term), n),
    final_grade = c(rep("A", graded), rep(NA_character_, n - graded))
  )
  dplyr::bind_rows(
    mk(202480, 100, 91),   # finished, graded
    mk(202580, 100, 91),   # finished, graded
    mk(202610, 100, 7),    # finished, grades still landing
    mk(202660, 100, 0),    # registration only
    mk(202680, 100, 0)     # registration only, partial
  )
})

edge_degrees <- tibble::tibble(
  term = c(202480L, 202580L, 202610L),
  graduation_status = c("Awarded", "Awarded", "Pending")
)

edge_settled_students <- local({
  # Undated status rows: these terms have no registration opening day.
  mk <- function(term, n, graded, pull) tibble::tibble(
    term = rep(as.integer(term), n),
    student_id = sprintf("ES-%d-%03d", as.integer(term), seq_len(n)),
    registration_status_code = "RE",
    registration_date = as.Date(NA),
    final_grade = c(rep("A", graded), rep(NA_character_, n - graded)),
    as_of_date = as.Date(pull)
  )
  dplyr::bind_rows(
    mk(202580, 100, 91, "2026-03-07"),   # Fall 2025, pulled long after it began
    mk(202610, 100,  7, "2026-04-20"),   # Spring 2026, began Jan, pulled April
    mk(202660, 100,  0, "2026-04-27"),   # Summer 2026, pulled BEFORE it begins
    mk(202680,  70,  0, "2026-06-18")    # Fall 2026, pulled BEFORE it begins
  )
})

# ── test-data-integrity.R ───────────────────────────────────────────────────────

ids_tables <- list(
  ids_clean   = test_ids_clean,
  ids_split   = test_ids_split,
  ids_partial = test_ids_partial,
  ids_orphan  = test_ids_orphan,
  ids_ahead   = test_ids_ahead
)

# ── test-declaration-context.R ──────────────────────────────────────────────────

decl_hist_ids <- unique(test_programs$student_id[test_programs$dept_code == "HIST"])

decl_hist_population <- tibble::tibble(
  student_id       = decl_hist_ids,
  population_label = "HIST",
  first_unm_term   = 202010L
)

# ── test-degree-explorer.R ──────────────────────────────────────────────────────

# Public-source ingestion uses an authored catalog fixture, just like the demo
# CSVs setup.R reads. It models nested alternatives/bundles, a prose condition, an
# unlabeled minor, an excluded graduate credential, and cyclic course links.
scan_fixture <- read_source_json(file.path(cedar_institution_dir(cedar_base_dir, "demo"), "catalog-source-fixture.json"))

scan_config <- local({
  dir <- cedar_institution_dir(cedar_base_dir, "demo")
  list(source = as.list(read_institution_file("catalog_scan_sources", dir)[1, ]),
    credentials = read_institution_file("catalog_scan_credentials", dir),
    fields = read_institution_file("catalog_scan_fields", dir))
})

# ── test-degree-compiler.R ─────────────────────────────────────────────────────

# The designed Biology B.S. interpretation the degree compiler reads: every rule
# the demo catalog fixture states for the program and its concentration, cited
# to its source block (ids are content hashes of institution/demo/
# catalog-source-fixture.json). BIOL 200 against the lab pair is left
# unresolved, as a reader would.
compiler_biology_proposal <- local({
  compiler_rule <- function(id, parent, kind, label, block, quote, entity = "programs:biology", phase = "degree",
                            minimum = NULL, unit = "none", value = "", refs = list(), comparison = "none") {
    list(id = id, parent_id = parent, entity_id = entity, phase = phase, kind = kind, label = label,
         minimum = minimum, maximum = NULL, unit = unit, comparison = comparison, value = value, minimum_grade = "",
         course_refs = refs, program_ref = "", timing = "not_applicable",
         citations = list(list(block_id = block, quote = quote)))
  }
  compiler_cover <- function(block, disposition, nodes = character(), why = "Designed interpretation")
    list(block_id = block, disposition = disposition, node_ids = as.list(nodes), explanation = why)
  list(schema_version = "1.0.0", questions = list(),
    nodes = list(
      compiler_rule("major", "", "all", "Complete the Biology major", "b-7dcbcb97cd7ee63e0e5368a9", "Complete all of the following"),
      compiler_rule("start", "major", "choose_n", "Biology I with its lab, or Combined Biology", "b-d393fa921001d2c885dde016",
                    "Complete at least 1 of the following", minimum = 1, unit = "courses", comparison = "at_least"),
      compiler_rule("pair", "start", "all", "Biology I and its lab", "b-944c096cfb5151e26839fa49", "Complete the following"),
      compiler_rule("bio1", "pair", "course", "BIOL2110 - Biology I (3)", "b-f22d0c38b4ae90977f7c5b99", "BIOL2110 - Biology I (3)", refs = list("courses:course-one")),
      compiler_rule("lab", "pair", "course", "BIOL2110L - Biology I Lab (1)", "b-9e466020241662f635910b1d", "BIOL2110L - Biology I Lab (1)", refs = list("courses:course-lab")),
      compiler_rule("combined", "start", "course", "BIOL200 - Combined Biology (4)", "b-12cf2b1d2a007e540e5f8c49", "BIOL200 - Combined Biology (4)", refs = list("courses:course-two")),
      compiler_rule("combined-scope", "start", "unresolved", "Does Combined Biology replace both Biology I and its lab?",
                    "b-12cf2b1d2a007e540e5f8c49", "Combined Biology (4)", value = "The list offers BIOL200 beside the pair without saying it covers the lab"),
      compiler_rule("admit-upper", "", "course_pool", "At least two upper-level courses", "b-c83ed948337af5e15eada1e2",
                    "At least two upper-level courses", phase = "admission", minimum = 2, unit = "courses", value = "upper-level courses", comparison = "at_least"),
      compiler_rule("admit-permission", "", "permission", "Department permission", "b-c83ed948337af5e15eada1e2",
                    "department permission", phase = "admission", value = "department permission"),
      compiler_rule("degree-total", "", "credits", "At least 120 degree credits", "b-70866de17388f7d2b5a24491", "120",
                    minimum = 120, unit = "credits", comparison = "at_least"),
      compiler_rule("cellular", "", "all", "Cellular Biology concentration", "b-d0c4bcb6e7a2da072eaa9347", "Complete the following", entity = "specializations:cellular"),
      compiler_rule("cellular-combined", "cellular", "course", "BIOL200 - Combined Biology (4)", "b-5bd56eb0159be765a0e60837",
                    "BIOL200 - Combined Biology (4)", entity = "specializations:cellular", refs = list("courses:course-two"))),
    coverage = list(
      compiler_cover("b-7dcbcb97cd7ee63e0e5368a9", "requirements", "major"),
      compiler_cover("b-d393fa921001d2c885dde016", "requirements", "start"),
      compiler_cover("b-944c096cfb5151e26839fa49", "requirements", "pair"),
      compiler_cover("b-f22d0c38b4ae90977f7c5b99", "requirements", "bio1"),
      compiler_cover("b-9e466020241662f635910b1d", "requirements", "lab"),
      compiler_cover("b-12cf2b1d2a007e540e5f8c49", "unresolved", c("combined", "combined-scope")),
      compiler_cover("b-c83ed948337af5e15eada1e2", "requirements", c("admit-upper", "admit-permission")),
      compiler_cover("b-5450e022abf0d057ec85a9ce", "information"),
      compiler_cover("b-f5c805f0f7ad0f3f03b55b63", "information"),
      compiler_cover("b-cd9154d612042d822e5c8bc2", "information"),
      compiler_cover("b-f94d4b00cf84a04d3bcca5d1", "information"),
      compiler_cover("b-70866de17388f7d2b5a24491", "requirements", "degree-total"),
      compiler_cover("b-d0c4bcb6e7a2da072eaa9347", "requirements", "cellular"),
      compiler_cover("b-5bd56eb0159be765a0e60837", "requirements", "cellular-combined"),
      compiler_cover("b-5d7913605fd3394402fa1faf", "information")))
})

# The draft board's catalog entry: the designed Biology program, under its own
# id so it never collides with the authored demo board.
compiler_biology_catalog_row <- data.frame(catalog_id = "demo-biology-draft", program_name = "Biology",
  degree_label = "Biology B.S. (draft)", degree_code = "BS", program_codes = "BS-BIOL-AS", catalog_year = "2026-2027",
  source_url = "https://catalog.example.invalid/#/programs/biology", retrieved_on = "2026-10-17", coverage = "excerpt",
  notes = "Draft compiled from the designed reading")

# The math routes of a program with no math course of its own, as
# degree_general_math_routes() reads them from the demo boards (History B.A.):
# each start's preparation only, so a student at intermediate algebra takes
# MATH 1215 and every other start has nothing before the Gen Ed math card.
compiler_general_math_routes <- data.frame(catalog_id = "demo-history-ba-2026",
  start_id = c("calculus", "precalculus", "algebra", "intermediate"),
  label = c("Calculus-ready", "Pre-calculus-ready",
            "College-algebra-ready", "Start with Intermediate Algebra (MATH 1215)"),
  node_ids = c("", "", "", "math1215"))

# A reading that names no Gen Ed or remainder pools
# (degree_reading_gen_ed_pools() of a reading without gen_ed_pools).
compiler_no_gen_ed_pools <- data.frame(rule_id = character(), area = character(), credits = numeric())

# ── test-degree-drafts.R, test-degree-explorer.R ──────────────────────────────

# The page's board status (publish_degree_drafts()$status) for the demo
# institution's two boards: Biology compiled from its catalog reading and not
# yet signed off, History authored by hand.
degree_board_status_demo <- data.frame(catalog_id = c("demo-biology-bs-2026", "demo-history-ba-2026"),
  source = c("compiled", "authored"), review = c("draft", NA), note = c("Its catalog reading is not signed off in Catalog Issues.", ""))

# ── test-catalog-questions.R ──────────────────────────────────────────────────

# degree_reading_questions.csv as the compile script writes it, for two
# designed programs (read_degree_drafts()$questions), every item from a latest
# reading (still_open):
#   Biology B.S.  rule:combined-scope  wording that reads two ways; no status row: open
#                 question:1           not sorted (its passage runs past 300
#                                      characters, so the document cuts it)
#   History B.A.  passage:b-hist-pool  wording that reads two ways; the map plans
#                                      it one way (on_map): CEDAR's guess; no board
# Kinds: every 3, wording 2, not sorted 1. For CEDAR, with no status row: open 2, CEDAR's guess 1.
# Programs alphabetical: Bachelor of Arts in History, then Bachelor of Science in Biology.
catalog_questions_designed <- data.frame(
  reading = c(rep("catalog_interpretations/2026-2027/biology.v1.json", 2), "catalog_interpretations/2026-2027/history.v1.json"),
  reading_file_sha256 = c(rep(strrep("a", 64), 2), strrep("b", 64)),
  program_id = c("biology", "biology", "history"),
  program_title = c("Bachelor of Science in Biology", "Bachelor of Science in Biology", "Bachelor of Arts in History"),
  catalog_url = c(rep("https://catalog.example.invalid/#/programs/biology", 2), "https://catalog.example.invalid/#/programs/history"),
  catalog_id = c("demo-biology-draft", "demo-biology-draft", ""),
  item = c("rule:combined-scope", "question:1", "passage:b-hist-pool"),
  kind = c("rule", "question", "passage"),
  label = c("Does Combined Biology replace both Biology I and its lab?", "Interpretation question", "Unresolved source treatment"),
  question = c("The list offers BIOL200 beside the pair without saying it covers the lab.",
               "Is department permission required for admission, or only advised?",
               "The credit wording restates the elective requirement; read as the elective pool."),
  block_id = c("b-12cf2b1d2a007e540e5f8c49", "b-c83ed948337af5e15eada1e2", "b-hist-pool"),
  section = c("Program requirements", "Admission", "Major requirements"),
  passage = c("BIOL200 - Combined Biology (4)",
              paste("Admission to the major requires at least two upper-level courses and department permission.",
                    "Students should meet with an advisor before applying, and the department reviews each application",
                    "in the term after it is received. Students who are not admitted may apply again the following term",
                    "after completing additional coursework; the department may ask for an interview."),
              "Earned at least 12 credits from HIST 300 - 499."),
  # Each item leads its own issue; the unsorted question has no write-up.
  issue = c("rule:combined-scope", "question:1", "passage:b-hist-pool"),
  headline = c("Does Combined Biology replace both Biology I and its lab?", "", "The credit line may restate the elective pool"),
  problem = c("wording", "", "wording"),
  why = c("A student can't tell whether one course or two meets the requirement.", "",
          "Read as a rule of its own, it would ask for 12 more upper-division credits."),
  on_map = c("", "", "The map plans 12 elective credits."),
  still_open = TRUE)

# The catalog's words behind each issue in catalog_questions_designed, and the
# page each is on, as the compile script writes them (degree_reading_quote_rows()):
#   rows 1-3  the rule's cited quote, and the whole passage of the question and
#             of the passage item, each on its program's page
#   row 4     the rule's second quote, from Biology's Cellular Biology
#             concentration: on the concentration's own address
#   row 5     History's Minimum Major Hours, a record field left empty: the
#             page shows no such heading
catalog_quotes_designed <- data.frame(program_id = c("biology", "biology", "history", "biology", "history"),
  reading = catalog_questions_designed$reading[c(1:3, 1, 3)], issue = catalog_questions_designed$issue[c(1:3, 1, 3)],
  block_id = c(catalog_questions_designed$block_id, "b-5bd56eb0159be765a0e60837", "b-hist-hours"),
  section = c(catalog_questions_designed$section, "Cellular Biology \u00b7 Concentration Requirements", "Minimum Major Hours"),
  quote = c("Combined Biology (4)", catalog_questions_designed$passage[2:3], "BIOL200 - Combined Biology (4)", ""),
  quote_kind = c(rep("passage", 4), "field"),
  catalog_url = c(catalog_questions_designed$catalog_url, "https://catalog.example.invalid/#/programs/biology/cellular",
                  "https://catalog.example.invalid/#/programs/history"))

# The designed reading's one rule (Combined Biology against the pair), written
# up in its triage as an issue in the catalog (degree_reading_triage()).
catalog_triage_entry_designed <- list(item = "rule:combined-scope",
  headline = "Does Combined Biology replace both Biology I and its lab?", problem = "wording",
  why = "A student can't tell whether one course or two meets the requirement.")

# Where each of catalog_questions_designed's issues stands, as the status table
# beside the readings holds it (read_catalog_issue_status()):
#   Biology question:1  not an issue: the passage is clear; off the list
#   History passage     clarified in the catalog, no CEDAR status: still CEDAR's guess
#   Biology rule        no row: open for CEDAR, unclear in the catalog
catalog_issue_status_designed <- data.frame(program_id = c("biology", "history"),
  reading = catalog_questions_designed$reading[2:3], issue = c("question:1", "passage:b-hist-pool"),
  cedar_status = c("not_an_issue", ""),
  cedar_note = c("The passage is clear: permission is required, and the rest is advice about applying.", ""),
  catalog_status = c("", "clarified"),
  catalog_note = c("", "The 2027-2028 catalog calls the credit line the elective pool."),
  decided = c("2026-12-05", "2026-12-06"))

# One degree total the catalog states two ways, as the compile script adds it
# from the catalog scan (catalog_total_conflict_questions(), before
# carry_catalog_issues() marks it still open): it names no reading, so no
# reading file can make it stale (test-degree-drafts.R).
catalog_total_question_designed <- data.frame(reading = "", reading_file_sha256 = "", program_id = "biology",
  program_title = "Bachelor of Science in Biology", catalog_url = "https://catalog.example.invalid/#/programs/biology",
  catalog_id = "", item = "total", kind = "total", label = "Degree total",
  question = "The catalog gives this degree two totals. Which is right?", block_id = "", section = "Total credits",
  passage = "Degree Hours field: 120; Grand Total Credits: 130", issue = "total",
  headline = "The catalog gives this degree two totals", problem = "numbers",
  why = "Students can't tell how many credits the degree takes.", on_map = "")

# The analysis's record for that program, as records.jsonl holds it: its
# Degree Hours field, and a Requirements section that prints its grand total
# with spaces around the dash, as the page does.
catalog_total_records_designed <- list(
  list(kind = "programs", pid = "biology", degree_hours = "120",
       sections = list(list(label = "Program Description", text = "Students study living things."),
                       list(label = "Requirements", text = "Complete all of the following BIOL200 - Combined Biology (4) Grand Total Credits: 128 - 130"))),
  list(kind = "programs", pid = "history", degree_hours = "120", sections = list()))

# The catalog's words behind that total, as catalog_total_conflict_quotes()
# finds them in the record: the field under its heading, and the section's
# line in its own words.
catalog_total_quotes_designed <- data.frame(program_id = "biology", section = c("Degree Hours", "Requirements"),
  quote = c("120", "Grand Total Credits: 128 - 130"), quote_kind = c("field", "passage"), catalog_url = "https://catalog.example.invalid/#/programs/biology")

# ── test-enrollment-projection-scenario.R, test-projection-inputs.R, ─────────────
# ── test-projection-model.R, test-projection-view.R ─────────────────────────────

# One prepared history row, as prepare_enrollment_projection_inputs() shapes
# it: a Fall of TEST 101 in the pooled market, complete on the first day, with
# 100 in every count column. projection_test_history() stamps a test's own
# series on it.
projection_history_row <- tibble::tibble(
  market_id = "abq_ea_course_market",
  college = "AS",
  subject_course = "TEST 101",
  term = 202380L,
  term_type = "fall",
  registered = 100,
  dr_early = 0,
  dr_late = 0,
  classlist_total = 100,
  first_day_enrl = 100,
  first_day_basis = "complete",
  first_day_started_enrl = 100,
  census_enrl = 100
)

# One prepared scope row: TEST 101, forced into scope, targeting Fall 2024.
projection_test_row <- tibble::tibble(
  market_id = "abq_ea_course_market",
  college = "AS",
  department = "TEST",
  subject_course = "TEST 101",
  term_type = "fall",
  target_term = 202480L,
  scheduled_sections = 4L,
  scheduled_capacity = 140,
  target_classlist_total_to_date = 135,
  target_registered_now = 130,
  target_early_drops_to_date = 5,
  target_late_drops_to_date = 0,
  target_other_status_to_date = 0,
  target_registration_observed = TRUE,
  target_available_seats = 10,
  target_classlist_fill = 135 / 140,
  target_active_fill = 130 / 140,
  target_capacity_reached = FALSE,
  n_delivery_components = 2L,
  n_campuses = 2L,
  target_schedule_available = TRUE,
  recent_high_fill_terms = 2L,
  recent_capacity_terms = 3L,
  is_forced = TRUE,
  pressure_capacity_shortfall = FALSE,
  pressure_chronic_fill = TRUE,
  pressure_growth = FALSE,
  included = TRUE,
  inclusion_reason = "Test scope"
)

# One aftcast row for one method, as backtest_course_projection_methods()
# shapes it before capacity censoring: seasonal_last projecting 100 against an
# actual 100 in twice the seats. projection_policy_backtests() stamps a test's
# method and series on it.
projection_backtest_row <- tibble::tibble(
  market_id = "abq_ea_course_market", college = "AS",
  subject_course = "TEST 101", term_type = "fall",
  target_term = 202080L, target_term_label = "Fall 2020",
  method_id = "seasonal_last",
  method_label = unname(CEDAR_ENROLLMENT_PROJECTION_METHODS[["seasonal_last"]]),
  method_role = unname(CEDAR_ENROLLMENT_PROJECTION_METHOD_ROLES[["seasonal_last"]]),
  applicable = TRUE, applicability_reason = "test",
  projected_classlist_total = 100,
  first_day_retention_rate = 1, projected_first_day_equivalent = 100,
  actual_classlist_total = 100, actual_first_day = 100,
  actual_census = 100, actual_final_enrollment = 100,
  scheduled_capacity = 200
)

# Four published past forecasts and one the rule did not publish, for the
# pressure bump's record: each projected 100. Registered 110 and 105 where the
# course was near full the year before, 100 where it was not, 95 where the
# year before's first day is unknown; the unpublished row is never read.
# Total 400 forecast against 410 registered. With 5% on the two near-full
# rows: 410 against 410, misses 5 + 0 + 0 + 5 = 10 where the forecast's were 20.
projection_bump_record_backtests <- tibble::tibble(
  subject_course = paste("TEST", 101:105),
  policy_selected = c(TRUE, TRUE, TRUE, TRUE, FALSE),
  projected_classlist_total = 100,
  actual_classlist_total = c(110, 105, 100, 95, 300),
  fold_prior_near_full = c(TRUE, TRUE, FALSE, NA, TRUE)
)

# Six summarised aftcasts of seasonal_last for TEST 101, Falls 2018 to 2023:
# 110 projected against 100 actual every year, never capacity constrained.
projection_summary_backtests <- local({
  projected <- rep(110, 6)
  actual <- rep(100, 6)
  error <- projected - actual
  tibble::tibble(
    market_id = "abq_ea_course_market", college = "AS", department = "TEST",
    subject_course = "TEST 101", term_type = "fall",
    target_term = seq(201880L, by = 100L, length.out = 6),
    method_id = "seasonal_last",
    method_label = unname(CEDAR_ENROLLMENT_PROJECTION_METHODS[["seasonal_last"]]),
    method_role = "observed_enrollment", applicable = TRUE,
    projected_classlist_total = projected, actual_classlist_total = actual,
    first_day_retention_rate = 1,
    projected_first_day_equivalent = projected, actual_first_day = actual,
    actual_census = actual,
    scheduled_capacity = 2 * actual, capacity_fill = 0.5,
    capacity_usable = TRUE, capacity_reached = FALSE,
    error = error, abs_error = abs(error),
    capacity_censored_abs_error = abs(error),
    pct_error = error / actual, abs_pct_error = abs(error / actual)
  )
})

# EC-11's SOCI 100 at Fall 2020 is taught on two campuses: ABQ in a full-term
# and a first-half session (107 + 28 on the first day, 200 seats) and EA
# (58 of 100). Pooled, the market reads 193 of 300; each campus keeps its own.
campus_history_scaffold <- tibble::tibble(
  market_id = "abq_ea_course_market", subject_course = "SOCI 100",
  projection_target_term = 202180L, history_term = 202080L,
  recency_rank = 1L
)

# The spine / floor / delta model: one designed scenario, TEST 201, read by the
# floor, delta and regime tests.
#   Springs 2022 and 2023 enrolled 20 and 24 (the spine for Spring 2024 is 24).
#   Falls 2021 to 2023 enrolled 8, 8, 12 in the course itself.
#   FEED 1 enrolled 10, 10, 20 students in those Falls; half of each Fall's
#   FEED 1 students took TEST 201 the following Spring, and a quarter of each
#   Fall's TEST 201 students took it again.
# Three readings of it:
#   $base                    30 seats in Spring 2023, nobody waiting.
#   $sequence                SEQ 1 added as the course taken just before: 8, 8
#                            and 4 students in those Falls, half of each of the
#                            first two taking TEST 201 the next Spring. Two of
#                            Fall 2023's four also took FEED 1.
#   $capacity_22_waitlist_3  22 seats in Spring 2023 and three students waiting.
spine_scenarios <- local({
  scenario <- function(spring_capacity = 30, waitlisted = 0L, sequence = FALSE) {
    springs <- projection_test_history(
      c(20, 24), terms = c(202210L, 202310L), course = "TEST 201"
    ) %>% dplyr::mutate(term_type = "spring")
    falls <- projection_test_history(
      c(8, 8, 12), terms = c(202180L, 202280L, 202380L), course = "TEST 201"
    )
    ids <- function(prefix, n) paste0(prefix, seq_len(n))
    roster <- function(term, course, students) {
      tibble::tibble(student_id = students, term = term, subject_course = course)
    }
    # BIG 1 is the market's large course: 100 students each Fall, of whom two
    # take TEST 201 next Spring. By count it out-feeds FEED 1 over the two pairs
    # (4 transitions against FEED 1's 10 would both have passed the old
    # threshold of 3); by lift it is nothing like a prerequisite (0.02 against
    # the market's 0.064, lift 0.3), where FEED 1's half is lift 7.9.
    enrollments <- dplyr::bind_rows(
      roster(202180L, "FEED 1", ids("f", 10)), roster(202180L, "TEST 201", ids("r", 4)),
      roster(202180L, "BIG 1", ids("b", 100)),
      roster(202210L, "TEST 201", c(ids("f", 5), "r1", ids("x", 12), "b1", "b2")),
      roster(202280L, "FEED 1", ids("g", 10)), roster(202280L, "TEST 201", ids("s", 4)),
      roster(202280L, "BIG 1", ids("c", 100)),
      roster(202310L, "TEST 201", c(ids("g", 5), "s1", ids("y", 16), "c1", "c2")),
      roster(202380L, "FEED 1", ids("h", 20)), roster(202380L, "TEST 201", ids("t", 12)),
      roster(202380L, "BIG 1", ids("d", 100)),
      if (sequence) dplyr::bind_rows(
        roster(202180L, "SEQ 1", ids("q", 8)), roster(202210L, "TEST 201", ids("q", 4)),
        roster(202280L, "SEQ 1", ids("p", 8)), roster(202310L, "TEST 201", ids("p", 4)),
        roster(202380L, "SEQ 1", ids("u", 4)), roster(202380L, "FEED 1", ids("u", 2))
      )
    )
    sections <- tibble::tibble(
      market_id = "abq_ea_course_market", college = "AS", department = "TEST",
      course_title = "Test Course", subject_course = "TEST 201",
      term = c(202210L, 202310L), term_type = "spring",
      scheduled_sections = 1L, scheduled_enrl = c(20, 24),
      scheduled_capacity = c(30, spring_capacity), n_delivery_components = 1L,
      n_campuses = 1L, capacity_per_section = c(30, spring_capacity)
    )
    waitlists <- tibble::tibble(
      market_id = "abq_ea_course_market", subject_course = "TEST 201",
      term = 202310L, waitlisted = as.integer(waitlisted)
    )
    list(
      enrollment_history = springs,
      preceding_term_history = dplyr::bind_rows(springs, falls),
      section_history = sections,
      waitlist_history = waitlists,
      students = list(
        course_enrollments = enrollments,
        target_students = enrollments %>% dplyr::filter(subject_course == "TEST 201"),
        student_terms = tibble::tibble(
          student_id = character(), term = integer(), major_code = character(),
          student_classification = character()
        )
      ),
      row = projection_test_row %>%
        dplyr::mutate(subject_course = "TEST 201", term_type = "spring", target_term = 202410L)
    )
  }
  list(
    base = scenario(),
    sequence = scenario(sequence = TRUE),
    capacity_22_waitlist_3 = scenario(spring_capacity = 22, waitlisted = 3L)
  )
})

# 40 students in the baseline roster, 10 of them Nursing: a 25% share. Every
# expected value in the scenario tests is derived from these two numbers and
# the published projection, so a changed expectation means the arithmetic moved.
scenario_test_composition <- tibble::tibble(
  market_id = "abq_course_market",
  subject_course = "MATH 1215Z",
  baseline_term = 202010L,
  major_code = c("NURS", "BIOL"),
  student_classification = "Sophomore",
  n_students = c(10L, 30L)
)

empty_projection_test_waitlists <- tibble::tibble(
  market_id = character(), subject_course = character(), term = integer(),
  waitlisted = integer()
)

empty_projection_test_components <- tibble::tibble(
  market_id = character(), campus = character(), college = character(),
  department = character(), subject_course = character(),
  part_term = character(), target_term = integer(),
  target_term_label = character(), scheduled_sections = integer(),
  scheduled_enrl = numeric(), scheduled_capacity = numeric(),
  capacity_share = numeric(), prior_comparable_term = integer(),
  prior_census_enrl = numeric(), prior_scheduled_capacity = numeric(),
  prior_census_fill = numeric()
)

# No delivery campus rows: these inputs test the pooled market alone.
empty_projection_test_delivery_sections <- tibble::tibble(
  campus = character(), college = character(), subject_course = character(),
  part_term = character(), term = integer(), scheduled_sections = integer(),
  scheduled_capacity = numeric()
)

empty_projection_test_delivery_first_day <- tibble::tibble(
  campus = character(), term = integer(), subject_course = character(),
  first_day_enrl = numeric(), first_day_basis = character()
)

# ── test-gen-ed-grads.R ─────────────────────────────────────────────────────────

# GG_IN1 and GG_IN2 both take a GG-taught gen ed course; GG_IN3 still takes none.
# Uses HIST 1160's slot in area 5 via a GG-owned section of a real catalog course
# so gen_ed_course_lookup() still matches it.
gg_students_own <- dplyr::bind_rows(
  cedar_registrations_gg,
  .gg_row("GG_IN1", 202110, "PHIL 1115", "LING"),
  .gg_row("GG_IN2", 202110, "PHIL 1115", "LING")
)

gg_credits_own <- dplyr::bind_rows(
  cedar_student_terms_gg,
  tibble::tibble(student_id = "GG_IN2", term = 202110L,
                 completed_unm_credits = 3,
                 cumulative_completed_unm_credits = 3,
                 timeline_valid = TRUE,
                 student_classification = "Freshman", enrolled = TRUE)
)

# ── test-gpa-timeline.R ─────────────────────────────────────────────────────────

# GP_S1 — three terms, all graded, whole record inside the window.
# GP_S2 — starts in the first term of the data, so left-truncated.
# GP_S9 — one term with an A beside W, CR and I: points for the A only.
# GP_S8 — a W only: no graded hours, no timeline row.
# Rows through the ST01 constructor (3 credits each, registered, ABQ).
gpa_students <- dplyr::bind_rows(
  .st_row("GP_S1", 202080L, "AAA 101", "RE", "A"),
  .st_row("GP_S1", 202080L, "BBB 101", "RE", "B"),
  .st_row("GP_S1", 202110L, "CCC 101", "RE", "C"),
  .st_row("GP_S1", 202180L, "DDD 101", "RE", "A"),
  .st_row("GP_S2", 202010L, "EEE 101", "RE", "B"),
  .st_row("GP_S2", 202110L, "FFF 101", "RE", "A"),
  .st_row("GP_S9", 202080L, "GGG 101", "RE", "A"),
  .st_row("GP_S9", 202080L, "HHH 101", "RE", "W"),
  .st_row("GP_S9", 202080L, "III 101", "RE", "CR"),
  .st_row("GP_S9", 202080L, "JJJ 101", "RE", "I"),
  .st_row("GP_S8", 202080L, "KKK 101", "RE", "W")
)

# GP_S1..GP_S9 as build_student_terms() reads them, settled through Fall 2021.
gpa_student_terms <- suppressMessages(build_student_terms(
  gpa_students, programs = NULL, degrees = NULL, sections = cedar_sections,
  edges = list(last_enrolled_complete = 202180L)
))

# ── test-headcount-comprehensive.R ──────────────────────────────────────────────

# test_dims with the fixtures' own college names: the fixtures' student_college
# values (ARTS, STEM, ...) are not the institution's, so colleges.csv is
# replaced by the codes the Headcount URL uses for them. Units are test_dims'.
headcount_fixture_dims <- local({
  dims <- test_dims
  dims$colleges <- tibble::tibble(
    college_code = c("AS", "SC", "SO", "ED", "NR", "AD"),
    college_name = c("ARTS", "STEM", "SOSC", "EDU", "NURS", "BUS"),
    source_names = ""
  )
  validate_cedar_dims(dims)
})

# ── test-course-topics.R ────────────────────────────────────────────────────────

# TP01's attempt table, built to its edges (graded through Fall 2021).
tp_attempts <- keyed_attempts(cedar_registrations_tp, tp01_edges)

# TP01's two reviewed merges, read as the app reads topic_titles.csv.
tp_topic_titles <- validate_topic_titles(cedar_topic_titles_tp)

# ── test-logging.R ──────────────────────────────────────────────────────────────

# Rows of the timing log, as most_run_report_values() reads them. For report
# "course_report" and field "course", since 2026-11-01:
#   HIST 1110  3   two runs and one with no success recorded (an older row);
#                  a fourth is from October
#   BIOL 1140  2   ties with CHEM 1215 and comes first, by name
#   CHEM 1215  2   a third run failed: counted, it would tie with HIST 1110
#                  and come first
#   ENGL 1110  1   on 2026-11-01 itself: the date is inside
# With no date, HIST 1110 has 4.
# Naming no course to count: a dept_dashboard run that names one, a row whose
# parameters are not JSON (the one row reported), a run naming two courses,
# and a run with no parameters.
.timing_log_rows <- data.frame(
  timestamp = c(
    "2026-11-20 10:00:00", "2026-11-21 10:00:00", "2026-11-22 10:00:00", "2026-11-22 11:00:00",
    "2026-10-15 10:00:00", "2026-11-05 10:00:00", "2026-11-06 10:00:00", "2026-11-07 10:00:00",
    "2026-11-08 10:00:00", "2026-11-01 00:00:05", "2026-11-10 10:00:00", "2026-11-11 10:00:00",
    "2026-11-12 10:00:00", "2026-11-13 10:00:00"),
  report_type = c(rep("course_report", 10L), "dept_dashboard", rep("course_report", 3L)),
  report_params = c(
    '{"course":"HIST 1110"}', '{"course":"HIST 1110"}', '{"course":"HIST 1110"}', '{"course":"CHEM 1215"}',
    '{"course":"HIST 1110"}', '{"course":"CHEM 1215"}', '{"course":"CHEM 1215"}', '{"course":"BIOL 1140"}',
    '{"course":"BIOL 1140"}', '{"course":"ENGL 1110"}', '{"course":"MATH 1220","dept":"MATH"}',
    '{course: FYEX 1110', '{"course":["PHYS 1230","PHYS 1240"]}', NA),
  success = c(1L, 1L, NA, 0L, 1L, 1L, 1L, 1L, 1L, 1L, 1L, 1L, 1L, 1L),
  stringsAsFactors = FALSE
)

# ── test-later-course.R ─────────────────────────────────────────────────────────

# DS01's attempt table, built to its edges (graded through Summer 2022).
ds_attempts <- keyed_attempts(test_students_ds, ds01_edges)

# One attempt per grade a class list can hold, classified once by
# build_attempts(), for add_attempt_grade_band(): twelve students in one
# section, GB_01 to GB_12, the last a late drop with no grade. The bands
# expected, in student order: A, A, B, C, C- to F, C- to F, C- to F,
# Other passing, Other nonpassing, Other nonpassing, Withdrew, Withdrew.
grade_band_attempts <- local({
  grades <- c("A-", "RA", "B+", "C", "C-", "D", "RF", "CR", "P", "NR", "W", NA)
  rows <- dplyr::bind_rows(lapply(seq_along(grades), function(i) {
    .mc_row(sprintf("GB_%02d", i), 202010, "SPAN 101", "ABQ", "SPAN", grade = grades[[i]])
  }))
  rows$registration_status_code[is.na(rows$final_grade)] <- "DW"
  keyed_attempts(rows, mc02_edges) %>% dplyr::arrange(student_id)
})

# A Later Course payload's per-term series, typed by hand for the trend
# reading (later_course_trend() and what is drawn and said from it). Only the
# fields those functions read are present. A rate needs 10 students.
#
#   ABQ, Fall 2018 to Fall 2022: 100 could have taken STAT 245 each term and
#     40, 45, 50, 55, 60 did. The share rises 5 points a year; at the pooled
#     50% chance alone gives a slope of 2 x 1.58 = 3.16, so it is rising. All
#     of them are graded and 30, 33, 38, 41, 45 passed (75.0, 73.3, 76.0,
#     74.5, 75.0%): +0.12 points a year against 2 x 1.98, steady.
#   ABQ, Fall 2023: 4 could have; no rate, so it is not a term of the trend.
#   ABQ, Fall 2024: 120 took STAT 145, all too recent.
#   ABQ, Spring 2019 and Spring 2020: two terms with a rate, too few to read.
#   GA, Fall 2018 to Fall 2022: the share falls 5 points a year, 60 to 40.
#   EA, Fall 2018 to Fall 2022: a large course that dips and recovers. 10,000
#     could have each term and 50, 40, 42, 52, 56% did: +2.4 points a year.
#     Binomial chance at the pooled 48% gives 2 x 0.16, which alone would call
#     it rising; the terms' scatter around the line gives 2 x 2.05, so it is
#     steady. Exactly 75% pass every term: a flat line.
later_course_trend_payload <- structure(
  list(
    course_x = "STAT 145", course_y = "STAT 245", course_y_label = "STAT 245",
    rollup = FALSE, window_terms = 3L, min_n = 10L,
    by_term = tibble::tribble(
      ~campus, ~term_x, ~n_in_x, ~n_eligible, ~n_took_y, ~n_graded, ~n_pass, ~n_not_graded,
      "ABQ",   201880L, 104L,    100L,        40L,       40L,       30L,     0L,
      "ABQ",   201910L,  52L,     50L,        20L,       20L,       15L,     0L,
      "ABQ",   201980L, 103L,    100L,        45L,       45L,       33L,     0L,
      "ABQ",   202010L,  51L,     50L,        22L,       22L,       16L,     0L,
      "ABQ",   202080L, 101L,    100L,        50L,       50L,       38L,     0L,
      "ABQ",   202180L, 102L,    100L,        55L,       55L,       41L,     0L,
      "ABQ",   202280L, 100L,    100L,        60L,       60L,       45L,     0L,
      "ABQ",   202380L,   4L,      4L,         2L,        1L,        1L,     1L,
      "ABQ",   202480L, 120L,      0L,         0L,        0L,        0L,     0L,
      "GA",    201880L, 100L,    100L,        60L,       60L,       45L,     0L,
      "GA",    201980L, 100L,    100L,        55L,       55L,       41L,     0L,
      "GA",    202080L, 100L,    100L,        50L,       50L,       38L,     0L,
      "GA",    202180L, 100L,    100L,        45L,       45L,       33L,     0L,
      "GA",    202280L, 100L,    100L,        40L,       40L,       30L,     0L,
      "EA",    201880L, 10000L,  10000L,      5000L,     5000L,     3750L,   0L,
      "EA",    201980L, 10000L,  10000L,      4000L,     4000L,     3000L,   0L,
      "EA",    202080L, 10000L,  10000L,      4200L,     4200L,     3150L,   0L,
      "EA",    202180L, 10000L,  10000L,      5200L,     5200L,     3900L,   0L,
      "EA",    202280L, 10000L,  10000L,      5600L,     5600L,     4200L,   0L
    ) %>%
      dplyr::mutate(
        term_type = get_term_type(term_x),
        pct_took_y = dplyr::if_else(n_eligible >= 10L, 100 * n_took_y / n_eligible, NA_real_),
        pct_pass = dplyr::if_else(n_graded >= 10L, 100 * n_pass / n_graded, NA_real_)
      )
  ),
  class = c("later_course", "list")
)

# ── test-pathway.R ──────────────────────────────────────────────────────────────

pathway_students <- tibble(
  student_id = c(
    "S001", "S001", "S001",
    "S002", "S002", "S002",
    "S003", "S003",
    "S004", "S004", "S004",
    "S005", "S005"
  ),
  term = c(
    202410L, 202480L, 202510L,
    202410L, 202480L, 202510L,
    202410L, 202480L,
    202410L, 202480L, 202510L,
    202480L, 202510L
  ),
  subject_course = c(
    "CHEM 1215", "BIOL 2310", "ENGL 1110",
    "CHEM 1215", "BIOL 2310", "ENGL 1110",
    "CHEM 1215", "BIOL 2310",
    "CHEM 1215", "BIOL 2310", "ENGL 1110",
    "BIOL 2310",  "ENGL 1110"
  ),
  course_title = c(
    "General Chemistry", "General Biology", "Composition",
    "General Chemistry", "General Biology", "Composition",
    "General Chemistry", "General Biology",
    "General Chemistry", "General Biology", "Composition",
    "General Biology",   "Composition"
  ),
  student_classification = c(
    "Freshman",  "Sophomore", "Junior",
    "Freshman",  "Sophomore", "Junior",
    "Freshman",  "Sophomore",
    "Freshman",  "Sophomore", "Junior",
    "Sophomore", "Junior"
  ),
  registration_status_code = rep("RE", 13),
  # All ABQ: the timing and pairs expectations in test-pathway.R are stated
  # per course, so a single campus keeps them one row each. The two-campus
  # behaviour is pinned separately at the end of that file.
  campus = rep("ABQ", 13)
)

pathway_population <- tibble(
  student_id       = c("S001", "S002", "S003", "S004", "S005"),
  population_label = "bio_majors"
)

ep_population <- tibble(
  student_id       = c("S001", "S002", "S003", "S004", "S005", "S006", "S007"),
  population_label = "bio_majors",
  outcome          = c("ongoing", "ongoing", "ongoing",
                       "chose_elsewhere", "chose_elsewhere",
                       "ongoing",    # S006: entered, but first_unit_term=202410 (no prior)
                       "ongoing"),   # S007: switched_in, still "entered" by outcome
  entry_status     = c("pre_major", "pre_major", "pre_major",
                       "pre_major", "pre_major",
                       "pre_major",
                       "switched_in"),
  first_unit_term  = c(202480L, 202480L, 202480L,
                       202480L, 202480L,
                       202410L,   # earliest data term — no prior term exists
                       202480L),
  last_unit_term   = c(202510L, 202510L, 202510L,
                       202480L, 202480L,
                       202510L,
                       202510L)
)

ep_students <- tibble(
  student_id = c(
    # 202410: prior term window for first_unit_term=202480 students
    "S001", "S002", "S003", "S004", "S007",  # CHEM 1215 (S007 switched_in, now included)
    "S002", "S003", "S004", "S005",          # HIST 101
    "S006",                                  # PHYS 100 (S006 excluded: no prior term)
    # 202480: event term itself — should NOT appear in results
    "S001", "S002", "S003", "S004", "S005",
    # 202510: post-event — should NOT appear in results
    "S001", "S002"
  ),
  term = c(
    202410L, 202410L, 202410L, 202410L, 202410L,
    202410L, 202410L, 202410L, 202410L,
    202410L,
    202480L, 202480L, 202480L, 202480L, 202480L,
    202510L, 202510L
  ),
  subject_course = c(
    "CHEM 1215", "CHEM 1215", "CHEM 1215", "CHEM 1215", "CHEM 1215",
    "HIST 101",  "HIST 101",  "HIST 101",  "HIST 101",
    "PHYS 100",
    "BIOL 2310", "BIOL 2310", "BIOL 2310", "BIOL 2310", "BIOL 2310",
    "BIOL 3100", "BIOL 3100"
  ),
  course_title = c(
    rep("General Chemistry", 5),
    rep("World History",     4),
    rep("Physics",           1),
    rep("General Biology",   5),
    rep("Cell Biology",      2)
  ),
  registration_status_code = rep("RE", 17),
  campus = rep("ABQ", 17)
)

# The S00x students' student-term rows as typed: 15 credits attempted and
# completed each term, and where each student stood when the term began
# (ISSUES I92): a first term has no classification and is marked first-time
# (S001-S004) or a transfer (S005), as pathway_programs records the arrival.
# The classification axis reads it from here, never from the course row.
pathway_term_rows <- tibble(
  student_id = c("S001", "S001", "S001",
                 "S002", "S002", "S002",
                 "S003", "S003",
                 "S004", "S004", "S004",
                 "S005", "S005"),
  term = c(202410L, 202480L, 202510L,
           202410L, 202480L, 202510L,
           202410L, 202480L,
           202410L, 202480L, 202510L,
           202480L, 202510L),
  attempted_unm_credits = rep(15, 13),
  completed_unm_credits = rep(15, 13),
  student_classification = c(NA, "Sophomore", "Junior",
                             NA, "Sophomore", "Junior",
                             NA, "Sophomore",
                             NA, "Sophomore", "Junior",
                             NA, "Junior"),
  classification_source = c("first_term_first_time", "previous_term", "previous_term",
                            "first_term_first_time", "previous_term", "previous_term",
                            "first_term_first_time", "previous_term",
                            "first_term_first_time", "previous_term", "previous_term",
                            "first_term_transfer", "previous_term"),
  enrolled = TRUE
)

# Who the registrar's record calls new, and when: S001-S004 first-time in
# 202410, S005 a transfer in 202480. The start filter reads it.
pathway_programs <- tibble(
  student_id = c("S001", "S002", "S003", "S004", "S005"),
  term = c(rep(202410L, 4), 202480L),
  student_population = c(rep("First Time Freshman", 4), "New Transfer")
)

# Those rows with the position columns of cedar_student_terms. The table opens
# at 202410, so every student who starts there is left-truncated.
pathway_student_terms <- pathway_position_columns(pathway_term_rows)

# The same rows beside S000, one Fall earlier (202380): the table now opens
# before every S00x student's first term, and none of them is truncated.
pathway_student_terms_earlier_window <- pathway_position_columns(dplyr::bind_rows(
  pathway_term_rows,
  tibble(student_id = "S000", term = 202380L,
         attempted_unm_credits = 12, completed_unm_credits = 12)
))

# MC02 in designed_test_data.R supplies the two-campus rows; the population is
# every one of its students under one label.
mc_population <- tibble(student_id = unique(test_students_mc$student_id),
                        population_label = "MC test population")

# ── test-pathways-helpers.R ─────────────────────────────────────────────────────

# The population below is intermediate membership scaffolding, not authored raw
# enrollment data. MC02 supplies all course rows, including concurrent labs,
# repeat attempts and a student moving between delivery campuses.
grouped_path_population <- test_students_mc %>% distinct(student_id) %>%
  mutate(population_label = "All", relevant_until = NA_integer_)

# MC02's arrivals, as student_term_entry_type() returns them. MC_A1 started
# first-time and has a later transfer record: the first on record starts the
# path. MC_A2's first term is recorded both ways and reads first-time. MC_A3
# transferred in the term after a course here, which is left out. MC_G2 has
# none and is left out. First-time: MC_A1, MC_A2, MC_A4, MC_G1; transfer: MC_A3.
grouped_path_arrivals <- tibble::tribble(
  ~student_id, ~term,   ~entry_type,
  "MC_A1",     202010L, "first_time",
  "MC_A1",     202110L, "transfer",
  "MC_A2",     202010L, "transfer",
  "MC_A2",     202010L, "first_time",
  "MC_A3",     202080L, "transfer",
  "MC_A4",     202010L, "first_time",
  "MC_G1",     202010L, "first_time")

# MC02's courses grouped by course, the key course_path_roles() gives a
# grouping: Spanish one group, philosophy another.
grouped_path_course_groups <- tibble::tribble(
  ~subject_course, ~group_id,    ~group_label,
  "PHIL 105",      "humanities", "Humanities",
  "SPAN 101",      "languages",  "Languages",
  "SPAN 101L",     "languages",  "Languages",
  "SPAN 201",      "languages",  "Languages")

# Declarations recording arrivals at two levels, for course_path_arrivals().
# MC_A1 arrived as a non-degree graduate transfer before starting first-time as
# an undergraduate; MC_A2 transferred in as an undergraduate; MC_A3's only
# arrival is as a non-degree undergraduate. A continuing term records no
# arrival, and MC_X9 is not in the population.
grouped_path_programs <- tibble::tribble(
  ~student_id, ~term,   ~student_level,             ~student_population,
  "MC_A1",     201980L, "Non Degree Graduate",      "New Transfer",
  "MC_A1",     202010L, "Undergraduate",            "First Time Freshman",
  "MC_A1",     202080L, "Undergraduate",            "Continuing",
  "MC_A2",     202010L, "Undergraduate",            "New Transfer",
  "MC_A3",     202080L, "Non Degree Undergraduate", "New Transfer",
  "MC_X9",     202010L, "Undergraduate",            "First Time Freshman")

# The course dimension over MC02's class list, to describe its courses.
grouped_path_courses <- suppressMessages(build_cedar_courses(test_sections[0, ], test_students_mc, test_dims))

cov_pop <- tibble::tibble(
  student_id = paste0("S", 1:6),
  # S1 starts at the data edge -> truncated. S2 ends at the edge -> censored.
  # S3 is both. S4/S5/S6 sit inside the window -> complete.
  first_unm_term   = c(202010L, 202080L, 202010L, 202080L, 202110L, 202080L),
  last_record_term = c(202310L, 202480L, 202480L, 202310L, 202310L, 202380L)
)

graded_students <- local({
  mk <- function(term, n, graded) tibble::tibble(
    term = rep(as.integer(term), n),
    final_grade = c(rep("A", graded), rep(NA_character_, n - graded))
  )
  dplyr::bind_rows(
    mk(202480, 100, 91),   # complete
    mk(202580, 100, 91),   # complete
    mk(202610, 100, 7),    # grades not posted yet
    mk(202680, 100, 0)     # in progress
  )
})

# ── test-pathways-integration.R ─────────────────────────────────────────────────

# The populations the pipeline tests run on, built by build_population() from
# the shared fixtures, and each one's class list inside its Pathways window.
hist_pop <- build_population(
  test_programs, test_degrees,
  opt = list(type = "preset", program_codes = c("HIST-BA", "HIST-MA"))
)

math_pop <- build_population(
  test_programs,
  opt = list(type = "preset", program_codes = "MATH-BS")
)

anth_pop <- build_population(
  test_programs,
  opt = list(type = "dept", dept_code = "ANTH")
)

hist_students <- apply_pathways_population_window(test_students, hist_pop)

math_students <- apply_pathways_population_window(test_students, math_pop)

# ── test-pipeline-relevant-until.R ──────────────────────────────────────────────

# Fixtures here are deliberately local: the relevant_until window turns on exact
# term spacing that the shared fixture does not provide. See AGENTS.md.
pipeline_students <- tibble(
  student_id = c(
    "STU_ONGOING", "STU_ONGOING", "STU_ONGOING",
    "STU_BOUNDED", "STU_BOUNDED", "STU_BOUNDED"
  ),
  term = c(
    202410L, 202480L, 202510L,
    202410L, 202480L, 202510L
  ),
  subject_course = c(
    "CHEM 1215", "BIOL 2310", "ENGL 1110",
    "CHEM 1215", "BIOL 2310", "ENGL 1110"
  ),
  course_title = c(
    "General Chemistry", "General Biology", "Composition",
    "General Chemistry", "General Biology", "Composition"
  ),
  student_classification   = rep("Freshman", 6),
  registration_status_code = rep("RE", 6),
  campus                   = rep("ABQ", 6)
)

pipeline_population <- tibble(
  student_id       = c("STU_ONGOING", "STU_BOUNDED"),
  population_label = "test",
  relevant_until   = c(NA_integer_, 202480L)
)

# ── test-population-course-pressure.R ───────────────────────────────────────────

hp2_edges <- cedar_data_edges(test_students_hp2)

hp2_attempts <- attempts_for(test_students_hp2, hp2_edges)

hp2_course_terms <- course_terms_for(test_students_hp2, test_sections_hp2, hp2_edges)

hp2_population <- suppressMessages(build_population(
  test_programs_hp2, opt = list(type = "preset", program_codes = "NURS")
))

# Which designed catalogs name each HP02 course.
hp2_plans <- tibble::tribble(
  ~catalog_id,        ~subject_course,
  "nursing-bsn-2026", "BIOL 1140",
  "nursing-bsn-2026", "CHEM 1215",
  "medlab-bs-2026",   "BIOL 1140",
  "medlab-bs-2026",   "NUTR 2110",
  "pophealth-bs-2026", "BIOL 1140"
)

# ── test-population.R ───────────────────────────────────────────────────────────

# Fixtures here are deliberately local: these tests turn on term spacing relative
# to min/max_data_term, which the shared fixture's stable terms cannot express.
# See the domain-data-vs-input-contract rule in AGENTS.md.
# S009 row at 202380 anchors min_data_term to a term before S003/S004 (202480),
# so those students are NOT at the data boundary and correctly get "direct"
# rather than "unclear". A separate test covers the unclear case.
population_programs <- tibble(
  student_id         = c("S001", "S002", "S003", "S004", "S005",
                         "S006", "S007", "S007", "S008", "S009"),
  term               = c(202510L, 202510L, 202480L, 202480L, 202510L,
                         202510L, 202510L, 202510L, 202510L, 202380L),
  student_campus     = rep("M", 10),
  student_college    = c("NU", "PO", "NU", "NU", "AS", "NU", "NU", "NU", "AS", "AS"),
  program_type       = c("Major", "Major", "Major", "Major", "Major",
                         "Second Major", "Major", "Major", "Major", "Major"),
  program_name       = c("Nursing", "Public Health", "Nursing", "Nursing",
                         "History", "Nursing", "Nursing", "Nursing", "English",
                         "English"),
  major_code         = c("NURS", "POHE", "FNRS", "FNRS",
                         "HIST", "NURS", "NURS", "FNRS", "ENGL", "ENGL"),
  dept_code          = c("NURS", "POHE", "NURS", "NURS",
                         "HIST", "NURS", "NURS", "NURS", "ENGL", "ENGL"),
  is_pre_major       = c(FALSE, FALSE, TRUE, TRUE,
                         FALSE, FALSE, FALSE, TRUE, FALSE, FALSE),
  # S002 and S007 are transfers; rest are native continuing students
  student_population = c("Continuing Student", "Transfer Student",
                         "Continuing Student", "Continuing Student",
                         "Continuing Student", "Continuing Student",
                         "Transfer Student", "Transfer Student",
                         "Continuing Student", "Continuing Student")
)

# Minimal degrees fixture: S001 graduated in term 202510 with a Nursing degree
population_degrees <- tibble(
  student_id   = "S001",
  term         = 202510L,
  degree       = "BSN",
  program_name = "Nursing",
  major        = "Nursing",
  major_code   = "NURS"
)

# ── test-registration-snapshots.R ───────────────────────────────────────────────

# IS01 and WL01 in one class list, keyed as the loader keys it. The rows are
# tabulated at the top of test-registration-snapshots.R.
snapshot_students <- attach_test_course_ids(dplyr::bind_rows(test_students_intersession, test_students_wlmkt), "students")

# ── test-registration-watch.R ───────────────────────────────────────────────────

# A Regstats payload typed by hand: every pattern once, one course on two
# campuses, and a "usually near full" course. Fall 2026, part of term 1. Expected:
#   RW01 SPAN 1110 ABQ AS  dip + near full now + usually near full  -> seats cut, 60 below the usual range
#   RW02 SPAN 1110 EA  AS  bump + near full + running hot + 12 waiting -> students waiting, 12
#   RW03 BIOL 2210 ABQ AS  69 waiting + near full now + usually near full -> students waiting, 69
#   RW04 CHEM 1215 ABQ AS  bump (120 beyond) + early drops (15)  -> growth with churn, 15
#   RW05 HIST 1110 ABQ AS  dip (30 beyond), no fill flag         -> falling demand, 30
#   RW06 PSYC 1110 ABQ AS  bump (25 beyond), no fill flag        -> rising demand, 25
#   RW07 MATH 1215 ABQ AS  early drops 4 + late drops 18         -> drop spike, 22
#   RW08 ENGL 1120 ABQ AS  near full now + usually near full, nothing else -> usually near full (not listed)
#   RW09 ARTH 1120 ABQ FA  near full now + running hot, not usually   -> fuller than usual, no count
#   RW10 FDMA 1520 ABQ FA  dip (30 beyond) + near full now + usually  -> seats cut, 30
#   RW11 BIOL 2305 ABQ AS  bump (50 beyond) + full, no waitlist  -> growth at capacity, 50
#   RW12 MATH 1350 EA  AS  9 waiting, a first offering, no seats -> students waiting, 9
# course_context is every raised row's census, usual census, seats, fill and
# at_census (all at census here), as Regstats returns it: CHEM 1215 has no usable seats (NA fill), MATH 1350
# no earlier offering (NA usual) and no seats, so neither can be placed on the
# watch's chart; HIST 1110 and PSYC 1110 have room; FDMA 1520 fell to under a
# fifth of its usual (12 against 62), past the chart's quarter, so it is drawn
# at the edge.
watch_flagged <- local({
  rw <- function(...) tibble::tribble(...) %>% dplyr::mutate(term = 202680L, part_term = "1")
  list(
    bumps = rw(
      ~campus, ~college, ~subject_course, ~course_title,     ~census_enrl, ~census_enrl_mean, ~impacted,
      "EA",    "AS",     "SPAN 1110",     "Elementary Span I", 80,          50,                20,
      "ABQ",   "AS",     "CHEM 1215",     "General Chem I",    700,         500,               120,
      "ABQ",   "AS",     "PSYC 1110",     "Intro Psychology",  300,         250,               25,
      "ABQ",   "AS",     "BIOL 2305",     "General Biology",   285,         210,               50),
    dips = rw(
      ~campus, ~college, ~subject_course, ~course_title,     ~census_enrl, ~census_enrl_mean, ~impacted,
      "ABQ",   "AS",     "SPAN 1110",     "Elementary Span I", 445,         548,               60,
      "ABQ",   "AS",     "HIST 1110",     "US History I",      60,          110,               30,
      "ABQ",   "FA",     "FDMA 1520",     "Film Production",   12,          62,                30),
    waits_by_course = rw(
      ~campus, ~college, ~subject_course, ~waiting,
      "EA",    "AS",     "SPAN 1110",     12,
      "ABQ",   "AS",     "BIOL 2210",     69,
      "EA",    "AS",     "MATH 1350",     9),
    sat = rw(
      ~campus, ~college, ~subject_course, ~course_title,     ~census_enrl, ~capacity, ~fill_rate, ~is_full_now, ~is_chronic_hist, ~is_running_hot,
      "ABQ",   "AS",     "SPAN 1110",     "Elementary Span I", 445,         456,       0.976,      TRUE,         TRUE,             FALSE,
      "EA",    "AS",     "SPAN 1110",     "Elementary Span I", 80,          80,        1.000,      TRUE,         FALSE,            TRUE,
      "ABQ",   "AS",     "BIOL 2210",     "Anatomy & Phys I",  165,         168,       0.982,      TRUE,         TRUE,             FALSE,
      "ABQ",   "AS",     "ENGL 1120",     "Composition II",    1080,        1100,      0.982,      TRUE,         TRUE,             FALSE,
      "ABQ",   "FA",     "ARTH 1120",     "Art Appreciation",  178,         180,       0.989,      TRUE,         FALSE,            TRUE,
      "ABQ",   "FA",     "FDMA 1520",     "Film Production",   12,          13,        0.923,      TRUE,         TRUE,             FALSE,
      "ABQ",   "AS",     "BIOL 2305",     "General Biology",   285,         288,       0.990,      TRUE,         TRUE,             TRUE),
    early_drops = rw(
      ~campus, ~college, ~subject_course, ~course_title,     ~impacted,
      "ABQ",   "AS",     "CHEM 1215",     "General Chem I",    15,
      "ABQ",   "AS",     "MATH 1215",     "Intermediate Alg",  4),
    late_drops = rw(
      ~campus, ~college, ~subject_course, ~course_title,     ~impacted,
      "ABQ",   "AS",     "MATH 1215",     "Intermediate Alg",  18),
    course_context = rw(
      ~campus, ~college, ~subject_course, ~census_enrl, ~census_enrl_mean, ~capacity, ~fill_rate,
      "ABQ",   "AS",     "SPAN 1110",     445,          548,               456,       0.976,
      "EA",    "AS",     "SPAN 1110",     80,           50,                80,        1.000,
      "ABQ",   "AS",     "BIOL 2210",     165,          160,               168,       0.982,
      "ABQ",   "AS",     "CHEM 1215",     700,          500,               NA,        NA,
      "ABQ",   "AS",     "HIST 1110",     60,           110,               150,       0.400,
      "ABQ",   "AS",     "PSYC 1110",     300,          250,               400,       0.750,
      "ABQ",   "AS",     "MATH 1215",     340,          330,               400,       0.850,
      "ABQ",   "AS",     "ENGL 1120",     1080,         1060,              1100,      0.982,
      "ABQ",   "FA",     "ARTH 1120",     178,          170,               180,       0.989,
      "ABQ",   "FA",     "FDMA 1520",     12,           62,                13,        0.923,
      "ABQ",   "AS",     "BIOL 2305",     285,          210,               288,       0.990,
      "EA",    "AS",     "MATH 1350",     40,           NA,                NA,        NA) %>%
      # Every count here was taken on or after its census date.
      dplyr::mutate(at_census = TRUE),
    thresholds = list(min_impacted = 10, pct_sd = 1, chronic_fill_rate = 0.9,
                      min_sat_terms = 3, min_wait = 8)
  )
})
watch_payload <- build_registration_watch(watch_flagged)

# The same payload with its earlier terms, for the Saturation chart: five
# courses near full in 3 or more earlier Falls. SPAN 1110 (ABQ) and BIOL 2305
# in 5 of 7 and filled within the same five points, so they share a column's
# width; ENGL 1120 in 7 of 7, BIOL 2210 in 4 of 6, and FDMA 1520 in 3 of 3 with
# room in Fall 2026 (60%). SPAN 1110 (EA) and ARTH 1120 are full now, not usually.
saturation_flagged <- local({
  f <- watch_flagged
  earlier <- tibble::tribble(
    ~campus, ~subject_course, ~n_chronic_terms, ~n_hist_terms,
    "ABQ",   "SPAN 1110",     5,                7,
    "EA",    "SPAN 1110",     1,                4,
    "ABQ",   "BIOL 2210",     4,                6,
    "ABQ",   "ENGL 1120",     7,                7,
    "ABQ",   "ARTH 1120",     2,                5,
    "ABQ",   "FDMA 1520",     3,                3,
    "ABQ",   "BIOL 2305",     5,                7)
  f$sat <- f$sat %>% dplyr::left_join(earlier, by = c("campus", "subject_course")) %>%
    dplyr::mutate(at_census = TRUE,
                  fill_rate = dplyr::if_else(subject_course == "FDMA 1520", 0.6, fill_rate))
  f
})

# Twelve judged courses in three colleges, for the share near full by college:
# AS 3 of 6 at 90% or more (one exactly at it, one just under), EN 5 of 5, and
# FA one course, too few to draw.
college_fill_rows <- tibble::tibble(
  term = 202680L, college = c(rep("AS", 6), rep("EN", 5), "FA"),
  fill_rate = c(1, 0.95, 0.9, 0.899, 0.5, 0.2, 1, 1, 0.98, 0.95, 0.92, 1))

# The fixture Regstats run (EC-11, Fall 2020 against its two earlier Falls),
# with the thresholds test-regstats.R uses, so the watch reads real output.
watch_regstats <- get_reg_stats(
  test_students_regstats, test_sections_regstats,
  list(term = 202080L, bypass_cache = TRUE,
       thresholds = list(min_impacted = 1, pct_sd = 1, chronic_fill_rate = .60,
                         min_sat_terms = 1, min_wait = 1, section_proximity = .3)),
  course_terms = test_course_terms_regstats)

# EC-11c's two parts of term as Regstats places its counts: the full term's
# census (2021-02-05) is before the 2022-01-15 pull, the second half's
# (2022-03-22) after it, so its count is the students registered so far
# (ISSUES I121). The course-term rows stand for the rows a run reports.
pending_session_course_terms <- course_terms_for(test_students_pending_session,
                                                 test_sections_pending_session)
pending_session_count_point <- regstats_count_point(
  test_students_pending_session, test_sections_pending_session,
  list(course_context = pending_session_course_terms))

# A crosslisted class whose two listings both join the class list (ISSUES
# I138): the regstats fixture's Fall 2020 SOCI 103 (EC11-20) and SOCI 104
# (EC11-21) at ABQ as one class, SOCI 103 its home listing and SOCI 104 its
# partner. Each listing keeps what the fixture gives it: 60 students, 40 open
# seats (a limit of 100) and 58 students on the first day. The class has 200
# seats. Every other row is the regstats fixture's.
partner_listing_sections <- test_sections_regstats %>%
  dplyr::mutate(
    .one_class = crn %in% c("EC11-20", "EC11-21"),
    crosslist_group = dplyr::if_else(.one_class, "PL01", crosslist_group),
    crosslist_code = dplyr::if_else(.one_class, "PL01", crosslist_code),
    crosslist_role = dplyr::case_when(crn == "EC11-20" ~ "home", crn == "EC11-21" ~ "partner",
                                      TRUE ~ crosslist_role),
    total_enrl = dplyr::if_else(.one_class, 120L, total_enrl)
  ) %>%
  dplyr::select(-.one_class)
partner_listing_course_terms <- course_terms_for(test_students_regstats, partner_listing_sections)

# A course with a class of its own and a partner listing of another class
# (ISSUES I138): Fall 2020 at ABQ, EC11-21 listed as SOCI 103 instead of SOCI
# 104, the partner listing of the class whose home is SOCI 102 (EC11-18), and
# its 60 students registered as SOCI 103. SOCI 103 then has its own class
# (EC11-20: 60 students, a limit of 100, 58 on the first day) and the partner
# listing (the same again): 120 students against 200 seats. Against its own
# class's seats alone they would read 120 of 100.
own_and_partner_sections <- test_sections_regstats %>%
  dplyr::mutate(
    .moved = crn == "EC11-21", .one_class = crn %in% c("EC11-18", "EC11-21"),
    dplyr::across(c(subject_course, listed_code, course_id, course_title),
                  ~ dplyr::if_else(.moved, "SOCI 103", .x)),
    crosslist_group = dplyr::if_else(.one_class, "PL02", crosslist_group),
    crosslist_code = dplyr::if_else(.one_class, "PL02", crosslist_code),
    crosslist_role = dplyr::case_when(crn == "EC11-18" ~ "home", .moved ~ "partner",
                                      TRUE ~ crosslist_role),
    total_enrl = dplyr::if_else(.one_class, 120L, total_enrl)
  ) %>%
  dplyr::select(-.moved, -.one_class)
own_and_partner_students <- test_students_regstats %>%
  dplyr::mutate(dplyr::across(c(subject_course, listed_code, course_id, course_title),
                              ~ dplyr::if_else(crn == "EC11-21", "SOCI 103", .x)))
own_and_partner_course_terms <- course_terms_for(own_and_partner_students, own_and_partner_sections)

# A topics course on the waitlist under two titles (ISSUES I71). Three of
# SOCI 104's registered students become waitlisted: the first for both
# titles, the second for the first title, the third for the second. Four
# waitlist rows, two titles, three students.
watch_topic_students <- local({
  rows <- test_students_regstats %>%
    filter(term == 202080, subject_course == "SOCI 104", campus == "ABQ",
           registration_status_code %in% STATUS_REGISTERED) %>%
    arrange(student_id) %>%
    slice(1:3) %>%
    mutate(registration_status_code = STATUS_WAITLIST[1])
  waiting <- bind_rows(
    rows[c(1, 2), ] %>% mutate(course_title = "Topics: Cities"),
    rows[c(1, 3), ] %>% mutate(course_title = "Topics: Migration")
  )
  bind_rows(anti_join(test_students_regstats, rows,
                      by = c("student_id", "term", "subject_course", "campus")),
            waiting)
})
watch_topic_regstats <- get_reg_stats(
  watch_topic_students, test_sections_regstats,
  list(term = 202080L, bypass_cache = TRUE,
       thresholds = list(min_impacted = 1, pct_sd = 1, chronic_fill_rate = .60,
                         min_sat_terms = 1, min_wait = 1, section_proximity = .3)),
  course_terms = test_course_terms_regstats)

# ── test-seatfinder.R ───────────────────────────────────────────────────────────

seatfinder_topic_sections <- local({
  start_base <- test_sections_sf %>%
    filter(term == 202410, subject_course == "HIST 1110") %>%
    slice(1)
  end_base <- test_sections_sf %>%
    filter(term == 202510, subject_course == "HIST 1110") %>%
    slice(1)

  bind_rows(
    start_base %>% mutate(
      section_id = "TOPIC-S1", crn = "49101", section = "001",
      subject = "HNRS", course_number = "1120", subject_course = "HNRS 1120",
      course_title = "Sem: Legacy of Algebra", college = "HC", department = "HNRS",
      enrolled = 10L, total_enrl = 10L, capacity = 18L, available = 8L,
      gen_ed_area = 5L
    ),
    start_base %>% mutate(
      section_id = "TOPIC-S2", crn = "49102", section = "002",
      subject = "HNRS", course_number = "1120", subject_course = "HNRS 1120",
      course_title = "Sem: Legacy of Comedy", college = "HC", department = "HNRS",
      enrolled = 12L, total_enrl = 12L, capacity = 18L, available = 6L,
      gen_ed_area = 5L
    ),
    end_base %>% mutate(
      section_id = "TOPIC-E1", crn = "59101", section = "001",
      subject = "HNRS", course_number = "1120", subject_course = "HNRS 1120",
      course_title = "Sem: Legacy of Algebra", college = "HC", department = "HNRS",
      enrolled = 11L, total_enrl = 11L, capacity = 18L, available = 7L,
      gen_ed_area = 5L
    ),
    end_base %>% mutate(
      section_id = "TOPIC-E2", crn = "59102", section = "002",
      subject = "HNRS", course_number = "1120", subject_course = "HNRS 1120",
      course_title = "Sem: Legacy of Comedy", college = "HC", department = "HNRS",
      enrolled = 13L, total_enrl = 13L, capacity = 18L, available = 5L,
      gen_ed_area = 5L
    )
  )
})

seatfinder_gen_ed_sections <- local({
  sections <- test_sections_sf %>%
    mutate(gen_ed_area = case_when(
      subject_course %in% c("HIST 1110", "HIST 1120") ~ 5L,
      subject_course == "ANTH 1110" ~ 4L,
      TRUE ~ gen_ed_area
    ))

  likely_to_open <- sections %>%
    filter(section_id == "SF20002") %>%
    slice(1) %>%
    mutate(
      section_id = "SF-GE-LIKELY",
      crn = "59999",
      subject = "HIST",
      course_number = "1999",
      subject_course = "HIST 1999",
      section = "001",
      course_title = "Topics in Public History",
      college = "ARTS",
      department = "HIST",
      instructor_id = "INS001",
      instructor_name = "Morgan, Rachel",
      enrolled = 0L,
      total_enrl = 0L,
      capacity = 0L,
      available = 0L,
      status = "A",
      delivery_method = "ENH",
      level = "lower",
      gen_ed_area = 5L,
      comments = NA_character_
    )

  bind_rows(sections, likely_to_open)
})

# Spring 2025 with courses that have no open seat (test-seatfinder.R), the
# shared seatfinder sections with four changes to the target term:
#   MATH 1215  its one section fills: 40 of 40. Spring 2024 enrolled 30 and
#              ended with 5 seats.                          -> no_seats
#   HIST 1120  its one section is 4 past its limit of 20 (24 enrolled,
#              available -4). Spring 2024: 18 enrolled, 7 seats. -> no_seats, over 4
#   ANTH 1110  section 001 is 8 past its limit (available -8) and a second
#              section, 002, has 6 of 30 seats open. Added up the two read -2;
#              the course has 6 open seats.                 -> Courses, avail 6, over 8
#   STAT 1999  new this term, one section with no seats and nobody enrolled.
#                                                           -> no_seats, no comparison
# HIST 1110 (5 open) and MATH 1220 (8 open) are untouched.
seatfinder_no_seats_sections <- local({
  target <- function(course) test_sections_sf$term == 202510 & test_sections_sf$subject_course == course
  sections <- test_sections_sf
  sections[target("MATH 1215"), c("enrolled", "total_enrl", "capacity", "available")] <- list(40L, 40L, 40L, 0L)
  sections[target("HIST 1120"), c("enrolled", "total_enrl", "capacity", "available")] <- list(24L, 24L, 20L, -4L)
  sections[target("ANTH 1110"), c("enrolled", "total_enrl", "capacity", "available")] <- list(53L, 53L, 45L, -8L)

  bind_rows(
    sections,
    sections[target("ANTH 1110"), ] %>% mutate(
      section_id = "SF-NS-ANTH2", crn = "59101", section = "002",
      enrolled = 24L, total_enrl = 24L, capacity = 30L, available = 6L
    ),
    sections[target("MATH 1215"), ] %>% mutate(
      section_id = "SF-NS-STAT", crn = "59102", section = "001",
      course_number = "1999", subject_course = "STAT 1999", course_title = "Statistics Workshop",
      enrolled = 0L, total_enrl = 0L, capacity = 0L, available = 0L
    )
  )
})

# Open Seats beside a crosslisted class (ISSUES I132), over the table above. In
# Spring 2025 HIST 1110 is one class listed three ways (group "SFX"), each
# listing with its own limit and its own open seats:
#   HIST 1110  25 of 30, 5 open   lower division, the home listing
#   RELG 1110  10 of 12, 2 open   lower division, new this term
#   AMST 3110   4 of 10, 6 open   upper division: outside a lower-division page
# The registrar reuses a group's code from term to term: in Spring 2024 "SFX"
# was PHYS 1010 with ASTR 3010, and HIST 1110 was not crosslisted.
#   Spring 2025  HIST 1110 -> shares_with "AMST 3110, RELG 1110"
#                RELG 1110 -> shares_with "AMST 3110, HIST 1110"
#                MATH 1220 -> NA
#   Spring 2024  PHYS 1010 -> shares_with "ASTR 3010"; HIST 1110 -> NA
seatfinder_crosslisted_sections <- local({
  sections <- seatfinder_no_seats_sections
  at <- function(term, course) sections$term == term & sections$subject_course == course
  home <- c("crosslist_group", "crosslist_code", "crosslist_role")
  sections[at(202510, "HIST 1110"), home] <- list("SFX", "SFX", "home")
  sections[at(202410, "PHYS 1010"), home] <- list("SFX", "SFX", "home")
  # A partner listing of `of`: the same class under another code. Arguments
  # are named apart from the columns they set.
  listing <- function(of, id, number, subj, num, lvl, n_enrolled, n_open) {
    sections[of, ] %>% mutate(
      section_id = id, crn = number, subject = subj, course_number = num,
      subject_course = paste(subj, num), course_id = paste(subj, num),
      listed_code = paste(subj, num), department = subj, level = lvl,
      enrolled = n_enrolled, available = n_open, crosslist_role = "partner", crosslist_primary = FALSE
    )
  }
  bind_rows(
    sections,
    listing(at(202510, "HIST 1110"), "SF-XL-RELG", "59201", "RELG", "1110", "lower", 10L, 2L),
    listing(at(202510, "HIST 1110"), "SF-XL-AMST", "59202", "AMST", "3110", "upper", 4L, 6L),
    listing(at(202410, "PHYS 1010"), "SF-XL-ASTR", "49201", "ASTR", "3010", "upper", 6L, 4L)
  )
})

# The five attempts every active section gets in the grade tests: A, B, D, F
# and a late drop, so each course reads 60% DFW.
seatfinder_grade_pattern <- tibble(
  .attempt = 1:5,
  registration_status_code = c("RE", "RE", "RE", "RE", "DW"),
  final_grade = c("A", "B", "D", "F", "W")
)

# The class list over the seat-finder sections, and its attempts as seatfinder()
# reads them (ADR-001 step 7): loaded and built as the transform builds them,
# to the test edges' graded edge.
seatfinder_grade_students <- seatfinder_students_for(test_sections_sf)

seatfinder_grade_attempts <- keyed_attempts(seatfinder_grade_students, edges = seatfinder_test_edges)

# ── test-shared-requirements.R ──────────────────────────────────────────────────

# Derived planning/reference scaffolding: these invented memberships exercise
# allocation against the existing demo roadmap. They are not UNM claims or new
# student/section domain rows.
planning_reference <- local({
  ref <- list(source_id = "page", pointer = "/body", anchor = "Designed policy")
  area <- function(id, label, minimum, method = "listed_course", ...) c(list(
    rule_id = paste0("example.", id), area = id, label = label, statement = label,
    role = "gen_ed_area", minimum = minimum, planning_method = method, source_refs = list(ref)), list(...))
  gen <- list(planning = list(preparation_rule_id = "example.prep",
    completed_courses_by_english_start = list(complete = list("ENGL 1120")), note = "Designed illustrative policy."),
    rules = list(
      area("A", "Writing and communication", 6, planning_parts = list(
        list(label = "Writing", minimum = 3, subject_courses = list("ENGL 1120")),
        list(label = "Communication", minimum = 3, subject_courses = list("COMM 1130")))),
      area("B", "Math", 3), area("C", "Science", 4, "related_science"),
      area("F", "Flexible", 6, "distinct_areas", planning_course_count = 2),
      list(rule_id = "example.prep", subject_courses = list("ENGL 1110", "ENGL 1110Y"))))
  list(bundle = list(catalog_year = test_degree_catalog$catalogs$catalog_year[1], profiles = list(
      list(catalog_id = "demo-biology-bs-2026", rule_set_ids = list("example")))),
    sets = list(example = gen), provenance = list(sources = list(page = list(catalog_url = "https://example.invalid/policy"))),
    memberships = data.frame(area = c("A", "B", "C", "C", "C", "C"),
      subject_course = c("ENGL 1120", "MATH 1512", "CHEM 1215", "CHEM 1215L", "PHYS 1230", "PHYS 1230L"),
      credits = c(3, 4, 3, 1, 3, 1)))
})

# ── test-stopout.R ──────────────────────────────────────────────────────────────

# Fixtures here are deliberately local: these are intermediate frames (a graded
# term, a pre-joined stopout group) that are one function's input contract
# rather than domain data. See the rule in AGENTS.md.
stopout_grade_rows <- tibble(
  student_id               = paste0("S", sprintf("%03d", 1:12)),
  term                     = rep(202510, 12),
  campus                   = rep("ABQ", 12),
  subject_course           = rep("BIOL 2310", 12),
  final_grade              = c("A", "F", "W", "D-", "C", "W", "I", "AUD", "RB", "RF", "W", ""),
  registration_status_code = c("RE", "RE", "RE", "RE", "RE", "DR", "RE", "RE", "RE", "RE", "DW", "DG")
)

# stopped_out is pre-joined by get_stopout() before the per-course loop;
# tests must supply it directly (derived from returned_next_term logic).
#   S001: pass, returned     → stopped_out = FALSE
#   S002: pass, did NOT return → stopped_out = TRUE
#   S003: dfw,  returned     → stopped_out = FALSE
#   S004: dfw,  did NOT return → stopped_out = TRUE
#   S005: dfw,  did NOT return → stopped_out = TRUE
#   S006: pass, returned     → stopped_out = FALSE
stopout_group <- tibble(
  student_id     = c("S001", "S002", "S003", "S004", "S005", "S006"),
  term           = rep(202510, 6),
  subject_course = rep("BIOL 2310", 6),
  outcome        = c("pass", "pass", "dfw", "dfw", "dfw", "pass"),
  stopped_out    = c(FALSE, TRUE, FALSE, TRUE, TRUE, FALSE)
)

# All rows at 202480 = the graded term; "return" rows at 202510
stopout_students <- tibble(
  student_id = c(
    # Cohort graded at 202480
    "C001", "C002", "C003", "C004", "C005", "C006",
    # Cohort returns at 202510 (C001, C002, C004 returned; C003/C005/C006 did not)
    "C001", "C002", "C004",
    # Baseline graded at 202480
    "B001", "B002", "B003", "B004", "B005",
    # Baseline returns at 202510 (B001, B002, B004 returned; B003/B005 did not)
    "B001", "B002", "B004"
  ),
  term = c(
    rep(202480L, 6),   # cohort graded
    rep(202510L, 3),   # cohort returns
    rep(202480L, 5),   # baseline graded
    rep(202510L, 3)    # baseline returns
  ),
  campus = rep("ABQ", 17),
  subject_course = c(
    rep("BIOL 2310", 6),
    rep("MATH 1220",  3),   # any course — just needed for the term lookup
    rep("BIOL 2310",  5),
    rep("CHEM 1215",  3)    # any course
  ),
  final_grade = c(
    "A",  "B",  "C",  "F",  "W",  "D",    # cohort BIOL grades
    NA,   NA,   NA,                         # return rows — no grade needed
    "A",  "B+", "W",  "F",  "C",           # baseline BIOL grades
    NA,   NA,   NA                          # return rows
  ),
  registration_status_code = rep("RE", 17)
)

stopout_population <- tibble(
  student_id       = c("C001", "C002", "C003", "C004", "C005", "C006"),
  population_label = "bio_majors"
)

# The student-term rows get_stopout() reads for these students: the 202480
# anchors, judged into Fall-to-Spring 202510. Hand-written to the same shape as
# cedar_student_terms because stopout_students is an intermediate frame,
# not a fixture the production builder can read.
stopout_terms <- local({
  returned <- c("C001", "C002", "C004", "B001", "B002", "B004")
  ids <- c(paste0("C00", 1:6), paste0("B00", 1:5))
  bind_rows(
    tibble(student_id = ids, term = 202480L, enrolled = TRUE,
           returned_next_regular_term = ids %in% returned, return_observable = TRUE),
    tibble(student_id = returned, term = 202510L, enrolled = TRUE,
           returned_next_regular_term = NA, return_observable = FALSE)
  )
})

# EC-12: a student contributes once per course/campus, before thresholds or tests.
roadblocks_population <- test_students_roadblocks %>%
  filter(grepl("^RB_P", student_id)) %>% distinct(student_id) %>%
  mutate(population_label = "Roadblocks fixture")

roadblocks_options <- list(subject_code = "ECON", min_n = 1L, min_dfw_n = 0L,
     graded_through = 202110L, observation_end_term = 202110L)

# ── test-transform-measures.R ───────────────────────────────────────────────────

# The fixtures' pulls are all within a fortnight of their terms' start, so no
# settled edge can be determined from them (cedar_report_edges() stops, as it
# should in production); the tests state the edge, as test-course-flows.R does.
fixture_edges <- local({
  terms <- sort(unique(test_students$term))
  modifyList(data_objects$cedar_edges, list(last_enrolled_complete = terms[length(terms) - 1L]))
})

# ── test-transform-status.R ─────────────────────────────────────────────────────

# Scaffolding: the ADR-002 mapping files a transform reads, as small frames.
# Only HIST courses have a subject row, and there are no program rows; a test
# that needs programs sets $programs in its own body.
scaffold_mapping_files <- list(
  colleges = data.frame(college_code = c("AS", "FA", "PH"),
                        college_name = c("Arts and Sciences", "Fine Arts", "Pharmacy"),
                        source_names = c("College of Arts & Sciences", "College of Fine Arts", "")),
  units    = data.frame(unit_code = c("HIST", "ANTH", "PHRM", "ARTS"),
                        unit_name = c("History", "Anthropology", "Pharmacy", "Art Studio"),
                        college_code = c("AS", "AS", "PH", "FA"), kind = "department", notes = ""),
  subjects = data.frame(subject_code = "HIST", in_college = "", in_level = "", unit_code = "HIST",
                        college_code = "", status = "confirmed", evidence = "", notes = ""),
  programs = as.data.frame(stats::setNames(
    rep(list(character()), length(CEDAR_MAPPING_FILE_SPECS$programs)),
    CEDAR_MAPPING_FILE_SPECS$programs)),
  course_code_history = as.data.frame(stats::setNames(
    rep(list(character()), length(CEDAR_CODE_HISTORY_COLUMNS)), CEDAR_CODE_HISTORY_COLUMNS)),
  program_code_history = as.data.frame(stats::setNames(
    rep(list(character()), length(CEDAR_CODE_HISTORY_COLUMNS)), CEDAR_CODE_HISTORY_COLUMNS)),
  settings = data.frame(setting = character(), value = character())
)

# The same files as the loader reads them: the transform stores keys, and
# attach_unit() (R/branches/dims.R) resolves them at every start.
scaffold_dims <- build_cedar_dims(scaffold_mapping_files)

# HD01: the Student Holds report as parse-data.R stores it (student_holds),
# three pulls of three terms. A pull lists the whole hold history of the
# students registered in its term, so a hold repeats across pulls, each time
# as it stood that day.
#
#   pull  term    pulled      students
#   P1    202510  2026-11-20  HD-A, HD-B
#   P2    202580  2026-11-22  HD-A, HD-C
#   P3    202610  2026-11-22  HD-C          (the same day as P2)
#
#   H1  HD-A  AV  from 2025/01/10  open in P1, ended 2025/03/01 in P2
#             -> one row, as P2 saw it
#   H2  HD-A  BP  from 2025/02/01  in P1 only: gone from the student's later pull
#             -> one row, as P1 saw it, in_latest_pull FALSE
#   H3  HD-A  AV  from 2025/09/01  listed twice by P2, ended 2025/09/20 and open
#             -> two rows
#   H4  HD-B  BP  from 2025/04/15  in P1, the student's only pull; no
#             explanation, no office -> one row, in_latest_pull TRUE
#   H5  HD-C  RG  from 2025/08/20  open in P2, ended 2025/12/01 in P3
#             -> one row, as P3 saw it: the later term breaks the same-day tie
#
# 8 stored rows -> 6 holds; 3 with no end date (H2, H3's second, H4); 1 not in
# the student's latest pull (H2). Pulls: 202510 2 students 3 rows, 202580
# 2 students 4 rows, 202610 1 student 1 row. Major Code stands for the
# student's description on the report, which the table does not carry.
student_holds_hd01 <- tibble::tribble(
  ~ID,    ~`Academic Period Code`, ~`Hold Code`, ~Hold,                  ~`Hold Explanation`,             ~`Hold Originating Office Code`, ~`Hold Originating Office`, ~`Hold From Date`, ~`Hold To Date`, ~as_of_date,
  "HD-A", 202510L,                 "AV",         "Advisement",           "Mandatory Freshman Advisement", "UC",                            "University College",       "2025/01/10",      "2099/12/31",    "2026-11-20",
  "HD-A", 202510L,                 "BP",         "Bursar, Past Due Amt", "Payment Due",                   "BU",                            "Bursar",                   "2025/02/01",      "2099/12/31",    "2026-11-20",
  "HD-B", 202510L,                 "BP",         "Bursar, Past Due Amt", "",                              "",                              "",                         "2025/04/15",      "2099/12/31",    "2026-11-20",
  "HD-A", 202580L,                 "AV",         "Advisement",           "Mandatory Freshman Advisement", "UC",                            "University College",       "2025/01/10",      "2025/03/01",    "2026-11-22",
  "HD-A", 202580L,                 "AV",         "Advisement",           "Pre-Major Advisement",          "UC",                            "University College",       "2025/09/01",      "2025/09/20",    "2026-11-22",
  "HD-A", 202580L,                 "AV",         "Advisement",           "Pre-Major Advisement",          "UC",                            "University College",       "2025/09/01",      "2099/12/31",    "2026-11-22",
  "HD-C", 202580L,                 "RG",         "Registrar",            "Missing Transcript",            "RO",                            "Registrar",                "2025/08/20",      "2099/12/31",    "2026-11-22",
  "HD-C", 202610L,                 "RG",         "Registrar",            "Missing Transcript",            "RO",                            "Registrar",                "2025/08/20",      "2025/12/01",    "2026-11-22"
) %>%
  dplyr::mutate(`Hold User Creator` = "staff-1", `Major Code` = "HIST",
                as_of_date = as.Date(as_of_date))

# ── test-holds.R ────────────────────────────────────────────────────────────────

# HC01: a hold-code file as read_institution_file() returns it, and cedar_holds
# as the app keeps it (thin_cedar_holds()), two pulls.
#
#   file line  code  stops registering  kind     source
#   2          AV    TRUE               step     a URL
#   3          BP    blank              blank    blank   (undecided)
#   4          BA    FALSE              money    who said so
#   5          CR    TRUE               conduct  a URL   (in no pull)
#
#   pull  term    pulled
#   P1    202580  2026-11-20
#   P2    202610  2026-11-22
#
#   HC-1  AV  from 2025-01-10                counted
#   HC-1  BP  from 2025-02-01                counted
#   HC-1  AV  from 2027-01-05, pulled 2026-11-22: dated after its pull,
#             counted, left out of the years
#   HC-2  BP  from 2025-04-15                counted
#   HC-2  RG  from 2025-08-20                counted; RG is not in the file
#   HC-3  AV  from 2025-09-01, listed twice with two end dates: counts twice
#   HC-3  BA  from 2024-03-01, no longer in the student's latest pull: not counted
#
# AV 4 holds, 2 students, started 2025; BP 2 holds, 2 students; RG 1, 1;
# BA and CR none. 7 holds for 3 students as last seen; the codes not decided
# (BP, RG) hold 3 of them, on HC-1 and HC-2.
hold_codes_hc01 <- data.frame(
  hold_code = c("AV", "BP", "BA", "CR"),
  hold = c("Advisement", "Bursar, Past Due Amt", "Bursar, Transcript Hold", "Civil Rights Holds"),
  blocks_registration = c("TRUE", "", "FALSE", "TRUE"),
  kind = c("step", "", "money", "conduct"),
  source = c("https://registrar.example.edu/holds", "", "Registrar's office, 2026-11-01",
             "https://registrar.example.edu/holds"),
  note = c("", "Not on the registrar's page", "", ""),
  stringsAsFactors = FALSE)

cedar_holds_hc01 <- tibble::tribble(
  ~student_id, ~hold_code, ~hold,                     ~origin_office_code, ~origin_office, ~hold_from_date, ~hold_to_date, ~pull_term, ~as_of_date,  ~in_latest_pull,
  "HC-1",      "AV",       "Advisement",              "UC",                "Advisement",   "2025-01-10",    "2025-03-01",  202610L,    "2026-11-22", TRUE,
  "HC-1",      "BP",       "Bursar, Past Due Amt",    "BU",                "Bursar",       "2025-02-01",    "2099-12-31",  202610L,    "2026-11-22", TRUE,
  "HC-1",      "AV",       "Advisement",              "UC",                "Advisement",   "2027-01-05",    "2099-12-31",  202610L,    "2026-11-22", TRUE,
  "HC-2",      "BP",       "Bursar, Past Due Amt",    "BU",                "Bursar",       "2025-04-15",    "2025-05-01",  202580L,    "2026-11-20", TRUE,
  "HC-2",      "RG",       "Registrar",               "RO",                "Registrar",    "2025-08-20",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HC-3",      "AV",       "Advisement",              "UC",                "Advisement",   "2025-09-01",    "2025-09-20",  202610L,    "2026-11-22", TRUE,
  "HC-3",      "AV",       "Advisement",              "UC",                "Advisement",   "2025-09-01",    "2099-12-31",  202610L,    "2026-11-22", TRUE,
  "HC-3",      "BA",       "Bursar, Transcript Hold", "BU",                "Bursar",       "2024-03-01",    "2099-12-31",  202580L,    "2026-11-20", FALSE
) %>%
  dplyr::mutate(dplyr::across(c(hold_from_date, hold_to_date, as_of_date), as.Date),
                open_ended = hold_to_date == as.Date("2099-12-31"),
                .after = hold_to_date)
attr(cedar_holds_hc01, "pulls") <- tibble::tibble(
  pull_term = c(202580L, 202610L), as_of_date = as.Date(c("2026-11-20", "2026-11-22")),
  students = c(2L, 2L), rows = c(3L, 5L))

# HR01: holds and coming back (test-holds-leaving.R). Fall 2025 (202580) is
# the term read; Spring 2026's registration opened Monday 2025-11-03 and its
# classes began 2026-01-19 (section S1; S2 is a second-half section that
# begins 2026-03-16, and S9 has no start date).
#
#   hold_codes_hr01: AV TRUE step, BP TRUE money, BA FALSE money, CV blank
#   (undecided). ZZ is in no row.
#   Offices: BP and BA Bursar (BU), AV Advisement (AC), CV Student Health
#   (SH); ZZ none recorded.
#   terms_hr01: 202510 has no opening day; 202660 is Summer.
#   pulls: 202480 and 202580 on 2026-11-20; 202610 on 2026-03-01, before
#   Fall 2026's opening (2026-04-06).
#
#   Cells: A = GPA entering 3.0, 15 credits (3.0 to 3.49 · Under 30);
#          B = GPA entering 2.0, 45 credits (below 2.5 · 30 to 59);
#          C = no GPA entering, 0 credits (no GPA · Under 30)
#
#   id     cell  holds in force on 2025-11-03        group         back  registered for 202610
#   HR-01  A     BP to 2026-01-26                     blocking      yes   2026-01-27 (and 02-02)
#   HR-02  B     BP open                              blocking      no
#   HR-03  A     AV to 2025-11-10                     step          yes   2025-11-14
#   HR-04  A     none (AV ended 2025-11-01)           none          yes   2025-11-03 (a DR row 11-01)
#   HR-05  B     BA open                              not_blocking  no
#   HR-06  A     CV open                              undecided     yes   2025-11-06
#   HR-07  A     none (BP placed 2025-11-20)          none          yes   2025-11-05
#   HR-08  B     none                                 none          no
#   HR-09        degree that term                     left out: degree
#                (degrees_hr01 has its row; none falls between a fall and
#                the spring after it, so no one here finished between terms)
#   HR-10        graduate student                     not at the level, not counted
#   HR-11        return not observable                left out: not_observable
#   HR-12  A     BP open, withdrew from every course  blocking      no    (read apart)
#   HR-13  B     BP to 2025-11-05 and CV open         blocking      yes   2025-11-04, while BP was on
#   HR-14  A     ZZ open (not in the file)            undecided     yes   2025-11-10, in S9
#   HR-15  A     BP ending on 2025-11-03 itself       blocking      yes   2025-12-20
#   HR-16  A     BP to 2025-11-12                     blocking      yes   2025-11-25
#   HR-17  A*    none (AV, no longer in latest pull)  none          yes   2026-02-20, in S2  *timeline not valid
#   HR-19  C     BP to 2025-11-07                     blocking      yes   only a DW row: no date
#   HR-20        Fall 2024: Spring 2025 has no opening day       left out: no_opening
#   HR-21        Spring 2026: its pull predates Fall 2026's      left out: not_pulled
#   HR-22        Summer 2026                          not a regular term, not counted
#   HR-23  B     none                                 none          yes   2025-11-03
#   HR-24  B     none                                 none          yes   2026-01-20
#   HR-25        not enrolled                         not counted
#   HR-26 to HR-30  withdrew from every course        (read apart, below)
#
# A spring student awarded a degree in the summer is left out as "finished"
# (ISSUES I142); the test that reads one makes HR-08 such a student in its body.
#
# Counted 16 (not withdrawn): blocking 6 (5 back), undecided 2 (2), step 1
# (1), not_blocking 1 (0), none 6 (5).
#
# Withdrew from every course: 6, of whom HR-27 came back. The hold set
# against the withdrawal is the earliest of the holds of the student's group:
#
#   id     holds in force on 2025-11-03   group      withdrew (Fall 2025 rows)      the hold began
#   HR-12  BP from 2025-10-11             blocking   DW 10-25, DG 10-27 (DR 09-01)  before (the early drop is no withdrawal)
#   HR-26  BP from 2025-10-15             blocking   DW 10-15, DW 10-24             as they withdrew (on the first day)
#   HR-27  BP from 2025-10-30, AV 09-01   blocking   DW 10-15, DW 10-15             after (the step is not its group's hold)
#   HR-28  AV from 2025-09-01             step       DW 10-20, DW with no date      not dated (one row has no date)
#   HR-29  none                           none       DG 10-10                       nothing to set against it
#   HR-30  CV from 2025-10-20, ZZ 11-01   undecided  DW 10-10, DW 10-20             as they withdrew (on the last day; the
#                                                                                   earlier of its group's two holds is read)
#
# Blocking 3 (before 1, as they withdrew 1, after 1), undecided 1 (as they
# withdrew), step 1 (not dated), none 1; withdrawals dated for 5 of the 6.
# Left out: one each. Bands at min_band_n 2: blocking covers 5 (cells A and
# B; HR-19's cell C has no one without a hold), 80% back against 86.7%
# expected (A: 3 of 3 against 2 of 2; B: 1 of 2 against 2 of 3); not_blocking
# covers 1, 0% against 66.7%; HR-17 is not placed.
# Clearing, blocking: while in force 1 (HR-13), same or next day 1 (HR-01),
# within a month 1 (HR-16, 13 days), later 1 (HR-15, 47), no date 1 (HR-19);
# step: within a week 1 (HR-03). By code: BP 4 dated returners, 1 while on;
# AV 1, 0. Median days from the opening: blocking 34.5 (1, 22, 47, 85),
# undecided 5, step 11, not_blocking none back, none 1 (0, 0, 2, 78, 109).
#
# When they first registered, against the opening day and their own first
# class (within a week of the opening is to 2025-11-10):
#
#   blocking   HR-13 first week; HR-16 later (11-25); HR-15 the last 30 days
#              (12-20, thirty days before); HR-01 after it began; HR-19 no date
#   undecided  HR-06 first week; HR-14 no date (S9 has no start, so there is
#              no first class to read the registration against)
#   step       HR-03 later (11-14)
#   none       HR-04, HR-07, HR-23 first week; HR-24 after it began (the day
#              after S1's first day); HR-17 the last 30 days: registered a
#              month into the term, 24 days before S2 began
#
# When the hold ended, for those with a registration date: blocking, within
# a week of the opening 2 (HR-13, HR-15), later 1 (HR-16, 11-12), in their
# first two weeks of classes 1 (HR-01, the seventh day after S1 began); step,
# within a week of the opening 1. HR-01 registered late the day after the
# hold ended; HR-15 registered late 47 days after it had.
#
# attempts_hr01, Spring 2026 (hr01_edges: settled and graded). The students
# read are the eleven with a registration date and a first class:
#
#   id     group      registered     GPA coming in   graded courses    D, F or W
#   HR-04  none       first week     3.0             A, B              0 of 2 (its Fall 2025 F is another term's)
#   HR-07  none       first week     3.0             A, F              1 of 2
#   HR-23  none       first week     2.0             C, late drop      1 of 2
#   HR-17  none       last 30 days   not placed      A                 0 of 1
#   HR-24  none       after          2.0             F, D              2 of 2
#   HR-13  blocking   first week     2.0             B, C-             1 of 2
#   HR-16  blocking   later          3.0             A, A              0 of 2
#   HR-15  blocking   last 30 days   3.0             F, late drop      2 of 2
#   HR-01  blocking   after          3.0             F                 1 of 1 (its early drop and its audit are no attempt)
#   HR-06  undecided  first week     3.0             A                 0 of 1
#   HR-03  step       later          3.0             B                 0 of 1
#
# HR-14 has an A and is not read (no first class). None, first week: 2 of 6
# courses (33.3%) for 3 students; among GPA 3.0 to 3.49, 1 of 4 (25%) for 2;
# HR-23 is alone below 2.5, under min_n 2. Ten students are in a GPA band,
# HR-17 in none.
#
# registrations_hr01 also carries Fall 2026 (first day 2026-08-17): one
# student on priority day 2026-03-30, four on 2026-04-06, three on 04-07, a
# second row for one of them on 04-08, an early drop dated 03-23 and six on
# the first day itself; it opens 2026-04-06 (4 that day, of 8 dated before
# the first day). Spring 2025 is undated and has no opening day.
hold_codes_hr01 <- data.frame(
  hold_code = c("AV", "BP", "BA", "CV"),
  hold = c("Advisement", "Bursar, Past Due Amt", "Bursar, Transcript Hold", "COVID Vaccine"),
  blocks_registration = c("TRUE", "TRUE", "FALSE", ""),
  kind = c("step", "money", "money", "health"),
  source = c("https://registrar.example.edu/holds", "https://registrar.example.edu/holds",
             "https://registrar.example.edu/holds", ""),
  note = "", stringsAsFactors = FALSE)

terms_hr01 <- tibble::tibble(
  term = c(202480L, 202510L, 202580L, 202610L, 202660L, 202680L),
  is_regular = c(TRUE, TRUE, TRUE, TRUE, FALSE, TRUE),
  start_date = as.Date(c("2024-08-19", "2025-01-20", "2025-08-18", "2026-01-19", "2026-06-08", "2026-08-17")),
  registration_opens = as.Date(c("2024-04-08", NA, "2025-04-07", "2025-11-03", NA, "2026-04-06")))

student_terms_hr01 <- local({
  cell <- function(x) switch(x,
    A = c(quality_points = 36, graded_hours = 12, cumulative_quality_points = 72, cumulative_graded_hours = 24,
          unm_credits_entering = 15),
    B = c(quality_points = 36, graded_hours = 12, cumulative_quality_points = 60, cumulative_graded_hours = 24,
          unm_credits_entering = 45),
    C = c(quality_points = 36, graded_hours = 12, cumulative_quality_points = 36, cumulative_graded_hours = 12,
          unm_credits_entering = 0))
  rows <- tibble::tribble(
    ~student_id, ~term,   ~next_regular_term, ~student_level, ~enrolled, ~degree_awarded, ~return_observable, ~returned_next_regular_term, ~registered_courses, ~cell, ~timeline_valid,
    "HR-01",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-02",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               FALSE,                       4L,                  "B",   TRUE,
    "HR-03",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-04",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-05",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               FALSE,                       4L,                  "B",   TRUE,
    "HR-06",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-07",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-08",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               FALSE,                       4L,                  "B",   TRUE,
    "HR-09",     202580L, 202610L,            "UG",           TRUE,      TRUE,            TRUE,               FALSE,                       4L,                  "A",   TRUE,
    "HR-10",     202580L, 202610L,            "GR",           TRUE,      FALSE,           TRUE,               TRUE,                        3L,                  "A",   TRUE,
    "HR-11",     202580L, 202610L,            "UG",           TRUE,      FALSE,           FALSE,              NA,                          4L,                  "A",   TRUE,
    "HR-12",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               FALSE,                       0L,                  "A",   TRUE,
    "HR-13",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "B",   TRUE,
    "HR-14",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-15",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-16",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-17",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   FALSE,
    "HR-19",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "C",   TRUE,
    "HR-20",     202480L, 202510L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-21",     202610L, 202680L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "A",   TRUE,
    "HR-22",     202660L, 202680L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        2L,                  "A",   TRUE,
    "HR-23",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "B",   TRUE,
    "HR-24",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        4L,                  "B",   TRUE,
    "HR-25",     202580L, 202610L,            "UG",           FALSE,     FALSE,           TRUE,               FALSE,                       0L,                  "A",   TRUE,
    "HR-26",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               FALSE,                       0L,                  "A",   TRUE,
    "HR-27",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               TRUE,                        0L,                  "A",   TRUE,
    "HR-28",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               FALSE,                       0L,                  "B",   TRUE,
    "HR-29",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               FALSE,                       0L,                  "B",   TRUE,
    "HR-30",     202580L, 202610L,            "UG",           TRUE,      FALSE,           TRUE,               FALSE,                       0L,                  "A",   TRUE)
  values <- do.call(rbind, lapply(rows$cell, cell))
  # Colleges (`primary_college_code`): HR-04, HR-07, HR-09, HR-12, HR-13,
  # HR-15 and HR-16 major in EN, everyone else in AS. So EN's students who
  # could come back are blocking 3 (HR-13, HR-15, HR-16, all back) and none 2
  # (HR-04, HR-07, both back), with HR-12 apart (withdrew from every course)
  # and HR-09 left out (a degree); no EN student is in Fall 2024 or Spring
  # 2026, so EN has no term not read.
  dplyr::bind_cols(dplyr::select(rows, -cell), tibble::as_tibble(values)) %>%
    dplyr::mutate(cumulative_attempted_unm_credits = unm_credits_entering + 15,
                  primary_college_code = ifelse(student_id %in% c("HR-04", "HR-07", "HR-09", "HR-12", "HR-13", "HR-15",
                                                                  "HR-16"), "EN", "AS"))
})

degrees_hr01 <- tibble::tibble(student_id = "HR-09", term = 202580L, graduation_status = "Awarded")

cedar_holds_hr01 <- tibble::tribble(
  ~student_id, ~hold_code, ~hold_from_date, ~hold_to_date, ~pull_term, ~as_of_date,  ~in_latest_pull,
  "HR-01",     "BP",       "2025-10-11",    "2026-01-26",  202580L,    "2026-11-20", TRUE,
  "HR-02",     "BP",       "2025-10-11",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-03",     "AV",       "2025-09-01",    "2025-11-10",  202580L,    "2026-11-20", TRUE,
  "HR-04",     "AV",       "2025-09-01",    "2025-11-01",  202580L,    "2026-11-20", TRUE,
  "HR-05",     "BA",       "2025-10-01",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-06",     "CV",       "2025-11-01",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-07",     "BP",       "2025-11-20",    "2025-12-15",  202580L,    "2026-11-20", TRUE,
  "HR-10",     "BP",       "2025-10-11",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-12",     "BP",       "2025-10-11",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-13",     "BP",       "2025-10-11",    "2025-11-05",  202580L,    "2026-11-20", TRUE,
  "HR-13",     "CV",       "2025-11-01",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-14",     "ZZ",       "2025-10-20",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-15",     "BP",       "2025-10-11",    "2025-11-03",  202580L,    "2026-11-20", TRUE,
  "HR-16",     "BP",       "2025-10-11",    "2025-11-12",  202580L,    "2026-11-20", TRUE,
  "HR-17",     "AV",       "2025-09-01",    "2099-12-31",  202480L,    "2026-11-20", FALSE,
  "HR-19",     "BP",       "2025-10-11",    "2025-11-07",  202580L,    "2026-11-20", TRUE,
  "HR-26",     "BP",       "2025-10-15",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-27",     "BP",       "2025-10-30",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-27",     "AV",       "2025-09-01",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-28",     "AV",       "2025-09-01",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-30",     "CV",       "2025-10-20",    "2099-12-31",  202580L,    "2026-11-20", TRUE,
  "HR-30",     "ZZ",       "2025-11-01",    "2099-12-31",  202580L,    "2026-11-20", TRUE
) %>%
  dplyr::mutate(dplyr::across(c(hold_from_date, hold_to_date, as_of_date), as.Date),
                open_ended = hold_to_date == as.Date("2099-12-31"), .after = hold_to_date) %>%
  # Each code's office: ZZ was placed with none recorded.
  dplyr::mutate(origin_office_code = unname(c(BP = "BU", BA = "BU", AV = "AC", CV = "SH")[hold_code]),
                origin_office = unname(c(BU = "Bursar", AC = "Advisement", SH = "Student Health")[origin_office_code]),
                .after = hold_code)
attr(cedar_holds_hr01, "pulls") <- tibble::tibble(
  pull_term = c(202480L, 202580L, 202610L), as_of_date = as.Date(c("2026-11-20", "2026-11-20", "2026-03-01")),
  students = c(1L, 18L, 0L), rows = c(1L, 21L, 0L))

registrations_hr01 <- local({
  # Fall 2025, the term read: the rows of the six who withdrew from every
  # course (the table above).
  withdrew <- tibble::tribble(
    ~student_id, ~registration_status_code, ~registration_date,
    "HR-12", "DR", "2025-09-01",  "HR-12", "DW", "2025-10-25",  "HR-12", "DG", "2025-10-27",
    "HR-26", "DW", "2025-10-15",  "HR-26", "DW", "2025-10-24",
    "HR-27", "DW", "2025-10-15",  "HR-27", "DW", "2025-10-15",
    "HR-28", "DW", "2025-10-20",  "HR-28", "DW", NA,
    "HR-29", "DG", "2025-10-10",
    "HR-30", "DW", "2025-10-10",  "HR-30", "DW", "2025-10-20") %>%
    dplyr::mutate(term = 202580L)
  spring <- tibble::tribble(
    ~student_id, ~registration_status_code, ~registration_date, ~crn,
    "HR-01", "RE", "2026-01-27", "S1",  "HR-01", "RE", "2026-02-02", "S1",  "HR-03", "RE", "2025-11-14", "S1",
    "HR-04", "DR", "2025-11-01", "S1",  "HR-04", "RE", "2025-11-03", "S1",  "HR-06", "RE", "2025-11-06", "S1",
    "HR-07", "RE", "2025-11-05", "S1",  "HR-13", "RE", "2025-11-04", "S1",  "HR-14", "RE", "2025-11-10", "S9",
    "HR-15", "RE", "2025-12-20", "S1",  "HR-16", "RE", "2025-11-25", "S1",  "HR-17", "RE", "2026-02-20", "S2",
    "HR-19", "DW", "2026-02-10", "S1",  "HR-23", "RE", "2025-11-03", "S1",  "HR-24", "RE", "2026-01-20", "S1") %>%
    dplyr::mutate(term = 202610L)
  fall <- tibble::tibble(
    student_id = c("F-01", "F-02", "F-03", "F-04", "F-05", "F-06", "F-07", "F-08", "F-06", "F-09",
                   paste0("F-1", 0:5)),
    registration_status_code = c(rep("RE", 9), "DR", rep("RE", 6)),
    registration_date = c("2026-03-30", rep("2026-04-06", 4), rep("2026-04-07", 3), "2026-04-08", "2026-03-23",
                          rep("2026-08-17", 6)),
    crn = "F1") %>%
    dplyr::mutate(term = 202680L)
  undated <- tibble::tibble(student_id = c("S-01", "S-02"), registration_status_code = "RE",
                            registration_date = NA_character_, term = 202510L, crn = "P1")
  dplyr::bind_rows(dplyr::mutate(withdrew, crn = "W1"), spring, fall, undated) %>%
    dplyr::mutate(registration_date = as.Date(registration_date)) %>%
    dplyr::select(student_id, term, crn, registration_status_code, registration_date)
})

# Each section's first day. S1 is listed twice (a crosslisted pair's second
# listing a week later): a section begins on its earlier date.
section_starts_hr01 <- tibble::tibble(
  term = c(202610L, 202610L, 202610L, 202610L, 202680L),
  crn = c("S1", "S1", "S2", "S9", "F1"),
  start_date = as.Date(c("2026-01-26", "2026-01-19", "2026-03-16", NA, "2026-08-17")))

# Spring 2026's grades, and one of Fall 2025's (HR-04's F, which is not the
# term read): typed as the class list holds them and classified once, as
# build_attempts() does.
attempts_hr01 <- tibble::tribble(
  ~student_id, ~term,   ~registration_status_code, ~final_grade,
  "HR-04",     202580L, "RE",                      "F",
  "HR-04",     202610L, "RE",                      "A",
  "HR-04",     202610L, "RE",                      "B",
  "HR-07",     202610L, "RE",                      "A",
  "HR-07",     202610L, "RE",                      "F",
  "HR-23",     202610L, "RE",                      "C",
  "HR-23",     202610L, "DW",                      "W",
  "HR-17",     202610L, "RE",                      "A",
  "HR-24",     202610L, "RE",                      "F",
  "HR-24",     202610L, "RE",                      "D",
  "HR-13",     202610L, "RE",                      "B",
  "HR-13",     202610L, "RE",                      "C-",
  "HR-16",     202610L, "RE",                      "A",
  "HR-16",     202610L, "RE",                      "A",
  "HR-15",     202610L, "RE",                      "F",
  "HR-15",     202610L, "DW",                      "W",
  "HR-01",     202610L, "RE",                      "F",
  "HR-01",     202610L, "DR",                      "Drop",
  "HR-06",     202610L, "RE",                      "A",
  "HR-03",     202610L, "RE",                      "B",
  "HR-14",     202610L, "RE",                      "A")
attempts_hr01$outcome_category <- classify_attempt_outcomes(attempts_hr01)$outcome_category

# The HR01 payload the two tabs' view builders read (holds-leaving-view.R),
# at min_band_n 2 as above.
holds_leaving_hr01 <- build_holds_leaving(student_terms_hr01, cedar_holds_hr01, validate_hold_codes(hold_codes_hr01),
                                          terms_hr01, degrees_hr01, registrations_hr01, sections = section_starts_hr01,
                                          attempts = attempts_hr01,
                                          opt = list(level = "UG", min_band_n = 2L, min_n = 2L, data_edges = hr01_edges))

# HR02: HR01 with a second term read, for what is counted one term at a time
# (test-holds-leaving.R). Spring 2025 (202510) joins Fall 2025: Fall 2025's
# registration opened Monday 2025-04-07 and its classes began 2025-08-18
# (section G1), and the report was pulled for Spring 2025 on 2026-11-20. All
# six are in cell A (GPA entering 3.0, 15 credits).
#
#   id     holds in force on 2025-04-07   group     back  registered for 202580
#   HS-01  BP to 2025-08-10               blocking  yes   2025-08-12 (the last 30 days)
#   HS-02  BP open                        blocking  no
#   HS-03  none                           none      yes   2025-04-08 (first week)
#   HS-04  none                           none      no
#   HS-05  none                           none      yes   2025-08-20 (after it began)
#   HS-06  AV to 2025-04-20               step      yes   2025-04-22 (later)
#
# Term by term (min_band_n 2):
#                                     Spring 2025      Fall 2025 (HR01's)
#   could come back                   6                16
#   a hold that stops registering     2 (33.3%)        6 (37.5%)
#   a step only                       1 (16.7%)        1 (6.3%)
#   registered late, of those dated:
#     stops registering               1 of 1 (100%)    2 of 4 (50%)
#     a step only                     0 of 1           0 of 1
#     no hold                         1 of 2 (50%)     2 of 5 (40%)
#     gap, stops less no hold         +50.0            +10.0
#   came back, among students alike:
#     stops registering               1 of 2 (50%)     4 of 5 (80%)
#     students alike with no hold     66.7% (2 of 3)   86.7%
#     gap                             -16.7            -6.7
#
# Read as one term the cells mix the two terms' students: 5 of 7 (71.4%)
# against 76.2%, which neither term shows. A count that drops the term from
# its cells is seen there.
student_terms_hr02 <- dplyr::bind_rows(
  student_terms_hr01,
  student_terms_hr01 %>%
    dplyr::filter(student_id == "HR-04") %>%
    dplyr::slice(rep(1L, 6L)) %>%
    dplyr::mutate(student_id = paste0("HS-0", 1:6), term = 202510L, next_regular_term = 202580L,
                  returned_next_regular_term = c(TRUE, FALSE, TRUE, FALSE, TRUE, TRUE)))

cedar_holds_hr02 <- local({
  spring <- tibble::tribble(
    ~student_id, ~hold_code, ~hold_from_date, ~hold_to_date,
    "HS-01",     "BP",       "2025-03-01",    "2025-08-10",
    "HS-02",     "BP",       "2025-03-01",    "2099-12-31",
    "HS-06",     "AV",       "2025-03-01",    "2025-04-20") %>%
    dplyr::mutate(dplyr::across(c(hold_from_date, hold_to_date), as.Date),
                  open_ended = hold_to_date == as.Date("2099-12-31"), pull_term = 202510L,
                  as_of_date = as.Date("2026-11-20"), in_latest_pull = TRUE,
                  origin_office_code = unname(c(BP = "BU", AV = "AC")[hold_code]),
                  origin_office = unname(c(BU = "Bursar", AC = "Advisement")[origin_office_code]))
  holds <- dplyr::bind_rows(cedar_holds_hr01, spring[names(cedar_holds_hr01)])
  attr(holds, "pulls") <- dplyr::bind_rows(
    attr(cedar_holds_hr01, "pulls"),
    tibble::tibble(pull_term = 202510L, as_of_date = as.Date("2026-11-20"), students = 3L, rows = 3L)) %>%
    dplyr::arrange(pull_term)
  holds
})

registrations_hr02 <- dplyr::bind_rows(
  registrations_hr01,
  tibble::tibble(student_id = c("HS-01", "HS-03", "HS-05", "HS-06"), term = 202580L, crn = "G1",
                 registration_status_code = "RE",
                 registration_date = as.Date(c("2025-08-12", "2025-04-08", "2025-08-20", "2025-04-22"))))

section_starts_hr02 <- dplyr::bind_rows(
  section_starts_hr01,
  tibble::tibble(term = 202580L, crn = "G1", start_date = as.Date("2025-08-18")))

holds_leaving_hr02 <- build_holds_leaving(student_terms_hr02, cedar_holds_hr02, validate_hold_codes(hold_codes_hr01),
                                          terms_hr01, degrees_hr01, registrations_hr02, sections = section_starts_hr02,
                                          attempts = attempts_hr01,
                                          opt = list(level = "UG", min_band_n = 2L, min_n = 2L, data_edges = hr01_edges))

# ── test-report-specs.R ─────────────────────────────────────────────────────────

# A Student Holds export as xlsx2csv writes it: the report's title, a blank
# line, the column names on line 3, two holds, a blank line and the line
# saying when the report ran. The ID opens with a zero, which a numeric read
# would lose.
holds_export_lines <- c(
  "Active Student Holds,,,",
  ",,,",
  "ID,Student Full Name (LFMI),Hold Code,Hold From Date",
  "012345678,\"Lovelace, Ada\",AV,2025/01/10",
  "012345678,\"Lovelace, Ada\",BP,2025/02/01",
  ",,,",
  "\"s_student_holds ran on Nov 22, 2026  at 10.43.26\",,,",
  ",,,"
)

# The same export as three files the reader cannot take as written (I79). Read
# with fread() alone, each comes back looking like a report:
#   cut_inside_a_cell   the file ends part-way through a third hold's name, as
#                       a conversion that stops mid-file leaves it: the two
#                       holds above come back and the third is dropped.
#   cut_after_a_cell    it ends after the name: the third hold comes back as a
#                       row, its name split over two columns.
#   too_many_cells      a third hold's name has a comma and no quotes, so the
#                       line has one cell too many: the hold below it is lost.
holds_export_unreadable <- list(
  cut_inside_a_cell = c(holds_export_lines[1:5], "012345679,\"Hopper, Gr"),
  cut_after_a_cell = c(holds_export_lines[1:5], "012345679,\"Hopper, Grace\",A"),
  too_many_cells = c(
    holds_export_lines[1:5],
    "012345679,Hopper, Grace,AV,2025/03/01",
    "012345680,\"Franklin, Rosalind\",AV,2025/03/02",
    holds_export_lines[6:8]
  )
)

# ── test-dfw-dashboard.R ────────────────────────────────────────────────────────

# DF01's attempt table, built to its edges (graded through Fall 2022).
df_attempts <- keyed_attempts(test_students_df, df01_edges)

# Where each DF01 student stood when their term began, for the dashboard's
# class-standing lines (get_dfw_term_series(group_cols = "student_group")): in
# every section the odd-numbered students are in a first term here and the
# even-numbered are sophomores. A section's first `dfw` students hold its DFW
# grades, so of a section's d DFW grades ceiling(d / 2) are a first-term
# student's and floor(d / 2) a sophomore's. Each fall, lower division, 70
# attempts a standing (MATH 1220 ABQ 15, ENGL 1110 ABQ 20, MATH 1220 EA 15,
# PSYC 1110 ABQ 20):
#   fall   First term here                 Sophomore
#   2019   3 + 8 + 5 + 2 = 18 (25.7%)      3 + 4 + 5 + 2 = 14 (20.0%)
#   2020   6 + 5 + 5 + 8 = 24 (34.3%)      3 + 4 + 5 + 8 = 20 (28.6%)
#   2021   6 + 4 + 5 + 2 = 17 (24.3%)      6 + 2 + 5 + 2 = 15 (21.4%)
#   2022   8 + 3 + 5 + 8 = 24 (34.3%)      8 + 0 + 5 + 8 = 21 (30.0%)
# Fall 2022: each standing is half the attempts; first-term students hold 24
# of the 45 DFW grades (53.3%), sophomores 21 (46.7%). The one student with
# no number (DF_EARLY_DROP, never in a denominator) is a sophomore.
df_student_terms <- test_students_df %>%
  dplyr::distinct(student_id, term) %>%
  dplyr::mutate(
    first_term = grepl("[13579]$", student_id),
    student_classification = dplyr::if_else(first_term, NA_character_, "Sophomore"),
    classification_source = dplyr::if_else(first_term, "first_term_first_time", "previous_term")
  ) %>%
  dplyr::select(-first_term)


# WS01 (designed_test_data.R, which pins the values): the attempts to its
# edges; each seat's GPA timeline (30 earlier graded hours at the seat's GPA,
# then 12 this term; a first term has only this term's, so no GPA entering;
# X1's timeline is not valid; a first term is a first-time student, the
# rest sophomores, for By Classification); the first terms' high-school GPAs; and the
# declarations student_term_group_tables() reads, one row a student-term.
ws_attempts <- keyed_attempts(test_students_ws, df01_edges)
ws_student_terms <- local({
  rows <- tidyr::crossing(term = .ws_falls, .ws_seats) %>%
    dplyr::mutate(student_id = paste0("WS01-", seat, "-", term))
  prior_hours <- ifelse(is.na(rows$gpa), 0, 30)
  tibble::tibble(student_id = rows$student_id, term = rows$term, quality_points = 36, graded_hours = 12,
                 cumulative_quality_points = 36 + prior_hours * dplyr::coalesce(rows$gpa, 0),
                 cumulative_graded_hours = 12 + prior_hours, timeline_valid = rows$valid,
                 student_classification = ifelse(is.na(rows$gpa), NA_character_, "Sophomore"),
                 classification_source = ifelse(is.na(rows$gpa), "first_term_first_time", "previous_term"))
})
ws_applicants <- tidyr::crossing(term = .ws_falls, .ws_seats) %>%
  dplyr::filter(!is.na(hs)) %>%
  dplyr::transmute(student_id = paste0("WS01-", seat, "-", term), high_school_cum_gpa = hs)
ws_programs <- tidyr::crossing(term = .ws_falls, .ws_seats) %>%
  dplyr::transmute(
    student_id = paste0("WS01-", seat, "-", term), term,
    pell_eligible = seat %in% c(paste0("L", 1:6), "H1", "H2", paste0("F", 1:4), "X1"),
    first_gen = seat %in% paste0("F", 1:4),
    gender = "Female",
    ipeds_race = dplyr::case_when(grepl("^[LF]", seat) ~ "Hispanic", seat == "H8" ~ "Asian", TRUE ~ "White")
  )

# ── test-section-formats.R, test-course-formats.R ──────────────────────────────

# A format file as an institution writes it: which of its part-of-term codes
# is which length, and which of its delivery codes is which delivery. A blank
# code is a section with nothing recorded on that part.
section_formats_sf <- validate_section_formats(data.frame(
  axis = c("length", "length", "length", "length", "delivery", "delivery", "delivery", "delivery"),
  code = c("1", "1H", "2H", "", "ENH", "", "ONL", "HYB"),
  format = c("full", "first_half", "second_half", "other", "in_person", "in_person", "online", "hybrid"),
  program_only = "FALSE", note = "", stringsAsFactors = FALSE))

# attach_section_format()'s own input: five rows of a class list and the
# schedule beside them. CRN 10001 is a full-term in-person section in Fall
# 2020 and a second-half online one in Fall 2021 (a CRN is reused term to
# term, so a row finds its section by term and CRN together). 10002 has no
# delivery recorded, 10003 carries a part of term (XX) and a delivery (SL) the
# file does not hold, and 10004's row has no part of term and its section is
# on the schedule in another term only.
#   term    crn    length             delivery
#   202080  10001  Full term          In person
#   202180  10001  Second half        Online
#   202180  10002  First half         In person (blank)
#   202180  10003  Not classified XX  Not classified SL
#   202180  10004  Another calendar   Not classified (no schedule row)
sf01_rows <- tibble::tibble(
  term = c(202080L, 202180L, 202180L, 202180L, 202180L),
  crn = c("10001", "10001", "10002", "10003", "10004"),
  part_term = c("1", "2H", "1H", "XX", NA))
sf01_sections <- tibble::tibble(
  term = c(202080L, 202180L, 202180L, 202180L, 202280L),
  crn = c("10001", "10001", "10002", "10003", "10004"),
  delivery_method = c("ENH", "ONL", "", "SL", "ONL"))

# DF01 with a format on every section (Course Formats). Every fall:
#   MATH 1220 ABQ  a, b, c   full term    in person (ENH)
#   ENGL 1110 ABQ  a, b      full term    in person (ENH)
#   ENGL 1110 ABQ  c         second half  online (ONL)
#   ENGL 1110 ABQ  d         first half   online (ONL)
#   MATH 1220 EA   a         second half  online (ONL)
#   PSYC 1110 ABQ  a         full term    hybrid (HYB)
# Two gaps: Fall 2019's ENGL 1110 section d is not on the schedule, and Fall
# 2022's PSYC 1110 section carries SL, a code the file does not hold. Every
# other DF01 section (the rows outside the dashboard's scope) is full term
# and in person.
#
# Lower division, fall, DFW of attempts (the sections' counts are DF01's):
#   by length      2019          2020          2021          2022
#   Full term      16/90 17.8%   30/90 33.3%   20/90 22.2%   34/90 37.8%
#   Second half    13/40 32.5%   12/40 30.0%   11/40 27.5%   10/40 25.0%
#   First half      3/10          2/10          1/10          1/10   (under the floor of 30)
#   by delivery
#   In person      12/50 24.0%   14/50 28.0%   16/50 32.0%   18/50 36.0%
#   Online         13/40 32.5%   14/50 28.0%   12/50 24.0%   11/50 22.0%
#   Hybrid          4/40 10.0%   16/40 40.0%    4/40 10.0%   (none)
#   Not classified  3/10 (no schedule row)                   16/40 40.0% (SL)
# Fall 2022, both parts together: full term in person 18/50, full term not
# classified 16/40, second half online 10/40, first half online 1/10.
# Who: every section is half first-term students and half sophomores
# (df_student_terms). Where, Fall 2022: Arts and Sciences (MATH, PSYC) 100
# attempts, 70 full term and 30 second half; University College (ENGL) 40,
# 20 full term, 10 second half, 10 first half.
df_format_attempts <- df_attempts %>%
  dplyr::mutate(part_term = dplyr::case_when(
    subject_course == "ENGL 1110" & grepl("c$", crn) ~ "2H",
    subject_course == "ENGL 1110" & grepl("d$", crn) ~ "1H",
    subject_course == "MATH 1220" & campus == "EA" ~ "2H",
    TRUE ~ part_term))
df_format_sections <- df_attempts %>%
  dplyr::distinct(term, crn, subject_course, campus) %>%
  dplyr::mutate(delivery_method = dplyr::case_when(
    subject_course == "PSYC 1110" & term == 202280L ~ "SL",
    subject_course == "PSYC 1110" ~ "HYB",
    subject_course == "ENGL 1110" & grepl("[cd]$", crn) ~ "ONL",
    subject_course == "MATH 1220" & campus == "EA" ~ "ONL",
    TRUE ~ "ENH")) %>%
  dplyr::filter(!(subject_course == "ENGL 1110" & term == 201980L & grepl("d$", crn)))

# One cell of a comparison too large to multiply its counts as integers
# (standardize_rate(), I143): 60,000 students in the first group, 6,000 of
# them counted, against 300,000 with 60,000 counted. 60,000 x 60,000 is past
# R's integer limit; the rate expected of the first group is 20%.
standardize_large_cells <- tibble::tibble(cell = "all", group = c("focal", "reference"),
                                          n = c(60000L, 300000L), n_events = c(6000L, 60000L))

# standardized_gap_by()'s own input: two terms' cells, a group's students and
# events beside the other's. In Fall 2021 cell b's 4 in the second group are
# under a floor of 5, so its 10 are left out: 10 covered, 50% against 50%, a
# gap of 0 (standard error 100 x sqrt(0.0375) = 19.4). In Fall 2022 cell c
# alone: 4 covered, 25% against 50%, -25 (100 x sqrt(0.071875) = 26.8). With
# no floor Fall 2021 reads cell b too: 13 of 20 (65%) against 37.5%.
gap_by_cells <- tibble::tibble(term = c(202180L, 202180L, 202280L), cell = c("a", "b", "c"),
                               n_f = c(10L, 10L, 4L), k_f = c(5L, 8L, 1L), n_r = c(20L, 4L, 10L), k_r = c(10L, 1L, 5L))

# DF01's student-terms with a GPA coming in (the same course in two formats,
# test-course-format-comparison.R). A first-term student (odd number) has
# none; a sophomore numbered 02, 06 or 10 brings 2.2 (below 2.5), one
# numbered 04 or 08 brings 3.2 (3.0 to 3.49). Every term is 12 graded hours.
#
# Read by delivery, the online campus (EA) is paired with the main campus
# (ABQ), so two courses are taught both ways every fall: ENGL 1110 (a and b
# in person; c second half online; d first half online, with no schedule row
# in Fall 2019) and MATH 1220 (ABQ a, b, c in person; EA a second half
# online). PSYC 1110 is hybrid alone. Every online attempt is in a course
# also taught in person that term: 50 of 190 DFW (26.3%) against 30.0%
# expected. By term (online attempts, gap in points): 40, +10; 50, 0;
# 50, -8; 50, -14. Matched on standing and GPA too, at a floor of 5 in-person
# attempts a cell: ENGL 1110 has 4 sophomores at 3.0 to 3.49 in person a term,
# so its 14 online ones (2 in Fall 2019, 4 a fall after) are left out and 176
# are kept. No in-person section runs half a term, so holding the length the
# same keeps none. Over the four falls: MATH 1220 online 40 of 120, in person
# 43 of 120; ENGL 1110 online 10 of 70, in person 17 of 80.
#
# The same gap among one group of students at a time (online attempts, DFW,
# DFW expected at the in-person rate of the same group in each course). By
# standing: new students 95, 27, 32; sophomores 95, 23, 25. By GPA coming in:
# below 2.5 53, 15, 17.4; 3.0 to 3.49 28, 8, 7 (ENGL 1110's 14 left out, as
# above); none yet 95, 27, 32, the new students again.
#
# Read by length, each campus is its own: ENGL 1110 d (first half) and c
# (second half) against a and b, 80 attempts with 17 DFW; MATH 1220 EA has no
# full-term section on its campus.
#
# Each student's major (Which Majors Take Each), by section, every fall:
#   MATH 1220 EA a    (second half, online)   01-20 PSY, 21-30 FANT (pre-major)
#   ENGL 1110 ABQ c   (second half, online)   01-06 PSY, 07-10 HIST
#   ENGL 1110 ABQ d   (first half, online)    ANTH
#   MATH 1220 ABQ a-c (full term, in person)  BIOL
#   ENGL 1110 ABQ a-b (full term, in person)  ENGL
#   PSYC 1110 ABQ a   (full term, hybrid)     01-10 PSY, 11-20 ANTH, 21-40 none
# Every other DF01 student (outside the dashboard's scope) has none. Fall
# 2022 by length: full term 90 attempts (BIOL 30, ENGL 20, PSY 10, ANTH 10,
# none 20); second half 40 (PSY 26, FANT 10, HIST 4); first half 10, under
# the floor of 30. By delivery: in person 50 (BIOL 30, ENGL 20); online 50
# (PSY 26, ANTH 10, FANT 10, HIST 4); PSYC 1110's 40 are not classified.
df_format_student_terms <- local({
  number <- suppressWarnings(as.integer(sub(".*_", "", df_student_terms$student_id)))
  first <- df_student_terms$classification_source == "first_term_first_time"
  gpa <- dplyr::case_when(first ~ NA_real_, number %% 4L == 2L ~ 2.2, TRUE ~ 3.2)
  id <- df_student_terms$student_id
  section <- function(course, campus, sec) grepl(paste0("^DF_", course, "_", campus, "_[0-9]{6}_", sec, "_"), id)
  major <- dplyr::case_when(
    section("MATH1220", "EA", "a") & number <= 20L ~ "PSY",
    section("MATH1220", "EA", "a")                 ~ "FANT",
    section("ENGL1110", "ABQ", "c") & number <= 6L ~ "PSY",
    section("ENGL1110", "ABQ", "c")                ~ "HIST",
    section("ENGL1110", "ABQ", "d")                ~ "ANTH",
    section("MATH1220", "ABQ", "[abc]")            ~ "BIOL",
    section("ENGL1110", "ABQ", "[ab]")             ~ "ENGL",
    section("PSYC1110", "ABQ", "a") & number <= 10L ~ "PSY",
    section("PSYC1110", "ABQ", "a") & number <= 20L ~ "ANTH",
    TRUE ~ NA_character_)
  dplyr::mutate(df_student_terms, quality_points = 36, graded_hours = 12,
                cumulative_graded_hours = dplyr::if_else(first, 12, 36),
                cumulative_quality_points = dplyr::if_else(first, 36, 36 + 24 * gpa),
                timeline_valid = TRUE, primary_major_code = major, is_pre_major = major %in% "FANT")
})

# ── test-student-terms.R ────────────────────────────────────────────────────────

# SM01: the major each row's student held in the row's term
# (student_term_major()). M-1 is a History major in Fall 2020 and a Psychology
# major in Fall 2021, so a join on the student alone gives one of the two to
# both rows; M-2's code is blank in Fall 2021 and M-3's is NA, both no major
# on record; M-4 is a pre-major in Anthropology (FANT) in Fall 2021, and ZZZZ
# is a code programs.csv does not name. M-5 has a row but no student-term.
sm01 <- list(
  rows = tibble::tibble(student_id = c("M-1", "M-1", "M-2", "M-3", "M-4", "M-1"),
                        term = c(202080L, 202180L, 202180L, 202180L, 202180L, 202180L)),
  student_terms = tibble::tibble(student_id = c("M-1", "M-1", "M-2", "M-3", "M-4", "M-6"),
                                 term = c(202080L, 202180L, 202180L, 202180L, 202180L, 202180L),
                                 primary_major_code = c("HIST", "PSY", "", NA, "FANT", "ZZZZ")),
  orphan = tibble::tibble(student_id = "M-5", term = 202180L))

# ── test-population-groups.R ────────────────────────────────────────────────────

# A confirmed rename into a group program: HSCI (in no file) renamed NURS from
# Fall 2020, so a group listing NURS reaches HSCI's students too.
population_group_rename_successions <- data.frame(
  from_code = "HSCI", to_code = "NURS", effective_term = 202080L,
  stringsAsFactors = FALSE)

# ── test-return-rates.R ─────────────────────────────────────────────────────────

# EC01: two entering classes followed term by term (test-entering-class-retention.R).
# Fall 2019 is the table's first term, so EC-P (enrolled then and in Fall
# 2020) enters no class. The Fall 2020 class is six students:
#   EC-A  every term through Fall 2022
#   EC-B  through Fall 2021
#   EC-C  through Spring 2021
#   EC-D  Fall 2020 only
#   EC-E  away in Spring 2021, back in Fall 2021 only
#   EC-G  Fall 2020 and Spring 2021, awarded a degree in Spring 2021
# so 4 of 6 are here in Spring 2021 (A B C G), 4 in Fall 2021 (A B E, and G
# by degree), 2 in Spring 2022 (A G) and 2 in Fall 2022 (A G). The Fall 2021
# class is three: EC-F1 (to Spring 2022), EC-F2 (Fall 2021 only), EC-F3 (to
# Fall 2022), and EC-X, a graduate student, entering at another level: 2 of 3
# in Spring 2022, 1 of 3 in Fall 2022. Settled through Fall 2022. EC-S (below)
# first enrolls in Summer 2021, so by first enrolled term is a summer entrant.
# Pace (15 credits a term for four years, 10 for six), read before each
# target term begins. Fall 2020 class, everyone new at the level (A B C D E G):
#   Spring 2021 (step 1)  A 15, C 15: four-year; B 9: slower; G: degree;
#                         D, E: gone
#   Fall 2021 (step 2)    A 30: four-year; B 18: slower; E 15: slower (back
#                         after a term away); G: degree; C, D: gone
#   Spring 2022 (step 3)  A 45: four-year; G: degree; four gone
# Fall 2021 class (F1 F2 F3 S, by first enrolled term S is a summer entrant
# and not in it): Spring 2022  F1 15: four-year; F3 12: six-year; F2: gone.
#   Fall 2022  F3 15 of 20 for six years: slower; F1, F2: gone.
# Colleges (`primary_college_code`): EC-A, B and C enter majoring in AS and
# EC-D, E and G in EN; EC-A moves to EN from Fall 2021. Everyone else is AS.
# So the Fall 2020 class is AS's A B C (3, 2, 1, 1 here) and EN's D E G (1,
# 2, 1, 1), which add to the class's 4, 4, 2, 2.
ec01 <- local({
  terms <- list(
    `EC-P` = c(201980L, 202080L),
    `EC-A` = c(202080L, 202110L, 202180L, 202210L, 202280L),
    `EC-B` = c(202080L, 202110L, 202180L),
    `EC-C` = c(202080L, 202110L),
    `EC-D` = 202080L,
    `EC-E` = c(202080L, 202180L),
    `EC-G` = c(202080L, 202110L),
    `EC-F1` = c(202180L, 202210L),
    `EC-F2` = 202180L,
    `EC-F3` = c(202180L, 202210L, 202280L),
    `EC-X` = c(202180L, 202210L)
  )
  student_terms <- dplyr::bind_rows(lapply(names(terms), function(id) tibble::tibble(
    student_id = id, term = terms[[id]], enrolled = TRUE,
    student_level = if (id == "EC-X") "GR" else "UG", student_campus = "ABQ",
    student_classification = if (id == "EC-E") "Sophomore, 2nd Yr" else "Freshman, 1st Yr, 1st Sem",
    primary_college_code = if (id %in% c("EC-D", "EC-E", "EC-G") || (id == "EC-A")) "EN" else "AS"))) %>%
    # EC-A entered majoring in AS.
    dplyr::mutate(primary_college_code = dplyr::if_else(student_id == "EC-A" & term < 202180L, "AS",
                                                        primary_college_code))
  # Who the record calls new, in the declarations table's shape. First-time in
  # Fall 2020: A, B, C, D (E is a new transfer, G is not called new). EC-P is
  # called first-time in Fall 2019, the table's first term. EC-S starts in
  # Summer 2021 and is enrolled that fall: a member of the Fall 2021 class
  # with F1, F2 and F3, part-time where they are full-time, and gone after it.
  # EC-N is called first-time in Fall 2021 and never enrolled.
  student_terms <- dplyr::bind_rows(
    student_terms %>% dplyr::mutate(time_status = "FT"),
    tibble::tibble(student_id = "EC-S", term = c(202160L, 202180L), enrolled = TRUE, student_level = "UG",
                   student_campus = "ABQ", student_classification = "Freshman, 1st Yr, 1st Sem", time_status = "PT",
                   primary_college_code = "AS"))
  programs <- tibble::tibble(
    student_id = c("EC-P", "EC-A", "EC-B", "EC-C", "EC-D", "EC-E", "EC-F1", "EC-F2", "EC-F3", "EC-S", "EC-N", "EC-A"),
    term = c(201980L, rep(202080L, 5), rep(202180L, 3), 202160L, 202180L, 202110L),
    student_population = c(rep("First Time/Beginning Freshman", 5), "New Transfer from NM Inst",
                           rep("First Time/Beginning Freshman", 3), "Summer First Time/Beg Freshman",
                           "First Time/Beginning Freshman", "Continuing")) %>%
    # EC-E, the new transfer, brought 45 credits; no one else brought any.
    dplyr::mutate(student_level = "Undergraduate", inst_credits_attempted = 15,
                  overall_credits_attempted = dplyr::if_else(student_id == "EC-E", 60, 15))
  # Credits completed each enrolled term, and the running total. EC-A 15 a
  # term; EC-B 9 a term; EC-F3 12 then 3 then 15; everyone else 15. EC-P's
  # first term is the table's first, so their running total is not whole.
  per_term <- function(id, k) if (id == "EC-B") 9 else if (id == "EC-F3") c(12, 3, 15)[k] else 15
  student_terms <- student_terms %>%
    dplyr::arrange(student_id, term) %>%
    dplyr::group_by(student_id) %>%
    dplyr::mutate(completed_unm_credits = mapply(per_term, student_id, dplyr::row_number()),
                  cumulative_completed_unm_credits = cumsum(completed_unm_credits),
                  # Everything attempted was completed.
                  cumulative_attempted_unm_credits = cumulative_completed_unm_credits,
                  unm_credits_entering = cumulative_attempted_unm_credits - completed_unm_credits,
                  timeline_valid = student_id != "EC-P") %>%
    dplyr::ungroup()
  list(student_terms = student_terms, programs = programs,
       degrees = tibble::tibble(student_id = "EC-G", term = 202110L),
       edges = list(last_enrolled_complete = 202280L, last_graded = 202280L, last_degree = 202280L))
})

# XC01: undergraduates whose last term is behind them (test-exit-credits.R).
# Enrollment is settled and degrees are posted through Fall 2022. ABQ unless
# said. Each student's last term, and what the declarations table stamped on it:
#   X-A  Spring 2021; 100 earned, 110 attempted, GPA 2.5, Pell; two
#        declarations that term, stamped alike. 90 to 104.
#   X-B  Spring 2021; 108 earned, 150 attempted, GPA 1.8, pulled 2021-03-01,
#        before the term's grades posted: the term's own 12 completed and 12
#        attempted credits are added. 120 earned, 162 attempted: below the floor, past
#        the ceiling. 120 or more.
#   X-C  Fall 2020; 20 earned, GPA 3.0, Pell never recorded. Under 30.
#   X-D  Spring 2021, a degree that term: not gone.
#   X-E  Spring 2022: its second regular term after is past the edge. Not judged.
#   X-F  Fall 2022, still enrolled. Not judged.
#   X-G  an undergraduate in Fall 2020, a graduate student in Fall 2021: the
#        last term is another level's.
#   X-H  Spring 2021, no declaration row that term. Not recorded.
#   X-I  Spring 2021, home campus EA; 65 earned, GPA 2.0 (at the floor, not
#        under it). 60 to 89.
#   X-J  Spring 2020, away, back in Spring 2021 and gone; 118 earned, no GPA.
#        105 to 119. The Spring 2021 record was pulled 2021-06-01: after the
#        term's grades posted and before Fall 2021 began, so it already holds
#        the term and nothing is added (I108).
#   X-K  Spring 2021; 125 earned; a degree dated Spring 2023, past the degree
#        edge, so not yet a degree. 120 or more.
# Eight judged last terms: one with a degree, seven left. X-B and X-K are
# History majors, the rest Anthropology; every one in college AS. X-J was a
# History major in Spring 2020 and left an Anthropology major: a department
# reads the last term's. Department codes are the majors' own (HIST, ANTH).
# Programs that term: X-B and X-K BA-HIST-AS, X-J BA-ANTH-AS, the rest the
# Anthropology pre-major BA-FANT-AS. X-A brought 60 of their credits from
# elsewhere; everyone else earned all of theirs here.
# Two degree plans (`boards`), and what the four students who left with 90
# credits or more did in the courses each names (`attempts`):
#   hist-ba  HIST 1101 (the course HIST 101, renumbered): X-B passed it; X-K
#              failed it at ABQ and passed it at EA under the new number.
#            HIST 201 + HIST 201L, required together, a row each: X-B
#              passed the lecture and failed the lab; X-K took neither.
#            HIST 900: its first grade is in Fall 2022, after the latest last
#              term here (not readable).
#            one open choice tile (not read).
#   anth-ba  ANTH 101: X-A failed it (tried); X-J dropped it early (none).
# X-A also passed HIST 1101, which is not in their plan, and X-C (under 30
# credits) passed ANTH 101. X-D, who finished under the Anthropology plan, is
# who the students who left are set against: X-D failed ANTH 101 in Fall 2020
# and passed it in Spring 2021, so failed it once and passed it.
xc01 <- local({
  last <- c(`X-A` = 202110L, `X-B` = 202110L, `X-C` = 202080L, `X-D` = 202110L, `X-E` = 202210L,
            `X-F` = 202280L, `X-H` = 202110L, `X-I` = 202110L, `X-J` = 202110L, `X-K` = 202110L)
  row <- function(id, term, level = "UG", major = if (id %in% c("X-K", "X-B")) "HIST" else "ANTH") tibble::tibble(
    student_id = id, term = term, enrolled = TRUE, student_level = level,
    student_campus = if (id == "X-I") "EA" else "ABQ",
    primary_major_code = major, primary_dept_code = major, primary_college_code = "AS",
    is_pre_major = FALSE, completed_unm_credits = 12, attempted_unm_credits = 12,
    # No one here is called first-time, so the page's entering classes are empty,
    # and no one's attempted credits come near the ceiling.
    cumulative_completed_unm_credits = 12, timeline_valid = TRUE,
    unm_credits_entering = 0, cumulative_attempted_unm_credits = 12)
  student_terms <- dplyr::bind_rows(
    lapply(names(last), function(id) row(id, last[[id]])),
    row("X-J", 202010L, major = "HIST"), row("X-G", 202080L), row("X-G", 202180L, "GR"))
  stamp <- function(id, term, earned, attempted, gpa, pell, as_of = "2022-06-01",
                    program = if (id %in% c("X-K", "X-B")) "BA-HIST-AS" else if (id == "X-J") "BA-ANTH-AS"
                              else "BA-FANT-AS") tibble::tibble(
    student_id = id, term = term, student_population = "Continuing", student_level = "Undergraduate",
    program_code = program, program_type = "Major", dept_code = if (program == "BA-HIST-AS") "HIST" else "ANTH",
    # X-A brought 60 credits from elsewhere; everyone else earned all of theirs here.
    inst_credits_earned = if (id == "X-A") earned - 60 else earned, overall_credits_earned = earned,
    overall_credits_attempted = attempted, inst_credits_attempted = attempted, inst_gpa = gpa, pell_eligible = pell,
    as_of_date = as.Date(as_of))
  programs <- dplyr::bind_rows(
    stamp("X-A", 202110L, 100, 110, 2.5, TRUE), stamp("X-A", 202110L, 100, 110, 2.5, TRUE),
    stamp("X-B", 202110L, 108, 150, 1.8, FALSE, "2021-03-01"),
    stamp("X-C", 202080L, 20, 24, 3.0, NA),
    stamp("X-D", 202110L, 121, 125, 3.1, FALSE),
    stamp("X-I", 202110L, 65, 70, 2.0, FALSE),
    stamp("X-J", 202010L, 90, 95, 2.2, TRUE, program = "BA-HIST-AS"),
    stamp("X-J", 202110L, 118, 120, NA, FALSE, "2021-06-01"),
    stamp("X-K", 202110L, 125, 130, 3.2, TRUE))
  list(
    student_terms = student_terms, programs = programs,
    degrees = tibble::tibble(student_id = c("X-D", "X-K"), term = c(202110L, 202310L)),
    terms = tibble::tibble(term = c(202080L, 202110L, 202180L, 202210L, 202280L),
                           start_date = as.Date(c("2020-08-17", "2021-01-19", "2021-08-23",
                                                  "2022-01-18", "2022-08-22")),
                           end_date = as.Date(c("2020-12-12", "2021-05-15", "2021-12-18",
                                                "2022-05-14", "2022-12-17"))),
    attempts = tibble::tribble(
      ~student_id, ~term,   ~campus, ~subject_course, ~listed_code, ~outcome,
      "X-B",       202080L, "ABQ",   "HIST 101",      "HIST 101",   "pass",
      "X-B",       202080L, "ABQ",   "HIST 201",      "HIST 201",   "pass",
      "X-B",       202080L, "ABQ",   "HIST 201L",     "HIST 201L",  "dfw",
      "X-K",       202080L, "ABQ",   "HIST 101",      "HIST 101",   "dfw",
      "X-K",       202110L, "EA",    "HIST 101",      "HIST 1101",  "pass",
      "X-A",       202080L, "ABQ",   "ANTH 101",      "ANTH 101",   "dfw",
      "X-A",       202080L, "ABQ",   "HIST 101",      "HIST 101",   "pass",
      "X-J",       202010L, "ABQ",   "ANTH 101",      "ANTH 101",   NA,
      "X-C",       202080L, "ABQ",   "ANTH 101",      "ANTH 101",   "pass",
      "X-D",       202080L, "ABQ",   "ANTH 101",      "ANTH 101",   "dfw",
      "X-D",       202110L, "ABQ",   "ANTH 101",      "ANTH 101",   "pass",
      "X-F",       202280L, "ABQ",   "HIST 900",      "HIST 900",   "pass") %>%
      # Each course's department and level, as cedar_attempts carries them.
      dplyr::mutate(department = sub(" .*", "", subject_course), level = "lower"),
    boards = list(
      catalog = list(
        catalogs = tibble::tibble(catalog_id = c("hist-ba", "anth-ba"),
                                  degree_label = c("History B.A.", "Anthropology B.A.")),
        program_codes = tibble::tibble(
          catalog_id = c("hist-ba", "hist-ba", "anth-ba", "anth-ba"),
          program_code = c("BA-HIST-AS", "BA-FHIS-AS", "BA-ANTH-AS", "BA-FANT-AS"),
          is_pre_major = c(FALSE, TRUE, FALSE, TRUE))),
      roadmaps = list(
        nodes = tibble::tribble(
          ~catalog_id, ~node_id,  ~track, ~kind,         ~code,              ~title,              ~semester,
          "hist-ba",   "survey",  "main", "major",       "HIST 1101",        "Survey",            1L,
          "hist-ba",   "methods", "main", "major",       "HIST 201 + 201L",  "Methods and lab",   3L,
          "hist-ba",   "new",     "main", "major",       "HIST 900",         "New seminar",       7L,
          "hist-ba",   "upper",   "main", "choice",      "HIST 300-499",     "Upper-level",       5L,
          "hist-ba",   "prep",    "main", "preparation", "HIST 100",         "Preparation",       1L,
          "anth-ba",   "intro",   "main", "major",       "ANTH 101",         "Introduction",      1L,
          "*",         "math",    "math", "support",     "MATH 101",         "Math",              1L),
        courses = tibble::tribble(
          ~catalog_id, ~node_id,  ~subject_course,
          "hist-ba",   "survey",  "HIST 1101",
          "hist-ba",   "methods", "HIST 201",
          "hist-ba",   "methods", "HIST 201L",
          "hist-ba",   "new",     "HIST 900",
          "hist-ba",   "prep",    "HIST 100",
          "anth-ba",   "intro",   "ANTH 101",
          "*",         "math",    "MATH 101"),
        options = tibble::tibble(catalog_id = character(), node_id = character()))),
    edges = list(last_enrolled_complete = 202280L, last_graded = 202280L, last_degree = 202280L),
    # Undergraduates, no small-cell guard, read through those edges.
    opt = list(student_level = "UG", min_n = 1L,
               data_edges = list(last_enrolled_complete = 202280L, last_graded = 202280L,
                                 last_degree = 202280L)))
})

# MT01: students entering Undecided, followed semester by semester
# (test-major-tenure.R). The data begin in Spring 2020; settled and degrees
# posted through Spring 2022. Each student's enrolled terms and major:
#   M-A  Fall 2020 UNDC, Spring 2021 UNDC, Fall 2021 HIST, Spring 2022 HIST.
#   M-B  Fall 2020 UNDC, away Spring 2021, Fall 2021 UNDC, away Spring 2022.
#   M-C  Fall 2020 UNDC, Spring 2021 BIOL, a degree in Fall 2021.
#   M-D  enters Fall 2021: UNDC, Spring 2022 UNDC. Two steps can be read.
#   M-E  UNDC in Spring 2020, when the data begin: no entry to count from.
#   M-F  Fall 2020 UNDC, Spring 2021 enrolled with no major on record, then away.
# How the record says each arrived, in the term they entered (`programs`):
#   M-A and M-D first-time, M-B a new transfer; M-C continuing and M-F
#   readmitted, so already at UNM.
mt01 <- local({
  row <- function(id, term, major) tibble::tibble(student_id = id, term = term, enrolled = TRUE, primary_major_code = major)
  list(
    population = tibble::tibble(student_id = c("M-A", "M-B", "M-C", "M-D", "M-E", "M-F"), population_label = "Undecided",
                                first_unit_term = c(202080L, 202080L, 202080L, 202180L, 202010L, 202080L)),
    student_terms = dplyr::bind_rows(
      row("M-A", 202080L, "UNDC"), row("M-A", 202110L, "UNDC"), row("M-A", 202180L, "HIST"), row("M-A", 202210L, "HIST"),
      row("M-B", 202080L, "UNDC"), row("M-B", 202180L, "UNDC"),
      row("M-C", 202080L, "UNDC"), row("M-C", 202110L, "BIOL"), row("M-C", 202180L, "BIOL"),
      row("M-D", 202180L, "UNDC"), row("M-D", 202210L, "UNDC"),
      row("M-E", 202010L, "UNDC"), row("M-E", 202080L, "UNDC"),
      row("M-F", 202080L, "UNDC"), row("M-F", 202110L, NA_character_)),
    degrees = tibble::tibble(student_id = "M-C", term = 202180L),
    programs = tibble::tibble(
      student_id = c("M-A", "M-B", "M-C", "M-D", "M-F", "M-A"),
      term = c(202080L, 202080L, 202080L, 202180L, 202080L, 202110L),
      student_population = c("First Time/Beginning Freshman", "New Transfer from NM Inst", "Continuing",
                             "First Time/Beginning Freshman", "Readmit", "Continuing")),
    opt = list(program_codes = "UNDC", n_terms = 3L,
               data_edges = list(last_enrolled_complete = 202210L, last_degree = 202210L)))
})

# ST_L (test-student-terms.R, ISSUES I151): one student in Spring 2020 whose
# late withdrawals span two campuses. ENGL 1110 withdrawn late on ABQ and on
# EA is one course withdrawn (3 credits, once); MATH 1215 withdrawn late on EA
# but still registered on ABQ is a registered course, never a withdrawal.
# Attempted 6 (MATH 3 + ENGL 3), withdrawn 3, one late withdrawal. Their
# sections are not in the schedule, so each keeps the class list's 3 credits.
st_late_campuses <- local({
  on_ea <- function(row) dplyr::mutate(row, campus = "EA", crn = paste0(crn, "EA"),
                                       enrollment_id = paste0(enrollment_id, "-EA"))
  dplyr::bind_rows(
    .st_row("ST_L", 202010L, "ENGL 1110", "DW"),
    on_ea(.st_row("ST_L", 202010L, "ENGL 1110", "DW")),
    .st_row("ST_L", 202010L, "MATH 1215", "RE", "B"),
    on_ea(.st_row("ST_L", 202010L, "MATH 1215", "DW"))
  )
})

# ST01's degree plan (test-dept-report.R, Courses Taken): History B.A., keyed
# on Banner's BA-HIST-AS, which the declarations give major code HIST. It
# names HIST 1110 and MATH 1215 as required; its upper-level choice names no
# course. Anthropology's plan belongs to no HIST major and is not read.
st01_plan <- list(
  programs = tibble::tibble(major_code = c("HIST", "ANTH"), program_code = c("BA-HIST-AS", "BA-ANTH-AS")),
  boards = list(
    catalog = list(
      catalogs = tibble::tibble(catalog_id = c("hist-ba", "anth-ba"),
                                degree_label = c("History B.A.", "Anthropology B.A.")),
      program_codes = tibble::tibble(catalog_id = c("hist-ba", "anth-ba"),
                                     program_code = c("BA-HIST-AS", "BA-ANTH-AS"), is_pre_major = FALSE)),
    roadmaps = list(
      nodes = tibble::tribble(
        ~catalog_id, ~node_id, ~track, ~kind,    ~code,          ~title,        ~semester,
        "hist-ba",   "survey", "main", "major",  "HIST 1110",    "Survey",      1L,
        "hist-ba",   "math",   "main", "major",  "MATH 1215",    "Math",        1L,
        "hist-ba",   "upper",  "main", "choice", "HIST 300-499", "Upper-level", 5L,
        "anth-ba",   "intro",  "main", "major",  "ENGL 1110",    "Composition", 1L),
      courses = tibble::tribble(
        ~catalog_id, ~node_id, ~subject_course,
        "hist-ba",   "survey", "HIST 1110",
        "hist-ba",   "math",   "MATH 1215",
        "anth-ba",   "intro",  "ENGL 1110"),
      options = tibble::tibble(catalog_id = character(), node_id = character()))))

# ST01's plan with its choices' options listed (test-pathways-helpers.R, the
# course grid's plan row). The upper-level choice lists HIST 300, POLS 300
# and MATH 1215, which the plan also requires outright; a math-track route,
# not the plan's own track, lists MATH 1220. Read with options: HIST 1110
# and MATH 1215 required, HIST 300 and POLS 300 one of a choice, MATH 1220 not
# named.
st01_plan_options <- local({
  boards <- st01_plan$boards
  boards$roadmaps$nodes <- dplyr::bind_rows(boards$roadmaps$nodes, tibble::tibble(
    catalog_id = "hist-ba", node_id = "route", track = "math", kind = "choice", code = "MATH",
    title = "Math route", semester = 1L))
  boards$roadmaps$options <- tibble::tribble(
    ~catalog_id, ~node_id, ~subject_course,
    "hist-ba",   "upper",  "HIST 300",
    "hist-ba",   "upper",  "POLS 300",
    "hist-ba",   "upper",  "MATH 1215",
    "hist-ba",   "route",  "MATH 1220")
  list(programs = st01_plan$programs, boards = boards)
})

# CC01: undergraduates reaching a credit line with no degree
# (test-credit-crossings.R). Settled, graded and degrees posted through Fall
# 2022. ABQ undergraduates in college AS unless said. Credit from elsewhere
# (earned from elsewhere in braces where it differs), then the running
# attempted credits here after each enrolled term (completed here in
# brackets where it differs):
#   C-A  120 {60} elsewhere; 15, 30, 45 [36] in Fall 2020, Spring 2021, Fall
#        2021: passes 160 attempted in Fall 2021 at 165 (9 not completed), and
#        reaches 90 earned in Spring 2021 (60 + 30). Enrolled Spring 2022,
#        awarded a degree that term.
#   C-B  none elsewhere; 60, 120, 165 [150]: passes in Fall 2021 (15 not
#        completed); reaches 90 earned in Spring 2021. Enrolled Spring and
#        Fall 2022, no degree.
#   C-C  150 elsewhere; 12 in Fall 2021: passes at 162, awarded a degree that term.
#   C-D  150 elsewhere; 15 in Spring 2022: passes at 165, then not enrolled.
#        College EN.
#   C-I  150 elsewhere; 12 in Fall 2022: passes in the last settled term.
#   C-E  170 elsewhere: already past in their first term.
#   C-F  a record that began before the class lists: not readable.
#   C-G  awarded a degree in Fall 2020, passes in Fall 2021: a second degree.
#        Reaches 90 earned in Fall 2020, the term of that degree.
#   C-H  a graduate student passing in Fall 2021: another level.
#   C-J  10 elsewhere; 15, 30: never near.
# 160 attempted: five pass, three in Fall 2021, one in Spring 2022, one in
# Fall 2022. 90 earned: three reach it (C-G in Fall 2020, C-A and C-B in
# Spring 2021); C-C, C-D, C-E and C-I brought it with them.
# Departments: HIST, but C-D's is ME (in EN) and C-B's first term, Fall 2020,
# is filed under ANTH: a department reads the term the line was reached.
cc01 <- local({
  row <- function(id, term, after, completed = after, level = "UG", valid = TRUE, college = "AS",
                  dept = "HIST") tibble::tibble(
    student_id = id, term = term, enrolled = TRUE, student_level = level, student_campus = "ABQ",
    primary_major_code = dept, primary_dept_code = dept, primary_college_code = college,
    cumulative_attempted_unm_credits = after,
    cumulative_completed_unm_credits = completed, timeline_valid = valid)
  student_terms <- dplyr::bind_rows(
    row("C-A", 202080L, 15), row("C-A", 202110L, 30), row("C-A", 202180L, 45, 36), row("C-A", 202210L, 60, 51),
    row("C-B", 202080L, 60, dept = "ANTH"), row("C-B", 202110L, 120), row("C-B", 202180L, 165, 150),
    row("C-B", 202210L, 180, 165), row("C-B", 202280L, 195, 180),
    row("C-C", 202180L, 12), row("C-D", 202210L, 15, college = "EN", dept = "ME"), row("C-I", 202280L, 12),
    row("C-E", 202180L, 12), row("C-F", 202180L, 170, valid = FALSE),
    row("C-G", 202080L, 150), row("C-G", 202180L, 165),
    row("C-H", 202180L, 165, level = "GR"),
    row("C-J", 202080L, 15), row("C-J", 202110L, 30)) %>%
    dplyr::group_by(student_id) %>%
    dplyr::mutate(unm_credits_entering = dplyr::lag(cumulative_attempted_unm_credits, default = 0),
                  completed_unm_credits = cumulative_completed_unm_credits -
                    dplyr::lag(cumulative_completed_unm_credits, default = 0)) %>%
    dplyr::ungroup()
  elsewhere <- c(`C-A` = 120, `C-B` = 0, `C-C` = 150, `C-D` = 150, `C-I` = 150, `C-E` = 170, `C-F` = 0,
                 `C-G` = 0, `C-H` = 0, `C-J` = 10)
  earned_elsewhere <- replace(elsewhere, "C-A", 60)
  list(student_terms = student_terms,
       programs = tibble::tibble(student_id = names(elsewhere), student_level = "Undergraduate",
                                 inst_credits_attempted = 30,
                                 overall_credits_attempted = 30 + unname(elsewhere), inst_credits_earned = 30,
                                 overall_credits_earned = 30 + unname(earned_elsewhere)),
       degrees = tibble::tibble(student_id = c("C-A", "C-C", "C-G"), term = c(202210L, 202180L, 202080L)),
       opt = list(student_level = "UG", campus = "ABQ",
                  data_edges = list(last_enrolled_complete = 202280L, last_graded = 202280L,
                                    last_degree = 202280L)))
})

# RR01: four falls (202080, 202180, 202280, 202380, k = 1..4) of the same
# shape, and Fall 2024 with no settled next term. Each fall:
#   ABQ freshmen (college AS), RR01-A01..A40: A01..A(26+2k) come back (28,
#     30, 32, 34); A35..A40 withdrew late; A31..A37 got a DFW; A38 has no
#     posted grade (its DFW is unknown). Every one takes MATH 101: DFW for
#     A31..A37, no grade for A38, a pass otherwise.
#   EA sophomores (college EN), RR01-E01..E20: E01..E15 come back. In the
#     first two falls E01..E06 are juniors: a classification not read in the
#     latest fall.
#   Two ABQ seniors awarded a degree that term (left out, counted).
#   Five ABQ graduate students, all back (out of an undergraduate scope).
#     Each takes MATH 101 too and gets a DFW: 15 attempts over the three
#     graded falls that an undergraduate reading of the course never holds.
# Fall 2024: ten ABQ freshmen whose return cannot be observed yet.
# The other three warning signs, among the ABQ freshmen only (every other
# student carries 15 credits, passes them, and entered with a 3.0):
#   A33..A40 finished the term in 9 credits or fewer (under the full-time
#     load); A38 withdrew from every course (no credit left registered).
#     A35..A40 each withdrew from one 3-credit course, so their attempted
#     credits are 3 more than they finished with (withdrawn_unm_credits 3,
#     ISSUES I151): A35..A37 attempted 12 and are still under the load.
#   A36..A40 completed no credit: a non-passing grade in everything, or (A38)
#     everything withdrawn from.
#   A29..A32, A39, A40 entered with a 1.5 GPA. A01 did too, but their record
#     began before the class lists (`timeline_valid` FALSE), and A02 has no
#     earlier graded hours: for both the GPA sign is unknown.
# So a freshman's signs number: A01..A28 none, A29..A30 one, A31..A34 two,
# A35..A40 three or more. With the 20 EA sophomores (none), each graded fall
# holds 48, 2, 4 and 6 students by count.
# Departments (`primary_dept_code`): the odd-numbered freshmen major in ENGL
# and the even in HIST, so each department has 20 and 14, 15, 16, 17 come
# back; the seniors and graduate students are HIST, the sophomores CE.
# `college_dashboard` is the dashboard for college AS: its 40 freshmen
# (28, 30, 32, 34 back: 70, 75, 80, 85%) beside UNM's 60 (43, 45, 47, 49).
rr01 <- local({
  falls <- c(202080L, 202180L, 202280L, 202380L)
  one <- function(term, k) {
    a <- tibble::tibble(i = 1:40, id = sprintf("RR01-A%02d", 1:40), student_campus = "ABQ",
                        student_classification = "Freshman, 1st Yr, 1st Sem", primary_college_code = "AS",
                        primary_dept_code = ifelse((1:40) %% 2 == 1, "ENGL", "HIST"),
                        returned = (1:40) <= 26 + 2 * k, late_withdrawals = as.integer((1:40) >= 35),
                        dfw_grades = as.integer((1:40) >= 31 & (1:40) <= 37),
                        graded_rows = ifelse((1:40) == 38, 0L, 1L),
                        withdrawn_unm_credits = ifelse((1:40) >= 35, 3, 0),
                        attempted_unm_credits = ifelse((1:40) == 38, 0, ifelse((1:40) >= 33, 9, 15)) +
                          withdrawn_unm_credits,
                        completed_unm_credits = ifelse((1:40) >= 36, 0, attempted_unm_credits - withdrawn_unm_credits),
                        entering_gpa = ifelse((1:40) %in% c(1, 29:32, 39, 40), 1.5, 3),
                        entering_hours = ifelse((1:40) == 2, 0, 30), timeline_valid = (1:40) != 1)
    e <- tibble::tibble(i = 1:20, id = sprintf("RR01-E%02d", 1:20), student_campus = "EA",
                        student_classification = ifelse(k <= 2 & (1:20) <= 6, "Junior, 3rd Yr", "Sophomore, 2nd Yr"),
                        primary_college_code = "EN", primary_dept_code = "CE",
                        returned = (1:20) <= 15, late_withdrawals = 0L, dfw_grades = 0L, graded_rows = 1L)
    s <- tibble::tibble(i = 1:2, id = sprintf("RR01-S%02d", 1:2), student_campus = "ABQ",
                        student_classification = "Senior, 4th Yr", primary_college_code = "AS",
                        primary_dept_code = "HIST",
                        returned = FALSE, late_withdrawals = 0L, dfw_grades = 0L, graded_rows = 1L)
    g <- tibble::tibble(i = 1:5, id = sprintf("RR01-G%02d", 1:5), student_campus = "ABQ",
                        student_classification = "Graduate, First Masters", primary_college_code = "AS",
                        primary_dept_code = "HIST",
                        returned = TRUE, late_withdrawals = 0L, dfw_grades = 0L, graded_rows = 1L)
    dplyr::bind_rows(a, e, s, g) %>%
      dplyr::mutate(term = term, student_id = paste0(id, "-", term), enrolled = TRUE,
                    student_level = ifelse(grepl("-G", id), "GR", "UG"),
                    return_observable = TRUE, degree_awarded = grepl("-S", id),
                    attempted_unm_credits = dplyr::coalesce(attempted_unm_credits, 15),
                    withdrawn_unm_credits = dplyr::coalesce(withdrawn_unm_credits, 0),
                    completed_unm_credits = dplyr::coalesce(completed_unm_credits, 15),
                    entering_gpa = dplyr::coalesce(entering_gpa, 3), entering_hours = dplyr::coalesce(entering_hours, 30),
                    timeline_valid = dplyr::coalesce(timeline_valid, TRUE))
  }
  rows <- dplyr::bind_rows(lapply(seq_along(falls), function(k) one(falls[[k]], k)))
  unsettled <- tibble::tibble(
    id = sprintf("RR01-A%02d", 1:10), term = 202480L, student_id = paste0(id, "-", term), enrolled = TRUE,
    student_level = "UG", student_campus = "ABQ", student_classification = "Freshman, 1st Yr, 1st Sem",
    primary_college_code = "AS", primary_dept_code = ifelse((1:10) %% 2 == 1, "ENGL", "HIST"),
    returned = NA, late_withdrawals = 0L, dfw_grades = 0L, graded_rows = 0L,
    return_observable = FALSE, degree_awarded = FALSE, attempted_unm_credits = 15, withdrawn_unm_credits = 0,
    completed_unm_credits = 0, entering_gpa = 3, entering_hours = 0, timeline_valid = TRUE)
  # The term's own grades are 15 graded hours at a 3.0; the running sums hold
  # them and the hours and points the student entered with.
  student_terms <- dplyr::bind_rows(rows, unsettled) %>%
    dplyr::transmute(student_id, term, enrolled, student_level, student_campus, student_classification,
                     primary_college_code, primary_dept_code, late_withdrawals, dfw_grades, graded_rows,
                     attempted_unm_credits, withdrawn_unm_credits, completed_unm_credits,
                     quality_points = 45, graded_hours = 15,
                     cumulative_quality_points = 45 + entering_gpa * entering_hours,
                     cumulative_graded_hours = 15 + entering_hours, timeline_valid,
                     returned_next_regular_term = dplyr::if_else(return_observable, returned, NA),
                     return_observable, degree_awarded)
  # MATH 101 attempts, stamped as test_attempts is (one of its rows, restated).
  takers <- dplyr::filter(rows, (grepl("-A", id) & i != 38L) | grepl("-G", id))
  attempts <- test_attempts[rep(1L, nrow(takers)), ] %>%
    dplyr::mutate(student_id = takers$student_id, term = takers$term, campus = "ABQ",
                  subject_course = "MATH 101",
                  outcome = ifelse(takers$dfw_grades > 0L | grepl("-G", takers$id), "dfw", "pass"))
  dashboard <- build_retention_dashboard(student_terms, attempts, NULL, list(
    term_type = "fall", student_level = "UG", data_edges = rr01_edges,
    min_n = 5L, course_min_n = 10L, course_min_dfw_n = 5L))
  college_dashboard <- build_retention_dashboard(student_terms, attempts, NULL, list(
    term_type = "fall", student_level = "UG", college = "AS", data_edges = rr01_edges,
    min_n = 5L, course_min_n = 10L, course_min_dfw_n = 5L), dims = test_dims)
  list(student_terms = student_terms, attempts = attempts, dashboard = dashboard,
       college_dashboard = college_dashboard)
})

# RT01: the return rate after each semester since arrival (test-return-rates.R).
# Four falls (202080..202380, k = 1..4), every undergraduate at home campus
# ABQ, every return observable, read with min_n 5. Each row is its own
# student; programs records each one's arrival ("First Time Freshman" or
# "New Transfer") in the term named:
#   RT01-F1  200 first-time, arrived that fall (1st semester): 140, 148,
#            156, 164 come back (70, 74, 78, 82%): rising.
#   RT01-F3  100 first-time, arrived the fall before (3rd): 85 back: steady.
#   RT01-F5  100 first-time, arrived two falls before (5th): 92, 86, 80, 74
#            back: falling.
#   RT01-F8  6 first-time in their 8th semester (a spring start three and a
#            half years before), 5 back: the last semester drawn.
#   RT01-F10 6 first-time in their 10th semester, all back: after the last
#            semester drawn, the overall line only (24 over the four falls).
#   RT01-F7  10 first-time in their 7th semester in the first two falls
#            only, all back: read earlier, not in the latest, left out.
#   RT01-F2  3 first-time in their 2nd semester (arrived that spring), 2
#            back: under min_n every fall, never read.
#   RT01-T1  40 new transfers in their 1st semester, 30 back (75%): one
#            semester, so no lowest; steady.
#   RT01-X   4 with no arrival on record, all back: the overall line only
#            (16 over the four falls).
# First-time students come back least often after their 1st semester in
# three of the four falls; after their 5th in the last. Every student
# together: 469 in each of the first two falls, 459 after. The arrival
# records begin with RT01-F10's first, Spring 2016, so every semester drawn is
# reached; `by_semester` is the rates table the semester lines read, for a
# test that sets the records' start later.
rt01 <- local({
  falls <- c(202080L, 202180L, 202280L, 202380L)
  block <- function(tag, n, back, arrived, entry) {
    tibble::tibble(i = seq_len(n), tag = tag, returned = seq_len(n) <= back, arrived = arrived, entry = entry)
  }
  one <- function(term, k) {
    dplyr::bind_rows(
      block("F1", 200L, 132L + 8L * k, term, "first_time"),
      block("F3", 100L, 85L, term - 100L, "first_time"),
      block("F5", 100L, 98L - 6L * k, term - 200L, "first_time"),
      block("F8", 6L, 5L, term - 370L, "first_time"),
      block("F10", 6L, 6L, term - 470L, "first_time"),
      if (k <= 2L) block("F7", 10L, 10L, term - 300L, "first_time"),
      block("F2", 3L, 2L, term - 70L, "first_time"),
      block("T1", 40L, 30L, term, "transfer"),
      block("X", 4L, 4L, NA_integer_, NA_character_)
    ) %>%
      dplyr::mutate(term = term, student_id = sprintf("RT01-%s%03d-%d", tag, i, term))
  }
  rows <- dplyr::bind_rows(lapply(seq_along(falls), function(k) one(falls[[k]], k)))
  student_terms <- rows %>%
    dplyr::transmute(student_id, term, enrolled = TRUE, student_level = "UG", student_campus = "ABQ",
                     student_classification = "Sophomore, 2nd Yr", primary_college_code = "AS", late_withdrawals = 0L,
                     dfw_grades = 0L, graded_rows = 1L,
                     # No warning sign on anyone: a full load passed, a 3.0 coming in.
                     attempted_unm_credits = 15, withdrawn_unm_credits = 0, completed_unm_credits = 15,
                     quality_points = 45, graded_hours = 15,
                     cumulative_quality_points = 135, cumulative_graded_hours = 45, timeline_valid = TRUE,
                     returned_next_regular_term = returned,
                     return_observable = TRUE, degree_awarded = FALSE)
  programs <- rows %>%
    dplyr::filter(!is.na(arrived)) %>%
    dplyr::transmute(student_id, term = arrived, student_level = "Undergraduate",
                     student_population = ifelse(entry == "first_time", "First Time Freshman", "New Transfer"))
  dashboard <- build_retention_dashboard(student_terms, NULL, NULL, list(
    term_type = "fall", student_level = "UG", data_edges = rr01_edges, min_n = 5L,
    courses = FALSE, milestones = FALSE), programs = programs)
  semesters <- student_term_semesters(student_terms, programs) %>% dplyr::select(student_id, term, entry_type, semester_here)
  by_semester <- get_return_rates(
    student_terms %>% dplyr::left_join(semesters, by = c("student_id", "term")),
    list(term_type = "fall", student_level = "UG", data_edges = rr01_edges, min_n = 5L,
         group_cols = c("entry_type", "semester_here")), NULL)$rates
  list(student_terms = student_terms, programs = programs, dashboard = dashboard, by_semester = by_semester)
})

# RT03: RT01's students with its 5th-semester block (RT01-F5) in college EN
# and every other student in AS, read the same way (test-retention-dashboard.R,
# test-college-page.R). Each college's semester lines are its own students':
# AS holds the first-time 1st (200 a fall; 140, 148, 156, 164 back), 3rd (100;
# 85 back) and 8th semesters and the transfers' 1st; EN only the first-time
# 5th (100; 92, 86, 80, 74 back: falling). Every student together reads as
# RT01 does.
rt03 <- local({
  student_terms <- rt01$student_terms %>%
    dplyr::mutate(primary_college_code = ifelse(grepl("^RT01-F5[0-9]{3}-", student_id), "EN", primary_college_code))
  list(student_terms = student_terms,
       dashboard = build_retention_dashboard(student_terms, NULL, NULL, list(
         term_type = "fall", student_level = "UG", data_edges = rr01_edges, min_n = 5L,
         courses = FALSE, milestones = FALSE), programs = rt01$programs))
})

# RT05: RT01's students with warning signs on some of them, by where they sit
# in their block (test-return-rates.R): the signs counted for each semester
# since arrival. A block's highest-numbered students are the ones who did not
# come back, and the signs go to them:
#   RT01-F1  first-time, 1st semester, 200 a fall: 151 to 180 a light load
#            (one sign); 181 to 194 a light load and a DFW grade (two); 195 to
#            200 those and a late withdrawal (three). No sign: 150.
#   RT01-F3  3rd semester, 100: 91 to 100 a light load (one). No sign: 90.
#   RT01-T1  transfer, 1st semester, 40: 36 to 40 a light load and a DFW
#            grade (two). No sign: 35.
#   Every other block: no sign on anyone.
# Grades are posted through Fall 2022 (rr01_edges), so the signs are counted
# in three falls (k = 1..3). Back among F1's: 140, 148, 150 of the 150 with no
# sign; 0, 0, 6 of the 30 with one; 0 of the 14 with two; 0 of the 6 with
# three. F3's: 85 of 90 with none, 0 of 10 with one. T1's: 30 of 35 with none,
# 0 of 5 with two. F5 (100) and F8 (6) have no sign on anyone and are read; F7
# is in the first two falls only and F2 has 3 students, so neither is.
# `by_semester` is the rates table the counts read, for a test that sets the
# records' start later.
rt05 <- local({
  id <- rt01$student_terms$student_id
  tag <- sub("^RT01-(.*)[0-9]{3}-[0-9]{6}$", "\\1", id)
  i <- as.integer(sub("^RT01-.*([0-9]{3})-[0-9]{6}$", "\\1", id))
  light <- (tag == "F1" & i > 150L) | (tag == "F3" & i > 90L) | (tag == "T1" & i > 35L)
  dfw <- (tag == "F1" & i > 180L) | (tag == "T1" & i > 35L)
  late <- tag == "F1" & i > 194L
  student_terms <- rt01$student_terms %>%
    # A late withdrawal is a 3-credit course withdrawn from: attempted 12,
    # finished with 9 (ISSUES I151).
    dplyr::mutate(withdrawn_unm_credits = ifelse(late, 3, withdrawn_unm_credits),
                  attempted_unm_credits = ifelse(light, 9, attempted_unm_credits) + withdrawn_unm_credits,
                  completed_unm_credits = ifelse(dfw, 6, ifelse(light, 9, completed_unm_credits)),
                  dfw_grades = ifelse(dfw, 1L, dfw_grades),
                  late_withdrawals = ifelse(late, 1L, late_withdrawals))
  scope <- list(term_type = "fall", student_level = "UG", data_edges = rr01_edges, min_n = 5L)
  dashboard <- build_retention_dashboard(student_terms, NULL, NULL, c(scope, list(courses = FALSE, milestones = FALSE)),
                                         programs = rt01$programs)
  semesters <- student_term_semesters(student_terms, rt01$programs) %>%
    dplyr::select(student_id, term, entry_type, semester_here)
  by_semester <- get_return_rates(
    student_terms %>% dplyr::left_join(semesters, by = c("student_id", "term")),
    c(scope, list(group_cols = c("entry_type", "semester_here", names(RETENTION_SIGNS)))), NULL)$rates
  list(student_terms = student_terms, dashboard = dashboard, by_semester = by_semester)
})

# RT04: three springs (202110, 202210, 202310, k = 1..3), every undergraduate
# at home campus ABQ with a major in college AS, every return observable, read
# with min_n 5 (test-college-page.R). Each row is its own student:
#   RT04-S2  50 first-time students who arrived the fall before, in their 2nd
#            semester: 36 + 2k back (38, 40, 42).
#   RT04-S1  20 first-time students who arrived that spring, in their 1st
#            semester (a spring start): 10 back.
#   RT04-T2  20 new transfers who arrived the fall before, in their 2nd
#            semester: all back.
#   RT04-S4  10 first-time students who arrived three regular terms before,
#            in their 4th semester: all back. Their arrivals (from Fall 2019)
#            take the records back past a 2nd semester's earliest start (the
#            summer before its fall), so every spring's 2nd semester is read.
rt04 <- local({
  springs <- c(202110L, 202210L, 202310L)
  block <- function(tag, n, back, arrived, entry) {
    tibble::tibble(i = seq_len(n), tag = tag, returned = seq_len(n) <= back, arrived = arrived, entry = entry)
  }
  one <- function(term, k) {
    dplyr::bind_rows(
      block("S2", 50L, 36L + 2L * k, term - 30L, "first_time"),
      block("S1", 20L, 10L, term, "first_time"),
      block("T2", 20L, 20L, term - 30L, "transfer"),
      block("S4", 10L, 10L, term - 130L, "first_time")
    ) %>%
      dplyr::mutate(term = term, student_id = sprintf("RT04-%s%03d-%d", tag, i, term))
  }
  rows <- dplyr::bind_rows(lapply(seq_along(springs), function(k) one(springs[[k]], k)))
  student_terms <- rows %>%
    dplyr::transmute(student_id, term, enrolled = TRUE, student_level = "UG", student_campus = "ABQ",
                     student_classification = "Freshman, 1st Yr, 2nd Sem", primary_college_code = "AS",
                     late_withdrawals = 0L, dfw_grades = 0L, graded_rows = 1L,
                     # No warning sign on anyone: a full load passed, a 3.0 coming in.
                     attempted_unm_credits = 15, withdrawn_unm_credits = 0, completed_unm_credits = 15,
                     quality_points = 45, graded_hours = 15,
                     cumulative_quality_points = 135, cumulative_graded_hours = 45, timeline_valid = TRUE,
                     returned_next_regular_term = returned,
                     return_observable = TRUE, degree_awarded = FALSE)
  programs <- rows %>%
    dplyr::transmute(student_id, term = arrived, student_level = "Undergraduate",
                     student_population = ifelse(entry == "first_time", "First Time Freshman", "New Transfer"))
  list(student_terms = student_terms, programs = programs,
       dashboard = build_retention_dashboard(student_terms, NULL, NULL, list(
         term_type = "spring", student_level = "UG", data_edges = rr01_edges, min_n = 5L,
         courses = FALSE, milestones = FALSE), programs = programs))
})

# RT02: how student_term_semesters() counts (test-return-rates.R). Arrivals
# in programs' student_population, rows in student_terms:
#   A  first-time Fall 2020: Fall 2020, Spring 2021, Fall 2021 are its
#      1st, 2nd and 3rd semesters.
#   B  first-time Summer 2020: Summer 2020 has no semester; Fall 2020 is the
#      1st, Spring 2021 the 2nd.
#   C  first-time Fall 2020, away, back in Fall 2022: its 5th semester (terms
#      passed, not terms enrolled).
#   D  first-time Fall 2019, a new transfer in Fall 2022: Spring 2021 is its
#      4th semester as first-time; Fall 2022 its 1st as a transfer.
#   E  readmitted, no arrival on record: no row.
#   F  Fall 2020 recorded both ways: first-time.
#   G  a row in Spring 2020, before its Fall 2020 arrival: no row for it.
#   H  first-time Spring 2021: Spring 2021 the 1st, Fall 2021 the 2nd.
#   I  first-time Fall 2020 as an undergraduate, a graduate student in Fall
#      2024: Fall 2021 is its 3rd semester; the graduate term has no row (no
#      arrival at that level).
#   J  a new transfer graduate student in Fall 2022: Spring 2023 its 2nd
#      semester at that level.
# Every row is an undergraduate's (UG) but I's Fall 2024 and J's (GR).
rt02 <- list(
  student_terms = tibble::tibble(
    student_id = c("A", "A", "A", "B", "B", "B", "C", "C", "D", "D", "E", "F", "G", "G", "H", "H", "I", "I", "J"),
    term = c(202080L, 202110L, 202180L, 202060L, 202080L, 202110L, 202080L, 202280L, 202110L, 202280L,
             202080L, 202080L, 202010L, 202080L, 202110L, 202180L, 202180L, 202480L, 202310L),
    student_level = c(rep("UG", 17), "GR", "GR")),
  programs = tibble::tibble(
    student_id = c("A", "B", "C", "D", "D", "E", "F", "F", "G", "H", "I", "J"),
    term = c(202080L, 202060L, 202080L, 201980L, 202280L, 202080L, 202080L, 202080L, 202080L, 202110L, 202080L, 202280L),
    student_level = c(rep("Undergraduate", 11), "Graduate/GASM"),
    student_population = c("First Time Freshman", "First Time Freshman", "First Time Freshman",
                           "First Time Freshman", "New Transfer", "Readmit Student", "New Transfer",
                           "First Time Freshman", "First Time Freshman", "First Time Freshman",
                           "First Time Freshman", "New Transfer")))

# RS01: who the Retention page counts in Fall 2022 (test-return-rates.R).
# Enrolled that fall at home campus ABQ unless said; the record's arrivals:
#   W-A  undergraduate; first-time in Fall 2022 itself            first-time
#   W-B  undergraduate; first-time in Fall 2021, continuing since first-time
#   W-C  undergraduate; a new transfer in Spring 2022              transfer
#   W-D  undergraduate; first-time in Fall 2020, a new transfer in Fall 2022
#        (left and came back): the latest arrival reads            transfer
#   W-E  undergraduate; readmitted in Fall 2022, never called new  not on record
#   W-F  undergraduate; continuing in Fall 2022, called first-time in Spring
#        2023: an arrival after the term is not yet one            not on record
#   W-G  undergraduate; Fall 2022 recorded both ways (two declarations): a
#        term recorded both ways reads                             first-time
#   W-H, W-I  graduate students                                    another level
#   W-J  a student with no level recorded                          another level
#   W-K  undergraduate at EA, a new transfer in Fall 2022          another campus
#   W-L  undergraduate with a Fall 2022 row and no enrollment      not enrolled
#   W-M  undergraduate enrolled in Fall 2021 only, first-time then another term
# So Fall 2022 undergraduates at ABQ: 7 counted (A to G), 3 first-time, 2
# transfer, 2 with no start on record; 2 graduate students and 1 with no
# level left out. At every home campus: 8 counted, 3 transfer.
rs01 <- local({
  st <- function(id, term = 202280L, level = "UG", campus = "ABQ", enrolled = TRUE) tibble::tibble(
    student_id = id, term = term, enrolled = enrolled, student_level = level, student_campus = campus)
  said <- function(id, term, population, level = "Undergraduate") tibble::tibble(
    student_id = id, term = term, student_population = population, student_level = level)
  student_terms <- dplyr::bind_rows(
    st("W-A"), st("W-B", 202180L), st("W-B"), st("W-C", 202210L), st("W-C"),
    st("W-D", 202080L), st("W-D"), st("W-E"), st("W-F"), st("W-F", 202310L), st("W-G"),
    st("W-H", level = "GR"), st("W-I", level = "GR"), st("W-J", level = NA_character_),
    st("W-K", campus = "EA"), st("W-L", enrolled = FALSE), st("W-M", 202180L))
  list(
    student_terms = student_terms,
    # The same rows as the return rates read them: everyone came back.
    returns = dplyr::mutate(student_terms, returned_next_regular_term = TRUE, return_observable = TRUE,
                            degree_awarded = FALSE),
    programs = dplyr::bind_rows(
      said("W-A", 202280L, "First Time/Beginning Freshman"),
      said("W-B", 202180L, "First Time/Beginning Freshman"), said("W-B", 202280L, "Continuing"),
      said("W-C", 202210L, "New Transfer from NM Inst"), said("W-C", 202280L, "Continuing"),
      said("W-D", 202080L, "First Time/Beginning Freshman"), said("W-D", 202280L, "New Transfer from Out of State"),
      said("W-E", 202280L, "Readmit"),
      said("W-F", 202280L, "Continuing"), said("W-F", 202310L, "Summer First Time/Beg Freshman"),
      said("W-G", 202280L, "New Transfer from NM Inst"), said("W-G", 202280L, "First Time/Beginning Freshman"),
      said("W-H", 202280L, "Frst Time Grad/Prf Deg not UNM", "Graduate/GASM"),
      said("W-I", 202280L, "Continuing", "Graduate/GASM"),
      said("W-K", 202280L, "New Transfer from NM Inst"),
      said("W-L", 202280L, "First Time/Beginning Freshman"),
      said("W-M", 202180L, "First Time/Beginning Freshman")),
    opt = list(student_level = "UG", campus = "ABQ"))
})

# SG01: spring students who finish in the summer (test-return-rates.R,
# test-summer-finishers.R). Enrollment is settled through Fall 2023; degrees
# are posted and grades are in through Summer 2022. ABQ undergraduates unless
# said. Enrolled in Spring 2022:
#   S-A  awarded a degree in Summer 2022; 3 summer credits (MATH 101, ABQ)
#   S-B  awarded in Summer 2022; no summer enrollment
#   S-C  awarded in Summer 2022; 6 summer credits (MATH 101 at ABQ, HIST 101 at EA)
#   S-D  awarded in Spring 2022 itself
#   S-E  back in Fall 2022
#   S-F  not back, no degree
#   S-G  not back; a Summer 2022 degree on hold, which is not a degree
#   S-J  a graduate student awarded in Summer 2022 (another level)
# So of 7 undergraduates 4 finished (D in the term; A, B, C in between) and
# 1 of the other 3 came back. Without the degrees table only D finished: 1 of 6.
# Enrolled in Spring 2023: S-H, not back, with an application to graduate in
# Summer 2023, past the degree edge (applied); S-I, back in Fall 2023.
# S-K, enrolled in Fall 2022 and awarded in Spring 2023: not in between (a
# fall's next regular term is the spring).
sg01 <- local({
  row <- function(id, term, returned, level = "UG", awarded = FALSE, credits = 12, major = "HIST") tibble::tibble(
    student_id = id, term = term, enrolled = TRUE, student_level = level, student_campus = "ABQ",
    returned_next_regular_term = returned, return_observable = TRUE, degree_awarded = awarded,
    attempted_unm_credits = credits, primary_major_code = major)
  student_terms <- dplyr::bind_rows(
    row("S-A", 202210L, FALSE), row("S-A", 202260L, FALSE, credits = 3),
    row("S-B", 202210L, FALSE, major = "ANTH"),
    row("S-C", 202210L, FALSE), row("S-C", 202260L, FALSE, credits = 6),
    row("S-D", 202210L, FALSE, awarded = TRUE),
    row("S-E", 202210L, TRUE), row("S-E", 202280L, FALSE),
    row("S-F", 202210L, FALSE),
    row("S-G", 202210L, FALSE),
    row("S-J", 202210L, FALSE, level = "GR"),
    row("S-H", 202310L, FALSE),
    row("S-I", 202310L, TRUE), row("S-I", 202380L, FALSE),
    row("S-K", 202280L, FALSE))
  degrees <- tibble::tibble(
    student_id = c("S-A", "S-B", "S-C", "S-D", "S-G", "S-J", "S-H", "S-K"),
    term = c(202260L, 202260L, 202260L, 202210L, 202260L, 202260L, 202360L, 202310L),
    graduation_status = c("Awarded", "Awarded", "Awarded", "Awarded", "Hold Pending", "Awarded", "Pending", "Pending"))
  attempts <- test_attempts[rep(1L, 3L), ] %>%
    dplyr::mutate(student_id = c("S-A", "S-C", "S-C"), term = 202260L, campus = c("ABQ", "ABQ", "EA"),
                  subject_course = c("MATH 101", "MATH 101", "HIST 101"))
  list(student_terms = student_terms, degrees = degrees, attempts = attempts,
       opt = list(term_type = "spring", student_level = "UG", min_n = 1L,
                  data_edges = list(last_enrolled_complete = 202380L, last_graded = 202260L, last_degree = 202260L)))
})

# SS01: a spring's students in the summer after, and in the fall
# (get_summer_after_spring()). Seven students of Spring 2022, each two regular
# terms in, and one of Spring 2023. Enrollment is settled through Spring 2023;
# grades and degrees are posted through Summer 2022.
#   SS-A  24 credits through spring; 6 in the summer, all completed (30: caught
#         up to 15 a term); enrolled in the fall.
#   SS-B  24 through spring; 3 in the summer (27: still behind); enrolled in the fall.
#   SS-C  20 through spring; no summer; not back.
#   SS-D  30 through spring (not behind); no summer; enrolled in the fall.
#   SS-E  40 through spring; 3 attempted in the summer, none completed; awarded
#         a degree that summer, so back without a fall enrollment.
#   SS-F  running total not whole (`timeline_valid` FALSE); no summer; enrolled in the fall.
#   SS-G  Spring 2023: its fall is not settled and its summer not graded.
#   SS-H  20 through spring and awarded a degree that spring: finished, so
#         back without a fall enrollment and not read as behind.
# Summer 2022 attempts: SS-A and SS-B MATH 101 (ABQ), SS-E HIST 101 (EA).
ss01 <- local({
  row <- function(id, term, attempted = 12, completed = 12, cumulative = NA_real_, valid = TRUE) tibble::tibble(
    student_id = id, term = term, enrolled = TRUE, attempted_unm_credits = attempted,
    completed_unm_credits = completed, cumulative_completed_unm_credits = cumulative, timeline_valid = valid)
  student_terms <- dplyr::bind_rows(
    row("SS-A", 202210L, cumulative = 24), row("SS-A", 202260L, 6, 6, 30), row("SS-A", 202280L, cumulative = 42),
    row("SS-B", 202210L, cumulative = 24), row("SS-B", 202260L, 3, 3, 27), row("SS-B", 202280L, cumulative = 39),
    row("SS-C", 202210L, cumulative = 20),
    row("SS-D", 202210L, cumulative = 30), row("SS-D", 202280L, cumulative = 42),
    row("SS-E", 202210L, cumulative = 40), row("SS-E", 202260L, 3, 0, 40),
    row("SS-F", 202210L, cumulative = 12, valid = FALSE), row("SS-F", 202280L, cumulative = 24, valid = FALSE),
    row("SS-G", 202310L, cumulative = 10), row("SS-H", 202210L, cumulative = 20))
  spring_students <- tibble::tibble(
    student_id = paste0("SS-", c("A", "B", "C", "D", "E", "F", "G", "H")),
    term = c(rep(202210L, 6L), 202310L, 202210L), group = "Class", terms_completed = 2L)
  degrees <- tibble::tibble(student_id = c("SS-E", "SS-H"), term = c(202260L, 202210L), graduation_status = "Awarded")
  attempts <- test_attempts[rep(1L, 3L), ] %>%
    dplyr::mutate(student_id = c("SS-A", "SS-B", "SS-E"), term = 202260L, campus = c("ABQ", "ABQ", "EA"),
                  subject_course = c("MATH 101", "MATH 101", "HIST 101"))
  list(student_terms = student_terms, spring_students = spring_students, degrees = degrees, attempts = attempts,
       opt = list(min_n = 1L, pace_credits = 15,
                  data_edges = list(last_enrolled_complete = 202310L, last_graded = 202260L, last_degree = 202260L)))
})

# CS01: enrolled students with no degree by credits earned, and a year later
# (test-credit-standing.R). CC01's students, read at the start of each fall,
# with C-K added (165 attempted elsewhere, 100 of them earned; Fall 2022
# only), C-L (new in Fall 2022 with a whole record and nothing on record
# yet of credit from elsewhere: not readable, and not because the record
# began before the class lists, as C-F's did) and C-M (Fall 2021 only; the
# record began before the class lists, as C-F's, and 100 earned credits
# brought from elsewhere are on record, where C-F has none on record
# entering that fall: C-M is in a group for certain, C-F may not be). Earned credits
# entering each fall, and where each student was the fall after:
#   Fall 2020  C-A 60 (enrolled), C-B 0 (enrolled), C-G 0 (degree that term),
#              C-J 10 (not enrolled).
#   Fall 2021  C-A 90 (degree, Spring 2022), C-B 120 (enrolled), C-C 150
#              (degree that term), C-E 170 (not enrolled). C-F and C-M are
#              not readable, C-G holds a degree already, C-H is a graduate student.
#   Fall 2022  C-B 165, C-I 150, C-K 100: the fall after is past the edge.
#              C-L is not readable.
# Past 160 attempted entering the fall: C-E in Fall 2021 (170), and in Fall
# 2022 C-B (180) and C-K (165 attempted, 100 earned: the line is read on
# attempted credits, so a student may be past it and not past 120 earned).
# Fall 2022 courses: C-B HIST 301 and MATH 101 (ABQ), and ANTH 101 dropped
# early; C-I HIST 301 (ABQ) and HIST 499 (EA); C-K HIST 301 and MATH 101.
# All three are History majors that fall, so HIST is their own department.
# Their degree programs that fall (`programs`), and the courses the degree
# plans on file name (`plan_courses`): C-B and C-I are declared in History's
# B.A. (BA-HIST-AS), whose plan names HIST 301 and MATH 101; C-K in
# BA-HIST-UC, which has no plan on file. Anthropology's plan (ANTH 101) is
# no one's as the scenario stands.
cs01 <- local({
  student_terms <- dplyr::bind_rows(
    cc01$student_terms,
    cc01$student_terms %>% dplyr::filter(student_id == "C-I") %>% dplyr::mutate(student_id = "C-K"),
    cc01$student_terms %>% dplyr::filter(student_id == "C-I") %>% dplyr::mutate(student_id = "C-L"),
    cc01$student_terms %>% dplyr::filter(student_id == "C-F") %>% dplyr::mutate(student_id = "C-M")) %>%
    dplyr::mutate(attempted_unm_credits = cumulative_attempted_unm_credits - unm_credits_entering)
  programs <- dplyr::bind_rows(
    cc01$programs,
    tibble::tibble(student_id = c("C-K", "C-M"), student_level = "Undergraduate", inst_credits_attempted = 30,
                   overall_credits_attempted = c(195, 130), inst_credits_earned = 30,
                   overall_credits_earned = c(130, 130))) %>%
    dplyr::mutate(term = 202280L,
                  program_code = unname(c(`C-B` = "BA-HIST-AS", `C-I` = "BA-HIST-AS", `C-K` = "BA-HIST-UC")[student_id]))
  plan_courses <- tibble::tribble(
    ~program_code, ~subject_course,
    "BA-HIST-AS",  "HIST 301",
    "BA-HIST-AS",  "MATH 101",
    "BA-ANTH-AS",  "ANTH 101")
  took <- tibble::tribble(
    ~student_id, ~subject_course, ~campus, ~department, ~level, ~outcome_category,
    "C-B", "HIST 301", "ABQ", "HIST", "upper", "pass",
    "C-B", "MATH 101", "ABQ", "MATH", "lower", "pass",
    "C-B", "ANTH 101", "ABQ", "ANTH", "lower", "early_drop",
    "C-I", "HIST 301", "ABQ", "HIST", "upper", "f",
    "C-I", "HIST 499", "EA", "HIST", "upper", "pass",
    "C-K", "HIST 301", "ABQ", "HIST", "upper", "pass",
    "C-K", "MATH 101", "ABQ", "MATH", "lower", "w_late_withdrawal")
  attempts <- test_attempts[rep(1L, nrow(took)), ] %>%
    dplyr::mutate(student_id = took$student_id, term = 202280L, subject_course = took$subject_course,
                  campus = took$campus, department = took$department, level = took$level,
                  outcome_category = took$outcome_category)
  # The records begin in Fall 2020, the scenario's first term.
  edges <- c(cc01$opt$data_edges, list(first_enrolled = 202080L))
  list(student_terms = student_terms, programs = programs, degrees = cc01$degrees, attempts = attempts,
       plan_courses = plan_courses,
       opt = c(cc01$opt[c("student_level", "campus")], list(data_edges = edges, min_n = 1L)))
})

# DC01: credits on the degree record when a bachelor's graduate finished
# (test-degree-credits.R). Degrees are posted through Spring 2022.
# Undergraduates on ABQ in college AS, History, unless said.
#   D-A  Spring 2022, 124 credits; the row is in the file twice.
#   D-B  Spring 2022, 140, two majors (HIST and ANTH): one graduate, two majors.
#   D-C  Spring 2022, 156 (ME, college EN); enrolled as an undergraduate again
#        in Fall 2022: the stamped total holds that later credit. Left out.
#   D-D  bachelor's degrees in Spring 2021 (HIST) and Spring 2022 (ANTH), both
#        rows 150: placed once, at the later.
#   D-E  an application for Spring 2022, not awarded.
#   D-F  a master's degree.
#   D-G  Spring 2022, no total on the record.
#   D-H  Spring 2021, 118: under the line, counted and kept.
#   D-I  Spring 2022, 136; enrolled as a graduate student in Fall 2022, which
#        does not move an undergraduate total. Home campus EA.
#   D-J  Spring 2022, 160, with no undergraduate term on record.
#   D-K  Fall 2022, 125: past the degree edge.
# Where they started: every record is whole (timeline_valid) but D-H's and
# D-K's. D-D's first term is filed under History and their last under
# Anthropology: an Anthropology graduate who started in another department.
# D-B's Anthropology major is counted against their department at the degree,
# History, where they started.
dc01 <- local({
  degrees <- tibble::tribble(
    ~student_id, ~term, ~graduation_status, ~award_category, ~major_code, ~cumulative_credits,
    "D-A", 202210L, "Awarded", "Baccalaureate Degree", "HIST", 124,
    "D-A", 202210L, "Awarded", "Baccalaureate Degree", "HIST", 124,
    "D-B", 202210L, "Awarded", "Baccalaureate Degree", "HIST", 140,
    "D-B", 202210L, "Awarded", "Baccalaureate Degree", "ANTH", 140,
    "D-C", 202210L, "Awarded", "Baccalaureate Degree", "ME", 156,
    "D-D", 202110L, "Awarded", "Baccalaureate Degree", "HIST", 150,
    "D-D", 202210L, "Awarded", "Baccalaureate Degree", "ANTH", 150,
    "D-E", 202210L, "Pending", "Baccalaureate Degree", "HIST", 130,
    "D-F", 202210L, "Awarded", "Masters Degree", "HIST", 30,
    "D-G", 202210L, "Awarded", "Baccalaureate Degree", "HIST", NA,
    "D-H", 202110L, "Awarded", "Baccalaureate Degree", "HIST", 118,
    "D-I", 202210L, "Awarded", "Baccalaureate Degree", "HIST", 136,
    "D-J", 202210L, "Awarded", "Baccalaureate Degree", "HIST", 160,
    "D-K", 202280L, "Awarded", "Baccalaureate Degree", "HIST", 125)
  row <- function(id, term, level = "UG", campus = "ABQ", college = "AS", dept = "HIST") tibble::tibble(
    student_id = id, term = term, enrolled = TRUE, student_level = level, student_campus = campus,
    primary_college_code = college, primary_dept_code = dept, timeline_valid = !id %in% c("D-H", "D-K"))
  student_terms <- dplyr::bind_rows(
    row("D-A", 202210L), row("D-B", 202210L),
    row("D-C", 202210L, college = "EN", dept = "ME"), row("D-C", 202280L, college = "EN", dept = "ME"),
    row("D-D", 202110L), row("D-D", 202210L, dept = "ANTH"),
    row("D-E", 202210L), row("D-F", 202210L, level = "GR"), row("D-G", 202210L), row("D-H", 202110L),
    row("D-I", 202210L, campus = "EA"), row("D-I", 202280L, level = "GR", campus = "EA"),
    row("D-K", 202280L))
  list(degrees = degrees, student_terms = student_terms,
       opt = list(student_level = "UG", min_n = 1L, data_edges = list(last_degree = 202210L)))
})

# PT01: what a program's graduates furthest past its total took
# (get_past_total_courses(), test-past-total-courses.R). History graduates of
# Spring 2022, every one with a whole record unless named:
#   read      P-R1..P-R6 (one major; 120, 122, 124, 126, 128, 130 credits),
#             P-T1 (150) and P-T2 (160), one major, and P-D (170), History
#             and Anthropology. Nine read: three quarters of them reach 150,
#             so P-T1, P-T2 and P-D are the group furthest past, P-D a
#             second major; the six others are the rest, none a double major.
#   left out  P-NR (not whole), P-BR (brought 45), P-BU (nothing on record of
#             credit brought), P-OLD (a Spring 2021 degree, outside the terms).
# What the one-major graduates took (the campus that taught it):
#   CHEM 1215  ABQ: P-T1 in Spring 2020 and again in Fall 2020 (once), P-T2 in
#              Fall 2019; P-R1 too, and P-R2 dropped it early, which is not
#              taking it. 2 of 2 furthest past, 1 of 6 others.
#   UHON 301   ABQ: P-T1, P-T2, and P-R1..P-R3: 2 of 2 against 3 of 6.
#   HIST 300   ABQ: everyone: no more often, not listed.
#   PSYC 1110  P-T1 at ABQ and P-T2 at EA: one taker at each campus.
#   MATH 1512  P-T1 in Fall 2022, after the degree: not counted.
#   ANTH 1115  P-D alone: a second major's course, not compared.
# When they declared History: P-T1 was undeclared in Fall 2019 and took the
#   pre-major FHIS from Spring 2020 (History from then); P-T2 was in
#   Psychology in Fall 2019 and History from Spring 2020. So P-T2 took
#   CHEM 1215 before History and P-T1 did not.
pt01 <- local({
  grad <- function(id, credits, readable = TRUE, brought = 0, term = 202210L, major = "HIST", n_majors = 1L)
    tibble::tibble(student_id = id, term = term, major_code = major, credits = credits, dept_code = "HIST",
                   readable = readable, n_majors = n_majors, brought = brought)
  graduates <- dplyr::bind_rows(
    grad(paste0("P-R", 1:6), c(120, 122, 124, 126, 128, 130)),
    grad("P-T1", 150), grad("P-T2", 160),
    grad("P-D", 170, n_majors = 2L), grad("P-D", 170, major = "ANTH", n_majors = 2L),
    grad("P-NR", 165, readable = FALSE), grad("P-BR", 165, brought = 45), grad("P-BU", 165, brought = NA),
    grad("P-OLD", 165, term = 202110L))
  attempt <- function(id, course, term, campus = "ABQ", dept = sub(" .*", "", course), outcome = "pass")
    tibble::tibble(student_id = id, term = term, campus = campus, subject_course = course, department = dept,
                   outcome_category = outcome)
  attempts <- dplyr::bind_rows(
    attempt(c("P-T1", "P-T1", "P-T2", "P-R1"), "CHEM 1215", c(202010L, 202080L, 201980L, 202010L)),
    attempt("P-R2", "CHEM 1215", 202010L, outcome = "early_drop"),
    attempt(c("P-T1", "P-T2", "P-R1", "P-R2", "P-R3"), "UHON 301", 202110L),
    attempt(c(paste0("P-R", 1:6), "P-T1", "P-T2", "P-D"), "HIST 300", 202180L),
    attempt(c("P-T1", "P-T2"), "PSYC 1110", 202010L, campus = c("ABQ", "EA")),
    attempt("P-T1", "MATH 1512", 202280L),
    attempt("P-D", "ANTH 1115", 202010L))
  major <- function(id, term, code) tibble::tibble(student_id = id, term = term, student_level = "UG",
                                                    primary_major_code = code)
  student_terms <- dplyr::bind_rows(
    major("P-T1", c(201980L, 202010L, 202080L), c(NA, "FHIS", "HIST")),
    major("P-T2", c(201980L, 202010L), c("PSY", "HIST")),
    major(paste0("P-R", 1:6), 201980L, "HIST"),
    major("P-D", 201980L, "HIST"))
  list(graduates = graduates, attempts = attempts, student_terms = student_terms,
       opt = list(student_level = "UG", terms = c(202210L), min_n = 2L,
                  premajor_leads_to = c(FHIS = "HIST")))
})

# PC01: the past-120 payload (test-credits-past-degree.R). CS01's
# students and DC01's graduates in one set of tables, with every edge at Fall
# 2022. CS01's three degrees become bachelor's degrees in History with a
# total on record: C-A 150, C-C 162, C-G 150 (C-G enrolled again afterwards,
# so that total is not read). DC01's students have no running credit totals:
# in Fall 2022 D-K is enrolled but not readable, and D-C, whose degree came
# that spring, is left out as holding one. With the degree edge at Fall 2022,
# D-K's degree counts among the graduates and D-C's total is still not read.
# D-I's home campus is EA, outside the scope. CS01's degree programs and
# the courses their plans name come with it (`programs`, `plan_courses`).
# Its degree plans (`boards`), for what each program's degree asks for:
#   History B.A.       122 credits, authored; keyed on HIST in two colleges
#                      (one plan, once) and on the pre-major FHIS.
#   Anthropology B.A.  120, authored; Anthropology B.S. 128, compiled from a
#                      reading not yet reviewed: two totals under ANTH.
#   Art Studio B.A.    120, compiled and reviewed; Art Studio B.F.A. 120,
#                      compiled, a draft: two plans under ARTS that agree.
pc01 <- local({
  degrees <- dplyr::bind_rows(
    cs01$degrees %>% dplyr::mutate(graduation_status = "Awarded", award_category = "Baccalaureate Degree",
                                   major_code = "HIST", cumulative_credits = c(150, 162, 150)),
    dc01$degrees)
  boards <- list(
    catalog = list(program_codes = tibble::tribble(
      ~catalog_id, ~program_code, ~major_code, ~is_pre_major,
      "hist-ba",   "BA-HIST-AS",  "HIST",      FALSE,
      "hist-ba",   "BA-HIST-UC",  "HIST",      FALSE,
      "hist-ba",   "BA-FHIS-AS",  "FHIS",      TRUE,
      "anth-ba",   "BA-ANTH-AS",  "ANTH",      FALSE,
      "anth-bs",   "BS-ANTH-AS",  "ANTH",      FALSE,
      "arts-ba",   "BA-ARTS-FA",  "ARTS",      FALSE,
      "arts-bfa",  "BFA-ARTS-FA", "ARTS",      FALSE)),
    roadmaps = list(plans = tibble::tribble(
      ~catalog_id, ~degree_credit_target,
      "hist-ba",   122,
      "anth-ba",   120,
      "anth-bs",   128,
      "arts-ba",   120,
      "arts-bfa",  120)),
    status = tibble::tribble(
      ~catalog_id, ~source,    ~review,
      "hist-ba",   "authored", NA_character_,
      "anth-ba",   "authored", NA_character_,
      "anth-bs",   "compiled", "draft",
      "arts-ba",   "compiled", "reviewed",
      "arts-bfa",  "compiled", "draft"))
  list(student_terms = dplyr::bind_rows(cs01$student_terms,
                                        dc01$student_terms %>% dplyr::mutate(primary_major_code = primary_dept_code)),
       programs = cs01$programs, degrees = degrees, attempts = cs01$attempts, boards = boards,
       plan_courses = cs01$plan_courses,
       opt = c(cs01$opt[c("student_level", "campus", "data_edges")], list(min_list = 1L, min_n = 1L)))
})

# GG01: the Graduation page's three groups side by side
# (test-graduation-groups.R). Two scenarios above, each read by its own cone:
# XC01's students who left (get_exit_credits()) and CS01's students enrolled
# each fall (get_credit_standing()). The payload sets the two beside each
# other and never joins them, so they need not be the same students.
#   Left          close 2 (X-A 100 earned, X-J 118), has the credits 1 (X-K
#                 125), past the limit 1 (X-B: 120 earned, 162 attempted);
#                 X-C, X-H and X-I are in no group.
#   Enrolled      Fall 2022: close 0, has the credits 1 (C-I), past the limit
#                 2 (C-B, C-K).
#   Term by term  The records begin in Fall 2020. Close / has the credits /
#                 past the limit / cannot be placed (at 90 or more on a
#                 record that began before the class lists):
#                 Fall 2020 0 / 0 / 0 / 0 (no one at 90 earned yet), Fall
#                 2021 1 (C-A) / 2 (C-B, C-C) / 1 (C-E) / 1 (C-M; C-F is
#                 under 90 on record and in no line), Fall 2022
#                 0 / 1 (C-I) / 2 (C-B, C-K) / 0. Springs (`springs`, the
#                 same reading of each spring): Spring 2021 no one in a
#                 group, Spring 2022 0 / 1 (C-D, 150 earned) / 2 (C-A, 96
#                 earned and 165 attempted; C-B, 150 and 165) / 0.
gg01 <- list(
  exit = get_exit_credits(xc01$student_terms, xc01$programs, xc01$degrees, xc01$terms, xc01$opt),
  standing = get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts, cs01$opt),
  springs = get_credit_standing(cs01$student_terms, cs01$programs, cs01$degrees, cs01$attempts,
                                c(cs01$opt, list(term_type = "spring"))))

# NP01: courses tried and not passed entering a term (test-courses-not-passed.R).
# Graded through Fall 2022, so a student is read at Spring 2023 or earlier.
# History courses unless said; every attempt on ABQ unless said.
#   N-A  read at Spring 2022 and at Fall 2022. Fall 2021: HIST 301 F, HIST 302
#        F. Spring 2022: HIST 301 withdrawn late on EA, HIST 302 B, HIST 303
#        C-, MATH 101 F, ANTH 101 dropped early. Fall 2022: HIST 304 F, HIST
#        305 B. Entering Spring 2022 HIST 301 and 302 are not passed; entering
#        Fall 2022 HIST 301 (last tried on EA, twice) and HIST 303 are not,
#        HIST 302 is, and MATH 101 is another department's.
#   N-B  read at Fall 2022. HIST 301 passed on EA in Fall 2020 and failed on
#        ABQ in Fall 2021: passed, under ABQ. Fall 2022: HIST 306 F, MATH 102
#        withdrawn late: passed none.
#   N-C  read at Fall 2022: HIST 307 F and HIST 308 with no grade. Unknown.
#   N-D  read at Fall 2022: HIST 309 dropped early. No course tried.
#   N-E  read at Spring 2023, the term after the graded edge: HIST 301 F in
#        Fall 2022 is not passed; the term itself has no grades yet.
#   N-F  read at Fall 2023: a term before it is not graded. Not read.
np01 <- local({
  took <- tibble::tribble(
    ~student_id, ~term, ~subject_course, ~campus, ~department, ~outcome_category, ~final_grade,
    "N-A", 202180L, "HIST 301", "ABQ", "HIST", "f", "F",
    "N-A", 202180L, "HIST 302", "ABQ", "HIST", "f", "F",
    "N-A", 202210L, "HIST 301", "EA", "HIST", "w_late_withdrawal", "W",
    "N-A", 202210L, "HIST 302", "ABQ", "HIST", "pass", "B",
    "N-A", 202210L, "HIST 303", "ABQ", "HIST", "c_minus", "C-",
    "N-A", 202210L, "MATH 101", "ABQ", "MATH", "f", "F",
    "N-A", 202210L, "ANTH 101", "ABQ", "ANTH", "early_drop", NA,
    "N-A", 202280L, "HIST 304", "ABQ", "HIST", "f", "F",
    "N-A", 202280L, "HIST 305", "ABQ", "HIST", "pass", "B",
    "N-B", 202080L, "HIST 301", "EA", "HIST", "pass", "A",
    "N-B", 202180L, "HIST 301", "ABQ", "HIST", "f", "F",
    "N-B", 202280L, "HIST 306", "ABQ", "HIST", "f", "F",
    "N-B", 202280L, "MATH 102", "ABQ", "MATH", "w_late_withdrawal", "W",
    "N-C", 202280L, "HIST 307", "ABQ", "HIST", "f", "F",
    "N-C", 202280L, "HIST 308", "ABQ", "HIST", "missing", NA,
    "N-D", 202280L, "HIST 309", "ABQ", "HIST", "early_drop", NA,
    "N-E", 202280L, "HIST 301", "ABQ", "HIST", "f", "F")
  attempts <- test_attempts[rep(1L, nrow(took)), ] %>%
    dplyr::mutate(student_id = took$student_id, term = took$term, subject_course = took$subject_course,
                  campus = took$campus, department = took$department, outcome_category = took$outcome_category,
                  final_grade = took$final_grade,
                  outcome = dplyr::case_when(took$outcome_category == "pass" ~ "pass",
                                             took$outcome_category %in% c("early_drop", "missing") ~ NA_character_,
                                             .default = "dfw"))
  students <- tibble::tribble(
    ~student_id, ~term, ~group,
    "N-A", 202210L, "close",
    "N-A", 202280L, "close",
    "N-B", 202280L, "credits",
    "N-C", 202280L, "close",
    "N-D", 202280L, "limit",
    "N-E", 202310L, "credits",
    "N-F", 202380L, "close")
  list(attempts = attempts, students = students,
       opt = list(data_edges = list(last_graded = 202280L), course_dept_code = "HIST"))
})

# DN01: a department's courses its majors in the three groups have not
# passed (test-dept-courses-not-passed.R). GG01's two sides: CS01's students
# enrolled each fall and XC01's students who left, all read as one
# department's majors, with attempts of their own. Graded through Fall 2022.
# History courses unless said, on ABQ unless said.
#   Now, Fall 2022 (has the credits C-I; past the limit C-B, C-K):
#     C-I  HIST 301 F on EA, Spring 2022; ANTH 101 F (another department's).
#     C-B  HIST 301 F Fall 2021, passed Spring 2022; HIST 310 withdrawn late
#          Spring 2022; HIST 340 F Spring 2021, passed Spring 2022.
#     C-K  HIST 301 passed Spring 2022.
#     Carrying one: C-I (HIST 301 on EA) and C-B (HIST 310). HIST 301 on ABQ
#     was taken by C-B and C-K, both passed: carried by none.
#   A year later, Fall 2021 (C-A close, a degree; C-B and C-C has the
#   credits, enrolled and a degree; C-E past the limit, not enrolled):
#     C-E  HIST 320 F Spring 2021: carrying one, and not enrolled.
#     C-A  HIST 320 passed Spring 2021, HIST 330 passed Fall 2021.
#     C-B  HIST 340 F Spring 2021: carrying one entering Fall 2021 (passed
#          by Fall 2022), and still enrolled. HIST 301 F is in Fall 2021
#          itself.
#     In Fall 2021 itself: C-A passed some, C-B passed none, C-C and C-E
#     tried no course.
#   Left, last term Spring 2021 (X-A, X-J close; X-K has the credits; X-B
#   past the limit):
#     X-B  HIST 201L F Fall 2020; Spring 2021 HIST 401 F and ANTH 101
#          withdrawn late: passed none.
#     X-K  HIST 1101 F Fall 2020; Spring 2021 HIST 402 B: passed some.
#     X-A  HIST 201L F Fall 2020; Spring 2021 HIST 403 with no grade and
#          ANTH 102 F: unknown.
#     X-J  Spring 2021 HIST 201L F, in the last term itself: carrying none
#          into it, passed none in it.
dn01 <- local({
  took <- tibble::tribble(
    ~student_id, ~term, ~subject_course, ~campus, ~department, ~outcome_category, ~final_grade,
    "C-I", 202210L, "HIST 301", "EA", "HIST", "f", "F",
    "C-I", 202210L, "ANTH 101", "ABQ", "ANTH", "f", "F",
    "C-B", 202180L, "HIST 301", "ABQ", "HIST", "f", "F",
    "C-B", 202210L, "HIST 301", "ABQ", "HIST", "pass", "B",
    "C-B", 202210L, "HIST 310", "ABQ", "HIST", "w_late_withdrawal", "W",
    "C-B", 202110L, "HIST 340", "ABQ", "HIST", "f", "F",
    "C-B", 202210L, "HIST 340", "ABQ", "HIST", "pass", "C",
    "C-K", 202210L, "HIST 301", "ABQ", "HIST", "pass", "A",
    "C-E", 202110L, "HIST 320", "ABQ", "HIST", "f", "F",
    "C-A", 202110L, "HIST 320", "ABQ", "HIST", "pass", "B",
    "C-A", 202180L, "HIST 330", "ABQ", "HIST", "pass", "A",
    "X-B", 202080L, "HIST 201L", "ABQ", "HIST", "f", "F",
    "X-B", 202110L, "HIST 401", "ABQ", "HIST", "f", "F",
    "X-B", 202110L, "ANTH 101", "ABQ", "ANTH", "w_late_withdrawal", "W",
    "X-K", 202080L, "HIST 1101", "ABQ", "HIST", "f", "F",
    "X-K", 202110L, "HIST 402", "ABQ", "HIST", "pass", "B",
    "X-A", 202080L, "HIST 201L", "ABQ", "HIST", "f", "F",
    "X-A", 202110L, "HIST 403", "ABQ", "HIST", "missing", NA,
    "X-A", 202110L, "ANTH 102", "ABQ", "ANTH", "f", "F",
    "X-J", 202110L, "HIST 201L", "ABQ", "HIST", "f", "F")
  attempts <- test_attempts[rep(1L, nrow(took)), ] %>%
    dplyr::mutate(student_id = took$student_id, term = took$term, subject_course = took$subject_course,
                  campus = took$campus, department = took$department, outcome_category = took$outcome_category,
                  final_grade = took$final_grade,
                  outcome = dplyr::case_when(took$outcome_category == "pass" ~ "pass",
                                             took$outcome_category %in% c("early_drop", "missing") ~ NA_character_,
                                             .default = "dfw"))
  list(standing = gg01$standing, exit = gg01$exit, attempts = attempts,
       opt = list(dept_code = "HIST", data_edges = list(last_graded = 202280L)))
})

# CD01: what the students who finished still passed after a starting term
# (test-coursework-to-degree.R). Settled and graded through Fall 2023, degrees
# posted through Spring 2023, so a start is followed when its fourth regular
# term on is Spring 2023 or earlier. History majors unless said; every
# attempt is a pass on ABQ unless said.
#   D-A  starts Fall 2020. A minor in ANTH from Spring 2021. Degree Spring
#        2022. After the start: Spring 2021 HIST 300, ANTH 310, ENGL 1120 (on
#        the Gen Ed list); Summer 2021 XTRA 101; Fall 2021 HIST 491, HIST 1110
#        (on the Gen Ed list, and in the major: the major is tried first) and
#        HIST 400 with a DFW; Spring 2022 HIST 492, PHIL 350 and HIST 400,
#        passed on ABQ and on EA in one term (one course). Nine courses, three
#        regular terms, 36 credits. HIST 201 in the starting term is behind.
#   D-B  starts Spring 2021 with a second major in POLS. Degree Fall 2022.
#        Fall 2021 POLS 300, HIST 300; Spring 2022 HIST 492; Fall 2022 HIST
#        491. Four courses, three regular terms, 30 credits. HIST 499 the
#        spring after the degree is not read.
#   D-C  starts Fall 2020, degree Spring 2023: a term past the window.
#   D-D  starts Fall 2020, no degree.
#   D-E  starts Fall 2022: the window runs past the edge (too recent), though
#        a degree came in Spring 2023.
#   D-F  starts Fall 2020 and is awarded a degree that term: nothing after.
#   D-G  an Anthropology major. Starts Fall 2020, degree Fall 2021. A minor
#        whose program has no unit, from Spring 2021. Spring 2021 HIST 300
#        (another department's, for them) and MSST 407 (a subject with no
#        unit); Fall 2021 ANTH 499. Three courses, two regular terms, 15
#        credits.
#   D-H  starts Fall 2020, degree Spring 2021. A minor in ANTH declared only
#        before the start: ANTH 310 in Spring 2021 is another department's.
#        One course, one regular term, 15 credits.
# Eight starts: one too recent, seven followed, five finished (D-A, D-B,
# D-F, D-G, D-H). Seventeen courses: 8 upper-division in the major, 1
# lower-division in the major, 2 in a second field, 1 on the Gen Ed list, 4
# other upper-division, 1 other lower-division.
cd01 <- local({
  term_row <- function(id, term, credits, dept = "HIST") tibble::tibble(
    student_id = id, term = term, enrolled = TRUE, primary_dept_code = dept, completed_unm_credits = credits)
  student_terms <- dplyr::bind_rows(
    term_row("D-A", 202080L, 15), term_row("D-A", 202110L, 12), term_row("D-A", 202160L, 3),
    term_row("D-A", 202180L, 12), term_row("D-A", 202210L, 9),
    term_row("D-B", 202110L, 12), term_row("D-B", 202180L, 12), term_row("D-B", 202210L, 12),
    term_row("D-B", 202280L, 6),
    term_row("D-C", 202080L, 12), term_row("D-C", 202210L, 12), term_row("D-D", 202080L, 12),
    term_row("D-E", 202280L, 12), term_row("D-E", 202310L, 12), term_row("D-F", 202080L, 12),
    term_row("D-G", 202080L, 12, "ANTH"), term_row("D-G", 202110L, 9, "ANTH"), term_row("D-G", 202180L, 6, "ANTH"),
    term_row("D-H", 202080L, 12), term_row("D-H", 202110L, 15))
  pass <- function(id, term, course, level = "upper", campus = "ABQ", outcome = "pass",
                   dept = sub(" .*", "", course)) tibble::tibble(
    student_id = id, term = term, campus = campus, subject_course = course, listed_code = course,
    department = dept, level = level, outcome = outcome)
  attempts <- dplyr::bind_rows(
    pass("D-A", 202080L, "HIST 201", "lower"),
    pass("D-A", 202110L, "HIST 300"), pass("D-A", 202110L, "ANTH 310"), pass("D-A", 202110L, "ENGL 1120", "lower"),
    pass("D-A", 202160L, "XTRA 101", "lower"),
    pass("D-A", 202180L, "HIST 491"), pass("D-A", 202180L, "HIST 1110", "lower"),
    pass("D-A", 202180L, "HIST 400", outcome = "dfw"),
    pass("D-A", 202210L, "HIST 492"), pass("D-A", 202210L, "PHIL 350"),
    pass("D-A", 202210L, "HIST 400"), pass("D-A", 202210L, "HIST 400", campus = "EA"),
    pass("D-B", 202180L, "POLS 300"), pass("D-B", 202180L, "HIST 300"), pass("D-B", 202210L, "HIST 492"),
    pass("D-B", 202280L, "HIST 491"), pass("D-B", 202310L, "HIST 499"),
    pass("D-C", 202210L, "HIST 492"), pass("D-E", 202310L, "HIST 492"),
    pass("D-G", 202110L, "HIST 300"), pass("D-G", 202110L, "MSST 407", dept = NA_character_),
    pass("D-G", 202180L, "ANTH 499"),
    pass("D-H", 202110L, "ANTH 310"))
  declared <- function(id, term, type, dept) tibble::tibble(student_id = id, term = term, program_type = type,
                                                            dept_code = dept)
  programs <- dplyr::bind_rows(
    declared("D-A", 202080L, "Major", "HIST"), declared("D-A", 202110L, "First Minor", "ANTH"),
    declared("D-A", 202180L, "First Minor", "ANTH"), declared("D-B", 202110L, "Second Major", "POLS"),
    declared("D-G", 202110L, "First Minor", NA_character_), declared("D-H", 202010L, "First Minor", "ANTH"))
  list(starts = tibble::tibble(student_id = paste0("D-", LETTERS[1:8]),
                               term = c(202080L, 202110L, 202080L, 202080L, 202280L, 202080L, 202080L, 202080L)),
       student_terms = student_terms, programs = programs, attempts = attempts,
       degrees = tibble::tibble(student_id = c("D-A", "D-B", "D-C", "D-E", "D-F", "D-G", "D-H"),
                                term = c(202210L, 202280L, 202310L, 202310L, 202080L, 202180L, 202110L)),
       opt = list(min_n = 2L, data_edges = list(last_enrolled_complete = 202380L, last_graded = 202380L,
                                                last_degree = 202310L)))
})

# CP01: the six results the College page reads (test-college-page.R), each
# over its own committed fixture:
#   majors      Headcount over test_programs for the student college ARTS (the
#               fixture's programs name a student's college by unit): first
#               majors, undergraduate 27, 4, 7 and 15 in Spring 2020 to Spring
#               2021 (one BA each), graduate 2 in Spring 2020; Fall 2020's 7
#               is the one fall.
#   retention   Retention's semester lines, a fall's and a spring's: RT03 (AS's
#               first-time 1st semester, 200 a fall, 140, 148, 156, 164 back;
#               its 3rd, 100, 85 back; EN's 5th, 100, 92, 86, 80, 74 back) and
#               RT04 (AS's first-time 2nd semester, 50 a spring, 38, 40, 42
#               back).
#   enrollment  census over course_history_terms for ARTS's courses at ABQ and
#               EA, falls through Fall 2021 (cm01_edges): lower division 159,
#               194, 320 (SOCI 104's row has no class-list side) and 120.
#   gen_ed      census in SOSC's Gen Ed courses over the designed data
#               (test_course_terms) at ABQ and EA, springs through Spring 2021
#               (cp02_edges): area 4 (ANTH 1140, ANTH 2175, PSYC 1110) 64 and
#               21 in Spring 2020 and 2021; area 3's one course (ANTH 2190C)
#               is on the schedule with no class list, so it has no census;
#               ANTH 480, ANTH 490 and PSYC 2210 are not on the list, and POLS
#               1110 is taught at Gallup.
#   dfw         DFW Rates over df_attempts, fall, lower division: AS 20, 35,
#               26 and 42 of 100 attempts, Fall 2019 to Fall 2022; UC 12, 9, 6
#               and 3 of 40.
#   formats     Course Formats over DF01 with a format on every section: AS's
#               100 attempts a fall, in person 30, online 30, hybrid 40 (0 in
#               Fall 2022, when 40 are not classified).
cp01 <- list(
  majors = suppressMessages(get_headcount(test_programs, list(college = "ARTS"),
                                          group_by = c("term", "student_level", "program_type"), dims = test_dims)),
  retention = list(fall = rt03$dashboard, spring = rt04$dashboard),
  enrollment = get_census_enrollment(course_history_terms, list(
    course_college = "ARTS", course_campus = c("ABQ", "EA"), term_type = "fall", data_edges = cm01_edges)),
  gen_ed = local({
    dimension <- suppressMessages(build_cedar_courses(test_sections, test_students, test_dims))
    college_gen_ed_census(test_course_terms, dimension$courses, dimension$codes, list(
      course_college = "SOSC", course_campus = c("ABQ", "EA"), term_type = "spring", data_edges = cp02_edges))
  }),
  dfw = build_dfw_dashboard(df_attempts, test_dims, df01_fall_opt),
  formats = build_course_formats(df_format_attempts, df_format_sections, df_format_student_terms, test_dims,
                                 section_formats_sf, df01_fall_opt))
# The page's own options: fall terms through Spring 2021, home campus ABQ.
cp01_opt <- list(term_type = "fall", edge = 202110L, campus = "ABQ")

# DW01: who drops (drop_counts_by_student(), branches/drop-students.R), its
# two inputs typed as they reach it: attempts (one row per student, course,
# campus and term) and the students' terms. Fall 2020, with ec11_drops_edges
# (graded through Fall 2020):
#   DW01-1  undergraduate, continuing, a junior, PSY, 19 credits at census:
#           four registered, one withdrawn late (DW), one dropped early (DR)
#   DW01-2  undergraduate, first term (first-time), FANT (a pre-major), 13
#           credits: three registered, two dropped early (DR)
#   DW01-3  undergraduate, continuing, a senior, no major, 10 credits, at EA:
#           two registered, one withdrawn late (DG)
#   DW01-4  graduate, continuing, first masters, XYZ (no row in the mapping
#           file), 9 credits: three registered
#   DW01-5  undergraduate, first term (transfer), PSY, 16 credits: five
#           registered, one dropped early (DD)
# So Fall 2020 holds 23 registrations, 4 early drops, 19 at census and 2 late
# withdrawals; at ABQ alone 20, 4, 16 and 1. By load: 18 or more (DW01-1) 6
# / 1 / 5 / 1, 15 to 17 (DW01-5) 6 / 1 / 5 / 0, 12 to 14 (DW01-2) 5 / 2 / 3 /
# 0, under 12 (DW01-3) 3 / 0 / 3 / 1, every other level (DW01-4) 3 / 0 / 3 /
# 0. Fall 2019: DW01-1 in their first term (first-time), PSY, 15 credits,
# five registered; DW01-3 continuing, a junior, no major, 12 credits, three
# registered and one withdrawn late (DW): 9 registrations, 0 early, 9 at
# census, 1 late.
dw01 <- local({
  one <- function(student, term, statuses, campus = "ABQ") {
    tibble::tibble(student_id = student, term = term, campus = campus, college = "AS", level = "lower",
                   part_term = "1", subject_course = sprintf("SOCI %d", 100 + seq_along(statuses)),
                   registration_status_code = statuses)
  }
  attempts <- dplyr::bind_rows(
    one("DW01-1", 202080L, c("RE", "RE", "RE", "RE", "DW", "DR")),
    one("DW01-2", 202080L, c("RE", "RE", "RE", "DR", "DR")),
    one("DW01-3", 202080L, c("RE", "RE", "DG"), campus = "EA"),
    one("DW01-4", 202080L, c("RE", "RE", "RE")),
    one("DW01-5", 202080L, c("RE", "RE", "RE", "RE", "RE", "DD")),
    one("DW01-1", 201980L, c("RE", "RE", "RE", "RE", "RE")),
    one("DW01-3", 201980L, c("RE", "RE", "RE", "DW")))
  student_terms <- tibble::tibble(
    student_id = c("DW01-1", "DW01-2", "DW01-3", "DW01-4", "DW01-5", "DW01-1", "DW01-3"),
    term = c(rep(202080L, 5), 201980L, 201980L),
    student_level = c("UG", "UG", "UG", "GR", "UG", "UG", "UG"),
    attempted_unm_credits = c(19, 13, 10, 9, 16, 15, 12),
    primary_major_code = c("PSY", "FANT", NA, "XYZ", "PSY", "PSY", NA),
    classification_source = c("previous_term", "first_term_first_time", "previous_term", "previous_term",
                              "first_term_transfer", "first_term_first_time", "previous_term"),
    student_classification = c("Junior, 3rd Yr", NA, "Senior, 4th Yr", "Graduate, First Masters", NA, NA,
                               "Junior, 3rd Yr"))
  list(attempts = attempts, student_terms = student_terms)
})

# ── test-return-after-drops.R ───────────────────────────────────────────────────

# RD01: students who dropped a full-term class, what they took after, and
# whether they came back (get_return_after_drops()). Every term has sections
# F1-F5 full term (part of term "1"), H1 first half ("1H"), S1 second half
# ("2H") and I1 intersession ("INT"), each 3 credits and in person. Fall
# 2021 and Spring 2022 carry status dates; Fall 2020's class list has none.
# Every student is an undergraduate sophomore at ABQ with a 3.0 GPA coming
# in, majoring in PSY (A10 in XPRG, the program the tests leave out); every
# next term is settled, and A11 was awarded a degree that term.
#   Fall 2021  drops (full term)            kept, full-term credits  later class          back
#   A1         early F1 08-30               F2-F4, 9                 S1 10-05             yes
#   A2         early F1 08-30               F2-F5, 12                S1 04-10 (before)    yes
#   A3         early F1 08-30               F2-F4, 9                 none                 no
#   A4         early F1, F2 08-30           F3-F4, 6                 S1 09-15             yes
#   A5         late F1 10-20                F2-F4, 9                 I1                   yes
#   A6         late F1 10-20                F2-F4, 9                 none                 no
#   A7         early F1 08-28, late F2 10-25  F3-F4, 6               S1 09-20             yes
#   A8         early F1-F3                  F4                       (three drops: out)
#   A9         early F1                     I1 only                  (no class kept: out)
#   A10 XPRG   early F1                     F2-F4                    (program left out)
#   A11        early F1                     F2-F4, 9                 none                 degree
#   A12        early H1 (first half)        F1-F4                    (no full-term drop)
#   A13        none                         F1-F4
#   A14        early F1 08-30               F2-F4, 9                 S1 10-01             no
#   A15        late F1 10-10                F2-F4, 9                 S1 10-12             yes
#   A16        early F1, F2; late F3        F4                       (three drops: out)
#   Fall 2020, undated
#   B1         early F1                     F2-F4, 9                 S1, I1               yes
#   B2         early F1                     F2-F5, 12                none                 no
#   Spring 2022
#   C1         early F1 01-25               F2-F4, 9                 summer, 3 credits    yes
#   C2         early F1 01-25               F2-F4, 9                 none                 no
#   C3         late F1 03-20                F2-F3, 6                 summer, 6 credits    yes
# With every floor at 1, fall:
#   early, second half, Fall 2021: took A1 A4 A7 A14, 3 of 4 back (75%); did
#     not A2 A3 (1 of 2, 50%) and A11 (a degree). Fall 2020 has no line.
#     Matched: as they are +25 points; the same term and as many drops 0
#     (A1 and A14 against A2 and A3; A4 and A7 dropped two, against no one);
#     standing and GPA alike change nothing; as many full-term credits kept
#     +50 (A1 and A14 against A3, 9 to 11 credits): the closest, keeping 2
#     of 4. Its Fall 2021 gap: +50, standard error 35.4.
#   early, intersession: Fall 2021 none took one (4 of 6 back); Fall 2020
#     B1 took one and came back, B2 did not.
#   late, second half, Fall 2021: took A15 (back); did not A5 A6 A7 (2 of 3).
#   late, intersession, Fall 2021: took A5 (back); did not A6 A7 A15 (2 of 3).
#   left out: 1 in the program, 2 with more than two drops, 1 with no class.
# Spring: early, second half: no one took one, C1 and C2 1 of 2; early,
# summer: C1 took one (back), C2 did not; late, summer: C3 took one, and no
# one is set against them.
rd01_classes <- local({
  row <- function(student, term, crn, status, date = NA_character_) {
    tibble::tibble(student_id = paste0("RD01-", student), term = term, crn = crn, status = status, date = date)
  }
  f21 <- 202180L; f20 <- 202080L; s22 <- 202210L
  # A class kept carries the date it was signed up for, where the term is dated.
  kept <- function(student, term, crns) {
    row(student, term, crns, "RE", switch(as.character(term), "202080" = NA_character_, "202180" = "2021-04-01",
                                          "202210" = "2021-11-01"))
  }
  dplyr::bind_rows(
    row("A1", f21, "F1", "DR", "2021-08-30"), kept("A1", f21, c("F2", "F3", "F4")), row("A1", f21, "S1", "RE", "2021-10-05"),
    row("A2", f21, "F1", "DR", "2021-08-30"), kept("A2", f21, c("F2", "F3", "F4", "F5")), row("A2", f21, "S1", "RE", "2021-04-10"),
    row("A3", f21, "F1", "DR", "2021-08-30"), kept("A3", f21, c("F2", "F3", "F4")),
    row("A4", f21, c("F1", "F2"), "DR", "2021-08-30"), kept("A4", f21, c("F3", "F4")), row("A4", f21, "S1", "RE", "2021-09-15"),
    row("A5", f21, "F1", "DW", "2021-10-20"), kept("A5", f21, c("F2", "F3", "F4")), row("A5", f21, "I1", "RE", "2021-11-01"),
    row("A6", f21, "F1", "DW", "2021-10-20"), kept("A6", f21, c("F2", "F3", "F4")),
    row("A7", f21, "F1", "DR", "2021-08-28"), row("A7", f21, "F2", "DW", "2021-10-25"), kept("A7", f21, c("F3", "F4")),
    row("A7", f21, "S1", "RE", "2021-09-20"),
    row("A8", f21, c("F1", "F2", "F3"), "DR", "2021-08-30"), kept("A8", f21, "F4"),
    row("A9", f21, "F1", "DR", "2021-08-30"), row("A9", f21, "I1", "RE", "2021-11-01"),
    row("A10", f21, "F1", "DR", "2021-08-30"), kept("A10", f21, c("F2", "F3", "F4")),
    row("A11", f21, "F1", "DR", "2021-08-30"), kept("A11", f21, c("F2", "F3", "F4")),
    row("A12", f21, "H1", "DR", "2021-08-30"), kept("A12", f21, c("F1", "F2", "F3", "F4")),
    kept("A13", f21, c("F1", "F2", "F3", "F4")),
    row("A14", f21, "F1", "DR", "2021-08-30"), kept("A14", f21, c("F2", "F3", "F4")), row("A14", f21, "S1", "RE", "2021-10-01"),
    row("A15", f21, "F1", "DW", "2021-10-10"), kept("A15", f21, c("F2", "F3", "F4")), row("A15", f21, "S1", "RE", "2021-10-12"),
    row("A16", f21, c("F1", "F2"), "DR", "2021-08-30"), row("A16", f21, "F3", "DW", "2021-10-20"), kept("A16", f21, "F4"),
    row("B1", f20, "F1", "DR"), kept("B1", f20, c("F2", "F3", "F4")), row("B1", f20, c("S1", "I1"), "RE"),
    row("B2", f20, "F1", "DR"), kept("B2", f20, c("F2", "F3", "F4", "F5")),
    row("C1", s22, "F1", "DR", "2022-01-25"), kept("C1", s22, c("F2", "F3", "F4")),
    row("C2", s22, "F1", "DR", "2022-01-25"), kept("C2", s22, c("F2", "F3", "F4")),
    row("C3", s22, "F1", "DW", "2022-03-20"), kept("C3", s22, c("F2", "F3")))
})
rd01_attempts <- dplyr::transmute(
  rd01_classes, student_id, term, crn, registration_status_code = status,
  part_term = c(F = "1", H = "1H", S = "2H", I = "INT")[substr(crn, 1L, 1L)])
rd01_registrations <- dplyr::transmute(rd01_classes, student_id, term, crn, registration_status_code = status,
                                       registration_date = as.Date(date), credits = 3)
rd01_sections <- dplyr::distinct(rd01_classes, term, crn) %>% dplyr::mutate(delivery_method = "ENH")
rd01_formats <- validate_section_formats(data.frame(
  axis = c("length", "length", "length", "length", "delivery"), code = c("1", "1H", "2H", "INT", "ENH"),
  format = c("full", "first_half", "second_half", "intersession", "in_person"), program_only = "FALSE", note = "",
  stringsAsFactors = FALSE))
rd01_student_terms <- local({
  terms <- dplyr::distinct(rd01_classes, student_id, term)
  summer <- tibble::tibble(student_id = c("RD01-C1", "RD01-C3"), term = 202260L, attempted_unm_credits = c(3, 6))
  back <- c("A1", "A2", "A4", "A5", "A7", "A15", "B1", "C1", "C3", "A13", "A12")
  dplyr::bind_rows(terms %>% dplyr::mutate(attempted_unm_credits = 12), summer) %>%
    dplyr::mutate(
      enrolled = TRUE, student_level = "UG", student_campus = "ABQ",
      primary_major_code = dplyr::if_else(student_id == "RD01-A10", "XPRG", "PSY"),
      degree_awarded = student_id == "RD01-A11" & term == 202180L,
      return_observable = TRUE,
      returned_next_regular_term = sub("^RD01-", "", student_id) %in% back,
      classification_source = "previous_term", student_classification = "Sophomore",
      quality_points = 36, graded_hours = 12, cumulative_quality_points = 126, cumulative_graded_hours = 42,
      timeline_valid = TRUE)
})

# ── test-repeat-courses.R ───────────────────────────────────────────────────────

# RC01's attempt table, built to DF01's edges (graded through Fall 2022).
rc_attempts <- keyed_attempts(cedar_registrations_rc, df01_edges)
# Its students' terms: enrolled in each term they have a row for, sophomores but
# for S4, whose Fall 2020 was a first term here. Its declarations: S1 and S4 are
# Pell eligible.
rc_student_terms <- dplyr::distinct(cedar_registrations_rc, student_id, term) %>%
  dplyr::mutate(enrolled = TRUE, degree_awarded = FALSE, student_classification = "Sophomore",
                classification_source = ifelse(student_id == "RC01-S4" & term == 202080L,
                                               "first_term_first_time", "previous_term"))
rc_programs <- dplyr::distinct(cedar_registrations_rc, student_id, term) %>%
  dplyr::mutate(pell_eligible = student_id %in% c("RC01-S1", "RC01-S4"), first_gen = FALSE, gender = "Female",
                ipeds_race = "White", student_population = "Continuing Student")
rc_groups <- student_term_group_tables(rc_programs)

# ── test-repeat-endings.R ───────────────────────────────────────────────────────

# RE01's attempts, terms, declarations (first-time in the entering term, E8 a
# transfer) and degrees: E1 and E2 finished in Fall 2021.
re_attempts <- keyed_attempts(cedar_registrations_re, df01_edges)
re_student_terms <- dplyr::distinct(cedar_registrations_re, student_id, term) %>%
  dplyr::mutate(enrolled = TRUE, student_campus = "ABQ")
re_programs <- dplyr::distinct(cedar_registrations_re, student_id, term) %>%
  dplyr::group_by(student_id) %>%
  dplyr::mutate(student_population = dplyr::case_when(
    term != min(term) ~ "Continuing Student", # MAX-TERM-OK: a student's own first term
    student_id == "RE01-E8" ~ "New Transfer", TRUE ~ "First Time Freshman")) %>%
  dplyr::ungroup()
re_degrees <- tibble::tibble(student_id = c("RE01-E1", "RE01-E2", "RE01-E3"), term = 202180L,
                             graduation_status = c("Awarded", "Awarded", "Pending"))
