#!/usr/bin/env bash
#
# update-data.sh — CEDAR data update pipeline
#
# Runs the complete data update workflow:
#   1. Fetch data from MyReports (via mrgather)
#   2. Parse raw data files (parse-data.R)
#   3. Transform to CEDAR model (transform-to-cedar.R)
#   4. Build cedar_student_terms if it is missing or stale (the deploy's gate
#      too: rebuild-programs-if-mappings-changed.R)
#   5. Check projection freshness and rebuild only if missing or stale
#   6. Keep today's registration counts for each term still in registration
#   7. Warm report caches (restart-cedar.sh --update reloads the app afterwards)
#
# Works in both production (Docker) and local environments.
# All output is tee'd to a timestamped log file.
#
# LOCAL MODE (dev machine): the R steps run against your SYSTEM R library, NOT the
# project renv — renv is frequently broken here (dangling cache symlinks → errors
# like "there is no package called 'ggplot2'"). The script invokes Rscript with
# --vanilla and sets RENV_PROJECT so neither the .Rprofile autoloader nor
# parse-data.R's own renv::activate() pulls in the broken library. Requirement:
# tidyverse, readxl, cellranger, fs, data.table, lubridate, qs, digest, optparse
# installed in the system library (install.packages once). If you'd rather use the
# exact production package set, run the R steps in the container instead:
#   docker exec cedar-shiny Rscript /srv/shiny-server/cedar/R/data-parsers/transform-to-cedar.R --tables programs
#
# Usage:
#   update-data.sh -s START_TERM -e END_TERM [reports]
#
# Examples:
#   update-data.sh -s 202610 -e 202680              # Default reports, Spring–Fall 2026
#   update-data.sh -s 202610 desr deg               # Only DESR and degrees
#   update-data.sh -s 202580                        # Single term, default reports
#   update-data.sh -s 202680 desr deg as cl aa      # The default reports and applicants
#   update-data.sh -s 201980 -e 202680 holds        # One report over many terms
#
# The reports, their file signatures, the tables built from each and which are
# fetched when none is named are in scripts/report-registry.sh (-h lists them).

# No set -e: exit codes are tracked explicitly so we always print the final summary

# PIPELINE_SUCCESS decides the exit status and the headline. REFRESH_CAN_CONTINUE
# decides whether the next step runs. They differ in one case: a fetch that
# brought some of the requested reports and not others (PARTIAL) is an error to
# report, and the tables built from the reports that did arrive are still
# rebuilt (ISSUES.md I33, I43).
PIPELINE_SUCCESS=true
REFRESH_CAN_CONTINUE=true
PIPELINE_START=$SECONDS

# ── Step tracking ─────────────────────────────────────────────────────────────
declare -a STEP_NAMES=()
declare -a STEP_STATUSES=()
declare -a STEP_DURATIONS=()
declare -a STEP_NOTES=()

record_step() {
    STEP_NAMES+=("$1")
    STEP_STATUSES+=("$2")
    STEP_DURATIONS+=("$3")
    STEP_NOTES+=("${4:-}")
    case "$2" in
        FAILED)  PIPELINE_SUCCESS=false; REFRESH_CAN_CONTINUE=false ;;
        PARTIAL) PIPELINE_SUCCESS=false ;;
    esac
}

# ── Colors ────────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

log_step()    { echo -e "${BLUE}==>${NC} $1"; }
log_success() { echo -e "${GREEN}✓${NC} $1"; }
log_warning() { echo -e "${YELLOW}⚠${NC} $1"; }
log_error()   { echo -e "${RED}✗${NC} $1"; }

run_cmd() {
    if [[ "$DRY_RUN" == true ]]; then
        echo -ne "${YELLOW}[dry-run]${NC} "
        printf '%q ' "$@"
        echo
        return 0
    fi
    "$@"
}

enter_dir() {
    local target_dir="$1"
    if [[ -d "$target_dir" ]]; then
        cd "$target_dir"
        return 0
    fi
    if [[ "$DRY_RUN" == true ]]; then
        log_warning "Directory not found (dry-run continuing): $target_dir"
        return 0
    fi
    log_error "Directory not found: $target_dir"
    exit 1
}

# ── The reports ───────────────────────────────────────────────────────────────
# Which reports exist, each one's file signature and transform stage, and which
# are fetched when none is named: one table, beside this script.
REPORT_REGISTRY_FILE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/report-registry.sh"
if [[ ! -f "$REPORT_REGISTRY_FILE" ]]; then
    log_error "Report registry not found: $REPORT_REGISTRY_FILE"
    exit 1
fi
# shellcheck source=scripts/report-registry.sh
source "$REPORT_REGISTRY_FILE"

# ── Mode detection ────────────────────────────────────────────────────────────
detect_mode() {
    if [[ -f "$PROD_DOCKER_COMPOSE_FILE" ]] && [[ -d "$PROD_MRGATHER_DIR" ]]; then
        echo "production"
    else
        echo "local"
    fi
}

# ── Usage ─────────────────────────────────────────────────────────────────────
usage() {
    cat << EOF
Usage: $(basename "$0") -s START_TERM [-e END_TERM] [--mode MODE] [--dry-run] [--log-tail N] [REPORTS...]

Update CEDAR data by fetching, parsing, and transforming MyReports data.
All output is logged to a timestamped file in /var/log/ (production) or /tmp/ (local).
Projection freshness is checked automatically after successful transformation.
Policy: config/enrollment-projections.yml. See scripts/README.md.

Required:
  -s START_TERM    Starting term code (e.g., 202610 for Spring 2026)

Optional:
  -e END_TERM      Ending term code (defaults to START_TERM)
  --mode MODE      Runtime mode: production | local
                   production = use Docker for mrgather + R scripts
                   local      = use node + Rscript directly
                   default: auto-detect from host paths
  --dry-run        Show commands without executing them
  --log-tail N     Show last N container log lines at end (0 = skip, default: 30)

  Env overrides:
    UPDATE_DATA_MODE           production|local
    PROD_CEDAR_REPO            (default: /root/cedar)
    PROD_DOCKER_COMPOSE_FILE   (default: /root/cedar/docker-compose.yml)
    PROD_MRGATHER_DIR          (default: /root/mrgather)
    PROD_MRGATHER_COMPOSE_FILE (default: /root/mrgather/docker-compose.yml)
    PROD_SHARED_DATA_DIR       (default: /root/shared-data)
    PROD_CONTAINER_NAME        (default: cedar-shiny)
    PROD_APP_URL               (default: http://localhost:3838/)
    CEDAR_WARM_DASHBOARD_CACHE auto|true|false (default: auto; production warms)
    CEDAR_DASHBOARD_WARM_CAMPUSES comma list (default: ABQ,EA)
    CEDAR_DASHBOARD_WARM_COLLEGES comma list (default: AS,ARTS)
    CEDAR_DASHBOARD_WARM_DEPTS comma list (overrides college-derived depts)
    CEDAR_DASHBOARD_WARM_TERM term code (default: cedar_default_term/current)
    CEDAR_WARM_TRENDS_CACHE   auto|true|false (default: auto; production warms)
    CEDAR_TRENDS_WARM_CAMPUSES comma list (default: ABQ,EA)
    CEDAR_TRENDS_WARM_COLLEGES comma list (default: AS,ARTS)
    CEDAR_TRENDS_WARM_DEPTS   comma list (overrides college-derived depts)
    CEDAR_FETCH_TIME_LIMIT    seconds the MyReports fetch may run (default: 7200)

Exit status: 0 complete; 2 when some requested reports did not arrive and the
tables built from the ones that did were rebuilt; 1 for any other failure.

  -h               Show this help message
  REPORTS          Space-separated list of reports to fetch
                   (default: $(report_daily_codes))

Reports:
$(report_usage_lines)

Examples:
  $(basename "$0") -s 202610 -e 202680              # Default reports, Spring 2026 - Fall 2026
  $(basename "$0") -s 202610 desr deg               # Only DESR and degrees for Spring 2026
  $(basename "$0") -s 202580                        # Default reports for Fall 2025
  $(basename "$0") -s 201980 -e 202680 holds        # One report over many terms

EOF
    exit 0
}

# ── Parse arguments ───────────────────────────────────────────────────────────
START_TERM=""
END_TERM=""
REPORTS=()
MODE_OVERRIDE="${UPDATE_DATA_MODE:-}"
DRY_RUN=false
LOG_TAIL=30

# Production path defaults (override via env on droplet)
PROD_CEDAR_REPO="${PROD_CEDAR_REPO:-/root/cedar}"
PROD_DOCKER_COMPOSE_FILE="${PROD_DOCKER_COMPOSE_FILE:-$PROD_CEDAR_REPO/docker-compose.yml}"
PROD_MRGATHER_DIR="${PROD_MRGATHER_DIR:-/root/mrgather}"
PROD_MRGATHER_COMPOSE_FILE="${PROD_MRGATHER_COMPOSE_FILE:-$PROD_MRGATHER_DIR/docker-compose.yml}"
PROD_SHARED_DATA_DIR="${PROD_SHARED_DATA_DIR:-/root/shared-data}"
PROD_CONTAINER_NAME="${PROD_CONTAINER_NAME:-cedar-shiny}"
PROD_APP_URL="${PROD_APP_URL:-http://localhost:3838/}"

while [[ $# -gt 0 ]]; do
    case $1 in
        -s) START_TERM="$2"; shift 2 ;;
        -e) END_TERM="$2"; shift 2 ;;
        -h|--help) usage ;;
        --mode) MODE_OVERRIDE="$2"; shift 2 ;;
        --dry-run) DRY_RUN=true; shift ;;
        --log-tail) LOG_TAIL="$2"; shift 2 ;;
        *)
            if report_is_known "$1"; then
                REPORTS+=("$1"); shift
            else
                log_error "Unknown option or report: $1 (reports: $(report_codes))"
                usage
            fi
            ;;
    esac
done

if [[ -z "$START_TERM" ]]; then
    log_error "Missing required argument: -s START_TERM"
    usage
fi

[[ -z "$END_TERM" ]] && { END_TERM="$START_TERM"; log_warning "No end term specified, using START_TERM: $END_TERM"; }
# The default is the registry's daily reports. A report production mrgather
# cannot fetch must not be daily: asking for the applicants report by default
# stopped every scheduled refresh from 2026-10-24 (ISSUES.md I43).
# shellcheck disable=SC2207
[[ ${#REPORTS[@]} -eq 0 ]] && { REPORTS=($(report_daily_codes)); log_warning "No reports specified, using the default: ${REPORTS[*]}"; }

# ── Mode detection ────────────────────────────────────────────────────────────
PROD_COMPOSE_EXISTS=false
PROD_MRGATHER_EXISTS=false
[[ -f "$PROD_DOCKER_COMPOSE_FILE" ]] && PROD_COMPOSE_EXISTS=true
[[ -d "$PROD_MRGATHER_DIR" ]] && PROD_MRGATHER_EXISTS=true

if [[ -n "$MODE_OVERRIDE" ]]; then
    case "$MODE_OVERRIDE" in
        production|local) MODE="$MODE_OVERRIDE" ;;
        *)
            log_error "Invalid --mode value: $MODE_OVERRIDE (expected: production|local)"
            exit 1
            ;;
    esac
    MODE_SOURCE="override"
else
    MODE=$(detect_mode)
    MODE_SOURCE="auto ($PROD_DOCKER_COMPOSE_FILE=$PROD_COMPOSE_EXISTS, $PROD_MRGATHER_DIR=$PROD_MRGATHER_EXISTS)"
fi

# ── Logging setup ─────────────────────────────────────────────────────────────
# Set up log file before any real output; tee everything to it
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
if [[ "$MODE" == "production" ]]; then
    LOG_FILE="/var/log/cedar-update-${TIMESTAMP}.log"
else
    LOG_FILE="/tmp/cedar-update-${TIMESTAMP}.log"
fi

# Redirect all stdout+stderr through tee to the log file
exec > >(tee -a "$LOG_FILE") 2>&1

echo
echo "════════════════════════════════════════════════════"
echo " CEDAR Data Update  $(date '+%Y-%m-%d %H:%M:%S')"
echo "════════════════════════════════════════════════════"
echo "  Mode:     $MODE"
echo "  Detect:   $MODE_SOURCE"
echo "  Dry run:  $DRY_RUN"
echo "  Terms:    $START_TERM → $END_TERM"
echo "  Reports:  ${REPORTS[*]}"
echo "  Log:      $LOG_FILE"
echo "════════════════════════════════════════════════════"
echo

# ── Configuration ─────────────────────────────────────────────────────────────
if [[ "$MODE" == "production" ]]; then
    MRGATHER_DIR="$PROD_MRGATHER_DIR"
    CEDAR_HOST_DIR="$PROD_CEDAR_REPO"
    CEDAR_CONTAINER_DIR="/srv/shiny-server/cedar"
    DOCKER_COMPOSE_FILE="$PROD_DOCKER_COMPOSE_FILE"
    CONTAINER_NAME="$PROD_CONTAINER_NAME"

    if ! command -v docker &> /dev/null; then
        log_error "docker not found (required in production mode)"
        exit 1
    fi

    # Container R steps use --vanilla for the same reason the local branch does:
    # skip .Rprofile and .Renviron so nothing repoints .libPaths() away from the
    # system library, where the image installs the pinned package set at build
    # time. The local branch had this guard and the production branch did not,
    # which is how a stray renv::activate() in parse-data.R took the app down.
    # The data dir comes from config/config.R, which the R scripts source
    # explicitly, so bypassing the profile changes nothing about where files go.
else
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    CEDAR_HOST_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

    # mrgather sits beside the CEDAR checkout, or where MRGATHER_DIR says.
    MRGATHER_CANDIDATE="${MRGATHER_DIR:-$CEDAR_HOST_DIR/../mrgather}"
    if [[ -d "$MRGATHER_CANDIDATE" ]]; then
        MRGATHER_DIR="$(cd "$MRGATHER_CANDIDATE" && pwd)"
    else
        log_error "Cannot find mrgather at: $MRGATHER_CANDIDATE (set MRGATHER_DIR to its directory)"
        exit 1
    fi

    # Local R steps run against the SYSTEM R library and deliberately bypass the
    # project renv, which is frequently broken on dev machines (dangling symlinks
    # into the renv cache → "there is no package called 'ggplot2'"). Two parts:
    #   --vanilla     → skip the .Rprofile renv autoloader (and .Renviron)
    #   RENV_PROJECT  → makes parse-data.R skip its own renv::activate() call
    # The data dir still comes from config/config.R, which the R scripts source
    # explicitly, so bypassing the profile does not change where files are written.
    # If a package is genuinely missing from the system library the error is plain
    # (install it with install.packages), or run via Docker (see header notes).
    export RENV_PROJECT="$CEDAR_HOST_DIR"
    RSCRIPT_LOCAL=(Rscript --vanilla)
fi

log_step "CEDAR dir:    $CEDAR_HOST_DIR"
log_step "mrgather dir: $MRGATHER_DIR"
[[ "$MODE" == "production" ]] && log_step "Container:    $CONTAINER_NAME"

# Which mrgather fetches: its checkout's commit, and the commit its image was
# built from. The image is what runs (it bakes the source); mrgather's deploy
# labels it with its commit, a hand build leaves it unlabelled. The two
# differing means a deploy did not finish.
MRGATHER_CHECKOUT=$(git -C "$MRGATHER_DIR" rev-parse --short HEAD 2>/dev/null) || MRGATHER_CHECKOUT="not a git checkout"
MRGATHER_IMAGE="$(basename "$MRGATHER_DIR")-mrgather:latest"
if MRGATHER_BUILT=$(docker image inspect "$MRGATHER_IMAGE" \
        --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' 2>/dev/null); then
    case "$MRGATHER_BUILT" in
        ""|"<no value>") MRGATHER_BUILT="no commit label (built by hand)" ;;
        *)               MRGATHER_BUILT="${MRGATHER_BUILT:0:7}" ;;
    esac
else
    MRGATHER_BUILT="no image yet (the fetch builds one)"
fi
log_step "mrgather:     checkout $MRGATHER_CHECKOUT, image $MRGATHER_IMAGE built from $MRGATHER_BUILT"
if [[ "$MRGATHER_BUILT" =~ ^[0-9a-f]{7}$ && "$MRGATHER_BUILT" != "${MRGATHER_CHECKOUT:0:7}" ]]; then
    log_warning "mrgather's image is not its checkout: a deploy did not finish, and the image's code fetches"
fi
echo

# ── Step 1: Fetch data (mrgather) ─────────────────────────────────────────────
log_step "Step 1: Fetch data from MyReports (mrgather)"
STEP_START=$SECONDS
FETCH_RC=0
FETCH_STATUS="OK"
FETCH_NOTE=""
FETCH_STOP_REASON=""

enter_dir "$MRGATHER_DIR"

TODAY=$(date +%Y%m%d)

# The fetch is stopped, and its container removed, when it runs past this many
# seconds, or at once when MyReports asks for a 2FA code and nobody is at a
# terminal to type one: mrgather waits at that prompt for ever, and the
# 2026-10-11 cron run sat there for 12 days (ISSUES.md I32). The prompt text is
# mrgather's own (mrgather.js); if it changes, the time limit still ends the run.
FETCH_TIME_LIMIT="${CEDAR_FETCH_TIME_LIMIT:-7200}"
FETCH_POLL_SECONDS=5
MRGATHER_2FA_PROMPT="Please enter the 2FA code"

# Resolve where mrgather drops files
if [[ "$MODE" == "production" ]]; then
    MRGATHER_DATA_DIR="$PROD_SHARED_DATA_DIR"
else
    MRGATHER_DATA_DIR=$(grep "SHARED_DATA_PATH" "$MRGATHER_DIR/.env" 2>/dev/null \
        | sed 's/.*SHARED_DATA_PATH[: =]*//' | tr -d '"' | xargs)
    [[ -z "$MRGATHER_DATA_DIR" ]] && {
        log_warning "Could not read SHARED_DATA_PATH from $MRGATHER_DIR/.env — falling back to $MRGATHER_DIR/downloads"
        MRGATHER_DATA_DIR="$MRGATHER_DIR/downloads"
    }
fi

log_step "Data dir: $MRGATHER_DATA_DIR"
log_step "Checking for today's files ($TODAY)..."
SKIP_FETCH=true

# A report's file from today, by the registry's signature: the same text
# parse-data.R matches files on (report_specs$<report>$filename_sig). The two
# drifted once, when the signatures were typed here (`deg` looked for
# "*Degrees*" against files named Graduates_and_Pending_Graduates), and the
# skip check could not fire for three of five reports (ISSUES.md I2);
# test-data-update-pipeline.R now fails when the registry and the specs differ.
report_file_glob() {
    local signature
    signature=$(report_filename_sig "$1") || return 1
    echo "*${signature}*${TODAY}*.xlsx"
}
has_todays_file() {
    find "$MRGATHER_DATA_DIR" -maxdepth 1 -name "$1" 2>/dev/null | grep -q .
}

for report in "${REPORTS[@]}"; do
    # Unrecognized report: fetch rather than skip. Skipping on a check that
    # could not run is how a stale file gets silently re-parsed.
    if ! file_glob=$(report_file_glob "$report"); then
        log_warning "Unknown report type: $report — will fetch"
        SKIP_FETCH=false
        continue
    fi
    if has_todays_file "$file_glob"; then
        log_success "Found: $report"
    else
        log_warning "Missing: $report ($file_glob)"
        SKIP_FETCH=false
    fi
done

if [[ "$MODE" == "production" ]]; then
    FETCH_DOCKER=/usr/bin/docker
    FETCH_COMPOSE_FILE="$PROD_MRGATHER_COMPOSE_FILE"
else
    FETCH_DOCKER=docker
    FETCH_COMPOSE_FILE="$MRGATHER_DIR/docker-compose.yml"
fi

# One fetch at a time. Every fetch on a machine signs in through one saved
# browser profile, and mrgather clears that profile's lock as it starts (a
# fetch stopped part-way leaves one behind), so nothing but this keeps a
# second browser out of the profile, and a second set of exports out of the
# folder, that another fetch is using (ISSUES.md M66). Asked of docker, not
# kept in a file: a fetch that died leaves no container, so nothing to clear.
FETCH_OTHER=""
if [[ "$SKIP_FETCH" != true && "$DRY_RUN" != true ]]; then
    FETCH_OTHER=$("$FETCH_DOCKER" ps --filter "name=cedar-mrgather-fetch-" --format '{{.Names}}' | head -n 1)
fi

if [[ "$SKIP_FETCH" == true ]]; then
    log_success "All files current — skipping fetch"
    FETCH_STATUS="SKIPPED"
    FETCH_NOTE="files already from today"
elif [[ -n "$FETCH_OTHER" ]]; then
    log_error "Another fetch is running ($FETCH_OTHER): not starting a second"
else
    log_step "Fetching from MyReports..."
    # Named, so the watchdog can remove it: ending the compose client alone
    # need not remove a --rm container.
    FETCH_CONTAINER="cedar-mrgather-fetch-$$"
    FETCH_OUT=$(mktemp)
    FETCH_STOPPED=$(mktemp)
    FETCH_INTERACTIVE=false
    [[ -t 0 ]] && FETCH_INTERACTIVE=true
    FETCH_WATCHDOG=""
    if [[ "$DRY_RUN" != true ]]; then
        (
            deadline=$((SECONDS + FETCH_TIME_LIMIT))
            reason=""
            while [[ -z "$reason" ]]; do
                sleep "$FETCH_POLL_SECONDS"
                if (( SECONDS >= deadline )); then
                    reason="stopped after the ${FETCH_TIME_LIMIT}s time limit"
                elif [[ "$FETCH_INTERACTIVE" != true ]] \
                        && grep -q "$MRGATHER_2FA_PROMPT" "$FETCH_OUT" 2>/dev/null; then
                    reason="2FA required and nobody at a terminal to enter the code"
                fi
            done
            echo "$reason" > "$FETCH_STOPPED"
            "$FETCH_DOCKER" rm -f "$FETCH_CONTAINER"
        ) > /dev/null 2>&1 &
        FETCH_WATCHDOG=$!
    fi
    # With nobody at a terminal, mrgather is told so (--unattended): it then
    # stops at a 2FA prompt without asking for a code, and no text message is
    # sent. mrgather cannot tell by itself, because its output is piped here
    # and its container has no terminal either way. The flag goes last: a
    # mrgather that does not know it (production's, until it is updated) reads
    # a word after an unknown flag as that flag's value.
    FETCH_ARGS=("${REPORTS[@]}" -s "$START_TERM" -e "$END_TERM")
    [[ "$FETCH_INTERACTIVE" != true ]] && FETCH_ARGS+=(--unattended)
    run_cmd "$FETCH_DOCKER" compose -f "$FETCH_COMPOSE_FILE" run --rm --name "$FETCH_CONTAINER" mrgather \
        node mrgather.js "${FETCH_ARGS[@]}" 2>&1 | tee "$FETCH_OUT"
    FETCH_RC=${PIPESTATUS[0]}
    if [[ -n "$FETCH_WATCHDOG" ]]; then
        kill "$FETCH_WATCHDOG" 2>/dev/null
        wait "$FETCH_WATCHDOG" 2>/dev/null
    fi
    FETCH_STOP_REASON=$(cat "$FETCH_STOPPED" 2>/dev/null)
    rm -f "$FETCH_OUT" "$FETCH_STOPPED"
fi

# mrgather can exit 0 having downloaded nothing, or only some reports: a
# MyReports login timeout, or a crash after a download timed out, is reported
# and the run still "completes" (ISSUES.md I33). So the fetch is judged by its
# files: a requested report with no file from today did not arrive, whatever
# the exit status. The reports that did arrive go on to parse and transform;
# the others keep their tables.
ARRIVED=()
NOT_FETCHED=()
for report in "${REPORTS[@]}"; do
    if [[ "$DRY_RUN" == true || "$SKIP_FETCH" == true ]]; then
        ARRIVED+=("$report")
    elif [[ -n "$FETCH_OTHER" ]]; then
        # A file from today may be one the other fetch is still writing.
        continue
    elif file_glob=$(report_file_glob "$report") && ! has_todays_file "$file_glob"; then
        NOT_FETCHED+=("$report")
    else
        ARRIVED+=("$report")
    fi
done

if [[ -n "$FETCH_OTHER" ]]; then
    FETCH_STATUS="FAILED"
    FETCH_NOTE="another fetch is running ($FETCH_OTHER)"
elif [[ "$SKIP_FETCH" != true ]]; then
    FETCH_PROBLEM=""
    if [[ -n "$FETCH_STOP_REASON" ]]; then
        FETCH_PROBLEM="$FETCH_STOP_REASON"
    elif [[ $FETCH_RC -ne 0 ]]; then
        FETCH_PROBLEM="exit code $FETCH_RC"
    fi
    if [[ ${#NOT_FETCHED[@]} -gt 0 ]]; then
        FETCH_PROBLEM="${FETCH_PROBLEM:+$FETCH_PROBLEM; }no file from today for: ${NOT_FETCHED[*]}"
    fi
    if [[ -z "$FETCH_PROBLEM" ]]; then
        log_success "Fetch complete"
        FETCH_STATUS="OK"
        FETCH_NOTE="files from today: ${ARRIVED[*]}"
    elif [[ ${#ARRIVED[@]} -eq 0 ]]; then
        log_error "Fetch failed: $FETCH_PROBLEM"
        FETCH_STATUS="FAILED"
        FETCH_NOTE="$FETCH_PROBLEM; see mrgather output"
    else
        log_error "Fetch incomplete: $FETCH_PROBLEM"
        log_warning "Continuing with the reports that have a file from today: ${ARRIVED[*]}"
        FETCH_STATUS="PARTIAL"
        FETCH_NOTE="$FETCH_PROBLEM; continuing with: ${ARRIVED[*]}"
    fi
fi

record_step "mrgather fetch" "$FETCH_STATUS" "$((SECONDS - STEP_START))s" "$FETCH_NOTE"
echo

# ── Reports to refresh: the ones with a file from today ──────────────────────
# Parse and transform work from the reports that arrived, not the ones that
# were asked for: a report with no file from today keeps its tables as they
# are, and no table is republished from an older export as today's.
REPORTS_CSV=$(IFS=,; echo "${ARRIVED[*]}")

# The transform stages those reports feed, from the registry. The stages are
# always named: the transform adds the derived tables itself (student_terms,
# measures), and a run that names nothing would rebuild every table, the ones
# whose report did not arrive included.
TABLES_ARGS=()
if [[ ${#ARRIVED[@]} -gt 0 ]]; then
  TABLES=()
  for report in "${ARRIVED[@]}"; do
    if stage=$(report_stage "$report"); then
      TABLES+=("$stage")
    else
      log_error "No transform stage for report: $report (scripts/report-registry.sh)"
      REFRESH_CAN_CONTINUE=false
      PIPELINE_SUCCESS=false
    fi
  done
  TABLES_CSV=$(IFS=,; echo "${TABLES[*]}")
  TABLES_ARGS+=(--tables "$TABLES_CSV")
  log_step "Transform tables: ${TABLES[*]}"
fi
echo

# ── Step 2: Parse raw data ────────────────────────────────────────────────────
log_step "Step 2: Parse raw data (parse-data.R)"
STEP_START=$SECONDS
PARSE_RC=0
PARSE_STATUS="OK"
PARSE_NOTE=""
PARSE_OUT=$(mktemp)

[[ "$MODE" == "local" ]] && enter_dir "$CEDAR_HOST_DIR"

if [[ "$REFRESH_CAN_CONTINUE" != true ]]; then
    log_warning "Skipping parse: no requested report has a file from today."
    PARSE_STATUS="SKIPPED"
    PARSE_NOTE="fetch failed; nothing to parse"
elif [[ "$MODE" == "production" ]]; then
    log_step "Ensuring container is running..."
    run_cmd /usr/bin/docker compose -f "$DOCKER_COMPOSE_FILE" up -d "$CONTAINER_NAME"
    run_cmd sleep 2

    if [[ "$DRY_RUN" == true ]]; then
        run_cmd /usr/bin/docker exec "$CONTAINER_NAME" \
            Rscript --vanilla "$CEDAR_CONTAINER_DIR/R/data-parsers/parse-data.R" -r "$REPORTS_CSV"
    else
        /usr/bin/docker exec "$CONTAINER_NAME" \
            Rscript --vanilla "$CEDAR_CONTAINER_DIR/R/data-parsers/parse-data.R" -r "$REPORTS_CSV" \
            2>&1 | tee "$PARSE_OUT"
        PARSE_RC=${PIPESTATUS[0]}
    fi
else
    if ! command -v Rscript &> /dev/null; then
        log_error "Rscript not found. Please install R."
        PARSE_RC=1
    elif [[ "$DRY_RUN" == true ]]; then
        run_cmd "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/R/data-parsers/parse-data.R" -r "$REPORTS_CSV"
    else
        "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/R/data-parsers/parse-data.R" -r "$REPORTS_CSV" \
            2>&1 | tee "$PARSE_OUT"
        PARSE_RC=${PIPESTATUS[0]}
    fi
fi

if [[ "$PARSE_STATUS" == "SKIPPED" ]]; then
    :
elif [[ $PARSE_RC -eq 0 ]]; then
    log_success "Parsing complete"
    PARSE_STATUS="OK"
    # Extract brief summary from R output (last few informative lines)
    PARSE_NOTE=$(grep -E "(Copied|Parsed|Warning|xlsx|csv|rows|files)" "$PARSE_OUT" 2>/dev/null \
        | grep -v "^$" | tail -3 | tr '\n' ' ' || true)
else
    log_error "Parsing failed (exit code: $PARSE_RC)"
    PARSE_STATUS="FAILED"
    PARSE_NOTE="exit $PARSE_RC — see $LOG_FILE"
    echo "  Last output:"
    tail -10 "$PARSE_OUT" 2>/dev/null || true
fi

rm -f "$PARSE_OUT"
record_step "parse-data.R" "$PARSE_STATUS" "$((SECONDS - STEP_START))s" "$PARSE_NOTE"
echo

# ── Step 3: Transform to CEDAR model ─────────────────────────────────────────
log_step "Step 3: Transform to CEDAR model (transform-to-cedar.R)"
STEP_START=$SECONDS
TRANSFORM_RC=0
TRANSFORM_STATUS="OK"
TRANSFORM_NOTE=""
TRANSFORM_OUT=""

if [[ "$REFRESH_CAN_CONTINUE" != true ]]; then
    log_warning "Skipping transform because an earlier step failed; existing CEDAR tables were not republished."
    TRANSFORM_STATUS="SKIPPED"
    TRANSFORM_NOTE="prior step failed; transform not run"
else
    TRANSFORM_OUT=$(mktemp)

    if [[ "$MODE" == "production" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            run_cmd /usr/bin/docker exec "$CONTAINER_NAME" \
                Rscript --vanilla "$CEDAR_CONTAINER_DIR/R/data-parsers/transform-to-cedar.R" \
                "${TABLES_ARGS[@]}"
        else
            /usr/bin/docker exec "$CONTAINER_NAME" \
                Rscript --vanilla "$CEDAR_CONTAINER_DIR/R/data-parsers/transform-to-cedar.R" \
                "${TABLES_ARGS[@]}" \
                2>&1 | tee "$TRANSFORM_OUT"
            TRANSFORM_RC=${PIPESTATUS[0]}
        fi
    else
        if ! command -v Rscript &> /dev/null; then
            log_error "Rscript not found. Please install R."
            TRANSFORM_RC=1
        elif [[ "$DRY_RUN" == true ]]; then
            run_cmd "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/R/data-parsers/transform-to-cedar.R" \
                "${TABLES_ARGS[@]}"
        else
            "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/R/data-parsers/transform-to-cedar.R" \
                "${TABLES_ARGS[@]}" \
                2>&1 | tee "$TRANSFORM_OUT"
            TRANSFORM_RC=${PIPESTATUS[0]}
        fi
    fi

    if [[ $TRANSFORM_RC -eq 0 ]]; then
        log_success "Transform complete"
        TRANSFORM_STATUS="OK"
        # Extract brief summary — section count, term count, output file info
        TRANSFORM_NOTE=$(grep -E "(sections|terms|Wrote|cedar_sections|Copying)" "$TRANSFORM_OUT" 2>/dev/null \
            | grep -v "^$" | tail -3 | tr '\n' ' ' || true)
    else
        log_error "Transform failed (exit code: $TRANSFORM_RC)"
        TRANSFORM_STATUS="FAILED"
        TRANSFORM_NOTE="exit $TRANSFORM_RC — see $LOG_FILE"
        echo "  Last output:"
        tail -10 "$TRANSFORM_OUT" 2>/dev/null || true
    fi

    rm -f "$TRANSFORM_OUT"
fi

record_step "transform-to-cedar.R" "$TRANSFORM_STATUS" "$((SECONDS - STEP_START))s" "$TRANSFORM_NOTE"
echo

# ── Build cedar_student_terms if it is stale ─────────────────────────────────
# A run that did not transform students, programs or degrees leaves the
# student-term table as it was; one that did rebuilt it already. This is the
# same gate the deploy runs: a no-op costing about a second when the table is
# current, a rebuild in its own process when it is missing, older than a
# source, short a column or built under an older rule. (Units are attached at
# every start from the mapping files since ADR-001 step 3, so a mapping edit
# rebuilds nothing here.) After the transform, before projections.
if [[ "$REFRESH_CAN_CONTINUE" != true ]]; then
    record_step "student-term check" "SKIPPED" "0s" "data refresh failed; cedar_student_terms not checked"
else
    log_step "Build cedar_student_terms only if it is stale"
    STEP_START=$SECONDS
    MAPPING_OUT=$(mktemp)
    if [[ "$MODE" == "production" ]]; then
        run_cmd /usr/bin/docker exec -w "$CEDAR_CONTAINER_DIR" "$CONTAINER_NAME" \
            Rscript --vanilla scripts/rebuild-programs-if-mappings-changed.R \
            2>&1 | tee "$MAPPING_OUT"
        MAPPING_RC=${PIPESTATUS[0]}
    else
        # The script finds config/ and its data directory from the working directory.
        (cd "$CEDAR_HOST_DIR" && run_cmd "${RSCRIPT_LOCAL[@]}" \
            scripts/rebuild-programs-if-mappings-changed.R) \
            2>&1 | tee "$MAPPING_OUT"
        MAPPING_RC=${PIPESTATUS[0]}
    fi
    if [[ $MAPPING_RC -ne 0 ]]; then
        log_error "Student-term check or rebuild failed; the app may not start without the table"
        record_step "student-term check" "FAILED" "$((SECONDS - STEP_START))s" "exit $MAPPING_RC — see $LOG_FILE"
    elif grep -q "Rebuilt: cedar_student_terms" "$MAPPING_OUT"; then
        record_step "student-term check" "OK" "$((SECONDS - STEP_START))s" "cedar_student_terms rebuilt"
    else
        record_step "student-term check" "OK" "$((SECONDS - STEP_START))s" "cedar_student_terms current; no rebuild"
    fi
    rm -f "$MAPPING_OUT"
fi
echo

# ── Automatic projection refresh, after fresh data and before cache warming ──
if [[ "$REFRESH_CAN_CONTINUE" != true ]]; then
    record_step "refresh projections" "SKIPPED" "0s" "data refresh failed; saved bundle retained"
else
    log_step "Check enrollment projections and rebuild only when stale"
    STEP_START=$SECONDS
    if [[ "$MODE" == "production" ]]; then
        # The cedar-projections service: the deployed image and data mount, and
        # the only writable output/ in the stack. Not cedar-shiny with a CLI
        # --volume -- Compose keeps the app's read-only mount, so that build
        # could never write and reported a "stale lock" on every run
        # (ISSUES.md I19). The same command as the deploy's gate. Host UID owns
        # the consumed request and artifacts.
        run_cmd /usr/bin/docker compose -f "$DOCKER_COMPOSE_FILE" run --rm --no-deps -T \
            --user "$(id -u):$(id -g)" cedar-projections \
            scripts/build-enrollment-projections.R --refresh < /dev/null
        PROJECTION_RC=$?
    else
        run_cmd "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/scripts/build-enrollment-projections.R" \
            --refresh
        PROJECTION_RC=$?
    fi
    if [[ $PROJECTION_RC -eq 0 ]]; then
        record_step "refresh projections" "OK" "$((SECONDS - STEP_START))s" "freshness check completed; see log for reuse or rebuild"
    else
        log_error "Projection refresh failed; saved bundle retained; next refresh will retry"
        record_step "refresh projections" "FAILED" "$((SECONDS - STEP_START))s" "exit $PROJECTION_RC; retry on next successful data refresh"
    fi
fi

# ── Registration snapshot: counts that the next refresh would overwrite ──────
# Aggregates only, in output/registration-snapshots/: each course's counts for
# every term in registration or scheduled ahead of it
# (R/branches/registration-snapshots.R), and which of last term's students have
# registered for the Fall or Spring term in registration
# (R/branches/return-snapshots.R). A failure is recorded and the refresh goes
# on: the app does not read these yet.
if [[ "$REFRESH_CAN_CONTINUE" != true ]]; then
    record_step "registration snapshot" "SKIPPED" "0s" "data refresh failed"
else
    log_step "Keep today's registration counts for terms in registration"
    STEP_START=$SECONDS
    if [[ "$MODE" == "production" ]]; then
        # cedar-projections: the deployed image with the only writable output/.
        run_cmd /usr/bin/docker compose -f "$DOCKER_COMPOSE_FILE" run --rm --no-deps -T \
            --user "$(id -u):$(id -g)" cedar-projections \
            scripts/record-registration-snapshot.R < /dev/null
        SNAPSHOT_RC=$?
    else
        run_cmd "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/scripts/record-registration-snapshot.R"
        SNAPSHOT_RC=$?
    fi
    if [[ $SNAPSHOT_RC -eq 0 ]]; then
        record_step "registration snapshot" "OK" "$((SECONDS - STEP_START))s" "see log for terms written or already recorded"
    else
        log_error "Registration snapshot failed; that pull's counts are not kept"
        record_step "registration snapshot" "FAILED" "$((SECONDS - STEP_START))s" "exit $SNAPSHOT_RC"
    fi
fi
echo

# ── Step 4: Warm Dept Dashboard cache ────────────────────────────────────────
WARM_DASHBOARD_CACHE="${CEDAR_WARM_DASHBOARD_CACHE:-auto}"
SHOULD_WARM=false
if [[ "$REFRESH_CAN_CONTINUE" == true ]]; then
    case "$WARM_DASHBOARD_CACHE" in
        true|TRUE|1|yes|YES) SHOULD_WARM=true ;;
        false|FALSE|0|no|NO) SHOULD_WARM=false ;;
        auto|AUTO|"")
            [[ "$MODE" == "production" ]] && SHOULD_WARM=true
            ;;
        *)
            log_warning "Unknown CEDAR_WARM_DASHBOARD_CACHE=$WARM_DASHBOARD_CACHE; skipping dashboard cache warm"
            SHOULD_WARM=false
            ;;
    esac
fi

if [[ "$SHOULD_WARM" == true ]]; then
    log_step "Step 4: Warm Dept Dashboard cache"
    STEP_START=$SECONDS
    WARM_RC=0
    WARM_STATUS="OK"
    WARM_NOTE=""
    WARM_OUT=$(mktemp)

    if [[ "$MODE" == "production" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            run_cmd /usr/bin/docker exec "$CONTAINER_NAME" \
                Rscript --vanilla "$CEDAR_CONTAINER_DIR/scripts/warm-dept-dashboard-cache.R"
        else
            /usr/bin/docker exec "$CONTAINER_NAME" \
                Rscript --vanilla "$CEDAR_CONTAINER_DIR/scripts/warm-dept-dashboard-cache.R" \
                2>&1 | tee "$WARM_OUT"
            WARM_RC=${PIPESTATUS[0]}
        fi
    else
        if [[ "$DRY_RUN" == true ]]; then
            run_cmd "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/scripts/warm-dept-dashboard-cache.R"
        else
            "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/scripts/warm-dept-dashboard-cache.R" \
                2>&1 | tee "$WARM_OUT"
            WARM_RC=${PIPESTATUS[0]}
        fi
    fi

    if [[ $WARM_RC -eq 0 ]]; then
        log_success "Dept Dashboard cache warmed"
        WARM_NOTE=$(grep -E "(Complete|Term:|Departments:|Failed)" "$WARM_OUT" 2>/dev/null \
            | grep -v "^$" | tail -3 | tr '\n' ' ' || true)
    else
        log_warning "Dept Dashboard cache warm failed (exit code: $WARM_RC)"
        WARM_STATUS="WARN"
        WARM_NOTE="exit $WARM_RC — dashboards will compute on demand"
    fi
    rm -f "$WARM_OUT"
    record_step "warm dashboard cache" "$WARM_STATUS" "$((SECONDS - STEP_START))s" "$WARM_NOTE"
    echo
else
    record_step "warm dashboard cache" "SKIPPED" "0s" "set CEDAR_WARM_DASHBOARD_CACHE=true to run"
fi

echo

# ── Step 5: Warm Dept Trends tab caches ──────────────────────────────────────
WARM_TRENDS_CACHE="${CEDAR_WARM_TRENDS_CACHE:-auto}"
SHOULD_WARM_TRENDS=false
if [[ "$REFRESH_CAN_CONTINUE" == true ]]; then
    case "$WARM_TRENDS_CACHE" in
        true|TRUE|1|yes|YES) SHOULD_WARM_TRENDS=true ;;
        false|FALSE|0|no|NO) SHOULD_WARM_TRENDS=false ;;
        auto|AUTO|"")
            [[ "$MODE" == "production" ]] && SHOULD_WARM_TRENDS=true
            ;;
        *)
            log_warning "Unknown CEDAR_WARM_TRENDS_CACHE=$WARM_TRENDS_CACHE; skipping Dept Trends cache warm"
            SHOULD_WARM_TRENDS=false
            ;;
    esac
fi

if [[ "$SHOULD_WARM_TRENDS" == true ]]; then
    log_step "Step 5: Warm Dept Trends tab caches"
    STEP_START=$SECONDS
    WARM_TRENDS_RC=0
    WARM_TRENDS_STATUS="OK"
    WARM_TRENDS_NOTE=""
    WARM_TRENDS_OUT=$(mktemp)

    if [[ "$MODE" == "production" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            run_cmd /usr/bin/docker exec "$CONTAINER_NAME" \
                Rscript --vanilla "$CEDAR_CONTAINER_DIR/scripts/warm-dept-trends-cache.R"
        else
            /usr/bin/docker exec "$CONTAINER_NAME" \
                Rscript --vanilla "$CEDAR_CONTAINER_DIR/scripts/warm-dept-trends-cache.R" \
                2>&1 | tee "$WARM_TRENDS_OUT"
            WARM_TRENDS_RC=${PIPESTATUS[0]}
        fi
    else
        if [[ "$DRY_RUN" == true ]]; then
            run_cmd "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/scripts/warm-dept-trends-cache.R"
        else
            "${RSCRIPT_LOCAL[@]}" "$CEDAR_HOST_DIR/scripts/warm-dept-trends-cache.R" \
                2>&1 | tee "$WARM_TRENDS_OUT"
            WARM_TRENDS_RC=${PIPESTATUS[0]}
        fi
    fi

    if [[ $WARM_TRENDS_RC -eq 0 ]]; then
        log_success "Dept Trends caches warmed"
        WARM_TRENDS_NOTE=$(grep -E "(Complete|Campuses:|Departments:|Failures:)" "$WARM_TRENDS_OUT" 2>/dev/null \
            | grep -v "^$" | tail -3 | tr '\n' ' ' || true)
    else
        log_warning "Dept Trends cache warm failed (exit code: $WARM_TRENDS_RC)"
        WARM_TRENDS_STATUS="WARN"
        WARM_TRENDS_NOTE="exit $WARM_TRENDS_RC — tabs will compute on demand"
    fi
    rm -f "$WARM_TRENDS_OUT"
    record_step "warm Dept Trends caches" "$WARM_TRENDS_STATUS" "$((SECONDS - STEP_START))s" "$WARM_TRENDS_NOTE"
    echo
else
    record_step "warm Dept Trends caches" "SKIPPED" "0s" "set CEDAR_WARM_TRENDS_CACHE=true to run"
fi

echo

# ── Final summary ─────────────────────────────────────────────────────────────
TOTAL_DURATION=$((SECONDS - PIPELINE_START))
FINISH_TIME=$(date '+%Y-%m-%d %H:%M:%S')

echo "════════════════════════════════════════════════════"
if [[ "$PIPELINE_SUCCESS" == true ]]; then
    echo -e " ${GREEN}${BOLD}CEDAR Update Complete${NC}  $FINISH_TIME"
else
    echo -e " ${RED}${BOLD}CEDAR Update Finished with Errors${NC}  $FINISH_TIME"
fi
echo "════════════════════════════════════════════════════"
if [[ "$PIPELINE_SUCCESS" == true ]]; then
    echo -e " ✅ CEDAR Update Complete  $FINISH_TIME"
else
    echo -e " ❌ CEDAR Update Finished with Errors  $FINISH_TIME"
fi
echo "════════════════════════════════════════════════════"
echo "  Terms:    $START_TERM → $END_TERM"
echo "  Reports:  ${REPORTS[*]}"
echo "  Duration: ${TOTAL_DURATION}s total"
echo "  Log:      $LOG_FILE"
echo "────────────────────────────────────────────────────"
printf "  %-28s %-8s %-8s %s\n" "Step" "Status" "Time" "Notes"
echo "  ──────────────────────────────────────────────"
for i in "${!STEP_NAMES[@]}"; do
    status="${STEP_STATUSES[$i]}"
    case "$status" in
        OK)             symbol="✅" ;;
        SKIPPED)        symbol="➖" ;;   # not run: never shown as a success
        WARN)           symbol="⚠️" ;;
        FAILED|PARTIAL) symbol="❌" ;;
        *)          symbol="" ;;
    esac
    printf "  %-28s %-8s %-8s %s\n" \
        "${STEP_NAMES[$i]}" "$symbol" "${STEP_DURATIONS[$i]}" "${STEP_NOTES[$i]}"
done
echo "════════════════════════════════════════════════════"
echo

# ── Optional container log tail ───────────────────────────────────────────────
# Shows recent Shiny Server output without blocking (no -f flag)
if [[ "$MODE" == "production" && "$LOG_TAIL" -gt 0 ]]; then
    log_step "Last $LOG_TAIL lines of container logs:"
    /usr/bin/docker logs --tail "$LOG_TAIL" "$CONTAINER_NAME" 2>&1 || true
    echo
fi

# Propagate failures to cron and restart-cedar.sh --update. Status 2 says the
# only failure was a fetch that brought some reports and not others, and every
# later step ran on the ones that arrived: the tables on disk are newer than
# the app's and consistent, so restart-cedar.sh still reloads it.
if [[ "$PIPELINE_SUCCESS" == true ]]; then
    exit 0
elif [[ "$REFRESH_CAN_CONTINUE" == true ]]; then
    exit 2
fi
exit 1
