# Shiny Module: Admin > Card Gallery
#
# Every card variant the helpers in R/modules/ui-helpers.R draw, once each, in
# the app's own stylesheet, so a change to a card is looked at in one place,
# in light and dark, before the pages that use it (docs/developers/
# shiny-modules.md, "Cards"; ISSUES M115). Static: the figures are examples,
# written here, and no table is read. tests/e2e/card-gallery.test.mjs checks
# that every variant of a kind draws its parts alike.
#
# Exported functions:
#   cardGalleryUI(id)

# The parts of a whole, for the finding card's bar.
.card_gallery_parts <- function() {
  tibble::tibble(
    n = c(120L, 45L, 15L),
    tone = c("success", "warning", "critical"),
    label = c("First part", "Second part", "Third part"),
    detail = c(NA_character_, "a detail beside it", NA_character_))
}

cardGalleryUI <- function(id) {
  ns <- NS(id)
  example_method <- "Every figure here is an example written into the gallery, not CEDAR's data."

  tagList(
    dashboard_section(
      "Figure Cards, One of a Row",
      "A figure, what it counts and a line under it, a few to a row.",
      method = example_method,
      div(id = ns("stat_cards"),
          cedar_card_row(
            compact = TRUE,
            cedar_stat_card("1,234", "what the figure counts"),
            cedar_stat_card("56.7%", "a rate", "123 of 217 behind it"),
            cedar_stat_card("8", "with an eyebrow", eyebrow = "Fall 2026", scope = "of 41 listed"),
            cedar_stat_card("+4.2 pts", "a comparison", cedar_card_note("worse than overall", tone = "worse")),
            cedar_stat_card("-1.8 pts", "a comparison", cedar_card_note("better than overall", tone = "better")),
            cedar_stat_card("312", "a caveat under it", cedar_card_note("read with care: a term in progress", tone = "caution")),
            cedar_stat_card(eyebrow = "A short ranked list",
                            cedar_card_list(c("First item", "Second item", "Third item"), c("40 (31%)", "22 (17%)", "9 (7%)")))
          )),
      div(id = ns("tone_cards"),
          cedar_card_row(
            compact = TRUE,
            lapply(CEDAR_CARD_TONES, function(tone) cedar_stat_card("42", paste0("tone = \"", tone, "\""), tone = tone))
          ))
    ),

    dashboard_section(
      "A Labelled Row",
      "A row of figures under a label, set against the row the others are read against.",
      method = example_method,
      div(id = ns("stat_rows"),
          cedar_stat_row("The row the others are read against", code = "ALL", reference = TRUE,
                         cedar_stat_card("2,410", "courses", tone = "reference"),
                         cedar_stat_card("18.2%", "a rate", tone = "reference")),
          cedar_stat_row("One unit", code = "UNIT",
                         cedar_stat_card("310", "courses", cedar_card_note("13% of total")),
                         cedar_stat_card("21.0%", "a rate", cedar_card_note("+2.8 pts vs overall", tone = "worse"))))
    ),

    dashboard_section(
      "Findings",
      "A finding's count to act on, then the bar, the list or the table it splits into, two to a row.",
      method = example_method,
      div(id = ns("finding_cards"),
          cedar_card_row(
            cedar_finding_card("A finding", scope = "Fall 2026",
                               headline = "180", caption = "students in the whole",
                               cedar_segment_figure(.card_gallery_parts(), "180 split into three parts.")),
            cedar_finding_card("A finding that asks for action", scope = "of 41 listed courses", warn = TRUE,
                               headline = "12", caption = "courses to look at",
                               cedar_card_note("Where to read more", tone = "link")),
            cedar_finding_card("Set against what was expected",
                               headline = "+6.1 pts", caption = "against similar students",
                               cedar_card_note("Worse than similar students", tone = "worse"),
                               cedar_compare_bars(tibble::tibble(
                                 label = c("This group", "Similar students"), share = c(0.42, 0.36),
                                 text = c("42.0%", "36.0%"), reference = c(FALSE, TRUE)))),
            cedar_finding_card("A finding in a tone", tone = "success",
                               cedar_card_list(c("First program", "Second program"), c("+12%", "+8%")))
          ))
    ),

    dashboard_section(
      "Beside a Chart",
      "A chart's one figure, large, as tall as the chart beside it.",
      method = example_method,
      div(id = ns("takeaway_cards"),
          cedar_card_row(
            cedar_takeaway_card("Fall 2025", "+18.3", "points between the two lines", unit = "points",
                                parts = tibble::tibble(value = c("38.1%", "19.8%"),
                                                       label = c("the first line", "the second line"),
                                                       series = c(1L, NA_integer_))),
            cedar_takeaway_card("Fall 2025", "11.7%", "one line's latest rate")
          ))
    ),

    dashboard_section(
      "Link Cards",
      "Somewhere to go: a link or a button, drawn the same.",
      method = example_method,
      div(id = ns("link_cards"),
          cedar_card_row(
            compact = TRUE,
            cedar_link_card(
              cedar_card_eyebrow("A link holding a figure"),
              cedar_card_figure("14", unit = "courses"),
              cedar_card_label("with the most behind it"),
              cedar_card_list(c("FIRST 1110", "SECOND 2210", "THIRD 1010"), c("38", "21", "12")),
              href = "?tab=card-gallery", compact = TRUE),
            cedar_link_card(
              cedar_card_eyebrow("A button holding a figure"),
              cedar_card_figure("3", unit = "courses"),
              cedar_card_label("with the most behind it"),
              cedar_card_list(c("FIRST 1110", "SECOND 2210"), c("9", "4")),
              button = list(`data-gallery` = "button"), compact = TRUE),
            cedar_link_card(
              cedar_card_eyebrow("The one open now"),
              cedar_card_figure("7", unit = "courses"),
              cedar_card_label("with the most behind it"),
              button = list(`data-gallery` = "current"), current = TRUE, compact = TRUE),
            cedar_link_card(
              cedar_card_eyebrow("None to show"),
              cedar_card_figure("0", unit = "courses"),
              cedar_card_label("None flagged"),
              button = list(`data-gallery` = "empty"), compact = TRUE, empty = TRUE)
          )),
      cedar_link_card(
        cedar_card_eyebrow("The one a page leads with"),
        cedar_link_card_title("A question it answers by an analysis?"),
        cedar_link_card_text("What the page does with the question, in two or three sentences."),
        cedar_link_card_meta("Opens the page", icon("arrow-right")),
        href = "?tab=card-gallery", stripe = TRUE, feature = TRUE),
      div(id = ns("page_cards"), class = "cedar-home-grid cedar-home-grid--top",
          cedar_link_card(
            cedar_link_card_title("A page's card"),
            cedar_link_card_text("What the page answers, in a sentence."),
            cedar_link_card_meta("Where it is"),
            href = "?tab=card-gallery", icon = "chart-line", arrow = TRUE, stripe = TRUE),
          cedar_link_card(
            cedar_card_eyebrow("A topic"),
            cedar_link_card_title("A question it answers?"),
            href = "?tab=card-gallery"),
          cedar_link_card(
            cedar_card_eyebrow("Feature Spotlight"),
            cedar_link_card_title("A feature worth a look"),
            cedar_link_card_text("What it does, in a sentence."),
            href = "?tab=card-gallery", icon = "star", arrow = "Open feature", stripe = TRUE))
    )
  )
}
