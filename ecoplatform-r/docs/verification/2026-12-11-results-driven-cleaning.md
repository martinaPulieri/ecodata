# Results-driven Cleaning verification — 11 December 2026

## Approved behavior

Results has a bottom-right Clean button. It opens Cleaning for the exact selected completed run and current source/configuration. Cleaning shows only supported saved leading/trailing-whitespace cell findings, with per-finding checkboxes. Unaffected fields and unchanged/blank/internal-space notices are absent. Individual selections, explicit review, immutable output versions, finding-level audit, repeat rounds and revalidation are retained. Harmonisation remains a separate application page.

## Root cause and correction

The original preview scanned selected columns, displayed unchanged whitespace notices, and applied trimming to every value in those columns. Saved STR-01 cell findings now authorize candidate rows, and Apply reconstructs the approved preview from those immutable findings. Only selected cells are changed; unselected cells in the same column and findings omitted by an output budget remain unchanged.

Review identified a pre-selection quota that blocked large supported result sets. Regression coverage reproduces 100,001 candidates with just one selected finding; selection is now permitted and the 100,000-change limit is enforced at application. Large tables start with no selection. Review also identified a partial select-all indicator that must be restored after table rerenders; browser coverage checks this along with cross-page choice preservation.

## Checks

- Backend regressions first failed against the original implementation, then passed after binding corrections to saved finding IDs.
- UI tests cover footer placement, exact selected-run handoff, stale clicks/confirmations, escaped source text, finding-only rows, empty selections and cross-page choices.
- Existing source integrity, configuration inheritance, archive preservation, atomic publication, idempotency and multiple-round tests remain in the focused check set.
- Full project regression passed on the isolated reviewed snapshot using `tmp/results-cleaning-regression.R`: 136 files, 5,868 passed assertions, zero failures, errors, warnings or skips. All four workers exited successfully; evidence: `tmp/results-cleaning-regression/summary.txt`.
- After the final disabled-button adjustment, focused workflow checks passed: 143 assertions with zero failures, errors, warnings or skips (`tmp/results-cleaning-final-focused.log`). Final exact display and escaping checks passed another four assertions (`tmp/results-cleaning-display-nested.log`). These targeted checks cover UI refinements made after the broad regression snapshot.
- Actual browser workflow passed on the final delivery snapshot in a separate synthetic runtime at `http://127.0.0.1:18973/`. It verified Results-to-Cleaning navigation, exactly four flagged corrections, exact inline original-value display, individual selection, one unselected finding remaining after application/revalidation, selection across 31 paginated findings, select-all/empty selection, partial indicator persistence, and original-source preservation. No JavaScript errors occurred. Evidence: `tmp/results-cleaning-browser-complete.log`.
- Final screenshots: `output/results-clean-button-implemented.png`, `output/cleaning-flagged-only-implemented.png`, `output/cleaning-flagged-confirmation.png`, and `output/cleaning-remaining-issue.png`.

No original user datasets or existing runtimes were modified. No commit, push or merge was performed. Unrelated existing work in the active checkout was preserved.
