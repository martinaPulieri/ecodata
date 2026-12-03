# Save confirmed date columns and formats: Step 5

**Authorisation:** Step 4 approved; inspect code and implement Step 5 only. No
staging/commit/push; stop for approval before any further work. Conversation is spec.

**Inspection:** save_date_declarations already appends executable mappings with
positions/original headers and exact pattern IDs. metadata$date_format_selection
stores only mapping IDs, while Step 4's independent confirmation state is lost.
Configuration snapshots are canonical JSON with integrity hashes; validation
submission already freezes the complete configuration. No SQL migration is needed.
The saved selection scope currently replaces all IDs even when only some tables
are replaced, so preserving other tables' saved choices needs explicit coverage.

**Design:** Capture actual actor/time/binding stamp on each accepted column and
format confirmation action. Export receipts only after current confirmation
guards pass. Guided Run supplies them to save_date_declarations; service validates
exact context, table/roles/positions/pattern, actor and both stages before saving.
Persist canonical date-selection-1.0 metadata with active mapping IDs and validated
date-confirmation-1.0 receipts including authoritative schema/header references,
resource byte hash, catalogue version, base config/hash, workspace and request.

Replace selections/receipts for edited tables, preserve active selections/receipts
for untouched tables, and remove deselected mappings/receipts together. Earlier
revisions remain immutable. Programmatic/legacy declarations remain supported
without inventing separate confirmation events; missing receipts stay missing.
Restored selections/formats remain editable and require new session confirmation.
Existing validation snapshots retain the new metadata through their existing path.

**Files:** R/mod_date_confirmations.R (event receipts/export),
R/service_date_information.R (optional receipts, merge/save), new
R/date_selection_persistence.R (validate/build metadata), R/mod_date_information.R
(pass receipts, saved-choice guidance), tests/testthat/test-saved-date-confirmations.R.

**Boundary:** No automatic suggestion confirmation, date conversion, new calendar
or geographic checks, changed SQL schema or source edits. No new dependencies.

- [x] Tests first: accepted actions and exact persistence, changed/missing/false
  or stale receipts rejected without writes, legacy compatibility, scoped table
  replacement/deselection, split precision, fresh-session restoration and frozen
  validation configuration after subsequent edits.
- [x] Implement receipts, validation/metadata merging and guided integration.
- [x] Focused tests, one read-only review, isolated install/smoke and full suite.
- [x] Document results and stop for approval, with no staging/commit/push.

## Ledger

Baseline: Step 4 full suite passed 2,946 assertions. Preserve its uncommitted code
and approved Steps 1–3. Existing configuration persistence and run freezing are
reused. No claim of separate confirmation is added to legacy/programmatic calls.

New persistence tests passed 87 assertions initially. Read-only review found final
selection clearing missing; explicit service clearing and geography-only UI tests
reproduced it. Added empty replacement support and same-revision geo integration.
Also reproduced caller-mutated source headers; added bounded authoritative schema/
parser/header/record-separator checks. This avoids a second full value scan.
Final new suite passes 102 assertions. Installed package build/smoke pass, including
reopening saved real Shiny events. Final related/full suites are running; do not
edit R/rule files until they finish. Logs outside checkout:
tmp/saved-date-confirmations-focused-final.log and tmp/saved-date-confirmations-full.log.
Remaining: final suite results, documentation/Git checks, stop for approval.

Final related suite passed 373 assertions, zero failures/errors/warnings/skips.
The full suite is still running; no R/rule changes since its start. Remaining:
full-suite result and final Git/documentation checks only.

Task complete: full tools/test-step1.R passed 3,048 assertions, zero failures,
errors, warnings or skips (exit 0). Final git diff --check passed; index empty,
HEAD unchanged at 37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit
or push. Verification: docs/verification/2026-12-03-saved-date-confirmations-step5.md.
Stop for user approval before further work.
