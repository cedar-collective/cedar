# Free disk before heavy local work, and after an image build.
# Sourced (not run) by run-tests.sh, rebuild-and-test.sh and scripts/dev.sh.
#
# A development Mac with little free disk fails in ways that do not name
# their cause: Docker hangs or reports an input/output error, and a test run
# stops halfway. A run itself takes more for a while (swap, image layers,
# temporary files), so the check is at the start, with room to spare.
#
#   cedar_require_free_space <GB> "<what>"   stop (exit 3) when the volume
#       holding the checkout has less than <GB> free, saying how much is free
#       and what Docker holds.
#   cedar_prune_after_build                  remove the images a build left
#       untagged (the one it replaced), and say how much is free.
#
# The check applies on macOS by default. CEDAR_MIN_FREE_GB, when set, applies
# that one minimum everywhere instead (0 skips the check); CI and production
# have disks of their own and do not set it.

cedar_free_gb() {
  df -Pk "${1:-.}" | awk 'NR == 2 { printf "%.1f", $4 / 1048576 }'
}

cedar_require_free_space() {
  local need="$1" what="$2" free
  if [ -n "${CEDAR_MIN_FREE_GB:-}" ]; then
    need="$CEDAR_MIN_FREE_GB"
  elif [ "$(uname -s)" != "Darwin" ]; then
    return 0
  fi
  if [ "$need" = "0" ]; then return 0; fi
  free="$(cedar_free_gb .)"
  if awk -v f="$free" -v n="$need" 'BEGIN { exit !(f < n) }'; then
    {
      echo ""
      echo "[disk] Not enough free disk to ${what}: ${free} GB free, ${need} GB wanted."
      echo "[disk] With the disk full, Docker hangs and a run stops halfway without saying why."
      if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
        echo "[disk] What Docker holds:"
        docker system df
      fi
      echo "[disk] Free some space and run it again, or set CEDAR_MIN_FREE_GB=0 to run it anyway."
    } >&2
    exit 3
  fi
}

cedar_prune_after_build() {
  # Only images left with no tag: a build's previous image. Tagged images, the
  # build cache (which keeps the R-package layer from re-running) and
  # containers are left alone.
  if ! docker image prune -f >/dev/null; then
    echo "[disk] could not remove the untagged images; see: docker images -f dangling=true" >&2
  fi
  echo "[disk] after the build: $(cedar_free_gb .) GB free"
}
