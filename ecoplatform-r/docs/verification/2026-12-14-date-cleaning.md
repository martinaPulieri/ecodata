# Simple date cleaning verification — 14 December 2026

Approved behavior: canonical YYYY-MM-DD proposals for saved date assessments with confirmed date roles and an explicit interpretation; no inference for ambiguous order, centuries, missing components or time zones. Direct Apply and validate, inline progress, unchanged selected source/tab/document during background validation, immutable output, download and manual Results navigation remain in place.

Implementation:
- Explicit numeric year-first slash/dot/dash forms and zero-padding; year-last order requires a saved confirmed field order/format. Gregorian validity is checked without Date coercion or rollover.
- Saved date records bind table/resource, row, column, original value and stable assessment ID. Omitted Results rows cannot authorise transformations. Multiple declarations and protected identifiers/reference positions veto correction.
- The existing publication/worker/audit/download flow handles date previews. Configuration stores exact approved canonical cells, retaining original mapping declarations and enabled-pattern behavior for unselected dates. Repeated rounds remap all previous cell identities.
- Lexical row contracts retain a single frozen context; approved canonical rows carry an explicit reason. Calendar assessment uses that approval and a cache key including the effective pattern, preventing identical unselected ISO text from inheriting another cell's approval.

Evidence:
- Initial missing APIs and UI were reproduced in `tmp/date-cleaning-red.log` and `tmp/date-cleaning-core-ui-red.log`.
- Scope tests covered partial selection, existing DMY declarations, repeated rounds, output budgets, leap days, ambiguous/invalid values and protected identifiers.
- Independent read-only review identified strict-end-anchor and overlap-detection safeguards; identifier protection was also audited. Review boundary failures were reproduced in `tmp/date-cleaning-review-confirmed-red.log`; final boundary tests pass. Blocked-only previews were corrected to preserve empty data-frame shape.
- `tmp/date-cleaning-final-regression.log`: **537 passed assertions across 16 cleaning/date/calendar/workspace files; zero failures, errors, warnings or skips.**
- `tmp/date-cleaning-type-ui.log`: **20 passed focused UI assertions**, including six additional assertions that switching type invalidates the old action and date application leaves whitespace values unchanged. No production code changed after the broad regression run.
- `tmp/date-cleaning-browser.log`: actual browser passed four safe corrections, five exact unchanged exclusions, individual selection, direct action without wizard, no document reload, unchanged source while validation runs, cleaned CSV content/download and manual Results navigation. No JavaScript errors.
- Screenshots inspected: `output/date-cleaning-proposals.png`, `output/date-cleaning-progress.png`, `output/date-cleaning-complete.png`.
- Read-only git whitespace checks passed for changed tracked code.

The date review app is running at http://127.0.0.1:18976/ with a disposable nine-row synthetic dataset. Validation correctly completes with limitations because excluded date issues remain. No user dataset or existing runtime was changed; no commit, push or merge was performed.
