# Runs the function under test for test-course-formats.R.

# The Course Formats payload on DF01 with a format on every section
# (df_format_attempts, df_format_sections; fixtures/scenario_tables.R).
df_formats <- function(opt = df01_fall_opt) {
  build_course_formats(df_format_attempts, df_format_sections, df_student_terms, test_dims, section_formats_sf, opt)
}
