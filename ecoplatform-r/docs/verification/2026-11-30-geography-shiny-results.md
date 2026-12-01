# Task 3, Step 5 verification — 30 November 2026

Scope: the approved Shiny execution and saved-results integration for GEO-01
through GEO-09. Calendar validity and subsequent plan steps remain deferred.
All checks used synthetic runtimes; no research runtime was overwritten.

## Automated evidence

- Final focused `test-geography-execution.R`: 67 passed, zero failures, errors,
  warnings or skips (`tmp/step5-browser-green.log` in the enclosing workspace).
- Relevant workflow regression during development: 176 passed.
- Final full regression, `Rscript --vanilla tools/test-step1.R`: 1,607 passed,
  zero failures, errors, warnings or skips (`tmp/step5-full-final.log`).
- Coverage includes frozen requests/manifests, no geometry loading on the UI
  thread, real supervised workers, independent check families, missing references,
  source/reference integrity races, cancellation without partial scientific
  rows/findings, unknown populations, SQL pagination/filtering, repository reopen,
  historical results without current sources, advanced declaration preservation,
  Shiny family selection and saved human-readable table labels.
- Code review identified one reference-integrity gap: reference-derived offshore
  `not_applicable` outcomes also needed invalidation after land-reference damage.
  A failing regression reproduced it; the shared dependency helper now retains
  only intrinsically inapplicable outcomes such as an unsupplied country or
  environment. The regression passes.

## Real-reference and installed-package acceptance

`tools/manual-geography-results.R` used the approved pinned Natural Earth bundle
in local reference storage outside Dropbox. A fresh synthetic runtime verified
five rows, nine independent rule summaries/checks, exactly one critical finding,
original source integrity, two configuration revisions, schema version 3,
pagination and identical saved results after reopening the repository.

`R CMD INSTALL` into the isolated `tmp/ecodata-geography-results-library` passed,
including loading from the temporary and final installation locations. The same
synthetic acceptance was repeated through the installed package, without
`pkgload`, and passed (`tmp/step5-installed-smoke.log`). No new database migration
or package dependency was added by Step 5.

## Browser acceptance

The synthetic Shiny workspace at localhost was tested with the real reference
bundle. Submission displayed worker/reference progress and cancellation while
the Results tab remained usable for an earlier saved run. Geographic-only
execution was verified.

The final UI was reloaded and inspected after display corrections: only selected
families appear in the summary, all nine geographic rule rows are present,
coverage and record details use `geographic-observations.csv`, and five original
coordinate rows are visible. Filtering to Finding returned two rows; selecting
All outcomes restored five. The rendered table supports horizontal scrolling
for detailed evidence. The temporary test server was stopped after verification.

## Remaining limits and publication state

The GEO-1.0 scientific policy and coarse-reference limitations are unchanged.
Large populations of unique coordinates require separate workload benchmarking;
worker isolation, cancellation and output quotas are not throughput guarantees.
References are verified locally and never downloaded during execution.

Previous uncommitted Steps 2–4 are preserved. No staging, commit or push was
performed. Work stops after Step 5 for user review and approval.
