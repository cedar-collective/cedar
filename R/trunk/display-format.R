# Display formatters shared by every layer.
#
# One way to write a count on a page, in a sentence, a hover or a note. Kept
# apart from trunk/utils.R, which is enrollment-projection model source: an
# edit there rebuilds both projection bundles at deploy.
#
# Exported functions:
#   fmt_count(x)
#   fmt_points(x, unit, chance)                         a gap between two rates, with its ±
#   shared_axis_range(values, low, high, pad, limits)   one scale across a switch

#' A count as text: a whole number with thousands separators
#'
#' @param x Numbers; rounded to whole.
#' @return Character, the same length: "1,234"; an em dash where `x` is NA.
#'   No padding, so a vector's values paste cleanly into sentences.
fmt_count <- function(x) {
  if (!is.numeric(x) && !is.logical(x)) {
    stop("[display-format.R] fmt_count() takes numbers, not ", class(x)[[1]], ".", call. = FALSE)
  }
  out <- rep("—", length(x))
  known <- !is.na(x)
  out[known] <- formatC(round(as.numeric(x[known])), format = "f", digits = 0, big.mark = ",")
  out
}

#' A gap between two rates as text: signed points, one decimal
#'
#' One way to write a gap wherever a page shows one (a card, a table, a
#' hover): always signed, with a minus sign and not a hyphen. Plotly prints
#' every digit of a signed template format, so a gap is formatted here and
#' passed as text.
#'
#' @param x Gaps, in percentage points.
#' @param unit TRUE to end in " points"; FALSE where the unit is shown apart
#'   from the figure.
#' @param chance NULL, or how far each gap could move just from which students
#'   happened to be counted, in points (rate_gap_chance()'s `chance`, two
#'   standard errors), the same length as `x`: written after the gap as its
#'   ±, and left off where it is NA.
#' @return Character, the same length: "+18.3 points", "−18.1 points",
#'   "+18.3 ± 3.1 points"; an em dash where `x` is NA.
fmt_points <- function(x, unit = TRUE, chance = NULL) {
  if (!is.numeric(x) && !is.logical(x)) {
    stop("[display-format.R] fmt_points() takes numbers, not ", class(x)[[1]], ".", call. = FALSE)
  }
  if (!is.null(chance) && length(chance) != length(x)) {
    stop("[display-format.R] fmt_points() takes one chance for each gap: ", length(chance), " for ", length(x), ".",
         call. = FALSE)
  }
  out <- rep("—", length(x))
  known <- !is.na(x)
  pm <- if (is.null(chance)) "" else ifelse(is.na(chance[known]), "", sprintf(" ± %.1f", as.numeric(chance[known])))
  out[known] <- paste0(sub("^-", "−", sprintf("%+.1f", as.numeric(x[known]))), pm, if (isTRUE(unit)) " points")
  out
}


#' One axis range for a chart that a switch redraws
#'
#' A chart behind a switch (radio buttons choosing a term type, a GPA band, a
#' group) draws one choice at a time. Its axis is set from every choice's
#' values, so moving the switch moves the marks and never the scale under
#' them: two choices are read against each other only on one scale. Pass
#' every value the chart can draw under any choice (with an error bar's ends
#' where it draws them).
#'
#' @param values Numbers: every value any choice draws. NA is ignored.
#' @param low Where the axis starts: a number (0, the default, for bars), or
#'   NULL to start below the smallest value by `pad`.
#' @param high Where it ends: a number (100 for a share), or NULL (the
#'   default) to end above the largest value by `pad`.
#' @param pad The room left past the data at an end set from it, as a share
#'   of the span between the two ends, so the outermost mark is not cut off.
#' @param limits Bounds the range never passes, e.g. c(0, 100) for a share.
#' @return Numeric c(low, high) for plotly's `range`. Stops when no value is
#'   known: a chart with nothing to draw under any choice has no scale.
shared_axis_range <- function(values, low = 0, high = NULL, pad = 0.05, limits = c(-Inf, Inf)) {
  if (!is.numeric(values)) {
    stop("[display-format.R] shared_axis_range() takes numbers, not ", class(values)[[1]], ".", call. = FALSE)
  }
  known <- values[is.finite(values)]
  if (length(known) == 0L) {
    stop("[display-format.R] shared_axis_range(): no value to scale under any choice.", call. = FALSE)
  }
  lo <- if (is.null(low)) min(known) else low
  hi <- if (is.null(high)) max(known) else high
  span <- hi - lo
  if (span <= 0) span <- max(abs(hi), 1)
  if (is.null(low)) lo <- lo - pad * span
  if (is.null(high)) hi <- hi + pad * span
  c(max(lo, limits[[1]]), min(hi, limits[[2]]))
}
