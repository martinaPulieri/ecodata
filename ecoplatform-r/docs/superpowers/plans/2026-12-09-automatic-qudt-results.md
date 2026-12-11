# Automatic QUDT Results Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Automatically assess saved unit sources when Run checks is clicked and show grouped exceptions in Results; preserve original datasets.

**Architecture:** Add an automatically included units validation family to the frozen request/worker/results pipeline. Reuse offline QUDT matching against literal source expressions, ignoring past selected interpretations as evidence of a match. Remove QUDT controls and calculation from source review/save.

**Tech Stack:** R 4.4, Shiny, SQLite, existing QUDT 3.5.4 catalogue.

**Spec:** User-approved workflow in chat: automatic execution with Run checks, Results exceptions, full applicable scope, explicit unassessed populations, custom annotations separate from vocabulary recognition, immutable dataset and versioned results. Unit-column setup is investigation/proposal only.

## Global Constraints

- No changes to original dataset; no conversions or scientific suitability checks.
- No separate QUDT button/checkbox or per-measurement QUDT decisions.
- Include units automatically when saved unit associations exist; permit a units-only Run checks.
- Freeze catalogue identity/checksum. Historical Results read saved data only.
- Unknown, draft, stale, unreadable and budget-limited populations must never appear as passing.
- Continue current feature checkout, preserve unrelated local changes, no commit/push requested.

## Review Focus

- Submit/retry idempotency, units-only UI, no saved units and mixed-check requests.
- Automatic assessment ignores past manually selected QUDT interpretations; custom remains an annotation.
- Row-dependent units, shared fields, long-table scopes and linked-source integrity.
- Limits, cancellation, catalogue changes and source edits between submission and commit.
- Exception filtering/pagination, affected row evidence, empty findings with incomplete coverage.

### Task 1: Automatic assessment and persistence

**Files:** Create R/validation_units.R and tests/testthat/test-automatic-qudt.R; modify service_validation.R, repository_validation_results.R.

**Interfaces:** `run_unit_family(repo,frozen,limits,cancelled,progress)` returns family status/mappings, grouped findings, checks, coverage; `freeze_unit_catalogue()` captures manifest; `unit_validation_summary(mappings)` aggregates saved counts; `unit_validation_families(families,config)` automatically appends units.

- [ ] RED: real queued/worker/persisted unit-only and mixed requests, valid/unmatched/missing/case/ambiguous/deprecated, raw expression despite saved interpretation, incomplete and stale mapping, full scope, grouped targets, limits/cancellation, catalogue integrity and saved Results.
- [ ] GREEN: integrate submission freeze, worker, normalised findings/coverage, query filtering and summary, preserving idempotency and input integrity.

### Task 2: Run checks UI and Results

**Files:** Modify mod_date_information.R, validation_ui_selection.R, mod_validation.R, app_ui.R, ui_results_navigator.R, mod_validation_results.R; create test-automatic-qudt-shiny.R.

- [ ] RED: units-only Run checks, automatic addition with other checks, Units - QUDT navigator, grouped exceptions and empty-match summary, no measurement-review QUDT controls or save-time comparison.
- [ ] GREEN: remove inline QUDT UI and save-time calculation; wire automatic effective UI selection and Results, status filters and details.

### Task 3: Verification and column-setup proposal

- [ ] Run focused tests; fresh review; full project suite on a frozen snapshot; installed package smoke; update guide and ledger.
- [ ] Reproduce value/unit confusion in current source setup without modifying it. Propose selecting measurement fields first, then unit sources inside each measurement box; distinguish long and wide shapes, exclude unit/type/code fields from measurement selection, confirm pairing preview. Await approval for setup changes.

## Execution record

Approved implementation requested; proceed inline. Existing feature branch contains uncommitted step 1 and prior QUDT work plus unrelated results-navigator changes. Preserve unrelated work. Prior full baseline: 4,518 assertions across 99 files. Task progress and test evidence appended here.

- Task 1/2 implemented. Initial integration: 223 passing focused assertions. Additional automatic worker/UI boundaries: 72 assertions passing after RED→GREEN fixes.
- Fresh read-only review: six Important issues identified; fixes covered by failing/passing tests: bounded unassessed evidence with no SQL row targets; exact affected field positions for shared inline expressions; no success message for failed/cancelled/empty runs; stale schema guard before accessing retired positions; unchanged legacy custom annotations projected without comparison; mixed-check preparation after source-only unit save.
- Additional RED→GREEN fixes: ambiguity precedes deprecated-candidate flag; units-only background preparation retries when the current form token loads. Final Results definition links permit only QUDT unit URLs.
- Unit-column investigation reproduced in disposable real Shiny module: selecting both value and unit in the generic picker creates two measurements; the unit field then rejects itself as its own unit source. Evidence: workspace tmp/diagnose-unit-column.log. Proposal saved in docs/decisions/unit-column-setup-proposal.md; no setup changes implemented.
- Final verification running on workspace tmp/automatic-qudt-final-snapshot: all 100 project test files in four workers, focused source/QUDT/Results runner, installed-package automatic workflow smoke. No runtime source edits during this verification. Rd updates are documentation-only.
- Updated full app started on http://127.0.0.1:18900/ using the existing test runtime. Older ports remain untouched and may show old code.
- Final focused verification: 264 assertions passed, zero failures/errors/warnings/skips; workspace tmp/automatic-qudt-focused-final.log. Installed-package automatic workflow smoke passed, including original bytes/qualifiers, source-only save, mixed requests, frozen catalogue and persisted exceptions/coverage; tmp/automatic-qudt-installed-smoke.log.
- Browser automation timed out on the updated URL. Visual review is not claimed. Source and catalogue files match the frozen full-suite snapshot.
- Updated full app HTTP 200 and Run checks button confirmed on port 18900. Package build and R CMD check syntax/loading/dependency/documentation checks passed; one unrelated non-ASCII portability warning remains in other R files. Unit-column setup remains unchanged pending approval.
- Full suite identified an obsolete exact-message assertion in test-unified-validation.R: the empty-run guard still correctly rejects a request without selected checks or saved units, with zero configuration/operation writes, but now offers the saved-unit option. Updated the assertion to match selection guidance semantically, retaining all side-effect and unsupported-family assertions. Production code unchanged. Targeted unified-validation rerun recorded separately; initial full-suite log retained for audit.
- Final startup regression fixed: an empty workspace's initial no-selection event called current_context before a dataset existed; its silent Shiny prerequisite was caught as a blank notice. selected_families now treats missing context as no unit selection. Existing check-driven-information regression reproduced RED and passed GREEN. Final affected reruns: 363 assertions, zero failures/errors/warnings/skips.
- Verification complete: all 100 test files executed; latest per-file results after affected reruns total 4,559 passing assertions and zero failures/errors/warnings/skips. Evidence: workspace tmp/automatic-qudt-regression-2026-12-09/final-summary.txt and final-results.rds. Original worker logs retain the two initial failures; affected reruns replace only their corresponding files in the consolidated record. No unrelated tests were removed or skipped.
- Final installed-package workflow smoke passed after the startup fix. Implementation and catalogue match the final verification snapshot. Final Shiny instance http://127.0.0.1:18902/ returns HTTP 200; it uses the existing test runtime. Older ports may show older code.
- Tasks 1–3 complete. Column setup proposal remains unimplemented pending user approval. No commits, merge, push or publication performed; original dataset bytes remain unchanged.
