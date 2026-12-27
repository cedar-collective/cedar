---
title: Release Runbook
parent: Operations
grand_parent: Developer Guide
nav_order: 1
---

# Release Runbook

Use this checklist when preparing a CEDAR release or deploying a production
refresh. It is meant to keep versioning, data refreshes, cache behavior, and
smoke tests explicit enough that a release can be repeated without relying on
memory.

## The daily deploy

CEDAR's own work is committed on `main` and reaches production once a day, at
the end (the rule is in `AGENTS.md`, "Working and deploying"). A check on the
local app takes a minute; a deploy takes ten to fifty, restarts every
reader's session, and used to land in the middle of the next change. So the
testing happens locally, and production gets one deploy of a day's finished
work.

**During the day.** Work in the main checkout on `main`, one issue at a time.
The local app at `http://localhost:3838/` serves the checkout on the
institutional data (`compose.local.yml`); after a change, restart it and wait
for it with `./rebuild-and-test.sh`, then look at the change there and run its
checks ([which checks a change needs](testing.html#which-checks-a-change-needs)).
Commit the issue on `main` when they pass. Nothing is pushed.

**At the end of the day**, in this order:

1. `git fetch && git status`: `main` is ahead of `origin/main`. If a
   contributor's pull request was merged meanwhile, `git pull --rebase` first;
   the checks below then cover it too.
2. The R gate: `./run-tests.sh`, the whole suite. During the day
   `--changed` ran only the test files each change reaches
   ([the R tests a change reaches](testing.html#the-r-tests-a-change-reaches)).
3. The browser suites of every page the day changed, against the local app:
   `./run-tests.sh --changed` selects them from the diff with `origin/main`,
   a shared helper's among them
   ([the browser suites a change reaches](testing.html#the-browser-suites-a-change-reaches)).
   A suite that passed earlier in the day on code it reads the same is not
   run again ([a suite that passed today](testing.html#a-suite-that-passed-today)).
   Up to five suites nothing has run in seven days join it
   ([every suite about once a week](testing.html#every-suite-about-once-a-week)).
4. The synthetic stack's `demo` suite, which a push to `main` does not run
   (the pull-request checks run on pull requests only):
   `bash scripts/dev.sh up && ./run-tests.sh --e2e demo && bash scripts/dev.sh down`,
   then `./rebuild-and-test.sh` to put the local app back.
5. What the deploy will rebuild, so it is pushed early enough to finish: a
   projection model-source file rebuilds both bundles, about 50 minutes
   (`git diff --name-only origin/main | bash scripts/projection-model-source.sh --touched`);
   a `CEDAR_FACT_SCHEMA_VERSIONS` bump rebuilds every fact table, about 10.
6. Production is not refreshing its data: a deploy cuts a running
   `update-data.sh` (look over ssh, read-only).
7. `git push origin main`. The deploy workflow runs the R gate in the
   production image, then deploys.
8. **Before the next morning's refresh** (production's crontab, 10:02 UTC),
   check production: the deploy run passed, the start-up log shows every
   shared page built ahead, and the changed pages' suites pass against
   production through a tunnel ([post-deploy smoke test](#6-post-deploy-smoke-test)).
   A failure found then is fixed or reverted before the refresh runs on top of
   it.

A major bug is the one exception: fix it on `main`, gate it the same way and
push it at once. Whatever else was committed that day goes with it, so the
gate covers that too.

### Keeping an issue small

An issue is one change a reader could name, on one page (the rule is in
`AGENTS.md`, "Working and deploying"). Small issues keep the evening's gate
short, put a failure next to its cause, and let a decision be made on one page
before it is on six.

- **A request with several changes in it becomes a numbered list**, one line
  each: what a reader would see, and what it is done when. The first is
  started; the next waits until the first is committed. An idea that arrives
  in the middle goes on the list (the Inbox in `ROADMAP.md`) unless it changes
  the issue in hand.
- **Say the size first**: the pages, about how many files, and which browser
  suites. More than one page, or about ten files, is a reason to split.
- **A rule for every page starts on one page.** Build it there, look at it on
  the local app, settle its words and its layout, then sweep the rest, a page
  or a few to a commit.
- **Tidy first, then change.** When a change would touch many files because
  the same wiring is written out in each, the first commit moves the wiring
  into one helper and changes nothing a reader sees (the snapshots do not
  move); the second makes the change in that one place.
- **Two things that could ship apart are two issues**, even when one sentence
  asked for both.
- **Each commit is reported in a line**: what changed and where to look on the
  local app.

The day behind the rule (2026-12-23): one request held four changes and became
seven commits over 114 files, with an end-of-day gate that ran past two hours.
The wording of a new figure went onto six pages before it had been looked at
on one, and changing it afterwards reached 64 files.

### When to use a branch

Everything on `main` ships that evening, so a day's commits there must be
finished. A branch is for work that cannot be:

- a change that spans days and leaves the app wrong in between: a page rebuilt
  in place, a step of an architecture decision that touches the transform and
  its readers;
- a change whose deploy is slow or hard to take back: a
  `CEDAR_FACT_SCHEMA_VERSIONS` bump, a projection model-source file, a mapping
  change that moves units;
- an experiment that may be thrown away.

Keep the branch in the main checkout (`git switch`), never a worktree, so the
local app serves it while it is checked out. Bring `main` into it each morning
(`git merge main`). Land it in slices that each ship, merging a slice into
`main` (`git switch main && git merge --no-ff <branch>`) on the evening it is
ready, and delete the branch when the last slice is in.

## 1. Preflight

For incoming PRs, require the **Synthetic checks** status from **PR Checks** in
the `main` branch ruleset after the workflow has run once. Enabling this is a
repository-admin setting, not something the workflow turns on itself. This
check uses invented data and cannot deploy; it supplements rather than replaces
the institutional release checks below.

Start from a clean working tree and an up-to-date branch:

```bash
git status --short
git pull --ff-only
```

For a release candidate, run the complete gate once. It includes the R suite,
rebuild, and all institutional browser checks:

```bash
./run-tests.sh --all
```

If a group cannot be run, record the reason in the release notes before
deploying.

Confirm the app-visible version. The newest entry in `config/changelog.yml` is
the source of truth:

```bash
Rscript --vanilla -e 'cedar_base_dir <- getwd(); source("R/trunk/changelog.R"); print(get_cedar_version_info())'
```

The changelog is written as changes merge ([The changelog](#the-changelog)).
Confirm its newest version is the one Data & Usage shows.

## 2. Local Smoke Check

Build or restart the local container:

```bash
docker compose up -d --build
```

Check that Shiny responds:

```bash
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:3838/
```

Review the core release surfaces:

| Surface | What to confirm |
|:--|:--|
| Home | Recent highlights load from the changelog. |
| Data & Usage | Data Summary renders and shows the current CEDAR version. |
| Dept Dashboard | Selected-term cards load with no obvious table/chart styling drift. |
| Dept Trends | Enrollment, Credit Hours, and Gen Ed tabs run and show explain text near non-obvious numbers. |
| Course Dynamics | Enrollment, DFW, and Retention tabs run for a known course. |
| Open Seats | Shared autorun URLs run; topics courses do not duplicate incorrectly. |
| College | Its term section shows six cards, each opens its list, and a copied link restores the term and thresholds. |
| Waitlists | Waitlist rows appear when present and empty states are understandable. |

The full institutional report tour covers most of this mechanically. It is
already included in `--all`; rerun it only after relevant changes or diagnosis:

```bash
./run-tests.sh --e2e reports
```

If Chrome cannot launch, resolve that setup failure and rerun before treating
the release candidate as smoke-tested.

## 3. Data Refresh

Use `scripts/update-data.sh` for MyReports refreshes. It fetches data through
mrgather, parses raw files, transforms them into CEDAR tables, rebuilds
`cedar_programs` if the department mappings changed since it was built, and
restarts the app in production mode.

Dry-run first when changing terms or report types:

```bash
./scripts/update-data.sh --mode production --dry-run -s 202680 -e 202710 desr cl
```

Then run the real update:

```bash
./scripts/update-data.sh --mode production -s 202680 -e 202710 desr cl
```

Use report subsets deliberately:

| Report | Use when |
|:--|:--|
| `desr` | Section availability, capacity, cancellation, and schedule data changed. |
| `cl` | Class-list registrations, drops, grades, waitlists, or demographics changed. |
| `as` | Program, major, population, or cohort data changed. |
| `deg` | Degree completion data changed. |
| `aa` | Applicant data changed. |

For a code-only deploy with no data refresh, skip this step.

## 4. Deploy Or Restart

For a code-only production deploy, update the production checkout and restart:

```bash
git pull --ff-only
./scripts/restart-cedar.sh --mode production --hard-restart --log-tail 80
```

For a data update followed by reload, prefer the combined script:

```bash
./scripts/restart-cedar.sh --mode production --update -s 202680 -e 202710 desr cl --log-tail 80
```

`restart-cedar.sh` warms the app with a curl check and prints a step summary.
If warmup returns a non-2xx/3xx status, check the container logs before
considering the deploy complete.

The GitHub production workflow can show a friendly nginx-served restart page
while the Shiny container is being replaced. See
[Deployment Maintenance Page](deployment-maintenance.html) for the one-time
nginx setup and marker-file behavior.

### Projection artifact

For a release that includes Courses > Projections, publish the validated
latest bundle on the host before restarting the app. `docker-compose.yml`
mounts the gitignored repository `output/` directory read-only:

An ordinary Git push or production deploy does **not** publish this artifact:
`output/` is excluded from Git and from the Docker build context. For the normal
morning refresh, `restart-cedar.sh --mode production --update` automatically checks
and, if necessary, builds it in a temporary container before restarting the app.
The policy is `config/enrollment-projections.yml`: by default, the next Spring
after the settled enrollment edge with that edge as the cutoff. A missing or
incompatible bundle, changed model code, scope, or prepared inputs causes a
rebuild. Otherwise the existing artifact is reused without fitting or rewriting.
Failure preserves the prior artifact and reports a failed refresh for retry.

See the [scripts guide](https://github.com/cedar-collective/cedar/blob/main/scripts/README.md#automatic-projection-refresh)
for policy settings, force-rebuild requests, and an immediate Docker check; production does
not need a host R installation. Alternatively, securely copy a locally reviewed
bundle into `CEDAR_PATH/output/projections/`, or build directly when the host
has the required R environment:

```bash
Rscript --vanilla scripts/build-enrollment-projections.R \
  --target-term 202710 --as-of-term 202660 --group critical_courses
```

Confirm that `output/projections/enrollment-projections-202710-latest.qs`
exists. The cutoff must be the latest settled enrollment term; as of this
release, Fall 2026 is still active, so the valid cutoff is Summer 2026 (`202660`).
Publish an official artifact from a clean commit: the bundle records the
commit, checks whether model files were modified, and embeds their normalized
source and hashes. Shiny reads this artifact and never recomputes it during a
session.

### If GitHub deploy fails with "No space left on device"

That error is from the production host, not the GitHub runner. The deploy job
fetches into the checkout on the droplet and builds Docker images there, so old
Docker build cache and unused images can fill the disk before `git fetch`
finishes.

The GitHub deploy workflow now checks free space before touching Git. If the
checkout has less than 2 GiB free, it automatically prunes unused Docker build
cache, images, and stopped containers, then retries the space check. It does
**not** prune Docker volumes.

If the workflow still fails after the automatic prune, SSH to the production
host and inspect:

```bash
df -h /root/cedar /var/lib/docker
docker system df
du -xhd1 /root/cedar | sort -h | tail -20
du -xhd1 /var/lib/docker | sort -h | tail -20
```

Safe first manual cleanup:

```bash
docker builder prune -af
docker image prune -af
docker container prune -f
```

Avoid `docker volume prune` unless you have confirmed no CEDAR data is stored in
Docker volumes on that host.

## 5. Cache Handling

CEDAR stores runtime cache files under `data/cache` inside the app data mount.
Most cache keys include either source-data dimensions, the current term, or a
short freshness window, but code changes can still require explicit action.

| Cache | How it invalidates | Clear after |
|:--|:--|:--|
| Course-neighbors / course flows | Source table shape plus 7-day freshness window. | Flow logic changes, course identity logic changes, or stale Course Dynamics flows. |
| Dept Trends tab cache | Manual version, department, report window, tab-specific scope, visual palette, calendar year where needed, and source-data fingerprints. Ready-to-render charts and their analytical tables warm after production data refreshes. | Dept Trends logic or payload-shape changes. Source-file and palette changes invalidate automatically. |
| Pathways population benchmarks | Manual version, current term, college, campus, level, and scope. | Benchmark logic changes or mid-cycle comparison data corrections. |
| Open Seats (`seatfinder`) | Manual version, filter options, and `cedar_sections` hash. | Open Seats grouping/filter logic changes, especially course identity and topics-course fixes. |

Use Data & Usage > Cache for normal cache clearing:

- Clear Course Dynamics Cache
- Clear Dept Trends Cache
- Clear Pathways Benchmarks

When a cache key does not naturally change after a logic fix, bump the relevant
manual cache version in `R/trunk/cache.R`. For example, Open Seats
uses `cedar_seatfinder_cache_version`.

## 6. Post-Deploy Smoke Test

After production reload, repeat the core surface smoke check against the
production URL. Include at least one known autorun URL for Open Seats because it
exercises URL restoration, filtering, and the Seatfinder cache path together.

Record:

- release version shown on Data & Usage
- git commit deployed
- data terms refreshed
- cache actions taken
- smoke-test surfaces checked
- any known deferrals

For a performance-sensitive release, also review the median and P90 end-to-end
times, wait/delivery time, and worker memory in Data & Usage. See
[Performance Monitoring](performance-monitoring.html) for interpretation.

## 7. Rollback

For a code rollback, return the production checkout to the last known-good tag
or commit and restart the app:

```bash
git checkout <known-good-tag-or-commit>
./scripts/restart-cedar.sh --mode production --hard-restart --log-tail 80
```

For a data rollback, restore the previous data files from the server backup or
snapshot process, then restart. If the issue may involve cached outputs, clear
the affected cache family before rechecking the surface.

## The changelog

`config/changelog.yml` is the record of how CEDAR grows: what it can now do,
what its analyses now account for, what its pages now explain, and what is
easier to use. Readers see it in three places: Admin > Changelog (the latest
release, then the earlier ones), the homepage's What's New strip (the newest
two releases), and the **What's new** link at the right of the navigation bar
on every page, shown to a browser until it opens the Changelog and again
whenever the newest version or its count of items changes
(`cedar_changelog_stamp()`; `www/cedar-navigation.js` keeps what a browser
saw). So an item added today brings the link back for every reader: one more
reason an item is written only for a change a reader would notice.

**Which changes get an item.** A PR adds an item when a reader would notice
the change. Its `kind` says what the change does for the reader:

| `kind` | Shown as | The change |
|---|---|---|
| `new` | New | a page, section, control or measure that was not there |
| `deeper` | Deeper | an analysis that accounts for more, or counts more exactly |
| `clearer` | Clearer | a page that says more about how it counts, whom it counts, or what it cannot tell |
| `easier` | Easier | a page that is faster, simpler to reach or easier to use |
| `hood` | Under the hood | internal work, summed up |

Internal work (refactors, tests, tooling, the deploy, the data pipeline) gets
no item of its own: its detail is in the PRs. A version has at most one `hood`
item, a sentence or two on what such work means for a reader, such as a refresh
that now stops on an export it could not read whole.

**Versions.** Every merge to `main` deploys, so a version collects a week of
changes, and the newest entry is the version in production.

- A PR with a reader-facing change adds to the newest entry.
- When the newest entry's `date` is seven or more days before the PR, the PR
  opens the next minor version instead: `version` `"vX.Y.0"`, `date` that
  day, `title` `"CEDAR X.Y — <theme>"` and `type` `"minor"`. The PRs that
  follow that week add to it and may sharpen its theme.
- A major version is the maintainer's call, and so is tagging a version's
  commit.

**Fields.**

| Field | Shown | What to write |
|---|---|---|
| `items` | Admin > Changelog, and the notice of a new version | One per change a reader would notice: its `kind` and `text`, one or two sentences on what the reader can now do or see. They are listed in the table's order of kinds. Items written before v2.2.0 are plain strings and stay as they are. |
| `highlights` | homepage cards | A new capability worth a card: `title`, `text`, `icon` (a Font Awesome name) and `tab` (a slug in `CEDAR_TAB_SLUGS`; a card without one opens the Changelog). |
| `improvements` | homepage chips, under "Also improved" | A smaller gain in a few words: `title`, and `tab` when it has a page. |

**Words.** Write in a chair's words, as on the pages: what changed for the
reader, never the function, table or ISSUES number behind it. Give no
institutional counts; the repository is public.

`tests/testthat/test-changelog.R` checks every entry's fields and order, that
every item of the newest entry names its kind, and that every link opens a
page.

## An announcement on every page

`config/announcement.yml` puts one line across the top of every page, for the
rare thing every reader should know: a late data refresh, a corrected number,
a page that moved. What CEDAR can now do goes in the changelog, not here.

- **To post one,** give it an `id` (lower case with hyphens), a `text` of one
  sentence, and if it helps a `tab` and `link_text` for a link to a page and an
  `until` for its last day. Commit it; it goes out with the next deploy, since
  the file is read as the app starts.
- **To take it down,** clear `text` and deploy, or let `until` pass.
- **A reader closes it** with its button, and this browser keeps it closed by
  its `id`. A new `id` shows the strip to everyone again, so change the `id`
  only when the message is a new one.
- A field that cannot be shown stops the app as it starts
  (`validate_announcement()`); the R suite reads the shipped file, so a bad one
  does not reach a deploy.
