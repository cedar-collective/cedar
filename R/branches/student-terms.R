# student-terms.R — one row per student per term
#
# ADR-001 step 2; the contract is docs/developers/student-terms.md, and this
# file is wrong where it departs from that page.
#
# Every fact about a student in a term that CEDAR otherwise re-derives from raw
# class-list rows, or reads off a column repeated on each of them, is here once:
# who they were that term (level, classification, home campus, standing,
# primary major), what they did (enrolled, courses, credits, DFW
# grades, late withdrawals), where they were in their degree (credits entering),
# and whether they came back (`returned_next_regular_term`).
#
# The rules that matter:
#   - `enrolled` is registered OR late-dropped: enrolled at census. This is
#     CEDAR's one definition of an enrolled student-term (ISSUES.md I44).
#   - A row exists for every student with any class-list row or any program
#     declaration that term, so waitlist-only, early-drop-only and declared-but-
#     not-registered students are visible with enrolled = FALSE.
#   - Where the class list and academic studies both describe the student, the
#     programs row wins, the disagreement is flagged, never coalesced silently.
#   - The class list codes level and campus (UG, ABQ); academic studies names
#     them (Undergraduate, Albuquerque/Main). The institution's files say which
#     is which (student_levels.csv, campuses.csv source_names); this table
#     stores the code. A name the file does not list is NA and is reported.
#   - A return is read only where the next regular term is settled AND has a
#     class list; past the edge, or into a Fall or Spring the data has no pull
#     for, it is NA, never FALSE.
#   - `student_classification` is where the student stood when the term
#     began: their classification at the end of their previous term at the
#     same level, from a report pulled after that term's grades (ISSUES I92).
#     A first term at the level has none; `classification_source` says why.
#     `classification_as_pulled` is the report's value, which counts the
#     term's own credits once its grades post: never read it as a term's.
#   - No pull-stamped field (inst_*, overall_*, inst_gpa) is on this table.
#   - The table stores the primary major's KEYS -- its code and the source's
#     college for it -- never its unit or college: those are attached at load
#     by attach_default_units() (R/branches/dims.R, ADR-001 step 3) as
#     `primary_dept_code`, `primary_college_code` and `primary_college_basis`,
#     so a mapping edit changes the next start and rebuilds nothing.

STUDENT_TERMS_BANNED_COLUMNS <- c("inst_credits_attempted", "inst_credits_earned",
                                  "overall_credits_attempted", "overall_credits_earned",
                                  "inst_gpa")

STUDENT_TERMS_COLUMNS <- c(
  # keys and provenance
  "student_id", "term", "classlist_as_of", "programs_as_of",
  "description_source", "description_conflict",
  # description
  "student_level", "student_classification", "classification_source",
  "classification_as_pulled", "student_campus", "academic_standing",
  "residency", "time_status", "primary_major_code", "primary_source_college_code",
  "primary_source_college", "is_pre_major", "n_declarations", "declared",
  # enrollment
  "class_list_rows", "enrolled", "registered_courses", "late_withdrawals",
  "early_drops", "waitlisted_only", "attempted_unm_credits", "withdrawn_unm_credits",
  "completed_unm_credits", "dfw_grades", "graded_rows", "sem_gpa", "quality_points", "graded_hours",
  # position
  "cumulative_attempted_unm_credits", "cumulative_completed_unm_credits",
  "unm_credits_entering", "cumulative_quality_points", "cumulative_graded_hours",
  "timeline_valid",
  # return
  "next_regular_term", "returned_next_regular_term", "return_observable",
  "degree_awarded"
)

# Attached at load from the keys above, never stored (ADR-001 step 3):
# attach_student_term_units() in R/branches/dims.R writes them, and names them.
STUDENT_TERMS_ATTACHED_COLUMNS <- unname(CEDAR_STUDENT_TERM_UNIT_COLS)

# Stamped on the built table as the attribute cedar_student_terms_build_version.
# Bump it when the builder's rules change the values it writes without adding
# a column: the deploy gate compares the saved stamp with this and rebuilds a
# table built under an older rule, a staleness neither a file time nor the
# column list records.
#   2 (2026-11-04): a primary major, unit, college and pre-major flag from the
#     class list where academic studies has no row.
#   3 (2026-11-08): grade points and graded hours, per term and running
#     (quality_points, graded_hours, cumulative_*), what build_gpa_timeline()
#     reads (ADR-001 step 7 group 4).
#   4 (2026-11-30): completed credits count every grade that earns credit,
#     C- to D- included (GRADES_EARN_CREDIT, ISSUES I107).
#   5 (2026-12-07): a student whose undergraduate academic-studies pulls
#     hold more UNM credit than the class lists, by more than
#     STUDENT_TERMS_UNRECORDED_CREDIT_TOLERANCE, is not readable
#     (timeline_valid FALSE; ISSUES I126).
#   6 (2026-12-08): student_classification is where the student stood when
#     the term began; the report's value moves to classification_as_pulled,
#     and classification_source says where each came from (ISSUES I92).
#   7 (2026-12-18): attempted credits count a course withdrawn from at its
#     section's credits, held apart as withdrawn_unm_credits (ISSUES I151).
STUDENT_TERMS_BUILD_VERSION <- 7L

# Where each student_classification comes from (ISSUES I92):
#   previous_term           the end of the student's previous term at the level
#   previous_term_ungraded  no report of that term pulled after its grades
#                           carries a classification, so where it left the
#                           student is not known
#   first_term_first_time   none earlier at the level, and the registrar's
#   first_term_transfer     record says the student arrived that term, as a
#                           first-time student or a transfer
#                           (student_term_entry_type())
#   no_earlier_term         none earlier at the level, and no arrival recorded:
#                           a record that begins before the data, a readmission,
#                           a level change
STUDENT_TERMS_CLASSIFICATION_SOURCES <- c("previous_term", "previous_term_ungraded",
                                          "first_term_first_time", "first_term_transfer",
                                          "no_earlier_term")
STUDENT_TERMS_FIRST_TERM_SOURCES <- c("first_term_first_time", "first_term_transfer")

# The UNM credit a student's academic-studies pulls may hold beyond
# what the class lists hold, at the first level, before the class lists are judged
# not to hold their whole record: one full term's load (ISSUES I126). Under
# it are grades posted after the class lists' pull and the odd restated
# total; over it, the student studied here before the class lists begin. The
# registrar's total is read only for this test, never placed on a term
# (field-reliability.md).
STUDENT_TERMS_UNRECORDED_CREDIT_TOLERANCE <- 18


#' Build the student-term table
#'
#' @param students `cedar_registrations`: the registration facts. Its description
#'   columns are read from `class_list_descriptions` when that is given, and
#'   off `students` otherwise.
#' @param programs `cedar_programs`, or NULL for class lists alone: then no
#'   row is declared, every row is described by the class list, and the build
#'   says so.
#' @param degrees `cedar_degrees` or NULL; without it `degree_awarded` is FALSE
#'   everywhere and the build says so.
#' @param sections `cedar_sections` (`term`, `crn`, `credits_min`,
#'   `credits_max`): Banner zeroes a late withdrawal's credits on the class
#'   list, so its attempted credits are its section's, as census credit hours
#'   count them (filter_sch_rows(), ISSUES I151). Required.
#' @param edges The result of [cedar_data_edges()] on the same tables. Required
#'   to carry `last_enrolled_complete`; the build stops without it.
#' @param files The institution's mapping files, as [read_institution_mappings()]
#'   returns them: a primary major the class list supplies takes its pre-major
#'   flag from `programs.csv`, as a programs row's flag is the file's in the
#'   transform. Its unit and college are not read here: the table stores the
#'   code and the roster's college as keys, and the loader attaches them.
#' @param opt Unused; present for the branch calling convention.
#' @param class_list_descriptions The saved `cedar_class_list_descriptions`
#'   (build_class_list_descriptions()), which the transform saves beside the
#'   thin class list; NULL to read the descriptions off `students`.
#' @return A tibble with `STUDENT_TERMS_COLUMNS`, one row per student-term,
#'   carrying `STUDENT_TERMS_BUILD_VERSION` as the attribute
#'   `cedar_student_terms_build_version`.
build_student_terms <- function(students, programs = NULL, degrees = NULL, sections,
                                edges = cedar_data_edges(students, degrees = degrees),
                                files = read_institution_mappings(),
                                opt = list(),
                                class_list_descriptions = NULL) {
  required_students <- c("student_id", "term", "crn", "registration_status_code", "final_grade",
                         "credits", "subject_course", "course_title", "as_of_date")
  if (missing(sections) || is.null(sections)) {
    stop("[student-terms.R] build_student_terms() needs cedar_sections: a late ",
         "withdrawal's attempted credits are its section's (ISSUES I151).")
  }
  if (is.null(class_list_descriptions)) {
    class_list_descriptions <- build_class_list_descriptions(students)
  } else {
    missing_d <- setdiff(c("student_id", "term", "as_of_date", CLASS_LIST_DESCRIPTION_REQUIRED),
                         names(class_list_descriptions))
    if (length(missing_d) > 0L) {
      stop("[student-terms.R] class_list_descriptions lacks: ", paste(missing_d, collapse = ", "))
    }
  }
  required_programs <- c("student_id", "term", "program_type", "major_code",
                         "source_college_code", "source_college", "is_pre_major", "student_level",
                         "student_classification", "student_campus", "academic_standing",
                         "residency", "time_status", "sem_gpa", "as_of_date", "inst_credits_earned",
                         "sem_credits_earned", "student_population")
  if (is.null(programs)) {
    message("[student-terms.R] no programs supplied: no row is declared, and every row is described by the class list.")
    programs <- .empty_programs()
  }
  missing_s <- setdiff(required_students, names(students))
  missing_p <- setdiff(required_programs, names(programs))
  if (length(missing_s) > 0L || length(missing_p) > 0L) {
    stop("[student-terms.R] missing column(s): students [", paste(missing_s, collapse = ", "),
         "], programs [", paste(missing_p, collapse = ", "), "]")
  }
  if (is.null(edges$last_enrolled_complete)) {
    stop("[student-terms.R] The settled edge cannot be determined, so no return can be ",
         "judged observable. Not built.")
  }
  settled_edge <- as.integer(edges$last_enrolled_complete)

  students <- dplyr::ungroup(students) %>% dplyr::mutate(term = as.integer(term))
  programs <- dplyr::ungroup(programs) %>% dplyr::mutate(term = as.integer(term))

  # ── Class list: enrollment facts and the class list's description ────────
  sections <- dplyr::ungroup(sections) %>% dplyr::mutate(term = as.integer(term))
  enrollment <- .student_terms_enrollment(students, sections)
  from_cl <- .student_terms_classlist_description(
    dplyr::mutate(dplyr::ungroup(class_list_descriptions), term = as.integer(term)))

  # ── Academic studies: description and declarations ───────────────────────
  from_programs <- .student_terms_programs_description(programs)

  # ── One row per student-term with any row in either source ───────────────
  keys <- dplyr::bind_rows(
    dplyr::distinct(students, student_id, term),
    dplyr::distinct(programs, student_id, term)
  ) %>% dplyr::distinct()

  st <- keys %>%
    dplyr::left_join(enrollment, by = c("student_id", "term")) %>%
    dplyr::left_join(from_cl, by = c("student_id", "term")) %>%
    dplyr::left_join(from_programs, by = c("student_id", "term")) %>%
    dplyr::mutate(
      class_list_rows = dplyr::coalesce(class_list_rows, 0L),
      enrolled = dplyr::coalesce(enrolled, FALSE),
      registered_courses = dplyr::coalesce(registered_courses, 0L),
      late_withdrawals = dplyr::coalesce(late_withdrawals, 0L),
      early_drops = dplyr::coalesce(early_drops, 0L),
      waitlisted_only = dplyr::coalesce(waitlisted_only, FALSE),
      attempted_unm_credits = dplyr::coalesce(attempted_unm_credits, 0),
      withdrawn_unm_credits = dplyr::coalesce(withdrawn_unm_credits, 0),
      completed_unm_credits = dplyr::coalesce(completed_unm_credits, 0),
      dfw_grades = dplyr::coalesce(dfw_grades, 0L),
      graded_rows = dplyr::coalesce(graded_rows, 0L),
      quality_points = dplyr::coalesce(quality_points, 0),
      graded_hours = dplyr::coalesce(graded_hours, 0),
      n_declarations = dplyr::coalesce(n_declarations, 0L),
      declared = n_declarations > 0L
    )

  # ── Precedence: programs wins, class list fills, disagreement is flagged ──
  st <- .student_terms_resolve_description(st)

  # ── Classification at the start of the term (ISSUES I92) ─────────────────
  st <- .student_terms_start_classification(st, students, programs)

  # ── Primary major where academic studies has no row: the class list's ────
  # Banner stamps a major and home college on every roster row, and a fifth of
  # student-terms have no academic studies row at all (branch-campus associate
  # and non-degree students, mostly: 92,653 on the 2026-11-04 pull, every one
  # with a major on its class list). Their primary major fills in from the
  # class list: the roster's major code, with the roster's Student College
  # Code as the college key the loader resolves it under (as a programs row's
  # Actual College is), and the pre-major flag from programs.csv. The unit and
  # college themselves are attached at load from these keys, exactly as a
  # programs row's are. The roster gives a college CODE and no name, so both
  # key columns hold the code on these rows, where a programs row's
  # primary_source_college holds Banner's Translated College name; the
  # loader's "banner" label translates either (translate_source_college()
  # passes a code through), and description_source, already "class_list" on
  # these rows, says which vocabulary a row holds. A row with a programs pull
  # is never filled, even when that pull holds no Major row.
  from_classlist <- is.na(st$programs_as_of) & !is.na(st$cl_major_code)
  if (any(from_classlist)) {
    code <- st$cl_major_code[from_classlist]
    st$primary_major_code[from_classlist]          <- code
    st$primary_source_college_code[from_classlist] <- st$cl_student_college[from_classlist]
    st$primary_source_college[from_classlist]      <- st$cl_student_college[from_classlist]
    st$is_pre_major[from_classlist] <- program_pre_major_flags(code, files$programs)
    message(sprintf(
      "[student-terms.R] %s student-terms take their primary major from the class list (no academic studies row); %s of them carry a roster college to resolve it under.",
      format(sum(from_classlist), big.mark = ","),
      format(sum(!is.na(st$primary_source_college_code[from_classlist])), big.mark = ",")))
  }

  # ── Position: the running total of attempted credits over the data ───────
  # The window opens where the CLASS LISTS open, not where the table's rows
  # do: academic studies reaches back further (UNM's programs start Fall 2018,
  # its class lists Fall 2019), and a student first registered in the first
  # class-list term has credits before it that no row can show. A declaration
  # before that term is the same evidence of earlier enrollment, so a
  # student's first row of any kind is what is compared.
  min_data_term <- min(students$term)
  st <- st %>%
    dplyr::arrange(student_id, term) %>%
    dplyr::group_by(student_id) %>%
    dplyr::mutate(
      cumulative_attempted_unm_credits = cumsum(attempted_unm_credits),
      cumulative_completed_unm_credits = cumsum(completed_unm_credits),
      unm_credits_entering = cumulative_attempted_unm_credits - attempted_unm_credits,
      # The GPA series' running sums: build_gpa_timeline() divides them.
      cumulative_quality_points = cumsum(quality_points),
      cumulative_graded_hours = cumsum(graded_hours),
      timeline_valid = min(term) > min_data_term
    ) %>%
    dplyr::ungroup()
  # A student who studied here before the class lists begin, was away while
  # they opened and came back, has a first row inside the window but a record
  # the class lists do not hold: the registrar's total says so (ISSUES I126).
  unrecorded <- .unrecorded_unm_credit(st, programs)
  n_window <- dplyr::n_distinct(st$student_id[st$timeline_valid])
  st$timeline_valid <- st$timeline_valid & !st$student_id %in% unrecorded
  message(sprintf(
    "[student-terms.R] %s of the %s students whose rows begin inside the window hold more UNM credit on an academic-studies pull than the class lists, by more than %s credits at the first level: not readable (ISSUES I126).",
    format(n_window - dplyr::n_distinct(st$student_id[st$timeline_valid]), big.mark = ","),
    format(n_window, big.mark = ","), STUDENT_TERMS_UNRECORDED_CREDIT_TOLERANCE))

  # ── Return: enrolled in the next regular term, where that term is settled ─
  # ...and has a class list at all. A Fall or Spring with no pull between the
  # first and last term in the data would otherwise read as a term nobody
  # returned to. The same gaps are rows with zero enrollment on cedar_terms.
  classlist_terms <- sort(unique(students$term))
  gaps <- setdiff(regular_terms_between(min(classlist_terms), max(classlist_terms)),
                  classlist_terms)
  st <- add_next_term_col(st, term, summer = FALSE) %>%
    dplyr::rename(next_regular_term = next_term) %>%
    dplyr::mutate(next_regular_term = as.integer(next_regular_term))
  enrolled_terms <- st %>%
    dplyr::filter(enrolled) %>%
    dplyr::distinct(student_id, next_regular_term = term) %>%
    dplyr::mutate(.returned = TRUE)
  st <- st %>%
    dplyr::left_join(enrolled_terms, by = c("student_id", "next_regular_term")) %>%
    dplyr::mutate(
      return_observable = next_regular_term <= settled_edge &
        next_regular_term %in% classlist_terms,
      returned_next_regular_term = dplyr::if_else(return_observable,
                                                  dplyr::coalesce(.returned, FALSE), NA)
    ) %>%
    dplyr::select(-.returned)
  if (length(gaps) > 0L) {
    message(sprintf(
      "[student-terms.R] no class list for %s: the %s student-term(s) whose next regular term is one of them have return_observable FALSE, never a return of FALSE.",
      paste(fmt_term(gaps), collapse = ", "),
      format(sum(st$next_regular_term %in% gaps), big.mark = ",")))
  }

  # ── Degrees awarded that term ────────────────────────────────────────────
  if (!is.null(degrees) && nrow(degrees) > 0L) {
    awarded <- dplyr::ungroup(degrees)
    if ("graduation_status" %in% names(awarded)) {
      awarded <- dplyr::filter(awarded, graduation_status == "Awarded")
    }
    awarded <- awarded %>%
      dplyr::mutate(term = as.integer(term)) %>%
      dplyr::distinct(student_id, term) %>%
      dplyr::mutate(degree_awarded = TRUE)
    st <- dplyr::left_join(st, awarded, by = c("student_id", "term")) %>%
      dplyr::mutate(degree_awarded = dplyr::coalesce(degree_awarded, FALSE))
  } else {
    message("[student-terms.R] no degrees supplied: degree_awarded is FALSE on every row.")
    st <- dplyr::mutate(st, degree_awarded = FALSE)
  }

  st <- st %>%
    dplyr::select(dplyr::all_of(STUDENT_TERMS_COLUMNS)) %>%
    dplyr::arrange(student_id, term)

  n_conflict <- sum(st$description_conflict, na.rm = TRUE)
  message(sprintf(
    "[student-terms.R] %s student-terms: %s enrolled, %s declared without a class list, %s described by both sources (%s disagree), settled through %s",
    format(nrow(st), big.mark = ","), format(sum(st$enrolled), big.mark = ","),
    format(sum(st$declared & st$class_list_rows == 0L), big.mark = ","),
    format(sum(st$description_source %in% c("programs", "both_agree") &
                 !is.na(st$classlist_as_of)), big.mark = ","),
    format(n_conflict, big.mark = ","), fmt_term(settled_edge)))

  attr(st, "cedar_student_terms_build_version") <- STUDENT_TERMS_BUILD_VERSION
  validate_student_terms(st)
}


# Enrollment facts per student-term from the class list. Attempted credits are
# the registered rows with a credit value, de-duplicated as the retired
# cedar_student_term_credits table did, plus each course withdrawn from late
# at its section's credits (withdrawn_unm_credits, ISSUES I151): what the
# student carried at census, the registrar's attempted hours.
.student_terms_enrollment <- function(students, sections) {
  # CAMPUS_ROLLUP: these are a student's courses in a term, a curriculum count
  # and not a delivery metric; the same course on two campuses is one course.
  # Delivery campus lives on the attempt, never on the student-term.
  by_course <- students %>%
    dplyr::group_by(student_id, term, subject_course) %>%
    dplyr::summarize(
      .registered = any(registration_status_code %in% STATUS_REGISTERED),
      .late_only  = !.registered & any(registration_status_code %in% STATUS_DROP_LATE),
      .early_only = !.registered & !any(registration_status_code %in% STATUS_DROP_LATE) &
                    any(registration_status_code %in% STATUS_DROP_EARLY),
      .groups = "drop")
  courses <- by_course %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(registered_courses = sum(.registered),
                     late_withdrawals = sum(.late_only),
                     early_drops = sum(.early_only), .groups = "drop")

  rows <- students %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(
      class_list_rows = dplyr::n(),
      enrolled = any(registration_status_code %in% c(STATUS_REGISTERED, STATUS_DROP_LATE)),
      waitlisted_only = !enrolled & any(registration_status_code %in% STATUS_WAITLIST),
      classlist_as_of = .newest_date(as_of_date),
      .groups = "drop")

  registered <- students %>%
    dplyr::filter(registration_status_code %in% STATUS_REGISTERED)
  # CAMPUS_ROLLUP: one curriculum credit load per student-term, not a delivery
  # metric; a repeated course counts once even if its campus changed.
  # The grade-point sums beside them (build_gpa_timeline() reads them): over
  # the same de-duplicated rows, the letter grades that carry points
  # (CEDAR_GRADE_POINTS) with a positive credit value. A grade with no points
  # adds to neither sum, or the denominator inflates and the student reads low.
  credits <- registered %>%
    dplyr::filter(!is.na(credits)) %>%
    dplyr::distinct(student_id, term, subject_course, course_title, credits,
                    final_grade, registration_status_code) %>%
    dplyr::mutate(
      .pointed = final_grade %in% names(CEDAR_GRADE_POINTS) & credits > 0,
      .points = dplyr::if_else(.pointed, unname(CEDAR_GRADE_POINTS[final_grade]) * credits, 0)
    ) %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(
      attempted_unm_credits = sum(credits),
      # Credits earned: every grade that earns them (C- to D- included), not
      # the outcome rates' passing grades (lists/earned_credit.R, I107).
      completed_unm_credits = sum(dplyr::if_else(final_grade %in% GRADES_EARN_CREDIT, credits, 0)),
      quality_points = sum(.points),
      graded_hours = sum(dplyr::if_else(.pointed, credits, 0)),
      .groups = "drop")
  # A course withdrawn from late, once (a course the student is still
  # registered in, on another campus, is counted there), at the credits
  # filter_sch_rows() gives it: Banner zeroes them on the class list, so the
  # section's fixed value; a variable-credit section's choice is gone with
  # the withdrawal, and the row keeps what the class list recorded.
  withdrawn <- students %>%
    dplyr::filter(registration_status_code %in% STATUS_DROP_LATE) %>%
    filter_sch_rows(sections) %>%
    dplyr::semi_join(dplyr::filter(by_course, .late_only),
                     by = c("student_id", "term", "subject_course")) %>%
    dplyr::filter(!is.na(census_credits)) %>%
    dplyr::arrange(dplyr::desc(census_credits)) %>%
    # CAMPUS_ROLLUP: one curriculum credit load per student-term, as the
    # registered credits above; a course withdrawn from on two campuses is one.
    dplyr::distinct(student_id, term, subject_course, .keep_all = TRUE) %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(withdrawn_unm_credits = sum(census_credits), .groups = "drop")
  # Posted grades only; a blank grade is unknown. Late drops are not here:
  # they have their own column, and classify_enrollment_outcomes() would
  # otherwise count them as DFW.
  graded <- registered %>%
    classify_enrollment_outcomes() %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(dfw_grades = sum(outcome == "dfw"), .groups = "drop")
  posted <- registered %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(graded_rows = sum(!is.na(final_grade) & nzchar(final_grade)),
                     .groups = "drop")

  rows %>%
    dplyr::left_join(courses, by = c("student_id", "term")) %>%
    dplyr::left_join(credits, by = c("student_id", "term")) %>%
    dplyr::left_join(withdrawn, by = c("student_id", "term")) %>%
    dplyr::left_join(graded, by = c("student_id", "term")) %>%
    dplyr::left_join(posted, by = c("student_id", "term")) %>%
    dplyr::mutate(
      withdrawn_unm_credits = dplyr::coalesce(withdrawn_unm_credits, 0),
      attempted_unm_credits = dplyr::coalesce(attempted_unm_credits, 0) + withdrawn_unm_credits)
}


# The class list's description of the student that term: one value per
# column, from the newest pull. Two values inside one pull is an error, not a
# choice (ISSUES.md I44's neighbour: 111 student-terms carry two
# classifications, every one from rows pulled on two dates).
.student_terms_classlist_description <- function(students) {
  cols <- c("student_level", "student_classification", "student_campus", "residency")
  newest <- students %>%
    dplyr::mutate(.pull = as.Date(as_of_date)) %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::filter(.pull == .newest_date(.pull) | is.na(.pull)) %>%
    dplyr::ungroup()
  description <- newest %>%
    dplyr::distinct(student_id, term, dplyr::across(dplyr::all_of(cols)))
  .stop_on_repeated_keys(description, "class list", "level, classification, campus or residency")
  # The major and home college Banner stamped on the roster, read only where
  # academic studies has no row (see build_student_terms()). One pull can
  # carry two majors for a student, stamped on sections registered either
  # side of a change; where it does, the class list names no primary major
  # and the count is reported, never the first or the later one.
  one_value <- function(x) {
    x <- unique(x[!is.na(x) & nzchar(x)])
    if (length(x) == 1L) x else NA_character_
  }
  n_values <- function(x) length(unique(x[!is.na(x) & nzchar(x)]))
  major <- newest %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(cl_major_code = one_value(major_code),
                     cl_student_college = one_value(student_college),
                     .n_majors = n_values(major_code), .groups = "drop")
  if (any(major$.n_majors > 1L)) {
    message(sprintf(
      "[student-terms.R] %s student-term(s) carry two majors in one class-list pull; the class list names no primary major there.",
      format(sum(major$.n_majors > 1L), big.mark = ",")))
  }
  description %>%
    dplyr::rename_with(~ paste0("cl_", .x), dplyr::all_of(cols)) %>%
    dplyr::left_join(dplyr::select(major, -.n_majors), by = c("student_id", "term"))
}


# Academic studies' description of the student that term, its declarations,
# and the primary major (the first Major row by code, the transform's rule).
.student_terms_programs_description <- function(programs) {
  cols <- c("student_level", "student_classification", "student_campus", "residency",
            "academic_standing", "time_status")
  newest <- programs %>%
    dplyr::mutate(.pull = as.Date(as_of_date)) %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::filter(.pull == .newest_date(.pull) | is.na(.pull)) %>%
    dplyr::ungroup()
  description <- newest %>%
    dplyr::distinct(student_id, term, dplyr::across(dplyr::all_of(cols)))
  .stop_on_repeated_keys(description, "academic studies",
                         "level, classification, campus, residency, standing or time status")
  # The term GPA is the one description academic studies repeats with two
  # values in one pull: a program row duplicated with a 0.00 beside the real
  # figure (381 student-terms, 0.09%, on the 2026-10-27 pull). Where the rows
  # agree the value is kept; where they do not it is NA and counted, never
  # the larger or the later one.
  gpa <- newest %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(.n_gpa = dplyr::n_distinct(sem_gpa),
                     sem_gpa = dplyr::if_else(.n_gpa == 1L, dplyr::first(sem_gpa), NA_real_),
                     .groups = "drop")
  if (any(gpa$.n_gpa > 1L)) {
    message(sprintf("[student-terms.R] %s student-term(s) carry two term GPAs in one academic studies pull; sem_gpa is NA there.",
                    format(sum(gpa$.n_gpa > 1L), big.mark = ",")))
  }
  description <- dplyr::left_join(description, dplyr::select(gpa, -.n_gpa), by = c("student_id", "term"))
  # Names to codes, through the institution's files. An unlisted name is NA
  # and reported, never guessed.
  description <- description %>%
    dplyr::mutate(
      .level_code  = cedar_level_code_from_source(student_level),
      .campus_code = cedar_campus_code_from_source(student_campus))
  .report_unlisted(description$student_level[is.na(description$.level_code)], "student level",
                   "student_levels.csv")
  .report_unlisted(description$student_campus[is.na(description$.campus_code)], "home campus",
                   "campuses.csv source_names")
  description <- description %>%
    dplyr::transmute(student_id, term,
                     p_student_level = .level_code, p_student_classification = student_classification,
                     p_student_campus = .campus_code, p_residency = residency,
                     academic_standing, time_status, sem_gpa)

  declarations <- programs %>%
    dplyr::group_by(student_id, term) %>%
    dplyr::summarize(n_declarations = dplyr::n(),
                     programs_as_of = .newest_date(as_of_date),
                     .groups = "drop")
  primary <- programs %>%
    dplyr::filter(program_type == "Major") %>%
    dplyr::arrange(student_id, term, major_code) %>%
    dplyr::distinct(student_id, term, .keep_all = TRUE) %>%
    dplyr::transmute(student_id, term, primary_major_code = major_code,
                     primary_source_college_code = source_college_code,
                     primary_source_college = source_college,
                     is_pre_major = as.logical(is_pre_major))

  description %>%
    dplyr::full_join(declarations, by = c("student_id", "term")) %>%
    dplyr::left_join(primary, by = c("student_id", "term"))
}


# Programs wins where present; the class list fills where there is no
# programs row; both present and disagreeing on level, classification or
# home campus is flagged. Nothing is coalesced silently: the flag and the
# source column say what happened on every row.
.student_terms_resolve_description <- function(st) {
  has_p  <- !is.na(st$programs_as_of)
  has_cl <- !is.na(st$classlist_as_of)
  differs <- function(a, b) !is.na(a) & !is.na(b) & a != b
  conflict <- has_p & has_cl & (
    differs(st$p_student_level, st$cl_student_level) |
    differs(st$p_student_classification, st$cl_student_classification) |
    differs(st$p_student_campus, st$cl_student_campus))
  # Not named pick(): inside mutate() dplyr's own pick() shadows a local
  # function of that name and returns the two columns as a nested data frame.
  .prefer_programs <- function(p, cl) dplyr::if_else(has_p, p, cl)
  st %>%
    dplyr::mutate(
      description_source = dplyr::case_when(
        has_p & has_cl & !conflict ~ "both_agree",
        has_p ~ "programs",
        TRUE ~ "class_list"),
      description_conflict = conflict,
      student_level = .prefer_programs(p_student_level, cl_student_level),
      student_classification = .prefer_programs(p_student_classification, cl_student_classification),
      student_campus = .prefer_programs(p_student_campus, cl_student_campus),
      residency = .prefer_programs(p_residency, cl_residency)
    )
}


# Where the student stood when the term began (ISSUES I92). A report's
# classification counts the term's own credits once its grades post and never
# a later term's, so a term pulled after its grades says where the student
# stood at its END, one pulled before them (or while it runs) where they stood
# at its START. CEDAR's classification is the start: the end of the student's
# previous term at the same level, from a report pulled after that term's
# grades, academic studies first and the class list where academic studies
# was pulled before them. A pull counts as after its term's grades when most
# of its rows for the term carry them: academic studies' term credits earned,
# the class list's grades on registered rows. Judged per pull, since one term
# can be pulled on two dates. The previous term is the one just before, never
# an older one with a known end: an older end misses a term's credits.
.student_terms_start_classification <- function(st, students, programs) {
  graded_pulls <- function(rows) {
    rows %>%
      dplyr::mutate(term = as.integer(term), .pull = as.Date(as_of_date)) %>%
      dplyr::group_by(term, .pull) %>%
      dplyr::summarize(.after = mean(.graded) > 0.5, .groups = "drop")
  }
  p_after <- programs %>%
    dplyr::mutate(.graded = !is.na(sem_credits_earned)) %>%
    graded_pulls() %>%
    dplyr::rename(programs_as_of = .pull, .p_after = .after)
  cl_after <- students %>%
    dplyr::filter(registration_status_code %in% STATUS_REGISTERED) %>%
    dplyr::mutate(.graded = !is.na(final_grade) & nzchar(final_grade)) %>%
    graded_pulls() %>%
    dplyr::rename(classlist_as_of = .pull, .cl_after = .after)
  arrivals <- student_term_entry_type(programs) %>%
    dplyr::transmute(student_id, term, .arrival = entry_type)
  if (anyDuplicated(arrivals[c("student_id", "term")]) > 0L) {
    stop("[student-terms.R] the registrar's record calls a student both first-time and a transfer ",
         "in one term; the first-term mark cannot be one of them.")
  }

  st <- st %>%
    dplyr::left_join(p_after, by = c("term", "programs_as_of")) %>%
    dplyr::left_join(cl_after, by = c("term", "classlist_as_of")) %>%
    dplyr::left_join(arrivals, by = c("student_id", "term")) %>%
    dplyr::mutate(.end = dplyr::case_when(
      .p_after %in% TRUE & !is.na(p_student_classification) ~ p_student_classification,
      .cl_after %in% TRUE & !is.na(cl_student_classification) ~ cl_student_classification,
      TRUE ~ NA_character_)) %>%
    dplyr::arrange(student_id, term) %>%
    dplyr::group_by(student_id, student_level) %>%
    dplyr::mutate(.has_previous = dplyr::row_number() > 1L,
                  .at_start = dplyr::lag(.end)) %>%
    dplyr::ungroup() %>%
    dplyr::mutate(
      classification_as_pulled = student_classification,
      student_classification = .at_start,
      classification_source = dplyr::case_when(
        !is.na(.at_start) ~ "previous_term",
        .has_previous ~ "previous_term_ungraded",
        .arrival %in% "first_time" ~ "first_term_first_time",
        .arrival %in% "transfer" ~ "first_term_transfer",
        TRUE ~ "no_earlier_term")) %>%
    dplyr::select(-.p_after, -.cl_after, -.arrival, -.end, -.has_previous, -.at_start)
  counts <- table(factor(st$classification_source, STUDENT_TERMS_CLASSIFICATION_SOURCES))
  message(sprintf(
    "[student-terms.R] classification at the start of the term: %s from the previous term, %s whose previous term has no graded pull, %s first terms (%s first-time, %s transfer), %s with no earlier term on record (ISSUES I92).",
    format(counts[["previous_term"]], big.mark = ","), format(counts[["previous_term_ungraded"]], big.mark = ","),
    format(counts[["first_term_first_time"]] + counts[["first_term_transfer"]], big.mark = ","),
    format(counts[["first_term_first_time"]], big.mark = ","), format(counts[["first_term_transfer"]], big.mark = ","),
    format(counts[["no_earlier_term"]], big.mark = ",")))
  st
}


# A programs table with no rows, typed as the build requires, so class lists
# alone take the same path as class lists with academic studies.
.empty_programs <- function() {
  tibble::tibble(
    student_id = character(), term = integer(), program_type = character(),
    major_code = character(), source_college_code = character(), source_college = character(),
    is_pre_major = logical(), student_level = character(),
    student_classification = character(), student_campus = character(),
    academic_standing = character(), residency = character(), time_status = character(),
    sem_gpa = double(), as_of_date = as.Date(character()), inst_credits_earned = double(),
    sem_credits_earned = double(), student_population = character()
  )
}


# The students the class lists do not hold whole (ISSUES I126): the largest
# UNM credit earned on any of their academic-studies pulls at the
# institution's first level exceeds the completed credits the class lists
# hold at that level by more than `tolerance`. Only the registrar running
# ahead is evidence (an older pull runs behind, and totals only grow), so the
# largest is read. A student with no pull total, or no class-list row at the
# level, is not judged. Read at the first level alone because that is where
# it was measured; a level the file does not name is reported above and
# stored as NA, so it is not read.
.unrecorded_unm_credit <- function(st, programs, tolerance = STUDENT_TERMS_UNRECORDED_CREDIT_TOLERANCE) {
  level <- names(CEDAR_STUDENT_LEVEL_LABELS)[[1]]
  pulls <- dplyr::filter(programs, !is.na(inst_credits_earned),
                         cedar_level_code_from_source(student_level) %in% level)
  if (nrow(pulls) == 0L) return(character())
  registrar <- pulls %>%
    dplyr::group_by(student_id) %>%
    dplyr::summarize(registrar = max(inst_credits_earned), .groups = "drop")
  held <- st %>%
    dplyr::filter(student_level %in% level) %>%
    dplyr::group_by(student_id) %>%
    dplyr::summarize(class_lists = sum(completed_unm_credits), .groups = "drop")
  registrar %>%
    dplyr::inner_join(held, by = "student_id") %>%
    dplyr::filter(registrar - class_lists > tolerance) %>%
    dplyr::pull(student_id)
}


# The newest of a group's pull dates, or an NA date when the group has none.
# max(..., na.rm = TRUE) warns and returns -Inf on an empty or all-NA group,
# which dplyr evaluates once even for an empty programs table (programs = NULL).
.newest_date <- function(x) {
  x <- as.Date(x)
  if (all(is.na(x))) return(as.Date(NA))
  max(x, na.rm = TRUE)
}

.stop_on_repeated_keys <- function(df, source, what) {
  dup <- df[duplicated(df[c("student_id", "term")]), c("student_id", "term")]
  if (nrow(dup) > 0L) {
    stop("[student-terms.R] ", nrow(dup), " student-term(s) carry more than one ", what,
         " in the newest ", source, " pull, e.g. ", dup$student_id[[1]], " in ", dup$term[[1]],
         ". Two values in one pull is a data error, not a choice.")
  }
  invisible(df)
}


.report_unlisted <- function(values, what, file) {
  values <- values[!is.na(values)]
  if (length(values) == 0L) return(invisible(NULL))
  counts <- sort(table(values), decreasing = TRUE)
  message(sprintf("[student-terms.R] %s %s value(s) the institution's %s does not list, stored as NA: %s",
                  format(length(values), big.mark = ","), what, file,
                  paste0(names(counts), " (", counts, ")", collapse = ", ")))
}


#' Check a student-term table
#'
#' @param st A tibble as built by [build_student_terms()] or read from disk.
#' @return `st`, unchanged, or an error naming what is wrong: a missing or
#'   banned column, a repeated key, an enrolled row without class-list rows, or
#'   a return judged where it is not observable.
validate_student_terms <- function(st) {
  missing <- setdiff(STUDENT_TERMS_COLUMNS, names(st))
  if (length(missing) > 0L) {
    stop("[student-terms.R] student-term table is missing column(s): ",
         paste(missing, collapse = ", "))
  }
  banned <- intersect(STUDENT_TERMS_BANNED_COLUMNS, names(st))
  if (length(banned) > 0L) {
    stop("[student-terms.R] pull-stamped column(s) on the student-term table: ",
         paste(banned, collapse = ", "), ". They describe the pull, not the term ",
         "(field reliability contract).")
  }
  nested <- STUDENT_TERMS_COLUMNS[!vapply(STUDENT_TERMS_COLUMNS, function(c) is.atomic(st[[c]]), logical(1))]
  if (length(nested) > 0L) {
    stop("[student-terms.R] column(s) are not plain vectors: ", paste(nested, collapse = ", "))
  }
  if (anyDuplicated(st[c("student_id", "term")]) > 0L) {
    stop("[student-terms.R] student-term table repeats a (student_id, term) key.")
  }
  if (!all(st$classification_source %in% STUDENT_TERMS_CLASSIFICATION_SOURCES) ||
      any(is.na(st$student_classification) != (st$classification_source != "previous_term"))) {
    stop("[student-terms.R] student_classification must be read from the previous term exactly where ",
         "classification_source says so, and the source must be one of: ",
         paste(STUDENT_TERMS_CLASSIFICATION_SOURCES, collapse = ", "), ".")
  }
  if (any(st$enrolled & st$class_list_rows == 0L)) {
    stop("[student-terms.R] an enrolled student-term has no class-list rows.")
  }
  if (any(!st$return_observable & !is.na(st$returned_next_regular_term)) ||
      any(st$return_observable & is.na(st$returned_next_regular_term))) {
    stop("[student-terms.R] returned_next_regular_term must be NA exactly where ",
         "return_observable is FALSE.")
  }
  st
}


#' Attach student-term columns to any rows keyed by student and term
#'
#' @param rows A tibble with `student_id` and `term`.
#' @param student_terms The student-term table.
#' @param cols Character. Columns of `student_terms` to attach.
#' @return `rows` with `cols` joined on; stops if `rows` already has one of them.
#' Name program codes for display
#'
#' One name per code, the same everywhere a program code is shown: the name
#' programs.csv records for it (`dims$programs`; the every-college row first,
#' else the code's first row), with a pre-major's "Pre" already taken off,
#' else the code itself. The file names every code the data carries, the
#' class-list-only ones included (an associate program at a branch, a retired
#' code: proposed rows awaiting a unit, named from the class list when
#' `cedar_lookups` retired on 2026-11-06); a code it does not carry is listed
#' by the mapping audit (Admin > Mappings) the day it arrives, and nothing
#' here names it from the data. Used by the Gen Ed major mix, Dept Trends' SCH
#' by major and the Dept Dashboard's major donuts.
#'
#' @param codes Character vector of program codes; `NA` and blanks are dropped.
#' @param dims The dimension tables (`build_cedar_dims()`); `programs` is read.
#' @param is_pre_major Logical vector parallel to `codes` (the student-term
#'   table's flag on the same rows), or `NULL`. A code flagged on any row is
#'   suffixed " (pre-major)", so a pre-major and the major it leads to never
#'   share a label ("Psychology (pre-major)" beside "Psychology").
#' @return Named character vector, code to name, one entry per distinct code.
name_program_codes <- function(codes, dims, is_pre_major = NULL) {
  if (!inherits(dims, "cedar_dims")) {
    stop("[student-terms.R] name_program_codes() needs dims built by build_cedar_dims(); ",
         "pass the loaded cedar_dims.")
  }
  if (!is.null(is_pre_major) && length(is_pre_major) != length(codes)) {
    stop("[student-terms.R] name_program_codes(): is_pre_major must be parallel to codes.")
  }
  keep <- !is.na(codes) & nzchar(codes)
  flagged <- if (is.null(is_pre_major)) character(0) else unique(codes[keep & !is.na(is_pre_major) & is_pre_major])
  codes <- unique(codes[keep])
  labels <- stats::setNames(codes, codes)
  if (length(codes) == 0L) return(labels)
  pr <- dims$programs
  named <- pr[pr$program_code %in% codes & nzchar(pr$program_name),
              c("program_code", "in_college", "program_name"), drop = FALSE]
  named <- named[order(named$program_code, nzchar(named$in_college)), , drop = FALSE]
  named <- named[!duplicated(named$program_code), , drop = FALSE]
  labels[named$program_code] <- named$program_name
  labels[flagged] <- paste0(labels[flagged], " (pre-major)")
  labels
}

#' A student-term with no primary major on record, as a page names its group.
STUDENT_TERM_NO_MAJOR <- "No major on record"

#' The major each row's student held in the row's term
#'
#' The student-term's primary major (`primary_major_code`), as the group a
#' page reads by major: the code itself, so two majors of one name stay two
#' (name_major_groups() names them), and STUDENT_TERM_NO_MAJOR for a student
#' with none on record. Courses > Drops and Course Formats read their majors
#' here.
#'
#' @param rows Rows with `student_id` and the term in `term_col`.
#' @param student_terms `cedar_student_terms`, with `primary_major_code`.
#' @param term_col The column of `rows` that holds the term.
#' @return Character, parallel to `rows`. A row with no student-term stops
#'   the call.
student_term_major <- function(rows, student_terms, term_col = "term") {
  if (is.null(student_terms)) {
    stop("[student-terms.R] student_term_major() reads cedar_student_terms. Pass student_terms = cedar_student_terms.")
  }
  missing <- c(setdiff(c("student_id", "term", "primary_major_code"), names(student_terms)),
               setdiff(c("student_id", term_col), names(rows)))
  if (length(missing) > 0L) {
    stop("[student-terms.R] student_term_major(): missing column(s): ", paste(missing, collapse = ", "))
  }
  # Only the rows' students are copied out of the table.
  st <- student_terms[student_terms$student_id %in% rows$student_id, c("student_id", "term", "primary_major_code")]
  at <- match(paste(rows$student_id, as.integer(rows[[term_col]])), paste(st$student_id, as.integer(st$term)))
  if (anyNA(at)) {
    stop("[student-terms.R] student_term_major(): ", sum(is.na(at)), " row(s) have no row on ",
         "cedar_student_terms; the two tables were not built from the same class lists.")
  }
  code <- as.character(st$primary_major_code[at])
  ifelse(is.na(code) | !nzchar(code), STUDENT_TERM_NO_MAJOR, code)
}

#' Name the major groups a page reads by
#'
#' Each major as student_term_major() groups it, by its name_program_codes()
#' name and its code, so two majors of one name are told apart
#' ("Psychology (PSY)"); a pre-major is said to be one by the mapping file's
#' flag ("Anthropology (pre-major, FANT)"); a code programs.csv does not name
#' is its code alone; STUDENT_TERM_NO_MAJOR keeps its own name.
#'
#' @param codes Major groups (student_term_major() output); NA and blanks are
#'   dropped.
#' @param dims The dimension tables (`build_cedar_dims()`); `programs` is read.
#' @return Named character vector, group to label, one entry per distinct group.
name_major_groups <- function(codes, dims) {
  codes <- unique(as.character(codes))
  codes <- codes[!is.na(codes) & nzchar(codes)]
  none <- codes == STUDENT_TERM_NO_MAJOR
  majors <- codes[!none]
  pre <- majors %in% dims$programs$program_code[dims$programs$is_pre_major %in% TRUE]
  labels <- name_program_codes(majors, dims, is_pre_major = pre)
  coded <- labels != names(labels)
  pre_named <- endsWith(labels, " (pre-major)")
  labels[coded] <- ifelse(pre_named[coded],
                          paste0(sub(" \\(pre-major\\)$", "", labels[coded]), " (pre-major, ", names(labels)[coded], ")"),
                          paste0(labels[coded], " (", names(labels)[coded], ")"))
  if (any(none)) labels[[STUDENT_TERM_NO_MAJOR]] <- STUDENT_TERM_NO_MAJOR
  labels
}

# What a page groups and filters a student-term by when it reads
# classification (ISSUES I92): the term's classification where it has one,
# "New students" (ARRIVAL_NEW_STUDENTS) on the first term at the level of a student whose record
# says they arrived that term (first-time or transfer, one group), and "Not known" where
# the previous term has no graded pull or no earlier term is on record. The
# table keeps NA and the reason (`classification_source`); a reader shows the
# group rather than dropping the rows. A previous term whose pull left the
# classification blank is not known either, never a group with no name
# (ISSUES I130).
CLASSIFICATION_FIRST_TERM <- ARRIVAL_NEW_STUDENTS
CLASSIFICATION_NOT_KNOWN  <- "Not known"

shown_classification <- function(classification, source) {
  if (length(classification) != length(source)) {
    stop("[student-terms.R] shown_classification() needs one source per classification.")
  }
  unknown <- setdiff(unique(source), STUDENT_TERMS_CLASSIFICATION_SOURCES)
  if (length(unknown) > 0L) {
    stop("[student-terms.R] not a classification source: ", paste(unknown, collapse = ", "),
         ". Read classification_source off cedar_student_terms (build ", STUDENT_TERMS_BUILD_VERSION, ").")
  }
  dplyr::case_when(
    source == "previous_term" & classification %in% "" ~ CLASSIFICATION_NOT_KNOWN,
    source == "previous_term" ~ classification,
    source %in% STUDENT_TERMS_FIRST_TERM_SOURCES ~ CLASSIFICATION_FIRST_TERM,
    TRUE                      ~ CLASSIFICATION_NOT_KNOWN)
}

# The splits a page can set a course's students side by side in
# (student_term_group()): what each one's groups are, in the order a page
# lists them.
#   classification  where the student stood when the term began: a first term
#                   here, the stages of student_classifications.csv, a
#                   classification in no stage, a start that is not known
#   first_term      a first term here (apart for a student who arrived
#                   first-time and one who arrived as a transfer), or a later
#                   one (Continuing: an earlier term at the level is on
#                   record, graded or not); Not known where no earlier term
#                   is on record and the record shows no arrival that term
#   arrival         how the record says the student arrived at the level,
#                   carried to every later term: the source of their first
#                   term at the level on the table. A student whose first
#                   term there shows no arrival (a record that begins before
#                   the data, a readmission, a change of level) has none on
#                   record
STUDENT_TERM_SPLITS <- c("classification", "first_term", "arrival")
STUDENT_TERM_FIRST_TERM_GROUPS <- c(
  first_term_first_time  = ARRIVAL_NEW_FIRST_TIME,
  first_term_transfer    = ARRIVAL_NEW_TRANSFER,
  previous_term          = ARRIVAL_CONTINUING,
  previous_term_ungraded = ARRIVAL_CONTINUING,
  no_earlier_term        = ARRIVAL_START_NOT_ON_RECORD)
STUDENT_TERM_ARRIVAL_GROUPS <- c(
  first_term_first_time  = ARRIVAL_STARTED_FIRST_TIME,
  first_term_transfer    = ARRIVAL_STARTED_TRANSFER,
  previous_term          = ARRIVAL_START_NOT_ON_RECORD,
  previous_term_ungraded = ARRIVAL_START_NOT_ON_RECORD,
  no_earlier_term        = ARRIVAL_START_NOT_ON_RECORD)

#' The group each row's student was in when its term began
#'
#' For a page that sets a course's students side by side. `by` is one of
#' `STUDENT_TERM_SPLITS`, described above it. A student's first term at the
#' level and a start that is not known are groups of their own
#' (shown_classification(), ISSUES I92), never dropped.
#'
#' @param rows Rows with `student_id` and the term in `term_col`.
#' @param student_terms `cedar_student_terms`: `classification_source`, with
#'   `student_classification` for "classification" and `student_level` for
#'   "arrival". "arrival" reads each student's first term on the table, so
#'   pass the table whole, as the app loads it.
#' @param by One of `STUDENT_TERM_SPLITS`.
#' @param term_col The column of `rows` that holds the term.
#' @param stages `classification`, `stage`, `stage_label` (default
#'   `CEDAR_STUDENT_STAGES`); read by "classification" only.
#' @return `rows` with `group`, a factor whose levels are the groups in the
#'   order a page lists them. A row with no student-term stops the call.
student_term_group <- function(rows, student_terms, by = "classification", term_col = "term",
                               stages = CEDAR_STUDENT_STAGES) {
  if (length(by) != 1L || !by %in% STUDENT_TERM_SPLITS) {
    stop("[student-terms.R] student_term_group(): `by` is one of ", paste(STUDENT_TERM_SPLITS, collapse = ", "), ".")
  }
  if (is.null(student_terms)) {
    stop("[student-terms.R] student_term_group() reads cedar_student_terms. Pass student_terms = cedar_student_terms.")
  }
  need <- c("student_id", "term", "classification_source",
            switch(by, classification = "student_classification", arrival = "student_level"))
  missing <- c(setdiff(need, names(student_terms)), setdiff(c("student_id", term_col), names(rows)))
  if (length(missing) > 0L) {
    stop("[student-terms.R] student_term_group(): missing column(s): ", paste(missing, collapse = ", "))
  }
  # Only the rows' students and the columns read are copied out of the table.
  st <- student_terms[student_terms$student_id %in% rows$student_id, need]
  at <- match(paste(rows$student_id, as.integer(rows[[term_col]])), paste(st$student_id, as.integer(st$term)))
  if (anyNA(at)) {
    stop("[student-terms.R] student_term_group(): ", sum(is.na(at)), " row(s) have no row on ",
         "cedar_student_terms; the two tables were not built from the same class lists.")
  }
  groups <- switch(by,
    classification = .student_term_groups_classification(st, stages),
    first_term     = .student_term_groups_by_source(st$classification_source, STUDENT_TERM_FIRST_TERM_GROUPS),
    arrival        = .student_term_groups_arrival(st))
  rows$group <- factor(groups$label[at], levels = groups$levels)
  rows
}

# "classification": the stage a classification belongs to, under the stage's
# name and in the stages' order; a first term here first, a classification in
# no stage under its own name after the stages, a start not known last.
.student_term_groups_classification <- function(st, stages) {
  classification_groups(shown_classification(st$student_classification, st$classification_source), stages)
}

#' The "classification" split's group for each classification a page shows
#'
#' The one statement of which group a classification is in, read both ways:
#' student_term_group() puts a student's term in its group, and a reader that
#' wants a group's students asks for the classifications in it (`members`).
#'
#' @param shown Classifications as a page shows them (shown_classification()).
#' @param stages `classification`, `stage`, `stage_label` (default
#'   `CEDAR_STUDENT_STAGES`).
#' @return A list: `label` (each value's group), `levels` (the groups in the
#'   order a page lists them, those with no value among `shown` included),
#'   and `members` (a named list in that order, a group to the values of
#'   `shown` in it; a group none of them is in has no entry).
classification_groups <- function(shown, stages = CEDAR_STUDENT_STAGES) {
  missing <- setdiff(c("classification", "stage", "stage_label"), names(stages))
  if (length(missing) > 0L) {
    stop("[student-terms.R] classification_groups(): stages lacks ", paste(missing, collapse = ", "))
  }
  staged <- stages[!is.na(stages$stage), , drop = FALSE]
  staged <- staged[order(staged$stage), , drop = FALSE]
  label <- dplyr::coalesce(staged$stage_label[match(shown, staged$classification)], shown)
  special <- c(CLASSIFICATION_FIRST_TERM, CLASSIFICATION_NOT_KNOWN)
  levels <- c(CLASSIFICATION_FIRST_TERM, unique(staged$stage_label),
              sort(setdiff(unique(label), c(staged$stage_label, special))), CLASSIFICATION_NOT_KNOWN)
  values <- unique(shown[!is.na(shown)])
  members <- split(values, factor(label[match(values, shown)], levels = levels))
  list(label = label, levels = levels, members = members[lengths(members) > 0L])
}

# A group named by where a term's start was read from. A source the table
# does not define stops the call: it has no group.
.student_term_groups_by_source <- function(source, groups) {
  undefined <- setdiff(unique(source), names(groups))
  if (length(undefined) > 0L) {
    stop("[student-terms.R] student_term_group(): classification_source holds ",
         paste(ifelse(is.na(undefined), "NA", undefined), collapse = ", "), ", which is none of ",
         paste(names(groups), collapse = ", "), ".")
  }
  list(label = unname(groups[source]), levels = unique(unname(groups)))
}

# "arrival": the source of each student's first term at the level on the
# table, carried to every term of theirs at that level.
.student_term_groups_arrival <- function(st) {
  first <- st[order(st$student_id, st$student_level, st$term), , drop = FALSE]
  first <- first[!duplicated(first[c("student_id", "student_level")]), , drop = FALSE]
  arrived <- .student_term_groups_by_source(first$classification_source, STUDENT_TERM_ARRIVAL_GROUPS)
  list(label = arrived$label[match(paste(st$student_id, st$student_level),
                                   paste(first$student_id, first$student_level))],
       levels = arrived$levels)
}

# The student-term rows with student_classification replaced by what a page
# shows (shown_classification()), for a reader that groups or filters the
# table itself.
with_shown_classification <- function(student_terms) {
  missing <- setdiff(c("student_classification", "classification_source"), names(student_terms))
  if (length(missing) > 0L) {
    stop("[student-terms.R] student_terms is missing required column(s): ",
         paste(missing, collapse = ", "), " (cedar_student_terms build ",
         STUDENT_TERMS_BUILD_VERSION, ", ISSUES I92).")
  }
  student_terms$student_classification <- shown_classification(
    student_terms$student_classification, student_terms$classification_source)
  student_terms
}

attach_student_term <- function(rows, student_terms, cols) {
  if (!all(c("student_id", "term") %in% names(rows))) {
    stop("[student-terms.R] attach_student_term() needs student_id and term on rows.")
  }
  unknown <- setdiff(cols, names(student_terms))
  if (length(unknown) > 0L) {
    stop("[student-terms.R] not on the student-term table: ", paste(unknown, collapse = ", "))
  }
  clash <- intersect(cols, names(rows))
  if (length(clash) > 0L) {
    stop("[student-terms.R] rows already carry: ", paste(clash, collapse = ", "),
         ". Drop them first, so the student-term value is the one read.")
  }
  dplyr::left_join(rows,
                   dplyr::select(student_terms, student_id, term, dplyr::all_of(cols)),
                   by = c("student_id", "term"))
}

# The class-list columns that describe the student rather than the
# registration (ADR-001 step 5). Each repeats one student-term value on every
# course row (about 14 MB a column at 1.85M rows), and cedar_student_terms
# holds the sanctioned value once, the programs row's where both sources have
# one (I47: the class list's classification is stamped at the pull).
#
# The transform saves them once per student-term and pull, with how many rows
# carried them, as cedar_class_list_descriptions
# (build_class_list_descriptions()), and saves the class list without them.
# The student-term build reads that table; the mapping audit reads the
# roster's majors off it (summarize_class_list_majors()). Readers of the
# loaded tables attach the student-term table's values through
# attach_student_term() or attach_student_descriptions(). enrollment_id is a
# row id nothing reads; total_credits is the student's registered hours that
# term as Banner printed it, which nothing reads either (cedar_student_terms
# counts its own from the rows). Both stay on the raw class_lists file.
CLASS_LIST_DESCRIPTION_COLUMNS <- c(
  "student_level", "student_classification", "major_code", "major_name",
  "student_college", "student_campus", "residency", "dual_credit"
)
CLASS_LIST_UNLOADED_COLUMNS <- c(CLASS_LIST_DESCRIPTION_COLUMNS, "enrollment_id", "total_credits")
# The ones build_student_terms() reads; the others are kept where present.
CLASS_LIST_DESCRIPTION_REQUIRED <- c(
  "student_level", "student_classification", "student_campus", "residency",
  "major_code", "student_college"
)

#' The class list's description of each student-term, once per pull
#'
#' @param students The class list with its description columns (the
#'   transform's, or a file saved before 2026-11-07).
#' @return One row per distinct student, term, pull date and description:
#'   `student_id`, `term`, `as_of_date`, the description columns
#'   (`CLASS_LIST_DESCRIPTION_REQUIRED`, and the rest of
#'   `CLASS_LIST_DESCRIPTION_COLUMNS` the class list carries), and `rows`, the
#'   class-list rows that carried it.
build_class_list_descriptions <- function(students) {
  missing <- setdiff(c("student_id", "term", "as_of_date", CLASS_LIST_DESCRIPTION_REQUIRED),
                     names(students))
  if (length(missing) > 0L) {
    stop("[student-terms.R] build_class_list_descriptions(): the class list lacks ",
         paste(missing, collapse = ", "), ". Build it before thin_class_list().")
  }
  needed <- c("student_id", "term", "as_of_date",
              intersect(CLASS_LIST_DESCRIPTION_COLUMNS, names(students)))
  rows <- students[needed]
  rows$term <- as.integer(rows$term)
  dplyr::count(rows, dplyr::across(dplyr::all_of(needed)), name = "rows")
}

#' The saved class-list descriptions, or the older class list's own
#'
#' A class list saved before 2026-11-07 still carries its description columns
#' and has no description table beside it; its descriptions are taken from it,
#' and the log says so. Until the next transform, production reads that file
#' (ISSUES.md I48).
#'
#' @param descriptions The saved `cedar_class_list_descriptions`, or NULL when
#'   no file exists.
#' @param students The saved class list as read.
#' @param where Who is asking, for the messages.
#' @return The description table.
resolve_class_list_descriptions <- function(descriptions, students, where) {
  if (!is.null(descriptions)) {
    missing <- setdiff(c("student_id", "term", "as_of_date", "rows", CLASS_LIST_DESCRIPTION_REQUIRED),
                       names(descriptions))
    if (length(missing) > 0L) {
      stop("[student-terms.R] ", where, ": cedar_class_list_descriptions lacks ",
           paste(missing, collapse = ", "))
    }
    return(descriptions)
  }
  if (!is.null(students) && all(CLASS_LIST_DESCRIPTION_REQUIRED %in% names(students))) {
    message("[student-terms.R] ", where, ": no cedar_class_list_descriptions; the class list ",
            "was saved before 2026-11-07 and carries its own, which are read from it.")
    return(build_class_list_descriptions(students))
  }
  stop("[student-terms.R] ", where, ": neither cedar_class_list_descriptions nor a class list ",
       "carrying its description columns. Re-run the transform's class-list stage.")
}

#' Drop the student-description columns from a class list
#'
#' The transform saves the class list thin; every loader calls this too
#' (global.R, scripts/cedar-repl.R, the cache warmers, the test setup), so a
#' file saved before 2026-11-07 loads in the same shape.
#'
#' @param students The class list, with or without the columns.
#' @return `students` without `CLASS_LIST_UNLOADED_COLUMNS`, its attributes kept.
thin_class_list <- function(students) {
  if (!is.data.frame(students)) {
    stop("[student-terms.R] thin_class_list() needs the class-list data frame.")
  }
  drop <- intersect(CLASS_LIST_UNLOADED_COLUMNS, names(students))
  if (length(drop) == 0L) return(students)
  keep_attrs <- setdiff(names(attributes(students)), c("names", "row.names", "class"))
  thin <- students[setdiff(names(students), drop)]
  for (a in keep_attrs) attr(thin, a) <- attr(students, a)
  thin
}

#' The enrolled student-terms of a student level, a home campus and a unit
#'
#' The scope a page about students applies: who was enrolled in a term at
#' this level (their level that term) with this home campus, in this college
#' or department (their primary major's that term, as the mapping files
#' place it). A student-term with no level, home campus, college or
#' department on record is in no named scope.
#'
#' @param student_terms `cedar_student_terms`, or rows of it.
#' @param student_level Level codes to keep; NULL keeps every level.
#' @param student_campus Home campuses to keep; NULL keeps every home campus.
#' @param college College codes to keep, read off `primary_college_code`
#'   (attached at load, `attach_student_term_units()`); NULL keeps every
#'   college and does not need the column.
#' @param dept_code Department (unit) codes to keep, read off
#'   `primary_dept_code`, attached the same way; NULL keeps every department
#'   and does not need the column.
#' @return The `enrolled` rows of `student_terms` in that scope.
scope_student_terms <- function(student_terms, student_level = NULL, student_campus = NULL, college = NULL,
                                dept_code = NULL) {
  need <- c("student_id", "term", "enrolled", "student_level", "student_campus",
            if (!is.null(college)) "primary_college_code", if (!is.null(dept_code)) "primary_dept_code")
  missing <- setdiff(need, names(student_terms))
  if (length(missing) > 0L) {
    stop("[student-terms.R] scope_student_terms(): student_terms lacks ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  rows <- student_terms %>% filter(enrolled)
  if (!is.null(student_level)) rows <- rows %>% filter(.data$student_level %in% .env$student_level)
  if (!is.null(student_campus)) rows <- rows %>% filter(.data$student_campus %in% .env$student_campus)
  if (!is.null(college)) rows <- rows %>% filter(.data$primary_college_code %in% .env$college)
  if (!is.null(dept_code)) rows <- rows %>% filter(.data$primary_dept_code %in% .env$dept_code)
  rows
}
