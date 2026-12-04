# Simplified workspace controls verification

User approved the mockup and implementation on 4 December 2026. Removed the top
metrics, Collection name, Operator, Show radios, Source version and Refresh list.
Add data now contains Local files and Register. Registered data contains File and
Remove from workspace. Existing main tabs and reading controls are retained.

File choices span active versions and resolve resource ownership on the server.
Duplicate names include resource IDs. Registration derives a title from filenames;
local actions default to local-reviewer. Version/configuration IDs, lifecycle
revisions, context tokens, source storage and scientific validation remain intact.
Removal still affects the entire selected version, lists its files in confirmation,
and offers session Undo. The sidebar no longer browses removed versions.

Focused behavior tests were observed failing before implementation: registration
without the removed fields, selection without a version input, active file inventory,
and removal/Undo without a version input. Initial implementation passed those new
checks. Three legacy removal assertions needed to select resource IDs rather than
the removed version control; their stale-dialog assertions are retained.

Final focused run: 90 assertions passed, zero failures, errors, warnings or skips.
Command: Rscript --vanilla ../../check-workspace-controls.R from ecoplatform-r/,
using the existing ECODATA_R_LIBRARY and R_LIBS_USER. Log outside checkout:
tmp/workspace-controls-focused-final.log. No dependencies installed.

Fresh read-only code review: no actionable findings. Review covered resource
ownership, stale forms/configurations, refresh, provenance and version-wide Undo.

Actual browser verification at localhost:8797: counters and removed controls absent;
Add data and Registered data match the approved layout; File lists the five existing
active sources. Switched from the Venezia CSV to the Fishes/Invertebrates TXT:
the filename, saved revision and detected reading settings followed the chosen file.
No registration/save/removal/validation was submitted through the real-data browser.
Browser error/warning log empty; R app log has only normal startup/listening output.
The app was restarted from current source using the pre-existing runtime/reference
launcher; no runtime migration or data transformation was introduced.

Full suite: **3,446 assertions passed**, zero failures, errors, warnings or skips;
Rscript --vanilla tools/test-step1.R exited 0. Log outside checkout:
tmp/workspace-controls-full.log. No production R/rule changes during that run.
Final git diff --check passed.
No staging, commit or push performed for this UI iteration.

The user subsequently authorised commit/push together with the unified Validation
tab. Publication verification of the combined changes: **3,473 assertions passed**,
zero failures, errors, warnings or skips; tools/test-step1.R exited 0. See
2026-12-04-unified-validation-tab.md, Publication verification.
