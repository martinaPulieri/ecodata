# Configuration selected checks

Approved: 10-row UI preview, Checks to run below it in Configuration, Next starts missing-information preparation and opens Validation with progress. Units of measurement joins the check choices.

Implement in the active checkout, preserving its unrelated uncommitted changes. Keep the existing backend preview/validation limits; render only the first ten rows in Configuration. Keep existing background preparation, caching, source binding and errors. Gate initial preparation on Next, and reject empty/stale/unsaved requests. After Next, changing selected families may enrich the already opened review using the existing cache. Reset the gate for another file/configuration.

Units: add a units choice; show the current source-association overview in Validation only when selected, feed it shared prepared tables, remove the extra toggle/load action in the integrated UI. Preserve the existing automatic QUDT comparison of saved associations when Run checks is clicked. The current unit overview saves its associations together with Run checks, so an unprepared selected unit overview blocks that action before validation writes.

Review fixes: reset the preparation gate on every configuration change while retaining same-file check choices; mount the selected geography/duplicate editor against the new configuration token. Regression tests reproduced both issues before correction.

Steps:
- Add layout/10-row/Next/progress/unit-preparation tests, observe failures.
- Move UI controls; bind Next to preparation; feed shared unit preparation; retain legacy direct unit-module entry points.
- Update superseded tests that expected selection alone to launch a worker.
- Run affected suites, review changes, verify the live preview and capture screenshots.

## Verification, 2026-12-10

- Final focused layout/workflow/context checks: 72 assertions passed; no failures, errors, warnings or skips (`tmp/checkflow-delivery-verification.log` at workspace root).
- Live sample: a 12-row source displays exactly ten records; date and unit check selection stays in Configuration; Next opens Validation and displays the actual background preparation progress. Completion loads date fields and the two detected measurement columns (Temperature (C), length_mm).
- Independent review identified the revision gate and editor-mount issues above; both were reproduced with failing tests and corrected.
- Unit selector initialization emitted forced duplicate input events when its UI was rebuilt. Removed event priority so Shiny deduplicates unchanged values; changed and empty selections still send their actual values.
- Broader run: 506 assertions passed, nine failed in existing unit-results, categorical, saved-run navigation and unit-source-editing cases (`tmp/configuration-check-flow-final.log`). An isolated current-source unit-results rerun passed all 26 assertions. The broader suite is not claimed green.
- Changes remain uncommitted with the existing development. Final live preview: http://127.0.0.1:8817.
