# Application navigation implementation plan

**Goal:** Implement the layout approved in this chat on 2026-12-09.

**Spec:** Approved mockup: `C:/Users/tina_/.codex/visualizations/2026/12/09/01a25ac6-cb23-7b60-b30d-acc8486670b5/shiny-layout-mockup.html`.

**Architecture:** Use Bootstrap/Shiny navigation through bslib for four application pages, containing the existing workspace in Validation. Retain the workspace tab and input IDs so existing server navigation, configuration and saved data continue to work.

**Tech stack:** Existing R, Shiny, bslib and CSS; no new dependencies.

## Constraints

- Remove the introductory header; retain branding and local status in the sidebar.
- Pages: Validation, Harmonisation, Integration, Report. The latter three are placeholders.
- Rename Data and configuration to Configuration; retain Validation, Results and History within the Validation page.
- Add data and Registered data belong exclusively to Configuration, at the top, side by side on desktop and stacked on narrow screens.
- Preserve the existing uncommitted validation/results development. Execute in the active checkout; do not commit unrelated work.

## Review focus

- Nested navigation must preserve the workspace selection when switching pages.
- File inputs and output IDs must remain unique and retain their namespaces.
- Data controls must disappear on the other workspace tabs.
- Mobile navigation and reading configuration must fit without page overflow.
- Existing Results auto-navigation and registration must continue to work.

## Task: application shell and configuration layout

- [x] Add DOM regression tests for page structure, configuration-only data controls, unique IDs and unchanged workspace tabs; run and observe failures.
- [x] Update `ecoplatform-r/R/app_ui.R` with application navigation and relocated controls. Update the stale Configuration label in `R/mod_date_information.R`.
- [x] Update `ecoplatform-r/inst/www/workspace.css` with sidebar and responsive configuration grid, removing superseded header/sidebar rules.
- [x] Run layout and affected server tests. Launch an isolated local preview and inspect desktop/mobile navigation and registration.
- [x] Review the final diff and show a screenshot plus the running local preview.

## Verification

`Rscript --vanilla tools/test-application-layout.R`: 167 assertions passed; 0 failures, errors, warnings or skips. This covers application layout, registration controls, check-driven information, validation navigation and Results navigation.

Live preview at `http://127.0.0.1:8812` uses an isolated runtime (`ecodata-navigation-preview-20261209`). Browser checks: all four pages, all four workspace tabs, inner-tab selection preserved after switching pages, data controls hidden outside Configuration, synthetic CSV registration and saved revision/preview generation. At viewport width 390, the data cards stack and the document has no horizontal overflow. Restored desktop viewport and captured `shiny-layout-result.jpg` in this chat's visualization directory.

The active checkout already contains uncommitted unit/results development, so changes remain uncommitted for review together with that work.

Independent read-only review of the scoped layout changes: no findings. The review excluded pre-existing QUDT/results work.
