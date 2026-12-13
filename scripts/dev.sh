#!/usr/bin/env bash
# Docker-only first-hour workflow. No production Compose file or .env is read.
set -euo pipefail
cd "$(dirname "$0")/.."
action="${1:-help}"
case "$action" in
  up|restart|test|logs|down) ;;
  help|--help|-h)
    echo "Usage: bash scripts/dev.sh {up [--build]|restart|test|logs|down}"
    echo "Synthetic demo: http://localhost:${CEDAR_DEV_PORT:-3838}/"
    echo "up prepares data, building the runtime image only when its packages or Dockerfile changed"
    echo "(--build forces one); restart reloads edits; down preserves demo data."
    exit 0 ;;
  *) echo "Unknown command: $action" >&2; exit 2 ;;
esac
command -v docker >/dev/null || { echo "Install and start Docker Desktop first." >&2; exit 1; }
docker info >/dev/null 2>&1 || { echo "Docker is not running. Start Docker and retry." >&2; exit 1; }
compose=(docker compose --env-file /dev/null -p cedar-demo -f compose.dev.yml)
source scripts/disk-guard.sh

# What the runtime image is built from (Dockerfile.shiny's runtime stage): R
# and its packages. The source is mounted, so an edit anywhere else needs no
# build. A build is stamped with these files' fingerprint (compose.dev.yml's
# label); an image from before the stamp is current when it was built after
# they last changed in git and none is edited now.
RUNTIME_INPUTS=(Dockerfile.shiny renv.lock renv/activate.R scripts/r-environment.R)
runtime_inputs() { cat "${RUNTIME_INPUTS[@]}" | shasum -a 256 | cut -c1-16; }
runtime_current() {
  local image="$1" stamp created changed
  stamp="$(docker image inspect -f '{{index .Config.Labels "cedar.runtime-inputs"}}' "$image" 2>/dev/null)" || return 1
  if [ -n "$stamp" ] && [ "$stamp" != "<no value>" ]; then
    [ "$stamp" = "$(runtime_inputs)" ]
    return
  fi
  [ -z "$(git status --porcelain -- "${RUNTIME_INPUTS[@]}" 2>/dev/null)" ] || return 1
  changed="$(TZ=UTC git log -1 --format=%cd --date=format-local:%Y-%m-%dT%H:%M:%S -- "${RUNTIME_INPUTS[@]}" 2>/dev/null)"
  [ -n "$changed" ] || return 1
  created="$(docker image inspect -f '{{.Created}}' "$image" | cut -c1-19)"
  [[ "$created" > "$changed" ]]
}

case "$action" in
  up)
    # Do not let a running worker read a half-published new synthetic bundle.
    "${compose[@]}" stop cedar-dev
    if [ "${2:-}" = "--build" ] || ! runtime_current "${CEDAR_DEV_IMAGE:-cedar-demo-runtime}"; then
      cedar_require_free_space 5 "build the demo's runtime image"
      echo "[demo] building the runtime image (its packages or Dockerfile changed, or --build)…"
      CEDAR_RUNTIME_INPUTS="$(runtime_inputs)" "${compose[@]}" up -d --build --force-recreate
      cedar_prune_after_build
    else
      cedar_require_free_space 2 "start the demo"
      echo "[demo] the runtime image is current; starting it without a build."
      "${compose[@]}" up -d --no-build --force-recreate
    fi
    echo "Open http://localhost:${CEDAR_DEV_PORT:-3838}/ (first app load takes a little longer)."
    echo "Save edits, then: bash scripts/dev.sh restart"
    ;;
  restart)
    "${compose[@]}" restart cedar-dev
    echo "Refresh http://localhost:${CEDAR_DEV_PORT:-3838}/ to load your edits."
    ;;
  test)
    # Fresh, disposable source snapshot: tests may write diagnostic fixtures.
    # Standard data/output and .env/.Renviron paths are Docker-ignored.
    # The fixture gate does not load machine-local production configuration.
    cedar_require_free_space 5 "build the test image"
    docker build --platform linux/amd64 -f Dockerfile.shiny --target app -t cedar-demo-tests .
    cedar_prune_after_build
    docker run --rm --platform linux/amd64 --user root --entrypoint bash cedar-demo-tests ./run-tests.sh
    ;;
  logs) "${compose[@]}" logs --tail 100 -f cedar-dev demo-init ;;
  down) "${compose[@]}" down ;;
esac
