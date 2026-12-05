test_that("a reading's open items carry their catalog passage, who can settle each and its write-up", {
  f <- normalization_fixture(withr::local_tempdir())
  # Change: the designed reading also asks whether permission is required for
  # admission, and its triage names the catalog for Combined Biology only.
  proposal <- compiler_biology_proposal
  proposal$questions <- list(list(block_id = "b-c83ed948337af5e15eada1e2", question = "Is department permission required, or only advised?"))
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = proposal,
                  triage = list(catalog_triage_entry_designed))
  rows <- degree_reading_question_rows(reading, f$program$packet)
  expect_equal(rows$item, c("rule:combined-scope", "question:1"))
  expect_equal(rows$kind, c("rule", "question"))
  expect_equal(rows$settled_by, c("catalog", ""))
  expect_equal(rows$question[2], "Is department permission required, or only advised?")
  # Each item leads its own issue; only the sorted one is written up.
  expect_equal(rows$issue, rows$item)
  expect_equal(rows$headline, c(catalog_triage_entry_designed$headline, ""))
  expect_equal(rows$problem, c("wording", ""))
  expect_equal(rows$why, c(catalog_triage_entry_designed$why, ""))
  expect_equal(rows$scan_total, c(FALSE, FALSE))
  # The passage is the packet's whole block, of which the rule cites a part.
  blocks <- f$unit$request$source_blocks
  cited <- blocks[[match("b-12cf2b1d2a007e540e5f8c49", catalog_normalization_ids(blocks))]]
  expect_equal(rows$passage[1], cited$text)
  expect_equal(rows$section[1], cited$section)
  expect_true(grepl("Combined Biology (4)", rows$passage[1], fixed = TRUE))
})

test_that("a triage that names no open item, names one twice or an unknown settler stops", {
  f <- normalization_fixture(withr::local_tempdir())
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = compiler_biology_proposal)
  triage <- function(...) { sorted <- reading; sorted$triage <- list(...); sorted }
  expect_error(degree_reading_question_rows(triage(modifyList(catalog_triage_entry_designed, list(item = "question:1"))), f$program$packet),
               "names no open item, or names one twice: question:1")
  expect_error(degree_reading_question_rows(triage(catalog_triage_entry_designed, catalog_triage_entry_designed), f$program$packet),
               "names one twice: rule:combined-scope")
  expect_error(degree_reading_question_rows(triage(modifyList(catalog_triage_entry_designed, list(settled_by = "registrar"))), f$program$packet),
               "settled_by must be one of catalog, capture, reading")
  # No triage at all: every item is listed, and none is said to be settled by anyone.
  expect_equal(degree_reading_question_rows(reading, f$program$packet)$settled_by, "")
})

test_that("an issue is written up once, and an item that repeats it names it", {
  f <- normalization_fixture(withr::local_tempdir())
  proposal <- compiler_biology_proposal
  proposal$questions <- list(list(block_id = "b-12cf2b1d2a007e540e5f8c49", question = "Does BIOL 200 replace the pair?"))
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = proposal)
  triage <- function(...) { sorted <- reading; sorted$triage <- list(...); sorted }
  repeat_entry <- list(item = "question:1", settled_by = "catalog", same_as = "rule:combined-scope")
  rows <- degree_reading_question_rows(triage(catalog_triage_entry_designed, repeat_entry), f$program$packet)
  expect_equal(rows$issue, c("rule:combined-scope", "rule:combined-scope"))
  expect_equal(rows$headline, c(catalog_triage_entry_designed$headline, ""))
  # Every problem with the write-ups is named at once.
  bare <- list(item = "rule:combined-scope", settled_by = "catalog", problem = "spelling", note = "x")
  repeated <- modifyList(repeat_entry, list(settled_by = "capture", why = "Again."))
  err <- tryCatch(degree_reading_question_rows(triage(bare, repeated), f$program$packet), error = conditionMessage)
  for (part in c("unknown triage fields: note", "question:1: its settled_by differs from rule:combined-scope's",
                 "question:1: it repeats rule:combined-scope, so it carries no write-up of its own",
                 "rule:combined-scope: needs headline, ask, why", "rule:combined-scope: problem must be one of numbers, courses, wording, elsewhere")) {
    expect_true(grepl(part, err, fixed = TRUE), info = part)
  }
  expect_error(degree_reading_question_rows(triage(catalog_triage_entry_designed, modifyList(repeat_entry, list(same_as = "question:1"))),
                                            f$program$packet), "question:1: same_as names no entry that leads an issue")
  # CEDAR's own items name no kind of catalog problem, and are never the scan's total.
  ours <- modifyList(catalog_triage_entry_designed, list(settled_by = "reading", scan_total = TRUE))
  err <- tryCatch(degree_reading_question_rows(triage(ours), f$program$packet), error = conditionMessage)
  expect_true(grepl("only an issue the catalog settles names a problem", err, fixed = TRUE))
  expect_true(grepl("only an issue the catalog settles can be the scan's total", err, fixed = TRUE))
})

test_that("each issue quotes its rule's citations, then the passages no citation comes from", {
  f <- normalization_fixture(withr::local_tempdir())
  # Change: a question on the passage the rule cites joins its issue, and a
  # second question on the admission passage stands alone.
  proposal <- compiler_biology_proposal
  proposal$questions <- list(list(block_id = "b-12cf2b1d2a007e540e5f8c49", question = "Does BIOL 200 replace the pair?"),
                             list(block_id = "b-c83ed948337af5e15eada1e2", question = "Is department permission required?"))
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = proposal,
    triage = list(catalog_triage_entry_designed, list(item = "question:1", settled_by = "catalog", same_as = "rule:combined-scope")))
  quotes <- degree_reading_quote_rows(reading, f$program$packet)
  blocks <- f$unit$request$source_blocks
  admission <- blocks[[match("b-c83ed948337af5e15eada1e2", catalog_normalization_ids(blocks))]]
  # The rule's quote stands for its passage, which the question would repeat whole.
  expect_equal(quotes$issue, c("rule:combined-scope", "question:2"))
  expect_equal(quotes$quote, c("Combined Biology (4)", admission$text))
  expect_equal(quotes$section[2], admission$section)
})

test_that("each quote is words on the page its link opens: a concentration's on its own address, a record field as the page shows it", {
  f <- normalization_fixture(withr::local_tempdir())
  # Change: questions on the program's admission passage, on the concentration's
  # requirements and on the program's Degree Hours field.
  proposal <- compiler_biology_proposal
  proposal$questions <- list(list(block_id = "b-c83ed948337af5e15eada1e2", question = "Is department permission required?"),
                             list(block_id = "b-d0c4bcb6e7a2da072eaa9347", question = "Which courses complete the concentration?"),
                             list(block_id = "b-70866de17388f7d2b5a24491", question = "Is the degree 120 credits?"))
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = proposal,
    triage = list(catalog_triage_entry_designed))
  quotes <- degree_reading_quote_rows(reading, f$program$packet)
  blocks <- f$unit$request$source_blocks
  block <- function(id) blocks[[match(id, catalog_normalization_ids(blocks))]]
  admission <- block("b-c83ed948337af5e15eada1e2"); concentration <- block("b-d0c4bcb6e7a2da072eaa9347")
  documents <- f$unit$request$documents
  program_url <- documents[[match(paste0("programs:", reading$program_id), vapply(documents, function(d) d$id, ""))]]$catalog_url
  asked <- function(issue) quotes[quotes$issue == issue, ]
  expect_equal(unlist(asked("question:1")[c("section", "catalog_url")], use.names = FALSE), c(admission$section, program_url))
  # The packet links the concentration to its program's page, where it is
  # closed: the quote names it and opens it.
  expect_equal(concentration$entity_id, "specializations:cellular")
  expect_equal(unlist(asked("question:2")[c("section", "catalog_url")], use.names = FALSE),
               c(paste(concentration$title, "\u00b7", concentration$section), paste0(program_url, "/cellular")))
  # The field as the page shows it, under its heading; the passage holds it as stored ("\"120\"").
  expect_equal(block("b-70866de17388f7d2b5a24491")$text, "\"120\"")
  expect_equal(unlist(asked("question:3")[c("section", "quote", "quote_kind", "catalog_url")], use.names = FALSE),
               c("Degree Hours", "120", "field", program_url))
  expect_equal(asked("question:2")$quote_kind, "passage")
  # Change: a question on a record field whose display CEDAR does not declare stops.
  proposal$questions <- list(list(block_id = "b-5450e022abf0d057ec85a9ce", question = "Is this the program's name?"))
  reading$proposal <- proposal
  expect_error(degree_reading_quote_rows(reading, f$program$packet),
               "CATALOG_RECORD_FIELDS does not say how the catalog's page shows it")
  # A stored choice is the word the page prints; an empty field quotes nothing;
  # a choice CEDAR does not declare stops.
  expect_equal(catalog_record_field_shown("concentrationRequired", "\"concentrationRequiredYes\"", "Biology")$quote, "Yes")
  expect_equal(catalog_record_field_shown("graduateAdmissionsRequirements", "\"\"", "Biology"),
               list(heading = "Admissions Requirements", quote = ""))
  expect_error(catalog_record_field_shown("concentrationRequired", "\"concentrationRequiredMaybe\"", "Biology"),
               "does not say what the catalog's page prints for it")
})

test_that("the scan's degree total is quoted in the page's own words", {
  # The field under its heading, and the section's line as the section prints
  # it, spaces around the dash, where the scan's flag reads 128-130.
  got <- catalog_total_conflict_quotes(catalog_total_records_designed, catalog_total_question_designed, "https://catalog.example.invalid/")
  for (col in names(catalog_total_quotes_designed)) expect_equal(got[[col]], catalog_total_quotes_designed[[col]])
  expect_error(catalog_total_conflict_quotes(catalog_total_records_designed[2], catalog_total_question_designed, "https://catalog.example.invalid/"),
               "holds no single record for a program the scan flags: biology")
})

test_that("the catalog scan's degree total joins the reading that asks about it", {
  q <- catalog_questions_designed
  q$scan_total <- q$item == "rule:combined-scope"
  joined <- join_catalog_total_conflicts(q, catalog_total_question_designed, catalog_total_quotes_designed)
  total <- joined$questions[joined$questions$item == "total", ]
  expect_equal(names(joined$questions), CEDAR_CONFIG_FILE_SPECS$degree_reading_questions)
  expect_equal(total$reading, q$reading[1])
  expect_equal(total$issue, "rule:combined-scope")
  expect_equal(unlist(total[c("headline", "problem", "ask", "why")], use.names = FALSE), rep("", 4))
  expect_equal(joined$quotes$issue, rep("rule:combined-scope", 2))
  expect_equal(joined$quotes$quote, catalog_total_quotes_designed$quote)
  expect_equal(joined$quotes$catalog_url, catalog_total_quotes_designed$catalog_url)
  # No reading asks: the scan's row stands as its own issue, written up.
  alone <- join_catalog_total_conflicts(transform(q, scan_total = FALSE), catalog_total_question_designed, catalog_total_quotes_designed)
  expect_equal(alone$questions$issue[4], "total")
  expect_equal(alone$questions$headline[4], "The catalog gives this degree two totals")
  # A reading that claims a total the scan does not flag stops.
  expect_error(join_catalog_total_conflicts(q, catalog_total_question_designed[0, ], catalog_total_quotes_designed), "the scan flags no total for")
})

test_that("each issue is one row: its side, its write-up, its program's map and the catalog's words", {
  # Change: Biology's catalog id is a draft map's, as a compiled board's would be.
  status <- degree_board_status_demo
  status$catalog_id[1] <- "demo-biology-draft"
  issues <- catalog_issue_rows(catalog_questions_designed, catalog_quotes_designed, status)
  # Programs sort by subject: Biology before History, whatever the degree, and
  # an education degree by its field.
  expect_equal(catalog_issue_program_key(c("Bachelor of Science in Education in Physical Education", "Minor in Chemistry",
                                           "Bachelor of Business Administration")),
               c("physical education", "chemistry", "bachelor of business administration"))
  expect_equal(issues$program, c(rep("Bachelor of Science in Biology", 2), "Bachelor of Arts in History"))
  expect_equal(issues$side, c("catalog", "unsorted", "cedar"))
  expect_equal(issues$problem_label, c("Wording that reads two ways", "", ""))
  expect_equal(issues$headline[1], "Does Combined Biology replace both Biology I and its lab?")
  # An item no triage names stands by its own question, and says it is not sorted.
  expect_equal(issues$headline[2], "Is department permission required for admission, or only advised?")
  expect_equal(issues$who[2], "Not sorted yet")
  expect_equal(issues$who[1], "The program's department, or the catalog office")
  expect_equal(issues$map, c("Draft map", "Draft map", "No map"))
  expect_equal(issues$items, c(1L, 1L, 1L))
  # The rule's two quotes, each with the page it is on: the program's, and its
  # concentration's own address.
  expect_equal(issues$quotes[[1]]$quote, c("Combined Biology (4)", "BIOL200 - Combined Biology (4)"))
  expect_equal(issues$quotes[[1]]$section, c("Program requirements", "Cellular Biology \u00b7 Concentration Requirements"))
  expect_equal(issues$quotes[[1]]$catalog_url, paste0("https://catalog.example.invalid/#/programs/biology", c("", "/cellular")))
  # Change: the question repeats the rule, so the two are one issue of two items.
  q <- catalog_questions_designed
  q$issue[2] <- "rule:combined-scope"
  one <- catalog_issue_rows(q, catalog_quotes_designed[-2, ], status)
  expect_equal(nrow(one), 2L)
  expect_equal(one$items[one$issue == "rule:combined-scope"], 2L)
  # The scan's totals, for a program CEDAR has not read.
  scan <- catalog_issue_rows(catalog_total_question_designed,
    data.frame(reading = "", issue = "total", block_id = "", catalog_total_quotes_designed), status)
  expect_equal(scan$map, "Not read by CEDAR yet")
  expect_equal(scan$quotes[[1]], tibble::as_tibble(catalog_total_quotes_designed[c("section", "quote", "quote_kind", "catalog_url")]))
})

test_that("the issues filter by program, by kind and by the words in them", {
  issues <- catalog_issue_rows(catalog_questions_designed, catalog_quotes_designed, degree_board_status_demo)
  expect_equal(unname(catalog_issue_program_choices(issues)), c("", "Bachelor of Science in Biology", "Bachelor of Arts in History"))
  expect_equal(names(catalog_issue_program_choices(issues))[1], "All programs (2)")
  kinds <- catalog_issue_kind_counts(issues)
  expect_equal(kinds$value, c("", "numbers", "courses", "wording", "elsewhere"))
  # "Every kind" counts the list as it opens: the catalog's issue and the
  # unsorted one, not CEDAR's own (listed apart). Only the catalog's has a kind.
  expect_equal(kinds$n, c(2L, 0L, 0L, 1L, 0L))
  expect_equal(kinds$n[1], nrow(filter_catalog_issues(issues[issues$side != "cedar", ])))
  expect_equal(filter_catalog_issues(issues, problem = "wording")$issue, "rule:combined-scope")
  expect_equal(filter_catalog_issues(issues, program = "Bachelor of Arts in History")$side, "cedar")
  # The words may come from the catalog's quote, in any case, all of them.
  expect_equal(filter_catalog_issues(issues, search = "combined BIOLOGY (4)")$issue, "rule:combined-scope")
  expect_equal(filter_catalog_issues(issues, search = "interview")$issue, "question:1")
  expect_equal(nrow(filter_catalog_issues(issues, search = "combined interview")), 0L)
  expect_error(filter_catalog_issues(issues, problem = "spelling"), "Unknown problem")
  expect_equal(catalog_issue_scope(), "Every open issue")
  expect_equal(catalog_issue_scope("Bachelor of Science in Biology", "wording", " lab "),
               "Kind of problem: Wording that reads two ways. Program: Bachelor of Science in Biology. Matching: \u201clab\u201d")
})

test_that("the issues read as a document to send", {
  testthat::local_edition(3)
  issues <- catalog_issue_rows(catalog_questions_designed, catalog_quotes_designed, degree_board_status_demo)
  expect_snapshot(cat(format_catalog_issues(issues, catalog_issue_scope())))
  expect_snapshot(cat(format_catalog_issues(issues[0, ], catalog_issue_scope(problem = "numbers"))))
})

test_that("each compiled board is listed with its reading's status and what it leaves out", {
  boards <- list(status = degree_board_status_demo, catalog = test_degree_catalog)
  rows <- degree_draft_board_rows(boards)
  expect_equal(nrow(rows), 1L)
  biology <- test_degree_catalog$catalogs[test_degree_catalog$catalogs$catalog_id == "demo-biology-bs-2026", ]
  expect_equal(rows$degree, biology$degree_label)
  expect_equal(rows$review, degree_board_status_demo$note[1])
  expect_equal(rows$note, biology$notes)
})
