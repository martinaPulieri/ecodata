# Task 3, Step 6: Verify the complete geographic workflow

Scope is the six-step geography proposal approved in this chat: invalid numbers,
missing pairs, inclusive range boundaries, poles/dateline, zero coordinates,
unknown CRS, country mismatches and coastal uncertainty; summary/detail agreement,
saved-run retrieval, configuration changes and preservation of source values.
Scientific policy is GEO-1.0. Calendar validity remains deferred.

Work continues in the existing feature checkout `tmp/ecodata-publish` on
`feat/input-history-foundation`, preserving the approved uncommitted Steps 2–5.
No staging, commits, pushes, integration, deployment or additional feature work.

## Tasks

- [x] Add a persisted-workflow acceptance matrix spanning coordinate and spatial edge cases.
- [x] Reconcile every rule's summary and coverage against independently counted paginated details and findings.
- [x] Verify queued configuration isolation, new configuration effects, historical retrieval and original bytes.
- [x] Obtain one fresh read-only review of all geographic changes; reproduce and fix consequential defects if found.
- [x] Run focused acceptance and the full regression suite; retain existing Step 5 installation/browser evidence unless changed behavior requires repetition.
- [x] Record the acceptance matrix, commands, results and remaining limits; stop for approval.

## Execution ledger

- Pre-flight: the nine-rule adapter, normalized SQLite rows/checks/findings and
  Shiny views share frozen context; Step 6 checks their agreement through the
  saved public query APIs. No new scientific defaults are introduced.
- Ruling: extend tests of already implemented behavior without changing production
  code unless a defect is reproduced. Test-first fixes apply to any such defect;
  the acceptance tests themselves may pass on first execution. Cost if wrong:
  verification could expose a missing feature requiring separate scope review.
- Ruling: reuse the user's existing feature checkout so all approved uncommitted
  work is tested together. A fresh checkout would omit the work under review.
  Cost if wrong: the evidence covers this feature checkout, not another installed
  application; the installed-package acceptance separately checks packaging.
- Step 5 already recorded 1,607 passing assertions, installed-package acceptance
  and real-reference browser verification. Step 6 adds cross-layer reconciliation
  and configuration-isolation evidence instead of repeating identical UI checks.
- Final review: four P2 findings, no P1. Reproducing tests failed for prerequisite
  status, installed-catalogue dependence, optional-role defaults and omitted
  group bindings. One fix pass made all regressions green. Focused acceptance:
  95 passed, zero failures/errors/warnings/skips. Compatibility reads recover
  bindings from saved mapping rows and never rewrite historical results.
- Source fixes required renewed package and browser acceptance. The real-reference
  synthetic tool passed its worker/save/reopen checks; browser inspection passed
  saved labels, file/group bindings, nine coverage rows and critical filtering.
  The temporary synthetic server was stopped after inspection.
- Task 6: complete. Full regression: 1,702 passed, zero failures/errors/warnings/
  skips (`tools/test-step1.R`, `tmp/step6-full-final.log`). Isolated installation
  and installed-package real-reference acceptance passed. No schema migration,
  new dependency, staging, commit, push or deployment. Awaiting user approval.
