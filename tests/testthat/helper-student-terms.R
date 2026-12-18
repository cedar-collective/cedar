# What the tests in test-student-terms.R share: builders, option lists, constants.

st01 <- function() build_student_terms(test_students_st, test_programs_st, test_degrees_st, test_sections)
st02 <- function(students = test_students_st02, programs = test_programs_st02) {
  suppressMessages(build_student_terms(students, programs, sections = test_sections,
                                       edges = list(last_enrolled_complete = 202080L)))
}

student_term_row <- function(st, sid, term) {
  r <- st[st$student_id == sid & st$term == term, ]
  if (nrow(r) != 1L) stop("expected one row for ", sid, " ", term, ", got ", nrow(r))
  r
}
