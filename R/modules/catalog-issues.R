# Admin > Catalog Issues > Issues: every place the catalog is unclear or
# contradicts itself, as CEDAR's readings found them, one card per issue, and
# where each stands: for CEDAR, and in the catalog. Built for someone who has
# never read a catalog: each card opens on the problem in a line and its
# status, then the catalog's own words, each linked to the page it is on, why
# it matters, and what CEDAR and the catalog have done about it. The rows and
# their words are built in R/features/catalog-questions.R; a status is a row
# of the status table beside the readings. This file only lays them out.

catalog_issues_method <- function() {
  statuses <- function(table) tags$dl(class = "catalog-issue-facts",
    lapply(seq_len(nrow(table)), function(i) tagList(
      tags$dt(catalog_issue_status_badge(table$code[i], table$label[i])), tags$dd(table$meaning[i]))))
  cedar_method_notes(
    start = "We read each program's page in the catalog and write down its rules, with the catalog's own words beside each one. Degree Explorer's maps are drawn from those rules.",
    count = tagList(
      tags$p("When the page is unclear we do not guess. We write it down as an issue. Two numbers may disagree, a required course may never be named, a sentence may have two meanings, or a rule may be missing."),
      tags$p("Each issue has two statuses. The first says what CEDAR has done about it:"),
      statuses(CATALOG_ISSUE_CEDAR_STATUSES),
      tags$p("The second says whether the catalog has been fixed:"),
      statuses(CATALOG_ISSUE_CATALOG_STATUSES),
      tags$p("Every program we have read is listed, with or without a map. Our scan of the catalog also lists any program whose page gives the total for its degree in two different ways, even if we have not read it yet.")),
    caution = c(
      "An issue stays on the list after CEDAR has decided it, so that the catalog's wording can still be fixed.",
      "The issues were written with the help of an AI model (Claude). Each one quotes the catalog, so you can check it."))
}

# A status, as a badge: its label, coloured by its code.
catalog_issue_status_badge <- function(code, label) {
  span(class = paste0("catalog-issue-status catalog-issue-status--", gsub("_", "-", code)), label)
}

# One card: the problem in a line and where it stands, open to the rest.
catalog_issue_card <- function(issue) {
  kind <- if (nzchar(issue$problem)) issue$problem else "unsorted"
  said <- issue$quotes[[1]]
  standing <- catalog_issue_standing(issue)
  quote <- function(text) {
    if (nchar(text) <= 420L) return(tags$blockquote(class = "catalog-issue-quote-text", text))
    tags$blockquote(class = "catalog-issue-quote-text", paste0(substr(text, 1L, 400L), "…"),
      tags$details(class = "catalog-issue-more", tags$summary("The whole passage"), text))
  }
  tags$details(class = "catalog-issue",
    tags$summary(class = "catalog-issue-summary",
      span(class = paste0("catalog-issue-kind catalog-issue-kind--", kind), issue$problem_label),
      span(class = "catalog-issue-headline", issue$headline),
      span(class = "catalog-issue-statuses",
        catalog_issue_status_badge(issue$cedar_status, issue$cedar_label),
        if (issue$catalog_status != "unclear") catalog_issue_status_badge(issue$catalog_status, issue$catalog_label))),
    div(class = "catalog-issue-body",
      if (nrow(said)) div(class = "catalog-issue-quotes",
        div(class = "catalog-issue-label", "The catalog says"),
        div(class = "catalog-issue-quote-grid", lapply(seq_len(nrow(said)), function(i)
          tags$figure(class = "catalog-issue-quote", tags$figcaption(said$section[i]),
            if (nzchar(said$quote[i])) quote(said$quote[i]) else
              p(class = "text-hint", paste0("The page has no “", said$section[i], "” section.")),
            # The page these words are on, one link per quote: a concentration's
            # opens that concentration (tests/e2e/check-catalog-quotes.mjs).
            tags$a(class = "catalog-issue-link", href = said$catalog_url[i], target = "_blank",
                   rel = "noopener noreferrer", "Find it on the catalog page ↗"))))),
      tags$dl(class = "catalog-issue-facts",
        if (nzchar(issue$why)) tagList(tags$dt("Why it matters"), tags$dd(issue$why)),
        tags$dt("For CEDAR"), tags$dd(standing[["cedar"]]),
        tags$dt("In the catalog"), tags$dd(standing[["catalog"]]),
        if (nzchar(issue$decided)) tagList(tags$dt("Decided"), tags$dd(issue$decided)))))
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

# A row of chips, each with its count: the filter and the overview at once.
catalog_issue_chip_picker <- function(input_id, label, counts, chip) {
  radioButtons(input_id, label, inline = TRUE, choiceValues = counts$value,
    choiceNames = lapply(seq_len(nrow(counts)), function(i)
      chip(counts$value[i], tagList(counts$label[i], span(class = "catalog-issue-count", counts$n[i])))))
}

catalogIssuesUI <- function(id, drafts, issues) {
  ns <- NS(id)
  if (is.null(drafts)) return(empty_state("No catalog readings are compiled for this institution."))
  listed <- catalog_issue_listed(issues)
  kind_chip <- function(value, content) span(class = paste0("catalog-issue-kind catalog-issue-kind--", if (nzchar(value)) value else "all"), content)
  status_chip <- function(value, content) span(class = paste0("catalog-issue-status catalog-issue-status--", if (nzchar(value)) gsub("_", "-", value) else "all"), content)
  tagList(
    subtab_header("Issues", "One card per problem in the catalog, with where it stands for CEDAR and in the catalog: open it for the catalog's own words and why it matters.",
      method = catalog_issues_method()),
    uiOutput(ns("stale")),
    div(class = "filters-compact catalog-issues-filters",
      div(class = "catalog-issue-kinds", catalog_issue_chip_picker(ns("problem"), "What kind of problem", catalog_issue_kind_counts(listed), kind_chip)),
      div(class = "catalog-issue-kinds", catalog_issue_chip_picker(ns("cedar"), "Where it stands for CEDAR", catalog_issue_status_counts(listed), status_chip)),
      fluidRow(
        column(5, selectInput(ns("program"), "Program", catalog_issue_program_choices(listed), width = "100%")),
        column(4, textInput(ns("search"), "Words in the issue", placeholder = "e.g. total, elective, ENGL 1120", width = "100%")),
        column(3, filter_actions(downloadButton(ns("download"), "Download these issues"))))),
    uiOutput(ns("list")),
    uiOutput(ns("cleared")),
    dashboard_section("Maps drawn from a reading",
      "Each Degree Explorer map compiled from a reading, whether its reading is signed off, and what the map leaves out.",
      reactable::reactableOutput(ns("boards")),
      method = cedar_method_notes(
        start = "Some Degree Explorer maps are made from the rules CEDAR read in the catalog. Such a map replaces the one made by hand for the same degree, or is added if there was none.",
        count = "It is marked as a draft until a person has checked the reading it was made from and signed it off. A new sign-off shows after the app restarts.",
        left_out = "What the map leaves out is also shown in Degree Explorer, under \"Rules behind this plan\".")))
}

catalogIssuesServer <- function(id, drafts, issues, boards) {
  if (is.null(drafts)) return(invisible(NULL))
  moduleServer(id, function(input, output, session) {
    search <- debounce(reactive(input$search %||% ""), 400)
    listed <- catalog_issue_listed(issues)
    shown <- reactive(filter_catalog_issues(listed, input$program %||% "", input$problem %||% "", input$cedar %||% "", search()))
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
    # Flags found to be no issue leave the list, and are kept here with the reason.
    output$cleared <- renderUI({
      cleared <- issues[issues$cedar_status == "not_an_issue", ]
      if (!nrow(cleared)) return(NULL)
      info_panel(paste0(nrow(cleared), if (nrow(cleared) == 1L) " flag" else " flags", " found to be no issue"),
        tags$ul(lapply(seq_len(nrow(cleared)), function(i) tags$li(
          tags$strong(cleared$program[i], .noWS = "after"),
          paste0(": ", cleared$headline[i], ". ", cleared$cedar_note[i])))))
    })
    output$boards <- reactable::renderReactable({
      reactable::reactable(degree_draft_board_rows(boards), theme = cedar_tbl_theme, compact = TRUE, pagination = FALSE, wrap = TRUE,
        columns = list(degree = reactable::colDef(name = "Degree", minWidth = 160),
          review = reactable::colDef(name = "Its reading", minWidth = 200),
          note = reactable::colDef(name = "What the map leaves out", minWidth = 360,
            cell = function(value) if (nzchar(value)) value else "—")))
    })
    output$download <- downloadHandler(
      filename = function() "catalog-issues.md",
      content = function(file) {
        program <- input$program %||% ""
        title <- if (nzchar(program)) listed$program[match(program, listed$program_id)] else ""
        writeLines(format_catalog_issues(shown(),
          catalog_issue_scope(title, input$problem %||% "", input$cedar %||% "", search())), file)
      })
  })
}
