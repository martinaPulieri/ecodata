# Categorical validation verification — 9 December 2026

## Implemented scope

Optional categorical-column check with exact-value inventories, manually selected
columns (including numeric codes), pasted/uploaded UTF-8 TXT dictionaries, exact
membership and ASCII-case/surrounding-Unicode-whitespace diagnostics. Original
scientific values remain unchanged. Configuration revisions retain dictionary
contents, source/version labels and hashes. Saved runs retain inventories,
findings, counts, coverage and source-row examples.

## Focused checks

Command (from ecoplatform-r): `Rscript --vanilla tools/test-categories.R` with the
existing project/user R dependency libraries. Final result: **84 passed, 0 failed,
0 errors, 0 warnings, 0 skipped**. Logs: workspace `tmp/categorical-focused.log`.

Coverage includes numeric/leading-zero codes, Unicode text, exact membership,
formatting collisions, no-dictionary inventories, malformed dictionaries,
duplicate headers, stale reading contexts, immutable revisions, actual worker
execution, detail quotas, cancellation, source invalidation, SQL pagination,
repository reopening, dictionary uploads, source-switch invalidation, removal of
stale declarations, and whole-workspace Results/coverage rendering.

An independent review identified two important defects: absent coverage fields
could break the coverage table; removing one declaration could reconfirm stale
sibling declarations. Both were reproduced with failing tests and corrected.
Regression tests now exercise the failure paths.

## Unit and date regression recheck

`tmp/categorical-other-checks.R` runs `test-automatic-qudt.R` and
`test-date-selection-ui.R` against the stable current code. Result: **77 passed,
0 failed, 0 errors, 0 warnings, 0 skipped**. Log:
`tmp/categorical-other-checks.log`. An earlier broad run overlapped active source
edits; its earlier unit/date failures are not reproduced by this focused recheck.

## Package build and check

An isolated source snapshot builds and installs successfully. `R CMD check
--no-tests --no-manual --no-vignettes` reports **0 errors, 1 warning**. Syntax,
namespace/dependency loading, code analysis, documentation entries, Rd usage and
code/documentation matching all pass. Tests are assessed separately above.

The warning concerns existing non-ASCII strings in app_ui.R,
geodetic_registration.R, mod_calendar_saved.R, mod_geographic_information.R,
mod_validation_results.R, ui_parser_detection.R, ui_results_issues.R,
ui_results_navigator.R and validation_geography.R. New categorical R files do not
appear in that warning after replacing their display punctuation with Unicode
escapes. Package/check logs and the built archive are retained under workspace
`output/categorical-validation/`.

## Browser and persistent demonstration

`tools/manual-categories.R --serve` creates an isolated local runtime and executes
the real background worker. It verifies source hashes and identical inventory
retrieval after repository reopening. The browser demonstration also exercised
loading a saved dictionary, saving a new revision, running directly from that
revision without regenerating a preview, automatic navigation to completed
Results, and rendering membership/inventory coverage separately.

The synthetic habitat column contains nine rows and eight distinct original
strings. Dictionary: `marine`, `terrestrial`. Actual counts: three exact allowed
values; one case variant; one surrounding-whitespace variant; one combined
case/whitespace variant; one unlisted value; one empty value; one whitespace-only
value. The siteCode column retains `01`, `1`, `02`, `03` as four distinct strings,
with counts 3, 1, 2, 3. Membership for its nine source values is explicitly unassessed
because no dictionary was supplied. Total saved inventory records: 12. Findings:
five warnings and one information record. No source values were changed.

Deliverables: `output/categorical-validation/categorical-results.html`,
`saved-category-inventory.csv`, synthetic CSV/dictionary fixtures and demo runtime
identifiers. The Shiny demonstration is served on http://127.0.0.1:8899.

## Scope decisions

- ASCII-only case diagnostics preserve reproducibility; non-ASCII case variants
  remain distinct and may be unlisted.
- First-release dictionaries are UTF-8 TXT or pasted lines, without a header;
  CSV/spreadsheet dictionaries require preparation before import.
- No alias resolution, fuzzy spelling, missing-marker inference or cleaning is
  included. Rare categories are not automatically errors.
- Existing uncommitted unit/navigation/configuration work was preserved. Changes
  have not been committed or published as a mixed feature branch.

## Broad regression run

The complete `tools/test-step1.R` run finished with **4,795 passed, 1 failed,
0 errors, 0 warnings, 0 skipped**. Log: workspace
`tmp/categorical-full-suite.log`.

The failure is `test-automatic-qudt.R:32`, test **units-only runs assess literal
source despite legacy interpretation**: `s$unit_counts$not_found` was 0 rather
than 1. That complete test file passed in the separate unit/date recheck above
(77 passing assertions across the two files). The broad run overlapped active
source edits; this is a possible explanation because workers reject changing
code fingerprints, but the assertion alone does not establish that cause. No
unit behaviour was changed to hide the failure. The broad run is therefore
reported as a mixed result, not a clean suite pass.

All categorical assertions passed in the full run as well as the final focused
run. The browser demonstration and isolated package build/check are complete.
