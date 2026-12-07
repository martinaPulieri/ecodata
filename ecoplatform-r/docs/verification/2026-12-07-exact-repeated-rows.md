# Exact repeated rows: verification

Scope: only the user-approved first RF11 increment. Every decoded source column
is compared within each table, including source IDs. Scientific keys, identifier
conflicts, cross-table comparisons, normalisation and removal remain outside it.

## Observed evidence

- Baseline structural/unified validation tests passed before implementation.
- New regression tests first failed because the exact-row engine and duplicate
  validation family were absent. Implemented the engine, managed execution,
  findings/targets, summaries and Shiny integration to pass those tests.
- Focused duplicate, structural and unified Shiny tests: 203 assertions passed,
  zero failures, errors, warnings or skips (exact-rows-focused.log).
- A real supervised worker on 10 synthetic rows saved 2 groups: rows 1/2 and
  4/5/6. Counts: 5 affected rows, 3 additional copies, no omitted details.
  Source hashes were unchanged and reopening retrieved the same saved counts.
- Tests cover positional column equality, duplicate headers, CR separator
  collisions, Unicode composition distinctions, source IDs, whitespace, numeric
  text, blank versus literal NA, complete-group/shared budgets, archive members,
  unreadable siblings, partial coverage, parser approval, cancellation, source
  races, SQL pagination and escaping of source HTML in both finding views.
- Independent read-only review found one important wide-table performance issue.
  A manual 2-row/40,000-column regression took 26 seconds and failed a 10-second
  smoke bound. Bounded integer partition refinement reduced this to 2.87 seconds.
  Whole-branch review found no other important/critical issues.
- Reviewer minor, deferred: duplicate-header equality has pure-engine coverage;
  a separate end-to-end duplicate-header persistence/rendering assertion is not
  included. The existing positional header/column architecture is reused.
- Local demo returned HTTP 200 on port 8798. Visual browser inspection could not
  be completed: in-app navigation timed out and native computer use was stopped
  by its current-URL restriction. Automated Shiny view checks passed. Do not claim
  a visual/browser acceptance pass.

## Final checks

- Final full source suite after the performance correction: **3,828 passed;
  0 failed, errors, warnings or skips**. Command: tools/test-step1.R;
  workspace log: tmp/exact-rows-full.log. Process exited 0.
- Final package build succeeded; installed-package tests passed. R CMD check
  ended with **1 WARNING**, and check-step1.R correctly returned nonzero because
  it requires Status: OK. The warning is pre-existing non-ASCII R source text in
  app_ui.R, geodetic_registration.R, mod_calendar_saved.R,
  mod_geographic_information.R, mod_validation_results.R, ui_parser_detection.R
  and validation_geography.R. Comparing HEAD:cbe67a2 source bytes with current
  text confirmed identical non-ASCII character counts and code points in all
  seven files (1, 1, 3, 3, 3, 3, 3 respectively). No new feature file introduces
  non-ASCII R source text. No code change was made to address unrelated baseline
  portability. Logs: tmp/exact-rows-package-final.log and local ignored
  ecoplatform-r/evidence/exact-rows-final/package-check.txt.
- Final git diff --check passed. Changes remain uncommitted on
  feat/exact-repeated-rows for user inspection. No later duplicate step started.

## Reproduce

From ecoplatform-r with the established development library:

    Rscript --vanilla tools/test-step1.R
    Rscript --vanilla tools/check-step1.R
    Rscript --vanilla tools/manual-exact-duplicates.R

Manual Shiny check: choose a registered synthetic table, select Exact repeated
rows under Validation, run it, then inspect Exact repeated-row groups under
Results. Confirm row numbers exclude the header, all group members are counted,
original values are unchanged and saved groups are available after restart.

Output limits count member rows and retain complete groups only. Omitted group
and member counts are explicit; partial reads do not certify an entire table.
No commit/push or later duplicate-check increment was performed.
