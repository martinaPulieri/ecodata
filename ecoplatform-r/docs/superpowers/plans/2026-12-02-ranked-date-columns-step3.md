# Ranked date-column display: Step 3 implementation plan

**Authorisation:** User approved Steps 1 and 2 and requests Step 3 only. Inspect
existing code, implement display/ranking, do not stage/commit/push, and stop for
approval before Step 4. The conversation's approved proposal is the spec.

**Inspection:** prepare_date_information already prepares one positional format
hint per field using Step 2's distributed sample. The Shiny date panel currently
lists all fields in source order; examples appear only after field selection.
Saved selections and manual format overrides are already restored separately.

**Design:** Add a pure rank_date_columns(fields) consumer of existing hints;
attach its ranked output to each prepared date_fields table. Add a Shiny display
helper showing rank, positional header, evidence, sampled formats/counts and
three original examples with data-row numbers. Group the existing column picker
into ranked suggestions followed by all other columns, retaining every column
exactly once and keeping saved selections. Never auto-select a suggested column.

Ranking is a transparent evidence order, not a probability: header plus values;
value evidence beyond bare years; header alone; bare years without header clues.
Within each tier use descending recognised fraction, then recognised count, then
source position. Ambiguous formats do not reduce column rank. Year-like values
always carry a semantic caution. Unsupported/mixed/blank named columns remain
available; no suggestion means explicit manual-selection guidance.

**Boundary:** No new confirmation controls or persistence changes (Step 4/5),
new date formats, source modifications, calendar/geographic rules or selection
of a date role. Format matching is not a validity verdict. Split selectors keep
their existing behaviour. No new dependencies. Work continues on the existing
feature checkout to preserve the approved uncommitted Steps 1/2.

## Task 1: rank and display suggestions

- [x] Write failing tests for ranking tiers/ties, label independence, ambiguous
  dates, numeric-year caution, duplicate/blank headers and original examples.
- [x] Add R/date_column_ranking.R and R/ui_date_suggestions.R; integrate into
  R/service_date_information.R and R/mod_date_information.R. Add scoped CSS.
- [x] Test real Shiny output, grouped choices, manual noncandidate selection,
  no automatic field selection/writes, saved choices and manual format overrides.
- [x] Run focused tests, read-only review, full tools/test-step1.R suite,
  isolated package installation and browser visual check on synthetic data.
- [x] Record results and stop for user approval; no commit/push.

## Progress ledger

Pre-flight: service produces positional sampled hints; ranker consumes them;
UI consumes ordered suggestions without re-reading/resampling source data.
Baseline: Step 2 full suite passed 2,845 assertions, zero failures/errors/warnings.
Implementation decisions above are within the approved Step 3 display scope.

## User-requested pause: 2 December 2026

Implementation and browser layout correction are present, uncommitted. New tests
passed 40 assertions; related suite passed 409 with zero failures/errors/warnings.
Read-only review was clean. Final isolated package install/smoke passed. Browser
verified ranked groups, original examples, sample counts and unresolved ambiguity.
Synthetic preview remains at http://127.0.0.1:8803 with runtime
C:/Users/tina_/AppData/Local/Temp/ecodata-date-step3-preview; the user's existing
runtime/data were not changed.

The full suite was stopped at the user's explicit pause request; it had reached
shiny-clarifications without a reported failure, but is NOT a completed green run.
Resume by running the full tools/test-step1.R suite (log outside checkout:
tmp/ranked-date-columns-full.log), then update verification documentation and run
final Git checks. Do not claim Step 3 complete until those checks finish. No
staging, commit or push was performed. Wait for the user to resume; do not begin
Step 4 without approval.

## Resumed: 3 December 2026

User requested resumption. Inspected checkpoint and current working files;
HEAD remains 37f82e024ece2cf2efe4065294eb7b9642bd40b4. No implementation changes
are needed. Full regression suite restarted from the beginning with fresh log
tmp/ranked-date-columns-full-resumed-20261203.log outside the checkout. Remaining
gate: completed full-suite result, verification record and final Git checks.

Task 1: complete. Fresh full tools/test-step1.R run on 3 December passed 2,885
assertions with zero failures, errors, warnings or skips (exit 0). Log:
tmp/ranked-date-columns-full-resumed-20261203.log outside the checkout. Final
git diff --check passed; index empty and HEAD unchanged. No implementation
changes, staging, commit or push occurred during resumption. Step 3 is complete;
stop for approval before Step 4.
