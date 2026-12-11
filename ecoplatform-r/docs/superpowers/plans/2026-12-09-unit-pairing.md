# Explicit Unit Pairing Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement approved explicit value/unit pairing for long and wide datasets, retaining the single measurement box, arrows, progress, source immutability and automatic QUDT Results.

**Spec:** docs/decisions/unit-column-setup-proposal.md, approved by user in chat.

**Architecture:** Pure setup planner validates positional roles and builds measurement groups/previews. A separate setup UI mounts before the existing navigator. Start applies validated pairings; Edit pairings seeds fresh setup controls from current review drafts. Existing source mappings persist setup layout as validated metadata; scientific data and QUDT execution are unchanged.

**Tech Stack:** R 4.4, Shiny, existing SQLite configuration revisions and unit mappings.

## Global Constraints

- Long: one value field, one unit-source selection, optional exact measurement-type field/groups; role columns must be distinct.
- Wide: one pairing row per selected value field, independent or shared unit columns, existing header/metadata/inline/manual/unknown sources retained.
- Show original same-row pairs before Start. A unit column never creates a measurement. Column names are hints only; allow explicit override of suggested non-value roles.
- Editing applied pairings requires confirmation again. Preserve unchanged review drafts, additional declarations, compatible saved confirmations, and unrelated saved mappings.
- New layout/type scope replaces incompatible saved scopes only for explicitly selected value fields; prior revisions remain immutable and shared untouched fields are retained.
- Continue current feature checkout with existing uncommitted changes. No commit/push requested. No changes to original dataset. No QUDT computation during setup or Save.

## Review Focus

- Duplicate headers and positional role validation; ambiguous/missing unit-column candidates.
- Same-row preview for mixed and missing units, long-table type scopes including blanks.
- Pair changes, edit/revert, stale Shiny input IDs, and confirmation invalidation.
- Reopening long-without-type, mixed sources, shared mappings, additional declarations and layout transitions.
- Integrity and version binding; QUDT receives only final reviewed source associations.

### Task 1: Setup model

**Files:** Create R/unit_pairing_setup.R, tests/testthat/test-unit-pairing.R.

**Interfaces:** `unit_pairing_defaults(table,saved)` supplies layout/positions/type defaults; `unit_pairing_plan(table,layout,values,type_position=NULL,types=NULL,pairs=list(),saved=list())` supplies positional measurement specs and original-row preview; `unit_pairing_source(table,position,kind,unit_position=NULL,saved=list())` supplies a source draft without vocabulary matching.

- [x] RED→GREEN: long scopes/counts, wide separate/shared unit columns, role collisions, missing selections, blank units, duplicate headers, original bytes unchanged.

### Task 2: Setup UI and navigator integration

**Files:** Create R/unit_pairing_ui.R; modify R/mod_unit_information.R, R/service_unit_information.R; create test-unit-pairing-shiny.R.

- [x] RED→GREEN: explicit long and wide inputs, pairing preview, one review item per measurement, arrows/100% progress, Save/reopen, edit/revert invalidation and stale input protection.
- [x] Persist layout as mapping metadata; validate it on Save. Preserve legacy mappings, shared subsets and scope transitions without retaining contradictory superseded mappings.

### Task 3: Verification and handoff

- [x] Focused source/pairing/QUDT/Results tests, fresh read-only review and required fixes with regression coverage.
- [x] Full project suite on frozen code; installed-package smoke; package checks; updated user guide; refreshed app address and HTTP check. Attempt visual verification and report any tooling limitation.

## Execution record

Prior baseline: all 100 files verified with affected reruns, 4,559 passing assertions. Current branch feat/unit-source-mapping contains approved work; unrelated changes left untouched. Implementation proceeds inline under user's explicit approval. Track task outcomes here.

Focused source/pairing/QUDT/Results run: 348 assertions passed, no failures, errors, warnings or skips (`tmp/pairing-focused-final.log`). Fresh read-only review identified seven state/role issues; regression tests now cover type-column identity, invalid edit/revert, final-only supersessions, review/shared role collisions, archive input namespaces, coherent saved-layout cohorts and explicit empty-selection state. Additional coverage verifies scoped preview rows, registered metadata and original missing-unit text. Each correction followed an observed failing regression. Rendered Shiny controls also caught and verified correction of an unexported JS helper.

Full suite runs on immutable `tmp/unit-pairing-final-snapshot`, with an inventory of 105 test files and four isolated workers. Installed-package smoke passed both long and wide setup, preview, navigation/100%, Save/reopen, automatic QUDT and byte/qualifier preservation (`tmp/unit-pairing-installed-smoke-final.log`). Initial smoke attempts were corrected for test sequencing and the unchanged workspace revision after saving unit metadata. Package build/check completed with the existing non-ASCII portability warning in other R files; no pairing source file is listed. Updated app on port 18904 returned HTTP 200; final reproducible test instance uses frozen source on port 18905 because unrelated app/results/category files changed concurrently. Live unit/QUDT code, catalogue and tests match the frozen snapshot. CUA and desktop helper calls timed out, so live visual verification remains unavailable.

Initial full-suite result: 4,735 passed, zero failed assertions, three errors, zero warnings/skips. All three errors were in the concurrently introduced category tests: the first snapshot predated category support in the validation-family selectors. Unit/pairing/QUDT tests passed. A second immutable copy, `tmp/unit-pairing-integration-snapshot`, includes the completed shared integration; affected category, unit/QUDT, Results, date and Shiny tests are rerun there with per-test evidence and a combined summary. No category implementation was changed by this task.

The latest installed-package smoke passed both long and wide review/100%/Save/reopen/QUDT/source-integrity checks (`tmp/unit-pairing-integration-installed-smoke.log`). Final test instance is http://127.0.0.1:18906/ from the second frozen snapshot, HTTP 200. Earlier instance addresses above are intermediate verification evidence.

Final verification: 4,796 passing assertions across all 107 test files represented in the integration snapshot, zero failures/errors/warnings/skips. Evidence combines the full 105-file run with 27 affected-file reruns (854 assertions) and the additional configuration-layout file (11 assertions); the two added files were introduced by concurrent shared work. Initial report aggregation assumed 105 files and was corrected to compare the actual file inventory. No tests were removed. Final per-test records and inventory are in `tmp/unit-pairing-regression-2026-12-09/final-results.rds`, `final-test-file-inventory.txt` and `final-summary.txt`. The unit implementation/catalogue/tests match the frozen integration snapshot. Both installed-package layout smoke cases passed. `git diff --check` passed. No commit or push was requested or performed.
