#!/bin/bash
set -e

# Force UTF-8 so shiny-server's R worker reads qs2 data without "translating to
# UTF-8" locale warnings. Belt-and-suspenders with the ENV in Dockerfile.shiny,
# since shiny-server does not always pass it through.
export LANG=C.UTF-8 LC_ALL=C.UTF-8

# shiny-server starts its R worker with a clean environment (HOME, PATH, LANG
# and R's own variables), so a variable Compose passes to the container never
# reaches the app. Hand the ones the app reads to the worker through its user
# .Renviron, written fresh at every start so a removed value is removed, and
# readable by this user only. A single-quoted .Renviron value is literal; a
# value holding a single quote or a line break cannot be written that way, and
# the container stops rather than start with the gate silently closed.
worker_renviron="$HOME/.Renviron"
( umask 077; : > "$worker_renviron" )
# hand_password NAME WHAT_STAYS_CLOSED: write the password variable NAME to the
# worker's .Renviron, or say what stays closed without it.
hand_password() {
  local name="$1" value="${!1:-}"
  if [ -n "$value" ]; then
    case "$value" in
      *"'"*|*$'\n'*)
        echo "[entrypoint.sh] $name holds a single quote or a line break, which .Renviron cannot carry. Choose another password." >&2
        exit 1 ;;
    esac
    printf "%s='%s'\n" "$name" "$value" >> "$worker_renviron"
  else
    echo "[entrypoint.sh] $name is not set: $2"
  fi
}
hand_password CEDAR_DFW_PASSWORD "instructor-level results stay closed."
hand_password CEDAR_ADMIN_PASSWORD "Admin's clear-cache and reset-timing buttons stay locked."
# How many of the most-analysed courses have Course Dynamics > Downstream built
# ahead at start (global.R; ten when unset, 0 for none). Digits only, checked
# here so a mistyped value stops the container and is not read as ten.
if [ -n "${CEDAR_PRELOAD_COURSES:-}" ]; then
  case "$CEDAR_PRELOAD_COURSES" in
    *[!0-9]*)
      echo "[entrypoint.sh] CEDAR_PRELOAD_COURSES must be a whole number, 0 or more; it is '$CEDAR_PRELOAD_COURSES'." >&2
      exit 1 ;;
  esac
  printf "CEDAR_PRELOAD_COURSES=%s\n" "$CEDAR_PRELOAD_COURSES" >> "$worker_renviron"
fi
# Whether each college's Retention is built ahead, falls only (global.R; 1
# when unset, 0 for none).
if [ -n "${CEDAR_PRELOAD_COLLEGES:-}" ]; then
  case "$CEDAR_PRELOAD_COLLEGES" in
    0|1) ;;
    *)
      echo "[entrypoint.sh] CEDAR_PRELOAD_COLLEGES must be 1 or 0; it is '$CEDAR_PRELOAD_COLLEGES'." >&2
      exit 1 ;;
  esac
  printf "CEDAR_PRELOAD_COLLEGES=%s\n" "$CEDAR_PRELOAD_COLLEGES" >> "$worker_renviron"
fi
# How much the cache every session shares keeps, in megabytes (global.R; 200,
# Shiny's own limit, when unset). Digits only, checked here so a mistyped
# value stops the container; global.R refuses one under 100.
if [ -n "${CEDAR_SHARED_CACHE_MB:-}" ]; then
  case "$CEDAR_SHARED_CACHE_MB" in
    *[!0-9]*)
      echo "[entrypoint.sh] CEDAR_SHARED_CACHE_MB must be a whole number of megabytes; it is '$CEDAR_SHARED_CACHE_MB'." >&2
      exit 1 ;;
  esac
  printf "CEDAR_SHARED_CACHE_MB=%s\n" "$CEDAR_SHARED_CACHE_MB" >> "$worker_renviron"
fi

# Forward shiny-server R process logs to Docker stdout as they appear.
# Shiny Server writes each session's R stderr to a new timestamped file in
# /var/log/shiny-server/. This loop tails any new .log files so they appear
# in `docker logs` / the terminal window.
mkdir -p /var/log/shiny-server
log_watch_marker="/tmp/cedar-shiny-log-watch-start.$$"
touch "$log_watch_marker"
(
  declare -A offsets
  while true; do
    for f in /var/log/shiny-server/*.log; do
      [ -f "$f" ] || continue
      size=$(stat -c %s "$f" 2>/dev/null || true)
      [ -n "$size" ] || continue
      if [ -z "${offsets[$f]+x}" ]; then
        # Retained logs from a previous container run are not replayed.
        if [ "$f" -nt "$log_watch_marker" ]; then offsets[$f]=0; else offsets[$f]=$size; fi
      fi
      start=${offsets[$f]}
      if [ "$size" -lt "$start" ]; then start=0; fi
      if [ "$size" -gt "$start" ]; then
        tail -c +$((start + 1)) "$f" 2>/dev/null || true
        offsets[$f]=$size
      fi
    done
    sleep 2
  done
) &

# Start Shiny Server in the foreground (keeps the container alive)
exec /usr/bin/shiny-server
