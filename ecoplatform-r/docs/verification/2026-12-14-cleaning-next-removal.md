# Cleaning Next and workspace deletion in Dataset selection

Implemented the approved Cleaning footer Next action. It opens Validation's Dataset selection tab without choosing inputs or starting harmonisation. Add new dataset remains beside it as a secondary action. Both actions wait for active Cleaning work to finish.

Dataset selection now uses only active workspace versions. Removed versions are no longer reinserted from retained choices. Expired choices are pruned and the summary, Continue label and enabled state update together. If another active version remains, it is available but unselected; removal never silently substitutes another version. Restored versions require explicit selection again. Existing immutable handoff receipts remain preserved.

The selection inventory responds to the parent workspace refresh as well as repository polling for other-session changes.

Verification on 14 December 2026:

- 200 assertions passed across add-new-dataset, application-layout, cleaning-shiny, harmonisation-selection, harmonisation-shiny and workspace-controls; no failures, errors or warnings.
- Tests cover Next's callback and workspace navigation, busy guards, removing selected datasets through to zero, restoring without reselecting, and removing a chosen cleaned version while its original remains active.
- Chrome exercised Next, selected two datasets, removed a selected cleaned version through the confirmation dialog, removed its remaining original, then removed the other dataset. Counts and Continue updated from 2 to 1 to 0; the empty list disabled Continue. No JavaScript errors.
- Browser deletion used a disposable synthetic repository on port 18984, preserving the user's runtime.
- Screenshots are in workspace `output/cleaning-next-button.png`, `output/cleaning-next-selection-before.png` and `output/cleaning-next-selection-after.png`.
- Git whitespace check passed. No schema or dependency changes.
