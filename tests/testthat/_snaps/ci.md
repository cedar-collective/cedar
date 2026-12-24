# the change analysis says when a diff touches projection model source

    Code
      writeLines(c(
        "== A helper beside the model's files, and one of the model's files",
        analysis(with_model_source), "", "== The helper alone", analysis(helper)))
    Output
      == A helper beside the model's files, and one of the model's files
      change analysis:
        R/trunk/display-format.R                     computation -> R suite
        R/trunk/utils.R                              computation -> R suite; PROJECTION MODEL SOURCE
        => projection model source is in this diff: R/trunk/utils.R
           Merged, it makes the next deploy rebuild both projection bundles: about 45
           minutes of a deploy step that is stopped at 60 (ISSUES M77, I6). If no
           projection reads the change, it belongs in a file that is not on the list
           (bash scripts/projection-model-source.sh prints it). If the model did
           change, say so in the pull request and merge it by itself.
        => the whole R suite: R/trunk/display-format.R is shared code, read by every test
      
      == The helper alone
      change analysis:
        R/trunk/display-format.R                     computation -> R suite
        => the whole R suite: R/trunk/display-format.R is shared code, read by every test

# the pull-request checks name a merge that will rebuild the projection bundles

    Code
      writeLines(cost$name)
    Output
      ${{ needs.model-source.outputs.touched != '' && 'Deploy: rebuilds both projection bundles (about 45 minutes)' || 'Deploy: no projection rebuild' }}

# a page change runs the R tests and the browser suites it reaches, and anything else runs them all

    Code
      writeLines(c(
        "== A page: its feature, a feature new since main, its module, its guide, its snapshot",
        changed(page, focused), "", "== Shared code among the changes", changed(c(
          page, "R/branches/dims.R"),
        "FULL R/branches/dims.R is shared code, read by every test"), "",
        "== The reach script fails", changed(feature,
          "Error in parse(text = lines) : unexpected symbol"), "",
        "== A helper most pages use: the suites that visit many pages stand in",
        changed(module, focused, suites = c(
          "SUITES college holds page-loading reports-smoke", "REPORTS all", paste0(
            "  ", module, ": college"), paste0("  ", module,
            ": course-pairs dfw-rates drops graduation holds (through college_card)"),
          paste0(
            "  shared code reaches 14 more suites: reports-smoke page-loading stand in for ",
            "course-pairs dfw-rates drops graduation"),
          "  visits many pages, not selected by reach: run-buttons")), "",
        "== The suite script fails", changed(module, focused, suites = "Error in parse(text = lines) : unexpected symbol"),
        "", "== The R tests run in an image", changed(feature, focused, args = c(
          "--test-image", "cedar:ci", "--changed")), "",
        "== Shared code committed earlier in the day, and a page not committed yet",
        changed("R/branches/dims.R", focused, in_hand = page[c(1, 4)]), "",
        "== Only text the app reads, beside a guide nothing reads", changed(c(
          "docs/_data/definitions.yml", page[[4]]), c(
          "FOCUSED architecture definitions waitlist",
          "  docs/_data/definitions.yml: waitlist",
          "  with every focused run: architecture definitions",
          "  3 of 129 test files"))))
    Output
      == A page: its feature, a feature new since main, its module, its guide, its snapshot
      change analysis:
        R/features/college-page.R                    computation -> R suite
        R/modules/college.R                          rendered surface -> R + browser
        docs/users/college.md                        docs only
        tests/testthat/_snaps/college-page.md        computation -> R suite
        => browser suites the change reaches:
             R/modules/college.R: college
             visits many pages, not selected by reach: page-loading reports-smoke run-buttons
        => browser suites: college reports-smoke
        => R tests the change reaches: 3 of 129 test files
             R/features/college-page.R: college-page
             with every focused run: architecture definitions
           The whole suite is ./run-tests.sh: the end-of-day gate, and the deploy's.
      -- the stages that passed, and the result
      PASS  e2e selector check
      PASS  R tests the change reaches (3 of 129 test files)
      PASS  app responds at http://localhost:3838/
      PASS  resource check
      PASS  warm up app
      PASS  app data surface
      PASS  e2e: reports (smoke)
      PASS  e2e: college
        ALL 8 STAGES PASSED
        The R suite did not run whole: 3 of 129 test files, the ones this change
        reaches. ./run-tests.sh runs all of it.
      -- what was asked of the stand-ins
      suites asked about: R/modules/college.R
      with the earlier text of: ./R/modules/college.R 
      reach asked about: R/features/college-page.R R/features/gone-since.R R/modules/college.R docs/users/college.md tests/testthat/_snaps/college-page.md
      with the earlier text of: ./R/features/college-page.R ./R/modules/college.R 
        earlier <- function() 1
        earlier <- function() 1
      R stage given: [architecture college-page definitions]
      browser stage given: reports-smoke.test.mjs smoke
      browser stage given: college.test.mjs
      
      == Shared code among the changes
      change analysis:
        R/branches/dims.R                            computation -> R suite
        R/features/college-page.R                    computation -> R suite
        R/modules/college.R                          rendered surface -> R + browser
        docs/users/college.md                        docs only
        tests/testthat/_snaps/college-page.md        computation -> R suite
        => browser suites the change reaches:
             R/modules/college.R: college
             visits many pages, not selected by reach: page-loading reports-smoke run-buttons
        => browser suites: college reports-smoke
        => the whole R suite: R/branches/dims.R is shared code, read by every test
      -- the stages that passed, and the result
      PASS  e2e selector check
      PASS  R test suite
      PASS  app responds at http://localhost:3838/
      PASS  resource check
      PASS  warm up app
      PASS  app data surface
      PASS  e2e: reports (smoke)
      PASS  e2e: college
        ALL 8 STAGES PASSED
      -- what was asked of the stand-ins
      suites asked about: R/modules/college.R
      with the earlier text of: ./R/modules/college.R 
      reach asked about: R/branches/dims.R R/features/college-page.R R/features/gone-since.R R/modules/college.R docs/users/college.md tests/testthat/_snaps/college-page.md
      with the earlier text of: ./R/features/college-page.R ./R/modules/college.R 
        earlier <- function() 1
        earlier <- function() 1
      R stage given: []
      browser stage given: reports-smoke.test.mjs smoke
      browser stage given: college.test.mjs
      
      == The reach script fails
      change analysis:
        R/features/college-page.R                    computation -> R suite
        => the whole R suite: scripts/test-reach.R gave no answer
           Error in parse(text = lines) : unexpected symbol
      -- the stages that passed, and the result
      PASS  e2e selector check
      PASS  R test suite
        ALL 2 STAGES PASSED
      -- what was asked of the stand-ins
      reach asked about: R/features/college-page.R
      with the earlier text of: ./R/features/college-page.R 
        earlier <- function() 1
      R stage given: []
      
      == A helper most pages use: the suites that visit many pages stand in
      change analysis:
        R/modules/college.R                          rendered surface -> R + browser
        => browser suites the change reaches:
             R/modules/college.R: college
             R/modules/college.R: course-pairs dfw-rates drops graduation holds (through college_card)
             shared code reaches 14 more suites: reports-smoke page-loading stand in for course-pairs dfw-rates drops graduation
             visits many pages, not selected by reach: run-buttons
        => browser suites: college holds page-loading reports-smoke (the whole report tour)
        => R tests the change reaches: 3 of 129 test files
             R/features/college-page.R: college-page
             with every focused run: architecture definitions
           The whole suite is ./run-tests.sh: the end-of-day gate, and the deploy's.
      -- the stages that passed, and the result
      PASS  e2e selector check
      PASS  R tests the change reaches (3 of 129 test files)
      PASS  app responds at http://localhost:3838/
      PASS  resource check
      PASS  warm up app
      PASS  app data surface
      PASS  e2e: reports (all)
      PASS  e2e: college
      PASS  e2e: holds
      PASS  e2e: page-loading
        ALL 10 STAGES PASSED
        The R suite did not run whole: 3 of 129 test files, the ones this change
        reaches. ./run-tests.sh runs all of it.
      -- what was asked of the stand-ins
      suites asked about: R/modules/college.R
      with the earlier text of: ./R/modules/college.R 
      reach asked about: R/modules/college.R
      with the earlier text of: ./R/modules/college.R 
        earlier <- function() 1
      R stage given: [architecture college-page definitions]
      browser stage given: reports-smoke.test.mjs all
      browser stage given: college.test.mjs
      browser stage given: holds.test.mjs
      browser stage given: page-loading.test.mjs
      
      == The suite script fails
      change analysis:
        R/modules/college.R                          rendered surface -> R + browser
        => the report tour: scripts/suite-reach.R gave no answer
             Error in parse(text = lines) : unexpected symbol
        => browser suites: reports-smoke (the whole report tour)
        => R tests the change reaches: 3 of 129 test files
             R/features/college-page.R: college-page
             with every focused run: architecture definitions
           The whole suite is ./run-tests.sh: the end-of-day gate, and the deploy's.
      -- the stages that passed, and the result
      PASS  e2e selector check
      PASS  R tests the change reaches (3 of 129 test files)
      PASS  app responds at http://localhost:3838/
      PASS  resource check
      PASS  warm up app
      PASS  app data surface
      PASS  e2e: reports (all)
        ALL 7 STAGES PASSED
        The R suite did not run whole: 3 of 129 test files, the ones this change
        reaches. ./run-tests.sh runs all of it.
      -- what was asked of the stand-ins
      suites asked about: R/modules/college.R
      with the earlier text of: ./R/modules/college.R 
      reach asked about: R/modules/college.R
      with the earlier text of: ./R/modules/college.R 
        earlier <- function() 1
      R stage given: [architecture college-page definitions]
      browser stage given: reports-smoke.test.mjs all
      
      == The R tests run in an image
      change analysis:
        R/features/college-page.R                    computation -> R suite
        => the whole R suite: it runs in the image, which this diff is not read against
      -- the stages that passed, and the result
      PASS  e2e selector check
      PASS  R test suite (Docker: cedar:ci)
        ALL 2 STAGES PASSED
      -- what was asked of the stand-ins
      R stage in the image
      
      == Shared code committed earlier in the day, and a page not committed yet
      change analysis:
        R/branches/dims.R                            computation -> R suite
        R/features/college-page.R                    computation -> R suite
        docs/users/college.md                        docs only
        => R tests the change reaches: 3 of 129 test files
             R/features/college-page.R: college-page
             with every focused run: architecture definitions
           Asked of what is not committed yet: the commits before it were checked as each was made.
           The whole suite is ./run-tests.sh: the end-of-day gate, and the deploy's.
      -- the stages that passed, and the result
      PASS  e2e selector check
      PASS  R tests the change reaches (3 of 129 test files)
        ALL 2 STAGES PASSED
        The R suite did not run whole: 3 of 129 test files, the ones this change
        reaches. ./run-tests.sh runs all of it.
      -- what was asked of the stand-ins
      reach asked about: R/features/college-page.R docs/users/college.md
      with the earlier text of: ./R/features/college-page.R 
        committed <- function() 1
      R stage given: [architecture college-page definitions]
      
      == Only text the app reads, beside a guide nothing reads
      change analysis:
        docs/_data/definitions.yml                   text the app reads -> R tests
        docs/users/college.md                        docs only
        => R tests the change reaches: 3 of 129 test files
             docs/_data/definitions.yml: waitlist
             with every focused run: architecture definitions
           The whole suite is ./run-tests.sh: the end-of-day gate, and the deploy's.
      -- the stages that passed, and the result
      PASS  e2e selector check
      PASS  R tests the change reaches (3 of 129 test files)
        ALL 2 STAGES PASSED
        The R suite did not run whole: 3 of 129 test files, the ones this change
        reaches. ./run-tests.sh runs all of it.
      -- what was asked of the stand-ins
      reach asked about: docs/_data/definitions.yml docs/users/college.md
      with the earlier text of: 
      R stage given: [architecture definitions waitlist]

# a suite that passed today on code it reads the same is not run again

    Code
      writeLines(c(
        "== The first run of the day: a pass of another day counts for nothing", run(
          "tree-1"), "", "== Again on the same code", run("tree-1"), "",
        "== Another page changed since, and a guide: neither suite reads either", run(
          "tree-2", since = c("R/modules/drops.R", "docs/users/college.md"), every = "SUITES drops page-loading"),
        "",
        "== The page changed since: its suite runs, and the smoke run is left out",
        run("tree-3", since = reach_example_page[[3]], every = "SUITES college degree-explorer"),
        "", "== A style sheet changed since: reach is not read for it, and both run",
        run("tree-4", since = "www/cedar-custom.css"), "",
        "== The suite's own file changed since", run("tree-5", since = "tests/e2e/college.test.mjs",
          edited = "college.test.mjs"), "",
        "== The app was started before the checkout's last edit: the suites run, and no pass is kept",
        run("tree-6", since = "www/cedar-custom.css", stale = "yes")))
    Output
      == The first run of the day: a pass of another day counts for nothing
        => browser suites: college reports-smoke
      browser stage given: reports-smoke.test.mjs smoke
      browser stage given: college.test.mjs
      -- the passes kept
      2000-01-01	college	-	tree-1
      <today>	reports-smoke	smoke	tree-1
      <today>	college	-	tree-1
      
      == Again on the same code
        => passed today on code they read the same, not run again: college reports-smoke
        => no browser suite left to run
      -- the passes kept
      2000-01-01	college	-	tree-1
      <today>	reports-smoke	smoke	tree-1
      <today>	college	-	tree-1
      
      == Another page changed since, and a guide: neither suite reads either
        => passed today on code they read the same, not run again: college reports-smoke
        => no browser suite left to run
      asked which suites the change since a pass reaches: R/modules/drops.R
      -- the passes kept
      2000-01-01	college	-	tree-1
      <today>	reports-smoke	smoke	tree-1
      <today>	college	-	tree-1
      
      == The page changed since: its suite runs, and the smoke run is left out
        => passed today on code they read the same, not run again: reports-smoke
        => browser suites: college
      asked which suites the change since a pass reaches: R/modules/college.R
      browser stage given: college.test.mjs
      -- the passes kept
      2000-01-01	college	-	tree-1
      <today>	reports-smoke	smoke	tree-1
      <today>	college	-	tree-1
      <today>	college	-	tree-3
      
      == A style sheet changed since: reach is not read for it, and both run
        => browser suites: college reports-smoke
      browser stage given: reports-smoke.test.mjs smoke
      browser stage given: college.test.mjs
      -- the passes kept
      2000-01-01	college	-	tree-1
      <today>	reports-smoke	smoke	tree-1
      <today>	college	-	tree-1
      <today>	college	-	tree-3
      <today>	reports-smoke	smoke	tree-4
      <today>	college	-	tree-4
      
      == The suite's own file changed since
        => passed today on code they read the same, not run again: reports-smoke
        => browser suites: college
      browser stage given: college.test.mjs
      -- the passes kept
      2000-01-01	college	-	tree-1
      <today>	reports-smoke	smoke	tree-1
      <today>	college	-	tree-1
      <today>	college	-	tree-3
      <today>	reports-smoke	smoke	tree-4
      <today>	college	-	tree-4
      <today>	college	-	tree-5
      
      == The app was started before the checkout's last edit: the suites run, and no pass is kept
        => browser suites: college reports-smoke
      note: these passes are not kept for the day. The app does not serve this
            checkout from a process started after its last edit; ./rebuild-and-test.sh
            restarts the local app.
      browser stage given: reports-smoke.test.mjs smoke
      browser stage given: college.test.mjs
      -- the passes kept
      2000-01-01	college	-	tree-1
      <today>	reports-smoke	smoke	tree-1
      <today>	college	-	tree-1
      <today>	college	-	tree-3
      <today>	reports-smoke	smoke	tree-4
      <today>	college	-	tree-4
      <today>	college	-	tree-5

# the end-of-day run adds the suites nothing has run in a week

    Code
      writeLines(c("== With an issue in hand: the check is the issue's", run(in_hand = reach_example_page[[
        1]]), "", "== Turned off", run(overdue = "0"), "",
      "== Two a run: the two that have never passed (the report tour, whole), in the runner's order",
      run(overdue = "2"), "",
      "== The next run: the two that are left, the longer-waiting first", run(), "",
      "== After that, none", run()))
    Output
      == With an issue in hand: the check is the issue's
      
      == Turned off
      
      == Two a run: the two that have never passed (the report tour, whole), in the runner's order
        => not passed in seven days, run with these: reports-smoke holds (the whole report tour)
           2 more are waiting their turn (CEDAR_OVERDUE_SUITES=2 a run)
      browser stage given: reports-smoke.test.mjs all
      browser stage given: holds.test.mjs
      
      == The next run: the two that are left, the longer-waiting first
        => not passed in seven days, run with these: nav dfw-rates
      browser stage given: nav.test.mjs
      browser stage given: dfw-rates.test.mjs
      
      == After that, none

# a run says what each stage took, keeps it, and --times reads it back

    Code
      writeLines(c("== After a run that passed", after_result(passed), "",
      "== After a run whose browser suite failed", after_result(failed), "",
      "== --times", steady(run("--times"))))
    Output
      == After a run that passed
        time by stage
           m:ss  e2e selector check
           m:ss  R test suite
           m:ss  app responds at http://localhost:3838/
           m:ss  resource check
           m:ss  warm up app
           m:ss  app data surface
           m:ss  e2e: nav
           m:ss  in all  (./run-tests.sh --times: earlier runs)
      
      == After a run whose browser suite failed
        time by stage
           m:ss  e2e selector check
           m:ss  R test suite
           m:ss  app responds at http://localhost:3838/
           m:ss  resource check
           m:ss  warm up app
           m:ss  app data surface
           m:ss  e2e: nav
           m:ss  in all  (./run-tests.sh --times: earlier runs)
      
      == --times
      the last 2 of 2 runs (<the history>)
        when              commit      total  R tests  browser  result  what
        <when>            <commit>  m:ss     m:ss     m:ss  pass    --e2e nav
        <when>            <commit>  m:ss     m:ss     m:ss  fail    --e2e nav
      
      the slowest R test files, the last time the whole suite ran (<when>          ):
           61.0 s  test-slow.R
            7.5 s  test-middling.R
            0.4 s  test-quick.R

# after a failed browser stage the runner says what the app's container shows

    Code
      writeLines(c("== The R process was killed for memory and another has started",
        killed$said, "", "== The R process is gone and none has started yet", dead$
          said, "", "== The container restarted", restarted$said, "",
        "== Nothing happened to the container", nothing$said, "",
        "== The container stopped", gone$said, "",
        "== The disk is nearly full and the app answers 500", full$said))
    Output
      == The R process was killed for memory and another has started
      What the app's container says (cedar-test-app):
        - The app's R process is not the one the suites began with (pid 275 then, 3120 now).
          Every session open when it went was dropped, so the step that failed is probably not the cause.
        - Docker reports a process in it killed for memory (OOMKilled: true).
          Usually a second CEDAR container is up, or courses are built ahead (CEDAR_PRELOAD_COURSES):
          docs/developers/e2e-testing.md, the browser stages are memory-bound.
        memory now: cedar-test-app  3.41GiB / 3.83GiB
      
      == The R process is gone and none has started yet
      What the app's container says (cedar-test-app):
        - The app's R process is not the one the suites began with (pid 275 then, none running now).
          Every session open when it went was dropped, so the step that failed is probably not the cause.
        memory now: cedar-test-app  3.41GiB / 3.83GiB
      
      == The container restarted
      What the app's container says (cedar-test-app):
        - The container itself restarted during the suites.
        memory now: cedar-test-app  3.41GiB / 3.83GiB
      
      == Nothing happened to the container
      What the app's container says (cedar-test-app):
        - Nothing here explains the failure: the R process is the one the suites began with, no process was killed for memory,
          the disk has 10.0 GiB free and the app answers. Read the suite's own output above.
        memory now: cedar-test-app  3.41GiB / 3.83GiB
      
      == The container stopped
      What the app's container says: no running container publishes port 3838.
        - cedar-test-app was running before the suites and has stopped: docker logs cedar-test-app
      
      == The disk is nearly full and the app answers 500
      What the app's container says (cedar-test-app):
        - The disk has 0.2 GiB free. Docker stops, or answers with input/output errors, as it fills.
        - The app answers 500: it stopped as it started. docker logs cedar-test-app 2>&1 | grep -B 5 'Execution halted'
        memory now: cedar-test-app  3.41GiB / 3.83GiB

# the runner stops before any stage when the disk is short

    Code
      writeLines(short$said)
    Output
      [disk] Not enough free disk to run the tests: 1.0 GB free, 2 GB wanted.
      [disk] With the disk full, Docker hangs and a run stops halfway without saying why.
      [disk] What Docker holds:
      [disk] Free some space and run it again, or set CEDAR_MIN_FREE_GB=0 to run it anyway.

