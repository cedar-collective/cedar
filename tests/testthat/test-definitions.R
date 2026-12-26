context("Shared definition records")

test_that("current records point at code and guides that actually exist", {
  # validate_definition_registry() checks record *shape* only: that `guide`
  # matches a pattern and that `functions` are strings. Nothing else confirms
  # the targets resolve, so a renamed cone or a moved guide would leave the
  # published registry pointing at nothing. docs/developers/definitions.md
  # commits to this check ("current implementation references, guide/include
  # targets"). Historical records keep their original paths by design, so only
  # the current version of each definition is resolved here.
  for (definition in CEDAR_DEFINITIONS$definitions) {
    record <- cedar_definition(definition$id)
    for (source in record$implementation) {
      path <- file.path(cedar_base_dir, source$file)
      expect_true(file.exists(path), info = source$file)
      code <- paste(readLines(path, warn = FALSE), collapse = "\n")
      for (fn in source$functions) {
        expect_true(exists(fn, mode = "function"), info = fn)
        expect_match(code, paste0(fn, "\\s*<-\\s*function\\("), info = source$file)
      }
    }
    guide <- sub("#.*$", "", record$guide)
    expect_true(file.exists(file.path(cedar_base_dir, "docs", paste0(guide, ".md"))),
                info = record$guide)
  }
})

test_that("version lookup stays exact after a new version is selected", {
  registry <- CEDAR_DEFINITIONS
  original <- cedar_definition("registered", registry = registry)
  # Metadata input-contract fixture; no student/domain data are invented here.
  next_record <- registry$definitions[[1]]$versions[[1]]
  next_record$version <- "2.0.0"
  next_record$summary <- "A revised definition for this lookup test."
  registry$definitions[[1]]$versions[[2]] <- next_record
  registry$definitions[[1]]$current_version <- "2.0.0"

  expect_no_error(validate_definition_registry(registry))
  expect_identical(cedar_definition("registered", "1.0.0", registry), original)
  expect_identical(cedar_definition("registered", registry = registry)$summary, next_record$summary)
  expect_identical(cedar_definition("registered", registry = registry)$anchor, "registered-v2-0-0")
  expect_error(cedar_definition("registered", "9.0.0", registry), "Unknown definition version")
  expect_error(cedar_definition("unknown", registry = registry), "Unknown definition id")
})

test_that("malformed records cannot silently load", {
  expect_error(read_definition_registry(tempfile()), "not found")
  registry <- CEDAR_DEFINITIONS
  registry$schema_version <- 99L
  expect_error(validate_definition_registry(registry), "unsupported schema")
  registry <- CEDAR_DEFINITIONS
  registry$definitions[[1]]$versions[[1]]$denominator <- NULL
  expect_error(validate_definition_registry(registry), "required fields")
  registry <- CEDAR_DEFINITIONS
  registry$definitions[[1]]$versions[[2]] <- registry$definitions[[1]]$versions[[1]]
  expect_error(validate_definition_registry(registry), "duplicate versions")
  registry <- CEDAR_DEFINITIONS
  registry$definitions[[2]]$id <- registry$definitions[[1]]$id
  expect_error(validate_definition_registry(registry), "duplicate definition ids")
  registry <- CEDAR_DEFINITIONS
  registry$definitions[[1]]$current_version <- "9.0.0"
  expect_error(validate_definition_registry(registry), "current_version does not exist")
  registry <- CEDAR_DEFINITIONS
  registry$definitions[[1]]$plain <- NULL
  expect_error(validate_definition_registry(registry), "no plain text")
})

test_that("definition text survives a non-UTF-8 process locale", {
  old_locale <- Sys.getlocale("LC_CTYPE")
  on.exit(suppressWarnings(Sys.setlocale("LC_CTYPE", old_locale)), add = TRUE)
  expect_true(nzchar(suppressWarnings(Sys.setlocale("LC_CTYPE", "C"))))
  registry <- read_definition_registry(file.path(cedar_base_dir, "docs/_data/definitions.yml"))
  expect_identical(registry, CEDAR_DEFINITIONS)
})

test_that("user-guide includes select existing shared definitions", {
  files <- list.files(file.path(cedar_base_dir, "docs", "users"), "[.]md$", full.names = TRUE)
  content <- paste(vapply(files, function(file) paste(readLines(file, warn = FALSE), collapse = "\n"),
                          character(1)), collapse = "\n")
  pattern <- 'include definition-summary.html id="([a-z-]+)"'
  includes <- regmatches(content, gregexpr(pattern, content))[[1]]
  expect_gt(length(includes), 0)
  for (item in includes) {
    expect_no_error(cedar_definition(sub(pattern, "\\1", item)))
  }
})


test_that("app explanations render the registry and exact-version docs links", {
  suppressPackageStartupMessages({library(shiny); library(bslib); library(reactable)})
  load_funcs(cedar_base_dir, modules = TRUE)
  # Registry validation runs during normal loading. The renderer has one path
  # for all records; exercise that path once instead of repeating every record.
  record <- cedar_definition("registered")
  html <- as.character(cedar_definition_note("registered"))
  for (paragraph in cedar_definition_plain("registered")) {
    expect_match(html, htmltools::htmlEscape(paragraph), fixed = TRUE)
  }
  expect_match(html, paste0('data-definition-version="', record$version, '"'), fixed = TRUE)
  expect_match(html, paste0('href="https://cedarplatform.org/users/definitions#', record$anchor, '"'), fixed = TRUE)

  html <- as.character(pathwaysUI("pathways", campus_choices = c("ABQ", "EA")))
  expect_match(html, 'data-definition-id="roadblocks"', fixed = TRUE)

  gen_ed_html <- as.character(genEdExploreUI(
    "gen_ed_definition_test",
    gen_ed_assoc_sections,
    sort(unique(gen_ed_assoc_sections$department)),
    current_term = max(gen_ed_assoc_sections$term, na.rm = TRUE),
    default_term = max(gen_ed_assoc_sections$term, na.rm = TRUE)
  ))
  expect_match(gen_ed_html, 'data-definition-id="dfw"', fixed = TRUE)
  expect_match(gen_ed_html,
               paste0('data-definition-version="', cedar_definition("dfw")$version, '"'),
               fixed = TRUE)

  dept_gen_ed_html <- as.character(deptProfileGenEdUI("dept_gen_ed_definition_test"))
  expect_match(dept_gen_ed_html, 'data-definition-id="dfw"', fixed = TRUE)
})

test_that("every section concept is used by a page, and every page's concept exists", {
  # Pages are built in the modules and, for the tabs still inline (the Dept
  # Dashboard's sections), in ui.R and server.R.
  pages <- c(list.files(file.path(cedar_base_dir, "R", "modules"), pattern = "\\.R$", full.names = TRUE),
             file.path(cedar_base_dir, c("ui.R", "server.R")))
  used <- unlist(lapply(pages,
                        function(path) {
                          code <- paste(readLines(path, warn = FALSE), collapse = "\n")
                          regmatches(code, gregexpr('concept = "[^"]+"', code))[[1]]
                        }))
  used <- sub('^concept = "', "", sub('"$', "", used))
  expect_setequal(used, names(CEDAR_SECTION_CONCEPTS))
  expect_error(cedar_section_concept("no.such-section"), "Unknown section concept")
  expect_error(read_section_concepts(tempfile()), "not found")
})

test_that("every dialog's link to the statistics reaches a section of docs/methods", {
  pages <- c(list.files(file.path(cedar_base_dir, "R", c("features", "modules")), pattern = "\\.R$", full.names = TRUE),
             file.path(cedar_base_dir, c("ui.R", "server.R")))
  links <- unique(unlist(lapply(pages, function(path) {
    code <- paste(readLines(path, warn = FALSE), collapse = "\n")
    found <- regmatches(code, gregexpr('statistics = "[^"]+"', code))[[1]]
    sub('"$', "", sub('^statistics = "', "", found))
  })))
  expect_gt(length(links), 0L)
  sections <- unlist(lapply(list.files(file.path(cedar_base_dir, "docs", "methods"), "[.]md$", full.names = TRUE), function(path) {
    text <- readLines(path, warn = FALSE)
    anchors <- sub("^#+ .*\\{#([a-z0-9-]+)\\}\\s*$", "\\1", grep("^#+ .*\\{#[a-z0-9-]+\\}\\s*$", text, value = TRUE))
    paste0(sub("[.]md$", "", basename(path)), "#", anchors)
  }))
  expect_identical(anyDuplicated(sections), 0L)
  expect_identical(setdiff(links, sections), character())
})

test_that("dialogs and their concept paragraphs keep to a reader's words", {
  # What a dialog says is written for a dean, not an analyst: the statistics
  # are in docs/methods. These words are CEDAR's or a statistician's shorthand
  # and have each been replaced on every page; a new one is a regression.
  banned <- paste0("\\b(covariates?|SMD|treatment group|control group|anchors?|focal|cohorts?|baseline|",
                   "denominators?|numerators?|longitudinal|settled|right edge|proxy|student-terms?|",
                   "suppress(ed|ion)?|payload|regular terms?|stands? for|reads? (as|from|on))\\b")
  hits <- function(text, where) {
    text <- unlist(text)
    found <- grepl(banned, text, ignore.case = TRUE, perl = TRUE)
    if (any(found)) paste0(where, ": ", regmatches(text[found], regexpr(banned, text[found], ignore.case = TRUE, perl = TRUE)))
  }
  found <- character()
  found <- c(found, hits(CEDAR_SECTION_CONCEPTS, "concepts.yml"),
             unlist(lapply(CEDAR_DEFINITIONS$definitions, function(d) hits(d$plain, paste0("definitions.yml ", d$id)))))
  # The text inside every cedar_method_notes() call.
  pages <- c(list.files(file.path(cedar_base_dir, "R", c("features", "modules")), pattern = "\\.R$", full.names = TRUE),
             file.path(cedar_base_dir, c("ui.R", "server.R")))
  for (path in pages) {
    pd <- utils::getParseData(parse(path, keep.source = TRUE))
    calls <- pd$parent[pd$token == "SYMBOL_FUNCTION_CALL" & pd$text == "cedar_method_notes"]
    for (call in pd$parent[pd$id %in% calls]) {
      ids <- call
      repeat {
        more <- pd$id[pd$parent %in% ids & !pd$id %in% ids]
        if (length(more) == 0L) break
        ids <- c(ids, more)
      }
      # Prose only: an id such as a definition's has no space.
      strings <- pd[pd$id %in% ids & pd$token == "STR_CONST" & grepl(" ", pd$text, fixed = TRUE), c("line1", "text")]
      for (i in seq_len(nrow(strings))) {
        found <- c(found, hits(strings$text[[i]], paste0(basename(path), ":", strings$line1[[i]])))
      }
    }
  }
  expect_identical(found, character(), info = paste(found, collapse = "; "))
})
