# Tests for the section formats: the institution's file (R/lists/section_formats.R)
# and the branch that gives a row its format (R/branches/section-formats.R).

test_that("the format file is refused when a row cannot be read as a format", {
  raw <- section_formats_sf[c("axis", "code", "format", "program_only", "note")]
  expect_equal(validate_section_formats(raw)$line, 2:9)
  expect_type(validate_section_formats(raw)$program_only, "logical")
  expect_error(validate_section_formats(transform(raw, program_only = replace(as.character(program_only), 3, "yes"))),
               "program_only must be TRUE or FALSE, got yes")
  expect_error(validate_section_formats(raw[c("axis", "code", "format", "note")]), "no program_only column")
  expect_error(validate_section_formats(transform(raw, axis = replace(axis, 1, "place"))), "axis must be one of")
  expect_error(validate_section_formats(transform(raw, format = replace(format, 1, "online"))),
               "a length format must be one of")
  expect_error(validate_section_formats(transform(raw, code = replace(code, 2, " 1 "))),
               "more than one length row for 1")
  expect_error(validate_section_formats(raw[raw$axis == "length", ]), "no row for the delivery axis")
  # A part of term the settings file calls an intersession is one here too.
  expect_error(validate_section_formats(raw, intersession = "INT"), "INT as an intersession part of term")
  with_int <- rbind(raw, data.frame(axis = "length", code = "INT", format = "intersession", program_only = FALSE, note = ""))
  expect_equal(nrow(validate_section_formats(with_int, intersession = "INT")), 9L)
})

test_that("each institution's own format file reads every intersession code as an intersession", {
  for (id in c("unm", "demo")) {
    dir <- file.path(cedar_base_dir, "institution", id)
    formats <- utils::read.csv(file.path(dir, "section_formats.csv"), colClasses = "character", na.strings = NULL)
    settings <- utils::read.csv(file.path(dir, "settings.csv"), colClasses = "character", na.strings = NULL)
    intersession <- unlist(strsplit(settings$value[settings$setting == "intersession_parts_of_term"], "|", fixed = TRUE))
    expect_equal(names(formats), CEDAR_CONFIG_FILE_SPECS$section_formats, info = id)
    expect_silent(validated <- validate_section_formats(formats, intersession))
    # UNM keeps its accelerated online programs' sections under one delivery
    # code (the user, 2026-12-22); the demo has none.
    expect_equal(paste(validated$axis, validated$code)[validated$program_only],
                 if (id == "unm") "delivery MOPS" else character(0), info = id)
  }
})

test_that("a row gets its format from its own term's section, by term and CRN", {
  out <- attach_section_format(sf01_rows, sf01_sections, section_formats_sf)
  expect_equal(nrow(out), 5L)
  expect_equal(as.character(out$length_format),
               c("Full term", "Second half", "First half", "Not classified", "Another calendar"))
  # CRN 10001 is another section each term; 10004's section is on the schedule
  # in another term only, so its delivery is not known.
  expect_equal(as.character(out$delivery_format),
               c("In person", "Online", "In person", "Not classified", "Not classified"))
  expect_equal(out$delivery_code, c("ENH", "ONL", "", "SL", NA))
  expect_equal(levels(out$length_format),
               c(unname(CEDAR_SECTION_LENGTH_LABELS), CEDAR_SECTION_FORMAT_NOT_CLASSIFIED))
  expect_equal(levels(out$delivery_format),
               c(unname(CEDAR_SECTION_DELIVERY_LABELS), CEDAR_SECTION_FORMAT_NOT_CLASSIFIED))
})

test_that("a row is a program's own section only where the file marks its code", {
  expect_equal(attach_section_format(sf01_rows, sf01_sections, section_formats_sf)$program_only, rep(FALSE, 5))
  # The online code marked as kept for a program's students: only the row whose
  # own term's section is online (10001 in 2021) is one. 10004's section is
  # online in another term only, so its row is not; 10003's codes are ones the
  # file does not hold, and stay Not classified, never program-only.
  marked <- transform(section_formats_sf, program_only = axis == "delivery" & code == "ONL")
  out <- attach_section_format(sf01_rows, sf01_sections, marked)
  expect_equal(out$program_only, c(FALSE, TRUE, FALSE, FALSE, FALSE))
  expect_equal(as.character(out$delivery_format[out$program_only]), "Online")
  # A part of term can mark one too, and a code is read on its own axis: the
  # blank part of term (10004's row) marks that row, never 10002's, whose
  # blank is its delivery.
  marked <- transform(section_formats_sf, program_only = axis == "length" & code == "1H")
  expect_equal(attach_section_format(sf01_rows, sf01_sections, marked)$program_only, c(FALSE, FALSE, TRUE, FALSE, FALSE))
  marked <- transform(section_formats_sf, program_only = axis == "length" & code == "")
  expect_equal(attach_section_format(sf01_rows, sf01_sections, marked)$program_only, c(FALSE, FALSE, FALSE, FALSE, TRUE))
  # The file as read, before validate_section_formats(), is refused.
  expect_error(attach_section_format(sf01_rows, sf01_sections, transform(section_formats_sf, program_only = "FALSE")),
               "validate_section_formats")
})

test_that("leaving out a program's own sections counts each section by its term and CRN", {
  # CRN 10001 is one section in Fall 2020 (ENH) and another in Fall 2021
  # (ONL): with both codes marked, two sections are left out, not one.
  marked <- transform(section_formats_sf, program_only = axis == "delivery" & code %in% c("ENH", "ONL"))
  kept <- leave_out_program_sections(attach_section_format(sf01_rows, sf01_sections, marked))
  expect_identical(kept$crn, c("10002", "10003", "10004"))
  expect_identical(attr(kept, "program_only_left_out"), list(n_attempts = 2L, n_sections = 2L))
  expect_error(leave_out_program_sections(sf01_rows), "attach_section_format")
  expect_identical(program_only_choice(NULL), "keep")
  expect_error(program_only_choice(c("keep", "leave_out")), "program_only must be one of")
})

test_that("the rows with no format are counted by the code that has none", {
  gaps <- section_format_gaps(attach_section_format(sf01_rows, sf01_sections, section_formats_sf))
  expect_equal(gaps$axis, c("length", "delivery", "delivery"))
  expect_equal(gaps$code, c("XX", "SL", NA))
  expect_equal(gaps$n, c(1L, 1L, 1L))
  classified <- attach_section_format(sf01_rows[1:3, ], sf01_sections, section_formats_sf)
  expect_equal(nrow(section_format_gaps(classified)), 0L)
})

test_that("a section with two delivery methods, or a table without its columns, stops the call", {
  twice <- rbind(sf01_sections, data.frame(term = 202180L, crn = "10002", delivery_method = "ONL"))
  expect_error(attach_section_format(sf01_rows, twice, section_formats_sf), "two delivery methods")
  # The same section listed twice the same way is one section.
  again <- rbind(sf01_sections, sf01_sections[1, ])
  expect_equal(attach_section_format(sf01_rows, again, section_formats_sf)$delivery_code,
               c("ENH", "ONL", "", "SL", NA))
  expect_error(attach_section_format(sf01_rows[c("term", "crn")], sf01_sections, section_formats_sf), "part_term")
  expect_error(attach_section_format(sf01_rows, sf01_sections[c("term", "crn")], section_formats_sf),
               "delivery_method")
  expect_error(section_format_gaps(sf01_rows), "attach_section_format")
})
