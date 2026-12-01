# CEDAR-PLATFORM: a trend verdict as a chart shows it
#
# compute_rate_trend() (R/trunk/utils.R) judges a line across its terms:
# rising, falling, steady (a slope within chance and the terms' own scatter)
# or too few terms to judge. A chart that draws several lines names each
# line's verdict in its legend, in these words, so the verdict sits on the
# chart and needs no sentence under it (shiny-modules.md#below-a-chart).
# The words are neutral: whether rising is better depends on the measure,
# which the line's colour or name already says.
#
# compute_rate_trend()'s "steady" is every line with no slope to report, and it
# covers two lines a reader tells apart at a glance: one whose terms stay close
# to it, and one that goes widely up and down. trend_verdict() splits them by
# how far the terms sit from the fitted line (`resid_sd`, in points): `flat`
# ("steady") within CEDAR_TREND_SWING_POINTS, `swinging` ("up and down") beyond
# it. A line read without the split keeps "no clear trend", which claims
# neither.
CEDAR_TREND_WORDS <- c(rising = "rising", falling = "falling", steady = "no clear trend",
                       flat = "steady", swinging = "up and down",
                       too_few_terms = "too few terms to judge")

# How far, in points, the terms of a line with no trend typically sit from its
# fitted line before it is called up and down and not steady. On the return
# rates the split was first drawn for (Holds, 2026-12-01), the lines a reader
# would call steady sat 0.4 to 3.5 points from their line and the ones that
# bounce 5.6 to 15.7.
CEDAR_TREND_SWING_POINTS <- 5

#' A trend's direction, with a line that has no trend read as steady or up and down
#'
#' @param direction compute_rate_trend()'s `direction`.
#' @param resid_sd Its `resid_sd`: how far the terms typically sit from the
#'   fitted line, in points (NA under four terms).
#' @param swing_points The distance beyond which a line with no trend is up
#'   and down.
#' @return `direction`, with "steady" as "flat" or "swinging" where the scatter
#'   is known. A line of three terms stays "steady" (no clear trend): three
#'   terms cannot tell a steady line from one that swings.
trend_verdict <- function(direction, resid_sd, swing_points = CEDAR_TREND_SWING_POINTS) {
  if (length(direction) != length(resid_sd)) {
    stop("[trend_words.R] trend_verdict(): direction and resid_sd must be the same length", call. = FALSE)
  }
  unknown <- setdiff(stats::na.omit(direction), c("rising", "falling", "steady", "too_few_terms"))
  if (length(unknown)) {
    stop("[trend_words.R] trend_verdict(): not a compute_rate_trend() direction: ",
         paste(unknown, collapse = ", "), call. = FALSE)
  }
  verdict <- as.character(direction)
  split <- !is.na(direction) & direction == "steady" & !is.na(resid_sd)
  verdict[split] <- ifelse(resid_sd[split] > swing_points, "swinging", "flat")
  verdict
}

#' A line's legend name with its trend verdict
#'
#' @param name The line's name.
#' @param direction A `compute_rate_trend()` direction or a trend_verdict(), or
#'   NA for a line no trend was read for (it keeps its name alone).
#' @return "Passed it · rising".
trend_legend_name <- function(name, direction) {
  unknown <- setdiff(stats::na.omit(direction), names(CEDAR_TREND_WORDS))
  if (length(unknown)) stop("[trend_words.R] unknown trend direction: ", paste(unknown, collapse = ", "), call. = FALSE)
  ifelse(is.na(direction), name, paste0(name, " · ", CEDAR_TREND_WORDS[direction]))
}
