**Performance fixes and scientific compatibility — 16 December 2026**

The performance candidate is based on release `d813663` in the isolated `codex/performance-20261216` checkout. It retains the R/Shiny stack, the original canonical JSON encoder, all scientific rules and pinned catalogues, and the existing SQLite result schema.

Report escaping now checks character vectors together. Reports with no cleaning rounds avoid formatting the same baseline findings twice. Downloads and inline previews render in child-owned R processes and return promises through Shiny's HTTP handlers, leaving the main event loop available. Completed reports are cached by complete saved evidence, format, executable fingerprint and rendering assets; cached file checksums are verified before reuse. Session end terminates outstanding report jobs and removes its cache.

Validation copies plain contract values without serializing an entire tree solely to copy it. Numeric boundaries, non-finite values, empty arrays/objects, key order and legacy list normalization are checked against the former JSON round trip. Record and aggregate sealing hash the same canonical bytes and decode once. Already sealed date/calendar families avoid duplicate finalization when no source changed. Source integrity checks, cancellation, worker ownership and atomic result persistence remain in their original paths.

Date suggestions batch nonblank tests across columns while retaining the same distributed 50-row samples, candidate groups and original row positions. Results prepare cleaning eligibility in a read-only background worker instead of blocking page rendering. Source workers skip loading test helpers and exporting development-only bindings.

**Validation evidence**

All 166 test files were exercised: **7,206 assertions passed**, with zero remaining failures, errors, recorded test warnings or skips. Three existing UI test cases assumed immediate cleaning-count readiness. Their full files were rerun with the existing immediate-worker fixture; the scientific services still ran. Real pending/error/cache paths and a real excluded-character counts worker were tested separately. The application R files remained unchanged throughout final verification.

Ten old-versus-new comparisons matched complete scientific payloads, record and family hashes, saved configurations, frozen scientific settings, and every row in all five normalized result tables. They cover quoted/Unicode CSV, declared archives, plain ZIP, malformed CSV, dates/calendar, units, categories, taxonomy, geography and a 1,000-row mixed case. Only executable-code provenance (`code_hash` and its derived top-level frozen hash) was excluded because the application code changed. IDs and timestamps were fixed for the comparisons; scientific engines and integrity checks were not replaced.

Local paired observations, not production benchmarks:

| Workload | Before | After | Output comparison |
|---|---:|---:|---|
| 1,000-row validation/submission and persistence | 81.03 s | 44.33 s | Exact scientific payload, hashes, configuration and five tables |
| Full report text for 2,500 issues | 126.07 s | 3.92 s | Identical document text |
| Information preparation for 10,000 rows | 16.19 s | 1.92 s | Identical complete request |

Report text measurements exclude external document conversion. First-time HTML/Word/PDF conversion still takes time; it now runs in the background, and identical completed reports can be reused. Tiny fixture timings vary and do not establish that every operation is faster. A replacement JSON encoder was rejected after an alternating microbenchmark showed a slowdown; it is absent from the final implementation.

The live browser smoke check displayed saved results and correction groups, downloaded a valid PDF (`%PDF-`, 149,436 bytes), and navigated to History while “Preparing report” was still visible. No corrections were confirmed or applied. The test preview is at `http://127.0.0.1:18974/`, backed by a separate copy of 29 saved dataset versions plus a clearly labeled synthetic example. All copied inputs passed integrity checks. The original workspace database was opened read-only for the copy.

The initial parallel test run also emitted one RSQLite teardown warning outside the test-case results. The corrected UI-file reruns and isolated new background tests completed cleanly. The running preview log contains no errors.

Local evidence is in workspace `outputs/performance-fixes-20261216/`: `final-suite/verified-summary.txt`, `final-suite/verified-results.rds`, `equivalence-final.log`, `equivalence.csv`, `final-timings.csv`, `benchmark-clean.log`, `background-final.log`, `production-hashes.csv`, `browser-smoke.md` and `preview-context.json`. The R source snapshot is `final-package/`. Reproduction drivers are `run-suite.R`, `verify-equivalence.R`, `benchmark-final.R` and `run-tests.R`. Changes are local and uncommitted; the original release checkout is preserved.
