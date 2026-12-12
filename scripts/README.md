# CEDAR Scripts

Utility scripts for CEDAR data management and operations.

## shared-requirements.R

Read, validate and render annual University/Gen Ed/college reference rules,
separately from degree-specific requirements. `check RULE_DIRECTORY` validates
metadata; supplying a capture directory also verifies saved source bytes and
locators. `render RULE_DIRECTORY` prints the readable Markdown rulebook.
`recapture RULE_DIRECTORY NEW_DIRECTORY` captures pinned-edition source
candidates and reports changed hashes without modifying authored rules.
The initial data and examples live in
[`institution/unm/shared_requirements/README.md`](../institution/unm/shared_requirements/README.md).
No AI API key or live app is required.

## scan-degree-catalog.R

Capture the configured catalog's undergraduate degrees and linked courses,
extract unreviewed requirement trees, and compare frozen editions. No student
data, Shiny session or AI API key is required.

```bash
Rscript --vanilla scripts/scan-degree-catalog.R scan --institution unm \
  --output data/catalog-scans/unm/current-full
```

`--programs-only` omits course acquisition; `--resume` continues an interrupted
capture at its original output path; `--catalog-id` pins an edition. `analyze`
rebuilds offline; `compare` reports source-language/structure differences.
See [catalog-scanning.md](../docs/developers/catalog-scanning.md) for outputs,
scope, source preservation and annual review.

## r-environment.R

Shared, explicit dependency setup from `renv.lock`. It never activates the old
cache-linked project library or edits startup files.

```bash
Rscript --vanilla scripts/r-environment.R restore       # copied native library
Rscript --vanilla scripts/r-environment.R check-native  # read-only verification
Rscript --vanilla scripts/r-environment.R check         # inspect system-R drift
./run-tests.sh --project-library                       # canonical native gate
```

Docker invokes `restore-docker` only during the image build. See the developer
[installation guide](../docs/developers/installation.md) for supported paths,
package-update rules, and persistent local analysis.

## update-data.sh

Unified pipeline for updating CEDAR data from MyReports. Works in both production (Docker) and local development environments.

### What it does

Runs the complete data update workflow:
1. **Check** — Verifies if today's MyReports files already exist (skips fetch if found)
2. **Fetch** — Downloads data from MyReports via mrgather (only if needed). A requested report with no file from today afterward did not arrive, even when mrgather exits 0: the step is marked ❌, the later steps run for the reports that did arrive, the missing report's tables are kept, and the script exits 2 (1 when nothing arrived or a later step failed). The fetch is stopped and its container removed after `CEDAR_FETCH_TIME_LIMIT` seconds (default 7200), or at once when MyReports asks for a 2FA code and the run has no terminal. A run with no terminal also tells mrgather so (`--unattended`, the last word of its command), and a mrgather that knows the flag stops at the prompt before asking for a code, so no text message is sent
3. **Parse** — Processes raw .xlsx files into R-readable format (parse-data.R)
4. **Transform** — Converts to CEDAR data model (transform-to-cedar.R)
5. **Projections** — Rebuilds the enrollment projection bundles only when stale
6. **Registration snapshot** — Keeps the day's class-list and schedule counts for each term in registration or scheduled ahead of it (`record-registration-snapshot.R`, below)
7. **Restart** — (Docker only) Restarts Shiny app and warms it up

**Smart caching:** MyReports data is only updated once per day. If today's files already exist in `mrgather/data/`, the script skips the slow fetch step. This is especially useful when debugging parse or transform errors - you can re-run the script without re-downloading the same data.

### Usage

```bash
./scripts/update-data.sh -s START_TERM [-e END_TERM] [REPORTS...]
```

### Examples

```bash
# Update the default reports for a single term
./scripts/update-data.sh -s 202610

# Update multiple terms, the default reports
./scripts/update-data.sh -s 202610 -e 202680

# Update only specific reports (DESR and degrees)
./scripts/update-data.sh -s 202610 -e 202680 desr deg

# Quick DESR-only update for current term
./scripts/update-data.sh -s 202680 desr
```

### Report types

| Code | Full Name | Description | Fetched |
|------|-----------|-------------|---------|
| `desr` | Department Enrollment Status Report | Section-level course data (enrollments, capacity, instructor) | by default |
| `deg` | Degrees | Graduates and pending graduates | by default |
| `as` | Academic Studies | Program/major enrollment by student | by default |
| `cl` | Class Lists | Student-level course enrollment data | by default |
| `aa` | Admissions Applicants Detail | Applicant detail for comparison analyses | only when named |
| `holds` | Student Holds | Every hold of the students registered in the term | by default |

The list is `scripts/report-registry.sh`; `update-data.sh -h` prints it. A
report is fetched by default only once production mrgather can fetch it. To
add one, see "Adding a MyReports report" in
`docs/developers/data-transformation-myreports.md`.

### Parameters

**Required:**
- `-s START_TERM` — Starting term code (e.g., `202610` for Spring 2026)

**Optional:**
- `-e END_TERM` — Ending term code (defaults to START_TERM)
- `REPORTS...` — Space-separated list of reports (default: the four fetched by default)
- `-h` — Show help message

### Term codes

Term codes follow the format `YYYYSS`:
- `YYYY` = year
- `SS` = semester suffix

| Suffix | Semester |
|--------|----------|
| `10` | Spring |
| `60` | Summer |
| `80` | Fall |

Examples:
- `202580` = Fall 2025
- `202610` = Spring 2026
- `202660` = Summer 2026
- `202680` = Fall 2026

### Environment detection

The script automatically detects whether it's running in Docker or locally:

**Docker (production):**
- Uses `docker compose` to run mrgather
- Runs R scripts inside the `cedar-shiny` container
- Restarts the Shiny app after transformation
- Expects standard production paths (`/root/mrgather`, `/srv/shiny-server/cedar`)

**Local (development):**
- Runs `node` and `Rscript` commands directly
- Finds mrgather relative to cedar directory (`../mrgather`)
- Skips container restart (manual restart needed)
- Uses local config paths

### Prerequisites

**For Docker (production):**
- Docker and docker-compose installed
- `mrgather` container configured at `/root/mrgather/docker-compose.yml`
- `cedar-shiny` container configured at `/root/shiny/docker-compose.yml`
- MyReports credentials configured in mrgather `.env`

**For local (development):**

*Option 1: Docker-based (recommended for environment consistency)*
- Docker and docker-compose installed
- `compose.dev.yml` in the CEDAR directory (see [synthetic-institution.md](../docs/developers/synthetic-institution.md))
- mrgather directory at `../mrgather` with `docker-compose.yml`
- MyReports credentials configured in mrgather `.env`
- **No local R, Python, or xlsx2csv needed!**

*Option 2: Direct installation*
- Node.js installed (for mrgather - optional if using Docker)
- R installed (for parse-data.R and transform-to-cedar.R)
- Python with xlsx2csv package (`pip install xlsx2csv`)
- mrgather directory at same level as cedar (`../mrgather`)
- MyReports credentials configured in mrgather `.env`
- CEDAR config.R configured with local paths

### Typical workflow

**Weekly data refresh:**
```bash
# Update current term data only
./scripts/update-data.sh -s 202680 desr cl
```

**End-of-semester update:**
```bash
# Get final grades and degree data
./scripts/update-data.sh -s 202680 cl deg
```

**Historical data backfill:**
```bash
# Fill in multiple past terms
./scripts/update-data.sh -s 202510 -e 202580
```

**Pre-registration period:**
```bash
# Monitor DESR data for upcoming term
./scripts/update-data.sh -s 202710 desr
```

### Troubleshooting

**"Cannot find mrgather directory"**
- Local only: Ensure mrgather is at `../mrgather` relative to CEDAR
- Or set `MRGATHER_DIR` environment variable before running

**"node not found" / "Rscript not found"**
- Local only: Install Node.js and/or R
- Docker: These should be in the containers (check Dockerfiles)

**"Container cedar-shiny not found"**
- Docker only: Ensure container name matches `CONTAINER_NAME` variable
- Check: `docker ps -a | grep cedar`

**"App did not respond to warmup curl"**
- Docker only: App may still be starting, wait 30s and check manually
- Check logs: `docker logs cedar-shiny`

**Parse errors / transformation errors**
- Check individual script logs in `/data/parse-data-summary.log`
- Verify MyReports file formats haven't changed
- Check that config paths are correct

### Adding this to crontab (production)

For daily automated updates:

```cron
# Daily at 10:02 AM - refresh data, any requested projections, then reload
2 10 * * * /root/cedar/scripts/restart-cedar.sh --mode production --update -s 202680 -e 202710 --hard-restart >> /var/log/cedar-update.log 2>&1
```

This replaces the old multi-step crontab with a single command. Keep it to
this one line: a separate timed restart beside the refresh cut the refresh on
2026-12-12 and the app would not start (ISSUES I133). `restart-cedar.sh` now
waits for a refresh that is running (up to `REFRESH_WAIT_LIMIT` seconds, two
hours unless set) and does not restart if it is still running then, but the
single line is what keeps the two in order.
Keep the term window current: it starts at the term in progress and ends at
the next term, the one students are registering for. Move the start only once
that next term has begun. A Student Holds pull of a term lists the holds of
that term's students only, so a student who does not come back is seen
through the term they left; dropping that term early freezes their holds,
and Bird's Eye > Holds reads them. `update-data.sh` updates files and report caches;
`restart-cedar.sh --update` also reloads the running app after success.
`--hard-restart` restarts the container: the default soft reload starts a new
R process and leaves the old one running beside it until the container next
restarts (ISSUES M69).

### Sharing with collaborators

Anyone with both **mrgather** and **CEDAR** can use this script to update their local data:

1. **Clone both repos:**
   ```bash
   git clone https://github.com/yourusername/mrgather.git
   git clone https://github.com/yourusername/cedar.git
   ```

2. **Configure mrgather:**
   - Copy `.env.example` to `.env`
   - Add MyReports credentials

3. **Configure CEDAR:**
   - Edit `config/config.R` with local paths

4. **Run update:**
   ```bash
   cd cedar
   ./scripts/update-data.sh -s 202680
   ```

The script handles the rest automatically!

---

## cedar-repl.R

`cedar-repl.R` bootstraps a persistent, non-Shiny R environment for developing
and inspecting CEDAR computations against local data. Use it for branches,
cones, backtests, and artifact builders when restarting the full app would add no
useful coverage.

Start it from the repository root:

```bash
R --vanilla --quiet
```

```r
source("scripts/cedar-repl.R")
```

The function layers load immediately with Shiny modules disabled. CEDAR tables
load lazily on first access, so a session can materialize only what the analysis
needs:

```r
nrow(cedar_sections)
nrow(cedar_registrations)

critical_students <- cedar_registrations |>
  dplyr::filter(subject_course %in% c("BIOL 1140", "CHEM 1215", "MATH 1215"))
```

Keep the process alive, edit code normally, and re-source the changed branch or
cone. Already materialized tables remain resident:

```r
source("R/branches/enrollment-projections.R")
source("R/cones/enrollment-projections.R")
critical_courses <- projection_course_group_courses("critical_courses")
critical_campuses <- projection_course_group_campuses("critical_courses")
critical_market <- projection_course_group_market_id("critical_courses")
always_monitored_courses <-
  projection_course_group_always_monitored_courses("critical_courses")

cl_enrls <- calc_cl_enrls(cedar_registrations, by_part_term = TRUE)
prepared_inputs <- prepare_enrollment_projection_inputs(
  cl_enrls = cl_enrls,
  sections = cedar_sections,
  students = cedar_registrations,
  target_courses = critical_courses,
  target_campuses = critical_campuses,
  target_market_id = critical_market,
  enrollment_through_term = 202660L,
  section_through_term = 202680L,
  intersession_parts_of_term = CEDAR_INTERSESSION_PARTS_OF_TERM
)
result <- get_course_enrollment_projections(
  prepared_inputs,
  target_term = 202680L,
  scope_courses = critical_courses,
  force_courses = always_monitored_courses
)
```

After the first input preparation, method edits normally require only the three
`source()` calls and the final cone call. The resident source tables and prepared
inputs are reused.

Build the replaceable working bundle in a clean non-interactive process with:

```bash
Rscript --vanilla scripts/build-enrollment-projections.R \
  --target-term 202680 \
  --as-of-term 202660 \
  --group critical_courses
```

Use `--courses "BIOL 1140,CHEM 1215" --campuses "ABQ,EA" --market-id my_market`
instead of `--group` for an explicit ad hoc scope, and `--output PATH.qs` to
control the artifact path. Named groups carry their own campus and market scope
and always-monitored core; remaining group courses are pressure-screened.
Explicit ad hoc courses are forced through for diagnosis. The publisher runs
the same feature, cone, and branch code as the lab; it does not start Shiny.
The standard comparable-history window begins with Spring 2022; MATH 1215 has a
documented Fall 2025 curriculum break. These effective floors are saved in the
bundle's model configuration.

### Automatic projection refresh

Projection freshness is now automatic. After a successful fetch/parse/transform,
`update-data.sh` runs the builder with `--refresh`. Configure the policy in
`config/enrollment-projections.yml`:

```yaml
enabled: true
target_term: next_spring
as_of_term: latest_settled
group: critical_courses
```

The defaults select the next Spring **after the settled enrollment edge** and
use that edge as the cutoff. Advance registrations do not move this boundary.
Only Spring targets are currently supported. You can pin explicit term codes in
the policy instead, or set `enabled: false` to stop automatic builds. Policy
changes belong in the deployed configuration and should be committed so the
next deploy does not reset them.

The check prepares the canonical model inputs and compares their content,
model-source hashes, scope, and configuration with the saved artifact. Missing,
unreadable, incompatible, or changed bundles rebuild. Older bundles without a
freshness signature rebuild once to acquire it. Identical re-pulls, reordered
prepared rows, and unrelated post-cutoff registrations reuse the artifact
without fitting or rewriting it. New target-course registrations and schedule
changes **do** count because the bundle includes that operational context.
Daily checking still loads and prepares data; it avoids the much more expensive
fitting and rolling backtests when nothing relevant changed.

Production publishes through the `cedar-projections` Compose service: the
deployed Shiny image and data mount, plus the one writable `output/` mount in
the stack. The app service keeps `output/` read-only, and a `--volume` on the
command line does **not** loosen that — the service definition wins, and the
build dies on a read-only filesystem — so the publisher has to be its own
service. It sits in the `tools` profile, so `docker compose up` never starts
it. No host R installation is required. Local refreshes use system R with
`--vanilla`.

To check and refresh immediately, without fetching data again, run from the
deployed repository (normally `/root/cedar`):

```bash
docker compose run --rm --no-deps -T --user "$(id -u):$(id -g)" \
  cedar-projections scripts/build-enrollment-projections.R --refresh </dev/null
```

Redirect stdin whenever this runs from a script fed to a shell over SSH: an
attached `docker compose run` inherits that stdin and consumes the rest of the
script as container input.

For a one-time **forced** build, copy
`config/enrollment-projections-request.example.yml` to
`output/projections/rebuild-request.yml` and fill in `target_term`,
`as_of_term`, and `group`. This overrides the policy for one run and clears
only after successful publication. The next refresh returns to the policy;
edit the policy itself to keep a target or cutoff pinned. Direct
`--target-term ... --as-of-term ... --group ...` builds also remain available.
Manual requests take precedence even when automatic builds are disabled.

New app sessions read the published file; existing sessions need a page reload.
The usual `restart-cedar.sh --update` morning job handles the app restart too.
Ordinary container starts and user sessions never build projections.

Failures preserve the previous artifact, return a nonzero scheduler status, and
retry on the next successful data refresh. A one-shot request remains queued
when it fails. Automatic and manual checks share `rebuild-request.yml.lock`
to prevent overlap. A hard-killed process leaves this lock behind; its
heartbeat stops with the process, and the next run takes the lock over once
the heartbeat is 10 minutes old (ISSUES.md I6), so nothing needs removing by
hand. Removing a one-shot
request cancels that force-build, not the automatic policy. "Cannot create the
rebuild lock" is a different failure: there is no lock to remove, and
`output/` is not writable from wherever the build ran (ISSUES.md I19).

By default the command replaces
`output/projections/enrollment-projections-TARGET-latest.qs`. Routine reruns are
not an official forecast archive. When projections are deliberately published
for a scheduling decision, use `--output` with a reviewed, labeled filename to
retain that official vintage.
Store official vintages in a separate `output/projections/vintages/` directory
with a dated decision label, retain them permanently with production backups,
and never reuse a filename. Morning rebuilds replace only the working `latest`
artifact. The saved bundle embeds the normalized model source, SHA-256 hashes,
source provenance, target, cutoff, and build timestamp.

Inspect the canonical text table from the working bundle without starting
Shiny:

```r
bundle <- read_enrollment_projection_bundle(
  "output/projections/enrollment-projections-202680-latest.qs"
)
print_enrollment_projection_preview(
  bundle,
  courses = c("MATH 1215", "CHEM 1215")
)
```

This formatter reads the saved payload and does no model computation. Use it as
the fast table-contract check while developing methods; the eventual UI will
consume the same typed bundle tables rather than the rendered text.

This environment is an exploratory lab, not a test runner or publication path.
Formal behavior belongs in the designed-fixture `testthat` suite, and release
validation still runs through `./run-tests.sh --all`. Restart the REPL whenever
the underlying data files change.

See [Working on a calculation without Shiny](../docs/developers/testing.md#working-on-a-calculation-without-shiny)
for the complete workflow and evidence requirements.

---

## record-registration-snapshot.R

Keeps what the next refresh would overwrite: for every term in registration, or
scheduled and not yet open, one row per course, delivery campus, college and part
of term with the registered, waiting, early- and late-drop counts and the
schedule's active sections and seats. Aggregates only, no student ID. One file per
term per pair of class-list and schedule pulls, under
`output/registration-snapshots/`; a pair already recorded is left alone, so an
unchanged morning writes nothing. A source with no pull for the term (Spring's
class list before registration opens) has blank counts, not zeros.

`update-data.sh` runs it after the projection refresh. In production it runs in
the `cedar-projections` service, the only one that may write `output/`:

```bash
docker compose run --rm --no-deps -T --user "$(id -u):$(id -g)" \
  cedar-projections scripts/record-registration-snapshot.R </dev/null
```

Locally: `Rscript --vanilla scripts/record-registration-snapshot.R [--output DIR]`.
Read them back with `read_registration_snapshots("output/registration-snapshots")`.
Nothing in the app reads them yet; they exist so a Spring projection can later be
revised by registration pace against the same week a year earlier. Why the counts
cannot be rebuilt afterwards, and the grain: `R/branches/registration-snapshots.R`.

---

## population-course-pressure.R

The text-first preview of a population's path through the courses its degree
plans share: for a named population group (`population_groups.csv`) and a list
of roadmap plans (`degree_roadmap_plans.csv`), each course at least two plans
require, with how many of the population took it and when relative to entering
the unit, DFW for the population beside every student, when a DFW was retaken
(next regular term, a summer, later in the year, not within a year), and in
which seasons and parts of term it is offered with seats and first-day fill.
It is `format_population_course_pressure()` over
`build_population_course_pressure()` (`R/features/population-course-pressure.R`).

```bash
Rscript --vanilla scripts/population-course-pressure.R \
  --group "Health Professions (Clinical)" \
  --plans "nursing-bsn-2026,medical-laboratory-bs-2026,population-health-bs-2026" \
  --campus ABQ --min-plans 2 --min-n 10 --years 3 [--output PATH]
```

`--courses "BIOL 2210,CHEM 1215"` names the courses instead of deriving them
from the plans; `--level Undergraduate` scopes the population. It loads the
class list, programs, student terms and both measure tables, so run it with the
app stopped when they share a machine (in production, through the
`cedar-projections` service as the snapshot script above). The preview is
computational evidence, not UI evidence; a Shiny surface reads the payload.

---

## pull-production-data.sh

Copies production's prepared tables (`cedar_*.qs`, `cedar-status.json`) into
your local `CEDAR_DATA_DIR`, so a development machine runs on the data
production serves without re-running the MyReports pulls or the transform. With
`--projections` it also copies the saved projection bundles into
`output/projections/`. Nothing local is deleted: a replaced file is kept in a
dated `.backup-YYYYMMDD-HHMMSS` folder beside it.

Set the connection in `.env` (gitignored; never commit a host or a login):

```bash
CEDAR_PROD_SSH=yourlogin@production-host
CEDAR_PROD_DATA_DIR=/root/shared-data      # production's CEDAR_DATA_DIR
# CEDAR_PROD_OUTPUT_DIR=/root/cedar/output # only for --projections
# CEDAR_PROD_SSH_PORT=22
# CEDAR_PROD_SSH_KEY=~/.ssh/id_ed25519     # a key ssh does not offer by default
```

```bash
scripts/pull-production-data.sh --list          # what production has; copies nothing
scripts/pull-production-data.sh --dry-run       # print the commands
scripts/pull-production-data.sh                 # copy the prepared tables
scripts/pull-production-data.sh --projections   # and the projection bundles
scripts/restart-cedar.sh                        # so the app reads them
```

`--method auto` (the default) uses `rsync`, which copies only what changed,
when the server allows a shell command; an account limited to file transfer
gets `sftp`, which downloads every matching file. Force either with
`--method rsync` or `--method sftp`. An SSH key saves typing the password for
each connection; name it in `CEDAR_PROD_SSH_KEY` when it is not one ssh offers
by default. A draft schedule for an upcoming term reaches your machine
this way once production's refresh has pulled that term's DESR.

`scripts/cedar-repl.R` reads `<repo>/data`, which can be a separate copy from
`CEDAR_DATA_DIR`; point `CEDAR_DATA_DIR` at it for one run
(`CEDAR_DATA_DIR=$PWD/data scripts/pull-production-data.sh`) to refresh that
copy too.

---

## Other scripts (future)

This directory is for utility scripts. Future additions might include:
- `backup-data.sh` — Archive historical data to cloud storage
- `validate-data.sh` — Run data quality checks
- `export-reports.sh` — Generate PDF/CSV reports from data

## Synthetic developer workflow

`bash scripts/dev.sh up` starts the isolated demo on localhost:3838. `restart`
loads editor changes, `test` runs the standard gate in Docker, `logs` follows
diagnostics, and `down` stops the demo while preserving its volumes. No mrgather,
institutional data, or production configuration is needed. See
[Your First Change](../docs/developers/first-hour.md).
# Catalog interpretation pilot

`normalize-degree-catalog.R prepare --analysis ANALYSIS --programs ID,ID --output
 data/catalog-normalizations/<institution>` prepares complete-program/concentration
and separate linked-course source packets. Versioned maintainer drafts live in
`institution/<id>/catalog_interpretations/<edition>/` and stage automatically in
Pathways > Catalog Readings > Program review. The page compares catalog
and interpretation, focuses attention on unresolved cases, and records a single
whole-unit sign-off. Upload controls are commented out for future shared use.

For an explicit validation/staging run, use `stage --root REVIEW_ROOT --drafts
DIRECTORY --capture-root CAPTURE_ROOT`. The retained `import` command uses the
same validation boundary for maintenance or future API responses. No API calls
run now. Review exports are not yet compiled into semester plans.
See [catalog-normalization.md](../docs/developers/catalog-normalization.md).
