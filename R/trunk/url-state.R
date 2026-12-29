# Shareable-URL round-trip: one registry + helpers that BOTH build copy-links and
# restore them, so the two directions can never drift. Replaces the former
# hand-maintained tab_prefixes / button_overrides maps that lived in server.R
# (whose drift is exactly what silently broke the Waitlists deep link).
#
# Each CEDAR_SHARE_SPECS entry is keyed by the exact navbar tab title and
# describes that tab's deep-link contract:
#   slug    — the ?tab= value (must also exist in CEDAR_TAB_SLUGS below).
#   prefix  — fully-namespaced input prefix. An input's id is paste0(prefix, sep, key).
#             Short-prefixed modules use e.g. "waitlist-wl"; a module whose inputs
#             are bare under its namespace (headcount) uses just "headcount".
#   sep     — separator between prefix and key: "_" for short-prefixed modules,
#             "-" for bare-under-namespace modules.
#   run     — input id (relative to prefix) whose ordinary server-side run
#             trigger also consumes autorun events.
#   fields  — URL keys this tab accepts, in restoration order. Only declared
#             fields are restored; this is both the public link schema and the
#             dependency order for cascading controls (campus before dept).
#   types   — named list of per-key RESTORE overrides, for exceptions only. Keys
#             not listed default to a client-side select/selectize input.
#             Recognized types:
#               "select"        (default) client selectize/selectInput
#               "select_server" server-side selectize — restored by the owning
#                               module through cedar_linked_server_selectize();
#                               the controller waits but never writes it
#               "numeric"       numericInput
#               "checkbox"      checkboxInput
#               "checkbox_group" checkboxGroupInput (comma-separated values)
#               "slider"        sliderInput
#               "radio"         radioButtons
#               "text"          textInput
#               "tab"           a tab inside the page — opened by the owning
#                               module through cedar_linked_tab(); the
#                               controller neither writes nor waits for it,
#                               because a tabset drawn with a page's result
#                               does not exist while the fields are restored
#   aliases — optional named list mapping a legacy URL param name to its input key
#             (e.g. headcount's short "conc" -> "concentration").
#
# Tabs that support deep-link RESTORE but have no copy button (Dept Dashboard,
# Dept Trends) are listed too, so a hand-crafted URL
# keeps working exactly as before.

CEDAR_SHARE_SPECS <- list(
  "Degree Explorer" = list(
    slug = "degree-explorer", prefix = "degree_explorer-dx", sep = "_", run = NULL,
    fields = c("catalog_id", "math_start", "english_start", "start_season")
  ),
  # A Degree Explorer map with unsettled issues links here, set to its
  # program by id (catalog_issue_map_note()). Nothing to run: the list follows
  # its controls.
  "Catalog Issues" = list(
    slug = "catalog-issues", prefix = "catalog_review-issues", sep = "-", run = NULL,
    fields = "program"
  ),
  "Open Seats" = list(
    slug = "open-seats", prefix = "seatfinder-sf", sep = "_", run = "button",
    fields = c("campus", "college", "dept", "term", "pt", "im", "level"),
    overlay = "seatfinder-loading-overlay"
  ),
  "DFW Rates" = list(
    slug = "dfw-rates", prefix = "dfw_rates-dr", sep = "_", run = "button",
    fields = c("term_type", "campus", "college", "from_term", "to_term"),
    overlay = "dfw_rates-load-loading-overlay"
  ),
  "Repeated Courses" = list(
    slug = "repeated-courses", prefix = "repeated_courses-rc", sep = "_", run = "button",
    fields = c("term_type", "campus", "college", "dept"),
    types = list(term_type = "radio"),
    overlay = "repeated_courses-load-loading-overlay"
  ),
  "Course Formats" = list(
    slug = "course-formats", prefix = "course_formats-cf", sep = "_", run = "button",
    fields = c("level", "term_type", "campus", "college", "from_term", "to_term", "axis"),
    overlay = "course_formats-load-loading-overlay"
  ),
  "Drops" = list(
    slug = "drops", prefix = "drops-dp", sep = "_", run = "button",
    fields = c("term_type", "campus", "from_term", "to_term", "by", "who"),
    overlay = "drops-load-loading-overlay"
  ),
  "Course Pairs" = list(
    slug = "course-pairs", prefix = "course_pairs-cp", sep = "_", run = "button",
    fields = c("students", "term_type", "campus"),
    overlay = "course_pairs-load-loading-overlay"
  ),
  # Retention and Graduation's controls carry no prefix of their own: the
  # module's namespace is the prefix, and their run button is "button".
  "Retention" = list(
    slug = "retention", prefix = "retention_dashboard", sep = "-", run = "button",
    fields = c("campus", "college", "level", "term_type"),
    types = list(term_type = "radio"),
    overlay = "retention_dashboard-load-loading-overlay"
  ),
  "Holds" = list(
    slug = "holds", prefix = "holds", sep = "-", run = "button",
    fields = c("college", "view"),
    types = list(view = "tab"),
    overlay = "holds-leaving-load-loading-overlay"
  ),
  "Graduation" = list(
    slug = "graduation", prefix = "graduation", sep = "-", run = "button",
    fields = c("campus", "college", "level", "view"),
    types = list(view = "tab"),
    overlay = "graduation-load-loading-overlay"
  ),
  "College" = list(
    slug = "college", prefix = "college-cp", sep = "_", run = "button",
    fields = c("college", "term", "part", "level", "min_impacted", "pct_sd", "chronic_fill_rate", "min_wait",
               "min_sat_terms"),
    overlay = "college-load-loading-overlay",
    types = list(min_impacted = "numeric", pct_sd = "numeric", chronic_fill_rate = "numeric",
                 min_wait = "numeric", min_sat_terms = "numeric")
  ),
  "Cancellations" = list(
    slug = "cancellations", prefix = "cancellations-cn", sep = "_", run = "button",
    fields = c("campus", "college", "dept", "term", "pt", "im", "level"),
    overlay = "cancellations-loading-overlay"
  ),
  "Low Enrollment" = list(
    slug = "low-enrollment", prefix = "low_enrollment-le", sep = "_", run = "button",
    fields = c("campus", "college", "dept", "term", "pt", "im", "level",
               "threshold_lower", "threshold_upper", "threshold_split", "threshold_grad",
               "min_enrl"),
    overlay = "low_enrollment-loading-overlay",
    types = list(threshold_lower = "numeric", threshold_upper = "numeric",
                 threshold_split = "numeric", threshold_grad = "numeric",
                 min_enrl = "numeric")
  ),
  "Waitlists" = list(
    slug = "waitlists", prefix = "waitlist-wl", sep = "_", run = "button",
    fields = c("campus", "college", "dept", "level", "term", "pt", "course"),
    overlay = "waitlist-loading-overlay",
    types = list(course = "select_server")
  ),
  # Headcount is deliberately NOT deep-linkable in 1.0. Its six filters cascade
  # (college -> dept -> major/minor/concentration), so restoring them all at once
  # races the dependent updateSelectizeInput calls and can leave the table showing
  # data that does not match the filter labels. A partial restore is worse than
  # none, so there is no spec and no copy-URL button (see R/modules/headcount.R).
  # Revisit in 1.1 by restoring the cascade level-by-level rather than in one pass.
  "Enrollment" = list(
    slug = "enrollment", prefix = "enrl", sep = "_", run = "button",
    fields = c("campus", "college", "dept", "term", "pt", "level", "course"),
    overlay = "enrl-loading-overlay",
    types = list(course = "select_server")
  ),

  # Top-level tabs (not modules): their buttons and inputs are unnamespaced.
  "Dept Dashboard"      = list(
    slug = "dept-dashboard", prefix = "dashboard", sep = "_", run = "button",
    fields = c("campus", "dept", "term"),
    overlay = "dashboard-loading-overlay"
  ),
  "Course Dynamics"     = list(
    slug = "course-dynamics", prefix = "cr", sep = "_", run = "generate_button",
    fields = c("campus", "course", "view"),
    overlay = "cr-loading-overlay",
    types = list(course = "select_server", view = "tab")
  ),
  "Gen Ed"              = list(
    slug = "gen-ed", prefix = "gen_ed-ge", sep = "_", run = "button",
    fields = c("campus", "college", "from_term", "to_term", "term_type", "dept", "gen_ed_area"),
    overlay = "gen_ed-loading-overlay",
    types = list(term_type = "checkbox_group")
  ),

  # Dept Trends has NO run button — selecting a department fires the analysis
  # (observeEvent(input$dept) in R/modules/dept-trends.R), and the "Reload"
  # button only appears after data has loaded. So `run` is NULL: restoring
  # ?dept= is itself the trigger. cedar_restore_from_query() guards the autorun
  # click on !is.null(spec$run), so no button is clicked.
  #
  # This entry previously read prefix = "dr" — a leftover from the retired
  # legacy Rmd Dept Report. The module is namespaced "dept_trends", so no
  # `dr_*` input has existed since 2026-07-26 and the deep link silently
  # restored nothing.
  "Dept Trends"         = list(
    slug = "dept-trends", prefix = "dept_trends", sep = "-", run = NULL,
    fields = c("campus", "dept")
  )
)

# ── ?tab= slug vocabulary — the public URL contract ─────────────────────────
#
# ONE source for slug -> navbar tab title. Three places consume it:
#   1. ui.R's DOM-ready script (switches tabs before Shiny connects)
#   2. server.R's tab resolution (drives restore + autorun)
#   3. CEDAR_SHARE_SPECS above (builds copy-links)
# These were hand-maintained copies that drifted — the same failure mode that
# silently broke the Waitlists deep link and the Dept Trends one.
#
# THIS TABLE IS APPEND-ONLY. Shared links, bookmarks, and emailed URLs outlive
# any rename, so a slug that has ever shipped must keep resolving forever.
# To rename a tab: add the new slug, keep the old one pointing at the same
# title, and change CEDAR_CANONICAL_SLUGS below so new copy-links use the new
# name. Never delete a row.
CEDAR_TAB_SLUGS <- c(
  # canonical
  "home"               = "Home",
  "dept-dashboard"     = "Dept Dashboard",
  "dept-trends"        = "Dept Trends",
  "enrollment"         = "Enrollment",
  "headcount"          = "Headcount",
  "course-dynamics"    = "Course Dynamics",
  "gen-ed"             = "Gen Ed",
  "degree-explorer"    = "Degree Explorer",
  "catalog-issues"     = "Catalog Issues",    # Admin; Pathways until 2026-12-21 (Catalog Readings until 2026-12), Admin's Catalog Review before that
  "pathways"           = "Student Pathways",  # the Pathways menu's first page (was its own tab)
  "open-seats"         = "Open Seats",
  "waitlists"          = "Waitlists",
  "projections"        = "Projections",
  "low-enrollment"     = "Low Enrollment",  # its own page since 2026-11; was a sub-tab of Enrollment
  "cancellations"      = "Cancellations",
  "dfw-rates"          = "DFW Rates",
  "repeated-courses"   = "Repeated Courses",
  "course-formats"     = "Course Formats",
  "course-pairs"       = "Course Pairs",
  "drops"              = "Drops",
  "retention"          = "Retention",
  "graduation"         = "Graduation",
  "college"            = "College",
  "holds"              = "Holds",
  "data-usage"         = "Data & Usage",
  "changelog"          = "Changelog",
  "card-gallery"       = "Card Gallery",

  # legacy aliases — permanent, never removed
  "cedar"              = "Home",            # original landing slug
  "dashboard"          = "Dept Dashboard",
  "data"               = "Data & Usage",
  "department-profile" = "Dept Trends",     # pre-2026-07 name for Dept Trends
  "first-year"         = "Retention",       # its own page for four days in 2026-11; its sections are on Retention
  "catalog-readings"   = "Catalog Issues",  # the page's name until 2026-12
  "catalog-review"     = "Catalog Issues"   # the page's name in Admin until 2026-11, for anyone who types it
)

# Course Dynamics' tabs, by the value a link names one with
# (?tab=course-dynamics&view=coming-back): the tab, and for a tab inside
# Downstream, which one. "downstream" is Downstream on its first, At a Glance.
COURSE_DYNAMICS_VIEWS <- list(
  "overview"      = c(tab = "Overview"),
  "topics"        = c(tab = "Topics"),
  "section-plan"  = c(tab = "Section Plan"),
  "other-courses" = c(tab = "Other Courses"),
  "rollcall"      = c(tab = "Rollcall"),
  "passing"       = c(tab = "Passing"),
  "downstream"    = c(tab = "Downstream", inside = "glance"),
  "coming-back"   = c(tab = "Downstream", inside = "coming_back"),
  "non-takers"    = c(tab = "Downstream", inside = "non_takers"),
  "next-courses"  = c(tab = "Downstream", inside = "next_courses")
)

# The link value of the Course Dynamics tab that is open. NULL before the
# browser has said which is.
course_dynamics_view <- function(tab, inside = NULL) {
  if (is.null(tab)) return(NULL)
  open <- vapply(COURSE_DYNAMICS_VIEWS, function(view) {
    identical(view[["tab"]], tab) && (!"inside" %in% names(view) || identical(view[["inside"]], inside %||% "glance"))
  }, logical(1))
  if (sum(open) != 1L) {
    stop("[url-state.R] COURSE_DYNAMICS_VIEWS has no one value for the tab ", tab, " / ", inside, call. = FALSE)
  }
  names(which(open))
}

# Slug a tab's own copy-URL button should emit. Derived from CEDAR_SHARE_SPECS
# so a tab can never advertise a slug it cannot restore.
CEDAR_CANONICAL_SLUGS <- vapply(CEDAR_SHARE_SPECS, function(s) s$slug, character(1))

CEDAR_AUTORUN_OVERLAYS <- local({
  specs <- Filter(function(spec) !is.null(spec$overlay), CEDAR_SHARE_SPECS)
  stats::setNames(
    vapply(specs, function(spec) spec$overlay, character(1)),
    vapply(specs, function(spec) spec$slug, character(1))
  )
})

# Resolve any ?tab= value (case-insensitive) to a navbar tab title, or NULL for
# an unrecognized slug. Must never error: this runs on whatever a user pasted
# into the address bar, and `[[` on a named vector throws for a missing name.
cedar_tab_from_slug <- function(slug) {
  if (is.null(slug) || length(slug) != 1 || is.na(slug) || !nzchar(slug)) return(NULL)
  key <- tolower(slug)
  if (!key %in% names(CEDAR_TAB_SLUGS)) return(NULL)
  unname(CEDAR_TAB_SLUGS[[key]])
}

# Build a "tab=<slug>&autorun=true&k=v&..." query string from a named list of
# key -> input value(s). NULL/empty values are dropped, multiple values are
# comma-joined, and every value is URL-encoded (parseQueryString decodes on the
# way back, so this is a no-op for plain codes and safe for names with spaces/&).
cedar_share_query <- function(slug, values, autorun = TRUE) {
  parts <- paste0("tab=", slug)
  if (autorun) parts <- c(parts, "autorun=true")
  for (k in names(values)) {
    v <- values[[k]]
    if (!is.null(v) && length(v) > 0 && any(nzchar(as.character(v)))) {
      parts <- c(parts, paste0(
        k, "=",
        paste(utils::URLencode(as.character(v), reserved = TRUE), collapse = ",")
      ))
    }
  }
  paste(parts, collapse = "&")
}

# Standard copy-URL wiring. Call once in a module (or top-level) server.
#   copy_id    — the copy button's input id (relative to the caller's namespace).
#   values_fn  — function() returning the named list of key -> input value(s).
#   slug       — the ?tab= slug, or a function() computing it (Enrollment varies
#                its slug by active sub-tab). If NULL, taken from spec_title.
#   spec_title — registry key to source the slug from when `slug` is NULL.
#   button_id  — DOM id used for the green-flash feedback; defaults to the
#                link menu's toggle, session$ns(copy_id) + "_menu". Pass
#                explicitly for top-level (non-module) buttons whose id must
#                stay unnamespaced.
# The link menu's second item (cedar_link_menu(), input `<copy_id>_home`) sends
# the same link to be kept as this browser's start page, named by its tab and
# the values it carries.
cedar_copy_url_observer <- function(input, session, copy_id, values_fn,
                                    slug = NULL, spec_title = NULL, button_id = NULL) {
  if (is.null(slug) && !is.null(spec_title)) slug <- CEDAR_SHARE_SPECS[[spec_title]]$slug
  if (is.null(button_id)) button_id <- session$ns(paste0(copy_id, "_menu"))
  send <- function(action) {
    this_slug <- if (is.function(slug)) slug() else slug
    values <- values_fn()
    session$sendCustomMessage("copy_cedar_url", list(
      queryStr = cedar_share_query(this_slug, values),
      buttonId = button_id,
      action = action,
      label = cedar_start_page_label(this_slug, values)
    ))
  }
  observeEvent(input[[copy_id]], send("copy"), ignoreInit = TRUE)
  observeEvent(input[[paste0(copy_id, "_home")]], {
    send("home")
    shiny::showNotification("This view is now your start page in this browser.", type = "message",
                            duration = 4, session = session)
  }, ignoreInit = TRUE)
}

# A start page's name for Home: its tab and the values its link carries.
cedar_start_page_label <- function(slug, values) {
  tab <- cedar_tab_from_slug(slug) %||% slug
  shown <- unlist(lapply(names(values) %||% rep("", length(values)), function(key) {
    v <- as.character(values[[key]])
    v <- v[!is.na(v) & nzchar(v)]
    # A term reads as its name ("Fall 2026"), never its code.
    if (grepl("term$", key)) v <- vapply(v, function(t) if (grepl("^[0-9]{6}$", t)) fmt_term(as.integer(t)) else t,
                                          character(1), USE.NAMES = FALSE)
    if (length(v)) paste(v, collapse = ", ") else NULL
  }), use.names = FALSE)
  paste(c(tab, shown), collapse = " \u00b7 ")
}

# The browser sends the original query string only after all CEDAR link message
# handlers exist. This one event is the authoritative start of restoration; it
# replaces timing assumptions around clientData$url_search and DOM readiness.
cedar_parse_link_state <- function(search) {
  search <- as.character(search %||% "")
  query <- shiny::parseQueryString(search)
  slug <- tolower(query$tab %||% "")
  list(
    search = search,
    query = query,
    tab_name = cedar_tab_from_slug(slug) %||% query$tab %||% NULL
  )
}

cedar_link_server <- function(input, session) {
  link_state <- shiny::reactiveVal(NULL)
  link_run <- shiny::reactiveVal(NULL)
  session$userData$cedar_link_state <- link_state
  session$userData$cedar_link_run <- link_run

  shiny::observeEvent(input$cedar_link_bootstrap, {
    payload <- input$cedar_link_bootstrap
    search <- if (is.list(payload)) payload$search else payload
    link_state(cedar_parse_link_state(search))
  }, once = TRUE, priority = 200)

  shiny::observeEvent(link_state(), {
    state <- link_state()
    cedar_restore_from_query(
      session, input, state$query, state$tab_name,
      run_event = link_run
    )
  }, once = TRUE, priority = -100)

  invisible(link_state)
}

# Return one event source for a tab's ordinary run observer. Manual button
# presses and a completed deep-link restore both increment the same signal, so
# report code has one entry point and URL handling never has to synthesize a DOM
# click. Module sessions resolve their root session through rootScope().
cedar_run_trigger <- function(input, session, input_id, spec_title) {
  spec <- CEDAR_SHARE_SPECS[[spec_title]]
  if (is.null(spec) || is.null(spec$run)) {
    stop("No runnable CEDAR link spec for: ", spec_title)
  }
  # The button's id inside its module: the full id less the module's
  # namespace ("dfw_rates-dr_button" is dr_button; "retention_dashboard-button",
  # a page whose controls carry no prefix of their own, is button).
  expected_id <- sub(".*-", "", paste0(spec$prefix, spec$sep %||% "_", spec$run))
  if (!identical(input_id, expected_id)) {
    stop(
      "Run input does not match CEDAR_SHARE_SPECS for ", spec_title,
      ": expected ", expected_id, ", got ", input_id
    )
  }

  root_session <- if (is.function(session$rootScope)) session$rootScope() else session
  link_run <- root_session$userData$cedar_link_run
  if (!is.function(link_run)) {
    stop("cedar_link_server() must be installed before run triggers")
  }

  signal <- shiny::reactiveVal(NULL)
  counter <- 0L
  emit <- function() {
    counter <<- counter + 1L
    signal(counter)
  }
  shiny::observeEvent(input[[input_id]], {
    emit()
  }, ignoreInit = TRUE, priority = 100)
  shiny::observeEvent(link_run(), {
    event <- link_run()
    if (!is.null(event) && identical(event$tab_name, spec_title)) {
      emit()
    }
  }, priority = 100)

  signal
}

# TRUE when a link's query asks a page with a run button to run once its
# fields are restored.
cedar_link_autoruns <- function(query, spec) {
  identical(tolower(query$autorun %||% ""), "true") && !is.null(spec$run)
}

# The scope a page with a run button and a result built ahead shows (DFW Rates,
# Retention, Graduation). It is the controls as they stand when the tab first
# opens, which is the scope built at start, then the controls as they stand at
# each run: a press of the run button or a copied link's run, both from
# cedar_run_trigger(). A control changed and not run changes nothing, so
# setting campus, then level, is one rebuild. When a link opened this page and
# will run it, the opening read is skipped: the page waits for the link's
# scope, behind the overlay the link opened.
#   run         cedar_run_trigger() output.
#   active      reactive: TRUE while the tab is open.
#   fields      the local input ids the scope reads.
#   spec_title  the page's CEDAR_SHARE_SPECS title.
# Returns a reactive list named by `fields` (a control holding nothing is
# NULL), or NULL until the page has a scope.
cedar_shown_scope <- function(input, session, run, active, fields, spec_title) {
  if (!length(fields) || anyDuplicated(fields)) stop("cedar_shown_scope(): name each field once")
  spec <- CEDAR_SHARE_SPECS[[spec_title]]
  if (is.null(spec) || is.null(spec$run)) stop("No runnable CEDAR link spec for: ", spec_title)
  root_session <- if (is.function(session$rootScope)) session$rootScope() else session
  link_state <- root_session$userData$cedar_link_state
  if (!is.function(link_state)) stop("cedar_link_server() must be installed before cedar_shown_scope()")

  shown <- shiny::reactiveVal(NULL)
  read <- function() shiny::isolate(stats::setNames(lapply(fields, function(f) input[[f]]), fields))
  shiny::observe({
    # Until the browser has said which link it opened, the page cannot tell.
    if (!isTRUE(active()) || is.null(link_state())) return()
    state <- link_state()
    linked <- identical(state$tab_name, spec_title) && cedar_link_autoruns(state$query, spec)
    if (is.null(shiny::isolate(shown())) && !linked) shown(read())
  })
  shiny::observeEvent(run(), shown(read()))
  shown
}

cedar_link_value <- function(state, spec_title, key) {
  if (is.null(state)) return(NULL)
  spec <- CEDAR_SHARE_SPECS[[spec_title]]
  if (is.null(spec) || !identical(state$tab_name, spec_title)) return(NULL)

  raw <- state$query[[key]]
  if (is.null(raw)) {
    aliases <- spec$aliases %||% list()
    legacy <- names(aliases)[vapply(aliases, identical, logical(1), key)]
    legacy <- legacy[legacy %in% names(state$query)]
    if (length(legacy) > 0) raw <- state$query[[legacy[[1]]]]
  }
  if (is.null(raw) || !nzchar(raw)) return(NULL)
  unlist(strsplit(raw, ",", fixed = TRUE), use.names = FALSE)
}

# Initialize a server-side selectize exactly once, after the shared link state
# arrives. Linked sessions initialize directly to the declared value; ordinary
# sessions initialize empty. This avoids racing an unselected choices update
# against a later selected update in the browser.
#   resolve   optional: a function of the link's values giving the choices'
#             own values for them, for a box whose links may carry a value it
#             no longer lists (a course's earlier number, in a link copied
#             before the box listed current numbers only). The resolved value
#             is kept on the root session (`cedar_link_resolved`, by the box's
#             full id): the link's run waits for the box to hold it
#             (cedar_schedule_link_restore()), and a page that refills the
#             box's choices keeps it selected until it arrives.
cedar_linked_server_selectize <- function(session, root_session, input_id, choices,
                                          spec_title, key, resolve = NULL) {
  link_state <- root_session$userData$cedar_link_state
  if (!is.function(link_state)) {
    stop("cedar_link_server() must be installed before linked selectizes")
  }

  shiny::observeEvent(link_state(), {
    selected <- cedar_link_value(link_state(), spec_title, key)
    if (!is.null(resolve) && !is.null(selected)) {
      selected <- resolve(selected)
      resolved <- root_session$userData$cedar_link_resolved %||% list()
      resolved[[session$ns(input_id)]] <- selected
      root_session$userData$cedar_link_resolved <- resolved
    }
    shiny::updateSelectizeInput(
      session, input_id, choices = choices,
      selected = selected %||% character(0), server = TRUE
    )
  }, once = TRUE, priority = 100)

  invisible()
}

# The tab inside a page that a link names (a "tab" field), as one of the
# page's own tab names. NULL when the link names none; NA when it names a tab
# the page does not have (one since renamed), which the caller says.
cedar_link_tab <- function(state, spec_title, key, tabs) {
  value <- cedar_link_value(state, spec_title, key)
  if (is.null(value)) return(NULL)
  # cedar_link_value() splits on commas; a tab's name is one value.
  value <- paste(value, collapse = ",")
  if (value %in% tabs) value else NA_character_
}

# Hand a page's module the tab its link names, once, when the link state
# arrives: before the link's run, so a tabset drawn with the result opens on
# it. `open` takes the tab's name; a module whose tabset is drawn later passes
# the value it draws the tabset from. A link naming a tab the page does not
# have opens the page as usual and says so.
cedar_linked_tab <- function(session, spec_title, key, tabs, open) {
  root_session <- if (is.function(session$rootScope)) session$rootScope() else session
  link_state <- root_session$userData$cedar_link_state
  if (!is.function(link_state)) {
    stop("cedar_link_server() must be installed before cedar_linked_tab()")
  }

  shiny::observeEvent(link_state(), {
    tab <- cedar_link_tab(link_state(), spec_title, key, tabs)
    if (is.null(tab)) return()
    if (is.na(tab)) {
      shiny::showNotification(
        paste0("This link names a tab that ", spec_title, " does not have. The page opens on its first tab."),
        type = "warning", duration = 8, session = session
      )
      return()
    }
    open(tab)
  }, once = TRUE, priority = 100)

  invisible()
}

cedar_restore_values_match <- function(actual, expected) {
  if (is.null(actual)) return(FALSE)
  actual <- as.character(unlist(actual, use.names = FALSE))
  expected <- as.character(unlist(expected, use.names = FALSE))
  length(actual) == length(expected) && setequal(actual, expected)
}

cedar_restore_item <- function(spec, query, key) {
  raw <- query[[key]]
  if (is.null(raw)) {
    aliases <- spec$aliases %||% list()
    legacy <- names(aliases)[vapply(aliases, identical, logical(1), key)]
    legacy <- legacy[legacy %in% names(query)]
    if (length(legacy) > 0) raw <- query[[legacy[[1]]]]
  }
  if (is.null(raw) || !nzchar(raw)) return(NULL)

  values <- unlist(strsplit(raw, ",", fixed = TRUE), use.names = FALSE)
  type <- (spec$types %||% list())[[key]] %||% "select"
  # A tab is its module's to open (cedar_linked_tab()): an item here would be
  # waited for, and a tabset not yet drawn never reports a value, so the
  # link's run would never start.
  if (identical(type, "tab")) return(NULL)
  if (identical(type, "numeric")) {
    values <- suppressWarnings(as.numeric(values[[1]]))
    if (is.na(values)) return(NULL)
  } else if (identical(type, "slider")) {
    values <- suppressWarnings(as.numeric(values))
    if (any(is.na(values))) return(NULL)
  } else if (identical(type, "checkbox")) {
    values <- tolower(values[[1]]) %in% c("true", "1", "yes", "t")
  }

  list(
    id = paste0(spec$prefix, spec$sep %||% "_", key),
    key = key,
    type = type,
    value = values
  )
}

cedar_apply_restore_item <- function(session, item) {
  switch(item$type,
    "select_server" = invisible(),
    "numeric" = shiny::updateNumericInput(session, item$id, value = item$value),
    "checkbox" = shiny::updateCheckboxInput(session, item$id, value = item$value),
    "checkbox_group" = shiny::updateCheckboxGroupInput(session, item$id, selected = item$value),
    "slider" = shiny::updateSliderInput(session, item$id, value = item$value),
    "radio" = shiny::updateRadioButtons(session, item$id, selected = item$value[[1]]),
    "text" = shiny::updateTextInput(session, item$id, value = item$value[[1]]),
    shiny::updateSelectizeInput(session, item$id, selected = item$value)
  )
}

# Restore one declared field at a time. Running at low priority lets a tab's own
# dependency observers (for example campus -> department choices) process each
# field before the next is applied. Autorun publishes one server-side run event
# only after every restored value has round-tripped to the server.
cedar_schedule_link_restore <- function(session, input, items, autorun = FALSE,
                                        tab_name = NULL,
                                        run_event = NULL) {
  item_index <- shiny::reactiveVal(1L)
  restore_observer <- NULL
  restore_observer <- shiny::observe({
    i <- item_index()
    if (i <= length(items)) {
      item <- items[[i]]
      # A box whose module resolved the link's value (a course's earlier
      # number: cedar_linked_server_selectize(resolve =)) holds the resolved one.
      expected <- session$userData$cedar_link_resolved[[item$id]] %||% item$value
      if (cedar_restore_values_match(input[[item$id]], expected)) {
        item_index(i + 1L)
      } else {
        cedar_apply_restore_item(session, item)
      }
      return()
    }

    restore_observer$destroy()
    if (isTRUE(autorun) && is.function(run_event)) {
      run_event(list(tab_name = tab_name, nonce = as.numeric(Sys.time())))
    }
  }, priority = -100)

  invisible()
}

cedar_restore_from_query <- function(session, input, query, tab_name,
                                     run_event = NULL) {
  if (is.null(tab_name) || length(tab_name) != 1 || is.na(tab_name) ||
      !nzchar(tab_name) || !tab_name %in% names(CEDAR_SHARE_SPECS)) {
    return(invisible())
  }
  spec <- CEDAR_SHARE_SPECS[[tab_name]]

  items <- Filter(Negate(is.null), lapply(spec$fields %||% character(0), function(key) {
    cedar_restore_item(spec, query, key)
  }))
  autorun <- cedar_link_autoruns(query, spec)
  cedar_schedule_link_restore(
    session, input, items, autorun,
    tab_name = tab_name, run_event = run_event
  )
}
