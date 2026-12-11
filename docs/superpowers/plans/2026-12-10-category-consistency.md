# Categorical consistency implementation plan

> Execute inline with test-driven development and independent final review.

**Goal:** Implement the approved diagnosis of the three lifeStage changes and display selectable checks under Run membership and consistency checks.

**Design:** Keep exact membership classifications and counts unchanged; store separate consistency diagnostics, candidates and overlapping row counts. Display those diagnostics in findings, inventory and summary even with No dictionary. Add Unicode whitespace collapse for comparison only. Optional similar-label review checks whether a label adds one whole word to an existing label; no general fuzzy matching or automatic correction. Use indexed lookups, bounded candidate examples and cooperative cancellation.

**Controls:** Source table/column and EcoPortal mode remain unchanged. Add checkboxes for case differences, surrounding/repeated internal whitespace, and similar labels (one added word; review). New forms select all three by default. Persist selections in the same Run checks revision. Legacy mappings without selections retain case/whitespace behaviour; old saved runs remain readable. Key remains empty.

**Files:** validation_category_diagnostics.R owns bounded diagnostic helpers; validation_categories.R profiles membership and independent diagnostics; service_category_information.R saves options; mod_category_information.R exposes and collects them; service_category_execution.R saves findings/counts/coverage; ui_category_results.R and ui_results_issues.R render independent diagnoses.

## Tasks

- [x] Add failing tests for repeated internal spaces, visible case diagnosis, one-word extensions, numeric-code and Roman-numeral safeguards, option persistence and deselection, exact membership and saved results.
- [x] Implement indexed comparisons and separate counts/candidates without altering input values or membership validity.
- [x] Add form options, persist them at Run checks, and render labels/summary/coverage with legacy fallback.
- [x] Run focused categorical/EcoPortal regressions; reproduce actual dataset through the saved validation pipeline; independently review; update guide and evidence.

## Review focus

No dictionary must never imply allowed membership. Similarity suggestions are information for review, not confirmed errors. Case-equivalent forms are symmetric evidence, not an inferred canonical spelling. Numeric codes and adjacent Roman stage numbers must not be fuzzy-matched. Unselected checks must not run; cancelled/limited output remains explicit. Legacy snapshots are displayed without recomputation. Preserve other chats' active shared changes; no mixed commit/push.

## Verification

Final frozen-source run: 194 assertions passed, 0 failures/errors/warnings/skips.
Independent review found quadratic candidate work in equivalent-label groups;
bounded indexes/existence evidence and deselection guards corrected it. The new
regression failed before the fix and passed afterward. Actual dataset validation
completed with original-file integrity verified: data rows 6, 8 and 20 all flagged.
Live browser walkthrough verified the checkboxes, No dictionary, common Run saving
revision 4 and automatic navigation to saved diagnostic results. The demo is at
http://127.0.0.1:8913; output/categorical-consistency contains the saved report.

One earlier run was invalidated by changing code during execution; a subsequent
snapshot captured an incomplete concurrent date-editor edit. Final verification
used an immutable parseable snapshot and does not claim either failed attempt passed.
