# Calendar results saving Step 5 verification

Date: 2 December 2026. Steps 1–4 approved; Step 5 authorised. No commit or push.
Stop for approval before further work.

## Inspection and implementation

Inspection found schema v3 already stores generic immutable per-family mappings,
rows and summaries. The managed worker stages output outside the write transaction,
then commits payload, normalised details and the terminal event atomically after
source/code/ownership/cancellation checks. Step 4's independent session worker
could not provide durable results or share that finalisation boundary.

New date requests freeze calendar-rules-1.0, policy CAL-1.0 and core 0.2 with a
canonical snapshot hash. The same managed worker derives a separate calendar
family from the exact lexical original rows and scoped contexts. Typed calendar
rows include original field/value/mapping/row identities, the full assessment,
format/calendar dimensions, precision, explanations and rule hash. They use the
existing mapping/row/filter indexes; no schema upgrade or new dependency is needed.
Enabled runs use validation-run-1.1, calendar-evaluation-1.0 and calendar-row-1.0.
Direct lexical services and their contracts remain unchanged.

Shiny replaces transient workers with saved SQL summaries, filters and pagination.
Both Run entry points use one app-owned background process. Provenance includes
saved calendar policy/engine/catalogue/hash. Historical frozen requests without
calendar rules remain lexical-only and never acquire backfilled assessments.

## Tests and review

- Persistence tests first failed on absent frozen rules, saved calendar families
  and SQL detail kind. Shiny tests first failed on the missing saved-results UI.
- Initial focused persistence/Shiny suites: 94 assertions passed, no failures,
  errors, warnings or skips. Coverage includes reopen/removal/configuration edits,
  unavailable current rules, original zeros, partial precision, SQL filter/page
  identities, budget and disabled-check limitations, whole-run cancellation,
  atomic insert rollback, source changes during staging, independent family
  failure, old-run isolation, both Run buttons and a fresh Shiny session.
- Read-only review found disabled declared patterns could bypass the lexical
  engine. Six failing assertions reproduced the problem. An additional allowed
  conflicting date-order declaration reproduced three related failures. Both now
  produce Not assessed with a configuration reason before calendar arithmetic.
  Final gate suite: 11 assertions passed, no failures/errors/warnings/skips.
  Re-review found no remaining actionable issues in the fixes.
- Replaced the prior session-only test contract with saved-output tests; Step 4's
  previous verification document remains a historical record. Updated an existing
  Shiny assertion for the new explanation that both saved dimensions are separate.
- Final isolated package installation passed. The installed package's real
  supervised managed worker saved impossible_date and valid_date for a synthetic
  file; reopening its repository retained the exact payload, rows and counts.

## Live Shiny acceptance

Used a separate temporary runtime with synthetic full-date, month/year and
year-only files on localhost:8796. New runs saved missing 1, mismatch 2,
impossible 1 and valid date 1 for the full-date file. Saved row 1 retained
30/02/2020, Matched / Invalid and the February 2020 explanation. The impossible
filter returned only that source row. The year file saved missing 1, impossible 1
and valid year 2, retaining original 0001. Browser reload retained those results
and showed the saved CAL-1.0 / calendar-rules-1.0 / core 0.2 provenance.

Stopped and restarted the synthetic Shiny process with final code and the same
runtime. Results still displayed the saved year classifications, original 0001,
policy and engine without submitting another validation run.

Final full suite (`tools/test-step1.R`): **2,471 assertions passed**, zero failures,
errors, warnings or skips; process exit 0. Evidence is in
`tmp/calendar-saving-final-full.log` outside the checkout. Final isolated install
and real managed-worker/reopen smoke also exited 0 (`calendar-saving-final-install.log`
and `calendar-saving-installed-smoke.log` in the same scratch folder).

A pre-fix full run was deliberately stopped after review identified the gate
defect; it is not counted as verification of final code.

Final `git diff --check` passed. HEAD remains
`731494d17822f51b427b827b4ef68779baedef20` on feat/partial-split-dates.
No commit or push was performed. Step 5 is ready for user approval; no further
step is authorised by this implementation.
