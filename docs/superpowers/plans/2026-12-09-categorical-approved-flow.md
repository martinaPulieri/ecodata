# Approved Categorical Flow Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for inline implementation and independent final review.

**Goal:** Implement the approved mockup: direct table/column menus, Controlled vocabulary from EcoPortal or No dictionary, and one Run checks action that saves and validates.

**Architecture:** Reuse selected-check background table preparation. The categorical module collects a source-bound draft; the common Run handler folds it into the same immutable revision as date/geographic/unit drafts, then submits that exact revision. An EcoPortal adapter supplies catalogue/dictionary snapshots and preserves explicit unavailability when credentials are empty.

**Tech stack:** Existing R/Shiny/SQLite, jsonlite and base R libcurl download transport. No new package dependency.

**Spec:** Approved categorical-ecoportal-dropdown-mock.html in this chat; user explicitly requested leaving the EcoPortal API key empty.

## Constraints and decisions

- Remove Load categorical columns, Save categorical column, the category preview and Vocabulary source controls from Shiny.
- Display source and column menus directly after selecting the check; source preparation remains automatic and scoped to the current source/configuration.
- Controlled vocabulary and No dictionary are the only membership menu options. No paste/upload controls in the new UI; older programmatic APIs and saved runs remain readable.
- Run checks must validate all selected drafts before creating a configuration. Unselected categorical drafts are not saved and do not block other checks.
- Preserve other categorical declarations unless explicitly replaced by the current column. Drafts never imply changes to original scientific values.
- Combine category metadata with date/geographic/unit selections in one configuration revision. Bind drafts to exact source, configuration hash and parser/schema provenance.
- Key is empty by default. Read a future key from ECOPORTAL_API_KEY only; do not save or log it. Do not fetch any API content with a blank key.
- Missing key/API/reference availability is a limitation, not a membership pass. A controlled selection without an available dictionary still runs the inventory and saves an explicit not-assessed membership reason.
- EcoPortal vocabulary snapshots accept exact preferred labels and concept URIs, retain submission/version/retrieval provenance, and reject partial/paginated truncations. No synonym or fuzzy matching.

## Tasks

1. **EcoPortal adapter and contracts** — Write failing tests for blank-key/no-network behaviour, catalogue parsing, dictionary retrieval/pagination, invalid remote responses and secret-free snapshots. Implement R/reference_ecoportal.R, an empty-key example configuration and optional controlled-vocabulary metadata on mappings/dictionaries.
2. **Draft persistence and Run integration** — Write failing tests for context-bound drafts, one revision with date/category selections, No dictionary, unavailable controlled vocabularies, and preservation of unselected declarations. Implement category_draft_metadata() and add category_draft to the common/date save paths.
3. **Approved Shiny flow** — Replace the old editor with automatic prepared menus and EcoPortal dropdown; collect drafts at Run checks. Update module/whole-workspace tests to show no separate load/save/preview actions, no writes before Run, source-switch invalidation, and no-dictionary/empty-key outcomes.
4. **Verification and demonstration** — Run focused checks, an isolated full suite and package check; independently review the feature, correct actionable defects with regression tests, then inspect an isolated Shiny demonstration and update the guide/evidence.

## Execution record

User approved both the mockup and implementation, explicitly authorizing an empty EcoPortal key. Work in the existing feature checkout and preserve unrelated active unit/configuration/navigation work. No new worktree or mixed commit/push is requested. Tests require read access to installed R libraries under AppData.

10 December: adapter, source-bound drafts, common Run integration, direct-menu
Shiny form, limitation reporting and user guide implemented. Independent review
completed; pagination completeness and column-level issue display fixed with
reproduced failing regressions. Final focused verification passed 153 assertions,
including categorical-only Run coverage in both membership modes. Tasks 1–3 are
complete; task 4 is complete with the broader-suite and browser limitations below.

Package build/check completed with no errors and one non-ASCII source warning.
Synthetic actual-worker demo completed in both modes and retrieves identical saved
records after reopening. Live demo port 8911; artifacts in output/categorical-flow.
CUA repeatedly timed out at initialization, so no visual walkthrough or screenshot
is claimed. Frozen full suite stopped after a dates-only calendar workflow error;
isolated reproduction: 24 passing assertions, 1 error. This requires review in the
separate check-selection/calendar work; do not overwrite that active shared work.
Detailed evidence: ecoplatform-r/docs/verification/2026-12-10-categorical-approved-flow.md.
