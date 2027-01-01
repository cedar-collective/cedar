# Tests for crosslist home filtering and split-level course detection
#
# XL sections live in test_sections alongside regular sections, exactly as in
# production. Tests derive the XL subset via filter(!is.na(crosslist_group)).
#
# Five crosslist/split scenarios defined in designed_test_data.R:
#
#   XL01 — Standard cross-dept XL, same level (HIST 480 + ANTH 480)
#   XL02 — Same-dept split-level XL (HIST 484 + HIST 584)
#   XL03 — Split-level XL where grad section is primary (AMST 499 + AMST 599)
#   XL04 — Zero-enrollment XL, tiebreak by subject alpha (ANTH 490 + HIST 490)
#   XL05 — Three-way split-level XL (HIST 475 + AMST 475 + HIST 575)
#   XL06 — Combined C-suffix: ANTH 2190C (3 CRNs, primary enrolled=16, total_enrl=47)
#
# These tests validate:
#   1. crosslist_group is set correctly
#   2. crosslist_primary correctly identifies the home section per group
#   3. split-level courses are flagged with is_split = TRUE
#   4. original level (upper/grad) is preserved for all sections
#   5. .xlist_filter("home") returns only primary sections
#   6. Low enrollment filtering uses total_enrl (XL total), not enrolled

context("Crosslist and Split-Level Detection")

# =============================================================================
# crosslist_group
# =============================================================================

test_that("crosslist_group is NA for non-crosslisted sections", {
  non_xl <- test_sections %>% filter(is.na(crosslist_group))
  # 71 base + 8 non-crosslisted C-suffix sections (EC-04:4, EC-05:4)
  # 79 + 1 non-crosslisted XL06-EA row (ANTH 2190C at EA)
  expect_equal(nrow(non_xl), 80)
})

test_that("crosslist_group is set to the XL code for crosslisted sections", {
  expect_true(all(!is.na(xl_sections$crosslist_group)))
  # XL01-XL06: external crosslists; 6G+62: internal crosslist groups from EC-06;
  # E7: internal non-combined group from EC-07 (BIOL 2305);
  # D9: internal combined group from XL06-S (ANTH 2190C springs, issue #32)
  expect_setequal(unique(xl_sections$crosslist_group),
                  c("XL01", "XL02", "XL03", "XL04", "XL05", "XL06", "6G", "62", "E7", "D9"))
})

test_that("crosslist_group matches crosslist_code for XL sections", {
  expect_equal(xl_sections$crosslist_group, xl_sections$crosslist_code)
})

# =============================================================================
# crosslist_primary
# =============================================================================

test_that("crosslist_primary is TRUE for all non-crosslisted sections", {
  non_xl <- test_sections %>% filter(is.na(crosslist_group))
  expect_true(all(non_xl$crosslist_primary))
})

test_that("exactly one section per XL group per term has crosslist_primary TRUE", {
  # Group by term as well: crosslist group codes recur across terms in
  # production (and in the D9 fixture group), with one primary per offering.
  primary_counts <- xl_sections %>%
    group_by(term, crosslist_group) %>%
    summarize(n_primary = sum(crosslist_primary), .groups = "drop")

  expect_true(all(primary_counts$n_primary == 1),
    info = paste("Groups with != 1 primary:",
      paste(primary_counts$crosslist_group[primary_counts$n_primary != 1], collapse = ", ")))
})

test_that("XL01: HIST 480 (higher enrolled) is primary, ANTH 480 is not", {
  xl01 <- test_sections %>% filter(crosslist_group == "XL01")
  primary <- xl01 %>% filter(crosslist_primary)
  secondary <- xl01 %>% filter(!crosslist_primary)

  expect_equal(nrow(primary), 1)
  expect_equal(primary$subject, "HIST")
  expect_equal(primary$subject_course, "HIST 480")
  expect_equal(secondary$subject_course, "ANTH 480")
})

test_that("XL02: HIST 484 (higher enrolled) is primary in same-dept split group", {
  primary <- test_sections %>%
    filter(crosslist_group == "XL02", crosslist_primary)

  expect_equal(nrow(primary), 1)
  expect_equal(primary$subject_course, "HIST 484")
})

test_that("XL03: AMST 599 (grad section with higher enrolled) is primary", {
  # Tests that grad section can be the home section when it has more enrollment
  primary <- test_sections %>%
    filter(crosslist_group == "XL03", crosslist_primary)

  expect_equal(nrow(primary), 1)
  expect_equal(primary$subject_course, "AMST 599")
  expect_equal(primary$level, "grad")  # grad section retains its original level
  expect_true(primary$is_split)
})

test_that("XL04: ANTH 490 is primary (alphabetically first when both have 0 enrolled)", {
  primary <- test_sections %>%
    filter(crosslist_group == "XL04", crosslist_primary)

  expect_equal(nrow(primary), 1)
  expect_equal(primary$subject, "ANTH")  # ANTH < HIST alphabetically
  expect_equal(primary$enrolled, 0)
})

test_that("XL05: HIST 475 (highest enrolled in three-way group) is primary", {
  xl05 <- test_sections %>% filter(crosslist_group == "XL05")
  primary <- xl05 %>% filter(crosslist_primary)
  non_primary <- xl05 %>% filter(!crosslist_primary)

  expect_equal(nrow(primary), 1)
  expect_equal(primary$subject_course, "HIST 475")
  expect_equal(nrow(non_primary), 2)
  expect_setequal(non_primary$subject_course, c("AMST 475", "HIST 575"))
})

# =============================================================================
# Split-level detection (is_split flag)
# =============================================================================

test_that("non-split XL groups have is_split = FALSE and keep original level", {
  xl01 <- test_sections %>% filter(crosslist_group == "XL01")
  xl04 <- test_sections %>% filter(crosslist_group == "XL04")

  expect_true(all(xl01$level == "upper"))
  expect_true(all(!xl01$is_split))
  expect_true(all(xl04$level == "upper"))
  expect_true(all(!xl04$is_split))
})

test_that("XL02 (HIST 484 + HIST 584) both flagged as split, levels preserved", {
  xl02 <- test_sections %>% filter(crosslist_group == "XL02")
  expect_equal(nrow(xl02), 2)
  expect_true(all(xl02$is_split))
  # Original levels preserved
  expect_equal(xl02$level[xl02$subject_course == "HIST 484"], "upper")
  expect_equal(xl02$level[xl02$subject_course == "HIST 584"], "grad")
})

test_that("XL03 (AMST 499 + AMST 599) both flagged as split, levels preserved", {
  xl03 <- test_sections %>% filter(crosslist_group == "XL03")
  expect_equal(nrow(xl03), 2)
  expect_true(all(xl03$is_split))
  expect_equal(xl03$level[xl03$subject_course == "AMST 499"], "upper")
  expect_equal(xl03$level[xl03$subject_course == "AMST 599"], "grad")
})

test_that("XL05 (HIST 475 + AMST 475 + HIST 575) all three flagged as split, levels preserved", {
  xl05 <- test_sections %>% filter(crosslist_group == "XL05")
  expect_equal(nrow(xl05), 3)
  expect_true(all(xl05$is_split))
  expect_equal(xl05$level[xl05$subject_course == "HIST 475"], "upper")
  expect_equal(xl05$level[xl05$subject_course == "AMST 475"], "upper")
  expect_equal(xl05$level[xl05$subject_course == "HIST 575"], "grad")
})

test_that("total is_split sections = 7 (XL02:2 + XL03:2 + XL05:3)", {
  expect_equal(sum(xl_sections$is_split), 7)
})

test_that("total non-split XL sections = 22 (XL01:2 + XL04:2 + XL06:3 + XL06-S:6 + EC-06:6 + EC-07:3)", {
  non_split <- xl_sections %>% filter(!is_split)
  # 7 original (XL01, XL04, XL06) + 6 spring ANTH 2190C rows from XL06-S
  # + 6 internal-crosslist C-suffix rows from EC-06
  # + 3 internal non-combined rows from EC-07 (BIOL 2305)
  expect_equal(nrow(non_split), 22)
  expect_true(all(non_split$level %in% c("upper", "lower")))
})

# =============================================================================
# split_sections display string
# =============================================================================

test_that("split_sections shows partner courses for split groups", {
  xl02 <- test_sections %>% filter(crosslist_group == "XL02")
  expect_true(all(xl02$split_sections == "HIST 484 / HIST 584"))

  xl03 <- test_sections %>% filter(crosslist_group == "XL03")
  expect_true(all(xl03$split_sections == "AMST 499 / AMST 599"))

  xl05 <- test_sections %>% filter(crosslist_group == "XL05")
  expect_true(all(xl05$split_sections == "AMST 475 / HIST 475 / HIST 575"))
})

test_that("split_sections is NA for non-split XL groups", {
  non_split <- xl_sections %>% filter(!is_split)
  expect_true(all(is.na(non_split$split_sections)))
})

# =============================================================================
# .xlist_filter("home") — via filter_DESRs with crosslist="home"
# =============================================================================

test_that("crosslist home filter on XL subset keeps exactly one section per group", {
  opt <- list(status = "A", crosslist = "home")
  result <- filter_DESRs(xl_sections, opt)

  # External XL groups (XL01-XL06): 1 primary per group = 6 rows
  # Internal XL groups (6G, 62 from EC-06; E7 from EC-07; D9 from XL06-S
  # across three terms): all rows kept = 9 + 6 = 15 rows
  # Total: 21 rows
  expect_equal(nrow(result), 21)

  # External groups: only the primary survives
  external <- result %>% filter(crosslist_role != "internal")
  expect_true(all(external$crosslist_primary))
})

test_that("crosslist home filter returns correct primary sections", {
  opt <- list(status = "A", crosslist = "home")
  result <- filter_DESRs(xl_sections, opt)

  primary_courses <- sort(result$subject_course)
  # One primary from each group
  expect_true("HIST 480"  %in% primary_courses)  # XL01
  expect_true("HIST 484"  %in% primary_courses)  # XL02
  expect_true("AMST 599"  %in% primary_courses)  # XL03 (grad section)
  expect_true("ANTH 490"  %in% primary_courses)  # XL04 (alpha tiebreak)
  expect_true("HIST 475"  %in% primary_courses)  # XL05
  expect_true("ANTH 2190C" %in% primary_courses)  # XL06 (combined C-suffix)
})

test_that("crosslist home filter for HIST dept keeps only HIST primary sections", {
  opt <- list(dept_code = "HIST", status = "A", crosslist = "home")
  result <- filter_DESRs(xl_sections, opt)

  # HIST is primary in: XL01 (HIST 480), XL02 (HIST 484), XL05 (HIST 475)
  # HIST 490 (XL04) is NOT primary — ANTH 490 is
  # HIST 575 (XL05) is NOT primary — HIST 475 is
  expect_true(all(result$department == "HIST"))
  expect_true(all(result$crosslist_primary))
  expect_equal(nrow(result), 3)
  expect_setequal(result$subject_course, c("HIST 480", "HIST 484", "HIST 475"))
})

test_that("crosslist home filter for AMST dept returns AMST 599 (grad primary)", {
  opt <- list(dept_code = "AMST", status = "A", crosslist = "home")
  result <- filter_DESRs(xl_sections, opt)

  # AMST 599 is primary in XL03 (has enrollment), AMST 475 is NOT primary in XL05
  expect_equal(nrow(result), 1)
  expect_equal(result$subject_course, "AMST 599")
})

# =============================================================================
# total_enrl — low enrollment filtering uses XL total, not section enrolled
# =============================================================================

test_that("total_enrl reflects combined enrollment across all XL partners", {
  # XL01: HIST 480 enrolled=12, ANTH 480 enrolled=0 → total_enrl=12 for both
  xl01 <- test_sections %>% filter(crosslist_group == "XL01")
  expect_true(all(xl01$total_enrl == 12))

  # XL03: AMST 499 enrolled=0, AMST 599 enrolled=5 → total_enrl=5 for both
  xl03 <- test_sections %>% filter(crosslist_group == "XL03")
  expect_true(all(xl03$total_enrl == 5))

  # XL05 three-way: only HIST 475 has enrolled=10 → total_enrl=10 for all
  xl05 <- test_sections %>% filter(crosslist_group == "XL05")
  expect_true(all(xl05$total_enrl == 10))
})

test_that("low enrollment filter on XL subset uses total_enrl not enrolled", {
  opt <- list(status = "A", crosslist = "home")
  home_sections <- filter_DESRs(xl_sections, opt)

  # After home filter, check which sections are below threshold=15 using total_enrl
  low_15 <- home_sections %>% filter(total_enrl < 15)

  # 5 of 6 primary sections have total_enrl < 15 (XL06 has 47)
  expect_equal(nrow(low_15), 5)
  expect_true(all(low_15$total_enrl >= 0))
})

test_that("split-level sections appear under is_split filter", {
  split_secs <- xl_sections %>% filter(is_split == TRUE)
  expect_equal(nrow(split_secs), 7)

  # Filter to only home sections
  home_split <- split_secs %>% filter(crosslist_primary)
  # One primary per split group: XL02, XL03, XL05 = 3 home split sections
  expect_equal(nrow(home_split), 3)
  expect_setequal(home_split$subject_course, c("HIST 484", "AMST 599", "HIST 475"))
})

test_that("get_low_enrollment_courses returns split courses with is_split flag", {
  # XL sections are already in test_sections — use it directly, as in production
  opt <- list(status = "A")
  result <- get_low_enrollment_courses(test_sections, opt, threshold = 15)

  # Split-level courses should have is_split = TRUE and their original level
  split_results <- result %>% filter(is_split == TRUE)
  expect_true(nrow(split_results) > 0)
  expect_true(all(split_results$level %in% c("lower", "upper", "grad")))
  expect_true(all(split_results$total_enrl < 15))
  if ("crosslist_primary" %in% names(split_results)) {
    expect_true(all(split_results$crosslist_primary))
  }
})


# =============================================================================
# keep_home_sections() — canonical crosslist de-dup predicate
# =============================================================================

test_that("keep_home_sections keeps home/internal + non-crosslisted rows, drops partners", {
  kept <- keep_home_sections(test_sections)

  # Partner rows (the double-counting culprits) are dropped.
  expect_false(any(kept$crosslist_role %in% "partner"))
  # Every surviving crosslisted row is a home or internal section.
  xl_kept <- kept %>% filter(!is.na(crosslist_group))
  expect_true(all(xl_kept$crosslist_role %in% c("home", "internal")))
  # Non-crosslisted rows are all retained (only partner rows are removed).
  expect_equal(sum(is.na(kept$crosslist_group)),
               sum(is.na(test_sections$crosslist_group)))
})

test_that("keep_home_sections errors loudly when crosslist columns are missing", {
  expect_error(
    keep_home_sections(test_sections %>% select(-crosslist_role)),
    "requires columns"
  )
})

# =============================================================================
# A class's sections (R/branches/crosslist-classes.R)
# =============================================================================

test_that("a crosslisted class's active sections are read over the whole schedule, the primary first", {
  # XL02 (HIST 484 with 8, HIST 584 with 3) and XL05 (HIST 475 with its two
  # partners), each asked for by its home row alone.
  classes <- test_sections %>%
    filter(term == 202010L, subject_course %in% c("HIST 484", "HIST 475"))
  listings <- crosslist_class_listings(test_sections, classes)
  expect_equal(paste(listings$subject_course, listings$section, listings$enrolled),
               c("HIST 484 001 8", "HIST 584 001 3",
                 "HIST 475 001 10", "AMST 475 001 0", "HIST 575 001 0"))
  lines <- summarize_class_listings(listings)
  expect_equal(lines$crosslist_group, c("XL02", "XL05"))
  expect_equal(lines$n_listings, c(2L, 3L))
  expect_equal(lines$listings, c("HIST 484 001 (8), HIST 584 001 (3)",
                                 "HIST 475 001 (10), AMST 475 001 (0), HIST 575 001 (0)"))

  # XL03's primary is its graduate section, which sorts after the other by code.
  amst <- crosslist_class_listings(test_sections, filter(test_sections, crn == "XL005"))
  expect_equal(amst$subject_course, c("AMST 599", "AMST 499"))

  # A group code names a class within one term: D9 is ANTH 2190C's pair in
  # three springs, and Spring 2020's class is its two sections alone.
  d9 <- crosslist_class_listings(
    test_sections, tibble::tibble(term = 202010L, crosslist_group = "D9"))
  expect_equal(d9$crn, c("XL017", "XL018"))

  # A class taught on two campuses is one class: here HIST 584 is the online
  # section of HIST 484's class, and each section's campus is named.
  two_campuses <- test_sections %>% mutate(campus = replace(campus, crn == "XL004", "EA"))
  across <- crosslist_class_listings(two_campuses, classes)
  expect_equal(across$campus[across$crosslist_group == "XL02"], c("ABQ", "EA"))
  expect_equal(summarize_class_listings(across)$listings[[1]],
               "HIST 484 001 ABQ (8), HIST 584 001 EA (3)")

  # A cancelled section is not one of the class's sections.
  cancelled <- test_sections %>% mutate(status = replace(status, crn == "XL004", "C"))
  expect_equal(summarize_class_listings(crosslist_class_listings(cancelled, classes))$listings[[1]],
               "HIST 484 001 (8)")

  # A section that is not crosslisted names no class.
  standalone <- test_sections %>% filter(is.na(crosslist_group)) %>% head(3)
  expect_equal(nrow(crosslist_class_listings(test_sections, standalone)), 0L)
  expect_error(crosslist_class_listings(select(test_sections, -status), classes), "status")
  expect_error(crosslist_class_listings(test_sections, select(classes, -crosslist_group)),
               "crosslist_group")
  expect_error(summarize_class_listings(select(listings, -enrolled)), "enrolled")
})
