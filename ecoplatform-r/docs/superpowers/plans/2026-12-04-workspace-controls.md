# Simplified workspace controls implementation plan

**Goal:** Implement the user-approved workspace mockup of 4 December 2026.

**Architecture:** Keep the existing Shiny modules and persistence contracts. The
visible File selector lists active resources across versions; the server resolves
the owning version. Use filename-derived registration titles and a local-reviewer
fallback for action provenance. Preserve version-wide removal, confirmation and Undo.

**Tech stack:** R, Shiny, SQLite; no new dependencies.

**Approved design:** Remove top metrics, collection/operator fields, Show radios,
Source version and Refresh list. Add data contains Local files and Register only;
Registered data contains File and Remove from workspace only. Keep the existing
main tabs and visual style. The mockup is outputs/mockups/shiny-workspace-simplified.html
in the parent workspace. User approved implementation explicitly.

**Approach:** Adapt the existing module, rather than add a new UI/module or hidden
selectors. Stored versions, configurations and validation history stay intact.

## Task: workspace controls and selection

- [x] Add focused behavior tests for registration without title/operator, selection
  across versions, duplicate names, stale configuration rejection, and removal/Undo.
- [x] Run tests and observe the missing behavior.
- [x] Edit R/app_ui.R to remove the requested controls/copy and use Register.
- [x] Add R/workspace_selection.R: active file inventory, resource-to-version
  resolution and local actor fallback. Update R/mod_workspace.R and
  R/service_workspace_lifecycle.R to use server-resolved version selection.
- [x] Use the actor fallback in date/geography/clarification/validation modules;
  keep explicit actor values supported for existing internal callers/tests.
- [x] Update affected tests to select files instead of removed version controls.
- [x] Run focused tests and the existing full regression suite; inspect the diff.
- [x] Document checks and reload the existing local app for user review.

## Review focus

Duplicate filenames must remain distinguishable; stale file/configuration pairs
must not write; removing a multi-file version removes all its resources; Undo must
restore selection; repository changes must refresh choices without a Refresh button.

## Execution notes

Work in the existing clean feature checkout feat/partial-split-dates, which runs
the user's app. No additional worktree, delegation, commit or push is needed for
this small approved UI iteration. Continue directly after the approved mockup.

Subsequent publication: user authorised committing/pushing both approved UI
changes after completion. Combined full suite: 3,473 assertions passed, no failures,
errors, warnings or skips.

Completed: 90 focused assertions and 3,446 full-suite assertions passed with no
failures, errors, warnings or skips. Fresh read-only review found no actionable
issues. Browser confirmed the simplified layout and switching across registered
files. See docs/verification/2026-12-04-workspace-controls.md for evidence.
