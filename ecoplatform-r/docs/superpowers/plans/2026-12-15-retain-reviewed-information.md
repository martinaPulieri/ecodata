# Retain reviewed information during validation

Implement the approved `validation-retained-information-mockup.html`: retain confirmed items and settings after Run checks, allow navigation, prevent editing, and display validation progress below. Keep the retained view after completion. A new review or unrelated source/configuration selection replaces it.

- [x] Test locked review navigation, frozen values, expected run-save context transition and unrelated context reset.
- [x] Capture exact confirmed settings before submission, retain them through the resulting saved revision, and release on submission failure.
- [x] Present a read-only settings view per retained item; keep existing editable forms mounted but hidden.
- [x] Verify preparation, submission, date policies and the live run; show the updated UI.

Use the shared active checkout without reverting unrelated work. Final background-run verification should use an isolated package copy to prevent concurrent edits from invalidating code-integrity checks.

Review fixes: retain original configuration ID and membership revision, accept only the submission's expected revision once, and explicitly reset approvals on new Next even for no-save submissions.

Verification: the isolated regression suite passed 246 assertions with one existing unrelated taxonomy-summary test error (`taxonomy_summary_ui()` already returns NULL). The live three-check run completed successfully with four confirmed information items. The browser retained navigation and exact date/unit settings across the saved revision, reported zero visible editable fields, kept Validation selected after completion, and showed status below the information. All eight changed R/UI/asset files matched the isolated preview. Screenshot: `validation-retained-information-implemented.jpg` in the thread visualization directory.
