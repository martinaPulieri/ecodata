# Task 3, Step 3 verification: coordinate checks

User scope: implement Step 3 after approval of Step 2; do not stage, commit or
push; stop for approval before spatial consistency or later implementation.
Approved policy: GEO-1.0. Previous uncommitted Step 2 work is retained.

## Delivered

- Pure `check_coordinate_pair()` and a versioned coordinate-rule catalogue for
  GEO-01/02/03/04/09, with temporary numeric views and original strings preserved.
- Read-only `run_coordinate_validation()` over the existing full-table reader.
  Independent confirmed groups retain source/configuration/mapping/rule hashes,
  record locators, component evidence and per-rule coverage. No database writes.
- Explicit per-role missing markers in confirmed declarations; no default NA,
  Inf or numeric-zero sentinel conversion. Parser decimal settings are respected.
- Public API help, user guide and repeatable synthetic acceptance script.

## Verification evidence

- Tests first detected the missing pure/service APIs before implementation.
- Final focused suite: **125 assertions passed**, zero failures, errors, warnings
  or skips. Coverage includes Unicode whitespace, exact markers, empty marker
  arrays after JSON persistence, decimal comma, exponent syntax, nonfinite
  values, DMS/hemisphere/units/mixed separators, zero, inclusive poles/dateline,
  exact just-outside limits, unsupported CRS, per-record CRS, stale mappings,
  unknown/empty populations, shared output quotas, source tampering, independent
  resources/groups, no-write behaviour and cancellation after partial assessment.
- Read-only review found a numeric severity defect: malformed exponents with
  whitespace were unsupported warnings, and leading-decimal hemisphere forms
  were critical. Regression tests reproduced it; classification now follows policy.
- Synthetic acceptance uses nine records with independently specified outcomes.
  Rule totals reconcile to nine records each; source integrity and absence of
  result/operation writes are checked. Output repeats identically after reopening
  SQLite. No working runtime is read or overwritten.
- Package installation is checked in a separate workspace test library; source
  dependencies are reused. No spatial packages, reference layers or services
  are installed or downloaded by this increment.

Final full regression suite: **1,452 assertions passed**, zero failures, errors,
warnings or skips, including 125 coordinate assertions. Isolated installation
completed successfully in `tmp/ecodata-coordinate-final-library`; installed API
smoke checks verified the pinned rule resource, exact-boundary handling, valid
zero coordinates and unsupported east-hemisphere notation. The nine-row manual
acceptance script passed on the final code. Git whitespace checks passed; no
changes were staged, committed or pushed.

## Reproduce

Run from `ecoplatform-r/` with the project's existing user library available and
`ECODATA_R_LIBRARY` pointing to the existing workspace `tmp/ecodata-r-library`:

```powershell
& 'C:/Program Files/R/R-4.4.3/bin/Rscript.exe' --vanilla tools/manual-coordinate-checks.R
& 'C:/Program Files/R/R-4.4.3/bin/Rscript.exe' --vanilla tools/test-step1.R
```

Focused check: after `pkgload::load_all()`, use
`testthat::test_dir("tests/testthat", filter="coordinate-checks")`.

## Policy choices and limits

Range checks resolve only pinned explicit WGS 84 aliases in this increment.
Other CRSs lack resolved axis/unit evidence and produce a prerequisite limitation;
they do not disable pair/numeric checks. No conversion or inference occurs.
Exact decimal comparison at range limits protects against binary rounding.
Numeric values elsewhere are temporary double-precision views, never corrections.

Shiny execution/persistence integration remains Step 5; no geographic Run action
or results-table migration is added here. There is no new browser workflow to
verify in Step 3. Country/environment consistency, uncertainty assessment,
reference layers and calendar validity remain deferred. No changes are staged,
committed or pushed. Stop after verification and wait for user approval.
