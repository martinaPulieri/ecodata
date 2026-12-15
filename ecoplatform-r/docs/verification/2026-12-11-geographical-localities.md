# Italian administrative areas and Veneto lagoons — verification

Approved scope: the integrated Configuration → Validation → Results mockup, Italian municipality/province/region and Veneto lagoon checks, WGS84 and Gauss–Boaga West/East. No input coordinate conversion or station-reference feature was added.

## Completed evidence

- New locality tests were observed failing before implementation: missing assessment/readiness/operation functions and unpersisted settings. Core/UI tests then passed.
- Independent review identified and drove fixes for whole-layer work per observation, repeated unnamed/equal lagoon labels, official parent codes and bilingual region names, explicit regional datum operations, historical legacy bundles and stale evidence after reference invalidation.
- Final new-feature regression group: **74 assertions passed, 0 failed, 0 errors, 0 warnings, 0 skipped** (`geography-final-new-tests.log`). Includes Shiny collection through the existing Run action, saved worker results, reference-change revocation, source preservation, WGS84 geodesic assessment, both Gauss–Boaga zones, wrong-zone/swapped axes, boundaries, ambiguity, missing references, exact parent scope, repeated-record indexing and operation identity.
- Actual pinned-reference build completed and reloaded all three CRS products with full file-integrity verification. Counts: **7,896 municipalities; 110 provinces/metropolitan cities; 20 regions; 35 named lagoon/waterbody surfaces**.
- Independent real-location checks: Rome WGS84 (41.9028, 12.4964) resolves `ISTAT:municipality:058091` and passes. The source Caleri station (West X=1761998.2, Y=4996281.44) lies ~52.1 m from the source waterbody boundary and correctly remains uncertain under the 100 m margin in both Gauss–Boaga zones. The East control is derived in the verification script only; validation never transforms input coordinates.
- Source archives retained: ISTAT SHA256 `b011a590656c3a3ebc297fba80726a376aa843b6f164641cf6a4a990021a81d6`; ARPAV SHA256 `8950172d4ac18e3fdb6257d9f9d25cb181d0eddd1082c1fc205bd2ac147ab2b2`.
- Separate installed-package verification: `R CMD INSTALL --no-multiarch` completed successfully in `tmp/geography-installed-library`. The installed namespace, `geographic-localities-1.1` policy, pinned source catalogue, East-zone readiness and existing workflow UI passed the installed-package smoke check.
- Isolated delivery snapshot: exported only the staged geographical changes over repository HEAD, excluding unrelated pending work. Its feature tests passed **74 assertions, 0 failures/errors/warnings/skips**. The UI test uses the repository's standard prepared-workflow fixture so it works with both the committed workflow and the pending workspace improvements.
- Derived Venice spherical self-crossing was diagnosed and repaired using recorded `sf::st_make_valid`; the operation log retains affected feature identity, validity reason and method. All derived geometries passed final checks.

## Reproducible checks

Use the project's R 4.4.3 libraries (sf 1.0.24, s2 1.1.9; GDAL 3.10.1, PROJ 9.5.1). From `ecoplatform-r`, load the package with `pkgload::load_all('.', quiet=TRUE)` and run:

```r
testthat::test_dir('tests/testthat', filter='geographic-localities|reference-locality-build', reporter='summary')
testthat::test_dir('tests/testthat', reporter='summary')
```

The explicit reference builder and pinned source paths are documented in the [user guide](../user-guide/geographical-locality-checks.md). Validation requires no networking.

## Manual acceptance

1. Start a fresh app process with the current source, or restart the app so it loads these changes.
2. Select the geographical check in Configuration and choose Next. Confirm the existing navigation and other check-family controls remain available.
3. In Validation map sample `GAUSS BOAGA OVEST X/Y` and `LAGUNA`, choose EPSG:3003, locality type lagoon, parent `Veneto` or `05`. Select the installed local reference root `C:/Users/tina_/AppData/Local/ecodata/reference-cache/italy-veneto-1.0-ready` if another environment root is explicitly configured.
4. Confirm Reference readiness declares compatible evidence, with verification deferred until Run. Review the independent locality margin.
5. Run checks once. In Results → Coordinates & geography, inspect matched feature identity, original values, rule outcomes, boundary evidence and limitations. Near-boundary points remain uncertain.
6. Repeat with a municipality locality field; review the administrative match rather than a lagoon match. Use another coordinate group for province/region fields.
7. Test a missing/ambiguous name and unavailable reference. Neither produces a spatial pass. After a reference changes during execution, saved checks are not evaluated and stale locality evidence is removed.

## Limits and delivery context

These are screening references, not certified geodetic or legal boundaries. The administrative source is generalised and its positional accuracy is not uniformly certified. Explicit historical context stays uncertain. Lagoon water surfaces may omit ecological extents. Both sources share each CRS locality product, so changed shared source evidence invalidates that complete product. Station references remain out of scope. Projected zone extrapolation and remote-island accuracy are disclosed.

The checkout already contained extensive pending edits, including navigation/results work. These were preserved. The independent review was performed on the evolving feature and its important findings were addressed; final evidence comes from subsequent tests and actual reference verification.

Full application regression result: **5,950 assertions passed; 0 failures, 0 errors, 0 warnings, 0 skipped**. Log: `tmp/geography-full-suite.log` in the workspace. The isolated staged-feature test group also passed 74 assertions independently of the unrelated pending work. The two shared UI files were staged with only the geographical reference default and locality evidence additions; their unrelated edits remain unstaged.
