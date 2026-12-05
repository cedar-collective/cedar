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

test_that("the catalog scan's degree total joins the reading that asks about it", {
  q <- catalog_questions_designed
  q$scan_total <- q$item == "rule:combined-scope"
  joined <- join_catalog_total_conflicts(q, catalog_total_question_designed)
  total <- joined$questions[joined$questions$item == "total", ]
  expect_equal(names(joined$questions), CEDAR_CONFIG_FILE_SPECS$degree_reading_questions)
  expect_equal(total$reading, q$reading[1])
  expect_equal(total$issue, "rule:combined-scope")
  expect_equal(unlist(total[c("headline", "problem", "ask", "why")], use.names = FALSE), rep("", 4))
  expect_equal(joined$quotes$issue, "rule:combined-scope")
  expect_equal(joined$quotes$quote, catalog_total_question_designed$passage)
  # No reading asks: the scan's row stands as its own issue, written up.
  alone <- join_catalog_total_conflicts(transform(q, scan_total = FALSE), catalog_total_question_designed)
  expect_equal(alone$questions$issue[4], "total")
  expect_equal(alone$questions$headline[4], "The catalog gives this degree two totals")
  # A reading that claims a total the scan does not flag stops.
  expect_error(join_catalog_total_conflicts(q, catalog_total_question_designed[0, ]), "the scan flags no total for")
})

test_that("the list filters by who can settle an item and by program, in program order", {
  q <- catalog_questions_designed
  expect_equal(unname(catalog_question_settler_choices(q)), c("", "catalog", "capture", "reading", "none"))
  expect_equal(names(catalog_question_settler_choices(q)),
               c("Any (3)", "The catalog (1)", "CEDAR's copy of the catalog (0)", "CEDAR's reading (1)", "Not sorted yet (1)"))
  expect_equal(unname(catalog_question_program_choices(q)), c("", "Bachelor of Arts in History", "Bachelor of Science in Biology"))
  all <- catalog_question_rows(q)
  expect_equal(all$program, c("Bachelor of Arts in History", rep("Bachelor of Science in Biology", 2)))
  expect_equal(all$settled_by, c("CEDAR's reading", "The catalog", "Not sorted yet"))
  # A rule or a passage leads with its label; a question is its own words.
  expect_equal(all$question[3], "Is department permission required for admission, or only advised?")
  expect_true(startsWith(all$question[2], "Does Combined Biology replace both Biology I and its lab? The list"))
  expect_true(startsWith(all$question[1], "Unresolved source treatment: The credit wording"))
  expect_equal(all$location[2], "catalog_interpretations/2026-2027/biology.v1.json · rule combined-scope")
  expect_equal(catalog_question_rows(q, "none")$location, "catalog_interpretations/2026-2027/biology.v1.json · question 1")
  expect_equal(nrow(catalog_question_rows(q, "capture")), 0L)
  expect_equal(catalog_question_rows(q, "", "Bachelor of Arts in History")$settled_by, "CEDAR's reading")
  expect_error(catalog_question_rows(q, "registrar"), "Unknown settled_by")
})

test_that("the questions read as a document for the catalog office", {
  testthat::local_edition(3)
  q <- catalog_questions_designed
  expect_snapshot(cat(format_catalog_questions(catalog_question_rows(q), catalog_question_scope())))
  expect_snapshot(cat(format_catalog_questions(catalog_question_rows(q, "catalog"), catalog_question_scope("catalog"))))
  expect_snapshot(cat(format_catalog_questions(catalog_question_rows(q, "capture", "Bachelor of Arts in History"),
                                               catalog_question_scope("capture", "Bachelor of Arts in History"))))
})

test_that("each compiled board is listed with its reading's status and what it leaves out", {
  boards <- list(status = degree_board_status_demo, catalog = test_degree_catalog)
  rows <- degree_draft_board_rows(boards)
  expect_equal(nrow(rows), 1L)
  biology <- test_degree_catalog$catalogs[test_degree_catalog$catalogs$catalog_id == "demo-biology-bs-2026", ]
  expect_equal(rows$degree, biology$degree_label)
  expect_equal(rows$review, "Its catalog reading is not signed off in Catalog Readings.")
  expect_equal(rows$note, biology$notes)
})
