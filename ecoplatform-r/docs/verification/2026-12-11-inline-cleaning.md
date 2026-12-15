# Inline cleaning without automatic navigation

User-requested revision: remove the review/cleaning wizard and keep the page in place for validation after cleaning.

The preview footer now contains a single Apply and validate action, bound to the exact current preview hash. There is no review or confirmation modal. Source/configuration/selection guards and the per-round quota still apply. The selected corrections run in the background with inline progress and the existing saved-dataset download.

Publication no longer changes the selected dataset, configuration or Results run. Cleaning stays visible throughout validation. View validation results explicitly selects the saved cleaned version and opens Results; Back to Results from an unrelated dataset cannot select an earlier application's dataset. A source already applied cannot be applied again accidentally; further rounds use the saved version's new Results.

Verification:
- `tmp/cleaning-inline-red.log`: five failures reproduced the missing direct action and navigation behavior before implementation.
- `tmp/cleaning-inline-navigation-red.log`: reproduced unrelated-dataset Results navigation before adding the context guard.
- `tmp/cleaning-inline-final-tests.log`: 141 passed assertions across cleaning delivery, inline flow, cleaning UI, workspace UI and controls; zero failures, errors, warnings or skips.
- `tmp/cleaning-inline-browser-verified.log`: real browser passed direct Apply without wizard, no document reload, unchanged source while validation completes, remaining on Cleaning, inline progress, cleaned CSV download/content, and manual Results navigation. No JavaScript errors.
- Browser download content is read through Chrome's download stream because Node direct reads of cloud-synced output files returned EPERM; PowerShell independently confirmed the saved CSV was readable. This was a test-reader issue, not an application download error.
- `output/cleaning-inline-progress.png` and `output/cleaning-inline-complete.png` inspected.
- Read-only git whitespace check passed. The review demo remains at http://127.0.0.1:18975/ using synthetic data. Original datasets and other runtimes remain untouched; no commit or push.
