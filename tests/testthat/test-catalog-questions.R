test_that("a reading's open items carry their catalog passage and its write-up", {
  f <- normalization_fixture(withr::local_tempdir())
  # Change: the designed reading also asks whether permission is required for
  # admission, and its triage writes up Combined Biology only.
  proposal <- compiler_biology_proposal
  proposal$questions <- list(list(block_id = "b-c83ed948337af5e15eada1e2", question = "Is department permission required, or only advised?"))
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = proposal,
                  triage = list(catalog_triage_entry_designed))
  rows <- degree_reading_question_rows(reading, f$program$packet)
  expect_equal(rows$item, c("rule:combined-scope", "question:1"))
  expect_equal(rows$kind, c("rule", "question"))
  expect_equal(rows$sorted, c(TRUE, FALSE))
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

test_that("a triage that names no open item, names one twice or a retired field stops", {
  f <- normalization_fixture(withr::local_tempdir())
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = compiler_biology_proposal)
  triage <- function(...) { sorted <- reading; sorted$triage <- list(...); sorted }
  expect_error(degree_reading_question_rows(triage(modifyList(catalog_triage_entry_designed, list(item = "question:1"))), f$program$packet),
               "names no open item, or names one twice: question:1")
  expect_error(degree_reading_question_rows(triage(catalog_triage_entry_designed, catalog_triage_entry_designed), f$program$packet),
               "names one twice: rule:combined-scope")
  # Who settles an issue, and the question to send, are no longer written up.
  expect_error(degree_reading_question_rows(triage(modifyList(catalog_triage_entry_designed, list(settled_by = "catalog", ask = "?"))), f$program$packet),
               "unknown triage fields: settled_by, ask")
  # No triage at all: every item is listed, none of them sorted.
  expect_equal(degree_reading_question_rows(reading, f$program$packet)$sorted, FALSE)
})

test_that("an issue is written up once, and an item that repeats it names it", {
  f <- normalization_fixture(withr::local_tempdir())
  proposal <- compiler_biology_proposal
  proposal$questions <- list(list(block_id = "b-12cf2b1d2a007e540e5f8c49", question = "Does BIOL 200 replace the pair?"))
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = proposal)
  triage <- function(...) { sorted <- reading; sorted$triage <- list(...); sorted }
  repeat_entry <- list(item = "question:1", same_as = "rule:combined-scope")
  rows <- degree_reading_question_rows(triage(catalog_triage_entry_designed, repeat_entry), f$program$packet)
  expect_equal(rows$issue, c("rule:combined-scope", "rule:combined-scope"))
  expect_equal(rows$headline, c(catalog_triage_entry_designed$headline, ""))
  # Every problem with the write-ups is named at once.
  bare <- list(item = "rule:combined-scope", problem = "spelling", note = "x")
  repeated <- modifyList(repeat_entry, list(why = "Again."))
  err <- tryCatch(degree_reading_question_rows(triage(bare, repeated), f$program$packet), error = conditionMessage)
  for (part in c("unknown triage fields: note",
                 "question:1: it repeats rule:combined-scope, so it carries no write-up of its own",
                 "rule:combined-scope: needs headline, why", "rule:combined-scope: problem must be one of numbers, courses, wording, elsewhere")) {
    expect_true(grepl(part, err, fixed = TRUE), info = part)
  }
  expect_error(degree_reading_question_rows(triage(catalog_triage_entry_designed, modifyList(repeat_entry, list(same_as = "question:1"))),
                                            f$program$packet), "question:1: same_as names no entry that leads an issue")
  # Every issue names its kind, whatever CEDAR's map does about it.
  unkinded <- catalog_triage_entry_designed; unkinded$problem <- NULL
  unkinded$on_map <- "The map plans BIOL 200 as both."
  expect_error(degree_reading_question_rows(triage(unkinded), f$program$packet), "rule:combined-scope: problem must be one of")
})

test_that("each issue quotes its rule's citations, then the passages no citation comes from", {
  f <- normalization_fixture(withr::local_tempdir())
  # Change: a question on the passage the rule cites joins its issue, and a
  # second question on the admission passage stands alone.
  proposal <- compiler_biology_proposal
  proposal$questions <- list(list(block_id = "b-12cf2b1d2a007e540e5f8c49", question = "Does BIOL 200 replace the pair?"),
                             list(block_id = "b-c83ed948337af5e15eada1e2", question = "Is department permission required?"))
  reading <- list(program_id = f$program$packet$program_id, unit_key = f$unit$key, proposal = proposal,
    triage = list(catalog_triage_entry_designed, list(item = "question:1", same_as = "rule:combined-scope")))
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
  expect_equal(names(joined$questions), CATALOG_ISSUE_ITEM_COLUMNS)
  expect_equal(total$reading, q$reading[1])
  expect_equal(total$issue, "rule:combined-scope")
  expect_equal(unlist(total[c("headline", "problem", "why")], use.names = FALSE), rep("", 3))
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

test_that("each issue is one row: its write-up, where it stands, its program's map and the catalog's words", {
  # Change: Biology's catalog id is a draft map's, as a compiled board's would be.
  status <- degree_board_status_demo
  status$catalog_id[1] <- "demo-biology-draft"
  issues <- catalog_issue_rows(catalog_questions_designed, catalog_quotes_designed, status, catalog_issue_status_designed)
  # Programs sort by subject: Biology before History, whatever the degree, and
  # an education degree by its field.
  expect_equal(catalog_issue_program_key(c("Bachelor of Science in Education in Physical Education", "Minor in Chemistry",
                                           "Bachelor of Business Administration")),
               c("physical education", "chemistry", "bachelor of business administration"))
  expect_equal(issues$program, c(rep("Bachelor of Science in Biology", 2), "Bachelor of Arts in History"))
  expect_equal(issues$problem_label, c("Wording that reads two ways", "Not sorted yet", "Wording that reads two ways"))
  expect_equal(issues$headline[1], "Does Combined Biology replace both Biology I and its lab?")
  # An item no triage names stands by its own question.
  expect_equal(issues$headline[2], "Is department permission required for admission, or only advised?")
  # Where each stands: the rule has no row, so it is open and unclear; the
  # question was found to be no issue; History's map reads its passage one
  # way, which makes it CEDAR's guess, and a later catalog says it plainly.
  expect_equal(issues$cedar_status, c("open", "not_an_issue", "provisional"))
  expect_equal(issues$cedar_label, c("Open for CEDAR", "Not an issue", "CEDAR's guess"))
  expect_equal(issues$cedar_note, c("", catalog_issue_status_designed$cedar_note[1], "The map plans 12 elective credits."))
  expect_equal(issues$catalog_status, c("unclear", "unclear", "clarified"))
  expect_equal(issues$catalog_note, c("", "", catalog_issue_status_designed$catalog_note[2]))
  expect_equal(issues$decided, c("", "2026-12-05", "2026-12-06"))
  expect_equal(issues$map, c("Draft map", "Draft map", "No map"))
  expect_equal(issues$items, c(1L, 1L, 1L))
  # The page lists all but the one found to be no issue.
  expect_equal(catalog_issue_listed(issues)$issue, c("rule:combined-scope", "passage:b-hist-pool"))
  # The rule's two quotes, each with the page it is on: the program's, and its
  # concentration's own address.
  expect_equal(issues$quotes[[1]]$quote, c("Combined Biology (4)", "BIOL200 - Combined Biology (4)"))
  expect_equal(issues$quotes[[1]]$section, c("Program requirements", "Cellular Biology \u00b7 Concentration Requirements"))
  expect_equal(issues$quotes[[1]]$catalog_url, paste0("https://catalog.example.invalid/#/programs/biology", c("", "/cellular")))
  # Change: History's issue has the same key as Biology's question, as
  # question:1 is in many readings; Biology's status is not History's.
  shared <- catalog_questions_designed
  shared$item[3] <- shared$issue[3] <- "question:1"
  same_key <- catalog_issue_rows(shared, transform(catalog_quotes_designed, issue = ifelse(program_id == "history", "question:1", issue)),
                                 status, catalog_issue_status_designed)
  expect_equal(same_key$cedar_status, c("open", "not_an_issue", "provisional"))
  expect_equal(same_key$catalog_status, c("unclear", "unclear", "unclear"))
  # Change: the question repeats the rule, so the two are one issue of two items.
  q <- catalog_questions_designed
  q$issue[2] <- "rule:combined-scope"
  one <- catalog_issue_rows(q, catalog_quotes_designed[-2, ], status, catalog_issue_status_designed[2, ])
  expect_equal(nrow(one), 2L)
  expect_equal(one$items[one$issue == "rule:combined-scope"], 2L)
  # The scan's totals, for a program CEDAR has not read.
  scan <- catalog_issue_rows(catalog_total_question_designed,
    data.frame(reading = "", issue = "total", block_id = "", catalog_total_quotes_designed), status, catalog_issue_status_designed[0, ])
  expect_equal(scan$map, "Not read by CEDAR yet")
  expect_equal(scan$cedar_status, "open")
  expect_equal(scan$quotes[[1]], tibble::as_tibble(catalog_total_quotes_designed[c("section", "quote", "quote_kind", "catalog_url")]))
})

test_that("the status table is read with every problem named at once", {
  dir <- write_catalog_issue_status(catalog_issue_status_designed)
  expect_equal(read_catalog_issue_status(dir), catalog_issue_status_designed)
  # Change: one row each with an unknown code, a status without its note, no
  # status at all, a day written in words, the scan's total for a program CEDAR
  # has not read marked resolved, and a row naming an issue twice.
  bad <- catalog_issue_status_designed[c(1, 1, 1, 1, 1, 2, 2), ]
  bad$issue <- c("question:1", "question:2", "question:3", "question:4", "total", "passage:b-hist-pool", "passage:b-hist-pool")
  bad$cedar_status <- c("checked", "resolved", "", "not_an_issue", "resolved", "", "")
  bad$cedar_note <- c("x", "", "", "x", "x", "", "")
  bad$catalog_status[3] <- ""
  bad$decided[4] <- "5 December 2026"
  bad$reading[5] <- ""
  err <- tryCatch(read_catalog_issue_status(write_catalog_issue_status(bad)), error = conditionMessage)
  for (part in c("cedar_status must be empty or one of resolved, not_an_issue",
                 "biology question:2: a CEDAR status and its note come together",
                 "biology question:3: sets no status",
                 "biology question:4: decided must be a day, YYYY-MM-DD",
                 "biology total: CEDAR has no reading of the program, so it cannot have resolved its degree total",
                 "an issue is named twice")) {
    expect_true(grepl(part, err, fixed = TRUE), info = part)
  }
})

test_that("an issue CEDAR resolved stays on the list, from the reading that raised it", {
  # Change: History's reading was revised and plans the credit line, so its
  # latest reading leaves nothing open; the status table says CEDAR resolved
  # the issue its earlier reading raised.
  latest <- catalog_questions_designed[1:2, CATALOG_ISSUE_ITEM_COLUMNS]
  earlier <- catalog_questions_designed[3, CATALOG_ISSUE_ITEM_COLUMNS]
  history_quotes <- catalog_quotes_designed[catalog_quotes_designed$program_id == "history", ]
  resolved <- catalog_issue_status_designed
  resolved$cedar_status[2] <- "resolved"; resolved$cedar_note[2] <- "CEDAR reads the credit line as the elective pool."
  kept <- carry_catalog_issues(resolved, latest, earlier, history_quotes)
  expect_equal(kept$questions$issue, catalog_questions_designed$issue)
  expect_equal(kept$questions$still_open, c(TRUE, TRUE, FALSE))
  expect_equal(kept$quotes, history_quotes)
  issues <- catalog_issue_rows(kept$questions, rbind(catalog_quotes_designed[catalog_quotes_designed$program_id == "biology", ], kept$quotes),
                               degree_board_status_demo, resolved)
  expect_equal(issues$cedar_label[3], "Resolved for CEDAR")
  expect_equal(issues$cedar_note[3], "CEDAR reads the credit line as the elective pool.")
  expect_equal(issues$catalog_label[3], "Clarified in the catalog")
  # Change: CEDAR marks Biology's rule resolved, though its reading still leaves it open.
  early <- rbind(resolved, transform(catalog_issue_status_designed[1, ], issue = "rule:combined-scope", reading = latest$reading[1],
                                     cedar_status = "resolved", cedar_note = "One course meets it."))
  expect_error(carry_catalog_issues(early, latest, earlier, history_quotes),
               "biology catalog_interpretations/2026-2027/biology.v1.json rule:combined-scope: marked resolved, but the reading still leaves it open")
  # Change: the earlier reading's issue has only a catalog status, so it would sit on the list with nothing open behind it.
  undecided <- catalog_issue_status_designed
  expect_error(carry_catalog_issues(undecided, latest, earlier, history_quotes),
               "no longer leaves it open: mark it resolved or not an issue")
  # Change: a row names an issue no reading raised.
  stray <- transform(resolved, issue = c("question:1", "passage:b-elsewhere"))
  expect_error(carry_catalog_issues(stray, latest, earlier, history_quotes), "the list holds no such issue")
  # Change: an earlier version raised the same item on the same passage the latest still leaves open.
  older <- transform(earlier, reading = "catalog_interpretations/2026-2027/history.v0.json")
  twice <- rbind(resolved[1, ], transform(resolved[2, ], reading = older$reading))
  expect_error(carry_catalog_issues(twice, catalog_questions_designed[CATALOG_ISSUE_ITEM_COLUMNS], older, history_quotes),
               "the latest reading still leaves the same item open on the same passage")
})

test_that("the issues filter by program, by kind, by where they stand for CEDAR and by the words in them", {
  # Change: no status is decided yet, so every issue is listed.
  issues <- catalog_issue_rows(catalog_questions_designed, catalog_quotes_designed, degree_board_status_demo, catalog_issue_status_designed[0, ])
  # A program is picked by its id: a program's name may hold a comma, and a
  # link's values are split on commas.
  expect_equal(unname(catalog_issue_program_choices(issues)), c("", "biology", "history"))
  expect_equal(names(catalog_issue_program_choices(issues)),
               c("All programs (2)", "Bachelor of Science in Biology (2)", "Bachelor of Arts in History (1)"))
  kinds <- catalog_issue_kind_counts(issues)
  expect_equal(kinds$value, c("", "numbers", "courses", "wording", "elsewhere"))
  # "Every kind" counts every issue listed, the unsorted one included.
  expect_equal(kinds$n, c(3L, 0L, 0L, 2L, 0L))
  statuses <- catalog_issue_status_counts(issues)
  expect_equal(statuses$value, c("", "open", "provisional", "resolved"))
  expect_equal(statuses$n, c(3L, 2L, 1L, 0L))
  expect_equal(filter_catalog_issues(issues, problem = "wording")$issue, c("rule:combined-scope", "passage:b-hist-pool"))
  expect_equal(filter_catalog_issues(issues, cedar = "provisional")$issue, "passage:b-hist-pool")
  expect_equal(filter_catalog_issues(issues, program = "history")$issue, "passage:b-hist-pool")
  expect_error(filter_catalog_issues(issues, program = "Bachelor of Arts in History"), "Unknown program")
  # The words may come from the catalog's quote or the status's note, in any case, all of them.
  expect_equal(filter_catalog_issues(issues, search = "combined BIOLOGY (4)")$issue, "rule:combined-scope")
  expect_equal(filter_catalog_issues(issues, search = "interview")$issue, "question:1")
  expect_equal(filter_catalog_issues(issues, search = "12 elective")$issue, "passage:b-hist-pool")
  expect_equal(nrow(filter_catalog_issues(issues, search = "combined interview")), 0L)
  expect_error(filter_catalog_issues(issues, problem = "spelling"), "Unknown problem")
  expect_error(filter_catalog_issues(issues, cedar = "done"), "Unknown status")
  expect_equal(catalog_issue_scope(), "Every issue")
  expect_equal(catalog_issue_scope("Bachelor of Science in Biology", "wording", "provisional", " lab "),
               "Kind of problem: Wording that reads two ways. Status: CEDAR's guess. Program: Bachelor of Science in Biology. Matching: \u201clab\u201d")
})

test_that("a map's unsettled issues are counted for Degree Explorer, and its line opens them", {
  testthat::local_edition(3)
  issues <- catalog_issue_rows(catalog_questions_designed, catalog_quotes_designed, degree_board_status_demo,
                               catalog_issue_status_designed)
  expect_equal(issues$catalog_id, c("demo-biology-draft", "demo-biology-draft", ""))
  maps <- catalog_issues_by_map(issues)
  # Biology's rule is open and its question was found to be no issue; History's
  # passage is CEDAR's guess, but History's reading drew no map.
  expect_equal(maps$catalog_id, "demo-biology-draft")
  expect_equal(maps$program_id, "biology")
  expect_equal(maps$n_unsettled, 1L)
  # Change: no status is decided, so Biology's question is open too.
  open <- catalog_issues_by_map(catalog_issue_rows(catalog_questions_designed, catalog_quotes_designed,
                                                   degree_board_status_demo, catalog_issue_status_designed[0, ]))
  expect_equal(open$n_unsettled, 2L)
  # Change: CEDAR resolves Biology's rule, so its map has nothing unsettled.
  settled <- issues
  settled$cedar_status[1] <- "resolved"
  expect_equal(nrow(catalog_issues_by_map(settled)), 0L)
  # CEDAR's guess is unsettled too: the map reads it one way, unconfirmed.
  guess <- issues
  guess$catalog_id[3] <- "demo-history-ba-2026"
  expect_equal(catalog_issues_by_map(guess)$n_unsettled, c(1L, 1L))
  expect_error(catalog_issues_by_map(issues[, setdiff(names(issues), "catalog_id")]), "catalog_id")
  # The line names how many, and opens Catalog Issues set to the program, by its id.
  one <- catalog_issue_map_note(maps, "demo-biology-draft")
  two <- catalog_issue_map_note(open, "demo-biology-draft")
  expect_equal(one$href, "?tab=catalog-issues&program=biology")
  expect_snapshot({
    cat(one$words, "\n")
    cat(two$words, "\n")
  })
  expect_null(catalog_issue_map_note(maps, "demo-history-ba-2026"))
  expect_null(catalog_issue_map_note(NULL, "demo-biology-draft"))
})

test_that("the issues read as a document", {
  testthat::local_edition(3)
  # Change: only History's status is decided, so the unsorted question stays listed.
  issues <- catalog_issue_listed(catalog_issue_rows(catalog_questions_designed, catalog_quotes_designed, degree_board_status_demo,
                                                    catalog_issue_status_designed[2, ]))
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
