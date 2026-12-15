# Run-scoped table preparation reuse

## Scope and implementation

The worker now owns an in-memory cache of successful lexical table preparations. A table's bytes and parsing are deferred until its first compatible read. All later check families, including geography's nested coordinate/consistency services, reuse that preparation.

The cache is created only after the worker verifies its frozen code and configuration. It is local to that worker-owned repository and becomes reclaimable when the run returns. There is no global, persistent, cross-run or Shiny-session cache.

Each table has one slot. Its context includes source/configuration IDs, the complete configuration hash, source SHA, workspace revision and all read quotas. A different context replaces the slot. Normal R copy-on-modify protects the retained table from downstream edits. No family validators, parsers, scientific rules, output budgets, result contracts or database schema changed.

Every existing `read_validation_tables()` call still validates its configuration/workspace and hashes registered sources before and after preparation. Invalid resources evict their entries; unverified data cannot survive a failed post-read integrity check. Descriptor parsing, archive safety checks and plain-ZIP approval rules remain in place. Thus source-integrity hashing still reads files; the eliminated work is repeated successful data loading, member decompression and lexical parsing.

Only complete/limited preparations containing decoded data are reused. Failed or cancelled reads are not cached, so a technical failure cannot poison an independent sibling check. Successful siblings in partially unreadable archives are reused individually. Existing parser alternatives and diagnostics remain unchanged. Bounded UI previews remain uncached.

Changed production files: `R/input_validation_tables.R`, `R/input_validation_archive.R`, `R/input_plain_archive.R`, `R/service_validation.R`.

## Correctness

- Test-first baseline: 14 failures exposing missing reuse, with 32 passing assertions and no errors. After implementation and corrected accounting for failed-member retries, all 61 focused assertions pass.
- The focused tests cover worker/run isolation, once-per-table parsing, lexical values, copy-on-modify, incompatible configuration/quota changes, plain and descriptor ZIPs, partial archive failures, transient errors, cancellation during a cache miss and on a hit, source tampering, post-read eviction, and sibling success after a family exception.
- Independent review found no production defects. Its three requested edge cases were added to the focused suite.
- Full frozen-source regression suite: **126 test files, 5,378 passing assertions, zero failures, errors, warnings or skips.** The earlier mixed-unit test issues are absent in this snapshot's unrelated unit work, which was preserved.

Differential execution cloned the same queued SQLite database and immutable inputs, preserving operation/configuration/source/mapping IDs. The preserved pre-stage worker/reader and current worker produced identical scientific payloads and identical `validation_mappings`, `validation_rows`, `validation_checks`, `validation_findings` and `validation_finding_targets` tables for eight fixtures:

1. Quoted CSV with duplicate headers, embedded newline, Unicode and literal missing markers.
2. Declared ZIP with occurrence and measurement tables.
3. Approved plain ZIP.
4. Malformed CSV.
5. Declared ZIP with a malformed sibling member.
6. Confirmed geographic mappings and pinned synthetic references.
7. Unit/category declarations and lexical exceptions.
8. A restrictive output-row quota.

Execution timestamps can differ; scientific payloads and the five result tables are compared exactly. Every completed timing repetition also checks those outputs for equality.

## Performance and retained data

The five-family worker regression reduces two declared tables from **12 full parses to 2** per run. A second run parses them again, confirming that reuse does not cross runs. Plain and descriptor archive tests confirm that successful table members are decompressed only once within their scope.

The completed CSV timing case uses 3,000 rows and four real check families. Geography calls the reader twice, giving five preparation requests. The median of three alternating before/after runs is:

| Measurement | Before | After |
|---|---:|---:|
| Full worker execution and persistence | 9.79 s | 6.51 s |
| Full parses | 5 | 1 |
| Bytes supplied to full parsing | 309,575 | 61,915 |
| Preparation requests/integrity-check boundaries | 5 | 5 |

This is about 33.5% less elapsed time on this synthetic CSV, not a universal application speedup. Maximum retained cache payload for that case is 801,120 bytes (about 0.76 MiB); this is cache size, not whole-process peak memory. Existing table/read and archive quotas still bound preparations. No raw file copies or assessment outputs are added to the cache.

The ZIP timing sample contains two tables of 100 rows each, with the same four real check families and five preparation requests. The median of three alternating before/after runs is:

| Measurement | Before | After |
|---|---:|---:|
| Full worker execution and persistence | 142.86 s | 133.22 s |
| Full table parses | 10 | 2 |
| Data-member decompressions/reads | 10 | 2 |
| Bytes supplied to full table parsing | 16,635 | 3,327 |
| Preparation requests/integrity-check boundaries | 5 | 5 |

The ZIP case is about 6.7% faster, while eliminating 80% of repeated table parsing/decompression. Other assessment and persistence work still dominates its total runtime; this stage does not optimize that work. Maximum retained cache payload is 82,952 bytes (about 0.08 MiB). All three CSV and all three ZIP timing repetitions produced identical scientific payloads and the five result tables.

An earlier 1,000-row-per-table timing attempt was stopped because its full archive assessment was taking several minutes; no timing claim is made for that interrupted attempt. Measurements use synthetic inputs on this host and should not be extrapolated to all datasets.

## Reproduction and evidence

Run `tools/benchmark-run-table-preparation.R <before-R-files> <evidence-directory>` from the package source with the existing R dependencies. The four preserved pre-stage R files are loaded only for the comparison worker. All data are synthetic, and all runtime databases are new temporary directories; the operator's database is never opened. `PERF_ZIP_ROWS` selects the ZIP timing sample size (default 100).

Workspace evidence is in `tmp/shiny-performance-stage2/`: `before/`, `baseline-package/`, `final-package/`, `final-focused.log`/`.rds`, `final-suite/summary.txt` and per-worker logs/results, `benchmark.log`, `benchmark/equivalence.rds`, `benchmark/timings.rds`, and `scoped-R.patch`. The finalized benchmark completed with exit status 0 and all count/equality checks passed. Final verification uses the frozen source to avoid concurrent unrelated checkout edits changing code fingerprints during execution. All four changed R files match that tested snapshot.

Changes remain local and uncommitted. Parser optimization and subsequent stages have not been started. Restart Shiny to load the updated source.
