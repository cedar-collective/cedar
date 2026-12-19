# Statistics available before each observation, computed with Welford's stable
# running variance. Non-finite values supply no evidence. SD describes the
# observed history (denominator n); fewer than two observations cannot supply SD.
prior_history_stats <- function(values) {
  stopifnot(is.numeric(values))
  tibble::as_tibble(.prior_history_running(values, seq_along(values) == 1L))
}

# The running statistics down one vector that holds several histories, one
# after another: each history starts where `starts` is TRUE, and nothing
# before it counts in it. One pass over the rows, with the arithmetic of a
# history read on its own, so the numbers are the same to the last bit.
.prior_history_running <- function(values, starts) {
  size <- length(values)
  counts <- integer(size)
  means <- spreads <- rep(NA_real_, size)
  totals <- numeric(size)
  n <- 0L
  avg <- m2 <- total <- 0
  for (i in seq_len(size)) {
    if (starts[i]) {
      n <- 0L
      avg <- m2 <- total <- 0
    }
    counts[i] <- n
    totals[i] <- total
    if (n > 0L) means[i] <- avg
    if (n >= 2L) spreads[i] <- sqrt(max(0, m2 / n))
    if (is.finite(values[i])) {
      n <- n + 1L
      delta <- values[i] - avg
      avg <- avg + delta / n
      m2 <- m2 + delta * (values[i] - avg)
      total <- total + values[i]
    }
  }
  list(hist_n = counts, hist_mean = means, hist_sd = spreads, hist_sum = totals)
}

# Append prior-only summaries to uniquely ordered observations within groups.
# Generic infrastructure: callers define both the grouping and ordering grain.
# Tied/unknown ordering values are rejected rather than depending on row order.
# The rows come back as a grouped split would give them: the groups in
# group_by()'s order, each group's rows in time, the group columns first.
# Every group is read in one pass over the rows (.prior_history_running()):
# a table built for each group took a minute of Regstats' run over every
# course of two campuses.
add_prior_history_stats <- function(df, values, groups, order_by) {
  required <- unique(c(values, groups, order_by))
  if (!all(required %in% names(df))) stop("Missing history columns: ",
    paste(setdiff(required, names(df)), collapse = ", "))
  keys <- c(groups, order_by)
  if (anyNA(df[[order_by]]) || anyDuplicated(as.data.frame(df[keys]))) {
    stop("Prior history requires a unique, non-missing ordering value within each group.")
  }
  not_numeric <- values[!vapply(values, function(v) is.numeric(df[[v]]), logical(1))]
  if (length(not_numeric) > 0L) {
    stop("Prior history reads numbers: ", paste(not_numeric, collapse = ", "), " is not numeric.")
  }
  df <- dplyr::ungroup(df)
  append_stats <- function(rows, starts) {
    for (value in values) {
      stats <- .prior_history_running(rows[[value]], starts)
      rows[paste0(value, "_", names(stats))] <- stats
    }
    rows
  }
  if (nrow(df) == 0L) return(append_stats(df, logical(0)))
  df <- tibble::as_tibble(df) %>%
    dplyr::arrange(dplyr::across(dplyr::all_of(groups)), .data[[order_by]])
  group_id <- dplyr::group_indices(dplyr::group_by(df, dplyr::across(dplyr::all_of(groups))))
  starts <- c(TRUE, group_id[-1L] != group_id[-length(group_id)])
  # A new table of the columns alone, as a grouped split builds: the input's
  # own stamps (a measure table's build and edges) are not this table's.
  cols <- c(groups, setdiff(names(df), groups))
  out <- tibble::new_tibble(stats::setNames(lapply(cols, function(col) df[[col]]), cols), nrow = nrow(df))
  append_stats(out, starts)
}

# The same statistics at one point of each group's history: the observations
# strictly before `at`, summarized once per group. For a reader asking about
# one term, where add_prior_history_stats() would walk every row's history
# (seconds over a whole season's courses). Returns the rows at `at`, each with
# the columns add_prior_history_stats() gives it: equal to that function's
# rows at `at` (test-history-stats.R holds it).
prior_history_at <- function(df, values, groups, order_by, at) {
  required <- unique(c(values, groups, order_by))
  if (!all(required %in% names(df))) stop("Missing history columns: ",
    paste(setdiff(required, names(df)), collapse = ", "))
  if (length(at) != 1L || is.na(at)) stop("prior_history_at() reads one point: `at` must be one value.")
  keys <- c(groups, order_by)
  if (anyNA(df[[order_by]]) || anyDuplicated(as.data.frame(df[keys]))) {
    stop("Prior history requires a unique, non-missing ordering value within each group.")
  }
  df <- dplyr::ungroup(df)
  point <- df[df[[order_by]] == at, , drop = FALSE]
  before <- df[df[[order_by]] < at, , drop = FALSE]
  for (value in values) {
    x <- before[[value]]
    finite <- is.finite(x)
    seen <- before[finite, groups, drop = FALSE]
    seen$.x <- x[finite]
    stats <- seen %>%
      dplyr::group_by(dplyr::across(dplyr::all_of(groups))) %>%
      dplyr::summarize(.n = dplyr::n(), .mean = mean(.x),
                       .sd = if (dplyr::n() >= 2L) sqrt(max(0, mean((.x - mean(.x))^2))) else NA_real_,
                       .sum = sum(.x), .groups = "drop")
    at_point <- dplyr::left_join(point[groups], stats, by = groups, relationship = "one-to-one")
    point[[paste0(value, "_hist_n")]] <- dplyr::coalesce(at_point$.n, 0L)
    point[[paste0(value, "_hist_mean")]] <- at_point$.mean
    point[[paste0(value, "_hist_sd")]] <- at_point$.sd
    point[[paste0(value, "_hist_sum")]] <- dplyr::coalesce(at_point$.sum, 0)
  }
  point
}
