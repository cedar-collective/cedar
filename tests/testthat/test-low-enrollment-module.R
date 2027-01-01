# Courses > Low Enrollment: what the module's bar does with the numbers a
# reader types (R/modules/low-enrollment.R). The payload is tested in
# test-low-enrollment-page.R and the counting in test-low-enrollment.R; these
# hold the bar's own job, which is to turn a value its boxes cannot accept
# into a sentence naming the box rather than a run that stops.

context("Low Enrollment module")

test_that("every threshold box advertises the range the run enforces", {
  module_env <- low_enrollment_module_env(low_enrollment_module_record())
  page <- xml2::read_html(as.character(
    module_env$lowEnrollmentUI("low_enrollment", test_sections, 202080L,
                               c(History = "HIST"))))
  boxes <- c(paste0("le_threshold_", names(default_low_enrollment_thresholds())),
             "le_min_enrl")
  keys <- c(names(default_low_enrollment_thresholds()), "min_enrl")
  for (i in seq_along(boxes)) {
    box <- xml2::xml_find_first(
      page, paste0('//input[@id="low_enrollment-', boxes[[i]], '"]'))
    range <- module_env$LOW_ENROLLMENT_THRESHOLD_RANGES[[keys[[i]]]]
    expect_equal(xml2::xml_attr(box, "min"), format(range[[1]]))
    expect_equal(xml2::xml_attr(box, "max"), format(range[[2]]))
  }
})

test_that("a value its box cannot accept is named, each bound and a fraction of a student", {
  module_env <- low_enrollment_module_env(low_enrollment_module_record())
  out_of_range <- module_env$low_enrollment_thresholds_out_of_range

  # Values that once broke the page: three levels at 9999 and graduate at 0, which
  # stopped build_low_enrollment_page() with "1 or more". Only graduate was
  # illegal to the feature; all four are outside what the boxes advertise.
  expect_equal(
    out_of_range(list(lower = 9999, upper = 9999, split = 9999, grad = 0, min_enrl = 1)),
    c("lower", "upper", "split", "grad"))
  expect_equal(
    out_of_range(list(lower = 1, upper = 100, split = 10, grad = 5, min_enrl = 0)),
    character(0))
  expect_equal(
    out_of_range(list(lower = 12, upper = 12, split = 10, grad = 5, min_enrl = 1001)),
    "min_enrl")
  expect_equal(
    out_of_range(list(lower = 12.5, upper = 12, split = 10, grad = 5, min_enrl = 1)),
    "lower")

  testthat::local_edition(3)
  expect_snapshot(module_env$low_enrollment_threshold_range_notes(c("grad", "min_enrl")))
})

test_that("a run with a threshold out of range says which box, and does not reach the feature", {
  record <- low_enrollment_module_record()
  module_env <- low_enrollment_module_env(record)

  suppressWarnings(shiny::testServer(
    module_env$lowEnrollmentServer,
    args = list(
      sections = test_sections,
      current_term = 202080L,
      min_days_after_start = 14L,
      error_handler = low_enrollment_module_error_handler(record)
    ),
    {
      session$setInputs(le_term = "202010", le_threshold_lower = 9999,
                        le_threshold_upper = 9999, le_threshold_split = 9999,
                        le_threshold_grad = 0, le_min_enrl = 1)
      # The run observer skips its initial flush, so the click needs its own.
      session$flushReact()
      session$setInputs(le_button = 1L)
      session$flushReact()
    }
  ))

  expect_equal(record$runs, 0L)
  expect_length(record$notices, 1L)
  # The notice names every box out of range, by the label the reader sees.
  for (key in c("lower", "upper", "split", "grad")) {
    expect_match(record$notices, module_env$LOW_ENROLLMENT_THRESHOLD_LABELS[[key]], fixed = TRUE)
  }
  expect_no_match(record$notices, module_env$LOW_ENROLLMENT_THRESHOLD_LABELS[["min_enrl"]],
                  fixed = TRUE)
  expect_false(any(grepl("ERROR", record$notices, fixed = TRUE)))
})

test_that("a blank threshold still names its box, and values in range reach the run", {
  record <- low_enrollment_module_record()
  asked <- NULL
  module_env <- low_enrollment_module_env(record, run = function(sections, opt, thresholds,
                                                                min_enrl, ...) {
    asked <<- list(thresholds = thresholds, min_enrl = min_enrl)
    list(mode = "alerts", review = tibble::tibble())
  })

  suppressWarnings(shiny::testServer(
    module_env$lowEnrollmentServer,
    args = list(
      sections = test_sections,
      current_term = 202080L,
      min_days_after_start = 14L,
      error_handler = low_enrollment_module_error_handler(record)
    ),
    {
      session$setInputs(le_term = "202010", le_threshold_lower = 12,
                        le_threshold_upper = NA, le_threshold_split = 10,
                        le_threshold_grad = 5, le_min_enrl = 1)
      session$flushReact()
      session$setInputs(le_button = 1L)
      session$flushReact()
      expect_equal(record$runs, 0L)
      expect_match(record$notices, module_env$LOW_ENROLLMENT_THRESHOLD_LABELS[["upper"]],
                   fixed = TRUE, all = FALSE)

      session$setInputs(le_threshold_upper = 12)
      session$setInputs(le_button = 2L)
      session$flushReact()
    }
  ))

  expect_equal(record$runs, 1L)
  expect_equal(asked$thresholds, c(lower = 12, upper = 12, split = 10, grad = 5))
  expect_equal(asked$min_enrl, 1)
  expect_false(any(grepl("ERROR", record$notices, fixed = TRUE)))
})
