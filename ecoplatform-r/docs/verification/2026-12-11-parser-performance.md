# Parser performance verification — 11 December 2026

Scope: the third approved Shiny performance stage, following lightweight cancellation/refresh reads and per-run table preparation. Production changes are confined to `R/input_parsing.R` and `R/parser_detection.R`. Validation families, saved-result construction, decoding, parser settings, quotas and scientific rules are unchanged. No later optimization stage has begun.

## Implementation

The strict lexer now schedules structural characters, their successors and cancellation checkpoints in bounded 65,536-character chunks. Ordinary field content no longer requires an interpreted state-machine visit at every character. Dense chunks use a sequential position vector to avoid unnecessary sorting. Original character offsets, quote grammar, CRLF handling and every 4,096-character cancellation checkpoint remain intact.

Fields append through R's growable character-vector operation rather than repeatedly concatenating the accumulated fields. Field extraction and decoding remain unchanged. The detection-prefix scanner uses the same bounded scheduler while retaining its original, simpler quote-toggle behavior. No parser library or dependency was added.

## Correctness

The preserved pre-stage functions in `tests/fixtures/parser-reference/strict-parser.R` serve as a test-only oracle. All **80 focused assertions passed**, with zero failures, errors, warnings or skips. They include 11,718 exhaustive lexer comparisons, 3,008 preview comparisons and 2,008 prefix comparisons, plus wide/narrow records, malformed diagnostics, Unicode and legacy encodings, CRLF, quotas, early returns, cancellation traces and chunk boundaries. Conditions are compared by class, message and diagnostic fields; callbacks include their order and source offsets.

All **eight complete validation comparisons passed**. Each runs the same current worker with either the old parser bindings or the optimized parser, preserving the earlier performance stages. Scientific payloads and all rows of `validation_mappings`, `validation_rows`, `validation_checks`, `validation_findings` and `validation_finding_targets` match exactly. Cases cover quoted CSV with duplicate headers and missing markers, declared ZIP, approved plain ZIP, malformed CSV, a malformed ZIP sibling, geographic mappings with pinned synthetic references, units/categories with lexical exceptions, and the output-row quota.

Two independent reviews found no defects. The final review additionally passed 18 bounded oracle probes for dense cross-chunk records, cancellation, escaped quotes, quoted CRLF and detection prefixes.

The final frozen-source **full regression suite passed 5,546 assertions across 130 test files**, with zero failures, errors, warnings or skips. All four regression workers exited successfully.

## Performance

Elapsed seconds below are medians of three alternating old/new measurements on this machine. Every repetition also checked exact output equality. These are parser/detection timings, not whole-app or whole-validation speedups.

| Workload | Before (s) | After (s) | Reduction |
|---|---:|---:|---:|
| 50,000 rows × 4 fields | 9.94 | 5.12 | 48% |
| 30,000 rows, short dense fields | 3.50 | 2.82 | 19% |
| 80 rows × 1,024 fields | 4.34 | 2.29 | 47% |
| 6,000 quoted Unicode multiline records | 1.18 | 0.84 | 29% |
| 16 records with long quoted fields | 2.39 | 0.52 | 78% |
| 10,000 UTF-16LE records | 0.84 | 0.61 | 27% |
| Quote-aware detection prefix | 1.43 | 0.33 | 77% |
| Complete detection, truncated 1 MiB sample | 3.02 | 1.75 | 42% |

The wide-table allocation probe (40 × 512 fields) recorded 43,057,968 → 9,391,264 bytes, a 78% reduction, and 16,002 → 1,237 allocations. `Rprofmem` recorded allocations of at least 1 KiB; these totals measure allocation traffic, **not peak memory**. The largest recorded allocation was unchanged at 663,600 bytes. Existing decoded text and character tokens still scale with input length; only scheduler scratch space is chunk-bounded.

The first implementation's manual field buffer slowed the dense case by 14%. It was replaced before completion with the growable append and dense scheduler path above. The final candidate improves every measured case.

## Reproduction and evidence

From a package checkout with its R dependencies available:

```r
pkgload::load_all(".")
testthat::test_dir("tests/testthat", filter = "^parser-compatibility$")
```

From the package directory:

```text
Rscript --vanilla tools/benchmark-parser.R <evidence-directory>
Rscript --vanilla tools/verify-parser-results.R <evidence-directory>
```

Local evidence is under workspace `tmp/shiny-performance-stage3/`: `before/`, `baseline-package/`, `final-package-v2/`, `final-focused-v2.log/.rds`, `benchmark-v2.log` and `benchmark-v2/`, `validation-comparison-v2.log` and its result directory, and `final-suite-v2/`. The intermediate candidate and its measurements are retained separately. The final package snapshot prevents concurrent workspace edits from changing code fingerprints during verification.

Current production-file SHA-256 values match the tested snapshot:

- `R/input_parsing.R`: `CAA217D7818683382BAE1E644F3310CF068979C0AD0A2F2C7185C951CD5CD918`
- `R/parser_detection.R`: `2D00E808A4438DCED6A6EF95371E53ABF9C2DED5D290CD95D46BE4E30C4231ED`

Changes are local and uncommitted. Restart an already running Shiny process to load them. Unrelated existing work in the checkout was preserved.
