# Runs the functions under test for test-course-formats.R and
# test-course-format-comparison.R.

# The Course Formats payload on DF01 with a format on every section
# (df_format_attempts, df_format_sections; fixtures/scenario_tables.R) and a
# GPA coming in (df_format_student_terms).
df_formats <- function(opt = df01_fall_opt) {
  build_course_formats(df_format_attempts, df_format_sections, df_format_student_terms, test_dims, section_formats_sf,
                       opt)
}

# The same course in two formats on the same tables, at floors small enough
# for DF01's ten-attempt sections; `...` overrides an option.
format_comparison <- function(axis, ...) {
  get_course_format_comparison(df_format_attempts, df_format_sections, df_format_student_terms, section_formats_sf,
                               utils::modifyList(c(df01_fall_opt, list(min_band_n = 5L, min_term_n = 10L,
                                                                        min_course_n = 20L)),
                                                 list(axis = axis, ...)))
}

# The same comparison as the page reads it, at its own floors.
df_format_compare <- function(axis, opt = df01_fall_opt) {
  get_course_format_comparison(df_format_attempts, df_format_sections, df_format_student_terms, section_formats_sf,
                               c(opt, list(axis = axis)))
}
