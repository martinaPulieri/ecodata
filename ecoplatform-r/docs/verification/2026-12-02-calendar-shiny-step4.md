# Calendar validity Step 4 verification

Date: 2 December 2026. Scope: approved Shiny integration only. No commit or push;
stop before Step 5.

## Inspection and implementation

Both Run entry points already submit immutable managed requests. Existing Results
read saved lexical contracts with calendar validation disabled. Added a supervised
session worker and Shiny controller, registered by both Run entry points, using
the submitted run's frozen configuration, source and application fingerprints.
No calendar persistence schema, historical contract or saved-result reader changed
in Step 4. Calendar output is explicitly labelled session-only throughout the UI.

The worker reuses the approved calendar core and pinned lexical catalogue. It
checks cancellation/integrity, preserves original strings and supplied precision,
limits output by the submitted budget and reports coverage. The controller rejects
stale worker context and discards cancelled output. Session end stops its workers.
Results add counts, coverage, classification filters, pagination, separate format
and calendar verdicts, and explanations.

## Verification

- New tests initially failed because the session service/controller were absent.
- Focused Shiny suite: 59 assertions passed, no failures, errors, warnings or skips.
  Includes both Run paths, partial precision, snapshots, duplicate submissions,
  pagination, coverage limits, historical isolation and no durable calendar output.
- Read-only review found pagination controls reset when another assessment updated,
  and ready output survived a parent cancellation request until terminal status.
  Four failing assertions reproduced these issues; fixes preserve validated control
  values and treat the parent's cancellation request as immediately invalidating
  calendar output. Re-review found no remaining actionable issues in scope.
- Isolated R package installation passed. A real installed-package background worker
  returned impossible_date and valid_date for a synthetic two-row file, with no
  saved result. Initial smoke had host locale startup warnings; repeating with
  LC_ALL=English_United States.utf8 passed cleanly (exit 0).
- Live Shiny browser acceptance used three synthetic files at localhost:8795.
  Full date: missing 1, mismatch 2, impossible 1, valid date 1. The impossible
  filter displayed only source row 1, 30/02/2020, with Matched / Invalid and
  February 2020 has 29 days. Month/year: missing 1, incomplete 1, impossible 1,
  valid month/year 1; explanations explicitly infer no day. Year-only: missing 1,
  impossible 1, valid year 2, preserving original 0001. Background progress appeared.
  After reload, saved format results remained and the UI explicitly reported no
  calendar assessment for that historical run.

Full regression suite (`tools/test-step1.R`): **2,425 assertions passed**, zero
failures, errors, warnings or skips; process exit 0. Evidence is in
`tmp/calendar-shiny-final-full.log` outside the checkout. Isolated installation
completed with exit 0 (`tmp/calendar-shiny-final-install.log`).

Final `git diff --check` passed. HEAD remains
`731494d17822f51b427b827b4ef68779baedef20`; no commit or push was performed.

Step 5 durable calendar persistence remains unimplemented pending user approval.
