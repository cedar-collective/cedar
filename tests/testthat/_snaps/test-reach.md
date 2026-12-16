# a cone reaches its own tests, its callers' and the fixtures built from them

    Code
      writeLines(cone$why)
    Output
      R/cones/pass-rate.R: fixture pass-rate report report-parts
      with every focused run: layers
      5 of 14 test files

# a test file and a snapshot reach that test, and documentation reaches none

    Code
      writeLines(several$why)
    Output
      tests/testthat/test-counts.R: counts
      tests/testthat/_snaps/report.md: report
      with every focused run: layers
      3 of 14 test files

# shared code, a deleted file and an unread listing each run the whole suite

    Code
      writeLines(c(shared$why, fixture$why, deleted$why, unread$why))
    Output
      R/branches/counts.R is shared code, read by every test (and 1 more)
      tests/testthat/fixtures/scenario_tables.R is shared code, read by every test
      R/features/seats.R was deleted
      test-scan.R lists files, and scripts/test-reach.R does not say whose (READS_THE_SOURCE_TREE or LISTS_ITS_OWN_FILES)

