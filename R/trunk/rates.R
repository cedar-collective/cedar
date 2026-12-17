# rates.R — a rate from two counts
#
# One way to turn a count and its whole into a percent, wherever a count is a
# part of another count (ISSUES M54): never rounded (a display rounds for
# itself), and NA where the whole is zero or under a floor, so a rate over too
# few is never a number. Written 2026-12-16 for a share of DFW grades; the
# rates written out by hand before it move here as they are touched.

#' A count as a percent of its whole
#'
#' @param n The count: one value, or one per whole.
#' @param of Its whole (the denominator).
#' @param min_n The smallest whole a rate is given for.
#' @return `100 * n / of`, unrounded; NA where the whole is NA, zero or under
#'   `min_n`.
rate_pct <- function(n, of, min_n = 1L) {
  if (!is.numeric(n) || !is.numeric(of)) {
    stop("[rates.R] rate_pct() takes counts, not ", class(n)[[1]], " and ", class(of)[[1]], ".", call. = FALSE)
  }
  if (length(min_n) != 1L || is.na(min_n) || min_n < 1) {
    stop("[rates.R] rate_pct(): min_n is one whole number, 1 or more.", call. = FALSE)
  }
  n <- as.numeric(n)
  of <- as.numeric(of)
  dplyr::if_else(!is.na(of) & of >= min_n, 100 * n / of, NA_real_)
}
