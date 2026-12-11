# Approved categorical flow verification — 10 December 2026

## Scope

The approved form displays Categorical source table and Categorical column directly
from prepared sources. Category membership offers Controlled vocabulary or No
dictionary. The only reference selector is Controlled vocabulary, populated by the
EcoPortal catalogue. Load, Save categorical column, the category preview and
Vocabulary source have been removed from this form.

Run checks collects the source-bound categorical draft, validates it with the other
selected drafts, saves one configuration revision and validates that exact revision.
Other saved column declarations remain intact. Editing alone creates no revision.

## Focused regression verification

`Rscript --vanilla tools/test-categories.R`: **153 passed, 0 failed, 0 errors,
0 warnings, 0 skipped**. Workspace log: `tmp/categorical-final-verification.log`.
The final run also exercises the categorical-only common Run handler in both
No dictionary and empty-key Controlled vocabulary modes.

Coverage includes direct menus and absence of old actions, no writes before Run,
stale source/form rejection, combined date/category saving, exact submitted revision,
idempotent repeat clicks, no-dictionary inventories, and unavailable EcoPortal results.
Transport tests verify exact preferred labels/URIs, version provenance, secret-free
snapshots, blank-key/no-network behaviour and refusal of partial references.

Independent review identified two defects. Regression tests reproduced both before
the fixes: changing page totals/duplicate concepts could certify an incomplete
dictionary, and the column-level CAT-03 limitation displayed a fictional blank
original value. Pagination now fixes and checks page/count contracts and unique
concept counts; CAT-03 displays a column-level limitation without an original value.
The regression run changed from 131 passing / 10 failing assertions to 141 passing;
the additional categorical-only Run coverage increased the final total to 153.

## Saved background-worker demonstration

`tools/manual-category-flow.R --serve` uses an isolated temporary repository and a
clearly synthetic 9-row source. The key is empty in this demo process.

- No dictionary: configuration revision 2, run completed, habitat and siteCode
  inventories saved.
- Controlled vocabulary with empty key: revision 3, completed_with_limitations;
  habitat membership explicitly unassessed and CAT-03 saved; siteCode retained.
- 8 distinct habitat values and 4 distinct site codes remain exact, including
  `01` versus `1`, case variants, surrounding spaces, empty and whitespace-only values.
- Input integrity verified; saved records retrieved identically after reopening.

Artifacts: workspace `output/categorical-flow/categorical-results.html`,
`saved-category-inventory.csv`, `categorical-example.csv`, `demo-context.json`.
Live isolated app: `http://127.0.0.1:8911` while the demo process is running.

Browser automation initialization timed out repeatedly. A live visual walkthrough
and screenshot were therefore not obtained; module and whole-workspace behaviour
were exercised through Shiny testServer and the actual background worker.

## EcoPortal configuration

`.Renviron.example` deliberately contains `ECOPORTAL_API_KEY=`. No real key was
requested or stored. Live authenticated EcoPortal access is unverified. Synthetic
transport tests do not establish production API compatibility. Missing credentials
send no request and cannot produce a membership pass.

## Broader checks

Package build succeeded. `R CMD check --no-tests --no-manual --no-vignettes`
finished with no errors and one non-ASCII R-source warning. Logs and archive:
workspace `output/categorical-flow/package-build.log`, `package-check.log`,
`ecodata_0.1.0.tar.gz`. The check deliberately skips tests; focused test results
are reported separately above.

The frozen full-suite run encountered a dates-only calendar UI error and was
stopped rather than extending this change into unrelated active work. An isolated
`calendar-shiny` run reproduced **24 passed, 1 error**, in “guided Run uses the same
managed calendar persistence” at test-calendar-shiny.R:70: no operation ID was
created. That test clicks Next before selecting dates, while the current
Configuration flow requires selecting checks before Next. No categorical check
is selected in that test. Workspace logs: `tmp/categorical-approved-full-suite.log`
and `tmp/category-calendar-regression.log`. A passing full suite is not claimed.
The full-suite snapshot predates the final pagination/rendering fixes; the focused
153-assertion run verifies those final changes.

The shared checkout also contains unrelated date/unit/configuration/navigation work.
No mixed commit, merge or push was made.
