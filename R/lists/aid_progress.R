# CEDAR-PLATFORM: the lines the Graduation views read a departing student against
#
# Two general standards, not a record of anyone's aid: CEDAR's data holds no
# aid-eligibility field. A student below the GPA floor, or at or past the
# credit ceiling, would no longer meet the standing most aid asks for. A page
# that shows either says it is computed from these lines. A caller may pass
# its own in `opt`.
#
#   GPA floor       a cumulative GPA under 2.0
#   credit ceiling  160 attempted credits or more
#
# Credit bands for "how far along": the lower edge of each band after the
# first. 120 is the credits a bachelor's degree asks for.

# Pace: the credits a regular term that reach 120 in four years (eight
# regular terms) and in six (twelve), fastest first.
DEGREE_PACE_TERM_CREDITS <- c(four_year = 15, six_year = 10)

EXIT_GPA_FLOOR <- 2.0
# The credits a term that most aid counts as a full-time undergraduate load.
# Retention's warning signs read a student who finished a term in fewer.
FULL_TIME_TERM_CREDITS <- 12
# A heavy term: three credits past a four-year pace. With the two above, the
# bands Drops reads a student's load in (12, 15, 18).
HEAVY_TERM_CREDITS <- 18
EXIT_CREDIT_CEILING <- 160
EXIT_CREDIT_BREAKS <- c(30, 60, 90, 105, 120)

# The credits a bachelor's degree asks for, and the bands past it: a term's
# full load (15) and two past the line. A program may ask for more than 120;
# no table here holds each program's own total.
DEGREE_CREDITS <- 120
PAST_DEGREE_CREDIT_BREAKS <- DEGREE_CREDITS + c(0, 15, 30)
# The credits from which a student is near the end of a degree: the students
# past the line are read beside those between this and the line.
NEAR_DEGREE_CREDITS <- 90

#' Band labels for a set of lower edges
#'
#' @param breaks Increasing lower edges, e.g. `EXIT_CREDIT_BREAKS`.
#' @return One label per band: "Under 30", "30 to 59", ..., "120 or more".
exit_credit_band_labels <- function(breaks = EXIT_CREDIT_BREAKS) {
  if (length(breaks) < 1L || is.unsorted(breaks, strictly = TRUE)) {
    stop("[aid_progress.R] breaks must be increasing lower edges.", call. = FALSE)
  }
  c(paste("Under", breaks[1]),
    if (length(breaks) > 1L) paste(breaks[-length(breaks)], "to", breaks[-1] - 1),
    paste(breaks[length(breaks)], "or more"))
}

# ── The three groups the Graduation views follow ─────────────────────────────
#
# A student with no degree who is close to one, or past it, is in exactly one
# group. The first two are read on EARNED credits. The third is read on
# ATTEMPTED credits (the credit ceiling above, a general standard for aid),
# whatever the student has earned, and takes a student out of the other two:
# half the students past the ceiling have not earned that many, and the
# ceiling separates who goes on to finish where an earned line at the same
# number does not. A student under NEAR_DEGREE_CREDITS earned and under the
# ceiling is in none of them.
#
#   close     NEAR_DEGREE_CREDITS to under DEGREE_CREDITS earned, under the ceiling
#   credits   DEGREE_CREDITS earned or more, under the ceiling
#   limit     EXIT_CREDIT_CEILING attempted or more
#
# `line` and `basis` are the credits a student reaches to enter the group,
# which is where a student is followed from.
GRADUATION_GROUPS <- data.frame(
  group = c("close", "credits", "limit"),
  label = c("Close to a Degree", "Has the Credits", "Past the Aid Limit"),
  line = c(NEAR_DEGREE_CREDITS, DEGREE_CREDITS, EXIT_CREDIT_CEILING),
  basis = c("earned", "earned", "attempted"),
  stringsAsFactors = FALSE
)

# The Graduation page's tabs, by the value a link names one with
# (?tab=graduation&view=credits): a tab a group, then the summer finishers.
GRADUATION_VIEWS <- c(GRADUATION_GROUPS$group, "summer")

#' The group each student's credits put them in
#'
#' The one place a student is put in a group: the students who left are placed
#' by the registrar's totals when they stopped, and the students enrolled by
#' their running totals entering a term.
#'
#' @param earned Earned credits.
#' @param past_ceiling TRUE at `EXIT_CREDIT_CEILING` attempted credits or
#'   more. FALSE or NA (attempted credits not on record) is not past it: such a
#'   student is placed by the credits earned.
#' @param near,line The earned credits the first two groups begin at.
#' @return One of `GRADUATION_GROUPS$group` for each student, NA for a student
#'   in none of them.
graduation_group <- function(earned, past_ceiling, near = NEAR_DEGREE_CREDITS, line = DEGREE_CREDITS) {
  if (length(earned) != length(past_ceiling)) {
    stop("[aid_progress.R] graduation_group(): earned and past_ceiling differ in length.", call. = FALSE)
  }
  group <- rep(NA_character_, length(earned))
  group[!is.na(earned) & earned >= near] <- "close"
  group[!is.na(earned) & earned >= line] <- "credits"
  group[past_ceiling %in% TRUE] <- "limit"
  group
}

#' Who a group is, in words
#'
#' @param group One or more of `GRADUATION_GROUPS$group`.
#' @return e.g. "90 to 119 earned credits and under 160 attempted".
graduation_group_words <- function(group) {
  unknown <- setdiff(group, GRADUATION_GROUPS$group)
  if (length(unknown) > 0L) {
    stop("[aid_progress.R] not a Graduation group: ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  under <- paste("under", EXIT_CREDIT_CEILING, "attempted")
  words <- c(close = paste(NEAR_DEGREE_CREDITS, "to", DEGREE_CREDITS - 1, "earned credits and", under),
             credits = paste(DEGREE_CREDITS, "earned credits or more and", under),
             limit = paste(EXIT_CREDIT_CEILING, "attempted credits or more, whatever they earned"))
  unname(words[group])
}

#' What the three groups are, listed under the section's question
#'
#' Each group's name with the credits that put a student in it, in
#' `GRADUATION_GROUPS` order: stated open on the page, because every count on
#' it reads by them (The Three Groups, modules/graduation-three-groups.R).
#' The reason for each line is the section's paragraph, behind its link.
#'
#' @return `rule`, the sentence that leads the list, and `groups`, each group's
#'   credits named by its label.
graduation_groups_definition <- function() {
  credits <- c(close = paste(NEAR_DEGREE_CREDITS, "to", DEGREE_CREDITS - 1, "earned credits"),
               credits = paste(DEGREE_CREDITS, "earned credits or more"),
               limit = paste(EXIT_CREDIT_CEILING, "attempted credits or more, whatever they earned"))
  list(rule = "None of these students has a degree yet, and each is in one group only:",
       groups = stats::setNames(credits[GRADUATION_GROUPS$group], GRADUATION_GROUPS$label))
}
