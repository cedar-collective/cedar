#' Load All CEDAR R Functions
#'
#' Loads all R source files in dependency order:
#'   1. lists/    — static constants and domain lookups
#'   2. trunk/    — pure infrastructure (filter, utils, cache, logging, data I/O)
#'   3. branches/ — reusable cedar domain computations (enrollment, grades, cohort)
#'   4. cones/    — single-question analyses; call trunk/branches, never other cones
#'   5. features/ — app-facing orchestration and payload builders
#'   6. modules/  — Shiny UI/server pairs
#'
#' @param cedar_base_dir Character. The base directory of the CEDAR project.
#' @export
load_funcs <- function(cedar_base_dir, modules = TRUE) {
  message("[load-funcs.R] Welcome to load_funcs! Loading R files...")
  message("[load-funcs.R] cedar_base_dir: ", cedar_base_dir)
  # The repository the files below are loaded from, recorded for anything that
  # must find institution/<id>/ while they load. A global cedar_base_dir can
  # name a different place: production's config.R holds the host path, and the
  # deploy's rebuild ran inside the container, where it does not exist.
  # Recorded only once the directory is known to hold R/:
  # a refused path must leave the record as it was, or every later default
  # read of the mapping files resolves against a directory that is not there.
  if (!dir.exists(file.path(cedar_base_dir, "R"))) {
    stop("[load-funcs.R] File not found: ", file.path(cedar_base_dir, "R"))
  }
  options(cedar.base_dir = normalizePath(cedar_base_dir, mustWork = TRUE))

  source_file <- function(relative_path) {
    full_path <- file.path(cedar_base_dir, "R", relative_path)
    if (!file.exists(full_path)) {
      stop("[load-funcs.R] File not found: ", full_path)
    }
    source(full_path)
  }

  # 1. Lists (static data, no dependencies)
  message("[load-funcs.R] Loading lists...")
  # institution_files.R first: every list built from institution/<id>/ reads
  # its file through it.
  source_file("lists/institution_files.R")  # reads and validates institution/<id>/ CSVs
  source_file("lists/excluded_courses.R")
  source_file("lists/gen_ed_courses.R")
  source_file("lists/grades.R")
  source_file("lists/earned_credit.R")      # the grades that earn a course's credits
  source_file("lists/grade_bands.R")        # letter bands of an earlier grade (Later Course)
  source_file("lists/subj_dept_map.R")      # college → dept → subject hierarchy
  source_file("lists/catalog_lookups.R")   # runtime lookup vectors from the mapping files
  source_file("lists/mappings.R")          # text/name maps not derivable from catalogs
  source_file("lists/status_codes.R")
  source_file("lists/course_numbering.R")   # course level by leading digit, from course_levels.csv
  source_file("lists/campuses.R")           # campus constants from campuses.csv, campus guards
  source_file("lists/campus_choices.R")     # the labelled list a campus box offers
  source_file("lists/student_levels.R")     # student level codes and their source spellings, from student_levels.csv
  source_file("lists/student_arrivals.R")   # the words for how a student came to their level (first-time, transfer)
  source_file("lists/student_classifications.R")  # the stages of study classifications belong to, from student_classifications.csv
  source_file("lists/seat_fill.R")          # near full / full seat fill levels
  source_file("lists/trend_words.R")        # a trend verdict in a chart's legend
  source_file("lists/aid_progress.R")       # GPA floor, credit ceiling and credit bands for departing students
  source_file("lists/topic_titles.R")       # a course's topics from its section titles, and topic_titles.csv
  source_file("lists/hold_codes.R")         # which hold codes stop a student registering, from hold_codes.csv
  source_file("lists/enrollment_projection_groups.R")
  source_file("lists/section_formats.R")     # what kind of offering a section is (length, delivery), from section_formats.csv
  source_file("lists/degree_catalog.R")

  # 2. Trunk (pure infrastructure — no cedar domain knowledge)
  message("[load-funcs.R] Loading trunk...")
  # utils.R first: it defines the CEDAR_* palette/tint constants that other
  # trunk files (datatable_helpers.R's COLOR_SCHEMES) evaluate at source time.
  # It is self-contained — its only load-time call is to its own
  # make_term_sequence() — so it is safe at the front.
  source_file("trunk/utils.R")
  source_file("trunk/display-format.R")   # fmt_count(): one way to write a count
  source_file("trunk/rates.R")            # rate_pct(): a count as a percent of its whole
  source_file("trunk/history-stats.R")
  source_file("trunk/cache.R")
  source_file("trunk/source-snapshots.R")
  source_file("trunk/changelog.R")
  source_file("trunk/data.R")
  source_file("trunk/datatable_helpers.R")
  source_file("trunk/filter.R")
  source_file("trunk/usage-log-files.R")
  source_file("trunk/logging.R")
  source_file("trunk/url-state.R")          # shareable-URL round-trip registry + copy/restore helpers
  source_file("trunk/reporting.R")
  source_file("trunk/definitions.R")
  # Read the shipped docs data once; app sessions never fetch the live site.
  assign("CEDAR_DEFINITIONS", read_definition_registry(
    file.path(cedar_base_dir, "docs", "_data", "definitions.yml")
  ), envir = .GlobalEnv)
  assign("CEDAR_SECTION_CONCEPTS", read_section_concepts(
    file.path(cedar_base_dir, "docs", "_data", "concepts.yml")
  ), envir = .GlobalEnv)

  # 3. Branches (reusable cedar domain computations — called by multiple cones/features)
  message("[load-funcs.R] Loading branches...")
  source_file("branches/dims.R")                  # the dimension tables and attach_unit(), the one place a row gets its unit (ADR-001 step 3)
  source_file("branches/courses.R")               # the course dimension: one course_id per code through course_code_history.csv (ADR-001 step 4)
  source_file("branches/waitlist-demand.R")
  source_file("branches/registration-snapshots.R")
  source_file("branches/return-snapshots.R")      # next-term registration of last term's students
  source_file("branches/enrl.R")
  source_file("branches/course-terms.R")          # cedar_course_terms: the course-term measure table (ADR-001 step 4)
  source_file("branches/course-topics.R")         # a course's topics, from its sections' titles
  source_file("branches/crosslist-classes.R")     # a crosslisted class and the sections it is listed as
  source_file("branches/credit-hours.R")
  source_file("branches/data-edges.R")            # where the loaded data starts/stops; see the right-edge policy in AGENTS.md
  source_file("branches/cedar-terms.R")           # the term dimension: one row per term, the edges as flags (ADR-001 step 1)
  source_file("branches/registration-dates.R")    # when a term's registration opened, and when each student registered
  source_file("branches/student-terms.R")         # one row per student-term; one definition of enrolled and returned (ADR-001 step 2)
  source_file("branches/credit-timeline.R")  # per-term credit position; see the field reliability contract in AGENTS.md
  source_file("branches/gpa-timeline.R")     # per-term cumulative GPA, read off cedar_student_terms
  source_file("branches/degrees.R")
  source_file("branches/course-attempts.R")
  source_file("branches/dfw-scope.R")            # the DFW dashboard's scoped attempts and counts
  source_file("branches/repeat-attempts.R")      # which attempts are repeats after a DFW grade
  source_file("branches/section-formats.R")      # each row's format: how long its section ran and how it was delivered
  source_file("branches/history-screen.R")       # a course-term against its earlier offerings: Regstats' and Drops' screen
  source_file("branches/drop-students.R")        # the course-term counts of drops, by the group each student was in
  source_file("branches/attempts.R")             # cedar_attempts: one classified outcome per graded attempt (ADR-001 step 4)
  source_file("branches/course-flows.R")
  source_file("branches/measure-tables.R")        # load_measure_tables(): every loader reads the measure tables the same way
  source_file("branches/downstream-cohort.R")    # students who took course X, and what each did in course Y
  source_file("branches/enrollment-projections.R")
  source_file("branches/enrollment-projection-inputs.R")
  source_file("branches/enrollment-projection-candidates.R")
  source_file("branches/enrollment-projection-context.R")
  source_file("branches/enrollment-projection-backtests.R")
  source_file("branches/enrollment-projection-history.R")
  source_file("branches/enrollment-projection-plan.R")
  source_file("branches/enrollment-projection-error-sources.R")
  source_file("branches/enrollment-projection-bundle.R")
  source_file("branches/demographics.R")       # student demographic summaries (used by course-demographics + waitlist cones)
  source_file("branches/headcount.R")
  source_file("branches/data-anomalies.R")
  source_file("branches/mapping-audit.R")
  source_file("branches/holds.R")                 # cedar_holds as the app keeps it, and each hold code's count
  source_file("branches/population.R")
  source_file("branches/major-change-detection.R")  # detect_major_changes(); consumed by the major-change cones
  source_file("branches/retention-context.R")       # retention lookups + retained_1..n flags; consumed by the retention cones
  source_file("branches/summer-terms.R")      # what a group took in a summer: credit bands, course list
  source_file("branches/relative-terms.R")          # assign_relative_terms(); consumed by the timing and pair cones
  source_file("branches/comparison.R")         # treatment/control group builder for observational analyses
  source_file("branches/pathways.R")           # pure helpers for Pathways module analysis scoping
  source_file("branches/degree-requirements.R")
  source_file("branches/shared-requirements.R")
  source_file("branches/catalog-extraction.R")
  source_file("branches/catalog-milestones.R")
  source_file("branches/catalog-comparison.R")
  source_file("branches/catalog-review.R")
  source_file("branches/catalog-normalization.R")
  source_file("branches/degree-compiler.R")
  source_file("branches/degree-compiler-board.R")
  source_file("lists/data_semantics.R")       # what CEDAR knows that the data does not say
  source_file("lists/population-presets.R")    # defines CEDAR_POPULATION_GROUPS, shared by Pathways and projections

  # 4. Cones (single-question analyses — call trunk/branches, never other cones)
  message("[load-funcs.R] Loading cones...")
  source_file("cones/bottleneck.R")
  source_file("cones/course-neighbors.R")
  source_file("cones/major-changes.R")
  source_file("cones/declaration-context.R")   # credits + prior coursework at first declaration
  source_file("cones/entry-heatmap.R")         # courses taken before entering the focal major
  source_file("cones/stopout.R")
  source_file("cones/return-rates.R")  # how often enrolled students come back the next regular term
  source_file("cones/summer-finishers.R")  # students who finish before the next regular term: what they took
  source_file("cones/summer-after-spring.R")    # a spring's students in the summer after, and in the fall
  source_file("cones/return-after-drops.R")     # after dropping a class: who took a later one, and who came back
  source_file("cones/entering-class-retention.R")  # each entering class's share still here 1..n regular terms later
  source_file("cones/exit-credits.R")  # students who left without a degree, by credits at their last term
  source_file("cones/exit-requirements.R")  # of those students, who passed each course their plan requires
  source_file("cones/credit-crossings.R")  # students reaching a credit line with no degree: where from, what next
  source_file("cones/coursework-to-degree.R")  # of those who then finished, what they still passed here, by kind
  source_file("cones/credit-standing.R")  # enrolled students with no degree by credits earned: a year later, what they took
  source_file("cones/courses-not-passed.R")  # courses tried and not passed entering a term, and whether the term passed any
  source_file("cones/degree-credits.R")  # credits bachelor's graduates had earned when they finished
  source_file("cones/past-total-courses.R")  # what a program's graduates furthest past its total took that its others did not
  source_file("cones/major-tenure.R")  # students passing the attempted-credit ceiling: where from, what next
  source_file("cones/course-outcomes.R")
  source_file("cones/pathway.R")               # course timing + curriculum map
  source_file("cones/course-pairs.R")          # ordered A->B course sequences
  source_file("cones/course-adjacency.R")      # courses around entry/exit events
  source_file("cones/population-trend.R")
  source_file("cones/course-demographics.R")
  source_file("cones/seatfinder.R")
  source_file("cones/cancellations.R")
  source_file("cones/waitlist.R")
  source_file("cones/course-sequence-effect.R")   # did passing X improve grades in Y?
  source_file("cones/downstream-outcomes.R")            # of X's students, who took Y, when, and how they did
  source_file("cones/downstream-instructor-balance.R")  # were two X instructors' later-Y students alike?
  source_file("cones/course-retention.R")      # institution-level retention by course and over time
  source_file("cones/retention-summaries.R")   # pooling, benchmarks, and instructor rows over a retention result
  source_file("cones/gen-ed-conversion.R")     # gen ed flow tables + course-major associations
  source_file("cones/gen-ed-grads.R")          # gen ed uptake among a dept's readable graduates
  source_file("cones/data-integrity.R")        # cross-table student ID space checks
  source_file("cones/enrollment-projections.R")
  source_file("cones/grouped-student-paths.R")
  source_file("cones/course-planning-history.R")
  source_file("cones/population-course-uptake.R")  # when a population takes a course, relative to unit entry
  source_file("cones/course-retake-timing.R")      # after a DFW, when the student sits in the course again
  source_file("cones/course-offering-pattern.R")   # seasons, parts of term, seats and day-1 fill
  source_file("cones/census-enrollment.R")         # a scope's registrations at census, term by term, with trends
  source_file("cones/major-course-units.R")        # which units teach the courses a major's students take
  source_file("cones/holds-return.R")              # do students with a hold that stops registering come back less often?
  source_file("cones/holds-clearing.R")            # when do returning students register, and when did their hold end?
  source_file("cones/holds-late-outcomes.R")       # do students who register late get more D, F and W grades that term?
  source_file("cones/concurrent-courses-by-major.R")  # what else a course's students take that term, by major
  source_file("cones/course-pair-dfw.R")  # is a course failed more, or less, by students taking another course that term
  source_file("cones/course-band-dfw.R")  # is a course harder on its lowest-GPA students than their other courses are
  source_file("cones/dfw-term-series.R")         # the DFW rate term by term, with its trend
  source_file("cones/drop-term-series.R")        # early drops and late withdrawals term by term, with their trends
  source_file("cones/drop-courses.R")        # each course's drops in one term against its earlier offerings
  source_file("cones/course-format-comparison.R") # the same course in two formats, like with like
  source_file("cones/dfw-course-board.R")        # the courses ranked by DFW grades, with their trends
  source_file("cones/repeat-followup.R")        # who takes a course again after a DFW grade
  source_file("cones/repeat-endings.R")         # repeats among students who finished and students who left
  source_file("cones/repeat-courses.R")          # the courses students take again after a DFW grade
  source_file("cones/dfw-section-spread.R")      # whether a course's sections agree on its DFW rate
  source_file("cones/dfw-group-gaps.R")          # which groups of students get DFW grades in more of their courses
  source_file("cones/dfw-other-courses.R")       # whose students get DFW grades in more of their other courses
  source_file("cones/course-cohort-effect.R")      # a course's takers against its non-takers: return and next-term outcomes
  source_file("cones/course-similar-students.R")   # a course's takers against non-takers of the same term, campus, HS GPA band and time status
  source_file("cones/course-topics.R")             # a course's topics by campus and term: sections, census, DFW, return

  # 5. Features (app-facing orchestration — call multiple branches/cones)
  message("[load-funcs.R] Loading features...")
  source_file("features/admin.R")
  source_file("features/course-report.R")
  source_file("features/enrollment.R")
  source_file("features/low-enrollment.R")
  source_file("features/dept-dashboard.R")
  source_file("features/dept-trends.R")
  source_file("features/gen-ed.R")
  source_file("features/regstats.R")
  source_file("features/registration-watch.R")         # text-first preview: the Regstats screens read together, ranked
  source_file("features/saturation-chart.R")           # the courses near full term after term, as a chart
  source_file("features/enrollment-projection-refresh.R")
  source_file("features/enrollment-projections.R")
  source_file("features/enrollment-projection-view.R")  # page-only; not model source
  source_file("features/registration-snapshots.R")
  source_file("features/enrollment-projection-scenario.R")
  source_file("features/degree-explorer.R")
  source_file("features/population-course-pressure.R")  # text-first preview: a population through its shared courses
  source_file("features/course-cohort-context.R")       # text-first preview: a course's takers-vs-non-takers gap against its college's courses
  source_file("features/course-similar-students.R")     # text-first preview: a course against similar non-takers, beside every course and by instructor
  source_file("features/dfw-dashboard.R")              # payload and text preview: Bird's Eye > DFW Rates
  source_file("features/retention-dashboard.R")  # Bird's Eye > Retention payload
  source_file("features/summer-sections.R")     # Retention's two summer questions
  source_file("features/graduation-dashboard.R")  # Bird's Eye > Graduation payload
  source_file("features/coursework-left.R")  # Dept Trends: what the majors at the far-along line still had to pass
  source_file("features/credits-past-degree.R")  # Graduation > Has the Credits: its past-120 sections' payload
  source_file("features/graduation-groups.R")  # Graduation's three groups side by side
  source_file("features/dept-courses-not-passed.R")  # Dept Trends: the department's courses its far-along majors have not passed
  source_file("features/holds-page.R")            # Bird's Eye > Holds: the hold codes and what the pulls cover
  source_file("features/holds-leaving.R")        # holds and coming back: the payload and its text preview
  source_file("features/holds-leaving-view.R")   # holds and coming back: what its two tabs show
  source_file("features/dfw-dashboard-view.R")         # what the DFW Rates page draws
  source_file("features/repeated-courses.R")           # what Bird's Eye > Repeated Courses reads and draws
  source_file("features/course-formats.R")             # payload and text preview: Bird's Eye > Course Formats
  source_file("features/course-formats-view.R")        # what the Course Formats page draws
  source_file("features/course-pairs.R")               # payload and text preview: Courses > Course Pairs
  source_file("features/course-pairs-view.R")          # what the Course Pairs page draws
  source_file("features/drops.R")                     # payload and text preview: Courses > Drops
  source_file("features/drops-view.R")                # what the Drops page draws
  source_file("features/course-format-comparison-view.R")  # Course Formats: the same course taught two ways
  source_file("features/return-after-drops-view.R")  # Retention: After Dropping a Class, what the page shows
  source_file("features/college-page.R")                # College: one college's lines, read off Retention's, DFW Rates' and Graduation's payloads
  source_file("features/this-term-signals.R")           # College's term section: Regstats' screens for one college, at a glance
  source_file("features/later-course.R")                # text-first preview: a course's students in a later course, by term, grade and instructor
  source_file("features/downstream-glance.R")           # Course Dynamics > Downstream > At a Glance: the five steps, read off the other views' payloads
  source_file("features/course-topics.R")               # text-first preview: a course's topics side by side, with one-instructor rates withheld
  source_file("features/course-section-spread.R")       # Course Dynamics > Overview and DFW: one course's sections, or instructors, against its own DFW rate, term by term
  source_file("features/shared-requirements.R")
  source_file("features/catalog-capture.R")
  source_file("features/catalog-analysis.R")
  source_file("features/catalog-review.R")
  source_file("features/catalog-normalization.R")
  source_file("features/degree-drafts.R")
  source_file("features/catalog-questions.R")         # Catalog Issues: every reading's open issues, written up, with the catalog's words

  # 6. Shiny modules (depend on branches + cones)
  if (modules) {
    message("[load-funcs.R] Loading Shiny modules...")
    source_file("modules/ui-helpers.R")    # shared UI helpers (info_panel, empty_state)
    source_file("modules/enrollment-projections.R")
    source_file("modules/headcount.R")
    source_file("modules/seatfinder.R")
    source_file("modules/cancellations.R")
    source_file("modules/low-enrollment.R")  # Courses > Low Enrollment
    source_file("modules/repeated-courses.R")  # Bird's Eye > Repeated Courses
    source_file("modules/dfw-rates.R")       # Bird's Eye > DFW Rates
    source_file("modules/course-formats.R")  # Bird's Eye > Course Formats
    source_file("modules/course-pairs.R")    # Courses > Course Pairs
    source_file("modules/drops.R")           # Courses > Drops
    source_file("modules/retention-dashboard.R")  # Bird's Eye > Retention
    source_file("modules/retention-entering-classes.R")  # Retention's entering-class sections (was the First Year page)
    source_file("modules/retention-after-drops.R")  # Retention's After Dropping a Class section
    source_file("modules/graduation-past-total.R")  # Has the Credits > What Took Them Past It (nested in graduation-past.R)
    source_file("modules/graduation-past.R")  # Graduation > Has the Credits: its past-120 sections (nested in graduation.R)
    source_file("modules/graduation-group.R")  # Graduation: one group's tab (nested in graduation.R, once a group)
    source_file("modules/graduation-group-now.R")  # Graduation: the latest fall's students in one group (nested in graduation.R, once a group)
    source_file("modules/graduation-three-groups.R")  # The three groups side by side (Graduation and Dept Trends)
    source_file("modules/graduation-glance.R")  # Graduation: the three groups set against each other, above the tabs
    source_file("modules/graduation.R")  # Bird's Eye > Graduation
    source_file("modules/graduation-required.R")  # Dept Trends > Graduation: each program's required courses
    source_file("modules/graduation-summary.R")  # Dept Trends > Graduation: the far-along majors
    source_file("modules/holds-leaving.R")  # Bird's Eye > Holds: At Registration, Holds and Leaving
    source_file("modules/holds.R")       # Bird's Eye > Holds
    source_file("modules/registration-watch.R")  # the screen cards and Worth a Look, for Regstats and College
    source_file("modules/registration-screens.R")  # each screen's courses as a list, for College and Regstats
    source_file("modules/college.R")     # College: reads Retention's, DFW Rates' and Graduation's jobs
    source_file("modules/waitlist.R")
    source_file("modules/admin.R")
    source_file("modules/card-gallery.R")  # Admin > Card Gallery: every card the helpers draw
    source_file("modules/catalog-review.R")
    source_file("modules/catalog-issues.R")       # Catalog Issues: the list anyone can read
    source_file("modules/gen-ed.R")
    source_file("modules/dept-trends.R")
    source_file("modules/observed-course-paths.R")
    source_file("modules/pathways.R")
    source_file("modules/retention.R")
    source_file("modules/instructor-gate.R") # the password gates: instructor names (CEDAR_DFW_PASSWORD), admin actions (CEDAR_ADMIN_PASSWORD)
    source_file("modules/coming-back-groups.R")  # Course Dynamics > Downstream > Coming Back > Group by Group
    source_file("modules/course-cohort.R")   # Course Dynamics > Downstream > Against Non-Takers
    source_file("modules/later-course.R")    # Course Dynamics > Downstream > Later Course
    source_file("modules/concurrent-by-major.R")  # Course Dynamics > Other Courses > Courses Taken Alongside
    source_file("modules/course-topics.R")   # Course Dynamics > Topics
    source_file("modules/course-section-spread.R")  # Course Dynamics > Overview > Grading Across Sections
    source_file("modules/course-instructor-gap.R")  # Course Dynamics > Passing > Instructors Term by Term
    source_file("modules/degree-explorer.R")
  } else {
    message("[load-funcs.R] Skipping Shiny modules (modules = FALSE).")
  }

  message("[load-funcs.R] All functions loaded successfully!")
  invisible(NULL)
}
