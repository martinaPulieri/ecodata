# Separate date-column and format confirmations: Step 4

**Authorisation:** Step 3 approved; implement Step 4 only after code inspection.
No staging, commit or push; stop before Step 5. Approved conversation is the spec.

**Inspection:** workspace_date_information currently shows ranked suggestions and
editable format controls but Run simultaneously confirms/saves both. Selected
formats can be suggested or restored from a saved mapping. The existing bound
button helper sends context payloads. Geography-only runs share the guided Run.

**Design:** One explicit Confirm date column(s) action per table confirms exact
selected positional bindings/structure. Each selected field then has its own
Confirm date format action. Split full/month-year/year-only groups confirm their
component bindings first and numeric format second. Suggestions/saved choices
are editable drafts, never confirmations. Format controls remain visible, while
format confirmation requires column confirmation and a chosen supported format.

Add session-only confirmation state in R/mod_date_confirmations.R with exact
context/request/table/structure/column/format stamps. Clear column and format
confirmations when bindings change; clear only the affected format confirmation
when its format changes. Changing away and back still requires reconfirmation.
Reject stale button payloads and server-side Run attempts lacking confirmations.
Keep manual choices, saved formats, ambiguous blank format choice, full-row
validation and geography-only runs. Existing Run saves declarations through its
existing service; durable confirmation audit/schema changes are deferred to Step 5.

**Integration:** Add independent confirmation outputs to mod_date_information;
gate guided Run in both enabled state and handler. Do not recreate selectors when
confirming; preserve manual overrides. No new dependencies, formats, date/geo rules
or source edits. Work in existing feature checkout, preserving approved Steps 1–3.

- [x] Tests first: separate stages, inferred and ambiguous formats, no writes on
  confirmation, stale/missing events, field/format/context invalidation, multiple
  fields, split partial precision and successful existing Run after both stages.
- [x] Implement session confirmation module and integrate controls/Run checks.
- [x] Update existing guided interaction tests to use the new explicit actions;
  verify geography-only and saved/manual paths still work.
- [x] Focused tests, one read-only review, full suite, isolated install/smoke and
  real browser check; document results and stop for approval before Step 5.

## Ledger

Baseline: Step 3 full suite passed 2,885 assertions on 3 December 2026.
Pre-flight: confirmation module consumes existing table/input/format bindings;
Run consumes its readiness guard. No saved confirmation evidence is added here.

New tests reproduced missing confirmation guard and absent API before code.
Final new tests pass 61 assertions. Related final suite passes 271 assertions,
zero failures/errors/warnings/skips. Read-only review found one unreadable-table
stale-input issue; a new test reproduced it and the readable-scope/status-stamp
fix passes. No other review issue. Installed package build/smoke and real browser
two-stage workflow pass. Full suite running with log outside checkout:
tmp/separate-date-confirmations-full.log. Do not edit R/rule files during the run.
Remaining: full-suite result, verification record and final Git checks; stop before
Step 5 and do not stage/commit/push.

Task complete: full tools/test-step1.R passed 2,946 assertions with zero failures,
errors, warnings or skips (exit 0). Final git diff --check passed, index is empty,
and HEAD remains 37f82e024ece2cf2efe4065294eb7b9642bd40b4. Verification record:
docs/verification/2026-12-03-separate-date-confirmations-step4.md. No staging,
commit or push. Stop for user approval before Step 5.
