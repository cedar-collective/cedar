context("Changelog Helpers")

test_that("recent changelog item selection preserves order by default", {
  items <- lapply(letters[1:6], function(x) list(title = x))

  selected <- select_recent_changelog_items(items, max = 3)

  expect_equal(vapply(selected, `[[`, character(1), "title"), letters[1:3])
})

test_that("recent changelog item selection samples only from requested pool", {
  items <- lapply(letters[1:6], function(x) list(title = x))

  set.seed(42)
  selected <- select_recent_changelog_items(items, max = 3, random = TRUE, pool = 4)
  selected_titles <- vapply(selected, `[[`, character(1), "title")

  expect_length(selected_titles, 3)
  expect_true(all(selected_titles %in% letters[1:4]))
  expect_false(any(selected_titles %in% letters[5:6]))
})

test_that("every changelog entry is complete, newest first, and every link opens a page", {
  changelog <- load_changelog()
  versions <- vapply(changelog, `[[`, character(1), "version")
  expect_false(any(duplicated(versions)))
  dates <- as.Date(vapply(changelog, `[[`, character(1), "date"))
  expect_false(anyNA(dates))
  expect_false(is.unsorted(rev(dates)))
  for (entry in changelog) {
    expect_true(all(c("version", "date", "title", "type", "items") %in% names(entry)), info = entry$version)
    expect_gt(length(changelog_entry_items_html(entry)), 0)
  }
  # The rule since v2.2.0: every item of the version being written says what
  # it does for a reader (release-runbook.md#the-changelog).
  expect_true(all(vapply(changelog[[1]]$items, function(item) is.list(item) && nzchar(item$text %||% ""), logical(1))))

  highlights <- get_recent_highlights(max = Inf)
  improvements <- get_recent_improvements(max = Inf)
  # A highlight with no tab links to the Changelog.
  expect_true(all(vapply(highlights, function(x) all(c("title", "text", "icon") %in% names(x)), logical(1))))
  expect_true(all(vapply(highlights, function(x) x$icon %in% fontawesome::fa_metadata()$icon_names, logical(1))))
  tabs <- unlist(c(lapply(highlights, `[[`, "tab"), lapply(improvements, `[[`, "tab")))
  expect_true(all(vapply(tabs, function(tab) !is.null(cedar_tab_from_slug(tab)), logical(1))))

  # The homepage strip draws from the newest two releases.
  expect_gte(length(get_recent_highlights(max = 12, release_count = 2)), 4L)
})

test_that("the Changelog page shows the latest release once, then the earlier ones", {
  changelog <- load_changelog()
  latest <- get_recent_changelog(max_entries = 1)
  earlier <- get_earlier_changelog(after = 1)
  expect_identical(c(latest, earlier), changelog)
  expect_false(latest[[1]]$version %in% vapply(earlier, `[[`, character(1), "version"))
})

test_that("a release lists its items by what each does for a reader, escaped", {
  entry <- list(version = "v0.0.1", date = "2026-01-01", title = "A & B", type = "minor", items = list(
    list(kind = "hood", text = "Tests run faster."),
    list(kind = "new", text = "A page for <id>."),
    list(kind = "clearer", text = "Each count says who it counts.")))
  testthat::local_edition(3)
  expect_snapshot(cat(format_changelog_html(list(entry)), sep = "\n"))
  entry$items[[1]]$kind <- "optimization"
  expect_error(changelog_entry_items_html(entry), "kind must be one of")
})

test_that("the stamp a browser keeps changes with the version and with each item added to it", {
  entry <- list(version = "v0.0.1", highlights = list(list(title = "A"), list(title = "B")),
                items = list(list(kind = "new", text = "A page.")))
  expect_identical(cedar_changelog_stamp(entry), "v0.0.1/3")
  entry$items[[2]] <- list(kind = "clearer", text = "It says more.")
  expect_identical(cedar_changelog_stamp(entry), "v0.0.1/4")
  entry$version <- "v0.0.2"
  expect_identical(cedar_changelog_stamp(entry), "v0.0.2/4")
  expect_error(cedar_changelog_stamp(list(items = list())), "no version")
  # The file's own: its newest version and what that version lists.
  newest <- load_changelog()[[1]]
  expect_identical(cedar_changelog_stamp(),
                   paste0(newest$version, "/", length(newest$highlights) + length(newest$items)))
})

test_that("an announcement is one line with an id, and the shipped file is an announcement or none", {
  expect_null(validate_announcement(list(id = "", text = "", tab = "", link_text = "", until = "")))
  # Clearing the text takes it down, whatever else is left filled in.
  expect_null(validate_announcement(list(id = "refresh-late", text = " ", until = "2026-12-31")))
  full <- list(id = "refresh-late", text = "The data refresh is late today.", tab = "dfw-rates",
               link_text = "DFW Rates", until = "2026-12-31")
  expect_identical(validate_announcement(full), full)
  spec <- list(id = "refresh-late", text = "The data refresh is late today.")
  expect_identical(validate_announcement(spec), c(spec, list(tab = "", link_text = "", until = "")))
  expect_error(validate_announcement(list(text = "No id.")), "needs an `id`")
  expect_error(validate_announcement(list(id = "Refresh Late", text = "A name with a space.")), "needs an `id`")
  expect_error(validate_announcement(c(spec, list(colour = "red"))), "does not know the field colour")
  expect_error(validate_announcement(c(spec, list(tab = "no-such-page", link_text = "There"))), "address bar does not know")
  expect_error(validate_announcement(c(spec, list(tab = "dfw-rates"))), "go together")
  expect_error(validate_announcement(c(spec, list(link_text = "DFW Rates"))), "go together")
  expect_error(validate_announcement(c(spec, list(until = "next week"))), "YYYY-MM-DD")
  expect_error(validate_announcement(c(spec, list(until = "2026-02-30"))), "YYYY-MM-DD")
  expect_error(validate_announcement(list(id = "long", text = strrep("word ", 60))), "one line of at most 200")
  expect_error(validate_announcement(list(id = 7, text = "An id that is a number.")), "one line of text")
  expect_error(validate_announcement(NULL), "under `announcement:`")
  shipped <- load_announcement()
  expect_true(is.null(shipped) || nzchar(shipped$text))
})

test_that("each question Home features opens a page the address bar knows, and says where on it", {
  questions <- load_home_questions()
  expect_gte(length(questions), 3L)
  expect_true(all(vapply(questions, function(entry) entry[["tab"]] %in% names(CEDAR_TAB_SLUGS), logical(1))))
  expect_identical(validate_home_questions(questions), questions)

  # A file that would put a dead or mislabelled link on Home stops the app.
  unknown <- questions
  unknown[[1]][["tab"]] <- "no-such-page"
  expect_error(validate_home_questions(unknown), "does not know")
  elsewhere <- questions
  elsewhere[[1]][["where"]] <- "Somewhere else"
  expect_error(validate_home_questions(elsewhere), "says its answer is at")
  unlabelled <- questions
  unlabelled[[2]][["where"]] <- NULL
  expect_error(validate_home_questions(unlabelled), "needs `question`, `topic`, `tab` and `where`")
  statement <- questions
  statement[[1]][["question"]] <- "Students come back."
  expect_error(validate_home_questions(statement), "not a question")
  expect_error(validate_home_questions(list()), "lists no questions")

  # A question can open its page on a tab, when that page's links can name one.
  on_tab <- Filter(function(entry) !is.null(entry[["view"]]), questions)
  expect_gte(length(on_tab), 1L)
  views <- list(graduation = GRADUATION_VIEWS, holds = HOLDS_VIEWS,
                `course-dynamics` = names(COURSE_DYNAMICS_VIEWS))
  for (entry in on_tab) expect_true(entry[["view"]] %in% views[[entry[["tab"]]]], info = entry[["question"]])
  expect_equal(home_question_href(list(tab = "graduation", view = "credits")), "?tab=graduation&view=credits")
  expect_equal(home_question_href(list(tab = "graduation")), "?tab=graduation")
  no_tabs <- questions
  no_tabs[[which(vapply(questions, function(entry) entry[["tab"]] == "projections", logical(1)))]][["view"]] <- "summary"
  expect_error(validate_home_questions(no_tabs), "whose links cannot open one")

  # The wide box takes a question with a description, so there is always one.
  featured <- which(home_question_can_feature(questions))
  expect_gte(length(featured), 2L)
  wordy <- questions
  wordy[[featured[[1]]]][["description"]] <- strrep("word ", 70)
  expect_error(validate_home_questions(wordy), "at most 320 characters")
  plain <- lapply(questions, function(entry) entry[setdiff(names(entry), "description")])
  expect_error(validate_home_questions(plain), "none to feature")
})

test_that("UTF-8 changelog and spotlights load in the C locale", {
  old_locale <- Sys.getlocale("LC_CTYPE")
  on.exit(suppressWarnings(Sys.setlocale("LC_CTYPE", old_locale)), add = TRUE)
  expect_true(nzchar(suppressWarnings(Sys.setlocale("LC_CTYPE", "C"))))

  changelog <- load_changelog()
  spotlights <- load_feature_spotlights()

  expect_gte(length(changelog), 40L)
  expect_match(changelog[[1]]$title, intToUtf8(0x2014), fixed = TRUE)
  expect_gt(length(spotlights), 0L)
  expect_true(any(grepl("[^\\x01-\\x7F]", unlist(changelog), perl = TRUE)))
})
