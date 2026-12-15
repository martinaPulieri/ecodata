# Unit Group Overview Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the public pairing navigator with the approved group overview and save reviewed associations through Run checks before automatic QUDT validation.

**Architecture:** Add a source-bound overview proposal/model and a compact Shiny module. Reuse the existing unit mapping contract, integrity checks and QUDT results. Merge unit drafts into the configuration save already owned by Run checks, including date/geographic/duplicate drafts, so validation freezes the saved revision.

**Tech Stack:** R, Shiny, existing repository/configuration services, offline QUDT catalogue.

**Spec:** User-approved `group-unit-overview.html` mockup in the chat visualization directory and the user's implementation approval in this chat.

## Global Constraints

- Group overview only; no individual navigator, progress bar, separate confirmation or Save unit information button in the public unit UI.
- Header measurements: original header, original detected unit, editable association. Preserve original expressions and supporting references.
- Shared-column measurements: detect the unit source and all original row-specific expressions. Never select a dominant expression as a constant for all rows.
- Run checks validates and saves the displayed associations, then runs QUDT with that configuration. Original files, cells and headers remain unchanged.
- Preserve existing associations, additional declarations, scopes and other configuration sections unless explicitly edited/excluded. Archive/table/context identities must remain positional and source-bound.
- Continue in the already authorized feature checkout; no commit/push requested. Keep concurrent unrelated work intact.

## Review Focus

- Multiple possible unit columns/header sources require a choice; numeric station IDs/coordinates/dates/categories are not automatically measurements.
- An invalid association or stale source must block configuration saving and submission, including mixed checks.
- Table/context switching must preserve same-context drafts and reject cached inputs from a previous context.
- Shared declarations, scoped rows/type groups and custom annotations survive reopening and unrelated edits.
- The 227-field example must be supported with both unit expressions; source-row QUDT budgets must not multiply identical column evidence by 227.

### Task 1: Proposal model and metadata merging

**Files:** Create R/unit_overview.R and tests/testthat/test-unit-overview.R; refactor R/service_unit_information.R validation into a reusable metadata helper without changing its exported save behavior.

**Interfaces:** `unit_overview_plan(table,config)` returns positional rows/default sources, unit-column candidates and original expression counts. `unit_overview_mappings(table,plan,positions,edits,actor_id)` builds confirmed source mappings, preserving unchanged saved scopes/additional declarations. `unit_overview_draft_metadata(repo,cfg,draft,actor_id)` validates and merges reviewed table mappings into metadata without saving.

- [x] RED→GREEN: nine probe measurements, final depth unit, 227 taxon fields/two row-specific units, role exclusions, competing candidates, duplicate headers, saved scopes and invalid source blocking.

### Task 2: Group UI and Run checks

**Files:** Create R/mod_unit_overview.R and tests/testthat/test-unit-overview-shiny.R; modify R/app_ui.R, R/mod_workspace.R, R/mod_date_information.R and R/service_date_information.R; scoped CSS.

**Interfaces:** Overview exposes `ready()`, `preparation()` and `collect()` through workspace state. Selected-check preparation consumes unsaved unit readiness. Run checks collects drafts before writes and passes them into the single configuration save, then submits validation with that saved ID.

- [x] RED→GREEN: inline association editor, no legacy unit controls, units-only readiness, combined save/run, mixed date save, invalid/stale drafts prevent writes, archive/table draft preservation and original bytes unchanged.

### Task 3: Shared-source QUDT and verification

**Files:** Modify R/validation_units.R and its regression tests; update user guide and verification record.

- [x] RED→GREEN: shared unit-column source budget counts resolved source rows while coverage still counts all measurement-row associations; all fields retain findings and row evidence. Existing explicit quota tests remain valid.
- [x] Focused and full project tests on frozen source, installed package smoke for both examples and QUDT, fresh read-only review, diff check, refreshed test app and HTTP verification.

## Execution ledger

Pre-flight: Task 1 mappings use the current contract; Task 2 consumes those mappings as a draft before any save; Task 3 assesses the resulting saved mappings. The date workflow owns the only public Run checks action, so this task extends its metadata save rather than adding a second competing submit handler.

Ruling: Native execution continues under the user's explicit implementation approval; no additional plan approval is needed. The legacy unit module remains available internally for existing persisted-contract regression coverage but is replaced in the public app composition. No new worktree is created because the approved feature and all its uncommitted dependencies are already in this checkout.

Resume record, 2026-12-10: Initial RED captured missing model/module and shared-source budget failure. Initial implementation passed atomic date+unit save, stale input namespaces and basic Run checks; a saved incomplete column source exposed a rendering error and was corrected with a regression. Concurrent navigation work integrated Units into the Configuration check selector and supplies prepared tables to the overview; preserve those interfaces and test the current composition. Earlier mixed live-source test failures are not accepted as verification because other chats changed fingerprinted application files while the workers ran. Subsequent verification uses frozen package copies.

Fresh read-only review identified shared saved mappings being split/reidentified on every run, loss of incompatible saved evidence, linked-source rebinding risk, and identifier/type role inference. Failing regressions in unit-overview-review-red-fixed.log reproduced mapping IDs/scope grouping, outdated mappings and role proposals. Corrections preserve original mappings/bindings when unchanged, split only edited/excluded fields, require explicit review/reset of outdated associations, use normalized context aliases and saved type roles, and group identical external-source QUDT evidence without duplicating source rows. Inline unit expressions remain field-specific. No QUDT matching is used in proposals or metadata saving.

Frozen focused run: 386 assertions passed, no failures/errors/warnings/skips (`tmp/unit-overview-focus-frozen.log`). Original example smoke passed probe (9 fields, 810 associations) and benthos (227 fields, 106,236 associations): single Run checks configuration save, full QUDT coverage, reopening with stable shared mapping identity and unchanged original file hashes (`tmp/unit-overview-examples-final.log`). Probe reading settings were confirmed from BOM as UTF-16LE/tab; benthos is UTF-8/comma. No source file was rewritten.

Final reviewer confirmed only one Important remaining issue: shared/per-field view changes could discard raw source editor inputs. `tmp/unit-overview-mode-red.log` reproduced three lost-source expectations. Source drafts are now cached before group selection changes and editor namespaces rotate on mode changes. The shared source summary is a separate reactive output so it follows the actual source without rebuilding the editor on keystrokes. Reviewer also traced linked bindings, scoped/custom declarations, empty selections and the integrated Configuration/Next flow with no additional Important/Critical findings.

Post-review overview run: 68 assertions passed, no failures/errors/warnings/skips (`tmp/unit-overview-mode-green.log`). Final verification source is `tmp/unit-overview-final-snapshot`, with 115 test files in four isolated workers and evidence under `tmp/unit-overview-regression-2026-12-10`. Installed-package original-example smoke passed both datasets, including full QUDT coverage and stable IDs on reopen (`tmp/unit-overview-installed-examples.log`). Build/package check completed with one pre-existing non-ASCII portability warning, no new overview R files listed; all syntax/namespace/code checks were OK (`tmp/unit-overview-package-check/package-check.txt`). Live visual verification could not run because CUA timed out. HTTP availability check returned 200 for http://127.0.0.1:18920/; this instance uses the frozen source and a separate local workspace preloaded with both original examples and their correct reading settings. Full-suite calendar/geography failures are being inspected and must be named in the final report if unresolved.

Final verification result: 5,050 passing assertions across all 115 test files, zero failures/errors/warnings/skips. The initial full run found 10 failed assertions and 7 errors, all in seven older calendar/date/geography UI tests whose interaction order predated Configuration check selection before Next. The shared checkout already contained corrected drivers for test-calendar-shiny.R, test-date-workflow.R, test-datum-registration.R, test-datum-safety.R, test-geography-execution.R, test-geography-workflow.R and test-partial-split-dates.R. Rerunning those seven with the frozen production code yielded 335 passing assertions, without changing production date/geography rules or weakening assertions. Combined per-test records and file inventory are in `tmp/unit-overview-regression-2026-12-10/final-results.rds`, `test-file-inventory.txt` and `final-summary.txt`. No unresolved regression-suite failures remain. No commit/push requested or performed.

Browser lifecycle correction, 2026-12-10: Real Chrome reproduced the grey panel on the old source (opacity 0.3; tmp/unit-loop-browser-red.log). The measurement selector now renders beside the association output inside the same static group box. Its initial selection is isolated, so group changes cannot recreate the selector. Normal Shiny input priority suppresses duplicate initialization values. A new server regression verifies this boundary and retained edits.

Verification of tmp/unit-loop-fixed-snapshot: 424 targeted unit, automatic-QUDT and Results assertions passed with zero failures/errors/warnings/skips (tmp/unit-loop-regression.log). Real Chrome passed for nine probe fields and 227 shared benthos fields: opacity 1, editors enabled, text edits retained, shared summary updated and the same selector DOM node retained when measurements are removed/re-added (tmp/unit-loop-browser-green.log and screenshots). The driver waits for updated rows and continuous settled output. Both original-example smoke checks passed: one Run checks save, full QUDT coverage, saved mapping identity and unchanged original hashes (tmp/unit-loop-examples.log). The app was restarted from the fixed snapshot at http://127.0.0.1:18920/ with the existing runtime and current workspace preserved. HTTP 200 and a real Shiny browser connection with no JavaScript errors were confirmed (tmp/unit-loop-restarted-app.log). Temporary browser harnesses used separate repositories. No original dataset was rewritten.

Supporting-note removal, 2026-12-10: At the user's request, removed Reference / supporting evidence from both the public overview editor and the legacy unit editor. Manual, metadata and dimensionless sources no longer require a reference for confirmation or completeness; valid expressions and linked metadata locations are still required where applicable. Existing stored references remain compatible and preserved. New regressions first failed on the old requirement/UI, then passed for saving/resolving declarations without notes, automatic QUDT assessment and retention of an existing note.

Verification used tmp/unit-no-reference-snapshot (previously tested source plus the three changed unit R files and relevant tests). The targeted run produced 436 passes and one incorrect test expectation: the updated dimensionless fixture contains one row, while its new assertion expected two. Correcting that assertion and rerunning all 60 unit-information assertions passed; combined targeted coverage is 437 passing assertions, no unresolved failures/errors/warnings/skips (tmp/unit-no-reference-regression.log and tmp/unit-no-reference-information-rerun.log). Real Chrome verified absent reference controls, active editors, stable group changes and unchanged original hashes for both example layouts (tmp/unit-no-reference-browser.log). The app was restarted from this snapshot at http://127.0.0.1:18920/ with its existing runtime. HTTP 200 and a real Shiny connection without JavaScript errors were confirmed (tmp/unit-no-reference-restarted-app.log). Temporary browser harness stopped; the main app remains running. No original dataset was changed.
