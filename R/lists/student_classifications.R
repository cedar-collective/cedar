# CEDAR-PLATFORM: the stages of study, from institution/<id>/student_classifications.csv
#
# A student's classification (Freshman, Sophomore, ...) is the registrar's
# placement of the student by credits earned, transfer credit included. Which
# classifications there are, how they are spelled and the order they come in
# is the institution's: UNM, for one, splits a freshman's year in two and
# places nursing students by their level in the program. The file names each
# classification's stage once; a page that splits students by classification
# lists the stages in the file's order, under its names
# (student_term_group()). This file contains no classification.
.cedar_student_classifications <- validate_student_classifications(read_institution_file("student_classifications"))

# classification, stage (integer; NA for one in no stage) and stage_label.
CEDAR_STUDENT_STAGES <- .cedar_student_classifications
