# Larger dataset validation verification

## Scope and implementation

User requested larger datasets and skipping country/locality comparisons when
those fields are absent. New submissions and standalone date/coordinate/geographic
services default to 100,000 result records. Explicit budgets remain binding.
Scientific evaluation and normalised database appends use 1,000-row batches;
the existing reader and full scientific return objects remain in memory.
The standalone linkage service keeps its existing default; app submissions pass
the new per-family budget explicitly to all selected families.

## Regression evidence

The first test run failed on the old 25,000 defaults, missing batch/progress
interfaces and blank locality incorrectly blocked by invalid uncertainty.
After implementation, the focused suite passed 35 assertions, zero failures,
errors, warnings or skips. Cases include exact row order and identity across
batch boundaries, repeated-station reuse, real batch progress, cancellation
without partial rows, explicit smaller quotas, append sizes, transaction rollback
on a second-batch failure, absent country/locality and blank locality alongside
invalid uncertainty.

Isolated package installation completed successfully. A fresh read-only reviewer
found no actionable correctness or regression issue. Its nonblocking note about
the standalone linkage default is recorded above.

Browser verification on `http://127.0.0.1:8794` confirmed the existing saved
workspace opens and the Validation tab displays the new budget/batch/skip guidance.
The old historical run remains visible with its original limitation; no existing
run or source bytes were edited.

## Complete dataset acceptance

The supplied monitoring CSV is registered into a separate local temporary runtime.
It uses its semicolon delimiter, month/year columns, declared EPSG:4326 latitude
and longitude, and supplied locality. No country field is invented. Country
checks should be not applicable; locality comparisons should disclose absent
reference data, independently of successful coordinate checks.

Full regression suite: **1,839 assertions passed**, zero failures, errors, warnings or skips (`Rscript --vanilla tools/test-step1.R`). Installed package smoke checks confirmed all four updated defaults. Complete dataset acceptance passed: 32,308 saved date records (all recognised), 32,308 saved geographic records, all 32,308 GEO-04 coordinate range checks passed, and all 32,308 GEO-05/GEO-06 country comparisons were not applicable. GEO-10 locality comparisons disclosed missing compatible reference data. Installed-package queries verified the final source row (32,308), persisted counts after reopening, and unchanged original SHA-256. The worker took **2,865.40 seconds (47.8 minutes)** on this machine, excluding registration/preparation. One late-stage working-set sample was approximately 3.2 GiB. Full-record reconciliation and repeated JSON preparation remain a substantial performance/memory limitation; the batch change does not provide constant-memory streaming.
No commit or push.
