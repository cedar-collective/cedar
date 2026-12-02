# Pathways > Catalog Readings. Sources and decisions remain files.
# Its Extraction diagnostics tab (the older parser's flags) was retired on
# 2026-11-27: the readings replaced it, and the one flag still worth reading,
# a degree total the catalog states two ways, is a catalog question now
# (catalog_total_conflict_questions()). load_catalog_review(),
# filter_catalog_review() and catalog_review_detail() remain for inspecting an
# analysis from the console and for the tests of the parser.

catalogReviewUI <- function(id, catalog, roadmaps, drafts = NULL) {
  ns <- NS(id)
  # The open questions first: the list most readers come for, and it reads
  # from memory. Then the readings behind them, then the rules a board draws.
  navset_tab(id = ns("mode"), selected = "questions",
    nav_panel("Catalog questions", value = "questions", catalogQuestionsUI(ns("questions"), drafts)),
    nav_panel("Draft interpretations", value = "program", catalogNormalizationUI(ns("normalization"))),
    nav_panel("Visualization rules", value = "rules", degreePlanRulesUI(ns("rules"), catalog, roadmaps)))
}

# Render only text and a small tag vocabulary. No catalog attributes, scripts,
# active embeds or event handlers ever reach the browser; list nesting survives.
catalog_review_source_view <- function(value) {
  if (!is.character(value) || length(value) != 1L) {
    return(tags$pre(as.character(jsonlite::toJSON(value, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA))))
  }
  document <- catalog_html_document(value)
  root <- xml2::xml_find_first(document, "//div[@id='cedar-source']")
  allowed <- c("div", "p", "ul", "ol", "li", "span", "strong", "em", "b", "i", "br", "table", "thead", "tbody", "tr", "th", "td", "code", "pre")
  render <- function(node) {
    if (xml2::xml_type(node) == "text") return(xml2::xml_text(node))
    name <- xml2::xml_name(node)
    if (name %in% c("script", "style")) return(NULL)
    if (!name %in% allowed) name <- "span"
    htmltools::tag(name, lapply(xml2::xml_contents(node), render))
  }
  div(class = "cedar-body", lapply(xml2::xml_contents(root), render))
}

# Where the readings' store sits, beside the scans' (`root`,
# <data>/catalog-scans/<institution>): <data>/catalog-normalizations/<institution>.
catalog_review_store <- function(root) {
  file.path(dirname(dirname(root)), "catalog-normalizations", basename(root))
}

# What the preload builds for Catalog Readings: the staging Draft
# interpretations waits for, the page's one slow result. Its other two tabs
# read what the app loaded and open as fast as any page. Made in its turn,
# since its key reads every reading's and packet's file.
catalog_review_preload_jobs <- function(root, review_root = catalog_review_store(root)) {
  list(function() catalog_normalization_staging_job(review_root, root))
}

catalogReviewServer <- function(id, root, active, catalog, roadmaps,
    review_root = catalog_review_store(root), shared = NULL,
    drafts = NULL, boards = NULL) {
  moduleServer(id, function(input, output, session) {
    degreePlanRulesServer("rules", catalog, roadmaps, shared)
    catalogQuestionsServer("questions", drafts, boards)
    catalogNormalizationServer("normalization", root = review_root, capture_root = root,
      active = reactive(isTRUE(active()) && identical(input$mode, "program")))
  })
}
