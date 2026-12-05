# The degree compiler (R/branches/degree-compiler.R) on the designed Biology
# reading (compiler_biology_proposal) of the demo catalog fixture, against the
# demo Biology board. Step 1 drafts rows; nothing here writes a board file.

test_that("the designed reading is a legal interpretation of the fixture catalog", {
  f <- normalization_fixture(withr::local_tempdir())
  expect_silent(validate_catalog_normalization(compiler_biology_proposal, f$unit$request))
})

test_that("course credits come from each course's own catalog record", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  expect_equal(courses$subject_course, c("BIOL 2110", "BIOL 2110L", "BIOL 200"))
  expect_equal(courses$credits_min, c(3, 1, 4))

  # A course record without credits stops rather than guessing three.
  packet <- f$program$packet
  lab <- which(vapply(packet$units, function(u) identical(u$request$documents[[1]]$id, "courses:course-lab"), TRUE))
  packet$units[[lab]]$request$source_blocks <- Filter(function(b) b$field != "credits", packet$units[[lab]]$request$source_blocks)
  expect_error(degree_packet_course_facts(packet), "BIOL2110L has no 'credits' field")
})

test_that("a choice becomes one tile group with its options; conditions, totals and questions stay off the board", {
  f <- normalization_fixture(withr::local_tempdir())
  compiled <- compile_degree_interpretation(compiler_biology_proposal, degree_packet_course_facts(f$program$packet))

  # One of {Biology I + lab, Combined Biology}: the larger option is two courses.
  expect_equal(compiled$rules$rule_id, "start")
  expect_equal(compiled$rules$role, "choice")
  expect_equal(compiled$rules$tiles, 2L)
  expect_equal(compiled$rules$credits, 4)
  expect_equal(compiled$options$option_id, c("pair", "pair", "combined"))
  expect_equal(compiled$options$subject_course, c("BIOL 2110", "BIOL 2110L", "BIOL 200"))

  # The unresolved node under the choice is a question, never an option.
  expect_equal(compiled$flags$id, "combined-scope")
  expect_equal(compiled$conditions$id, c("admit-upper", "admit-permission"))
  expect_equal(compiled$credit_rules$id, "degree-total")
  expect_equal(compiled$concentrations$entity_id, "specializations:cellular")
  expect_equal(compiled$concentrations$n_rules, 2L)
})

test_that("an unlisted credit pool is elective space inside the major and a credit rule outside it", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  # Change: the major also asks for 7 upper-level elective credits (not in the fixture's text).
  pool <- compiler_biology_proposal$nodes[[match("degree-total", vapply(compiler_biology_proposal$nodes, `[[`, "", "id"))]]
  pool$id <- "electives"; pool$label <- "At least 7 upper-level BIOL elective credits"; pool$minimum <- 7

  inside <- compiler_biology_proposal
  inside$nodes <- c(inside$nodes, list(modifyList(pool, list(parent_id = "major"))))
  slot <- compile_degree_interpretation(inside, courses)$rules
  expect_equal(slot$role[slot$rule_id == "electives"], "slot")
  expect_equal(slot$tiles[slot$rule_id == "electives"], 2L)  # 7 credits: two 3-credit courses, rounded
  expect_equal(slot$credits[slot$rule_id == "electives"], 7)

  outside <- compiler_biology_proposal
  outside$nodes <- c(outside$nodes, list(pool))
  compiled <- compile_degree_interpretation(outside, courses)
  expect_false("electives" %in% compiled$rules$rule_id)
  expect_equal(compiled$credit_rules$id, c("degree-total", "electives"))
})

test_that("a reading's Gen Ed and remainder pools draw no tiles, and its area pools are the plan's area minimums (I97)", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  program <- degree_packet_program_facts(f$program$packet)
  # Change: the major also lists 4 and then 3 more Gen Ed science credits, 9
  # credits of remaining University requirements, 6 elective credits and a
  # count of two science courses, each an unlisted pool.
  total <- compiler_biology_proposal$nodes[[match("degree-total", vapply(compiler_biology_proposal$nodes, `[[`, "", "id"))]]
  pool <- function(id, minimum, label, ...) modifyList(total, list(id = id, parent_id = "major", minimum = minimum, label = label, ...))
  reading <- compiler_biology_proposal
  reading$nodes <- c(reading$nodes, list(
    pool("science", 4, "Physical and Natural Sciences: 4 credit hours from the General Education list"),
    pool("science-more", 3, "3 more credits of science from the General Education list"),
    pool("remaining", 9, "Additional coursework to meet remaining University requirements"),
    pool("electives", 6, "At least 6 elective credits"),
    pool("science-courses", 2, "Two science courses", kind = "course_pool", unit = "courses")))
  reading$gen_ed_pools <- list(list(rule = "science", area = "C"), list(rule = "science-more", area = "C"),
                               list(rule = "remaining", area = ""))
  compiled <- compile_degree_interpretation(reading, courses)
  pools <- degree_reading_gen_ed_pools(reading, compiled, c("A", "B", "C"))
  expect_equal(pools$credits, c(4, 3, 9))
  draft <- assemble_compiled_degree_board(compiled, courses, program, degree_course_requisites(nodes, courses),
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    degree_course_conditions(nodes, courses), reading, pools)
  own <- draft$roadmaps$nodes$node_id[draft$roadmaps$nodes$catalog_id == "demo-biology-draft"]
  expect_false(any(grepl("^(science|science_more|remaining)_[0-9]", own)))
  expect_equal(sum(startsWith(own, "electives_")), 2L)
  # Two pools in one area add up; the remainder is open space, not a minimum.
  expect_equal(draft$roadmaps$plans$gen_ed_area_minimums, "C:7")
  # A reading with none names no minimums.
  none <- assemble_compiled_degree_board(compiled, courses, program, degree_course_requisites(nodes, courses),
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    degree_course_conditions(nodes, courses), reading, compiler_no_gen_ed_pools)
  expect_equal(none$roadmaps$plans$gen_ed_area_minimums, "")
  expect_true(any(startsWith(none$roadmaps$nodes$node_id, "remaining_")))

  named <- function(...) { r <- reading; r$gen_ed_pools <- list(...); r }
  # A board with no shared-rules profile would get no Gen Ed cards for them.
  expect_error(degree_reading_gen_ed_pools(reading, compiled, NULL), "no profile")
  expect_error(degree_reading_gen_ed_pools(named(list(rule = "bio1", area = "C")), compiled, c("A", "B", "C")), "no unlisted pool.*bio1")
  expect_error(degree_reading_gen_ed_pools(named(list(rule = "science", area = "C"), list(rule = "science", area = "B")),
                                           compiled, c("A", "B", "C")), "twice: science")
  expect_error(degree_reading_gen_ed_pools(named(list(rule = "science", area = "Z")), compiled, c("A", "B", "C")), "not one of A, B, C: Z")
  expect_error(degree_reading_gen_ed_pools(named(list(rule = "science-courses", area = "C")), compiled, c("A", "B", "C")),
               "states no credits: science-courses")
  expect_equal(nrow(degree_reading_gen_ed_pools(compiler_biology_proposal, compiled, NULL)), 0L)
})

test_that("a program with no math course of its own takes each start's preparation, as hand-built boards plan it (I97)", {
  expect_equal(degree_general_math_routes(test_degree_roadmaps), compiler_general_math_routes, ignore_attr = TRUE)
  # Change: History plans MATH 1350 from the algebra start, so no hand-built board plans preparation only.
  r <- test_degree_roadmaps
  r$math_routes$node_ids[r$math_routes$catalog_id == "demo-history-ba-2026" & r$math_routes$start_id == "algebra"] <- "math1350"
  expect_error(degree_general_math_routes(r), "No hand-built board")
  # Change: a second board plans nothing from the intermediate start either, so two patterns tie.
  r <- test_degree_roadmaps
  other <- r$math_routes[r$math_routes$catalog_id == "demo-history-ba-2026", ]
  other$catalog_id <- "demo-other"; other$node_ids <- ""
  r$math_routes <- rbind(r$math_routes, other)
  expect_error(degree_general_math_routes(r), "split evenly")
})

test_that("a reading that requires several shared math courses gets the routes to one, and the others as its own courses (I115)", {
  shared <- test_degree_roadmaps$nodes[test_degree_roadmaps$nodes$catalog_id == "*", ]
  # Change: two more boards, planned like History's but toward College Algebra
  # and toward Statistics, each from Intermediate Algebra at that start.
  history <- test_degree_roadmaps$math_routes[test_degree_roadmaps$math_routes$catalog_id == "demo-history-ba-2026", ]
  toward <- function(board, end) transform(history, catalog_id = board,
    node_ids = ifelse(start_id == "intermediate", paste0("math1215|", end), end))
  routes <- rbind(test_degree_roadmaps$math_routes, toward("demo-algebra", "math1220"), toward("demo-statistics", "math1350"))
  # Statistics needs only what College Algebra's routes plan: College Algebra leads, in either order.
  expect_equal(degree_board_routed_math(c("math1220", "math1350"), routes, shared), "math1220")
  expect_equal(degree_board_routed_math(c("math1350", "math1220"), routes, shared), "math1220")
  expect_equal(degree_board_routed_math("math1350", routes, shared), "math1350")
  expect_equal(degree_board_routed_math(character(), routes, shared), character())
  # College Algebra lies on Calculus I's routes, and Calculus I needs Pre-Calculus: neither can be the other's tile.
  expect_error(degree_board_routed_math(c("math1220", "calc1"), routes, shared), "no one route plans the others' preparation")

  # The board: the routes end at College Algebra, Statistics is a course tile of its own.
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  compiled <- compile_degree_interpretation(compiler_biology_proposal, courses)
  # Change: the reading also requires College Algebra and Introduction to Statistics, which the packet carries.
  math <- shared[shared$node_id %in% c("math1220", "math1350"), ]
  courses <- dplyr::bind_rows(courses, tibble::tibble(course_ref = paste0("courses:", math$node_id), subject_course = math$code,
    title = math$title, credits_min = 3, credits_max = 3, catalog_url = math$source_url, subject_name = "Mathematics"))
  compiled$rules <- dplyr::bind_rows(compiled$rules, tibble::tibble(rule_id = c("algebra", "statistics"), parent_id = "major",
    role = "course", subject_course = math$code, label = math$title, tiles = 1L, credits = 3, block_id = "", quote = math$title))
  board <- test_degree_roadmaps
  board$math_routes <- routes
  draft <- assemble_compiled_degree_board(compiled, courses, degree_packet_program_facts(f$program$packet),
    degree_course_requisites(nodes, courses), compiler_biology_catalog_row, board, test_degree_catalog$evidence,
    compiler_general_math_routes, degree_course_conditions(nodes, courses), compiler_biology_proposal, compiler_no_gen_ed_pools)
  r <- draft$roadmaps
  expect_equal(r$math_routes$node_ids, toward("demo-biology-draft", "math1220")$node_ids)
  own <- r$nodes[r$nodes$catalog_id == "demo-biology-draft", ]
  expect_equal(own$code[own$code %in% math$code], "MATH 1350")
  expect_equal(r$basis$basis[r$basis$catalog_id == "demo-biology-draft" & r$basis$node_id == "math1220"], "degree")
  plan <- build_degree_roadmap(draft$catalog, r, "demo-biology-draft", "intermediate", "composition")
  expect_equal(sort(plan$nodes$code[plan$nodes$code %in% c("MATH 1215", "MATH 1220", "MATH 1350")]), c("MATH 1215", "MATH 1220", "MATH 1350"))
})

test_that("an elective slot takes the band of the lowest number its reading allows, else its group's level (I64)", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  program <- degree_packet_program_facts(f$program$packet)
  # Change: the major also asks for 6 elective credits at the 400 level; its
  # group requires only lower-division courses.
  pool <- compiler_biology_proposal$nodes[[match("degree-total", vapply(compiler_biology_proposal$nodes, `[[`, "", "id"))]]
  pool <- modifyList(pool, list(id = "electives", parent_id = "major", minimum = 6,
                                label = "At least 6 elective credits at the 400-499 level"))
  board_level <- function(pool) {
    reading <- compiler_biology_proposal
    reading$nodes <- c(reading$nodes, list(pool))
    compiled <- compile_degree_interpretation(reading, courses)
    draft <- assemble_compiled_degree_board(compiled, courses, program, degree_course_requisites(nodes, courses),
      compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
      degree_course_conditions(nodes, courses), reading, compiler_no_gen_ed_pools)
    own <- draft$roadmaps$nodes[startsWith(draft$roadmaps$nodes$node_id, "electives_"), ]
    list(level = unique(own$course_level), semester = unique(own$semester),
         rule = compiled$rules$minimum_course_number[compiled$rules$rule_id == "electives"])
  }
  plan <- function(column) as.character(degree_board_plan_default(test_degree_roadmaps$plans, column))
  # 400 is the highest undergraduate band: upper, and planned from the senior semester.
  senior <- board_level(modifyList(pool, list(minimum_course_number = 400)))
  expect_equal(senior$rule, 400)
  expect_equal(senior$level, "upper")
  expect_equal(senior$semester, plan("senior_level_from_semester"))
  # 300 is upper division, planned from the upper-level semester.
  upper <- board_level(modifyList(pool, list(minimum_course_number = 300)))
  expect_equal(upper$level, "upper")
  expect_equal(upper$semester, plan("upper_level_from_semester"))
  expect_false(identical(upper$semester, senior$semester))
  # With no stated number the label is never read: the group's lower courses decide.
  unstated <- board_level(pool)
  expect_true(is.na(unstated$rule))
  expect_equal(unstated$level, "lower")
  expect_equal(unstated$semester, "1")
  # A number that is not an undergraduate course number stops.
  expect_error(board_level(modifyList(pool, list(minimum_course_number = 500))), "not an undergraduate course number")
})

test_that("a choice with an option that names no course is elective space for its smallest option (I98)", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  # Change: the opening choice also offers "at least 2 credits of approved
  # coursework", with no course listed (not in the fixture's text).
  pool <- compiler_biology_proposal$nodes[[match("degree-total", vapply(compiler_biology_proposal$nodes, `[[`, "", "id"))]]
  reading <- compiler_biology_proposal
  reading$nodes <- c(reading$nodes, list(modifyList(pool, list(id = "approved", parent_id = "start", minimum = 2,
    label = "At least 2 credits of approved coursework"))))
  compiled <- compile_degree_interpretation(reading, courses)
  start <- compiled$rules[compiled$rules$rule_id == "start", ]
  expect_equal(start$role, "slot")
  # The pair is 4 credits, Combined Biology 4, the pool 2: one of the smallest.
  expect_equal(start$credits, 2)
  expect_equal(start$tiles, 1L)
  expect_equal(nrow(compiled$options), 0L)  # the fixture's only choice is now elective space
  # The pool is the choice's option, not a credit rule of its own.
  expect_equal(compiled$credit_rules$id, "degree-total")
})

test_that("a choice between whole programs at the top of a reading draws the first; the others leave the board (I114)", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  ids <- vapply(compiler_biology_proposal$nodes, `[[`, "", "id")
  rule <- function(id) compiler_biology_proposal$nodes[[match(id, ids)]]
  # Change: the catalog offers the major as Track I, or Track II for students
  # who arrive with Biology I done: Combined Biology and 6 credits of approved
  # coursework (not in the fixture's text).
  tracks <- modifyList(rule("start"), list(id = "tracks", parent_id = "", label = "Track I or Track II"))
  track_two <- modifyList(rule("major"), list(id = "track-two", parent_id = "tracks", label = "Track II, for students with Biology I"))
  two_course <- modifyList(rule("combined"), list(id = "two-combined", parent_id = "track-two"))
  two_credits <- modifyList(rule("degree-total"), list(id = "two-approved", parent_id = "track-two", minimum = 6,
                                                       label = "At least 6 credits of approved coursework"))
  reading <- compiler_biology_proposal
  reading$nodes[[match("major", ids)]]$parent_id <- "tracks"
  reading$nodes <- c(reading$nodes, list(tracks, track_two, two_course, two_credits))
  compiled <- compile_degree_interpretation(reading, courses)

  # The board is Track I, as the fixture's own major compiles alone.
  alone <- compile_degree_interpretation(compiler_biology_proposal, courses)
  expect_equal(compiled$rules, alone$rules)
  expect_equal(compiled$options, alone$options)
  expect_equal(compiled$tracks$rule_id, "tracks")
  expect_equal(compiled$tracks$drawn, "major")
  expect_equal(compiled$tracks$others, "Track II, for students with Biology I")
  # Track II's pool is no credit rule of the board's.
  expect_equal(compiled$credit_rules$id, "degree-total")
  expect_equal(nrow(alone$tracks), 0L)

  # Below the top of the reading the same choice is one choice, every course on its tiles.
  nested <- reading
  nested$nodes <- c(nested$nodes, list(modifyList(rule("major"), list(id = "degree", parent_id = ""))))
  nested$nodes[[match("tracks", vapply(nested$nodes, `[[`, "", "id"))]]$parent_id <- "degree"
  inside <- compile_degree_interpretation(nested, courses)
  expect_equal(nrow(inside$tracks), 0L)
  expect_equal(inside$rules$role[inside$rules$rule_id == "tracks"], "choice")
  expect_setequal(inside$options$option_id[inside$options$rule_id == "tracks"], c("major", "track-two"))
})

test_that("the board plans to the reading's degree total, which a bare number in the record must match (I99)", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  program <- degree_packet_program_facts(f$program$packet)
  expect_equal(degree_reading_degree_hours(compiler_biology_proposal, program), 120)
  # Change: the record writes its hours in words, and the reading reads 128.
  ids <- vapply(compiler_biology_proposal$nodes, `[[`, "", "id")
  reading <- compiler_biology_proposal
  reading$nodes[[match("degree-total", ids)]]$minimum <- 128
  worded <- modifyList(program, list(hours_quote = "\"A minimum of 128 hours\""))
  expect_equal(degree_reading_degree_hours(reading, worded), 128)
  draft <- assemble_compiled_degree_board(compile_degree_interpretation(reading, courses), courses, worded,
    degree_course_requisites(nodes, courses), compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence,
    compiler_general_math_routes, degree_course_conditions(nodes, courses), reading, compiler_no_gen_ed_pools)
  expect_equal(draft$roadmaps$plans$degree_credit_target, "128")
  # A bare number the reading contradicts stops; so does a reading with no credit rule on the field.
  expect_error(degree_reading_degree_hours(reading, program), "disagree with the record's Degree Hours, 120")
  none <- compiler_biology_proposal
  none$nodes <- none$nodes[ids != "degree-total"]
  expect_error(degree_reading_degree_hours(none, program), "one top-level credit rule citing the Degree Hours field")
})

test_that("a credit group whose listed courses add up to its minimum requires each of them", {
  f <- normalization_fixture(withr::local_tempdir())
  # Change: the pair is "4 credits" rather than "all of", outside any choice.
  reading <- compiler_biology_proposal
  ids <- vapply(reading$nodes, `[[`, "", "id")
  reading$nodes[[match("pair", ids)]] <- modifyList(reading$nodes[[match("pair", ids)]],
    list(parent_id = "major", kind = "credits", minimum = 4, unit = "credits"))
  rules <- compile_degree_interpretation(reading, degree_packet_course_facts(f$program$packet))$rules
  expect_equal(rules$subject_course[rules$role == "course"], c("BIOL 2110", "BIOL 2110L"))
})

test_that("a course the packet does not carry stops the compiler", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  expect_error(compile_degree_interpretation(compiler_biology_proposal, courses[courses$course_ref != "courses:course-two", ]),
               "Courses missing from the packet: courses:course-two")
})

test_that("the comparison reads the board's own course lists and the shared routes", {
  f <- normalization_fixture(withr::local_tempdir())
  compiled <- compile_degree_interpretation(compiler_biology_proposal, degree_packet_course_facts(f$program$packet))
  # Change: the board's first biology tile is Combined Biology, and the reading
  # also requires Calculus I, which reaches the board on the shared math route.
  roadmaps <- test_degree_roadmaps
  roadmaps$courses$subject_course[roadmaps$courses$catalog_id == BIOLOGY & roadmaps$courses$node_id == "bio1"] <- "BIOL 200"
  compiled$rules <- dplyr::bind_rows(compiled$rules, tibble::tibble(rule_id = "calc", parent_id = "major", role = "course",
    subject_course = "MATH 1512", label = "Calculus I", tiles = 1L, credits = 4, block_id = "", quote = "Calculus I"))
  cmp <- compare_compiled_degree(compiled, roadmaps, BIOLOGY)

  expect_equal(cmp$choices$on_board, "BIOL 200")
  expect_equal(cmp$required_on_shared_routes, "MATH 1512")
  expect_length(cmp$required_not_on_board, 0L)
  # A lecture + lab tile is two courses on the board.
  expect_true(all(c("CHEM 1215", "CHEM 1215L") %in% cmp$board_not_compiled))
  expect_false("BIOL 200" %in% cmp$board_not_compiled)
  expect_equal(cmp$tiles, c(compiled = 3L, board = 12L))
  expect_equal(cmp$slot_credits, c(compiled = 0, board = 3))
  expect_error(compare_compiled_degree(compiled, roadmaps, "no-such-board"), "No hand-built board")
})

test_that("the text preview reads as a reviewer's checklist", {
  testthat::local_edition(3)
  f <- normalization_fixture(withr::local_tempdir())
  compiled <- compile_degree_interpretation(compiler_biology_proposal, degree_packet_course_facts(f$program$packet))
  expect_snapshot(cat(format_compiled_degree_preview("Biology B.S.", compiled,
                                                     compare_compiled_degree(compiled, test_degree_roadmaps, BIOLOGY))))
})

# ── Step 2: the draft board ──────────────────────────────────────────────────

test_that("each course's requisites carry the catalog template's timing, or none", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  req <- degree_course_requisites(nodes, courses)
  expect_equal(paste(req$subject_course, req$requisite), c("BIOL 2110 BIOL 200", "BIOL 2110L BIOL 2110", "BIOL 200 BIOL 2110"))
  # "Earned a minimum grade of C in each" is before; "Complete before enrolling:"
  # and a bare "Complete the following:" say nothing about timing.
  expect_equal(req$timing, c(NA, "prior", NA))
  expect_error(degree_course_requisites(nodes[setdiff(names(nodes), "timing")], courses), "predates extractor 1.4.0")
})

test_that("a draft board validates, places its tiles and draws only timed arrows", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  compiled <- compile_degree_interpretation(compiler_biology_proposal, courses)
  program <- degree_packet_program_facts(f$program$packet)
  draft <- assemble_compiled_degree_board(compiled, courses, program, degree_course_requisites(nodes, courses),
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    degree_course_conditions(nodes, courses), compiler_biology_proposal, compiler_no_gen_ed_pools)

  # The choice of the lab pair or Combined Biology is two tiles: first and second course.
  own <- draft$roadmaps$nodes[draft$roadmaps$nodes$catalog_id == "demo-biology-draft", ]
  expect_equal(own$node_id, c("start_1", "start_2"))
  expect_equal(own$kind, c("choice", "choice"))
  opts <- draft$roadmaps$options
  expect_equal(opts$subject_course[opts$node_id == "start_1"], c("BIOL 2110", "BIOL 200"))
  expect_equal(opts$subject_course[opts$node_id == "start_2"], "BIOL 2110L")
  expect_equal(draft$roadmaps$plans$degree_credit_target, "120")
  # The designed reading names no math course: preparation only (I97).
  expect_equal(draft$roadmaps$math_routes$node_ids[draft$roadmaps$math_routes$start_id == "intermediate"], "math1215")
  # No arrow can start from a choice, and the choices' courses need only each other.
  expect_equal(nrow(draft$roadmaps$links[draft$roadmaps$links$catalog_id == "demo-biology-draft", ]), 0L)

  plan <- build_degree_roadmap(draft$catalog, draft$roadmaps, "demo-biology-draft", "calculus", "composition")
  expect_true(all(plan$nodes$semester[plan$nodes$node_id %in% c("start_1", "start_2")] >= 1L))
  expect_equal(plan$degree_credits, 120)
})

test_that("required courses get arrows timed by their templates; untimed wording is held", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  # Change: no enrollment conditions; this test is about arrows and waits.
  no_conditions <- degree_course_conditions(nodes, courses)[0, ]
  compiled <- compile_degree_interpretation(compiler_biology_proposal, courses)
  # Change: the reading requires all three courses instead of offering a choice.
  compiled$rules <- tibble::tibble(rule_id = c("r1", "r2", "r3"), parent_id = "major", role = "course",
    subject_course = c("BIOL 2110", "BIOL 2110L", "BIOL 200"), label = "Required", tiles = 1L, credits = c(3, 1, 4),
    block_id = "b-7dcbcb97cd7ee63e0e5368a9", quote = "Complete all of the following")
  compiled$options <- compiled$options[0, ]
  draft <- assemble_compiled_degree_board(compiled, courses, degree_packet_program_facts(f$program$packet),
    degree_course_requisites(nodes, courses), compiler_biology_catalog_row, test_degree_roadmaps,
    test_degree_catalog$evidence, compiler_general_math_routes,
    no_conditions, compiler_biology_proposal, compiler_no_gen_ed_pools)

  links <- draft$roadmaps$links[draft$roadmaps$links$catalog_id == "demo-biology-draft", ]
  expect_equal(paste(links$from, links$to, links$timing), "biol_2110 biol_2110l before")
  expect_equal(draft$catalog$evidence$source_url[draft$catalog$evidence$evidence_id == links$evidence_id],
               courses$catalog_url[courses$subject_course == "BIOL 2110L"])
  expect_equal(paste(draft$held$requisite, draft$held$subject_course), c("BIOL 200 BIOL 2110", "BIOL 2110 BIOL 200"))
  expect_true(all(draft$held$why == "wording is not a recognised requisite template"))

  plan <- build_degree_roadmap(draft$catalog, draft$roadmaps, "demo-biology-draft", "calculus", "composition")
  at <- function(code) plan$nodes$semester[plan$nodes$code == code]
  expect_gt(at("BIOL 2110L"), at("BIOL 2110"))

  # Change: every requisite is timed. BIOL 2110 and BIOL 200 then list each
  # other; that pair is held (a cycle), and only the lab's arrow is drawn.
  timed <- degree_course_requisites(nodes, courses); timed$timing <- "prior"
  cycle <- assemble_compiled_degree_board(compiled, courses, degree_packet_program_facts(f$program$packet), timed,
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    no_conditions, compiler_biology_proposal, compiler_no_gen_ed_pools)
  expect_equal(nrow(cycle$roadmaps$links[cycle$roadmaps$links$catalog_id == "demo-biology-draft", ]), 1L)
  expect_true(all(cycle$held$why == "listed each way; the board cannot draw a cycle"))
  expect_equal(nrow(cycle$held), 2L)

  # Change: the lab's requisite allows the same term; the arrow says so.
  same <- degree_course_requisites(nodes, courses); same$timing[same$subject_course == "BIOL 2110L"] <- "prior_or_concurrent"
  same <- assemble_compiled_degree_board(compiled, courses, degree_packet_program_facts(f$program$packet), same,
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    no_conditions, compiler_biology_proposal, compiler_no_gen_ed_pools)
  expect_equal(same$roadmaps$links$timing[same$roadmaps$links$catalog_id == "demo-biology-draft"], "before_or_same")
})

test_that("a course that needs a choice's option waits on the choice as a condition, never an arrow", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  # Change: no enrollment conditions; this test is about arrows and waits.
  no_conditions <- degree_course_conditions(nodes, courses)[0, ]
  compiled <- compile_degree_interpretation(compiler_biology_proposal, courses)
  # Change: the lab is required on its own, and the choice is Biology I or
  # Combined Biology. The lab needs Biology I ("Earned ...": before).
  compiled$rules <- tibble::tibble(rule_id = c("lab", "start"), parent_id = "major", role = c("course", "choice"),
    subject_course = c("BIOL 2110L", NA), label = c("BIOL2110L - Biology I Lab (1)", "Biology I or Combined Biology"),
    tiles = 1L, credits = c(1, NA), block_id = c("b-9e466020241662f635910b1d", "b-d393fa921001d2c885dde016"),
    quote = c("BIOL2110L - Biology I Lab (1)", "Complete at least 1 of the following"))
  compiled$options <- tibble::tibble(rule_id = "start", option_id = c("bio1", "combined"), subject_course = c("BIOL 2110", "BIOL 200"))
  requisites <- degree_course_requisites(nodes, courses)
  draft <- assemble_compiled_degree_board(compiled, courses, degree_packet_program_facts(f$program$packet), requisites,
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    no_conditions, compiler_biology_proposal, compiler_no_gen_ed_pools)

  cond <- draft$roadmaps$conditions
  expect_equal(paste(cond$node_id, cond$kind, cond$eligible_node_ids, cond$minimum), "biol_2110l course_count start_1 1")
  expect_equal(draft$catalog$evidence$source_url[draft$catalog$evidence$evidence_id == cond$evidence_id],
               courses$catalog_url[courses$subject_course == "BIOL 2110L"])
  expect_equal(nrow(draft$roadmaps$links[draft$roadmaps$links$catalog_id == "demo-biology-draft", ]), 0L)
  expect_equal(nrow(draft$held), 0L)
  plan <- build_degree_roadmap(draft$catalog, draft$roadmaps, "demo-biology-draft", "calculus", "composition")
  at <- function(id) plan$nodes$semester[plan$nodes$node_id == id]
  expect_gt(at("biol_2110l"), at("start_1"))

  # Change: the lab's requisite is in wording no template matches; it is held, not a condition.
  untimed <- requisites; untimed$timing[untimed$subject_course == "BIOL 2110L"] <- NA
  held <- assemble_compiled_degree_board(compiled, courses, degree_packet_program_facts(f$program$packet), untimed,
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    no_conditions, compiler_biology_proposal, compiler_no_gen_ed_pools)
  expect_equal(nrow(held$roadmaps$conditions), 0L)
  expect_equal(paste(held$held$requisite, held$held$subject_course), "BIOL 2110 BIOL 2110L")

  # Change: Biology I and Combined Biology are two separate choices, and the lab
  # needs one of them. One condition waits on either choice, not one on each.
  two <- compiled
  two$rules <- rbind(compiled$rules, transform(compiled$rules[2, ], rule_id = "alt", label = "Combined Biology"))
  two$options <- tibble::tibble(rule_id = c("start", "alt"), option_id = c("bio1", "combined"), subject_course = c("BIOL 2110", "BIOL 200"))
  either <- requisites[requisites$subject_course == "BIOL 2110L", ]
  either <- rbind(either, transform(either, requisite = "BIOL 200")); either$group <- "lab-one-of"; either$alternative <- TRUE
  grouped <- assemble_compiled_degree_board(two, courses, degree_packet_program_facts(f$program$packet), either,
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    no_conditions, compiler_biology_proposal, compiler_no_gen_ed_pools)
  expect_equal(paste(grouped$roadmaps$conditions$node_id, grouped$roadmaps$conditions$eligible_node_ids), "biol_2110l alt_1|start_1")

  # Change: Biology I is required; only Combined Biology is a choice. The drawn
  # arrow from Biology I already serves the "one of", so no condition is added.
  served <- two
  served$rules <- rbind(compiled$rules[1, ], transform(compiled$rules[1, ], rule_id = "bio1", subject_course = "BIOL 2110",
    label = "BIOL2110 - Biology I (3)", credits = 3, block_id = "b-f22d0c38b4ae90977f7c5b99", quote = "BIOL2110 - Biology I (3)"),
    transform(compiled$rules[2, ], rule_id = "alt", label = "Combined Biology"))
  served$options <- served$options[served$options$rule_id == "alt", ]
  arrow <- assemble_compiled_degree_board(served, courses, degree_packet_program_facts(f$program$packet), either,
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    no_conditions, compiler_biology_proposal, compiler_no_gen_ed_pools)
  expect_equal(nrow(arrow$roadmaps$conditions), 0L)
  expect_equal(paste(arrow$roadmaps$links$from, arrow$roadmaps$links$to)[arrow$roadmaps$links$catalog_id == "demo-biology-draft"], "biol_2110 biol_2110l")
})

test_that("course pages' conditions show on their courses, and the reading's rules are the board's requirements", {
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  conds <- degree_course_conditions(nodes, courses)
  shown <- conds[!is.na(conds$kind), ]
  expect_equal(paste(shown$subject_course, shown$label), c("BIOL 2110 Class standing: Junior",
    "BIOL 2110 Admission to BS Biology", "BIOL 2110L One of: Class standing: Junior or Class standing: Senior"))
  expect_true(all(!is.na(conds$why[is.na(conds$kind)])))

  # Change: the lab's page also says "Restriction: permission from department."
  # and needs one upper-division Biology course.
  lab <- courses$course_ref[courses$subject_course == "BIOL 2110L"]
  extra <- nodes[nodes$entity == lab, ][1:2, ]
  extra[] <- ""; extra$entity <- lab; extra$field <- "otherRequisites"; extra$phase <- "prerequisite"
  extra$node_id <- paste0(lab, c(":extra:perm", ":extra:count")); extra$operator <- "condition"
  extra$text <- c("Restriction: permission from department.", "Prerequisite: a minimum of one upper-division courses in biology.")
  more <- degree_course_conditions(rbind(nodes, extra), courses)
  expect_equal(more$label[more$quote == extra$text[1]], "Permission from department")
  expect_equal(more$section[more$quote == extra$text[1]], "Other Requisites")
  expect_equal(paste(more$kind, more$minimum, more$subject_name)[more$quote == extra$text[2]], "course_count 1 biology")

  # Change: the reading requires all three courses.
  compiled <- compile_degree_interpretation(compiler_biology_proposal, courses)
  compiled$rules <- tibble::tibble(rule_id = c("r1", "r2", "r3"), parent_id = "major", role = "course",
    subject_course = c("BIOL 2110", "BIOL 2110L", "BIOL 200"), label = "Required", tiles = 1L, credits = c(3, 1, 4),
    block_id = "b-7dcbcb97cd7ee63e0e5368a9", quote = "Complete all of the following")
  compiled$options <- compiled$options[0, ]
  build <- function(courses, more) assemble_compiled_degree_board(compiled, courses, degree_packet_program_facts(f$program$packet),
    degree_course_requisites(nodes, courses), compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence,
    compiler_general_math_routes, more, compiler_biology_proposal, compiler_no_gen_ed_pools)
  draft <- build(courses, more)
  cond <- draft$roadmaps$conditions
  expect_equal(paste(cond$node_id, cond$kind, cond$label), c("biol_2110 permission Class standing: Junior",
    "biol_2110 permission Admission to BS Biology", "biol_2110l permission Permission from department",
    "biol_2110l permission One of: Class standing: Junior or Class standing: Senior"))
  expect_true(all(draft$catalog$evidence$source_url[match(cond$evidence_id, draft$catalog$evidence$evidence_id)] ==
                    courses$catalog_url[match(c("BIOL 2110", "BIOL 2110", "BIOL 2110L", "BIOL 2110L"), courses$subject_course)]))
  # No upper-division Biology tile on this board: the count is held, not drawn.
  expect_equal(draft$held$why[draft$held$requisite == extra$text[2]], "counts 1 upper-division biology courses; the board shows 0 that qualify")
  # Change: Combined Biology is numbered as an upper-division course. The lab then waits on it.
  upper <- courses; upper$subject_course[upper$subject_course == "BIOL 200"] <- "BIOL 400"
  compiled$rules$subject_course[compiled$rules$subject_course == "BIOL 200"] <- "BIOL 400"
  counted <- build(upper, degree_course_conditions(rbind(nodes, extra), upper))$roadmaps$conditions
  expect_equal(paste(counted$node_id, counted$eligible_node_ids, counted$minimum)[counted$kind == "course_count"], "biol_2110l biol_400 1")

  # The reading's rules, under the board's degree total.
  rules <- draft$catalog$rules
  expect_equal(rules$operator[rules$rule_id == "demo-biology-draft-start"], "choose_n")
  expect_equal(rules$parent_id[rules$rule_id == "demo-biology-draft-start"], "demo-biology-draft-major")
  expect_equal(rules$area[rules$rule_id == "demo-biology-draft-cellular"], "minor")
  expect_equal(rules$phase[rules$rule_id == "demo-biology-draft-admit_permission"], "admission")
  expect_equal(draft$catalog$courses$subject_course[draft$catalog$courses$rule_id == "demo-biology-draft-bio1"], "BIOL 2110")
  expect_equal(nrow(degree_rule_outline(draft$catalog, "demo-biology-draft")), 13L)
})

test_that("the board comparison reads as a semester-by-semester checklist", {
  testthat::local_edition(3)
  f <- normalization_fixture(withr::local_tempdir())
  courses <- degree_packet_course_facts(f$program$packet)
  nodes <- utils::read.csv(file.path(f$capture, "analysis", "rule-nodes.csv"), colClasses = "character")
  draft <- assemble_compiled_degree_board(compile_degree_interpretation(compiler_biology_proposal, courses), courses,
    degree_packet_program_facts(f$program$packet), degree_course_requisites(nodes, courses),
    compiler_biology_catalog_row, test_degree_roadmaps, test_degree_catalog$evidence, compiler_general_math_routes,
    degree_course_conditions(nodes, courses), compiler_biology_proposal, compiler_no_gen_ed_pools)
  placed <- build_degree_roadmap(draft$catalog, draft$roadmaps, "demo-biology-draft", "calculus", "composition")
  hand <- build_degree_roadmap(test_degree_catalog, test_degree_roadmaps, BIOLOGY, "calculus", "composition")
  expect_snapshot(cat(format_degree_board_comparison("Biology B.S.", "calculus", placed, hand, draft$held)))
  # A program with no hand-built board: the draft listed on its own.
  expect_snapshot(cat(format_degree_board_comparison("Biology B.S.", "calculus", placed, NULL, draft$held)))
})
