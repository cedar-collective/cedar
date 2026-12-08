---
title: Field Reliability Contract
parent: Developer Guide
nav_order: 20
---

# Field Reliability Contract

Which `academic_studies` fields may be used in a claim about a past term, the measurements behind the verdict, and the sanctioned replacements. The rule itself is summarized in `AGENTS.md`; this page is the evidence.


**This is a hard rule, in the same class as the campus and DFW policies.** It exists because MyReports' Academic Studies report returns *cumulative* figures as of the moment you pull, stamped onto every historical row it hands back. A row keyed `(student_id, term = 202180)` does not necessarily describe Fall 2021.

### The two tests

A field may be used in a claim about a past term only if it passes **both**:

1. **Pull independence.** Re-pulling the same `(student, term)` later returns the same value. If it drifts, the field records "now", not "then", and no pull cadence fixes that.
2. **Within-history variation.** Inside a *single* pull covering many terms, the value moves from term to term for the same student. A field frozen across a student's own history cannot be a timeline no matter how stable it is.

A field passing only (1) is stable but static. A field passing only (2) does not exist in practice. Both, or the field is off limits for temporal claims.

### Measured verdict

Test 1 compares a 2025-02/03 pull against the 2026-03 full historical re-pull on the same `(ID, term)`. Test 2 asks whether the value varies across a student's own terms *within* the 2026 re-pull alone (27,795 students with 5+ terms).

| Field (`academic_studies`) | Survives re-pull | Varies across terms | Verdict |
|---|---|---|---|
| `Semester Credits Attempted` | 100.00% | 97.96% | **safe** |
| `Semester Credits Earned` | 99.97% | 98.05% | **safe** |
| `Total Credits` | 99.92% | 98.54% | **safe** — per-term load, *not* a running total |
| `Semester GPA` | 99.98% | 98.16% | **safe** |
| `Student Classification` | 99.82% | 74.00%, never regresses (n=30,098) | **safe** on one footing: a term counts its own credits once its grades post ([I92](../../ISSUES.md#i92--a-terms-classification-counts-its-own-credits-once-its-grades-post-a-term-pulled-before-them-places-students-a-step-lower)), and `cedar_student_terms` reads every term at its start |
| `Student Level` | 100.00% | — | **safe** |
| `Academic Standing` | 100.00% | 7.40% | safe; genuinely rarely changes |
| `Major` / program | 80.6% raw, **99.2%** after normalising the `Pre-` prefix | — | **safe** with caveat |
| `Institution Credits Attempted` | ~92%* | **16.25%** | **BANNED for per-term claims** |
| `Institution Credits Earned` | ~92%* | **16.25%** | **BANNED for per-term claims** |
| `Overall Credits Attempted` | ~92%* | **16.15%** | **BANNED for per-term claims** |
| `Overall Credits Earned` | ~92%* | **16.14%** | **BANNED for per-term claims** |
| `Institution GPA` | — | **16.25%** | **BANNED for per-term claims** |

\* Read that column as unreliable good news: the cross-pull overlap skews toward students who had stopped accruing credits, so their totals could not drift. The within-re-pull figure is the sound measurement, and it is damning.

The canonical illustration, one student's entire history as returned by the **single** 2026 re-pull:

| term | sem att | sem earned | Total Credits | Institution Cr Earned | Overall Cr Earned | classification |
|---|---|---|---|---|---|---|
| 202180 | 16 | 16 | 16 | **129** | **139** | Freshman, 1st Yr, 2nd Sem |
| 202210 | 16 | 16 | 16 | **129** | **139** | Sophomore, 2nd Yr |
| 202280 | 18 | 18 | 18 | **129** | **139** | Junior, 3rd Yr |
| 202310 | 16 | 16 | 16 | **129** | **139** | Nursing, Lvl I |
| 202410 | 16 | 16 | 16 | **129** | **139** | Nursing, Lvl IV |
| 202460 | 15 | 15 | 15 | **129** | **139** | Nursing, Lvl V |

A freshman with 129 earned credits. The per-term columns are right; the cumulative columns are that student's 2026 totals printed six times.

**A term's `student_classification` counts its own credits once its grades post, in both reports** ([ISSUES I92](../../ISSUES.md#i92--a-terms-classification-counts-its-own-credits-once-its-grades-post-a-term-pulled-before-them-places-students-a-step-lower)). The registrar's system classifies on the hours a student has earned through the term, as far as its grades had posted at the pull, so a term pulled after its grades says where each student stood at its end, and a term pulled before them, or while it runs, where they stood at its start: a step lower. Every past term's academic-studies rows were pulled after their grades except Summer and Fall 2025's; the term in progress never is. `cedar_student_terms$student_classification` puts every term on one footing, where the student stood when it began: the end of their previous term at the same level, read from a report pulled after that term's grades. A first term at the level has none (`classification_source` says why), and the report's value stays beside it as `classification_as_pulled`. A class list pulled late shows the same thing further on. The class list prints each student's classification *as of the pull* on every row of the term: Fall 2025's retained list, pulled 2026-03-07, puts 535 of ENGL 1120's 1,543 registered student-terms (35%) one or two steps ahead of what academic studies recorded for Fall 2025, never behind (ISSUES.md I47). `classification_as_pulled` takes academic studies' value and flags the disagreement (`description_conflict`); read a term's classification off the table's `student_classification`, never off a report row.

### What this permits and forbids

**Permitted:** when a student took a course; when they changed program and to what; their classification, level, standing, per-term credit load and per-term GPA at any past term.

**Forbidden:** any "how far into their degree were they" claim sourced from the banned fields — credit bands on a timing axis, "credits at the time of the major change", "credits at first declaration", credit-band cohorts. Use one of the two sound replacements below.

### The two sound replacements

- **`cedar_student_terms`' credit columns** — built by `build_student_terms()` in the transform from class-list rows, so they inherit the per-term fields' reliability. `cumulative_attempted_unm_credits` and `cumulative_completed_unm_credits` are genuine running totals, and `timeline_valid` is set beside them over the whole data (the retired `cedar_student_term_credits` carried the same numbers on enrolled terms only). UNM-only, so a transfer student places earlier than their true standing; History graduates carry a median 58 UNM credits against 129.5 on the degree record, and the upper bands thin out badly (eligibility 101, 80, 33, 16, 4). Biology is healthy on the same axis (453, 407, 285, 209, 60). Never assume a population whose UNM record is complete arrived with no credit.
- **`build_gpa_timeline()`** in `R/branches/gpa-timeline.R` — a cumulative GPA that moves, rebuilt as a credit-weighted running mean over class-list grade points. `gpa_entering` is the matchable one: it excludes the term's own grades, which in a course-effect study *are* the outcome. Validated where the frozen field is right — `inst_gpa` is stamped at pull, so it should equal a student's true cumulative GPA at the **end** of their record and nowhere else; for students whose whole history is in-window the reconstruction lands within a median of **0.090** of it (85% within 0.25, r = 0.937). Not Banner's official GPA: UNM's repeat policy replaces the earlier grade of a repeated course, this counts both attempts.
### Descriptive vs matched — a pull-stamped field is not simply banned

The two tests decide whether a field may make a claim **about a past term**. They
do not make a frozen field worthless; they decide what job it can hold.

`inst_gpa` is the worked example. It may not be *matched* on: measured at the
pull, it postdates both the treatment and the outcome, so balancing on it partly
balances on the outcome and biases the effect toward zero. But it is a sound
*description* of where a student stands now, and on coverage it beats the
reconstruction badly — 166,859 students against 41,016 (25%), because the rebuilt
series loses left-truncated students, first graded terms, and any UNM coursework
predating the window.

So Course Dynamics shows both, in different places: `cum_gpa_entering` in the
balance table, `current_unm_gpa` in the group profile, with on-screen text saying
which is evidence of comparability and which is not. Measured gap between them:
median 0.142, worst at a student's first term (0.220; 44.8% differ by >0.25),
with the signed error growing +0.005 → +0.081 across a career as the frozen value
folds in later work.

**The rule:** a frozen field is barred from *temporal claims and from matching*.
It may still be displayed as a current-state description, provided the page says
so. Putting one in a balance table is the error; putting one in a profile beside
a clear label is not.

- **`student_classification`** — per-term: on `cedar_student_terms`, where the student stood when the term began, read from the end of the term before (a report row counts the term's own credits once its grades post, I92), monotone in 100% of 30,098 students with 3+ classified terms, and transfer-aware because Banner classifies on total earned hours. The honest answer to "where in the degree". Caveat: 33 distinct values; professional ladders (`Nursing, Lvl I–V`, `Law, 3rd Yr`, the `Graduate,` family) do not map onto Freshman/Sophomore/Junior/Senior and are dropped by a naive four-way mapping.

`relative_term` (terms enrolled) needs no credit data at all and stays populated to the tail, but measures time at UNM rather than degree progress, and normally requires an `opt$start_classification` filter against left truncation — unnecessary for a cohort *defined* as starting inside the window, e.g. `get_gen_ed_grad_cohort()`.

### A student who has stopped: the one read of a stamped total for a past term

Decided 2026-11-20, for "how far along were the students who left without a
degree" (`get_exit_credits()`, `R/cones/exit-credits.R`).

A pull-stamped total is wrong for a past term because the student kept
earning after it. A student whose last enrolled term is behind them did not:
the total stamped on that last term's record is the total they left with.
The UNM-only running total cannot stand in for it. It leaves out transfer and
test credit, and the typical bachelor's graduate shows well under 120 on it.

So, **for a student who has left, and only on their last term's row**,
`overall_credits_earned`, `overall_credits_attempted`, `inst_credits_earned`
(the part earned here: the rest came from elsewhere, and its courses are not in
the class list) and `inst_gpa` may be read as what the student left with. The conditions, all of them:

- **Left is observed, not assumed.** Two regular terms after the last term
  are settled with no enrollment, and the last term is at or before the
  degree edge. A last term past either is not judged.
- **The last term's row only.** Never an earlier term of the same student,
  and never any row of a student still enrolled.
- **The pull date is read.** A record pulled before the last term's grades
  posted (its last day of classes, `cedar_terms$end_date`, plus a week) does
  not hold the term's own credits; the class list's completed and attempted
  credits for that term are added and the row says so (`credits_basis`). A
  pull after the grades posted holds them, even when the next term has not
  begun: the rule once read the next term's start instead, and counted the
  term twice for spring leavers pulled in early summer ([ISSUES
  I108](../../ISSUES.md)). On real data every stamp fell before its term's
  end or two weeks and more after it.
- **The page says what it is**: the credits on record when the student
  stopped, not a per-term measurement.
- **Never matched on.** It bands and describes; it is not a covariate.

What this does not settle: the stamp is trusted to be the registrar's total
at the pull. It has not been checked against a second pull for departed
students (the measured verdict above notes that students who had stopped
accruing are the ones whose totals did not drift, which is the right
direction, and is not a test).

### A graduate's total on the degree record

Decided 2026-11-30, for "how many credits had bachelor's graduates earned
when they finished" (`get_degree_credits()`, `R/cones/degree-credits.R`).

The degree report carries "Cumulative Credits Earned"
(`cedar_degrees$cumulative_credits`). It is **stamped at the pull, not at the
award**: every row's `as_of_date` is the latest pull, and a student with two
bachelor's degrees in different terms carries one total on both rows. It
fails the "varies within a student's history" test like any other stamp.

It is still the total a graduate finished with, for the same reason a
departed student's stamp is what they left with: a graduate who earned no
more credit afterwards has a total that stopped at the degree. Measured on
the 2026-11 pull, over bachelor's degrees since Fall 2019:

- Graduates who never enrolled again, and graduates who enrolled only at
  another level afterwards, read alike (medians one credit apart): graduate
  coursework does not move the undergraduate total.
- The graduates who enrolled as undergraduates again afterwards (about 2%)
  read some 35 credits higher. Their stamp holds the later credit.
- About 1% of totals are under 120, which a degree that asks for 120 cannot
  be: those records are not whole.

So it may be read as credits at the degree, under these conditions, all of
them:

- **The student's latest bachelor's degree only**, one row a student. An
  earlier bachelor's row carries the later total.
- **No enrollment at the degree's level in a later term.** Such a graduate is
  left out and counted.
- **Totals under the degree's credits are kept and counted**, not dropped:
  removing only the low records would tilt every middle upward.
- **The page says what it is**: the registrar's total as of the latest pull.
- **Never matched on, and never placed on a student's timeline.**

The running timeline cannot stand in for it. It reads only the students whose
whole record is in the class lists, who are the faster finishers (by program
their medians run about 8 credits under the degree record's), and it reads
under 120 for 12 to 22% of the bachelor's graduates it can read.

Not settled: the same caution as above. The stamp is trusted to be the
registrar's total at the pull and has not been compared across two pulls.

**The page as a whole is due a reassessment.** It grew out of one audit and
states its verdicts more firmly than it documents how each was measured. The
open work is in `ROADMAP.md`: restate each field's verdict with the
measurement behind it, and re-measure on two current pulls.

### Small-cell guards are mandatory on any progress axis

Eligibility thins sharply toward the far end of every one of these axes. `pct_pop` will report one student over four eligible as "25%", visually identical to a 23% built on 101. Guard the **band** (minimum students who reached it) and the **cell** (minimum students in it) separately — they fail differently. `get_gen_ed_grad_profile()`'s `min_band_n` / `min_n` are the worked example.

### Where the sound replacement lives

`build_credit_timeline(student_terms, programs, opt)` in `R/branches/credit-timeline.R` is the single
sanctioned source for a per-term credit position. It returns `unm_credits_entering` /
`unm_credits_after` (the student-term table's running totals) and `total_credits_entering` / `total_credits_after` (plus a
transfer block recovered as `overall_credits_attempted - inst_credits_attempted`, a difference taken
at one instant and so immune to the freeze), with `timeline_valid` marking students whose UNM history
predates the data window. `attach_credit_position()` joins it onto any event table.

**The pair is read at one level** (`opt$student_level`, by default the institution's first level;
`credit_brought_from_elsewhere()` takes it as an argument). A student's academic-studies rows at
another level carry that level's own totals: a graduate pull's two totals are usually equal. Read
together, a student who went on to graduate study had their undergraduate pair outvoted and read as
bringing nothing: 12.6% of bachelor's graduates read more than 3 credits off, and graduates with 25
or more later graduate credits read a median of 0 against 21.5 ([ISSUES I125](../../ISSUES.md)).

**These are attempted credits.** A failed or withdrawn course counts, here and elsewhere. That is
the right figure for the attempted-credit ceiling and the wrong one to set against a degree's
credits or against classification, which the registrar sets on earned hours: on attempted credits
27% of Fall 2025's juniors read 90 or more, on earned credits 7%
([ISSUES I91](../../ISSUES.md)). `opt$earned = TRUE` adds the earned position on the same rows:
`unm_earned_entering` / `unm_earned_after` (credits earned here with any grade that earns credit,
C- to D- included, from `cumulative_completed_unm_credits`; [ISSUES I107](../../ISSUES.md)), `transfer_earned` (`overall_credits_earned -
inst_credits_earned`, recovered the same way), `transfer_earned_known` and `total_earned_entering` /
`total_earned_after`. The earned pair is as stable as the attempted one (measured 2026-11-26 over
81,179 students: one gap on every row for 90.9%, against 91.1%) and is present wherever the
attempted pair is. Read a position against a degree's credits or a classification on the earned
basis; read it against the 160-credit ceiling on the attempted one.

Validated against the shared data: the reconstruction moves across a student's terms **100%** of the
time (the frozen columns: 16%), and at a student's first term the frozen field overstates the
position by a median of **84 credits** (117 vs 6), converging to 9 by term 8.

### `timeline_valid` is not optional — filter on it

Fixing the freeze introduces a *different* exposure, and a consumer that takes the credit columns
without the flag trades one silent wrongness for another. The running total starts at zero on the
student's first term **in the data**, so anyone already enrolled when the window opens begins
mid-career reading zero. Measured on current data: **30.1%** of students are left-truncated, and
**100%** of them read 0 credits entering their first in-window term. The error only ever points one
way — truncated students shift *left* — so an unguarded map shows coursework happening earlier in a
career than it does, and the contamination worsens across the bands (32% of records in 0–30, **71%
in 150+**).

**The window is not the only gap.** A student who studied here before the class lists begin, was
away while they opened and came back first appears inside the window, and their running total
starts at zero too. `build_student_terms()` reads the registrar's UNM credit earned
(`inst_credits_earned`) on the student's undergraduate pulls, the largest, since totals only grow,
and marks the student unreadable when it is more than one term's load (18) above everything the
class lists hold at that level. This is a check that the class lists hold the whole record, not a
per-term claim: the stamped total is compared once with a whole-record total and never placed on a
term. It set aside 4.8% of the students the window rule read as whole; more than 18 credits were
missing for 27% of the readable students first seen in Spring 2020 and 2.1% of those first seen in
Fall 2025 ([ISSUES I126](../../ISSUES.md)).

Any surface placing students on a credit axis must drop `timeline_valid == FALSE` rows (failing
closed on NA) and **say how many it dropped**. `get_course_timing()` does this for all three credit
axes and reports the count as `timing_meta$n_truncated`, which the Pathways scope bar prints.

`student_classification` is the axis with no such requirement: it varies within a student's history
for **63.9%** of students with 3+ terms, so it is a genuine per-term field by the second reliability
test and needs no cohort restriction. It is the default x-axis in Pathways → Course Timing for that
reason. Prefer it unless the question is specifically about credit progress.

**A term counts its own credits once its grades post** ([ISSUES I92](../../ISSUES.md#i92--a-terms-classification-counts-its-own-credits-once-its-grades-post-a-term-pulled-before-them-places-students-a-step-lower)): a report row
pulled after the term's grades places each student where they stood at its end, one pulled before
them (Summer and Fall 2025's academic studies, the term in progress) at its start, a step lower.
`cedar_student_terms` reads every term at its start, from the end of the student's previous term
at the level, so its terms compare on one footing. A first term here has none: Pathways gives it a
column of its own, and every grouping shows it as First term here (`shown_classification()`).

**Every consumer has been migrated.** None of them falls back to the banned fields when
`student_terms` is absent — they return NA and say so, because a missing number is visible downstream
and a wrong one is not:

| Consumer | What it now reads |
|---|---|
| `detect_major_changes()` | position after `prev_term` (the decision point), via the timeline; `credits_position_valid` per event |
| `avg_credits_before_major()` | excludes events without a usable position and reports `n_excluded_position` per major |
| `get_declaration_context()` | position entering the declaration term |
| `get_course_timing()` | `inst_credit_band` / `overall_credit_band` / `unm_credit_band` all resolve through the timeline |
| Pathways movement cards | `credit_at_term()` helper in `R/modules/pathways.R` |

### Adding a field

Any new `academic_studies` field used in a temporal claim must be run through both tests and added to the table above before it ships. `tests/testthat/test-credit-timeline.R` (the CT01 fixtures) and `tests/testthat/test-declaration-context.R` holds the fixtures and the assertions.
