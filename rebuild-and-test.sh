#!/usr/bin/env bash
# The local app: CEDAR on the institutional data at http://localhost:3838/,
# serving this checkout's source (compose.local.yml mounts it over the copy the
# image baked).
#
#   ./rebuild-and-test.sh [--build] [tab-slug]
#
# Restarts the app, or starts it, and waits until it answers and has built its
# shared pages ahead, so what it shows is this checkout as it stands. A change
# needs no image build. --build rebuilds the image first, which only a package
# or a Dockerfile change needs; the R-package layer is cached, so only the
# `COPY . .` layer re-runs. Pass a tab slug (registration, course-formats, …)
# to print a link straight to that page.
#
# The app is always up on a development machine (AGENTS.md, "Working and
# deploying"). Anything that takes port 3838, such as the synthetic stack,
# puts it back with this script.
#
# Requires CEDAR_DATA_DIR in .env for the data volume mount.
set -euo pipefail
cd "$(dirname "$0")"

URL="http://localhost:3838/"
compose=(docker compose -f docker-compose.yml -f compose.local.yml)
build=0; tab=""
for arg in "$@"; do
  case "$arg" in
    --build) build=1 ;;
    -h|--help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "Unknown option: $arg" >&2; exit 2 ;;
    *) tab="$arg" ;;
  esac
done

# One CEDAR app, one port: say what holds it rather than fail inside compose.
holder="$(docker ps --format '{{.Names}} {{.Ports}}' | awk '/:3838->/ && $1 != "cedar-shiny" {print $1}' | head -1)"
if [ -n "$holder" ]; then
  echo "[local app] port 3838 is held by $holder. Stop it first (the synthetic stack: bash scripts/dev.sh down)." >&2
  exit 1
fi

# Free disk first (scripts/disk-guard.sh): a build writes a new image before
# the old one goes; a restart builds the shared pages ahead.
source scripts/disk-guard.sh
if [ "$build" -eq 1 ]; then
  cedar_require_free_space 5 "build the app image"
else
  cedar_require_free_space 1 "restart the local app"
fi

since="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
mounted() {
  docker inspect cedar-shiny --format '{{range .Mounts}}{{println .Destination}}{{end}}' 2>/dev/null |
    grep -qx '/srv/shiny-server/cedar/R'
}
if [ "$build" -eq 1 ]; then
  echo "[local app] building the image, then starting the app on this checkout…"
  "${compose[@]}" up -d --build --force-recreate cedar-shiny
  cedar_prune_after_build
elif mounted && [ "$(docker inspect -f '{{.State.Running}}' cedar-shiny 2>/dev/null)" = "true" ]; then
  echo "[local app] restarting the app on this checkout…"
  "${compose[@]}" restart cedar-shiny
else
  # Not running, or running the image's own source: recreate it with the mounts.
  echo "[local app] starting the app on this checkout…"
  "${compose[@]}" up -d --no-build --force-recreate cedar-shiny
fi

echo "[local app] waiting for ${URL} …"
# Shiny Server starts the app's R process (global.R, the data load) on the
# first request; --max-time keeps a request it never answers from holding the
# loop past its tries.
up=0
for _ in $(seq 1 120); do
  if curl -sf --max-time 20 -o /dev/null "${URL}"; then up=1; break; fi
  sleep 3
done
[ "${up}" -eq 1 ] || { echo "[local app] timed out waiting for the app"; docker logs --tail 40 cedar-shiny; exit 1; }

# The shared pages built ahead log "[preload] N of M: …" as each finishes
# (cedar_preload_shared_results()); wait for this start's last one. A machine
# that builds none ahead (cedar_preload_pages <- FALSE in its
# config/shiny_config.R) logs "[preload] off: …" as it starts, and is ready now.
# Counted, not `grep -q`: that stops reading at its first match, and under
# pipefail the log's broken pipe would read as no match.
preload_off="$(docker logs --since "$since" cedar-shiny 2>&1 | grep -c '\[preload\] off:' || true)"
if [ "${preload_off:-0}" != "0" ]; then
  echo "[local app] ready: no page is built ahead on this machine (cedar_preload_pages is FALSE); each builds when first opened."
else
  echo "[local app] answering; waiting for the pages it builds ahead…"
  done_preload=0
  for _ in $(seq 1 100); do
    last="$(docker logs --since "$since" cedar-shiny 2>&1 | grep '\[preload\] [0-9]* of [0-9]*:' | tail -1 || true)"
    n="$(printf '%s' "$last" | sed -n 's/.*\[preload\] \([0-9]*\) of \([0-9]*\):.*/\1 \2/p')"
    if [ -n "$n" ] && [ "${n% *}" = "${n#* }" ]; then done_preload=1; break; fi
    sleep 6
  done
  failed="$(docker logs --since "$since" cedar-shiny 2>&1 | grep '\[preload\]' | grep -ci 'fail' || true)"
  if [ "$done_preload" -eq 1 ]; then
    echo "[local app] ready: ${n#* } pages built ahead, ${failed} failed."
  else
    echo "[local app] answering, but the pages built ahead had not all finished after 10 minutes."
  fi
  if [ "$failed" != "0" ]; then
    docker logs --since "$since" cedar-shiny 2>&1 | grep '\[preload\]' | grep -i 'fail' | cut -c1-200
  fi
fi

if [ -n "${tab}" ]; then
  echo "[local app] browse: ${URL}?tab=${tab}"
else
  echo "[local app] browse: ${URL}"
fi
