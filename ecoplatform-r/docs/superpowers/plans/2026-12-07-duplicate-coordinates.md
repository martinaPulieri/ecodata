# Duplicate Coordinates Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for inline execution.

**Goal:** Add locality-plus-coordinate matching with flagged locality fallback.
**Architecture:** Extend scientific roles and use spatially compatible candidate
groups; preserve exact and copied-content families and older rule snapshots.
**Tech Stack:** R 4.4, Shiny, testthat, SQLite; existing isolated feature checkout.
**Spec:** ../specs/2026-12-07-duplicate-coordinates-design.md

## Global Constraints

Preserve all uncommitted changes and operational history. No commit/push.
Keep exact text, explicit confirmation and source integrity protections.

## Review Focus

- Missing coordinate rows must not bridge two contradictory known tuples.
- Half pairs, declared missing markers, zero and datum differences need tests.
- Overlapping candidate groups must retain union counts and whole-group budgets.
- Old snapshots and confirmations must remain readable without new defaults.
- Large fallback expansion must stop explicitly instead of exhausting memory.

### Task 1: Matching and saved evidence

- [x] Write and run failing tests in test-scientific-duplicate-coordinates.R.
- [x] Add latitude/longitude/datum roles with pair and role-reuse guards.
- [x] Partition precise and fallback candidate groups, bounded and cancellable.
- [x] Persist spatial_precision and reasons; freeze catalogue 1.3, retaining old
  snapshot policies and current explicit conflict confirmation.
- [x] Verify matches/conflicts, missingness, bounds, budgets and source hashes.

### Task 2: Guided controls and result display

- [x] Add optional coordinate selectors and exact approval-signature binding.
- [x] Render precise/locality-only evidence and summary counts in duplicate views.
- [x] Test saved fields, fallback display, Shiny submission and edited approval.
- [x] Update help, run complete suite and installed-worker verification.
- [x] Independent read-only review; refresh idle app and verify actual results.

## Execution ledger

User explicitly requested implementation after choosing the fallback policy.
Ruling: retain exact text and optional datum comparison; no inferred CRS or
tolerance. Keep different known coordinate tuples in separate candidate groups.
Task 1 engine and Task 2 controls: initial 358 focused assertions passed.
Review identified missing selected datum discarding known coordinate constraints.
Ruling: latitude/longitude define coordinate availability; unknown datum retains
those constraints with a separate uncertain-reference precision. Regression
first failed in five assertions; corrected with pair-first datum partitioning.
Quota boundary correction: internal singletons are not charged as emitted
candidate members. Final 72 coordinate assertions pass; installed worker confirms
precise and less-precise saved groups. Browser verification finds five Groundwater
coordinate groups and preserves its original hash. Complete source suite running.
Task 1: complete. Task 2: complete. Final complete suite: 4,113 passed, zero
failures/errors/warnings/skips. Final installed worker passed; package check
retains the unchanged baseline portability warning. Final diff check passed.
