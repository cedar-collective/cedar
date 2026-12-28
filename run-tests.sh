#!/usr/bin/env bash
# The standard CEDAR test procedure. Run this; do not assemble it by hand.
#
#   ./run-tests.sh              # static checks + the whole R suite (no browser)
#   ./run-tests.sh --changed    # read the diff; run only the checks it implies,
#                               # and only the R test files a page change reaches
#   ./run-tests.sh --e2e        # ...plus two representative report scenarios
#   ./run-tests.sh --e2e nav    # one browser suite against the running app
#   ./run-tests.sh --e2e reports # full institutional report tour, without rebuild
#   ./run-tests.sh --all        # rebuild, then all institutional browser suites
#   ./run-tests.sh --all smoke  # rebuild, then only the short smoke check
#   ./run-tests.sh --e2e --fresh  # restart the app, then time its first sessions
#   ./run-tests.sh --all --fresh  # the same on a rebuilt container (tests the diff)
#   ./run-tests.sh --test-image cedar:ci --e2e demo  # R in Docker; browser on host
#   ./run-tests.sh --project-library  # same suite, prepared native dependencies
#   ./run-tests.sh --times      # what the last runs took, and the slowest test files
#
# ORDER IS THE POINT. The stages run cheapest-first, and a failure stops the run:
#
#   1. check-ids   seconds, no app     catches stale selectors, which otherwise
#                                      surface 30 minutes later as a browser
#                                      timeout that reads like a broken feature
#   2. R suite     no app             catches logic regressions
#   3. e2e         needs current app  checks the selected browser behavior
#
# Run static and R checks before browser verification. After diagnosis, focused
# reruns can use the committed browser script if application/R code is unchanged.
set -uo pipefail
cd "$(dirname "$0")"

# Force a working UTF-8 locale before any R runs.
#
# This is not cosmetic. --vanilla skips .Rprofile, and .Rprofile is what
# guarantees UTF-8 for interactive and plain-Rscript sessions. Without it R
# starts in the C locale and mangles multibyte bytes — CEDAR source and config
# use real Unicode glyphs (em dash, >=, arrows) rather than \uXXXX escapes.
# Locale aliases differ by OS, and an invalid inherited LC_ALL can still contain
# the text "UTF-8" while R silently falls back to C. Probe each candidate and
# accept it only when `locale charmap` confirms UTF-8.
_cedar_utf8_locale=""
for loc in "${LC_ALL:-}" C.UTF-8 C.utf8 en_US.UTF-8 en_US.utf8; do
  [ -n "$loc" ] || continue
  _charmap="$(LC_ALL="$loc" locale charmap 2>/dev/null || true)"
  case "$_charmap" in
    UTF-8|UTF8) _cedar_utf8_locale="$loc"; break ;;
  esac
done
: "${_cedar_utf8_locale:?no working UTF-8 locale available; install one or set LC_ALL manually}"
export LC_ALL="$_cedar_utf8_locale"
unset _cedar_utf8_locale _charmap
echo "locale: LC_ALL=$LC_ALL"

E2E=0; REBUILD=0; ONLY=""; TEST_IMAGE=""; PROJECT_LIBRARY=0; CHANGED=0; SKIP_R=0; FRESH=0; TIMES=0
SELECTED=()   # populated by --changed; empty means "use ONLY / the default"
R_TESTS=""    # populated by --changed: the R test files the diff reaches; empty means all
R_TESTS_COUNT=""
RUN_WHAT="${*:-(R gate)}"
while [ "$#" -gt 0 ]; do
  arg="$1"
  case "$arg" in
    --e2e)  E2E=1 ;;
    --all)  E2E=1; REBUILD=1 ;;
    --fresh) E2E=1; FRESH=1 ;;
    --changed) CHANGED=1 ;;
    --times) TIMES=1 ;;
    --project-library) PROJECT_LIBRARY=1 ;;
    --test-image)
      if [ "$#" -lt 2 ] || [ -z "$2" ] || [[ "$2" == -* ]]; then
        echo "--test-image requires a prebuilt Docker image name" >&2; exit 2
      fi
      TEST_IMAGE="$2"; shift ;;
    --help|-h) sed -n '2,27p' "$0"; exit 0 ;;
    -*) echo "unknown flag: $arg"; exit 2 ;;
    *)
      if [ -n "$ONLY" ]; then echo "only one e2e suite may be selected" >&2; exit 2; fi
      ONLY="$arg" ;;
  esac
  shift
done
if [ "$PROJECT_LIBRARY" -eq 1 ] && [ -n "$TEST_IMAGE" ]; then
  echo "--project-library is native-only; do not combine with --test-image" >&2; exit 2
fi
export CEDAR_TEST_PROJECT_LIBRARY="$PROJECT_LIBRARY"

# ── What a run took ──────────────────────────────────────────────────────────
#
# Nothing said what the gate cost, so nobody could see it grow: in six weeks
# the R suite went from about two minutes to five and a half, and the browser
# suites from 13 to 32, one reasonable test at a time. Every run now prints
# the time each stage took and the slowest R test files, and adds them to a
# file on this machine (git-ignored; delete it whenever). --times reads it.
# One row a run, a stage and an R test file, tab-separated:
#   run  at  commit  what  kind (run | stage | test-file)  name  seconds  result
: "${CEDAR_RUN_TIMES:=tests/.run-times.tsv}"
clock() { printf '%d:%02d' $(( $1 / 60 )) $(( $1 % 60 )); }
show_times() {
  if [ ! -s "$CEDAR_RUN_TIMES" ]; then
    echo "no run has been timed yet ($CEDAR_RUN_TIMES)"
    return 0
  fi
  # The R stage writes its test files' rows as it ends and the run's own rows
  # follow at the end of the run, so everything is kept by run and read at END.
  awk -F '\t' -v file="$CEDAR_RUN_TIMES" -v show="${CEDAR_RUN_TIMES_SHOW:-15}" '
    function clock(s) { return sprintf("%d:%02d", int(s / 60), int(s) % 60) }
    $5 == "run" { n++; run[n] = $1; at[n] = $2; commit[n] = $3; what[n] = $4; total[n] = $7; result[n] = $8 }
    $5 == "stage" {
      if ($6 ~ /^R test suite/) { r[$1] = clock($7); whole[$1] = 1 }
      else if ($6 ~ /^R tests the change reaches/) { r[$1] = clock($7) "*"; some = 1 }
      else if ($6 ~ /^e2e: /) browser[$1] += $7
    }
    $5 == "test-file" { files[$1] = files[$1] sprintf("%09.1f\t%s\n", $7, $6) }
    END {
      from = n > show ? n - show + 1 : 1
      printf "the last %d of %d runs (%s)\n", n - from + 1, n, file
      printf "  %-16s  %-9s  %6s  %7s  %7s  %-6s  %s\n", "when", "commit", "total", "R tests", "browser", "result", "what"
      for (i = from; i <= n; i++) {
        id = run[i]
        printf "  %-16s  %-9s  %6s  %7s  %7s  %-6s  %s\n", substr(at[i], 1, 10) " " substr(at[i], 12, 5), commit[i],
               clock(total[i]), (id in r) ? r[id] : "-", (id in browser) ? clock(browser[id]) : "-", result[i], what[i]
        if ((id in whole) && (id in files)) last = i
      }
      if (some) print "  * only the test files the change reached"
      if (last) {
        printf "\nthe slowest R test files, the last time the whole suite ran (%s):\n", substr(at[last], 1, 10) " " substr(at[last], 12, 5)
        count = split(files[run[last]], rows, "\n") - 1
        for (i = 1; i <= count; i++) for (j = i + 1; j <= count; j++) if (rows[j] > rows[i]) { t = rows[i]; rows[i] = rows[j]; rows[j] = t }
        for (i = 1; i <= count && i <= 10; i++) { split(rows[i], f, "\t"); printf "  %7.1f s  %s\n", f[1], f[2] }
      }
    }' "$CEDAR_RUN_TIMES"
}
if [ "$TIMES" -eq 1 ]; then
  show_times
  exit 0
fi

# Validate selection before spending time on R or starting an app.
suites=(fresh-start harness admin reports-smoke nav enrollment-projections course-dynamics-deeplink course-picker waitlist-deeplink waitlist-reconciliation gen-ed-deeplink gen-ed-grads credit-timeline course-impact-covariates course-cohort later-course downstream-glance course-topics course-sections concurrent-by-major dfw-rates repeated-courses course-formats course-pairs drops college retention-dashboard graduation holds card-gallery theme start-page run-buttons page-loading degree-explorer demo)
REPORT_SCOPE=smoke

# ── --changed: pick the smallest defensible set of checks for this diff ───────
#
# The browser stages need a rebuilt container and several minutes; the R suite
# needs neither. Most changes touch only one of the two, but it is easier to
# type --all than to work out which, so a one-line calculation edit ends up
# paying for a full browser tour. This reads the diff and says what is actually
# required, with its reasoning, so the choice is visible rather than habitual.
#
# It only ever selects checks. It never claims a release pass. A change to a
# calculation selects no browser suite: its R tests check the numbers.
plan_from_changes() {
  local base="" ref candidate files f head work
  # Where this branch left main. The local main of a clone that works in
  # branches and worktrees is rarely pulled, and against a main weeks old the
  # diff is everyone's work since (ISSUES M78). So ask origin/main as well,
  # as it stood at the last fetch, and take the later of the two.
  #
  # On main itself the local main is HEAD. With an issue in hand that is the
  # point to compare with: what is not committed is the issue, and the day's
  # earlier commits were each checked before they were made. With nothing in
  # hand it made the day's commits no change at all, and the end-of-day run
  # selected no browser suite (ISSUES M110): there the diff is the one with
  # origin/main, which is what the push will deploy.
  head="$(git rev-parse HEAD 2>/dev/null || true)"
  work="$({ git diff --name-only HEAD 2>/dev/null; git ls-files --others --exclude-standard; } | sed '/^$/d')"
  for ref in origin/main main; do
    candidate="$(git merge-base HEAD "$ref" 2>/dev/null || true)"
    [ -n "$candidate" ] || continue
    [ "$ref" = main ] && [ "$candidate" = "$head" ] && [ -z "$work" ] && continue
    if [ -z "$base" ] || git merge-base --is-ancestor "$base" "$candidate" 2>/dev/null; then
      base="$candidate"
    fi
  done
  if [ -n "$base" ]; then
    files="$(git diff --name-only "$base" HEAD; git diff --name-only; git ls-files --others --exclude-standard)"
  else
    files="$(git diff --name-only; git ls-files --others --exclude-standard)"
  fi
  # Deleted paths still appear in the diff. Selecting a suite for one asks for a
  # script that no longer exists, which aborts the run before anything is tested.
  # The R tests' reach is asked about every path, the deleted ones among them.
  local every_path
  every_path="$(printf '%s\n' "$files" | sed '/^$/d' | sort -u)"
  files="$(printf '%s\n' "$every_path" | while IFS= read -r p; do
    [ -e "$p" ] && printf '%s\n' "$p"
  done)"
  if [ -z "$files" ]; then
    echo "  (no changes detected — defaulting to the R gate)"
    return
  fi

  # A file the projection model is hashed from: the deploy after the merge
  # rebuilds both bundles, which nothing said until it had (ISSUES M77).
  local model_source
  if ! model_source="$(printf '%s\n' "$files" | bash scripts/projection-model-source.sh --touched)"; then
    echo "  could not read the projection model-source list (scripts/projection-model-source.sh)" >&2
    exit 2
  fi

  local need_r=0 need_browser=0 need_smoke=0 need_deps=0 need_fresh=0 only_docs=1
  local -a browser_suites=()
  local reason
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    reason=""
    case "$f" in
      # Rendered surfaces: the R suite does not load modules, so only a browser
      # can tell whether these still render.
      ui.R|server.R|R/modules/*|www/*)
        need_r=1; need_browser=1; need_smoke=1; only_docs=0; reason="rendered surface -> R + browser" ;;
      # A browser script only needs its own suite.
      tests/e2e/*.test.mjs)
        only_docs=0; need_browser=1
        browser_suites+=("$(basename "$f" .test.mjs)")
        reason="browser suite" ;;
      tests/e2e/lib.mjs|tests/e2e/check-ids.mjs|tests/e2e/package*.json)
        only_docs=0; need_browser=1; browser_suites+=(harness); reason="shared harness -> harness suite" ;;
      # Dependency/toolchain: verify the environment, not the analytics.
      renv.lock|Dockerfile*|scripts/r-environment.R|.github/workflows/*|compose*.yml|docker-compose.yml)
        need_r=1; need_deps=1; only_docs=0; reason="toolchain -> dependency check + R" ;;
      # The synthetic institution is exercised by the demo browser suite.
      dev/*)
        need_r=1; need_browser=1; browser_suites+=(demo); only_docs=0; reason="synthetic data -> R + demo" ;;
      # What the app does as it starts, and so what its first readers wait for.
      # Only a process just started shows it, and only a rebuilt one has the diff.
      global.R|entrypoint.sh)
        need_r=1; need_fresh=1; only_docs=0; reason="how the app starts -> R suite + first sessions" ;;
      # Everything else under R/ plus the fixtures is pure computation.
      R/*|tests/testthat/*|config/*|setup.R)
        need_r=1; only_docs=0; reason="computation -> R suite" ;;
      # The definitions and the sections' paragraphs: the app reads them, and
      # so do the tests of the pages that show them.
      docs/_data/*)
        need_r=1; only_docs=0; reason="text the app reads -> R tests" ;;
      docs/*|*.md)
        reason="docs only" ;;
      *)
        need_r=1; only_docs=0; reason="unclassified -> R suite" ;;
    esac
    if printf '%s\n' "$model_source" | grep -F -x -q -- "$f"; then
      reason="${reason}; PROJECTION MODEL SOURCE"
    fi
    printf '  %-44s %s\n' "$f" "$reason"
  done <<< "$files"

  if [ -n "$model_source" ]; then
    echo "  => projection model source is in this diff: $(printf '%s' "$model_source" | tr '\n' ' ')"
    echo "     Merged, it makes the next deploy rebuild both projection bundles: about 45"
    echo "     minutes of a deploy step that is stopped at 60 (ISSUES M77, I6). If no"
    echo "     projection reads the change, it belongs in a file that is not on the list"
    echo "     (bash scripts/projection-model-source.sh prints it). If the model did"
    echo "     change, say so in the pull request and merge it by itself."
  fi

  if [ "$only_docs" -eq 1 ]; then
    echo "  => documentation only: no R or browser run required"
    SKIP_R=1; E2E=0
    return
  fi
  [ "$need_deps" -eq 1 ] && echo "  => also verify pinned dependencies (scripts/r-environment.R check)"
  if [ "$need_fresh" -eq 1 ]; then
    echo "  => the app's start changed. This run does not cover it; afterwards:"
    echo "       ./run-tests.sh --all --fresh                          # rebuild, then its first sessions"
    echo "       bash scripts/dev.sh up && ./run-tests.sh --e2e demo   # the synthetic app still starts"
  fi
  if [ "$need_browser" -eq 1 ]; then
    E2E=1
    # The suites a change to a page reaches: its own, and through a shared
    # helper the suites of the pages that use it. The reports smoke run goes
    # with them, as it always has with a change to the rendered surface.
    [ "$need_smoke" -eq 1 ] && browser_suites+=(reports-smoke)
    reach_browser_suites "$base" "$every_path"
    while IFS= read -r s; do
      [ -n "$s" ] && browser_suites+=("$s")
    done <<< "$REACHED_SUITES"
    if [ "${#browser_suites[@]}" -gt 0 ]; then
      # Run every implicated suite. Picking one and telling the reader to run
      # the rest by hand is how a suite gets skipped and a regression ships.
      while IFS= read -r s; do
        [ -n "$s" ] || continue
        [ -f "tests/e2e/$s.test.mjs" ] || continue
        SELECTED+=("$s")
      done <<< "$(printf '%s\n' "${browser_suites[@]}" | sort -u)"
    fi
    [ "${#SELECTED[@]}" -eq 0 ] && SELECTED=(reports-smoke)
    # demo asserts synthetic values and the rest read institutional data. Both
    # stacks now serve 3838 and only one can run, so a mixed set cannot be
    # satisfied by any single app — split it and say which run needs which.
    if [ "${#SELECTED[@]}" -gt 1 ] && [[ " ${SELECTED[*]} " == *" demo "* ]]; then
      local keep=()
      for s in "${SELECTED[@]}"; do [ "$s" = "demo" ] || keep+=("$s"); done
      SELECTED=("${keep[@]}")
      echo "  => demo needs the synthetic app; the others need the institutional one."
      echo "     Run this set now, then: bash scripts/dev.sh up && ./run-tests.sh --e2e demo"
    fi
    leave_out_passed_suites
    if [ "${#SELECTED[@]}" -eq 0 ]; then
      echo "  => no browser suite left to run"
      E2E=0
    elif [ "$REPORT_SCOPE" = all ] && [[ " ${SELECTED[*]} " == *" reports-smoke "* ]]; then
      echo "  => browser suites: ${SELECTED[*]} (the whole report tour)"
    else
      echo "  => browser suites: ${SELECTED[*]}"
    fi
  fi
  # The end-of-day run, with nothing uncommitted: the suites nothing has run
  # in a week.
  if [ -z "$work" ]; then add_overdue_suites; fi
  if [ "$need_r" -eq 1 ]; then
    # The issue in hand is what is not committed yet. Main is pushed once a
    # day, so the diff since origin/main is every issue of the day, each one
    # checked before its commit; asked about all of them, the first that
    # touched shared code would make every later run the whole suite. With
    # nothing uncommitted (a pull request's check, a run after the commit)
    # the question is the whole diff.
    local in_hand
    in_hand="$({ git diff --name-only HEAD 2>/dev/null; git ls-files --others --exclude-standard; } | sed '/^$/d' | sort -u)"
    if [ -n "$in_hand" ] && [ -n "$base" ] && [ "$in_hand" != "$every_path" ]; then
      focus_r_tests HEAD "$in_hand" "what is not committed yet"
    else
      focus_r_tests "$base" "$every_path" ""
    fi
  else
    SKIP_R=1
  fi
}

# ── --changed: the browser suites the diff can reach ─────────────────────────
#
# A change to a page selected reports-smoke alone, and the page's own suites
# ran only when someone remembered them: three of Course Dynamics' failed for
# two days before anyone ran one (ISSUES I111, M88). scripts/suite-reach.R
# reads which suites a change to the rendered surface reaches (its header says
# how): the page's own, and through a shared helper the suites of the pages
# that use it. Past a dozen suites, the suites that visit many pages stand in
# for the pages they visit, the report tour run whole among them. A question
# with no answer runs the report tour.
#
# $1 the commit the paths changed since, $2 the paths, a line each. Sets
# REACHED_SUITES (a line each) and, for the tour, REPORT_SCOPE.
REACHED_SUITES=""
reach_browser_suites() {
  local base="$1" before answer first f text
  local -a paths=()
  before="$(mktemp -d)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in ui.R|server.R|R/modules/*.R) ;; *) continue ;; esac
    paths+=("$f")
    [ -n "$base" ] || continue
    if text="$(git show "$base:$f" 2>/dev/null)"; then
      mkdir -p "$before/$(dirname "$f")"
      printf '%s\n' "$text" > "$before/$f"
    fi
  done <<< "$2"
  if [ "${#paths[@]}" -eq 0 ]; then
    rm -rf "${before:?}"
    return
  fi
  answer="$(Rscript --vanilla scripts/suite-reach.R --base-dir "$before" "${paths[@]}" 2>&1)" || true
  rm -rf "${before:?}"
  first="$(printf '%s\n' "$answer" | sed -n 1p)"
  case "$first" in
    SUITES*)
      REACHED_SUITES="$(printf '%s\n' "${first#SUITES}" | tr ' ' '\n' | sed '/^$/d')"
      case "$(printf '%s\n' "$answer" | sed -n 2p)" in "REPORTS all") REPORT_SCOPE=all ;; esac
      echo "  => browser suites the change reaches:"
      printf '%s\n' "$answer" | sed -n '3,$p' | sed 's/^  /       /'
      ;;
    *)
      REACHED_SUITES="reports-smoke"; REPORT_SCOPE=all
      echo "  => the report tour: scripts/suite-reach.R gave no answer"
      printf '%s\n' "$answer" | sed -n '1,3p' | sed 's/^/       /'
      ;;
  esac
}

# ── --changed: a suite that passed today on code it reads the same ───────────
#
# The end-of-day run repeated every suite the day's issues had each run before
# their commits; on 2026-12-23 that was most of two hours. A pass is now kept
# with the tree it ran on (tests/.suite-passes.tsv, git-ignored, on this
# machine), and --changed leaves a selected suite out when it passed today and
# nothing changed since reaches it: no file the app reads other than R code,
# and no R code scripts/suite-reach.R traces to the suite. A pass is kept only
# when the app served this checkout from an R process started after the
# checkout's last edit, so a suite run against an app nobody restarted earns
# nothing. A suite named with --e2e, and every suite of --all, always runs.
#
# A row a pass, tab-separated:  day  suite  report scope (- for none)  tree
: "${CEDAR_SUITE_PASSES:=tests/.suite-passes.tsv}"

# The tree of the checkout as it stands, with what is not committed and what
# is new: the code a pass is kept against. It is written through an index of
# its own, so neither the checkout nor its index changes.
working_tree_id() {
  local index tree
  index="$(mktemp -u)"
  if GIT_INDEX_FILE="$index" git read-tree HEAD 2>/dev/null &&
     GIT_INDEX_FILE="$index" git add -A . 2>/dev/null &&
     tree="$(GIT_INDEX_FILE="$index" git write-tree 2>/dev/null)" && [ -n "$tree" ]; then
    rm -f "$index"
    printf '%s\n' "$tree"
    return 0
  fi
  rm -f "$index"
  return 1
}

# $1 a suite, $2 its report scope: the tree of its last pass today, if any. A
# pass of the whole report tour stands for any scope of it.
passed_today_on() {
  [ -s "$CEDAR_SUITE_PASSES" ] || return 0
  awk -F '\t' -v day="$(date +%Y-%m-%d)" -v suite="$1" -v scope="$2" '
    $1 == day && $2 == suite && ($3 == scope || $3 == "all") { tree = $4 }
    END { if (tree != "") print tree }' "$CEDAR_SUITE_PASSES"
}

# What changed between tree $1 and tree $2, as one line: "EVERY <path>" when a
# file changed that the app reads and reach is not read for (a style sheet, a
# setting, the institution's files, how the app starts, the suites' shared
# library), "SUITES a b c" for the suites the changed R code reaches, or
# "SUITES" when nothing a suite reads changed.
changes_since_tree() {
  local was="$1" now="$2" paths f text before answer first
  local -a ask=()
  paths="$(git diff --name-only "$was" "$now" 2>/dev/null)" || { echo "EVERY the tree of the pass is gone"; return; }
  before="$(mktemp -d)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in
      docs/_data/*|tests/e2e/lib.mjs|tests/e2e/package*.json)
        rm -rf "${before:?}"; echo "EVERY $f"; return ;;
      # Not read by the app under test: guides, the R tests, the tooling, the
      # synthetic institution, and the other suites (a suite's own file is
      # asked about apart).
      docs/*|*.md|tests/testthat/*|tests/e2e/*|scripts/*|dev/*|.github/*|run-tests.sh|rebuild-and-test.sh|.gitignore) ;;
      ui.R|server.R|R/*.R)
        ask+=("$f")
        if text="$(git show "$was:$f" 2>/dev/null)"; then
          mkdir -p "$before/$(dirname "$f")"
          printf '%s\n' "$text" > "$before/$f"
        fi ;;
      *)
        rm -rf "${before:?}"; echo "EVERY $f"; return ;;
    esac
  done <<< "$paths"
  if [ "${#ask[@]}" -eq 0 ]; then
    rm -rf "${before:?}"; echo "SUITES"; return
  fi
  answer="$(Rscript --vanilla scripts/suite-reach.R --every --base-dir "$before" "${ask[@]}" 2>&1)" || true
  rm -rf "${before:?}"
  first="$(printf '%s\n' "$answer" | sed -n 1p)"
  case "$first" in
    SUITES*) echo "$first" ;;
    *) echo "EVERY scripts/suite-reach.R gave no answer" ;;
  esac
}

# Takes out of SELECTED the suites that passed today on code they read the
# same, and says which. The synthetic suite is never one: its app is another.
leave_out_passed_suites() {
  local now s scope was since cache
  local -a keep=() left=()
  [ "${#SELECTED[@]}" -gt 0 ] || return 0
  now="$(working_tree_id)" || return 0
  cache="$(mktemp -d)"
  for s in "${SELECTED[@]}"; do
    scope="-"; [ "$s" = reports-smoke ] && scope="$REPORT_SCOPE"
    was=""; [ "$s" = demo ] || was="$(passed_today_on "$s" "$scope")"
    if [ -z "$was" ]; then keep+=("$s"); continue; fi
    if [ "$was" = "$now" ]; then left+=("$s"); continue; fi
    if ! git diff --quiet "$was" "$now" -- "tests/e2e/$s.test.mjs" 2>/dev/null; then keep+=("$s"); continue; fi
    # Suites that passed on one tree share one reading of what changed since.
    [ -f "$cache/$was" ] || changes_since_tree "$was" "$now" > "$cache/$was"
    since="$(cat "$cache/$was")"
    case "$since" in
      SUITES*) if [[ " ${since#SUITES} " == *" $s "* ]]; then keep+=("$s"); else left+=("$s"); fi ;;
      *) keep+=("$s") ;;
    esac
  done
  rm -rf "${cache:?}"
  [ "${#left[@]}" -gt 0 ] || return 0
  echo "  => passed today on code they read the same, not run again: ${left[*]}"
  SELECTED=(${keep[@]+"${keep[@]}"})
}

# ── --changed: a suite nothing has run in a week ─────────────────────────────
#
# Reach selects the suites of what changed, so a suite of a page nobody
# touches never runs, and a page can break without its own code changing: a
# calculation it shows, the data, a browser. At the end-of-day run (nothing
# uncommitted) the suites with no pass in seven days join the selection, the
# longest-waiting first and CEDAR_OVERDUE_SUITES at most (5; 0 turns it off),
# so every suite runs about once a week with no run of its own to remember.
# The report tour counts only when it passed whole. Only on a machine that
# keeps passes: nothing is added where there is no tests/.suite-passes.tsv.
# Every suite reach may select, a line each: the day of its last pass (zeros
# for none) and its name, the longest-waiting first.
suites_by_last_pass() {
  local s
  for s in "${suites[@]}"; do
    if [ "$s" = demo ] || [ "$s" = fresh-start ]; then continue; fi
    awk -F '\t' -v suite="$s" '
      $2 == suite && (suite != "reports-smoke" || $3 == "all") && $1 > last { last = $1 }
      END { print (last == "" ? "0000-00-00" : last) " " suite }' "$CEDAR_SUITE_PASSES"
  done | sort -s -k1,1
}
add_overdue_suites() {
  local max="${CEDAR_OVERDUE_SUITES:-5}" cutoff last s line n=0 waiting=0 whole=0
  local -a due=()
  [ "$max" -gt 0 ] 2>/dev/null || return 0
  [ -s "$CEDAR_SUITE_PASSES" ] || return 0
  # The synthetic suite alone runs against another app.
  [ "${SELECTED[*]-}" = demo ] && return 0
  cutoff="$(date -v-7d +%Y-%m-%d 2>/dev/null || date -d '7 days ago' +%Y-%m-%d)"
  while IFS= read -r line; do
    last="${line%% *}"; s="${line#* }"
    [ "$last" \< "$cutoff" ] || continue
    if [ "$s" = reports-smoke ]; then
      [ "$REPORT_SCOPE" = all ] && [[ " ${SELECTED[*]-} " == *" $s "* ]] && continue
    elif [[ " ${SELECTED[*]-} " == *" $s "* ]]; then
      continue
    fi
    if [ "$n" -ge "$max" ]; then waiting=$((waiting+1)); continue; fi
    n=$((n+1)); due+=("$s")
    if [ "$s" = reports-smoke ]; then
      REPORT_SCOPE=all; whole=1
      [[ " ${SELECTED[*]-} " == *" $s "* ]] && continue
    fi
    SELECTED+=("$s")
  done <<< "$(suites_by_last_pass)"
  [ "$n" -gt 0 ] || return 0
  E2E=1
  echo "  => not passed in seven days, run with these: ${due[*]}$([ "$whole" -eq 1 ] && echo ' (the whole report tour)')"
  [ "$waiting" -eq 0 ] || echo "     ${waiting} more are waiting their turn (CEDAR_OVERDUE_SUITES=${max} a run)"
}

# ── --changed: the R test files the diff can reach ───────────────────────────
#
# The whole R suite ran for every R edit, five and a half minutes to check a
# change to one page that two or three test files can see. scripts/test-reach.R
# reads which test files a change reaches (its header says how), and --changed
# runs those when every changed path is one it can read: a cone, a feature, a
# page, a test. Anything shared (lists, trunk, branches, fixtures, helpers,
# tooling) still runs everything, and so does a run with no answer.
#
# A focused run is a selection, as the rest of --changed is. The whole suite
# is ./run-tests.sh: the end-of-day gate, and the deploy workflow's.
#
# $1 the commit the paths changed since, $2 the paths, a line each, $3 what
# they are when they are not the whole diff (said under the answer).
focus_r_tests() {
  local base="$1" asked="$3" before answer first f text
  local -a paths=()
  if [ -n "$TEST_IMAGE" ]; then
    echo "  => the whole R suite: it runs in the image, which this diff is not read against"
    return
  fi
  # The earlier text of changed code, for the names a change took out. A file
  # new since then has none, and git says so by failing.
  before="$(mktemp -d)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    paths+=("$f")
    case "$f" in R/cones/*.R|R/features/*.R|R/modules/*.R) ;; *) continue ;; esac
    [ -n "$base" ] || continue
    if text="$(git show "$base:$f" 2>/dev/null)"; then
      mkdir -p "$before/$(dirname "$f")"
      printf '%s\n' "$text" > "$before/$f"
    fi
  done <<< "$2"
  answer="$(Rscript --vanilla scripts/test-reach.R --base-dir "$before" "${paths[@]}" 2>&1)" || true
  rm -rf "${before:?}"
  first="$(printf '%s\n' "$answer" | sed -n 1p)"
  case "$first" in
    "FOCUSED "*)
      R_TESTS="${first#FOCUSED }"
      R_TESTS_COUNT="$(printf '%s\n' "$answer" | sed -n '$p' | sed 's/^ *//')"
      echo "  => R tests the change reaches: ${R_TESTS_COUNT}"
      printf '%s\n' "$answer" | sed -e 1d -e '$d' -e 's/^/     /'
      if [ -n "$asked" ]; then
        echo "     Asked of ${asked}: the commits before it were checked as each was made."
      fi
      echo "     The whole suite is ./run-tests.sh: the end-of-day gate, and the deploy's."
      ;;
    "FULL "*)
      echo "  => the whole R suite: ${first#FULL }"
      ;;
    *)
      echo "  => the whole R suite: scripts/test-reach.R gave no answer"
      if [ -n "$answer" ]; then printf '%s\n' "$answer" | sed 's/^/     /'; fi
      ;;
  esac
}

if [ "$CHANGED" -eq 1 ]; then
  if [ -n "$ONLY" ] || [ "$E2E" -eq 1 ]; then
    echo "--changed selects the checks itself; do not combine it with --e2e/--all or a suite name" >&2
    exit 2
  fi
  echo "change analysis:"
  plan_from_changes
  echo
fi
if [ "$E2E" -eq 0 ] && [ -n "$ONLY" ]; then
  echo "a suite name requires --e2e or --all" >&2; exit 2
fi
if [ "$E2E" -eq 1 ]; then
  # --fresh alone is the first-sessions check and nothing after it.
  if [ "$FRESH" -eq 1 ] && [ -z "$ONLY" ]; then ONLY=fresh-start; fi
  if [ "$FRESH" -eq 0 ] && [ "$ONLY" = fresh-start ]; then
    echo "fresh-start times a process's first sessions: run it with --fresh, which restarts the app first" >&2
    exit 2
  fi
  if [ "$FRESH" -eq 1 ] && [ -n "$TEST_IMAGE" ]; then
    echo "--fresh restarts the running app's container; do not combine it with --test-image" >&2; exit 2
  fi
  if [ -z "$ONLY" ]; then
    if [ "$REBUILD" -eq 1 ]; then REPORT_SCOPE=all; else ONLY=smoke; fi
  fi
  case "$ONLY" in
    smoke|reports-smoke) ONLY=reports-smoke ;;
    reports) ONLY=reports-smoke; REPORT_SCOPE=all ;;
    dept-trends|roadblocks|retention|headcount) REPORT_SCOPE="$ONLY"; ONLY=reports-smoke ;;
  esac
  if [ -n "$ONLY" ] && [[ " ${suites[*]} " != *" $ONLY "* ]]; then
    echo "no such e2e suite: $ONLY" >&2; exit 2
  fi
fi

pass=0; fail=0; failed_stages=()
stage_names=(); stage_seconds=(); stage_results=()
RUN_STARTED=$SECONDS
RUN_COMMIT="$(git rev-parse --short HEAD 2>/dev/null || true)"
if [ -n "$(git status --porcelain 2>/dev/null | sed -n 1p)" ]; then RUN_COMMIT="${RUN_COMMIT}+"; fi
RUN_STAMP="$(date +%s)-$$	$(date +%Y-%m-%dT%H:%M:%S)	${RUN_COMMIT:--}	${RUN_WHAT}"
finish() {
  echo
  echo "═════════════════════════════════════════════════════════════"
  if [ "$fail" -eq 0 ]; then
    echo "  ALL $pass STAGES PASSED"
  else
    echo "  $pass passed, $fail FAILED:"
    for s in "${failed_stages[@]}"; do echo "      - $s"; done
  fi
  if [ -n "$R_TESTS" ]; then
    echo "  The R suite did not run whole: ${R_TESTS_COUNT}, the ones this change"
    echo "  reaches. ./run-tests.sh runs all of it."
  fi
  echo "═════════════════════════════════════════════════════════════"
  record_times || true
  if [ "$fail" -eq 0 ]; then exit 0; else exit 1; fi
}

# The time each stage took, printed and added to the history (above).
record_times() {
  [ "${#stage_names[@]}" -gt 0 ] || return 0
  local i total=$(( SECONDS - RUN_STARTED )) result=pass
  [ "$fail" -eq 0 ] || result=fail
  echo "  time by stage"
  for i in "${!stage_names[@]}"; do
    printf '  %7s  %s\n' "$(clock "${stage_seconds[$i]}")" "${stage_names[$i]}"
  done
  printf '  %7s  in all  (./run-tests.sh --times: earlier runs)\n' "$(clock "$total")"
  {
    printf '%s\trun\tall\t%s\t%s\n' "$RUN_STAMP" "$total" "$result"
    for i in "${!stage_names[@]}"; do
      printf '%s\tstage\t%s\t%s\t%s\n' "$RUN_STAMP" "${stage_names[$i]}" "${stage_seconds[$i]}" "${stage_results[$i]}"
    done
  } 2>/dev/null >> "$CEDAR_RUN_TIMES"
}

stage() {
  local name="$1"; shift
  echo
  echo "─────────────────────────────────────────────────────────────"
  echo "  $name"
  echo "─────────────────────────────────────────────────────────────"
  local began=$SECONDS
  if "$@"; then
    stage_names+=("$name"); stage_seconds+=($(( SECONDS - began ))); stage_results+=(pass)
    echo "PASS  $name"; pass=$((pass+1))
  else
    stage_names+=("$name"); stage_seconds+=($(( SECONDS - began ))); stage_results+=(fail)
    echo "FAIL  $name"; fail=$((fail+1)); failed_stages+=("$name")
    # A browser stage: say what the app's container shows (defined with the
    # browser stages below).
    if [ "${EXPLAIN_APP:-0}" -eq 1 ]; then explain_app_state || true; fi
    return 1
  fi
}

run_stage() {
  stage "$@" || finish
}

# A restarted app on the development Mac takes about four minutes to answer,
# and more when the machine is busy: the default wait, 15 minutes like the
# build-ahead's, fails only an app that does not come up. A container that
# stops while it starts fails at once.
wait_for_app_response() {
  local url="${1:-http://localhost:3838/}"
  local timeout="${2:-${CEDAR_APP_START_TIMEOUT:-900}}"
  local start name=""
  start="$(date +%s)"
  if type app_container >/dev/null 2>&1; then name="$(app_container)"; fi
  while true; do
    if curl --max-time 10 -sfI -o /dev/null "$url"; then
      return 0
    fi
    if [ -n "$name" ] && [ -z "$(docker ps -q --filter "name=^${name}$" --filter status=running 2>/dev/null)" ]; then
      echo "the app's container ($name) stopped while it was starting" >&2
      return 1
    fi
    if [ $(( $(date +%s) - start )) -ge "$timeout" ]; then
      return 1
    fi
    sleep 2
  done
}

# Free disk before any stage (scripts/disk-guard.sh; on a Mac unless
# CEDAR_MIN_FREE_GB says otherwise). --all's image build checks for more.
source "$(dirname "$0")/scripts/disk-guard.sh"
cedar_require_free_space 2 "run the tests"

# ── 1. Static ────────────────────────────────────────────────────────────────
run_stage "e2e selector check" node tests/e2e/check-ids.mjs

# ── 2. R unit suite ──────────────────────────────────────────────────────────
# --vanilla skips startup/data loading. System R remains the default;
# --project-library explicitly selects the prepared, copied native library.
R_TEST_CODE='
  if (identical(Sys.getenv("CEDAR_TEST_PROJECT_LIBRARY"), "1")) {
    source("scripts/r-environment.R")
    cedar_use_native_library()
    cedar_check_dependencies(library = cedar_native_library())
  }
  suppressMessages(library(testthat))
  testthat::set_max_fails(Inf)
  # Read before the tests run: their set-up points CEDAR_RUN_TIMES elsewhere,
  # for the runs of this script that the tests themselves start.
  run_times <- Sys.getenv("CEDAR_RUN_TIMES")
  run_stamp <- Sys.getenv("CEDAR_RUN_STAMP")
  # --changed: only the test files the diff reaches (scripts/test-reach.R).
  only <- strsplit(Sys.getenv("CEDAR_R_TESTS"), " ", fixed = TRUE)[[1]]
  if (!all(grepl("^[A-Za-z0-9_.-]+$", only))) stop("CEDAR_R_TESTS holds something that is not a test file name")
  only <- if (length(only) > 0L) paste0("^(", paste(gsub(".", "[.]", only, fixed = TRUE), collapse = "|"), ")$")
  res <- testthat::test_dir("tests/testthat", filter = only, stop_on_failure = FALSE)
  df  <- as.data.frame(res)
  n_fail <- sum(df$failed) + sum(df$error)
  cat(sprintf("\n%d passed, %d failed, %d skipped\n",
              sum(df$passed), n_fail, sum(df$skipped)))
  by_file <- tapply(df$real, df$file, sum)
  slowest <- head(sort(by_file, decreasing = TRUE), 10)
  cat(sprintf("\n%.0f s in the tests of %d files; the slowest:\n", sum(by_file), length(by_file)))
  cat(sprintf("  %6.1f s  %s\n", slowest, names(slowest)), sep = "")
  if (nzchar(run_times) && nzchar(run_stamp) && length(by_file) > 0L) {
    failed <- tapply(df$failed + df$error, df$file, sum)[names(by_file)] > 0
    try(cat(sprintf("%s\ttest-file\t%s\t%.1f\t%s", run_stamp, names(by_file), by_file,
                    ifelse(failed, "fail", "pass")),
            file = run_times, sep = "\n", append = TRUE), silent = TRUE)
  }
  quit(status = if (n_fail > 0) 1 else 0)
'
if [ "$SKIP_R" -eq 1 ]; then
  echo
  echo "─────────────────────────────────────────────────────────────"
  echo "  R test suite — skipped (no computation changed)"
  echo "─────────────────────────────────────────────────────────────"
elif [ -n "$TEST_IMAGE" ]; then
  # Use the exact built source/dependencies without mounting host data or config.
  # Chrome and Node remain on the host; the R test body is identical in both paths.
  run_stage "R test suite (Docker: $TEST_IMAGE)" docker run --rm \
    --platform linux/amd64 --user root --entrypoint Rscript "$TEST_IMAGE" \
    --vanilla -e "$R_TEST_CODE"
elif [ -n "$R_TESTS" ]; then
  export CEDAR_RUN_TIMES CEDAR_RUN_STAMP="$RUN_STAMP" CEDAR_R_TESTS="$R_TESTS"
  run_stage "R tests the change reaches (${R_TESTS_COUNT})" Rscript --vanilla -e "$R_TEST_CODE"
else
  export CEDAR_RUN_TIMES CEDAR_RUN_STAMP="$RUN_STAMP" CEDAR_R_TESTS=""
  run_stage "R test suite" Rscript --vanilla -e "$R_TEST_CODE"
fi

# ── 3. Browser suites ────────────────────────────────────────────────────────
if [ "$E2E" -eq 1 ]; then
  # Log lines older than this belong to the process a --fresh run replaces.
  FRESH_SINCE="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  if [ "$REBUILD" -eq 1 ]; then
    run_stage "rebuild container" ./rebuild-and-test.sh --build
  fi

  APP_URL="${CEDAR_URL:-http://localhost:3838/}"

  # A process just started is a different thing to test from one in use. R
  # compiles a function as it is first used, and a session's set-up arrives on
  # its own schedule, so a change to how the app or a session starts shows in a
  # new process's first sessions and nowhere else (ISSUES I81, I85). Every
  # other browser run reuses a process already in use; only a deploy met a new
  # one. --fresh restarts whichever container answers on the app's port, which
  # serves the institutional stack, the synthetic one and a one-off test
  # container alike. After --all the rebuilt container is already new.
  app_port() {
    local port="${APP_URL#*://}"; port="${port%%/*}"
    case "$port" in *:*) echo "${port##*:}" ;; *) echo 80 ;; esac
  }
  app_container() {
    docker ps --filter "publish=$(app_port)" --format '{{.Names}}' 2>/dev/null | sed -n 1p
  }
  restart_app() {
    local name; name="$(app_container)"
    if [ -z "$name" ]; then
      echo "no running container publishes port $(app_port): --fresh restarts the app's container" >&2
      return 1
    fi
    echo "restarting ${name}"
    # From here on: a build-ahead the old process finished a moment ago must
    # not be read as the new one's.
    FRESH_SINCE="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    docker restart "$name" >/dev/null
  }
  # The app builds some pages ahead once it has started
  # (cedar_preload_shared_results()), one job at a time on its one R process,
  # and logs "[preload] 3 of 15: ...: built (2.8s)" as each ends. A session
  # opened meanwhile waits behind the job running, so a time taken then is the
  # job's. Read the log on stdin; succeed once the last job is there, or the
  # line a machine that builds none ahead logs (cedar_preload_pages <- FALSE).
  build_ahead_done() {
    awk '/\[preload\] [0-9]+ of [0-9]+:/ {
           for (i = 2; i < NF; i++) if ($i == "of" && $(i - 1) + 0 == $(i + 1) + 0) last = 1
         }
         /\[preload\] off:/ { last = 1 }
         END { exit last ? 0 : 1 }'
  }
  wait_for_build_ahead() {
    local timeout="${1:-900}" name start
    name="$(app_container)"; start="$(date +%s)"
    if [ -z "$name" ]; then
      echo "no running container publishes port $(app_port): cannot read the app's log" >&2
      return 1
    fi
    while true; do
      if docker logs --since "$FRESH_SINCE" "$name" 2>&1 | build_ahead_done; then
        echo "build-ahead finished after $(( $(date +%s) - start ))s"
        return 0
      fi
      if [ $(( $(date +%s) - start )) -ge "$timeout" ]; then
        echo "the build-ahead did not log its last job within ${timeout}s. Its last lines:" >&2
        docker logs --since "$FRESH_SINCE" "$name" 2>&1 | awk '/\[preload\]/' | tail -3 >&2
        return 1
      fi
      sleep 5
    done
  }
  # ── After a failed browser stage: what the app's container says ────────────
  #
  # A browser stage that fails names the step that was running, and that step
  # is often not the cause. The app's R process is killed for memory and starts
  # again, so every open session is dropped and the page reloads under whatever
  # was waiting; the container restarts; the disk fills, and Docker answers
  # with input/output errors and the app with 500. Each has been read as a
  # broken page for an afternoon (docs/developers/e2e-testing.md; ISSUES M73).
  # So the runner notes what the container looked like before the suites and,
  # after a failed stage, says what changed. It explains a failure; it never
  # turns one into a pass, and it never retries.
  #
  # The app is one R process, which shiny-server starts at the first request
  # and again whenever it dies. Its pid tells one from the next at once; the
  # log would only show the next one after it had begun.
  app_worker() {   # app_worker <container>
    docker exec "$1" pgrep -f SockJSAdapter 2>/dev/null | tr '\n' ' ' | sed 's/ *$//' || true
  }
  container_fact() {   # container_fact <name> <State field>
    docker inspect --format "{{.State.$2}}" "$1" 2>/dev/null || true
  }
  note_app_state() {
    WATCH_CONTAINER="$(app_container)"
    WATCH_WORKER=""; WATCH_STARTED=""; WATCH_OOM=""
    if [ -n "$WATCH_CONTAINER" ]; then
      WATCH_WORKER="$(app_worker "$WATCH_CONTAINER")"
      WATCH_STARTED="$(container_fact "$WATCH_CONTAINER" StartedAt)"
      WATCH_OOM="$(container_fact "$WATCH_CONTAINER" OOMKilled)"
    fi
  }
  explain_app_state() {
    command -v docker >/dev/null 2>&1 || return 0
    local name worker free_kb free code memory found=0 same=""
    name="$(app_container)"
    echo
    if [ -z "$name" ]; then
      echo "What the app's container says: no running container publishes port $(app_port)."
      if [ -n "${WATCH_CONTAINER:-}" ]; then
        echo "  - ${WATCH_CONTAINER} was running before the suites and has stopped: docker logs ${WATCH_CONTAINER}"
      fi
      return 0
    fi
    echo "What the app's container says (${name}):"
    if [ -n "${WATCH_WORKER:-}" ]; then
      worker="$(app_worker "$name")"
      if [ "$worker" != "$WATCH_WORKER" ]; then
        found=1
        echo "  - The app's R process is not the one the suites began with (pid ${WATCH_WORKER} then, ${worker:-none running} now)."
        echo "    Every session open when it went was dropped, so the step that failed is probably not the cause."
      else
        same="the R process is the one the suites began with, "
      fi
    fi
    if [ -n "${WATCH_STARTED:-}" ] && [ "$(container_fact "$name" StartedAt)" != "$WATCH_STARTED" ]; then
      found=1
      echo "  - The container itself restarted during the suites."
    fi
    if [ "$(container_fact "$name" OOMKilled)" = true ]; then
      found=1
      if [ "${WATCH_OOM:-}" = true ]; then
        echo "  - Docker reports a process in it killed for memory, before the suites began (OOMKilled was already true)."
      else
        echo "  - Docker reports a process in it killed for memory (OOMKilled: true)."
      fi
      echo "    Usually a second CEDAR container is up, or courses are built ahead (CEDAR_PRELOAD_COURSES):"
      echo "    docs/developers/e2e-testing.md, the browser stages are memory-bound."
    fi
    free_kb="$(df -Pk . 2>/dev/null | awk 'NR == 2 { print $4 }')"
    free="$(awk -v kb="${free_kb:-0}" 'BEGIN { printf "%.1f", kb / 1048576 }')"
    if [ "${free_kb:-0}" -lt 2097152 ] 2>/dev/null; then
      found=1
      echo "  - The disk has ${free} GiB free. Docker stops, or answers with input/output errors, as it fills."
    fi
    code="$(curl --max-time 10 -s -o /dev/null -w '%{http_code}' "$APP_URL" 2>/dev/null || true)"
    if [ "$code" = 500 ]; then
      found=1
      echo "  - The app answers 500: it stopped as it started. docker logs ${name} 2>&1 | grep -B 5 'Execution halted'"
    elif [ "$code" != 200 ]; then
      found=1
      echo "  - The app does not answer at ${APP_URL} (HTTP ${code:-none})."
    fi
    if [ "$found" -eq 0 ]; then
      echo "  - Nothing here explains the failure: ${same}no process was killed for memory,"
      echo "    the disk has ${free} GiB free and the app answers. Read the suite's own output above."
    fi
    # docker drops the spaces a format begins with, so the line is indented here.
    memory="$(docker stats --no-stream --format '{{.Name}}  {{.MemUsage}}' "$name" 2>/dev/null || true)"
    if [ -n "$memory" ]; then echo "  memory now: ${memory}"; fi
  }

  if [ "$FRESH" -eq 1 ] && [ "$REBUILD" -eq 0 ]; then
    run_stage "restart app (a new process)" restart_app
  fi
  EXPLAIN_APP=1
  run_stage "app responds at ${APP_URL}" wait_for_app_response "$APP_URL"

  # Which data surface is actually answering? Both stacks serve the same port,
  # so the only reliable answer comes from the app itself. ui.R renders
  # #cedar_demo_banner when cedar_demo is TRUE, and never otherwise.
  # Identify BOTH modes positively. Absence of the demo banner is not evidence
  # of an institutional app: shiny-server answers before the R worker finishes
  # booting, and that early page has no banner either. Treating "no banner" as
  # institutional reported the demo stack as institutional and refused its own
  # suite. Require a rendered CEDAR page first; anything else is unknown.
  # Match in-shell rather than piping to grep. `printf "%s" "$body" | grep -q`
  # looks obvious and is wrong here: grep -q exits at the first match and closes
  # the pipe, printf dies of SIGPIPE mid-write, and `set -o pipefail` turns that
  # into rc=141 — so a successful match reports as failure. It only misbehaves
  # once the body is large enough for printf to still be writing, which is why
  # the small stubbed page in test-ci.R never showed it and the real 488KB page
  # always did.
  app_mode() {
    local body
    body="$(curl --max-time 30 -sf "$APP_URL" 2>/dev/null || true)"
    if [[ "$body" != *cedar-custom.css* ]]; then echo unknown
    elif [[ "$body" == *cedar_demo_banner* ]]; then echo synthetic
    else echo institutional; fi
  }

  # A suite carries expectations about its data. Running institutional
  # assertions against synthetic records (or the reverse) produces failures that
  # look like broken features, which is the same misdiagnosis the OOM reloads
  # caused. Check once, name the fix, and stop.
  check_app_mode() {
    local want="$1" have; have="$(app_mode)"
    echo "app on ${APP_URL}: ${have}   (suite expects: ${want})"
    [ "$have" = "$want" ] && return 0
    # Block only on positive evidence of the wrong surface. If the page could
    # not be read we do not know which app it is, and refusing to run on a
    # failed probe would turn a diagnostic aid into a new way to be stuck.
    if [ "$have" = unknown ]; then
      echo "NOTE: could not read the page to identify the data surface; continuing."
      return 0
    fi
    if [ -n "${CEDAR_ALLOW_APP_MODE_MISMATCH:-}" ]; then
      echo "NOTE: mismatch allowed by CEDAR_ALLOW_APP_MODE_MISMATCH."
      return 0
    fi
    echo
    echo "The running app is '${have}' but these suites expect '${want}'."
    if [ "$want" = synthetic ]; then
      echo "  docker compose down                # stop the institutional app"
      echo "  bash scripts/dev.sh up             # start the synthetic app on 3838"
    else
      echo "  bash scripts/dev.sh down           # stop the synthetic app"
      echo "  docker compose up -d --build       # start the institutional app on 3838"
    fi
    echo "Set CEDAR_ALLOW_APP_MODE_MISMATCH=1 only if you mean it."
    return 1
  }


  # Memory is the binding constraint on the browser stages, and running out of
  # it does not look like running out of it. A full report tour grows the Shiny
  # worker by ~1.3GB; if the Docker VM cannot absorb that the worker is
  # OOM-killed, www/cedar-disconnect.js reloads the page, and the failure is
  # reported against whichever step was unlucky. That is exactly how a healthy
  # Headcount acquired a reputation for being broken. Say the numbers up front.
  report_resources() {
    command -v docker >/dev/null 2>&1 || return 0
    local total others
    total="$(docker info --format '{{.MemTotal}}' 2>/dev/null || echo 0)"
    [ "$total" -gt 0 ] 2>/dev/null && \
      awk -v b="$total" 'BEGIN{printf "docker VM memory: %.2f GiB\n", b/1073741824}'
    docker stats --no-stream --format '  {{.Name}}  {{.MemUsage}}' 2>/dev/null || true
    # A second CEDAR app resident during a tour is the usual reason for the
    # squeeze; it is easy to leave the demo stack up and never think about it.
    others="$(docker ps --format '{{.Names}}' 2>/dev/null | grep -c 'cedar' || true)"
    if [ "${others:-0}" -gt 1 ]; then
      echo "NOTE: ${others} CEDAR containers are running. The browser stages are"
      echo "      memory-bound; stop the ones you are not testing if a suite fails"
      echo "      with an unexplained reload or 'execution context destroyed'."
    fi
    return 0
  }
  run_stage "resource check" report_resources

  # Absorb the cold start here, where a slow stage is expected. Otherwise
  # whichever suite runs first pays for global.R inside its own step budget and
  # fails as an ambiguous "timed out waiting for <output>". A --fresh run has
  # no warm-up: the process's first session is the first thing it times.
  if [ "$FRESH" -eq 1 ]; then
    run_stage "build-ahead finished" wait_for_build_ahead "${CEDAR_BUILD_AHEAD_TIMEOUT:-900}"
  else
    run_stage "warm up app" node tests/e2e/warmup.mjs
  fi

  # demo asserts fixed synthetic values; everything else reads institutional
  # data. fresh-start reads no data at all, so it runs on either.
  WANT_MODE=institutional
  if [ "${#SELECTED[@]}" -gt 0 ]; then
    [[ " ${SELECTED[*]} " == *" demo "* ]] && WANT_MODE=synthetic
  elif [ "$ONLY" = demo ]; then
    WANT_MODE=synthetic
  elif [ "$ONLY" = fresh-start ]; then
    WANT_MODE=either
  fi
  if [ "$WANT_MODE" != either ]; then
    # This stage says what is wrong itself; the container has nothing to add.
    EXPLAIN_APP=0
    run_stage "app data surface" check_app_mode "$WANT_MODE"
    EXPLAIN_APP=1
  fi

  # From here a failure is a suite's: note the container as the suites meet it.
  note_app_state

  # Whether a pass in this run is kept for the day ("a suite that passed
  # today", above): only against the local app, serving this checkout from
  # an R process started after the checkout's last edit. An image holds a
  # copy of the source made when it was built, and an app nobody restarted
  # runs the code as it was.
  app_serves_checkout() {
    local name mounts p
    name="$(app_container)"
    [ -n "$name" ] || return 1
    mounts="$(docker inspect --format '{{range .Mounts}}{{.Source}}{{"\n"}}{{end}}' "$name" 2>/dev/null)" || return 1
    for p in R www config global.R ui.R server.R; do
      printf '%s\n' "$mounts" | grep -F -x -q -- "$PWD/$p" || return 1
    done
    docker exec "$name" sh -c '
      pid=$(pgrep -o -f SockJSAdapter) || exit 1
      cd "$(readlink "/proc/$pid/cwd")" || exit 1
      [ -z "$(find R www config docs/_data institution global.R ui.R server.R -type f \
                -newermt "@$(stat -c %Y "/proc/$pid")" 2>/dev/null | head -1)" ]' 2>/dev/null
  }
  KEEP_PASSES=0; RUN_TREE=""
  if [ "$WANT_MODE" = institutional ] && [ -z "${CEDAR_URL:-}" ] && [ -z "$TEST_IMAGE" ] &&
     app_serves_checkout && RUN_TREE="$(working_tree_id)"; then
    KEEP_PASSES=1
  fi
  keep_suite_pass() {
    [ "$KEEP_PASSES" -eq 1 ] || return 0
    printf '%s\t%s\t%s\t%s\n' "$(date +%Y-%m-%d)" "$1" "$2" "$RUN_TREE" >> "$CEDAR_SUITE_PASSES" 2>/dev/null || true
  }

  # First, and only on a process nothing has opened yet.
  if [ "$FRESH" -eq 1 ]; then
    run_stage "e2e: fresh-start (the process's first sessions)" node tests/e2e/fresh-start.test.mjs
  fi

  # Between suites, wait for the app to answer rather than sleeping a fixed 6s.
  # The blind sleep cost ~66s on a full run — 17% of the browser stage — and
  # contradicted this project's own rule against sleeping for Shiny. Running the
  # whole suite list back to back with no gap at all passes; responsiveness is
  # the real readiness signal, so poll for it.
  # Report the first failure; reruns are explicit after diagnosing its cause.
  for s in "${suites[@]}"; do
    # fresh-start ran above if it was asked for; it is no part of a tour.
    [ "$s" = "fresh-start" ] && continue
    if [ "${#SELECTED[@]}" -gt 0 ]; then
      # --changed picked an explicit set; demo is included only if it chose it.
      [[ " ${SELECTED[*]} " == *" $s "* ]] || continue
    else
      # Demo has fixed synthetic expectations and must be explicitly requested.
      [ "$s" = "demo" ] && [ "$ONLY" != "demo" ] && continue
      [ -n "$ONLY" ] && [ "$s" != "$ONLY" ] && continue
    fi
    [ -f "tests/e2e/$s.test.mjs" ] || { echo "no such suite: $s"; fail=$((fail+1)); failed_stages+=("e2e: $s missing"); finish; }
    wait_for_app_response "$APP_URL" 60 || {
      echo "app stopped responding before suite '$s'" >&2
      explain_app_state || true
      fail=$((fail+1)); failed_stages+=("app unresponsive before $s"); finish
    }
    if [ "$s" = "reports-smoke" ]; then
      run_stage "e2e: reports ($REPORT_SCOPE)" node "tests/e2e/$s.test.mjs" "$REPORT_SCOPE"
      keep_suite_pass "$s" "$REPORT_SCOPE"
    else
      run_stage "e2e: $s" node "tests/e2e/$s.test.mjs"
      keep_suite_pass "$s" "-"
    fi
  done
  if [ "$KEEP_PASSES" -eq 0 ] && [ "$WANT_MODE" = institutional ] && [ -z "${CEDAR_URL:-}" ] && [ -z "$TEST_IMAGE" ]; then
    echo
    echo "note: these passes are not kept for the day. The app does not serve this"
    echo "      checkout from a process started after its last edit; ./rebuild-and-test.sh"
    echo "      restarts the local app."
  fi
fi

# ── Summary ──────────────────────────────────────────────────────────────────
finish
