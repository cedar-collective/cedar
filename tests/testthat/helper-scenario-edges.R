# The right edges each designed scenario is read through: one list per scenario,
# for every test file that reads it. The designed fixtures are pulled within
# days of their last term, so cedar_data_edges() settles none of them; a test
# states the edges it observes through, as the list a cone takes in
# opt$data_edges (AGENTS.md, Right edges).

# RP01: Spring 2021 is settled and graded.
rp01_edges <- list(last_enrolled = 202110L, last_enrolled_complete = 202110L, last_graded = 202110L)

# MC02: Spring 2021 is settled and graded; Fall 2021 is the newest term named.
mc02_edges <- list(last_enrolled = 202180L, last_enrolled_complete = 202110L, last_graded = 202110L)

# MC02 as the observational machinery reads it: the same edges, with the first
# term and no degree edge.
.impact_edges <- list(
  first_enrolled = 202010L,
  last_enrolled = 202180L,
  last_enrolled_complete = 202110L,
  last_graded = 202110L,
  last_degree = NULL
)

# DS01: Fall 2022 is settled and Summer 2022 is the last graded term, so a
# Fall 2022 enrollment counts as taken and is not graded yet.
ds01_edges <- list(
  first_enrolled = 202010L,
  last_enrolled = 202310L,
  last_enrolled_complete = 202280L,
  last_graded = 202260L,
  last_degree = NULL
)

# TP01: Fall 2021 is settled and graded; Spring 2022 is in registration.
tp01_edges <- list(
  first_enrolled = 202080L,
  last_enrolled = 202210L,
  last_enrolled_complete = 202180L,
  last_graded = 202180L,
  last_degree = NULL
)

# CM01: Fall 2021 is settled; Fall 2022 is past the edge.
cm01_edges <- list(last_enrolled = 202280L, last_enrolled_complete = 202180L, last_graded = 202180L)
df01_edges <- list(last_enrolled = 202380L, last_enrolled_complete = 202280L, last_graded = 202280L)
# DF01 read as the DFW dashboard reads it by default: fall terms, to its edges.
df01_fall_opt <- list(term_type = "fall", data_edges = df01_edges)
# DF01's edges with degrees posted to the settled term, for a reader of degrees.
df01_degree_edges <- c(df01_edges, list(last_degree = 202280L))

# RW01: Spring 2021 is in registration, so Fall 2020 is the settled and graded
# edge. rw01_settled_edges reads the same rows once Spring 2021 has settled.
rw01_edges <- list(last_enrolled = 202110L, last_enrolled_complete = 202080L, last_graded = 202080L)
rw01_settled_edges <- list(last_enrolled = 202110L, last_enrolled_complete = 202110L, last_graded = 202110L)
# RW01 between the two: Spring 2021 has settled and its grades have not posted.
rw01_settled_ungraded_edges <- list(last_enrolled = 202110L, last_enrolled_complete = 202110L,
                                    last_graded = 202080L)

# ST01: Spring 2021 is settled and graded; no test on it reads a grade.
st01_edges <- list(last_enrolled = 202110L, last_enrolled_complete = 202110L, last_graded = 202110L)

# EC-11 and EC-11b (course planning history, and the Degree Explorer popup that
# shows it): Fall 2020 is settled, Fall 2021 is the newest term named.
history_edges <- list(last_enrolled_complete = 202080L, last_enrolled = 202180L)

# The seatfinder fixtures: their terms run to 202580, past the designed
# fixtures' own edge, so the cone is handed edges that match the terms
# with_seatfinder_test_terms() sets (helper-seatfinder.R).
seatfinder_test_edges <- list(
  last_graded = 202580L, last_enrolled = 202680L,
  last_enrolled_complete = 202580L
)

# PD01 (test-course-pair-dfw.R): three falls, all graded.
pd01_edges <- list(last_enrolled = 202280L, last_enrolled_complete = 202280L, last_graded = 202280L)

# RR01: enrollment settled through Fall 2024, grades posted through Fall 2022.
rr01_edges <- list(last_enrolled = 202480L, last_enrolled_complete = 202480L, last_graded = 202280L)
# CP02: the College page's Gen Ed courses over the designed data, settled and
# graded through Spring 2021.
cp02_edges <- list(last_enrolled = 202110L, last_enrolled_complete = 202110L, last_graded = 202110L)
# RS01: enrollment settled through Spring 2023, so Fall 2022's return is read.
rs01_edges <- list(last_enrolled = 202310L, last_enrolled_complete = 202310L, last_graded = 202280L)

# HR01: Spring 2026, the term its Fall 2025 students come back in, is settled
# and graded; Fall 2026 is in registration.
hr01_edges <- list(last_enrolled = 202680L, last_enrolled_complete = 202610L, last_graded = 202610L,
                   last_degree = 202610L)

# EC-11 as Courses > Drops reads it: Fall 2020 is graded; Fall 2021 has
# registrations and no grades, so its drops are counted so far.
ec11_drops_edges <- list(last_enrolled = 202180L, last_enrolled_complete = 202180L, last_graded = 202080L)

# RD01: every next regular term is settled (through Fall 2022); grades and
# degrees are posted through Summer 2022.
rd01_edges <- list(last_enrolled = 202280L, last_enrolled_complete = 202280L, last_graded = 202260L,
                   last_degree = 202260L)
