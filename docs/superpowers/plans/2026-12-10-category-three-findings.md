# Three categorical findings implementation plan

**Approved design:** categorical-three-findings-mock.html in this chat. User explicitly approved implementation and requested results on the supplied lifeStage dataset.

**Goal:** Save three findings, with common spellings displayed inside the affected finding as comparison values instead of symmetric warnings.

**Approach:** For No dictionary formatting groups, use selected case/whitespace keys and choose a representative only when one exact spelling has a unique largest count. Suppress that representative's relational warning, but preserve intrinsic whitespace problems. Ties remain ambiguous; frequency does not establish membership validity. Keep all exact values in inventory. Persist bounded comparison value/count/basis/source-row evidence in new findings. Similar-label suggestions remain asymmetric and informational. Dictionary membership remains exact and authoritative.

**Files:** validation_category_diagnostics.R for linear group selection and bounded comparison evidence; validation_categories.R for suppression/counts and evidence; service_category_execution.R for immutable fields/rule policy; ui_results_issues.R and ui_category_results.R for comparison rendering; workspace.css for category-only comparison styles; tests/testthat/test-category-comparisons.R for regressions; manual-category-consistency.R for actual dataset demonstration.

- [x] Reproduce five findings versus expected three with failing tests; cover dominant value beyond bounded index prefix, ties, majority malformed whitespace, dictionary integrity, comparison counts, rendering, quotas and saved reopen.
- [x] Implement representative selection and separate comparison evidence; update finding counts and category display to match the approved three-column mock.
- [x] Run categorical/EcoPortal regressions from immutable source; independently review; resolve important findings with regression tests.
- [x] Run supplied dataset through actual worker; inspect live form/results; save report and update guide/evidence.

**Constraints:** All 2,082 rows / 19 original lifeStage values preserved. No dictionary membership remains unassessed. EcoPortal key remains empty. Previously saved runs are not rewritten. Existing shared unrelated date/unit/navigation edits remain intact; no mixed commit/push.

**Ruling:** Comparison representatives exclude blank values and, when whitespace
checking is enabled, spellings with surrounding/repeated whitespace. This prevents
a malformed majority becoming the reference or a blank being labelled Comparison
value. Choose a unique count maximum among eligible spellings; ties remain review
cases. Regression tests reproduced both edge defects before the fix.

**Evidence:** The original five-versus-three regression failed (13 failed assertions,
2 errors); the first implementation passed 33 assertions. Edge regressions reproduced
blank/malformed-majority cases before fixes. Independent final review found no
actionable defects. Final frozen verification and package logs are in workspace
tmp/category-three-findings-final.log and output/categorical-comparisons.
Actual background validation preserved all source bytes and returned exactly three
findings on 2,082 rows / 19 values. Live CUA verification confirmed the categorical
Results view shows 3 saved findings and comparison counts 157, 364 and 316. Live app
port 8915; saved report output/categorical-comparisons/lifeStage-results.html.

Final verification: 271 focused assertions passed, 0 failures/errors/warnings/skips.
Package build/check completed with no errors and one non-ASCII source warning.
