# Unit checks and Results footer integration

Combined verified mixed-unit source from `tmp/unit-mixed-final-snapshot` with the current shared project's `R/app_ui.R`, `R/mod_calendar_saved.R` and `inst/www/workspace.css`. The combined source is `tmp/unit-layout-combined-snapshot`. Hash comparisons confirm that all five unit implementation files remain unchanged and that all three layout files match the shared project. No validation/conversion rules or original datasets were edited for this integration.

Fresh checks on the combined source:

- 103 unit workflow assertions passed: mixed associations, review edge cases, overview editors/stability and automatic QUDT submission.
- 92 existing Results error-table, Results navigator and calendar Shiny assertions passed.
- Both runs had zero failures, errors, warnings or skips. Logs: `tmp/unit-layout-units-tests.log` and `tmp/unit-layout-pagination-tests.log`.

Real Chrome exercised the complete app in an isolated runtime: registered the original mixed CSV with semicolon/dot reading, reviewed five separate associations, edited only biomass to mg and submitted Run checks. The saved QUDT run completed with limitations for the genuinely unavailable units and literal NA expression. The final browser pass reused that completed saved run, then verified footer positions against the rendered table elements, not the Shiny output wrapper. Issue, regular saved-record and saved-calendar controls were all below their tables. Issue page 2 remained independent when saved-record page size changed to 50. Calendar page 2 showed the remaining seven records of the synthetic 32-row fixture while issue pagination reset independently to page 1. The driver waits for the page-size reset to complete before changing the page, matching the actual interaction order. No product code was changed to accommodate test timing.

Evidence: `tmp/unit-layout-browser-footer-check.log`, `tmp/unit-layout-mixed-overview.png`, `tmp/unit-layout-qudt-results.png`, `tmp/unit-layout-calendar-footer.png`. All three original dataset hashes match the baseline in `tmp/unit-layout-original-hashes.json`; no browser JavaScript errors were reported.

The main app was restarted at http://127.0.0.1:18920/ from the combined snapshot using the existing runtime `C:/Users/tina_/AppData/Local/Temp/ecodata-unit-overview-2026-12-10`. A fresh Chrome session confirmed HTTP 200, a working Shiny connection and no JavaScript errors (`tmp/unit-layout-main-browser-check.log`). The user's existing workspace and saved runs were retained. The isolated verification app was stopped after testing.

For subsequent updates, this combined snapshot supersedes the older unit-only snapshots as the verified running baseline. Preserve both the mixed-unit source files and the Results footer files when preparing the next test instance. No commit/push performed.
