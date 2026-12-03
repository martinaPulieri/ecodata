# Date selection UI simplification

User instruction supersedes the earlier two-stage confirmation design: remove
both suggestion sections and confirmation buttons, retain dropdown suggestions,
require date columns and format and report missing selections when Run is clicked.
No commit/push; preserve all earlier changes. Baseline 3,532 passing assertions.

Use the existing feature checkout/branch, HEAD37f82e0. Keep recognition/ranking,
calendar/geography rules and legacy saved confirmations readable.

Design: dropdowns alone show ranked single/component columns and suggested
formats. New formats start with Choose a format, even when a suggestion is
unambiguous; saved choices/manual overrides remain editable. Split structures
also get an explicit numeric-format dropdown. No suggestion tables/Use buttons.
No separate confirmation action. Run validates the exact current editable inputs
before saving/submitting and stays clickable for incomplete selections so errors
can be shown. Context/loading/submitted/inactive guards still apply.

Ruling: add explicit No date fields per table to support geography-only data and
archive tables without dates; blank required controls are never an implicit skip.
Ruling: Run saves the selected mapping through the existing contract without
fabricating two historical confirmation-button events. Existing receipts/history
remain readable; replaced mappings lose obsolete receipts through the existing
snapshot function. No new persistence schema is required.

- [x] Tests first: removed sections/buttons; single/component suggestions remain
  in dropdowns; placeholder formats; mandatory missing/invalid/duplicate bindings
  and mismatched formats cause errors/no writes; explicit no-date opt-out;
  valid Run saves edited selections, partial precision, no invented receipts.
- [x] Implement dropdown helpers and pure draft validation; simplify date module.
- [x] Update obsolete confirmation/table tests while retaining compatible saved
  history, source-integrity, full/partial validation, reload and sample coverage.
- [x] One fresh review, actual-browser checks, installed package and full suite.
- [x] Document final behavior, Git checks, no commit/push, stop for approval.

## Ledger

Inspection: mandatory gates currently depend on confirmation stamps and disable
Run while incomplete; component suggestions only appear in the table. Both must
change together. Existing saver accepts declarations without confirmation events,
which preserves backward compatibility and avoids invented UI receipts.

Initial tests observed missing behavior before code. New suite passed 24 checks.
Review's mixed-mapping replacement finding reproduced three failures; guarded
before writes. Grouped-option/JSON-tag test expectations updated for real Shiny
markup. Actual isolated browser and installed package checks pass, including
missing selection errors and direct valid Run. Source/rule files frozen during
final related/full regression runs. No date fields restoration is session-only
(documented minor limitation). Legacy records/rules remain unchanged.

An additional consistency regression caught excluded age_years promoted in the
year-only dropdown by numeric evidence. Test observed two failures, then exclusion
guard added. Old full run interrupted before edit. Final related/full run and
installation refreshed; no further R/rule edits during final verification.

Final related suite passed 969 assertions, zero failures/errors/warnings/skips.
Final installed package smoke passed. App 8810 and its tab refreshed to final code
without another save/preview. Full suite and final Git checks pending.

Final full suite passed **3,427 assertions**, zero failures/errors/warnings/skips,
exit 0 (tmp/date-ui-full-final.log). The suite count reflects replacement of
superseded confirmation/table tests with dropdown/mandatory-selection tests.
Final related suite passed 969. Isolated install/smoke and actual browser checks
passed. Git diff --check clean, index empty and HEAD37f82e0 unchanged. Complete;
no staging/commit/push. Await user review/approval before further work.
