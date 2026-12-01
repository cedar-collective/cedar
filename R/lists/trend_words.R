# CEDAR-PLATFORM: a trend verdict as a chart shows it
#
# compute_rate_trend() (R/trunk/utils.R) judges a line across its terms:
# rising, falling, steady (a slope within chance and the terms' own scatter)
# or too few terms to judge. A chart that draws several lines names each
# line's verdict in its legend, in these words, so the verdict sits on the
# chart and needs no sentence under it (shiny-modules.md#below-a-chart).
# The words are neutral: whether rising is better depends on the measure,
# which the line's colour or name already says.
CEDAR_TREND_WORDS <- c(rising = "rising", falling = "falling", steady = "no clear trend",
                       too_few_terms = "too few terms to judge")

#' A line's legend name with its trend verdict
#'
#' @param name The line's name.
#' @param direction A `compute_rate_trend()` direction, or NA for a line no
#'   trend was read for (it keeps its name alone).
#' @return "Passed it · rising".
trend_legend_name <- function(name, direction) {
  unknown <- setdiff(stats::na.omit(direction), names(CEDAR_TREND_WORDS))
  if (length(unknown)) stop("[trend_words.R] unknown trend direction: ", paste(unknown, collapse = ", "), call. = FALSE)
  ifelse(is.na(direction), name, paste0(name, " · ", CEDAR_TREND_WORDS[direction]))
}
