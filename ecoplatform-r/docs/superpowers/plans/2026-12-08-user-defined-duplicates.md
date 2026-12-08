# User-defined Duplicate Comparisons Implementation Plan

**Goal:** Implement the user-approved strategy and mockup in the existing app.
**Spec:** Approved proposal in this chat: independent named checks using one or
multiple columns or the entire row; literal matching, explicit blank policies,
optional displayed IDs, replica omission notices, no scientific prerequisites,
no implicit entire-row/scientific checks. Preserve historical results.
**Architecture:** Reuse the exact partition engine and persistent duplicates
family. Version new configuration/evidence and dispatch by frozen metadata.
**Tech stack:** Existing R/Shiny/callr/SQLite; no dependencies.

## Constraints and decisions

- Existing feature checkout contains approved uncommitted changes. Preserve them.
- No commit, push or merge; show results and stop for feedback.
- Entire row includes every source column, including IDs. Selected columns are
  compared conjunctively; checks run independently, within each source table.
- Default literal blanks are disclosed. All-blank selected tuples are separately
  counted as missing comparison data, never duplicate groups. Optional skip-any
  blank policy. Literal NA is a value; no normalization or spatial fallback.
- Optional ID display is evidence only, never automatic exclusion.
- Empty rule lists cannot run. Duplicate names/IDs and invalid/stale positions
  fail before saving. Save only when selected Duplicate check is submitted.
- Retain legacy execution/readers for historical/API runs; the new workspace
  flow submits only the duplicates family with explicit user comparisons.

## Tasks

1. [x] Core/configuration: RED tests for single/composite/entire groups, blanks,
   positions, independent checks; implement normalized definitions and engine.
2. [x] Frozen execution/evidence: RED tests for multiple comparisons, limits,
   original rows/IDs, cancellation, stale schemas and unique-row union; implement
   versioned rules, worker dispatch and summary/detail rendering.
3. [x] Existing UI integration: RED tests for draft collection, add/remove,
   clear/select-all/ranges, no scientific prerequisites, selected-only submission
   and mixed selected checks; replace mounted settings, preserve historical UI.
4. [x] Verification: affected and full tests, installed worker, real Venezia and
   separate synthetic acceptance, browser checks, independent review, user guide.

## Review focus

Rapid bulk selection followed by Run must not save stale browser input. File or
parser changes must not revive stale selections. Group membership must stay
within a table; unique counts must not sum overlaps. All-blank rows and empty
tables need explicit coverage. Output caps must retain whole groups and disclose
omissions. Existing scientific snapshots must remain interpretable.

## Execution ledger

Base: 053468a7234b4e139791d84f1dbddce289172dd2; baseline full suite 4301 green.
User explicitly approved implementation; execute inline without another approval.
Pre-flight: configuration -> worker -> persistence/UI share positional column
definitions; new receipt and finding contracts distinguish them from legacy.

Tasks 1-3 implemented. Core RED: missing new functions; integration RED: legacy
single comparison result; UI RED: no user collector. Initial 39 tests green.
Independent review found bulk/Run observer ordering, lost noncurrent table drafts,
stale parser-bound positions, and cleared display IDs falling back to saved IDs.
Each was reproduced by failing tests before correction. Config saves also retain
other explicitly configured tables outside the replacement scope. Affected suite
then passed 231 assertions. Browser exercised editor shell redraw; a failing
table-switch test pinned stable shell markup before isolating that dependency.
No commits were made; preserve the workspace until user review.

Ruling: legacy scientific UI tests explicitly inject the retained legacy editor
into workspace_server; new tests cover the default editor. This preserves the
historical interface while changing the current app workflow. The direct legacy
execution path is intentionally unchanged.
Ruling: optional displayed IDs are per comparison and do not exclude any values.
Ruling: a comparison table that has been visited keeps its visible default/checks
when switching tables. Genuinely unvisited tables without saved rules do not gain
implicit checks. Removing a table's last comparison omits that table; no remaining
comparisons anywhere blocks Run.
Verification complete. Final feature suite: 65 assertions passed. Complete source
run: 4350 passes and two legacy fixture errors; corrected both fixtures and reran
their full files (118 passes, including 16 previously blocked assertions), giving
4366 passing assertions across the regression verification. No application changes
after the complete run. Installed package/worker, real-file/synthetic acceptance
and browser Results verified; see docs/verification/2026-12-08-user-defined-duplicates.md.
Package check retains one existing non-ASCII portability warning, no new issue.
Stopped for user review without committing, pushing, merging or starting another
feature. Existing app remains running on port 8801 with the completed result.

The user subsequently authorized commit, push and merge to GitHub main. Fresh
pre-publication full suite: 4366 passed, zero failures/errors/warnings/skips.
