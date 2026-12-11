# Results Check Navigator Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement this approved layout in this session. Track completion below.

**Goal:** Implement the user-approved Check navigator while preserving all saved results and error evidence.

**Architecture:** Keep existing SQL queries, immutable run selection, filters and pagination. Add a check navigator and compact run overview, render existing record data as readable cards, and retain full tables and summaries in expandable sections. Give calendar validity its own navigator entry using its existing saved-results module.

**Tech Stack:** R, Shiny, bslib, existing CSS and testthat.

**Spec:** Approved `output/results-ui-proposal.html` (workspace root) and user instruction of 2026-12-09: implement Check navigator, keeping all existing results and error details accessible.

## Global Constraints

- Preserve existing result queries, original values, rule evidence, pagination, historical runs, coverage and provenance.
- Never equate completed execution or zero findings with a scientific pass.
- Preserve unrelated uncommitted unit-information changes in the existing feature checkout.
- Use only selected run families; do not invent check results.

## Review Focus

- Mixed check families: all saved views remain navigable.
- Partial, failed, cancelled or pending execution: no misleading pass labels.
- Historical date-only runs: retain the explicit calendar-not-assessed message.
- Source text containing markup: escape every displayed field.
- Long evidence and narrow screens: wrap cards and contain full-table scrolling.

### Task 1: Result navigator and record presentation

**Files:** `ecoplatform-r/R/app_ui.R`, `R/mod_validation_results.R`, new `R/ui_results_navigator.R`, `inst/www/workspace.css`, `tests/testthat/test-results-navigator.R`.

- [x] Add failing tests for family navigation, coverage states and safe record presentation with every original field retained.
- [x] Run focused tests and confirm feature failures.
- [x] Implement navigator, compact overview, selected summaries and record cards sharing the existing table data. Keep full summary, table and provenance expandable. Keep calendar views intact and scoped to their navigator entry.
- [x] Run navigator and existing Results/Shiny tests.

### Task 2: Verify and show real application

**Files:** new `ecoplatform-r/tools/manual-results-navigator.R`, `docs/user-guide/results-navigator.md`.

- [x] Create a disposable synthetic multi-check run without modifying user data.
- [x] Run the project test suite and inspect any failures against the pre-change baseline.
- [x] Launch the actual Shiny application and inspect navigator, findings, calendar, full details and narrow layout. Save a screenshot and leave a local preview available.
- [x] Review the scoped diff and document validation and remaining limitations.

## Execution record

- Ruling: Work in the existing feature checkout because it contains active uncommitted functionality needed by the app; do not commit, move or overwrite unrelated work.
- Approval: User explicitly approved the proposed layout and requested implementation; proceed without another design or plan approval round.
- Verification: Concurrent unit-vocabulary edits invalidated application code hashes during early tests. Created `tmp/results-ui-verification/ecoplatform-r` as a stable verification copy; Results implementation files match the source checkout. The interrupted desktop update stopped the first full-suite run, which was restarted.
- Review: Independent reviewer identified a queued/completed duplicate-family aggregation bug. Reproduced the failure, added a regression and fixed the reduction; the reviewer confirmed the fix and found no further actionable issue. Cancellation already appends terminal family progress and needs no override.
- Browser: Verified check selection, calendar impossible-date filtering, all original calendar evidence fields, critical-finding filtering and full record table access. Checked 390px viewport: document width 375px, no horizontal overflow. Restored default viewport and saved `output/results-check-navigator-implemented.jpg` at the workspace root.
- Integration: Leave the changes uncommitted in the existing feature checkout; unrelated active unit work must remain untouched. No merge or push was requested.
- Final verification: All 99 project test files completed in the stable verification copy: 4,498 passed assertions, zero failures, errors, warnings or skips. Results source and Results-tab markup match the active checkout. Evidence: workspace `tmp/results-ui-regression-2026-12-09/summary.txt` and per-worker logs. Preview remains available on `http://127.0.0.1:38919` with disposable synthetic data.
