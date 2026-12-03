# Separate date confirmations: Step 4 verification

Date: 3 December 2026. Scope: explicit independent column and format confirmation
in the guided Shiny workflow. No staging, commit or push; stop before Step 5.

## Inspection and implementation

Inspected the date preparation service, date information module, bound buttons,
ranked suggestions and existing date/calendar/partial/geographic Run tests.
Previously Run confirmed columns and formats together. Added the session-only
workspace_date_confirmations module and independent UI outputs for column and
format confirmation. The guided Run button and server handler both enforce the
guard. Confirmation outputs do not recreate selectors or erase manual choices.

Bindings include context, request, operator, table/readability, structure and exact
column positions. Per-field format stamps and revision counters reject stale
payloads, including changes away and back. Column edits clear both stages; format
edits retain column confirmation and clear only the affected format. Saved choices
are restored as drafts. Split full, month/year and year-only structures have the
same two stages, retaining their existing pattern IDs and precision.

No saved confirmation schema/audit was added (Step 5). Existing Run declaration
service, date catalogue, calendar/geographic rules and source values are unchanged.

## Test evidence

New tests ran before implementation: an unconfirmed Run was accepted by the old
code, and the separate confirmation API did not exist. Red log outside checkout:
tmp/separate-date-confirmations-red.log.

Final new tests: **61 assertions passed**, zero failures, errors, warnings or skips.
Cases cover separate column/inferred-format acceptance, ambiguity, multiple fields,
no writes on confirmation, server-side Run rejection before both stages, old
payloads, edits and changes back, new preparation request, saved drafts, operator
changes, button states, partial split formats and unreadable tables. Log outside
checkout: tmp/separate-date-confirmations-review-green.log.

Related regression suite: **271 assertions passed**, zero failures, errors,
warnings or skips. Existing guided tests use the explicit confirmation actions
and prove successful full/partial/calendar/date+geography submissions, idempotency,
source integrity and manual override preservation. Geography-only runs still pass.
Log outside checkout: tmp/separate-date-confirmations-focused-final.log.

One fresh read-only review found an unreadable-table edge case: hidden stale date
inputs could block other tables despite Run's existing skip policy. A new test
reproduced the guard failure (tmp/separate-date-confirmations-review-red.log).
The guard now scopes date requirements to readable tables and includes readability
in its binding stamp. The reproduction and complete related suite pass. Review
found no other actionable issue.

Isolated package installation passed, including loading from temporary/final
locations. The installed Shiny smoke exercised real column/format actions on an
ambiguous column, format-edit invalidation, no confirmation-only writes/runs and
source integrity. Logs outside checkout: tmp/separate-date-confirmations-install.log
and tmp/separate-date-confirmations-installed-smoke.log (exit 0).

## Browser check

Used a separate local preview at http://127.0.0.1:8804 and synthetic CSV data in
C:/Users/tina_/AppData/Local/Temp/ecodata-date-step4-preview. Existing user datasets
and running preview were not changed. Real Save/preview and background Next showed
ranked suggestions. Selecting sampling_date displayed 03/04/2011 and 05/06/2011
with ambiguous order and no selected format. Confirm date column accepted only
the column; Confirm date format remained disabled. Choosing DD/MM/YYYY enabled
the format confirmation. Only after that separate action did Run validation enable.
Screenshot inspection confirmed both status messages and editable format controls.
No validation was submitted during this browser check.

## Final verification

Complete tools/test-step1.R suite: **2,946 assertions passed**, zero failures,
errors, warnings or skips; exit 0. This includes all 2,885 previous assertions
and 61 new Step 4 assertions. Calendar, geography, large-dataset, partial-date,
ranking/sampling, Shiny, persistence, recovery and worker regressions passed.
Log outside checkout: tmp/separate-date-confirmations-full.log.

Final git diff --check passed. The index is empty and HEAD remains
37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit or push was performed.
Step 4 is complete and stops for user approval before Step 5.
