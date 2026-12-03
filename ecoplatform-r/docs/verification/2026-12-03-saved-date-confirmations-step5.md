# Saved date confirmations: Step 5 verification

Date: 3 December 2026. Scope: persist confirmed date columns/formats and their
separate confirmation evidence. No staging, commit or push; stop for approval.

## Inspection and implementation

Inspected the date confirmation module, date declaration save service, immutable
configuration repository, date-selection scope and frozen validation request path.
Mappings already persisted exact positions/original headers and formats, but
separate session confirmations were lost. Added actual event timestamps/stamps
and guarded export; validated them against exact declarations/context/operator
before saving canonical date-selection-1.0/date-confirmation-1.0 JSON metadata.
Existing configuration hashing, append-only revisions and run freezing are reused;
no database migration or scientific-rule/source change.

Saved receipts include authoritative table/column bindings, source resource hash,
catalogue version, reviewed configuration/hash, workspace/request and operator.
Untouched table selections/receipts survive scoped edits. Replaced tables drop
deselected mappings and receipts. Programmatic/legacy calls without recorded
separate events remain supported without invented events. Saved formats reload as
editable drafts requiring confirmation for a new guided run.

## Test evidence

Tests were written and run before implementation. Missing confirmation argument
and export API reproduced the absent persistence. Red log outside checkout:
tmp/saved-date-confirmations-red.log.

Final new suite: **102 assertions passed**, zero failures, errors, warnings or
skips. Covers exact persistence, duplicate headers/positions, split month/year
precision, original metadata/history/source, invalid/missing/false/stale receipt
rejection without writes, multiple-source scope preservation, deselection,
programmatic compatibility, real guided events, frozen run evidence after later
edits, reopened repository/fresh-session restoration and clearing final selections.
Log outside checkout: tmp/saved-date-confirmations-review-green.log.

One fresh read-only review found final-selection clearing missing from the old
save path. A service and geography-only guided regression reproduced it. Explicit
empty table replacements now clear mappings/receipts and preserve other table
choices; the combined geography save uses one revision. Review also identified a
qualified source-header provenance concern in the existing declaration service.
A mutated-request header test reproduced it. Saving now compares source schema,
parser, header mode and record separator using a bounded one-row preparation,
and builds mappings from source headers. The read is not a full-validation pass.
Both regressions failed before the fix and pass afterward. Red log:
tmp/saved-date-confirmations-review-red.log.

Isolated package installation passed, including loading from temporary/final
locations. The installed Shiny smoke performed the real separate confirmation
actions, saved their exact events and manually chosen order, reopened the repository
and verified unchanged history/source. Logs outside checkout:
tmp/saved-date-confirmations-install.log and tmp/saved-date-confirmations-installed-smoke.log (exit 0).

Final related regression suite: **373 assertions passed**, zero failures, errors,
warnings or skips. Includes saved/separate confirmations, ranking, guided date
workflow, split partial dates, calendar Shiny and date/geography integration.
Log outside checkout: tmp/saved-date-confirmations-focused-final.log.

Complete tools/test-step1.R suite: **3,048 assertions passed**, zero failures,
errors, warnings or skips; exit 0. Includes all 2,946 prior assertions plus 102
new Step 5 assertions. Calendar, geography, large-dataset, source binding,
partial-date, ranking/sampling, Shiny, persistence, recovery and worker regressions
passed. Log outside checkout: tmp/saved-date-confirmations-full.log.

Final git diff --check passed. Index is empty and HEAD remains
37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit or push was performed.
Step 5 is complete and stops for user approval before any further work.
