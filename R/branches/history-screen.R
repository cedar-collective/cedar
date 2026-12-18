# A course-term against its own earlier offerings: the one screen Regstats'
# bumps, dips and drops and Courses > Drops' "more than usual" share.
#
# A value (a census, a count of early drops or of late withdrawals) is raised
# when it lies further from the mean of the course's strictly earlier offerings
# than `pct_sd` times their population SD, by more than `min_impacted` students.
# `impacted` is that excess: the students past the usual range, in the
# direction screened. These are descriptive screens, not significance tests. A
# row with fewer than two earlier offerings, or earlier offerings that never
# differed (SD 0), has no usual range and is not screened.
#
# The rows arrive with their prior-history columns
# (add_prior_history_stats(), R/trunk/history-stats.R), so what counts as an
# earlier offering (which campus, season and part of term) is the caller's.
#
# Depends on: nothing.

#' Screen rows against their own history
#'
#' @param rows Rows carrying the value, its prior mean and its prior SD.
#' @param value,mean,sd The three columns' names.
#' @param thresholds A list with `min_impacted` (students) and `pct_sd` (SDs).
#' @param direction `"high"` raises values above the usual, `"low"` below,
#'   `"both"` either way.
#' @return The raised rows of `rows`, with `sd_deviation` (signed, in prior SDs)
#'   and `impacted` added.
screen_against_history <- function(rows, value, mean, sd, thresholds,
                                   direction = c("high", "low", "both")) {
  direction <- match.arg(direction)
  missing <- setdiff(c(value, mean, sd), names(rows))
  if (length(missing)) {
    stop("[history-screen.R] screen_against_history(): rows need column(s) ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  for (name in c("min_impacted", "pct_sd")) {
    x <- thresholds[[name]]
    if (!is.numeric(x) || length(x) != 1L || is.na(x)) {
      stop("[history-screen.R] screen_against_history(): thresholds$", name,
           " must be one number", call. = FALSE)
    }
  }
  v <- rows[[value]]
  m <- rows[[mean]]
  s <- rows[[sd]]
  gap <- switch(direction, high = v - m, low = m - v, both = abs(v - m))
  rows$sd_deviation <- (v - m) / s
  rows$impacted <- gap - thresholds[["pct_sd"]] * s
  keep <- is.finite(rows$sd_deviation) & !is.na(s) & s > 0 &
    !is.na(rows$impacted) & rows$impacted > thresholds[["min_impacted"]]
  rows[keep, , drop = FALSE]
}
