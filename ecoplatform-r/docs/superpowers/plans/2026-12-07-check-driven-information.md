# Check-driven Information Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for inline execution.

**Goal:** Make Next navigate only; prepare missing information for selected checks.
**Architecture:** Scope prerequisite/date preparation, cache capabilities per
context, and bind asynchronous work and Run to the current selection.
**Tech stack:** Existing R/Shiny/callr/SQLite checkout, no dependencies.
**Spec:** ../specs/2026-12-07-check-driven-information-design.md

## Global constraints

Keep exact file/configuration and source integrity guards. Preserve previous
uncommitted features. No commit/push; show results before further work.

## Review focus

- Next must not launch work, including with previously selected checks.
- Duplicate/geography/structure selection must not invoke date inference.
- Deselection, rapid selection changes, file/config changes and queued runs must
  not resurrect stale prompts or commit unselected drafts.
- Adding unrelated checks must preserve existing manual date format selections.
- Archive parser/relationship clarification must remain usable and scoped.

### Task 1: Scoped preparation and navigation

- [x] Add failing service/UI tests for navigation, selection and scoped inference.
- [x] Extend prerequisite/preparation functions with compatible optional scopes.
- [x] Scope plain ZIP relationship work and clarification review/approval.
- [x] Separate Next from worker launching; cache/enrich selected capabilities,
  cancel stale work, and guard Run before writes.

### Task 2: Visible sections and verification

- [x] Move checks first; show date, geography, linkage/reading and duplicate
  information only when relevant. Structure shows a ready explanation.
- [x] Update existing tests to select checks before expecting preparation.
- [x] Test races, draft preservation, selected-only writes and retry handling.
- [x] Run full suite, installed-worker and browser checks; independent review.
- [x] Record results and stop for user feedback without advancing scope.

## Ledger

User approved the interactive mock-up and explicitly requested implementation.
Use existing isolated feature checkout. Reading tables is common preparation;
date inference and relationship assessment are separate selected capabilities.

Verification: 4,182 full-suite assertions passed; the final startup idle guard
and affected flows passed 275 focused assertions. Installed workers and actual
browser flow verified; existing package non-ASCII warning remains. Results:
docs/verification/2026-12-07-check-driven-information.md. No commit/push.
