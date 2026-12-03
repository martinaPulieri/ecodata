# Component suggestions: Step 5 verification

Approved scope: inspect code, integrate ranked full/partial groups into Shiny,
no staging/commit/push, stop before Step 6.

Inspected the date module, confirmation stamps/receipts, existing single-column
suggestion UI, ranked group contracts, CSS and Shiny tests. Added a separate
escaped group renderer, contextual Use these columns actions, editable draft
application and table-specific receipt invalidation. Existing Run saves editable
confirmed roles through the existing contract; no source/rule conversion change.

Initial tests observed missing UI/actions before implementation. First rendering
run caught a wrong header property; inspecting column_contract confirmed
original_header and correction passed. Initial suite 45 assertions, expanded
saved-default/manual-redraw suite 51 passed. Logs outside checkout:
tmp/component-shiny-red.log and tmp/component-shiny-green.log.

One fresh read-only review found two Important timing defects: pending application
could allow Run to omit an initially empty draft, and an unrelated redraw before
browser echo could restore old fields. A separate regression reproduced an
immediate multi-table Run creating a revision/operation. Added a pending gate for
confirmation/Run, retaining desired values until actual structure+roles acknowledge
application. The empty/truncated warning finding was regraded Important against
the explicit incomplete-search requirement; test reproduced omission before fix.
All 64 new assertions passed after this fix pass. Logs:
tmp/component-shiny-review-red.log and tmp/component-shiny-final-green.log.

Related regression suite initially passed 956 assertions, then 969 after review
fixes, zero failures/errors/warnings/skips. Isolated installation and installed UI
smoke passed; original tuple/precision rendering and no saved/source changes.
Logs: tmp/component-shiny-focused*.log, tmp/component-shiny-install.log,
tmp/component-shiny-installed-smoke.log.

Actual browser reviewed synthetic datasets only in a separate local runtime:
%TEMP%/ecodata-component-shiny-step5-review, localhost port 8810. Confirmed tied
day/month alternatives, exact chosen original columns, independent column/format
approval with Run disabled until both, manual edit invalidation, month/year without
a day selector, distinct sampling/analysis contexts and original row values. Scroll
container keeps the table usable at the narrow in-app browser viewport. No Run
was submitted; only ordinary synthetic preview revisions were saved.

Browser app log then revealed stale confirmation renderers indexing a removed
table during dataset switching. Full suite was interrupted before source edits;
the new regression reproduced subscript-out-of-bounds (context-red log). Both
renderers now return NULL when the indexed draft has gone away. All **68 new
assertions pass**, zero failures/errors/warnings/skips, exit 0. Logs:
tmp/component-shiny-context-red.log and tmp/component-shiny-final-green.log.

Reinstalled final package and reran smoke successfully. Final actual browser
reloaded the guarded build, applied a full group, then switched datasets while
the component panels were active. Missing information returned to the preview
instruction without stale controls or errors; browser error/warning log empty
and final R app log has only normal startup/listening output.
Logs: tmp/component-shiny-install-final.log,
tmp/component-shiny-installed-smoke-final.log, tmp/component-shiny-browser-final.log.
Final related suite: **973 assertions passed**, zero failures, errors, warnings
or skips, exit 0. Log: tmp/component-shiny-focused-final.log.
Full suite: **3,476 assertions passed**, zero failures, errors, warnings or skips;
tools/test-step1.R exited 0. Log: tmp/component-shiny-full-final.log.
No source/rule edits during the final full-suite run.

Final Git checks: diff --check passed with existing LF/CRLF advisories for two
earlier test files only. Index is empty; HEAD remains
37f82e024ece2cf2efe4065294eb7b9642bd40b4 on feat/partial-split-dates.
Prior approved changes preserved. Nothing staged, committed or pushed.
Step 5 complete; await approval before Step 6.
