# Running the Low Enrollment module server (R/modules/low-enrollment.R).
# load_funcs() leaves module files out, so a test sources its own copy and
# stubs what the server calls: the run itself, the notifications it shows, the
# link trigger (which needs cedar_link_server() on a root session) and the
# logging and timing a run reports.

# `record` is an environment the stubs write to: `runs` counts the calls that
# reached build_low_enrollment_page(), `notices` collects what a reader was
# shown. `run` is what build_low_enrollment_page() does when it is reached;
# the default treats reaching it as the failure.
low_enrollment_module_env <- function(record, run = NULL) {
  env <- new.env(parent = globalenv())
  sys.source(file.path(cedar_base_dir, "R", "modules", "low-enrollment.R"), envir = env)
  env$build_low_enrollment_page <- function(...) {
    record$runs <- record$runs + 1L
    if (is.function(run)) return(run(...))
    stop("the run should not have been reached")
  }
  env$showNotification <- function(ui, ...) {
    record$notices <- c(record$notices, as.character(ui))
    invisible(NULL)
  }
  env$cedar_run_trigger <- function(input, session, input_id, spec_title) {
    shiny::reactive(input[[input_id]])
  }
  env$cedar_copy_url_observer <- function(...) invisible(NULL)
  env$log_report_generation <- function(...) invisible(NULL)
  env$start_report_timer <- function(...) 0
  env$end_report_timer <- function(...) 0
  env$signal_load_complete <- function(...) invisible(NULL)
  env
}

# A fresh record for one module run.
low_enrollment_module_record <- function(runs = 0L) {
  record <- new.env()
  record$runs <- runs
  record$notices <- character(0)
  record
}

# The error_handler a module server is given: an error that escapes the run
# lands in the same record as a notification, marked, so a test can tell a
# sentence a reader can act on from a stop they cannot.
low_enrollment_module_error_handler <- function(record) {
  function(e, context, notification_id = NULL) {
    record$notices <- c(record$notices, paste("ERROR", conditionMessage(e)))
  }
}
