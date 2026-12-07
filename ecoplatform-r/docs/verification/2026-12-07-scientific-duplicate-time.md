# Scientific duplicate time component: verification

Scope: optional separate time field(s) in every scientific duplicate profile.
Raw text equality, source preservation, unchanged date-only behavior, and no
time parsing/conversion or cross-table comparison. Existing uncommitted features
remain preserved; no commit/push.

- New tests initially failed with Invalid scientific comparison column roles;
  the role and UI selector were absent.
- Added time to accepted roles, UI selection collection and exact draft approval
  signature. Existing generic grouping, missingness and saved evidence include it.
  New catalogue 1.1 records the time policy; immutable 1.0 remains supported.
- Focused duplicate/unified suite: **264 assertions passed**, zero failures,
  errors, warnings or skips, before the final legacy-snapshot compatibility case.
- Tests cover all three profiles, separate/split times, exact spellings and zones,
  blank/declared missing times, unchanged date-only comparisons, role-reuse guards,
  saved time positions and originals, restart, checkbox invalidation, and restored
  UI defaults. A final legacy-snapshot test compares 1.0/1.1 date-only summaries.
- Package build/check uses the existing check-step1.R staging with --no-tests to
  avoid repeating the full suite running separately. Build and code/help checks
  passed. The same baseline non-ASCII portability warning remains (seven existing
  R source files); this is not a Status: OK result.
- An actual installed package and supervised background worker assessed four
  synthetic rows: two equal 08:00 rows match; 09:00 is separate; a blank time is
  insufficient. Counts: 4 assessed, 3 ready, 1 matching group, 2 affected rows,
  1 insufficient row. Time selection, catalogue 1.1 and original hash verified.
  Log: tmp/scientific-time-package.log; helper tmp/scientific-time-package-smoke.R.
- Read-only independent review found no important issues in optional context,
  missingness, saved fields, old snapshots, confirmation binding or timestamp
  guidance.
- Refreshed only the app serving port 8799 after checking zero pending operations.
  Kept the same runtime and restored Groundwater_Copepod_Trait_error.txt selection.
  No scientific or parser configuration was changed for uploaded user data.
  The new selector and restored defaults are verified by Shiny module tests.

- Final time-specific suite including legacy snapshot compatibility: **46 passed**,
  zero failures/errors/warnings/skips; tmp/scientific-time-compatibility.log.
- Complete source suite: **3,986 passed**, zero failures/errors/warnings/skips;
  tools/test-step1.R exited 0, log tmp/scientific-time-full.log.
- Installed smoke helper exited 0 after preserving the existing single package
  warning. Full installed tests were intentionally skipped; the complete source
  suite and targeted installed-package worker cover this increment.
- Final git diff --check passed. Changes remain uncommitted on the existing
  feature branch; no later feature step or publication was performed.

Reproduce: tools/test-step1.R; targeted test-scientific-duplicate-time.R; installed
worker smoke above. Open Validation, prepare fields with Next, select Scientific-
field duplicate candidates, and use Time fields when separate time data exist.
The Groundwater source currently has no separate time column; none is invented.
