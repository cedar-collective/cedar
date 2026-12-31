---
title: Enrollment Projection Architecture
parent: Developer Guide
nav_order: 10
---

# Enrollment Projection Architecture

CEDAR's enrollment projections are a reusable, non-UI computation and saved-data
contract. The first pass projects only an explicit course scope, evaluates every
method with rolling-origin aftcasts, and publishes one versioned bundle for Shiny
and other CEDAR features to read.

The computation does not run in a module and does not read global data. This is
deliberate: method development and artifact publication must remain testable in
a vanilla R process without loading or restarting Shiny.


## The rules in brief

The rules an agent must not violate, each written out in full below. This is the one summary: `AGENTS.md` and `testing.md` link here.

- The forecast target is **unique total class-list demand** — not DESR final enrollment, not census.
- **Capacity is an audit and planning comparison, never a demand predictor.** Capacity reached means first-day occupancy filled 98% of the seats or more, never that ever-registered demand exceeded them; an unknown first day is unknown occupancy, neither reached nor unreached. A reached-capacity overprojection is labeled `Capacity-bounded`; never display its one-sided technical zero as ordinary 0% error.
- **Selection is rolling and the published accuracy is out of sample.** Prior same-season is the default; a challenger replaces it only by beating it by `selection_challenger_margin` on at least `selection_min_backtests` (3) earlier shared aftcasts, the rule is replayed at every historical fold, and `wape` / Depth / Accuracy on the published row are the realised error of what the rule would have picked. Never report a winner's fit on the folds that chose it (the 0.18.0 engine did: 13.7% reported, 16.5% honest, 15.9% for doing nothing).
- **Two candidates, one idea (0.20.0; seats judged on the first day from 0.21.0).** Prior same-season is the spine. The adjusted candidate is the spine plus a floor where the prior term was saturated (first-day fill at or above 90%: the students still waiting who are on no campus's class list in the market, added to the spine in its own ever-registered units, never to first-day enrollment — ISSUES.md I27) plus deltas read from the term just finished: the course's own enrollment change, the change in its listed predecessor (`projection_sequences.csv`, the course taken the term before it; 0.26.0) at that pair's own rate, and its other feeders' pooled change, each times the historical carry-through rate. A listed predecessor's students leave the pooled feeders, so none counts twice. Enrollments, never grades. `validate_spine_rows()` rejects an adjusted row whose parts do not sum. No other level estimator and no bias correction: the audits are in `forecasting-lessons.md`, and a new candidate enters only as a challenger that beats the spine rolling. Planning sections and seat gaps are sized from projected registrations (`projected_classlist_total`), not first-day seats (0.23.0). Registrations run a median 8% above the first day, and that margin is deliberate: running short of seats costs more than an empty one. Sized on the first day, 61% of 207 past aftcasts planned fewer seats than were filled on day one; sized on registrations, 32%, with seats short and spare in balance. `projected_first_day_equivalent` (registrations times the course's first-day retention) is shown beside it as context, never as the planning number.
- **Intersession is out of the forecast (0.24.0).** `prepare_enrollment_projection_inputs()` drops sections and class-list rows in an `intersession_parts_of_term` part of term (`settings.csv`; UNM's December `INT`) before anything reads them. It starts weeks after the term's first day and registers after the term settles, so counting it blanked first days (ISSUES.md I28) and read the Fall spine from a partial Fall (I35).
- **The pressure bump is a planning allowance, never a forecast (0.23.0; 5% from 0.26.0).** A course near full on the first day in every one of its last three same-season offerings with a known first day (at least two) is planned for 5% more registrations than last time, or for the students left waiting if that is more. A near-full course's registrations follow its seats — given 10% or more seats they filled them (89 course-terms), held flat they stayed flat (139), cut they fell by the cut (51) — so its count understates demand. 5% is the median always-full Fall 2026 course's waiting backlog (4.7%), chosen over 10% because new sections need instructors who may not exist; feeders never cancel it, because the backlog does not leave with them. The bump raises `planned_registrations` and the sections, never `projected_classlist_total`, WAPE or the accuracy axes. The 5% is an allowance until retained waitlists can measure it; it must not be silently tuned. The page replays the share on the published past forecasts (`projection_pressure_bump_record()`, arithmetic over the saved aftcasts): the total against what registered and the typical miss, with and without it. A headcount-growth allowance was replayed in its place on 2026-11-20 and came within a point on both, so the rule stands (`forecasting-lessons.md`).
- **The plan follows the term just finished (0.26.0).** Where the published projection is the spine, `projection_plan_feeder_adjustment()` adds the adjusted candidate's listed-predecessor change every time and its pooled feeder change only when the feeders moved `plan_feeder_change` (5%) or more either way; where the adjusted candidate is published, its projection already holds both and the plan adds nothing. Only Spring plans follow feeders (`plan_feeder_seasons`, 0.27.0): following Fall feeders made past Spring forecasts closer, while a Spring feeder's change pointed the way the Fall course moved no more often than chance, so a Fall plan adds nothing and says why. `planned_registrations = max(0, projected + feeder adjustment + bump)`; `validate_pressure_bump_rows()` rejects any other sum, and the page states how much each part added. The sequence list is the institution's (`projection_sequences.csv`): a pair belongs on it only when most of the earlier course's students take the later one the next term and its changes have shown up there — not courses that merely share students, such as a cohort block.
- **Weak rows remain visible** with an explicit `Unrated`/`None` axis value and a reason. Do not withhold them, relabel them, or invent a default. Projections carry three independent reader-facing axes — `stability` (model-free, from the course's own history), `depth` (comparable aftcast evidence), `accuracy` (how close those aftcasts landed; shown to readers as **Reliability**, High / Moderate / Low, since 0.23.0) — plus `seat_consistency` (how often the course's seats moved 10% or more across the same aftcast terms), shown as counts beneath reliability. Readers see stability as **Own history** and depth as **Evidence**. They may disagree; never collapse them into one label. **Whose miss it was is read per aftcast, never off the seat count** (`projection_fold_miss_cause()`, ISSUES.md I40): the schedule's when a near-full course's seats moved the way the forecast missed or held at near full, the forecast's own when the course had seats to spare, whatever its seats did.
- **Where error comes from is shown, not asserted.** `annotate_projection_fold_conditions()` tags every aftcast with its seat change and whether the term before it was near full; `summarize_projection_error_sources()` sums the published rule's error by whose miss each aftcast was (`projection_fold_miss_cause()`, the same rule each course's reading uses), and the page's "Where forecast error comes from" panel renders it from the loaded bundle. Most error came when a near-full course's seats moved the way of the miss or held (80% of Spring 2027's aftcast error, 92% of Fall 2027's); only the rest, with seats to spare or seats moving against the miss, is the forecast's own.
- **Reader-facing text uses the page's words, never the model's.** Last year's registrations (not "spine" or "prior same-season"), the students still waiting (not "floor"), a change (not "delta"), a sharp change (not "regime"), near full (not "saturated"), past forecasts (not "aftcasts"), and a count that stopped at its seats (not "capped"). This covers the method labels in `CEDAR_ENROLLMENT_PROJECTION_METHODS`, every stored note the bundle carries (`floor_basis`, `delta_basis`, the adjusted candidate's `reason`, `floor_note`, `regime_note`, the recommendation) and the module's text; `test-projection-page-text.R` greps the module and the registry for the forbidden words, and the browser suite greps the rendered page. The internal names stay in code, column names and these developer pages.
- **The page states its record before anything is opened.** `projection_track_record_summary()` returns, beside the published and default WAPE, the error where seats held and where they moved (`seat_consistency_change`), the signed bias, a `headline` the module renders in the five-line brief (`projection_in_brief_ui()`), and a sentence that names the direction of the bias and why last year's count runs low. `enrollment_projection_attempts_ledger()` is the page's list of ideas tried, their result and status; it summarises this page's ledger and `forecasting-lessons.md`, and a test checks it is complete.
- **A miss the schedule set is shown grey, not red.** `projection_reliability_display()` labels a Low or Moderate course whose `miss_cause` is `seats` as "set by seats" in a neutral tone (`reliability_tone`, `reliability_label` on the view table); High stays coloured, and the rating itself (`accuracy`) is unchanged for sorting, flags and the preview.
- **The draft's own answer, beside the plan.** `build_enrollment_projection_draft_comparison()` adds `if_seats_fill`: for a course near full last year (`adjusted_saturated_prior`), the draft's seats times last year's registrations per seat (`observed_baseline` over the latest `recent_history` capacity); NA for a course with seats to spare. It is a planning comparison under the capacity rule above, never the forecast, and never enters WAPE or the axes.
- **A recent term with no first-day count for any course is named on the scope bar**, computed by `projection_undated_history_terms()` from the view's history (`meta$undated_terms`), never written in prose (ISSUES.md M32), and the bar counts the rows shown against the bundle (`meta$n_bundle_rows`).
- **The term just finished's waiting students are context, never the plan (schema 26).** `adjusted_waitlisted_preceding` counts the students left waiting in the term before the target on no class list for the course in the market; `NA`, never zero, when that term is unobserved or kept no waitlist rows. The page flags, states and sums it; nothing adds it to the forecast or the plan until Spring class lists can measure how many of them register.
- **The draft comparison is arithmetic over saved rows.** `build_enrollment_projection_draft_comparison()` sets each course's planned registrations beside the target term's schedule as the bundle captured it (`target_schedule_as_of`), separating a draft short of the students expected on day one from one short only of the planning margin. A changed draft rebuilds the bundle on the next refresh; Shiny never refits to compare.
- Miss explanations say `Potential explanation` / `Potential contributor` — not causal claims.
- Shiny and Course Dynamics read validated artifacts through `load_latest_enrollment_projection_bundle()` / `load_enrollment_projection_bundle()` and `build_enrollment_projection_view()`. They **never** fit, aftcast, pressure-screen, calibrate, or select a model in a user session.
- **Horizon, not season, decides which adjustments apply.** The Fall deltas read the term immediately before the target; two steps past the settled edge that term is itself unobserved, so the adjusted candidate carries the spine and the floor only and says so. Which season is the two-step target alternates through the year. A saturated prior term with no retained waitlist rows reports the spine as its own floor — an absence of evidence, never evidence that there is no latent demand.
- **One bundle per season, never "the latest".** Spring and Fall publish separately and neither supersedes the other, so discovery is season-aware: `find_enrollment_projection_bundles()` lists what is saved and every loader names either a season or an exact target term. Picking the highest saved target term would hide Spring the day Fall publishes. Summer is refused at the builder — a different demand regime with no comparable evidence base.
- **A growth scenario is arithmetic over saved rows, never a second forecast.** `build_enrollment_projection_scenario()` grows one named population's cohort and holds every other student in the course flat. Year 1 *is* the published projection at any growth rate; later years are labeled `Scenario`, carry no accuracy axes, and never borrow year 1's. Show the population's share of the course — 10% growth on 13% of a roster is a 1.3% course effect, and a reader who cannot see the share will assume the whole course grew.
- **Named populations come from `CEDAR_POPULATION_GROUPS`** (`institution/<id>/population_groups.csv`, read by `R/lists/population-presets.R`), shared by Pathways and projections so a group means one thing everywhere. Groups list *declared program codes* from `programs.csv`, never names; `population_group_major_codes()` adds each pre-major whose `leads_to` is one of them (`premajor_leads_to`) and each code a confirmed rename joins (`program_successions`). Never hand-list codes in a caller, and run `population_group_audit()` when adding a group — its `near_miss` output is how a code Banner added under a group program's name, or a pre-major with no `leads_to`, is caught instead of silently left out.
- `model_version` changes for calculation/selection/calibration/scoring; `schema_version` for artifact shape. Reused bundles are never rewritten.
- A new method is incomplete until the registry, branch candidate, rolling aftcast, bundle validator, text preview, designed fixture, real-data audit, and any affected UI/browser test agree.

## Production refresh

The morning refresh automatically checks projection freshness after successful
data transformation. `config/enrollment-projections.yml` defaults to the next
Spring after the settled enrollment edge, with that edge as the historical
cutoff and `critical_courses` as the scope. It can pin explicit terms or disable
automatic builds; the process never guesses an edge when data timing is missing.

The feature builder prepares the same inputs used by the analyses, normalizes
row ordering, and compares their content hash, model-source hashes, configuration,
and scope with the saved bundle. Missing, invalid, legacy-without-freshness, or
changed bundles rebuild. Unchanged bundles skip fitting and are not rewritten.
File timestamps and raw extract dates do not themselves cause rebuilds. The
prepared inputs include upstream populations, target registrations, and scheduled
capacity, so changes to those can legitimately refresh the saved output too.
This is a data preparation check, not a zero-cost check, but it runs outside
Shiny and does not refit or aftcast unchanged models.

An optional `output/projections/rebuild-request.yml` still forces one build with
explicit terms and scope and is cleared on success. The following refresh returns
to the configured policy; pin terms in the policy for a continuing override.
Failures preserve the old artifact and are reported to the scheduler; the next
successful data refresh retries automatically.

### Deploy-time model gate

Shiny never fits a model, so a bundle saved by older code is not replaced just
because new code shipped. A schema or scoring change would otherwise leave the
Projections page on its empty state until the next morning refresh, or until
someone remembered to rebuild by hand.

`.github/workflows/deploy.yml` closes that gap. After the health check passes it
runs `scripts/build-enrollment-projections.R --refresh-if-model-changed`, which
calls `enrollment_projection_model_drift()` to compare the saved bundle's
recorded schema version, model version, and per-file model source hashes against
the deployed source. It loads **no CEDAR table**: a no-change deploy costs about
a second, against roughly twenty minutes a bundle for a real rebuild (43 minutes
for the two on 2026-11-25, inside a deploy step that is stopped at 60), and most
deploys touch no projection source at all. Whether a diff will is said before
the merge: by `./run-tests.sh --changed`, and by the pull-request check named
`Deploy: rebuilds both projection bundles (about 45 minutes)`. Both read the
list through `scripts/projection-model-source.sh` (ISSUES M77).

The gate owns **model** staleness only. Data-driven staleness stays with the
morning refresh, which still runs the full signature comparison including
`inputs_sha256` over the prepared inputs. Anything unreadable, invalid, or
predating provenance tracking counts as drift — failing towards a rebuild is
correct, because the alternative is serving a page built by unknown code.

It never fails the deploy. The app is already serving by that point; a failure
leaves the previous bundle in place, is reported in the deploy log, and is
retried by the next morning refresh. A concurrent morning refresh holds the
build lock, so the deploy's attempt exits with that message rather than racing
it.

Because the gate reads the hashes of every file in
`enrollment_projection_model_source_files()`, editing any of them — including
the refresh feature itself — correctly triggers one rebuild on the next deploy.
What only reads a saved bundle for the page — its sentences, plan steps, flags,
course detail, draft comparison and text preview — lives in
`R/features/enrollment-projection-view.R`, which is deliberately off that list:
a wording change there deploys in minutes and rebuilds nothing. Anything the
bundle builder calls must stay in a listed file.

Use `scripts/restart-cedar.sh --update` for the morning refresh plus app reload.
The builder runs outside Shiny with a temporary writable output mount; normal
Shiny startup continues to consume saved bundles only. Rebuild for a new target
or cutoff, corrected historical inputs, or changed model/policy/scope. Retain
deliberately published official vintages under `output/projections/vintages/`
with unique dated names and production backups; only `*-latest.qs` is replaceable.
See [the scripts guide](https://github.com/cedar-collective/cedar/blob/main/scripts/README.md)
for the policy, force-rebuild, immediate-check, and retry commands.

## Grain and Scope

Every result is keyed by:

```text
market_id + subject_course + term_type + target_term
```

`college` and `department` remain descriptive metadata, not projection keys.
The named `abq_ea_course_market` is a deliberate exception to the normal campus
grain: ABQ and EA are treated as substitutable deliveries because online
enrollment is strongly governed by the seats offered. The market class list
counts each student-course once across both campuses and total capacity is pooled.

The underlying delivery rows are not discarded. `delivery_components` remains
keyed by:

```text
market_id + campus + college + subject_course + part_term + target_term
```

Those rows describe where seats are allocated and the prior comparable
census/capacity. `recent_campus_history` (schema 24) holds each campus's own
first day for the recent same-season terms, beside the pooled `recent_history`. They are evidence about delivery mix, not
independent campus-demand forecasts. Branch campuses never enter this market.

A named course group is a monitoring scope, declared in the institution's
`projection_groups.csv` and `projection_courses.csv`. UNM's `critical_courses`
group contains the canonical Gen Ed list (`include_gen_ed`) without its
second-language area (`exclude_gen_ed_areas`: those courses are limited by
instructors, so their registrations say little about demand), plus the
explicitly monitored FYEX and gateway courses and the two second-language
courses the file names, SPAN 1110 and SPAN 1210. Its always-monitored core is FYEX 1010,
1030, and 1110; MATH 1215, 1220, and 1350; BIOL 1140; CHEM 1215 and 1215L; and
ENGL 1110 and 1120. CHEM 1220 is not in the monitoring scope. The group is
restricted to ABQ and EA. Course membership uses exact `subject_course` values;
suffix variants are never included by prefix.

There is no implicit user scope because CEDAR has no login identity. A caller
must supply courses, campuses, and a named market, directly or through a course
group. Future department controls must resolve department codes through
`subject_units(dims)` before calling the feature builder.

The inexpensive pressure screen runs before student-level methods. It can retain
courses because they are always monitored, have a historical capacity
shortfall, show repeated high class-list registration fill, or have growth beyond scheduled
capacity. The always-monitored core proceeds to student-level methods and
aftcasts on every build; the remainder of the broad Gen Ed scope must pass the
pressure screen. An explicit ad hoc course request is also forced through for
diagnosis. The saved screen includes the number of recent terms with usable
capacity, the number at or above the fill threshold, every pressure flag, and a
plain-language reason. Excluded rows therefore say, for example, `1 of 3 recent
spring terms with class-list registrations at or above 90% of scheduled
capacity` and whether target capacity was
available for the other checks. A pressure-only scope with no included courses
publishes a valid zero-row bundle.

## Comparable History Window

The model window begins at the institution's `projection_history_start_term`
(`settings.csv`; UNM: Spring 2022, `202210`); a course may start later through
`projection_courses.csv`. Earlier target
enrollments, capacities, transitions, and aftcasts are excluded so
pandemic-era behavior cannot silently influence accuracy or method selection.
The immediately preceding source term may still support a structural transition
into the first eligible target; for Spring 2022 that source is Fall 2021. It is
a source population, not an older target outcome.

The requested `as_of_term` must be at or before
`cedar_data_edges(students)$last_enrolled_complete`. The bundle builder fails
closed when it cannot determine that edge or when the requested source term is
still filling. This prevents an advance-registration snapshot from being
treated as a completed upstream population.

Course-specific curriculum breaks can move the floor later. MATH 1215 begins
with Fall 2025 (`202580`), when the current high-enrollment curriculum appears.
Earlier small MATH 1215 offerings are not comparable, and MATH 1215X/Y/Z are
not folded into the base course. For a Spring 2027 forecast this leaves Spring
2026 as the only same-season MATH 1215 observation. The prior-Spring method and
its one-term first-day retention are permitted, but the row has `accuracy`
`Unrated` and `depth` `Thin` until the current curriculum accumulates at least
two aftcasts.

Both the general floor and course exceptions are saved in `model_config`. The
validator rejects saved recent-history or aftcast rows that precede the
effective course window.

## Enrollment Target

The primary target is the **first-day / ever-registered class-list proxy**:
every unique non-waitlisted student who appeared on the course class-list
extract as registered, an early drop, a late drop, or another auditable status.
Because CEDAR retains a final/current status rather than frozen roster snapshots,
this is not a literal first-day count. It is the closest recoverable gross
registration-demand measure:

```text
classlist_total = registered + dr_early + dr_late + other_non_waitlist
first_day_enrl  = calc_first_day_enrl(): students holding a seat when classes began
census_enrl     = registered + dr_late
final_enrl      = registered
```

`first_day_enrl` is reconstructed from each row's Registration Status Date
against its section's first class day (`calc_first_day_enrl(..., pool_campuses
= TRUE)`, each student-course once across the pooled market). It is the
occupancy every seat judgment reads (0.21.0). It is `NA`, never a partial count,
for a course-term whose class lists carry no status dates (`first_day_basis =
"undated"`), that has a section the schedule gives no start date
(`"no_start_date"`), or that has a session which had not begun when the class
list was pulled (`"sessions_pending"`, such as a second-half session;
ISSUES.md I28). A
pending term also carries `first_day_started_enrl`, the count over the sessions
that had begun. Divided by all the scheduled seats it is a lower bound on fill,
so `projection_judged_first_day()` uses it only where it already reaches the
level being judged (the saturation floor, the pressure bump, the expansion
response), and the floor note says "at least"; below that level the term is
unknown and the note names the session not yet begun (0.25.0). Aftcast actuals
and displayed fills read `first_day_enrl` alone.
`class_list_status_date_coverage()` reports which terms lack dates, and Admin >
Data & Usage lists them; never name the terms in prose, because re-pulling a
term's class list fills its dates in.

**Intersession is out of the forecast (0.24.0).** `prepare_enrollment_projection_inputs()`
drops sections and class-list rows whose part of term is in
`intersession_parts_of_term` (`institution/<id>/settings.csv`; UNM's `INT`,
December sessions that belong to Fall) before anything reads them. A student in
both a regular and a December section counts once, by the regular one. An
intersession starts weeks after the term's first day, so its rows made a
course's first day unknown until December (ISSUES.md I28), and it registers
after a Fall settles, so its students read the Fall spine from a partial Fall
(I35).

Before market aggregation, repeated ABQ/EA rows are collapsed to one
student-course-term. A currently registered record wins over a drop record; a
late drop wins over an early drop. This status priority makes the equations
reconcile while preventing a section or modality change from becoming two units
of demand. An unfamiliar non-waitlist status is retained in
`other_non_waitlist` for audit rather than dropped or assumed to occupy a census
seat. Projection WAPE, signed bias, and method selection all use
`classlist_total`. First-day, census, and final enrollment are saved with each
aftcast for historical lifecycle comparison, but they are not alternative
scoring targets.

Sections and seat gaps are planned for registrations, not first-day seats
(0.23.0): projected registrations plus the feeder adjustment and any pressure
bump (below). Registrations run a median 8% above the first day, because a
student who drops early frees a seat someone else takes, and the margin is kept
on purpose: running short of seats costs more than an empty one. Over 207 past
aftcasts with a known first day, sizing on the first day would have planned
fewer seats than were filled on day one 61% of the time; sizing on
registrations, 32%, with seats short (3,877) and spare (3,867) in balance.
Most of those course-terms filled their seats, so the first day undercounts
what they needed; see `forecasting-lessons.md`.

### Pressure bump

A course near full on the first day (`saturation_fill_threshold`, 90%) in every
one of its last `pressure_bump_window` (3) same-season offerings with a known
first day, at least `pressure_bump_min_terms` (2) of them, is planned for more
than it registered last time:

```text
unserved          = max(pressure_bump_share x spine, students left waiting)
pressure_bump     = max(0, unserved - floor already in the published projection)
planned_registrations = max(0, projected_classlist_total
                               + plan_feeder_adjustment + pressure_bump)
recommended_sections  = ceiling(planned_registrations / reference_section_size)
```

`pressure_bump_share` is 0.05 (0.10 before 0.26.0): the median always-full
Fall 2026 course left 4.7% of its registrations waiting, and new sections need
instructors who may not exist. Feeders never cancel the bump (they did before
0.26.0, at a 5% fall): a backlog does not leave with them, and their change is
the plan's feeder adjustment instead. A term whose first day is unknown is
skipped, never read as full or not full.

The reason is that a near-full course's registrations follow its seats: given
10% or more seats they filled them (89 course-terms), held flat they stayed
flat (139), cut they fell by the cut (51). The 5% is an allowance, not a
measurement, and every row says which. `projection_pressure_bump()` writes
`pressure_judged_terms`, `pressure_full_terms`, `pressure_bump_applied`,
`pressure_bump`, and `pressure_bump_note` (why it applies or why not);
`add_projection_recommendations()` adds `planned_registrations` and
`pressure_bump_sections` (the sections it adds). The forecast, WAPE and the
accuracy axes never include it, because a full course's registrations are
capped and would score any allowance as over-projection.
`validate_pressure_bump_rows()` rejects a bundle whose plan is not projection
plus feeder adjustment plus bump or whose sections are not sized from the plan.
The page states the total above the table (`projection_pressure_bump_summary()`).

### Feeder adjustment (0.26.0; Spring plans only from 0.27.0)

The spine is a year old when the schedule is built. Where the rule publishes
it, a Spring plan still reads the Fall just finished, from the adjusted
candidate's own deltas (`projection_plan_feeder_adjustment()`):

```text
plan_feeder_adjustment = delta_sequence                      always
                       + delta_feeder  if |pooled feeder change| >= plan_feeder_change
                       = 0             if the published method is spine_adjusted
                       = 0             if the target's term_type is not in plan_feeder_seasons
```

`plan_feeder_seasons` is `"spring"`. Scored on the 0.26.0 bundles' past
forecasts, error weighted by course size:

| Rule | Spring targets (198 folds) | Fall targets (195 folds) |
|---|---:|---:|
| Spine alone | 14.71% | 12.78% |
| Spine + listed sequence | 13.85% | 12.78% |
| Spine + sequence + pooled feeders, always | 13.61% | 13.03% |
| Spine + sequence + pooled feeders at 5% | 13.60% | 13.01% |

A Fall feeder's change carries into Spring; a Spring feeder's does not carry
into Fall. Among Fall targets the pooled feeder delta pointed the way the
course moved in 97 of 194 folds (correlation -0.09), and where feeders moved
5% or more, following them raised error from 11.56% to 12.01%. The sequences
are weaker in that direction too: 41% of Spring MATH 1512 students take MATH
1522 in Fall and are 29% of its Fall students, against 59% and 67% from Fall
to Spring ([forecasting-lessons.md](forecasting-lessons.md)). A Fall plan's
note says the rule. The adjusted forecast candidate
keeps its deltas in both seasons, because it publishes only by beating the
spine on earlier aftcasts.

`plan_feeder_change` is 0.05. A listed predecessor (`projection_sequences.csv`)
counts every time, either way, because its students go straight into the next
course: 68% of Fall ENGL 1110 students took ENGL 1120 the next Spring, and they
were 71% of its Spring students. The pooled feeders are a looser set, ranked by
transitions, and a move under 5% is noise against the course's own year. At
the pooled carry-through rates, a 5% feeder move changes the median course by
3%: not everyone who could take it does, and the backlog apart from feeders is
the bump's. When the adjusted candidate is published, its projection already
holds both deltas, and the plan adds nothing (`validate_pressure_bump_rows()`
enforces it). Two steps out the term just finished is unobserved, so there is
nothing to read and the note says so.

Published rows gain `plan_feeder_adjustment`, `plan_feeder_note` (why it
applies or why not, with each part's arithmetic) and `plan_feeder_sections`
(the sections it adds or removes, before the bump's). The page states the total
(`projection_plan_feeder_summary()`) beside the bump's.

The sequence list is fixed today and applied at past folds too, so the rates
learned at a past fold use a list chosen with later knowledge. The pairs are
structural (a course and its continuation), so the look-ahead is mild, and the
selection rule's out-of-sample accuracy is unchanged in kind.

### Reliability, whose miss it was, and where error comes from

The `accuracy` axis is shown to readers as **Reliability** (High within 10%
WAPE, Moderate to 20%, Low beyond; it was Close / Fair / Poor before 0.23.0).
The column keeps its name; only the values and the label changed.

`annotate_projection_fold_conditions()` tags every aftcast row with
`fold_seat_change` (the fold term's scheduled seats over the course's previous
same-season offering, minus one) and `fold_prior_near_full` (whether that
previous offering was near full on the first day; `NA` when its first day or
seats are unknown). Two summaries read them from the published rule's aftcasts
(`policy_selected`):

- `add_projection_seat_consistency()` gives each published row
  `seat_consistency`: High when the seats held within `seat_consistency_change`
  (10%) in every one of the course's reliability terms, Moderate when they moved
  in up to `seat_consistency_moderate_max_moves` (1), Low beyond, Unrated when no
  term can be compared; with `seat_consistency_reason`,
  `seat_consistency_terms` and `seat_consistency_moves`. The page shows the
  counts beneath Reliability ("seats moved in 1 of 4") and in the detail as a
  grey badge, never as a rating of its own: a seat move alone does not say
  whose a miss was (ISSUES.md I40).

Whose miss each aftcast was is one rule, read by both the page-wide panel
and each course's reading (`R/branches/enrollment-projection-error-sources.R`):

- `projection_fold_miss_cause(backtests, opt)` sorts each aftcast.
  "Near full" is first-day fill at `saturation_fill_threshold` (90%), after
  the fold term from `actual_first_day` / `scheduled_capacity`, before it from
  `fold_prior_near_full`; moved is `seat_consistency_change` (10%) either way.
  - `forecast` when the seats moved against the miss (added and the forecast
    ran high, cut and it ran low): the seats were not what limited it.
  - `schedule` when the seats moved the way of the miss and the course was
    near full: after the fold term or the term before it for an increase
    (new seats filled), after it for a cut (the cut capped it).
  - `seats_full` when the seats held and the course was near full after: it
    stopped at its seats.
  - `forecast` when the course had room (not near full after, and for an
    increase not before either), and for an exact hit.
  - `unknown` when the seat change, the error, or a fill the rule needs is
    missing.
- `summarize_projection_error_sources()` reads every published-rule aftcast
  with it, splits the forecast's own by whether the seats held, and sums the
  absolute error by source: `schedule`, `seats_full`, `forecast_seats_moved`,
  `forecast_seats_held` and `unknown`, each with its `owner` (schedule,
  forecast or unknown). The page renders it in **Where forecast error comes
  from** (`projection_error_sources_summary()`); the text preview prints it.
  Before schema 26 it split by seat change alone, so a move in a course with
  room counted against the schedule.

In the view (`R/features/enrollment-projection-view.R`):

- `projection_miss_attribution(projections, backtests, model_config)` sums
  each course's published-rule `abs_error` by cause, with `schedule` and
  `seats_full` together as `seats`, and returns `miss_cause` (the largest;
  ties to seats, then forecast), `miss_seat_share` and `miss_forecast_share`;
  `NA` for a course with no scored folds.
- `projection_reliability_reading()` gives each row one sentence from
  `accuracy` and `miss_cause`; `projection_flags()` flags Low with
  `miss_cause == "forecast"` as "Off 20%+ with seats to spare", the one Low
  the table flags; `projection_miss_sentence()` counts both kinds above the
  table and names the courses whose misses were the forecast's own (five or
  fewer), reading `accuracy_fair_max_wape` live. Both use the rule's own
  words: near full with seats moving the way of the miss or holding, against
  seats to spare or seats moving against the miss.
- `projection_miss_summary()` is that count as the figure the page draws
  above the table (`meta$miss`): every course shown in one of
  `projection_miss_groups()`'s groups, the Low ones by whose miss it was and
  labelled as the Reliability column labels them, with
  `projection_miss_sentence()` as the figure's text. The sentence and the
  figure read one count.
- `projection_track_record_summary(backtests, model_config)` states the
  published rule's record for step 1 of **How a course's plan is built**:
  its error over the past forecasts whose seats held, and over all of them
  beside prior same-season alone on the same terms. It replaced a hand-written
  "within about 6%, and no other forecast tested beat it", which no bundle
  checked. On the October 2026 bundles it reads 6.8% held, 15.2% against
  15.5% (Spring), and 4.9% held, 14.2% against 14.2% (Fall).
- `projection_summary_sentence()` names the forecast's change from last
  year's count ("The forecast is 0.7% below last Spring's 2,179: the changes
  in Fall 2026 point lower"), with a decimal under 1%. A near-full course's
  count is "capped by its seats and understates demand", never "a floor":
  that is evidence about last year, and falling feeders can take this year's
  forecast below it (ISSUES.md I42).
- `projection_waiting_flags(projections, model_config)`,
  `projection_waiting_notes()` and `projection_preceding_waiting_summary()`
  read `adjusted_waitlisted_preceding` (schema 26): the students left waiting
  in the term just finished on no class list for the course in the market.
  A course is flagged ("12 left waiting in Fall 2026") when they would fill
  `preceding_waiting_flag_sections` (0.5) of its `reference_section_size`;
  every course's detail and the build box say the count or why it is
  unknown. Context only: nothing adds it to the plan, because how many
  register in the target term cannot be measured until its class lists
  arrive (Fall 2026 is the first Fall with retained waitlists).

The rule replaced one read off the course's seat-consistency rating, under
which Low reliability with any seat move in the window was the schedule's.
That gave a course whose seats moved every year but never filled to the
schedule, though the misses were the forecast's own (ISSUES.md I40). On the
schema-26 bundles of 2026-10-29, 80% of Spring 2027's published-rule aftcast
error (301 aftcasts) and 92% of Fall 2027's (311) came when a near-full
course's seats moved the way of the miss or held; 20% and 8% were the
forecast's own. Split by seat change alone, the old panel gave 77% and 83% to
the schedule (`forecasting-lessons.md`).

### Draft schedule comparison

`build_enrollment_projection_draft_comparison(view)` sets each published row's
`planned_registrations` beside the target term's schedule as the bundle
captured it (`scheduled_sections`, `scheduled_capacity`, and per-campus
`delivery_components`), dated by the bundle's `target_schedule_as_of` (the
latest DESR `as_of_date` for the target term; `NA` when none is loaded). Each
course is one of: short of day-one seats (draft seats below
`projected_first_day_equivalent`), covering day one but short of the plan,
covering the plan, more than a section beyond it, or not in the draft.
`draft_vs_plan` is draft seats minus planned registrations, negative where the
draft is short. Each shortfall in a verdict names its own sections at the
plan's section size: the sections to reach day one and the sections to reach
the plan, never one count beside the other's gap. It is
arithmetic over saved rows: the bundle's refresh signature includes the
target-term sections, so a changed draft rebuilds the bundle at the next
refresh, and Shiny never refits to compare.

The page draws the comparison rather than writing it out. Beside `sentence`
the builder returns `parts` (the courses shown by verdict, most urgent first;
the four verdicts always, a course not in the draft only when there is one),
`headline` and `caption` (how many are short of day one), and `meters` (the
draft's seats over the registrations planned for them, and for the courses
near full last year `if_seats_fill` over their plan, each with `share`). The
Plan tab leads with the figure and the Draft schedule tab repeats it
over its table, whose verdicts carry the same swatches.

Expected first-day seats are still shown beside the plan, as context. For each
aftcast or current projection, CEDAR estimates a leakage-safe same-season
retention rate from earlier terms only, skipping any term whose first day
is unknown:

```text
first_day_retention_rate = sum(first_day_enrl) / sum(classlist_total)
projected_first_day_equivalent = projected_classlist_total
                              x first_day_retention_rate
```

The default uses up to four prior same-season terms with a known first day and
requires two. This converts gross registration demand into expected first-day
occupancy; it does not change the forecast target, determine whether
registration was constrained, or set the sections recommended. The target term's class-list snapshot is
kept outside training and supplies `target_classlist_total_to_date`,
`target_registered_now`, and drop counts to date. DESR supplies the schedule and
capacity only; its `total_enrl` is not a projection input or live-demand check.

Waitlists are not a method input. Class lists only began retaining waitlist rows
in 2026 (Summer 2026: 543; Fall 2026: 3,615); a past term's extract keeps only
students still waiting when it closed. There is no history yet to fit or test a
waitlist method against, so it cannot provide a defensible demand signal.

### Registration snapshots

The class lists and the draft schedule are overwritten by every refresh, and
neither can be rebuilt afterwards for a past week: a student who registered and
later dropped carries only the drop's status date, and a waiting student who got
a seat leaves no waitlist row. So the refresh keeps them.
`scripts/record-registration-snapshot.R` (run by `update-data.sh` after the
projection refresh) calls `record_registration_snapshot()`, which writes
`build_registration_snapshot()` for every term after the settled edge that has
a class list or a schedule to `output/registration-snapshots/`. It writes one
file per term per pair of class-list and schedule pulls, and skips a pair it
already holds.

Each row is one term, delivery campus, college, course and part of term. It
holds registered, waiting (the canonical rule), early and late drops, and active
sections and seats. A crosslisted class is one section, under its home
listing; seats are each listing's own, so a class's seats are its listings'
rows added together. A snapshot taken before 2026-12-12 (`schema_version` 1)
holds a crosslisted class's seats under its home listing only (ISSUES I138);
both versions are read, and a reader of seats across that date reads the
column. There are no student IDs. Part of term is kept so a reader can leave out intersession. A source with
no pull for the term has `NA` counts, never zeros: before Spring registration
opens, its draft schedule is kept and its class-list counts are unknown.
Nothing reads the snapshots yet. They are the evidence a pace revision (this
week against the same week a year earlier) and a projection against the
submitted draft schedule would both need. Neither is useful until a year of
snapshots exists.

The same run keeps a second kind, `return-*` files from
`record_return_snapshot()`: for each Fall or Spring term in registration, the
students enrolled in the term before it, grouped by home campus, unit, level,
classification, standing and two warning signs (late withdrawal, posted DFW
grades), with how many have registered, are only waitlisted, or have only
dropped. It is for retention, not projections: whether last term's students
are registering at last year's pace. About 3,600 rows and 23 KB a day, so a
year of daily pulls is about 5 MB. Why and how: `R/branches/return-snapshots.R`.

## Method Roles

Model 0.20.0 has two candidates and one idea: **seats needed is last year's
number, corrected for what can actually be seen**.

| Method | Role | What it is |
|---|---|---|
| Prior same-season | The spine, and the default | Last comparable season's class-list demand |
| Prior same-season + floor + latest-term changes | Challenger | The spine, raised to a floor when that term was saturated, plus two deltas read from the term just finished |

Reader-facing method descriptions live in
`CEDAR_ENROLLMENT_PROJECTION_METHOD_GUIDE` beside the registry in
`R/lists/enrollment_projection_groups.R` (platform; the monitoring scopes it
reads are the institution's files); the page generates its accordion from
that catalog and a registry test keeps the two in step.

### Why this shape

Two measurements on the 0.19.0 Spring 2027 bundle decided it (the full audit
is in [Forecasting Lessons](forecasting-lessons.html)):

- **The error lives where the schedule moved.** Over 238 rolling aftcasts,
  terms whose capacity held within 10% of the prior Spring aftcast at 6.1%
  WAPE; terms with 10% or more seats added at 23% (enrollment followed the
  seats, bias -22%); terms with seats cut at 39% (bias +38%). Seventy-seven
  percent of all error sat in the moved-capacity terms. A same-season baseline
  cannot see a schedule that has not been written, but it can see when the
  previous one was full.
- **A Spring roster is 86% continuing students, 7% new entrants, 5% repeaters
  after a Fall DFW, 2% returners.** Last Spring's count already carries the
  steady state of all four. Replacing the continuing block with population
  times take-rate gained 0.6 points; the components only add information when
  a Fall driver changed from the year before.

So the published number is the spine, moved only where something measurable
moved: the prior term was clipped by its seats, the course's own Fall
enrollment changed, or its feeders' Fall enrollment changed.

### The adjusted candidate

```text
seats needed = spine + floor uplift + repeat delta + sequence delta + feeder delta

spine         prior same-season class-list total
floor uplift  if first-day fill of that term >= 90%:
              students still waiting at close who are on no campus's
              class list in the market; else 0
              (unknown first day: saturation cannot be judged, uplift 0)
repeat delta  (course enrollment in the preceding term
               - same a year earlier) x repeat rate
sequence delta for each listed predecessor (projection_sequences.csv):
               (its enrollment in the preceding term, excluding students
               also in this course - same a year earlier) x its own rate
feeder delta  (distinct enrollment across the feeder set in the preceding term,
               excluding students in this course or a listed predecessor
               - same a year earlier) x feeder rate
```

The rates are learned only from pairs (preceding term, following same-season
term) that precede the target, over the last four such pairs and at least
two. The repeat rate is the share of students in the course in the preceding
term who were in it again the following same-season term. A course is a
feeder (0.30.0) when its preceding-term students took this course next at
`feeder_min_lift` (3) times the rate of a typical market student in that term
(anyone in another market course, counted once), from at least
`feeder_min_students` (20) transitions over at least two pairs, and the
`feeder_max_courses` (4) carrying the most such students are kept, ranked by
transitions, not by lift. Most are still the large first-year courses, now
each with the multiple that earns it the place; ranking by lift instead picks
small courses and forecasts worse ([forecasting-lessons.md](forecasting-lessons.md#feeders-ranked-by-lift-model-0300-2026-11-09)).
The feeder rate is one pooled share across the set so a student in two
feeders counts once; each feeder's lift and the market rate are saved beside
it (`feeder_lifts`, `feeder_base_rate`). A listed predecessor's rate is the share of its preceding-term
students who took this course next; its students leave the pool before the
feeder set is chosen, so the predecessor is never also a pooled feeder and a
student in both counts once, under the predecessor (0.26.0). **Both deltas read enrollments, not grades**, because grades are
not posted when the schedule is built; the rates embed the historical pass
and repeat behaviour, and the same terms can be re-read once grades land.

**The floor is in the spine's units (0.22.0).** The spine is the
ever-registered total, which already counts everyone who held a seat at any
point, early drops included. A student still waiting at close never held one,
so demand was at least the spine plus those students, and the uplift is
exactly their number. Until 0.22.0 the floor was first-day enrollment plus the
waitlist, compared with the spine. First-day enrollment leaves out the early
drops the spine counts, so the floor rose above the spine only when the
waitlist outnumbered the term's early-drop churn: on Fall 2027, 245 waiting
students in 36 saturated courses lifted the projection by 77, and 24 of those
courses not at all (ISSUES.md I27). `validate_spine_rows()` now rejects any
adjusted row whose uplift is not its waiting count when saturated and zero
otherwise.

The waiting count starts from the canonical class-list true-waitlist rule
(`R/branches/waitlist-demand.R`), which removes anyone registered in the same
delivery group. The market then removes anyone with a non-waitlist row on
either campus, because the class-list total already counts them: a student
holding an EA seat while waiting at ABQ survives the per-campus rule but is
not waiting in the pooled market (6 of 331 on Fall 2026). Class lists retain
waitlist rows only from Summer 2026, so a saturated earlier term says "no
waitlist rows retained" and the spine is itself the floor. That leaves the
floor almost no aftcast record: on the 0.22.0 bundles a handful of stray
Spring 2023 waitlist rows lift two Spring 2024 aftcasts by two students each,
and nothing else in either season's history reaches it. The
saturation test is `enrollment_capacity_metrics()` from `R/branches/enrl.R`
applied to first-day enrollment. Regstats' Saturation report still reads census
through `capacity_saturation_metrics()`, the same arithmetic on a different
lifecycle point; the two pages each say which they use.

Beside a floor the bundle reports the market's **expansion response**: among
same-season pairs before the target whose prior term was saturated and whose
capacity then grew 10% or more, the median share of the added seats that
filled (93% on the Spring 2027 build, 44 pairs). It is context for a reader
deciding whether to add seats, not a multiplier, because the question is how
many seats are needed rather than what a hypothetical expansion would fill.

A **regime check** flags any course whose own enrollment in the preceding term
moved 25% or more from the year before. It does not change the number; it
tells a reader to look (FDMA 2110 rebounded from 106 to 355 in Fall 2026 and
the 0.18.0 engine published 106).

### What a Fall target gets

The floor needs only the prior same-season term and applies to either season.
The deltas read the term immediately before the target; two steps past the
settled edge that term is unobserved, so a Fall bundle built from a Fall edge
carries the spine and the floor and says "Preceding term ... is not observed
yet" for the deltas. Which season holds which horizon alternates through the
year:

| Settled edge | One step out (deltas available) | Two steps out (spine and floor only) |
|---|---|---|
| a Fall term | next Spring | next Fall |
| a Spring term | next Fall | next Spring |

**Both current targets are pre-schedule.** Spring 2027 and Fall 2027 carry
`target_schedule_available = FALSE` for every row, so capacity-derived
comparisons are unavailable rather than zero and the recommendation reads
"Plan N sections", or "Plan at least N sections; prior term was saturated"
when the floor applies.

## Capacity Censoring

A full course records enrollment up to the seats the institution made available;
it does not reveal how many additional students would have enrolled. Ordinary
forecast error therefore rewards a naive method for reproducing a historical cap
and can punish a structural estimate for projecting above an unknown ceiling.

CEDAR retains four accuracy views:

| Metric | Meaning |
|---|---|
| `wape` | Ordinary error against actual class-list total; used when the history is not mostly capacity-reached |
| `first_day_equivalent_wape` | Error between projected first-day load and actual first-day enrollment, on terms where it is known |
| `capacity_censored_wape` | One-sided class-list error that does not penalize overprojection after registration reached capacity |
| `uncensored_wape` | Class-list WAPE only on terms whose registrations remained below capacity |

Historical capacity is marked reached when first-day occupancy filled 98% of
the seats or more:

```text
first_day_enrl / scheduled_capacity >= 0.98    (calc_first_day_enrl())
```

**98%, not 100%** (`CEDAR_FULL_FILL`, `R/lists/seat_fill.R`, shared with every page that calls a course full).
Capacity is pooled over every section, and a course with a few seats open
across many section times is full to the student choosing one: CHEM 1215
filled 682 of 690 seats on the first day of Spring 2026 (98.8%). At 98% a
50-seat course with one empty seat is full. On the 0.21.0 bundles the line
adds 12 Spring and 17 Fall course-terms of recent history to the reached set.

**It is not census either (0.21.0).** Census is the 15th day of instruction,
three weeks after the first day (the term calendar in
[enrollment-measures.md](enrollment-measures.md#the-term-calendar-and-seat-fill)), and the
drops in between empty seats that were full on day one: on 598 ABQ+EA course-terms with a known first day, median fill was
98.9% on the first day and 95.6% at census, 46% of course-terms were full on
the first day against 15% at census, and 199 were full on day one but under
capacity at census. An unknown first day is unknown occupancy:
`capacity_usable` is FALSE and the term is neither reached nor unreached, so it
leaves `uncensored_wape` rather than counting as an unconstrained term.

**It is deliberately not `classlist_total >= scheduled_capacity`.** The
ever-registered total counts seat churn: every early drop freed a seat that
someone else took, so it exceeds capacity whenever a course turns over. On the
Spring 2027 audit it marked 72% of course-terms as capacity reached, while
census marked 17% and final enrollment 6%, and in 87 of those 284 "reached"
terms fewer than 85% of seats were still filled at the end. Every downstream
reading of the flag (the Capacity-bounded label, the capacity caveat, the
demand signal, the pressure screen's chronic-fill test) depends on it measuring
real occupancy. For a target term still filling, which has no first day yet,
the students registered right now are its occupancy. First-day enrollment above
the nominal cap still counts as reached; overrides do not turn a bounded observation into an
unbounded one.

For a reached-capacity term, the observed class-list total is treated as a lower
bound on demand. The one-sided scored projection is:

```text
if capacity_reached and projected_classlist_total > actual_classlist_total:
    capacity_censored_classlist_projection = actual_classlist_total
else:
    capacity_censored_classlist_projection = projected_classlist_total
```

This preserves the full penalty for underprojection while declining to call an
above-observed estimate wrong when registration was bounded. A 0% cap-censored
error means that overprojection cannot be established; it does **not** prove
that latent demand was predicted exactly. Raw WAPE, cap-censored WAPE,
uncensored WAPE, bias, and exact aftcast terms remain visible together.
User-facing tables do not render that technical zero as `0.0%`. They label the
term `Capacity-bounded`, and an all-bounded accuracy window appears as
`Capacity-bounded (n/n)`. Mixed windows report the bounded count and identify
the numerical cap-censored WAPE as a minimum rather than an observed error.

The class list records everyone who registered but has no timestamps from which
to reconstruct peak concurrent occupancy. `classlist_total >= capacity` is
therefore CEDAR's operational historical ceiling signal, not a claim that the
exact minute of constraint is known. Retained registration snapshots or usable
waitlists would be required to measure blocked demand directly.

## Retired candidates

The registry once held nine candidates: three same-season baselines, a
student-level feeder-transition estimator, two Spring population methods, and
50/50 blends of each upstream signal with prior same-season. 0.19.0 retired the
undamped trend (+11.7% bias), the feeder estimator (+35% bias) and its blend,
and the population blend (a duplicate at correlation 1.000). 0.20.0 retired the
seasonal median, the raw and blended preceding-term ratio, both Spring
population methods and the anchored cohort blend: every one sat within 0.3 WAPE
points of the spine or lost to it under rolling selection. The feeder idea
survives as a delta, not a level estimator. The Spring cohort-cell preparation
went with the population methods; `cohort_composition` stays because the
growth scenario depends on it. The figures are in
[Forecasting Lessons](forecasting-lessons.html).

## Aftcasting and Selection

Backtests are rolling-origin evaluations. For each historical target, every
candidate receives only terms and student populations that precede that target.
The current target and future rows never enter training.

Accuracy is method- and course-market-specific. Every candidate and published
row stores `target_term`, `target_term_label`, `n_backtests`, the exact comma-
separated `backtest_terms`, their readable labels, and `backtest_term_range`.
Any UI showing WAPE must display this context at the row level; a percentage
without its evaluated terms is not an interpretable accuracy claim.

### Selection is rolling, and the published accuracy is out of sample

**Prior same-season is the default for every course.** A challenger replaces
it for a target only when, on at least `selection_min_backtests` (3) earlier
aftcast terms the two share, the challenger's WAPE was lower by at least
`selection_challenger_margin` (two points). Three, not two: replayed on the
0.19.0 Spring 2027 bundle with two shared folds, 26 challengers were live on
the 2026 fold and scored 11.4% where the default scored 8.2% on the same
courses; with three, the rule's realised record equals the default's.

**The same rule is replayed at every historical fold** with only the folds
before it, and the accuracy published for a course (`n_backtests`, `wape`,
the Depth and Accuracy axes, the prediction interval) is the realised error of
the method the rule would have picked at each fold. The saved `backtests`
carry `policy_selected`, and the recent-history table shows, for each past
term, the method that would have been live then. The published row's
`selection_common_n`, `selection_default_wape` and `selection_challenger_wape`
record the evidence that made the current pick; a default pick has none.

This replaced in-sample selection on 2026-10-16. The 0.18.0 engine chose the
minimum-WAPE method on the folds all eligible methods shared, which the
seasonal-trend candidate shrank to two terms for 80 of 83 courses, and then
reported the winner's WAPE on those same folds. Measured on the Spring 2027
bundle: the published picks scored 13.7% in-sample, the same rule replayed
rolling scored 16.5%, and prior same-season alone scored 15.9%. A rule that
cannot beat the default out of sample does not get to replace it, and a
`selection_wape` that is lower than the rule could have delivered is not a
number a reader should see. `tests/testthat/test-projection-model.R`
guards this with a fixture where the in-sample winner's fit is 2% and the
honest record is 8%.

Sparse rows (no prior same-season at all) fall back to the first applicable
observed baseline and say so.

### Three axes, not one label

A single `confidence` label was retired on 2026-09-07. It fused three
independent questions into one word and then reported the worst of them, so a
reader could not tell which had failed. Every row in the production scope came
back `Low` or `None`, including courses whose enrollment had barely moved in
five years and which aftcast to within 2%.

| Axis | Question | Values | Needs a model? |
|---|---|---|---|
| `stability` | Is this course predictable from its own history at all? | Stable / Moderate / Volatile / Unrated | **No** |
| `depth` | How much comparable aftcast evidence stands behind the selected method? | Deep / Moderate / Thin / None | No |
| `accuracy`, shown as Reliability | When we did aftcast it, how close were we? | High / Moderate / Low / Unrated | Yes |
| `seat_consistency` | Did the seats hold steady in those same aftcast terms? Shown as counts beneath Reliability, not as a rating | High / Moderate / Low / Unrated | No |

Readers see `stability` as **Own history** and `depth` as **Evidence**, both in
a course's detail; the columns keep their names.

**`stability` is measured with no model**, from the coefficient of variation of
the course's own comparable class-list series over `demand_history_window`
terms: Stable at or below 10%, Moderate at or below 25%, Volatile above, and
Unrated below `stability_min_terms` (default 3) comparable terms. Median and
maximum year-over-year change are carried beside it, because a single structural
break and steady churn produce similar CVs and call for different responses.

That independence is the point: stability is publishable for a course the
aftcast machinery cannot rate at all, which on a build where the upstream
population has not settled is most of the scope. It is also predictive rather
than merely descriptive — on the Spring 2027 build its CV correlates r = 0.69
with realised aftcast error, and **no course rated Stable was forecast Poorly**
(13 Close, 2 Fair, 0 Poor, in the labels of the time).

A `Volatile` rating is a finding, not a failure. A course whose enrollment
swings 50% year to year is one where something is moving, and the swing is what
deserves attention.

**`depth` and `accuracy` read the rolling-selection record** (`n_backtests`,
`wape` on the published row): how many folds the rule published and how far
those published aftcasts missed. For a course where the default was never
beaten that is prior same-season's own record; where a challenger took over it
is the mixed record a reader would actually have lived through. Since 0.19.0
`selection_wape` and `selection_n_backtests` are the same figures, so a row
carries one accuracy number. (The retired single label failed in part by
reading a common-fold count that topped out at 2 against thresholds written for
a per-method count that reached 4, so Medium and High were unreachable.)

`depth` is Deep at `depth_deep_min_aftcasts` (4) folds, Moderate at
`depth_moderate_min_aftcasts` (3), Thin at 1-2, None at 0. `accuracy` is High
at or below `accuracy_close_max_wape` (10%), Moderate at or below
`accuracy_fair_max_wape` (20%), Low above, and Unrated below
`accuracy_min_aftcasts` (2) folds. Term-to-term error variation is reported in
the reason text rather than collapsing the rating, so a close-on-average but
inconsistent method is visible as such.

**The axes are allowed to disagree, and usually do.** Deep evidence spans High,
Moderate, and Low reliability; a Stable course may have Thin depth. The validator
checks each axis against its own vocabulary separately, because a shared check
would have to accept every value on every axis and would catch nothing.

Qualifications are reported beside, rather than folded invisibly into, these
axes. A mostly capacity-reached history says that fit is to observed class-list
enrollment and cannot validate latent demand. A regime check says the term just
finished moved sharply. Material disagreement between the two candidates is
also named. The summary table compresses this to a short phrase; the course
spotlight preserves the full interpretation.
Prediction intervals use the selected method's historical 80th-percentile
absolute error. These are empirical planning intervals, not formal probabilistic
confidence intervals, and they assume seats like last year's (ISSUES.md M35).
`summarize_projection_range_coverage()` rebuilds each past published forecast's
range from the course's earlier published forecasts only and counts how often
it held, split by whether that term's seats stayed within
`seat_consistency_change` of the year before; the page states both rates. On
the 2026-10-24 bundles (model 0.25.0) it held 86 of 105 Spring forecasts and
98 of 115 Fall forecasts with steady seats. Where seats moved it held 40 of 99
and 28 of 91. Most misses fell below the registrations. When the target's draft schedule moves the seats by that much
from last year's same term, the row's range carries
`projection_range_seat_notes()`'s "Draft seats +X% on <term>: the range assumes
steady seats". The range is not re-centred on the draft: registrations follow a
saturated course's seats, and no measured rule says by how much for the rest.

### Signed error

WAPE remains unsigned. It answers how far projections missed in aggregate and
cannot honestly carry a plus or minus sign:

```text
WAPE = sum(abs(projected - actual)) / sum(actual)
```

The companion `weighted_bias` records direction using the same denominator.
Each method row also stores the standard deviation of its term-level
percentage errors, over- and underprediction rates, `direction_consistency`,
and a readable `signed_error_history`. A row-level interface should show WAPE
and bias together, followed by the exact aftcast terms.

**Bias correction was retired in 0.20.0.** The rolling multiplicative
calibration needed four training aftcasts plus two validation trials, and
five comparable Springs never supplied them: zero rows were ever corrected.
The floor and deltas correct the spine in the two places the audit found it
wrong, which is a narrower and more defensible adjustment than a learned
multiplier.

## Code Ownership

| Layer | File | Responsibility |
|---|---|---|
| List | `R/lists/enrollment_projection_groups.R` | Method registry and schema/model versions; reads the institution's course groups from `projection_groups.csv` / `projection_courses.csv` and the window start from `settings.csv` |
| Branch | `R/branches/enrollment-projections.R` | Inputs, the spine and adjusted candidates, pressure, aftcasts, rolling selection, recommendation, persistence |
| Cone | `R/cones/enrollment-projections.R` | One question: projection and section need for the screened scope |
| Feature | `R/features/enrollment-projections.R` | Explicit-cutoff orchestration, Spring-only publisher guard, artifact loader, filtered reusable view payload, content fingerprints, model-source provenance, and canonical text preview |
| Module | `R/modules/enrollment-projections.R` | Read-only Registration page over the saved feature payload |
| Script | `scripts/build-enrollment-projections.R` | Clean-process artifact publication |

Future modules, like Course Dynamics' Section Plan tab, must call the feature/cone
or read the saved bundle. They must not reproduce a model, backtest, pressure
calculation, or recommendation pipeline.

## Saved Bundle

Schema 27 (model 0.30.0) makes the pooled feeders earn their place by lift
(the adjusted candidate, above): candidates gain `feeder_lifts` ("MATH 1215
13.7x, ...", each feeder's rate of taking the course next over the market's)
and `feeder_base_rate` (that market rate), published as
`adjusted_feeder_lifts` and `adjusted_feeder_base_rate`; the model config
gains `feeder_min_lift`, and `feeder_max_courses` and `feeder_min_students`
move from 8 and 3 to 4 and 20. On the same data the adjusted candidate's
Spring aftcast error is 13.3% against 13.2%, and the published rule's 14.4%
against 14.5%; the evidence and the stricter rules that lost are in
[forecasting-lessons.md](forecasting-lessons.md#feeders-ranked-by-lift-model-0300-2026-11-09).

Model 0.29.0 (schema 26, unchanged) reads each student-term's classification
and major off `cedar_student_terms` (ADR-001 step 5): the classification
academic studies recorded for that term, and the primary major
(`primary_major_code`), where 0.28.0 took the most common value on the
student-term's class-list rows. The class list stamps a late pull's
classification a step ahead (ISSUES.md I47), which moved the incoming
first-semester signals for terms pulled late. A class-list student-term the
table lacks is refused.

Model 0.28.0 (schema 26, unchanged) reads by course (ADR-001 step 4). A
bundle's `subject_course` is the course id: the last code of a confirmed
succession in `course_code_history.csv`, which for a course never renamed is its
code. `enrollment_projection_course_scope()` resolves the course group and the
forced courses to course ids, so a group naming a former code projects its
course; the builder refuses a demand history (`cl_enrls`) counted by code and
resolves the listed sequences to their courses. A renamed course's earlier
offerings are therefore its own spine, deltas and aftcasts, and a feeder
carried under two codes counts as one.

Schema 26 (model 0.27.0, no calculation change) adds the students left waiting
in the term just finished: candidates gain `waitlisted_preceding`
(`projection_preceding_waitlist()`), published as
`adjusted_waitlisted_preceding`. It is `NA`, not zero, when that term is not
observed or no monitored course in the market kept a waitlist row in it, and
it is never added to the projection or the plan. The model config gains
`preceding_waiting_flag_sections`. Saved reasons (`selection_reason`,
`depth_reason`, `accuracy_reason`, `capacity_miss_assessment`,
`potential_miss_explanation`, `why_uncertain`) drop "WAPE" and "aftcast" for
the reader's words, and `capacity_limit_note` no longer prints an unknown active fill as
`NA`.

Model 0.27.0 first shipped with schema 25. The model config gains `plan_feeder_seasons`,
and `validate_pressure_bump_rows()` takes it and rejects a feeder adjustment on
a row whose target season is not listed.

Schema 25 (model 0.26.0) adds the listed-predecessor delta: candidates gain
`delta_sequence`, `sequence_courses` and `sequence_change` (published as
`adjusted_delta_sequence`, `adjusted_sequence_courses`,
`adjusted_sequence_change`), and `validate_spine_rows()` includes it in the sum.
Published rows gain `plan_feeder_adjustment`, `plan_feeder_note` and
`plan_feeder_sections`; `planned_registrations` includes the feeder adjustment.
The model config gains `sequences` and `plan_feeder_change` and drops
`pressure_bump_feeder_decline`; `pressure_bump_share` is 0.05.

Schema 24 (model 0.25.0) adds `recent_campus_history`: the recent history's
terms again, one row per delivery campus that offered the course, with that
campus's `scheduled_sections`, `scheduled_capacity`, `first_day_enrl`,
`first_day_basis` and `first_day_fill` (each student counted once within the
campus). It never feeds a projection. It keeps a campus full on the first day
visible beside one with room, which pooling the market hides (ISSUES.md M36):
the summary flag "EA full in Spring 2026, ABQ had room" compares the latest
term's complete campus first days at the two seat-fill levels, read live, and
names that term. Published
rows gain `adjusted_prior_first_day_basis` (`complete`, `sessions_begun`,
`sessions_pending`, `no_start_date`, `undated`, `no_capacity`), so a prior term full on the
first day is flagged full rather than near full, and an unknown prior fill
names its cause. Validation requires each campus row to belong to a
recent-history term, once.

Schema 22 (model 0.23.0) sizes `recommended_sections`, `seat_gap`,
`projected_over_capacity`, the capacity notes, and the recommendation from
`planned_registrations` (registrations plus the pressure bump) instead of
expected first-day seats; `projected_first_day_equivalent` and its range columns
are unchanged and shown as context. Published rows gain
`pressure_judged_terms`, `pressure_full_terms`, `pressure_bump_applied`,
`pressure_bump`, `pressure_bump_note`, `planned_registrations`, and
`pressure_bump_sections`, and `seat_consistency`, `seat_consistency_reason`,
`seat_consistency_terms`, `seat_consistency_moves`; candidates gain
`feeder_change_rate` and `feeder_check`, published as
`adjusted_feeder_change_rate` and `adjusted_feeder_check`; aftcasts gain
`fold_seat_change` and `fold_prior_near_full`; the bundle gains
`target_schedule_as_of`. The `accuracy` values become High / Moderate / Low.

Model 0.22.0 keeps schema 21. Its `floor_uplift` is the spine-unit floor, and
`waitlisted_prior` counts only students on no campus's class list in the
market (ISSUES.md I27); `validate_spine_rows()` enforces that the two agree.

Schema 21 (model 0.21.0) judges and sizes seats on the first day of classes.
The market enrollment history gains `first_day_enrl` (and its
`prepare_projection_market_enrollment_history()` takes `sections` for the start
dates); aftcasts and `recent_history` carry `actual_first_day` beside
`actual_census`; `recent_history` fills become `first_day_fill` /
`first_day_capacity_gap`; and every `census_retention_*` and
`*_census_equivalent*` column is renamed `first_day_retention_*` /
`*_first_day_equivalent*`, because sections are now sized for day-one
occupancy. The per-campus `delivery_components` keep their census columns,
which are labelled as census and only audit the market rollup.

Schema 20 (model 0.20.0) has two candidates and no calibration columns. Each
candidate row carries the model's audit fields (`spine`, `spine_term`,
`saturated_prior`, `prior_first_day_fill`, `waitlisted_prior`, `floor_uplift`,
`floor_basis`, `preceding_term`, `preceding_term_change`, `regime_alarm`,
`delta_repeat`, `repeat_rate`, `delta_feeder`, `feeder_rate`,
`feeder_courses`, `delta_basis`), and `validate_spine_rows()` rejects an
adjusted row whose parts do not sum to its projection. Every published row
carries the adjusted candidate's evidence as `adjusted_*` columns whichever
candidate the rule selected, plus the expansion response and the floor and
regime notes, so the detail can show them for every course. The inputs gain
`waitlist_history`; `student_inputs$course_enrollments` returns for the
deltas. Schema 19 (model 0.19.0) added `policy_selected` on `backtests`, the per-fold
`aftcast_method_id` / `aftcast_method_label` on `recent_history`, the rolling
selection evidence columns on `projections`, a `preceding_term_history` input,
and renames the capacity columns to `capacity_fill` / `capacity_gap` (backtests)
and `census_fill` / `census_capacity_gap` (recent history) because they then
measured census occupancy. It drops `selection_uses_uncensored` and every
`feeder_*` column. Published rows size `recommended_sections` and `seat_gap`
from the occupancy equivalent, not the class-list headline: ever-registered
runs about 13% above census at the median, and sizing from it had recommended
596 sections against 505 scheduled for the same courses on a demand estimate
only 5% above their capacity. Schema 16 and later store the named market, exact course and campus scopes,
campus/part-term delivery components, metadata, source fingerprints, the full
effective model configuration, the pressure screen, published projections,
every current candidate, every aftcast row, method performance, and a normalized
four-term `recent_history` audit table. Each audit row stores the actual
ever-registered total, first-day enrollment, census enrollment, final/last-day
enrollment, sections, capacity, first-day fill, the aftcast the rolling rule would have
published that term and which candidate it was, signed error, the
capacity-censored flag and score, prior same-season enrollment/capacity changes,
and a typed potential-miss explanation. Schema 16 also attaches the preceding
term's all-campus university headcount, pooled projection-market headcount,
first-semester freshman count, and course DFW count/rate. DFW values are capped
at the derived graded edge. The post-hoc repeat count joins canonical DFW
students to same-course enrollment in the immediately following non-summer
term; it is explicitly diagnostic and never enters a candidate formula. It is
a recreated current-method aftcast, not a claim
that CEDAR published that method in the historical term. Saving the effective
configuration records defaults as well as caller overrides, including history
floors and selection thresholds. Candidate rows mark the selected method and
retain method role, applicability, evidence size, class-list WAPE,
first-day-equivalent, cap-censored, and uncensored WAPE, signed bias and error
history, and the spine / floor / delta audit fields listed above. The validator
rejects an adjusted row whose components do not reconcile or whose spine term
does not precede its target.

The validator rejects cutoff/target inversions, rows outside the saved course,
campus, or market scope, duplicate market rows, duplicate delivery components,
component totals that do not reconcile to market capacity, target-term
mismatches, and disagreement between a published method and its selected
candidate. Publication writes a temporary file and atomically renames it into
place.

`model_version` identifies the calculation contract; it changes when a formula,
method-selection rule, calibration rule, or threshold changes. `schema_version`
identifies the saved-file shape and can change without changing the estimates.
Model 0.17.0 excludes AUD from DFW and repeat-demand signals even when the
registration status is DG/DW. Rebuild older bundles before using them with this
model; validation rejects their older model version. The saved schema is unchanged.
Every schema-16 bundle also stores the Git commit when available, whether any
model source file differed from that commit, SHA-256 hashes, and an embedded
normalized copy of the source files that define the model. Validation recomputes
the hashes before a bundle can be read. This makes a dirty development artifact
inspectable, while official production artifacts should still be built from a
clean commit.

Routine development and UI recomputation replace
`enrollment-projections-TARGET-latest.qs`; they do not create permanent forecast
vintages. Retain an official vintage only through a deliberate `--output`
publication action when its numbers are used for a scheduling decision. A
materially revised decision can create another labeled vintage. The eventual
outcome record should reference that official forecast; an automatic archive
of every code run is explicitly out of scope.

Docker mounts the repository's gitignored `output/` directory read-only at the
same path inside the app. The one writable mount belongs to the
`cedar-projections` Compose service, which publishes bundles; a `--volume` on a
`docker compose run` against the app service does not override the app's
read-only mount, so the publisher runs as its own service. Publish the latest
bundle on the host before starting or restarting CEDAR; the UI does not write
artifacts. An absent or invalid bundle produces an explicit empty state instead
of a model run.

`format_enrollment_projection_preview()` renders the validated bundle as a
stable Markdown/text table containing the current projections and up to four
same-season evidence rows per course. It is the fast development view and the
table-contract reference for the Shiny module. The formatter performs no
model computation, and the module consumes the bundle's typed
`projections` and `recent_history` tables rather than parsing the text output.

The course detail also consumes typed `backtests` rows to plot every applicable
method against the three enrollment-lifecycle measures. The feature layer
filters these rows to the course's term type and builds the plot; the Shiny
module does not recompute methods or reshape model data.

The enrollment-movement accordion is built from the typed diagnostic columns
on `recent_history`. Student-term population signals are deduplicated before
counting. Course outcomes flow through `classify_enrollment_outcomes()`, so the
default passes only A+ through C and CR; every other recorded non-audit outcome
plus a non-audit late drop is DFW, while early drops never are. AUD is excluded
even under late-drop status; a blank/NA late-drop grade still counts as a
withdrawal. The feature layer
builds the schedule/upstream/DFW narrative and presentation table; the module
only renders that payload. Correlation is descriptive: schedule changes can be
a response to demand, so the UI never labels it a causal capacity effect.

Courses > Projections lists saved bundles with
`find_enrollment_projection_bundles()`, loads the reader's chosen target term
with `load_enrollment_projection_bundle()`, and filters it through
`build_enrollment_projection_view()`. It never runs a candidate method, aftcast,
calibration, or pressure screen. `server.R` owns the path and the file read; the
module receives a discovery reactive and a loader function. Course Dynamics >
Section Plan (2026-11-09) reads the same files through the same boundary: `server.R`
loads every saved bundle once per session, and
`enrollment_projection_course_outlook(bundle, subject_course)` (the feature)
builds the course's view and detail, or says why the bundle has none for it
(screened out, with the saved `inclusion_reason`; in scope with no row; or
outside the monitored groups). The tab renders `projection_detail_ui()` and
binds its outputs with `bind_projection_detail_outputs()`, the module's own
pieces, so the course page and the Projections page cannot disagree.

Discovery is season-aware because CEDAR publishes **one bundle per season**. A
Fall 2027 and a Spring 2027 projection are both current and neither supersedes
the other, so a loader must name a season (`load_latest_enrollment_projection_bundle(dir, "fall")`)
or an exact target term. The earlier "highest saved target term" rule would have
made the first published Fall bundle silently hide Spring from every reader.

## Population Growth Scenarios

A dean asks "if health professions grows 10% a year for five years, how many
students and sections will the critical courses need?" That question is answered
by `build_enrollment_projection_scenario()` (`R/features/enrollment-projection-scenario.R`)
as **arithmetic over rows the bundle already carries**. Nothing fits, aftcasts,
calibrates, or selects a model in a user session — the same rule that governs the
projection page, and also what makes the scenario fast enough to explore.

### What the bundle saves for it

`cohort_composition` (schema 18) records, per published course, the baseline
roster counted by each student's **same-term** `major_code` and
`student_classification`. The baseline term is the most recent comparable
same-season term at or before the cutoff — the same comparability rule the
projection methods use, so the composition describes the term the projection is
anchored to. Students with no program row that term are kept with
`major_code = NA`: they really are in the seats, and dropping them would stop the
composition summing to the course total.

Per-term `Major` is one of the fields the reliability contract marks safe, which
is why the composition can be attributed to a past term at all.

### The arithmetic, and the assumption it rests on

```text
pop_cohort   = baseline students whose major_code is in the population
year 1       = the published projection, unchanged
year k       = year 1 + pop_cohort * ((1 + g)^(k-1) - 1)
sections_k   = ceiling(year k / reference_section_size)
```

The assumption, stated on the page rather than implied: **the population's
headcount grows at the given rate and its students keep taking each course at
today's rate; everyone else in the course is held flat.** A course whose baseline
roster is 13% health-professions students therefore moves 1.3% when that
population grows 10%. The share is displayed per course, because a reader who
cannot see it will assume the whole course grew.

Section sizing goes through `projection_sections_for_demand()` /
`projection_additional_sections()`, shared with the bundle builder, so a scenario
at 0% growth cannot disagree with the projection it is anchored on.

### Honesty rules

- **Year 1 is the published projection at any growth rate.** Growth applies to
  the years after the target term.
- Later years are labeled `Scenario`, carry **no** accuracy axes, and never
  borrow year 1's. No aftcast has been run against a hypothetical.
- A course whose population cohort is below `min_population_cohort` (default 10)
  is **listed with a reason** rather than dropped or shown as zero — a thin
  population must read as thin evidence, not as an absence of demand.
- A course with no published projection to grow from is listed the same way.

### Named populations

Groups live in `CEDAR_POPULATION_GROUPS` (`institution/<id>/population_groups.csv`, read by `R/lists/population-presets.R`) and are
shared with Pathways, so "health professions" means one thing across CEDAR. They
list **declared program codes** (since 2026-11-16; they listed names before,
and one Banner name covers several programs, ISSUES M56).
`population_group_major_codes()` adds the pre-majors whose `programs.csv`
`leads_to` is a group code and the codes a confirmed rename in
`program_code_history.csv` joins. A name joins nothing.

What a code list can leave out is a code Banner adds later: a new variant under
a group program's name, or a pre-major with no `leads_to`.
`population_group_audit()` reports both as `near_miss`, and `unheld_codes`
lists group codes no student holds; neither joins the group until the file
says so. Run that audit when adding a group. `FMDL` ("Medical Laboratory
Science" against `MEDL`'s "Medical Laboratory Sciences") is the case that once
went missing; its `programs.csv` row leads it to `MEDL`. ISSUES.md I7
documents the mapping defect. The conversion from names kept every group's
codes exactly (each group resolves to the same codes it did by name on the
2026-11-16 tables), and the audit found no near miss.

**Measured on real data** (Fall 2026 baseline, 139-course scope): the clinical
group resolves to 27 codes and holds 4,358 of 27,982 seats — 15.6% — across
1,576 of 11,440 students. A hand-listed code set omitting `FRAD`, `FDEH`, `FEMS`
and `FMDL` would have missed 1,281 of those seats.

### Real-data audit of the saved composition

The check the designed fixtures cannot make: `cohort_composition` keys on
`cedar_registrations$major_code` while a population group's codes are
`programs.csv`'s. If those vocabularies disagreed, every cohort would
silently be zero and the scenario would report a flat line as a finding. They
agree:

| | Spring 2027 | Fall 2027 |
|---|---|---|
| Composition rows / courses | 6,028 / 83 | 7,016 / 90 |
| Students counted | 17,467 | 23,451 |
| Baseline terms used | 202310–202610 (Springs) | 202380–202680 (Falls) |
| Rows with `major_code = NA` | 0 | 0 |
| Composition rows matching the clinical group | 718 | 774 |
| Students matched | 2,767 | 3,471 |

Each course takes its own most recent comparable term as its baseline, which is
why four baseline terms appear rather than one, and every one is in the target's
season.

Fall 2027 at 10% annual growth, always-monitored scope — 11 courses scaled, none
excluded. The spread is the reason the share column exists:

| Course | Population in course | Share | Fall 2027 | Fall 2031 |
|---|---:|---:|---:|---:|
| BIOL 1140 | 475 | 68.5% | 684 | 904 |
| MATH 1350 | 290 | 25.0% | 1,161 | 1,296 |
| ENGL 1110 | 412 | 18.6% | 2,219 | 2,410 |
| CHEM 1215 | 113 | 12.8% | 915 | 967 |

The same 10% assumption moves BIOL 1140 by 32% and CHEM 1215 by 5.7%, because
the population is 68.5% of one course and 12.8% of the other. A reader shown only
the demand column would reasonably assume both grew 10%.

## Development and Release

Use `scripts/cedar-repl.R` for repeated real-data work, then re-source only the
changed files. Publish in a clean process with:

```bash
Rscript --vanilla scripts/build-enrollment-projections.R \
  --target-term 202710 \
  --as-of-term 202660 \
  --group critical_courses
```

Inspect the working artifact without starting Shiny:

```r
source("scripts/cedar-repl.R")
bundle <- read_enrollment_projection_bundle(
  "output/projections/enrollment-projections-202710-latest.qs"
)
print_enrollment_projection_preview(
  bundle,
  courses = c("MATH 1215", "CHEM 1215")
)

# List the saved model files and hashes, then inspect exact saved source.
enrollment_projection_model_source(bundle)
cat(enrollment_projection_model_source(
  bundle, "R/branches/enrollment-projections.R"
))

# This path form remains available after CEDAR has moved to a newer schema.
cat(enrollment_projection_model_source(
  "output/projections/official-spring-2027.qs",
  "R/branches/enrollment-projections.R"
))
```

Focused fixture and architecture tests live in
the four `tests/testthat/test-projection-*.R` files (inputs, model, view, page text; the page's words in `_snaps/`) and
`tests/testthat/test-architecture.R`. The projection browser suite exercises
the saved-bundle table, filters, and row evidence through
`./run-tests.sh --e2e enrollment-projections`; the release gate remains
`./run-tests.sh --all`.

Model research findings, failed assumptions, and current real-data benchmarks
are maintained separately in
[Forecasting Lessons](forecasting-lessons.html). That file records evidence;
the live backlog remains in `ROADMAP.md`.

## Known Limits and Next Methods

- Structural estimates are signals, not identified latent-demand counts.
- The class list has no registration timestamps, so capacity reached is an
  operational signal rather than a recovered peak-occupancy observation.
- Method selection can be unstable with only two or three aftcasts; the rolling
  rule limits the damage (a challenger needs two shared folds and a two-point
  margin) but pooled or hierarchical shrinkage should be evaluated before
  expanding the scope.
- A robust ensemble of the observed baselines may improve class-list demand
  fit. A damped trend and a pooled growth factor were tested on the 0.21.0
  aftcasts and both did worse than prior same-season (Forecasting Lessons).
- About two-thirds of the aftcast error moves with the schedule, one
  registrant per seat. A projection conditioned on the submitted draft
  schedule is the largest open improvement; it needs that schedule archived.
- A censored count model is the principled next latent-demand candidate once
  the capacity contract is reliable.
- Registration-pace models require retained historical snapshots; the current
  one-snapshot-per-term data cannot support them.
