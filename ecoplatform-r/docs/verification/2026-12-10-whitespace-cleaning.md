# Whitespace cleaning verification — 10 December 2026

## Scope

Added Cleaning immediately after Results in the Validation workspace. The existing Harmonisation page remains separate. Deterministic trimming has preview, positional column selection, visible whitespace, explicit confirmation, immutable derived versions, change audits, repeat rounds and revalidation. No LLM or other cleaning transformations were added.

## Automated checks

Runner: main workspace `tmp/whitespace-tests.R`, with filter `^(cleaning|application-layout)`.

- 109 passed assertions; zero failures, errors, warnings or skips.
- Rules were first exercised RED with missing implementation, then GREEN.
- Service tests cover exact values (including leading zeros, literal NA, CRLF and nonbreaking spaces), duplicate headers, untouched sibling resources, immutable originals, source/configuration integrity, idempotent application, descriptor ZIPs, confirmed plain ZIPs, multiple rounds and failed-publication rollback.
- Independent read-only review found failed-preview retention, descriptor date-role protection, custom geographic-manifest inheritance and pre-commit publication cleanup. Regression tests reproduced these before fixes; all pass in the final focused run. Review findings were resolved without changing unrelated work.
- Full 129-file regression: isolated reviewed source snapshot, `tmp/whitespace-parallel.R`, four separate R test processes. Completed on 11 December after the interrupted session resumed. The initial run recorded 5,460 passed assertions and one error: the supervised worker in `test-validation-worker.R` exceeded its 60-second timeout. The complete file passed separately on rerun (16 assertions). Final coverage, replacing that file with its isolated rerun: **5,466 passed assertions, zero failures, errors, warnings or skips**. The initial timeout is retained in the original logs and results. Summary: main workspace `tmp/whitespace-regression/final-summary.txt`.
- Focused Git whitespace check for app_ui.R, mod_workspace.R and workspace.css: clean.

## Browser checks

The demo is a separate disposable local runtime containing synthetic observations, served at `http://127.0.0.1:18971/`. No existing user runtime or original example dataset was changed.

Runner: main workspace `tmp/whitespace-browser.cjs`.

Verified the exact tab order, absence of a Harmonisation tab within Validation, disabled identifier/multiline fields, whitespace-symbol toggle, selection-dependent counts, confirmation, application of four changes, version 2 selection, completed revalidation, zero further trimming changes, history and absence of JavaScript errors.

Repeated the browser workflow after review fixes with the same successful outcomes. On 11 December the local demo returned HTTP 200, and all four cleaning source files plus app_ui.R, mod_workspace.R and workspace.css matched the reviewed test snapshot by SHA-256.

Actual screenshots are in the main workspace:

- `output/whitespace-cleaning-implemented.png`
- `output/whitespace-cleaning-confirmation.png`
- `output/whitespace-cleaning-applied.png`

## Operational limits

Only complete, confirmed tables are eligible. The initial removable characters are U+0020, U+0009 and U+00A0. Arbitrary undeclared identifier semantics cannot be inferred. Changed tables are reserialized using their confirmed parser and verified for exact decoded values; byte-identical enclosure/terminators are not promised for derived output. Unchanged sibling resources and untouched ZIP members retain their contents. An application is limited to 100,000 changed values and the normal input/read quotas. Archive reconstruction requires `zip`. Failure to queue/start validation is reported separately from successful version publication.

No commit, push, merge or user-runtime migration was performed. The active feature checkout contained unrelated changes before this task; those were preserved.
