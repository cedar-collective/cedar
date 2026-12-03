# graduation-groups.R — the three groups Bird's Eye > Graduation follows, side by side
#
# Who is close to a degree, who has the credits for one, and who is past the
# aid limit: how many are enrolled, where they are a year later, and how many
# left? The groups are defined once (GRADUATION_GROUPS and graduation_group(),
# lists/aid_progress.R) and a student is in one of them or in none.
#
# Two sources of credits, kept apart, as on the rest of the page. The students
# enrolled each fall are placed by the running timeline (get_credit_standing(),
# readable records only, so every enrolled count is a floor). The students who
# left are placed by the registrar's totals when they stopped
# (get_exit_credits()). No rate mixes the two.
#
# A sibling of graduation-dashboard.R, not a part of it: that payload is one
# group's students who left, built once a group; this one sets the three
# groups beside each other, built once a scope, and is the only reader of the
# enrolled side. One text rendering, format_graduation_groups(), is the only
# place a number is rounded.
#
#   build_graduation_groups()          the payload
#   describe_graduation_groups()       its scope bar's facts
#   graduation_groups_table()          the three groups, for display
#   graduation_group_outcome_rows()    each group a year later (the latest fall followed)
#   plot_group_outcomes()              each group a year later, drawn
#   format_graduation_groups()         the text preview

# A year later, in drawing order: the cone's outcome and its label.
GRADUATION_OUTCOMES <- c(degree = "Awarded a degree", enrolled = "Still enrolled, no degree",
                         gone = "Not enrolled, no degree")

#' The three groups side by side
#'
#' @param exit A `get_exit_credits()` result: the students who left.
#' @param standing A `get_credit_standing()` result for the same scope: the
#'   students enrolled each fall. NULL at a student level the enrolled side is
#'   not read for (the groups are a bachelor's degree's credits): the payload
#'   then holds the students who left only.
#' @param opt `min_n` (followed students a group, or a group's fall, needs for
#'   a share; default the standing's).
#' @return list(`groups` (one row a group, in `GRADUATION_GROUPS` order:
#'   `group`, `label`, `who`, the students who left in it (`n_left`,
#'   `left_share_pct` of everyone who left, `pell_pct`, `gpa_below_pct`), the
#'   students enrolled in the latest fall (`n_enrolled`), and the latest fall
#'   with a year later to read (`n_followed`, `n_degree`, `n_still`, `n_gone`);
#'   the enrolled columns are NA without `standing`), `meta`, with how many of
#'   the followed fall's students could be placed (`n_followed_placed`,
#'   `n_followed_not_readable`)).
#'
#' One followed fall, never a line of them. The credits of a student whose
#' record began before the class lists cannot be read, so the early falls hold
#' only recent arrivals who brought most of their credit. Fall by fall the
#' share not enrolled falls as those records fill in, for that reason alone,
#' and a share corrects it no more than a count does.
build_graduation_groups <- function(exit, standing = NULL, opt = list()) {
  if (is.null(exit$groups) || !identical(exit$groups$group, GRADUATION_GROUPS$group)) {
    stop("[graduation-groups.R] `exit` lacks its groups (get_exit_credits()).", call. = FALSE)
  }
  if (!is.null(standing) && is.null(standing$by_group)) {
    stop("[graduation-groups.R] `standing` lacks by_group (get_credit_standing()).", call. = FALSE)
  }
  left <- exit$groups
  groups <- tibble::tibble(group = GRADUATION_GROUPS$group, label = GRADUATION_GROUPS$label,
                           who = graduation_group_words(GRADUATION_GROUPS$group),
                           n_left = left$n, left_share_pct = left$share_pct, pell_pct = left$pell_pct,
                           gpa_below_pct = left$gpa_below_pct)
  enrolled <- tibble::tibble(group = GRADUATION_GROUPS$group, n_enrolled = NA_integer_, n_followed = NA_integer_,
                             n_degree = NA_integer_, n_still = NA_integer_, n_gone = NA_integer_)
  sm <- standing$meta
  if (!is.null(standing)) {
    at <- function(term, col) {
      rows <- standing$by_group[standing$by_group$term %in% term, ]
      if (nrow(rows) == 0L) return(rep(NA_integer_, nrow(enrolled)))
      rows[[col]][match(enrolled$group, rows$group)]
    }
    enrolled <- enrolled %>%
      mutate(n_enrolled = at(sm$latest_term, "n"), n_followed = at(sm$followed_term, "n_followed"),
             n_degree = at(sm$followed_term, "n_degree"), n_still = at(sm$followed_term, "n_enrolled"),
             n_gone = at(sm$followed_term, "n_gone"))
  }
  groups <- groups %>% left_join(enrolled, by = "group", relationship = "one-to-one")
  # A count of a fall's students, NA where no such fall is read.
  in_fall <- function(term, col) {
    row <- standing$terms[standing$terms$term %in% term, ]
    if (NROW(row) == 1L) row[[col]] else NA_integer_
  }
  em <- exit$meta
  list(groups = groups,
       meta = list(has_enrolled = !is.null(standing), min_n = as.integer(opt$min_n %||% sm$min_n %||% 10L),
                   n_left = em$n_left, n_left_in_groups = sum(groups$n_left),
                   first_exit_term = em$first_exit_term, last_exit_term = em$last_exit_term,
                   n_not_judged = em$n_not_judged, edge = em$edge, degree_edge = em$degree_edge,
                   gpa_floor = em$gpa_floor, credit_ceiling = em$credit_ceiling, exit_min_n = em$min_n,
                   latest_term = sm$latest_term, followed_term = sm$followed_term,
                   n_placed = in_fall(sm$latest_term, "n_placed"),
                   n_not_readable = in_fall(sm$latest_term, "n_not_readable"),
                   n_prior_degree = in_fall(sm$latest_term, "n_prior_degree"),
                   n_followed_placed = in_fall(sm$followed_term, "n_placed"),
                   n_followed_not_readable = in_fall(sm$followed_term, "n_not_readable")))
}

#' What the page counted, as facts for its scope bar
#' @param payload A `build_graduation_groups()` result.
#' @return A named character vector, in display order.
describe_graduation_groups <- function(payload) {
  m <- payload$meta
  terms <- if (m$n_left > 0L) paste0(fmt_term(m$first_exit_term),
                                     if (m$last_exit_term != m$first_exit_term) paste0(" to ", fmt_term(m$last_exit_term)))
  c(`Left without a degree` = fmt_count(m$n_left),
    `Last terms` = terms %||% "none",
    `In one of the three groups` = fmt_count(m$n_left_in_groups),
    `Enrolled, credits readable` = if (!m$has_enrolled || is.null(m$latest_term)) "not read" else
      paste0(fmt_count(m$n_placed), " in ", fmt_term(m$latest_term)),
    `A year later read for` = if (!m$has_enrolled || is.null(m$followed_term)) "no fall yet" else fmt_term(m$followed_term),
    `Enrollment settled through` = fmt_term(m$edge),
    `Degrees through` = fmt_term(m$degree_edge))
}

# Each outcome as a share of the students followed, NA under the guard.
.group_outcome_shares <- function(rows, min_n) {
  rows %>% mutate(degree_pct = ifelse(n_followed >= min_n, 100 * n_degree / n_followed, NA_real_),
                  enrolled_pct = ifelse(n_followed >= min_n, 100 * n_enrolled / n_followed, NA_real_),
                  gone_pct = ifelse(n_followed >= min_n, 100 * n_gone / n_followed, NA_real_))
}

#' Each group a year later, for the latest fall that can be followed
#'
#' @param payload A `build_graduation_groups()` result.
#' @return One row a group: `group`, `label`, `n_followed`, `n_degree`,
#'   `n_enrolled`, `n_gone` and each as a share of `n_followed` (NA under
#'   `meta$min_n`). No rows when no fall has a year later to read.
graduation_group_outcome_rows <- function(payload) {
  g <- payload$groups
  if (!payload$meta$has_enrolled || is.null(payload$meta$followed_term)) g <- g[0, ]
  g %>%
    transmute(group, label, n_followed, n_degree, n_enrolled = n_still, n_gone) %>%
    .group_outcome_shares(payload$meta$min_n)
}

#' The three groups, for display
#'
#' @param payload A `build_graduation_groups()` result.
#' @return One row a group: `group`, `label`, `who`, `n_enrolled`,
#'   `degree_pct`, `enrolled_pct`, `gone_pct` (of the fall followed; NA under
#'   the guard or with no enrolled side), `n_left`, `pell_pct`,
#'   `gpa_below_pct`.
graduation_groups_table <- function(payload) {
  later <- payload$groups %>%
    transmute(group, n_followed = dplyr::coalesce(n_followed, 0L), n_degree, n_enrolled = n_still, n_gone) %>%
    .group_outcome_shares(payload$meta$min_n)
  payload$groups %>%
    transmute(group, label, who, n_enrolled, degree_pct = later$degree_pct, enrolled_pct = later$enrolled_pct,
              gone_pct = later$gone_pct, n_left, pell_pct, gpa_below_pct)
}

# ── Plots ────────────────────────────────────────────────────────────────────

.graduation_outcome_colours <- function() {
  c(degree = CEDAR_SEMANTIC_COLORS[["positive"]], enrolled = CEDAR_PALETTE[[2]],
    gone = CEDAR_SEMANTIC_COLORS[["reference"]])
}

#' Each group a year later: awarded a degree, still enrolled, not enrolled
#'
#' @param payload A `build_graduation_groups()` result.
#' @param measure "count" (students) or "share" (of the group's followed students).
#' @return A plotly figure: one bar a group, in the page's order from the
#'   top, each named at its end with the students not enrolled.
plot_group_outcomes <- function(payload, measure = "count") {
  if (!measure %in% c("count", "share")) stop("[graduation-groups.R] measure is count or share.", call. = FALSE)
  o <- graduation_group_outcome_rows(payload) %>% filter(n_followed >= payload$meta$min_n)
  if (nrow(o) == 0L) stop("[graduation-groups.R] too few students followed to draw.", call. = FALSE)
  colours <- .graduation_outcome_colours()
  fig <- plotly::plot_ly()
  for (key in names(GRADUATION_OUTCOMES)) {
    count <- o[[paste0("n_", key)]]
    share <- o[[paste0(key, "_pct")]]
    fig <- plotly::add_trace(
      fig, y = o$label, x = if (measure == "count") count else share, type = "bar", orientation = "h",
      name = GRADUATION_OUTCOMES[[key]], marker = list(color = colours[[key]]),
      text = paste0(fmt_count(count), " · ", sprintf("%.0f%%", share)), textposition = "inside",
      insidetextanchor = "middle", textangle = 0,
      hovertext = paste0(o$label, "<br>", GRADUATION_OUTCOMES[[key]], ": ", fmt_count(count), " of ",
                         fmt_count(o$n_followed), " (", sprintf("%.1f%%", share), ")"),
      hoverinfo = "text")
  }
  # The students lost, named at the end of each bar: on the count view the
  # part can be too thin to hold its own label.
  total <- if (measure == "count") o$n_followed else rep(100, nrow(o))
  fig <- plotly::add_annotations(
    fig, x = total, y = o$label, xanchor = "left", xshift = 6, showarrow = FALSE,
    text = paste0(fmt_count(o$n_gone), " not enrolled · ", sprintf("%.0f%%", o$gone_pct)))
  plotly::layout(fig, barmode = "stack", uniformtext = list(minsize = 10, mode = "hide"),
                 yaxis = list(title = "", type = "category", categoryorder = "array", categoryarray = o$label,
                              autorange = "reversed"),
                 xaxis = if (measure == "count") list(title = "Students", range = c(0, 1.22 * max(total))) else
                   list(title = "Share of the students followed", ticksuffix = "%", range = c(0, 122),
                        tickvals = seq(0, 100, 20)),
                 legend = list(orientation = "h", y = 1.02, yanchor = "bottom", traceorder = "normal"),
                 margin = list(t = 40, l = 150))
}

# ── Text preview ─────────────────────────────────────────────────────────────

#' The payload as text: computational evidence, not the page
#' @param payload A `build_graduation_groups()` result.
#' @return Character lines.
format_graduation_groups <- function(payload) {
  m <- payload$meta
  pct <- function(x) ifelse(is.na(x), "--", sprintf("%.1f%%", x))
  num <- function(x) ifelse(is.na(x), "--", fmt_count(x))
  term <- function(x) if (is.null(x)) "none" else fmt_term(x)
  t <- graduation_groups_table(payload)
  c("THE THREE GROUPS",
    paste0("Left without a degree: ", fmt_count(m$n_left), ", ", fmt_count(m$n_left_in_groups),
           " of them in one of the three groups"),
    paste0("Enrolled side: ", if (!m$has_enrolled) "not read at this level" else
      paste0(term(m$latest_term), ", ", num(m$n_placed), " readable, ", num(m$n_not_readable),
             " not readable; a year later read for ", term(m$followed_term), ", ", num(m$n_followed_placed),
             " readable, ", num(m$n_followed_not_readable), " not")),
    "",
    sprintf("  %-20s %9s %8s %9s %8s %8s %8s %8s", "Group", "Enrolled", "Degree", "Enrolled+", "Gone", "Left",
            "Pell", "GPA low"),
    sprintf("  %-20s %9s %8s %9s %8s %8s %8s %8s", t$label, num(t$n_enrolled), pct(t$degree_pct),
            pct(t$enrolled_pct), pct(t$gone_pct), fmt_count(t$n_left), pct(t$pell_pct), pct(t$gpa_below_pct)),
    paste0("  ", t$label, ": ", t$who))
}
