# Demo institution mapping files

The synthetic demo (`dev/demo-data.R`, `dev/generate-demo.R`) is its own
institution: these files, not UNM's, decide every unit and college it reports
(ADR-002 Stage 5). The demo generator and the demo app set
`CEDAR_INSTITUTION=demo`; the demo builds with `institution/unm/` absent.

The codes are the ones the shared test fixtures use (`HIST`, `SOCI`, `NURS`…),
and the colleges' `source_names` translate the fixtures' college groups
(`ARTS`, `SOSC`, `STEM`, `BUS`, `NURS`, `EDU`, `POPH`). Columns and rules are
the same as UNM's; see `institution/unm/README.md`.

`campuses.csv` names the four campus codes the fixtures use (ABQ, EA, GA, VA)
and `course_levels.csv` carries UNM's leading-digit bands, which the fixtures'
course numbers follow. `student_classifications.csv` puts the fixtures' four
classifications (Freshman to Senior) in four stages, for a page that splits students by classification. `gen_ed_courses.csv` lists the fixture courses UNM's
Gen Ed areas contain, under those areas, and `excluded_courses.csv` the two
fixture courses UNM excludes, so the demo's Gen Ed tab and excluded-list
controls have something to show. `population_groups.csv` groups the fixtures'
program codes into four named populations for Pathways and the projections
scenario. `projection_groups.csv` and `projection_courses.csv` declare one
monitoring scope over the fixture Gen Ed courses, with the window start in
`settings.csv`, and `projection_sequences.csv` one course sequence; the demo
does not build projections, but the files must load. `topic_titles.csv` is
header-only: no demo course merges a topic's title. `hold_codes.csv` is
header-only too: the demo has no Student Holds report, and Bird's Eye > Holds
says so. `section_formats.csv` names the demo's part-of-term codes (`1`, `1H`,
`2H`) and delivery codes (`ENH`, `ONL`, `HYB`) for Bird's Eye > Course
Formats; a fixture code it does not hold is shown there as Not classified.
The `degree_*.csv` files are a designed Degree Explorer catalog: two synthetic
programs, Biology B.S. (calculus route, lecture/lab bundles, a converging chain,
a concurrent link, a lecture/lab choice set) and History B.A. (statistics route,
a course-count condition over an elective pool, a permission condition, a
mixed-level choice set). Their URLs point at `example.edu`; their schedules are
worked by hand in `tests/testthat/test-degree-explorer.R`, which reads these
files as its fixture. Change a row there and update that test's header with it.
The two text maps (`program_names.csv`, `program_name_aliases.csv`) are
headers only: the fixtures carry codes.

`course_code_history.csv` records the RN01 fixtures' successions (`SOC` to `SOCI`,
`SOCI 250` to `SOCI 2315`, `HIST 320` to `HIST 3201`) and one proposed row
(`PHIL 150` to `PHIL 1115`), so `tests/testthat/test-courses.R` can show a
proposed row assigning nothing.

Every unit row is confirmed: the demo has no unit decisions waiting, so Admin >
Mappings shows none. A fixture code with no row here would be listed there, as at any
institution. `BUSA` is a program, not a pre-major: the fixtures flag a few BUSA
rows pre-major, and a flag is stated per code.
