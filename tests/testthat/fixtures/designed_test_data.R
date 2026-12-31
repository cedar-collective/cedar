# =============================================================================
# CEDAR DESIGNED TEST FIXTURES
# =============================================================================
# Hand-crafted minimal test data for Cedar unit tests.
# Replaces cedar_*_test.qs binary fixtures with transparent, inspectable data.
#
# Design philosophy: every expected value is traceable to explicit rows here.
# No sampling, no random seeds — failures are diagnosable without running the
# full data pipeline.
#
# REGENERATE: not applicable — this file IS the source of truth.
# All expected values listed below match what Cedar functions compute on this data.
#
# =============================================================================
# EXPECTED VALUES (hard-coded in test files — update tests when changing this data)
# =============================================================================
#
# === MULTI-CAMPUS SCENARIOS (MC01-MC03, defined at the end of this file) ===
#
# The base fixtures below are campus-thin: cedar_sections has ABQ/EA/GA rows but
# cedar_registrations is 100% ABQ, so campus-grouping analytics tested against them
# passed without checking anything. MC01-MC03 exist to fix that.
#
#   MC01 — gen_ed_assoc_* extended onto EA. HIST 1110 on two campuses, same two
#          instructors, different students, opposite outcomes.
#          ABQ: Adams 202010 (A,B,C)  Baker 202080 (A,F,W)   -> course DFW 33.33%
#          EA : Adams 202010 (F,F,W)  Baker 202080 (F,W,F)   -> course DFW 100%
#          Existing gen-ed expectations are ABQ-scoped; look-ups by instructor
#          name must also filter on campus.
#
#   MC02 — cedar_registrations_mc (14 rows) + cedar_programs_mc (7 rows).
#          SPAN 101 gateway: ABQ=4 students (MC_A1..A4), GA=2 (MC_G1, MC_G2).
#          SPAN 101L is a CO-REQUISITE in the same term as SPAN 101 (MC_A1, MC_A2).
#          SPAN 201 is the genuine follow-on: 4 distinct students reach it
#            (MC_A1, MC_A2, MC_A4, MC_G1); MC_A1 takes it TWICE (F then A).
#          PHIL 105 is a cross-department follow-on: 1 student (MC_A3).
#          MC_G1 moves GA -> ABQ between terms.
#          cedar_programs_mc: one row per student at 202010, plus a second row
#            for MC_A1 at 202110 (inst_gpa 3.0 -> 3.9) for covariate-term tests.
#
#   DS01 — cedar_registrations_ds (31 rows) + cedar_programs_ds (16 rows).
#          STAT 145 and its sequel STAT 245, for Course Dynamics > Later
#          Course. Test edges (ds01_edges): settled 202280, graded 202260.
#          ABQ, three-term window: 15 in STAT 145; 2 right-censored (DS_R1,
#            DS_Q1), 2 passed STAT 245 first (DS_P1, DS_Q1; 1 removed net of
#            the censored), 1 alongside (DS_S1); 12 eligible, 9 took STAT 245
#            (75%); 4 passed, 4 DFW (1 late drop), 1 not graded (DS_E1, in
#            202280). Timing 5 / 3 / 1 by regular term after X.
#          GA: 1 in STAT 145 (DS_G1), who took STAT 245 at ABQ.
#
#   TP01 — cedar_sections_tp (16 rows) + cedar_registrations_tp (41 rows) +
#          cedar_topic_titles_tp (2 rows). FYEX 1110, a seminar number whose
#          sections each carry a topic, Fall 2020 to Spring 2022 on ABQ and
#          EA, for Course Dynamics > Topics. Edges (tp01_edges): settled and
#          graded through Fall 2021; Spring 2022 in progress. The per-topic
#          counts are worked out beside the rows below.
#
#   DF01 — cedar_registrations_df (1,111 rows). Four lower-division
#          course-campuses over Fall 2019-2022 (graded edge Fall 2022,
#          df01_edges) for Bird's Eye > DFW: one rising whose sections move
#          apart (MATH 1220 ABQ), one falling (ENGL 1110 ABQ, with an NR), one steady
#          on EA, one that swings (PSYC 1110 ABQ), plus rows outside the scope.
#          MATH 1220 ABQ's sections a, b and c are taught by Abbott, Baker
#          and Cole; no other lower-division DF01 section has an instructor
#          recorded. HIST 3110 ABQ (upper division) holds three instructors
#          whose gap closes fall by fall, one teaching two sections, beside a
#          section with no instructor. Pinned values beside the rows.
#
#   RC01 — cedar_registrations_rc (20 rows). Courses taken again: ten students
#     of MATH 1220, falls 2020-2022 (see the block at the end of the file)
#   RE01 — cedar_registrations_re (20 rows). Repeats among students who finished
#     and students who left: nine entrants (see the block at the end of the file)
#   WS01 — cedar_registrations_ws (150 rows). Who struggles in every course
#          (DFW Rates): the same 25 seats each fall, 2020-2022, two lower-
#          division ABQ courses each, so a student has another course to
#          read; Pell eligibility gathered in the low-GPA band, and ENGL
#          1110X's first-term students failing their other course more than
#          first-term students of the same high-school GPA. Its GPA timeline,
#          high-school GPAs and declarations are scenario tables
#          (ws_student_terms, ws_applicants, ws_programs); the values are
#          beside the rows.
#
#   CM01 — cedar_registrations_cm (56 rows). CHEM 1215 on ABQ, Fall 2020 and
#          Fall 2021 (settled edge Fall 2021), for the courses taken alongside
#          it by major. Two falls, min_n 2: Nursing (pre-major) 5 student-terms
#          (BIOL 2210 80%), Mechanical Engineering 4 (3 students; MATH 1512
#          75%), Undecided 3, Biology 2, Nursing 2, All other majors 2 (2
#          majors). The lab, CHEM 1215L, 4 of 18 (22.2%), is read once and
#          kept out of the lists. A course at EA and an early drop are not
#          counted. The full
#          table is beside the rows.
#
#   HP01 — cedar_programs_hp (21 rows). Named population groups resolving to
#          Banner codes: a group lists declared codes (population_groups.csv)
#          and reaches its pre-majors through programs.csv leads_to, never a
#          name (ISSUES I7, M56). Used by test-population-groups.R.
#          Radiologic Sciences: RADS declared (2) + FRAD pre-major (3) — FRAD
#            leads to RADS; a group listing RADS alone, with no leads_to, would
#            lose 3 of 5 students.
#          Nursing: NURS declared (2) + FNRS pre-major (4), FNRS leading to NURS.
#          Medical Laboratory Sciences: MEDL declared (2); Medical Laboratory
#            Science (singular): FMDL pre-major (2) — a DRIFTED name, reached
#            because FMDL leads to MEDL. The name plays no part.
#          Radiologic Science (singular): XRAD pre-major (2), in no file — the
#            next drift nobody has decided. It must NOT be captured, and
#            population_group_audit() reports it as a near miss.
#          Nursing: XNUR declared (1), a code Banner added under a group
#            program's name and population_groups.csv does not list. It must
#            NOT join the group, and the audit reports it.
#          Biology: BIOL declared (3) — a non-health control that must never
#            resolve into a health group.
#
#   HP02 — cedar_programs_hp2 (24 rows) + cedar_registrations_hp2 (27 rows) +
#          cedar_sections_hp2 (8 rows). A pre-nursing population of 12
#          (HP2-P01..P12, all with a Nursing record in the newest term, so all
#          ongoing with no ceiling) and six outsiders (HP2-N01..N06, no program
#          rows) in BIOL 1140, CHEM 1215 and NUTR 2110 on ABQ, 202010–202110.
#          Pulled 2021-03-01; grades posted through 202080; 202110 settled, so
#          edges: last_graded 202080, last_enrolled_complete 202110.
#          Entry: P01–P08 at 202010, P09–P12 at 202080.
#          Uptake BIOL 1140/ABQ: 11 of 12 take it (P10 is an early drop, never
#            a taker); P09 took it before entry; the other 10 in their entry
#            term (median and 75th pct 0). CHEM 1215: 4 takers, 1, 1, 2, 2 terms
#            after entry (median 1.5, p75 2). NUTR 2110: 1 taker (suppressed at
#            min_n 2).
#          DFW BIOL 1140/ABQ: population 5 of 13 attempts (38.46%); all
#            students 6 of 18 (33.33%). CHEM 1215: 0 of 2 vs 0 of 3.
#          Retakes after a 202010 DFW in BIOL 1140: P05 in the summer (202060),
#            P06 the next regular term (202080, the 2H section), P07 later in
#            the year (202110), P08 never; P11's 202080 DFW is too recent to
#            judge (its year ends 202180). Outsider N02 never retakes.
#          Offerings BIOL 1140/ABQ (3-year window, edge 202110, covered:
#            2 springs, 1 summer, 1 fall): Spring full term 2 of 2 (12 seats;
#            day-1 fill 12/12 then 2/12), Summer 1 of 1 (20 seats, 2/20), Fall
#            full term 1 of 1 (30 seats, 3/30), Fall 2H 1 of 1 (10 seats, 2/10).
#            CHEM 1215: Fall 1 of 1 (24 seats, 3/24), Spring 1 of 2 (24, 2/24).
#          Used by test-population-course-pressure.R.
#
#   RP01 — cedar_registrations_rp (13 rows) + cedar_degrees_rp (1 row). HIST 499:
#          "returned next term" = registered next fall/spring OR graduated.
#          pass 6 anchors, 4 returned; fail 1/1; early drop 1/1. Matches
#          get_retention_trend() ret_1 (202010 n=6 r=4; 202080 n=1 r=1).
#
#   MC03 — cedar_registrations_mcret (7 rows). COMM 101 anchor at 202110:
#          ABQ cohort n=2 (both return) -> ret_1 = 1.0
#          GA  cohort n=2 (MC_R3 returns AT ABQ, MC_R4 does not) -> ret_1 = 0.5
#          A campus-blind grouping reports a single 0.75 and hides both facts.
#
#   WL02 — cedar_registrations_wlterm (7 rows). PSYC 1110 across Fall 2020 and
#          Spring 2021: waiting is per term (ISSUES.md I16). Pinned: ABQ Fall
#          2020 waiting 2, ABQ Spring 2021 waiting 1, EA Spring 2021 waiting 1.
#   WL01 — cedar_registrations_wlmkt (13 rows). PSYC 1110, Fall 2020, a waitlist in
#          the pooled ABQ+EA projection market. 7 students carry a waitlist row;
#          2 are waiting in the market. The canonical per-campus rule alone
#          counts 4: it also keeps a student holding an EA seat and an early
#          drop already on the class list (ISSUES.md I27).
#
#   IS01 — cedar_sections_intersession (3 rows) + cedar_registrations_intersession
#          (7 rows). BIOL 1140, Fall 2020, with a December intersession section
#          at EA, pulled before it began. Projections leave intersession out:
#          class-list total 4, first day 4, seats 50. Read as a regular
#          session it makes the first day unknown, the seats 65 and the
#          class-list total 5 (ISSUES.md I28, I35).
#
#   RW01 — cedar_registrations_rw (18 rows) + cedar_programs_rw (9 rows). Fall 2020
#          students and their Spring 2021 registration, both pulled 2020-11-20.
#          Population 7 (an early drop and a new student are out); registered
#          2, one of them on another campus; 1 waitlisted only, 1 dropped only.
#          Six groups by unit, standing, late withdrawal and posted DFW grades.
#          Used by test-registration-snapshots.R.
#
#   ST01 — cedar_registrations_st (19 rows) + cedar_programs_st (13 rows) +
#          cedar_degrees_st (1 row). Eleven students ST_A..ST_K, every class
#          list row pulled 2021-02-15 so the settled edge is Spring 2021.
#          build_student_terms(): 17 student-terms, 14 enrolled, 1 declared
#          without a class list (ST_E 202080), 1 description conflict (ST_F),
#          1 degree awarded (ST_J). Each student guards one rule; see the
#          table in docs/developers/student-terms.md and test-student-terms.R.
#
#   ST02 — cedar_registrations_st02 (12 rows) + cedar_programs_st02 (5 rows).
#          Five students ST2_A..ST2_E, settled through Fall 2020: the
#          classification at the start of each term (ISSUES I92). 12
#          student-terms: 4 read from the previous term, 2 first terms (1 first-time, 1 transfer), 4 with
#          no earlier term on record, 2 whose previous term has no graded pull.
#
# === CEDAR_SECTIONS (85 total: 71 base + 14 XL rows merged in) ===
#
# Base sections (non-XL):
#   Active by dept:    HIST=15  MATH=10  ANTH=7  NURS=8  PSYC=5  BIOL=3  MGMT=4
#                      ENGL=8   POLS=1
#     (SVAR03=PSYC active, SVAR04=HIST T: active, SVAR05=ENGL active)
#   Active by term:    202010=17  202060=12  202080=15  202110=17  total=61
#   Active by campus:  ABQ=53  EA=7  GA=1
#   Active by delivery: ENH=32  ONL=22  MOPS=6  NA=1
#   Active by level:   lower=46  upper=12  grad=3
#   Active by part_term: 1=45  1H=4  2H=3  NF=8  NA=1
#   Active by term_type: spring=34  summer=12  fall=15
#   Cancelled (status=C): 8
#   Removed  (status=R): 1  (SVAR01)
#   Suspended (status=S): 1  (SVAR02)
#
# Variety rows (SVAR01-SVAR05):
#   SVAR01 — status="R", HIST 200 202080 (removed)
#   SVAR02 — status="S", MATH 300 202110 (suspended)
#   SVAR03 — delivery_method=NA, PSYC 2210 202010 (active)
#   SVAR04 — is_topics=TRUE ("T: Black Sports History"), HIST 395 202080 (active)
#   SVAR05 — part_term=NA, ENGL 2210 202110 (active)
#
# Active dept × term combos:
#   HIST×202010=4    HIST×202060=2    MATH×202010=3  NURS×202060=2
#   ANTH×202060=1
#
# filter_by_term (base sections, all statuses):
#   "202010-202060" = 34    "202010-202110" = 71
#   "spring" = 40  "summer" = 14  "fall" = 17
#
# XL rows (21 rows, built as cedar_sections_xl below then merged in):
#
# Five crosslist/split scenarios for test-crosslist-split.R:
#   XL01 — cross-dept, same level: HIST 480 (primary,12) + ANTH 480 (0)
#   XL02 — same-dept split-level:  HIST 484 (primary,8) + HIST 584 (3)
#   XL03 — split-level, grad primary: AMST 499 (0) + AMST 599 (primary,5)
#   XL04 — zero-enrl alpha tiebreak:  ANTH 490 (primary) + HIST 490 (both 0)
#   XL05 — three-way split-level: HIST 475 (primary,10) + AMST 475 (0) + HIST 575 (0)
#   XL06 — combined C-suffix: ANTH 2190C fall 202080 (3 CRNs, primary enrolled=16, total_enrl=47)
#   XL06-S — ANTH 2190C spring history for get_current_enrl_vs_avg (issue #32):
#           internal-crosslist pairs in 201910 (total 52), 202010 (50), 202110 (47)
#           → prior-spring avg 51 vs current 47. 201910 exists ONLY for these rows.
#   XL06-EA — ANTH 2190C at EA in 201910 (single row, enrolled 20, no crosslist):
#           proves campuses are never merged (ABQ avg stays 51, not (72+50)/2).
#   EC-04 — Pattern A non-crosslisted C: BIOL 2110C (4 CRNs, enrolled=22/22/23/22, total_enrl=89)
#   EC-05 — Pattern B non-crosslisted C: BIOL 304C  (4 CRNs, enrolled=25/22/22/20, total_enrl=same)
#   EC-06 — Pattern C internal crosslist C: BIOL 300C (2 groups × 3 CRNs; group 6G sum=92, group 62 sum=138)
#   EC-07 — internal crosslist, NOT combined: BIOL 2305 (1 group × 3 CRNs; enrolled=24/24/23,
#           total_enrl=71 on every row — correct course total counts the group once, not 3×71)
# XL crosslist_primary=TRUE: 10 (incl. non-crosslisted XL06-EA)  |  is_split=TRUE: 7  |  crosslist_external=TRUE: 6
# is_combined=TRUE: 24 (XL06=3, XL06-S=6, XL06-EA=1, EC-04=4, EC-05=4, EC-06=6); internal non-combined: EC-07=3
# Tests filter with filter(!is.na(crosslist_group)) to get this subset.
#
# === CEDAR_STUDENTS ===
#
# EC-08 — cedar_registrations_reused_crn: 5 extract rows, 4 distinct attempts.
#   CRN 91001 is reused in 202010, 202080, and 202110. EC08-A takes HIST 1110
#   twice (A then F); the F row is duplicated within 202080. EC08-B also takes
#   that fall section and earns A. EC08-A later withdraws from HIST 1120 under
#   the recycled CRN. HIST 1110: 3 attempts, 1 DFW (33.33%); HIST 1120: 1/1 DFW.
#   Kept separate from the base counts below so this extract-duplicate scenario
#   can be reused by outcome consumers without changing unrelated cohorts.
#
# EC-09 — cedar_registrations_audits: 15 rows, 5 academic outcomes, 4 DFW (80%).
#   AUD across every registered/drop status, including a padded late-drop AUD,
#   is excluded. Blank/NA late drops and a late drop with A remain DFW.
#   Early-drop F and registered blank have no academic outcome.
#   class_lists_audits is the same scenario in the raw transform input schema.
#
# Enrolled (sections.enrolled sum) per term:
#   202010=406  202060=217  202080=308  202110=328
# Student rows per term (RE + drops + waitlist):
#   202010=440  202060=219  202080=350  202110=330  (+19 in 202010, +9 in 202080: named
#   pipeline rows; +28 in 202080: NURS 2010 waitlist scenario, code WL)
# Student rows by dept:
#   HIST=279  MATH=280  ANTH=219  (+28 named pipeline enrollment rows; NURS waitlist rows extra)
# Student rows by course (PSYC 1110 all terms): 91
# HIST dept × 202010: sections=4, enrolled=76
# HIST 1110 registered (RE) per term: 21+15+22+19=77 across all terms
#
# === CEDAR_STUDENTS waitlist design (NURS 2010 202080, test-waitlist.R) ===
#
# Real waitlist demand on a full section (S80010, enrolled 24, ABQ, college NURS):
#   28 students waitlisted (registration_status_code WL → "Wait Listed").
# inspect_waitlist() course overview for NURS 2010 →
#   college=NURS  count=28  n_sections=1  avg_size=24  sections_needed=ceiling(28/24)=2
# (The already-registered exclusion in get_unique_waitlisted() is covered by that
#  function's direct unit tests, since inspect_waitlist() pre-filters to WL rows.)
#
# === CEDAR_SECTIONS regstats design ===
#
# ANTH 2175 (spring only): 202010 registered=62, 202110 registered=21.
# Its earlier term has no prior history, so later enrollment must not qualify
# 202010 as a bump. EC-11 below supplies genuine earlier comparison terms.
# EC-11 (separate cedar_registrations_regstats / cedar_sections_regstats tables):
#   SOCI 100 ABQ/full-term fall 202080: prior census mean=54, population SD=10;
#     early drops mean=4/SD=2, late drops mean=6/SD=2; prior fill mean=.54/SD=.10.
#     n_hist_terms=2; one prior term at/above .60 fill. With Min SDs=1, census
#     Outside SD=36 and each drop screen's Outside SD=12.
#     Early-drop rate=18/118 with prior mean(2/46, 6/70); late-drop rate=20/100
#     with prior mean(4/44, 8/64). Rates explain the count flags but do not select them.
#   EA's census baseline=7.5; ABQ/1H baseline=15; neither enters ABQ/full-term.
#   SOCI 101: prior census mean=70/SD=10, target=10, Outside SD=50 for a dip.
#   SOCI 102/103/104: flat / single / no prior history => no SD flags.
#   Target 202080 unscored groups: enrollment=3, early=6, late=6, fill=3.
# EC-11b (separate course_history tables, 22 sections):
#   SOCI 100 ABQ Fall: offered 3/3 source-covered terms, median 200 seats;
#     one of three fully matched terms has a near-full session. The 202080
#     full-term census is 100/100, half-term 30/100; EA is separately 60/100.
#   SOCI 104 appears in one of three observed falls; no summer source exists.
#   EA 201880 has only five census students and is suppressed; ABQ Spring 2020
#     is implausible at 180%. SOCI 102's target is cancelled, 103 lacks capacity,
#     104 lacks a class-list match, and 101 has a second unmatched section.
# EC-11c (separate pending_session tables, 2 sections, 40 class-list rows):
#   SOCI 100 ABQ 202180, full-term first day 8 of 10 registered; a 2H section of
#   30 begins after the pull. Course first day NA, basis "sessions_pending",
#   started-session count 8; by session, full-term 8 complete, 2H pending.
#   Regstats counts the full term at census (census 2021-02-05) and 2H so far
#   (its census 2022-03-22 is after the 2022-01-15 pull).
#
# EC-12 (separate cedar_registrations_roadblocks table):
#   ECON 100 ABQ first eligible outcomes: population 5 pass / 5 DFW,
#   next-term stop-outs 1/5 pass, 4/5 DFW; baseline 5 pass / 5 DFW,
#   stop-outs 2/5 in each group. Excess gap=.6; impact=3; pop DFW rate=.5.
#   Four later outcomes cannot change first-outcome group membership.
#   P02 has two agreeing first-term outcomes; P11 has conflicting first-term
#   outcomes and is excluded, even though its later term is unambiguous.
#   P06 also passes at GA: a separate campus comparison. One missing ID is
#   excluded. P12 is beyond the grade edge; P13 lacks complete follow-up.
#   Optional degree correction: P10 graduates in 202010, lowering population
#   DFW stop-out from 4/5 to 3/5 without changing its denominator or DFW context.
#
# EC-13 (separate cedar_programs_many_programs table):
#   One department (LCLX) owning 13 distinct undergraduate programs at 202110,
#   one student each, more than get_headcount()'s 12-program rollup threshold.
#   A department report must still break headcount down by program: 13 series.
#
# EC-14 (separate academic_studies_program_units table, raw transform input schema):
#   Every program's unit comes from programs.csv alone (ADR-002 Stage 3).
#   EC14-A: Doctor of Pharmacy major FPMD -> PHRM, Forensic Anthropology minor
#   FOAN -> ANTH. EC14-B: History major HIST -> HIST, with a Public Policy
#   concentration -> HIST (its primary major's unit, not a major's of the same
#   name); Art minor ART, only a proposed row -> no unit (NA), never "ART".
#   EC14-C: Art major ART, still proposed -> no unit. Colleges (Stage 3b): a
#   student's college is their primary major's -- EC14-A Pharmacy, EC14-B Arts
#   & Sciences on every row, minors included -- and EC14-C, whose major is
#   undecided, takes Banner's Translated College (Fine Arts), labelled "banner".
#   Concentrations are not majors (ISSUES.md I21): EC14-A, a pre-major, also
#   holds a "Pre-Law" concentration, which is not a pre-major and keeps its
#   name; EC14-C's "History" concentration gets no program code from its name,
#   so it is never the History major.
#
# EC-16 (separate cedar_programs_shared_name table):
#   Two departments each own a major named "Engineering" at 202110: ENG (three
#   students) and the branch unit ASPE (two). A department is the rows whose
#   own dept_code it is: ASPE has 2 majors, ENG 3. Matching by program name
#   gave ASPE all 5 (ISSUES I15). EC16-E1 also holds an ENG minor named
#   "Engineering": Headcount offers it under ENG only (ISSUES M55).
#
# RN01 (separate cedar_sections_rn / cedar_registrations_rn tables, read with
#   institution/demo/course_code_history.csv): course codes that succeed one another,
#   for the course dimension (ADR-001 step 4). Eleven codes, seven courses.
#   SOC 371 (Spring 2020, section RN01A) is SOCI 371 on its class list and on
#     the Fall 2020 schedule: the subject rename, confirmed. SOCI 371's history
#     starts Spring 2020, not Fall 2020 (I45 in miniature).
#   SOC 250 -> SOCI 250 (the subject rename) -> SOCI 2315 (a confirmed
#     renumbering, Spring 2021): a two-step chain. Three codes, one course,
#     "Social Problems", Spring 2020 to Spring 2021.
#   HIST 320 (Spring and Fall 2020) -> HIST 3201 (Spring 2021), confirmed.
#   PHIL 150 (Spring 2020) and PHIL 1115 (Fall 2020), "Introduction to Logic":
#     a PROPOSED row, so two courses until someone confirms it; the screen's
#     title_match candidate.
#   SOCI 2120 is on a class list and never on the schedule (in_sections FALSE).
#   LING 2110 is offered twice under one code: the control.
#
# RN02 (separate cedar_registrations_rn02 rows, read with RN01's tables and the
#   demo course_code_history.csv): a waitlist while both codes are live, as UNM's
#   class lists carry CCS beside CCST. Spring 2020, section RN01A (SOC 371 on
#   the schedule): RN02-W1 waits under SOC 371, RN02-W2 under SOCI 371, and
#   RN02-W3 waits under SOC 371 while registered under SOCI 371. By course
#   (SOCI 371) the true demand is W1 and W2: 2 students, one row; W3 holds a
#   seat. By code it reads SOC 371 = 2 (W1, W3) and SOCI 371 = 1 (W2).
#
# EC-15 (separate cedar_sections_xl_switch / cedar_registrations_xl_switch tables):
#   MATH 3750 + CS 3750 share one Spring 2021 ABQ section; MATH 3750 also has
#   its own. Two students switch from CS to MATH inside the shared section.
#   From MATH 3750: all listings 11 current / 12 census; MATH 7 / 7, CS 4 / 5.
#   Three students are listed under both codes (two moved, one dropped both).
#   From CS 3750: 9 current / 10 census. Data-order dedup gave MATH 9 current.
#   Status dates give first-day enrollment 12 (MATH 3750) and 10 (CS 3750).
#
# === CEDAR_STUDENTS grade design (HIST 1110 202010, test-grades.R) ===
#
# 3×A + 8×B + 6×C + 2×D + 2×F (RE, enrolled)  = 17 passed, 4 failed-RE
# 9×W (DW, dropped)                              = 9 late_dropped
# early_dropped = 0  (no DR students)
# dfw_pct = 13/30 × 100 = 43.33
#
# === CEDAR_PROGRAMS ===
#
# HIST dept headcount 202010:  64 students (25 pre-major + 39 declared)
# MATH dept headcount 202010:   5 students
# ANTH dept headcount 202010:  12 students (10 majors + 2 Arch concentration)
# History major distinct students (all terms): 73
#   (66 original + 3 SWOUT + 2 ENGL-HIST + 2 PREDECL)
# Psychology minor rows (all terms): 10
# Archaeology concentration rows (all terms): 4
# Population trend HIST 202010:
#   Pre-Major  = 25  (21 Continuing, 2 Transfer, 1 Readmit, 1 Other)
#   Declared   = 39  (38 Continuing, 1 Readmit)
# Population trend HIST total declared (all terms): 39+8+10+9 = 66  (original cohorts only)
#
# Major change events (non-HIST changers): 4  (CHANGER_A, CHANGER_B, MGMT_CHG1, MGMT_CHG2)
#
# HIST population outcome/pathway matrix:
#   ongoing    + direct     : STU-HD-SP2-001..009
#   ongoing    + switched_in: STU-ENGL-HIST-001/002  (came from ENGL)
#   ongoing    + pre_major  : STU-HIST-PREDECL-001
#   graduated  + direct     : STU-HD-SP1-001..004
#   graduated  + pre_major  : STU-HIST-PREDECL-002   (DEG011)
#   switched_out + direct   : STU-HIST-SWOUT-001/002 (→POLS), STU-HIST-SWOUT-003 (→BIOL)
#   stopped_out + direct    : STU-HD-SP1-005..039    (implicit: 202010 only, no degree, no other major)
#   never_declared          : STU-HP-FA1-001..008, STU-HP-SU1-001
#
# EC-38 (ISSUES I38, I53): a pre-major named unlike its major. FFDA ("FDMA")
#   leads to FDMA ("Film and Digital Arts"); 4 program rows, dept FDMA.
#   STU-FDMA-PRE-001 declares the major (pre_major entry, not a major change);
#   STU-FDMA-PRE-002 never does (left_undeclared).
#
# Major-changes cone (HIST focal):
#   HIST → POLS: 2 students (STU-HIST-SWOUT-001/002) — testable pair at min_n=2
#   HIST → BIOL: 1 student  (STU-HIST-SWOUT-003)
#   ENGL → HIST: 2 students (STU-ENGL-HIST-001/002) — testable pair at min_n=2
#
# graduation_status values: "Awarded" (formerly Conferred), "Pending" (formerly Applied)
#   These match production cedar_degrees schema. DEG001-007 = Awarded, DEG008-011 = Pending/Awarded.

suppressPackageStartupMessages({
  library(tibble)
  library(dplyr)
})

# =============================================================================
# NAMED IDs — referenced in test files
# =============================================================================
# (These must match the constants in test-major-changes.R and
#  test-headcount-comprehensive.R after updating those files.)

# =============================================================================
# CEDAR_SECTIONS
# =============================================================================

cedar_sections <- tribble(
  ~section_id,       ~term,  ~crn,    ~subject, ~course_number, ~subject_course, ~section,
  ~course_title,               ~part_term, ~campus, ~college, ~department,
  ~instructor_id, ~instructor_name,
  ~enrolled, ~total_enrl, ~capacity, ~available,
  ~status, ~delivery_method, ~level,   ~term_type,
  ~waitlist_count, ~waitlist_capacity,
  ~crosslist_primary, ~is_split,
  ~credits_min, ~credits_max,
  ~start_date,    ~end_date,

  # --- 202010 (Spring 2020) — 16 active ---
  "S10001", 202010L, "10001", "HIST", "1110", "HIST 1110", "001",
  "History of the Western World",          "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  21L, 21L, 25L, 4L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10002", 202010L, "10002", "HIST", "327", "HIST 327", "001",
  "Modern European History",               "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  28L, 28L, 28L, 0L,
  "A", "ENH", "upper", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10003", 202010L, "10003", "HIST", "490", "HIST 490", "001",
  "Senior Seminar in History",             "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  15L, 15L, 20L, 5L,
  "A", "ONL", "upper", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10004", 202010L, "10004", "HIST", "601", "HIST 601", "001",
  "Graduate Colloquium in History",        "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  12L, 12L, 15L, 3L,
  "A", "ENH", "grad", "spring",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10005", 202010L, "10005", "MATH", "1215Z","MATH 1215Z","001",
  "College Algebra with Lab",              "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  35L, 35L, 35L, 0L,
  "A", "ENH", "lower", "spring",
  3L, 5L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10006", 202010L, "10006", "MATH", "1430", "MATH 1430", "001",
  "Calculus I",                            "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  28L, 28L, 35L, 7L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10007", 202010L, "10007", "MATH", "1430", "MATH 1430", "002",
  "Calculus I",                            "1",  "EA",  "STEM", "MATH",
  "INS002", "Chen, David",
  22L, 22L, 35L, 13L,
  "A", "ONL", "lower", "spring",
  0L, 5L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10008", 202010L, "10008", "ANTH", "2175", "ANTH 2175", "001",
  "World Cultures",                        "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  62L, 62L, 70L, 8L,
  "A", "ENH", "lower", "spring",
  0L, 10L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10009", 202010L, "10009", "ANTH", "1140", "ANTH 1140", "001",
  "Introduction to Anthropology",          "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  30L, 30L, 35L, 5L,
  "A", "ONL", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10010", 202010L, "10010", "PSYC", "1110", "PSYC 1110", "001",
  "Introduction to Psychology",            "1",  "ABQ", "SOSC", "PSYC",
  "INS004", "Thompson, James",
  25L, 25L, 30L, 5L,
  "A", "ONL", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10011", 202010L, "10011", "BIOL", "1140", "BIOL 1140", "001",
  "Biology for Non-Majors",                "1",  "ABQ", "STEM", "BIOL",
  "INS005", "Rodriguez, Maria",
  24L, 24L, 30L, 6L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10012", 202010L, "10012", "NURS", "2010", "NURS 2010", "001",
  "Foundations of Nursing",                "NF", "ABQ", "NURS", "NURS",
  "INS006", "Johnson, Lisa",
  22L, 22L, 25L, 3L,
  "A", "MOPS", "lower", "spring",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10013", 202010L, "10013", "NURS", "3020", "NURS 3020", "001",
  "Adult Health Nursing I",                "NF", "ABQ", "NURS", "NURS",
  "INS006", "Johnson, Lisa",
  20L, 20L, 24L, 4L,
  "A", "MOPS", "upper", "spring",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10014", 202010L, "10014", "MGMT", "2010", "MGMT 2010", "001",
  "Principles of Management",              "1",  "ABQ", "BUS",  "MGMT",
  "INS007", "Davis, Robert",
  20L, 20L, 25L, 5L,
  "A", "ONL", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10015", 202010L, "10015", "ENGL", "1110", "ENGL 1110", "001",
  "Composition I",                         "1H", "ABQ", "ARTS", "ENGL",
  "INS008", "Martinez, Anna",
  22L, 22L, 24L, 2L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-03-13"),

  "S10016", 202010L, "10016", "ENGL", "1110", "ENGL 1110", "002",
  "Composition I",                         "2H", "EA",  "ARTS", "ENGL",
  "INS008", "Martinez, Anna",
  20L, 20L, 24L, 4L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-03-16"), as.Date("2020-05-08"),

  # --- Cancelled 202010 (2) ---
  "S10C01", 202010L, "10901", "HIST", "395",  "HIST 395",  "001",
  "Topics in History",                     "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  0L, 0L, 20L, 20L,
  "C", "ENH", "upper", "spring",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  "S10C02", 202010L, "10902", "MATH", "2530", "MATH 2530", "001",
  "Introduction to Linear Algebra",        "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  0L, 0L, 30L, 30L,
  "C", "ENH", "lower", "spring",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  # --- 202060 (Summer 2020) — 12 active ---
  "S60001", 202060L, "60001", "HIST", "1110", "HIST 1110", "050",
  "History of the Western World",          "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  15L, 15L, 20L, 5L,
  "A", "ONL", "lower", "summer",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60002", 202060L, "60002", "HIST", "327",  "HIST 327",  "050",
  "Modern European History",               "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  18L, 18L, 25L, 7L,
  "A", "ONL", "upper", "summer",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60003", 202060L, "60003", "MATH", "1215Z","MATH 1215Z","050",
  "College Algebra with Lab",              "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  28L, 28L, 35L, 7L,
  "A", "ENH", "lower", "summer",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60004", 202060L, "60004", "MATH", "1430", "MATH 1430", "050",
  "Calculus I",                            "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  20L, 20L, 35L, 15L,
  "A", "ONL", "lower", "summer",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60005", 202060L, "60005", "ANTH", "1140", "ANTH 1140", "050",
  "Introduction to Anthropology",          "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  18L, 18L, 25L, 7L,
  "A", "ONL", "lower", "summer",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60006", 202060L, "60006", "PSYC", "1110", "PSYC 1110", "050",
  "Introduction to Psychology",            "1",  "ABQ", "SOSC", "PSYC",
  "INS004", "Thompson, James",
  20L, 20L, 25L, 5L,
  "A", "ONL", "lower", "summer",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60007", 202060L, "60007", "BIOL", "1140", "BIOL 1140", "050",
  "Biology for Non-Majors",                "1",  "ABQ", "STEM", "BIOL",
  "INS005", "Rodriguez, Maria",
  16L, 16L, 25L, 9L,
  "A", "ONL", "lower", "summer",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60008", 202060L, "60008", "NURS", "2010", "NURS 2010", "050",
  "Foundations of Nursing",                "NF", "ABQ", "NURS", "NURS",
  "INS006", "Johnson, Lisa",
  18L, 18L, 20L, 2L,
  "A", "MOPS", "lower", "summer",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60009", 202060L, "60009", "NURS", "3020", "NURS 3020", "050",
  "Adult Health Nursing I",                "NF", "ABQ", "NURS", "NURS",
  "INS006", "Johnson, Lisa",
  16L, 16L, 20L, 4L,
  "A", "MOPS", "upper", "summer",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60010", 202060L, "60010", "MGMT", "2010", "MGMT 2010", "050",
  "Principles of Management",              "1",  "ABQ", "BUS",  "MGMT",
  "INS007", "Davis, Robert",
  14L, 14L, 20L, 6L,
  "A", "ONL", "lower", "summer",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60011", 202060L, "60011", "ENGL", "1110", "ENGL 1110", "050",
  "Composition I",                         "1H", "EA",  "ARTS", "ENGL",
  "INS008", "Martinez, Anna",
  16L, 16L, 20L, 4L,
  "A", "ENH", "lower", "summer",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60012", 202060L, "60012", "POLS", "1110", "POLS 1110", "050",
  "Introduction to Political Science",     "1",  "GA",  "SOSC", "POLS",
  "INS009", "Wilson, Brian",
  18L, 18L, 25L, 7L,
  "A", "ONL", "lower", "summer",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  # --- Cancelled 202060 (2) ---
  "S60C01", 202060L, "60901", "ANTH", "3500", "ANTH 3500", "050",
  "Archaeological Field Methods",          "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  0L, 0L, 20L, 20L,
  "C", "ENH", "upper", "summer",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  "S60C02", 202060L, "60902", "CHEM", "1215", "CHEM 1215", "050",
  "General Chemistry I",                   "1",  "EA",  "STEM", "CHEM",
  "INS005", "Rodriguez, Maria",
  0L, 0L, 24L, 24L,
  "C", "ENH", "lower", "summer",
  0L, 0L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-06-01"), as.Date("2020-07-31"),

  # --- 202080 (Fall 2020) — 14 active ---
  "S80001", 202080L, "80001", "HIST", "1110", "HIST 1110", "080",
  "History of the Western World",          "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  22L, 22L, 25L, 3L,
  "A", "ENH", "lower", "fall",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80002", 202080L, "80002", "HIST", "327",  "HIST 327",  "080",
  "Modern European History",               "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  20L, 20L, 28L, 8L,
  "A", "ENH", "upper", "fall",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80003", 202080L, "80003", "HIST", "490",  "HIST 490",  "080",
  "Senior Seminar in History",             "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  12L, 12L, 20L, 8L,
  "A", "ONL", "upper", "fall",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80004", 202080L, "80004", "HIST", "601",  "HIST 601",  "080",
  "Graduate Colloquium in History",        "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  10L, 10L, 15L, 5L,
  "A", "ENH", "grad", "fall",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80005", 202080L, "80005", "MATH", "1215Z","MATH 1215Z","080",
  "College Algebra with Lab",              "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  30L, 30L, 35L, 5L,
  "A", "ENH", "lower", "fall",
  0L, 5L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80006", 202080L, "80006", "MATH", "1430", "MATH 1430", "080",
  "Calculus I",                            "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  30L, 30L, 35L, 5L,
  "A", "ENH", "lower", "fall",
  0L, 5L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80007", 202080L, "80007", "ANTH", "2175", "ANTH 2175", "080",
  "World Cultures",                        "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  35L, 35L, 70L, 35L,
  "A", "ENH", "lower", "fall",
  0L, 10L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80008", 202080L, "80008", "ANTH", "1140", "ANTH 1140", "080",
  "Introduction to Anthropology",          "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  25L, 25L, 35L, 10L,
  "A", "ONL", "lower", "fall",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80009", 202080L, "80009", "PSYC", "1110", "PSYC 1110", "080",
  "Introduction to Psychology",            "1",  "ABQ", "SOSC", "PSYC",
  "INS004", "Thompson, James",
  22L, 22L, 30L, 8L,
  "A", "ONL", "lower", "fall",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80010", 202080L, "80010", "NURS", "2010", "NURS 2010", "080",
  "Foundations of Nursing",                "NF", "ABQ", "NURS", "NURS",
  "INS006", "Johnson, Lisa",
  24L, 24L, 25L, 1L,
  "A", "ENH", "lower", "fall",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80011", 202080L, "80011", "NURS", "3020", "NURS 3020", "080",
  "Adult Health Nursing I",                "NF", "ABQ", "NURS", "NURS",
  "INS006", "Johnson, Lisa",
  20L, 20L, 24L, 4L,
  "A", "ENH", "upper", "fall",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80012", 202080L, "80012", "MGMT", "2010", "MGMT 2010", "080",
  "Principles of Management",              "1",  "EA",  "BUS",  "MGMT",
  "INS007", "Davis, Robert",
  18L, 18L, 25L, 7L,
  "A", "ONL", "lower", "fall",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80013", 202080L, "80013", "ENGL", "1110", "ENGL 1110", "080",
  "Composition I",                         "1H", "ABQ", "ARTS", "ENGL",
  "INS008", "Martinez, Anna",
  21L, 21L, 24L, 3L,
  "A", "ENH", "lower", "fall",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-10-09"),

  "S80014", 202080L, "80014", "ENGL", "1110", "ENGL 1110", "081",
  "Composition I",                         "2H", "ABQ", "ARTS", "ENGL",
  "INS008", "Martinez, Anna",
  19L, 19L, 24L, 5L,
  "A", "ENH", "lower", "fall",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-10-12"), as.Date("2020-12-11"),

  # --- Cancelled 202080 (2) ---
  "S80C01", 202080L, "80901", "ANTH", "3500", "ANTH 3500", "080",
  "Archaeological Field Methods",          "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  0L, 0L, 20L, 20L,
  "C", "ENH", "upper", "fall",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  "S80C02", 202080L, "80902", "PSYC", "3200", "PSYC 3200", "080",
  "Abnormal Psychology",                   "1",  "ABQ", "SOSC", "PSYC",
  "INS004", "Thompson, James",
  0L, 0L, 25L, 25L,
  "C", "ONL", "upper", "fall",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  # --- 202110 (Spring 2021) — 16 active ---
  "S11001", 202110L, "11001", "HIST", "1110", "HIST 1110", "110",
  "History of the Western World",          "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  19L, 19L, 25L, 6L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11002", 202110L, "11002", "HIST", "327",  "HIST 327",  "110",
  "Modern European History",               "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  22L, 22L, 28L, 6L,
  "A", "ENH", "upper", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11003", 202110L, "11003", "HIST", "490",  "HIST 490",  "110",
  "Senior Seminar in History",             "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  14L, 14L, 20L, 6L,
  "A", "ONL", "upper", "spring",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11004", 202110L, "11004", "HIST", "601",  "HIST 601",  "110",
  "Graduate Colloquium in History",        "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  8L, 8L, 15L, 7L,
  "A", "ENH", "grad", "spring",
  0L, 3L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11005", 202110L, "11005", "MATH", "1215Z","MATH 1215Z","110",
  "College Algebra with Lab",              "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  32L, 32L, 35L, 3L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11006", 202110L, "11006", "MATH", "1430", "MATH 1430", "110",
  "Calculus I",                            "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  26L, 26L, 35L, 9L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11007", 202110L, "11007", "MATH", "1430", "MATH 1430", "111",
  "Calculus I",                            "1",  "EA",  "STEM", "MATH",
  "INS002", "Chen, David",
  20L, 20L, 35L, 15L,
  "A", "ONL", "lower", "spring",
  0L, 5L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11008", 202110L, "11008", "ANTH", "2175", "ANTH 2175", "110",
  "World Cultures",                        "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  21L, 21L, 70L, 49L,
  "A", "ENH", "lower", "spring",
  0L, 10L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11009", 202110L, "11009", "ANTH", "1140", "ANTH 1140", "110",
  "Introduction to Anthropology",          "1",  "ABQ", "SOSC", "ANTH",
  "INS003", "Williams, Patricia",
  28L, 28L, 35L, 7L,
  "A", "ONL", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11010", 202110L, "11010", "PSYC", "1110", "PSYC 1110", "110",
  "Introduction to Psychology",            "1",  "ABQ", "SOSC", "PSYC",
  "INS004", "Thompson, James",
  24L, 24L, 30L, 6L,
  "A", "ONL", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11011", 202110L, "11011", "BIOL", "1140", "BIOL 1140", "110",
  "Biology for Non-Majors",                "1",  "ABQ", "STEM", "BIOL",
  "INS005", "Rodriguez, Maria",
  22L, 22L, 30L, 8L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11012", 202110L, "11012", "NURS", "2010", "NURS 2010", "110",
  "Foundations of Nursing",                "NF", "ABQ", "NURS", "NURS",
  "INS006", "Johnson, Lisa",
  20L, 20L, 25L, 5L,
  "A", "MOPS", "lower", "spring",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11013", 202110L, "11013", "NURS", "3020", "NURS 3020", "110",
  "Adult Health Nursing I",                "NF", "ABQ", "NURS", "NURS",
  "INS006", "Johnson, Lisa",
  18L, 18L, 24L, 6L,
  "A", "MOPS", "upper", "spring",
  0L, 3L, FALSE, FALSE, 4.0, 4.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11014", 202110L, "11014", "MGMT", "2010", "MGMT 2010", "110",
  "Principles of Management",              "1",  "EA",  "BUS",  "MGMT",
  "INS007", "Davis, Robert",
  16L, 16L, 25L, 9L,
  "A", "ONL", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11015", 202110L, "11015", "ENGL", "1110", "ENGL 1110", "110",
  "Composition I",                         "1H", "ABQ", "ARTS", "ENGL",
  "INS008", "Martinez, Anna",
  20L, 20L, 24L, 4L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-03-19"),

  "S11016", 202110L, "11016", "ENGL", "1110", "ENGL 1110", "111",
  "Composition I",                         "2H", "EA",  "ARTS", "ENGL",
  "INS008", "Martinez, Anna",
  18L, 18L, 24L, 6L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-03-22"), as.Date("2021-05-14"),

  # --- Cancelled 202110 (2) ---
  "S11C01", 202110L, "11901", "HIST", "395",  "HIST 395",  "110",
  "Topics in History",                     "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  0L, 0L, 20L, 20L,
  "C", "ENH", "upper", "spring",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  "S11C02", 202110L, "11902", "PSYC", "3200", "PSYC 3200", "110",
  "Abnormal Psychology",                   "1",  "ABQ", "SOSC", "PSYC",
  "INS004", "Thompson, James",
  0L, 0L, 25L, 25L,
  "C", "ONL", "upper", "spring",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  # --- Variety rows: edge cases not present in base sections ---

  # SVAR01 — status="R" (removed): validates non-C cancelled status handling
  "SVAR01", 202080L, "80951", "HIST", "200",  "HIST 200",  "080",
  "Introduction to Historical Methods",    "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  0L, 0L, 25L, 25L,
  "R", "ENH", "lower", "fall",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  # SVAR02 — status="S" (suspended): validates non-A/non-C status handling
  "SVAR02", 202110L, "11953", "MATH", "300",  "MATH 300",  "110",
  "Mathematical Foundations",              "1",  "ABQ", "STEM", "MATH",
  "INS002", "Chen, David",
  0L, 0L, 30L, 30L,
  "S", "ENH", "lower", "spring",
  0L, 0L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14"),

  # SVAR03 — delivery_method=NA: real data has ~75 rows with no delivery code
  "SVAR03", 202010L, "10951", "PSYC", "2210", "PSYC 2210", "001",
  "Research Methods in Psychology",        "1",  "ABQ", "SOSC", "PSYC",
  "INS004", "Thompson, James",
  18L, 18L, 25L, 7L,
  "A", NA_character_, "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-01-13"), as.Date("2020-05-08"),

  # SVAR04 — is_topics=TRUE: course_title starts with "T:" (Banner rotating-topics convention)
  "SVAR04", 202080L, "80952", "HIST", "395",  "HIST 395",  "081",
  "T: Black Sports History",               "1",  "ABQ", "ARTS", "HIST",
  "INS001", "Morgan, Rachel",
  15L, 15L, 25L, 10L,
  "A", "ENH", "upper", "fall",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2020-08-17"), as.Date("2020-12-11"),

  # SVAR05 — part_term=NA: real data has 1 row with no sub-term code
  "SVAR05", 202110L, "11952", "ENGL", "2210", "ENGL 2210", "110",
  "Intermediate Composition",              NA_character_, "ABQ", "ARTS", "ENGL",
  "INS008", "Martinez, Anna",
  16L, 16L, 25L, 9L,
  "A", "ENH", "lower", "spring",
  0L, 5L, FALSE, FALSE, 3.0, 3.0,
  as.Date("2021-01-19"), as.Date("2021-05-14")
)

# Add columns present in real cedar_sections that are NA or derived for non-XL sections.
# Also fixes crosslist_primary: non-crosslisted sections are always TRUE.
cedar_sections <- cedar_sections %>%
  dplyr::mutate(
    crosslist_primary  = TRUE,                # non-XL sections are always primary (override tribble FALSE)
    crosslist_group    = NA_character_,       # NA for non-crosslisted
    crosslist_code     = NA_character_,       # NA for non-crosslisted
    crosslist_role     = NA_character_,       # NA for non-crosslisted
    crosslist_external = NA,                  # NA for non-crosslisted
    crosslist_partners = NA_character_,       # NA for non-crosslisted
    split_sections     = NA_character_,       # NA for non-split
    is_combined        = FALSE,                # TRUE only for C-suffix courses; added in XL block
    is_topics          = grepl("^T:", course_title),  # TRUE when title starts "T:" (Banner convention)
    job_cat            = NA_character_,       # from HR merge; NA in designed data
    gen_ed_area        = NA_integer_,         # gen ed area code; NA in designed data
    as_of_date         = as.Date(dplyr::case_when(
      term == 202010L ~ "2020-01-13",
      term == 202060L ~ "2020-06-01",
      term == 202080L ~ "2020-08-17",
      term == 202110L ~ "2021-01-19"
    ))
  )

# =============================================================================
# CEDAR_SECTIONS_XL — crosslist/split scenario fixture
# =============================================================================
# Five explicit crosslist/split scenarios for test-crosslist-split.R.
# All sections use term 202010L (Spring 2020) and status "A".
#
# Column order matches cedar_sections after the mutate above.

cedar_sections_xl <- tribble(
  ~section_id,        ~term,    ~crn,    ~subject, ~course_number, ~subject_course, ~section,
  ~course_title,      ~part_term, ~campus, ~college, ~department,
  ~instructor_id,     ~instructor_name,
  ~enrolled, ~total_enrl, ~capacity, ~available,
  ~status, ~delivery_method, ~level, ~term_type,
  ~waitlist_count, ~waitlist_capacity,
  ~crosslist_primary, ~is_split,
  ~credits_min, ~credits_max, ~start_date, ~end_date,
  ~crosslist_code, ~crosslist_group, ~crosslist_role,
  ~crosslist_external, ~crosslist_partners, ~split_sections,
  ~is_combined, ~is_topics, ~job_cat, ~gen_ed_area, ~as_of_date,

  # --- XL01: HIST 480 (primary, 12 enrolled) + ANTH 480 (partner, 0) ---
  # Cross-dept (HIST+ANTH), same level (upper), non-split.
  # primary determined by enrollment (HIST>ANTH).
  "XL0101", 202010L, "XL001", "HIST","480","HIST 480","001",
  "Advanced Topics in History",      "1","ABQ","ARTS","HIST",
  "INS001","Morgan, Rachel",
  12L,12L,20L, 8L,
  "A","ENH","upper","spring",
  0L,5L,
  TRUE,  FALSE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL01","XL01","home",
  TRUE,"ANTH 480 / HIST 480",NA_character_,
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  "XL0102", 202010L, "XL002", "ANTH","480","ANTH 480","001",
  "Advanced Topics in Anthropology", "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  0L,12L,20L,20L,
  "A","ENH","upper","spring",
  0L,5L,
  FALSE, FALSE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL01","XL01","partner",
  TRUE,"ANTH 480 / HIST 480",NA_character_,
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  # --- XL02: HIST 484 (upper, primary) + HIST 584 (grad, partner) ---
  # Same dept (HIST+HIST), split-level (upper+grad), internal (not external).
  # primary determined by enrollment (484>584).
  "XL0201", 202010L, "XL003", "HIST","484","HIST 484","001",
  "History Methods Seminar",         "1","ABQ","ARTS","HIST",
  "INS001","Morgan, Rachel",
  8L,11L,20L,12L,
  "A","ENH","upper","spring",
  0L,5L,
  TRUE,  TRUE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL02","XL02","home",
  FALSE,NA_character_,"HIST 484 / HIST 584",
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  "XL0202", 202010L, "XL004", "HIST","584","HIST 584","001",
  "History Methods Seminar (Grad)",  "1","ABQ","ARTS","HIST",
  "INS001","Morgan, Rachel",
  3L,11L,15L,12L,
  "A","ENH","grad","spring",
  0L,3L,
  FALSE, TRUE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL02","XL02","partner",
  FALSE,NA_character_,"HIST 484 / HIST 584",
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  # --- XL03: AMST 499 (upper, partner) + AMST 599 (grad, primary) ---
  # Same dept (AMST+AMST), split-level. grad section is primary (has enrollment).
  "XL0301", 202010L, "XL005", "AMST","499","AMST 499","001",
  "American Studies Capstone",       "1","ABQ","ARTS","AMST",
  "INS001","Morgan, Rachel",
  0L, 5L,20L,20L,
  "A","ENH","upper","spring",
  0L,5L,
  FALSE, TRUE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL03","XL03","partner",
  FALSE,NA_character_,"AMST 499 / AMST 599",
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  "XL0302", 202010L, "XL006", "AMST","599","AMST 599","001",
  "American Studies Seminar (Grad)", "1","ABQ","ARTS","AMST",
  "INS001","Morgan, Rachel",
  5L, 5L,15L,10L,
  "A","ENH","grad","spring",
  0L,3L,
  TRUE,  TRUE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL03","XL03","home",
  FALSE,NA_character_,"AMST 499 / AMST 599",
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  # --- XL04: ANTH 490 (primary by alpha) + HIST 490 (partner) ---
  # Cross-dept, same level (upper), non-split, both 0 enrolled.
  # primary = ANTH because "ANTH" < "HIST" alphabetically (tiebreak rule).
  "XL0401", 202010L, "XL007", "ANTH","490","ANTH 490","001",
  "Archaeological Research Methods", "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  0L, 0L,20L,20L,
  "A","ENH","upper","spring",
  0L,5L,
  TRUE,  FALSE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL04","XL04","home",
  TRUE,"ANTH 490 / HIST 490",NA_character_,
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  "XL0402", 202010L, "XL008", "HIST","490","HIST 490","001",
  "Historical Research Methods",     "1","ABQ","ARTS","HIST",
  "INS001","Morgan, Rachel",
  0L, 0L,20L,20L,
  "A","ENH","upper","spring",
  0L,5L,
  FALSE, FALSE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL04","XL04","partner",
  TRUE,"ANTH 490 / HIST 490",NA_character_,
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  # --- XL05: HIST 475 (primary) + AMST 475 (partner) + HIST 575 (partner) ---
  # Cross-dept (HIST+AMST), three-way, split-level (upper+upper+grad).
  # primary = HIST 475 (highest enrollment).
  "XL0501", 202010L, "XL009", "HIST","475","HIST 475","001",
  "Issues in Modern History",        "1","ABQ","ARTS","HIST",
  "INS001","Morgan, Rachel",
  10L,10L,20L,10L,
  "A","ENH","upper","spring",
  0L,5L,
  TRUE,  TRUE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL05","XL05","home",
  TRUE,"AMST 475 / HIST 475 / HIST 575","AMST 475 / HIST 475 / HIST 575",
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  "XL0502", 202010L, "XL010", "AMST","475","AMST 475","001",
  "Issues in American Studies",      "1","ABQ","ARTS","AMST",
  "INS001","Morgan, Rachel",
  0L,10L,20L,20L,
  "A","ENH","upper","spring",
  0L,5L,
  FALSE, TRUE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL05","XL05","partner",
  TRUE,"AMST 475 / HIST 475 / HIST 575","AMST 475 / HIST 475 / HIST 575",
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  "XL0503", 202010L, "XL011", "HIST","575","HIST 575","001",
  "Issues in Modern History (Grad)", "1","ABQ","ARTS","HIST",
  "INS001","Morgan, Rachel",
  0L,10L,15L,15L,
  "A","ENH","grad","spring",
  0L,3L,
  FALSE, TRUE,
  3.0,3.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "XL05","XL05","partner",
  TRUE,"AMST 475 / HIST 475 / HIST 575","AMST 475 / HIST 475 / HIST 575",
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  # --- XL06: ANTH 2190C — combined lecture+lab (3 CRNs, 1 crosslist group) ---
  # Mimics the real ANTH 2190C that caused Keith's enrollment bug.
  # Three lab section CRNs sharing one crosslist group. Each has enrolled = per-lab
  # count (16, 16, 15) but total_enrl = 47 (correct course-level enrollment).
  # Only CRN XL012 is crosslist_primary.
  # Without the combined-course correction in get_enrl(), the primary CRN's
  # enrolled (16) would be used instead of total_enrl (47).
  "XL0601", 202080L, "XL012", "ANTH","2190C","ANTH 2190C","002",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  16L,47L,48L,1L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE,  FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "XL06","XL06","home",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "XL0602", 202080L, "XL013", "ANTH","2190C","ANTH 2190C","003",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  16L,47L,48L,1L,
  "A","ENH","lower","fall",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "XL06","XL06","partner",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "XL0603", 202080L, "XL014", "ANTH","2190C","ANTH 2190C","004",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  15L,47L,48L,1L,
  "A","ENH","lower","fall",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "XL06","XL06","partner",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  # --- EC-04: BIOL 2110C — Pattern A non-crosslisted combined course (XL_ENRL present) ---
  # 4 lab CRNs, no crosslist_group. Banner populates XL_ENRL = 89 (course total) on
  # every lab row, so total_enrl=89 while enrolled holds per-lab count (22/22/23/22).
  # Without correction + dedup: C-course fix sets enrolled=89 per row → sum = 4×89 = 356.
  # With fix: dedup to 1 row, enrolled = 89.
  "EC-202080-A01", 202080L, "ECA01", "BIOL","2110C","BIOL 2110C","001",
  "Intro Biology Lab",         "1","ABQ","AS","BIOL",
  "INS004","Lab, Instructor",
  22L,89L,25L,3L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-A02", 202080L, "ECA02", "BIOL","2110C","BIOL 2110C","002",
  "Intro Biology Lab",         "1","ABQ","AS","BIOL",
  "INS004","Lab, Instructor",
  22L,89L,25L,3L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-A03", 202080L, "ECA03", "BIOL","2110C","BIOL 2110C","003",
  "Intro Biology Lab",         "1","ABQ","AS","BIOL",
  "INS004","Lab, Instructor",
  23L,89L,25L,2L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-A04", 202080L, "ECA04", "BIOL","2110C","BIOL 2110C","004",
  "Intro Biology Lab",         "1","ABQ","AS","BIOL",
  "INS004","Lab, Instructor",
  22L,89L,25L,3L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  # --- EC-05: BIOL 304C — Pattern B non-crosslisted combined course (no XL_ENRL) ---
  # 4 lab CRNs, no crosslist_group. XL_ENRL absent → total_enrl = enrolled (per-lab).
  # Natural sum (25+22+22+20=89) is already correct. Dedup must NOT fire here —
  # it would discard sections and show only the first lab's count (25).
  "EC-202080-B01", 202080L, "ECB01", "BIOL","304C","BIOL 304C","001",
  "Organismal Physiology Lab", "1","ABQ","AS","BIOL",
  "INS005","Physio, Instructor",
  25L,25L,26L,1L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-B02", 202080L, "ECB02", "BIOL","304C","BIOL 304C","002",
  "Organismal Physiology Lab", "1","ABQ","AS","BIOL",
  "INS005","Physio, Instructor",
  22L,22L,26L,4L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-B03", 202080L, "ECB03", "BIOL","304C","BIOL 304C","003",
  "Organismal Physiology Lab", "1","ABQ","AS","BIOL",
  "INS005","Physio, Instructor",
  22L,22L,26L,4L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-B04", 202080L, "ECB04", "BIOL","304C","BIOL 304C","004",
  "Organismal Physiology Lab", "1","ABQ","AS","BIOL",
  "INS005","Physio, Instructor",
  20L,20L,26L,6L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  # --- EC-06: BIOL 300C — Pattern C internal crosslist combined course ---
  # 2 internal crosslist groups, 3 CRNs each (1 lecture + 2 labs).
  # Group 6G: enrolled = 0/45/47, sum = 92 = total_enrl (all rows).
  # Group 62: enrolled = 0/68/70, sum = 138 = total_enrl (all rows).
  # Individual rows have total_enrl > enrolled, which would falsely trigger
  # Pattern A. The fix must exclude internal-crosslist rows from the tag.
  # Correct result: natural sum = 92 + 138 = 230.
  "EC-202080-C01", 202080L, "ECC01", "BIOL","300C","BIOL 300C","001",
  "Organismal Physiology",     "1","ABQ","AS","BIOL",
  "INS005","Physio, Instructor",
  0L,92L,100L,100L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "6G","6G","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-C02", 202080L, "ECC02", "BIOL","300C","BIOL 300C","002",
  "Organismal Physiology",     "1","ABQ","AS","BIOL",
  "INS005","Physio, Instructor",
  45L,92L,50L,5L,
  "A","ENH","lower","fall",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "6G","6G","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-C03", 202080L, "ECC03", "BIOL","300C","BIOL 300C","003",
  "Organismal Physiology",     "1","ABQ","AS","BIOL",
  "INS005","Physio, Instructor",
  47L,92L,50L,3L,
  "A","ENH","lower","fall",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "6G","6G","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-C04", 202080L, "ECC04", "BIOL","300C","BIOL 300C","004",
  "Organismal Physiology",     "1","ABQ","AS","BIOL",
  "INS006","Physio2, Instructor",
  0L,138L,150L,150L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "62","62","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-C05", 202080L, "ECC05", "BIOL","300C","BIOL 300C","005",
  "Organismal Physiology",     "1","ABQ","AS","BIOL",
  "INS006","Physio2, Instructor",
  68L,138L,70L,2L,
  "A","ENH","lower","fall",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "62","62","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-C06", 202080L, "ECC06", "BIOL","300C","BIOL 300C","006",
  "Organismal Physiology",     "1","ABQ","AS","BIOL",
  "INS006","Physio2, Instructor",
  70L,138L,70L,0L,
  "A","ENH","lower","fall",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "62","62","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  # --- EC-07: BIOL 2305 — internal crosslist, NOT combined (no C suffix) ---
  # Mimics the real BIOL 2305 pattern: one internal group of 3 CRNs where every
  # row carries the group's combined total (71) in total_enrl while enrolled is
  # the per-section count (24/24/23, sum = 71). is_combined = FALSE, so this
  # slips past any is_combined-gated handling. A naive sum(total_enrl) over the
  # group multiply-counts it (3 × 71 = 213); the correct course-level
  # total_enrl counts the group once (71). This is the case that made the real
  # BIOL 2305 report ~4x its actual enrollment.
  "EC-202080-N01", 202080L, "ECN01", "BIOL","2305","BIOL 2305","001",
  "Human Anatomy and Physiology I",  "1","ABQ","AS","BIOL",
  "INS007","Anatomy, Instructor",
  24L,71L,25L,1L,
  "A","ENH","lower","fall",
  0L,0L,
  TRUE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "E7","E7","internal",
  FALSE,NA_character_,NA_character_,
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-N02", 202080L, "ECN02", "BIOL","2305","BIOL 2305","002",
  "Human Anatomy and Physiology I",  "1","ABQ","AS","BIOL",
  "INS007","Anatomy, Instructor",
  24L,71L,25L,1L,
  "A","ENH","lower","fall",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "E7","E7","internal",
  FALSE,NA_character_,NA_character_,
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  "EC-202080-N03", 202080L, "ECN03", "BIOL","2305","BIOL 2305","003",
  "Human Anatomy and Physiology I",  "1","ABQ","AS","BIOL",
  "INS007","Anatomy, Instructor",
  23L,71L,25L,2L,
  "A","ENH","lower","fall",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-08-17"),as.Date("2020-12-12"),
  "E7","E7","internal",
  FALSE,NA_character_,NA_character_,
  FALSE,FALSE,NA_character_,NA_integer_,as.Date("2020-08-17"),

  # --- XL06-S: ANTH 2190C spring history — internal crosslist combined (issue #32) ---
  # Three springs of the same combined course so get_current_enrl_vs_avg() has a
  # same-season history (n_hist >= 2) with 202110 as the "current" term. Mirrors
  # the real ANTH 2190C shape from issue #32: internal crosslist group where every
  # row carries the course-level total in total_enrl and a per-lab count in enrolled.
  # Spring totals by design: 201910 = 52, 202010 = 50, 202110 = 47
  #   → prior-spring avg = (52+50)/2 = 51, current 47, diff = -4, pct = -8 (below).
  # The XL06 fall rows (202080, total 47) must NOT enter this spring average.
  # NOTE: 201910 exists ONLY for these two rows — it is not a stable fixture term.
  "XL0604", 201910L, "XL015", "ANTH","2190C","ANTH 2190C","002",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  26L,52L,26L,0L,
  "A","ENH","lower","spring",
  0L,0L,
  TRUE,  FALSE,
  4.0,4.0, as.Date("2019-01-14"),as.Date("2019-05-11"),
  "D9","D9","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2019-01-14"),

  "XL0605", 201910L, "XL016", "ANTH","2190C","ANTH 2190C","003",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  26L,52L,26L,0L,
  "A","ENH","lower","spring",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2019-01-14"),as.Date("2019-05-11"),
  "D9","D9","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2019-01-14"),

  "XL0606", 202010L, "XL017", "ANTH","2190C","ANTH 2190C","002",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  25L,50L,26L,1L,
  "A","ENH","lower","spring",
  0L,0L,
  TRUE,  FALSE,
  4.0,4.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "D9","D9","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  "XL0607", 202010L, "XL018", "ANTH","2190C","ANTH 2190C","003",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  25L,50L,26L,1L,
  "A","ENH","lower","spring",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2020-01-13"),as.Date("2020-05-08"),
  "D9","D9","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2020-01-13"),

  "XL0608", 202110L, "XL019", "ANTH","2190C","ANTH 2190C","002",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  24L,47L,26L,2L,
  "A","ENH","lower","spring",
  0L,0L,
  TRUE,  FALSE,
  4.0,4.0, as.Date("2021-01-18"),as.Date("2021-05-14"),
  "D9","D9","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2021-01-18"),

  "XL0609", 202110L, "XL020", "ANTH","2190C","ANTH 2190C","003",
  "Forensic Anthropology",           "1","ABQ","SOSC","ANTH",
  "INS003","Williams, Patricia",
  23L,47L,26L,3L,
  "A","ENH","lower","spring",
  0L,0L,
  FALSE, FALSE,
  4.0,4.0, as.Date("2021-01-18"),as.Date("2021-05-14"),
  "D9","D9","internal",
  FALSE,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2021-01-18"),

  # --- XL06-EA: same course at a DIFFERENT campus (campuses are never merged) ---
  # A single EA offering of ANTH 2190C in 201910 (enrolled 20, no crosslist).
  # The ABQ spring average must stay (52+50)/2 = 51 — if any dashboard history
  # merged campuses, this row would inflate 201910 to 72 and shift the average.
  # EA has no other springs, so it can never clear the n_hist >= 2 gate itself.
  "XL0610", 201910L, "XL021", "ANTH","2190C","ANTH 2190C","004",
  "Forensic Anthropology",           "1","EA","SOSC","ANTH",
  "INS003","Williams, Patricia",
  20L,20L,26L,6L,
  "A","ENH","lower","spring",
  0L,0L,
  TRUE,  FALSE,
  4.0,4.0, as.Date("2019-01-14"),as.Date("2019-05-11"),
  NA_character_,NA_character_,NA_character_,
  NA,NA_character_,NA_character_,
  TRUE,FALSE,NA_character_,NA_integer_,as.Date("2019-01-14")
)

# Merge XL sections into the main table. In production, crosslisted sections live
# alongside regular sections in cedar_sections — there is no separate XL table.
# Tests that exercise crosslist logic filter from test_sections directly.
cedar_sections <- dplyr::bind_rows(cedar_sections, cedar_sections_xl)
rm(cedar_sections_xl)

cedar_sections <- cedar_sections %>%
  dplyr::mutate(
    census1 = as_of_date + 15L,
    comments = dplyr::case_when(
      section_id == "S10C01" ~ "Canceled on 01/06/2020",
      section_id == "S10C02" ~ "Canceled on 01/20/2020",
      section_id == "S60C01" ~ "Canceled on 05/25/2020",
      section_id == "S60C02" ~ "Canceled on 06/20/2020",
      section_id == "S80C01" ~ "Canceled on 04/01/2020",
      section_id == "S80C02" ~ "Canceled on 09/10/2020",
      section_id == "S11C01" ~ "Canceled on 01/04/2021",
      section_id == "S11C02" ~ "Canceled on 02/12/2021",
      TRUE ~ NA_character_
    )
  )

# =============================================================================
# CEDAR_SECTIONS_SF — seatfinder year-over-year comparison fixture
# =============================================================================
# Separate from cedar_sections (exposed as test_sections_sf in setup.R).
# Used exclusively by test-seatfinder.R for get_courses_diff / get_courses_common.
#
# Spring 2024 (202410) vs Spring 2025 (202510):
#   Discontinued: PHYS 1010 (in 202410 only) → result$prev = 1 row
#   New:          MATH 1220 (in 202510 only) → result$new  = 1 row
#   Common (4):   HIST 1110, HIST 1120, MATH 1215, ANTH 1110
#   Enrollment changes → 202510 vs 202410:
#     HIST 1110: 25 − 22 = +3
#     MATH 1215: 35 − 30 = +5
#     ANTH 1110: 40 − 38 = +2
#   202510 has 5 active courses total (all statuses A).
#
# Fall 2024 (202480) vs Fall 2025 (202580):
#   Discontinued: CHEM 1010 (in 202480 only) → result$prev = 1 row
#   New:          ANTH 2050 (in 202580 only, active) → result$new = 1 row
#   Cancelled (not new): MATH 4310 in 202580 with status="C" — excluded
#   Common (2):   HIST 3010, MATH 3140
#   Enrollment changes → 202580 vs 202480:
#     HIST 3010: 22 − 20 = +2
#     MATH 3140: 15 − 12 = +3
#
cedar_sections_sf <- tibble::tibble(
  section_id       = c("SF10001","SF10002","SF10003","SF10004","SF10005",
                       "SF20001","SF20002","SF20003","SF20004","SF20005",
                       "SF30001","SF30002","SF30003",
                       "SF40001","SF40002","SF40003","SF40004"),
  term             = c(202410L,202410L,202410L,202410L,202410L,
                       202510L,202510L,202510L,202510L,202510L,
                       202480L,202480L,202480L,
                       202580L,202580L,202580L,202580L),
  crn              = c("40001","40002","40003","40004","40005",
                       "50001","50002","50003","50004","50005",
                       "48001","48002","48003",
                       "58001","58002","58003","58004"),
  subject          = c("PHYS","HIST","HIST","MATH","ANTH",
                       "HIST","HIST","MATH","ANTH","MATH",
                       "CHEM","HIST","MATH",
                       "HIST","MATH","MATH","ANTH"),
  course_number    = c("1010","1110","1120","1215","1110",
                       "1110","1120","1215","1110","1220",
                       "1010","3010","3140",
                       "3010","3140","4310","2050"),
  subject_course   = c("PHYS 1010","HIST 1110","HIST 1120","MATH 1215","ANTH 1110",
                       "HIST 1110","HIST 1120","MATH 1215","ANTH 1110","MATH 1220",
                       "CHEM 1010","HIST 3010","MATH 3140",
                       "HIST 3010","MATH 3140","MATH 4310","ANTH 2050"),
  section          = rep("001", 17),
  course_title     = c("Intro to Physics","History of the Western World","History of the Americas",
                       "Introduction to Statistics","Human Origins",
                       "History of the Western World","History of the Americas",
                       "Introduction to Statistics","Human Origins","Precalculus",
                       "Chemistry for Non-Majors","History of New Mexico","Linear Algebra",
                       "History of New Mexico","Linear Algebra","Abstract Algebra",
                       "New World Archaeology"),
  part_term        = rep("1", 17),
  campus           = rep("ABQ", 17),
  college          = c("STEM","ARTS","ARTS","STEM","SOSC",
                       "ARTS","ARTS","STEM","SOSC","STEM",
                       "STEM","ARTS","STEM",
                       "ARTS","STEM","STEM","SOSC"),
  department       = c("PHYS","HIST","HIST","MATH","ANTH",
                       "HIST","HIST","MATH","ANTH","MATH",
                       "CHEM","HIST","MATH",
                       "HIST","MATH","MATH","ANTH"),
  instructor_id    = c("INS010","INS001","INS001","INS002","INS003",
                       "INS001","INS001","INS002","INS003","INS002",
                       "INS009","INS001","INS002",
                       "INS001","INS002","INS002","INS003"),
  instructor_name  = c("Davis, Robert","Morgan, Rachel","Morgan, Rachel",
                       "Chen, David","Williams, Patricia",
                       "Morgan, Rachel","Morgan, Rachel","Chen, David",
                       "Williams, Patricia","Chen, David",
                       "Brown, Kevin","Morgan, Rachel","Chen, David",
                       "Morgan, Rachel","Chen, David","Chen, David",
                       "Williams, Patricia"),
  enrolled         = c(20L,22L,18L,30L,38L,
                       25L,20L,35L,40L,22L,
                       18L,20L,12L,
                       22L,15L,0L,15L),
  total_enrl       = c(20L,22L,18L,30L,38L,
                       25L,20L,35L,40L,22L,
                       18L,20L,12L,
                       22L,15L,0L,15L),
  capacity         = c(25L,30L,25L,35L,45L,
                       30L,25L,40L,45L,30L,
                       25L,25L,20L,
                       25L,20L,20L,25L),
  available        = c(5L,8L,7L,5L,7L,
                       5L,5L,5L,5L,8L,
                       7L,5L,8L,
                       3L,5L,20L,10L),
  # available = capacity - enrolled (verified above)
  status           = c("A","A","A","A","A",
                       "A","A","A","A","A",
                       "A","A","A",
                       "A","A","C","A"),  # MATH 4310 is cancelled
  delivery_method  = c("ENH","ENH","ENH","ENH","ONL",
                       "ENH","ENH","ENH","ONL","ENH",
                       "ENH","ENH","ENH",
                       "ENH","ENH","ENH","ONL"),
  level            = c("lower","lower","lower","lower","lower",
                       "lower","lower","lower","lower","lower",
                       "lower","upper","upper",
                       "upper","upper","upper","lower"),
  term_type        = c("spring","spring","spring","spring","spring",
                       "spring","spring","spring","spring","spring",
                       "fall","fall","fall",
                       "fall","fall","fall","fall"),
  is_combined      = rep(FALSE, 17),
  waitlist_count   = rep(0L, 17),
  waitlist_capacity = rep(5L, 17),
  crosslist_primary = rep(TRUE, 17),
  is_split         = rep(FALSE, 17),
  credits_min      = rep(3.0, 17),
  credits_max      = rep(3.0, 17),
  start_date       = as.Date(c(rep("2024-01-15",5), rep("2025-01-13",5),
                               rep("2024-08-19",3), rep("2025-08-18",4))),
  end_date         = as.Date(c(rep("2024-05-10",5), rep("2025-05-09",5),
                               rep("2024-12-13",3), rep("2025-12-12",4))),
  crosslist_group    = NA_character_,
  crosslist_code     = NA_character_,
  crosslist_role     = NA_character_,
  crosslist_external = NA,
  crosslist_partners = NA_character_,
  split_sections     = NA_character_,
  is_topics        = FALSE,
  job_cat          = NA_character_,
  gen_ed_area      = NA_integer_,
  as_of_date       = as.Date(c(rep("2024-01-15",5), rep("2025-01-13",5),
                               rep("2024-08-19",3), rep("2025-08-18",4))),
  census1          = as_of_date + 15L,
  comments         = dplyr::if_else(
    status == "C",
    "Canceled on 08/12/2025",
    NA_character_
  )
)

# =============================================================================
# CEDAR_SECTIONS_TOPICS — rotating-topics history fixture
# =============================================================================
# Purpose-specific fixture for get_course_enrollment_history() topic scoping
# (test-low-enrollment.R). Kept out of the main cedar_sections table so the
# pinned aggregate counts above stay stable, mirroring the cedar_sections_sf
# pattern. All rows: ABQ, dept HIST, upper level, non-crosslisted, status A,
# real instructor + non-zero enrollment (so none are treated as shell sections).
#
# HIST 395 — rotating-topics slot (Banner "T:" convention → is_topics = TRUE):
#   202010 SP  "T: Black Sports History"  enrolled 12   ┐ same topic, two terms
#   202080 FA  "T: Black Sports History"  enrolled 15   ┘
#   202110 SP  "T: Digital History"       enrolled 8      different topic
#   → history for "T: Black Sports History" = 202010(12) + 202080(15); Digital
#     History term excluded. History for "T: Digital History" = 202110(8) only.
#
# HIST 401 — regular course, title reworded across terms (is_topics = FALSE):
#   202010 SP  "Historical Methods"                 enrolled 20
#   202080 FA  "Introduction to Historical Methods" enrolled 18
#   → history matches on course number only, so both terms are kept despite the
#     retitle (regular courses must not fragment on wording changes).
#
# HIST 500 — shell-section coverage for drop_shell_sections():
#   SHELL01  202080 FA  status A, enrolled 0, instructor "NA, NA"  → dropped (shell)
#   CANC01   202010 SP  status C, enrolled 0, instructor "NA, NA"  → kept (cancelled)
cedar_sections_topics <- tibble::tibble(
  section_id       = c("TOP001","TOP002","TOP003","REG001","REG002"),
  term             = c(202010L, 202080L, 202110L, 202010L, 202080L),
  crn              = c("31001","31002","31003","32001","32002"),
  subject          = rep("HIST", 5),
  course_number    = c("395","395","395","401","401"),
  subject_course   = c("HIST 395","HIST 395","HIST 395","HIST 401","HIST 401"),
  section          = rep("001", 5),
  course_title     = c("T: Black Sports History","T: Black Sports History",
                       "T: Digital History",
                       "Historical Methods","Introduction to Historical Methods"),
  part_term        = rep("1", 5),
  campus           = rep("ABQ", 5),
  college          = rep("ARTS", 5),
  department       = rep("HIST", 5),
  instructor_id    = rep("INS001", 5),
  instructor_name  = rep("Morgan, Rachel", 5),
  enrolled         = c(12L, 15L, 8L, 20L, 18L),
  total_enrl       = c(12L, 15L, 8L, 20L, 18L),
  capacity         = c(25L, 25L, 25L, 30L, 30L),
  available        = c(13L, 10L, 17L, 10L, 12L),
  status           = rep("A", 5),
  delivery_method  = rep("ENH", 5),
  level            = rep("upper", 5),
  term_type        = c("spring","fall","spring","spring","fall"),
  is_combined      = rep(FALSE, 5),
  waitlist_count   = rep(0L, 5),
  waitlist_capacity = rep(5L, 5),
  crosslist_primary = rep(TRUE, 5),
  is_split         = rep(FALSE, 5),
  credits_min      = rep(3.0, 5),
  credits_max      = rep(3.0, 5),
  start_date       = as.Date(c("2020-01-13","2020-08-17","2021-01-19",
                               "2020-01-13","2020-08-17")),
  end_date         = as.Date(c("2020-05-08","2020-12-11","2021-05-14",
                               "2020-05-08","2020-12-11")),
  crosslist_group    = NA_character_,
  crosslist_code     = NA_character_,
  crosslist_role     = NA_character_,
  crosslist_external = NA,
  crosslist_partners = NA_character_,
  split_sections     = NA_character_,
  is_topics        = grepl("^T:", course_title),   # Banner rotating-topics convention
  job_cat          = NA_character_,
  gen_ed_area      = NA_integer_,
  as_of_date       = as.Date(c("2020-01-13","2020-08-17","2021-01-19",
                               "2020-01-13","2020-08-17"))
)

# Shell + cancelled coverage for drop_shell_sections(). Built from existing rows as
# templates (rows 2 and 1) so every column keeps a valid value; only the fields that
# matter are overridden. SHELL01 is an active, unstaffed, zero-enrollment placeholder
# (must be dropped); CANC01 is a cancelled section (must be kept — it carries a "C").
cedar_sections_topics <- dplyr::bind_rows(
  cedar_sections_topics,
  cedar_sections_topics[c(2, 1), ] %>%
    dplyr::mutate(
      section_id      = c("SHELL01", "CANC01"),
      crn             = c("35001", "35002"),
      course_number   = "500",
      subject_course  = "HIST 500",
      course_title    = "Special Topics Placeholder",
      is_topics       = FALSE,
      enrolled        = 0L,
      total_enrl      = 0L,
      instructor_id   = NA_character_,
      instructor_name = "NA, NA",
      status          = c("A", "C")
    )
)

# =============================================================================
# CEDAR_SECTIONS_SCHEDULE — SC01, Low Enrollment's schedule check (ISSUES.md I36)
# =============================================================================
# Spring 2021 as a schedule nobody has registered for (enrolled 0), beside each
# course's earlier offerings. get_enrollment_concerns() must find same-season
# history on the course's own campus, or else list the course's other offerings:
#   HIST 411  Sp20 ABQ "Historical Methods" 20 -> Sp21 ABQ "Methods of History":
#             a reworded regular course keeps its history, 20 (Sp20).
#   HIST 412  Fa20 ABQ 16 -> Sp21 ABQ: never in spring; other offerings 16 (ABQ Fa20).
#   HIST 413  Sp20 ABQ 14 -> Sp21 EA: new to EA; other offerings 14 (ABQ Sp20).
#   HIST 414  Sp20 ABQ "T: Black Sports History" 12 -> Sp21 ABQ "T: Digital History":
#             a new topic has no history of its own; other offerings 12 (ABQ Sp20).
#   HIST 415  Sp21 ABQ only: no earlier offering.
#   HIST 416  Sp20 ABQ cancelled -> Sp21 ABQ: history C (Sp20); a cancelled
#             section never ran, so it is not listed as another offering.
# Built from cedar_sections_topics row 4 (REG001) so every other column keeps a
# valid value, as the shell rows above are.
.sc01 <- tibble::tribble(
  ~section_id, ~term,   ~crn,    ~course_number, ~course_title,             ~campus, ~enrolled, ~status,
  "SC411A",    202010L, "36001", "411",          "Historical Methods",      "ABQ",   20L, "A",
  "SC411B",    202110L, "36002", "411",          "Methods of History",      "ABQ",    0L, "A",
  "SC412A",    202080L, "36003", "412",          "Public History",          "ABQ",   16L, "A",
  "SC412B",    202110L, "36004", "412",          "Public History",          "ABQ",    0L, "A",
  "SC413A",    202010L, "36005", "413",          "Oral History",            "ABQ",   14L, "A",
  "SC413B",    202110L, "36006", "413",          "Oral History",            "EA",     0L, "A",
  "SC414A",    202010L, "36007", "414",          "T: Black Sports History", "ABQ",   12L, "A",
  "SC414B",    202110L, "36008", "414",          "T: Digital History",      "ABQ",    0L, "A",
  "SC415B",    202110L, "36009", "415",          "History of Science",      "ABQ",    0L, "A",
  "SC416A",    202010L, "36010", "416",          "Digital History",         "ABQ",    0L, "C",
  "SC416B",    202110L, "36011", "416",          "Digital History",         "ABQ",    0L, "A"
)
cedar_sections_schedule <- cedar_sections_topics[rep(4, nrow(.sc01)), ] %>%
  dplyr::select(-dplyr::all_of(names(.sc01))) %>%
  dplyr::bind_cols(.sc01) %>%
  dplyr::mutate(
    subject_course = paste("HIST", course_number),
    total_enrl     = enrolled,
    available      = capacity - enrolled,
    is_topics      = grepl("^T:", course_title),
    term_type      = dplyr::if_else(term %% 100L == 10L, "spring", "fall"),
    start_date     = as.Date(c(`202010` = "2020-01-13", `202080` = "2020-08-17",
                               `202110` = "2021-01-19")[as.character(term)]),
    end_date       = start_date + 116L,
    as_of_date     = start_date
  )

# =============================================================================
# CEDAR_STUDENTS — explicit hand-coded fixture (~102 rows)
# =============================================================================
# Only HIST, MATH, ANTH, BIOL, NURS have student rows.
# PSYC, ENGL, MGMT, POLS exist only in cedar_sections (section-level tests).
# student_level uses full words: "Undergraduate" / "Graduate" (matches cedar_programs).
#
# Row purposes:
#   HIST 1110 202010 (30)  — grade test: 3A+8B+6C+2D+2F RE + 9 DW
#   HIST 327  202010 (22)  — stopout (named SP1/SP2) + DW rows for squeeze dr_all_mean
#   HIST 490  202080 (9)   — stopout return proof (SP2 re-appear in FA term)
#   HIST variety (18)      — 2 RE each: 601 grad, other terms, upper/lower coverage
#   HIST 327  202110 (3)   — squeeze: 1 DW for dr_all_mean spring baseline
#   MATH 1215Z 202010 (5)  — squeeze trigger (avail=0, lab): 2 RE + 3 DW
#   MATH 1215Z 202110 (3)  — squeeze spring baseline: 2 RE + 1 DW
#   MATH 1430  202010 (2)  — non-lab calculus variety
#   ANTH 1140  202010 (2)  — intro lower-div variety
#   ANTH 2175  202080 (2)  — large-lecture fall variety
#   ANTH 2175  202010 (62) / 202110 (21)  — bump trigger (SP, added via bind_rows below tribble)
#   BIOL 1140  202010 (2)  — BIOL dept variety
#   NURS 2010  202010 (2)  — NF part_term, MOPS delivery variety
#   NURS 3020  202010 (2)  — NF part_term, MOPS, upper-level variety

cedar_registrations <- tribble(
  ~enrollment_id,        ~section_id, ~student_id,           ~term,
  ~subject_course,       ~campus,     ~college,    ~department,
  ~registration_status_code, ~final_grade, ~credits, ~term_type, ~student_level,

  # ── HIST 1110 202010 — grade distribution test ──────────────────────────
  # Drives test-grades.R: dfw_pct = 13/30×100, passed=17, dfw=13 (4 RE-fail + 9 DW)
  # RE: 3A + 8B + 6C + 2D + 2F = 21 registered
  "H11-SP10-001", "S10001", "H11-SP10-001", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "H11-SP10-002", "S10001", "H11-SP10-002", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "H11-SP10-003", "S10001", "H11-SP10-003", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "H11-SP10-004", "S10001", "H11-SP10-004", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP10-005", "S10001", "H11-SP10-005", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP10-006", "S10001", "H11-SP10-006", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP10-007", "S10001", "H11-SP10-007", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP10-008", "S10001", "H11-SP10-008", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP10-009", "S10001", "H11-SP10-009", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP10-010", "S10001", "H11-SP10-010", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP10-011", "S10001", "H11-SP10-011", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP10-012", "S10001", "H11-SP10-012", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "C", 3.0, "spring", "Undergraduate",
  "H11-SP10-013", "S10001", "H11-SP10-013", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "C", 3.0, "spring", "Undergraduate",
  "H11-SP10-014", "S10001", "H11-SP10-014", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "C", 3.0, "spring", "Undergraduate",
  "H11-SP10-015", "S10001", "H11-SP10-015", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "C", 3.0, "spring", "Undergraduate",
  "H11-SP10-016", "S10001", "H11-SP10-016", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "C", 3.0, "spring", "Undergraduate",
  "H11-SP10-017", "S10001", "H11-SP10-017", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "C", 3.0, "spring", "Undergraduate",
  "H11-SP10-018", "S10001", "H11-SP10-018", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "D", 3.0, "spring", "Undergraduate",
  "H11-SP10-019", "S10001", "H11-SP10-019", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "D", 3.0, "spring", "Undergraduate",
  "H11-SP10-020", "S10001", "H11-SP10-020", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "F", 3.0, "spring", "Undergraduate",
  "H11-SP10-021", "S10001", "H11-SP10-021", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "F", 3.0, "spring", "Undergraduate",
  # DW: 9 late drops
  "H11-SP10-022", "S10001", "H11-SP10-022", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H11-SP10-023", "S10001", "H11-SP10-023", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H11-SP10-024", "S10001", "H11-SP10-024", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H11-SP10-025", "S10001", "H11-SP10-025", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H11-SP10-026", "S10001", "H11-SP10-026", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H11-SP10-027", "S10001", "H11-SP10-027", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H11-SP10-028", "S10001", "H11-SP10-028", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H11-SP10-029", "S10001", "H11-SP10-029", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H11-SP10-030", "S10001", "H11-SP10-030", 202010L, "HIST 1110", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",

  # ── HIST 327 202010 — stopout detection + squeeze DW baseline ───────────
  # Named IDs bridge to cedar_programs SP1/SP2 cohorts (pipeline integration).
  # SP1-005..009: B grade → pass=5, dfw=0; no 202080 enrollment → stopped_out
  # SP1-010..014: F grade → pass=0, dfw=5; stopped_out
  # SP2-001..009: A grade → pass=9; return to HIST 490 202080 → not stopped_out
  # 3 anon DW → squeeze: dr_all_mean_SP = (3 DW here + 1 DW in 202110) / 2 = 2.0
  "STU-HD-SP1-005",   "S10002", "STU-HD-SP1-005",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-006",   "S10002", "STU-HD-SP1-006",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-007",   "S10002", "STU-HD-SP1-007",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-008",   "S10002", "STU-HD-SP1-008",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-009",   "S10002", "STU-HD-SP1-009",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-010",   "S10002", "STU-HD-SP1-010",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "F", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-011",   "S10002", "STU-HD-SP1-011",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "F", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-012",   "S10002", "STU-HD-SP1-012",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "F", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-013",   "S10002", "STU-HD-SP1-013",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "F", 3.0, "spring", "Undergraduate",
  "STU-HD-SP1-014",   "S10002", "STU-HD-SP1-014",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "F", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-001",   "S10002", "STU-HD-SP2-001",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-002",   "S10002", "STU-HD-SP2-002",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-003",   "S10002", "STU-HD-SP2-003",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-004",   "S10002", "STU-HD-SP2-004",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-005",   "S10002", "STU-HD-SP2-005",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-006",   "S10002", "STU-HD-SP2-006",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-007",   "S10002", "STU-HD-SP2-007",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-008",   "S10002", "STU-HD-SP2-008",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "STU-HD-SP2-009",   "S10002", "STU-HD-SP2-009",   202010L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "H327-SP10-DW-001", "S10002", "H327-SP10-DW-001", 202010L, "HIST 327", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H327-SP10-DW-002", "S10002", "H327-SP10-DW-002", 202010L, "HIST 327", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",
  "H327-SP10-DW-003", "S10002", "H327-SP10-DW-003", 202010L, "HIST 327", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",

  # ── HIST 490 202080 — stopout return (SP2 cohort) ───────────────────────
  # SP2-001..009 return to HIST 490 fall 202080 → returned_next_term=TRUE.
  # Next term after 202010 spring = 202080 fall (add_next_term_col summer=FALSE).
  "STU-HD-SP2-001-R", "S80003", "STU-HD-SP2-001",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",
  "STU-HD-SP2-002-R", "S80003", "STU-HD-SP2-002",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",
  "STU-HD-SP2-003-R", "S80003", "STU-HD-SP2-003",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",
  "STU-HD-SP2-004-R", "S80003", "STU-HD-SP2-004",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",
  "STU-HD-SP2-005-R", "S80003", "STU-HD-SP2-005",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",
  "STU-HD-SP2-006-R", "S80003", "STU-HD-SP2-006",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",
  "STU-HD-SP2-007-R", "S80003", "STU-HD-SP2-007",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",
  "STU-HD-SP2-008-R", "S80003", "STU-HD-SP2-008",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",
  "STU-HD-SP2-009-R", "S80003", "STU-HD-SP2-009",   202080L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Undergraduate",

  # ── HIST variety — 2 RE per section ─────────────────────────────────────
  # Covers upper/lower/grad levels across all 4 terms. No filler — each pair
  # exercises a distinct section type not covered above.
  # HIST 490 202010 (upper, spring)
  "H490-SP10-001",  "S10003", "H490-SP10-001",  202010L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H490-SP10-002",  "S10003", "H490-SP10-002",  202010L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  # HIST 601 202010 (grad, spring)
  "H601-SP10-001",  "S10004", "H601-SP10-001",  202010L, "HIST 601", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Graduate",
  "H601-SP10-002",  "S10004", "H601-SP10-002",  202010L, "HIST 601", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Graduate",
  # HIST 1110 202060 (lower, summer)
  "H11-SU10-001",   "S60001", "H11-SU10-001",   202060L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "summer", "Undergraduate",
  "H11-SU10-002",   "S60001", "H11-SU10-002",   202060L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "summer", "Undergraduate",
  # HIST 327 202060 (upper, summer)
  "H327-SU10-001",  "S60002", "H327-SU10-001",  202060L, "HIST 327",  "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "summer", "Undergraduate",
  "H327-SU10-002",  "S60002", "H327-SU10-002",  202060L, "HIST 327",  "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "summer", "Undergraduate",
  # HIST 1110 202080 (lower, fall)
  "H11-FA10-001",   "S80001", "H11-FA10-001",   202080L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "C", 3.0, "fall", "Undergraduate",
  "H11-FA10-002",   "S80001", "H11-FA10-002",   202080L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "C", 3.0, "fall", "Undergraduate",
  # HIST 327 202080 (upper, fall — preserves 14-course HIST coverage for calc_cl_enrls)
  "H327-FA10-001",  "S80002", "H327-FA10-001",  202080L, "HIST 327",  "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "fall", "Undergraduate",
  "H327-FA10-002",  "S80002", "H327-FA10-002",  202080L, "HIST 327",  "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "fall", "Undergraduate",
  # HIST 601 202080 (grad, fall)
  "H601-FA10-001",  "S80004", "H601-FA10-001",  202080L, "HIST 601", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Graduate",
  "H601-FA10-002",  "S80004", "H601-FA10-002",  202080L, "HIST 601", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "fall", "Graduate",
  # HIST 1110 202110 (lower, spring 2021)
  "H11-SP11-001",   "S11001", "H11-SP11-001",   202110L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H11-SP11-002",   "S11001", "H11-SP11-002",   202110L, "HIST 1110", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  # HIST 490 202110 (upper, spring 2021)
  "H490-SP11-001",  "S11003", "H490-SP11-001",  202110L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  "H490-SP11-002",  "S11003", "H490-SP11-002",  202110L, "HIST 490", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Undergraduate",
  # HIST 601 202110 (grad, spring 2021)
  "H601-SP11-001",  "S11004", "H601-SP11-001",  202110L, "HIST 601", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Graduate",
  "H601-SP11-002",  "S11004", "H601-SP11-002",  202110L, "HIST 601", "ABQ", "ARTS", "HIST", "RE", "A", 3.0, "spring", "Graduate",

  # ── HIST 327 202110 — squeeze dr_all_mean spring baseline ───────────────
  # 3 DW in 202010 + 1 DW here → dr_all_mean_SP = (3+1)/2 = 2.0
  # squeeze(202010) = avail(0) / 2.0 = 0.0 < 0.3 → flagged
  "H327-SP11-001",     "S11002", "H327-SP11-001",     202110L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H327-SP11-002",     "S11002", "H327-SP11-002",     202110L, "HIST 327", "ABQ", "ARTS", "HIST", "RE", "B", 3.0, "spring", "Undergraduate",
  "H327-SP11-DW-001",  "S11002", "H327-SP11-DW-001",  202110L, "HIST 327", "ABQ", "ARTS", "HIST", "DW", "W", 3.0, "spring", "Undergraduate",

  # ── MATH 1215Z 202010 — squeeze trigger (avail=0, lab section) ──────────
  # 3 DW → dr_all_mean_SP = (3+1)/2 = 2.0; avail=0 → squeeze = 0/2.0 = 0 < 0.3
  "MA1215-SP10-001",    "S10005", "MA1215-SP10-001",    202010L, "MATH 1215Z", "ABQ", "STEM", "MATH", "RE", "B", 4.0, "spring", "Undergraduate",
  "MA1215-SP10-002",    "S10005", "MA1215-SP10-002",    202010L, "MATH 1215Z", "ABQ", "STEM", "MATH", "RE", "C", 4.0, "spring", "Undergraduate",
  "MA1215-SP10-DW-001", "S10005", "MA1215-SP10-DW-001", 202010L, "MATH 1215Z", "ABQ", "STEM", "MATH", "DW", "W", 4.0, "spring", "Undergraduate",
  "MA1215-SP10-DW-002", "S10005", "MA1215-SP10-DW-002", 202010L, "MATH 1215Z", "ABQ", "STEM", "MATH", "DW", "W", 4.0, "spring", "Undergraduate",
  "MA1215-SP10-DW-003", "S10005", "MA1215-SP10-DW-003", 202010L, "MATH 1215Z", "ABQ", "STEM", "MATH", "DW", "W", 4.0, "spring", "Undergraduate",

  # ── MATH 1215Z 202110 — squeeze spring baseline ──────────────────────────
  "MA1215-SP11-001",    "S11005", "MA1215-SP11-001",    202110L, "MATH 1215Z", "ABQ", "STEM", "MATH", "RE", "B", 4.0, "spring", "Undergraduate",
  "MA1215-SP11-002",    "S11005", "MA1215-SP11-002",    202110L, "MATH 1215Z", "ABQ", "STEM", "MATH", "RE", "C", 4.0, "spring", "Undergraduate",
  "MA1215-SP11-DW-001", "S11005", "MA1215-SP11-DW-001", 202110L, "MATH 1215Z", "ABQ", "STEM", "MATH", "DW", "W", 4.0, "spring", "Undergraduate",

  # ── MATH 1430 202010 — non-lab calculus variety ──────────────────────────
  "MA1430-SP10-001",    "S10006", "MA1430-SP10-001",    202010L, "MATH 1430", "ABQ", "STEM", "MATH", "RE", "B", 4.0, "spring", "Undergraduate",
  "MA1430-SP10-002",    "S10006", "MA1430-SP10-002",    202010L, "MATH 1430", "ABQ", "STEM", "MATH", "RE", "C", 4.0, "spring", "Undergraduate",

  # ── ANTH 1140 202010 — intro lower-div variety ───────────────────────────
  "AN1140-SP10-001",    "S10009", "AN1140-SP10-001",    202010L, "ANTH 1140", "ABQ", "SOSC", "ANTH", "RE", "B", 3.0, "spring", "Undergraduate",
  "AN1140-SP10-002",    "S10009", "AN1140-SP10-002",    202010L, "ANTH 1140", "ABQ", "SOSC", "ANTH", "RE", "C", 3.0, "spring", "Undergraduate",

  # ── ANTH 2175 202080 — large-lecture fall variety ────────────────────────
  "AN2175-FA10-001",    "S80007", "AN2175-FA10-001",    202080L, "ANTH 2175", "ABQ", "SOSC", "ANTH", "RE", "B", 3.0, "fall", "Undergraduate",
  "AN2175-FA10-002",    "S80007", "AN2175-FA10-002",    202080L, "ANTH 2175", "ABQ", "SOSC", "ANTH", "RE", "C", 3.0, "fall", "Undergraduate",

  # ── BIOL 1140 202010 — BIOL dept variety ────────────────────────────────
  "BIO1140-SP10-001",   "S10011", "BIO1140-SP10-001",   202010L, "BIOL 1140", "ABQ", "STEM", "BIOL", "RE", "B", 3.0, "spring", "Undergraduate",
  "BIO1140-SP10-002",   "S10011", "BIO1140-SP10-002",   202010L, "BIOL 1140", "ABQ", "STEM", "BIOL", "RE", "C", 3.0, "spring", "Undergraduate",

  # ── NURS 2010 202010 — NF part_term, MOPS delivery variety ──────────────
  "NUR2010-SP10-001",   "S10012", "NUR2010-SP10-001",   202010L, "NURS 2010", "ABQ", "NURS", "NURS", "RE", "B", 4.0, "spring", "Undergraduate",
  "NUR2010-SP10-002",   "S10012", "NUR2010-SP10-002",   202010L, "NURS 2010", "ABQ", "NURS", "NURS", "RE", "B", 4.0, "spring", "Undergraduate",

  # ── NURS 3020 202010 — NF part_term, MOPS, upper-level variety ──────────
  "NUR3020-SP10-001",   "S10013", "NUR3020-SP10-001",   202010L, "NURS 3020", "ABQ", "NURS", "NURS", "RE", "B", 4.0, "spring", "Undergraduate",
  "NUR3020-SP10-002",   "S10013", "NUR3020-SP10-002",   202010L, "NURS 3020", "ABQ", "NURS", "NURS", "RE", "C", 4.0, "spring", "Undergraduate"
)

# ── ANTH 2175 spring rows for bump detection ──────────────────────────────
# Design: 62 RE in 202010 and 21 RE in 202110 (same term_type=spring).
# registered_mean=(62+21)/2=41.5, pop_sd=20.5, sd_deviation@202010=1.0,
# impacted@202010=20.5 → flags as moderate_high bump when term=202010 filtered.
cedar_registrations <- dplyr::bind_rows(
  cedar_registrations,
  tibble::tibble(
    enrollment_id            = sprintf("AN2175-SP10-%03d", 1:62),
    section_id               = "S10008",
    student_id               = sprintf("AN2175-SP10-%03d", 1:62),
    term                     = 202010L,
    subject_course           = "ANTH 2175",
    campus                   = "ABQ",
    college                  = "SOSC",
    department               = "ANTH",
    registration_status_code = "RE",
    final_grade              = "B",
    credits                  = 3.0,
    term_type                = "spring",
    student_level            = "Undergraduate"
  ),
  tibble::tibble(
    enrollment_id            = sprintf("AN2175-SP21-%03d", 1:21),
    section_id               = "S11008",
    student_id               = sprintf("AN2175-SP21-%03d", 1:21),
    term                     = 202110L,
    subject_course           = "ANTH 2175",
    campus                   = "ABQ",
    college                  = "SOSC",
    department               = "ANTH",
    registration_status_code = "RE",
    final_grade              = "B",
    credits                  = 3.0,
    term_type                = "spring",
    student_level            = "Undergraduate"
  ),

  # ── NURS 2010 202080 (Fall) — waitlist demand scenario (test-waitlist.R) ──
  # A full section (S80010, enrolled 24) under real waitlist pressure. WL is the
  # Banner waitlist status code (R/lists/status_codes.R) → "Wait Listed" text.
  # One additional student has both WL and RE rows for this course; true-demand
  # summaries must exclude that student and continue to report 28 waitlisted.
  # Drives inspect_waitlist()'s course-overview supply columns:
  #   count=28  n_sections=1  avg_size=24  sections_needed=ceiling(28/24)=2
  tibble::tibble(
    enrollment_id            = sprintf("NUR2010-FA20-WL-%03d", 1:28),
    section_id               = "S80010",
    student_id               = sprintf("NUR2010-FA20-WL-%03d", 1:28),
    term                     = 202080L,
    subject_course           = "NURS 2010",
    campus                   = "ABQ",
    college                  = "NURS",
    department               = "NURS",
    registration_status_code = "WL",
    final_grade              = NA_character_,
    credits                  = 4.0,
    term_type                = "fall",
    student_level            = "Undergraduate"
  ),
  tibble::tibble(
    enrollment_id            = c("NUR2010-FA20-DUAL-WL", "NUR2010-FA20-DUAL-RE"),
    section_id               = "S80010",
    student_id               = "NUR2010-FA20-DUAL",
    term                     = 202080L,
    subject_course           = "NURS 2010",
    campus                   = "ABQ",
    college                  = "NURS",
    department               = "NURS",
    registration_status_code = c("WL", "RE"),
    final_grade              = c(NA_character_, "B"),
    credits                  = 4.0,
    term_type                = "fall",
    student_level            = "Undergraduate"
  )
)

# Add columns present in real cedar_registrations that are derived or NA in designed data.
# crn comes from the row's section, as it does in a Banner class list. A late
# drop's credits are zero, as Banner records them; census SCH reads the credits
# back from the section (filter_sch_rows(), credit-hours 3.0.0).
cedar_registrations <- cedar_registrations %>%
  dplyr::mutate(
    crn                   = cedar_sections$crn[match(section_id, cedar_sections$section_id)],
    credits               = dplyr::if_else(registration_status_code %in% c("DG", "DW"), 0, credits),
    subject_code          = sub(" .*", "", subject_course),
    course_title          = NA_character_,
    level                 = dplyr::case_when(
      grepl("^[A-Z]+ [0-2][0-9]", subject_course)    ~ "lower",
      grepl("^[A-Z]+ [3-4][0-9]{2}", subject_course) ~ "upper",
      grepl("^[A-Z]+ [5-9][0-9]{2}", subject_course) ~ "grad",
      TRUE                                            ~ "unknown"
    ),
    instructor_id         = NA_character_,
    instructor_last_name  = NA_character_,
    instructor_first_name = NA_character_,
    instructor_name       = NA_character_,
    registration_status   = dplyr::case_when(
      registration_status_code == "RE" ~ "Student Registered",
      # WL is the real Banner waitlist code (R/lists/status_codes.R: STATUS_WAITLIST).
      # Waitlisted students carry this so inspect_waitlist() sees real demand.
      registration_status_code == "WL" ~ "Wait Listed",
      TRUE                              ~ "Dropped Without Penalty"
    ),
    registration_date     = as.Date(NA),
    total_credits         = NA_real_,
    student_classification = dplyr::case_when(
      student_level == "Graduate"                         ~ "Graduate",
      grepl("^[A-Z]+ [3-4][0-9]{2}", subject_course)     ~ "Junior",
      TRUE                                                ~ "Sophomore"
    ),
    major_code            = NA_character_,
    major_name            = NA_character_,
    student_college       = college,
    student_campus        = campus,
    residency             = "Resident",
    dual_credit           = FALSE,
    part_term             = NA_character_,
    as_of_date            = as.Date(dplyr::case_when(
      term == 202010L ~ "2020-01-13",
      term == 202060L ~ "2020-06-01",
      term == 202080L ~ "2020-08-17",
      term == 202110L ~ "2021-01-19"
    ))
  )


# EC-08 — recycled CRNs across terms, including an exact same-term duplicate.
cedar_registrations_reused_crn <- tribble(
  ~student_id, ~term, ~subject_course, ~crn, ~registration_status_code, ~final_grade,
  "EC08-A", 202010L, "HIST 1110", "91001", "RE", "A",
  "EC08-A", 202080L, "HIST 1110", "91001", "RE", "F",
  "EC08-A", 202080L, "HIST 1110", "91001", "RE", "F",
  "EC08-B", 202080L, "HIST 1110", "91001", "RE", "A",
  "EC08-A", 202110L, "HIST 1120", "91001", "DW", NA_character_
) %>%
  dplyr::mutate(
    section_id = paste(term, crn, sep = "-"),
    enrollment_id = paste(student_id, section_id, sep = "-"),
    campus = "ABQ", college = "ARTS", department = "HIST",
    subject_code = "HIST", course_title = subject_course,
    credits = 3, level = "lower", part_term = "1",
    term_type = ifelse(term == 202080L, "fall", "spring"),
    student_level = "Undergraduate", student_classification = "Sophomore",
    student_campus = "ABQ", student_college = "ARTS",
    instructor_id = "EC08-INST", instructor_name = "Fixture Instructor",
    registration_status = ifelse(registration_status_code == "RE",
                                 "Student Registered", "Dropped With Penalty")
  )


# =============================================================================
# EC-09 — audit exclusions must take precedence over late-drop status.
cedar_registrations_audits <- tribble(
  ~student_id, ~registration_status_code, ~final_grade,
  "EC09-RE-AUD", "RE", "AUD",
  "EC09-RS-AUD", "RS", "AUD",
  "EC09-RR-AUD", "RR", "AUD",
  "EC09-DR-AUD", "DR", "AUD",
  "EC09-DD-AUD", "DD", "AUD",
  "EC09-DG-AUD", "DG", "AUD",
  "EC09-DW-AUD", "DW", "AUD",
  "EC09-DW-PAD", "DW", " AUD ",
  "EC09-DG-NA", "DG", NA_character_,
  "EC09-DW-BLANK", "DW", "",
  "EC09-DW-A", "DW", "A",
  "EC09-RE-A", "RE", "A",
  "EC09-RE-F", "RE", "F",
  "EC09-DR-F", "DR", "F",
  "EC09-RE-BLANK", "RE", ""
) %>%
  dplyr::mutate(
    term = 202080L, subject_course = "HIST 1110",
    crn = as.character(92000L + row_number()),
    campus = "ABQ", college = "ARTS", department = "HIST",
    subject_code = "HIST", credits = 3, level = "lower", part_term = "1",
    student_level = "UG", student_classification = "Sophomore",
    student_campus = "ABQ", student_college = "ARTS", major_code = "HIST",
    course_title = "Survey of History", residency = "Resident",
    instructor_id = "EC09-INST", instructor_name = "Fixture Instructor",
    as_of_date = as.Date("2020-12-20"),
    registration_status = case_when(
      registration_status_code %in% c("RE", "RS", "RR") ~ "Student Registered",
      registration_status_code %in% c("DR", "DD") ~ "Dropped Without Penalty",
      TRUE ~ "Dropped With Penalty"
    )
  )
# One student registers for Spring 2021, so the term exists in the class list
# and the Fall 2020 returns are observable on the student-term table (a return
# into a term with no class list is unobservable, never FALSE). No grade, so
# no outcome classifier counts the row.
cedar_registrations_audits <- dplyr::bind_rows(
  cedar_registrations_audits,
  cedar_registrations_audits %>%
    dplyr::filter(student_id == "EC09-RE-A") %>%
    dplyr::mutate(term = 202110L, subject_course = "HIST 2110", crn = "92100",
                  course_title = "Survey of History II", final_grade = NA_character_,
                  as_of_date = as.Date("2021-01-25"))
)

class_lists_audits <- cedar_registrations_audits %>%
  dplyr::transmute(
    `Academic Period Code` = term, `Course Reference Number` = crn,
    `Student ID` = student_id, `Subject Code` = subject_code,
    `Course Number` = "1110", `Course Campus Code` = campus,
    `Course College Code` = college, `Registration Status` = registration_status,
    `Registration Status Code` = registration_status_code,
    `Final Grade` = final_grade, `Course Credits` = credits,
    `Total Credits` = credits, `Student Level Code` = student_level,
    `Student Classification` = student_classification,
    `Major Code` = "HIST", Major = "History",
    `Student College Code` = student_college, `Student Campus Code` = student_campus,
    as_of_date = as.Date("2021-02-01")
  )


# =============================================================================
# CEDAR_PROGRAMS
# =============================================================================
# Student IDs used in tests (update test constants to match these):
#   CHANGER_A     = "STU-CHANGER-A"
#   CHANGER_B     = "STU-CHANGER-B"
#   NON_CHANGER   = "STU-NON-CHANGER"
#   PSYCH_MINOR_STUDENT = "STU-PSYCH-MINOR"
#   ARCH_CONC_STUDENT   = "STU-ARCH-CONC"

# =============================================================================
# CEDAR_PROGRAMS — explicit hand-coded fixture
# =============================================================================
# student_level: "Undergraduate" / "Graduate" (matches cedar_registrations).
#
# HIST population design (for pathway/stopout pipeline tests):
#   202010 declared (14): SP1-001..004 (graduated), SP1-005..014 (stopped_out)
#   202010 pre-major (4):  HP-SP1-001 (Continuing), HP-SP1-002 (Transfer),
#                          HP-SP1-003 (Readmit),    HP-SP1-004 (Level Change)
#   202010 grad (2):       HGRAD-SP10-001/002 (Graduate level, HIST 601 cohort)
#   202060 declared (2):   HD-SU1-001/002
#   202060 pre-major (1):  HP-SU1-001
#   202080 declared (2):   HD-FA1-001/002
#   202080 pre-major (2):  HP-FA1-001/002
#   202110 declared (9):   SP2-001..009 (ongoing cohort — return from stopout test)
#   202110 pre-major (2):  HP-SP2-001/002
# MATH design: 2 students per term (small but enough for pathway tests with min_n=1)
# ANTH design: 3 students per term
# Outcome/pathway matrix (HIST focal):
#   ongoing    + direct     : STU-HD-SP2-001..009
#   ongoing    + switched_in: STU-ENGL-HIST-001/002
#   ongoing    + pre_major  : STU-HIST-PREDECL-001
#   graduated  + direct     : STU-HD-SP1-001..004
#   graduated  + pre_major  : STU-HIST-PREDECL-002 (DEG011)
#   switched_out + direct   : STU-HIST-SWOUT-001/002 (→POLS), STU-HIST-SWOUT-003 (→BIOL)
#   stopped_out + direct    : STU-HD-SP1-005..014 (202010 only, no degree, no later major)
#   never_declared          : STU-HP-FA1-001/002, STU-HP-SU1-001

cedar_programs <- bind_rows(

  # ── HIST declared 202010 (14: 4 will graduate, 10 will stop out) ─────────
  tibble(
    student_id             = sprintf("STU-HD-SP1-%03d", 1:14),
    term                   = 202010L,
    program_type           = "Major",
    program_name           = "History",
    major_code             = "HIST-BA",
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "HIST",
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = c(rep("Continuing Student", 13), "Readmit Student"),
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.45, 3.20, 2.95, 3.60,  # SP1-001..004: graduated
                                rep(2.8, 5),              # SP1-005..009: stopped_out, pass
                                rep(2.5, 5)),             # SP1-010..014: stopped_out, dfw
    inst_credits_attempted = c(rep(90L, 4), rep(60L, 10))
  ),

  # ── HIST pre-majors 202010 (4: one of each population type) ─────────────
  tibble(
    student_id             = sprintf("STU-HP-SP1-%03d", 1:4),
    term                   = 202010L,
    program_type           = "Major",
    program_name           = "History",
    major_code             = "HIST-BA",
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "HIST",
    is_pre_major           = TRUE,
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = c("Continuing Student","Transfer Student","Readmit Student","Level Change"),
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(2.5, 2.3, 2.7, 2.4),
    inst_credits_attempted = c(15L, 10L, 5L, 5L)
  ),

  # ── HIST graduate students 202010 (2) ───────────────────────────────────
  # Fixes critical gap: HIST 601 enrollment rows exist but no program rows.
  # student_level "Graduate" matches cedar_registrations grad rows.
  tibble(
    student_id             = c("STU-HGRAD-SP10-001", "STU-HGRAD-SP10-002"),
    term                   = 202010L,
    program_type           = "Major",
    program_name           = "History",
    major_code             = "HIST-MA",
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "HIST",
    is_pre_major           = FALSE,
    student_level          = "Graduate",
    degree                 = "MA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.7, 3.5),
    inst_credits_attempted = c(12L, 18L)
  ),

  # ── HIST 202060 (2 declared + 1 pre-major) ───────────────────────────────
  tibble(
    student_id             = c("STU-HD-SU1-001","STU-HD-SU1-002","STU-HP-SU1-001"),
    term                   = 202060L,
    program_type           = "Major",
    program_name           = "History",
    major_code             = "HIST-BA",
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "HIST",
    is_pre_major           = c(FALSE, FALSE, TRUE),
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.0, 3.1, 2.6),
    inst_credits_attempted = c(45L, 45L, 10L)
  ),

  # ── HIST 202080 (2 declared + 2 pre-major; pre-majors = never_declared) ──
  tibble(
    student_id             = c("STU-HD-FA1-001","STU-HD-FA1-002",
                               "STU-HP-FA1-001","STU-HP-FA1-002"),
    term                   = 202080L,
    program_type           = "Major",
    program_name           = "History",
    major_code             = "HIST-BA",
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "HIST",
    is_pre_major           = c(FALSE, FALSE, TRUE, TRUE),
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.2, 3.0, 2.4, 2.5),
    inst_credits_attempted = c(75L, 75L, 20L, 20L)
  ),

  # ── HIST declared 202110 (9: ongoing cohort, returns from stopout test) ──
  # These are the SP2 students: enrolled HIST 327 202010, returned HIST 490 202080.
  tibble(
    student_id             = sprintf("STU-HD-SP2-%03d", 1:9),
    term                   = 202110L,
    program_type           = "Major",
    program_name           = "History",
    major_code             = "HIST-BA",
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "HIST",
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = rep(3.2, 9),
    inst_credits_attempted = rep(90L, 9)
  ),

  # ── HIST pre-majors 202110 (2) ───────────────────────────────────────────
  tibble(
    student_id             = c("STU-HP-SP2-001","STU-HP-SP2-002","STU-HP-SP2-003"),
    term                   = 202110L,
    program_type           = "Major",
    program_name           = "History",
    major_code             = "HIST-BA",
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "HIST",
    is_pre_major           = TRUE,
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(2.6, 2.7, 2.5),
    inst_credits_attempted = c(12L, 12L, 12L)
  ),

  # ── MATH declared majors (2 per term) ───────────────────────────────────
  tibble(
    student_id             = c("STU-MA-001","STU-MA-002",
                               "STU-MA-011","STU-MA-012",
                               "STU-MA-021","STU-MA-022",
                               "STU-MA-031","STU-MA-032"),
    term                   = c(202010L,202010L, 202060L,202060L,
                               202080L,202080L, 202110L,202110L),
    program_type           = "Major",
    program_name           = "Mathematics",
    major_code             = "MATH-BS",
    student_college        = "STEM",
    student_campus         = "ABQ",
    dept_code              = "MATH",
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BS",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.7,3.5, 3.6,3.4, 3.8,3.6, 3.9,3.7),
    inst_credits_attempted = c(45L,45L, 60L,60L, 75L,75L, 90L,90L)
  ),

  # ── ANTH declared majors (3 per term) ───────────────────────────────────
  tibble(
    student_id             = c("STU-AN-001","STU-AN-002","STU-AN-003",
                               "STU-AN-011","STU-AN-012","STU-AN-013",
                               "STU-AN-021","STU-AN-022","STU-AN-023",
                               "STU-AN-031","STU-AN-032","STU-AN-033"),
    term                   = c(rep(202010L,3), rep(202060L,3),
                               rep(202080L,3), rep(202110L,3)),
    program_type           = "Major",
    program_name           = "Anthropology",
    major_code             = "ANTH-BA",
    student_college        = "SOSC",
    student_campus         = "ABQ",
    dept_code              = "ANTH",
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.1,2.9,3.2, 3.0,3.1,3.3, 3.2,3.0,3.1, 3.3,3.1,3.2),
    inst_credits_attempted = c(rep(45L,3), rep(60L,3), rep(75L,3), rep(90L,3))
  ),

  # ── Archaeology concentration (4 rows in ANTH dept) ─────────────────────
  # STU-ARCH-CONC and 3 others: in 202010 (2 students) + 202060 (1) + 202110 (1)
  tibble(
    student_id             = c("STU-ARCH-CONC","STU-AN-CON-002","STU-AN-CON-003","STU-AN-CON-004"),
    term                   = c(202010L, 202010L, 202060L, 202110L),
    program_type           = "First Concentration",
    program_name           = "Archaeology",
    major_code             = "ARCH-CONC",
    student_college        = "SOSC",
    student_campus         = "ABQ",
    dept_code              = "ANTH",
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.2, 2.9, 3.1, 3.0),
    inst_credits_attempted = c(60L, 45L, 75L, 90L)
  ),

  # --- Psychology minor (10 rows): STU-PSYCH-MINOR + 4 others, each in 2 terms ---
  tibble(
    student_id             = c("STU-PSYCH-MINOR","STU-PSYCH-MINOR",
                               "STU-PM-002","STU-PM-002",
                               "STU-PM-003","STU-PM-003",
                               "STU-PM-004","STU-PM-004",
                               "STU-PM-005","STU-PM-005"),
    term                   = c(202010L, 202110L,
                               202010L, 202080L,
                               202060L, 202110L,
                               202010L, 202060L,
                               202080L, 202110L),
    program_type           = "First Minor",
    program_name           = "Psychology",
    major_code             = "PSYC-MIN",
    student_college        = "SOSC",
    student_campus         = "ABQ",
    dept_code              = "PSYC",
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = NA_character_,
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = 3.1,
    inst_credits_attempted = 60L
  ),

  # --- Major changers ---

  # CHANGER_A: Political Science → Secondary Education in 202110
  tibble(
    student_id             = c("STU-CHANGER-A","STU-CHANGER-A","STU-CHANGER-A"),
    term                   = c(202010L, 202080L, 202110L),
    program_type           = "Major",
    program_name           = c("Political Science","Political Science","Secondary Education"),
    major_code             = c("POLS-BA","POLS-BA","FSEC-BS"),
    student_college        = c("SOSC","SOSC","EDU"),
    student_campus         = "ABQ",
    dept_code              = c("POLS","POLS","FSEC"),
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(2.8, 3.0, 3.1),
    inst_credits_attempted = c(100L, 150L, 185L)
  ),

  # CHANGER_B: Biology → Nursing in 202110 (prev_term = 202060)
  tibble(
    student_id             = c("STU-CHANGER-B","STU-CHANGER-B","STU-CHANGER-B"),
    term                   = c(202010L, 202060L, 202110L),
    program_type           = "Major",
    program_name           = c("Biology","Biology","Nursing"),
    major_code             = c("BIOL-BS","BIOL-BS","NURS-BS"),
    student_college        = c("STEM","STEM","NURS"),
    student_campus         = "ABQ",
    dept_code              = c("BIOL","BIOL","NURS"),
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BS",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.2, 3.3, 3.4),
    inst_credits_attempted = c(50L, 75L, 93L)
  ),

  # NON_CHANGER: Business Administration, pre-major→declared (same program_name)
  tibble(
    student_id             = rep("STU-NON-CHANGER", 4),
    term                   = c(202010L, 202060L, 202080L, 202110L),
    program_type           = "Major",
    program_name           = "Business Administration",
    major_code             = "BUSA-BBA",
    student_college        = "BUS",
    student_campus         = "ABQ",
    dept_code              = "MGMT",
    is_pre_major           = c(TRUE, FALSE, FALSE, FALSE),
    student_level          = "Undergraduate",
    degree                 = "BBA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(2.5, 2.7, 2.9, 3.0),
    inst_credits_attempted = c(30L, 45L, 60L, 75L)
  ),

  # MGMT_CHG1: Business Analytics → Business Management (within MGMT dept)
  tibble(
    student_id             = c("STU-MGMT-CHG1","STU-MGMT-CHG1"),
    term                   = c(202010L, 202080L),
    program_type           = "Major",
    program_name           = c("Business Analytics","Business Management"),
    major_code             = c("BUAN-BBA","BUMG-BBA"),
    student_college        = "BUS",
    student_campus         = "ABQ",
    dept_code              = "MGMT",
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BBA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.1, 3.2),
    inst_credits_attempted = c(55L, 90L)
  ),

  # MGMT_CHG2: Accounting → Finance (within MGMT dept)
  tibble(
    student_id             = c("STU-MGMT-CHG2","STU-MGMT-CHG2"),
    term                   = c(202010L, 202080L),
    program_type           = "Major",
    program_name           = c("Accounting","Finance"),
    major_code             = c("ACCT-BBA","FINC-BBA"),
    student_college        = "BUS",
    student_campus         = "ABQ",
    dept_code              = "MGMT",
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BBA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.5, 3.6),
    inst_credits_attempted = c(48L, 96L)
  ),

  # --- HIST switched-out students (were HIST declared, now in another major at max_data_term) ---
  # Entry pathway: direct  |  Outcome: switched_out
  # STU-HIST-SWOUT-001/002: HIST → POLS (2 students; enough for a testable pair in major-changes cone)
  # STU-HIST-SWOUT-003:     HIST → BIOL (1 student)
  tibble(
    student_id             = c("STU-HIST-SWOUT-001","STU-HIST-SWOUT-001",
                               "STU-HIST-SWOUT-002","STU-HIST-SWOUT-002",
                               "STU-HIST-SWOUT-003","STU-HIST-SWOUT-003"),
    term                   = c(202010L, 202110L, 202010L, 202110L, 202010L, 202110L),
    program_type           = "Major",
    program_name           = c("History","Political Science",
                               "History","Political Science",
                               "History","Biology"),
    major_code             = c("HIST-BA","POLS-BA",
                               "HIST-BA","POLS-BA",
                               "HIST-BA","BIOL-BS"),
    student_college        = c("ARTS","SOSC","ARTS","SOSC","ARTS","STEM"),
    student_campus         = "ABQ",
    dept_code              = c("HIST","POLS","HIST","POLS","HIST","BIOL"),
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = c("BA","BA","BA","BA","BA","BS"),
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(2.8, 3.0, 2.9, 3.1, 3.0, 3.2),
    inst_credits_attempted = c(60L, 120L, 60L, 120L, 60L, 120L)
  ),

  # --- Switched-in HIST students (were ENGL declared, now HIST at max_data_term) ---
  # Entry pathway: switched_in  |  Outcome: ongoing
  # 2 students from ENGL → HIST; testable ENGL→HIST pair in major-changes cone
  tibble(
    student_id             = c("STU-ENGL-HIST-001","STU-ENGL-HIST-001",
                               "STU-ENGL-HIST-002","STU-ENGL-HIST-002"),
    term                   = c(202010L, 202110L, 202010L, 202110L),
    program_type           = "Major",
    program_name           = c("English","History","English","History"),
    major_code             = c("ENGL-BA","HIST-BA","ENGL-BA","HIST-BA"),
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = c("ENGL","HIST","ENGL","HIST"),
    is_pre_major           = FALSE,
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.0, 3.2, 3.1, 3.3),
    inst_credits_attempted = c(60L, 90L, 60L, 90L)
  ),

  # --- Pre-major → declared HIST students ---
  # STU-HIST-PREDECL-001: pre_major pathway, ongoing outcome
  #   202010 pre-major → 202080 declared → 202110 declared (at max_data_term)
  # STU-HIST-PREDECL-002: pre_major pathway, graduated outcome
  #   202010 pre-major → 202060 declared → degree at 202080 (see DEG011 in cedar_degrees)
  tibble(
    student_id             = c(
      "STU-HIST-PREDECL-001","STU-HIST-PREDECL-001","STU-HIST-PREDECL-001",
      "STU-HIST-PREDECL-002","STU-HIST-PREDECL-002"
    ),
    term                   = c(202010L, 202080L, 202110L, 202010L, 202060L),
    program_type           = "Major",
    program_name           = "History",
    major_code             = "HIST-BA",
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "HIST",
    is_pre_major           = c(TRUE, FALSE, FALSE, TRUE, FALSE),
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(2.9, 3.1, 3.2, 3.0, 3.3),
    inst_credits_attempted = c(12L, 60L, 90L, 12L, 45L)
  ),

  # --- EC-38: a pre-major whose name differs from its major (ISSUES.md I38) ---
  # The pre-major code FFDA is named "FDMA"; the major FDMA is named "Film
  # and Digital Arts". Only leads_to (FFDA -> FDMA) ties them.
  # STU-FDMA-PRE-001: 202010 pre-major (FFDA) → 202080 declared (FDMA)
  # STU-FDMA-PRE-002: 202010 and 202080 pre-major (FFDA), never declared:
  #   in the Film population only when the pre-major is matched by leads_to
  tibble(
    student_id             = c("STU-FDMA-PRE-001", "STU-FDMA-PRE-001",
                               "STU-FDMA-PRE-002", "STU-FDMA-PRE-002"),
    term                   = c(202010L, 202080L, 202010L, 202080L),
    program_type           = "Major",
    program_name           = c("FDMA", "Film and Digital Arts", "FDMA", "FDMA"),
    major_code             = c("FFDA", "FDMA", "FFDA", "FFDA"),
    student_college        = "ARTS",
    student_campus         = "ABQ",
    dept_code              = "FDMA",
    is_pre_major           = c(TRUE, FALSE, TRUE, TRUE),
    student_level          = "Undergraduate",
    degree                 = "BA",
    student_population     = "Continuing Student",
    residency              = "Resident",
    academic_standing      = "Good Standing",
    inst_gpa               = c(3.0, 3.1, 2.8, 2.9),
    inst_credits_attempted = c(12L, 30L, 12L, 24L)
  )
)

# Add columns present in real cedar_programs that are derived or demographic.
# student_classification derived from inst_credits_attempted (UG only).
# Demographic fields (pell_eligible, first_gen, ipeds_race, gender) set to NA —
# not meaningful in designed data but needed for schema compatibility.
cedar_programs <- cedar_programs %>%
  dplyr::mutate(
    program_id = paste0(term, "-", student_id, "-", program_type),
    program_classification = dplyr::case_when(
      degree %in% c("BA", "BS") ~ "Baccalaureate",
      degree == "BBA"           ~ "Business Baccalaureate",
      degree == "MA"            ~ "Master of Arts",
      degree == "MS"            ~ "Master of Science",
      is.na(degree)             ~ NA_character_,
      TRUE                      ~ "Other"
    ),
    student_classification = dplyr::case_when(
      student_level == "Graduate"            ~ "Graduate",
      inst_credits_attempted < 30            ~ "Freshman",
      inst_credits_attempted < 60            ~ "Sophomore",
      inst_credits_attempted < 90            ~ "Junior",
      TRUE                                   ~ "Senior"
    ),
    # Banner 2-letter college code (matches COLLEGE in cedar_sections)
    college_code = dplyr::case_when(
      student_college == "ARTS" ~ "AS",
      student_college == "STEM" ~ "SC",
      student_college == "SOSC" ~ "AS",
      student_college == "NURS" ~ "NR",
      student_college == "BUS"  ~ "AD",
      student_college == "EDU"  ~ "ED",
      TRUE                      ~ NA_character_
    ),
    # Banner's two college values as the transform stores them (the Translated
    # College as recorded, the Actual College as a code), the keys the loader
    # resolves each program under (ADR-001 step 3). The unit and college
    # columns above are what attaching yields on this fixture.
    source_college      = student_college,
    source_college_code = college_code,
    # Total (UNM + transfer) attempted = UNM attempted + a flat 30-credit transfer
    # block, so total_credits_* > unm_credits_* everywhere and the two-basis display
    # is exercised. Earned deflates attempted by 10% (W/F etc.).
    overall_credits_attempted = as.numeric(inst_credits_attempted) + 30,
    overall_credits_earned    = as.numeric(inst_credits_attempted) * 0.9,
    pell_eligible          = NA,
    first_gen              = NA,
    ipeds_race             = NA_character_,
    gender                 = NA_character_,
    time_status            = "FT",
    as_of_date             = as.Date(dplyr::case_when(
      term == 202010L ~ "2020-01-13",
      term == 202060L ~ "2020-06-01",
      term == 202080L ~ "2020-08-17",
      term == 202110L ~ "2021-01-19"
    ))
  )


# =============================================================================
# CEDAR_DEGREES
# =============================================================================

cedar_degrees <- tribble(
  ~degree_id, ~student_id,    ~term,   ~degree, ~program_name,
  ~college,   ~department,    ~graduation_status,   ~campus,
  ~cumulative_gpa, ~cumulative_credits,

  "DEG001", "STU-HD-SP1-001", 202060L, "BA", "History",
  "ARTS",   "HIST", "Awarded",  "ABQ", 3.45, 120,

  "DEG002", "STU-HD-SP1-002", 202060L, "BA", "History",
  "ARTS",   "HIST", "Awarded",  "ABQ", 3.20, 122,

  "DEG003", "STU-MA-001",     202060L, "BS", "Mathematics",
  "STEM",   "MATH", "Awarded",  "ABQ", 3.70, 128,

  "DEG004", "STU-MA-002",     202080L, "BS", "Mathematics",
  "STEM",   "MATH", "Awarded",  "ABQ", 3.55, 130,

  "DEG005", "STU-AN-001",     202060L, "BA", "Anthropology",
  "SOSC",   "ANTH", "Awarded",  "ABQ", 3.10, 120,

  "DEG006", "STU-AN-002",     202080L, "BA", "Anthropology",
  "SOSC",   "ANTH", "Awarded",  "ABQ", 3.30, 124,

  "DEG007", "STU-HD-SP1-003", 202080L, "BA", "History",
  "ARTS",   "HIST", "Awarded",  "ABQ", 2.95, 125,

  "DEG008", "STU-MA-003",     202110L, "BS", "Mathematics",
  "STEM",   "MATH", "Pending",  "ABQ", 3.80, 128,

  "DEG009", "STU-AN-003",     202110L, "BA", "Anthropology",
  "SOSC",   "ANTH", "Pending",  "ABQ", 3.15, 121,

  "DEG010", "STU-HD-SP1-004", 202110L, "BA", "History",
  "ARTS",   "HIST", "Pending",  "ABQ", 3.60, 123,

  # DEG011: pre_major pathway, graduated outcome (STU-HIST-PREDECL-002)
  "DEG011", "STU-HIST-PREDECL-002", 202080L, "BA", "History",
  "ARTS",   "HIST", "Awarded",  "ABQ", 3.30, 120
)

# Add columns present in real cedar_degrees that are missing from the tribble.
# program_code: Banner compound code used to derive degree_abbr (e.g., "BA-HIST-AS").
# major_code: the program code cedar_programs carries for the same program
# ("HIST-BA"), as in the real export, where a degree's major_code is its
# program's code; populations match degrees by it, never by name.
# degree_id format fixed to match real data: term-student_id-program_code.
cedar_degrees <- cedar_degrees %>%
  dplyr::mutate(
    student_college     = college,    # student home college same as translated college here
    award_category      = dplyr::if_else(degree %in% c("BA", "BS"), "Baccalaureate", "Other"),
    program_code        = paste0(degree, "-", department, "-AS"),  # e.g., "BA-HIST-AS"
    major_code          = paste0(department, "-", degree),  # "HIST-BA", the programs' code
    major               = program_name,
    second_major        = NA_character_,
    first_minor         = NA_character_,
    second_minor        = NA_character_,
    honors              = NA_character_,
    admitted_term       = term - 20L,    # rough approximation: ~2 years before degree term
    dept_code           = department,
    degree_abbr         = degree,        # "BA" or "BS" — first segment of program_code
    as_of_date          = as.Date("2021-06-01"),
    # Fix degree_id to match real format: term-student_id-program_code
    degree_id           = paste0(term, "-", student_id, "-", department)
  )


# =============================================================================
# GEN ED ASSOCIATION FIXTURE
# =============================================================================
# Small purpose-built fixture for course-major association and Gen Ed profile
# tests. Uses HIST 1110 because it is in R/lists/gen_ed_courses.R.

gen_ed_assoc_sections <- cedar_sections[0, ] %>%
  dplyr::bind_rows(tibble::tibble(
    section_id = c("GEA001", "GEA002"),
    term = c(202010L, 202080L),
    crn = c("GE001", "GE002"),
    subject = c("HIST", "HIST"),
    course_number = c("1110", "1110"),
    subject_course = c("HIST 1110", "HIST 1110"),
    section = c("001", "001"),
    course_title = c("United States History I", "United States History I"),
    part_term = c("1", "1"),
    campus = c("ABQ", "ABQ"),
    college = c("ARTS", "ARTS"),
    department = c("HIST", "HIST"),
    instructor_id = c("INS901", "INS902"),
    instructor_name = c("Adams, Erin", "Baker, Lee"),
    enrolled = c(3L, 2L),
    total_enrl = c(3L, 2L),
    capacity = c(30L, 30L),
    available = c(27L, 28L),
    status = c("A", "A"),
    delivery_method = c("ENH", "ENH"),
    level = c("lower", "lower"),
    term_type = c("spring", "fall"),
    waitlist_count = c(0L, 0L),
    waitlist_capacity = c(5L, 5L),
    crosslist_primary = c(TRUE, TRUE),
    crosslist_group = c(NA_character_, NA_character_),
    crosslist_code = c(NA_character_, NA_character_),
    crosslist_role = c(NA_character_, NA_character_),
    crosslist_external = c(NA, NA),
    crosslist_partners = c(NA_character_, NA_character_),
    split_sections = c(NA_character_, NA_character_),
    is_split = c(FALSE, FALSE),
    is_combined = c(FALSE, FALSE),
    is_topics = c(FALSE, FALSE),
    credits_min = c(3, 3),
    credits_max = c(3, 3),
    start_date = as.Date(c("2020-01-13", "2020-08-17")),
    end_date = as.Date(c("2020-05-08", "2020-12-11")),
    job_cat = c(NA_character_, NA_character_),
    gen_ed_area = c(5L, 5L),
    as_of_date = as.Date(c("2020-01-13", "2020-08-17"))
  ))

gen_ed_assoc_students <- cedar_registrations[0, ] %>%
  dplyr::bind_rows(tibble::tibble(
    enrollment_id = paste0("GEA-STU-", 1:6),
    section_id = c("GEA001", "GEA001", "GEA001", "GEA002", "GEA002", "GEA002"),
    student_id = c("GE_S1", "GE_S2", "GE_S3", "GE_S1", "GE_S4", "GE_S5"),
    term = c(202010L, 202010L, 202010L, 202080L, 202080L, 202080L),
    subject_course = c("HIST 1110", "HIST 1110", "HIST 1110", "HIST 1110", "HIST 1110", "HIST 1110"),
    campus = c("ABQ", "ABQ", "ABQ", "ABQ", "ABQ", "ABQ"),
    college = c("ARTS", "ARTS", "ARTS", "ARTS", "ARTS", "ARTS"),
    department = c("HIST", "HIST", "HIST", "HIST", "HIST", "HIST"),
    registration_status_code = c("RE", "RE", "RE", "RE", "RE", "RE"),
    final_grade = c("A", "B", "C", "A", "F", "W"),
    credits = c(3, 3, 3, 3, 3, 3),
    term_type = c("spring", "spring", "spring", "fall", "fall", "fall"),
    student_level = c("UG", "UG", "UG", "UG", "UG", "UG"),
    crn = c("GE001", "GE001", "GE001", "GE002", "GE002", "GE002"),
    subject_code = c("HIST", "HIST", "HIST", "HIST", "HIST", "HIST"),
    course_title = c("United States History I", "United States History I", "United States History I",
                     "United States History I", "United States History I", "United States History I"),
    level = c("lower", "lower", "lower", "lower", "lower", "lower"),
    instructor_id = c("INS901", "INS901", "INS901", "INS902", "INS902", "INS902"),
    instructor_last_name = c("Adams", "Adams", "Adams", "Baker", "Baker", "Baker"),
    instructor_first_name = c("Erin", "Erin", "Erin", "Lee", "Lee", "Lee"),
    instructor_name = c("Adams, Erin", "Adams, Erin", "Adams, Erin", "Baker, Lee", "Baker, Lee", "Baker, Lee"),
    registration_status = c("Registered", "Registered", "Registered", "Registered", "Registered", "Registered"),
    registration_date = as.Date(c("2019-12-01", "2019-12-01", "2019-12-01",
                                  "2020-08-01", "2020-08-01", "2020-08-01")),
    total_credits = c(15, 15, 15, 30, 15, 15),
    student_classification = c("Freshman", "Freshman", "Freshman", "Sophomore", "Freshman", "Freshman"),
    major_code = c("UNDC", "UNDC", "HIST", "UNDC", "UNDC", "UNDC"),
    student_college = c("ARTS", "ARTS", "ARTS", "ARTS", "ARTS", "ARTS"),
    student_campus = c("ABQ", "ABQ", "ABQ", "ABQ", "ABQ", "ABQ"),
    residency = c("Resident", "Resident", "Resident", "Resident", "Resident", "Resident"),
    dual_credit = c(FALSE, FALSE, FALSE, FALSE, FALSE, FALSE),
    part_term = c("1", "1", "1", "1", "1", "1"),
    as_of_date = as.Date(c("2020-01-13", "2020-01-13", "2020-01-13",
                           "2020-08-17", "2020-08-17", "2020-08-17"))
  ))

gen_ed_assoc_programs <- cedar_programs[0, ] %>%
  dplyr::bind_rows(tibble::tibble(
    student_id = c("GE_S1", "GE_S2", "GE_S3", "GE_S3", "GE_S4"),
    term = c(202110L, 202080L, 201980L, 202010L, 202110L),
    program_type = c("Major", "Major", "Major", "Major", "Major"),
    program_name = c("History", "History", "History", "History", "History"),
    major_code = c("HIST", "HIST", "HIST", "HIST", "HIST"),
    student_college = c("ARTS", "ARTS", "ARTS", "ARTS", "ARTS"),
    student_campus = c("ABQ", "ABQ", "ABQ", "ABQ", "ABQ"),
    dept_code = c("HIST", "HIST", "HIST", "HIST", "HIST"),
    is_pre_major = c(FALSE, FALSE, FALSE, FALSE, FALSE),
    student_level = c("UG", "UG", "UG", "UG", "UG"),
    degree = c("BA", "BA", "BA", "BA", "BA"),
    student_population = c("Continuing", "Continuing", "Continuing", "Continuing", "Continuing"),
    residency = c("Resident", "Resident", "Resident", "Resident", "Resident"),
    academic_standing = c("Good", "Good", "Good", "Good", "Good"),
    inst_gpa = c(3.2, 3.1, 3.0, 3.0, 2.8),
    sem_gpa = c(3.2, 3.1, 3.0, 3.0, 2.8),
    inst_credits_attempted = c(30, 24, 12, 15, 18),
    inst_credits_earned = NA_real_,   # no pull total on record (ISSUES I126)
    sem_credits_earned = NA_real_,    # pulled before the term's grades (ISSUES I92)
    program_id = paste0("GE-PROG-", 1:5),
    program_classification = c("Major", "Major", "Major", "Major", "Major"),
    student_classification = c("Sophomore", "Sophomore", "Freshman", "Freshman", "Freshman"),
    college_code = c("AS", "AS", "AS", "AS", "AS"),
    overall_credits_earned = c(30, 24, 12, 15, 18),
    pell_eligible = c(FALSE, FALSE, FALSE, FALSE, FALSE),
    first_gen = c(FALSE, FALSE, FALSE, FALSE, FALSE),
    ipeds_race = c("White", "White", "White", "White", "White"),
    gender = c("F", "M", "F", "F", "M"),
    time_status = c("Full-time", "Full-time", "Full-time", "Full-time", "Full-time"),
    as_of_date = as.Date(c("2021-01-19", "2020-08-17", "2019-08-19", "2020-01-13", "2021-01-19"))
  ))


# =============================================================================
# MULTI-CAMPUS SCENARIOS (MC01–MC03)
# =============================================================================
# UNM is not one campus: roughly 15% of real enrollment rows come from branch
# campuses, and 21% of courses are taught on more than one. The base fixtures
# above could not express that — cedar_sections has campus variety but
# cedar_registrations is entirely ABQ — so every campus-grouping analytic tested
# against them passed without checking anything.
#
# These blocks give campus-aware tests something real to assert on. See the
# CEDAR-wide campus policy in AGENTS.md.

# ── MC01 — Gen Ed on two campuses ────────────────────────────────────────────
# Mirrors the ABQ gen_ed_assoc rows onto EA: same course, same two instructors,
# different students, deliberately opposite outcomes (ABQ passes, EA fails).
# A campus-blind grouping collapses these into one blended rate and the contrast
# vanishes; a campus-keyed join gives each instructor the rate for the campus
# they actually taught on.
#
#   HIST 1110 ABQ — Adams 202010 (A,B,C)   Baker 202080 (A,F,W)   [pre-existing]
#   HIST 1110 EA  — Adams 202010 (F,F,W)   Baker 202080 (F,W,F)   [added here]
#
# Existing gen-ed expectations are ABQ-scoped and unchanged; tests that look up
# an instructor by name must now also filter on campus.

gen_ed_assoc_sections <- dplyr::bind_rows(
  gen_ed_assoc_sections,
  gen_ed_assoc_sections %>%
    dplyr::mutate(
      section_id = sub("^GEA", "GEB", section_id),
      crn        = sub("^GE",  "EA",  crn),
      campus     = "EA"
    )
)

gen_ed_assoc_students <- dplyr::bind_rows(
  gen_ed_assoc_students,
  gen_ed_assoc_students %>%
    dplyr::mutate(
      enrollment_id  = sub("^GEA-STU-", "GEA-EA-STU-", enrollment_id),
      section_id     = sub("^GEA", "GEB", section_id),
      crn            = sub("^GE",  "EA",  crn),
      student_id     = sub("^GE_S", "EA_S", student_id),
      campus         = "EA",
      student_campus = "EA",
      final_grade    = c("F", "F", "W", "F", "W", "F")
    )
)


# ── MC02 — course sequence across campuses, with a co-requisite ──────────────
# Purpose-built for the impact analyses (course-sequence-effect.R and the
# later-course cohort and picker in downstream-cohort.R). Deliberately
# contains the two shapes that broke real code:
#
#   1. SPAN 101L is a CO-REQUISITE — taken in the SAME term as SPAN 101, not
#      after it. Any "earliest follow-on course" logic that runs before the
#      after-X filter picks the lab, the filter then discards it, and the
#      student disappears. Real chemistry sequences look exactly like this.
#   2. MC_A1 takes SPAN 201 TWICE (fails, retakes, passes). A per-student count
#      must count them once; a per-enrolment count double-weights them and
#      reports a pass rate over attempts while labelling it students.
#
# Layout (terms: 202010 = T1, 202080 = T2, 202110 = T3):
#
#   student  campus  T1                      T2              T3
#   MC_A1    ABQ     SPAN 101 + SPAN 101L    SPAN 201 (F)    SPAN 201 (A)
#   MC_A2    ABQ     SPAN 101 + SPAN 101L    SPAN 201 (A)    —
#   MC_A3    ABQ     SPAN 101                PHIL 105 (B)    —
#   MC_A4    ABQ     SPAN 101                SPAN 201 (B)    —
#   MC_G1    GA      SPAN 101                SPAN 201 (A) @ABQ  —   (campus move)
#   MC_G2    GA      SPAN 101                —               —
#
# Instructors on SPAN 101: MC_I1 teaches ABQ, MC_I2 teaches GA.
# Pinned: 4 ABQ students and 2 GA students take SPAN 101; 4 distinct students
# reach SPAN 201 after it (MC_A1, MC_A2, MC_A4, MC_G1); 1 takes PHIL 105.

.mc_row <- function(sid, term, course, campus, dept, grade = NA_character_,
                    instructor = NA_character_) {
  tibble::tibble(
    enrollment_id = paste0("MC-", sid, "-", term, "-", gsub(" ", "", course)),
    section_id    = paste0("MCSEC-", gsub(" ", "", course), "-", term, "-", campus),
    student_id    = sid,
    term          = as.integer(term),
    subject_course = course,
    campus        = campus,
    college       = "ARTS",
    department    = dept,
    registration_status_code = "RE",
    final_grade   = grade,
    credits       = 3,
    term_type     = dplyr::case_when(term %% 100 == 10 ~ "spring",
                                     term %% 100 == 60 ~ "summer",
                                     TRUE ~ "fall"),
    student_level = "UG",
    crn           = paste0("MC", substr(gsub(" ", "", course), 1, 6), term),
    subject_code  = sub(" .*", "", course),
    course_title  = course,
    level         = "lower",
    instructor_id = instructor,
    instructor_last_name  = instructor,
    instructor_first_name = instructor,
    instructor_name       = instructor,
    registration_status   = "Registered",
    registration_date     = as.Date("2020-01-01"),
    total_credits         = 15,
    student_classification = "Freshman",
    major_code    = "SPAN",
    major_name    = "Spanish",
    student_college = "ARTS",
    student_campus  = campus,
    residency     = "Resident",
    dual_credit   = FALSE,
    part_term     = "1",
    as_of_date    = as.Date("2020-01-13")
  )
}

cedar_registrations_mc <- dplyr::bind_rows(
  # T1 — SPAN 101 on both campuses, plus the co-requisite lab for two students
  .mc_row("MC_A1", 202010, "SPAN 101",  "ABQ", "SPAN", "A", "MC_I1"),
  .mc_row("MC_A2", 202010, "SPAN 101",  "ABQ", "SPAN", "A", "MC_I1"),
  .mc_row("MC_A3", 202010, "SPAN 101",  "ABQ", "SPAN", "B", "MC_I1"),
  .mc_row("MC_A4", 202010, "SPAN 101",  "ABQ", "SPAN", "B", "MC_I1"),
  .mc_row("MC_A1", 202010, "SPAN 101L", "ABQ", "SPAN", "A", "MC_I1"),
  .mc_row("MC_A2", 202010, "SPAN 101L", "ABQ", "SPAN", "A", "MC_I1"),
  .mc_row("MC_G1", 202010, "SPAN 101",  "GA",  "SPAN", "A", "MC_I2"),
  .mc_row("MC_G2", 202010, "SPAN 101",  "GA",  "SPAN", "C", "MC_I2"),
  # T2 — the genuine follow-on, plus one cross-department course
  .mc_row("MC_A1", 202080, "SPAN 201",  "ABQ", "SPAN", "F", "MC_I1"),
  .mc_row("MC_A2", 202080, "SPAN 201",  "ABQ", "SPAN", "A", "MC_I1"),
  .mc_row("MC_A4", 202080, "SPAN 201",  "ABQ", "SPAN", "B", "MC_I1"),
  .mc_row("MC_A3", 202080, "PHIL 105",  "ABQ", "PHIL", "B", "MC_I1"),
  # MC_G1 started at GA and finishes the sequence at ABQ — a campus move, not
  # attrition. Retention must count them as retained.
  .mc_row("MC_G1", 202080, "SPAN 201",  "ABQ", "SPAN", "A", "MC_I1"),
  # T3 — MC_A1 retakes and passes; one student, two enrolments
  .mc_row("MC_A1", 202110, "SPAN 201",  "ABQ", "SPAN", "A", "MC_I1")
)

cedar_programs_mc <- tibble::tibble(
  student_id = c("MC_A1", "MC_A2", "MC_A3", "MC_A4", "MC_G1", "MC_G2"),
  term = 202010L,
  program_type = "Major", program_name = "Multi Campus Studies",
  major_code = "SPAN", student_college = "ARTS",
  student_campus = c("ABQ", "ABQ", "ABQ", "ABQ", "GA", "GA"),
  dept_code = "SPAN", is_pre_major = FALSE, student_level = "UG", degree = "BA",
  student_population = "Continuing", residency = "Resident",
  academic_standing = "Good",
  inst_gpa = c(3.0, 3.2, 2.8, 3.1, 3.4, 2.6),
  inst_credits_attempted = 15,
  program_id = paste0("MC-PROG-", 1:6),
  program_classification = "Major", student_classification = "Freshman",
  college_code = "AS", overall_credits_attempted = 15,
  overall_credits_earned = c(12, 15, 9, 15, 15, 6),
  pell_eligible = c(TRUE, FALSE, TRUE, FALSE, TRUE, FALSE),
  first_gen = c(TRUE, TRUE, FALSE, FALSE, TRUE, FALSE),
  ipeds_race = "White", gender = c("F", "M", "F", "M", "F", "M"),
  time_status = "Full-time", as_of_date = as.Date("2020-01-13")
)

# A later program record for MC_A1 only, so covariate-term selection has two
# rows to choose between. inst_gpa 3.9 vs 3.0 at 202010 — build_comparison()
# must take the most recent record at or before the requested term, never the
# latest record outright.
cedar_programs_mc <- dplyr::bind_rows(
  cedar_programs_mc,
  cedar_programs_mc %>%
    dplyr::filter(student_id == "MC_A1") %>%
    # academic_standing is what the covariate-term test reads. It used to read
    # inst_gpa, but build_comparison() no longer selects the frozen cumulative
    # fields at all (see the field reliability contract in AGENTS.md), so the
    # difference between the two rows has to sit in a covariate still in use.
    dplyr::mutate(term = 202110L, inst_gpa = 3.9,
                  program_id = "MC-PROG-1b",
                  academic_standing = "Probation",
                  overall_credits_earned = 45)
)


# ── DS01 — a course and its sequel: window, edges, grade bands ───────────────
# For build_downstream_cohort(), get_downstream_outcomes(), the later-course
# picker and get_downstream_instructor_balance(). Built so that each rule that
# once miscounted has a row that breaks if the rule does:
#
#   - DS_E1 takes STAT 245 in 202280, settled but past the graded edge (202260
#     in ds01_edges). Continued, not graded yet. Counting continuation only to
#     the grade edge made them a non-continuer (ISSUES I56).
#   - DS_C2 takes STAT 245 four regular terms after STAT 145: outside the
#     default three-term window, so not a continuer.
#   - DS_R1 takes STAT 145 in 202210: the window runs past the settled edge,
#     so they are right-censored, not a non-continuer.
#   - DS_C1 takes STAT 245 in a summer (202160): it falls in the window's
#     second regular term.
#   - DS_B2 takes STAT 245 at GA after STAT 145 at ABQ: a continuer, since
#     what a student did next is read on every campus.
#   - DS_G1 takes STAT 145 at GA: outside an ABQ scope, and a campus of their
#     own when every campus is in scope.
#   - DS_F1 fails STAT 145, retakes and passes it: counted once, at the first
#     attempt, in the band of the F.
#   - DS_S1 passes STAT 245 in the same term as STAT 145: concurrent.
#   - DS_P1 passed STAT 245 before STAT 145: never able to continue into it.
#   - DS_Q1 passed STAT 245 at GA, then took STAT 145 too recently to count:
#     both too recent and a prior passer, so the page's arithmetic (everyone,
#     minus the too recent, minus prior passers, equals the denominator) must
#     not remove them twice.
#   - DS_N1's STAT 145 section has no recorded instructor, and their STAT 245
#     is a late drop: DFW, and a withdrawal.
#
#   student  campus  STAT 145 (X)            STAT 245 (Y)          X instructor
#   DS_A1    ABQ     202080 A                202110 A              DS_I1
#   DS_A2    ABQ     202080 A                202180 B              DS_I1
#   DS_B1    ABQ     202080 B                202110 F              DS_I1
#   DS_B2    ABQ     202080 B                202110 B @GA          DS_I2
#   DS_C1    ABQ     202080 C                202160 D (summer)     DS_I2
#   DS_C2    ABQ     202080 C                202280 — (outside)    DS_I2
#   DS_F1    ABQ     202080 F, 202110 B      202180 A              DS_I2
#   DS_W1    ABQ     202080 DW (late drop)   —                     DS_I1
#   DS_P1    ABQ     202080 B                202010 A (before X)   DS_I1
#   DS_S1    ABQ     202080 B                202080 A (same term)  DS_I1
#   DS_N1    ABQ     202080 A                202110 DG             (none)
#   DS_T1    ABQ     202080 F                202110 D              DS_I2
#   DS_E1    ABQ     202110 B                202280 — (ungraded)   DS_I1
#   DS_R1    ABQ     202210 A                —                     DS_I1
#   DS_Q1    ABQ     202210 B                202080 A @GA (before) DS_I1
#   DS_G1    GA      202080 A                202110 A @ABQ         DS_I3
#
# Pinned, ABQ scope, three-term window: 15 students in STAT 145, 2
# right-censored (R1, Q1), 2 passed STAT 245 first (P1, Q1; Q1 is also too
# recent, so 1 is removed for it), 1 alongside (S1); 12 eligible, 9 took
# STAT 245 in the window (75%); 4 passed, 4 DFW (1 a late drop), 1 not graded
# yet (E1). Bands, eligible / took / passed: A 3/3/2; B 4/3/1; C 2/1/0;
# C- to F 2/2/1; Withdrew 1/0/0. Timing: 5 in the first regular term, 3 in the
# second, 1 in the third. By term of X: Fall 2020 has 11 eligible, 8 took, 4
# passed and 4 DFW; Spring 2021 has 1 eligible who took it (not graded);
# Spring 2022 has 2 students, both too recent.
# By instructor, eligible / took / passed / DFW: DS_I1 6/4/2/1 (5 passed X,
# 5 with an A or B); DS_I2 5/4/2/2 (3 passed X, 1 with an A or B); no
# instructor recorded 1/1/0/1.

.ds_row <- function(sid, term, course, campus, grade = NA_character_,
                    instructor = NA_character_, status = "RE") {
  .mc_row(sid, term, course, campus, "STAT", grade, instructor) %>%
    dplyr::mutate(registration_status_code = status)
}

cedar_registrations_ds <- dplyr::bind_rows(
  # STAT 145 (X)
  .ds_row("DS_A1", 202080, "STAT 145", "ABQ", "A", "DS_I1"),
  .ds_row("DS_A2", 202080, "STAT 145", "ABQ", "A", "DS_I1"),
  .ds_row("DS_B1", 202080, "STAT 145", "ABQ", "B", "DS_I1"),
  .ds_row("DS_B2", 202080, "STAT 145", "ABQ", "B", "DS_I2"),
  .ds_row("DS_C1", 202080, "STAT 145", "ABQ", "C", "DS_I2"),
  .ds_row("DS_C2", 202080, "STAT 145", "ABQ", "C", "DS_I2"),
  .ds_row("DS_F1", 202080, "STAT 145", "ABQ", "F", "DS_I2"),
  .ds_row("DS_F1", 202110, "STAT 145", "ABQ", "B", "DS_I2"),
  .ds_row("DS_W1", 202080, "STAT 145", "ABQ", NA, "DS_I1", status = "DW"),
  .ds_row("DS_P1", 202080, "STAT 145", "ABQ", "B", "DS_I1"),
  .ds_row("DS_S1", 202080, "STAT 145", "ABQ", "B", "DS_I1"),
  .ds_row("DS_N1", 202080, "STAT 145", "ABQ", "A"),
  .ds_row("DS_T1", 202080, "STAT 145", "ABQ", "F", "DS_I2"),
  .ds_row("DS_E1", 202110, "STAT 145", "ABQ", "B", "DS_I1"),
  .ds_row("DS_R1", 202210, "STAT 145", "ABQ", "A", "DS_I1"),
  .ds_row("DS_Q1", 202210, "STAT 145", "ABQ", "B", "DS_I1"),
  .ds_row("DS_G1", 202080, "STAT 145", "GA",  "A", "DS_I3"),
  # STAT 245 (Y)
  .ds_row("DS_A1", 202110, "STAT 245", "ABQ", "A",  "DS_Y1"),
  .ds_row("DS_A2", 202180, "STAT 245", "ABQ", "B",  "DS_Y1"),
  .ds_row("DS_B1", 202110, "STAT 245", "ABQ", "F",  "DS_Y1"),
  .ds_row("DS_B2", 202110, "STAT 245", "GA",  "B",  "DS_Y2"),
  .ds_row("DS_C1", 202160, "STAT 245", "ABQ", "D",  "DS_Y1"),
  .ds_row("DS_C2", 202280, "STAT 245", "ABQ", NA,   "DS_Y1"),
  .ds_row("DS_F1", 202180, "STAT 245", "ABQ", "A",  "DS_Y1"),
  .ds_row("DS_P1", 202010, "STAT 245", "ABQ", "A",  "DS_Y1"),
  .ds_row("DS_Q1", 202080, "STAT 245", "GA",  "A",  "DS_Y2"),
  .ds_row("DS_S1", 202080, "STAT 245", "ABQ", "A",  "DS_Y1"),
  .ds_row("DS_N1", 202110, "STAT 245", "ABQ", NA,   "DS_Y1", status = "DG"),
  .ds_row("DS_T1", 202110, "STAT 245", "ABQ", "D",  "DS_Y1"),
  .ds_row("DS_E1", 202280, "STAT 245", "ABQ", NA,   "DS_Y1"),
  .ds_row("DS_G1", 202110, "STAT 245", "ABQ", "A",  "DS_Y1")
)

# One program record per DS01 student, before any of their courses, so the
# comparison builders keep every student.
cedar_programs_ds <- local({
  ids <- sort(unique(cedar_registrations_ds$student_id))
  template <- cedar_programs_mc %>%
    dplyr::filter(student_id == "MC_A2", term == 202010L)
  dplyr::bind_rows(lapply(seq_along(ids), function(i) {
    dplyr::mutate(template, student_id = ids[[i]],
                  program_id = paste0("DS-PROG-", i), student_campus = "ABQ")
  }))
})


# ── TP01 — one course number, many topics (Course Dynamics > Topics) ─────────
# FYEX 1110's sections each carry a seminar topic in the title. Every rule the
# Topics tab applies has a row that breaks if the rule does:
#
#   - "Success Starts Here" (S7) lacks the "Sem:" label its other sections
#     carry: one topic, by the wording-blind key.
#   - "Sem: Intro to UNM and Higher Ed" (S9) says "and" where S3 says "&":
#     one topic, by the key.
#   - "Sem: Intro to UNM & HED" (S8) and "Sem: Math Learning Stategies" (S6)
#     are merged only by cedar_topic_titles_tp's two rows.
#   - Success Starts Here runs on ABQ and EA in Fall 2020: two rows, never one.
#   - S10 is crosslisted (home of TPX1): its seats are the family's, so its
#     topic-term has no fill.
#   - S11 was cancelled; its one student dropped early. Not an offering, not
#     a topic.
#   - Spring 2022 is in progress: students counted, nothing graded.
#   - Fall 2020 ABQ has one one-instructor topic (Intro, TP_I3) beside one
#     with two (Success Starts Here, TP_I1 and TP_I2): the term's total would
#     give Intro's rates back, so Success Starts Here's are withheld too.
#
#   sec  term    crn    campus  title                              instructor  seats  students (grade)
#   S1   202080  41001  ABQ     Sem: Success Starts Here           TP_I1       20     A1 A, A2 B, A3 F, A4 DW, A5 DR
#   S2   202080  41002  ABQ     Sem: Success Starts Here           TP_I2       20     B1 A, B2 C, B3 D
#   S3   202080  41003  ABQ     Sem: Intro to UNM & Higher Ed      TP_I3       20     C1 A, C2 B, C3 B, C4 F
#   S4   202080  41004  EA      Sem: Success Starts Here           TP_I4       25     E1 A, E2 F
#   S5   202110  41101  ABQ     Sem: Math Learning Strategies      TP_I5       15     D1 A, D2 B
#   S6   202110  41102  ABQ     Sem: Math Learning Stategies       TP_I5       15     D3 C, D4 W
#   S7   202180  41801  ABQ     Success Starts Here                TP_I1       20     F1 A, F2 A, F3 F
#   S8   202180  41802  ABQ     Sem: Intro to UNM & HED            TP_I3       20     G1 B, G2 B
#   S9   202180  41803  ABQ     Sem: Intro to UNM and Higher Ed    TP_I6       20     G3 A, G4 D
#   S10  202180  41804  ABQ     Sem: Black Minds Matter (XL home)  TP_I7       20     H1 A, H2 B
#   S11  202180  41805  ABQ     Sem: Cancelled Topic (status C)    —           20     K1 DR
#   S12  202210  42101  ABQ     Sem: Success Starts Here           TP_I1       20     J1, J2 (not graded)
#   S13  202210  42102  ABQ     Sem: Financial Capabilities        TP_I2       20     J3 (not graded)
#   TPCO 101 "Composition I" twice in Spring 2021 (two sections, one title)
#   and "Composition One" in Fall 2021: a course that offers no topics.
#
# Back the next regular term (in TPCO 101): A1, A2, B1, B2, C1, C2, C3, E1
# (at ABQ) in Spring 2021; D1 and D3 in Fall 2021. Fall 2021's return is not
# observable: Spring 2022 has not settled.
#
# Pinned (min_n 1, every term type):
#   ABQ Fall 2020  Success Starts Here  2 sections, 40 seats, census 7 (A4's
#                  late drop counts; A5's early drop does not), fill 17.5%,
#                  2 instructors, DFW 3 of 7, returned 4 of 7; withheld as the
#                  complement. Intro to UNM & Higher Ed  1 section, census 4,
#                  DFW 1 of 4, returned 3 of 4; withheld, one instructor.
#                  All topics  3 sections, 60 seats, census 11, 3 instructors,
#                  DFW 4 of 11, returned 7 of 11.
#   EA  Fall 2020  Success Starts Here  1 section, 25 seats, census 2, DFW 1
#                  of 2, returned 1 of 2; withheld, one instructor.
#   ABQ Spring 2021 Math Learning Strategies  2 sections, 30 seats, census 4,
#                  1 instructor, DFW 1 of 4 (the W), returned 2 of 4.
#   ABQ Fall 2021  Success Starts Here 1 section, census 3, DFW 1 of 3;
#                  Intro 2 sections (S8, S9), census 4, 2 instructors, DFW 1
#                  of 4, not withheld; Black Minds Matter census 2, DFW 0 of
#                  2, no fill. All topics 4 sections, 80 seats, census 9,
#                  no fill, 4 instructors, DFW 2 of 9; no return observable.
#   ABQ Spring 2022 in progress: Success Starts Here census 2, Financial
#                  Capabilities census 1; no outcomes.
#   Pooled over the settled terms, ABQ: Success Starts Here 2 terms, census
#   10, 2 instructors, DFW 4 of 10, returned 4 of 7; Intro 2 terms, census 8,
#   DFW 2 of 8, returned 3 of 4 (locked: Fall 2021 only, DFW 1 of 4); All
#   topics census 24, 6 instructors, DFW 7 of 24, returned 9 of 15.

.tp_section <- function(sec, term, crn, campus, title, instructor, seats, enrolled,
                        status = "A", course = "FYEX 1110", xl_group = NA_character_) {
  cedar_sections_topics[1, ] %>%
    dplyr::mutate(
      # .env: term, crn, campus, enrolled and status are also the template's
      # columns, which mutate() would read instead of the arguments.
      section_id = sec, term = as.integer(.env$term), crn = .env$crn,
      subject = sub(" .*", "", course), course_number = sub(".* ", "", course),
      subject_course = course, section = sec, course_title = title,
      campus = .env$campus, college = "UC", department = sub(" .*", "", course),
      instructor_id = instructor, instructor_name = instructor,
      enrolled = as.integer(.env$enrolled), total_enrl = as.integer(.env$enrolled),
      capacity = as.integer(seats), available = as.integer(seats - .env$enrolled),
      status = .env$status, level = "lower",
      term_type = dplyr::case_when(term %% 100 == 10 ~ "spring", term %% 100 == 60 ~ "summer",
                                   TRUE ~ "fall"),
      crosslist_group = xl_group,
      crosslist_code = xl_group,
      crosslist_role = if (is.na(xl_group)) NA_character_ else "home",
      is_topics = grepl("^T:", title)
    )
}

cedar_sections_tp <- dplyr::bind_rows(
  .tp_section("S1",  202080, "41001", "ABQ", "Sem: Success Starts Here",        "TP_I1", 20, 4),
  .tp_section("S2",  202080, "41002", "ABQ", "Sem: Success Starts Here",        "TP_I2", 20, 3),
  .tp_section("S3",  202080, "41003", "ABQ", "Sem: Intro to UNM & Higher Ed",   "TP_I3", 20, 4),
  .tp_section("S4",  202080, "41004", "EA",  "Sem: Success Starts Here",        "TP_I4", 25, 2),
  .tp_section("S5",  202110, "41101", "ABQ", "Sem: Math Learning Strategies",   "TP_I5", 15, 2),
  .tp_section("S6",  202110, "41102", "ABQ", "Sem: Math Learning Stategies",    "TP_I5", 15, 2),
  .tp_section("S7",  202180, "41801", "ABQ", "Success Starts Here",             "TP_I1", 20, 3),
  .tp_section("S8",  202180, "41802", "ABQ", "Sem: Intro to UNM & HED",         "TP_I3", 20, 2),
  .tp_section("S9",  202180, "41803", "ABQ", "Sem: Intro to UNM and Higher Ed", "TP_I6", 20, 2),
  .tp_section("S10", 202180, "41804", "ABQ", "Sem: Black Minds Matter",         "TP_I7", 20, 2,
              xl_group = "TPX1"),
  .tp_section("S11", 202180, "41805", "ABQ", "Sem: Cancelled Topic",            NA,      20, 0,
              status = "C"),
  .tp_section("S12", 202210, "42101", "ABQ", "Sem: Success Starts Here",        "TP_I1", 20, 2),
  .tp_section("S13", 202210, "42102", "ABQ", "Sem: Financial Capabilities",     "TP_I2", 20, 1),
  .tp_section("C1",  202110, "51101", "ABQ", "Composition I",   "TP_N1", 25, 5, course = "TPCO 101"),
  .tp_section("C2",  202110, "51102", "ABQ", "Composition I",   "TP_N2", 25, 3, course = "TPCO 101"),
  .tp_section("C3",  202180, "51801", "ABQ", "Composition One", "TP_N1", 25, 2, course = "TPCO 101")
)

.tp_row <- function(sid, term, crn, grade = NA_character_, status = "RE") {
  sec <- cedar_sections_tp[cedar_sections_tp$term == term & cedar_sections_tp$crn == crn, ]
  stopifnot(nrow(sec) == 1L)
  .mc_row(sid, term, sec$subject_course, sec$campus, sec$department, grade, sec$instructor_id) %>%
    dplyr::mutate(crn = .env$crn, course_title = sec$course_title, college = "UC",
                  registration_status_code = .env$status)
}

cedar_registrations_tp <- dplyr::bind_rows(
  # Fall 2020
  .tp_row("TP_A1", 202080, "41001", "A"), .tp_row("TP_A2", 202080, "41001", "B"),
  .tp_row("TP_A3", 202080, "41001", "F"), .tp_row("TP_A4", 202080, "41001", status = "DW"),
  .tp_row("TP_A5", 202080, "41001", status = "DR"),
  .tp_row("TP_B1", 202080, "41002", "A"), .tp_row("TP_B2", 202080, "41002", "C"),
  .tp_row("TP_B3", 202080, "41002", "D"),
  .tp_row("TP_C1", 202080, "41003", "A"), .tp_row("TP_C2", 202080, "41003", "B"),
  .tp_row("TP_C3", 202080, "41003", "B"), .tp_row("TP_C4", 202080, "41003", "F"),
  .tp_row("TP_E1", 202080, "41004", "A"), .tp_row("TP_E2", 202080, "41004", "F"),
  # Spring 2021
  .tp_row("TP_D1", 202110, "41101", "A"), .tp_row("TP_D2", 202110, "41101", "B"),
  .tp_row("TP_D3", 202110, "41102", "C"), .tp_row("TP_D4", 202110, "41102", "W"),
  .tp_row("TP_A1", 202110, "51101", "A"), .tp_row("TP_A2", 202110, "51101", "B"),
  .tp_row("TP_B1", 202110, "51101", "A"), .tp_row("TP_B2", 202110, "51101", "B"),
  .tp_row("TP_C1", 202110, "51101", "A"), .tp_row("TP_C2", 202110, "51102", "B"),
  .tp_row("TP_C3", 202110, "51102", "A"), .tp_row("TP_E1", 202110, "51102", "A"),
  # Fall 2021
  .tp_row("TP_F1", 202180, "41801", "A"), .tp_row("TP_F2", 202180, "41801", "A"),
  .tp_row("TP_F3", 202180, "41801", "F"),
  .tp_row("TP_G1", 202180, "41802", "B"), .tp_row("TP_G2", 202180, "41802", "B"),
  .tp_row("TP_G3", 202180, "41803", "A"), .tp_row("TP_G4", 202180, "41803", "D"),
  .tp_row("TP_H1", 202180, "41804", "A"), .tp_row("TP_H2", 202180, "41804", "B"),
  .tp_row("TP_K1", 202180, "41805", status = "DR"),
  .tp_row("TP_D1", 202180, "51801", "A"), .tp_row("TP_D3", 202180, "51801", "B"),
  # Spring 2022, in progress
  .tp_row("TP_J1", 202210, "42101"), .tp_row("TP_J2", 202210, "42101"),
  .tp_row("TP_J3", 202210, "42102")
)

# The reviewed merges the two variants need, as topic_titles.csv writes them.
cedar_topic_titles_tp <- data.frame(
  subject_course = c("FYEX 1110", "FYEX 1110"),
  title = c("Sem: Intro to UNM & HED", "Sem: Math Learning Stategies"),
  topic = c("Sem: Intro to UNM & Higher Ed", "Sem: Math Learning Strategies"),
  notes = c("", ""),
  stringsAsFactors = FALSE
)


# ── MC03 — retention cohorts on two campuses ─────────────────────────────────
# Retention splits the cohort by campus but measures the outcome UNM-wide, and
# the two halves fail differently:
#
#   * grouping the cohort by campus stops a branch cohort being reported as a
#     main-campus rate;
#   * keeping the outcome UNM-wide stops a campus move being scored as a
#     stop-out. MC_R3 below is exactly that case.
#
# Layout (202110 = anchor, 202180 = the term after):
#
#   student  cohort campus  anchor course  returned?
#   MC_R1    ABQ            COMM 101       yes, at ABQ
#   MC_R2    ABQ            COMM 101       yes, at ABQ
#   MC_R3    GA             COMM 101       yes — but at ABQ (campus move)
#   MC_R4    GA             COMM 101       no
#
# Pinned: ABQ cohort n=2, ret_1 = 1.0.  GA cohort n=2, ret_1 = 0.5.
# A campus-blind grouping reports a single 0.75 and hides both facts.

cedar_registrations_mcret <- dplyr::bind_rows(
  .mc_row("MC_R1", 202110, "COMM 101", "ABQ", "CJ", "A", "MC_I3"),
  .mc_row("MC_R2", 202110, "COMM 101", "ABQ", "CJ", "B", "MC_I3"),
  .mc_row("MC_R3", 202110, "COMM 101", "GA",  "CJ", "A", "MC_I4"),
  .mc_row("MC_R4", 202110, "COMM 101", "GA",  "CJ", "B", "MC_I4"),
  # The following term. MC_R3 re-enrols at ABQ, not GA — still retained at UNM.
  .mc_row("MC_R1", 202180, "COMM 210", "ABQ", "CJ", "A", "MC_I3"),
  .mc_row("MC_R2", 202180, "COMM 210", "ABQ", "CJ", "A", "MC_I3"),
  .mc_row("MC_R3", 202180, "COMM 210", "ABQ", "CJ", "B", "MC_I3")
  # MC_R4 does not return.
)


# ── WL01 — a waitlist in a pooled two-campus market ──────────────────────────
# Enrollment projections pool ABQ and EA into one course market and add the
# students still waiting when a saturated term closed to that market's
# class-list total (ISSUES.md I27). A student is waiting in the market only
# when they are on neither campus's class list. PSYC 1110, Fall 2020:
#
#   student  rows                       waiting in the ABQ+EA market?
#   WL_A     WL at ABQ, WL at EA        yes, once
#   WL_B     WL at ABQ                  yes
#   WL_C     WL and RE at ABQ           no: registered (the canonical rule)
#   WL_D     WL at ABQ, RS at EA        no: holds an EA seat, though the
#                                       canonical per-campus rule keeps them
#   WL_E     DR and WL at ABQ           no: an early drop, already in the
#                                       class-list total
#   WL_F     WL at GA                   no: a branch campus, outside the market
#   WL_G     WL at ABQ on PSYC 2110     no: another course
#   WL_R1/2  RE at ABQ / at EA          registered, never waiting
#
# Pinned: market waitlist 2 (WL_A, WL_B). The canonical rule over the market's
# campuses, applied alone, gives 4 (adds WL_D and WL_E).

.wl_row <- function(sid, campus, status, course = "PSYC 1110") {
  .mc_row(sid, 202080L, course, campus, "PSYC") %>%
    dplyr::mutate(
      enrollment_id = paste("WL01", sid, campus, status, sep = "-"),
      registration_status_code = status,
      registration_status = dplyr::case_when(
        status %in% c("RE", "RS") ~ "Registered",
        status == "WL" ~ "Wait Listed",
        TRUE ~ "Drop"
      )
    )
}
cedar_registrations_wlmkt <- dplyr::bind_rows(
  .wl_row("WL_A", "ABQ", "WL"), .wl_row("WL_A", "EA", "WL"),
  .wl_row("WL_B", "ABQ", "WL"),
  .wl_row("WL_C", "ABQ", "WL"), .wl_row("WL_C", "ABQ", "RE"),
  .wl_row("WL_D", "ABQ", "WL"), .wl_row("WL_D", "EA", "RS"),
  .wl_row("WL_E", "ABQ", "DR"), .wl_row("WL_E", "ABQ", "WL"),
  .wl_row("WL_F", "GA", "WL"),
  .wl_row("WL_G", "ABQ", "WL", course = "PSYC 2110"),
  .wl_row("WL_R1", "ABQ", "RE"), .wl_row("WL_R2", "EA", "RE")
)

# ── WL02: waiting is per term ────────────────────────────────────────────────
# ISSUES.md I16: get_bottlenecks() matched waitlisted against registered rows
# by student, campus and course with no term, so a seat in any later term
# erased earlier waiting, and a student waiting in two terms counted once.
# PSYC 1110:
#
#   student  Fall 2020        Spring 2021     waiting
#   WT_A     WL at ABQ        RE at ABQ       Fall 2020 (got in a term later)
#   WT_B     WL at ABQ        WL at ABQ       both terms
#   WT_C     WL and RE, ABQ   none            never: registered that term
#   WT_D     none             WL at EA        Spring 2021, at EA
#
# Pinned: ABQ Fall 2020 waiting 2 (WT_A, WT_B), ABQ Spring 2021 waiting 1
# (WT_B), EA Spring 2021 waiting 1 (WT_D). Matching without the term gives
# ABQ 1 (WT_B alone) and loses the terms.
.wt_row <- function(sid, term_code, campus, status) {
  .wl_row(sid, campus, status) %>%
    dplyr::mutate(
      term = as.integer(term_code),
      enrollment_id = paste("WL02", sid, term_code, campus, status, sep = "-"),
      section_id = paste0("MCSEC-PSYC1110-", term_code, "-", campus),
      crn = paste0("MCPSYC11", term_code),
      term_type = ifelse(term_code %% 100 == 10, "spring", "fall")
    )
}
cedar_registrations_wlterm <- dplyr::bind_rows(
  .wt_row("WT_A", 202080L, "ABQ", "WL"), .wt_row("WT_A", 202110L, "ABQ", "RE"),
  .wt_row("WT_B", 202080L, "ABQ", "WL"), .wt_row("WT_B", 202110L, "ABQ", "WL"),
  .wt_row("WT_C", 202080L, "ABQ", "WL"), .wt_row("WT_C", 202080L, "ABQ", "RE"),
  .wt_row("WT_D", 202110L, "EA", "WL")
)


# ── IS01 — intersession: out of the forecast ─────────────────────────────────
# A December intersession belongs to the Fall term but starts weeks after its
# first day and registers after the term settles; projections leave it out.
# BIOL 1140, Fall 2020, pooled ABQ+EA market, every row pulled 2020-10-23:
# after the regular sessions began (2020-08-17), before the intersession did
# (2020-12-11).
#
#   section   campus  part  starts      enrolled  available  seats
#   41001     ABQ     1     2020-08-17  2         28         30
#   41002     EA      1     2020-08-17  1         19         20
#   41003     EA      INT   2020-12-11  2         13         15
#
#   student  rows                          demand?  first day?
#   IS_A     RE 41001                      yes      yes
#   IS_B     RE 41002                      yes      yes
#   IS_C     RE 41003 (intersession only)  no       no: not a regular session
#   IS_D     RE 41001 and RE 41003         once     yes
#   IS_E     DR 41001, dated after start   yes      yes: dropped after day one
#   IS_F     WL 41003                      no: waiting for a December seat
#
# Pinned: class-list total 4 (registered 3, early drops 1); first day 4 (IS_A,
# IS_B, IS_D, IS_E); no waiting students; seats 50 in 2 sections. Read as a
# regular session, IS_C's and IS_D's December rows predate their section's
# start, so the whole course's first day is unknown, the seats read 65, the
# class-list total 5 and IS_F is 1 waiting student.
cedar_sections_intersession <- cedar_sections_topics[c(2, 2, 2), ] %>%
  dplyr::mutate(
    section_id     = c("IS-41001", "IS-41002", "IS-41003"),
    crn            = c("41001", "41002", "41003"),
    subject        = "BIOL",
    course_number  = "1140",
    subject_course = "BIOL 1140",
    section        = c("001", "002", "501"),
    course_title   = "Biology for Health Sciences",
    part_term      = c("1", "1", "INT"),
    campus         = c("ABQ", "EA", "EA"),
    department     = "BIOL",
    instructor_name = "Rivera, Ana",
    enrolled       = c(2L, 1L, 2L),
    total_enrl     = c(2L, 1L, 2L),
    capacity       = c(30L, 20L, 15L),
    available      = c(28L, 19L, 13L),
    level          = "lower",
    is_topics      = FALSE,
    start_date     = as.Date(c("2020-08-17", "2020-08-17", "2020-12-11")),
    end_date       = as.Date(c("2020-12-11", "2020-12-11", "2021-01-08")),
    as_of_date     = as.Date("2020-10-23")
  )

.is_row <- function(sid, section_crn, campus, status, status_date) {
  .mc_row(sid, 202080L, "BIOL 1140", campus, "BIOL") %>%
    dplyr::mutate(
      enrollment_id = paste("IS01", sid, section_crn, sep = "-"),
      section_id = paste0("IS-", section_crn),
      crn = section_crn,
      part_term = if (section_crn == "41003") "INT" else "1",
      registration_status_code = status,
      registration_status = dplyr::case_when(
        status %in% c("RE", "RS") ~ "Registered",
        status == "WL" ~ "Wait Listed",
        TRUE ~ "Drop"
      ),
      registration_date = as.Date(status_date),
      as_of_date = as.Date("2020-10-23")
    )
}
cedar_registrations_intersession <- dplyr::bind_rows(
  .is_row("IS_A", "41001", "ABQ", "RE", "2020-08-01"),
  .is_row("IS_B", "41002", "EA",  "RE", "2020-08-01"),
  .is_row("IS_C", "41003", "EA",  "RE", "2020-10-01"),
  .is_row("IS_D", "41001", "ABQ", "RE", "2020-08-01"),
  .is_row("IS_D", "41003", "EA",  "RE", "2020-10-05"),
  .is_row("IS_E", "41001", "ABQ", "DR", "2020-08-25"),
  .is_row("IS_F", "41003", "EA",  "WL", "2020-10-10")
)


# ── RW01 — return snapshot: last term's students, registered for the next ────
# build_return_snapshot() keeps which of Fall 2020's students have registered
# for Spring 2021 on the day both class lists were pulled (2020-11-20, Spring
# registration open, Fall grades partly posted). It reads the student-term
# table, so setup.R builds test_student_terms_rw from these rows with
# build_student_terms(); the programs rows carry academic studies' names
# (Undergraduate, Albuquerque/Main), which the table translates to codes.
#
#   student  Fall 2020 rows             Spring 2021 rows     group
#   RW_A     RE HIST A, RE ENGL B        RE                   HIST, none, 0
#   RW_I     RE HIST B                   none                 HIST, none, 0
#   RW_B     RE HIST, no grade yet       WL                   HIST, none, none posted
#   RW_C     RE HIST F, RE ENGL D        DR                   HIST, probation, 2+
#   RW_D     DW HIST, DG ENGL            none                 HIST, all, none posted
#   RW_E     RE MATH C-, DG ENGL         RE at EA             MATH, some, 1
#   RW_H     RE ENGL A, no program row   none                 SPAN (the roster's major), no standing, none, 0
#   RW_F     DR HIST (early drop)        RE                   not in the population
#   RW_G     none                        RE                   new: not in it
#
# Pinned: 7 students in 6 groups; registered 2 (RW_A, RW_E), waitlisted only 1
# (RW_B), dropped only 1 (RW_C), no Spring row 3. The (HIST, none, 0) group has
# 2 students and 1 registered. RW_E registered on another campus and counts:
# registration is read UNM-wide. RW_E also has a second Major row (PHYS), which
# must not count twice: the primary major is the first by code. RW_C's Spring
# program row says Good Standing; only the anchor term's is read. Late drops are
# not DFW grades here: they have their own column. RW_E's two Major rows agree
# on every description column, as the table requires.
.rw_row <- function(sid, term, course, status, grade = NA_character_,
                    campus = "ABQ", classification = "Sophomore") {
  .mc_row(sid, term, course, campus, sub(" .*", "", course), grade) %>%
    dplyr::mutate(
      enrollment_id = paste("RW01", sid, term, gsub(" ", "", course), sep = "-"),
      registration_status_code = status,
      registration_status = dplyr::case_when(
        status %in% c("RE", "RS") ~ "Registered",
        status == "WL" ~ "Wait Listed",
        TRUE ~ "Drop"
      ),
      student_classification = classification,
      student_campus = "ABQ",
      as_of_date = as.Date("2020-11-20")
    )
}
cedar_registrations_rw <- dplyr::bind_rows(
  .rw_row("RW_A", 202080L, "HIST 1110", "RE", "A"),
  .rw_row("RW_A", 202080L, "ENGL 1110", "RE", "B"),
  .rw_row("RW_A", 202110L, "HIST 2110", "RE"),
  .rw_row("RW_I", 202080L, "HIST 1110", "RE", "B"),
  .rw_row("RW_B", 202080L, "HIST 1110", "RE"),
  .rw_row("RW_B", 202110L, "HIST 2110", "WL"),
  .rw_row("RW_C", 202080L, "HIST 1110", "RE", "F"),
  .rw_row("RW_C", 202080L, "ENGL 1110", "RE", "D"),
  .rw_row("RW_C", 202110L, "HIST 2110", "DR"),
  .rw_row("RW_D", 202080L, "HIST 1110", "DW"),
  .rw_row("RW_D", 202080L, "ENGL 1110", "DG"),
  .rw_row("RW_E", 202080L, "MATH 1215", "RE", "C-", classification = "Junior"),
  .rw_row("RW_E", 202080L, "ENGL 1110", "DG", classification = "Junior"),
  .rw_row("RW_E", 202110L, "MATH 1240", "RE", campus = "EA", classification = "Junior"),
  .rw_row("RW_H", 202080L, "ENGL 1110", "RE", "A"),
  .rw_row("RW_F", 202080L, "HIST 1110", "DR"),
  .rw_row("RW_F", 202110L, "HIST 2110", "RE"),
  .rw_row("RW_G", 202110L, "HIST 2110", "RE")
)

.rw_program <- function(sid, major_code, standing = "Good Standing", term = 202080L,
                        classification = "Sophomore") {
  tibble::tibble(
    student_id = sid, term = as.integer(term),
    program_type = "Major", program_name = major_code,
    major_code = major_code, dept_code = major_code, college_code = "AS",
    # Banner's two college values, the keys the loader resolves the program
    # under (ADR-001 step 3); the unit and college above are the attached form.
    source_college_code = "AS", source_college = "College of Arts and Sciences",
    student_college = "College of Arts and Sciences",
    student_campus = "Albuquerque/Main", student_level = "Undergraduate",
    student_classification = classification, residency = "Resident",
    is_pre_major = FALSE, academic_standing = standing, time_status = "FT",
    sem_gpa = 3.0, as_of_date = as.Date("2020-11-20"),
    inst_credits_earned = NA_real_,  # no pull total on record (ISSUES I126)
    # A continuing student, pulled before the term's grades (ISSUES I92).
    student_population = "Continuing Student", sem_credits_earned = NA_real_
  )
}
cedar_programs_rw <- dplyr::bind_rows(
  .rw_program(c("RW_A", "RW_I", "RW_B", "RW_D", "RW_F"), "HIST"),
  .rw_program("RW_C", "HIST", standing = "Academic Probation"),
  .rw_program("RW_C", "HIST", term = 202110L),
  .rw_program("RW_E", "MATH", classification = "Junior"),
  .rw_program("RW_E", "PHYS", classification = "Junior")
)


# ── ST01 — the student-term table: one row per student-term ─────────────────
# build_student_terms() (R/branches/student-terms.R; contract in
# docs/developers/student-terms.md). Every class-list row is pulled 2021-02-15,
# a month into Spring 2021, so cedar_data_edges() settles through 202110 and
# a return from 202010 or 202080 is observable while one from 202110 is not.
# The class list carries codes (UG, ABQ) and academic studies names
# (Undergraduate, Albuquerque/Main), as production does; the institution's
# student_levels.csv and campuses.csv translate them.
#
#   student  rows                                          the rule it guards
#   ST_A     RE 202010 A; 202080 only a DW                 a late withdrawal is enrolled; returned TRUE (I44)
#   ST_B     RE 202010 A; 202080 only a DR                 early drop: row present, enrolled FALSE, returned FALSE
#   ST_C     RE 202010 A; 202080 only WL                   waitlisted_only; returned FALSE
#   ST_D     RE 202010 A and RE 202060 only                Summer skipped: returned FALSE
#   ST_E     RE 202010 A; 202080 declaration, no class list declared, enrolled FALSE, class_list_rows 0
#   ST_F     202010: two pulls, "Freshman, 1st Yr, 1st Sem" (2020-01-20) then
#            "Freshman, 1st Yr, 2nd Sem" (2021-02-15); programs says Sophomore
#                                                          newest pull read; programs wins; conflict TRUE
#   ST_G     RE 202010; Majors BB and AA, a Minor           primary major AA (first by code); 3 declarations
#   ST_H     RE 202010 A, RE C-, DW                         dfw_grades 1, late_withdrawals 1, graded_rows 2
#                                                           attempted 9 (3 of them withdrawn, I151)
#   ST_I     RE 202110 only                                 return not observable: NA, never FALSE
#   ST_J     RE 202010 A, degree awarded 202010             degree_awarded TRUE, returned FALSE
#   ST_K     RE 202010 and 202080, no programs rows         description and primary major (SPAN, resolved through programs.csv) from the class list; declared FALSE
.st_row <- function(sid, term, course, status, grade = NA_character_,
                    classification = "Sophomore, 2nd Yr", as_of = "2021-02-15") {
  .mc_row(sid, term, course, "ABQ", sub(" .*", "", course), grade) %>%
    dplyr::mutate(
      enrollment_id = paste("ST01", sid, term, gsub(" ", "", course), as_of, sep = "-"),
      registration_status_code = status,
      registration_status = dplyr::case_when(
        status %in% c("RE", "RS") ~ "Registered",
        status == "WL" ~ "Wait Listed",
        TRUE ~ "Drop"
      ),
      student_classification = classification,
      student_campus = "ABQ",
      residency = "Resident",
      dual_credit = FALSE,
      as_of_date = as.Date(as_of)
    )
}
cedar_registrations_st <- dplyr::bind_rows(
  .st_row("ST_A", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_A", 202080L, "HIST 2110", "DW"),
  .st_row("ST_B", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_B", 202080L, "HIST 2110", "DR"),
  .st_row("ST_C", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_C", 202080L, "HIST 2110", "WL"),
  .st_row("ST_D", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_D", 202060L, "HIST 2110", "RE", "B"),
  .st_row("ST_E", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_F", 202010L, "HIST 1110", "RE", "B", classification = "Freshman, 1st Yr, 1st Sem",
          as_of = "2020-01-20"),
  .st_row("ST_F", 202010L, "HIST 1110", "RE", "B", classification = "Freshman, 1st Yr, 2nd Sem"),
  .st_row("ST_G", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_H", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_H", 202010L, "ENGL 1110", "RE", "C-"),
  .st_row("ST_H", 202010L, "MATH 1215", "DW"),
  .st_row("ST_I", 202110L, "HIST 1110", "RE"),
  .st_row("ST_J", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_K", 202010L, "HIST 1110", "RE", "A"),
  .st_row("ST_K", 202080L, "HIST 2110", "RE", "B")
)
.st_program <- function(sid, major_code, term = 202010L, program_type = "Major",
                        classification = "Sophomore, 2nd Yr", standing = "Good Standing",
                        sem_gpa = 3.5, inst_earned = NA_real_,
                        population = "Continuing Student", sem_earned = NA_real_,
                        as_of = "2021-02-15") {
  tibble::tibble(
    student_id = sid, term = as.integer(term),
    program_type = program_type, program_name = major_code,
    major_code = major_code, dept_code = major_code, college_code = "AS",
    # The keys the student-term table stores for its primary major, from which
    # the loader attaches the unit and college (ADR-001 step 3).
    source_college_code = "AS", source_college = "College of Arts and Sciences",
    is_pre_major = FALSE,
    student_level = "Undergraduate", student_classification = classification,
    student_campus = "Albuquerque/Main", residency = "Resident",
    academic_standing = standing, time_status = "FT", sem_gpa = sem_gpa,
    as_of_date = as.Date(as_of),
    # The pull's UNM credit earned: NA, no total on record, unless a test
    # gives one (ISSUES I126).
    inst_credits_earned = inst_earned,
    # Who the student was that term, and the term's credits earned: NA on a
    # pull taken before the term's grades (ISSUES I92).
    student_population = population, sem_credits_earned = sem_earned
  )
}
cedar_programs_st <- dplyr::bind_rows(
  .st_program(c("ST_A", "ST_B", "ST_C", "ST_D", "ST_E", "ST_H", "ST_J"), "HIST"),
  .st_program("ST_E", "HIST", term = 202080L),
  .st_program("ST_I", "HIST", term = 202110L),
  .st_program("ST_F", "HIST"),
  .st_program("ST_G", "BB"),
  .st_program("ST_G", "AA"),
  .st_program("ST_G", "ENGL", program_type = "First Minor")
)
cedar_degrees_st <- tibble::tibble(
  student_id = "ST_J", term = 202010L, graduation_status = "Awarded",
  degree = "BA", major_code = "HIST", major = "HIST", program_name = "History"
)

# ── ST02 — classification at the start of the term (ISSUES I92) ─────────────
# build_student_terms()'s student_classification: where the student stood
# when the term began, the end of their previous term at the same level, read
# from a report pulled after that term's grades (academic studies first). The
# class lists are pulled 2021-02-15, graded for 202010 and 202080 and not for
# 202110 or 202160, except ST2_E's 202010 list, pulled 2020-03-01 before its
# grades. Academic studies' 202010 pull is after its grades (term credits on
# the row); its 202080 pull (2020-11-06) and 202110 pull are before theirs.
#
#   student  terms                              student_classification (source)
#   ST2_A    202010 first-time, 202080,         NA (first_term_first_time); "Freshman, 1st Yr, 2nd Sem",
#            202110, 202160                     academic studies' end of 202010 over the
#                                               class list's "1st Sem"; "Sophomore, 2nd Yr",
#                                               the class list's end of 202080, academic
#                                               studies' pull being before its grades;
#                                               NA (previous_term_ungraded)
#   ST2_B    202080 new transfer, 202110        NA (first_term_transfer); "Junior, 3rd Yr"
#   ST2_C    202080, 202110, class list only    NA (no_earlier_term); "Sophomore, 2nd Yr"
#   ST2_D    202010 UG senior, 202080 GR        NA (no_earlier_term) both: the senior term
#                                               is another level's
#   ST2_E    202010 pulled before its grades,   NA (no_earlier_term); NA
#            202080                             (previous_term_ungraded), though the other
#                                               students' 202010 pull is graded
cedar_registrations_st02 <- dplyr::bind_rows(
  .st_row("ST2_A", 202010L, "HIST 1110", "RE", "A", classification = "Freshman, 1st Yr, 1st Sem"),
  .st_row("ST2_A", 202080L, "HIST 2110", "RE", "B"),
  .st_row("ST2_A", 202110L, "ENGL 1110", "RE"),
  .st_row("ST2_A", 202160L, "MATH 1215", "RE"),
  .st_row("ST2_B", 202080L, "HIST 2110", "RE", "A", classification = "Junior, 3rd Yr"),
  .st_row("ST2_B", 202110L, "ENGL 1110", "RE", classification = "Junior, 3rd Yr"),
  .st_row("ST2_C", 202080L, "HIST 2110", "RE", "A"),
  .st_row("ST2_C", 202110L, "ENGL 1110", "RE"),
  .st_row("ST2_D", 202010L, "HIST 1110", "RE", "A", classification = "Senior, 4th Yr"),
  .st_row("ST2_D", 202080L, "HIST 2110", "RE", "A", classification = "Graduate") %>%
    dplyr::mutate(student_level = "GR"),
  .st_row("ST2_E", 202010L, "HIST 1110", "RE", as_of = "2020-03-01"),
  .st_row("ST2_E", 202080L, "HIST 2110", "RE", "B")
)
cedar_programs_st02 <- dplyr::bind_rows(
  .st_program("ST2_A", "HIST", term = 202010L, classification = "Freshman, 1st Yr, 2nd Sem",
              population = "First Time Freshman", sem_earned = 15),
  .st_program("ST2_A", "HIST", term = 202080L, classification = "Freshman, 1st Yr, 2nd Sem",
              as_of = "2020-11-06"),
  .st_program("ST2_A", "HIST", term = 202110L),
  .st_program("ST2_B", "HIST", term = 202080L, classification = "Junior, 3rd Yr",
              population = "New Transfer", as_of = "2020-11-06"),
  .st_program("ST2_B", "HIST", term = 202110L, classification = "Junior, 3rd Yr")
)

# ── RP01 — next-term return: one definition for persistence and retention ───
# Fixture for next_term_persistence() / get_course_persistence() and their
# agreement with get_retention_trend() (ISSUES.md I17).
#
# "Returned next term" means registered anywhere at UNM in the next fall or
# spring, OR graduated between the course term and that term. The persistence
# table once counted any class-list row (so an early drop next term "returned")
# and treated graduates as leaving, which made capstones read ~2% returned on
# the same page that said ~92% retained.
#
# HIST 499 at ABQ. Spring 2020 (202010) anchors; next regular term Fall 2020.
#
#   student   HIST 499 outcome        afterwards                      returned?
#   RP_GRAD   202010 A               degree 202060, no later rows    yes (graduated)
#   RP_BACK   202010 B               registered 202080               yes
#   RP_DROP   202010 B               only an early drop (DR) 202080  no
#   RP_GONE   202010 C               nothing                         no
#   RP_REP    202010 A, 202080 A     registered 202080 and 202110    yes, both anchors
#   RP_FAIL   202010 F               registered 202080               yes
#   RP_EDROP  202010 early drop (DR) registered 202080               yes
#
# Pinned, with no data edges (observation through 202110):
#   pass       6 anchors (RP_REP twice), 4 returned -> 0.667
#   fail       1 anchor, 1 returned
#   early drop 1 anchor, 1 returned
#   Registered anchors (pass + fail) by term: 202010 n=6, 4 returned;
#   202080 n=1 (RP_REP), 1 returned -- exactly get_retention_trend()'s ret_1.
# The old definition gave pass 4 of 5 distinct students (RP_DROP "returned",
# RP_GRAD did not, RP_REP counted once below and twice above).

cedar_registrations_rp <- dplyr::bind_rows(
  .mc_row("RP_GRAD",  202010, "HIST 499", "ABQ", "HIST", "A",  "RP_I1"),
  .mc_row("RP_BACK",  202010, "HIST 499", "ABQ", "HIST", "B",  "RP_I1"),
  .mc_row("RP_DROP",  202010, "HIST 499", "ABQ", "HIST", "B",  "RP_I1"),
  .mc_row("RP_GONE",  202010, "HIST 499", "ABQ", "HIST", "C",  "RP_I1"),
  .mc_row("RP_REP",   202010, "HIST 499", "ABQ", "HIST", "A",  "RP_I1"),
  .mc_row("RP_FAIL",  202010, "HIST 499", "ABQ", "HIST", "F",  "RP_I1"),
  .mc_row("RP_EDROP", 202010, "HIST 499", "ABQ", "HIST", NA_character_, "RP_I1") %>%
    dplyr::mutate(registration_status_code = "DR", registration_status = "Dropped"),
  # Fall 2020
  .mc_row("RP_BACK",  202080, "HIST 300", "ABQ", "HIST", "A",  "RP_I2"),
  .mc_row("RP_DROP",  202080, "HIST 300", "ABQ", "HIST", NA_character_, "RP_I2") %>%
    dplyr::mutate(registration_status_code = "DR", registration_status = "Dropped"),
  .mc_row("RP_REP",   202080, "HIST 499", "ABQ", "HIST", "A",  "RP_I1"),
  .mc_row("RP_FAIL",  202080, "HIST 300", "ABQ", "HIST", "B",  "RP_I2"),
  .mc_row("RP_EDROP", 202080, "HIST 300", "ABQ", "HIST", "B",  "RP_I2"),
  # Spring 2021
  .mc_row("RP_REP",   202110, "HIST 300", "ABQ", "HIST", "A",  "RP_I2")
)

cedar_degrees_rp <- tibble::tibble(
  degree_id = "RPDEG1", student_id = "RP_GRAD", term = 202060L,
  degree = "BA", program_name = "History", department = "HIST",
  dept_code = "HIST", graduation_status = "Awarded", campus = "ABQ"
)


# ── GG01 — Gen Ed uptake among a department's readable graduates ─────────────
# Fixture for R/cones/gen-ed-grads.R and get_gen_ed_grad_profile().
#
# The whole point of that cone is WHO IT EXCLUDES, so the fixture is built around
# the three exclusion paths, not around the happy one. Data window is 201980
# (the earliest term in cedar_registrations_gg) through 202410.
#
#   student   first term  degree              in cohort?
#   GG_IN1    202080      LING 202410 Awarded   yes
#   GG_IN2    202080      LING 202410 Awarded   yes
#   GG_IN3    202110      LING 202410 Awarded   yes — took NO gen ed (a zero, not a gap)
#   GG_TRUNC  201980      LING 202410 Awarded   no  — first enrolled in the first data term
#   GG_PEND   202080      LING 202410 Pending   no  — not an awarded degree
#   GG_NOREC  (none)      LING 202410 Awarded   no  — no enrollment records at all
#   GG_OTHER  202080      PHIL 202410 Awarded  no  — graduated from another department
#
# So: n_awarded = 5 (LING dept AND Awarded — GG_PEND and GG_OTHER never reach the
#     count), n_no_records = 1, n_left_truncated = 1, n_cohort = 3. Those three
#     exclusion paths plus the cohort account for all 5.
#
# Gen Ed taken (real catalog courses, so gen_ed_course_lookup() matches):
#   ENGL 1120 (area 1)  GG_IN1 @202080, GG_IN2 @202080, GG_IN1 again @202110 (retake)
#   MATH 1350 (area 2)  GG_IN1 @202110, GG_IN2 @202180
#   HIST 1160 (area 5)  GG_IN1 @202180
#   ENGL 1120 GG_TRUNC @202080 and GG_PEND @202080 — excluded students' rows,
#             present so a leak in the cohort filter shows up as a wrong count.
#   LING 300    — not a gen ed course; present so the catalog filter is exercised.
#
# Pinned expectations (campus = "ABQ", min_n = 1):
#   by_course: ENGL 1120 n_students=2 pct=66.7 | MATH 1350 n_students=2 pct=66.7
#              HIST 1160 n_students=1 pct=33.3     (ENGL 1120 retake counts ONCE)
#   summary:   n_cohort=3, n_with_any=2, mean_courses=(3+2+0)/3=1.67,
#              median_courses=2, mean_areas=(3+2+0)/3 areas -> (3+2+0)/3 = 1.67
#              (GG_IN1 3 courses/3 areas, GG_IN2 2 courses/2 areas, GG_IN3 0/0)
#
# Credit bands (cedar_student_terms_gg) place GG_IN1's three gen ed
# courses in three different bands so the unm_credit_band x-axis has something
# to separate. Credits ENTERING each term = cumulative - that term's completed:
#   GG_IN1 202080: 0     -> band 1 (0-30)
#   GG_IN1 202110: 45    -> band 2 (31-60)
#   GG_IN1 202180: 95    -> band 4 (91-120)

.gg_row <- function(sid, term, course, dept = "LING", campus = "ABQ") {
  tibble::tibble(
    enrollment_id = paste0("GG-", sid, "-", term, "-", gsub(" ", "", course)),
    section_id    = paste0("GGSEC-", gsub(" ", "", course), "-", term),
    student_id    = sid,
    term          = as.integer(term),
    subject_course = course,
    subject_code  = sub(" .*", "", course),
    course_title  = course,
    campus        = campus,
    college       = "ARTS",
    department    = dept,
    registration_status_code = "RE",
    registration_status      = "Registered",
    final_grade   = "A",
    credits       = 3,
    level         = "lower",
    student_level = "UG",
    student_classification = "Freshman",
    term_type     = dplyr::case_when(term %% 100 == 10 ~ "spring",
                                     term %% 100 == 60 ~ "summer",
                                     TRUE ~ "fall"),
    major_code    = "LING",
    student_college = "ARTS",
    student_campus  = campus,
    as_of_date    = as.Date("2024-01-01")
  )
}

cedar_registrations_gg <- dplyr::bind_rows(
  # GG_TRUNC is the only student in 201980, which is what makes 201980 the first
  # term in the window and makes GG_TRUNC left-truncated.
  .gg_row("GG_TRUNC", 201980, "ENGL 1120", "ENGL"),
  .gg_row("GG_TRUNC", 202080, "ENGL 1120", "ENGL"),

  .gg_row("GG_IN1",   202080, "ENGL 1120", "ENGL"),
  .gg_row("GG_IN1",   202080, "LING 300"),
  .gg_row("GG_IN1",   202110, "ENGL 1120", "ENGL"),   # retake — counts once
  .gg_row("GG_IN1",   202110, "MATH 1350", "MATH"),
  .gg_row("GG_IN1",   202180, "HIST 1160", "HIST"),

  .gg_row("GG_IN2",   202080, "ENGL 1120", "ENGL"),
  .gg_row("GG_IN2",   202180, "MATH 1350", "MATH"),

  .gg_row("GG_IN3",   202110, "LING 300"),              # no gen ed at all

  .gg_row("GG_PEND",  202080, "ENGL 1120", "ENGL"),
  .gg_row("GG_OTHER", 202080, "ENGL 1120", "ENGL"),

  # A course taken AFTER graduation. Must not be counted — the degree these
  # numbers describe was already conferred.
  .gg_row("GG_IN2",   202480, "HIST 1160", "HIST")
)

cedar_degrees_gg <- tibble::tibble(
  degree_id   = paste0("GGDEG", 1:7),
  student_id  = c("GG_IN1", "GG_IN2", "GG_IN3", "GG_TRUNC",
                  "GG_PEND", "GG_NOREC", "GG_OTHER"),
  term        = 202410L,
  dept_code   = c(rep("LING", 6), "PHIL"),
  department  = c(rep("LING", 6), "PHIL"),
  graduation_status = c("Awarded", "Awarded", "Awarded", "Awarded",
                        "Pending", "Awarded", "Awarded"),
  degree      = "BA",
  degree_abbr = "BA",
  # Gen Ed is an undergraduate requirement, so the cohort builder filters on
  # award_category by default. All GG01 degrees are baccalaureate; the graduate
  # case is exercised by its own test.
  award_category = "Baccalaureate Degree",
  major_code  = c(rep("LING", 6), "PHIL"),
  campus      = "ABQ"
)

# The credit columns of cedar_student_terms, one row per enrolled term:
# cumulative_* is through the END of the term, so credits entering the term
# are cumulative minus that term's own completed credits. timeline_valid is
# the table's flag, set over the whole data: GG_TRUNC's first term is the
# first term in the data (201980), so their running total is unreadable.
# Carries the description columns get_gen_ed_grad_cohort() reads too
# (classification_source, enrolled): every GG student's first term is marked
# a first-time arrival, so entry standing is "first_time" throughout, and
# every later term starts as a Freshman.
cedar_student_terms_gg <- tibble::tribble(
  ~student_id, ~term,   ~completed_unm_credits, ~cumulative_completed_unm_credits, ~timeline_valid,
  "GG_IN1",    202080L,  3,   3,   TRUE,   # entering:  0 -> band 1
  "GG_IN1",    202110L,  6,   51,  TRUE,   # entering: 45 -> band 2
  "GG_IN1",    202180L,  3,   98,  TRUE,   # entering: 95 -> band 4
  "GG_IN2",    202080L,  3,   3,   TRUE,   # entering:  0 -> band 1
  "GG_IN2",    202180L,  3,   48,  TRUE,   # entering: 45 -> band 2
  "GG_IN2",    202480L,  3,   90,  TRUE,
  "GG_IN3",    202110L,  3,   3,   TRUE,
  "GG_TRUNC",  201980L,  3,   3,   FALSE,
  "GG_TRUNC",  202080L,  3,   6,   FALSE,
  "GG_PEND",   202080L,  3,   3,   TRUE,
  "GG_OTHER",  202080L,  3,   3,   TRUE
) %>%
  dplyr::group_by(student_id) %>%
  dplyr::mutate(
    classification_source = dplyr::if_else(term == min(term), "first_term_first_time", "previous_term"),
    student_classification = dplyr::if_else(term == min(term), NA_character_, "Freshman")) %>%
  dplyr::ungroup() %>%
  dplyr::mutate(enrolled = TRUE)


# ── CT01 — per-term credit position (credit-timeline.R) ─────────────────────
# Fixture for build_credit_timeline(): the position columns of
# cedar_student_terms, as build_student_terms() writes them. Built around the
# exact defect the branch exists to work around: the cumulative columns on
# cedar_programs are frozen at the pull, so `frozen_*` below is deliberately
# the SAME wrong number on every term row, while the class-list-derived series
# moves.
#
#   CT_A  starts 202080 (inside the window), 4 terms, 12 credits/term.
#         Transfer block = overall(45) - inst(15) = 30.
#         Entering credits: 30, 42, 54, 66.  After: 42, 54, 66, 78.
#   CT_B  starts 202010 = the FIRST term in the fixture data, so their earlier
#         coursework is invisible -> timeline_valid = FALSE on the table.
#   CT_C  no program record at all -> transfer block 0, total == unm.
#   CT_D  (ISSUES I125) two undergraduate terms from 202080, 12 credits each;
#         an undergraduate pull with the pair 24/84 (60 brought, attempted and
#         earned), then two later graduate pulls whose own pairs are 6/6 and
#         12/12. Read at UG the block is 60; read across every level the
#         middle of {60, 0, 0} would be 0. Read at GR it is 0.
#
# The frozen columns say 15/45 for CT_A at every term — the number they ended
# with — which is what makes lag() on them subtract zero.
#
# Earned (build_credit_timeline(opt$earned = TRUE)):
#   CT_A  completes 12, 12, 9, 12 (a 3-credit course failed in 202180).
#         Earned block = overall(70) - inst(45) = 25: 5 credits attempted
#         elsewhere were not earned.
#         Earned entering: 25, 37, 49, 58.  After: 37, 49, 58, 70.
#   CT_B  its program rows carry no earned pair: transfer_earned_known is
#         FALSE (0, "not recorded") while its attempted block is known.
#   CT_C  completes 9 then 6: earned entering 0, 9; after 9, 15.

cedar_student_terms_ct <- tibble::tribble(
  ~student_id, ~term,   ~attempted_unm_credits, ~cumulative_attempted_unm_credits, ~unm_credits_entering, ~timeline_valid, ~completed_unm_credits, ~cumulative_completed_unm_credits,
  "CT_A",      202080L,  12,  12,   0, TRUE,  12, 12,
  "CT_A",      202110L,  12,  24,  12, TRUE,  12, 24,
  "CT_A",      202180L,  12,  36,  24, TRUE,   9, 33,
  "CT_A",      202210L,  12,  48,  36, TRUE,  12, 45,
  "CT_B",      202010L,  12,  12,   0, FALSE, 12, 12,
  "CT_B",      202080L,  12,  24,  12, FALSE, 12, 24,
  "CT_C",      202080L,   9,   9,   0, TRUE,   9,  9,
  "CT_C",      202110L,   9,  18,   9, TRUE,   6, 15,
  "CT_D",      202080L,  12,  12,   0, TRUE,  12, 12,
  "CT_D",      202110L,  12,  24,  12, TRUE,  12, 24
)

cedar_programs_ct <- dplyr::bind_rows(
  tibble::tibble(
    student_id = rep(c("CT_A", "CT_B"), times = c(4, 2)),
    term = c(202080L, 202110L, 202180L, 202210L, 202010L, 202080L),
    student_level = "Undergraduate",
    # Frozen: the same totals on every row, as Academic Studies actually returns.
    inst_credits_attempted    = rep(c(48, 24), times = c(4, 2)),
    overall_credits_attempted = rep(c(78, 54), times = c(4, 2)),
    inst_credits_earned       = rep(c(45, NA), times = c(4, 2)),
    overall_credits_earned    = rep(c(70, NA), times = c(4, 2)),
    program_name = "Test Program"),
  # CT_D: one undergraduate pull, then two graduate pulls with their own pairs.
  tibble::tibble(
    student_id = "CT_D",
    term = c(202080L, 202110L, 202180L, 202210L),
    student_level = c("Undergraduate", "Undergraduate", "Graduate/GASM", "Graduate/GASM"),
    inst_credits_attempted    = c(24, 24, 6, 12),
    overall_credits_attempted = c(84, 84, 6, 12),
    inst_credits_earned       = c(24, 24, 6, 12),
    overall_credits_earned    = c(84, 84, 6, 12),
    program_name = "Test Program")
)


# ── MCC01 — per-term credits for the major-change fixtures ──────────────────
# detect_major_changes() no longer reads credit positions off cedar_programs;
# it takes them from the class-list series via build_credit_timeline(). This
# fixture supplies that series for CHANGER_A and CHANGER_B, and is built to
# reproduce the SAME decision-point figures the fixture's (unrealistically
# well-behaved) cumulative columns used to yield, so the assertions still mean
# what they meant:
#
#   CHANGER_A  terms 202010, 202080, 202110. Cumulative UNM attempted
#              100 -> 150 -> 185. prev_term = 202080, so the decision-point
#              figure is the position AFTER 202080 = 150 UNM, 180 total.
#   CHANGER_B  terms 202010, 202060, 202110. Cumulative 50 -> 75 -> 93.
#              prev_term = 202060, so 75 UNM, 105 total.
#
# Transfer block = 30 for both, recovered from the fixture's
# overall_credits_attempted - inst_credits_attempted gap.
# MCC_ANCHOR starts on 201980, the first term of the data, so the table marks
# their timeline invalid; the changers start on 202010, inside the window, so
# theirs are trustworthy. Were every row marked FALSE the credit averages
# would be empty.
cedar_student_terms_mcc <- tibble::tribble(
  ~student_id,      ~term,   ~attempted_unm_credits, ~cumulative_attempted_unm_credits, ~unm_credits_entering, ~timeline_valid,
  "MCC_ANCHOR",     201980L,  12,  12,    0, FALSE,
  "STU-CHANGER-A",  202010L, 100, 100,    0, TRUE,
  "STU-CHANGER-A",  202080L,  50, 150,  100, TRUE,
  "STU-CHANGER-A",  202110L,  35, 185,  150, TRUE,
  "STU-CHANGER-B",  202010L,  50,  50,    0, TRUE,
  "STU-CHANGER-B",  202060L,  25,  75,   50, TRUE,
  "STU-CHANGER-B",  202110L,  18,  93,   75, TRUE
)


# ── PCC01 — courses in the term before a major switch ────────────────────────
# Fixture for get_pre_change_courses() in R/cones/major-changes.R.
#
# That cone exists to separate "this course is common before a switch" from
# "this course is common, full stop", so the fixture is built around a course
# that only LOOKS interesting until you check the baseline.
#
# Six students in Pre Change Studies. Three switch out at 202110, which makes
# 202080 their prev_term — the last term on the old major, and the term the
# cone describes. Three never switch and supply the comparison terms.
#
#   term    PCC_S1/S2/S3 (switchers)        PCC_N1/N2/N3 (stayers)
#   202010  GEOG 100                         GEOG 100  (+ GEOG 250 for N1 only)
#   202080  GEOG 100, GEOG 250 (+260 for S1)  GEOG 100, GEOG 300
#   202110  GEOG 100, PHIL 400                GEOG 100, GEOG 350
#
#   GEOG 100 is the trap: every switcher was in it before switching (100%), and
#           so was everyone else in every other term (100%) — ratio 1.0.
#   GEOG 250 is the real signal: 100% before a switch against 1 of 12 other
#           terms — ratio 12.0.
#   GEOG 260 is the small cell: one switcher, so min_n = 2 must drop it.
#   GEOG 300/350 never occur before a switch and must not appear at all.
#
# Baseline terms = 12: all six students' 202010 terms, plus the three stayers
# at 202080 and 202110. The switchers' 202080 (prev_term) and 202110
# (change_term) are held out of the baseline on both sides.
#
# Pinned (min_n = 1): n_switches = 3, n_switches_with_courses = 3,
#   n_students = 3, n_baseline_terms = 12, 3 rows ordered GEOG 100, 250, 260.

cedar_registrations_pcc <- dplyr::bind_rows(
  # 202010 — everyone in GEOG 100; N1 is the only baseline sighting of GEOG 250
  .mc_row("PCC_S1", 202010, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_S2", 202010, "GEOG 100", "ABQ", "GES", "B"),
  .mc_row("PCC_S3", 202010, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_N1", 202010, "GEOG 100", "ABQ", "GES", "B"),
  .mc_row("PCC_N2", 202010, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_N3", 202010, "GEOG 100", "ABQ", "GES", "C"),
  .mc_row("PCC_N1", 202010, "GEOG 250", "ABQ", "GES", "B"),
  # 202080 — prev_term for the switchers
  .mc_row("PCC_S1", 202080, "GEOG 100", "ABQ", "GES", "B"),
  .mc_row("PCC_S2", 202080, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_S3", 202080, "GEOG 100", "ABQ", "GES", "C"),
  .mc_row("PCC_S1", 202080, "GEOG 250", "ABQ", "GES", "D"),
  .mc_row("PCC_S2", 202080, "GEOG 250", "ABQ", "GES", "F"),
  .mc_row("PCC_S3", 202080, "GEOG 250", "ABQ", "GES", "D"),
  .mc_row("PCC_S1", 202080, "GEOG 260", "ABQ", "GES", "C"),
  .mc_row("PCC_N1", 202080, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_N2", 202080, "GEOG 100", "ABQ", "GES", "B"),
  .mc_row("PCC_N3", 202080, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_N1", 202080, "GEOG 300", "ABQ", "GES", "A"),
  .mc_row("PCC_N2", 202080, "GEOG 300", "ABQ", "GES", "B"),
  .mc_row("PCC_N3", 202080, "GEOG 300", "ABQ", "GES", "A"),
  # 202110 — change_term for the switchers, held out of the baseline
  .mc_row("PCC_S1", 202110, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_S2", 202110, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_S3", 202110, "GEOG 100", "ABQ", "GES", "B"),
  .mc_row("PCC_S1", 202110, "PHIL 400", "ABQ", "PHIL", "A"),
  .mc_row("PCC_S2", 202110, "PHIL 400", "ABQ", "PHIL", "B"),
  .mc_row("PCC_S3", 202110, "PHIL 400", "ABQ", "PHIL", "A"),
  .mc_row("PCC_N1", 202110, "GEOG 100", "ABQ", "GES", "B"),
  .mc_row("PCC_N2", 202110, "GEOG 100", "ABQ", "GES", "A"),
  .mc_row("PCC_N3", 202110, "GEOG 100", "ABQ", "GES", "B"),
  .mc_row("PCC_N1", 202110, "GEOG 350", "ABQ", "GES", "A"),
  .mc_row("PCC_N2", 202110, "GEOG 350", "ABQ", "GES", "B"),
  .mc_row("PCC_N3", 202110, "GEOG 350", "ABQ", "GES", "A")
)

.pcc_program_row <- function(sid, term, program, dept) {
  tibble::tibble(
    student_id = sid, term = as.integer(term),
    program_type = "Major", program_name = program,
    major_code = dept, student_college = "ARTS", student_campus = "ABQ",
    dept_code = dept, is_pre_major = FALSE,
    student_level = "Undergraduate", degree = "BA",
    student_population = "Continuing Student", residency = "Resident",
    academic_standing = "Good Standing",
    inst_gpa = 3.0, inst_credits_attempted = 30L
  )
}

cedar_programs_pcc <- dplyr::bind_rows(
  lapply(c("PCC_S1", "PCC_S2", "PCC_S3"), function(sid) dplyr::bind_rows(
    .pcc_program_row(sid, 202010, "Pre Change Studies", "GES"),
    .pcc_program_row(sid, 202080, "Pre Change Studies", "GES"),
    .pcc_program_row(sid, 202110, "Other Major",        "PHIL")
  )),
  lapply(c("PCC_N1", "PCC_N2", "PCC_N3"), function(sid) dplyr::bind_rows(
    .pcc_program_row(sid, 202010, "Pre Change Studies", "GES"),
    .pcc_program_row(sid, 202080, "Pre Change Studies", "GES"),
    .pcc_program_row(sid, 202110, "Pre Change Studies", "GES")
  ))
)

cedar_population_pcc <- tibble::tibble(
  student_id = c("PCC_S1", "PCC_S2", "PCC_S3", "PCC_N1", "PCC_N2", "PCC_N3"),
  population_label = "Pre Change Studies"
)


# ── IDS01 — student ID spaces across tables ──────────────────────────────────
# Fixture for check_student_id_integrity() in R/cones/data-integrity.R.
#
# The cone has to tell two things apart that both produce a low overall match
# rate, so the fixture contains one of each:
#
#   SPLIT      a table whose older terms were hashed in a different ID space.
#              Joins perfectly in the recent term, not at all in the old ones.
#              This is the real defect (ISSUES.R I1 in production).
#   PARTIAL    a table covering a wider population — applicants who never
#              enrolled. Matches partway in EVERY term and never zero. Must NOT
#              be reported as split.
#
# Spine (ids_spine): students S1..S4, terms 202410 and 202480.
#
#   table          202410                      202480              verdict
#   ids_clean      S1..S4     (4/4 full)       S1..S4  (4/4)       consistent
#   ids_split      X1,X2      (0/2 none)       S1,S2   (2/2)       split
#   ids_partial    S1,P1      (1/2 partial)    S2,P2   (1/2)       partial->consistent
#   ids_orphan     X3,X4      (0/2 none)       X5,X6   (0/2)       no overlap
#   ids_ahead      S3,P3      (1/2 partial)    202510: P4,P5 (0/2,  consistent
#                                              a term the spine does not hold:
#                                              unjudged)
#
# ids_ahead is an applicants table with an entering term nobody has registered
# for yet. Judged like any other term, its zero would read as a second ID space
# and stop a good refresh; it is "unjudged" and counts toward no verdict.
#
# Pinned: n_tables_split = 1 (ids_split only). ids_orphan is "no overlap", which
# is deliberately NOT called split — every term failing is as consistent with a
# separate population as with a bad hash, and the cone must not guess.

.ids_row <- function(ids, term) {
  tibble::tibble(student_id = ids, term = as.integer(term))
}

cedar_ids_spine <- dplyr::bind_rows(
  .ids_row(c("S1", "S2", "S3", "S4"), 202410),
  .ids_row(c("S1", "S2", "S3", "S4"), 202480)
)

cedar_ids_clean <- dplyr::bind_rows(
  .ids_row(c("S1", "S2", "S3", "S4"), 202410),
  .ids_row(c("S1", "S2", "S3", "S4"), 202480)
)

cedar_ids_split <- dplyr::bind_rows(
  .ids_row(c("X1", "X2"), 202410),
  .ids_row(c("S1", "S2"), 202480)
)

cedar_ids_partial <- dplyr::bind_rows(
  .ids_row(c("S1", "P1"), 202410),
  .ids_row(c("S2", "P2"), 202480)
)

cedar_ids_orphan <- dplyr::bind_rows(
  .ids_row(c("X3", "X4"), 202410),
  .ids_row(c("X5", "X6"), 202480)
)

cedar_ids_ahead <- dplyr::bind_rows(
  .ids_row(c("S3", "P3"), 202410),
  .ids_row(c("P4", "P5"), 202510)
)


# ── EC-10 — concurrent declared-program membership ───────────────────────────
# Separate from the base population so existing cohort counts remain stable.
# A/E hold History and English in different terms; they never qualify together.
# B has History in three terms, English in two, and Medieval Studies in two:
#   major + minor qualifies in 202010/202080; all three only in 202080.
# C exercises second major/minor and third concentration, plus an extract duplicate.
# D exercises OR within each selection and a second concentration.
# E moves from ABQ to EA; F is EA only; G belongs to BUS rather than ARTS.
# Missing student IDs/terms cannot establish simultaneous membership.
# Majors and minors carry UNM's program code (HIST, ENGL, ANTH, PSY), which
# Headcount selects on; a concentration has none, as in the real export.
.hc_program_row <- function(sid, term, type, name, dept,
                            campus = "ABQ", college = "ARTS",
                            code = unname(c(History = "HIST", English = "ENGL",
                                            Anthropology = "ANTH", Psychology = "PSY")[name])) {
  tibble::tibble(
    student_id = sid, term = as.integer(term), student_campus = campus,
    student_college = college, student_level = "Undergraduate", degree = "BA",
    program_type = type, program_name = name, dept_code = dept,
    major_code = if (grepl("Concentration", type)) NA_character_ else code
  )
}

cedar_programs_concurrent <- dplyr::bind_rows(
  .hc_program_row("EC10-A", 202010, "Major", "History", "HIST"),
  .hc_program_row("EC10-A", 202080, "First Minor", "English", "ENGL"),
  .hc_program_row("EC10-B", 202010, "Major", "History", "HIST"),
  .hc_program_row("EC10-B", 202010, "First Minor", "English", "ENGL"),
  .hc_program_row("EC10-B", 202080, "Major", "History", "HIST"),
  .hc_program_row("EC10-B", 202080, "First Minor", "English", "ENGL"),
  .hc_program_row("EC10-B", 202080, "First Concentration", "Medieval Studies", "HIST"),
  .hc_program_row("EC10-B", 202110, "Major", "History", "HIST"),
  .hc_program_row("EC10-B", 202110, "First Concentration", "Medieval Studies", "HIST"),
  .hc_program_row("EC10-C", 202010, "Second Major", "History", "HIST"),
  .hc_program_row("EC10-C", 202010, "Second Major", "History", "HIST"),
  .hc_program_row("EC10-C", 202010, "Second Minor", "English", "ENGL"),
  .hc_program_row("EC10-C", 202010, "Third Concentration", "Medieval Studies", "HIST"),
  .hc_program_row("EC10-D", 202010, "Major", "Anthropology", "ANTH"),
  .hc_program_row("EC10-D", 202010, "First Minor", "Psychology", "PSYC"),
  .hc_program_row("EC10-D", 202010, "Second Concentration", "Archaeology", "ANTH"),
  .hc_program_row("EC10-E", 202010, "Major", "History", "HIST"),
  .hc_program_row("EC10-E", 202080, "First Minor", "English", "ENGL", campus = "EA"),
  .hc_program_row("EC10-F", 202010, "Major", "History", "HIST", campus = "EA"),
  .hc_program_row("EC10-F", 202010, "First Minor", "English", "ENGL", campus = "EA"),
  .hc_program_row("EC10-G", 202010, "Major", "History", "HIST", college = "BUS"),
  .hc_program_row("EC10-G", 202010, "First Minor", "English", "ENGL", college = "BUS"),
  .hc_program_row("EC10-UNKNOWN", NA, "Major", "History", "HIST"),
  .hc_program_row("EC10-UNKNOWN", NA, "First Minor", "English", "ENGL"),
  .hc_program_row(NA_character_, 202010, "Major", "History", "HIST"),
  .hc_program_row(NA_character_, 202010, "First Minor", "English", "ENGL")
)

# ── EC-11 — Regstats comparisons before each observed term ───────────────────
# SOCI 100, ABQ/full-term, fall: census 44,64,100,10; early drops 2,6,18,0;
# late drops 4,8,20,0. At 202080: census mean=54, population SD=10,
# early-drop mean=4/SD=2, late-drop mean=6/SD=2. Capacity is 100 throughout,
# giving historical fill mean=.54/SD=.10 and one prior term at/above .60.
# Later 202180, the other campus, half-term, and spring cannot affect 202080.
# SOCI 101 dips; 102 has flat history; 103 has one prior term; 104 has none.
# Each count is expanded into actual registered/early-drop/late-drop class-list
# rows; section snapshots retain the registered (post-drop) count as independent
# DESR context while saturation uses the class-list census numerator.
# Status dates: all but the last two RE rows predate first day; half of early
# drops occur after first day; late drops occur later. At 202080, SOCI 100 ABQ
# full-term first day = 78 + 9 + 20 = 107, versus census 100 and final 80;
# half-term first day = 28, and online = 58. Their counts must never be pooled.
.rs_history <- tibble::tribble(
  ~course,    ~campus, ~part_term, ~term,   ~registered, ~early, ~late,
  "SOCI 100", "ABQ", "1", 201880L, 40L,  2L,  4L,
  "SOCI 100", "ABQ", "1", 201980L, 56L,  6L,  8L,
  "SOCI 100", "ABQ", "1", 202080L, 80L, 18L, 20L,
  "SOCI 100", "ABQ", "1", 202180L, 10L,  0L,  0L,
  "SOCI 100", "ABQ", "1", 202010L,140L, 40L, 40L,
  "SOCI 100", "EA",  "1", 201880L,  5L,  0L,  0L,
  "SOCI 100", "EA",  "1", 201980L, 10L,  0L,  0L,
  "SOCI 100", "EA",  "1", 202080L, 60L,  0L,  0L,
  "SOCI 100", "ABQ", "1H",201880L, 10L,  0L,  0L,
  "SOCI 100", "ABQ", "1H",201980L, 20L,  0L,  0L,
  "SOCI 100", "ABQ", "1H",202080L, 30L,  0L,  0L,
  "SOCI 101", "ABQ", "1", 201880L, 80L,  0L,  0L,
  "SOCI 101", "ABQ", "1", 201980L, 60L,  0L,  0L,
  "SOCI 101", "ABQ", "1", 202080L, 10L,  0L,  0L,
  "SOCI 101", "ABQ", "1", 202180L,110L,  0L,  0L,
  "SOCI 102", "ABQ", "1", 201880L, 20L,  0L,  0L,
  "SOCI 102", "ABQ", "1", 201980L, 20L,  0L,  0L,
  "SOCI 102", "ABQ", "1", 202080L, 60L,  0L,  0L,
  "SOCI 103", "ABQ", "1", 201980L, 20L,  0L,  0L,
  "SOCI 103", "ABQ", "1", 202080L, 60L,  0L,  0L,
  "SOCI 104", "ABQ", "1", 202080L, 60L,  0L,  0L
)
cedar_registrations_regstats <- dplyr::bind_rows(lapply(seq_len(nrow(.rs_history)), function(i) {
  row <- .rs_history[i, ]
  statuses <- rep(c("RE", "DR", "DW"), c(row$registered, row$early, row$late))
  .mc_row(paste0("EC11-", i, "-", seq_along(statuses)), row$term, row$course,
           row$campus, "SOCI") %>%
    dplyr::mutate(part_term = row$part_term, registration_status_code = statuses,
                  registration_status = dplyr::case_when(
                    statuses == "RE" ~ "Registered", TRUE ~ "Drop"),
                  registration_date = as.Date(paste0(row$term %/% 100, "-01-15")) +
                    dplyr::case_when(statuses == "RE" & dplyr::row_number() <= row$registered - 2L ~ -10L,
                      statuses == "RE" ~ 5L,
                      statuses == "DR" & dplyr::row_number() <= row$registered + row$early %/% 2L ~ -3L,
                      statuses == "DR" ~ 7L, TRUE ~ 50L),
                  as_of_date = as.Date("2022-01-15"),
                  crn = paste0("EC11-", i), section_id = paste0("EC11-", i))
}))
cedar_sections_regstats <- dplyr::bind_rows(lapply(seq_len(nrow(.rs_history)), function(i) {
  row <- .rs_history[i, ]
  # Reuse the full schema of an ordinary non-crosslisted section, with explicit
  # identities and enrollment/capacity for this designed history.
  cedar_sections %>% dplyr::filter(section_id == "S10001") %>%
    dplyr::mutate(section_id = paste0("EC11-", i), crn = paste0("EC11-", i),
      term = row$term, term_type = ifelse(row$term %% 100 == 80, "fall", "spring"),
      subject = "SOCI", course_number = sub(".* ", "", row$course),
      subject_course = row$course, course_title = row$course, department = "SOCI",
      campus = row$campus, part_term = row$part_term,
      enrolled = row$registered, total_enrl = row$registered,
      capacity = 100L, available = 100L - row$registered,
      start_date = as.Date(paste0(row$term %/% 100, "-01-15")),
      # Census three weeks after the first day; every term's is before the
      # 2022-01-15 pull, so each count is its census.
      census1 = start_date + 21L,
      end_date = as.Date(paste0(row$term %/% 100, "-12-15")),
      as_of_date = as.Date("2022-01-15"))
}))

# EC-11b — Course planning history has unmatched, missing-capacity and cancelled
# offerings in addition to EC-11's multi-campus/session, small-cell and >125%
# fill examples. A zero-classlist match is unknown, never zero enrollment.
cedar_sections_course_history <- cedar_sections_regstats %>%
  dplyr::mutate(status = ifelse(subject_course == "SOCI 102" & term == 202080L, "C", status),
    available = ifelse(subject_course == "SOCI 103" & term == 202080L, NA_real_, available))
cedar_registrations_course_history <- cedar_registrations_regstats %>%
  dplyr::filter(!(subject_course == "SOCI 104" & term == 202080L)) %>%
  # One undated status withholds the entire first-day group, not a partial count.
  dplyr::mutate(registration_date = dplyr::if_else(subject_course == "SOCI 101" &
    term == 201980L & student_id == "EC11-13-1", as.Date(NA), registration_date))
# SOCI 101 has one extra active section without any class-list rows. A match
# for its other section must not make this partial numerator look complete.
cedar_sections_course_history <- dplyr::bind_rows(cedar_sections_course_history,
  cedar_sections_regstats %>% dplyr::filter(subject_course == "SOCI 101", term == 202080L) %>%
    dplyr::mutate(crn = "EC11B-NOMATCH", section_id = "EC11B-NOMATCH"))

# EC-11c (ISSUES.md I28) — a session that had not begun when the class list was
# pulled. SOCI 100 ABQ 202180 keeps its EC-11 full-term section (10 registered,
# begun 2021-01-15; first day 8, the last two having registered after it) and
# gains a second-half section of 30 that begins 2022-03-01, after the
# 2022-01-15 pull. Every row is dated, so the course's first day is pending,
# not undated: unknown, with the begun session's 8 as a lower bound.
.ec11c_full_term <- function(df) {
  dplyr::filter(df, subject_course == "SOCI 100", campus == "ABQ", term == 202180L)
}
cedar_sections_pending_session <- dplyr::bind_rows(
  .ec11c_full_term(cedar_sections_regstats),
  .ec11c_full_term(cedar_sections_regstats) %>%
    dplyr::mutate(section_id = "EC11C-2H", crn = "EC11C-2H", part_term = "2H",
                  enrolled = 30L, total_enrl = 30L, capacity = 30L, available = 0L,
                  start_date = as.Date("2022-03-01"), census1 = as.Date("2022-03-22"),
                  end_date = as.Date("2022-05-01"))
)
cedar_registrations_pending_session <- dplyr::bind_rows(
  .ec11c_full_term(cedar_registrations_regstats),
  .mc_row(paste0("EC11C-", 1:30), 202180, "SOCI 100", "ABQ", "SOCI") %>%
    dplyr::mutate(part_term = "2H", registration_status = "Registered",
                  registration_date = as.Date("2022-01-10"),
                  as_of_date = as.Date("2022-01-15"),
                  crn = "EC11C-2H", section_id = "EC11C-2H")
)

# ── EC-12 — Roadblocks first eligible student/course/campus observations ────
cedar_registrations_roadblocks <- dplyr::bind_rows(
  .mc_row(paste0("RB_P", sprintf("%02d", 1:10)), 202010, "ECON 100", "ABQ", "ECON",
          c(rep("A", 5), rep("F", 5))),
  .mc_row(paste0("RB_B", sprintf("%02d", 1:10)), 202010, "ECON 100", "ABQ", "ECON",
          c(rep("A", 5), rep("F", 5))),
  .mc_row(c("RB_P01", "RB_P02", "RB_P03", "RB_P04", "RB_B01", "RB_B02", "RB_B03",
            "RB_B06", "RB_B07", "RB_B08"), 202080, "PHIL 100", "ABQ", "PHIL"),
  # A repeat itself is evidence of return, regardless of its later outcome.
  .mc_row(c("RB_P06", "RB_P01", "RB_B06", "RB_P11"), 202080, "ECON 100", "ABQ", "ECON",
          c("A", "F", "A", "A")),
  .mc_row("RB_P02", 202010, "ECON 100", "ABQ", "ECON", "B"),
  .mc_row(rep("RB_P11", 2), 202010, "ECON 100", "ABQ", "ECON", c("A", "F")),
  # Delivered at Gallup to an Albuquerque-home student: one home campus per
  # student-term, as the student-term table requires; the course campus differs.
  .mc_row("RB_P06", 202010, "ECON 100", "GA", "ECON", "A") %>%
    dplyr::mutate(student_campus = "ABQ"),
  .mc_row(NA_character_, 202010, "ECON 100", "ABQ", "ECON", "F"),
  .mc_row("RB_P12", 202180, "ECON 100", "ABQ", "ECON", "F"),
  .mc_row("RB_P13", 202110, "ECON 200", "ABQ", "ECON", "F")
)
cedar_degrees_roadblocks <- cedar_degrees[1, ] %>%
  dplyr::mutate(student_id = "RB_P10", term = 202010L)


# =============================================================================
# HP01 — health-professions programs for named population-group resolution
# =============================================================================
# See the HP01 block in the header for the design and what each pair proves.
# Deliberately separate from cedar_programs so no existing pinned count moves.
.hp_row <- function(ids, program_name, major_code, is_pre_major, dept_code) {
  tibble::tibble(
    student_id = ids,
    term = 202110L,
    program_type = "Major", program_name = program_name,
    major_code = major_code, student_college = "NURS",
    student_campus = "ABQ", dept_code = dept_code,
    is_pre_major = is_pre_major, student_level = "UG", degree = "BS",
    student_population = "Continuing", residency = "Resident",
    academic_standing = "Good", inst_gpa = 3.0, inst_credits_attempted = 15,
    program_id = paste0("HP-PROG-", ids),
    program_classification = "Major", student_classification = "Sophomore",
    college_code = "NU", overall_credits_attempted = 15,
    overall_credits_earned = 15, pell_eligible = FALSE, first_gen = FALSE,
    ipeds_race = "White", gender = "F", time_status = "Full-time",
    as_of_date = as.Date("2021-01-13")
  )
}

cedar_programs_hp <- dplyr::bind_rows(
  # Same name, different code: FRAD is reached through its leads_to.
  .hp_row(c("HP_RADS_1", "HP_RADS_2"), "Radiologic Sciences", "RADS", FALSE, "RADS"),
  .hp_row(c("HP_FRAD_1", "HP_FRAD_2", "HP_FRAD_3"), "Radiologic Sciences", "FRAD", TRUE, "FRAD"),
  # Same name AND a leads_to in programs.csv: the leads_to joins them.
  .hp_row(c("HP_NURS_1", "HP_NURS_2"), "Nursing", "NURS", FALSE, "NURS"),
  .hp_row(c("HP_FNRS_1", "HP_FNRS_2", "HP_FNRS_3", "HP_FNRS_4"), "Nursing", "FNRS", TRUE, "NURS"),
  # Drifted name; FMDL leads to MEDL, so the drift costs nothing.
  .hp_row(c("HP_MEDL_1", "HP_MEDL_2"), "Medical Laboratory Sciences", "MEDL", FALSE, "MEDL"),
  .hp_row(c("HP_FMDL_1", "HP_FMDL_2"), "Medical Laboratory Science", "FMDL", TRUE, "FMDL"),
  # The same drift with NO registry entry: unreachable by either mechanism, and
  # therefore something the audit has to surface rather than quietly lose.
  .hp_row(c("HP_XRAD_1", "HP_XRAD_2"), "Radiologic Science", "XRAD", TRUE, "XRAD"),
  # A declared variant Banner added under "Nursing" that no group lists.
  .hp_row("HP_XNUR_1", "Nursing", "XNUR", FALSE, "NURS"),
  # Control: never resolves into a health group.
  .hp_row(c("HP_BIOL_1", "HP_BIOL_2", "HP_BIOL_3"), "Biology", "BIOL", FALSE, "BIOL")
)


# =============================================================================
# HP02 — a pre-nursing population through its shared courses
# =============================================================================
# See the HP02 block in the header for the design and every pinned number.
# Programs: every student has a Nursing record in the newest term (202110), so
# the whole population is ongoing with no enrollment ceiling; P01 declares
# NURS there, the rest stay pre-majors (FNRS leads to NURS).
.hp2_ids <- function(nums) sprintf("HP2-P%02d", nums)
cedar_programs_hp2 <- dplyr::bind_rows(
  .hp_row(.hp2_ids(1:8), "Nursing", "FNRS", TRUE, "NURS") %>% dplyr::mutate(term = 202010L),
  .hp_row(.hp2_ids(2:8), "Nursing", "FNRS", TRUE, "NURS"),
  .hp_row(.hp2_ids(1), "Nursing", "NURS", FALSE, "NURS"),
  .hp_row(.hp2_ids(9:12), "Nursing", "FNRS", TRUE, "NURS") %>% dplyr::mutate(term = 202080L),
  .hp_row(.hp2_ids(9:12), "Nursing", "FNRS", TRUE, "NURS")
)

# Registrations: one section per course, term and part of term; status dates
# before the first class day except the drops, so the first-day count is the
# roster (a drop dated after the first day was present on it).
.hp2_reg <- function(sids, term, course, crn, grades = NA_character_, status = "RE",
                     status_date = as.Date("2019-12-01"), part_term = "1",
                     as_of = as.Date("2021-03-01")) {
  .mc_row(sids, term, course, "ABQ", sub(" .*", "", course), grades) %>%
    dplyr::mutate(
      registration_status_code = status,
      registration_status = dplyr::case_when(status == "RE" ~ "Registered", TRUE ~ "Drop"),
      registration_date = status_date,
      part_term = .env$part_term,
      as_of_date = as_of,
      crn = .env$crn, section_id = .env$crn,
      enrollment_id = paste0(.env$crn, "-", student_id)
    )
}
.hp2_n <- function(nums) sprintf("HP2-N%02d", nums)
cedar_registrations_hp2 <- dplyr::bind_rows(
  # Spring 2020, full term, 12 seats: twelve on the first day, two drops later.
  .hp2_reg(.hp2_ids(1:6), 202010L, "BIOL 1140", "HP2-B1140-SP20", c("A", "B", "B", "C", "F", "D")),
  .hp2_reg(.hp2_ids(7), 202010L, "BIOL 1140", "HP2-B1140-SP20", status = "DW",
           status_date = as.Date("2020-03-01")),
  .hp2_reg(.hp2_ids(8:9), 202010L, "BIOL 1140", "HP2-B1140-SP20", c("F", "B")),
  .hp2_reg(.hp2_ids(10), 202010L, "BIOL 1140", "HP2-B1140-SP20", status = "DR",
           status_date = as.Date("2020-01-20")),
  .hp2_reg(.hp2_n(1:2), 202010L, "BIOL 1140", "HP2-B1140-SP20", c("A", "F")),
  # Summer 2020, 20 seats: P05 retakes and passes.
  .hp2_reg(c(.hp2_ids(5), .hp2_n(3)), 202060L, "BIOL 1140", "HP2-B1140-SU20", c("B", "A"),
           status_date = as.Date("2020-05-01")),
  # Fall 2020, full term (30 seats) and a second-half section (10 seats).
  .hp2_reg(c(.hp2_ids(12), .hp2_n(4:5)), 202080L, "BIOL 1140", "HP2-B1140-FA20", c("B", "B", "C"),
           status_date = as.Date("2020-08-01")),
  .hp2_reg(c(.hp2_ids(6), .hp2_ids(11)), 202080L, "BIOL 1140", "HP2-B1140-FA20H", c("C", "F"),
           status_date = as.Date("2020-08-01"), part_term = "2H"),
  # Spring 2021, 12 seats, in progress at the pull: P07 retakes, no grades yet.
  .hp2_reg(c(.hp2_ids(7), .hp2_n(6)), 202110L, "BIOL 1140", "HP2-B1140-SP21",
           status_date = as.Date("2020-12-01")),
  # CHEM 1215: Fall 2020 and Spring 2021, 24 seats each.
  .hp2_reg(c(.hp2_ids(1:2), .hp2_n(4)), 202080L, "CHEM 1215", "HP2-C1215-FA20", c("A", "B", "B"),
           status_date = as.Date("2020-08-01")),
  .hp2_reg(.hp2_ids(3:4), 202110L, "CHEM 1215", "HP2-C1215-SP21",
           status_date = as.Date("2020-12-01")),
  # NUTR 2110: one taker.
  .hp2_reg(.hp2_ids(1), 202080L, "NUTR 2110", "HP2-N2110-FA20", "B",
           status_date = as.Date("2020-08-01"))
)

# Sections, from the ordinary section template: one active section per
# course-term-part, with the roster's registered count at the pull and the
# seats the header pins.
.hp2_sections <- tibble::tribble(
  ~crn,               ~term,   ~course,     ~part_term, ~capacity, ~enrolled, ~start_date,
  "HP2-B1140-SP20",   202010L, "BIOL 1140", "1",        12L,       10L,       "2020-01-13",
  "HP2-B1140-SU20",   202060L, "BIOL 1140", "1",        20L,        2L,       "2020-06-01",
  "HP2-B1140-FA20",   202080L, "BIOL 1140", "1",        30L,        3L,       "2020-08-17",
  "HP2-B1140-FA20H",  202080L, "BIOL 1140", "2H",       10L,        2L,       "2020-10-12",
  "HP2-B1140-SP21",   202110L, "BIOL 1140", "1",        12L,        2L,       "2021-01-19",
  "HP2-C1215-FA20",   202080L, "CHEM 1215", "1",        24L,        3L,       "2020-08-17",
  "HP2-C1215-SP21",   202110L, "CHEM 1215", "1",        24L,        2L,       "2021-01-19",
  "HP2-N2110-FA20",   202080L, "NUTR 2110", "1",        30L,        1L,       "2020-08-17"
)
cedar_sections_hp2 <- dplyr::bind_rows(lapply(seq_len(nrow(.hp2_sections)), function(i) {
  row <- .hp2_sections[i, ]
  cedar_sections %>% dplyr::filter(section_id == "S10001") %>%
    dplyr::mutate(section_id = row$crn, crn = row$crn,
      term = row$term,
      term_type = dplyr::case_when(row$term %% 100L == 10L ~ "spring",
                                   row$term %% 100L == 60L ~ "summer", TRUE ~ "fall"),
      subject = sub(" .*", "", row$course), course_number = sub(".* ", "", row$course),
      subject_course = row$course, course_title = row$course,
      department = sub(" .*", "", row$course),
      campus = "ABQ", part_term = row$part_term,
      enrolled = row$enrolled, total_enrl = row$enrolled,
      capacity = row$capacity, available = row$capacity - row$enrolled,
      start_date = as.Date(row$start_date),
      end_date = as.Date(row$start_date) + 100L,
      as_of_date = as.Date("2021-03-01"))
}))


# ── EC-13 — a department that owns more programs than the rollup threshold ───
# get_headcount() rolls a selection of more than 12 programs up to department
# totals, which is right for a college-wide explorer query and wrong for a
# single department's report: the program column disappears. LCL owns 14 in the
# real data, and its Dept Trends page failed. Separate table so the base
# population's pinned counts are unchanged.
cedar_programs_many_programs <- dplyr::bind_rows(lapply(seq_len(13), function(i) {
  .hc_program_row(sprintf("EC13-%02d", i), 202110, "Major",
                  sprintf("Language Program %02d", i), "LCLX")
}))


# ── EC-14 — each program's unit from programs.csv ───────────────────────────
# Raw Academic Studies rows for transform_programs(). The old department chain
# missed codes with no row in the old program map -- minors carry no Banner
# program code, so FPMD="PHRM" once sat in a list and changed nothing -- and
# named a department after any code it could not place. Read by the mapping
# files, a confirmed row decides the unit, anything else has none, and a
# concentration takes its primary major's unit.
academic_studies_program_units <- tibble::tibble(
  term_code = "202110", ID = c("EC14-A", "EC14-B", "EC14-C"),
  `Program Classification` = c("Doctoral", "Baccalaureate", "Baccalaureate"),
  Degree = c("Doctor of Pharmacy", "Bachelor of Arts", "Bachelor of Fine Arts"),
  `Student Classification` = c("Professional", "Senior", "Junior"),
  `Student Level` = c("Graduate/GASM", "Undergraduate", "Undergraduate"),
  `Student Campus` = "Albuquerque/Main",
  `Translated College` = c("College of Arts & Sciences", "College of Arts & Sciences",
                           "College of Fine Arts"),
  `Actual College` = c("College of Arts & Sciences", "College of Arts & Sciences",
                       "College of Fine Arts"),
  as_of_date = "2021-02-01",
  Major = c("Doctor of Pharmacy", "History", "Art"), `Major Code` = c("FPMD", "HIST", "ART"),
  `Program Code` = c("PHARMD-FPMD", "BA-HIST-AS", "BFA-ART-FA"),
  `First Minor` = c("Forensic Anthropology", "Art", NA),
  `First Minor Code` = c("FOAN", "ART", NA),
  `First Concentration` = c("Pre-Law", "Public Policy", "History")
)


# ── EC-16 — two departments' programs share a name ──────────────────────────
# UNM's branch pre-engineering program (ASPE) and the main-campus degree (ENG)
# are both called "Engineering". Scoping a department by program name credited
# ASPE with 231-246 Engineering graduate students every term. Separate table so
# the base population's pinned counts are unchanged.
cedar_programs_shared_name <- dplyr::bind_rows(
  .hc_program_row(c("EC16-E1", "EC16-E2", "EC16-E3"), 202110, "Major", "Engineering", "ENG",
                  college = "EN", code = "ENG"),
  .hc_program_row(c("EC16-B1", "EC16-B2"), 202110, "Major", "Engineering", "ASPE",
                  campus = "VA", college = "AD", code = "ASPE"),
  # An ENG minor, also "Engineering": ENG's to offer, never ASPE's.
  .hc_program_row("EC16-E1", 202110, "First Minor", "Engineering", "ENG",
                  college = "EN", code = "ENG")
)


# ── EC-15 — a student switches listings inside one crosslisted section ──────
# MATH 3750 (ARTS) shares one Spring 2021 ABQ section with CS 3750 (ENGR) and
# also runs a section of its own: the shape of MATH 375 / CS 375 in the real
# Spring and Fall 2026 data, where students dropped or waitlisted under CS and
# hold their seat under MATH in the same room. The CS rows come first, so a
# dedup left to data order keeps the drop and loses the seat.
#   Shared section: MATH 3750 RE x3, plus EC15-S1 (DR under CS, RS under MATH)
#     and EC15-S2 (WL under CS, RE under MATH) = 5 seats under MATH;
#     CS 3750 RE x4 plus EC15-C5, a late drop (DW).
#   MATH-only section: RE x2, plus early drops EC15-E1 and EC15-E2.
#   EC15-D1 dropped both codes in the shared section before classes began.
# From MATH 3750: listing MATH 3750 = 7 current / 7 census / 3 early drops;
#   listing CS 3750 = 4 current / 5 census / 2 early drops (S1, D1); all
#   listings = 11 current (DESR 5 + 4 + 2), 12 census, 3 early drops, 0
#   waitlisted. Data order gave 9 current, 4 early drops, 1 waitlisted.
#   Listed under both codes: S1 and S2 moved from CS to MATH; D1 dropped both.
# From CS 3750: the shared section only = 9 current, 10 census.
#
# First class day is 2021-01-19 for all three sections; the class list was
# pulled 2021-06-01, except S2's CS waitlist row, kept from a 2021-01-10 pull
# as real waitlists are. Status dates place each student on day one or not:
#   present — C1-C4, M1-M4 (registered 2020-11-02); S1 (dropped CS on
#     2021-01-21, so enrolled under CS that morning); S2 (registered under MATH
#     2020-12-15); C5 (late drop 2021-03-01); E2 (early drop 2021-01-22).
#   absent — M5 (added 2021-01-25); E1 and D1 (dropped before classes).
# From MATH 3750: first day 12, census 12, final 11. From CS 3750: first day 10.
# By listing: MATH 3750 6 (S1's MATH row is dated after day one), CS 3750 6.
.ec15_section <- function(template, sid, crn_id, course, college_code, dept,
                          n_enrolled, n_total, group, role) {
  cedar_sections %>%
    dplyr::filter(section_id == template) %>%
    dplyr::mutate(
      section_id = sid, crn = crn_id, term = 202110L, campus = "ABQ",
      subject = sub(" .*", "", course), course_number = sub(".* ", "", course),
      subject_course = course, course_title = course,
      college = college_code, department = dept,
      enrolled = n_enrolled, total_enrl = n_total,
      available = capacity - n_enrolled,
      crosslist_code = group, crosslist_group = group, crosslist_role = role,
      crosslist_primary = role %in% c("home", NA_character_),
      crosslist_partners = if (is.na(group)) NA_character_ else "CS 3750 / MATH 3750",
      crosslist_external = if (is.na(group)) NA else TRUE,
      start_date = as.Date("2021-01-19"), end_date = as.Date("2021-05-14")
    )
}
cedar_sections_xl_switch <- dplyr::bind_rows(
  .ec15_section("XL0101", "EC15-M1", "EC15M1", "MATH 3750", "ARTS", "MATH", 5L, 9L, "EC15", "home"),
  .ec15_section("XL0102", "EC15-C1", "EC15C1", "CS 3750", "ENGR", "CS", 4L, 9L, "EC15", "partner"),
  .ec15_section("XL0101", "EC15-M2", "EC15M2", "MATH 3750", "ARTS", "MATH", 2L, 2L,
                NA_character_, NA_character_)
)
.ec15_student <- function(ids, course, college_code, dept, crn_id, statuses,
                          status_dates) {
  .mc_row(ids, 202110L, course, "ABQ", dept) %>%
    dplyr::mutate(
      college = college_code, crn = crn_id, section_id = crn_id,
      registration_status_code = statuses,
      registration_date = as.Date(status_dates),
      # Waitlists survive from the last pull before classes began.
      as_of_date = as.Date(ifelse(statuses == "WL", "2021-01-10", "2021-06-01")),
      registration_status = dplyr::case_when(
        statuses %in% c("RE", "RS") ~ "Registered",
        statuses == "WL" ~ "Wait Listed",
        TRUE ~ "Drop"
      )
    )
}
cedar_registrations_xl_switch <- dplyr::bind_rows(
  .ec15_student(c(paste0("EC15-C", 1:4), "EC15-S1", "EC15-S2", "EC15-C5", "EC15-D1"),
                "CS 3750", "ENGR", "CS", "EC15C1",
                c(rep("RE", 4), "DR", "WL", "DW", "DR"),
                c(rep("2020-11-02", 4), "2021-01-21", "2020-12-01", "2021-03-01",
                  "2021-01-12")),
  .ec15_student(c(paste0("EC15-M", 1:3), "EC15-S1", "EC15-S2", "EC15-D1"),
                "MATH 3750", "ARTS", "MATH", "EC15M1",
                c("RE", "RE", "RE", "RS", "RE", "DR"),
                c(rep("2020-11-02", 3), "2021-01-21", "2020-12-15", "2021-01-12")),
  .ec15_student(c("EC15-M4", "EC15-M5", "EC15-E1", "EC15-E2"),
                "MATH 3750", "ARTS", "MATH", "EC15M2",
                c("RE", "RE", "DR", "DR"),
                c("2020-11-02", "2021-01-25", "2021-01-10", "2021-01-22"))
)

# -----------------------------------------------------------------------------
# RN01 — course codes that succeed one another (the course dimension, ADR-001
# step 4). See the header. Sections copy XL0101's shape; every row is a plain
# ABQ section with no crosslist.
# -----------------------------------------------------------------------------
.rn_section <- function(sid, crn_id, trm, course, title, lvl) {
  cedar_sections %>%
    dplyr::filter(section_id == "XL0101") %>%
    dplyr::mutate(
      section_id = sid, crn = crn_id, term = as.integer(trm), campus = "ABQ",
      subject = sub(" .*", "", course), course_number = sub(".* ", "", course),
      subject_course = course, course_title = title, level = lvl,
      # SOC maps to the SOCI unit, as UNM's subjects.csv maps a renamed subject.
      department = if (subject == "SOC") "SOCI" else subject, college = "ARTS",
      term_type = dplyr::case_when(term %% 100 == 10 ~ "spring", term %% 100 == 60 ~ "summer",
                                   TRUE ~ "fall"),
      enrolled = 2L, total_enrl = 2L, available = capacity - 2L,
      crosslist_code = NA_character_, crosslist_group = NA_character_,
      crosslist_role = NA_character_, crosslist_primary = TRUE,
      crosslist_partners = NA_character_, crosslist_external = NA
    )
}
cedar_sections_rn <- dplyr::bind_rows(
  .rn_section("RN01-S1",  "RN01A", 202010L, "SOC 371",   "Sociology of Education", "upper"),
  .rn_section("RN01-S2",  "RN01B", 202080L, "SOCI 371",  "Sociology of Education", "upper"),
  .rn_section("RN01-S3",  "RN01C", 202010L, "SOC 250",   "Social Problems",        "lower"),
  .rn_section("RN01-S4",  "RN01D", 202110L, "SOCI 2315", "Social Problems",        "lower"),
  .rn_section("RN01-S5",  "RN01E", 202010L, "HIST 320",  "Historiography",         "upper"),
  .rn_section("RN01-S6",  "RN01F", 202080L, "HIST 320",  "Historiography",         "upper"),
  .rn_section("RN01-S7",  "RN01G", 202110L, "HIST 3201", "Historiography",         "upper"),
  .rn_section("RN01-S8",  "RN01H", 202010L, "PHIL 150",  "Introduction to Logic",  "lower"),
  .rn_section("RN01-S9",  "RN01I", 202080L, "PHIL 1115", "Introduction to Logic",  "lower"),
  .rn_section("RN01-S10", "RN01J", 202010L, "LING 2110", "Language Matters",       "lower"),
  .rn_section("RN01-S11", "RN01L", 202110L, "LING 2110", "Language Matters",       "lower")
)
# The class list carries the renamed subject on the old sections (RN01A and
# RN01C read SOCI where the schedule reads SOC), as Banner back-applies it.
.rn_student <- function(ids, term, course, crn_id, title, lvl) {
  .mc_row(ids, term, course, "ABQ", sub(" .*", "", course), grade = "B") %>%
    dplyr::mutate(crn = crn_id, section_id = paste0("RN01-", crn_id),
                  course_title = title, level = lvl, as_of_date = as.Date("2021-06-01"))
}
cedar_registrations_rn <- dplyr::bind_rows(
  .rn_student(c("RN01-R1", "RN01-R2"), 202010L, "SOCI 371",  "RN01A", "Sociology of Education", "upper"),
  .rn_student("RN01-R3",               202080L, "SOCI 371",  "RN01B", "Sociology of Education", "upper"),
  .rn_student("RN01-R1",               202010L, "SOCI 250",  "RN01C", "Social Problems",        "lower"),
  .rn_student("RN01-R4",               202110L, "SOCI 2315", "RN01D", "Social Problems",        "lower"),
  .rn_student("RN01-R2",               202010L, "HIST 320",  "RN01E", "Historiography",         "upper"),
  .rn_student("RN01-R5",               202110L, "HIST 3201", "RN01G", "Historiography",         "upper"),
  .rn_student("RN01-R3",               202010L, "PHIL 150",  "RN01H", "Introduction to Logic",  "lower"),
  .rn_student("RN01-R4",               202080L, "PHIL 1115", "RN01I", "Introduction to Logic",  "lower"),
  .rn_student("RN01-R5",               202010L, "SOCI 2120", "RN01K", "Social Research",        "lower"),
  .rn_student("RN01-R1",               202010L, "LING 2110", "RN01J", "Language Matters",       "lower"),
  .rn_student("RN01-R5",               202110L, "LING 2110", "RN01L", "Language Matters",       "lower")
)
# RN02 — waitlisted under two live codes for one course (see the header).
.rn02_row <- function(id, course, status) {
  .rn_student(id, 202010L, course, "RN01A", "Sociology of Education", "upper") %>%
    dplyr::mutate(registration_status_code = status, final_grade = NA_character_,
                  enrollment_id = paste0(enrollment_id, "-", status))
}
cedar_registrations_rn02 <- dplyr::bind_rows(
  .rn02_row("RN02-W1", "SOC 371",  "WL"),
  .rn02_row("RN02-W2", "SOCI 371", "WL"),
  .rn02_row("RN02-W3", "SOC 371",  "WL"),
  .rn02_row("RN02-W3", "SOCI 371", "RE")
)

# =============================================================================
# CM01 — courses taken alongside CHEM 1215, by major (see the header)
# =============================================================================
#
# Course Dynamics > courses taken alongside, by major
# (get_concurrent_courses_by_major()). CHEM 1215 on ABQ in Fall 2020 and Fall
# 2021, with the settled edge at Fall 2021. Each student's major is the class
# list's major_code (no programs rows), so it is the student-term's primary
# major. Every row is registered (RE) unless marked.
#
#   major   student-term      also registered that term (ABQ unless marked)
#   FNRS    CM_N1 202080      BIOL 2210, ENGL 1120
#   FNRS    CM_N2 202080      BIOL 2210, ENGL 1120
#   FNRS    CM_N3 202180      BIOL 2210, PSYC 1110
#   FNRS    CM_N4 202180      BIOL 2210; PSYC 1110 at EA (not counted)
#   FNRS    CM_N5 202180      ENGL 1120 as an early drop, DR (not counted)
#   ME      CM_M1 202080      MATH 1512, PHYS 1310
#   ME      CM_M2 202080      MATH 1512
#   ME      CM_M3 202080      MATH 1512
#   ME      CM_M3 202180      PHYS 1310 (the same student a second time)
#   UNDC    CM_D1 202080      ENGL 1110, MATH 1220
#   UNDC    CM_D2 202180      ENGL 1110
#   UNDC    CM_D3 202180      nothing else
#   NURS    CM_U1 202080      BIOL 2210
#   NURS    CM_U2 202180      nothing else
#   BIOL    CM_B1 202080      BIOL 2110C
#   BIOL    CM_B2 202180      BIOL 2110C, MATH 1220
#   CHEM    CM_C1 202080      MATH 1512
#   PSY     CM_P1 202180      PSYC 1110
#
#   The course's own lab, CHEM 1215L, beside it: CM_N1, CM_N2, CM_N3 and CM_M1
#   at ABQ, CM_E1 at EA. Read once per campus, never in a list.
#
#   Outside the question: CM_S1 (FNRS, Spring 2021, with BIOL 2210: another
#   term type); CM_L1 (ME, Fall 2022, past the edge); CM_O1 (ME, Fall 2019,
#   with MATH 1512: in the window at the default three falls, outside it at
#   two). EA: CM_E1 (FNRS, Fall 2020) and CM_E2 (UNDC, Fall 2021) take CHEM
#   1215 with ENGL 1110 at EA.
#
# Pinned, ABQ, two falls, min_n 2, min_course_n 1: 18 student-terms, 4 of
# them (22.2%) with the lab (EA: 1 of 2, 50%).
#   Nursing (pre-major)     5 student-terms, 5 students: BIOL 2210 80%,
#                           ENGL 1120 40%, PSYC 1110 20%
#   Mechanical Engineering  4 student-terms, 3 students: MATH 1512 75%,
#                           PHYS 1310 50%
#   Undecided               3: ENGL 1110 66.7%, MATH 1220 33.3%
#   Biology                 2: BIOL 2110C 100%, MATH 1220 50% (ties Nursing
#                           at 2 and is first by name)
#   Nursing                 2: BIOL 2210 50%
#   All other majors        2 student-terms, 2 majors: MATH 1512 50%,
#                           PSYC 1110 50%
# All students, ABQ (18 student-terms, two falls): BIOL 2210 5 (27.8%, 2.5 a
# term), MATH 1512 4 (22.2%), then 2 each, by code: BIOL 2110C, ENGL 1110,
# ENGL 1120, MATH 1220, PHYS 1310, PSYC 1110. By college: Arts and Sciences 15
# student-term enrollments over five courses, University College 4 (the two
# ENGL), College not decided 2 (PSYC 1110).
# At min_n 3, Biology and Nursing fold into All other majors (6 student-terms,
# 4 majors). EA at min_n 2: All other majors only, 2 student-terms, ENGL 1110
# 100%. At three falls, Mechanical Engineering has 5 student-terms (CM_O1),
# MATH 1512 80%, and is listed first: it ties Nursing (pre-major) at 5 and
# is first by name.
# The college that teaches each CM01 subject: Arts and Sciences, except ENGL at
# University College and PSYC with no college decided, so the all-students
# treemap groups the courses under more than one college.
.cm_colleges <- c(BIOL = "AS", CHEM = "AS", MATH = "AS", PHYS = "AS", ENGL = "UC", PSYC = NA_character_)
.cm_rows <- function(sid, term, major, courses, campus = "ABQ", status = "RE") {
  home <- campus[1]  # the student's home campus, one per pull
  campus <- rep_len(campus, length(courses))
  status <- rep_len(status, length(courses))
  dplyr::bind_rows(lapply(seq_along(courses), function(i) {
    .mc_row(sid, term, courses[i], campus[i], sub(" .*", "", courses[i])) %>%
      dplyr::mutate(registration_status_code = status[i], major_code = major, major_name = major, student_campus = home,
                    college = unname(.cm_colleges[sub(" .*", "", courses[i])]),
                    section_id = paste0("CMSEC-", gsub(" ", "", courses[i]), "-", term, "-", campus[i]),
                    as_of_date = as.Date("2022-09-15"))
  }))
}
cedar_registrations_cm <- dplyr::bind_rows(
  .cm_rows("CM_N1", 202080L, "FNRS", c("CHEM 1215", "CHEM 1215L", "BIOL 2210", "ENGL 1120")),
  .cm_rows("CM_N2", 202080L, "FNRS", c("CHEM 1215", "CHEM 1215L", "BIOL 2210", "ENGL 1120")),
  .cm_rows("CM_N3", 202180L, "FNRS", c("CHEM 1215", "CHEM 1215L", "BIOL 2210", "PSYC 1110")),
  .cm_rows("CM_N4", 202180L, "FNRS", c("CHEM 1215", "BIOL 2210", "PSYC 1110"), campus = c("ABQ", "ABQ", "EA")),
  .cm_rows("CM_N5", 202180L, "FNRS", c("CHEM 1215", "ENGL 1120"), status = c("RE", "DR")),
  .cm_rows("CM_M1", 202080L, "ME",   c("CHEM 1215", "CHEM 1215L", "MATH 1512", "PHYS 1310")),
  .cm_rows("CM_M2", 202080L, "ME",   c("CHEM 1215", "MATH 1512")),
  .cm_rows("CM_M3", 202080L, "ME",   c("CHEM 1215", "MATH 1512")),
  .cm_rows("CM_M3", 202180L, "ME",   c("CHEM 1215", "PHYS 1310")),
  .cm_rows("CM_D1", 202080L, "UNDC", c("CHEM 1215", "ENGL 1110", "MATH 1220")),
  .cm_rows("CM_D2", 202180L, "UNDC", c("CHEM 1215", "ENGL 1110")),
  .cm_rows("CM_D3", 202180L, "UNDC", "CHEM 1215"),
  .cm_rows("CM_U1", 202080L, "NURS", c("CHEM 1215", "BIOL 2210")),
  .cm_rows("CM_U2", 202180L, "NURS", "CHEM 1215"),
  .cm_rows("CM_B1", 202080L, "BIOL", c("CHEM 1215", "BIOL 2110C")),
  .cm_rows("CM_B2", 202180L, "BIOL", c("CHEM 1215", "BIOL 2110C", "MATH 1220")),
  .cm_rows("CM_C1", 202080L, "CHEM", c("CHEM 1215", "MATH 1512")),
  .cm_rows("CM_P1", 202180L, "PSY",  c("CHEM 1215", "PSYC 1110")),
  .cm_rows("CM_S1", 202110L, "FNRS", c("CHEM 1215", "BIOL 2210")),
  .cm_rows("CM_L1", 202280L, "ME",   c("CHEM 1215", "MATH 1512")),
  .cm_rows("CM_O1", 201980L, "ME",   c("CHEM 1215", "MATH 1512")),
  .cm_rows("CM_E1", 202080L, "FNRS", c("CHEM 1215", "CHEM 1215L", "ENGL 1110"), campus = "EA"),
  .cm_rows("CM_E2", 202180L, "UNDC", c("CHEM 1215", "ENGL 1110"), campus = "EA")
)

# =============================================================================
# DF01 — the lower-division DFW dashboard (see the header)
# =============================================================================
#
# Bird's Eye > DFW (get_dfw_term_series(), get_dfw_course_board(),
# get_dfw_section_spread(), build_dfw_dashboard()). Four lower-division
# course-campuses over four falls, 2019-2022; graded edge Fall 2022
# (df01_edges). Each section is `n` graded attempts with `dfw` of them DFW,
# the DFW grades cycling F, W (a late drop, DW), D; the rest pass with A.
# Every student takes one course once.
#
#   course-campus    college  sections x size  DFW a fall (2019, 2020, 2021, 2022)
#   MATH 1220 ABQ    AS       3 x 10           6, 9, 12, 16 (2,2,2 / 3,3,3 /
#                                              0,4,8 / 2,4,10): rising, and its
#                                              Fall 2021 and 2022 sections disagree
#   ENGL 1110 ABQ    UC       4 x 10           12, 9, 6, 3 (3,3,3,3 / 3,2,2,2 /
#                                              2,2,1,1 / 1,1,0,1): falling;
#                                              Fall 2022's fourth section's one DFW is an NR
#   MATH 1220 EA     AS       1 x 30           10 each fall: steady
#   PSYC 1110 ABQ    AS       1 x 40           4, 16, 4, 16: steady, but swings
#
#   Outside the scope: HIST 3010 ABQ (upper division, Fall 2022, 10 attempts,
#   5 DFW); MATH 1220 ABQ Spring 2021 (another term type, 10 attempts, 9
#   DFW); MATH 1220 ABQ Fall 2023 (past the graded edge, 10 rows); one early
#   drop (DR) in MATH 1220 ABQ Fall 2020, never in a denominator.
#
# Pinned, fall terms, lower division, three-fall window (2020-2022):
#   UNM-wide by fall: 32/140 (22.9%), 44/140 (31.4%), 32/140 (22.9%),
#     45/140 (32.1%): steady. Fall 2022's 45 DFW: 13 W, 19 F, 12 D, 1 other
#     (the NR).
#   DFW in the window, 121: MATH 1220 ABQ 37 of 90 (41.1%), PSYC 1110 ABQ 36
#     of 120 (30%), MATH 1220 EA 30 of 90 (33.3%), ENGL 1110 ABQ 18 of 120
#     (15%). One course holds a quarter (30.6%), two hold half (60.3%).
#   Trends over the four falls: MATH 1220 ABQ rising (20, 30, 40, 53.3%),
#     ENGL 1110 ABQ falling (30, 22.5, 15, 7.5%, -7.5 points a year), MATH
#     1220 EA steady (33.3% each fall), PSYC 1110 ABQ steady (10, 40, 10,
#     40%) and the one that swings: the typical course's scatter beyond
#     chance is 0, so it is judged against chance, at 0.05 over 4 courses.
#   Sections, every fall: MATH 1220 ABQ (3 sections) and ENGL 1110 ABQ (4)
#     are read in all four. MATH's sections sit 24.9 points apart beyond
#     chance on average (0, 0, 36.9 and 38.5 by fall; lowest 17.5%, highest
#     57.5% on average): spreading. ENGL's sit closer than chance every
#     fall, 0 on average: no clear change. The eight course-terms pooled,
#     MATH's at weight 20 and ENGL's at 30: 13.1 points. MATH 1220 EA and
#     PSYC 1110 ABQ have one section a fall and are not read.
#   Instructors: MATH 1220 ABQ's section a is Abbott, Ada's every term, b
#     Baker, Ben's, c Cole, Cy's (Fall 2021's highest section, 8 of 10, is
#     Cole's; its lowest, 0 of 10, Abbott's). No other lower-division section
#     has one.
#
# Instructors term by term (get_dfw_section_spread(unit = "instructor"),
# Course Dynamics > Passing): HIST 3110 ABQ, upper division, so the dashboard
# never reads it. Each fall 2019-2022: Dalton, Dee teaches sections a and b
# (20 each), Ellis, Eve section c (40), Flores, Fay section d (40), and
# section e (10) has no instructor recorded, 5 DFW each fall.
#
#   fall   Dalton (a + b)    Ellis    Flores   course (instructors read)
#   2019   0 + 4 = 4 (10%)   20 (50%) 12 (30%) 36 of 120 (30%)
#   2020   2 + 4 = 6 (15%)   18 (45%) 12       36 of 120
#   2021   4 + 4 = 8 (20%)   16 (40%) 12       36 of 120
#   2022   6 + 6 = 12 (30%)  12 (30%) 12       36 of 120
#
#   By instructor, every fall: 3 read, weight 120 - 3 * 40^2 / 120 = 80, so a
#   unit of 30 * 70 / 80 = 26.25 squared points; chance alone 2 units, 52.5
#   (7.25 points). Measured: 400, 225, 100, 0 (20, 15, 10 and 0 points);
#   beyond chance 347.5, 172.5, 47.5, -52.5 (18.6, 13.1, 6.9 and 0 points).
#   Pooled: measured 181.25 (13.5), chance 52.5 (7.2), beyond 128.75 (11.3):
#   71% of the measured spread is beyond chance. Section e's 10 attempts a
#   fall are left out (40 in all). By section, Fall 2019 reads five: a at 0%
#   and b at 20% where Dalton reads once, at 10%.
.df_section <- function(course, term, campus, sec, n, dfw, college, level = "lower", nr = 0L,
                        instructor = NA_character_) {
  cycle <- c("F", "W", "D")
  grades <- c(rep_len(cycle, dfw), rep("A", n - dfw))
  if (nr > 0L) grades[seq_len(nr) + dfw - nr] <- "NR"
  dplyr::bind_rows(lapply(seq_len(n), function(i) {
    sid <- sprintf("DF_%s_%s_%d_%s_%02d", gsub(" ", "", course), campus, term, sec, i)
    .mc_row(sid, term, course, campus, sub(" .*", "", course), grade = grades[i], instructor = instructor) %>%
      dplyr::mutate(
        registration_status_code = if (grades[i] == "W") "DW" else "RE",
        college = .env$college, level = .env$level, student_college = .env$college,
        crn = paste0("DF", substr(gsub(" ", "", course), 1, 4), campus, term %% 10000, sec),
        section_id = paste0("DFSEC-", gsub(" ", "", course), "-", term, "-", campus, "-", sec),
        as_of_date = as.Date("2023-01-20")
      )
  }))
}
# `instructors`: who teaches section a, b, c, ... every term; NULL for none.
.df_course <- function(course, campus, college, sizes, dfw_by_term, terms = c(201980L, 202080L, 202180L, 202280L),
                       instructors = NULL) {
  dplyr::bind_rows(lapply(seq_along(terms), function(t) {
    dplyr::bind_rows(lapply(seq_along(dfw_by_term[[t]]), function(s) {
      .df_section(course, terms[t], campus, letters[s], sizes, dfw_by_term[[t]][s], college,
                  instructor = if (is.null(instructors)) NA_character_ else instructors[[s]])
    }))
  }))
}
.df_math_instructors <- c("Abbott, Ada", "Baker, Ben", "Cole, Cy")
.df_hist_falls <- c(201980L, 202080L, 202180L, 202280L)
.df_hist_sizes <- c(20L, 20L, 40L, 40L, 10L)
.df_hist_instructors <- c("Dalton, Dee", "Dalton, Dee", "Ellis, Eve", "Flores, Fay", NA_character_)
.df_hist_dfw <- list(c(0, 4, 20, 12, 5), c(2, 4, 18, 12, 5), c(4, 4, 16, 12, 5), c(6, 6, 12, 12, 5))
cedar_registrations_df <- dplyr::bind_rows(
  .df_course("MATH 1220", "ABQ", "AS", 10L, list(c(2, 2, 2), c(3, 3, 3), c(0, 4, 8), c(2, 4, 10)),
             instructors = .df_math_instructors),
  .df_course("ENGL 1110", "ABQ", "UC", 10L, list(c(3, 3, 3, 3), c(3, 2, 2, 2), c(2, 2, 1, 1), c(1, 1, 0))),
  .df_section("ENGL 1110", 202280L, "ABQ", "d", 10L, 1L, "UC", nr = 1L),
  .df_course("MATH 1220", "EA", "AS", 30L, list(10, 10, 10, 10)),
  .df_course("PSYC 1110", "ABQ", "AS", 40L, list(4, 16, 4, 16)),
  .df_section("HIST 3010", 202280L, "ABQ", "a", 10L, 5L, "AS", level = "upper"),
  .df_section("MATH 1220", 202110L, "ABQ", "a", 10L, 9L, "AS", instructor = .df_math_instructors[[1]]),
  .df_section("MATH 1220", 202380L, "ABQ", "a", 10L, 0L, "AS", instructor = .df_math_instructors[[1]]),
  # HIST 3110 ABQ: the instructors' gap that closes (the header's table).
  dplyr::bind_rows(lapply(seq_along(.df_hist_falls), function(t) {
    dfw <- .df_hist_dfw[[t]]
    dplyr::bind_rows(lapply(seq_along(.df_hist_sizes), function(s) {
      .df_section("HIST 3110", .df_hist_falls[[t]], "ABQ", letters[s], .df_hist_sizes[[s]], dfw[[s]], "AS",
                  level = "upper", instructor = .df_hist_instructors[[s]])
    }))
  })),
  .mc_row("DF_EARLY_DROP", 202080L, "MATH 1220", "ABQ", "MATH", instructor = .df_math_instructors[[1]]) %>%
    dplyr::mutate(registration_status_code = "DR", college = "AS", student_college = "AS",
                  crn = "DFMATHABQ2080a", section_id = "DFSEC-MATH1220-202080-ABQ-a",
                  as_of_date = as.Date("2023-01-20"))
)

# =============================================================================
# WS01 — who struggles in every course (see the header)
# =============================================================================
#
# DFW Rates' Who Struggles in Every Course (get_dfw_group_gaps(),
# get_dfw_other_course_gaps()). Fall 2020, 2021 and 2022, the same 25 seats
# each fall (a student id carries the term), every row on ABQ and lower
# division, graded through Fall 2022 (df01_edges). DFW grades are F, the
# rest A. ENGL 1110X is University College's (UC); MATH 1220 and PSYC 1110
# Arts and Sciences' (AS).
#
#   seat     kind        GPA band (attach_gpa_band())  courses             DFW
#   L1-L8    continuing  entering 2.0: below 2.5       MATH 1220, PSYC 1110 L1, L2, L3, L7 in MATH
#   H1-H8    continuing  entering 3.2: 3.0 to 3.49     MATH 1220, PSYC 1110 H3 in PSYC
#   F1-F4    first term  high school 3.0: 2.76 to 3.25 ENGL 1110X, MATH 1220 F1 both; F2, F3 MATH
#   F5, F6   first term  high school 3.0: 2.76 to 3.25 PSYC 1110, MATH 1220  F5 MATH
#   F7, F8   first term  high school 3.9: above 3.75   PSYC 1110, MATH 1220  none
#   X1       continuing  timeline not valid: no band   MATH 1220, PSYC 1110 both
#
# A fall: 50 attempts, 12 DFW. Declarations (ws_programs): Pell eligible
# L1-L6, H1, H2, F1-F4, X1, the rest not; first generation F1-F4, the rest
# not; Hispanic L1-L8 and F1-F8, White H1-H7 and X1, Asian H8.
#
# Groups, every fall alike, so the three-fall window is each fall's rate
# (min_term_n 4, min_n 12):
#   Pell eligible      9 of 26 (34.6%) against 3 of 24 (12.5%): +22.1. Same
#                      GPA, X1 left out (no band): below 2.5, 12 attempts at
#                      the others' 1 of 4 = 3 expected (3 DFW); 3.0 to 3.49,
#                      4 at 1 of 12 = 0.33 (0); first term 2.76 to 3.25, 8 at
#                      1 of 4 = 2 (4). 7 of 24 (29.2%) against 5.33 (22.2%):
#                      +6.9. Window standard error of the raw gap 6.65.
#   First generation   4 of 8 (50%) against 8 of 42 (19.0%): +31.0; same GPA,
#                      all first term 2.76 to 3.25, at F5 and F6's 1 of 4:
#                      50% against 25%, +25.0.
#   Hispanic           9 of 32 (28.1%) against 3 of 18 (16.7%): +11.5; no
#                      same-GPA gap: every cell it is in is all Hispanic (32
#                      attempts a fall with no one to compare with).
#   White              3 of 16 (18.75%) against 9 of 34 (26.5%): -7.7; same
#                      GPA, X1 left out, 1 of 14 against H8's 0 of 2: +7.1.
#   Asian              2 attempts a fall, 6 in the window: too few, no gap.
#   High-school GPA    first terms only: 2.76 to 3.25, 5 of 12 (41.7%)
#                      against 0 of 4: +41.7; above 3.75 the reverse, -41.7.
#
# Courses (min_n 3, min_term_n 3, min_terms 3, z_min 3):
#   ENGL 1110X ABQ  F1-F4's MATH 1220: 3 of 4 DFW a fall, against the other
#                   first terms of 2.76 to 3.25 (F5, F6: 1 of 4, 25%): 1
#                   expected. Pooled 9 of 12 (75%) against 3 (25%): +50.0,
#                   6 beyond, z 4.0, worse in 3 of 3 terms read: more.
#   PSYC 1110 ABQ   read only where its students share a cell with others:
#                   F5 and F6 (MATH 1 of 2) against F1-F4 (4 of 8): 50%
#                   against 50%, 0; 2 students a fall, so no term is read.
#                   Its continuing students' cells are all its own.
#   MATH 1220 ABQ   every banded student takes it: no one to compare with,
#                   not read.
#   X1 has no valid timeline: 3 of the 75 student-terms left out.
.ws_seats <- tibble::tribble(
  ~seat, ~gpa, ~hs,  ~valid, ~course_1,     ~fail_1, ~course_2,   ~fail_2,
  "L1",  2.0,  NA,   TRUE,   "MATH 1220",   TRUE,    "PSYC 1110", FALSE,
  "L2",  2.0,  NA,   TRUE,   "MATH 1220",   TRUE,    "PSYC 1110", FALSE,
  "L3",  2.0,  NA,   TRUE,   "MATH 1220",   TRUE,    "PSYC 1110", FALSE,
  "L4",  2.0,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "L5",  2.0,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "L6",  2.0,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "L7",  2.0,  NA,   TRUE,   "MATH 1220",   TRUE,    "PSYC 1110", FALSE,
  "L8",  2.0,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "H1",  3.2,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "H2",  3.2,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "H3",  3.2,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", TRUE,
  "H4",  3.2,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "H5",  3.2,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "H6",  3.2,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "H7",  3.2,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "H8",  3.2,  NA,   TRUE,   "MATH 1220",   FALSE,   "PSYC 1110", FALSE,
  "F1",  NA,   3.0,  TRUE,   "ENGL 1110X",  TRUE,    "MATH 1220", TRUE,
  "F2",  NA,   3.0,  TRUE,   "ENGL 1110X",  FALSE,   "MATH 1220", TRUE,
  "F3",  NA,   3.0,  TRUE,   "ENGL 1110X",  FALSE,   "MATH 1220", TRUE,
  "F4",  NA,   3.0,  TRUE,   "ENGL 1110X",  FALSE,   "MATH 1220", FALSE,
  "F5",  NA,   3.0,  TRUE,   "PSYC 1110",   FALSE,   "MATH 1220", TRUE,
  "F6",  NA,   3.0,  TRUE,   "PSYC 1110",   FALSE,   "MATH 1220", FALSE,
  "F7",  NA,   3.9,  TRUE,   "PSYC 1110",   FALSE,   "MATH 1220", FALSE,
  "F8",  NA,   3.9,  TRUE,   "PSYC 1110",   FALSE,   "MATH 1220", FALSE,
  "X1",  2.0,  NA,   FALSE,  "MATH 1220",   TRUE,    "PSYC 1110", TRUE
)
.ws_falls <- c(202080L, 202180L, 202280L)
.ws_colleges <- c("ENGL 1110X" = "UC", "MATH 1220" = "AS", "PSYC 1110" = "AS")
cedar_registrations_ws <- dplyr::bind_rows(lapply(.ws_falls, function(term) {
  dplyr::bind_rows(lapply(seq_len(nrow(.ws_seats)), function(i) {
    seat <- .ws_seats[i, ]
    dplyr::bind_rows(lapply(1:2, function(k) {
      course <- seat[[paste0("course_", k)]]
      .mc_row(paste0("WS01-", seat$seat, "-", term), term, course, "ABQ", sub(" .*", "", course),
              grade = if (seat[[paste0("fail_", k)]]) "F" else "A") %>%
        dplyr::mutate(college = .ws_colleges[[course]], student_college = .ws_colleges[[course]],
                      as_of_date = as.Date("2023-01-20"))
    }))
  }))
}))

# RC01 — courses taken again after a DFW grade. MATH 1220 on ABQ unless said:
#   S1 F, then passes          S2 F in a SPRING, then F again
#   S3 passes, then again      S4 F, passes, then again
#   S5 drops early, then passes (no repeat)
#   S6 F at EA, then passes at ABQ (a repeat, at ABQ)
#   S7 F at ABQ and an A at EA in one term (neither a repeat)
#   S8 withdraws late, then passes
#   S9 F in HIST 1110, then passes MATH 1220 (no repeat)   S10 passes
# Falls 2020-2022, MATH 1220 at ABQ: 15 attempts; 5 repeats (S1, S2, S4, S6,
# S8), 4 passed; 8 first (4 passed); 2 after a pass (S3, S4). At EA: 2, no
# repeat. Fall 2022 alone at ABQ: 11 attempts, 4 repeats.
cedar_registrations_rc <- local({
  row <- function(seat, term, grade, course = "MATH 1220", campus = "ABQ", status = "RE") {
    .mc_row(paste0("RC01-", seat), term, course, campus, sub(" .*", "", course), grade = grade) %>%
      dplyr::mutate(registration_status_code = status, as_of_date = as.Date("2023-01-20"))
  }
  dplyr::bind_rows(
    row("S1", 202180L, "F"), row("S1", 202280L, "A"),
    row("S2", 202110L, "F"), row("S2", 202280L, "F"),
    row("S3", 202180L, "A"), row("S3", 202280L, "B"),
    row("S4", 202080L, "F"), row("S4", 202180L, "A"), row("S4", 202280L, "A"),
    row("S5", 202180L, NA_character_, status = "DR"), row("S5", 202280L, "A"),
    row("S6", 202180L, "F", campus = "EA"), row("S6", 202280L, "A"),
    row("S7", 202280L, "F"), row("S7", 202280L, "A", campus = "EA"),
    row("S8", 202180L, NA_character_, status = "DW"), row("S8", 202280L, "A"),
    row("S9", 202180L, "F", course = "HIST 1110"), row("S9", 202280L, "A"),
    row("S10", 202280L, "A"))
})

# RE01 — how a student's time here ended, and whether they ever repeated a
# course. First-time students of Fall 2020 (E7: Fall 2021; E8 is a transfer),
# all at ABQ, read to Fall 2022. Their degrees and declarations are scenario
# tables (re_degrees, re_programs).
#   E1 MATH F, then A; finished             finished, repeated
#   E2 MATH A, HIST A; finished             finished, no D, F or W
#   E3 MATH F, then HIST A; gone            left, enrolled again, repeated none
#   E4 MATH A, then HIST F; gone            left, only in the last term
#   E5 MATH F, then F again; gone           left, repeated
#   E6 MATH F, HIST A in Fall 2022          still here: in neither
#   E7 MATH F in Fall 2021, A in Spring 2022  one regular term away: in neither
#   E8 MATH F, then A; gone                 a transfer: not read
#   E9 MATH A, then MATH F, HIST A; gone    left, no D, F or W still to make up
cedar_registrations_re <- local({
  row <- function(seat, term, grade, course = "MATH 1220") {
    .mc_row(paste0("RE01-", seat), term, course, "ABQ", sub(" .*", "", course), grade = grade) %>%
      dplyr::mutate(registration_status_code = "RE", as_of_date = as.Date("2023-01-20"))
  }
  hist <- "HIST 1110"
  dplyr::bind_rows(
    row("E1", 202080L, "F"), row("E1", 202110L, "A"), row("E1", 202180L, "A", hist),
    row("E2", 202080L, "A"), row("E2", 202180L, "A", hist),
    row("E3", 202080L, "F"), row("E3", 202110L, "A", hist),
    row("E4", 202080L, "A"), row("E4", 202110L, "F", hist),
    row("E5", 202080L, "F"), row("E5", 202110L, "F"),
    row("E6", 202080L, "F"), row("E6", 202280L, "A", hist),
    row("E7", 202180L, "F"), row("E7", 202210L, "A"),
    row("E8", 202080L, "F"), row("E8", 202110L, "A"),
    row("E9", 202080L, "A"), row("E9", 202110L, "F"), row("E9", 202180L, "A", hist))
})
