---
title: Holds
parent: User Guide
nav_order: 17
---

# Holds
{: .fs-9 }

**Which holds stop students registering?**
{: .fs-6 .fw-300 }

---

A hold is a flag an office puts on a student's record: the Bursar for a
balance, an advisement center until the student meets an advisor, Admissions
for a missing document. Some holds stop a student registering until the office
lifts them; others stop only a transcript, or nothing at all. Holds lives
under **Bird's Eye > Holds**.

The page is built in steps. **Hold Codes**, the first, lists every kind of hold
and what it stops. The next steps read those holds against whether students
come back the next term, and when they register.

## Hold Codes

Every hold code students have had, and every code the institution's list
names, one row each:

- **Stops registering** is what the institution's hold-code file says: Yes,
  No, **Not decided** (the file has the code but nobody has said), or **Not in
  the file**. A code that is not decided is never taken to stop nothing.
- **Kind** says what the hold is for. *A step everyone takes* is placed on a
  whole group as something each must do, meeting an advisor or attending
  orientation, so having one is ordinary. The others (money owed, conduct,
  admissions, records, health) are placed on a student for a reason of their
  own.
- **Students** and **Holds** count each student's holds as their latest pull
  of the report lists them. **Started** gives the years the code's holds began.
- **Source** is where the answer came from: a web page, or who said so and
  when. **File** links to the code's line in the hold-code file, or to the file
  when the code has no line yet.

The lead sentence says how many codes are not decided and what share of all
holds they make up. Codes not decided come first in the table.

**Terms Pulled** lists each term the Student Holds report was pulled for, the
day of the pull, and how many students and holds it listed. A pull lists every
hold its students have had in the ten years before the pull, ended or not.
The bar at the top gives the same coverage in one line.

## Deciding a code

The answers live in one file in the CEDAR repository,
`institution/<id>/hold_codes.csv`, one line a code:

| Column | What goes in it |
|---|---|
| `hold_code` | the code as the report gives it (`AV`, `BP`) |
| `hold` | its name |
| `blocks_registration` | `TRUE` if the hold stops the student registering, `FALSE` if it does not, blank while nobody has said |
| `kind` | `step`, `money`, `conduct`, `admissions`, `records`, `health`, or blank |
| `source` | where the answer came from: a URL, or who said so and when. Required once `blocks_registration` is filled in |
| `note` | anything a later reader needs |

**Edit hold_codes.csv** on the page opens the file in GitHub's editor; a
change is a pull request, and the app reads it when it next starts. When the
report has codes the file lacks, **Codes to Add** gives their rows ready to
paste in, with the decision left blank.

Where to find the answers: at a Banner institution, the hold-type table
(STVHLDD) records for each code whether it stops registration, and the
registrar's office can export it. Many registrars also publish a page of hold
codes and what each restricts. A code no source settles stays blank, with what
is known in its note; a guess is never entered as an answer.

## What this page cannot tell you

- **Which students a hold stopped.** A hold that stops registering stands in
  a student's way; whether it kept anyone from coming back is the question of
  the next step, which reads holds against returning.
- **Holds since the last pull.** A hold's dates are known up to the day it was
  pulled. One still open then may have been lifted since.
- **Why a hold was placed.** The report carries the reason staff typed on
  each hold, which can name people. CEDAR keeps it out of the app and never
  shows it.
