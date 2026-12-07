# Unified Duplicate check: verification

Scope: one Duplicate check selection expands to compatible exact/copied-content
and scientific families. New exact catalogue 1.1 adds DUP-05, preserving 1.0.
Scientific catalogue 1.2 requires explicit observation-unit confirmation before
differing measurements are reported as conflicts, preserving 1.0/1.1 snapshots.
No source records or existing operational configurations were changed.

- Regression tests first failed for the missing copied-content engine, combined
  UI selection, record-only declarations, ID-role guard and conflict gating.
- All 55 new assertions pass. Coverage includes literal blanks/NA text, changed
  IDs, exact-only groups, all-ID rejection, cancellation, preserved member IDs,
  unique union counts, overlap, whole-group shared budget, older catalogue,
  stale parser approval, combined SQL filters and Shiny submission/escaping.
- Independent read-only review found two settings-panel defects: restoring saved
  IDs after clearing them, and hidden conflict approval blocking record-only
  mode. Both were corrected and have regression coverage. ID columns are
  prioritized in copied-content previews; full member evidence remains saved.
- Isolated supplied-file verification assessed 317 rows: 2 exact groups,
  3 changed-ID copied-content groups, 10 unique rows across those categories,
  5 scientific matching groups, no conflict findings without a confirmed unit.
  The 49 broad shared-context groups with differing measurements are disclosed
  as unassessed for conflicts. Source SHA256 is unchanged; the app's saved
  mapping and history were not edited. Local evidence: tmp/unified-groundwater.log.
- Package build/check and actual installed background worker passed. The smoke
  assessed four synthetic rows and persisted one exact group plus one copied
  group with 4 unique members, preserving sources and combined query filters.
  R CMD check used --no-tests because the complete source suite runs separately.
  Status remains 1 WARNING for the same seven baseline non-ASCII R files; all
  syntax, code, documentation, installation and namespace checks passed.
  Local logs: tmp/unified-package-smoke.log and tmp/unified-package-evidence/.
- Refreshed the idle app on port 8799 after verifying no pending operations,
  retaining its existing runtime. Browser inspection confirms a single Duplicate
  check checkbox and the explanation of exact, changed-ID and optional scientific
  comparisons. No user mapping was silently approved.
- Complete source suite: 4,040 passing assertions, one obsolete exact-summary
  heading assertion, no errors/warnings/skips. That assertion was updated to the
  intentional combined heading; all 9 assertions in its targeted Shiny suite
  then passed with no errors/warnings/skips. No production code changed for this
  correction. The complete suite was not redundantly rerun after the test-label
  update. Logs: tmp/unified-duplicates-full-suite.log and
  tmp/unified-label-regression.log. All 55 new assertions also passed in the full
  run. Independent follow-up review verified both UI fixes without further issues.
- Final git diff --check passed. Changes remain uncommitted on the existing
  feature branch; no later feature step, commit, push or publication occurred.

Reproduce: tools/test-step1.R; tests/testthat/test-unified-duplicate-check.R;
local helpers tmp/unified-groundwater.R and tmp/unified-package-smoke.R.
