# CEDAR Changelog Helper Functions
# Following CEDAR patterns for modular configuration

# Read a UTF-8 YAML file without asking R to translate it through the current
# process locale. yaml::read_yaml(path) delegates to readLines() without an
# encoding, which truncates multibyte text when R starts in the C locale.
read_utf8_yaml <- function(path) {
  size <- file.info(path)$size
  if (is.na(size)) stop("Cannot determine YAML file size: ", path)

  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  contents <- rawToChar(readBin(connection, what = "raw", n = size))
  Encoding(contents) <- "UTF-8"
  yaml::yaml.load(contents, eval.expr = FALSE)
}

# Load changelog from YAML file
load_changelog <- function() {
  changelog_file <- file.path(cedar_base_dir, "config", "changelog.yml")
  if (!file.exists(changelog_file)) {
    message("[changelog] Warning: changelog.yml not found at ", changelog_file)
    return(list())
  }
  
  tryCatch({
    changelog_data <- read_utf8_yaml(changelog_file)
    return(changelog_data$changelog)
  }, error = function(e) {
    message("[changelog] Error loading changelog: ", e$message)
    return(list())
  })
}

# Load evergreen homepage feature spotlights from YAML.
load_feature_spotlights <- function() {
  spotlights_file <- file.path(cedar_base_dir, "config", "feature_spotlights.yml")
  if (!file.exists(spotlights_file)) {
    message("[changelog] feature_spotlights.yml not found at ", spotlights_file)
    return(list())
  }

  tryCatch({
    spotlight_data <- read_utf8_yaml(spotlights_file)
    spotlights <- spotlight_data$spotlights
    if (is.null(spotlights)) list() else spotlights
  }, error = function(e) {
    message("[changelog] Error loading feature spotlights: ", e$message)
    list()
  })
}

# Pick one evergreen feature spotlight for the homepage. Changelog highlights
# stay chronological; this can rotate so useful-but-not-new features resurface.
get_feature_spotlight <- function() {
  spotlights <- load_feature_spotlights()
  if (length(spotlights) == 0) return(NULL)
  spotlights[[sample.int(length(spotlights), 1)]]
}

# The questions Home features above its page cards (config/home_questions.yml):
# each a question in a reader's words, the ?tab= slug of the page that answers
# it, and where on that page the answer is. The file ships with the code, so
# nothing here falls back: a missing file, a missing field or a tab that is not
# a known slug stops the app as it starts, where a default would put a dead
# link on the first page a reader sees.
load_home_questions <- function() {
  questions_file <- file.path(cedar_base_dir, "config", "home_questions.yml")
  if (!file.exists(questions_file)) {
    stop("[changelog.R] Home's questions file is missing: ", questions_file, call. = FALSE)
  }
  validate_home_questions(read_utf8_yaml(questions_file)[["questions"]])
}

# Each question is a list of four non-empty strings, its `question` ends in a
# question mark, its `tab` is a slug the address bar resolves, and its `where`
# names the page that slug opens, so a question cannot point at one page and
# say another. A `description` is optional and marks a question that can stand
# in the wide box; Home always has one there, so the file needs at least one.
validate_home_questions <- function(questions) {
  if (!is.list(questions) || length(questions) == 0L) {
    stop("[changelog.R] config/home_questions.yml lists no questions under `questions:`.", call. = FALSE)
  }
  fields <- c("question", "topic", "tab", "where")
  for (i in seq_along(questions)) {
    entry <- questions[[i]]
    given <- is.list(entry) && all(vapply(fields, function(field) {
      value <- entry[[field]]
      is.character(value) && length(value) == 1L && !is.na(value) && nzchar(trimws(value))
    }, logical(1)))
    if (!given) {
      stop("[changelog.R] Home question ", i, " needs `question`, `topic`, `tab` and `where`, each one line of text.",
           call. = FALSE)
    }
    if (!endsWith(trimws(entry[["question"]]), "?")) {
      stop("[changelog.R] Home question ", i, " is not a question (no question mark): ", entry[["question"]],
           call. = FALSE)
    }
    if (!entry[["tab"]] %in% names(CEDAR_TAB_SLUGS)) {
      stop("[changelog.R] Home question ", i, " names a tab the address bar does not know: ", entry[["tab"]],
           " (CEDAR_TAB_SLUGS in R/trunk/url-state.R).", call. = FALSE)
    }
    page <- CEDAR_TAB_SLUGS[[entry[["tab"]]]]
    if (!grepl(page, entry[["where"]], fixed = TRUE)) {
      stop("[changelog.R] Home question ", i, " opens ", page, " and says its answer is at: ", entry[["where"]],
           call. = FALSE)
    }
    if ("view" %in% names(entry)) {
      view <- entry[["view"]]
      if (!is.character(view) || length(view) != 1L || is.na(view) || !grepl("^[a-z0-9-]+$", view)) {
        stop("[changelog.R] Home question ", i, " has a `view` that is not a tab's value.", call. = FALSE)
      }
      if (!identical(CEDAR_SHARE_SPECS[[page]]$types[["view"]], "tab")) {
        stop("[changelog.R] Home question ", i, " names a tab inside ", page, ", whose links cannot open one ",
             "(CEDAR_SHARE_SPECS in R/trunk/url-state.R).", call. = FALSE)
      }
    }
    if ("description" %in% names(entry)) {
      description <- entry[["description"]]
      if (!is.character(description) || length(description) != 1L || is.na(description) ||
          !nzchar(trimws(description)) || nchar(description) > 320L) {
        stop("[changelog.R] Home question ", i, " has a `description` that is not text of at most 320 characters.",
             call. = FALSE)
      }
    }
  }
  if (!any(home_question_can_feature(questions))) {
    stop("[changelog.R] No question in config/home_questions.yml has a `description`, so Home has none to feature.",
         call. = FALSE)
  }
  questions
}

# The link a Home question opens: its page, on its tab when it names one.
home_question_href <- function(entry) {
  paste0("?tab=", entry[["tab"]], if (!is.null(entry[["view"]])) paste0("&view=", entry[["view"]]))
}

# Which questions can stand in Home's wide box: those with a description.
home_question_can_feature <- function(questions) {
  vapply(questions, function(entry) "description" %in% names(entry), logical(1))
}

# The announcement across the top of every page (config/announcement.yml): one
# line for the rare thing every reader should know, drawn by
# cedar_announcement_strip() (R/modules/ui-helpers.R). The file ships with the
# code and is read as the app starts, so nothing here falls back: a missing
# file or a field that cannot be shown stops the start, where a default would
# hide the one thing every reader was to be told.
load_announcement <- function() {
  announcement_file <- file.path(cedar_base_dir, "config", "announcement.yml")
  if (!file.exists(announcement_file)) {
    stop("[changelog.R] The announcement file is missing: ", announcement_file, call. = FALSE)
  }
  validate_announcement(read_utf8_yaml(announcement_file)[["announcement"]])
}

# NULL when `text` is empty (no announcement). Otherwise the five fields as
# strings, "" for one not given: `id` in lower case with hyphens, `text` one
# line of at most ANNOUNCEMENT_MAX_CHARS, `tab` a slug the address bar
# resolves with the `link_text` its link says, `until` a real day.
ANNOUNCEMENT_MAX_CHARS <- 200L
validate_announcement <- function(spec) {
  fields <- c("id", "text", "tab", "link_text", "until")
  if (!is.list(spec)) {
    stop("[changelog.R] config/announcement.yml needs its fields under `announcement:`.", call. = FALSE)
  }
  unknown <- setdiff(names(spec), fields)
  if (length(unknown)) {
    stop("[changelog.R] The announcement does not know the field ", paste(unknown, collapse = ", "),
         " (it has ", paste(fields, collapse = ", "), ").", call. = FALSE)
  }
  given <- lapply(stats::setNames(fields, fields), function(field) {
    value <- spec[[field]]
    if (is.null(value)) return("")
    if (!is.character(value) || length(value) != 1L || is.na(value)) {
      stop("[changelog.R] The announcement's `", field, "` is one line of text, in quotes.", call. = FALSE)
    }
    trimws(value)
  })
  if (!nzchar(given$text)) return(NULL)
  if (!grepl("^[a-z0-9]+(-[a-z0-9]+)*$", given$id)) {
    stop("[changelog.R] The announcement needs an `id` in lower case with hyphens, such as ",
         "\"refresh-late-2026-12-24\": it is how a browser remembers the strip was closed.", call. = FALSE)
  }
  if (nchar(given$text) > ANNOUNCEMENT_MAX_CHARS || grepl("\n", given$text, fixed = TRUE)) {
    stop("[changelog.R] The announcement's `text` is one line of at most ", ANNOUNCEMENT_MAX_CHARS,
         " characters; this one has ", nchar(given$text), ".", call. = FALSE)
  }
  if (nzchar(given$tab) != nzchar(given$link_text)) {
    stop("[changelog.R] The announcement's `tab` and `link_text` go together: the page a link opens and what it says.",
         call. = FALSE)
  }
  if (nzchar(given$tab) && !given$tab %in% names(CEDAR_TAB_SLUGS)) {
    stop("[changelog.R] The announcement names a tab the address bar does not know: ", given$tab,
         " (CEDAR_TAB_SLUGS in R/trunk/url-state.R).", call. = FALSE)
  }
  if (nzchar(given$until) &&
      (!grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", given$until) || is.na(as.Date(given$until, format = "%Y-%m-%d")))) {
    stop("[changelog.R] The announcement's `until` is its last day as \"YYYY-MM-DD\"; got ", given$until, ".",
         call. = FALSE)
  }
  given
}

# Get recent changelog entries
get_recent_changelog <- function(max_entries = 3) {
  changelog <- load_changelog()
  changelog[seq_along(changelog) <= max_entries]
}

# The entries after the newest `after`: the Changelog page's earlier releases,
# shown below the latest so no release appears twice.
get_earlier_changelog <- function(after = 1) {
  changelog <- load_changelog()
  changelog[seq_along(changelog) > after]
}

# What a release's change does for a reader, in the order a release lists them
# (docs/developers/release-runbook.md#the-changelog). Internal work is one
# "Under the hood" item; its detail is in the PRs.
CHANGELOG_ITEM_KINDS <- c(
  new = "New",
  deeper = "Deeper",
  clearer = "Clearer",
  easier = "Easier",
  hood = "Under the hood"
)

# A release's items as HTML list text, escaped. An item written before v2.2.0
# is a plain string and keeps its place; one with a `kind` is labelled and
# listed in CHANGELOG_ITEM_KINDS order.
changelog_entry_items_html <- function(entry) {
  items <- entry$items
  if (length(items) == 0) return(character(0))
  kinds <- vapply(items, function(item) if (is.character(item)) "" else item$kind %||% NA_character_, character(1))
  unknown <- !kinds %in% c("", names(CHANGELOG_ITEM_KINDS))
  if (any(unknown)) {
    stop("[changelog.R] ", entry$version, ": an item's kind must be one of ",
      paste(names(CHANGELOG_ITEM_KINDS), collapse = ", "), "; got ",
      paste(unique(kinds[unknown]), collapse = ", "), call. = FALSE)
  }
  html <- vapply(items, function(item) {
    if (is.character(item)) return(htmltools::htmlEscape(item))
    paste0("<strong>", CHANGELOG_ITEM_KINDS[[item$kind]], ".</strong> ", htmltools::htmlEscape(item$text))
  }, character(1))
  html[order(match(kinds, c("", names(CHANGELOG_ITEM_KINDS))))]
}

# The newest changelog entry is CEDAR's app-version source of truth. Keep
# release-facing version labels in config/changelog.yml so homepage highlights,
# the changelog modal, Data & Usage, and release notes all point at one place.
get_cedar_version_info <- function() {
  changelog <- load_changelog()
  if (length(changelog) == 0 || is.null(changelog[[1]]$version)) {
    return(list(
      version = "unknown",
      date = NA_character_,
      title = "No changelog entry found",
      type = NA_character_
    ))
  }
  entry <- changelog[[1]]
  val_or <- function(x, default) {
    if (is.null(x) || length(x) == 0) default else x
  }
  list(
    version = val_or(entry$version, "unknown"),
    date = val_or(entry$date, NA_character_),
    title = val_or(entry$title, ""),
    type = val_or(entry$type, NA_character_)
  )
}

get_cedar_version <- function() {
  get_cedar_version_info()$version
}

# What a browser is told is new: the newest entry's version and how many
# highlights and items it lists. The navigation bar's "What's new" link is
# shown while the stamp differs from the one the browser last saw
# (www/cedar-navigation.js), so it comes back when a version opens and when an
# item is added to the open one. "" with no entry: nothing to point at.
cedar_changelog_stamp <- function(entry = NULL) {
  if (is.null(entry)) {
    changelog <- load_changelog()
    if (length(changelog) == 0) return("")
    entry <- changelog[[1]]
  }
  if (is.null(entry$version) || !nzchar(entry$version)) stop("cedar_changelog_stamp(): the entry has no version.")
  paste0(entry$version, "/", length(entry$highlights) + length(entry$items))
}

select_recent_changelog_items <- function(items, max, random = FALSE, pool = NULL) {
  if (length(items) == 0 || max <= 0) return(list())

  n_return <- min(max, length(items))
  if (!isTRUE(random)) {
    return(items[seq_len(n_return)])
  }

  pool_n <- if (is.null(pool)) length(items) else min(length(items), base::max(n_return, pool))
  candidates <- items[seq_len(pool_n)]
  candidates[sample.int(length(candidates), n_return)]
}

# Collect recent feature highlights for the homepage "What's New" strip.
# Walks changelog entries newest-first and gathers the curated `highlights`
# (friendly, user-facing feature blurbs). Each returned highlight is augmented
# with its entry's version and date. Set `random = TRUE` to rotate a sample
# from the recent pool while still keeping the source ordered newest-first.
# Set `release_count` to keep the pool within that many newest releases.
get_recent_highlights <- function(max = 4, random = FALSE, pool = NULL,
                                  release_count = NULL) {
  changelog <- load_changelog()
  if (!is.null(release_count)) {
    changelog <- utils::head(changelog, max(0L, as.integer(release_count)))
  }
  out <- list()
  for (entry in changelog) {
    highlights <- entry$highlights
    if (is.null(highlights) || length(highlights) == 0) next
    for (h in highlights) {
      h$version <- entry$version
      h$date    <- entry$date
      out[[length(out) + 1]] <- h
    }
  }
  select_recent_changelog_items(out, max, random, pool)
}

# Collect recent "improvements" for the homepage chip row — the smaller fixes
# and enhancements that signal steady progress without being headline features.
# Walks entries newest-first. Each improvement may be authored as a plain string
# (static chip) or a list with `title` and an optional `tab` (linked chip).
get_recent_improvements <- function(max = 4, random = FALSE, pool = NULL,
                                    release_count = NULL) {
  changelog <- load_changelog()
  if (!is.null(release_count)) {
    changelog <- utils::head(changelog, max(0L, as.integer(release_count)))
  }
  out <- list()
  for (entry in changelog) {
    improvements <- entry$improvements
    if (is.null(improvements) || length(improvements) == 0) next
    for (imp in improvements) {
      if (is.character(imp)) imp <- list(title = imp)
      imp$version <- entry$version
      imp$date    <- entry$date
      out[[length(out) + 1]] <- imp
    }
  }
  select_recent_changelog_items(out, max, random, pool)
}

# Format changelog for HTML display
format_changelog_html <- function(entries = NULL, max_entries = 3) {
  if (is.null(entries)) {
    entries <- get_recent_changelog(max_entries)
  }
  
  if (length(entries) == 0) {
    return("<p>No changelog entries available.</p>")
  }
  
  html_parts <- c()
  
  for (entry in entries) {
    version_html <- paste0(
      "<div class='changelog-entry'>",
      "<div class='changelog-date'>", entry$date, "</div>",
      "<h4 class='changelog-title'>", htmltools::htmlEscape(entry$title), " ",
      "<span class='changelog-version'>", htmltools::htmlEscape(entry$version), "</span>",
      "</h4>",
      "</div>"
    )
    
    # Items list
    items_html <- paste0(
      "<ul>",
      paste0("<li>", changelog_entry_items_html(entry), "</li>", collapse = ""),
      "</ul>"
    )
    
    html_parts <- c(html_parts, version_html, items_html)
  }
  
  paste(html_parts, collapse = "")
}

# Get changelog for specific version
get_changelog_version <- function(version) {
  changelog <- load_changelog()
  for (entry in changelog) {
    if (entry$version == version) {
      return(entry)
    }
  }
  return(NULL)
}

# Get changelog entries by type
get_changelog_by_type <- function(type = "major") {
  changelog <- load_changelog()
  Filter(function(x) x$type == type, changelog)
}
