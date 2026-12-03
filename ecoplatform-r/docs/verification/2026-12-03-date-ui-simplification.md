# Dropdown-only date UI verification

User request superseded the old two-button workflow: remove suggestion sections
and confirmation controls; retain dropdown suggestions; require date columns and
formats and show errors on incomplete Run attempts. No staging, commit or push.

Inspected the date module, confirmation stamps, ranking/dropdown helpers, saver,
legacy receipts and affected tests. Replaced the confirmation dependency with
current-input validation, ranked role/format dropdowns and required numeric format
selection. Run validates before writes and stays clickable while incomplete.
Legacy records remain readable; new guided runs invent no button-confirmation
events. Explicit No date fields supports intentional per-table opt-out.

Observed new tests red before implementation: tmp/date-ui-red.log. Initial new
suite: 24 assertions passed. Updated superseded UI tests while retaining saving,
original values, precision, source integrity, history/reopen and unsampled-date
coverage. Escaping tests allow Shiny's JSON initialization tags but reject source
script/image injection. Grouped-option selectors now search inside optgroups.

One fresh review identified silent partial replacement of mixed/multiple split
mappings. New regression reproduced removal through Run: three failures in
tmp/date-ui-review-red.log. Added warning/guard before writes; multiple singles
remain supported. No second review. Minor session-only No date fields limitation
is documented. Service comment updated to current behavior.

Actual browser used a separate synthetic-data runtime at port 8820:
%TEMP%/ecodata-date-ui-isolated-20261203. Verified missing-column/format errors,
suggested option groups, component-role suggestions, required numeric format and
direct single/component Run without confirmation buttons. Real workers saved two
matched rows, one valid/one impossible calendar date. Browser warning/error log
empty; R app log normal startup. Port 8810 runs the updated UI for user review.
Initial navigation saved a normal preview revision for the selected uploaded
data; no real-data validation was submitted. Remaining checks used isolated data.

Isolated install and installed smoke passed: removed controls, missing-selection
errors without writes, valid save/worker, no fabricated events and source integrity.
Logs outside checkout: tmp/date-ui-install.log and tmp/date-ui-installed-smoke.log
(exit 0). Final related/full suite and Git checks pending. No R/rule edits during
the final full run. Current guide: docs/user-guide/date-selection-ui.md.

Final consistency check reproduced year-only dropdowns re-promoting age_years
through numeric values despite explicit header exclusion (two failing assertions
in tmp/date-ui-exclusion-red.log). Added the exclusion guard; excluded fields
remain manually selectable. Earlier full run interrupted before that R edit.
Final package reinstallation passed; final related/full suites now running with
logs tmp/date-ui-focused-final.log and tmp/date-ui-full-final.log.

Final related suite: **969 assertions passed**, zero failures, errors, warnings
or skips, exit 0. Final installed smoke also passed (exit 0):
tmp/date-ui-installed-smoke-final.log. Port 8810 reloaded with the final filter;
its browser tab refreshed without another preview/save. Full suite and Git
checks remain; no further source edits.

Final full regression suite: **3,427 assertions passed**, zero failures, errors,
warnings or skips; tools/test-step1.R exited 0. Log:
tmp/date-ui-full-final.log. Superseded confirmation/table workflow tests were
replaced with dropdown/mandatory-selection tests; legacy receipt/history tests
remain covered. No ignored failures.

Final Git checks: diff --check clean; index empty; HEAD unchanged at
37f82e024ece2cf2efe4065294eb7b9642bd40b4 on feat/partial-split-dates.
Nothing staged, committed or pushed. Updated app remains at port 8810.
Current documented limitation: No date fields must be reselected on a later
visit. Mixed/multiple split saved groups are blocked from partial overwrite.
Work complete; await approval before proceeding further.
