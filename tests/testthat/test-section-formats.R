# Tests for the section formats: the institution's file (R/lists/section_formats.R)
# and the branch that gives a row its format (R/branches/section-formats.R).

test_that("the format file is refused when a row cannot be read as a format", {
  raw <- section_formats_sf[c("axis", "code", "format", "note")]
  expect_equal(validate_section_formats(raw)$line, 2:9)
  expect_error(validate_section_formats(transform(raw, axis = replace(axis, 1, "place"))), "axis must be one of")
  expect_error(validate_section_formats(transform(raw, format = replace(format, 1, "online"))),
               "a length format must be one of")
  expect_error(validate_section_formats(transform(raw, code = replace(code, 2, " 1 "))),
               "more than one length row for 1")
  expect_error(validate_section_formats(raw[raw$axis == "length", ]), "no row for the delivery axis")
  # A part of term the settings file calls an intersession is one here too.
  expect_error(validate_section_formats(raw, intersession = "INT"), "INT as an intersession part of term")
  with_int <- rbind(raw, data.frame(axis = "length", code = "INT", format = "intersession", note = ""))
  expect_equal(nrow(validate_section_formats(with_int, intersession = "INT")), 9L)
})

test_that("each institution's own format file reads every intersession code as an intersession", {
  for (id in c("unm", "demo")) {
    dir <- file.path(cedar_base_dir, "institution", id)
    formats <- utils::read.csv(file.path(dir, "section_formats.csv"), colClasses = "character", na.strings = NULL)
    settings <- utils::read.csv(file.path(dir, "settings.csv"), colClasses = "character", na.strings = NULL)
    intersession <- unlist(strsplit(settings$value[settings$setting == "intersession_parts_of_term"], "|", fixed = TRUE))
    expect_equal(names(formats), CEDAR_CONFIG_FILE_SPECS$section_formats, info = id)
    expect_silent(validate_section_formats(formats, intersession))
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
