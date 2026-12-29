# The calculation stack is loaded by helper-load-functions.R for every suite.
# Test the optional module path and loader error, plus deep-link behavior.
context("Function Loading and Deep Links")

test_that("load_funcs loads optional Shiny modules", {
  expect_no_error(load_funcs(cedar_base_dir, modules = TRUE))
  expect_type(enrollmentProjectionsUI, "closure")
  expect_type(enrollmentProjectionsServer, "closure")
})

test_that("Course Dynamics share spec targets the standard analyze button", {
  spec <- CEDAR_SHARE_SPECS[["Course Dynamics"]]
  expect_equal(spec$slug, "course-dynamics")
  expect_equal(spec$prefix, "cr")
  expect_equal(spec$run, "generate_button")
  expect_equal(spec$fields, c("campus", "course", "view"))
  expect_equal(spec$types$course, "select_server")
})

test_that("every link slug opens a page the app mounts, a retired page's link included", {
  # The browser clicks the navbar item whose title a slug maps to; a slug that
  # names a page ui.R no longer mounts opens Home with no word of why.
  ui_source <- paste(readLines(file.path(cedar_base_dir, "ui.R"), warn = FALSE), collapse = "\n")
  mounted <- unique(regmatches(ui_source, gregexpr('(?<=title = ")[^"]+', ui_source, perl = TRUE))[[1]])
  unmounted <- setdiff(unname(CEDAR_TAB_SLUGS), mounted)
  expect_identical(unmounted, character(0))
  # First Year was folded into Retention (2026-11): its link still opens a page.
  expect_identical(cedar_tab_from_slug("first-year"), "Retention")
  expect_false("First Year" %in% mounted)
})

test_that("every runnable deep-link spec declares its early loading overlay", {
  runnable <- Filter(function(spec) !is.null(spec$run), CEDAR_SHARE_SPECS)
  expect_true(all(vapply(runnable, function(spec) {
    !is.null(spec$overlay) && nzchar(spec$overlay)
  }, logical(1))))
})

test_that("autorun readiness compares restored values without order sensitivity", {
  expect_true(cedar_restore_values_match("CHEM 1215L", "CHEM 1215L"))
  expect_true(cedar_restore_values_match(c("EA", "ABQ"), c("ABQ", "EA")))
  expect_false(cedar_restore_values_match(NULL, "CHEM 1215L"))
  expect_false(cedar_restore_values_match("CHEM 1215", "CHEM 1215L"))
})

test_that("link state parses the original query and resolves legacy slugs", {
  state <- cedar_parse_link_state(
    "?tab=department-profile&autorun=true&campus=ABQ,EA&dept=CHEM"
  )
  expect_equal(state$tab_name, "Dept Trends")
  expect_equal(state$query$campus, "ABQ,EA")
  expect_equal(state$query$dept, "CHEM")
})

test_that("a start page is named by its tab and the values its link carries", {
  # Home shows this name for the page a reader chose to open CEDAR on.
  expect_equal(cedar_start_page_label("dept-dashboard", list(campus = c("ABQ", "EA"), dept = "HIST", term = "202680")),
               "Dept Dashboard \u00b7 ABQ, EA \u00b7 HIST \u00b7 Fall 2026")
  # Empty values are left out; a slug with no tab is shown as given.
  expect_equal(cedar_start_page_label("dept-dashboard", list(campus = character(0), dept = "", term = NA)),
               "Dept Dashboard")
  expect_equal(cedar_start_page_label("no-such-tab", list()), "no-such-tab")
})

test_that("work behind the loading overlay always closes it, with timing only when it returned a value", {
  # A session that records the messages it would send to the browser.
  sent <- list()
  session <- list(sendCustomMessage = function(type, message) sent[[length(sent) + 1L]] <<- list(type = type, msg = message))

  expect_equal(cedar_with_loading(session, "x-load", 42, label = "Reading…"), 42)
  expect_equal(vapply(sent, `[[`, "", "type"), c("x-load_load_start", "x-load_load_complete"))
  expect_equal(sent[[1]]$msg$label, "Reading…")
  expect_false(sent[[2]]$msg$error)
  expect_true(is.numeric(sent[[2]]$msg$duration_sec))

  # A caught error (NULL) and an uncaught one both close it, with no timing.
  sent <- list()
  expect_null(cedar_with_loading(session, "x-load", NULL))
  expect_true(sent[[2]]$msg$error)
  expect_null(sent[[2]]$msg$duration_sec)
  sent <- list()
  expect_error(cedar_with_loading(session, "x-load", stop("no data")), "no data")
  expect_equal(vapply(sent, `[[`, "", "type"), c("x-load_load_start", "x-load_load_complete"))
  expect_true(sent[[2]]$msg$error)
})

test_that("an overlay may be opened by the server alone, but not by two triggers", {
  expect_s3_class(cedar_loading_overlay("x-load", run_button = NULL, shiny::div("body")), "shiny.tag")
  expect_error(cedar_loading_overlay("x-load", run_button = "go", trigger_input = "pick"), "not both")
  # A body passed second, unnamed, would be written into the script.
  expect_error(cedar_loading_overlay("x-load", shiny::div("body")), "input names")
})

test_that("link controller accepts bootstrap state present before its first flush", {
  domain <- shiny::MockShinySession$new()
  inputs <- shiny::reactiveValues(
    cedar_link_bootstrap = list(search = "?tab=home", nonce = 1)
  )

  shiny::withReactiveDomain(domain, cedar_link_server(inputs, domain))
  domain$flushReact()

  expect_equal(shiny::isolate(domain$userData$cedar_link_state())$tab_name, "Home")
})

test_that("link restore ignores tabs without a registered restore contract", {
  expect_null(cedar_restore_from_query(NULL, NULL, list(), NULL))
  expect_null(cedar_restore_from_query(NULL, NULL, list(), "Home"))
  expect_null(cedar_restore_from_query(NULL, NULL, list(), "unknown-tab"))
})

test_that("restore schema ignores undeclared URL parameters", {
  spec <- CEDAR_SHARE_SPECS[["Course Dynamics"]]
  query <- list(campus = "ABQ,EA", course = "CHEM 1215L", made_up = "value")
  items <- Filter(Negate(is.null), lapply(spec$fields, function(key) {
    cedar_restore_item(spec, query, key)
  }))

  expect_equal(vapply(items, `[[`, character(1), "key"), c("campus", "course"))
  expect_equal(items[[1]]$id, "cr_campus")
  expect_equal(items[[2]]$id, "cr_course")
})

test_that("generic link restore publishes one server-side run event", {
  domain <- shiny::MockShinySession$new()
  inputs <- shiny::reactiveValues()
  messages <- list()
  run_event <- shiny::reactiveVal(NULL)
  session <- list(sendCustomMessage = function(type, message) {
    messages[[length(messages) + 1L]] <<- list(type = type, message = message)
  })

  shiny::withReactiveDomain(domain, {
    cedar_schedule_link_restore(
      session,
      inputs,
      list(list(
        id = "cr_course", key = "course", type = "select_server",
        value = "CHEM 1215L"
      )),
      autorun = TRUE,
      tab_name = "Course Dynamics",
      run_event = run_event
    )
  })
  domain$flushReact()
  expect_length(messages, 0)

  inputs$cr_course <- "CHEM 1215L"
  domain$flushReact()
  expect_equal(shiny::isolate(run_event())$tab_name, "Course Dynamics")
  expect_length(messages, 0)

  inputs$cr_course <- "CHEM 1215"
  domain$flushReact()
  expect_length(messages, 0)
})

test_that("a link's run waits for the value its box resolved the link to", {
  domain <- shiny::MockShinySession$new()
  inputs <- shiny::reactiveValues()
  run_event <- shiny::reactiveVal(NULL)
  # The module resolved the link's earlier number to the course it became.
  session <- list(userData = list(cedar_link_resolved = list(cr_course = "SOCI 371")))
  shiny::withReactiveDomain(domain, {
    cedar_schedule_link_restore(
      session, inputs,
      list(list(id = "cr_course", key = "course", type = "select_server", value = "SOC 371")),
      autorun = TRUE, tab_name = "Course Dynamics", run_event = run_event
    )
  })
  domain$flushReact()
  expect_null(shiny::isolate(run_event()))
  inputs$cr_course <- "SOCI 371"
  domain$flushReact()
  expect_equal(shiny::isolate(run_event())$tab_name, "Course Dynamics")
})

test_that("manual and linked runs share one reusable trigger", {
  domain <- shiny::MockShinySession$new()
  inputs <- shiny::reactiveValues(cr_generate_button = 0)
  domain$userData$cedar_link_run <- shiny::reactiveVal(NULL)
  observed <- integer(0)

  shiny::withReactiveDomain(domain, {
    trigger <- cedar_run_trigger(
      inputs, domain, "cr_generate_button", "Course Dynamics"
    )
    shiny::observeEvent(trigger(), {
      observed <<- c(observed, trigger())
    })
  })
  domain$flushReact()
  expect_length(observed, 0)

  inputs$cr_generate_button <- 1
  domain$flushReact()
  expect_equal(observed, 1L)

  domain$userData$cedar_link_run(list(tab_name = "Course Dynamics", nonce = 1))
  domain$flushReact()
  expect_equal(observed, c(1L, 2L))

  domain$userData$cedar_link_run(list(tab_name = "Enrollment", nonce = 2))
  domain$flushReact()
  expect_equal(observed, c(1L, 2L))
})

test_that("run triggers fail when observer wiring drifts from the registry", {
  domain <- shiny::MockShinySession$new()
  domain$userData$cedar_link_run <- shiny::reactiveVal(NULL)
  inputs <- shiny::reactiveValues()

  expect_error(
    shiny::withReactiveDomain(domain, {
      cedar_run_trigger(inputs, domain, "cr_wrong_button", "Course Dynamics")
    }),
    "expected cr_generate_button"
  )
})

test_that("a run button's id is its full id less the module's namespace", {
  domain <- shiny::MockShinySession$new()
  domain$userData$cedar_link_run <- shiny::reactiveVal(NULL)
  inputs <- shiny::reactiveValues()
  # Controls with a prefix of their own inside the module, and controls without.
  shiny::withReactiveDomain(domain, {
    expect_silent(cedar_run_trigger(inputs, domain, "dr_button", "DFW Rates"))
    expect_silent(cedar_run_trigger(inputs, domain, "button", "Graduation"))
    expect_silent(cedar_run_trigger(inputs, domain, "ge_button", "Gen Ed"))
  })
  expect_error(shiny::withReactiveDomain(domain, cedar_run_trigger(inputs, domain, "retention_dashboard-button", "Retention")),
               "expected button")
})

test_that("a page built ahead shows its opening scope, then changes only when it is run", {
  domain <- shiny::MockShinySession$new()
  domain$userData$cedar_link_run <- shiny::reactiveVal(NULL)
  domain$userData$cedar_link_state <- shiny::reactiveVal(NULL)
  inputs <- shiny::reactiveValues(campus = "ABQ", level = "UG", term_type = "fall", button = 0)
  active <- shiny::reactiveVal(FALSE)
  shown <- shiny::withReactiveDomain(domain, {
    run <- cedar_run_trigger(inputs, domain, "button", "Retention")
    cedar_shown_scope(inputs, domain, run, active, c("campus", "level", "term_type"), "Retention")
  })
  domain$flushReact()
  # Nothing until the tab is open and the browser has said which link it opened.
  expect_null(shiny::isolate(shown()))
  active(TRUE)
  domain$flushReact()
  expect_null(shiny::isolate(shown()))
  domain$userData$cedar_link_state(cedar_parse_link_state(""))
  domain$flushReact()
  expect_equal(shiny::isolate(shown()), list(campus = "ABQ", level = "UG", term_type = "fall"))

  # A control changed and not yet run changes nothing; leaving and coming back
  # does not read it either.
  inputs$level <- "GR"
  inputs$campus <- NULL
  active(FALSE); domain$flushReact(); active(TRUE); domain$flushReact()
  expect_equal(shiny::isolate(shown())$level, "UG")

  # The run button reads every control at once; no campus is every campus.
  inputs$button <- 1
  domain$flushReact()
  s <- shiny::isolate(shown())
  expect_equal(names(s), c("campus", "level", "term_type"))
  expect_null(s$campus)
  expect_equal(s$level, "GR")

  # A copied link's run reads the controls it restored; another page's does not.
  inputs$term_type <- "spring"
  domain$userData$cedar_link_run(list(tab_name = "Graduation", nonce = 1))
  domain$flushReact()
  expect_equal(shiny::isolate(shown())$term_type, "fall")
  domain$userData$cedar_link_run(list(tab_name = "Retention", nonce = 2))
  domain$flushReact()
  expect_equal(shiny::isolate(shown())$term_type, "spring")
  expect_error(shiny::withReactiveDomain(domain, cedar_shown_scope(inputs, domain, run, active, c("level", "level"), "Retention")),
               "name each field once")
  expect_error(shiny::withReactiveDomain(domain, cedar_shown_scope(inputs, domain, run, active, "level", "Dept Trends")),
               "No runnable")
})

test_that("a page a link opened waits for the link's scope instead of showing its opening one", {
  domain <- shiny::MockShinySession$new()
  domain$userData$cedar_link_run <- shiny::reactiveVal(NULL)
  domain$userData$cedar_link_state <- shiny::reactiveVal(NULL)
  inputs <- shiny::reactiveValues(campus = "ABQ", college = NULL, level = "UG", button = 0)
  active <- shiny::reactiveVal(TRUE)
  shown <- shiny::withReactiveDomain(domain, {
    run <- cedar_run_trigger(inputs, domain, "button", "Graduation")
    cedar_shown_scope(inputs, domain, run, active, c("campus", "college", "level"), "Graduation")
  })
  domain$userData$cedar_link_state(cedar_parse_link_state("?tab=graduation&autorun=true&level=GR"))
  domain$flushReact()
  # The opening scope would close the overlay the link opened on the wrong view.
  expect_null(shiny::isolate(shown()))
  inputs$level <- "GR"
  domain$userData$cedar_link_run(list(tab_name = "Graduation", nonce = 1))
  domain$flushReact()
  expect_equal(shiny::isolate(shown())$level, "GR")

  # A link that does not run, or names another page, leaves the opening read.
  for (search in c("?tab=graduation&level=GR", "?tab=retention&autorun=true")) {
    domain$userData$cedar_link_state <- shiny::reactiveVal(NULL)
    opened <- shiny::withReactiveDomain(domain, {
      cedar_shown_scope(inputs, domain, function() NULL, active, c("campus", "college", "level"), "Graduation")
    })
    domain$userData$cedar_link_state(cedar_parse_link_state(search))
    domain$flushReact()
    expect_equal(shiny::isolate(opened())$level, "GR", info = search)
  }
})

test_that("Degree Explorer restores a single degree and starting points without a run button", {
  spec <- CEDAR_SHARE_SPECS[["Degree Explorer"]]
  expect_null(spec$run)
  expect_equal(spec$fields, c("catalog_id", "math_start", "english_start", "start_season"))
  state <- cedar_parse_link_state("?tab=degree-explorer&catalog_id=biology-bs-2026&math_start=algebra&english_start=stretch")
  expect_equal(cedar_link_value(state, "Degree Explorer", "math_start"), "algebra")
})

test_that("a Graduation link carries the tab it was copied from", {
  spec <- CEDAR_SHARE_SPECS[["Graduation"]]
  state <- cedar_parse_link_state(paste0("?", cedar_share_query(spec$slug, list(campus = "ABQ", view = "credits"))))
  expect_equal(cedar_link_tab(state, "Graduation", "view", GRADUATION_VIEWS), "credits")
  # The controller has nothing to write or wait for: an item here would hold
  # the link's run until the tab reported a value.
  expect_null(cedar_restore_item(spec, state$query, "view"))
  expect_equal(cedar_restore_item(spec, state$query, "campus")$value, "ABQ")

  # A link with no tab names none; a tab the page does not have is told apart;
  # another page's link names no Graduation tab.
  expect_null(cedar_link_tab(cedar_parse_link_state("?tab=graduation"), "Graduation", "view", GRADUATION_VIEWS))
  expect_true(is.na(cedar_link_tab(cedar_parse_link_state("?tab=graduation&view=gone"), "Graduation", "view",
                                   GRADUATION_VIEWS)))
  expect_null(cedar_link_tab(cedar_parse_link_state("?tab=retention&view=credits"), "Graduation", "view",
                             GRADUATION_VIEWS))
})

test_that("a Course Dynamics link names the open tab, or the one inside Downstream", {
  expect_equal(course_dynamics_view("Passing", "coming_back"), "passing")
  expect_equal(course_dynamics_view("Downstream", "glance"), "downstream")
  expect_equal(course_dynamics_view("Downstream", NULL), "downstream")
  expect_equal(course_dynamics_view("Downstream", "coming_back"), "coming-back")
  expect_null(course_dynamics_view(NULL))
  # A tab added to the page and not to the list is an error, never a wrong link.
  expect_error(course_dynamics_view("A New Tab"), "no one value")
})

test_that("linked server select reads the shared parsed state", {
  state <- cedar_parse_link_state(
    "?tab=course-dynamics&autorun=true&course=CHEM%201215L"
  )

  expect_equal(
    cedar_link_value(state, "Course Dynamics", "course"),
    "CHEM 1215L"
  )

  other_tab <- cedar_parse_link_state(
    "?tab=enrollment&autorun=true&course=CHEM%201215L"
  )
  expect_null(cedar_link_value(other_tab, "Course Dynamics", "course"))
})


# =============================================================================
# Error Handling Tests
# =============================================================================

test_that("load_funcs() fails gracefully with bad path", {
  source(file.path(getwd(), "../../R/trunk/load-funcs.R"))

  # Should error with a clear message when path is invalid

  before <- getOption("cedar.base_dir")
  expect_error(
    load_funcs("/nonexistent/path"),
    "File not found"
  )
  # A refused path leaves the recorded base alone: build_student_terms() and
  # every other default read of the mapping files resolves against it later
  # in the suite, and once pointed it at /nonexistent/path.
  expect_identical(getOption("cedar.base_dir"), before)
})
