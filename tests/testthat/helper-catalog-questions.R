# What the tests in test-catalog-questions.R and test-degree-drafts.R do: write
# a status table to the readings' folder, where read_degree_drafts() finds it
# beside the drafts.

write_catalog_issue_status <- function(rows, dir = tempfile("catalog-interpretations-")) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(rows, file.path(dir, "catalog_issue_status.csv"), row.names = FALSE)
  dir
}
