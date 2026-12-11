# Results pagination footer

Approved mockup: `results-pagination-mockup.html` in this chat's visualization directory.

Move page size and page inputs below their corresponding Results tables. Keep independent input IDs, defaults, page-reset behavior and queries. Use one footer with record/page information at the left and compact controls at the right, wrapping on narrow screens. Apply the same position to the expanded saved calendar table.

Changes: app_ui.R, mod_calendar_saved.R and the Results footer styles in workspace.css. Verify with existing Results/calendar suites and the running app; no validation/scientific behavior changes or new implementation-mirroring tests.

Verified: 92 existing Results error-table, Results navigator and calendar Shiny assertions passed, with no failures, errors, warnings or skips (`tmp/results-pagination-tests.log` at workspace root). `git diff --check` passed.

Live synthetic preview at http://127.0.0.1:8819 verified the issue, regular saved-record and saved-calendar footers below their tables. Issue page size 5/page 2 stayed independent when regular saved-record page size changed to 50. Calendar page 2 stayed independent of issue page 1. Captured `results-pagination-implemented.jpg` in this chat's visualization directory. Existing source/data and unrelated uncommitted development were preserved.
