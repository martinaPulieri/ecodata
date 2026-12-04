# Unified Validation tab implementation plan

**Goal:** Implement the approved check-selection/progress mockup, naming the former
Missing information tab Validation as explicitly requested on approval.

**Architecture:** Keep the existing guided date_run button and background worker.
Move check-family/reference inputs and run progress into the same tab, remove the
separate execution tab, and pass explicit family selections into the saved run.
Preserve all earlier uncommitted workspace-control changes.

**Approved behavior:** All checkboxes start unchecked. Run requires at least one
family. Only selected families run and require their declarations. Keep the existing
button label/location/style. Show indeterminate real-stage progress and existing
cancellation/recovery controls. Open the exact submitted run in Results once it
completes, including completion with limitations; technical failure/cancellation
remain visible in Validation. Keep the existing reference-folder setting available
when geography is selected. Never change original scientific values.

## Task: unify selection, submission and progress

- [x] Add failing workflow tests: no implicit families/no writes; linkage-only
  ignores incomplete date/geography fields; dates-only ignores geography; saved
  config transitions retain run tracking; completion navigates once to its exact
  result; cancellation and unrelated historical/dataset runs never navigate.
- [x] R/app_ui.R: one Validation tab (retain clarifications internal tab value),
  unchecked family choices below information fields, conditional references, existing
  date_run button, progress below it; remove the separate execution tab.
- [x] R/mod_date_information.R: validate explicit families before any save, collect
  and save only selected-family drafts; track run; remain in the unified tab.
- [x] R/mod_validation.R: remove automatic family defaults; reuse worker polling,
  progress/cancel/recovery; track exact submitted operation across config saves;
  open Results on completion only for the matching current file/version.
- [x] Update navigation labels/current guides and legacy tests to select families
  explicitly. Preserve stale context, double-click and saved-history assertions.
- [x] Run focused and affected regression checks, independent review, browser test
  on synthetic data, and final diff checks. Reload the user app for review.

Work in the existing feature checkout. Commit/push was subsequently authorised
by the user after implementation and review.
No new dependency, scientific rule, schema migration or external service is needed.
