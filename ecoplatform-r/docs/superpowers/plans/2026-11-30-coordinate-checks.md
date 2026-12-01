# Task 3, Step 3: Coordinate Checks Implementation Plan

> Execute inline using superpowers:executing-plans and test-driven-development.
> User restriction: do not stage, commit or push; stop after Step 3 for approval.

**Goal:** Assess confirmed coordinate groups without changing scientific values.
**Architecture:** Pure pair checks in `R/validation_geography.R`, called by a
read-only service in `R/service_coordinates.R` over the existing full-table reader.
Freeze rule definitions and source/configuration/mapping evidence in results.
Shiny execution/persistence integration remains the separately approved Step 5.
**Tech stack:** Existing R, jsonlite, testthat and immutable configuration contracts.
**Spec:** `docs/decisions/2026-11-30-geographic-validation-policy.md` (approved GEO-1.0).

## Global constraints

- Implement GEO-01/02/03/04/09 only; optional uncertainty and spatial checks wait.
- Original strings, field positions, source hashes and configuration revisions remain intact.
- Unknown/stale mappings or CRS yield explicit coverage limitations, not passes.
- Numeric/pair checks run independently of CRS; bounds require confirmed usable geographic CRS.
- Zero and inclusive pole/dateline boundaries are valid; no swapping or wrapping.
- Exact field-specific markers require confirmation; no inferred sentinel values.
- No geographic Run button, results migration, reference download or calendar validation.

## Review focus

- Unicode whitespace, literal NA/Inf/NaN, overflow and decimal-comma ambiguity.
- Per-record CRS with blanks/conflicts and projected/unsupported declarations.
- Both components invalid/missing: one outcome per row/group/rule; component evidence retained.
- Stale parser bindings, duplicate headers and independent resources/groups.
- Cancellation, quotas, source tampering and frozen-context reproducibility.

## Task 1: Pure coordinate assessments

Files: `R/validation_geography.R`, `inst/rules/geographic-coordinates-1.0.json`,
`tests/testthat/test-coordinate-checks.R`.

- [x] Write failing acceptance tests for numeric syntax, pair completeness,
  explicit CRS prerequisites, inclusive bounds and representation diagnostics.
- [x] Implement `check_coordinate_pair(latitude, longitude, crs=NULL,
  decimal_mark=".", missing_markers=list())` returning original strings,
  parsed components and one assessment per enabled coordinate rule.
- [x] Pin severity, bounds and supported CRS aliases in a versioned rule catalogue.
- [x] Run focused tests and inspect outcomes: 125 assertions, no failures/errors/warnings/skips.

## Task 2: Read-only mapped execution

Files: `R/service_coordinates.R`, geographic-declaration service (optional exact
markers), tests, generated API help and manual verification script.

- [x] Write failing tests for confirmed groups, stale/missing prerequisites,
  multiple groups/resources, row CRS, quota, cancellation and post-read tampering.
- [x] Implement `run_coordinate_validation(repo, version_id, config_id,
  cancelled=function()FALSE, max_output_rows=25000L,
  expected_workspace_revision=NULL)` returning independent group records and coverage.
- [x] Keep per-rule counts distinct from overlapping findings/unique affected rows.
- [x] Verify no operations/configurations/results are saved by the service.
- [x] Generate API help; run synthetic acceptance, regression suite and isolated installation.
- [x] Obtain read-only code review; fix numeric severity findings with regression tests.
- [x] Record verification and limitations. Stop for user approval.

## Progress and rulings

- Started from the already approved, uncommitted Step 2 checkout on
  `feat/input-history-foundation`; preserve all existing changes.
- Ruling: range checks initially resolve explicit WGS 84 aliases only. Other
  CRSs lack confirmed unit/axis metadata in the current contract, so reporting
  unsupported CRS is safer than guessing degrees. No CRS conversion is added.
- Ruling: field-specific coordinate missing markers are an optional confirmed
  declaration/API setting. No inferred markers or new configuration UI is added.
- Ruling: numeric-zero markers are rejected, preserving the approved zero-value
  policy even in explicit marker configuration. Nonzero sentinels require an
  exact field-specific confirmation.
- Review fix: malformed whitespace-containing exponents remain critical; leading
  decimal hemisphere notation and mixed separators are unsupported warnings.
- Verification fix: explicitly empty marker arrays survive JSON round trips as
  empty character vectors. Saved groups therefore remain usable after retrieval.
- No later step or repository publication is authorised by this plan.
- Completed Step 3: 1,452 full-suite assertions passed (125 coordinate assertions),
  zero failures/errors/warnings/skips. Synthetic acceptance, isolated installation
  and installed API/rule-resource smoke checks passed. Nothing staged/committed/pushed.
