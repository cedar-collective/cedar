---
title: How unusual courses are found
parent: User Guide
nav_order: 4
---

# How unusual courses are found
{: .fs-9 }

**Registration anomalies and demand pressure, compared against each course's own history**
{: .fs-6 .fw-300 }

---

The [College page](college) opens on the courses that look unusual in one term, and the [Dept Dashboard](dept-dashboard) shows the same lists for one department under **Enrollment Signals**. Each course is compared with its own earlier terms. This page gives the rules behind those lists: what puts a course on one, and what each column says.

### Census, or registered so far

Each course is counted from the class list at its pull: the students registered, plus those who dropped late. Once a part of term has begun and its census date has passed, that is its census enrollment. Before then it is the students **registered so far**, and the lists say so: they name the column **Registered so far** and its comparison **Usual at census**. When a run mixes the two, the column reads **Registered** and each count taken early is marked *so far*. A course still registering sits below its usual because registration has not finished, so read a dip for such a course with that in mind.

---

## Thresholds

On the College page the thresholds sit under **Course levels and thresholds**, below the filters. Closed, that line says whether the standard values are in force or names each one that was changed. The Dept Dashboard's are fixed and lower, because a department has fewer courses to look through.

| Field | What it controls |
|---|---|
| **Min Impacted** | **Students past the usual range** must exceed this count for a course to appear in the bumps, dips, and drop tables. In Saturation, it is also the minimum class-list census enrollment for both target and historical course groups to be included. |
| **Min SDs** | Sets the width of that noise band, in standard deviations of the course's historical mean. Higher values require a larger deviation before any student counts as "outside," so fewer courses clear Min Impacted. |
| **Chronic Fill Rate** | The reconstructed fill a course must reach to count as "near full." One control drives both the **Near full now** label (the term shown) and the count of a course's prior **Terms full**. Default 90%. |
| **Min Terms at Cap** | How many prior same-type terms at or above the Chronic Fill Rate a course needs before it's tagged **Usually near full**. Default 3. |
| **Min Waiting** | Minimum class-list true-demand count to appear on the High Waitlists list. The threshold is inclusive. |

---

## How the comparisons work

{% include definition-summary.html id="regstats" %}
{% include definition-summary.html id="census-enrollment" %}

For enrollment and drop screens, **Off usual (SDs)** is the deviation from the
comparison mean divided by the calculated spread. **Students past the usual range** subtracts
`Min SDs × spread` from the directional enrollment deviation (or the absolute
drop-count deviation). Rows appear when Students past the usual range exceeds **Min Impacted**.
These are descriptive screening thresholds, not statistical significance tests.

Drop alerts are deliberately selected by **counts**, because the operational
question is how many students are affected beyond the course's usual count
variation. The tables also show **Drop rate**, **Usual rate**, and **Rate change, points**
so a larger course can be distinguished from a higher probability of dropping.
Those rates provide context; they do not independently admit or remove a row.

For each target, the mean and spread use **exactly the same earlier observations**
of that course, delivery campus, college, season, and part of term. Population SD
is `sqrt(sum((history − mean(history))²) / n)`. The target and later terms do not
contribute. Selecting several targets does not pool their baselines: an earlier
selected term may legitimately supply history for a later one.

An SD comparison is unscored with fewer than two earlier observations or zero
historical variation. How this is counted gives those counts separately for
enrollment, early drops, late drops, and fill. **Unscored does not mean normal.**
Two observations permit a calculation but are still a small evidence base.

A course is followed across the codes it has carried. When the institution's
code history records that one code succeeded another (a subject renamed, a
course renumbered), the earlier offerings count as the same course's history:
its comparison means, its spread, and its Terms full include them, and the
Course column names the former code with the terms it covered ("also HIST 320
(Spring 2020 to Fall 2020)"). A succession nobody has confirmed keeps the two
codes as two courses. How this is counted says how many flagged courses ran under
another code.

---

## Worth a Look

Worth a Look reads the lists below together. One screen alone can mislead:
a dip looks like falling demand until you see the same course is also near
full, which means the seats fell. Each flagged course takes the first pattern
its flags make, read on each campus separately:

| Pattern | What it says |
|---|---|
| **Seats cut** | fewer students than usual, and its sections are near full |
| **Students waiting** | students are still waiting for a seat |
| **Growth near capacity** | more students than usual, and its sections are now near full |
| **Growth with churn** | more students than usual, and more of them dropping |
| **Falling demand** | fewer students than usual, with seats to spare |
| **Rising demand** | more students than usual, with seats to spare |
| **Drop spike** | more drops than usual |
| **Fuller than usual** | fuller than its usual pattern |

A course that is only **usually near full** (near full in most earlier terms,
with nothing else unusual) is counted in the method panel but not listed:
that is a known state, not news. Those courses are on the page's last chart,
[Saturation, Term After Term](college#saturation-term-after-term).

The patterns fall in four groups, and **each group is its own chart**, with
its own list under it: **Short of seats** (seats cut, students waiting, growth
near capacity), **Demand moving, seats to spare** (falling and rising demand),
**More drops than usual** (growth with churn, drop spikes) and **Fuller than
usual**. Each chart places its courses by two measures:

- **Across:** its census enrollment (or its students registered so far) as a
  multiple of its average census in earlier matching terms, on a log scale, so
  half and twice its usual sit the same distance from **usual**.
- **Up:** the share of its seats filled, with the **near full** line drawn at
  the Chronic Fill Rate (90% unless you change it).

The charts share the across axis and the top, so a course sits as far
from usual in one as in another. Each chart's up axis starts just under its
own lowest course, so a group whose courses are all near full is not squeezed
into a band at the top: read its percentages off its own scale. Courses short
of seats sit near the top, left of usual when they shrank and right of it when
they grew; courses with room sit below the line.

- **Colour:** the card that counts the course's students, in that card's
  colour: Enrollment Bumps, Enrollment Dips, High Waitlists, Early Drops or
  Late Drops, or Saturation for a course listed for how full it is. A course
  with both early and late drops takes the colour of the one with more.
- **Shape:** the pattern. Triangles point down for fewer students than usual
  and up for more.
- **Size:** the students behind the flag: those beyond the usual range, those
  waiting, or the extra drops. A course flagged only for its fill has no count
  and is drawn smallest.

A course more than four times or less than a quarter of its usual is drawn at
the chart's edge, and its hover gives its actual multiple. A course with no
earlier offering, or no usable seat count, can't be placed, so it is left off
the chart. The method panel counts both. **The list folded under each chart (Data
behind the chart) has every course in its group**, ranked by pattern, then by
the students behind it, ten to a page.

"Near full" is not "full": CEDAR calls a course full at 98% of its seats on the
first day. The Saturation list's **Near full now** and **Usually near full** badges
use the 90% line.

## Signal categories

Most tables include a **Earlier terms** sparkline of the flagged metric across matching
offerings, with the selected term dotted in place. When reviewing an older term,
the line can include later offerings as context; they do not affect its flag.
A **▲/▼** chip describes the trend heading *into* the selected term. The tooltip
separately labels the full-arc trend and the **prior average** actually used for
comparison, including its number of earlier terms.

### Enrollment Bumps

Courses with reconstructed census enrollment higher than their historical average for the same term type. The key column calculations:

- **census_enrl_mean** — mean reconstructed census enrollment across strictly earlier matching offerings
- **Off usual (SDs)** — (census_enrl − census_enrl_mean) ÷ pop_sd
- **Students past the usual range** — (census_enrl − census_enrl_mean) − (Min SDs × pop_sd)

Bumps are most important to inspect when the course is near capacity.

---

### Enrollment Dips

Courses with reconstructed census enrollment **below** their historical average for the same term type — the mirror image of Enrollment Bumps. A dip can signal shifting student interest, a competing option, a scheduling or format change, or an instructor change that hasn't been widely noticed.

- **census_enrl_mean** — mean reconstructed census enrollment across strictly earlier matching offerings
- **Off usual (SDs)** — (census_enrl − census_enrl_mean) ÷ pop_sd (negative for a dip)
- **Students past the usual range** — (census_enrl_mean − census_enrl) − (Min SDs × pop_sd)

The concern tier reflects the severity of the shortfall (a `_low`-direction tier).

---

### High Waitlists

Course-title, delivery-campus, college, term, and part-of-term groups where
class-list true demand is at least the `Min Waiting` threshold. The count uses
the same definition as the linked Waitlists page: distinct WL students after
removing anyone who also holds an RE/RS/RR registration in that matching group.
Duplicate WL rows do not add students. A large waitlist means expressed demand
is already outpacing available seats and may be worth a capacity or scheduling
check; it does not prove another section will fill.

Selecting a Waiting count opens Waitlists with that row's course title, term,
delivery campus, college, and part of term, plus the page's department and
level. The destination therefore shows the same reporting group and
should reproduce the linked count.

---

### Saturation

The Saturation list screens fill against earlier matching offerings. Its fill
measure divides the **class-list census proxy** (`registered + late drops`) by
**DESR scheduled capacity**. This keeps the numerator on one lifecycle source.
Only course groups matched at course, term, delivery campus, college, and part
of term enter the series. 

Every flagged course gets a **Status** tag for each signal it trips (a course can carry more than one):

- **Near full now** — the term's fill is at or above the **Chronic Fill Rate** (default 90%).
- **Usually near full** — the course reached that ceiling in **Min Terms at Cap** or more prior same-type terms (default 3), *even if it has room in the term shown*.
- **Fuller than usual** — fill is at least Min SDs above its prior mean, using population SD from at least two earlier matching offerings with positive variation. This describes occupancy above its usual level, not registration speed.

Only **Fuller than usual** or **Usually near full** admits a course to this table.
**Near full now** is an additional label on those rows, not an independent entry rule.

Columns:

- **Filled** (drives flagging) = class-list census proxy ÷ DESR scheduled capacity. Shown as the bar.
- **Usually filled** = the same source-aligned fill measure averaged over earlier matching offerings. Read it next to Filled to compare the selected term with its prior pattern.
- **Schedule's own fill** = DESR enrolled ÷ capacity, shown on hover as secondary source context. It represents final enrollment only when pulled after term end. A **▾N** marker shows the late drops included in the class-list census proxy when N is at least 5.
- **Earlier terms** = a sparkline of the same fill measure across matching offerings. Later terms can appear when reviewing an older target. Hover for the full-arc trend and the strictly prior comparison average.
- **Above usual (SDs)** (`sd_above_mean`) = SDs above the course's own historical mean census fill — the Fuller than usual signal (blank when there isn't enough history).
- **Terms full** (`n_chronic_terms`) = prior same-type terms with census fill at or above the Chronic Fill Rate; **Min Terms at Cap** or more earns the Usually near full tag.

Sort by **Filled** for the highest selected-term fill, by **Usually filled** or **Terms full** for historically high fill, or by **Above usual (SDs)** for fill furthest above its prior pattern.

Class-list statuses reconstruct who remained through census; they do not recover
a frozen census roster or peak occupancy. Capacity still comes from DESR, so
class-list and section extract dates can differ. Groups whose implied fill is
not usable for capacity analysis are excluded.

---

### Early Drops

Courses with more early withdrawals (DR/DD) than their historical count
average. Higher counts may reflect scheduling conflicts, course-fit issues,
unclear descriptions, prerequisite mismatches, normal registration churn, or
simply a larger course. A count below its usual is never listed: drops add up
through the term, so a course that has not begun, or has only just begun, has
fewer than a whole earlier term's.

Column calculations follow the same pattern as Enrollment Bumps:
- **dr_early_mean** — mean early-drop counts across strictly earlier matching offerings
- **Off usual (SDs)** — (drop_early − dr_early_mean) ÷ pop_sd
- **Students past the usual range** — `(drop_early − dr_early_mean) − (Min SDs × pop_sd)`: only more drops than usual is flagged. A count of drops grows through the term, so a count below its usual is never listed
- **Students counted** — class-list first-day proxy: still registered plus all early and late drops
- **Drop rate** — early drops ÷ Students counted
- **Usual rate** — mean Drop rate across usable strictly earlier matching offerings
- **Rate change, points** — Drop rate minus Usual rate, in percentage points
- **Terms with a rate** — prior offerings with a usable rate behind Usual rate

---

### Late Drops

Courses with more late drops (DW/DG) than their historical count
average. Higher counts are a prompt to inspect course difficulty, pacing,
section context, and student support conditions. A count below its usual is
never listed, as for early drops.

The count-screen calculations are identical in structure to Early Drops. For
rate context, **Students counted** is reconstructed census enrollment (`registered + late
drops`), **Drop rate** is late drops ÷ Students counted, and **Usual rate** is the mean of
usable prior offering rates. **Rate change, points** is their percentage-point difference.
The early and late denominators differ because they describe different points
in the registration lifecycle.

---

## Common questions

**Why do I see courses with small enrollment differences flagged?**

A course with very low historical variance has a narrow noise band, so even a modest change can land outside it. **Min Impacted** is the backstop — the minimum number of students beyond the band — so raising it filters out small-scale signals regardless of variance; raising **Min SDs** widens the band itself.

**What's the difference between the Fuller than usual, Usually near full, and Near full now tags?**

**Fuller than usual** means fill is above its earlier pattern by the chosen SD threshold.
**Usually near full** means it reached the Chronic Fill Rate in enough earlier
matching terms, even if current fill is lower. Either signal admits a row to the
table. **Near full now** additionally labels a displayed row at or above the fill
ceiling in the selected term.

**How current is the registration data?**

The Term in the College page's scope bar gives the day the class list was pulled.

---

## Data sources

Source: cedar_registrations (class-list registrations) and cedar_sections (section capacity and status). The lists are built in `R/features/regstats.R`.

---

## Related analyses

- [Enrollment tab](enrollment-tab) — section-level enrollment across terms
- [Low Enrollment](low-enrollment) — sections at or near their threshold, and a schedule check for a term nobody has registered for
- [Dept Dashboard](dept-dashboard) — current-term snapshot including drop rate alerts by course
- [Course Dynamics](course-reports) — one-course view of enrollment history and drop patterns over time
