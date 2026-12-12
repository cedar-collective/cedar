# What the tests in test-data-update-pipeline.R share: builders, option lists, constants.

# The script's fetch step, run on its own against a stand-in `docker` on the
# PATH. `compose ... run` behaves as `fetch` says (a shell snippet: the
# stand-in's stdout is mrgather's); `rm -f` records the container it was asked
# to remove and ends the running fetch, as removing the container does; `ps`
# lists the fetch containers `running` names and records what it was asked.
run_fetch_step <- function(files = character(0), fetch = "exit 0", today = "20261020",
                           time_limit = 60L, reports = c("cl", "desr"), running = character(0)) {
  script <- readLines("../../scripts/update-data.sh", warn = FALSE)
  first <- grep("^report_file_glob\\(\\) \\{", script)
  last <- grep("^# ── Step 2: Parse raw data", script)
  stopifnot(length(first) == 1L, length(last) == 1L)
  block <- paste(script[first:(last - 1L)], collapse = "\n")
  root <- tempfile("mrgather fetch ")
  downloads <- file.path(root, "downloads")
  bin <- file.path(root, "bin")
  dir.create(downloads, recursive = TRUE)
  dir.create(bin)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  file.create(file.path(downloads, files))
  writeLines(running, file.path(root, "running"))
  docker <- file.path(bin, "docker")
  writeLines(c(
    "#!/usr/bin/env bash",
    'if [[ "$1" == "ps" ]]; then',
    '  echo "$*" > "$FAKE_ROOT/ps.args"',
    '  cat "$FAKE_ROOT/running"',
    "  exit 0",
    "fi",
    'if [[ "$1" == "rm" ]]; then',
    '  echo "$3" > "$FAKE_ROOT/removed"',
    '  kill "$(cat "$FAKE_ROOT/fetch.pid")" 2>/dev/null',
    "  exit 0",
    "fi",
    'echo "$$" > "$FAKE_ROOT/fetch.pid"',
    'echo "$*" > "$FAKE_ROOT/fetch.args"',
    'cd "$FAKE_ROOT/downloads" || exit 9',
    fetch
  ), docker)
  Sys.chmod(docker, "755")
  code <- paste(
    paste0("export FAKE_ROOT=", shQuote(root)),
    paste0("export PATH=", shQuote(bin), ":$PATH"),
    paste0("MRGATHER_DATA_DIR=", shQuote(downloads)),
    paste0("TODAY=", today), "MODE=local", "DRY_RUN=false", "SECONDS=0", "STEP_START=0",
    "MRGATHER_DIR=/nonexistent", "START_TERM=202480", "END_TERM=202510",
    paste0("REPORTS=(", paste(reports, collapse = " "), ")"),
    "SKIP_FETCH=true", "FETCH_RC=0", "FETCH_STATUS=OK", "FETCH_NOTE=",
    "FETCH_STOP_REASON=", paste0("FETCH_TIME_LIMIT=", time_limit), "FETCH_POLL_SECONDS=1",
    "MRGATHER_2FA_PROMPT='Please enter the 2FA code'",
    "REFRESH_CAN_CONTINUE=true",
    # The reports' signatures and stages, as the script reads them.
    paste0("source ", shQuote(normalizePath("../../scripts/report-registry.sh"))),
    "record_step() { printf 'STEP:%s|%s\\n' \"$2\" \"$4\"; }",
    "log_step() { :; }; log_success() { :; }; log_warning() { :; }; log_error() { :; }",
    "run_cmd() { \"$@\"; }",
    block,
    "printf 'PARSE:%s\\n' \"$REPORTS_CSV\"",
    "printf 'TABLES:%s\\n' \"${TABLES_ARGS[*]}\"",
    sep = "\n"
  )
  # The step runs with no terminal on standard input, as it does under cron.
  out <- system2("bash", c("-c", shQuote(code)), stdout = TRUE, stderr = TRUE, stdin = "")
  read_one <- function(name) {
    path <- file.path(root, name)
    if (file.exists(path)) readLines(path, warn = FALSE) else NA_character_
  }
  list(
    step = sub("^STEP:", "", out[startsWith(out, "STEP:")]),
    parse = sub("^PARSE:", "", out[startsWith(out, "PARSE:")]),
    tables = sub("^TABLES:", "", out[startsWith(out, "TABLES:")]),
    removed = read_one("removed"),
    args = read_one("fetch.args"),
    asked_running = read_one("ps.args")
  )
}

# restart-cedar.sh, run whole as a dry run (it prints the restart it would do)
# against a stand-in `pgrep` on the PATH: a refresh is "running" for the first
# `refresh_polls` times the script asks, then gone. A stand-in `sleep` returns
# at once, so the script's own pauses cost the suite nothing.
run_restart_script <- function(refresh_polls = 0L, wait_limit = 60L) {
  root <- tempfile("restart ")
  bin <- file.path(root, "bin")
  dir.create(bin, recursive = TRUE)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  writeLines(as.character(refresh_polls), file.path(root, "polls"))
  pgrep <- file.path(bin, "pgrep")
  writeLines(c(
    "#!/usr/bin/env bash",
    'echo "$*" > "$FAKE_ROOT/pgrep.args"',
    'left=$(cat "$FAKE_ROOT/polls")',
    'if (( left > 0 )); then echo $(( left - 1 )) > "$FAKE_ROOT/polls"; echo 4242; exit 0; fi',
    "exit 1"
  ), pgrep)
  sleeper <- file.path(bin, "sleep")
  writeLines(c("#!/usr/bin/env bash", "exit 0"), sleeper)
  Sys.chmod(c(pgrep, sleeper), "755")
  code <- paste(
    paste0("export FAKE_ROOT=", shQuote(root)),
    paste0("export PATH=", shQuote(bin), ":$PATH"),
    paste0("export REFRESH_WAIT_LIMIT=", wait_limit),
    "export REFRESH_WAIT_POLL=0",
    paste("bash", shQuote(normalizePath("../../scripts/restart-cedar.sh")),
          "--mode local --hard-restart --dry-run --log-tail 0"),
    sep = "\n"
  )
  out <- suppressWarnings(system2("bash", c("-c", shQuote(code)), stdout = TRUE, stderr = TRUE, stdin = ""))
  asked <- file.path(root, "pgrep.args")
  list(
    status = attr(out, "status") %||% 0L,
    restarted = any(grepl("[dry-run]", out, fixed = TRUE) & grepl("compose .* restart ", out)),
    waited = any(grepl("wait for refresh", out, fixed = TRUE)),
    asked = if (file.exists(asked)) readLines(asked, warn = FALSE) else NA_character_
  )
}

# The shell scripts' report table (scripts/report-registry.sh), read through
# its own functions: one row per report with its code, file signature,
# transform stage and whether the scheduled refresh asks for it.
read_report_registry <- function() {
  code <- paste(
    paste0("source ", shQuote(normalizePath("../../scripts/report-registry.sh"))),
    "daily=\" $(report_daily_codes) \"",
    "for code in $(report_codes); do",
    "  is_daily=FALSE; [[ \"$daily\" == *\" $code \"* ]] && is_daily=TRUE",
    "  printf '%s|%s|%s|%s\\n' \"$code\" \"$(report_filename_sig \"$code\")\" \"$(report_stage \"$code\")\" \"$is_daily\"",
    "done",
    sep = "\n"
  )
  out <- system2("bash", c("-c", shQuote(code)), stdout = TRUE, stderr = TRUE)
  utils::read.table(text = out, sep = "|", col.names = c("code", "filename_sig", "stage", "daily"),
                    colClasses = c("character", "character", "character", "logical"),
                    stringsAsFactors = FALSE)
}
