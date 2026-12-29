# Shared UI helper functions available to all Shiny modules.
# Sourced by load-funcs.R before any module files.

# Sentinel value for the "all follow-on courses in this department" option in
# the Sequence Effect / Downstream Success course pickers. A reserved string
# rather than a real course code so it can never collide with one.
CR_ROLLUP_SENTINEL <- "__cedar_dept_rollup__"


# Format the group summaries shown beside a standardized mean difference.
# Continuous means need their decimals: rounding them like counts can make two
# visibly identical values appear to produce a large SMD. Binary summaries are
# percentages and stay at one decimal place.
cedar_format_balance_value <- function(value, type) {
  if (length(value) == 0L) return(character())
  type <- rep_len(type, length(value))
  out <- rep("—", length(value))
  usable <- !is.na(value)
  continuous <- usable & !is.na(type) & type == "continuous"
  other <- usable & !continuous
  out[continuous] <- formatC(value[continuous], format = "f", digits = 2)
  out[other] <- formatC(value[other], format = "f", digits = 1)
  out
}


# A closed panel under a chart or a section, opened by its title line. Its tone
# says what it holds (docs/developers/shiny-modules.md#below-a-chart):
#   "info"     a column guide or other explanation (blue).
#   "data"     the table behind a chart (brown): a full-width bar, with the
#              table hanging from it at the page's width when open. Use
#              cedar_data_panel(), which gives every one the same label.
#   "warning"  a caveat (yellow). Its title states the caveat, so the page
#              still warns while it is closed.
# Usage: info_panel("Column guide", p("..."), tags$ul(tags$li(...)))
info_panel <- function(title, ..., description = NULL, class = NULL,
                       tone = c("info", "data", "warning")) {
  tone <- match.arg(tone)
  classes <- paste(c("cedar-info-panel", paste0("cedar-fold-", tone), class), collapse = " ")
  tags$details(
    class = classes,
    tags$summary(
      tags$span(
        class = "cedar-info-summary-copy",
        tags$span(class = "cedar-info-summary-title", title),
        if (!is.null(description)) {
          tags$span(class = "cedar-info-summary-description", description)
        }
      )
    ),
    tags$div(class = "panel-body", ...)
  )
}

# The numbers behind a chart, in a brown data fold under it.
#   ...          the table (a reactableOutput(), or a table built in renderUI).
#   description  what one row is, in a few words ("each term's counts").
#   title        "Data behind the charts" when the table serves several.
# What a chart whose reading is not obvious may suggest, in one sentence over
# it, with the user guide's longer reading a link away
# (docs/developers/shiny-modules.md#below-a-chart). What each mark is belongs
# on the chart's legend, never here.
#   hint   the sentence: "A red dot well past the blue tick may suggest ...".
#   guide  the user guide's path and anchor ("users/course-pairs#reading-the-chart").
cedar_chart_hint <- function(hint, guide) {
  if (!is.character(hint) || length(hint) != 1L || !nzchar(hint)) {
    stop("cedar_chart_hint(): hint is one sentence.", call. = FALSE)
  }
  if (!is.character(guide) || length(guide) != 1L || !grepl("^users/", guide)) {
    stop("cedar_chart_hint(): guide is a user-guide path, users/<page>#<section>.", call. = FALSE)
  }
  tags$p(class = "cedar-body cedar-chart-hint", hint, " ",
         cedar_docs_link(guide, "More on reading the chart \u2192"))
}

cedar_data_panel <- function(..., description = NULL, title = "Data behind the chart") {
  info_panel(title, ..., description = description, tone = "data")
}

CEDAR_DOCS_BASE_URL <- "https://cedarplatform.org"

cedar_docs_url <- function(path) {
  if (is.null(path)) path <- ""
  path <- sub("^/+", "", path)
  paste0(CEDAR_DOCS_BASE_URL, "/", path)
}

cedar_docs_link <- function(path, label = "Full methodology \u2192") {
  htmltools::tags$a(label, href = cedar_docs_url(path), target = "_blank", rel = "noopener")
}

# What a metric is, in plain words, with a link to the full record in the docs.
# Both come from docs/_data/definitions.yml. Scope and run-specific counts
# still belong beside the result, outside this helper.
cedar_definition_note <- function(id) {
  record <- cedar_definition(id)
  htmltools::tags$div(
    class = "cedar-definition-note",
    `data-definition-id` = record$id,
    `data-definition-version` = record$version,
    lapply(cedar_definition_plain(id), htmltools::tags$p),
    cedar_definition_links(id, attributes = FALSE)
  )
}

# The definition's version and user-guide links alone, for a page that
# explains the metric in its own words and leaves the full record to the docs.
# `named` is for a list of several: each link says which metric it is.
cedar_definition_links <- function(id, version = NULL, attributes = TRUE, named = FALSE) {
  record <- cedar_definition(id, version)
  htmltools::tags$p(
    class = "cedar-definition-links",
    `data-definition-id` = if (attributes) record$id,
    `data-definition-version` = if (attributes) record$version,
    cedar_docs_link(paste0("users/definitions#", record$anchor),
                    if (named) paste0(record$title, ": the full definition \u2192") else "The full definition \u2192"),
    if (!named) tagList(" · ", cedar_docs_link(record$guide, "User guide \u2192"))
  )
}

cedar_definition_panel <- function(ids, title = "What this view counts") {
  info_panel(title, lapply(ids, cedar_definition_note))
}

# The method slot of a section: scope, exclusions, thresholds, the edge used
# and the definition links. A section's visible sentence says what it answers
# in a reader's words; how it is counted goes here (ISSUES M43;
# docs/developers/shiny-modules.md#explaining-a-section).
#
# It shows as a small link after the section's sentence and opens as a dialog
# (www/cedar-custom.css, www/cedar-method-dialog.js). The content stays in the
# page as a <details>, so an output inside it is filled as before.
# concept   a key of docs/_data/concepts.yml: the section's plain paragraph,
#           shown first, with the view's own counts under "In this view".
# NULL method and no concept renders nothing.
cedar_method_panel <- function(method, title = "How this is counted", concept = NULL) {
  idea <- if (!is.null(concept)) cedar_section_concept(concept)
  if (is.null(method) && is.null(idea)) return(NULL)
  tags$details(
    class = "cedar-info-panel cedar-method-panel",
    tags$summary(tags$span(class = "cedar-info-summary-copy",
                           tags$span(class = "cedar-info-summary-title", title))),
    tags$div(
      class = "panel-body", role = "dialog", `aria-label` = title, tabindex = "-1",
      tags$div(class = "cedar-method-head",
               tags$span(class = "cedar-method-title", title),
               tags$button(type = "button", class = "cedar-method-close", "Close")),
      if (!is.null(idea)) tags$p(class = "cedar-method-idea", idea),
      if (!is.null(idea) && !is.null(method)) tags$p(class = "cedar-method-label", "In this view"),
      method)
  )
}

# The notes of a "How this is counted" dialog: the same parts, in the same
# order and under the same labels, on every page
# (docs/developers/shiny-modules.md#the-words-in-a-method-dialog). They are
# written for a reader who has not seen the data, in full sentences, working
# from what the data holds to the number on the page:
#   start       who or what the section starts with, and the record it is in
#   count       what is counted from them, a step at a time, and what each
#               rate is out of
#   compare     how two numbers are compared and what puts a row on a list or
#               a word on a line: the plain statement first, the statistical
#               term after it in parentheses
#   left_out    who or what is left out, with this view's counts, and why
#   caution     what the numbers cannot show
#   current     the terms the data runs through
#   statistics  the page and anchor under docs/methods that gives the same
#               counting in full for an analyst ("retention#courses-and-leaving")
#   definition  the registered metrics the section shows (ids in
#               docs/_data/definitions.yml): a link to the dated version each
#               is counted by
# A part is text, a paragraph for each element, or tags; NULL, NA and empty
# text leave a part out, so a caller passes what this view has.
cedar_method_notes <- function(start = NULL, count = NULL, compare = NULL, left_out = NULL,
                               caution = NULL, current = NULL, statistics = NULL, definition = NULL) {
  labels <- c(start = "The records", count = "What we count", compare = "How we compare",
              left_out = "What is left out", caution = "Keep in mind", current = "How current this is")
  parts <- list(start = start, count = count, compare = compare, left_out = left_out,
                caution = caution, current = current)
  body <- function(part) {
    if (is.null(part)) return(NULL)
    if (!is.character(part)) return(part)
    part <- part[!is.na(part) & nzchar(trimws(part))]
    if (length(part) == 0L) return(NULL)
    lapply(part, tags$p)
  }
  blocks <- lapply(names(parts), function(name) {
    shown <- body(parts[[name]])
    if (is.null(shown)) return(NULL)
    tags$div(class = "cedar-method-part", tags$p(class = "cedar-method-label", labels[[name]]), shown)
  })
  blocks <- Filter(Negate(is.null), blocks)
  if (!is.null(statistics)) {
    if (!is.character(statistics) || length(statistics) != 1L || !grepl("^[a-z0-9-]+#[a-z0-9-]+$", statistics)) {
      stop("cedar_method_notes(): statistics is \"<page>#<anchor>\" under docs/methods.", call. = FALSE)
    }
    page <- strsplit(statistics, "#", fixed = TRUE)[[1]]
    blocks <- c(blocks, list(tags$p(
      class = "cedar-method-statistics",
      cedar_docs_link(paste0("methods/", page[[1]], "#", page[[2]]), "For analysts: the statistics in full \u2192"))))
  }
  blocks <- c(blocks, lapply(definition, cedar_definition_links, named = length(definition) > 1L))
  if (length(blocks) == 0L) return(NULL)
  tags$div(class = "cedar-method-notes", blocks)
}

# A section's sentence with its method link after it, on one line of text.
cedar_section_lede <- function(description_tag, method_panel, class = NULL) {
  if (is.null(description_tag) && is.null(method_panel)) return(NULL)
  div(class = paste(c("cedar-section-lede", class), collapse = " "), description_tag, method_panel)
}

# ── Cards ────────────────────────────────────────────────────────────────────
# Every card on every page is one of two kinds, drawn here and nowhere else
# (docs/developers/shiny-modules.md, "Cards"; www/cedar-custom.css, "Cards";
# test-architecture.R holds the card classes to this file):
#   a figure card, a number to read, in three sizes by where it sits:
#     cedar_stat_card()      one of a row, a few side by side
#     cedar_finding_card()   a finding: its count, then the bar or list it splits into
#     cedar_takeaway_card()  beside a chart, as tall as it
#   a link card, somewhere to go: cedar_link_card(), a link or a button alike.
# A card's parts are drawn by the small helpers below (an eyebrow, a figure, a
# note, a list), so every card reads the same. Admin > Card Gallery draws each.

# How a figure card is set apart:
#   critical, warning, info, success, neutral  it counts one band, and takes
#                                              the band's tint (the alert tokens)
#   reference  the card the others are read against (a benchmark, a total)
#   alert      a finding that asks for action
#   part       a part under its total, quieter
CEDAR_CARD_TONES <- c("critical", "warning", "info", "success", "neutral", "reference", "alert", "part")

.cedar_card_tone <- function(tone) {
  if (is.null(tone) || (length(tone) == 1L && is.na(tone))) return(NULL)
  if (length(tone) != 1L || !tone %in% CEDAR_CARD_TONES) {
    stop("A card's tone is one of ", paste(CEDAR_CARD_TONES, collapse = ", "), ", or NULL.", call. = FALSE)
  }
  paste0("stat-card--", tone)
}

# The small line over a card (what it counts, what it opens), with its scope
# beside it in plain case ("Fall 2025", "of 41 listed courses").
cedar_card_eyebrow <- function(text, scope = NULL) {
  div(class = "card-eyebrow", span(text),
      if (!is.null(scope) && !(length(scope) == 1L && is.na(scope))) span(class = "card-scope", scope))
}

# A figure with what it counts on one line (a finding's headline, a link
# card's count). `unit` follows the figure; `label` sits after both.
cedar_card_figure <- function(value, label = NULL, unit = NULL) {
  p(class = "stat-headline",
    span(class = "stat-num", value, if (!is.null(unit)) span(class = "stat-unit", unit)),
    if (!is.null(label)) span(class = "stat-lbl", label))
}

# What a figure counts, on its own line.
cedar_card_label <- function(...) p(class = "stat-lbl", ...)

# A line under a figure: the count behind it, its comparison, a caveat.
#   tone  NULL; "better" or "worse" (a comparison with a direction); "caution"
#         (read it with care); "link" (where to read more).
#   inline  TRUE for a span, set in a line of its own (a heading's verdict).
CEDAR_CARD_NOTE_TONES <- c("better", "worse", "caution", "link")
cedar_card_note <- function(..., tone = NULL, inline = FALSE) {
  if (!is.null(tone) && length(tone) == 1L && is.na(tone)) tone <- NULL
  if (!is.null(tone) && (length(tone) != 1L || !tone %in% CEDAR_CARD_NOTE_TONES)) {
    stop("A card note's tone is one of ", paste(CEDAR_CARD_NOTE_TONES, collapse = ", "), ", or NULL.", call. = FALSE)
  }
  (if (isTRUE(inline)) span else p)(
    class = paste(c("stat-compare", if (!is.null(tone)) paste0("stat-compare--", tone)), collapse = " "), ...)
}

# A short ranked list: a label and its value a row (a screen's top courses,
# the programs most left for).
cedar_card_list <- function(labels, values) {
  if (length(labels) != length(values)) stop("cedar_card_list(): one value a label.", call. = FALSE)
  tags$ol(class = "stat-list", lapply(seq_along(labels), function(i) {
    tags$li(span(class = "stat-list-label", labels[[i]]), span(class = "stat-list-value", values[[i]]))
  }))
}

# Notes as given: text is a line each, a tag stands as it is.
.cedar_card_notes <- function(note) {
  if (is.null(note)) return(NULL)
  if (is.character(note)) return(lapply(note, cedar_card_note))
  note
}

# A figure card, one of a row.
#   value, label  the figure and what it counts (either may be NULL: a card
#                 that holds a list has no figure).
#   note          a line under the label (text or a tag), or several lines of
#                 text.
#   ...           anything else the card holds, under the notes (a list).
#   eyebrow, scope  a small line over the figure, and its scope.
#   tone          CEDAR_CARD_TONES, or NULL.
cedar_stat_card <- function(value = NULL, label = NULL, note = NULL, ..., eyebrow = NULL, scope = NULL,
                            tone = NULL) {
  div(
    class = paste(c("stat-card", .cedar_card_tone(tone)), collapse = " "),
    if (!is.null(eyebrow)) cedar_card_eyebrow(eyebrow, scope),
    if (!is.null(value)) p(class = "stat-num", value),
    if (!is.null(label)) cedar_card_label(label),
    .cedar_card_notes(note),
    ...
  )
}

# The one figure a chart's row finds, filling the space beside the chart: the
# term it is for, the figure, a few words for what it counts and, under a
# rule, what it is made of, a row each, keyed to its line on the chart. It
# words no trend (the chart beside it draws one) and repeats no line's terms
# (the chart's hover has them). Laid out beside the chart by a
# `trend-row trend-row--takeaway` (www/cedar-custom.css).
#   term     the term the figure is for, as shown ("Fall 2025").
#   figure   the figure, as shown ("+18.3", "11.7%").
#   unit     what a figure with no unit of its own is in ("points"), or NULL.
#   reading  what the figure counts, in a few words.
#   parts    NULL, or what the figure is made of, a row each: `value` (as
#            shown), `label`, and `series` (the line's place in the chart's
#            colours, 1 for CEDAR_PALETTE's first, drawn as a key in the line's
#            colour so the part is read with its line: CEDAR_SERIES_KEYS, the
#            --series-* tokens; NA for the dotted line the others are set
#            against).
# A gap's ± goes in `unit` ("± 3.1 points", gap_takeaway()), in the unit's
# smaller type, so the figure stays on one line.
cedar_takeaway_card <- function(term, figure, reading, unit = NULL, parts = NULL) {
  if (!is.null(parts)) {
    missing <- setdiff(c("value", "label", "series"), names(parts))
    if (length(missing)) stop("cedar_takeaway_card(): parts lacks ", paste(missing, collapse = ", "), ".")
    if (any(!is.na(parts$series) & !parts$series %in% seq_len(CEDAR_SERIES_KEYS))) {
      stop("cedar_takeaway_card(): a part's series is a chart colour from 1 to ", CEDAR_SERIES_KEYS, ", or NA.")
    }
  }
  div(class = "stat-card takeaway-card",
      cedar_card_eyebrow(term),
      p(class = "stat-num", figure, if (!is.null(unit)) span(class = "stat-unit", unit)),
      cedar_card_label(reading),
      if (NROW(parts) > 0L) div(class = "takeaway-parts", lapply(seq_len(nrow(parts)), function(i) {
        key <- if (is.na(parts$series[[i]])) "stat-key stat-key--reference"
               else paste0("stat-key cedar-series-", parts$series[[i]])
        tagList(span(class = key, `aria-hidden` = "true"),
                span(class = "takeaway-part-value", parts$value[[i]]),
                span(class = "takeaway-part-label", parts$label[[i]]))
      })))
}

# A chart's one figure as its feature gives it, or why there is none.
#   found   rate_lines_takeaway()'s list (features/dfw-dashboard-view.R):
#           `term`, `figure`, `unit`, `reading`, `parts`; NULL for no figure.
#   absent  what to say where there is none.
cedar_takeaway <- function(found, absent = "There is no figure here.") {
  if (is.null(found)) return(p(class = "text-note", absent))
  cedar_takeaway_card(fmt_term(found$term), found$figure, found$reading, unit = found$unit, parts = found$parts)
}

# How many of a chart's line colours have a key (the --series-1 ... tokens in
# www/cedar-custom.css, CEDAR_PALETTE's validated core; test-architecture.R
# holds the two together).
CEDAR_SERIES_KEYS <- 8L

# ── CEDAR's own scripts and stylesheets ─────────────────────────────────────
# A browser keeps a script it has fetched and runs that copy after a deploy
# changes the file, so a page whose markup changed with its script behaves as
# neither (ISSUES I122). Each script in www/ is addressed with a fingerprint of
# its contents: a changed file has a new address, an unchanged one stays cached.

cedar_asset_fingerprint <- function(files) {
  paths <- file.path(cedar_base_dir, "www", files)
  missing <- paths[!file.exists(paths)]
  if (length(missing)) {
    stop("[ui-helpers.R] cedar_asset_fingerprint(): no such file: ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  rlang::hash(unname(tools::md5sum(paths)))
}

# A script in www/, at an address that changes when the file does.
cedar_script <- function(file) {
  tags$script(src = paste0(file, "?v=", substr(cedar_asset_fingerprint(file), 1, 10)))
}

# The announcement across the top of every page: one line and a button that
# closes it.
#   a   load_announcement()'s list (`id`, `text`, `tab`, `link_text`,
#       `until`), or NULL for none.
# The strip is always in the page and starts hidden. www/cedar-navigation.js
# shows it when it holds an announcement this browser has not closed and its
# last day has not passed, so a closed or expired one is never drawn first.
cedar_announcement_strip <- function(a = NULL) {
  div(id = "cedar_announcement", class = "cedar-announcement", role = "status", hidden = NA,
      `data-id` = if (is.null(a)) "" else a$id, `data-until` = if (is.null(a)) "" else a$until,
      span(class = "cedar-announcement-text",
           if (!is.null(a)) a$text,
           if (!is.null(a) && nzchar(a$tab)) tagList(" ", tags$a(href = paste0("?tab=", a$tab), a$link_text))),
      tags$button(type = "button", class = "cedar-announcement-close", `aria-label` = "Close this announcement",
                  title = "Close", "\u00d7"))
}

# A page's own stylesheet and script as one dependency, served by Shiny under
# `<name>-<version>/` with a version taken from the files' fingerprint (an
# htmlDependency version must read as a number).
cedar_asset_dependency <- function(name, stylesheet = NULL, script = NULL) {
  fingerprint <- cedar_asset_fingerprint(c(stylesheet, script))
  htmltools::htmlDependency(
    name, paste0("1.0.", strtoi(substr(fingerprint, 1, 7), 16L)),
    src = c(file = normalizePath(file.path(cedar_base_dir, "www"))), stylesheet = stylesheet, script = script,
    all_files = FALSE)
}

# ── Finding figures ──────────────────────────────────────────────────────────
# A finding a page used to state as a sentence of counts, drawn instead: a
# card with the one count to act on, a thin bar splitting the whole into its
# parts, and the parts listed beneath with a swatch each. Pure (htmltools
# only). Every number arrives computed from a feature; these only lay it out.

# The card: a title with its scope beside it, the headline count with its
# caption, then the figures. `warn` marks a finding that asks for action (the
# alert tone); `tone` sets another (CEDAR_CARD_TONES).
cedar_finding_card <- function(title, ..., scope = NULL, headline = NULL,
                               caption = NULL, warn = FALSE, tone = NULL) {
  if (isTRUE(warn) && !is.null(tone)) stop("cedar_finding_card(): give warn or a tone, not both.", call. = FALSE)
  div(
    class = paste(c("stat-card", "finding-card", .cedar_card_tone(if (isTRUE(warn)) "alert" else tone)),
                  collapse = " "),
    cedar_card_eyebrow(title, scope),
    if (!is.null(headline)) cedar_card_figure(headline, caption),
    ...
  )
}

# Cards side by side: findings two to a row where they fit, compact cards
# (figure cards one of a row, link cards holding a figure) as many as fit;
# `three` sets compact cards three to a row (two, then one, as the page
# narrows), for a set of six that should not end on a short row.
cedar_card_row <- function(..., compact = FALSE, three = FALSE) {
  div(class = paste(c("card-row", if (isTRUE(compact)) "card-row--compact", if (isTRUE(three)) "card-row--three"),
                    collapse = " "), ...)
}

# One line that sends the reader to another page for more: what they will
# find there, then the page's name as the link (the College page's links out,
# DFW Rates' to Course Formats and to the College page).
cedar_page_link_line <- function(href, words, page_name) {
  p(class = "text-note", words, " ", tags$a(href = href, page_name, .noWS = "after"), ".")
}

# A labelled row of figure cards (Gen Ed's unit beside every unit, a campus's
# two rates): the label, its code, then the cards, and under them, inside the
# row, whatever belongs to those cards alone (`below`: Later Course's counts
# behind its two rates). `reference` marks the row the others are read
# against; its cards take the reference tone from their caller.
cedar_stat_row <- function(label, ..., code = NULL, reference = FALSE, below = NULL) {
  div(class = paste(c("stat-row", if (isTRUE(reference)) "stat-row--benchmark"), collapse = " "),
      div(class = "stat-row-label", tags$span(label),
          if (!is.null(code) && nzchar(code)) tags$span(class = "stat-row-code", code)),
      cedar_card_row(..., compact = TRUE),
      below)
}

# A link card: somewhere to go, a link (href) or a button (button, its
# attributes, for a page's own script), drawn the same either way.
#   ...       what it holds: cedar_card_eyebrow(), cedar_link_card_title(),
#             cedar_link_card_text(), cedar_link_card_meta(), cedar_card_figure(),
#             cedar_card_label(), cedar_card_list().
#   href      where a link goes; or
#   button    a named list of the button's attributes (data-*), for a page
#             whose script opens what it names.
#   current   TRUE marks the card for what is open (aria-current).
#   icon      an icon name: drawn in a box before the words, with `arrow`
#             (TRUE for an arrow, or text with one) after them.
#   compact   closer set, for a card holding a figure.
#   stripe    a coloured rule down the left, where a page sets its cards apart:
#             TRUE for the page's own colour, or a series number (1-8, the
#             --series-* tokens) where each card keeps a colour of its own.
#   empty     its figure is zero: drawn quieter.
#   feature   the one card a page leads with, as wide as the page: larger words.
#   hook      a page's own class for its script (cedar-spotlight-link),
#             never a card class.
#   attrs     other attributes (data-screen).
cedar_link_card <- function(..., href = NULL, button = NULL, current = FALSE, icon = NULL, arrow = NULL,
                            compact = FALSE, stripe = FALSE, empty = FALSE, feature = FALSE, hook = NULL,
                            attrs = list()) {
  if (is.null(href) == is.null(button)) stop("cedar_link_card(): give an href or a button, one of them.", call. = FALSE)
  if (!is.null(hook) && any(grepl("card", hook, fixed = TRUE))) {
    stop("cedar_link_card(): a hook is a page's own class, never a card class.", call. = FALSE)
  }
  series <- if (is.numeric(stripe)) {
    if (length(stripe) != 1L || !stripe %in% 1:8) stop("cedar_link_card(): a stripe's series is 1 to 8.", call. = FALSE)
    paste0("link-card--series-", stripe)
  }
  class <- paste(c("link-card", if (!is.null(icon)) "link-card--icon", if (isTRUE(compact)) "link-card--compact",
                   if (isTRUE(stripe) || !is.null(series)) "link-card--stripe", series,
                   if (isTRUE(empty)) "link-card--empty", if (isTRUE(feature)) "link-card--feature", hook),
                 collapse = " ")
  body <- if (is.null(icon)) tagList(...) else tagList(
    div(class = "link-card-icon", shiny::icon(icon)),
    div(class = "link-card-copy", ...),
    if (!is.null(arrow)) div(class = "link-card-arrow", if (!isTRUE(arrow)) arrow, shiny::icon("arrow-right")))
  args <- c(list(class = class), attrs, list(body))
  if (!is.null(href)) return(do.call(tags$a, c(list(href = href), args)))
  do.call(tags$button, c(list(type = "button", `aria-current` = if (isTRUE(current)) "true"), button, args))
}
cedar_link_card_title <- function(...) span(class = "link-card-title", ...)
cedar_link_card_text  <- function(...) p(class = "link-card-text", ...)
cedar_link_card_meta  <- function(...) span(class = "link-card-meta", ...)

# One whole split into parts: a thin segmented bar, and the parts listed under
# it. `parts` has `n` (the part's size), `tone` (critical, warning, success,
# info, neutral or muted: the swatch and segment fill), `label` and `detail`
# (NA for none). A part of zero is listed and draws nothing. `description` is
# the bar's accessible text, the sentence the figure replaces. `shares = TRUE`
# lists each part's share of the whole beside its count: for parts a reader
# sets against another group's, whose whole is a different size.
cedar_segment_figure <- function(parts, description = NULL, shares = FALSE) {
  required <- c("n", "tone", "label", "detail")
  if (!all(required %in% names(parts))) {
    stop("cedar_segment_figure(): parts needs ", paste(required, collapse = ", "), ".",
         call. = FALSE)
  }
  total <- sum(parts$n)
  drawn <- parts[parts$n > 0, , drop = FALSE]
  share <- 100 * drawn$n / total
  start <- cumsum(c(0, share))[seq_along(share)]
  pct <- function(x) paste0(round(x, 3), "%")
  tagList(
    if (total > 0) {
      tags$svg(
        class = "segment-bar", role = "img", `aria-label` = description,
        lapply(seq_len(nrow(drawn)), function(i) {
          tags$rect(
            class = paste0("segment-bar-part segment--", drawn$tone[[i]]),
            x = pct(start[[i]]), width = pct(share[[i]]), height = "100%",
            tags$title(paste(drawn$n[[i]], drawn$label[[i]]))
          )
        }),
        # The gap between touching parts, in the card's own colour.
        lapply(start[-1], function(at) {
          tags$rect(class = "segment-bar-gap", x = pct(at), width = 2, height = "100%",
                    transform = "translate(-1 0)")
        })
      )
    },
    tags$ul(
      class = paste(c("segment-legend", if (isTRUE(shares)) "segment-legend--shares"), collapse = " "),
      lapply(seq_len(nrow(parts)), function(i) {
        tags$li(
          span(class = paste0("segment-swatch segment--", parts$tone[[i]])),
          span(class = "segment-legend-count", format(parts$n[[i]], big.mark = ",")),
          if (isTRUE(shares)) {
            span(class = "segment-legend-share",
                 if (total > 0) sprintf("%.1f%%", 100 * parts$n[[i]] / total) else "\u2014")
          },
          span(
            span(class = "segment-legend-label", parts$label[[i]]),
            if (!is.na(parts$detail[[i]])) span(class = "text-note", parts$detail[[i]])
          )
        )
      })
    )
  )
}

# Amounts set against the amount each is for, one per row with the bars
# aligned: `meters` has `label`, `share` (the amount over what it is for) and
# `text` (both amounts in words). A bar past its mark runs to the end, and the
# mark, the amount it is for, moves in from it.
cedar_meter_list <- function(meters) {
  required <- c("label", "share", "text")
  if (!all(required %in% names(meters))) {
    stop("cedar_meter_list(): meters needs ", paste(required, collapse = ", "), ".",
         call. = FALSE)
  }
  pct <- function(x) paste0(round(100 * x, 3), "%")
  tags$dl(
    class = "meter-list",
    lapply(seq_len(nrow(meters)), function(i) {
      share <- meters$share[[i]]
      scale <- max(1, share)
      tagList(
        tags$dt(meters$label[[i]]),
        tags$dd(
          tags$svg(
            class = "meter-bar", role = "img",
            `aria-label` = paste0(meters$label[[i]], ": ", meters$text[[i]]),
            tags$rect(class = "meter-bar-track", width = "100%", height = "100%"),
            tags$rect(class = "meter-bar-fill", width = pct(share / scale), height = "100%"),
            if (share > 1) {
              tags$rect(class = "meter-bar-mark", x = pct(1 / scale), width = 2, height = "100%")
            }
          ),
          span(
            class = "meter-list-figure",
            tags$strong(scales::percent(share, accuracy = 0.1)), " ",
            span(class = "text-note", meters$text[[i]])
          )
        )
      )
    })
  )
}

# Two or more values set side by side as bars on one scale, one per row:
# `bars` has `label`, `share` (the value over the scale's end, 0-1), `text`
# (the value in words) and `reference` (TRUE draws the comparison's grey),
# and may have `note`: a few plain words under a label saying what its bar
# counts (NA or "" for none), which lets the labels wrap.
# For a finding card that sets a group beside what was expected of it.
cedar_compare_bars <- function(bars) {
  required <- c("label", "share", "text", "reference")
  if (!all(required %in% names(bars))) {
    stop("cedar_compare_bars(): bars needs ", paste(required, collapse = ", "), ".", call. = FALSE)
  }
  pct <- function(x) paste0(round(100 * min(max(x, 0), 1), 3), "%")
  notes <- if ("note" %in% names(bars)) as.character(bars$note) else rep(NA_character_, nrow(bars))
  noted <- !is.na(notes) & nzchar(notes)
  tags$dl(
    class = paste(c("meter-list compare-bars", if (any(noted)) "compare-bars--noted"), collapse = " "),
    lapply(seq_len(nrow(bars)), function(i) {
      tagList(
        tags$dt(bars$label[[i]], if (noted[[i]]) tags$span(class = "meter-list-note", notes[[i]])),
        tags$dd(
          tags$svg(
            class = "meter-bar", role = "img", `aria-label` = paste0(bars$label[[i]], ": ", bars$text[[i]]),
            tags$rect(class = "meter-bar-track", width = "100%", height = "100%"),
            tags$rect(class = paste(c("meter-bar-fill", if (isTRUE(bars$reference[[i]])) "meter-bar-fill--reference"),
                                    collapse = " "),
                      width = pct(bars$share[[i]]), height = "100%")
          ),
          span(class = "meter-list-figure", tags$strong(bars$text[[i]]))
        )
      )
    })
  )
}

# What two compared groups differed on before the comparison, under the bars
# that compare them: one measured characteristic a row, each group's value in
# its own column, the groups named as the bars name them. `differences` has
# `measure`, `first` and `second` (the two values, formatted); `note` is one
# line under the table saying who or what the rows cover (under it and not in
# it, so a long note does not spread the columns apart). With no row there is
# nothing to list and the note stands alone.
cedar_difference_table <- function(differences, group_labels, note = NULL, title = "Differed beforehand") {
  required <- c("measure", "first", "second")
  if (!all(required %in% names(differences))) {
    stop("cedar_difference_table(): differences needs ", paste(required, collapse = ", "), ".", call. = FALSE)
  }
  if (length(group_labels) != 2L) stop("cedar_difference_table(): group_labels names two groups.", call. = FALSE)
  note <- if (!is.null(note) && !is.na(note)) cedar_card_note(note)
  if (nrow(differences) == 0L) return(note)
  table <- tags$table(
    class = "difference-table",
    tags$thead(tags$tr(
      tags$th(scope = "col", title),
      tags$th(scope = "col", group_labels[[1]]),
      tags$th(scope = "col", group_labels[[2]])
    )),
    tags$tbody(lapply(seq_len(nrow(differences)), function(i) {
      tags$tr(tags$th(scope = "row", differences$measure[[i]]),
              tags$td(differences$first[[i]]), tags$td(differences$second[[i]]))
    }))
  )
  tagList(table, note)
}

# Compact current-term snapshot: grouped measure rows, the current term as the
# anchor column, and earlier comparison terms beside it. The current column may
# split into sub-columns (e.g. All plus each crosslisted code); a row whose
# measure does not split leaves those sub-columns as one empty cell. Values
# arrive formatted from a prepare_* adapter; this only lays them out.
#   spec$caption        table title, e.g. "MATH 375 · ABQ"
#   spec$current_label  header for the current term
#   spec$sub_labels     NULL, or sub-column headers under current_label
#   spec$prior_labels   headers for the comparison terms
#   spec$rows           list of list(group, label, current, span_listings,
#                       prior, prior_titles). `current` holds one value, or
#                       one per sub-column; one value under sub-columns needs
#                       span_listings = TRUE. `prior` matches prior_labels.
#                       `prior_titles` (hover text) is optional; when given it
#                       matches `prior`, with NA for a cell without one.
#   spec$footnote       NULL or a sentence shown as a full-width table footer
cedar_snapshot_table <- function(spec) {
  n_sub <- max(1L, length(spec$sub_labels))
  n_cols <- 1L + n_sub + length(spec$prior_labels)
  split <- n_sub > 1L

  # A short row would shift every later cell into the wrong column, so a
  # malformed row stops here, by name, rather than rendering misaligned.
  for (row in spec$rows) {
    where <- paste0("cedar_snapshot_table(): row '", row$label, "' ")
    fills_current <- length(row$current) == n_sub ||
      (split && length(row$current) == 1L && isTRUE(row$span_listings))
    if (!fills_current) {
      stop(where, "has ", length(row$current), " current value(s) for ", n_sub,
           " column(s) and does not span them")
    }
    if (length(row$prior) != length(spec$prior_labels)) {
      stop(where, "has ", length(row$prior), " earlier value(s) for ",
           length(spec$prior_labels), " earlier term(s)")
    }
    if (!is.null(row$prior_titles) && length(row$prior_titles) != length(row$prior)) {
      stop(where, "has ", length(row$prior_titles), " hover title(s) for ",
           length(row$prior), " earlier value(s)")
    }
  }

  header <- if (split) {
    tagList(
      tags$tr(
        tags$th(rowspan = 2, scope = "col", class = "snap-corner"),
        tags$th(colspan = n_sub, scope = "colgroup", class = "snap-current", spec$current_label),
        lapply(spec$prior_labels, function(lbl) tags$th(rowspan = 2, scope = "col", class = "snap-prior", lbl))
      ),
      tags$tr(lapply(seq_len(n_sub), function(i) {
        tags$th(scope = "col",
                class = if (i == 1L) "snap-current" else "snap-current snap-listing",
                spec$sub_labels[[i]])
      }))
    )
  } else {
    tags$tr(
      tags$th(scope = "col", class = "snap-corner"),
      tags$th(scope = "col", class = "snap-current", spec$current_label),
      lapply(spec$prior_labels, function(lbl) tags$th(scope = "col", class = "snap-prior", lbl))
    )
  }

  body <- list()
  last_group <- NULL
  for (row in spec$rows) {
    if (!identical(row$group, last_group)) {
      body[[length(body) + 1]] <- tags$tr(
        class = "snap-group",
        tags$th(colspan = n_cols, scope = "colgroup", row$group)
      )
      last_group <- row$group
    }
    current_cells <- lapply(seq_along(row$current), function(i) {
      tags$td(class = if (i == 1L) "snap-current" else "snap-current snap-listing",
              row$current[[i]])
    })
    if (split && isTRUE(row$span_listings)) {
      current_cells <- c(current_cells, list(
        tags$td(colspan = n_sub - 1L, class = "snap-current snap-listing snap-span")
      ))
    }
    prior_cells <- lapply(seq_along(row$prior), function(i) {
      title <- if (is.null(row$prior_titles)) NA_character_ else row$prior_titles[[i]]
      tags$td(class = "snap-prior",
              title = if (!is.na(title)) title,
              row$prior[[i]])
    })
    body[[length(body) + 1]] <- tags$tr(
      tags$th(scope = "row", class = "snap-label", row$label),
      current_cells,
      prior_cells
    )
  }

  # The footnote is a table row spanning every column, so it is always exactly
  # as wide as the table, including when the table scrolls on a narrow screen.
  footer <- if (!is.null(spec$footnote)) {
    tags$tfoot(tags$tr(
      tags$td(colspan = n_cols, class = "cedar-snapshot-note", spec$footnote)
    ))
  }

  div(
    class = "cedar-snapshot",
    tags$table(
      class = "cedar-snapshot-table",
      tags$caption(spec$caption),
      tags$thead(header),
      tags$tbody(body),
      footer
    )
  )
}

# Standard informational modal. Use for explanations, warnings, and read-only
# detail views that can be dismissed without taking an app action.
# scrollable = TRUE keeps a long dialog inside the screen and scrolls its body.
cedar_info_modal <- function(title, ..., size = "m", close_label = "Close",
                             easyClose = TRUE, scrollable = FALSE, footer = NULL) {
  modal <- modalDialog(
    title = title,
    ...,
    size = size,
    easyClose = easyClose,
    footer = if (is.null(footer)) modalButton(close_label) else footer
  )
  if (!scrollable) return(modal)
  htmltools::tagQuery(modal)$find(".modal-dialog")$addClass("modal-dialog-scrollable")$allTags()
}

# Standard confirmation modal. Use for destructive or expensive actions where
# clicking outside the modal should not be treated as an intentional choice.
cedar_confirm_modal <- function(title, ..., confirm_button,
                                cancel_label = "Cancel", easyClose = FALSE) {
  modalDialog(
    title = title,
    ...,
    easyClose = easyClose,
    footer = tagList(
      modalButton(cancel_label),
      confirm_button
    )
  )
}

# Standard empty-state prompt shown before a user action (button click, selection).
# msg: instruction text shown to the user.
empty_state <- function(msg = "Set filters and click the button to load data.") {
  div(
    class = "empty-state",
    tags$p(msg)
  )
}

# A page that waits for a choice holds its prompt where the results go until
# it has a scope, never its sections standing empty (shiny-modules.md, "How a
# page loads"). The sections are kept in the page, hidden, so their outputs
# are bound and render when the scope arrives, behind the overlay a run
# opened. The module server says when it has a scope with cedar_ran_output().
#   ns      the module's ns().
#   prompt  what to choose and which button to press.
#   ...     the page's sections.
cedar_until_run <- function(ns, prompt, ...) {
  tagList(
    conditionalPanel("!output.cedar_ran", ns = ns, empty_state(prompt)),
    conditionalPanel("output.cedar_ran", ns = ns, ...)
  )
}

# Server half of cedar_until_run(): `ran` is a reactive that is TRUE once the
# page has a scope to show. Kept current while the page is hidden, so a page
# opened by a link shows its sections, not the prompt.
cedar_ran_output <- function(output, ran) {
  output$cedar_ran <- shiny::reactive(isTRUE(ran()))
  shiny::outputOptions(output, "cedar_ran", suspendWhenHidden = FALSE)
  invisible(NULL)
}

# Standard in-flow section heading for tab bodies. Replaces the ad-hoc
# h5(..., class = "text-secondary mb-1") pattern so spacing/size are uniform.
# level = "h6" renders the smaller subsection variant.
# Usage: section_heading("DFW Rates by Course")  /  section_heading("Changes by Term", level = "h6")
section_heading <- function(title, ..., level = "h5", class = NULL) {
  tag <- match.fun(level)
  base <- if (identical(level, "h6")) "cedar-section-heading--sub" else "cedar-section-heading"
  tag(class = paste(c(base, class), collapse = " "), title, ...)
}

# Shared heading + explanatory copy + body block.
# Use this when a section has a heading followed by a short description so the
# heading/paragraph/table spacing is consistent across modules.
section_block <- function(title, description = NULL, ..., level = "h5", class = NULL) {
  classes <- paste(c("cedar-section-block", class), collapse = " ")
  description_tag <- NULL
  if (!is.null(description)) {
    description_tag <- if (inherits(description, "shiny.tag") ||
                           inherits(description, "shiny.tag.list")) {
      description
    } else {
      tags$p(class = "text-hint", description)
    }
  }

  div(
    class = classes,
    section_heading(title, level = level),
    description_tag,
    ...
  )
}

# Title for a SUBTAB (a nav_panel/tabPanel inside a tab), plus one line saying
# what the subtab shows. Sits above any dashboard_section()s.
#
# This is a distinct level from dashboard_section_header(): a subtab title is
# near-black plain type, larger but visually lighter than the filled green
# section bars beneath it, so hierarchy reads as size-then-fill. Before this
# existed, every subtab opened with a section bar, which made the subtab's own
# title indistinguishable from a divider inside it.
#
# Usage: subtab_header("Rollcall", "Who takes this course, by classification and major.")
# concept   a key of docs/_data/concepts.yml (see cedar_method_panel()), for a
#           subtab that is one section.
subtab_header <- function(title, description = NULL, ..., method = NULL, class = NULL, concept = NULL) {
  description_parts <- Filter(Negate(is.null), c(list(description), list(...)))
  description_tag <- NULL
  if (length(description_parts) > 0) {
    description <- if (length(description_parts) == 1) {
      description_parts[[1]]
    } else if (all(vapply(description_parts, is.character, logical(1)))) {
      paste0(unlist(description_parts), collapse = "")
    } else {
      do.call(tagList, description_parts)
    }
    description_tag <- if (inherits(description, "shiny.tag") ||
                           inherits(description, "shiny.tag.list")) {
      tags$div(class = "cedar-subtab-description", description)
    } else {
      tags$p(class = "cedar-subtab-description", description)
    }
  }

  div(
    class = paste(c("cedar-subtab-header", class), collapse = " "),
    tags$h2(class = "cedar-subtab-title", title),
    cedar_section_lede(description_tag, cedar_method_panel(method, title = "What this view counts", concept = concept))
  )
}

# Dashboard sections need a stronger hierarchy than regular tab sections:
# a broad group heading, optional short copy, then one or more compact panels.
dashboard_section_header <- function(title, description = NULL, ..., class = NULL, method_panel = NULL) {
  description_parts <- Filter(Negate(is.null), c(list(description), list(...)))
  description_tag <- NULL
  if (length(description_parts) > 0) {
    description <- if (length(description_parts) == 1) {
      description_parts[[1]]
    } else if (all(vapply(description_parts, is.character, logical(1)))) {
      paste0(unlist(description_parts), collapse = "")
    } else {
      do.call(tagList, description_parts)
    }

    description_tag <- if (inherits(description, "shiny.tag") ||
                           inherits(description, "shiny.tag.list")) {
      tags$div(class = "cedar-dashboard-section-description", description)
    } else {
      tags$p(class = "cedar-dashboard-section-description", description)
    }
  }

  div(
    class = paste(c("cedar-dashboard-section-header", class), collapse = " "),
    tags$h2(class = "cedar-dashboard-section-title", title),
    cedar_section_lede(description_tag, method_panel, class = "cedar-dashboard-section-lede")
  )
}

# An action button's click count as a plain integer, for a run key. A button
# that has not rendered yet reads NULL (0 here) and a rendered one Shiny's 0,
# which carries a class: identical() calls them different, so a key holding
# the raw value changes when a subtab's settings first render, and a view
# that already ran on its defaults runs again (ISSUES I66).
cedar_click_count <- function(value) as.integer(value %||% 0L)

# concept   a key of docs/_data/concepts.yml (see cedar_method_panel()).
dashboard_section <- function(title, description = NULL, ..., method = NULL, class = NULL, concept = NULL) {
  div(
    class = paste(c("cedar-dashboard-section", class), collapse = " "),
    dashboard_section_header(title, description, method_panel = cedar_method_panel(method, concept = concept)),
    div(class = "cedar-dashboard-section-body", ...)
  )
}

dashboard_subsection <- function(title, description = NULL, ..., method = NULL,
                                 class = NULL, tone = NULL, concept = NULL) {
  description_tag <- NULL
  if (!is.null(description)) {
    description_tag <- if (inherits(description, "shiny.tag") ||
                           inherits(description, "shiny.tag.list")) {
      description
    } else {
      tags$p(class = "cedar-dashboard-subsection-description", description)
    }
  }

  div(
    class = paste(c("cedar-dashboard-subsection", class), collapse = " "),
    tags$h3(class = paste(c("cedar-dashboard-subsection-title", tone), collapse = " "), title),
    cedar_section_lede(description_tag, cedar_method_panel(method, concept = concept)),
    ...
  )
}

# Primary explanatory paragraph ("what this tab/section does"). rem-based so it
# escapes the global body 0.9em shrink. Use for the lead copy under a heading.
lead_text <- function(...) tags$p(class = "cedar-lead", ...)

# Standard top filter band used by Cedar tabs and modules.
filter_bar <- function(title, subtitle = NULL, ..., class = NULL) {
  classes <- paste(c("filters-compact", class), collapse = " ")
  div(
    class = classes,
    h1(title),
    if (!is.null(subtitle)) tags$p(subtitle, class = "filter-subtitle"),
    ...
  )
}

# Aligns run/download/copy buttons with compact filter inputs.
# A run button that waits for what it needs: disabled, with `hint` as its
# tooltip, until its inputs hold a value (www/cedar-navigation.js keeps it in
# step as they change). The one way CEDAR disables a run button for a missing
# input; the server's own check stays as the last guard. A button that waits
# on server state (a defined population) is set by the server with
# updateActionButton(disabled =).
#   button  the actionButton() tag.
#   inputs  full input ids (ns() applied) that must all hold a value; with
#           `when`, a named list from each value of the `when` input to the
#           ids that case needs (an empty case needs nothing).
#   any     TRUE: one of the ids is enough.
#   when    the id of an input (a radio group or select) that decides which
#           case applies.
cedar_requires <- function(button, inputs, hint, any = FALSE, when = NULL) {
  spec <- if (is.null(when)) {
    list(inputs = as.list(as.character(inputs)))
  } else {
    if (is.null(names(inputs)) || any(!nzchar(names(inputs)))) {
      stop("cedar_requires(): with `when`, inputs is a list named by its values.")
    }
    list(when = when, cases = lapply(inputs, function(ids) as.list(as.character(ids))))
  }
  spec$any <- isTRUE(any)
  htmltools::tagAppendAttributes(
    button, disabled = NA, `aria-disabled` = "true",
    `data-cedar-requires` = as.character(jsonlite::toJSON(spec, auto_unbox = TRUE)),
    `data-cedar-requires-hint` = hint
  )
}

# A page's link button: a small menu with "Copy link" and "Make this my start
# page". `id` is the copy input's full id (ns("x_copy_url") in a module): "Copy
# link" keeps it, so cedar_copy_url_observer() is unchanged; the start-page
# item is `<id>_home`, and the visible toggle `<id>_menu`, which the
# observer flashes. The start page lives in this browser (www/cedar-navigation.js).
cedar_link_menu <- function(id) {
  div(
    class = "dropdown cedar-link-menu",
    tags$button(
      id = paste0(id, "_menu"), type = "button",
      class = "btn btn-outline-secondary btn-sm dropdown-toggle",
      `data-bs-toggle` = "dropdown", `aria-expanded` = "false",
      title = "Copy a link to this view, or make it your start page",
      `aria-label` = "Link options",
      icon("link")
    ),
    tags$ul(
      class = "dropdown-menu dropdown-menu-end",
      tags$li(actionLink(id, "Copy link", icon = icon("copy"), class = "dropdown-item")),
      tags$li(actionLink(paste0(id, "_home"), "Make this my start page", icon = icon("house"),
                         class = "dropdown-item"))
    )
  )
}

filter_actions <- function(..., class = NULL) {
  classes <- paste(c("filter-actions", class), collapse = " ")
  div(class = classes, ...)
}

# ── A choice that follows the reader to the next page ────────────────────────
# The College a reader picks on one page is put into the next page they open
# that has a College control, for as long as the session lasts, and runs that
# page (www/cedar-session-scope.js presses its button), so what a page shows
# matches its controls:
#   - a button still waiting for another choice is not pressed, and a line
#     under the controls says where the choice came from;
#   - never over a College the reader set on that page themselves;
#   - it gives way to a Department picked on that page, the narrower scope, so
#     a default cannot empty a page by disagreeing with a department.
# The choice is shared as college codes from the mapping files, which is what
# every College control holds but Headcount's: that one holds college names,
# and says which name is which code (`values`). A page that does not offer a
# college leaves it out.
#   input   the control's tag (a multiple selectizeInput()).
#   what    the choice it shares: "college".
#   role    "carries": the control that shares the choice. "narrower": a
#           control in the same filter bar whose own choice drops a carried one.
#   values  for a control that does not hold the shared codes: its own values,
#           named by the code each stands for.
#   none    for a control with a value of its own for no choice (College's
#           "All colleges"): that value. It is what the control holds when the
#           session's choice is cleared, and it is never carried to another page.
cedar_carried_input <- function(input, what = "college", role = c("carries", "narrower"), values = NULL,
                                none = NULL) {
  role <- match.arg(role)
  if (identical(role, "narrower")) {
    if (!is.null(values) || !is.null(none)) {
      stop("cedar_carried_input(): only a control that carries the choice has values or a value for none.")
    }
    return(htmltools::tagAppendAttributes(input, `data-cedar-carry-narrower` = what))
  }
  if (!is.null(none)) {
    if (!is.character(none) || length(none) != 1L || is.na(none) || !nzchar(none)) {
      stop("cedar_carried_input(): none is one value the control offers.")
    }
    input <- htmltools::tagAppendAttributes(input, `data-cedar-carry-none` = none)
  }
  if (is.null(values)) return(htmltools::tagAppendAttributes(input, `data-cedar-carry` = what))
  values <- values[!is.na(values)]
  if (!is.character(values) || is.null(names(values)) || any(!nzchar(names(values))) ||
      anyDuplicated(names(values)) > 0 || anyDuplicated(unname(values)) > 0) {
    stop("cedar_carried_input(): values are the control's own values, each named by one shared code, none twice.")
  }
  htmltools::tagAppendAttributes(
    input, `data-cedar-carry` = what,
    `data-cedar-carry-values` = as.character(jsonlite::toJSON(as.list(values), auto_unbox = TRUE)))
}

# A picker whose list the server rewrites as the other controls change
# (updateSelectizeInput(server = TRUE)): what the reader has picked stays when
# the new list arrives, if that list offers it (www/cedar-refill.js, I154). The
# refill's `selected` is not read, so not for a picker the server gives a choice.
#   input   the control's tag (a multiple selectizeInput(choices = NULL)).
cedar_refilled_input <- function(input) {
  htmltools::tagAppendAttributes(input, `data-cedar-refill` = "keep")
}

# ── The course box ───────────────────────────────────────────────────────────
# Every page that asks for one course, or several, out of every course asks with
# this box (M104). It lists each course once, by the number it carries now and
# its title, finds one by its code with or without the space, by part of its
# title or by a number it carried before (which is not listed: the page says
# which earlier numbers it counts, course_earlier_numbers_chip()), and says
# when it is waiting on the app: "Loading courses…" until the server first fills it (a
# session starting on a busy app can take a while), then "Searching…" while a
# search waits; what was typed before it was filled is searched once it is. It
# holds the first `shown` that match: the server fills it
# with course_picker_choices() (R/branches/courses.R), through
# cedar_linked_server_selectize() or updateSelectizeInput(server = TRUE), and
# searches every course at each keystroke.
#   input_id, label  as selectizeInput()'s.
#   multiple         TRUE for a box that holds several courses: a picked course
#                    then shows as its code alone, its title on hover.
#   shown            how many matches the box lists.
course_picker_input <- function(input_id, label, multiple = FALSE, shown = 20L) {
  header <- paste0("Type a code, with or without its space, or part of a title. ",
                   "The first ", shown, " that match are listed.")
  box <- shiny::selectizeInput(input_id, label, choices = NULL, multiple = multiple, options = list(
    placeholder = "Type a code or part of a title",
    maxOptions = shown, valueField = "value", labelField = "label",
    searchField = "search", sortField = "order",
    plugins = list(list(name = "dropdown_header", options = list(title = header))),
    render = I(COURSE_PICKER_RENDER),
    onInitialize = I(COURSE_PICKER_WAIT),
    onLoad = I(COURSE_PICKER_FILLED)
  ))
  htmltools::tagAppendAttributes(box, class = "cedar-course-picker")
}

# How the box draws a course: in the list, the code and then, quieter, its
# title; once picked, the label in a box that holds one course and the code
# alone in one that holds several.
COURSE_PICKER_RENDER <- r"---({
  option: function(item, escape) {
    var detail = item.detail ? '<span class="cedar-course-detail">' + escape(item.detail) + '</span>' : '';
    return '<div class="option"><span class="cedar-course-code">' + escape(item.value) + '</span>' + detail + '</div>';
  },
  item: function(item, escape) {
    var full = item.label || item.value;
    var shown = this.settings.mode === 'multi' ? item.value : full;
    return '<div class="item" title="' + escape(full) + '">' + escape(shown) + '</div>';
  }
})---"

# Until the server sends the box its search (Shiny sets `load` when it does),
# the box is waiting; its first answer ends the wait and searches what was
# typed meanwhile, which Shiny's first load (an empty search) passes over.
COURSE_PICKER_WAIT <- r"---(function() {
  if (!this.settings.load) this.$wrapper.addClass('cedar-course-picker-waiting');
})---"
COURSE_PICKER_FILLED <- r"---(function() {
  if (!this.$wrapper.hasClass('cedar-course-picker-waiting')) return;
  this.$wrapper.removeClass('cedar-course-picker-waiting');
  var typed = this.$control_input.val();
  if (typed) this.onSearchChange(typed);
})---"

# The scope-bar chip of a page scoped to picked courses: the earlier numbers
# counted in them, with the terms each covered (course_earlier_numbers(),
# R/branches/courses.R). Nothing when no course is picked or none of them was
# listed under another number.
#   course_ids  the picked courses, as the box sends them.
#   ...         the loaded tables the page counts from.
course_earlier_numbers_chip <- function(course_ids, ...) {
  scope_chip("Includes earlier numbers", course_earlier_numbers(course_ids, ...))
}

# ── The scope inputs of a page that lists sections ───────────────────────────
# Campus, College, Term, Part of term, Department, Method and Level are the
# same seven questions on Regstats, Open Seats, Waitlists, Low Enrollment,
# Cancellations and Enrollment, asked of the same table with the same choices.
# They are written once, here. A page names the fields it shows, in its own
# order, and adds its own inputs and its run button beside them:
#
#   fluidRow(class = "explore-filter-row",
#     cedar_section_scope_inputs(ns, "cn", sections, dept_choices, default_term),
#     column(2, filter_actions(...)))
#
# An input's id is `<prefix>_<field>` under `ns`, which is what
# CEDAR_SHARE_SPECS (R/trunk/url-state.R) restores a link into.
#
#   ns              the module's NS(id); `identity` on a page that is not a module.
#   sections        cedar_sections: the choices are its values.
#   dept_choices    the Department choices (codes, named or grouped by college).
#   default_term    the term selected on open; NULL for none.
#   fields          which inputs, in order (any of CEDAR_SECTION_SCOPE_FIELDS).
#   widths, labels  named by field, to depart from the standard column width
#                   (of 12) or label; leave a field out to keep the standard.
#   level_selected  the levels selected on open; NULL for none (every level).
# Returns a list of column() tags, one per field.
CEDAR_SECTION_SCOPE_FIELDS <- c("campus", "college", "term", "pt", "dept", "im", "level")
CEDAR_SECTION_SCOPE_WIDTHS <- c(campus = 2, college = 1, term = 2, pt = 1, dept = 2, im = 1, level = 1)
CEDAR_SECTION_SCOPE_LABELS <- c(campus = "Campus", college = "College", term = "Term", pt = "PoT",
                                dept = "Department", im = "Method", level = "Level")

cedar_section_scope_inputs <- function(ns, prefix, sections, dept_choices,
                                       default_term = NULL,
                                       fields = CEDAR_SECTION_SCOPE_FIELDS,
                                       widths = NULL, labels = NULL,
                                       level_selected = "lower") {
  unknown <- setdiff(fields, CEDAR_SECTION_SCOPE_FIELDS)
  if (length(unknown) > 0 || anyDuplicated(fields) > 0) {
    stop("cedar_section_scope_inputs(): fields are distinct names from ",
         paste(CEDAR_SECTION_SCOPE_FIELDS, collapse = ", "), "; got ",
         paste(fields, collapse = ", "), ".")
  }
  for (given in list(widths, labels)) {
    stray <- setdiff(names(given), fields)
    if (length(given) > 0 && (is.null(names(given)) || length(stray) > 0)) {
      stop("cedar_section_scope_inputs(): widths and labels are named by a field being shown (",
           paste(fields, collapse = ", "), ").")
    }
  }
  source_cols <- c(campus = "campus", college = "college", term = "term", pt = "part_term",
                   im = "delivery_method", level = "level")
  needed <- unique(c(source_cols[intersect(fields, names(source_cols))],
                     if ("term" %in% fields) "term_type"))
  missing_cols <- setdiff(needed, names(sections))
  if (length(missing_cols) > 0) {
    stop("cedar_section_scope_inputs() needs sections column(s): ",
         paste(missing_cols, collapse = ", "))
  }
  pick <- function(given, standard, field) {
    if (field %in% names(given)) given[[field]] else standard[[field]]
  }
  col_width <- function(field) pick(widths, CEDAR_SECTION_SCOPE_WIDTHS, field)
  col_label <- function(field) pick(labels, CEDAR_SECTION_SCOPE_LABELS, field)
  values_of <- function(field) sort(unique(sections[[source_cols[[field]]]]))

  input_for <- function(field) {
    id <- ns(paste0(prefix, "_", field))
    choices <- switch(field,
      term = sort(unique(c(sections$term_type, sections$term)), decreasing = TRUE),
      dept = dept_choices,
      values_of(field))
    selected <- switch(field,
      campus = cedar_campus_default(sections),
      term   = if (!is.null(default_term)) as.character(default_term),
      level  = level_selected,
      NULL)
    control <- selectizeInput(id, col_label(field), multiple = TRUE, choices = choices, selected = selected)
    # The session's college (cedar_carried_input()), which a department picked
    # here replaces.
    switch(field,
      college = cedar_carried_input(control, "college"),
      dept = cedar_carried_input(control, "college", role = "narrower"),
      control)
  }
  lapply(fields, function(field) column(col_width(field), input_for(field)))
}

# ── The scope inputs of a Bird's Eye page that reads students over terms ─────
# Campus, College, Student level, From term, To term and Term type are the
# questions DFW Rates, Retention, Graduation and Gen Ed ask of their students
# and terms. They are written once, here, and always come in the one order
# every Bird's Eye filter bar uses (shiny-modules.md, "One order for a filter
# bar"), whatever order a page names them in. A page adds its own controls and
# its actions after them, and its section inputs (cedar_section_scope_inputs())
# before them.
#
#   ns        the module's NS(id).
#   prefix    the ids' prefix, `<prefix>_<field>` under `ns`, or NULL for a
#             bare `<field>`: what CEDAR_SHARE_SPECS restores a link into.
#   fields    which inputs (any of CEDAR_RATE_SCOPE_FIELDS).
#   choices   named list by field: what each shown field offers. Term codes
#             given unnamed are named with fmt_term(); Student level offers
#             student_levels.csv's levels unless a page gives its own.
#   selected  named list by field: what each opens on; a field left out
#             opens on its first choice (campus and college: on none).
#   campus    "teaching", the campus that taught the course ("Campus"), or
#             "home", the student's home campus ("Home campus"). Either way
#             none picked reads every campus, which the placeholder says.
#   widths    named by field, to depart from the standard column width.
# College is the student's college (their primary major's) on a student page;
# none picked reads every college. Term type is one at a time (radio): a term
# type changes who is counted.
# Returns a list of column() tags, one per field.
CEDAR_RATE_SCOPE_FIELDS <- c("campus", "college", "level", "from_term", "to_term", "term_type")
CEDAR_RATE_SCOPE_WIDTHS <- c(campus = 3, college = 3, level = 3, from_term = 2, to_term = 2, term_type = 3)

cedar_rate_scope_inputs <- function(ns, prefix, fields, choices, selected = list(),
                                    campus = c("teaching", "home"), widths = NULL) {
  campus <- match.arg(campus)
  unknown <- setdiff(fields, CEDAR_RATE_SCOPE_FIELDS)
  if (length(fields) == 0 || length(unknown) > 0 || anyDuplicated(fields) > 0) {
    stop("cedar_rate_scope_inputs(): fields are distinct names from ",
         paste(CEDAR_RATE_SCOPE_FIELDS, collapse = ", "), "; got ",
         paste(fields, collapse = ", "), ".")
  }
  if ("level" %in% fields && !"level" %in% names(choices)) {
    choices$level <- stats::setNames(names(CEDAR_STUDENT_LEVEL_LABELS), unname(CEDAR_STUDENT_LEVEL_LABELS))
  }
  for (field in intersect(c("from_term", "to_term"), names(choices))) {
    if (is.null(names(choices[[field]]))) {
      terms <- choices[[field]]
      choices[[field]] <- stats::setNames(terms, vapply(terms, fmt_term, character(1)))
    }
  }
  no_choices <- fields[!fields %in% names(choices) | lengths(choices[fields]) == 0]
  if (length(no_choices) > 0) {
    stop("cedar_rate_scope_inputs(): no choices for ", paste(no_choices, collapse = ", "), ".")
  }
  for (given in list(selected, widths)) {
    if (length(given) > 0 && (is.null(names(given)) || length(setdiff(names(given), fields)) > 0)) {
      stop("cedar_rate_scope_inputs(): selected and widths are named by a field being shown (",
           paste(fields, collapse = ", "), ").")
    }
  }
  id_of <- function(field) ns(if (is.null(prefix)) field else paste0(prefix, "_", field))
  width_of <- function(field) if (field %in% names(widths)) widths[[field]] else CEDAR_RATE_SCOPE_WIDTHS[[field]]
  opens_on <- function(field) {
    if (field %in% names(selected)) return(selected[[field]])
    if (field %in% c("campus", "college")) NULL else unname(choices[[field]])[1]
  }
  input_for <- function(field) {
    id <- id_of(field)
    switch(field,
      campus = selectizeInput(id, if (campus == "home") "Home campus" else "Campus", multiple = TRUE,
                              choices = choices$campus, selected = opens_on("campus"),
                              options = list(placeholder = if (campus == "home") "Every home campus" else "Every campus")),
      college = cedar_carried_input(
        selectizeInput(id, "College", multiple = TRUE, choices = choices$college,
                       selected = opens_on("college"), options = list(placeholder = "Every college")),
        "college"),
      level = selectInput(id, "Student level", choices = choices$level, selected = opens_on("level")),
      from_term = selectizeInput(id, "From term", choices = choices$from_term, selected = opens_on("from_term")),
      to_term = selectizeInput(id, "To term", choices = choices$to_term, selected = opens_on("to_term")),
      term_type = radioButtons(id, "Term type", choices = choices$term_type, selected = opens_on("term_type"),
                               inline = TRUE))
  }
  lapply(CEDAR_RATE_SCOPE_FIELDS[CEDAR_RATE_SCOPE_FIELDS %in% fields],
         function(field) column(width_of(field), input_for(field)))
}

# ── A Terms control: every term of a type, or the terms themselves ──────────
# One multi-select that offers each term type ("Every Fall term") above the
# terms themselves, newest first, so a page that reads a set of terms opens on
# one chip, not on a chip a term. Its values are the ones filter_by_term()
# reads ("fall", "spring", "summer" and term codes): a page hands the selection
# to the shared filter, or to resolve_term_selection() for the codes it names.
# A term type is offered only when `terms` holds a term of it.
#   terms        the term codes on offer.
#   selected     what it opens on: term types, term codes or both.
#   placeholder  what the empty control reads: what none picked means on the page.
cedar_term_choices <- function(terms) {
  terms <- sort(unique(as.integer(terms[!is.na(terms)])), decreasing = TRUE)
  if (length(terms) == 0) stop("cedar_term_choices(): no terms to offer.")
  types <- intersect(names(TERM_TYPE_CODE_ENDS), get_term_type(terms))
  list(
    "Every term of one type" = as.list(stats::setNames(types, paste0("Every ", tools::toTitleCase(types), " term"))),
    "One term" = as.list(stats::setNames(as.character(terms), vapply(terms, fmt_term, character(1))))
  )
}

cedar_terms_input <- function(id, terms, selected = NULL, label = "Terms", placeholder = "Every term") {
  selectizeInput(id, label, choices = cedar_term_choices(terms), selected = selected, multiple = TRUE,
                 options = list(placeholder = placeholder))
}

# ── Folded thresholds ────────────────────────────────────────────────────────
# A page's thresholds are a reader's adjustment, not a filter: they stay folded
# under one line that says whether the standard values are in force, so a
# shared link that changed one is visible while closed (ISSUES M43). A link
# still restores them: hidden inputs keep binding.
#   state_id  the id (ns() applied) of the line's state, a text output the
#             server fills with cedar_threshold_state().
#   ...       the row's columns, one per threshold input.
cedar_threshold_fold <- function(state_id, ..., title = "Adjust thresholds") {
  tags$details(
    class = "cedar-scope-details cedar-threshold-details",
    tags$summary(
      tags$span(class = "filter-context-title", title),
      tags$span(class = "cedar-scope-details-hint", textOutput(state_id, inline = TRUE))
    ),
    fluidRow(...)
  )
}

# What the closed line says: "standard values", or each value that differs
# from its standard one, in `labels` order.
#   values    the inputs' values, named like `labels`; a blank one (NULL or
#             NA) is not a change.
#   standard  the standard value of each, named alike.
#   labels    each threshold's name for a reader.
cedar_threshold_state <- function(values, standard, labels) {
  unknown <- setdiff(names(labels), names(standard))
  if (is.null(names(labels)) || length(unknown) > 0) {
    stop("cedar_threshold_state(): every label is named by a threshold with a standard value",
         if (length(unknown) > 0) paste0(" (none for ", paste(unknown, collapse = ", "), ")"), ".")
  }
  changed <- Filter(function(key) {
    value <- values[[key]]
    length(value) == 1 && !is.na(value) &&
      !isTRUE(all.equal(as.numeric(value), as.numeric(standard[[key]])))
  }, names(labels))
  if (length(changed) == 0) return("standard values")
  paste0("changed: ", paste(vapply(changed, function(key) sprintf(
    "%s %s (standard %s)", labels[[key]], values[[key]], standard[[key]]), character(1)),
    collapse = "; "))
}

# Light green scope strip shown at the bottom of a filter bar.
filter_scope_stripe <- function(...) {
  div(class = "filter-scope-strip", ...)
}

# One labelled chip in a scope bar. Empty values render nothing, so a bar can
# list every part and show only those that apply.
scope_chip <- function(key, val, class = NULL) {
  if (is.null(val) || length(val) == 0 || !any(nzchar(as.character(val)))) return(NULL)
  span(class = paste(c("scope-chip", class), collapse = " "),
       span(class = "scope-chip-key", key),
       span(class = "scope-chip-val", paste(val, collapse = ", ")))
}

# A scope bar saying what a page counted, one chip per described part, on one
# line (they wrap only when the window is too narrow):
# describe_headcount_scope() for the Headcount tab and the Dept Dashboard (so
# the two read as the same count), describe_retention_scope() for Retention.
headcount_scope_bar <- function(described, ...) {
  div(class = "scope-bar scope-bar--line", ...,
      lapply(names(described), function(k) scope_chip(k, described[[k]])))
}

# The codes a department's figures are built from, each with its name: course
# subjects, programs (accelerated online X-prefix codes apart) and pre-majors,
# one block per unit, from unit_mapping_rows(). Shared by Dept Trends, the Dept
# Dashboard and Headcount, so every scope bar names the same codes the mapping
# files assign. Rows wrap (filter-context-row), since names make them long.
#
# The visible line is facts only: the unit, its code counts and, given
# `time_facts` (cedar_scope_time_facts()), one chip per time fact. Explanation
# (`time_meaning`, cedar_in_progress_meaning()) opens with the codes.
unit_codes_scope <- function(rows, time_facts = NULL, time_meaning = NULL) {
  only <- function(college, level) {
    parts <- c(if (!is.na(college)) paste(college, "only"),
               if (!is.na(level)) paste(level, "only"))
    if (length(parts)) paste0(" (", paste(parts, collapse = ", "), ")") else NULL
  }
  item <- function(code, label = NULL) {
    tags$span(tags$code(class = "filter-context-code", code),
              tags$span(class = "filter-context-name", label))
  }
  row_item <- function(label, items) {
    if (length(items) == 0) return(NULL)
    tags$div(class = "filter-context-row",
             tags$span(label, class = "filter-context-label"), items)
  }
  # The unit and its college stay in view; the codes behind them open on a
  # click (ISSUES M43). The text is in the page either way, so a search or a
  # browser check still finds every code.
  unit_titles <- vapply(seq_len(nrow(rows$units)), function(i) {
    u <- rows$units[i, ]
    college <- if (is.na(u$college_code)) "no home college" else
      if (is.na(u$college_name)) u$college_code else u$college_name
    paste0(u$unit_name, " (", u$unit_code, "), ", college)
  }, character(1))
  n_codes <- function(n, one, many) if (n > 0) paste(n, if (n == 1) one else many)
  code_counts <- paste(c(
    n_codes(nrow(rows$subjects), "course subject", "course subjects"),
    n_codes(sum(!rows$programs$is_pre_major), "program", "programs"),
    n_codes(sum(rows$programs$is_pre_major), "pre-major", "pre-majors")
  ), collapse = " · ")
  blocks <- lapply(seq_len(nrow(rows$units)), function(i) {
    u  <- rows$units[i, ]
    sj <- rows$subjects[rows$subjects$unit_code == u$unit_code, ]
    pr <- rows$programs[rows$programs$unit_code == u$unit_code, ]
    online <- grepl("^X", pr$program_code)
    program_items <- function(p) lapply(seq_len(nrow(p)), function(j) {
      item(p$program_code[j], paste0(
        p$program_name[j],
        if (p$is_pre_major[j] && !is.na(p$leads_to[j])) paste0(" → ", p$leads_to[j]),
        only(p$in_college[j], NA)))
    })
    tagList(
      # One unit is named in the summary already; several are told apart here.
      if (nrow(rows$units) > 1) div(class = "filter-context-title", unit_titles[[i]]),
      row_item("Course subject codes:",
               lapply(seq_len(nrow(sj)), function(j)
                 item(sj$subject_code[j], only(sj$in_college[j], sj$in_level[j])))),
      row_item("Program codes:", program_items(pr[!pr$is_pre_major & !online, ])),
      row_item("Accelerated online codes (X-prefix):", program_items(pr[!pr$is_pre_major & online, ])),
      row_item("Pre-major codes:", program_items(pr[pr$is_pre_major, ]))
    )
  })
  tags$details(
    class = "scope-bar scope-bar--stacked cedar-scope-details",
    tags$summary(
      tags$span(class = "filter-context-title",
                paste0("Data scope for ", paste(unit_titles, collapse = "; "))),
      lapply(names(time_facts), function(k) scope_chip(k, paste(time_facts[[k]], collapse = "; "))),
      tags$span(class = "cedar-scope-details-hint",
                paste0(code_counts, if (nzchar(code_counts)) " — " else "",
                       if (is.null(time_meaning)) "show the codes" else "show the codes and term notes"))
    ),
    if (!is.null(time_meaning)) tags$div(class = "filter-context-row",
      tags$span(class = "filter-context-label", time_meaning)),
    blocks,
    tags$div(class = "filter-context-row",
             tags$span(class = "filter-context-label",
                       paste("Concentrations count with the student's primary major.",
                             "Every code is a row in the institution mapping files;",
                             "see Admin > Data & Usage > Mappings.")))
  )
}

# Shared campus + single-department selector formulation for department tabs.
dept_selector_bar <- function(title, subtitle, campus_input, dept_input,
                              term_input = NULL, actions = NULL, scope_output = NULL) {
  # When a term picker is present the dept column narrows to make room for it,
  # so campus/term/dept/actions still fit one row. Callers without a term input
  # (e.g. Dept Trends) keep the original two-column widths unchanged.
  dept_width <- if (is.null(term_input)) 4 else 3
  actions_width <- if (is.null(term_input)) 3 else 2
  filter_bar(
    title,
    subtitle,
    fluidRow(
      column(3, campus_input),
      if (!is.null(term_input)) column(2, term_input),
      column(dept_width, dept_input),
      if (!is.null(actions)) column(actions_width, actions)
    ),
    scope_output
  )
}

# Shared reactable theme — used by all cedar tables for consistent styling.
cedar_tbl_theme <- reactable::reactableTheme(
  # Colours are CSS tokens (www/cedar-custom.css), so a table follows the
  # page between light and dark mode without re-rendering.
  color           = "var(--table-text)",
  backgroundColor = "var(--table-bg)",
  borderColor     = "var(--table-border)",
  stripedColor    = "var(--table-stripe)",
  highlightColor  = "var(--table-highlight)",
  cellPadding     = "5px 10px",
  style           = list(fontSize = "0.87rem"),
  headerStyle     = list(
    background    = "var(--table-header-bg)",
    color         = "var(--table-header-text)",
    fontWeight    = "600",
    fontSize      = "0.73rem",
    textTransform = "uppercase",
    letterSpacing = "0.05em",
    borderBottom  = "2px solid var(--table-header-rule)"
  ),
  inputStyle      = list(backgroundColor = "var(--input-bg)", color = "var(--table-text)"),
  # The rows-per-page list is a select, which inputStyle does not reach:
  # reactable draws it white, under the table's light text in the dark.
  selectStyle     = list(backgroundColor = "var(--input-bg)", color = "var(--table-text)"),
  pageButtonStyle = list(color = "var(--table-text)"),
  paginationStyle = list(fontSize = "0.82rem")
)

# Standardized "Part of Term" (PoT) column for cedar tables. Reuse this everywhere a
# ── Sparkline / trend cell renderers ─────────────────────────────────────────
# Inline SVG history sparkline and the trend-cell HTML that wraps it. Shared by
# the regstats bumps/dips/drops/saturation tables and the waitlists course
# overview so a course's current value reads against its own history the same way
# everywhere. Pure (htmltools + base R only), so they render outside a Shiny
# reactive as well.

# Inline sparkline of `values` (a numeric history, ordered oldest→newest). The
# term being viewed can be marked with a dot via current_idx. Returns an empty
# span when there is too little variation to plot.
make_sparkline <- function(values, current_idx = NULL, width = 80, height = 20,
                           col = "#8BAF99", cur_col = "#3F5E4B") {
  vals <- suppressWarnings(as.numeric(values))
  vals <- vals[!is.na(vals)]
  if (length(vals) < 2) return(htmltools::span())
  n    <- length(vals)
  vmin <- min(vals); vmax <- max(vals)
  if (vmax == vmin) return(htmltools::span())
  pad <- 2
  xs  <- round((seq_len(n) - 1) / (n - 1) * (width - pad * 2) + pad, 1)
  ys  <- round((1 - (vals - vmin) / (vmax - vmin)) * (height - pad * 2) + pad, 1)
  pts <- paste(xs, ys, sep = ",", collapse = " ")
  dot <- if (!is.null(current_idx) && current_idx >= 1 && current_idx <= n)
    paste0('<circle cx="', xs[current_idx], '" cy="', ys[current_idx],
           '" r="2.5" fill="', cur_col, '"/>')
  else ""
  htmltools::HTML(paste0(
    '<svg width="', width, '" height="', height,
    '" style="display:inline-block;vertical-align:middle;margin-left:4px;">',
    '<polyline points="', pts, '" fill="none" stroke="', col,
    '" stroke-width="1.5" stroke-linejoin="round" stroke-linecap="round"/>',
    dot, '</svg>'
  ))
}

# Linear (scaled) units-per-term slope; NA when fewer than 3 points.
# Wraps the canonical compute_trend() (R/trunk/utils.R) with this cell's display
# conventions: a scale factor (points vs. rate metrics), a 3-point minimum, and
# rounding to one decimal.
trend_slope <- function(v, scale = 1) {
  round(unname(compute_trend(v * scale, min_n = 3)$slope), 1)
}
fmt_slope <- function(s, unit) if (is.na(s)) "n/a" else
  paste0(if (s >= 0) "+" else "", formatC(s, format = "f", digits = 1), unit)

# Renders a metric's same-term-type history as a sparkline with the viewed term dotted,
# a ▲/▼ chip for the trend *heading into* that term, and a tooltip carrying the full-arc
# trend and comparison average. pct = TRUE for rate metrics (fill rate 0–1, shown as
# points/term); FALSE for counts (enrollment, drops — shown as units/term).
trend_cell_html <- function(series, terms, cur_term, pct = FALSE,
                            baseline_mean = NULL, baseline_n = NULL) {
  if (is.null(series) || length(series) < 2) return("")
  cur   <- match(cur_term, terms)
  scale <- if (pct) 100 else 1
  unit  <- if (pct) " pts/term" else "/term"
  todot <- if (!is.na(cur)) trend_slope(series[seq_len(cur)], scale) else NA_real_
  arc   <- trend_slope(series, scale)
  prior_baseline <- !is.null(baseline_mean)
  avg_v <- if (prior_baseline) baseline_mean else if (!is.na(cur)) mean(series[-cur], na.rm = TRUE) else mean(series, na.rm = TRUE)
  avg_t <- if (pct) paste0(round(avg_v * 100), "%") else formatC(avg_v, format = "f", digits = 1)
  spark <- as.character(make_sparkline(series, cur, width = 66, height = 18, cur_col = "#A15D4E"))
  tip   <- paste0("Trend into ", cur_term, ": ", fmt_slope(todot, unit),
                  " · full-arc: ", fmt_slope(arc, unit),
                  if (prior_baseline) " · prior avg " else " · reference avg ", avg_t,
                  " over ", if (prior_baseline) baseline_n else length(series) - as.integer(!is.na(cur)),
                  if (prior_baseline) " earlier terms" else " reference terms")
  chip  <- if (!is.na(todot) && abs(todot) >= 1) {
    up <- todot > 0
    # The chip's colour is a text token (.trend-chip), so it reads on a
    # light row and a dark one.
    sprintf('<span class="trend-chip trend-chip--%s">%s%s</span>',
            if (up) "up" else "down", if (up) "▲" else "▼",
            formatC(abs(todot), format = "f", digits = 1))
  } else ""
  sprintf('<div title="%s" style="display:flex;align-items:center;gap:2px">%s%s</div>',
          htmltools::htmlEscape(tip, attribute = TRUE), spark, chip)
}

# table shows part_term so the label and cell treatment stay identical across tabs.
#   - Full-term ("1") is the common case, dimmed to "Full".
#   - Missing/blank shows an em dash.
#   - Half-term / nonstandard variants (1H, 2H, INT, …) stand out in semibold, because
#     they are analyzed as distinct offerings rather than folded into the course.
# The header opts out of the theme's uppercase transform so it reads "PoT" (lowercase
# o), not "POT".

# A short status word in a table cell, as a pill in one tone. The pill's
# surface and text are tokens (.tone-pill in www/cedar-custom.css), so it reads
# in light and dark mode: a status drawn with its own colours does not.
# `compact` is the smaller pill for a cell that holds several.
CEDAR_PILL_TONES <- c("critical", "warning", "warning-soft", "success", "info", "neutral")
cedar_tone_pill <- function(label, tone = "neutral", compact = FALSE, title = NULL) {
  if (length(tone) != 1L || !tone %in% CEDAR_PILL_TONES) {
    stop("cedar_tone_pill(): tone is one of ", paste(CEDAR_PILL_TONES, collapse = ", "), ".",
         call. = FALSE)
  }
  htmltools::span(
    class = paste(c("tone-pill", paste0("tone-pill--", tone), if (compact) "tone-pill--compact"),
                  collapse = " "),
    title = title, label)
}

#' A course code cell that names the codes the course used to carry
#'
#' The code in the table's usual weight, with the course's former codes and
#' their terms beneath it in the sub-text style, so a reader of a table keyed
#' on course_id (ADR-001 step 4) can see which history is behind the row.
#'
#' @param code The course's code (its `course_id`).
#' @param former_codes The row's `former_codes` text, or NA when the course
#'   has carried one code.
#' @param onclick Optional JavaScript run when the code is clicked (a drill);
#'   the code is then a link and the former codes stay plain text beneath it.
course_code_cell <- function(code, former_codes = NA_character_, onclick = NULL) {
  label <- htmltools::span(class = "fw-semibold", code)
  if (!is.null(onclick)) {
    label <- htmltools::tags$a(href = "javascript:void(0)", onclick = onclick, label)
  }
  if (length(former_codes) != 1L || is.na(former_codes) || !nzchar(former_codes)) {
    return(label)
  }
  htmltools::tagList(
    label,
    htmltools::div(class = "text-sub", paste0("also ", former_codes))
  )
}

cedar_pot_coldef <- function(name = "PoT", maxWidth = 52, align = "center") {
  reactable::colDef(
    name        = name,
    maxWidth    = maxWidth,
    align       = align,
    headerStyle = list(textTransform = "none"),
    cell = function(v) {
      if (is.na(v) || v == "" || v == "1")
        htmltools::span(class = "text-sub", if (is.na(v) || v == "") "—" else "Full")
      else htmltools::span(class = "fw-semibold", v)
    }
  )
}

# Count and rate columns for reactable tables (AGENTS.md, Numeric precision):
# whole counts with thousands separators, rates as percentages at one decimal,
# and an em dash where the value is unknown, never 0. Values stay numeric, so
# the columns sort and filter on the number.
cedar_count_coldef <- function(name, ...) {
  reactable::colDef(name = name, align = "right", na = "\u2014",
                    format = reactable::colFormat(separators = TRUE), ...)
}

# The courses a group of students took most (summer_course_list()'s `courses`):
# code, title, the campus that taught it, students, and their share of the group.
# titles   describe_courses() output for the listed courses.
cedar_course_share_table <- function(courses, titles, share_label) {
  if (NROW(courses) == 0L) return(reactable::reactable(
    data.frame(Message = "No course was taken by enough of these students to list."),
    theme = cedar_tbl_theme, compact = TRUE))
  shown <- data.frame(course = courses$subject_course,
                      title = titles$title[match(courses$subject_course, titles$subject_course)],
                      campus = courses$campus, n = courses$n_students, share = courses$share_pct / 100,
                      stringsAsFactors = FALSE)
  reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, defaultPageSize = 15,
    columns = list(course = reactable::colDef(name = "Course", minWidth = 110),
                   title = reactable::colDef(name = "Title", minWidth = 220, na = "\u2014"),
                   campus = reactable::colDef(name = "Campus"),
                   n = cedar_count_coldef("Students"), share = cedar_percent_coldef(share_label)))
}

cedar_percent_coldef <- function(name, ...) {
  reactable::colDef(name = name, align = "right", na = "\u2014",
                    format = reactable::colFormat(percent = TRUE, digits = 1), ...)
}

# A share of a whole (0-1) drawn as a bar on the whole's scale with the
# percentage under it, so a make-up reads down the column. The bar is the
# meter list's (cedar_meter_list()).
cedar_share_coldef <- function(name, ...) {
  reactable::colDef(
    name = name, align = "left", minWidth = 120,
    cell = function(value) {
      if (is.na(value)) return("\u2014")
      text <- sprintf("%.1f%%", 100 * value)
      htmltools::tagList(
        htmltools::tags$svg(
          class = "meter-bar", role = "img", `aria-label` = text,
          htmltools::tags$rect(class = "meter-bar-track", width = "100%", height = "100%"),
          htmltools::tags$rect(class = "meter-bar-fill", height = "100%",
                               width = paste0(round(100 * min(max(value, 0), 1), 3), "%"))),
        htmltools::tags$span(class = "meter-list-figure", text))
    },
    ...
  )
}

# A difference between two rates, in percentage points, signed at one decimal.
# With `notes` (a column of the same table, in its row order: what the
# difference was judged to be, "Better" say), each difference has its note
# under it, in the colour `tones` gives it ("better", "worse", or NA for
# none; the stat card's compare line). With `chance` (in the table's row
# order: how far each gap could move just from which students happened to be
# counted, rate_gap_chance()'s `chance`), each gap is followed by its ± in the
# same cell, "+5.2 ± 3.1"; the section's "How this is counted" says what the ±
# is (cedar_plus_minus_note()).
cedar_points_coldef <- function(name, notes = NULL, tones = NULL, chance = NULL, ...) {
  force(notes); force(tones); force(chance)
  reactable::colDef(
    name = name, align = "right", na = "\u2014",
    cell = function(v, index) {
      if (is.na(v)) return("\u2014")
      points <- if (is.null(chance)) sprintf("%+.1f", v) else fmt_points(v, unit = FALSE, chance = chance[[index]])
      note <- if (!is.null(notes)) notes[[index]] else NA
      if (is.na(note)) return(points)
      tone <- if (!is.null(tones)) tones[[index]] else NA
      htmltools::tagList(points, htmltools::tags$div(
        class = paste(c("stat-compare", if (!is.na(tone)) paste0("stat-compare--", tone)), collapse = " "), note))
    },
    ...)
}

# A rate (0-100, unrounded) shown with the count beside it: "76.0% (45)", or
# with `of = TRUE` its denominator, "76.0% of 45". `counts` is that count's
# column of the same table, in the table's row order; reactable passes the
# row's index to the cell, so the pairing survives sorting. A rate withheld by
# a small-cell guard shows an em dash, with the count in its hover text.
cedar_pct_count_coldef <- function(name, counts, of = FALSE, ...) {
  force(counts)
  reactable::colDef(
    name = name,
    align = "right",
    minWidth = 110,
    cell = function(value, index) {
      count <- counts[[index]]
      n <- if (is.na(count)) "\u2014" else
        format(as.integer(count), big.mark = ",", scientific = FALSE, trim = TRUE)
      if (is.na(value)) {
        return(htmltools::tags$span(
          title = if (!is.na(count)) paste0(n, " students; too few for a rate"), "\u2014"))
      }
      rate <- paste0(formatC(value, format = "f", digits = 1), "%")
      htmltools::tags$span(class = "text-nowrap",
                           if (of) paste0(rate, " of ", n) else paste0(rate, " (", n, ")"))
    },
    ...
  )
}

# ── How alike two groups were (build_comparison() / compute_balance()) ──────
# Every observational comparison on Course Dynamics > Downstream reads its
# balance through these: Against Non-Takers (course-cohort.R), Prepared for It
# (server.R) and the instructor check in Next Courses (later-course.R). One
# table, a row per measured characteristic with each group's value, the
# standardized difference and its band; a characteristic measured after the
# outcome (the registrar's current GPA) joins it as a described row with no
# difference, so a reader never has two tables of the same people to reconcile.
# Nothing here infers comparability from the absence of a substantial
# difference.

CEDAR_BALANCE_READING <- c(
  small = "Small difference",
  review = "Review",
  substantial = "Substantial difference",
  unavailable = "Unavailable"
)

CEDAR_BALANCE_CATEGORY_LABELS <- c(
  ipeds_race = "Race and ethnicity", gender = "Gender", time_status = "Full- or part-time",
  residency = "Residency", admissions_population = "Admissions population",
  student_population = "Student population", student_classification = "Classification"
)

# A covariate's name for a reader: the course report's label where it has one.
cedar_balance_measure_label <- function(covariate) {
  label <- unname(CEDAR_COVARIATE_LABELS[covariate])
  label[is.na(label)] <- gsub("_", " ", covariate[is.na(label)])
  paste0(toupper(substr(label, 1, 1)), substr(label, 2, nchar(label)))
}

# The verdict over the whole table, in one sentence.
cedar_balance_verdict <- function(balance) {
  switch(
    balance$overall_balance %||% "unavailable",
    substantial = paste0(
      "The two groups were quite different beforehand in at least one way (more than 0.25 standard deviations apart), ",
      "so part of any gap between them comes from who was in each group."),
    review = paste0(
      "The two groups were somewhat different beforehand in at least one way (0.10 to 0.25 standard deviations apart), and not by more in any. ",
      "They are close, but we would not call them alike."),
    small = paste0(
      "The two groups were alike beforehand in everything we could check (less than 0.10 standard deviations apart). ",
      "They may still differ in things the records do not hold."),
    "We have nothing recorded for both groups that we could compare."
  )
}

#' The balance table for display
#'
#' @param balance `compute_balance()` output.
#' @param group_labels The two groups' names, treatment first.
#' @param described NULL, or rows shown for description only: `measure`,
#'   `value_treatment`, `value_control` (already formatted) and `note`.
#' @return One row per characteristic: Measure, each group's value, how many
#'   in each group have one, the difference with its band marked, and the
#'   reading.
cedar_balance_rows <- function(balance, group_labels, described = NULL, held_out = NULL) {
  smd <- balance$smd_table
  required <- c("covariate", "type", "n_treatment", "n_control", "value_treatment",
                "value_control", "smd", "balance_band")
  missing <- setdiff(required, names(smd))
  if (length(missing) > 0) stop("cedar_balance_rows(): smd_table lacks ", paste(missing, collapse = ", "), call. = FALSE)
  value <- function(v, type) {
    out <- cedar_format_balance_value(v, type)
    ifelse(type == "binary" & out != "—", paste0(out, "%"), out)
  }
  rows <- tibble::tibble(
    Measure = cedar_balance_measure_label(smd$covariate),
    a = value(smd$value_treatment, smd$type),
    b = value(smd$value_control, smd$type),
    `With a value` = paste0(format(smd$n_treatment, big.mark = ",", trim = TRUE), " / ",
                            format(smd$n_control, big.mark = ",", trim = TRUE)),
    Difference = .cedar_balance_difference(smd$smd, smd$balance_band),
    Reading = unname(CEDAR_BALANCE_READING[smd$balance_band])
  )
  if (!is.null(described) && nrow(described) > 0) {
    rows <- dplyr::bind_rows(rows, tibble::tibble(
      Measure = described$measure, a = described$value_treatment, b = described$value_control,
      `With a value` = "—", Difference = "—", Reading = described$note))
  }
  # A measure held out of the comparison (course_similar_students_act_row()):
  # its own groups, its own count, last.
  if (!is.null(held_out) && nrow(held_out) > 0) {
    rows <- dplyr::bind_rows(rows, tibble::tibble(
      Measure = held_out$measure, a = held_out$value_treatment, b = held_out$value_control,
      `With a value` = held_out$with_value,
      Difference = .cedar_balance_difference(held_out$smd, held_out$balance_band), Reading = held_out$note))
  }
  names(rows)[2:3] <- group_labels
  rows
}

.cedar_balance_difference <- function(smd, band) {
  dplyr::case_when(
    is.na(smd) ~ "—",
    band == "substantial" ~ paste0(sprintf("%.3f", smd), " ⚠"),
    band == "review" ~ paste0(sprintf("%.3f", smd), " △"),
    TRUE ~ sprintf("%.3f", smd)
  )
}

# The categorical characteristics: each group's share in every category.
.cedar_balance_categories <- function(categorical, group_labels) {
  if (is.null(categorical) || length(categorical) == 0L) return(NULL)
  info_panel(
    "Characteristics with categories",
    description = "Each group's share in every category, read directly rather than as one difference.",
    tone = "data",
    div(class = "cedar-balance-categories", lapply(names(categorical), function(varname) {
      d <- categorical[[varname]] %>%
        tidyr::pivot_wider(id_cols = "value", names_from = "group", values_from = "pct", values_fill = 0)
      for (g in c("treatment", "control")) if (!g %in% names(d)) d[[g]] <- 0
      d <- d %>%
        dplyr::transmute(Value = as.character(value), a = treatment, b = control) %>%
        dplyr::arrange(dplyr::desc(a))
      names(d)[2:3] <- paste0(group_labels, ", %")
      div(
        section_heading(if (varname %in% names(CEDAR_BALANCE_CATEGORY_LABELS)) CEDAR_BALANCE_CATEGORY_LABELS[[varname]]
                        else tools::toTitleCase(gsub("_", " ", varname)), level = "h6"),
        reactable::reactable(d, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE,
                             pagination = FALSE, defaultColDef = reactable::colDef(minWidth = 90))
      )
    }))
  )
}

#' How alike two groups were, as one block of the trust section
#'
#' @param balance `compute_balance()` output, or NULL when none was built.
#' @param group_labels The two groups' names, treatment first.
#' @param question One sentence: which two groups, measured when.
#' @param described See [cedar_balance_rows()].
#' @param compare,caution What is particular to this comparison: paragraphs
#'   added to those parts of the general account.
#' @param title The block's heading.
cedar_alike_block <- function(balance, group_labels, question, described = NULL, compare = NULL,
                              caution = NULL, title = "How Alike the Groups Were", held_out = NULL) {
  n_held <- if (is.null(held_out)) 0L else nrow(held_out)
  smd <- balance$smd_table
  div(
    class = "cedar-alike-block",
    section_heading(title, level = "h6"),
    tags$p(class = "text-hint", question),
    cedar_method_panel(
      cedar_method_notes(
        compare = c(
          compare,
          "We show each group's average, or its share for a yes-or-no question. Then we show how far apart the two groups are, compared with the usual spread between students (a standardized mean difference). This lets a GPA be compared with a credit count or a share.",
          "Under 0.10 is a small difference. From 0.10 to 0.25 is worth checking (\u25b3). Above 0.25 is large (\u26a0)."),
        caution = c(
          "This only describes the two groups. It does not adjust for anything. Two groups that are alike in every row may still differ in ways we have no record of.",
          caution),
        statistics = "statistics#alike")),
    if (is.null(balance) || is.null(smd) || nrow(smd) == 0L) {
      tags$p(class = "text-note", "No characteristic could be measured for both groups.")
    } else tagList(
      tags$p(class = "cedar-balance-verdict", cedar_balance_verdict(balance)),
      local({
        rows <- cedar_balance_rows(balance, group_labels, described, held_out)
        reactable::reactable(
          rows,
          theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, pagination = FALSE,
          columns = list(Measure = reactable::colDef(minWidth = 170),
                         Reading = reactable::colDef(minWidth = 150)),
          # Held-out rows are last, and dimmed.
          rowClass = if (n_held > 0L) function(i) if (i > nrow(rows) - n_held) "cedar-balance-held-out"
        )
      }),
      .cedar_balance_categories(balance$categorical, group_labels)
    )
  )
}

# ── How close a comparison gets (comparison_closeness()) ─────────────────────
# Downstream > Next Courses > How Close Can We Get: the gap at the closest
# match as a card, the steps of matching as the section's table, and each
# measure at each step behind the data fold. Reads
# course_sequence_closeness() and course_sequence_closeness_verdict().

.closeness_value <- function(v, kind) {
  ifelse(is.na(v), "—", ifelse(kind == "share", sprintf("%.1f%%", 100 * v), sprintf("%.2f", v)))
}

.closeness_mark <- function(band) {
  dplyr::case_when(band == "substantial" ~ " ⚠", band == "review" ~ " △", TRUE ~ "")
}

.closeness_sentence_case <- function(x) paste0(toupper(substr(x, 1, 1)), substr(x, 2, nchar(x)))

#' How Close Can We Get, drawn
#'
#' @param view `course_sequence_closeness()` output.
#' @param verdict `course_sequence_closeness_verdict()` output.
#' @param group_labels The two groups' names, the first group first.
#' @param outcome_course The later course, for the card's title.
#' @return A tag list: the card (only when a matched step is the closest),
#'   the steps' table and the measures' fold.
cedar_closeness_block <- function(view, verdict, group_labels, outcome_course) {
  n_fmt <- function(v) format(as.integer(v), big.mark = ",", trim = TRUE)
  k <- view$closest
  card <- if (!is.null(k) && k$step != "as_is") {
    gap <- k$gap
    cedar_finding_card(
      paste0("DFW rate in ", outcome_course, ", at the closest match"),
      # The gap with its ± after it (two of the step's standard errors).
      headline = if (abs(gap) < 0.05) paste0("No gap", if (!is.na(k$chance)) sprintf(", \u00b1 %.1f points", k$chance))
                 else fmt_points(gap, chance = k$chance),
      caption = paste0("for the ", n_fmt(k$n_covered), " who ", tolower(substr(group_labels[[1]], 1, 1)),
                       substr(group_labels[[1]], 2, nchar(group_labels[[1]])),
                       " and have like students on the other path"),
      cedar_compare_bars(tibble::tibble(
        label = c(group_labels[[1]], "Like students on the other path"),
        share = c(k$actual_pct, k$expected_pct) / 100,
        text = sprintf("%.1f%%", c(k$actual_pct, k$expected_pct)),
        reference = c(FALSE, TRUE))),
      tags$p(class = "text-note", verdict)
    )
  } else tags$p(class = "text-note", verdict)

  steps <- view$steps
  ladder <- tibble::tibble(
    `Matched on` = paste0(steps$label, ifelse(steps$closest, " (closest)", "")),
    Kept = paste0(n_fmt(steps$n_covered), " of ", n_fmt(steps$n_focal)),
    first = ifelse(is.na(steps$actual_pct), "—", sprintf("%.1f%%", steps$actual_pct)),
    like = ifelse(is.na(steps$expected_pct), "—", sprintf("%.1f%%", steps$expected_pct)),
    `Gap, points` = steps$gap,
    `Still apart on` = ifelse(steps$n_covered == 0L, "No one kept", vapply(steps$apart, function(a)
      if (length(a) == 0L) "Nothing measured" else .closeness_sentence_case(paste(a, collapse = ", ")), character(1)))
  )
  names(ladder)[2:4] <- c(paste0(group_labels[[1]], ", matched"), paste0(group_labels[[1]], ": DFW %"),
                          "Like students on the other path: DFW %")

  m <- view$measures
  on_file <- m[m$step == "as_is", ]
  wide <- tibble::tibble(Measure = .closeness_sentence_case(on_file$label),
                         `On file` = paste0(n_fmt(on_file$n_focal_with), " / ", n_fmt(on_file$n_reference_with)))
  for (i in seq_len(nrow(steps))) {
    at <- m[m$step == steps$step[[i]], ]
    at <- at[match(on_file$measure, at$measure), ]
    wide[[steps$label[[i]]]] <- paste0(.closeness_value(at$focal_value, at$kind), " / ",
                                       .closeness_value(at$reference_value, at$kind), .closeness_mark(at$band))
  }

  tagList(
    card,
    reactable::reactable(ladder, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, pagination = FALSE,
                         columns = list(`Matched on` = reactable::colDef(minWidth = 190),
                                        `Gap, points` = cedar_points_coldef("Gap, points", chance = steps$chance, minWidth = 110),
                                        `Still apart on` = reactable::colDef(minWidth = 200))),
    cedar_data_panel(
      reactable::reactable(wide, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, pagination = FALSE,
                           defaultColDef = reactable::colDef(minWidth = 120),
                           columns = list(Measure = reactable::colDef(minWidth = 170))),
      title = "Each measure at each step",
      description = paste0("Each cell is ", group_labels[[1]], " / like students on the other path, among those with a value on file. ",
                           "△ marks a difference to review and ⚠ a large one."))
  )
}

# ── Downstream's last section ────────────────────────────────────────────────
# Every view on Course Dynamics > Downstream ends the same way: one section
# named "How Far to Trust It" holding who was counted (collapsed), how alike
# the compared groups were, and anything else that bounds the reading. Its
# sentence says what limits this comparison; `method` holds what it cannot
# show.
downstream_trust_section <- function(description, who_counted = NULL, ..., method = NULL) {
  dashboard_subsection(
    "How Far to Trust It", description, method = method,
    if (!is.null(who_counted)) info_panel(
      "Who is counted", who_counted,
      description = "The groups, how large they are, the terms used and who was left out."),
    ...
  )
}

# ── Shared loading overlay ───────────────────────────────────────────────────
# Every page loads the same way (docs/developers/shiny-modules.md, "How a page
# loads"): its results area is grayed behind this overlay from the moment the
# reader asks for results until every output under it is drawn.
#   Opens   on a press of the page's run button (capture phase, before Shiny
#           sees the click); when the page is first shown, for a page that
#           shows results as it opens (`open_on_show`); when the server starts
#           work (signal_load_start(), cedar_with_loading()); or for an
#           autorun link, from the page's early <head> script.
#   Closes  when the server is idle and has stayed idle for a moment after
#           what it was opened for: after the server's completion
#           (signal_load_complete()) when the server announced work, and
#           otherwise after the server has answered once since it opened (a
#           result built ahead, a press that changed nothing). Never while the
#           server is busy, so outputs still on their way stay covered, and
#           never while announced work is unfinished. A failure closes it at
#           once.
# The message channels are paste0(id, "_load_start" / "_load_complete") and
# the DOM ids are prefixed with `id`, so the UI `id` MUST equal the id the
# server signals (session$ns("load") in a module).
#
#   id           overlay id: the DOM prefix and the message channel.
#   run_button   the run button's full DOM id (ns("cf_button") in a module UI,
#                NS(id, "button") where the overlay id is the module id); the
#                overlay opens on a capture-phase click of "#<run_button>".
#                Deep-link autorun uses the overlay's early URL bootstrap instead.
#   trigger_input  alternative to run_button for non-module tabs (dashboard,
#                  enrollment): a Shiny input name watched via shiny:inputchanged.
#                  The overlay shows when that input changes — use it when the run
#                  signal is a select or actionButton whose DOM id is not
#                  namespaced as "<id>-<run_button>". Supply at most one of
#                  run_button / trigger_input. With neither, only the server
#                  opens the overlay: cedar_with_loading() around the work, for
#                  a page that reads on open or whenever a filter changes.
#   hide_on_empty  with trigger_input, also hide the overlay when the watched
#                  input clears to empty (e.g. deselecting a dashboard department).
#   ...            the tab body placed under the overlay (typically a uiOutput()).
#   emoji          glyph shown over the spinner (defaults to the cedar tree).
#   report_type    optional timing-log key; when given, fresh/cached estimates are
#                  looked up (see report_time_estimates) and shown in the label.
#   fresh_default  fallback fresh estimate (seconds) until the log has fresh runs.
#   cached_default fallback cache-hit estimate; leave NULL for tabs that never
#                  cache so the label stays a single "(est. Ns)".
#   loading_label  action-specific text shown beside the spinner.
#   loading_detail optional explanation of what the blocking load prepares.
#   open_on_show   TRUE for a page that shows results as it opens (its opening
#                  scope, built ahead or not): the overlay is rendered open, so
#                  the page is grayed from the moment it is first shown, and
#                  its clock starts then. It closes by the rule above, so a
#                  page whose server sends no completion still uncovers.
#
# Labels use the recent median-to-90th-percentile end-to-end range. With both a
# fresh and cached estimate the label names both paths; with neither, it stays
# plain "Loading…". On completion the server
# passes `cached` (see signal_load_complete) so the timing line names which path
# ran: "Loaded from cache in Ns" / "Generated in Ns" / "Loaded in Ns".
.cedar_format_loading_script <- function(template, ...) {
  values <- list(...)
  for (value in values) {
    template <- sub("%s", as.character(value), template, fixed = TRUE)
  }
  if (grepl("%s", template, fixed = TRUE)) {
    stop("cedar_loading_overlay(): unmatched script placeholder.")
  }
  template
}

cedar_loading_overlay <- function(id, run_button = NULL, ..., emoji = "\U0001f332",
                                  trigger_input = NULL, hide_on_empty = FALSE,
                                  report_type = NULL, fresh_default = NULL,
                                  cached_default = NULL,
                                  loading_label = "Loading…",
                                  loading_detail = NULL,
                                  open_on_show = FALSE) {
  if (!is.null(run_button) && !is.null(trigger_input)) {
    stop("cedar_loading_overlay(): supply run_button or trigger_input, not both.")
  }
  # Retired 2026-12-14; passed now it would land in `...` as an attribute.
  if ("show_at_start" %in% names(list(...))) {
    stop("cedar_loading_overlay(): show_at_start is now open_on_show.")
  }
  # The page body goes in `...`: a tag passed second, unnamed, lands here and
  # would be written into the overlay's script.
  for (arg in list(run_button = run_button, trigger_input = trigger_input)) {
    if (!is.null(arg) && !(is.character(arg) && length(arg) == 1L)) {
      stop("cedar_loading_overlay(): run_button and trigger_input are input names; ",
           "pass the page body after them, or name run_button = NULL.")
    }
  }
  # Embed learned values on process startup so a busy single-threaded Shiny
  # worker does not leave the hard-coded default visible for the entire run.
  # The browser still requests current values whenever the overlay opens, so
  # history resets and later observations take effect without another restart.
  learned <- if (!is.null(report_type) && nzchar(report_type) &&
                 exists("report_time_estimates", mode = "function")) {
    tryCatch(
      report_time_estimates(report_type, fresh_default, cached_default),
      error = function(e) NULL
    )
  } else {
    NULL
  }
  fresh_sec <- if (!is.null(learned$fresh)) learned$fresh else fresh_default
  cached_sec <- if (!is.null(learned$cached)) learned$cached else cached_default
  fresh_range <- learned$fresh_range
  cached_range <- learned$cached_range
  if (is.null(fresh_range) && !is.null(fresh_sec)) {
    fresh_range <- list(lower = fresh_sec, upper = fresh_sec)
  }
  if (is.null(cached_range) && !is.null(cached_sec)) {
    cached_range <- list(lower = cached_sec, upper = cached_sec)
  }
  expected_js <- if (is.null(fresh_sec))  "null" else as.integer(fresh_sec)
  cached_js   <- if (is.null(cached_sec)) "null" else as.integer(cached_sec)
  expected_range_js <- if (is.null(fresh_range)) "null" else
    jsonlite::toJSON(fresh_range, auto_unbox = TRUE, null = "null")
  cached_range_js <- if (is.null(cached_range)) "null" else
    jsonlite::toJSON(cached_range, auto_unbox = TRUE, null = "null")
  report_js   <- if (is.null(report_type)) "" else report_type
  fresh_default_js <- if (is.null(fresh_default))  "null" else as.integer(fresh_default)
  cached_default_js <- if (is.null(cached_default)) "null" else as.integer(cached_default)
  runbtn_js   <- if (is.null(run_button))    "" else run_button
  trigger_js  <- if (is.null(trigger_input)) "" else trigger_input
  hide_js     <- if (isTRUE(hide_on_empty))  "true" else "false"
  open_js     <- if (isTRUE(open_on_show))   "true" else "false"
  loading_label <- as.character(loading_label %||% "Loading…")[[1]]
  loading_label_js <- jsonlite::toJSON(
    loading_label, auto_unbox = TRUE
  )
  div(
    class = "loader-anchor",
    div(
      id = paste0(id, "-loading-overlay"),
      class = "dash-loader-overlay",
      role = "dialog",
      `aria-modal` = "true",
      `aria-labelledby` = paste0(id, "-loading-label"),
      # Read by the browser suites: the button that opens it, and whether the
      # page opens behind it.
      `data-run-button` = run_button,
      `data-open-on-show` = if (isTRUE(open_on_show)) "true",
      # Rendered open for a page that shows results as it opens, so the page
      # is grayed the moment it is shown; the script starts its clock then.
      style = if (isTRUE(open_on_show)) "display: flex;" else "display: none;",
      div(class = "dash-loader-backdrop"),
      div(class = "dash-loader-box",
        div(class = "dash-loader-icon",
          div(class = "dash-spinner"),
          tags$span(emoji, class = "dash-tree-icon")
        ),
        div(id = paste0(id, "-loading-label"), class = "dash-loader-msg", loading_label),
        if (!is.null(loading_detail)) {
          div(class = "dash-loader-detail", loading_detail)
        },
        div(id = paste0(id, "-timing-msg"),    class = "dash-timing-msg")
      )
    ),
    tags$script(HTML(.cedar_format_loading_script(
'(function() {
  var PREFIX = "%s", RUNBTN = "%s", TRIGGER = "%s", HIDE_EMPTY = %s, OPEN_ON_SHOW = %s;
  var LOADING_LABEL = %s;
  var REPORT_TYPE = "%s", FRESH_DEFAULT = %s, CACHED_DEFAULT = %s;
  var EXPECTED = %s, CACHED = %s;
  var EXPECTED_RANGE = %s;
  var CACHED_RANGE = %s;
  // How long the server stays idle before the overlay closes: long enough for
  // a request the browser sends as outputs land (an output a run uncovered
  // asks for its value) to reach the server and make it busy again.
  var QUIET_MS = 250;
  var hideTimer = null, finalizeTimer = null;
  var measurementActive = false, runStartedAt = null, completionReceivedAt = null, completionMsg = null;
  var payloadBytes = 0, outputNames = {};
  // The state of the server, from the events Shiny sends: busy while it works on a
  // request, idle once it has sent what the request changed. `sawBusy`: the
  // server has taken up a request since the overlay opened. `awaitingServer`:
  // it announced work (signal_load_start()) and has not said it finished.
  var serverBusy = false, sawBusy = false, awaitingServer = false, shownOnce = false;
  function el(suffix) { return document.getElementById(PREFIX + suffix); }

  function beginMeasurement() {
    if (measurementActive) return;
    measurementActive = true;
    sawBusy = false;
    runStartedAt = performance.now();
    completionReceivedAt = null;
    completionMsg = null;
    payloadBytes = 0;
    outputNames = {};
  }

  // A page that shows results as it opens: the overlay was rendered open, so
  // the page is grayed the moment it is shown. Its clock starts the first time
  // the page is on screen; later visits show what is already drawn.
  function onScreen() {
    var box = el("-loading-overlay");
    var anchor = box && box.closest ? box.closest(".loader-anchor") : null;
    return !!anchor && anchor.getClientRects().length > 0;
  }
  function openOnShow() {
    if (!OPEN_ON_SHOW || shownOnce || !onScreen()) return;
    var box = el("-loading-overlay");
    shownOnce = true;
    // Closed already (a run, or a completion while hidden): open it as a run.
    if (box && box.style.display === "none") { showOverlay(); return; }
    beginMeasurement();
    startWaiting();
  }
  // A tab only: a fold that opens also sends a plain "shown", which jQuery
  // hands to this handler too.
  if (OPEN_ON_SHOW) $(document).on("shown.bs.tab", function(e) { if (e.namespace === "bs.tab") openOnShow(); });

  // An autorun URL can reveal the overlay from the early <head> script before
  // Shiny connects, and a page that opens with results renders it visible.
  // Adopt an already-visible overlay on screen once the DOM is ready: it says
  // what one opened by a button says (the estimate, then how long it has been
  // working). The estimate is the one embedded when the app started: Shiny is
  // not connected yet, and a request for current values would be answered
  // only as the wait ends.
  document.addEventListener("DOMContentLoaded", function() {
    var box = el("-loading-overlay");
    if (!box || box.style.display === "none") return;
    if (OPEN_ON_SHOW) { openOnShow(); return; }
    beginMeasurement();
    startWaiting();
  });

  // Track only output values belonging to this overlay. This approximates the
  // JSON payload Shiny delivers; it deliberately excludes query contents and
  // is not presented as an exact websocket byte count.
  $(document).on("shiny:value", function(e) {
    if (!measurementActive || !activeReport || !e.name) return;
    var output = document.getElementById(e.name);
    var box = el("-loading-overlay");
    var anchor = box && box.closest ? box.closest(".loader-anchor") : null;
    if (!output || !anchor || !anchor.contains(output)) return;
    try {
      var encoded = JSON.stringify(e.value);
      if (encoded !== undefined) {
        payloadBytes += window.TextEncoder
          ? new TextEncoder().encode(encoded).length
          : new Blob([encoded]).size;
      }
    } catch (ignore) {}
    outputNames[e.name] = true;
  });

  // Shiny idle means its output queue has been processed. Two paint frames and
  // a quiet period include the browser work that follows value delivery; a
  // busy server in the meantime puts the close off to its next idle.
  $(document).on("shiny:busy", function() {
    serverBusy = true;
    if (measurementActive) { sawBusy = true; clearTimeout(finalizeTimer); }
  });
  $(document).on("shiny:idle", function() { serverBusy = false; scheduleFinalize(); });

  // A chart or table drawn into the page by another output (a uiOutput that
  // holds a chart) asks the server for its value only once it is in the
  // page, so its value comes in a later cycle, after the server has looked
  // quiet. One bound under the overlay while it is up is waited for until its
  // value or error arrives, for at most PENDING_CAP_MS of a quiet server.
  var PENDING_CAP_MS = 5000, pendingOutputs = {};
  function underOverlay(node) {
    var box = el("-loading-overlay");
    var anchor = box && box.closest ? box.closest(".loader-anchor") : null;
    return !!anchor && !!node && anchor.contains(node);
  }
  function outputPending() {
    for (var id in pendingOutputs) {
      var o = document.getElementById(id);
      if (!o || o.getClientRects().length === 0 || o.classList.contains("shiny-output-error") ||
          o.childElementCount > 0 || o.textContent.trim() !== "") {
        delete pendingOutputs[id];
        continue;
      }
      return true;
    }
    return false;
  }
  $(document).on("shiny:bound", function(e) {
    // Only during a run: once it is drawn, a chart a switch or a subtab draws
    // never brings the overlay back. A chart or a table: a text or UI output
    // may stay empty by design.
    if (!measurementActive) return;
    if (e.bindingType !== "output" || !e.target || !e.target.id || !underOverlay(e.target) ||
        !e.target.classList.contains("html-widget-output")) return;
    pendingOutputs[e.target.id] = true;
    clearTimeout(finalizeTimer);
    // A quiet server starts the cap now; a busy one at its idle.
    scheduleFinalize();
  });
  $(document).on("shiny:value shiny:error", function(e) {
    if (!e.name || !pendingOutputs[e.name]) return;
    delete pendingOutputs[e.name];
    // The value is drawn as this event ends.
    setTimeout(scheduleFinalize, 0);
  });

  if (TRIGGER) {
    // Input-change trigger for non-module tabs whose run signal is a select or
    // actionButton input (no namespaced run button to click).
    $(document).on("shiny:inputchanged", function(e) {
      if (e.name !== TRIGGER) return;
      if (HIDE_EMPTY) {
        if (e.value !== null && e.value !== undefined && e.value !== "") showOverlay();
        else hideOverlay();
      } else {
        showOverlay();
      }
    });
  } else if (RUNBTN) {
    // Capture-phase click so the overlay opens before the manual run reaches
    // the Shiny input binding. A disabled button runs nothing.
    document.addEventListener("click", function(e) {
      var btn = e.target && e.target.closest ? e.target.closest("#" + CSS.escape(RUNBTN)) : null;
      if (btn && !btn.disabled && btn.getAttribute("aria-disabled") !== "true") showOverlay();
    }, true);
  }

  // The server opens it too (signal_load_start(), cedar_with_loading()), with
  // the label of the work it is starting when it names one, and owes it a
  // completion before it closes.
  var customLabel = null;
  Shiny.addCustomMessageHandler(PREFIX + "_load_start", function(msg) {
    showOverlay(msg && msg.label, msg && msg.report_type, msg && msg.fresh_default);
    awaitingServer = true;
  });
  Shiny.addCustomMessageHandler(PREFIX + "_load_complete", function(msg) { completeOverlay(msg || {}); });
  // The part of the run the server is on: the label only, the clock runs on.
  Shiny.addCustomMessageHandler(PREFIX + "_load_progress", function(msg) {
    var box = el("-loading-overlay");
    if (!box || box.style.display === "none" || !msg || typeof msg.label !== "string") return;
    customLabel = msg.label;
    el("-loading-label").textContent = loadingLabel();
  });
  Shiny.addCustomMessageHandler(PREFIX + "_timing_estimates", function(msg) {
    EXPECTED = msg && msg.fresh !== null && msg.fresh !== undefined ? msg.fresh : activeFreshDefault;
    CACHED = msg && msg.cached !== null && msg.cached !== undefined ? msg.cached : activeCachedDefault;
    EXPECTED_RANGE = msg && msg.fresh_range ? msg.fresh_range
                   : (EXPECTED === null ? null : {lower: EXPECTED, upper: EXPECTED});
    CACHED_RANGE = msg && msg.cached_range ? msg.cached_range
                 : (CACHED === null ? null : {lower: CACHED, upper: CACHED});
    var box = el("-loading-overlay");
    if (box && box.style.display !== "none") el("-loading-label").textContent = loadingLabel();
  });

  function rangeText(range, fallback) {
    if (!range) return fallback ? "~" + fallback + "s" : "";
    var low = Number(range.lower), high = Number(range.upper);
    if (!isFinite(low)) low = Number(fallback);
    if (!isFinite(high)) high = low;
    if (!isFinite(low)) return "";
    return high > low + 1 ? "~" + low + "–" + high + "s" : "~" + low + "s";
  }

  function loadingLabel() {
    var label = customLabel || LOADING_LABEL;
    var freshText = rangeText(EXPECTED_RANGE, EXPECTED);
    var cachedText = rangeText(CACHED_RANGE, CACHED);
    if (freshText && cachedText) return label + " (cached " + cachedText + "; fresh " + freshText + ")";
    if (freshText) return label + " (usually " + freshText + ")";
    return label;
  }

  // The server may name a timing log for the work (the report_type of
  // cedar_with_loading()), so a subtab wait is estimated from its own runs,
  // never from the page. Without one the overlay keeps its built-in estimates.
  var ORIG = { expected: EXPECTED, cached: CACHED, expectedRange: EXPECTED_RANGE, cachedRange: CACHED_RANGE };
  var activeReport = REPORT_TYPE, activeFreshDefault = FRESH_DEFAULT, activeCachedDefault = CACHED_DEFAULT;
  var elapsedTimer = null;

  // What every wait shows, however the overlay was opened: the label with its
  // estimate, and how long it has been working, so a wait is never a blank
  // screen.
  function startWaiting() {
    if (!el("-loading-overlay")) return;
    el("-loading-label").textContent = loadingLabel();
    el("-timing-msg").textContent = "";
    clearInterval(elapsedTimer);
    elapsedTimer = setInterval(function() {
      if (runStartedAt === null) return;
      var s = Math.round((performance.now() - runStartedAt) / 1000);
      if (s >= 2) el("-timing-msg").textContent = "Working for " + s + "s";
    }, 1000);
  }

  function showOverlay(label, reportType, freshDefault) {
    customLabel = (typeof label === "string" && label) ? label : null;
    clearTimeout(hideTimer);
    clearTimeout(finalizeTimer);
    // A run that starts as the one before it ends (At a Glance runs three in a
    // row behind one overlay): record the finished run now. Left pending, its
    // finish would land a moment later and hide the overlay under the new run.
    if (measurementActive && completionMsg) finalizeMeasurement(true);
    beginMeasurement();
    if (typeof reportType === "string" && reportType && reportType !== REPORT_TYPE) {
      activeReport = reportType;
      activeFreshDefault = (freshDefault === undefined) ? null : freshDefault;
      activeCachedDefault = null;
      EXPECTED = activeFreshDefault; CACHED = null;
      EXPECTED_RANGE = null; CACHED_RANGE = null;
    } else {
      activeReport = REPORT_TYPE; activeFreshDefault = FRESH_DEFAULT; activeCachedDefault = CACHED_DEFAULT;
      EXPECTED = ORIG.expected; CACHED = ORIG.cached;
      EXPECTED_RANGE = ORIG.expectedRange; CACHED_RANGE = ORIG.cachedRange;
    }
    if (activeReport && window.Shiny && Shiny.setInputValue) {
      Shiny.setInputValue("cedar_timing_estimate_request", {
        prefix: PREFIX,
        report_type: activeReport,
        fresh_default: activeFreshDefault,
        cached_default: activeCachedDefault,
        nonce: Date.now()
      }, {priority: "event"});
    }
    var box = el("-loading-overlay");
    if (!box) return;
    startWaiting();
    box.style.pointerEvents = "";
    // Fade in only an overlay that was closed: one still open for the run
    // before stays as it is, with the new label.
    if (box.style.display === "none") {
      box.style.opacity = "0";
      box.style.display = "flex";
      box.style.transition = "opacity 0.2s ease";
      box.offsetWidth;
    } else {
      box.style.transition = "";
    }
    box.style.opacity = "1";
  }

  function completeOverlay(msg) {
    awaitingServer = false;
    var box = el("-loading-overlay");
    if (!box || box.style.display === "none") return;
    if (msg.error) {
      stopMeasurement();
      fadeOut(0);
      return;
    }
    // A completion message must never leave a visible overlay stranded, even if
    // the corresponding browser-side start event was missed during startup.
    if (!measurementActive) beginMeasurement();
    completionMsg = msg;
    completionReceivedAt = performance.now();
    // Settle once the server is idle: the completion is sent before the
    // outputs that read the result, and its idle event comes after them.
    scheduleFinalize();
  }

  function scheduleFinalize() {
    if (!measurementActive || serverBusy || awaitingServer) return;
    if (outputPending()) {
      clearTimeout(finalizeTimer);
      finalizeTimer = setTimeout(function() {
        if (serverBusy) return;
        pendingOutputs = {};
        scheduleFinalize();
      }, PENDING_CAP_MS);
      return;
    }
    // Nothing announced, and the server has answered since the overlay
    // opened: what it opened for is drawn, though no completion names it (a
    // result built ahead, a press that changed nothing). Not timed.
    if (!completionMsg) {
      if (!sawBusy) return;
      completionMsg = { quiet: true };
      completionReceivedAt = performance.now();
    }
    clearTimeout(finalizeTimer);
    requestAnimationFrame(function() {
      requestAnimationFrame(function() {
        // A chart bound since this close was asked for is waited for by its
        // own timer, set after these frames were queued. Clearing it here left
        // the overlay up with nothing set to close it (ISSUES I149).
        if (outputPending()) return;
        clearTimeout(finalizeTimer);
        finalizeTimer = setTimeout(finalizeMeasurement, QUIET_MS);
      });
    });
  }

  // keepOpen: record the finished run and leave the overlay as it is, for the
  // run that is starting behind it. Otherwise it closes only on a quiet
  // server with no announced work left.
  function finalizeMeasurement(keepOpen) {
    if (!measurementActive || !completionMsg || runStartedAt === null) return;
    if (keepOpen !== true && (serverBusy || awaitingServer)) return;
    // A chart is still waited for: its timer closes the overlay, and is set
    // again here so that this return can never be the last word (I149).
    if (keepOpen !== true && outputPending()) { scheduleFinalize(); return; }
    clearTimeout(finalizeTimer);
    var totalSec = Math.max((performance.now() - runStartedAt) / 1000, 0);
    var computeSec = Number(completionMsg.duration_sec);
    if (!isFinite(computeSec) || computeSec < 0) computeSec = null;
    var postComputeSec = computeSec === null ? null : Math.max(totalSec - computeSec, 0);
    var completionSec = completionReceivedAt === null ? totalSec
                      : Math.max((completionReceivedAt - runStartedAt) / 1000, 0);
    var queueDeliverySec = computeSec === null ? null : Math.max(completionSec - computeSec, 0);
    var browserSettleSec = Math.max(totalSec - completionSec, 0);

    if (!completionMsg.quiet && window.Shiny && Shiny.setInputValue) {
      Shiny.setInputValue("cedar_client_render_timing", {
        report_type: activeReport,
        overlay_id: PREFIX,
        compute_sec: computeSec,
        total_sec: Math.round(totalSec * 1000) / 1000,
        post_compute_sec: postComputeSec === null ? null : Math.round(postComputeSec * 1000) / 1000,
        queue_delivery_sec: queueDeliverySec === null ? null : Math.round(queueDeliverySec * 1000) / 1000,
        browser_settle_sec: Math.round(browserSettleSec * 1000) / 1000,
        payload_bytes: payloadBytes,
        output_count: Object.keys(outputNames).length,
        cached: completionMsg.cached === true ? true : completionMsg.cached === false ? false : null,
        operation_id: completionMsg.operation_id || null,
        viewport_width: window.innerWidth,
        viewport_height: window.innerHeight,
        nonce: Date.now()
      }, {priority: "event"});
    }

    if (keepOpen === true) { stopMeasurement(); return; }
    var verb = completionMsg.cached === true ? "Loaded from cache"
             : completionMsg.cached === false ? "Generated"
             : "Loaded";
    var txt = verb + " — ready in " + totalSec.toFixed(1) + "s";
    if (computeSec !== null) txt += " (" + computeSec + "s calculation)";
    el("-timing-msg").textContent = txt;
    stopMeasurement();
    fadeOut(800);
  }

  function stopMeasurement() {
    clearInterval(elapsedTimer);
    clearTimeout(finalizeTimer);
    measurementActive = false;
    runStartedAt = null;
    completionReceivedAt = null;
    completionMsg = null;
  }

  function hideOverlay() {
    clearTimeout(hideTimer);
    awaitingServer = false;
    stopMeasurement();
    var box = el("-loading-overlay");
    if (!box) return;
    box.style.transition = "";
    box.style.opacity = "1";
    box.style.display = "none";
    box.style.pointerEvents = "";
  }

  // The page under it is drawn: clicks reach it while the overlay says how
  // long it took and fades.
  function fadeOut(delay) {
    var box = el("-loading-overlay");
    box.style.pointerEvents = "none";
    hideTimer = setTimeout(function() {
      box.style.transition = "opacity 0.4s ease";
      box.style.opacity = "0";
      // Held in hideTimer too, so a run that starts mid-fade cancels the hide.
      hideTimer = setTimeout(function() {
        box.style.display = "none";
        box.style.transition = "";
        box.style.opacity = "1";
        box.style.pointerEvents = "";
      }, 400);
    }, delay);
  }
})();',
      id, runbtn_js, trigger_js, hide_js, open_js, loading_label_js, report_js,
      fresh_default_js, cached_default_js, expected_js, cached_js,
      expected_range_js, cached_range_js
    ))),
    ...
  )
}

# Server companion to cedar_loading_overlay(): hides the overlay for module `id`
# by sending the "<id>_load_complete" message its script listens for.
#   error  = TRUE dismisses with no timing readout.
#   cached = TRUE  → "Loaded from cache in Ns"; FALSE → "Generated in Ns";
#            NULL (default, non-caching tabs) → "Loaded in Ns".
# Rounding is handled here.
signal_load_start <- function(session, id, label = NULL, report_type = NULL, fresh_default = NULL) {
  session$sendCustomMessage(paste0(id, "_load_start"),
                            list(label = label, report_type = report_type, fresh_default = fresh_default))
}

# Name the part of a run the overlay `id` is waiting on ("Reading its Gen Ed
# courses (6 of 9)…"), for a page that builds several results behind one
# overlay. The message is sent at once, while the work goes on; it changes the
# label only, never the run's clock or its estimate.
signal_load_progress <- function(session, id, label) {
  session$sendCustomMessage(paste0(id, "_load_progress"), list(label = label))
}

# Run `expr` behind the loading overlay `id` (session$ns("load") in a module,
# cedar_loading_overlay(ns("load"), ...) in its UI): opens it with `label`,
# and always closes it, with the elapsed time when `expr` returns a value and
# with no timing when it fails or returns NULL (a caught error), so no page is
# left behind a stuck overlay (ISSUES I31). The page's one way of saying it is
# working, in place of withProgress().
# With `report_type`, the work is timed into its own log (start_report_timer()),
# and the overlay's "usually ~Ns" is read from those runs.
# `cached`, for work that reads results some of which may already be built: a
# function asked once the work is done, TRUE when nothing had to be built.
# The run is then logged and shown as the cached path, so the overlay's two
# estimates ("cached ~1s; fresh ~15s") each come from runs of their own kind.
cedar_with_loading <- function(session, id, expr, label = NULL, report_type = NULL,
                               fresh_default = NULL, cached = NULL) {
  signal_load_start(session, id, label, report_type, fresh_default)
  timer <- if (!is.null(report_type)) start_report_timer(report_type, session = session)
  started <- Sys.time()
  value <- NULL
  finished <- FALSE
  on.exit({
    ok <- finished && !is.null(value)
    path <- if (ok && is.function(cached)) isTRUE(cached())
    duration <- if (!is.null(timer)) {
      if (ok) end_report_timer(timer, cached = isTRUE(path), result = value)
      else end_report_timer(timer, success = FALSE, result = NULL)
    } else if (ok) {
      as.numeric(difftime(Sys.time(), started, units = "secs"))
    }
    signal_load_complete(session, id, duration_sec = if (ok) duration, cached = path, error = !ok)
  }, add = TRUE)
  value <- expr
  finished <- TRUE
  value
}

# A result built once and shared by every session, for the life of the process.
# Called inside a reactive, after its req(): the reactive waits, this stores.
# Only a built result is stored. A build that returns NULL (a caught error) is
# not, so the next read tries again; and nothing here can store a failed req(),
# which bindCache() does and which left a page blank for every session (I75).
# `key` is every input that changes the result, with the result's name first.
# `keep` is asked of a built value: FALSE hands it to this session and stores
# nothing, for a result that lost a part to a caught error (the session sees
# what there is and the error; the next reader builds it whole).
cedar_shared_result <- function(key, build, cache = shiny::getShinyOption("cache"),
                                keep = function(value) TRUE) {
  if (is.null(cache)) stop("[ui-helpers.R] cedar_shared_result() needs the app's cache.", call. = FALSE)
  hash <- cedar_content_hash(key)
  held <- cache$get(hash)
  # cachem is shiny's own cache package; its marker tells a miss from a stored value.
  if (!cachem::is.key_missing(held)) return(held)
  value <- build()
  if (!is.null(value) && isTRUE(keep(value))) cache$set(hash, value)
  value
}

# A page's shared result read behind its loading overlay (`id`): built behind
# it (cedar_with_loading()), or, when another session or the startup preload
# already built it, the overlay is told it is done, so one a copied link opened
# before Shiny connected closes (an overlay that is not open ignores it).
# `build` is the work alone; a caught error inside it returns NULL. `label`
# names the work on the overlay, for a page that reads more than one result.
cedar_shared_result_loading <- function(session, id, key, build, report_type = NULL, label = NULL,
                                        cache = shiny::getShinyOption("cache")) {
  built <- FALSE
  value <- cedar_shared_result(key, function() {
    built <<- TRUE
    cedar_with_loading(session, id, label = label, report_type = report_type, build())
  }, cache = cache)
  if (!built) signal_load_complete(session, id, cached = TRUE)
  value
}

# Build shared results ahead of their first reader, in the background once the
# app is running. `jobs` is a list of list(key, build), each as
# cedar_shared_result() takes them (with `keep`, where the page passes one); a
# page's module makes its jobs with the same function its reactives call, so a
# result built ahead is the one the page asks for (graduation_preload_jobs()
# is the pattern).
#
# A job whose key waits on an earlier job's result is given as a function that
# returns the job, and is made when its turn comes (a course's later course is
# read off its list of later courses, built by the job before). A function
# that returns NULL has nothing to build. One that fails is a job that failed.
#
# R answers one request at a time, so the jobs do not run in one piece: the
# first waits `start_after` seconds from the moment the event loop starts, so
# the request that started the process is answered first, and each later job
# waits `gap` seconds after the one before, so a click made meanwhile is
# answered between two jobs. A job whose result is already there builds
# nothing. A job that fails is written to the log and stores nothing: the page
# builds it when opened and shows the error there. The error is caught because
# one that escapes a scheduled callback stops the app.
# `schedule` and `cache` are arguments for the tests.
#
# `ahead = FALSE` builds nothing: a development machine's setting
# (`cedar_preload_pages`, global.R), where a restart should be ready as soon
# as the data is loaded and each page builds when first opened. It logs one
# line, which tells whatever waits for the build-ahead that none is coming.
cedar_preload_shared_results <- function(jobs, start_after = 10, gap = 1, schedule = later::later,
                                         cache = function() shiny::getShinyOption("cache"), ahead = TRUE) {
  if (!isTRUE(ahead) && !isFALSE(ahead)) {
    stop("[ui-helpers.R] cedar_preload_shared_results(): `ahead` is TRUE or FALSE.", call. = FALSE)
  }
  is_job <- function(job) is.list(job) && is.list(job$key) && length(job$key) > 0L && is.function(job$build)
  if (!all(vapply(jobs, function(job) is.function(job) || is_job(job), logical(1)))) {
    stop("[ui-helpers.R] cedar_preload_shared_results() takes jobs of list(key, build), ",
         "or functions that return one.", call. = FALSE)
  }
  if (length(jobs) == 0L) return(invisible(0L))
  if (!ahead) {
    message(sprintf("[preload] off: %d pages build when first opened", length(jobs)))
    return(invisible(0L))
  }
  run <- function(i) {
    # Each line says where the run is, so the log shows when it finished.
    place <- sprintf("%d of %d", i, length(jobs))
    label <- "a job made in its turn"
    started <- Sys.time()
    built <- FALSE
    outcome <- tryCatch({
      job <- jobs[[i]]
      if (is.function(job)) job <- job()
      if (is.null(job)) "nothing to build" else {
        if (!is_job(job)) stop("the job made is not list(key, build)")
        parts <- vapply(job$key, function(k) paste(k, collapse = "+"), character(1))
        label <- substr(paste(parts[nzchar(parts)], collapse = ", "), 1L, 160L)
        keep <- job$keep %||% function(value) TRUE
        kept <- TRUE
        value <- cedar_shared_result(job$key, function() { built <<- TRUE; job$build() }, cache(),
                                     keep = function(value) { kept <<- isTRUE(keep(value)); kept })
        if (is.null(value)) "the build returned nothing; not kept"
        else if (!built) "already built"
        else if (kept) "built"
        else "built without a part; not kept"
      }
    }, error = function(e) paste("failed:", conditionMessage(e)))
    message(sprintf("[preload] %s: %s: %s (%.1fs)", place, label, outcome,
                    as.numeric(difftime(Sys.time(), started, units = "secs"))))
    if (i < length(jobs)) schedule(function() run(i + 1L), gap)
    else {
      held <- cedar_cache_held(cache())
      message(sprintf("[preload] the cache holds %d results, %.0f MB; it keeps %.0f MB", held$n, held$mb, held$max_mb))
    }
  }
  # A callback scheduled now runs when the event loop starts: the wait before
  # the first job is counted from there, not from this call during startup.
  schedule(function() schedule(function() run(1L), start_after), 0)
  invisible(length(jobs))
}

# What the app's cache holds, for the build-ahead's last line. The cache
# (cachem::cache_mem(), made in global.R) keeps CEDAR_SHARED_CACHE_MB
# megabytes, Shiny's own 200 when unset, counting each value by object.size(),
# and makes room by dropping the result read longest ago: a build-ahead
# larger than that pushes out what it built first, which its page then
# rebuilds for its first reader. The line shows how close it is.
cedar_cache_held <- function(cache) {
  keys <- cache$keys()
  bytes <- sum(vapply(keys, function(k) as.numeric(utils::object.size(cache$get(k))), numeric(1)))
  list(n = length(keys), mb = bytes / 1024^2, max_mb = cache$info()$max_size / 1024^2)
}

# An error a page caught: told to the reader and written to the log. The
# notice closes by itself, so without the log line a page left empty by a
# caught error leaves nothing to find afterwards (ISSUES I85). Where there is
# no session to tell (a result built ahead at start), the log line is all.
cedar_notify_caught <- function(what, e, type = "error", duration = 10) {
  message("[caught] ", what, ": ", conditionMessage(e))
  if (!is.null(shiny::getDefaultReactiveDomain())) {
    showNotification(paste0(what, ": ", conditionMessage(e)), type = type, duration = duration)
  }
}

signal_load_complete <- function(session, id, duration_sec = NULL,
                                 cached = NULL, error = FALSE) {
  session$sendCustomMessage(paste0(id, "_load_complete"), list(
    duration_sec = if (!is.null(duration_sec)) round(duration_sec, 1) else NULL,
    operation_id = if (is.null(duration_sec)) NULL else attr(duration_sec, "operation_id"),
    cached       = if (is.null(cached)) NULL else isTRUE(cached),
    error        = isTRUE(error)
  ))
}
