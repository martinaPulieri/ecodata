# Lightweight cancellation reads and refresh control

Scope: optimize cooperative cancellation reads and Shiny refresh work. Domain validation functions, parsers, table-reading scope, quotas, scientific rules, result serialization and database schema are unchanged.

## Changes

- `validation_cancel_requested()` reads the committed cancellation flag and checks operation existence in one parameterized SQLite query. The worker uses it at the existing cancellation checkpoints. Full request/configuration integrity verification remains at worker entry and atomic finalization; cancellation still discards partial scientific output.
- Automatic refresh checks SQLite `data_version` and connection-local `total_changes()`, plus source context and result/watch selection. These detect commits from other sessions and writes on the current connection. Unchanged checks do not reload run snapshots. Worker supervision still runs before the revision check. Pending runs poll at 800 ms; idle sessions check at 1500 ms. Explicit refresh remains available.
- Active and selected run snapshots are separate. Historical result summaries, issue pages and calendar views depend on the selected snapshot, so another run's progress does not invalidate their queries.
- Context reset runs before refresh. Result-view selection observes the validated selected snapshot, avoiding an observer-order race after timer updates.

## Correctness evidence

The final frozen source passed all 30 focused assertions in `test-validation-refresh-performance.R` and `test-validation-refresh-context.R`, with no failures, errors, warnings or skips. They cover cross-connection cancellation, cancellation during lexical scanning without partial rows, unchanged-refresh query avoidance, same/other-connection progress, historical result stability, timer-driven completion, result selection after a timer, and context/watch updates in one reactive flush.

Differential execution cloned the same queued database and immutable inputs, preserving operation/configuration/source/mapping IDs. The before-stage worker and final worker produced identical scientific payloads and identical `validation_mappings`, `validation_rows`, `validation_checks`, `validation_findings` and `validation_finding_targets` tables for:

- A declared ZIP with occurrence and measurement tables.
- A CSV containing duplicate rows and whitespace evidence.
- A malformed CSV with inconsistent field counts.

An independent review found two ordering regressions in the initial cache implementation. Both were reproduced by regression tests before the fixes above; the final focused suite passes them. Review found no additional cancellation or integrity-boundary regressions.

## Performance evidence

Synthetic measurements on the same host; cancellation timings are medians of three repetitions. These are measurements of the affected paths, not a claim of the same speedup for total application runtime.

| Workload | Before | Final |
|---|---:|---:|
| 200 cancellation reads | 7.00 s | 0.35 s |
| SQL queries per cancellation checkpoint | 7 | 1 |
| 20 unchanged refresh checks | 0.81 s | 0.23 s |
| Full run reads in those idle checks | 20 | 0 |
| 20 progress updates while browsing a historical result | 26.79 s | 6.84 s |
| Summary queries in that progress scenario | 40 | 0 |
| Issue-page queries in that progress scenario | 20 | 0 |

The progress scenario includes real progress writes and their existing lifecycle checks; those writes are retained.

## Reproduction and isolation

`tools/benchmark-validation-refresh.R <before-R-files> <evidence-directory>` performs the differential comparisons and measurements using synthetic inputs and new temporary runtimes. It never opens the operator's database. `before-R-files` contains the pre-stage versions of `repository_validation_results.R`, `service_validation.R`, `mod_validation.R`, `mod_validation_results.R` and `mod_calendar_saved.R`.

Session evidence is under workspace `tmp/shiny-performance-stage1/`: `before/`, `final-package/`, `final-focused.log`, `final-focused.rds`, `final-benchmark.log`, `final-benchmark/benchmark.rds`, `scoped-R.patch`, and full-suite logs/results. Existing user R dependencies were reused; no dependencies were installed.

The shared checkout contains unrelated work, including concurrent unit-source edits. Final tests and measurements run against a frozen source copy so concurrent edits cannot change a queued run's code fingerprint. No unrelated edits were overwritten, staged or committed. Worktree creation at the prescribed external location was blocked by the sandbox, so the five scoped R files were preserved before targeted in-place edits.

## Full-suite outcome

The final snapshot ran all 123 test files: 5,250 passing assertions, one failure, one error, zero warnings and zero skips. The two unsuccessful checks are outside the changed code:

- `test-unit-mixed-overview.R:12`: `vapply()` returns the expected `unknown` values with names `5`, `6`, `7`, while the expected vector has no names.
- `test-unit-mixed-overview.R:51`: the standalone mixed-unit overview test calls `xml2::read_html()` on a NULL overview output.

A matched baseline was made from the final source copy, replacing only the five changed R files with their preserved pre-stage versions. Running `unit-mixed-overview` there reproduced the same failure and error (16 passing assertions, one failure, one error). They are therefore not caused by the cancellation/refresh changes. This stage's focused tests all pass; the full suite is not entirely green.

Logs and raw test results are in `final-suite/`, with the matched-baseline check in `matched-baseline-units.log` and `matched-baseline-units.rds`. Final source hashes for the five changed R files match the tested frozen copy. Changes remain local and uncommitted to preserve unrelated work in the shared checkout. Restart Shiny to load the updated source.

Parser optimization, shared table preparation and additional background handlers have not been started.
