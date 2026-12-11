# Results Three-Column Table Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for this approved change. Execute in the current session.

**Goal:** Keep the check navigator and replace the primary record cards with the approved three-column error table.

**Architecture:** Add a read-only SQL issue browser combining saved findings and adverse calendar/date classifications. Page in SQL, before rendering. Keep original saved queries and full record tables in expandable sections; include full saved evidence in every primary issue row. Preserve unit/QUDT results added by concurrent work.

**Tech Stack:** R, Shiny, SQLite, existing local CSS and testthat.

**Spec:** Approved thread-scoped `results-error-table.html`, user approval: checks sidebar; Error name, Value with error, Explanation; only rows-per-page and page controls above the table; all existing error details accessible.

## Global Constraints

- No changes to scientific validation, stored results or original values.
- Preserve existing full records, calendar policy, coverage and provenance, including historical runs.
- No severity/classification dropdown in the primary table.
- Keep unrelated uncommitted changes intact. Use a stable verification copy if concurrent work changes source hashes.

## Review Focus

- Combined findings and calendar issues must not silently omit a family or duplicate the same date classification unnecessarily.
- SQL pagination must include all issues and clamp stale pages after selection changes.
- Escape arbitrary source text; preserve complete raw evidence and allowed QUDT links.
- Missing/unevaluated results must remain distinct from a pass.
- Narrow widths must contain table scrolling without overflowing the page.

### Task 1: Saved issue query and three-column renderer

Files: new `R/repository_results_issues.R`, new `R/ui_results_issues.R`, new `tests/testthat/test-results-error-table.R`.

- [x] Write and run failing tests for combined issue coverage, issue-only selections, pagination and escaped three-column rendering with complete evidence.
- [x] Implement the read-only union query and evidence-preserving renderer.
- [x] Run focused tests, including units and legacy result views.

### Task 2: Integrate, inspect and deliver

Files: `R/app_ui.R`, `R/mod_validation_results.R`, `R/ui_results_navigator.R`, `R/mod_calendar_saved.R`, `inst/www/workspace.css`, user guide and verification note.

- [x] Add All checks to the sidebar, default to the combined table, and keep only two primary pagination controls.
- [x] Preserve old full tables/classifications in expanded-detail views and keep all evidence accessible.
- [x] Run the complete project suite in a stable copy and independent review.
- [x] Inspect the actual app, pagination, sidebar, evidence and narrow layout; save a screenshot and leave the preview available.

## Execution record

- User explicitly approved implementation. No additional approval round is needed.
- Work in the existing dirty feature checkout, preserving concurrent QUDT changes; do not merge, push or commit unrelated work.
- Independent review identified partial matching of mapping_id and an incorrect linkage source-label fallback. Reproduced both with real saved records, added regressions and fixed both. Re-review found no new actionable issue.
- Stable verification copy: workspace `tmp/results-table-verification/ecoplatform-r`. Full project test run: workspace `tmp/results-table-regression-2026-12-09` (103 files). Preview: `http://127.0.0.1:38920`, disposable synthetic source data.
- Complete suite passed: 103 files, 4,635 assertions, zero failures/errors/warnings/skips.
- Final presentation wording maps geographic reason codes to readable explanations while retaining original codes in raw evidence. This final renderer was verified separately in stable `tmp/results-table-preview/ecoplatform-r`: 37 focused assertions passed, zero failures/errors/warnings/skips.
- Final preview: `http://127.0.0.1:38921`, showing the same saved synthetic run through the final renderer. Screenshot: workspace `output/results-three-column-table-implemented.jpg`.
- Browser verified three headers, two primary controls, seven combined example issues, page size 5 and page 2, check-selection reset to page 1, complete evidence expansion and 390px table containment (375px document, 540px contained table). Default viewport restored.
- Leave changes uncommitted in the active checkout. No merge or push was requested.
