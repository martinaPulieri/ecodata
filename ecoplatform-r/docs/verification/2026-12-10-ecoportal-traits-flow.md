# TRAITS_THES EcoPortal flow — 10 December 2026

## Delivered state

lifeStage now offers configured Traits Thesaurus (TRAITS_THES) independently of a
live catalogue. Existing explicit No dictionary selections remain unchanged. The
form shows the actual connection status, requested Life-stage concepts only / All
concepts scope, matching policy and pending verification information. It contains
no API-key input or Vocabulary source control. The key stays empty in the example
configuration and demonstration process.

Run checks saves the vocabulary acronym, requested scope and availability receipt
in the same immutable revision as selected categorical settings. Reopening restores
the scope. Missing credentials send zero connector requests, create no dictionary
and cannot certify membership. Inventory and selected consistency checks still run.
Results identify the requested vocabulary/scope and retain a CAT-03 limitation receipt.

## Verification

- New feature regressions reproduced 8 failures / 3 errors before implementation.
- Final immutable snapshot: workspace tmp/ecodata-ecoportal-traits/ecoplatform-r.
- **309 assertions passed, 0 failed/errors/warnings/skipped** across categorical,
  EcoPortal and shared results-error-table tests. Log: tmp/ecoportal-traits-verified.log.
- Tests cover blank-key/no-network behaviour, configured choice visibility/default,
  scope validation/persistence/restoration, No dictionary, actual common Run saving
  the exact revision and starting validation, and all prior comparison regressions.
- Independent read-only review found no important actionable defect.
- The public ecoportal_dictionary scope parameter documentation was regenerated
  with roxygen2. No new runtime package dependency was introduced.

## Supplied dataset and live UI

tools/manual-ecoportal-traits.R runs the supplied semicolon-delimited lifeStage
dataset in an isolated temporary repository. Its real background run completed
with limitations on all 2,082 rows / 19 exact values. Source SHA-256 and repository
input integrity were verified; saved records remained identical after reopening.

Results: three value-level findings (row 6 whitespace, row 8 case, row 20 similar-label
review), plus one separate column-level Controlled vocabulary not assessed notice.
The saved receipt is TRAITS_THES / life_stage / not_configured. Membership is
unassessed for all 2,082 rows. Correct comparison spellings remain evidence rather
than extra value warnings; their counts remain 157, 364 and 316.

CUA verified the real app at http://127.0.0.1:8917: selected lifeStage, Controlled
vocabulary, Traits Thesaurus, Life-stage concepts only and all consistency checks.
The status explicitly read API key not configured. Clicking Run checks saved
revision 4, completed with limitations and automatically opened Results. The saved
summary showed TRAITS_THES and life_stage pending verification, with 1 whitespace,
1 case and 1 similar-label diagnostic. A full-page form screenshot was inspected.
The verified Results tab was kept open.

Artifacts: workspace output/ecoportal-traits-flow/traits-results.html,
lifeStage-inventory.csv and demo-context.json. The report separates value findings
from the connection/assessment notice. Package logs/archive are in the same folder.

## Explicit remaining activation work

This delivery implements the approved empty-key state. Authenticated EcoPortal
access remains unverified. The exact TRAITS_THES SKOS concept set and life-stage
root/subset are not invented. A future nonempty key alone does not bypass the
verification guard: those reference contracts must be established before the app
can certify membership for TRAITS_THES. General existing vocabulary retrieval and
older receipts remain compatible; historical results are not recomputed.

Other active shared changes were preserved. No mixed commit, merge or push was made.
