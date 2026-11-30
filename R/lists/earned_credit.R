# CEDAR-PLATFORM: the grades that earn a course's credits toward a degree
#
# Not the same list as passing (R/lists/grades.R). A C-, D+, D or D- is DFW in
# an outcome rate, and still earns the course's credits: a student who leaves
# with a D in a course has those credits on their record. Every count of
# credits earned (`completed_unm_credits` on cedar_student_terms, and what is
# built from it) reads this list; every outcome rate reads grades.R's.
#
# grades.R's header still calls `passing_grades` the credit-earning grades.
# It is projection model source, so that comment is corrected the next time
# grades.R changes for another reason (ISSUES I107).
#
# The repeat forms (RA+ to RD-) are left out until the registrar's rule for a
# repeated course's credit is known (ISSUES I107).
GRADES_EARN_CREDIT <- c(passing_grades, "C-", "D+", "D", "D-")
