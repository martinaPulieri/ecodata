# Scientific-field duplicate candidates: verification

Scope: approved within-table scientific comparisons for abundance, biological
measurements and environmental measurements. Existing exact-row work is retained;
no cross-table work, source transformation, deletion, commit or push.

## Evidence

- Baseline exact-row/unified Shiny tests: 109 assertions passed, no failures,
  errors, warnings or skips.
- New pure-engine/confirmation/worker tests first failed for the missing feature.
  Managed execution then reproduced a JSON empty-list/character-vector mismatch
  for default missing markers; boundary conversion fixed it, and real SQLite
  tests passed with exact per-member source values and union counts.
- Broader affected workflow acceptance before review fixes: 412 assertions passed
  across calendar/date/geodetic, exact-row and scientific workflows.
- Independent read-only review found checkbox approval surviving draft edits and
  historical metadata reviving retired approval. Both were reproduced as failing
  regressions. Approval now binds the exact table/config/draft signature, and an
  inherited retirement ledger prevents replay across subsequent revisions.
- Reviewer also identified an unbounded missing-field preview. Reproduced a
  25-missing-field case; rendering is now capped at 20 with explicit truncation,
  while all 25 field positions remain saved. No review finding remains deferred.
- Final focused duplicate/unified tests after fixes: **221 passed**, zero
  failures/errors/warnings/skips (tmp/scientific-duplicates-review-green.log).
- A real supervised worker evaluated 19 synthetic rows across three tables.
  It saved all 10 findings: 4 matching groups, 3 conflict groups and 3 insufficient
  rows. Matching and conflict memberships overlap; unique affected rows total 11.
  Abundance: 7 rows, 2 matching groups, 1 conflict group, 5 unique affected rows,
  1 insufficient row. Biological: 6 rows, 1 matching group, 1 conflict group,
  3 affected rows. Environmental: 6 rows, 1 matching group, 1 conflict group,
  3 affected rows, 2 insufficient rows. Exact-row groups: 0, as source IDs differ.
  Source hashes were unchanged and reopening reproduced saved results.
- Browser acceptance on localhost:8799: inspected saved summary (19 assessed,
  16 ready, 4 matching groups, 3 conflicts, 11 unique affected rows, 3 insufficient
  rows, 10 retained findings). Switched the actual Filter to Conflicting values
  and confirmed 3 saved records with original abundance/length/temperature values;
  switched to Matching scientific information and left 4 groups open. Screenshot
  inspection confirmed the existing responsive/horizontally scrollable table
  layout. Browser tab retained as a user-facing demonstration.

Tests additionally cover exact representations, wide/long layouts, type/unit,
replicate/individual/depth separation, missing markers, duplicate headers,
within-table isolation, partial coverage, unconfigured/stale tables, queued frozen
configuration, cancellation, source races, whole-group budgets, SQL classification
filters and escaped Shiny evidence. No live external scientific service is used.

## Final checks

- Full source suite after all fixes: **3,940 passed; 0 failed, errors, warnings
  or skips**. tools/test-step1.R exited 0; log tmp/scientific-duplicates-full.log.
- Package build and installed-package tests passed. R CMD check ended with
  **1 WARNING**, and check-step1.R correctly returned nonzero because it requires
  Status: OK. The warning is the baseline non-ASCII R source text in app_ui.R,
  geodetic_registration.R, mod_calendar_saved.R, mod_geographic_information.R,
  mod_validation_results.R, ui_parser_detection.R and validation_geography.R.
  Comparison against cbe67a2 confirmed identical character counts and code points
  in all seven files (1, 1, 3, 3, 3, 3, 3 respectively). No new scientific file
  adds this warning. Logs: tmp/scientific-duplicates-package.log and the ignored
  ecoplatform-r/evidence/scientific-duplicates/package-check.txt.
- Final git diff --check passed. Changes remain uncommitted on
  feat/exact-repeated-rows, including the preserved prior exact-row increment.
- Local demo returned HTTP 200; browser summary and conflict/matching filters
  were inspected. No later duplicate-check increment was started.

## Reproduce

    Rscript --vanilla tools/test-step1.R
    Rscript --vanilla tools/check-step1.R
    Rscript --vanilla tools/manual-scientific-duplicates.R

Use the established local R development library. The manual script creates a new
non-synchronised local runtime and refuses to overwrite an existing one. Set
ECODATA_SCIENTIFIC_DEMO_ROOT for a chosen new path. Manual UI steps are in
docs/user-guide/scientific-duplicates.md.
