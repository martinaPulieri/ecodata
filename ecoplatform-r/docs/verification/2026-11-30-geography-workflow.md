# Task 3, Step 6: complete geographic workflow verification

Date: 30 November 2026. Scope: RF09 geography under approved GEO-1.0.
Calendar validity and remaining scientific temporal checks remain deferred.

## Acceptance matrix

`tests/testthat/test-geography-workflow.R` runs the confirmation, submission,
execution, atomic persistence and public saved-query APIs. Synthetic geometry
provides independent expectations; Natural Earth is separately checked by the
real-reference acceptance tool.

| Saved source case | Required evidence |
| --- | --- |
| `bad,2` and `NaN,2` | Numeric-form finding; values remain unchanged |
| `2,` | Incomplete-pair finding |
| Both components absent | Numeric/range assessment not evaluated |
| `90,180` and `-90,-180` | Inclusive coordinate bounds pass; polar geometry is supported |
| `0,180` and `0,-180` | Both dateline representations pass coordinate bounds |
| `0,0` | Zero remains a valid coordinate; no assumed-ocean interpretation |
| `2,2` with projected CRS declaration | Numeric form passes; geographic ranges are not evaluated; country resolution remains independent |
| Alpha country declared at `2,12` in Beta geometry | Country-consistency finding |
| `2,24.99` beside the synthetic coast | Environment uncertainty |
| `5,5` within a synthetic lake | Environment uncertainty |
| Latitude `90.000000000000000001` | Out-of-range finding despite double rounding |
| Longitude `180.000000000000000001` | Out-of-range finding despite double rounding |
| `2e0,+2` | Numeric form passes; original scientific notation and sign retained |

The 16 records are retrieved across four SQL pages. All nine per-rule summaries
and check coverage counts are compared with independently counted saved row
outcomes. Finding totals are reconciled against all finding-producing rule/row
pairs. Every aggregate row filter is compared with the saved row outcomes.
Owned source bytes are compared before/after execution and source verification
must pass.

A second scenario queues a run, creates a new confirmed configuration declaring
`-999` as a latitude missing marker, and queues another run. The first retains
its out-of-range finding; the second records an incomplete pair and an unevaluated
range. The original string is unchanged. Both retain their exact configuration
IDs/hashes and identical historical results after reopening SQLite.

## Review findings and regressions

A fresh read-only review of the complete geographic implementation found four
P2 defects and no P1. Each defect was reproduced before its production fix.

1. **Hidden coordinate prerequisites:** group status considered only the four
   consistency checks. It now also retains the coordinate group's limitations.
   A numeric pair with unknown CRS, valid uncertainty and no optional country or
   environment now yields a limited group, family and overall run.
2. **Current rule labels in historical results:** summaries now extract the two
   small rule dictionaries from the saved result context. No installed catalogue
   is needed to render an earlier run; absent saved labels fall back to rule IDs.
   A regression makes both current geographic catalogue readers fail while the
   historical Shiny summary still renders its saved labels.
3. **Optional assignments restored from suggestions:** existing groups now retain
   unassigned roles when reopened. Suggestions still appear as evidence and may
   populate new groups. A regression checks that a previously unassigned
   `countryCode` remains unselected in the rendered form.
4. **Ambiguous multi-group findings:** check/finding records now carry table,
   group and mapping identity, and both detail views show those bindings. For
   earlier normalized records that omitted them, the read-only query recovers
   bindings from their immutable saved mapping rows. A two-group fixture checks
   both public queries and Shiny displays, including simulated earlier records.

The fixes preserve the scientific rules and SQLite schema version 3. Historical
results are not rewritten. The shared query joins and pagination also run through
the existing date/linkage regression suite.

## Commands and evidence

- Focused acceptance: 95 assertions passed, zero failures/errors/warnings/skips,
  recorded in enclosing-workspace `tmp/step6-focused-final.log`.
- Reproducing failures before fixes: `tmp/step6-review-red-final.log` and
  `tmp/step6-review-red-complete.log`; first green run:
  `tmp/step6-review-green.log` (93 assertions), followed by two compatibility
  assertions in the final 95-assertion run.
- `R CMD INSTALL` into the separate
  `tmp/ecodata-geography-acceptance-library` passed, including load checks from
  temporary and final locations (`tmp/step6-install.log`).
- The real pinned-reference tool passed the background worker, five saved rows,
  nine rule summaries/checks, critical filter, source integrity and reopening
  assertions in a new synthetic runtime (`tmp/step6-browser.log`).
- Browser inspection of the final source confirmed saved rule labels, file/group
  bindings in Findings and Check coverage, nine check records and one record
  under the Critical finding filter. The rendered coverage table was inspected;
  horizontal scrolling exposes the longer evidence columns. The test server was
  stopped after inspection.
- The real-reference acceptance was repeated through the freshly installed
  package without `pkgload` and passed, including background execution and
  identical reopening results (`tmp/step6-installed-smoke.log`).
- Final full regression, `Rscript --vanilla tools/test-step1.R`: **1,702 passed**,
  zero failures, errors, warnings or skips (`tmp/step6-full-final.log`). This
  includes the 95 new workflow assertions plus all 1,607 earlier assertions.
- Final `git diff --check` passed; the Git index remains empty. No repository
  publication action was taken.

Reproduce the automated suite from the package directory with the existing R
libraries configured:

```powershell
Rscript --vanilla tools/test-step1.R
Rscript --vanilla tools/manual-geography-results.R <local-reference-root>
```

## Limits and approval boundary

References remain coarse screening evidence. Missing/unsupported CRS, uncertain
boundaries, disputed/historical context and absent references remain explicit.
No transformation, swap, correction or calendar validation is introduced.
Production-scale unique-coordinate throughput has not been benchmarked; existing
worker isolation, cancellation and quotas are not capacity guarantees.

Work remains in the existing feature checkout with earlier uncommitted steps
preserved. No staging, commit, push, merge or deployment is part of Step 6.
Step 6 is complete and awaiting user approval before any further work.
