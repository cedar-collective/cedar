# Pathways > Catalog Issues > Issues: every place the catalog is unclear or
# contradicts itself, as CEDAR's readings found them, one card per issue. Built
# for someone who has never read a catalog: each card opens on the problem in
# a line, then the catalog's own words, why it matters, what CEDAR's map does,
# who can answer, and the question to send. The rows and their words are
# built in R/features/catalog-questions.R; this file only lays them out.

catalog_issues_method <- function() {
  tagList(
    p("CEDAR reads each program's page in the catalog into the rules its maps are drawn from, quoting the catalog for every rule. Whatever the page leaves unclear is written down as an issue instead of guessed: two numbers that disagree, courses it never names, wording that reads two ways, a rule it states elsewhere or not at all. Every program CEDAR has read is listed, with or without a map."),
    p("CEDAR's catalog scan also flags every program whose page gives its degree total two ways, read or not; those are listed too."),
    p("An issue on CEDAR's side is one CEDAR settles itself: the catalog states the rule on a page CEDAR's copy did not keep, or the catalog leaves a choice and CEDAR's reading made one."),
    p("Each issue is a person's reading of the catalog, written up by Claude in a CEDAR development session and kept with the reading. To change one, edit the reading's triage and recompile the maps (catalog-normalization.md, \"Open questions and who can settle them\")."))
}

# One card: the problem in a line, open to the rest.
catalog_issue_card <- function(issue) {
  kind <- switch(issue$side, catalog = issue$problem, cedar = "cedar", unsorted = "unsorted")
  label <- switch(issue$side, catalog = issue$problem_label, cedar = "On CEDAR's side", unsorted = CATALOG_QUESTION_NOT_SORTED)
  said <- issue$quotes[[1]]
  quote <- function(text) {
    if (nchar(text) <= 420L) return(tags$blockquote(class = "catalog-issue-quote-text", text))
    tags$blockquote(class = "catalog-issue-quote-text", paste0(substr(text, 1L, 400L), "…"),
      tags$details(class = "catalog-issue-more", tags$summary("The whole passage"), text))
  }
  tags$details(class = "catalog-issue",
    tags$summary(class = "catalog-issue-summary",
      span(class = paste0("catalog-issue-kind catalog-issue-kind--", kind), label),
      span(class = "catalog-issue-headline", issue$headline)),
    div(class = "catalog-issue-body",
      div(class = "catalog-issue-ask",
        div(class = "catalog-issue-label", "The question"),
        p(issue$ask),
        tags$button(type = "button", class = "btn btn-outline-secondary btn-sm catalog-issue-copy",
                    `data-cedar-copy` = issue$ask, "Copy the question")),
      if (nrow(said)) div(class = "catalog-issue-quotes",
        div(class = "catalog-issue-label", "The catalog says"),
        div(class = "catalog-issue-quote-grid", lapply(seq_len(nrow(said)), function(i)
          tags$figure(class = "catalog-issue-quote", tags$figcaption(said$section[i]),
            if (nzchar(said$quote[i])) quote(said$quote[i]) else
              p(class = "text-hint", paste0("The page has no \u201c", said$section[i], "\u201d section.")),
            # The page these words are on, one link per quote: a concentration's
            # opens that concentration (tests/e2e/check-catalog-quotes.mjs).
            tags$a(class = "catalog-issue-link", href = said$catalog_url[i], target = "_blank",
                   rel = "noopener noreferrer", "Find it on the catalog page \u2197"))))),
      tags$dl(class = "catalog-issue-facts",
        if (nzchar(issue$why)) tagList(tags$dt("Why it matters"), tags$dd(issue$why)),
        if (nzchar(issue$on_map)) tagList(tags$dt("On CEDAR's map"), tags$dd(issue$on_map)),
        tags$dt("Who can answer"), tags$dd(issue$who))))
}

# Every issue of each program, under the program's name, its map and a link to its page.
catalog_issue_groups <- function(issues) {
  lapply(unique(issues$program), function(program) {
    own <- issues[issues$program == program, ]
    div(class = "catalog-issues-program",
      div(class = "catalog-issues-program-head",
        section_heading(program, level = "h6", class = "catalog-issues-program-title"),
        span(class = "catalog-issues-program-meta",
          span(class = "catalog-issue-map", own$map[1]),
          paste0(nrow(own), if (nrow(own) == 1L) " issue" else " issues"))),
      lapply(seq_len(nrow(own)), function(i) catalog_issue_card(own[i, ])))
  })
}

# The kinds of problem as one row of chips, each with its count: the filter
# and the overview at once.
catalog_issue_kind_picker <- function(input_id, issues) {
  kinds <- catalog_issue_kind_counts(issues)
  radioButtons(input_id, "What kind of problem", inline = TRUE, choiceValues = kinds$value,
    choiceNames = lapply(seq_len(nrow(kinds)), function(i) span(
      class = paste0("catalog-issue-kind catalog-issue-kind--", if (nzchar(kinds$value[i])) kinds$value[i] else "all"),
      kinds$label[i], span(class = "catalog-issue-count", kinds$n[i]))))
}

catalogIssuesUI <- function(id, drafts, issues) {
  ns <- NS(id)
  if (is.null(drafts)) return(empty_state("No catalog readings are compiled for this institution."))
  tagList(
    subtab_header("Open issues", "One card per problem in the catalog: open it for the catalog's own words, why it matters and the question to ask.",
      method = catalog_issues_method()),
    uiOutput(ns("stale")),
    div(class = "filters-compact catalog-issues-filters",
      div(class = "catalog-issue-kinds", catalog_issue_kind_picker(ns("problem"), issues)),
      fluidRow(
        column(5, selectInput(ns("program"), "Program", catalog_issue_program_choices(issues), width = "100%")),
        column(4, textInput(ns("search"), "Words in the issue", placeholder = "e.g. total, elective, ENGL 1120", width = "100%")),
        column(3, filter_actions(downloadButton(ns("download"), "Download these questions"))))),
    uiOutput(ns("list")),
    dashboard_section("On CEDAR's side",
      "Problems CEDAR settles itself, not the catalog: a rule on a page CEDAR's copy did not keep, or a choice CEDAR's reading made.",
      uiOutput(ns("cedar"))),
    dashboard_section("Maps drawn from a reading",
      "Each Degree Explorer map compiled from a reading, whether its reading is signed off, and what the map leaves out.",
      reactable::reactableOutput(ns("boards")),
      method = tagList(
        p("A map compiled from a reading takes the place of the hand-built map for the same degree, or joins the degree list when there is none. It is labelled a draft until a person signs off the exact reading it was compiled from."),
        p("What the map leaves out is its catalog row's note, also shown under \"Rules behind this plan\" in Degree Explorer. The status is read when the app starts, so a sign-off shows after the next restart."))))
}

catalogIssuesServer <- function(id, drafts, issues, boards) {
  if (is.null(drafts)) return(invisible(NULL))
  moduleServer(id, function(input, output, session) {
    search <- debounce(reactive(input$search %||% ""), 400)
    shown <- reactive(filter_catalog_issues(issues[issues$side != "cedar", ], input$program %||% "", input$problem %||% "", search()))
    output$stale <- renderUI({
      if (!length(drafts$questions_stale)) return(NULL)
      div(class = "alert alert-warning", tags$strong("These readings changed after the list was compiled: "),
        paste(drafts$questions_stale, collapse = ", "),
        ". Their issues may be out of date until the maps are recompiled (scripts/compile-degree-interpretations.R --write).")
    })
    output$list <- renderUI({
      rows <- shown()
      if (!nrow(rows)) return(empty_state("No issue matches these choices."))
      div(class = "catalog-issues-list", catalog_issue_groups(rows))
    })
    output$cedar <- renderUI({
      rows <- filter_catalog_issues(issues[issues$side == "cedar", ], input$program %||% "", "", search())
      if (!nrow(rows)) return(empty_state("None for these choices."))
      div(class = "catalog-issues-list", catalog_issue_groups(rows))
    })
    output$boards <- reactable::renderReactable({
      reactable::reactable(degree_draft_board_rows(boards), theme = cedar_tbl_theme, compact = TRUE, pagination = FALSE, wrap = TRUE,
        columns = list(degree = reactable::colDef(name = "Degree", minWidth = 160),
          review = reactable::colDef(name = "Its reading", minWidth = 200),
          note = reactable::colDef(name = "What the map leaves out", minWidth = 360,
            cell = function(value) if (nzchar(value)) value else "\u2014")))
    })
    output$download <- downloadHandler(
      filename = function() "catalog-questions.md",
      content = function(file) writeLines(format_catalog_issues(shown(),
        catalog_issue_scope(input$program %||% "", input$problem %||% "", search())), file))
  })
}
