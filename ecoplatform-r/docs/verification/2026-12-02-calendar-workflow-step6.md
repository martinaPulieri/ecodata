# Calendar validity Step 6: complete workflow verification

Date: 2 December 2026. Steps 1–5 approved; Step 6 authorised. No commit/push or
later scientific work. The implemented platform is shown after verification.

## Inspection and scope

Inspected the calendar core, lexical mapping/format gates, saved-family service,
atomic finalisation/SQL readers, saved Shiny calendar module and both Run paths.
Existing tests cover leap/range policy, partial precision, disabled checks,
cancellation, rollback, source integrity, historical results and saving.

Step 6 adds cross-layer acceptance tests and documentation. No production R,
rule catalogue or database schema change was needed. No new temporal rules,
conversion, Darwin Core mapping or Harmonisation work was introduced.

## New acceptance tests

`tests/testthat/test-calendar-workflow.R` and its synthetic fixture exercise eight
confirmed groups in one source: DD/MM/YYYY, separate day/month/year, separate
month/year, separate year, YYYY-MM, timestamp date component, interval endpoints
and two-digit years. Four source rows produce 32 per-group classifications.

| Classification | Expected saved count |
| --- | ---: |
| Missing | 8 |
| Incomplete | 1 |
| Format mismatch | 2 |
| Impossible date | 6 |
| Valid date | 2 |
| Valid month/year | 5 |
| Valid year | 2 |
| Calendar date valid (timestamp) | 2 |
| Calendar dates valid (interval) | 2 |
| Not fully assessable | 2 |
| Not assessed | 0 |

Literal expectations are compared with the core, saved payload and SQL row
classifications. SQL counts reconcile to 32. The 21 format-matched records
include impossible dates and unresolved two-digit years; they do not imply
calendar validity. The same missing day is Incomplete for a full split group
and valid at month precision for a month/year group. No day is inferred.

Checks also verify exact original bytes, original 0001, mapping/row identity,
configuration and rule snapshot hashes, SQL filter/pagination agreement with a
fresh Shiny session, submitted formats surviving a newer saved configuration,
and deterministic scientific output when rerunning the exact old revision.
Timestamp time validity and interval ordering remain explicitly unassessed.

Focused acceptance: **157 assertions passed**, zero failures, errors, warnings
or skips; exit 0 (`tmp/calendar-workflow-focused.log` outside the checkout).
Read-only review found no actionable issue in these tests or their coverage.

## Installed-package execution

Fresh isolated package installation passed. The installed package's actual
supervised managed worker ran in a separate process, saved impossible_date and
valid_date for a synthetic file, and retained exact payload, rows and counts
after reopening the repository. Both installation and smoke exited 0.
Evidence: `tmp/calendar-workflow-install.log` and
`tmp/calendar-workflow-installed-smoke.log` outside the checkout.

## Live Shiny browser acceptance

Used a separate temporary runtime, ecodata-calendar-step6-review, on localhost:8797.
All data are synthetic. Walked through Save and generate preview → Next → select
the date field → explicitly choose DD/MM/YYYY → Run validation. Observed the
background progress bar and separate date/calendar progress, then saved Results.

| Original value | Expected and observed result |
| --- | --- |
| 30/02/2020 | Matched / Invalid / Impossible date; February has 29 days |
| 29/02/2020 | Matched / Valid / Valid date |
| 29/02/1900 | Matched / Invalid / Impossible date; February has 28 days |
| 29/02/2000 | Matched / Valid / Valid date |
| 2020-02-29 | Format mismatch / Calendar not assessed |
| blank | Missing / Calendar not assessed |
| literal NA | Format mismatch, retained as text |
| nonblank surrounding spaces | Format mismatch, original spaces retained |

Summary: missing 1, mismatch 3, impossible 2, valid date 2. Impossible-date filter
returned only the two expected source rows. Reload retained the eight saved
calendar records and exact policy/engine provenance. Switched sources to verify
month/year outcomes (valid 1, impossible 1, incomplete 1, missing 1) and year-only
outcomes (valid 2, impossible 1, missing 1), including original 0001 and no inferred
components. Returned to the full-date results for the final demonstration.

Restarted the synthetic Shiny app in a persistent hidden R process and reopened
Results. All eight classifications and the same summary counts remained, without
submitting another validation. The app is left running for the user's review.

## Final verification and approval boundary

Full suite (`tools/test-step1.R`): **2,628 assertions passed**, zero failures,
errors, warnings or skips; process exit 0. This includes all 157 new workflow
assertions and the existing core, partial-date, saving, safety and Shiny tests.
Evidence: `tmp/calendar-workflow-full.log` outside the checkout.

Final `git diff --check` passed. HEAD remains
`731494d17822f51b427b827b4ef68779baedef20` on feat/partial-split-dates.
No commit, push or later-step work was performed. Step 6 is ready for user
approval. The visible platform handoff follows the final test report.
