# Categorical Validation Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add the user-approved category inventories, user-supplied dictionaries, exact membership and case/whitespace diagnostics to Shiny validation.

**Architecture:** A pure profiler assesses exact source strings; positional declarations and dictionary contents are saved in immutable configuration metadata. A categorical validation family runs through the existing background worker, SQLite results and Results navigator. A separate Shiny editor saves declarations before Run checks.

**Tech Stack:** Existing R, Shiny and SQLite stack; no new dependencies.

**Spec:** User-approved six-step proposal in this chat; first release explicitly selected on 2026-12-09.

## Global constraints

- Preserve original values and files; no cleaning or automatic dictionary inference.
- Explicitly selected columns, including numeric codes; independent dictionaries per column.
- No dictionary means inventory only, membership not assessed.
- Exact membership is case/whitespace sensitive. ASCII case folding and Unicode whitespace trimming produce diagnostics only, never acceptance or corrections.
- Blank and whitespace-only values remain separate. No implicit NA/unknown missing markers.
- Supplied dictionaries are pasted one value per line or uploaded as UTF-8 TXT, one value per line, without a header. Retain exact contents, source label and hash. Reject empty entries and exact duplicates.
- Configuration, reading provenance and policies are frozen; stale declarations cannot run after parser/schema changes.
- Respect full-reader and detail quotas, cancellation and source integrity checks.

## Review focus

Numeric codes with leading zeros, dictionary collisions after diagnostic normalization, duplicate column headers, stale editors after a source switch, and truncated reads must preserve their meaning and coverage.

### Task 1: Assessment and configuration

Files: R/validation_categories.R; R/service_category_information.R; tests/testthat/test-categories.R.

- [x] Write failing tests for `profile_categories(values, dictionary=NULL, cancelled=...)`: hand-specified inventory counts, source rows, exact matches and diagnostic collisions, blanks and numeric strings.
- [x] Run focused tests and observe missing-feature failures.
- [x] Implement the profiler, dictionary validation/import and source-bound declaration save/inheritance with strict stale-context checks.
- [x] Verify numeric codes, Unicode text, dictionary duplicates, no-dictionary behavior and immutable revisions.

### Task 2: Saved validation execution

Files: R/service_category_execution.R; service_validation.R; repository_validation_results.R; validation_ui_selection.R; repository_configuration.R; tests/testthat/test-categories.R.

- [x] Write failing end-to-end tests for submission, frozen dictionaries, coverage, detail budgets, cancellation, stale declarations, pagination and restart.
- [x] Implement `run_category_family(repo,frozen,limits,cancelled,progress)` and source invalidation, with bounded row evidence and complete assessed counts.
- [x] Register the family and persist inventories as saved detail rows and diagnostics as findings.
- [x] Verify focused tests and regression suite.

### Task 3: Shiny and results demonstration

Files: R/mod_category_information.R; R/ui_category_results.R; app_ui.R; mod_workspace.R; mod_date_information.R; mod_validation.R; mod_validation_results.R; ui_results_navigator.R; repository_results_issues.R; tests/testthat/test-category-shiny.R; docs/user-guide/categorical-columns.md; tools/manual-categories.R.

- [x] Write failing Shiny tests for source-bound editor saving, dictionary upload, persistence and Results rendering.
- [x] Add an optional check with a table/column editor, inventory-only or dictionary mode, explicit save and persisted declarations list. Connect categorical-only runs without requesting dates.
- [x] Display saved inventories, category counts/proportions/source examples and diagnostics in Results.
- [x] Run focused and full checks, inspect a synthetic demo in the browser, and present actual results.

## Execution record

User explicitly requested implementation of the proposed first release. Execute inline without another approval round. Work in the existing feature checkout to retain current uncommitted navigation/unit integrations; do not stage, commit or publish unrelated work. R tests need elevated read access to the existing AppData R library; sandbox-only R cannot load pkgload. No new worktree created.


Task 1: complete - 34 assessment/configuration assertions passed after observed missing-feature failures.
Task 2: complete - saved worker runs, quotas, cancellation, source invalidation, pagination and restart verified.
Task 3: complete - focused suite 84 assertions; real background demo and browser save/run/results/coverage verified. Full regression/package-check outcomes are recorded in the verification report.
Final review: independent reviewer identified missing coverage fields and removal reconfirming stale siblings. Both reproduced RED and fixed GREEN, including whole-workspace rendering and stale-removal regressions.
Ruling: diagnostic case folding is ASCII-only; Unicode spelling remains exact to avoid locale-dependent interpretation. Cost: non-ASCII case variants remain unlisted rather than receiving case suggestions.
Ruling: dictionaries use UTF-8 TXT, one value per line without a header, or pasted values. Cost: CSV/spreadsheet dictionaries require explicit preparation before this first release.
No source files or research runtime were cleaned, merged or deleted. Existing unrelated changes remain unstaged.
