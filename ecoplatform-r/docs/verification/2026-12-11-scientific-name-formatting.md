# Scientific name formatting verification — 2026-12-11

Implemented the approved 2026-12-08 plan after user approval on 2026-12-11, in the existing `tmp/ecodata-publish` feature checkout. Existing changes were preserved. No commit, push or live user-data change was performed.

## Implemented scope

- Dedicated `taxonomy` family in Configuration, source-bound controls in Validation, and saved Results navigation.
- Names in cell values and explicitly selected taxon headers; optional genus/rank consistency fields for values.
- Inclusive range, explicit metadata exclusions, individual edits, and clear with browser-acknowledgement protection.
- Mixed-rank default, optional species-level completeness policy, optional bounded within-mapping spelling comparisons.
- TAX-01 through TAX-12 rules, frozen catalogue `taxonomy-formatting-1.0`, immutable originals and source locators.
- Distinct original-label counts, grouped findings, exact occurrence counts, bounded source evidence, Unicode visibility, coverage and saved provenance.
- Existing background worker, cancellation, integrity checks, SQLite pagination, restart/reload, and joint date/taxonomy submission in one saved revision.

## Test evidence

Test-first development recorded missing-interface RED failures before mapping/scanner/UI implementation. Later regressions reproduced review findings before their fixes. Logs are in workspace `outputs/taxonomy-implementation/`.

- Initial integrated taxonomy suite: 200 passed, no failures/errors/warnings. Includes unconfirmed Run producing no saved revision, and confirmed taxonomy-only / taxonomy-plus-date workspace flows.
- Independent scanner after review fixes: 126 passed, no failures/errors/warnings. Exact-token capitalization replacement protects repeated/substrung name components and author citations; qualified genus-only labels retain missing-epithet warnings.
- Independent persistence before final review: 49 passed; additional abbreviated-genus regression passed seven assertions. Central final regression results are recorded below when complete.
- Full source regression selection contains 136 test contexts. The first 16 completed contexts passed 1,142 assertions; the unfinished contexts were split into four disjoint groups of 30. The original serial run was intentionally stopped after those completed contexts to reduce turnaround time. The selection manifest and every group's output are retained.
- Package build: PASS.
- Installed-package validation and repository-reopen smoke: PASS. A two-name installed-package example persisted one TAX-03 finding with the original `quercus Robur` text.
- Final taxonomy suite, including repeated-range/empty-clear confirmation: **236 passed, zero failures, errors, warnings or skips** (`taxonomy-snapshot-final.log`).
- Affected regression reruns on fixed source: **340 passed** for taxonomy plus Cleaning, component saving and scientific duplicate execution; **47 passed** for column types. The final taxonomy run supersedes the earlier taxonomy subset and adds the repeated-range regression.
- The four broad groups completed all 120 selected contexts: group 1 had 1,220 passed / 3 failed / 1 error; group 2 had 1,067 passed / 10 failed / 1 error; group 3 had 1,374 passed with no failures; group 4 had 1,022 passed / 4 failed. All failures belonged to the four contexts rerun successfully above. The initial raw failures and all successful reruns are retained; this was not a single uninterrupted green full-suite run.
- Concurrent writes to unrelated Cleaning and geographic-locality R files were observed during verification. A direct final checkout run recorded `Application code changed before result commit`, confirming that the immutable-code guard correctly refuses such an interrupted run. Earlier missing-result failures were consistent with run-level interruption, but their tests did not retain the worker error, so their exact causes cannot be reconstructed from those logs alone. The Cleaning disabled-attribute assertion passed after the external Cleaning update; this task did not modify Cleaning.
- Final verification used `outputs/taxonomy-implementation/final-source/ecoplatform-r`. SHA-256 comparisons confirmed that all five new taxonomy R files in that fixed copy exactly match the implementation checkout. The live demo also uses this fixed copy so ongoing edits cannot interrupt it.
- Final package build and installed-package validation/reopen smoke: **PASS** (`package-build-final.log`, `installed-smoke-final.log`). Final `R CMD check --no-manual --no-tests --no-examples --no-vignettes`: **zero errors, zero notes, one warning** for non-ASCII source text in shared app files. The taxonomy source files are ASCII-safe and the new `head` namespace note is resolved. Tests were exercised separately as documented here; examples/manual rendering were not part of this package-check command.

## Live browser acceptance

Started the actual Shiny application at local port 8917 with an isolated synthetic runtime. The synthetic CSV contains the same twelve name examples as the approved mockup. A real background worker produced twelve assessed distinct labels, eight flagged labels, six warnings, two information findings, and four supported labels with no formatting issues. Two flagged structures were explicitly not fully assessed. There were no omitted finding details or source locations.

Verified in the browser: Configuration check selection; source preview; Next into Validation; selection of `scientificName`; explicit confirmation; Run checks; automatic Results navigation; saved revision 4; same expected counts; exact row/column evidence and formatting suggestions. No source scientific names were changed.

Verified a 390 px-wide viewport: document scroll width 375 px, no horizontal page overflow and no `.shiny-output-error` elements. Restored normal browser sizing afterward.

Actual screenshots: `outputs/taxonomy-implementation/taxonomy-results.jpg` and `taxonomy-configuration.jpg`. Actual saved findings: `scientific-name-findings.csv`. `demo-context.json` records the synthetic source/run identity. `tools/manual-taxonomy.R --serve` reproduces the example in a fresh isolated runtime.

## Independent review and boundaries

All four reported P2 findings were addressed: capitalization spans; compatible genus abbreviations; qualified-name completeness; and quadratic local-label grouping. TAX-11 now groups indices once. Comparison-only 20,000-label timing was 0.23 seconds in the reviewer-fix verification, rather than repeatedly scanning the full inventory for each key. Timing is local evidence, not a general performance guarantee. A subsequent RED regression caught an unchanged-range acknowledgement wait; the fix retains fresh confirmation while accepting an already-acknowledged unchanged value. Clearing an already empty selection also remains editable.

No external species-database matching is included. Hybrid formulas, parenthesised subgenera and other unsupported structures are explicitly not fully structurally assessed. Authorship is preserved, not certified. A no-issues result never asserts a correct spelling, accepted taxon or correct identification.

UI adaptation: retain the user's newer three-column Results table and navigation; add the approved taxonomy counts and evidence rather than reinstating obsolete page chrome. Taxonomy mappings live in configuration metadata to keep strict legacy validation contracts compatible.

## Decisions and remaining limitations

Implementation stayed in the existing feature checkout to preserve the user's newer uncommitted app work. Risk: unrelated concurrent edits require a fixed verification copy rather than a claim that the entire changing checkout was verified atomically.

The newer navigation and three-column Results presentation were retained. Risk: the surrounding layout differs from the older mockup, while its taxonomy settings, counts and evidence are present.

Taxonomy declarations use configuration metadata and their existing mapping file also owns draft validation; this avoids broadening strict legacy validation contracts or introducing another small configuration file. Risk: future maintainers must preserve metadata compatibility. No SQL migration was necessary.

The live browser's core cell-name workflow and narrow layout were inspected. Header-only/duplicate-header persistence and range/clear acknowledgement paths have automated coverage. An additional large-header browser inspection could not be completed after a browser timeout; no claim of manual 227-header browser verification is made for this increment.
