# Component suggestions: Step 5 Shiny integration

Approved spec: separate-date proposal and Step 5 request. Inspect existing code,
integrate ranked day/month/year and month/year suggestions; no staging/commit/push;
stop before Step 6. Baseline 3,408 passing assertions, HEAD 37f82e0,
feat/partial-split-dates; preserve all earlier approved uncommitted changes.

Inspection: preparation supplies component_groups with evidence ranks, warnings,
original bindings/examples and truncation. Shiny only displays single-column
suggestions; split controls require manual role selection. Session confirmations
already bind columns and numeric format separately; Run owns durable changes.

Add R/ui_component_suggestions.R for escaped, ranked group display and contextual
Use these columns buttons. Show full/partial types, original role/header/position
bindings, original tuples/row IDs, sampled support, limitations and human warnings.
Groups remain visible alongside the date structure selector, including on the
default single-field view. Empty results direct users to manual selection.

Add one handler in workspace_date_information: require current token/request,
active workspace, exact readable table/group; set structure and editable role
drafts only. Context-bound payload contains index, table_id and group_id.
Use a per-output consumed choice revision so deliberate group application fills
controls once, while later reactive updates preserve manual role edits. Saved
defaults remain unchanged unless the user applies a suggestion.

Extend session confirmations with invalidation on deliberate group application,
bumping revisions so stale confirmation buttons cannot reapprove old bindings.
No new persistence contract or validator change. Existing Run still uses the
confirmed editable roles, not a hidden suggestion or inferred precision.

- [x] Tests first and observed red: escaped UI/order/ties/rows/limits, full and
  partial application, manual edits, empty/manual paths, stale/wrong group payloads,
  saved defaults and two-stage confirmation with no writes.
- [x] Implement UI, draft application and confirmation invalidation; focused green.
- [x] Fresh read-only review, installed package check, actual browser verification
  and full regression suite; keep code stable during full-suite fingerprint tests.
- [x] Document results, verify Git unchanged/index empty and stop for approval.

## Ledger

Ruling: suggestions are visible before selecting a date structure — otherwise
users starting in the single-field default would not discover separate dates.
Ruling: applying even the same group invalidates that table's confirmations —
explicit selection is a new draft review action; no approval is inferred.
Pre-flight: existing group metadata feeds UI; existing manual inputs feed
confirmations/Run. Draft application bridges only these interfaces.

Initial tests reproduced missing UI/actions. First implementation used the wrong
column header property; existing contract inspection showed original_header and
the tested rendering correction passed. Initial 45, then 51 assertions passed.
Fresh review found two Important timing defects: Run could omit pending group
before browser echo, and unrelated redraw could restore old role values before
acknowledgment. Red regressions reproduced both, including an immediate multi-table
Run that created a saved revision/operation. Added pending application gate and
authoritative desired values until actual structure+roles acknowledge application.
Final: Ruling: empty/truncated warning omission regraded Important — incomplete
search must remain explicit even when no candidates are retained. Added failing
test then moved the global warning ahead of the empty-result return.
Final new suite: 64 assertions pass, no failures/errors/warnings/skips. Review fix
pass complete; no re-review. Review excluded browser/fullsuite/install checks;
parent verifies these. Earlier approved features remain unchanged.
Actual browser checks passed the intended full/partial choice, manual override,
separate confirmations and named contexts. Browser app log then exposed stale
confirmation renderers during dataset switching. Interrupted full run before
source edits; new regression reproduced index error, guards now retire both old
outputs cleanly. All 68 new assertions pass. Reinstalled final package/smoke pass.
Final browser recheck switched datasets with active component panels: clean UI,
no browser errors/warnings and no R app log warnings. Full/related final suites
now running; expected full count 3,408+68=3,476. Final related suite completed:
973 assertions passed, zero failures/errors/warnings/skips, exit 0.
No R/rule edits during the final full-suite run. Full suite completed: **3,476
assertions passed**, zero failures/errors/warnings/skips, exit 0. Final package
installation and installed smoke passed. Git diff --check passed (prior LF/CRLF
advisories only), empty index and unchanged HEAD37f82e0. Task complete; stop for
approval before Step 6. No staging, commit or push.
