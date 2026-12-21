# Admin > Catalog Issues (Pathways > Catalog Readings, then Catalog Issues, until
# 2026-12-21): one list, every
# issue in the catalog and where it stands (catalog-issues.R). Sources and decisions remain
# files. Its Extraction diagnostics tab (the older parser's flags) was retired
# on 2026-11-27, and its Draft interpretations and Visualization rules tabs on
# 2026-12-05: the reviewer's workbench was the page nobody could follow, and
# Degree Explorer's "Rules behind this plan" shows the rules a map draws, for
# the map in view. load_catalog_review(), filter_catalog_review() and
# catalog_review_detail() remain for inspecting an analysis from the console
# and for the tests of the parser.

# One row per issue, with where it stands (NULL with no compiled readings).
catalog_review_issues <- function(drafts, boards) {
  if (is.null(drafts)) return(NULL)
  catalog_issue_rows(drafts$questions, drafts$quotes, boards$status, drafts$issue_status)
}

catalogReviewUI <- function(id, drafts = NULL, boards = NULL) {
  ns <- NS(id)
  catalogIssuesUI(ns("issues"), drafts, catalog_review_issues(drafts, boards))
}

catalogReviewServer <- function(id, drafts = NULL, boards = NULL) {
  moduleServer(id, function(input, output, session) {
    catalogIssuesServer("issues", drafts, catalog_review_issues(drafts, boards), boards)
  })
}

# Where the readings' store sits, beside the scans' (`root`,
# <data>/catalog-scans/<institution>): <data>/catalog-normalizations/<institution>.
catalog_review_store <- function(root) {
  file.path(dirname(dirname(root)), "catalog-normalizations", basename(root))
}

# The staging of the committed readings into the store, built when the app
# starts. No page waits for it since Draft interpretations was retired
# (2026-12-05), but production's store gets its staged readings only here:
# scripts/sync-catalog-store.sh copies packets and captured pages, not
# proposals, and a map's draft or reviewed label is read from the store
# (degree_board_review_status()). Last in the queue: half a minute in one
# piece (ISSUES M86).
catalog_normalization_staging_job <- function(root, capture_root,
    draft_dir = file.path(cedar_institution_dir(), "catalog_interpretations")) {
  list(key = catalog_normalization_staging_key(root, draft_dir),
       build = function() stage_catalog_normalization_drafts(root, draft_dir, capture_root))
}

catalog_review_preload_jobs <- function(root, review_root = catalog_review_store(root)) {
  list(function() catalog_normalization_staging_job(review_root, root))
}
