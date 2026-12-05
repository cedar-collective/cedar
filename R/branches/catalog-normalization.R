# Source-bound AI proposals. Pure document/graph operations, never model calls.

# Partition visible prose without interpreting it. Inline text stays together;
# nested lists retain DOM ancestry and the full section HTML is kept separately.
catalog_normalization_blocks <- function(html, section, record) {
  root <- xml2::xml_find_first(catalog_html_document(html), "//div[@id='cedar-source']")
  rows <- list()
  structural <- "self::div or self::p or self::ul or self::ol or self::li or self::table or self::tr or self::h1 or self::h2 or self::h3 or self::h4 or self::h5 or self::h6"
  visit <- function(node, parent_path = "") {
    buffer <- character(); run <- 0L
    flush <- function() {
      text <- trimws(gsub("[[:space:]\u00a0]+", " ", paste(buffer, collapse = " ")))
      buffer <<- character()
      if (!nzchar(text)) return()
      run <<- run + 1L
      path <- paste0(xml2::xml_path(node), "/text-run[", run, "]")
      entity <- paste(record$kind, record$pid, sep = ":")
      id <- paste0("b-", substr(source_sha256(source_json_bytes(list(entity,
        record$source$sha256, section$source_pointer, path))), 1L, 24L))
      rows[[length(rows) + 1L]] <<- list(id = id, entity_id = entity, title = record$title,
        field = section$field, section = section$label, phase = section$phase, text = text,
        source_pointer = section$source_pointer, dom_path = path, parent_path = parent_path,
        source_sha256 = record$source$sha256, source_url = record$source$url)
    }
    for (child in xml2::xml_contents(node)) {
      if (xml2::xml_type(child) == "text") buffer <- c(buffer, xml2::xml_text(child))
      else if (xml2::xml_type(child) == "element" && !xml2::xml_name(child) %in% c("script", "style")) {
        is_block <- length(xml2::xml_find_all(child, paste0("self::*[", structural, "] | .//*[", structural, "]"))) > 0L
        if (is_block) { flush(); visit(child, xml2::xml_path(node)) }
        else buffer <- c(buffer, catalog_node_text(child))
      }
    }
    flush()
  }
  visit(root)
  rows
}

# Check the shipped JSON schema locally too, including imported external AI
# output. No additional dependency and no trust in the producer's JSON mode.
# Every problem is returned, each with its JSON path.
catalog_json_schema_problems <- function(value, schema, path = "proposal") {
  types <- unlist(schema$type, use.names = FALSE)
  type_ok <- function(type) switch(type,
    object = is.list(value) && !is.null(names(value)),
    array = is.list(value) && is.null(names(value)),
    string = is.character(value) && length(value) == 1L && !is.na(value),
    number = is.numeric(value) && length(value) == 1L && is.finite(value),
    null = is.null(value), FALSE)
  if (!any(vapply(types, type_ok, logical(1)))) return(paste0(path, ": expected ", paste(types, collapse = " or ")))
  problems <- character()
  if (!is.null(schema$enum) && !value %in% unlist(schema$enum)) problems <- c(problems, paste0(path, ": value is outside the allowed vocabulary"))
  if ("object" %in% types && is.list(value) && !is.null(names(value))) {
    if (anyDuplicated(names(value))) return(c(problems, paste0(path, ": duplicate fields")))
    missing <- setdiff(unlist(schema$required), names(value))
    extra <- setdiff(names(value), names(schema$properties))
    if (length(missing) || length(extra)) problems <- c(problems, paste0(path, ": missing/extra fields: ", paste(c(missing, extra), collapse = ", ")))
    for (name in intersect(names(value), names(schema$properties))) {
      problems <- c(problems, catalog_json_schema_problems(value[[name]], schema$properties[[name]], paste0(path, ".", name)))
    }
  }
  if ("array" %in% types && is.list(value) && is.null(names(value))) for (i in seq_along(value)) {
    problems <- c(problems, catalog_json_schema_problems(value[[i]], schema$items, paste0(path, "[", i, "]")))
  }
  problems
}

catalog_normalization_ids <- function(rows, field = "id") vapply(rows, function(x) x[[field]], character(1))

#' Every problem in a proposal: invented references, unsupported evidence, malformed AND/OR graphs
#'
#' Each problem names where it is (a node, a block's coverage, a question) so
#' that one pass lists everything a reading needs fixed. A proposal of the
#' wrong shape gets only its schema problems: nothing else can be read safely.
#'
#' @param proposal A proposal (a reading's `proposal`), parsed.
#' @param request The unit's request: its schema, blocks, entities and registry.
#' @return Character vector, empty when the proposal is valid.
catalog_normalization_problems <- function(proposal, request) {
  problems <- catalog_json_schema_problems(proposal, request$response_schema)
  if (length(problems)) return(problems)
  add <- function(...) problems <<- c(problems, paste0(...))
  nodes <- proposal$nodes; ids <- catalog_normalization_ids(nodes)
  blocks <- request$source_blocks; block_ids <- catalog_normalization_ids(blocks)
  for (id in unique(ids[!grepl("^[A-Za-z0-9_-]+$", ids)])) add("node \"", id, "\": Node IDs must be unique simple identifiers")
  for (id in unique(ids[duplicated(ids)])) add("node ", id, ": Node IDs must be unique simple identifiers (it is used twice)")
  registry <- catalog_normalization_ids(request$reference_registry)
  groups <- c("all", "any", "choose_n", "credits", "grade")
  cites <- function(node, block_id) block_id %in% vapply(node$citations, function(x) x$block_id, character(1))
  for (node in nodes) {
    at <- paste0("node ", node$id, ": ")
    if (!nzchar(trimws(node$label))) add(at, "A node lacks a label")
    if (!node$entity_id %in% unlist(request$target_entities)) add(at, "it targets ", node$entity_id, ", a context-only entity")
    if (nzchar(node$parent_id)) {
      parent <- match(node$parent_id, ids)
      if (is.na(parent)) {
        add(at, "Invalid parent reference: ", node$parent_id, " is not a node")
      } else {
        if (!nodes[[parent]]$kind %in% groups) add(at, "Invalid parent: ", node$parent_id, " is a ", nodes[[parent]]$kind, ", not a group")
        if (nodes[[parent]]$entity_id != node$entity_id || nodes[[parent]]$phase != node$phase) {
          add(at, "Invalid parent, entity or phase boundary: its parent ", node$parent_id, " has another entity or phase")
        }
        # Each node on a cycle reports it once; a node leading into one does not.
        path <- node$id; current <- node$parent_id
        while (nzchar(current) && !is.na(match(current, ids)) && !current %in% path) {
          path <- c(path, current); current <- nodes[[match(current, ids)]]$parent_id
        }
        if (identical(current, node$id)) add(at, "Requirement graph contains a cycle: ", paste(c(path, node$id), collapse = " > "))
      }
    }
    for (bound in c("minimum", "maximum")) if (!is.null(node[[bound]]) && node[[bound]] < 0) add(at, "Bounds cannot be negative (", bound, ")")
    if (!is.null(node$minimum) && !is.null(node$maximum) && node$maximum < node$minimum) add(at, "Maximum is below minimum")
    children <- sum(vapply(nodes, function(x) x$parent_id == node$id, logical(1)))
    if (node$kind %in% c("all", "any", "grade") && children == 0L) add(at, "Logical/grade group has no children")
    if (node$kind == "choose_n" && (is.null(node$minimum) || node$minimum < 1 || node$minimum != floor(node$minimum) ||
        node$minimum > children || node$unit != "courses")) add(at, "Invalid choice count or unit")
    if (node$kind %in% c("credits", "gpa", "course_pool") && (is.null(node$minimum) || node$minimum <= 0 ||
        node$unit != switch(node$kind, credits = "credits", gpa = "gpa", course_pool = "courses"))) add(at, "Missing or invalid minimum/unit")
    if (node$kind == "course_pool" && ((!is.null(node$minimum) && node$minimum != floor(node$minimum)) || !nzchar(node$value))) {
      add(at, "Course pool needs an integer count and explicit qualification")
    }
    refs <- vapply(node$course_refs, identity, character(1))
    bad <- unique(c(refs[duplicated(refs)], refs[!refs %in% registry | !startsWith(refs, "courses:")]))
    if (length(bad)) add(at, "Unknown or duplicate course reference: ", paste(bad, collapse = ", "))
    if (node$kind == "course" && length(refs) != 1L) add(at, "A course node names exactly one course")
    if (nzchar(node$program_ref) && (!node$program_ref %in% registry || !startsWith(node$program_ref, "programs:"))) {
      add(at, "Unknown admission program reference: ", node$program_ref)
    }
    if (node$kind == "program_admission" && !nzchar(node$program_ref)) add(at, "Admission milestone needs a program reference")
    if (node$kind %in% c("class_standing", "permission", "restriction", "unresolved", "information", "gpa") && !nzchar(trimws(node$value))) {
      add(at, "Predicate/scope text is required")
    }
    if (node$kind == "class_standing" && node$comparison == "none") add(at, "Standing needs an explicit comparison")
    if (!length(node$citations)) add(at, "Every node needs source evidence")
    for (citation in node$citations) {
      index <- match(citation$block_id, block_ids)
      wrong <- if (is.na(index)) paste(citation$block_id, "is not a requested block") else
        if (blocks[[index]]$entity_id != node$entity_id) paste(citation$block_id, "belongs to", blocks[[index]]$entity_id) else
        if (!nzchar(trimws(citation$quote))) paste("its quote from", citation$block_id, "is empty") else
        if (!grepl(citation$quote, blocks[[index]]$text, fixed = TRUE)) paste0(citation$block_id, " does not contain \"",
          substr(citation$quote, 1L, 60L), if (nchar(citation$quote) > 60L) "...", "\"")
      if (!is.null(wrong)) add(at, "Citation does not match its requested source block: ", wrong)
    }
  }
  coverage_ids <- catalog_normalization_ids(proposal$coverage, "block_id")
  exactly_once <- "Coverage must account for every requested block exactly once"
  for (id in unique(coverage_ids[duplicated(coverage_ids)])) add("block ", id, ": ", exactly_once, " (it is covered twice)")
  for (id in setdiff(block_ids, coverage_ids)) add("block ", id, ": ", exactly_once, " (it has no coverage)")
  for (id in setdiff(coverage_ids, block_ids)) add("block ", id, ": ", exactly_once, " (it is not a requested block)")
  for (coverage in proposal$coverage) {
    at <- paste0("coverage of block ", coverage$block_id, ": ")
    mapped <- unlist(coverage$node_ids, use.names = FALSE)
    unknown <- unique(c(mapped[duplicated(mapped)], setdiff(mapped, ids)))
    if (length(unknown)) add(at, "Coverage refers to missing/duplicate nodes: ", paste(unknown, collapse = ", "))
    mapped <- unique(intersect(mapped, ids))
    if (coverage$disposition != "information" && !length(mapped)) add(at, "Requirement/unresolved coverage needs nodes")
    if (!nzchar(trimws(coverage$explanation))) add(at, "Every coverage decision needs an explanation")
    listed <- nodes[match(mapped, ids)]
    uncited <- mapped[!vapply(listed, cites, logical(1), coverage$block_id)]
    if (length(uncited)) add(at, "Coverage mapping lacks a matching citation: ", paste(uncited, collapse = ", "), " do not cite it")
    unlisted <- setdiff(ids[vapply(nodes, cites, logical(1), coverage$block_id)], mapped)
    if (length(unlisted)) add(at, "Coverage must list every node citing the passage: add ", paste(unlisted, collapse = ", "))
    required <- mapped[vapply(listed, function(x) x$kind != "information", logical(1))]
    if (coverage$disposition == "information" && length(required)) {
      add(at, "A requirement cannot be classified as information: ", paste(required, collapse = ", "))
    }
  }
  for (i in seq_along(proposal$questions)) {
    question <- proposal$questions[[i]]
    if (!question$block_id %in% block_ids) add("question ", i, ": Question lacks a source block: ", question$block_id, " is not a requested block")
    if (!nzchar(trimws(question$question))) add("question ", i, ": Question lacks text")
  }
  problems
}

#' Stop on a proposal with any problem, listing every one
validate_catalog_normalization <- function(proposal, request) {
  problems <- catalog_normalization_problems(proposal, request)
  if (length(problems)) {
    stop("[catalog-normalization.R] ", if (length(problems) == 1L) problems else
      paste0(length(problems), " problems in the proposal:\n", paste0("  ", problems, collapse = "\n")), call. = FALSE)
  }
  invisible(proposal)
}

catalog_normalization_review_state <- function(proposal) {
  list(proposal = proposal,
    nodes = stats::setNames(as.list(rep("pending", length(proposal$nodes))), catalog_normalization_ids(proposal$nodes)),
    blocks = stats::setNames(as.list(rep("pending", length(proposal$coverage))), catalog_normalization_ids(proposal$coverage, "block_id")),
    notes = list(), approval = "pending", head = "", revision = 0L)
}

validate_catalog_normalization_state <- function(state, request) {
  validate_catalog_normalization(state$proposal, request)
  if (!setequal(names(state$nodes), catalog_normalization_ids(state$proposal$nodes)) ||
      !setequal(names(state$blocks), catalog_normalization_ids(state$proposal$coverage, "block_id")) ||
      any(!unlist(state$nodes) %in% c("pending", "approved", "needs_clarification")) ||
      any(!unlist(state$blocks) %in% c("pending", "confirmed", "needs_clarification"))) stop("[catalog-normalization.R] Invalid review decisions")
  for (node in state$proposal$nodes) if (node$kind == "unresolved" && state$nodes[[node$id]] == "approved") stop("[catalog-normalization.R] An unresolved rule cannot be approved")
  if (!is.null(state$approval) && !state$approval %in% c("pending", "unit")) stop("[catalog-normalization.R] Invalid unit approval")
  if (identical(state$approval, "unit") && nrow(catalog_normalization_issues(state))) stop("[catalog-normalization.R] Approved units cannot contain open review cases")
  invisible(state)
}

#' The open cases of a review: what must be settled before sign-off
#'
#' @return Data frame, one row per case: `type` ("nodes" or "blocks"), `id`
#'   (the node or block), `label`, `reason`, `item` (the case's key within the
#'   reading, which a reading's `triage` names: "rule:<node id>",
#'   "passage:<block id>", "question:<n>" for its n-th question) and
#'   `block_id` (the passage it rests on: a rule's first citation).
catalog_normalization_issues <- function(state) {
  rows <- list()
  add <- function(type, id, label, reason, item, block_id) {
    rows[[length(rows) + 1L]] <<- data.frame(type = type, id = id, label = label, reason = reason, item = item, block_id = block_id)
  }
  for (node in state$proposal$nodes) {
    first <- node$citations[[1]]$block_id
    if (node$kind == "unresolved") add("nodes", node$id, node$label, node$value, paste0("rule:", node$id), first)
    else if (state$nodes[[node$id]] == "needs_clarification") add("nodes", node$id, node$label, state$notes[[paste0("nodes:", node$id)]], paste0("rule:", node$id), first)
  }
  for (block in state$proposal$coverage) {
    represented <- any(vapply(state$proposal$nodes, function(x) x$id %in% unlist(block$node_ids) && x$kind == "unresolved", logical(1)))
    item <- paste0("passage:", block$block_id)
    if (block$disposition == "unresolved" && !represented) add("blocks", block$block_id, "Unresolved source treatment", block$explanation, item, block$block_id)
    else if (state$blocks[[block$block_id]] == "needs_clarification") add("blocks", block$block_id, "Flagged source passage", state$notes[[paste0("blocks:", block$block_id)]], item, block$block_id)
  }
  for (i in seq_along(state$proposal$questions)) {
    question <- state$proposal$questions[[i]]
    add("blocks", question$block_id, "Interpretation question", question$question, paste0("question:", i), question$block_id)
  }
  if (!length(rows)) return(data.frame(type = character(), id = character(), label = character(), reason = character(),
                                       item = character(), block_id = character()))
  do.call(rbind, rows)
}

#' A reading's open items, each with its catalog passage and who can settle it
#'
#' The items are the open cases of the reading as drafted, before anyone
#' reviews it (`catalog_normalization_issues()` on a fresh review state): each
#' unresolved rule, each passage left unresolved with no rule, each question.
#' The reading file's `triage`, beside its `proposal` and outside what staging
#' reads, names who can settle each item and writes it up for a reader new to
#' the catalog (`degree_reading_triage()`). Items that repeat one problem are
#' one issue: each names the item that leads it in `same_as`.
#'
#' @param reading A reading file, parsed (`read_source_json()`).
#' @param packet The prepared packet it was read from: its unit holds the passages.
#' @return Tibble, one row per item: `item`, `kind` ("rule", "passage" or
#'   "question"), `label`, `question`, `block_id`, `section`, `passage` (the
#'   catalog text), `settled_by` (a `CATALOG_QUESTION_SETTLERS` name, or ""
#'   when the triage does not name the item), `issue` (the item that leads
#'   its issue: its own key, or its `same_as`), the lead's write-up
#'   (`headline`, `problem`, `ask`, `why`, `on_map`; "" on an item that
#'   repeats another or that no triage entry names) and `scan_total`.
degree_reading_question_rows <- function(reading, packet) {
  blocks <- degree_reading_unit_blocks(reading, packet)
  open <- catalog_normalization_issues(catalog_normalization_review_state(reading$proposal))
  at <- match(open$block_id, catalog_normalization_ids(blocks))
  if (anyNA(at)) stop("[catalog-normalization.R] ", packet$title, ": an open item cites a passage the packet does not hold")
  triage <- degree_reading_triage(reading$triage, open$item, packet$title)
  hit <- match(open$item, triage$item)
  pick <- function(col) ifelse(is.na(hit), "", triage[[col]][hit])
  tibble::tibble(item = open$item, kind = sub(":.*$", "", open$item), label = open$label, question = open$reason,
    block_id = open$block_id, section = vapply(blocks[at], function(b) b$section, ""),
    passage = vapply(blocks[at], function(b) b$text, ""), settled_by = pick("settled_by"),
    issue = ifelse(nzchar(pick("same_as")), pick("same_as"), open$item),
    headline = pick("headline"), problem = pick("problem"), ask = pick("ask"), why = pick("why"), on_map = pick("on_map"),
    scan_total = !is.na(hit) & triage$scan_total[ifelse(is.na(hit), 1L, hit)] %in% TRUE)
}

# The passages of the unit a reading was read from.
degree_reading_unit_blocks <- function(reading, packet) degree_reading_unit_request(reading, packet)$source_blocks

# The packet's request for the reading's unit: its passages and its records.
degree_reading_unit_request <- function(reading, packet) {
  unit <- Filter(function(u) identical(u$key, reading$unit_key), packet$units)
  if (length(unit) != 1L) stop("[catalog-normalization.R] The packet has no unit ", reading$unit_key, " for ", packet$title)
  unit[[1]]$request
}

#' A reading's triage, checked: who settles each item, and each issue written up
#'
#' Every problem is named at once. An entry names an open item, once, with a
#' `CATALOG_QUESTION_SETTLERS` name and only `CATALOG_TRIAGE_FIELDS`. An entry
#' that leads an issue has a `headline`, an `ask` and a `why`, and, when the
#' catalog must settle it, a `problem` (`CATALOG_PROBLEM_KINDS`); only such an
#' issue may be the catalog scan's degree total (`scan_total`), and at most
#' one per reading. An entry with `same_as` repeats the issue another entry
#' leads, has its settler and carries no write-up of its own.
#'
#' @param triage The reading's `triage` list (NULL when it has none).
#' @param items The reading's open items' keys.
#' @param title The program, for the error.
#' @return Data frame, one row per entry: the `CATALOG_TRIAGE_FIELDS` as text
#'   ("" when absent), `scan_total` logical.
degree_reading_triage <- function(triage, items, title) {
  text_fields <- setdiff(CATALOG_TRIAGE_FIELDS, "scan_total")
  value <- function(t, name) {
    v <- t[[name]]
    if (is.null(v)) "" else if (is.character(v) && length(v) == 1L && !is.na(v)) trimws(v) else NA_character_
  }
  rows <- as.data.frame(lapply(stats::setNames(text_fields, text_fields), function(f) vapply(triage, value, "", f)),
                        stringsAsFactors = FALSE)
  rows$scan_total <- vapply(triage, function(t) isTRUE(t$scan_total), logical(1))
  if (!length(triage)) return(rows)
  problems <- character()
  unknown <- setdiff(unique(unlist(lapply(triage, names))), CATALOG_TRIAGE_FIELDS)
  if (length(unknown)) problems <- c(problems, paste0("unknown triage fields: ", paste(unknown, collapse = ", ")))
  not_text <- text_fields[vapply(text_fields, function(f) anyNA(rows[[f]]), logical(1))]
  if (length(not_text)) problems <- c(problems, paste0("these triage fields must be text: ", paste(not_text, collapse = ", ")))
  flag <- vapply(triage, function(t) is.null(t$scan_total) || isTRUE(t$scan_total) || isFALSE(t$scan_total), logical(1))
  if (!all(flag)) problems <- c(problems, "scan_total must be true or false")
  rows[is.na(rows)] <- ""
  wrong <- unique(c(setdiff(rows$item, items), rows$item[duplicated(rows$item)]))
  if (length(wrong)) problems <- c(problems, paste0("the triage names no open item, or names one twice: ", paste(wrong, collapse = ", ")))
  if (!all(rows$settled_by %in% names(CATALOG_QUESTION_SETTLERS))) {
    problems <- c(problems, paste0("settled_by must be one of ", paste(names(CATALOG_QUESTION_SETTLERS), collapse = ", ")))
  }
  lead <- !nzchar(rows$same_as)
  for (i in which(!lead)) {
    target <- match(rows$same_as[i], rows$item[lead])
    leads <- rows[lead, ]
    if (is.na(target)) problems <- c(problems, paste0(rows$item[i], ": same_as names no entry that leads an issue"))
    else if (rows$settled_by[i] != leads$settled_by[target]) problems <- c(problems, paste0(rows$item[i], ": its settled_by differs from ", rows$same_as[i], "'s"))
    written <- c("headline", "problem", "ask", "why", "on_map")
    if (any(nzchar(unlist(rows[i, written]))) || rows$scan_total[i]) {
      problems <- c(problems, paste0(rows$item[i], ": it repeats ", rows$same_as[i], ", so it carries no write-up of its own"))
    }
  }
  for (i in which(lead)) {
    missing <- c("headline", "ask", "why")[!nzchar(unlist(rows[i, c("headline", "ask", "why")]))]
    if (length(missing)) problems <- c(problems, paste0(rows$item[i], ": needs ", paste(missing, collapse = ", ")))
    catalog <- rows$settled_by[i] == "catalog"
    if (catalog && !rows$problem[i] %in% names(CATALOG_PROBLEM_KINDS)) {
      problems <- c(problems, paste0(rows$item[i], ": problem must be one of ", paste(names(CATALOG_PROBLEM_KINDS), collapse = ", ")))
    }
    if (!catalog && nzchar(rows$problem[i])) problems <- c(problems, paste0(rows$item[i], ": only an issue the catalog settles names a problem"))
    if (!catalog && rows$scan_total[i]) problems <- c(problems, paste0(rows$item[i], ": only an issue the catalog settles can be the scan's total"))
  }
  if (sum(rows$scan_total) > 1L) problems <- c(problems, "only one issue can be the scan's degree total")
  if (length(problems)) stop("[catalog-normalization.R] ", title, ": ", paste(problems, collapse = "; "))
  rows
}

#' The catalog's own words behind each issue in a reading, and where they are
#'
#' What the reader sees under "The catalog says": every quote a rule in the
#' issue cites, then the whole passage of each question or passage in it
#' whose block no quote in the issue already comes from, in the reading's
#' order. Each quote is words a reader finds on the page its `catalog_url`
#' opens:
#' - a concentration's words are on its own address, the program's page with
#'   that concentration open (`#/programs/<program>/<concentration>`), and
#'   its section is named by the concentration ("Earth Science Education ·
#'   Concentration Requirements");
#' - a record field is quoted as the page shows it, under the page's heading
#'   (`catalog_record_field_shown()`); an empty one quotes "", the page having
#'   no such heading.
#'
#' @param reading A reading file, parsed.
#' @param packet The prepared packet it was read from.
#' @param items `degree_reading_question_rows()` for the reading.
#' @return Tibble, one row per quote: `issue`, `block_id`, `section`, `quote`,
#'   `quote_kind` ("passage", or "field" for a record field) and `catalog_url`.
degree_reading_quote_rows <- function(reading, packet, items = degree_reading_question_rows(reading, packet)) {
  empty <- tibble::tibble(issue = character(), block_id = character(), section = character(), quote = character(),
                          quote_kind = character(), catalog_url = character())
  if (!nrow(items)) return(empty)
  request <- degree_reading_unit_request(reading, packet)
  blocks <- request$source_blocks
  nodes <- reading$proposal$nodes
  node_ids <- catalog_normalization_ids(nodes)
  quotes <- do.call(rbind, lapply(seq_len(nrow(items)), function(i) {
    if (items$kind[i] != "rule") {
      return(data.frame(issue = items$issue[i], block_id = items$block_id[i], quote = items$passage[i], whole = TRUE))
    }
    cites <- nodes[[match(sub("^rule:", "", items$item[i]), node_ids)]]$citations
    data.frame(issue = items$issue[i], block_id = vapply(cites, function(x) x$block_id, ""),
               quote = vapply(cites, function(x) x$quote, ""), whole = FALSE)
  }))
  quotes <- quotes[order(match(quotes$issue, unique(items$issue)), quotes$whole, method = "radix"), ]
  cited <- paste(quotes$issue, quotes$block_id)[!quotes$whole]
  quotes <- quotes[!(quotes$whole & paste(quotes$issue, quotes$block_id) %in% cited), ]
  quotes <- quotes[!duplicated(quotes[c("issue", "block_id", "quote")]), ]
  at <- match(quotes$block_id, catalog_normalization_ids(blocks))
  if (anyNA(at)) stop("[catalog-normalization.R] ", packet$title, ": a rule cites a passage the packet does not hold")
  documents <- request$documents
  document_ids <- vapply(documents, function(d) d$id, "")
  own <- paste0("programs:", reading$program_id)
  placed <- lapply(seq_along(at), function(i) {
    block <- blocks[[at[i]]]
    document <- match(block$entity_id, document_ids)
    if (is.na(document)) stop("[catalog-normalization.R] ", packet$title, ": the packet holds no record for ", block$entity_id)
    # The packet links a concentration to its program's page, where it is
    # closed; its own address opens it.
    url <- documents[[document]]$catalog_url
    if (startsWith(block$entity_id, "specializations:")) url <- paste0(url, "/", sub("^specializations:", "", block$entity_id))
    field <- startsWith(block$section, "Record field:")
    shown <- if (field) catalog_record_field_shown(block$field, block$text, packet$title) else
      list(heading = block$section, quote = quotes$quote[i])
    heading <- if (identical(block$entity_id, own)) shown$heading else paste(trimws(block$title), "\u00b7", shown$heading)
    data.frame(issue = quotes$issue[i], block_id = block$id, section = heading, quote = shown$quote,
               quote_kind = if (field) "field" else "passage", catalog_url = url)
  })
  out <- do.call(rbind, placed)
  # Two citations of one record field are one quote of it.
  tibble::as_tibble(out[!duplicated(out[c("issue", "block_id", "quote")]), ])
}

#' A record field as the catalog's page shows it
#'
#' @param field The record field (a passage's `field`).
#' @param text The passage's text: the field's stored value, as JSON.
#' @param program The program, for the error.
#' @return List: `heading` (the page's) and `quote` (the value as the page
#'   prints it; "" for an empty field, which the page does not show).
catalog_record_field_shown <- function(field, text, program) {
  shown <- CATALOG_RECORD_FIELDS[[field]]
  if (is.null(shown)) {
    stop("[catalog-normalization.R] ", program, ": an issue quotes the record field ", field,
         ", and CATALOG_RECORD_FIELDS does not say how the catalog's page shows it")
  }
  value <- jsonlite::fromJSON(text)
  if (!is.character(value) || length(value) != 1L) {
    stop("[catalog-normalization.R] ", program, ": the record field ", field, " holds ", text, ", not one value")
  }
  if (nzchar(value) && !is.null(shown$values)) {
    if (!value %in% names(shown$values)) {
      stop("[catalog-normalization.R] ", program, ": the record field ", field, " stores ", value,
           ", and CATALOG_RECORD_FIELDS does not say what the catalog's page prints for it")
    }
    value <- unname(shown$values[[value]])
  }
  list(heading = shown$heading, quote = value)
}

# The reviewer signs off the complete interpretation once. Mechanical coverage
# validation does not require a separate click for each passage or routine rule.
approve_catalog_normalization <- function(state) {
  if (nrow(catalog_normalization_issues(state))) stop("[catalog-normalization.R] Resolve the open review cases before approving this unit")
  state$nodes <- lapply(state$nodes, function(x) "approved")
  state$blocks <- lapply(state$blocks, function(x) "confirmed")
  state$approval <- "unit"
  state
}

catalog_normalization_approved <- function(state) {
  identical(state$approval, "unit") && length(state$blocks) > 0L && all(unlist(state$blocks) == "confirmed") &&
    all(unlist(state$nodes) == "approved") && !length(state$proposal$questions) &&
    !any(vapply(state$proposal$nodes, function(x) x$kind == "unresolved", logical(1))) &&
    !any(vapply(state$proposal$coverage, function(x) x$disposition == "unresolved", logical(1)))
}

# Edits reset approvals because changing a group can change every descendant's
# meaning. The original AI response and all previous review revisions survive.
edit_catalog_normalization <- function(state, proposal, request) {
  validate_catalog_normalization(proposal, request)
  changed <- catalog_normalization_review_state(proposal)
  changed$head <- state$head; changed$revision <- state$revision
  changed
}

catalog_normalization_node_summary <- function(node, registry) {
  refs <- unlist(node$course_refs, use.names = FALSE)
  titles <- vapply(registry, function(x) paste(x$code, x$title), character(1))
  paste(c(node$kind, if (!is.null(node$minimum)) paste("minimum", node$minimum, node$unit),
    if (!is.null(node$maximum)) paste("maximum", node$maximum, node$unit),
    if (nzchar(node$value)) paste(node$comparison, node$value),
    if (nzchar(node$minimum_grade)) paste("minimum grade", node$minimum_grade),
    if (!is.null(node$minimum_course_number)) paste("courses numbered", node$minimum_course_number, "or above"),
    if (length(refs)) titles[match(refs, catalog_normalization_ids(registry))],
    if (nzchar(node$program_ref)) titles[match(node$program_ref, catalog_normalization_ids(registry))],
    if (node$timing != "not_applicable") node$timing), collapse = " · ")
}

catalog_normalization_decision <- function(state, type, id, decision, note) {
  choices <- if (type == "nodes") c("approved", "needs_clarification") else if (type == "blocks") c("confirmed", "needs_clarification") else character()
  if (!id %in% names(state[[type]]) || !decision %in% choices) stop("[catalog-normalization.R] Invalid review selection or decision")
  if (decision == "needs_clarification" && !nzchar(trimws(note))) stop("[catalog-normalization.R] Explain what needs clarification")
  if (type == "nodes" && decision == "approved") {
    node <- state$proposal$nodes[[match(id, catalog_normalization_ids(state$proposal$nodes))]]
    if (node$kind == "unresolved") stop("[catalog-normalization.R] Edit the unresolved interpretation before approving it")
  }
  state[[type]][[id]] <- decision
  state$notes[[paste(type, id, sep = ":")]] <- note
  state$approval <- "pending"
  state
}

clear_catalog_normalization_flag <- function(state, type, id, note) {
  if (!type %in% c("nodes", "blocks") || !id %in% names(state[[type]]) || !nzchar(trimws(note))) stop("[catalog-normalization.R] Select a flagged item and explain its resolution")
  if (state[[type]][[id]] != "needs_clarification") stop("[catalog-normalization.R] Only reviewer flags can be cleared here; edit an unresolved interpretation to resolve it")
  state[[type]][[id]] <- "pending"
  state$notes[[paste(type, id, sep = ":")]] <- note
  state$approval <- "pending"
  state
}

edit_catalog_normalization_node <- function(state, id, fields, request) {
  proposal <- state$proposal
  index <- match(id, catalog_normalization_ids(proposal$nodes))
  if (is.na(index)) stop("[catalog-normalization.R] Select an available requirement")
  node <- proposal$nodes[[index]]
  for (name in names(fields)) node[name] <- list(fields[[name]])
  proposal$nodes[[index]] <- node
  # A reviewer resolving an unresolved node also resolves its coverage marker
  # when no other unresolved interpretation cites that passage. Keep questions
  # and other unresolved nodes intact; they still block whole-unit sign-off.
  if (state$proposal$nodes[[index]]$kind == "unresolved" && node$kind != "unresolved") {
    proposal$coverage <- lapply(proposal$coverage, function(block) {
      if (block$disposition == "unresolved" && id %in% unlist(block$node_ids)) {
        kinds <- vapply(proposal$nodes[match(unlist(block$node_ids), catalog_normalization_ids(proposal$nodes))], function(x) x$kind, character(1))
        if (!"unresolved" %in% kinds) {
          block$disposition <- if (all(kinds == "information")) "information" else "requirements"
          block$explanation <- paste("Coverage updated with the reviewer's corrected interpretation of", id)
        }
      }
      block
    })
  }
  edit_catalog_normalization(state, proposal, request)
}

catalog_normalization_rule_rows <- function(state, request) {
  nodes <- state$proposal$nodes; ids <- catalog_normalization_ids(nodes)
  if (!length(nodes)) return(data.frame(id = character(), requirement = character(), meaning = character(), status = character()))
  rows <- lapply(nodes, function(node) {
    depth <- 0L; parent <- node$parent_id
    while (nzchar(parent)) { depth <- depth + 1L; parent <- nodes[[match(parent, ids)]]$parent_id }
    list(id = node$id, requirement = paste0(strrep("\u00a0\u00a0", depth), node$label),
      meaning = catalog_normalization_node_summary(node, request$reference_registry),
      status = if (node$kind == "unresolved" || state$nodes[[node$id]] == "needs_clarification") "Needs attention" else if (catalog_normalization_approved(state)) "Reviewed" else "Included in sign-off")
  })
  do.call(rbind, lapply(rows, as.data.frame, stringsAsFactors = FALSE))
}
