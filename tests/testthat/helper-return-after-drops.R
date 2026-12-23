# Runs the function under test for test-return-after-drops.R: After Dropping a
# Class on RD01 (fixtures/scenario_tables.R), one term type at a time, with
# every floor at 1 so each of its few students counts, the XPRG program left
# out. `...` overrides an option.
run_return_after_drops <- function(term_type, ...) {
  get_return_after_drops(rd01_attempts, rd01_registrations, rd01_sections, rd01_student_terms, rd01_formats,
                         utils::modifyList(list(term_type = term_type, data_edges = rd01_edges, leave_out_majors = "XPRG",
                                                min_n = 1L, min_band_n = 1L, min_term_n = 1L), list(...)))
}
