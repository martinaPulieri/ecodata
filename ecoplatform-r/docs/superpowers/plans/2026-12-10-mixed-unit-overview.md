# Mixed Unit Overview Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for inline execution. Checkboxes track completion.

**Goal:** Implement the approved mixed-unit overview with independent associations and unchanged Run checks/QUDT behavior.

**Spec:** User-approved interactive mixed-unit-overview.html in the chat visualization directory and implementation approval in this chat. For the 2,082-row abundance/biomass example, show five measurements; suggest duration→eventDurationUnit and quantity→organismQuantityType; leave abundanceFlux, biomass and biomassFlux unknown. No supporting-note field, progress bar or standalone save.

**Architecture:** Extend syntactic column discovery with explicit name relationships. The overview proposal uses matching columns for their own fields, generic unit columns only as generic fallbacks, and numeric samples excluding common missing markers for role proposals. Reuse existing source contracts, persisted drafts and atomic Run checks saving. Add independent reactive source summaries alongside existing editors, without making editors depend on their own input values.

**Constraints:** No dataset rewriting or conversions; QUDT runs on Run checks; unknown units stay unassessed. Preserve saved associations/scopes and source integrity. Retain the single shared editor for genuinely shared generic-column datasets. Continue in the authorized dirty feature checkout; no commit/push or unrelated edits.

## Tasks

- [x] 1. RED→GREEN detection: named pairs, unrelated fields unknown, numeric NA mixtures, ambiguous names/header conflicts, generic shared-column compatibility. Files: R/unit_source_discovery.R, R/unit_overview.R, tests/testthat/test-unit-mixed-overview.R.
- [x] 2. RED→GREEN UI/save: per-measurement sources and summaries, independent edits and drafts, unchanged Run checks saving/QUDT. Files: R/mod_unit_overview.R and mixed overview Shiny tests.
- [x] 3. Verify: targeted unit/QUDT suite, actual mixed-file smoke and original hashes, real browser editing/stability for all three examples, fresh read-only review, update user guide and restart the test app using frozen verified source and existing runtime.

## Review focus

Duplicate related unit columns remain ambiguous; unrelated targeted units must not become global fallbacks. NA filtering changes inference only. Missing-only or identifier fields must not become confident measurements. Saved sources win over new suggestions. Source summaries must not recreate editable controls. Shared wide datasets and mixed edits must preserve mapping identity/scopes.

## Ledger

Pre-flight: Task 1 produces proposed rows and per-field sources for Task 2; mapping/save contracts remain unchanged. Task 3 exercises the resulting saved revision through QUDT, independent of proposal logic.

Ruling: Keep the already authorized checkout and freeze verification copies, preserving concurrent work. No separate worktree or commit is needed for this continuation.


Detection/UI cycle: Initial regression reproduced incorrect global quantity-unit mapping, omitted NA-containing fields and missing mixed summaries. Named syntactic pairs and independent reactive summaries now pass 27 model/UI assertions. Run checks regression then reproduced unknown units being counted as missing; unknown mappings now retain explicit unassessed coverage before vocabulary comparison. The first complete frozen unit/QUDT/Results run passed 472 assertions.

Fresh read-only review found three Important issues. Regressions reproduced numeric camel-case identifiers and missing-only header fields selected as measurements; descriptor-specific or saved custom unit columns spreading to unrelated values; and saved measurements being hidden or creating inferred role conflicts. Fixes exclude explicit ID header patterns, require populated unsaved fields, limit inferred global fallback to generic headers or declared measurementUnit, preserve saved value roles, and require a matching measurement before inferring a named unit column. All 10 review assertions passed; frozen final source is tmp/unit-mixed-final-snapshot. Existing saved associations are not replaced by proposals.

Ruling: Literal NA unit expressions remain literal QUDT input, while explicitly unknown sources remain unassessed. Missing-marker filtering changes role proposals only; no source values are recoded.

Original mixed-file smoke on final source passed 2,082 rows / 23 columns / five measurements: one Run checks configuration save, automatic QUDT with 4,160 listed, four unmatched literal NA entries and 6,246 unassessed unknown associations; original hash unchanged (tmp/unit-mixed-final-examples.log). Real Chrome passed independent source editors, live summaries without editor replacement, group-change draft retention, opacity 1 and unchanged original hash (tmp/unit-mixed-final-browser.log). Probe and benthos browser regressions also passed (9 and 227 measurements), with unchanged original hashes (tmp/unit-mixed-final-legacy-browser.log). Browser startup timeouts were investigated with preparation timing; waiting for completed preparation resolved the driver timeout without changing product rendering.

Final: minor (deferred): Per-measurement summaries enumerate all distinct source expressions and currently count each against its column. Very high-cardinality unit columns can be slow; this was not observed for the three example datasets. The existing shared summary has the same counting approach.


Final verification: all 482 targeted unit, automatic-QUDT and Results assertions passed with zero failures/errors/warnings/skips on the final frozen source (tmp/unit-mixed-final-regression.log). Changed production files were hash-compared against the live checkout and match the restarted snapshot. Main app restarted on http://127.0.0.1:18920/ with the existing runtime/workspace preserved; HTTP 200 and a real Shiny connection without JavaScript errors were confirmed (tmp/unit-mixed-main-app-browser.log). Temporary regression harness stopped. No commit/push performed.

UI integration follow-up, 2026-12-10: The active verified baseline is now tmp/unit-layout-combined-snapshot, combining this plan's five unit implementation files with the shared project's latest app_ui.R, mod_calendar_saved.R and workspace.css. All eight files match the shared project by hash. Results issue, saved-record and calendar controls are below their tables. Fresh combined verification: 103 unit assertions plus 92 Results/calendar assertions, all passing; full browser mixed-unit review/Run checks and independent footer pagination passed; original hashes unchanged. The main app remains http://127.0.0.1:18920/ with its existing runtime. See docs/verification/2026-12-10-unit-layout-combined.md. Use this combined baseline for subsequent app refreshes so approved UI changes are retained.
