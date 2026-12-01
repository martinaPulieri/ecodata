# Task 3, Step 2 verification: geographic field confirmation

Scope authorised on 30 November 2026: implement geographic field confirmation
only; do not commit/push; stop for approval before further steps. Policy GEO-1.0
was approved before this increment. Work remains on the existing
`feat/input-history-foundation` source checkout; no working runtime was replaced.

## Implementation

- New service prepares role suggestions and appends explicit confirmations to
  `metadata.geographic_confirmation` in the existing immutable configuration
  payload. No database migration is needed. The existing validation specification
  remains unchanged; geography is not an executable validation family yet.
- New Shiny panel reuses the existing background table preparation after Next.
  It supports distinct group labels, positional roles, table/row/unknown CRS,
  category mappings, supporting evidence, explicit confirmation and clearing a
  selected table. Other resources and date/linkage declarations are retained.
- A configuration transaction hook marks geography stale after changes to its
  resource's parser or archive settings. Reverting settings does not revive it.
- Two exported APIs have generated roxygen help and namespace declarations.
  The user guide describes the confirmation and re-entry workflow.

## Checks performed

- Baseline full suite: 1,270 assertions passed; zero failures, errors, warnings
  or skips. Initial sandbox execution could not read the user package library;
  subsequent checks used the existing library with approved execution access.
  No dependencies were installed.
- New service tests were run before implementation and detected the absent API.
  A Shiny test likewise detected the absent panel before its implementation.
- Focused tests cover explicit approval, immutable prior configurations and
  source hashes, restart retrieval, multiple groups, optional roles, unknown and
  per-record CRS, clear/replacement semantics, malformed/forged declarations,
  stale revisions, source isolation, duplicate headers, descriptor suggestions,
  parser invalidation, lifecycle remove/restore and coexistence with date rules.
- Read-only code review identified draft loss on group-count changes and missing
  HTTPS Darwin Core term matching. Both were reproduced by failing tests and
  fixed. Surviving group inputs now retain isolated draft values; HTTP and HTTPS
  term URIs both supply unconfirmed suggestions.
- Synthetic acceptance script passed: confirmation persisted, original values
  unchanged, prior configuration retained, no validation run created, identical
  confirmation retrieved after reopening SQLite.
- Browser inspection on a fresh synthetic local runtime verified the actual
  Missing information form, saved assignments, per-record datum, adding/removing
  a group without losing an edited label, explicit checkbox and successful save
  notification. The synthetic server was stopped after inspection.
- Package installed successfully into a separate workspace test library, passed
  installation load checks and exposed both geographic APIs. The existing working
  package/runtime was not overwritten.
- Git whitespace check passed; no changes staged, committed or pushed.

Final full regression suite: **1,327 assertions passed; zero failures, errors,
warnings or skips**, including 57 new geographic-confirmation assertions.

## Reproduce

From `ecoplatform-r/`, with the existing user dependency library available and
`ECODATA_R_LIBRARY` set to the workspace `tmp/ecodata-r-library`:

```powershell
& 'C:/Program Files/R/R-4.4.3/bin/Rscript.exe' --vanilla tools/test-step1.R
& 'C:/Program Files/R/R-4.4.3/bin/Rscript.exe' --vanilla tools/manual-geographic-information.R
```

For a focused run, load the package with `pkgload::load_all()` and run
`testthat::test_dir("tests/testthat", filter="geographic-information")`.
The `--serve` option on the manual script starts a separate synthetic browser
review at port 3875. Do not point it at an existing working runtime.

## Limits and next gate

This is field confirmation, not RF09 scientific validation. No numeric/range,
country, environment or CRS transformation checks run; no reference layers are
downloaded. Calendar validity remains deferred. Saving a geography revision
invalidates the prepared form; generate a new preview/Next to reopen it. Save
geography before drafting date selections. No later step starts before approval.
