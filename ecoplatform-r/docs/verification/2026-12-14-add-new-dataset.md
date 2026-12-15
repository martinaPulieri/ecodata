# Add new dataset from Cleaning

Implemented the approved Cleaning footer action. It opens Configuration with an empty upload control, no selected registered resource and a prompt to upload/register files. Existing original and cleaned versions remain available. Registering new files adds and selects their version without starting scientific validation before configuration.

Upload controls use generation-specific input IDs. Late upload completions from a retired control cannot register files in the new flow. Cached parser previews and check selections are cleared. Cleaning and workspace mutation guards prevent switching during an active operation.

Validation on 14 December 2026:

- 115 assertions passed across add-new-dataset, application-layout, workspace-controls, configuration-layout and cleaning-shiny tests; no failures, errors or warnings.
- Chrome exercised Cleaning to Configuration, empty upload and checks, retained original/cleaned versions, fresh upload/registration and returning to an existing dataset's configuration. No JavaScript errors.
- Browser registration used a disposable repository on port 18983; the user's runtime was not changed by test registration.
- Screenshots: `output/cleaning-add-new-dataset-button.png` and `output/add-new-dataset-upload-step.png` in the workspace.

No repository schema or dependency changes were needed.
