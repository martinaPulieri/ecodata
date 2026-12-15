# Action feedback placement

Implemented the approved layout: feedback appears beside the triggering button when the row can fit a readable message; otherwise it wraps below. Existing palette and message wording are retained.

The server records the initiating action for synchronous errors and background results. The browser groups that button with a single accessible message, reconnects the message when Shiny replaces the form, and uses the local content region when an action disappears. No last-click guessing is used.

## Verification

- `tmp/test-action-feedback.R`: all 11 new feedback assertions pass. Workspace, removal, detection/preview, guided-review, add-dataset and background-task tests also pass.
- One existing date-workflow test fails at lines 75–76 due to an absent validation operation. `tmp/check-feedback-date-baseline.R` restores the previous feedback behavior for comparison and reproduces the identical failure, recorded in `tmp/action-feedback-date-baseline.log`.
- `tmp/action-feedback-browser.cjs`: real registration, detection, saving, errors, reactive form replacement, desktop placement at 1280px, wrapping at 390px, no horizontal overflow and no JavaScript errors all pass.
- `tmp/action-feedback-final-browser.cjs`: updated app with preserved workspace verified on port 18987; current renderer tested for button replacement, accessible descriptions, message cleanup and duplicate prevention.
- JavaScript syntax and Git whitespace checks pass.

Screenshots: `output/button-feedback-desktop-detail.png` and `output/button-feedback-mobile-detail.png` in the workspace. Demonstration operations used an isolated temporary runtime; existing datasets were not modified by the layout checks.
