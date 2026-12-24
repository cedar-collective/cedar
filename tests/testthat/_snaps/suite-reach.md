# a page's change reaches its own suite, and a comment reaches none

    Code
      writeLines(whole$why)
    Output
      R/modules/report.R: report
      visits many pages, not selected by reach: every-page reports-smoke

# a helper reaches the suites of the pages that use it, and no others

    Code
      writeLines(note$why)
    Output
      R/modules/ui-helpers.R: seats (through note_block)
      visits many pages, not selected by reach: every-page reports-smoke

# past a few suites, the suites that visit many pages stand in for the pages they visit

    Code
      writeLines(wide$why)
    Output
      R/modules/ui-helpers.R: grades report rooms seats (through page_frame)
      shared code reaches 4 more suites: reports-smoke stands in for grades report seats
      visits many pages, not selected by reach: every-page

