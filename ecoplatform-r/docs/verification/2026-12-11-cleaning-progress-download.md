# Cleaning progress and dataset download verification

Approved scope: Apply and validate triggers exact selected saved whitespace corrections, reports progress beneath the action, validates the immutable cleaned version, and offers a cleaned-dataset download.

A supervised callr process performs checking/trimming/publication. The UI shows actual stage labels with an indeterminate bar while duration is unknown, then observes the real validation run and shows completion or explicit failure/limitations. Download copies exact integrity-checked saved bytes; multiple resources are packaged as a ZIP with collision-safe numbered names. Downloads remain available when reopening a saved cleaned version.

Independent review identified pending-validation reapplication, recovery after publication followed by child failure, and browser-disconnect supervision. Regression checks reproduced each issue before correction. A later callback retains supervision after the session closes and launches validation using a fresh repository connection. Existing request IDs recover the exact committed version after child failure. No second application is accepted while validation is pending. ZIP MIME type is inferred by Shiny from the download filename.

Checks:
- Initial missing progress/download APIs reproduced in `tmp/cleaning-delivery-red.log`.
- Lifecycle findings reproduced in `tmp/cleaning-delivery-review-red.log` (four failures, one missing-function error).
- Initial six-file cleaning suite passed 156 assertions (`tmp/cleaning-delivery-final-tests.log`). After the version-selection fix, the final eleven-file cleaning/workspace suite passed **332 assertions, zero failures, errors, warnings or skips** (`tmp/cleaning-delivery-complete-tests.log`), including all 158 cleaning assertions and the shared workspace controls, lifecycle, background tasks and services.
- Final real browser flow passed: Apply and validate, visible live progress below its action, completion at 100%, automatic selection of the cleaned version with no supported whitespace findings remaining, cleaned CSV download (397 bytes), approved trimming only, original identifiers/internal spacing preserved, navigation to Results, no JavaScript errors. Evidence: `tmp/cleaning-delivery-browser-delivery.log`.
- A browser check caught a background-publication selection race: the inventory could already include the derived version before the completion callback set its isolated preference. The selector now observes and retains that preference until browser acknowledgement, deduplicating selector messages. `tmp/cleaning-delivery-selection-red.log` reproduced the issue in a module test, and the final browser run verified the corrected handoff.
- Screenshots: `output/cleaning-apply-progress.png` and `output/cleaning-download-ready.png`.
- Read-only git whitespace check passed for changed tracked code. This extends the earlier 136-file project regression; that broader suite was not rerun for this extension.

The live review app uses disposable synthetic data at http://127.0.0.1:18975/. Original user datasets and other app runtimes were not modified. No commit, push or merge was performed.
