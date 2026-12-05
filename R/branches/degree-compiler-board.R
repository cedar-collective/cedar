# Degree compiler, step 2: a compiled reading as a complete draft board.
#
# compile_degree_interpretation() (degree-compiler.R) drafts the rows; this
# file turns them into the same tables an authored board has
# (degree_catalogs ... degree_roadmap_plans), validates them with the same
# validators (validate_degree_catalog(), validate_degree_roadmaps()), and lets
# build_degree_roadmap() place them. Nothing here writes a file. A separate
# file because the board needs inputs the compiler does not: the course pages'
# requisite trees, the institution's shared math and English routes, and its
# planning defaults.
#
# Placement: a lower-division tile starts in semester 1 and an upper-division
# one at the plan's upper-level semester; the scheduler moves each later for
# prerequisites and load, as it does for an authored board. An elective slot's
# level is its group's: upper when every course its group requires is upper.
#
# Arrows: the course pages' structured requisites (extractor 1.4.0 or later),
# timed by the catalog's own template ("Earned" before; "or concurrently
# enrolled" before or same term). A requisite under wording the extractor does
# not recognise is held for a reviewer, never drawn. A pair listed each way
# (a lecture and its lab) is held too: the board cannot draw a cycle. A choice
# draws no arrow, so a course that needs one of its options waits on the
# choice's tiles as a course-count condition: planned a semester after the
# first of them, shown as a condition, never as an arrow.

DEGREE_BOARD_TIMING <- c(prior = "before", prior_or_concurrent = "before_or_same", concurrent = "before_or_same")
DEGREE_BOARD_DRAFT_NOTE <- "Draft compiled from a catalog reading that no one has reviewed yet."

degree_board_id <- function(x) {
  id <- gsub("^_+|_+$", "", gsub("[^a-z0-9]+", "_", tolower(x)))
  ifelse(grepl("^[a-z]", id), id, paste0("n_", id))
}

# Whole credits that add to `total` over `n` tiles (14 over 5 is 3, 3, 3, 3, 2).
degree_board_split_credits <- function(total, n) {
  each <- rep(total %/% n, n)
  extra <- round(total - sum(each))
  if (extra > 0) each[seq_len(extra)] <- each[seq_len(extra)] + 1
  each
}

#' The program record a packet reads: its entity, title, catalog page and passages
#'
#' A degree's or a minor's alike. The Catalog questions list reads this for every
#' reading; a board reads `degree_packet_program_facts()`, which adds the
#' degree total a minor's record does not have.
#'
#' @param packet A prepared packet.
#' @return List: `entity_id`, `title`, `catalog_url`, `blocks` (every program
#'   and concentration source block).
degree_packet_program_record <- function(packet) {
  unit <- Filter(function(u) any(startsWith(vapply(u$request$documents, function(d) d$id, ""), "programs:")), packet$units)
  if (length(unit) != 1L) stop("[degree-compiler-board.R] The packet has no single program unit")
  request <- unit[[1]]$request
  doc <- Filter(function(d) startsWith(d$id, "programs:"), request$documents)[[1]]
  list(entity_id = doc$id, title = doc$title, catalog_url = doc$catalog_url, blocks = request$source_blocks)
}

#' The program page's own facts a board cites
#'
#' @param packet A prepared packet.
#' @return List: `entity_id`, `title`, `catalog_url`, `hours_block` and
#'   `hours_quote` (the record's Degree Hours field, as written: "120", or "A
#'   minimum of 128 hours"; `degree_reading_degree_hours()` reads the number),
#'   `blocks` (every program and concentration source block, for citation sections).
degree_packet_program_facts <- function(packet) {
  record <- degree_packet_program_record(packet)
  hours <- Filter(function(b) identical(b$field, "degreeHours") && identical(b$entity_id, record$entity_id), record$blocks)
  if (length(hours) != 1L) stop("[degree-compiler-board.R] The program record has no Degree Hours field")
  list(entity_id = record$entity_id, title = record$title, catalog_url = record$catalog_url,
       hours_block = hours[[1]]$id, hours_quote = hours[[1]]$text, blocks = record$blocks)
}

#' The degree's credit total: the reading's credit rule on the Degree Hours field
#'
#' The record writes the total as text, a number or words ("A minimum of 128
#' hours"); the reading states it as a top-level credit rule citing that field,
#' and a reviewer signs the reading off. The board plans to the reading's number
#' (I99). When the record's text is a bare number, the two must agree.
#'
#' @param proposal The reading's `proposal`. @param program `degree_packet_program_facts()`.
#' @return The total, in credits.
degree_reading_degree_hours <- function(proposal, program) {
  cites_hours <- vapply(proposal$nodes, function(n)
    any(vapply(n$citations, function(x) identical(x$block_id, program$hours_block), TRUE)), TRUE)
  totals <- Filter(function(n) identical(n$kind, "credits") && identical(n$unit, "credits") && !nzchar(n$parent_id),
                   proposal$nodes[cites_hours])
  if (length(totals) != 1L) {
    stop("[degree-compiler-board.R] ", program$title, ": the reading needs one top-level credit rule citing the Degree Hours field (",
         program$hours_quote, "); it has ", length(totals))
  }
  hours <- as.numeric(totals[[1]]$minimum)
  stated <- as.character(jsonlite::fromJSON(program$hours_quote))
  if (grepl("^[0-9]+$", stated) && as.numeric(stated) != hours) {
    stop("[degree-compiler-board.R] ", program$title, ": the reading's ", hours,
         " degree credits disagree with the record's Degree Hours, ", stated)
  }
  hours
}

#' Each course's structured requisites, from the catalog analysis
#'
#' @param rule_nodes An analysis `rule-nodes.csv` (extractor 1.4.0 or later).
#' @param courses `degree_packet_course_facts()`: the courses whose requisites are read.
#' @return Tibble: `subject_course` (the course), `requisite` (the course it
#'   needs), `timing` (`prior`, `prior_or_concurrent`, `concurrent`, or `NA` when
#'   the wording is not a recognised template), `alternative` (one of several),
#'   `group` (the nearest "one of" node it sits under, "" when none),
#'   `quote`, `source_url` (the course's page).
degree_course_requisites <- function(rule_nodes, courses) {
  needed <- c("entity", "phase", "node_id", "parent_id", "operator", "course_codes", "text", "timing")
  missing <- setdiff(needed, names(rule_nodes))
  if ("timing" %in% missing) stop("[degree-compiler-board.R] The analysis predates extractor 1.4.0 (no requisite timing); re-run analyze_degree_catalog()")
  if (length(missing)) stop("[degree-compiler-board.R] rule nodes need ", paste(missing, collapse = ", "))
  rows <- rule_nodes[rule_nodes$entity %in% courses$course_ref & rule_nodes$phase %in% c("prerequisite", "corequisite"), ]
  parent_of <- stats::setNames(rows$parent_id, rows$node_id)
  leaves <- rows[rows$operator == "course" & nzchar(rows$course_codes), ]
  out <- lapply(seq_len(nrow(leaves)), function(i) {
    leaf <- leaves[i, ]; at <- leaf$parent_id; timing <- NA_character_; alternative <- FALSE; group <- ""; opaque <- FALSE
    while (nzchar(at) && at %in% rows$node_id) {
      node <- rows[rows$node_id == at, ]
      if (is.na(timing) && nzchar(node$timing)) timing <- node$timing
      if (node$operator %in% c("choose_n", "credits")) { if (!alternative) group <- at; alternative <- TRUE }
      if (node$operator == "condition") opaque <- TRUE
      at <- parent_of[[at]]
    }
    if (opaque) timing <- NA_character_
    codes <- trimws(strsplit(leaf$course_codes, "|", fixed = TRUE)[[1]])
    tibble::tibble(subject_course = courses$subject_course[match(leaf$entity, courses$course_ref)],
                   requisite = degree_compiler_course_code(codes), timing = timing, alternative = alternative, group = group,
                   quote = leaf$text, source_url = courses$catalog_url[match(leaf$entity, courses$course_ref)])
  })
  none <- tibble::tibble(subject_course = character(), requisite = character(), timing = character(),
                         alternative = logical(), group = character(), quote = character(), source_url = character())
  dplyr::distinct(dplyr::bind_rows(none, out), subject_course, requisite, .keep_all = TRUE)
}

#' The reading's requirement tree as `degree_rules` rows
#'
#' The page lists these as the board's recorded catalog requirements. Each
#' reading node becomes one rule under its own parent: "all of" and "one of"
#' groups, credit totals (a credit pool keeps its courses as children), courses,
#' and every other kind (GPA, grade, permission, restriction, an open question)
#' as a condition with the reading's wording. Information passages are left
#' out. A program's own rules are its core; a concentration's are a
#' concentration; admission and policy rules keep their own areas.
#' @param proposal The reading's `proposal`. @param courses `degree_packet_course_facts()`.
#' @return List: `rules` (`degree_rules` columns), `courses` (`degree_rule_courses`).
degree_reading_rules <- function(proposal, courses, catalog_id) {
  nodes <- degree_compiler_nodes(proposal)
  nodes$min_grade <- vapply(proposal$nodes, function(n) n$minimum_grade %||% "", "")
  info <- nodes$id[nodes$kind == "information"]
  if (any(nodes$parent_id %in% info)) stop("[degree-compiler-board.R] An information passage has rules under it")
  nodes <- nodes[!nodes$id %in% info, ]
  parents <- nodes$parent_id[nzchar(nodes$parent_id)]
  if (any(!parents %in% nodes$id)) stop("[degree-compiler-board.R] A rule's parent is not in the reading")
  root_of <- function(id) { while (nzchar(nodes$parent_id[nodes$id == id])) id <- nodes$parent_id[nodes$id == id]; id }
  root <- nodes[match(vapply(nodes$id, root_of, ""), nodes$id), ]
  area <- ifelse(root$phase == "admission", "entry", ifelse(root$phase == "policy", "completion",
                 ifelse(startsWith(root$entity_id, "programs:"), "core", "minor")))
  has_children <- nodes$id %in% parents
  operator <- dplyr::case_when(
    nodes$kind == "all" ~ "all",
    nodes$kind %in% c("any", "choose_n") ~ "choose_n",
    nodes$kind == "course_pool" & has_children & nodes$unit == "credits" ~ "credits",
    nodes$kind == "course_pool" & has_children ~ "choose_n",
    nodes$kind == "credits" ~ "credits",
    nodes$kind == "course" ~ "course",
    TRUE ~ "condition")
  if (any(operator == "condition" & has_children)) stop("[degree-compiler-board.R] A condition in the reading has rules under it")
  minimum <- ifelse(operator == "choose_n" & is.na(nodes$minimum), 1, nodes$minimum)
  if (any(operator %in% c("credits", "choose_n") & (is.na(minimum) | minimum <= 0))) stop("[degree-compiler-board.R] A credit or choice rule in the reading has no minimum")
  rule_id <- function(x) ifelse(nzchar(x), paste0(catalog_id, "-", degree_board_id(x)), "")
  rules <- data.frame(rule_id = rule_id(nodes$id), catalog_id = catalog_id, parent_id = rule_id(nodes$parent_id),
    phase = ifelse(root$phase == "admission", "admission", "degree"), area = area, target_course = "",
    label = nodes$label, operator = operator, minimum = ifelse(operator %in% c("credits", "choose_n"), as.character(minimum), ""),
    min_grade = nodes$min_grade, review_status = "draft",
    detail = ifelse(is.na(nodes$value) | nodes$value == nodes$label, "", nodes$value))
  leaf <- nodes[operator == "course", ]
  facts <- courses[match(leaf$course_ref, courses$course_ref), ]
  if (anyNA(facts$subject_course)) stop("[degree-compiler-board.R] A course rule names a course the packet does not have")
  list(rules = rules, courses = data.frame(rule_id = rule_id(leaf$id), subject_course = facts$subject_course,
    course_title = facts$title, credits = as.character(facts$credits_min)))
}

DEGREE_BOARD_COUNT_WORDS <- c(one = 1, two = 2, three = 3, four = 4, five = 5, six = 6)

#' Each course's enrollment conditions, from the catalog analysis
#'
#' The extractor structures class standing and program admission (its
#' milestones) and keeps other conditions as text. Recognised here:
#' "Restriction: permission ..." and other permission wording; "Admitted to ...";
#' and "a minimum of N upper-division courses in
#' <subject>", where the subject is the catalog's own name for it. Alternatives
#' made only of conditions ("Junior or Senior standing") become one condition.
#' A condition offered as an alternative to coursework, an exclusion ("Not
#' admitted to ..."), and wording nothing here recognises are held, with why.
#' @param rule_nodes An analysis `rule-nodes.csv` (extractor 1.4.0 or later).
#' @param courses `degree_packet_course_facts()`.
#' @return Tibble: `subject_course`, `kind` (`permission`, `course_count`, or NA
#'   when held), `label`, `minimum`, `subject_name` (a count's subject), `quote`,
#'   `section`, `source_url`, `why` (held only).
degree_course_conditions <- function(rule_nodes, courses) {
  needed <- c("entity", "field", "phase", "node_id", "parent_id", "operator", "milestone_relation", "milestone_label", "text")
  missing <- setdiff(needed, names(rule_nodes))
  if (length(missing)) stop("[degree-compiler-board.R] rule nodes need ", paste(missing, collapse = ", "))
  rows <- rule_nodes[rule_nodes$entity %in% courses$course_ref & rule_nodes$phase %in% c("prerequisite", "corequisite"), ]
  parent_of <- stats::setNames(rows$parent_id, rows$node_id)
  group_of <- function(id) {
    at <- parent_of[[id]]
    while (nzchar(at) && at %in% rows$node_id) {
      if (rows$operator[rows$node_id == at] %in% c("choose_n", "credits")) return(at)
      at <- parent_of[[at]]
    }
    ""
  }
  under <- function(group) { ids <- group; repeat { more <- setdiff(rows$node_id[rows$parent_id %in% ids], ids); if (!length(more)) return(ids); ids <- c(ids, more) } }
  count_pattern <- "^(Prerequisite: )?a minimum of ([a-z0-9]+) upper[- ]division courses in ([A-Za-z &]+)[.]?$"
  leaves <- rows[rows$operator %in% c("milestone", "condition"), ]
  one <- lapply(seq_len(nrow(leaves)), function(i) {
    leaf <- leaves[i, ]; text <- trimws(leaf$text)
    out <- tibble::tibble(entity = leaf$entity, group = group_of(leaf$node_id), kind = "permission", label = NA_character_,
      minimum = NA_real_, subject_name = NA_character_, quote = text, why = NA_character_,
      section = tools::toTitleCase(gsub("([a-z])([A-Z])", "\\1 \\2", leaf$field)))
    if (leaf$operator == "milestone") {
      if (leaf$milestone_relation == "is") out$label <- leaf$milestone_label
      else out$why <- "an exclusion, not a condition a student meets"
    } else if (grepl("^Not admitted to", text)) {
      out$why <- "an exclusion, not a condition a student meets"
    } else if (grepl("permission", text, ignore.case = TRUE)) {
      out$label <- sub("[.]$", "", sub("^Restriction: ", "", text)); substr(out$label, 1, 1) <- toupper(substr(out$label, 1, 1))
    } else if (grepl("^Admitted to ", text)) {
      out$label <- gsub(" ,", ",", sub("^Admitted to", "Admission to", text))
    } else if (grepl(count_pattern, text)) {
      n <- sub(count_pattern, "\\2", text); n <- if (grepl("^[0-9]+$", n)) as.numeric(n) else unname(DEGREE_BOARD_COUNT_WORDS[n])
      if (is.na(n)) out$why <- "enrollment condition in wording not recognised"
      else { out$kind <- "course_count"; out$minimum <- n; out$subject_name <- trimws(sub(count_pattern, "\\3", text))
             out$label <- paste0(n, "+ upper-division ", out$subject_name, " courses") }
    } else out$why <- "enrollment condition in wording not recognised"
    if (!is.na(out$why)) out$kind <- NA_character_
    out
  })
  none <- tibble::tibble(entity = character(), group = character(), kind = character(), label = character(), minimum = numeric(),
    subject_name = character(), quote = character(), why = character(), section = character())
  out <- dplyr::bind_rows(none, one)
  # A "one of" made only of conditions is one condition; one that also offers
  # coursework is an alternative a plan cannot show.
  grouped <- nzchar(out$group)
  coursework <- vapply(out$group, function(g) nzchar(g) && any(rows$operator[rows$node_id %in% under(g)] == "course"), TRUE, USE.NAMES = FALSE)
  out$why[grouped & coursework] <- "a condition offered as an alternative to coursework"
  out$kind[grouped & coursework] <- NA_character_
  pooled <- grouped & !coursework & !is.na(out$kind) & out$kind == "permission"
  if (any(out$kind[grouped & !coursework] %in% "course_count")) {
    out$why[grouped & !coursework & out$kind %in% "course_count"] <- "a course count offered as one of several conditions"
    out$kind[grouped & !coursework & out$kind %in% "course_count"] <- NA_character_
  }
  merged <- dplyr::summarize(dplyr::group_by(out[pooled, ], entity, group), kind = "permission",
    label = paste0("One of: ", paste(label, collapse = " or ")), minimum = NA_real_, subject_name = NA_character_,
    quote = paste(quote, collapse = " / "), why = NA_character_, section = section[1], .groups = "drop")
  out <- dplyr::bind_rows(out[!pooled, ], merged)
  out$subject_course <- courses$subject_course[match(out$entity, courses$course_ref)]
  out$source_url <- courses$catalog_url[match(out$entity, courses$course_ref)]
  # CAMPUS_ROLLUP: catalog course codes and the conditions their pages state; no
  # enrollment row and no campus is read here.
  dplyr::distinct(out[c("subject_course", "kind", "label", "minimum", "subject_name", "quote", "section", "source_url", "why")])
}

#' A reading's Gen Ed and open pools
#'
#' A program page lists some of its credit as Gen Ed by area ("Humanities: 3
#' credit hours chosen from the General Education curriculum list") or as what
#' remains of the University's requirements ("Additional coursework to meet
#' remaining University requirements"). Wording alone cannot tell these from a
#' pool with a real restriction ("12 credits outside the major"), so each
#' reading names them beside its proposal:
#' `"gen_ed_pools": [{"rule": "add-math", "area": "II"}, {"rule": "additional-gened", "area": ""}]`,
#' an empty area for the remainder. They draw no tiles: the board's Gen Ed cards
#' cover the areas (at the program's own minimum where it asks for more) and
#' its elective cards the rest. Every other unlisted pool stays a card.
#'
#' @param reading The reading file's contents.
#' @param compiled `compile_degree_interpretation()` output.
#' @param areas The Gen Ed areas a program can name a minimum for
#'   (`degree_shared_gen_ed_areas()`), or NULL when the board has no profile in
#'   the edition's shared rules: it would get no Gen Ed cards, so naming a pool
#'   there stops rather than leave its credits off the board.
#' @return data.frame: `rule_id`, `area` ("" for the remainder), `credits`.
degree_reading_gen_ed_pools <- function(reading, compiled, areas) {
  out <- data.frame(rule_id = character(), area = character(), credits = numeric())
  if (is.null(reading$gen_ed_pools)) return(out)
  if (is.null(areas)) {
    stop("[degree-compiler-board.R] The reading names Gen Ed pools, but its board has no profile in the edition's shared rules, so no Gen Ed cards would cover them")
  }
  ids <- vapply(reading$gen_ed_pools, function(p) p$rule, "")
  area <- vapply(reading$gen_ed_pools, function(p) p$area, "")
  slots <- compiled$rules[compiled$rules$role == "slot", ]
  wrong <- unique(c(setdiff(ids, slots$rule_id), ids[duplicated(ids)]))
  if (length(wrong)) {
    stop("[degree-compiler-board.R] gen_ed_pools names no unlisted pool of the reading, or names one twice: ", paste(wrong, collapse = ", "))
  }
  if (any(nzchar(area) & !area %in% areas)) {
    stop("[degree-compiler-board.R] gen_ed_pools names an area that is not one of ", paste(areas, collapse = ", "), ": ",
         paste(unique(area[nzchar(area) & !area %in% areas]), collapse = ", "))
  }
  credits <- slots$credits[match(ids, slots$rule_id)]
  if (any(nzchar(area) & is.na(credits))) {
    stop("[degree-compiler-board.R] A Gen Ed area pool states no credits: ", paste(ids[nzchar(area) & is.na(credits)], collapse = ", "))
  }
  rbind(out, data.frame(rule_id = ids, area = area, credits = credits))
}

#' Which of a reading's required shared math courses the math routes lead to
#'
#' A board plans its math as routes toward one shared math course: a
#' hand-built board's routes that all end there, each start's preparation on
#' the way. A reading that requires several (College Algebra and Introduction
#' to Statistics, I115) gets the routes to one; each other is drawn as the
#' program's own course, which is right only when the chosen routes already
#' hold that course's own preparation and do not pass through it. Statistics
#' needs Intermediate Algebra, which the College Algebra routes plan. Calculus
#' I beside College Algebra stops: College Algebra lies on Calculus I's routes
#' (from some starts only), and Calculus I needs Pre-Calculus, which College
#' Algebra's do not plan. When more than one would do, the preparation course
#' (College Algebra) leads: it is the step the others' placement rests on,
#' where a support course (Statistics) is where a route ends.
#'
#' @param required Node ids of the shared math courses the reading requires.
#' @param routes The hand-built boards' `math_routes`.
#' @param shared_nodes The shared node rows (`catalog_id` "*").
#' @return The routed node id, or `character()` when the reading requires none.
degree_board_routed_math <- function(required, routes, shared_nodes) {
  if (length(required) <= 1L) return(required)
  ends <- vapply(routes$node_ids, function(x) utils::tail(c("", degree_split_ids(x)), 1), "")
  planned <- function(code) {
    boards <- unique(routes$catalog_id[ends == code])
    boards <- sort(boards[vapply(boards, function(b) all(ends[routes$catalog_id == b] == code), TRUE)])
    if (!length(boards)) stop("[degree-compiler-board.R] No program's math routes end at ", code)
    unique(unlist(lapply(routes$node_ids[routes$catalog_id == boards[1]], degree_split_ids)))
  }
  routes_to <- stats::setNames(lapply(required, planned), required)
  holds_rest <- vapply(required, function(code) all(vapply(setdiff(required, code), function(other)
    !other %in% routes_to[[code]] && all(setdiff(routes_to[[other]], other) %in% routes_to[[code]]), TRUE)), TRUE)
  fits <- required[holds_rest]
  if (length(fits) > 1L) fits <- fits[shared_nodes$kind[match(fits, shared_nodes$node_id)] == "preparation"]
  if (length(fits) != 1L) {
    stop("[degree-compiler-board.R] The reading requires several shared math courses and no one route plans the others' preparation: ",
         paste(required, collapse = ", "))
  }
  fits
}

#' The math routes of a program with no math course of its own
#'
#' Each start's preparation and nothing more: the routes most hand-built
#' boards with no math requirement use (nothing for a student ready for
#' college-level math; MATH 1215 for one starting at intermediate algebra,
#' which every Mathematics and Statistics Gen Ed course needs). The program's
#' own courses or a Gen Ed card meet the area. A tie between patterns stops.
#'
#' @param roadmaps The hand-built boards (`read_degree_roadmaps()`).
#' @return Their `math_routes` rows for one such board.
degree_general_math_routes <- function(roadmaps) {
  shared <- roadmaps$nodes[roadmaps$nodes$catalog_id == "*", ]
  preparation <- shared$node_id[shared$track == "math" & shared$kind == "preparation"]
  routes <- roadmaps$math_routes
  by_board <- split(routes, routes$catalog_id)
  only <- vapply(by_board, function(r) all(unlist(lapply(r$node_ids, degree_split_ids)) %in% preparation), TRUE)
  if (!any(only)) stop("[degree-compiler-board.R] No hand-built board plans its math as preparation only")
  pattern <- vapply(by_board[only], function(r) { r <- r[order(r$start_id), ]; paste(r$start_id, r$node_ids, sep = "=", collapse = ";") }, "")
  counts <- sort(table(pattern), decreasing = TRUE)
  if (length(counts) > 1L && counts[[1]] == counts[[2]]) stop("[degree-compiler-board.R] Hand-built boards split evenly on the preparation-only math routes")
  out <- by_board[[names(pattern)[pattern == names(counts)[1]][1]]]
  rownames(out) <- NULL
  out
}

#' A compiled reading as a validated draft board
#'
#' @param compiled `compile_degree_interpretation()` output.
#' @param courses `degree_packet_course_facts()`.
#' @param program `degree_packet_program_facts()`.
#' @param requisites `degree_course_requisites()`.
#' @param catalog_row One row of `degree_catalogs` columns for the draft (its
#'   `catalog_id`, names, Banner codes, year); `source_url` must be the program page.
#' @param shared The institution's boards (`read_degree_roadmaps()`), read for
#'   its shared rows (`catalog_id` "*"), program math routes and planning defaults.
#' @param evidence The institution's `degree_catalog_evidence`, for the shared routes' citations.
#' @param general_routes The math routes of a program with no math course of its
#'   own (`degree_general_math_routes()`).
#' @param course_conditions `degree_course_conditions()`.
#' @param proposal The reading's `proposal`, for its rules (`degree_reading_rules()`).
#' @param gen_ed_pools `degree_reading_gen_ed_pools()`: the pools that draw no tiles.
#' @return List: `catalog`, `roadmaps` (validated; a course that needs a
#'   choice's option carries a course-count condition on its tiles), `held`
#'   (requisites and conditions among the board's courses neither drawn nor
#'   shown, with why). Every evidence id the draft adds starts "compiled-".
assemble_compiled_degree_board <- function(compiled, courses, program, requisites, catalog_row, shared, evidence, general_routes,
                                           course_conditions, proposal, gen_ed_pools) {
  id <- catalog_row$catalog_id
  if (catalog_row$source_url != program$catalog_url) stop("[degree-compiler-board.R] The draft's source must be its program page")
  degree_hours <- degree_reading_degree_hours(proposal, program)
  year <- catalog_row$catalog_year
  blocks <- program$blocks
  section_of <- function(block) { hit <- Filter(function(b) identical(b$id, block), blocks); if (length(hit)) hit[[1]]$section else "Program requirements" }
  ev <- list()
  cite <- function(eid, type, url, section, quote) {
    eid <- paste0("compiled-", eid)
    ev[[eid]] <<- data.frame(evidence_id = eid, catalog_year = year, source_type = type, source_url = url, section = section,
      quote = quote, retrieved_on = catalog_row$retrieved_on, review_status = "transcribed", note = DEGREE_BOARD_DRAFT_NOTE)
    eid
  }
  plan_evidence <- cite(paste0("total-", id), "program", program$catalog_url, "Degree Hours", program$hours_quote)

  rules <- compiled$rules
  shared_nodes <- shared$nodes[shared$nodes$catalog_id == "*", ]
  shared_codes <- stats::setNames(shared_nodes$node_id, shared_nodes$code)
  required_shared <- intersect(rules$subject_course[rules$role == "course"], names(shared_codes))
  # Math: the routes lead to one required shared math course; any other is the
  # program's own course tile (degree_board_routed_math()).
  routes <- shared$math_routes
  ends <- vapply(routes$node_ids, function(x) utils::tail(c("", degree_split_ids(x)), 1), "")
  required_math <- unname(shared_codes[required_shared][shared_nodes$track[match(shared_codes[required_shared], shared_nodes$node_id)] == "math"])
  routed_math <- degree_board_routed_math(required_math, routes, shared_nodes)
  required_shared <- setdiff(required_shared, names(shared_codes)[shared_codes %in% setdiff(required_math, routed_math)])
  required_math <- routed_math
  course_rules <- rules[rules$role == "course" & !rules$subject_course %in% required_shared, ]
  main_subject <- names(sort(table(sub(" .*", "", course_rules$subject_course)), decreasing = TRUE))[1]
  upper_from <- as.character(degree_board_plan_default(shared$plans, "upper_level_from_semester"))
  senior_from <- as.character(degree_board_plan_default(shared$plans, "senior_level_from_semester"))
  # A tile starts where its band does: the highest undergraduate band (UNM's
  # 400-level) later than the rest of upper-division work.
  level_semester <- function(level, senior = FALSE) if (senior) senior_from else ifelse(level == "upper", upper_from, "1")
  node <- function(node_id, code, title, credits, kind, level, url, row_group, detail, senior = FALSE)
    data.frame(catalog_id = id, node_id = node_id, track = "main", code = code, title = title, credits = as.character(credits),
      semester = level_semester(level, senior), kind = kind, bundle = "0", detail = detail, source_url = url,
      course_level = level, row_group = row_group, requirement_summary = "")
  nodes <- list(); options <- list(); components <- list(); basis <- list(); slot_subjects <- list()
  add_basis <- function(node_id, kind, eid, why) basis[[node_id]] <<- data.frame(catalog_id = id, node_id = node_id, basis = kind, evidence_id = eid, explanation = why)
  rule_evidence <- function(r) cite(paste0("degree-", id, "-", degree_board_id(r$rule_id)), "program", program$catalog_url,
                                    section_of(r$block_id), r$quote)

  for (i in seq_len(nrow(rules))) {
    r <- rules[i, ]
    group <- degree_board_id(if (nzchar(r$parent_id)) r$parent_id else r$rule_id)
    detail <- paste(DEGREE_BOARD_DRAFT_NOTE, r$label)
    if (r$role == "course") {
      if (r$subject_course %in% required_shared) next
      course <- courses[courses$subject_course == r$subject_course, ][1, ]
      nid <- degree_board_id(r$subject_course)
      level <- course_level_from_number(r$subject_course)
      kind <- if (sub(" .*", "", r$subject_course) == main_subject) "major" else "support"
      nodes[[nid]] <- node(nid, r$subject_course, course$title, course$credits_min, kind, level, course$catalog_url, group, detail,
                           course_is_senior_level(r$subject_course))
      components[[nid]] <- data.frame(catalog_id = id, node_id = nid, subject_course = r$subject_course)
      add_basis(nid, "degree", rule_evidence(r), "Degree requirement in the draft reading.")
      next
    }
    # A Gen Ed or remainder pool is covered by the board's Gen Ed and elective cards.
    if (r$role == "slot" && r$rule_id %in% gen_ed_pools$rule_id) next
    eid <- rule_evidence(r)
    if (r$role == "slot") {
      siblings <- rules$subject_course[rules$role == "course" & rules$parent_id == r$parent_id & nzchar(r$parent_id)]
      # The band of the lowest number the reading allows for the pool ("Earned at
      # least 6 credits from 400 - 499"); without one, its group's level: upper
      # when every course the group requires is upper (I64).
      stated <- if (is.na(r$minimum_course_number)) NULL else as.character(r$minimum_course_number)
      level <- if (!is.null(stated)) course_level_from_number(stated) else
        if (length(siblings) && all(course_level_from_number(siblings) == "upper")) "upper" else "lower"
      senior <- !is.null(stated) && course_is_senior_level(stated)
      # Its subject, like its level, is its group's: the one subject every course the group requires shares.
      subject <- unique(sub(" .*", "", siblings))
      credits <- degree_board_split_credits(if (is.na(r$credits)) 3 * r$tiles else r$credits, r$tiles)
      for (k in seq_len(r$tiles)) {
        nid <- paste0(degree_board_id(r$rule_id), "_", k)
        nodes[[nid]] <- node(nid, "Elective", r$label, credits[k], "choice", level, program$catalog_url, group, detail, senior)
        slot_subjects[[nid]] <- list(subject = if (length(subject) == 1L) subject else character(), level = level)
        add_basis(nid, "degree", eid, "Elective credits in the draft reading.")
      }
      next
    }
    # A choice: one tile per course position of its options, repeated for each one chosen.
    opts <- compiled$options[compiled$options$rule_id == r$rule_id, ]
    seqs <- split(opts$subject_course, factor(opts$option_id, unique(opts$option_id)))
    size <- max(lengths(seqs)); copies <- max(1L, r$tiles %/% size)
    # A pool of credits from single courses splits its total over its tiles,
    # within its options' range; a sequence plans each position's smallest course.
    credits <- if (is.na(r$credits) || size > 1L) NULL else degree_board_split_credits(r$credits, copies)
    k <- 0L
    for (copy in seq_len(copies)) for (pos in seq_len(size)) {
      k <- k + 1L
      at <- Filter(function(x) length(x) >= pos, seqs)
      codes <- vapply(at, function(x) x[pos], "")
      facts <- courses[match(codes, courses$subject_course), ]
      nid <- paste0(degree_board_id(r$rule_id), "_", k)
      planned <- if (is.null(credits)) min(facts$credits_min) else min(max(credits[k], min(facts$credits_min)), max(facts$credits_max))
      level <- if (all(course_level_from_number(codes) == "upper")) "upper" else "lower"
      title <- if (size > 1L) paste0(r$label, " (course ", pos, " of ", size, ")") else r$label
      nodes[[nid]] <- node(nid, "Choice", title, planned, "choice", level, program$catalog_url, group, detail,
                           all(course_is_senior_level(codes)))
      options[[nid]] <- data.frame(catalog_id = id, node_id = nid, option_id = degree_board_id(names(at)), minimum = "1",
        subject_course = codes, course_title = facts$title, credits_min = as.character(facts$credits_min),
        credits_max = as.character(facts$credits_max), source_url = facts$catalog_url, evidence_id = eid, requisite_evidence_id = "")
      add_basis(nid, "degree", eid, "Course choice in the draft reading.")
    }
  }

  # Math: the routes to the routed shared math course (above); with none,
  # each start's preparation only, and the area is a Gen Ed card.
  if (length(required_math)) {
    template <- sort(unique(routes$catalog_id[ends == required_math]))
    template <- template[vapply(template, function(t) all(ends[routes$catalog_id == t] == required_math), TRUE)]
    if (!length(template)) stop("[degree-compiler-board.R] No program's math routes end at ", required_math)
    math_routes <- routes[routes$catalog_id == template[1], ]
  } else {
    math_routes <- general_routes
  }
  math_routes$catalog_id <- id

  # Shared tiles this board shows: required ones cite the reading; preparation
  # cites the route's own course evidence; the rest are illustrative.
  roadmaps <- list(nodes = rbind(shared$nodes[shared$nodes$catalog_id == "*", ], do.call(rbind, nodes)),
    math_routes = math_routes, starts = shared$starts)
  shown <- setdiff(degree_roadmap_node_ids(roadmaps, id), names(nodes))
  for (nid in shown) {
    code <- shared_nodes$code[shared_nodes$node_id == nid]
    if (code %in% required_shared) {
      r <- rules[rules$role == "course" & rules$subject_course == code, ][1, ]
      add_basis(nid, "degree", rule_evidence(r), "Degree requirement in the draft reading.")
    } else if (shared_nodes$kind[shared_nodes$node_id == nid] == "preparation") {
      route <- shared$links[shared$links$catalog_id == "*" & shared$links$from == nid, ]
      if (!nrow(route)) stop("[degree-compiler-board.R] Shared preparation course has no route evidence: ", nid)
      add_basis(nid, "prerequisite", route$evidence_id[1], "Preparation added by the selected starting route; not a listed requirement.")
    } else {
      add_basis(nid, "general", plan_evidence, "Illustrative general education course on the shared starting route; the draft reading does not require it.")
    }
  }
  shared_evidence <- evidence[evidence$evidence_id %in% c(shared$links$evidence_id[shared$links$catalog_id == "*"],
                                                          vapply(basis, function(b) b$evidence_id, "")), ]

  empty <- function(spec) as.data.frame(stats::setNames(replicate(length(spec), character(), simplify = FALSE), spec))
  # Arrows between course tiles this board shows.
  # (A board of choices alone has no course tiles of its own.)
  code_to_node <- c(stats::setNames(as.character(names(components)), vapply(components, function(x) x$subject_course, "")),
                    stats::setNames(shown, shared_nodes$code[match(shown, shared_nodes$node_id)]))
  candidates <- requisites[requisites$subject_course %in% names(code_to_node) & requisites$requisite %in% names(code_to_node), ]
  candidates$from <- unname(code_to_node[candidates$requisite]); candidates$to <- unname(code_to_node[candidates$subject_course])
  candidates <- candidates[!(candidates$from %in% shown & candidates$to %in% shown), ]
  mutual <- paste(candidates$from, candidates$to) %in% paste(candidates$to, candidates$from)
  drawn <- candidates[!is.na(candidates$timing) & !mutual, ]
  # A course that needs one of a choice's options: a choice draws no arrow (the
  # option a student takes is not known), so the course waits on the choice's
  # tiles as a course-count condition, a semester after the first of them. One
  # condition per "one of" group (or per requisite outside one), over every
  # choice tile offering a member; a group a drawn arrow already serves needs
  # none. A shared tile takes no condition: its shared route places it.
  own_codes <- vapply(components, function(x) x$subject_course, "")
  option_tiles <- do.call(rbind, c(list(data.frame(node_id = character(), subject_course = character())),
    lapply(options, function(o) o[c("node_id", "subject_course")])))
  from_choice <- requisites[requisites$subject_course %in% names(code_to_node) & requisites$requisite %in% option_tiles$subject_course &
                              !requisites$requisite %in% names(code_to_node), ]
  waiting <- from_choice[!is.na(from_choice$timing) & from_choice$subject_course %in% own_codes, ]
  waiting$key <- paste(waiting$subject_course, ifelse(nzchar(waiting$group), waiting$group, waiting$requisite))
  waiting <- waiting[!waiting$key %in% paste(drawn$subject_course, drawn$group)[nzchar(drawn$group)], ]
  waits <- split(waiting, factor(waiting$key, unique(waiting$key)))
  conditions <- do.call(rbind, c(list(empty(CEDAR_CONFIG_FILE_SPECS$degree_roadmap_conditions)), lapply(seq_along(waits), function(k) {
    w <- waits[[k]]
    target <- unname(code_to_node[w$subject_course[1]])
    cid <- paste0("after-", id, "-", target, "-", k)
    eid <- cite(cid, "course", w$source_url[1], "Prerequisites", paste(unique(w$quote), collapse = " / "))
    data.frame(condition_id = cid, catalog_id = id, node_id = target, kind = "course_count", minimum = "1",
      eligible_node_ids = paste(sort(unique(option_tiles$node_id[option_tiles$subject_course %in% w$requisite])), collapse = "|"),
      label = paste0("Needs ", paste(sort(unique(w$requisite)), collapse = " or "), ", offered in a choice"), evidence_id = eid)
  })))
  # Enrollment conditions on the board's own course tiles. Standing, admission
  # and permission show on their course; a count of a subject's upper-division
  # courses waits on the board's tiles that qualify: courses, choices whose
  # every option is an upper-division course in that subject, and upper-division
  # elective slots of that subject.
  enrol <- course_conditions[course_conditions$subject_course %in% own_codes, ]
  # A condition listed under both a course's prerequisites and its corequisites is one condition.
  enrol <- enrol[is.na(enrol$kind) | !duplicated(enrol[c("subject_course", "kind", "label", "minimum")]), ]
  tile_codes <- c(lapply(components, function(x) x$subject_course), lapply(options, function(o) o$subject_course))
  enrol_held <- list()
  enrol_rows <- lapply(seq_len(nrow(enrol)), function(k) {
    e <- enrol[k, ]
    if (is.na(e$kind)) { enrol_held[[length(enrol_held) + 1L]] <<- e; return(NULL) }
    target <- unname(code_to_node[e$subject_course]); pool <- ""; minimum <- ""
    if (e$kind == "course_count") {
      subjects <- unique(sub(" .*", "", courses$subject_course[tolower(courses$subject_name) == tolower(e$subject_name)]))
      fits <- vapply(tile_codes, function(codes) all(sub(" .*", "", codes) %in% subjects & course_level_from_number(codes) == "upper"), TRUE)
      slots <- vapply(slot_subjects, function(x) length(x$subject) == 1L && x$subject %in% subjects && x$level == "upper", TRUE)
      qualifying <- setdiff(c(names(tile_codes)[fits], names(slot_subjects)[slots]), target)
      if (!length(subjects) || length(qualifying) < e$minimum) {
        e$why <- paste0("counts ", e$minimum, " upper-division ", e$subject_name, " courses; the board shows ", length(qualifying), " that qualify")
        enrol_held[[length(enrol_held) + 1L]] <<- e; return(NULL)
      }
      pool <- paste(qualifying, collapse = "|"); minimum <- format(e$minimum, trim = TRUE)
    }
    cid <- paste0("enrol-", id, "-", target, "-", k)
    eid <- cite(cid, "course", e$source_url, e$section, e$quote)
    data.frame(condition_id = cid, catalog_id = id, node_id = target, kind = e$kind, minimum = minimum,
      eligible_node_ids = pool, label = e$label, evidence_id = eid)
  })
  conditions <- do.call(rbind, c(list(conditions), enrol_rows))
  enrol_held <- dplyr::bind_rows(enrol[0, ], enrol_held)
  held <- dplyr::bind_rows(
    dplyr::mutate(enrol_held[c("subject_course", "quote", "source_url", "why")], requisite = enrol_held$quote),
    dplyr::mutate(from_choice[is.na(from_choice$timing), ], why = "needs a course offered in a choice, in wording that is not a recognised requisite template"),
    dplyr::mutate(from_choice[!is.na(from_choice$timing) & !from_choice$subject_course %in% own_codes, ],
                  why = "a shared course that needs a course offered in a choice; its shared route places it"),
    dplyr::mutate(candidates[is.na(candidates$timing), ], why = "wording is not a recognised requisite template"),
    dplyr::mutate(candidates[!is.na(candidates$timing) & mutual, ], why = "listed each way; the board cannot draw a cycle"))
  links <- do.call(rbind, c(list(shared$links[shared$links$catalog_id == "*", ]), lapply(seq_len(nrow(drawn)), function(i) {
    d <- drawn[i, ]
    eid <- cite(paste0("route-", id, "-", d$from, "-", d$to), "course", d$source_url, "Prerequisites", d$quote)
    data.frame(catalog_id = id, from = d$from, to = d$to, timing = DEGREE_BOARD_TIMING[[d$timing]],
      detail = paste0(DEGREE_BOARD_DRAFT_NOTE, if (d$alternative) " One of several listed prerequisites." else ""),
      source_url = d$source_url, evidence_id = eid)
  })))

  plan <- data.frame(catalog_id = id, degree_credit_target = as.character(degree_hours),
    normal_load = as.character(degree_board_plan_default(shared$plans, "normal_load")),
    max_load = as.character(degree_board_plan_default(shared$plans, "max_load")),
    baseline_semesters = as.character(degree_board_plan_default(shared$plans, "baseline_semesters")),
    evidence_id = plan_evidence, assumption = DEGREE_BOARD_DRAFT_NOTE, upper_level_from_semester = upper_from,
    senior_level_from_semester = senior_from,
    allowance_slot_credits = as.character(degree_board_plan_default(shared$plans, "allowance_slot_credits")),
    gen_ed_source_url = as.character(degree_board_plan_default(shared$plans, "gen_ed_source_url")),
    gen_ed_area_minimums = degree_reading_area_minimums(gen_ed_pools))
  reading <- degree_reading_rules(proposal, courses, id)
  catalog <- validate_degree_catalog(list(
    catalogs = as.data.frame(catalog_row),
    rules = rbind(data.frame(rule_id = paste0(id, "-total"), catalog_id = id, parent_id = "", phase = "degree", area = "completion",
      target_course = "", label = "Minimum degree credits", operator = "credits", minimum = as.character(degree_hours),
      min_grade = "", review_status = "draft", detail = DEGREE_BOARD_DRAFT_NOTE), reading$rules),
    courses = reading$courses,
    evidence = rbind(shared_evidence[CEDAR_CONFIG_FILE_SPECS$degree_catalog_evidence], do.call(rbind, ev))))
  roadmaps <- validate_degree_roadmaps(list(
    nodes = roadmaps$nodes, links = links, starts = shared$starts, math_routes = math_routes,
    conditions = conditions,
    basis = do.call(rbind, basis), plans = plan,
    courses = rbind(shared$courses[shared$courses$catalog_id == "*", ], do.call(rbind, components)),
    options = if (length(options)) do.call(rbind, options) else empty(CEDAR_CONFIG_FILE_SPECS$degree_roadmap_options)), catalog)
  list(catalog = catalog, roadmaps = roadmaps, held = held)
}

# The program's own Gen Ed area minimums, as its plan records them: "I:9|III:8".
degree_reading_area_minimums <- function(gen_ed_pools) {
  named <- gen_ed_pools[nzchar(gen_ed_pools$area), ]
  if (!nrow(named)) return("")
  totals <- tapply(named$credits, factor(named$area, unique(named$area)), sum)
  paste(names(totals), totals, sep = ":", collapse = "|")
}

# A planning default: the value most authored boards use (every board plans 15
# credits a term; most start upper-division work in semester 5). A tie stops.
degree_board_plan_default <- function(plans, column) {
  counts <- sort(table(plans[[column]]), decreasing = TRUE)
  if (!length(counts) || (length(counts) > 1L && counts[[1]] == counts[[2]])) {
    stop("[degree-compiler-board.R] No planning default for ", column, ": authored plans split evenly")
  }
  value <- names(counts)[1]
  if (column == "gen_ed_source_url") value else as.numeric(value)
}

#' Where a draft board and the hand-built board place each course
#'
#' @param draft,board `build_degree_roadmap()` output for the same starting points.
#' @return Tibble: `code`, `draft_semester`, `board_semester` for each course
#'   tile either shows (NA where one does not), ordered by the board.
compare_degree_board_semesters <- function(draft, board) {
  pick <- function(plan) { n <- plan$nodes[plan$nodes$kind != "choice", ]; tibble::tibble(code = n$code, semester = n$semester) }
  out <- dplyr::full_join(dplyr::rename(pick(draft), draft_semester = semester),
                          dplyr::rename(pick(board), board_semester = semester), by = "code")
  out[order(out$board_semester, out$draft_semester, out$code, na.last = TRUE), ]
}

#' A draft board beside the hand-built one, as text
#'
#' @param title Program name. @param math The math starting point both used.
#' @param draft,board `build_degree_roadmap()` output; `board` NULL for a
#'   program with no hand-built board, when the draft is listed on its own.
#' @param held The requisites the draft did not draw.
format_degree_board_comparison <- function(title, math, draft, board, held) {
  show <- function(x) ifelse(is.na(x), "\u2014", as.character(x))
  conditions <- paste0("  Conditions: ", sum(draft$conditions$kind == "course_count"), " course-count (",
    sum(startsWith(draft$conditions$condition_id, "after-")), " wait on a choice), ",
    sum(draft$conditions$kind == "permission"), " standing, admission or permission")
  body <- if (is.null(board)) {
    tiles <- draft$nodes[draft$nodes$kind != "choice", ]
    tiles <- tiles[order(tiles$semester, tiles$code), ]
    c(paste0("  Semesters: ", nrow(draft$terms), " draft; no hand-built board to compare"),
      paste0("  Arrows: ", nrow(draft$links), " draft; ", nrow(held), " held for a reviewer"),
      conditions,
      paste0("  Courses: ", nrow(tiles), "; choices: ", sum(draft$nodes$kind == "choice")),
      paste0("    ", formatC(tiles$code, width = -12), " draft ", show(tiles$semester)))
  } else {
    rows <- compare_degree_board_semesters(draft, board)
    same <- sum(rows$draft_semester == rows$board_semester, na.rm = TRUE)
    both <- sum(!is.na(rows$draft_semester) & !is.na(rows$board_semester))
    c(paste0("  Semesters: ", nrow(draft$terms), " draft, ", nrow(board$terms), " on the board"),
      paste0("  Arrows: ", nrow(draft$links), " draft, ", nrow(board$links), " on the board; ", nrow(held), " held for a reviewer"),
      paste0(conditions, "; ", nrow(board$conditions), " on the board"),
      paste0("  Courses on both: ", both, ", same semester for ", same),
      paste0("    ", formatC(rows$code, width = -12), " draft ", show(rows$draft_semester), " \u00b7 board ", show(rows$board_semester)))
  }
  c(paste0(title, " \u00b7 math start: ", math),
    body,
    if (nrow(held)) {
      # CAMPUS_ROLLUP: catalog course codes and their listed requisites; no
      # enrollment row and no campus is read here.
      grouped <- dplyr::summarize(dplyr::group_by(held, subject_course, why),
                                  needs = paste(sort(unique(requisite)), collapse = " or "), .groups = "drop")
      paste0("  Held: ", grouped$subject_course, " needs ", grouped$needs, " (", grouped$why, ")")
    }) |>
    paste(collapse = "\n")
}
