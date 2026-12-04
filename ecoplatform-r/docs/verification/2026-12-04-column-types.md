# Column type consistency verification — 2026-12-04

- Initial regression tests failed because column profiles and mixed-column findings were absent.
- Final column-type tests: 47 assertions passed. Includes signed/decimal/scientific grammar, decimal conventions, leading zeros and large exponents, blanks/NA/unit expressions, duplicate headers, exact originals, persisted column targets, source hashes, Shiny summary/detail rendering, output budgets, rows beyond the preview, limited reads, cancellation, invalidation and legacy policy execution/display.
- A display regression reproduced the irrelevant character-position marker on column findings; it failed before the fix and passed afterward.
- Final complete package suite: **3,614 passed; 0 failed, errors, warnings or skips**. Command: `Rscript --vanilla tools/test-step1.R`, final output in workspace `tmp/column-types-full-suite-final.log`.
- Final package installation succeeded in isolated `tmp/ecodata-structure-library`. Installed-package smoke covered policy 1.1 availability, a structure-only worker, saved mixed-column evidence, preserved leading zeros, saved comma-decimal parser settings and unchanged original source hashes.
- Fresh read-only code review: no actionable defects.
- Live local UI: new structural-check label present, checkbox unchecked by default; an existing policy 1.0 result rendered and explicitly stated that column type consistency was not assessed. No new validation was run against the user's registered datasets.
- Local Shiny preview refreshed at `http://127.0.0.1:8797`. Changes remain uncommitted; no push performed.
