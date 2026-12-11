# Configuration simplification

Approved design: the Configuration mockup approved in this chat on 2026-12-09.

- Replace file metadata with `Reading configuration for [original file name]`.
- Remove the visible Saved revision control; retain internal revision binding so saved configurations, validation and stale-form guards continue working.
- Show Table and the preview without Data as read, revision badges, explanatory text or Preview context.
- Keep actionable reading diagnostics when a preview fails; preserve reading settings and save/detect/Next actions.
- Preserve other uncommitted development in this checkout.

Execution: add focused regression checks and observe failure; change app_ui.R and mod_workspace.R; run configuration/navigation/preview regression checks; launch updated local preview, save a configuration and inspect the resulting table; capture a screenshot.

Verified: focused checks failed on the old UI, then 191 affected assertions passed with no failures, errors, warnings or skips (`tools/test-configuration-layout.R`). Includes preview-error recovery and validation navigation. Browser verification at http://127.0.0.1:8814: sample occurrences.csv loaded, no visible revision menu or file metadata, save created revision 2 and rendered Table plus two original records, with Next available. Screenshot: this chat's visualization directory, configuration-implemented.jpg. Preview uses its own local runtime and changes remain uncommitted alongside existing development.
