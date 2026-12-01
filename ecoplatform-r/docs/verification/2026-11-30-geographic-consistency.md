# Task 3, Step 4 verification: geographic consistency

Scope authorised on 30 November 2026: Step 4 only. Preserve approved uncommitted
Steps 2/3; no staging, commits or pushes; stop for approval before further work.

## Implementation and evidence

- GEO-05/06/07/08 assess scoped country resolution, coordinate-country screening,
  declared environment and supplied horizontal uncertainty. The independent
  read-only service retains complete coordinate/source/CRS evidence and per-rule
  coverage; original scientific values and SQLite records are unchanged.
- A pinned Natural Earth manifest records 298 country map units (5.1.1), 11 land
  features (5.1.1), 1,355 lakes (5.0.0) and 99 disputed-area features (5.1.1).
  Raw/derived files are in managed local storage outside Dropbox. Source licences,
  member/archive/derived hashes, releases, CRS, software and geometry repair logs
  are in `inst/reference-manifests/geography-natural-earth-1.0.json`.
- Acquisition/build completed successfully and verified offline reload. One
  map-unit and 19 lake geometries required explicitly recorded reference repair;
  raw archives were retained unchanged. An observed small polygon around `(0,0)`
  was retained and recorded as a reference limitation.
- Final focused run: **145 assertions passed**, zero failures/errors/warnings/
  skips: 88 new geographic-consistency assertions plus 57 field-confirmation
  assertions. Tests first detected absent APIs; targeted failing regressions
  preceded the review and boundary-applicability fixes.
- Read-only review found country resolution coupled to geometry availability and
  missing coordinate evidence in returned rows. Both were reproduced and fixed.
  A standalone verified lookup now survives missing geometry, and each spatial
  row retains the exact coordinate assessment used.
- Exact repeated observations reuse the scientific assessment only. Three
  repeated fixture rows still have three distinct locators and reconciled totals.
- Seven real-reference synthetic acceptance cases passed, with expected findings,
  independent rule totals, unchanged sources/references, no result writes and
  identical output after reopening SQLite.
- Existing spatial packages were reused. DESCRIPTION declares sf/s2; renv.lock
  adds their missing dependency records while preserving pre-existing records.

Isolated package installation completed and its final-location load checks passed.
Windows denied the staging-directory rename, so R used its normal copy fallback;
the final installed API/manifest/geodesic smoke check passed independently.
Final full regression suite: **1,540 assertions passed**, zero failures, errors,
warnings or skips, including 88 new geographic-consistency assertions. The final
installed APIs, packaged manifest and geodesic country/environment smoke checks
passed independently. The pinned real lookup also retained literal `NA` for
Namibia, rather than treating it as a missing marker. Git whitespace checks passed;
no changes were staged, committed or pushed.

## Reproduction

From `ecoplatform-r/`, with existing R dependencies available:

```powershell
Rscript --vanilla tools/test-step1.R
Rscript --vanilla tools/manual-geographic-consistency.R <local-reference-root>
```

For focused tests, load with `pkgload::load_all()` and use
`testthat::test_dir("tests/testthat", filter="geographic")`.
The acquisition tool is explicit maintenance, not part of validation. The default
installed manifest expects its exact recorded files under the supplied root.

## Decisions and remaining limits

- Explicit context/margins/territorial settings are persisted through the
  declaration API. No Step 5 Shiny execution or scientific-result migration.
- Offshore points without a territorial expectation are not applicable to the
  country-polygon check, including near-shore points; a regression pins this.
- Country-code/name support is a vetted reference-derived lookup. Ambiguous
  units, disputed/historical context and missing prerequisites remain explicit.
- Distances use S2 spherical geodesics; margins are policy values, not an accuracy
  guarantee. Lake/coast uncertainty and reference omissions prevent habitat proof.
- Review measured 20 scalar real-reference observations in 1.47 seconds after
  preparation. Per-call reuse improves repeated observations, but the output-row
  quota is not a throughput guarantee. Large unique-coordinate workloads remain
  to be benchmarked/batched before interactive deployment.
- Calendar checks, UI/result integration and later steps remain deferred.
  No working runtime was overwritten and no repository publication was performed.
